"""QA-010: remove chosen kinds of old data from the archive, with a safety copy for 30 days.

What is removed and what stays
- Only events that already left the game file. SavedVariables are never written; newer events stay and can be removed
  later.
- A removed event leaves an empty placeholder (removed@1), so every other event keeps its number and every reference
  stays valid. Events that a kept event points to (an item, a character, a session) stay as well.
- The archive is built new beside the old one, verified completely and compared with it before the two change places.
  The old one becomes the safety copy. An interruption at any point leaves one complete archive (recover()).
- Removed combat logs are remembered by their checksum, so the next run does not take them in again.
- After KEEP_DAYS the safety copy goes, and with it the earlier states of the game file that still hold the data.
"""
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import shutil
import tempfile
import time

import archive_copy
import combatlog_vault as V
from journal_archive import (CONTEXT, PACKED, REMOVED, REMOVED_SOURCE, chain, compile_catalog, increments, packed, read_part, require,
                             safe_output, sha, write_part)

from repeats import REPEAT, SAME

KEEP_DAYS = 30
FOLDER = "Removed data"          # in the backup folder and in the combat log archive
RECEIPT = "receipt.json"
PENDING = "removal.json"         # in the archive folder while two folders change places
NOTE = "removed.json"            # beside the increments of a stream: how often it was changed
# kind shown to the owner -> event types (exact name, or every type that starts with it when it ends in ".")
TYPES = dict(
    raw=("event.", "state.", "diag.", "client."),
    movement=("movement.",),
    chat=("chat.message", "player.message", "game.notice"),
    players=("combat.player", "combat.presence", "group.", "inspect.", "who.result", "duel.state", "guild.roster"),
    collection=("achievement.", "statistic.", "collection.", "progress.", "character.collection"),
    addons=("addon.integration", "integration.status", "price.external"),
)
GROUPS = (*TYPES, "combatlog")
PLACEHOLDER = [REMOVED, False, 0, 0]
REFERENCES = {"ref", "refs"}


def group_of(catalog):
    """type -> group, only for types that may go."""
    found = {}
    for key in catalog:
        name = key.split("@")[0]
        for group, names in TYPES.items():
            if key not in CONTEXT and any(name.startswith(n) if n.endswith(".") else name == n for n in names):
                found[key] = group
    return found


def choose(catalog, rows, limit, before, groups):
    """Positions that may go, as a bytearray over the first `limit` rows, and what they amount to."""
    specs = compile_catalog(catalog)
    kinds = {k: g for k, g in group_of(catalog).items() if g in groups}
    # a repeated list (row.same@1) goes with the kind of the list it repeats
    lists = {seq: row[0] for seq, row in enumerate(rows, 1) if row[0] in REPEAT} if SAME in catalog else {}
    links = {k: [(i, kind) for i, (kind, _) in enumerate(spec, 4) if kind in REFERENCES] for k, spec in specs.items()}
    gone, needed = bytearray(limit), set()
    counts = {g: dict(rows=0, bytes=0, linked=0, newer=0) for g in groups if g != "combatlog"}
    seq = len(rows) + 1
    for row in reversed(rows):   # references point backwards: whoever needs a row was seen before it
        seq -= 1
        group = kinds.get(lists.get(row[4]) if row[0] == SAME else row[0])
        if group and row[1] is not False and row[1] < before:
            if seq > limit:
                counts[group]["newer"] += 1
            elif seq in needed:
                counts[group]["linked"] += 1
            else:
                gone[seq - 1] = 1
                counts[group]["rows"] += 1
                counts[group]["bytes"] += len(packed(row)) - len(packed(PLACEHOLDER))
                continue
        needed.discard(seq)
        needed.update(ref for ref in row[2:4] if ref)
        for at, kind in links[row[0]]:
            value = row[at]
            if value is not None:
                needed.update(value if kind == "refs" else (value,))
    return gone, counts


def note(folder):
    try:
        found = json.loads((Path(folder) / NOTE).read_text(encoding="utf-8"))
        return found if isinstance(found, dict) and type(found.get("generation")) is int else {"generation": 0, "edits": []}
    except (OSError, ValueError):
        return {"generation": 0, "edits": []}


def generation(stream, archive):
    return note(Path(archive) / stream)["generation"]


def _write(path, data):
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
    os.replace(tmp, path)


