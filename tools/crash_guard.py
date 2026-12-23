"""R4-106 (14.12.2026, real crash): self-healing guard against game queries that crash the client.

The Forever client has the functions of some retail-only systems without their content; calling one can crash
the game (ACCESS_VIOLATION). No Lua error is raised, pcall does not help, and the session's SavedVariables are
not written. The game's own crash report (<game>/Errors/*Crash*.txt) shows the Lua stack, including the name
of the query OmniView asked (Journal/StateStream.lua, local `name`).

After the game ends, the Companion reads new crash reports, collects such names and writes them into the small
load-on-demand add-on OmniView_Safety (only data). OmniView never asks a listed query again. A query can so crash
the game once at most. Only files this tool wrote are touched.
"""
from pathlib import Path
import os
import re

FOLDER = "OmniView_Safety"
DATA = "Safety.lua"
TOC = FOLDER + ".toc"
INTERFACE = 16001
STACK_FRAME = re.compile(r"^#\d+ Interface[/\\]AddOns[/\\]OmniView[/\\]Journal[/\\]StateStream\.lua:\d+:")
NAME = re.compile(r'\bname="((?:C_[A-Za-z]+\.)?[A-Za-z][A-Za-z0-9_]*)"')


def crash_names(text):
    """Query names of OmniView's state queries in the Lua stack of one crash report (innermost first)."""
    names, inside, frame = [], False, False
    for line in text.splitlines():
        if line.strip() == "Lua Stack":
            inside = True
            continue
        if not inside:
            continue
        if line.startswith("<") and names:
            break
        if line.startswith("#"):
            frame = bool(STACK_FRAME.match(line))
            continue
        if frame:
            m = NAME.search(line)
            if m and m.group(1) not in names:
                names.append(m.group(1))
    return names


def scan(game, since=0.0):
    """(newest report time, names) of crash reports newer than `since` (seconds since the epoch)."""
    folder = Path(game) / "Errors"
    newest, found = since, []
    if not folder.is_dir():
        return newest, found
    for path in sorted(folder.glob("*Crash*.txt")):
        try:
            stamp = path.stat().st_mtime
            if stamp <= since or path.stat().st_size > 8 * 1024 * 1024:
                continue
            text = path.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        newest = max(newest, stamp)
        for name in crash_names(text):
            if name not in found:
                found.append(name)
    return newest, found


def lua_text(blocked, companion=None):
    items = "".join('"%s",' % n for n in sorted(set(blocked)) if re.fullmatch(r"[A-Za-z0-9_.]+", n))
    # R4-150: guard=true tells the add-on that the Companion watches crash reports; only then may the owner
    # switch on the experiment mode (queries without proof). The file is written even with an empty list.
    # R4-165: companion={...} is the heartbeat of the running Companion (seen: epoch seconds, closed when it ended).
    beat = ""
    if companion:
        version = re.sub(r"[^A-Za-z0-9.+-]", "", str(companion.get("version", "")))[:40]
        beat = ',companion={version="%s",seen=%d,interface=%d%s}' % (
            version, int(companion["seen"]), int(companion.get("interface", 1)),
            ",closed=true" if companion.get("closed") else "")
    return ("-- Written by the OmniView Companion (R4-106): game queries that crashed the client. Data only.\n"
            "OmniViewSafety={version=2,guard=true,blocked={%s}%s}\n" % (items, beat)).encode("utf-8")


def toc_text():
    return ("## Interface: %d\n## Title: OmniView - Safety\n## Notes: Queries that crashed the game "
            "(data only, created by the Companion)\n## Notes-deDE: Abfragen, die das Spiel abstürzen ließen "
            "(nur Daten, vom Companion erzeugt)\n## Dependencies: OmniView\n## LoadOnDemand: 1\n%s\n"
            % (INTERFACE, DATA)).encode("utf-8")


def write(addons, blocked, companion=None):
    """Write AddOns/OmniView_Safety (each file replaced atomically). Returns the folder."""
    addons = Path(addons)
    if not addons.is_dir() or addons.name.casefold() != "addons":
        raise ValueError("AddOns folder missing")
    import game_data
    shared = game_data.shared(addons)
    folder = addons / (game_data.DATA if shared else FOLDER)
    if folder.is_symlink():
        raise ValueError("The data folder is a link")
    folder.mkdir(exist_ok=True)
    text = lua_text(blocked, companion)
    for name, data in ((DATA, text),) if shared else ((DATA, text), (TOC, toc_text())):
        target, tmp = folder / name, folder / ("." + name + ".tmp")
        if target.exists():
            head = target.read_bytes()[:200]
            if not (head.startswith(b"-- Written by the OmniView Companion") or head.startswith(b"## Interface: ")):
                raise ValueError("Unknown file in the safety folder")
        tmp.write_bytes(data)
        os.replace(tmp, target)
    if shared:
        game_data.refresh(addons, game_data.DATA)
        game_data.retire(addons, FOLDER, DATA, b"-- Written by the OmniView Companion")
    return folder


def heartbeat(game, blocked, version, interface=1, closed=False, now=None):
    """R4-165: the running Companion renews its heartbeat in the data file the add-on reads at login and /reload.
    Only where OmniView is installed. Returns the folder or None."""
    addons = Path(game) / "Interface" / "AddOns"
    if not (addons / "OmniView" / "OmniView.toc").is_file():
        return None
    import time
    import combatlog_live
    seen = int(now if now is not None else time.time())
    folder = write(addons, blocked, dict(version=version, seen=seen, interface=interface, closed=closed))
    combatlog_live.beat(addons, re.sub(r"[^A-Za-z0-9.+-]", "", str(version))[:40], seen, interface, closed)
    return folder


def check(game, state):
    """Companion hook: scan new crash reports, extend state["crash_blocked"], write the add-on. Returns the names
    found this time (empty when nothing new)."""
    since = float(state.get("crash_scan", 0) or 0)
    newest, found = scan(game, since)
    blocked = list(state.get("crash_blocked") or [])
    new = [n for n in found if n not in blocked]
    state["crash_scan"] = newest
    if new:
        blocked += new
        state["crash_blocked"] = blocked
    import game_data
    addons = Path(game) / "Interface" / "AddOns"
    place = game_data.DATA if game_data.shared(addons) else FOLDER
    target = addons / place / DATA
    current = target.read_bytes()[:400] if target.exists() else b""
    if new or b"guard=true" not in current:
        write(addons, blocked)
    return new
