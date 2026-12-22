"""Block 28 (R4-147, R4-169, owner 19.12.2026): merge several OmniView journals of one account into one.

A user who did not run the Companion for a while, set his data aside or started fresh ends up with more than one
journal (each has its own stream id). This tool joins them into ONE journal under a new stream id, ordered by time:
the rows of a later journal follow the rows of the earlier ones; their session and character columns and every
ref/refs field are moved by the number of rows in front of them. Nothing is summarised or dropped.

The core here is pure (no game folder, no user interface). Writing the result (archive + save file) and the
Companion task build on it.
"""
import random
import re
import time

from characters import Characters
from state_topics import FIELDS as QUERY_FIELDS, KINDS as QUERIES
from journal_archive import (CONTEXT, REMOVED, SEGMENT, Rows, compile_catalog, from_saved, packed, producer, require,
                             validate)


class Source:
    """One complete journal: stream id, catalog, all rows (archive and save file) and the rest of its account table."""

    def __init__(self, stream, catalog, rows, db=None, label=""):
        self.stream, self.catalog, self.rows, self.db, self.label = stream, catalog, rows, db or {}, label
        self.first = first_time(rows)

    def __len__(self):
        return len(self.rows)


def load(roots, archive=None, label=""):
    """A Source from the roots of a save file (OmniViewDB) and the archive folder holding its older rows."""
    db = roots.get("OmniViewDB")
    require(isinstance(db, dict) and "reloaded" in db, "Account journal missing")
    stream, catalog, rows = from_saved(db["reloaded"], archive)
    return Source(stream, catalog, rows, db, label)


def first_time(rows):
    """Time of the first row with a real time stamp (rows of a journal are in time order)."""
    for row in rows:
        if type(row[1]) is int and row[1] > 0:
            return row[1]
    return None


def union_catalog(sources):
    """Every type of every journal once. The same type must have the same fields and producer everywhere: types are
    versioned (…@2 for new fields), so a difference means damaged or foreign data and stops the merge."""
    out = {}
    for source in sources:
        for key, desc in source.catalog.items():
            have = out.get(key)
            if have is None:
                out[key] = {"source": producer(desc["source"]), "fields": list(desc["fields"])}
            else:
                require(have["fields"] == list(desc["fields"]) and have["source"] == producer(desc["source"]),
                        "Field layout differs between the journals: " + key)
    compile_catalog(out)
    return out


def ref_columns(catalog):
    """Per type the row columns holding row numbers: (column, is_list)."""
    out = {}
    for key, spec in compile_catalog(catalog).items():
        cols = [(4 + i, kind == "refs") for i, (kind, _) in enumerate(spec) if kind in ("ref", "refs")]
        if cols:
            out[key] = cols
    return out


# column of the reason in the answers of state queries
ANSWERS = {**dict.fromkeys(("state.raw@1", "combat.damagemeter@1"), 7),
           **dict.fromkeys(QUERIES, 4 + [f.split(":")[0] for f in QUERY_FIELDS].index("reason"))}


def shift(row, offset, refs, actors=None):
    """A copy of row with every row number moved by offset (0 stays 0: no session / no character). actors maps a moved
    character row number to the one of the same character in an earlier journal (one character, not two)."""
    if not offset:
        return row
    row = list(row)
    for col in (2, 3):
        if type(row[col]) is int and row[col] > 0:
            row[col] += offset
    if actors and row[3] in actors:
        row[3] = actors[row[3]]
    for col, many in refs.get(row[0], ()):
        value = row[col]
        if value is None:
            continue
        row[col] = [v + offset for v in value] if many else value + offset
    at = ANSWERS.get(row[0])
    if at and len(row) > at and type(row[at]) is str and row[at].startswith("same:"):
        # R4-171: the row number in "same:<query>@<row>" is part of a text; until 19.12.2026 it stayed behind
        query, _, number = row[at].rpartition("@")
        if number.isdigit() and int(number) + offset > 0:
            row[at] = f"{query}@{int(number) + offset}"
    return row


