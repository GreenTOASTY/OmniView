"""Work of the OmniView Companion outside the window thread.

- Watcher: a thread that checks every two seconds whether WoW runs (process snapshot, milliseconds).
- Runner: carries out one task at a time in a separate process. Reading a save file and the archive is pure
  Python work of up to half a minute; in its own process it neither blocks nor slows the window, and a crash
  there (memory, a broken file) ends only that process: the window logs it and stays usable.
Results travel as plain dicts (no paths objects) through a queue the window empties.
"""
from datetime import datetime
import logging
import multiprocessing as mp
from pathlib import Path
import queue
import sys
import tempfile
import threading
import time
import traceback

import applog

log = logging.getLogger("tasks")


# Tasks (run in the work process) -----------------------------------------------------------------------
def _core():
    import core
    return core


def save_file_list(game):
    core = _core()
    return [dict(account=f["account"], character=f.get("character"), realm=f.get("realm"), size=f["size"],
                 path=str(f["path"])) for f in core.save_files(game)]


def save_stamps(game):
    """Size and change time of each account save file. WoW writes them at /reload and logout, so a change
    while the game runs means a /reload (owner 18.12.2026: export without closing WoW)."""
    out = {}
    for f in _core().save_files(game):
        if f.get("character") is None:
            st = Path(f["path"]).stat()
            out[str(f["path"])] = (st.st_size, st.st_mtime_ns)
    return out


def overview(game):
    """What waits for the Companion: open export orders and error reports, events in the game file and in
    the archive, the retention chosen in the game and the add-on's self-check verdict."""
    core = _core()
    from economy_audit import stable_copies
    from journal_archive import SEGMENT, parse_saved
    from journal_offload import KEEP, keep_for, pending_release
    from savedvariables import read
    game = Path(game)
    state = core.load_state()
    out = dict(accounts=0, jobs=0, reports=0, in_file=0, largest=0, offloaded=0, keep=KEEP, size=0, warnings=0, errors=0,
               checks=0, lost=0, pending_relief=0, relief_ready=False, read_at=datetime.now().strftime("%H:%M"))
    if not (game / "WTF" / "Account").is_dir():  # installed, but never logged in
        return out
    with tempfile.TemporaryDirectory(prefix=".omniview-companion-") as tmp:
        for path, (copy, _) in stable_copies(game / "WTF", Path(tmp)).items():
            if path.parent.parent.parent != game / "WTF" / "Account":
                continue
            roots = read(copy)
            db = roots.get("OmniViewDB")
            if not isinstance(db, dict) or "reloaded" not in db:
                continue
            stream, _, base, _, rows = parse_saved(db["reloaded"])
            out["accounts"] += 1
            out["in_file"] += len(rows)
            # R4-168: WoW loads one account's file at a time; the warning goes by the largest file, not the sum
            out["largest"] = max(out["largest"], len(rows))
            out["offloaded"] += base
            out["size"] += path.stat().st_size
            out["keep"] = keep_for(db, rows)
            if out["accounts"] == 1 and len(rows) > out["keep"]:
                out["pending_relief"] = pending_release(game / "Interface/AddOns", stream, base, rows)
            out["jobs"] += len(core.open_jobs(roots, state))
            out["reports"] += len(core.open_reports(roots, state))
            summary = core.self_check(roots)
            out["warnings"] += len(summary["warnings"])
            out["errors"] += summary["recent_errors"]
            out["lost"] += summary["recent_lost"]
            out["checks"] += summary["checks"]
    if out["accounts"] != 1:
        out["pending_relief"] = 0
    out["relief_ready"] = (out["pending_relief"] > 0
                           and out["in_file"] - out["pending_relief"] < out["keep"] + SEGMENT)
    log.info("overview accounts=%d in_file=%d offloaded=%d pending_relief=%d jobs=%d reports=%d warnings=%d errors=%d",
             out["accounts"], out["in_file"], out["offloaded"], out["pending_relief"],
             out["jobs"], out["reports"], out["warnings"], out["errors"])
    return out


def _files(written):
    return [dict(name=p.name, path=str(p), rows=info.get("rows", 0), mb=round(info.get("bytes", 0) / 1048576, 2))
            for p, info in written]


