local _,ns=...
-- QA-066/067/068, R4-140 (owner 16.12.2026): voluntary single lessons, from the basics to advanced topics. One
-- lesson per kind of chart and per important feature, each with a realistic use, every step with its reason.
-- They run in the window of the tour: it marks the place and waits for the player's own clicks, it never
-- clicks itself. The list starts with the lessons that suit the chosen kind of player.
-- {KEY} in a text stands for the label of that button, so a lesson always names what is on the screen.
local S=ns.UI.Standalone
local Tour=ns.UI.Tour
local X={}
ns.UI.Lessons=X
local L=ns.Locale

local TEXT={
    de={
        LES_TITLE="Lektionen",LES_SUB="kurze Übungen zum Mitmachen",
        LES_INTRO="Jede Lektion dauert ein bis drei Minuten. Du klickst selbst, ein Rahmen zeigt, wo. Du kannst jede überspringen, abbrechen und wiederholen.",
        LES_COUNT="%d von %d gemacht",LES_FOR="Passend für: %s",LES_NEXT="Nächste Lektion",
        LES_G_first="FÜR DICH",LES_G_basics="GRUNDLAGEN",LES_G_charts="DIAGRAMME UND ANZEIGEN",LES_G_design="GESTALTEN",LES_G_more="KI, TEILEN, DATEN",
        LES_OPEN="Öffne die Bibliothek am rechten Rand und klicke auf „{LIB_CREATE}“. Dort entsteht jede Anzeige.",
        LES_VALUE="Öffne „{CREATE_VALUE}“ und wähle „%s“, dann „%s“.",
        LES_PER="Öffne „{CREATE_PER}“ und wähle „%s“.",
        LES_VIEW="Öffne „{B_VIEW}“ und wähle „%s“.",
        LES_RANGE="Öffne „{B_PERIOD}“ und wähle „%s“.",
        LES_SAVE="Rechts siehst du die Vorschau. Klicke auf „{CREATE_PLACE}“, dann liegt die Anzeige in deinem Workspace.",
        LES_SAVE_EMPTY="Rechts siehst du die Vorschau. Ist sie leer, gibt es in diesem Zeitraum noch keine Daten. Klicke auf „{CREATE_PLACE}“, sie füllt sich beim Spielen.",
        TIP_LES_ROW="Startet diese Lektion.",TIP_LES_NEXT="Startet die erste Lektion, die du noch nicht gemacht hast.",
    },
    en={
        LES_TITLE="Lessons",LES_SUB="short exercises to follow along",
        LES_INTRO="Every lesson takes one to three minutes. You do the clicking, a frame shows where. You can skip, stop and repeat each one.",
        LES_COUNT="%d of %d done",LES_FOR="Suits: %s",LES_NEXT="Next lesson",
        LES_G_first="FOR YOU",LES_G_basics="BASICS",LES_G_charts="CHARTS AND DISPLAYS",LES_G_design="DESIGN",LES_G_more="AI, SHARING, DATA",
        LES_OPEN="Open the library at the right edge and click \"{LIB_CREATE}\". Every display is made there.",
        LES_VALUE="Open \"{CREATE_VALUE}\" and pick \"%s\", then \"%s\".",
        LES_PER="Open \"{CREATE_PER}\" and pick \"%s\".",
        LES_VIEW="Open \"{B_VIEW}\" and pick \"%s\".",
        LES_RANGE="Open \"{B_PERIOD}\" and pick \"%s\".",
        LES_SAVE="The preview is on the right. Click \"{CREATE_PLACE}\" and the display is in your workspace.",
        LES_SAVE_EMPTY="The preview is on the right. If it is empty, there is no data in this period yet. Click \"{CREATE_PLACE}\", it fills while you play.",
        TIP_LES_ROW="Starts this lesson.",TIP_LES_NEXT="Starts the first lesson you have not done yet.",
    },
}
for code,list in pairs(TEXT) do
    L.TEXT[code]=L.TEXT[code] or {}
    for k,v in pairs(list) do L.TEXT[code][k]=v end
end
local function T(key,...) return L.get(key,...) end
local function lang() return L.lang and L.lang() or "de" end
local function labels(text) return (text:gsub("{([A-Z][A-Z0-9_]+)}",function(key) return T(key) end)) end
local function say(pair) return labels(pair[lang()=="en" and 2 or 1]) end

local P=Tour.parts
local view,shown,builder,items=P.view,P.shown,P.builder,P.items
local function inWorkspace() return S.active=="workspace" end
local function library() local lib=rawget(S,"libraryPanel"); return shown(lib) and lib or nil end

-- Steps ------------------------------------------------------------------------------------------------
local function goWorkspace()
    return {id="workspace",target=P.workspaceTab,skip=inWorkspace,done=inWorkspace}
end
local function hint(pair,target,done,start,skip)
    return {id="hint",text=function() return say(pair) end,target=target,done=done,start=start,skip=skip}
end
local function card(kind)
    return function()
        local v=view()
        for _,c in ipairs(v and v.cards or {}) do
            if shown(c) and (not kind or c.kind==kind) then return c end
        end
    end
end
local function editing() return view()~=nil and view().editing==true end
local function notEditing() return not editing() end
local function editButton() return view() and view().editButton end
local function libraryButton() return view() and view().libraryButton end
local function editOff()
    return hint({"Klicke auf „{BOARD_DONE}“. Danach kann beim Anklicken nichts mehr aus Versehen verrutschen.",
        "Click \"{BOARD_DONE}\". After that nothing can slip by accident when you click."},
        editButton,notEditing,nil,notEditing)
end
local VIEW_KEY={metric="V_METRIC",list="V_LIST",bar="V_BAR",line="V_LINE",table="V_TABLE",timeline="V_TIMELINE",map="V_MAP",heatmap="V_HEATMAP",
    histogram="V_HISTOGRAM",scatter="V_SCATTER",boxplot="V_BOXPLOT",pie="V_PIE",sankey="V_SANKEY",network="V_NETWORK",timer="V_TIMER"}
local RANGE_KEY={session="RANGE_SESSION",today="RANGE_TODAY",week="RANGE_WEEK",days30="RANGE_30",all="RANGE_ALL"}
-- Some displays replace value and relation when they are chosen, so they come first.
local VIEW_FIRST={heatmap=true,histogram=true,scatter=true,boxplot=true,sankey=true,network=true,timer=true,map=true}

