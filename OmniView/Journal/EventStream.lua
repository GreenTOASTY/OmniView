local _,ns=...
-- R4-79 (owner 14.12.2026, highest priority: "alle Daten aufzeichnen, die das Spiel hergibt. Alles."):
-- every documented client event that this client knows and that no OmniView module records with content
-- yet is recorded with all its arguments as event.raw. So nothing the game reports to add-ons is lost,
-- even before a dedicated module interprets it.
-- Safety: the client is only asked (C_EventUtils.IsEventValid); callback events (the combat log and a few
-- others) and Battle.net, voice and input events are never registered; without C_EventUtils nothing is
-- registered here at all.
-- 16.12.2026 (owner: nothing recorded twice without need, nothing lost): occurrences are collected per event
-- in a compact event.block that keeps every distinct argument list once; an event that came only once is
-- written as a readable event.raw row. Events a component shows are written at once as event.raw (S.live),
-- limited per event and in total, with the rest in event.block.
--
-- event.block format: dict = distinct argument lists of the block (values joined by \31), data = rows
-- "dt.i" separated by ";", dt = ms since the previous row (first row: since start), i = 1-based index into
-- dict (0 = no arguments). start/anchor use the time anchor of the movement journal (ms since anchor).
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read=E.int,E.text,E.read
local S={}
ns.EventStream=S

assert(J:RegisterType("event.raw@1","omniview.events",{"event:text","args:texts?","n:int","skipped:int?"}))
assert(J:RegisterType("event.block@1","omniview.events",{"event:text","anchor:ref?","start:int?","epoch:int","count:int","dict:texts","data:text","reason:text"}))

