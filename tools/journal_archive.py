"""Export, verify and restore private OmniView journal archives outside WoW."""
import argparse
import base64
import hashlib
import json
import lzma
import math
import os
import re
import sys
import tempfile
import time
import zlib
from bisect import bisect_right
from itertools import islice
from pathlib import Path
from backup_paths import BACKUPS, OLD_NAME, backup_folder, journal_archive

import savedvariables as sv
from savedvariables import Invalid

SEGMENT = 2000
MAX_INT = 9007199254740991
MAX_EVENTS = 100_000_000
KINDS = {"text","bool","int","number","ref","refs","ints","texts"}


def require(condition, reason):
    if not condition:
        raise Invalid(reason)


def json_text(obj, **options):
    """Retain bytes decoded with surrogateescape as JSON escapes rather than invalid UTF-8."""
    encoded = json.dumps(obj, ensure_ascii=False, **options)
    return re.sub(r"[\udc80-\udcff]", lambda m: f"\\u{ord(m[0]):04x}", encoded)


def packed(obj):
    return json_text(obj, allow_nan=False, sort_keys=True, separators=(",", ":")).encode("utf-8")


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def unique(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, "Duplicate JSON key")
        result[key] = value
    return result


def decode(raw):
    return json.loads(raw, object_pairs_hook=unique)


def integer(n):
    return type(n) is int and abs(n) <= MAX_INT


def text(s, limit):
    return isinstance(s,str) and len(s.encode("utf-8", "surrogateescape")) <= limit


def array(table, limit):
    require(isinstance(table,dict) and len(table) <= limit, "Invalid Lua list")
    require(all(integer(k) and 1 <= k <= len(table) for k in table), "Gap in a Lua list")
    return [table[i] for i in range(1,len(table)+1)]


# R4-27: producers were renamed from the old name to "omniview.x"; the field contract is the same.
OLD_PRODUCER = OLD_NAME.lower() + "."


def producer(source):
    return "omniview." + source[len(OLD_PRODUCER):] if isinstance(source, str) and source.startswith(OLD_PRODUCER) else source


# QA-010 (data_removal.py): the empty place of an event the owner removed. Only the archive knows this type.
REMOVED = "removed@1"
REMOVED_SOURCE = "omniview.companion"


def with_removed(old, new):
    """The newer catalog, plus the placeholder type when the archive uses it."""
    return dict(new, **{REMOVED: old[REMOVED]}) if REMOVED in old and REMOVED not in new else new


def kept_contract(old, new):
    """Every type of the older catalog is in the newer one with the same fields and producer."""
    for key, desc in old.items():
        if key == REMOVED and key not in new:
            continue
        other = new.get(key)
        if not isinstance(other, dict) or other.get("fields") != desc.get("fields") \
                or producer(other.get("source")) != producer(desc.get("source")):
            return False
    return True


def compile_catalog(catalog):
    require(isinstance(catalog,dict), "Catalog missing")
    specs = {}
    for key, desc in catalog.items():
        require(text(key,96) and re.fullmatch(r"[a-z][a-z0-9_.]*@[1-9]\d*",key,re.ASCII), "Typkennung")
        require(isinstance(desc,dict) and set(desc)=={"source","fields"}
                and text(desc["source"],80) and desc["source"], "Quelldefinition")
        fields = desc["fields"]
        require(isinstance(fields,list) and len(fields)<=64, "Feldliste")
        seen, spec = set(), []
        for field in fields:
            m = re.fullmatch(r"([A-Za-z][A-Za-z0-9_]*):([a-z]+)(\??)",field) if text(field,96) else None
            require(m and m[1] not in seen and m[2] in KINDS, "Feldvertrag")
            seen.add(m[1])
            spec.append((m[2], bool(m[3])))
        specs[key] = spec
    return specs


def scalar(kind, value, previous):
    if kind == "text":
        return text(value,8192)
    if kind == "bool":
        return type(value) is bool
    if kind == "number":
        return type(value) in (float,int) and abs(value)<=MAX_INT and math.isfinite(value)
    if kind == "int":
        return integer(value)
    return kind=="ref" and integer(value) and 1<=value<=previous


