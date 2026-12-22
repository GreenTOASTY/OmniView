local _,ns=...
-- R4-202 (owner 20.12.2026): the help built anew. A start page with the three ways to use OmniView, then short
-- topics in five groups. Every text is plain marked-up text (see H.parse), drawn as numbered steps, points,
-- example sentences and notes. Names of buttons are placeholders ({KEY}), so a renamed button never leaves an
-- outdated text behind; a test checks that every name exists. The AI topics are in AIHelp.lua.
local S=ns.UI.Standalone
local H={}
ns.UI.Help=H

local TEXT={
    de={
        NAV_HELP="Hilfe",HELP_OPEN="Öffnen: %s",HELP_OPEN_GUIDE="Anleitung öffnen",HELP_PROMPTS="Fragen zum Kopieren",HELP_LESSONS="Lektionen öffnen",HELP_LINK="Link kopieren",
        HELP_SHOW="Zeig mir, wie",HELP_HOME="Start",HELP_EXAMPLE="Beispiel kopieren",TIP_HELP_EXAMPLE="Ein Klick zeigt den Satz zum Kopieren.",
        TIP_HELP_OPEN_GUIDE="Öffnet die Schritt-für-Schritt-Anleitung mit dem Bauplan für deine KI.",TIP_HELP_PROMPTS="Zeigt alle Beispielfragen als Text. Kopiere eine davon mit Strg+C und gib sie deiner KI.",
        TIP_HELP_LESSONS="Öffnet die Liste aller Lektionen zum Mitmachen.",TIP_HELP_LINK="Zeigt den Download-Link zum Kopieren und was beim ersten Start zu beachten ist.",
        TIP_HELP_SHOW="Öffnet das passende Hilfethema.",
        HELP_SEC_start="LOSLEGEN",HELP_SEC_ai="MIT DEINER KI",HELP_SEC_build="BAUEN UND ÄNDERN",HELP_SEC_play="IM SPIEL",HELP_SEC_data="DEINE DATEN",
        TIP_HELP_TOPIC="Öffnet dieses Thema rechts daneben.",TIP_HELP_OPEN="Bringt dich zu der Seite, um die es in diesem Thema geht.",
        -- the three ways, also used by the first setup
        WAY_LEAD="OmniView merkt sich alles, was das Spiel Add-ons verrät: Gold, Beute, Kämpfe, Wege, Begegnungen und vieles mehr. Und das machst du daraus:",
        WAY_BUILD_H="Anzeigen im Spiel",WAY_BUILD="Sag einer KI, was du sehen willst, oder bau es selbst. Auf Wunsch bleibt die Anzeige beim Spielen auf dem Bildschirm.",WAY_BUILD_EX="„Zeig mir mein Gold pro Stunde, grün ab 50 Gold.“",
        WAY_ASK_H="Frag deine Daten",WAY_ASK="Kopiere deinen Spielabend oder ein Thema als Textpaket in eine KI. Lass dir Antworten, Bilder oder Geschichten geben.",WAY_ASK_EX="„Erzähl meinen letzten Spielabend als Abenteuer.“",
        WAY_ALL_H="Deine ganze Geschichte",WAY_ALL="Für Wochen und Monate schreibt der Companion eine echte Datenbank, die eine KI perfekt auswerten kann. Du lädst die Datei einfach bei ihr hoch.",WAY_ALL_EX="„Was hat sich seit letztem Monat verbessert?“",
    },
    en={
        NAV_HELP="Help",HELP_OPEN="Open: %s",HELP_OPEN_GUIDE="Open the guide",HELP_PROMPTS="Questions to copy",HELP_LESSONS="Open the lessons",HELP_LINK="Copy link",
        HELP_SHOW="Show me how",HELP_HOME="Start",HELP_EXAMPLE="Copy example",TIP_HELP_EXAMPLE="A click shows the sentence for copying.",
        TIP_HELP_OPEN_GUIDE="Opens the step-by-step guide with the building plan for your AI.",TIP_HELP_PROMPTS="Shows all example questions as text. Copy one of them with Ctrl+C and give it to your AI.",
        TIP_HELP_LESSONS="Opens the list of all lessons to follow along.",TIP_HELP_LINK="Shows the download link to copy and what to expect at the first start.",
        TIP_HELP_SHOW="Opens the matching help topic.",
        HELP_SEC_start="GET GOING",HELP_SEC_ai="WITH YOUR AI",HELP_SEC_build="BUILD AND CHANGE",HELP_SEC_play="IN THE GAME",HELP_SEC_data="YOUR DATA",
        TIP_HELP_TOPIC="Opens this topic on the right.",TIP_HELP_OPEN="Takes you to the page this topic is about.",
        WAY_LEAD="OmniView remembers everything the game reveals to add-ons: gold, loot, fights, trails, encounters and much more. And this is what you make of it:",
        WAY_BUILD_H="Displays in the game",WAY_BUILD="Tell an AI what you want to see, or build it yourself. If you like, the display stays on your screen while you play.",WAY_BUILD_EX="\"Show my gold per hour, green from 50 gold on.\"",
        WAY_ASK_H="Ask your data",WAY_ASK="Copy your play session or a topic as a text package into an AI. Ask for answers, pictures or stories.",WAY_ASK_EX="\"Tell my last evening of play as an adventure.\"",
        WAY_ALL_H="Your whole story",WAY_ALL="For weeks and months the Companion writes a real database an AI can evaluate perfectly. You simply upload the file to it.",WAY_ALL_EX="\"What has improved since last month?\"",
    },
}
local L=ns.Locale
for lang,list in pairs(TEXT) do
    L.TEXT[lang]=L.TEXT[lang] or {}
    for k,v in pairs(list) do L.TEXT[lang][k]=v end
end
local function T(key,...) return L.get(key,...) end
local function lang() return L.lang and L.lang()=="en" and "en" or "de" end

