"""OmniView Companion core (P6.7): everything the window needs, without a window.

Passive and local only. The Companion
- finds World of Warcraft installations (registry entry and usual folders) and the OmniView save files,
- tells whether WoW is running from the Windows process list (no memory access, no injection),
- reads stable copies of the save files (never writes them; `.bak` files are ignored),
- carries out export orders the add-on left in OmniViewDB.exportJobs and writes OMNIVIEW-AI/1 files,
- builds local SQLite snapshots combining journals with the official combat logs,
- can relieve the game's save file through tools/journal_offload.py (only while WoW is closed),
- turns error reports the add-on left in OmniViewDB.reportJobs into files with a pseudonymized journal
  excerpt and builds the address of the GitHub issue page (opened only by the user's click),
- summarizes the add-on's automatic self-checks (OmniViewDB.diag) after every game.
"""
from contextlib import closing
from datetime import date, datetime, timedelta
from hashlib import sha256
import json
import logging
import locale
import os
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

from economy_audit import sources, stable_copies  # noqa: E402
from economy_projection import events, opening_wallets  # noqa: E402
from journal_archive import root_journal  # noqa: E402
from savedvariables import display_text, read  # noqa: E402
from session_export import DROP_PSEUDONYMIZED, Pseudonyms  # noqa: E402
import backup_paths  # noqa: E402
import catalog_doc  # noqa: E402

log = logging.getLogger("core")

FORMAT = "OMNIVIEW-AI/1"
# Default names per language (QA-008). A text export of a part of the journal is not a "full journal".
EXPORT_PREFIXES = {
    "de": {"request": "OmniView KI-Export", "full": "OmniView Komplettes Journal", "sqlite": "OmniView-Analyse"},
    "en": {"request": "OmniView AI Export", "full": "OmniView Full Journal", "sqlite": "OmniView-Analysis"},
}
PART_PREFIX = "OmniView Journal"
PERIOD_WORD = {"de": "bis", "en": "to"}
REPORT_NAMES = {"de": "OmniView-Fehlerbericht", "en": "OmniView-Error-Report"}
CHECK_NAMES = {"de": "OmniView-Selbstprüfung", "en": "OmniView-Self-Check"}
FLAVORS = ("_forever_", "_classic_era_", "_anniversary_", "_classic_", "_retail_", "_ptr_")
HOME = Path.home() / "Documents" / "OmniView Companion"
STATE = HOME / "companion-state.json"
# QA-014 (owner 15.12.2026): no German word anywhere in the English version. Folders carry one English name in
# both languages, so a language change never moves data. LEGACY_FOLDERS are the names before Companion .62.
EXPORTS = HOME / "Exports"
REPORTS = HOME / "Error reports"
CHECKS = HOME / "Self-checks"
PROTOCOLS = HOME / "Logs"
COMBAT_CACHE = HOME / "Cache/Combat log"
COMBAT_VAULT = HOME / "Combat log archive"  # lossless packed copies of finished combat logs (stage 1, no deletion)
# R4-05: before the rename the Companion kept everything in a folder with the old name.
LEGACY_HOME = Path.home() / "Documents" / (backup_paths.OLD_NAME + " Companion")


LEGACY_FOLDERS = {"EXPORTS": "Exporte", "REPORTS": "Fehlerberichte", "CHECKS": "Selbstprüfungen",
                  "PROTOCOLS": "Protokoll", "COMBAT_CACHE": "Kampflog", "COMBAT_VAULT": "Kampflog-Archiv"}


def standard_folder(name):
    """The standard folder in use: the old German one until its checked copy under the new name is complete."""
    new = globals()[name]
    old = new.with_name(LEGACY_FOLDERS[name])
    return old if old.is_dir() and not new.exists() else new


def language(state=None):
    """The chosen language, else the one of Windows."""
    choice = (load_state() if state is None else state).get("lang", "auto")
    if choice in EXPORT_PREFIXES:
        return choice
    try:
        code = locale.getlocale()[0] or ""
    except ValueError:
        code = ""
    return "de" if code.lower().startswith(("de", "german")) else "en"


def adopt_legacy_home(home=None, legacy=None):
    """Move the Companion's own folder of the old name once to the new name (a plain rename on the same
    drive, nothing is copied or deleted) and point the saved folder choices at the new place."""
    home, legacy = Path(home or HOME), Path(legacy or LEGACY_HOME)
    if not legacy.is_dir() or home.exists():
        return False
    legacy.rename(home)
    state = home / STATE.name
    if state.is_file():
        text = state.read_text(encoding="utf-8")
        for old, new in ((str(legacy).replace("\\", "\\\\"), str(home).replace("\\", "\\\\")),
                         (str(legacy).replace("\\", "/"), str(home).replace("\\", "/"))):
            text = text.replace(old, new)
        tmp = state.with_name(state.name + ".tmp")
        tmp.write_text(text, encoding="utf-8")
        os.replace(tmp, state)
    return True
PROCESSES = ("wow.exe", "wowclassic.exe", "wowt.exe", "wowb.exe")


