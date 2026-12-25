local addon, ns = ...
local Store = ns.JournalStore
local Runtime = {status="waiting", errors=0, subscribers={}, types={}}
ns.ReloadedJournal = Runtime

local schemas = {
    {"identity.actor@1", {"guid:text?","name:text?","realm:text?","region:int?","faction:text?","guidStatus:text"}},
    {"identity.observed@1", {"guid:text?","name:text?","realm:text?","region:int?","faction:text?","guidStatus:text"}},
    {"session.started@1", {"build:text","interface:int","addon:text","locale:text?"}},
    {"session.ended@1", {"reason:text"}},
    {"coverage.gap@1", {"previous:ref","reason:text","lastSeen:int?"}},
}

local function restricted(value)
    return (type(issecretvalue) == "function" and issecretvalue(value))
        or (type(canaccessvalue) == "function" and not canaccessvalue(value))
end

local function read(fn, expected, ...)
    if type(fn) ~= "function" then return nil, "missing" end
    local ok, value = pcall(fn, ...)
    if not ok then return nil, "error" end
    if restricted(value) then return nil, "restricted" end
    if type(value) ~= expected or value == "" then return nil, "unavailable" end
    return value, "observed"
end

local function now()
    return read(time, "number")
end

local function readPlayer()
    local guid, guidStatus = read(UnitGUID, "string", "player")
    return {guid=guid, guidStatus=guidStatus, name=read(UnitName,"string","player"),
        realm=read(GetRealmName,"string"), region=read(GetCurrentRegion,"number"),
        faction=read(UnitFactionGroup,"string","player")}
end

local function equalIdentity(a, b)
    for _, key in ipairs({"guid","guidStatus","name","realm","region","faction"}) do
        if a[key] ~= b[key] then return false end
    end
    return true
end

local function remember(self, seq, kind, journal)
    if kind == "identity.actor@1" or kind == "identity.observed@1" then
        local event = journal:Get(seq)
        local id = self.characters:Add(kind == "identity.actor@1" and seq or event.actor,event.fields)
        self.alias[id] = event.fields
        for other in pairs(self.alias) do
            if self.characters:Of(other) ~= other then self.alias[other] = nil end
        end
    elseif kind == "session.started@1" or kind == "session.ended@1" then
        local event = journal:Get(seq)
        self.lastSession = kind == "session.started@1" and seq or event.session
        self.closed = kind == "session.ended@1"
        self.lastSeen = event.observedAt
    end
end

local function fail(self, reason, kind, detail)
    self.errors = self.errors + 1
    self.lastError = reason
    if ns.Diag and reason ~= "adapter-error" then
        ns.Diag.error("journal", "%s%s%s", tostring(reason), kind and (" " .. tostring(kind)) or "",
            detail and (" " .. tostring(detail)) or "")
    end
end

-- Modules may declare their type during TOC loading, before SavedVariables
-- are available. Archived types remain readable after a producer is removed.
function Runtime:RegisterType(key, source, fields)
    local def, reason = Store.Definition(key,source,fields)
    if not def then return nil,reason end
    local old = self.types[key]
    if old then
        if old.source ~= source or #old.fields ~= #fields then return nil,"schema-conflict" end
        for i, f in ipairs(fields) do
            if old.fields[i] ~= f then return nil,"schema-conflict" end
        end
        return true
    end
    if self.store then
        local ok, err = self.store:Register(key,source,fields)
        if not ok then return nil,err end
    end
    self.types[key] = def
    return true
end

-- R4-171 step 32.4: a list that is word for word the same as an earlier one (see Store.lua, "SAME")
assert(Runtime:RegisterType(Store.SAME,"omniview.core",{"of:ref"}))
for _, spec in ipairs(schemas) do
    assert(Runtime:RegisterType(spec[1],"omniview.core",spec[2]))
end

function Runtime:Emit(kind, fields, at, session, actor)
    if self.status ~= "ready" or self.loggingOut then return nil, "unavailable" end
    if restricted(kind) or type(kind) ~= "string" or not self.types[kind] then return nil, "inactive-type" end
    -- P6.4: types the player switched off are not written; history stays untouched.
    local filter = ns.Recording
    if filter and not filter.enabled(kind) then return nil, "recording-off" end
    if not restricted(session) and session == nil then session = self.active end
    if not restricted(actor) and actor == nil then actor = self.actor end
    local seq, err, detail = self.store:Append(kind,fields,at,session,actor)
    -- A row whose required context was not written because its type is switched off is filtered,
    -- not an error.
    if not seq and filter and (err == "required" or err == "context") and filter.filtering() then
        return nil, "recording-off"
    end
    if not seq then fail(self,err,kind,detail); return nil, err end
    if ns.JournalStats then pcall(ns.JournalStats.add,seq,kind,fields,at,session,actor) end
    if ns.WorkspaceProvider then pcall(ns.WorkspaceProvider.add,seq,kind,fields,at,session,actor) end
    if ns.StateStream then pcall(ns.StateStream.observe,kind,fields) end
    return seq
