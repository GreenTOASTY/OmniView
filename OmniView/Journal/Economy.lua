local _, ns = ...
local journal = ns.ReloadedJournal
local E = { contexts = {}, unavailable = {} }
ns.Economy = E

local function restricted(value)
    return (type(issecretvalue) == "function" and issecretvalue(value))
        or (type(canaccessvalue) == "function" and not canaccessvalue(value))
end

E.restricted = restricted

function E.int(value)
    if not restricted(value) and type(value) == "number" and value >= 0
        and value <= 9007199254740991 and value == math.floor(value) then return value end
    return nil
end

function E.text(value)
    if not restricted(value) and type(value) == "string" and #value <= 8192 then return value end
    return nil
end

function E.bool(value)
    if not restricted(value) and type(value) == "boolean" then return value end
    return nil
end

-- client functions whose last calls all raised an error: function -> errors since the last answer (Health.lua)
E.failing = {}
function E.read(fn, ...)
    if type(fn) ~= "function" then return end
    local ok, a, b, c, d, e, f, g, h, i, j, k, l = pcall(fn, ...)
    if not ok then E.failing[fn] = (E.failing[fn] or 0) + 1
    elseif E.failing[fn] then E.failing[fn] = nil end
    if ok then return a, b, c, d, e, f, g, h, i, j, k, l end
end

function E.table(value)
    if restricted(value) or type(value) ~= "table" then return end
    if type(canaccesstable) == "function" and not canaccesstable(value) then return end
    if type(issecrettable) == "function" and issecrettable(value) then return end
    return value
end

function E.type(key, fields)
    assert(journal:RegisterType("economy." .. key .. "@1", "omniview.economy", fields))
end

function E.emit(key, fields)
    if not journal.active then return end
    return journal:Emit("economy." .. key .. "@1", fields, E.int(E.read(time)))
end

local listeners, metrics = {}, {}
E.metrics = metrics
-- QA-054: about 25 modules take their first inventory when a session starts; together they held the game up
-- for a quarter of a second (measured: 175 ms on average, up to 256 ms). With a clock and timers they now
-- run in the same order over several frames.
E.SPREAD_MS=5
function E.spread(list,signal)
    local after=C_Timer and C_Timer.After
    if type(after)~="function" or type(debugprofilestop)~="function" or not journal.active then return false end
    local session,i=journal.active,1
    local function step()
        if journal.active~=session or journal.loggingOut then return end
        local start=E.read(debugprofilestop)
        if type(start)~="number" then start=nil end
        while i<=#list do
            local callback=list[i]
            i=i+1
            local ok,err=pcall(callback)
            if not ok and journal.Fail then journal:Fail(signal,"omniview.economy",err) end
            local now=E.read(debugprofilestop)
            if start and type(now)=="number" and now-start>=E.SPREAD_MS then break end
        end
        E.cost(signal,start,E.read(debugprofilestop))
        if i<=#list then after(0,step) end
    end
    step()
    return true
end
-- QA-054: asking the client for the memory of all add-ons stops the game for about 170 ms (measured
-- 16.12.2026), and two places did it every 15 minutes. It now happens only while a loading screen is up or
-- the player is away; everyone else reads the last figure. Opening the storage page still measures at once.
E.memory={}
function E.measureMemory()
    if type(UpdateAddOnMemoryUsage)~="function" or type(GetAddOnMemoryUsage)~="function" then return end
    -- 25.12.2026 (report of a player): while the client locks chat (boss fights), UnitIsAFK answers with a secret
    -- value, and comparing one is a Lua error. E.bool gives nil for it: not known to be away, so nothing is measured.
    if journal.inWorld and E.bool(E.read(UnitIsAFK,"player"))~=true or E.read(InCombatLockdown)==true then return end
    local a=E.read(debugprofilestop)
    E.read(UpdateAddOnMemoryUsage)
    local b=E.read(debugprofilestop)
    local kb=tonumber(E.read(GetAddOnMemoryUsage,"OmniView"))
    if not kb then return end
    E.memory={kb=math.floor(kb),us=type(a)=="number" and type(b)=="number" and math.floor((b-a)*1000) or nil,
        n=(E.memory.n or 0)+1}
    return E.memory
end
E.type("performance", {"signal:text","calls:int","totalUs:int","maxUs:int"})
-- QA-054: cost of one step in microseconds. Steps of the same frame (GetTime does not move within one) are
-- added up as "omniview-frame", so the journal shows how long OmniView held up a single frame at worst;
-- "omniview-frame-4ms" counts only the frames that cost 4 ms or more.
local function count(signal,us)
    local m=metrics[signal]
    if not m then m={calls=0,totalUs=0,maxUs=0}; metrics[signal]=m end
    m.calls,m.totalUs,m.maxUs=m.calls+1,m.totalUs+us,math.max(m.maxUs,us)
