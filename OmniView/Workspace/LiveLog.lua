local _,ns=...
-- R4-226 (owner 20.12.2026: combat log data without restarting the game, "am besten direkt während man nicht im kampf
-- ist"): while playing the Companion keeps the newest results of the running combat log in SLOTS small data add-ons, all
-- with the same content. The game opens each of them once until the next /reload and reads the file at that moment. So
-- after a fight the next one is opened, never in combat and only while a display shows such data.
local L={}
L.SLOTS=8 -- the Companion checks this marker before writing them (tools/combatlog_live.py)
L.DELAY=25          -- seconds after a fight until the Companion has read it
L.WANTED=180        -- a display asked for such data at most this long ago
L.GAPS={0,30,60,120,300,600,900}    -- the later, the rarer: the slots shall last for the evening
L.used=0
L.BEAT=1           -- the Companion checks this marker: every slot also holds its heartbeat (Beat.lua, R4-265)
L.LOOKS=3           -- slots the question "does the Companion run?" may use until the next /reload
L.looks=0
ns.LiveLog=L

local function now() return (time or os.time)() end
local function combat() return type(InCombatLockdown)=="function" and InCombatLockdown() and true or false end

-- What the Companion wrote about the running log; nil without it. cut: from this second on it replaces the prepared files.
function L.packet()
    local d=_G.OmniViewLive
    if type(d)=="table" and d.version==1 and type(d.cut)=="number" and type(d.through)=="number" then return d end
end
-- Seconds until the next slot may be opened; nil: none left, or opening them brings nothing new.
function L.wait()
    if L.used>=L.SLOTS or L.off then return nil end
    local gap=L.GAPS[math.min(L.used,#L.GAPS)] or 0
    return math.max(0,(L.at or -math.huge)+gap-now())
end
-- Opens the next slot. Returns true when it brought something new. looking: only for the heartbeat.
function L.open(looking)
    if combat() or L.wait()~=0 then return false end
    local fn=(C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
    if type(fn)~="function" then return false end
    local before=L.packet()
    L.used,L.at=L.used+1,now()
    local ok,loaded=pcall(fn,"OmniView_Live"..L.used)
    if not ok or not loaded then L.off=true; return false end       -- not there when the game started, or switched off
    if type(_G.OmniViewBeat)=="table" then L.beatAt=now() end
    local d=L.packet()
    local new=d~=nil and (not before or d.through>before.through)
    -- twice nothing new: the Companion is not running; the next /reload starts again
    if not looking then L.idle=not new and (L.idle or 0)+1 or 0 end
    if (L.idle or 0)>=2 then L.off=true end
    if ns.Diag then ns.Diag.info("livelog","slot %d new=%s through=%s",L.used,tostring(new),tostring(d and d.through)) end
    return new
end
local function refresh()
    ns.WorkspaceProvider.reloadExternal()
    ns.LogEvents.refresh()
end
-- R4-265: the page that shows whether the Companion runs asks here. A "yes" is asked again when the page opens and the
-- last look is ten minutes old, a "no" after a minute (it may have been started meanwhile).
function L.look(opened)
    local F=ns.Forecast
    if not F or L.looks>=L.LOOKS or combat() or L.wait()~=0 then return end
    local running,at=F.companionRunning()
    if running and not opened or now()-(at or 0)<(running and 600 or 60) then return end
    L.looks=L.looks+1
    if L.open(true) then refresh() end
end
local planned
local function try()
    planned=nil
    if not L.due or combat() then return end                        -- the end of the fight plans again
    if not L.wanted or now()-L.wanted>L.WANTED then return end      -- the next display that asks does
    local wait=L.wait()
    if not wait then L.due=nil; return end
    if wait>0 then L.plan(wait); return end
    L.due=nil
    if L.open() then refresh() end
end
function L.plan(seconds)
    if planned or not (C_Timer and C_Timer.After) then return end
    planned=true
    C_Timer.After(seconds,try)
end
-- Called whenever a display reads combat log data. The first time the newest state is there at once.
function L.request()
    L.wanted=now()
    if L.used==0 then
        if combat() then L.due=L.due or now() else L.open() end
    elseif L.due and not planned and not combat() then L.plan(math.max(1,L.due-now())) end
end
function L.fightEnded()
    L.due=now()+L.DELAY
    L.plan(L.DELAY)
end
if type(CreateFrame)=="function" then
    local frame=CreateFrame("Frame")
    if frame and frame.RegisterEvent then
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        frame:SetScript("OnEvent",function() L.fightEnded() end)
    end
end
