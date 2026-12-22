"""Named, read-only SQL views over recorded journal events and individual client observations."""
from collections import defaultdict
from functools import lru_cache
import json
from pathlib import Path
import re
import sys

from journal_archive import array
from savedvariables import Reader, display_text
from state_topics import KINDS
import event_topics

ROOT = Path(__file__).resolve().parents[1]
CONTEXT = ("journal_seq", "journal_time", "journal_session", "journal_actor")
RAW = {"event.raw@1": ("events", "event", "args", "event"),
       "state.raw@1": ("calls", "name", "values", "query")}

# Packed rows of the same two sources (formats: Journal/EventStream.lua and Journal/StateStream.lua)
BLOCKS = {"event.block@1": "event.raw@1", "state.block@1": "state.raw@1"}
# One type for both forms: the event families (Block 30) and the state queries by topic (R4-171 step 32.2). Their rows
# go into the same views, so a query or event has one view over all versions.
FAMILIES = {**dict.fromkeys(event_topics.KINDS, "event"),
            **dict.fromkeys(KINDS, "state"), "combat.damagemeter@1": "state"}


def plain_kind(kind, fields):
    """The type whose form this row has: event.raw@1, event.block@1, state.raw@1, state.block@1 or the type itself."""
    family = FAMILIES.get(kind)
    return f"{family}.{'block' if isinstance(fields.get('data'), str) else 'raw'}@1" if family else kind


def joined(values):
    """Values longer than one stored text go on in entries "\x1e<value>\x1e<rest>" (Journal/StateStream.lua spread)."""
    if not values or not str(values[-1]).startswith("\x1e"):
        return values
    out = []
    for text in values:
        if str(text).startswith("\x1e"):
            index, rest = text[1:].split("\x1e", 1)
            out[int(index) - 1] += rest
        else:
            out.append(text)
    return out


def split_up(values):
    return bool(values) and str(values[-1]).startswith("\x1e")


def unclock(text, at):
    """Running numbers are stored as the moment they count from or to (Journal/StateStream.lua CLOCKS)."""
    if not isinstance(text, str) or "\x05" not in text:
        return text

    def value(m):
        scale = 1 if m[1] in "ud" else 1000
        return str(max(0, at * scale - int(m[2]) if m[1] in "uU" else int(m[2]) - at * scale))
    return re.sub(r"\x05([udUD])(\d+)", value, text)


def block_rows(kind, fields):
    """Every occurrence inside a block: (recorded name, time, values as a list of texts)."""
    words = [text.split("\x1f") if isinstance(text, str) else [] for text in fields.get("dict") or ()]

    def values(index):
        return words[index - 1] if 0 < index <= len(words) else []

    at, data = fields.get("epoch") or 0, fields.get("data")
    if not isinstance(data, str):
        return
    if kind == "event.block@1":
        ms = 0
        for dt, index in re.findall(r"(\d+)\.(\d+)", data):
            ms += int(dt)
            yield fields.get("event"), at + ms // 1000, values(int(index))
        return
    names = fields.get("names") or ()
    for dt, query, index, argument in re.findall(r"(\d+)\.(\d+)\.(\d+)[a-z]?([^;]*)", data):
        at += int(dt)
        if 0 < int(query) <= len(names):
            yield names[int(query) - 1] + argument, at, [unclock(v, at) for v in values(int(index))]


@lru_cache(maxsize=1)
def client_fields():
    folder = Path(getattr(sys, "_MEIPASS", ROOT))
    path = folder / "OmniView" / "Journal" / "ClientFields.lua"
    if not path.is_file():
        return {}
    definition = path.read_text(encoding="utf-8").split("ns.ClientFields=", 1)[1]
    return Reader("ClientFields="+definition).roots()["ClientFields"]


def quoted(name):
    return '"' + name.replace('"', '""') + '"'


def literal(value):
    return "'" + value.replace("'", "''") + "'"


def unique(name, seen):
    result, suffix = name, 1
    while result.casefold() in seen:
        suffix += 1
        result = f"{name}_{suffix}"
    seen.add(result.casefold())
    return result


def view_name(prefix, source, seen):
    name = re.sub(r"[^a-z0-9]+", "_", source.casefold().replace("@", "_v")).strip("_")
    return unique(f"journal_{prefix}{name}", seen)


def columns(fields):
    seen = {*CONTEXT, "journal_source"}
    return [f"json_extract(e.fields,{literal(path)}) AS {quoted(unique(name, seen))}"
            for name, path in fields]


