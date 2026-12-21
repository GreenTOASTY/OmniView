local _,ns=...
-- R4-03 (owner 13.12.2026): voluntary guided tour. It only highlights the button that is meant and waits for
-- the player's own clicks; it never clicks, types or moves anything itself. Every step can be skipped, the
-- tour can be left at any time, and closing the window ends it. The same window also runs the single lessons
-- (UI/Lessons.lua): Tour.Run(steps,options).
local S=ns.UI.Standalone
local Tour={}
ns.UI.Tour=Tour
local L=ns.Locale

local TEXT={
    de={
        TOUR_START="Rundgang starten",TOUR_HEAD="Rundgang",TOUR_HEAD_TIP="Zeigt dir Schritt für Schritt jeden Menüpunkt und baut mit dir eine erste eigene Anzeige. Ein gelb blinkender Rahmen zeigt dir, wo du klicken musst.",TOUR_STEP="Rundgang · Schritt %d von %d",TOUR_NEXT="Weiter",TOUR_BACK="Zurück",TOUR_WORKSPACE_RETURN="Wechsle jetzt von der Hilfe zurück zum markierten Workspace. Dort findest du oben den Zeitraum für alle Karten.",TOUR_SKIP="Überspringen",TOUR_END="Rundgang beenden",TOUR_DONE="Fertig",TOUR_LESSON="%s · Schritt %d von %d",TOUR_LESSON_END="Lektion beenden",
        TOUR_intro="Zuerst zeige ich dir kurz, was jeder Menüpunkt macht. Danach bauen wir zusammen eine kleine Anzeige für deinen Bildschirm. Du klickst selbst, ein Rahmen zeigt dir, wo. Das dauert etwa fünf Minuten.",
        TOUR_JUMP="Gleich zum Bauen",
        TOUR_nav_hud="„HUD“: Anzeigen direkt auf deinem Spielbildschirm, zum Beispiel Gold pro Stunde beim Farmen. Auf dieser Seite siehst du alle und kannst sie ein- und ausblenden. Auf Wunsch erscheinen sie nur in der Stadt, auf dem Schlachtfeld oder nach einem Ereignis.",
        TOUR_nav_recording="„Aufzeichnung“: Hier steht jede Datenart, die OmniView mitschreibt, nach Themen sortiert. Alles ist an, und du kannst es so lassen. Einzelnes lässt sich abschalten. Was aus ist, kann später niemand auswerten, auch keine KI.",
        TOUR_nav_export="„KI-Export“: macht aus einem kurzen Zeitraum einen Text, den du bei ChatGPT, Claude oder Gemini einfügst. Dann kannst du fragen: „Womit verdiene ich am meisten?“ Für lange Zeiträume schreibt der Companion eine Datenbank.",
        TOUR_nav_storage="„Speicher“: Zeigt, wie voll die Spieldatei ist und wie viel Platz jedes Thema braucht. Der OmniView Companion für Windows sichert ältere Daten und wertet das Kampflog aus.",
        TOUR_nav_options="„Optionen“: Sprache, Farben, Erklärungen, Minimap-Knopf und Rückmeldung an den Entwickler.",
        TOUR_nav_help="„Hilfe“: Kurze Erklärungen zu allem. Auf der Startseite stehen die drei Wege: Anzeigen bauen, Daten befragen, die ganze Geschichte auswerten.",
        TOUR_range="Der Zeitraum für die ganze Seite: heute, diese Woche, alles oder selbst gewählt. Alle Karten rechnen sofort um.",
        TOUR_scope="Welcher Charakter zählt: der aktuelle, ein anderer oder alle zusammen.",
        TOUR_filter="Hiermit schränkst du die Seite weiter ein, zum Beispiel nur ein Gebiet oder nur eine Gegnerart.",
        TOUR_add="„+“ legt eine weitere Seite an, leer oder aus einer Vorlage wie Farmer oder Händler.",
        TOUR_ai="Das Wichtigste zuerst: Du musst nichts selbst bauen. Sag deiner KI, was du sehen willst. Sie zeigt dir einen Entwurf, danach fügst du ihre Antwort ein. Das klappt meistens besser und schneller. „Lass deine KI bauen“ zeigt dir, wie. Wir bauen jetzt trotzdem eine kleine Anzeige von Hand, damit du weißt, wo du später etwas änderst.",
        TOUR_workspace="Das ist dein Workspace. Öffne ihn mit dem markierten Reiter. Auf den Vorlagenseiten stehen oben die Werte dieser Sitzung und darunter die Verläufe.",
        TOUR_library="Öffne die Bibliothek am rechten Rand. Dort findest du fertige Komponenten und deine eigenen.",
        TOUR_create="Klicke auf „+ Komponente erstellen“.",
        TOUR_value="Was möchtest du sehen? Öffne die markierte Auswahl und nimm zum Beispiel „Gold“ und dann „Gold (netto)“.",
        TOUR_per="Jetzt die Aufteilung. Wähle zum Beispiel „pro Stunde“. Unten liest du in einem Satz, was die Komponente zeigt.",
        TOUR_save="Rechts siehst du die Vorschau. Klicke auf „Speichern & platzieren“.",
        TOUR_edit="Deine Komponente liegt im Workspace. Klicke auf „Layout bearbeiten“, damit du sie bewegen kannst.",
        TOUR_move="Ziehe die markierte Karte an eine andere Stelle. An der Ecke unten rechts änderst du ihre Größe.",
        TOUR_inside="Auch im Inneren lässt sich alles verschieben: Rechtsklick auf die Karte, dann „Bearbeiten“. Titel, Wert und Formen sind dort einzeln beweglich. Wenn du das nicht möchtest, geh auf „Überspringen“.",
        TOUR_inside_done="Jetzt bearbeitest du das Innere der Karte. Ziehe zum Beispiel den Titel. Der Griff oben in der Mitte dreht ein Teil. Bist du fertig, klicke auf eine freie Stelle. „Rückgängig“ oben nimmt jeden Schritt zurück.",
        TOUR_hud="Jetzt auf den Bildschirm: Rechtsklick auf die Karte, dann „Auf HUD anzeigen“. Oder ziehe die Karte einfach aus dem OmniView-Fenster heraus. Die Anzeige bleibt sichtbar, wenn OmniView geschlossen ist.",
        TOUR_share="Gefällt sie dir? Rechtsklick auf die Karte, „Speichern und teilen“: So schickst du sie im Chat an andere, die OmniView haben. Geteilt wird nur der Aufbau, nie deine Daten.",
        TOUR_hud_move="Ziehe die neue Anzeige an die gewünschte Stelle auf dem Bildschirm. Falls das OmniView-Fenster sie verdeckt, ziehe das Fenster kurz zur Seite.",
        TOUR_finish="Geschafft. Deine Daten sichert der Companion, du musst nichts weiter tun.\nAls Nächstes: kurze Lektionen zu jedem Diagramm und jeder Funktion, unter „Hilfe“ › „Rundgang und Lektionen“.",
        TOUR_companion="Geschafft. Noch ein Tipp: Das Spiel kann nur eine begrenzte Menge Daten behalten. Der OmniView Companion für Windows sichert ältere Daten, wertet das Kampflog aus und schreibt alles in eine Datenbank für deine KI.\nAls Nächstes: kurze Lektionen zu jedem Diagramm und jeder Funktion, unter „Hilfe“ › „Rundgang und Lektionen“.",
    },
    en={
        TOUR_START="Start the tour",TOUR_HEAD="Tour",TOUR_HEAD_TIP="Shows you every menu item step by step and builds a first display of your own with you. A flashing yellow frame shows you where to click.",TOUR_STEP="Tour · step %d of %d",TOUR_NEXT="Next",TOUR_BACK="Back",TOUR_WORKSPACE_RETURN="Return from Help to the highlighted Workspace tab. Its top bar sets the period for all cards.",TOUR_SKIP="Skip",TOUR_END="End the tour",TOUR_DONE="Done",TOUR_LESSON="%s · step %d of %d",TOUR_LESSON_END="End the lesson",
        TOUR_intro="First I briefly show you what each menu item does. Then we build a small display for your screen together. You do the clicking, a frame shows you where. It takes about five minutes.",
        TOUR_JUMP="Straight to building",
        TOUR_nav_hud="\"HUD\": displays right on your game screen, such as gold per hour while farming. This page lists them all, and you can show or hide them. If you like, they appear only in a city, on a battleground or after an event.",
        TOUR_nav_recording="\"Recording\": every kind of data OmniView records, sorted by topic. Everything is on and can stay that way. You can switch off single kinds. What is off cannot be evaluated later, not even by an AI.",
        TOUR_nav_export="\"AI export\": turns a short period into text you paste into ChatGPT, Claude or Gemini. For long periods the Companion writes a database. Then you can ask questions such as \"What earns me the most?\".",
        TOUR_nav_storage="\"Storage\": shows how full the game file is and how much room each topic takes. The OmniView Companion for Windows backs up older data and evaluates the combat log.",
        TOUR_nav_options="\"Options\": language, colours, explanations, minimap button and feedback to the developer.",
        TOUR_nav_help="\"Help\": short explanations of everything. The start page shows the three ways: build displays, ask your data, evaluate the whole story.",
        TOUR_range="The period for the whole page: today, this week, everything or your own choice. All cards recalculate at once.",
        TOUR_scope="Which character counts: the current one, another one or all together.",
        TOUR_filter="Narrows the page down further, for example to one zone or one kind of enemy.",
        TOUR_add="\"+\" creates another page, empty or from a template such as Farmer or Trader.",
        TOUR_ai="First things first: you do not have to build anything yourself. Tell your AI what you want to see. It shows you a draft, then you paste its answer. That usually works better and faster. \"Let your AI build it\" shows you how. We still build a small display by hand now, so you know where to change things later.",
        TOUR_workspace="This is your workspace. Open it with the marked tab. Starter pages show this session at the top and history below.",
        TOUR_library="Open the library at the right edge. It holds ready-made components and your own.",
        TOUR_create="Click \"+ Create component\".",
        TOUR_value="What would you like to see? Open the marked selection and pick, for example, \"Gold\" and then \"Gold (net)\".",
        TOUR_per="Now how to split it. Pick \"per hour\", for example. The sentence at the bottom says what the component shows.",
        TOUR_save="The preview is on the right. Click \"Save & place\".",
        TOUR_edit="Your component is in the workspace. Click \"Edit layout\" so you can move it.",
        TOUR_move="Drag the marked card to another place. The bottom right corner changes its size.",
        TOUR_inside="Everything inside can be moved as well: right click on the card, then \"Edit\". Title, value and shapes move one by one. If you do not want that, choose \"Skip\".",
        TOUR_inside_done="You are now editing the inside of the card. Drag the title, for example. The grip at the top centre turns a part. When you are finished, click a free spot. \"Undo\" at the top takes back every step.",
        TOUR_hud="Now onto your screen: right click on the card, then \"Show on HUD\". Or simply drag the card out of the OmniView window. The display stays visible while OmniView is closed.",
        TOUR_share="Do you like it? Right click on the card, \"Save and share\": that sends it in the chat to others who have OmniView. Only the layout is shared, never your data.",
        TOUR_hud_move="Drag the new display where you want it on your screen. If the OmniView window covers it, move the window aside first.",
        TOUR_finish="Done. The Companion backs up your data, there is nothing else to do.\nNext: short lessons for every chart and feature under \"Help\" › \"Tour and lessons\".",
        TOUR_companion="Done. One more tip: the game can keep only a limited amount of data. The OmniView Companion for Windows backs up older data, evaluates the combat log and writes everything into a database for your AI. Next: short lessons for every chart and feature under \"Help\" › \"Tour and lessons\".",
    },
}
for code,list in pairs(TEXT) do
    L.TEXT[code]=L.TEXT[code] or {}
    for k,v in pairs(list) do L.TEXT[code][k]=v end
