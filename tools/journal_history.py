"""M11 (decision D2, 11.12.2026): local history add-on OmniView_History.

After a relief the game file no longer holds the oldest journal rows; they live in the private archive.
This tool writes them back into the game as a separate, load-on-demand data add-on, so the workspace
provider can read them with the same readers as live rows (Workspace/History.lua). Only rows the receipt
releases (1..through) are written. Data only: no code besides one table, never published, never part
of the OmniView package. Runs only with WoW closed, in the same pass as the receipt
(journal_offload.offload), and replaces the files atomically.

Version 2 keeps only the four event headers and a segment-local ordinal for chat.message@1.
The full rows live in OmniView_Chat/Chat.lua. Other rows and all sequence numbers stay intact.
Version 3 replaces movement data with a day reference. Full original strings live in private day files.
Version 4 (QA-031, R4-20) also moves the bulky raw types out (DEFERRED): the history keeps their header, a
segment-local ordinal and the one value the index needs. The full rows live in OmniView_Raw_NNN, one add-on per
RAW_PART segments, so the game opens only the parts of the period an element shows. Written only when the
installed OmniView can read it (READS_V4).
Version 5 (PLAN block 3, 16.12.2026) keeps the size that the game loads and the work of one run limited, however
long somebody plays: History.lua is only the directory, the rows live in OmniView_History_NNN, the raw rows in
OmniView_Raw_NNN and the waypoints in OmniView_Track_0000NNNN, one add-on each per PART segments. A finished part
never changes and is not written again. The game folder holds the newest GAME_PARTS parts; older ones stay in the
archive and the Companion. Chat and crafting lines of other players are raw rows too.
File format (History.lua):
    OmniViewHistory={version=1,stream="...",through=N,catalog={[type]={source=...,fields={...}}},
        segments={"DRP1:...", ...}}
Every segment holds SEGMENT rows in the canonical row encoding of Journal/Store.lua (journal_offload.encode),
written as an escaped Lua string (no long brackets: the Lua lexer would turn CR LF into LF).
"""
import base64
import json
import logging
import zlib
from contextlib import suppress
from itertools import islice
import os
import re
from pathlib import Path

from backup_paths import OLD_NAME
from journal_archive import SEGMENT, compile_catalog, require
from journal_offload import encode
from event_topics import KINDS as EVENTS
from state_topics import FIELDS as QUERY_FIELDS, KINDS as QUERIES

FOLDER = "OmniView_History"
DATA = "History.lua"
CHAT_FOLDER = "OmniView_Chat"
CHAT_DATA = "Chat.lua"
CHAT_TOC = "OmniView_Chat.toc"
CHAT = "chat.message@1"
TOC_FILE = "OmniView_History.toc"
INTERFACE = 16001
PACK_TAG = b"DRP1:"


LUA_ESCAPE = re.compile(rb'["\\\x00-\x1f\x7f]')
LUA_ESCAPES = {bytes((b,)): b"\\%03d" % b for b in (*range(0x20), 0x7F)}
LUA_ESCAPES.update({b'"': b'\\"', b"\\": b"\\\\"})


def lua_bytes(raw):
    """Escaped Lua 5.1 string literal of raw bytes (UTF-8 passes through, control bytes as \\ddd)."""
    return b'"' + LUA_ESCAPE.sub(lambda match: LUA_ESCAPES[match[0]], raw) + b'"'


def segment_text(rows):
    out = [PACK_TAG]
    for row in rows:
        for v in row:
            encode(v, out)
        out.append(b"|")
    return b"".join(out)


def name_text(value):
    require(isinstance(value, str) and all(c.isalnum() or c in "_.@:?-" for c in value), "Unerwartetes Zeichen")
    return lua_bytes(value.encode("utf-8"))