-- One lesson in the creator. r: view, value, per, range and the reasons (why_*), look = how to read the result.
local function build(r)
    local Simple=ns.WorkspaceSimple
    local function with(text,why) return labels(text)..(why and " "..say(why) or "") end
    local function open() return builder()~=nil end
    local out={goWorkspace(),
        {id="open",text=function() return labels(T("LES_OPEN")) end,skip=open,done=open,
            target=function() local lib=library(); return lib and lib.create or libraryButton() end}}
    local function pick(id,text,target,ok)
        local function fits() local b=builder(); return b~=nil and ok(b) end
        out[#out+1]={id=id,text=text,target=function() local b=builder(); return b and b[target] end,skip=fits,done=fits}
    end
    local function viewStep()
        pick("view",function() return with(T("LES_VIEW",T(VIEW_KEY[r.view])),r.why_view) end,"kind",function(b) return b.view==r.view end)
    end
    if VIEW_FIRST[r.view] then viewStep() end
    if r.value then
        pick("value",function()
            local v=Simple.value(r.value)
            local topic
            for _,t in ipairs(Simple.TOPICS) do if t.id==v.topic then topic=t end end
            return with(T("LES_VALUE",Simple.name(topic,lang()),Simple.name(v,lang())),r.why_value)
        end,"simpleValuePick",function(b) return b.simpleValue==r.value end)
    end
    if r.per then
        pick("per",function() return with(T("LES_PER",Simple.name(Simple.per(r.per),lang())),r.why_per) end,"simplePerPick",
            function(b) return b.simplePer==r.per end)
    end
    if not VIEW_FIRST[r.view] then viewStep() end
    if r.range then
        pick("range",function() return with(T("LES_RANGE",T(RANGE_KEY[r.range])),r.why_range) end,"period",function(b) return b.range==r.range end)
    end
    out[#out+1]={id="save",text=function() return labels(T(r.empty and "LES_SAVE_EMPTY" or "LES_SAVE")) end,
        target=function() local b=builder(); return b and b.save end,start=function() return #items() end,
        done=function(before)
            if #items()<=before then return false end
            Tour.item=items()[#items()]
            return true
        end}
    out[#out+1]=hint(r.look,function()
        for _,c in ipairs(view() and view().cards or {}) do if shown(c) and rawget(c,"item")==Tour.item then return c end end
    end)
    return out
end
local function page(id,pair)
    local function there() return S.active==id end
    return hint(pair,function() return S.tabs and S.tabs[id] end,there,nil,there)
end
local function inParts() return P.partCard()~=nil end
local function notInParts() return P.partCard()==nil end
local function partsOpen()
    return hint({"Rechtsklick auf die markierte Karte, dann „{MENU_EDIT}“. Ab jetzt wirkt jeder Klick auf das Innere der Karte.",
        "Right click on the marked card, then \"{MENU_EDIT}\". From now on every click acts on the inside of the card."},
        card(),inParts,nil,inParts)
end
local function partsDone()
    return hint({"Klicke auf eine freie Stelle neben der Karte oder im Rechtsklickmenü auf „{PARTS_DONE}“. Danach ist die Bearbeitung beendet.",
        "Click a free spot beside the card, or \"{PARTS_DONE}\" in the right-click menu. Then editing is over."},
        P.partCard,notInParts,nil,notInParts)
end
local function partItem() local c=P.partCard(); return c and rawget(c,"item") end
local function partValues()
    local i=partItem()
    return i and type(i.parts)=="table" and #(i.parts.values or {}) or 0
end
local function partShape() local i=partItem(); return i and ns.WorkspaceParts.shapeOf(i) end
local function hudCount() return #(S.workspaceState().hud or {}) end
local function pageCount() return #S.workspaceState().workspaces end
local function tab(id) return function() return S.tabs and S.tabs[id] end end

-- Lessons ----------------------------------------------------------------------------------------------
-- de/en: title and what it is good for. only = shown only to this kind of player (the first own display).
local ALL="farmer trader pve traveller collector pvp"
X.LIST={
    {id="first_farmer",group="first",only="farmer",de={"Gold pro Stunde","Lohnt sich dein Farmplatz?"},en={"Gold per hour","Is your farming spot worth it?"},
        steps=function() return build{view="metric",value="gold",per="per_hour",range="session",
            why_value={"Netto heißt: Einnahmen minus Ausgaben.","Net means income minus expenses."},
            why_per={"Gerechnet wird mit deiner aktiven Spielzeit, Pausen zählen nicht.","It uses your active play time, breaks do not count."},
            why_range={"So siehst du nur, was dieser Platz gerade bringt.","So you only see what this spot brings now."},
            look={"Farme zehn Minuten und merke dir die Zahl. Wechsle dann den Ort und vergleiche. Beute zählt erst als Gold, wenn du sie verkauft hast.",
                "Farm for ten minutes and remember the number. Then change the place and compare. Loot counts as gold only once you have sold it."}} end},
    {id="first_trader",group="first",only="trader",de={"Auktionserlös je Tag","An welchen Tagen verkaufst du gut?"},en={"Auction income by day","On which days do you sell well?"},
        steps=function() return build{view="bar",value="auction_income",per="day",range="days30",empty=true,
            why_value={"Gezählt wird Gold, das aus dem Auktionshaus kam.","It counts gold that came from the auction house."},
            look={"Jeder Balken ist ein Tag. Halte die Maus auf einen Balken für den genauen Betrag.",
                "Every bar is a day. Hold the mouse on a bar for the exact amount."}} end},
    {id="first_pve",group="first",only="pve",de={"Deine häufigsten Gegner","Womit verbringst du deine Zeit?"},en={"Your most frequent enemies","What do you spend your time on?"},
        steps=function() return build{view="list",value="kills",per="target",range="session",
            why_per={"So bekommt jede Gegnerart eine eigene Zeile.","So every kind of enemy gets its own row."},
            look={"Oben steht der häufigste Gegner, mit dem Mausrad blätterst du weiter. Zusammen mit „Erfahrung pro Stunde“ siehst du, ob sich ein Gebiet lohnt.",
                "The most frequent enemy is at the top, the mouse wheel scrolls on. Together with \"Experience per hour\" you see whether a zone is worth it."}} end},
    {id="first_traveller",group="first",only="traveller",de={"Strecke je Gebiet","Wo bist du am meisten unterwegs?"},en={"Distance by zone","Where do you travel most?"},
        steps=function() return build{view="bar",value="distance",per="zone",range="days30",
            why_value={"Sie wird aus deinen gespeicherten Positionen gerechnet.","It is calculated from your saved positions."},
            look={"Der längste Balken ist das Gebiet mit der meisten Strecke. Wo keine Position gespeichert wurde, fehlt auch Strecke.",
                "The longest bar is the zone with the most distance. Where no position was saved, distance is missing too."}} end},
    {id="first_collector",group="first",only="collector",de={"Was du gefunden hast","Alle Funde auf einen Blick"},en={"What you found","All finds at a glance"},
        steps=function() return build{view="list",value="loot_items",per="item",range="days30",
            why_per={"So bekommt jeder Gegenstand eine eigene Zeile.","So every item gets its own row."},
            look={"Halte die Maus auf eine Zeile, dann siehst du mehr dazu. Mit „{FILTER_ADD}“ oben kannst du zum Beispiel nur seltene Funde zeigen.",
                "Hold the mouse on a row to see more about it. With \"{FILTER_ADD}\" at the top you can show only rare finds, for example."}} end},
    {id="first_pvp",group="first",only="pvp",de={"Ehre je Tag","Wie laufen deine Schlachtfelder?"},en={"Honor by day","How are your battlegrounds going?"},
        steps=function() return build{view="bar",value="bg_honor",per="day",range="days30",empty=true,
            why_value={"Gezählt wird die Ehre auf der Ergebnistafel am Ende.","It counts the honor on the final scoreboard."},
            look={"Jeder Balken ist ein Tag. Ein Schlachtfeld zählt erst, wenn seine Ergebnistafel erschienen ist.",
                "Every bar is a day. A battleground counts only once its scoreboard has appeared."}} end},

    {id="period",group="basics",types=ALL,de={"Zeitraum und Filter","Nur heute? Nur ein Gebiet?"},en={"Period and filter","Only today? Only one zone?"},
        steps=function() return {goWorkspace(),
            hint({"Hier stellst du den Zeitraum der ganzen Seite ein. Probiere „{RANGE_TODAY}“ und danach „{RANGE_ALL}“: Die Zahlen rechnen sofort um.",
                "This sets the period of the whole page. Try \"{RANGE_TODAY}\" and then \"{RANGE_ALL}\": the numbers recalculate at once."},function() return view() and view().rangeDrop end),
            hint({"Hier wählst du, welcher Charakter zählt. Alle zusammen geht auch.",
                "This picks which character counts. All together works too."},function() return view() and view().scopeDrop end),
            hint({"„{FILTER_ADD}“ lässt nur passende Einträge zählen, zum Beispiel nur ein Gebiet. Der Filter gilt für alle Karten dieser Seite.",
                "\"{FILTER_ADD}\" counts only matching entries, for example one zone. The filter applies to all cards of this page."},function() return view() and view().filterAdd end),
            hint({"Eine einzelne Karte kann einen eigenen Zeitraum und Filter haben: Rechtsklick auf die Karte. So stehen „heute“ und „letzte Woche“ nebeneinander.",
                "A single card can have its own period and filter: right click on the card. So \"today\" and \"last week\" stand side by side."},card())} end},
    {id="layout",group="basics",de={"Karten verschieben","Deine Seite, deine Ordnung"},en={"Move cards","Your page, your order"},
        steps=function() return {goWorkspace(),
            hint({"Klicke auf „{BOARD_EDIT}“. Nur in diesem Modus lassen sich Karten bewegen, sonst verrutscht nichts.",
                "Click \"{BOARD_EDIT}\". Cards move only in this mode, so nothing slips otherwise."},editButton,editing,nil,editing),
            hint({"Ziehe die markierte Karte an einen freien Platz.","Drag the marked card to a free place."},card()),
            hint({"Ziehe an der Ecke unten rechts, um die Größe zu ändern. Schrift und Zeilen passen sich an.",
                "Drag the bottom right corner to change the size. Text and rows adapt."},card()),
            editOff()} end},
    {id="hud",group="basics",types="farmer pve traveller pvp",de={"Anzeige auf den Bildschirm","Beim Spielen immer im Blick"},en={"Display on your screen","Always in view while you play"},
        steps=function() return {goWorkspace(),
            hint({"Rechtsklick auf die markierte Karte, dann „{HUD_ADD}“. Im Modus „{BOARD_EDIT}“ kannst du sie auch aus dem Fenster ziehen.",
                "Right click on the marked card, then \"{HUD_ADD}\". In \"{BOARD_EDIT}\" mode you can also drag it out of the window."},card(),
                function(before) return hudCount()>before end,hudCount),
            hint({"Ziehe die Anzeige auf dem Bildschirm dorthin, wo sie nicht stört.",
                "Drag the display on your screen to a place where it is not in the way."},function()
                    local list=S.workspaceState().hud or {}
                    return S.hudRoot and #list>0 and S.hudRoot.cards[list[#list]]
                end),
            page("hud",{"Öffne „{HUD_TITLE}“. Dort stehen alle Anzeigen. Du kannst sie einzeln ausblenden, ohne sie zu löschen.",
                "Open \"{HUD_TITLE}\". All displays are listed there. You can hide each one without deleting it."}),
            hint({"„{HUD_FIX}“ hält eine Anzeige fest und lässt Klicks ins Spiel durch. Unter „{HUD_OPTIONS}“ stellst du Größe, Deckkraft und „{HUD_OPT_BARE}“ ein.",
                "\"{HUD_FIX}\" keeps a display in place and lets clicks through to the game. \"{HUD_OPTIONS}\" sets size, opacity and \"{HUD_OPT_BARE}\"."}),
            hint({"„{HUD_WHEN_ROW}“ lässt eine Anzeige von selbst kommen und gehen: nur auf dem Schlachtfeld, nur in der Stadt oder zehn Sekunden lang nach wertvoller Beute.",
                "\"{HUD_WHEN_ROW}\" lets a display come and go by itself: only on a battleground, only in a city or for ten seconds after valuable loot."})} end},
    {id="change",group="basics",types=ALL,de={"Andere Daten per Rechtsklick","Aus Gold wird Beutewert"},en={"Other data by right click","Gold becomes loot value"},
        steps=function() return {goWorkspace(),
            hint({"Rechtsklick auf die markierte Karte. Unter „{TOPIC_DATA}“ stehen Wert, Preis, Einheit, Berechnung, Aufteilung und Zeitraum. Wähle zum Beispiel einen anderen Wert: Die Karte rechnet sofort um.",
                "Right click on the marked card. \"{TOPIC_DATA}\" holds value, price, unit, calculation, split and period. Pick another value, for example: the card recalculates at once."},card()),
            hint({"Dasselbe geht mit jedem Text: Unter „{TOPIC_TEXT}“ stellst du Größe und Farbe ein, einzeln oder mit „{TEXT_ALL}“ für alle zugleich.",
                "The same goes for every text: \"{TOPIC_TEXT}\" sets size and colour, one by one or with \"{TEXT_ALL}\" for all at once."},card()),
            hint({"Doch nicht? „{UNDO}“ oben nimmt jeden Schritt zurück, „{REDO}“ holt ihn wieder.",
                "Changed your mind? \"{UNDO}\" at the top takes back every step, \"{REDO}\" brings it back."},function() return view() and view().undoButton end)} end},
    {id="templates",group="basics",types=ALL,de={"Fertige Seiten","Eine ganze Seite mit zwei Klicks"},en={"Ready pages","A whole page with two clicks"},
        steps=function() return {goWorkspace(),
            hint({"Klicke auf „+“ und wähle eine Vorlage, zum Beispiel „Farmen“. Deine bisherige Seite bleibt unverändert.",
                "Click \"+\" and pick a template, such as the one for farmers. Your current page stays as it is."},
                function() return S.header and S.header.add end,function(before) return pageCount()>before end,pageCount),
            hint({"Alles auf dieser Seite gehört dir: verschieben, ändern, löschen. Gefällt sie dir nicht, klicke mit rechts auf ihren Reiter und entferne sie.",
                "Everything on this page is yours: move, change, delete. If you do not like it, right click on its tab and remove it."},P.workspaceTab)} end},

    {id="metric",group="charts",types="pve",de={"Kennzahl: Killzähler","Eine Zahl, sofort erfasst"},en={"Number: kill counter","One number, grasped at once"},
        steps=function() return build{view="metric",value="kills",range="session",
            why_value={"Jeder gezählte Kill ist ein Eintrag.","Every counted kill is one entry."},
            why_range={"So beginnt der Zähler bei jedem Einloggen neu.","So the counter starts again at every login."},
            look={"Eine Kennzahl ist richtig, wenn dich genau eine Antwort interessiert. Für „welche Gegner?“ nimmst du eine Liste.",
                "A number is right when you want exactly one answer. For \"which enemies?\" take a list."}} end},
    {id="list",group="charts",types="farmer collector",de={"Liste: deine Beute","Was liegt ganz oben?"},en={"List: your loot","What comes out on top?"},
        steps=function() return build{view="list",value="loot_items",per="item",range="today",
            why_per={"Sonst wäre es nur eine Gesamtzahl.","Otherwise it would be just one total."},
            look={"Eine Liste sortiert nach Menge, das Größte steht oben. Das Mausrad blättert. Halte die Maus auf eine Zeile für Einzelheiten.",
                "A list sorts by amount, the largest is at the top. The mouse wheel scrolls. Hold the mouse on a row for details."}} end},
    {id="bar",group="charts",types="pve",de={"Balken: Gegner vergleichen","Größen auf einen Blick"},en={"Bars: compare enemies","Sizes at a glance"},
        steps=function() return build{view="bar",value="kills",per="target",range="week",
            why_view={"Balken zeigen Unterschiede schneller als Zahlen.","Bars show differences faster than numbers."},
            look={"Die Größe des Balkens zeigt die Menge. Balken passen für höchstens ein Dutzend Dinge, bei mehr ist die Liste übersichtlicher.",
                "The size of the bar shows the amount. Bars suit up to a dozen things, for more the list is clearer."}} end},
    {id="line",group="charts",types="pve trader",de={"Linie: Erfahrung im Verlauf","Geht es aufwärts?"},en={"Line: experience over time","Is it going up?"},
        steps=function() return build{view="line",value="xp",per="day",range="days30",
            why_per={"Eine Linie braucht eine Zeitfolge, hier Tage.","A line needs a sequence in time, here days."},
            look={"Links steht die Skala, unten die Tage. Eine Linie ist richtig für „wie entwickelt sich das?“, nicht für einen Vergleich verschiedener Dinge.",
                "The scale is on the left, the days are at the bottom. A line is right for \"how does this develop?\", not for comparing different things."}} end},
    {id="table",group="charts",types="farmer trader",de={"Tabelle: Beutewert je Gegenstand","Genaue Zahlen zum Nachlesen"},en={"Table: loot value by item","Exact numbers to look up"},
        steps=function() return build{view="table",value="loot_value",per="item",range="week",
            why_value={"Der Wert ist eine Schätzung nach Händler- oder Auktionspreis, kein erhaltenes Gold.","The value is an estimate by merchant or auction price, not gold received."},
            look={"Eine Tabelle zeigt die genauen Werte. Das Mausrad blättert, mit Umschalt blättert es zur Seite.",
                "A table shows the exact values. The mouse wheel scrolls, with Shift it scrolls sideways."}} end},
    {id="pie",group="charts",types="trader",de={"Kreis: woher dein Gold kommt","Anteile am Ganzen"},en={"Pie: where your gold comes from","Shares of the whole"},
        steps=function() return build{view="pie",value="income",per="cause",range="days30",
            why_per={"Der Anlass ist zum Beispiel Händler, Auktionshaus oder Quest.","The cause is merchant, auction house or quest, for example."},
            look={"Jedes Stück ist ein Anteil. Ein Kreis passt nur, wenn alle Teile zusammen ein Ganzes ergeben, und nur für wenige Teile.",
                "Every slice is a share. A pie fits only when all parts make up a whole, and only for few parts."}} end},
    {id="timeline",group="charts",types="traveller",de={"Zeitleiste: Gebiete am Stück","Wann war was?"},en={"Timeline: zones in sequence","What was when?"},
        steps=function() return build{view="timeline",value="zone_changes",per="zone",range="today",
            look={"Die Zeitleiste ordnet nach Uhrzeit statt nach Menge. Im Rechtsklickmenü unter „{MENU_TIMELINE}“ legst du weitere Spuren dazu, zum Beispiel Kämpfe.",
                "The timeline sorts by time instead of amount. In the right-click menu, \"{MENU_TIMELINE}\" adds further tracks, such as fights."}} end},
    {id="map",group="charts",types="pve traveller",de={"Karte: wo du kämpfst","Orte statt Zahlen"},en={"Map: where you fight","Places instead of numbers"},
        steps=function() return build{view="map",value="kills",range="week",
            look={"Punkte zeigen Orte. Das Mausrad zoomt, Ziehen verschiebt. Ein anderes Gebiet wählst du aus der Liste an der Karte.",
                "Dots show places. The mouse wheel zooms, dragging moves. Pick another zone from the list on the map."}} end},
    {id="heatmap",group="charts",types="farmer collector",de={"Heatmap: die besten Stellen","Wo lohnt es sich wirklich?"},en={"Heatmap: the best spots","Where is it really worth it?"},
        steps=function() return build{view="heatmap",value="loot_value",range="days30",
            why_view={"Sie färbt die Karte nach der Summe an jeder Stelle.","It colours the map by the sum at every spot."},
            look={"Kräftige Farbe heißt viel Wert, die Skala nennt den Betrag. Im Rechtsklickmenü stellst du mit „{MAP_CELLS}“ feiner oder gröber.",
                "Strong colour means much value, the scale names the amount. \"{MAP_CELLS}\" in the right-click menu makes it finer or coarser."}} end},
    {id="histogram",group="charts",types="trader",de={"Histogramm: Beträge nach Größe","Viele kleine oder wenige große?"},en={"Histogram: amounts by size","Many small or few large ones?"},
        steps=function() return build{view="histogram",value="gold",range="week",
            why_view={"Es zählt, wie oft Beträge einer bestimmten Größe vorkommen.","It counts how often amounts of a certain size occur."},
            look={"Jeder Balken steht für einen Bereich, seine Höhe sagt, wie viele Buchungen darin liegen. So siehst du, ob dein Gold aus vielen kleinen oder wenigen großen Beträgen kommt.",
                "Every bar stands for a range, its height says how many entries fall into it. So you see whether your gold comes from many small or a few large amounts."}} end},
    {id="scatter",group="charts",types="trader",de={"Streudiagramm: jede Buchung","Ausreißer finden"},en={"Scatter: every entry a dot","Find outliers"},
        steps=function() return build{view="scatter",value="gold",range="week",
            why_view={"Es zeigt jeden Eintrag einzeln statt einer Summe.","It shows every entry on its own instead of a sum."},
            look={"Unten läuft die Zeit, links steht der Betrag. Ein Punkt weit oben ist eine große Einnahme, einer unter null eine Ausgabe.",
                "Time runs along the bottom, the amount is on the left. A dot far up is a large income, one below zero an expense."}} end},
    {id="boxplot",group="charts",types="trader",de={"Boxplot: was ist normal?","Üblicher Bereich und Ausreißer"},en={"Box plot: what is normal?","Usual range and outliers"},
        steps=function() return build{view="boxplot",value="gold",range="week",
            why_view={"Er zeigt Mitte, üblichen Bereich und Extreme in einem Bild.","It shows middle, usual range and extremes in one picture."},
            look={"Die Linie im Kasten ist die Mitte: Die Hälfte der Beträge liegt darunter. Im Kasten liegt die mittlere Hälfte aller Beträge.",
                "The line in the box is the middle: half of the amounts are below it. The box holds the middle half of all amounts."}} end},
    {id="sankey",group="charts",types="trader farmer",de={"Sankey: der Weg deines Goldes","Woher, wohin?"},en={"Sankey: the path of your gold","From where, to where?"},
        steps=function() return build{view="sankey",range="days30",
            why_view={"Es zeigt Einnahmen und Ausgaben als Ströme.","It shows income and expenses as streams."},
            look={"Links kommt Gold herein, rechts geht es hinaus. Je breiter ein Band, desto größer der Betrag. Halte die Maus auf ein Band für die genaue Zahl.",
                "Gold comes in on the left and leaves on the right. The wider a band, the larger the amount. Hold the mouse on a band for the exact number."}} end},
    {id="network",group="charts",types="pvp",de={"2D-Netz: wer mit wem","Spieler zur selben Zeit"},en={"2D network: who with whom","Players at the same time"},
        steps=function() return build{view="network",range="today",empty=true,
            why_view={"Es verbindet Spieler, die du gleichzeitig gesehen hast.","It connects players you saw at the same time."},
            look={"Jeder Punkt ist ein Spieler, jede Linie heißt: zur gleichen Zeit in deiner Nähe. Das ist ein Hinweis, kein Beweis, dass sie zusammengehören.",
                "Every dot is a player, every line means: near you at the same time. That is a hint, not proof that they belong together."}} end},
    {id="timer",group="charts",types="farmer pve",de={"Stoppuhr: eine Runde messen","Wie lange dauert deine Runde?"},en={"Stopwatch: time a round","How long does your round take?"},
        steps=function() return build{view="timer",
            why_view={"Sie läuft beim Spielen mit.","It runs while you play."},
            look={"Starte sie, wenn du losläufst, und halte sie am Ende an. Auf dem HUD hast du sie beim Spielen im Blick.",
                "Start it when you set off and stop it at the end. On the HUD you keep it in view while you play."}} end},

    {id="notes",group="design",types="collector trader traveller",de={"Notizblock und Checkliste","Nichts mehr vergessen"},en={"Notepad and checklist","Forget nothing any more"},
        steps=function()
            return {goWorkspace(),
                hint({"Öffne die Bibliothek, suche „Notizblock“ und füge ihn hinzu. Er ist eine freie Fläche mit Text, Haken und Tabelle.",
                    "Open the library, search for \"Notepad\" and add it. It is a free surface with text, check marks and a table."},
                    function() local lib=library(); return lib and lib.search or libraryButton() end,function(before) return #items()>before end,function() return #items() end),
                hint({"Klicke auf ein Kästchen, um einen Punkt abzuhaken. In die Tabelle kannst du direkt schreiben.",
                    "Click a box to tick something off. You can type right into the table."},card("canvas")),
                hint({"Über das Rechtsklickmenü und „{MENU_EDIT}“ fügst du weitere Teile hinzu. Bei Tabellen gibt es „{AS_TEXT}“, damit lässt sich auch aus Excel einfügen.",
                    "The right-click menu and \"{MENU_EDIT}\" add further parts. Tables offer \"{AS_TEXT}\", which also takes a paste from Excel."},card("canvas"))}
        end},
    {id="kpi",group="design",types="farmer pve",de={"Weitere Kennzahl","Zwei Antworten auf einer Karte"},en={"Another number","Two answers on one card"},
        steps=function() return {goWorkspace(),partsOpen(),
            hint({"Rechtsklick auf die Karte, dann „{PARTS_ADD_VALUE}“. Such dir eine Zahl aus, die zur Karte passt. Das geht auf jedem Element, auch auf einem Kartenausschnitt.",
                "Right click on the card, then \"{PARTS_ADD_VALUE}\". Pick a number that fits the card. This works on every element, even on a map section."},P.partCard,
                function(before) return inParts() and partValues()>before end,partValues),
            hint({"Ziehe die neue Zahl an ihren Platz. Mit den Griffen änderst du die Größe.",
                "Drag the new number to its place. The grips change its size."},P.partCard),
            partsDone(),editOff()} end},
    {id="shape",group="design",types="collector",de={"Form und Drehung","Kreis, Schild oder schräg"},en={"Shape and rotation","Circle, shield or tilted"},
        steps=function() return {goWorkspace(),partsOpen(),
            hint({"Rechtsklick auf die Karte, dann „{PARTS_SHAPE}“. Das Element hat danach wirklich diese Form, auch beim Anklicken.",
                "Right click on the card, then \"{PARTS_SHAPE}\". The element then really has this shape, even for clicks."},P.partCard,
                function(before) return inParts() and partShape()~=before end,partShape),
            hint({"Ziehe am Griff oben in der Mitte, um etwas zu drehen. „{TURN_RESET}“ im Menü macht es rückgängig.",
                "Drag the grip at the top centre to turn something. \"{TURN_RESET}\" in the menu undoes it."},P.partCard),
            hint({"Eigene Form: Wähle im Menü „{SHAPE_DRAW}“ und ziehe den Umriss mit der Maus.",
                "Own shape: pick \"{SHAPE_DRAW}\" in the menu and draw the outline with the mouse."},P.partCard),
            partsDone(),editOff()} end},
    {id="parts",group="design",types="farmer trader pve",de={"In Teile zerlegen und zusammenfügen","Jede Zeile an ihrem Platz"},en={"Take apart and join again","Every row in its place"},
        steps=function() return {goWorkspace(),partsOpen(),
            hint({"Ziehe ein einzelnes Teil an eine andere Stelle, zum Beispiel den Titel. Listen und Diagramme zerlegst du mit einem Doppelklick in ihre Teile.",
                "Drag a single part to another place, such as the title. A double click takes lists and charts apart."},P.partCard),
            hint({"Wieder zusammen: Rechtsklick auf eines der Teile, „{PARTS_JOIN}“. Dann bewegt sich alles wieder gemeinsam.",
                "Together again: right click on one of the parts, \"{PARTS_JOIN}\". Then everything moves as one again."},P.partCard),
            partsDone(),editOff()} end},
    {id="look",group="design",types="collector",de={"Aussehen übertragen","Alles im gleichen Stil"},en={"Transfer a look","Everything in the same style"},
        steps=function() return {goWorkspace(),
            hint({"Rechtsklick auf eine Karte, „{LOOK_MENU}“, dann „{LOOK_COPY}“. Gemerkt werden Farben und Form, nicht der Inhalt.",
                "Right click on a card, \"{LOOK_MENU}\", then \"{LOOK_COPY}\". It remembers colours and shape, not the contents."},card()),
            hint({"Rechtsklick auf eine andere Karte, „{LOOK_MENU}“, „{LOOK_PASTE}“. „{LOOK_ALL}“ macht das für alle zugleich.",
                "Right click on another card, \"{LOOK_MENU}\", \"{LOOK_PASTE}\". \"{LOOK_ALL}\" does it for all at once."},card()),
            hint({"In der Bibliothek kannst du auch nur die Farben oder nur die Anordnung einer Seite teilen.",
                "In the library you can also share only the colours or only the arrangement of a page."},libraryButton)} end},
    {id="mapcut",group="design",types="traveller farmer",de={"Gebiet ausschneiden","Nur Orgrimmar, ohne Rand"},en={"Cut out an area","Only Orgrimmar, nothing else"},
        steps=function() return {goWorkspace(),
            hint({"Du brauchst eine Karte auf der Seite. Rechtsklick darauf, „{MAP_OPTIONS}“, dann „{MAP_AREA}“. Fehlt dir eine, mach zuerst die Lektion „Karte“.",
                "You need a map on the page. Right click on it, \"{MAP_OPTIONS}\", then \"{MAP_AREA}\". If there is none, do the lesson \"Map\" first."},card("map")),
            hint({"Fahre über die Karte: Der Umriss unter der Maus leuchtet auf. Ein Klick schneidet genau dieses Gebiet aus, der Rahmen folgt dem Umriss.",
                "Move over the map: the outline under the mouse lights up. A click cuts out exactly this area, and the frame follows the outline."},card("map")),
            hint({"Mit „{MAP_CUT}“ im selben Menü ziehst du einen eigenen Umriss, zum Beispiel um deinen Farmplatz.",
                "With \"{MAP_CUT}\" in the same menu you draw your own outline, for example around your farming spot."},card("map"))} end},
    {id="layers",group="design",types="traveller pvp",de={"Kartenebenen","Weg, Kämpfe und Beute zusammen"},en={"Map layers","Trail, fights and loot together"},
        steps=function() return {goWorkspace(),
            hint({"Rechtsklick auf eine Karte, „{MAP_OPTIONS}“, dann „{MAP_LAYERS}“. Füge zum Beispiel deinen Weg und deine Kills als zwei Ebenen hinzu.",
                "Right click on a map, \"{MAP_OPTIONS}\", then \"{MAP_LAYERS}\". Add your trail and your kills as two layers, for example."},card("map")),
            hint({"„{MAP_SHOW}“ im selben Menü schaltet einzelne Ebenen um, ohne sie zu löschen.",
                "\"{MAP_SHOW}\" in the same menu switches single layers without deleting them."},card("map")),
            hint({"Eine gekennzeichnete Lücke im Weg heißt: In dieser Zeit wurde nichts aufgezeichnet. Die Uhrzeiten stehen dabei.",
                "A marked gap in the trail means: nothing was recorded during that time. The times are given."},card("map"))} end},

    {id="ai_build",group="more",types=ALL,de={"Lass deine KI bauen","Wünschen statt basteln"},en={"Let your AI build","Wish instead of tinkering"},
        steps=function() return {goWorkspace(),
            hint({"Öffne die Bibliothek und klicke auf „{LIB_AI_TIP_TITLE}“. Dort liegt der Bauplan: Er sagt deiner KI genau, wie OmniView-Anzeigen aufgebaut sind.",
                "Open the library and click \"{LIB_AI_TIP_TITLE}\". The building plan is there: it tells your AI exactly how OmniView displays are built."},
                function() local lib=library(); return lib and (shown(lib.aiTip) and lib.aiTip or lib.spec) or libraryButton() end,function() return shown(rawget(S,"aiGuide")) end),
            hint({"Kopiere den Bauplan zu ChatGPT, Claude oder Gemini und schreibe deinen Wunsch dazu, zum Beispiel: „Zeige mir Gold pro Stunde und darunter die drei besten Gebiete.“ Sie zeigt dir zuerst einen Entwurf. Sag ihr, ob er passt.",
                "Copy the plan to ChatGPT, Claude or Gemini and add your wish, for example: \"Show me gold per hour and the three best zones below.\" It shows you a draft first. Tell it whether it fits."}),
            hint({"Nach deinem Ja schickt die KI einen Codeblock. Kopiere ihn ganz, öffne in der Bibliothek „{LIB_IMPORT}“ und füge ihn ein. OmniView prüft ihn und zeigt, was entsteht.",
                "After your yes the AI sends a block of code. Copy all of it, open \"{LIB_IMPORT}\" in the library and paste it. OmniView checks it and shows what comes out."},libraryButton),
            hint({"Meldet OmniView einen Fehler oder stimmt eine Zahl nicht, klicke nach dem Prüfen auf „{IMP_ASK}“ und füge den Text in denselben Chat ein. Deine KI bessert nach. Den Feinschliff machst du mit der Maus.",
                "If OmniView reports an error or a number is not right, click \"{IMP_ASK}\" after checking and paste the text into the same chat. Your AI corrects the block. You do the finishing touches with the mouse."})} end},
    {id="ai_export",group="more",types=ALL,de={"Frag die KI nach deinen Daten","Womit verdiene ich am meisten?"},en={"Ask the AI about your data","What earns me the most?"},
        steps=function() return {
            page("export",{"Öffne „{NAV_EXPORT}“. Das ist ein anderer Weg als das Bauen: Hier bekommt die KI deine Daten, nicht den Bauplan.",
                "Open \"{NAV_EXPORT}\". This is a different path from building: here the AI gets your data, not the building plan."}),
            hint({"Wähle Zeitraum und Themen. Weniger ist besser: Eine Woche Gold und Beute versteht die KI leichter als alles auf einmal.",
                "Choose period and topics. Less is better: the AI understands one week of gold and loot more easily than everything at once."},tab("export")),
            hint({"Kopiere den Text zur KI und frage ganz normal, zum Beispiel: „Welche Stelle hat mir pro Stunde am meisten gebracht?“ Bitte sie zu sagen, wenn Daten fehlen.",
                "Copy the text to the AI and ask in plain words, for example: \"Which spot earned me the most per hour?\" Ask it to say when data is missing."}),
            hint({"Für Wochen und Monate nimm den Companion: Er schreibt eine echte Datenbank, die du einfach bei der KI hochlädst.",
                "For weeks and months take the Companion: it writes a real database you simply upload to the AI."})} end},
    {id="share",group="more",de={"Mit anderen teilen","Deine Anzeige für deine Gruppe"},en={"Share with others","Your display for your group"},
        steps=function() return {goWorkspace(),
            hint({"Rechtsklick auf eine Karte, „{TOPIC_SHARE}“, dann „{MENU_SHARE}“. Du wählst, wohin: offene Chatzeile, Gruppe, Gilde, dein Ziel oder einen Spieler.",
                "Right click on a card, \"{TOPIC_SHARE}\", then \"{MENU_SHARE}\". You pick where to: the open chat line, party, guild, your target or a player."},card(),function() return shown(rawget(S,"shareDialog")) end),
            hint({"Der Link steht dann in deiner Chatzeile, du drückst Enter. Wer OmniView hat, klickt darauf und wählt einen Workspace. Geteilt wird nur der Aufbau, nie deine Daten.",
                "The link is then in your chat line, you press Enter. Anyone with OmniView clicks it and picks a workspace. Only the layout is shared, never your data."})} end},
    {id="recording",group="more",de={"Was aufgezeichnet wird","Nur was an ist, zählt"},en={"What is recorded","Only what is on counts"},
        steps=function() return {
            page("recording",{"Öffne „{NAV_RECORDING}“. Hier steht jede Datenart, nach Themen sortiert und mit ihrem Platzbedarf. Am Anfang ist alles an.",
                "Open \"{NAV_RECORDING}\". Every kind of data is listed here, sorted by topic and with the space it needs. Everything is on at first."}),
            hint({"Blau markiert sind Daten, die deine Anzeigen gerade benutzen. Schaltest du sie ab, bekommen diese Anzeigen nichts Neues mehr.",
                "Data your displays currently use is marked blue. Switch it off and those displays get nothing new."},tab("recording")),
            hint({"Was aus ist, fehlt für immer. Im Zweifel anlassen und lieber den Companion ältere Daten sichern lassen.",
                "What is off is missing for good. If in doubt leave it on and let the Companion back up older data."})} end},
    {id="storage",group="more",types="pve",de={"Speicher und Companion","Damit nichts verloren geht"},en={"Storage and Companion","So nothing gets lost"},
        steps=function() return {
            page("storage",{"Öffne „{NAV_STORAGE}“. Dort siehst du, wie voll die Spieldatei ist und wie viel davon jedes Thema braucht.",
                "Open \"{NAV_STORAGE}\". It shows how full the game file is and how much each topic takes."}),
            hint({"Das Spiel lädt diese Datei beim Einloggen ganz, deshalb hat sie eine Grenze. Der OmniView Companion für Windows legt ältere Daten außerhalb ab. Mehr dazu steht auf dieser Seite und in der Hilfe.",
                "The game loads this file completely at login, so it has a limit. The OmniView Companion for Windows puts older data outside. You find more about it on this page and in the help."},tab("storage")),
            hint({"So läuft es: WoW schließen, der Companion sichert von selbst, WoW starten. Was er gesichert hat, siehst du weiter im Spiel.",
                "How it goes: close WoW, the Companion backs up by itself, start WoW. What it backed up you still see in the game."})} end},
}
X.GROUPS={"first","basics","charts","design","more"}

-- Progress ---------------------------------------------------------------------------------------------
local function state()
    OmniViewDB.ui=type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
    local ui=OmniViewDB.ui
    ui.lessons=type(ui.lessons)=="table" and ui.lessons or {}
    return ui.lessons
end
function X.isDone(id) return state()[id]==true end
function X.get(id) for _,l in ipairs(X.LIST) do if l.id==id then return l end end end
-- Lessons in the order for this kind of player: the own first display and what suits, then the rest by group.
function X.sorted()
    local kind=ns.UI.Setup and ns.UI.Setup.style()
    if kind=="mixed" then kind=nil end
    local out={}
    for _,group in ipairs(X.GROUPS) do
        for _,l in ipairs(X.LIST) do
            local suits=not l.only and kind and l.types and (" "..l.types.." "):find(" "..kind.." ",1,true)~=nil or false
            local mine=suits or l.only==(kind or "farmer")
            if group=="first" and mine or l.group==group and not l.only and not suits then out[#out+1]={lesson=l,group=group} end
        end
    end
    return out,kind
end
function X.title(l) return l[lang()=="en" and "en" or "de"][1] end
function X.purpose(l) return l[lang()=="en" and "en" or "de"][2] end

function X.Start(id)
    local l=X.get(id)
    if not l then return nil end
    if X.window then X.window:Hide() end
    return Tour.Run(l.steps(),{title=X.title(l),finished=function() state()[id]=true; X.Open() end})
end
function X.next()
    for _,e in ipairs((X.sorted())) do if not X.isDone(e.lesson.id) then return e.lesson.id end end
end

-- Window -----------------------------------------------------------------------------------------------
local function buildWindow()
    local Th=ns.Theme
    local w=Th.CreateWindow("OmniViewLessons",580,560)
    w:SetFrameStrata("DIALOG")
    w.header=Th.CreateHeader(w,T("LES_TITLE"),T("LES_SUB"))
    if w.header.close then w.header.close:SetScript("OnClick",function() w:Hide() end) end
    local top=-Th.HEADER_HEIGHT-12
    w.intro=Th.CreateText(w,"GameFontHighlightSmall","muted")
    w.intro:SetPoint("TOPLEFT",18,top); w.intro:SetPoint("RIGHT",-18,0); w.intro:SetJustifyH("LEFT")
    w.intro:SetText(T("LES_INTRO"))
    w.status=Th.CreateText(w,"GameFontHighlightSmall","good")
    w.status:SetPoint("TOPLEFT",18,top-34)
    local scroll=CreateFrame("ScrollFrame",nil,w,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",16,top-54); scroll:SetPoint("BOTTOMRIGHT",-34,52)
    local list=CreateFrame("Frame",nil,scroll)
    list:SetSize(520,10); scroll:SetScrollChild(list)
    w.list,w.rows,w.heads=list,{},{}
    w.nextButton=Th.CreateButton(w,T("LES_NEXT"),200,26,"primary",function() local id=X.next(); if id then X.Start(id) end end)
    w.nextButton:SetPoint("BOTTOMRIGHT",-18,14)
    Th.SetTip(w.nextButton,T("TIP_LES_NEXT"))
    function w:Refresh()
        local entries,kind=X.sorted()
        local y,group,done,heads=0,nil,0,0
        for i,e in ipairs(entries) do
            if e.group~=group then
                group=e.group; heads=heads+1
                local h=self.heads[heads] or Th.CreateText(list,"GameFontNormalSmall","accent")
                self.heads[heads]=h
                y=y+(heads>1 and 10 or 0)
                h:ClearAllPoints(); h:SetPoint("TOPLEFT",2,-y); h:SetText(T("LES_G_"..group)); h:Show()
                y=y+18
            end
            local row=self.rows[i]
            if not row then
                row={}
                row.button=Th.CreateButton(list,"",265,22,"default",function() X.Start(row.id) end)
                row.text=Th.CreateText(list,"GameFontHighlightSmall","muted")
                row.text:SetPoint("LEFT",row.button,"RIGHT",10,0)
                Th.SetTip(row.button,T("TIP_LES_ROW"))
                self.rows[i]=row
            end
            local id=e.lesson.id
            row.id=id
            row.button:ClearAllPoints(); row.button:SetPoint("TOPLEFT",0,-y)
            row.button:SetLabel(X.title(e.lesson))
            row.text:SetText((X.isDone(id) and S.CHECK_MARK.." " or "")..X.purpose(e.lesson))
            row.button:Show(); row.text:Show()
            if X.isDone(id) then done=done+1 end
            y=y+25
        end
        for i=#entries+1,#self.rows do self.rows[i].button:Hide(); self.rows[i].text:Hide() end
        for i=heads+1,#self.heads do self.heads[i]:Hide() end
        list:SetHeight(y+4)
        self.status:SetText(T("LES_COUNT",done,#entries)..(kind and " · "..T("LES_FOR",T("SETUP_T_"..kind)) or ""))
        if X.next() then self.nextButton:Enable() else self.nextButton:Disable() end
    end
    return w
end
function X.Open()
    if type(CreateFrame)~="function" or not UIParent then return nil end
    if not X.window then X.window=buildWindow() end
    X.window:Refresh(); X.window:Show(); if X.window.Raise then X.window:Raise() end
    return X.window
end
-- Language or colour change: built anew the next time.
function X.Reset()
    if X.window then X.window:Hide() end
    X.window=nil
end