end

-- A character-local marker is only a hint into this exact stream. Never
-- overwrite a foreign/future marker or merge conflicting known GUIDs.
local function characterMarker(char)
    if type(char) ~= "table" then return nil end
    local marker = char.reloaded
    if marker == nil then return nil, true end
    if type(marker) == "table" and marker.version == 1 then return marker, true end
    return nil, false
end

-- R4-192: the first number of the character behind a number from a row (one character may have several).
function Runtime:Character(id)
    return self.characters and type(id)=="number" and self.characters:Of(id) or id
end

function Runtime:Start(fields, at)
    if self.active or self.status ~= "ready" then return end
    local marker, writable = characterMarker(OmniViewDBChar)
    local actor = fields.guid and self.characters:Find(fields)
    if not actor and marker and marker.stream == self.store.data.stream and type(marker.actor) == "number" then
        local known = self:Character(marker.actor)
        local info = self.characters.info[known]
        if info and (not fields.guid or not info.guid) then actor = known end
    end
    actor = actor or self.characters:Find(fields)
    if not actor then
        actor = self:Emit("identity.actor@1",fields,at)
        if not actor then return end
        remember(self,actor,"identity.actor@1",self.store)
    elseif not equalIdentity(self.alias[actor],fields) then
        local seq = self:Emit("identity.observed@1",fields,at,0,actor)
        if not seq then return end
        remember(self,seq,"identity.observed@1",self.store)
    end
    -- P6.3: a different stream remembered by this character hints at an account file the game rejected
    self.previousStream = marker and marker.stream or nil
    if writable then OmniViewDBChar.reloaded = {version=1,stream=self.store.data.stream,actor=actor} end
    if self.lastSession then
        local gap = {previous=self.lastSession, lastSeen=self.lastSeen,
            reason=self.closed and "between-sessions" or "unclosed-session"}
        if not self:Emit("coverage.gap@1",gap,at,0,actor) then return end
    end
    local before = self.store.plainBytes and self.store.plainBytes+self.store.packedBytes or self.store.bytes
    local session = self:Emit("session.started@1", {build=self.build,interface=self.interface,
        addon=ns.constants.VERSION,locale=read(GetLocale,"string")},at,0,actor)
    if session then
        self.active, self.actor, self.lastSession, self.lastSeen, self.closed = session, actor, session, at, false
        self.sessionBytes = before
        self:Dispatch("OMNIVIEW_SESSION_STARTED")
    end
end

function Runtime:Finish()
    self.pending = nil
    if ns.JournalPacking and self.store then ns.JournalPacking.logout(self.store) end
    if not self.active then self.loggingOut = true; return end
    local at = now()
    if self:Emit("session.ended@1",{reason="logout-or-reload"},at,self.active,self.actor) then
        self.lastSeen, self.closed = at, true
    end
    self.active, self.actor = nil, nil
    self.loggingOut = true
end

