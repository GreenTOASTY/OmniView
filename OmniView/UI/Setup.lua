local _,ns=...
-- R4-231 (owner 21.12.2026): "Es sollten 3 Seiten sein": a welcome page, a page on the other features and the
-- Companion, and the page on building displays with AI after the owner's design (OmniView_KI_Infoseite_v7.html).
-- One way forward and one way back; only the last page ends the setup. The tooltip page is gone. Earlier forms:
-- R4-181/R4-203 (three pages with play styles and several ways out), R4-80, R4-110, R4-140.
-- Shown once when OmniView first opens; again from the options.
local S=ns.UI.Standalone
local Setup={}
ns.UI.Setup=Setup

local TEXT={
    de={
        SETUP_TITLE="Ersteinrichtung",SETUP_STEP="%d / %d",
        SETUP_NEXT="Weiter",SETUP_BACK="Zurück",SETUP_DONE="Los geht's",TIP_SETUP_NEXT="Zur nächsten Seite der Einführung.",
        TIP_SETUP_DONE="Beendet die Einführung und öffnet die sechs fertigen Seiten (Farmen, Kampfplatz, Gold, Kämpfe, Sammeln, Karten).",
        TIP_SETUP_DONE_AGAIN="Beendet die Einführung. Deine Seiten bleiben, wie sie sind.",
        SETUP_AGAIN="Ersteinrichtung starten",TIP_OPT_SETUP="Zeigt noch einmal die kurze Einführung in OmniView, den Companion und das Bauen mit KI.",
        SETUP_HOUR="etwa %s je Spielstunde",SETUP_HOUR_NONE="kaum Speicher",SETUP_HOUR_UNKNOWN="Speicherbedarf noch nicht gemessen",
        SETUP_OFF="Bei dir sind %d Datenarten oder Chatkanäle ausgeschaltet. Davon wird nichts aufgezeichnet.",
        SETUP_P1_BRAND="OMNIVIEW / WILLKOMMEN",SETUP_P1_H="Willkommen bei OmniView",
        SETUP_P1="OmniView schreibt beim Spielen mit, was Add-ons lesen dürfen: Gold, Beute, Kämpfe, Wege, Quests und vieles mehr. Daraus macht es Zahlen, Diagramme und Karten. Du musst nichts einstellen, alles ist schon an.",
        SETUP_P1_A_H="Aufzeichnen",SETUP_P1_A="Läuft von selbst und spart Platz.",
        SETUP_P1_B_H="Auswerten",SETUP_P1_B="Fertige Seiten im Workspace.",
        SETUP_P1_C_H="Anzeigen",SETUP_P1_C="Als HUD direkt im Spiel.",
        SETUP_P1_PRIVATE_H="Deine Daten bleiben bei dir",
        SETUP_P1_PRIVATE="Alles wird auf deinem Rechner gespeichert. Nichts verlässt ihn, außer du gibst es selbst weiter.",
        SETUP_P1_NEXT="Auf den nächsten Seiten: was OmniView noch kann, wofür es den Companion gibt und wie eine KI dir eigene Anzeigen baut.",
        SETUP_P2_BRAND="OMNIVIEW / FUNKTIONEN",SETUP_P2_H="Was OmniView noch kann",
        SETUP_P2_PAGES_H="Fertige Seiten",SETUP_P2_PAGES="Farmen, Gold, Kämpfe, Sammeln, Karten und PvP: mit Knöpfen, Zielen, Diagrammen und einer Karte für alles. Mit „+“ oben legst du weitere an.",
        SETUP_P2_HUD_H="Auf deinem Bildschirm",SETUP_P2_HUD="Zieh eine Anzeige aus dem Fenster, dann bleibt sie beim Spielen sichtbar. Auf Wunsch nur in der Stadt oder im Kampf.",
        SETUP_P2_ASK_H="Frag deine Daten",SETUP_P2_ASK="Der KI-Export macht aus einem Zeitraum einen Text für ChatGPT, Claude oder Gemini. Dann fragst du zum Beispiel: „Womit verdiene ich am meisten?“",
        SETUP_P2_SHARE_H="Teilen",SETUP_P2_SHARE="Schick Anzeigen und ganze Seiten im Chat an andere mit OmniView. Geteilt wird nur der Aufbau, nie deine Daten.",
        SETUP_P2_CMP_H="Der Companion",
        SETUP_P2_CMP="Ein kleines Windows-Programm, das neben dem Spiel läuft. Das Spiel kann nur begrenzt viele Daten behalten. Der Companion sichert ältere Daten, wertet das Kampflog aus und schreibt alles in eine Datenbank, die deine KI lesen kann. OmniView funktioniert auch ohne ihn.",
        SETUP_P2_CMP_OK="Bei dir ist der Companion schon eingerichtet.",
        SETUP_P3_BRAND="OMNIVIEW / KI-ANLEITUNG",SETUP_P3_H="Individuelle Anzeigen mit KI erstellen",
        SETUP_P3="In drei einfachen Schritten, ohne Programmierkenntnisse.",
        SETUP_S1_H="KI-Spezifikation kopieren",SETUP_S1="Öffne im Workspace rechts die „Bibliothek“ und klicke auf „Spezifikation für KI“. Kopiere sie und füge sie in eine KI deiner Wahl ein.",
        SETUP_S2_H="Beschreibe deine Idee",SETUP_S2="Beschreibe deine gewünschte Anzeige. Die KI zeigt dir zuerst einen Entwurf, den du bei Bedarf anpassen lassen kannst.",
        SETUP_S3_H="Anzeige importieren",SETUP_S3="Gefällt dir der Entwurf, lass die KI den JSON-Code erstellen. Kopiere ihn in OmniView unter Bibliothek › „Importieren“, prüfe ihn und füge die Anzeige hinzu.",
        SETUP_V_SPEC="KI-Spezifikation",SETUP_V_PASTE="Einfügen",SETUP_V_CHAT="KI-Chat",SETUP_V_PASTED="Text eingefügt",SETUP_V_INPUT="Nachricht schreiben …",
        SETUP_V_YOU="Du",SETUP_V_WISH="Erstelle mir eine Anzeige, die meinen Goldverdienst pro Stunde und dessen Verlauf zeigt.",
        SETUP_V_AI="KI · So könnte deine Anzeige aussehen:",SETUP_V_GPH="Gold pro Stunde",SETUP_V_OK="Passt der Entwurf so?",
        SETUP_V_YES="Du: Ja, erstelle den JSON-Code.",SETUP_V_IMPORT="OmniView · Importieren",SETUP_V_JSON="Definition (JSON)",
        SETUP_V_CHECK="Prüfen",SETUP_V_ADD="In aktuellen Workspace",
        SETUP_P3_NOTE_H="Hinweis zur KI-Nutzung",
        SETUP_P3_NOTE="Wie gut die Anzeigen werden, hängt vom KI-Modell ab. Stärkere Modelle setzen auch schwierige Wünsche zuverlässiger um. Ein fehlerfreies Ergebnis ist nicht garantiert.",
        SETUP_P3_TOUR="Den Rundgang durch OmniView startest du jederzeit oben im Fenster mit „Rundgang“.",
        SETUP_P3_TOUR_FIRST="„Los geht's“ öffnet die fertigen Seiten. Den Rundgang startest du jederzeit oben im Fenster mit „Rundgang“.",
        SETUP_T_mixed="Von allem etwas",SETUP_T_farmer="Farmer",SETUP_T_trader="Händler",SETUP_T_pve="PvE und Leveln",
        SETUP_T_traveller="Reisender",SETUP_T_collector="Sammler",SETUP_T_pvp="Spieler gegen Spieler",
    },
    en={
        SETUP_TITLE="First setup",SETUP_STEP="%d / %d",
        SETUP_NEXT="Next",SETUP_BACK="Back",SETUP_DONE="Let's go",TIP_SETUP_NEXT="To the next page of the introduction.",
        TIP_SETUP_DONE="Ends the introduction and opens the six ready-made pages (farming, battleground, gold, fights, gathering, maps).",
        TIP_SETUP_DONE_AGAIN="Ends the introduction. Your pages stay as they are.",
        SETUP_AGAIN="Run first setup",TIP_OPT_SETUP="Shows the short introduction to OmniView, the Companion and building with AI again.",
        SETUP_HOUR="about %s per hour of play",SETUP_HOUR_NONE="hardly any storage",SETUP_HOUR_UNKNOWN="storage need not measured yet",
        SETUP_OFF="%d kinds of data or chat channels are switched off for you. Nothing is recorded for them.",
        SETUP_P1_BRAND="OMNIVIEW / WELCOME",SETUP_P1_H="Welcome to OmniView",
        SETUP_P1="While you play, OmniView records what add-ons may read: gold, loot, fights, trails, quests and much more. It turns that into numbers, charts and maps. There is nothing to set up, everything is already on.",
        SETUP_P1_A_H="Record",SETUP_P1_A="Runs on its own and saves space.",
        SETUP_P1_B_H="Evaluate",SETUP_P1_B="Ready-made pages in the workspace.",
        SETUP_P1_C_H="Display",SETUP_P1_C="As a HUD right in the game.",
        SETUP_P1_PRIVATE_H="Your data stays with you",
        SETUP_P1_PRIVATE="Everything is stored on your computer. Nothing leaves it unless you pass it on yourself.",
        SETUP_P1_NEXT="On the next pages: what else OmniView can do, what the Companion is for and how an AI builds your own displays.",
        SETUP_P2_BRAND="OMNIVIEW / FEATURES",SETUP_P2_H="What else OmniView can do",
        SETUP_P2_PAGES_H="Ready-made pages",SETUP_P2_PAGES="Farming, gold, fights, gathering, maps and PvP: with buttons, goals, charts and a map for everything. \"+\" at the top adds more.",
        SETUP_P2_HUD_H="On your screen",SETUP_P2_HUD="Drag a display out of the window and it stays visible while you play. If you like, only in a city or in combat.",
        SETUP_P2_ASK_H="Ask your data",SETUP_P2_ASK="The AI export turns a period into text for ChatGPT, Claude or Gemini. Then you ask, for example: \"What earns me the most?\"",
        SETUP_P2_SHARE_H="Share",SETUP_P2_SHARE="Send displays and whole pages in the chat to others with OmniView. Only the layout is shared, never your data.",
        SETUP_P2_CMP_H="The Companion",
        SETUP_P2_CMP="A small Windows program that runs beside the game. The game can keep only a limited amount of data. The Companion backs up older data, evaluates the combat log and writes everything into a database your AI can read. OmniView also works without it.",
        SETUP_P2_CMP_OK="The Companion is already set up for you.",
        SETUP_P3_BRAND="OMNIVIEW / AI GUIDE",SETUP_P3_H="Create your own displays with AI",
        SETUP_P3="In three simple steps, no programming needed.",
        SETUP_S1_H="Copy the AI specification",SETUP_S1="In the workspace, open the \"Library\" on the right and click \"Specification for AI\". Copy it and paste it into an AI of your choice.",
        SETUP_S2_H="Describe your idea",SETUP_S2="Describe the display you want. The AI first shows you a draft that you can have changed if needed.",
        SETUP_S3_H="Import the display",SETUP_S3="If you like the draft, let the AI write the JSON code. Paste it into OmniView under Library › \"Import\", check it and add the display.",
        SETUP_V_SPEC="AI specification",SETUP_V_PASTE="Paste",SETUP_V_CHAT="AI chat",SETUP_V_PASTED="Text pasted",SETUP_V_INPUT="Write a message …",
        SETUP_V_YOU="You",SETUP_V_WISH="Make me a display that shows my gold earned per hour and how it develops.",
        SETUP_V_AI="AI · Your display could look like this:",SETUP_V_GPH="Gold per hour",SETUP_V_OK="Does the draft fit?",
        SETUP_V_YES="You: Yes, write the JSON code.",SETUP_V_IMPORT="OmniView · Import",SETUP_V_JSON="Definition (JSON)",
        SETUP_V_CHECK="Check",SETUP_V_ADD="Into current workspace",
        SETUP_P3_NOTE_H="Note on using AI",
        SETUP_P3_NOTE="How good the displays turn out depends on the AI model. Stronger models handle difficult wishes more reliably. A flawless result is not guaranteed.",
        SETUP_P3_TOUR="Start the tour through OmniView at any time with \"Tour\" at the top of the window.",
        SETUP_P3_TOUR_FIRST="\"Let's go\" opens the ready-made pages. Start the tour at any time with \"Tour\" at the top of the window.",
        SETUP_T_mixed="A bit of everything",SETUP_T_farmer="Farmer",SETUP_T_trader="Trader",SETUP_T_pve="PvE and levelling",
        SETUP_T_traveller="Traveller",SETUP_T_collector="Collector",SETUP_T_pvp="Player versus player",
    },
}
local L=ns.Locale
for lang,list in pairs(TEXT) do
    L.TEXT[lang]=L.TEXT[lang] or {}
    for k,v in pairs(list) do L.TEXT[lang][k]=v end