# R4-176: a part lies on the disk as part-NNNNNN.json.xz (a tenth of the size). The manifest keeps length and checksum
# of the content itself, so a packed and an unpacked archive have the same id.
PACKED = ".xz"
PART_LIMIT = 512 * 1024**2


def part_file(folder, name):
    """The stored file of a part. An interrupted packing can leave both; then the unpacked one counts."""
    path = Path(folder) / name
    return path if path.is_file() else path.with_name(name + PACKED)


def read_part(path):
    raw = sv.bounded(path)
    if Path(path).suffix != PACKED:
        return raw
    try:
        unpacker = lzma.LZMADecompressor()
        out = unpacker.decompress(raw, PART_LIMIT)
        require(unpacker.eof and not unpacker.unused_data, "Part checksum")
        return out
    except lzma.LZMAError as error:
        raise Invalid("Part checksum") from error


def write_part(folder, name, raw):
    """Writes a part packed and reads it back before it counts. Returns the path."""
    final = Path(folder) / (name + PACKED)
    temp = final.with_name(final.name + ".tmp")
    with open(temp, "wb") as handle:
        handle.write(lzma.compress(raw, preset=6))
        handle.flush()
        os.fsync(handle.fileno())
    require(lzma.decompress(temp.read_bytes()) == raw, "Part checksum")
    os.replace(temp, final)
    return final


class Rows:
    """Rows of the archive, read part by part on demand (PLAN block 3: an archive of several years does not fit
    into memory), with the live rows of the save file behind them. Read only; behaves like a list of rows."""
    CACHE = 24

    def __init__(self, parts=(), tail=(), limit=None):
        self.parts = list(parts)                         # (first index, count, path, sha256)
        self.firsts = [p[0] for p in self.parts]
        whole = self.parts[-1][0] + self.parts[-1][1] if self.parts else 0
        self.archived = whole if limit is None else limit
        self.tail = tail
        self.cache = {}

    def joined(self, limit, tail):
        """The first `limit` archived rows followed by `tail`."""
        return Rows(self.parts, tail, limit)

    def part(self, at):
        rows = self.cache.get(at)
        if rows is None:
            _, count, path, checksum = self.parts[at]
            try:
                raw = read_part(path)
                require(sha(raw) == checksum, "Part checksum")
            except (Invalid, OSError):
                import archive_copy             # R4-188: the second copy steps in and the archive heals
                raw = archive_copy.rescue_part(path, checksum)
                if raw is None:
                    raise
            rows = decode(raw)
            require(isinstance(rows, list) and len(rows) == count, "Teilinhalt")
            while len(self.cache) >= self.CACHE:
                self.cache.pop(next(iter(self.cache)))
            self.cache[at] = rows
        return rows

    def __len__(self):
        return self.archived + len(self.tail)

    def __getitem__(self, key):
        if isinstance(key, slice):
            start, stop, step = key.indices(len(self))
            if step == 1:
                return list(self.span(start, stop))
            return [self[i] for i in range(start, stop, step)]
        if key < 0:
            key += len(self)
        if not 0 <= key < len(self):
            raise IndexError("row")
        if key >= self.archived:
            return self.tail[key - self.archived]
        at = bisect_right(self.firsts, key) - 1
        return self.part(at)[key - self.firsts[at]]

    def span(self, start, stop):
        at = bisect_right(self.firsts, start) - 1 if start < self.archived else len(self.parts)
        while at < len(self.parts) and start < min(stop, self.archived):
            first, count = self.parts[at][:2]
            end = min(stop, self.archived, first + count)
            yield from self.part(at)[start - first:end - first]
            start, at = end, at + 1
        if start < stop:
            begin = start - self.archived
            yield from (self.tail if begin == 0 and stop >= len(self) else self.tail[begin:stop - self.archived])

    def __iter__(self):
        return self.span(0, len(self))

    def __eq__(self, other):
        return len(self) == len(other) and all(a == b for a, b in zip(self, other))

    def __reversed__(self):
        end = len(self)
        while end > 0:
            start = max(0, end - SEGMENT)
            yield from reversed(self[start:end])
            end = start


