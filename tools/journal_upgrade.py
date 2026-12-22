"""R4-176: bring older archives into the form of this version, without losing anything.

An improvement of the recording only reaches new events. This file applies it to the stored ones as well, so that
everyone gets it by an update. Two kinds of steps:

1. Packing (every archive folder). The same bytes in a smaller file: each part is written packed, read back, compared
   with the checksum in the manifest, and only then is the unpacked file removed. The manifest does not change.
2. Conversion (STEPS, the journal in use). Rows of an older type become rows of the newer one. Rules for every step:
   - every event keeps its number, time, session and character, so every reference stays valid, and no event goes;
   - the new row is read again at once and has to give the same content as the old one; a row that does not stays as
     it is;
   - only events that have left the game file are converted, and only when the installed add-on knows the new type;
   - the archive is built new beside the old one, checked completely, and then the two change places
     (data_removal: _build, _swap, recover). The new one is then read completely in its place. Only after that the old
     one is deleted (owner 19.12.2026: no safety copy); if the check fails, the old one comes back.

A new step needs: the type it reads, the type it writes, and a function that yields (seq, new row) for the rows it
can convert. Steps that are done are remembered beside the increments, up to the last event they have seen.
"""
import json
import os
import re
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from pathlib import Path
import shutil
import time

import meter_format as M
import event_topics
import state_topics
from journal_archive import PACKED, SEGMENT, chain, increments, kept_contract, packed, read_part, require, safe_output, sha, trusted, remember, write_part

NOTE = "upgrade.json"               # beside the increments: step -> last event it has seen
METER = "combat.damagemeter@2"
WORKERS = max(1, min(4, (os.cpu_count() or 2) // 2))


# Packing ----------------------------------------------------------------------------------------------------
def unpacked_parts(archive):
    return [p for p in sorted(Path(archive).glob("*/[0-9]*/part-*.json")) if p.is_file()]


def pack(archive, progress=None):
    """Packs every unpacked part of every journal in the archive folder. Returns (files, bytes before, bytes after)."""
    parts = unpacked_parts(archive)
    if not parts:
        return 0, 0, 0
    by_folder = {}
    for path in parts:
        by_folder.setdefault(path.parent, []).append(path)
    known = {}          # folders checked completely before stay known: the content is the same
    for journal in {f.parent for f in by_folder}:
        folders = sorted(p for p in journal.iterdir() if p.is_dir() and (p / "manifest.json").is_file())
        known[journal] = folders, trusted(folders) if folders else {}
    sums = {}
    for folder in by_folder:
        manifest = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))["manifest"]
        sums.update({folder / p["name"]: (p["sha256"], p["bytes"]) for p in manifest["parts"]})

    def one(path):
        raw = path.read_bytes()
        require(path in sums and (sha(raw), len(raw)) == sums[path], "Part checksum")
        size = write_part(path.parent, path.name, raw).stat().st_size
        path.unlink()
        return len(raw), size

    before = after = 0
    with ThreadPoolExecutor(WORKERS) as pool:
        for done, (old, new) in enumerate(pool.map(one, parts), 1):
            before, after = before + old, after + new
            if progress:
                progress(done, len(parts))
    for folders, ids in known.values():
        if folders and len(ids) == len(folders):
            remember(folders, ids, ids)
    return len(parts), before, after


# Conversion -------------------------------------------------------------------------------------------------
def meter_steps(catalog, rows, first, through):
    """state.raw@1 and combat.damagemeter@1 about a fight -> combat.damagemeter@2 (single amounts, R4-171)."""
    names = {k: [f.split(":")[0] for f in d["fields"]] for k, d in catalog.items()}
    order = names[METER]
    latest, segment, states, content, keys, stored = {}, None, {}, {}, {}, {}
    for seq, row in enumerate(rows.span(first, through), first + 1):
        kind = row[0]
        if kind not in ("state.raw@1", "combat.damagemeter@1", METER):
            continue
        f = dict(zip(names[kind], row[4:]))
        name = f.get("name")
        if not isinstance(name, str) or not M.NAME.match(name):
            continue
        if (seq - 1) // SEGMENT != segment:     # a base lies in the same segment, as in the add-on
            segment, states, content, keys, stored = (seq - 1) // SEGMENT, {}, {}, {}, {}
        if kind == METER:
            latest.pop(name, None)              # live rows need no conversion; their chain is their own
            states.pop(name, None)
            continue
        values, reason = f.get("values"), f.get("reason") or ""
        if values:
            text = M.whole(values) if f.get("n") == 1 else None
        else:
            other = reason[5:].rsplit("@", 1)[0] if reason.startswith("same:") else None
            text, reason = latest.get(other), "change"
        if text is None:
            latest.pop(name, None)
            continue
        latest[name] = text
        new = None
        for base in (states.get(name), None):
            state = M.state_of(text, base and base[1])
            if state is None:
                break
            twin = content.get(state.content)
            if twin and not (base and base[1].content == state.content):
                base, state = twin, M.state_of(text, twin[1])
            g = M.fields(state, base and base[1], keys)
            if g is None:
                continue
            g.update(name=name, reason=reason, base=base and base[0])
            # read it as every reader does, with nothing but the stored fields
            again = M.read(g, base and base[2], stored.get)
            if again is not None and M.same_answer(text, M.text_of(again)):
                new = g, state, again
                break
        if new is None:
            continue
        g, state, again = new
        stored[seq] = g
        for at, key in enumerate(g.get("keys") or (), 1):
            if not key.startswith((M.POINT, M.REST)):
                keys.setdefault(key, (seq, at))
        states[name] = content[state.content] = (seq, state, again)
        yield seq, [METER, *row[1:4], *(g.get(k) for k in order)]