def _same_file(source, target):
    """The same bytes without a second copy where the drive allows it."""
    try:
        os.link(source, target)
    except OSError:
        shutil.copyfile(source, target)


def _build(stage, stream, catalog, rows, replace, edit, progress=None, *, placeholders=True):
    """One increment with every row of `rows`; replace(seq, row) gives the row to write."""
    folder = stage / "000001"
    folder.mkdir(parents=True)
    catalog = dict(catalog)
    if placeholders:
        catalog.setdefault(REMOVED, {"source": REMOVED_SOURCE, "fields": []})
    parts, changed = [], 0
    for i, (first, count, path, checksum) in enumerate(rows.parts, 1):
        if progress:
            progress(i - 1, len(rows.parts) * 2)
        batch = rows.part(i - 1)
        new = [replace(seq, row) for seq, row in enumerate(batch, first + 1)]
        differs = sum(a is not b for a, b in zip(batch, new))
        name = f"part-{i:06}.json"
        if differs:
            raw = packed(new)
            write_part(folder, name, raw)
            size, checksum, changed = len(raw), sha(raw), changed + differs
        else:
            size = len(read_part(path))
            _same_file(path, folder / (name + PACKED if path.suffix == PACKED else name))
        parts.append(dict(name=name, first=first + 1, count=count, bytes=size, sha256=checksum))
    manifest = dict(format=1, schema=1, rules=1, stream=stream, catalog=catalog, first=1, last=len(rows), parent=None,
                    parts=parts)
    (folder / "manifest.json").write_bytes(packed(dict(id=sha(packed(manifest)), manifest=manifest)))
    # read back completely, then row by row against the old archive
    _, same_stream, _, again = chain([folder])
    require(same_stream == stream and len(again) == len(rows), "The new archive is incomplete")
    for i in range(len(parts)):
        if progress:
            progress(len(parts) + i, len(parts) * 2)
        first = rows.parts[i][0]
        for seq, (old, new) in enumerate(zip(rows.part(i), again.part(i), strict=True), first + 1):
            require(packed(replace(seq, old)) == packed(new), "The new archive differs")
    _write(stage / NOTE, edit)
    return changed


def _swap(archive, stream, stage, old):
    """The stream's folder goes to `old`, `stage` takes its place. recover() finishes or undoes an interruption."""
    pending = archive / PENDING
    archive_copy.forget(stream, archive)        # it holds what is being removed; the next archiving writes it anew
    _write(pending, dict(stream=stream, stage=str(stage), old=str(old)))
    os.rename(archive / stream, old)
    os.rename(stage, archive / stream)
    pending.unlink()


def recover(archive):
    """After a crash between the two renames: the new folder takes its place, or everything stays as it was."""
    archive = Path(archive)
    pending = archive / PENDING
    if pending.exists():
        job = json.loads(pending.read_text(encoding="utf-8"))
        require(re.fullmatch(r"[a-zA-Z0-9_-]{1,120}", job["stream"]), "Streamkennung")
        target, stage, old = archive / job["stream"], Path(job["stage"]), Path(job["old"])
        if not target.exists():
            require(stage.is_dir() and old.is_dir(), "The archive is incomplete after an interruption")
            os.rename(stage, target)
        pending.unlink()
    if archive.is_dir():
        for left in archive.glob(".removing-*"):
            shutil.rmtree(left)


def receipts(backups):
    """Safety copies, newest first. A folder without a readable receipt is not ours to touch."""
    found = []
    folder = Path(backups) / FOLDER
    for path in sorted(folder.iterdir(), reverse=True) if folder.is_dir() else []:
        try:
            data = json.loads((path / RECEIPT).read_text(encoding="utf-8"))
            if data.get("format") == 1 and data["id"] == path.name and type(data["until"]) is int:
                found.append(data)
        except (OSError, ValueError, KeyError, TypeError, AttributeError):
            continue
    return found


def _logs(vault, before):
    """Archived combat logs finished before the limit: checksum -> entry."""
    out = {}
    for key, entry in V.load(vault)["files"].items():
        try:
            if datetime.fromisoformat(entry["modified"]).timestamp() < before:
                out[key] = entry
        except (KeyError, TypeError, ValueError):
            continue
    return out


