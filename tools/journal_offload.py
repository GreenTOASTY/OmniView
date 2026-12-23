"""P5.32 Automatic relief of the OmniView SavedVariables file without loss.

After a session (WoW closed) this tool
1. reads a stable copy of the account file and the complete journal (archive + file),
2. appends every new event to the private journal archive and verifies the whole archive chain,
3. replaces the add-on's own data file OmniView/Journal/ArchiveReceipt.lua (published empty) with a
   receipt naming the whole segments older than the newest KEEP events, one checksum per segment.
In the next session the add-on recomputes each checksum over its own rows and removes only segments
that match exactly (Journal/Offload.lua). The productive SavedVariables are never written here.
"""
import argparse
from itertools import islice
import json
import os
from pathlib import Path
import re
import tempfile
import time

from backup_paths import OLD_NAME, closed, game_folder
from economy_audit import stable_copies
from journal_archive import (ARCHIVE_ROOT, REMOVED, SEGMENT, Rows, chain, increments, kept_contract, packed, parse_saved, publish_new, require,
                             root_journal, safe_output, sha, with_removed, write_part)
from savedvariables import Reader, bounded, read

GAME = game_folder()
RECEIPT = Path("OmniView/Journal/ArchiveReceipt.lua")
# R4-168 (19.12.2026): every add-on update replaced the receipt above with the empty published file, so the prepared
# relief was lost and the save file kept growing. The same receipt now also lies in the Companion's own data add-on
# OmniView_History (Receipt.lua, global OmniViewReceipt), which no add-on update touches.
SHARED_RECEIPT = "Receipt.lua"
SHARED_HEAD = b"-- Written by the OmniView Companion"
STORAGE_KEYS = ("measuredAt", "saves", "combat", "archiveBytes", "historyBytes", "vault", "sqlite", "zipBytes", "combatCache", "diskBytes", "accountBytes", "accountThrough", "pcRam", "pcRamAvailable",
                "combatArchive", "textBytes", "reportBytes", "backupBytes", "programBytes")
# 50,000 since 11.12.2026: about 1.75 distinct values per event keep the game file well below the client's
# load limit of 262,143 distinct values (PERFORMANCE.md, P6.3); Forecast.DEFAULT_KEEP is the same value
KEEP = 50_000
P1, P2 = 2147483647, 2147483629


def encode(value, out):
    """Canonical encoding shared with Journal/Store.lua (Store:Feed)."""
    if value is None:
        out.append(b"n")
    elif value is False:
        out.append(b"f")
    elif value is True:
        out.append(b"t")
    elif isinstance(value, (int, float)):
        out.append(b"d" + format(value, ".17g").encode() + b";")
    elif isinstance(value, str):
        raw = value.encode("utf-8", "surrogateescape")
        out.append(b"s" + str(len(raw)).encode() + b":" + raw)
    else:
        out.append(b"l" + str(len(value)).encode() + b":")
        for v in value:
            encode(v, out)


def segment_sum(rows):
    """Checksum of one segment as Store.SumText: two remainders of the bytes read as a base-256
    number, and the byte count."""
    h1 = h2 = total = 0
    for row in rows:
        out = []
        for v in row:
            encode(v, out)
        out.append(b"|")
        raw = b"".join(out)
        n = int.from_bytes(raw, "big")
        h1 = (h1 * pow(256, len(raw), P1) + n) % P1
        h2 = (h2 * pow(256, len(raw), P2) + n) % P2
        total += len(raw)
    return f"{h1}:{h2}:{total}"


def lua_string(value):
    require(re.fullmatch(r"[A-Za-z0-9_:.-]*", value) is not None, "Unexpected character in the receipt")
    return '"' + value + '"'


def shown_path(path, home=None):
    """A folder as the storage page may show it: the user folder as %USERPROFILE%, or None if a name is left."""
    home = Path.home() if home is None else Path(home)
    text = str(path)
    if text.casefold() == str(home).casefold() or text.casefold().startswith(str(home).casefold() + os.sep):
        text = "%USERPROFILE%" + text[len(str(home)):]
    if home.name and home.name.casefold() in text.casefold():
        return None
    if len(text) > 200 or any(ord(c) < 32 or c in '"|' for c in text):
        return None
    return text