class SourceViews:
    """One readable view per type, event and query. add() takes every event once, in any order, so the events need
    not stay in memory; finish() creates the views."""
    BATCH = 5000

    def __init__(self, db, catalog=None):
        self.db = db
        db.execute("CREATE TABLE journal_sources(view_name TEXT PRIMARY KEY, category TEXT, source TEXT)")
        db.execute("CREATE TABLE journal_raw_index(kind TEXT, source TEXT, seq INTEGER, "
                   "PRIMARY KEY(kind,source,seq)) WITHOUT ROWID")
        # every occurrence of the packed rows on its own, so the views show them like the single rows
        db.execute("CREATE TABLE journal_raw_rows(kind TEXT, source TEXT, seq INTEGER, n INTEGER, time INTEGER, "
                   "name TEXT, vals TEXT, PRIMARY KEY(kind,source,seq,n)) WITHOUT ROWID")
        self.definitions = {kind: dict.fromkeys(field.split(":", 1)[0] for field in spec["fields"])
                            for kind, spec in (catalog or {}).items()}
        self.counts = defaultdict(int)
        self.index, self.rows = [], []

    def add(self, event):
        self.definitions.setdefault(event.kind, {}).update(dict.fromkeys(event.f))
        form = plain_kind(event.kind, event.f)
        if form in RAW:
            _, name, values, _ = RAW[form]
            source, whole = event.f.get(name), event.f.get(values)
            base = re.split(r"[\[({]", source, maxsplit=1)[0] if isinstance(source, str) else ""
            clock = base and any(isinstance(v, str) and "\x05" in v for v in whole or ())
            if base and (clock or split_up(whole)):  # put together as a row of its own
                whole = [unclock(v, event.time) for v in joined(whole)]
                self.rows.append((form, base, event.seq, 0, event.time, source, json.dumps([display_text(v) for v in whole], ensure_ascii=False)))
            elif base:
                self.index.append((form, base, event.seq))
            if base:
                key = (form, base)
                self.counts[key] = max(self.counts[key], len(whole or ()))
        elif form in BLOCKS:
            kind = BLOCKS[form]
            for n, (name, at, values) in enumerate(block_rows(form, event.f), 1):
                base = re.split(r"[\[({]", name, maxsplit=1)[0] if isinstance(name, str) else ""
                if base:
                    self.counts[kind, base] = max(self.counts[kind, base], len(values))
                    self.rows.append((kind, base, event.seq, n, at, name, json.dumps([display_text(v) for v in values], ensure_ascii=False)))
        if len(self.index) + len(self.rows) >= self.BATCH:
            self.flush()

    def flush(self):
        self.db.executemany("INSERT INTO journal_raw_index VALUES(?,?,?)", self.index)
        self.db.executemany("INSERT INTO journal_raw_rows VALUES(?,?,?,?,?,?,?)", self.rows)
        self.index, self.rows = [], []

    def finish(self):
        self.flush()
        create_views(self.db, self.definitions, self.counts)


def create_views(db, definitions, raw_counts):
    """Reuse the event JSON. Raw query arguments stay as recorded text and retain their original source."""
    prefix = [f"e.{base} AS {name}" for base, name in zip(("seq", "time", "session", "actor"), CONTEXT)]
    used = {"journal_sources", "journal_raw_index", "journal_raw_rows"}
    for kind, fields in sorted(definitions.items()):
        name = view_name("", kind, used)
        paths = ((field, "$."+json.dumps(field, ensure_ascii=False)) for field in fields)
        selection = ", ".join(prefix + columns(paths))
        db.execute(f"CREATE VIEW {quoted(name)} AS SELECT {selection} FROM events e WHERE e.type={literal(kind)}")
        db.execute("INSERT INTO journal_sources VALUES(?, 'journal', ?)", (name, kind))

    specs = client_fields() if raw_counts else {}
    for (kind, source), count in sorted(raw_counts.items()):
        catalog_key, name_key, value_key, category = RAW[kind]
        description = specs.get(catalog_key, {}).get(source)
        fields = array(description, 128)[1:] if description is not None else []
        names = [entry.rsplit(":", 1)[0] for entry in fields]
        titles = [names[i] if i < len(names) else f"value_{i+1}" for i in range(max(count, len(names)))]
        paths = ((title, f"$.{value_key}[{i}]") for i, title in enumerate(titles))
        view = view_name(category+"_", source, used)
        # Keep the query's indexed or argument-specific suffix distinguishable from its documented name.
        raw_source = f"json_extract(e.fields,{literal('$.'+name_key)}) AS journal_source"
        selection = ", ".join(prefix + [raw_source] + columns(paths))
        single = ", ".join(["r.seq", "r.time", "e.session", "e.actor", "r.name"]
                           + [f"json_extract(r.vals,'$[{i}]')" for i in range(len(titles))])
        db.execute(f"CREATE VIEW {quoted(view)} AS SELECT {selection} FROM journal_raw_index r JOIN events e ON e.seq=r.seq "
                   f"WHERE r.kind={literal(kind)} AND r.source={literal(source)} "
                   f"UNION ALL SELECT {single} FROM journal_raw_rows r JOIN events e ON e.seq=r.seq "
                   f"WHERE r.kind={literal(kind)} AND r.source={literal(source)}")
        db.execute("INSERT INTO journal_sources VALUES(?,?,?)", (view, category, source))