def orders(game, lang="de", *, snapshots=None, cache=None):
    """Open export orders and error reports from one set of snapshots."""
    core = _core()
    snapshots = list(core.account_snapshots(game)) if snapshots is None else snapshots
    cache = {} if cache is None else cache
    reports = core.run_reports(Path(game), lang=lang, snapshots=snapshots, cache=cache)
    sent, failed = auto_send([p for p, info in reports if info.get("send")])
    waiting = []
    written = core.run_jobs(Path(game), lang=lang, snapshots=snapshots, cache=cache, waiting=waiting,
                            game_open=core.wow_running() is not False)
    log.info("orders files=%d reports=%d sent=%d failed=%d waiting=%d", len(written), len(reports), len(sent),
             len(failed), len(waiting))
    return dict(files=_files(written), waiting=len(waiting), reports=[dict(name=p.name, path=str(p), sent=p.name in sent)
                                                for p, _ in reports], sent=len(sent), send_failed=len(failed),
                folder=str(core.output_folder("exports")), report_folder=str(core.output_folder("reports")))


def auto_send(paths, *, sender=None):
    """R4-120 (owner 14.12.2026): reports the player sent in the game go out after the game without a further
    click. The same text as the feedback window would send (kind, own words, diagnosis, Companion warnings);
    the journal excerpt stays on the computer. Returns (sent names, failed names); a failure keeps the
    report for the manual button."""
    import feedback
    from report_delivery import diagnosis, report_words, send
    core = _core()
    state = core.load_state()
    endpoint = feedback.endpoint(state)
    sent, failed = [], []
    if not endpoint or not paths:
        return sent, [Path(p).name for p in paths]
    for path in paths:
        path = Path(path)
        try:
            kind, words = report_words(path)
            payload = feedback.build(kind, words, report=diagnosis(path))
            (sender or send)(endpoint, payload)
            sent.append(path.name)
        except Exception as exc:  # noqa: BLE001 - one failure must not stop the rest
            log.warning("auto send %s failed: %s", path.name, applog.clean(f"{type(exc).__name__}: {exc}"))
            failed.append(path.name)
    if sent:
        state = core.load_state()
        stamp = datetime.now().isoformat(timespec="seconds")
        for name in sent:
            state.setdefault("sent_reports", {})[name] = stamp
        core.save_state(state)
    return sent, failed


def full_export(game, pseudonymize=False, lang="de", *, days=None, dates=None):
    core = _core()
    written = core.full_export(Path(game), pseudonymize=pseudonymize, lang=lang, days=days, dates=dates)
    log.info("full export files=%d rows=%d pseudonymized=%s", len(written),
             sum(i.get("rows", 0) for _, i in written), pseudonymize)
    return dict(files=_files(written), folder=str(core.output_folder("exports")))


def database_export(game, *, snapshots=None, cache=None, days=None, dates=None):
    core = _core()
    written = core.database_export(Path(game), snapshots=snapshots, cache=cache, days=days,
                                   dates=dates, combat_cache=core.cache_folder(), publish_farm=True,
                                   combat_vault=core.data_folder("vault"))
    if written is None:
        return dict(refused="wow_open")
    files = _files(written)
    for result, (_, info) in zip(files, written):
        result.update(combat_rows=info["combat_rows"], matched=info["matched"], log_files=info["log_files"])
    error = next((info["farm_map_error"] for _, info in written if "farm_map_error" in info), None)
    if error:
        log.warning("farm map snapshot failed: %s", applog.clean(error))
    archive_failures = max((info["combat_archive_failures"] for _, info in written), default=0)
    if archive_failures:
        log.warning("combat log archive inputs not usable: %d", archive_failures)
    return dict(files=files, folder=str(core.output_folder("exports")), farm_map_error=applog.clean(error) if error else None,
                combat_archive_failures=archive_failures)


def farm_values(game, *, snapshots=None, cache=None):
    out = _core().farm_values(Path(game), snapshots=snapshots, cache=cache)
    if out is None:
        return dict(refused="wow_open")
    log.info("farm values accounts=%d rows=%d", out["accounts"], out["rows"])
    return out