end
local function T(key,...) return L.get(key,...) end

local function view() return S.views and S.views.workspace end
local function shown(f) return type(f)=="table" and f.IsShown and f:IsShown() and true or false end
local function builder() local b=rawget(S,"componentBuilder"); return shown(b) and b or nil end
local function items()
    local ws=S.activeWorkspace and S.activeWorkspace()
    return ws and ns.WorkspaceSpec.items(ws) or {}
end
local function workspaceTab()
    local ws=S.activeWorkspace()
    for _,tab in ipairs(S.header and S.header.tabs or {}) do
        if tab.ws==ws and shown(tab) then return tab end
    end
end

-- QA-093: every menu item is shown and explained before the first own component
local function navButton(id) return function() return S.tabs and S.tabs[id] end end
local function workspacePart(key) return function() local v=view(); return S.active=="workspace" and v and v[key] or nil end end
local function lastHud()
    local entries=S.workspaceState().hud
    for i=#entries,1,-1 do
        if entries[i].item==Tour.item then return entries[i] end
    end
end
-- the card of the component that was built in the tour (else the last one)
local function card()
    local v=view()
    local wanted=Tour.item
    for _,c in ipairs(v and v.cards or {}) do if shown(c) and rawget(c,"item")==wanted then return c end end
end
local function partCard()
    local v=view()
    return v and v.editing and rawget(v,"partCard") or nil
