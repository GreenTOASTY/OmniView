-- OmniView - (c) 2026 GreenTOASTY - MIT License
-- R4-230 Block 39 (owner 21.12.2026: "anständig frei konfigurierbare Schaltflächen"): the player's own entries.
-- Buttons add, change and delete them; a value given at the click stays as it was then (a snapshot, e.g. the
-- earnings of a run with the prices at its stop). Entries belong to named lists and feed the source "own_entries".
-- Stored per account in OmniViewDB.entries. Nothing in the game is automated.
local _, ns = ...
local O = {MAX=2000, MAX_TEXT=200, MAX_LIST=40, MAX_GOALS=50, version=0}
ns.WorkspaceOwnEntries = O

local function now() return (time or os.time)() end
local function db()
    OmniViewDB = OmniViewDB or {}
    local d = OmniViewDB.entries
    if type(d) ~= "table" or type(d.list) ~= "table" then
        d = {next = 1, list = {}}
        OmniViewDB.entries = d
    end
    if type(d.next) ~= "number" then d.next = #d.list + 1 end
    return d
end
local function changed() O.version = O.version + 1 end
local function actor()
    local J = ns.ReloadedJournal
    return J and type(J.actor) == "number" and J.actor or nil
end
-- R4-271: where the player stood at the click, as a share of the map (0 to 1) like every other place
local function place()
    local M = C_Map
    if not (M and M.GetBestMapForUnit) then return end
    local function read(fn, ...)
        if type(fn) ~= "function" then return end
        local ok, a, b = pcall(fn, ...)
        if not ok or type(issecretvalue) == "function" and (issecretvalue(a) or issecretvalue(b)) then return end
        return a, b
    end
    local map = read(M.GetBestMapForUnit, "player")
    if type(map) ~= "number" then return end
    local pos = read(M.GetPlayerMapPosition, map, "player")
    local x, y = read(type(pos) == "table" and pos.GetXY, pos)
    if type(x) ~= "number" or type(y) ~= "number" or x < 0 or y < 0 or x > 1 or y > 1 or x == 0 and y == 0 then return map end
    return map, math.floor(x * 10000 + 0.5) / 10000, math.floor(y * 10000 + 0.5) / 10000
