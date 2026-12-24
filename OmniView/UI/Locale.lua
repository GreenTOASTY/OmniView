local _,ns=...
-- P6.4 Texts of the new OmniView window in German and English. Language: OmniViewDB.ui.lang
-- ("auto", "de", "en"); "auto" follows the game client.
local L={}
ns.Locale=L

L.TEXT={
    de={
        TITLE="OmniView",SUBTITLE="Deine Spielhistorie, lokal und unter deiner Kontrolle",
        LAUNCH_TIP="Klicken: OmniView öffnen oder schließen. Ziehen: Knopf verschieben.",
        LAUNCH_USAGE="Befehle: /ov (öffnen), /ov help, /ov report <Text>, /ov journal, /ov pack on|off, /ov combatlog, /ov button (Minimap-Knopf ein/aus)",
        NAV_OVERVIEW="Übersicht",NAV_RECORDING="Aufzeichnung",NAV_EXPORT="KI-Export",NAV_STORAGE="Speicher",
        LANGUAGE="Sprache: %s",LANG_auto="Automatisch",LANG_de="Deutsch",LANG_en="English",
        OV_BUILD_COMPATIBILITY="WoW wurde aktualisiert (Build %s). OmniView zeichnet weiter alles auf, was das Spiel hergibt, und prüft gerade, ob etwas weggefallen ist.",
        HEALTH_TOLD="%d Abfragen oder Ereignisse funktionieren seit dem Update nicht mehr. Alles andere wird weiter aufgezeichnet. Einzelheiten: OmniView, Seite Aufzeichnung.",
        HEALTH_TOLD_OK="Nach dem Update funktionieren weiterhin alle Abfragen und Ereignisse.",
        HEALTH_BUTTON="(!) %d Ausfälle ansehen",HEALTH_TITLE="Was seit dem Update nicht mehr geht",
        TIP_HEALTH="Zeigt, welche Abfragen und Ereignisse das Spiel nicht mehr hergibt und welche Daten deshalb fehlen. Alles andere wird normal aufgezeichnet.",
        HEALTH_HEAD="WoW-Build %s: %d Abfragen oder Ereignisse funktionieren nicht mehr, vermutlich durch ein Update. Alles andere zeichnet OmniView weiter auf.",
        HEALTH_HEAD_ERRORS="WoW-Build %s: Bei %d Ereignissen gab es einen Fehler beim Aufzeichnen.",
        HEALTH_LOST="Kann nicht mehr aufgezeichnet werden, vermutlich durch ein Update.",
        HEALTH_PART="Wird aufgezeichnet, aber vermutlich durch ein Update nicht mehr vollständig.",
        HEALTH_ERROR="Fehler beim Aufzeichnen. Einzelne Einträge können fehlen.",
        HEALTH_events="Ereignisse, die es nicht mehr gibt (%d): %s",HEALTH_calls="Abfragen, die es nicht mehr gibt (%d): %s",
        HEALTH_failing="Abfragen, die nur noch Fehler melden (%d): %s",HEALTH_queries="Zusatzabfragen ohne Antwort (%d): %s",
        HEALTH_errors="Fehler bei (%d): %s",REC_FILTER_PROBLEM="Mit Ausrufezeichen",
        OV_JOURNAL="Journal",OV_STATUS="Status: %s",OV_EVENTS="%s Ereignisse gespeichert, davon %s archiviert",
        OV_TODAY="Heute: %s Ereignisse, ca. %s, %s gespielt",OV_RECORDING="Aufzeichnung",
        OV_ALL_ON="Alle Datentypen werden aufgezeichnet.",OV_SOME_OFF="%d von %d abschaltbaren Datentypen sind aus.",
        OV_GLOBAL_OFF="Die Aufzeichnung ist ausgeschaltet. Nur technisch notwendige Daten werden geschrieben.",
        OV_ADJUST="Aufzeichnung anpassen",OV_EXPORT="KI-Export öffnen",OV_STORAGE="Speicher ansehen",
        REC_ACTIVE="Aufzeichnung aktiv",REC_ALL_ON="Alles einschalten",REC_ALL_ON_N="Alles einschalten (%d aus)",TIP_REC_ALL_ON="Schaltet jede Datenart und jeden Chatkanal wieder ein. Wie oft deine Position gespeichert wird und die Einstellung für Hauptstädte bleiben, wie sie sind.",REC_SEARCH="Suchen, z. B. Gold, Beute, Position …",
        REC_EXPAND="Alles aufklappen",REC_COLLAPSE="Alles zuklappen",
        REC_HINT="Am Anfang ist alles an. Änderungen gelten sofort für neue Daten. Bereits gespeicherte Daten bleiben erhalten.",
        REC_ALSO_OFF="Ebenfalls aus, weil abhängig: %s",REC_NO_HITS="Keine Treffer.",
        REC_LAST30="%s · 30 Tage",REC_CLASS="Klasse %d",REC_SORT="Sortierung: %s",
        REC_SORT_standard="Standard",REC_SORT_class="Speicherklasse",REC_SORT_used="Belegung",REC_SORT_name="Name",
        REC_MIN="Zeigen: %s",REC_MIN_all="alle Klassen",REC_MIN_n="Klasse ≥ %d",REC_MIN_5="nur Klasse 5",
        REC_LOOT_NOTE="„Beute und Würfeln“ ist aus. Welcher Gegenstand geplündert wird, zeichnet weiter die „Itemaktion“ unter „Benutzen und Herstellen“ auf; schalte sie dort aus, wenn du auch das nicht willst (dann fehlen auch Herstellen und Benutzen).",
        REC_VIEW="Ansicht: %s",REC_VIEW_TREE="Kategorien",REC_VIEW_TABLE="Tabelle",REC_COL_NAME="Datentyp",
        REC_COL_STATE="An",REC_COL_USED="Belegt (30 Tage)",REC_COL_CLASS="Klasse",REC_COL_CATEGORY="Kategorie",REC_COL_COMPONENTS="Komponenten",
        REC_COL_ACTIONS="Linksklick sortiert. Rechtsklick öffnet den Filter.",
        REC_FILTER_CLEAR="Filter aufheben",REC_FILTER_on="Eingeschaltet",REC_FILTER_off="Ausgeschaltet",
        REC_FILTER_locked="Technisch notwendig",REC_FILTER_PRESENT="Mit Wert",REC_FILTER_ABSENT="Ohne Wert",
        REC_USED_BY="Benutzt von %d Komponente(n)",REC_USED_TYPES="%d Typ(en) benutzt",
        REC_USED_OFF="Achtung: Diese Komponenten bekommen dafür keine neuen Daten mehr: %s",
        TIP_COMPONENTS="Benutzt von deinen Komponenten: %s",
        REC_CHAT="Chat: %s",REC_CHAT_ALL="alle Kanäle",REC_CHAT_SOME="%d aus",REC_CHAT_ON="Alle einschalten",REC_CHAT_OFF="Alle ausschalten",REC_CHAT_HINT="Chat wird nur auf deinem Rechner gespeichert. Wähle hier, welche Kanäle aufgezeichnet werden; Battle.net-Nachrichten nie. Neue Kanäle sind an, bis du sie ausschaltest.",REC_CHAT_CHANNEL="Kanal: %s",REC_CHAT_say="Sagen",REC_CHAT_yell="Schreien",REC_CHAT_emote="Emotes",REC_CHAT_whisper="Flüstern (ein und aus)",REC_CHAT_party="Gruppe",REC_CHAT_raid="Schlachtzug und Warnungen",REC_CHAT_instance="Instanz",REC_CHAT_battleground="Schlachtfeld",REC_CHAT_guild="Gilde",REC_CHAT_officer="Offiziere",REC_CHAT_system="Abwesend, Nicht stören, Kanalhinweise",
        LANG_SWITCH="Sprache: Deutsch. Klick wechselt zu Englisch.",
        -- R4-69: explanations after a moment of hovering
        TIP_MENU_EDIT="Öffnet den Gestaltungsmodus dieser Karte: Teile verschieben und skalieren, Texte, Pfeile und Formen hinzufügen. Dort führt „Daten …“ zu Datenquelle und Einstellungen.",
        TIP_MENU_EXPORT="Zeigt diese Karte als Text, den du kopieren und anderen geben oder später wieder importieren kannst.",
        TIP_MENU_SHARE="Setzt einen anklickbaren Link auf diese Karte in deinen Chat oder kopiert sie als Text.",TIP_WS_SEND="Setzt einen anklickbaren Link auf diesen Workspace in deinen Chat oder kopiert ihn als Text: ganz, ohne Anordnung, nur Farben oder nur Anordnung.",
        TIP_CREATE_CARD_MENU="Speichert diese Karte samt Gestaltung als eigene Komponente in der Bibliothek, damit du sie wiederverwenden kannst.",
        TIP_MENU_FILTER="Filter nur für diese Karte, zusätzlich zu den Filtern des Workspace (z. B. nur ein Gebiet oder ein Charakter).",
        TIP_HUD_ADD="Zeigt die Karte auch auf dem Bildschirm im Spiel (HUD), unabhängig vom OmniView-Fenster.",
        TIP_MAP_SOURCE_OPEN="Zeigt Gebiete mit den Karten des Add-ons OpenMap: vollständig aufgedeckt und schärfer beim Zoomen. Gilt für alle Karten in OmniView.",
        TIP_MAP_SOURCE_GAME="Zeigt wieder die Karten des Spiels statt der von OpenMap. Gilt für alle Karten in OmniView.",
        TIP_MAP_FIT="Wechselt zwischen „ganze Karte zeigen“ und „Karte füllt das Element“ (dann wird am Rand abgeschnitten).",
        MAP_CUT_WAIT="Zum Ausschneiden muss die Kartengrafik sichtbar sein.",
        TIP_PARTS_ADD_VALUE="Setzt eine weitere Zahl mit Namen auf dieses Element, zum Beispiel das Gold auf einen Kartenausschnitt.",
        TIP_TURN_RESET="Stellt das gedrehte Element wieder aufrecht.",
        TIP_MAP_AREA="Klicke auf ein erkundetes Gebiet, etwa ein Tal oder eine Stadt. OmniView liest seinen Umriss aus dem Spiel und macht daraus ein eigenes Element mit dem Namen des Gebiets.",
        TIP_MAP_CELLS="Wie fein die Karte für die Farben geteilt wird. Mehr Felder zeigen genauer, wo etwas war; die Summe bleibt gleich.",
        TIP_MAP_SHOW="Blendet einzelne Ebenen ein oder aus. Es wird nichts gelöscht.",
        TIP_MAP_CUT="Zeichne mit gedrückter Maustaste einen Umriss auf die Karte. Der Ausschnitt wird ein eigenes Element neben der Karte.",
        TIP_ROUTE_MENU="Zeigt deine Wege auf dieser Karte als Linie und lässt dich wählen, welcher Zeitraum gezeigt wird.",
        TIP_LAYER_MENU="Eigene Ebene mit Pins, Linien und Pfeilen auf der Karte, z. B. für Farmrouten.",
        TIP_PARTS_DATA="Datenquelle, Zeitraum und Einstellungen der Karte (der Editor).",
        TIP_PARTS_CONTENTS="Hintergrund, Formen und Subelemente dieser freien Fläche bearbeiten.",
        TIP_PARTS_ELEMENTS="Ausgeblendete Teile wieder zeigen, Farben der Karte und Hintergrund-Deckkraft.",
        TIP_PARTS_SHAPE="Form des Kartenumrisses, z. B. Kreis oder Raute.",
        TIP_PARTS_DONE="Beendet nur die Bearbeitung dieses Elements. Verschieben kannst du weiterhin alles. Ein Linksklick auf eine freie Fläche macht dasselbe.",
        TIP_PARTS_HISTORY="Der Hinweis erscheint, wenn eine Karte ältere Daten aus dem Verlauf braucht, die erst geladen werden müssen.",
        TIP_OPT_LANG="Sprache der Oberfläche: Automatisch (wie das Spiel), Deutsch oder Englisch.",
        TIP_OPT_HISTORY="Blendet den Hinweis aus, dass ältere Daten erst aus dem Verlauf geladen werden.",
        TIP_OPT_AITIP="Blendet den Hinweis „Komponenten mit KI bauen“ oben in der Bibliothek aus oder ein.",
        TIP_B_NAME="Der Titel, der oben auf der Karte steht. Leer lassen für den Standardnamen.",
        TIP_B_PERIOD_B_RANGE_WS="Die Karte nimmt den Zeitraum, der oben für den ganzen Workspace eingestellt ist.",
        TIP_B_PERIOD_RANGE_SESSION="Nur die aktuelle Spielsitzung seit dem Login.",
        TIP_B_PERIOD_RANGE_TODAY="Alles von heute ab Mitternacht.",
        TIP_B_PERIOD_RANGE_WEEK="Die letzten 7 Tage.",
        TIP_B_PERIOD_RANGE_RESET="Seit das Spiel zuletzt seinen neuen Tag begonnen hat. Danach zählen tägliche Bosse und Quests neu.",
        TIP_B_PERIOD_RANGE_WEEKRESET="Seit dem letzten wöchentlichen Reset des Spiels.",
        TIP_B_PERIOD_RANGE_ALL="Alles, was OmniView je aufgezeichnet hat, auch der ausgelagerte Verlauf.",
        TIP_B_SCOPE_B_RANGE_WS="Die Karte nimmt die Charakterwahl des Workspace.",
        TIP_B_SCOPE_SCOPE_CHAR="Nur der Charakter, mit dem du gerade spielst.",
        TIP_B_SCOPE_SCOPE_ALL="Alle deine Charaktere zusammen.",
        TIP_B_CUSTOM="Eigenen Zeitraum mit Anfang und Ende wählen, z. B. gestern 20 bis 22 Uhr.",
        TIP_B_SAVE="Übernimmt Titel, Zeitraum und Charakterwahl für diese Karte.",
        TIP_REC_COL_STATE="Ob dieser Datentyp aufgezeichnet wird. Klick auf das Kästchen schaltet ihn an oder aus; Klick auf die Überschrift sortiert.",
        TIP_REC_COL_USED="Wie viel Platz dieser Datentyp in den letzten 30 Tagen in der Spieldatei belegt hat.",
        TIP_REC_COL_CLASS="Speicherklasse 1 bis 5: wie viel Platz der Datentyp pro Stunde braucht. 1 = sehr wenig, 5 = sehr viel.",
        TIP_REC_COL_CATEGORY="Zu welchem Bereich der Datentyp gehört, z. B. Kampf, Beute oder Chat.",
        TIP_REC_COL_COMPONENTS="Wie viele deiner Anzeigen diesen Datentyp nutzen. Schaltest du ihn ab, fehlen ihnen Daten.",
        TIP_REC_ACTIVE="Schaltet die ganze Aufzeichnung an oder aus. Technisch nötige Daten bleiben immer an.",
        TIP_REC_MOVE="Wie oft deine Position gespeichert wird. Häufiger heißt genauere Wege, aber mehr Speicher.",
        TIP_REC_CHAT="Welche Chat-Gruppen und Kanäle aufgezeichnet werden. Abgeschaltete Kanäle tauchen im Export als „nicht aufgezeichnet“ auf.",
        REC_EXP_ON="Experimentiermodus einschalten …",REC_EXP_OFF="Experimentiermodus ausschalten",
        REC_EXP_NO_GUARD="Der Experimentiermodus braucht den OmniView Companion. Er liest nach einem Absturz den Bericht des Spiels und sorgt dafür, dass dieselbe Abfrage kein zweites Mal abstürzt. Companion starten, Spiel neu laden, dann erneut versuchen.",
        REC_EXP_ON_HINT="Experimentiermodus an: OmniView fragt zusätzlich %d noch ungeprüfte Abfragen. Was Daten liefert und nicht abstürzt, kommt geprüft in die nächste Version.",
        REC_EXP_OFF_HINT="Experimentiermodus aus: nur geprüfte Abfragen.",
        EXP_ASK="OmniView: Experimentiermodus\n\nNur für die Entwicklung. OmniView fragt dann auch Abfragen, die noch niemand geprüft hat. Das kann das Spiel abstürzen lassen.\n\nDer Companion merkt sich jeden Absturz, dieselbe Abfrage wird danach nie wieder gefragt.\n\nEinschalten?",
        EXP_YES="Einschalten",EXP_NO="Abbrechen",
        Q_CITY="In Hauptstädten",Q_FIELD="Überall sonst",
        REC_MORE="Mehr …",REC_PRECISION="Genauigkeit je Thema (Speicher)",
        TIP_REC_MORE="Wie genau jedes Thema aufgezeichnet wird, stellst du auf der Seite „Speicher“ ein: Thema anklicken, dann klappt es auf.",
        Q_players="Andere Spieler in der Nähe",Q_players_T="Wer wann wo zu sehen war, mit Klasse, Stufe und Gilde. Ohne: keine Begegnungen und kein „Spieler getroffen“ über Namensplaketten.",
        Q_creatures="Kreaturen in der Nähe",Q_creatures_T="Art, Stufe und Fundort jeder gesehenen Kreatur. Ohne: nur Kreaturen, die du anvisierst oder besiegst.",
        Q_mouseover="Unter der Maus",Q_mouseover_T="Dasselbe für alles, worüber du mit der Maus fährst. Ohne: nur, was du anvisierst oder was eine Namensplakette zeigt.",
        Q_events="Meldungen zu Namensplaketten",Q_events_T="Leben, Kraft und Stärkungszauber fremder Figuren als Rohdaten. Ohne: rückwirkende Auswertungen dazu fehlen.",
        Q_deaths="Tode in der Nähe",Q_deaths_T="Kreaturen, die neben dir sterben. Ohne: In Dungeons und Schlachtzügen fehlen Kills, die nicht dein Ziel waren.",
        REC_MOVE="Bewegung: %s",REC_MOVE_10000="alle 10 Sekunden",REC_MOVE_1000="1 je Sekunde",REC_MOVE_200="5 je Sekunde",
        REC_MOVE_100="10 je Sekunde (Standard)",REC_MOVE_0="jedes Bild (so oft wie möglich)",
        REC_MOVE_HINT="Bewegungsproben (Position, Blickrichtung, Sprünge, Fliegen, Schwimmen …) belegen den meisten Speicher. Seltener = weniger Speicher, aber gröbere Wege. Mehr als die Bildrate geht nicht.",
        REC_MIN_HINT="Filter aktiv: Ein Haken an einer Kategorie schaltet weiterhin alle Datentypen dieser Kategorie, auch ausgeblendete.",
        TIP_CLASS="Speicherklasse %d von 5: etwa %s je Spielstunde (gemessen).",
        TIP_CLASS_MOVEMENT="Speicherklasse %d von 5: etwa %s je Spielstunde bei der gewählten Rate (geschätzt).",
        TIP_CLASS_GUESS="Speicherklasse %d von 5 (geschätzt, noch nicht gemessen).",
        TIP_ESSENTIAL="Technisch notwendig, immer an.",TIP_PERSONS="Enthält Namen anderer Spieler (nur lokal; Export optional pseudonymisiert).",
        TIP_TEXT="Enthält Spiel- oder Systemtext, nie Spielerchat.",TIP_VOLUME="Hohes Datenvolumen.",
        TIP_REQUIRES="Braucht: %s",TIP_DEPENDENTS="Wird gebraucht von: %s",TIP_REASON_requires="Aus, weil %s aus ist.",
        TIP_GUARD_ON="Läuft auch im Sparmodus weiter (Spieldatei zu mehr als 90 % belegt).",TIP_GUARD_OFF="Pausiert im Sparmodus (Spieldatei zu mehr als 90 % belegt).",
        SOON="Dieser Bereich folgt in Kürze.",
    },
    en={
        TITLE="OmniView",SUBTITLE="Your play history, local and under your control",
        LAUNCH_TIP="Click: open or close OmniView. Drag: move the button.",
        LAUNCH_USAGE="Commands: /ov (open), /ov help, /ov report <text>, /ov journal, /ov pack on|off, /ov combatlog, /ov button (minimap button on/off)",
        NAV_OVERVIEW="Overview",NAV_RECORDING="Recording",NAV_EXPORT="AI export",NAV_STORAGE="Storage",
        LANGUAGE="Language: %s",LANG_auto="Automatic",LANG_de="Deutsch",LANG_en="English",
        OV_BUILD_COMPATIBILITY="WoW was updated (build %s). OmniView keeps recording everything the game offers and is checking whether anything is gone.",
        HEALTH_TOLD="%d queries or events no longer work since the update. Everything else is still recorded. Details: OmniView, Recording page.",
        HEALTH_TOLD_OK="All queries and events still work after the update.",
        HEALTH_BUTTON="(!) View %d failures",HEALTH_TITLE="What no longer works since the update",
        TIP_HEALTH="Shows which queries and events the game no longer offers and which data is missing because of it. Everything else is recorded as usual.",
        HEALTH_HEAD="WoW build %s: %d queries or events no longer work, probably because of an update. OmniView keeps recording everything else.",
        HEALTH_HEAD_ERRORS="WoW build %s: recording failed for %d events.",
        HEALTH_LOST="Can no longer be recorded, probably because of an update.",
        HEALTH_PART="Still recorded, but probably no longer complete because of an update.",
        HEALTH_ERROR="Recording failed. Some entries may be missing.",
        HEALTH_events="Events that no longer exist (%d): %s",HEALTH_calls="Queries that no longer exist (%d): %s",
        HEALTH_failing="Queries that only return errors (%d): %s",HEALTH_queries="Background queries without an answer (%d): %s",
        HEALTH_errors="Errors at (%d): %s",REC_FILTER_PROBLEM="With exclamation mark",
        OV_JOURNAL="Journal",OV_STATUS="Status: %s",OV_EVENTS="%s events stored, %s of them archived",
        OV_TODAY="Today: %s events, about %s, %s played",OV_RECORDING="Recording",
        OV_ALL_ON="All data types are recorded.",OV_SOME_OFF="%d of %d switchable data types are off.",
        OV_GLOBAL_OFF="Recording is switched off. Only technically required data is written.",
        OV_ADJUST="Adjust recording",OV_EXPORT="Open AI export",OV_STORAGE="View storage",
        REC_ACTIVE="Recording on",REC_ALL_ON="Switch everything on",REC_ALL_ON_N="Switch everything on (%d off)",TIP_REC_ALL_ON="Switches every kind of data and every chat channel on again. How often your position is saved and the setting for capital cities stay as they are.",REC_SEARCH="Search, e.g. gold, loot, position …",
        REC_EXPAND="Expand all",REC_COLLAPSE="Collapse all",
        REC_HINT="Everything is on at first. Changes apply to new data at once. Data already stored is kept.",
        REC_ALSO_OFF="Also off, because dependent: %s",REC_NO_HITS="No matches.",
        REC_LAST30="%s · 30 days",REC_CLASS="Class %d",REC_SORT="Sort: %s",
        REC_SORT_standard="Default",REC_SORT_class="Storage class",REC_SORT_used="Usage",REC_SORT_name="Name",
        REC_MIN="Show: %s",REC_MIN_all="all classes",REC_MIN_n="class ≥ %d",REC_MIN_5="class 5 only",
        REC_LOOT_NOTE="\"Loot and rolls\" is off. Which item is looted is still recorded as \"Item action\" under \"Use and crafting\"; switch it off there if you do not want that either (crafting and use are then missing too).",
        REC_VIEW="View: %s",REC_VIEW_TREE="Categories",REC_VIEW_TABLE="Table",REC_COL_NAME="Data type",
        REC_COL_STATE="On",REC_COL_USED="Used (30 days)",REC_COL_CLASS="Class",REC_COL_CATEGORY="Category",REC_COL_COMPONENTS="Components",
        REC_COL_ACTIONS="Left-click sorts. Right-click opens the filter.",
        REC_FILTER_CLEAR="Clear filter",REC_FILTER_on="On",REC_FILTER_off="Off",
        REC_FILTER_locked="Technically required",REC_FILTER_PRESENT="Has a value",REC_FILTER_ABSENT="No value",
        REC_USED_BY="Used by %d component(s)",REC_USED_TYPES="%d type(s) in use",
        REC_USED_OFF="Attention: these components get no new data for it any more: %s",
        TIP_COMPONENTS="Used by your components: %s",
        REC_CHAT="Chat: %s",REC_CHAT_ALL="all channels",REC_CHAT_SOME="%d off",REC_CHAT_ON="Switch all on",REC_CHAT_OFF="Switch all off",REC_CHAT_HINT="Chat is stored on your computer only. Choose which channels are recorded; Battle.net messages never are. New channels are on until you switch them off.",REC_CHAT_CHANNEL="Channel: %s",REC_CHAT_say="Say",REC_CHAT_yell="Yell",REC_CHAT_emote="Emotes",REC_CHAT_whisper="Whispers (in and out)",REC_CHAT_party="Party",REC_CHAT_raid="Raid and warnings",REC_CHAT_instance="Instance",REC_CHAT_battleground="Battleground",REC_CHAT_guild="Guild",REC_CHAT_officer="Officers",REC_CHAT_system="Away, busy, channel notices",
        LANG_SWITCH="Language: English. Click switches to German.",
        TIP_MENU_EDIT="Opens the design mode of this card: move and resize parts, add texts, arrows and shapes. There \"Data …\" leads to data source and settings.",
        TIP_MENU_EXPORT="Shows this card as text you can copy, give to others or import again later.",
        TIP_MENU_SHARE="Puts a clickable link to this card into your chat or copies it as text.",TIP_WS_SEND="Puts a clickable link to this workspace into your chat or copies it as text: whole, without arrangement, colours only or arrangement only.",
        TIP_CREATE_CARD_MENU="Saves this card with its design as your own component in the library, to reuse it.",
        TIP_MENU_FILTER="Filters for this card only, on top of the workspace filters (e.g. one zone or one character).",
        TIP_HUD_ADD="Also shows the card on the game screen (HUD), independent of the OmniView window.",
        TIP_MAP_SOURCE_OPEN="Shows zones with the maps of the add-on OpenMap: fully revealed and sharper when zoomed. Applies to all maps in OmniView.",
        TIP_MAP_SOURCE_GAME="Shows the maps of the game again instead of OpenMap's. Applies to all maps in OmniView.",
        TIP_MAP_FIT="Switches between \"show whole map\" and \"map fills the element\" (then cut at the edge).",
        MAP_CUT_WAIT="Map artwork must be visible before cutting.",
        TIP_PARTS_ADD_VALUE="Puts a further number with its name on this element, for example the gold on a map cut.",
        TIP_TURN_RESET="Puts the turned element upright again.",
        TIP_MAP_AREA="Click an explored area, such as a valley or a city. OmniView reads its outline from the game and turns it into an element of its own with the name of the area.",
        TIP_MAP_CELLS="How finely the map is divided for the colours. More cells show more precisely where something happened; the total stays the same.",
        TIP_MAP_SHOW="Shows or hides single layers. Nothing is deleted.",
        TIP_MAP_CUT="Hold the mouse button and draw an outline on the map. The part becomes an element of its own next to the map.",
        TIP_ROUTE_MENU="Shows your paths on this map as a line and lets you choose the period shown.",
        TIP_LAYER_MENU="A layer of your own with pins, lines and arrows on the map, e.g. for farming routes.",
        TIP_PARTS_DATA="Data source, period and settings of the card (the editor).",
        TIP_PARTS_CONTENTS="Edit the background, shapes and parts of this free surface.",
        TIP_PARTS_ELEMENTS="Show hidden parts again, colours of the card and background opacity.",
        TIP_PARTS_SHAPE="Shape of the card outline, e.g. circle or diamond.",
        TIP_PARTS_DONE="Ends only the editing of this element. You can still move everything. A left click on free space does the same.",
        TIP_PARTS_HISTORY="The notice appears when a card needs older data from the history that has to be loaded first.",
        TIP_OPT_LANG="Language of the interface: automatic (like the game), German or English.",
        TIP_OPT_HISTORY="Hides the notice that older data is loaded from the history first.",
        TIP_OPT_AITIP="Hides or shows the \"build components with AI\" notice at the top of the library.",
        TIP_B_NAME="The title at the top of the card. Leave empty for the default name.",
        TIP_B_PERIOD_B_RANGE_WS="The card uses the period set above for the whole workspace.",
        TIP_B_PERIOD_RANGE_SESSION="Only the current game session since login.",
        TIP_B_PERIOD_RANGE_TODAY="Everything from today since midnight.",
        TIP_B_PERIOD_RANGE_WEEK="The last 7 days.",
        TIP_B_PERIOD_RANGE_RESET="Since the game last started its new day. Daily bosses and quests count anew from then on.",
        TIP_B_PERIOD_RANGE_WEEKRESET="Since the last weekly reset of the game.",
        TIP_B_PERIOD_RANGE_ALL="Everything OmniView ever recorded, including the moved-out history.",
        TIP_B_SCOPE_B_RANGE_WS="The card uses the character choice of the workspace.",
        TIP_B_SCOPE_SCOPE_CHAR="Only the character you are playing now.",
        TIP_B_SCOPE_SCOPE_ALL="All your characters together.",
        TIP_B_CUSTOM="Choose your own period with start and end, e.g. yesterday 8 to 10 pm.",
        TIP_B_SAVE="Applies title, period and character choice to this card.",
        TIP_REC_COL_STATE="Whether this data type is recorded. Click the box to switch it on or off; click the header to sort.",
        TIP_REC_COL_USED="How much room this data type took in the game file over the last 30 days.",
        TIP_REC_COL_CLASS="Storage class 1 to 5: how much room the data type needs per hour. 1 = very little, 5 = a lot.",
        TIP_REC_COL_CATEGORY="Which area the data type belongs to, e.g. combat, loot or chat.",
        TIP_REC_COL_COMPONENTS="How many of your displays use this data type. Switch it off and they lack data.",
        TIP_REC_ACTIVE="Switches the whole recording on or off. Technically necessary data always stays on.",
        TIP_REC_MOVE="How often your position is saved. More often means more exact paths but more storage.",
        TIP_REC_CHAT="Which chat groups and channels are recorded. Channels switched off appear in the export as \"not recorded\".",
        REC_EXP_ON="Turn on experiment mode …",REC_EXP_OFF="Turn off experiment mode",
        REC_EXP_NO_GUARD="Experiment mode needs the OmniView Companion. After a crash it reads the game's report so the same query never crashes a second time. Start the Companion, reload the game and try again.",
        REC_EXP_ON_HINT="Experiment mode on: OmniView also asks %d queries nobody has checked yet. What returns data without a crash goes into the next version, checked.",
        REC_EXP_OFF_HINT="Experiment mode off: checked queries only.",
        EXP_ASK="OmniView: experiment mode\n\nFor development only. OmniView then also asks queries nobody has checked yet. This can crash the game.\n\nThe Companion remembers every crash; that query is never asked again.\n\nTurn it on?",
        EXP_YES="Turn on",EXP_NO="Cancel",
        Q_CITY="In capital cities",Q_FIELD="Everywhere else",
        REC_MORE="More …",REC_PRECISION="Detail per topic (storage)",
        TIP_REC_MORE="How exactly each topic is recorded is set on the \"Storage\" page: click a topic and it unfolds.",
        Q_players="Other players nearby",Q_players_T="Who was visible when and where, with class, level and guild. Without: no encounters and no \"players met\" from nameplates.",
        Q_creatures="Creatures nearby",Q_creatures_T="Kind, level and place of every creature seen. Without: only creatures you target or defeat.",
        Q_mouseover="Under the mouse",Q_mouseover_T="The same for everything you move the mouse over. Without: only what you target or what a nameplate shows.",
        Q_events="Nameplate messages",Q_events_T="Health, power and auras of others as raw data. Without: later evaluations of them have no data.",
        Q_deaths="Deaths nearby",Q_deaths_T="Creatures that die next to you. Without: in dungeons and raids, kills that were not your target are missing.",
        REC_MOVE="Movement: %s",REC_MOVE_10000="every 10 seconds",REC_MOVE_1000="1 per second",REC_MOVE_200="5 per second",
        REC_MOVE_100="10 per second (default)",REC_MOVE_0="every frame (as often as possible)",
        REC_MOVE_HINT="Movement samples (position, facing, jumps, flying, swimming …) take the most storage. Less often = less storage, but coarser paths. More than the frame rate is not possible.",
        REC_MIN_HINT="Filter on: a tick on a category still switches every data type of that category, hidden ones included.",
        TIP_CLASS="Storage class %d of 5: about %s per hour of play (measured).",
        TIP_CLASS_MOVEMENT="Storage class %d of 5: about %s per hour of play at the selected rate (estimated).",
        TIP_CLASS_GUESS="Storage class %d of 5 (estimated, not measured yet).",
        TIP_ESSENTIAL="Technically required, always on.",TIP_PERSONS="Contains names of other players (local only; export optionally pseudonymized).",
        TIP_TEXT="Contains game or system text, never player chat.",TIP_VOLUME="High data volume.",
        TIP_REQUIRES="Requires: %s",TIP_DEPENDENTS="Required by: %s",TIP_REASON_requires="Off because %s is off.",
        TIP_GUARD_ON="Goes on in saving mode (game file more than 90 % full).",TIP_GUARD_OFF="Pauses in saving mode (game file more than 90 % full).",
        SOON="This section follows shortly.",
    },
}

