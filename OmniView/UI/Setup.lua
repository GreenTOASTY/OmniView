local _,ns=...
-- R4-181 (owner 19.12.2026), R4-203 (20.12.2026): the first setup has three pages. OmniView records everything, so
-- there is nothing to choose about the recording here; single kinds of data are switched off on the Recording page.
-- Page 1: what OmniView does and how explanations open (R4-132). Page 2: the three ways to use it, sharing in chat and
-- the Companion, each with its button. Page 3: what to look at first; a play style opens its ready
-- page with one click and sorts the lessons, it never changes the recording. Earlier versions (R4-80, R4-110,
-- R4-140) asked for profiles and levels per area. Shown once when OmniView first opens; again from the options.
local S=ns.UI.Standalone
local Setup={}
ns.UI.Setup=Setup

local TEXT={
    de={
        SETUP_TITLE="Ersteinrichtung",SETUP_STEP="Schritt %d von %d",
        SETUP_NEXT="Weiter",SETUP_BACK="Zurück",SETUP_DONE="Fertig",SETUP_SKIP="Später",
        SETUP_AGAIN="Ersteinrichtung starten",TIP_OPT_SETUP="Zeigt noch einmal die kurze Einführung: Erklärungen einstellen und eine fertige Seite öffnen.",
        SETUP_HOUR="etwa %s je Spielstunde",SETUP_HOUR_NONE="kaum Speicher",SETUP_HOUR_UNKNOWN="Speicherbedarf noch nicht gemessen",
        SETUP_welcome_H="Willkommen bei OmniView",
        SETUP_welcome="OmniView schreibt ab jetzt mit, was Add-ons im Spiel lesen dürfen, und macht daraus Zahlen, Diagramme und Karten. Du musst nichts einstellen: Alles ist an und wird platzsparend auf deinem Rechner gespeichert.\n\nNichts davon verlässt deinen Rechner, außer du gibst es selbst weiter.\n\nFast jeder Knopf hat eine kurze Erklärung. Wie soll sie aufgehen?",
        SETUP_TRIGGER_hover="Maus kurz ruhig halten",SETUP_TRIGGER_middle="Mittlere Maustaste drücken",
        SETUP_SAMPLE="Hier ausprobieren",
        SETUP_SAMPLE_hover="Halte die Maus kurz auf „Hier ausprobieren“.",
        SETUP_SAMPLE_middle="Drücke auf „Hier ausprobieren“ die mittlere Maustaste.",
        SETUP_SAMPLE_TIP="So sieht eine Erklärung in OmniView aus. Sie hilft dir bei Knöpfen und Einträgen.",
        SETUP_OFF="Bei dir sind %d Datenarten oder Chatkanäle ausgeschaltet. Davon wird nichts aufgezeichnet.",
        SETUP_ways_H="Das machst du daraus",SETUP_GO_BUILD="So geht es",SETUP_GO_ASK="KI-Export öffnen",SETUP_GO_ALL="Mehr dazu",
        TIP_SETUP_GO="Beendet die Einrichtung und öffnet das Passende. Über „Optionen“ kommst du jederzeit hierher zurück.",
        SETUP_SHARE_H="Teile, was du baust",SETUP_SHARE="Anzeigen, HUD-Elemente, ganze Seiten und Layouts schickst du im Chat an andere, die OmniView auch haben. Sie übernehmen sie mit zwei Klicks, mit ihren eigenen Daten.",
        SETUP_COMPANION_H="Der Companion fehlt noch",
        SETUP_end_H="Was möchtest du zuerst sehen?",
        SETUP_end="Ein Klick öffnet eine fertige Seite und stellt passende Lektionen nach oben. Deine Aufzeichnungseinstellungen bleiben so, wie sie sind. Mit „%s“ startest du ohne Vorlage.",
        SETUP_T_mixed="Von allem etwas",SETUP_T_mixed_D="Öffnet alle sechs fertigen Seiten.",
        SETUP_T_farmer="Farmer",SETUP_T_farmer_D="Beute, Rohstoffe, Gold pro Stunde, gute Stellen.",
        SETUP_T_trader="Händler",SETUP_T_trader_D="Auktionshaus, Preise, Einnahmen und Ausgaben.",
        SETUP_T_pve="PvE und Leveln",SETUP_T_pve_D="Kämpfe, Bosse, Dungeons, Erfahrung, Quests.",
        SETUP_T_traveller="Reisender",SETUP_T_traveller_D="Wege, Gebiete, Entdeckungen, Geschwindigkeit.",
        SETUP_T_collector="Sammler",SETUP_T_collector_D="Sammlungen, Aussehen, Erfolge, Fundorte.",
        SETUP_T_pvp="Spieler gegen Spieler",SETUP_T_pvp_D="Schlachtfelder, Ehre, Duelle, Gegner.",
        TIP_SETUP_TYPE="Öffnet die fertige Seite dafür und beendet die Einrichtung. An der Aufzeichnung ändert das nichts.",
        SETUP_MORE_H="Oder lieber erst kennenlernen:",
        SETUP_END_LESSONS="Lektionen ansehen",
        SETUP_AI_BUILD="Anzeigen mit KI bauen",TIP_SETUP_AI_BUILD="Öffnet die Anleitung: Du sagst einer KI, was du sehen willst, sie zeigt dir einen Entwurf, und du fügst das Ergebnis ein.",
    },
    en={
        SETUP_TITLE="First setup",SETUP_STEP="Step %d of %d",
        SETUP_NEXT="Next",SETUP_BACK="Back",SETUP_DONE="Done",SETUP_SKIP="Later",
        SETUP_AGAIN="Run first setup",TIP_OPT_SETUP="Shows the short introduction again: set up explanations and open a ready-made page.",
        SETUP_HOUR="about %s per hour of play",SETUP_HOUR_NONE="hardly any storage",SETUP_HOUR_UNKNOWN="storage need not measured yet",
        SETUP_welcome_H="Welcome to OmniView",
        SETUP_welcome="From now on OmniView records what the game lets addons read and turns it into numbers, charts and maps. There is nothing to set up: everything is on and stored on your computer in little space.\n\nNone of it leaves your computer unless you pass it on yourself.\n\nAlmost every button has a short explanation. How should it open?",
        SETUP_TRIGGER_hover="Keep the mouse still briefly",SETUP_TRIGGER_middle="Press the middle mouse button",
        SETUP_SAMPLE="Try it here",
        SETUP_SAMPLE_hover="Keep the pointer still over “Try it here”.",
        SETUP_SAMPLE_middle="Press the middle mouse button over “Try it here”.",
        SETUP_SAMPLE_TIP="This is what a tooltip looks like in OmniView. It explains buttons and entries.",
        SETUP_OFF="%d kinds of data or chat channels are switched off for you. Nothing is recorded for them.",
        SETUP_ways_H="What you make of it",SETUP_GO_BUILD="How it works",SETUP_GO_ASK="Open AI export",SETUP_GO_ALL="More about it",
        TIP_SETUP_GO="Ends the setup and opens what fits. \"Options\" brings you back here at any time.",
        SETUP_SHARE_H="Share what you build",SETUP_SHARE="Send displays, HUD elements, whole pages and layouts in the chat to others who have OmniView too. They take them over with two clicks, with their own data.",
        SETUP_COMPANION_H="The Companion is not installed yet",
        SETUP_end_H="What would you like to see first?",
        SETUP_end="One click opens a ready-made page and moves matching lessons to the top. Your recording settings stay the same. \"%s\" starts without a template.",
        SETUP_T_mixed="A bit of everything",SETUP_T_mixed_D="Opens all six ready-made pages.",
        SETUP_T_farmer="Farmer",SETUP_T_farmer_D="Loot, resources, gold per hour, good spots.",
        SETUP_T_trader="Trader",SETUP_T_trader_D="Auction house, prices, income and expenses.",
        SETUP_T_pve="PvE and levelling",SETUP_T_pve_D="Fights, bosses, dungeons, experience, quests.",
        SETUP_T_traveller="Traveller",SETUP_T_traveller_D="Trails, zones, discoveries, speed.",
        SETUP_T_collector="Collector",SETUP_T_collector_D="Collections, appearances, achievements, where things were found.",
        SETUP_T_pvp="Player versus player",SETUP_T_pvp_D="Battlegrounds, honor, duels, opponents.",
        TIP_SETUP_TYPE="Opens the ready-made page for it and ends the setup. It does not change the recording.",
        SETUP_MORE_H="Or get to know it first:",
        SETUP_END_LESSONS="Show the lessons",
        SETUP_AI_BUILD="Build displays with AI",TIP_SETUP_AI_BUILD="Opens the guide: you tell an AI what you want to see, it shows you a draft, and you paste the result.",
    },
}
local L=ns.Locale
for lang,list in pairs(TEXT) do
    L.TEXT[lang]=L.TEXT[lang] or {}
    for k,v in pairs(list) do L.TEXT[lang][k]=v end
