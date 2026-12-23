"""R4-226: the newest results of the running combat log for the game, without restarting it.

The game knows only add-ons that were there when it started, and opens each load-on-demand add-on once until the next
/reload, but it reads the file at that moment. So SLOTS small add-ons wait, all with the same newest content (one file
on the disk, linked into every folder); OmniView opens the next one after a fight (Workspace/LiveLog.lua).

Content: every result from the first minute of the running log on (`cut`; OmniView leaves out the rows of the prepared
files from there on, so nothing counts twice) and its newest single events. Data only, private, never published.
"""
import hashlib
import json
import os
import shutil
import time
from datetime import datetime
from pathlib import Path

from journal_archive import require
from journal_history import pack_bytes

SLOTS = 8
NAME, DATA, BEAT = "OmniView_Live%d", "Live.lua", "Beat.lua"
SIGN = b"-- OmniView private running combat log v1\n"
MARKER = "L.SLOTS=%d" % SLOTS
BEAT_MARKER = "L.BEAT=1"                # R4-265: OmniView reads the heartbeat of the Companion with every slot
BEAT_SIGN = b"-- OmniView heartbeat of the Companion v1\n"
EVENTS = "Combat events live.bin"      # cache: packed blocks of the running log and how far it was read
MAX_BYTES = 3 * 1024 * 1024            # single events kept for the game: the newest ones
EMPTY = SIGN + b"OmniViewLive={version=1}\n"


def supported(addons):
    reader = Path(addons) / "OmniView" / "Workspace" / "LiveLog.lua"
    return reader.is_file() and MARKER in reader.read_text(encoding="utf-8")


def toc(slot):
    from game_data import place
    return ("## Interface: 16001\n## Title: OmniView - Running combat log %d\n## Title-deDE: OmniView - Laufendes Kampflog %d\n"
            "%s## Notes: Data only, created by the Companion, read on demand\n"
            "## Notes-deDE: Nur Daten, vom Companion erzeugt, bei Bedarf gelesen\n"
            "## Dependencies: OmniView\n## LoadOnDemand: 1\n%s\n%s\n" % (slot, slot, place(NAME % slot), DATA, BEAT)).encode()


def write(addons, content):
    """Every slot gets this content. Each file is replaced in one step, so the game never reads half of it."""
    addons = Path(addons)
    folders = [addons / (NAME % slot) for slot in range(1, SLOTS + 1)]
    for folder in folders:
        require(not folder.is_symlink() and not folder.is_junction(), "The live folder is a link")
        target = folder / DATA
        require(not target.is_symlink(), "The live file is a link")
        if target.exists():
            with target.open("rb") as file:
                require(file.read(len(SIGN)) == SIGN, "Unknown file in the live folder")
    source = None
    for slot, folder in enumerate(folders, 1):
        folder.mkdir(exist_ok=True)
        if not (folder / BEAT).exists():            # named in the manifest, so it is always there
            (folder / BEAT).write_bytes(BEAT_SIGN)
        manifest = folder / (folder.name + ".toc")
        text = toc(slot)
        if not manifest.is_file() or manifest.read_bytes() != text:
            part = folder / ("." + manifest.name + ".tmp")
            part.write_bytes(text)
            os.replace(part, manifest)
        target, part = folder / DATA, folder / ("." + DATA + ".tmp")
        part.unlink(missing_ok=True)
        try:
            if source is None:
                part.write_bytes(content)
            else:
                try:
                    os.link(source, part)
                except OSError:
                    shutil.copyfile(source, part)
            os.replace(part, target)
            source = source or target
        finally:
            part.unlink(missing_ok=True)


def beat(addons, version, seen, interface=1, closed=False):
    """R4-265: the heartbeat in every slot, so OmniView can look again while the game runs."""
    addons = Path(addons)
    reader = addons / "OmniView" / "Workspace" / "LiveLog.lua"
    if not supported(addons) or BEAT_MARKER not in reader.read_text(encoding="utf-8"):
        return False
    if not all((addons / (NAME % slot) / DATA).is_file() for slot in range(1, SLOTS + 1)):
        write(addons, EMPTY)                        # the next start of the game knows them
    text = BEAT_SIGN + b'OmniViewBeat={version="%s",seen=%d,interface=%d%s}\n' % (
        version.encode(), seen, interface, b",closed=true" if closed else b"")
    for slot in range(1, SLOTS + 1):
        folder = addons / (NAME % slot)
        target, part = folder / BEAT, folder / ("." + BEAT + ".tmp")
        require(not folder.is_symlink() and not folder.is_junction() and not target.is_symlink(), "The live folder is a link")
        if target.exists():
            with target.open("rb") as file:
                require(file.read(len(BEAT_SIGN)) == BEAT_SIGN, "Unknown file in the live folder")
        part.write_bytes(text)
        os.replace(part, target)
        manifest = folder / (folder.name + ".toc")
        if not manifest.is_file() or manifest.read_bytes() != toc(slot):
            tmp = folder / ".beat.toc.tmp"
            tmp.write_bytes(toc(slot))
            os.replace(tmp, manifest)
    return True


def clear(addons):
    """After playing the prepared files hold everything; the slots stay, so the next start of the game knows them."""
    addons = Path(addons)
    if supported(addons):
        first = addons / (NAME % SLOTS) / DATA
        if not first.is_file() or first.read_bytes() != EMPTY:
            write(addons, EMPTY)


