local _,ns=...
-- P5.3 - The player's own casts, error and info lines, experience and runtime diagnostics.
-- Only events about the player unit are kept. The cast target name the client reports at
-- UNIT_SPELLCAST_SENT is kept separately (player.casttarget).
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read=E.int,E.text,E.read
-- Memory measurement costs ~0.1 s in the client (real session 10.12.2026): every 15 minutes only.
local P={DIAG_SECONDS=60,MEMORY_SECONDS=900}
ns.PlayerJournal=P

local function define(kind,fields) assert(J:RegisterType(kind.."@1","omniview.player",fields)) end
local function emit(kind,f)
    if not kind:find("@",1,true) then kind=kind.."@1" end
    if J.active and not J.loggingOut then return J:Emit(kind,f,int(read(time))) end
end
define("player.cast",{"state:text","spell:int?","cast:text?","ms:int?","anchor:ref?"})
-- Block 30 (measured 18.12.2026 on the copy: every own cast event carries a cast bar ID, interrupts also who
-- interrupted): @2 keeps both, so the event is complete here and not written a second time by EventStream.
assert(J:RegisterType("player.cast@2","omniview.player",{"state:text","spell:int?","cast:text?","ms:int?","anchor:ref?",
    "bar:text?","by:text?"}))
define("player.message",{"kind:text","code:int?","message:text?","ms:int?"})
define("player.xp",{"trigger:text","level:int?","xp:int?","max:int?","rested:int?"})
define("player.casttarget",{"cast:text?","spell:int?","target:text"})
define("group.member",{"state:text","unit:text","guid:text?","name:text?","realm:text?","class:int?","level:int?",
    "role:text?","online:bool?"})
-- R4-48: look of a group member for a model viewer (race token, sex 2 male / 3 female, class)
define("group.look",{"guid:text","race:text?","sex:int?","class:int?"})
define("group.roster",{"size:int","raid:bool","leader:bool?","classes:ints","levels:ints","roles:texts","online:int?"})
define("pet.state",{"trigger:text","present:bool","family:text?","level:int?","name:text?","happiness:int?"})
define("diag.frame",{"fps:int?","home:int?","world:int?","inKBs:int?","outKBs:int?","luaKB:int?","addonKB:int?",
    "memoryUs:int?","samplerCalls:int?","samplerUs:int?","samplerMaxUs:int?","ms:int?"})

local function stamp()
    local M=ns.MovementJournal
    if M then return M.now() end
end

local CASTS={UNIT_SPELLCAST_START="start",UNIT_SPELLCAST_STOP="stop",UNIT_SPELLCAST_SUCCEEDED="succeeded",
    UNIT_SPELLCAST_FAILED="failed",UNIT_SPELLCAST_FAILED_QUIET="failed-quiet",UNIT_SPELLCAST_INTERRUPTED="interrupted",
    UNIT_SPELLCAST_DELAYED="delayed",UNIT_SPELLCAST_CHANNEL_START="channel-start",
    UNIT_SPELLCAST_CHANNEL_STOP="channel-stop",UNIT_SPELLCAST_CHANNEL_UPDATE="channel-update"}
-- events whose fourth value says who interrupted (the cast bar ID follows as fifth)
P.INTERRUPTS={UNIT_SPELLCAST_INTERRUPTED=true,UNIT_SPELLCAST_CHANNEL_STOP=true}
for event,state in pairs(CASTS) do
    E.on(event,function(unit,cast,spell,a,b)
        if text(unit)~="player" then return end
        local ms,anchor=stamp()
        local by,bar
        if P.INTERRUPTS[event] then by,bar=a,b else bar=a end
        emit("player.cast@2",{state=state,spell=int(spell),cast=text(cast),ms=ms,anchor=anchor,bar=text(bar),by=text(by)})
    end)
end
E.on("UNIT_SPELLCAST_SENT",function(unit,target,cast,spell)
    if text(unit)~="player" then return end
    local ms,anchor=stamp()
    emit("player.cast@2",{state="sent",spell=int(spell),cast=text(cast),ms=ms,anchor=anchor})
    target=text(target)
    if target and target~="" then emit("player.casttarget",{cast=text(cast),spell=int(spell),target=target}) end
end)

-- Error and info lines are the client's own short notices to the player (no chat).
E.on("UI_ERROR_MESSAGE",function(code,message)
    emit("player.message",{kind="error",code=int(code),message=text(message),ms=(stamp())})
end)
E.on("UI_INFO_MESSAGE",function(code,message)
    emit("player.message",{kind="info",code=int(code),message=text(message),ms=(stamp())})
end)

local function xp(trigger)
    emit("player.xp",{trigger=trigger,level=int(read(UnitLevel,"player")),xp=int(read(UnitXP,"player")),
        max=int(read(UnitXPMax,"player")),rested=int(read(GetXPExhaustion))})
end
E.on("PLAYER_XP_UPDATE",function() xp("xp-update") end)
E.on("PLAYER_LEVEL_UP",function() xp("level-up") end)
E.on("UPDATE_EXHAUSTION",function() xp("exhaustion") end)

