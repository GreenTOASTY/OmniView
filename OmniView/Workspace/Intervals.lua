-- OmniView - (c) 2026 GreenTOASTY - MIT License
-- E01/E02 (Paket 4, Auftraggeber 14.12.2026): own time spans. A span is started, paused, resumed and stopped by
-- the player (stopwatch component) or by optional rules (pause after N minutes without activity, resume on
-- activity or combat, end when leaving the zone). Spans are analytical references only: the normal
-- recording runs on, nothing in the game is automated. Stored per account in OmniViewDB.intervals.
local _, ns = ...
local I = {MAX=500, MAX_NAME=40, MIN_IDLE=60, MAX_IDLE=7200, TICK=5}
ns.WorkspaceIntervals = I
I.version = 0

local function now() return time() end
local function db()
    OmniViewDB = OmniViewDB or {}
    local d = OmniViewDB.intervals
    if type(d) ~= "table" or type(d.list) ~= "table" then
        d = {next = 1, list = {}}
        OmniViewDB.intervals = d
    end
    if type(d.next) ~= "number" then d.next = #d.list + 1 end
    return d
end
local function changed() I.version = I.version + 1 end
local function actor()
    local J = ns.ReloadedJournal
    return J and type(J.actor) == "number" and J.actor or nil
end
local function clean(text, limit)
    text = tostring(text or ""):gsub("[\1-\31|]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #text > limit then text = text:sub(1, limit) end
    return text
end

function I.find(id)
    for _, it in ipairs(db().list) do if it.id == id then return it end end
end
-- The newest span of a stopwatch that is not stopped (one stopwatch runs one span at a time)
function I.current(key,own)
    local who=own and actor()
    local list = db().list
    for i = #list, 1, -1 do
        local it = list[i]
        if it.key == key and it.state ~= "stopped" and (not own or it.actor==who) then return it end
    end
end

-- Active seconds, pause seconds and whole length up to `at` (default now)
function I.measure(it, at)
    at = at or now()
    local active = 0
    for _, seg in ipairs(it.segs or {}) do
        local b = seg[2] or at
        if b > seg[1] then active = active + (b - seg[1]) end
    end
    local stop = it.stop or at
    local total = math.max(0, stop - it.start)
    return active, math.max(0, total - active), total
end

-- key: the stopwatch it belongs to (component id), name/category: free text, auto: optional rules
function I.Start(key, name, category, auto, at, own, limit, again)
    at = at or now()
    local d = db()
    local running = I.current(key,own)
    if running then return running end
    local it = {id = d.next, key = key, name = clean(name, I.MAX_NAME), category = clean(category, I.MAX_NAME),
        actor = actor(), start = at, segs = {{at}}, state = "running", limit = limit, again = limit and again or nil}
    if type(C_Map)=="table" and type(C_Map.GetBestMapForUnit)=="function" then
        local ok,map=pcall(C_Map.GetBestMapForUnit,"player")
        if ok and type(map)=="number" and type(C_Map.GetMapInfo)=="function" then
            local known,info=pcall(C_Map.GetMapInfo,map)
            if known and type(info)=="table" and type(info.name)=="string" then it.zone=clean(info.name,100) end
        end
    end
    if type(auto) == "table" then
        it.auto = {idle = auto.idle, resume = auto.resume, zone = auto.zone}
        if auto.zone and type(C_Map) == "table" and type(C_Map.GetBestMapForUnit) == "function" then
            local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
            it.map = ok and type(map) == "number" and map or nil
        end
    end
    d.next = d.next + 1
    d.list[#d.list + 1] = it
    while #d.list > I.MAX do table.remove(d.list, 1) end
    changed()
    return it
end
function I.Pause(it, at, auto)
    if not it or it.state ~= "running" then return false end
    at = at or now()
    local seg = it.segs[#it.segs]
    seg[2] = math.max(seg[1], at)
    it.state, it.autoPaused = "paused", auto or nil
    changed()
    return true
end
function I.Resume(it, at)
    if not it or it.state ~= "paused" then return false end
    at = math.max(at or now(), it.segs[#it.segs][2] or it.start)
    it.segs[#it.segs + 1] = {at}
    it.state, it.autoPaused = "running", nil
    changed()
    return true
end
function I.Stop(it, at)
    if not it or it.state == "stopped" then return false end
    at = at or now()
    local seg = it.segs[#it.segs]
    if not seg[2] then seg[2] = math.max(seg[1], at) end
    it.stop = math.max(seg[2], it.start)
    if it.state == "paused" then it.stop = math.max(it.stop, at) end
    it.state, it.autoPaused = "stopped", nil
    changed()
    return true
end
-- R4-279: a countdown whose time is up ends at that very moment and rings once
function I.due(it, at)
    if not it or not it.limit or it.state ~= "running" then return false end
    at = at or now()
    local over = (I.measure(it, at)) - it.limit
    if over < 0 then return false end
    -- R4-282: it starts over by itself; one ring for each full round, one alone after a long gap
    if it.again then
        local rounds = math.floor((over + it.limit) / it.limit)
        if rounds > (it.rounds or 0) then
            it.rounds = rounds
            if ns.WorkspaceConditions then ns.WorkspaceConditions.play("alarm") end
        end
        return false
    end
    I.Stop(it, at - over)
    if ns.WorkspaceConditions then ns.WorkspaceConditions.play("alarm") end
    return true
end
function I.Rename(it, name, category)
    if not it then return false end
    if name ~= nil then it.name = clean(name, I.MAX_NAME) end
    if category ~= nil then it.category = clean(category, I.MAX_NAME) end
    changed()
    return true
end
function I.Delete(it)
    local list = db().list
    for i, x in ipairs(list) do
        if x == it then table.remove(list, i); changed(); return true end
    end
    return false
end
function I.deleteFinished(id)
    local it=I.find(id)
    return it and it.state=="stopped" and it.actor~=nil and it.actor==actor() and I.Delete(it) or false
end

-- finished spans of one stopwatch, newest first
function I.history(key, limit, own)
    local who=own and actor()
    local out, list = {}, db().list
    for i = #list, 1, -1 do
        local it = list[i]
        if it.key == key and it.state == "stopped" and (not own or it.actor==who) then
            out[#out + 1] = it
            if limit and #out >= limit then break end
        end
    end
    return out
end

-- Records for the source "intervals": one per span; t is the end (now for a running one), like combat_intervals.
local cache
function I.records()
    local at = now()
    local stamp = I.version .. ":" .. (I.anyRunning() and at or 0)
    if cache and cache.stamp == stamp then return cache.list end
    local list = {}
    for _, it in ipairs(db().list) do
        local active, paused, total = I.measure(it, at)
        local segs = {}
        for i, seg in ipairs(it.segs or {}) do segs[i] = {seg[1], seg[2] or at} end
        list[#list + 1] = {t = it.stop or at, start = it.start, id = it.id, name = it.name ~= "" and it.name or nil,
            category = it.category ~= "" and it.category or nil, zone=it.zone, seconds = active, paused = paused, total = total,
            running = it.state ~= "stopped", state = it.state, actor = ns.WorkspaceProvider and ns.WorkspaceProvider.character(it.actor) or it.actor, segs = segs, seq = it.id}
    end
    table.sort(list, function(a, b) return a.start < b.start end)
    cache = {stamp = stamp, list = list}
    return list
end
function I.anyRunning()
    for _, it in ipairs(db().list) do if it.state ~= "stopped" then return true end end
    return false
end
-- changes whenever the spans change or a running span grows (for query caches)
function I.stamp()
    return I.version .. ":" .. (I.anyRunning() and math.floor(now() / I.TICK) or 0)
end

-- E02 rules, checked every few seconds. lastActive: time of the last own activity (Provider spans).
function I.tick(at, lastActive, inCombat, map)
    at = at or now()
    for _, it in ipairs(db().list) do
        local auto = it.auto
        if it.limit and it.actor==actor() then I.due(it, at) end
        if auto and it.state ~= "stopped" and it.actor==actor() then
            if auto.zone and it.map and map and map ~= it.map then
                I.Stop(it, at)
            elseif it.state == "running" and auto.idle and lastActive and at - lastActive >= auto.idle then
                I.Pause(it, math.max(lastActive, it.segs[#it.segs][1]), true)
            elseif it.state == "paused" and it.autoPaused and auto.resume then
                local back = (auto.resume == "combat" and inCombat) or (auto.resume == "activity" and lastActive and lastActive > (it.segs[#it.segs][2] or 0))
                if back then I.Resume(it, auto.resume == "combat" and at or lastActive) end
            end
        end
    end
end
local function lastActivity()
    local P = ns.WorkspaceProvider
    local spans = P and P.state and P.state.spans
    local me = actor()
    if type(spans) ~= "table" then return nil end
    for i = #spans, 1, -1 do
        local sp = spans[i]
        if me == nil or sp.actor == me then return sp.stop end
    end
end
function I.poll()
    if not I.anyRunning() then return end
    local inCombat = type(UnitAffectingCombat) == "function" and UnitAffectingCombat("player") and true or false
    local map
    if type(C_Map) == "table" and type(C_Map.GetBestMapForUnit) == "function" then
        local ok, m = pcall(C_Map.GetBestMapForUnit, "player")
        map = ok and type(m) == "number" and m or nil
    end
    I.tick(now(), lastActivity(), inCombat, map)
end
function I.Init()
    if I.ticker or type(C_Timer) ~= "table" or type(C_Timer.NewTicker) ~= "function" then return end
    I.ticker = C_Timer.NewTicker(I.TICK, function() pcall(I.poll) end)
end
pcall(I.Init)