-- Marks at the start of a line: "# " heading, "1. " step, "- " point, "> " example sentence (a click copies it),
-- "! " note, "= topic | title | text | example" a way with its button, "+ topic | text" a link to a topic.
-- id, group, page = page the button opens, acts = further buttons (guide, lessons, tour, prompts, link)
H.GROUPS={"start","ai","build","play","data"}
H.TOPICS={
    {id="home",group="start",acts={"tour","lessons"},
     de={"Das kannst du mit OmniView machen","{WAY_LEAD}\n= ai_build | {WAY_BUILD_H} | {WAY_BUILD} | {WAY_BUILD_EX}\n= ai_data | {WAY_ASK_H} | {WAY_ASK} | {WAY_ASK_EX}\n= ai_companion | {WAY_ALL_H} | {WAY_ALL} | {WAY_ALL_EX}\n# Und außerdem\n+ hud | Anzeigen auf den Bildschirm legen, die von selbst kommen und gehen\n+ share | Anzeigen, ganze Seiten und Aussehen im Chat mit anderen teilen\n+ change | Eine Anzeige ändern: Wert, Farbe, Schrift, Form\n+ workspace | Fertige Seiten öffnen\n+ problems | Etwas stimmt nicht\n! Alles bleibt auf deinem Rechner. OmniView liest nur mit: Es klickt nichts, spielt nichts und schickt nichts ins Internet."},
     en={"What you can do with OmniView","{WAY_LEAD}\n= ai_build | {WAY_BUILD_H} | {WAY_BUILD} | {WAY_BUILD_EX}\n= ai_data | {WAY_ASK_H} | {WAY_ASK} | {WAY_ASK_EX}\n= ai_companion | {WAY_ALL_H} | {WAY_ALL} | {WAY_ALL_EX}\n# And also\n+ hud | Put displays on your screen that come and go by themselves\n+ share | Share displays, whole pages and looks with others in the chat\n+ change | Change a display: value, colour, text, shape\n+ workspace | Open ready-made pages\n+ problems | Something is off\n! Everything stays on your computer. OmniView only reads along: it clicks nothing, plays nothing and sends nothing to the internet."}},
    {id="tour",group="start",acts={"tour","lessons"},
     de={"Rundgang und Lektionen","Du klickst selbst, ein gelber Rahmen zeigt dir, wo. Überspringen und aufhören geht jederzeit.\n# Rundgang\nEr erklärt jeden Menüpunkt und baut dann mit dir eine kleine Anzeige für deinen Bildschirm. Das dauert etwa fünf Minuten.\n# Lektionen\n- Kurze Übungen von ein bis drei Minuten. Du suchst dir aus, welche.\n- Es gibt eine für jede Diagrammart, dazu welche für Bildschirm, Rechtsklickmenü, Notizblock, Formen, Karten, Teilen und KI.\n- Oben stehen die, die zu deiner Spielweise passen.\n! Was du dabei baust, gehört dir und bleibt."},
     en={"Tour and lessons","You do the clicking, a yellow frame shows you where. You can skip and stop at any time.\n# Tour\nIt explains every menu item and then builds a small display for your screen with you. That takes about five minutes.\n# Lessons\n- Short exercises of one to three minutes. You choose which ones.\n- There is one for every kind of chart, and others for the screen, the right-click menu, notepad, shapes, maps, sharing and AI.\n- Those that suit the way you play come first.\n! What you build along the way is yours and stays."}},

    {id="workspace",group="build",page="workspace",
     de={"Seiten und Anzeigen","Ein Workspace ist eine Seite voller Anzeigen. Deine Seiten liegen oben als Reiter.\n- „+“ neben den Reitern legt eine neue Seite an: leer oder fertig eingerichtet. Oben stehen Seiten, die beim Spielen sofort etwas zeigen, darunter einfache Statistiken und Karten, Seiten zum Hineinziehen und ganz unten der genaue Verlauf.\n- Zeitraum, Charakter und „{FILTER_ADD}“ oben gelten für die ganze Seite.\n- „{LIB_OPEN}“ am rechten Rand enthält mehr als 100 fertige Anzeigen und deine eigenen. Ganz oben stehen die Vorlagen nach Thema. „+“ an einer Zeile legt sie auf die Seite.\n- Manche Anzeigen haben ein leeres Feld: Zieh einen Gegenstand aus der Tasche oder eine Fähigkeit aus dem Zauberbuch hinein, und alles richtet sich danach. Klick mit Umschalt leert es.\n- „{BOARD_EDIT}“: Anzeigen verschieben und an der Ecke unten rechts die Größe ändern.\n- Listen und Tabellen blättern mit dem Mausrad, breite Tabellen mit Umschalt zur Seite."},
     en={"Pages and displays","A workspace is a page full of displays. Your pages are the tabs at the top.\n- \"+\" next to the tabs creates a new page: empty or ready-made. At the top are pages that show something at once while you play, below them simple statistics and maps, pages to drag things into, and at the bottom the detailed history.\n- Period, character and \"{FILTER_ADD}\" at the top apply to the whole page.\n- \"{LIB_OPEN}\" at the right edge holds more than 100 ready-made displays and your own. The templates are at the very top, by topic. \"+\" on a row puts it on the page.\n- Some displays have an empty field: drag an item from your bags or an ability from the spellbook into it, and everything follows it. Shift-click empties it.\n- \"{BOARD_EDIT}\": move displays and resize them at the bottom right corner.\n- Lists and tables scroll with the mouse wheel, wide tables sideways with Shift."}},
    {id="change",group="build",page="workspace",
     de={"Eine Anzeige ändern","Fast alles geht mit einem Rechtsklick auf die Anzeige oder auf ein einzelnes Teil darin.\n- „{TOPIC_DATA}“: anderer Wert, Preis, Einheit, Berechnung, Aufteilung und Zeitraum. So wird aus „Gold pro Tag“ zum Beispiel „Beutewert je Gebiet“.\n- „{TOPIC_TEXT}“: Größe und Farbe jedes Textes, einzeln oder für alle zugleich.\n- „{TOPIC_PARTS}“: Teile ein- und ausblenden und ordnen. „{PARTS_JOIN}“ fügt zerlegte Listen und Diagramme wieder zusammen.\n- „{LOOK_MENU}“: kopieren und auf andere Anzeigen oder die ganze Seite übertragen.\n# Teile verschieben\n1. Rechtsklick, dann „{MENU_EDIT}“.\n2. Ziehe Titel, Zahl oder Diagramm an eine andere Stelle. Ein Doppelklick auf einen Text ändert ihn.\n3. Klicke auf eine freie Stelle, dann ist die Bearbeitung beendet.\n! „{UNDO}“ nimmt bis zu 50 Schritte zurück, „{REDO}“ holt sie wieder. Deine Aufzeichnungen ändern sich dabei nie."},
     en={"Change a display","Almost everything is a right click on the display or on a single part inside it.\n- \"{TOPIC_DATA}\": another value, price, unit, calculation, split and period. So \"gold per day\" becomes \"loot value by zone\", for example.\n- \"{TOPIC_TEXT}\": size and colour of every text, one by one or all at once.\n- \"{TOPIC_PARTS}\": show, hide and sort parts. \"{PARTS_JOIN}\" joins split lists and charts again.\n- \"{LOOK_MENU}\": copy it and put it on other displays or the whole page.\n# Move parts\n1. Right click, then \"{MENU_EDIT}\".\n2. Drag title, number or chart to another place. A double click on a text changes it.\n3. Click a free spot and editing is over.\n! \"{UNDO}\" takes back up to 50 steps, \"{REDO}\" brings them back. Your recordings never change."}},
    {id="build",group="build",page="workspace",
     de={"Selbst eine Anzeige bauen","„{LIB_CREATE}“ in der Bibliothek öffnet den Baukasten. Rechts siehst du sofort, was entsteht.\n# {CREATE_SIMPLE}\nEin Satz aus zwei Auswahlen, zum Beispiel „Gold (netto)“ und „pro Stunde“. Darunter steht in Worten, was herauskommt.\n# {CREATE_ADVANCED}\n1. {STEP_1}: worum es geht. „{STEP_READY}“ enthält häufige Rechnungen.\n2. {STEP_2}: was zählen soll.\n3. {STEP_3}: Summe, Anzahl, Durchschnitt und wofür je eine Zeile.\n4. {STEP_4}: was oben steht und wie viele Zeilen.\n5. {STEP_5}: Knöpfe und Felder, die deine Anzeigen steuern.\n+ ai_build | Lieber beschreiben statt bauen? Lass es deine KI machen"},
     en={"Build a display yourself","\"{LIB_CREATE}\" in the library opens the creator. On the right you see at once what comes out.\n# {CREATE_SIMPLE}\nOne sentence from two selections, for example \"Gold (net)\" and \"per hour\". Below it says in words what comes out.\n# {CREATE_ADVANCED}\n1. {STEP_1}: what it is about. \"{STEP_READY}\" holds common calculations.\n2. {STEP_2}: what should count.\n3. {STEP_3}: sum, count, average, and one row for each what.\n4. {STEP_4}: what comes first and how many rows.\n5. {STEP_5}: buttons and fields that steer your displays.\n+ ai_build | Rather describe than build? Let your AI do it"}},
    {id="look",group="build",page="workspace",
     de={"Formen, Farben, Drehen","Eine Anzeige muss kein Rechteck sein. Kreis, Schild, Sechseck oder selbst gezeichnet: Rahmen und Klickfläche folgen der Form.\n1. Rechtsklick › „{MENU_EDIT}“.\n2. Noch ein Rechtsklick › „{PARTS_SHAPE}“. Dort steht auch „{SHAPE_DRAW}“.\n3. Zum Drehen am Griff oben in der Mitte ziehen. Alles darin dreht sich mit. „{TURN_RESET}“ macht es rückgängig.\n- „{PARTS_ADD_VALUE}“, „{PARTS_ADD_TEXT}“ und „{PARTS_ADD_SHAPE}“ legen weitere Teile darauf.\n- Die Farben von ganz OmniView stellst du unter „{NAV_OPTIONS}“ ein."},
     en={"Shapes, colours, turning","A display need not be a rectangle. Circle, shield, hexagon or drawn by yourself: frame and click area follow the shape.\n1. Right click › \"{MENU_EDIT}\".\n2. Right click again › \"{PARTS_SHAPE}\". \"{SHAPE_DRAW}\" is there too.\n3. To turn it, drag the grip at the top centre. Everything inside turns along. \"{TURN_RESET}\" undoes it.\n- \"{PARTS_ADD_VALUE}\", \"{PARTS_ADD_TEXT}\" and \"{PARTS_ADD_SHAPE}\" put further parts on it.\n- The colours of all of OmniView are under \"{NAV_OPTIONS}\"."}},
    {id="maps",group="build",page="workspace",
     de={"Karten","Eine Karte zeigt Orte: deinen Weg, Kills, Beute, Begegnungen. Auf der ganzen Karte zoomst du mit dem Mausrad und verschiebst sie durch Ziehen.\n- Oben links wählst du, aus welchen Gebieten Daten zu sehen sind. „{MAP_OVERVIEW}“ bringt alles Gezeigte wieder ins Bild.\n- Das Zeichen mit den drei Balken klappt das Menü der Karte auf und zu.\n- „{MAP_LAYERS}“: mehrere Dinge übereinander, zum Beispiel der Weg von heute und alle Kills. Wege lassen sich nach Tempo färben.\n- „{MAP_AREA}“: ein Gebiet oder eine Stadt anklicken, der Rahmen folgt dem Umriss.\n- „{MAP_CELLS}“ macht eine Heatmap feiner oder gröber.\n- Hast du das Add-on OpenMap installiert, ist jede Karte ganz Azeroth ohne Ränder: Du schwebst über alle Gebiete, und ganz nah erscheint die Minimap. Unter „{MAP_OPTIONS}“ oder in den Einstellungen wechselst du zurück zu den Karten des Spiels.\n! „{MAP_GAP}“ heißt: In dieser Zeit wurde nichts aufgezeichnet."},
     en={"Maps","A map shows places: your trail, kills, loot, encounters. On the whole map, scroll to zoom and drag to move it.\n- At the top left you choose from which zones data is shown. \"{MAP_OVERVIEW}\" brings everything shown back into the picture.\n- The sign with the three bars folds and unfolds the menu of the map.\n- \"{MAP_LAYERS}\": several things on top of each other, for example today's trail and all kills. Trails can be coloured by speed.\n- \"{MAP_AREA}\": click a zone or city, the frame follows its outline.\n- \"{MAP_CELLS}\" makes a heatmap finer or coarser.\n- With the add-on OpenMap installed, every map is all of Azeroth without borders: you glide over all zones, and close up the minimap appears. Under \"{MAP_OPTIONS}\" or in the options you switch back to the maps of the game.\n! \"{MAP_GAP}\" means: nothing was recorded during that time."}},
    {id="tables",group="build",page="workspace",
     de={"Notizen, Listen, Schalter","Der „Notizblock“ aus der Bibliothek ist eine freie Fläche mit Text, Checkliste und Tabelle.\n- Ein Klick auf ein Kästchen hakt einen Punkt ab. In die Tabelle schreibst du direkt.\n- Ein Doppelklick auf einen Text ändert ihn, auch auf dem Bildschirm.\n- „{AS_TEXT}“ zeigt die Tabelle als Text. So fügst du Zeilen aus Excel ein.\n# Schalter und Felder\nSchalter, Auswahl, Zahl, Text und „Jetzt“ steuern andere Anzeigen derselben Seite: zum Beispiel ein Knopf, der zwischen Händler- und Auktionspreis wechselt. Du legst sie im Baukasten an: „{CREATE_ADVANCED}“, Schritt 5. Ein „Jetzt“-Knopf setzt Zahlen zurück, die „seit diesem Knopf“ zählen. Aufgezeichnet bleibt alles.\n# Den Kampf live sehen\n„Gegner live“ aus der Bibliothek zeigt Name, Klasse und Schaden, während du kämpfst. Eigene Teile davon: Rechtsklick auf eine freie Fläche › „{PIECE_ADD}“ › „Live im Kampf“.\n! Im Kampf gibt WoW diese Zahlen nur zum Ansehen frei. Rechnen und filtern geht damit erst nach dem Kampf."},
     en={"Notes, lists, switches","The \"Notepad\" in the library is a free surface with text, checklist and table.\n- A click on a box ticks something off. You type right into the table.\n- A double click on a text changes it, also on your screen.\n- \"{AS_TEXT}\" shows the table as text. That is how you paste rows from Excel.\n# Switches and fields\nSwitch, choice, number, text and \"Now\" steer other displays of the same page: for example a button that changes between merchant and auction price. You create them in the creator: \"{CREATE_ADVANCED}\", step 5. A \"Now\" button resets numbers that count \"since this button\". Everything stays recorded.\n# Watch a fight live\n\"Opponent live\" from the library shows name, class and damage while you fight. Parts of your own: right click on a free surface › \"{PIECE_ADD}\" › \"Live in a fight\".\n! During a fight WoW only lets these numbers be shown. Calculating and filtering works after the fight."}},

    {id="hud",group="play",page="hud",
     de={"Anzeigen auf dem Bildschirm","Das HUD zeigt deine Anzeigen beim Spielen, auch wenn OmniView geschlossen ist.\n1. Rechtsklick auf eine Anzeige › „{HUD_ADD}“. Oder ziehe sie bei „{BOARD_EDIT}“ aus dem Fenster.\n2. Schiebe sie dorthin, wo sie nicht stört.\n3. Rechtsklick › „{HUD_FIX}“. Danach gehen Klicks durch sie hindurch ins Spiel.\n# Nur zeigen, wenn es passt\nRechtsklick › „{HUD_WHEN}“:\n- Lage: nur in der Stadt, auf dem Schlachtfeld, im Dungeon, in einer Gruppe oder im Kampf.\n- Ereignis: zum Beispiel zehn Sekunden lang nach wertvoller Beute, einem Sieg gegen einen Spieler oder einem Stufenaufstieg.\n! Größe, Deckkraft und „{HUD_OPT_BARE}“ findest du unter „{HUD_MENU_OPTIONS}“."},
     en={"Displays on your screen","The HUD shows your displays while you play, even while OmniView is closed.\n1. Right click on a display › \"{HUD_ADD}\". Or drag it out of the window in \"{BOARD_EDIT}\".\n2. Move it where it is not in the way.\n3. Right click › \"{HUD_FIX}\". From then on clicks go through it into the game.\n# Show it only when it fits\nRight click › \"{HUD_WHEN}\":\n- Situation: only in a city, on a battleground, in a dungeon, in a group or in combat.\n- Event: for example for ten seconds after valuable loot, a win against a player or a level up.\n! Size, opacity and \"{HUD_OPT_BARE}\" are under \"{HUD_MENU_OPTIONS}\"."}},
    {id="share",group="play",page="workspace",
     de={"Mit anderen teilen","Alles, was du baust, kannst du im Spiel an andere weitergeben, die OmniView haben: einzelne Anzeigen, ganze Seiten mit Anordnung oder nur das Aussehen.\n1. Rechtsklick auf eine Anzeige › „{TOPIC_SHARE}“ › „{MENU_SHARE}“. Eine ganze Seite: Rechtsklick auf ihren Reiter › „{WS_SEND}“.\n2. Wähle, wohin: offene Chatzeile, Sagen, Gruppe, Schlachtzug, Gilde, dein Ziel oder ein Spieler mit Vor- und Nachname. In deiner Chatzeile steht dann zum Beispiel [OmniView: Wolfsjagd].\n3. Schreib dazu, was du magst, und drück Enter.\n# Wenn du einen Link bekommst\n1. Klick im Chat auf den blauen Link [OmniView: …].\n2. Wähle den Workspace, in den es soll. Fertig.\nVerpasst? „{LIB_OPEN}“ › „{LIB_IMPORT}“ › „{CHAT_OFFERS}“ zeigt die letzten Links.\n! Ein Link geht, solange der andere eingeloggt ist und nicht neu geladen hat. Geteilt wird nur der Aufbau, nie deine Daten: Bei den anderen füllt sich die Anzeige mit deren eigenen Daten."},
     en={"Share with others","Whatever you build you can pass on in the game to others who have OmniView: single displays, whole pages with their layout or just the look.\n1. Right click on a display › \"{TOPIC_SHARE}\" › \"{MENU_SHARE}\". A whole page: right click on its tab › \"{WS_SEND}\".\n2. Choose where to: the open chat line, say, party, raid, guild, your target or a player with first and last name. Your chat line then reads for example [OmniView: Wolf hunt].\n3. Add whatever you like and press Enter.\n# When you get a link\n1. Click the blue link [OmniView: …] in chat.\n2. Pick the workspace it should go into. Done.\nMissed it? \"{LIB_OPEN}\" › \"{LIB_IMPORT}\" › \"{CHAT_OFFERS}\" lists the latest links.\n! A link works while the other player is logged in and has not reloaded. Only the layout is shared, never your data: for the others the display fills with their own data."}},
    {id="figure",group="play",page="workspace",
     de={"Spieler als 3D-Figur","Die Anzeige „3D-Figur“ zeigt, wie ein Spieler aussieht. Die Pfeile drehen die Figur, Plus und Minus zoomen.\n- In Reichweite siehst du den Spieler selbst.\n- Ist er weg, trägt eine Figur desselben Volkes die gemerkte Ausrüstung.\n- Gemerkt wird das Aussehen von Spielern, die du in Reichweite anwählst.\n- „Meine Gruppe als Figuren“ stellt deine ganze Gruppe nebeneinander, „Besiegter Spieler“ zeigt deinen letzten Sieg."},
     en={"Players as 3D figures","The \"3D figure\" display shows what a player looks like. The arrows turn the figure, plus and minus zoom.\n- In range you see the player.\n- When they are gone, a figure of the same race wears the remembered gear.\n- OmniView remembers the look of players you target while they are in range.\n- \"My group as figures\" puts your whole group side by side, \"Defeated player\" shows your latest win."}},

    {id="recording",group="data",page="recording",
     de={"Was wird aufgezeichnet?","Alles, was das Spiel Add-ons verrät, und zwar von Anfang an. Du musst nichts einschalten.\n- Die Seite „{NAV_RECORDING}“ zeigt jede Datenart mit ihrem Platzbedarf. Du kannst jede einzeln abschalten.\n- Blau markiert sind Daten, die deine Anzeigen gerade benutzen.\n- Wie genau ein Thema aufgezeichnet wird, stellst du auf der Seite „{NAV_STORAGE}“ ein: Klick dort auf das Thema.\n! Was aus ist, fehlt für immer. Im Zweifel anlassen."},
     en={"What is recorded?","Everything the game reveals to add-ons, right from the start. There is nothing to switch on.\n- The \"{NAV_RECORDING}\" page lists every kind of data with the space it needs. You can switch each one off.\n- Data your displays currently use is marked blue.\n- How exactly a topic is recorded is set on the \"{NAV_STORAGE}\" page: click the topic there.\n! What is off is missing for good. If in doubt leave it on."}},
    {id="storage",group="data",page="storage",
     de={"Wo liegen meine Daten?","OmniView schreibt beim Ausloggen und bei /reload in die Spieldatei auf deinem Rechner. Das Spiel lädt sie beim Einloggen ganz, deshalb hat sie eine Grenze.\n- „{NAV_STORAGE}“ zeigt, wie voll sie ist und was am meisten Platz braucht.\n- Wird es eng, zeichnet OmniView weniger auf und pausiert am Ende. Oder es löscht die ältesten Daten, wenn du das so einstellst.\n- Mit dem Companion bleibt die Datei klein: Er legt Älteres in ein Archiv auf deinem PC. Im Spiel siehst du es trotzdem weiter.\n+ companion | Mehr über den Companion"},
     en={"Where is my data?","OmniView writes into the game file on your computer when you log out or type /reload. The game loads it completely at login, so it has a limit.\n- \"{NAV_STORAGE}\" shows how full it is and what needs the most space.\n- When it gets tight, OmniView records less and pauses in the end. Or it deletes the oldest data if you set it that way.\n- With the Companion the file stays small: it puts older data into an archive on your PC. You still see it in the game.\n+ companion | More about the Companion"}},
    {id="companion",group="data",page="storage",link=true,
     de={"Was macht der Companion?","Er ist ein kostenloses Windows-Programm und macht, was ein Add-on nicht darf: Dateien schreiben und das Kampflog lesen. In das laufende Spiel greift er nie ein.\n- Er schreibt deine Aufzeichnungen in eine richtige Datenbank, perfekt für eine KI.\n- Er sichert ältere Daten und hält die Spieldatei klein.\n- Er holt Schaden, Heilung und Tode aus dem Kampflog ins Spiel.\n# So läuft es\n1. Einmal starten. Der Companion findet WoW selbst.\n2. Spielen. Nach dem Beenden von WoW räumt er auf.\n3. Beim nächsten Start des Spiels ist alles da.\nOhne Companion funktionieren Aufzeichnung, Anzeigen, HUD, Teilen und der KI-Export zum Kopieren genauso.\n%WINDOWS%"},
     en={"What does the Companion do?","It is a free Windows program and does what an add-on may not do: write files and read the combat log. It never touches the running game.\n- It writes your recordings into a real database, perfect for an AI.\n- It backs up older data and keeps the game file small.\n- It brings damage, healing and deaths from the combat log into the game.\n# How it goes\n1. Start it once. The Companion finds WoW by itself.\n2. Play. After you quit WoW it tidies up.\n3. The next time the game starts everything is there.\nWithout the Companion, recording, displays, HUD, sharing and the AI export for copying work just the same.\n%WINDOWS%"}},
    {id="combatlog",group="data",page="options",
     de={"Schaden und Heilung genau","Einzelne Treffer verrät das Spiel Add-ons nicht. Es schreibt sie aber in sein Kampflog, und der Companion liest es.\n1. Beim Einloggen fragt OmniView, ob das Kampflog laufen soll. Unter „{NAV_OPTIONS}“ kannst du es immer starten lassen. Von Hand geht es mit /combatlog.\n2. Den Companion starten und laufen lassen.\n3. Spielen und kämpfen.\n4. Etwa eine halbe Minute nach dem Kampf zeigen deine Anzeigen Schaden, Heilung und Tode.\n! OmniView lädt so bis zu achtmal nach, danach genügt /reload. Nach dem Einrichten oder einem Update des Companion einmal WoW neu starten. Lief der Companion nicht mit, holt er alles nach dem Spielen nach.\nKämpfe ohne laufendes Kampflog lassen sich nicht nachholen."},
     en={"Damage and healing in detail","The game does not tell add-ons about single hits. But it writes them into its combat log, and the Companion reads it.\n1. At login OmniView asks whether the combat log should run. Under \"{NAV_OPTIONS}\" you can have it always start. By hand it is /combatlog.\n2. Start the Companion and keep it running.\n3. Play and fight.\n4. About half a minute after the fight your displays show damage, healing and deaths.\n! OmniView can do this up to eight times, after that /reload is enough. After setting up or updating the Companion, restart WoW once. If the Companion was not running, it catches up after you play.\nFights without a running combat log cannot be recovered."}},
    {id="problems",group="data",page="options",
     de={"Etwas stimmt nicht","- Eine Anzeige ist leer: Stimmen Zeitraum, Charakter und Filter oben? Wird die Datenart unter „{NAV_RECORDING}“ aufgezeichnet?\n- Werte bleiben leer, zum Beispiel im Dungeon oder auf dem Schlachtfeld: Dort verrät das Spiel Add-ons weniger.\n- Schaden fehlt: Dafür braucht es das Kampflog und den Companion.\n- Das Spiel ruckelt: Schalte OmniView in der Add-on-Liste aus und vergleiche an derselben Stelle. Ist es nur mit OmniView so, melde es bitte.\n- Etwas verstellt: „{UNDO}“ nimmt deine letzten Änderungen zurück.\n# Fehler oder Wunsch melden\nUnter „{NAV_OPTIONS}“ bei „{REP_TITLE}“. Kopiere die E-Mail-Adresse oder merke den Bericht für den Companion vor. Die ZIP hängst du selbst an.\n# Befehle\n- /omniview oder /ov öffnet OmniView, /ov help die Hilfe."},
     en={"Something is off","- A display is empty: are period, character and filter at the top right? Is the kind of data recorded under \"{NAV_RECORDING}\"?\n- Values stay empty, for example in a dungeon or on a battleground: there the game tells add-ons less.\n- Damage is missing: it needs the combat log and the Companion.\n- The game stutters: switch OmniView off in the add-on list and compare in the same place. If it happens only with OmniView, please report it.\n- Something got mixed up: \"{UNDO}\" takes back your last changes.\n# Report a problem or a wish\nUnder \"{NAV_OPTIONS}\" at \"{REP_TITLE}\". Copy the email address or save a draft for the Companion. Attach the ZIP yourself.\n# Commands\n- /omniview or /ov opens OmniView, /ov help opens the help."}},
}

