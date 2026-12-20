local _,ns=...
-- P6.2 Volume statistics: rows and bytes per data set type and local game day, plus played time per
-- day. Kept in OmniViewDB.journalStats beside the journal, so export sizes, the longest period that
-- fits a limit, the storage dashboard and the forecast need no re-serialization. Rows that are later
-- offloaded to the archive stay counted. Bytes are the size of the row in the save file
-- (one value per line, as the client writes it); they are an estimate until calibrated.
local S={VERSION=1,BATCH=400}
ns.JournalStats=S

local function day(at) return (date or os.date)("%Y-%m-%d",math.max(tonumber(at) or 0,86400)) end
S.day=day
-- Save-file size as the Windows client writes it (calibrated 11.12.2026 against a real file: 0.8 %):
-- one value per line with CRLF, strings quoted, floats in shortest round-trip form, trailing nils
-- dropped, and after the first gap in a row every value carries its index ("[10] = ").
local function number(v)
    if v==math.floor(v) and math.abs(v)<2^53 then return string.format("%.0f",v) end
    for digits=14,17 do
        local text=string.format("%."..digits.."g",v)
        if tonumber(text)==v then return text end
    end
    return string.format("%.17g",v)
end
local function size(v)
    local t=type(v)
    if v==nil then return 6 end
    if t=="string" then return #v+5 end
    if t=="boolean" then return v and 7 or 8 end
    if t=="number" then return #number(v)+3 end
    if t=="table" then
        local n=7
        for i=1,#v do n=n+size(v[i]) end
        return n
    end
    return 6
end
S.size=size