def validate(stream, catalog, rows, *, first_unverified=0):
    require(text(stream,120) and re.fullmatch(r"[a-zA-Z0-9_-]+",stream), "Streamkennung")
    require(len(rows)<=MAX_EVENTS, "Event limit")
    specs=compile_catalog(catalog)
    kinds={}  # context rows already looked up: position -> type
    def kind_at(ref):
        if ref not in kinds:
            kinds[ref]=rows[ref-1][0]
        return kinds[ref]
    later=rows.span(first_unverified,len(rows)) if isinstance(rows,Rows) else islice(rows,first_unverified,None)
    for previous,row in enumerate(later,first_unverified):
        require(isinstance(row,list) and len(row)>=4 and isinstance(row[0],str)
                and row[0] in specs, "Unknown row type")
        spec=specs[row[0]]
        require(len(row)==4+len(spec) and (row[1] is False or integer(row[1])), "Zeilenkopf")
        for ref,kind in ((row[2],"session.started@1"),(row[3],"identity.actor@1")):
            require(integer(ref) and 0<=ref<=previous and (ref==0 or kind_at(ref)==kind), "Kontextreferenz")
        for (kind,optional),value in zip(spec,row[4:]):
            if value is None:
                require(optional, "Required field missing")
            elif kind in ("refs","ints","texts"):
                require(isinstance(value,list) and len(value)<=512
                        and all(scalar(kind[:-1],v,previous) for v in value), "Listenfeld")
            else:
                require(scalar(kind,value,previous), "Invalid value or forward reference")


ARCHIVE_ROOT = journal_archive(BACKUPS)
CONTEXT = {"session.started@1", "identity.actor@1", "identity.observed@1"}


def parse_row(raw, specs):
    require(isinstance(raw,dict) and isinstance(raw.get(1),str) and raw[1] in specs, "Type missing")
    spec=specs[raw[1]]
    require(all(integer(k) and 1<=k<=4+len(spec) for k in raw), "Unknown field")
    row=[raw.get(k) for k in range(1,5+len(spec))]
    for col,(kind,_) in enumerate(spec,4):
        if kind in ("refs","ints","texts") and row[col] is not None:
            row[col]=array(row[col],512)
    return row


PACK_TAG = b"DRP1:"
ZIP_TAG = b"DRP2:"         # R4-171 step 32.4: the same text in compressed pieces "<length>:<packed length>:<Base64>"
SEGMENT_MAX = 256 * 1024 * 1024
NUMBER = re.compile(rb"-?\d+")


def expand_segment(raw):
    """DRP2 -> the DRP1 text."""
    out, pos, total = [PACK_TAG], len(ZIP_TAG), 0
    try:
        while pos < len(raw):
            size, packed, _ = raw[pos:pos+24].split(b":", 2)
            require(size.isdigit() and packed.isdigit(), "Invalid packed segment")
            pos += len(size) + len(packed) + 2
            size, packed = int(size), int(packed)
            total += size
            require(pos + packed <= len(raw) and total <= SEGMENT_MAX, "Invalid packed segment")
            z = zlib.decompressobj(-15)
            piece = z.decompress(base64.b64decode(raw[pos:pos+packed], validate=True), size + 1)
            require(z.eof and len(piece) == size, "Invalid packed segment")
            out.append(piece)
            pos += packed
    except (ValueError, zlib.error) as exc:
        raise ValueError("Invalid packed segment") from exc
    return b"".join(out)