end
E.tally=count       -- R4-175: a part of a step that is already measured (not added to the frame again)
local frameAt,frameUs
function E.closeFrame()
    if frameUs then
        count("omniview-frame",frameUs)
        if frameUs>=4000 then count("omniview-frame-4ms",frameUs) end
    end
    frameAt,frameUs=nil,nil
end
function E.cost(signal,start,finish)
    if restricted(start) or restricted(finish) or type(start)~="number" or type(finish)~="number" then return end
    local us=E.int(math.floor((finish-start)*1000))
    if not us then return end
    count(signal,us)
    local now=E.read(GetTime)
    if frameUs and now~=frameAt then E.closeFrame() end
    frameAt,frameUs=now,(frameUs or 0)+us
end
-- Microseconds OmniView has already used in the running frame (event handlers run before OnUpdate).
function E.frameLoad()
    return frameUs and E.read(GetTime)==frameAt and frameUs or 0
end
-- Runs fn and counts its time under signal. Errors reach the caller as before.
function E.measure(signal,fn,...)
    local start=E.read(debugprofilestop)
    fn(...)
    E.cost(signal,start,E.read(debugprofilestop))
end
-- R4-79: how many callbacks follow a signal (the generic event recorder skips events with content records)
function E.listeners(signal) return listeners[signal] and #listeners[signal] or 0 end
function E.on(signal, fn)
    if not listeners[signal] then
        listeners[signal] = {}
        local ok = journal:Subscribe(signal, "omniview.economy", function(_, ...)
            if signal=="OMNIVIEW_SESSION_STARTED" and E.spread(listeners[signal],signal) then return end
            if journal.active then
                local start = E.read(debugprofilestop)
                local failure
                for _, callback in ipairs(listeners[signal]) do
                    local ok, err = pcall(callback, ...)
                    if not ok and failure == nil then failure = err end
                end
                E.cost(signal,start,E.read(debugprofilestop))
                -- Re-raise the first failure after all callbacks ran, so the runtime records it.
                if failure ~= nil then error(failure, 0) end
            end
        end)
        if not ok then E.unavailable[#E.unavailable+1] = signal end
    end
    table.insert(listeners[signal],fn)
end

E.type("baseline", {"amount:int","trigger:text"})
E.type("delta", {"previous:ref","before:int","after:int","delta:int","trigger:text","contexts:refs?"})
E.type("gap", {"reason:text","previous:ref?"})
E.type("diagnostic", {"source:text","reason:text","count:int?"})
local balance, previous, gapReason, paused

local function gap(reason)
    if reason ~= gapReason then E.emit("gap", {reason=reason, previous=previous}) end
    balance, previous, gapReason = nil, nil, reason
end

local function sample(trigger)
    if not journal.inWorld then return end
    local raw = E.read(GetMoney)
    local amount = E.int(raw)
    if amount == nil then
        gap(restricted(raw) and "restricted-wallet" or "unavailable-wallet")
        return
    end
    -- P6.4: money that changed while the player had switched recording off is not booked into the
    -- next delta (ingame test 11.12.2026: 13 copper looted during the pause appeared in a 49 copper
    -- change). Once recording is back an explicit gap and a new baseline follow.
    local filter = ns.Recording
    if filter and not filter.enabled("economy.delta@1") then
        if balance ~= nil and balance ~= amount then paused = true end
        return
    end
    if paused then
        paused = nil
        gap("recording-off")
    end
    local seq
    if balance == nil then
        seq = E.emit("baseline", {amount=amount, trigger=trigger})
    elseif balance ~= amount then
        local refs = {}
        for _, ref in pairs(E.contexts) do refs[#refs+1] = ref end
        table.sort(refs)
        seq = E.emit("delta", {previous=previous, before=balance, after=amount,
            delta=amount-balance, trigger=trigger, contexts=#refs > 0 and refs or nil})
    end
    if seq then balance, previous, gapReason = amount, seq, nil end
end

E.on("OMNIVIEW_SESSION_STARTED", function()
    for _, signal in ipairs(E.unavailable) do E.emit("diagnostic",{source=signal,reason="unavailable-event"}) end
    sample("session-ready")
end)
E.on("PLAYER_ENTERING_WORLD", function() sample("enter-world") end)
E.on("PLAYER_MONEY", function() sample("player-money") end)
E.on("PLAYER_LEAVING_WORLD", function() gap("leaving-world") end)
E.on("PLAYER_LOGOUT", function()
    E.closeFrame()
    for signal,m in pairs(metrics) do
        E.emit("performance",{signal=signal,calls=m.calls,totalUs=m.totalUs,maxUs=m.maxUs})
    end
    if journal.errors > 0 then
        E.emit("diagnostic", {source="runtime",reason=journal.lastError or "error",count=journal.errors})
        for _,key in ipairs(journal.errorKeys or {}) do
            local event,producer,message=key:match("^([^|]*)|([^|]*)|(.*)$")
            E.emit("diagnostic",{source=(event or "?").." / "..(producer or "?"),reason="adapter-error: "..(message or ""),
                count=journal.errorDetails[key]})
        end
    end
end)