def _originals(logs, entries, *, exact):
    """Files in the game's log folder with the same content; never the newest one."""
    files = V.sources(logs) if Path(logs).is_dir() else []
    newest = max(files, key=lambda p: p.stat().st_mtime) if files else None
    wanted = {(e["name"], e["size"]): k for k, e in entries.items()}
    for path in files:
        key = wanted.get((path.name, path.stat().st_size))
        if path != newest and key and (not exact or V.digest(path)[0] == key):
            yield path


def preview(journal, archive, logs, vault, before, groups=GROUPS):
    """What would go; changes nothing. journal: (stream, base, catalog, rows) or None without a journal."""
    out = dict(before=before, groups={}, logs=dict(files=0, bytes=0))
    groups = [g for g in GROUPS if g in set(groups)]
    if journal:
        stream, base, catalog, rows = journal
        _, counts = choose(catalog, rows, min(base, rows.archived if base else 0), before, groups)
        out["groups"] = counts
    if "combatlog" in groups:
        entries = _logs(vault, before)
        originals = list(_originals(logs, entries, exact=False))
        out["logs"] = dict(files=len(entries), bytes=sum(e["packed_size"] for e in entries.values())
                           + sum(p.stat().st_size for p in originals))
    return out


def remove(journal, archive, logs, vault, backups, before, groups, *, now=None, progress=None):
    """Returns the receipt, or None when nothing matches. WoW must be closed (the caller checks)."""
    groups = [g for g in GROUPS if g in set(groups)]
    require(groups, "Nothing chosen")
    now = int(time.time() if now is None else now)
    require(type(before) is int and 0 < before <= now, "Invalid date")
    archive, backups = safe_output(Path(archive)), Path(backups)
    recover(archive)
    name = datetime.fromtimestamp(now).strftime("%Y-%m-%d_%H-%M-%S")
    receipt = dict(format=1, id=name, at=now, until=now + KEEP_DAYS * 86400, before=before, groups=groups, stream=None,
                   rows=0, bytes=0, logs={})
    folder = backups / FOLDER / name
    require(not folder.exists(), "There is a safety copy from this second")

    gone = None
    if journal and journal[1]:
        stream, base, catalog, rows = journal
        gone, counts = choose(catalog, rows, min(base, rows.archived), before, groups)
        receipt.update(stream=stream, rows=sum(c["rows"] for c in counts.values()),
                       bytes=sum(c["bytes"] for c in counts.values()))
    entries = _logs(vault, before) if "combatlog" in groups else {}
    if not receipt["rows"] and not entries:
        return None
    folder.mkdir(parents=True)
    try:
        return _carry_out(folder, receipt, journal, gone, entries, archive, logs, vault, progress)
    except BaseException:
        recover(archive)
        if not (folder / "archive").exists() and not (Path(vault) / FOLDER / name).exists():
            shutil.rmtree(folder)    # nothing was changed yet
        raise


def _carry_out(folder, receipt, journal, gone, entries, archive, logs, vault, progress):
    name, now, before, groups = (receipt[k] for k in ("id", "at", "before", "groups"))
    _write(folder / RECEIPT, receipt)
    if receipt["rows"]:
        stream, base = journal[:2]
        archived = chain(increments(stream, archive), trust=True)
        require(len(archived[3]) >= base, "The archive does not cover all archived events")
        size = sum(p.stat().st_size for p in (archive / stream).rglob("*") if p.is_file())
        require(shutil.disk_usage(archive).free > size + 256 * 1024**2, "Not enough free space for the safety copy")
        stage = archive / f".removing-{name}"
        before_edit = note(archive / stream)
        edit = dict(generation=before_edit["generation"] + 1, edits=[*before_edit["edits"], dict(
            id=name, at=now, before=before, groups=groups, rows=receipt["rows"])])
        changed = _build(stage, stream, archived[2], archived[3],
                         lambda seq, row: PLACEHOLDER if seq <= len(gone) and gone[seq - 1] else row, edit, progress)
        require(changed == receipt["rows"], "The archive holds other events than the journal")
        _swap(archive, stream, stage, folder / "archive")
    if entries:
        _remove_logs(entries, logs, vault, name, receipt)
        _write(folder / RECEIPT, receipt)
    return receipt


