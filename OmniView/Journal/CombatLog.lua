local _,ns=...
-- P5.9 - Consent for the client's official combat log file (WoWCombatLog.txt). OmniView never
-- reads combat events itself (reserved for the Blizzard UI in Forever). It only asks the player
-- once per session and character whether the client should write its own combat log, and records
-- the decision and the resulting state. Choices: start now, do not start, optionally remembered
-- per character ("always" / "never"). /omniview combatlog on|off|always|never|ask|status.
-- No CVar is changed; advanced combat logging stays the player's own client setting.
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read,bool=E.int,E.text,E.read,E.bool
local L={}
ns.CombatLogConsent=L
-- R4-13: messages in the player's language (German or English)
local function de()
    if ns.Locale and ns.Locale.lang then return ns.Locale.lang()=="de" end
    return type(GetLocale)=="function" and GetLocale()=="deDE"
end
local MSG={
    blocked={"Das Kampfprotokoll kann von OmniView in diesem Client nicht geschaltet werden. Bitte selbst /combatlog eingeben.",
        "OmniView cannot switch the combat log in this client. Please type /combatlog yourself."},
    missing={"Kampfprotokoll nicht verfügbar. Bitte selbst /combatlog eingeben.","Combat log not available. Please type /combatlog yourself."},
    on={"Kampfprotokoll läuft (Logs\\WoWCombatLog.txt). Beenden: /omniview combatlog off","Combat log running (Logs\\WoWCombatLog.txt). Stop: /omniview combatlog off"},
    off={"Kampfprotokoll beendet.","Combat log stopped."},
    failed={"Kampfprotokoll konnte nicht geschaltet werden. Bitte selbst /combatlog eingeben.","The combat log could not be switched. Please type /combatlog yourself."},
    never={"Kampfprotokoll wird nicht mehr angeboten. Ändern: /omniview combatlog ask","The combat log will not be offered again. Change: /omniview combatlog ask"},
    self={"Kampfprotokoll bei Bedarf selbst mit /combatlog starten.","Start the combat log yourself with /combatlog when needed."},
    ask={"OmniView: Soll der Client für diese Sitzung sein Kampfprotokoll schreiben (Logs\\WoWCombatLog.txt)?\nJederzeit auch per /omniview combatlog on | off | always | never | ask",
        "OmniView: Should the client write its combat log for this session (Logs\\WoWCombatLog.txt)?\nAny time also with /omniview combatlog on | off | always | never | ask"},
    -- R4-50: OmniView window with logo and a short explanation
    title={"Kampfprotokoll aufzeichnen?","Record the combat log?"},
    -- R4-62 (owner 13./14.12.2026): say plainly that OmniView itself gains nothing without the Companion; the
    -- download link is shown in the window and can be copied
    why={"Das Spiel kann jeden Treffer, jede Heilung, jeden Zauber und jeden Tod in deiner Umgebung in eine Datei schreiben (Logs\\WoWCombatLog.txt). Add-ons dürfen diese Datei nicht lesen, auch nicht in einer späteren Sitzung.\n\nNur mit dem OmniView Companion (Windows-Programm, kostenlos, Link unten) kommen die Daten in OmniView an: Er liest die Datei nach dem Spielen und verknüpft sie mit deinem Journal. Dann siehst du Schaden, Heilung, Kills und Tode genau, auch für Auswertungen mit einer KI.\n\nOhne Companion bringt das Protokoll OmniView nichts, nur dir selbst oder anderen Werkzeugen. Die Datei bleibt auf deinem Rechner und wächst schnell (etwa 50 bis 200 MB je Abend); der Companion räumt sie auf.",
        "The game can write every hit, heal, spell and death around you into a file (Logs\\WoWCombatLog.txt). Add-ons may not read this file, not even in a later session.\n\nOnly with the OmniView Companion (Windows program, free, link below) do the data reach OmniView: it reads the file after playing and links it with your journal. Then you see exact damage, healing, kills and deaths, also for analyses with an AI.\n\nWithout the Companion the log gives OmniView nothing, only yourself or other tools. The file stays on your computer and grows fast (about 50 to 200 MB per evening); the Companion tidies it up."},
    -- R4-206: with the Companion installed the window neither offers nor explains it as missing
    whyReady={"Das Spiel kann jeden Treffer, jede Heilung, jeden Zauber und jeden Tod in deiner Umgebung in eine Datei schreiben (Logs\\WoWCombatLog.txt).\n\nDein OmniView Companion liest die Datei nach dem Spielen und verknüpft sie mit deinem Journal. Dann siehst du Schaden, Heilung, Kills und Tode genau, auch für Auswertungen mit einer KI.\n\nDie Datei bleibt auf deinem Rechner und wächst schnell (etwa 50 bis 200 MB je Abend); der Companion räumt sie auf.",
        "The game can write every hit, heal, spell and death around you into a file (Logs\\WoWCombatLog.txt).\n\nYour OmniView Companion reads the file after playing and links it with your journal. Then you see exact damage, healing, kills and deaths, also for analyses with an AI.\n\nThe file stays on your computer and grows fast (about 50 to 200 MB per evening); the Companion tidies it up."},
    -- R4-194: the choice is also in the options
    commands={"Später ändern: auf der Seite „Optionen“ bei „Kampflog beim Login“","Change it later: on the page \"Options\" at \"Combat log at login\""},
    remember={"Nicht mehr fragen (Auswahl für diesen Charakter merken)","Do not ask again (remember for this character)"},
    start={"Starten","Start"},skip={"Nicht starten","Do not start"},
    link={"Companion herunterladen: %s","Download the Companion: %s"},copy={"Link kopieren","Copy link"},
    copyTitle={"Link zum OmniView Companion","Link to the OmniView Companion"},
    mode={"Kampfprotokoll beim Login: %s","Combat log at login: %s"},
    always={"immer starten","always start"},nevermode={"nie starten","never start"},askmode={"jedes Mal fragen","ask every time"},
    status={"Kampfprotokoll %s, beim Login: %s%s. Befehle: on, off, always, never, ask","Combat log %s, at login: %s%s. Commands: on, off, always, never, ask"},
    running={"läuft","running"},stopped={"aus","off"},unknown={"unbekannt","unknown"},locked={" (vom Client gesperrt)"," (blocked by the client)"},
}
local function M(key,...)
    local s=MSG[key][de() and 1 or 2]
    if select("#",...)>0 then return string.format(s,...) end
    return s