def paths_lua(paths):
    """One Lua line with the shown folders; empty when there is none."""
    fields = [f'{key}="' + text.replace("\\", "\\\\") + '"' for key, text in sorted((paths or {}).items())
              if re.fullmatch(r"[a-z]+", key) and text]
    return "ns.StoragePaths={" + ",".join(fields) + "}\n" if fields else ""


def session_spans(rows, through):
    """R4-174: first time, last time and last row number of every session that began in rows 1..through, for the session list in the game."""
    spans = {}
    for seq, row in enumerate(rows, 1):
        at, session = row[1], row[2]
        if type(at) is not int or type(session) is not int or not 0 < session <= through or row[0] == REMOVED:
            continue
        span = spans.get(session)
        if span is None:
            spans[session] = [at, at, seq]
        else:
            span[0], span[1], span[2] = min(span[0], at), max(span[1], at), seq
    return spans


def sessions_lua(receipt):
    if receipt.get("sessions") is None:
        return ""
    spans = ",".join(f"[{int(s)}]={{{int(a)},{int(b)},{int(n)}}}" for s, (a, b, n) in sorted(receipt["sessions"].items()))
    return (f"ns.ArchivedSessions={{stream={lua_string(receipt['stream'])},through={int(receipt['through'])},"
            f"spans={{{spans}}}}}\n")


def receipt_lua(receipt):
    checks = ",".join(f"[{g}]={lua_string(v)}" for g, v in sorted(receipt["checks"].items()))
    measurement = receipt.get("storage")
    fields = ""
    if measurement:
        values = ",".join(f"{key}={measurement[key]}" for key in STORAGE_KEYS if key in measurement
                          and type(measurement[key]) is int and 0 <= measurement[key] < 2**53)
        fields = f"ns.StorageReceipt={{version=1,{values}}}\n"
    return ("local _,ns=...\n-- Local receipt of tools/journal_offload.py, data only (P5.32).\n"
            f"ns.ArchiveReceipt={{version=1,stream={lua_string(receipt['stream'])},through={receipt['through']},"
            f"archive={lua_string(receipt['archive'])},checks={{{checks}}}}}\n"
            # what this Companion reads in the save file: 2 = compressed segments (DRP2, R4-171 step 32.4);
            # rows = events in the archive: only those may be referred to by a repeated list (row.same@1)
            f"ns.CompanionReads={{packs=2,stream={lua_string(receipt['stream'])},rows={int(receipt.get('rows', 0))}}}\n" + fields + paths_lua(receipt.get("paths"))
            + sessions_lua(receipt))


def shared_receipt_lua(receipt):
    """R4-168: the receipt for the data add-on: one global table, data only."""
    body = receipt_lua(receipt).split("\n", 2)[2]
    parts = []
    for line in body.splitlines():
        for key, name in (("ns.ArchiveReceipt=", "archive"), ("ns.StorageReceipt=", "storage"), ("ns.StoragePaths=", "paths"),
                          ("ns.CompanionReads=", "reads"),
                          ("ns.ArchivedSessions=", "sessions")):
            if line.startswith(key):
                parts.append(name + "=" + line[len(key):])
    return ("-- Written by the OmniView Companion (P5.32, R4-168): archive receipt, data only.\n"
            "OmniViewReceipt={" + ",".join(parts) + "}\n")