def topic_steps(catalog, rows, first, through):
    """state.raw@1 -> the type of its topic (R4-171 step 32.2): the same name, values, n and reason in the same order.
    Blocks (state.block@1) stay: one holds answers of many topics, and a row is never split or renumbered."""
    size = len(state_topics.FIELDS)
    if [f.split(":")[0] for f in catalog["state.raw@1"]["fields"]] != ["name", "values", "n", "reason"]:
        return
    for seq, row in enumerate(rows.span(first, through), first + 1):
        if row[0] != "state.raw@1" or not isinstance(row[4], str):
            continue
        base = re.split(r"[\[({]", row[4], maxsplit=1)[0]
        kind = state_topics.kind(base)
        if kind in catalog and catalog[kind]["fields"] == state_topics.FIELDS:
            new = [kind, *row[1:8]]
            yield seq, new + [None] * (4 + size - len(new))


def event_steps(catalog, rows, first, through):
    """event.raw@1 and event.block@1 -> the type of the event's topic (R4-171 step 32.3). Both hold one event only, so
    blocks move as well; every field keeps its name and value."""
    target = [f.split(":")[0] for f in event_topics.FIELDS]
    places = {}
    for old in ("event.raw@1", "event.block@1"):
        names = [f.split(":")[0] for f in catalog.get(old, {"fields": []})["fields"]]
        if names and names[0] == "event" and set(names) <= set(target):
            places[old] = [4 + target.index(n) for n in names]
    for seq, row in enumerate(rows.span(first, through), first + 1):
        at = places.get(row[0])
        if not at or not isinstance(row[4], str):
            continue
        kind = event_topics.kind(row[4])
        if kind in catalog and catalog[kind]["fields"] == event_topics.FIELDS:
            new = [kind, *row[1:4], *[None] * len(target)]
            for i, value in zip(at, row[4:]):
                new[i] = value
            yield seq, new


# step -> (type it writes, function). It waits until the installed add-on knows that type.
STEPS = {"meter": (METER, meter_steps), "topics": ("query.spell@1", topic_steps),
         "events": ("event.fight@1", event_steps)}


def seen(folder):
    try:
        note = json.loads((folder / NOTE).read_text(encoding="utf-8"))
        return note if isinstance(note.get("steps"), dict) else {"steps": {}}
    except (OSError, ValueError, AttributeError):
        return {"steps": {}}


def write(path, data):
    temp = path.with_name(path.name + ".tmp")
    temp.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")
    os.replace(temp, path)


def convert(archive, stream, base, catalog, progress=None, *, now=None):
    """Runs the open steps for events 1..base. Returns None or dict(rows, before, after) in bytes of content."""
    import data_removal as R
    folder = Path(archive) / stream
    parts = increments(stream, archive)
    if not parts or not base:
        return None
    steps = {k: v for k, v in seen(folder)["steps"].items() if isinstance(v, int)}
    due = {k: step for k, (target, step) in STEPS.items() if target in catalog and steps.get(k, 0) < base}
    if not due:
        return None
    _, _, old_catalog, rows = chain(parts, trust=True)
    if not kept_contract(old_catalog, catalog) or len(rows) < base:
        return None
    joined = dict(catalog)
    if R.REMOVED in old_catalog:
        joined[R.REMOVED] = old_catalog[R.REMOVED]
    changed = {}
    for key, step in due.items():
        # whole segments from where the step stopped
        changed.update(step(joined, rows, steps.get(key, 0) // SEGMENT * SEGMENT, base))
        steps[key] = base
    note = {"format": 1, "steps": steps}
    if not changed:
        write(folder / NOTE, note)
        return None
    now = int(time.time() if now is None else now)
    name = datetime.fromtimestamp(now).strftime("%Y-%m-%d_%H-%M-%S")
    archive = safe_output(Path(archive))
    size = sum(p.stat().st_size for p in folder.rglob("*") if p.is_file())
    require(shutil.disk_usage(archive).free > size + 256 * 1024**2, "Not enough free space to rebuild the archive")
    # recover() clears both names after an interruption, once a complete archive is in place
    stage, old = archive / f".removing-new-{name}", archive / f".removing-old-{name}"
    require(not stage.exists() and not old.exists(), "The archive is being rebuilt")
    state = R.note(folder)
    state["generation"] += 1            # the data for the game are written anew
    before = after = 0
    for seq, new in changed.items():
        before, after = before + len(packed(rows[seq - 1])), after + len(packed(new))
    try:
        count = R._build(stage, stream, joined, rows, lambda seq, row: changed.get(seq, row), state, progress,
                         placeholders=False)
        require(count == len(changed), "The new archive differs")
        write(stage / NOTE, note)
        R._swap(archive, stream, stage, old)
    except BaseException:
        R.recover(archive)
        raise
    try:
        _, _, _, again = chain(increments(stream, archive))     # every part from the disk, with its checksum
        require(len(again) == len(rows) and all(packed(again[seq - 1]) == packed(new) for seq, new in changed.items()),
                "The new archive differs")
    except BaseException:
        R._swap(archive, stream, old, stage)
        shutil.rmtree(stage)
        raise
    shutil.rmtree(old)
    return dict(rows=count, before=before, after=after)


def run(archive, stream, base, catalog, *, progress=None, now=None):
    """Everything that is open. Called before each archiving, with WoW closed. Returns None when nothing was to do."""
    if not Path(archive).is_dir():
        return None
    files, before, after = pack(archive, progress)
    converted = convert(archive, stream, base, catalog, progress, now=now)
    if not files and not converted:
        return None
    return dict(files=files, before=before, after=after, converted=converted)