end
L.MSG=MSG

assert(J:RegisterType("combatlog.state@1","omniview.combatlog",
    {"action:text","mode:text?","remember:bool?","active:bool?","detail:text?","epoch:int?","ms:int?","anchor:ref?"}))

local function settings()
    if type(OmniViewDBChar)~="table" then return {mode="ask"} end
    local s=OmniViewDBChar.combatLog
    if type(s)~="table" or (s.mode~="ask" and s.mode~="always" and s.mode~="never") then
        s={mode="ask"}; OmniViewDBChar.combatLog=s
    end
    return s
end
L.settings=settings

-- R4-102: the question may be answered before the journal is ready; those rows wait (a few at most)
local late={}
local function record(action,f)
    if J.loggingOut then return end
    f=f or {}
    f.action,f.epoch,f.mode=action,int(read(time)),f.mode or settings().mode
    if not J.active then
        if #late<8 then late[#late+1]=f end
        return
    end
    local M=ns.MovementJournal
    if M then f.ms,f.anchor=M.now() end
    return J:Emit("combatlog.state@1",f,f.epoch)
end
local function flush()
    local rows=late; late={}
    for _,f in ipairs(rows) do J:Emit("combatlog.state@1",f,f.epoch) end
end

local function say(message)
    local chat=DEFAULT_CHAT_FRAME
    if chat and type(chat.AddMessage)=="function" then pcall(chat.AddMessage,chat,"|cff66bbffOmniView:|r "..message) end
end
L.say=say

function L.active()
    if type(LoggingCombat)~="function" then return nil end
    local ok,state=pcall(LoggingCombat)
    if ok then return bool(state) or (state==1) end
end

function L.set(on,action)
    local s=settings()
    if s.blocked then
        record(action,{active=L.active(),detail="call-blocked-before"})
        say(M("blocked"))
        return false
    end
    if type(LoggingCombat)~="function" then
        record(action,{detail="api-missing"})
        say(M("missing"))
        return false
    end
    local ok,err=pcall(LoggingCombat,on and true or false)
    local now=L.active()
    record(action,{active=now,detail=not ok and ("call-error: "..string.sub(tostring(err),1,160)) or nil})
    if now==on then
        say(on and M("on") or M("off"))
    else
        say(M("failed"))
    end
    return now==on
end

-- The player's answer from the dialog (or a test).
function L.decide(start,remember)
    local s=settings()
    if remember then s.mode=start and "always" or "never" end
    if start then return L.set(true,remember and "start-always" or "start")
    else
        record(remember and "skip-never" or "skip",{remember=remember,active=L.active()})
        if remember then say(M("never")) end
    end
