"""R4-188 (23.12.2026): a second complete copy of the journal archive, from which a damaged or missing file heals.

The archive holds the only copy of the events that left the game file, and one unreadable part used to stop every
reader. The copy lies beside it ("Journal archive copy"), has the same files, and is written after each archiving:
only new or changed increments, and only from files whose content matches their checksums, so damage never spreads.

- rescue(): a reader that meets a damaged or missing part or manifest takes the twin from the copy, when its checksum
  is the wanted one, and puts it back in its place.
- heal(): before archiving, whole increments that disappeared come back, as far as they continue the chain.
- sync(): brings the copy to the state of the archive. Increments that no longer belong to it go (removed data must not
  live on here), the copy is read completely once in FULL_CHECK_DAYS.

Without a copy, or with an older Companion that does not know it, everything works as before.
"""
import json
import logging
import os
from pathlib import Path
import shutil
import time

import savedvariables as sv

SUFFIX = " copy"
CHECKED = "copy.json"
SKIP = {"checked.json", CHECKED}
log = logging.getLogger("omniview")


def place(archive):
    archive = Path(archive)
    return archive.with_name(archive.name + SUFFIX)


def twin(folder):
    """Same increment in the copy: <archive>/<stream>/<number> -> <archive copy>/<stream>/<number>."""
    folder = Path(folder)
    return place(folder.parent.parent) / folder.parent.name / folder.name


def _put(path, raw):
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_name(path.name + ".tmp")
    with open(temp, "wb") as handle:
        handle.write(raw)
        handle.flush()
        os.fsync(handle.fileno())
    if temp.read_bytes() != raw:
        temp.unlink()
        raise OSError("The written file differs")
    os.replace(temp, path)


def manifest(folder, parent=None, any_parent=False):
    """The manifest document of an increment when its own checksum fits, else None."""
    from journal_archive import decode, packed, sha
    try:
        doc = decode(sv.bounded(Path(folder) / "manifest.json", 16 * 1024 * 1024))
        m = doc["manifest"]
        if doc["id"] == sha(packed(m)) and (any_parent or m["parent"] == parent) and isinstance(m["parts"], list):
            return doc
    except (sv.Invalid, OSError, ValueError, KeyError, TypeError):
        pass
    return None


def part(folder, wanted):
    """Stored bytes of a part when its content has the checksum of the manifest: (path, content) or None."""
    from journal_archive import part_file, read_part, sha
    try:
        path = part_file(folder, wanted["name"])
        raw = read_part(path)
        return (path, raw) if sha(raw) == wanted["sha256"] else None
    except (sv.Invalid, OSError, ValueError):
        return None


def rescue_part(path, checksum):
    """Content of a part the archive cannot give, from the copy; the archive gets it back. None without a good twin."""
    path = Path(path)
    name = path.name.removesuffix(".xz")
    found = part(twin(path.parent), dict(name=name, sha256=checksum))
    if not found:
        return None
    source, raw = found
    try:
        _put(path.with_name(source.name), source.read_bytes())
        if source.name != path.name:
            path.unlink(missing_ok=True)
        log.warning("archive healed: %s/%s", path.parent.name, name)
    except OSError as error:            # readable all the same
        log.warning("archive not healed: %s", error)
    return raw


def rescue_manifest(folder, parent):
    folder = Path(folder)
    doc = manifest(twin(folder), parent)
    after = manifest(folder.with_name("%06d" % (int(folder.name) + 1)), any_parent=True) if folder.name.isdigit() else None
    if doc and after and after["manifest"]["parent"] != doc["id"]:
        return None                     # a copy of an archive that was replaced since
    if doc:
        try:
            _put(Path(folder) / "manifest.json", (twin(folder) / "manifest.json").read_bytes())
            log.warning("archive healed: %s/manifest", Path(folder).name)
        except OSError as error:
            log.warning("archive not healed: %s", error)
    return doc


def _whole(folder, parent=None, any_parent=False):
    doc = manifest(folder, parent, any_parent)
    return doc if doc and all(part(folder, p) for p in doc["manifest"]["parts"]) else None