def combatlog_vault(game, delete_days=None):
    out = _core().combatlog_vault(Path(game), delete_days=delete_days)
    if out is None:
        return dict(refused="wow_open")
    log.info("combatlog vault checked=%d stored=%d failed=%d deleted=%d ingame=%s/%s%s", out["checked"], out["stored"],
             out["failed"], out.get("deleted", 0), out.get("ingame_sessions"), out.get("ingame_deaths"),
             " error=" + out["ingame_error"] if out.get("ingame_error") else "")
    return out


def live_combat(game, seen=None):
    out = _core().live_combat(Path(game), seen)
    if out and not out.get("unchanged"):
        log.info("live combat minutes=%d deaths=%d slots=%d bytes", out["minutes"], out["deaths"], out.get("live", 0))
    return out


def combatlog_restore(game):
    out = _core().combatlog_restore(Path(game))
    return dict(refused="wow_open") if out is None else out


def move_folder(kind, target, game=None, use_default=False):
    """R4-61: verified move of backups or the combat log vault; the window switches the setting afterwards."""
    out = _core().move_data_folder(kind, target, game=game, use_default=use_default)
    if not out.get("refused"):
        log.info("data folder moved kind=%s files=%d bytes=%d", kind, out["files"], out["bytes"])
    return out


def pack_sqlite(source):
    path = _core().pack_sqlite(source)
    return {"path": str(path), "name": path.name, "folder": str(path.parent)}


def storage_overview(game):
    return _core().storage_overview(game)


def clear_cache():
    return dict(bytes=_core().clear_cache())


def export_contents(source):
    import export_edit
    return export_edit.contents(source)


def trim_export(source, remove, lang="de"):
    import export_edit
    path, info = export_edit.trim(source, remove, lang)
    log.info("export trimmed groups=%s rows=%d bytes=%d", ",".join(remove), info["rows"], info["bytes"])
    return dict(path=str(path), name=path.name, folder=str(path.parent), mb=round(info["bytes"] / 1048576, 2), **info)


def split_export(source, provider, lang="de"):
    import ai_split
    limits = ai_split.PROVIDERS[provider]
    result = ai_split.split(source, limits["text" if ai_split.is_text(source) else "file"], lang)
    if result is None:
        return dict(fits=True, name=Path(source).name, provider=provider)
    folder, info = result
    log.info("export split provider=%s parts=%d bytes=%d text=%s", provider, info["parts"], info["bytes"], info["text"])
    return dict(folder=str(folder), name=folder.name, provider=provider, many=info["parts"] > limits["files"], **info)


def _offload_guard(core):
    """Same check as the tool, through the fast process snapshot (tasklist would flash a console window)."""
    import journal_offload
    from journal_archive import require
    journal_offload.closed = lambda: require(core.wow_running() is False, "WoW is running.")


def relieve(game, *, backup_progress=None, upgrade_progress=None):
    """Archive and receipt (journal_offload); refuses while WoW runs."""
    core = _core()
    if core.wow_running() is not False:
        return dict(refused="wow_open")
    _offload_guard(core)
    results = core.relieve(Path(game), backup_progress=backup_progress, upgrade_progress=upgrade_progress)
    out = dict(archived=sum(r.get("archived", 0) for r in results), events=sum(r.get("events", 0) for r in results),
               release_through=max([r.get("release_through", 0) for r in results] or [0]), accounts=len(results))
    done = [r["upgraded"] for r in results if r.get("upgraded")]
    if done:   # R4-176: what the archive form of this version saved, in bytes of the archive files
        out["upgraded"] = dict(files=sum(u["files"] for u in done), before=sum(u["before"] for u in done),
                               after=sum(u["after"] for u in done),
                               rows=sum((u["converted"] or {}).get("rows", 0) for u in done))
        log.info("archive upgraded files=%(files)d before=%(before)d after=%(after)d rows=%(rows)d", out["upgraded"])
    log.info("relieve accounts=%d events=%d release_through=%d", out["accounts"], out["events"], out["release_through"])
    if core.removals():   # QA-010: safety copies end after 30 days
        try:
            purge_removed()
        except Exception as error:  # noqa: BLE001 - the relief itself succeeded; the next run tries again
            log.warning("safety copies not ended: %s", type(error).__name__)
    return out


def removal_preview(game, days):
    out = _core().removal_preview(Path(game), days)
    return dict(refused="wow_open") if out is None else out