end
local function placeOf(item)
    local out={}
    for _,key in ipairs({"pos","free"}) do
        local p=item and item[key]
        if type(p)=="table" then out[#out+1]=table.concat({tostring(p.x),tostring(p.y),tostring(p.w),tostring(p.h)},",") end
    end
    return table.concat(out,"|")
end

-- id, target() = frame to highlight, done(start) = the player did it, start() = value before the step
Tour.STEPS={
    {id="intro"},
    {id="workspace",target=workspaceTab,done=function() return S.active=="workspace" end},
    {id="nav_hud",explain=true,target=navButton("hud")},
    {id="nav_recording",explain=true,target=navButton("recording")},
    {id="nav_export",explain=true,target=navButton("export")},
    {id="nav_storage",explain=true,target=navButton("storage")},
    {id="nav_options",explain=true,target=navButton("options")},
    {id="nav_help",explain=true,target=navButton("help")},
    {id="range",explain=true,target=function() return workspacePart("rangeDrop")() or workspaceTab() end,
        text=function() return T(S.active=="workspace" and "TOUR_range" or "TOUR_WORKSPACE_RETURN") end},
    {id="scope",explain=true,target=workspacePart("scopeDrop")},
    {id="filter",explain=true,target=workspacePart("filterAdd")},
    {id="add",explain=true,target=function() return S.header and S.header.add end},
    {id="library",target=function() return view() and view().libraryButton end,done=function() return shown(rawget(S,"libraryPanel")) or builder()~=nil end},
    {id="ai",target=function()
        local lib=rawget(S,"libraryPanel")
        return shown(lib) and (shown(lib.aiTip) and lib.aiTip or lib.spec) or nil
    end},
    {id="create",target=function() local lib=rawget(S,"libraryPanel"); return shown(lib) and lib.create or nil end,done=function() return builder()~=nil end},
    {id="value",target=function() local b=builder(); return b and b.simpleValuePick end,start=function() local b=builder(); return b and b.simpleValue end,
        done=function(before) local b=builder(); return b and b.simpleValue and b.simpleValue~=before end},
    {id="per",target=function() local b=builder(); return b and b.simplePerPick end,done=function() local b=builder(); return b and b.simplePer and b.simplePer~="none" or false end},
    {id="save",target=function() local b=builder(); return b and b.save end,start=function() return #items() end,
        done=function(before)
            if #items()<=before then return false end
            Tour.item=items()[#items()]
            return true
        end},
    {id="edit",target=function() return view() and view().editButton end,done=function() return view() and view().editing==true end},
    {id="move",target=card,start=function() return placeOf(Tour.item) end,
        done=function(before) return placeOf(Tour.item)~=before end},
    {id="inside",target=card,done=function() return partCard()~=nil end},
    -- QA-070: the card menu is the one of the inside until that is closed, so the HUD step waits for it
    {id="inside_done",target=partCard,skip=function() return partCard()==nil end,done=function() return partCard()==nil end},
    {id="hud",target=card,start=lastHud,done=function(before)
        local entry=lastHud()
        if not entry or entry==before then return false end
        Tour.hud=entry
        return true
    end},
    {id="hud_move",target=function()
        local root=S.hudRoot
        return root and Tour.hud and root.cards[Tour.hud]
    end,start=function()
        local entry=Tour.hud
        return entry and {entry.x,entry.y}
    end,done=function(before)
        local entry=Tour.hud
        return before and entry and (entry.x~=before[1] or entry.y~=before[2])
    end},
    {id="share",explain=true,target=card},
    -- R4-206: the Companion is only offered while it is not installed
    {id="companion",text=function() return T(ns.UI.CompanionNote.installed() and "TOUR_finish" or "TOUR_companion") end},
}

local function steps() return Tour.list or Tour.STEPS end

local function build()
    local Theme=ns.Theme
    local w=Theme.CreatePanel(UIParent,"header","accent")
    w:SetSize(500,172); w:SetFrameStrata("TOOLTIP"); w:EnableMouse(true); w:SetMovable(true)
    if w.SetClampedToScreen then w:SetClampedToScreen(true) end
    w:RegisterForDrag("LeftButton")
    w:SetScript("OnDragStart",function(self) Tour.moved=true; self:StartMoving() end)
    w:SetScript("OnDragStop",function(self) self:StopMovingOrSizing() end)
    w.step=Theme.CreateText(w,"GameFontNormalSmall","accent")
    w.step:SetPoint("TOPLEFT",12,-10)
    w.text=Theme.CreateText(w,"GameFontHighlight","text")
    w.text:SetPoint("TOPLEFT",12,-28); w.text:SetPoint("BOTTOMRIGHT",-12,38)
    w.text:SetJustifyH("LEFT"); w.text:SetJustifyV("TOP")
    w.stop=Theme.CreateButton(w,T("TOUR_END"),150,22,"ghost",function() Tour.Stop() end)
    w.stop:SetWidth(128)
    w.stop:SetPoint("BOTTOMLEFT",10,10)
    w.back=Theme.CreateButton(w,T("TOUR_BACK"),66,22,"default",function() Tour.Go(Tour.index-1,true) end)
    w.back:SetPoint("LEFT",w.stop,"RIGHT",4,0)
    w.jump=Theme.CreateButton(w,T("TOUR_JUMP"),145,22,"ghost",function()
        for i,step in ipairs(steps()) do if i>Tour.index and not step.explain then Tour.Go(i); return end end
    end)
    w.jump:SetPoint("LEFT",w.back,"RIGHT",4,0)
    w.next=Theme.CreateButton(w,T("TOUR_NEXT"),120,22,"primary",function() Tour.Go(Tour.index+1) end)
    w.next:SetPoint("BOTTOMRIGHT",-10,10)
    -- four bars around the target and a soft glow; they never take the mouse, so the click reaches the real
    -- button. R4-231 (owner 21.12.2026: "vielleicht gelb pulsierend, damit man das sieht"): the frame pulses.
    w.mark=CreateFrame("Frame",nil,UIParent)
    w.mark:SetFrameStrata("TOOLTIP"); w.mark:EnableMouse(false)
    local r,g,b=1,0.82,0.2
    local SIDES={{"TOPLEFT","TOPRIGHT",true},{"BOTTOMLEFT","BOTTOMRIGHT",true},{"TOPLEFT","BOTTOMLEFT"},{"TOPRIGHT","BOTTOMRIGHT"}}
    w.mark.glow={}
    for i,p in ipairs(SIDES) do
        -- the glow: a wide band outside the frame
        local gl=w.mark:CreateTexture(nil,"ARTWORK")
        gl:SetColorTexture(r,g,b,0.35)
        if gl.SetBlendMode then gl:SetBlendMode("ADD") end
        local dx=(p[1]:find("RIGHT") and 1 or -1)
        if p[3] then
            local dy=p[1]:find("TOP") and 1 or -1
            gl:SetPoint(p[1],-8,dy*8); gl:SetPoint(p[2],8,dy*8); gl:SetHeight(8)
        else
            gl:SetPoint(p[1],dx*8,0); gl:SetPoint(p[2],dx*8,0); gl:SetWidth(8)
        end
        w.mark.glow[i]=gl
        local t=w.mark:CreateTexture(nil,"OVERLAY")
        t:SetColorTexture(r,g,b,1)
        t:SetPoint(p[1]); t:SetPoint(p[2])
        if p[3] then t:SetHeight(4) else t:SetWidth(4) end
        w.mark[i]=t
    end
    w.mark:Hide()
    local waited,clock=0,0
    w:SetScript("OnUpdate",function(_,dt)
        clock=clock+(dt or 0)
        Tour.Pulse(w.mark,clock)
        waited=waited+(dt or 0)
        if waited<0.2 then return end
        waited=0
        Tour.Tick()
    end)
    w:SetScript("OnHide",function() w.mark:Hide() end)
    return w
end

-- One beat per second: the frame goes from full to faint and back, the glow with it.
function Tour.Pulse(mark,clock)
    local k=0.5+0.5*math.cos(clock*2*math.pi)
    if mark.SetAlpha then mark:SetAlpha(0.35+0.65*k) end
    for _,gl in ipairs(mark.glow or {}) do if gl.SetAlpha then gl:SetAlpha(0.15+0.6*k) end end
    return k
end

-- QA-070: the hint stands next to the marked place and never on it or on an open menu. Once the player has
-- moved the window it stays where it was put.
local GAP=14
local function box(f)
    if not shown(f) or not f.GetLeft then return nil end
    local l,b,wd,h=f:GetLeft(),f:GetBottom(),f:GetWidth(),f:GetHeight()
    if type(l)~="number" or type(b)~="number" or type(wd)~="number" or type(h)~="number" then return nil end
    local k=f.GetEffectiveScale and f:GetEffectiveScale()
    k=type(k)=="number" and k>0 and k or 1
    return {l=l*k,b=b*k,r=(l+wd)*k,t=(b+h)*k}
end
local function meets(a,b) return a.l<b.r and b.l<a.r and a.b<b.t and b.b<a.t end
-- Best place for a hint of size w x h on a screen sw x sh: below, above, right, left of the target, then corners.
function Tour.Spot(target,others,w,h,sw,sh)
    local mid=target and math.max(0,math.min(sw-w,(target.l+target.r-w)/2)) or 24
    local midY=target and math.max(0,math.min(sh-h,(target.b+target.t-h)/2)) or 60
    local list={}
    if target then list={{mid,target.b-GAP-h},{mid,target.t+GAP},{target.r+GAP,midY},{target.l-GAP-w,midY}} end
    for _,c in ipairs({{24,60},{sw-w-24,60},{24,sh-h-60},{sw-w-24,sh-h-60}}) do list[#list+1]=c end
    for _,c in ipairs(list) do
        local me={l=c[1],b=c[2],r=c[1]+w,t=c[2]+h}
        local free=me.l>=0 and me.b>=0 and me.r<=sw and me.t<=sh and not (target and meets(me,target))
        for _,o in ipairs(others or {}) do if free and meets(me,o) then free=false end end
        if free then return c[1],c[2] end
    end
    return nil
end
function Tour.Place(target)
    local w=Tour.window
    local others={}
    for _,name in ipairs({"itemMenu","boardMenu"}) do others[#others+1]=box(rawget(S,name)) end
    local goal=box(target)
    -- Keep a manually chosen position while it leaves the current controls visible.
    local me=box(w)
    if me and (Tour.moved or Tour.placedFor==target) then
        local clear=not (goal and meets(me,goal))
        for _,o in ipairs(others) do if meets(me,o) then clear=false end end
        if clear then return end
    end
    local screen=box(UIParent)
    if not screen or not me then return end
    local x,y=Tour.Spot(goal,others,me.r-me.l,me.t-me.b,screen.r-screen.l,screen.t-screen.b)
    if not x then return end
    local k=w.GetEffectiveScale and w:GetEffectiveScale() or 1
    if type(k)~="number" or k<=0 then k=1 end
    w:ClearAllPoints(); w:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",x/k,y/k)
    Tour.placedFor,Tour.moved=target,nil
end

function Tour.Mark()
    local w,step=Tour.window,steps()[Tour.index]
    local target=step.target and step.target()
    if not (target and shown(target)) then w.mark:Hide(); Tour.Place(nil); return nil end
    w.mark:ClearAllPoints()
    w.mark:SetPoint("TOPLEFT",target,"TOPLEFT",-4,4); w.mark:SetPoint("BOTTOMRIGHT",target,"BOTTOMRIGHT",4,-4)
    w.mark:Show()
    Tour.Place(target)
    return target
end
-- Looks whether the player did what the step asks for. Reads states only.
function Tour.Tick()
    if not Tour.index or not shown(Tour.window) then return end
    if not S.IsShown() then Tour.Stop(); return end
    local step=steps()[Tour.index]
    if not Tour.revisiting and step.done and step.done(Tour.before) then Tour.Go(Tour.index+1); return end
    if step.id=="range" and step.text then Tour.window.text:SetText(step.text()) end
    Tour.Mark()
end
function Tour.Go(index,back,relabel)
    local list=steps()
    index=math.max(1,index)
    -- Only forward navigation skips completed steps. Back lets the player reread them.
    while not (back or relabel) and list[index] and list[index].skip and list[index].skip() do index=index+1 end
    if index>#list then
        local finished=Tour.options and Tour.options.finished
        Tour.Stop()
        if finished then finished() end
        return
    end
    local w=Tour.window
    Tour.index=index
    local step=list[index]
    if not relabel then
        Tour.before=step.start and step.start() or nil
        Tour.revisiting=back
    end
    local title=Tour.options and Tour.options.title
    w.step:SetText(title and T("TOUR_LESSON",title,index,#list) or T("TOUR_STEP",index,#list))
    w.text:SetText(step.text and step.text() or T("TOUR_"..step.id))
    w.next:SetLabel(T(index==#list and "TOUR_DONE" or step.done and not Tour.revisiting and "TOUR_SKIP" or "TOUR_NEXT"))
    w.back:SetLabel(T("TOUR_BACK"))
    w.back:SetEnabled(index>1)
    w.stop:SetLabel(T(title and "TOUR_LESSON_END" or "TOUR_END"))
    w.jump:SetLabel(T("TOUR_JUMP")); w.jump:SetShown(step.explain==true and step.id~="share")
    if index==#list then w.stop:Hide() else w.stop:Show() end
    Tour.Mark()
end
function Tour.RefreshLanguage()
    if Tour.index and shown(Tour.window) then
        Tour.placedFor=nil
        Tour.Go(Tour.index,nil,true)
    end
end
function Tour.Start()
    if type(OmniViewDB)=="table" then
        OmniViewDB.ui=type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
        OmniViewDB.ui.tourSeen=true
    end
    if S.MarkTour then S.MarkTour() end
    return Tour.Run(nil,nil)
end
-- Runs a list of steps in the tour window; options: title, finished() after the last step.
function Tour.Run(list,options)
    if type(CreateFrame)~="function" or not UIParent then return nil end
    if not S.IsShown() then S.Show("workspace") end
    if not Tour.window then
        Tour.window=build()
        Tour.window:SetPoint("BOTTOMLEFT",UIParent,"BOTTOMLEFT",24,60)
    end
    Tour.item,Tour.hud,Tour.placedFor,Tour.moved=nil,nil,nil,nil
    Tour.list,Tour.options=list,options
    Tour.window:Show()
    Tour.Go(1)
    return Tour.window
end
function Tour.Stop()
    Tour.index,Tour.before,Tour.item,Tour.hud=nil,nil,nil,nil
    Tour.list,Tour.options=nil,nil
    if Tour.window then Tour.window:Hide(); Tour.window.mark:Hide() end
end
-- shared with the lessons
Tour.parts={view=view,shown=shown,builder=builder,items=items,workspaceTab=workspaceTab,partCard=partCard}