-- Diagnostics: frame rate, latency, bandwidth and memory, read only; no CVar is changed.
local lastMemory,memorySeen
E.on("PLAYER_LEAVING_WORLD",function() E.measureMemory() end)
function P.diagnose(now)
    local M=ns.MovementJournal
    local inKB,outKB,home,world=read(GetNetStats)
    local f={fps=E.int(math.floor((tonumber(read(GetFramerate)) or -1)*100+0.5)),home=int(home),world=int(world),
        inKBs=E.int(math.floor((tonumber(inKB) or -1)*1000+0.5)),outKBs=E.int(math.floor((tonumber(outKB) or -1)*1000+0.5)),
        luaKB=E.int(math.floor(tonumber(read(collectgarbage,"count")) or -1)),ms=(stamp())}
    -- The memory scan walks all add-ons (see Economy.measureMemory): only while the player is away or loading.
    if now and (not lastMemory or now-lastMemory>=P.MEMORY_SECONDS) and E.measureMemory() then lastMemory=now end
    if E.memory.n and E.memory.n~=memorySeen then
        memorySeen=E.memory.n
        f.addonKB,f.memoryUs=E.int(E.memory.kb),E.int(E.memory.us)
    end
    if M then f.samplerCalls,f.samplerUs,f.samplerMaxUs=M.cost.calls,M.cost.totalUs,M.cost.maxUs end
    return emit("diag.frame",f)
end
local timer
E.on("OMNIVIEW_SESSION_STARTED",function()
    xp("session-start")
    lastMemory=nil
    if not timer and C_Timer and type(C_Timer.NewTicker)=="function" then
        timer=C_Timer.NewTicker(P.DIAG_SECONDS,function()
            if J.active and J.inWorld and not J.loggingOut then P.diagnose(read(GetTime)) end
        end)
    end
end)

-- Group composition (group.roster) plus one group.member row per member change with the
-- member's public character data (owner's decision 10.12.2026, PRIVACY.md).
local rosterKey
local members={}
local looks={}
local function roster(trigger)
    local n=int(read(GetNumGroupMembers)) or 0
    local raid=read(IsInRaid)==true
    local classes,levels,roles,online={}, {}, {}, 0
    if n>0 and n<=40 then
        local prefix,count=raid and "raid" or "party",raid and n or n-1
        for i=1,count do
            local unit=prefix..i
            local _,_,class=read(UnitClass,unit)
            classes[#classes+1]=int(class) or 0
            levels[#levels+1]=int(read(UnitLevel,unit)) or 0
            roles[#roles+1]=text(read(UnitGroupRolesAssigned,unit)) or ""
            if read(UnitIsConnected,unit)==true then online=online+1 end
        end
    end
    local present={}
    if n>0 and n<=40 then
        local prefix,count=raid and "raid" or "party",raid and n or n-1
        for i=1,count do
            local unit=prefix..i
            local guid=text(read(UnitGUID,unit))
            if guid and guid~=text(read(UnitGUID,"player")) then
                present[guid]=true
                local name,realm=read(UnitName,unit)
                local _,_,class=read(UnitClass,unit)
                local m={unit=unit,guid=guid,name=text(name),realm=text(realm),class=int(class),level=int(read(UnitLevel,unit)),
                    role=text(read(UnitGroupRolesAssigned,unit)),online=E.bool(read(UnitIsConnected,unit))}
                local key=E.key(m,{"unit","name","realm","class","level","role","online"})
                if members[guid]~=key then
                    m.state=members[guid] and "changed" or "joined"
                    if emit("group.member",m) then members[guid]=key end
                end
                -- R4-48: race and sex once per member and session (for the 3D viewer of a later outfit)
                if not looks[guid] then
                    local _,race=read(UnitRace,unit)
                    local look={guid=guid,race=text(race),sex=int(read(UnitSex,unit)),class=int(class)}
                    if (look.race or look.sex) and emit("group.look",look) then looks[guid]=true end
                end
            end
        end
    end
    for guid in pairs(members) do
        if not present[guid] then emit("group.member",{state="left",unit="",guid=guid}); members[guid]=nil end
    end
    local f={size=n,raid=raid,leader=E.bool(read(UnitIsGroupLeader,"player")),classes=classes,levels=levels,roles=roles,online=online}
    local key=E.key(f,{"size","raid","leader","online"})..table.concat(classes,",")..";"..table.concat(levels,",")..";"..table.concat(roles,",")
    if key~=rosterKey and emit("group.roster",f) then rosterKey=key end
end
E.on("GROUP_ROSTER_UPDATE",function() roster("roster") end)
E.on("PARTY_LEADER_CHANGED",function() roster("leader") end)

-- The player's own pet. Its name is chosen by the player and belongs to the own character.
local petKey
local function pet(trigger)
    local present=read(UnitExists,"pet")==true
    -- R4-238: WoW Forever moved the function into C_PetInfo
    local mood=C_PetInfo and C_PetInfo.GetPetHappiness or GetPetHappiness
    local happiness=present and type(mood)=="function" and read(mood) or nil
    local f={trigger=trigger,present=present,family=present and text(read(UnitCreatureFamily,"pet")) or nil,
        level=present and int(read(UnitLevel,"pet")) or nil,name=present and text(read(UnitName,"pet")) or nil,
        happiness=int(happiness)}
    local key=E.key(f,{"present","family","level","name","happiness"})
    if key~=petKey and emit("pet.state",f) then petKey=key end
end
E.on("UNIT_PET",function(unit) if text(unit)=="player" then pet("unit-pet") end end)
E.on("UNIT_LEVEL",function(unit) if text(unit)=="pet" then pet("level") end end)
E.on("UNIT_HAPPINESS",function(unit) if text(unit)=="pet" then pet("happiness") end end)
E.on("PLAYER_ENTERING_WORLD",function() roster("enter-world"); pet("enter-world") end)
E.on("OMNIVIEW_SESSION_STARTED",function()
    rosterKey,petKey=nil,nil
    for k in pairs(members) do members[k]=nil end
    roster("session-start"); pet("session-start")
end)
