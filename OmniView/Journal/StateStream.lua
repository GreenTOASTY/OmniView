local _,ns=...
-- R4-79 (owner 14.12.2026: "alle Daten aufzeichnen, die das Spiel hergibt"): the state counterpart of
-- EventStream. Some game state has no event of its own and can only be read by asking the client. Every
-- read-only, unprotected, unrestricted query of Blizzard's API documentation without required arguments
-- (or with one unit argument, asked for "player") is listed in Journal/ClientGetters.lua
-- (tools/client_getters.py). This file asks them in turn, a few per frame, and records state.raw whenever
-- an answer differs from the last one. Only functions that exist in this client are called, always
-- protected (pcall); protected functions are never in the list. Nothing is written or triggered.
local E,J=ns.Economy,ns.ReloadedJournal
local int,read=E.int,E.read
local S={}
ns.StateStream=S

assert(J:RegisterType("state.raw@1","omniview.events",{"name:text","values:texts?","n:int","reason:text"}))
-- R4-159: the built-in damage meter (C_DamageMeter.*) is its own source with the same fields
assert(J:RegisterType("combat.damagemeter@1","omniview.events",{"name:text","values:texts?","n:int","reason:text"}))
-- R4-171: the session answers as single amounts, only what changed (format: Journal/MeterFormat.lua)
assert(J:RegisterType("combat.damagemeter@2","omniview.events",{"name:text","base:ref?","seconds:text?","head:text?","keys:texts?","from:refs?","data:text?","order:text?","reason:text"}))
-- R4-171 step 32.2: every query has its topic (Journal/StateTopics.lua) and is written as that topic's type, single
-- answers and blocks alike. state.raw and state.block stay for queries without a topic and for older rows.
local Topics=ns.StateTopics
for kind in pairs(Topics.kinds) do assert(J:RegisterType(kind,"omniview.events",Topics.FIELDS)) end
local function rowType(name)
    if name:find("^C_DamageMeter%.") then return "combat.damagemeter@1" end
    return Topics.kindOf(name:match("^[^%[{(]+") or name) or "state.raw@1"
end
S.rowType=rowType
-- 16.12.2026 (owner: nothing recorded twice without need, nothing lost): answers are collected in blocks that
-- keep every distinct answer once, however many queries give it. names = queries without their argument,
-- dict = distinct answers (values joined by \31), data = rows "dt.q.a" separated by ";": dt = seconds since the
-- previous row (first row: since epoch), q = index into names, a = index into dict (0 = no values), then "f"
-- for a first answer or "e" for one asked by an event, then the argument as in state.raw, e.g. "0.3.7f[58]".
assert(J:RegisterType("state.block@1","omniview.events",{"epoch:int","count:int","names:texts","dict:texts","data:text","reason:text"}))