def unpack_segment(text_value, specs, full=True, short=()):
    """short: types that may also be only a header with two values (journal_history version 5).
    P6.8: a full older segment stored as one string in the canonical row encoding
    (journal_offload.encode): n nil, f false, t true, d<%.17g>; number, s<len>:<bytes>, l<n>: list, | row end."""
    raw = text_value.encode("utf-8", "surrogateescape")
    if raw.startswith(ZIP_TAG):
        raw = expand_segment(raw)
    require(raw.startswith(PACK_TAG), "Invalid packed segment")

    def value(pos, depth):
        c = raw[pos:pos+1]
        if c in (b"n", b"f", b"t"):
            return {b"n": None, b"f": False, b"t": True}[c], pos+1
        if c == b"d":
            stop = raw.find(b";", pos+1)
            require(stop > pos, "Invalid packed segment")
            token = raw[pos+1:stop]
            return (int(token) if NUMBER.fullmatch(token) else float(token)), stop+1
        if c in (b"s", b"l"):
            colon = raw.find(b":", pos+1)
            require(colon > pos and raw[pos+1:colon].isdigit(), "Invalid packed segment")
            n = int(raw[pos+1:colon])
            if c == b"s":
                require(colon+1+n <= len(raw), "Invalid packed segment")
                return raw[colon+1:colon+1+n].decode("utf-8", "surrogateescape"), colon+1+n
            require(depth == 0 and n <= 512, "Invalid packed segment")
            items, p = [], colon+1
            for _ in range(n):
                item, p = value(p, 1)
                items.append(item)
            return items, p
        raise ValueError("Invalid packed segment")

    rows, pos = [], len(PACK_TAG)
    try:
        while pos < len(raw):
            row = []
            while raw[pos:pos+1] != b"|":
                require(pos < len(raw) and len(row) < 68, "Invalid packed segment")
                item, pos = value(pos, 0)
                row.append(item)
            pos += 1
            require(row and isinstance(row[0], str) and row[0] in specs and (len(row) == 4+len(specs[row[0]]) or len(row) == 6 and row[0] in short),
                    "Invalid packed segment")
            rows.append(row)
    except (ValueError, UnicodeDecodeError) as exc:
        raise ValueError("Invalid packed segment") from exc
    require(len(rows) == SEGMENT or not full, "Invalid packed segment")
    return rows