end

local dialog
-- R4-50 (owner 13.12.2026): the question comes in an OmniView window (logo, colours, explanation)
local function themedDialog()
    local Th=ns.Theme
    local ok,w=pcall(Th.CreateWindow,"OmniViewCombatLogDialog",460,354)
    if not ok or not w then return nil end
    w:SetFrameStrata("DIALOG"); w:ClearAllPoints(); w:SetPoint("TOP",UIParent,"TOP",0,-140)
    w.header=Th.CreateHeader(w,"OmniView",M("title"))
    local header=w.header
    local height=80
    header:SetHeight(height)
    header.title:Hide()
    header.logo:ClearAllPoints()
    header.logo:SetTexture(Th.WordmarkPath())
    header.logo:SetSize(200,50)
    header.logo:SetPoint("TOP",header,"TOP",0,-4)
    header.subtitle:ClearAllPoints()
    header.subtitle:SetPoint("BOTTOM",header,"BOTTOM",0,7)
    header.version:ClearAllPoints()
    header.version:SetPoint("BOTTOMLEFT",header,"BOTTOMLEFT",14,7)
    local top=-height-14
    w.icon=w:CreateTexture(nil,"ARTWORK")
    w.icon:SetSize(28,28); w.icon:SetPoint("TOPLEFT",18,top); w.icon:SetTexture("Interface\\Icons\\INV_Misc_Note_01")
    w.body=Th.CreateText(w,"GameFontHighlight","text")
    w.body:SetPoint("TOPLEFT",58,top); w.body:SetPoint("TOPRIGHT",-18,top)
    local Note=ns.UI and ns.UI.CompanionNote
    local ready=Note and Note.installed()
    w.body:SetText(M(ready and "whyReady" or "why"))
    w.commands=Th.CreateText(w,"GameFontHighlightSmall","muted")
    w.commands:SetPoint("BOTTOMLEFT",18,78); w.commands:SetPoint("BOTTOMRIGHT",-18,78)
    w.commands:SetText(M("commands"))
    local url=ns.constants and ns.constants.COMPANION_URL
    if url and not ready then
        if Note then
            w.warn=Th.CreateText(w,"GameFontHighlightSmall","muted")
            w.warn:SetPoint("BOTTOMLEFT",18,132); w.warn:SetPoint("RIGHT",-18,0); w.warn:SetJustifyH("LEFT")
            w.warn:SetText(Note.text())
        end
        w.link=Th.CreateText(w,"GameFontHighlightSmall","accent")
        w.link:SetPoint("BOTTOMLEFT",18,104); w.link:SetPoint("RIGHT",-136,0); w.link:SetJustifyH("LEFT")
        w.link:SetText(M("link",url))
        w.copy=Th.CreateButton(w,M("copy"),110,22,"default",function()
            if Note then Note.Show() elseif ns.UI and ns.UI.CopyWindow then ns.UI.CopyWindow:ShowText(url,M("copyTitle")) end
        end)
        w.copy:SetPoint("BOTTOMRIGHT",-18,100)
    end
    w.remember=Th.CreateCheckbox(w,M("remember"))
    w.remember:SetPoint("BOTTOMLEFT",20,52)
    local function choose(start)
        w:Hide()
        L.decide(start,w.remember:GetChecked()==true)
        w.remember:SetChecked(false)
    end
    w.start=Th.CreateButton(w,M("start"),200,28,"primary",function() choose(true) end)
    w.start:SetPoint("BOTTOMRIGHT",-18,14)
    w.skip=Th.CreateButton(w,M("skip"),200,28,"default",function() choose(false) end)
    w.skip:SetPoint("BOTTOMLEFT",18,14)
    -- closing with x or Escape counts as "do not start" for this session
    w:SetScript("OnHide",function() end)
    if w.header.close then w.header.close:SetScript("OnClick",function() choose(false) end) end
    -- grow with the text
    local h=w.body.GetStringHeight and w.body:GetStringHeight()
    local low=ready and 112 or 160
    if url and not ready and Note and w.warn.GetStringHeight then low=low+(tonumber(w.warn:GetStringHeight()) or 0) end
    if type(h)=="number" and h>0 then w:SetHeight(math.max(ready and 280 or 330,height+14+h+low)) end
    return w