def write_shared_receipt(addons, receipt):
    """R4-168: the receipt in OmniView_History, where add-on updates do not reach. Only for an add-on that reads it
    there (shared data add-on); never over a file the Companion did not write."""
    import game_data
    addons = Path(addons)
    if not game_data.shared(addons):
        return None
    folder = addons / game_data.DATA
    if folder.is_symlink() or folder.is_junction():
        raise ValueError("The data folder is a link")
    folder.mkdir(exist_ok=True)
    target, tmp = folder / SHARED_RECEIPT, folder / ("." + SHARED_RECEIPT + ".tmp")
    if target.exists() and not target.read_bytes()[:200].startswith(SHARED_HEAD):
        raise ValueError("Unknown receipt file in the data folder")
    try:
        tmp.write_bytes(shared_receipt_lua(receipt).encode("utf-8"))
        os.replace(tmp, target)
    finally:
        tmp.unlink(missing_ok=True)
    game_data.refresh(addons, game_data.DATA)
    return target


def write_receipt(addons, receipt):
    """Replace only the add-on's receipt file, atomically. The add-on folder must already exist."""
    addons = Path(addons).resolve()
    require(addons.is_dir() and addons.name.casefold() == "addons", "AddOns folder missing")
    target = addons / RECEIPT
    folder = target.parent
    require(folder.is_dir() and not any(p.is_symlink() or p.is_junction() for p in (addons / "OmniView", folder)),
            "The OmniView add-on is missing or a link")
    tmp = folder / ".ArchiveReceipt.lua.tmp"
    try:
        tmp.write_bytes(receipt_lua(receipt).encode("utf-8"))
        os.replace(tmp, target)
    finally:
        tmp.unlink(missing_ok=True)
    write_shared_receipt(addons, receipt)
    return target


def archive_stamps(parts):
    stamps = []
    for folder in parts:
        for path in [folder / "manifest.json", *sorted(folder.glob("part-*"))]:
            info = path.stat()
            stamps.append((path, info.st_size, info.st_mtime_ns, info.st_ctime_ns, info.st_ino))
    return stamps


def archive_snapshot(stream, archive):
    parts = increments(stream, archive)
    stamps = archive_stamps(parts)
    checked = chain(parts, trust=True) if parts else None
    require(archive_stamps(parts) == stamps, "The archive changed while it was read")
    return parts, checked, stamps


def tail_rows(rows, start):
    return rows.span(start, len(rows)) if isinstance(rows, Rows) else islice(rows, start, None)


def archive_rows(stream, catalog, rows, archive, *, snapshot=None):
    """Append the events not yet archived as a new increment and verify the whole chain."""
    folder = safe_output(Path(archive)) / stream
    folder.mkdir(parents=True, exist_ok=True)
    parts, checked, stamps = archive_snapshot(stream, archive) if snapshot is None else snapshot

    def unchanged():
        require(increments(stream, archive) == parts and archive_stamps(parts) == stamps,
                "The archive changed while it was checked")

    unchanged()
    start, parent = 0, None
    if checked is not None:
        parent, prior_stream, prior_catalog, prior = checked
        require(prior_stream == stream and kept_contract(prior_catalog, catalog), "Incompatible archive")
        require(len(prior) <= len(rows), "The archive holds more events than the journal")
        # an archived event must never change; a rolled-back save file would show up here
        start = len(prior)
        # rows read from this very archive need no comparison with themselves
        same = rows.archived if isinstance(rows, Rows) and rows.parts == prior.parts else 0
        catalog = with_removed(prior_catalog, catalog)
        # an older save file may still hold events the owner removed from the archive since
        require(all(a is b or a[0] == REMOVED or packed(a) == packed(b) for a, b in zip(islice(tail_rows(prior, same), start - same),
                                                                     tail_rows(rows, same))),
                "Different content for the same event")
        if start == len(rows):
            return parent, len(parts)
    if start < len(rows):
        name = f"{len(parts) + 1:06}"

        def build(stage):
            manifest_parts = []
            for i, offset in enumerate(range(start, len(rows), SEGMENT), 1):
                raw = packed(rows[offset:offset + SEGMENT])
                part = f"part-{i:06}.json"
                write_part(stage, part, raw)
                manifest_parts.append(dict(name=part, first=offset + 1, count=len(rows[offset:offset + SEGMENT]),
                                           bytes=len(raw), sha256=sha(raw)))
            manifest = dict(format=1, schema=1, rules=1, stream=stream, catalog=catalog, first=start + 1,
                            last=len(rows), parent=parent, parts=manifest_parts)
            aid = sha(packed(manifest))
            (stage / "manifest.json").write_bytes(packed(dict(id=aid, manifest=manifest)))
            verified, _, _, archived = chain([stage], verified_prefix=checked)
            require(verified == aid and len(archived) == len(rows)
                    and all(packed(a) == packed(b) for a, b in zip(tail_rows(archived, start), tail_rows(rows, start))),
                    "Archive and journal differ")
            unchanged()
            return verified
        return publish_new(folder / name, build), len(parts) + 1
    raise ValueError("No events to archive")