class Merged:
    """The joined rows, built on demand (an archive of years does not fit into memory); behaves like a list."""

    def __init__(self, sources, catalog):
        self.sources = sources
        self.refs = ref_columns(catalog)
        self.offsets, total = [], 0
        for source in sources:
            self.offsets.append(total)
            total += len(source.rows)
        self.total = total
        self.actors, self.back = actor_maps(sources, self.offsets, catalog)

    def __len__(self):
        return self.total

    def locate(self, index):
        for i in range(len(self.sources) - 1, -1, -1):
            if index >= self.offsets[i]:
                return i, index - self.offsets[i]
        raise IndexError("row")

    def __getitem__(self, key):
        if isinstance(key, slice):
            start, stop, step = key.indices(self.total)
            require(step == 1, "Only plain slices")
            return list(self.span(start, stop))
        if key < 0:
            key += self.total
        if not 0 <= key < self.total:
            raise IndexError("row")
        i, at = self.locate(key)
        return shift(self.sources[i].rows[at], self.offsets[i], self.refs, self.actors[i])

    def span(self, start, stop):
        while start < stop:
            i, at = self.locate(start)
            source, offset = self.sources[i], self.offsets[i]
            end = min(stop, offset + len(source.rows))
            rows = source.rows
            part = rows.span(at, end - offset) if isinstance(rows, Rows) else rows[at:end - offset]
            actors = self.actors[i]
            for row in part:
                yield shift(row, offset, self.refs, actors)
            start = end

    def __iter__(self):
        return self.span(0, self.total)


def actor_maps(sources, offsets, catalog):
    """Per journal: moved character row -> character row of the same character in an earlier journal, and back."""
    people, maps, backs = Characters(), [], []
    if "identity.actor@1" not in catalog:
        return [{} for _ in sources], [{} for _ in sources]
    names = [f.split(":")[0] for f in catalog["identity.actor@1"]["fields"]]
    for source, offset in zip(sources, offsets):
        mapping = {}
        for at, row in enumerate(source.rows, 1):
            if row[0] != "identity.actor@1":
                continue
            first = people.add(offset + at, dict(zip(names, row[4:])))
            # two numbers inside one journal stay two numbers here, so that every row can be moved back exactly;
            # all readers treat them as one character (characters.py)
            if first <= offset and first not in mapping.values():
                mapping[offset + at] = first
        maps.append(mapping)
        backs.append({v: k for k, v in mapping.items()})
    return maps, backs


def order(sources):
    """Oldest journal first. Journals without any time stamp cannot be placed and stop the merge."""
    require(len(sources) >= 2, "At least two journals are needed")
    require(len({s.stream for s in sources}) == len(sources), "The same journal was given twice")
    require(all(s.first is not None for s in sources), "A journal has no time stamp")
    return sorted(sources, key=lambda s: s.first)


def new_stream(now=None, rnd=None):
    """A fresh stream id in the add-on's own format (Journal/Runtime.lua)."""
    rnd = rnd or random.SystemRandom()
    return "dr-%d-%08x-%08x-%08x" % (int(now if now is not None else time.time()), rnd.getrandbits(32),
                                     rnd.getrandbits(32), rnd.getrandbits(32))


def merge(sources, stream=None):
    """(stream, catalog, rows) of the joined journal. rows is a Merged view."""
    sources = order(list(sources))
    catalog = union_catalog(sources)
    stream = stream or new_stream()
    require(re.fullmatch(r"[a-zA-Z0-9_-]+", stream) and all(stream != s.stream for s in sources), "New stream id")
    return stream, catalog, Merged(sources, catalog)


def check(sources, stream, catalog, rows):
    """Proof before anything is replaced: row count, rows per type and per character, every row equal to its original
    once moved back, and every reference valid. Returns a summary of counts (no names, no values)."""
    sources = rows.sources
    require(len(rows) == sum(len(s.rows) for s in sources), "Row count differs")
    per_type, per_actor = {}, {}
    for i, source in enumerate(sources):
        offset = rows.offsets[i]
        moved = rows.span(offset, offset + len(source.rows))
        back = rows.back[i]
        for original, row in zip(source.rows, moved):
            if row[3]:
                per_actor[row[3]] = per_actor.get(row[3], 0) + 1
            if back and row[3] in back:
                row = list(row)
                row[3] = back[row[3]]
            require(packed(shift(row, -offset, rows.refs)) == packed(original), "A row changed in the merge")
            per_type[row[0]] = per_type.get(row[0], 0) + 1
    validate(stream, catalog, rows)
    return dict(rows=len(rows), journals=len(sources), types=len(per_type),
                characters=len(per_actor), per_journal=[len(s.rows) for s in sources])