end
local function T(key,...) return L.get(key,...) end

Setup.STEPS={"welcome","features","ai"}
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

-- The look of the owner's design: dark cards, gold numbers and accents, small pictures of each step.
local WHITE="Interface\\Buttons\\WHITE8x8"
local CIRCLE="Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local PAL={bg="171b22",card="202630",chat="1c222b",edge="49515d",line="303640",gold="e5c478",brass="a68a56",
    text="e5e7eb",muted="a6afbb",soft="cbd2dc",bubble="344153",code="10141a",codeText="b9d6c3",preview="12161c",
    previewEdge="746443",bar="b49a60",barDim="766b50",ok="b6d2b9",fake="3a3326",fakeEdge="8e764c",fakeText="e7ca91",warn="f2bd4d"}
local function rgb(hex) return tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255 end
Setup.W,Setup.H,Setup.X=860,692,36
local function font(size,head)
    if type(CreateFont)~="function" then return size>=16 and "GameFontNormalLarge" or "GameFontHighlightSmall" end
    local name="OmniViewSetup"..(head and "H" or "T")..size
    if not _G[name] then
        local f=CreateFont(name)
        local C=ns.WorkspaceChrome
        if f and f.SetFont and C then
            f:SetFont(head and C.FONT_HEAD or C.FONT_TEXT,size,"")
            if f.SetShadowOffset then f:SetShadowOffset(1,-1) end
            if f.SetShadowColor then f:SetShadowColor(0,0,0,0.6) end
        end
    end
    return name