def parse_saved(data):
    """Journal table as stored: version 1, version 2 after P5.32 (rows 1..base live in the
    external archive, their context rows stay pinned in the file), or version 3 after P6.8
    (like 2, full older segments may be packed strings)."""
    require(isinstance(data,dict) and integer(data.get("version")) and data["version"] in (1,2,3), "Unknown journal version")
    keys={"version","stream","catalog","segments"} | ({"base","pinned"} if data["version"]>=2 else set())
    require(set(data)==keys, "Unknown journal version")
    require(isinstance(data["catalog"],dict), "Catalog missing")
    catalog={}
    for key,desc in data["catalog"].items():
        require(isinstance(desc,dict) and set(desc)=={"source","fields"}, "Feldvertrag")
        catalog[key]={"source":desc["source"],"fields":array(desc["fields"],64)}
    specs=compile_catalog(catalog)
    base=data.get("base",0)
    require(integer(base) and base>=0 and base%SEGMENT==0, "Auslagerungsgrenze")
    pinned={}
    for entry in (array(data["pinned"],MAX_EVENTS) if data["version"]>=2 else []):
        entry=array(entry,2)
        require(len(entry)==2 and integer(entry[0]) and 0<entry[0]<=base and entry[0] not in pinned, "Angeheftete Zeile")
        row=parse_row(entry[1],specs)
        require(row[0] in CONTEXT, "Angeheftete Zeile")
        pinned[entry[0]]=row
    segments=array(data["segments"],(MAX_EVENTS+SEGMENT-1)//SEGMENT)
    rows=[]
    for i,segment in enumerate(segments):
        if isinstance(segment,str):
            require(data["version"]==3 and i<len(segments)-1, "Invalid packed segment")
            rows.extend(unpack_segment(segment,specs))
            continue
        entries=array(segment,SEGMENT)
        require(len(entries)>0 and (i==len(segments)-1 or len(entries)==SEGMENT), "Gap between segments")
        rows.extend(parse_row(raw,specs) for raw in entries)
    return data["stream"],catalog,base,pinned,rows


def increments(stream, archive=None):
    folder = (Path(archive) if archive is not None else journal_archive(backup_folder())) / stream
    return sorted(p for p in folder.iterdir() if p.is_dir() and re.fullmatch(r"\d{6}",p.name)) if folder.is_dir() else []


def from_saved(data, archive=None, *, parsed=None, verified_prefix=None):
    """Complete journal rows. After an offload the archive supplies rows 1..base; it must cover them
    and agree with every pinned row, otherwise reading fails instead of silently missing history."""
    stream,catalog,base,pinned,rows=parse_saved(data) if parsed is None else parsed
    if base:
        if verified_prefix is None:
            parts=increments(stream,archive)
            require(parts, "The archive of the archived events is missing")
            verified_prefix=chain(parts,trust=True)
        _,prior_stream,prior_catalog,prior=verified_prefix
        require(prior_stream==stream and len(prior)>=base, "The archive does not cover all archived events")
        require(kept_contract(prior_catalog,catalog), "Field layout changed")
        require(all(packed(prior[seq-1])==packed(row) for seq,row in pinned.items()), "A kept event differs from the archive")
        rows=prior.joined(base,rows)
        catalog=with_removed(prior_catalog,catalog)
    validate(stream,catalog,rows,first_unverified=base)
    return stream,catalog,rows


def root_journal(roots, archive=None):
    db=roots.get("OmniViewDB")
    require(isinstance(db,dict) and "reloaded" in db, "Account journal missing")
    return from_saved(db["reloaded"], archive)


def safe_output(path):
    path=Path(path).resolve()
    # Protect active game trees, including targets reached via junction/symlink.
    parts=[s.casefold() for s in path.parts]
    require(not any(p.startswith("_") and p.endswith("_") and i+1<len(parts)
                    and parts[i+1] in ("wtf","interface") for i,p in enumerate(parts)), "Active game folder")
    require(path.parent.is_dir(), "Parent of the target folder missing")
    return path


def publish_new(dest, build):
    dest=safe_output(dest)
    require(not dest.exists(), "Ein neues Zielverzeichnis angeben")
    with tempfile.TemporaryDirectory(prefix=".omniview-",dir=dest.parent) as tmp:
        stage=Path(tmp)/"result"
        stage.mkdir()
        result=build(stage)
        require(not dest.exists(), "Ziel zwischenzeitlich belegt")
        stage.rename(dest)
        return result


CHECKED = "checked.json"     # beside the increments: what was verified completely, and when
FULL_CHECK_DAYS = 30


def stamps(folder):
    return [[p.name, p.stat().st_size, p.stat().st_mtime_ns] for p in sorted(folder.iterdir())]


def trusted(paths):
    """Increments verified completely within FULL_CHECK_DAYS whose files did not change since: folder -> id."""
    try:
        note=json.loads((paths[0].parent/CHECKED).read_text(encoding="utf-8"))
        if note.get("format")!=1 or not 0<=time.time()-note["at"]<FULL_CHECK_DAYS*86400:
            return {}
        return {p:note["increments"][p.name][0] for p in paths
                if p.name in note["increments"] and note["increments"][p.name][1]==stamps(p)}
    except (OSError,ValueError,KeyError,TypeError):
        return {}


def remember(paths, ids, known):
    """Only a speed-up: without this note everything is checked again."""
    target=paths[0].parent/CHECKED
    try:
        at=int(time.time())
        if known:
            at=json.loads(target.read_text(encoding="utf-8"))["at"]
        tmp=target.with_name(CHECKED+".tmp")
        tmp.write_text(json.dumps({"format":1,"at":at,"increments":{p.name:[ids[p],stamps(p)] for p in paths}}),encoding="utf-8")
        tmp.replace(target)
    except (OSError,ValueError,KeyError):
        pass


def chain(paths, *, verified_prefix=None, trust=False):
    """Check all supplied increments, optionally continuing an already checked prefix from this run.

    trust: increments of one stored archive that were checked completely before and did not change are not decoded
    again (their parts still have to match their checksum whenever they are read)."""
    require(paths, "Archive missing")
    paths=[Path(p) for p in paths]
    known=trusted(paths) if trust else {}
    ids={}
    parts, catalog, parent_id, stream, total = [], {}, None, None, 0
    if verified_prefix is not None:
        parent_id, stream, catalog, previous_rows = verified_prefix
        parts, total = list(previous_rows.parts), len(previous_rows)
    first_unverified = total
    for folder in paths:
        try:
            doc=decode(sv.bounded(folder/"manifest.json",16*1024*1024))
            require(isinstance(doc,dict) and set(doc)=={"id","manifest"}, "Manifeststruktur")
            require(doc["id"]==sha(packed(doc["manifest"])), "Manifest checksum")
        except (ValueError,OSError):
            import archive_copy
            doc=archive_copy.rescue_manifest(folder,parent_id)
            if doc is None:
                raise
        m,checksum=doc["manifest"],doc["id"]
        require(isinstance(m,dict) and set(m)=={"format","schema","rules","stream","catalog",
                "first","last","parent","parts"}, "Manifestfelder")
        require(all(integer(m[k]) and m[k]==1 for k in ("format","schema","rules")), "Archivversion")
        require(m["parent"]==parent_id and integer(m["first"]) and m["first"]==total+1,
                "Wrong predecessor or gap")
        require(integer(m["last"]) and total<=m["last"]<=MAX_EVENTS, "Sequenzende")
        require(stream is None or stream==m["stream"], "Streamwechsel")
        compile_catalog(m["catalog"])
        require(kept_contract(catalog,m["catalog"]), "Field layout changed")
        catalog,stream=m["catalog"],m["stream"]
        ids[folder]=checksum
        seen=known.get(folder)==checksum and first_unverified==total
        require(isinstance(m["parts"],list) and len(m["parts"])<=MAX_EVENTS//SEGMENT+1, "Teileverzeichnis")
        for i,part in enumerate(m["parts"],1):
            name=f"part-{i:06}.json"
            require(isinstance(part,dict) and set(part)=={"name","first","count","bytes","sha256"}
                    and part["name"]==name and integer(part["first"]) and part["first"]==total+1, "Teilreihenfolge")
            require(integer(part["count"]) and 1<=part["count"]<=SEGMENT
                    and total+part["count"]<=m["last"], "Teilanzahl")
            stored=part_file(folder,name)
            if not stored.is_file():
                import archive_copy
                archive_copy.rescue_part(stored,part["sha256"])
                stored=part_file(folder,name)
            size=stored.stat().st_size
            require(integer(part["bytes"]) and (stored.suffix==PACKED or size==part["bytes"]), "Part checksum")
            parts.append((total,part["count"],stored,part["sha256"]))
            total+=part["count"]
        require(total==m["last"], "Incomplete archive")
        if seen:
            first_unverified=total
        parent_id=checksum
    rows=Rows(parts)
    validate(stream,catalog,rows,first_unverified=first_unverified)  # reads every part not trusted, with its checksum
    if trust:
        remember(paths,ids,known)
    return parent_id,stream,catalog,rows


def export(source, dest, parents=(), stats=None):
    stream,catalog,rows=root_journal(sv.read(source, stats))
    start,parent_id=0,None
    if parents:
        parent_id,prior_stream,prior_catalog,prior=chain(parents)
        start=len(prior)
        require(prior_stream==stream and kept_contract(prior_catalog,catalog)
                and len(rows)>=start, "Incompatible predecessor")
        # Canonical representation distinguishes false, zero and missing values.
        require(all(packed(a)==packed(b) for a,b in zip(prior,rows)), "Different content for the same event")

    def build(stage):
        parts=[]
        for i,offset in enumerate(range(start,len(rows),SEGMENT),1):
            batch=rows[offset:offset+SEGMENT]
            raw=packed(batch)
            name=f"part-{i:06}.json"
            write_part(stage,name,raw)
            parts.append(dict(name=name,first=offset+1,count=len(batch),bytes=len(raw),sha256=sha(raw)))
        manifest=dict(format=1,schema=1,rules=1,stream=stream,catalog=catalog,
                      first=start+1,last=len(rows),parent=parent_id,parts=parts)
        checksum=sha(packed(manifest))
        (stage/"manifest.json").write_bytes(packed(dict(id=checksum,manifest=manifest)))
        chain([*parents,stage])
        return checksum
    return publish_new(dest,build)


def restore(archives, dest, base=None):
    aid,stream,catalog,rows=chain(archives)
    roots=sv.read(base) if base else {"OmniViewDB":{}}
    db=roots.get("OmniViewDB")
    require(isinstance(db,dict), "Account base missing")
    if "reloaded" in db:
        other_stream,other_catalog,other_rows=from_saved(db["reloaded"])
        require(other_stream==stream and kept_contract(other_catalog,catalog)
                and len(other_rows)<=len(rows) and all(packed(a)==packed(b) for a,b in zip(other_rows,rows)),
                "The target holds different or newer records")
    db["reloaded"]={"version":1,"stream":stream,"catalog":catalog,
                    "segments":[rows[i:i+SEGMENT] for i in range(0,len(rows),SEGMENT)]}

    def build(stage):
        output=stage/"OmniView.lua"
        sv.write(output,roots)
        restored=sv.read(output)
        check_stream,check_catalog,check_rows=root_journal(restored)
        require(stream==check_stream and check_catalog==catalog and len(check_rows)==len(rows)
                and all(packed(a)==packed(b) for a,b in zip(check_rows,rows)), "Restore-Inhalt")
        legacy={k:v for k,v in db.items() if k!="reloaded"}
        require({k:v for k,v in restored["OmniViewDB"].items() if k!="reloaded"}==legacy, "Altbestand")
        receipt=dict(archive=aid,stream=stream,confirmedThrough=len(rows),sha256=sha(sv.bounded(output)))
        (stage/"receipt.json").write_bytes(packed(receipt))
        return receipt
    return publish_new(dest,build)


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    commands=parser.add_subparsers(dest="cmd",required=True)
    exp=commands.add_parser("export")
    exp.add_argument("source",type=Path)
    exp.add_argument("destination",type=Path)
    exp.add_argument("--parent",action="append",default=[],type=Path)
    verify=commands.add_parser("verify")
    verify.add_argument("archives",nargs="+",type=Path)
    res=commands.add_parser("restore")
    res.add_argument("destination",type=Path)
    res.add_argument("archives",nargs="+",type=Path)
    res.add_argument("--base",type=Path)
    args=parser.parse_args()
    if args.cmd=="export":
        stats = {}
        archive_id = export(args.source,args.destination,args.parent,stats)
        size = stats["journal_bytes"]
        print("Archiv geprüft:", archive_id)
        print(f"Journal auf Platte: {size} Bytes")
        if size >= 32 * 1024**2:
            print("32-MiB-Pilotbudget erreicht. Hochvolumige Quellen ausgesetzt lassen.")
        elif size >= 16 * 1024**2:
            print("16-MiB-Warnschwelle erreicht. Geprüftes Archiv aufbewahren.")
    elif args.cmd=="verify":
        aid,_,_,rows=chain(args.archives)
        print(f"{aid}: {len(rows)} Ereignisse bestätigt")
    else:
        result=restore(args.archives,args.destination,args.base)
        print("Restore geprüft bis Sequenz",result["confirmedThrough"])


if __name__=="__main__":
    try:
        main()
    except (ValueError,OSError,RecursionError,OverflowError) as error:
        print("Abbruch:",error,file=sys.stderr)
        sys.exit(1)