# Installation and status ---------------------------------------------------------------------------
def registry_paths():
    try:
        import winreg
    except ImportError:
        return []
    found = []
    for hive, key in ((winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\WOW6432Node\Blizzard Entertainment\World of Warcraft"),
                      (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Blizzard Entertainment\World of Warcraft")):
        try:
            with winreg.OpenKey(hive, key) as k:
                value, _ = winreg.QueryValueEx(k, "InstallPath")
                found.append(Path(value))
        except OSError:
            continue
    return found


def candidate_bases(extra=()):
    bases = [Path(p) for p in extra]
    for p in registry_paths():
        bases += [p, p.parent]
    for drive in "CDEFGHIJ":
        for rel in ("World of Warcraft", r"Program Files (x86)\World of Warcraft", r"Program Files\World of Warcraft",
                    r"Games\World of Warcraft", r"Spiele\World of Warcraft"):
            bases.append(Path(f"{drive}:\\") / rel)
    seen, out = set(), []
    for b in bases:
        key = str(b).lower()
        if key not in seen:
            seen.add(key)
            out.append(b)
    return out


def find_installs(extra=()):
    """Game folders (one per flavor) that have a WTF folder; has_addon when the add-on is installed."""
    out = []
    for base in candidate_bases(extra):
        folders = [base] if base.name.startswith("_") and base.name.endswith("_") else [base / f for f in FLAVORS]
        for game in folders:
            try:
                if (game / "WTF").is_dir():
                    out.append(dict(path=game, flavor=game.name,
                                    has_addon=(game / "Interface/AddOns/OmniView/OmniView.toc").is_file()))
            except OSError:
                continue
    return out


def process_names():
    """Names of the running programs from a Windows process snapshot (Toolhelp32, the list behind the task
    manager; only image names are read, no process is opened). None when the snapshot is not available.
    Takes milliseconds where tasklist.exe can take several seconds."""
    if os.name != "nt":
        return None
    import ctypes
    from ctypes import wintypes

    class Entry(ctypes.Structure):
        _fields_ = [("dwSize", wintypes.DWORD), ("cntUsage", wintypes.DWORD), ("th32ProcessID", wintypes.DWORD),
                    ("th32DefaultHeapID", ctypes.c_size_t), ("th32ModuleID", wintypes.DWORD),
                    ("cntThreads", wintypes.DWORD), ("th32ParentProcessID", wintypes.DWORD),
                    ("pcPriClassBase", ctypes.c_long), ("dwFlags", wintypes.DWORD),
                    ("szExeFile", ctypes.c_wchar * 260)]

    k32 = ctypes.WinDLL("kernel32", use_last_error=True)
    k32.CreateToolhelp32Snapshot.restype = wintypes.HANDLE
    k32.CreateToolhelp32Snapshot.argtypes = (wintypes.DWORD, wintypes.DWORD)
    k32.Process32FirstW.argtypes = k32.Process32NextW.argtypes = (wintypes.HANDLE, ctypes.POINTER(Entry))
    k32.CloseHandle.argtypes = (wintypes.HANDLE,)
    snap = k32.CreateToolhelp32Snapshot(0x2, 0)
    if not snap or snap == wintypes.HANDLE(-1).value:
        return None
    try:
        entry = Entry()
        entry.dwSize = ctypes.sizeof(Entry)
        names = set()
        ok = k32.Process32FirstW(snap, ctypes.byref(entry))
        while ok:
            names.add(entry.szExeFile.lower())
            ok = k32.Process32NextW(snap, ctypes.byref(entry))
        return names or None
    finally:
        k32.CloseHandle(snap)


def wow_running(run=None):
    """True when a WoW client is in the Windows process list (program names only; nothing else is read).
    Uses the fast process snapshot; tasklist.exe only as fallback or when `run` is given (tests)."""
    if run is None:
        try:
            names = process_names()
        except (OSError, AttributeError, ValueError):
            names = None
        if names is not None:
            return any(p in names for p in PROCESSES)
        run = subprocess.run
    try:
        result = run(["tasklist.exe", "/FO", "CSV", "/NH"], capture_output=True, check=True,
                     creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
    except (OSError, subprocess.CalledProcessError):
        return None
    names = {line.split(b",")[0].strip(b'"').lower().decode("ascii", "replace")
             for line in result.stdout.splitlines() if line}
    return any(p in names for p in PROCESSES)


def save_files(game):
    """Account and character save files of OmniView (never .bak)."""
    out = []
    for path in sources(Path(game) / "WTF"):
        parts = path.relative_to(Path(game) / "WTF" / "Account").parts
        entry = dict(path=path, account=parts[0], size=path.stat().st_size)
        if len(parts) == 5:
            entry.update(realm=parts[1], character=parts[2])
        out.append(entry)
    return out


# Catalog ---------------------------------------------------------------------------------------------
def catalog_source(game=None):
    if game:
        installed = Path(game) / "Interface/AddOns/OmniView/Journal/Catalog.lua"
        if installed.is_file():
            return installed
    return catalog_doc.SOURCE


FIELD = re.compile(r'(\w+|\["[^"]+"\])=(?:\{"((?:[^"\\]|\\.)*)","((?:[^"\\]|\\.)*)"\}|(copper|ref))')


def load_catalog(game=None):
    path = catalog_source(game)
    _, _, types = catalog_doc.load(path)
    text = path.read_text(encoding="utf-8")
    aliases = {}
    for name in ("copper", "ref"):
        m = re.search(r'^local ' + name + r'=\{"([^"]*)","([^"]*)"\}', text, re.M)
        if m:
            aliases[name] = (m.group(1), m.group(2))
    fields = {}
    block = text[text.index("Catalog.fields={"):]
    block = block[:block.index("\n}")]
    for m in FIELD.finditer(block):
        name = m.group(1).strip('[]"')
        fields[name] = (m.group(2), m.group(3)) if m.group(2) is not None else aliases.get(m.group(4))
    return types, fields


def kind_of(key):
    return key.split("@")[0]


def field_meta(fields, key, name):
    return fields.get(kind_of(key) + "." + name) or fields.get(name)


# OMNIVIEW-AI/1 writer (same format as Journal/AIBrief.lua) -----------------------------------------
HELP = {
    "de": ["OmniView-Export für KI-Auswertung. Aufbau: Kopfzeilen mit @, danach eine Zeile je Ereignis.",
           "@type <Kürzel> <Typ> <Name> : <Feld>(<Einheit>) … beschreibt die Spalten eines Kürzels.",
           "Ereigniszeile: <Kürzel> TAB <+Sekunden seit dem vorigen Ereignis> TAB <Feld 1> TAB <Feld 2> …",
           "@time setzt die absolute Zeit, @session und @actor wechseln Sitzung und Charakter.",
           "@actor im Kopf nennt die eigene, aufzeichnende Figur des Nutzers („ich“) mit Nummer, Name, Realm, Fraktion und Spieler-ID. Alle Zeilen nach „@actor <Nummer>“ stammen von dieser Figur.",
           "@sessioninfo nennt jede Sitzung (ein Einloggen): Figur, Einloggzeit und erste und letzte exportierte Zeile. Zwischen zwei Sitzungen war der Nutzer ausgeloggt oder auf einer anderen Figur. Diese Zeit fehlt nicht, es gab nichts aufzuzeichnen. Werte nur die Zeit innerhalb der Sitzungen als Spielzeit.",
           "Werte: leer = nicht vorhanden, T/F = ja/nein, [a,b] = Liste, $n=Text definiert eine Abkürzung, $n verwendet sie, ¦ trennt Werte in Rohmeldungen.",
           "Kupferbeträge: 10000 Kupfer = 1 Gold. <item:123> = Item-ID, <spell:123> = Zauber-ID.",
           "@coverage nennt ab dieser Zeit gewählte Datentypen, die der Spieler nicht aufzeichnet (off leer = alle aufgezeichnet): fehlende Ereignisse dieser Typen bedeuten nichts. precision nennt gröbere Einstellungen des Spielers (Positionen, Begegnungen, Abfragen je Thema): Dort fehlen Zwischenstände.",
           "Ordne Name und Volk nur über dieselbe Spieler-ID (guid) zu. Bei verschiedenen Volknamen zur selben ID nenne die Abweichung. Wenn kein Volk erfasst ist, sage „unbekannt“. Namen, Klasse, Ausrüstung und benachbarte Zeilen sind kein Nachweis für das Volk.",
           "Die letzte Zeile ist @end. Fehlt sie, wurde der Text beim Einfügen abgeschnitten: sag das dem Nutzer, bevor du auswertest.",
           "Aussehen: inspect.look und group.look nennen Volk und Geschlecht je guid. combat.player nennt Volk, Klasse und (ab 0.2.73) Geschlecht, einmal je Spieler und Sitzung; combat.presence nennt bei jeder Begegnung nur die guid. Frisur, Haarfarbe und Gesicht anderer Spieler gibt das Spiel Add-ons nicht; sie fehlen in jedem Export, auch eine Glatze ist daraus nicht zu erkennen. inspect.gear und chat.message verknüpfen die guid mit dem beobachteten Namen.",
           "Ausrüstung: inspect.gear ordnet slots[i] den getragenen Itemlinks links[i] zu. In inspect.look stehen gegebenenfalls eigene Quellen-IDs für die Erscheinung. Behandle sie getrennt von den Item-IDs der Ausrüstung."],
    "en": ["OmniView export for AI analysis. Layout: header lines start with @, then one line per event.",
           "@type <alias> <type> <name> : <field>(<unit>) … describes the columns of an alias.",
           "Event line: <alias> TAB <+seconds since the previous event> TAB <field 1> TAB <field 2> …",
           "@time sets the absolute time, @session and @actor switch session and character.",
           "@actor in the header names the user's own recording character (\"I\") with number, name, realm, faction and player GUID. All rows after \"@actor <number>\" were recorded by that character.",
           "@sessioninfo lists each session (one login): character, login time, first and last exported row. Between two sessions the user was logged out or on another character. That time is not missing data, there was nothing to record. Count only time inside sessions as play time.",
           "Values: empty = not present, T/F = yes/no, [a,b] = list, $n=text defines an abbreviation, $n uses it, ¦ separates values in raw messages.",
           "Copper amounts: 10000 copper = 1 gold. <item:123> = item ID, <spell:123> = spell ID.",
           "@coverage names, from that time on, selected data types the player does not record (off empty = all recorded): missing events of those types mean nothing. precision names coarser settings of the player (positions, encounters, queries per topic): values in between are missing there.",
           "Match names and races by the same player GUID. If race values disagree for that GUID, report the discrepancy. If no race was recorded, say unknown. Names, classes, gear and adjacent rows do not establish race.",
           "The last line is @end. If it is missing, the text was cut off when pasted: tell the user before you analyse.",
           "Appearance: inspect.look and group.look give race and sex per GUID. combat.player gives race, class and (since 0.2.73) sex, once per player and session; combat.presence only names the guid at each encounter. The game does not give add-ons the hairstyle, hair color or face of other players; no export contains them, so baldness cannot be told either. inspect.gear and chat.message link that GUID to an observed name.",
           "Gear: inspect.gear pairs slots[i] with the worn item links in links[i]. inspect.look can record separate appearance source IDs. Keep them separate from worn item IDs."],
}
LOOK_TYPES = {"combat.player", "combat.presence", "group.member", "group.look", "inspect.gear", "inspect.look"}
LINK = re.compile(r"\|H([A-Za-z]+):(-?\d*)[^|]*\|h(.*?)\|h")


def markup(s):
    # The archive keeps the original bytes. Only this chat-friendly projection needs valid UTF-8.
    s = display_text(s)
    s = re.sub(r"\|c[0-9a-fA-F]{8}|\|cn[A-Za-z0-9_]+:", "", s).replace("|r", "")
    s = LINK.sub(lambda m: m.group(3) + (f"<{m.group(1)}:{m.group(2)}>" if m.group(2) else ""), s)
    s = re.sub(r"\|T[^|]*\|t|\|A[^|]*\|a", "", s)
    # QA-133: separators of raw values and lone bars become "¦", other control characters are dropped
    return re.sub(r"[\x00-\x08\x0b\x0c\x0e-\x1e\x7f]", "", re.sub(r"[|\x1f]", "¦", s))


def escape(s, in_list=False):
    s = s.replace("\\", "\\\\").replace("\t", "\\t").replace("\r", "").replace("\n", "\\n")
    if in_list:
        s = s.replace(",", "\\,").replace("]", "\\]")
    if s[:1] in ("$", "["):
        s = "\\" + s
    return s


def number(v):
    if isinstance(v, bool):
        return "T" if v else "F"
    if isinstance(v, int) or (isinstance(v, float) and v.is_integer() and abs(v) < 1e15):
        return str(int(v))
    return repr(v)


class Writer:
    def __init__(self):
        self.dict, self.seen = {}, set()

    def text(self, s, in_list=False):
        s = markup(s)
        if len(s.encode("utf-8")) >= 8:
            if s in self.dict:
                return f"${self.dict[s]}"
            if s in self.seen:
                self.dict[s] = len(self.dict) + 1
                return f"${self.dict[s]}=" + escape(s, in_list)
            self.seen.add(s)
        return escape(s, in_list)

    def value(self, v, in_list=False):
        if v is None:
            return ""
        if isinstance(v, (bool, int, float)):
            return number(v)
        if isinstance(v, str):
            return self.text(v, in_list)
        if isinstance(v, dict):
            v = [v[k] for k in sorted(v)] if all(isinstance(k, int) for k in v) else list(v.values())
        if isinstance(v, (list, tuple)):
            return "[" + ",".join(self.value(x, True) for x in v) + "]"
        return ""


def day(at):
    return datetime.fromtimestamp(at).strftime("%Y-%m-%d")


def iso(at):
    return datetime.fromtimestamp(at).strftime("%Y-%m-%d %H:%M:%S")


def ai_export(catalog, rows, include=None, period=(None, None), pseudonymize=False, lang="de", game=None,
              created=None, archived=0, window=None, sessions=None):
    """Journal rows (complete, archive included) -> OMNIVIEW-AI/1 text and info.
    window: optional (from, to) in epoch seconds, narrower than the day period (error reports)."""
    types, fields = load_catalog(game)
    decoded = list(events(catalog, rows))
    clean = Pseudonyms(decoded, lang=lang) if pseudonymize else None
    lo, hi = period
    w = Writer()
    aliases, type_lines, body, coverage = {}, [], [], []
    session = actor = last = first = last_at = None
    count = 0
    # R4-152/R4-153: who "I" am, every login, and only the chosen logins
    actors, logins, seen = {}, {}, {}
    only = set(sessions) if sessions else None
    names = {k: [spec.split(":")[0] for spec in v["fields"]] for k, v in catalog.items()}
    for e in decoded:
        if e.kind == "identity.actor@1":
            actors[e.seq] = e.f
        elif e.kind == "session.started@1":
            logins[e.seq] = e.time
        inside = e.time is not None and (not lo or day(e.time) >= lo) and (not hi or day(e.time) <= hi)
        if inside and only is not None and e.session not in only:
            inside = False
        if inside and window:
            inside = window[0] <= e.time <= window[1]
        if e.kind == "journal.recording@1" and e.time is not None:
            off = e.f.get("off") or []
            off = [off[k] for k in sorted(off)] if isinstance(off, dict) else off
            line = (iso(e.time), " off=" + ",".join(k for k in off if include is None or k in include)
                    + "".join(re.findall(r" precision:[\w.=,]+", e.f.get("reason") or "")[:1]))
            if inside:
                coverage.append(line)
            elif first is None and (e.time < window[0] if window else (not lo or day(e.time) <= lo)):
                coverage[:1] = [line]
        if not inside or (include is not None and kind_of(e.kind) not in include):
            continue
        key = e.kind
        drop = DROP_PSEUDONYMIZED.get(key, ()) if pseudonymize else ()
        cols = [n for n in names[key] if n not in drop]
        if key not in aliases:
            aliases[key] = f"t{len(aliases) + 1}"
            entry = types.get(kind_of(key))
            label = (entry["de"] if lang == "de" else entry["en"]) if entry else key
            spec = []
            for n in cols:
                meta = field_meta(fields, key, n)
                spec.append(n + (f"({meta[0] if lang == 'de' else meta[1]})" if meta else ""))
            type_lines.append(f"@type {aliases[key]} {key} {label} : {' '.join(spec)}")
        new_session = e.session != session
        if new_session:
            session = e.session
            body.append(f"@session {session}")
        if e.actor != actor:
            actor = e.actor
            body.append(f"@actor {actor}")
        info = seen.setdefault(session, {"actor": actor, "first": e.time})
        info["last"], info["actor"] = e.time, actor
        if new_session or last_at is None or e.time < last_at or e.time - last_at > 3600:
            body.append(f"@time {iso(e.time)}")
            last_at = e.time
        values = {n: e.f.get(n) for n in cols}
        if clean:
            values = clean.row(values, e.kind)
        out = [aliases[key], "+" + number(e.time - last_at)]
        last_at = e.time
        out += [w.value(values[n]) for n in cols]
        while len(out) > 2 and out[-1] == "":
            out.pop()
        body.append("\t".join(out))
        count += 1
        first = e.time if first is None else first
        last = e.time
    lines = HELP.get(lang, HELP["en"])
    if not any(kind_of(key) in LOOK_TYPES for key in aliases):
        lines = lines[:-2]  # the last two lines explain the look of group members
    head = [FORMAT] + ["# " + line for line in lines]
    if window:
        lo, hi = (iso(t) for t in window)
    head.append(f"@meta addon=companion created={iso(created or datetime.now().timestamp())} profile=job "
                f"period={lo or 'start'}…{hi or 'today'} rows={count} types={len(aliases)} "
                f"pseudonymized={'yes' if pseudonymize else 'no'}")
    if archived:
        head.append(f"@archived {archived} " + ("archivierte Ereignisse sind enthalten" if lang == "de"
                                                 else "archived events are included"))
    if seen:
        head.append("# @actor: Nummer, Name, Realm, Fraktion, Spieler-ID der eigenen Figur." if lang == "de"
                    else "# @actor: number, name, realm, faction, player GUID of the own character.")
        for number_ in dict.fromkeys(info["actor"] for info in seen.values()):
            f = dict(actors.get(number_) or {})
            name, realm, guid = f.get("name"), f.get("realm"), f.get("guid")
            if clean:
                name = clean.names.get(name, name) if name else None
                realm = clean.realm(realm) if realm else None
                guid = clean(guid, "guid") if guid else None
            head.append("\t".join(["@actor", str(number_), escape(markup(str(name or "?"))), escape(markup(str(realm or ""))),
                                   escape(markup(str(f.get("faction") or ""))), escape(markup(str(guid or "")))]))
        head.append("# @sessioninfo: Sitzung, Figur, Einloggzeit, erste und letzte exportierte Zeile." if lang == "de"
                    else "# @sessioninfo: session, character, login time, first and last exported row.")
        for sid, info in seen.items():
            login = logins.get(sid)
            head.append("\t".join(["@sessioninfo", str(sid), str(info["actor"]), iso(login) if login else "?",
                                   iso(info["first"]), iso(info["last"])]))
    said = None
    for at, off in coverage:
        if off != said:
            head.append("@coverage " + at + off)
        said = off
    text = "\n".join(head) + "\n" + "\n".join(type_lines) + "\n@data\n" + "\n".join(body) + "\n@end\n"
    return text, dict(rows=count, types=len(aliases), first=first, last=last, bytes=len(text.encode("utf-8")))


# Orders and state --------------------------------------------------------------------------------------
def load_state(path=None):
    path = path or STATE  # looked up at call time (tests point STATE elsewhere)
    try:
        return json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {"done": {}, "lang": "auto", "auto_archive": True}


def output_folder(kind, state=None):
    """The configured folder for an output type, resolved from the current persisted preferences."""
    defaults = {"exports": "EXPORTS", "reports": "REPORTS", "checks": "CHECKS", "logs": "PROTOCOLS"}
    settings = load_state() if state is None else state
    choices = settings.get("output_folders", {})
    value = choices.get(kind) if isinstance(choices, dict) else None
    if isinstance(value, str) and value and Path(value).is_absolute():
        return Path(value)
    return standard_folder(defaults[kind])


# The owner's own pattern (R4-91): placeholders in either language.
PLACEHOLDERS = {"account": ("account", "konto"), "date": ("date", "datum"), "time": ("time", "zeit"),
                "period": ("period", "zeitraum")}
PLACEHOLDER = re.compile(r"\{([^{}]*)\}")


def _placeholder(word):
    return next((key for key, names in PLACEHOLDERS.items() if word.strip().casefold() in names), None)


def valid_export_prefix(value):
    if isinstance(value, str):
        if any(_placeholder(word) is None for word in PLACEHOLDER.findall(value)):
            return False
        if re.search(r"[{}]", PLACEHOLDER.sub("", value)):
            return False
    if not isinstance(value, str) or re.search(r'[<>:"/\\|?*\x00-\x1f\ud800-\udfff]', value):
        return False
    if len(value.encode("utf-16-le")) > 240 or value != value.strip().rstrip("."):
        return False
    first_segment = value.partition(".")[0].rstrip()
    return not re.fullmatch(r"CON|PRN|AUX|NUL|(?:COM|LPT)[1-9¹²³]", first_segment, re.IGNORECASE)


def export_prefix(kind, state=None):
    settings = load_state() if state is None else state
    choices = settings.get("export_prefixes", {})
    value = choices.get(kind) if isinstance(choices, dict) else None
    return value if value and valid_export_prefix(value) else EXPORT_PREFIXES[language(settings)][kind]


def export_name(kind, state, account, *, period="", job="", now=None):
    """File name without its ending. A plain prefix gets the fixed parts of its kind. A pattern decides itself;
    the account and a limited period are always added, or different files would overwrite each other."""
    now = now or datetime.now()
    prefix = export_prefix(kind, state)
    used = set(map(_placeholder, PLACEHOLDER.findall(prefix)))
    if used:
        values = dict(account=account, date=f"{now:%Y-%m-%d}", time=f"{now:%H-%M-%S}", period=period)
        name = PLACEHOLDER.sub(lambda m: values[_placeholder(m[1])], prefix)
        name = re.sub(r"\s{2,}", " ", name).strip()
        if period and "period" not in used:
            name += f" {period}"
        return name if "account" in used else f"{name} {account}"
    if kind == "sqlite":
        return f"{prefix}-{account}" + (f"-{period}" if period else "")
    if kind == "full" and period:
        if prefix in (names["full"] for names in EXPORT_PREFIXES.values()):
            prefix = PART_PREFIX
        prefix += f" {period}"
    return f"{prefix} {now:%Y-%m-%d_%H-%M-%S} {account}" + (f"-{job}" if job else "")


def free_name(folder, name, ending):
    """Text exports never replace an older file."""
    path, number = Path(folder) / (name + ending), 2
    while path.exists():
        path, number = Path(folder) / f"{name} ({number}){ending}", number + 1
    return path


def period_label(state, days=None, dates=None):
    return f"{dates[0]}_{PERIOD_WORD[language(state)]}_{dates[1]}" if dates else (f"{days}d" if days else "")


def report_files(folder):
    """Error reports of both languages, newest first."""
    found = [p for name in REPORT_NAMES.values() for p in Path(folder).glob(name + "-*.txt")]
    return sorted(found, key=lambda p: (re.sub(r"^\D+", "", p.name), p.name), reverse=True)


def save_state(state, path=None):
    path = Path(path or STATE)
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(state, ensure_ascii=False, indent=1), encoding="utf-8")
    os.replace(tmp, path)


def as_list(value):
    if isinstance(value, dict):
        return [value[k] for k in sorted(value) if isinstance(k, int)]
    return list(value or [])


def account_snapshots(game):
    """Parse each account's stable save copy once per operation."""
    wtf = Path(game) / "WTF"
    with tempfile.TemporaryDirectory(prefix=".omniview-companion-") as tmp:
        for path, (copy, _) in stable_copies(wtf, Path(tmp)).items():
            if path.parent.parent.parent == wtf / "Account":
                yield path, read(copy)


def journals(game, archive=None, *, snapshots=None, cache=None, wanted=None):
    """Read the verified archive only for accounts the caller needs."""
    if archive is None:
        archive = backup_paths.journal_archive(data_folder("backups", available=True))
    if snapshots is None:
        snapshots = account_snapshots(game)
    for path, roots in snapshots:
        db = roots.get("OmniViewDB")
        if not (isinstance(db, dict) and "reloaded" in db) or (wanted and not wanted(roots)):
            continue
        journal = cache.get(path) if cache is not None else None
        if journal is None:
            journal = root_journal(roots, archive)
            if cache is not None:
                cache[path] = journal
        yield path, roots, *journal


def open_jobs(roots, state, *, stream=None):
    db = roots.get("OmniViewDB") or {}
    if stream is None:
        saved = db.get("reloaded")
        if isinstance(saved, dict):
            stream = saved.get("stream")
    legacy = state.get("done", {})
    completed = state.get("done_by_stream", {}).get(stream, {})
    return [j for j in as_list(db.get("exportJobs")) if isinstance(j, dict) and j.get("state") == "open"
            and str(j.get("id")) not in legacy and str(j.get("id")) not in completed]


def _epoch(value):
    if type(value) is int:
        return value
    if type(value) is float and value.is_integer():
        return int(value)
    return None


def order_window(job):
    """The time window of an export order as (from, to) or None. The add-on leaves fromAt out when no
    period is chosen ("everything"); toAt is then the time of the order (bug report 18.12.2026)."""
    if "fromAt" not in job and "toAt" not in job:
        return None
    start = 0 if job.get("fromAt") is None else _epoch(job.get("fromAt"))
    end = _epoch(job.get("toAt")) if job.get("toAt") is not None else None
    if end is None and job.get("toAt") is None:
        end = int(time.time())
    if start is None or end is None or start < 0 or start > end:
        raise ValueError("Invalid time window in the export order")
    return (start, end)


def run_jobs(game, out=None, state_path=None, archive=None, lang="de", *, snapshots=None, cache=None,
             waiting=None, game_open=True):
    """Carries out every open order of every account. Returns the written files. An order this Companion
    cannot carry out (newer interface level or output, R4-162) stays open and is added to `waiting`."""
    import compat
    state_path = state_path or STATE
    state = load_state(state_path)
    out = out or output_folder("exports", state)
    if archive is None:
        archive = backup_paths.journal_archive(data_folder("backups", state, available=True))
    written = []
    for path, roots, stream, catalog, rows in journals(game, archive, snapshots=snapshots, cache=cache,
                                                        wanted=lambda roots: open_jobs(roots, state)):
        account = sha256(str(stream).encode()).hexdigest()[:16]
        for job in open_jobs(roots, state, stream=stream):
            if compat.order_verdict(job) != "ok":
                log.info("export order %s waits for a Companion update", str(job.get("id"))[:32])
                if waiting is not None:
                    waiting.append(str(job.get("id")))
                continue
            include = set(as_list(job["types"])) if "types" in job else None
            try:
                window = order_window(job)
            except ValueError:
                # one broken order never blocks the others (it is reported in the log, never retried)
                log.warning("export order %s skipped: invalid time window", str(job.get("id"))[:32])
                completed = state.setdefault("done_by_stream", {}).setdefault(stream, {})
                completed[str(job.get("id"))] = dict(error="window", at=datetime.now().isoformat(timespec="seconds"))
                continue
            job_id = str(job.get("id"))
            safe_id = job_id if re.fullmatch(r"[a-zA-Z0-9_-]{1,32}", job_id) else sha256(job_id.encode()).hexdigest()[:16]
            if job.get("output") == "sqlite":
                # R4-163: the SQLite database of the order's period, as the Companion's own button makes it
                files = database_export(game, out, archive, snapshots=[(path, roots)], cache=cache,
                                        window=window or (0, int(time.time())), game_open=game_open,
                                        label=f"order-{safe_id}", combat_cache=cache_folder(state),
                                        combat_vault=data_folder("vault", state))
                if files is None:  # the game started while it was built: the order stays open
                    continue
                completed = state.setdefault("done_by_stream", {}).setdefault(stream, {})
                for dest, info in files:
                    completed[job_id] = dict(file=dest.name, rows=info["rows"], at=datetime.now().isoformat(timespec="seconds"))
                    written.append((dest, info))
                continue
            chosen = job.get("sessions")
            chosen = [s for s in as_list(chosen) if type(s) is int] if chosen else None
            text, info = ai_export(catalog, rows, include, (job.get("from"), job.get("to")),
                                   bool(job.get("pseudonymize")), lang, game, window=window, sessions=chosen or None)
            out_dir = Path(out)
            out_dir.mkdir(parents=True, exist_ok=True)
            dest = free_name(out_dir, export_name("request", state, account, job=safe_id), ".txt")
            dest.write_text(text, encoding="utf-8", newline="\n")
            completed = state.setdefault("done_by_stream", {}).setdefault(stream, {})
            completed[job_id] = dict(file=dest.name, rows=info["rows"], at=datetime.now().isoformat(timespec="seconds"))
            written.append((dest, info))
    save_state(state, state_path)
    return written


def full_export(game, out=None, pseudonymize=False, lang="de", archive=None, *, days=None, dates=None):
    """The journal (archive included) of every account as OMNIVIEW-AI/1 files: everything, the last `days`
    or the calendar days `dates` (first, last)."""
    state = load_state()
    out = out or output_folder("exports", state)
    window = None
    if dates:
        start, end = sqlite_dates(*dates)
        window = (start, end - 1)
    elif days:
        now = int(time.time())
        window = (now - days * 86400, now)
    period = period_label(state, days, dates)
    written = []
    for path, roots, stream, catalog, rows in journals(game, archive):
        text, info = ai_export(catalog, rows, None, (None, None), pseudonymize, lang, game, window=window)
        Path(out).mkdir(parents=True, exist_ok=True)
        account = sha256(str(stream).encode()).hexdigest()[:16]
        dest = free_name(out, export_name("full", state, account, period=period), ".txt")
        dest.write_text(text, encoding="utf-8", newline="\n")
        written.append((dest, info))
    return written


DAY_WINDOWS = (7, 30)  # SQLite excerpts small enough for AI uploads (BL-15: about 16 MB per AoE hour)


def combatlog_vault(game, vault=None, progress=None, delete_days=None):
    """Pack the game's combat logs losslessly into the vault (verified, never twice). Only with WoW closed:
    the file being written belongs to the game. Originals are deleted only on the owner's choice
    (delete_days), only when verified in the vault and older than that, never the newest file."""
    import combatlog_vault as V
    if wow_running() is not False:
        return None
    logs, vault = Path(game) / "Logs", Path(vault or data_folder("vault", available=True))
    out = V.store(logs, vault, progress=progress)
    if delete_days is not None and wow_running() is False:
        out.update(V.prune(logs, vault, delete_days))
    # results of past sessions for the game (data add-on OmniView_CombatLog, read on demand by OmniView)
    addons = Path(game) / "Interface" / "AddOns"
    if (addons / "OmniView" / "OmniView.toc").is_file() and wow_running() is False:
        import combatlog_ingame as G
        try:
            written = G.prepare(addons, vault, game_closed=lambda: wow_running() is False, cache=cache_folder())
            out["ingame_sessions"] = written["sessions"] if written else 0
            out["ingame_deaths"] = written["deaths"] if written else 0
            out["ingame_minutes"] = written["minutes"] if written else 0
        except Exception as error:  # the backup itself succeeded; the game view is optional
            out["ingame_error"] = type(error).__name__
    return out


def live_combat(game, seen=None, vault=None):
    """R4-89, R4-177 (switch, on by default since 19.12.2026): while WoW runs, the results of the running session for the game. Reads the
    log, writes only OmniView's own data add-ons; they become visible after a fight (R4-226, slots) or after /reload. seen: (name, size) of the
    last run; returns the new pair and the result, or None when there is nothing to do."""
    import combatlog_ingame as G
    import combatlog_vault as V
    if wow_running() is not True:
        return None
    addons = Path(game) / "Interface" / "AddOns"
    logs = V.sources(Path(game) / "Logs")
    if not logs or not (addons / "OmniView" / "OmniView.toc").is_file():
        return None
    log = max(logs, key=lambda p: p.stat().st_mtime)
    now = (log.name, log.stat().st_size)
    if seen is not None and tuple(seen) == now:
        return dict(seen=now, unchanged=True)
    vault = Path(vault or data_folder("vault", available=True))
    newest = log.stat().st_mtime
    earlier = [p for p in logs if p != log and p.stat().st_size and newest - p.stat().st_mtime < 86400]
    result = G.prepare_live(addons, vault, log, cache=cache_folder(), still_playing=lambda: wow_running() is True, earlier=earlier)
    return dict(seen=now, **result) if result else None


def combatlog_restore(game, vault=None):
    import combatlog_vault as V
    if wow_running() is not False:
        return None
    return V.restore_deleted(Path(game) / "Logs", Path(vault or data_folder("vault", available=True)))


def sqlite_dates(start, end):
    """Start and exclusive end for two ISO calendar dates in the computer's local timezone."""
    days = date.fromisoformat(start), date.fromisoformat(end)
    if (days[0].isoformat(), days[1].isoformat()) != (start, end) or days[0] > days[1]:
        raise ValueError("Invalid period")
    midnight = datetime.min.time()
    try:
        return (int(datetime.combine(days[0], midnight).timestamp()),
                int(datetime.combine(days[1] + timedelta(days=1), midnight).timestamp()))
    except (OSError, OverflowError) as exc:
        raise ValueError("Invalid period") from exc


def database_export(game, out=None, archive=None, *, snapshots=None, cache=None, days=None, now=None,
                    dates=None, combat_cache=None, publish_farm=False, combat_vault=None, window=None,
                    game_open=False, label=None):
    """Build one fresh SQLite file per account journal from stable local snapshots.

    days: optional excerpt of the last N days (own file name). Session and identity context and time
    anchors are always kept so references stay valid; other events and combat log lines outside the
    window are left out. The full file stays as it is.

    window: (first, last) epoch seconds of an export order from the game (R4-163), label its file name part.
    game_open: allowed while WoW runs (after /reload); the farm map is left alone and a combat log that is
    still being written is left out of this file."""
    from journal_sqlite import build, connect
    from journal_archive import CONTEXT
    from session_windows import SessionWindows
    import sqlite3
    from combatlog_cache import CacheUnreadable, SHARDS, cached, parse
    import farm_map
    from combatlog_inputs import snapshot as combat_snapshot

    if days is not None and (type(days) is not int or not 1 <= days <= 3650):
        raise ValueError("Invalid period")
    until = None
    cutoff = None if days is None else int(now if now is not None else time.time()) - days * 86400
    if dates is not None:
        if days is not None or not isinstance(dates, (tuple, list)) or len(dates) != 2 or not all(
                isinstance(value, str) for value in dates):
            raise ValueError("Invalid period")
        cutoff, until = sqlite_dates(*dates)
    if window is not None:
        if days is not None or dates is not None or type(window[0]) is not int or type(window[1]) is not int \
                or window[0] > window[1]:
            raise ValueError("Invalid period")
        cutoff, until = window[0], window[1] + 1
    bounded = dates is not None or window is not None
    keep = CONTEXT | {"time.anchor@1"}

    def closed_or_allowed():
        return game_open or wow_running() is False

    if not closed_or_allowed():
        return None
    state = load_state()
    game, out = Path(game), Path(out or output_folder("exports", state))
    period = label if label else period_label(state, days, dates)
    if out.resolve().is_relative_to(game.resolve()):
        raise ValueError("The target folder is inside the game folder")
    out.mkdir(parents=True, exist_ok=True)
    written = []
    addons = game / "Interface" / "AddOns"
    farm_snapshots = {} if (publish_farm and not game_open and days is None and not bounded
                             and (addons / "OmniView" / "OmniView.toc").is_file()) else None
    with tempfile.TemporaryDirectory(prefix=".omniview-sql-", dir=out) as temp:
        scratch = Path(temp)
        logs, archive_info = combat_snapshot(game / "Logs", scratch, combat_vault, skip_changing=game_open)

        raw_cutoff = None if cutoff is None else cutoff * 1000
        raw_until = None if until is None else until * 1000
        time_window = (raw_cutoff, raw_until) if raw_cutoff is not None else None
        read_cache = None
        if combat_cache is not None and logs:
            game_key = sha256(os.path.normcase(str(game.resolve())).encode()).hexdigest()[:16]
            try:
                read_cache = cached(Path(combat_cache) / f"v2-{game_key}.sqlite", logs, raw_cutoff, raw_until)
            except (OSError, sqlite3.Error):
                pass  # The private cache is optional; the snapshots remain authoritative.

        for _, _, stream, catalog, rows in journals(game, archive, snapshots=snapshots, cache=cache):
            if not closed_or_allowed():
                return None
            suffix = sha256(str(stream).encode()).hexdigest()[:16]
            name = export_name("sqlite", state, suffix, period=period)
            target = out / f"{name}.sqlite"
            pending = scratch / target.name
            if not bounded:
                def selected():
                    return (e for e in events(catalog, rows)
                            if cutoff is None or e.kind in keep or e.time is None or e.time >= cutoff)
                windows = None
            else:
                def selected():
                    return (e for e in events(catalog, rows)
                            if (e.time is not None and cutoff <= e.time < until)
                            or (e.kind in keep and (e.time is None or e.time < until)))
                # A session spanning a boundary remains recognizable for combat-log matches.
                windows = SessionWindows(events(catalog, rows))
            opening = opening_wallets(catalog, rows, selected()) if cutoff is not None else None
            if read_cache is not None:
                try:
                    with closing(connect(pending)) as db:
                        build(selected(), db, combat_loader=read_cache, session_windows=windows,
                              opening=opening, time_window=time_window, catalog=catalog)
                except CacheUnreadable:
                    pending.unlink()
                    read_cache = None
            if read_cache is None:
                with closing(connect(pending)) as db:
                    build(selected(), db, session_windows=windows, opening=opening, time_window=time_window,
                          catalog=catalog, combat_rows=tuple(parse(logs, parser, raw_cutoff, raw_until)
                                            for _, _, parser, _ in SHARDS))
            with closing(connect(pending)) as db:
                db.execute("CREATE TABLE omniview_export (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
                combat_rows, matched = db.execute(
                    "SELECT count(*), count(session) FROM combatlog"
                ).fetchone()
                info = dict(rows=db.execute("SELECT count(*) FROM events").fetchone()[0], combat_rows=combat_rows, matched=matched, log_files=len(logs), **archive_info)
                if opening:
                    info["confirmed_opening_wallets"] = len(opening)
                if days:
                    info["window_days"] = days
                if dates is not None:
                    info.update(window_start=dates[0], window_end=dates[1],
                                window_start_epoch=cutoff, window_end_epoch_exclusive=until)
                if window is not None:
                    info.update(window_start_epoch=cutoff, window_end_epoch_exclusive=until)
                db.executemany("INSERT INTO omniview_export VALUES (?, ?)", (
                    ("sources", "OmniView SavedVariables, OmniView journal archive, combat log originals and verified combat vault inputs"),
                    ("join", "Combat log epoch milliseconds mapped to unambiguous OmniView session time windows; "
                             "combat_ctx.session_actor identifies the journal session owner, not the combat source or target"),
                    ("created", datetime.now().astimezone().isoformat(timespec="seconds")),
                    *((k, str(v)) for k, v in info.items()),
                ))
                db.commit()
                if db.execute("PRAGMA quick_check").fetchone() != ("ok",):
                    raise ValueError("SQLite integrity check failed")
                if farm_snapshots is not None:
                    farm_snapshots[stream] = farm_map.records(db)
            info["bytes"] = pending.stat().st_size
            pending.replace(target)
            written.append((target, info))
    if farm_snapshots:
        if wow_running() is not False:
            written[-1][1]["farm_map_error"] = "WoW is running"
        else:
            try:
                farm_map.publish(addons, farm_snapshots, game_closed=lambda: wow_running() is False)
            except (OSError, ValueError) as exc:
                written[-1][1]["farm_map_error"] = str(exc)
    return written


def farm_values(game, archive=None, *, snapshots=None, cache=None):
    """QA-006: refresh the farm map of the game without leaving an export file.

    The same build as the full export, in a temporary folder and without the combat log, which the farm
    values do not use. Returns None while WoW runs, else the number of accounts and rows."""
    from journal_sqlite import STREAMED, build, connect
    import farm_map
    BULKY = STREAMED - {"movement.block@1", "movement.block@2"}

    addons = Path(game) / "Interface" / "AddOns"
    if wow_running() is not False:
        return None
    if not (addons / "OmniView" / "OmniView.toc").is_file():
        return dict(accounts=0, rows=0)
    streams = {}
    with tempfile.TemporaryDirectory(prefix="omniview-farm-") as temp:
        for index, (_, _, stream, catalog, rows) in enumerate(journals(game, archive, snapshots=snapshots, cache=cache)):
            with closing(connect(Path(temp) / f"{index}.sqlite")) as db:
                # the bulky rows have no part in the farm values
                build(events(catalog, rows, kinds=set(catalog) - BULKY), db, catalog=catalog)
                streams[stream] = farm_map.records(db)
    if wow_running() is not False:
        return None
    if streams:
        farm_map.publish(addons, streams, game_closed=lambda: wow_running() is False)
    return dict(accounts=len(streams), rows=sum(map(len, streams.values())))


def pack_sqlite(source):
    """Make a ZIP of one SQLite export and verify its member before publishing the local file."""
    import zipfile
    from hashlib import file_digest

    source = Path(source).resolve(strict=True)
    if source.suffix.lower() != ".sqlite" or not source.is_file() or "\n" in source.name or "\r" in source.name:
        raise ValueError("Not a SQLite file")
    destination = source.with_suffix(source.suffix + ".zip")
    if destination.exists():
        raise FileExistsError("This database already has a ZIP file")
    with tempfile.TemporaryDirectory(prefix=".omniview-zip-", dir=source.parent) as directory:
        staged = Path(directory) / destination.name
        checksum = sha256()
        with source.open("rb") as database:
            before = os.fstat(database.fileno())
            if database.read(16) != b"SQLite format 3\0":
                raise ValueError("Invalid SQLite file header")
            database.seek(0)
            with zipfile.ZipFile(staged, "x", compression=zipfile.ZIP_DEFLATED) as package:
                with package.open(source.name, "w", force_zip64=True) as member:
                    while chunk := database.read(1024 * 1024):
                        checksum.update(chunk)
                        member.write(chunk)
                digest = checksum.hexdigest()
                package.writestr("SHA256SUMS", f"{digest}  {source.name}\n")
        after = source.stat()
        if (before.st_ino, before.st_size, before.st_mtime_ns) != (after.st_ino, after.st_size, after.st_mtime_ns):
            raise ValueError("The SQLite file changed while it was packed")
        with zipfile.ZipFile(staged) as package, package.open(source.name) as member:
            if file_digest(member, "sha256").hexdigest() != digest:
                raise ValueError("The ZIP file could not be verified")
        if os.name == "nt":
            staged.rename(destination)
        else:
            os.link(staged, destination)
    return destination


def relieve(game, archive=None, *, backup_progress=None, upgrade_progress=None):
    """Lossless relief of the save file (journal_offload); refuses while WoW runs."""
    import journal_offload
    state = load_state()
    backup = data_folder("backups", state, available=True)
    return journal_offload.main(Path(game), backup_paths.journal_archive(backup) if archive is None else archive,
                                vault=backup / "history.sqlite", exports=output_folder("exports", state),
                                combat_cache=cache_folder(state), backup_progress=backup_progress,
                                upgrade_progress=upgrade_progress,
                                places=storage_places(state))


# QA-010: removing old data (tools/data_removal.py). The game file is never written; WoW must be closed.
def _removal_folders(state=None):
    state = load_state() if state is None else state
    backup = data_folder("backups", state, available=True)
    vault = data_folder("vault", state)
    return backup_paths.journal_archive(backup), vault, backup


def _removal_journal(game):
    """(stream, rows already out of the game file, catalog, rows) of the one account journal, or None."""
    snapshots = [(p, r) for p, r in account_snapshots(game)
                 if isinstance(r.get("OmniViewDB"), dict) and "reloaded" in r["OmniViewDB"]]
    if len(snapshots) > 1:
        raise ValueError("More than one account journal")
    for _, roots, stream, catalog, rows in journals(game, snapshots=snapshots):
        return stream, roots["OmniViewDB"]["reloaded"].get("base", 0), catalog, rows
    return None


def removal_preview(game, days):
    """What would go if everything older than `days` days (0: everything already moved out) were removed."""
    import data_removal
    if wow_running() is not False:
        return None
    archive, vault, _ = _removal_folders()
    data_removal.recover(archive)
    before = int(time.time()) - days * 86400
    return data_removal.preview(_removal_journal(game), archive, Path(game) / "Logs", vault, before)


def _after_removal(game, logs):
    """The game's older data and the receipt follow the changed archive."""
    if logs:
        import combatlog_ingame
        clear_cache()
        addons = Path(game) / "Interface" / "AddOns"
        if (addons / "OmniView" / "OmniView.toc").is_file():
            combatlog_ingame.prepare(addons, data_folder("vault"), game_closed=lambda: wow_running() is False,
                                     cache=cache_folder())
    relieve(game)


def remove_data(game, before, groups, *, progress=None):
    import data_removal
    if wow_running() is not False:
        return None
    archive, vault, backup = _removal_folders()
    receipt = data_removal.remove(_removal_journal(game), archive, Path(game) / "Logs", vault, backup, before, groups,
                                  progress=progress)
    if receipt:
        _after_removal(game, receipt["logs"])
    return receipt or {}


def undo_removal(game, name, *, progress=None):
    import data_removal
    if wow_running() is not False:
        return None
    archive, vault, backup = _removal_folders()
    receipt = data_removal.undo(archive, vault, backup, name, progress=progress)
    _after_removal(game, receipt["logs"])
    return receipt


def purge_removed(names=None):
    """Ends safety copies whose 30 days are over, or the named one on the owner's word."""
    import data_removal
    _, vault, backup = _removal_folders()
    return data_removal.purge(vault, backup, backup / "history.sqlite", names=names)


def removals(state=None):
    """Safety copies for the storage page, newest first."""
    import data_removal
    try:
        return [dict(id=r["id"], at=r["at"], until=r["until"], groups=r["groups"], rows=r["rows"], logs=len(r["logs"]))
                for r in data_removal.receipts(_removal_folders(state)[2])]
    except (OSError, ValueError):
        return []


# PLAN block 28 (R4-147, R4-169): several journals of one account become one -----------------------------------------
MERGE_FOLDER = "Zusammenführung"


def merge_default_folders(game):
    """Folders where data set aside by an earlier fresh start lies (tools/frischer_start.py), if any."""
    game = Path(game)
    out = [Path.home() / "Backups" / "OmniView-beiseite", game.parent.parent / "OmniView-beiseite"]
    return [str(p) for p in out if p.is_dir()]


def _game_journal(game):
    """(account folder, stream, rows) of the one account journal in the game, or None."""
    import journal_merge
    found = []
    for entry in save_files(game):
        if "character" not in entry:
            j = journal_merge.journal_stream(entry["path"])
            if j:
                found.append((entry["path"].parent.parent, *j))
    if len(found) > 1:
        raise ValueError("More than one account journal")
    return found[0] if found else None


def merge_candidates(game, folders):
    """The game's journal and every other journal found in `folders`: {current, others=[{account, stream, rows,
    archive}]}. Only counts and folders; nothing is changed."""
    import journal_merge
    archive = backup_paths.journal_archive(data_folder("backups", available=True))
    current = _game_journal(game)
    others = [dict(account=str(f["account"]), stream=f["stream"], rows=f["rows"],
                   archive=str(f["archive"]) if f["archive"] else "")
              for f in journal_merge.find_journals(folders, [archive])
              if not current or f["stream"] != current[1]]
    return dict(current=current and dict(account=str(current[0]), stream=current[1], rows=current[2]), others=others)


def merge_journals(game, others, old_pages=False):
    """Merges the game's journal with the chosen others (dicts as merge_candidates gives them); refuses while WoW runs.
    The result is built in the backups folder, every OmniView save file of the account is saved there first, then the
    game's files are replaced and the Companion moves the older part out as usual. None while WoW runs."""
    import journal_merge
    if wow_running() is not False:
        return None
    archive = backup_paths.journal_archive(data_folder("backups", available=True))
    current = _game_journal(game)
    if not current or not others:
        raise ValueError("Nothing to merge")
    account, stream, _ = current
    stage = data_folder("backups", available=True) / MERGE_FOLDER / time.strftime("%Y%m%d-%H%M%S")
    stage.mkdir(parents=True)
    mine = str(archive) if (archive / stream / "000001").is_dir() else ""
    report = journal_merge.run([o["account"] for o in others] + [str(account)], [o["archive"] for o in others] + [mine],
                               stage / "ergebnis", keep_old_pages=old_pages)
    note = journal_merge.install(stage / "ergebnis", account, archive, stage / "vorher",
                                 closed=lambda: wow_running() is False)
    relieve(game)
    return dict(report, backup=str(stage / "vorher"), previous=note["previous"])


def merge_backups(state=None):
    """Backups made before a merge, newest first: [{backup, at, stream, previous}] (for the undo button)."""
    out = []
    try:
        folder = data_folder("backups", state) / MERGE_FOLDER
        for note in sorted(folder.glob("*/vorher/zusammenfuehrung.json"), reverse=True):
            data = json.loads(note.read_text(encoding="utf-8"))
            if data.get("undone"):
                continue
            out.append(dict(backup=str(note.parent), at=data["at"], stream=data["stream"], previous=data["previous"]))
    except (OSError, ValueError, KeyError):
        pass
    return out


def undo_merge(game, backup):
    import journal_merge
    if wow_running() is not False:
        return None
    current = _game_journal(game)
    note = journal_merge.undo(backup, current[0], closed=lambda: wow_running() is False)
    relieve(game)
    return note


# QA-015: the parts of the storage overview, biggest question first: what grows while playing
STORAGE_PARTS = dict(saves=("saves",), history=("historyBytes",), combat=("combat",), combatArchive=("combatArchive",),
                     archive=("archiveBytes", "vault", "backupBytes"), exports=("sqlite", "zipBytes", "textBytes"),
                     cache=("combatCache",), other=("reportBytes", "programBytes"))


def storage_overview(game, state=None):
    """Every part with its size and folder, from the same measurement as the storage page in the game."""
    import journal_offload
    state = load_state() if state is None else state
    game, backup = Path(game), data_folder("backups", state)
    m = journal_offload.measure_storage(game, backup_paths.journal_archive(backup), backup / "history.sqlite",
                                        output_folder("exports", state), None, combat_cache=cache_folder(state),
                                        places=storage_places(state))
    folders = dict(saves=game / "WTF", history=game / "Interface/AddOns", combat=game / "Logs",
                   combatArchive=data_folder("vault", state), archive=backup, exports=output_folder("exports", state),
                   cache=cache_folder(state), other=HOME)
    parts = []
    for key, fields in STORAGE_PARTS.items():
        known = [m[f] for f in fields if f in m]
        parts.append(dict(key=key, bytes=sum(known) if known else None, folder=str(folders[key])))
    return dict(parts=parts, total=sum(p["bytes"] or 0 for p in parts), disk=m.get("diskBytes"))


def clear_cache(state=None):
    """The combat log cache only speeds exports up; the next export builds it again."""
    import combatlog_cache
    folder = cache_folder(load_state() if state is None else state)
    removed = 0
    for path in combatlog_cache.own_files(folder):
        removed += path.stat().st_size
        path.unlink()
    return removed


def storage_places(state=None):
    """QA-021: every folder the Companion fills, so the storage page counts all of it."""
    settings = load_state() if state is None else state

    def outputs(*kinds):
        found = {}
        for kind, name in kinds:
            # older files stay in the standard folder after a change, and in the old one until it is removed
            found[globals()[name]] = True
            found[globals()[name].with_name(LEGACY_FOLDERS[name])] = True
            found.setdefault(output_folder(kind, settings), False)
        return list(found.items())

    programs = []
    if getattr(sys, "frozen", False):
        base = Path(sys.executable).resolve().parent
        if (base / "_internal").is_dir() and base.name.casefold().startswith(("omniview", "programm", backup_paths.OLD_NAME.casefold())):
            programs.append(base)
    return dict(exports=outputs(("exports", "EXPORTS")),
                reports=outputs(("reports", "REPORTS"), ("checks", "CHECKS"), ("logs", "PROTOCOLS")),
                combat_archive=data_folder("vault", settings), backups=data_folder("backups", settings),
                home=HOME, programs=programs)


# Error reports -----------------------------------------------------------------------------------------
def open_reports(roots, state):
    db = roots.get("OmniViewDB") or {}
    done = state.get("reports", {})
    return [j for j in as_list(db.get("reportJobs")) if isinstance(j, dict) and j.get("state") == "open"
            and isinstance(j.get("text"), str) and str(j.get("id")) not in done]


def run_reports(game, out=None, state_path=None, archive=None, lang="de", *, snapshots=None, cache=None):
    """Writes every open error report with a pseudonymized journal excerpt (from .. to of the order).
    Returns the local files and their row counts."""
    state_path = state_path or STATE
    state = load_state(state_path)
    out = out or output_folder("reports", state)
    if archive is None:
        archive = backup_paths.journal_archive(data_folder("backups", state, available=True))
    written = []
    for path, roots, stream, catalog, rows in journals(game, archive, snapshots=snapshots, cache=cache,
                                                        wanted=lambda roots: open_reports(roots, state)):
        for job in open_reports(roots, state):
            lo, hi = job.get("from"), job.get("to")
            excerpt, info = ai_export(catalog, rows, None, (None, None), True, lang, game,
                                      window=(lo, hi) if isinstance(lo, (int, float)) and isinstance(hi, (int, float)) else None)
            out_dir = Path(out)
            out_dir.mkdir(parents=True, exist_ok=True)
            dest = out_dir / f"{REPORT_NAMES[lang]}-{datetime.now():%Y%m%d-%H%M%S}-{job.get('id')}.txt"
            dest.write_text(job["text"].rstrip("\n") + "\n\n" + excerpt, encoding="utf-8", newline="\n")
            # R4-120: "Senden" in the game is the player's consent; the Companion then sends without a click
            info = dict(info, bytes=dest.stat().st_size, send=job.get("send") is True)
            state.setdefault("reports", {})[str(job.get("id"))] = dict(
                file=dest.name, at=datetime.now().isoformat(timespec="seconds"))
            written.append((dest, info))
    save_state(state, state_path)
    return written


# Self-checks ---------------------------------------------------------------------------------------------
CHECK_KEYS = ("size", "base", "values", "share", "stage", "guardDev", "bytes", "bph", "quality", "next", "nextDays",
              "forecastDev", "worst", "worstUs", "indexMs", "goldUnknown", "memoryKB", "errors")


RECENT_DAYS = 7   # owner 19.12.2026: only what is new concerns the player; older errors stay in the summary file


REJECTED = re.compile(r"^(value|required|fields|restricted|time|context|unknown-type) ([a-z][a-z0-9_.]*@\d+)(?: (\w+:\w+=\w+))?$")


def rejected_rows(entries):
    """R4-170: which row types (and fields) the add-on could not save, with their number. Names of the add-on's own
    types and fields only, never a value."""
    out = {}
    for e in entries:
        hit = REJECTED.match(str(e.get("m", ""))) if e.get("s") == "journal" else None
        if hit:
            key = " ".join(part for part in hit.groups() if part)
            out[key] = out.get(key, 0) + int(e.get("n") or 1)
    return out


def self_check(roots, now=None):
    """Summary of the add-on's own self-checks and log (OmniViewDB.diag): counts and measured values only.
    warnings are measurements for the developer (memory, timing, forecast …), never something the player must do;
    recent_errors / recent_lost: error lines of the last RECENT_DAYS days and how often they happened."""
    diag = (roots.get("OmniViewDB") or {}).get("diag") or {}
    checks = [c for c in as_list(diag.get("checks")) if isinstance(c, dict)]
    entries = [e for e in as_list(diag.get("entries")) if isinstance(e, dict)]
    warnings = {}
    for c in checks:
        for w in as_list(c.get("warn")):
            warnings[w] = warnings.get(w, 0) + 1
    errors = [e for e in entries if e.get("l") == "error"]
    since = (time.time() if now is None else now) - RECENT_DAYS * 86400
    # every error is an add-on fault; a Lua error or a failed handler need not have cost an event
    recent = [e for e in errors if isinstance(e.get("t"), (int, float)) and e["t"] >= since]

    def times(e):
        try:
            return max(1, int(e.get("n") or 1))
        except (TypeError, ValueError):
            return 1
    last = checks[-1] if checks else {}
    devs = [abs(c["guardDev"]) for c in checks if isinstance(c.get("guardDev"), (int, float))]
    fdevs = [abs(c["forecastDev"]) for c in checks if isinstance(c.get("forecastDev"), (int, float))]
    return dict(checks=len(checks), entries=len(entries), errors=len(errors), warnings=warnings,
                recent_errors=len(recent), recent_lost=sum(times(e) for e in recent),
                last={k: last.get(k) for k in CHECK_KEYS if last.get(k) is not None},
                guard_dev_max=max(devs) if devs else None, forecast_dev_max=max(fdevs) if fdevs else None,
                rejected=rejected_rows(errors),
                error_lines=[str(e.get("m", ""))[:200] for e in errors[-10:]])


def self_check_text(summary, lang="de"):
    de = lang == "de"
    lines = ["OMNIVIEW-SELFCHECK/1",
             f"@checks {summary['checks']} log={summary['entries']} errors={summary['errors']}",
             "@last " + " ".join(f"{k}={v}" for k, v in summary["last"].items())]
    if summary["guard_dev_max"] is not None:
        lines.append(f"@model guard_dev_max={summary['guard_dev_max']:.3f}")
    if summary["forecast_dev_max"] is not None:
        lines.append(f"@model forecast_dev_max={summary['forecast_dev_max']:.3f}")
    for w, n in sorted(summary["warnings"].items()):
        lines.append(f"@warn {w} x{n}")
    lines += [f"@error {m}" for m in summary["error_lines"]]
    lines.append("@end")
    lost = summary.get("recent_lost", 0)
    verdict = ("Alles in Ordnung." if de else "All fine.") if not lost else (
        f"{lost} Fehler im Add-on in den letzten {RECENT_DAYS} Tagen." if de else
        f"{lost} add-on error(s) in the last {RECENT_DAYS} days.")
    return "\n".join(lines) + "\n", verdict


def run_self_checks(game, out=None, lang="de", *, snapshots=None):
    """Writes one self-check summary per account from the same stable save copy."""
    out = Path(out or output_folder("checks"))
    written = []
    if snapshots is None:
        snapshots = account_snapshots(game)
    for _, roots in snapshots:
        db = roots.get("OmniViewDB")
        if not isinstance(db, dict) or not isinstance(db.get("diag"), dict):
            continue
        summary = self_check(roots)
        text, verdict = self_check_text(summary, lang)
        out.mkdir(parents=True, exist_ok=True)
        dest = out / f"{CHECK_NAMES[lang]}-{datetime.now():%Y%m%d-%H%M%S}-{len(written) + 1}.txt"
        dest.write_text(text, encoding="utf-8", newline="\n")
        # R4-122: the counts go along, so the window words the verdict in its current language
        written.append((dest, verdict, summary["recent_lost"], summary["recent_errors"]))
    return written


# R4-61 · Movable data folders ----------------------------------------------------------------------------
DATA_FOLDERS = ("backups", "vault")


def data_folder(kind, state=None, *, available=False):
    """Report the selected path even when its drive is disconnected."""
    settings = load_state() if state is None else state
    if kind == "backups":
        return backup_paths.backup_folder(settings, available=available)
    path = backup_paths.chosen(kind, settings)
    if path is None:
        return standard_folder("COMBAT_VAULT")
    return backup_paths.require_folder(path) if available else path


def cache_folder(state=None):
    """The cache can be rebuilt in the default folder if its selected drive is absent."""
    settings = load_state() if state is None else state
    path = backup_paths.chosen("cache", settings)
    return path if path is not None and path.is_dir() else standard_folder("COMBAT_CACHE")


def _overlap(first, second):
    return first.is_relative_to(second) or second.is_relative_to(first)


def folder_target(kind, target, state, game=None):
    target = Path(target)
    if not target.is_absolute():
        raise ValueError("Target must be absolute")
    target = target.resolve()
    if (game and _overlap(target, Path(game).resolve())) or any(
            part.casefold() in FLAVORS for part in target.parts):
        raise ValueError("Target overlaps the game folder")
    for other in (*DATA_FOLDERS, "cache"):
        if other == kind:
            continue
        paths = (cache_folder(state), backup_paths.chosen("cache", state)) if other == "cache" else (
            data_folder(other, state), data_folder(other, {}))
        if any(path is not None and _overlap(target, path.resolve()) for path in paths):
            raise ValueError("Target overlaps another data folder")
    return target


def _hash(path):
    with path.open("rb") as handle:
        digest = sha256()
        for block in iter(lambda: handle.read(1 << 20), b""):
            digest.update(block)
    return digest.hexdigest()


def _folder_contents(folder):
    contents = {}

    def walk(directory):
        for path in sorted(directory.iterdir()):
            info = path.lstat()
            if stat.S_ISLNK(info.st_mode) or getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT:
                raise ValueError("Link in the archive: " + path.name)
            relative = path.relative_to(folder)
            if stat.S_ISDIR(info.st_mode):
                contents[relative] = None
                walk(path)
            elif stat.S_ISREG(info.st_mode):
                contents[relative] = (info.st_size, info.st_mtime_ns, info.st_ino)
            else:
                raise ValueError("Unsupported file type in the archive: " + path.name)

    try:
        info = folder.stat()
    except FileNotFoundError:
        return contents
    if not stat.S_ISDIR(info.st_mode):
        raise ValueError("Source must be a folder")
    walk(folder)
    return contents


def move_data_folder(kind, target, state=None, progress=None, *, game=None, use_default=False):
    """Verify a copy before making it available for the application to select."""
    if kind not in DATA_FOLDERS:
        raise ValueError("kind")
    if wow_running() is not False:
        return dict(refused="wow_open")
    state = load_state() if state is None else state
    selected = data_folder(kind, state, available=True)
    if selected.is_symlink() or (hasattr(selected, "is_junction") and selected.is_junction()):
        raise ValueError("Link as source folder")
    source = selected.resolve()
    target = folder_target(kind, target, state, game)
    if use_default and target != data_folder(kind, {}).resolve():
        raise ValueError("Not the default folder")
    if _overlap(source, target):
        raise ValueError("Target overlaps the source")
    if target.exists() and not target.is_dir():
        raise ValueError("Target must be a folder")
    contents = _folder_contents(source)
    files = [relative for relative, info in contents.items() if info is not None]
    total = sum(contents[relative][0] for relative in files)
    result = dict(kind=kind, target=str(target), old=str(source), files=len(files), bytes=total, use_default=use_default)

    if target.is_dir() and any(target.iterdir()):
        # An untouched copy left by a previous move can be reused when returning to the default.
        if not use_default:
            raise ValueError("Target folder is not empty")
        existing = _folder_contents(target)
        if (existing.keys() != contents.keys()
                or any((existing[path] is None) != (info is None) for path, info in contents.items())
                or any(_hash(source / path) != _hash(target / path) for path in files)
                or _folder_contents(target) != existing):
            raise ValueError("The default folder contains different data")
        if _folder_contents(source) != contents:
            raise OSError("Source changed during verification")
        return result if wow_running() is False else dict(refused="wow_open")

    target.parent.mkdir(parents=True, exist_ok=True)
    if shutil.disk_usage(target.parent).free < total * 1.05 + (64 << 20):
        raise OSError("Not enough free space")
    with tempfile.TemporaryDirectory(prefix=".omniview-move-", dir=target.parent) as temp:
        staged = Path(temp) / "copy"
        staged.mkdir()
        for relative, info in contents.items():
            if info is None:
                (staged / relative).mkdir(parents=True, exist_ok=True)
        for index, relative in enumerate(files, 1):
            original, copied = source / relative, staged / relative
            shutil.copy2(original, copied)
            if _hash(original) != _hash(copied):
                raise OSError("Copy differs: " + relative.name)
            if progress:
                progress(index, len(files))
        if _folder_contents(source) != contents:
            raise OSError("Source changed during the copy")
        if wow_running() is not False:
            return dict(refused="wow_open")
        if target.is_dir():
            target.rmdir()
        staged.rename(target)
    return result


# QA-014 · Old German folder names -------------------------------------------------------------------------
def old_folders(state=None):
    """(old, new) of every folder still carrying a German name. A folder the owner chose himself stays."""
    state = load_state() if state is None else state
    pairs = [(globals()[name].with_name(old), globals()[name]) for name, old in LEGACY_FOLDERS.items()]
    try:
        backups = data_folder("backups", state, available=True)
        pairs.append((backups / "Journalarchiv", backups / "Journal archive"))
    except OSError:
        pass  # the drive is not connected now; the next start looks again
    chosen = [Path(value) for key in ("output_folders", "data_folders")
              for value in (state.get(key) or {}).values() if isinstance(value, str) and value]
    return [(old, new) for old, new in pairs
            if old.is_dir() and not any(path == old or path.is_relative_to(old) for path in chosen)]


def _signature(contents):
    digest = sha256()
    for relative, info in sorted(contents.items(), key=lambda item: item[0].as_posix()):
        digest.update(f"{relative.as_posix()}|{info and info[:2]}\n".encode("utf-8", "surrogatepass"))
    return digest.hexdigest()


def _copy_checked(source, target):
    shutil.copy2(source, target)
    if _hash(source) != _hash(target):
        raise OSError("Copy differs: " + source.name)


def adopt_folder(old, new, known=None):
    """Copy an old folder to its new name, compare every file and only then make it visible. Files an older
    Companion added later are copied as well; nothing existing is replaced and the old folder never changes.
    Returns (signature of the old contents, files copied, files that differ)."""
    contents = _folder_contents(old)
    signature = _signature(contents)
    if new.is_dir() and signature == known:
        return signature, 0, 0
    files = [relative for relative, info in contents.items() if info is not None]
    fresh = not new.exists()
    missing = files if fresh else [relative for relative in files if not (new / relative).exists()]
    differ = 0 if fresh else sum(_hash(old / relative) != _hash(new / relative)
                                 for relative in files if (new / relative).is_file() and relative not in set(missing))
    total = sum(contents[relative][0] for relative in missing)
    if shutil.disk_usage(old.parent).free < total * 1.05 + (64 << 20):
        raise OSError("Not enough free space")
    with tempfile.TemporaryDirectory(prefix=".omniview-move-", dir=old.parent) as temp:
        staged = Path(temp) / "copy"
        staged.mkdir()
        for relative, info in contents.items():
            if info is None:
                (staged / relative).mkdir(parents=True, exist_ok=True)
        for relative in missing:
            _copy_checked(old / relative, staged / relative)
        if _folder_contents(old) != contents:
            raise OSError("The folder changed during the copy")
        if fresh:
            staged.rename(new)
        else:
            for relative, info in contents.items():
                if info is None:
                    (new / relative).mkdir(parents=True, exist_ok=True)
            for relative in missing:
                (staged / relative).rename(new / relative)
    return signature, len(missing), differ


def adopt_folders(state_path=None, only=None, *, skip=()):
    """Move all old folders. One that cannot be copied stays in use under its old name until the next start."""
    out = dict(files=0, moved=0, failed=[], differ=0)
    for old, new in old_folders(load_state(state_path)):
        if (only is not None and new not in only) or new in skip:
            continue
        key = str(old)
        try:
            signature, files, differ = adopt_folder(old, new, (load_state(state_path).get("adopted_folders") or {}).get(key))
        except (OSError, ValueError) as exc:
            out["failed"].append(f"{new.name}: {exc}")
            continue
        out["files"] += files
        out["differ"] += differ
        state = load_state(state_path)
        saved = state.setdefault("adopted_folders", {})
        # only a folder that is completely and identically under its new name may be offered for removal
        value = None if differ else signature
        if saved.get(key) != value or files:
            out["moved"] += 1
        if saved.get(key, 0) != value:
            saved[key] = value
            save_state(state, state_path)
    return out


def removable_folders(state=None):
    """Old folders whose checked copy exists and that did not change since."""
    state = load_state() if state is None else state
    saved = state.get("adopted_folders") or {}
    out = []
    for old, new in old_folders(state):
        try:
            if new.is_dir() and saved.get(str(old)) and saved[str(old)] == _signature(_folder_contents(old)):
                out.append(old)
        except (OSError, ValueError):
            continue
    return out


def recycle(path):
    """Into the Windows recycle bin, never a direct deletion (Windows asks if a folder is too big for it)."""
    import ctypes
    from ctypes import wintypes

    class Operation(ctypes.Structure):
        _fields_ = [("hwnd", wintypes.HWND), ("wFunc", wintypes.UINT), ("pFrom", wintypes.LPCWSTR),
                    ("pTo", wintypes.LPCWSTR), ("fFlags", ctypes.c_uint16), ("fAnyOperationsAborted", wintypes.BOOL),
                    ("hNameMappings", ctypes.c_void_p), ("lpszProgressTitle", wintypes.LPCWSTR)]

    silent, no_confirmation, allow_undo, no_error_window, warn_if_deleted = 0x4, 0x10, 0x40, 0x400, 0x4000
    buffer = ctypes.create_unicode_buffer(str(Path(path).resolve()) + "\0")
    operation = Operation(None, 3, ctypes.cast(buffer, wintypes.LPCWSTR), None,
                          silent | no_confirmation | allow_undo | no_error_window | warn_if_deleted, False, None, None)
    code = ctypes.windll.shell32.SHFileOperationW(ctypes.byref(operation))
    if code or operation.fAnyOperationsAborted or Path(path).exists():
        raise OSError(f"Recycle bin error {code}")


def recycle_old_folders(state_path=None, *, remove=None):
    done, failed = 0, []
    for old in removable_folders(load_state(state_path)):
        try:
            (remove or recycle)(old)
            done += 1
        except OSError as exc:
            failed.append(f"{old.name}: {exc}")
    return dict(removed=done, failed=failed)