end
-- a text at x,y (from the top left of parent) with a fixed width; it wraps and grows downwards
local function label(parent,x,y,width,size,color,text,justify,head)
    local fs=parent:CreateFontString(nil,"OVERLAY",font(size,head))
    fs:SetTextColor(rgb(color))
    fs:SetJustifyH(justify or "LEFT"); fs:SetJustifyV("TOP")
    if fs.SetWordWrap then fs:SetWordWrap(true) end
    fs:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y); fs:SetWidth(width)
    fs:SetText(text or "")
    return fs
end
local function rect(parent,x,y,w,h,fill,edge)
    local f=CreateFrame("Frame",nil,parent)
    f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y); f:SetSize(w,h)
    if fill then
        local t=f:CreateTexture(nil,"BACKGROUND")
        t:SetAllPoints(); t:SetTexture(WHITE); t:SetVertexColor(rgb(fill))
    end
    if edge then
        for _,side in ipairs({{"TOPLEFT","TOPRIGHT",true},{"BOTTOMLEFT","BOTTOMRIGHT",true},{"TOPLEFT","BOTTOMLEFT"},{"TOPRIGHT","BOTTOMRIGHT"}}) do
            local t=f:CreateTexture(nil,"BORDER")
            t:SetTexture(WHITE); t:SetVertexColor(rgb(edge))
            t:SetPoint(side[1]); t:SetPoint(side[2])
            if side[3] then t:SetHeight(1) else t:SetWidth(1) end
        end
    end
    return f
