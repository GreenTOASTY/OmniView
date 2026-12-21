-- OmniView - (c) 2026 GreenTOASTY - MIT License
-- R4-230 Block 39 (owner 21.12.2026: "anständig frei konfigurierbare Schaltflächen"): the player's own entries.
-- Buttons add, change and delete them; a value given at the click stays as it was then (a snapshot, e.g. the
-- earnings of a run with the prices at its stop). Entries belong to named lists and feed the source "own_entries".
-- Stored per account in OmniViewDB.entries. Nothing in the game is automated.
local _, ns = ...
local O = {MAX=2000, MAX_TEXT=200, MAX_LIST=40, version=0}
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
function O.clean(text, limit)
    text = tostring(text or ""):gsub("[%c|]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    if #text > limit then text = text:sub(1, limit) end
    return text
end
local function number(v) return type(v) == "number" and v == v and math.abs(v) <= 1e15 and v or nil end

function O.add(list, text, value, done, at)
    local d = db()
    list = O.clean(list, O.MAX_LIST)
    if list == "" then return nil end
    -- the oldest entries make room; the list never grows without bound
    while #d.list >= O.MAX do table.remove(d.list, 1) end
    local t = at or now()
    local rec = {id = d.next, list = list, text = O.clean(text, O.MAX_TEXT), value = number(value), done = done == true or nil,
        t = t, changed = t, actor = actor()}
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
    if fields.toggle then rec.done = not rec.done or nil
    elseif fields.done ~= nil then rec.done = fields.done == true or nil end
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
    if cache and cache.version == O.version then return cache.list end
    local out = {}
    for _, rec in ipairs(db().list) do
        out[#out + 1] = {t = rec.t, seq = rec.id, id = rec.id, list = rec.list, text = rec.text ~= "" and rec.text or nil, value = rec.value,
            done = rec.done == true, changed = rec.changed,
            actor = ns.WorkspaceProvider and ns.WorkspaceProvider.character(rec.actor) or rec.actor}
    end
    cache = {version = O.version, list = out}
    return out
end