def remove_data(game, before, groups):
    core = _core()
    _offload_guard(core)
    out = core.remove_data(Path(game), before, groups)
    if out is None:
        return dict(refused="wow_open")
    if not out:
        return dict(nothing=True)
    log.info("data removed groups=%s rows=%d logs=%d", ",".join(out["groups"]), out["rows"], len(out["logs"]))
    return dict(id=out["id"], until=out["until"], rows=out["rows"], logs=len(out["logs"]), bytes=out["bytes"])


def undo_removal(game, name):
    core = _core()
    _offload_guard(core)
    out = core.undo_removal(Path(game), name)
    if out is None:
        return dict(refused="wow_open")
    log.info("removal undone rows=%d logs=%d", out["rows"], len(out["logs"]))
    return dict(rows=out["rows"], logs=len(out["logs"]))


def merge_find(game, folders=None):
    """PLAN block 28: journals that can be merged with the game's (default: data set aside by a fresh start)."""
    core = _core()
    folders = list(folders) if folders else core.merge_default_folders(game)
    out = core.merge_candidates(Path(game), folders)
    out["folders"] = folders
    log.info("merge candidates folders=%d others=%d", len(folders), len(out["others"]))
    return out


def merge_journals(game, others, old_pages=False):
    core = _core()
    _offload_guard(core)
    out = core.merge_journals(Path(game), others, old_pages)
    if out is None:
        return dict(refused="wow_open")
    log.info("journals merged journals=%d rows=%d characters=%d old_pages=%s", out["journals"], out["rows"],
             out["character_files"], out["old_pages"])
    return out


def undo_merge(game, backup):
    core = _core()
    _offload_guard(core)
    out = core.undo_merge(Path(game), backup)
    if out is None:
        return dict(refused="wow_open")
    log.info("merge undone")
    return dict(previous=out["previous"], backup=backup)


def purge_removed(names=None):
    out = _core().purge_removed(names)
    log.info("safety copies ended=%d bytes=%d", len(out["done"]), out["bytes"])
    return out


def self_checks(game, lang="de", *, snapshots=None):
    core = _core()
    written = core.run_self_checks(Path(game), lang=lang, snapshots=snapshots)
    log.info("self-checks files=%d", len(written))
    return dict(files=[dict(name=p.name, path=str(p), verdict=v, lost=w, errors=e) for p, v, w, e in written],
                folder=str(core.output_folder("checks")))


def diagnostic_data(game=None):
    """Counts, versions and code positions for the developer: no names, no paths, no journal data. Neither
    marks an in-game report handled nor sends anything."""
    import json

    import feedback
    from report_delivery import MAX_DIAGNOSTIC_BYTES, addon_frames, diagnostic_header, diagnosis

    core = _core()
    state = core.load_state()
    folder = core.output_folder("reports", state)
    checks, reports = [], []
    source = "no-installation"
    if game:
        try:
            snapshots = list(core.account_snapshots(Path(game)))
            source = "saved-snapshot" if snapshots else "no-snapshot"
        except (OSError, ValueError):
            snapshots = []
            source = "snapshot-unreadable"
        for _, roots in snapshots:
            diag = (roots.get("OmniViewDB") or {}).get("diag")
            if isinstance(diag, dict):
                summary = core.self_check(roots)
                checks.append({
                    "checks": summary["checks"], "warnings": sum(summary["warnings"].values()),
                    "entries": summary["entries"], "errors": summary["errors"],
                    "last": {key: value for key, value in summary["last"].items()
                             if type(value) in (int, float, bool)},
                    "frames": addon_frames(summary["error_lines"]),
                    "rejected": summary["rejected"],
                })
            for report in core.open_reports(roots, state):
                if len(reports) == 10:
                    break
                try:
                    reports.append(diagnostic_header(report["text"][:MAX_DIAGNOSTIC_BYTES]))
                except ValueError:
                    continue

    for path in core.report_files(folder):
        if len(reports) == 10:
            break
        try:
            header = json.loads(diagnosis(path))
        except (OSError, ValueError):
            continue
        if header not in reports:
            reports.append(header)
    return {
        "format": "OMNIVIEW-LOCAL-DIAGNOSTIC/1", "companion": applog.VERSION,
        "saved_addon_status": source, "addon_checks": checks, "addon_reports": reports,
        "companion_log": feedback.diagnostic_log(applog.LOG),
        "companion_crash_log": feedback.diagnostic_log(applog.CRASH, crash=True),
    }