end
local function icon(parent,x,y,size,path)
    local t=parent:CreateTexture(nil,"ARTWORK")
    t:SetTexture(path); t:SetSize(size,size)
    if t.SetTexCoord then t:SetTexCoord(0.07,0.93,0.07,0.93) end
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    return t
end
-- a gold arrow pointing right, drawn with lines (the client fonts have no arrow glyph)
local function arrow(parent,x,y,w)
    if not parent.CreateLine then return end
    local r,g,b=rgb(PAL.gold)
    local function line(x1,y1,x2,y2)
        local l=parent:CreateLine(nil,"ARTWORK")
        l:SetThickness(2); l:SetColorTexture(r,g,b,1)
        l:SetStartPoint("TOPLEFT",parent,x1,-y1); l:SetEndPoint("TOPLEFT",parent,x2,-y2)
    end
    line(x,y,x+w,y); line(x+w-7,y-6,x+w,y); line(x+w-7,y+6,x+w,y)
end
local function badge(parent,x,y,n)
    local outer=parent:CreateTexture(nil,"ARTWORK")
    outer:SetTexture(CIRCLE); outer:SetVertexColor(rgb(PAL.brass)); outer:SetSize(34,34)
    outer:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    local inner=parent:CreateTexture(nil,"ARTWORK",nil,1)
    inner:SetTexture(CIRCLE); inner:SetVertexColor(rgb(PAL.bg)); inner:SetSize(31,31)
    inner:SetPoint("CENTER",outer,"CENTER",0,0)
    local fs=parent:CreateFontString(nil,"OVERLAY",font(15,true))
    fs:SetTextColor(rgb(PAL.gold)); fs:SetJustifyH("CENTER")
    fs:SetPoint("CENTER",outer,"CENTER",0,0); fs:SetText(tostring(n))
    return fs
