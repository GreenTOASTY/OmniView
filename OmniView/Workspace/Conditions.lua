-- OmniView - (c) 2026 GreenTOASTY - MIT License
-- Paket 6 (E23-E25, U01/U02/U08, Auftraggeber 14.12.2026): one condition architecture for conditional
-- formatting (traffic light), conditional visibility (HUD switch) and warning symbols. Conditions read the
-- component's own value, any formula, a few live game values and game states. They only read what an add-on
-- may read (no protected functions) and change nothing in the game.
--
-- CONDITION =
--   {"value":"self"|FORMULA|{"game":GAMEVALUE}, "op":"lt|le|gt|ge|eq|ne", "to":N|{"var":NAME}}  (R4-230: a goal
--                                                      typed into a number control)
--   {"value":..., "between":[A,B]}                    A <= value < B
--   {"state":STATE, "is":false?}                       game state (combat, mounted, auction …)
--   {"event":EVENT, "over":COPPER?, "seconds":N?}      it just happened (Workspace/Triggers.lua), N seconds long or
--                                                      for the rest of the session; over: value of loot
--   {"target":TEXT}                                    the current target has this name
--   {"timer":true|"component-id"}                      a stopwatch span is running (any or of that stopwatch)
--   {"all":[CONDITION,...]} | {"any":[...]} | {"not":CONDITION}
-- A value without data is never true (no data is no 0).
local _, ns = ...
local Cn = {MAX_DEPTH = 6, MAX_LIST = 16, MAX_RULES = 8, MAX_CAPTION = 60}
ns.WorkspaceConditions = Cn

local function open(v)
    if type(issecretvalue) == "function" and issecretvalue(v) == true then return nil end
    return v
end
Cn.open = open
-- A secret answer (UnitIsAFK while chat is locked) counts as unknown: testing or comparing one is a Lua error.
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, ...)
    if ok then return open(a), open(b), open(c), open(d) end
end
local function shown(name)
    local f = _G[name]
    return type(f) == "table" and type(f.IsShown) == "function" and call(f.IsShown, f) and true or false
end
local function place()
    if type(IsInInstance) ~= "function" then return nil end
    local ok, inside, kind = pcall(IsInInstance)
    return ok and inside and kind or nil
end
local function city()
    local R = ns.Recording
    local map = C_Map and call(C_Map.GetBestMapForUnit, "player")
    return R and R.CITY_MAPS and map ~= nil and R.CITY_MAPS[map] == true and place() == nil
end
-- Game states: name -> reader (true/false)
Cn.STATES = {
    combat = function() return call(UnitAffectingCombat, "player") and true or false end,
    resting = function() return call(IsResting) and true or false end,
    mounted = function() return call(IsMounted) and true or false end,
    flying = function() return call(IsFlying) and true or false end,
    swimming = function() return call(IsSwimming) and true or false end,
    stealth = function() return call(IsStealthed) and true or false end,
    dead = function() return call(UnitIsDeadOrGhost, "player") and true or false end,
    afk = function() return call(UnitIsAFK, "player") and true or false end,
    group = function() return call(IsInGroup) and true or false end,
    raid = function() return call(IsInRaid) and true or false end,
    instance = function() return call(IsInInstance) and true or false end,
    city = city,
    world = function() return place() == nil and not city() end,
    battleground = function() return place() == "pvp" end,
    arena = function() return place() == "arena" end,
    dungeon = function() return place() == "party" end,
    raidinstance = function() return place() == "raid" end,
    pvp = function() return call(UnitIsPVP, "player") and true or false end,
    target = function() return call(UnitExists, "target") and true or false end,
    enemy = function() return call(UnitExists, "target") and call(UnitCanAttack, "player", "target") and true or false end,
    auction = function() return shown("AuctionFrame") or shown("AuctionHouseFrame") end,
    merchant = function() return shown("MerchantFrame") end,
    mail = function() return shown("MailFrame") end,
    bank = function() return shown("BankFrame") end,
    trade = function() return shown("TradeFrame") end,
}
Cn.STATE_ORDER = {"combat", "resting", "mounted", "flying", "swimming", "stealth", "dead", "afk", "group", "raid", "instance",
    "city", "world", "battleground", "arena", "dungeon", "raidinstance", "pvp",
    "target", "enemy", "auction", "merchant", "mail", "bank", "trade"}