def chat_chunks(stream, rows, through):
    """Only chat-bearing segments. Ordinals in the history point into the corresponding segment."""
    yield (b"-- Private local chat archive. Data only, never publish.\nOmniViewChat={version=1,stream="
           + name_text(stream) + b",through=" + str(through).encode() + b",segments={\n")
    for offset in range(0, through, SEGMENT):
        chat = [r for r in rows[offset:offset + SEGMENT] if r[0] == CHAT]
        if chat:
            yield b"[%d]=" % (offset // SEGMENT + 1) + lua_bytes(segment_text(chat)) + b",\n"
    yield b"}}\n"


TRACK = "OmniView_Track_"
BLOCKS = {"movement.block@1", "movement.block@2"}


RAW = "OmniView_Raw_"
RAW_DATA = "Raw.lua"
RAW_PART = 10
RAW_HEAD = b"-- Private OmniView raw rows. Data only."
READS_V4 = "H.READS=4"
# type -> field the index needs ("" = none). None of these types may have a reader in Workspace/Provider.lua
# that uses other fields (checked in OmniView/tests/workspace.lua).
DEFERRED = {"state.raw@1": "name", "state.block@1": "names", "event.raw@1": "event", "event.block@1": "event",
            "movement.edge@1": "", "achievement.criteria@1": "", "client.settings@1": "", "item.sample@1": "",
            "statistic.list@1": "", "character.collection@1": ""}


def hints(catalog, deferred=None):
    """Position of the kept field in a full row, for every deferred type this journal knows."""
    out = {}
    for key, field in (DEFERRED if deferred is None else deferred).items():
        if key in catalog:
            names = [f.split(":")[0] for f in catalog[key]["fields"]]
            require(not field or field in names, "Deferred field")
            out[key] = 4 + names.index(field) if field else None
    return out


def reads_v4(addons):
    # add-ons up to 0.2.61 keep the reader in "Nexus"
    paths = [Path(addons) / "OmniView" / folder / "History.lua" for folder in ("Workspace", "Nexus")]
    return reads_v5(addons) or any(path.is_file() and READS_V4 in path.read_text(encoding="utf-8") for path in paths)


def raw_folder(part):
    return "%s%03d" % (RAW, part)


def own_raw(folder):
    """Ours by the fixed first line and title; a link or a foreign file stops the run."""
    require(not folder.is_symlink() and not folder.is_junction(), "The raw folder is a link")
    for name, start, title in ((RAW_DATA, RAW_HEAD, b""),
                               (folder.name + ".toc", b"## Interface: ", b"\n## Title: OmniView - Raw data\n")):
        path = folder / name
        require(not path.is_symlink(), "The raw file is a link")
        if path.exists():
            with path.open("rb") as src:
                head = src.read(512)
            require(head.startswith(start) and title in head, "Unknown file in the raw folder")


def raw_chunks(stream, part, segments):
    yield RAW_HEAD + b"\nOmniViewRaw%03d={version=1,stream=" % part + name_text(stream) + b",segments={\n"
    for index, rows in segments:
        yield b"[%d]=" % index + lua_bytes(segment_text(rows)) + b",\n"
    yield b"}}\n"


def write_raw(addons, stream, rows, through):
    """One add-on per RAW_PART segments. Parts that are no longer written are removed."""
    total, wanted = 0, set()
    for part in range(1, -(-through // (SEGMENT * RAW_PART)) + 1):
        first = (part - 1) * RAW_PART
        segments = []
        for index in range(first, min(first + RAW_PART, through // SEGMENT)):
            found = [r for r in rows[index * SEGMENT:(index + 1) * SEGMENT] if r[0] in DEFERRED]
            if found:
                segments.append((index + 1, found))
        if segments:
            folder = addons / raw_folder(part)
            own_raw(folder)
            wanted.add(folder.name)
            total += publish(folder, RAW_DATA, folder.name + ".toc", raw_chunks(stream, part, segments))
    retire_raw(addons, wanted)
    return total


def retire_raw(addons, wanted=()):
    for folder in sorted(addons.glob(RAW + "[0-9][0-9][0-9]")):
        if folder.name not in wanted:
            own_raw(folder)
            retire_legacy(addons, folder.name, (RAW_DATA, folder.name + ".toc"))


def header_specs(history, specs):
    """Specs for unpacking the main history: deferred rows hold only an ordinal and the kept value."""
    if history["version"] != 4:
        return specs  # version 5: a deferred type may also hold full rows, see history_rows
    return {key: (None, None) if key in history["deferred"] else spec for key, spec in specs.items()}


PART = 25                  # segments per part, 50,000 rows
GAME_PARTS = 120           # newest parts in the game folder, 6 million rows
PART_FOLDER = "OmniView_History_"
PART_DATA = "Part.lua"
PART_HEAD = b"-- Private OmniView history part. Data only."
TRACK_HEAD = b"-- Private OmniView tracks. Data only."
RULES = 3                  # raise when the content of a finished part changes: every part is then written again
READS_V5 = "H.READS=5"
READS_V6 = "H.READS=6"
CRAFT = {"craft.seen@1", "craft.seen@2", "craft.seen@3"}   # only the player's own lines have a reader
# The value of the bags over time needs every container state while the index is built (PLAN block 4).
DEFERRED5 = {**{key: field for key, field in DEFERRED.items() if key != "item.sample@1"},
             CHAT: "", **{key: "self" for key in CRAFT},
             # one answer keeps its name, a block the names of its queries (kept_value; Workspace/History.lua)
             **{key: "name" for key in sorted(QUERIES)},
             # game events by topic (R4-171 step 32.3), as event.raw@1 and event.block@1
             **{key: "event" for key in sorted(EVENTS)}}
QUERY_NAMES = 4 + [f.split(":")[0] for f in QUERY_FIELDS].index("names")


def kept_value(row, at):
    if at is None:
        return None
    return row[QUERY_NAMES] if row[0] in QUERIES and row[at] is None else row[at]


def reads_v5(addons):
    path = Path(addons) / "OmniView" / "Workspace" / "History.lua"
    return path.is_file() and READS_V5 in path.read_text(encoding="utf-8")


def reads_v6(addons):
    path = Path(addons) / "OmniView" / "Workspace" / "History.lua"
    return path.is_file() and READS_V6 in path.read_text(encoding="utf-8")


def moved(row):
    """Version 5: is this row only a header in the history part?"""
    return row[0] in DEFERRED5 and not (row[0] in CRAFT and row[4] is True)


def track_key(part):
    return "%08d" % part


def meta_line(start, stream, first, last, extra=b"", generation=0):
    """generation: how often the owner removed data from the archive; every part is then written again."""
    changed = " changed=%d" % generation if generation else ""
    return start + (" rules=%d%s stream=%s segments=%d-%d" % (RULES, changed, stream, first, last)).encode() + extra + b"\n"


def own_part(folder, data, start, title):
    """Ours by the fixed first line and title; a link or a foreign file stops the run."""
    require(not folder.is_symlink() and not folder.is_junction(), "The data folder is a link")
    for name, head, wanted in ((data, start, b""), (folder.name + ".toc", b"## Interface: ", title)):
        path = folder / name
        require(not path.is_symlink(), "The data file is a link")
        if path.exists():
            with path.open("rb") as src:
                text = src.read(512)
            require(text.startswith(head) and wanted in text, "Unknown file in the data folder")


def finished(path, wanted):
    """First line of a completely written file with exactly this content, or None."""
    try:
        with path.open("rb") as file:
            line = file.readline(1024)
            file.seek(-4, os.SEEK_END)
            return line if line.startswith(wanted) and file.read().endswith(b"}}\n") else None
    except OSError:
        return None


PARTS = ((PART_FOLDER, PART_DATA, PART_HEAD, b"\n## Title: OmniView - History\n"),
         (RAW, RAW_DATA, RAW_HEAD, b"\n## Title: OmniView - Raw data\n"),
         (TRACK, "Track.lua", b"-- Private OmniView tracks.", b"\n## Title: OmniView - Tracks\n"))


def retire_parts(addons, kind, wanted=()):
    prefix, data, start, title = kind
    for folder in sorted(addons.glob(prefix + "*")):
        if folder.name not in wanted and folder.name[len(prefix):].isdigit():
            own_part(folder, data, start, title)
            retire_legacy(addons, folder.name, (data, folder.name + ".toc"))


def part_rows(batch, kept, part):
    """Rows of one segment as the history part holds them."""
    ordinal = 0
    for row in batch:
        if moved(row):
            ordinal += 1
            yield row[:4] + [ordinal, kept_value(row, kept[row[0]])]
        elif row[0] in BLOCKS:
            yield row[:9] + [track_key(part)] + row[10:]
        else:
            yield row


# What later rows point to although it was recorded long before: item numbers, names and prices, quest titles and the
# own characters. The game loads only the newest parts (Workspace/History.lua), so the directory carries the last
# known value of each. type -> (short name, field that identifies it or None for the row itself, fields kept)
REFS = {"item.variant@1": ("item", None, ("itemID",)),
        "item.detail@1": ("detail", "variant", ("variant", "name", "quality", "class", "subclass", "sell", "bind")),
        "price.external@1": ("price", "item", ("item", "itemID", "source", "price")),
        "quest.state@1": ("quest", "quest", ("quest", "title")),
        "identity.actor@1": ("actor", None, ("name", "guid"))}
REF_CHUNK = 250


def write_refs(addons, stream, catalog, rows, through, generation=0):
    """Continues the list of the previous run; only rows that are new are read."""
    from journal_archive import unpack_segment
    from savedvariables import read
    start, known, rules = 0, {}, RULES + 1000 * generation
    shapes = {short: fields for short, _, fields in REFS.values()}
    with suppress(OSError, ValueError, KeyError, TypeError):
        old = read(addons / FOLDER / DATA)["OmniViewHistory"]
        refs = old["refs"]
        if old["stream"] == stream and refs["rules"] == rules and refs["through"] <= through:
            chunks = [unpack_segment(text, shapes, full=False) for text in refs["rows"].values()]
            known = {(row[0], row[1]): row for chunk in chunks for row in chunk}
            start = refs["through"]
    places = {}
    for key, (short, by, fields) in REFS.items():
        if key in catalog:
            names = [f.split(":")[0] for f in catalog[key]["fields"]]
            if set(fields) <= set(names):
                places[key] = (short, 4 + names.index(by) if by else None, [4 + names.index(f) for f in fields])
    for offset in range(start, through, SEGMENT):
        for seq, row in enumerate(rows[offset:min(offset + SEGMENT, through)], offset + 1):
            place = places.get(row[0])
            if place:
                short, by, at = place
                key = seq if by is None else row[by]
                values = [row[i] for i in at]
                # a price check without an answer and a quest without a title say nothing
                if key is not None and (values[-1] is not None or short not in ("price", "quest")):
                    known[short, key] = [short, key, seq, row[1], *values]
    # an item detail needs its item first
    order = ("actor", "item", "price", "detail", "quest")
    items = sorted(known.values(), key=lambda row: (order.index(row[0]), row[2]))
    return [b",refs={rules=%d,through=%d,rows={\n" % (rules, through),
            *(lua_bytes(segment_text(items[i:i + REF_CHUNK])) + b",\n" for i in range(0, len(items), REF_CHUNK)), b"}}"]


def write_parts(addons, stream, catalog, rows, through, generation=0):
    """Version 5. Payload first, the directory last: an interrupted run leaves the previous directory."""
    segments = through // SEGMENT
    total = -(-segments // PART)
    lowest = max(1, total - GAME_PARTS + 1)
    kept = hints(catalog, DEFERRED5)
    wanted = [set(), set(), set()]
    parts, size = {}, 0
    for part in range(lowest, total + 1):
        first, last = (part - 1) * PART + 1, min(part * PART, segments)
        folders = [addons / name for name in (PART_FOLDER + "%03d" % part, raw_folder(part), TRACK + track_key(part))]
        for folder, kind in zip(folders, PARTS):
            own_part(folder, *kind[1:])
        history, raw, track = (folder / kind[1] for folder, kind in zip(folders, PARTS))
        line = finished(history, meta_line(PART_HEAD, stream, first, last, generation=generation)[:-1] + b" ")
        found = line and re.search(rb" time=(\d+)-(\d+) raw=([01]) track=([01])\n$", line)
        if not (found and (found[3] == b"0" or finished(raw, meta_line(RAW_HEAD, stream, first, last, generation=generation)))
                and (found[4] == b"0" or finished(track, meta_line(TRACK_HEAD, stream, first, last, generation=generation)))):
            own, bulky, tracks, times = [], [], [], [0, 0]
            for index in range(first, last + 1):
                batch = rows[(index - 1) * SEGMENT:index * SEGMENT]
                own.append(lua_bytes(segment_text(part_rows(batch, kept, part))))
                full = [row for row in batch if moved(row)]
                if full:
                    bulky.append(b"[%d]=" % index + lua_bytes(segment_text(full)))
                for seq, row in enumerate(batch, (index - 1) * SEGMENT + 1):
                    if row[0] in BLOCKS:
                        require(catalog[row[0]]["fields"][5] == "data:text" and isinstance(row[9], str), "Wegpunktformat")
                        tracks.append((track_key(part), seq, row[9]))
                    if row[1]:
                        times = [min(times[0] or row[1], row[1]), max(times[1], row[1])]
            if bulky:
                publish(folders[1], raw.name, folders[1].name + ".toc",
                        [meta_line(RAW_HEAD, stream, first, last, generation=generation),
                         b"OmniViewRaw%03d={version=1,stream=" % part + name_text(stream) + b",segments={\n",
                         *(text + b",\n" for text in bulky), b"}}\n"])
            if tracks:
                chunks = track_chunks(stream, through, tracks)
                next(chunks)
                publish(folders[2], track.name, folders[2].name + ".toc",
                        [meta_line(TRACK_HEAD, stream, first, last, generation=generation),
                         b"OmniViewTrack" + track_key(part).encode() + b"={stream=" + name_text(stream), *chunks])
            flags = b" time=%d-%d raw=%d track=%d" % (*(int(t) for t in times), bool(bulky), bool(tracks))
            publish(folders[0], history.name, folders[0].name + ".toc",
                    [meta_line(PART_HEAD, stream, first, last, flags, generation),
                     b"OmniViewHistory%03d={version=1,stream=" % part + name_text(stream) + b",segments={\n",
                     *(b"[%d]=" % index + text + b",\n" for index, text in enumerate(own, first)), b"}}\n"])
            found = re.search(rb"time=(\d+)-(\d+) raw=([01]) track=([01])$", flags)
        parts[part] = (int(found[1]), int(found[2]))
        for names, folder, there in zip(wanted, folders, (b"1", found[3], found[4])):
            if there == b"1":
                names.add(folder.name)
                size += sum(path.stat().st_size for path in folder.iterdir() if path.suffix == ".lua")
    out = [b"-- Local history of OmniView (tools/journal_history.py), data only. Private, never published.\n"
           b"OmniViewHistory={version=5,stream=", name_text(stream), b",through=%d,part=%d,rawPart=%d,first=%d,catalog={"
           % (through, PART, PART, (lowest - 1) * PART * SEGMENT + 1)]
    for key in sorted(catalog):
        out += [b"[", name_text(key), b"]={source=", lua_bytes(catalog[key]["source"].encode("utf-8")), b",fields={",
                b",".join(name_text(f) for f in catalog[key]["fields"]), b"}},"]
    out.append(b"},deferred={")
    out += [b"[" + name_text(key) + b"]=" + name_text(DEFERRED5[key]) + b"," for key in kept]
    out.append(b"}")
    out += write_refs(addons, stream, catalog, rows, through, generation)
    out.append(b",parts={\n")
    out += [b"[%d]={%d,%d},\n" % (part, *times) for part, times in parts.items()]
    size += publish(addons / FOLDER, DATA, TOC_FILE, [*out, b"}}\n"])
    for kind, names in zip(PARTS, wanted):
        retire_parts(addons, kind, names)
    retire_legacy(addons, CHAT_FOLDER, (CHAT_DATA, CHAT_TOC))
    return dict(folder=FOLDER, through=through, segments=segments, bytes=size, chat_rows=0, chat_bytes=0,
                first=(lowest - 1) * PART * SEGMENT + 1)


def load_history(addons):
    """The written history with the texts of all its segments, for offline round-trip tests."""
    from savedvariables import read
    history = read(addons / FOLDER / DATA)["OmniViewHistory"]
    if history["version"] == 6:
        history["segments"] = {index: unpack_compact(block) for index, block in read_volumes(addons, history, "History").items()}
    if history["version"] == 5:
        history["segments"] = {}
        for part in history["parts"]:
            data = read(addons / (PART_FOLDER + "%03d" % part) / PART_DATA)["OmniViewHistory%03d" % part]
            require(data["stream"] == history["stream"], "History part")
            history["segments"].update(data["segments"])
    return history


def history_rows(history, specs, index):
    from journal_archive import unpack_segment
    return unpack_segment(history["segments"][index], header_specs(history, specs),
                          short=history["deferred"] if history["version"] >= 5 else ())


def restore_raw(addons, history, rows, specs, first=1):
    """Puts the full rows back into a version 4 history, for offline round-trip tests."""
    from journal_archive import unpack_segment
    from savedvariables import read
    if history["version"] not in (4, 5, 6):
        return rows
    compact = read_volumes(addons, history, "Raw") if history["version"] == 6 else None
    parts, full = {}, {}
    for at, row in enumerate(rows):
        if row[0] in history["deferred"] and len(row) == 6 and type(row[4]) is int:
            index = (first + at - 1) // SEGMENT + 1
            part = (index - 1) // history["rawPart"] + 1
            if index not in full:
                if compact is not None:
                    text = unpack_compact(compact[index])
                else:
                    if part not in parts:
                        data = read(addons / raw_folder(part) / RAW_DATA)["OmniViewRaw%03d" % part]
                        require(data["stream"] == history["stream"], "Raw file")
                        parts[part] = data["segments"]
                    text = parts[part][index]
                full[index] = unpack_segment(text, specs, full=False)
            value = full[index][row[4] - 1]
            require(value[:4] == row[:4], "Raw row")
            rows[at] = value
    return rows


def track_day(row):
    from datetime import datetime, timezone
    return datetime.fromtimestamp(row[1], timezone.utc).strftime("%Y%m%d") if row[1] else "00000000"


def track_chunks(stream, through, samples):
    yield b"-- Private OmniView tracks. Data only.\nOmniViewTrack" + samples[0][0].encode() + b"={stream=" + name_text(stream)
    yield b",through=%d,rows={\n" % through
    for _, seq, value in samples:
        yield b"[%d]=" % seq + lua_bytes(value.encode("utf-8")) + b",\n"
    yield b"}}\n"


def write_tracks(addons, stream, catalog, rows, through):
    days = {}
    for seq, row in enumerate(islice(rows, through), 1):
        if row[0] in BLOCKS:
            require(catalog[row[0]]["fields"][5] == "data:text" and isinstance(row[9], str), "Wegpunktformat")
            day = track_day(row)
            days.setdefault(day, []).append((day, seq, row[9]))
    total = 0
    for day, samples in days.items():
        folder = addons / (TRACK + day)
        require(not folder.is_symlink() and not folder.is_junction(), "The track folder is a link")
        toc = folder.name + ".toc"
        # Ours by the fixed title, never by the wording of the notes: that text changed in Companion.62
        for name, start, title in (("Track.lua", b"-- Private OmniView tracks.", b""),
                                   (toc, b"## Interface: ", b"\n## Title: OmniView - Tracks\n")):
            path = folder / name
            require(not path.is_symlink(), "The track file is a link")
            if path.exists():
                with path.open("rb") as src:
                    head = src.read(512)
                require(head.startswith(start) and title in head, "Unknown file in the track folder")
        total += publish(folder, "Track.lua", toc, track_chunks(stream, through, samples))
    return total


def restore_tracks(addons, history, rows, first=1):
    """Rehydrate the exact original for offline round-trip tests."""
    from savedvariables import read
    if history["version"] == 6:
        from journal_archive import unpack_segment
        tracks = read_volumes(addons, history, "Tracks")
        index, points = None, {}
        for seq, row in enumerate(rows, first):
            if row[0] in BLOCKS:
                at = (seq - 1) // SEGMENT + 1
                if at != index:
                    index = at
                    points = {r[1]: r[7] for r in unpack_segment(unpack_compact(tracks[index][1]), {"track": (None, None, None, None, None, None)}, full=False)}
                row[9] = points[seq]
    if history["version"] in (3, 4, 5):
        cache = {}
        for seq, row in enumerate(rows, first):
            if row[0] in BLOCKS:
                day = row[9]
                if day not in cache:
                    data = read(addons / (TRACK + day) / "Track.lua")["OmniViewTrack" + day]
                    require(data["stream"] == history["stream"] and (data["through"] >= history["through"] or history["version"] == 5), "Wegdatei")
                    cache[day] = data["rows"]
                row[9] = cache[day][seq]
    return rows


def indexed_rows(batch, split=False, kept=None):
    ordinal = deferred = 0
    for row in batch:
        if kept and row[0] in kept:
            deferred += 1
            at = kept[row[0]]
            yield row[:4] + [deferred, row[at] if at is not None else None]
        elif row[0] == CHAT:
            ordinal += 1
            yield row[:4] + [ordinal]
        elif split and row[0] in BLOCKS:
            yield row[:9] + [track_day(row)] + row[10:]
        else:
            yield row


def history_chunks(stream, catalog, rows, through, split=False, defer=False):
    require(isinstance(through, int) and 0 <= through <= len(rows) and through % SEGMENT == 0, "Invalid history range")
    compile_catalog(catalog)
    used = sorted({row[0] for row in islice(rows,through)})
    parts = [b"-- Local history of OmniView (tools/journal_history.py), data only. Private, never published.\n",
             b"OmniViewHistory={version=%d,stream=" % (4 if defer else 3 if split else 2 if CHAT in used else 1), name_text(stream), b",through=", str(through).encode(),
             b",catalog={"]
    for key in used:
        desc = catalog[key]
        fields = b",".join(name_text(f) for f in desc["fields"])
        parts += [b"[", name_text(key), b"]={source=", lua_bytes(desc["source"].encode("utf-8")),
                  b",fields={", fields, b"}},"]
    kept = hints(catalog) if defer else None
    if defer:
        parts.append(b"},rawPart=%d,deferred={" % RAW_PART)
        parts += [b"[" + name_text(key) + b"]=" + name_text(DEFERRED[key]) + b"," for key in kept if key in used]
    parts.append(b"},segments={\n")
    yield b"".join(parts)
    for offset in range(0, through, SEGMENT):
        yield lua_bytes(segment_text(indexed_rows(rows[offset:offset + SEGMENT], split, kept))) + b",\n"
    yield b"}}\n"


def history_lua(stream, catalog, rows, through):
    return b"".join(history_chunks(stream, catalog, rows, through))


def toc_text(data=DATA):
    return ("## Interface: %d\n## Title: OmniView - %s\n## Group: OmniView\n## Notes: Local history from the OmniView archive "
            "(data only, created by the Companion)\n## Notes-deDE: Lokale Historie aus dem OmniView-Archiv "
            "(nur Daten, vom Companion erzeugt)\n## Dependencies: OmniView\n## LoadOnDemand: 1\n%s\n"
            % (INTERFACE, "Chat" if data == CHAT_DATA else "Tracks" if data == "Track.lua" else "Raw data" if data == RAW_DATA
               else "History", data)).encode("utf-8")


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


# Version 6 (R4-146): compressed segments in a fixed number of add-ons, however long somebody plays. A volume holds
# VOLUME segments and lies in slot (volume - 1) % SLOTS + 1, so the next one after the last slot replaces the oldest.
# A finished volume is not written again. The directory is written last; a volume may already hold more segments
# than the directory names. Waypoints stay complete for the newest FULL_TRACKS segments, older ones keep the line
# of the path (thin_rows), so the way since the first day stays visible and small.
COMPACT_HEAD = b"-- Private OmniView compressed archive. Data only."
VOLUME = 500               # 1 million rows (R4-188: half of the former size, so a question about old days opens less)
SLOTS = {"History": 8, "Raw": 4}
TRACKS = "OmniView_Tracks_Packed1"
FULL_TRACKS = 2000
THIN_MAX = 150 * 100       # no longer than this between two kept points (wx, wy are 1/100 yard)
THIN_OFF = 3 * 100         # a kept line is at most this far from the real path
THIN_MS = 10000
COMPACT_RULES = 2          # 2: state queries and game events by topic are moved to the raw volumes too (R4-171)
COMPACT_MAX = 16 * 1024 * 1024
COMPACT_TITLES = {"History": ("History", "Verlauf"), "Raw": ("Raw data", "Rohdaten"), "Tracks": ("Paths", "Wege")}


def compact_name(role, slot):
    return f"OmniView_{role}_Packed{slot}"


def compact_toc(role, slot=None):
    en, de = COMPACT_TITLES[role]
    number = f" {slot}" if slot else ""
    from game_data import place
    return (f"## Interface: {INTERFACE}\n## Title: OmniView - {en}{number}\n## Title-deDE: OmniView - {de}{number}\n"
            + place(compact_name(role, slot or 1)) + "## Notes: Data only, created by the Companion, read on demand\n"
            "## Notes-deDE: Nur Daten, vom Companion erzeugt, bei Bedarf gelesen\n"
            "## Dependencies: OmniView\n## LoadOnDemand: 1\nPacked.lua\n").encode()


def pack_compact(rows):
    return pack_bytes(segment_text(rows))


def pack_bytes(raw):
    require(len(raw) <= COMPACT_MAX, "Compressed archive block too large")
    enc = zlib.compressobj(9, zlib.DEFLATED, -15, 9)
    data = enc.compress(raw) + enc.flush()
    require(zlib.decompress(data, -15) == raw, "Archive round-trip")
    return b"{%d,%d," % (len(raw), zlib.adler32(raw)) + lua_bytes(base64.b64encode(data)) + b"}"


def unpack_compact(block):
    return unpack_bytes(block).decode("utf-8", "surrogateescape")


def unpack_bytes(block):
    length, checksum, data = (block[i] for i in (1, 2, 3))
    require(type(length) is int and 0 <= length <= COMPACT_MAX, "Compressed archive length")
    z = zlib.decompressobj(-15)
    raw = z.decompress(base64.b64decode(data, validate=True), length + 1)
    require(z.eof and len(raw) == length and zlib.adler32(raw) == checksum, "Compressed archive checksum")
    return raw


def read_volumes(addons, history, role):
    """All segments of a role the directory names, for offline round-trip tests."""
    from savedvariables import read
    if role == "Tracks":
        pack = read(addons / TRACKS / "Packed.lua")["OmniViewPackedTracks1"]
        require(pack["stream"] == history["stream"] and pack["through"] >= history["through"], "Archive volume")
        return pack["segments"]
    out, size, segments = {}, history["volume"], history["through"] // SEGMENT
    slots = history["slots"][role]
    last = -(-segments // size)
    for volume in range(max(1, last - slots + 1), last + 1):
        slot = (volume - 1) % slots + 1
        pack = read(addons / compact_name(role, slot) / "Packed.lua")[f"OmniViewPacked{role}{slot}"]
        require(pack["stream"] == history["stream"] and pack["volume"] == volume
                and pack["generation"] == history["generation"]
                and pack["through"] >= min(history["through"], volume * size * SEGMENT), "Archive volume")
        # an interrupted run may have left more than the directory names
        out.update({index: block for index, block in pack["segments"].items() if index <= segments})
    return out


def packed_entries(path):
    with path.open("rb") as file:
        for line in file:
            match = re.match(rb"^\[(\d+)\]=", line)
            if match:
                yield int(match[1]), line


def volume_line(stream, volume, generation, last, extra=0):
    """First line of a volume: what is inside, so an unchanged one is recognised without reading it."""
    # The size stands there too: a Companion that counts in volumes of another size writes its own instead of adding to it.
    size = b" size=%d" % VOLUME if volume else b""
    return COMPACT_HEAD + b" stream=%s volume=%d generation=%d rules=%d%s last=%d thin=%d\n" % (
        name_text(stream), volume, generation, COMPACT_RULES, size, last, extra)


def held(path, stream, volume, generation):
    """(last segment, thinned through) of the file if it continues this volume, else (0, 0)."""
    if not path.is_file() or path.is_symlink():
        return 0, 0
    with path.open("rb") as file:
        line = file.readline()
        file.seek(max(0, path.stat().st_size - 3))
        whole = file.read() == b"--\n"
    start = volume_line(stream, volume, generation, 0)[:-len(b"0 thin=0\n")]
    match = re.fullmatch(rb"(\d+) thin=(\d+)\n", line[len(start):]) if line.startswith(start) and whole else None
    return (int(match[1]), int(match[2])) if match else (0, 0)


def volume_chunks(role, slot, stream, rows, volume, last, generation, kept, path, have):
    yield volume_line(stream, volume, generation, last)
    yield b"OmniViewPacked%s%d={stream=%s,volume=%d,generation=%d,through=%d,segments={\n" % (
        role.encode(), slot, name_text(stream), volume, generation, last * SEGMENT)
    if have:
        for index, line in packed_entries(path):
            if index <= have:
                yield line
    for index in range(max(have, (volume - 1) * VOLUME) + 1, last + 1):
        batch = rows[(index - 1) * SEGMENT:index * SEGMENT]
        chosen = list(part_rows(batch, kept, 0)) if role == "History" else [row for row in batch if moved(row)]
        if chosen:
            yield b"[%d]=" % index + pack_compact(chosen) + b",\n"
    yield b"}}\n--\n"


def thin_data(data, samples):
    """The same path with fewer points: start, end, turns and every change of state stay. Columns as in
    movement_history.COLUMNS; facing, health, power and height are dropped. Returns (data, samples)."""
    rows, base, at = [], [0] * 4, 0
    for n, raw in enumerate(data.split(";")):
        v = raw.split(",")
        if len(v) not in (13, 14) or not (v[0].isdigit() and all(v[1:5]) and v[7]):
            return data, samples     # no complete positions: leave the block as it is
        at += int(v[0])
        base = [a + int(b) for a, b in zip(base, v[1:5])]
        rows.append((at, *base, v[7]))
    if len(rows) < 3:
        return data, samples
    keep, stack = {0, len(rows) - 1}, []
    last = 0
    for i in range(1, len(rows)):
        if rows[i][5] != rows[i - 1][5] or rows[i][0] - rows[i - 1][0] > THIN_MS \
                or abs(rows[i][3] - rows[i - 1][3]) + abs(rows[i][4] - rows[i - 1][4]) > THIN_MAX:
            keep |= {i - 1, i}
            last = i
        elif rows[i][0] - rows[last][0] > THIN_MS or (rows[i][3] - rows[last][3]) ** 2 + (rows[i][4] - rows[last][4]) ** 2 > THIN_MAX ** 2:
            keep.add(i - 1)
            last = i - 1
    marks = sorted(keep)
    stack = list(zip(marks, marks[1:]))
    while stack:
        a, b = stack.pop()
        (x, y), (dx, dy) = rows[a][3:5], (rows[b][3] - rows[a][3], rows[b][4] - rows[a][4])
        length, far, where = (dx * dx + dy * dy) ** 0.5, THIN_OFF, 0
        for i in range(a + 1, b):
            px, py = rows[i][3] - x, rows[i][4] - y
            off = abs(px * dy - py * dx) / length if length else (px * px + py * py) ** 0.5
            if off > far:
                far, where = off, i
        if where:
            keep.add(where)
            stack += [(a, where), (where, b)]
    out, before = [], (0, 0, 0, 0, 0)
    for i in sorted(keep):
        row = rows[i]
        out.append("%d,%d,%d,%d,%d,,,%s,,,,,," % (*(a - b for a, b in zip(row[:5], before)), row[5]))
        before = row
    return ";".join(out), len(out)


def thin_rows(rows):
    out = []
    for row in rows:
        data, samples = thin_data(row[7], row[6])
        out.append(row[:6] + [samples, data] + row[8:])
    return out


def track_entry(index, rows, thin):
    """One segment of waypoints: packed rows, first and last time, packed headers (the points stay closed until a map
    draws them), thinned or not."""
    if thin:
        rows = thin_rows(rows)
    return b"[%d]={%s,%d,%d,%s%s},\n" % (
        index, pack_compact(rows), min(r[2] for r in rows), max(r[2] for r in rows),
        pack_compact([r[:7] + [None] + r[8:] for r in rows]), b",true" if thin else b"")


TRACK_LINE = re.compile(rb'\[(\d+)\]=\{\{(\d+),(\d+),"([^"]*)"\},\d+,\d+,\{\d+,\d+,"[^"]*"\}(,true)?\},\n')


def track_volume(stream, rows, last, generation, path, have, thin):
    """Waypoints of all segments since the first one. The last line keeps what later blocks refer to: the time of
    their anchor and the zone of their session."""
    from journal_archive import unpack_segment
    places, anchors = {}, {}
    yield volume_line(stream, 0, generation, last, thin)
    yield b"OmniViewPackedTracks1={stream=%s,volume=0,generation=%d,through=%d,segments={\n" % (
        name_text(stream), generation, last * SEGMENT)
    if have:
        for index, line in packed_entries(path):
            if index > have:
                break
            match = TRACK_LINE.fullmatch(line) if index <= thin else None
            if match and not match[5]:
                old = unpack_segment(unpack_compact({1: int(match[2]), 2: int(match[3]), 3: match[4]}),
                                     {"track": (None,) * 6}, full=False)
                line = track_entry(index, [list(r) for r in old], True)
            yield line
        with path.open("rb") as file:
            file.seek(max(0, path.stat().st_size - 65536))
            match = re.search(rb"\n-- state (\{.*\})\n--\n$", file.read())
        require(match, "Track state")
        state = json.loads(match[1])
        places, anchors = ({int(k): v for k, v in state[name].items()} for name in ("places", "anchors"))
    for index in range(have + 1, last + 1):
        chosen = []
        offset = (index - 1) * SEGMENT
        for seq, row in enumerate(rows[offset:offset + SEGMENT], offset + 1):
            if row[0] == "time.anchor@1" and isinstance(row[4], (int, float)):
                anchors[seq] = row[4]
            elif row[0] == "world.zone@1":
                places[row[3]] = row[4], row[5]
            elif row[0] in BLOCKS:
                require(isinstance(row[9], str), "Wegpunktformat")
                anchor = anchors.get(row[4]) if row[0] == "movement.block@2" else None
                map_id, zone = places.get(row[3], (None, None))
                chosen.append(["track", seq, row[1], row[2], row[3], row[6], row[8], row[9],
                               anchor + row[5] / 1000 if anchor is not None else None, zone if row[6] == map_id else None])
        if chosen:
            yield track_entry(index, chosen, index <= thin)
    places, anchors = (dict(islice(sorted(v.items(), reverse=True), 100)) for v in (places, anchors))
    yield b"}}\n-- state " + json.dumps(dict(places=places, anchors=anchors), separators=(",", ":")).encode() + b"\n--\n"


INDEX_FORMAT = 2
INDEX_READER = f"H.INDEX={INDEX_FORMAT}"
INDEX_HEAD = b"-- Private OmniView archive index. Data only."
INDEX_TITLE = b"\n## Title: OmniView - Archive index"
INDEX_ANCHORS = "OmniView_Index_Refs"
INDEX_GROUPED = "H.INDEXPARTS=1"      # R4-264: an add-on with this text reads parts of any size (indexPart)
INDEX_PARTS = 6


def index_manifest(folder):
    from game_data import place
    number = folder.rpartition("_")[2]
    number = "" if folder == INDEX_ANCHORS else " %d" % int(number)
    return (f"## Interface: 16001\n## Title: OmniView - Archive index{number}\n"
            f"## Title-deDE: OmniView - Archivindex{number}\n{place(folder)}"
            "## Dependencies: OmniView\n## LoadOnDemand: 1\nPacked.lua\n").encode()


def index_part(segments):
    """Segments per part: doubled until the whole journal fits into INDEX_PARTS add-ons."""
    size = PART
    while -(-segments // size) > INDEX_PARTS:
        size *= 2
    return size


def repeat_targets(rows, through):
    from repeats import SAME
    tail = rows.span(through, len(rows)) if hasattr(rows, "span") else rows[through:]
    return {row[4] for row in tail if row[0] == SAME and 0 < row[4] <= through}


def publish_index_anchors(addons, stream, generation, through, anchors):
    """Keep archived originals that the active tail still references accessible without a history volume."""
    from repeats import REPEAT
    folder = addons / INDEX_ANCHORS
    own_part(folder, "Packed.lua", INDEX_HEAD, INDEX_TITLE)
    out = [INDEX_HEAD + b"\n",
           b"OmniViewArchiveIndexRefs={version=%d,stream=%s,generation=%d,through=%d,rows={\n" % (
               INDEX_FORMAT, name_text(stream), generation, through)]
    size = 0
    for seq, row in sorted(anchors.items()):
        require(0 < seq <= through and row[0] in REPEAT, "Archive index repeat target")
        entry = b"[%d]=" % seq + lua_bytes(segment_text([row])) + b",\n"
        size += len(entry)
        if size > 1_000_000:     # The original archive handles matches omitted from this optional cache.
            break
        out.append(entry)
    out.append(b"}}\n--\n")
    path = folder / "Packed.lua"
    text = b"".join(out)
    if not path.is_file() or path.read_bytes() != text or not (folder / (folder.name + ".toc")).is_file():
        publish(folder, path.name, folder.name + ".toc", [text], manifest=index_manifest(folder.name))
    return len(text)


INDEX_HEADERS = {"combat.feedback@1", "combat.threat@1",
                 "movement.edge@1", "player.combo@1", "player.message@1"}


def index_folder(part):
    return f"OmniView_Index_{part:03d}"


def index_entries(batch, catalog):
    """Derive the startup rows without changing any history or raw row."""
    for row in batch:
        kind = row[0]
        # This payload is decoded only when a raw or meter query reads the original row.
        if kind in INDEX_HEADERS:
            yield row[:4]
        elif kind == "combat.damagemeter@2" and catalog[kind]["fields"][:1] == ["name:text"]:
            yield row[:5]
        else:
            yield row


def index_chunks(part, stream, generation, end, segment_rows, catalog, per):
    yield index_header(part, stream, generation, end, per)
    yield b"OmniViewArchiveIndex%03d={version=%d,stream=%s,generation=%d,part=%d,through=%d,headers={" % (
        part, INDEX_FORMAT, name_text(stream), generation, part, end * SEGMENT)
    yield b",".join(name_text(kind) for kind in sorted(INDEX_HEADERS))
    yield b"},size=%d,segments={\n" % per
    for segment in range((part - 1) * per + 1, end + 1):
        yield b"[%d]=" % segment + pack_compact(index_entries(segment_rows(segment), catalog)) + b",\n"
    yield b"}}\n--\n"


def index_header(part, stream, generation, end, per=PART):
    return INDEX_HEAD + b" format=%d stream=%s generation=%d part=%d end=%d%s\n" % (
        INDEX_FORMAT, name_text(stream), generation, part, end, b"" if per == PART else b" size=%d" % per)


def grouped_index(addons):
    reader = addons / "OmniView" / "Workspace" / "History.lua"
    return reader.is_file() and INDEX_GROUPED in reader.read_text(encoding="utf-8")


def write_indexes(addons, stream, catalog, rows, through, generation, first, repeats):
    """Rebuild only a changed part. The ordinary archive remains the fallback."""
    reader = addons / "OmniView" / "Workspace" / "History.lua"
    if not reader.is_file() or INDEX_READER not in reader.read_text(encoding="utf-8"):
        return 0
    kept = hints(catalog, DEFERRED5)

    def segment_rows(segment):
        return part_rows(rows[(segment - 1) * SEGMENT:segment * SEGMENT], kept, 0)

    per = index_part(through // SEGMENT) if grouped_index(addons) else PART
    size = publish_indexes(addons, stream, generation, through, first, segment_rows, catalog, per)
    anchors = {seq: rows[seq - 1] for seq in repeats if seq >= first}
    return size + publish_index_anchors(addons, stream, generation, through, anchors)


def publish_indexes(addons, stream, generation, through, first, segment_rows, catalog, per=PART):
    last = -(-through // (per * SEGMENT))
    start = (first - 1) // (per * SEGMENT) + 1
    size = 0
    for part in range(start, last + 1):
        folder = addons / index_folder(part)
        path, toc = folder / "Packed.lua", folder / (folder.name + ".toc")
        own_part(folder, path.name, INDEX_HEAD, INDEX_TITLE)
        end = min(part * per, through // SEGMENT)
        header = index_header(part, stream, generation, end, per)
        reusable = False
        if path.is_file() and toc.is_file():
            with path.open("rb") as file:
                reusable = file.readline() == header
                file.seek(max(0, path.stat().st_size - 3))
                reusable = reusable and file.read() == b"--\n"
        if not reusable:
            publish(folder, path.name, toc.name, index_chunks(part, stream, generation, end, segment_rows, catalog, per),
                    manifest=index_manifest(folder.name))
        size += path.stat().st_size
    for folder in sorted(addons.glob("OmniView_Index_[0-9][0-9][0-9]")):      # parts of another size or a longer journal
        if not start <= int(folder.name[-3:]) <= last:
            own_part(folder, "Packed.lua", INDEX_HEAD, INDEX_TITLE)
            retire_legacy(addons, folder.name, ("Packed.lua", folder.name + ".toc"))
    return size


def write_compact(addons, stream, catalog, rows, through, generation, repeats=()):
    from savedvariables import read
    import game_data
    segments = through // SEGMENT
    volumes = -(-segments // VOLUME)
    first = max(1, volumes - SLOTS["History"] + 1)
    kept = hints(catalog, DEFERRED5)
    size = 0
    for role, slots in SLOTS.items():
        for volume in range(max(1, volumes - slots + 1), volumes + 1):
            slot = (volume - 1) % slots + 1
            folder = addons / compact_name(role, slot)
            own_part(folder, "Packed.lua", COMPACT_HEAD, b"\n## Title: OmniView - " + COMPACT_TITLES[role][0].encode())
            path, last = folder / "Packed.lua", min(volume * VOLUME, segments)
            have = held(path, stream, volume, generation)[0]
            if have != last:
                publish(folder, "Packed.lua", folder.name + ".toc",
                        volume_chunks(role, slot, stream, rows, volume, last, generation, kept, path, have if have < last else 0),
                        manifest=compact_toc(role, slot))
            size += path.stat().st_size
        for slot in range(min(volumes, slots) + 1, slots + 1):
            retire_compact(addons, role, slot)
    folder = addons / TRACKS
    own_part(folder, "Packed.lua", COMPACT_HEAD, b"\n## Title: OmniView - Paths")
    path, thin = folder / "Packed.lua", max(0, segments - FULL_TRACKS)
    have, done = held(path, stream, 0, generation)
    # thinning in steps of one part: an unchanged stretch is not written at every logout
    thin -= thin % PART
    if have != segments or done < thin:
        publish(folder, "Packed.lua", folder.name + ".toc",
                track_volume(stream, rows, segments, generation, path, have if have <= segments else 0, max(thin, done)), manifest=compact_toc("Tracks"))
    size += path.stat().st_size
    entries = [b"-- Local history of OmniView (tools/journal_history.py), data only. Private, never published.\n",
               b"OmniViewHistory={version=6,volume=%d,slots={History=%d,Raw=%d},generation=%d,stream=" % (
                   VOLUME, SLOTS["History"], SLOTS["Raw"], generation), name_text(stream),
               b",through=%d,part=%d,rawPart=%d,first=%d%s,catalog={" % (
                   through, PART, PART, (first - 1) * VOLUME * SEGMENT + 1,
                   b",indexPart=%d" % index_part(segments) if grouped_index(addons) else b"")]
    for key in sorted(catalog):
        schema = catalog[key]
        entries += [b"[", name_text(key), b"]={source=", lua_bytes(schema["source"].encode()), b",fields={",
                    b",".join(name_text(f) for f in schema["fields"]), b"}},"]
    entries.append(b"},deferred={")
    for key in kept:
        entries.append(b"[" + name_text(key) + b"]=" + name_text(DEFERRED5[key]) + b",")
    entries.append(b"}")
    entries += write_refs(addons, stream, catalog, rows, through, generation)
    known = {}
    with suppress(OSError, ValueError, KeyError, TypeError):
        old = read(addons / FOLDER / DATA)["OmniViewHistory"]
        if old["stream"] == stream and old["part"] == PART and old["through"] <= through and old.get("generation", 0) == generation:
            known = {k: (v[1], v[2]) for k, v in old["parts"].items() if k * PART * SEGMENT <= old["through"]}
    entries.append(b",parts={\n")
    for part in range(1, -(-segments // PART) + 1):
        if part not in known:
            times = [r[1] for r in rows[(part - 1) * PART * SEGMENT:min(through, part * PART * SEGMENT)] if r[1]]
            known[part] = int(min(times, default=0)), int(max(times, default=0))
        entries.append(b"[%d]={%d,%d},\n" % (part, *known[part]))
    entries.append(b"}}\n")
    current, text = addons / FOLDER / DATA, b"".join(entries)
    require(not current.is_symlink(), "The archive directory file is a link")
    if not current.is_file() or current.read_bytes() != text:
        publish(addons / FOLDER, DATA, TOC_FILE, [text], manifest=game_data.manifest(addons, FOLDER, (DATA,)))
    else:
        game_data.refresh(addons, FOLDER)
    size += len(text)
    try:
        size += write_indexes(addons, stream, catalog, rows, through, generation,
                              (first - 1) * VOLUME * SEGMENT + 1, repeats)
    except (OSError, ValueError):
        logging.getLogger(__name__).warning("Could not prepare optional archive index; original history is available")
    for kind in PARTS:
        retire_parts(addons, kind)
    retire_legacy(addons, CHAT_FOLDER, (CHAT_DATA, CHAT_TOC))
    game_data.tidy_list(addons)
    return dict(folder=FOLDER, through=through, segments=segments, bytes=size, chat_rows=0, chat_bytes=0,
                first=(first - 1) * VOLUME * SEGMENT + 1)


def retire_compact(addons, role, slot):
    name = compact_name(role, slot)
    own_part(addons / name, "Packed.lua", COMPACT_HEAD, b"\n## Title: OmniView - " + COMPACT_TITLES[role][0].encode())
    retire_legacy(addons, name, ("Packed.lua", name + ".toc"))


def write_history(addons, stream, catalog, rows, through, *, generation=0):
    """Replace AddOns/OmniView_History atomically per file. Without released rows the folder is removed
    again, so the game never reads a stale history of another stream."""
    addons = Path(addons).resolve()
    require(addons.is_dir() and addons.name.casefold() == "addons", "AddOns folder missing")
    require(isinstance(through, int) and 0 <= through <= len(rows) and through % SEGMENT == 0, "Invalid history range")
    compile_catalog(catalog)
    name_text(stream)
    import game_data
    from repeats import SAME, Full, types
    targets = repeat_targets(rows, through) if through and SAME in catalog and reads_v6(addons) else ()
    if SAME in catalog:      # the history holds every list in full: its readers need no second place to look
        catalog, rows = types(catalog), Full(rows)
    folder, chat = addons / FOLDER, addons / CHAT_FOLDER
    for target in (folder, chat):
        require(not (target.is_symlink() or target.is_junction()), "The data folder is a link")
    if chat.exists():
        for path, prefix in ((chat / CHAT_DATA, b"-- Private local chat archive."),
                             (chat / CHAT_TOC, b"## Interface: ")):
            require(not path.is_symlink(), "The chat file is a link")
            if path.exists():
                with path.open("rb") as source:
                    head = source.read(512)
                require(head.startswith(prefix) and (path.name != CHAT_TOC or b"## Title: OmniView - Chat" in head),
                        "Unknown file in the chat folder")
    retire_legacy(addons, OLD_NAME + "_History", (DATA, OLD_NAME + "_History.toc"))
    if not through:
        retire_legacy(addons, FOLDER, (DATA, TOC_FILE))
        retire_legacy(addons, CHAT_FOLDER, (CHAT_DATA, CHAT_TOC))
        for kind in PARTS[:2]:
            retire_parts(addons, kind)
        for role, slots in (*SLOTS.items(), ("Tracks", 1)):
            for slot in range(1, slots + 1):
                retire_compact(addons, role, slot)
        if reads_v6(addons):
            game_data.refresh(addons, FOLDER)
        return None
    if reads_v6(addons):
        return write_compact(addons, stream, catalog, rows, through, generation, targets)
    if reads_v5(addons):
        return write_parts(addons, stream, catalog, rows, through, generation)
    retire_parts(addons, PARTS[0])
    for old in sorted(addons.glob(TRACK + "0000[0-9][0-9][0-9][0-9]")):
        if old.name != TRACK + "00000000":   # parts of version 5; days start with the year
            own_part(old, *PARTS[2][1:])
            retire_legacy(addons, old.name, ("Track.lua", old.name + ".toc"))
    chat_count = sum(r[0] == CHAT for r in islice(rows, through))
    chat_bytes = 0
    if chat_count:
        # Publish payload before its references. The receipt is written only after both succeed.
        chat_bytes = publish(chat, CHAT_DATA, CHAT_TOC, chat_chunks(stream, rows, through))
    tracks = write_tracks(addons, stream, catalog, rows, through)
    args = (stream, catalog, rows, through)
    defer = reads_v4(addons)
    raw_bytes = write_raw(addons, stream, rows, through) if defer else 0
    chunks = (history_chunks(*args, split=True, defer=True) if defer
              else history_chunks(*args, split=True) if tracks else history_chunks(*args))
    data_bytes = publish(folder, DATA, TOC_FILE, chunks) + tracks + raw_bytes
    if not defer:
        retire_raw(addons)
    if not chat_count:
        retire_legacy(addons, CHAT_FOLDER, (CHAT_DATA, CHAT_TOC))
    return dict(folder=FOLDER, through=through, segments=through // SEGMENT, bytes=data_bytes + chat_bytes,
                chat_rows=chat_count, chat_bytes=chat_bytes)


def publish(folder, data, toc, history, *, manifest=None):
    folder.mkdir(exist_ok=True)
    data_bytes = 0
    for name, chunks in ((data, history), (toc, (toc_text(data) if manifest is None else manifest,))):
        target, tmp = folder / name, folder / ("." + name + ".tmp")
        require(not tmp.exists() and not tmp.is_symlink(), "Temporary file in use")
        written = 0
        try:
            with tmp.open("xb") as file:
                for chunk in chunks:
                    written += file.write(chunk)
            os.replace(tmp, target)
            if name == data:
                data_bytes = written
        finally:
            tmp.unlink(missing_ok=True)
    return data_bytes