# --- 28.3: writing the result ---------------------------------------------------------------------------------------

def raw_row(row):
    """A row as the add-on stores it: a table with the columns 1.. (missing optional values left out)."""
    return {i + 1: v for i, v in enumerate(row) if v is not None}


def saved_journal(stream, catalog, rows, keep):
    """OmniViewDB.reloaded for the merged journal: everything up to a whole segment boundary lies in the archive
    (base), about `keep` of the newest rows stay in the save file, every context row below base stays pinned as the
    add-on itself does it (Journal/Store.lua, Store:Offload). Placeholders of removed rows never stay in the file."""
    total = len(rows)
    base = max(0, (total - max(int(keep), SEGMENT)) // SEGMENT * SEGMENT)
    pinned, last_removed = [], -1
    for i, row in enumerate(rows):
        if row[0] == REMOVED:
            last_removed = i
        elif row[0] in CONTEXT and i < base:
            pinned.append([i + 1, raw_row(row)])
    if last_removed >= base:
        base = (last_removed // SEGMENT + 1) * SEGMENT
        pinned = [[i + 1, raw_row(row)] for i, row in enumerate(rows.span(0, base) if hasattr(rows, "span") else rows[:base])
                  if row[0] in CONTEXT]
    require(base < total or total == 0, "Nothing would stay in the save file")
    segments = [[raw_row(r) for r in rows[o:min(o + SEGMENT, total)]] for o in range(base, total, SEGMENT)]
    return {"version": 2, "stream": stream, "catalog": {k: v for k, v in catalog.items() if k != REMOVED},
            "base": base, "pinned": pinned, "segments": segments}


def account_table(sources, journal_table, keep_old_pages=False):
    """The account table of the result: everything of the newest journal (its settings, pages, buttons), the merged
    journal in place of its own. keep_old_pages adds the older pages and buttons (see old_pages)."""
    newest = sources[-1].db
    db = {k: v for k, v in newest.items() if k != "reloaded"}
    db["reloaded"] = journal_table
    if keep_old_pages:
        old_pages(db, [s.db for s in sources[:-1]])
    return db


OLD_SUFFIX = " (alt)"
STATE_KEYS = ("workspace", "nexus")      # Workspace/Spec.lua: "nexus" is the name up to 0.2.62, same layout


def workspace_of(db):
    for key in STATE_KEYS:
        if isinstance(db.get(key), dict):
            return db[key]
    return None


def renumber_uids(value, mapping, state):
    """Give every block id (uid "bN", Workspace pages) of an older workspace a fresh number of the newest one."""
    if isinstance(value, dict):
        for key, item in value.items():
            if key == "uid" and isinstance(item, str):
                if item not in mapping:
                    state["nextUid"] = int(state.get("nextUid") or 0) + 1
                    mapping[item] = "b%d" % state["nextUid"]
                value[key] = mapping[item]
            else:
                renumber_uids(item, mapping, state)
    elif isinstance(value, list):
        for item in value:
            renumber_uids(item, mapping, state)


def rename_refs(value, names):
    if isinstance(value, dict):
        for key, item in value.items():
            if key == "ref" and isinstance(item, str) and item in names:
                value[key] = names[item]
            else:
                rename_refs(item, names)
    elif isinstance(value, list):
        for item in value:
            rename_refs(item, names)


def old_pages(db, older):
    """28.4 (owner's choice in the Companion): the pages, blocks and own components of older journals are added to the
    newest; nothing of the newest is replaced. Older workspaces get " (alt)" behind their name and fresh numbers; an
    own component whose id the newest already uses for something else gets a new id, and its blocks follow."""
    import copy
    state = db.get("workspace")
    if not isinstance(state, dict):
        state = workspace_of(db) or {}
        db.pop("nexus", None)
        db["workspace"] = state
    spaces = state.setdefault("workspaces", {})
    library = state.setdefault("library", {})
    added = 0
    for old_db in older:
        old = workspace_of(old_db)
        if not isinstance(old, dict):
            continue
        old = copy.deepcopy(old)
        names = {}
        for key, entry in (old.get("library") or {}).items():
            if key in library and packed(library[key]) == packed(entry):
                continue
            new_key, n = key, 1
            while new_key in library:
                n += 1
                new_key = "%s-alt%s" % (key, "" if n == 2 else n - 1)
            library[new_key] = entry
            if new_key != key:
                names[key] = new_key
        values = (old.get("workspaces") or {})
        values = values.values() if isinstance(values, dict) else values
        mapping = {}
        for ws in values:
            if not isinstance(ws, dict):
                continue
            rename_refs(ws, names)
            renumber_uids(ws, mapping, state)
            state["next"] = int(state.get("next") or 0) + 1
            ws["id"] = state["next"]
            if isinstance(ws.get("name"), str):
                ws["name"] = ws["name"] + OLD_SUFFIX
            if isinstance(spaces, list):
                spaces.append(ws)
            else:
                spaces[(max(spaces) if spaces else 0) + 1] = ws
            added += 1
        valuation, old_valuation = state.get("valuation"), old.get("valuation")
        if isinstance(valuation, dict) and isinstance(old_valuation, dict) \
                and valuation.get("version") == old_valuation.get("version"):
            items = valuation.setdefault("items", {})
            for key, entry in (old_valuation.get("items") or {}).items():
                items.setdefault(key, entry)
    return added


# --- 28.4: character files --------------------------------------------------------------------------------------------

def actor_in_merged(rows, source_stream, actor):
    """Character row number in the merged journal for character row `actor` of journal `source_stream`."""
    for i, source in enumerate(rows.sources):
        if source.stream == source_stream:
            require(type(actor) is int and 1 <= actor <= len(source.rows)
                    and source.rows[actor - 1][0] == "identity.actor@1", "Character marker points nowhere")
            moved = actor + rows.offsets[i]
            return rows.actors[i].get(moved, moved)
    return None


def merge_character(files, rows, stream):
    """OmniViewDBChar of one character folder from several files (oldest first): a key the newer file has wins, a key
    only an older file has (biography, kills, professions, bank, …) is taken over. The journal marker
    (reloaded = {version, stream, actor}) points into the merged journal; without a known marker none is written, the
    add-on finds the character by its GUID."""
    out, marker = {}, None
    for char in files:
        if not isinstance(char, dict):
            continue
        for key, value in char.items():
            if key not in ("reloaded", "index"):   # index: only a copy of the rows, the add-on builds it anew
                out[key] = value
        m = char.get("reloaded")
        if isinstance(m, dict) and m.get("version") == 1:
            actor = actor_in_merged(rows, m.get("stream"), m.get("actor"))
            if actor is not None:
                marker = actor
    if marker is not None:
        out["reloaded"] = {"version": 1, "stream": stream, "actor": marker}
    return out


def write_result(sources, stream, catalog, rows, archive, out, keep, keep_old_pages=False):
    """Archive of the new stream (all rows) and a NEW save file at out (never overwrites). Returns the account table."""
    import journal_offload
    import savedvariables as sv
    from pathlib import Path
    require(not Path(out).exists(), "The target save file exists already")
    journal_offload.archive_rows(stream, catalog, rows, archive)
    db = account_table(rows.sources, saved_journal(stream, catalog, rows, keep), keep_old_pages)
    sv.write(out, {"OmniViewDB": db})
    return db


def verify_written(out, archive, stream, catalog, rows):
    """Read the written save file back with its new archive: every row equal to the merged row, and the moved rows equal
    to their originals (check). Returns the summary of check."""
    import savedvariables as sv
    from journal_archive import root_journal
    stream2, _, rows2 = root_journal(sv.read(out), archive)
    require(stream2 == stream and len(rows2) == len(rows), "The written journal has another length")
    require(all(packed(a) == packed(b) for a, b in zip(rows2, rows)), "The written journal differs")
    return check(rows.sources, stream, catalog, rows)


# --- 28.5 a: command line ---------------------------------------------------------------------------------------------

SV_NAME = "OmniView.lua"


def character_files(account):
    """{(realm, character): path} of the per-character save files below one WTF/Account/<id> folder."""
    from pathlib import Path
    out = {}
    for path in Path(account).glob("*/*/SavedVariables/" + SV_NAME):
        out[(path.parents[2].name, path.parents[1].name)] = path
    return out


def run(accounts, archives, out, keep_old_pages=False, keep=None):
    """Merge the journals of several copies of one account (folder WTF/Account/<id>, each with the archive folder of
    its journal) into the NEW folder out: out/Journal archive, out/Account/SavedVariables/OmniView.lua and
    out/Account/<realm>/<character>/SavedVariables/OmniView.lua. Nothing in the given folders is changed.
    Returns a report of counts only (no names)."""
    from pathlib import Path
    import savedvariables as sv
    from journal_offload import keep_for
    require(len(accounts) == len(archives) and len(accounts) >= 2, "One archive folder per account folder")
    out = Path(out)
    require(not out.exists() and out.parent.is_dir(), "Give a new target folder")
    roots, sources = {}, []
    for account, archive in zip(accounts, archives):
        r = sv.read(Path(account) / "SavedVariables" / SV_NAME)
        source = load(r, archive or None, str(account))
        roots[source.stream] = (r, Path(account))
        sources.append(source)
    stream, catalog, rows = merge(sources)
    newest = rows.sources[-1]
    keep = keep if keep is not None else keep_for(newest.db, newest.rows)
    out.mkdir()
    archive_out, account_out = out / "Journal archive", out / "Account"
    archive_out.mkdir()
    (account_out / "SavedVariables").mkdir(parents=True)
    target = account_out / "SavedVariables" / SV_NAME
    db = write_result(rows.sources, stream, catalog, rows, archive_out, target, keep, keep_old_pages)
    summary = verify_written(target, archive_out, stream, catalog, rows)
    # per-character files: oldest first, the newest wins per key
    folders = {}
    for source in rows.sources:
        for key, path in character_files(roots[source.stream][1]).items():
            folders.setdefault(key, []).append(path)
    characters = 0
    for (realm, name), paths in folders.items():
        files = [sv.read(p) for p in paths]
        char = merge_character([f.get("OmniViewDBChar") for f in files], rows, stream)
        result = {k: v for k, v in files[-1].items() if k != "OmniViewDBChar"}
        result["OmniViewDBChar"] = char
        folder = account_out / realm / name / "SavedVariables"
        folder.mkdir(parents=True)
        sv.write(folder / SV_NAME, result)
        characters += 1
    journal = db["reloaded"]
    return dict(summary, stream=stream, base=journal["base"], live=len(rows) - journal["base"],
                pinned=len(journal["pinned"]), character_files=characters, old_pages=bool(keep_old_pages))


def main(argv=None):
    import argparse
    import json
    p = argparse.ArgumentParser(description="Merge several OmniView journals into one (block 28). "
                                            "Writes only into a new folder.")
    p.add_argument("--account", action="append", required=True, help="copy of WTF/Account/<id>, once per journal")
    p.add_argument("--archive", action="append", required=True,
                   help="archive folder of that journal ('Journal archive'), same order; '' without archive")
    p.add_argument("--out", required=True, help="new folder for the result")
    p.add_argument("--old-pages", action="store_true", help="also take over older pages, blocks and components")
    a = p.parse_args(argv)
    print(json.dumps(run(a.account, a.archive, a.out, a.old_pages), ensure_ascii=False))


if __name__ == "__main__":
    main()


# --- 28.5 b: finding journals -----------------------------------------------------------------------------------------

ARCHIVE_DIR = "Journal archive"
SCAN_DEPTH = 7


def _walk(root, depth=SCAN_DEPTH):
    """Folders below root, at most `depth` levels deep; never into game add-on folders or caches."""
    import os
    from pathlib import Path
    root = Path(root)
    base = len(root.parts)
    for folder, dirs, _ in os.walk(root):
        level = len(Path(folder).parts) - base
        dirs[:] = [d for d in dirs if level < depth and d.casefold() not in ("interface", "cache", "logs", "screenshots",
                                                                           "errors", "data", "$recycle.bin")]
        yield Path(folder)


def journal_stream(path):
    """Stream id and row count of an account save file, or None (no journal, unreadable)."""
    import savedvariables as sv
    from journal_archive import parse_saved
    try:
        db = sv.read(path).get("OmniViewDB")
        stream, _, base, _, rows = parse_saved(db["reloaded"])
        return stream, base + len(rows)
    except Exception:  # noqa: BLE001 - a foreign or damaged file is simply not offered
        return None


def find_journals(folders, archive_roots=()):
    """Every account journal found in `folders` (copies of WTF/Account/<id>, a whole game folder, a backup …):
    [{account, stream, rows, archive}] with archive = the folder holding "<stream>/000001…" for it (from archive_roots,
    then from any "Journal archive" found in the folders), or None when the save file holds the whole journal.
    Folders are searched only a few levels deep."""
    from pathlib import Path
    accounts, archives = [], [Path(a) for a in archive_roots if a and Path(a).is_dir()]
    for root in folders:
        for folder in _walk(root):
            if folder.name == ARCHIVE_DIR:
                archives.append(folder)
            elif (folder / "SavedVariables" / SV_NAME).is_file() and folder.parent.name.casefold() == "account":
                accounts.append(folder)
    out, seen = [], set()
    for account in accounts:
        found = journal_stream(account / "SavedVariables" / SV_NAME)
        if not found or found[0] in seen:
            continue
        stream, rows = found
        seen.add(stream)
        archive = next((a for a in archives if (a / stream / "000001" / "manifest.json").is_file()), None)
        out.append(dict(account=account, stream=stream, rows=rows, archive=archive))
    return out


# --- 28.6: putting the result in place, and the way back ----------------------------------------------------------------

BACKUP_NOTE = "zusammenfuehrung.json"


def _files_below(folder):
    from pathlib import Path
    return sorted(p.relative_to(folder) for p in Path(folder).rglob(SV_NAME) if p.is_file())


def install(result, account, archive_root, backup, closed):
    """Put the result of run() (folder `result`) in place: the archive of the new journal next to the others, then the
    save files of the account folder (WTF/Account/<id>) replaced one by one. Before anything changes every OmniView save
    file of the account is copied to the NEW folder `backup` with a note; undo(backup, account) brings them back.
    closed() must be true (WoW closed) before and while writing. Returns the note."""
    import json
    import os
    import shutil
    import time
    from pathlib import Path
    import savedvariables as sv
    from journal_archive import root_journal
    result, account, archive_root, backup = Path(result), Path(account), Path(archive_root), Path(backup)
    require(closed(), "WoW is running")
    target = result / "Account" / "SavedVariables" / SV_NAME
    stream, _, rows = root_journal(sv.read(target), result / ARCHIVE_DIR)
    require((account / "SavedVariables" / SV_NAME).is_file(), "Account save file missing")
    require(not (archive_root / stream).exists(), "Archive of the new journal exists already")
    require(not backup.exists() and backup.parent.is_dir(), "Give a new backup folder")
    before = journal_stream(account / "SavedVariables" / SV_NAME)
    backup.mkdir()
    saved = []
    for rel in _files_below(account):
        (backup / "Account" / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(account / rel, backup / "Account" / rel)
        saved.append(str(rel).replace("\\", "/"))
    new = [str(rel).replace("\\", "/") for rel in _files_below(result / "Account")]
    note = dict(format=1, at=int(time.time()), previous=before and before[0], stream=stream, rows=len(rows),
                saved=saved, written=new, archive=str(archive_root / stream))
    (backup / BACKUP_NOTE).write_text(json.dumps(note, ensure_ascii=False, indent=1), encoding="utf-8")
    archive_root.mkdir(parents=True, exist_ok=True)
    shutil.copytree(result / ARCHIVE_DIR / stream, archive_root / stream)
    for rel in new:
        require(closed(), "WoW was started")
        dest = account / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        temp = dest.with_name(dest.name + ".merge")
        shutil.copyfile(result / "Account" / rel, temp)
        os.replace(temp, dest)
    got = root_journal(sv.read(account / "SavedVariables" / SV_NAME), archive_root)
    require(got[0] == stream and len(got[2]) == len(rows), "The journal in place differs from the result")
    return note


def undo(backup, account, closed):
    """The account folder as it was before install(): saved files back, files that did not exist before removed.
    The archive of the merged journal stays (it is only read for the journal in the save file)."""
    import json
    import os
    import shutil
    from pathlib import Path
    backup, account = Path(backup), Path(account)
    require(closed(), "WoW is running")
    note = json.loads((backup / BACKUP_NOTE).read_text(encoding="utf-8"))
    for rel in note["saved"]:
        temp = account / (rel + ".undo")
        shutil.copyfile(backup / "Account" / rel, temp)
        os.replace(temp, account / rel)
    for rel in set(note["written"]) - set(note["saved"]):
        (account / rel).unlink(missing_ok=True)
    import time
    note["undone"] = int(time.time())
    (backup / BACKUP_NOTE).write_text(json.dumps(note, ensure_ascii=False, indent=1), encoding="utf-8")
    return note