function L.lang()
    local ui=type(OmniViewDB)=="table" and OmniViewDB.ui
    local choice=type(ui)=="table" and ui.lang or "auto"
    if choice=="de" or choice=="en" then return choice end
    local locale=type(GetLocale)=="function" and GetLocale() or "enUS"
    return locale=="deDE" and "de" or "en"
end
function L.choice()
    local ui=type(OmniViewDB)=="table" and OmniViewDB.ui
    return type(ui)=="table" and ui.lang or "auto"
end
function L.cycle()
    OmniViewDB=OmniViewDB or {}
    OmniViewDB.ui=type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
    local order={auto="de",de="en",en="auto"}
    OmniViewDB.ui.lang=order[L.choice()] or "auto"
end
-- R4-69: the explanation of a label key ("TIP_<key>"), nil where none is needed
function L.tip(key)
    if type(key)~="string" then return nil end
    local t=L.TEXT[L.lang()] or L.TEXT.en
    return t["TIP_"..key] or L.TEXT.en["TIP_"..key]
end
-- QA-092: explanation found by the label itself, so that menus and buttons whose label is put together at
-- run time are covered too. L.LABEL_TIPS[lang] = {[label]=text} holds labels that have no text key.
L.LABEL_TIPS={de={},en={}}
local function plainLabel(text)
    text=tostring(text):gsub("|T.-|t",""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    text=text:gsub("^•%s*",""):gsub("^[%s»+%-]+",""):gsub("%s*›%s*$",""):gsub("%s*…%s*$",""):gsub("^%s+",""):gsub("[%s:]+$","")
    return text
end
L.plainLabel=plainLabel
local labelIndex
function L.tipForLabel(label)
    if type(label)~="string" or label=="" then return nil end
    local lang=L.lang()
    if not labelIndex or labelIndex.lang~=lang then
        local t=L.TEXT[lang] or L.TEXT.en
        labelIndex={lang=lang,exact={},prefix={}}
        for k,v in pairs(t) do
            if type(v)=="string" and t["TIP_"..k] and not t["TIP_"..k]:find("%%[ds]") then
                local before=v:match("^(.-)%%[%d%.]*[ds]")
                if before then
                    before=plainLabel(before)
                    if #before>=3 then labelIndex.prefix[#labelIndex.prefix+1]={before,t["TIP_"..k]} end
                else labelIndex.exact[plainLabel(v)]=t["TIP_"..k] end
            end
        end
        for k,v in pairs(L.LABEL_TIPS[lang] or {}) do labelIndex.exact[k]=v end
        table.sort(labelIndex.prefix,function(a,b) return #a[1]>#b[1] end)
    end
    local plain=plainLabel(label)
    if plain=="" then plain=label:match("^%s*(.-)%s*$") end
    local tip=labelIndex.exact[plain] or (L.resolveTip and L.resolveTip(plain,lang,(label:gsub("|T.-|t",""):match("^%s*(.-)%s*$"))))
    if tip then return tip end
    local head=plain:match("^(.-):%s")
    if head and labelIndex.exact[head] then return labelIndex.exact[head] end
    for _,p in ipairs(labelIndex.prefix) do if plain:sub(1,#p[1])==p[1] then return p[2] end end
end
function L.get(key,...)
    local t=L.TEXT[L.lang()] or L.TEXT.en
    local s=t[key] or L.TEXT.en[key] or key
    if select("#",...)>0 then return string.format(s,...) end
    return s
end
-- Catalog label or description in the chosen language.
function L.label(entry) return L.lang()=="de" and entry.de or entry.en end
function L.description(entry) return L.lang()=="de" and entry.descDe or entry.descEn end

-- Number and size formatting.
function L.number(n)
    local s=tostring(math.floor((n or 0)+0.5))
    local sep=L.lang()=="de" and "." or ","
    local out=s:reverse():gsub("(%d%d%d)","%1"..sep):reverse()
    return (out:gsub("^%"..sep,""))
end
function L.bytes(b)
    b=b or 0
    local dec=L.lang()=="de" and "," or "."
    local function f(v,unit) return (string.format("%.1f",v):gsub("%.",dec)).." "..unit end
    if b>=1073741824 then return f(b/1073741824,"GB") end
    if b>=1048576 then return f(b/1048576,"MB") end
    if b>=1024 then return f(b/1024,"KB") end
    return math.floor(b).." B"
end
function L.duration(seconds)
    seconds=math.floor(seconds or 0)
    -- R4-316: a difference of two times may be below zero
    if seconds<=-60 then return "-"..L.duration(-seconds) end
    seconds=math.max(0,seconds)
    local h,m=math.floor(seconds/3600),math.floor(seconds%3600/60)
    if h>0 then return string.format("%d h %02d min",h,m) end
    return string.format("%d min",m)
end