end
local function rule(parent,y)
    local t=parent:CreateTexture(nil,"BORDER")
    t:SetTexture(WHITE); t:SetVertexColor(rgb(PAL.line))
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",Setup.X,-y); t:SetSize(Setup.W-2*Setup.X,1)
end
-- a small window of a chat or of OmniView with its title bar
local function windowBox(parent,x,y,w,h,title)
    local f=rect(parent,x,y,w,h,PAL.chat,PAL.edge)
    local bar=rect(f,0,0,w,22,nil,nil)
    local t=bar:CreateTexture(nil,"BORDER"); t:SetTexture(WHITE); t:SetVertexColor(rgb(PAL.edge))
    t:SetPoint("BOTTOMLEFT"); t:SetPoint("BOTTOMRIGHT"); t:SetHeight(1)
    label(f,10,5,w-20,11,PAL.text,title)
    return f
end
local function fakeButton(parent,x,y,w,text)
    local f=rect(parent,x,y,w,20,PAL.fake,PAL.fakeEdge)
    label(f,4,4,w-8,10,PAL.fakeText,text,"CENTER")
    return f
end
-- the display the AI drafts: gold per hour with a small course
local function preview(parent,x,y,w,h,chartWidth)
    local f=rect(parent,x,y,w,h,PAL.preview,PAL.previewEdge)
    local small=h<40
    label(f,8,small and 3 or 5,w-chartWidth-20,10,PAL.muted,T("SETUP_V_GPH"))
    label(f,8,small and 16 or 19,w-chartWidth-20,small and 13 or 17,PAL.gold,"42g 80s",nil,true)
    local heights={0.35,0.60,0.45,0.80,0.55,0.95,0.70}
    local bw=math.floor((chartWidth-6*4)/7)
    for i,k in ipairs(heights) do
        local t=f:CreateTexture(nil,"ARTWORK")
        t:SetTexture(WHITE); t:SetVertexColor(rgb(i%3==0 and PAL.barDim or PAL.bar))
        t:SetSize(bw,math.max(2,math.floor((h-12)*k)))
        t:SetPoint("BOTTOMLEFT",f,"BOTTOMLEFT",w-chartWidth-8+(i-1)*(bw+4),6)
    end
    return f
end
local function codeBox(parent,x,y,w,h)
    local f=rect(parent,x,y,w,h,PAL.code,"3b4654")
    label(f,6,5,w-12,10,PAL.codeText,'{\n  "omniview": "component/2",\n  "title": "'..T("SETUP_V_GPH")..'", …\n}')
    return f