def _remove_logs(entries, logs, vault, name, receipt):
    """The list of what went, the manifest, the files, and the game's own files last: each step can be repeated or undone."""
    vault = Path(vault)
    store = vault / FOLDER / name
    store.mkdir(parents=True)
    _write(store / "logs.json", entries)
    originals = list(_originals(logs, entries, exact=True))
    manifest = V.load(vault)
    for key in entries:
        manifest["files"].pop(key, None)
        manifest.setdefault("removed", {})[key] = name
    V.save(vault, manifest)
    for entry in entries.values():
        if (vault / entry["packed"]).exists():
            os.rename(vault / entry["packed"], store / entry["packed"])
    receipt["bytes"] += sum(e["packed_size"] for e in entries.values())
    for path in originals:
        key, size = V.digest(path)
        if key in entries and V.unpacked_digest(store / entries[key]["packed"]) == (key, size):
            path.unlink()
            receipt["bytes"] += size
    receipt["logs"] = {k: e["name"] for k, e in entries.items()}


def undo(archive, vault, backups, name, *, progress=None):
    """Brings the newest removal back: placeholders get their event again, combat logs their place."""
    archive, backups = safe_output(Path(archive)), Path(backups)
    recover(archive)
    known = receipts(backups)
    require(known and known[0]["id"] == name, "Only the newest removal can be undone")
    receipt, folder = known[0], backups / FOLDER / name
    if (folder / "archive").is_dir() and not (folder / "replaced").exists():  # else a run after an interruption
        stream = receipt["stream"]
        _, old_stream, _, old = chain(increments_of(folder / "archive"))
        _, _, catalog, rows = chain(increments(stream, archive), trust=True)
        require(old_stream == stream and len(old) <= len(rows), "The safety copy belongs to other data")

        def back(seq, row):
            return old[seq - 1] if row[0] == REMOVED and seq <= len(old) and old[seq - 1][0] != REMOVED else row
        state = note(archive / stream)
        edit = dict(generation=state["generation"] + 1, edits=[e for e in state["edits"] if e.get("id") != name])
        stage = archive / f".removing-{name}"
        _build(stage, stream, catalog, rows, back, edit, progress)
        discarded = folder / "replaced"
        _swap(archive, stream, stage, discarded)
    store = Path(vault) / FOLDER / name
    if store.is_dir():
        entries = json.loads((store / "logs.json").read_text(encoding="utf-8"))
        manifest = V.load(vault)
        for key, entry in entries.items():
            packed_file = store / entry["packed"]
            if packed_file.exists():
                require(V.unpacked_digest(packed_file) == (key, entry["size"]), "Combat log checksum")
                os.rename(packed_file, Path(vault) / entry["packed"])
            manifest["files"][key] = entry
            manifest.get("removed", {}).pop(key, None)
        V.save(vault, manifest)
        shutil.rmtree(store)
    shutil.rmtree(folder)
    return receipt


def increments_of(folder):
    return sorted(p for p in Path(folder).iterdir() if p.is_dir() and re.fullmatch(r"\d{6}", p.name))


def _drop_left_behind(vault, name):
    """Packed logs a crashed removal had no time to move: they are in no list any more."""
    try:
        entries = json.loads((vault / FOLDER / name / "logs.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return
    kept = {e["packed"] for e in V.load(vault)["files"].values()}
    for entry in entries.values():
        if entry["packed"] not in kept:
            (vault / entry["packed"]).unlink(missing_ok=True)


def purge(vault, backups, history, *, now=None, names=None):
    """Ends safety copies that are older than KEEP_DAYS (or named ones) and cleans earlier states of the game file."""
    now = int(time.time() if now is None else now)
    done, freed = [], 0
    for receipt in reversed(receipts(backups)):
        if receipt["until"] > now if names is None else receipt["id"] not in names:
            continue
        if history is not None and Path(history).is_file():
            import history_vault
            freed += history_vault.forget(history, receipt["at"], set(receipt["logs"]))
        _drop_left_behind(Path(vault), receipt["id"])
        for folder in (Path(vault) / FOLDER / receipt["id"], Path(backups) / FOLDER / receipt["id"]):
            if folder.is_dir():
                freed += sum(p.stat().st_size for p in folder.rglob("*") if p.is_file() and p.stat().st_nlink == 1)
                # the receipt goes last, so an interrupted run continues next time
                for child in sorted(folder.iterdir(), key=lambda p: p.name == RECEIPT):
                    shutil.rmtree(child) if child.is_dir() else child.unlink()
                folder.rmdir()
        done.append(receipt["id"])
    return dict(done=done, bytes=freed)
