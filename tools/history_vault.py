"""Local byte-exact archive of regular WoW saves and official combat logs. No Lua evaluation.

R4-188 (23.12.2026): files are cut where their content says so, not every 4 MiB. A line more at the start of a save file
no longer makes everything behind it new, so a further state of the same file costs only what changed. New pieces of one
backup are packed together with xz. Combat logs the combat log archive already holds are not kept a second time.
An archive of the first form is rebuilt beside the old one and replaces it only after every file came out identical."""
import argparse
from array import array
from collections import OrderedDict
from concurrent.futures import ThreadPoolExecutor
from contextlib import closing
from datetime import datetime, timezone
import hashlib
import json
import lzma
import os
from pathlib import Path, PurePosixPath
from backup_paths import OLD_NAME, backup_folder, game_folder
import re
import shutil
import sqlite3
import sys
import zlib

from journal_archive import publish_new, safe_output

GAME = game_folder()
READ = 1024**2
RESERVE = 256 * 1024**2
FORMAT = 2
PIECE_MIN, PIECE_MAX = 1024, 1024**2
PACK = 8 * 1024**2
WORKERS = max(1, min(4, (os.cpu_count() or 2) // 2))
# a line end after certain digits, or in front of a very long line (a packed segment of the journal)
CUT = re.compile(rb'[13][02][,"}]*\r?\n|\r?\n(?=[^\n]{8000})')

# The tables have other names than those of the first form (chunks, files, snapshots, entries): a Companion older than
# this form finds none of its own, writes them beside these and spoils nothing. The next newer one joins both (rebuild).
SCHEMA = """
CREATE TABLE IF NOT EXISTS packs(id INTEGER PRIMARY KEY, payload BLOB NOT NULL);
CREATE TABLE IF NOT EXISTS pieces(id INTEGER PRIMARY KEY, hash BLOB UNIQUE NOT NULL, pack INTEGER NOT NULL,
                                  start INTEGER NOT NULL, size INTEGER NOT NULL);
CREATE TABLE IF NOT EXISTS contents(hash TEXT PRIMARY KEY, size INTEGER NOT NULL, pieces BLOB NOT NULL);
CREATE TABLE IF NOT EXISTS states(id INTEGER PRIMARY KEY, created TEXT NOT NULL, signature TEXT UNIQUE NOT NULL);
CREATE TABLE IF NOT EXISTS state_files(state INTEGER, path TEXT, hash TEXT, PRIMARY KEY(state,path));
"""


def allowed(relative):
    p = PurePosixPath(relative)
    if p.as_posix() != relative or chr(92) in relative or any(part in ('..','.') or ':' in part for part in p.parts):
        return False
    if len(p.parts) == 2 and p.parts[0] == 'Logs':
        return re.fullmatch(r'WoWCombatLog[^/]*\.txt', p.name) is not None
    return (len(p.parts) in (5, 7) and p.parts[:2] == ('WTF','Account')
            and p.parts[-2] == 'SavedVariables'
            and p.name in ('OmniView.lua','OmniView.lua.bak',OLD_NAME+'.lua',OLD_NAME+'.lua.bak'))


def sources(game):
    paths = {}
    # R4-05: the vault also keeps the save file of the old name as long as it exists
    for pattern in ('Logs/WoWCombatLog*.txt', 'WTF/Account/*/SavedVariables/OmniView.lua*',
                    'WTF/Account/*/*/*/SavedVariables/OmniView.lua*', f'WTF/Account/*/SavedVariables/{OLD_NAME}.lua*',
                    f'WTF/Account/*/*/*/SavedVariables/{OLD_NAME}.lua*'):
        for p in game.glob(pattern):
            rel = p.relative_to(game).as_posix()
            if allowed(rel) and p.is_file() and p.resolve().is_relative_to(game.resolve()):
                paths[rel] = p
    if not any(k.startswith('WTF/') for k in paths):
        raise ValueError('No OmniView save file found')
    return paths


def stamp(path):
    s = path.stat()
    return s.st_dev, s.st_ino, s.st_size, s.st_mtime_ns


def room(directory, needed):
    if shutil.disk_usage(directory).free < needed + RESERVE:
        raise OSError('Speicherreserve erreicht. Vorherige Sicherungen bleiben erhalten.')


def sign(manifest):
    return hashlib.sha256(json.dumps(manifest, sort_keys=True).encode()).hexdigest()


def cut(blocks):
    """The pieces of a file given as an iterator of blocks; the same content gives the same pieces wherever it lies."""
    rest = b""
    for more in blocks:
        rest += more
        start = 0
        # a cut in the last PIECE_MAX bytes could still turn out differently with more behind it
        stop = len(rest) - PIECE_MAX
        while start < stop:
            end = _next(rest, start)
            yield rest[start:end]
            start = end
        rest = rest[start:]
    start = 0
    while start < len(rest):
        end = _next(rest, start)
        yield rest[start:end]
        start = end


def _next(data, start):
    found = CUT.search(data, start + PIECE_MIN - 1, min(len(data), start + PIECE_MAX))
    return found.end() if found else min(len(data), start + PIECE_MAX)


def pack(raw):
    data = lzma.compress(raw, preset=6)
    if lzma.decompress(data) != raw:
        raise ValueError("Archive block damaged")
    return data


class Writer:
    """Adds files to an open archive. close() has to be called before the transaction ends."""

    def __init__(self, db, folder):
        self.db, self.folder = db, folder
        self.known = dict(db.execute("SELECT hash,id FROM pieces"))
        self.next = 1 + max(self.known.values(), default=0)
        self.pack_id = 1 + (db.execute("SELECT max(id) FROM packs").fetchone()[0] or 0)
        self.buffer, self.waiting, self.pool = bytearray(), [], ThreadPoolExecutor(WORKERS)

    def add(self, blocks):
        """Stores one file; returns its checksum."""
        digest, size, ids = hashlib.sha256(), 0, array("I")
        for piece in cut(blocks):
            digest.update(piece)
            size += len(piece)
            key = hashlib.sha256(piece).digest()
            at = self.known.get(key)
            if at is None:
                at = self.known[key] = self.next
                self.next += 1
                self.db.execute("INSERT INTO pieces VALUES(?,?,?,?,?)", (at, key, self.pack_id, len(self.buffer), len(piece)))
                self.buffer += piece
                if len(self.buffer) >= PACK:
                    self.flush()
            ids.append(at)
        if sys.byteorder == "big":
            ids.byteswap()
        name = digest.hexdigest()
        self.db.execute("INSERT OR IGNORE INTO contents VALUES(?,?,?)", (name, size, ids.tobytes()))
        return name

    def flush(self):
        if self.buffer:
            self.waiting.append((self.pack_id, self.pool.submit(pack, bytes(self.buffer))))
            self.buffer.clear()
            self.pack_id += 1
        while len(self.waiting) > WORKERS:
            self.write()

    def write(self):
        number, job = self.waiting.pop(0)
        data = job.result()
        room(self.folder, len(data) + PACK)
        self.db.execute("INSERT INTO packs VALUES(?,?)", (number, data))

    def close(self):
        try:
            self.flush()
            while self.waiting:
                self.write()
        finally:
            self.pool.shutdown(cancel_futures=True)


class Reader:
    """Files of an open archive, each piece checked."""

    def __init__(self, db):
        self.db, self.packs = db, OrderedDict()

    def unpacked(self, number):
        if number in self.packs:
            self.packs.move_to_end(number)
            return self.packs[number]
        row = self.db.execute("SELECT payload FROM packs WHERE id=?", (number,)).fetchone()
        if not row:
            raise ValueError("Archive block missing")
        try:
            raw = self.packs[number] = lzma.decompress(row[0])
        except lzma.LZMAError as error:
            raise ValueError("Archive block damaged") from error
        if len(self.packs) > 6:
            self.packs.popitem(last=False)
        return raw

    def blocks(self, name):
        """The bytes of a file piece by piece; raises at the end unless size and checksum are right."""
        row = self.db.execute("SELECT size,pieces FROM contents WHERE hash=?", (name,)).fetchone()
        if not row:
            raise ValueError("Archive block missing")
        ids, digest, size = array("I", row[1]), hashlib.sha256(), 0
        if sys.byteorder == "big":
            ids.byteswap()
        for at in ids:
            piece = self.db.execute("SELECT hash,pack,start,size FROM pieces WHERE id=?", (at,)).fetchone()
            if not piece:
                raise ValueError("Archive block missing")
            data = self.unpacked(piece[1])[piece[2]:piece[2] + piece[3]]
            if hashlib.sha256(data).digest() != piece[0]:
                raise ValueError("Archive block damaged")
            digest.update(data)
            size += len(data)
            yield data
        if (digest.hexdigest(), size) != (name, row[0]):
            raise ValueError("Restore incomplete")


def forms(db):
    """(has tables of the first form, has tables of this form)"""
    if db.execute("PRAGMA user_version").fetchone()[0] > FORMAT:
        raise ValueError("This backup archive was written by a newer Companion. Please update.")
    names = {r[0] for r in db.execute("SELECT name FROM sqlite_master WHERE type='table'")}
    return "chunks" in names, "contents" in names


def _old_blocks(db, name):
    size, blocks = db.execute("SELECT size,blocks FROM files WHERE hash=?", (name,)).fetchone()
    digest, total = hashlib.sha256(), 0
    for key in json.loads(blocks):
        blob = db.execute("SELECT payload FROM chunks WHERE hash=?", (key,)).fetchone()
        if not blob:
            raise ValueError("Archive block missing")
        data = zlib.decompress(blob[0])
        digest.update(data)
        total += len(data)
        yield data
    if (digest.hexdigest(), total) != (name, size):
        raise ValueError("Archive block damaged")


def _states(db, first, second):
    """Every state of both forms: (created, id, form, {path: checksum})."""
    out = []
    for there, number, table, files, key in ((first, 1, "snapshots", "entries", "snapshot"),
                                             (second, 2, "states", "state_files", "state")):
        if there:
            for sid, created in db.execute(f"SELECT id,created FROM {table} ORDER BY id").fetchall():
                out.append((created, sid, number, dict(db.execute(
                    f"SELECT path,hash FROM {files} WHERE {key}=? ORDER BY path", (sid,)))))
    return sorted(out, key=lambda s: s[:3]) if first and second else out


def _in_log_archive(combat_vault, sha):
    """The combat log archive gives exactly these bytes back (read completely)."""
    from combatlog_vault import load, unpacked_digest
    entry = load(combat_vault)["files"].get(sha) if combat_vault is not None else None
    try:
        return bool(entry) and unpacked_digest(Path(combat_vault) / entry["packed"]) == (sha, entry["size"])
    except (lzma.LZMAError, EOFError, OSError):
        return False


def rebuild(vault, combat_vault=None, *, progress=None):
    """Brings an archive of the first form (or a mixture, after an older Companion ran again) into this form. The new
    one is built beside it, read completely, and only then takes its place; on any error the old one stays as it is.
    Combat logs are left out when the combat log archive returns the same bytes. Returns (bytes before, after) or None."""
    vault = Path(vault)
    if not vault.is_file():
        return None
    work = vault.with_name(vault.name + ".new")
    with closing(sqlite3.connect(vault.resolve().as_uri() + "?mode=ro", uri=True)) as old:
        first, second = forms(old)
        if not first:
            return None
        work.unlink(missing_ok=True)
        before = vault.stat().st_size
        room(vault.parent, before // 2)
        states = _states(old, first, second)
        logs = {h for _, _, _, files in states for p, h in files.items() if p.startswith("Logs/")}
        logs = {h for h in logs if _in_log_archive(combat_vault, h)}
        states = [(created, sid, number, {p: h for p, h in files.items() if not (p.startswith("Logs/") and h in logs)})
                  for created, sid, number, files in states]
        names = OrderedDict((h, number) for _, _, number, files in reversed(states) for h in files.values())
        names = OrderedDict((h, names[h]) for _, _, _, files in states for h in files.values())
        sizes = {}
        for there, table in ((first, "files"), (second, "contents")):
            if there:
                sizes.update(old.execute(f"SELECT hash,size FROM {table}"))
        total, done = 2 * sum(sizes[h] for h in names), 0
        try:
            with closing(sqlite3.connect(work, isolation_level=None)) as new:
                new.executescript(SCHEMA)
                new.execute("BEGIN")
                writer, reader = Writer(new, vault.parent), Reader(old)
                try:
                    for name, number in names.items():
                        if writer.add(_old_blocks(old, name) if number == 1 else reader.blocks(name)) != name:
                            raise ValueError("The rebuilt archive differs")
                        done += sizes[name]
                        if progress:
                            progress(done, total)
                finally:
                    writer.close()
                seen = set()
                for at, (created, sid, _, files) in enumerate(states, 1):
                    signature = sign(files)
                    if signature in seen or not files:       # differed only in a combat log
                        continue
                    seen.add(signature)
                    sid = at if second else sid
                    new.execute("INSERT INTO states VALUES(?,?,?)", (sid, created, signature))
                    new.executemany("INSERT INTO state_files VALUES(?,?,?)", ((sid, p, h) for p, h in files.items()))
                new.execute(f"PRAGMA user_version={FORMAT}")
                new.execute("COMMIT")
            with closing(sqlite3.connect(work.resolve().as_uri() + "?mode=ro", uri=True)) as new:
                if new.execute("PRAGMA quick_check").fetchone() != ("ok",):
                    raise ValueError("The rebuilt archive differs")
                reader = Reader(new)
                for name in names:
                    for _ in reader.blocks(name):
                        pass
                    done += sizes[name]
                    if progress:
                        progress(done, total)
        except BaseException:
            work.unlink(missing_ok=True)
            raise
    after = work.stat().st_size
    os.replace(work, vault)
    return before, after


def held_logs(game, combat_vault):
    """Combat logs of the game folder the combat log archive holds as they are: path -> checksum. Recognised by name,
    size and time, without reading the files; store() compared every byte when it packed them."""
    from combatlog_vault import load
    if combat_vault is None:
        return {}
    entries, known = load(combat_vault)["files"], {}
    for sha, e in entries.items():
        packed = Path(combat_vault) / e["packed"]
        if packed.is_file() and packed.stat().st_size == e["packed_size"]:
            known[e["name"], e["size"], e["modified"]] = sha
    out = {}
    for path in game.glob("Logs/WoWCombatLog*.txt"):
        s = path.stat()
        sha = known.get((path.name, s.st_size, datetime.fromtimestamp(s.st_mtime).isoformat(timespec="seconds")))
        if sha:
            out[path.relative_to(game).as_posix()] = sha
    return out


def backup(game, destination, *, progress=None, combat_vault=None):
    destination = safe_output(destination)
    if destination.is_relative_to(game.resolve()):
        raise ValueError('The archive target is inside the game folder')
    covered = held_logs(game, combat_vault)
    rebuild(destination, combat_vault, progress=progress)
    def wanted():
        return {name: p for name, p in sources(game).items() if name not in covered}
    paths = wanted()
    before = {name: stamp(p) for name, p in paths.items()}
    manifest = {}
    total = sum(st[2] for st in before.values())
    transferred, last_percent = 0, 0
    if progress is not None:
        progress(0, total)

    def blocks(path):
        nonlocal transferred, last_percent
        with path.open('rb') as src:
            while data := src.read(READ):
                yield data
                if progress is not None and total:
                    transferred = min(total, transferred + len(data))
                    percent = transferred * 100 // total
                    if percent < 100 and percent - last_percent >= 5:
                        progress(transferred, total)
                        last_percent = percent
    with closing(sqlite3.connect(destination, timeout=30)) as db, db:
        forms(db)
        db.executescript(SCHEMA)
        db.execute(f"PRAGMA user_version={FORMAT}")
        db.execute('BEGIN IMMEDIATE')
        writer = Writer(db, destination.parent)
        try:
            for name, path in sorted(paths.items()):
                manifest[name] = writer.add(blocks(path))
        finally:
            writer.close()
        if before != {k: stamp(p) for k, p in wanted().items()}:
            raise OSError('Source files changed. No new backup was made.')
        if progress is not None and total:
            progress(total, total)
        signature = sign(manifest)
        prior = db.execute('SELECT id FROM states WHERE signature=?',(signature,)).fetchone()
        if prior:
            return prior[0]
        sid = db.execute('INSERT INTO states(created,signature) VALUES(?,?)',
                         (datetime.now(timezone.utc).isoformat(),signature)).lastrowid
        db.executemany('INSERT INTO state_files VALUES(?,?,?)',((sid,k,v) for k,v in manifest.items()))
        return sid


def reading(vault):
    """An open archive for reading; one of the first form is rebuilt before."""
    rebuild(vault)
    return closing(sqlite3.connect(Path(vault).resolve().as_uri()+'?mode=ro', uri=True))


def restore(vault, sid, dest):
    """All files of one state. Combat logs come from the combat log archive (combatlog_vault.restore) unless only this
    archive has them."""
    with reading(vault) as db:
        rows = db.execute('SELECT path,hash,size FROM state_files JOIN contents USING(hash) WHERE state=? ORDER BY path',
                          (sid,)).fetchall()
        expected = db.execute('SELECT signature FROM states WHERE id=?',(sid,)).fetchone()
        if not rows or expected != (sign({row[0]: row[1] for row in rows}),):
            raise ValueError('Backup manifest missing or damaged')
        reader = Reader(db)
        def write(stage):
            room(stage, sum(row[2] for row in rows))
            for name, file_hash, _ in rows:
                if not allowed(name):
                    raise ValueError('Unerwarteter Archivpfad')
                p = stage / name
                p.parent.mkdir(parents=True,exist_ok=True)
                with p.open('xb') as out:
                    for data in reader.blocks(file_hash):
                        out.write(data)
            return len(rows)
        return publish_new(dest,write)


def account_journals(vault):
    """R4-166: (snapshot id, path) of every account save file in the vault, newest snapshot first."""
    with reading(vault) as db:
        rows = db.execute("SELECT state,path FROM state_files WHERE path LIKE 'WTF/Account/%/SavedVariables/OmniView.lua' "
                          "ORDER BY state DESC, path").fetchall()
    return [(sid, path) for sid, path in rows if allowed(path) and len(PurePosixPath(path).parts) == 5]


def restore_file(vault, sid, name, dest):
    """One file of a snapshot, checked piece by piece and as a whole, written to dest (must not exist)."""
    with reading(vault) as db:
        row = db.execute('SELECT hash FROM state_files WHERE state=? AND path=?', (sid, name)).fetchone()
        if not row or not allowed(name):
            raise ValueError('File not in this backup')
        with Path(dest).open('xb') as out:
            for data in Reader(db).blocks(row[0]):
                out.write(data)
    return Path(dest)


def forget(vault, at, logs=()):
    """QA-010: drop every state saved before `at` (seconds) except the newest one, and the named combat logs (content
    checksums) from the rest. Pieces nobody uses any more leave the file: a pack holding one is written again without it.
    Returns the bytes freed."""
    before = vault.stat().st_size
    rebuild(vault)
    limit = datetime.fromtimestamp(at, timezone.utc).isoformat()
    with closing(sqlite3.connect(vault, timeout=30)) as db:
        with db:
            db.execute('BEGIN IMMEDIATE')
            states = db.execute('SELECT id,created FROM states ORDER BY id').fetchall()
            old = [sid for sid, created in states[:-1] if created < limit]
            db.executemany('DELETE FROM state_files WHERE state=?', ((sid,) for sid in old))
            db.executemany('DELETE FROM states WHERE id=?', ((sid,) for sid in old))
            for key in logs:
                touched = [r[0] for r in db.execute("SELECT DISTINCT state FROM state_files WHERE hash=? AND path LIKE 'Logs/%'", (key,))]
                db.execute("DELETE FROM state_files WHERE hash=? AND path LIKE 'Logs/%'", (key,))
                for sid in touched:
                    manifest = dict(db.execute('SELECT path,hash FROM state_files WHERE state=?', (sid,)).fetchall())
                    signature = sign(manifest)
                    if not manifest or db.execute('SELECT 1 FROM states WHERE signature=? AND id<>?', (signature, sid)).fetchone():
                        db.execute('DELETE FROM state_files WHERE state=?', (sid,))
                        db.execute('DELETE FROM states WHERE id=?', (sid,))
                    else:
                        db.execute('UPDATE states SET signature=? WHERE id=?', (signature, sid))
            _sweep(db)
        if shutil.disk_usage(vault.parent).free > before + RESERVE:  # without room the file only stops growing
            db.execute('VACUUM')
    return max(0, before - vault.stat().st_size)


def _sweep(db):
    db.execute('DELETE FROM contents WHERE hash NOT IN (SELECT hash FROM state_files)')
    used = set()
    for (ids,) in db.execute('SELECT pieces FROM contents'):
        ids = array("I", ids)
        if sys.byteorder == "big":
            ids.byteswap()
        used.update(ids)
    packs = {}
    for at, number, start, size in db.execute('SELECT id,pack,start,size FROM pieces ORDER BY pack,start'):
        packs.setdefault(number, []).append((at, start, size))
    for number, pieces in packs.items():
        if all(p[0] in used for p in pieces):
            continue
        payload = db.execute('SELECT payload FROM packs WHERE id=?', (number,)).fetchone()[0]
        kept = [p for p in pieces if p[0] in used]
        db.executemany('DELETE FROM pieces WHERE id=?', ((p[0],) for p in pieces if p[0] not in used))
        if not kept:
            db.execute('DELETE FROM packs WHERE id=?', (number,))
            continue
        raw, out = lzma.decompress(payload), bytearray()
        for at, start, size in kept:
            db.execute('UPDATE pieces SET start=? WHERE id=?', (len(out), at))
            out += raw[start:start + size]
        db.execute('UPDATE packs SET payload=? WHERE id=?', (pack(bytes(out)), number))


def status(vault):
    with reading(vault) as db:
        return dict(snapshots=db.execute('SELECT count(*) FROM states').fetchone()[0],
                    files=db.execute('SELECT count(*) FROM contents').fetchone()[0],
                    archive_bytes=vault.stat().st_size,
                    latest_source_bytes=db.execute('SELECT sum(size) FROM state_files JOIN contents USING(hash) '
                        'WHERE state=(SELECT max(id) FROM states)').fetchone()[0])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vault',type=Path)
    sub = parser.add_subparsers(dest='operation',required=True)
    b = sub.add_parser('backup')
    b.add_argument('--game',type=Path,default=GAME)
    r = sub.add_parser('restore')
    r.add_argument('snapshot',type=int)
    r.add_argument('destination',type=Path)
    sub.add_parser('status')
    args=parser.parse_args()
    if args.vault is None:
        args.vault = backup_folder() / "history.sqlite"
    if args.operation=='backup':
        print('Sicherungsstand',backup(args.game,args.vault))
    elif args.operation=='restore':
        print('Dateien hashgeprüft wiederhergestellt',restore(args.vault,args.snapshot,args.destination))
    else:
        print(json.dumps(status(args.vault)))
