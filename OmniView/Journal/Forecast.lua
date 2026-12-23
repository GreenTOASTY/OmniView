local _,ns=...
-- P6.6 Storage forecast from the player's own volume statistics (JournalStats). Everything here is a
-- preliminary estimate: it adapts with every played day and falls back to measured defaults while
-- there is little data. Warning stages and their thresholds are adjustable in OmniViewDB.storage.
local F={VERSION=1}
ns.Forecast=F

F.HORIZONS={7,30,90,182,365,730,1825}
-- Defaults from the measurement of 11.12.2026 (one account, mostly test play; not representative).
F.DEFAULT_BYTES_PER_HOUR=1750000
F.DEFAULT_HOURS_PER_DAY=2
-- Sizes of the saved data at which loading may slow down noticeably; preliminary until V1.
F.STAGES={{id="ok",bytes=0},{id="notice",bytes=20*1048576},{id="warning",bytes=50*1048576},{id="critical",bytes=100*1048576}}

function F.settings()
    OmniViewDB=OmniViewDB or {}
    local s=OmniViewDB.storage
    if type(s)~="table" or s.version~=F.VERSION then
        s={version=F.VERSION,hours="auto"}
        OmniViewDB.storage=s
    end
    return s
end
function F.stages()
    local s=F.settings()
    if type(s.thresholds)=="table" then
        local out={{id="ok",bytes=0}}
        for i,id in ipairs({"notice","warning","critical"}) do
            out[#out+1]={id=id,bytes=tonumber(s.thresholds[id]) or F.STAGES[i+1].bytes}
        end
        return out
    end
    return F.STAGES
end
function F.stage(bytes)
    local current=F.stages()[1]
    for _,st in ipairs(F.stages()) do if bytes>=st.bytes then current=st end end
    return current.id
end

local function dayNumber(key)
    local y,m,d=key:match("^(%d+)%-(%d+)%-(%d+)$")
    if not y then return nil end
    y,m,d=tonumber(y),tonumber(m),tonumber(d)
    -- days since 1970-01-01 (civil calendar)
    if m<=2 then y=y-1 end
    local era=math.floor(y/400)
    local yoe=y-era*400
    local mp=(m+9)%12
    local doy=math.floor((153*mp+2)/5)+d-1
    local doe=yoe*365+math.floor(yoe/4)-math.floor(yoe/100)+doy
    return era*146097+doe-719468
end
F.dayNumber=dayNumber

-- Bytes of the journal that are still in the game (archived rows have left it).
function F.current()
    local St=ns.JournalStats
    local _,recorded=St.total()
    local J=ns.ReloadedJournal
    local store=J and J.store
    if store and store.size>0 and store.base>0 then
        local live=store.size-store.base
        for _ in pairs(store.pinned or {}) do live=live+1 end
        recorded=math.floor(recorded*math.min(live/store.size,1)+0.5)
    end
    return recorded
end

-- Estimate only the rate-dependent share of movement payload. A first sample and the
-- ten-second heartbeat still cost bytes even at a slow rate. Keep a small recent profile
-- so changing an option needs no journal replay, and never change recorded volume.
local motionCache=setmetatable({},{__mode="k"})
local function motionProfile(store,heartbeat)
    local cached=motionCache[store]
    if cached and cached.size<=store.size and store.size-cached.size<100 and cached.base==store.base then
        return cached
    end
    local out={size=store.size,base=store.base,bytes=0,fixed=0,weighted=0}
    local blocks=0
    for seq=store.size,math.max(store.base+1,store.size-999),-1 do
        local row=store:Get(seq)
        if row and (row.type=="movement.block@1" or row.type=="movement.block@2") then
            local f=row.fields
            local anchor=f.anchor and store:Get(f.anchor)
            local period=anchor and anchor.type=="time.anchor@1" and anchor.fields.interval
            if type(period)=="number" and period>=0 and period<math.huge and type(f.data)=="string" then
                local fixed,variable,fastest=0,0,nil
                for line in f.data:gmatch("[^;]+") do
                    local dt=tonumber(line:match("^(%d+),"))
                    local bytes=#line+1
                    if not dt or dt==0 or dt>=heartbeat then
                        fixed=fixed+bytes
                    else
                        variable=variable+bytes
                        fastest=not fastest and dt or math.min(fastest,dt)
                    end
                end
                -- Frame sampling has no configured period. Use the fastest measured spacing
                -- in this block as an approximation of the old rate.
                if period==0 then period=fastest end
                if period then
                    out.bytes=out.bytes+fixed+variable
                    out.fixed=out.fixed+fixed
                    out.weighted=out.weighted+variable*period
                    blocks=blocks+1
                    if blocks>=24 then break end
                end
            end
        end
    end
    if out.bytes==0 and cached and cached.base==store.base then
        out.bytes,out.fixed,out.weighted=cached.bytes,cached.fixed,cached.weighted
    end
    motionCache[store]=out
    return out
end

function F.movementFactor(forClass)
    local M,J,R=ns.MovementJournal,ns.ReloadedJournal,ns.Recording
    if not M or not R then return end
    if not forClass and not R.enabled("movement.block@2") then return 0 end
    local store=J and J.store
    if not store or store.size<=store.base then return end
    local period=M.interval()
    if period==0 then
        local E=ns.Economy
        local fps=E and E.read(GetFramerate)
        if not E or E.restricted(fps) or type(fps)~="number" or fps<=0 or fps~=fps or fps==math.huge then return end
        period=1000/fps
    end
    local sample=motionProfile(store,M.HEARTBEAT)
    if sample.bytes>0 then return (sample.fixed+sample.weighted/period)/sample.bytes end
end

-- Personal growth model. Returns {bytesPerHour, hoursPerDay, bytesPerDay, days, hours, quality}
-- quality: "default" (too little data, defaults used), "few" (some data), "good".
function F.model(now)
    local St=ns.JournalStats
    local days=St.days()
    local _,bytes=St.total()
    local seconds=St.played()
    local hours=seconds/3600
    local quality="good"
    local perHour
    local movementAdjusted
    if hours>=0.5 and bytes>0 then
        local _,motion=St.total(function(kind) return kind=="movement.block" end)
        local factor=motion>0 and F.movementFactor()
        if factor and math.abs(factor-1)>0.001 then
            motion=math.min(bytes,motion)
            bytes=bytes-motion+motion*factor
            movementAdjusted=true
        end
        perHour=bytes/hours
    else
        -- QA-136: what the present settings need instead of one number for everybody
        local R=ns.Recording
        perHour=R and R.estimate and R.estimate() or F.DEFAULT_BYTES_PER_HOUR
        quality="default"
    end
    local span=1
    if #days>0 then
        local first=dayNumber(days[1])
        local today=dayNumber(St.day(now or time()))
        if first and today then span=math.max(today-first+1,1) end
    end
    local perDay
    local s=F.settings()
    if tonumber(s.hours) then perDay=tonumber(s.hours)
    elseif hours>0 and #days>0 then perDay=hours/span
    else perDay=F.DEFAULT_HOURS_PER_DAY; quality="default" end
    if quality=="good" and (#days<3 or hours<2) then quality="few" end
    return {bytesPerHour=perHour,hoursPerDay=perDay,bytesPerDay=perHour*perDay,days=#days,span=span,hours=hours,
        quality=quality,movementAdjusted=movementAdjusted}
end

-- Forecast for every horizon: {days, bytes, stage}; plus days until the next stage.
function F.forecast(now)
    local m=F.model(now)
    local current=F.current()
    local out={current=current,stage=F.stage(current),model=m,rows={}}
    for _,days in ipairs(F.HORIZONS) do
        local b=current+m.bytesPerDay*days
        out.rows[#out.rows+1]={days=days,bytes=b,stage=F.stage(b)}
    end
    for _,st in ipairs(F.stages()) do
        if st.bytes>current then
            out.next=st.id
            out.nextDays=m.bytesPerDay>0 and math.ceil((st.bytes-current)/m.bytesPerDay) or nil
            break
        end
    end
    return out
end

F.SHOW_TOP=12 -- storage page lists the largest types first (R1-05)
-- Merge versions of each recorded data type over the last 30 days.
function F.volumeByType(now)
    local St=ns.JournalStats
    local by=St.byKind(St.day((now or time())-29*86400))
    local merged,list={},{}
    for key,t in pairs(by) do
        local kind=ns.Catalog.kind(key) or key
        local e=merged[kind]
        if not e then e={kind=kind,rows=0,bytes=0}; merged[kind]=e; list[#list+1]=e end
        e.rows=e.rows+t[1]; e.bytes=e.bytes+t[2]
    end
    return list
end

-- Largest types of the last 30 days, for the recommendation.
function F.largest(limit,now)
    local list=F.volumeByType(now)
    table.sort(list,function(a,b)
        if a.bytes==b.bytes then return a.kind<b.kind end
        return a.bytes>b.bytes
    end)
    local out={}
    for i=1,math.min(limit or 6,#list) do out[i]=list[i] end
    return out
end

-- P6.9 Retention: how much stays in the game file once the Companion has archived it. Only archived
-- data ever leaves the game (decision of the owner, 11.12.2026): the Companion reads this setting and
-- names only verified archive segments in its receipt; Journal/Offload.lua checks every checksum.
F.RETENTION={{mode="default"},{mode="days",days=30},{mode="days",days=90},{mode="days",days=180},
    {mode="days",days=365},{mode="events",events=50000},{mode="events",events=200000}}
-- tools/journal_offload.py KEEP; 50,000 since 11.12.2026: about 1.75 distinct values per event keep the
-- file well below the load limit of 262,143 (PERFORMANCE.md, P6.3).
F.DEFAULT_KEEP=50000
function F.retention()
    local r=type(OmniViewDB)=="table" and OmniViewDB.retention
    if type(r)=="table" and (r.mode=="days" or r.mode=="events") then return r end
    return {mode="default"}
end
local function same(a,b) return a.mode==b.mode and a.days==b.days and a.events==b.events end
function F.cycleRetention()
    local current=F.retention()
    local idx=1
    for i,r in ipairs(F.RETENTION) do if same(r,current) then idx=i end end
    local nextR=F.RETENTION[idx%#F.RETENTION+1]
    OmniViewDB=OmniViewDB or {}
    OmniViewDB.retention=nextR.mode~="default" and {mode=nextR.mode,days=nextR.days,events=nextR.events} or nil
    return F.retention()
end
-- Size the game file settles at with regular archiving under the current rule (bytes).
function F.steady(model)
    local St=ns.JournalStats
    local rows,bytes=St.total()
    local perEvent=rows>0 and bytes/rows or 230
    local r=F.retention()
    if r.mode=="days" then return model.bytesPerDay*r.days end
    return (r.mode=="events" and r.events or F.DEFAULT_KEEP)*perEvent
end
-- R4-04 (13.12.2026), changed by R4-159 (18.12.2026): the occupied space is the share of the client's load
-- limit of distinct values; the size is shown as a note. SIZE_LIMIT is only kept for old callers.
F.SIZE_LIMIT=100*1048576
F.TRIM_AT={0.75,0.85,0.9}
F.TRIM_DEFAULT=0.85
F.TRIM_MARGIN=0.03
F.FREE_HOURS={15,30,45}
-- Owner 18.12.2026: "das addon sollte in der lage sein spätestens nach einem reload zu erkennen ob aktuell der
-- companion läuft oder nicht". A running Companion renews a heartbeat in its data file (OmniViewSafety.companion)
-- every two minutes and marks it closed when it ends. R4-265 (owner 23.12.2026: it runs, "aber die app sagt kein companion
-- signal"): the game holds what stood there when it was read, so the heartbeat is judged by that moment, never by the
-- present time (five minutes after login every Companion counted as gone). While playing it is read again with the next
-- small data add-on (OmniViewBeat, Workspace/LiveLog.lua). The heartbeat with the newest time counts.
F.COMPANION_FRESH=300
local function newestBeat()
    local St=ns.StateStream
    if St and St.crashed then St.crashed() end
    local d,live=rawget(_G,"OmniViewSafety"),rawget(_G,"OmniViewBeat")
    local c,readAt=type(d)=="table" and d.companion,St and St.safetyReadAt
    if type(c)~="table" or type(c.seen)~="number" then c=nil end
    local L=ns.LiveLog
    if type(live)=="table" and type(live.seen)=="number" and L and L.beatAt and (not c or live.seen>=c.seen) then
        c,readAt=live,L.beatAt
    end
    return c,readAt
end
local function companionSignal(window,skew)
    local c,readAt=newestBeat()
    if not c or not readAt or c.closed==true then return false end
    local age=readAt-c.seen
    return age>=-skew and age<=window
end
-- Did it run when the game last looked, and when was that?
function F.companionRunning()
    local _,readAt=newestBeat()
    return companionSignal(F.COMPANION_FRESH,15),readAt
end
-- Preserve the prior stable evidence rules for archive protection and automatic trimming.
function F.companion()
    return companionSignal(600,300)
        or type(ns.ArchiveReceipt)=="table" or type(ns.StorageReceipt)=="table"
end
function F.lastRun()
    local m=ns.StorageReceipt
    return type(m)=="table" and tonumber(m.measuredAt) or nil
end
-- Event payload only. No settings, pinned context, escaping or file syntax. Guard retains its old basis.
function F.eventBytes()
    local store=ns.ReloadedJournal and ns.ReloadedJournal.store
    if not store or not store.plainBytes then return nil end
    return store.plainBytes+store.packedBytes
end
function F.lastAccountBytes()
    local m,a=ns.StorageReceipt,ns.ArchiveReceipt
    local store=ns.ReloadedJournal and ns.ReloadedJournal.store
    if type(m)~="table" or m.version~=1 or type(a)~="table" or not store or
        not store.data or not store.data.stream or a.stream~=store.data.stream then return end
    local function valid(n) return type(n)=="number" and n>=0 and n<2^53 and n==math.floor(n) end
    if valid(m.measuredAt) and valid(m.accountBytes) and valid(m.accountThrough) and m.accountThrough<=store.size then
        return m.accountBytes
    end
end
-- R4-157 (owner 18.12.2026, "90% used … erst 7% der einträge"): store.bytes estimates every row as if it
-- were unpacked (89.8 MB for a 64.7 MB file); packed segments count with their real length now.
function F.fileBytes()
    local real=F.eventBytes()
    if real then return real end
    local J=ns.ReloadedJournal
    local store=J and J.store
    return store and tonumber(store.bytes) or 0
end
-- QA-059: the highest occupied share of every day, 14 days, for the curve on the storage page.
F.KEEP_DAYS=14
function F.sample(share,at)
    if type(share)~="number" or share~=share then return end
    local s=F.settings()
    if type(s.days)~="table" then s.days={} end
    local key=(date or os.date)("%Y-%m-%d",at)
    if type(key)~="string" or not dayNumber(key) then return end
    local value=math.floor(math.max(0,math.min(share,1))*10000+0.5)
    if (tonumber(s.days[key]) or -1)>=value then return end
    s.days[key]=value
    local today=dayNumber(key)
    for k in pairs(s.days) do
        local n=dayNumber(k)
        if not n or today and today-n>=F.KEEP_DAYS then s.days[k]=nil end
    end
end
-- The last seven days, oldest first: {label, share or nil}.
function F.week(at,pattern)
    local days=type(F.settings().days)=="table" and F.settings().days or {}
    local format,out=date or os.date,{}
    -- noon of the day keeps the steps clear of clock changes
    local noon=at-(tonumber(format("%H",at)) or 12)*3600+43200
    for i=6,0,-1 do
        local t=math.max(0,noon-i*86400)
        local value=tonumber(days[format("%Y-%m-%d",t)])
        out[#out+1]={label=format(pattern,t),share=value and value/10000 or nil}
    end
    return out
end
-- R4-159 (owner 18.12.2026, "Diese 100MB sind dann denke ich echt kacke. es sollte einfach stattdessen nur auf
-- die werte geachtet werden"): only the client's load limit of distinct values counts. Bytes turn into a share of
-- that limit through the values the file holds per byte right now (packing keeps this low).
F.DEFAULT_BYTES_PER_VALUE=5000
local function valueLimit() return ns.StorageGuard and ns.StorageGuard.LIMIT or 262143 end
function F.valuesPerByte()
    local G=ns.StorageGuard
    local count=G and G.estimate and G.estimate()
    local bytes=F.fileBytes()
    if type(count)=="number" and count>0 and bytes>0 then return count/bytes end
    return 1/F.DEFAULT_BYTES_PER_VALUE
end
function F.shareOfBytes(bytes) return math.max(tonumber(bytes) or 0,0)*F.valuesPerByte()/valueLimit() end
function F.bytesForShare(share) return math.max(share,0)*valueLimit()/F.valuesPerByte() end
function F.sizeShare() return F.shareOfBytes(F.fileBytes()) end
-- Mode without Companion: "keep" (default, nothing is deleted, recording steps down, then pauses) or
-- "oldest" (from trimAt on the oldest segments leave the file for good).
function F.trimAt()
    local v=tonumber(F.settings().trimAt)
    for _,a in ipairs(F.TRIM_AT) do if math.abs(a-(v or -1))<1e-9 then return a end end
    return F.TRIM_DEFAULT
end
function F.trim()
    local s=F.settings()
    if s.trim=="oldest" then return "oldest",F.trimAt() end
    return "keep",F.trimAt()
end
function F.setTrim(mode,at)
    local s=F.settings()
    s.trim=mode=="oldest" and "oldest" or nil
    if at then
        for _,a in ipairs(F.TRIM_AT) do if math.abs(a-at)<1e-9 then s.trimAt=a~=F.TRIM_DEFAULT and a or nil end end
    end
    return F.trim()
end
-- Play hours <-> occupied space, from the personal growth per hour (defaults while data is scarce).
function F.sharePerHour(model)
    model=model or F.model()
    return F.shareOfBytes(math.max(tonumber(model.bytesPerHour) or F.DEFAULT_BYTES_PER_HOUR,1))
end
function F.hoursFor(share,model) return math.max(share,0)/F.sharePerHour(model) end
function F.hoursUntil(share,target,model) return math.max(target-share,0)/F.sharePerHour(model) end

-- What the archive has taken over so far (from the store and the Companion's receipt).
function F.archived()
    local J=ns.ReloadedJournal
    local store=J and J.store
    local receipt=type(ns.ArchiveReceipt)=="table" and ns.ArchiveReceipt or nil
    return {removed=store and store.base or 0,pending=receipt and receipt.through and store and math.max(receipt.through-store.base,0) or 0,
        archive=receipt and type(receipt.archive)=="string" and receipt.archive:sub(1,8) or nil}
end