function Runtime:Open()
    if self.status ~= "waiting" then return end
    -- SavedVariables are nil on first install. Leave an existing invalid value for Store.Open to report.
    if OmniViewDB == nil then OmniViewDB = {} end
    local ok, version, build, _, interface = pcall(GetBuildInfo)
    if ok and not restricted(build) and type(build)=="string" and build:match("^%d+$") then
        self.detectedBuild = build
    end
    -- R4-145 (owner 16.12.2026): no version keeps OmniView from recording. Every query and event is guarded on its
    -- own; unreviewedBuild only tells Journal/Health.lua to look for what an update has taken away.
    if not ok or restricted(version) or type(version) ~= "string" then version = "?" end
    if not ok or restricted(interface) or type(interface) ~= "number" or interface ~= math.floor(interface) or interface < 0 then interface = 0 end
    self.detectedBuild = self.detectedBuild or "?"
    build = self.detectedBuild
    self.unreviewedBuild = version ~= "1.60.1" or interface ~= 16001 or (build ~= "71346" and build ~= "71427")
    self.build, self.interface = build, interface
    self.characters, self.alias = Store.Characters(), {}
    self.status = "checking"
    self.startedAt = type(GetTime) == "function" and GetTime() or nil
    local stream = string.format("dr-%s-%08x-%08x-%08x",tostring(now() or 0),
        math.random(0,0xffffff),math.random(0,0xffffff),math.random(0,0xffffff))
    local timer = C_Timer and C_Timer.After
    local measure = type(debugprofilestop) == "function" and debugprofilestop
    -- Ü1.65: signals before "ready" are lost, so startup must be short. While the loading screen is up
    -- nothing is drawn and a large slice costs no smoothness; afterwards a few milliseconds per frame.
    -- Without a clock the old fixed 256-row step stays.
    -- 25.12.2026: 40 -> 250 ms behind the loading screen; every signal before "ready" is lost (measured: up to 1,568).
    -- Not more: a single run of 284 ms is proven to be fine in the game.
    local HIDDEN, SHOWN = 250, 4
    local started = measure and measure()
    self.startSteps = 0
    local worker = coroutine.create(function()
        local slice = measure and measure()
        -- 14.12.2026 (Orgrimmar, first 30 s at 20-30 FPS): a packed segment (2,000 rows) was decoded in one
        -- frame, some 40 times in a row. The decoder now asks here every 32 rows whether the frame is used up.
        local function pause()
            if timer and measure and measure()-slice >= (self.inWorld and SHOWN or HIDDEN) then
                if ns.Economy and ns.Economy.cost then ns.Economy.cost("journal-open",slice,measure()) end
                coroutine.yield()
                slice = measure()
            end
        end
        local function rebuild(seq, kind, journal)
            remember(self,seq,kind,journal)
            if ns.ItemJournal then ns.ItemJournal.index(seq,kind,journal) end
            if timer and seq % 16 == 0 then
                local budget = self.inWorld and SHOWN or HIDDEN
                if (measure and measure()-slice >= budget) or (not measure and seq % 256 == 0) then
                    if measure and ns.Economy and ns.Economy.cost then ns.Economy.cost("journal-open",slice,measure()) end
                    coroutine.yield()
                    slice = measure and measure()
                end
            end
        end
        local journal, err = Store.Open(OmniViewDB,stream,rebuild,timer and measure and pause or nil)
        if not journal then self.status = "read-only"; fail(self,err); return end
        for key, def in pairs(self.types) do
            local registered, why = journal:Register(key,def.source,def.fields,true)
            if not registered then self.status="read-only"; fail(self,why); return end
        end
        for key, def in pairs(self.types) do journal:Register(key,def.source,def.fields) end
        self.store, self.status = journal, "ready"
        self.startMs = started and math.floor(measure()-started+0.5) or nil
        if ns.Diag then ns.Diag.info("journal", "ready size=%s base=%s version=%s steps=%d ms=%s dropped=%d", tostring(journal.size), tostring(journal.base), tostring(journal.data and journal.data.version), self.startSteps or 0, tostring(self.startMs), self.droppedEarly or 0) end
        if ns.JournalStats then pcall(ns.JournalStats.attach,journal) end
        if ns.JournalPacking then pcall(ns.JournalPacking.schedule) end
        if ns.WorkspaceProvider and ns.WorkspaceProvider.startEarly then pcall(ns.WorkspaceProvider.startEarly) end
        if self.pending then
            local pending = self.pending
            self.pending = nil
            self:Start(pending.fields,pending.at)
        end
    end)
    local function step()
        if self.loggingOut then return end
        self.startSteps = (self.startSteps or 0) + 1
        local resumed = coroutine.resume(worker)
        if not resumed then self.status = "read-only"; fail(self,"initialization"); return end
        if coroutine.status(worker) ~= "dead" then timer(0,step) end
    end
    step()
end

