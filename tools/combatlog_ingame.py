"""Combat log results of past sessions for the game (BACKLOG 12.12.2026 "Kampflogdaten der letzten Sitzung im Spiel").

The add-on may not read the combat log live (COMBAT_LOG_EVENT_UNFILTERED is reserved for the Blizzard UI in
Forever). After the session the Companion reads the log the game itself wrote (from the lossless vault, so
deleted originals count too) and writes small aggregates as a separate load-on-demand data add-on
OmniView_CombatLog: own deaths with the last hit before them, and totals per log file (damage done and taken,
healing, kills, deaths). Never raw lines, never code: one table, replaced atomically.

Every row carries the own character it belongs to (QA-030: the interface filters by character, rows without
one vanished as soon as the character was known). The result of each packed log is kept in the cache folder,
because a finished log never changes.
"""
from __future__ import annotations

import hashlib
import io
import json
import lzma
import os
from pathlib import Path

from backup_paths import OLD_NAME
from combatlog_history import records
from journal_archive import require

FOLDER = "OmniView_CombatLog"
DATA = "CombatLog.lua"
TOC_FILE = "OmniView_CombatLog.toc"
INTERFACE = 16001
KEEP_DEATHS, KEEP_SESSIONS = 500, 200
# R4-39 (owner 13.12.2026): per minute of every session, so the game can show damage per minute over any
# period. One small row per minute with activity; about 200,000 minutes = 3,300 hours of play.
KEEP_MINUTES = 200_000
MINUTE_FIELDS = ("done", "taken", "healed", "kills", "deaths")
LAST_HIT_WINDOW_MS = 10_000
SELF = ("me", "pet")


def damage(event):
    return event.endswith("_DAMAGE") or event in ("DAMAGE_SHIELD", "DAMAGE_SPLIT")