end
local function T(key,...) return L.get(key,...) end

Setup.STEPS={"welcome","ways","end"}
Setup.STYLES={"mixed","farmer","trader","pve","traveller","collector","pvp"}

local function ui()
    if type(OmniViewDB)~="table" then return {} end
    OmniViewDB.ui=type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
    return OmniViewDB.ui
end
function Setup.done() return ui().setupDone==true end
function Setup.markDone() ui().setupDone=true end

-- The play style sorts lessons and opens pages, nothing else. Up to 0.2.72 it was kept with the recording settings.
function Setup.style()
    local id=ui().playStyle
    if id==nil and type(OmniViewDB)=="table" and type(OmniViewDB.recording)=="table" then id=OmniViewDB.recording.playerType end
    for _,s in ipairs(Setup.STYLES) do if s==id then return id end end
end
function Setup.setStyle(id) ui().playStyle=id end

function Setup.hourText(bytes)
    if bytes==nil then return T("SETUP_HOUR_UNKNOWN") end
    if bytes<1024 then return T("SETUP_HOUR_NONE") end
    return T("SETUP_HOUR",L.bytes(bytes))
end

local function build()
    local Th,R=ns.Theme,ns.Recording
    local w=Th.CreateWindow("OmniViewSetup",640,520)
    w:SetFrameStrata("DIALOG")
    w.header=Th.CreateHeader(w,"OmniView",T("SETUP_TITLE"))
    if w.header.close then w.header.close:SetScript("OnClick",function() Setup.Close() end) end
    w.header.logo:Hide(); w.header.title:Hide(); w.header.version:Hide(); w.header.subtitle:Hide()
    local wordmark=w.header:CreateTexture(nil,"ARTWORK")
    wordmark:SetTexture(Th.WordmarkPath())
    wordmark:SetSize(144,36)
    wordmark:SetPoint("CENTER")
    w.header.wordmark=wordmark
    w.language=Th.CreateButton(w.header,T("LANGUAGE",T("LANG_"..L.choice())),132,22,"default",function()
        L.cycle()
        S.Rebuild()
    end)
    w.language:SetPoint("RIGHT",w.header,"RIGHT",-38,0)
    Th.SetTip(w.language,T("TIP_OPT_LANG"))
    local top=-Th.HEADER_HEIGHT-14
    w.step=Th.CreateText(w,"GameFontHighlightSmall","muted")
    w.step:SetPoint("TOPRIGHT",-20,top)
    w.title=Th.CreateText(w,"GameFontNormalLarge","accent")
    w.title:SetPoint("TOPLEFT",20,top); w.title:SetPoint("RIGHT",w.step,"LEFT",-10,0); w.title:SetJustifyH("LEFT")
    w.body=Th.CreateText(w,"GameFontHighlight","text")
    w.body:SetPoint("TOPLEFT",20,top-28); w.body:SetPoint("RIGHT",-20,0); w.body:SetJustifyH("LEFT")
    w.pages={}
    w.back=Th.CreateButton(w,T("SETUP_BACK"),120,26,"default",function() Setup.Go(w.index-1) end)
    w.back:SetPoint("BOTTOMLEFT",20,16)
    w.skip=Th.CreateButton(w,T("SETUP_SKIP"),120,26,"ghost",function() Setup.Close() end)
    w.skip:SetPoint("BOTTOMLEFT",20,16)
    w.next=Th.CreateButton(w,T("SETUP_NEXT"),160,26,"primary",function()
        if w.index>=#Setup.STEPS then Setup.Close() else Setup.Go(w.index+1) end
    end)
    w.next:SetPoint("BOTTOMRIGHT",-20,16)
    -- every page is a frame below the text; its y offset follows the text height
    local function page(id)
        local p=CreateFrame("Frame",nil,w)
        p:SetPoint("LEFT",0,0); p:SetPoint("RIGHT",0,0); p:SetPoint("BOTTOM",0,52)
        p:Hide()
        w.pages[id]=p
        return p
    end
    do
        local p=page("welcome")
        p.chips={}
        for i,v in ipairs(Th.TIP_TRIGGERS) do
            local b=S.Chip(p,T("SETUP_TRIGGER_"..v),function() Th.SetTipTrigger(v); p:Refresh() end,250)
            b:SetPoint("TOPLEFT",20+(i-1)*258,-4); b.value=v
            p.chips[i]=b
        end
        p.sample=S.Chip(p,T("SETUP_SAMPLE"),function() end,160)
        p.sample:SetPoint("TOPLEFT",20,-52)
        Th.SetTip(p.sample,T("SETUP_SAMPLE_TIP"))
        p.instruction=Th.CreateText(p,"GameFontHighlightSmall","muted")
        p.instruction:SetPoint("LEFT",p.sample,"RIGHT",10,0)
        p.instruction:SetPoint("RIGHT",-20,0)
        -- who switched something off in an earlier version sees it here and gets it back with one click
        p.offText=Th.CreateText(p,"GameFontHighlightSmall","warning")
        p.offText:SetPoint("TOPLEFT",20,-104); p.offText:SetPoint("RIGHT",-20,0); p.offText:SetJustifyH("LEFT")
        p.allOn=Th.CreateButton(p,T("REC_ALL_ON"),220,26,"default",function() R.everythingOn(); p:Refresh() end)
        p.allOn:SetPoint("TOPLEFT",20,-136)
        Th.SetTip(p.allOn,T("TIP_REC_ALL_ON"))
        function p:Refresh()
            local mode=Th.TipTrigger()
            for _,b in ipairs(self.chips) do b:SetActive(b.value==mode) end
            self.instruction:SetText(T("SETUP_SAMPLE_"..mode))
            local off=R.offCount()
            self.offText:SetText(T("SETUP_OFF",off))
            self.offText:SetShown(off>0); self.allOn:SetShown(off>0)
        end
    end
    do
        local p=page("ways")
        local function text(parent,font,color)
            local fs=Th.CreateText(parent,font,color)
            fs:SetJustifyH("LEFT"); if fs.SetWordWrap then fs:SetWordWrap(true) end
            return fs
        end
        local GO={
            {"BUILD",function() S.OpenAIGuide() end},
            {"ASK",function() S.Select("export") end},
            {"ALL",function() S.Select("help"); ns.UI.Help.Select(S.views.help,"ai_companion") end}}
        p.ways={}
        for i,g in ipairs(GO) do
            local box=CreateFrame("Frame",nil,p,Th.BACKDROP_TEMPLATE)
            Th.ApplySoftBackdrop(box,"panel","accent")
            box.title=text(box,"GameFontNormal","accent"); box.title:SetText(i..". "..T("WAY_"..g[1].."_H"))
            box.text=text(box,"GameFontHighlightSmall","text"); box.text:SetText(T("WAY_"..g[1]))
            box.example=text(box,"GameFontHighlightSmall","muted"); box.example:SetText(T("WAY_"..g[1].."_EX"))
            box.go=Th.CreateButton(box,T("SETUP_GO_"..g[1]),140,24,"default",function() Setup.Close(); g[2]() end)
            Th.SetTip(box.go,T("TIP_SETUP_GO"))
            p.ways[i]=box
        end
        local function extra(head,body)
            local e={head=text(p,"GameFontNormal","accent"),body=text(p,"GameFontHighlightSmall","text")}
            e.head:SetText(head); e.body:SetText(body)
            return e
        end
        p.share=extra(T("SETUP_SHARE_H"),T("SETUP_SHARE"))
        p.companion=extra(T("SETUP_COMPANION_H"),ns.UI.CompanionNote.text(true))
        p.link=Th.CreateButton(p,T("HELP_LINK"),140,24,"default",function() ns.UI.CompanionNote.Show() end)
        Th.SetTip(p.link,T("TIP_HELP_LINK"))
        local function high(fs) return math.ceil(fs.GetStringHeight and tonumber(fs:GetStringHeight()) or 14) end
        local function put(fs,x,y,width) fs:ClearAllPoints(); fs:SetPoint("TOPLEFT",x,-y); fs:SetWidth(width) end
        -- places everything below each other and returns the height the page needs
        function p:Refresh()
            local W=600
            local y=0
            for _,box in ipairs(self.ways) do
                put(box.title,12,9,W-176); local h=9+high(box.title)+4
                put(box.text,12,h,W-176); h=h+high(box.text)+4
                put(box.example,12,h,W-176); h=h+high(box.example)+10
                box:ClearAllPoints(); box:SetPoint("TOPLEFT",20,-y); box:SetSize(W,h)
                box.go:ClearAllPoints(); box.go:SetPoint("RIGHT",-12,0)
                y=y+h+8
            end
            local function place(e,width)
                put(e.head,24,y+4,width); y=y+4+high(e.head)+3
                put(e.body,24,y,width); y=y+high(e.body)+8
            end
            place(self.share,W-8)
            local offer=not ns.UI.CompanionNote.installed()
            self.companion.head:SetShown(offer); self.companion.body:SetShown(offer); self.link:SetShown(offer)
            if offer then
                self.link:ClearAllPoints(); self.link:SetPoint("TOPLEFT",20+W-152,-(y+8))
                place(self.companion,W-172)
            end
            return y
        end
    end
    do
        local p=page("end")
        p.rows={}
        for i,id in ipairs(Setup.STYLES) do
            local y=-4-(i-1)*30
            local b=S.Chip(p,T("SETUP_T_"..id),function() Setup.Finish(id) end,170)
            b:SetPoint("TOPLEFT",20,y); b.id=id
            Th.SetTip(b,T("TIP_SETUP_TYPE"))
            local d=Th.CreateText(p,"GameFontHighlightSmall","text")
            d:SetPoint("LEFT",b,"RIGHT",10,0); d:SetPoint("RIGHT",-20,0); d:SetJustifyH("LEFT")
            d:SetText(T("SETUP_T_"..id.."_D"))
            p.rows[i]={button=b,desc=d,id=id}
        end
        local y=-18-#Setup.STYLES*30
        p.more=Th.CreateText(p,"GameFontHighlightSmall","muted")
        p.more:SetPoint("TOPLEFT",20,y); p.more:SetText(T("SETUP_MORE_H"))
        -- R4-03: the tour is offered, never started on its own
        p.tour=Th.CreateButton(p,T("TOUR_START"),180,26,"default",function() Setup.Close(); ns.UI.Tour.Start() end)
        p.tour:SetPoint("TOPLEFT",20,y-20)
        p.lessons=Th.CreateButton(p,T("SETUP_END_LESSONS"),180,26,"default",function() Setup.Close(); ns.UI.Lessons.Open() end)
        p.lessons:SetPoint("TOPLEFT",210,y-20)
        p.build=Th.CreateButton(p,T("SETUP_AI_BUILD"),180,26,"default",function() Setup.Close(); S.OpenAIGuide() end)
        p.build:SetPoint("TOPLEFT",400,y-20)
        Th.SetTip(p.build,T("TIP_SETUP_AI_BUILD"))
        function p:Refresh()
            local chosen=Setup.style()
            for _,row in ipairs(self.rows) do row.button:SetActive(row.id==chosen) end
        end
    end
    return w
