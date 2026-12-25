local addonName,ns=...
-- Diagnostic log and error report (wish of the owner, 11.12.2026: what the add-on does is logged, so a
-- bug report carries its evidence; reporting takes one or two clicks).
--
-- The log is a small ring in OmniViewDB.diag (MAX entries, repeated lines are counted, not repeated):
-- Lua errors raised in OmniView code (with the OmniView lines of the stack), journal and adapter errors,
-- and the add-on's own steps (journal state, packing, relief, storage guard, index build, exports,
-- pages opened). Nothing about other players is written on purpose; a report replaces the own and
-- every known character name anyway. The error handler is chained: every error still reaches the
-- previous handler (Blizzard's or another add-on's) unchanged.
local D={MAX=400,VERSION=1,REPORTS=5}
ns.Diag=D
local buffer={}

local function now() return type(time)=="function" and time() or 0 end
local function clock()
    local ok,t=pcall(GetTime)
    if ok and type(t)=="number" then return t end
end

local function store()
    local db=OmniViewDB
    if type(db)~="table" or not D.attached then return nil end
    local d=db.diag
    if type(d)~="table" or d.version~=D.VERSION or type(d.entries)~="table" then
        d={version=D.VERSION,entries={}}
        db.diag=d
    end
    return d
end

local function clean(v)
    v=tostring(v==nil and "" or v)
    v=v:gsub("[\1-\31]"," ")
    if #v>400 then v=v:sub(1,400).."…" end
    return v
end