-- One normal Core frame fans each client signal out to registered adapters.
-- Adapters extract reviewed fields before calling Emit.
function Runtime:Subscribe(event, producer, callback)
    local group = self.subscribers[event]
    if not group then
        if event ~= "OMNIVIEW_SESSION_STARTED" and not ns.RegisterCoreEvent(event) then return nil, "event-unavailable" end
        group = {}
        self.subscribers[event] = group
    end
    for _, sub in ipairs(group) do
        if sub.name == producer then return nil, "duplicate-producer" end
    end
    group[#group+1] = {name=producer,fn=callback}
    return true
end

-- Keeps the failure of one producer: counted, with event, producer and the first line of the message.
function Runtime:Fail(event, producer, err)
    fail(self,"adapter-error")
    -- Keep where it failed: event, producer and the first line of the message.
    local key = event.."|"..producer.."|"..string.sub(tostring(err):match("[^\n]*") or "",1,160)
    self.errorDetails, self.errorKeys = self.errorDetails or {}, self.errorKeys or {}
    if not self.errorDetails[key] and #self.errorKeys < 20 then
        table.insert(self.errorKeys,key); self.errorDetails[key] = 0
    end
    if self.errorDetails[key] then self.errorDetails[key] = self.errorDetails[key] + 1 end
    -- diagnostic log: first time, then every 10th and 100th repetition
    local n = self.errorDetails[key] or 1
    if ns.Diag and (n == 1 or n == 10 or n == 100 or n % 1000 == 0) then
        ns.Diag.error("adapter", "%s | %s | %s (x%d)", event, producer, tostring(err):match("[^\n]*") or "", n)
    end
end

function Runtime:Dispatch(event, ...)
    if self.loggingOut then return end
    if event == "PLAYER_ENTERING_WORLD" then self.inWorld = true end
    if event == "PLAYER_LEAVING_WORLD" then self.inWorld = false end
    local group = self.subscribers[event]
    if group then
        self.eventCounts = self.eventCounts or {}
        self.eventCounts[event] = (self.eventCounts[event] or 0) + 1
        for _, sub in ipairs(group) do
            -- R4-102: "omniview.ui" handlers only show windows and write nothing, so they run while checking
            local early = sub.name == "omniview.core" or sub.name == "omniview.ui"
            if not early and self.status == "checking" then
                -- counted so the startup gap is visible in the diagnostic log
                self.droppedEarly = (self.droppedEarly or 0) + 1
            elseif early or self.status == "ready" then
                local ok, err = pcall(sub.fn,self,...)
                if not ok then
                    self:Fail(event,sub.name,err)
                end
            end
        end
    end
    -- Give subscribed producers their final callback with the session still open.
    if event == "PLAYER_LOGOUT" then self:Finish() end
end

local function subscribe(event, callback)
    if not Runtime:Subscribe(event,"omniview.core",callback) then fail(Runtime,"event-unavailable") end
end

subscribe("ADDON_LOADED",function(self, name)
    if name == addon then self:Open() end
end)
subscribe("PLAYER_LOGIN",function(self)
    if not self.buildWarning and DEFAULT_CHAT_FRAME and ns.Locale then
        -- once per new build, not at every login
        local db = type(OmniViewDB) == "table" and OmniViewDB
        if self.unreviewedBuild and not (db and db.buildNoticed == self.detectedBuild) then
            DEFAULT_CHAT_FRAME:AddMessage("|cffffcc55OmniView|r "..ns.Locale.get("OV_BUILD_COMPATIBILITY",self.detectedBuild))
            if db then db.buildNoticed = self.detectedBuild end
        end
        self.buildWarning = true
    end
    if self.status ~= "checking" and self.status ~= "ready" then return end
    local fields, at = readPlayer(), now()
    if self.status == "checking" then self.pending = self.pending or {fields=fields,at=at}
    elseif self.status == "ready" then self:Start(fields,at) end
end)
if not ns.RegisterCoreEvent("PLAYER_LOGOUT") then fail(Runtime,"event-unavailable") end

local function mib(bytes) return string.format("%.1f MiB",(bytes or 0)/1048576) end
function Runtime:Summary()
    -- on the user's command only: refresh the client's memory figure for this add-on
    if type(UpdateAddOnMemoryUsage)=="function" then pcall(UpdateAddOnMemoryUsage) end
    local memory=read(GetAddOnMemoryUsage,"number","OmniView")
    local de
    if ns.Locale and ns.Locale.lang then de=ns.Locale.lang()=="de" else de=read(GetLocale,"string")=="deDE" end
    local ram=memory and memory>=0 and mib(memory*1024) or (de and "unbekannt" or "unknown")
    local store=self.store
    local size,bytes=store and store.size or 0,store and (store.plainBytes and store.plainBytes+store.packedBytes or store.bytes) or 0
    local events=self.active and size-self.active+1 or 0
    local sessionBytes=self.active and self.sessionBytes and math.max(0,bytes-self.sessionBytes) or 0
    return string.format(de and "Journal: %s | Ereignisse gesamt: %d (ca. %s in dieser Datei) | aktuelle Sitzung: %d (ca. %s) | archiviert und ausgelagert: %d | Abschnitte: %d | Fehler: %d | Letzter Fehler: %s | Addon-RAM: %s"
        or "Journal: %s | events in total: %d (about %s in this file) | current session: %d (about %s) | archived and moved out: %d | segments: %d | errors: %d | last error: %s | add-on memory: %s",
        self.status,size,mib(bytes),events,mib(sessionBytes),store and store.base or 0,store and #store.data.segments or 0,
        self.errors,self.lastError or "-",ram)
end