end
function O.clean(text, limit)
    text = tostring(text or ""):gsub("[\1-\31|]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #text > limit then text = text:sub(1, limit) end
    return text
end
local function number(v) return type(v) == "number" and v == v and math.abs(v) <= 1e15 and v or nil end

-- R4-230b (owner 21.12.2026): an entry with a goal counts by itself what a formula finds since the entry was made.
-- goal: {goal=number, count=FORMULA with all controls put in, actor=character or nil for all}
local busy
-- R4-281: an item with a goal but nothing to count: how many are in bags and bank now
function O.stock(rec)
    local P = ns.WorkspaceProvider
    return rec.item and P and P.owned and P.owned(rec.item) or nil
end
function O.isDone(rec)
    if rec.done then return true end
    return rec.goal ~= nil and rec.count == nil and (O.stock(rec) or 0) >= rec.goal
end
local function counted(rec)
    if rec.done and rec.have then return rec.have end
    -- a goal may count own entries too; while it does, entries have no progress of their own
    if busy == now() or not ns.WorkspaceQuery then return nil end
    busy = now()
    local res = ns.WorkspaceQuery.evaluate(rec.count, nil, {from = rec.t}, rec.who and {actor = rec.who} or nil)
    busy = nil
    if type(res) ~= "table" or res.status == "indexing" then return nil end
    return number(res.value) or 0
end
-- R4-238: about = {item=, spell=}: what the entry stands for. replace: an older entry of the same list about the same
-- thing (or with the same text) makes room, so a list keeps one row per thing.
local function same(rec, list, text, about)
    if rec.list ~= list then return false end
    if about.item or about.spell then return rec.item == about.item and rec.spell == about.spell end
    return not rec.item and not rec.spell and rec.text == text
end
-- from: only entries made since then; whole: every entry of the list; done (true/false): only finished or only open ones
function O.forget(list, text, about, from, whole, done)
    list, text, about = O.clean(list, O.MAX_LIST), O.clean(text, O.MAX_TEXT), about or {}
    local all, any = db().list, false
    for i = #all, 1, -1 do if (whole and all[i].list == list or not whole and same(all[i], list, text, about)) and (done == nil or O.isDone(all[i]) == done) and (not from or all[i].t >= from) then table.remove(all, i); any = true end end
    if any then changed() end
    return any
end
function O.add(list, text, value, done, at, goal, about, replace)
    local d = db()
    list = O.clean(list, O.MAX_LIST)
    if list == "" then return nil end
    -- the oldest entries make room; the list never grows without bound
    while #d.list >= O.MAX do table.remove(d.list, 1) end
    about = about or {}
    if replace then O.forget(list, text, about) end
    local t = at or now()
    local rec = {id = d.next, list = list, text = O.clean(text, O.MAX_TEXT), value = number(value), done = done == true or nil,
        t = t, changed = t, actor = actor(), item = number(about.item), spell = number(about.spell)}
    if type(goal) == "table" and number(goal.goal) and goal.goal > 0 then
        rec.goal, rec.count, rec.who = goal.goal, goal.count, goal.actor
    end
    if not at then rec.map, rec.x, rec.y = place() end
    d.next = d.next + 1
    d.list[#d.list + 1] = rec
    changed()
    return rec
end
function O.find(id)
    for _, rec in ipairs(db().list) do if rec.id == id then return rec end end
end
-- fields: text, value, done (true/false), toggle=true flips done
function O.update(id, fields)
    local rec = O.find(id)
    if not rec then return false end
    if fields.text ~= nil then rec.text = O.clean(fields.text, O.MAX_TEXT) end
    if fields.value ~= nil then rec.value = number(fields.value) end
    local before = rec.done
    if fields.toggle then rec.done = not rec.done or nil
    elseif fields.done ~= nil then rec.done = fields.done == true or nil end
    -- ticked by hand: the count stops there; taken back: it goes on, and only the player ends it then
    if rec.goal and (rec.count or rec.item) and rec.done ~= before then
        if rec.done then rec.done = nil; rec.have = counted(rec); rec.done = true
        else rec.have = nil; rec.hand = true end
    end
    rec.changed = now()
    changed()
    return true
end
function O.delete(id)
    local list = db().list
    for i, rec in ipairs(list) do
        if rec.id == id then table.remove(list, i); changed(); return true end
    end
    return false
end
function O.text(id)
    local rec = O.find(id)
    return rec and rec.text or nil
end
-- Records of the source "own_entries": t is the moment of the entry
local cache
function O.records()
    local P = ns.WorkspaceProvider
    local data = P and P.state and P.state.version or 0
    if cache and cache.version == O.version and (not cache.open or cache.data == data) then return cache.list end
    local nested = busy == now()
    local have, open, goals = {}, false, 0
    local list = db().list
    for i = #list, 1, -1 do
        local rec = list[i]
        -- what is in the bags changes without a change of the list
        if rec.item then open = true end
        if rec.goal and rec.item and rec.count == nil then have[rec.id] = O.stock(rec)
        elseif rec.goal and type(rec.count) == "table" then
            if rec.done then have[rec.id] = rec.have
            elseif goals < O.MAX_GOALS then
                goals, open = goals + 1, true
                local n = counted(rec)
                have[rec.id] = n
                if n and n >= rec.goal and not rec.hand then
                    rec.done, rec.have, rec.reached, rec.changed = true, n, now(), now()
                    changed()
                end
            end
        end
    end
    local out = {}
    for _, rec in ipairs(db().list) do
        out[#out + 1] = {t = rec.t, seq = rec.id, id = rec.id, list = rec.list, text = rec.text ~= "" and rec.text or nil, value = rec.value,
            done = O.isDone(rec), stock = O.stock(rec), changed = rec.changed, item = rec.item, spell = rec.spell, map = rec.map, x = rec.x, y = rec.y, goal = rec.goal, progress = have[rec.id], reached = rec.reached,
            percent = rec.goal and have[rec.id] and math.floor(math.min(100, have[rec.id] / rec.goal * 100)) or nil,
            actor = ns.WorkspaceProvider and ns.WorkspaceProvider.character(rec.actor) or rec.actor}
    end
    if not nested then cache = {version = O.version, data = data, open = open, list = out} end
    return out
end