def feedback_report(game=None):
    """QA-012: the same report for the feedback window, without a file."""
    return dict(data=diagnostic_data(game))


def diagnostic_bundle(game=None, lang="en"):
    """The diagnostic report as one local file."""
    import json
    from tempfile import NamedTemporaryFile

    core = _core()
    data = diagnostic_data(game)
    folder = core.output_folder("reports")
    folder.mkdir(parents=True, exist_ok=True)
    name = "OmniView-Diagnose" if lang == "de" else "OmniView-Diagnostics"
    target = folder / f"{name}-{datetime.now():%Y-%m-%d_%H-%M-%S_%f}.json"
    pending = None
    try:
        with NamedTemporaryFile("w", dir=folder, prefix=".omniview-", suffix=".tmp",
                                encoding="utf-8", newline="\n", delete=False) as handle:
            pending = Path(handle.name)
            json.dump(data, handle, indent=2, ensure_ascii=False)
            handle.write("\n")
        pending.replace(target)
    finally:
        if pending is not None:
            pending.unlink(missing_ok=True)
    return dict(name=target.name, path=str(target), folder=str(folder), reports=len(data["addon_reports"]),
                checks=len(data["addon_checks"]))


def adopt_folders():
    """QA-014: German folder names of older versions, moved by a checked copy."""
    out = _core().adopt_folders()
    out["failed"] = [applog.clean(text) for text in out["failed"]]
    for text in out["failed"]:
        log.warning("folder not moved: %s", text)
    log.info("folders moved=%d files=%d differ=%d failed=%d", out["moved"], out["files"], out["differ"], len(out["failed"]))
    return dict(out, removable=len(_core().removable_folders()))


def recycle_folders():
    out = _core().recycle_old_folders()
    out["failed"] = [applog.clean(text) for text in out["failed"]]
    log.info("old folders recycled=%d failed=%d", out["removed"], len(out["failed"]))
    return out


SQLITE_AUTO = ("full", 30, 7, "manual")


def after_game(game, lang="de", archive=True, *, progress=None, sqlite="manual", vault=True, delete_days=None):
    """After the game: export orders, SQLite, relief and self-checks. One failing part does
    not stop the others; its error is returned with the results.

    sqlite: "manual" (default, no export file; the buttons on the export page still work), "full" (the
    whole history) or a number of days (excerpt only). Only the full export refreshes the farm map of
    the game on its own; otherwise a separate step does it."""
    if sqlite not in SQLITE_AUTO:
        sqlite = "manual"
    days = sqlite if type(sqlite) is int else None
    out, cache = {}, {}
    accounts = None

    def snapshots():
        nonlocal accounts
        if accounts is None:
            accounts = list(_core().account_snapshots(game))
        return accounts

    stages = [
        ("orders", lambda: orders(game, lang, snapshots=snapshots(), cache=cache)),
        ("checks", lambda: self_checks(game, lang, snapshots=snapshots())),
    ]
    if sqlite == "manual":
        out["database_export"] = dict(skipped="manual")
    else:
        stages.append(("database_export", lambda: database_export(game, snapshots=snapshots(), cache=cache, days=days)))
    if sqlite != "full":
        stages.append(("farm_values", lambda: farm_values(game, snapshots=snapshots(), cache=cache)))
    last_reader = stages[-1][0]
    if vault:
        stages.append(("combatlog_vault", lambda: combatlog_vault(game, delete_days)))
    def archive_game():
        def backup_progress(done, total):
            if done is None:
                progress("relieve", completed, len(stages))
            else:
                progress("backup", completed, len(stages), done, total)

        def upgrade_progress(done, total):
            progress("upgrade", completed, len(stages), done, total)

        return relieve(game, backup_progress=backup_progress if progress else None,
                       upgrade_progress=upgrade_progress if progress else None)

    if archive:
        stages.append(("relieve", archive_game))
    for completed, (key, fn) in enumerate(stages):
        if progress is not None:
            progress(key, completed, len(stages))
        start = time.monotonic()
        try:
            out[key] = fn()
        except Exception as exc:  # noqa: BLE001 - reported to the window, logged with traceback
            log.exception("after game: %s failed", key)
            out[key] = dict(error=applog.clean(f"{type(exc).__name__}: {exc}"))
        finally:
            log.info("after game: %s %.1f s", key, time.monotonic() - start)
        if key == last_reader:
            cache.clear()
            accounts = None
    return out