def heal(stream, archive):
    """Increments that are missing in the archive but continue its chain come back. Returns their number."""
    from journal_archive import increments
    archive = Path(archive)
    copies = increments(stream, place(archive))
    if not copies:
        return 0
    held, parent, back = {p.name for p in increments(stream, archive)}, None, 0
    for folder in copies:
        target = archive / stream / folder.name
        if folder.name in held:
            doc = manifest(target, parent) or rescue_manifest(target, parent)
        else:
            doc = _whole(folder, parent)
            if doc:
                stage = archive / stream / (".back-" + folder.name)
                shutil.rmtree(stage, ignore_errors=True)
                stage.parent.mkdir(parents=True, exist_ok=True)
                shutil.copytree(folder, stage)
                if not _whole(stage, parent):
                    shutil.rmtree(stage)
                    break
                os.rename(stage, target)
                back += 1
        if not doc:
            break
        parent = doc["id"]
    if back:
        for note in (place(archive) / stream).glob("*.json"):       # generation, finished conversions
            if note.name not in SKIP and not (archive / stream / note.name).exists():
                _put(archive / stream / note.name, note.read_bytes())
        log.warning("archive healed: %d increments", back)
    return back


def forget(stream, archive):
    """The archive is being replaced (removed data): the copy starts again from the new one."""
    shutil.rmtree(place(archive) / stream, ignore_errors=True)


def _names(folder, doc):
    from journal_archive import part_file
    return {p.name: p.stat().st_size for p in
            [folder / "manifest.json", *(part_file(folder, entry["name"]) for entry in doc["manifest"]["parts"])]}


def sync(stream, archive, *, now=None):
    """Copy what is new. Returns the number of increments written, None when there is no room for it."""
    from journal_archive import FULL_CHECK_DAYS, increments, part_file
    archive, now = Path(archive), int(time.time() if now is None else now)
    target = place(archive) / stream
    folders = increments(stream, archive)
    if not folders or place(archive).is_symlink() or target.is_symlink():
        return 0
    try:
        checked = json.loads((target / CHECKED).read_text(encoding="utf-8"))["at"]
        due = not 0 <= now - checked < FULL_CHECK_DAYS * 86400
    except (OSError, ValueError, KeyError, TypeError):
        due = True
    todo, parent = [], None
    for folder in folders:
        doc = manifest(folder, parent) or rescue_manifest(folder, parent)
        if not doc:
            return 0                    # the archive itself is broken here: the copy stays as it is
        copy = target / folder.name
        try:
            same = (copy / "manifest.json").read_bytes() == (folder / "manifest.json").read_bytes() \
                and _names(copy, doc) == _names(folder, doc) and (not due or _whole(copy, parent) is not None)
        except OSError:
            same = False
        if not same:
            todo.append((folder, copy, doc, parent))
        parent = doc["id"]
    size = sum(p.stat().st_size for folder, *_ in todo for p in folder.iterdir())
    if todo and shutil.disk_usage(archive).free < 2 * size + 256 * 1024 ** 2:
        log.warning("no room for the second copy of the archive")
        return None
    for folder, copy, doc, parent in todo:
        stage = target / (".new-" + folder.name)
        shutil.rmtree(stage, ignore_errors=True)
        stage.mkdir(parents=True)
        for entry in doc["manifest"]["parts"]:
            found = part(folder, entry)
            if not found:
                if rescue_part(part_file(folder, entry["name"]), entry["sha256"]) is None:
                    shutil.rmtree(stage)
                    return 0
                found = part(folder, entry)
            _put(stage / found[0].name, found[0].read_bytes())
        _put(stage / "manifest.json", (folder / "manifest.json").read_bytes())
        if not _whole(stage, parent):
            raise OSError("The second copy differs")
        if copy.exists():
            shutil.rmtree(copy)
        os.rename(stage, copy)
    names = {p.name for p in folders}
    for left in increments(stream, place(archive)):
        if left.name not in names:
            shutil.rmtree(left)
    for left in [*target.glob(".new-*")]:
        shutil.rmtree(left, ignore_errors=True)
    for note in target.glob("*.json"):
        if note.name not in SKIP and not (archive / stream / note.name).exists():
            note.unlink()
    for note in (archive / stream).glob("*.json"):
        if note.name not in SKIP:
            raw = note.read_bytes()
            if not (target / note.name).is_file() or (target / note.name).read_bytes() != raw:
                _put(target / note.name, raw)
    if due:
        _put(target / CHECKED, json.dumps({"format": 1, "at": now}).encode())
    return len(todo)