end
local function pageHead(p,brand,title,lead)
    p.brand=label(p,Setup.X,0,Setup.W-2*Setup.X,10,"c9a66a",brand)
    p.title=label(p,Setup.X,16,Setup.W-2*Setup.X,24,PAL.text,title,nil,true)
    if lead then p.lead=label(p,Setup.X,52,Setup.W-2*Setup.X,13,PAL.muted,lead) end
end

local function build()
    local Th,R=ns.Theme,ns.Recording
    local W,H,X=Setup.W,Setup.H,Setup.X
    local w=Th.CreateWindow("OmniViewSetup",W,H)
    w:SetFrameStrata("DIALOG")
    local bg=w:CreateTexture(nil,"BACKGROUND",nil,1)
    bg:SetTexture(WHITE); bg:SetVertexColor(rgb(PAL.bg)); bg:SetPoint("TOPLEFT",1,-1); bg:SetPoint("BOTTOMRIGHT",-1,1)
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
    w.step=label(w.header,20,22,80,12,PAL.muted,"")
    w.pages={}
    w.back=Th.CreateButton(w,T("SETUP_BACK"),120,26,"default",function() Setup.Go(w.index-1) end)
    w.back:SetPoint("BOTTOMLEFT",X,14)
    w.next=Th.CreateButton(w,T("SETUP_NEXT"),160,26,"primary",function()
        if w.index>=#Setup.STEPS then Setup.Done() else Setup.Go(w.index+1) end
    end)
    w.next:SetPoint("BOTTOMRIGHT",-X,14)
    Th.SetTip(w.next,function() return T(w.index and w.index>=#Setup.STEPS and (Setup.done() and "TIP_SETUP_DONE_AGAIN" or "TIP_SETUP_DONE") or "TIP_SETUP_NEXT") end)
    w.hint=label(w,X+140,H-46,W-2*X-140-180,11,PAL.muted,"","CENTER")
    local top=Th.HEADER_HEIGHT+14
    local function page(id)
        local p=CreateFrame("Frame",nil,w)
        p:SetPoint("TOPLEFT",w,"TOPLEFT",0,-top); p:SetSize(W,H-top-54)
        p:Hide()
        w.pages[id]=p
        return p
    end
    -- 1: what OmniView does
    do
        local p=page("welcome")
        pageHead(p,T("SETUP_P1_BRAND"),T("SETUP_P1_H"),T("SETUP_P1"))
        local tiles={{"A","Interface\\Icons\\INV_Misc_Note_01"},{"B","Interface\\Icons\\INV_Misc_Map_01"},{"C","Interface\\Icons\\Spell_Holy_MindVision"}}
        local tw=230
        local gap=(W-2*X-3*tw)/2
        for i,t in ipairs(tiles) do
            local x=X+(i-1)*(tw+gap)
            local tile=rect(p,x,122,tw,150,PAL.card,PAL.edge)
            icon(tile,(tw-40)/2,20,40,t[2])
            label(tile,10,74,tw-20,16,PAL.text,T("SETUP_P1_"..t[1].."_H"),"CENTER",true)
            label(tile,14,102,tw-28,12,PAL.muted,T("SETUP_P1_"..t[1]),"CENTER")
            if i<3 then arrow(p,x+tw+10,197,gap-20) end
        end
        local private=rect(p,X,296,W-2*X,66,PAL.card,PAL.edge)
        icon(private,16,17,32,"Interface\\Icons\\INV_Misc_Key_03")
        label(private,62,13,W-2*X-80,14,PAL.gold,T("SETUP_P1_PRIVATE_H"),nil,true)
        label(private,62,35,W-2*X-80,12,PAL.muted,T("SETUP_P1_PRIVATE"))
        -- who switched something off in an earlier version sees it here and gets it back with one click
        p.offText=label(p,X,380,W-2*X-250,12,PAL.warn,"")
        p.allOn=Th.CreateButton(p,T("REC_ALL_ON"),220,26,"default",function() R.everythingOn(); p:Refresh() end)
        p.allOn:SetPoint("TOPRIGHT",p,"TOPRIGHT",-X,-378)
        Th.SetTip(p.allOn,T("TIP_REC_ALL_ON"))
        p.next=label(p,X,436,W-2*X,13,PAL.soft,T("SETUP_P1_NEXT"))
        function p:Refresh()
            local off=R.offCount()
            self.offText:SetText(T("SETUP_OFF",off))
            self.offText:SetShown(off>0); self.allOn:SetShown(off>0)
        end
    end
    -- 2: the other features and the Companion
    do
        local p=page("features")
        pageHead(p,T("SETUP_P2_BRAND"),T("SETUP_P2_H"))
        local cards={{"PAGES","Interface\\Icons\\INV_Misc_Book_09"},{"HUD","Interface\\Icons\\INV_Misc_Spyglass_02"},
            {"ASK","Interface\\Icons\\INV_Misc_QuestionMark"},{"SHARE","Interface\\Icons\\INV_Letter_15"}}
        local cw=(W-2*X-16)/2
        for i,c in ipairs(cards) do
            local card=rect(p,X+((i-1)%2)*(cw+16),62+math.floor((i-1)/2)*134,cw,122,PAL.card,PAL.edge)
            icon(card,14,14,34,c[2])
            label(card,60,14,cw-74,14,PAL.gold,T("SETUP_P2_"..c[1].."_H"),nil,true)
            label(card,60,36,cw-74,12,PAL.muted,T("SETUP_P2_"..c[1]))
        end
        local cmp=rect(p,X,338,W-2*X,178,PAL.card,"746443")
        icon(cmp,14,14,34,"Interface\\Icons\\INV_Misc_Gear_01")
        label(cmp,60,14,W-2*X-300,14,PAL.gold,T("SETUP_P2_CMP_H"),nil,true)
        label(cmp,60,36,W-2*X-300,12,PAL.muted,T("SETUP_P2_CMP"))
        p.cmpOk=label(cmp,W-2*X-226,40,210,12,PAL.ok,T("SETUP_P2_CMP_OK"))
        p.cmpWarn=label(cmp,W-2*X-226,76,210,10,PAL.muted,ns.UI.CompanionNote.text(true))
        p.link=Th.CreateButton(cmp,T("CMP_LINK"),210,26,"default",function() ns.UI.CompanionNote.Show() end)
        p.link:SetPoint("TOPLEFT",cmp,"TOPLEFT",W-2*X-226,-38)
        Th.SetTip(p.link,T("TIP_HELP_LINK"))
        function p:Refresh()
            local offer=not ns.UI.CompanionNote.installed()
            self.link:SetShown(offer); self.cmpWarn:SetShown(offer); self.cmpOk:SetShown(not offer)
        end
    end
    -- 3: building displays with AI, after the owner's page
    do
        local p=page("ai")
        pageHead(p,T("SETUP_P3_BRAND"),T("SETUP_P3_H"),T("SETUP_P3"))
        local TW,VW=300,460
        local function textColumn(n,x,y)
            badge(p,x,y,n)
            label(p,x+46,y+7,TW-46,17,PAL.text,T("SETUP_S"..n.."_H"),nil,true)
            label(p,x,y+44,TW,12,PAL.muted,T("SETUP_S"..n))
        end
        -- step 1: the specification goes into a chat
        local y=82
        textColumn(1,X,y)
        local v=rect(p,W-X-VW,y,VW,108)
        local tile=rect(v,0,0,140,108,PAL.card,PAL.edge)
        icon(tile,52,14,36,"Interface\\Icons\\INV_Misc_Note_01")
        label(tile,6,58,128,12,PAL.text,T("SETUP_V_SPEC"),"CENTER",true)
        label(tile,6,80,128,10,PAL.muted,"OmniView","CENTER")
        arrow(v,150,46,40)
        label(v,140,60,60,9,PAL.muted,T("SETUP_V_PASTE"),"CENTER")
        local chat=windowBox(v,VW-250,0,250,108,T("SETUP_V_CHAT"))
        local file=rect(chat,10,30,230,38,"252d38","4c5664")
        label(file,8,5,214,11,PAL.gold,T("SETUP_V_SPEC"),nil,true)
        label(file,8,21,214,10,PAL.muted,T("SETUP_V_PASTED"))
        local input=rect(chat,10,76,230,24,nil,PAL.edge)
        label(input,8,6,214,10,PAL.muted,T("SETUP_V_INPUT"))
        rule(p,y+116)
        -- step 2: the wish and the draft (picture on the left)
        y=y+124
        textColumn(2,W-X-TW,y)
        chat=windowBox(p,X,y,VW,150,T("SETUP_V_CHAT"))
        local bubble=rect(chat,70,28,VW-80,40,PAL.bubble,nil)
        label(bubble,8,5,VW-96,10,PAL.text,T("SETUP_V_YOU"),nil,true)
        label(bubble,8,19,VW-96,10,PAL.text,T("SETUP_V_WISH"))
        label(chat,10,74,VW-20,10,PAL.soft,T("SETUP_V_AI"))
        preview(chat,10,90,VW-20,40,200)
        label(chat,10,134,VW-20,10,PAL.soft,T("SETUP_V_OK"))
        rule(p,y+158)
        -- step 3: the JSON goes into OmniView
        y=y+166
        textColumn(3,X,y)
        v=rect(p,W-X-VW,y,VW,150)
        local bw=(VW-50)/2
        chat=windowBox(v,0,0,bw,150,T("SETUP_V_CHAT"))
        preview(chat,8,28,bw-16,34,70)
        label(chat,8,68,bw-16,10,PAL.ok,T("SETUP_V_YES"))
        codeBox(chat,8,84,bw-16,58)
        arrow(v,bw+8,75,34)
        local imp=windowBox(v,bw+50,0,bw,150,T("SETUP_V_IMPORT"))
        label(imp,8,28,bw-16,10,PAL.muted,T("SETUP_V_JSON"))
        codeBox(imp,8,42,bw-16,58)
        fakeButton(imp,8,104,bw-16,T("SETUP_V_CHECK"))
        fakeButton(imp,8,126,bw-16,T("SETUP_V_ADD"))
        y=y+158
        label(p,X,y,W-2*X,12,"c3cad4",T("SETUP_P3_NOTE_H"),nil,true)
        label(p,X,y+16,W-2*X,11,PAL.muted,T("SETUP_P3_NOTE"))
        function p:Refresh() end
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
    w.step:SetText(T("SETUP_STEP",index,#Setup.STEPS))
    for pid,p in pairs(w.pages) do
        if pid==id then p:Show(); p:Refresh() else p:Hide() end
    end
    w.back:SetShown(index>1)
    local last=index>=#Setup.STEPS
    w.next:SetLabel(T(last and "SETUP_DONE" or "SETUP_NEXT"))
    w.hint:SetText(last and T(Setup.done() and "SETUP_P3_TOUR" or "SETUP_P3_TOUR_FIRST") or "")
    w.current=id
end

function Setup.Open(index)
    if type(CreateFrame)~="function" or not UIParent or not ns.Recording then return nil end
    if not Setup.window then Setup.window=build() end
    local w=Setup.window
    -- a small screen (high UI scale) still shows the whole window
    local room=UIParent.GetHeight and tonumber(UIParent:GetHeight())
    if room and room>0 and w.SetScale then w:SetScale(math.min(1,(room-24)/Setup.H)) end
    w:Show(); if w.Raise then w:Raise() end
    Setup.Go(index or 1)
    return w
end
-- Closing at any step counts as done: the window does not come back on its own.
function Setup.Close()
    Setup.markDone()
    if Setup.window then Setup.window:Hide() end
    if S.active=="recording" then S.Select("recording") end
end
-- The last page's button: the first time it opens the ready-made pages, and the tour button glows until it is used.
function Setup.Done()
    local first=not Setup.done()
    Setup.Close()
    if first then S.OpenStarterWorkspaces("mixed",true) end
    if S.MarkTour then S.MarkTour() end
end
-- A play style was picked (lessons, starter menu): its ready page opens and the setup is over.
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