def events(log, cache):
    """Newest packed blocks of the running log: [(day, first line, body)]. Only the lines added since the last run are
    read; a body is everything of a block behind the number of its log, as in combatlog_days."""
    from combatlog_days import PACKED_BLOCK, pack, timestamp, unpack
    note = Path(cache) / EVENTS
    with open(log, "rb") as file:
        known = dict(v=1, name=Path(log).name, head=hashlib.sha256(file.readline(4096)).hexdigest())
        at, line, origin, day, blocks = 0, 0, None, "00000000", []
        try:
            with note.open("rb") as old:
                head = json.loads(old.readline())
                if all(head[k] == v for k, v in known.items()) and 0 < head["at"] <= os.fstat(file.fileno()).st_size:
                    file.seek(head["at"] - 1)
                    if file.read(1) == b"\n":
                        held = [(d, first, old.read(size)) for d, first, size in head["blocks"]]
                        if all(len(body) == entry[2] for (_, _, body), entry in zip(held, head["blocks"], strict=True)):
                            at, line, origin, day, blocks = head["at"], head["line"], head["origin"], head["day"], held
        except (OSError, ValueError, KeyError, TypeError, IndexError):
            pass
        file.seek(at)
        batch, first, start = [], line + 1, -1
        before = at

        def flush():
            if not batch:
                return
            dictionary, rows = pack(batch)
            require(list(unpack(dictionary, rows)) == batch, "Combat log comparison failed")
            times = [t[1] for raw in batch if (t := timestamp(raw))]
            low, high = (min(times), max(times)) if times else (-1, -1)
            blocks.append((day, first, b"%d,%d,%d,%d,%d," % (first, start, low, high, len(batch))
                           + pack_bytes(dictionary) + b"," + pack_bytes(rows) + b"},\n"))

        for raw in file:
            if not raw.endswith(b"\n"):
                break
            stamp = timestamp(raw)
            target = stamp[0] if stamp else day
            if target != day or len(batch) == PACKED_BLOCK:
                flush()
                batch, day, first = [], target, line + 1
            if stamp and origin is None:
                origin = [datetime.strptime(day, "%Y%m%d").toordinal(), stamp[1] * 1000000 + stamp[2]]
            if not batch and origin and day != "00000000":
                start = origin[1] - (datetime.strptime(day, "%Y%m%d").toordinal() - origin[0]) * 86400000000
            batch.append(raw)
            at += len(raw)
            line += 1
        flush()
    total, keep = 0, []
    for block in reversed(blocks):
        total += len(block[2])
        if total > MAX_BYTES and keep:
            break
        keep.append(block)
    keep.reverse()
    if at != before:
        head = dict(known, at=at, line=line, origin=origin, day=day, blocks=[(d, f, len(b)) for d, f, b in keep])
        tmp = note.with_name("." + note.name + ".tmp")
        try:
            note.parent.mkdir(parents=True, exist_ok=True)
            tmp.write_bytes(json.dumps(head).encode() + b"\n" + b"".join(b for _, _, b in keep))
            os.replace(tmp, note)
        except OSError:
            tmp.unlink(missing_ok=True)      # only slower the next time
    return keep


def since(total, cut):
    """The part of a summary from `cut` (epoch seconds, a full minute) on."""
    from combatlog_ingame import Summary
    out = Summary()
    out.sessions = [s for s in total.sessions if s["start"] // 1000 >= cut]
    out.deaths = [d for d in total.deaths if d["t"] >= cut]
    out.minutes = {k: v for k, v in total.minutes.items() if k[0] >= cut}
    out.group = {k: v for k, v in total.group.items() if k[0] >= cut}
    out.abilities = {k: v for k, v in total.abilities.items() if k[0] >= cut}
    out.spells = total.spells
    return out


def content(total, running, number, blocks, now=None):
    """Lua text of the slots, or None while the running log holds nothing yet. running: summaries of the logs not packed yet."""
    import combat_damage
    from combatlog_ingame import data_lua
    sessions = [s for summary in running for s in summary.sessions]
    if not sessions:
        return None
    cut = min(s["start"] for s in sessions) // 60_000 * 60
    part = since(total, cut)
    results = data_lua(part)[0]
    damage = b"".join(combat_damage.chunks(part))
    out = [SIGN, b"OmniViewLive={version=1,written=%d,through=%d,cut=%d,log=%d,results={" % (
        int(time.time() if now is None else now), max(s["stop"] for s in sessions) // 1000, cut, number),
        results.split(b"OmniViewCombatLog={", 1)[1].rstrip(b"\n"), b",\ndamage={",
        damage.split(b"OmniViewCombatDamage={", 1)[1].rstrip(b"\n"), b",\ndays={\n"]
    for day in sorted({d for d, _, _ in blocks}):
        out.append(b'["' + day.encode() + b'"]={\n')
        out += [b"{%d," % number + body for d, _, body in blocks if d == day]
        out.append(b"},\n")
    out.append(b"}}\n")
    return b"".join(out)


def publish(addons, vault, log, total, running, cache):
    from combatlog_ingame import latest_versions
    if not supported(addons) or cache is None:
        return 0
    stem = Path(log).stem + "-"
    names = [p.name for p in latest_versions(vault)]
    number = next((i for i, name in enumerate(names, 1) if name.startswith(stem) and len(name) == len(stem) + 19), len(names) + 1)
    text = content(total, running, number, events(log, cache))
    if text is None:
        return 0
    write(addons, text)
    return len(text)