local function names(text) return (text:gsub("{([A-Z][A-Z0-9_]+)}",function(key) return T(key) end)) end
H.names=names
function H.topic(id)
    for _,t in ipairs(H.TOPICS) do if t.id==id then return t end end
end
function H.title(topic) return names(topic[lang()][1]) end
-- The text with everything filled in: names of buttons, questions, what is switched off, the Windows notice.
function H.body(topic)
    local text=names(topic[lang()][2])
    local A,C=ns.UI.AIHelp,ns.UI.CompanionNote
    if A then
        text=text:gsub("%%QUESTIONS%%",function() return A.questionText() end):gsub("%%LOGQUESTIONS%%",function() return A.logText() end):gsub("%%MISSING%%",function() return A.missingText() end)
    end
    text=text:gsub("%%WINDOWS%%",function() return C.offer() and "! "..C.text():gsub("\n","\n! ") or "" end)
    return text
end
local MARKS={["#"]="head",["-"]="point",[">"]="ask",["!"]="note",["="]="way",["+"]="link"}
function H.parse(text)
    local out={}
    for line in (text.."\n"):gmatch("(.-)\n") do
        local mark,rest=line:match("^([#%->!=+]) (.*)$")
        local number,step=line:match("^(%d+)%. (.*)$")
        local kind=mark and MARKS[mark]
        if kind=="way" then
            local id,title,body,example=rest:match("^(.-) | (.-) | (.-) | (.*)$")
            out[#out+1]={kind="way",id=id,title=title,text=body,example=example}
        elseif kind=="link" then
            local id,label=rest:match("^(.-) | (.*)$")
            out[#out+1]={kind="link",id=id,text=label}
        elseif kind=="note" and out[#out] and out[#out].kind=="note" then out[#out].text=out[#out].text.."\n"..rest
        elseif kind then out[#out+1]={kind=kind,text=rest}
        elseif number then out[#out+1]={kind="step",n=number,text=step}
        elseif line:find("%S") then out[#out+1]={kind="text",text=line} end
    end
    return out
end

local function pageName(id)
    local page=S.pages[id]
    return page and T(page.label) or id
end
local function height(fs,fallback)
    local h=fs.GetStringHeight and tonumber(fs:GetStringHeight())
    return h and h>0 and math.ceil(h) or fallback
end

-- Drawing: one pool of rows per kind; a row is reused for the next topic
local DRAW={}
local function words(parent,template,color)
    local fs=ns.Theme.CreateText(parent,template,color)
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(true) end
    if fs.SetSpacing then fs:SetSpacing(2) end
    return fs
end
local function put(fs,x,y,w) fs:ClearAllPoints(); fs:SetPoint("TOPLEFT",x,-y); fs:SetWidth(math.max(40,w)) end
local function box(parent,fill,edge)
    local f=CreateFrame("Frame",nil,parent,ns.Theme.BACKDROP_TEMPLATE)
    ns.Theme.ApplySoftBackdrop(f,fill,edge)
    return f
end
DRAW.text={make=function(p) return {text=words(p,"GameFontHighlight","text")} end,
    draw=function(r,b,w) r.text:SetText(b.text); put(r.text,0,0,w); return height(r.text,16)+10 end}
DRAW.head={make=function(p) return {text=words(p,"GameFontNormal","accent")} end,
    draw=function(r,b,w) r.text:SetText(b.text); put(r.text,0,8,w); return height(r.text,16)+16 end}
DRAW.step={make=function(p)
        local r={badge=box(p,"accentDim","accent"),text=words(p,"GameFontHighlight","text")}
        r.badge:SetSize(24,24); r.badge:SetPoint("TOPLEFT",0,0)
        r.number=ns.Theme.CreateText(r.badge,"GameFontNormal","accent"); r.number:SetPoint("CENTER",0,0)
        return r
    end,
    draw=function(r,b,w) r.number:SetText(b.n); r.text:SetText(b.text); put(r.text,34,4,w-34); return math.max(24,height(r.text,16)+6)+8 end}
DRAW.point={make=function(p)
        local r={dot=p:CreateTexture(nil,"ARTWORK"),text=words(p,"GameFontHighlight","text")}
        r.dot:SetSize(5,5); r.dot:SetPoint("TOPLEFT",6,-6); r.dot:SetColorTexture(ns.Theme.Color("accent"))
        return r
    end,
    draw=function(r,b,w) r.text:SetText(b.text); put(r.text,20,0,w-20); return height(r.text,16)+8 end}
DRAW.ask={button=true,tip="TIP_HELP_EXAMPLE",make=function(p)
        local r={bar=p:CreateTexture(nil,"ARTWORK"),text=words(p,"GameFontHighlight","text")}
        r.bar:SetWidth(3); r.bar:SetPoint("TOPLEFT",0,0); r.bar:SetPoint("BOTTOMLEFT",0,6)
        r.bar:SetColorTexture(ns.Theme.Color("accent"))
        return r
    end,
    draw=function(r,b,w) r.text:SetText(b.text); put(r.text,14,3,w-14); return height(r.text,16)+12 end,
    click=function(b) if ns.UI.CopyWindow then ns.UI.CopyWindow:ShowText(b.text,T("HELP_EXAMPLE")) end end}
DRAW.note={make=function(p)
        local r={box=box(p,"dark","border")}
        r.box:SetAllPoints()
        r.icon=r.box:CreateTexture(nil,"ARTWORK"); r.icon:SetTexture("Interface\\FriendsFrame\\InformationIcon"); r.icon:SetSize(16,16); r.icon:SetPoint("TOPLEFT",10,-9)
        r.text=words(r.box,"GameFontHighlightSmall","text")
        return r
    end,
    draw=function(r,b,w) r.text:SetText(b.text); put(r.text,34,10,w-46); local h=height(r.text,14)+20; return h+10,h end}
DRAW.way={make=function(p)
        local r={box=box(p,"panel","accent")}
        r.box:SetAllPoints()
        r.title=words(r.box,"GameFontNormalLarge","accent"); r.text=words(r.box,"GameFontHighlight","text"); r.example=words(r.box,"GameFontHighlightSmall","muted")
        r.go=ns.Theme.CreateButton(r.box,T("HELP_SHOW"),130,26,"primary",function() H.Select(r.view,r.id) end)
        ns.Theme.SetTip(r.go,T("TIP_HELP_SHOW"))
        return r
    end,
    draw=function(r,b,w,view)
        r.view,r.id=view,b.id
        local tw=w-28-146
        r.title:SetText(b.title); put(r.title,14,11,tw)
        local y=11+height(r.title,18)+5
        r.text:SetText(b.text); put(r.text,14,y,tw); y=y+height(r.text,28)+5
        r.example:SetText(b.example); put(r.example,14,y,tw); y=y+height(r.example,14)+12
        r.go:ClearAllPoints(); r.go:SetPoint("RIGHT",-14,0)
        return y+8,y
    end}
DRAW.link={button=true,tip="TIP_HELP_SHOW",make=function(p)
        local r={arrow=words(p,"GameFontNormal","accent"),text=words(p,"GameFontHighlight","accent")}
        r.arrow:SetText("›"); r.arrow:SetPoint("TOPLEFT",4,-3)
        return r
    end,
    draw=function(r,b,w) r.text:SetText(b.text); put(r.text,20,3,w-20); return height(r.text,16)+9 end,
    click=function(b,view) H.Select(view,b.id) end}
H.DRAW=DRAW

local function innerWidth(view) return math.max((tonumber(view.scroll:GetWidth()) or 0)-12,220) end
function H.Draw(view)
    local width=innerWidth(view)
    view.drawn=width
    for _,pool in pairs(view.pools) do for _,row in ipairs(pool) do row.frame:Hide() end end
    local y,used=0,{}
    view.rows={}
    for _,b in ipairs(H.parse(H.body(H.topic(view.topic)))) do
        local how=DRAW[b.kind]
        local pool=view.pools[b.kind] or {}
        view.pools[b.kind]=pool
        used[b.kind]=(used[b.kind] or 0)+1
        local row=pool[used[b.kind]]
        if not row then
            row={frame=CreateFrame(how.button and "Button" or "Frame",nil,view.inner)}
            row.parts=how.make(row.frame)
            if how.button then
                row.frame:SetScript("OnClick",function() how.click(row.block,view) end)
                ns.Theme.SetTip(row.frame,T(how.tip))
            end
            pool[used[b.kind]]=row
        end
        row.block=b
        view.rows[#view.rows+1]=row
        local step,own=how.draw(row.parts,b,width,view)
        row.frame:ClearAllPoints(); row.frame:SetPoint("TOPLEFT",0,-y); row.frame:SetSize(width,own or step)
        row.frame:Show()
        y=y+step
    end
    view.inner:SetSize(width,math.max(y+10,1))
    if view.scroll.UpdateScrollChildRect then view.scroll:UpdateScrollChildRect() end
end

-- What the buttons below a topic do
local ACTS={
    guide={"HELP_OPEN_GUIDE",function() S.OpenAIGuide() end},
    lessons={"HELP_LESSONS",function() ns.UI.Lessons.Open() end},
    tour={"TOUR_START",function() ns.UI.Tour.Start() end},
    prompts={"HELP_PROMPTS",function(view) if ns.UI.CopyWindow then ns.UI.CopyWindow:ShowText(ns.UI.AIHelp.prompt(view.topic),T("HELP_PROMPTS")) end end},
    link={"HELP_LINK",function() ns.UI.CompanionNote.Show() end},
}
function H.acts(topic)
    local out={}
    for _,id in ipairs(topic.acts or {}) do out[#out+1]=id end
    if topic.link and ns.UI.CompanionNote.offer() then out[#out+1]="link" end
    if topic.page and S.pages[topic.page] then out[#out+1]="page" end
    return out
end

function H.Select(view,id)
    local topic=H.topic(id) or H.TOPICS[1]
    view.topic=topic.id
    OmniViewDB.ui=type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
    OmniViewDB.ui.helpTopic=topic.id
    for _,b in ipairs(view.buttons) do b:SetActive(b.id==topic.id) end
    view.title:SetText(H.title(topic))
    local acts=H.acts(topic)
    for i,b in ipairs(view.acts) do
        b.act=acts[i] or false
        if b.act then
            b:SetLabel(b.act=="page" and T("HELP_OPEN",pageName(topic.page)) or T(ACTS[b.act][1]))
            b:Show()
        else b:Hide() end
    end
    H.Draw(view)
    view.scroll:SetVerticalScroll(0)
end

local function build(view)
    local Theme=ns.Theme
    view.buttons,view.pools,view.acts={},{},{}
    local scroll=CreateFrame("ScrollFrame",nil,view,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",0,-4); scroll:SetPoint("BOTTOMLEFT",0,0); scroll:SetWidth(222)
    local list=CreateFrame("Frame",nil,scroll)
    list:SetSize(220,10); scroll:SetScrollChild(list)
    view.list=scroll
    local y=0
    for _,group in ipairs(H.GROUPS) do
        local head=Theme.CreateText(list,"GameFontNormalSmall",group=="ai" and "accent" or "muted")
        head:SetPoint("TOPLEFT",4,-y-(y>0 and 10 or 0)); head:SetText(T("HELP_SEC_"..group))
        y=y+18+(y>0 and 10 or 0)
        for _,topic in ipairs(H.TOPICS) do
            if topic.group==group then
                local b=S.Chip(list,topic.id=="home" and T("HELP_HOME") or H.title(topic),function() H.Select(view,topic.id) end,218)
                b.id=topic.id
                Theme.SetTip(b,T("TIP_HELP_TOPIC"))
                b:SetPoint("TOPLEFT",0,-y)
                y=y+26
                view.buttons[#view.buttons+1]=b
            end
        end
    end
    list:SetHeight(y)
    local card=Theme.CreateCard(view)
    card:SetPoint("TOPLEFT",252,-4); card:SetPoint("BOTTOMRIGHT",0,0)
    view.card=card
    view.title=Theme.CreateText(card,"GameFontNormalLarge","text")
    view.title:SetPoint("TOPLEFT",18,-14); view.title:SetPoint("RIGHT",-18,0); view.title:SetJustifyH("LEFT")
    view.scroll=CreateFrame("ScrollFrame",nil,card,"UIPanelScrollFrameTemplate")
    view.scroll:SetPoint("TOPLEFT",18,-46); view.scroll:SetPoint("BOTTOMRIGHT",-32,50)
    view.inner=CreateFrame("Frame",nil,view.scroll)
    view.inner:SetSize(1,1); view.scroll:SetScrollChild(view.inner)
    view.scroll:SetScript("OnSizeChanged",function()
        if view.topic and view.drawn~=innerWidth(view) then H.Draw(view) end
    end)
    for i=1,3 do
        local b
        b=Theme.CreateButton(card,"",190,26,i==1 and "primary" or "default",function()
            if b.act=="page" then S.Select(H.topic(view.topic).page)
            elseif b.act then ACTS[b.act][2](view) end
        end)
        b:SetPoint("BOTTOMLEFT",14+(i-1)*198,12); b:Hide()
        view.acts[i]=b
    end
end
local function refresh(view)
    local ui=type(OmniViewDB)=="table" and type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
    H.Select(view,view.topic or ui.helpTopic)
end
S.RegisterPage("help","NAV_HELP",build,refresh)