-- R4-159b / Block 30 (owner 18.12.2026: "möglichst viele dinge aus technical verschwinden, wenn man sie als eigene
-- datenquelle besser/effizienter abspeichern und zuordnen kann") and R4-171 step 32.3: every event is stored under its
-- topic (Journal/EventTopics.lua) in the same compact format. One type per topic holds both forms: a row with
-- data/dict is a block (as event.block), a row with args or without data is a single event (as event.raw).
local Topics=ns.EventTopics
S.FAMILY={}
for kind in pairs(Topics.kinds) do S.FAMILY[kind]=true end
do
    local kinds={}
    for kind in pairs(S.FAMILY) do kinds[#kinds+1]=kind end
    table.sort(kinds)
    for _,kind in ipairs(kinds) do assert(J:RegisterType(kind,"omniview.events",Topics.FIELDS)) end
end
-- The type an event is written as; nil: event.raw / event.block.
S.familyOf=Topics.kindOf
-- Is any game event recorded at all?
function S.wanted()
    local R=ns.Recording
    if not R or R.enabled("event.raw@1") or R.enabled("event.block@1") then return true end
    for kind in pairs(S.FAMILY) do if R.enabled(kind) then return true end end
    return false
end

-- Block 30 (owner 18.12.2026: "redundante daten sind der tod. die sollten niemals auftauchen."): an occurrence
-- whose every value a module already writes is not written here again. Each entry names the types that must be
-- recording and says, from the count and the values, whether that module keeps all of them. A protected value
-- (secret) never counts as kept.
-- own casts: unit, cast GUID, spell ID and up to extra values that player.cast@2 keeps as text (nil or text only)
local function playerCast(max) return function(n,unit,...)
    if n>max or unit~="player" then return false end
    for i=3,n-1 do local v=select(i,...); if v~=nil and type(v)~="string" then return false end end
    return true
end end
S.OWNED={
    -- Status.lua: combat.feedback keeps unit, action, flag ("" as none), amount and school for player and pet
    UNIT_COMBAT={types={"combat.feedback@1"},test=function(n,unit,action)
        return n<=5 and (unit=="player" or unit=="pet") and type(action)=="string" and action~="" end},
    -- Player.lua: player.cast keeps state (= event), cast GUID and spell; player.casttarget the target of a sent cast
    UNIT_SPELLCAST_SENT={types={"player.cast@2","player.casttarget@1"},test=function(n,unit,target,cast,spell)
        return n<=4 and unit=="player" and (target==nil or type(target)=="string") end},
}
for _,event in ipairs({"UNIT_SPELLCAST_START","UNIT_SPELLCAST_STOP","UNIT_SPELLCAST_SUCCEEDED","UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_FAILED_QUIET","UNIT_SPELLCAST_INTERRUPTED","UNIT_SPELLCAST_DELAYED","UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_STOP","UNIT_SPELLCAST_CHANNEL_UPDATE"}) do
    S.OWNED[event]={types={"player.cast@2"},test=playerCast((event=="UNIT_SPELLCAST_INTERRUPTED" or event=="UNIT_SPELLCAST_CHANNEL_STOP") and 5 or 4)}
end
-- Lines a module confirms it has just stored completely (it keeps the values of the occurrence being handled; the
-- modules' handlers run before this recorder for the same event).
S.CONFIRMED={
    -- Social.lua: loot.message@3 keeps every value of the line (text or the parts that give it back, line, GUID, rest)
    CHAT_MSG_LOOT=function(message)
        local So=ns.SocialJournal
        if So and So.lastLoot~=nil and So.lastLoot==message then So.lastLoot=nil; return true end
        return false
    end,
    -- Extended.lua: spell.learned keeps spell ID and skill line; the guild perk flag only when it is not set
    LEARNED_SPELL_IN_SKILL_LINE=function(spell,line,perk,...)
        local X=ns.ExtendedJournal
        local ok=X and X.lastLearned~=nil and X.lastLearned==spell and not perk and select("#",...)==0
            and (line==nil or type(line)=="number" and line==math.floor(line))
        if X then X.lastLearned=nil end
        return ok and true or false
    end,
}
-- Own auras: the values of an added aura that player.aura holds unchanged for its instance (spell, stacks, duration,
-- harmful) are left out of the UNIT_AURA row; the aura entry says so with kept="player.aura". Everything else of the
-- event stays (name, icon, expiry, source unit, charges, flags, updated and removed instances).
S.AURA_KEPT="player.aura"
local function same(a,b) return not E.restricted(a) and not E.restricted(b) and a~=nil and b~=nil and a==b end
function S.auraRest(unit,info)
    local G=ns.ProgressJournal
    if not (G and G.fresh) then return nil end
    G.fresh=nil
    if E.text(unit)~="player" then return nil end
    info=E.table(info)
    local addedAuras=info and E.table(info.addedAuras)
    if not addedAuras or not E.table(G.auras) then return nil end
    local R=ns.Recording
    if not J.types["player.aura@1"] or (R and not R.enabled("player.aura@1")) then return nil end
    local added,changed={},false
    for i,a in ipairs(addedAuras) do
        added[i]=a
        local readable=E.table(a)
        local id=readable and E.int(readable.auraInstanceID)
        local k=id and G.auras[id]
        if k and not E.restricted(a.kept) and a.kept==nil then
            local copy,cut={},false
            for key,v in pairs(a) do copy[key]=v end
            if same(a.spellId,k.spell) then copy.spellId=nil; cut=true end
            if same(a.applications,k.stacks) then copy.applications=nil; cut=true end
            if E.bool(a.isHarmful)==k.harmful and type(k.harmful)=="boolean" then copy.isHarmful=nil; cut=true end
            if not E.restricted(a.duration) and type(a.duration)=="number" and k.duration and k.duration/1000==a.duration then copy.duration=nil; cut=true end
            if cut then copy.kept=S.AURA_KEPT; added[i]=copy; changed=true end
        end
    end
    if not changed then return nil end
    local out={}
    for key,v in pairs(info) do out[key]=v end
    out.addedAuras=added
    return out
end
function S.owned(event,...)
    local confirm=S.CONFIRMED[event]
    if confirm then return confirm(...) end
    local own=S.OWNED[event]
    if not own then return false end
    local n=select("#",...)
    for i=1,n do if E.restricted and E.restricted((select(i,...))) then return false end end
    if not own.test(n,...) then return false end
    local R=ns.Recording
    for _,kind in ipairs(own.types) do
        if not J.types[kind] or (R and not R.enabled(kind)) then return false end
    end
    return true
end

-- R4-79 (owner 14.12.2026): technical events (sound, display, bindings, input, cursor, …) are recorded as well.
-- Left out: private systems (Battle.net, voice, shop, token, communities), the combat log (own recording through
-- the combat log file), blocked-action reports (handled by the state recorder) and error messages (Notices).
S.EXCLUDE={"^BN_","^COMBAT_LOG_","^VOICE_","^ADDON_ACTION_","^STORE_","^TOKEN_","^CLUB_","^SOCIAL_QUEUE_",
    "^CHAT_MSG_BN_","^UI_ERROR_MESSAGE$"}
S.PER_MINUTE=20      -- records of one event per minute
S.TOTAL_MINUTE=600   -- records of all events per minute
S.SAME_SECONDS=2     -- identical arguments of the same event within this time are counted, not stored
S.MAX_ARGS=64        -- values of one event (the longest documented one has far fewer)
S.BLOCK_ROWS=500     -- rows per event.block
S.BLOCK_SECONDS=300  -- an event.block is closed after this time
S.BLOCK_BYTES=60000  -- … or with this much distinct text

local function excluded(event)
    for _,p in ipairs(S.EXCLUDE) do if event:find(p) then return true end end
    return false
end
S.excluded=excluded

local function argText(v)
    if E.restricted and E.restricted(v) then return "<secret>" end
    local t=type(v)
    if t=="nil" then return "<nil>" end
    if t=="string" then return v end
    if t=="number" or t=="boolean" then return tostring(v) end
    -- 14.12.2026: tables (e.g. UNIT_AURA updateInfo) are kept flattened like state answers, not as "<table>"
    if t=="table" and ns.StateStream and ns.StateStream.flat then return ns.StateStream.flat(v) end
    return "<"..t..">"
end

local state={}      -- event -> {minute, count, last, lastAt}
local total={minute=nil,count=0}
local blocks={}     -- event -> open block
local function clockMs()
    local M=ns.MovementJournal
    if M and M.now then return M.now() end
end
local function closeBlock(event,reason)
    local b=blocks[event]
    if not b then return end
    blocks[event]=nil
    if not J.active then return end
    local fam=S.familyOf(event)
    if b.count==1 and not S.covered[event] then
        return J:Emit(fam or "event.raw@1",{event=event,args=b.args,n=b.n},b.epoch)
    end
    return J:Emit(fam or "event.block@1",{event=event,anchor=b.anchor,start=b.start,epoch=b.epoch,count=b.count,
        dict=b.dict,data=table.concat(b.rows,";"),reason=reason},b.epoch)
end
S.closeBlock=closeBlock
function S.flush(reason)
    local list={}
    for event in pairs(blocks) do list[#list+1]=event end
    table.sort(list)
    for _,event in ipairs(list) do closeBlock(event,reason or "flush") end
end
-- QA-054: the argument table is only built when a row or a new dictionary entry needs it; a repeated event
-- (UNIT_HEALTH, UNIT_POWER_UPDATE in a raid) costs no table any more.
local scratch={}
local function argList(n,key)
    if n==0 then return {} end
    if n==1 then return {key} end
    local out={}
    for i=1,n do out[i]=scratch[i] end
    return out
end
local function keep(event,key,now,shown,n)
    local at,anchor=clockMs()
    local b=blocks[event]
    if b and (b.count>=S.BLOCK_ROWS or b.bytes>=S.BLOCK_BYTES or now-b.epoch>=S.BLOCK_SECONDS or (anchor and b.anchor~=anchor)) then
        closeBlock(event,(b.count>=S.BLOCK_ROWS or b.bytes>=S.BLOCK_BYTES) and "size" or "time"); b=nil
    end
    if not b then
        b={anchor=anchor,start=at,last=at,epoch=now,count=0,bytes=0,dict={},index={},rows={},args=shown>0 and argList(shown,key) or nil,n=n}
        blocks[event]=b
    end
    local i=0
    if key~="" then
        i=b.index[key]
        if not i then
            i=#b.dict+1; b.dict[i]=key; b.index[key]=i; b.bytes=b.bytes+#key
            -- IDs in the values are looked up by the state queries, as with event.raw rows
            local St=ns.StateStream
            if St and St.observe then St.observe("event.raw@1",{event=event,args=argList(shown,key)}) end
        end
    end
    local dt=(at and b.last) and math.max(0,at-b.last) or 0
    b.last=at or b.last
    b.count=b.count+1
    b.rows[b.count]=dt.."."..i
end
local recordValues
function S.record(event,...)
    if not (J.active and J.inWorld) or J.loggingOut then return end
    -- kept in full by their own module: nothing to prepare here
    if S.covered[event] and S.SUMMARIZED[event] then return end
    if S.owned(event,...) then return end
    if event=="UNIT_AURA" and select("#",...)==2 then
        local unit,info=...
        local rest=S.auraRest(unit,info)
        if rest then return recordValues(event,unit,rest) end
    end
    return recordValues(event,...)
end
function recordValues(event,...)
    local R=ns.Recording
    local fam=S.familyOf(event)
    if R and (fam and not R.enabled(fam) or not fam and not R.enabled("event.raw@1") and not R.enabled("event.block@1")) then return end
    -- QA-054/065: events about nameplate units (and the plates themselves) can be left out
    local first=...
    if R and R.part and (event:sub(1,11)=="NAME_PLATE_" or (not E.restricted(first) and type(first)=="string" and first:sub(1,9)=="nameplate"))
        and not R.part("events") then return end
    local now=int(read(time)) or 0
    local minute=math.floor(now/60)
    local st=state[event]
    if not st then st={minute=minute,count=0}; state[event]=st end
    if st.minute~=minute then st.minute,st.count=minute,0 end
    if total.minute~=minute then total.minute,total.count=minute,0 end
    local count=select("#",...)
    local n=math.min(count,S.MAX_ARGS)
    local key=""
    if n==1 then key=argText(first)
    elseif n>1 then
        for i=1,n do scratch[i]=argText((select(i,...))) end
        key=table.concat(scratch,"\31",1,n)
    end
    -- R4-79: an event too long for one stored text is written on its own, split without loss
    if #key>8000 then
        return J:Emit(fam or "event.raw@1",{event=event,args=ns.StateStream.spread(argList(n,key)),n=count},now)
    end
    -- events a module already records: all their values still go losslessly into event.block (R4-79)
    if S.covered[event] then return keep(event,key,now,n,count) end
    if not S.live[event] or st.count>=S.PER_MINUTE or total.count>=S.TOTAL_MINUTE
        or (st.last==key and st.lastAt and now-st.lastAt<S.SAME_SECONDS) then
        return keep(event,key,now,n,count)
    end
    st.count,total.count=st.count+1,total.count+1
    st.last,st.lastAt=key,now
    return J:Emit(fam or "event.raw@1",{event=event,args=n>0 and argList(n,key) or nil,n=count},now)
end
for _,e in ipairs({"PLAYER_LEAVING_WORLD","PLAYER_LOGOUT","LOADING_SCREEN_ENABLED"}) do
    E.on(e,function() S.flush(e=="PLAYER_LOGOUT" and "logout" or "leaving-world") end)
end

-- Which events get the generic recorder: known to the client, not a callback event, not excluded. Events
-- another module already records with content (S.covered; the shape inventory of Notices does not count)
-- go only into event.block, so their complete values are kept even where the module keeps a part.
function S.candidates()
    local list=ns.ClientEvents
    local utils=C_EventUtils
    local valid=utils and utils.IsEventValid
    -- Without the client's own check nothing is registered here: reserved events would open a "blocked" dialog each
    -- (0.2.16-0.2.27). The other modules keep their events; Health.lua shows the gap.
    if type(list)~="table" or type(valid)~="function" then return {} end
    local callback=utils.IsCallbackEvent
    local shapeOnly={}
    for _,e in ipairs(ns.NoticeJournal and ns.NoticeJournal.INVENTORY or {}) do shapeOnly[e]=true end
    local out={}
    S.covered={}
    for _,event in ipairs(list) do
        local content=E.listeners(event)>(shapeOnly[event] and 1 or 0)
        for _,sub in ipairs(J.subscribers[event] or {}) do
            if sub.name~="omniview.economy" and sub.name~="omniview.events" then content=true end
        end
        if not excluded(event) and not S.refusedEvents()[event] then
            local ok,res=pcall(valid,event)
            local ok2,cb=true,false
            if type(callback)=="function" then ok2,cb=pcall(callback,event) end
            if ok and res==true and not (ok2 and cb==true) then
                out[#out+1]=event
                if content then S.covered[event]=true end
            end
        end
    end
    return out
end

-- An update can reserve an event for the game's own interface. The client then refuses the registration with a
-- dialog, so such an event is remembered for this build and not asked for again.
function S.refusedEvents()
    local own=type(OmniViewDBChar)=="table" and OmniViewDBChar.eventRefused
    return type(own)=="table" and own.build==J.detectedBuild and type(own.names)=="table" and own.names or {}
end
function S.refuse()
    local event=type(S.lastStep)=="string" and S.lastStep:match("^register ([%u%d_]+)$")
    if not event or type(OmniViewDBChar)~="table" then return end
    local names=S.refusedEvents()
    names[event]=true
    OmniViewDBChar.eventRefused={build=J.detectedBuild,names=names}
    return event
end

-- A component shows this event: it is written at once from now on.
S.live={}
function S.show(event)
    if S.live[event] then return end
    S.live[event]=true
    closeBlock(event,"shown")
end

S.registered={}
-- R4-189: would this event be recorded on a client that knows it? (for the reference of all sources)
function S.records(event) return not excluded(event) and not S.SUMMARIZED[event] end
S.covered={}
-- Events a module already keeps completely in condensed form: not repeated in event.block.
-- PLAYER_STARTED/STOPPED_MOVING: the client alternates them every frame while a cast holds a moving player in
-- place (measured 14.12.2026: hunter, Aimed Shot, position unchanged, up to 380/s). Movement.lua keeps every
-- real start and stop with position and folds the flapping into movement.flutter (span and count).
-- NAME_PLATE_UNIT_ADDED/REMOVED only carry the plate token ("nameplate7"); Combat.lua keeps who was seen, when
-- and where (combat.presence, combat.player, combat.unit).
-- Chat lines are complete in chat.message (text, sender, GUID, channel, language, flags, line number), crafting
-- lines in craft.seen or game.notice (16.12.2026: they were the largest part of event.block and only repeated
-- those rows; a chat channel the player switched off stays off here as well).
S.SUMMARIZED={PLAYER_STARTED_MOVING=true,PLAYER_STOPPED_MOVING=true,NAME_PLATE_UNIT_ADDED=true,NAME_PLATE_UNIT_REMOVED=true,
    CHAT_MSG_TRADESKILLS=true}
for event in pairs(ns.ExtendedJournal and ns.ExtendedJournal.CHAT or {}) do S.SUMMARIZED[event]=true end
function S.start()
    if S.started then return #S.registered end
    S.started=true
    for _,event in ipairs(S.candidates()) do
        S.lastStep="register "..event
        local ok,res=pcall(J.Subscribe,J,event,"omniview.events",function(_,...) E.measure("event-stream",S.record,event,...) end)
        if ok and res then S.registered[#S.registered+1]=event end
    end
    S.lastStep="register done"
    if ns.Diag then ns.Diag.info("events","generic recorder: %d events",#S.registered) end
    return #S.registered
end
-- after every module has subscribed its own events (they load before this file and subscribe at load time)
E.on("OMNIVIEW_SESSION_STARTED",function()
    if S.wanted() then S.start() end
end)