class Summary:
    """One log file. The own character comes from the file itself; own rows before its first mention (a pet
    strikes first) belong to the first one named."""
    VERSION = 2  # 2: damage of other players' pets counts for their owner

    def __init__(self):
        self.me = None
        self.sessions, self.deaths, self.minutes, self.group = [], [], {}, {}
        self.abilities, self.spells = {}, {}
        self.last = None
        # pets of group members: the log names the owner when the pet is summoned and in the detail block of its
        # hits, often only after the first hits. They wait here until the file is read.
        self.owners, self.names, self.waiting = {}, {}, {}

    def own(self, guid):
        if not guid.startswith("Player-") or guid == self.me:
            return
        if self.me is None:
            for s in self.sessions:
                s["own"] = guid
            for table in (self.minutes, self.group, self.abilities, self.waiting):
                for key in [k for k in table if k[1] is None]:
                    table[(key[0], guid, *key[2:])] = table.pop(key)
            self.me = guid
        else:  # another character in the same file
            self.me, self.last = guid, None
            self.sessions.append(self.session())

    def session(self):
        return dict(start=None, stop=None, done=0, taken=0, healed=0, kills=0, deaths=0, own=self.me)

    def add(self, t, key, value):
        self.sessions[-1][key] += value
        row = self.minutes.setdefault((t // 60_000 * 60, self.me), dict.fromkeys(MINUTE_FIELDS, 0))
        row[key] += value

    def member(self, r, field, value):
        """Damage and healing of the own group, one row per minute and player (own pets count for the player)."""
        own, minute = r["src_role"] in SELF, r["t_ms"] // 60_000 * 60
        if r["src_role"] == "group-pet":
            row = self.waiting.setdefault((minute, self.me, r["src_guid"], r["src_name"]), [0, 0])
            row[field] += value
        elif own or r["src_role"] == "group-player":
            name = None if own else r["src_name"]
            if own or name not in ("", "nil", None):
                row = self.group.setdefault((minute, self.me, name), [0, 0, 0])
                row[field] += value
                if r["src_role"] == "pet" and field == 0:
                    row[2] += value

    def pets(self):
        """Give the waiting hits to the owners; a pet whose owner the log never names keeps its own name."""
        for (minute, me, guid, name), (done, healed) in self.waiting.items():
            owner = self.owners.get(guid)
            who = None if owner and owner == me else self.names.get(owner) or name
            if who in ("", "nil"):
                continue
            row = self.group.setdefault((minute, me, who), [0, 0, 0])
            row[0] += done
            row[1] += healed
            row[2] += done
        self.waiting = {}

    def ability(self, r, amount):
        pet, spell = r["src_role"] == "pet", r["spell"]
        if spell == "swing":
            ident = 0
        elif isinstance(spell, str) and spell.isascii() and spell.isdecimal() and int(spell) < 2**31:
            ident = int(spell)
        else:
            return
        if r["spell_name"] and (ident not in self.spells or r["t_ms"] > self.spells[ident][0]):
            self.spells[ident] = (r["t_ms"], r["spell_name"])
        row = self.abilities.setdefault((r["t_ms"] // 60_000 * 60, self.me, ident, int(pet)), [0, 0, 0])
        row[0] += amount
        row[1] += 1
        row[2] += int(r.get("crit") == 1)

    def read(self, lines):
        return self.feed(lines).finish()

    def finish(self):
        self.pets()
        self.sessions = [s for s in self.sessions if s["start"] is not None]
        return self

    def feed(self, lines):
        if not self.sessions:
            self.sessions.append(self.session())
        for r in records(lines):
            t, ev = r["t_ms"], r["event"]
            for side in ("src", "dst"):
                if r[side + "_role"] == "me":
                    self.own(r[side + "_guid"])
                elif r[side + "_role"] == "group-player" and r[side + "_name"] not in ("", "nil"):
                    self.names[r[side + "_guid"]] = r[side + "_name"]
            if ev == "SPELL_SUMMON" and r["src_guid"].startswith("Player-"):
                self.owners[r["dst_guid"]] = r["src_guid"]
            elif (r["info_owner"] or "").startswith("Player-"):
                self.owners[r["info_guid"]] = r["info_owner"]
            session = self.sessions[-1]
            session["start"] = t if session["start"] is None else min(session["start"], t)
            session["stop"] = t if session["stop"] is None else max(session["stop"], t)
            amount = r.get("amount") or 0
            if damage(ev) and amount:
                if r["dst_role"] not in SELF:
                    # damage beyond the last health point never counted: the same sum as by ability
                    real = max(0, amount - (r.get("overkill") or 0))
                    if r["src_role"] in SELF:
                        self.add(t, "done", real)
                        self.ability(r, real)
                    if r["dst_role"] not in ("group-player", "group-pet"):
                        self.member(r, 0, real)
                if r["dst_role"] == "me":
                    self.add(t, "taken", amount)
                    self.last = r
            elif ev.endswith("_HEAL"):
                healed = max(0, amount - (r.get("overkill") or 0))
                if r["src_role"] in SELF:
                    self.add(t, "healed", healed)
                self.member(r, 1, healed)
            elif ev == "PARTY_KILL" and r["src_role"] in SELF:
                self.add(t, "kills", 1)
            elif ev == "UNIT_DIED" and r["dst_role"] == "me":
                self.add(t, "deaths", 1)
                last = self.last
                hit = last if last and 0 <= t - last["t_ms"] <= LAST_HIT_WINDOW_MS else None
                env = bool(hit and hit["event"].startswith("ENVIRONMENTAL"))
                name = hit and hit["src_name"] not in ("nil", "") and hit["src_name"] or None
                self.deaths.append(dict(t=t // 1000, killer=None if env else name,
                                        killerType=("environment" if env else hit["src_role"]) if hit else None,
                                        spell=hit and hit["spell_name"] or None, melee=bool(hit and hit["spell"] == "swing"),
                                        amount=hit and hit["amount"] or None, overkill=hit and hit["overkill"] or None,
                                        own=self.me))
                self.last = None
        return self

    def state(self):
        """Everything needed to go on with feed() later (R4-177: the log of the running game is read once)."""
        return dict(self.dump(), me=self.me, last=self.last, owners=self.owners, names=self.names,
                    waiting=[[*k, *v] for k, v in self.waiting.items()])

    @classmethod
    def resume(cls, data):
        out = cls.load(data)
        out.me, out.last, out.owners, out.names = (data[k] for k in ("me", "last", "owners", "names"))
        out.waiting = {tuple(r[:4]): r[4:] for r in data["waiting"]}
        return out

    def dump(self):
        return dict(version=self.VERSION, sessions=self.sessions, deaths=self.deaths,
                    minutes=[[*k, *(v[f] for f in MINUTE_FIELDS)] for k, v in self.minutes.items()],
                    group=[[*k, *v] for k, v in self.group.items()],
                    abilities=[[*k, *v] for k, v in self.abilities.items()],
                    spells=[[k, *v] for k, v in self.spells.items()])

    @classmethod
    def load(cls, data):
        out = cls()
        if data["version"] != cls.VERSION:
            raise ValueError("Other version")
        out.sessions, out.deaths = data["sessions"], data["deaths"]
        out.minutes = {(r[0], r[1]): dict(zip(MINUTE_FIELDS, r[2:], strict=True)) for r in data["minutes"]}
        out.group = {tuple(r[:3]): r[3:] for r in data["group"]}
        out.abilities = {tuple(r[:4]): r[4:] for r in data["abilities"]}
        out.spells = {r[0]: tuple(r[1:]) for r in data["spells"]}
        return out

    def merge(self, other):
        self.sessions += other.sessions
        self.deaths += other.deaths
        for key, row in other.minutes.items():
            old = self.minutes.setdefault(key, dict.fromkeys(MINUTE_FIELDS, 0))
            for field in MINUTE_FIELDS:
                old[field] += row[field]
        for mine, theirs in ((self.group, other.group), (self.abilities, other.abilities)):
            for key, row in theirs.items():
                mine[key] = [a + b for a, b in zip(mine.get(key, [0] * len(row)), row, strict=True)]
        for ident, known in other.spells.items():
            if ident not in self.spells or known[0] > self.spells[ident][0]:
                self.spells[ident] = known


def summarise(lines):
    return Summary().read(lines)


def latest_versions(vault):
    """Packed files of the vault, newest version per original name (a grown log replaces its shorter copy)."""
    import combatlog_vault as V
    best = {}
    for sha, entry in V.load(vault)["files"].items():
        old = best.get(entry["name"])
        if old is None or entry["size"] > old["size"]:
            best[entry["name"]] = entry
    return [Path(vault) / e["packed"] for _, e in sorted(best.items())]


def read_lines(packed):
    with lzma.open(packed, "rb") as raw, io.TextIOWrapper(raw, encoding="utf-8", errors="replace", newline="") as fh:
        yield from fh


def collect(vault, cache=None, *, extra=()):
    """All packed logs together, plus `extra` summaries of logs not packed yet (they replace the shorter
    packed copy of the same name: pairs (name, summary)). cache: folder for the results per packed file."""
    total, live = Summary(), dict(extra)
    folder = Path(cache) / "Combat summary" if cache else None
    used = set()
    for packed in latest_versions(vault):
        if any(packed.name.startswith(Path(name).stem + "-") and len(packed.name) == len(Path(name).stem) + 20
               for name in live):
            continue
        summary, kept = None, folder / (packed.name + ".json") if folder else None
        if kept:
            used.add(kept.name)
            try:
                summary = Summary.load(json.loads(kept.read_text(encoding="utf-8")))
            except (OSError, ValueError, KeyError, TypeError, IndexError):
                pass
        if summary is None:
            summary = summarise(read_lines(packed))
            if kept:
                try:
                    folder.mkdir(parents=True, exist_ok=True)
                    tmp = kept.with_name("." + kept.name + ".tmp")
                    tmp.write_text(json.dumps(summary.dump(), ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
                    os.replace(tmp, kept)
                except OSError:
                    pass  # only slower the next time
        total.merge(summary)
    if folder and folder.is_dir() and not live:
        for old in folder.glob("*.json"):
            if old.name not in used:
                old.unlink(missing_ok=True)
    for _, summary in sorted(live.items()):
        total.merge(summary)
    total.sessions.sort(key=lambda s: s["start"])
    total.deaths.sort(key=lambda d: d["t"])
    return total


def lua_text(value):
    if value is None:
        return "nil"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, int):
        return str(value)
    out = []
    for ch in str(value):
        code = ord(ch)
        if ch in '"\\':
            out.append("\\" + ch)
        elif code < 0x20 or code == 0x7F:
            out.append("\\%03d" % code)
        else:
            out.append(ch)
    return '"' + "".join(out) + '"'


def data_lua(total, days=()):
    sessions, deaths = total.sessions[-KEEP_SESSIONS:], total.deaths[-KEEP_DEATHS:]
    minutes = [k for k in sorted(total.minutes, key=lambda k: (k[0], k[1] or "")) if any(total.minutes[k].values())]
    minutes = minutes[-KEEP_MINUTES:]
    group = [k for k in sorted(total.group, key=lambda k: (k[0], k[1] or "", k[2] or "")) if any(total.group[k])]
    group = group[-KEEP_MINUTES:]
    owners = sorted({x["own"] for x in (*sessions, *deaths)} | {k[1] for k in (*minutes, *group)} - {None}, key=str)
    owners = [o for o in owners if o]
    number = {guid: i for i, guid in enumerate(owners, 1)}
    names = sorted({k[2] for k in group if k[2]})
    place = {name: i for i, name in enumerate(names, 1)}
    parts = ["-- Combat log results of past sessions (tools/combatlog_ingame.py), data only. Private, never published.\n",
             "OmniViewCombatLog={version=1,owners={", ",".join(lua_text(o) for o in owners), "},sessions={\n"]
    for s in sessions:
        parts.append("{start=%d,stop=%d,done=%d,taken=%d,healed=%d,kills=%d,deaths=%d,own=%s},\n" % (
            s["start"] // 1000, s["stop"] // 1000, s["done"], s["taken"], s["healed"], s["kills"], s["deaths"],
            number.get(s["own"], "nil")))
    parts.append("},deaths={\n")
    for d in deaths:
        parts.append("{t=%d,killer=%s,killerType=%s,spell=%s,melee=%s,amount=%s,overkill=%s,own=%s},\n" % (
            d["t"], lua_text(d["killer"]), lua_text(d["killerType"]), lua_text(d["spell"]), lua_text(d["melee"]),
            lua_text(d["amount"]), lua_text(d["overkill"]), number.get(d["own"], "nil")))
    # R4-39: compact rows {t,done,taken,healed,kills,deaths,owner}, t = start of the minute (epoch seconds)
    parts.append("},minutes={\n")
    for key in minutes:
        m = total.minutes[key]
        parts.append("{%d,%d,%d,%d,%d,%d,%s},\n" % (key[0], *(m[f] for f in MINUTE_FIELDS), number.get(key[1], "nil")))
    # QA-028: {t,owner,player,damage,healing,damage of pets}; player 0 = the own character
    parts.append("},players={" + ",".join(lua_text(n) for n in names) + "},group={\n")
    for key in group:
        parts.append("{%d,%s,%d,%d,%d,%d},\n" % (key[0], number.get(key[1], "nil"), place.get(key[2], 0), *total.group[key]))
    parts.append("},days={\n")
    for day, count, size, token, *packed in days:
        bank = ",bank=%d" % packed[0] if packed else ""
        raw = ",rawBytes=%d" % packed[1] if len(packed) > 1 else ""
        parts.append('{day="%s",count=%d,bytes=%d,token="%s"%s%s},\n' % (day, count, size, token, bank, raw))
    parts.append("}}\n")
    return "".join(parts).encode("utf-8"), dict(sessions=len(sessions), deaths=len(deaths), minutes=len(minutes))


def toc_text():
    return ("## Interface: %d\n## Title: OmniView - Combat log\n## Title-deDE: OmniView - Kampflog\n"
            "## Notes: Results of past sessions from the official combat log (data only, created by the Companion)\n"
            "## Notes-deDE: Ergebnisse vergangener Sitzungen aus dem offiziellen Kampflog (nur Daten, vom Companion erzeugt)\n"
            "## Dependencies: OmniView\n## LoadOnDemand: 1\n%s\n"
            % (INTERFACE, DATA)).encode("utf-8")


def retire_legacy(addons, folder, files):
    """R4-05: remove the data add-on this tool wrote under the old name (only its own files)."""
    old = Path(addons) / folder
    if not old.is_dir() or old.is_symlink() or old.is_junction():
        return False
    for name in files:
        (old / name).unlink(missing_ok=True)
    if not any(old.iterdir()):
        old.rmdir()
    return True


def write(addons, total, days=()):
    """Replace AddOns/OmniView_CombatLog per file atomically; without any session the folder is removed."""
    addons = Path(addons).resolve()
    require(addons.is_dir() and addons.name.casefold() == "addons", "AddOns folder missing")
    folder = addons / FOLDER
    require(not (folder.exists() and (folder.is_symlink() or folder.is_junction())), "The combat log folder is a link")
    retire_legacy(addons, OLD_NAME + "_CombatLog", (DATA, OLD_NAME + "_CombatLog.toc"))
    import game_data
    shared = game_data.shared(addons)
    if not total.sessions and not days:
        for name in (DATA,) if shared else (DATA, TOC_FILE):
            (folder / name).unlink(missing_ok=True)
        if shared:
            game_data.refresh(addons, FOLDER)
        if folder.is_dir() and not any(folder.iterdir()):
            folder.rmdir()
        return None
    folder.mkdir(exist_ok=True)
    data, counts = data_lua(total, days)
    for name, content in ((DATA, data), (TOC_FILE, game_data.manifest(addons, FOLDER, (DATA,)) if shared else toc_text())):
        target, tmp = folder / name, folder / ("." + name + ".tmp")
        try:
            tmp.write_bytes(content)
            os.replace(tmp, target)
        finally:
            tmp.unlink(missing_ok=True)
    return dict(counts, folder=FOLDER, bytes=len(data), days=len(days), events=sum(d[1] for d in days))


def known_days(addons):
    """The day files already prepared, read back from our own index (it must survive a refresh while playing)."""
    import re
    try:
        text = (Path(addons) / FOLDER / DATA).read_text(encoding="utf-8")
    except OSError:
        return []
    return [(day, int(count), int(size), token, *(int(value) for value in (bank, raw) if value))
            for day, count, size, token, bank, raw in
            re.findall(r'\{day="(\d{8})",count=(\d+),bytes=(\d+),token="([0-9a-f]{64})"(?:,bank=(\d+))?(?:,rawBytes=(\d+))?\},', text)]


def complete_lines(path):
    """Lines of a log the game is still writing, without the unfinished last one."""
    with open(path, encoding="utf-8", errors="replace", newline="") as file:
        for line in file:
            if line.endswith("\n"):
                yield line


LIVE = "Combat log live.json"     # cache: how far the running log is read, and what was found up to there


def live_summary(log, cache=None, name=LIVE):
    """Result of a log the game is still writing. With a cache folder only the lines added since the last run are
    read; a different or shorter file starts again. The unfinished last line waits for the next run."""
    log, note = Path(log), Path(cache) / name if cache else None
    summary, at = Summary(), 0
    with open(log, "rb") as file:
        head = file.readline(4096)
        known = dict(name=log.name, head=hashlib.sha256(head).hexdigest())
        if note:
            try:
                old = json.loads(note.read_text(encoding="utf-8"))
                if all(old[k] == v for k, v in known.items()) and 0 < old["at"] <= os.fstat(file.fileno()).st_size:
                    file.seek(old["at"] - 1)
                    if file.read(1) == b"\n":
                        summary, at = Summary.resume(old["state"]), old["at"]
            except (OSError, ValueError, KeyError, TypeError, IndexError):
                summary, at = Summary(), 0
        file.seek(at)

        def added():
            nonlocal at
            for raw in file:
                if not raw.endswith(b"\n"):
                    return
                at += len(raw)
                yield raw.decode("utf-8", "replace")
        summary.feed(added())
    if note and at:
        try:
            note.parent.mkdir(parents=True, exist_ok=True)
            tmp = note.with_name("." + note.name + ".tmp")
            tmp.write_text(json.dumps(dict(known, at=at, state=summary.state()), ensure_ascii=False, separators=(",", ":")),
                           encoding="utf-8")
            os.replace(tmp, note)
        except OSError:
            pass  # only slower the next time
    return summary.finish()


def prepare_live(addons, vault, log, *, cache=None, still_playing=None, earlier=()):
    """R4-89: results of the running session (minutes, deaths, abilities, group), visible after /reload.
    R4-226: the same with the newest single events in the slots OmniView opens after a fight, without /reload.
    earlier: other logs of this evening that are not packed yet (logging was switched off and on again)."""
    import combat_damage
    import combatlog_live
    running = live_summary(log, cache)
    stored = [p.name for p in latest_versions(vault)]
    extra = [(p.name, live_summary(p, cache, "Combat log live %s.json" % p.stem)) for p in map(Path, earlier)
             if not any(name.startswith(p.stem + "-") for name in stored)]
    extra.append((Path(log).name, running))
    total = collect(vault, cache, extra=extra)
    if still_playing is not None and not still_playing():
        return None
    result = write(addons, total, known_days(addons))
    combat_damage.write(addons, total)
    live = combatlog_live.publish(addons, vault, log, total, [s for _, s in extra], cache)
    return dict(result, live=live) if result else result


def prepare(addons, vault, *, game_closed=None, cache=None):
    import combat_damage
    import combatlog_live
    from combatlog_days import retire_daily_logs, write_days

    total = collect(vault, cache)
    days = write_days(addons, vault, latest_versions(vault), cache)
    result = write(addons, total, days)
    if days and all(len(day) >= 5 for day in days) and (game_closed is None or game_closed()):
        retire_daily_logs(addons)
    if game_closed is None or game_closed():
        combat_damage.write(addons, total)
        combatlog_live.clear(addons)
        for old in Path(cache).glob("Combat log live *.json") if cache else ():
            old.unlink(missing_ok=True)
    return result