end
L.themedDialog=themedDialog
local function showDialog()
    if dialog then dialog:Show(); return end
    if type(CreateFrame)~="function" or not UIParent then return end
    if ns.Theme and ns.Theme.CreateWindow then
        dialog=themedDialog()
        if dialog then dialog:Show(); return end
    end
    local ok,frame=pcall(CreateFrame,"Frame","OmniViewCombatLogDialog",UIParent,"BackdropTemplate")
    if not ok or not frame then return end
    dialog=frame
    frame:SetSize(420,170); frame:SetPoint("TOP",UIParent,"TOP",0,-160); frame:SetFrameStrata("DIALOG")
    if frame.SetBackdrop then
        frame:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=true,tileSize=32,edgeSize=32,
            insets={left=11,right=12,top=12,bottom=11}})
    end
    local label=frame:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    label:SetPoint("TOP",0,-22); label:SetWidth(380)
    label:SetText(M("ask"))
    local remember=CreateFrame("CheckButton",nil,frame,"UICheckButtonTemplate")
    remember:SetPoint("BOTTOMLEFT",24,46)
    local rememberText=frame:CreateFontString(nil,"OVERLAY","GameFontNormalSmall")
    rememberText:SetPoint("LEFT",remember,"RIGHT",2,0)
    rememberText:SetText(M("remember"))
    local function button(label,x,start)
        local b=CreateFrame("Button",nil,frame,"UIPanelButtonTemplate")
        b:SetSize(150,24); b:SetPoint("BOTTOM",x,18); b:SetText(label)
        b:SetScript("OnClick",function()
            frame:Hide()
            L.decide(start,remember:GetChecked()==true)
            remember:SetChecked(false)
        end)
    end
    button(M("start"),-80,true)
    button(M("skip"),80,false)
    frame:Show()
end
L.showDialog=showDialog

local offered,asked
local function offer(trigger)
    if offered or not J.active or not J.inWorld then return end
    offered=true
    flush()
    -- R4-102: already asked while the journal was still loading
    if asked then return end
    local s=settings()
    -- The client state is not queried here: whether LoggingCombat is open to add-ons in Forever
    -- is unknown, so it is only called after a choice of the player (click, command, "always").
    if s.mode=="never" then record("never"); return end
    if s.blocked then
        record("offer-blocked")
        say(M("self"))
        return
    end
    if s.mode=="always" then L.set(true,"auto-start"); return end
    record("offered",{detail=trigger})
    asked=true
    if C_Timer and C_Timer.After then C_Timer.After(1,showDialog) else showDialog() end
end
-- R4-102 (owner 14.12.2026): the question came about 10 s after entering the world, because a large
-- journal is checked first. It is asked right on entering the world; its rows are written once ready.
local function early()
    if asked or J.active then return end
    local s=settings()
    if s.mode~="ask" or s.blocked then return end
    asked=true
    record("offered",{detail="enter-world-early"})
    if C_Timer and C_Timer.After then C_Timer.After(1,showDialog) else showDialog() end
end
if J.Subscribe then J:Subscribe("PLAYER_ENTERING_WORLD","omniview.ui",function() early() end) end
L.early=early
E.on("OMNIVIEW_SESSION_STARTED",function() offered=nil; offer("session-start") end)
E.on("PLAYER_ENTERING_WORLD",function() offer("enter-world") end)

-- Passive notice from the client when one of OmniView's calls was refused.
E.on("ADDON_ACTION_FORBIDDEN",function(addon,fn)
    if text(addon)~="OmniView" then return end
    fn=text(fn)
    record("forbidden",{detail=fn})
    if fn and fn:find("LoggingCombat",1,true) then settings().blocked=true end
end)

-- R4-194: the same choice from the options. "Always" also starts the log right away.
function L.mode() return settings().mode end
function L.setMode(mode)
    if mode~="ask" and mode~="always" and mode~="never" then return end
    settings().mode=mode
    record("mode-"..mode)
    if mode=="always" and not L.active() then L.set(true,"start-always") end
end
function L.command(arg)
    arg=arg or ""
    local s=settings()
    if arg=="on" then L.set(true,"command-on")
    elseif arg=="off" then L.set(false,"command-off")
    elseif arg=="always" or arg=="never" or arg=="ask" then
        s.mode=arg; record("mode-"..arg)
        say(M("mode",M(({always="always",never="nevermode",ask="askmode"})[arg])))
    else
        local a=L.active()
        say(M("status",M(a and "running" or a==false and "stopped" or "unknown"),s.mode,s.blocked and M("locked") or ""))
    end
end