-- Bytes of one row: braces, type key, time, session, actor and the field slots of the schema.
function S.rowBytes(kind,at,session,actor,fields,names)
    local values={kind,at or false,session or 0,actor or 0}
    local last=4
    for i=1,#names do
        local v=fields[names[i]]
        values[4+i]=v
        if v~=nil then last=4+i end
    end
    local n,gap=7,false
    for i=1,last do
        local v=values[i]
        if v==nil then gap=true
        else n=n+size(v)+(gap and #("["..i.."] = ") or 0) end
    end
    return n
end

local function data()
    local db=OmniViewDB
    if type(db)~="table" then return nil end
    local d=db.journalStats
    local J=ns.ReloadedJournal
    local stream=J and J.store and J.store.data and J.store.data.stream
    if type(d)~="table" or d.version~=S.VERSION or (stream and d.stream~=stream) then
        d={version=S.VERSION,stream=stream,upto=0,since=nil,days={},last=nil}
        db.journalStats=d
    end
    return d
end
S.data=data

local function names(kind)
    local J=ns.ReloadedJournal
    local schema=J and J.store and J.store.schemas and J.store.schemas[kind]
    if not schema then return {} end
    local out={}
    for i,f in ipairs(schema.fields) do out[i]=f.name end
    return out
end
local nameCache={}

local function count(d,seq,kind,fields,at,session,actor)
    if seq<=d.upto then return end
    at=at or d.last
    d.upto=seq
    if not at then return end
    d.last=at
    local key=day(at)
    local bucket=d.days[key]
    if not bucket then bucket={types={},sessions={}}; d.days[key]=bucket end
    local base=ns.Catalog and ns.Catalog.kind(kind) or kind
    local t=bucket.types[base]
    if not t then t={0,0}; bucket.types[base]=t end
    nameCache[kind]=nameCache[kind] or names(kind)
    local bytes=S.rowBytes(kind,at,session,actor,fields,nameCache[kind])
    t[1]=t[1]+1
    t[2]=t[2]+bytes
    -- QA-134: the running session on its own, only in memory; the days above cannot tell it apart
    if session and session>0 then
        if S.running.id~=session then S.running={id=session,types={}} end
        local r=S.running.types[base]
        if not r then r={0,0}; S.running.types[base]=r end
        r[1],r[2]=r[1]+1,r[2]+bytes
    end
    if session and session>0 then
        local s=bucket.sessions[session]
        if not s then bucket.sessions[session]={at,at} else
            if at<s[1] then s[1]=at end
            if at>s[2] then s[2]=at end
        end
    end
end

-- Live: called by Runtime:Emit after each successful append.
function S.add(seq,kind,fields,at,session,actor)
    -- R4-174: while attach() still catches up, it also reaches this row. Counting it here moved `upto` past every
    -- row not counted yet, and they were left out for good (about 50,000 of them in the owner's merged journal).
    if S.ready==false then return end
    local d=data()
    if d then count(d,seq,kind,fields,at,session,actor) end
end

-- After the journal opened: count rows the statistics have not seen yet, a few hundred per frame.
function S.attach(store)
    local d=data()
    if not d or not store then return end
    -- R4-174: repairs statistics with such a gap, as long as every row they cover is still in the save file
    if d.since and d.since>store.base and d.upto-d.since>1000 then
        local counted=0
        for _,bucket in pairs(d.days) do for _,t in pairs(bucket.types) do counted=counted+t[1] end end
        if counted<(d.upto-d.since+1)*0.9 then d.days,d.upto,d.since,d.last={},store.base,nil,nil end
    end
    if d.upto<store.base then
        d.since=d.since or (store.base+1)
        d.upto=store.base
    end
    if not d.since then d.since=d.upto+1 end
    local timer=C_Timer and C_Timer.After
    local seq=d.upto
    local function step()
        local stop=math.min(store.size,seq+S.BATCH)
        for i=seq+1,stop do
            local row=store:Get(i)
            if row then count(d,i,row.type,row.fields,row.observedAt,row.session,row.actor) end
        end
        seq=stop
        if seq<store.size then
            if timer then timer(0,step) else step() end
        else
            S.ready=true
        end
    end
    S.ready=false
    step()
end

-- Queries -----------------------------------------------------------------------------------------
function S.days()
    local d=data()
    local out={}
    if d then for k in pairs(d.days) do out[#out+1]=k end end
    table.sort(out)
    return out
end

-- Totals for the days from..to (inclusive, "YYYY-MM-DD", nil = open); include(kind) selects types.
function S.total(include,from,to)
    local d=data()
    local rows,bytes=0,0
    if not d then return 0,0 end
    for key,bucket in pairs(d.days) do
        if (not from or key>=from) and (not to or key<=to) then
            for kind,t in pairs(bucket.types) do
                if not include or include(kind) then rows=rows+t[1]; bytes=bytes+t[2] end
            end
        end
    end
    return rows,bytes
end

-- The same for one session; nil when it is not the one counted in this run of the game.
S.running={types={}}
function S.sessionTotal(session,include)
    if S.running.id~=session then return nil end
    local rows,bytes=0,0
    for kind,t in pairs(S.running.types) do
        if not include or include(kind) then rows=rows+t[1]; bytes=bytes+t[2] end
    end
    return rows,bytes
end

function S.byKind(from,to)
    local d=data()
    local out={}
    if not d then return out end
    for key,bucket in pairs(d.days) do
        if (not from or key>=from) and (not to or key<=to) then
            for kind,t in pairs(bucket.types) do
                local o=out[kind] or {0,0}
                o[1]=o[1]+t[1]; o[2]=o[2]+t[2]
                out[kind]=o
            end
        end
    end
    return out
end

-- Played seconds per day from the first and last event of each session on that day.
function S.played(from,to)
    local d=data()
    local seconds=0
    if not d then return 0 end
    for key,bucket in pairs(d.days) do
        if (not from or key>=from) and (not to or key<=to) then
            for _,s in pairs(bucket.sessions) do seconds=seconds+(s[2]-s[1]) end
        end
    end
    return seconds
end

-- Earliest day such that the days from there up to `to` stay within limit bytes, using the real
-- per-day amounts. Returns the day (nil if not even `to` fits) and the bytes of that range.
function S.maxRange(include,limit,to)
    local list=S.days()
    local bytes,first=0,nil
    for i=#list,1,-1 do
        local key=list[i]
        if not to or key<=to then
            local _,b=S.total(include,key,key)
            if bytes+b>limit then break end
            bytes=bytes+b
            first=key
        end
    end
    return first,bytes
end