end

function Setup.Go(index)
    local w=Setup.window
    if not w then return end
    index=math.max(1,math.min(#Setup.STEPS,index))
    w.index=index
    local id=Setup.STEPS[index]
    w.language:SetShown(index==1)
    w.title:SetText(T("SETUP_"..id.."_H"))
    w.body:SetText(T(id=="ways" and "WAY_LEAD" or "SETUP_"..id,T("SETUP_DONE")))
    w.step:SetText(T("SETUP_STEP",index,#Setup.STEPS))
    local h=w.body.GetStringHeight and w.body:GetStringHeight()
    h=type(h)=="number" and h>0 and h or 60
    for pid,p in pairs(w.pages) do
        if pid==id then
            p:ClearAllPoints()
            p:SetPoint("TOPLEFT",w,"TOPLEFT",0,-ns.Theme.HEADER_HEIGHT-14-28-h-14)
            p:SetPoint("BOTTOMRIGHT",w,"BOTTOMRIGHT",0,52)
            p:Show()
            local need=p:Refresh() or 0
            w:SetHeight(math.max(520,math.ceil(ns.Theme.HEADER_HEIGHT+14+28+h+14+need+10+52)))
        else p:Hide() end
    end
    w.back:SetShown(index>1); w.skip:SetShown(index==1)
    w.next:SetLabel(T(index>=#Setup.STEPS and "SETUP_DONE" or "SETUP_NEXT"))
    w.current=id
end

function Setup.Open(index)
    if type(CreateFrame)~="function" or not UIParent or not ns.Recording then return nil end
    if not Setup.window then Setup.window=build() end
    Setup.window:Show(); if Setup.window.Raise then Setup.window:Raise() end
    Setup.Go(index or 1)
    return Setup.window
end
-- Closing at any step counts as done: the window does not come back on its own.
function Setup.Close()
    Setup.markDone()
    if Setup.window then Setup.window:Hide() end
    if S.active=="recording" then S.Select("recording") end
end
-- A play style was picked: its ready page opens and the setup is over.
function Setup.Finish(style)
    local first=not Setup.done()
    Setup.setStyle(style)
    Setup.Close()
    S.OpenStarterWorkspaces(style,first)
end

-- Opened once, the first time the OmniView window is shown.
function Setup.MaybeOpen()
    if Setup.done() or (Setup.window and Setup.window:IsShown()) then return end
    Setup.Open(1)
end
-- Language or colour change rebuilds windows; the setup is built anew the next time.
function Setup.Reset()
    if Setup.window then Setup.window:Hide() end
    Setup.window=nil
end
