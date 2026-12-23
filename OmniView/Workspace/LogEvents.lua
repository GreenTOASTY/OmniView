local _,ns=...
-- Private files from completed sessions only. One event per original line, no deduplication.
local E={WARN=4*1024*1024}
ns.LogEvents=E
E.PACKED=2 -- the Companion checks this marker before writing the shared volumes
E.COLUMNS=1 -- and this one (R4-188) before writing their events by kind and field; both forms are read

local function load(name,key)
    if type(_G[key])=="table" then return _G[key] end
    if type(InCombatLockdown)=="function" and InCombatLockdown() then return nil,"combat" end
    local fn=(C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
    if type(fn)=="function" then pcall(fn,name) end
    if type(_G[key])=="table" then return _G[key] end
    return nil,"absent"
end

-- The prepared days, then the running log (R4-226): {day=…, live=true} with its newest events.
function E.days()
    local d,why=load("OmniView_CombatLog","OmniViewCombatLog")
    local days=d and type(d.days)=="table" and d.days or nil
    local live=ns.LiveLog and ns.LiveLog.packet()
    if live and type(live.days)=="table" and next(live.days) then
        local out={}
        for _,info in ipairs(days or {}) do out[#out+1]=info end
        for day,blocks in pairs(live.days) do
            if type(day)=="string" and day:match("^%d%d%d%d%d%d%d%d$") and type(blocks)=="table" then
                local count=0
                for _,block in ipairs(blocks) do count=count+(tonumber(block[6]) or 0) end
                out[#out+1]={day=day,count=count,bytes=0,live=true}
            end
        end
        return out,why
    end
    if days then return days end
    return {},why or "absent"
end
-- A block of the prepared files the running log holds as well (its log was packed meanwhile).
local function repeated(block)
    local live=ns.LiveLog and ns.LiveLog.packet()
    if not live or block[1]~=live.log then return false end
    local first=math.huge
    for _,blocks in pairs(live.days or {}) do for _,b in ipairs(blocks) do first=math.min(first,b[2]) end end
    return block[2]>=first
end

function E.open(info,confirmed)
    if type(info)~="table" or type(info.day)~="string" or not info.day:match("^%d%d%d%d%d%d%d%d$") then return nil,"absent" end
    if info.live then
        local live=ns.LiveLog and ns.LiveLog.packet()
        local blocks=live and live.days and live.days[info.day]
        if type(blocks)=="table" then return blocks end
        return nil,"absent"
    end
    local key="OmniViewLog"..info.day
    if not _G[key] and not confirmed and info.bytes>=E.WARN then return nil,"confirm" end
    local d,why
    if type(info.bank)=="number" then
        local pack
        pack,why=load("OmniView_Log_Packed"..info.bank,"OmniViewPackedCombatLog"..info.bank)
        if pack and pack.bank==info.bank and type(pack.days)=="table" then d=pack.days[info.day] end
    else d,why=load("OmniView_Log_"..info.day,key) end
    if not d then return nil,why or "invalid" end
    if d.token~=info.token or type(d.blocks)~="table" then return nil,"invalid" end
    if type(d.words)=="table" and not d.linked then
        d.linked=true
        for _,b in ipairs(d.blocks) do b.words=d.words[b[1]] end
    end
    return d.blocks
end

-- Original bytes including quotes, line endings and fractional digits. Indices use one, two
-- or four printable bytes. Decode a block at a time, never allocate a table per day of events.
local byte,sub=string.byte,string.sub
local find,format,gmatch,match,floor,concat=string.find,string.format,string.gmatch,string.match,math.floor,table.concat
-- R4-188: events by kind and field (tools/combatlog_days.py, columns). The words of a log and day are opened once.
local opened,list
local two={}       -- "00".."99": string.format would take longer than all the rest of a line
for i=0,99 do two[i]=format("%02d",i) end
local function wordsOf(block)
    local packed=block.words
    if type(packed)~="table" then return nil end
    if opened~=packed then
        list={}
        for word in gmatch(assert(ns.WorkspaceHistoryCodec.unpack(packed)),"([^\n]*)\n") do list[#list+1]=word end
        opened=packed
    end
    return list
end
local function byColumn(block)
    local words=assert(wordsOf(block))
    local text=assert(ns.WorkspaceHistoryCodec.unpack(block[7]))
    local pos=1
    local function line()
        local at=find(text,"\n",pos,true) or #text+1
        local out=sub(text,pos,at-1); pos=at+1
        return out
    end
    local date,digits=line():match("^(%S+) (%d)$")
    local order,times=line(),gmatch(line(),"([^,]*),")
    local function value(v,empty)
        if v=="" then return empty end
        local c=byte(v)
        return c==126 and assert(words[tonumber(sub(v,2))]) or c==33 and sub(v,2) or v
    end
    local kinds={}
    for id in gmatch(order,"([^,]*),") do
        if id~="?" and not kinds[id] then
            local name,count=words[tonumber(id)]:match("^(.*) (%d+)$")
            -- most fields never change within a block: they are set once, only the others are read line by line
            local kind={values={name},at={},fields={}}
            for i=2,tonumber(count) do
                local column=line()
                local first=match(column,"^([^,]*),+$")
                if first then kind.values[i]=value(first,"")
                else
                    kind.values[i]=""
                    kind.at[#kind.at+1]=i; kind.fields[#kind.fields+1]=gmatch(column,"([^,]*),")
                end
            end
            kinds[id]=kind
        end
    end
    local unit=10^(tonumber(digits) or 0)
    local part="%0"..(digits or 1).."d"
    local rows,clock,second,head={},0
    for id in gmatch(order,"([^,]*),") do
        if id=="?" then
            local colon=find(text,":",pos,true)
            local stop=colon+tonumber(sub(text,pos,colon-1))
            assert(stop<=#text)
            rows[#rows+1]=sub(text,colon+1,stop); pos=stop+1
        else
            clock=clock+tonumber(times())
            local kind=kinds[id]
            local values,at,fields=kind.values,kind.at,kind.fields
            for i=1,#at do
                local v=fields[i]()
                if v~="" then values[at[i]]=value(v) end
            end
            local s=floor(clock/unit)
            if s~=second then second,head=s,format("%s %02d:%02d:%02d.",date,floor(s/3600),floor(s/60)%60,s%60) end
            local f=clock-s*unit
            rows[#rows+1]=head..(digits=="4" and two[floor(f/100)]..two[f%100] or format(part,f)).."  "..concat(values,",").."\r\n"
        end
    end
    assert(#rows==block[6])
    return rows
end
local function decode(block)
    if block[8]==nil then return byColumn(block) end
    local dict,data=block[7],block[8]
    if type(dict)=="table" then
        local codec=ns.WorkspaceHistoryCodec
        dict,data=codec.unpack(dict),codec.unpack(data)
    end
    local words,rows={},{}
    local pos=1
    while pos<=#dict do
        local colon=dict:find(":",pos,true)
        local stop=colon+tonumber(sub(dict,pos,colon-1))
        assert(stop>=colon and stop<=#dict)
        words[#words+1]=sub(dict,colon+1,stop)
        pos=stop+1
    end
    local i=1
    while i<=#data do
        local parts={}
        while byte(data,i)~=10 do
            local n=byte(data,i)-35
            i=i+1
            if n==90 then
                n=64+(byte(data,i)-35)*8100+(byte(data,i+1)-35)*90+byte(data,i+2)-35
                i=i+3
            elseif n>=64 then
                n=64+(n-64)*90+byte(data,i)-35
                i=i+1
            end
            parts[#parts+1]=assert(words[n+1])
        end
        rows[#rows+1]=table.concat(parts)
        i=i+1
    end
    assert(#rows==block[6])
    return rows
end

function E.unpack(block)
    local ok,rows=pcall(decode,block)
    if ok then return rows end
    return nil,"invalid"
end

-- Time bounds are inclusive. An integer specifies a whole second; fractions narrow the bound.
function E.bound(text,upper)
    text=(text or ""):match("^%s*(.-)%s*$"):gsub(",",".")
    if text=="" then return upper and math.huge or -math.huge end
    local whole,frac=text:match("^(%d+:%d%d:%d%d)%.?(%d*)$")
    local clock=whole~=nil
    if not clock then whole,frac=text:match("^(%d+)%.?(%d*)$") end
    if not whole or #frac>6 then return end
    local seconds=tonumber(whole)
    if clock then
        local h,m,s=whole:match("^(%d+):(%d+):(%d+)$")
        if tonumber(h)>23 or tonumber(m)>59 or tonumber(s)>59 then return end
        seconds=h*3600+m*60+s
    end
    return seconds*1000000+tonumber(frac..string.rep(upper and "9" or "0",6-#frac)),clock
end

function E.filter(first,last,search,file,kind)
    local a,ca=E.bound(first,false)
    local b,cb=E.bound(last,true)
    if not a or not b or b<a or (ca~=nil and cb~=nil and ca~=cb) then return nil end
    return {a=a,b=b,clock=ca or cb,search=(search or ""):lower(),file=file,kind=kind}
end

function E.relevant(block,f)
    if f.file and f.file~=block[1] then return false end
    if block[4]<0 then return f.a==-math.huge and f.b==math.huge end
    local start=f.clock and 0 or block[3]
    return (block[5]+1)*1000000-1-start>=f.a and block[4]*1000000-start<=f.b
end

-- One category per event, so the overview counts every line once. SWING_DAMAGE_LANDED repeats a SWING_DAMAGE
-- line of the same hit: it stays visible as "other" and never counts as damage.
E.CATEGORIES={"damage","heal","aura","cast","miss","death","power","other"}
function E.category(kind)
    if kind=="SWING_DAMAGE_LANDED" then return "other" end
    if kind:find("_DAMAGE$") or kind=="DAMAGE_SHIELD" or kind=="DAMAGE_SPLIT" then return "damage" end
    if kind:find("_HEAL$") then return "heal" end
    if kind:find("_AURA_") then return "aura" end
    if kind:find("_CAST_") then return "cast" end
    if kind:find("_MISSED$") then return "miss" end
    if kind=="UNIT_DIED" or kind=="UNIT_DESTROYED" or kind=="PARTY_KILL" then return "death" end
    if kind:find("_ENERGIZE$") or kind:find("_DRAIN$") or kind:find("_LEECH$") then return "power" end
    return "other"
end
-- Who a unit was for the player, from the flags of the line (same words as killerType of combat_deaths).
local function role(flags)
    local f=tonumber(flags)
    if not f then return end
    local function has(bit) return math.floor(f/bit)%2==1 end
    local mine,group,pet=has(1),has(2) or has(4),has(0x1000) or has(0x2000)
    if has(0x400) then return mine and "me" or group and "group-player" or "other-player" end
    if pet and (mine or group) then return mine and "pet" or "group-pet" end
    return has(0x800) and "npc" or "other"
end

local function csv(text)
    local fields,i={},1
    while i<=#text do
        local start=i
        if sub(text,i,i)=='"' then
            i=i+1
            while true do
                local at=text:find('"',i,true)
                if not at then i=#text+1; break end
                i=at+1
                if sub(text,i,i)~='"' then break end
                i=i+1
            end
        end
        i=text:find(",",i,true) or (#text+1)
        fields[#fields+1]=sub(text,start,i-1):gsub('^"(.*)"$','%1'):gsub('""','"')
        i=i+1
    end
    return fields
end

function E.event(block,n,raw,f)
    if f.search~="" and not raw:lower():find(f.search,1,true) then return end
    local h,m,s,frac,at=raw:match("^%d+/%d+/%d+ (%d+):(%d+):(%d+)%.(%d+)  ()")
    local us,offset
    if at and #frac<=6 then
        us=(h*3600+m*60+s)*1000000+tonumber(frac..string.rep("0",6-#frac))
        offset=us-block[3]
    end
    local time=f.clock and us or offset
    if time and (time<f.a or time>f.b) then return end
    if not time and (f.a~=-math.huge or f.b~=math.huge) then return end
    local body=sub(raw,at or 1):gsub("[\r\n]+$","")
    local kind=body:match("^([A-Z_]+)") or "?"
    local category=E.category(kind)
    local damage=category=="damage" or kind=="SWING_DAMAGE_LANDED"
    local heal=category=="heal"
    if f.kind and f.kind~="dot" and f.kind~="swing" and f.kind~="fall" and f.kind~=category
        or f.kind=="dot" and kind~="SPELL_PERIODIC_DAMAGE"
        or f.kind=="swing" and not kind:find("^SWING_")
        or f.kind=="fall" and kind~="ENVIRONMENTAL_DAMAGE" then return end
    local fields=csv(body)
    local environment=kind=="ENVIRONMENTAL_DAMAGE" and fields[10] and fields[10]:lower() or nil
    if f.kind=="fall" and environment~="falling" then return end
    local base=kind:find("^SWING_") and 9 or kind:find("^ENVIRONMENTAL_") and 10 or 12
    local advanced=#fields>=base+19+(heal and 5 or 10)
    local amount=(damage or heal) and tonumber(fields[base+(advanced and 19 or 0)+1]) or nil
    local units=#fields>=9 and (kind:find("^SPELL_") or kind:find("^RANGE_") or kind:find("^SWING_")
        or kind:find("^UNIT_") or kind=="PARTY_KILL" or damage)
    return {category=category,sourceRole=units and role(fields[4]) or nil,targetRole=units and role(fields[8]) or nil,raw=raw,file=block[1],line=block[2]+n-1,kind=kind,us=us,offset=offset,
        stamp=at and (h..":"..m..":"..s.."."..frac) or "—",source=units and fields[3],
        target=units and fields[7],spell=units and base==12 and fields[11],amount=amount,environmentCause=environment}
end

function E.record(day,e,seq)
    local function text(s) if s then return (s:gsub("|","||")) end end
    local stamp=e.us or 0
    local sec=math.floor(stamp/1000000)
    local t=day~="00000000" and (time or os.time)({year=tonumber(day:sub(1,4)),month=tonumber(day:sub(5,6)),
        day=tonumber(day:sub(7)),hour=math.floor(sec/3600),min=math.floor(sec/60)%60,sec=sec%60}) or 0
    return {t=t or 0,seq=seq,logFile=e.file,logLine=e.line,eventType=e.kind,stamp=e.stamp,
        elapsed=e.offset and e.offset/1000000,subsecond=stamp%1000000/1000000,
        eventKey=string.format("%s · %05d/%09d",e.stamp,e.file,e.line),amount=e.amount,
        sourceName=text(e.source),targetName=text(e.target),ability=text(e.spell),
        sourceRole=e.sourceRole,targetRole=e.targetRole,environmentCause=text(e.environmentCause)}
end

-- QA-062: elements load the individual events themselves, for their own period. Newest first, a few
-- milliseconds per frame, at most CAP rows. Only event types an element asks for take memory. Day files from
-- WARN bytes on wait for a click (E.allow), because the client reads a data add-on in one piece.
E.CAP,E.FRAME_MS,E.RETRY=25000,3,5
local want={from=math.huge,to=-math.huge,types={},allowed={}}
E.want=want
E.status={state="idle"}
local job=0

local function dayBounds(day)
    local y,m,d=tonumber(day:sub(1,4)),tonumber(day:sub(5,6)),tonumber(day:sub(7))
    if y<1970 then return nil end
    local make=time or os.time
    return make({year=y,month=m,day=d,hour=0,min=0,sec=0}),make({year=y,month=m,day=d+1,hour=0,min=0,sec=0})-1
end
-- The event types a query can match at all; nil means every type.
local function typesOf(q)
    for _,c in ipairs(type(q.where)=="table" and q.where or {}) do
        if c[1]=="eventType" and (c[2]=="contains" or c[2]=="eq") and type(c[3])=="string" and c[3]~="" then return c[3]:upper() end
    end
end
local function wanted(kind)
    if want.all then return true end
    for part in pairs(want.types) do if kind:find(part,1,true) then return true end end
    return false
end
local function finish(list,status)
    E.status=status
    if list then ns.WorkspaceProvider.setLogSelection(list) else ns.WorkspaceProvider.touch() end
end

local function start(again)
    job=job+1
    local mine=job
    local days,why=E.days()
    local timer=C_Timer and type(C_Timer.After)=="function" and C_Timer.After
    local clock=timer and type(debugprofilestop)=="function" and debugprofilestop
    local function later()
        E.status.state="combat"
        if timer then timer(E.RETRY,function() if mine==job then start() end end) end
    end
    if why=="combat" then later(); return end
    local todo,big={},{count=0,bytes=0}
    for _,info in ipairs(days) do
        local first,last=dayBounds(info.day)
        if first and last>=want.from and first<=want.to then
            if info.bytes>=E.WARN and not want.allowed[info.day] and not _G["OmniViewLog"..info.day] then
                big.count,big.bytes=big.count+1,big.bytes+info.bytes
            else todo[#todo+1]=info end
        end
    end
    table.sort(todo,function(a,b) if a.day~=b.day then return a.day<b.day end return not a.live and b.live==true end)
    local chunks,count,blocks,index,info,since={},0
    -- again: shown rows stay shown until the newer ones replace them
    local status={state=again and E.status.state=="ready" and "ready" or "loading",big=big.count>0 and big or nil}
    E.status=status
    local function done()
        local list={}
        for i=#chunks,1,-1 do for _,r in ipairs(chunks[i]) do list[#list+1]=r; r.seq=#list end end
        finish(list,{state="ready",big=status.big,limited=since~=nil or nil,since=since,count=#list})
    end
    -- returns true when there is nothing left to do
    local function piece()
        if not blocks then
            info=table.remove(todo)
            if not info then done(); return true end
            local list,reason=E.open(info,true)
            if reason=="combat" then later(); return true end
            blocks,index=list or {},list and #list or 0
        end
        local block=blocks[index]
        if not block then blocks=nil; return false end
        index=index-1
        local out={}
        for n,line in ipairs(not (not info.live and repeated(block)) and E.unpack(block) or {}) do
            local kind=line:match("^%d+/%d+/%d+ [%d:%.]+  ([A-Z_]+)") or "?"
            if wanted(kind) then
                local e=E.event(block,n,line,{a=-math.huge,b=math.huge,search=""})
                if e then out[#out+1]=E.record(info.day,e,0) end
            end
        end
        if #out>0 then chunks[#chunks+1]=out; count=count+#out end
        if count>=E.CAP then since=chunks[#chunks][1].t; done(); return true end
        return false
    end
    local function step()
        if mine~=job then return end
        local P=ns.WorkspaceProvider
        local till=clock and P.stopAt()
        repeat
            if piece() then return end
        until clock and clock()>=till
        if clock then P.later(step,"combat log") else timer(0,step) end
    end
    -- never inside the calculation of an element
    if timer and clock then ns.WorkspaceProvider.later(step,"combat log") elseif timer then timer(0,step) else step() end
end

-- Called with every evaluation of an element on this source; only a wider request starts a new run.
-- R4-226: newer events of the running log are there; what is shown stays until they are read.
function E.refresh()
    if E.status.state~="idle" then start(true) end
end
function E.request(q,from,to)
    if ns.LiveLog then ns.LiveLog.request() end
    local changed=E.status.state=="idle"
    from,to=from or 0,to or math.huge
    if from<want.from then want.from=from; changed=true end
    -- the end of an open period moves with the clock: one day ahead, so the next refresh asks for nothing new
    if to>want.to then want.to=to+86400; changed=true end
    local kind=typesOf(q)
    if not kind then if not want.all then want.all=true; changed=true end
    elseif not want.all and not want.types[kind] then want.types[kind]=true; changed=true end
    if changed then start() end
end
-- One click: also read the large day files of the requested period.
function E.allow()
    for _,info in ipairs(E.days()) do want.allowed[info.day]=true end
    start()
    ns.WorkspaceProvider.touch()
end
function E.release()
    job=job+1
    want.from,want.to,want.all,want.types,want.allowed=math.huge,-math.huge,nil,{},{}
    E.status={state="idle"}
    ns.WorkspaceProvider.setLogSelection({})
end