-- Live game values: name -> {reader, unit}
-- a value the client keeps secret counts as unknown: it may be neither compared nor calculated with
local function pct(a, b)
    a, b = open(a), open(b)
    if type(a) == "number" and type(b) == "number" and b > 0 then return a / b * 100 end
end
-- R4-230c: the units of the own group, the player included; alone: only the player
function Cn.units()
    local out = {"player"}
    local n = open(call(GetNumGroupMembers))
    if type(n) ~= "number" or n < 2 then return out end
    if open(call(IsInRaid)) == true then
        out = {}
        for i = 1, math.min(40, n) do out[i] = "raid" .. i end
    else for i = 1, math.min(4, n - 1) do out[#out + 1] = "party" .. i end end
    return out
end
-- read(unit) of every member that is online and alive; members the client keeps secret are left out
local function lowest(read)
    local best
    for _, unit in ipairs(Cn.units()) do
        if open(call(UnitIsDeadOrGhost, unit)) ~= true and open(call(UnitIsConnected, unit)) ~= false then
            local v = read(unit)
            if v and (not best or v < best) then best = v end
        end
    end
    return best
end
local function many(read)
    local n, known = 0, false
    for _, unit in ipairs(Cn.units()) do
        local v = open(call(read, unit))
        if v ~= nil then known = true end
        if v == true then n = n + 1 end
    end
    return known and n or nil
end
Cn.GAME = {
    healthPct = {function() return pct(call(UnitHealth, "player"), call(UnitHealthMax, "player")) end, "percent"},
    powerPct = {function() return pct(call(UnitPower, "player"), call(UnitPowerMax, "player")) end, "percent"},
    level = {function() return call(UnitLevel, "player") end, "count"},
    money = {function() return call(GetMoney) end, "copper"},
    freeBagSlots = {function()
        local free, getter = 0, (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
        if type(getter) ~= "function" then return nil end
        for bag = 0, 4 do
            -- R4-238: a quiver or soul bag holds only its own kind (second answer = kind of the bag)
            local n, kind = call(getter, bag)
            if type(n) == "number" and (kind == nil or kind == 0) then free = free + n end
        end
        return free
    end, "count"},
    targetHealthPct = {function()
        if not call(UnitExists, "target") then return nil end
        return pct(call(UnitHealth, "target"), call(UnitHealthMax, "target"))
    end, "percent"},
    -- R4-238: the own pet, the own speed (100 % = running on foot) and the own threat against the target
    petHealthPct = {function() if call(UnitExists, "pet") then return pct(call(UnitHealth, "pet"), call(UnitHealthMax, "pet")) end end, "percent"},
    petPowerPct = {function() if call(UnitExists, "pet") then return pct(call(UnitPower, "pet"), call(UnitPowerMax, "pet")) end end, "percent"},
    petHappiness = {function()
        if not call(UnitExists, "pet") then return nil end
        return open(call(C_PetInfo and C_PetInfo.GetPetHappiness or GetPetHappiness))
    end, "count", {{"unzufrieden", "unhappy"}, {"zufrieden", "content"}, {"glücklich", "happy"}}},
    speedPct = {function()
        local v = open(call(GetUnitSpeed, "player"))
        return type(v) == "number" and v / 7 * 100 or nil
    end, "percent"},
    threatPct = {function()
        if not call(UnitExists, "target") then return nil end
        local v = open((select(3, call(UnitDetailedThreatSituation, "player", "target"))))
        return type(v) == "number" and v or nil
    end, "percent"},
    -- R4-290: pictures per second and the delay to the game server
    fps = {function()
        local v = open(call(GetFramerate))
        return type(v) == "number" and math.floor(v + 0.5) or nil
    end, "count"},
    ping = {function()
        local home, world = select(3, call(GetNetStats))
        home, world = open(home), open(world)
        return type(world) == "number" and world > 0 and world or type(home) == "number" and home or nil
    end, "count"},
    dailyReset = {function()
        local v = open(call(C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset))
        return type(v) == "number" and v or nil
    end, "countdown"},
    weeklyReset = {function()
        local v = open(call(C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset))
        return type(v) == "number" and v or nil
    end, "countdown"},
    groupSize = {function() return #Cn.units() end, "count"},
    groupLowestHealthPct = {function()
        return lowest(function(unit) return pct(call(UnitHealth, unit), call(UnitHealthMax, unit)) end)
    end, "percent"},
    groupLowestManaPct = {function()
        -- only members who use mana at all
        return lowest(function(unit)
            if open(call(UnitPowerType, unit)) ~= 0 then return nil end
            return pct(call(UnitPower, unit, 0), call(UnitPowerMax, unit, 0))
        end)
    end, "percent"},
    groupDead = {function() return many(UnitIsDeadOrGhost) end, "count"},
    groupOffline = {function() return many(function(unit)
        local on = open(UnitIsConnected(unit))
        if on ~= nil then return on == false end
    end) end, "count"},
}
Cn.GAME_ORDER = {"healthPct", "powerPct", "targetHealthPct", "level", "money", "freeBagSlots",
    "petHealthPct", "petPowerPct", "petHappiness", "speedPct", "threatPct", "fps", "ping", "dailyReset", "weeklyReset",
    "groupSize", "groupLowestHealthPct", "groupLowestManaPct", "groupDead", "groupOffline"}
Cn.GAME_LABELS = {healthPct = {"Leben (%)", "Health (%)"}, powerPct = {"Ressource (%)", "Power (%)"}, targetHealthPct = {"Zielleben (%)", "Target health (%)"},
    level = {"Stufe", "Level"}, money = {"Geld (Kupfer)", "Money (copper)"}, freeBagSlots = {"Freie Plätze", "Free slots"},
    petHealthPct = {"Leben des Begleiters (%)", "Pet health (%)"}, petPowerPct = {"Ressource des Begleiters (%)", "Pet power (%)"},
    petHappiness = {"Zufriedenheit des Begleiters (1–3)", "Pet happiness (1–3)"}, speedPct = {"Tempo (%)", "Speed (%)"}, threatPct = {"Eigene Bedrohung (%)", "Own threat (%)"},
    fps = {"Bilder pro Sekunde (FPS)", "Frames per second (FPS)"}, ping = {"Ping (Millisekunden)", "Ping (milliseconds)"},
    dailyReset = {"Zeit bis zum Tageswechsel des Servers", "Time to the daily reset"}, weeklyReset = {"Zeit bis zum Wochenwechsel des Servers", "Time to the weekly reset"},
    groupSize = {"Gruppengröße", "Group size"}, groupLowestHealthPct = {"Niedrigstes Leben (%)", "Lowest health (%)"},
    groupLowestManaPct = {"Niedrigstes Mana (%)", "Lowest mana (%)"}, groupDead = {"Tote der Gruppe", "Group: dead"},
    groupOffline = {"Offline in Gruppe", "Group: offline"}}
Cn.OPS = {lt = true, le = true, gt = true, ge = true, eq = true, ne = true}

local function isNumber(v) return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge end
-- Workspace variables are runtime-only. Evaluation never writes and never dispatches events.
local variables=setmetatable({},{__mode="k"})
local function validName(name)
    return type(name)=="string" and #name<=32 and name:match("^[%a_][%w_%-]*$")~=nil
end
function Cn.get(ws,name,def)
    local vars=variables[ws]
    if vars and vars[name]~=nil then return vars[name] end
    -- R4-35: controls of the workspace; "off" counts as no value
    local K=ns.WorkspaceControls
    return K and K.get(ws,name,def) or nil
end
function Cn.choose(ws,name,key)
    if type(ws)~="table" or not validName(name) or not (type(key)=="string" or type(key)=="boolean" or isNumber(key)) then return end
    local vars=variables[ws] or {}
    variables[ws]=vars
    if vars[name]==key then vars[name]=nil else vars[name]=key end
    return vars[name]
end
-- Only source fields reach extraWhere, never columns introduced by a join.
function Cn.fields(def)
    local fields,seen={},{}
    local function collect(n,depth)
        if type(n)~="table" or depth>16 or seen[n] then return end
        seen[n]=true
        if type(n.source)=="string" then
            local src=ns.WorkspaceProvider.sources[n.source]
            for k,v in pairs(src and src.fields or {}) do fields[k]=v end
        end
        if n.ref and type(def.defs)=="table" then collect(def.defs[n.ref],depth+1) end
        for _,k in ipairs({"formula","query","args","items","values","canvas","parts"}) do
            collect(n[k],depth+1)
        end
        for _,child in ipairs(n) do collect(child,depth+1) end
    end
    collect(def,0)
    return fields
end
function Cn.binding(b,def)
    if type(b)~="table" or not next(b) then return nil,"interaction" end
    for k,v in pairs(b) do
        if k=="field" then
            if type(v)~="string" or #v>80 or not v:match("^[%w_%.]+$") then return nil,"field" end
        elseif k=="page" then
            if v~=true then return nil,"page" end
        elseif (k~="send" and k~="listen" and k~="toggle") or not validName(v) then return nil,"variable" end
    end
    if (b.listen~=nil)~=(b.field~=nil) then return nil,"listen + field" end
    if b.page and b.send then return nil,"page or send" end
    if b.send or b.page then
        local group=type(def.query)=="table" and def.query.group
        if type(group)~="string" or ns.WorkspaceQuery.linkField(group) or
            ({day=true,week=true,month=true,hour=true,minute=true,weekday=true,session=true,dayhour=true})[group] then return nil,"group" end
    end
    if b.listen and not Cn.fields(def)[b.field] then return nil,"field" end
    return true
end
-- Validation: true or nil, why. defs: the component's named formulas.
function Cn.check(c, defs, depth)
    depth = depth or 1
    if depth > Cn.MAX_DEPTH then return nil, "condition depth" end
    if type(c) ~= "table" then return nil, "condition" end
    local function only(...)
        local allowed = {}
        for _, k in ipairs({...}) do allowed[k] = true end
        for k in pairs(c) do if not allowed[k] then return nil, "condition key " .. tostring(k) end end
        return true
    end
    if c.all ~= nil or c.any ~= nil then
        local list = c.all or c.any
        local ok, why = only(c.all ~= nil and "all" or "any")
        if not ok then return nil, why end
        if type(list) ~= "table" or #list < 1 or #list > Cn.MAX_LIST then return nil, "condition list" end
        for k in pairs(list) do if type(k) ~= "number" or k < 1 or k > #list or k % 1 ~= 0 then return nil, "condition list" end end
        for _, sub in ipairs(list) do
            local good, w = Cn.check(sub, defs, depth + 1)
            if not good then return nil, w end
        end
        return true
    end
    if c["not"] ~= nil then
        local ok, why = only("not")
        if not ok then return nil, why end
        return Cn.check(c["not"], defs, depth + 1)
    end
    if c.variable ~= nil then
        local ok,why=only("variable","equals")
        if not ok then return nil,why end
        local v=c.equals
        if not validName(c.variable) or (v~=nil and type(v)~="boolean" and not isNumber(v)
            and not (type(v)=="string" and #v<=100)) then return nil,"variable" end
        return true
    end
    if c.state ~= nil then
        local ok, why = only("state", "is")
        if not ok then return nil, why end
        if not Cn.STATES[c.state] then return nil, "condition state " .. tostring(c.state) end
        if c.is ~= nil and type(c.is) ~= "boolean" then return nil, "condition is" end
        return true
    end
    if c.event ~= nil then
        local ok, why = only("event", "over", "quality", "seconds")
        if not ok then return nil, why end
        local Tr = ns.WorkspaceTriggers
        if not Tr.KNOWN[c.event] then return nil, "condition event " .. tostring(c.event) end
        if c.seconds ~= nil and not (isNumber(c.seconds) and c.seconds >= 1 and c.seconds <= Tr.MAX_SECONDS) then return nil, "condition seconds" end
        if c.over ~= nil and not (c.event == "loot" and isNumber(c.over) and c.over >= 0) then return nil, "condition over" end
        if c.quality ~= nil and not (c.event == "loot" and isNumber(c.quality) and c.quality >= 0 and c.quality <= 5 and c.quality % 1 == 0) then return nil, "condition quality 0-5" end
        return true
    end
    if c.target ~= nil then
        local ok, why = only("target")
        if not ok then return nil, why end
        if type(c.target) ~= "string" or c.target == "" or #c.target > 60 then return nil, "condition target" end
        return true
    end
    if c.timer ~= nil then
        local ok, why = only("timer")
        if not ok then return nil, why end
        if c.timer ~= true and not (type(c.timer) == "string" and c.timer:find("^[%a%d_][%w_%-]*$") and #c.timer <= 40) then
            return nil, "condition timer"
        end
        return true
    end
    if c.value ~= nil then
        local ok, why = only("value", "op", "to", "between")
        if not ok then return nil, why end
        local v = c.value
        if v ~= "self" then
            if type(v) ~= "table" then return nil, "condition value" end
            if v.game ~= nil then
                for k in pairs(v) do if k ~= "game" then return nil, "condition value" end end
                if not Cn.GAME[v.game] then return nil, "condition game " .. tostring(v.game) end
            else
                local unit, err = ns.WorkspaceQuery.check(v, defs)
                if not unit then return nil, "condition formula: " .. tostring(err) end
            end
        end
        if c.between ~= nil then
            if c.op ~= nil or c.to ~= nil then return nil, "condition between" end
            local b = c.between
            if type(b) ~= "table" or #b ~= 2 or not isNumber(b[1]) or not isNumber(b[2]) or b[1] >= b[2] then return nil, "condition between" end
            for k in pairs(b) do if k~=1 and k~=2 then return nil,"condition between" end end
            return true
        end
        local goal = type(c.to) == "table" and c.to
        if goal then
            for k in pairs(goal) do if k ~= "var" then return nil, "condition to" end end
            if not validName(goal.var) then return nil, "condition to" end
        end
        if not Cn.OPS[c.op] or not (isNumber(c.to) or goal) then return nil, "condition op" end
        return true
    end
    return nil, "condition kind"
end

-- ctx = {self = number|nil, defs, range, scope, cache = {}}
local function valueOf(v, ctx)
    if v == "self" then return ctx.self end
    if type(v) == "table" and v.game then
        local g = Cn.GAME[v.game]
        return g and g[1]() or nil
    end
    ctx.cache = ctx.cache or {}
    local key = v
    if ctx.cache[key] == nil then
        local r = ns.WorkspaceQuery.evaluate(v, ctx.defs, ctx.range, ctx.scope)
        ctx.cache[key] = r and isNumber(r.value) and r.value or false
    end
    return ctx.cache[key] or nil
end
function Cn.eval(c, ctx)
    ctx = ctx or {}
    if type(c) ~= "table" then return false end
    if c.all then
        for _, sub in ipairs(c.all) do if not Cn.eval(sub, ctx) then return false end end
        return true
    end
    if c.any then
        for _, sub in ipairs(c.any) do if Cn.eval(sub, ctx) then return true end end
        return false
    end
    if c["not"] ~= nil then return not Cn.eval(c["not"], ctx) end
    if c.variable then
        local value=Cn.get(ctx.workspace,c.variable,ctx.def)
        if c.equals==nil then return value~=nil end
        if c.equals==false then return value==nil end
        return value==c.equals
    end
    if c.state then
        local reader = Cn.STATES[c.state]
        local on = reader and reader() or false
        if c.is == false then return not on end
        return on
    end
    if c.event then return ns.WorkspaceTriggers.active(c) end
    if c.target then
        local name = call(UnitName, "target")
        return type(name) == "string" and name:lower() == c.target:lower()
    end
    if c.timer ~= nil then
        local I = ns.WorkspaceIntervals
        if not I then return false end
        if c.timer == true then return I.anyRunning() end
        local cur = I.current(c.timer)
        -- R4-290: also the name of a stopwatch on a surface
        local K = ns.WorkspaceControls
        local p = not cur and K and K.find(ctx and ctx.workspace, c.timer, ctx and ctx.def)
        if p and p.control == "stopwatch" then cur = K.watchRun(p) end
        return cur ~= nil and cur.state == "running"
    end
    if c.value ~= nil then
        local v = valueOf(c.value, ctx)
        if not isNumber(v) then return false end
        if c.between then return v >= c.between[1] and v < c.between[2] end
        local to, op = c.to, c.op
        -- {"var":NAME}, or the number the controls already put in ({"const":N})
        if type(to) == "table" then
            if to.const ~= nil then to = to.const else to = Cn.get(ctx.workspace, to.var, ctx.def) end
        end
        -- a goal without a value (or put in by the controls as nothing) never warns
        if not isNumber(to) then return false end
        if op == "lt" then return v < to elseif op == "le" then return v <= to
        elseif op == "gt" then return v > to elseif op == "ge" then return v >= to
        elseif op == "eq" then return v == to else return v ~= to end
    end
    return false
end

-- Does a condition read the value of its own card? Everything else can be answered before the card is computed.
function Cn.needsSelf(c)
    if type(c) ~= "table" then return false end
    if c.value == "self" then return true end
    if c["not"] then return Cn.needsSelf(c["not"]) end
    for _, sub in ipairs(c.all or c.any or {}) do if Cn.needsSelf(sub) then return true end end
    return false
end

-- QA-128: "When to show" in plain choices (UI/WorkspaceWhen.lua). A selection is {all=true|nil, states={city=true},
-- events={loot=true}, over=COPPER, seconds=N|nil}. "nocombat" is the state combat turned around.
Cn.WHEN_STATES = {"city", "world", "battleground", "dungeon", "raidinstance", "group", "combat", "nocombat", "auction"}
Cn.WHEN_LABELS = {
    city = {"in einer Hauptstadt", "in a capital city"}, world = {"unterwegs", "out in the world"},
    battleground = {"auf einem Schlachtfeld", "on a battleground"}, dungeon = {"in einem Dungeon", "in a dungeon"},
    raidinstance = {"in einem Schlachtzugsdungeon", "in a raid dungeon"}, group = {"in einer Gruppe", "in a group"},
    combat = {"im Kampf", "in combat"}, nocombat = {"außerhalb des Kampfes", "out of combat"},
    auction = {"im Auktionshaus", "at the auction house"},
    target = {"Spieler anvisiert", "player targeted"},
    ["player-kill"] = {"Spieler besiegt", "player defeated"}, loot = {"wertvolle Beute", "valuable loot"},
    ["boss-kill"] = {"Boss besiegt", "boss defeated"}, ["level-up"] = {"Stufenaufstieg", "level up"},
    ["quest-done"] = {"Quest abgegeben", "quest turned in"}, death = {"eigener Tod", "own death"},
}
-- R4-295: the names of the game's rarities
Cn.RARITY = {{"Schlecht", "Poor"}, {"Gewöhnlich", "Common"}, {"Selten", "Uncommon"}, {"Rar", "Rare"}, {"Episch", "Epic"}, {"Legendär", "Legendary"}}
function Cn.build(w)
    local states, events = {}, {}
    for _, id in ipairs(Cn.WHEN_STATES) do
        if w.states[id] then states[#states + 1] = id == "nocombat" and {state = "combat", is = false} or {state = id} end
    end
    for _, id in ipairs(ns.WorkspaceTriggers.EVENTS) do
        if w.events[id] then events[#events + 1] = {event = id, seconds = w.seconds, over = id == "loot" and (w.over or 0) or nil, quality = id == "loot" and w.quality or nil} end
    end
    local every = w.all and #states > 0
    if every and #events > 1 then states[#states + 1] = {any = events}
    else for _, e in ipairs(events) do states[#states + 1] = e end end
    if #states <= 1 then return states[1] end
    if every then return {all = states} end
    return {any = states}
end
-- The selection of a condition, or nil when it was written by hand and has no plain form.
function Cn.simple(c)
    local w = {states = {}, events = {}}
    if c == nil then return w end
    local first = true
    local function leaf(x)
        if type(x) ~= "table" then return false end
        if x.state then
            local id = x.state
            if x.is == false then id = id == "combat" and "nocombat" or nil end
            for _, known in ipairs(Cn.WHEN_STATES) do if known == id then w.states[id] = true; return true end end
            return false
        end
        if not x.event or (not first and w.seconds ~= x.seconds) then return false end
        first, w.seconds = false, x.seconds
        w.events[x.event] = true
        if x.event == "loot" then w.over, w.quality = x.over or 0, x.quality end
        return true
    end
    if c.all then
        w.all = true
        for i, sub in ipairs(c.all) do
            if sub.any and i == #c.all then
                for _, e in ipairs(sub.any) do if not e.event or not leaf(e) then return nil end end
            elseif not leaf(sub) then return nil end
        end
        return w
    end
    for _, sub in ipairs(c.any or {c}) do if not leaf(sub) then return nil end end
    return w
end
-- One sentence for the player; money: function(copper) -> text
function Cn.describe(c, lang, money)
    local i = lang == "en" and 2 or 1
    if c == nil then return ({"immer", "always"})[i] end
    local w = Cn.simple(c)
    if not w then return ({"eigene Bedingung", "custom condition"})[i] end
    local states, events = {}, {}
    for _, id in ipairs(Cn.WHEN_STATES) do if w.states[id] then states[#states + 1] = Cn.WHEN_LABELS[id][i] end end
    local lingering
    for _, id in ipairs(ns.WorkspaceTriggers.EVENTS) do
        if id == "target" and w.events[id] then
            -- QA-146: holds while targeted; the seconds run from losing the target
            lingering = w.seconds and (({"solange ein Spieler im Ziel ist und %d Sekunden danach", "while a player is targeted and %d seconds after"})[i]):format(w.seconds)
                or ({"solange ein Spieler im Ziel ist", "while a player is targeted"})[i]
        elseif w.events[id] then
            local text = Cn.WHEN_LABELS[id][i]
            if id == "loot" and (w.over or 0) > 0 and money then text = text .. ({" ab ", " from "})[i] .. money(w.over) end
            if id == "loot" and w.quality then text = text .. ({", mindestens ", ", at least "})[i] .. Cn.RARITY[w.quality + 1][i] end
            events[#events + 1] = text
        end
    end
    local OR, AND = ({" oder ", " or "})[i], ({" und ", " and "})[i]
    local parts = {}
    if #states > 0 then parts[1] = table.concat(states, w.all and AND or OR) end
    if #events > 0 then
        local list = table.concat(events, OR)
        parts[#parts + 1] = w.seconds and (({"%d Sekunden nach: %s", "for %d seconds after: %s"})[i]):format(w.seconds, list)
            or (({"dauerhaft nach: %s", "permanently after: %s"})[i]):format(list)
    end
    if lingering then parts[#parts + 1] = lingering end
    return table.concat(parts, w.all and AND or OR)
end

-- RULES = [{"when":CONDITION,"style":{background,border,text,accent:"#rrggbb", alpha:0-100, icon:ICON,
--   hide:true, caption:TEXT}}]: every matching rule applies in order, later ones win.
Cn.STYLE_COLORS = {background = true, border = true, text = true, accent = true}
-- R4-230 Block 40: a sound when a warning starts (never anything in the game); name -> sound kit
Cn.SOUNDS = {warning = {"RAID_WARNING", 8959}, alarm = {"ALARM_CLOCK_WARNING_3", 12889}, ping = {"MAP_PING", 3175}}
Cn.SOUND_ORDER = {"warning", "alarm", "ping"}
function Cn.play(name)
    local kit = Cn.SOUNDS[name]
    if not kit or type(PlaySound) ~= "function" then return false end
    local id = type(SOUNDKIT) == "table" and SOUNDKIT[kit[1]] or kit[2]
    return pcall(PlaySound, id, "Master") and true or false
end
-- the rules that matched now and not before (signatures of Cn.apply)
function Cn.started(rules, before, now)
    local old, out = {}, {}
    for i in tostring(before or ""):gmatch("%d+") do old[tonumber(i)] = true end
    for i in tostring(now or ""):gmatch("%d+") do
        local rule = rules and rules[tonumber(i)]
        if not old[tonumber(i)] and rule then out[#out + 1] = rule end
    end
    return out
end
-- ... of them, those that bring a sound
function Cn.newSounds(rules, before, now)
    local old, out = {}, {}
    for i in tostring(before or ""):gmatch("%d+") do old[tonumber(i)] = true end
    for i in tostring(now or ""):gmatch("%d+") do
        local rule = rules and rules[tonumber(i)]
        if not old[tonumber(i)] and rule and rule.style.sound then out[#out + 1] = rule.style.sound end
    end
    return out
end
function Cn.checkRules(rules, defs)
    if type(rules) ~= "table" or #rules < 1 or #rules > Cn.MAX_RULES then return nil, "rules" end
    for k in pairs(rules) do if type(k) ~= "number" or k < 1 or k > #rules or k % 1 ~= 0 then return nil, "rules" end end
    local out = {}
    for i, rule in ipairs(rules) do
        if type(rule) ~= "table" then return nil, "rule " .. i end
        for k in pairs(rule) do if k ~= "when" and k ~= "style" and k ~= "do" and k ~= "always" then return nil, "rule key " .. tostring(k) end end
        local ok, why = Cn.check(rule.when, defs)
        if not ok then return nil, "rule " .. i .. ": " .. tostring(why) end
        -- R4-230 Block 41: actions when the rule starts to hold (own entries, values, stopwatches; never the game)
        local actions
        if rule["do"] ~= nil then
            local K = ns.WorkspaceControls
            local why2
            actions, why2 = K and K.checkActions(rule["do"])
            if not actions then return nil, "rule " .. i .. " do: " .. tostring(why2) end
        end
        -- R4-230d: looked at even while the element is not on the screen (UI/WorkspaceWatch.lua)
        if rule.always ~= nil and type(rule.always) ~= "boolean" then return nil, "rule " .. i .. ": always" end
        local st = rule.style
        if st == nil and actions then st = {} end
        if type(st) ~= "table" or (next(st) == nil and not actions) then return nil, "rule " .. i .. ": style" end
        local clean = {}
        for k, v in pairs(st) do
            if Cn.STYLE_COLORS[k] then
                if type(v) ~= "string" or not v:match("^#%x%x%x%x%x%x$") then return nil, "rule style " .. k end
                clean[k] = v:lower()
            elseif k == "parts" then
                if type(v)~="table" or not next(v) then return nil,"rule parts" end
                clean.parts={}
                for id,part in pairs(v) do
                    if type(id)~="string" or not (ns.WorkspaceParts.TEXT[id] or ns.WorkspaceParts.INNER_ID[id] or id=="chart" or id=="axis" or id:match("^label[1-8]$") or id:match("^value[1-6]$") or id:match("^p[1-9]%d?%d?$"))
                        or type(part)~="table" or not next(part) then return nil,"rule part" end
                    for prop,x in pairs(part) do
                        if prop=="color" then
                            if type(x)~="string" or not x:match("^#%x%x%x%x%x%x$") then return nil,"rule part color" end
                        elseif prop~="hide" or type(x)~="boolean" then return nil,"rule part style" end
                    end
                    clean.parts[id]=ns.WorkspaceSpec.copy(part)
                end
            elseif k == "alpha" then
                if not isNumber(v) or v < 0 or v > 100 or v % 1 ~= 0 then return nil, "rule style alpha" end
                clean.alpha = v
            elseif k == "hide" then
                if v ~= true then return nil, "rule style hide" end
                clean.hide = true
            elseif k == "blink" then
                if type(v) ~= "boolean" then return nil, "rule style blink" end
                clean.blink = v or nil
            elseif k == "icon" then
                local L = ns.WorkspaceLayout
                local known = false
                for _, id in ipairs(L and L.ICONS or {}) do if id == v then known = true end end
                if not known then return nil, "rule style icon" end
                clean.icon = v
            elseif k == "sound" then
                if not Cn.SOUNDS[v] then return nil, "rule style sound: warning/alarm/ping" end
                clean.sound = v
            elseif k == "caption" then
                if type(v) ~= "string" or #v > Cn.MAX_CAPTION or v:find("[\1-\31|]") then return nil, "rule style caption" end
                clean.caption = v
            else
                return nil, "rule style " .. tostring(k)
            end
        end
        out[i] = {when = ns.WorkspaceSpec.copy(rule.when), style = clean, ["do"] = actions, always = rule.always or nil}
    end
    return out
end
-- The style of all matching rules (later wins) and a signature to notice changes.
function Cn.apply(rules, ctx)
    local style, hits = {}, {}
    for i, rule in ipairs(rules or {}) do
        if Cn.eval(rule.when, ctx) then
            hits[#hits + 1] = i
            for k, v in pairs(rule.style) do
                if k=="parts" then
                    style.parts=style.parts or {}
                    for id,part in pairs(v) do
                        local dest=style.parts[id] or {}
                        for prop,x in pairs(part) do dest[prop]=x end
                        style.parts[id]=dest
                    end
                else style[k]=v end
            end
        end
    end
    return style, table.concat(hits, ",")
end
-- Does a definition need regular re-evaluation (game states, targets, stopwatches, game values)?
function Cn.live(def)
    if type(def) ~= "table" then return false end
    if def.rules ~= nil or def.visible ~= nil or def.interaction ~= nil then return true end
    for _, p in ipairs(type(def.canvas) == "table" and def.canvas.items or {}) do if p.visible then return true end end
    return false
end