S.PER_FRAME=4        -- queries per frame while a pass runs
S.PASS_SECONDS=30    -- a new pass starts this long after the previous one began
S.MAX_TEXT=400       -- one text of the own name lists (census, outcomes)
S.MAX_ITEMS=60       -- a longer list is written in its own order with its size in front
S.UNITS={"player","target","pet"}   -- unit queries are asked for these (key "name(unit)" except player)
S.MAX_INDEX=200     -- R4-79: index queries ask 1, 2, … at most this far
S.EMPTY_STOP=3      -- … and stop after this many empty answers in a row
S.ACTION_SLOTS=120  -- action slots asked for action bar queries
-- 14.12.2026 (real session): tooltip answers carry a new running number (dataInstanceID) on every call, so
-- every spell book and bag tooltip counted as changed in every pass (7,000 of 16,000 rows in 16 minutes).
-- The number says nothing about the game and is left out of the stored answer.
S.NOISE={dataInstanceID=true}
S.FRAME_MS=1         -- 14.12.2026: at most this much time per frame, so a pass never causes a stutter
-- R4-175 (owner 19.12.2026, stutter at a colleague's fast computer): 1 ms is nothing at 30 frames per second, but
-- a seventh of every frame at 144. The time is a share of the running frame now, between these two limits.
S.FRAME_SHARE=0.04
S.FRAME_MIN=0.2
function S.budget(elapsed)
    if type(elapsed)~="number" or elapsed<=0 then return S.FRAME_MS end
    return math.max(S.FRAME_MIN,math.min(S.FRAME_MS,elapsed*1000*S.FRAME_SHARE))
end

local parts={}       -- R4-186: the two halves of a name are cut once; the function itself is looked up every time
local function resolve(name)
    local part=parts[name]
    if not part then
        part={name:match("^([%w_]+)%.([%w_]+)$")}
        parts[name]=part
    end
    local space,fn=part[1],part[2]
    local f
    if space then
        local t=rawget(_G,space)
        if type(t)=="table" then f=rawget(t,fn) end
    else
        f=rawget(_G,name)
    end
    return type(f)=="function" and f or nil
end
S.resolve=resolve

-- Interface objects (nameplates, UIParent) are no game state: only their kind is written.
local function objectType(v) return v.GetObjectType end
local function isObject(v)
    local ok,get=pcall(objectType,v)
    return ok and type(get)=="function"
end
local function scalar(v)
    if E.restricted and E.restricted(v) then return "<secret>" end
    local t=type(v)
    if t=="nil" then return "<nil>" end
    if t=="string" then return v end
    if t=="number" or t=="boolean" then return tostring(v) end
    return "<"..t..">"
end
-- Tables are written flat and sorted ("key=value", nested as "key.{sub=value}"), so equal content always gives
-- equal text. R4-79 (owner 16.12.2026, plan block 1): nothing is shortened any more. All levels and entries are
-- kept (before: 400 characters, 60 entries, two levels, so every tooltip line was lost); spread() below splits
-- what is too long for one stored text. Left out are only methods of mixin tables and running numbers (NOISE).
-- Lists without names keep their order, with their size in front when long.
S.MAX_DEPTH=12       -- guard against tables that contain themselves ("<table>")
local function colour(v)
    -- a colour object as #rrggbb (alpha behind it unless opaque): tooltips carry two per line
    local r,g,b,a,n=rawget(v,"r"),rawget(v,"g"),rawget(v,"b"),rawget(v,"a"),0
    if type(r)~="number" or type(g)~="number" or type(b)~="number" then return end
    for _,c in ipairs({r,g,b}) do if c<0 or c>1 then return end end
    for k,x in pairs(v) do if type(x)~="function" and k~="r" and k~="g" and k~="b" and k~="a" then return end end
    local function hex(c) return string.format("%02x",math.floor(c*255+0.5)) end
    return "#"..hex(r)..hex(g)..hex(b)..(type(a)=="number" and a>=0 and a<1 and hex(a) or "")
end
local function hidden(v) return E.restricted and E.restricted(v) or false end
local pause
local function keyOrder(a,b) return tostring(a)<tostring(b) end

-- Write fragments into bounded batches. Nested tables never need their own serialized copy.
local function add(out,text)
    local parts=out.parts
    parts[#parts+1]=text
    if #parts>=512 then
        local chunks=out.chunks
        chunks[#chunks+1]=table.concat(parts)
        for i=#parts,1,-1 do parts[i]=nil end
    end
end

local function writeFlat(v,depth,out,key)
    if pause then pause() end
    local text
    if type(v)~="table" then text=scalar(v)
    elseif not E.table(v) then text="<secret>"
    elseif isObject(v) then text="<object>"
    elseif depth>S.MAX_DEPTH then text="<table>" end
    if text then
        if key then add(out,key.."=") end
        add(out,text)
        return
    end
    -- Each invocation owns its scratch, including when a reader yields mid-answer.
    local keys=out.keys[depth]
    if not keys then keys={}; out.keys[depth]=keys end
    local count,hiddenValue=0,false
    for k,x in pairs(v) do
        local secretValue=hidden(x)
        hiddenValue=hiddenValue or secretValue
        if not S.NOISE[k] and (secretValue or type(x)~="function") then count=count+1; keys[count]=k end
    end
    local c=not hiddenValue and colour(v)
    if c then
        if key then add(out,key.."=") end
        add(out,c)
    else
        add(out,key and (key..".{") or "{")
        if count>S.MAX_ITEMS and #v==count then
            add(out,"n="..count)
            for i=1,count do
                add(out,",")
                writeFlat(v[i],depth+1,out)
            end
        else
            table.sort(keys,keyOrder)
            for i=1,count do
                if i>1 then add(out,",") end
                local k=keys[i]
                writeFlat(v[k],depth+1,out,tostring(k))
            end
        end
        add(out,"}")
    end
    for i=count,1,-1 do keys[i]=nil end
end

local function flat(v,depth)
    -- Most calls return primitives. Keep the existing cheap path for them.
    if type(v)~="table" then
        if pause then pause() end
        return scalar(v)
    end
    local out={parts={},chunks={},keys={}}
    writeFlat(v,depth or 1,out)
    if #out.chunks==0 then return table.concat(out.parts) end
    out.chunks[#out.chunks+1]=table.concat(out.parts)
    return table.concat(out.chunks)
end

-- Lists that belong to the interface files and are the same for every player (fonts, icons, templates): their
-- size and a fingerprint say everything the game state holds; the thousands of names are no recording.
S.ASSETS={GetFonts=true,["C_XMLUtil.GetTemplates"]=true,["C_Texture.GetAtlasElements"]=true,GetMacroIcons=true,
    GetMacroItemIcons=true,["C_UIColor.GetColors"]=true,["C_System.GetFrameStack"]=true,ConsoleGetAllCommands=true}
-- One stored text holds at most 8192 bytes. Longer values go on in further entries "\30<value>\30<rest>" behind
-- the normal ones; join() puts them together again (also tools/journal_source_views.py).
S.MAX_PART=8000
function S.spread(values)
    local long
    for i=1,#values do if #values[i]>S.MAX_PART then long=true; break end end
    if not long then return values end
    local out={}
    for i=1,#values do out[i]=values[i] end
    for i=1,#values do
        local text,pos=values[i],1
        if #text>S.MAX_PART then
            local prefix="\30"..i.."\30"
            while pos<=#text do
                local cut=math.min(pos+S.MAX_PART-1,#text)
                while cut>pos and (text:byte(cut+1) or 0)>=128 and text:byte(cut+1)<192 do cut=cut-1 end
                local part=text:sub(pos,cut)
                if pos==1 then out[i]=part else out[#out+1]=prefix..part end
                pos=cut+1
            end
        end
    end
    return out
end
function S.join(values)
    local last=values and values[#values]
    if type(last)~="string" or last:sub(1,1)~="\30" then return values end
    local out,parts={},{}
    for _,text in ipairs(values) do
        local i,rest=text:match("^\30(%d+)\30(.*)$")
        if i then
            i=tonumber(i)
            local target=parts[i]
            if not target then
                target={out[i] or ""}
                parts[i]=target
                out[i]=out[i] or ""
            end
            target[#target+1]=rest
        else
            out[#out+1]=text
        end
    end
    for i,fragments in pairs(parts) do out[i]=table.concat(fragments) end
    return out
end
S.flat=flat

-- 14.12.2026 (real session: 79,673 state rows, 9 MB in 44 minutes): the last answer of every query is kept
-- per character as a short fingerprint across sessions, so an unchanged answer is never written again; an
-- empty-like answer of a numbered query (nothing, false, 0, "", "none", {}) or the same answer as the number
-- before counts as empty and is not written either.
local last={}        -- name -> fingerprint of the last recorded answer (per character, kept in OmniViewDBChar)
local sameAs={}      -- fingerprints of large answers in the current journal segment only
local sameStore,sameSegment
S.SAME_MIN=200       -- answers shorter than this are cheaper written out
-- IDs met by the recording per kind (mode 7 and the id: sources of mode 13); declared before both use them
local seenId,idQueue,idCount={},{},0
local idHead,idNext,idTail=1,1,0     -- R4-175: first waiting ID and the query it goes on with
-- R4-79 (owner 16.12.2026: proof that everything is recorded): how each query ended this session, so a silent
-- one can be told from one that was never asked. 4 = a value, 3 = asked but empty, 2 = protected, 1 = error.
local outcome={}
local current        -- the list entry being asked (R4-107 brake)
local function ended(code)
    if current and (outcome[current] or 0)<code then outcome[current]=code end
end
function S.answered(name) return (outcome[name] or 0)>=3 end
local broken={}      -- old API that failed without arguments: skipped for the rest of the session
-- 14.12.2026: kept as ONE packed text in the character file ("name\31fingerprint\30…"), unpacked at session
-- start and packed again at logout. As a table every name and fingerprint was a constant of its own, and the
-- game loads at most 262,143 of them per file (thousands of seen IDs would have come close).
S.MEMORY_MAX=150000  -- entries kept; beyond this ID answers are not remembered (asked again next session)
-- R4-224 (22.12.2026): 82,000 names and fingerprints took 14 MB, seen by no measurement: once as packed text and once
-- as a table of texts. The packed text is let go once it is unpacked (a crash writes no file, so the old one stays on
-- the disk), a fingerprint is one number (length * 2^32 + hash) and "<query>{<ID>}" is kept as query -> ID -> number.
local BIG=4294967296
local function markText(key)
    if type(key)~="number" then return key end
    local n=math.floor(key/BIG)
    return string.format("%.0f:%.0f",n,key-n*BIG)
end
S.markText=markText
local byId=setmetatable({},{__mode="k"})     -- answers table -> query -> ID -> fingerprint
local ANSWERS={
    __index=function(t,name)
        local base,id=name:match("^([^{]+){(%d+)}$")
        local list=base and byId[t][base]
        return list and list[tonumber(id)] or nil
    end,
    __newindex=function(t,name,key)
        local base,id=name:match("^([^{]+){(%d+)}$")
        if not base then rawset(t,name,key); return end
        local list=byId[t][base]
        if not list then list={}; byId[t][base]=list end
        list[tonumber(id)]=key
    end,
}
local function answers()
    local t={}
    byId[t]={}
    return setmetatable(t,ANSWERS)
end
local memoryTable
local function memory()
    if type(OmniViewDBChar)~="table" then memoryTable=nil; return answers() end
    if memoryTable and S.packMemory then S.packMemory() end  -- a new session within the same login
    local build=tostring((select(2,read(GetBuildInfo))))
    local m=OmniViewDBChar.stateMemory
    local keys=answers()
    if type(m)=="table" and m.v==2 and m.build==build and type(m.packed)=="string" then
        for name,key in m.packed:gmatch("([^\31\30]+)\31([^\31\30]+)") do
            local n,h=key:match("^(%d+):(%d+)$")
            keys[name]=n and #n<=6 and tonumber(n)*BIG+tonumber(h) or key
        end
    end
    OmniViewDBChar.stateMemory={v=2,build=build}       -- packed again by packMemory
    memoryTable=keys
    return keys
end
S.memory=memory
function S.packMemory()
    local m=type(OmniViewDBChar)=="table" and OmniViewDBChar.stateMemory
    if type(m)~="table" or type(memoryTable)~="table" then return end
    local parts,n={},0
    for name,key in pairs(memoryTable) do n=n+1; parts[n]=name.."\31"..markText(key) end
    for base,list in pairs(byId[memoryTable]) do
        for id,key in pairs(list) do
            if n>=S.MEMORY_MAX then break end
            n=n+1; parts[n]=base..string.format("{%.0f}",id).."\31"..markText(key)
        end
    end
    m.packed=table.concat(parts,"\30")
    m.keys=nil
end
-- R4-175: the same numbers as before (they are stored), without a table per 64 bytes, and a long text pauses
-- between its parts like everything else in a pass. Short answers ("<nil>", "false", …) come from a list.
local byte=string.byte
local short,shortCount={},0
local function mark(text)
    local known=short[text]
    if known then return known end
    local h,n=5381,#text
    local i,stop=1,n-n%8
    while i<=stop do
        local a,b,c,d,e,f,g,k=byte(text,i,i+7)
        h=((((h*33+a)*33+b)*33+c)*33+d)%4294967296
        h=((((h*33+e)*33+f)*33+g)*33+k)%4294967296
        i=i+8
        if i%4096==1 and pause then pause() end
    end
    for j=stop+1,n do h=(h*33+byte(text,j))%4294967296 end
    local key=n<1000000 and n*BIG+h or n..":"..string.format("%.0f",h)
    if n<=32 then
        if shortCount>=4000 then short,shortCount={},0 end
        short[text]=key; shortCount=shortCount+1
    end
    return key
end
local function fingerprint(text) return markText(mark(text)) end
S.fingerprint=fingerprint
-- a second hash with other constants, only to confirm a "same:" reference
function S.fingerprint2(text)
    local h,n=0,#text
    local stop=n-n%4
    for i=1,stop,4 do
        local a,b,c,d=byte(text,i,i+3)
        h=(a+h*65599)%4294967296       -- sdbm (Lua 5.1 has no ~)
        h=(b+h*65599)%4294967296
        h=(c+h*65599)%4294967296
        h=(d+h*65599)%4294967296
        if i%4096==1 and pause then pause() end
    end
    for j=stop+1,n do h=(byte(text,j)+h*65599)%4294967296 end
    return h
end
-- 14.12.2026 (real session, 18,092 Lua errors): a protected value (secret) must not even be compared; it
-- counts as empty and is never recorded (no way around the protection).
local function emptyLike(v)
    if E.restricted and E.restricted(v) then return true end
    if v==nil or v==false or v==0 or v=="" or v=="none" then return true end
    if type(v)=="table" and not (E.restricted and E.restricted(v)) then return next(v)==nil end
    return false
end
-- Answer of f for the given arguments: ok, non-empty?, fingerprint, values as text, count.
-- 14.12.2026 (real session, stutter when turning): one entry can ask hundreds of times (spell book, bags,
-- action slots). Inside a pass every entry runs as a coroutine and pauses here once the frame's time is used,
-- so no single entry takes more than about FRAME_MS per frame.
local passCo,deadline,clockFn
S.clock=function() return (rawget(_G,"GetTime") or os.time)() end
function pause()
    if passCo and deadline and coroutine.running()==passCo and clockFn()>=deadline then
        coroutine.yield()
    end
end
if ns.MeterFormat then ns.MeterFormat.breathe=pause end
-- R4-175: a single question to the client cannot be interrupted. One that takes SLOW_MS or longer is counted under
-- its own name ("query:<name>" in economy.performance), so a stutter names its cause. From REST_MS on it is
-- asked again only after REST_SECONDS while its answer stays the same; a changed answer ends the rest.
S.SLOW_MS,S.REST_MS,S.REST_SECONDS=1,4,300
local slowAt,changedAt,slowOnce={},{},{}
-- 22.12.2026: what each query costs over a session (calls, time inside the client, whole time), so the next saving
-- starts at the dearest one instead of at a guess. One line in the diagnostic log (S.profile).
local costs={}
local function costOf(name)
    local c=costs[name]
    if not c then c={calls=0,client=0,all=0}; costs[name]=c end
    return c
end
function S.profile(top)
    local list,calls,client,all={},0,0,0
    for name,c in pairs(costs) do
        list[#list+1]=name; calls,client,all=calls+c.calls,client+c.client,all+c.all
    end
    table.sort(list,function(a,b) if costs[a].all~=costs[b].all then return costs[a].all>costs[b].all end return a<b end)
    local parts={}
    for i=1,math.min(#list,top or 25) do
        local c=costs[list[i]]
        parts[i]=string.format("%s %.0f/%.0f/%d",list[i],c.all,c.client,c.calls)
    end
    return string.format("queries passes=%d calls=%d ms=%.0f client=%.0f | %s",S.passes or 0,calls,all,client,table.concat(parts,", "))
end
local function timed(start)
    local now=E.read(debugprofilestop)
    if type(now)~="number" or not current then return end
    local ms=now-start
    local c=costOf(current)
    c.calls,c.client=c.calls+1,c.client+ms
    if ms>=S.SLOW_MS and E.tally then E.tally("query:"..current,math.floor(ms*1000)) end
    -- the game's memory cleaning can fall into any question: only one that is slow twice running rests
    if ms<S.REST_MS then slowOnce[current]=nil
    elseif slowOnce[current] then slowAt[current]=S.clock()
    else slowOnce[current]=true end
end
-- R4-186 (owner 19.12.2026: less computing time, "oberstes gebot, dass keine daten verloren gehen"): every query is
-- asked exactly as often as before. Most answers are one plain value that is the same as last time; for those the
-- fingerprint is compared at once, without the tables and texts a changed answer needs. out=nil then means "unchanged".
-- Lists and tooltips cost up to seventy times as much as a plain value, because they were turned into text only to
-- find that nothing changed. The last answer of a repeated query is kept as the client gave it, and the new one is
-- compared with it value by value. equal() says yes only when flat() would give the same text; whenever it cannot
-- know that (the client handed out the same table again and may have changed it inside, a protected value, the
-- depth limit, 0 and -0, tables with a metatable), it says no and the text is made and compared as before. As a
-- second safeguard every KEEP_CHECK-th answer takes the long way in any case.
S.KEEP_CHECK=20
S.KEEP_BYTES=1000000 -- text length of all kept answers together
S.KEEP_MAX=60000     -- … and of one
local kept,keptBytes={},0
local anchors={}     -- running numbers (see S.CLOCKS)
local function equal(a,b,depth)
    if E.restricted and (E.restricted(a) or E.restricted(b)) then return false end
    local t=type(a)
    if t~=type(b) then return false end
    if t~="table" then
        if a~=b then return false end
        return t=="nil" or t=="string" or t=="boolean" or t=="number" and (a~=0 or 1/a==1/b)
    end
    if depth>S.MAX_DEPTH or not E.table(a) or not E.table(b) or rawequal(a,b) or getmetatable(a)~=nil or getmetatable(b)~=nil then return false end
    pause()
    local count=0
    for k,x in pairs(b) do
        if not S.NOISE[k] then
            if E.restricted and E.restricted(x) then return false end
            if type(x)=="function" then
                if type(a[k])~="function" then return false end
            else
                count=count+1
                if not equal(a[k],x,depth+1) then return false end
            end
        end
    end
    for k,x in pairs(a) do
        if not S.NOISE[k] then
            if type(x)~="function" then count=count-1
            elseif type(b[k])~="function" then return false end
        end
    end
    return count==0
end
S.equal=function(a,b) return equal(a,b,1) end
local function keep(name,key,any,n,values,size)
    local old=kept[name]
    if old then keptBytes=keptBytes-old.size; kept[name]=nil end
    if size>S.KEEP_MAX or keptBytes+size>S.KEEP_BYTES then return end
    kept[name]={key=key,any=any,n=n,size=size,values=values,left=S.KEEP_CHECK}
    keptBytes=keptBytes+size
end
local function forget() kept,keptBytes,anchors={},0,{} end
-- The damage meter counts how often an answer stayed the same, and what is asked once per session never repeats.
local repeats={}
local function repeated(name)
    if not current then return false end
    local yes=repeats[current]
    if yes==nil then
        yes=not current:find("^C_DamageMeter%.")
        repeats[current]=yes
    end
    return yes and not name:find("{",1,true)
end
-- 22.12.2026 (owner: leave out what can be worked out exactly): some answers contain a clock that only runs on, e.g.
-- "fulfilled 8262 seconds ago" of every criterion of an achievement. Each look was a changed answer: 84,000 of 121,000
-- recorded changes in a day. Such a number is written as the moment it counts from or to: "\5u<moment>" is
-- time of the row - moment, "\5d<moment>" is moment - time of the row; U and D the same in thousandths. The readers
-- (Provider.lua, tools/journal_source_views.py) put the number of the client back. A number that stands still or
-- jumps is a change as before. Positions of the answer, or the name of a field inside a table.
S.CLOCKS={GetAchievementCriteriaInfo={[13]="u"},GetAchievementCriteriaInfoByID={[13]="u"},
    GetWorldPVPQueueStatus={[4]="D",[6]="U"},["C_LootHistory.GetLootHistoryTime"]={[1]="U"},
    ["C_PvP.GetAvailableBrawlInfo"]={field="timeLeftUntilNextChange",way="d"}}
local function moments(v,now,way)
    if way=="u" then return now-v,2 elseif way=="d" then return now+v,2
    elseif way=="U" then return now*1000-v,2500 end
    return now*1000+v,2500
end
-- the same answer as last time, its clocks only ran on (no text is put together for that)
local function onlyRan(before,values,n,rule)
    local now
    for i=1,n do
        local v,a=values[i],before.clocks[i]
        if a then
            now=now or int(read(time))
            if type(v)~="number" or v<=0 or not now or a.still or a.v==v and now-a.now>=3 then return false end
            local at,slack=moments(v,now,rule[i])
            if math.abs(at-a.at)>slack then return false end
        elseif not equal(before.values[i],v,1) then return false end
    end
    for i,a in pairs(before.clocks) do a.v,a.now=values[i],now end
    return true
end
local function moment(id,text,way,whole)
    local v=tonumber(text)
    local now=int(read(time))
    if not v or not now or v<=0 or v%1~=0 then anchors[id]=nil; return text end
    local at,slack=moments(v,now,way)
    local a=anchors[id]
    if not a then
        a={at=at}
        anchors[id]=a
        -- the first look of a session: a second more or less is the same moment as last time
        if whole and slack==2 then
            for _,d in ipairs({0,-1,1}) do if whole("\5"..way..string.format("%.0f",at+d)) then a.at=at+d; break end end
        end
    elseif a.v==v and now-a.now>=3 then a.still=true; return text
    elseif a.still and a.v==v then return text
    elseif math.abs(at-a.at)>slack then a.at,a.still=at,nil end
    a.v,a.now=v,now
    return "\5"..way..string.format("%.0f",a.at)
end
local function steady(name,rule,out)
    if rule.field then
        for i=1,#out do
            out[i]=out[i]:gsub("("..rule.field.."=)(%d+)",function(key,text) return key..moment(name,text,rule.way) end)
        end
        return
    end
    for i,way in pairs(rule) do
        if out[i] then
            local plain=out[i]
            out[i]=moment(name.."#"..i,plain,way,function(text)
                out[i]=text
                local same=last[name]==mark(table.concat(out,"\31"))
                out[i]=plain
                return same
            end)
        end
    end
end
-- The numbers of the client again, for a row of the time at.
function S.unclock(text,at)
    if type(text)~="string" or not text:find("\5",1,true) then return text end
    return (text:gsub("\5([udUD])(%d+)",function(way,m)
        m=tonumber(m)
        local scale=(way=="u" or way=="d") and 1 or 1000
        local v=(way=="u" or way=="U") and at*scale-m or m-at*scale
        return string.format("%.0f",math.max(0,v))
    end))
end
local function taken(name,start,ok,...)
    S.inCall=false
    if start then timed(start) end
    if not ok then ended(1); return false end
    local n=select("#",...)
    local again=repeated(name)
    local clock=current and S.CLOCKS[current]
    if n==1 and again and not clock then
        local v=...
        if E.restricted and E.restricted(v) then ended(2); return false end
        if type(v)~="table" then
            local key=mark(scalar(v))
            if last[name]==key then
                local any=not emptyLike(v)
                ended(any and 4 or 3)
                return true,any,key,nil,1
            end
        end
    end
    local values={...}
    if E.restricted then
        for i=1,n do if E.restricted(values[i]) then ended(2); return false end end
    end
    local before=again and kept[name]
    if before then before.left=before.left-1 end
    if before and before.left>0 and before.n==n and last[name]==before.key then
        local same=true
        if clock then same=before.clocks and onlyRan(before,values,n,clock) or false
        else for i=1,n do if not equal(before.values[i],values[i],1) then same=false; break end end end
        if same then
            ended(before.any and 4 or 3)
            return true,before.any,before.key,nil,n
        end
    end
    local any=false
    for i=1,n do if not emptyLike(values[i]) then any=true; break end end
    ended(any and 4 or 3)
    local out={}
    for i=1,n do out[i]=flat(values[i]) end
    if clock then steady(name,clock,out) end
    local text=table.concat(out,"\31")
    local key=mark(text)
    if again and not (clock and clock.field) then
        -- 22.12.2026: several plain values as well (before: only tables), so nothing is put together to see "unchanged"
        local tables=n>1
        if type(values[1])=="table" then tables=true end
        if tables or clock then keep(name,key,any,n,values,#text) end
        if clock and kept[name] then
            kept[name].clocks={}
            for i in pairs(clock) do kept[name].clocks[i]=anchors[name.."#"..i] end
        end
    end
    if current and S.ASSETS[current] then
        for i=1,n do if #out[i]>200 then out[i]="{bytes="..#out[i]..",fingerprint="..fingerprint(out[i]).."}" end end
    end
    return true,any,key,S.spread(out),n
end
local function answer(name,f,...)
    pause()
    local start=clockFn and clockFn()
    S.inCall=true
    return taken(name,start,pcall(f,...))
end
S.BLOCK_ROWS=1000    -- rows per state.block
S.BLOCK_SECONDS=300  -- a state.block is closed after this time
S.BLOCK_BYTES=60000  -- … or with this much distinct text
-- R4-170 (19.12.2026): the store takes at most 8192 bytes per text and 512 entries per list and refuses the whole
-- row otherwise. A block above either limit was lost with all its answers, so it is closed before it gets there.
S.BLOCK_DATA=8000
S.BLOCK_LIST=500
-- one open block per type (topic)
local blocks={}
local urgentAt          -- GetTime of the first answer waiting for a component that shows it
S.URGENT_SECONDS=2
local function flushOne(kind,reason)
    local b=blocks[kind]
    blocks[kind]=nil
    if not b or not J.active then return end
    local seq,problem=J:Emit(kind,{epoch=b.epoch,count=b.count,names=b.names,dict=b.dict,data=table.concat(b.rows,";"),reason=reason or "flush"},b.epoch)
    if not seq then
        -- a refused block: its answers are not in the journal, so they do not count as known
        for _,row in ipairs(b.rows) do
            local q,arg=row:match("^%d+%.(%d+)%.%d+[fe]?(.*)$")
            if q then last[b.names[tonumber(q)]..arg]=nil end
        end
    end
    return seq,problem
end
function S.flush(reason)
    local open={}
    for kind in pairs(blocks) do open[#open+1]=kind end
    table.sort(open)
    for _,kind in ipairs(open) do flushOne(kind,reason) end
    urgentAt=nil
end
-- Before each step: blocks with shown answers after a moment, so one round of a query with many arguments (every
-- add-on's load) is one row; quiet topics at the latest after BLOCK_SECONDS.
local function closeDue(now)
    if urgentAt and (now-urgentAt>=S.URGENT_SECONDS or now<urgentAt) then
        urgentAt=nil
        for kind,b in pairs(blocks) do if b.urgent then b.due=true end end
    elseif not urgentAt and not next(blocks) then return end
    local clock
    local open
    for kind,b in pairs(blocks) do
        clock=clock or int(read(time)) or 0
        if b.due or clock-b.epoch>=S.BLOCK_SECONDS then open=open or {}; open[#open+1]=kind end
    end
    if not open then return end
    table.sort(open)
    for _,kind in ipairs(open) do flushOne(kind,blocks[kind].due and "shown" or "time") end
end
S.closeDue=closeDue
-- R4-171: answers of the damage meter about a fight (combat.damagemeter@2). A change of amounts is written as that
-- change; when only the fight's clock has moved, one row per fight and METER_CLOCK seconds keeps the clock, because
-- every "per second" follows from it.
S.METER_CLOCK=20
local meter
local function meterReset() meter={seen={},rows={},content={},keys={},clock={}} end
meterReset()
local function sameClock(a,b)
    a,b=tonumber(a),tonumber(b)
    return a and b and math.abs(a-b)<=2e-6*math.abs(a) or false
end
-- true: the answer is recorded (or nothing in it is new); false: it has another shape and needs a full row
local writeMeter
function writeMeter(name,out,reason,last)
    local F=ns.MeterFormat
    local kind,id=name:match("^C_DamageMeter%.GetCombatSession%a-From(%a+)%[(%-?%d+),")
    local whole=kind and F and S.join(out)
    if not whole or #whole~=1 then return false end
    local function place() return math.floor((J.store and J.store.size or 0)/(ns.JournalStore and ns.JournalStore.SEGMENT or 2000)) end
    local segment=place()
    if meter.segment~=segment then meter.segment,meter.content,meter.keys,meter.rows=segment,{},{},{} end
    local row=meter.rows[name]
    local s=F.state(whole[1],row and row.state)
    if not s then return false end
    local content=fingerprint(s.content)..":"..S.fingerprint2(s.content)
    local now=int(read(time)) or 0
    local fight="clock:"..kind..id
    if last[name]==content then
        if not s.clock or sameClock(last[fight],s.clock) then return true end
        local clock=meter.clock[fight]
        if clock and now>=clock.at and now-clock.at<S.METER_CLOCK and reason~="stop" then
            clock.waiting={name,out}
            return true
        end
    end
    -- the same amounts as another answer (the game gives them for several kinds): a change of that row without values
    local base=row
    local other=meter.content[content]
    if other and not (row and row.content==content) then
        base=other
        s=F.state(whole[1],other.state)
    end
    if base and base.state.head~=s.head then base=nil end
    -- taking a long list apart may have paused for some frames: rows of another segment are no base
    if place()~=segment then return writeMeter(name,out,reason,last) end
    local f=F.fields(s,base and base.state,meter.keys)
    if not f then return false end
    f.name,f.base,f.reason=name,base and base.seq,reason
    local seq,problem=J:Emit("combat.damagemeter@2",f,now)
    if not seq then return problem=="recording-off" end
    for i,key in ipairs(f.keys or {}) do
        local kind=key:sub(1,1)
        if kind~=F.POINT and kind~=F.REST and not meter.keys[key] then meter.keys[key]={seq,i} end
    end
    row={seq=seq,state=s,content=content}
    meter.rows[name]=row
    meter.content[content]=row
    last[name]=content
    if s.clock then last[fight]=s.clock; meter.clock[fight]={at=now} end
    return true
end
-- the last clock of every fight, before the recording stops
local function meterStop(last)
    if not (J.active and J.inWorld) or J.loggingOut then return end
    for _,clock in pairs(meter.clock) do
        local w=clock.waiting
        clock.waiting=nil
        if w then pcall(writeMeter,w[1],w[2],"stop",last) end
    end
end
local FLAGS={first="f",change="",event="e"}
local function indexOf(b,list,map,text)
    local i=map[text]
    if not i then i=#list+1; list[i]=text; map[text]=i; b.bytes=b.bytes+#text end
    return i
end
-- A component shows this query: its answers are written after a moment from now on (URGENT_SECONDS).
S.live={}
function S.show(base)
    if S.live[base] then return end
    S.live[base]=true
    S.flush("shown")
end
-- false: the answer has to be written as a row of its own (state.raw)
local function collect(kind,name,out,n,reason)
    local flag=FLAGS[reason]
    local base,arg=name:match("^([^%[{(]+)([%[{(][^;%[%]{}()\30\31]*[%]})])$")
    if not base then base,arg=name,"" end
    if not flag or n~=#out or (arg=="" and name:find("[%[{(]")) then return false end
    local text=#out>0 and table.concat(out,"\31") or ""
    if #text>S.MAX_PART then return false end
    local now=int(read(time)) or 0
    local b=blocks[kind]
    if b then
        -- longest possible form of the next row: seconds, two list numbers, flag, argument, separators
        local full=b.count>=S.BLOCK_ROWS or b.bytes>=S.BLOCK_BYTES or b.size+#arg+32>S.BLOCK_DATA
            or #b.names>=S.BLOCK_LIST or #b.dict>=S.BLOCK_LIST
        if full or now-b.epoch>=S.BLOCK_SECONDS or now<b.last then flushOne(kind,full and "size" or "time"); b=nil end
    end
    if not b then
        b={epoch=now,last=now,count=0,bytes=0,size=0,names={},dict={},nameIndex={},dictIndex={},rows={}}
        blocks[kind]=b
    end
    if S.live[base] then b.urgent=true; urgentAt=urgentAt or read(GetTime) or 0 end
    local q=indexOf(b,b.names,b.nameIndex,base)
    local a=#out>0 and indexOf(b,b.dict,b.dictIndex,text) or 0
    b.count=b.count+1
    local row=(now-b.last).."."..q.."."..a..flag..arg
    b.rows[b.count]=row
    b.size=b.size+#row+1
    b.last=now
    S.observe("state.raw@1",{name=name,values=out}) -- a block row itself says nothing about its answers
    return true
end
local function write(name,key,out,n,reason,any)
    if last[name]==key or meter.seen[name]==key then return end
    -- R4-159 (owner 18.12.2026: locked intermediate states "bringen doch sowieso gar nichts"): a damage meter
    -- answer whose own total is locked during combat holds no numbers; the readable answer after combat has
    -- the same players and every number, so the locked one is not written (and does not count as last answer)
    if name:find("^C_DamageMeter%.GetCombatSession") and type(out[#out])=="string"
        and out[#out]:find("totalAmount=<secret>}$") then return end
    -- a numbered or ID query that was never answered stays unrecorded (empty action slots, bag slots, …)
    if last[name]==nil and not any and (name:find("[",1,true) or name:find("{",1,true)) then return end
    local first=last[name]==nil
    if n==1 and J.active and J.inWorld and not J.loggingOut and name:find("^C_DamageMeter%.GetCombatSession") then
        if writeMeter(name,out,first and "first" or reason or "change",last) then
            -- a moved clock alone is looked at again in the next pass
            local clock=meter.clock["clock:"..name:match("From(%a+)%[")..name:match("%[(%-?%d+),")]
            meter.seen[name]=not (clock and clock.waiting and clock.waiting[1]==name) and key or nil
            return
        end
    end
    -- R4-79 (25.12.2026): remembered only once it can be written; before, an answer given while nothing was recorded
    -- counted as known and never came again (C_Bank.FetchMaxNumBankTabs)
    if not (J.active and J.inWorld) or J.loggingOut then return end
    last[name]=key
    if current then changedAt[current]=S.clock() end
    reason=first and reason~="census" and "first" or (reason or "change")
    local rtype=rowType(name)
    if rtype~="combat.damagemeter@1" then
        local btype=rtype=="state.raw@1" and "state.block@1" or rtype
        if (not ns.Recording or ns.Recording.enabled(btype)) and collect(btype,name,out,n,reason) then return end
    end
    -- R4-159 (owner 18.12.2026: "so effizient wie möglich …, aber immer mit oberster priorität auf
    -- vollständigkeit"): a large answer that is exactly the current answer of another query (the built-in damage
    -- meter gives the same text for several meter types, 37 % of state.raw) is written as a reference
    -- "same:<other query>@<seq of its full row>" without values. A second, independent fingerprint guards against a mix-up.
    local text=#out>0 and table.concat(out,"\31") or ""
    if #text>=S.SAME_MIN then
        local check=S.fingerprint2(text)
        -- Older segments can never serve as the reference. Expire their fingerprints as soon as the writer advances.
        local seg=ns.JournalStore and ns.JournalStore.SEGMENT or 2000
        local store=J.store
        local segment=store and math.floor(store.size/seg)
        if sameStore~=store or sameSegment~=segment then sameAs,sameStore,sameSegment={},store,segment end
        local other=sameAs[key]
        if other and other.name~=name and rowType(other.name)==rtype and other.check==check and last[other.name]==key and other.seq and segment
            and math.floor((other.seq-1)/seg)==segment then
            J:Emit(rtype,{name=name,n=n,reason="same:"..other.name.."@"..other.seq},int(read(time)))
            return
        end
        local seq=J:Emit(rtype,{name=name,values=#out>0 and out or nil,n=n,reason=reason},int(read(time)))
        sameAs[key]={name=name,check=check,seq=seq}
        return
    end
    J:Emit(rtype,{name=name,values=#out>0 and out or nil,n=n,reason=reason},
        int(read(time)))
end
-- R4-159 (owner 18.12.2026, "zauber aufschlüsselung: ja"): the damage meter's breakdown by spell needs one
-- source (sourceGUID, or sourceCreatureID for a creature without one). The sources come from readable session
-- answers; a breakdown is asked again only when that session's total or its sources changed.
S.dm={}            -- "id:<session>,<type>" / "type:<sessionType>,<type>" -> {version, list of sources}
S.dmAsked={}       -- query name with source -> version it was asked for
S.dmListed={}      -- fight -> its duration in the game's list
S.dmDone={}        -- "<fight>,<type>" -> {duration, how often the answer stayed the same}
-- A finished fight does not change any more: after two equal answers at the same duration it is not asked again.
function S.dmFinished(name,id,kind)
    if name~="C_DamageMeter.GetCombatSessionFromID" then return false end
    local done=S.dmDone[tostring(id)..","..tostring(kind)]
    return done~=nil and done.times>=2 and S.dmListed[tostring(id)]==done.duration
end
local function noteFight(name,out)
    if name=="C_DamageMeter.GetAvailableCombatSessions" then
        local text=S.join(out)[1]
        for body in (type(text)=="string" and text or ""):gmatch("{(durationSeconds=[^{}]*)}") do
            local duration,id=body:match("^durationSeconds=([^,]*),.*sessionID=(%d+)$")
            if id then S.dmListed[id]=duration end
        end
        return
    end
    local id,kind=name:match("^C_DamageMeter%.GetCombatSessionFromID%[(%d+),(%d+)%]$")
    if not id or not S.dmListed[id] then return end
    local text=table.concat(out,"\31")
    if text:find("totalAmount=<secret>}",1,true) then return end
    local key,print=id..","..kind,fingerprint(text)
    local done=S.dmDone[key]
    if done and done.duration==S.dmListed[id] and done.print==print then done.times=done.times+1
    else S.dmDone[key]={duration=S.dmListed[id],print=print,times=1} end
end
function S.noteSources(name,out)
    if name:find("^C_DamageMeter%.") then noteFight(name,out) end
    local kind,a,b=name:match("^C_DamageMeter%.GetCombatSessionFrom(%a+)%[(%-?%d+),(%-?%d+)%]$")
    if not kind then return end
    local text=S.join(out)
    text=type(text)=="table" and text[1]
    if type(text)~="string" or text:find("totalAmount=<secret>}$") then return end
    local list=text:match("^{combatSources%.(%b{})")
    local sources={}
    if list then
        for entry in list:sub(2,-2):gmatch("%b{}") do
            local guid=entry:match("sourceGUID=([^,}]+)")
            local cid=entry:match("sourceCreatureID=(%d+)")
            if guid and guid~="<secret>" then sources[#sources+1]=guid
            elseif cid then sources[#sources+1]="c"..cid end
        end
    end
    local total=text:match("totalAmount=([^,}]+)}$") or "?"
    S.dm[(kind=="ID" and "id:" or "type:")..a..","..b]={version=total.."/"..#sources,sources=sources}
end
function S.dmSources(which,a,b)
    local e=S.dm[which..":"..tostring(a)..","..tostring(b)]
    return e and e.sources or {},e and e.version
end
-- Asks f with the given arguments; records a changed answer under name. Returns true for a non-empty answer.
local halted={}        -- entries the client refused this session
-- A protected value (secret) is never handed to a query: the client refuses such calls from add-ons.
local function secret(v)
    return (type(issecretvalue)=="function" and issecretvalue(v))
        or (type(canaccessvalue)=="function" and not canaccessvalue(v)) or false
end
S.secret=secret
local function askArgs(f,name,reason,...)
    if current and halted[current] then return false end
    for i=1,select("#",...) do if secret((select(i,...))) then return false end end
    local ok,any,key,out,n=answer(name,f,...)
    if not ok then return false end
    if out then S.noteSources(name,out) end
    write(name,key,out,n,reason,any)
    return any
end
local function askOne(f,name,unit,reason)
    if unit then return askArgs(f,name,reason,unit) end
    return askArgs(f,name,reason)
end
-- 1, 2, … until EMPTY_STOP answers in a row are empty or repeat the one before; extra arguments follow the index.
-- R4-150: with a limit (the count the game reported) exactly 1..limit, never past it; false = not asked.
local function askIndex(f,name,reason,limit,...)
    if limit==false then return end
    if limit then
        for i=1,math.min(limit,S.MAX_COUNT) do
            local at=name.."["..i.."]"
            local ok,any,key,out,n=answer(at,f,i,...)
            if ok then write(at,key,out,n,reason,any) end
        end
        return
    end
    local empty,previous=0,nil
    for i=1,S.MAX_INDEX do
        local at=name.."["..i.."]"
        local ok,any,key,out,n=answer(at,f,i,...)
        if ok and any and key~=previous then
            empty=0
            write(at,key,out,n,reason,any)
        else
            empty=empty+1
            if ok then write(at,key,out,n,reason,false) end
        end
        previous=ok and key or nil
        if empty>=S.EMPTY_STOP then return end
    end
end
local indexed={}     -- old API that answered only with an index: asked as an index query
-- R4-106: queries that crashed the game (found by the Companion in the game's crash report, add-on
-- OmniView_Safety). Never asked, in every session.
local crashed
function S.crashed()
    if crashed then return crashed end
    crashed={}
    -- R4-107: queries the client refused (ADDON_ACTION_FORBIDDEN) stay off for this character and build
    local own=type(OmniViewDBChar)=="table" and OmniViewDBChar.stateRefused
    local build=tostring((select(2,read(GetBuildInfo))))
    if type(own)=="table" and own.build==build and type(own.names)=="table" then
        for _,name in ipairs(own.names) do if type(name)=="string" then crashed[name]=true end end
    end
    if type(_G.OmniViewSafety)~="table" then
        local load=(C_AddOns and C_AddOns.LoadAddOn) or rawget(_G,"LoadAddOn")
        -- the list lies in the data add-on; older Companion versions wrote an add-on of its own
        if type(load)=="function" then
            pcall(load,"OmniView_History")
            if type(_G.OmniViewSafety)~="table" then pcall(load,"OmniView_Safety") end
        end
    end
    local d=_G.OmniViewSafety
    -- the time the data file was read: the Companion's heartbeat in it is compared with this moment
    S.safetyReadAt=(rawget(_G,"time") or os.time)()
    if type(d)=="table" and type(d.blocked)=="table" then
        for _,name in ipairs(d.blocked) do if type(name)=="string" then crashed[name]=true end end
    end
    return crashed
end
-- The last queries asked, for the diagnosis when the client refuses one of OmniView's calls.
local recent,recentAt={},0
local onceDone,everyAt={},{}
-- After S.FUSE refusals only queries go on that were already asked in this session without one (R4-145: an update
-- may lock some functions; the others keep recording, and the next session gets past the refused ones).
local proven={}
-- A query is not asked while the refusals stopped the stream or while its topic is switched off.
local function stopped(name)
    if S.fused and not proven[name] then return true end
    local R=ns.Recording
    return R~=nil and R.enabled~=nil and not R.enabled(rowType(name))
end
local function prove(entry)
    local name=entry and entry[1]
    if name and outcome[name] and not halted[name] then proven[name]=true end
end
-- R4-150 (18.12.2026, real crash at a guild member's: the guild bank log asked past its end). Every entry of
-- ClientGetters carries its proof (tools/client_getters.py). x = no proof yet: asked only in the experiment mode,
-- which needs the Companion's crash guard (it reads the game's crash report and puts the query on OmniView_Safety,
-- so the same query never crashes a second time). n = the count that bounds an index. ctx = asked only while
-- that window is open, the way Blizzard's own window asks.
S.MAX_COUNT=1000
S.context={}
S.exp=false
function S.guarded()
    S.crashed()
    local d=rawget(_G,"OmniViewSafety")
    return type(d)=="table" and d.guard==true
end
function S.experimental()
    return type(OmniViewDB)=="table" and OmniViewDB.experimental==true and S.guarded() or false
end
-- Switches the experiment mode; refuses without the Companion's guard. Returns the new state.
function S.setExperimental(on)
    if type(OmniViewDB)~="table" then return false end
    if on and not S.guarded() then return false end
    OmniViewDB.experimental=on and true or nil
    S.exp=S.experimental()
    return S.exp
end
-- Entries of the spell book (for queries by spell book index): end of the last skill line.
local function spellbookCount()
    local B=rawget(_G,"C_SpellBook")
    local lines=B and B.GetNumSpellBookSkillLines and tonumber(read(B.GetNumSpellBookSkillLines))
    if lines and B.GetSpellBookSkillLineInfo then
        local total=0
        for i=1,math.min(lines,64) do
            local info=read(B.GetSpellBookSkillLineInfo,i)
            if type(info)=="table" and tonumber(info.itemIndexOffset) and tonumber(info.numSpellBookItems) then
                total=math.max(total,info.itemIndexOffset+info.numSpellBookItems)
            end
        end
        return total
    end
    local tabs=tonumber(read(rawget(_G,"GetNumSpellTabs")))
    if not tabs then return false end
    local total=0
    for i=1,math.min(tabs,16) do
        local _,_,offset,count=read(rawget(_G,"GetSpellTabInfo"),i)
        if tonumber(offset) and tonumber(count) then total=math.max(total,offset+count) end
    end
    return total
end
-- The bound of an index: what the entry's count function reports for the arguments in front of the index.
-- nil = the entry has no count (its index from 1 is proven harmless), false = the count is not readable now.
-- R4-79 (25.12.2026): counts that stand inside another answer, not in a function of their own
local function purchase(field)
    return function(bag,slot)
        local info=E.table(read(C_Container and C_Container.GetContainerItemPurchaseInfo,bag,slot,false))
        return info and info[field] or 0
    end
end
S.COUNTERS={
    purchaseItems=purchase("itemCount"),purchaseCurrencies=purchase("currencyCount"),
    shortageItems=function(dungeon,shortage) return (select(5,read(rawget(_G,"GetLFGRoleShortageRewards"),dungeon,shortage))) or 0 end,
}
function S.limit(entry,...)
    local n=entry and entry.n
    if not n then return nil end
    if n=="spellbook" then return spellbookCount() end
    local f=S.COUNTERS[n] or resolve(n)
    if not f then return false end
    for i=1,select("#",...) do if secret((select(i,...))) then return false end end
    local ok,v=pcall(f,...)
    v=ok and not secret(v) and tonumber(v) or nil
    if not v then return false end
    return math.max(0,math.min(math.floor(v),S.MAX_COUNT))
end
function S.ask(entry,reason)
    local name,mode=entry[1],entry[2]
    if entry.x and not S.exp then return end
    if entry.ctx and not S.context[entry.ctx] then return end
    if stopped(name) or broken[name] or halted[name] or S.crashed()[name] then return end
    -- R4-79 (owner rule 14.12.2026): reset times and timers once per session, event entries only on their event
    if entry.once then
        if onceDone[name] then return end
        onceDone[name]=true
    end
    if entry.on and reason~="event" then return end
    -- R4-185: the player may have a topic asked less often (storage page)
    local R=ns.Recording
    local rate=reason~="event" and not entry.once and R and R.queryInterval and R.queryInterval(rowType(name)) or 0
    local every=math.max(entry.every or 0,rate)
    if every>0 then
        local t=S.clock()
        if everyAt[name] and t-everyAt[name]<every then return end
        everyAt[name]=t
    end
    local slow=reason~="event" and slowAt[name]
    if slow and (changedAt[name] or 0)<slow and S.clock()-slow<S.REST_SECONDS then return end
    current=name
    recentAt=recentAt%8+1
    recent[recentAt]=name
    local f=resolve(name)
    if not f then return end
    if mode==2 then
        if indexed[name] then return askIndex(f,name,reason,S.limit(entry)) end
        local ok=pcall(f)
        if not ok then
            -- with a count from 1 to the count; without, only where index 1.. is proven harmless (generator)
            if entry.n or pcall(f,1) then indexed[name]=true; return askIndex(f,name,reason,S.limit(entry)) end
            broken[name]=true; return
        end
        return askOne(f,name,nil,reason)
    end
    if mode==3 then return askIndex(f,name,reason,S.limit(entry)) end
    if mode==4 then
        for slot=1,S.ACTION_SLOTS do askArgs(f,name.."["..slot.."]",reason,slot) end
        return
    end
    if mode==5 then
        local slots=C_Container and C_Container.GetContainerNumSlots or rawget(_G,"GetContainerNumSlots")
        local bags=tonumber(rawget(_G,"NUM_BAG_SLOTS")) or 4
        for bag=0,math.min(bags,8) do
            local n=tonumber(read(slots,bag)) or 0
            for slot=1,math.min(n,64) do askArgs(f,name.."["..bag..","..slot.."]",reason,bag,slot) end
        end
        return
    end
    if mode==7 then return end
    if mode==8 then return S.askItems(f,name,reason,entry[3]) end
    if mode==10 then
        local map=C_Map and C_Map.GetBestMapForUnit and read(C_Map.GetBestMapForUnit,"player")
        if map then return askIndex(f,name,reason,S.limit(entry),map) end
        return
    end
    if mode==11 then
        for slot=1,19 do askArgs(f,name.."["..slot.."]",reason,slot) end
        return
    end
    if mode==12 then
        local level=read(UnitLevel,"player")
        if level then askArgs(f,name,reason,level) end
        return
    end
    if mode==9 then
        local enum=Enum and entry[3] and rawget(Enum,entry[3])
        if type(enum)~="table" then return end
        local values={}
        for _,v in pairs(enum) do if type(v)=="number" then values[#values+1]=v end end
        table.sort(values)
        for i=1,math.min(#values,64) do askArgs(f,name.."["..values[i].."]",reason,values[i]) end
        return
    end
    if mode==13 then return S.askMulti(f,name,reason,entry.args,entry) end
    if mode==6 then
        local bank=Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        return askIndex(f,name,reason,S.limit(entry),bank)
    end
    if mode~=1 then return askOne(f,name,nil,reason) end
    local as=entry[3]
    for _,unit in ipairs(S.UNITS) do
        local key=unit=="player" and name or name.."("..unit..")"
        -- R4-150: another unit only while it exists (Blizzard's frames never ask an absent unit)
        if unit~="player" and read(UnitExists,unit)~=true then
        elseif as=="guid" then
            local guid=read(UnitGUID,unit)
            if guid then askArgs(f,key,reason,guid) end
        elseif as=="location" then
            local L=rawget(_G,"PlayerLocation")
            local loc=type(L)=="table" and type(L.CreateFromUnit)=="function" and read(L.CreateFromUnit,L,unit)
            if loc and read(UnitExists,unit) then askArgs(f,key,reason,loc) end
        else
            askOne(f,key,unit,reason)
        end
    end
end
-- Mode 13 (14.12.2026): several arguments, every combination of their sources: the units player/target/pet,
-- an index 1, 2, … (until two answers in a row are empty), false/true, the bags 0..4, every seen ID of a kind
-- and every value of an enumeration. At most MULTI_MAX combinations per entry and pass.
S.MULTI_MAX=3000
local SLOT_NAMES={"HeadSlot","NeckSlot","ShoulderSlot","BackSlot","ChestSlot","ShirtSlot","TabardSlot","WristSlot",
    "HandsSlot","WaistSlot","LegsSlot","FeetSlot","Finger0Slot","Finger1Slot","Trinket0Slot","Trinket1Slot",
    "MainHandSlot","SecondaryHandSlot","RangedSlot","AmmoSlot","Bag0Slot","Bag1Slot","Bag2Slot","Bag3Slot"}
local ADDON_FIELDS={"Title","Version","Author","Notes","X-Website","X-Category","Category","X-License","X-Curse-Project-ID"}
-- settings that name the account, the server connection or the launcher stay out (private)
S.PRIVATE_CVAR="[Aa]ccount|[Pp]assword|[Ll]ogin|[Pp]ortal|[Rr]ealm|[Bb][Nn]et|[Bb]attle[Nn]et|[Ee]mail|[Tt]oken|"..
    "[Ll]astCharacter|[Ll]auncher|[Tt]elemetry|[Cc]lient[Ii][Dd]|[Uu]uid|[Ss]erver|[Aa]gent"
local function privateCvar(name)
    for p in S.PRIVATE_CVAR:gmatch("[^|]+") do if name:find(p) then return true end end
    return false
end
-- R4-175: the list of settings is 2,000 tables from the client. Its names are kept for CVAR_LIST_SECONDS.
S.CVAR_LIST_SECONDS=600
local cvarNames,cvarAt
local function cvars()
    if cvarNames and S.clock()-cvarAt<S.CVAR_LIST_SECONDS then return cvarNames end
    local out={}
    -- the client documents it without namespace (ConsoleGetAllCommands); 0.2.44 asked C_Console and got nothing
    local C=rawget(_G,"C_Console")
    local get=rawget(_G,"ConsoleGetAllCommands") or (C and C.GetAllCommands)
    local ok,all=false,nil
    if get then ok,all=pcall(get) end
    if not ok then all=nil end
    local cvarType=Enum and Enum.ConsoleCommandType and Enum.ConsoleCommandType.Cvar or 0
    for i,c in ipairs(type(all)=="table" and all or {}) do
        if i%64==0 then pause() end
        if type(c)=="table" and c.commandType==cvarType and type(c.command)=="string" and not privateCvar(c.command) then
            out[#out+1]=c.command
        end
    end
    table.sort(out)
    if #out>0 then cvarNames,cvarAt=out,S.clock() end
    return out
end
S.cvars=cvars
local function addons()
    local out={}
    local A=rawget(_G,"C_AddOns")
    local n=A and A.GetNumAddOns and tonumber(read(A.GetNumAddOns)) or 0
    for i=1,math.min(n,500) do
        local name=read(A.GetAddOnInfo,i)
        if type(name)=="string" then out[#out+1]=name end
    end
    return out
end
-- R4-79 (25.12.2026): arguments of old queries, taken from the calls of Blizzard's own interface (forever branch)
local function upTo(count)
    local out={}
    for i=1,math.min(tonumber(count) or 0,200) do out[i]=i end
    return out
end
local function global(name,...) return read(rawget(_G,name),...) end
S.LISTS={
    no=function() return {false} end,
    yes=function() return {true} end,
    assignment=function() return {"MAINTANK","MAINASSIST"} end,
    trainerFilter=function() return {"available","unavailable","used"} end,
    lfgRole=function() return {1,2,3} end,
    shortage=function() return {1,2,3} end,
    raidPlace=function() return upTo(40) end,
    quality=function() return upTo(5) end,
    trainerService=function() return upTo(global("GetNumTrainerServices")) end,
    archRace=function() return upTo(global("GetNumArchaeologyRaces")) end,
    -- the open loot window, only while the master looter hands out
    masterSlot=function()
        local method=C_PartyInfo and read(C_PartyInfo.GetLootMethod)
        local master=Enum and Enum.LootMethod and Enum.LootMethod.Masterlooter
        return method~=nil and method==master and upTo(global("GetNumLootItems")) or {}
    end,
    category=function()
        local out={}
        for i,id in ipairs(E.table(global("GetCategoryList")) or {}) do out[i]=id end
        return out
    end,
    invite=function() local id=global("GetNextPendingInviteConfirmation"); return {id} end,
    -- every outfit situation the game offers, as the table its own window hands over
    situation=function()
        local out={}
        for _,c in ipairs(E.table(C_TransmogOutfitInfo and read(C_TransmogOutfitInfo.GetUISituationCategoriesAndOptions)) or {}) do
            for _,g in ipairs(E.table(c.groupData) or {}) do
                for _,o in ipairs(E.table(g.optionData) or {}) do if type(o.option)=="table" then out[#out+1]=o.option end end
            end
        end
        return out
    end,
}
-- lists that follow from the arguments in front of them
S.FOLLOW={
    questSpell=function(quest)
        local out={}
        for _,id in ipairs(E.table(C_QuestInfoSystem and read(C_QuestInfoSystem.GetQuestRewardSpells,quest)) or {}) do
            if tonumber(id) and id>0 then out[#out+1]=id end
        end
        return out
    end,
}
-- an argument inside the recorded name; a table by its numbers
function S.argText(v)
    if type(v)~="table" then return tostring(v) end
    if v.situationID then
        return table.concat({tostring(v.situationID),tostring(v.specID),tostring(v.loadoutID),tostring(v.equipmentSetID)},".")
    end
    local out={}
    for i,x in ipairs(v) do out[i]=tostring(x) end
    return table.concat(out,"+")
end
local function values(spec)
    if S.LISTS[spec] then return S.LISTS[spec]() end
    if spec=="unit" then return S.UNITS end
    if spec=="month" then return {0} end
    if spec=="day" then local d={} for i=1,31 do d[i]=i end return d end
    if spec=="level" then return {read(UnitLevel,"player")} end
    if spec=="honorLevel" then return {read(rawget(_G,"UnitHonorLevel"),"player")} end
    if spec=="teamSize" then return {2,3,5} end
    if spec=="questType" then return {"required","reward","choice"} end
    if spec=="slotName" then return SLOT_NAMES end
    -- fixed places: an index ("index") would stop at the first empty ones
    local places=spec=="slot" and 23 or spec=="bagSlot" and 40 or spec=="guildSlot" and 98
        or spec=="guildTab" and math.min(tonumber(read(rawget(_G,"GetNumGuildBankTabs"))) or 0,8)
        or spec=="merchantItem" and math.min(tonumber(read(rawget(_G,"GetMerchantNumItems"))) or 0,200)
    if places then local d={} for i=1,places do d[i]=i end return d end
    if spec=="expansion" then
        local n=tonumber(read(rawget(_G,"GetNumExpansions"))) or 11
        local out={} for i=0,math.min(n,20)-1 do out[#out+1]=i end return out
    end
    if spec=="top" then return {10} end
    if spec=="chatType" then
        local out={}
        for k in pairs(type(rawget(_G,"ChatTypeInfo"))=="table" and ChatTypeInfo or {}) do out[#out+1]=k end
        table.sort(out)
        return out
    end
    if spec=="cvar" then return cvars() end
    if spec=="addon" then return addons() end
    if spec=="addonField" then return ADDON_FIELDS end
    if spec=="bool" then return {false,true} end
    if spec=="bag" then return {0,1,2,3,4} end
    local group=spec:match("^ids:(.+)$")     -- all seen IDs of a kind together, as one list
    if group then
        local ids={}
        for id in pairs(seenId[group] or {}) do ids[#ids+1]=id end
        table.sort(ids)
        for i=65,#ids do ids[i]=nil end
        return #ids>0 and {ids} or {}
    end
    local kind=spec:match("^id:(.+)$")
    if kind then
        local out={}
        for id in pairs(seenId[kind] or {}) do out[#out+1]=id end
        table.sort(out)
        return out
    end
    local enum=spec:match("^enum:(.+)$")
    enum=enum and Enum and rawget(Enum,enum)
    local out={}
    if type(enum)=="table" then
        for _,v in pairs(enum) do if type(v)=="number" then out[#out+1]=v end end
        table.sort(out)
    end
    return out
end
function S.askMulti(f,name,reason,specs,entry)
    if type(specs)~="table" or #specs==0 then return end
    local budget,args,n=S.MULTI_MAX,{},#specs
    local lists={}
    local bounded
    for i,spec in ipairs(specs) do
        if spec:find("^dmSource:") then lists[i]=false
        elseif S.FOLLOW[spec] then lists[i]=S.FOLLOW[spec]
        elseif spec~="index" then lists[i]=values(spec)
        elseif entry and entry.n and not bounded then bounded=i end
    end
    local function rec(i)
        if budget<=0 then return false end
        if i>n then
            budget=budget-1
            local parts={}
            for j=1,n do parts[j]=S.argText(args[j]) end
            local key=name.."["..table.concat(parts,",").."]"
            if n==2 then
                if reason~="event" and S.dmFinished(name,args[1],args[2]) then budget=budget+1; return true end
                return askArgs(f,key,reason,args[1],args[2])
            end
            if lists[3]==false then
                local cid=tostring(args[3]):match("^c(%d+)$")
                if cid then return askArgs(f,key,reason,args[1],args[2],nil,tonumber(cid)) end
            end
            if n==1 then return askArgs(f,key,reason,args[1]) end
            if n>=4 then return askArgs(f,key,reason,args[1],args[2],args[3],args[4]) end
            return askArgs(f,key,reason,args[1],args[2],args[3])
        end
        local any=false
        if i==bounded then
            -- R4-150: 1 .. the count for the arguments in front of the index, never past it
            local limit
            if i==1 then limit=S.limit(entry) elseif i==2 then limit=S.limit(entry,args[1]) else limit=S.limit(entry,args[1],args[2]) end
            for k=1,limit and math.min(limit,S.MAX_COUNT) or 0 do
                args[i]=k
                if rec(i+1) then any=true end
                if budget<=0 then break end
            end
        elseif lists[i]==false then
            -- R4-159: only sources of a readable session answer, and only while its version is new
            local which=specs[i]:match("^dmSource:(%a+)$")
            local sources,version=S.dmSources(which,args[1],args[2])
            for _,src in ipairs(sources) do
                if budget<=0 then break end
                args[i]=src
                local key=name.."["..tostring(args[1])..","..tostring(args[2])..","..src.."]"
                if S.dmAsked[key]~=version then
                    S.dmAsked[key]=version
                    if rec(i+1) then any=true end
                end
            end
        elseif specs[i]=="index" then
            local empty=0
            for k=1,S.MAX_INDEX do
                args[i]=k
                if rec(i+1) then any=true; empty=0 else empty=empty+1; if empty>=2 then break end end
                if budget<=0 then break end
            end
        else
            local list=lists[i]
            if type(list)=="function" then list=list(args[1]) end
            for _,v in ipairs(list) do
                args[i]=v
                if rec(i+1) then any=true end
                if budget<=0 then break end
            end
        end
        return any
    end
    rec(1)
end
-- Mode 8 (14.12.2026): every carried item "name[bag,slot]" and every equipped one "name[slot]", as item
-- location (or its GUID with "guid"). Empty places are not asked.
function S.askItems(f,name,reason,as)
    local L=rawget(_G,"ItemLocation")
    if type(L)~="table" then return end
    local exists=C_Item and C_Item.DoesItemExist
    local enum=as and as:match("^before:(.+)$")
    enum=enum and values("enum:"..enum)
    local function one(key,loc)
        if not loc or (exists and not read(exists,loc)) then return end
        if enum then
            for _,v in ipairs(enum) do askArgs(f,(key:gsub("%[","["..tostring(v)..",",1)),reason,v,loc) end
            return
        end
        if as=="guid" then
            loc=C_Item and C_Item.GetItemGUID and read(C_Item.GetItemGUID,loc)
            if not loc then return end
        end
        askArgs(f,key,reason,loc)
    end
    if type(L.CreateFromEquipmentSlot)=="function" then
        for slot=1,19 do one(name.."["..slot.."]",read(L.CreateFromEquipmentSlot,L,slot)) end
    end
    if type(L.CreateFromBagAndSlot)=="function" then
        local slots=C_Container and C_Container.GetContainerNumSlots or rawget(_G,"GetContainerNumSlots")
        local bags=tonumber(rawget(_G,"NUM_BAG_SLOTS")) or 4
        for bag=0,math.min(bags,8) do
            local n=tonumber(read(slots,bag)) or 0
            for slot=1,math.min(n,64) do one(name.."["..bag..","..slot.."]",read(L.CreateFromBagAndSlot,L,bag,slot)) end
        end
    end
end

-- R4-79 (owner 14.12.2026): queries about one thing by its ID (mode 7) are asked once per session for every
-- ID the recording meets: a field spell/item/quest/… of any journal row, or a value of an event or a state
-- answer whose documented name says it is such an ID.
local cursor,started,passStart=nil,false,nil
S.BUSY_US,S.MAX_YIELD=1500,30
S.ID_MAX=5000        -- IDs per session (a runaway guard, not a sampling limit)
S.ID_KIND_MAX=1500   -- … of one kind, so a long list (all appearance sets) leaves room for the others
local kindCount={}
S.ID_FIELDS={spell="spell",spellID="spell",spellId="spell",item="item",itemID="item",itemId="item",
    quest="quest",questID="quest",questId="quest",achievement="achievement",achievementID="achievement",
    currency="currency",currencyID="currency",currencyType="currency",map="map",uiMapID="map",mapID="map",
    faction="faction",factionID="faction",mount="mount",mountID="mount"}
local idQueries      -- kind -> list of {name,f}
local function idEntries(kind)
    if not idQueries then
        idQueries={}
        for _,e in ipairs(ns.ClientGetters or {}) do
            if e[2]==7 and e[3] then
                local list=idQueries[e[3]]
                if not list then list={}; idQueries[e[3]]=list end
                list[#list+1]=e[1]
            elseif e[2]==13 and type(e.args)=="table" then
                -- the IDs of these kinds are kept for the combinations of mode 13
                for _,a in ipairs(e.args) do
                    local k=type(a)=="string" and a:match("^id:(.+)$")
                    if k and not idQueries[k] then idQueries[k]={} end
                end
            end
        end
    end
    return idQueries[kind]
end
local function idOf(v)
    if type(v)=="string" then v=tonumber(v) or tonumber(v:match("item:(%d+)") or v:match("spell:(%d+)") or v:match("quest:(%d+)")) end
    if type(v)=="number" and v>0 and v<2^31 and v==math.floor(v) then return v end
end
function S.see(kind,value)
    local id=idOf(value)
    if not id or not idEntries(kind) or idCount>=S.ID_MAX then return end
    local seen=seenId[kind]
    if not seen then seen={}; seenId[kind]=seen end
    if seen[id] or (kindCount[kind] or 0)>=S.ID_KIND_MAX then return end
    seen[id]=true
    kindCount[kind]=(kindCount[kind] or 0)+1
    idCount=idCount+1
    idTail=idTail+1; idQueue[idTail]={kind,id}
end
-- Kind of ID a field name stands for: the known ones, or "<thing>ID" as the kind "thing" (recipeID, widgetID, …).
local kindCache={}
local function kindOf(name)
    if type(name)~="string" then return end
    local k=kindCache[name]
    if k==nil then
        k=S.ID_FIELDS[name] or name:match("^(%l%a-)I[Dd]$") or false
        kindCache[name]=k
    end
    return k or nil
end
S.kindOf=kindOf
-- A table value arrives as text "{widgetID=5,…}": its "<thing>ID=<number>" parts are IDs as well.
local function seeText(v)
    if type(v)~="string" or v:sub(1,1)~="{" then return end
    for field,id in v:gmatch("(%a+)=(%d+)") do
        local kind=kindOf(field)
        if kind then S.see(kind,id) end
    end
end
local function seeList(spec,values)
    if type(spec)~="table" or type(values)~="table" then return end
    for i=2,#spec do
        local name=spec[i]:match("^(.-):")
        local kind=kindOf(name)
        local v=values[i-1]
        if kind and v~=nil then S.see(kind,v) else seeText(v) end
    end
end
-- Called for every journal row (Runtime:Emit).
function S.observe(kind,f)
    if not started or type(f)~="table" then return end
    local CF=ns.ClientFields
    if kind=="event.raw@1" then
        seeList(CF and CF.events[f.event],f.args)
    elseif kind=="state.raw@1" or kind=="combat.damagemeter@1" or Topics.kinds[kind] then
        if type(f.data)=="string" then return end -- its answers were looked at one by one
        -- R4-171: the list of fights belongs here too. Since the damage meter has its own source (R4-159) only
        -- fights whose end was seen were asked about; older ones the game still lists were left out.
        local name=type(f.name)=="string" and f.name:gsub("[%[{(].*$","")
        seeList(CF and name and CF.calls[name],f.values)
    else
        for k,v in pairs(f) do
            local idKind=kindOf(k)
            if idKind then S.see(idKind,v) end
        end
    end
end
-- An error in one entry never stops the pass (14.12.2026: the same entry failed again in every frame, 18,092
-- errors in a minute). The entry is skipped for the rest of the session.
function S.safeAsk(entry,reason)
    local ok,err=pcall(S.ask,entry,reason)
    if ok then return end
    broken[entry[1]]=true
    S.failures=(S.failures or 0)+1
    if ns.Diag and S.failures<=5 then ns.Diag.warn("query","%s skipped for this session: %s",tostring(entry[1]),tostring(err)) end
end
-- Runs the paused entry on; false while it is still paused. An error skips the entry like safeAsk.
-- R4-123 (real crash 14.12.2026): a client crash inside the coroutine shows only this outer stack in the
-- game's crash report. The local `name` puts the query there, so the Companion's guard (tools/crash_guard.py,
-- name="...") can block it; without it the 0.2.46 crash named nothing.
-- R4-186: one coroutine asks one entry after the other (before: a new one for each of the 2,600 entries per pass).
local worker
local DONE={}
local function work(entry)
    while true do
        if entry.run then entry.run() else S.ask(entry) end
        entry=coroutine.yield(DONE)
    end
end
function S.resume(entry)
    local name=entry and entry[1]
    current=name
    if not passCo then
        worker=worker or coroutine.create(work)
        passCo=worker
    end
    local begin=clockFn and clockFn()
    local ok,err=coroutine.resume(passCo,entry)
    if begin and name then local c=costOf(name); c.all=c.all+clockFn()-begin end
    if ok and err~=DONE then return false end
    passCo=nil
    if not ok then
        worker=nil
        broken[entry[1]]=true
        S.failures=(S.failures or 0)+1
        if ns.Diag and S.failures<=5 then ns.Diag.warn("query","%s skipped for this session: %s",tostring(entry[1]),tostring(err)) end
    end
    return true
end
-- R4-175: an ID is asked up to 60 queries. They are spread like the rest (before: one whole ID per frame at least,
-- noticeable with a new installation, where every spell and item is new).
local function askIds(clock,begin)
    while idQueue[idHead] do
        local job=idQueue[idHead]
        local list=idEntries(job[1]) or {}
        while idNext<=#list do
            local name=list[idNext]
            idNext=idNext+1
            if not stopped(name) and not broken[name] and not halted[name] and not S.crashed()[name] then
                local f=resolve(name)
                current=name
                if f and not pcall(askArgs,f,name.."{"..job[2].."}",nil,job[2]) then broken[name]=true end
                if begin and clock()-begin>=(S.frameMs or S.FRAME_MS) and idNext<=#list then return end
            end
        end
        idQueue[idHead]=nil
        idHead,idNext=idHead+1,1
        if not idQueue[idHead] then idQueue,idHead,idTail={},1,0 end
        if begin and clock()-begin>=(S.frameMs or S.FRAME_MS) then return end
    end
end
S.askIds=function() askIds() end

-- One pass over the list, a few queries per frame. step() is called by the frame and by tests.
function S.step(count,now)
    local list=ns.ClientGetters
    if not started or type(list)~="table" or #list==0 then return end
    if S.censusDue and S.census then
        -- R4-186: the look at all 4,000 names once per session pauses like a query (before: in one piece)
        local clock=not count and type(debugprofilestop)=="function" and debugprofilestop
        if clock then
            clockFn=clock
            deadline=clock()+(S.frameMs or S.FRAME_MS)
            if not S.resume(S.CENSUS) then return end
            S.censusDue=false
            return
        end
        S.censusDue=false; pcall(S.census)
    end
    closeDue(now or (read(GetTime) or 0))
    if idQueue[idHead] then
        local clock=type(debugprofilestop)=="function" and debugprofilestop
        clockFn=clock
        askIds(clock,clock and clock())
        if idQueue[idHead] then return end
    end
    now=now or (read(GetTime) or 0)
    if not cursor then
        if passStart and now-passStart<S.PASS_SECONDS then return end
        cursor,passStart=1,now
        S.passes=(S.passes or 0)+1
        if S.passes==6 and ns.Diag then ns.Diag.info("query","%s",S.profile()) end
    end
    local clock=not count and type(debugprofilestop)=="function" and debugprofilestop
    local begin=clock and clock()
    clockFn,deadline=clock,begin and begin+(S.frameMs or S.FRAME_MS)
    if passCo then
        -- the entry paused in an earlier frame goes on
        if not S.resume(list[cursor]) then return end
        prove(list[cursor])
        cursor=cursor+1
    end
    for _=1,count or S.PER_FRAME do
        local entry=list[cursor]
        if not entry then cursor=nil; return true end
        if clock then
            if not S.resume(entry) then return end
        else
            S.safeAsk(entry)
        end
        prove(entry)
        cursor=cursor+1
        if begin and clock()-begin>=(S.frameMs or S.FRAME_MS) then break end
    end
    if cursor>#list then cursor=nil; return true end
end
-- R4-186: a step may take about one millisecond. One that took STEP_MS or longer is counted under what it was doing
-- ("step:<query>" in economy.performance), so a stutter that is no single question to the client has a name as well.
S.STEP_MS=8
function S.named()
    local clock=type(debugprofilestop)=="function" and debugprofilestop
    local begin=clock and clock()
    if S.censusDue then current="OmniView.census" end
    local done=S.step()
    local ms=begin and clock()-begin or 0
    if ms>=S.STEP_MS and E.tally then E.tally("step:"..(current or "rest"),math.floor(ms*1000)) end
    return done
end
function S.pass()
    if not started then return end
    cursor,passStart=1,nil
    local list=ns.ClientGetters or {}
    for i=1,#list do S.safeAsk(list[i]) end
    cursor=nil
end
function S.start()
    started=true
    cursor,passStart,passCo,worker=nil,nil,nil,nil
    forget()
    onceDone,everyAt={},{}
end
function S.stop() forget(); meterStop(last); S.flush("stop"); started=false end
S.reset=function()
    broken,indexed,seenId,idQueue,idCount,idQueries,crashed={},{},{},{},0,nil,nil
    idHead,idNext,idTail,slowAt,changedAt,cvarNames=1,1,0,{},{},nil
    kindCount={}
    outcome,current={},nil
    S.flush("reset")
    last=memory()
    for k in pairs(last) do last[k]=nil end
    if byId[last] then byId[last]={} end
    sameAs,sameStore,sameSegment={},nil,nil
    meterReset()
    S.dm,S.dmAsked,S.dmListed,S.dmDone={},{},{},{}
end
S.broken=function(name) return broken[name]==true end

-- Entries asked when their event comes (on=EVENT), e.g. the details of a loss of control.
-- R4-175: entries with again={events} rarely change and are asked every N seconds (every=N); one of their events
-- makes them due in the next pass, as before. The index is built once per list.
local byEvent,byEventOf
local function eventIndex()
    local list=ns.ClientGetters or {}
    if byEventOf~=list then
        byEvent,byEventOf={},list
        for _,entry in ipairs(list) do
            for _,event in ipairs(entry.again or {entry.on}) do
                local at=byEvent[event]
                if not at then at={}; byEvent[event]=at end
                at[#at+1]=entry
            end
        end
    end
    return byEvent
end
S.eventIndex=eventIndex
function S.onEvent(event)
    if not started then return end
    for _,entry in ipairs(eventIndex()[event] or {}) do
        if entry.on==event then S.safeAsk(entry,"event") else everyAt[entry[1]]=nil end
    end
end
if type(CreateFrame)=="function" then
    local frame=CreateFrame("Frame")
    if frame and frame.RegisterEvent then
        E.on("OMNIVIEW_SESSION_STARTED",function()
            for event in pairs(eventIndex()) do pcall(frame.RegisterEvent,frame,event) end
        end)
        frame:SetScript("OnEvent",function(_,event) if J.active and J.inWorld and not J.loggingOut then E.measure("state-trigger",S.onEvent,event) end end)
    end
    if frame and frame.SetScript then
        -- QA-054: in a frame that is already busy (a crowd of nameplates, a burst of events) the background
        -- pass waits. Nothing is left out, it only runs a little later; after MAX_YIELD frames it runs anyway.
        local yielded=0
        frame:SetScript("OnUpdate",function(_,elapsed)
            if not (J.active and J.inWorld) or J.loggingOut then return end
            local waiting=ns.CombatJournal and ns.CombatJournal.sightingQueue and ns.CombatJournal.sightingQueue()>0
            if yielded<S.MAX_YIELD and (waiting or E.frameLoad()>=S.BUSY_US) then yielded=yielded+1; return end
            yielded=0
            S.frameMs=S.budget(elapsed)
            E.measure("state-queries",S.named)
        end)
    end
end
-- R4-79 proof: which documented reads the client has at all. Once per build and character (unchanged answers
-- are not written again): the asked list (ClientGetters) and the reads without argument source (ClientCensus).
function S.census()
    local missing,present={},0
    local function check(name) pause(); if resolve(name) then present=present+1 else missing[#missing+1]=name end end
    for _,e in ipairs(ns.ClientGetters or {}) do check(e[1]) end
    local open={}
    for _,name in ipairs(ns.ClientCensus or {}) do pause(); if resolve(name) then open[#open+1]=name end end
    local values={tostring(present),tostring(#missing)}
    local function chunks(list)
        local part=""
        for _,name in ipairs(list) do
            if #part+#name+1>S.MAX_TEXT-10 then values[#values+1]=part; part="" end
            part=part=="" and name or part..","..name
        end
        if part~="" then values[#values+1]=part end
    end
    values[#values+1]="present-open:"..#open
    chunks(open)
    values[#values+1]="missing:"
    chunks(missing)
    local text=table.concat(values,"|")
    write("OmniView.census",mark(text),values,#values,"census",true)
end
S.CENSUS={"OmniView.census",run=S.census}
-- The queries without a value this session, by reason, as one state.raw row "OmniView.outcomes" at logout (only
-- when it differs from the last one). "idle" = nothing to ask about yet (no such ID, window or item seen).
S.OUTCOMES={"error","protected","empty"}
function S.outcomes()
    local lists={error={},protected={},empty={},idle={},halted={},experimental={}}
    for _,e in ipairs(ns.ClientGetters or {}) do
        local name=e[1]
        local code=outcome[name]
        if code~=4 and resolve(name) then
            local list=(halted[name] or S.crashed()[name]) and "halted" or (e.x and not S.exp) and "experimental"
                or S.OUTCOMES[code or 0] or (broken[name] and "error") or "idle"
            lists[list][#lists[list]+1]=name
        end
    end
    return lists
end
function S.recordOutcomes()
    if not started or not (J.active and next(outcome)) then return end
    local lists,values=S.outcomes(),{}
    for _,reason in ipairs({"error","protected","empty","idle","halted","experimental"}) do
        local part=reason..":"
        for _,name in ipairs(lists[reason]) do
            if #part+#name+1>S.MAX_TEXT-10 then values[#values+1]=part; part=reason..":" end
            part=part..(part:sub(-1)==":" and "" or ",")..name
        end
        values[#values+1]=part
    end
    local key=mark(table.concat(values,"|"))
    if last["OmniView.outcomes"]==key then return end
    local kind,now=rowType("OmniView.outcomes"),int(read(time))
    local build=tostring((select(2,read(GetBuildInfo))))
    -- Every reload changes a few of the 2,500 names; the whole list each time was the largest single source (52 kB
    -- a row). While the last whole list of this build is still in the journal, only the names that moved are
    -- written: reason "changes@<time of that row>", and "answered:" for those that left every list.
    local note=type(OmniViewDBChar)=="table" and OmniViewDBChar.stateOutcomes
    local row=type(note)=="table" and note.build==build and J.store and J.store:Get(note.seq)
    if row and row.type==kind and row.observedAt==note.at and row.fields.name=="OmniView.outcomes" and row.fields.reason=="census" then
        local was,is,moved,size={},{},{},0
        for _,text in ipairs(row.fields.values or {}) do
            local reason,list=text:match("^(%a+):(.*)$")
            for name in (list or ""):gmatch("[^,]+") do was[name]=reason end
        end
        local function add(reason,name)
            local at=moved[reason]; if not at then at={}; moved[reason]=at end
            at[#at+1]=name; size=size+#name+1
        end
        for reason,list in pairs(lists) do for _,name in ipairs(list) do is[name]=true; if was[name]~=reason then add(reason,name) end end end
        for name in pairs(was) do if not is[name] then add("answered",name) end end
        local whole=0
        for _,text in ipairs(values) do whole=whole+#text end
        if size*3<whole then
            local short={}
            for _,reason in ipairs({"answered","error","protected","empty","idle","halted","experimental"}) do
                local list=moved[reason] or {}
                table.sort(list)
                local part=reason..":"
                for i,name in ipairs(list) do
                    if #part+#name+1>S.MAX_TEXT-10 then short[#short+1]=part; part=reason..":" end
                    part=part..(part:sub(-1)==":" and "" or ",")..name
                    if i==#list then short[#short+1]=part end
                end
            end
            if J:Emit(kind,{name="OmniView.outcomes",values=short,n=#short,reason="changes@"..note.at},now) then last["OmniView.outcomes"]=key end
            return
        end
    end
    local seq=J:Emit(kind,{name="OmniView.outcomes",values=values,n=#values,reason="census"},now)
    if seq then
        last["OmniView.outcomes"]=key
        if type(OmniViewDBChar)=="table" then OmniViewDBChar.stateOutcomes={build=build,seq=seq,at=now} end
    end
end
-- Any topic switched on: the stream runs and asks only for those.
function S.wanted()
    local R=ns.Recording
    if not R or R.enabled("state.raw@1") or R.enabled("combat.damagemeter@1") then return true end
    for kind in pairs(Topics.kinds) do if R.enabled(kind) then return true end end
    return false
end
E.on("OMNIVIEW_SESSION_STARTED",function()
    outcome={}
    broken,indexed,seenId,idQueue,idCount,idQueries,crashed={},{},{},{},0,nil,nil
    idHead,idNext,idTail,slowAt,changedAt,cvarNames=1,1,0,{},{},nil
    kindCount={}
    halted,current,S.fused,S.refusals={},nil,nil,0
    for name in pairs(proven) do proven[name]=nil end
    S.context={}
    S.exp=S.experimental()
    last=memory()
    meterReset()
    S.dmListed,S.dmDone={},{}
    S.censusDue=true
    if S.wanted() then S.start() else S.stop() end
end)
-- R4-150: in the experiment mode the queries without proof that answered this session are kept as evidence
-- (OmniViewDB.evidence, one packed text per build). tools/client_evidence.py takes them into the next version.
-- A session that crashes writes nothing; the Companion's guard names the query from the crash report instead.
function S.recordEvidence()
    if not S.exp or type(OmniViewDB)~="table" then return end
    local build=tostring((select(2,read(GetBuildInfo))))
    local ev=OmniViewDB.evidence
    if type(ev)~="table" or ev.v~=1 or ev.build~=build then ev={v=1,build=build,packed=""}; OmniViewDB.evidence=ev end
    local seen={}
    for name in (type(ev.packed)=="string" and ev.packed or ""):gmatch("[^\30]+") do seen[name]=true end
    local list={}
    for name in pairs(seen) do list[#list+1]=name end
    for _,e in ipairs(ns.ClientGetters or {}) do
        local name=e[1]
        -- without arguments an empty answer proves the call; with arguments it needs a value
        local need=(e[2]==0 or e[2]==2) and 3 or 4
        if e.x and not seen[name] and (outcome[name] or 0)>=need and not broken[name] and not halted[name] then
            seen[name]=true; list[#list+1]=name
        end
    end
    table.sort(list)
    ev.packed=table.concat(list,"\30")
end
E.on("PLAYER_LOGOUT",function() if ns.Diag and (S.passes or 0)>0 then ns.Diag.info("query","%s",S.profile()) end; S.flush("logout"); pcall(S.recordOutcomes); pcall(S.recordEvidence); S.stop(); pcall(S.packMemory) end)
-- R4-150: the guild bank is read only while it is open, its log only after the game reported it, each up to
-- the count it reports (like Blizzard's guild bank window). On opening, the log of every tab and the money log
-- are requested once per visit, as the window does when its log tab is clicked.
S.GUILD_TABS=8
local function askContext(ctx)
    if not started then return end
    for _,entry in ipairs(ns.ClientGetters or {}) do
        if entry.ctx==ctx then S.safeAsk(entry,"event") end
    end
end
S.askContext=askContext
local function guildBank(open)
    S.context.guildbank=open or nil
    S.context.guildlog=nil
    if not open then return end
    local query=rawget(_G,"QueryGuildBankLog")
    local tabs=tonumber(read(rawget(_G,"GetNumGuildBankTabs"))) or 0
    if type(query)=="function" then
        for tab=1,math.min(tabs,S.GUILD_TABS) do pcall(query,tab) end
        local max=tonumber(rawget(_G,"MAX_GUILDBANK_TABS"))
        if max and max>=tabs then pcall(query,max+1) end   -- the money log, as Blizzard's window asks it
    end
end
S.guildBank=guildBank
E.on("GUILDBANKFRAME_OPENED",function() guildBank(true) end)
E.on("GUILDBANKFRAME_CLOSED",function() guildBank(false) end)
local function banker(kind)
    local types=Enum and Enum.PlayerInteractionType
    return types and types.GuildBanker~=nil and kind==types.GuildBanker
end
E.on("PLAYER_INTERACTION_MANAGER_FRAME_SHOW",function(kind) if banker(kind) and not S.context.guildbank then guildBank(true) end end)
E.on("PLAYER_INTERACTION_MANAGER_FRAME_HIDE",function(kind) if banker(kind) then guildBank(false) end end)
E.on("GUILDBANKLOG_UPDATE",function()
    if not S.context.guildbank then return end
    S.context.guildlog=true
    askContext("guildlog")
end)
E.on("GUILDBANKBAGSLOTS_CHANGED",function() if S.context.guildbank then askContext("guildbank") end end)
for _,e in ipairs({"PLAYER_LEAVING_WORLD","LOADING_SCREEN_ENABLED"}) do E.on(e,function() meterStop(last); S.flush("leaving-world") end) end
-- 14.12.2026: ADDON_ACTION_FORBIDDEN only names the refused C function ("resume()" inside a coroutine). The
-- warning keeps what ran just before: the last queries here and the last event registration.
-- R4-107 (14.12.2026, real session: a refused query was asked again and again, error sounds without end and
-- the game unusable): the entry being asked and every entry named like the refused function are halted at
-- once and remembered for this character and build; after S.FUSE refusals no state query runs this session.
S.FUSE=3
S.refusals=0
function S.refused(fn)
    S.refusals=S.refusals+1
    local names={}
    -- the entry being asked only when the refusal came from inside its call (not e.g. an event registration)
    if current and S.inCall then names[#names+1]=current end
    local bare=type(fn)=="string" and fn:match("^([%w_%.:]+)%(") or (type(fn)=="string" and fn:match("^[%w_%.]+$") and fn)
    if bare then
        bare=bare:gsub(":",".")
        for _,e in ipairs(ns.ClientGetters or {}) do
            local n=e[1]
            if n==bare or n:sub(-#bare-1)=="."..bare then names[#names+1]=n end
        end
    end
    if type(OmniViewDBChar)=="table" then
        local build=tostring((select(2,read(GetBuildInfo))))
        local own=OmniViewDBChar.stateRefused
        if type(own)~="table" or own.build~=build or type(own.names)~="table" then
            own={build=build,names={}}; OmniViewDBChar.stateRefused=own
        end
        local seen={}; for _,n in ipairs(own.names) do seen[n]=true end
        for _,n in ipairs(names) do if not seen[n] then seen[n]=true; own.names[#own.names+1]=n end end
    end
    for _,n in ipairs(names) do halted[n]=true end
    if S.refusals>=S.FUSE then S.fused=true end
    return names
end
E.on("ADDON_ACTION_BLOCKED",function(addon,fn)
    if addon=="OmniView" and ns.Diag and ns.Diag.protectedCall then ns.Diag.protectedCall("ADDON_ACTION_BLOCKED",fn) end
end)
E.on("ADDON_ACTION_FORBIDDEN",function(addon,fn)
    if addon~="OmniView" then return end
    if ns.Diag and ns.Diag.protectedCall then ns.Diag.protectedCall("ADDON_ACTION_FORBIDDEN",fn) end
    if not S.inCall and ns.EventStream then ns.EventStream.refuse() end
    local halt=S.refused(fn)
    if not ns.Diag then return end
    local names={}
    for i=0,7 do
        local name=recent[(recentAt-i-1)%8+1]
        if name then names[#names+1]=name end
    end
    ns.Diag.warn("forbidden","%s refused; last queries: %s; events: %s; halted: %s%s",tostring(fn),
        table.concat(names,", "),tostring(ns.EventStream and ns.EventStream.lastStep),table.concat(halt,", "),
        S.fused and "; only queries that worked before go on in this session" or "")
end)