def plan(stream, base, rows, aid, keep=KEEP):
    """Whole segments older than the newest `keep` events; never fewer than already offloaded."""
    through = max(base, (max(len(rows) - keep, 0) // SEGMENT) * SEGMENT)
    checks = {g: segment_sum(rows[(g - 1) * SEGMENT:g * SEGMENT]) for g in range(base // SEGMENT + 1, through // SEGMENT + 1)}
    return dict(stream=stream, through=through, archive=aid[:16], checks=checks)


def pending_release(addons, stream, base, rows, archive=ARCHIVE_ROOT):
    """Count still-present rows covered by a receipt for this exact saved journal."""
    try:
        receipt = None
        try:  # R4-168: the copy in the data add-on survives add-on updates
            import game_data
            text = bounded(Path(addons) / game_data.DATA / SHARED_RECEIPT, 1024 * 1024).decode("utf-8-sig")
            line = next(line for line in text.splitlines() if line.startswith("OmniViewReceipt="))
            receipt = (Reader(line).roots()["OmniViewReceipt"] or {}).get("archive")
        except (OSError, ValueError, StopIteration, KeyError, TypeError, AttributeError):
            receipt = None
        if receipt is None:
            text = bounded(Path(addons) / RECEIPT, 1024 * 1024).decode("utf-8-sig")
            line = next(line for line in text.splitlines() if line.startswith("ns.ArchiveReceipt="))
            receipt = Reader(line.removeprefix("ns.")).roots()["ArchiveReceipt"]
        if not isinstance(receipt, dict) or type(receipt.get("version")) is not int or receipt["version"] != 1:
            return 0
        if receipt.get("stream") != stream or not isinstance(stream, str) or not re.fullmatch(r"[A-Za-z0-9_:-]+", stream):
            return 0
        through, checks, archive_id = receipt.get("through"), receipt.get("checks"), receipt.get("archive")
        if type(through) is not int or not base < through < base + len(rows) or through % SEGMENT:
            return 0
        if not isinstance(checks, dict) or not isinstance(archive_id, str) or not re.fullmatch(r"[a-f0-9]{16}", archive_id):
            return 0
        segments = range(base // SEGMENT + 1, through // SEGMENT + 1)
        for g in segments:
            start, end = (g - 1) * SEGMENT - base, g * SEGMENT - base
            if checks.get(g) != segment_sum(rows[start:end]):
                return 0

        _, verified, _ = archive_snapshot(stream, archive)
        if not verified or verified[0][:16] != archive_id or len(verified[3]) < through:
            return 0
        if any(segment_sum(verified[3][(g - 1) * SEGMENT:g * SEGMENT]) != checks[g] for g in segments):
            return 0
        return through - base
    except (OSError, ValueError, StopIteration, KeyError, TypeError):
        return 0


def keep_for(db, rows, default=KEEP, now=None):
    """P6.9 retention chosen in the game (OmniViewDB.retention): how many of the newest events stay in the
    game file. Only archived events can leave it (the receipt names verified archive segments only).
    mode "events": the newest `events`; mode "days": every event of the last `days` days; anything else:
    the default. Never fewer than one segment."""
    import time as _time
    r = db.get("retention") if isinstance(db, dict) else None
    if not isinstance(r, dict):
        return default
    if r.get("mode") == "events" and isinstance(r.get("events"), int) and r["events"] > 0:
        return max(r["events"], SEGMENT)
    if r.get("mode") == "days" and isinstance(r.get("days"), int) and r["days"] > 0:
        limit = (now or _time.time()) - r["days"] * 86400
        keep = 0
        for row in reversed(rows):
            at = row[1]
            if isinstance(at, (int, float)) and at is not True and at < limit:
                break
            keep += 1
        return max(keep, SEGMENT)
    return default


def allocated(path, info):
    """Bytes the file occupies on its volume (cluster-rounded, NTFS compression and sparse files honoured).

    Returns None when the platform cannot tell; callers then omit the physical total.
    """
    blocks = getattr(info, "st_blocks", None)
    if blocks is not None:
        return blocks * 512
    if os.name != "nt":
        return None
    import ctypes
    from ctypes import wintypes
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    high = wintypes.DWORD(0)
    kernel.GetCompressedFileSizeW.restype = wintypes.DWORD
    kernel.GetCompressedFileSizeW.argtypes = [wintypes.LPCWSTR, ctypes.POINTER(wintypes.DWORD)]
    low = kernel.GetCompressedFileSizeW(str(path), ctypes.byref(high))
    if low == 0xFFFFFFFF and ctypes.get_last_error() != 0:
        return None
    size = (high.value << 32) + low
    anchor = os.path.splitdrive(os.path.abspath(path))[0] + "\\"
    spc, bps, free, total = (wintypes.DWORD() for _ in range(4))
    if not kernel.GetDiskFreeSpaceW(anchor, *(ctypes.byref(v) for v in (spc, bps, free, total))):
        return None
    cluster = spc.value * bps.value
    return -(-size // cluster) * cluster if cluster else size


def physical_memory():
    """Total and available physical memory in bytes."""
    import sys
    if sys.platform == "win32":
        import ctypes
        class Memory(ctypes.Structure):
            _fields_ = [("length", ctypes.c_uint32), ("load", ctypes.c_uint32),
                        ("total", ctypes.c_uint64), ("available", ctypes.c_uint64), ("unused", ctypes.c_uint64 * 5)]
        value = Memory()
        value.length = ctypes.sizeof(value)
        if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(value)):
            return value.total, min(value.available, value.total)


# Exports carry the owner's own name prefix (R4-91); the Companion's fixed endings still identify them.
# Every name holds the account digest, also one from the owner's own pattern.
EXPORT_NAME = re.compile(r"(?<![0-9a-f])[0-9a-f]{16}(?![0-9a-f]).*\.(sqlite|sqlite\.zip|txt)$"
                         r"| \d{4}-\d\d-\d\d_\d\d-\d\d-\d\d(_\d+)? .+\.txt$")


def walk_files(folder):
    """Every file below a folder. Links and junctions to other places are not followed."""
    if folder is None:
        return
    for base, _, names in os.walk(folder):
        for name in names:
            yield Path(base) / name


def own_outputs(folder, dedicated):
    """Files the Companion wrote. A folder the user chose may hold other files, which are never counted."""
    if dedicated:
        yield from walk_files(folder)
        return
    for path in (Path(folder).iterdir() if Path(folder).is_dir() else ()):
        if (path.name.endswith((".sqlite", ".sqlite.zip", ".txt", ".json", ".log"))
                and (path.name.startswith(("OmniView", OLD_NAME)) or EXPORT_NAME.search(path.name))):
            yield path


def measure_storage(game, archive, vault, exports, stream, *, combat_cache=None, places=None):
    """Sum sizes of local regular files by role, counting hard-linked files once.

    places (optional): exports and reports as [(folder, dedicated)], combat_archive, backups and home
    as folders, programs as a list. Every file belongs to the first role that claims it, so nested
    folders never count twice and everything left over still appears (backupBytes, programBytes).

    Source metadata stays local. Vault entries share compressed chunks: count only its
    container. A measurement is absent when a source cannot be read.
    """
    import stat
    from history_vault import sources
    from journal_history import DATA, FOLDER, TOC_FILE, CHAT_FOLDER, CHAT_DATA, CHAT_TOC

    def files(pattern):
        return list(game.glob(pattern))

    def saved():
        return [path for role, path in sources(game).items() if role.startswith("WTF/")]

    def archive_files():
        if stream is None:  # the Companion's overview counts the archive of every journal
            return list(walk_files(archive))
        return [path for directory in increments(stream, archive)
                for path in [directory / "manifest.json", *directory.glob("part-*.json*")]]

    def history():
        folder = game / "Interface/AddOns" / FOLDER
        chat = folder.parent / CHAT_FOLDER
        return ([folder / DATA, folder / TOC_FILE, chat / CHAT_DATA, chat / CHAT_TOC]
                + files("Interface/AddOns/OmniView_Track_????????/Track.lua")
                + files("Interface/AddOns/OmniView_Track_????????/*.toc")
                + files("Interface/AddOns/OmniView_Raw_*/Raw.lua")
                + files("Interface/AddOns/OmniView_Raw_*/*.toc")
                + files("Interface/AddOns/OmniView_History_*/Part.lua")
                + files("Interface/AddOns/OmniView_History_*/*.toc")
                + files("Interface/AddOns/OmniView_Log_????????/Events.lua")
                + files("Interface/AddOns/OmniView_Log_????????/*.toc")
                + files("Interface/AddOns/OmniView_*_Packed?/*.lua")
                + files("Interface/AddOns/OmniView_*_Packed?/*.toc")
                + files("Interface/AddOns/OmniView_CombatLog/CombatLog.lua")
                + files("Interface/AddOns/OmniView_CombatLog/FarmValues.lua")
                + files("Interface/AddOns/OmniView_CombatLog/Damage.lua")
                + files("Interface/AddOns/OmniView_FarmValues/FarmValues.lua"))

    places = places or {}
    outputs = places.get("exports") or ([(exports, False)] if exports is not None else [])

    def written(test):
        return [path for folder, dedicated in outputs for path in own_outputs(folder, dedicated) if test(path.name)]

    def leftovers():
        folders = [places.get("home"), *places.get("programs", ()), *files("Interface/AddOns/OmniView*")]
        return [path for folder in folders for path in walk_files(folder)]

    seen = set()
    measured = dict(measuredAt=int(time.time()))
    disk = [0, True]  # physical bytes of every counted file, still exact?

    def measure(key, paths):
        candidates = set()
        total = 0
        physical = []
        try:
            for path in paths():
                try:
                    info = path.stat(follow_symlinks=False)
                except FileNotFoundError:
                    continue
                if not stat.S_ISREG(info.st_mode):
                    continue
                identity = (info.st_dev, info.st_ino) if info.st_ino else path.resolve()
                if identity not in seen and identity not in candidates:
                    candidates.add(identity)
                    total += info.st_size
                    used = allocated(path, info)
                    if used is None:
                        disk[1] = False
                    else:
                        physical.append(used)
        except (OSError, ValueError):
            disk[1] = False
            return
        seen.update(candidates)
        measured[key] = total
        disk[0] += sum(physical)

    measure("saves", saved)
    measure("combat", lambda: files("Logs/WoWCombatLog*.txt"))
    measure("archiveBytes", archive_files)
    measure("historyBytes", history)
    measure("vault", lambda: [vault])
    if outputs:
        measure("sqlite", lambda: written(lambda name: name.endswith(".sqlite")))
        measure("zipBytes", lambda: written(lambda name: name.endswith(".zip")))
        measure("textBytes", lambda: written(lambda name: not name.endswith((".sqlite", ".zip"))))
    if combat_cache is not None:
        measure("combatCache", lambda: list(combat_cache.glob("*.sqlite")))
    if places:
        measure("combatArchive", lambda: walk_files(places.get("combat_archive")))
        measure("reportBytes", lambda: [path for folder, dedicated in places.get("reports", ())
                                        for path in own_outputs(folder, dedicated)])
        measure("backupBytes", lambda: walk_files(places.get("backups")))
        measure("programBytes", leftovers)
    if disk[1]:
        measured["diskBytes"] = disk[0]
    ram = physical_memory()
    if ram:
        measured["pcRam"], measured["pcRamAvailable"] = ram
    return measured


def seed_from_vault(stream, base, archive, vault):
    """R4-166 (18.12.2026): the game removed its oldest events because the file was full ("journal.removed", reason
    auto) before the Companion had ever archived them. The byte-exact save copies in the vault still hold them:
    the newest copy of the same journal that starts at event 1 and covers the removed range becomes the first
    archive increment. Returns dict(snapshot, events) or None when there was nothing to do or nothing fit."""
    if not base or vault is None or not Path(vault).is_file() or increments(stream, archive):
        return None
    from history_vault import account_journals, restore_file
    from journal_archive import from_saved
    with tempfile.TemporaryDirectory(prefix=".omniview-seed-") as tmp:
        for i, (sid, name) in enumerate(account_journals(vault)):
            copy = restore_file(vault, sid, name, Path(tmp) / f"{i}.lua")
            db = read(copy).get("OmniViewDB")
            copy.unlink()
            if not isinstance(db, dict) or "reloaded" not in db:
                continue
            parsed = parse_saved(db["reloaded"])
            old_stream, _, old_base, _, old_rows = parsed
            if old_stream != stream or old_base != 0 or len(old_rows) < base:
                continue
            _, catalog, rows = from_saved(db["reloaded"], archive, parsed=parsed)
            archive_rows(stream, catalog, list(rows), archive)
            return dict(snapshot=sid, events=len(rows))
    return None


def removed_through(catalog, rows):
    """Highest event number the game itself removed for good ("journal.removed", file full or by hand), 0 if none."""
    fields = (catalog.get("journal.removed@1") or {}).get("fields") or []
    names = [str(f).split(":", 1)[0] for f in fields]
    if "through" not in names:
        return 0
    at = 4 + names.index("through")
    return max((r[at] for r in rows if r and r[0] == "journal.removed@1" and len(r) > at and isinstance(r[at], int)),
               default=0)


def seed_removed(stream, catalog, base, pinned, rows, archive):
    """R4-166: no copy holds the events the game removed before the Companion first ran. The game recorded the
    removal, so they are gone by the owner's setting, not by a fault: they enter the archive as empty
    placeholders (numbers kept, pinned events with their kept content), and the Companion works on instead of
    stopping at every run. Returns the number of placeholders or None when the removal is not recorded."""
    if not base or increments(stream, archive) or removed_through(catalog, rows) < base:
        return None
    from journal_archive import REMOVED, REMOVED_SOURCE
    catalog = dict(catalog)
    catalog.setdefault(REMOVED, {"source": REMOVED_SOURCE, "fields": []})
    prefix = [list(pinned[seq]) if seq in pinned else [REMOVED, False, 0, 0] for seq in range(1, base + 1)]
    archive_rows(stream, catalog, prefix, archive)
    return base


def offload(account_file, addons, archive=ARCHIVE_ROOT, keep=KEEP, *, storage=None, paths=None, vault=None, progress=None):
    """One account file copy -> archive increment, verified chain, receipt. Returns a summary."""
    roots = read(account_file)
    db = roots.get("OmniViewDB")
    require(isinstance(db, dict) and "reloaded" in db, "Account journal missing")
    from journal_archive import from_saved
    import data_removal
    parsed = parse_saved(db["reloaded"])
    stream, catalog, base, _, _ = parsed
    data_removal.recover(archive)
    import archive_copy
    healed = archive_copy.heal(stream, archive)
    seeded = seed_from_vault(stream, base, archive, vault)
    if seeded is None:
        placeholders = seed_removed(stream, parsed[1], base, parsed[3], parsed[4], archive)
        seeded = dict(snapshot=None, events=0, placeholders=placeholders) if placeholders else None
    # R4-176: older archives take the form of this version: packed files, older row formats. Nothing is lost by it.
    import journal_upgrade
    upgraded = journal_upgrade.run(archive, stream, base, catalog, progress=progress)
    snapshot = archive_snapshot(stream, archive)
    _, catalog, rows = from_saved(db["reloaded"], archive, parsed=parsed, verified_prefix=snapshot[1])
    aid, parts = archive_rows(stream, catalog, rows, archive, snapshot=snapshot)
    # The second copy is there before the game may drop these events. A full or failing drive never stops the work.
    try:
        copied = archive_copy.sync(stream, archive)
    except OSError as error:
        copied = None
        archive_copy.log.warning("second copy of the archive: %s", error)
    receipt = plan(stream, base, rows, aid, keep_for(db, rows, keep))
    # Prepare the in-game history before allowing the game to relieve the file.
    from journal_history import write_history
    history = write_history(addons, stream, catalog, rows, receipt["through"],
                            generation=data_removal.generation(stream, archive))
    if storage is not None:
        # Separate the exact account copy from the combined disk total. No file names in the receipt.
        receipt["storage"] = dict(storage(stream), accountBytes=Path(account_file).stat().st_size,
                                  accountThrough=len(rows))
    receipt["paths"] = paths
    receipt["rows"] = len(rows)
    receipt["sessions"] = session_spans(rows, receipt["through"])
    write_receipt(addons, receipt)
    return dict(stream=stream[:12], events=len(rows), archived=len(rows), increments=parts, in_file_from=base + 1,
                seeded=seeded, upgraded=upgraded, healed=healed, copied=copied,
                release_through=receipt["through"], segments=len(receipt["checks"]), receipt=RECEIPT.as_posix(),
                history=history and history["bytes"])


def main(game=GAME, archive=None, keep=KEEP, *, vault=None, exports=None, combat_cache=None, backup_progress=None, places=None, upgrade_progress=None, combat_vault=None):
    closed()
    from backup_paths import backup_folder, journal_archive
    from history_vault import backup

    if archive is None or vault is None:
        folder = backup_folder()
        archive = journal_archive(folder) if archive is None else archive
        vault = folder / "history.sqlite" if vault is None else vault
    # byte-exact copy of the save files and combat logs as they are before any relief
    snapshot = backup(game, vault, progress=backup_progress, combat_vault=combat_vault)
    if backup_progress is not None:
        backup_progress(None, None)
    with tempfile.TemporaryDirectory(prefix=".omniview-offload-") as tmp:
        journals = []
        for path, (copy, _) in stable_copies(game / "WTF", Path(tmp)).items():
            roots = read(copy)
            if (path.parent.parent.parent == game / "WTF/Account" and isinstance(roots.get("OmniViewDB"), dict)
                    and "reloaded" in roots["OmniViewDB"]):
                journals.append(copy)
        require(len(journals) <= 1, "More than one account journal: the receipt would be ambiguous")
        def storage(stream):
            return measure_storage(game, archive, vault, exports, stream, combat_cache=combat_cache, places=places)

        # QA-061: the storage page in the game names the folders, without the Windows user name
        shown = dict(archive=shown_path(Path(vault).resolve().parent),
                     exports=shown_path(Path(exports).resolve()) if exports is not None else None)
        results = [offload(copy, game / "Interface/AddOns", archive, keep, storage=storage, paths=shown, vault=vault,
                           progress=upgrade_progress)
                   for copy in journals]
    for r in results:
        r["vault_snapshot"] = snapshot
    return results


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--game", type=Path, default=GAME)
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--keep", type=int, default=KEEP, help="neueste Ereignisse, die in der Spieldatei bleiben")
    args = parser.parse_args()
    for r in main(args.game, args.archive, args.keep):
        print(json.dumps(r, ensure_ascii=False))