-- level: "info" | "warn" | "error"; src: short module name; msg: plain text (format args optional)
function D.log(level,src,msg,...)
    local ok,text=pcall(function(...)
        if select("#",...)>0 then return string.format(msg,...) end
        return msg
    end,...)
    local entry={t=now(),c=clock(),l=level or "info",s=clean(src),m=clean(ok and text or msg)}
    local d=store()
    local list=d and d.entries or buffer
    local last=list[#list]
    if last and last.l==entry.l and last.s==entry.s and last.m==entry.m then
        last.n=(last.n or 1)+1
        last.t=entry.t
        return
    end
    list[#list+1]=entry
    while #list>D.MAX do table.remove(list,1) end
end
function D.info(src,msg,...) D.log("info",src,msg,...) end
function D.warn(src,msg,...) D.log("warn",src,msg,...) end
function D.error(src,msg,...) D.log("error",src,msg,...) end

function D.entries()
    local d=store()
    return d and d.entries or buffer
end
function D.counts()
    local c={info=0,warn=0,error=0}
    for _,e in ipairs(D.entries()) do c[e.l]=(c[e.l] or 0)+(e.n or 1) end
    return c
end

-- After the saved variables are there: earlier lines (loading) move into the saved ring.
function D.attach()
    if D.attached then return end
    D.attached=true
    local d=store()
    if not d then return end
    for _,e in ipairs(buffer) do d.entries[#d.entries+1]=e end
    buffer={}
    while #d.entries>D.MAX do table.remove(d.entries,1) end
end

-- Keep only add-on-relative file names and line numbers. This also captures calls made by another add-on.
function D.protectedCall(event,fn)
    local sites={}
    if type(debugstack)=="function" then
        local ok,trace=pcall(debugstack,3,18,0)
        if ok and type(trace)=="string" then
            for file,line in trace:gmatch("AddOns[/\\]([%w_%. /\\%-]+%.lua)[^:\r\n]*:(%d+)") do
                sites[#sites+1]=file:gsub("\\","/")..":"..line
                if #sites==6 then break end
            end
        end
    end
    local suffix=#sites>0 and (" | "..table.concat(sites," < ")) or ""
    D.warn("protected", "%s: %s%s",event,tostring(fn),suffix)
end

-- Lua errors -----------------------------------------------------------------------------------------
local function ours(text) return type(text)=="string" and (text:find("AddOns[/\\]"..addonName.."[/\\]") or text:find("^"..addonName.."[/\\]")) end
function D.capture(message)
    if not ours(message) then
        local stack=type(debugstack)=="function" and debugstack(3) or ""
        if not ours(stack) then return false end
    end
    local lines={}
    if type(debugstack)=="function" then
        for line in tostring(debugstack(3) or ""):gmatch("[^\n]+") do
            if ours(line) then lines[#lines+1]=line:gsub("^.-AddOns[/\\]",""):gsub("^Interface[/\\]","") end
            if #lines>=6 then break end
        end
    end
    local text=tostring(message):gsub("^.-AddOns[/\\]","")
    D.error("lua",text..(#lines>0 and " | "..table.concat(lines," < ") or ""))
    return true
end
if type(seterrorhandler)=="function" and type(geterrorhandler)=="function" then
    local previous=geterrorhandler()
    seterrorhandler(function(message,...)
        pcall(D.capture,message)
        if previous then return previous(message,...) end
    end)
end

-- Report -------------------------------------------------------------------------------------------------
D.FORMAT="OMNIVIEW-REPORT/1"
local function iso(at) return (date or os.date)("%Y-%m-%d %H:%M:%S",at or 0) end

-- Names that must not leave the game in a report: own character, realm and every identity the journal knows.
local function names()
    local list={}
    local function add(v,label) if type(v)=="string" and #v>=2 then list[#list+1]={v,label} end end
    local ok,me=pcall(UnitName,"player")
    local de
    if ns.Locale and ns.Locale.lang then de=ns.Locale.lang()=="de" else de=type(GetLocale)=="function" and GetLocale()=="deDE" end
    if ok then add(me,de and "Ich" or "Me") end
    local ok2,realm=pcall(GetRealmName)
    if ok2 then add(realm,"Realm") end
    local J=ns.ReloadedJournal
    local n=0
    for _,fields in pairs(J and J.alias or {}) do
        if type(fields)=="table" then
            n=n+1
            add(fields.name,(de and "Spieler-" or "Person-")..n)
            add(fields.realm,"Realm-"..n)
        end
    end
    table.sort(list,function(a,b) return #a[1]>#b[1] end)
    return list
end
function D.pseudonymize(text,list)
    text=tostring(text or "")
    for _,pair in ipairs(list or names()) do
        local pattern=pair[1]:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])","%%%1")
        text=text:gsub(pattern,pair[2])
    end
    text=text:gsub("Player%-[%x%-]+","Player-x")
    return text
end

local function addons()
    local out={}
    local get=C_AddOns and C_AddOns.GetNumAddOns or GetNumAddOns
    local info=C_AddOns and C_AddOns.GetAddOnInfo or GetAddOnInfo
    local loaded=C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if type(get)~="function" or type(info)~="function" then return out end
    for i=1,math.min(get() or 0,200) do
        local name=info(i)
        local okLoaded,isLoaded=pcall(loaded,i)
        if name and okLoaded and isLoaded then out[#out+1]=name end
    end
    table.sort(out)
    return out
end

-- Facts that help to rebuild the situation: versions, journal and storage state, recording, index.
function D.state()
    local lines={}
    local function add(key,...)
        local parts={}
        for i=1,select("#",...) do parts[#parts+1]=tostring((select(i,...))) end
        lines[#lines+1]="@"..key.." "..table.concat(parts," ")
    end
    local okB,build,_,_,iface=pcall(GetBuildInfo)
    add("client",okB and build or "?",okB and iface or "?",type(GetLocale)=="function" and GetLocale() or "?")
    local J=ns.ReloadedJournal
    local st=J and J.store
    add("journal","status="..tostring(J and J.status),"build="..tostring(J and J.detectedBuild or "?"),"errors="..tostring(J and J.errors),"lastError="..tostring(J and J.lastError),
        "size="..tostring(st and st.size),"base="..tostring(st and st.base),"version="..tostring(st and st.data and st.data.version),
        "active="..tostring(J and J.active),"compatibility="..tostring(J and J.unreviewedBuild==true))
    if st and st.IsPacked and st.data and type(st.data.segments)=="table" then
        local packed=0
        for i=1,#st.data.segments do if st:IsPacked(i) then packed=packed+1 end end
        add("storage","segments="..#st.data.segments,"packed="..packed)
    end
    local G=ns.StorageGuard
    if G and G.status then
        local ok,s=pcall(G.status)
        if ok and type(s)=="table" then add("guard","share="..tostring(s.share),"stage="..tostring(s.stage),"values="..tostring(s.values)) end
    end
    local R=ns.Recording
    if R and R.settings then
        local s=R.settings()
        local off=0
        for _ in pairs(s.off or {}) do off=off+1 end
        add("recording","all="..tostring(s.all~=false),"off="..off,"guard="..tostring(R.guard))
    end
    local P=ns.WorkspaceProvider
    if P and P.state then
        local s=P.state
        add("provider","ready="..tostring(s.ready),"upto="..tostring(s.upto),"kills="..#(s.records.kills or {}),
            "money="..#(s.records.money or {}),"buildMs="..tostring(P.buildMs))
    end
    local E=ns.Economy
    if E and E.metrics then
        local list={}
        for signal,m in pairs(E.metrics) do list[#list+1]={signal,m} end
        table.sort(list,function(a,b) return a[2].maxUs>b[2].maxUs end)
        for i=1,math.min(8,#list) do
            local m=list[i][2]
            add("perf",list[i][1],"calls="..m.calls,"maxUs="..m.maxUs,"avgUs="..math.floor(m.totalUs/math.max(m.calls,1)))
        end
    end
    local okMem,mem=pcall(function() return collectgarbage("count") end)
    if okMem then add("memory","luaKB="..math.floor(mem)) end
    add("addons",table.concat(addons(),","))
    return lines
end

-- The report as text: header, state, the user's words, the log. Everything pseudonymized.
function D.report(comment,at,kind)
    at=at or now()
    local list=names()
    local version=ns.constants and ns.constants.VERSION or "?"
    local out={D.FORMAT,"@meta addon="..tostring(version).." created="..iso(at)}
    if kind=="idea" then out[#out+1]="@kind idea" end
    for _,line in ipairs(D.state()) do out[#out+1]=D.pseudonymize(line,list) end
    if type(comment)=="string" and comment:find("%S") then
        out[#out+1]="@comment "..D.pseudonymize(clean(comment),list)
    end
    local checks=D.checks()
    for i=math.max(1,#checks-11),#checks do out[#out+1]=D.checkLine(checks[i]) end
    local c=D.counts()
    out[#out+1]=string.format("@log entries=%d info=%d warn=%d error=%d",#D.entries(),c.info,c.warn,c.error)
    for _,e in ipairs(D.entries()) do
        out[#out+1]=table.concat({iso(e.t),e.l,e.s,D.pseudonymize(e.m,list)..((e.n or 1)>1 and " (x"..e.n..")" or "")},"\t")
    end
    out[#out+1]="@end"
    return table.concat(out,"\n")
end

-- Hand-over to the Companion: kept in OmniViewDB.reportJobs, written by the game at reload or logout.
-- The Companion keeps the draft locally.
-- Never give older Companions a delivery instruction.
function D.queueReport(comment,at,kind)
    at=at or now()
    local text=D.report(comment,at,kind)
    OmniViewDB=OmniViewDB or {}
    local jobs=type(OmniViewDB.reportJobs)=="table" and OmniViewDB.reportJobs or {}
    OmniViewDB.reportJobs=jobs
    local J=ns.ReloadedJournal
    local job={id="r"..tostring(at),created=at,from=at-1800,to=at,session=J and J.active,text=text,state="open"}
    jobs[#jobs+1]=job
    while #jobs>D.REPORTS do table.remove(jobs,1) end
    D.info("report","report %s queued (%d bytes)",job.id,#text)
    return job
end

-- Self-checks (owner's wish 11.12.2026: storage, forecasts and analyses check themselves) -----------
-- A snapshot every CHECK_EVERY seconds out of combat, one at login (+60 s) and one at logout. Each one
-- measures, compares the earlier forecasts with what really happened and writes a warning for every
-- check that fails. The last CHECKS snapshots stay in OmniViewDB.diag.checks for reports and the Companion.
D.CHECKS=96
D.CHECK_EVERY=900
D.LIMITS={signalMaxUs=16000,signalAvgUs=1500,indexMs=3000,memoryKB=60000,guardDeviation=0.15,
    forecastDeviation=0.5,loadShare=0.6}

local function snapshots()
    local d=store()
    if not d then return {} end
    d.checks=type(d.checks)=="table" and d.checks or {}
    return d.checks
end
function D.checks() return snapshots() end

local function round(v,n) local f=10^(n or 0); return math.floor(v*f+0.5)/f end

function D.check(reason,at)
    at=at or now()
    local list=snapshots()
    local prev=list[#list]
    local c={t=at,why=reason or "timer",warn={}}
    local function warn(id,text,...) c.warn[#c.warn+1]=id; D.warn("check",id..": "..text,...) end
    local J=ns.ReloadedJournal
    local st=J and J.store
    if J and J.unreviewedBuild and ns.Health then
        local ok,h=pcall(ns.Health.report)
        c.build,c.lost=J.detectedBuild,ok and h.count or nil
        if not ok or h.count>0 then warn("client-changed","build %s: %s function(s) or event(s) no longer work",J.detectedBuild,tostring(c.lost)) end
    end
    c.size=st and st.size or 0
    c.base=st and st.base or 0
    c.errors=J and J.errors or 0
    -- 25.12.2026: size 0 in a report could not be told apart from an empty journal
    if J and J.status and J.status~="ready" then
        c.status=J.status
        warn("journal-not-ready","journal is still %s, %s step(s), %s signal(s) not recorded",J.status,tostring(J.startSteps or 0),tostring(J.droppedEarly or 0))
    end
    if prev and c.errors>(prev.errors or 0) and c.size>=(prev.size or 0) then
        warn("journal-errors","%d new journal error(s), last %s",c.errors-(prev.errors or 0),tostring(J.lastError))
    end
    -- load limit: distinct values of the save file, and whether the estimate between counts held
    local G=ns.StorageGuard
    if G and G.status then
        local ok,s=pcall(G.status)
        if ok and type(s)=="table" then
            c.values,c.share,c.stage,c.scanAt,c.scanned=s.count,round(s.share,4),s.stage,s.at,s.scanned
            if s.share>=D.LIMITS.loadShare then warn("load-limit","save file at %d%% of the load limit (%s)",math.floor(s.share*100),s.stage) end
            local u=G.last and G.last()
            if prev and prev.values and prev.scanAt and u and (u.at or 0)>prev.scanAt and (u.size or 0)>=(prev.size or 0) then
                local predicted=prev.values+((u.size or 0)-(prev.size or 0))*G.PER_EVENT
                c.guardDev=round((u.count-predicted)/math.max(u.count,1),4)
                if math.abs(c.guardDev)>D.LIMITS.guardDeviation then
                    warn("guard-model","value estimate off by %d%% (predicted %d, counted %d)",math.floor(c.guardDev*100),predicted,u.count)
                end
            end
        end
    end
    -- storage forecast: bytes grow per played hour as the model said?
    local F,S=ns.Forecast,ns.JournalStats
    if F and S and F.forecast then
        local ok,f=pcall(F.forecast,at)
        if ok and type(f)=="table" then
            local _,bytes=S.total()
            c.bytes,c.played=bytes,S.played()
            c.bph,c.quality=math.floor(f.model.bytesPerHour),f.model.quality
            c.next,c.nextDays=f.next,f.nextDays
            if prev and prev.bph and prev.bytes and prev.played and c.played-prev.played>=1800 then
                local predicted=prev.bph*(c.played-prev.played)/3600
                local real=c.bytes-prev.bytes
                c.forecastDev=round((real-predicted)/math.max(predicted,1),3)
                if math.abs(c.forecastDev)>D.LIMITS.forecastDeviation and prev.quality~="default" then
                    warn("forecast-model","growth %d%% off the forecast (%d bytes predicted, %d real)",math.floor(c.forecastDev*100),math.floor(predicted),real)
                end
            end
        end
    end
    -- running cost of the recording
    local E=ns.Economy
    if E and E.metrics then
        local worst,worstUs=nil,0
        for signal,m in pairs(E.metrics) do
            if m.maxUs>worstUs then worst,worstUs=signal,m.maxUs end
            local avg=m.totalUs/math.max(m.calls,1)
            if m.calls>=20 and avg>D.LIMITS.signalAvgUs then warn("cost-avg","%s takes %d us on average (%d calls)",signal,math.floor(avg),m.calls) end
        end
        c.worst,c.worstUs=worst,math.floor(worstUs)
        if worstUs>D.LIMITS.signalMaxUs then warn("cost-max","%s took up to %d ms once",tostring(worst),math.floor(worstUs/1000)) end
    end
    -- evaluation index and its gold analysis (only when built; a check never starts the build)
    local P=ns.WorkspaceProvider
    if P and P.state and P.state.ready then
        c.indexMs=P.buildMs
        if P.buildMs and P.buildMs>D.LIMITS.indexMs then warn("index-time","index build took %d ms",P.buildMs) end
        local unknown=0
        for _,r in ipairs(P.state.records.money or {}) do if r.cause=="unknown" then unknown=unknown+1 end end
        c.goldUnknown=unknown
        if unknown>0 then warn("gold-unknown","%d gold change(s) without a known cause",unknown) end
    end
    -- the last quiet measurement (QA-054: measuring here stopped the game for about 170 ms)
    if E and E.memory then
        local kb=E.memory.kb
        if type(kb)=="number" then
            c.memoryKB=math.floor(kb)
            if kb>D.LIMITS.memoryKB then warn("memory","add-on memory %d MB",math.floor(kb/1024)) end
        end
    end
    list[#list+1]=c
    while #list>D.CHECKS do table.remove(list,1) end
    D.info("check","%s: size=%d values=%s share=%s bytes/h=%s next=%s in %s d, warnings=%d",c.why,c.size,tostring(c.values),
        tostring(c.share),tostring(c.bph),tostring(c.next),tostring(c.nextDays),#c.warn)
    return c
end

local function checkLine(c)
    local parts={"@check "..iso(c.t),"why="..tostring(c.why)}
    for _,k in ipairs({"size","base","values","share","stage","guardDev","bytes","bph","quality","next","nextDays",
        "forecastDev","worst","worstUs","indexMs","goldUnknown","memoryKB","errors","status"}) do
        if c[k]~=nil then parts[#parts+1]=k.."="..tostring(c[k]) end
    end
    if #c.warn>0 then parts[#parts+1]="warn="..table.concat(c.warn,",") end
    return table.concat(parts," ")
end
D.checkLine=checkLine

function D.queuedText(job)
    -- R4-13: the chosen OmniView language, else the client
    local de=(ns.Locale and ns.Locale.lang and ns.Locale.lang()=="de") or (not (ns.Locale and ns.Locale.lang) and type(GetLocale)=="function" and GetLocale()=="deDE")
    if de then
        return "Bericht "..job.id.." angelegt. Nach /reload oder Ausloggen kannst du im Companion eine lokale Diagnose-ZIP erstellen."
    end
    return "Report "..job.id.." created. After /reload or logout you can create a local diagnostic ZIP in the Companion."
end

-- 22.12.2026: the figure the game menu shows for OmniView (its share of the last 60 frames), every 5 s in the first two
-- minutes and once a minute later, so a saved log says when it was high. Read only; nil where the client has no meter.
D.SHARE_FIRST,D.SHARE_EVERY,D.SHARE_LATER,D.SHARE_LINE=120,5,60,15
function D.share()
    local A=C_AddOnProfiler
    local m=Enum and Enum.AddOnProfilerMetric and Enum.AddOnProfilerMetric.RecentAverageTime
    if type(A)~="table" or not m or type(A.GetAddOnMetric)~="function" or type(A.GetApplicationMetric)~="function" then return nil end
    local ok,own=pcall(A.GetAddOnMetric,addonName,m)
    local fine,all=pcall(A.GetApplicationMetric,m)
    if not ok or not fine or type(own)~="number" or type(all)~="number" or all<=0 then return nil end
    return own/all*100,own
end
function D.watchShare()
    local after=C_Timer and C_Timer.After
    if not after or D.sharing then return end
    D.sharing=true
    local spent,list,first=0,{},true
    local function look()
        local p,ms=D.share()
        if not p then return end
        list[#list+1]=("%.0f/%.1f"):format(p,ms)
        local early=spent<D.SHARE_FIRST
        if first and not early or not first and #list>=D.SHARE_LINE then
            D.info("cpu","share %% / ms per frame, %s: %s",first and "every 5 s after loading" or "once a minute",table.concat(list," "))
            first,list=false,{}
        end
        local wait=early and D.SHARE_EVERY or D.SHARE_LATER
        spent=spent+wait
        after(wait,look)
    end
    after(D.SHARE_EVERY,look)
end

if type(CreateFrame)=="function" then
    local f=CreateFrame("Frame")
    f:RegisterEvent("ADDON_LOADED")
    f:RegisterEvent("PLAYER_LOGOUT")
    f:SetScript("OnEvent",function(self,event,name)
        if event=="ADDON_LOADED" and name==addonName then
            D.attach()
            D.info("addon","loaded %s",tostring(ns.constants and ns.constants.VERSION or "?"))
            D.watchShare()
            if C_Timer and C_Timer.After then
                local function tick(reason)
                    if type(InCombatLockdown)=="function" and InCombatLockdown() then
                        C_Timer.After(30,function() tick(reason) end); return
                    end
                    pcall(D.check,reason)
                    C_Timer.After(D.CHECK_EVERY,function() tick("timer") end)
                end
                C_Timer.After(60,function() tick("login") end)
            end
        elseif event=="PLAYER_LOGOUT" then
            pcall(D.check,"logout")
            local c=D.counts()
            D.info("addon","logout (errors this ring: %d)",c.error)
        end
    end)
end