def heartbeat(game, closed=False):
    """R4-165: tell the add-on (at its next login or /reload) that the Companion runs."""
    import compat
    import crash_guard
    core = _core()
    blocked = core.load_state().get("crash_blocked") or []
    return str(crash_guard.heartbeat(game, blocked, applog.VERSION, compat.ADDON_LEVELS[1], closed))


def update_check(game=None):
    """R4-162: newer Companion or add-on on GitHub, with their compatibility (anonymous request)."""
    import compat
    import updater
    addon = compat.installed_addon(game) if game else None
    found = updater.check(addon)
    log.info("update check companion=%s addon=%s installed=%s", (found["companion"] or {}).get("build"),
             (found["addon"] or {}).get("version"), addon)
    return found


def update_companion(offer):
    """Downloads and checks the new Companion; the window then hands over to it and closes."""
    import updater
    if not getattr(sys, "frozen", False):
        raise ValueError("Only the packaged program can update itself")
    staged = updater.stage_companion(offer)
    log.info("companion update %s staged", offer.get("tag"))
    return dict(staged=str(staged), target=str(Path(sys.executable).parent), tag=offer.get("tag"))


def update_addon(game, offer):
    """Installs the checked add-on release; the old add-on is packed into the backups first."""
    import updater
    core = _core()
    files = updater.addon_files(offer)
    result = updater.install_addon(game, files, core.data_folder("backups", available=True) / "Add-on backups")
    log.info("add-on update %s installed files=%d", offer.get("tag"), result["files"])
    return dict(result, version=offer.get("version"), running=core.wow_running() is not False)


def send_report(report_name, endpoint, preview):
    from report_delivery import send
    core = _core()
    send(endpoint, preview)
    state = core.load_state()
    if report_name:
        state.setdefault("sent_reports", {})[report_name] = datetime.now().isoformat(timespec="seconds")
    core.save_state(state)
    return dict(name=report_name)


TASKS = dict(overview=overview, orders=orders, full_export=full_export, database_export=database_export,
             send_report=send_report, diagnostic_bundle=diagnostic_bundle,
             feedback_report=feedback_report, adopt_folders=adopt_folders, recycle_folders=recycle_folders,
             relieve=relieve, self_checks=self_checks,
             after_game=after_game, pack_sqlite=pack_sqlite, combatlog_vault=combatlog_vault, live_combat=live_combat,
             combatlog_restore=combatlog_restore, move_folder=move_folder, storage_overview=storage_overview,
             clear_cache=clear_cache, export_contents=export_contents, trim_export=trim_export,
             split_export=split_export, removal_preview=removal_preview, remove_data=remove_data,
             undo_removal=undo_removal, purge_removed=purge_removed, update_companion=update_companion,
             update_addon=update_addon, merge_find=merge_find, merge_journals=merge_journals, undo_merge=undo_merge)


def step_back():
    """R4-175: the work processes give way to the game (and everything else): lower priority, same result."""
    try:
        import ctypes
        kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        kernel.GetCurrentProcess.restype = ctypes.c_void_p
        kernel.SetPriorityClass.argtypes = (ctypes.c_void_p, ctypes.c_uint32)
        return bool(kernel.SetPriorityClass(kernel.GetCurrentProcess(), 0x4000))  # BELOW_NORMAL_PRIORITY_CLASS
    except (OSError, AttributeError):
        return False


def child_main(conn, name, kwargs, logs=None):
    applog.setup("worker", logs)
    step_back()
    started = time.monotonic()
    log.info("task %s start", name)
    try:
        if name == "after_game":
            kwargs = {**kwargs, "progress": lambda *data: conn.send(("progress", data))}
        result = TASKS[name](**kwargs)
        conn.send(("ok", result))
        log.info("task %s done in %.1f s", name, time.monotonic() - started)
    except Exception as exc:  # noqa: BLE001 - the window shows the message, the protocol the traceback
        log.exception("task %s failed after %.1f s", name, time.monotonic() - started)
        conn.send(("error", dict(type=type(exc).__name__, message=applog.clean(str(exc)))))
    finally:
        conn.close()


# Window side ----------------------------------------------------------------------------------------------
class Runner:
    """One task at a time in a separate process; the result arrives in `events` as
    ("task", name, status, payload, seconds) with status ok, error or crash."""

    def __init__(self, events, logs=None, use_process=True):
        self.events = events
        self.logs = logs
        self.use_process = use_process
        self.current = None
        self.started = None
        self.process = None

    def busy(self):
        return self.current is not None

    def start(self, name, **kwargs):
        if self.current:
            return False
        self.current, self.started = name, time.monotonic()
        log.info("task %s requested", name)
        if self.use_process:
            try:
                ctx = mp.get_context("spawn")
                receive, send = ctx.Pipe(duplex=False)
                proc = ctx.Process(target=child_main, args=(send, name, kwargs, self.logs), daemon=True,
                                   name=f"omniview-{name}")
                proc.start()
                send.close()
                self.process = proc
                threading.Thread(target=self._wait, args=(name, proc, receive), name=f"wait-{name}", daemon=True).start()
                return True
            except Exception:  # noqa: BLE001 - fall back to a thread, logged
                log.exception("work process could not start; running %s in a thread", name)
        threading.Thread(target=self._thread, args=(name, kwargs), name=f"task-{name}", daemon=True).start()
        return True

    def _done(self, name, status, payload):
        seconds = time.monotonic() - (self.started or time.monotonic())
        self.current, self.started, self.process = None, None, None
        self.events.put(("task", name, status, payload, seconds))

    def _wait(self, name, proc, receive):
        result = None
        try:
            while result is None:
                if receive.poll(0.25):
                    status, payload = receive.recv()
                elif not proc.is_alive():
                    if not receive.poll(0.2):
                        break
                    status, payload = receive.recv()
                else:
                    continue
                if status == "progress":
                    self.events.put(("progress", *payload))
                else:
                    result = status, payload
        except (EOFError, OSError):
            log.warning("task %s: connection to the work process lost", name)
        proc.join(5)
        if result is None:
            log.error("task %s: work process ended without a result, exit code %s", name, proc.exitcode)
            self._done(name, "crash", dict(exitcode=proc.exitcode))
            return
        self._done(name, result[0], result[1])

    def _thread(self, name, kwargs):
        try:
            if name == "after_game":
                kwargs = {**kwargs, "progress": lambda *data: self.events.put(("progress", *data))}
            self._done(name, "ok", TASKS[name](**kwargs))
        except Exception as exc:  # noqa: BLE001
            log.exception("task %s failed", name)
            self._done(name, "error", dict(type=type(exc).__name__, message=applog.clean(str(exc))))


class Watcher(threading.Thread):
    """Puts ("wow", running) into `events` at start and on every change; checks every `every` seconds."""

    def __init__(self, events, every=0.5, check=None):
        super().__init__(name="wow-watcher", daemon=True)
        self.events = events
        self.every = every
        self.check = check
        self.state = "unset"
        self.stop = threading.Event()

    def run(self):
        check = self.check or _core().wow_running
        while True:
            try:
                started = time.monotonic()
                running = check()
                took = time.monotonic() - started
                if took > 1:
                    log.warning("process check took %.1f s", took)
                if running != self.state:
                    log.info("wow running=%s", running)
                    self.state = running
                    self.events.put(("wow", running))
            except Exception:  # noqa: BLE001 - never ends the watcher
                log.exception("process check failed")
            if self.stop.wait(self.every):
                return


def background(events, kind, fn, *args):
    """Short work (file list) in a thread; result as (kind, value) or (kind+'-error', message)."""
    def run():
        try:
            events.put((kind, fn(*args)))
        except Exception as exc:  # noqa: BLE001
            log.exception("%s failed", kind)
            events.put((kind + "-error", applog.clean(f"{type(exc).__name__}: {exc}")))
    threading.Thread(target=run, name=kind, daemon=True).start()


def drain(events):
    out = []
    while True:
        try:
            out.append(events.get_nowait())
        except queue.Empty:
            return out


def trace():
    return applog.clean(traceback.format_exc())
