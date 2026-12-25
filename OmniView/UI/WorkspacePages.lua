local _,ns=...
-- Pages of the workspace frame: workspace (first data view from the query engine), HUD
-- (follows in M6) and options (colours, language, minimap button). The workspace tiles are plain
-- definitions (title, formula, format) so the component library (M3) can take them over unchanged.
local S=ns.UI.Standalone
local L=ns.Locale
local function T(key,...) return L.get(key,...) end

local TEXT={
    de={CAL_PROMPT="Wähle den ersten und letzten Tag.",CAL_SINGLE="Wähle einen Tag.",CAL_PREV_YEAR="Vorheriges Jahr",
        CAL_NEXT_YEAR="Nächstes Jahr",CAL_PREV_MONTH="Vorheriger Monat",CAL_NEXT_MONTH="Nächster Monat",
        CAL_today="Heute",CAL_yesterday="Gestern",CAL_week="Diese Woche",CAL_lastweek="Letzte Woche",
        CAL_month="Dieser Monat",CAL_lastmonth="Letzter Monat",CAL_TIME="Uhrzeit und Datum bei Bedarf anpassen",
        NAV_WORKSPACE="Workspace",NAV_HUD="HUD",NAV_OPTIONS="Optionen",WS_DEFAULT="Übersicht",WS_NUMBER="Workspace %d",
        WS_RENAME="Workspace umbenennen",WS_REMOVE="Entfernen",CANCEL="Abbrechen",
        ORB_MAIN="Hauptfarbe: Hintergrund, Flächen und Linien",ORB_ACCENT="Akzentfarbe: Auswahl, Aktionen und Hervorhebungen",
        REC_OFF="Aufzeichnung aus",
        RANGE_SESSION="Sitzung",RANGE_HOUR="Letzte Stunde",RANGE_MINUTES="Letzte %d Min.",RANGE_HOURS="Letzte %d Std.",RANGE_DAYS="Letzte %d Tage",RANGE_TODAY="Heute",RANGE_RESET="Seit täglichem Reset",RANGE_WEEKRESET="Seit wöchentlichem Reset",RANGE_WEEK="7 Tage",RANGE_ALL="Alles",RANGE_CUSTOM="Eigener Zeitraum",
        RANGE_APPLY="Zeitraum anwenden",
        SCOPE_CHAR="Dieser Charakter",SCOPE_ALL="Alle Charaktere",SCOPE_RECORDED="Aufgezeichnete Charaktere",SCOPE_UNAVAILABLE="Charakter nicht verfügbar",
        LINE_DISPLAY="Zeitreihe darstellen",LINE_GROUPED="Gruppierte Werte",LINE_RAW="Einzelne Messpunkte",LINE_SMOOTH="Gleitender Mittelwert (3 Gruppen)",LINE_RAW_LIMIT="Die letzten %d Punkte · für frühere Punkte Zeitraum eingrenzen",
        K_KILLS="Kills",K_NET="Netto-Gold",K_GOLD_H="Gold pro Stunde",K_XP_H="Erfahrung pro Stunde",K_ACTIVE="Aktive Spielzeit",
        K_INCOME="Einnahmen",K_TOP_MOBS="Häufigste Gegner",K_MONEY_BY="Gold nach Anlass",
        C_INDEXING="Daten werden gelesen … %d %%",
        HISTORY_TITLE="Historische Daten fehlen in dieser Ansicht",
        HISTORY_TOOLTIP="Das Ergebnis kann unvollständig sein, weil frühere Daten im Archiv liegen. Aktiviere bzw. lade OmniView_History, damit die Oberfläche sie verwenden kann.",
        HISTORY_LIMITED="Im Spiel ist der Verlauf ab dem %s geladen. Frühere Ereignisse fehlen in diesem Ergebnis, sind aber im Archiv gesichert. Auf der Seite „Speicher“ kannst du mehr Verlauf laden.",
        HISTORY_SHOW="Historienhinweise anzeigen",HISTORY_HIDE="Historienhinweise ausblenden",
        C_JOIN_LIMIT="Zu viele Datensätze für diese Verknüpfung.",
        CREATE_JOINS="Verknüpfen (%d)",CREATE_JOIN_TIME="Zeitlich verknüpfen",CREATE_JOIN_KIND="Art der Zeitverknüpfung",CREATE_WITHIN="Zeitfenster: %s",CREATE_WITHIN_ANY="beliebig weit",JOIN_T_DURING="liegt in dieser Zeitspanne",JOIN_T_OVERLAP="überschneidet sich",JOIN_T_BEFORE="davor (Zeitfenster)",JOIN_T_AFTER="danach (Zeitfenster)",JOIN_T_ASOF="letzter Eintrag davor",CREATE_MORE="Mehr …",TIP_CREATE_MORE="Weitere Rechenarten: Perzentil, Abstand oder Änderung zum vorherigen Eintrag, erst je Gruppe rechnen, weitere Gruppen, Werteklassen und ein eigener Zeitraum für diesen Wert.",
        CALC_TITLE="Weitere Berechnung · Wert %d",CALC_P="Perzentil (1–99):",CALC_BASE="Gerechnet wird über:",CALC_EACH="jeden Eintrag",CALC_GAP="Abstand zum vorigen (s)",CALC_DIFF="Änderung zum vorigen",
        CALC_OF="Erst je Gruppe rechnen, dann darüber:",COUNT_DAYS="%d T %d h",DATE_DAY="%d.%m.%Y",DATE_TIME="%d.%m. %H:%M",CALC_CLOCK_off="Uhr: aus",CALC_CLOCK_left="Restzeit (läuft weiter)",CALC_CLOCK_until="Zeit bis dahin",CALC_CLOCK_since="Zeit seitdem",CALC_OF_OFF="aus",CALC_OF_GROUP="je %s",CALC_GROUPS="Weitere Gruppen (Tabelle, Balken …):",CALC_NONE="keine",
        TIP_CALC_UNKNOWN="Zeigt Einträge mit fehlendem Gruppenwert in einer eigenen Zeile, etwa Beute ohne bekannten Boss.",CALC_UNKNOWN_LABEL="Unbekannt",CALC_UNKNOWN_ON="Unbekannte Gruppe einschließen",CALC_UNKNOWN_OFF="Unbekannte Gruppe ausblenden",CALC_CLASS="Werteklassen für Gruppe:",CALC_CLASS_HINT="Schritt (100) oder Grenzen (0,100,1000)",CALC_CLASS_SET="Setzen",CALC_CLASS_OFF="Entfernen",CALC_CLASS_BAD="Bitte eine Zahl oder steigende Grenzen mit Komma eingeben.",CALC_CLASS_FIELD="Werteklassen gehen nur bei einer Gruppe nach einem Zahlenfeld (z. B. Betrag, Stufe).",
        CALC_RANGE="Zeitraum nur dieses Werts:",SPAN_TITLE="Zeitspannen bilden",SPAN_HINT="Macht aus Einträgen einer Quelle Zeitspannen, z. B. Ausrüstungsstände, Gruppenmitgliedschaft oder Sichtungen. Eine Zeitspanne endet spätestens mit ihrer Sitzung.",SPAN_SOURCE="Aus Quelle:",SPAN_BY_LABEL="Getrennt je:",SPAN_BY_NONE="– (alle zusammen)",SPAN_BY="je %s",SPAN_R_NEXT="bis zum nächsten",SPAN_R_PAIR="von Wert bis Wert",SPAN_R_GAP="mit kleinem Abstand",SPAN_FIELD="Feld …",SPAN_ON="Beginn bei …",SPAN_OFF="Ende bei …",SPAN_GAP="Höchstens so viele Sekunden Abstand:",SPAN_USE="Übernehmen",SPAN_COUNT="%s: %d Zeitspannen",SPAN_MISSING="Bitte die Angaben vervollständigen.",SPAN_MAKE="Zeitspannen bilden …",SPAN_NAME_NEXT="%s bis zum nächsten",SPAN_NAME_PAIR="%s von %s bis %s",SPAN_NAME_GAP="%s (Abstand ≤ %d s)",CREATE_UNIQUE="Paare: %s",CREATE_UNIQUE_OFF="alle Treffer",CALC_SPAN="Nur Einträge innerhalb von:",CALC_SPAN_OFF="– (alle Einträge)",CALC_SET_OWN="Eigene Zeitspannen (alle)",CALC_SET_CAT="Eigene Zeitspannen: %s",CALC_SET_COMBAT="Kämpfe",CALC_SET_ACTIVE="Aktive Spielzeit",CALC_AND="und in",CALC_OR="oder in",CALC_MINUS="abzüglich (z. B. Kämpfe, Pausen):",CALC_R_MIN="Letzte %s Minuten",CALC_R_HOURS="Letzte %s Stunden",CALC_R_DAYS="Letzte %s Tage",CALC_RANGE_CARD="wie die Komponente",CALC_SHIFT="Zeiträume davor:",CALC_DONE="Fertig",CALC_BAD="So nicht berechenbar: %s",CALC_OK="Passt.",
        RANGE_YESTERDAY="Gestern",RANGE_CALWEEK="Diese Woche",RANGE_LASTWEEK="Letzte Woche",RANGE_MONTH="Dieser Monat",RANGE_LASTMONTH="Letzter Monat",RANGE_30="30 Tage",CREATE_JOIN_ADD="Quelle hinzufügen",
        CREATE_JOIN_REMOVE="Ab Verknüpfung %d entfernen",CREATE_JOIN_ADD_KEY="Weiteres Feldpaar",
        CREATE_JOIN_DROP_KEY="Feldpaar %d entfernen",CREATE_JOIN_KEEP="Zeilen ohne Treffer behalten",
        CREATE_JOIN_INNER="Nur Zeilen mit Treffer",
        C_PARTIAL_OFF="Unvollständig: teilweise nicht aufgezeichnet",C_SINCE="Daten erst seit %s",C_ARCHIVED="Zeitraum liegt im Archiv",
        C_LOG_BIG="Großes Kampflog (%s): Rechtsklick, dann „Kampflog laden“",C_LOG_COMBAT="Wird nach dem Kampf geladen",LOG_LOAD="Kampflog laden (%s)",LOG_LOAD_TIP="Liest auch die großen Tagesdateien des gewählten Zeitraums ein. Das kann das Spiel kurz anhalten. /reload gibt den Speicher wieder frei.",C_LOG_NONE="Noch keine Kampflogdaten",C_LOG_UNTIL="Kampflog bis %s",
        C_CANVAS_INDEXING="Lädt … %d %%",C_CANVAS_EMPTY_CHAR="Keine Werte für diesen Charakter",
        C_LOG_NO_PERIOD="Kein Fähigkeitsschaden im gewählten Zeitraum",C_LOG_NO_CHARACTER="Kein Fähigkeitsschaden für diesen Charakter",
        C_LOG_NO_DAMAGE="Fähigkeitsschaden fehlt · Hilfe zur Aufbereitung",C_LOG_NO_MINUTES="Kampflog-Minuten fehlen · im Companion aufbereiten",C_LOG_NO_MINUTES_PERIOD="Keine Kampflog-Minuten im gewählten Zeitraum",LOG_HELP="Hilfe zu Kampflogdaten",
        LOG_TITLE="Kampflogdaten",LOG_TOOLTIP="Diese Werte stammen aus dem offiziellen Kampflog. Der Companion liest es, während du spielst. Etwa eine halbe Minute nach einem Kampf lädt OmniView die neuen Werte von selbst nach, solange eine solche Anzeige sichtbar ist. Das geht bis zu achtmal, danach genügt /reload. Dafür muss der Companion laufen und „Kampfdaten schon während des Spielens“ eingeschaltet sein. Ohne ihn kommen die Werte nach dem Spielen dazu. Wähle einen längeren Zeitraum, um frühere Sitzungen zu sehen.",
        C_OFF="Wird nicht aufgezeichnet",C_NODATA="Noch keine Daten",C_PER_ACTIVE="je aktiver Stunde",
        C_ACTIVE="Pausen über 5 min zählen nicht",C_EMPTY_LIST="Noch keine Einträge.",XP_UNIT="EP",
        WS_NOTE="Rechtsklick auf eine Karte: bearbeiten, exportieren, verschieben, entfernen. „Bibliothek“ fügt Komponenten hinzu oder importiert eigene.",
        WS_EMPTY="Dieser Workspace ist leer. Öffne die Bibliothek, um Komponenten hinzuzufügen.",WS_MISSING="Komponente fehlt",
        WS_MISSING_HINT="Die Definition wurde aus der Bibliothek entfernt.",
        LIB_OPEN="Bibliothek",LIB_SEARCH="Bausteine suchen",LIB_PREMADE="Vorgefertigt",LIB_GROUP_TIP_basic="Alles, was OmniView einzeln aufzeichnet, nach Themen geordnet. Klappe ein Thema auf und füge einen Wert mit „+“ hinzu.",
        LIB_GROUP_TIP_composed="Fertige Auswertungen, die mehrere Werte verrechnen oder kombinieren. Ein guter Start, wenn du nichts selbst bauen willst.",
        LIB_GROUP_TIP_own="Komponenten, die du erstellt, von deiner KI bekommen oder importiert hast.",
        LIB_ADD_TIP="In den aktuellen Workspace legen. Du kannst die Zeile auch mit der Maus hineinziehen.",LIB_REMOVE_TIP="Diese Komponente aus deiner Bibliothek löschen.",
        LIB_TIP_SOURCE="Woher: %s",LIB_TIP_VIEW="Darstellung: %s",LIB_TIP_USE="Mit „+“ hinzufügen oder in den Workspace ziehen.",LIB_FIELD_PAGE="Weitere Einzelwerte (%d von %d)",LIB_FIELD_FIRST="Zurück zum Anfang",LIB_UNIT_copper="Kupfer",LIB_UNIT_seconds="Sekunden",LIB_NOT_FOUND="Keine passenden Bausteine.",LIB_FOLD_OUT="Seitenleiste mit Komponenten aufklappen",LIB_FOLD_IN="Seitenleiste zuklappen",LIB_SUB="Hinzufügen · teilen · importieren",LIB_ALL="Alle",LIB_STD="Standard",LIB_OWN="Eigene",LIB_BASIC="Grundbausteine",LIB_COMPOSED="Zusammengesetzt",LIB_OWN_GROUP="Eigene Komponenten",LIB_EMPTY="Noch keine. „+ Komponente erstellen“ oder „Importieren“.",LIB_SHARE="Workspace teilen",FILTER="Filter",PILL_LIVE="Live · etwa jede Sekunde",FOOT_TIP="Tipp: Layout bearbeiten, dann Ecken ziehen",LIB_TITLE="Komponentenbibliothek",LIB_IMPORT="Importieren",LIB_SPEC="Spezifikation für KI",LIB_PACKAGE="Komponenten dieses Workspace als Paket exportieren",EXPORT_PACKAGE_TITLE="Komponentenpaket als Text (zum Teilen oder Importieren)",
        LIB_SPEC_TITLE="OmniView-Spezifikation für KI",
        SPEC_COMPACT="Kompakt",SPEC_FULL="Vollständig",
        SPEC_COMPACT_TIP="Vor allem für kostenlose KI-Chats. Die Zeichenzahl ist begrenzt, damit du die Spezifikation auf einmal einfügen kannst.",
        SPEC_FULL_TIP="Alle Funktionen, Quellen, Felder, Regeln und Beispiele. Am besten für einen Chat, der längere Texte oder Dateien annimmt.",
        SPEC_FULL_LINK="Die vollständige Fassung ist für das Kopierfeld zu groß. Hier steht die kompakte mit dem Link zur vollständigen: Eine KI mit Internetzugriff schlägt dort selbst nach. Strg+C drücken, in die KI einfügen und darunter deinen Wunsch schreiben.",
        SPEC_NOTE="Alles ist markiert (%s Zeichen): Strg+C drücken, in die KI einfügen und darunter deinen Wunsch schreiben. Ein Stück, keine zweite Nachricht.",
        -- R4-31 (owner 13.12.2026): building components can be left to any AI, explained step by step
        AI_GUIDE_INTRO="Beschreib einer KI wie ChatGPT, Claude oder Gemini in normalen Worten, was du sehen möchtest. Sie zeigt dir erst einen Entwurf und schreibt dann eine Komponente, die du hier einfügst.",
        AI_GUIDE_S1="„{SPEC_COMPACT}“ passt in fast jeden KI-Chat und reicht meistens. „{SPEC_FULL}“ enthält alle Funktionen, Quellen und Felder, ist aber sehr lang. Strg+C kopiert den markierten Text.",
        AI_GUIDE_S2="Öffne die KI deiner Wahl und starte einen neuen Chat.",
        AI_GUIDE_S3="Strg+V ins Eingabefeld, darunter dein Wunsch, z. B. „Zeig mir mein Gold pro Stunde.“ Du kannst auch ein Bild oder eine Skizze mitschicken.",
        AI_GUIDE_S4="Die KI zeigt dir zuerst einen Entwurf als Bild. Sag ihr, ob er passt. Erst dann schickt sie den Code: Kopiere ihn ganz, von { bis } (Kopierknopf oder Strg+C).",
        AI_GUIDE_S5="Klick unten rechts auf „Antwort einfügen“, Strg+V, dann „Prüfen“ und „{IMP_CURRENT}“. Bei einem Fehler hilft „{IMP_ASK}“.",
        AI_GUIDE_S6="Fertig: Die Komponente steht im Workspace und unter „Eigene“. Passt etwas nicht, sag der KI, was anders sein soll.",
        AI_GUIDE_WHERE="Auch ohne diese Anleitung: Ganz unten in der Bibliothek kopiert „Spezifikation für KI“ die Spezifikation, „Importieren“ darüber fügt die Antwort ein.",
        AI_GUIDE_SAFE="Die KI sieht nichts aus deinem Spiel, nur deine Beschreibung. Keine Passwörter oder Kontodaten hineinschreiben.",
        AI_GUIDE_HIDE="Hinweis in der Bibliothek ausblenden",AI_GUIDE_SHOWN="Hinweis wird ausgeblendet",
        LIB_AI_TIP_TITLE="Empfohlen: Lass deine KI bauen",LIB_AI_TIP_SUB="Du sagst, was du willst, sie zeigt dir erst einen Entwurf.",
        AI_TIP_SHOW="KI-Hinweis anzeigen",AI_TIP_HIDE="KI-Hinweis ausblenden",
        OPT_OPENMAP_ON="Karten: OpenMap",OPT_OPENMAP_OFF="Karten: Spiel",MAP_SOURCE_OPEN="Karten von OpenMap nutzen",MAP_SOURCE_GAME="Karten des Spiels nutzen",TIP_OPT_OPENMAP="Du hast das Add-on OpenMap installiert. OmniView kann dessen Gebietskarten zeigen: vollständig aufgedeckt und schärfer beim Zoomen. Ein Klick wechselt zwischen OpenMap und den Karten des Spiels, für alle Karten. Städte und Kontinente bleiben bei den Karten des Spiels.",
        OPT_TIP_TRIGGER="Erklärungen: %s",OPT_OTHER_WS="Workspaces anderer Charaktere (%d)",TIP_OPT_OTHER_WS="Workspaces, die auf „Nur auf diesem Charakter“ stehen, erscheinen nur dort. Hier kannst du einen davon auch auf diesem Charakter zeigen.",OPT_TIP_hover="Maus ruhig halten",OPT_TIP_middle="Mittlere Maustaste",
        TIP_OPT_TIP_TRIGGER="Legt fest, wie Erklärungen aufgehen: wenn die Maus kurz ruhig über einem Element steht, oder erst beim Druck auf die mittlere Maustaste.",
        AI_GUIDE_TITLE="Komponente von einer KI bauen lassen",
        AI_GUIDE_COPY="1. Spezifikation kopieren",AI_GUIDE_IMPORT="5. Antwort einfügen",
        -- R4-32: map cut in the component creator (same as "mapCut" for an AI)
        CREATE_SENTENCE="Bedeutung: %s",CREATE_CUT="Kartenausschnitt (optional): Karten-ID · links · oben · rechts · unten (Spielkoordinaten 0–100)",
        CREATE_CUT_HERE="Meine Karte",CREATE_CUT_CLEAR="Kein Ausschnitt",
        CREATE_CUT_STATE="Ausschnitt: Karte %d, %s",CREATE_CUT_WHOLE="ganze Karte",CREATE_CUT_AREA="Bereich %s–%s / %s–%s",
        LIB_HINT="„+“ fügt die Komponente dem Workspace hinzu. Eigene Komponenten: Spezifikation kopieren, deiner KI beschreiben, was du willst, Antwort importieren.",
        CREATE_SIMPLE="Simple",CREATE_ADVANCED="Advanced",CREATE_IMPORT="Import",CREATE_PREVIEW="Live-Vorschau",
        CREATE_ONLY="In Bibliothek speichern",CREATE_PLACE="Speichern & platzieren",CREATE_SOURCE="Datenquelle",
        CREATE_AGG="Berechnung",CREATE_FIELD="Feld",CREATE_GROUP="Eine Zeile je",CREATE_OP="Verknüpfung",CREATE_TERM="Operand %d",
        CREATE_FILTER="Nur Einträge, bei denen",CREATE_FILTER_VALUE="Wert",CREATE_FILTER_ADD="+ Filter",CREATE_REMOVE="Entfernen",
        CREATE_FILTERS="Aktive Filter (anklicken zum Entfernen)",CREATE_NO_FILTERS="Keine Filter: alle Einträge zählen",
        CREATE_PICK_VALUE="Werte aus deinen Daten",CREATE_NO_VALUES="Noch keine Werte aufgezeichnet",
        CREATE_PICK_TEMPLATE="Wähle einen Wert und wofür er gelten soll.",CREATE_VALUE="Wert",CREATE_PER="pro / je",CREATE_PICK_VALUE="Wert wählen",B_VIEW="Darstellung",
        VAL_HEAD="%s bewerten:",VAL_VENDOR="Händlerpreis",VAL_AUCTION="Auktionshaus (sonst Händler)",VAL_MAX="Höherer Wert",
        VAL_NONE="Nicht zählen",VAL_RULE="Regel des Bausteins",VAL_CARD="Komponente …",
        AGGN_median="Median",AGGN_percentile="Perzentil",AGGN_variance="Varianz",AGGN_stddev="Streuung",AGGN_spread="Spannweite",AGGN_count="Anzahl",AGGN_sum="Summe",AGGN_avg="Durchschnitt",AGGN_min="Kleinster Wert",AGGN_max="Größter Wert",AGGN_distinct="Verschiedene",AGGN_latest="Neuester Wert",
        CREATE_TERMS_ADD="+ Operand",CREATE_FILTER_BAD="Wert passt nicht zum Feld.",E_SCOPE="Ungültiger Charakterfilter",
        LIB_CREATE="+ Komponente erstellen",CREATE_TEMPLATE="Vorlage",CREATE_VALUES="Weitere Kennzahlen",CREATE_ADD_VALUE="+ Kennzahl",CREATE_FILTER_CHOOSE="Wert wählen …",CREATE_FILTER_PICK="Wähle den Wert aus der Liste.",CREATE_TO_ADVANCED="Im Expertenmodus öffnen",PREVIEW_AS_TABLE="Als Tabelle",PREVIEW_AS_VIEW="Als Ansicht",CREATE_LIVE="Live-Karte: %s",CREATE_LIVE_OFF="aus",CREATE_PER_HOUR_ON="Pro Stunde: an",CREATE_PER_HOUR_OFF="Pro Stunde: aus",CREATE_VALUATION="Bewertung: %s",CREATE_VAL_DEFAULT="Standard",CREATE_CLEAR="Leeren",
        CREATE_CARD_MENU="Als eigene Komponente speichern",CREATE_DONE="„%s“ gespeichert.",CREATE_BAD="Komponente konnte nicht gespeichert werden.",
        ORIGIN_builtin="eingebaut",ORIGIN_own="eigene",ORIGIN_import="importiert",
        V_METRIC="Kennzahl",V_LIST="Liste",V_BAR="Balken",V_LINE="Linie",V_TABLE="Tabelle",V_TIMELINE="Zeitleiste",V_MAP="Karte",V_MODEL="3D-Figur",STEP_1="Daten",STEP_2="Filter",STEP_3="Rechnen",STEP_4="Sortieren",STEP_5="Bedienung",
        STEP_HINT_1="Worum geht es? Wähle die Daten und verbinde bei Bedarf weitere.",STEP_HINT_2="Was soll zählen? Ohne Filter zählt alles.",STEP_HINT_3="Was wird ausgerechnet und wofür je eine Zeile?",STEP_HINT_4="Was steht oben und wie viele Zeilen?",STEP_HINT_5="Knöpfe und Felder, die Filter und Zeiträume steuern.",
        STEP_JOIN="Weitere Daten",STEP_READY="Fertige Werte",TIP_STEP_READY="Häufig gebrauchte Werte mit passender Rechnung und passendem Filter. Alles lässt sich danach ändern.",STEP_SORT="Reihenfolge",STEP_LIMIT="Höchstens Zeilen",SORT_auto="Automatisch",SORT_value="Größter Wert zuerst",SORT_asc="Kleinster Wert zuerst",SORT_key="Nach Zeit oder Name",SORT_newest="Neueste zuerst",STEP_NO_ORDER="Diese Darstellung hat keine Zeilen zum Sortieren.",
        STEP_CONTROL_NEW="Neues Bedienelement",STEP_PANEL="Bedienfeld",STEP_CONTROLS="In diesem Workspace vorhanden. Du findest sie beim Filterwert, beim Zeitraum und bei der Bewertung unter „Steuerwert“:",STEP_NO_CONTROLS="Noch keines vorhanden. Ein neues Bedienelement wird als eigene Karte in den Workspace gelegt. Danach kannst du es beim Filterwert, beim Zeitraum und bei der Bewertung auswählen.",
        CREATE_CONTROL="Steuerwert: %s",CREATE_ME="mein Charakter",RANGE_SINCE="seit „%s“",RANGE_CONTROL="Zeitraum aus „%s“",RANGE_BY_run="Folgt: %s",RANGE_BY_last="Gewählter Zeitraum: %s",RANGE_BY_since="Seit Knopfdruck: %s",RANGE_BY_minutes="Letzte Minuten aus: %s",RANGE_BY_hours="Letzte Stunden aus: %s",RANGE_BY_days="Letzte Tage aus: %s",
        IMP_READY="bereit",IMP_LEFT="Weggelassen, weil OmniView es hier nicht kennt: %s",IMP_LINKED="Der Knopf „%s“ war mit nichts verbunden. Er setzt jetzt die Zahlen dieser Anzeige zurück.",CTRL_IDLE="Der Knopf „%s“ steuert noch nichts. Anzeige bearbeiten, Rechtsklick auf den Knopf › „Zahlen hier ab Klick neu zählen“.",
        MODEL_AUTO="Automatisch",MODEL_TARGET="Aktuelles Ziel",MODEL_LAST_TARGET="Letztes Ziel behalten",MODEL_SHOW_CONTROLS="Drehen und Zoomen einblenden",MODEL_HIDE_CONTROLS="Drehen und Zoomen ausblenden",MODEL_ROTATE_LEFT="Nach links drehen",MODEL_ROTATE_RIGHT="Nach rechts drehen",MODEL_ZOOM_IN="Heranzoomen",MODEL_ZOOM_OUT="Herauszoomen",MODEL_UNKNOWN_RACE="Volk der dargestellten Figur unbekannt",MODEL_UNKNOWN="Unbekannter Spieler",MODEL_PICK="Spieler wählen",MODEL_PICK_TIP="Wähle die Quelle des Modells oder einen aufgezeichneten Spieler.",MODEL_NONE="3D-Figuren sind in diesem Client nicht verfügbar.",
        MODEL_GROUP="Gruppe",MODEL_GROUP_WITH_SELF="Eigene Figur mit anzeigen",MODEL_GROUP_WITHOUT_SELF="Eigene Figur ausblenden",MODEL_NO_GROUP="Du bist in keiner Gruppe.",MODEL_NO_KILL="Noch keinen Spieler besiegt.",HUD_WHEN="Wann anzeigen …",HUD_WHEN_ROW="Wann …",HUD_WHEN_STATE="erscheint: %s",
        MODEL_NO_TARGET="Wähle einen Spieler in deiner Nähe an. OmniView inspiziert ihn außerhalb des Kampfes.",MODEL_EMPTY="Noch keine inspizierten Spieler aufgezeichnet.",MODEL_NOW="jetzt",
        MODEL_STAGE1="Ersatz: eigener Körper, das Volk wurde nicht aufgezeichnet",MODEL_STAGE1_CLIENT="Ersatz: eigener Körper, das Spiel zeigt dieses Volk hier nicht",MODEL_STAGE2="Figur: gleiches Volk, Gesicht und Frisur nicht bekannt",MODEL_STAGE3="Figur: echtes Aussehen",
        V_HEATMAP="Heatmap",V_HISTOGRAM="Histogramm",V_SCATTER="Streudiagramm",V_BOXPLOT="Boxplot",V_SANKEY="Sankey",V_NETWORK="2D-Netz",NET_PRESET="Gemeinsame Sichtungen",NET_STYLE="Darstellung",NET_SIZE="Knotengröße",NET_STRENGTH="Linienstärke",NET_COLOR="Knotenfarbe",NET_LABELS="Beschriftung",NET_weight="nach Gewicht",NET_degree="nach Verbindungen",NET_uniform="gleich",NET_auto="automatisch",NET_always="immer",NET_hover="bei Mauszeiger",FLOW_FROM="Von (Feld oder =Name)",FLOW_TO="Nach (Feld oder =Name)",FLOW_STAGE="Spalte %d",FLOW_BAD="Wähle vorhandene Felder oder feste Namen mit =. Alle Flüsse brauchen dieselbe Einheit.",FLOW_EDGES="%s Verbindungen",FLOW_REST="%s weitere",FLOW_PENDING="Wird berechnet",FLOW_PARTIAL="%s ohne Messung · %s negative Werte",FLOW_LIMIT="Einige Verbindungen liegen außerhalb der Anzeigegrenze.",BOX_BAD="Wähle einen numerischen Messwert oder eine Berechnung je Gruppe.",BOX_MEDIAN="Median %s",BOX_NOTE="%s Messwerte · %s Ausreißer",BOX_SAMPLE="Stichprobe %s von %s · %s Ausreißer in der Stichprobe",BOX_LIMIT="Zu viele Gruppen für einen Boxplot. Begrenze Zeitraum oder Auswahl.",SCATTER_X="X-Achse",SCATTER_Y="Y-Achse",SCATTER_BAD="Wähle zwei numerische Achsenfelder.",SCATTER_SAMPLE="%s von %s Punkten",SCATTER_MISSING="%s ohne Wertepaar",SCATTER_PAIRS="%s Wertepaare",HIST_BOUNDS="Grenzen (0,100,200) oder Breite (100)",HIST_FIELD="Messwert",HIST_BAD="Gib steigende Klassengrenzen oder eine positive Breite ein und wähle einen numerischen Messwert.",HIST_MISSING="%s ohne Messwert",HEAT_PENDING="Raster wird berechnet",HEAT_EMPTY="Keine Werte mit Kartenposition",HEAT_MISSING="%s ohne Position · %s ohne Messwert",HEAT_LIMIT="Rastergrenze erreicht",HEAT_VALUES="Werte je Kartenfeld",HEAT_SCALE="%s bis %s je Feld",MAP_CHOOSE="Gebiet wählen",TURN_RESET="Set upright again",MAP_AREA="Gebiet ausschneiden",MAP_AREA_HINT="Klick auf ein Gebiet, z. B. ein Tal oder eine Stadt · Rechtsklick bricht ab",MAP_AREA_TAKE="Klick schneidet aus: %s",MAP_AREA_BUSY="Umriss wird gelesen …",MAP_AREA_NONE="Hier nennt das Spiel kein erkundetes Gebiet. Nimm die Schere.",MAP_CELLS="Kartenraster",MAP_CELLS_N="%d × %d Felder",MAP_SHOW="Ebenen ein- und ausblenden",MAP_SHOW_ON="%s: sichtbar",MAP_SHOW_OFF="%s: ausgeblendet",MAP_GAP="Lücke im Weg",MAP_GAP_TEXT="Zwischen %s und %s ist hier kein Weg aufgezeichnet.",HEAT_RECORDS="%s Datensätze",HEAT_POSITION="Wähle eine Datenquelle mit Kartenkoordinaten.",HEAT_MEASURE="Wähle Anzahl, Summe, Mittelwert, Minimum, Maximum oder den letzten Wert ohne weitere Verknüpfung.",V_PIE="Kreis",V_CANVAS="Freie Fläche",V_TIMER="Stoppuhr",TIMER_HINT="Eine Stoppuhr mit Start, Pause, Weiter und Stopp. Jede gestoppte Zeitspanne landet in der Quelle „Eigene Zeitspannen“; andere Komponenten können danach rechnen (z. B. Gold je Lauf).",TIMER_CATEGORY="Kategorie (frei, z. B. Farmen, Dungeon):",TIMER_IDLE_LABEL="Automatisch pausieren nach … Minuten ohne Aktivität (leer = nie):",TIMER_RESUME_NONE="nur von Hand weiter",TIMER_RESUME_ACTIVITY="weiter bei Aktivität",TIMER_RESUME_COMBAT="weiter beim nächsten Kampf",TIMER_ZONE="Beenden beim Verlassen des Gebiets",TIMER_USE="Die Aufzeichnung läuft unabhängig weiter. Die Stoppuhr setzt nur Zeitmarken; sie steuert nichts im Spiel.",TIMER_START="Start",TIMER_PAUSE="Pause",TIMER_RESUME="Weiter",TIMER_STOP="Stopp",TIMER_IDLE="Bereit",TIMER_RUNNING="läuft",TIMER_PAUSED="pausiert",TIMER_AUTO_PAUSED="automatisch pausiert",TIMER_LINE="aktiv %s · Pause %s",TIMER_LAST="Zuletzt: %s (%s aktiv) · %d beendet",TIMER_NONE="Noch keine beendete Zeitspanne.",PIE_OTHER="Sonstige",
        MAP_LIVE_EMPTY="Aktuelles Gebiet nicht verfügbar", MAP_LIVE_LAST="Letzte bekannte Karte. Das aktuelle Gebiet ist vorübergehend nicht verfügbar.", MAP_LIVE_HINT="Weg · ! Kampf · Gold am Beuteort",
        MAP_LIVE_ELSEWHERE="Du bist gerade nicht auf dieser Karte. Hier steht dein Weg aus dieser Sitzung, sobald du hier unterwegs warst.",
        MAP_LIVE_NOTHING="Noch kein Weg auf dieser Karte in dieser Sitzung. Lauf ein Stück, die Linie erscheint nach wenigen Sekunden.", MAP_EMPTY="Keine Kills mit Position", MAP_TILES="Kartengrafik nicht verfügbar",
        LAYER_MENU="Karte gestalten",MAP_LAYERS="Kartenebenen",MAP_LAYER_ON="Klick: Ebene einblenden",MAP_LAYER_OFF="Klick: Ebene ausblenden",
        MAP_MORE="und %d weitere",MAP_RECORDS="%s Einträge",MAP_LAYERS_EMPTY="Keine Daten mit Position in diesem Zeitraum",MAP_NO_PLACE="%s Einträge ohne Position",MAP_TOO_MANY="Sehr viele Einträge: nur ein Teil wird gezeigt",
        ROUTE_MENU="Laufweg aus Aufzeichnung", ROUTE_TITLE="Aufgezeichneten Laufweg teilen",
        ROUTE_FROM="Beginn (JJJJ-MM-TT HH:MM:SS)", ROUTE_TO="Ende (JJJJ-MM-TT HH:MM:SS)",
        ROUTE_NOTE="Der Export enthält Karten und Wegpunkte. Leer bedeutet frühester bzw. jüngster verfügbarer Zeitpunkt.",
        ROUTE_EXPORT="Als Text öffnen", ROUTE_PLACE="Im Workspace speichern", ROUTE_NAME="Laufweg",
        ROUTE_SCOPE="Für diese Auswahl ist kein eigener aktiver Charakter bekannt.",
        ROUTE_TIME="Bitte gib einen gültigen Zeitraum ein.", ROUTE_FULL="Dieser Workspace ist voll.",
        ROUTE_empty="Für den Zeitraum gibt es keinen durchgehenden Laufweg.",
        ROUTE_limit="Dieser Laufweg ist zu lang. Wähle einen kürzeren Zeitraum.",
        ROUTE_indexing="Der Index wird aufgebaut. Versuche es gleich erneut.",
        ROUTE_history="Für diesen Zeitraum fehlt die Historie. Lade sie oder wähle einen kürzeren Zeitraum.",
        MAP_COUNT="%s Kills", MAP_ZONE="Karte %d", MAP_CYCLE="%s  ›", MAP_NAVIGATION="Mausrad zoomt · Ziehen verschiebt den Ausschnitt (wird gespeichert) · 1:1 setzt zurück",MAP_FIT="Kartenansicht",MAP_FIT_WHOLE="Ganze Karte zeigen",MAP_FIT_FILL="Karte füllt das Element",MAP_CUT="Ausschnitt ausschneiden (Schere)",MAP_UNCUT="Ganze Karte zeigen",MAP_RECUT="Ausschnitt neu ziehen",MAP_CUT_HERE="Diese Karte zuschneiden",MAP_OPTIONS="Karte und Ausschnitt",MAP_OPTIONS_TIP="Wähle die Karte, ändere ihren Umriss oder zeige wieder die ganze Karte.",MAP_PICK="Karte wählen",MAP_PICK_HERE="Wo ich gerade bin",MAP_CUT_HINT="Linke Maustaste halten und den Umriss zeichnen · Loslassen schneidet aus · Rechtsklick bricht ab",
        FILTER_ADD="+ Filter",FILTER_SEL="Auswahl",FILTER_WS_TITLE="Filter für den Workspace",FILTER_CARD_TITLE="Filter dieser Karte",
        FILTER_FIELD="Feld",FILTER_VALUE="Wert",FILTER_APPLY="Hinzufügen",FILTER_CLEAR="Alle entfernen",FILTER_HINT="Zeigt in allen passenden Karten dieses Workspace nur Einträge, die zutreffen. Beispiel: „Gebiet ist Westfall“. Ein Klick auf eine Zeile oder Säule einer Karte wählt ebenfalls aus.",FILTER_EFFECT="Wirkt in %d von %d Karten. Karten, die „%s“ nicht kennen, bleiben unverändert.",FILTER_EFFECT_CARD="Gilt nur für diese Karte: Es zählen nur Einträge, bei denen „%s“ passt.",FILTER_EFFECT_EMPTY="Noch keine Karten in diesem Workspace. Der Filter wirkt, sobald Karten mit „%s“ dazukommen.",
        FILTER_CARD_HINT="Gilt nur für diese Karte. Die Filter des Workspace wirken zusätzlich.",FILTER_NONE="Keine Filter.",MENU_FILTER="Filter …",
        TBL_KEY="Eintrag",TBL_VALUE="Wert",TBL_N="Anzahl",TBL_SHARE="Anteil",AXIS_MAX="Höchstwert %s",AXIS_TITLE="%s nach %s",FLOW_TIP_IN="Herein: %s",FLOW_TIP_OUT="Hinaus: %s",FLOW_TIP_SHARE="%s der Spalte",
        AGG_avg="Ø %s",AGG_min="kleinster Wert %s",AGG_max="größter Wert %s",AGG_distinct="verschiedene %s",TL_COUNT="%d Ereignisse",
        MENU_TIMELINE="Zeitleiste …",TIP_MENU_TIMELINE="Ältere Ereignisse mit dem Mausrad, Zoom mit Strg und Mausrad.",MENU_RULES="Regeln und Schalter",TIP_MENU_RULES="Sichtbarkeit, Farben und Klickfilter dieser Karte ändern.",MENU_EDIT="Bearbeiten",MENU_EXPORT="Als Text exportieren",MENU_LEFT="Nach vorn",MENU_RIGHT="Nach hinten",MENU_REMOVE="Aus Workspace entfernen",
        EXPORT_TITLE="Komponente als Text (zum Teilen oder Importieren)",
        B_TITLE="Komponente bearbeiten",B_NAME="Titel",B_PERIOD="Zeitraum",B_SCOPE="Charaktere",B_RANGE_WS="Wie Workspace",
        B_SAVE="Übernehmen",B_HINT="Gilt nur für diese Karte; die Definition in der Bibliothek bleibt unverändert.",
        IMP_TITLE="Komponente importieren",IMP_HINT="Definition (JSON) oder die ganze Antwort deiner KI einfügen. Erst prüfen, dann speichern. Es wird nichts ausgeführt.",
        IMP_TARGET="In anderen Workspace …",IMP_CURRENT="In aktuellen Workspace",IMP_WORKSPACE_SAVE="Workspace importieren",IMP_SPACE="Nicht genug Platz. Ziel oder Bibliothek prüfen.",IMP_CHECK="Prüfen",IMP_ASK="KI nachprüfen lassen",IMP_ASK_TIP="Kopiert, was OmniView verstanden hat oder welcher Fehler gemeldet wird. Füge es in denselben Chat ein: Deine KI vergleicht es mit deinem Wunsch und bessert nach.",IMP_ASK_NOTE="Alles ist markiert: Strg+C drücken und in denselben Chat mit deiner KI einfügen. Schickt sie ein neues JSON, füge es hier ein. Schreibt sie „OK“, kannst du speichern.",IMP_SAVE="Speichern und hinzufügen",IMP_DONE="%d Komponente(n) gespeichert und hinzugefügt.",
        IMP_PACKAGE="Paket „%s“ mit %d Komponente(n):",ROWS_WINDOW="%d–%d von %d",IMP_ROWS="%d Zeilen",IMP_PIECES="%d Stücke",
        E_IN_PACKAGE="Komponente %d",E_JSON_AT="Zeile %d, Spalte %d: %s",E_NOT_OBJECT="Kein JSON-Objekt",
        E_UNKNOWN_KEY="Unbekannter Schlüssel",E_FORMAT="„omniview“ muss „component/1“, „component/2“ oder „package/1“ sein",
        E_ID="Ungültige id (a–z, 0–9, - und _, höchstens 40)",E_TITLE="Titel fehlt, ist zu lang oder enthält „|“",
        E_VIEW="Unbekannte Ansicht (metric, list, bar)",E_TEXT="Text zu lang oder mit „|“",E_UNIT="Unbekannte Einheit",
        E_LABELS="Unbekannte Beschriftung",E_RANGE="Ungültiger Zeitraum",E_STYLE="Ungültiger Stil",
        E_METRIC_QUERY="Kennzahl braucht „formula“, nicht „query“",E_DEFS="Ungültige „defs“",E_FORMULA="Formel ungültig",
        E_ROWS_FORMULA="Liste und Balken brauchen „query“, keine Formel",E_QUERY="Abfrage ungültig",E_PACKAGE="Paket ohne gültige Komponentenliste",
        E_DUPLICATE_ID="Doppelte id im Paket",E_LIBRARY_FULL="Bibliothek voll",E_PARTS="Ungültige Elemente",E_SHAPE="Ungültige Form",E_MAPCUT="Ungültiger Kartenausschnitt (mapCut)",E_VALUE="Ungültige Kennzahl",
        J_UNTERMINATED_STRING="Text ohne schließendes Anführungszeichen",J_BAD_ESCAPE="Ungültiges Escape",J_CONTROL_CHARACTER="Steuerzeichen im Text",
        J_TOO_DEEP="Zu tief verschachtelt",J_TOO_MANY_VALUES="Zu viele Werte",J_EXPECTED_KEY="Schlüssel in Anführungszeichen erwartet",
        J_DUPLICATE_KEY="Schlüssel doppelt",J_EXPECTED_COLON="Doppelpunkt erwartet",J_EXPECTED_COMMA="Komma oder Klammer erwartet",
        J_NULL="null ist nicht erlaubt",J_UNEXPECTED="Unerwartetes Zeichen",J_BAD_NUMBER="Ungültige Zahl",J_TRAILING_TEXT="Text nach dem Ende",
        J_TOO_LARGE="Zu groß",
        HUD_TITLE="HUD",HUD_TEXT="Ziehe im Bearbeitungsmodus eine Karte aus dem OmniView-Fenster oder wähle im Kartenmenü „Auf HUD anzeigen“.",
        HUD_ADD="Auf HUD anzeigen",HUD_EMPTY="Keine Anzeigen auf dem HUD.",HUD_LOCK="Sperren",HUD_UNLOCK="Entsperren",
        HUD_REMOVE="Vom HUD entfernen",HUD_STATE_LOCKED="fixiert",HUD_STATE_FREE="verschiebbar",HUD_MAX="Das HUD enthält bereits %d Anzeigen.",
        HUD_EYEBROW="SPIELOBERFLÄCHE",HUD_SUMMARY="%d Anzeigen · %d sichtbar",HUD_SHOW_ALL="Alle einblenden",HUD_HIDE_ALL="Alle ausblenden",
        HUD_SEARCH="Anzeigen durchsuchen …",HUD_SHOW="Einblenden",HUD_HIDE="Ausblenden",HUD_LOCATE="Anzeigen",HUD_OPTIONS="Optionen",
        HUD_STATE_HIDDEN="ausgeblendet",HUD_STATE_OTHER="nur auf anderen Charakteren",HUD_STATE_CHAR="nur dieser Charakter",HUD_ADD_CHAR="Auch hier",HUD_GEOM="%d × %d · X %d / Y %d · %s",HUD_NONE_MATCH="Keine passenden Anzeigen.",
        HUD_NEW="Neue Anzeige: %s",HUD_ADD_BUTTON="+ Zum HUD hinzufügen",HUD_VIEW="OmniView schließen und HUD ansehen",
        HUD_NOTE="Neue Anzeige: eine Karte aus dem Workspace aufs HUD ziehen. Rechtsklick auf eine Anzeige: Fixieren, Optionen, Entfernen. Ausblenden und Entfernen betreffen nur die HUD-Anzeige; die Komponente bleibt erhalten.",
        HUD_FIX="Fixieren",HUD_MENU_OPTIONS="Optionen …",HUD_MENU_EDIT="Bearbeiten …",
        HUD_MENU_SHOW="Menüknopf auf dem HUD",HUD_MENU_X="Menü waagerecht (%)",HUD_MENU_Y="Menü senkrecht (%)",HUD_MENU_SIZE="Menügröße (px)",HUD_MENU_COLOR="Menüfarbe wählen",
        HUD_OPT_TITLE="HUD-Anzeige · Darstellung",HUD_OPT_W="Breite (px)",HUD_OPT_H="Höhe (px)",HUD_OPT_ALPHA="Deckkraft: %d %%",
        HUD_OPT_LOCK="Fixiert (klickdurchlässig)",HUD_OPT_CLEAR="Transparenter Hintergrund",HUD_BG_LINKED="Hintergrund wie im Workspace",HUD_OPT_BARE="Nur Wert anzeigen (Mini-HUD)",
        HUD_OPT_INFO="Änderungen siehst du sofort. „Abbrechen“ stellt den alten Stand wieder her. Das Original in OmniView bleibt unverändert.",HUD_OPT_SAVE="Fertig",HUD_OPT_LAYER="Ebene: %s",HUD_LAYER_back="ganz hinten",HUD_LAYER_normal="normal",HUD_LAYER_front="vorne",HUD_LAYER_top="ganz vorne",HUD_OPT_CANCEL="Abbrechen",
        OPT_LOG="Kampflog beim Login: %s",OPT_LOG_ask="jedes Mal fragen",OPT_LOG_always="immer starten",OPT_LOG_never="nie starten",TIP_OPT_LOG="Legt fest, ob OmniView beim Einloggen nach dem Kampflog fragt. „Immer starten“ schaltet es sofort und bei jedem Login ein, „nie starten“ fragt nicht mehr. Gilt für diesen Charakter.",OPT_LOOK="Erscheinungsbild",OPT_MAIN="Hauptfarbe wählen",OPT_ACCENT="Akzentfarbe wählen",WS_DUP="Duplizieren",WS_ONLY_CHAR="Nur auf diesem Charakter",WS_ALL_CHARS="Auf allen Charakteren zeigen",WS_COPY="%s · Kopie",WS_NEW_EMPTY="Leerer Workspace",WS_MORE="Weitere Workspaces auswählen",WS_DELETE="Workspace löschen?",WS_PACKAGE="Komponenten exportieren",
        OPT_LOOK_HINT="Presets setzen Haupt- und Akzentfarbe. Die Kugeln oben rechts öffnen denselben Farbwähler.",
        OPT_VIEW="Sprache und Ansicht",OPT_VIEW_HINT="Eine neue Sprache übernimmt OmniView beim nächsten Öffnen nach /reload.",OPT_MINIMAP_ON="Minimap-Knopf: an",OPT_MINIMAP_OFF="Minimap-Knopf: aus",
        REP_TITLE="Fehler melden oder Vorschlag machen",REP_HINT="Was ist passiert? (kurz)",REP_KIND_BUG="Art: Fehler",REP_KIND_IDEA="Art: Vorschlag",REP_HINT_IDEA="Dein Vorschlag (kurz)",
        REP_TEXT="Feedback an omniview.feedback@proton.me. Entwurf lokal vormerken, dann im Companion eine ZIP für deine E-Mail erstellen. Kein automatischer Versand.",
        REP_SEND="Vormerken",REP_SENT="Lokal gespeichert.",REP_OPEN="Melden",REP_OPEN_TIP="Fehler melden oder Vorschlag machen",REP_EMPTY="Bitte erst kurz beschreiben.",
        REP_CONFIRM="Entwurf lokal gespeichert. Nach dem Ausloggen im Companion unter „Fehler & Prüfung“ ansehen. Hänge die Diagnose-ZIP bei Bedarf selbst an deine E-Mail an.",
        REP_COMPANION="Ohne Companion kannst du die Adresse kopieren und direkt schreiben. Companion für lokale Diagnosen: %s",
        REP_COPY="Adresse kopieren",REP_QUEUE="An Companion übergeben",REP_QUEUE_RELOAD="Übergeben und neu laden",
        REP_STATE="Protokoll: %d Einträge, davon %d Fehler und %d Warnungen.",REP_DONE="Bericht %s angelegt. Nach dem Neuladen findet ihn der Companion unter „Fehlerberichte“.",
        REP_WINDOW="OmniView Fehlerbericht",
        CAUSE_merchant="Händler",CAUSE_auction="Auktionshaus",CAUSE_mail="Post",CAUSE_trade="Handel",
        CAUSE_trainer="Lehrer",CAUSE_taxi="Flugmeister",CAUSE_loot="Beute",CAUSE_quest="Questbelohnung",
        ["CAUSE_loot-model"]="Beute (vermutet)",CAUSE_service="Dienste (Talente, Bankfach …)",CAUSE_guildbank="Gildenbank",CAUSE_early="Ohne Beleg (älter)",CAUSE_unknown="Unbekannt (bitte melden)"},
    en={CAL_PROMPT="Choose the first and last day.",CAL_SINGLE="Choose a day.",CAL_PREV_YEAR="Previous year",
        CAL_NEXT_YEAR="Next year",CAL_PREV_MONTH="Previous month",CAL_NEXT_MONTH="Next month",
        CAL_today="Today",CAL_yesterday="Yesterday",CAL_week="This week",CAL_lastweek="Last week",
        CAL_month="This month",CAL_lastmonth="Last month",CAL_TIME="Adjust date and time if needed",
        NAV_WORKSPACE="Workspace",NAV_HUD="HUD",NAV_OPTIONS="Options",WS_DEFAULT="Overview",WS_NUMBER="Workspace %d",
        WS_RENAME="Rename workspace",WS_REMOVE="Remove",CANCEL="Cancel",
        ORB_MAIN="Main colour: background, surfaces and lines",ORB_ACCENT="Accent colour: selection, actions and highlights",
        REC_OFF="Recording off",
        RANGE_SESSION="Session",RANGE_HOUR="Last hour",RANGE_MINUTES="Last %d min",RANGE_HOURS="Last %d h",RANGE_DAYS="Last %d days",RANGE_TODAY="Today",RANGE_RESET="Since the daily reset",RANGE_WEEKRESET="Since the weekly reset",RANGE_WEEK="7 days",RANGE_ALL="All",RANGE_CUSTOM="Custom range",
        RANGE_APPLY="Apply range",
        SCOPE_CHAR="This character",SCOPE_ALL="All characters",SCOPE_RECORDED="Recorded characters",SCOPE_UNAVAILABLE="Character unavailable",
        LINE_DISPLAY="Time series display",LINE_GROUPED="Grouped values",LINE_RAW="Individual observations",LINE_SMOOTH="Moving average (3 groups)",LINE_RAW_LIMIT="Latest %d points · narrow the period to see earlier points",
        K_KILLS="Kills",K_NET="Net gold",K_GOLD_H="Gold per hour",K_XP_H="Experience per hour",K_ACTIVE="Active play time",
        K_INCOME="Income",K_TOP_MOBS="Most killed",K_MONEY_BY="Gold by cause",
        C_INDEXING="Reading data … %d %%",
        HISTORY_TITLE="Historical data is unavailable in this view",
        HISTORY_LIMITED="The game has loaded the history from %s on. Earlier events are missing in this result but are safe in the archive. You can load more history on the Storage page.",
        HISTORY_TOOLTIP="The result may be incomplete because older data is archived. Enable or load OmniView_History to use it here.",
        HISTORY_SHOW="Show history notices",HISTORY_HIDE="Hide history notices",
        C_JOIN_LIMIT="Too many records for this join.",
        CREATE_JOINS="Joins (%d)",CREATE_JOIN_TIME="Link by time",CREATE_JOIN_KIND="Kind of time link",CREATE_WITHIN="Window: %s",CREATE_WITHIN_ANY="any distance",JOIN_T_DURING="lies in this time span",JOIN_T_OVERLAP="overlaps",JOIN_T_BEFORE="before (window)",JOIN_T_AFTER="after (window)",JOIN_T_ASOF="last record before",CREATE_MORE="More …",TIP_CREATE_MORE="More calculations: percentile, gap or change to the previous record, calculate per group first, more groups, value classes and an own period for this value.",
        CALC_TITLE="More calculation · value %d",CALC_P="Percentile (1–99):",CALC_BASE="Calculated over:",CALC_EACH="every record",CALC_GAP="gap to previous (s)",CALC_DIFF="change to previous",
        CALC_OF="Calculate per group first, then over that:",COUNT_DAYS="%d d %d h",DATE_DAY="%d %b %Y",DATE_TIME="%d %b %H:%M",CALC_CLOCK_off="Clock: off",CALC_CLOCK_left="Time left (keeps running)",CALC_CLOCK_until="Time until then",CALC_CLOCK_since="Time since then",CALC_OF_OFF="off",CALC_OF_GROUP="per %s",CALC_GROUPS="More groups (table, bars …):",CALC_NONE="none",
        TIP_CALC_UNKNOWN="Keep records with a missing group value in a separate row, for example loot with no known boss.",CALC_UNKNOWN_LABEL="Unknown",CALC_UNKNOWN_ON="Include unknown group",CALC_UNKNOWN_OFF="Hide unknown group",CALC_CLASS="Value classes for group:",CALC_CLASS_HINT="Step (100) or limits (0,100,1000)",CALC_CLASS_SET="Set",CALC_CLASS_OFF="Remove",CALC_CLASS_BAD="Please enter a number or rising limits separated by commas.",CALC_CLASS_FIELD="Value classes only work for a group by a number field (e.g. amount, level).",
        CALC_RANGE="Period of this value only:",SPAN_TITLE="Form time spans",SPAN_HINT="Turns records of a source into time spans, e.g. equipment states, group membership or sightings. A span ends with its session at the latest.",SPAN_SOURCE="From source:",SPAN_BY_LABEL="Separately per:",SPAN_BY_NONE="– (all together)",SPAN_BY="per %s",SPAN_R_NEXT="until the next",SPAN_R_PAIR="from value to value",SPAN_R_GAP="with small gaps",SPAN_FIELD="Field …",SPAN_ON="Start at …",SPAN_OFF="End at …",SPAN_GAP="At most this many seconds apart:",SPAN_USE="Use",SPAN_COUNT="%s: %d time spans",SPAN_MISSING="Please complete the details.",SPAN_MAKE="Form time spans …",SPAN_NAME_NEXT="%s until the next",SPAN_NAME_PAIR="%s from %s to %s",SPAN_NAME_GAP="%s (gap ≤ %d s)",CREATE_UNIQUE="Pairs: %s",CREATE_UNIQUE_OFF="all matches",CALC_SPAN="Only records inside:",CALC_SPAN_OFF="– (all records)",CALC_SET_OWN="Own time spans (all)",CALC_SET_CAT="Own time spans: %s",CALC_SET_COMBAT="Fights",CALC_SET_ACTIVE="Active play time",CALC_AND="and in",CALC_OR="or in",CALC_MINUS="minus (e.g. fights, breaks):",CALC_R_MIN="Last %s minutes",CALC_R_HOURS="Last %s hours",CALC_R_DAYS="Last %s days",CALC_RANGE_CARD="like the component",CALC_SHIFT="Periods before:",CALC_DONE="Done",CALC_BAD="Cannot be calculated like this: %s",CALC_OK="Fits.",
        RANGE_YESTERDAY="Yesterday",RANGE_CALWEEK="This week",RANGE_LASTWEEK="Last week",RANGE_MONTH="This month",RANGE_LASTMONTH="Last month",RANGE_30="30 days",CREATE_JOIN_ADD="Add source",
        CREATE_JOIN_REMOVE="Remove join %d and later joins",CREATE_JOIN_ADD_KEY="Add field pair",
        CREATE_JOIN_DROP_KEY="Remove field pair %d",CREATE_JOIN_KEEP="Keep records without a match",
        CREATE_JOIN_INNER="Keep matching records only",
        C_PARTIAL_OFF="Incomplete: partly not recorded",C_SINCE="Data only since %s",C_ARCHIVED="Period lies in the archive",
        C_LOG_BIG="Large combat log (%s): right-click, then \"Load combat log\"",C_LOG_COMBAT="Loads after combat",LOG_LOAD="Load combat log (%s)",LOG_LOAD_TIP="Also reads the large day files of the chosen period. The game may pause briefly. /reload frees the memory again.",C_LOG_NONE="No combat log data yet",C_LOG_UNTIL="Combat log until %s",
        C_CANVAS_INDEXING="Loading … %d %%",C_CANVAS_EMPTY_CHAR="No values for this character",
        C_LOG_NO_PERIOD="No ability damage in this period",C_LOG_NO_CHARACTER="No ability damage for this character",
        C_LOG_NO_DAMAGE="Ability damage missing · Processing help",C_LOG_NO_MINUTES="Combat log minutes missing · process with Companion",C_LOG_NO_MINUTES_PERIOD="No combat log minutes in the selected period",LOG_HELP="Combat log help",
        LOG_TITLE="Combat log data",LOG_TOOLTIP="These values come from the official combat log. The Companion reads it while you play. About half a minute after a fight OmniView loads the new values by itself, as long as such a display is visible. This works up to eight times, after that /reload is enough. The Companion must be running with “Combat data while you are still playing” switched on. Without it the values are added after you play. Choose a longer period to see earlier sessions.",
        C_OFF="Not recorded",C_NODATA="No data yet",C_PER_ACTIVE="per active hour",
        C_ACTIVE="Breaks over 5 min do not count",C_EMPTY_LIST="No entries yet.",XP_UNIT="XP",
        WS_NOTE="Right click on a card: edit, export, move, remove. \"Library\" adds components or imports your own.",
        WS_EMPTY="This workspace is empty. Open the library to add components.",WS_MISSING="Component missing",
        WS_MISSING_HINT="The definition was removed from the library.",
        LIB_OPEN="Library",LIB_SEARCH="Search components",LIB_PREMADE="Ready-made",LIB_GROUP_TIP_basic="Everything OmniView records as single values, sorted by topic. Open a topic and add a value with \"+\".",
        LIB_GROUP_TIP_composed="Finished evaluations that combine several values. A good start if you do not want to build anything yourself.",
        LIB_GROUP_TIP_own="Components you created, received from your AI or imported.",
        LIB_ADD_TIP="Put it into the current workspace. You can also drag the row there.",LIB_REMOVE_TIP="Delete this component from your library.",
        LIB_TIP_SOURCE="Source: %s",LIB_TIP_VIEW="Display: %s",LIB_TIP_USE="Add it with \"+\" or drag it into the workspace.",LIB_FIELD_PAGE="More recorded fields (%d of %d)",LIB_FIELD_FIRST="Back to the start",LIB_UNIT_copper="Copper",LIB_UNIT_seconds="Seconds",LIB_NOT_FOUND="No matching components.",LIB_FOLD_OUT="Open the component side panel",LIB_FOLD_IN="Close the side panel",LIB_SUB="Add · share · import",LIB_ALL="All",LIB_STD="Standard",LIB_OWN="Own",LIB_BASIC="Building blocks",LIB_COMPOSED="Composed",LIB_OWN_GROUP="Own components",LIB_EMPTY="None yet. \"+ Create component\" or \"Import\".",LIB_SHARE="Share workspace",FILTER="Filter",PILL_LIVE="Live · about once a second",FOOT_TIP="Tip: edit the layout, then drag the corners",LIB_TITLE="Component library",LIB_IMPORT="Import",LIB_SPEC="Specification for AI",LIB_PACKAGE="Export this workspace's components as a package",EXPORT_PACKAGE_TITLE="Component package as text (to share or import)",
        LIB_SPEC_TITLE="OmniView specification for AI",
        SPEC_COMPACT="Compact",SPEC_FULL="Complete",
        SPEC_COMPACT_TIP="Primarily for free AI chats. The character count is limited so you can paste the specification in one message.",
        SPEC_FULL_TIP="All functions, sources, fields, rules and examples. Best for chats that accept longer texts or files.",
        SPEC_FULL_LINK="The complete edition is too long for the copy field. This is the compact one with the link to the complete one: an AI with internet access looks things up there itself. Press Ctrl+C, paste it into the AI and write your wish below it.",
        SPEC_NOTE="Everything is selected (%s characters): press Ctrl+C, paste it into the AI and write your wish below it. One piece, no second message.",
        AI_GUIDE_INTRO="Tell an AI such as ChatGPT, Claude or Gemini in plain words what you want to see. It shows you a draft first and then writes a component that you paste in here.",
        AI_GUIDE_S1="\"{SPEC_COMPACT}\" fits into almost every AI chat and is usually enough. \"{SPEC_FULL}\" includes all functions, sources and fields, but is very long. Ctrl+C copies the selected text.",
        AI_GUIDE_S2="Open the AI of your choice and start a new chat.",
        AI_GUIDE_S3="Ctrl+V into the input field, your wish below it, e.g. \"Show me my gold per hour.\" You can also attach a picture or sketch.",
        AI_GUIDE_S4="The AI first shows you a draft as a picture. Tell it whether it fits. Only then it sends the code: copy all of it, from { to } (use the code copy button or Ctrl+C).",
        AI_GUIDE_S5="Click \"Paste answer\" bottom right, Ctrl+V, then \"Check\" and \"{IMP_CURRENT}\". \"{IMP_ASK}\" helps with an error.",
        AI_GUIDE_S6="Done: the component is in your workspace and under \"Own\". If something is off, tell the AI what to change.",
        AI_GUIDE_WHERE="Also without this guide: at the very bottom of the library, \"Specification for AI\" copies the specification and \"Import\" above it pastes the answer.",
        AI_GUIDE_SAFE="The AI sees nothing from your game, only your description. Never put passwords or account data into it.",
        AI_GUIDE_HIDE="Hide the hint in the library",AI_GUIDE_SHOWN="The hint will be hidden",
        LIB_AI_TIP_TITLE="Recommended: let your AI build it",LIB_AI_TIP_SUB="You say what you want, it shows you a draft first.",
        AI_TIP_SHOW="Show AI hint",AI_TIP_HIDE="Hide AI hint",
        OPT_OPENMAP_ON="Maps: OpenMap",OPT_OPENMAP_OFF="Maps: game",MAP_SOURCE_OPEN="Use the maps of OpenMap",MAP_SOURCE_GAME="Use the maps of the game",TIP_OPT_OPENMAP="You have the add-on OpenMap installed. OmniView can show its zone maps: fully revealed and sharper when zoomed. One click switches between OpenMap and the maps of the game, for all maps. Cities and continents keep the maps of the game.",
        OPT_TIP_TRIGGER="Explanations: %s",OPT_OTHER_WS="Workspaces of other characters (%d)",TIP_OPT_OTHER_WS="Workspaces set to \"Only on this character\" appear only there. Here you can show one of them on this character as well.",OPT_TIP_hover="Hold mouse still",OPT_TIP_middle="Middle mouse button",
        TIP_OPT_TIP_TRIGGER="Sets how explanations open: when the mouse rests on an element for a moment, or only when you press the middle mouse button.",
        AI_GUIDE_TITLE="Let an AI build a component",
        AI_GUIDE_COPY="1. Copy specification",AI_GUIDE_IMPORT="5. Paste answer",
        CREATE_SENTENCE="Meaning: %s",CREATE_CUT="Map cut (optional): map ID · left · top · right · bottom (game coordinates 0–100)",
        CREATE_CUT_HERE="My map",CREATE_CUT_CLEAR="No cut",
        CREATE_CUT_STATE="Cut: map %d, %s",CREATE_CUT_WHOLE="whole map",CREATE_CUT_AREA="area %s–%s / %s–%s",
        LIB_HINT="\"+\" adds the component to the workspace. Your own: copy the specification, tell your AI what you want, import the answer.",
        CREATE_SIMPLE="Simple",CREATE_ADVANCED="Advanced",CREATE_IMPORT="Import",CREATE_PREVIEW="Live preview",
        CREATE_ONLY="Save to library",CREATE_PLACE="Save & place",CREATE_SOURCE="Data source",
        CREATE_AGG="Calculation",CREATE_FIELD="Field",CREATE_GROUP="One row per",CREATE_OP="Operation",CREATE_TERM="Operand %d",
        CREATE_FILTER="Only entries where",CREATE_FILTER_VALUE="Value",CREATE_FILTER_ADD="+ Filter",CREATE_REMOVE="Remove",
        CREATE_FILTERS="Active filters (click to remove)",CREATE_NO_FILTERS="No filters: all entries count",
        CREATE_PICK_VALUE="Values from your data",CREATE_NO_VALUES="No values recorded yet",
        CREATE_PICK_TEMPLATE="Choose a value and what it relates to.",CREATE_VALUE="Value",CREATE_PER="per / by",CREATE_PICK_VALUE="Choose value",B_VIEW="View",
        VAL_HEAD="Value %s at:",VAL_VENDOR="Vendor price",VAL_AUCTION="Auction house (else vendor)",VAL_MAX="Higher value",
        VAL_NONE="Do not count",VAL_RULE="Component rule",VAL_CARD="Component …",
        AGGN_median="Median",AGGN_percentile="Percentile",AGGN_variance="Variance",AGGN_stddev="Std. dev.",AGGN_spread="Range",AGGN_count="Count",AGGN_sum="Sum",AGGN_avg="Average",AGGN_min="Lowest",AGGN_max="Highest",AGGN_distinct="Distinct",AGGN_latest="Latest value",
        CREATE_TERMS_ADD="+ Operand",CREATE_FILTER_BAD="Value does not match the field.",E_SCOPE="Invalid character filter",
        LIB_CREATE="+ Create component",CREATE_TEMPLATE="Template",CREATE_VALUES="Additional values",CREATE_ADD_VALUE="+ Value",CREATE_FILTER_CHOOSE="Choose value …",CREATE_FILTER_PICK="Choose the value from the list.",CREATE_TO_ADVANCED="Open in advanced mode",PREVIEW_AS_TABLE="As table",PREVIEW_AS_VIEW="As view",CREATE_LIVE="Live map: %s",CREATE_LIVE_OFF="off",CREATE_PER_HOUR_ON="Per hour: on",CREATE_PER_HOUR_OFF="Per hour: off",CREATE_VALUATION="Valuation: %s",CREATE_VAL_DEFAULT="Default",CREATE_CLEAR="Clear",
        CREATE_CARD_MENU="Save as own component",CREATE_DONE="Saved “%s”.",CREATE_BAD="Could not save component.",
        ORIGIN_builtin="built-in",ORIGIN_own="own",ORIGIN_import="imported",
        V_METRIC="Figure",V_LIST="List",V_BAR="Bars",V_LINE="Line",V_TABLE="Table",V_TIMELINE="Timeline",V_MAP="Map",V_MODEL="3D figure",STEP_1="Data",STEP_2="Filter",STEP_3="Calculate",STEP_4="Order",STEP_5="Controls",
        STEP_HINT_1="What is it about? Choose the data and link more if needed.",STEP_HINT_2="What should count? Without a filter everything counts.",STEP_HINT_3="What is calculated, and one row for each what?",STEP_HINT_4="What comes first and how many rows?",STEP_HINT_5="Buttons and fields that steer filters and periods.",
        STEP_JOIN="More data",STEP_READY="Ready values",TIP_STEP_READY="Often used values with the fitting calculation and filter. Everything can be changed afterwards.",STEP_SORT="Order",STEP_LIMIT="Rows at most",SORT_auto="Automatic",SORT_value="Largest value first",SORT_asc="Lowest value first",SORT_key="By time or name",SORT_newest="Newest first",STEP_NO_ORDER="This display has no rows to sort.",
        STEP_CONTROL_NEW="New control",STEP_PANEL="Controls",STEP_CONTROLS="Available in this workspace. You find them as \"Control\" when choosing a filter value, the period or the valuation:",STEP_NO_CONTROLS="None yet. A new control is placed in the workspace as its own card. Afterwards you can choose it for a filter value, the period and the valuation.",
        CREATE_CONTROL="Control: %s",CREATE_ME="my character",RANGE_SINCE="since \"%s\"",RANGE_CONTROL="Period from \"%s\"",RANGE_BY_run="Follows: %s",RANGE_BY_last="Chosen period: %s",RANGE_BY_since="Since click: %s",RANGE_BY_minutes="Last minutes from: %s",RANGE_BY_hours="Last hours from: %s",RANGE_BY_days="Last days from: %s",
        IMP_READY="ready",IMP_LEFT="Left out, because OmniView does not know it here: %s",IMP_LINKED="The button \"%s\" was not connected to anything. It now resets the numbers of this display.",CTRL_IDLE="The button \"%s\" does not control anything yet. Edit the display, right click on the button › \"Count numbers here from the click\".",
        MODEL_AUTO="Automatic",MODEL_TARGET="Current target",MODEL_LAST_TARGET="Keep last target",MODEL_SHOW_CONTROLS="Show rotation and zoom controls",MODEL_HIDE_CONTROLS="Hide rotation and zoom controls",MODEL_ROTATE_LEFT="Rotate left",MODEL_ROTATE_RIGHT="Rotate right",MODEL_ZOOM_IN="Zoom in",MODEL_ZOOM_OUT="Zoom out",MODEL_UNKNOWN_RACE="Displayed figure's race unknown",MODEL_UNKNOWN="Unknown player",MODEL_PICK="Choose a player",MODEL_PICK_TIP="Choose the model source or a recorded player.",MODEL_NONE="3D figures are not available in this client.",
        MODEL_GROUP="Group",MODEL_GROUP_WITH_SELF="Show own figure too",MODEL_GROUP_WITHOUT_SELF="Hide own figure",MODEL_NO_GROUP="You are not in a group.",MODEL_NO_KILL="No player defeated yet.",HUD_WHEN="When to show …",HUD_WHEN_ROW="When …",HUD_WHEN_STATE="appears: %s",
        MODEL_NO_TARGET="Target a player near you. OmniView inspects them out of combat.",MODEL_EMPTY="No inspected players recorded yet.",MODEL_NOW="now",
        MODEL_STAGE1="Stand-in: your own body, the race was not recorded",MODEL_STAGE1_CLIENT="Stand-in: your own body, the game cannot show this race here",MODEL_STAGE2="Figure: same race, face and hair unknown",MODEL_STAGE3="Figure: real look",
        V_HEATMAP="Heatmap",V_HISTOGRAM="Histogram",V_SCATTER="Scatterplot",V_BOXPLOT="Box plot",V_SANKEY="Sankey",V_NETWORK="2D network",NET_PRESET="Overlapping sightings",NET_STYLE="Appearance",NET_SIZE="Node size",NET_STRENGTH="Line width",NET_COLOR="Node color",NET_LABELS="Labels",NET_weight="by weight",NET_degree="by connections",NET_uniform="uniform",NET_auto="automatic",NET_always="always",NET_hover="on hover",FLOW_FROM="From (field or =name)",FLOW_TO="To (field or =name)",FLOW_STAGE="Column %d",FLOW_BAD="Choose existing fields or fixed names using =. All flows need the same unit.",FLOW_EDGES="%s connections",FLOW_REST="%s more",FLOW_PENDING="Calculating",FLOW_PARTIAL="%s missing measurements · %s negative values",FLOW_LIMIT="Some connections exceed the display limit.",BOX_BAD="Choose a numeric measurement or a calculation per group.",BOX_MEDIAN="Median %s",BOX_NOTE="%s values · %s outliers",BOX_SAMPLE="Sample of %s from %s · %s outliers in sample",BOX_LIMIT="Too many groups for a box plot. Narrow the period or selection.",SCATTER_X="X axis",SCATTER_Y="Y axis",SCATTER_BAD="Choose two numeric fields for the axes.",SCATTER_SAMPLE="%s of %s points",SCATTER_MISSING="%s missing pairs",SCATTER_PAIRS="%s pairs",HIST_BOUNDS="Boundaries (0,100,200) or width (100)",HIST_FIELD="Measurement",HIST_BAD="Enter increasing class boundaries or a positive width and choose a numeric measurement.",HIST_MISSING="%s missing values",HEAT_PENDING="Calculating grid",HEAT_EMPTY="No values with map coordinates",HEAT_MISSING="%s missing positions · %s missing values",HEAT_LIMIT="Grid limit reached",HEAT_VALUES="Values per map cell",HEAT_SCALE="%s to %s per cell",MAP_CHOOSE="Choose area",TURN_RESET="Set upright again",MAP_AREA="Cut out an area",MAP_AREA_HINT="Click an area, such as a valley or a city · Right click cancels",MAP_AREA_TAKE="Click cuts out: %s",MAP_AREA_BUSY="Reading the outline …",MAP_AREA_NONE="The game names no explored area here. Use the scissors.",MAP_CELLS="Map grid",MAP_CELLS_N="%d × %d cells",MAP_SHOW="Show and hide layers",MAP_SHOW_ON="%s: visible",MAP_SHOW_OFF="%s: hidden",MAP_GAP="Gap in the trail",MAP_GAP_TEXT="No trail was recorded here between %s and %s.",HEAT_RECORDS="%s records",HEAT_POSITION="Choose a data source with map coordinates.",HEAT_MEASURE="Choose count, sum, average, minimum, maximum, or latest without an additional join.",V_PIE="Pie",V_CANVAS="Free surface",V_TIMER="Stopwatch",TIMER_HINT="A stopwatch with start, pause, resume and stop. Every stopped time span goes to the source “Own time spans”; other components can calculate with it (e.g. gold per run).",TIMER_CATEGORY="Category (free, e.g. farming, dungeon):",TIMER_IDLE_LABEL="Pause automatically after … minutes without activity (empty = never):",TIMER_RESUME_NONE="resume by hand only",TIMER_RESUME_ACTIVITY="resume on activity",TIMER_RESUME_COMBAT="resume at the next fight",TIMER_ZONE="Stop when leaving the zone",TIMER_USE="Recording runs on independently. The stopwatch only sets time marks; it controls nothing in the game.",TIMER_START="Start",TIMER_PAUSE="Pause",TIMER_RESUME="Resume",TIMER_STOP="Stop",TIMER_IDLE="Ready",TIMER_RUNNING="running",TIMER_PAUSED="paused",TIMER_AUTO_PAUSED="paused automatically",TIMER_LINE="active %s · paused %s",TIMER_LAST="Last: %s (%s active) · %d finished",TIMER_NONE="No finished time span yet.",PIE_OTHER="Other",
        MAP_LIVE_EMPTY="Current area unavailable", MAP_LIVE_LAST="Last known map. The current area is temporarily unavailable.", MAP_LIVE_HINT="Trail · ! Combat · Gold at loot locations",
        MAP_LIVE_ELSEWHERE="You are not on this map right now. Your trail from this session appears here once you have been here.",
        MAP_LAYERS="Map layers",MAP_LAYER_ON="Click: show layer",MAP_LAYER_OFF="Click: hide layer",
        MAP_MORE="and %d more",MAP_RECORDS="%s entries",MAP_LAYERS_EMPTY="No data with a position in this period",MAP_NO_PLACE="%s entries without a position",MAP_TOO_MANY="Very many entries: only part of them is shown",
        MAP_LIVE_NOTHING="No trail on this map in this session yet. Walk a bit, the line appears after a few seconds.", MAP_EMPTY="No kills with a position", MAP_TILES="Map artwork unavailable",
        LAYER_MENU="Edit map layer",
        ROUTE_MENU="Route from recording", ROUTE_TITLE="Share a recorded route",
        ROUTE_FROM="Start (YYYY-MM-DD HH:MM:SS)", ROUTE_TO="End (YYYY-MM-DD HH:MM:SS)",
        ROUTE_NOTE="The export contains maps and waypoints. Blank uses the earliest or latest available time.",
        ROUTE_EXPORT="Open as text", ROUTE_PLACE="Save in workspace", ROUTE_NAME="Route",
        ROUTE_SCOPE="There is no active character for the selected scope.",
        ROUTE_TIME="Enter a valid time range.", ROUTE_FULL="This workspace is full.",
        ROUTE_empty="No continuous route was recorded during this time.",
        ROUTE_limit="This route is too long. Select a shorter range.",
        ROUTE_indexing="The index is building. Try again shortly.",
        ROUTE_history="History is missing for this range. Load it or select a shorter range.",
        MAP_COUNT="%s kills", MAP_ZONE="Map %d", MAP_CYCLE="%s  ›", MAP_NAVIGATION="Mouse wheel zooms · Drag moves the part shown (kept) · 1:1 resets",MAP_FIT="Map view",MAP_FIT_WHOLE="Show whole map",MAP_FIT_FILL="Map fills the element",MAP_CUT="Cut out a part (scissors)",MAP_UNCUT="Show the whole map",MAP_RECUT="Draw the cut again",MAP_CUT_HERE="Cut this map",MAP_OPTIONS="Map and outline",MAP_OPTIONS_TIP="Choose the map, change its outline or show the whole map again.",MAP_PICK="Choose map",MAP_PICK_HERE="Where I am now",MAP_CUT_HINT="Hold the left button and draw the outline · Release to cut · Right click cancels",
        FILTER_ADD="+ Filter",FILTER_SEL="Selection",FILTER_WS_TITLE="Workspace filter",FILTER_CARD_TITLE="Filter of this card",
        FILTER_FIELD="Field",FILTER_VALUE="Value",FILTER_APPLY="Add",FILTER_CLEAR="Remove all",FILTER_HINT="Shows only matching entries in every suitable card of this workspace. Example: \"Zone is Westfall\". Clicking a row or column of a card selects as well.",FILTER_EFFECT="Applies to %d of %d cards. Cards that do not know \"%s\" stay unchanged.",FILTER_EFFECT_CARD="Applies to this card only: only entries where \"%s\" matches count.",FILTER_EFFECT_EMPTY="No cards in this workspace yet. The filter applies as soon as cards with \"%s\" are added.",
        FILTER_CARD_HINT="Applies to this card only. The workspace filters apply as well.",FILTER_NONE="No filters.",MENU_FILTER="Filter …",
        TBL_KEY="Entry",TBL_VALUE="Value",TBL_N="Count",TBL_SHARE="Share",AXIS_MAX="Maximum %s",AXIS_TITLE="%s by %s",FLOW_TIP_IN="In: %s",FLOW_TIP_OUT="Out: %s",FLOW_TIP_SHARE="%s of the column",
        AGG_avg="Average %s",AGG_min="Lowest %s",AGG_max="Highest %s",AGG_distinct="Distinct %s",TL_COUNT="%d events",
        MENU_TIMELINE="Timeline …",TIP_MENU_TIMELINE="Wheel to browse, Ctrl and wheel to zoom.",MENU_RULES="Rules and switches",TIP_MENU_RULES="Set visibility, colours and click filters for this card.",MENU_EDIT="Edit",MENU_EXPORT="Export as text",MENU_LEFT="Move forward",MENU_RIGHT="Move back",MENU_REMOVE="Remove from workspace",
        EXPORT_TITLE="Component as text (to share or import)",
        B_TITLE="Edit component",B_NAME="Title",B_PERIOD="Period",B_SCOPE="Characters",B_RANGE_WS="As workspace",
        B_SAVE="Apply",B_HINT="Applies to this card only; the definition in the library stays as it is.",
        IMP_TITLE="Import component",IMP_HINT="Paste a definition (JSON) or your AI's whole answer. Check first, then save. Nothing is executed.",
        IMP_TARGET="Into another workspace …",IMP_CURRENT="Into current workspace",IMP_WORKSPACE_SAVE="Import workspace",IMP_SPACE="Not enough space. Check destination and library.",IMP_CHECK="Check",IMP_ASK="Let the AI check it",IMP_ASK_TIP="Copies what OmniView understood, or the error it reports. Paste it into the same chat: your AI compares it with your wish and corrects it.",IMP_ASK_NOTE="Everything is selected: press Ctrl+C and paste it into the same chat with your AI. If it sends a new JSON, paste that here. If it writes \"OK\", you can save.",IMP_SAVE="Save and add",IMP_DONE="%d component(s) saved and added.",
        IMP_PACKAGE="Package \"%s\" with %d component(s):",ROWS_WINDOW="%d–%d of %d",IMP_ROWS="%d rows",IMP_PIECES="%d pieces",
        E_IN_PACKAGE="Component %d",E_JSON_AT="Line %d, column %d: %s",E_NOT_OBJECT="Not a JSON object",
        E_UNKNOWN_KEY="Unknown key",E_FORMAT="\"omniview\" must be \"component/1\", \"component/2\" or \"package/1\"",
        E_ID="Invalid id (a-z, 0-9, - and _, at most 40)",E_TITLE="Title missing, too long or containing \"|\"",
        E_VIEW="Unknown view (metric, list, bar)",E_TEXT="Text too long or containing \"|\"",E_UNIT="Unknown unit",
        E_LABELS="Unknown labels",E_RANGE="Invalid period",E_STYLE="Invalid style",
        E_METRIC_QUERY="A figure needs \"formula\", not \"query\"",E_DEFS="Invalid \"defs\"",E_FORMULA="Invalid formula",
        E_ROWS_FORMULA="Lists and bars need \"query\", no formula",E_QUERY="Invalid query",E_PACKAGE="Package without a valid component list",
        E_DUPLICATE_ID="Duplicate id in package",E_LIBRARY_FULL="Library full",E_PARTS="Invalid parts",E_SHAPE="Invalid shape",E_MAPCUT="Invalid map cut (mapCut)",E_VALUE="Invalid value",
        J_UNTERMINATED_STRING="Text without closing quote",J_BAD_ESCAPE="Invalid escape",J_CONTROL_CHARACTER="Control character in text",
        J_TOO_DEEP="Nested too deeply",J_TOO_MANY_VALUES="Too many values",J_EXPECTED_KEY="Key in quotes expected",
        J_DUPLICATE_KEY="Duplicate key",J_EXPECTED_COLON="Colon expected",J_EXPECTED_COMMA="Comma or bracket expected",
        J_NULL="null is not allowed",J_UNEXPECTED="Unexpected character",J_BAD_NUMBER="Invalid number",J_TRAILING_TEXT="Text after the end",
        J_TOO_LARGE="Too large",
        HUD_TITLE="HUD",HUD_TEXT="In layout edit mode, drag a card out of the OmniView window or choose “Show on HUD” from its menu.",
        HUD_ADD="Show on HUD",HUD_EMPTY="No displays on the HUD.",HUD_LOCK="Lock",HUD_UNLOCK="Unlock",
        HUD_REMOVE="Remove from HUD",HUD_STATE_LOCKED="locked",HUD_STATE_FREE="movable",HUD_MAX="The HUD already has %d displays.",
        HUD_EYEBROW="GAME SCREEN",HUD_SUMMARY="%d displays · %d visible",HUD_SHOW_ALL="Show all",HUD_HIDE_ALL="Hide all",
        HUD_SEARCH="Search displays …",HUD_SHOW="Show",HUD_HIDE="Hide",HUD_LOCATE="Locate",HUD_OPTIONS="Options",
        HUD_STATE_HIDDEN="hidden",HUD_STATE_OTHER="only on other characters",HUD_STATE_CHAR="this character only",HUD_ADD_CHAR="Here too",HUD_GEOM="%d × %d · X %d / Y %d · %s",HUD_NONE_MATCH="No matching displays.",
        HUD_NEW="New display: %s",HUD_ADD_BUTTON="+ Add to HUD",HUD_VIEW="Close OmniView and view HUD",
        HUD_NOTE="New display: drag a card from the workspace onto the HUD. Right click on a display: lock, options, remove. Hiding and removing only affect the HUD display; the component is kept.",
        HUD_FIX="Lock",HUD_MENU_OPTIONS="Options …",HUD_MENU_EDIT="Edit …",
        HUD_MENU_SHOW="HUD menu button",HUD_MENU_X="Menu horizontal (%)",HUD_MENU_Y="Menu vertical (%)",HUD_MENU_SIZE="Menu size (px)",HUD_MENU_COLOR="Choose menu colour",
        HUD_OPT_TITLE="HUD display · Appearance",HUD_OPT_W="Width (px)",HUD_OPT_H="Height (px)",HUD_OPT_ALPHA="Opacity: %d %%",
        HUD_OPT_LOCK="Locked (click-through)",HUD_OPT_CLEAR="Transparent background",HUD_BG_LINKED="Use workspace background",HUD_OPT_BARE="Show value only (mini HUD)",
        HUD_OPT_INFO="Changes show at once. “Cancel” restores the previous state. The original in OmniView stays unchanged.",HUD_OPT_SAVE="Done",HUD_OPT_LAYER="Layer: %s",HUD_LAYER_back="at the back",HUD_LAYER_normal="normal",HUD_LAYER_front="in front",HUD_LAYER_top="topmost",HUD_OPT_CANCEL="Cancel",
        OPT_LOG="Combat log at login: %s",OPT_LOG_ask="ask every time",OPT_LOG_always="always start",OPT_LOG_never="never start",TIP_OPT_LOG="Sets whether OmniView asks about the combat log when you log in. \"Always start\" switches it on now and at every login, \"never start\" stops asking. Applies to this character.",OPT_LOOK="Appearance",OPT_MAIN="Choose main colour",OPT_ACCENT="Choose accent colour",WS_DUP="Duplicate",WS_ONLY_CHAR="Only on this character",WS_ALL_CHARS="Show on all characters",WS_COPY="%s · Copy",WS_NEW_EMPTY="Empty workspace",WS_MORE="Choose more workspaces",WS_DELETE="Delete workspace?",WS_PACKAGE="Export components",
        OPT_LOOK_HINT="Presets set main and accent colour. The orbs at the top right open the same colour picker.",
        OPT_VIEW="Language and view",OPT_VIEW_HINT="OmniView takes a new language the next time it opens after /reload.",OPT_MINIMAP_ON="Minimap button: on",OPT_MINIMAP_OFF="Minimap button: off",
        REP_TITLE="Report a problem or suggest something",REP_HINT="What happened? (briefly)",REP_KIND_BUG="Type: problem",REP_KIND_IDEA="Type: suggestion",REP_HINT_IDEA="Your suggestion (short)",
        REP_TEXT="Email omniview.feedback@proton.me. Save a draft and create a ZIP in the Companion to attach yourself. Nothing is sent automatically.",
        REP_SEND="Save draft",REP_SENT="Saved locally.",REP_OPEN="Report",REP_OPEN_TIP="Report an error or make a suggestion",REP_EMPTY="Please describe it briefly first.",
        REP_CONFIRM="Draft saved locally. After logout, review it in the Companion under Errors & checks. Attach the diagnostic ZIP to your email if needed.",
        REP_COMPANION="Without the Companion, copy the address and email us directly. Companion for local diagnostics: %s",
        REP_COPY="Copy address",REP_QUEUE="Hand to Companion",REP_QUEUE_RELOAD="Hand over and reload",
        REP_STATE="Log: %d entries, %d errors and %d warnings.",REP_DONE="Report %s created. After the reload the Companion finds it under \"Error reports\".",
        REP_WINDOW="OmniView error report",
        CAUSE_merchant="Merchant",CAUSE_auction="Auction house",CAUSE_mail="Mail",CAUSE_trade="Trade",
        CAUSE_trainer="Trainer",CAUSE_taxi="Flight master",CAUSE_loot="Loot",CAUSE_quest="Quest reward",
        ["CAUSE_loot-model"]="Loot (presumed)",CAUSE_service="Services (talents, bank slot …)",CAUSE_guildbank="Guild bank",CAUSE_early="No receipt (older)",CAUSE_unknown="Unknown (please report)"},
}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do L.TEXT[lang][k]=v end end

-- Formatting --------------------------------------------------------------------------------------
local COIN={"Interface\\MoneyFrame\\UI-GoldIcon","Interface\\MoneyFrame\\UI-SilverIcon","Interface\\MoneyFrame\\UI-CopperIcon"}
local function money(copper)
    if copper==nil then return "–" end
    local sign=copper<0 and "-" or ""
    copper=math.floor(math.abs(copper)+0.5)
    local g,s,c=math.floor(copper/10000),math.floor(copper%10000/100),copper%100
    local function part(v,i) return v.."|T"..COIN[i]..":0:0:2:0|t" end
    if g>0 then return sign..L.number(g).."|T"..COIN[1]..":0:0:2:0|t "..part(s,2) end
    if s>0 then return sign..part(s,2).." "..part(c,3) end
    return sign..part(c,3)
end
S.Money=money
local FORMAT={
    count=function(v) return v and L.number(v) or "–" end,
    copper=money,
    map=function(v) return type(v)=="number" and ns.WorkspaceProvider.keyLabel("map",v,L.lang and L.lang() or "de") or "–" end,
    ["copper/h"]=function(v) return v and money(v).." /h" or "–" end,
    ["copper/min"]=function(v) return v and money(v).." /min" or "–" end,
    ["xp/h"]=function(v) return v and L.number(v).." "..T("XP_UNIT").."/h" or "–" end,
    seconds=function(v) return v and L.duration(v) or "–" end,
    -- R4-189: what is left, always in the two units that matter; points in time
    countdown=function(v)
        if type(v)~="number" or v~=v or math.abs(v)>=2^53 then return "–" end
        v=math.max(0,math.floor(v))
        local d,h,m=math.floor(v/86400),math.floor(v%86400/3600),math.floor(v%3600/60)
        if d>0 then return string.format(T("COUNT_DAYS"),d,h) end
        if h>0 then return string.format("%d h %02d min",h,m) end
        return string.format("%d:%02d min",m,v%60)
    end,
    time=function(v) return type(v)=="number" and v>0 and v<2^40 and date("%H:%M",v) or "–" end,
    date=function(v) return type(v)=="number" and v>0 and v<2^40 and date(T("DATE_DAY"),v) or "–" end,
    datetime=function(v) return type(v)=="number" and v>0 and v<2^40 and date(T("DATE_TIME"),v) or "–" end,
    number=function(v) return v and L.number(math.floor(v*100+0.5)/100) or "–" end,
    xp=function(v) return v and L.number(v).." "..T("XP_UNIT") or "–" end,
    ratio=function(v) return v and L.number(math.floor(v*1000+0.5)/10).." %" or "–" end,
    ["count/h"]=function(v) return v and L.number(math.floor(v*10+0.5)/10).." /h" or "–" end,
    ["count/min"]=function(v) return v and L.number(math.floor(v*100+0.5)/100).." /min" or "–" end,
    ["number/min"]=function(v) return v and L.number(math.floor(v*100+0.5)/100).." /min" or "–" end,
    ["xp/min"]=function(v) return v and L.number(math.floor(v*100+0.5)/100).." "..T("XP_UNIT").."/min" or "–" end,
    ["copper/count"]=money,
    ["xp/count"]=function(v) return v and L.number(math.floor(v+0.5)).." "..T("XP_UNIT") or "–" end,
}
FORMAT.text=function(v)
    if v==nil or v=="" then return "–" end
    return type(v)=="string" and v or ns.WorkspaceProvider.keyLabel(nil,v,L.lang and L.lang() or "de")
end
for _,field in ipairs({"item","spell","quest","npc"}) do
    FORMAT[field]=function(v) return type(v)=="number" and ns.WorkspaceProvider.keyLabel(field,v,L.lang and L.lang() or "de") or "–" end
end
for _,field in ipairs({"class","race","sex"}) do
    FORMAT[field]=function(v) return v~=nil and v~="" and ns.WorkspaceProvider.keyLabel(field,v,L.lang and L.lang() or "de") or "–" end
end
FORMAT.yards,FORMAT["yards/h"]=FORMAT.number,FORMAT.number
-- R4-201: the style of the element being drawn; every number of it is written the way the player chose
local showing
function S.ShownStyle() return showing end
function S.PlainValue(unit,v) return (FORMAT[unit] or FORMAT.count)(v) end
local COIN_OF={gold=1,silver=2,copper=3}
function S.ScaledValue(unit,v,style,short)
    local Change=ns.WorkspaceChange
    local scale=Change.scale(unit,style)
    local n=v/scale[2]
    local tail=scale[3] or "|T"..COIN[COIN_OF[style.numbers]]..":0:0:2:0|t"
    return (short and ns.WorkspaceRoom.brief(n) or Change.decimal(n))..tail..(unit:find("/h",1,true) and "/h" or "")
end
local function rateNumber(value)
    if type(value)~="number" then return "–" end
    if value~=0 and math.abs(value)<0.01 then
        local text=string.format("%.3g",value)
        return L.lang()=="de" and (text:gsub("%.",",")) or text
    end
    return ns.WorkspaceChange.decimal(value)
end

local function format(unit,v,style)
    style=style or showing
    if type(unit)=="string" and unit:sub(1,5)=="rate|" then
        local base,seconds=unit:match("^rate|([^|]+)|(.+)$")
        base=base or unit:sub(6)
        local value
        if base=="count" or base=="number" then value=rateNumber(v)
        elseif base=="xp" and type(v)=="number" then value=rateNumber(v).." "..T("XP_UNIT")
        else value=format(base,v,style) end
        local span=tonumber(seconds)
        if v==nil or not span then return value end
        if span%3600==0 then return value.." / "..rateNumber(span/3600).." h" end
        if span%60==0 then return value.." / "..rateNumber(span/60).." min" end
        return value.." / "..rateNumber(span).." s"
    end
    if v~=nil and type(unit)=="string" and unit:sub(1,5)=="name|" then return ns.WorkspaceProvider.unitLabel(unit,v,L.lang and L.lang() or "de") or tostring(v) end
    if type(v)=="string" then return FORMAT.text(v) end
    if style and type(v)=="number" and v==v and math.abs(v)<2^53 then
        if ns.WorkspaceChange.scale(unit,style) then return S.ScaledValue(unit,v,style,style.shortNumbers) end
        if style.shortNumbers and not (unit=="seconds" and style.durationClock) then
            local before=showing
            showing=style
            local text=ns.WorkspaceRoom.short(unit,v)
            showing=before
            return text
        end
    end
    if unit=="seconds" and style and style.durationClock and type(v)=="number" and v==v and math.abs(v)<2^53 then
        local seconds=math.floor(math.abs(v)+0.5)
        return string.format("%s%d:%02d:%02d",v<0 and "-" or "",math.floor(seconds/3600),math.floor(seconds/60)%60,seconds%60)
    end
    return (FORMAT[unit] or FORMAT.count)(v)
end
S.FormatValue=format
-- a value on an axis: as short as it can be (2 g instead of 2 g 0 s)
function S.FormatTick(unit,v)
    if (unit=="copper" or unit=="copper/h") and type(v)=="number" and v~=0 and not ns.WorkspaceChange.scale(unit,showing) then
        local a=math.floor(math.abs(v)+0.5)
        local sign,tail=v<0 and "-" or "",unit=="copper/h" and " /h" or ""
        for i,size in ipairs({10000,100}) do
            if a>=size and a%size==0 then return sign..L.number(a/size).."|T"..COIN[i]..":0:0:2:0|t"..tail end
        end
    end
    return format(unit,v)
end
-- "Yards by day": what a chart measures and what it is split by
function S.ChartTitle(query)
    if type(query)~="table" then return "" end
    local Prov=ns.WorkspaceProvider
    local m=query.measure or {}
    local what
    if m.agg==nil or m.agg=="count" or not m.field then what=Prov.recordNoun(query.source,L.lang())
    else
        local base=Prov.fieldLabel(m.field,L.lang())
        what=m.agg=="sum" and base or T("AGG_"..m.agg,base)
    end
    local by=type(query.group)=="table" and query.group.field or query.group
    return type(by)=="string" and T("AXIS_TITLE",what,Prov.fieldLabel(by,L.lang())) or what
end

-- R4-193: the waiting text says how far it is (a source that is read afterwards counts from the same 100 %)
function S.IndexingText(short)
    local P=ns.WorkspaceProvider
    local part=P.progress and P.progress()
    return T(short and "C_CANVAS_INDEXING" or "C_INDEXING",part and math.floor(part*100) or P.state.ready and 99 or 0)
end
local COVERAGE={indexing="C_INDEXING",archived="C_ARCHIVED",off="C_OFF",["no-data"]="C_NODATA",empty="C_NODATA"}
local function caption(status,default)
    if status=="join-limit" then return T("C_JOIN_LIMIT") end
    if status=="partial" then return T("C_PARTIAL_OFF") end
    if status=="indexing" then return S.IndexingText() end
    return COVERAGE[status] and T(COVERAGE[status]) or default or ""
end

-- Workspace -----------------------------------------------------------------------------------------
-- M3: the workspace shows the components listed in ws.items (definitions from the library, see
-- Workspace/Spec.lua). Right click on a card: edit (title, period, characters), export, move, remove.
-- "Library" opens the side bar with built-in, own and imported components and the import dialog.
local RANGES={{"session",{last="session"},"RANGE_SESSION"},{"today",{last="today"},"RANGE_TODAY"},
    {"week",{days=7},"RANGE_WEEK"},{"all",{last="all"},"RANGE_ALL"}}

-- WoW fonts have no ✓ glyph; the ready check texture stands in (owner screenshot 13.12.2026)
S.CHECK_MARK="|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t"
local VIEW_NAMES={model="V_MODEL",metric="V_METRIC",list="V_LIST",bar="V_BAR",line="V_LINE",table="V_TABLE",timeline="V_TIMELINE",map="V_MAP",heatmap="V_HEATMAP",histogram="V_HISTOGRAM",scatter="V_SCATTER",boxplot="V_BOXPLOT",sankey="V_SANKEY",network="V_NETWORK",pie="V_PIE",canvas="V_CANVAS",timer="V_TIMER"}
function S.RangeLabel(id)
    if type(id)=="table" then
        -- R1-03: own periods show their bounds
        if type(id.from)=="number" and type(id.to)=="number" then
            local f=date or os.date
            local pat=(L.lang and L.lang()=="en") and "%m/%d %H:%M" or "%d.%m. %H:%M"
            return f(pat,id.from).."–"..f(pat,id.to)
        end
        if type(id.since)=="string" then return T("RANGE_SINCE",id.since) end
        if type(id.run)=="string" then return T("RANGE_CONTROL",id.run) end
        if type(id.last)=="table" then return T("RANGE_CONTROL",tostring(id.last.var)) end
        for _,k in ipairs({"shift","minutes","hours","days"}) do if type(id[k])=="table" then return T("RANGE_CONTROL",tostring(id[k].var)) end end
        -- R4-07: fixed periods of a component (hours, days, session …)
        if type(id.minutes)=="number" then return T("RANGE_MINUTES",id.minutes) end
        if type(id.hours)=="number" then return id.hours==1 and T("RANGE_HOUR") or T("RANGE_HOURS",id.hours) end
        if type(id.days)=="number" then return id.days==7 and T("RANGE_WEEK") or T("RANGE_DAYS",id.days) end
        if type(id.last)=="string" then for _,r in ipairs(RANGES) do if r[2].last==id.last then return T(r[3]) end end end
        return T("RANGE_CUSTOM")
    end
    for _,r in ipairs(RANGES) do if r[1]==id then return T(r[3]) end end
    return T("RANGE_ALL")
end

local function workspaceSettings()
    local ws=S.activeWorkspace()
    if ws.range==nil then ws.range="session" end
    if ws.scope~="all" then ws.scope="character" end
    return ws
end
local function rangeOf(ws)
    if type(ws.range)=="table" then
        local custom=ns.WorkspaceLayout.workspaceRange(ws.range)
        if custom then return custom end
    end
    for _,r in ipairs(RANGES) do if r[1]==ws.range then return r[2] end end
    return RANGES[1][2]
end
local function lang() return L.lang and L.lang() or "de" end

local function chip(parent,label,onClick,width)
    -- also used by UI/WorkspaceBoard.lua (S.Chip)
    local b=ns.Theme.CreateButton(parent,label,width or 96,22,"default",onClick)
    function b:SetActive(on)
        self.active=on
        ns.Theme.SetBorderColor(self,on and "accent" or "border")
        self.label:SetTextColor(ns.Theme.Color(on and "accent" or "text"))
    end
    b:HookScript("OnLeave",function(self) if self.active then self:SetActive(true) end end)
    return b
end

S.Chip=chip

local CAPTIONS={["per-active"]="C_PER_ACTIVE",active="C_ACTIVE"}
local function defCaption(def)
    local c=def.caption
    if not c then return "" end
    return CAPTIONS[c] and T(CAPTIONS[c]) or c
end
local function rowsNote(r)
    local d=defCaption(r.def)
    if rawget(r,"window") then d=r.window..(d~="" and " · "..d or "") end
    if d=="" and r.since then return T("C_SINCE",(date or os.date)(lang()=="en" and "%m/%d %H:%M" or "%d.%m. %H:%M",r.since)) end
    return d
end

local function workspaceActor(ws,item,def)
    local journal=ns.ReloadedJournal
    local scope=item.scope or def.scope
    if type(scope)=="table" then scope=ns.WorkspaceControls.scope(ns.WorkspaceControls.get(ws,scope.var,def)) end
    if not scope and type(ws.scopeActor)=="number" then return ns.WorkspaceProvider.character(ws.scopeActor),true end
    -- third result (R4-315): only the default of the workspace, nobody chose this character for the element
    if (scope or ws.scope)=="character" then return journal and journal.actor,true,not scope end
    return nil,false
end

function S.recordedCharacters()
    local journal=ns.ReloadedJournal
    local characters={}
    for id,info in pairs(journal and journal.alias or {}) do
        if type(id)=="number" and type(info.name)=="string" and info.name~="" then
            local label=info.name
            if type(info.realm)=="string" and info.realm~="" then label=label.." · "..info.realm end
            characters[#characters+1]={id=id,label=label}
        end
    end
    table.sort(characters,function(a,b)
        if a.label==b.label then return a.id<b.id end
        return a.label<b.label
    end)
    return characters
end

-- M5: filters of a card: the workspace filters (ws.where), the linked selection (ws.select) and the
-- card's own filter (item.where). Returns a scope table or nil.
local TL_MAX=60
local timelines=setmetatable({},{__mode="k"})
function S.filterScope(ws,item,def)
    local list={}
    for _,c in ipairs(type(ws)=="table" and type(ws.where)=="table" and ws.where or {}) do list[#list+1]=c end
    local sel=type(ws)=="table" and ws.select
    if type(sel)=="table" and sel.field and sel.page then list[#list+1]={sel.field,"eq",sel.value} end
    for _,c in ipairs(type(item)=="table" and type(item.where)=="table" and item.where or {}) do list[#list+1]=c end
    local link=def and def.interaction
    local owner=ws
    if link and link.listen then
        if ws and ws.link and S.hudLink then
            local _,linked=S.hudLink(ws)
            owner=linked or ws
        end
        local key=ns.WorkspaceConditions.get(owner,link.listen)
        if key~=nil then list[#list+1]={link.field,"eq",key} end
    end
    return #list>0 and {where=list} or nil
end
-- R4-30: one diagnostic line whenever the outcome of a live map changes (map, player map, trail size,
-- status, session start). Counts only, no positions.
local liveNotes={}
function S.noteLiveMap(map,here,maps,c,range)
    local g=maps and maps[1]
    local pts=0
    for _,r in ipairs(g and g.routes or {}) do pts=pts+#r end
    local from=ns.WorkspaceQuery and ns.WorkspaceQuery.resolveRange(nil,range) or 0
    local key=table.concat({tostring(map),tostring(here),tostring(g and #g.routes or -1),tostring(c and c.status),tostring(from)},"|")
    if liveNotes[map or 0]==key then return end
    liveNotes[map or 0]=key
    if ns.Diag then ns.Diag.info("workspace","live map=%s here=%s routes=%d points=%d fights=%d coins=%d status=%s from=%s",
        tostring(map),tostring(here),g and #g.routes or -1,pts,g and #(g.fights or {}) or -1,g and #(g.coins or {}) or -1,
        tostring(c and c.status),tostring(from)) end
end
-- Evaluates one item: {kind="metric", value, unit, status} or {kind="rows", rows, unit, status}.
function S.evaluateItem(item,ws,definition,previous)
    local Spec,Q=ns.WorkspaceSpec,ns.WorkspaceQuery
    local def=definition or Spec.get(item.ref)
    if not def then return {missing=true} end
    -- R4-35: put the values of the controls in before anything is calculated
    def=ns.WorkspaceControls.resolve(def,ws)
    local range=Spec.itemRange(item) or def.range or rangeOf(ws)
    local J=ns.ReloadedJournal
    local actor,_,loose=workspaceActor(ws,item,def)
    local scope=S.filterScope(ws,item,def)
    if actor then scope=scope or {}; scope.actor,scope.loose=actor,loose or nil end
    if def.canvas then scope=ns.WorkspaceCanvas.priceScope(def.canvas,item,scope) end
    local values,historyMissing={}
    for i,part in ipairs(def.parts and def.parts.values or {}) do
        local r=Q.evaluate(part.formula,def.defs,range,scope)
        historyMissing=historyMissing or r.historyMissing
        values[i]={value=r.value,unit=ns.WorkspaceChange.unit(part.formula,part.unit or r.unit),status=r.status}
    end
    if def.view=="canvas" then
        return {def=def,kind="canvas",values=values,status="ok",range=range,scope=scope,historyMissing=historyMissing}
    end
    if def.view=="model" then
        return {def=def,kind="model",values=values,status="ok",range=range,scope=scope}
    end
    if def.view=="timer" then
        return {def=def,kind="timer",values=values,status="ok",range=range,scope=scope}
    end
    if def.view=="metric" then
        local r=Q.evaluate(def.formula,def.defs,range,scope)
        return {def=def,kind="metric",values=values,range=range,scope=scope,value=r.value,unit=ns.WorkspaceChange.unit(def.formula,Q.displayUnit(r.unit,def.unit)),status=r.status,
            historyMissing=historyMissing or r.historyMissing,primaryHistoryMissing=r.historyMissing,recordingOff=r.recordingOff,log=r.log}
    end
    if def.view=="heatmap" then
        local heat=Q.heatPoints(def.query,range,scope,item and item.mapCells or def.cells or not S.HeatTiles(def,item) and ns.WorkspaceHeat.CELLS or nil)
        return {def=def,kind="map",values=values,range=range,scope=scope,maps=heat.maps,heat=heat,
            status=heat.coverage.status or "ok",historyMissing=historyMissing or heat.coverage.historyMissing}
    end
    if def.view=="map" then
        local maps,c={},{}
        local here,liveMap
        if def.mapLayers or def.mapViews then
            maps,c=ns.WorkspaceMapLayers.evaluate(ns.WorkspaceMapViews.layers(def,item),range,scope,
                ns.WorkspaceMapLayers.offNow(ns.WorkspaceMapViews.layers(def,item),item and item.mapOff,{defs=def.defs,range=range,scope=scope,workspace=ns.WorkspaceControls.owner(ws),def=def}),ns.WorkspaceMapDeck.wants(item))
        elseif def.liveMap then
            -- R4-30 (13.12.2026): a cut shows the trail of its own map, wherever the player is now
            here=ns.WorkspaceMapView.playerMap()
            local cut=ns.WorkspaceMapView.cutOf(item)
            liveMap=cut or here or (previous and previous.def==def and previous.liveMap)
            maps,c=ns.WorkspaceRoute.live(liveMap,J and J.actor,range,def.liveMap,scope)
            c.lastKnown=not cut and not here and liveMap~=nil
            S.noteLiveMap(liveMap,here,maps,c,range)
        elseif def.route then
            maps=ns.WorkspaceRoute.groups(def.route)
        elseif def.query then
            local r=Q.mapPoints(def.query,range,scope)
            maps,c=r.maps,r.coverage
        end
        if def.layer then maps=ns.WorkspacePinLayer.merge(maps,def.layer) end
        return {def=def,kind="map",values=values,range=range,scope=scope,maps=maps,status=c.status or "ok",missingPositions=c.missing,limited=c.limited,here=here,liveMap=liveMap,lastKnown=c.lastKnown,
            historyMissing=historyMissing or c.historyMissing,primaryHistoryMissing=c.historyMissing,
            recordingOff=c.recordingOff}
    end
    if def.view=="timeline" then
        local state=timelines[item]
        local signature=Q.serialize({def.query,range,scope or false})
        if not state or state.signature~=signature then
            state={signature=signature,pages={},size=def.query.limit or TL_MAX}
            timelines[item]=state
        end
        local page=#state.pages
        local e=Q.events(def.query,range,scope,state.size,page>0 and state.pages[page].before or nil,page>0 and state.bounds or nil)
        if page==0 then state.bounds={from=e.from,to=e.to} end
        state.first,state.older=e.events[1],e.older
        return {def=def,page=page+1,zoom=state.zoom,kind="events",values=values,range=range,scope=scope,events=e.events or {},from=e.from,to=e.to,unit=ns.WorkspaceChange.unit(def,def.unit or e.unit),
            status=e.coverage and e.coverage.status or (e.error and "error") or "ok",
            historyMissing=historyMissing or (e.coverage and e.coverage.historyMissing),
            primaryHistoryMissing=e.coverage and e.coverage.historyMissing,recordingOff=e.coverage and e.coverage.recordingOff,log=e.coverage and e.coverage.log}
    end
    if def.view=="sankey" or def.view=="network" then
        local parts,pending,missing,negative,limited={},false,0,0,false
        local status,unit="ok",def.unit
        for i,flow in ipairs(def.flows) do
            local r=Q.flow(flow,range,scope)
            unit=unit or r.unit
            parts[i]={source=flow,edges=r.edges or {}}
            pending=pending or r.pending
            missing=missing+(r.missing or 0)
            negative=negative+(r.negative or 0)
            limited=limited or r.limited
            if r.coverage.status~="ok" then status=r.coverage.status end
            historyMissing=historyMissing or r.coverage.historyMissing
        end
        return {def=def,kind="line",flows=parts,pending=pending,unit=unit,missingValues=missing,negative=negative,limited=limited,
            values=values,range=range,scope=scope,status=status,historyMissing=historyMissing}
    end
    if def.view=="boxplot" then
        local result=Q.boxplot(def.query,range,scope)
        return {def=def,kind="line",boxplot=result,values=values,range=range,scope=scope,status=result.coverage.status,
            log=result.coverage.log,historyMissing=historyMissing or result.coverage.historyMissing}
    end
    if def.view=="scatter" then
        local result=Q.scatter(def.query,def.axes,range,scope)
        return {def=def,kind="line",scatter=result,values=values,range=range,scope=scope,status=result.coverage.status,
            log=result.coverage.log,historyMissing=historyMissing or result.coverage.historyMissing}
    end
    local r
    local mode=def.view=="line" and S.SeriesInterval(def.query) and item.lineMode
    if mode=="raw" then
        local events=Q.events(def.query,range,scope,180)
        r={unit=events.unit,coverage=events.coverage,rows={},older=events.older}
        for _,event in ipairs(events.events) do
            local measure=def.query.measure
            local value=event.value
            if (not measure or measure.agg==nil or measure.agg=="count") and value==nil then value=1 end
            if type(value)=="number" then
                r.rows[#r.rows+1]={key=(date or os.date)("%d.%m. %H:%M:%S",event.t),value=value,at=event.t+(event.subsecond or 0)}
            end
        end
    elseif def.view=="histogram" then r=Q.histogram(def.query,range,scope)
    else r=Q.run(def.query,range,scope) end
    return {def=def,kind="rows",seriesMode=mode,older=r.older,histogram=def.view=="histogram" and r or nil,values=values,range=range,scope=scope,rows=r.rows or {},unit=ns.WorkspaceChange.unit(def,def.unit or r.unit),status=r.coverage and r.coverage.status or r.status,
        since=r.coverage and r.coverage.since,
        historyMissing=historyMissing or (r.coverage and r.coverage.historyMissing),
        primaryHistoryMissing=r.coverage and r.coverage.historyMissing,recordingOff=r.coverage and r.coverage.recordingOff,log=r.coverage and r.coverage.log}
end

local ROWS,BARS=6,60
local POINTS,TABLE_ROWS,TICKS=48,12,60
-- R2-09 ring chart: six categorical colours checked for colour vision deficiency on the dark card
-- surface (each slice is also named in the legend), grey for "other"
local PIE_ROWS=7

function S.SeriesInterval(query)
    return query and ({day=86400,hour=3600,minute=60})[query.group] or nil
end
function S.SeriesTime(row)
    if row.at then return row.at end
    local y,m,d,h,mi=tostring(row.key):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)%s*(%d?%d?):?(%d?%d?)$")
    if not y then return nil end
    return (time or os.time)({year=tonumber(y),month=tonumber(m),day=tonumber(d),hour=tonumber(h) or 0,min=tonumber(mi) or 0,sec=0})
end
function S.SeriesPoints(rows,mode,interval,limit)
    local points={}
    for i=1,math.min(#rows,limit) do
        local row=rows[i]
        points[i]={at=interval and S.SeriesTime(row) or nil,value=row.value}
    end
    if mode~="smooth" then return points end
    local smoothed={}
    for i,p in ipairs(points) do
        local sum,n=0,0
        if type(p.value)=="number" then
            for j=math.max(1,i-1),math.min(#points,i+1) do
                local q=points[j]
                if type(q.value)=="number" and p.at and q.at and math.abs(q.at-p.at)<=interval*1.5 then
                    sum,n=sum+q.value,n+1
                end
            end
        end
        smoothed[i]={at=p.at,value=n>0 and sum/n or p.value}
    end
    return smoothed
end
local PIE_COLORS={{0x33,0x8c,0xed},{0xe7,0x66,0x24},{0x00,0xa8,0x88},{0xd2,0x8e,0x05},{0xe2,0x4d,0x8b},{0x0a,0xac,0x23}}
-- R4-252: a line below every row, only when the player chose a colour for lines
function S.RowLine(row,hex)
    local rule=rawget(row,"gridLine")
    if not hex then if rule then rule:Hide() end return end
    if not rule then
        rule=row:CreateTexture(nil,"BACKGROUND")
        rule:SetPoint("BOTTOMLEFT",0,0); rule:SetPoint("BOTTOMRIGHT",0,0); rule:SetHeight(1)
        row.gridLine=rule
    end
    rule:SetColorTexture(ns.WorkspaceTheme.rgb(hex)); rule:Show()
end
S.PIE_HEX={"#338ced","#e76624","#00a888","#d28e05","#e24d8b","#0aac23"}
local PIE_OTHER={0x8c,0x8c,0x8c}
local function pieColor(i,other,style)
    local own=not other and type(style)=="table" and type(style.colors)=="table" and #style.colors>0 and style.colors[(i-1)%#style.colors+1]
    if own then return ns.WorkspaceTheme.rgb(own) end
    local c=other and PIE_OTHER or PIE_COLORS[i] or PIE_OTHER
    return c[1]/255,c[2]/255,c[3]/255
end
-- R4-08: style of a component (validated in WorkspaceSpec): colours, bar width and gap, line width, values on bars
-- Paket 6 (E23): colours of the matching rules of each placed item, on top of style and paint (not saved)
local ruleStyles=setmetatable({},{__mode="k"})
-- QA-089: title, value lines with amounts and the place left for the plot. Small charts keep the short form.
local function plotArea(card,r,w,h,lo,hi,above)
    local C=ns.WorkspaceChrome
    above=above or 0
    local area={x=0,w=w,h=h-above>14 and h-above or h,full=false}
    local chart=card.box.chart
    local lines=rawget(card,"axisLines")
    local parts=rawget(card,"resolvedParts")
    local hidden=parts and parts.axis and parts.axis.hide
    local titled,numbers=parts and parts.axisTitle,parts and parts.axisTicks
    local titleH=titled and (titled.hide or titled.own) and 0 or math.max(13,(titled and titled.fontSize or 0)+3)
    local numberH=numbers and not numbers.hide and numbers.fontSize or 11
    local ticks=not hidden and w>=130 and h>=70+titleH-13 and hi>lo and C.ticks(lo,hi,r.unit,math.max(1,math.min(5,math.floor((h-titleH-1)/math.max(28,numberH*2.5))))) or {}
    if not lines and #ticks>0 then
        lines={labels={}}
        card.axisLines=lines
        lines.title=S.OwnText(C.text(chart,"meta","muted"))
        lines.title:SetPoint("TOPLEFT",chart,"TOPLEFT",0,0)
        lines.title:SetWordWrap(false)
    end
    if lines then
        lines.title:SetShown(#ticks>0)
        for i=1,#lines do lines[i]:Hide(); lines.labels[i]:Hide() end
    end
    if #ticks==0 then return area end
    -- R4-197: the title has a line of its own above the highest number and the values on the bars
    area.full,area.h=true,h-titleH-math.max(numberH/2+1,above)
    lines.title:SetText(S.ChartTitle(r.def.query))
    if not (titled and titled.own) then lines.title:SetWidth(w) end
    if titled then S.SeatText(card,"axisTitle",lines.title,chart,function() lines.title:SetPoint("TOPLEFT",chart,"TOPLEFT",0,0); lines.title:SetWidth(w) end) end
    local bare=parts and parts.axisTicks and parts.axisTicks.hide
    local gutter=0
    for i,v in ipairs(ticks) do
        local label=lines.labels[i]
        if not label then
            label=C.text(chart,"meta","muted")
            label:SetJustifyH("RIGHT"); label:SetWordWrap(false)
            lines.labels[i]=label
            lines[i]=chart:CreateTexture(nil,"BACKGROUND")
        end
        S.PartInk(card,"axisTicks",label,"meta","muted")
        label:SetText(S.FormatTick(r.unit,v))
        gutter=math.max(gutter,label.GetStringWidth and label:GetStringWidth() or 0)
    end
    gutter=bare and 0 or math.min(math.floor(w*0.35),math.ceil(gutter)+6)
    area.x,area.w=gutter,w-gutter
    for i,v in ipairs(ticks) do
        local y=(v-lo)/(hi-lo)*area.h
        local label,rule=lines.labels[i],lines[i]
        label:ClearAllPoints()
        label:SetPoint("RIGHT",chart,"BOTTOMLEFT",gutter-5,math.max(numberH/2,y))
        label:SetWidth(math.max(1,gutter-5)); label:SetWordWrap(false)
        label:Show()
        S.PartInk(card,"axisTicks",label,"meta","muted")
        rule:ClearAllPoints()
        rule:SetPoint("BOTTOMLEFT",chart,"BOTTOMLEFT",gutter,y)
        rule:SetSize(math.max(1,area.w),1)
        local own=S.StyleOf(rawget(card,"def"),rawget(card,"item")).grid
        local red,green,blue=ns.Theme.Color("muted")
        if own then red,green,blue=ns.WorkspaceTheme.rgb(own) end
        rule:SetColorTexture(red,green,blue,own and (v==0 and 1 or 0.7) or v==0 and 0.55 or 0.22)
        rule:Show()
    end
    return area
end
-- R4-236 (picture of the owner, 22.12.2026): every entry has a bar and a colour of its own, its parts carry shades of
-- that colour, the bands are curved and half transparent, name and amount stand at the bar. Every entry has at
-- least the height of its label, so names never cover each other; the smallest ones are added up when room is short.
local FLOW_COLORS={{0x33,0x8c,0xed},{0xe7,0x66,0x24},{0x00,0xa8,0x88},{0xe0,0xb0,0x25},{0xe2,0x4d,0x8b},{0x55,0xb8,0x3c},{0x9a,0x6b,0xe6},{0x25,0xb8,0xd0},{0xd8,0x5a,0x52},{0xa5,0x9a,0x3a},{0x6c,0x88,0xd8},{0xb8,0x6a,0xb0}}
local FLOW_HUB={0x6d/255,0x79/255,0x96/255}
local FLOW_TINT={0,0.32,0.16,0.48}
S.FLOW_ROW=14
-- Nodes and connections of the columns; adds up what finds no room. most: entries one column may show.
function S.flowGraph(flows,most)
    local columns,byKey,edges,byPair={},{},{},{}
    local function node(column,endpoint,value)
        local field=type(endpoint)=="string" and endpoint
        local entry=ns.WorkspaceQuery.serialize({field or false,value})
        local key=column..":"..entry
        local n=byKey[key]
        if not n then
            n={label=field and ns.WorkspaceProvider.keyLabel(field,value,lang()) or tostring(value),entry=entry,key=key,column=column,income=0,expense=0,into={},out={}}
            byKey[key]=n
            columns[column]=columns[column] or {}
            table.insert(columns[column],n)
        end
        return n
    end
    local raw={}
    for _,flow in ipairs(flows) do
        for _,edge in ipairs(flow.edges) do
            if edge.value>0 then
                local a,b=node(flow.source.stage,flow.source.from,edge.from),node(flow.source.stage+1,flow.source.to,edge.to)
                a.expense,b.income=a.expense+edge.value,b.income+edge.value
                raw[#raw+1]={a,b,edge.value}
            end
        end
    end
    local list={}
    for c=1,6 do if columns[c] then list[#list+1]=columns[c] end end
    for c,column in ipairs(list) do
        for _,n in ipairs(column) do n.weight,n.column=math.max(n.income,n.expense),c end
    end
    -- the entry of the inner neighbour column an outer entry mostly belongs to (an item belongs to the auction house)
    if #list>2 then
        for _,e in ipairs(raw) do
            local a,b,value=e[1],e[2],e[3]
            if a.column==1 and value>(a.homeValue or 0) then a.home,a.homeValue=b,value end
            if b.column==#list and value>(b.homeValue or 0) then b.home,b.homeValue=a,value end
        end
    end
    for c,column in ipairs(list) do
        table.sort(column,function(a,b) if a.weight~=b.weight then return a.weight>b.weight end return a.key<b.key end)
        if #column>most then
            -- R4-261: what no longer fits is added up per origin ("Auction house: 40 more"), at most three such sums and one for all others
            local sums,order={},{}
            for i=most,#column do
                local home=column[i].home
                if home then
                    if not sums[home] then sums[home]={home=home,weight=0,count=0}; order[#order+1]=sums[home] end
                    sums[home].weight,sums[home].count=sums[home].weight+column[i].weight,sums[home].count+1
                end
            end
            table.sort(order,function(a,b) if a.weight~=b.weight then return a.weight>b.weight end return a.home.key<b.home.key end)
            local own={}
            local extra=0
            if #order>1 then
                for i=1,math.min(3,math.max(0,math.floor(most/4)),#order) do
                    if order[i].count>1 then own[order[i].home]=true; extra=extra+1 end
                end
            end
            local rests={}
            local function restOf(home)
                local key="rest"..c..(home and home.key or "")
                local rest=rests[key]
                if not rest then
                    rest={label="",key=key,entry=key,column=c,income=0,expense=0,into={},out={},rest={},home=home}
                    rests[key]=rest; rests[#rests+1]=rest
                end
                return rest
            end
            for i=#column,math.max(2,most-extra),-1 do
                local n=table.remove(column)
                local rest=restOf(own[n.home] and n.home or nil)
                n.gone=rest
                table.insert(rest.rest,1,n)
                rest.income,rest.expense=rest.income+n.income,rest.expense+n.expense
            end
            for i,rest in ipairs(rests) do
                -- a sum of one is that entry itself
                if #rest.rest==1 then rest=rest.rest[1]; rest.gone=nil; rests[i]=rest end
            end
            for _,rest in ipairs(rests) do if rest.rest then
                rest.label=T("FLOW_REST",ns.Locale.number(#rest.rest))
                if rest.home then rest.label=rest.home.label..": "..rest.label end
                rest.weight=math.max(rest.income,rest.expense) end
                column[#column+1]=rest
            end
        end
        -- entries of one origin stand together, so few bands cross
        if c==1 and #list>2 then
            local function rank(n) return n.home and not n.home.gone and n.home.weight or -1 end
            table.sort(column,function(a,b)
                local ra,rb=rank(a),rank(b)
                if ra~=rb then return ra>rb end
                if a.home~=b.home and a.home and b.home then return a.home.key<b.home.key end
                if (a.rest~=nil)~=(b.rest~=nil) then return b.rest~=nil end
                if a.weight~=b.weight then return a.weight>b.weight end
                return a.key<b.key
            end)
        end
    end
    for _,e in ipairs(raw) do
        local a,b=e[1].gone or e[1],e[2].gone or e[2]
        local key=a.key.."\1"..b.key
        local edge=byPair[key]
        if not edge then
            edge={a=a,b=b,value=0}
            byPair[key]=edge
            edges[#edges+1],a.out[#a.out+1],b.into[#b.into+1]=edge,edge,edge
        end
        edge.value=edge.value+e[3]
    end
    return list,edges,#raw
end
-- Heights and places: one scale for all columns, every entry at least one row high, columns stand in the middle.
function S.flowLayout(columns,h,row)
    local gap=math.max(2,math.min(8,h*0.012))
    local function need(column,scale)
        local sum=(#column-1)*gap
        for _,n in ipairs(column) do sum=sum+math.max(row,n.weight*scale) end
        return sum
    end
    local scale
    for _,column in ipairs(columns) do
        local total=0
        for _,n in ipairs(column) do total=total+n.weight end
        local low,high=0,h/math.max(1e-9,total)
        for _=1,24 do
            local mid=(low+high)/2
            if need(column,mid)<=h then low=mid else high=mid end
        end
        if total>0 then scale=scale and math.min(scale,low) or low end
    end
    scale=scale or 0
    for c,column in ipairs(columns) do
        if c>1 then
            -- parts stand in the order of the entries they come from, so few bands cross
            for _,n in ipairs(column) do
                local sum,weight=0,0
                for _,e in ipairs(n.into) do sum,weight=sum+e.a.mid*e.value,weight+e.value end
                n.pull=n.rest and not n.home and math.huge or weight>0 and math.floor(sum/weight*10+0.5) or 1e9
            end
            table.sort(column,function(a,b)
                if a.pull~=b.pull then return a.pull<b.pull end
                if (a.rest~=nil)~=(b.rest~=nil) then return b.rest~=nil end
                if a.weight~=b.weight then return a.weight>b.weight end
                return a.key<b.key
            end)
        end
        local y=math.max(0,(h-need(column,scale))/2)
        for _,n in ipairs(column) do
            n.slot=math.max(row,n.weight*scale)
            n.high=math.max(1,n.weight*scale)
            n.mid=y+n.slot/2
            n.y=n.mid-n.weight*scale/2
            y=y+n.slot+gap
        end
    end
    -- where a band leaves and arrives
    local function stack(list,side,at)
        table.sort(list,function(a,b) if a[side].mid~=b[side].mid then return a[side].mid<b[side].mid end return a[side].key<b[side].key end)
        local used=0
        for _,e in ipairs(list) do e[at]=used+e.value*scale/2; used=used+e.value*scale end
    end
    for _,column in ipairs(columns) do
        for _,n in ipairs(column) do stack(n.out,"b","leave"); stack(n.into,"a","arrive") end
    end
    return scale
end
-- One colour per entry, the same one wherever the entry appears; parts of an entry carry its shades.
function S.flowColors(columns,style)
    local byEntry,used={},0
    local own=type(style)=="table" and type(style.colors)=="table" and #style.colors>0
    local function fresh(n)
        if n.rest then return PIE_OTHER[1]/255,PIE_OTHER[2]/255,PIE_OTHER[3]/255 end
        local c=byEntry[n.entry]
        if not c then
            used=used+1
            if own then c={pieColor(used,false,style)}
            else local p=FLOW_COLORS[(used-1)%#FLOW_COLORS+1]; c={p[1]/255,p[2]/255,p[3]/255} end
            byEntry[n.entry]=c
        end
        return c[1],c[2],c[3]
    end
    local crowded=false
    for _,column in ipairs(columns) do crowded=crowded or #column>1 end
    for c,column in ipairs(columns) do
        for _,n in ipairs(column) do
            n.hub=crowded and #column==1
            local main
            for _,e in ipairs(n.into) do if not main or e.value>main.value then main=e end end
            n.from=main and main.a
            if n.hub then n.red,n.green,n.blue=FLOW_HUB[1],FLOW_HUB[2],FLOW_HUB[3]
            elseif c==1 or n.rest or not n.from or n.from.hub or n.from.rest or byEntry[n.entry] then n.red,n.green,n.blue=fresh(n)
            else
                local p=n.from
                p.parts=(p.parts or 0)+1
                local t=FLOW_TINT[(p.parts-1)%#FLOW_TINT+1]
                n.red,n.green,n.blue=p.red+(1-p.red)*t,p.green+(1-p.green)*t,p.blue+(1-p.blue)*t
            end
        end
    end
end
local function flowTip(self)
    local n,layer=self.node,self.layer
    if not n then return end
    for _,band in ipairs(layer.bands) do
        local e=band.edge
        if e then for _,t in ipairs(band) do t:SetAlpha((e.a==n or e.b==n) and 1 or 0.3) end end
    end
    if not GameTooltip then return end
    ns.Theme.AnchorTooltip(self)
    GameTooltip:SetText(n.label,1,1,1)
    for _,line in ipairs(self.lines) do GameTooltip:AddLine(line,0.8,0.8,0.8) end
    GameTooltip:Show()
end
local function flowTipOff(self)
    for _,band in ipairs(self.layer.bands) do for _,t in ipairs(band) do t:SetAlpha(1) end end
    if GameTooltip then GameTooltip:Hide() end
end
local function drawSankey(card,r,w,h,style)
    local layer=rawget(card,"sankey")
    if not layer then
        layer=CreateFrame("Frame",nil,card.box.chart)
        layer:SetAllPoints(card.box.chart)
        -- the names stand on a frame of their own above the bands
        layer.front=CreateFrame("Frame",nil,layer)
        layer.front:SetAllPoints(layer)
        layer.bands,layer.bars,layer.nodes,layer.values,layer.hits={},{},{},{},{}
        card.sankey=layer
    end
    local inked=card.resolvedParts and card.resolvedParts.plotNames
    local row=math.max(S.FLOW_ROW,(inked and inked.fontSize or 0)+3)
    local columns,edges,total=S.flowGraph(r.flows,math.max(2,math.floor(h*0.62/row)))
    local scale=S.flowLayout(columns,h,row)
    S.flowColors(columns,style)
    local bar=math.max(6,math.min(26,w*0.03))
    local step=#columns>1 and (w-bar)/(#columns-1) or 0
    local function clash(n,column)
        for _,o in ipairs(column or {}) do if math.abs(o.mid-n.mid)<row*(math.max(o.slot,n.slot)>=2*row and 1.5 or 1) then return true end end
        return false
    end
    local used=0
    -- names stand on the side of the middle, so two columns share a gap only next to it
    local middle=2
    for c,column in ipairs(columns) do if c>1 and c<#columns and #columns>3 and column[1].hub then middle=c; break end end
    for c,column in ipairs(columns) do
        local x=(c-1)*step
        local sum=0
        for _,n in ipairs(column) do n.x=x; sum=sum+n.weight end
        for _,n in ipairs(column) do
            used=used+1
            local shape=layer.bars[used]
            if not shape then shape=layer:CreateTexture(nil,"OVERLAY"); layer.bars[used]=shape end
            shape:ClearAllPoints()
            shape:SetPoint("TOPLEFT",layer,"TOPLEFT",x,-(n.mid-n.high/2))
            shape:SetSize(bar,n.high)
            shape:SetColorTexture(n.red,n.green,n.blue,1)
            shape:Show()
            local name,value=layer.nodes[used],layer.values[used]
            if not name then
                name,value=ns.WorkspaceChrome.text(layer.front,"meta","text"),ns.WorkspaceChrome.text(layer.front,"meta","text")
                name:SetWordWrap(false); value:SetWordWrap(false)
                layer.nodes[used],layer.values[used]=name,value
            end
            -- columns before the middle write to the right of their bars, all others to the left; two labels at one height share the gap
            local first=c<middle
            local side=first and "LEFT" or "RIGHT"
            local shared=c==middle-1 and clash(n,columns[c+1]) or c==middle and clash(n,columns[c-1])
            local room=math.max(8,(#columns>1 and step or w)-bar-10)
            if shared then room=math.max(8,room/2-3) end
            local at=first and x+bar+5 or x-5
            local Room=ns.WorkspaceRoom
            for _,fs in ipairs({name,value}) do
                fs:ClearAllPoints(); fs:SetWidth(0); fs:SetJustifyH(side); fs:Show()
                S.PartInk(card,"plotNames",fs,"meta","text")
            end
            name:SetText(n.label)
            value:SetText(format(r.unit,n.weight))
            local wide=Room.width(name)+1
            local lines=n.slot>=2*row
            if wide+7+Room.width(value)>room and not (lines and math.max(wide,Room.width(value))<=room) then value:SetText(Room.short(r.unit,n.weight)) end
            local amount=Room.width(value)+1
            if wide+7+amount<=room then
                name:SetPoint(side,layer,"TOPLEFT",at+(first and 0 or -amount-7),-n.mid)
                value:SetPoint(side,layer,"TOPLEFT",at+(first and wide+7 or 0),-n.mid)
                wide=wide+7+amount
            elseif lines then
                name:SetWidth(math.min(room,wide)); value:SetWidth(math.min(room,amount))
                name:SetPoint(side,layer,"TOPLEFT",at,-(n.mid-row/2)); value:SetPoint(side,layer,"TOPLEFT",at,-(n.mid+row/2))
                wide=math.min(room,math.max(wide,amount))
            else
                local left=room-7-amount
                if left<20 then value:Hide(); left=room end
                left=math.min(left,wide)
                name:SetWidth(left)
                name:SetPoint(side,layer,"TOPLEFT",at+((first or not value:IsShown()) and 0 or -amount-7),-n.mid)
                value:SetPoint(side,layer,"TOPLEFT",at+(first and left+7 or 0),-n.mid)
                wide=room
            end
            local hit=layer.hits[used]
            if not hit then
                hit=CreateFrame("Frame",nil,layer.front)
                hit.layer=layer
                hit:EnableMouse(true)
                hit:SetScript("OnEnter",flowTip)
                hit:SetScript("OnLeave",flowTipOff)
                hit:SetScript("OnMouseUp",function(_,button) if button=="RightButton" and S.OpenItemMenu then S.OpenItemMenu(card) end end)
                layer.hits[used]=hit
            end
            hit.node=n
            hit:ClearAllPoints()
            hit:SetPoint(first and "LEFT" or "RIGHT",layer,"TOPLEFT",first and x or x+bar,-n.mid)
            hit:SetSize(math.max(8,bar+5+wide),math.max(row,n.high))
            local tip={}
            local function add(text,list,other)
                tip[#tip+1]=text
                if #list<2 then return end
                for i,e in ipairs(list) do
                    if i>8 then tip[#tip+1]="   "..T("FLOW_REST",ns.Locale.number(#list-8)); break end
                    tip[#tip+1]="   "..e[other].label.."  "..format(r.unit,e.value)
                end
            end
            if n.income>0 and n.expense>0 then
                add(T("FLOW_TIP_IN",format(r.unit,n.income)),n.into,"a"); add(T("FLOW_TIP_OUT",format(r.unit,n.expense)),n.out,"b")
            elseif n.income>0 then add(format(r.unit,n.weight),n.into,"a") else add(format(r.unit,n.weight),n.out,"b") end
            if sum>0 and #column>1 then tip[#tip+1]=T("FLOW_TIP_SHARE",format("ratio",n.weight/sum)) end
            for i,o in ipairs(n.rest or {}) do
                if i>16 then break end
                tip[#tip+1]="   "..o.label.."  "..format(r.unit,o.weight)
            end
            hit.lines=tip
            hit:Show()
        end
    end
    for i=used+1,#layer.nodes do layer.bars[i]:Hide(); layer.nodes[i]:Hide(); layer.values[i]:Hide(); layer.hits[i].node=nil; layer.hits[i]:Hide() end
    -- the widest bands lie at the back
    table.sort(edges,function(a,b)
        if a.value~=b.value then return a.value>b.value end
        if a.a.key~=b.a.key then return a.a.key<b.a.key end
        return a.b.key<b.b.key
    end)
    local shown=math.min(100,#edges)
    local steps=math.max(7,math.min(20,math.floor(700/math.max(1,shown))))
    for i=1,shown do
        local e=edges[i]
        local band=layer.bands[i] or {}
        layer.bands[i]=band
        band.edge=e
        local a,b=e.a,e.b
        local from=(b.from==a and not b.hub and not b.rest or a.hub) and b or a
        local y0,y1,thick=a.y+e.leave,b.y+e.arrive,math.max(0.6,e.value*scale)
        -- only what changed is drawn again
        local key=table.concat({a.x,y0,b.x,y1,thick,steps,from.red,from.green,from.blue,ns.Shapes.density(layer)},",")
        if band.key~=key or not band[1] or not band[1]:IsShown() then
            band.key=key
            ns.Shapes.band(layer,band,a.x+bar,y0,b.x,y1,thick,steps,from.red,from.green,from.blue,0.6)
        end
    end
    for i=shown+1,#layer.bands do local band=layer.bands[i]; band.key,band.edge=nil,nil; for _,t in ipairs(band) do t:Hide() end end
    layer:Show()
    local note=r.pending and T("FLOW_PENDING") or (total>0 and T("FLOW_EDGES",ns.Locale.number(total)) or T("C_EMPTY_LIST"))
    if r.missingValues>0 or r.negative>0 then note=note.." · "..T("FLOW_PARTIAL",ns.Locale.number(r.missingValues),ns.Locale.number(r.negative)) end
    if r.limited or #edges>shown then note=note.." · "..T("FLOW_LIMIT") end
    card.caption:SetText(caption(r.status=="ok" and "" or r.status,note))
end
local function drawNetwork(card,r,w,h)
    local nodes,byNode,edges,byPair={},{},{},{}
    local function node(endpoint,value)
        local field=type(endpoint)=="string" and endpoint
        field=field and (field:match("^link%d+%.(.+)$") or field)
        local key=ns.WorkspaceQuery.serialize({field or false,value})
        if not byNode[key] then
            local known=field=="guid" and ns.WorkspaceProvider.state.players[value]
            local label=known and known.name or (field and ns.WorkspaceProvider.keyLabel(field,value,lang())) or tostring(value)
            local n={key=key,label=label,weight=0,degree=0}
            nodes[#nodes+1],byNode[key]=n,n
        end
        return byNode[key]
    end
    for _,flow in ipairs(r.flows) do
        for _,raw in ipairs(flow.edges) do
            local a,b=node(flow.source.from,raw.from),node(flow.source.to,raw.to)
            if a~=b then
                if a.key>b.key then a,b=b,a end
                local key=ns.WorkspaceQuery.serialize({a.key,b.key})
                local edge=byPair[key]
                if not edge then
                    edge={a=a,b=b,value=0}
                    edges[#edges+1],byPair[key]=edge,edge
                    a.degree,b.degree=a.degree+1,b.degree+1
                end
                edge.value=edge.value+raw.value
                a.weight,b.weight=a.weight+raw.value,b.weight+raw.value
            end
        end
    end
    table.sort(nodes,function(a,b)
        if a.weight~=b.weight then return a.weight>b.weight end
        return a.key<b.key
    end)
    table.sort(edges,function(a,b)
        if a.value~=b.value then return a.value>b.value end
        if a.a.key~=b.a.key then return a.a.key<b.a.key end
        return a.b.key<b.b.key
    end)
    local layer=rawget(card,"networkPlot")
    if not layer then
        layer=CreateFrame("Frame",nil,card.box.chart)
        layer:SetAllPoints(card.box.chart)
        layer.lines,layer.nodes={},{}
        card.networkPlot=layer
    end
    local config=r.def.network or {}
    local shown,dots={},{}
    local count=0
    local sizeKey=config.size=="degree" and "degree" or "weight"
    local maxSize=1
    for _,n in ipairs(nodes) do maxSize=math.max(maxSize,n[sizeKey]) end
    for i=1,math.min(24,#nodes) do
        local n=nodes[i]
        if n.degree==0 then break end
        local angle=2*math.pi*(i-1)/math.min(24,#nodes)
        n.x=w/2+math.cos(angle)*math.max(1,w/2-36)
        n.y=h/2+math.sin(angle)*math.max(1,h/2-14)
        shown[n]=true
        count=count+1
        local frame=layer.nodes[count]
        if not frame then
            frame=CreateFrame("Frame",nil,layer)
            frame:EnableMouse(true)
            frame.dot=frame:CreateTexture(nil,"OVERLAY")
            frame.dot:SetAllPoints(frame)
            frame.label=ns.WorkspaceChrome.text(frame,"meta","text")
            frame.label:SetPoint("TOP",frame,"BOTTOM",0,-1)
            frame.label:SetWidth(90)
            frame.label:SetWordWrap(false)
            frame:SetScript("OnEnter",function(self)
                if not GameTooltip then return end
                ns.Theme.AnchorTooltip(self)
                GameTooltip:SetText(self.name)
                GameTooltip:AddLine(self.info)
                GameTooltip:Show()
            end)
            frame:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
            frame:SetScript("OnMouseUp",function(_,button) if button=="RightButton" then S.OpenItemMenu(card) end end)
            layer.nodes[count]=frame
        end
        local size=config.size=="uniform" and 8 or 5+9*math.sqrt(n[sizeKey]/maxSize)
        frame:ClearAllPoints()
        frame:SetPoint("CENTER",layer,"BOTTOMLEFT",n.x,n.y)
        frame:SetSize(size,size)
        local strength=config.color=="uniform" and 1 or 0.4+0.6*math.sqrt(n.weight/nodes[1].weight)
        local red,green,blue=ns.Theme.Color("accent")
        frame.dot:SetColorTexture(red*strength,green*strength,blue*strength,1)
        frame.name,frame.info=n.label,format(r.unit,n.weight).." · "..T("FLOW_EDGES",ns.Locale.number(n.degree))
        frame.label:SetText(n.label)
        frame.label.partHidden=nil
        S.PartInk(card,"plotNames",frame.label,"meta","text")
        frame:Show()
        dots[#dots+1]={n.x-size/2,h-n.y-size/2,n.x+size/2,h-n.y+size/2}
    end
    -- R4-197: the strongest nodes are named first, beside their dot where no other name or dot stands
    local named=config.labels=="always" or (config.labels~="hover" and #nodes<=12)
    local places=card.resolvedParts and card.resolvedParts.plotNames
    local taken={}
    for i=1,count do
        local frame,d=layer.nodes[i],dots[i]
        local label=frame.label
        local wide,high=math.min(90,ns.WorkspaceRoom.width(label)+1),ns.WorkspaceRoom.size(label,11)
        local found
        if named and not (places and places.hide) then
            local mx,my=(d[1]+d[3])/2,(d[2]+d[4])/2
            for _,p in ipairs({{"TOP","BOTTOM",0,-1,mx-wide/2,d[4]+1},{"BOTTOM","TOP",0,1,mx-wide/2,d[2]-1-high},{"LEFT","RIGHT",3,0,d[3]+3,my-high/2},{"RIGHT","LEFT",-3,0,d[1]-3-wide,my-high/2}}) do
                local x,y=p[5],p[6]
                local ok=x>=0 and y>=0 and x+wide<=w and y+high<=h
                for _,list in ipairs({taken,dots}) do
                    for _,o in ipairs(list) do if o~=d and x<o[3]+2 and x+wide>o[1]-2 and y<o[4] and y+high>o[2] then ok=false end end
                end
                if ok then found=p; taken[#taken+1]={x,y,x+wide,y+high}; break end
            end
        end
        label:SetShown(found~=nil)
        if found then label:ClearAllPoints(); label:SetPoint(found[1],frame,found[2],found[3],found[4]); label:SetWidth(wide); label:SetJustifyH("CENTER") end
    end
    for i=count+1,#layer.nodes do layer.nodes[i]:Hide() end
    local used=0
    for _,edge in ipairs(edges) do
        if used>=72 then break end
        if shown[edge.a] and shown[edge.b] then
            used=used+1
            local line=layer.lines[used]
            if not line then line=layer:CreateLine(nil,"ARTWORK"); layer.lines[used]=line end
            line:SetColorTexture(0.35,0.65,0.9,0.7)
            line:SetThickness(config.strength=="uniform" and 2 or 1+4*math.sqrt(edge.value/edges[1].value))
            line:SetStartPoint("BOTTOMLEFT",layer,edge.a.x,edge.a.y)
            line:SetEndPoint("BOTTOMLEFT",layer,edge.b.x,edge.b.y)
            line:Show()
        end
    end
    for i=used+1,#layer.lines do layer.lines[i]:Hide() end
    layer:Show()
    local note=r.pending and T("FLOW_PENDING") or (#edges>0 and T("FLOW_EDGES",ns.Locale.number(#edges)) or T("C_EMPTY_LIST"))
    if r.missingValues>0 or r.negative>0 then note=note.." · "..T("FLOW_PARTIAL",ns.Locale.number(r.missingValues),ns.Locale.number(r.negative)) end
    if r.limited or #edges>used then note=note.." · "..T("FLOW_LIMIT") end
    card.caption:SetText(caption(r.status=="ok" and "" or r.status,note))
end
local function styleOf(def,item)
    local base=def and type(def.style)=="table" and def.style or {}
    local rule=item and ruleStyles[item]
    if not (item and (item.paint or rule)) then return base end
    local style={}
    for k,v in pairs(base) do style[k]=v end
    for k,v in pairs(item.paint or {}) do style[k]=v end
    if rule then
        for _,k in ipairs({"background","border","text","accent"}) do if rule[k] then style[k]=rule[k] end end
    end
    return style
end
S.StyleOf=styleOf
local function styleColor(style,key,fallback)
    local hex=style[key]
    if hex then return ns.WorkspaceTheme.rgb(hex) end
    return ns.Theme.Color(fallback or key)
end
local function barColor(style,i)
    local list=style.colors
    if type(list)=="table" and #list>0 then return ns.WorkspaceTheme.rgb(list[(i-1)%#list+1]) end
    return styleColor(style,"accent","accent")
end
-- M4d/M4e: card of the prototype. Every element (title, meta line, value or chart, caption, own texts)
-- sits in its own box, so the player can move, resize, hide and align it (Workspace/Parts.lua, edited in
-- UI/WorkspaceBoard.lua). The menu dots stay in the top right corner.
local FLAT="Interface\\Buttons\\WHITE8x8"
local TIMER_BUTTONS={"start","pause","resume","stop"}
local function box(card)
    local b=CreateFrame("Frame",nil,card)
    b:SetSize(10,10)
    return b
end
local function boxText(card,b,key,color)
    local t=ns.WorkspaceChrome.text(b,key,color)
    t:SetAllPoints(b); t:SetJustifyV("MIDDLE"); t:SetWordWrap(false)
    return t
end
-- R4-190: a text of an element can have its own wording ("{}" = what OmniView shows there). The drawing code goes on
-- setting the live text; what appears is put together here.
local function ownText(fs)
    if rawget(fs,"ovOwn") then return fs end
    local set=fs.SetText
    fs.ovOwn=true
    fs.SetText=function(self,v)
        self.live=v or ""
        set(self,ns.WorkspaceParts.words(rawget(self,"words"),self.live))
        local refit=rawget(self,"refit")
        if refit then refit() end
    end
    return fs
end
local function setWords(fs,words)
    if rawget(fs,"words")==words or not rawget(fs,"ovOwn") then return end
    fs.words=words
    fs:SetText(rawget(fs,"live") or "")
end
-- Colour, size and visibility of a group of texts (names, values, axis numbers); the caller has set the usual colour.
function S.PartInk(card,id,fs,font,color)
    local e=rawget(card,"resolvedParts") and card.resolvedParts[id]
    if not e then return end
    if e.hide then fs:Hide() elseif rawget(fs,"partHidden") then fs:Show() end
    fs.partHidden=e.hide or nil
    if e.color then fs:SetTextColor(ns.WorkspaceTheme.rgb(e.color)); fs.partInked=true
    elseif rawget(fs,"partInked") then
        fs.partInked=nil
        if color then fs:SetTextColor(ns.Theme.Color(color)) end
    end
    if e.fontSize and fs.SetFont then fs:SetFont(ns.WorkspaceChrome.FONT_TEXT,e.fontSize,""); fs.partSized=true
    elseif rawget(fs,"partSized") then fs.partSized=nil; if fs.SetFontObject then fs:SetFontObject(ns.WorkspaceChrome.font(font or "small")) end end
    if e.align and e.own then fs:SetJustifyH(e.align) end
end
-- Puts a text of the chart or the axis into the box of its part when it has a place of its own.
local function seatText(card,id,fs,home,usual)
    local e,b=rawget(card,"resolvedParts") and card.resolvedParts[id],rawget(card.box,id)
    if not (e and b) then return end
    setWords(fs,e.text)
    if e.own then
        if fs.SetParent then fs:SetParent(b) end
        fs:ClearAllPoints(); fs:SetAllPoints(b); fs:SetJustifyH(e.align or "LEFT"); fs:SetJustifyV("MIDDLE")
        fs.partSeated=true
    elseif rawget(fs,"partSeated") then
        fs.partSeated=nil
        if fs.SetParent then fs:SetParent(home) end
        fs:ClearAllPoints()
        usual()
    end
    S.PartInk(card,id,fs,"meta","muted")
end
local SILENT=setmetatable({},{__index=function() return function() end end}) -- takes calls for a heading that stands elsewhere
S.OwnText,S.SeatText=ownText,seatText
local AXIS_PARTS={axisFirst={"first","BOTTOMLEFT"},axisTop={"top","CENTER"},axisLast={"last","BOTTOMRIGHT"}}
local SORT_COLUMN={key=true,value=true,n=true,share=true}
local HEAD_PARTS={headKey="key",headValue="value",headCount="n",headShare="share"}
local function seatInner(card)
    if rawget(card,"first") and rawget(card.box,"axis") then
        for id,a in pairs(AXIS_PARTS) do
            local fs=card[a[1]]
            seatText(card,id,fs,card.box.axis,function() fs:SetPoint(a[2],0,0) end)
        end
        local lines=rawget(card,"axisLines")
        if lines then seatText(card,"axisTitle",lines.title,card.box.chart,function() lines.title:SetPoint("TOPLEFT",card.box.chart,"TOPLEFT",0,0) end) end
    end
    if rawget(card,"head") then
        for id,key in pairs(HEAD_PARTS) do seatText(card,id,card.head[key],card.box.chart,function() if rawget(card,"placeHead") then card.placeHead() end end) end
    end
    if rawget(card,"figure") and card.figure.arrange then card.figure:arrange(card.resolvedParts) end
    if rawget(card,"mapPanel") and card.mapPanel.seatParts then card.mapPanel:seatParts() end
end
local LOG_MESSAGES={period="C_LOG_NO_PERIOD",character="C_LOG_NO_CHARACTER",damage_missing="C_LOG_NO_DAMAGE",
    minutes_period="C_LOG_NO_MINUTES_PERIOD",minutes_missing="C_LOG_NO_MINUTES"}
local function openLogHelp()
    S.Select("help")
    if ns.UI.Help and S.views.help then ns.UI.Help.Select(S.views.help,"combatlog") end
end

-- the figure of a card (view "model" or a figure on a free surface) with its single texts and buttons
function S.AdoptFigure(card,figure)
    card.figure=figure
    figure.ink=function(id,fs,font,color) S.PartInk(card,id,fs,font,color) end
    for _,id in ipairs({"figName","figTime","figRace","figLook"}) do ownText(card[id]) end
    if rawget(card,"resolvedParts") then S.PlaceInner(card) end
end
local function newCard(content,kind)
    local Theme,C=ns.Theme,ns.WorkspaceChrome
    local card=Theme.CreatePanel(content,"card","border")
    card.kind=kind
    card:EnableMouse(true)
    card.box={}
    -- shape layer (round, diamond, triangle) under the content; the rectangle is the backdrop itself
    card.shape=card:CreateTexture(nil,"BACKGROUND")
    card.shape:SetTexture(FLAT); card.shape:Hide()
    card.edges={}
    for _,id in ipairs({"title","meta","period","viewType","caption"}) do card.box[id]=box(card) end
    card.title=boxText(card,card.box.title,"title","text")
    card.meta=boxText(card,card.box.meta,"meta","muted")
    card.period=boxText(card,card.box.period,"meta","muted")
    card.viewType=boxText(card,card.box.viewType,"meta","muted")
    card.box.period:EnableMouse(true)
    card.box.period:SetScript("OnMouseUp",function(_,button)
        if rawget(card,"projection") or type(rawget(card,"index"))~="number" then return end
        if button=="LeftButton" then S.OpenItemDates(card.index)
        elseif button=="RightButton" then S.OpenItemMenu(card) end
    end)
    -- R4-251: the word for the form is a button: left half the form before, right half the next one
    card.box.viewType:EnableMouse(true)
    card.box.viewType:SetScript("OnMouseUp",function(self,button)
        if button=="RightButton" then if S.OpenItemMenu then S.OpenItemMenu(card) end return end
        if button~="LeftButton" or not rawget(card,"canForm") then return end
        local left,wide=self:GetLeft(),self:GetWidth()
        local x=GetCursorPosition and GetCursorPosition()
        local scale=self:GetEffectiveScale()
        local back=x and left and scale and scale>0 and card.viewType:GetStringWidth()>0 and x/scale-left<math.min(wide,card.viewType:GetStringWidth())*0.3
        S.SwitchForm(card,nil,back and -1 or 1)
    end)
    card.box.viewType:SetScript("OnEnter",function(self)
        if not rawget(card,"canForm") then return end
        card.viewType:SetTextColor(ns.Theme.Color("accent"))
        if GameTooltip then
            ns.Theme.AnchorTooltip(self)
            GameTooltip:SetText(T("FORM_MENU"),1,1,1); GameTooltip:AddLine(ns.Locale.tip("FORM_MENU"),0.8,0.8,0.8,true); GameTooltip:Show()
        end
    end)
    card.box.viewType:SetScript("OnLeave",function()
        local own=rawget(card,"resolvedParts") and card.resolvedParts.viewType
        if own and own.color then card.viewType:SetTextColor(ns.WorkspaceTheme.rgb(own.color)) else card.viewType:SetTextColor(ns.Theme.Color("muted")) end
        if GameTooltip then GameTooltip:Hide() end
    end)
    card.caption=boxText(card,card.box.caption,"meta","muted")
    for _,id in ipairs({"title","meta","period","viewType","caption"}) do ownText(card[id]) end
    for _,id in ipairs(ns.WorkspaceParts.INNER[kind] or {}) do
        if not ns.WorkspaceParts.FIXED[id] then card.box[id]=box(card) end
    end
    if kind~="canvas" then card.box.toggle=box(card) end
    card.menu=CreateFrame("Button",nil,card)
    card.menu:SetSize(22,16); card.menu:SetPoint("TOPRIGHT",-5,-6)
    card.menu.glyph=C.glyph(card.menu,"dots",16); card.menu.glyph:SetPoint("CENTER")
    card.menu:SetScript("OnClick",function() if S.OpenItemMenu then S.OpenItemMenu(card) end end)
    card.menu:SetScript("OnEnter",function(self) self.glyph:SetColor("text") end)
    card.menu:SetScript("OnLeave",function(self) self.glyph:SetColor("muted") end)
    card.historyNotice=CreateFrame("Button",nil,card)
    card.historyNotice:SetSize(14,16); card.historyNotice:SetPoint("TOPRIGHT",-27,-6)
    card.historyNotice:EnableMouse(true)
    card.historyNotice:SetScript("OnClick",function()
        local result=rawget(card,"lastResult")
        if result and result.log and not result.log.covered then openLogHelp() end
    end)
    local notice=C.text(card.historyNotice,"meta","muted")
    notice:SetPoint("CENTER"); notice:SetText("!")
    ns.Theme.SetTip(card.historyNotice,function(_,tip)
        local r=rawget(card,"lastResult")
        local log=r and r.log and not r.log.covered
        tip:SetText(T(log and "LOG_TITLE" or "HISTORY_TITLE"))
        local reason=log and LOG_MESSAGES[r.log.reason]
        if reason then tip:AddLine(T(reason),0.8,0.8,0.8,true) end
        local info=not log and ns.WorkspaceHistory and ns.WorkspaceHistory.info()
        if info and info.loaded<info.total and info.since then
            tip:AddLine(T("HISTORY_LIMITED",(date or os.date)(lang()=="en" and "%m/%d/%Y" or "%d.%m.%Y",info.since)),0.8,0.8,0.8,true)
        else
            tip:AddLine(T(log and "LOG_TOOLTIP" or "HISTORY_TOOLTIP"),0.8,0.8,0.8,true)
        end
        return true
    end,"ANCHOR_TOP")
    local function hideTooltip(self)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    card.historyNotice:SetScript("OnLeave",hideTooltip)
    card.historyNotice:SetScript("OnHide",hideTooltip)
    card.historyNotice:Hide()
    if kind=="metric" then
        card.box.value=box(card)
        card.value=ownText(boxText(card,card.box.value,"value","accent"))
    else
        card.box.chart=box(card)
    end
    local chart=card.box.chart
    if kind=="model" then
        S.AdoptFigure(card,ns.WorkspaceModelView.create(chart,T,function() if S.OpenItemMenu then S.OpenItemMenu(card) end end,card))
    elseif kind=="timer" then
        -- E01/E02: stopwatch with start, pause, resume and stop; the spans feed the source "intervals"
        card.timerTime=ownText(boxText(card,card.box.clock,"value","accent"))
        card.timerLine=ownText(boxText(card,card.box.clockState,"small","muted"))
        card.timerLast=ownText(boxText(card,card.box.clockLast,"meta","muted"))
        card.clock,card.clockState,card.clockLast=card.timerTime,card.timerLine,card.timerLast
        card.timerButtons={}
        local function act(which)
            local I=ns.WorkspaceIntervals
            local def=rawget(card,"def") or ns.WorkspaceSpec.get(card.item.ref)
            if not (I and def) then return end
            local key=def.id
            local cur=I.current(key)
            local t=def.timer or {}
            if which=="start" then I.Start(key,t.name or def.title,t.category,t.auto)
            elseif which=="pause" then I.Pause(cur)
            elseif which=="resume" then I.Resume(cur)
            elseif which=="stop" then I.Stop(cur) end
            if S.RefreshCard then S.RefreshCard(card) elseif card.timerDraw then ns.WorkspaceTurn.redraw(card,card.timerDraw) end
        end
        for i,which in ipairs(TIMER_BUTTONS) do
            local id=ns.WorkspaceParts.TIMER_PARTS[i]
            local b=Theme.CreateButton(card.box[id],T("TIMER_"..which:upper()),60,22,i==1 and "primary" or "default",function() act(which) end)
            b:SetAllPoints(card.box[id])
            card.timerButtons[which]=b
            card[id]=ownText(b.label); b.label.live=T("TIMER_"..which:upper())
        end
        -- a running span counts up every half second without a workspace refresh
        local acc=0
        local ticker=CreateFrame("Frame",nil,card)
        ticker:SetScript("OnUpdate",function(_,dt)
            acc=acc+(dt or 0)
            if acc<0.5 then return end
            acc=0
            if card.timerDraw then ns.WorkspaceTurn.redraw(card,card.timerDraw) end
        end)
    elseif kind=="canvas" then
        -- R4-47: free surface of placed pieces
        card.canvasView=ns.WorkspaceCanvasView.create(chart,card)
    elseif kind=="map" then
        card.mapPanel=ns.WorkspaceMapView.create(chart,T,function() if S.OpenItemMenu then S.OpenItemMenu(card) end end,nil,
            function(unit,v) return format(unit,v,S.StyleOf(rawget(card,"def"),rawget(card,"item"))) end)
        card.mapDeck=ns.WorkspaceMapDeck.create(chart,card.mapPanel,card)
        card.mapPanel.part=function(id) return card.resolvedParts and card.resolvedParts[id],rawget(card.box,id) end
        card.mapPanel.ink=function(id,fs,font,color) S.PartInk(card,id,fs,font,color) end
        card.mapName=ownText(card.mapPanel.nameText); card.mapPick=ownText(card.mapPanel.selector.label)
        card.mapPanel.redraw=function(draw) ns.WorkspaceTurn.redraw(card,draw) end
        card.mapPanel.cutEnded=function()
            if rawget(card.mapPanel,"recut") then
                card.mapPanel.recut=nil
                S.refreshWorkspace()
            elseif S.TurnNow(card)~=0 then S.refreshWorkspace() end
        end
    elseif kind=="rows" then
        card.lines={}
        card.addLine=function(n)
            local name=C.text(chart,"small","text")
            name:SetWordWrap(false)
            local value=C.text(chart,"small","muted")
            value:SetJustifyH("RIGHT")
            -- M5: a click on a row marks it (S.SelectKey)
            local hit=CreateFrame("Button",nil,chart)
            hit:SetScript("OnClick",function(self,button)
                if button=="RightButton" then S.OpenRowMenu(card,self,rawget(self,"itemKey"))
                elseif self.key~=nil then S.SelectKey(card,self.key) end
            end)
            if hit.RegisterForClicks then hit:RegisterForClicks("LeftButtonUp","RightButtonUp") end
            card.lines[n]={name=name,value=value,hit=hit}
        end
        for n=1,ROWS do card.addLine(n) end
    elseif kind=="bars" then
        -- column chart: one thin column per row (up to BARS), value on hover, first and last key below
        card.columns={}
        for n=1,BARS do
            local col=CreateFrame("Frame",nil,chart)
            col:EnableMouse(true)
            col.fill=col:CreateTexture(nil,"ARTWORK")
            col.fill:SetPoint("BOTTOMLEFT"); col.fill:SetPoint("BOTTOMRIGHT")
            col.fill:SetColorTexture(Theme.Color("accent"))
            -- R2-12: the value stands on the bar
            col.tag=C.text(col,"meta","muted")
            col.tag:SetPoint("BOTTOM",col.fill,"TOP",0,1)
            col:SetScript("OnEnter",function(self)
                if not self.key or not GameTooltip then return end
                ns.Theme.AnchorTooltip(self)
                GameTooltip:SetText(self.key,1,1,1)
                GameTooltip:AddLine(self.label or "",0.8,0.8,0.8)
                GameTooltip:Show()
            end)
            col:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
            col:SetScript("OnMouseUp",function(self,button)
                if button=="RightButton" then if S.OpenItemMenu then S.OpenItemMenu(card) end
                elseif self.rawKey~=nil then S.SelectKey(card,self.rawKey) end
            end)
            col:Hide()
            card.columns[n]=col
        end
        local axis=box(card)
        card.box.axis=axis
        card.top=C.text(axis,"meta","muted")
        card.top:SetPoint("CENTER",0,0)
        card.first=C.text(axis,"meta","muted")
        card.first:SetPoint("BOTTOMLEFT",0,0)
        card.last=C.text(axis,"meta","muted")
        card.last:SetPoint("BOTTOMRIGHT",0,0)
    elseif kind=="line" or kind=="timeline" then
        -- M5 line: connected points (one per row), hover shows key and value.
        -- M5 timeline: one tick per record on a time axis, hover shows time and label.
        local tip=function(self)
            if not self.key or not GameTooltip then return end
            ns.Theme.AnchorTooltip(self)
            GameTooltip:SetText(self.key,1,1,1)
            if self.label then GameTooltip:AddLine(self.label,0.8,0.8,0.8) end
            GameTooltip:Show()
        end
        card.marks={}
        local count=kind=="line" and POINTS or TICKS
        local function addMark(n)
            local m=CreateFrame("Frame",nil,chart)
            m:EnableMouse(true)
            m.dot=m:CreateTexture(nil,"OVERLAY")
            m.dot:SetTexture(FLAT); m.dot:SetVertexColor(Theme.Color("accent"))
            m:SetScript("OnEnter",tip)
            m:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
            m:SetScript("OnMouseUp",function(self,button)
                if button=="RightButton" then if S.OpenItemMenu then S.OpenItemMenu(card) end
                elseif self.rawKey~=nil then S.SelectKey(card,self.rawKey) end
            end)
            m:Hide()
            card.marks[n]=m
        end
        for n=1,count do addMark(n) end
        card.addMark=addMark
        if kind=="timeline" then
            chart:EnableMouseWheel(not rawget(card,"projection"))
            chart:SetScript("OnMouseWheel",function(_,delta)
                if rawget(card,"projection") then return end
                if IsControlKeyDown and IsControlKeyDown() then
                    S.TimelineStep(card,delta>0 and "in" or "out")
                else S.TimelineStep(card,delta>0 and "newer" or "older") end
            end)
        end
        if kind=="line" then
            card.segs={}
            for n=1,POINTS-1 do
                local l=chart:CreateLine(nil,"ARTWORK")
                l:SetThickness(2); l:SetColorTexture(Theme.Color("accent")); l:Hide()
                card.segs[n]=l
            end
        else
            card.base=chart:CreateTexture(nil,"BORDER")
            card.base:SetTexture(FLAT); card.base:SetVertexColor(Theme.Color("edge")); card.base:SetHeight(1)
            card.base:SetPoint("LEFT",chart,"LEFT",0,0); card.base:SetPoint("RIGHT",chart,"RIGHT",0,0)
        end
        local axis=box(card)
        card.box.axis=axis
        card.top=C.text(axis,"meta","muted")
        card.top:SetPoint("CENTER",0,0)
        card.first=C.text(axis,"meta","muted")
        card.first:SetPoint("BOTTOMLEFT",0,0)
        card.last=C.text(axis,"meta","muted")
        card.last:SetPoint("BOTTOMRIGHT",0,0)
    elseif kind=="pie" then
        -- R2-09: ring chart on the left, legend (colour, name, value, share) on the right
        card.ring={}
        card.legend={}
        for n=1,PIE_ROWS do
            local row=CreateFrame("Button",nil,chart)
            row.swatch=row:CreateTexture(nil,"ARTWORK")
            row.swatch:SetTexture(FLAT); row.swatch:SetSize(8,8); row.swatch:SetPoint("LEFT",0,0)
            row.value=C.text(row,"small","muted"); row.value:SetJustifyH("RIGHT")
            row.value:SetPoint("RIGHT",0,0)
            row.name=C.text(row,"small","text"); row.name:SetJustifyH("LEFT"); row.name:SetWordWrap(false)
            row.name:SetPoint("LEFT",12,0); row.name:SetPoint("RIGHT",row.value,"LEFT",-6,0)
            row:SetScript("OnClick",function(self,button)
                if button=="RightButton" then S.OpenRowMenu(card,self,rawget(self,"itemKey"))
                elseif rawget(self,"rawKey")~=nil then S.SelectKey(card,self.rawKey) end
            end)
            if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp","RightButtonUp") end
            row:Hide()
            card.legend[n]=row
        end
    elseif kind=="table" then
        -- M5 table: entry, value, count, share; a click on a row selects its key
        local function cell(parent,justify,color)
            local t=C.text(parent,"small",color or "text"); t:SetJustifyH(justify); t:SetWordWrap(false)
            return t
        end
        card.head={key=cell(chart,"LEFT","muted"),value=cell(chart,"RIGHT","muted"),n=cell(chart,"RIGHT","muted"),share=cell(chart,"RIGHT","muted")}
        card.head.key:SetText(T("TBL_KEY")); card.head.value:SetText(T("TBL_VALUE"))
        card.head.n:SetText(T("TBL_N")); card.head.share:SetText(T("TBL_SHARE"))
        card.trows={}
        card.addRow=function(n)
            local row=CreateFrame("Button",nil,chart)
            row.key,row.value,row.n,row.share=cell(row,"LEFT"),cell(row,"RIGHT","accent"),cell(row,"RIGHT","muted"),cell(row,"RIGHT","muted")
            row:SetScript("OnClick",function(self,button)
                if button=="RightButton" then S.OpenRowMenu(card,self,rawget(self,"itemKey"))
                elseif self.rawKey~=nil then S.SelectKey(card,self.rawKey) end
            end)
            if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp","RightButtonUp") end
            row:Hide()
            card.trows[n]=row
        end
        for n=1,TABLE_ROWS do card.addRow(n) end
    end
    if rawget(card,"first") then for _,key in ipairs({"first","top","last"}) do ownText(card[key]) end end
    if rawget(card,"head") then for _,key in pairs(HEAD_PARTS) do ownText(card.head[key]) end end
    card.labels,card.extraValues,card.arrows={},{},{}
    card:SetScript("OnMouseUp",function(self,button)
        if button=="RightButton" and S.OpenItemMenu then S.OpenItemMenu(self) end
    end)
    return card
end

-- M4: places come from Workspace/Layout.lua (grid or canvas), drawn by UI/WorkspaceBoard.lua.
local function layoutCards(view) S.LayoutBoard(view) end

-- R4-250: colours, form and tone of a map, one click each
function S.UsesHeat(def)
    if type(def)~="table" then return false end
    if def.view=="heatmap" then return true end
    for _,layer in ipairs(ns.WorkspaceMapViews.every(def)) do if layer.kind=="cells" then return true end end
    return false
end
function S.HeatTiles(def,item)
    return (item and item.paint and item.paint.heatForm or def and def.style and def.style.heatForm)=="tiles"
end
S.HEAT_COLORS=ns.WorkspaceHeat and ns.WorkspaceHeat.PALETTES[1].colors
function S.MapLookEntries(card,key)
    local item,def=card.item,rawget(card,"def")
    local list={}
    local style=styleOf(def,item)
    local function set(name,v)
        item.paint=item.paint or {}
        item.paint[name]=v
        if not next(item.paint) then item.paint=nil end
        S.RefreshBehavior()
    end
    if key=="HEAT_COLORS" then
        local now=style.heat and table.concat(style.heat,",") or nil
        for i,p in ipairs(ns.WorkspaceHeat.PALETTES) do
            local mark=""
            for _,hex in ipairs(p.colors) do mark=mark.."|cff"..hex:sub(2).."■|r" end
            local same=now==table.concat(p.colors,",") or not now and i==1
            list[#list+1]={(same and "» " or "   ")..mark.."  "..p[lang()=="de" and "de" or "en"],function() set("heat",ns.WorkspaceSpec.copy(p.colors)) end}
        end
        list[#list+1]={"   "..T("HEAT_OWN"),function() S.OpenColors(card) end}
    elseif key=="HEAT_FORM" then
        for _,form in ipairs({"soft","tiles"}) do
            list[#list+1]={((style.heatForm or "soft")==form and "» " or "   ")..T("HEAT_FORM_"..form),function() set("heatForm",form) end}
        end
    else
        for _,tone in ipairs(ns.WorkspaceMapView.TONE_ORDER) do
            list[#list+1]={((style.mapTone or S.UsesHeat(def) and "soft" or "original")==tone and "» " or "   ")..T("MAP_TONE_"..tone),function() set("mapTone",tone) end}
        end
    end
    return list
end
function S.SwitchForm(card,view,step)
    local item=rawget(card,"item")
    if type(item)~="table" or not ns.WorkspaceChange.setForm(item,view,step,lang()) then return false end
    S.marked[item]=nil
    S.RefreshBehavior()
    return true
end
function S.FormEntries(card)
    local def,list=rawget(card,"def"),{}
    for _,v in ipairs(ns.WorkspaceChange.forms(def)) do
        list[#list+1]={(def.view==v and "» " or "   ")..T(VIEW_NAMES[v]),function() S.SwitchForm(card,v) end}
    end
    return list
end
function S.SetCardMeta(card,def,range)
    local period=def and S.RangeLabel(range) or ""
    local kind=def and T(VIEW_NAMES[def.view] or "V_METRIC") or ""
    local pieces=def and def.canvas and def.canvas.items
    local piece=pieces and #pieces==1 and pieces[1]
    if piece and piece.type=="live" and piece.show=="spells" then
        period=lang()=="de" and "Aktueller oder letzter Kampf" or "Current or last fight"
        kind=lang()=="de" and "WoW-Schadensmesser" or "WoW damage meter"
    end
    card.canForm=type(rawget(card,"item"))=="table" and #ns.WorkspaceChange.forms(def)>1 or nil
    if rawget(card,"canForm") then kind="‹ "..kind.." ›" end
    card.meta:SetText(def and (period.." · "..kind) or "")
    card.period:SetText(period)
    card.viewType:SetText(kind)
end

-- Builds the cards for the active workspace's items (frames are pooled per kind, never freed).
local function syncCards(view)
    local Spec=ns.WorkspaceSpec
    local ws=workspaceSettings()
    local items=Spec.items(ws)
    -- rawget: unset fields of a frame are nil in the client, but not on every test stub
    view.pool=rawget(view,"pool") or {}
    local used={}
    for _,card in ipairs(view.cards or {}) do card:Hide() end
    view.cards,view.tiles,view.lists={},{},{}
    for index,item in ipairs(items) do
        local def=Spec.get(item.ref)
        local kind=ns.WorkspaceSpec.cardKind(def)
        used[kind]=(used[kind] or 0)+1
        view.pool[kind]=view.pool[kind] or {}
        local card=view.pool[kind][used[kind]]
        if not card then card=newCard(view.content,kind); view.pool[kind][used[kind]]=card end
        card.index,card.item,card.def=index,item,def
        card.title:SetText(def and Spec.titleOf(def,item,lang()) or T("WS_MISSING"))
        S.SetCardMeta(card,def,item.range or (def and def.range) or ws.range)
        card:Show()
        view.cards[#view.cards+1]=card
        if kind=="metric" then view.tiles[#view.tiles+1]=card else view.lists[#view.lists+1]=card end
    end
    view.signature=#items..":"..tostring(ws.page or 1)
    layoutCards(view)
end

-- Draws the shape of a card: the rectangle is the backdrop, other shapes a texture (round: masked,
-- diamond: a rotated square) or three lines (triangle); "none" shows only the content.
-- Bounded, reused regions. The curve is drawn with horizontal strips behind the outline.
local function styledFrame(card,style,w,h)
    local width=math.min(w,h,style.borderWidth or 1)
    if width<=0 then return end
    local x,y=width/2,width/2
    local right,bottom=w-x,h-y
    local radius=math.min(style.cornerRadius or 0,(right-x)/2,(bottom-y)/2)
    local points={}
    if style.outline then
        for _,p in ipairs(style.outline) do
            points[#points+1]={x+(right-x)*p[1]/1000,y+(bottom-y)*p[2]/1000}
        end
    else
        local r,g,b=styleColor(style,"background","card")
        local strips=rawget(card,"cornerFill") or {}
        card.cornerFill=strips
        local function fill(i,left,top,wide,high)
            if high<=0 or wide<=0 then return end
            local tex=strips[i] or card:CreateTexture(nil,"BACKGROUND")
            strips[i]=tex
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT",card,"TOPLEFT",left,-top)
            tex:SetSize(wide,high)
            tex:SetColorTexture(r,g,b,1)
            tex:Show()
        end
        fill(1,x,y+radius,right-x,bottom-y-2*radius)
        if radius>0 then
            local count=math.ceil(radius)
            local step=radius/count
            for i=1,count do
                local d=radius-(i-0.5)*step
                local inset=radius-math.sqrt(math.max(0,radius*radius-d*d))
                fill(i*2,x+inset,y+(i-1)*step,right-x-2*inset,step)
                fill(i*2+1,x+inset,bottom-i*step,right-x-2*inset,step)
            end
            for i,c in ipairs({{right-radius,y+radius},{right-radius,bottom-radius},
                {x+radius,bottom-radius},{x+radius,y+radius}}) do
                for j=0,5 do
                    local angle=(i-2+j/5)*math.pi/2
                    points[#points+1]={c[1]+radius*math.cos(angle),c[2]+radius*math.sin(angle)}
                end
            end
        else
            points={{x,y},{right,y},{right,bottom},{x,bottom}}
        end
    end
    local r,g,b=styleColor(style,"border","border")
    local lines=rawget(card,"outlineLines") or {}
    card.outlineLines=lines
    for i,a in ipairs(points) do
        local z=points[i%#points+1]
        local line=lines[i] or card:CreateLine(nil,"BORDER")
        lines[i]=line
        if math.abs(z[1]-a[1])+math.abs(z[2]-a[2])>0.001 then
            line:SetStartPoint("TOPLEFT",card,a[1],-a[2])
            line:SetEndPoint("TOPLEFT",card,z[1],-z[2])
            line:SetThickness(width)
            line:SetColorTexture(r,g,b,1)
            line:Show()
        end
    end
end
local function hideStyledFrame(card)
    for _,tex in pairs(rawget(card,"cornerFill") or {}) do tex:Hide() end
    for _,line in ipairs(rawget(card,"outlineLines") or {}) do line:Hide() end
end
-- Draws a closed outline (pixels from the top left of the frame) with pooled lines.
function S.DrawOutline(frame,pool,points,width,r,g,b,a,layer)
    if not frame.CreateLine then return end
    local n=#points/2
    for i=1,n do
        local line=pool[i]
        if not line then line=frame:CreateLine(nil,layer or "BORDER"); pool[i]=line end
        local j=i%n+1
        line:SetThickness(width)
        line:SetColorTexture(r,g,b,a or 1)
        line:SetStartPoint("TOPLEFT",frame,points[2*i-1],-points[2*i])
        line:SetEndPoint("TOPLEFT",frame,points[2*j-1],-points[2*j])
        line:Show()
    end
    for i=n+1,#pool do pool[i]:Hide() end
end
function S.DrawCardShapeOutline(card,points,style)
    local r,g,b=styleColor(style,"border","edge")
    S.DrawOutline(card,card.edges,points,style.borderWidth or 2,r,g,b)
end
local function applyShape(card,shape,w,h,hidden,points)
    hideStyledFrame(card)
    local style=styleOf(rawget(card,"def"),rawget(card,"item"))
    if hidden then shape="none" end
    local Theme=ns.Theme
    local t=card.shape
    for _,l in ipairs(card.edges) do l:Hide() end
    for _,s in ipairs(rawget(card,"strips") or {}) do s:Hide() end
    local mask=rawget(card,"roundMask")
    local upright=shape=="round" and not style.outline and ns.WorkspaceParts.turnOf(rawget(card,"item"),rawget(card,"def"))==0
    if not upright and mask and rawget(card,"roundMasked") then
        t:RemoveMaskTexture(mask)
        card.roundMasked=false
    end
    if shape~="none" and style.outline and points then
        -- an own contour without a surface
        Theme.SetBackdropAlpha(card,"card","border",0)
        t:Hide()
        S.DrawCardShapeOutline(card,points,style)
        return
    end
    if shape=="rect" and not points then
        if card.CreateLine and (style.border or style.borderWidth or style.cornerRadius) then
            Theme.SetBackdropAlpha(card,"card","border",0)
            t:Hide()
            styledFrame(card,style,w,h)
            return
        end
        Theme.SetBackdropAlpha(card,"card","border",1)
        if style.background then
            local r,g,b=styleColor(style,"background","card")
            card:SetBackdropColor(r,g,b,1)
        end
        t:Hide()
        return
    end
    Theme.SetBackdropAlpha(card,"card","border",0)
    t:ClearAllPoints()
    if t.SetRotation then t:SetRotation(0) end
    if shape=="none" or not points then t:Hide(); return end
    if upright then
        t:SetAllPoints(card)
        if not rawget(card,"roundMask") and card.CreateMaskTexture and t.AddMaskTexture then
            local m=card:CreateMaskTexture()
            m:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            m:SetAllPoints(card)
            card.roundMask=m
        end
        if rawget(card,"roundMask") and not rawget(card,"roundMasked") then
            t:AddMaskTexture(card.roundMask)
            card.roundMasked=true
        end
        t:SetVertexColor(styleColor(style,"background","card")); t:Show()
    else
        -- R4-25 shape library: the surface filled with thin strips, the outline drawn with lines
        t:Hide()
        card.strips=rawget(card,"strips") or {}
        local x0,y0,x1,y1=ns.WorkspaceFreeform.box(points)
        local unit={}
        for i=1,#points,2 do
            unit[i]=x1>x0 and (points[i]-x0)/(x1-x0) or 0
            unit[i+1]=y1>y0 and (points[i+1]-y0)/(y1-y0) or 0
        end
        local rows=math.max(8,math.min(160,math.floor((y1-y0)/2)))
        local r,g,b=styleColor(style,"background","card")
        for i,span in ipairs(ns.WorkspaceFreeform.spans(unit,rows)) do
            local s=card.strips[i]
            if not s then s=card:CreateTexture(nil,"BACKGROUND"); s:SetTexture("Interface\\Buttons\\WHITE8X8"); card.strips[i]=s end
            s:ClearAllPoints()
            s:SetPoint("TOPLEFT",card,"TOPLEFT",x0+span.l*(x1-x0),-(y0+span.t*(y1-y0)))
            s:SetSize(math.max(1,(span.r-span.l)*(x1-x0)),math.max(1,(span.b-span.t)*(y1-y0)+0.5))
            s:SetVertexColor(r,g,b,1)
            s:Show()
        end
    end
    S.DrawCardShapeOutline(card,points,style)
end

-- R4-142: an element reacts exactly where it is visible. Frames of the game are always rectangles, so the
-- mouse is switched off for a shaped element while the cursor is in an empty corner; the click then reaches
-- whatever lies behind it. Only the mouse of OmniView's own frames is touched.
S.shapedCards=setmetatable({},{__mode="k"})
function S.UnmuteCard(card)
    local muted=rawget(card,"muted")
    card.muted=nil
    for _,f in ipairs(muted or {}) do
        f:EnableMouse(true)
        if rawget(f,"ovTipOnly") and f.SetMouseClickEnabled then f:SetMouseClickEnabled(false) end -- tooltips never take clicks
    end
end
local function muteCard(card)
    local list=rawget(card,"muted") or {}
    local function walk(f,depth)
        if type(f.IsMouseEnabled)=="function" and f:IsMouseEnabled()==true then f:EnableMouse(false); list[#list+1]=f end
        if depth<8 and type(f.GetChildren)=="function" then for _,child in ipairs({f:GetChildren()}) do walk(child,depth+1) end end
    end
    walk(card,0)
    card.muted=list
end
function S.CardHit(card,x,y)
    local points=rawget(card,"outlinePx")
    if not points then return true end
    local left,top=card:GetLeft(),card:GetTop()
    if type(left)~="number" or type(top)~="number" then return true end
    return ns.WorkspaceFreeform.inside(points,x-left,top-y)
end
function S.WatchShapes()
    if type(GetCursorPosition)~="function" then return end
    local px,py=GetCursorPosition()
    local held=type(IsMouseButtonDown)=="function" and IsMouseButtonDown()
    for card in pairs(S.shapedCards) do
        local scale=card:IsVisible() and card:GetEffectiveScale()
        local hit=true
        local board=S.views and S.views.workspace
        -- the handles lie on or beyond the outline; while parts are arranged everything reacts
        if type(scale)=="number" and scale>0 and not (board and rawget(board,"partCard")==card) then
            hit=S.CardHit(card,px/scale,py/scale)
            local edit=rawget(card,"edit")
            for _,f in ipairs({rawget(card,"grip") or false,edit and rawget(edit,"grip") or false,edit and rawget(edit,"turn") or false}) do
                if f and f:IsVisible()==true and f:IsMouseOver()==true then hit=true end
            end
        end
        if held then
            -- a part being dragged keeps the cursor, the rest stays as it is
            if rawget(card,"turned") and type(scale)=="number" and scale>0 then ns.WorkspaceTurn.follow(card,px/scale,py/scale) end
        elseif hit then
            if rawget(card,"muted") then S.UnmuteCard(card) end
            if rawget(card,"turned") and type(scale)=="number" and scale>0 then ns.WorkspaceTurn.follow(card,px/scale,py/scale) end
        else muteCard(card) end
    end
end
function S.SetCardOutline(card,points,w,h)
    card.outlinePx=points
    local l,r,t,b=0,0,0,0
    if points then
        -- a turned element can reach beyond its frame: the mouse area grows with it
        local x0,y0,x1,y1=ns.WorkspaceFreeform.box(points)
        l,t,r,b=math.min(0,x0),math.min(0,y0),math.min(0,w-x1),math.min(0,h-y1)
        S.shapedCards[card]=true
        if not S.shapeWatcher then
            S.shapeWatcher=CreateFrame("Frame")
            local elapsed=0
            S.shapeWatcher:SetScript("OnUpdate",function(_,dt)
                elapsed=elapsed+(tonumber(dt) or 0)
                if elapsed<0.04 then return end
                elapsed=0
                S.WatchShapes()
            end)
        end
    elseif S.shapedCards[card] then
        S.shapedCards[card]=nil
        S.UnmuteCard(card)
    end
    if card.SetHitRectInsets then card:SetHitRectInsets(l,r,t,b) end
    local edit=rawget(card,"edit")
    if edit and edit.SetHitRectInsets then edit:SetHitRectInsets(l,r,t,b) end
    -- the size grip of a HUD display sits on the outline as well
    local grip=rawget(card,"grip")
    if grip then
        local gx,gy
        if points and type(w)=="number" and type(h)=="number" then
            local turn=math.rad(ns.WorkspaceParts.turnOf(rawget(card,"item"),rawget(card,"def")))
            local dx,dy=w/2,h/2
            gx,gy=ns.WorkspaceFreeform.ray(points,w/2,h/2,dx*math.cos(turn)-dy*math.sin(turn),dx*math.sin(turn)+dy*math.cos(turn))
        end
        grip:ClearAllPoints()
        if gx then grip:SetPoint("CENTER",card,"TOPLEFT",gx,-gy) else grip:SetPoint("BOTTOMRIGHT",card,"BOTTOMRIGHT",0,0) end
    end
end
-- A map cut is as large and as shaped as its outline: the frame line, the grip and the mouse follow it.
function S.SetCutOutline(card)
    local points=card.mapPanel:outline()
    local w,h=card:GetWidth(),card:GetHeight()
    local parts=rawget(card,"resolvedParts")
    local chart=parts and parts.chart
    if not points or not chart or type(w)~="number" or type(h)~="number" then
        card.mapPanel:frameLine(nil)
        if rawget(card,"cutPx") then card.cutPx=nil; S.SetCardOutline(card,nil,w,h) end
        return
    end
    local turn=math.rad(S.TurnNow(card))
    local c,s=math.cos(turn),math.sin(turn)
    for i=1,#points,2 do
        local x,y=points[i]+chart.x-w/2,points[i+1]+chart.y-h/2
        points[i],points[i+1]=w/2+x*c-y*s,h/2+x*s+y*c
    end
    card.cutPx={points=points,w=w,h=h}
    S.SetCardOutline(card,points,w,h)
    local style=styleOf(rawget(card,"def"),rawget(card,"item"))
    local own=rawget(card,"item") and card.item.paint
    local shown=not parts.bgHidden and (not own or own.borderWidth~=0)
    local r,g,b=styleColor(style,"border","accent")
    card.mapPanel:frameLine(shown and (style.borderWidth or 2) or nil,r,g,b)
end
-- Outline in pixels an element has (or would have) at a size; nil for the plain rectangle.
function S.OutlineFor(card,w,h)
    local P=ns.WorkspaceParts
    local item,def=rawget(card,"item"),rawget(card,"def")
    local now=rawget(card,"cutPx")
    if now and ns.WorkspaceMapView.cutOf(item) then
        local out={}
        for i=1,#now.points,2 do out[i],out[i+1]=now.points[i]*w/now.w,now.points[i+1]*h/now.h end
        return out
    end
    return P.outline(item,def,styleOf(def,item),w,h)
end
-- The same outline on a helper frame (drop preview, edit frame) instead of its rectangle.
function S.ShapeFrame(frame,points,width)
    local pool=rawget(frame,"shapeLines")
    if not points then
        for _,line in ipairs(pool or {}) do line:Hide() end
        return false
    end
    if not pool then pool={}; frame.shapeLines=pool end
    local r,g,b=ns.Theme.Color("accent")
    S.DrawOutline(frame,pool,points,width or 2,r,g,b,0.9,"OVERLAY")
    return true
end

local function textPart(card,pool,i,style,color)
    local l=pool[i]
    if l then return l end
    l=box(card)
    l.text=boxText(card,l,style,color)
    pool[i]=l
    return l
end

-- QA-132: an added text changes with a double click outside the editor too
function S.LabelMouse(card,l,id,on)
    local entry=rawget(card,"hudEntry")
    local board=S.views and S.views.workspace
    l.labelID=id
    if not rawget(l,"ovForward") then
        l.ovForward=true
        l:SetScript("OnMouseDown",function(self,button)
            if button~="LeftButton" then return end
            local now,last=GetTime(),rawget(self,"pressed")
            self.pressed=now
            if last and now-last<0.4 then self.pressed=nil; S.EditPartText(card,self.labelID,self) end
        end)
        l:SetScript("OnMouseUp",function(_,button)
            local handler=button=="RightButton" and card:GetScript("OnMouseUp")
            if handler then handler(card,button) end
        end)
        if l.RegisterForDrag then l:RegisterForDrag("LeftButton") end
        l:SetScript("OnDragStart",function() local f=card:GetScript("OnDragStart"); if f then f(card) end end)
        l:SetScript("OnDragStop",function() local f=card:GetScript("OnDragStop"); if f then f(card) end end)
    end
    on=on and (entry and not entry.locked or not entry and rawget(card,"index")~=nil and not (board and board.editing))
    l:EnableMouse(on==true)
end
local function fitPartText(fs,font,id,rect)
    if fs.SetFont then
        local maxSize=rect.fontSize or rect.native or ns.WorkspaceParts.fontSize(id,rect.h)
        local size=math.max(1,math.min(maxSize,math.floor(rect.h)))
        fs:SetFont(font,size,"")
        local measure=fs.GetUnboundedStringWidth or fs.GetStringWidth
        local width=measure and measure(fs)
        if type(width)=="number" and width>rect.w and rect.w>0 then
            fs:SetFont(font,math.max(1,math.floor(size*rect.w/width)),"")
        end
    end
    ns.WorkspaceTurn.text(fs,fs:GetParent(),rect.w,rect.h,rect.rot,rect.align or id=="label" and "CENTER" or "LEFT","MIDDLE")
end

-- R2-07: drawn layer from the element's z (card + 1 .. card + 4; editor frames lie above at + 8)
local function placePart(frame,card,e,back)
    local canvas=card.kind=="canvas" and rawget(card.box,"chart")==frame
    local container=(not canvas and rawget(card,"activeContentClip")) or card
    if frame:GetParent()~=container then frame:SetParent(container) end
    local bg=rawget(frame,"partBackground")
    if e.bg and not e.bgHidden then
        if not bg then
            bg=frame:CreateTexture(nil,"BACKGROUND")
            bg:SetAllPoints(frame)
            frame.partBackground=bg
        end
        local r,g,b=ns.WorkspaceTheme.rgb(e.bg)
        bg:SetColorTexture(r,g,b,1)
        bg:Show()
    elseif bg then bg:Hide() end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT",card,"TOPLEFT",e.x,-e.y)
    frame:SetSize(math.max(1,e.w),math.max(1,e.h))
    if frame.SetFrameLevel and card.GetFrameLevel then
        local z=e.z or 0
        local level=z<0 and 1 or z>0 and (z>=3 and 4 or 3) or (back and 1 or 2)
        frame:SetFrameLevel((card:GetFrameLevel() or 1)+level)
    end
    frame:Show()
end
local ARROW_POINTS={right={0,0.5,1,0.5},left={1,0.5,0,0.5},up={0.5,1,0.5,0},down={0.5,0,0.5,1}}
local function drawCardArrow(card,i,e)
    local lines=card.arrows[i]
    if not lines then
        if not card.CreateLine then return end
        lines={}
        lines.layer=CreateFrame("Frame",nil,card)
        lines.layer:SetAllPoints(card)
        for n=1,3 do lines[n]=lines.layer:CreateLine(nil,"ARTWORK") end
        card.arrows[i]=lines
    end
    local container=rawget(card,"activeContentClip") or card
    if lines.layer:GetParent()~=container then lines.layer:SetParent(container) end
    lines.layer:SetFrameLevel(ns.WorkspaceParts.level(card,card.resolvedParts.ranks,"a"..i))
    local points=ARROW_POINTS[e.direction]
    local x1,y1=e.x+e.w*points[1],e.y+e.h*points[2]
    local x2,y2=e.x+e.w*points[3],e.y+e.h*points[4]
    local dx,dy=points[3]-points[1],points[4]-points[2]
    local length=math.max(e.w*math.abs(dx),e.h*math.abs(dy))
    if e.rot then
        local angle=math.rad(e.rot)
        local c,s=math.cos(angle),math.sin(angle)
        dx,dy=dx*c+dy*s,dy*c-dx*s
        local cx,cy=e.x+e.w/2,e.y+e.h/2
        length=math.min(e.w/math.max(1e-8,math.abs(dx)),e.h/math.max(1e-8,math.abs(dy)))
        x1,y1=cx-dx*length/2,cy-dy*length/2
        x2,y2=cx+dx*length/2,cy+dy*length/2
    end
    local head=math.min(10,length*0.4)
    local spread=math.min(head*0.6,(dx==0 and e.w or e.h)*0.45)
    local r,g,b=ns.Theme.Color("accent")
    if e.color then r,g,b=ns.WorkspaceTheme.rgb(e.color) end
    local function line(n,x,y,u,v)
        local l=lines[n]
        l:SetStartPoint("TOPLEFT",card,x,-y)
        l:SetEndPoint("TOPLEFT",card,u,-v)
        l:SetColorTexture(r,g,b,1)
        l:SetThickness(math.max(1,math.min(4,spread/2)))
        l:Show()
    end
    line(1,x1,y1,x2,y2)
    line(2,x2,y2,x2-dx*head+dy*spread,y2-dy*head-dx*spread)
    line(3,x2,y2,x2-dx*head-dy*spread,y2-dy*head+dx*spread)
end

-- R4-22 (owner 13.12.2026): a text element only takes the room its text needs. The stored rectangle
-- stays the largest box (its height sets the font size); outline and grips in the editor shrink to
-- the drawn text, anchored by the alignment (left keeps x, right keeps the right edge, centre the middle).
S.TEXT_PAD=6
function S.FitTextRect(card,id,r)
    local P=ns.WorkspaceParts
    if type(r)~="table" or r.hide or r.icon or (r.rot and r.rot~=0) then return r end
    local fs,align
    if type(id)=="number" then
        local l=rawget(card,"labels") and card.labels[id]
        fs,align=l and rawget(l,"text"),r.align or "CENTER"
    elseif P.valueIndex(id) then
        local l=rawget(card,"extraValues") and card.extraValues[P.valueIndex(id)]
        fs,align=l and rawget(l,"text"),r.align or "CENTER"
    elseif P.TEXT[id] then
        fs,align=rawget(card,id),r.align or "LEFT"
    elseif P.pieceIndex(id) then
        -- R4-97 (owner 14.12.2026): text and number blocks only as wide as their content; tables,
        -- checklists and charts keep their full box
        local cv=rawget(card,"canvasView")
        local index=P.pieceIndex(id)
        fs=cv and rawget(cv,"pieceText") and cv.pieceText[index]
        align=r.align or (r.type=="value" and "CENTER" or "LEFT")
    end
    if type(fs)~="table" then return r end
    local measure=fs.GetUnboundedStringWidth or fs.GetStringWidth
    local ok,width=pcall(measure,fs)
    if not ok or type(width)~="number" or width<=0 then return r end
    local w=math.ceil(width)+S.TEXT_PAD
    if w>=r.w then return r end
    local out={}
    for k,v in pairs(r) do out[k]=v end
    out.w=w
    if align=="RIGHT" then out.x=r.x+r.w-w elseif align=="CENTER" then out.x=r.x+(r.w-w)/2 end
    return out
end

-- The client clips rectangular child regions. Use an inscribed rectangle so
-- updated or rotated content stays inside the contour without changing saved positions.
function S.ClipCardContents(card,shape,w,h)
    local x,y,width,height=ns.WorkspaceParts.shapeArea(shape,w,h)
    local clip=rawget(card,"contentClip")
    if width==w and height==h then
        card.activeContentClip=nil
        return
    end
    if not clip then
        clip=CreateFrame("Frame",nil,card)
        if not clip.SetClipsChildren then return end
        clip:SetClipsChildren(true)
        card.contentClip=clip
    end
    clip:ClearAllPoints()
    clip:SetPoint("TOPLEFT",card,"TOPLEFT",x,-y)
    clip:SetSize(width,height)
    card.activeContentClip=clip
end

-- QA-130: the angle an element is shown at. While its parts are arranged or its map is cut it stands upright,
-- so every part moves the way it is pulled.
function S.TurnNow(card)
    local board=S.views and S.views.workspace
    if board and rawget(board,"partCard")==card then return 0 end
    local panel=rawget(card,"mapPanel")
    if panel and (rawget(panel,"recut") or panel.cutting and panel:cutting()==true) then return 0 end
    return ns.WorkspaceParts.turnOf(rawget(card,"item"),rawget(card,"def"))
end
local BACKDROP={"Center","TopEdge","BottomEdge","LeftEdge","RightEdge","TopLeftCorner","TopRightCorner","BottomLeftCorner","BottomRightCorner",
    "shape","roundMask","edit","grip"}
local function turnCard(card)
    if type(card.GetRegions)~="function" then return end
    local degrees=S.TurnNow(card)
    if degrees==0 then return end
    -- the surface and its outline are already drawn at the angle
    local skip={}
    for _,key in ipairs(BACKDROP) do local v=rawget(card,key); if v then skip[v]=true end end
    for _,key in ipairs({"edges","strips","partFrames"}) do for _,v in ipairs(rawget(card,key) or {}) do skip[v]=true end end
    if not ns.WorkspaceTurn.apply(card,degrees,skip) and not rawget(card,"turnLater") and C_Timer and C_Timer.After then
        -- shown for the first time: the client knows the places in the next frame
        card.turnLater=true
        C_Timer.After(0,function()
            card.turnLater=nil
            if card:IsShown() and not rawget(card,"drawing") then turnCard(card) end
        end)
    end
end
-- Everything that draws on an element runs inside this; only the outermost call turns it.
local function drawn(card,draw,...)
    if rawget(card,"drawing") then return draw(card,...) end
    ns.WorkspaceTurn.upright(card)
    card.drawing=true
    local ok,err=pcall(draw,card,...)
    card.drawing=nil
    if not ok then error(err,0) end
    turnCard(card)
end

-- Usual font size of the inner texts as long as they stand at their usual place; LEGACY ones are drawn by the chart.
local NATIVE={clock=24,clockState=12,clockLast=11,figName=12,figTime=12,figRace=12,figLook=12,btnStart=13,btnPause=12,btnResume=12,btnStop=12,mapName=11,toggle=12}
local INK={clock="accent",figName="text",btnStart="onAccent",btnPause="text",btnResume="text",btnStop="text",toggle="text"}
local LEGACY={axisFirst=true,axisTop=true,axisLast=true,axisTitle=true,headKey=true,headValue=true,headCount=true,headShare=true}
local BUTTONS={figName=function(c) return c.figure.name end,figPrev=function(c) return c.figure.prev end,figNext=function(c) return c.figure.next end,
    figLeft=function(c) return c.figure.controls and c.figure.controls[1] end,figRight=function(c) return c.figure.controls and c.figure.controls[2] end,
    figOut=function(c) return c.figure.controls and c.figure.controls[3] end,figIn=function(c) return c.figure.controls and c.figure.controls[4] end,
    btnStart=function(c) return c.timerButtons.start end,btnPause=function(c) return c.timerButtons.pause end,btnResume=function(c) return c.timerButtons.resume end,
    btnStop=function(c) return c.timerButtons.stop end,mapReset=function(c) return rawget(c.mapPanel,"resetButton") end,toggle=function(c) return rawget(c,"ruleButton") end}
-- An inner part in its box: text, colour, size, button frame.
local function drawInner(card,id,e,style)
    local P,C=ns.WorkspaceParts,ns.WorkspaceChrome
    local button=BUTTONS[id] and BUTTONS[id](card)
    if button then
        button.ink=e.color and {ns.WorkspaceTheme.rgb(e.color)} or nil
        button.plain=e.bgHidden or nil
        if rawget(button,"partStyled") or button.ink or button.plain then button.partStyled=true; button:paint(false) end
        if e.bg and not e.bgHidden and button.SetBackdropColor then
            local r,g,b=ns.WorkspaceTheme.rgb(e.bg)
            button:SetBackdropColor(r,g,b,1); button.partStyled=true
        end
    end
    local pick=id=="mapName" and rawget(card,"mapPick")
    if pick then
        pick.refit=function() fitPartText(pick,C.FONT_TEXT,id,{w=e.w-8,h=e.h,native=e.attached and 12 or nil,fontSize=e.fontSize,align="CENTER"}) end
        card.mapPanel.selector.ink=e.color and {ns.WorkspaceTheme.rgb(e.color)} or nil
        setWords(pick,e.text)
    end
    for _,fs in ipairs({rawget(card,id)}) do
        if fs and not LEGACY[id] then
            e.native=e.attached and NATIVE[id] or nil
            local font=id=="clock" and C.FONT_HEAD or C.FONT_TEXT
            fs.refit=function() fitPartText(fs,font,id,e) end
            if rawget(fs,"words")~=e.text then setWords(fs,e.text) else fs.refit() end
            fs:SetJustifyH(e.align or "LEFT")
            if not button then
                if e.color then fs:SetTextColor(ns.WorkspaceTheme.rgb(e.color))
                else fs:SetTextColor(styleColor(style,id=="clock" and "accent" or "text",INK[id] or "muted")) end
            end
        end
    end
end
-- One inner part, or all of them once a figure has been created on a free surface.
function S.PlaceInner(card,id)
    local P=ns.WorkspaceParts
    if not id then
        for _,each in ipairs(P.INNER.model) do S.PlaceInner(card,each) end
        seatInner(card)
        return
    end
    local b,e=rawget(card.box,id),card.resolvedParts[id]
    if not b then return end
    if not e or e.hide then b:Hide(); return end
    placePart(b,card,e)
    -- names and values are drawn by the chart: their box only says where
    b:SetFrameLevel(P.MULTI[id] and (card:GetFrameLevel() or 1)+2 or P.level(card,card.resolvedParts.ranks or {},id))
    drawInner(card,id,e,styleOf(rawget(card,"def"),rawget(card,"item")))
end
-- R4-227/R4-230 Block 38: a folded surface shrinks to its window; with "edge":"right" it keeps its width (the
-- window is drawn at the right edge), otherwise the left edge stays and the width shrinks as well.
function S.FoldSize(card,item,band,w,h)
    local folded=ns.WorkspaceCanvas.collapsed(item)
    card:SetHeight(folded and math.max(1,h*band.h/1000) or h)
    if w then card:SetWidth(folded and band.edge~="right" and math.max(1,w*band.w/1000) or w) end
end
-- Places the elements of a card for its size w x h (default or the player's own arrangement).
local function adaptCard(card,w,h,previewItem)
    local P,C=ns.WorkspaceParts,ns.WorkspaceChrome
    local item=previewItem or rawget(card,"item")
    local def=rawget(card,"def")
    local r,own=P.resolve(item,card.kind,w,h,def)
    local hudClear=rawget(card,"hudClear")
    if hudClear~=nil then r.bgHidden=hudClear end
    -- R4-148 i: a folded surface shows only its arrow
    -- R4-227: folded to a band ("keep"), the surface draws its paper only behind the band
    local keep=def and def.canvas and ns.WorkspaceCanvas.band(def.canvas)
    card.canvasFullHeight=keep and h or nil
    card.canvasFullWidth=keep and w or nil
    if keep then S.FoldSize(card,item,keep,w,h) end
    if def and def.canvas and def.canvas.collapse and ns.WorkspaceCanvas.collapsed(item) then
        r.foldedBg=not r.bgHidden and keep~=nil or nil
        r.bgHidden=true
    end
    local shape=P.shapeOf(item,def)
    -- QA-138: a map cut has no rectangle around it; its frame and mouse area follow the outline
    if card.kind=="map" and ns.WorkspaceMapView.cutOf(item) then shape="none" end
    local style=styleOf(def,item)
    local turn=S.TurnNow(card)
    S.ClipCardContents(card,shape,w,h)
    -- P.resolve returns fresh rectangles. Never write conditional overrides into saved parts.
    local rule=item and ruleStyles[item]
    if rule and rule.parts then
        for id,change in pairs(rule.parts) do
            local rect=r[id]
            local index=tonumber(id:match("%d+$"))
            if index then rect=(id:sub(1,1)=="p" and r.pieces or id:sub(1,5)=="label" and r.labels or r.values or {})[index] end
            if rect then
                if change.color then rect.color=change.color end
                if change.hide~=nil then rect.hide=change.hide end
            end
        end
    end
    card.resolvedParts=r
    local ranks=P.ranks(r,P.ids(card.kind,r))
    r.ranks=ranks
    card.menu:Hide()
    local shown=0
    for _,id in ipairs(P.KINDS[card.kind] or P.KINDS.metric) do
        local b,e=card.box[id],r[id]
        if b then
            if P.INNER_ID[id] then S.PlaceInner(card,id)
            elseif e and (not e.hide or card.kind=="canvas" and id=="chart") then
                placePart(b,card,e,id=="chart" or id=="axis")
                -- The canvas container hosts every piece. Only its painted background moves.
                b:SetFrameLevel(card.kind=="canvas" and (card:GetFrameLevel() or 1)+1 or P.level(card,ranks,id))
                shown=shown+1
                local fs=P.TEXT[id] and card[id]
                if fs then
                    setWords(fs,e.text)
                    fitPartText(fs,id=="value" and C.FONT_HEAD or C.FONT_TEXT,id,e)
                    fs:SetJustifyH(e.align or "LEFT")
                    if e.color then fs:SetTextColor(ns.WorkspaceTheme.rgb(e.color))
                    elseif id=="value" then fs:SetTextColor(styleColor(style,"accent","accent"))
                    else fs:SetTextColor(styleColor(style,"text",id=="title" and "text" or "muted")) end
                    local fitted=S.FitTextRect(card,id,e)
                    if fitted~=e then placePart(b,card,fitted); b:SetFrameLevel(P.level(card,ranks,id)) end
                end
                if id=="axis" then
                    for _,label in ipairs({card.top,card.first,card.last}) do
                        label.partSized=true
                        label:SetTextColor(styleColor(style,"text","muted"))
                        if label.SetFont then label:SetFont(C.FONT_TEXT,P.fontSize("axis",e.h),"") end
                    end
                end
            else b:Hide() end
        end
    end
    for i=1,math.max(#r.labels,#card.labels) do
        local e=r.labels[i]
        if e and not e.hide then
            local l=textPart(card,card.labels,i,"body","text")
            placePart(l,card,e)
            l:SetFrameLevel(P.level(card,ranks,i))
            local tex=rawget(l,"partIcon")
            if e.icon then
                l.text:Hide()
                if not tex then
                    tex=l:CreateTexture(nil,"ARTWORK")
                    tex:SetPoint("CENTER",l,"CENTER")
                    l.partIcon=tex
                end
                local side=math.max(1,math.min(e.w,e.h))
                tex:SetSize(side,side)
                S.SetPartIcon(tex,e.icon)
                if e.color then S.TintIcon(tex,e.icon,ns.WorkspaceTheme.rgb(e.color)) else S.TintIcon(tex,e.icon) end
                if tex.SetRotation then tex:SetRotation(math.rad(e.rot or 0)) end
                tex:Show()
            else
                if tex then tex:Hide() end
                l.text:SetText(e.text or "")
                l.text:Show()
                fitPartText(l.text,C.FONT_TEXT,"label",e)
                l.text:SetJustifyH(e.align or "CENTER")
                if e.color then l.text:SetTextColor(ns.WorkspaceTheme.rgb(e.color)) else l.text:SetTextColor(styleColor(style,"text","text")) end
                local fitted=S.FitTextRect(card,i,e)
                if fitted~=e then placePart(l,card,fitted); l:SetFrameLevel(P.level(card,ranks,i)) end
            end
            S.LabelMouse(card,l,i,not e.icon)
            l:Show()
        elseif card.labels[i] then card.labels[i]:Hide() end
    end
    for i=1,math.max(#r.values,#card.extraValues) do
        local e=r.values[i]
        if e and not e.hide then
            local l=textPart(card,card.extraValues,i,"value","accent")
            setWords(ownText(l.text),e.text)
            placePart(l,card,e)
            l:SetFrameLevel(P.level(card,ranks,"v"..i))
            fitPartText(l.text,C.FONT_HEAD,"value",e)
            l.text:SetJustifyH(e.align)
            if e.color then l.text:SetTextColor(ns.WorkspaceTheme.rgb(e.color))
            else l.text:SetTextColor(styleColor(style,"accent","accent")) end
            local fitted=S.FitTextRect(card,"v"..i,e)
            if fitted~=e then placePart(l,card,fitted); l:SetFrameLevel(P.level(card,ranks,"v"..i)) end
        elseif card.extraValues[i] then card.extraValues[i]:Hide() end
    end
    for i=1,math.max(#r.arrows,#card.arrows) do
        if r.arrows[i] then drawCardArrow(card,i,r.arrows[i])
        elseif card.arrows[i] then for _,line in ipairs(card.arrows[i]) do line:Hide() end end
    end
    if card.kind=="canvas" then
        for _,id in ipairs({"title","meta","period","viewType","caption"}) do card.box[id]:Hide() end
    end
    card.bare=card.kind=="metric" and shown==1 and r.value and not r.value.hide and #r.labels==0 and #r.values==0 and #r.arrows==0 or false
    card.own=own
    local upright=turn==0 and {shape=item and item.shape,contour=item and item.contour,turn=0} or item
    local points=P.outline(upright,def,style,w,h)
    applyShape(card,shape,w,h,r.bgHidden,points)
    -- the outline of a map cut is known once its map is drawn (SetCutOutline)
    local cut=card.kind=="map" and ns.WorkspaceMapView.cutOf(item)
    if cut then
        if rawget(card,"cutPx") then S.SetCardOutline(card,S.OutlineFor(card,w,h),w,h) end
    else
        card.cutPx=nil
        S.SetCardOutline(card,not r.bgHidden and points or nil,w,h)
    end
    if r.chart then card.chartW,card.chartH=r.chart.w,r.chart.h end
    seatInner(card)
    if previewItem and card.kind=="canvas" and rawget(card,"canvasView") and r.chart then
        card.canvasView:layout(r,r.chart.w,r.chart.h)
    end
end
function S.AdaptCard(card,w,h,previewItem)
    -- place() also positions notes and the drop preview, which are no cards
    if ns.WorkspaceParts and rawget(card,"box") then drawn(card,adaptCard,w,h,previewItem) end
end

local SELECT_SKIP={day=true,week=true,month=true,hour=true,minute=true,weekday=true,session=true,dayhour=true}
local fillCardBody
-- Paket 6 (E23, E24, U08): after the values, the rules (colours, transparency, symbol, caption) and the
-- visibility condition. In the HUD a hidden component disappears; on a workspace it stays faint so it can be edited.
local function selfValue(r,card)
    if r.kind=="timer" and ns.WorkspaceIntervals and r.def then
        local cur=ns.WorkspaceIntervals.current(r.def.id)
        return cur and (ns.WorkspaceIntervals.measure(cur)) or nil
    end
    if type(r.value)=="number" then return r.value end
    local first=type(r.rows)=="table" and r.rows[1]
    return first and type(first.value)=="number" and first.value or nil
end
-- QA-128: a HUD display waiting for its condition is neither computed nor drawn. "Try" and "Locate" show it for a
-- moment anyway (S.PreviewHUD).
local previews=setmetatable({},{__mode="k"})
function S.PreviewHUD(entry,seconds)
    previews[entry]=ns.WorkspaceTriggers.now()+(seconds or 10)
    S.RefreshHUD()
end
local function previewing(entry) return previews[entry]~=nil and ns.WorkspaceTriggers.now()<previews[entry] end
local function hudWaiting(card,ws)
    local def=rawget(card,"def")
    local Cn=ns.WorkspaceConditions
    if not rawget(card,"projection") or type(def)~="table" or def.visible==nil or Cn.needsSelf(def.visible) or previewing(ws) then return false end
    local _,linked=S.hudLink(ws)
    if Cn.eval(def.visible,{defs=def.defs,range=ws.range,scope=ws.scope,workspace=linked or ws,def=def}) then
        if rawget(card,"condHidden") then card.condHidden=nil; if not ws.hidden then card:Show() end end
        return false
    end
    card.condHidden=true
    card:Hide()
    return true
end
-- R4-230d: what a condition needs of an element that is not on the screen
function S.ruleContext(item,ws,def,needsSelf)
    if needsSelf and def.view~="map" and def.view~="heatmap" and def.view~="timeline" then
        local r=S.evaluateItem(item,ws,def)
        return {self=selfValue(r,{}),range=r.range,scope=r.scope}
    end
    local actor,_,loose=workspaceActor(ws,item,def)
    local scope=S.filterScope(ws,item,def)
    if actor then scope=scope or {}; scope.actor,scope.loose=actor,loose or nil end
    return {range=ns.WorkspaceSpec.itemRange(item) or def.range or rangeOf(ws),scope=scope}
end
local function applyConditions(card,ws,r)
    local Cn=ns.WorkspaceConditions
    local def=r and r.def
    if not (Cn and def) or r.missing then return end
    local item=card.item
    if not Cn.live(def) and not rawget(card,"ruleButton") and not rawget(card,"ruleSig") and not rawget(card,"condHidden") then return end
    local owner=ws
    if ws and ws.link and S.hudLink then
        local _,linked=S.hudLink(ws)
        owner=linked or ws
    end
    local ctx={self=selfValue(r,card),defs=def.defs,range=r.range,scope=r.scope,workspace=owner,def=def}
    local toggle=def.interaction and def.interaction.toggle
    local button=rawget(card,"ruleButton")
    if toggle and not rawget(card,"projection") then
        if not button then
            button=ns.Theme.CreateButton(card,"",86,21,"default",function()
                local b=rawget(card,"ruleButton")
                Cn.choose(b.owner,b.variable,true)
                S.RefreshBehavior()
            end)
            card.ruleButton=button
            if rawget(card.box,"toggle") then
                button:SetParent(card.box.toggle); button:SetAllPoints(card.box.toggle)
                card.toggle=ownText(button.label)
                local e=card.resolvedParts and card.resolvedParts.toggle
                if e and not e.hide then drawInner(card,"toggle",e,styleOf(def,item)) end
            else button:SetPoint("TOPRIGHT",-8,-28) end
        end
        button.owner,button.variable=owner,toggle
        button:SetLabel((Cn.get(owner,toggle) and "− " or "+ ")..toggle)
        button:Show()
    elseif button then button:Hide() end
    local style,sig={},""
    if def.rules then style,sig=Cn.apply(def.rules,ctx) end
    ruleStyles[item]=next(style) and style or nil
    if rawget(card,"ruleDef")~=def or sig~=(rawget(card,"ruleSig") or "") then
        -- R4-230 Block 40: a warning that just started may sound once (not on the first look and not after an edit)
        -- R4-230 Block 41: ... and does what it says when it starts (an own entry, a value, a stopwatch)
        if def.rules and not rawget(card,"projectionPreview") then
            local Watch=ns.WorkspaceWatch
            Watch.run(Watch.started(def,rawget(card,"ruleDef")==def and (rawget(card,"ruleSig") or "") or nil,sig),owner,def,ctx)
        end
        card.ruleDef=def
        card.ruleSig=sig
        local a=rawget(card,"anchor")
        local w,h=a and a.w or card:GetWidth(),a and a.h or rawget(card,"canvasFullHeight") or card:GetHeight()
        if type(w)=="number" and type(h)=="number" and w>0 and h>0 then S.AdaptCard(card,w,h) end
    end
    local hidden=def.visible~=nil and not Cn.eval(def.visible,ctx) or style.hide==true
    if hidden and rawget(card,"projection") and previewing(ws) then hidden=false end
    card.condHidden=hidden or nil
    local alpha=(style.alpha or 100)/100
    card.ruleAlpha=alpha
    if rawget(card,"projection") then
        alpha=alpha*math.max(0.2,math.min(1,tonumber(ws.opacity) or 1))
        if hidden or (type(ws)=="table" and ws.hidden) then card:Hide() else card:Show() end
    elseif hidden then alpha=math.min(alpha,0.25) end
    card:SetAlpha(alpha)
    -- R4-296: a warning that blinks: a pulsing frame in the colour of the warning
    if style.blink or rawget(card,"pulse") then
        local hex=style.border or style.background or "#e0453a"
        ns.Theme.SetPulse(card,style.blink and not hidden or false,{tonumber(hex:sub(2,3),16)/255,tonumber(hex:sub(4,5),16)/255,tonumber(hex:sub(6,7),16)/255})
    end
    local icon=rawget(card,"ruleIcon")
    if style.icon then
        if not icon then
            icon=card:CreateTexture(nil,"OVERLAY")
            icon:SetSize(16,16); icon:SetPoint("TOPLEFT",4,-4)
            card.ruleIcon=icon
        end
        if S.SetPartIcon then S.SetPartIcon(icon,style.icon) end
        icon:Show()
    elseif icon then icon:Hide() end
    if style.caption and card.caption then card.caption:SetText(style.caption) end
    -- R4-230 Block 40: a free surface has no caption line; its warning text shows as a band along the bottom
    local band=rawget(card,"ruleBand")
    if style.caption and def.view=="canvas" then
        if not band then
            band=CreateFrame("Frame",nil,card)
            band:SetFrameLevel(card:GetFrameLevel()+40)
            band.bg=band:CreateTexture(nil,"BACKGROUND"); band.bg:SetAllPoints(); band.bg:SetColorTexture(0.45,0.08,0.06,0.88)
            band.text=band:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
            band.text:SetPoint("LEFT",22,0); band.text:SetPoint("RIGHT",-4,0); band.text:SetJustifyH("LEFT")
            band.icon=band:CreateTexture(nil,"OVERLAY"); band.icon:SetSize(14,14); band.icon:SetPoint("LEFT",4,0)
            card.ruleBand=band
        end
        band:ClearAllPoints(); band:SetPoint("BOTTOMLEFT",1,1); band:SetPoint("BOTTOMRIGHT",-1,1); band:SetHeight(18)
        band.text:SetText(style.caption)
        if S.SetPartIcon then S.SetPartIcon(band.icon,style.icon or "triangle") end
        band:Show()
    elseif band then band:Hide() end
end
local function fillUpright(card,ws)
    fillCardBody(card,ws)
    local r=rawget(card,"lastResult")
    -- QA-030: combat log values say how far the log reaches instead of showing a bare dash
    if r and r.log and r.status~="indexing" and card.caption then
        if not r.log.covered then card.historyNotice:Show() end
        if not r.log.covered or r.status=="ok" and defCaption(r.def)=="" then
            local reason=LOG_MESSAGES[r.log.reason]
            local newest=r.log.dataNewest or r.log.newest
            card.caption:SetText(reason and T(reason) or r.log.combat and T("C_LOG_COMBAT") or r.log.big and T("C_LOG_BIG",ns.Locale.bytes(r.log.big.bytes)) or newest and T("C_LOG_UNTIL",(date or os.date)(lang()=="en" and "%m/%d %H:%M" or "%d.%m. %H:%M",newest)) or T("C_LOG_NONE"))
        end
    end
    applyConditions(card,ws,r)
    if rawget(card,"first") then ns.WorkspaceRoom.axis(card) end
end
local function fillCard(card,ws)
    if hudWaiting(card,ws) then return end
    local before=showing
    showing=S.StyleOf(rawget(card,"def"),rawget(card,"item"))
    drawn(card,fillUpright,ws)
    showing=before
end
S.FillCard=fillCard
-- R4-64, QA-073: lists and tables show what fits and scroll with the wheel; the caption names the visible part
local function scrollRows(card,ws,r,total,fit)
    if rawget(card,"wheelItem")~=card.item then card.wheelItem,card.wheelRows=card.item,{} end
    local offset=ns.WorkspaceChrome.scroll(card.box.chart,card.wheelRows,total,fit,function() fillCard(card,ws) end)
    r.window=total>fit and fit>0 and T("ROWS_WINDOW",offset+1,math.min(total,offset+fit),total) or nil
    return offset
end
-- R4-197: the columns of a table share its width. Usual places as long as everything fits; otherwise every column gets
-- what it needs, then the share, the count and at last the names give way.
function S.FitTable(card,rows,offset,shown,cw,unit,full,columns)
    local Room=ns.WorkspaceRoom
    local parts=card.resolvedParts or {}
    local HEAD={key="headKey",value="headValue",n="headCount",share="headShare"}
    local need,cell={},{}
    local function measure(key)
        local most=0
        for n=1,shown do most=math.max(most,Room.width(card.trows[n][key])) end
        local e,h=parts[columns[key]],parts[HEAD[key]]
        cell[key]=e and (e.own or e.hide) and 0 or most
        need[key]=math.max(cell[key],h and (h.own or h.hide) and 0 or Room.width(card.head[key]))
    end
    for key in pairs(HEAD) do measure(key) end
    local at={hidden={}}
    card.tableColumns=at
    if need.key<=cw*0.46-4 and need.value<=cw*0.24-4 and need.n<=cw*0.15-4 and need.share<=cw*0.15-4 then
        at.key=cw*0.46
        for key,c in pairs({value={0.70,0.24},n={0.85,0.15},share={1,0.15}}) do at[key]={cw*c[1],cw*c[2]-4} end
        return
    end
    local order={"value","n","share"}
    local gap=8
    local least=math.min(need.key,math.max(30,cw*0.3))
    local function rest() local w=cw; for _,key in ipairs(order) do if not at.hidden[key] and need[key]>0 then w=w-need[key]-gap end end return w end
    if rest()<least then for _,key in ipairs(order) do need[key]=cell[key]>0 and math.max(cell[key],math.min(need[key],cell[key]+12)) or need[key] end end
    if rest()<least and need.value>0 then
        for n=1,shown do card.trows[n].value:SetText(Room.short(unit,rows[n+offset].value)) end
        measure("value"); need.value=math.max(cell.value,math.min(need.value,cell.value+12))
    end
    if rest()<least then at.hidden.share=true end
    if rest()<least then at.hidden.n=true end
    if rest()<math.min(least,20) then need.value=math.min(need.value,cw); if cw-need.value-gap<14 then at.hidden.key=true end end
    local x=cw
    for i=#order,1,-1 do
        local key=order[i]
        if not at.hidden[key] then
            at[key]={x,math.max(1,need[key])}
            if need[key]>0 then x=x-need[key]-gap end
        end
    end
    at.key=x
end
-- R4-260: the headings of a table as buttons. One click: largest first or from A, second click: the other way round,
-- third click: the usual order again.
function S.SortHeads(card,ws,on)
    card.sortHits=rawget(card,"sortHits") or {}
    for key in pairs(SORT_COLUMN) do
        local head,hit=card.head[key],rawget(card.sortHits,key)
        if not hit then
            hit=CreateFrame("Button",nil,card.box.chart)
            hit.glow=hit:CreateTexture(nil,"BACKGROUND"); hit.glow:SetAllPoints(); hit.glow:SetColorTexture(1,1,1,0.10); hit.glow:Hide()
            hit:SetScript("OnEnter",function(self) self.glow:Show() end)
            hit:SetScript("OnLeave",function(self) self.glow:Hide() end)
            if hit.RegisterForClicks then hit:RegisterForClicks("LeftButtonUp","RightButtonUp") end
            hit:SetScript("OnClick",function(_,button)
                if button=="RightButton" then if S.OpenItemMenu then S.OpenItemMenu(card) end return end
                S.SortTable(card,key)
            end)
            ns.Theme.SetTip(hit,function() return T("SORT_TIP") end,"ANCHOR_TOP")
            card.sortHits[key]=hit
        end
        hit:ClearAllPoints()
        hit:SetPoint("TOPLEFT",head,"TOPLEFT",-2,2); hit:SetPoint("BOTTOMRIGHT",head,"BOTTOMRIGHT",2,-2)
        hit:SetShown(on and head:IsShown() and (head:GetText() or "")~="")
    end
end
function S.SortTable(card,key)
    local item=card.item
    local old=type(item.sortBy)=="table" and item.sortBy or {}
    local by,desc=ns.WorkspaceCanvas.nextSort(old.by,old.desc,key,key=="key")
    item.sortBy=by and {by=by,desc=desc or nil} or nil
    if rawget(card,"wheelRows") then card.wheelRows.offset=0 end
    S.RefreshBehavior()
end
function S.ShowTableColumns(card,columns)
    local parts=card.resolvedParts or {}
    local hidden=rawget(card,"tableColumns") and card.tableColumns.hidden or {}
    local HEAD={key="headKey",value="headValue",n="headCount",share="headShare"}
    for key,id in pairs(columns) do
        local e,h=parts[id],parts[HEAD[key]]
        card.head[key]:SetShown(not (h and h.hide) and (not hidden[key] or h and h.own or false))
        for _,row in ipairs(card.trows) do row[key]:SetShown(not (e and e.hide) and (not hidden[key] or e and e.own or false)) end
    end
end
function fillCardBody(card,ws)
    local r=S.evaluateItem(card.item,ws,rawget(card,"def"),rawget(card,"lastResult"))
    card.lastResult=r
    local ui=OmniViewDB and OmniViewDB.ui
    if r.historyMissing and not card.item.hideHistoryNotice and not (ui and ui.hideHistoryNotice) then
        card.historyNotice:Show()
    else
        card.historyNotice:Hide()
    end
    if r.primaryHistoryMissing and (r.status=="archived" or r.status=="partial") then
        r.status=r.recordingOff and "partial" or "ok"
    end
    if r.missing then
        if card.kind=="metric" then card.value:SetText("–")
        elseif card.kind=="rows" then
            for _,line in ipairs(card.lines) do line.name:SetText(""); line.value:SetText(""); line.hit:Hide() end
        elseif card.kind=="bars" then
            for _,col in ipairs(card.columns) do col.key=nil; col:Hide() end
            card.top:SetText(""); card.first:SetText(""); card.last:SetText("")
        elseif card.kind=="line" or card.kind=="timeline" then
            for _,m in ipairs(card.marks) do m.key=nil; m:Hide() end
            for _,l in ipairs(rawget(card,"segs") or {}) do l:Hide() end
            card.top:SetText(""); card.first:SetText(""); card.last:SetText("")
        elseif card.kind=="table" then
            for _,row in ipairs(card.trows) do row:Hide() end
        elseif card.kind=="pie" then
            for _,l in ipairs(card.ring) do l:Hide() end
            for _,row in ipairs(card.legend) do row:Hide() end
        elseif card.kind=="map" then
            card.mapPanel:update({},card.item,0,0)
        end
        card.caption:SetText(T("WS_MISSING_HINT"))
        return
    end
    local style=styleOf(r.def,card.item)
    for i,extra in ipairs(card.extraValues) do
        local v=r.values[i]
        extra.text:SetText(v and format(v.unit,v.value,style) or "")
        local rect=card.resolvedParts and card.resolvedParts.values[i]
        if rect and not rect.hide then fitPartText(extra.text,ns.WorkspaceChrome.FONT_HEAD,"value",rect) end
    end
    if r.kind=="canvas" and rawget(card,"canvasView") then
        local Prov=ns.WorkspaceProvider
        local board=S.views and S.views.workspace
        local interactive=rawget(card,"projection") or not (board and board.editing)
        local keep=ns.WorkspaceCanvas.band(r.def.canvas)
        local full=rawget(card,"canvasFullHeight")
        if keep and full then S.FoldSize(card,card.item,keep,rawget(card,"canvasFullWidth") or card:GetWidth(),full) end
        card.canvasView:draw(r.def.canvas,{item=card.item,paper=ruleStyles[card.item],range=r.range,scope=r.scope,defs=r.def.defs,format=function(unit,value) return format(unit,value,style) end,
            editText=interactive and function(index,anchor,row) S.EditPieceInline(card,index,anchor,row) end or nil,
            pieceMenu=interactive and function(index,anchor,row) S.OpenTextMenu(card,index,anchor,row) end or nil,
            locked=rawget(card,"projection") and ws.locked==true,
            valueText=function(unit,res)
                if res.status=="indexing" then return S.IndexingText(true) end
                if res.value==nil and r.scope and r.scope.actor
                    and (res.status=="no-data" or res.status=="empty") then return T("C_CANVAS_EMPTY_CHAR") end
                return format(unit,res.value,style)
            end,
            label=function(field,key,source) return Prov.keyLabel(field,key,lang(),source) end,
            redraw=function() fillCard(card,ws) end,ws=ws,def=r.def,
            -- another component may use the control: refresh the workspace and the HUD, not only this card
            changed=function() S.RefreshBehavior(); fillCard(card,ws) end},
            rawget(card,"chartW") or (card:GetWidth() or 300),rawget(card,"chartH") or (card:GetHeight() or 200),rawget(card,"resolvedParts"))
        card.caption:SetText("")
        return
    end
    if r.kind=="model" and rawget(card,"figure") then
        card.figure:show(r.def.model,rawget(card,"item"))
        card.caption:SetText("")
        return
    end
    if r.kind=="timer" and rawget(card,"timerButtons") then
        local def=r.def
        card.timerDraw=function()
            local I=ns.WorkspaceIntervals
            if not I then return end
            local cur=I.current(def.id)
            local dur=function(v) return format("seconds",v,style) end
            if cur then
                local active,paused=I.measure(cur)
                card.timerTime:SetText(dur(active))
                local state=cur.state=="running" and T("TIMER_RUNNING") or (cur.autoPaused and T("TIMER_AUTO_PAUSED") or T("TIMER_PAUSED"))
                card.timerLine:SetText(state.." · "..T("TIMER_LINE",dur(active),dur(paused)))
            else
                card.timerTime:SetText(dur(0))
                card.timerLine:SetText(T("TIMER_IDLE"))
            end
            local b=card.timerButtons
            b.start:SetEnabled(cur==nil)
            b.pause:SetEnabled(cur~=nil and cur.state=="running")
            b.resume:SetEnabled(cur~=nil and cur.state=="paused")
            b.stop:SetEnabled(cur~=nil)
            local done=I.history(def.id)
            if done[1] then
                local active,_,total=I.measure(done[1])
                card.timerLast:SetText(T("TIMER_LAST",dur(total),dur(active),#done))
            else
                card.timerLast:SetText(T("TIMER_NONE"))
            end
        end
        card.timerDraw()
        card.caption:SetText("")
        return
    end
    if r.kind=="metric" then
        card.value:SetText(format(r.unit,r.value,style))
        local rect=card.resolvedParts and card.resolvedParts.value
        if rect and not rect.hide then fitPartText(card.value,ns.WorkspaceChrome.FONT_HEAD,"value",rect) end
        card.caption:SetText(caption(r.status,defCaption(r.def)))
        return
    end
    local group=r.def.query and r.def.query.group
    local src=r.def.query and r.def.query.source
    local Prov=ns.WorkspaceProvider
    -- R2-08: names instead of raw IDs (zone, item, creature, quest, quality, time)
    local function labelText(key)
        if r.def.labels=="cause" or (src=="money" and group=="cause") then return T("CAUSE_"..tostring(key)) end
        return Prov.keyLabel(group,key,lang(),src)
    end
    local selectable=group and not SELECT_SKIP[group] and not ns.WorkspaceQuery.linkField(group)
    local sel=type(ws)=="table" and ws.select
    local function isSelected(key)
        local link=r.def.interaction
        if link and link.send then return key~=nil and ns.WorkspaceConditions.get(ws,link.send)==key end
        if not (link and link.page) then return key~=nil and S.marked[card.item]==key end
        return selectable and type(sel)=="table" and sel.page and sel.field==group and sel.value==key end
    -- rows of loot by item can be valued per item with a right click
    local valuable=src=="loot" and (group=="item" or group=="itemID")
    local cw=rawget(card,"chartW") or (card:GetWidth() or 300)-20
    local chh=math.max(1,rawget(card,"chartH") or (card:GetHeight() or 200)-70)
    if card.kind=="map" then
        card.mapPanel.look={heat=style.heat,form=style.heatForm,tone=style.mapTone,area=r.def.mapArea}
        -- R4-253/R4-254: the menu and the time line stand around the map
        cw,chh=ns.WorkspaceMapDeck.fit(card.mapDeck,r.def,card.item,cw,chh)
        local hasArt=card.mapPanel:update(r.maps,card.item,cw,chh)
        ns.WorkspaceMapDeck.after(card.mapDeck)
        S.SetCutOutline(card)
        if r.heat then
            local heat=r.heat
            local msg=heat.pending and T("HEAT_PENDING") or (#r.maps==0 and T("HEAT_EMPTY") or T("HEAT_VALUES"))
            if not hasArt and #r.maps>0 then msg=msg.." · "..T("MAP_TILES") end
            if (heat.missingPosition or 0)>0 or (heat.missingValue or 0)>0 then
                msg=msg.." · "..T("HEAT_MISSING",ns.Locale.number(heat.missingPosition),ns.Locale.number(heat.missingValue))
            end
            if heat.limited then msg=msg.." · "..T("HEAT_LIMIT") end
            card.caption:SetText(caption(r.status=="ok" and "" or r.status,msg))
            return
        end
        if r.def.mapLayers or r.def.mapViews then
            local text=#r.maps==0 and T("MAP_LAYERS_EMPTY") or not hasArt and T("MAP_TILES") or ""
            if (r.missingPositions or 0)>0 then text=text..(text~="" and " · " or "")..T("MAP_NO_PLACE",ns.Locale.number(r.missingPositions)) end
            if r.limited then text=text..(text~="" and " · " or "")..T("MAP_TOO_MANY") end
            card.caption:SetText(caption((r.status=="ok" or r.status=="empty" and #r.maps>0) and "" or r.status,text))
            return
        end
        local live=r.def.liveMap
        local message=#r.maps==0 and T(live and "MAP_LIVE_EMPTY" or "MAP_EMPTY") or
            (not hasArt and T("MAP_TILES") or (live and live.path and live.combat and live.gold and T("MAP_LIVE_HINT") or ""))
        -- R4-30: say why a live map shows nothing instead of an empty map
        local g=r.maps[1]
        if r.lastKnown and hasArt then
            message=T("MAP_LIVE_LAST")
        elseif live and g and hasArt and r.status~="indexing" and #(g.routes or {})==0 and #(g.fights or {})==0 and #(g.coins or {})==0 then
            message=T(r.here~=r.liveMap and "MAP_LIVE_ELSEWHERE" or "MAP_LIVE_NOTHING")
        end
        card.caption:SetText(caption(r.status=="ok" and "" or r.status,message))
        return
    end
    local sankey=rawget(card,"sankey")
    if sankey then sankey:Hide() end
    local network=rawget(card,"networkPlot")
    if network then network:Hide() end
    local distribution=rawget(card,"distribution")
    if distribution then distribution:Hide() end
    if r.flows or r.boxplot or r.scatter then
        -- the frame may have shown a line chart before: its value axis does not belong here
        local lines=rawget(card,"axisLines")
        if lines then
            lines.title:Hide()
            for i=1,#lines do lines[i]:Hide(); lines.labels[i]:Hide() end
        end
    end
    if r.flows then
        for _,mark in ipairs(card.marks) do mark.key=nil; mark:Hide() end
        for _,segment in ipairs(card.segs) do segment:Hide() end
        card.first:SetText(""); card.top:SetText(""); card.last:SetText("")
        if r.def.view=="network" then drawNetwork(card,r,cw,chh)
        else drawSankey(card,r,cw,chh,style) end
        return
    end
    if r.boxplot then
        local plot,box=r.boxplot,r.boxplot.box
        for _,mark in ipairs(card.marks) do mark.key=nil; mark:Hide() end
        for _,segment in ipairs(card.segs) do segment:Hide() end
        if box then
            if not distribution then
                distribution=CreateFrame("Frame",nil,card.box.chart)
                distribution:SetAllPoints(card.box.chart)
                for i=1,7 do distribution[i]=distribution:CreateTexture(nil,i==1 and "ARTWORK" or "OVERLAY") end
                card.distribution=distribution
            end
            local function x(v) return box.max>box.min and (cw-8)*(v-box.min)/(box.max-box.min)+4 or cw/2 end
            local middle=chh/2
            local half=math.max(1,math.min(24,chh/4))
            local function place(i,left,top,width,height,key)
                local region=distribution[i]
                region:ClearAllPoints()
                region:SetPoint("TOPLEFT",distribution,"BOTTOMLEFT",left,top)
                region:SetSize(math.max(1,width),height)
                region:SetColorTexture(styleColor(style,key,key))
                region:Show()
            end
            place(1,x(box.lower),middle,x(box.upper)-x(box.lower),1,"text")
            place(2,x(box.q1),middle+half,x(box.q3)-x(box.q1),2*half,"accent")
            place(3,x(box.median),middle+half,2,2*half,"text")
            place(4,x(box.lower),middle+half/2,1,half,"text")
            place(5,x(box.upper),middle+half/2,1,half,"text")
            place(6,x(box.min)-1,middle+2,4,4,"warning")
            place(7,x(box.max)-1,middle+2,4,4,"warning")
            distribution[6]:SetShown(box.min<box.lower)
            distribution[7]:SetShown(box.max>box.upper)
            distribution:Show()
        end
        local function num(v) return ns.Locale.number(v) end
        card.top:SetText(box and T("BOX_MEDIAN",format(plot.unit,box.median)) or "")
        card.first:SetText(box and format(plot.unit,box.min) or "")
        card.last:SetText(box and format(plot.unit,box.max) or "")
        local note=r.status=="chart-limit" and T("BOX_LIMIT") or T("C_EMPTY_LIST")
        if box then
            note=box.n<plot.count and T("BOX_SAMPLE",num(box.n),num(plot.count),num(box.outliers))
                or T("BOX_NOTE",num(plot.count),num(box.outliers))
        end
        card.caption:SetText(caption(r.status=="ok" and "" or r.status,note))
        return
    end
    if r.scatter then
        local plot=r.scatter
        local points=plot.points or {}
        local axes=r.def.axes
        local function label(field)
            local _,key=ns.WorkspaceQuery.linkField(field)
            return ns.WorkspaceProvider.fieldLabel(key or field,lang())
        end
        local function value(field,unit,v)
            if field=="t" or field:match("%.t$") then return (date or os.date)("%x %H:%M",math.floor(v)) end
            return format(unit,v)
        end
        for i=#card.marks+1,#points do card.addMark(i) end
        for i,mark in ipairs(card.marks) do
            local p=points[i]
            mark.rawKey=nil
            if p then
                local x=plot.maxX>plot.minX and (p.x-plot.minX)/(plot.maxX-plot.minX) or 0.5
                local y=plot.maxY>plot.minY and (p.y-plot.minY)/(plot.maxY-plot.minY) or 0.5
                mark:ClearAllPoints()
                mark:SetPoint("BOTTOMLEFT",card.box.chart,"BOTTOMLEFT",math.max(0,cw-7)*x,math.max(0,chh-7)*y)
                mark:SetSize(7,7)
                mark.dot:ClearAllPoints(); mark.dot:SetAllPoints(mark)
                mark.dot:SetVertexColor(styleColor(style,"accent","accent"))
                mark.key=label(axes.x).."  "..value(axes.x,plot.unit.x,p.x)
                mark.label=label(axes.y).."  "..value(axes.y,plot.unit.y,p.y)
                mark:Show()
            else mark.key=nil; mark:Hide() end
        end
        for _,segment in ipairs(card.segs) do segment:Hide() end
        card.top:SetText(#points>0 and label(axes.y).."  "..value(axes.y,plot.unit.y,plot.minY).." – "..value(axes.y,plot.unit.y,plot.maxY) or "")
        card.first:SetText(#points>0 and label(axes.x).."  "..value(axes.x,plot.unit.x,plot.minX) or "")
        card.last:SetText(#points>0 and value(axes.x,plot.unit.x,plot.maxX) or "")
        local note=T("C_EMPTY_LIST")
        if #points>0 then
            local shown,total=ns.Locale.number(#points),ns.Locale.number(plot.count)
            note=#points==plot.count and T("SCATTER_PAIRS",shown) or T("SCATTER_SAMPLE",shown,total)
        end
        if (plot.missing or 0)>0 then note=note.." · "..T("SCATTER_MISSING",ns.Locale.number(plot.missing)) end
        card.caption:SetText(caption(r.status=="ok" and "" or r.status,note))
        return
    end
    if card.kind=="timeline" then
        local ev=r.events or {}
        local stamp=date or os.date
        local t0=ev[1] and ev[1].t or r.from or 0
        for i=#card.marks+1,#ev do card.addMark(i) end
        if r.page==1 and not r.zoom and r.from and r.from>0 then t0=math.min(t0,r.from) end
        local t1=math.max(r.to or 0,ev[#ev] and ev[#ev].t or 0,t0+1)
        if (r.zoom or r.page>1) and ev[1] then t1=math.max(t0+1,ev[#ev].t+1) end
        local span=t1-t0
        for i,m in ipairs(card.marks) do
            local e=ev[i]
            if e then
                local x=(e.t+(e.subsecond or 0)-t0)/span*cw
                m:ClearAllPoints()
                m:SetSize(7,chh)
                m:SetPoint("BOTTOMLEFT",card.box.chart,"BOTTOMLEFT",math.max(0,math.min(cw-7,x-3)),0)
                m.dot:ClearAllPoints(); m.dot:SetSize(2,math.max(4,chh*0.6)); m.dot:SetPoint("CENTER")
                m.dot:SetVertexColor(styleColor(style,isSelected(e.label) and "text" or "accent"))
                m.key=e.stamp or stamp("%d.%m. %H:%M:%S",e.t)
                m.label=(e.label~=nil and labelText(e.label) or "")..(e.value~=nil and " · "..format(r.unit,e.value) or "")
                m.rawKey=selectable and e.label or nil
                m:Show()
            else m.key=nil; m:Hide() end
        end
        card.top:SetText(T("TL_COUNT",#ev).." · "..r.page)
        card.first:SetText(#ev>0 and stamp("%d.%m. %H:%M",t0) or "")
        card.last:SetText(#ev>0 and stamp("%d.%m. %H:%M",t1) or "")
        card.caption:SetText(#ev==0 and caption(r.status,T("C_EMPTY_LIST")) or caption(r.status=="ok" and "" or r.status,defCaption(r.def)))
        return
    end
    local rows,max=r.rows,0
    for _,row in ipairs(rows) do if type(row.value)=="number" and math.abs(row.value)>max then max=math.abs(row.value) end end
    local function keyText(row) return row.label or labelText(row.key) end
    if card.kind=="line" then
        local interval=S.SeriesInterval(r.def.query)
        local pts=S.SeriesPoints(rows,r.seriesMode,interval,interval and 180 or POINTS)
        local n=#pts
        local lo,hi=0,0
        for _,p in ipairs(pts) do if type(p.value)=="number" then lo=math.min(lo,p.value); hi=math.max(hi,p.value) end end
        local range=hi-lo
        if range<=0 then range=1 end
        local area=plotArea(card,r,cw,chh,lo,hi)
        local cw,chh=area.w,area.h
        local pad=math.min(cw/2,chh/2,math.max(5,(style.lineWidth or 2)/2))
        local left,right=pts[1] and pts[1].at,pts[n] and pts[n].at
        local timed=left and right and right>left
        for i,p in ipairs(pts) do
            local frac=timed and p.at and (p.at-left)/(right-left) or (n>1 and (i-1)/(n-1) or 0.5)
            p.x=area.x+pad+math.max(0,cw-2*pad)*math.max(0,math.min(1,frac))
            if type(p.value)=="number" then p.y=pad+math.max(0,chh-2*pad)*(p.value-lo)/range end
        end
        for i=#card.marks+1,n do card.addMark(i) end
        for i=#card.segs+1,n-1 do card.segs[i]=card.box.chart:CreateLine(nil,"ARTWORK") end
        for i,m in ipairs(card.marks) do
            local pt=pts[i]
            if pt and pt.y then
                m:ClearAllPoints(); m:SetSize(9,9)
                m:SetPoint("CENTER",card.box.chart,"BOTTOMLEFT",pt.x,pt.y)
                m.dot:ClearAllPoints(); m.dot:SetSize(4,4); m.dot:SetPoint("CENTER")
                m.dot:SetVertexColor(styleColor(style,"accent","accent"))
                m.key,m.label,m.rawKey=keyText(rows[i]),format(r.unit,pt.value),selectable and rows[i].key or nil
                m:Show()
            else m.key=nil; m:Hide() end
        end
        for i,l in ipairs(card.segs) do
            local a,b=pts[i],pts[i+1]
            if a and b and a.y and b.y and (not timed or r.seriesMode=="raw" or not (a.at and b.at) or b.at-a.at<=interval*1.5) then
                l:SetStartPoint("BOTTOMLEFT",card.box.chart,a.x,a.y)
                l:SetEndPoint("BOTTOMLEFT",card.box.chart,b.x,b.y)
                l:SetThickness(style.lineWidth or 2); l:SetColorTexture(styleColor(style,"accent","accent"))
                l:Show()
            else l:Hide() end
        end
        card.top:SetText(not area.full and n>0 and T("AXIS_MAX",format(r.unit,hi)) or "")
        card.first:SetText(rows[1] and (timed and (date or os.date)(interval>=86400 and "%d.%m." or "%d.%m. %H:%M",math.floor(left)) or keyText(rows[1])) or "")
        card.last:SetText(n>1 and (timed and (date or os.date)(interval>=86400 and "%d.%m." or "%d.%m. %H:%M",math.floor(right)) or keyText(rows[n])) or "")
        if timed and area.full and cw>=245 then
            card.top:SetText((date or os.date)(interval>=86400 and "%d.%m." or "%d.%m. %H:%M",math.floor((left+right)/2)))
        end
        local note=r.older and T("LINE_RAW_LIMIT",n) or r.seriesMode=="smooth" and T("LINE_SMOOTH") or rowsNote(r)
        card.caption:SetText(#rows==0 and caption(r.status,T("C_EMPTY_LIST")) or caption(r.status=="ok" and "" or r.status,note))
        return
    end
    if card.kind=="pie" then
        local total,other,slices=0,0,{}
        local positive={}
        for _,row in ipairs(rows) do if type(row.value)=="number" and row.value>0 then positive[#positive+1]=row; total=total+row.value end end
        for i,row in ipairs(positive) do
            if i<PIE_ROWS or #positive==PIE_ROWS then slices[#slices+1]={row=row,value=row.value}
            else other=other+row.value end
        end
        if other>0 then slices[#slices+1]={other=true,value=other} end
        local size=math.max(10,math.min(chh,cw*0.45))
        local radius=size/2
        local thick=math.max(3,radius*0.42)
        local rad=radius-thick/2
        local cx,cy=radius,chh/2
        local parts=card.resolvedParts or {}
        local ringPart,namePart,valuePart=parts.pieRing,parts.pieNames,parts.pieValues
        -- R4-197: no room for a legend beside the ring: the ring takes the place, the names appear on pointing
        local placed=ringPart and (ringPart.own or ringPart.hide) or namePart and namePart.own or valuePart and valuePart.own
        local bare=not placed and cw-size-12<44
        if bare then size=math.max(10,math.min(chh,cw)); radius=size/2; thick=math.max(3,radius*0.42); rad=radius-thick/2; cx,cy=cw/2,chh/2 end
        if ringPart and ringPart.own and parts.chart then
            size=math.max(10,math.min(ringPart.w,ringPart.h)); radius=size/2; thick=math.max(3,radius*0.42); rad=radius-thick/2
            cx,cy=ringPart.x-parts.chart.x+ringPart.w/2,parts.chart.y+parts.chart.h-ringPart.y-ringPart.h/2
        end
        local n=0
        if total>0 and not (ringPart and ringPart.hide) then
            local angle=0
            local full=2*math.pi
            for si,s in ipairs(slices) do
                local span=s.value/total*full
                local gap=#slices>1 and math.min(span*0.3,math.max(0.012,1.5/math.max(1,radius))) or 0
                local red,green,blue=pieColor(si,s.other,style)
                n=ns.Shapes.slice(card.box.chart,card.ring,n,cx,cy,radius,angle+gap/2,angle+span-gap/2+(#slices==1 and 0.05 or 0),red,green,blue)
                angle=angle+span
            end
        end
        for i=n+1,#card.ring do card.ring[i]:Hide() end
        local pitch=math.max(16,(namePart and namePart.fontSize or 0)+4,(valuePart and valuePart.fontSize or 0)+4)
        local left=ringPart and ringPart.hide and not (namePart and namePart.own) and 0 or math.max(10,math.min(chh,cw*0.45))+12
        local moved=namePart and valuePart and (namePart.own or valuePart.own)
        local fit=math.max(0,math.floor(chh/pitch))
        for i,row in ipairs(card.legend) do
            local s=not bare and i<=fit and slices[i] or nil
            if s then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT",card.box.chart,"TOPLEFT",left,-(i-1)*pitch)
                row:SetSize(math.max(10,cw-left),pitch)
                row.swatch:SetVertexColor(pieColor(i,s.other,style))
                local data=s.row
                row.name:SetText(s.other and T("PIE_OTHER") or keyText(data))
                row.name:SetTextColor(styleColor(style,data and isSelected(data.key) and "accent" or "text"))
                row.value:SetTextColor(styleColor(style,"text","text"))
                row.value:SetText(format(r.unit,s.value).." · "..string.format("%d %%",math.floor(s.value/total*100+0.5)))
                row.name:ClearAllPoints(); row.value:ClearAllPoints(); row.swatch:ClearAllPoints()
                if moved then
                    local a,b=card.box.pieNames,card.box.pieValues
                    local y=-(i-1)*pitch-pitch/2
                    row.swatch:SetPoint("LEFT",a,"TOPLEFT",0,y)
                    row.name:SetPoint("LEFT",a,"TOPLEFT",12,y); row.name:SetPoint("RIGHT",a,"TOPRIGHT",0,y)
                    row.value:SetPoint("LEFT",b,"TOPLEFT",0,y); row.value:SetPoint("RIGHT",b,"TOPRIGHT",0,y)
                else
                    row.swatch:SetPoint("LEFT",0,0); row.value:SetPoint("RIGHT",0,0)
                    row.name:SetPoint("LEFT",12,0)
                    if valuePart and valuePart.hide then row.name:SetPoint("RIGHT",0,0) else row.name:SetPoint("RIGHT",row.value,"LEFT",-6,0) end
                end
                S.PartInk(card,"pieNames",row.name,"small"); S.PartInk(card,"pieValues",row.value,"small")
                row.swatch:SetShown(not (namePart and namePart.hide and valuePart and valuePart.hide))
                row.rawKey=data and selectable and data.key or nil
                row.itemKey=data and valuable and data.key or nil
                row:Show()
            else row.rawKey=nil; row.itemKey=nil; row:Hide() end
        end
        if not moved and not bare then
            local Room=ns.WorkspaceRoom
            local shown=math.min(fit,#slices)
            local room=cw-left-12
            local function write(mode)
                local most=0
                for i=1,shown do
                    local s,fs=slices[i],card.legend[i].value
                    local share=string.format("%d %%",math.floor(s.value/total*100+0.5))
                    fs:SetText(mode==3 and share or (mode==2 and Room.short or format)(r.unit,s.value).." · "..share)
                    most=math.max(most,Room.width(fs))
                end
                return most
            end
            local need=valuePart and valuePart.hide and 0 or write(1)
            for mode=2,3 do if need>room*0.6 then need=write(mode) end end
            local valueW=math.min(room,need>0 and need+1 or 0)
            for i=1,shown do
                local row=card.legend[i]
                row.value:SetWidth(valueW); row.value:SetWordWrap(false)
                row.name:SetShown(room-valueW-6>=14 and not (namePart and namePart.hide))
            end
        else for _,row in ipairs(card.legend) do row.value:SetWidth(0) end end
        card.caption:SetText(#slices==0 and caption(r.status,T("C_EMPTY_LIST")) or caption(r.status=="ok" and "" or r.status,rowsNote(r)))
        return
    end
    if card.kind=="table" then
        -- R4-260: a click on a heading sorts what is shown; the choice belongs to the placed element
        local by=type(card.item.sortBy)=="table" and SORT_COLUMN[card.item.sortBy.by] and card.item.sortBy or nil
        if by then
            local column={show=by.by=="key" and "key" or by.by=="n" and "cell" or "value"}
            local shares=by.by=="share"
            local list={}
            for i,row in ipairs(rows) do list[i]=column.show=="cell" and {row=row,cells={row.n}} or {row=row,key=row.key,value=shares and type(row.value)=="number" and math.abs(row.value) or row.value} end
            list=ns.WorkspaceCanvas.sortedRows(list,column,1,by.desc==true,by.by=="key" and function(key,e) return ns.WorkspaceCanvas.sortWord(group,key,keyText(e.row)) end or nil)
            rows={}
            for i,e in ipairs(list) do rows[i]=e.row end
        end
        local total=0
        for _,row in ipairs(rows) do if type(row.value)=="number" then total=total+math.abs(row.value) end end
        local parts=card.resolvedParts or {}
        local letters=0
        for _,id in ipairs({"colKey","colValue","colCount","colShare","headKey","headValue","headCount","headShare"}) do letters=math.max(letters,parts[id] and not parts[id].own and parts[id].fontSize or 0) end
        local pitch=math.max(16,letters+4)
        local fit=math.max(0,math.floor(chh/pitch)-1)
        local offset=scrollRows(card,ws,r,#rows,fit)
        if #rows>fit then cw=cw-6 end
        for n=#card.trows+1,math.min(fit,#rows) do card.addRow(n) end
        -- R2-08: headers say what the columns are (field of the group, measured field, record noun)
        local m=r.def.query.measure or {}
        local valueHead
        if m.agg==nil or m.agg=="count" then valueHead=Prov.recordNoun(src,lang())
        else
            local base=Prov.fieldLabel(m.field,lang())
            valueHead=m.agg=="sum" and base or T("AGG_"..m.agg,base)
        end
        card.head.key:SetText(group and Prov.fieldLabel(group,lang()) or T("TBL_KEY"))
        card.head.value:SetText(valueHead)
        card.head.n:SetText(Prov.recordNoun(src,lang()))
        if by then card.head[by.by]:SetText((card.head[by.by]:GetText() or "")..(by.desc and " ↓" or " ↑")) end
        local function place(o,parent,y)
            local at=rawget(card,"tableColumns")
            o.key:ClearAllPoints(); o.key:SetPoint("TOPLEFT",parent,"TOPLEFT",0,y); o.key:SetWidth(at and math.max(1,at.key) or math.max(10,cw*0.46))
            for _,c in ipairs({{"value",0.70},{"n",0.85},{"share",1}}) do
                local fs=o[c[1]]
                fs:ClearAllPoints(); fs:SetPoint("TOPRIGHT",parent,"TOPLEFT",at and at[c[1]] and at[c[1]][1] or cw*c[2],y)
                fs:SetWidth(at and at[c[1]] and at[c[1]][2] or 0)
            end
        end
        -- R4-190: each column and each heading can have a place of its own
        local COLUMNS={key="colKey",value="colValue",n="colCount",share="colShare"}
        local usual=place
        card.placeHead=function()
            local kept={}
            for id,key in pairs(HEAD_PARTS) do kept[key]=parts[id] and parts[id].own end
            local dummy=setmetatable({},{__index=function(_,key) return kept[key] and SILENT or card.head[key] end})
            usual(dummy,card.box.chart,0)
        end
        card.tableColumns=nil
        card.placeHead()
        seatInner(card)
        local placeRow=place
        place=function(o,parent,y,n)
            placeRow(o,parent,y)
            for key,id in pairs(COLUMNS) do
                local e=parts[id]
                if e and e.own then
                    local b=card.box[id]
                    o[key]:ClearAllPoints()
                    o[key]:SetWidth(0)
                    o[key]:SetPoint("TOPLEFT",b,"TOPLEFT",0,-(n-1)*pitch); o[key]:SetPoint("RIGHT",b,"RIGHT",0,0)
                end
            end
        end
        for n,row in ipairs(card.trows) do
            local data=n<=fit and rows[n+offset] or nil
            if data then
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT",card.box.chart,"TOPLEFT",0,-n*pitch)
                row:SetSize(cw,pitch)
                place(row,row,0,n)
                row.key:SetText(keyText(data))
                row.key:SetTextColor(styleColor(style,isSelected(data.key) and "accent" or "text"))
                row.value:SetTextColor(styleColor(style,"text","text"))
                row.value:SetText(format(r.unit,data.value))
                row.n:SetText(data.n and tostring(data.n) or "")
                row.share:SetText(total>0 and type(data.value)=="number" and string.format("%d %%",math.floor(math.abs(data.value)/total*100+0.5)) or "")
                for key,id in pairs(COLUMNS) do S.PartInk(card,id,row[key],"small") end
                S.RowLine(row,style.grid)
                row.rawKey=selectable and data.key or nil
                row.itemKey=valuable and data.key or nil
                row:Show()
            else row.rawKey=nil; row:Hide() end
        end
        S.FitTable(card,rows,offset,math.min(fit,#rows),cw,r.unit,function(v) return format(r.unit,v,style) end,COLUMNS)
        card.placeHead()
        seatInner(card)
        for n,row in ipairs(card.trows) do if n<=fit and rows[n+offset] then place(row,row,0,n) end end
        S.ShowTableColumns(card,COLUMNS)
        S.SortHeads(card,ws,#rows>1)
        card.caption:SetText(#rows==0 and caption(r.status,T("C_EMPTY_LIST")) or caption(r.status=="ok" and "" or r.status,rowsNote(r)))
        return
    end
    if card.kind=="bars" then
        local n=math.min(#rows,BARS)
        local w=rawget(card,"chartW") or (card:GetWidth() or 300)-20
        local h=math.max(1,rawget(card,"chartH") or (card:GetHeight() or 200)-70)
        local tags=style.valueLabels
        local tagged=card.resolvedParts and card.resolvedParts.barValues
        local above=tags~=false and not (tagged and tagged.hide) and (tagged and tagged.fontSize or 11)+2 or 0
        local area=plotArea(card,r,w,h,0,max,above)
        if not area.full and h-above<=14 then tags=false end
        w,h=area.w,area.h
        -- R2-10: bars keep a sensible width; few bars do not stretch over the whole card
        local gap=n>0 and math.max(math.min(6,w/(n*4)),1) or 0
        if r.histogram then gap=0 elseif style.barGap then gap=style.barGap end
        local cw=n>0 and math.max(1,math.min((w-(n-1)*gap)/n,r.histogram and w or (style.barWidth or 48))) or 0
        local tagList={}
        for i,col in ipairs(card.columns) do
            local row=rows[i]
            if row and i<=n and type(row.value)=="number" and max>0 then
                col:ClearAllPoints()
                col:SetPoint("BOTTOMLEFT",card.box.chart,"BOTTOMLEFT",area.x+(i-1)*(cw+gap),0)
                col:SetSize(cw,h)
                col.fill:SetShown(not r.histogram or row.value>0)
                col.fill:SetHeight(math.max(1,h*math.abs(row.value)/max))
                col.key,col.label=keyText(row),format(r.unit,row.value)
                col.tag:SetTextColor(styleColor(style,"text","text"))
                S.PartInk(card,"barValues",col.tag,"meta")
                if tags~=false and (cw>=18 or (tags and cw>=10)) and not (tagged and tagged.hide) then
                    tagList[#tagList+1]={fs=col.tag,bar=col.fill,x=area.x+(i-1)*(cw+gap)+cw/2,w=cw,top=math.max(1,h*math.abs(row.value)/max),value=row.value,full=format(r.unit,row.value)}
                else col.tag:SetText("") end
                col.rawKey=selectable and row.key or nil
                if isSelected(row.key) then col.fill:SetColorTexture(ns.Theme.Color("text"))
                else col.fill:SetColorTexture(barColor(style,i)) end
                col:Show()
            else col.key=nil; col:Hide() end
        end
        ns.WorkspaceRoom.tags(tagList,area.x,area.x+w,r.unit)
        card.top:SetText(area.full and (n>=5 and w>=240 and keyText(rows[math.floor((n+1)/2)]) or "") or n>0 and max>0 and T("AXIS_MAX",format(r.unit,max)) or "")
        card.first:SetText(rows[1] and keyText(rows[1]) or "")
        card.last:SetText(n>1 and keyText(rows[n]) or "")
        local note=rowsNote(r)
        if r.histogram and (r.histogram.missing or 0)>0 then note=T("HIST_MISSING",ns.Locale.number(r.histogram.missing)) end
        card.caption:SetText(#rows==0 and caption(r.status,note~="" and note or T("C_EMPTY_LIST")) or caption(r.status=="ok" and "" or r.status,note))
        return
    end
    local ch=rawget(card,"chartH") or (card:GetHeight() or ROWS*20+70)-70
    local pn,pv=card.resolvedParts and card.resolvedParts.rowNames,card.resolvedParts and card.resolvedParts.rowValues
    local letters=math.max(pn and pn.fontSize or 0,pv and pv.fontSize or 0)
    local pitch=math.max(10,letters+3,math.min(20,ch/math.max(1,math.min(#rows,ROWS))))
    local fit=math.floor(ch/pitch)
    local offset=scrollRows(card,ws,r,#rows,fit)
    local edge=#rows>fit and 6 or 0
    local split=pn and pv and (pn.own or pv.own)
    for n=#card.lines+1,math.min(fit,#rows) do card.addLine(n) end
    for n,line in ipairs(card.lines) do
        local row=n<=fit and rows[n+offset] or nil
        line.name:ClearAllPoints(); line.value:ClearAllPoints()
        line.name:SetPoint("TOPLEFT",card.box.chart,"TOPLEFT",0,-(n-1)*pitch)
        line.value:SetPoint("TOPRIGHT",card.box.chart,"TOPRIGHT",-edge,-(n-1)*pitch)
        line.name:SetPoint("RIGHT",line.value,"LEFT",-8,0)
        if split then
            line.name:ClearAllPoints(); line.value:ClearAllPoints()
            line.name:SetPoint("TOPLEFT",card.box.rowNames,"TOPLEFT",0,-(n-1)*pitch); line.name:SetPoint("RIGHT",card.box.rowNames,"RIGHT",0,0)
            line.value:SetPoint("TOPRIGHT",card.box.rowValues,"TOPRIGHT",-edge,-(n-1)*pitch); line.value:SetPoint("LEFT",card.box.rowValues,"LEFT",0,0)
        elseif pv and pv.hide then
            line.name:ClearAllPoints()
            line.name:SetPoint("TOPLEFT",card.box.chart,"TOPLEFT",0,-(n-1)*pitch); line.name:SetPoint("RIGHT",card.box.chart,"RIGHT",-edge,0)
        end
        line.name:SetText(row and keyText(row) or "")
        line.name:SetTextColor(styleColor(style,row and isSelected(row.key) and "accent" or "text"))
        line.value:SetTextColor(styleColor(style,"accent","accent"))
        line.value:SetText(row and format(r.unit,row.value) or "")
        S.PartInk(card,"rowNames",line.name,"small"); S.PartInk(card,"rowValues",line.value,"small")
        line.hit:ClearAllPoints()
        line.hit:SetPoint("TOPLEFT",card.box.chart,"TOPLEFT",0,-(n-1)*pitch)
        line.hit:SetSize(cw,pitch)
        line.hit.key=row and selectable and row.key or nil
        line.hit.itemKey=row and valuable and row.key or nil
        S.RowLine(line.hit,style.grid)
        line.hit:SetShown(row~=nil)
    end
    -- R4-197: names and values share the line; a value never runs over its name
    if not split then
        local Room=ns.WorkspaceRoom
        local valueW,nameW=0,cw-edge
        if not (pv and pv.hide) then
            nameW,valueW=Room.pair(cw-edge,function(short)
                local most=0
                for n,line in ipairs(card.lines) do
                    local row=n<=fit and rows[n+offset]
                    if row then
                        line.value:SetText((short and Room.short or format)(r.unit,row.value,style))
                        most=math.max(most,Room.width(line.value))
                    end
                end
                return most
            end,8)
        end
        for n,line in ipairs(card.lines) do
            line.value:SetWidth(valueW)
            if n<=fit and rows[n+offset] and valueW>0 then Room.shrink(line.value,valueW) end
            line.name:SetShown(nameW>0 and not (pn and pn.hide))
        end
    else for _,line in ipairs(card.lines) do line.value:SetWidth(0); line.name:SetShown(not (pn and pn.hide)) end end
    local status=r.status
    card.caption:SetText(#rows==0 and caption(status,T("C_EMPTY_LIST")) or caption(status=="ok" and "" or status,rowsNote(r)))
end

function S.DrawCardForSize(card,w,h,ws)
    drawn(card,function() S.AdaptCard(card,w,h); fillCard(card,ws) end)
end

function S.SetWorkspaceRange(id)
    local range=ns.WorkspaceLayout.workspaceRange(id)
    if not range then return nil end
    workspaceSettings().range=range
    local view=S.views.workspace
    view.dirty=true
    S.pages.workspace.refresh(view)
    return true
end
function S.SetWorkspaceScope(scope)
    local ws=workspaceSettings()
    ws.scope=scope=="all" and "all" or "character"
    ws.scopeActor=type(scope)=="number" and scope or nil
    S.pages.workspace.refresh(S.views.workspace)
    if S.RefreshHUD then S.RefreshHUD() end
end

-- M4d: layout of the prototype: toolbar (eyebrow, title, page, Grid/Canvas, edit, library), filter bar,
-- board; the library docks on the right and narrows everything else instead of covering it.
local function queueWorkspaceCards(view,ws)
    if rawget(view,"jobs") then return end
    local jobs={}
    for i,card in ipairs(view.cards) do jobs[i]={card,ws} end
    S.SpreadFill(view,jobs)
end

local function workspaceBuild(view)
    local Theme,C=ns.Theme,ns.WorkspaceChrome
    local main=CreateFrame("Frame",nil,view)
    main:SetPoint("TOPLEFT"); main:SetPoint("BOTTOMRIGHT")
    view.main=main
    view.eyebrow=C.text(main,"eyebrow","muted")
    view.eyebrow:SetPoint("TOPLEFT",16,-14)
    view.heading=C.text(main,"h1","text")
    view.heading:SetPoint("TOPLEFT",16,-28); view.heading:SetWordWrap(false)
    view.filterLabel=C.eyebrow(main,T("FILTER"))
    view.filterLabel:SetPoint("TOPLEFT",16,-72)
    view.rangeDrop=C.dropdown(main,150,function(self)
        local entries={}
        for _,r in ipairs(RANGES) do entries[#entries+1]={T(r[3]),function() S.SetWorkspaceRange(r[1]) end} end
        entries[#entries+1]={T("RANGE_CUSTOM"),S.OpenWorkspaceDates}
        S.BoardPopup(self,entries)
    end)
    view.rangeDrop:SetPoint("TOPLEFT",62,-65)
    view.rangeDrop:HookScript("OnEnter",function(self)
        local range=workspaceSettings().range
        if not (type(range)=="table" and GameTooltip) then return end
        range=ns.WorkspaceLayout.workspaceRange(range)
        if not range then return end
        local fmt=date or os.date
        ns.Theme.AnchorTooltip(self)
        GameTooltip:SetText(T("RANGE_CUSTOM"))
        GameTooltip:AddLine(fmt("%Y-%m-%d %H:%M:%S",range.from).." – "..fmt("%Y-%m-%d %H:%M:%S",range.to),1,1,1)
        GameTooltip:Show()
    end)
    view.rangeDrop:HookScript("OnLeave",function(self)
        if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end)
    view.scopeDrop=C.dropdown(main,150,function(self)
        local entries={{T("SCOPE_ALL"),function() S.SetWorkspaceScope("all") end},
            {T("SCOPE_CHAR"),function() S.SetWorkspaceScope("character") end}}
        local characters={}
        for _,entry in ipairs(S.recordedCharacters()) do
            local id=entry.id
            characters[#characters+1]={entry.label,function() S.SetWorkspaceScope(id) end}
        end
        if #characters>0 then entries[#entries+1]={T("SCOPE_RECORDED"),sub=characters} end
        S.BoardPopup(self,entries)
    end)
    view.scopeDrop:SetPoint("LEFT",view.rangeDrop,"RIGHT",6,0)
    view.pill=C.text(main,"meta","muted")
    view.pill:SetPoint("LEFT",view.scopeDrop,"RIGHT",10,0)
    view.pill:SetText(T("PILL_LIVE"))
    -- M5: workspace filters and the linked selection as removable chips, "+ Filter" opens the dialog
    view.filterAdd=Theme.CreateButton(main,T("FILTER_ADD"),74,22,"default",function() S.OpenFilter(nil) end)
    view.filterAdd:SetPoint("LEFT",view.pill,"RIGHT",10,0)
    view.chips={}
    local scroll=CreateFrame("ScrollFrame",nil,main,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",14,-100); scroll:SetPoint("BOTTOMRIGHT",-34,10)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(1,1)
    scroll:SetScrollChild(content)
    view.scroll,view.content=scroll,content
    for _,surface in ipairs({scroll,content}) do
        surface:EnableMouse(true)
        surface:SetScript("OnMouseUp",function(_,button)
            if button=="RightButton" and S.OpenWorkspaceBackgroundMenu then S.OpenWorkspaceBackgroundMenu(view)
            elseif button=="LeftButton" and S.ClickFreeSpace then S.ClickFreeSpace(view) end
        end)
    end
    view.empty=C.text(content,"body","muted")
    view.empty:SetPoint("TOPLEFT",4,-8)
    view.empty:SetText(T("WS_EMPTY"))
    view.cards={}
    view.editing=false
    view:SetScript("OnHide",function(self) S.CancelBoardDrag(self) end)
    S.BuildBoardBar(view)
    syncCards(view)
    view.workspace=workspaceSettings()
    view.layout=function() layoutCards(view) end
    -- the board area changes with the window and when the library docks (sizes resolve a frame later)
    main:SetScript("OnSizeChanged",view.layout)
    -- Evaluate visible cards once per second. The surrounding controls and layout keep their
    -- two-second cadence. Expensive cards share the same per-frame refresh budget as the others.
    local elapsed,updateControls=0,false
    view:SetScript("OnUpdate",function(self,dt)
        elapsed=elapsed+(tonumber(dt) or 0)
        S.SpreadFill(self)
        if elapsed<1 then return end
        elapsed=elapsed%1
        updateControls=not updateControls
        if updateControls then
            queueWorkspaceCards(self,self.workspace)
        else
            self.spread=true
            S.pages.workspace.refresh(self)
            self.spread=nil
        end
    end)
end

-- QA-054: the regular refresh of many displays took place in one frame. It now continues over the following
-- frames, at least one display per frame and no new one after FILL_MS.
S.FILL_MS=2
function S.SpreadFill(owner,jobs)
    if jobs then owner.jobs,owner.jobAt=jobs,1 end
    local list=rawget(owner,"jobs")
    if not list then return end
    local E=ns.Economy
    local clock=type(debugprofilestop)=="function" and debugprofilestop
    local begin=clock and clock()
    while owner.jobAt<=#list do
        local job=list[owner.jobAt]
        owner.jobAt=owner.jobAt+1
        local at=clock and clock()
        if E and E.measure then E.measure("display-refresh",fillCard,job[1],job[2]) else fillCard(job[1],job[2]) end
        -- R4-224: a slow display is named in the loading profile of the diagnostic log
        local P=ns.WorkspaceProvider
        if at and P and P.noteSlow then
            local def=rawget(job[1],"def")
            P.noteSlow(type(def)=="table" and (def.id or def.kind or def.title) or "?",clock()-at)
        end
        if clock and clock()-begin>=S.FILL_MS then return end
    end
    owner.jobs=nil
end
local function workspaceRefresh(view)
    local ws=workspaceSettings()
    local _,index=S.activeWorkspace()
    local name=S.workspaceName(ws,index)
    view.rangeDrop:SetLabel(S.RangeLabel(ws.range))
    local scopeLabel=T(ws.scope=="all" and "SCOPE_ALL" or "SCOPE_CHAR")
    if type(ws.scopeActor)=="number" then
        scopeLabel=T("SCOPE_UNAVAILABLE")
        for _,entry in ipairs(S.recordedCharacters()) do
            if entry.id==ns.WorkspaceProvider.character(ws.scopeActor) then scopeLabel=entry.label; break end
        end
    end
    view.scopeDrop:SetLabel(scopeLabel)
    view.heading:SetText(name)
    view.eyebrow:SetText(string.upper(name.." / "..(S.PageName and S.PageName(ws,ws.page) or "")))
    S.DrawFilterChips(view,ws)
    -- another workspace or changed items: rebuild the cards
    local items=ns.WorkspaceSpec.items(ws)
    if rawget(view,"workspace")~=ws or rawget(view,"signature")~=#items..":"..tostring(ws.page or 1) or rawget(view,"dirty") then
        view.workspace,view.dirty,view.jobs=ws,nil,nil
        syncCards(view)
    end
    if view.layout then view.layout() end
    if not ns.WorkspaceQuery then return end
    if rawget(view,"spread") then
        queueWorkspaceCards(view,ws)
        return
    end
    view.jobs=nil
    for _,card in ipairs(view.cards) do fillCard(card,ws) end
end
S.RegisterPage("workspace","NAV_WORKSPACE",workspaceBuild,workspaceRefresh)
S.pages.workspace.full=true

local function refreshWorkspace()
    local view=S.views and S.views.workspace
    if not view then return end
    view.dirty=true
    S.pages.workspace.refresh(view)
end
S.refreshWorkspace=refreshWorkspace


-- Dialog frame ----------------------------------------------------------------------------------------
local function dialog(title,width,height)
    local Theme=ns.Theme
    local f=CreateFrame("Frame",nil,S.frame or UIParent,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(f,"panel","accent")
    f:SetSize(width,height)
    f:SetPoint("CENTER",S.frame or UIParent,"CENTER")
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    f:SetToplevel(true)
    f.titleText=Theme.CreateText(f,"GameFontNormal","accent")
    f.titleText:SetPoint("TOPLEFT",14,-12)
    f.titleText:SetText(title)
    f.close=Theme.CreateCloseButton(f,function() f:Hide() end)
    f.close:SetPoint("TOPRIGHT",-6,-6)
    f:Hide()
    return f
end

-- M5 filters ----------------------------------------------------------------------------------------
-- M5 filters; R3-20 (13.12.2026): the dialog speaks the player's language. Fields by readable name in
-- topics, only fields the cards of this workspace know, conditions in words, values picked from the data,
-- and one sentence on what the filter does.
local OP_WORDS={eq={"ist","is"},ne={"ist nicht","is not"},contains={"enthält","contains"},
    lt={"kleiner als","less than"},gt={"größer als","greater than"},le={"höchstens","at most"},ge={"mindestens","at least"}}
local OPS_FOR={text={"eq","ne","contains"},bool={"eq","ne"},number={"eq","ne","gt","lt"}}
local function opWord(op)
    local w=OP_WORDS[op]
    return w and w[lang()=="en" and 2 or 1] or tostring(op)
end
local function opsFor(kind)
    if kind=="text" or kind=="bool" then return OPS_FOR[kind] end
    return OPS_FOR.number
end
local function filterText(c)
    local P=ns.WorkspaceProvider
    return P.fieldLabel(c[1],lang()).." "..opWord(c[2]).." "..P.keyLabel(c[1],c[3],lang())
end
S.FilterText=filterText
-- A click on a row, column or point of a card with a field group marks it in this card, a second click clears it.
-- R4-246: other displays only follow when the element says so: "interaction":{"page":true} filters the whole page,
-- "send" publishes the key for those that listen.
S.marked=setmetatable({},{__mode="k"})
function S.RefreshBehavior()
    refreshWorkspace()
    if S.hudRoot then S.RefreshHUD() end
end
function S.SelectKey(card,key)
    local def=rawget(card,"def")
    -- several group parts or value classes give combined keys, which are no filter value (E07/E10)
    if rawget(card,"projection") or not def or type(def.query)~="table" or type(def.query.group)~="string" or SELECT_SKIP[def.query.group] or key==nil then return end
    local ws=workspaceSettings()
    if def.interaction and def.interaction.send then
        local value=ns.WorkspaceConditions.choose(ws,def.interaction.send,key)
        S.RefreshBehavior()
        return value
    end
    local field=def.query.group
    local sel=ws.select
    if not (def.interaction and def.interaction.page) then
        local item=card.item
        S.marked[item]=S.marked[item]~=key and key or nil
        refreshWorkspace()
        return S.marked[item]
    end
    if type(sel)=="table" and sel.page and sel.field==field and sel.value==key then ws.select=nil
    else ws.select={field=field,value=key,page=true} end
    refreshWorkspace()
    return ws.select
end
function S.DrawFilterChips(view,ws)
    local chips=rawget(view,"chips")
    if not chips then return end
    local list={}
    for i,c in ipairs(type(ws.where)=="table" and ws.where or {}) do
        list[#list+1]={filterText(c).."  ×",function() table.remove(ws.where,i); if #ws.where==0 then ws.where=nil end; refreshWorkspace() end}
    end
    if type(ws.select)=="table" and ws.select.page then
        list[#list+1]={T("FILTER_SEL")..": "..filterText({ws.select.field,"eq",ws.select.value}).."  ×",function() ws.select=nil; refreshWorkspace() end}
    end
    local anchor=view.filterAdd
    for i=1,math.max(#list,#chips) do
        local e=list[i]
        local chip=chips[i]
        if e and i<=6 then
            if not chip then
                chip=S.Chip(view.main,"",function(self) if self.action then self.action() end end,150)
                chips[i]=chip
            end
            chip.action=e[2]
            chip:SetLabel(e[1])
            chip:SetActive(true)
            chip:ClearAllPoints(); chip:SetPoint("LEFT",anchor,"RIGHT",6,0)
            chip:Show()
            anchor=chip
        elseif chip then chip.action=nil; chip:Hide() end
    end
end
-- Sources the filter can reach: the card's own source, or the sources of the workspace's cards.
-- Returns the source list and the number of cards per source.
local function filterSources(def)
    local Spec,Provider=ns.WorkspaceSpec,ns.WorkspaceProvider
    if def then
        local s=Spec.sourceOf(def)
        return s and {s} or {},{[s or ""]=1},1
    end
    local list,count,cards={},{},0
    for _,item in ipairs(Spec.items(workspaceSettings())) do
        local s=Spec.sourceOf(Spec.get(item.ref))
        cards=cards+1
        if s and Provider.sources[s] then
            if not count[s] then list[#list+1]=s end
            count[s]=(count[s] or 0)+1
        end
    end
    if #list==0 then
        for id in pairs(Provider.sources) do if not Provider.isRaw(id) then list[#list+1]=id end end
    end
    table.sort(list)
    return list,count,cards
end
-- field -> kind of every field the sources know (never the character or session number)
local function fieldsFor(def)
    local Provider=ns.WorkspaceProvider
    local kinds,owners={},{}
    for _,src in ipairs((filterSources(def))) do
        for name,f in pairs(Provider.sources[src] and Provider.sources[src].fields or {}) do
            -- only fields with a readable name in both languages (R3-20)
            if name~="actor" and name~="session" and Provider.FIELD_LABELS[name] then
                kinds[name]=kinds[name] or f[1]
                owners[name]=owners[name] or {}
                owners[name][#owners[name]+1]=src
            end
        end
    end
    return kinds,owners
end
-- values of a field as they occur in the data, most frequent first (at most 18)
local function valuesFor(field,owners,kind)
    if kind=="bool" then return {true,false} end
    local Provider=ns.WorkspaceProvider
    if Provider.ensure then Provider.ensure() end
    local count,order={},{}
    for _,src in ipairs(owners or {}) do
        for _,rec in ipairs(Provider.records(src) or {}) do
            local v=rec[field]
            if v~=nil and type(v)~="table" then
                if not count[v] then count[v]=0; order[#order+1]=v end
                count[v]=count[v]+1
            end
        end
    end
    table.sort(order,function(x,y) if count[x]~=count[y] then return count[x]>count[y] end return tostring(x)<tostring(y) end)
    local out={}
    for i=1,math.min(#order,18) do out[i]=order[i] end
    return out
end
S.FilterFields=fieldsFor
-- R4-217: named = the number stands for something, then its shown name may be typed (map Orgrimmar)
local function filterValue(raw,kind,named)
    if kind=="int" or kind=="number" then return tonumber(raw) or named and raw:find("%a") and raw or nil end
    if kind=="bool" then
        if raw=="true" or raw==ns.WorkspaceProvider.keyLabel("",true,lang()) then return true end
        if raw=="false" or raw==ns.WorkspaceProvider.keyLabel("",false,lang()) then return false end
        return nil
    end
    return raw
end
-- what the chosen field does, in one sentence
local function effectText(d)
    local field=rawget(d,"fieldName")
    if not field then return "" end
    local label=ns.WorkspaceProvider.fieldLabel(field,lang())
    if rawget(d,"card") then return T("FILTER_EFFECT_CARD",label) end
    local _,owners=fieldsFor(nil)
    local _,count,cards=filterSources(nil)
    local reach=0
    for _,src in ipairs(owners[field] or {}) do reach=reach+(count[src] or 0) end
    if cards==0 then return T("FILTER_EFFECT_EMPTY",label) end
    return T("FILTER_EFFECT",reach,cards,label)
end
local function setField(d,field)
    local kinds=fieldsFor(rawget(d,"def"))
    d.fieldName=field
    d.field:SetLabel(field and ns.WorkspaceProvider.fieldLabel(field,lang()) or "–")
    local ops=opsFor(kinds[field])
    local keep=false
    for _,op in ipairs(ops) do if op==rawget(d,"opName") then keep=true end end
    if not keep then d.opName=ops[1] end
    d.op:SetLabel(opWord(d.opName))
    d.picked,d.pickedText=nil,nil
    d.value:SetText("")
    d.effect:SetText(effectText(d))
end
-- Filter dialog: card=nil edits the workspace filters (ws.where), else the card's own filter (item.where).
function S.OpenFilter(card)
    local Theme,C=ns.Theme,ns.WorkspaceChrome
    local d=S.filterDialog
    if not d then
        d=dialog(T("FILTER_WS_TITLE"),540,380)
        d.hint=C.text(d,"small","muted"); d.hint:SetPoint("TOPLEFT",14,-34); d.hint:SetPoint("RIGHT",-14,0); d.hint:SetJustifyH("LEFT")
        d.lead=C.text(d,"small","text"); d.lead:SetPoint("TOPLEFT",14,-74); d.lead:SetText(T("CREATE_FILTER"))
        d.field=C.dropdown(d,170,function(self)
            local kinds=fieldsFor(rawget(d,"def"))
            local fields={}
            for name in pairs(kinds) do fields[name]={kinds[name]} end
            local srcs=filterSources(rawget(d,"def"))
            local entries={}
            if srcs[1] then
                for _,topic in ipairs(ns.WorkspaceProvider.fieldTree(srcs[1],lang(),nil,fields)) do
                    local list={}
                    for _,f in ipairs(topic[2]) do
                        list[#list+1]={ns.WorkspaceProvider.fieldLabel(f,lang()),function() setField(d,f) end}
                    end
                    if topic[1] then entries[#entries+1]={topic[1],nil,true,sub=list}
                    else for _,e in ipairs(list) do entries[#entries+1]=e end end
                end
            end
            S.BoardPopup(self,entries)
        end)
        d.field:SetPoint("TOPLEFT",14,-92)
        d.op=C.dropdown(d,100,function(self)
            local kinds=fieldsFor(rawget(d,"def"))
            local entries={}
            for _,op in ipairs(opsFor(kinds[rawget(d,"fieldName")])) do
                entries[#entries+1]={opWord(op),function() d.opName=op; d.op:SetLabel(opWord(op)) end}
            end
            S.BoardPopup(self,entries)
        end)
        d.op:SetPoint("LEFT",d.field,"RIGHT",6,0)
        d.value=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(d.value,"dark","border")
        d.value:SetSize(120,24); d.value:SetPoint("LEFT",d.op,"RIGHT",6,0)
        d.value:SetFontObject("GameFontHighlightSmall"); d.value:SetTextInsets(6,6,0,0)
        d.value:SetAutoFocus(false); d.value:SetMaxLetters(60)
        d.value:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        d.value:SetScript("OnEnterPressed",function(self) self:ClearFocus(); d.apply:Click() end)
        -- values that occur in the data, shown by name (zone, item, quality …), stored as the raw value
        d.pick=C.dropdown(d,26,function(self)
            local field=rawget(d,"fieldName")
            local kinds,owners=fieldsFor(rawget(d,"def"))
            local entries={}
            for _,v in ipairs(field and valuesFor(field,owners[field],kinds[field]) or {}) do
                local text=ns.WorkspaceProvider.keyLabel(field,v,lang(),owners[field] and (owners[field].source or owners[field]))
                entries[#entries+1]={text,function() d.picked,d.pickedText=v,text; d.value:SetText(text) end}
            end
            if #entries==0 then entries[1]={T("CREATE_NO_VALUES"),nil,false} end
            S.BoardPopup(self,entries)
        end)
        d.pick:SetLabel("…")
        d.pick:SetPoint("LEFT",d.value,"RIGHT",4,0)
        d.apply=Theme.CreateButton(d,T("FILTER_APPLY"),86,23,"primary",function()
            local raw=d.value:GetText()
            local picked=rawget(d,"picked")
            if picked~=nil and raw==rawget(d,"pickedText") then
                S.AddFilter(rawget(d,"fieldName"),rawget(d,"opName"),picked)
            else
                S.AddFilter(rawget(d,"fieldName"),rawget(d,"opName"),raw)
            end
        end)
        d.apply:SetPoint("LEFT",d.pick,"RIGHT",6,0)
        d.effect=C.text(d,"small","accent"); d.effect:SetPoint("TOPLEFT",14,-124); d.effect:SetPoint("RIGHT",-14,0); d.effect:SetJustifyH("LEFT")
        d.message=C.text(d,"small","warning"); d.message:SetPoint("TOPLEFT",14,-144); d.message:SetPoint("RIGHT",-14,0); d.message:SetJustifyH("LEFT")
        d.listTitle=C.text(d,"small","muted"); d.listTitle:SetPoint("TOPLEFT",14,-168); d.listTitle:SetText(T("CREATE_FILTERS"))
        d.rows={}
        for i=1,8 do
            local b=Theme.CreateButton(d,"",510,20,"default",function(self) if self.index then S.RemoveFilter(self.index) end end)
            b:SetPoint("TOPLEFT",14,-186-(i-1)*22)
            b:Hide()
            d.rows[i]=b
        end
        d.none=C.text(d,"small","muted"); d.none:SetPoint("TOPLEFT",14,-190); d.none:SetText(T("FILTER_NONE"))
        d.clear=Theme.CreateButton(d,T("FILTER_CLEAR"),120,23,"default",function() S.RemoveFilter("all") end)
        d.clear:SetPoint("BOTTOMRIGHT",-14,12)
        S.filterDialog=d
    end
    d.card=card or nil
    d.def=card and rawget(card,"def") or nil
    d.titleText:SetText(T(card and "FILTER_CARD_TITLE" or "FILTER_WS_TITLE"))
    d.hint:SetText(T(card and "FILTER_CARD_HINT" or "FILTER_HINT"))
    local kinds=fieldsFor(rawget(d,"def"))
    local field=rawget(d,"fieldName")
    if not (field and kinds[field]) then
        field=nil
        for _,f in ipairs({"name","zone","item","map"}) do if kinds[f] then field=f; break end end
        if not field then for name in pairs(kinds) do if not field or name<field then field=name end end end
    end
    setField(d,field)
    d.message:SetText("")
    S.DrawFilterDialog()
    S.ShowWindowChild(d)
    return d
end

local function filterTarget()
    local d=S.filterDialog
    local card=d and rawget(d,"card")
    local ws=workspaceSettings()
    if card then
        local item=rawget(card,"item")
        return item and (type(item.where)=="table" and item.where or {}),ws,card
    end
    return type(ws.where)=="table" and ws.where or {},ws,nil
end
local function storeFilter(list,ws,card)
    if card then
        if not ns.WorkspaceSpec.setItem(ws,card.index,{where=list}) then return false end
    else ws.where=#list>0 and list or nil end
    refreshWorkspace()
    S.DrawFilterDialog()
    return true
end
function S.DrawFilterDialog()
    local d=S.filterDialog
    if not d then return end
    local list=filterTarget() or {}
    for i,b in ipairs(d.rows) do
        local c=list[i]
        if c then b.index=i; b:SetLabel("×  "..filterText(c)); b:Show() else b.index=nil; b:Hide() end
    end
    if #list==0 then d.none:Show() else d.none:Hide() end
    if d.effect then d.effect:SetText(effectText(d)) end
end

-- Adds one condition. raw is the typed text (converted to the field's type) or a value picked from the
-- list. Returns true or nil, message.
function S.AddFilter(field,op,raw)
    local d=S.filterDialog
    local kinds=fieldsFor(d and rawget(d,"def"))
    local kind=kinds[field]
    local value
    if type(raw)=="string" then
        raw=raw:gsub("^%s+",""):gsub("%s+$","")
        value=filterValue(raw,kind,(op or "eq")=="eq" or op=="ne" and true or nil)
        if type(value)=="string" and (kind=="int" or kind=="number") and not ns.WorkspaceProvider.nameUnit(field) then value=nil end
        if raw=="" or raw:find("[\1-\31]") or raw:find("|",1,true) then value=nil end
    elseif type(raw)=="number" or type(raw)=="boolean" then value=raw end
    local allowed=false
    for _,o in ipairs(opsFor(kind)) do if o==(op or "eq") then allowed=true end end
    if not kind or value==nil or not allowed then
        if d then d.message:SetText(T("CREATE_FILTER_BAD")) end
        return nil
    end
    local list,ws,card=filterTarget()
    if not list or #list>=8 then return nil end
    local copy=ns.WorkspaceSpec.copy(list)
    copy[#copy+1]={field,op or "eq",value}
    if not storeFilter(copy,ws,card) then if d then d.message:SetText(T("CREATE_FILTER_BAD")) end return nil end
    if d then d.value:SetText(""); d.picked,d.pickedText=nil,nil; d.message:SetText("") end
    return true
end
function S.RemoveFilter(index)
    local list,ws,card=filterTarget()
    if not list then return end
    local copy={}
    if index~="all" then for i,c in ipairs(list) do if i~=index then copy[#copy+1]=c end end end
    storeFilter(copy,ws,card)
end

S.Dialog=dialog

-- Context menu of a card ---------------------------------------------------------------------------------
-- R4-63 (owner 13./14.12.2026): one way to edit instead of "Bearbeiten", "Inhalt gestalten" and "Inhalte
-- ändern". "Bearbeiten" opens the design mode on the card; data and settings (the creator) and the list of
-- pieces are reached from there (bar and right click, R4-68).
-- Simple presets and advanced input share one draft. Only Apply changes the placement.
function S.OpenBehavior(card)
    local Spec,C,Theme=ns.WorkspaceSpec,ns.WorkspaceChrome,ns.Theme
    local function tr(de,en) return lang()=="en" and en or de end
    local d=S.behaviorDialog
    if not d then
        d=dialog(T("MENU_RULES"),548,478)
        S.behaviorDialog=d
        local function label(x,y,text)
            local a=C.text(d,"small","muted")
            a:SetPoint("TOPLEFT",x,-y); a:SetText(text)
            return a
        end
        local function input(x,y,width,limit)
            local e=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
            Theme.ApplyBackdrop(e,"dark","border")
            e:SetPoint("TOPLEFT",x,-y); e:SetSize(width,24)
            e:SetFontObject("GameFontHighlightSmall")
            e:SetTextInsets(6,6,0,0); e:SetAutoFocus(false)
            if limit then e:SetMaxLetters(limit) end
            e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
            e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
            return e
        end
        local function button(x,y,w,text,fn,tip)
            local b=Theme.CreateButton(d,text,w,24,"default",fn)
            b:SetPoint("TOPLEFT",x,-y); b:SetTip(tip)
            return b
        end
        label(14,38,tr("Sichtbar im HUD, sonst im Workspace abgeblendet","Visible in HUD, otherwise dimmed in workspace"))
        d.visible=input(14,87,520)
        local function write(box,v)
            box:SetText(v and Spec.encode(v) or "")
            box:SetCursorPosition(0)
            d.message:SetText("")
        end
        for i,p in ipairs({{tr("Immer","Always")},{tr("Im Kampf","In combat"),{state="combat"}},
            {tr("Außer Kampf","Out of combat"),{state="combat",is=false}},
            {tr("Auktion","Auction"),{state="auction"}},{tr("Laufende Uhr","Timer running"),{timer=true}}}) do
            button(14+(i-1)*105,58,100,p[1],function() write(d.visible,p[2]) end,
                tr("Ersetzt die Sichtbedingung im Entwurf.","Replace the visibility condition in this draft."))
        end
        label(14,126,tr("Kartenwert in Basiseinheiten (Geld in Kupfer) · Untere und obere Grenze","Card value in base units (money in copper) · Lower and upper threshold"))
        d.low=input(14,146,78,20); d.high=input(96,146,78,20)
        local function number(e) return tonumber((e:GetText():gsub(",","."))) end
        d.light=button(180,146,100,tr("Ampel","Traffic light"),function()
            local lo,hi=number(d.low),number(d.high)
            if not lo or not hi or lo>=hi then
                d.message:SetText(tr("Zwei aufsteigende Zahlen eingeben.","Enter two increasing numbers.")); return
            end
            write(d.rules,{
                {when={value="self",op="lt",to=lo},style={background="#972f37"}},
                {when={value="self",between={lo,hi}},style={background="#967014"}},
                {when={value="self",op="ge",to=hi},style={background="#226440"}}})
        end,tr("Ersetzt die Farbregeln durch Rot, Gelb und Grün.","Replace style rules with red, yellow and green."))
        d.warn=button(286,146,133,tr("Warnung unter","Warn below"),function()
            local lo=number(d.low)
            if not lo then d.message:SetText(tr("Untere Grenze eingeben.","Enter a lower threshold.")); return end
            d.append({value="self",op="lt",to=lo},{icon="triangle"})
        end,tr("Fügt unter der ersten Grenze ein Dreieck hinzu.","Add a triangle below the first threshold."))
        function d.append(condition,style)
            local rules={}
            if d.rules:GetText()~="" then
                rules=ns.WorkspaceJson.decode(d.rules:GetText())
                if not ns.WorkspaceConditions.checkRules(rules,d.def.defs) then
                    d.message:SetText(tr("Zuerst die Regeln prüfen.","Check the existing rules first.")); return
                end
            end
            if #rules>=ns.WorkspaceConditions.MAX_RULES then d.message:SetText(tr("Höchstens acht Regeln.","Maximum of eight rules.")); return end
            rules[#rules+1]={when=condition,style=style}
            write(d.rules,rules)
        end
        button(425,146,109,tr("Zurücksetzen","Reset"),function() write(d.rules,nil) end,
            tr("Entfernt die Stilregeln im Entwurf.","Clear draft style rules."))
        label(14,181,tr("Stilregeln · Fortgeschrittene können beide JSON-Felder direkt bearbeiten.","Style rules · Advanced users can edit both JSON fields directly."))
        d.rules=input(14,199,520)
        label(14,236,tr("Klick sendet an","Click sends to"))
        label(147,236,tr("Empfangen von","Listen to"))
        label(280,236,tr("Filterfeld","Filter field"))
        label(413,236,tr("Schaltername","Switch name"))
        d.send=input(14,254,123,32); d.listen=input(147,254,123,32)
        d.field=C.dropdown(d,123,function(self)
            local entries={{"–",function() d.fieldName=nil; self:SetLabel("–") end}}
            local keys={}
            for key in pairs(ns.WorkspaceConditions.fields(d.def)) do
                if key~="actor" and key~="session" and ns.WorkspaceProvider.FIELD_LABELS[key] then keys[#keys+1]=key end
            end
            table.sort(keys)
            for _,key in ipairs(keys) do
                local name=ns.WorkspaceProvider.fieldLabel(key,lang())
                entries[#entries+1]={name,function() d.fieldName=key; self:SetLabel(name) end}
            end
            S.BoardPopup(self,entries)
        end)
        d.field:SetPoint("TOPLEFT",280,-254)
        d.toggle=input(413,254,121,32)
        label(14,289,tr("Gleicher Name verbindet Karten. Erneuter Klick hebt den Filter auf.","Matching names link cards. Click again to clear the filter."))
        d.detail=input(14,312,166,32)
        button(188,312,188,tr("Nur bei Schalter an","Only when switched on"),function()
            local name=d.detail:GetText()
            if name=="" then d.message:SetText(tr("Links Schalternamen eingeben.","Enter a switch name on the left.")); return end
            write(d.visible,{variable=name})
        end,tr("Links den Schalternamen der anderen Karte eingeben.","Enter the other card's switch name on the left."))
        -- Build another rule without requiring the user to know the JSON vocabulary.
        local choices={{"self","Kartenwert","Card value"}}
        for _,name in ipairs(ns.WorkspaceConditions.GAME_ORDER) do
            local l=ns.WorkspaceConditions.GAME_LABELS[name]
            choices[#choices+1]={name,l[1],l[2]}
        end
        local function picker(x,width,items)
            local pick=C.dropdown(d,width,function(self)
                local entries={}
                for _,v in ipairs(items) do
                    entries[#entries+1]={tr(v[2],v[3]),function() self.choice=v[1]; self:SetLabel(tr(v[2],v[3])) end}
                end
                S.BoardPopup(self,entries)
            end)
            pick:SetPoint("TOPLEFT",x,-374)
            function pick:ResetChoice()
                self.choice=items[1][1]; self:SetLabel(tr(items[1][2],items[1][3]))
            end
            return pick
        end
        label(14,351,tr("Eigene Bedingung · Wirkung wählen und hinzufügen","Custom condition · Choose an effect and add it"))
        d.source=picker(14,123,choices)
        d.op=picker(142,94,{{"lt","kleiner als","less than"},{"ge","mindestens","at least"},
            {"gt","größer als","greater than"},{"le","höchstens","at most"},{"eq","gleich","equal"},{"ne","ungleich","unequal"}})
        d.limit=input(241,374,69,20)
        d.effect=picker(315,136,{{"visible","Nur dann sichtbar","Visible only then"},{"hide","Ausblenden","Hide"},
            {"triangle","Warndreieck","Triangle"},{"skull","Totenkopf","Skull"},
            {"#972f37","Rot","Red"},{"#967014","Gelb","Yellow"},{"#226440","Grün","Green"}})
        d.add=button(456,374,78,tr("Hinzufügen","Add"),function()
            local value=d.source.choice
            local condition={value=value=="self" and value or {game=value},op=d.op.choice,to=number(d.limit)}
            if not ns.WorkspaceConditions.check(condition) then
                d.message:SetText(tr("Gültige Zahl eingeben.","Enter a valid number.")); return
            end
            local effect=d.effect.choice
            if effect=="visible" then write(d.visible,condition); return end
            local style=effect=="hide" and {hide=true} or effect:sub(1,1)=="#" and {background=effect} or {icon=effect}
            d.append(condition,style)
        end,tr("Sichtbarkeit ersetzen oder Stilregel ergänzen.","Replace visibility or append a style rule."))
        d.message=label(14,415,""); d.message:SetWidth(518); d.message:SetJustifyH("LEFT")
        d.save=button(384,440,150,tr("Übernehmen","Apply"),function()
            local draft,link={},{}
            for _,k in ipairs({"visible","rules"}) do
                local text=d[k]:GetText()
                if text~="" then
                    draft[k]=ns.WorkspaceJson.decode(text)
                    if type(draft[k])~="table" then
                        d.message:SetText(tr("Ungültiges JSON in ","Invalid JSON in ")..k); return
                    end
                end
            end
            for _,k in ipairs({"send","listen","toggle"}) do
                local text=d[k]:GetText()
                if text~="" then link[k]=text end
            end
            if link.listen then link.field=rawget(d,"fieldName") end
            if d.def.interaction and d.def.interaction.page and not link.send then link.page=true end
            if next(link) then draft.interaction=link end
            local def,errors=Spec.setBehavior(d.item,draft,lang())
            if not def then
                local e=errors and errors[1]
                if e and e.code=="interaction" then
                    if e.detail=="group" then d.message:SetText(tr("Senden braucht eine Gruppierung nach einem Datenfeld.","Sending requires grouping by a single field."))
                    elseif e.detail=="variable" then d.message:SetText(tr("Name mit Buchstabe oder _ beginnen. Nur A–Z, a–z, 0–9, _ und - verwenden.","Start with a letter or _. Use only letters, digits, _ and -."))
                    else d.message:SetText(tr("Zum Empfangen ein passendes Filterfeld wählen.","Choose a matching filter field to receive clicks.")) end
                    return
                end
                d.message:SetText(e and S.errorText(e) or tr("Karte fehlt.","Missing card.")); return
            end
            d:Hide(); S.RefreshBehavior()
        end,tr("Speichert nur diese Karte.","Save only this card."))
        d.write=write
    end
    d.item,d.def=card.item,card.def
    local link=d.def.interaction or {}
    d.write(d.visible,d.def.visible); d.write(d.rules,d.def.rules)
    for _,k in ipairs({"send","listen","toggle"}) do d[k]:SetText(link[k] or "") end
    d.fieldName=link.field
    d.field:SetLabel(link.field and ns.WorkspaceProvider.fieldLabel(link.field,lang()) or "–")
    d.detail:SetText(d.def.visible and d.def.visible.variable or "")
    d.low:SetText(""); d.high:SetText(""); d.limit:SetText("")
    d.source:ResetChoice(); d.op:ResetChoice(); d.effect:ResetChoice()
    S.ShowWindowChild(d)
    return d
end

function S.TimelineStep(card,action)
    local state=timelines[card.item]
    if not state or rawget(card,"projection") then return end
    if action=="older" then
        if not state.older or not state.first then return end
        state.pages[#state.pages+1]={before=state.first,size=state.size,zoom=state.zoom}
    elseif action=="newer" then
        if #state.pages==0 then return end
        local previous=table.remove(state.pages)
        state.size,state.zoom=previous.size,previous.zoom
    elseif action=="latest" then timelines[card.item]=nil
    else
        local size=tonumber(action)
        if action=="in" then size=math.ceil(state.size/2)
        elseif action=="out" then size=math.min(ns.WorkspaceQuery.MAX_LIMIT,state.size*2) end
        if not size or size<1 or size>ns.WorkspaceQuery.MAX_LIMIT or size%1~=0 then return end
        state.size,state.zoom=size,true
        -- Keep the current cursor and the path back to the newest page.
    end
    fillCard(card,workspaceSettings())
end
-- R4-191: {name, action, only when, topic}. Without a topic an entry stands open at the top (S.MenuTopics).
local MENU={{"MENU_EDIT",function(c) S.EditParts(c) end},
    -- R4-252: every colour of the element in one list
    {"FORM_MENU",nil,"forms"},
    {"COLORS_OPEN",function(c) S.OpenColors(c) end,"colors"},
    {"HUD_ADD",function(c) S.AddHUDCard(c.item,workspaceSettings(),c:GetWidth(),c:GetHeight()) end},
    -- R4-19 (owner 13.12.2026): stacking order of overlapping blocks, only in the canvas
    {"PARTS_STACK",nil,"canvas"},
    {"MENU_SHARE",function(c) S.ShareItem(c.index) end,nil,"share"},
    {"CREATE_CARD_MENU",function(c) S.SaveCardComponent(c) end,nil,"share"},
    {"MENU_FILTER",function(c) S.OpenFilter(c) end,nil,"data"},
    {"MENU_TIMELINE",function(c) S.TimelineMenu(c) end,"timeline","data"},
    {"MENU_RULES",function(c) S.OpenBehavior(c) end,"behavior","data"},
    -- R4-200: font size and colour of names, values, headings … without taking the element apart
    {"TOPIC_TEXT",nil,nil,"text"},
    {"LOOK_MENU",nil,nil,"look"},
    {"TURN_RESET",function(c) ns.WorkspaceParts.setTurn(c.item,0); refreshWorkspace() end,"turned","look"},
    {"MENU_REMOVE",function(c) ns.WorkspaceSpec.removeItem(workspaceSettings(),c.index); refreshWorkspace() end},
    -- R4-23: the map covers the element (default) or shows the whole map
    {"MAP_FIT",function(c)
        local item=c.item
        local fit=ns.WorkspaceMapView.fitOf(item)=="fill" and "whole" or nil
        local view=item.mapView or {}
        view.fit,view.z,view.x,view.y=fit,nil,nil,nil
        item.mapView=next(view) and view or nil
        refreshWorkspace()
    end,"mapfit","map"},
    -- R4-237: the tiles of the map add-on OpenMap or the map of the game, for all maps
    {"MAP_SOURCE",function() S.ToggleOpenMap() end,"mapsource","map"},
    -- R4-25: freehand cut, becomes an element of its own next to the map
    {"MAP_CUT",function(c) S.StartMapCut(c) end,"mapcut","map"},
    {"MAP_AREA",function(c) S.StartMapCut(c,true) end,"mapcut","map"},
    -- QA-140/141: change a cut where it is, back to the whole map, another map
    {"MAP_PICK",nil,"mappick","map"},
    {"MAP_VIEWS",nil,"mapviews","map"},
    {"MAP_TIMELINE",function(c) S.ToggleTimeline(c) end,"mapviews","map"},
    {"HEAT_COLORS",nil,"heatcolors","map"},
    {"HEAT_FORM",nil,"heatcolors","map"},
    {"MAP_TONE",nil,"maptone","map"},
    {"MAP_CELLS",nil,"mapcells","map"},
    {"MAP_SHOW",nil,"mapshow","map"},
    {"ROUTE_MENU",function(c) S.OpenRouteDialog(c) end,"route","map"},
    {"MAP_LAYERS",function(c) S.OpenMapLayers(c) end,"maplayers","map"},
    {"LAYER_MENU",function(c) S.OpenMapEditor(c) end,"map","map"}}
-- QA-140/141: the map of an element is chosen and its cut changed where it stands
local function uncut(item)
    local map=ns.WorkspaceMapView.cutOf(item)
    if not map then return nil end
    local old=type(item.mapView)=="table" and item.mapView or {}
    item.mapView={map=map,fit=old.fit}
    if item.shape=="none" then item.shape=nil end
    return map
end
function S.UncutMap(card)
    if uncut(card.item) then refreshWorkspace() end
end
function S.PickMap(card,id)
    local item=card.item
    uncut(item)
    local old=type(item.mapView)=="table" and item.mapView or {}
    item.mapView={map=id,fit=old.fit}
    refreshWorkspace()
end
-- The whole map again, then the scissors on the same element; the new cut replaces the old one.
function S.RecutMap(card)
    local item=card.item
    local panel=rawget(card,"mapPanel")
    if not panel or not ns.WorkspaceMapView.cutOf(item) then return false end
    panel.recut=item
    S.DrawCardForSize(card,card.anchor.w,card.anchor.h,workspaceSettings())
    if S.StartMapCut(card,nil,true) then return true end
    panel.recut=nil
    refreshWorkspace()
    return false
end
-- Per-item valuation like farming trackers: right click on an item row of a loot card.
S.VALUE_CHOICES={{"vendor","VAL_VENDOR"},{"auction","VAL_AUCTION"},{"max","VAL_MAX"},{"none","VAL_NONE"}}
function S.UserValuation()
    local n=S.workspaceState()
    if type(n.valuation)~="table" then n.valuation={items={},version=0} end
    if type(n.valuation.items)~="table" then n.valuation.items={} end
    return n.valuation
end
ns.WorkspaceQuery.userValuation=function() return S.UserValuation() end
function S.SetItemValuation(item,mode)
    local v=S.UserValuation()
    v.items[tostring(item)]=mode
    v.version=(tonumber(v.version) or 0)+1
    local view=S.views and S.views.workspace
    if view then view.dirty=true; if S.pages.workspace.refresh then S.pages.workspace.refresh(view) end end
end
function S.OpenRowMenu(card,anchor,item)
    if item==nil then return S.OpenItemMenu(card) end
    local current=ns.WorkspaceQuery.userMode(item)
    local name=ns.WorkspaceProvider.keyLabel("item",item,lang())
    local entries={{T("VAL_HEAD",name),nil,false}}
    for _,c in ipairs(S.VALUE_CHOICES) do
        entries[#entries+1]={(current==c[1] and "» " or "   ")..T(c[2]),function() S.SetItemValuation(item,c[1]) end}
    end
    entries[#entries+1]={(current==nil and "» " or "   ")..T("VAL_RULE"),function() S.SetItemValuation(item,nil) end}
    entries[#entries+1]={T("VAL_CARD"),function() S.OpenItemMenu(card) end}
    return S.BoardPopup(anchor,entries,true)
end

-- QA-080: the layers of the map on screen, each shown or hidden with one click (nothing is deleted)
function S.mapLayerEntries(card)
    local panel=rawget(card,"mapPanel")
    local maps=panel and rawget(panel,"maps")
    local group=maps and maps[rawget(panel,"index") or 1]
    local out={}
    for _,layer in ipairs(group and group.layers or {}) do
        out[#out+1]={T(layer.off and "MAP_SHOW_OFF" or "MAP_SHOW_ON",ns.WorkspaceMapLayers.label(layer.layer,lang())),
            function() panel.toggleLayer(layer.index,not layer.off) end}
    end
    return out
end

function S.OpenItemMenu(card)
    -- R4-68: in the design mode of this card the right click offers what to add and where to go on
    local ws=S.views and S.views.workspace
    if ws and ws.editing and rawget(ws,"partCard")==card and S.PartMenu then return S.PartMenu(card) end
    S.CloseWindowChildren()
    local definition=rawget(card,"def")
    local mapCard=card.kind=="map" and type(definition)=="table" and definition.view=="map" and not definition.liveMap
    local w=workspaceSettings()
    local show={forms=definition~=nil and type(rawget(card,"item"))=="table" and #ns.WorkspaceChange.forms(definition)>1,colors=definition~=nil and type(rawget(card,"item"))=="table",timeline=card.kind=="timeline" and not rawget(card,"projection"),behavior=rawget(card,"def")~=nil and not rawget(card,"projection"),pieces=card.kind=="canvas" and rawget(card,"def")~=nil,route=mapCard and card.def.query~=nil,map=mapCard,
        maplayers=mapCard and (definition.mapLayers~=nil or definition.query~=nil),
        mapviews=card.kind=="map" and type(rawget(card,"item"))=="table" and S.CanMapViews(definition),
        canvas=not rawget(card,"projection") and w~=nil and ns.WorkspaceLayout.page(w).layout=="canvas",
        mapsource=card.kind=="map" and ns.WorkspaceMapView.openMap()~=nil,
        mapfit=card.kind=="map" and not (rawget(card,"mapPanel") and card.mapPanel.seam) and type(rawget(card,"item"))=="table" and not ns.WorkspaceMapView.cutOf(card.item),
        turned=type(rawget(card,"item"))=="table" and ns.WorkspaceParts.turnOf(card.item,definition)~=0,
        heatcolors=card.kind=="map" and type(rawget(card,"item"))=="table" and definition~=nil and S.UsesHeat(definition),
        maptone=card.kind=="map" and type(rawget(card,"item"))=="table",
        mapcells=card.kind=="map" and definition and definition.view=="heatmap" and type(rawget(card,"item"))=="table",
        mapshow=card.kind=="map" and #S.mapLayerEntries(card)>0,
        mapcut=card.kind=="map" and definition and (definition.view=="map" or definition.view=="heatmap") and type(rawget(card,"item"))=="table"
            and not ns.WorkspaceMapView.cutOf(card.item),
        mapcutted=card.kind=="map" and not rawget(card,"projection") and type(rawget(card,"item"))=="table" and ns.WorkspaceMapView.cutOf(card.item)~=nil,
        mappick=card.kind=="map" and not rawget(card,"projection") and type(rawget(card,"item"))=="table" and definition and not definition.liveMap and rawget(card,"mapPanel")~=nil}
    -- R4-201: what the element shows comes first
    local entries=definition and type(rawget(card,"item"))=="table" and S.DataEntries(card) or {}
    for _,action in ipairs(MENU) do
        local key,run,mode,topic=action[1],action[2],action[3],action[4]
        if mode==nil or show[mode] then
            if key=="MAP_PICK" then
                local sub={}
                local here=ns.WorkspaceMapView.playerMap()
                local now=rawget(card.mapPanel,"mapID")
                local maps,seen={},{}
                if here then
                    maps[1]={(here==now and "» " or "   ")..T("MAP_PICK_HERE"),function() S.PickMap(card,here) end}
                    seen[here]=true
                end
                local function addMap(id)
                    if not id or seen[id] then return end
                    seen[id]=true
                    maps[#maps+1]={(id==now and "» " or "   ")..ns.WorkspaceMapView.nameOf(id,T),function() S.PickMap(card,id) end}
                end
                addMap(now)
                for _,group in ipairs(rawget(card.mapPanel,"allMaps") or {}) do addMap(group.id) end
                if show.mapcutted then
                    sub[#sub+1]={T("MAP_RECUT"),function() S.RecutMap(card) end}
                    sub[#sub+1]={T("MAP_UNCUT"),function() S.UncutMap(card) end}
                elseif show.mapcut then
                    sub[#sub+1]={T("MAP_CUT_HERE"),function() S.StartMapCut(card,nil,true) end,S.CanCutMap(card)}
                end
                if #maps>0 then sub[#sub+1]={T("MAP_PICK"),sub=maps} end
                for _,e in ipairs(sub) do e.topic=topic; entries[#entries+1]=e end
            elseif key=="MAP_VIEWS" then
                entries[#entries+1]={T(key),sub=S.MapViewEntries(card),tip=ns.Locale.tip(key),key=key,topic=topic}
            elseif key=="FORM_MENU" then
                entries[#entries+1]={T(key),sub=S.FormEntries(card),tip=ns.Locale.tip(key),key=key}
            elseif key=="HEAT_COLORS" or key=="HEAT_FORM" or key=="MAP_TONE" then
                entries[#entries+1]={T(key),sub=S.MapLookEntries(card,key),tip=ns.Locale.tip(key),key=key}
            elseif key=="MAP_CELLS" then
                local sub={}
                local now=card.item.mapCells or definition.cells or 20
                for _,n in ipairs({10,20,30,40,60}) do
                    sub[#sub+1]={(n==now and "» " or "   ")..T("MAP_CELLS_N",n,n),function() card.item.mapCells=n; refreshWorkspace() end}
                end
                entries[#entries+1]={T(key),sub=sub,tip=ns.Locale.tip(key),key=key,topic=topic}
            elseif key=="MAP_SHOW" then
                entries[#entries+1]={T(key),sub=S.mapLayerEntries(card),tip=ns.Locale.tip(key),key=key,topic=topic}
            elseif key=="LOOK_MENU" then
                -- colours first, then taking over a whole look
                if definition then S.IntoTopic(topic,S.CardBackgroundEntries(card),entries) end
                if type(rawget(card,"item"))=="table" then
                    local look=S.LookEntries(card)
                    look[1].line=true
                    S.IntoTopic(topic,look,entries)
                end
            elseif key=="TOPIC_TEXT" then
                for _,e in ipairs(S.TextEntries(card)) do e.topic=topic; entries[#entries+1]=e end
            elseif key=="PARTS_STACK" then
                entries[#entries+1]=S.LayerMenu(function(direction) S.MoveBoardLayer(card,direction) end)
            else
                if key=="MAP_FIT" then
                    key=ns.WorkspaceMapView.fitOf(card.item)=="fill" and "MAP_FIT_WHOLE" or "MAP_FIT_FILL"
                elseif key=="MAP_SOURCE" then
                    key=ns.WorkspaceMapView.openMapOn() and "MAP_SOURCE_GAME" or "MAP_SOURCE_OPEN"
                end
                local tip=ns.Locale.tip(key)
                local enabled=mode~="mapcut" or S.CanCutMap(card)
                if not enabled then tip=(tip or "").."\n"..T("MAP_CUT_WAIT") end
                entries[#entries+1]={T(key),function() run(card) end,enabled,tip=tip,key=action[1],topic=topic}
            end
        end
    end
    if definition then
        if definition.view=="line" and S.SeriesInterval(definition.query) then
            local modes={}
            for _,mode in ipairs({{"grouped","LINE_GROUPED"},{"raw","LINE_RAW"},{"smooth","LINE_SMOOTH"}}) do
                modes[#modes+1]={T(mode[2]),function()
                    card.item.lineMode=mode[1]~="grouped" and mode[1] or nil
                    S.RefreshBehavior()
                end}
            end
            entries[#entries+1]={T("LINE_DISPLAY"),sub=modes,topic="data"}
        end
        local result=rawget(card,"lastResult")
        if result and result.log and not result.log.covered then
            entries[#entries+1]={T("LOG_HELP"),openLogHelp,tip=T("LOG_TOOLTIP"),key="LOG_HELP",topic="data"}
        end
        local big=result and result.log and result.log.big
        if big then
            table.insert(entries,1,{T("LOG_LOAD",ns.Locale.bytes(big.bytes)),function() ns.LogEvents.allow(); refreshWorkspace() end,
                tip=T("LOG_LOAD_TIP"),key="LOG_LOAD"})
        end
    end
    local menu=S.BoardPopup(card,S.MenuTopics(entries),true,"itemMenu")
    menu.card=card
    return menu
end

local function parseDateTime(text,default)
    if text=="" then return default end
    local stamp,format=time or os.time,date or os.date
    local y,m,d,h,mi,s=text:match("^(%d%d%d%d)%-(%d%d)%-(%d%d) (%d%d):(%d%d):(%d%d)$")
    if not y or tonumber(y)<1970 or tonumber(y)>2099 then return nil end
    local ok,at=pcall(stamp,{year=tonumber(y),month=tonumber(m),day=tonumber(d),hour=tonumber(h),
        min=tonumber(mi),sec=tonumber(s)})
    if ok and at and at>=0 and format("%Y-%m-%d %H:%M:%S",at)==text then return at end
end

do
    local MONTHS={
        de={"Januar","Februar","März","April","Mai","Juni","Juli","August","September","Oktober","November","Dezember"},
        en={"January","February","March","April","May","June","July","August","September","October","November","December"},
    }
    local DAYS={de={"Mo","Di","Mi","Do","Fr","Sa","So"},en={"Su","Mo","Tu","We","Th","Fr","Sa"}}
    local PRESETS={"today","yesterday","week","lastweek","month","lastmonth"}
    local function dayStart(at)
        local d=(date or os.date)("*t",at)
        local ok,start=pcall(time or os.time,{year=d.year,month=d.month,day=d.day,hour=0,min=0,sec=0})
        return ok and start or 0
    end
    local function nextDay(at)
        local d=(date or os.date)("*t",at)
        return (time or os.time)({year=d.year,month=d.month,day=d.day+1,hour=0,min=0,sec=0})
    end

    function S.CreateCalendar(parent,y,onChange)
        local Theme=ns.Theme
        local c=CreateFrame("Frame",nil,parent)
        c:SetPoint("TOPLEFT",14,y); c:SetPoint("TOPRIGHT",-14,y); c:SetHeight(233)
        local locale=lang()=="de" and "de" or "en"
        local format=locale=="de" and "%d.%m.%Y" or "%m/%d/%Y"
        local months={}
        for i=1,2 do
            local x=(i-1)*252
            local heading=Theme.CreateText(c,"GameFontNormal","accent")
            heading:SetPoint("TOPLEFT",x,-28); heading:SetWidth(238); heading:SetJustifyH("CENTER")
            local m={heading=heading,buttons={}}
            months[i]=m
            for j,label in ipairs(DAYS[locale]) do
                local text=Theme.CreateText(c,"GameFontHighlightSmall","muted")
                text:SetPoint("TOPLEFT",x+(j-1)*34,-46)
                text:SetWidth(32); text:SetJustifyH("CENTER"); text:SetText(label)
            end
            for j=1,42 do
                local day
                day=chip(c,"",function() c:Pick(day.at) end,32)
                day:SetHeight(20)
                day:SetPoint("TOPLEFT",x+((j-1)%7)*34,-62-math.floor((j-1)/7)*22)
                day.at=0
                day.highlight=day:CreateTexture(nil,"ARTWORK")
                day.highlight:SetAllPoints()
                day.highlight:SetColorTexture(Theme.Color("accent"))
                day.highlight:SetAlpha(0.18)
                day.highlight:Hide()
                m.buttons[j]=day
            end
        end
        c.months=months
        c.selection=Theme.CreateText(c,"GameFontHighlightSmall","text")
        c.selection:SetPoint("TOPLEFT",78,-5)
        c.selection:SetPoint("TOPRIGHT",-78,-5)
        c.selection:SetJustifyH("CENTER")

        function c:MonthAt(at)
            local d=(date or os.date)("*t",at)
            return d.year*12+d.month-1
        end
        function c:Paint()
            local fmt=date or os.date
            for i,m in ipairs(months) do
                local offset=self.month+i-1
                local year,month=math.floor(offset/12),offset%12+1
                local stamp=time or os.time
                local first=stamp({year=year,month=month,day=1,hour=12,min=0,sec=0})
                local weekday=fmt("*t",first).wday
                local leading=locale=="de" and (weekday+5)%7 or weekday-1
                m.heading:SetText(MONTHS[locale][month].." "..year)
                local last=fmt("*t",stamp({year=year,month=month+1,day=0,hour=12,min=0,sec=0})).day
                for j,b in ipairs(m.buttons) do
                    local number=j-leading
                    if number>=1 and number<=last then
                        local noon=stamp({year=year,month=month,day=number,hour=12,min=0,sec=0})
                        local at=dayStart(noon)
                        b.at=at
                        b:SetLabel(tostring(number))
                        b:SetActive(at==self.first or at==self.last)
                        if at>=self.first and at<=self.last then b.highlight:Show() else b.highlight:Hide() end
                        b:SetEnabled(not self.available or self.available(at))
                        b:Show()
                    else b:Hide() end
                end
            end
            self.selection:SetText(self.single and fmt(format,self.first)
                or (fmt(format,self.first).." – "..fmt(format,self.last)))
        end
        function c:SetRange(from,to,single,available)
            self.single,self.available=single or false,available or false
            self.first,self.last=dayStart(from),dayStart(to)
            self.month=math.max(1970*12,math.min(self:MonthAt(from),2099*12+10))
            self.anchor=false
            for _,b in ipairs(self.presets) do if single then b:Hide() else b:Show() end end
            self:Paint()
        end
        function c:Pick(at)
            if self.available and not self.available(at) then return end
            local anchor=self.anchor
            self.first,self.last=math.min(at,anchor or at),math.max(at,anchor or at)
            self.anchor=false
            if not self.single and not anchor then self.anchor=at end
            onChange(self.first,nextDay(self.last)-1)
            self:Paint()
        end
        for i,nav in ipairs({{-12,"«","CAL_PREV_YEAR"},{-1,"‹","CAL_PREV_MONTH"},{1,"›","CAL_NEXT_MONTH"},{12,"»","CAL_NEXT_YEAR"}}) do
            local b=Theme.CreateButton(c,nav[2],28,20,"default",function()
                c.month=math.max(1970*12,math.min(c.month+nav[1],2099*12+10))
                c:Paint()
            end)
            if i<3 then b:SetPoint("TOPLEFT",(i-1)*32,0) else b:SetPoint("TOPRIGHT",(i-4)*32,0) end
            b:SetTip(T(nav[3]))
        end
        c.presets={}
        for i,id in ipairs(PRESETS) do
            local b=Theme.CreateButton(c,T("CAL_"..id),78,22,"default",function()
                local now=(time or os.time)()
                local from,to=ns.WorkspaceQuery.resolveRange({last=id})
                local today=dayStart(now)
                if id=="yesterday" or id=="week" or id=="lastweek" then
                    local d=(date or os.date)("*t",today)
                    local since=locale=="de" and (d.wday+5)%7 or d.wday-1
                    local back=id=="yesterday" and 1 or since+(id=="lastweek" and 7 or 0)
                    local function daysAgo(n)
                        return (time or os.time)({year=d.year,month=d.month,day=d.day-n,hour=0,min=0,sec=0})
                    end
                    from=daysAgo(back)
                    to=id=="week" and now or daysAgo(back-(id=="yesterday" and 1 or 7))-1
                end
                c:SetRange(from,to)
                onChange(c.first,nextDay(c.last)-1)
            end)
            b:SetPoint("TOPLEFT",(i-1)*82,-199)
            c.presets[i]=b
        end
        return c
    end
end

local function dateInput(d,key,y,x)
    local Theme=ns.Theme
    local label=Theme.CreateText(d,"GameFontHighlightSmall","muted")
    label:SetPoint("TOPLEFT",x or 14,y); label:SetText(T(key))
    local field=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
    field.caption=label
    Theme.ApplyBackdrop(field,"dark","border")
    field:SetPoint("TOPLEFT",x or 14,y-17); field:SetSize(220,24)
    field:SetFontObject("GameFontHighlightSmall")
    field:SetTextInsets(8,8,0,0); field:SetAutoFocus(false); field:SetMaxLetters(19)
    field:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    return field
end

-- Own period dialog; apply(range) returns true when the range was taken (workspace, card, export)
function S.OpenDates(apply,from,to,mode,available)
    local d=rawget(S,"rangeDialog")
    if not d then
        d=dialog(T("RANGE_CUSTOM"),520,367)
        d.from,d.to=dateInput(d,"ROUTE_FROM",-279),dateInput(d,"ROUTE_TO",-279,266)
        d.prompt=ns.Theme.CreateText(d,"GameFontHighlightSmall","muted")
        d.prompt:SetPoint("TOPLEFT",14,-33)
        d.calendar=S.CreateCalendar(d,-54,function(a,b)
            local fmt=date or os.date
            d.from:SetText(fmt("%Y-%m-%d %H:%M:%S",a))
            d.to:SetText(fmt("%Y-%m-%d %H:%M:%S",b))
            d.status:SetText("")
        end)
        d.status=ns.Theme.CreateText(d,"GameFontHighlightSmall","accent")
        d.status:SetPoint("BOTTOMLEFT",14,15)
        d.status:SetPoint("RIGHT",-14,0)
        d.apply=ns.Theme.CreateButton(d,T("RANGE_APPLY"),176,24,"default",function()
            local a,b=parseDateTime(d.from:GetText()),parseDateTime(d.to:GetText())
            if not (a and b and a<=b and d.onApply and d.onApply({from=a,to=b})) then
                d.status:SetText(T("ROUTE_TIME"))
                return
            end
            d:Hide()
        end)
        d.apply:SetPoint("BOTTOMRIGHT",-14,10)
        S.rangeDialog=d
    end
    d.onApply=apply
    local exact=mode~="day" and mode~="single"
    d:SetHeight(exact and 367 or 307)
    d.prompt:SetText(T(mode=="single" and "CAL_SINGLE" or "CAL_PROMPT")..(exact and (" "..T("CAL_TIME")..".") or ""))
    for _,field in ipairs({d.from,d.to}) do
        if exact then field:Show(); field.caption:Show() else field:Hide(); field.caption:Hide() end
    end
    d.calendar:SetRange(from,to,mode=="single",available)
    local fmt=date or os.date
    d.from:SetText(fmt("%Y-%m-%d %H:%M:%S",from))
    d.to:SetText(fmt("%Y-%m-%d %H:%M:%S",to))
    d.status:SetText("")
    S.ShowWindowChild(d)
    return d
end
function S.OpenWorkspaceDates()
    local ws=workspaceSettings()
    local from,to=ns.WorkspaceQuery.resolveRange(nil,rangeOf(ws))
    local start=(type(ws.range)=="table" or from>0) and from or math.max(0,to-86400)
    return S.OpenDates(function(range) return S.SetWorkspaceRange(range) end,start,to)
end
-- R1-03: own period for one card
function S.OpenItemDates(index)
    local ws=workspaceSettings()
    local item=ns.WorkspaceSpec.items(ws)[index]
    if not item then return nil end
    local from,to=ns.WorkspaceQuery.resolveRange(nil,ns.WorkspaceSpec.itemRange(item) or rangeOf(ws))
    local start=from>0 and from or math.max(0,to-86400)
    return S.OpenDates(function(range)
        if not ns.WorkspaceSpec.setItem(ws,index,{range=range}) then return false end
        refreshWorkspace()
        return true
    end,start,to)
end

function S.OpenRouteDialog(card)
    local Spec,Q,Theme=ns.WorkspaceSpec,ns.WorkspaceQuery,ns.Theme
    local d=rawget(S,"routeDialog")
    if not d then
        d=dialog(T("ROUTE_TITLE"),520,402)
        d.from,d.to=dateInput(d,"ROUTE_FROM",-264),dateInput(d,"ROUTE_TO",-264,266)
        d.calendar=S.CreateCalendar(d,-36,function(a,b)
            local fmt=date or os.date
            d.from:SetText(fmt("%Y-%m-%d %H:%M:%S",a))
            d.to:SetText(fmt("%Y-%m-%d %H:%M:%S",math.min(b,(time or os.time)())))
        end)
        d.note=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        d.note:SetPoint("TOPLEFT",14,-312); d.note:SetPoint("RIGHT",-14,0)
        d.note:SetJustifyH("LEFT"); d.note:SetText(T("ROUTE_NOTE"))
        d.status=Theme.CreateText(d,"GameFontHighlightSmall","accent")
        d.status:SetPoint("TOPLEFT",14,-352); d.status:SetPoint("RIGHT",-14,0)
        d.status:SetJustifyH("LEFT")

        local function capture()
            local at=(time or os.time)()
            local from,to=parseDateTime(d.from:GetText(),0),parseDateTime(d.to:GetText(),at)
            if not (from and to and from<=to and to<=at) then d.status:SetText(T("ROUTE_TIME")); return end
            if d.single and d.actor==nil then d.status:SetText(T("ROUTE_SCOPE")); return end
            local route,why=ns.WorkspaceRoute.capture({from=from,to=to},d.actor)
            if not route then d.status:SetText(T("ROUTE_"..why)); return end
            return assert(Spec.validate({omniview=Spec.FORMAT2,id="recorded-route",title=T("ROUTE_NAME"),
                view="map",route=route}))
        end
        d.export=Theme.CreateButton(d,T("ROUTE_EXPORT"),175,24,"default",function()
            local def=capture()
            if def and ns.UI.CopyWindow and ns.UI.CopyWindow.ShowText then
                d:Hide()
                ns.UI.CopyWindow:ShowText(Spec.encode(def),T("ROUTE_TITLE"))
            end
        end)
        d.export:SetPoint("BOTTOMLEFT",14,12)
        local place=Theme.CreateButton(d,T("ROUTE_PLACE"),196,24,"default",function()
            local ws=workspaceSettings()
            if #Spec.items(ws)>=Spec.MAX_ITEMS then d.status:SetText(T("ROUTE_FULL")); return end
            local def=capture()
            if not def then return end
            local id,err=Spec.store(def,"own")
            if not id then d.status:SetText(S.errorText(err[1])); return end
            if Spec.addItem(ws,id) then d:Hide(); refreshWorkspace() end
        end)
        place:SetPoint("BOTTOMRIGHT",-14,12)
        S.routeDialog=d
    end
    local ws,item,def=workspaceSettings(),card.item,card.def
    local range=Spec.itemRange(item) or def.range or rangeOf(ws)
    local from,to=Q.resolveRange(def.query.range,range)
    local fmt=date or os.date
    d.calendar:SetRange(from>0 and from or to,to)
    d.from:SetText(from>0 and fmt("%Y-%m-%d %H:%M:%S",from) or "")
    d.to:SetText(fmt("%Y-%m-%d %H:%M:%S",to))
    d.actor,d.single=workspaceActor(ws,item,def)
    d.status:SetText("")
    S.ShowWindowChild(d)
    return d
end

-- Export of one item (the definition, with the instance title and period) --------------------------------
function S.ExportItem(index)
    local Spec=ns.WorkspaceSpec
    local item=Spec.items(workspaceSettings())[index]
    local def=item and Spec.get(item.ref)
    if not def then return nil end
    local out=Spec.exportItem(def,item,lang())
    local text=Spec.encode(out,true)
    if ns.UI.CopyWindow and ns.UI.CopyWindow.ShowText then
        S.CloseWindowChildren()
        ns.UI.CopyWindow:ShowText(text,T("EXPORT_TITLE"))
    end
    return text
end

-- The active workspace's components as one package (definitions only, no recorded data).
-- Returns the package text and the workspace name, or nil when there is nothing to export.
function S.WorkspacePackageText(ws,pretty)
    local Spec=ns.WorkspaceSpec
    ws=ws or workspaceSettings()
    local defs,seen={},{}
    for _,item in ipairs(Spec.items(ws)) do
        local def=Spec.get(item.ref)
        if def and not seen[def.id] then
            seen[def.id]=true
            defs[#defs+1]=Spec.export(def,lang())
            if #defs>=Spec.MAX_PACKAGE then break end
        end
    end
    if #defs==0 then return nil end
    local index=1
    for i,w in ipairs(S.workspaceState().workspaces) do if w==ws then index=i end end
    local name=S.workspaceName(ws,index)
    return Spec.encodePackage(name,defs,pretty),name
end
function S.ExportWorkspace(ws)
    local text=S.WorkspacePackageText(ws,true)
    if not text then return nil end
    if ns.UI.CopyWindow and ns.UI.CopyWindow.ShowText then
        S.CloseWindowChildren()
        ns.UI.CopyWindow:ShowText(text,T("EXPORT_PACKAGE_TITLE"))
    end
    return text
end

-- Builder Simple: title, period, characters of one item ----------------------------------------------
local BUILDER_RANGES={{false,"B_RANGE_WS"},{"session","RANGE_SESSION"},{"today","RANGE_TODAY"},{"week","RANGE_WEEK"},{"all","RANGE_ALL"}}
-- E29: the component creator also offers calendar periods (Spec.ITEM_RANGES)
local COMPONENT_RANGES={{false,"B_RANGE_WS"},{"session","RANGE_SESSION"},{"today","RANGE_TODAY"},{"yesterday","RANGE_YESTERDAY"},
    {"calweek","RANGE_CALWEEK"},{"lastweek","RANGE_LASTWEEK"},{"week","RANGE_WEEK"},{"month","RANGE_MONTH"},{"lastmonth","RANGE_LASTMONTH"},{"reset","RANGE_RESET"},{"weekreset","RANGE_WEEKRESET"},
    {"days30","RANGE_30"},{"all","RANGE_ALL"}}
local BUILDER_SCOPES={{false,"B_RANGE_WS"},{"character","SCOPE_CHAR"},{"all","SCOPE_ALL"}}
function S.OpenBuilder(index)
    local Theme,Spec=ns.Theme,ns.WorkspaceSpec
    local item=Spec.items(workspaceSettings())[index]
    if not item then return nil end
    local b=S.builder
    if not b then
        b=dialog(T("B_TITLE"),520,280)
        local label=Theme.CreateText(b,"GameFontHighlightSmall","muted")
        label:SetPoint("TOPLEFT",14,-40); label:SetText(T("B_NAME"))
        local box=CreateFrame("EditBox",nil,b,Theme.BACKDROP_TEMPLATE)
        box:SetPoint("TOPLEFT",14,-58); box:SetPoint("RIGHT",-14,0); box:SetHeight(24)
        Theme.ApplyBackdrop(box,"dark","border")
        box:SetFontObject("GameFontHighlightSmall"); box:SetTextInsets(8,8,0,0); box:SetAutoFocus(false)
        box:SetMaxLetters(Spec.MAX_TITLE)
        box:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        box:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
        b.name=box
        local function row(y,labelKey,list,field)
            local l=Theme.CreateText(b,"GameFontHighlightSmall","muted")
            l:SetPoint("TOPLEFT",14,y); l:SetText(T(labelKey))
            local chips={}
            for i,e in ipairs(list) do
                local c=chip(b,T(e[2]),function()
                    b[field]=e[1]
                    for j,o in ipairs(chips) do o:SetActive(list[j][1]==b[field]) end
                end,92)
                c:SetPoint("TOPLEFT",14+(i-1)*98,y-16)
                c:SetTip(ns.Locale.tip(labelKey.."_"..e[2]))  -- R4-69: what this choice means here
                chips[i]=c
            end
            b[field.."Chips"]=chips
        end
        row(-92,"B_PERIOD",BUILDER_RANGES,"range")
        b.customRange=chip(b,T("RANGE_CUSTOM").." …",function() b:Hide(); S.OpenItemDates(b.index) end,220)
        b.customRange:SetPoint("TOPLEFT",14,-92-16-28)
        b.customRange:SetTip(T("TIP_B_CUSTOM"))
        ns.Theme.SetTip(b.name,T("TIP_B_NAME"))
        row(-164,"B_SCOPE",BUILDER_SCOPES,"scope")
        b.save=Theme.CreateButton(b,T("B_SAVE"),140,24,"primary",function()
            local ws=workspaceSettings()
            Spec.setItem(ws,b.index,{title=b.name:GetText() or ""})
            local it=Spec.items(ws)[b.index]
            if it then
                if type(b.range)~="table" then it.range=b.range and Spec.ITEM_RANGES[b.range] and b.range or nil end
                it.scope=b.scope or nil
            end
            b:Hide()
            refreshWorkspace()
        end)
        b.save:SetPoint("BOTTOMRIGHT",-14,12)
        b.save:SetTip(T("TIP_B_SAVE"))
        b.cancel=Theme.CreateButton(b,T("CANCEL"),110,24,"default",function() b:Hide() end)
        b.cancel:SetPoint("RIGHT",b.save,"LEFT",-8,0)
        b.hint=Theme.CreateText(b,"GameFontHighlightSmall","muted")
        b.hint:SetPoint("BOTTOMLEFT",14,18); b.hint:SetPoint("RIGHT",b.cancel,"LEFT",-8,0)
        b.hint:SetText(T("B_HINT"))
        S.builder=b
    end
    local def=Spec.get(item.ref)
    b.index,b.range,b.scope=index,item.range or false,item.scope or false
    b.name:SetText(item.title or (def and Spec.titleOf(def,nil,lang())) or "")
    for j,o in ipairs(b.rangeChips) do o:SetActive(BUILDER_RANGES[j][1]==b.range) end
    b.customRange:SetActive(type(b.range)=="table")
    b.customRange:SetLabel(type(b.range)=="table" and S.RangeLabel(b.range) or T("RANGE_CUSTOM").." …")
    for j,o in ipairs(b.scopeChips) do o:SetActive(BUILDER_SCOPES[j][1]==b.scope) end
    S.ShowWindowChild(b)
    return b
end

local function showOwnComponent(id)
    local lib=S.libraryPanel or S.ToggleLibrary(true)
    lib.filter="own"
    S.ToggleLibrary(true)
    refreshWorkspace()
    S.SetFooter(T("CREATE_DONE",ns.WorkspaceSpec.get(id).title))
end

function S.SaveCardComponent(card)
    local Spec=ns.WorkspaceSpec
    local def=Spec.get(card.item.ref)
    if not def then return end
    local out=Spec.exportItem(def,card.item,lang())
    local id,errors=Spec.store(out,"own")
    if id then showOwnComponent(id)
    else S.SetFooter(S.errorText(errors[1])) end
    return id
end

-- The builder uses the same validated definitions and card renderer as the workspace.
-- E09: the statistics of the calculation core; percentile takes its p in "More …" (owner 14.12.2026: the
-- advanced mode builds everything the AI can)
local AGGREGATIONS={"count","sum","avg","min","max","distinct","latest","median","percentile","stddev","variance","spread"}
-- R2-06: menus as a tree. Entries carry source=ID; few entries stay flat, otherwise topic › entries.
function S.DefSource(def)
    local function find(n,depth)
        if type(n)~="table" or depth>8 then return nil end
        if type(n.query)=="table" then return n.query.source end
        for _,a in ipairs(n.args or {}) do local s=find(a,depth+1); if s then return s end end
    end
    return def.query and def.query.source or find(def.formula,0)
end
function S.SourceTree(entries)
    if #entries<=14 then return entries end
    local Prov,i=ns.WorkspaceProvider,lang()=="en" and 2 or 1
    local C=ns.Catalog
    local function catName(id)
        local cat=C and C.categories[id]
        return cat and cat[i==2 and "en" or "de"] or id
    end
    local function byName(a,b) return tostring(a[1])<tostring(b[1]) end
    -- recorded types (raw sources) by data set category, e.g. "combat.units"
    local byCat={}
    local function rawOf(e)
        local src=Prov.isRaw(e.source) and Prov.sources[e.source]
        return src and not src.generic and src or nil
    end
    for _,e in ipairs(entries) do
        local src=rawOf(e)
        if src and not src.groupKey then
            local cat=src.category or "all"
            byCat[cat]=byCat[cat] or {}
            table.insert(byCat[cat],e)
        end
    end
    -- the types of one category and all its sub categories, sorted by name
    local function typesOf(id)
        local list={}
        for cat,l in pairs(byCat) do
            if cat==id or cat:sub(1,#id+1)==id.."." then for _,e in ipairs(l) do list[#list+1]=e end end
        end
        table.sort(list,byName)
        return list
    end
    local function nested(ids)
        local out={}
        for _,id in ipairs(ids) do
            local list=typesOf(id)
            if #list>0 then out[#out+1]={catName(id),nil,true,sub=list} end
        end
        return out
    end
    local out,used={},{}
    -- R4-113 (owner 14.12.2026): the topics hold the most used data, nested by subject; the compendium
    -- "All recorded data" holds everything
    for _,g in ipairs(Prov.SOURCE_GROUPS) do
        local member={}
        for _,id in ipairs(g[2]) do member[id]=true end
        local list={}
        for _,e in ipairs(entries) do if member[e.source] then list[#list+1]=e; used[e]=true end end
        -- sources that belong closely together stand in one entry of their own
        if g[4] then
            local sub={}
            for _,id in ipairs(g[4][2]) do for _,e in ipairs(entries) do if e.source==id then sub[#sub+1]=e; used[e]=true end end end
            if #sub>0 then list[#list+1]={g[4][1][i],nil,true,sub=sub} end
        end
        for _,n in ipairs(nested(g[3] or {})) do list[#list+1]=n end
        if #list>0 then out[#out+1]={g[1][i],nil,true,sub=list} end
    end
    for _,e in ipairs(entries) do if rawOf(e) or (Prov.isRaw(e.source) and Prov.sources[e.source]) then used[e]=used[e] or "raw" end end
    -- R4-79 (owner 14.12.2026): every game event and state query, nested "Spielereignisse › Loot ›
    -- LOOT_OPENED", names in full (the client's own names)
    local generic={}
    local groupLabels,grouped={}, {}
    for _,e in ipairs(entries) do
        local src=Prov.isRaw(e.source) and Prov.sources[e.source]
        if src and src.generic then
            local g=generic[src.generic]
            if not g then g={systems={},order={}}; generic[src.generic]=g end
            local system=(src.groupKey or ""):match("^%a+:(.*)$") or "Other"
            if not g.systems[system] then g.systems[system]={}; g.order[#g.order+1]=system end
            -- R4-221: in words, the client's own name behind it
            local name=src.label[i]:gsub("^[^:]+: ",""):gsub(" %[.-%]$","")..(src.genericName and " · "..src.genericName or "")
            local item={name,source=e.source}
            for k,v in pairs(e) do if type(k)=="number" and k>1 then item[k]=v end end
            table.insert(g.systems[system],item)
        elseif src and src.groupKey then
            -- other grouped raw sources (e.g. external) keep their own group
            local key=src.groupKey
            if not grouped[key] then grouped[key]={}; groupLabels[#groupLabels+1]=key end
            if src.groupLabel then grouped[key].label=src.groupLabel[i] end
            table.insert(grouped[key],e)
        end
    end
    local rest={}
    for _,e in ipairs(entries) do if not used[e] then rest[#rest+1]=e end end
    for _,n in ipairs(nested(Prov.OTHER_CATEGORIES or {})) do rest[#rest+1]=n end
    if #rest>0 then out[#out+1]={i==2 and "Other" or "Sonstiges",nil,true,sub=rest} end
    -- compendium: main category › sub category › type (no A–Z parts, owner 14.12.2026)
    local raw={}
    if C then
        for _,top in ipairs(C.categories.all and C.categories.all.children or {}) do
            local kids=C.categories[top].children or {}
            local sub={}
            if #kids>0 then
                for _,n in ipairs(nested(kids)) do sub[#sub+1]=n end
                for _,e in ipairs(byCat[top] or {}) do sub[#sub+1]=e end
            else
                sub=typesOf(top)
            end
            if #sub>0 then raw[#raw+1]={catName(top),nil,true,sub=sub} end
        end
        if byCat.all then table.sort(byCat.all,byName); raw[#raw+1]={catName("all"),nil,true,sub=byCat.all} end
    end
    table.sort(groupLabels)
    for _,key in ipairs(groupLabels) do
        local l=grouped[key]; table.sort(l,byName)
        raw[#raw+1]={l.label or key,nil,true,sub=l}
    end
    for _,p in ipairs({"ev","st"}) do
        local g=generic[p]
        if g then
            table.sort(g.order)
            local systems={}
            for _,system in ipairs(g.order) do
                local list=g.systems[system]
                table.sort(list,byName)
                local label=system
                if system=="Other" then label=p=="st" and (i==2 and "Old queries" or "Alte Abfragen") or (i==2 and "Other" or "Sonstige") end
                systems[#systems+1]={label,nil,true,sub=list}
            end
            raw[#raw+1]={Prov.GENERIC_GROUPS[p][i],nil,true,sub=systems}
        end
    end
    if #raw>0 then out[#out+1]={i==2 and "All recorded data" or "Alle erfassten Daten",nil,true,sub=raw} end
    return out
end
local OPERATORS={{"add","+"},{"sub","−"},{"mul","×"},{"div","÷"}}
local FILTER_OPS={{"eq","="},{"ne","≠"},{"lt","<"},{"le","≤"},{"gt",">"},{"ge","≥"},{"contains","enthält / contains"},{"in","einer von / one of"}}
local TIME_GROUPS={"day","week","month","hour","minute","weekday","dayhour","session"}
-- sources for menus: derived spans are offered by "Form time spans", not in the long lists
local function plainSources()
    local out={}
    for id,src in pairs(ns.WorkspaceProvider.sources) do if not src.derived then out[#out+1]=id end end
    table.sort(out)
    return out
end
local function sortedKeys(values)
    local keys={}
    for key in pairs(values) do keys[#keys+1]=key end
    table.sort(keys)
    return keys
end
local function operand(source)
    local t={source=source or "kills",agg=ns.WorkspaceQuery.defaultMeasure(source),filters={},op="add"}
    -- E03: "time in time spans" needs a set; own spans are the start
    if source=="span_time" then t.span={of={{source="intervals"}}} end
    return t
end
-- E04-E06 time links offered in the creator: kind, text, default window (seconds)
local TIME_LINK_KINDS={{"during","JOIN_T_DURING"},{"overlap","JOIN_T_OVERLAP"},{"before","JOIN_T_BEFORE",10},{"after","JOIN_T_AFTER",10},{"asof","JOIN_T_ASOF"}}
local TIME_WINDOWS={3,5,10,30,60,300,900,3600}
-- E07-E11, E29 (owner 14.12.2026): what the AI can build, the advanced mode builds too. A term may carry
-- p (percentile), derive (gap|diff), of {agg,field,group} and its own range.
local function draftMeasure(term)
    local m={agg=term.agg,field=term.field}
    if term.agg=="percentile" then m.p=term.p or 90 end
    if term.derive then
        m.derive=term.derive
        if term.derive=="gap" then m.field=nil end
    elseif type(term.of)=="table" then
        m.of={agg=term.of.agg,field=term.of.field,group=term.of.group}
        m.field=nil
    end
    if term.clock and not m.derive and not m.of then m.clock=term.clock end
    if m.agg=="count" and not term.of and not m.clock then m.field=nil end
    return m
end
local function draftQuery(term,group)
    local query={source=term.source,measure=draftMeasure(term)}
    if type(term.range)=="table" then query.range=ns.WorkspaceSpec.copy(term.range) end
    if type(term.span)=="table" then query.span=ns.WorkspaceSpec.copy(term.span) end
    if #term.filters>0 then query.where=ns.WorkspaceSpec.copy(term.filters) end
    if term.joins then query.joins=ns.WorkspaceSpec.copy(term.joins) end
    -- R4-41: valuation of loot items (vendor, auction, by quality)
    local val=term.source=="loot" and term.valuation and ns.WorkspaceSimple.valuation(term.valuation)
    if val then query.valuation=ns.WorkspaceSpec.copy(val.rule)
    elseif term.source=="loot" and type(term.valuation)=="string" and term.valuation:match("^var:") then
        query.valuation={var=term.valuation:sub(5)}
    end
    if group then
        query.group,query.limit,query.missingGroup=ns.WorkspaceSpec.copy(group),24,term.missingGroup
        local first=type(group)=="table" and #group>0 and group[1] or group
        query.sort=(ns.WorkspaceQuery.isTimeGroup(first) or type(first)=="table") and "key" or "value"
    end
    return query
end
-- The grouping of the builder: first part (b.group), more parts (b.moreGroups) and value classes per part.
local function builderGroup(b)
    local parts={}
    local more,classes=rawget(b,"moreGroups") or {},rawget(b,"classes") or {}
    for i,g in ipairs({b.group,more[1],more[2]}) do
        if g then
            local cls=classes[i]
            parts[#parts+1]=cls and {field=g,step=cls.step,bins=cls.bins} or g
        elseif i==1 then return nil end
    end
    if #parts<=1 then return parts[1] end
    return parts
end
S.BuilderGroup=builderGroup
local function draftFormula(terms)
    local formula={query=draftQuery(terms[1])}
    for i=2,#terms do
        formula={op=terms[i].op,args={formula,{query=draftQuery(terms[i])}}}
    end
    return formula
end
-- R4-32: the cut typed in the creator, as "mapCut" (nil without a map ID or when it is invalid)
function S.BuilderCut(b)
    local fields=rawget(b,"cutFields")
    if not fields then return nil end
    local map=tonumber(fields[1]:GetText())
    if not map then return nil end
    local box={}
    for i=2,5 do
        local text=fields[i]:GetText():gsub(",",".")
        box[i-1]=tonumber(text)
    end
    local cut={map=map}
    if box[1] or box[2] or box[3] or box[4] then
        if not (box[1] and box[2] and box[3] and box[4]) then return nil end
        cut.box=box
    end
    return ns.WorkspaceSpec.mapCut(cut) and cut or nil
end
-- Order and number of rows only matter for grouped rows.
function S.BuilderOrdered(b)
    return b.view=="list" or b.view=="bar" or b.view=="line" or b.view=="table" or b.view=="pie"
end
-- R4-35/R4-40: a small free surface with one control, placed in the current workspace
function S.NewControlPanel(kind)
    local Spec,Cv=ns.WorkspaceSpec,ns.WorkspaceCanvas
    local ws=workspaceSettings()
    local piece=Cv.newPiece(kind,lang())
    if not piece then return nil end
    local used,n={},1
    for _,p in ipairs(ns.WorkspaceControls.list(ws)) do used[p.var]=true end
    while used[piece.control..n] do n=n+1 end
    piece.var=piece.control..n
    piece.x,piece.y,piece.w,piece.h=60,250,880,500
    local id,errors=Spec.store({omniview=Spec.FORMAT2,id="control-panel",title=T("STEP_PANEL"),view="canvas",
        canvas={background={shape="round",radius=12},items={piece}}},"own")
    if not id then return nil,errors end
    Spec.addItem(ws,id)
    refreshWorkspace()
    return piece.var
end
local function componentDefinition(b, preview)
    local Spec,P=ns.WorkspaceSpec,ns.WorkspaceParts
    local out
    local classes
    if b.view=="histogram" then
        local field=b.advanced and b.histAdvancedBounds or b.histSimpleBounds
        classes=S.ParseClasses(field:GetText())
        if not classes then return nil,{{code="query",detail="histogram-bins"}} end
    end
    if b.view=="timer" then
        -- E01/E02: name = title, category and rules from the stopwatch panel
        local auto=b.timerAuto or {}
        local t={category=b.timerCategory:GetText()~="" and b.timerCategory:GetText() or nil}
        if auto.idle or auto.zone then t.auto={idle=auto.idle,resume=auto.idle and auto.resume or nil,zone=auto.zone} end
        out={view="timer",timer=t}
    elseif b.advanced and (b.view=="sankey" or b.view=="network") then
        local function endpoint(text)
            if not text or text=="" then return nil end
            return text:sub(1,1)=="=" and {label=text:sub(2)} or text
        end
        out={view=b.view,flows={}}
        if b.view=="network" then out.network=Spec.copy(b.networkStyle) end
        for i,term in ipairs(b.terms) do
            local flow=term.flow or {}
            out.flows[i]={stage=b.view=="network" and 1 or flow.stage or 1,
                from=endpoint(flow.from),to=endpoint(flow.to),query=draftQuery(term)}
        end
    elseif b.advanced then
        out={view=b.view}
        if b.view=="metric" then
            out.formula=draftFormula(b.terms)
            -- R4-41: "per hour of active play" for the whole formula
            if b.perHour then
                out.formula,out.caption={op="per_hour",args={out.formula}},"per-active"
                local unit=ns.WorkspaceQuery.check(out.formula)
                if unit and not Spec.UNITS[unit] then out.unit="number" end
            end
        elseif b.view=="boxplot" then
            out.query=draftQuery(b.terms[1])
            local measure=out.query.measure
            measure.agg,measure.p="median",nil
            if not measure.of then measure.field=b.terms[1].field end
        elseif b.view=="scatter" then
            out.query=draftQuery(b.terms[1])
            out.query.measure={agg="count"}
            out.axes={x=b.group,y=b.terms[1].field}
        elseif b.view=="histogram" then
            out.query=draftQuery(b.terms[1])
            out.query.measure={agg="count"}
            out.query.group=classes
            out.query.group.field=b.group
        elseif b.view=="heatmap" then out.query=draftQuery(b.terms[1])
        else
            out.query=draftQuery(b.terms[1],builderGroup(b))
            if S.BuilderOrdered(b) then
                out.query.sort=b.sort or out.query.sort
                local n=tonumber(b.limitField:GetText())
                if n and n>=1 then out.query.limit=math.min(math.floor(n),ns.WorkspaceQuery.MAX_LIMIT) end
            end
        end
    elseif b.simpleValue then
        -- R4-41: sentence "[value] [per/by]" as the same query the advanced mode builds
        local live=b.view=="map" and ns.WorkspaceSimple.live(b.liveMap)
        if live then
            -- R4-41: live map of the current area (trail, fights, gold), like "Mein Weg im aktuellen Gebiet"
            out={view="map",liveMap=Spec.copy(live.opt),mapLayers=Spec.copy(live.layers)}
        else
            out=ns.WorkspaceSimple.build(b.simpleValue,b.simplePer,b.view,classes)
            if not out then return nil,{{code="view"}} end
            b.view=out.view
        end
    elseif b.template then
        out=Spec.export(b.template,lang())
    else
        return nil,{{code="view"}}
    end
    if b.view=="map" and not b.advanced then
        local cut=S.BuilderCut(b)
        out.mapCut=cut
        b.item.mapView=cut and {map=cut.map,cut=Spec.mapCut(cut) and Spec.mapCut(cut).outline} or nil
    elseif b.item then b.item.mapView=nil end
    local title=b.name:GetText()
    if preview and title=="" then
        title=b.simpleValue and not b.advanced and ns.WorkspaceSimple.title(b.simpleValue,b.simplePer,lang())
            or b.template and Spec.titleOf(b.template,nil,lang()) or T(VIEW_NAMES[b.view])
    end
    out.id,out.title,out.omniview="own-component",title,Spec.FORMAT2
    out.shape= P.shapeOf(b.item)
    out.range,out.scope=Spec.copy(Spec.ITEM_RANGES[b.range]) or ns.WorkspaceControls.range(b.range),b.scope or nil
    local values={}
    if b.advanced and b.view~="metric" and b.view~="sankey" and b.view~="network" and #b.terms>1 then
        values[1]={formula=draftFormula(b.terms)}
    end
    for _,def in ipairs(b.values) do
        values[#values+1]={formula=Spec.copy(def.formula),unit=def.unit}
    end
    local kind=ns.WorkspaceSpec.cardKind({view=b.view})
    if #values>0 then
        out.parts={values={}}
        for id,r in pairs(P.defaults(kind,290,154)) do
            local e=P.toMille(r.x,r.y,r.w,r.h,290,214)
            e.align=r.align
            out.parts[id]=e
        end
        for i,v in ipairs(values) do
            local x,y=(i-1)%3,math.floor((i-1)/3)
            v.x,v.y,v.w,v.h,v.align=25+x*320,740+y*125,310,120,"CENTER"
            out.parts.values[i]=v
        end
    end
    local clean,errors=Spec.validate(out)
    if not clean then return nil,errors end
    return Spec.validate(Spec.exportItem(clean,b.item,lang()))
end
S.ComponentDefinition=componentDefinition

-- E07-E11, E29 (owner 14.12.2026: the advanced mode builds what the AI can): further calculation of the
-- current value. Every choice changes the draft at once; the line at the bottom says whether it computes.
local CALC_INNER={"count","sum","avg","min","max","distinct","latest"}
local CALC_RANGES={{false,"CALC_RANGE_CARD"},{{last="session"},"RANGE_SESSION"},{{last="today"},"RANGE_TODAY"},
    {{last="yesterday"},"RANGE_YESTERDAY"},{{last="week"},"RANGE_CALWEEK"},{{last="lastweek"},"RANGE_LASTWEEK"},
    {{last="month"},"RANGE_MONTH"},{{last="lastmonth"},"RANGE_LASTMONTH"},{{last="reset"},"RANGE_RESET"},{{last="weekreset"},"RANGE_WEEKRESET"},{{minutes=60},"CALC_R_MIN",unit="minutes"},
    {{hours=24},"CALC_R_HOURS",unit="hours"},{{days=7},"CALC_R_DAYS",unit="days"},{{last="all"},"RANGE_ALL"}}
local TIME_KEYS={"day","week","month","hour","minute","weekday","dayhour","session"}
-- "100" → {step=100}; "0,100,1000" → {bins={0,100,1000}}; nil when it is no rising list of numbers
function S.ParseClasses(text)
    text=tostring(text or ""):gsub("%s","")
    if text=="" then return nil end
    local list={}
    for part in (text..","):gmatch("([^,]*),") do
        local n=tonumber(part)
        if not n then return nil end
        if #list>0 and n<=list[#list] then return nil end
        list[#list+1]=n
    end
    if #list==1 then return list[1]>0 and {step=list[1]} or nil end
    if #list>ns.WorkspaceQuery.MAX_BINS then return nil end
    return {bins=list}
end
local function sameRange(a,b,unit)
    if a==false or a==nil then return b==nil or b==false end
    if type(b)~="table" then return false end
    -- "the last N hours" matches any N
    if unit then
        for k in pairs(b) do if k~=unit and k~="shift" then return false end end
        return b[unit]~=nil
    end
    for k,v in pairs(a) do if b[k]~=v then return false end end
    for k,v in pairs(b) do if k~="shift" and a[k]~=v then return false end end
    return true
end
-- K06, S02, S03 (Paket 4b): form time spans from any source ("spans|rule|source|by|..."). done(id) receives the
-- new source id; it can then be a data source, a time link or a set in "More …".
local SPAN_RULES={{"next","SPAN_R_NEXT"},{"pair","SPAN_R_PAIR"},{"gap","SPAN_R_GAP"}}
function S.SpanSourceName(id)
    local P=ns.WorkspaceProvider
    local src=P.defineSpans and P.defineSpans(id)
    local spec=src and src.derived
    if not spec then return tostring(id) end
    local base=P.sources[spec.base]
    local name=base and base.label[lang()=="de" and 1 or 2] or spec.base
    local by=spec.by and (" · "..T("SPAN_BY",P.fieldLabel(spec.by,lang()))) or ""
    if spec.rule=="pair" then return T("SPAN_NAME_PAIR",name,tostring(spec.on),tostring(spec.off))..by end
    if spec.rule=="gap" then return T("SPAN_NAME_GAP",name,spec.gap)..by end
    return T("SPAN_NAME_NEXT",name)..by
end
function S.OpenSpanMaker(b,done)
    local Theme,C,Q,P=ns.Theme,ns.WorkspaceChrome,ns.WorkspaceQuery,ns.WorkspaceProvider
    local h=b.helpers
    local d=rawget(b,"spanMaker")
    if not d then
        d=dialog(T("SPAN_TITLE"),440,330)
        d:SetFrameLevel((b:GetFrameLevel() or 1)+30)
        d.spec={rule="next",base="kills"}
        local hint=C.text(d,"small","muted")
        hint:SetPoint("TOPLEFT",14,-36); hint:SetPoint("RIGHT",-14,0); hint:SetJustifyH("LEFT"); hint:SetText(T("SPAN_HINT"))
        h.label(d,"SPAN_SOURCE",14,-76)
        d.source=h.dropdown(d,14,-92,200,function()
            local entries={}
            for _,id in ipairs(plainSources()) do
                local spec={rule="next",base=id}
                if P.defineSpans(P.spanId(spec)) then
                    entries[#entries+1]={(P.sources[id].label[lang()=="de" and 1 or 2]),source=id,function()
                        d.spec={rule=d.spec.rule,base=id,gap=d.spec.gap}
                        d:Refresh()
                    end}
                end
            end
            table.sort(entries,function(x,y) return x[1]<y[1] end)
            return S.SourceTree(entries)
        end)
        h.label(d,"SPAN_BY_LABEL",226,-76)
        d.by=h.dropdown(d,226,-92,200,function()
            local entries={{T("SPAN_BY_NONE"),function() d.spec.by=nil; d:Refresh() end}}
            for _,e in ipairs(h.fieldMenu({source=d.spec.base},nil,nil,function(f) d.spec.by=f; d:Refresh() end)) do entries[#entries+1]=e end
            return entries
        end)
        d.rules={}
        for i,v in ipairs(SPAN_RULES) do
            local chip=S.Chip(d,T(v[2]),function() d.spec.rule=v[1]; d:Refresh() end,136)
            chip:SetPoint("TOPLEFT",14+(i-1)*140,-128)
            d.rules[i]=chip; chip.rule=v[1]
        end
        -- pair: field, start value, stop value
        d.field=h.dropdown(d,14,-166,140,function()
            return h.fieldMenu({source=d.spec.base},nil,nil,function(f) d.spec.field=f; d.spec.on,d.spec.off=nil,nil; d:Refresh() end)
        end)
        local function valueMenu(key)
            return function()
                local seen,entries={},{}
                for _,r in ipairs(P.records(d.spec.base) or {}) do
                    local v=d.spec.field and r[d.spec.field]
                    if v~=nil and not seen[tostring(v)] and #entries<20 then
                        seen[tostring(v)]=true
                        entries[#entries+1]={P.keyLabel(d.spec.field,v,lang(),d.spec.base),function() d.spec[key]=tostring(v); d:Refresh() end}
                    end
                end
                if #entries==0 then entries[1]={T("CREATE_NO_VALUES"),nil,false} end
                return entries
            end
        end
        d.on=h.dropdown(d,160,-166,130,valueMenu("on"))
        d.off=h.dropdown(d,296,-166,130,valueMenu("off"))
        -- gap: seconds
        d.gapLabel=h.label(d,"SPAN_GAP",14,-170)
        d.gap=h.input(d,200,-166,70,5)
        d.gap:SetScript("OnTextChanged",function(self)
            local n=tonumber(self:GetText())
            d.spec.gap=n and n>=1 and n<=86400 and n==math.floor(n) and n or nil
            d:Refresh()
        end)
        d.state=C.text(d,"small","muted")
        d.state:SetPoint("TOPLEFT",14,-206); d.state:SetPoint("RIGHT",-14,0); d.state:SetJustifyH("LEFT")
        d.use=Theme.CreateButton(d,T("SPAN_USE"),140,24,"primary",function()
            local id=d.current
            if not id then return end
            d:Hide()
            if d.done then d.done(id) end
        end)
        d.use:SetPoint("BOTTOMRIGHT",-14,12)
        function d:Refresh()
            local spec=self.spec
            local base=P.sources[spec.base]
            self.source:SetLabel(base and base.label[lang()=="de" and 1 or 2] or "?")
            self.by:SetLabel(spec.by and P.fieldLabel(spec.by,lang()) or T("SPAN_BY_NONE"))
            for _,chip in ipairs(self.rules) do chip:SetActive(chip.rule==spec.rule) end
            local pair,gap=spec.rule=="pair",spec.rule=="gap"
            self.field:SetShown(pair); self.on:SetShown(pair); self.off:SetShown(pair)
            self.gapLabel:SetShown(gap); self.gap:SetShown(gap)
            self.field:SetLabel(spec.field and P.fieldLabel(spec.field,lang()) or T("SPAN_FIELD"))
            self.on:SetLabel(spec.on and P.keyLabel(spec.field,spec.on,lang(),spec.base) or T("SPAN_ON"))
            self.off:SetLabel(spec.off and P.keyLabel(spec.field,spec.off,lang(),spec.base) or T("SPAN_OFF"))
            if gap and tonumber(self.gap:GetText() or "")~=spec.gap then self.gap:SetText(spec.gap and tostring(spec.gap) or "") end
            local ok=spec.rule~="pair" or (spec.field and spec.on and spec.off and spec.on~=spec.off)
            ok=ok and (spec.rule~="gap" or spec.gap~=nil)
            local id=ok and P.spanId(spec) or nil
            if id and not (P.spanSpec(id) and Q.checkQuery({source=id})) then id=nil end
            self.current=id
            self.use:SetEnabled(id~=nil)
            if id then
                self.state:SetText(T("SPAN_COUNT",S.SpanSourceName(id),#(P.records(id) or {})))
            else
                self.state:SetText(T("SPAN_MISSING"))
            end
        end
        b.spanMaker=d
    end
    d.done=done
    if d.spec.rule=="gap" and not d.spec.gap then d.spec.gap=300 end
    d:ClearAllPoints(); d:SetPoint("CENTER",b,"CENTER",0,0)
    d:Show(); d:Raise()
    d:Refresh()
    return d
end

function S.OpenCalc(b)
    local Theme,C,Q=ns.Theme,ns.WorkspaceChrome,ns.WorkspaceQuery
    local h=b.helpers
    local d=rawget(b,"calc")
    if not d then
        d=dialog("",440,470)
        d:SetFrameLevel((b:GetFrameLevel() or 1)+20)
        local function t() return h.term() end
        h.label(d,"CALC_P",14,-40)
        d.p=h.input(d,150,-36,50,2)
        d.p:SetScript("OnTextChanged",function(self)
            local n=tonumber(self:GetText())
            if n and n>=1 and n<=99 and n==math.floor(n) then t().p=n; b:update() end
        end)
        -- R4-189: count a recorded time on from now
        d.clock=h.dropdown(d,226,-36,198,function()
            local entries={}
            for _,how in ipairs({false,"left","until","since"}) do
                entries[#entries+1]={T("CALC_CLOCK_"..(how or "off")),function()
                    local term=t()
                    term.clock=how or nil
                    if how then term.derive,term.of=nil,nil end
                    b:update()
                end}
            end
            return entries
        end)
        h.label(d,"CALC_BASE",14,-70)
        d.base={}
        for i,v in ipairs({{false,"CALC_EACH",100},{"gap","CALC_GAP",190},{"diff","CALC_DIFF",120}}) do
            local x=14+(i==1 and 0 or i==2 and 104 or 298)
            local chip=S.Chip(d,T(v[2]),function()
                local term=t()
                term.derive=v[1] or nil
                if term.derive then term.of,term.clock=nil,nil end
                if term.derive=="diff" and not term.field then
                    for _,f in ipairs(sortedKeys(h.fieldsOf(term))) do
                        if Q.checkQuery({source=term.source,joins=term.joins,measure={agg="sum",field=f}}) then term.field=f; break end
                    end
                end
                b:update()
            end,v[3])
            chip:SetPoint("TOPLEFT",x,-86); chip.value=v[1]
            d.base[i]=chip
        end
        h.label(d,"CALC_OF",14,-120)
        d.ofAgg=h.dropdown(d,14,-136,110,function()
            local entries={{T("CALC_OF_OFF"),function() t().of=nil; b:update() end}}
            for _,agg in ipairs(CALC_INNER) do
                entries[#entries+1]={T("AGGN_"..agg),function()
                    local term=t()
                    term.of=term.of or {group="day"}
                    term.of.agg=agg
                    if agg=="count" then term.of.field=nil
                    elseif not term.of.field or not Q.checkQuery({source=term.source,joins=term.joins,measure={agg=agg,field=term.of.field}}) then
                        term.of.field=nil
                        for _,f in ipairs(sortedKeys(h.fieldsOf(term))) do
                            if Q.checkQuery({source=term.source,joins=term.joins,measure={agg=agg,field=f}}) then term.of.field=f; break end
                        end
                    end
                    term.derive,term.clock=nil,nil
                    b:update()
                end}
            end
            return entries
        end)
        d.ofField=h.dropdown(d,130,-136,140,function()
            local term=t()
            return h.fieldMenu(term,nil,function(f) return term.of and Q.checkQuery({source=term.source,joins=term.joins,measure={agg=term.of.agg,field=f}}) end,
                function(f) term.of.field=f; b:update() end)
        end)
        d.ofGroup=h.dropdown(d,276,-136,150,function()
            local term=t()
            return h.fieldMenu(term,TIME_KEYS,nil,function(g) term.of.group=g; b:update() end)
        end)
        h.label(d,"CALC_GROUPS",14,-170)
        d.groups={}
        for i=1,2 do
            d.groups[i]=h.dropdown(d,14+(i-1)*212,-186,206,function()
                local entries={{T("CALC_NONE"),function()
                    b.moreGroups=rawget(b,"moreGroups") or {}
                    b.moreGroups[i]=nil
                    if i==1 then b.moreGroups[2]=nil end
                    local cl=rawget(b,"classes")
                    if cl then cl[i+1]=nil; if i==1 then cl[3]=nil end end
                    b:update()
                end}}
                for _,e in ipairs(h.fieldMenu(b.terms[1],TIME_KEYS,nil,function(g)
                    b.moreGroups=rawget(b,"moreGroups") or {}
                    b.moreGroups[i]=g
                    if rawget(b,"classes") then b.classes[i+1]=nil end
                    b:update()
                end)) do entries[#entries+1]=e end
                return entries
            end)
        end
        h.label(d,"CALC_CLASS",14,-220)
        d.classPart=1
        d.classWhich=h.dropdown(d,14,-236,60,function()
            local entries={}
            for i=1,3 do entries[#entries+1]={tostring(i),function() d.classPart=i; d:Refresh() end} end
            return entries
        end)
        d.classText=h.input(d,80,-236,190,60)
        d.classSet=h.button(d,"CALC_CLASS_SET",276,-236,72,function()
            local spec=S.ParseClasses(d.classText:GetText())
            if not spec then d.state:SetText(T("CALC_CLASS_BAD")); return end
            b.classes=rawget(b,"classes") or {}
            local before=b.classes[d.classPart]
            b.classes[d.classPart]=spec
            -- classes need a number field in that group part
            if not Q.checkQuery(draftQuery(b.terms[1],builderGroup(b))) then
                b.classes[d.classPart]=before
                d.state:SetText(T("CALC_CLASS_FIELD"))
                return
            end
            b:update()
        end)
        d.classOff=h.button(d,"CALC_CLASS_OFF",352,-236,74,function()
            if rawget(b,"classes") then b.classes[d.classPart]=nil end
            d.classText:SetText("")
            b:update()
        end)
        h.label(d,"CALC_RANGE",14,-270)
        d.range=h.dropdown(d,14,-286,206,function()
            local entries={}
            for _,v in ipairs(CALC_RANGES) do
                entries[#entries+1]={T(v[2],"N"),function()
                    local term=t()
                    local shift=type(term.range)=="table" and term.range.shift or nil
                    term.range=v[1] and ns.WorkspaceSpec.copy(v[1]) or nil
                    if term.range and shift and term.range.last~="session" and term.range.last~="all" then term.range.shift=shift end
                    b:update()
                end}
            end
            return entries
        end)
        -- N of "the last N minutes / hours / days"
        d.count=h.input(d,226,-286,60,4)
        d.count:SetScript("OnTextChanged",function(self)
            local term=t()
            local n=tonumber(self:GetText())
            if type(term.range)~="table" or not n or n<1 or n~=math.floor(n) or n>100000 then return end
            for _,unit in ipairs({"minutes","hours","days"}) do
                if term.range[unit] and term.range[unit]~=n then term.range[unit]=n; b:update() end
            end
        end)
        h.label(d,"CALC_SHIFT",296,-270)
        d.shift=h.input(d,296,-286,60,3)
        d.shift:SetScript("OnTextChanged",function(self)
            local term=t()
            local n=tonumber(self:GetText())
            if type(term.range)~="table" then return end
            if n and n>=0 and n<=520 and n==math.floor(n) then term.range.shift=n>0 and n or nil; b:update() end
        end)
        -- E03: only records inside time spans (and at the same time / or in a second set), minus up to two sets
        h.label(d,"CALC_SPAN",14,-320)
        local function setChoices()
            local list={{T("CALC_SPAN_OFF"),false},{T("CALC_SET_OWN"),{source="intervals"}}}
            local seen={}
            for _,r in ipairs(ns.WorkspaceProvider.records("intervals") or {}) do
                if r.category and not seen[r.category] and #list<14 then
                    seen[r.category]=true
                    list[#list+1]={T("CALC_SET_CAT",r.category),{source="intervals",where={{"category","eq",r.category}}}}
                end
            end
            list[#list+1]={T("CALC_SET_COMBAT"),{source="combat_intervals"}}
            list[#list+1]={T("CALC_SET_ACTIVE"),{source="activity"}}
            -- Paket 4b: spans formed before (also in other values) are offered again
            local formed={}
            for id,src in pairs(ns.WorkspaceProvider.sources) do if src.derived then formed[#formed+1]=id end end
            table.sort(formed)
            for _,id in ipairs(formed) do list[#list+1]={S.SpanSourceName(id),{source=id}} end
            return list
        end
        S.CalcSetChoices=setChoices
        local function setName(set)
            if not set then return T("CALC_SPAN_OFF") end
            for _,c in ipairs(setChoices()) do
                if c[2] and ns.WorkspaceQuery.serialize(c[2])==ns.WorkspaceQuery.serialize(set) then return c[1] end
            end
            return "?"
        end
        d.setName=setName
        -- slot: "of1", "of2", "minus1", "minus2"
        local function setSlot(slot,set)
            local term=t()
            local sp=term.span or {of={}}
            local list,index=slot:sub(1,2)=="of" and "of" or "minus",tonumber(slot:sub(-1))
            sp[list]=sp[list] or {}
            local items=sp[list]
            if set then items[index]=ns.WorkspaceSpec.copy(set); if index==2 and not items[1] then items[1],items[2]=items[2],nil end
            else table.remove(items,index) end
            if #items==0 then sp[list]=nil end
            if not sp.of then
                if term.source=="span_time" then sp.of={{source="intervals"}} else sp=nil end
            end
            if sp and sp.mode and (not sp.of or #sp.of<2) then sp.mode=nil end
            -- two sets: "and in" (intersection) unless switched to "or in"
            if sp and sp.of and #sp.of==2 and not sp.mode then sp.mode="intersect" end
            term.span=sp
            b:update()
        end
        local function slotMenu(slot)
            return function()
                local entries={}
                for _,c in ipairs(setChoices()) do entries[#entries+1]={c[1],function() setSlot(slot,c[2]) end} end
                entries[#entries+1]={T("SPAN_MAKE"),function()
                    S.OpenSpanMaker(b,function(id) setSlot(slot,{source=id}); if d:IsShown() then d:Refresh() end end)
                end}
                return entries
            end
        end
        d.of1=h.dropdown(d,14,-336,200,slotMenu("of1"))
        d.mode=h.button(d,"CALC_AND",220,-336,70,function()
            local sp=t().span
            if sp and sp.of and #sp.of==2 then sp.mode=sp.mode=="union" and "intersect" or "union"; b:update() end
        end)
        d.of2=h.dropdown(d,296,-336,130,slotMenu("of2"))
        h.label(d,"CALC_MINUS",14,-366)
        d.minus1=h.dropdown(d,14,-382,200,slotMenu("minus1"))
        d.minus2=h.dropdown(d,226,-382,200,slotMenu("minus2"))
        d.state=C.text(d,"small","muted")
        d.state:SetPoint("BOTTOMLEFT",14,46); d.state:SetPoint("RIGHT",-14,0); d.state:SetJustifyH("LEFT")
        d.done=Theme.CreateButton(d,T("CALC_DONE"),120,24,"primary",function() d:Hide() end)
        d.done:SetPoint("BOTTOMRIGHT",-14,12)
        d.unknown=Theme.CreateButton(d,T("CALC_UNKNOWN_ON"),236,24,"default",function()
            local term=t()
            if term.missingGroup then term.missingGroup=nil else term.missingGroup=T("CALC_UNKNOWN_LABEL") end
            b:update()
        end)
        d.unknown:SetPoint("BOTTOMLEFT",14,12)
        d.unknown:SetTip(T("TIP_CALC_UNKNOWN"))
        function d:Refresh()
            local term=t()
            self.titleText:SetText(T("CALC_TITLE",b.termIndex or 1))
            local pct=term.agg=="percentile"
            self.p:SetEnabled(pct)
            if pct and tonumber(self.p:GetText())~=(term.p or 90) then self.p:SetText(tostring(term.p or 90)) end
            for _,chip in ipairs(self.base) do chip:SetActive((chip.value or nil)==(term.derive or nil)) end
            self.clock:SetLabel(T("CALC_CLOCK_"..(term.clock or "off")))
            local of=term.of
            self.ofAgg:SetLabel(of and T("AGGN_"..of.agg) or T("CALC_OF_OFF"))
            self.ofField:SetEnabled(of~=nil and of.agg~="count")
            self.ofField:SetLabel(of and of.field and h.fieldName(of.field,term) or "–")
            self.ofGroup:SetEnabled(of~=nil)
            self.ofGroup:SetLabel(of and T("CALC_OF_GROUP",h.fieldName(of.group,term)) or "–")
            local grouped=b.view~="metric" and b.termIndex==1
            self.unknown:SetEnabled(S.BuilderOrdered(b) and b.termIndex==1 and builderGroup(b)~=nil)
            self.unknown:SetLabel(T(term.missingGroup and "CALC_UNKNOWN_OFF" or "CALC_UNKNOWN_ON"))
            local more=rawget(b,"moreGroups") or {}
            for i,dd in ipairs(self.groups) do
                dd:SetEnabled(grouped and (i==1 or more[1]~=nil))
                dd:SetLabel(more[i] and h.fieldName(more[i],b.terms[1]) or T("CALC_NONE"))
            end
            self.classWhich:SetLabel(tostring(self.classPart))
            self.classWhich:SetEnabled(grouped)
            local classes=rawget(b,"classes")
            self.classSet:SetEnabled(grouped); self.classOff:SetEnabled(grouped and classes~=nil and classes[self.classPart]~=nil)
            local cls=classes and classes[self.classPart]
            if cls and self.classText:GetText()=="" then
                self.classText:SetText(cls.step and tostring(cls.step) or table.concat(cls.bins,","))
            end
            local label,unit=T("CALC_RANGE_CARD"),nil
            for _,v in ipairs(CALC_RANGES) do
                if sameRange(v[1],term.range,v.unit) then label,unit=T(v[2],v.unit and term.range[v.unit] or 0),v.unit end
            end
            self.range:SetLabel(label)
            self.count:SetEnabled(unit~=nil)
            local n=unit and term.range[unit] or nil
            if tonumber(self.count:GetText() or "")~=n then self.count:SetText(n and tostring(n) or "") end
            local shiftable=type(term.range)=="table" and term.range.last~="session" and term.range.last~="all"
            self.shift:SetEnabled(shiftable)
            local shift=shiftable and term.range.shift or 0
            if tonumber(self.shift:GetText() or "")~=shift then self.shift:SetText(shiftable and tostring(shift) or "") end
            local sp=term.span
            local of,minus=sp and sp.of or {},sp and sp.minus or {}
            self.of1:SetLabel(self.setName(of[1]))
            self.of2:SetEnabled(of[1]~=nil); self.of2:SetLabel(self.setName(of[2]))
            self.mode:SetEnabled(of[2]~=nil)
            self.mode:SetLabel(T(sp and sp.mode=="union" and "CALC_OR" or "CALC_AND"))
            self.minus1:SetEnabled(of[1]~=nil); self.minus1:SetLabel(self.setName(minus[1]))
            self.minus2:SetEnabled(minus[1]~=nil); self.minus2:SetLabel(self.setName(minus[2]))
            local q=draftQuery(term,b.termIndex==1 and b.view~="metric" and builderGroup(b) or nil)
            local ok,why=Q.checkQuery(q)
            self.state:SetText(ok and T("CALC_OK") or T("CALC_BAD",tostring(why)))
        end
        b.calc=d
    end
    d:ClearAllPoints(); d:SetPoint("CENTER",b,"CENTER",0,0)
    d:Show(); d:Raise()
    d:Refresh()
    return d
end

function S.OpenComponentBuilder(mode)
    local Spec,Theme,C=ns.WorkspaceSpec,ns.Theme,ns.WorkspaceChrome
    local Provider,Q=ns.WorkspaceProvider,ns.WorkspaceQuery
    local b=S.componentBuilder
    -- R2-04: back from the import tab keeps everything already entered
    if b and (mode=="simple" or mode=="advanced") and rawget(b,"ready") then
        b.advanced=mode=="advanced"
        S.ShowWindowChild(b)
        b:update()
        return b
    end
    if not b then
        b=dialog(T("LIB_CREATE"),750,500)
        local function label(parent,key,x,y)
            local f=C.text(parent,"small","muted")
            f:SetPoint("TOPLEFT",x,y); f:SetText(T(key))
            return f
        end
        local function input(parent,x,y,w,limit)
            local edit=CreateFrame("EditBox",nil,parent,Theme.BACKDROP_TEMPLATE)
            Theme.ApplyBackdrop(edit,"dark","border")
            edit:SetPoint("TOPLEFT",x,y); edit:SetSize(w,24)
            edit:SetFontObject("GameFontHighlightSmall")
            edit:SetTextInsets(8,8,0,0); edit:SetAutoFocus(false); edit:SetMaxLetters(limit)
            edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
            edit:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
            return edit
        end
        local function dropdown(parent,x,y,w,choices)
            local button=C.dropdown(parent,w,function(self) S.BoardPopup(self,choices(self)) end)
            button:SetPoint("TOPLEFT",x,y)
            return button
        end
        local function button(parent,key,x,y,w,action)
            local frame=Theme.CreateButton(parent,T(key),w,23,"default",action)
            frame:SetPoint("TOPLEFT",x,y)
            return frame
        end
        local function term() return b.terms[b.termIndex] end
        local function sourceName(source)
            if Provider.isSpans(source) then return S.SpanSourceName(source) end
            return Provider.sources[source].label[lang()=="de" and 1 or 2]
        end
        local function fieldsOf(t)
            return Q.fields({source=t.source,joins=t.joins}) or {}
        end
        local function fieldName(field,t)
            local index,key=Q.linkField(field)
            if index then
                local link=(t or term()).joins and (t or term()).joins[index]
                if link then return index..". "..sourceName(link.source).." / "..Provider.fieldLabel(key,lang()) end
                return Provider.fieldLabel(key,lang())
            end
            return Provider.fieldLabel(field,lang())
        end
        local function filterLabel(filter)
            local op=filter[2]
            for _,o in ipairs(FILTER_OPS) do if o[1]==op then op=o[2] end end
            if filter[1]=="itemSubclass" and type(filter[3])=="number" then
                for _,f in ipairs(term().filters) do
                    if f[1]=="itemClass" and f[2]=="eq" and type(f[3])=="number" then
                        return fieldName(filter[1]).." "..op.." "..Provider.subclassLabel(f[3],filter[3],lang())
                    end
                end
            end
            if type(filter[3])=="table" and filter[3].var then
                return fieldName(filter[1]).." "..op.." "..(filter[3].var==ns.WorkspaceControls.ME and T("CREATE_ME") or T("CREATE_CONTROL",filter[3].var))
            end
            if type(filter[3])=="table" then
                local names={}
                for _,v in ipairs(filter[3]) do names[#names+1]=Provider.keyLabel(filter[1],v,lang()) end
                return fieldName(filter[1]).." "..op.." "..table.concat(names,", ")
            end
            return fieldName(filter[1]).." "..op.." "..Provider.keyLabel(filter[1],filter[3],lang())
        end
        -- R2-05/R2-06: field menus as topic tree with readable names
        local function fieldMenu(t,extra,allowed,pick)
            local entries={}
            local function item(field,name)
                if allowed and not allowed(field) then return end
                return {name or fieldName(field,t),function() pick(field) end}
            end
            for _,topic in ipairs(Provider.fieldTree(t.source,lang(),extra,Q.sourceFields(t.source))) do
                local list={}
                for _,f in ipairs(topic[2]) do list[#list+1]=item(f) end
                if #list>0 then
                    if topic[1] then entries[#entries+1]={topic[1],nil,true,sub=list}
                    else for _,e in ipairs(list) do entries[#entries+1]=e end end
                end
            end
            local fields=fieldsOf(t)
            for i,link in ipairs(t.joins or {}) do
                local list={}
                for _,key in ipairs(sortedKeys(Q.sourceFields(link.source))) do
                    local field="link"..i.."."..key
                    if fields[field] then list[#list+1]=item(field,Provider.fieldLabel(key,lang())) end
                end
                list[#list+1]=item("link"..i..".matched",Provider.fieldLabel("matched",lang()))
                if #list>0 then entries[#entries+1]={i..". "..sourceName(link.source),nil,true,sub=list} end
            end
            return entries
        end
        -- values of a field that occur in the recorded data, most frequent first
        local function valuesOf(t,field)
            if fieldsOf(t)[field][1]=="bool" then return {true,false} end
            local index,key=Q.linkField(field)
            local source=t.source
            if index then source,field=t.joins[index].source,key end
            local count,order={},{}
            if Provider.ensure then Provider.ensure() end
            for _,rec in ipairs(Provider.records(source) or {}) do
                local v=rec[field]
                if v~=nil and type(v)~="table" then
                    if not count[v] then count[v]=0; order[#order+1]=v end
                    count[v]=count[v]+1
                end
            end
            table.sort(order,function(x,y) if count[x]~=count[y] then return count[x]>count[y] end return tostring(x)<tostring(y) end)
            local out={}
            for i=1,math.min(#order,18) do out[i]=order[i] end
            return out
        end
        local function changeMode(id)
            if id=="import" then S.OpenImport(true); return end
            b.advanced=id=="advanced"
            b:update()
        end
        b.tabs=C.seg(b,{{"simple",T("CREATE_SIMPLE")},{"advanced",T("CREATE_ADVANCED")},{"import",T("CREATE_IMPORT")}},changeMode)
        b.tabs:SetPoint("TOPLEFT",14,-39)
        label(b,"B_NAME",14,-73)
        b.name=input(b,14,-88,402,Spec.MAX_TITLE)
        b.name:SetScript("OnTextChanged",function() if rawget(b,"ready") then b:drawPreview() end end)
        -- R2-01: every selector says what it is
        label(b,"B_VIEW",14,-115); label(b,"B_PERIOD",124,-115); label(b,"B_SCOPE",272,-115)
        b.kind=dropdown(b,14,-130,104,function()
            local entries={}
            for _,kind in ipairs({"metric","list","bar","histogram","line","scatter","boxplot","table","pie","timeline","map","heatmap","sankey","network","timer"}) do
                entries[#entries+1]={T(VIEW_NAMES[kind]),function()
                    if b.view~=kind then
                        b.view,b.template=kind,false
                        if kind=="heatmap" then
                            local value=ns.WorkspaceSimple.value(b.simpleValue)
                            if not value or not Q.checkHeatmap(value.query) then b.simpleValue="kills" end
                            b.simplePer="none"
                            if not Q.checkHeatmap(draftQuery(b.terms[1])) then b.terms[1]=operand("kills") end
                            b.termIndex=1
                        elseif kind=="histogram" then
                            local value=ns.WorkspaceSimple.value(b.simpleValue)
                            if not value or not (value.query.measure and value.query.measure.field) then b.simpleValue="gold" end
                            local fields=Q.fields(draftQuery(b.terms[1]))
                            local f=fields and fields[b.group]
                            if not f or f[1]~="int" and f[1]~="number" then
                                b.terms[1],b.group=operand("money"),"amount"
                            end
                            b.simplePer,b.termIndex="none",1
                        elseif kind=="sankey" or kind=="network" then
                            local flow=ns.WorkspaceSimple.toAdvanced("gold","none",kind)
                            b.simpleValue,b.simplePer,b.termIndex="gold","none",1
                            b.terms=flow.terms
                        elseif kind=="scatter" or kind=="boxplot" then
                            local value=ns.WorkspaceSimple.value(b.simpleValue)
                            if not value or not (value.query.measure and value.query.measure.field) then b.simpleValue="gold" end
                            local fields=Q.fields(draftQuery(b.terms[1]))
                            local f=fields and fields[b.terms[1].field]
                            if not f or f[1]~="int" and f[1]~="number" then
                                b.terms[1]=operand("money")
                                b.terms[1].field="amount"
                            end
                            b.group,b.simplePer,b.termIndex="t","none",1
                        end
                        b.item.parts=nil
                    end
                    b:update()
                end}
            end
            return entries
        end)
        b.period=dropdown(b,124,-130,142,function()
            local entries={}
            for _,range in ipairs(COMPONENT_RANGES) do
                entries[#entries+1]={T(range[2]),function() b.range=range[1]; b:update() end}
            end
            -- R4-35: periods set by a control of this workspace
            for _,c in ipairs(ns.WorkspaceControls.choices(workspaceSettings(),{now=true,number=true,time=true,stopwatch=true,select=true,cycle=true})) do
                local p=c[1]
                -- R4-230a: the run of a stopwatch, a chosen span or the place of a time slider
                local hows=p.control=="cycle" and (ns.WorkspaceControls.isPeriod(p) and {"last"} or {}) or p.control=="now" and {"since"} or p.control=="number" and {"minutes","hours","days"} or (p.control~="select" or p.span) and {"run"} or {}
                for _,how in ipairs(hows) do
                    entries[#entries+1]={T("RANGE_BY_"..how,c[2]),function() b.range=how..":"..p.var; b:update() end}
                end
            end
            return entries
        end)
        b.characters=dropdown(b,272,-130,144,function()
            local entries={}
            for _,scope in ipairs(BUILDER_SCOPES) do
                entries[#entries+1]={T(scope[2]),function() b.scope=scope[1]; b:update() end}
            end
            return entries
        end)

        local simple=CreateFrame("Frame",nil,b)
        simple:SetPoint("TOPLEFT",14,-167); simple:SetSize(402,240)
        b.simple=simple
        local function chooseTemplate(kind)
            local entries={}
            for _,entry in ipairs(Spec.list()) do
                local def=entry.def
                local eligible=kind=="value" and def.view=="metric" and not next(def.defs or {})
                    or kind~="value" and entry.origin=="builtin" and def.view==b.view
                if eligible then
                    local name=Spec.titleOf(def,nil,lang())
                    entries[#entries+1]={name,source=S.DefSource(def),function()
                        if kind=="value" then
                            if #b.values<ns.WorkspaceParts.MAX_VALUES-1 then b.values[#b.values+1]=def end
                        else
                            b.template=def
                            if b.name:GetText()=="" then b.name:SetText(name) end
                        end
                        b:update()
                    end}
                end
            end
            table.sort(entries,function(x,y) return x[1]<y[1] end)
            return S.SourceTree(entries)
        end
        -- R4-41: simple mode as a sentence "[value] [per/by]"; period, characters and display above
        local Simple=ns.WorkspaceSimple
        local function pickSimple(value,per)
            local before=Simple.title(b.simpleValue,b.simplePer,lang())
            b.simpleValue,b.simplePer=value,per
            local fits=false
            for _,p in ipairs(Simple.relations(value)) do if p.id==per then fits=true end end
            if not fits then b.simplePer="none" end
            local name=b.name:GetText()
            if name=="" or name==before then b.name:SetText(Simple.title(b.simpleValue,b.simplePer,lang())) end
            b.template=false
            b.item.parts=nil
            local body=Simple.build(b.simpleValue,b.simplePer,b.view)
            if body then b.view=body.view end
            b:update()
        end
        label(simple,"CREATE_VALUE",0,0)
        b.simpleValuePick=dropdown(simple,0,-16,196,function()
            local entries={}
            -- R4-43: values by topic
            for _,topic in ipairs(Simple.TOPICS) do
                local sub={}
                for _,v in ipairs(Simple.VALUES) do
                    local histogramField=v.query.measure and v.query.measure.field
                    if v.topic==topic.id and (b.view~="heatmap" or Q.checkHeatmap(v.query))
                        and (b.view~="histogram" and b.view~="scatter" and b.view~="boxplot" or histogramField)
                        and (b.view~="sankey" or v.query.source=="money") then
                        sub[#sub+1]={Simple.name(v,lang()),tip=function() return Simple.tip(v,lang()) end,
                            function() pickSimple(v.id,b.simplePer or "none") end}
                    end
                end
                if #sub>0 then entries[#entries+1]={Simple.name(topic,lang()),sub=sub} end
            end
            return entries
        end)
        -- R4-41: a map can show the live trail of the current area instead of the value
        b.liveButton=button(simple,"CREATE_LIVE_OFF",0,-212,260,function()
            local order={false,"path","pathcombat","all","layers"}
            local at=1
            for i,id in ipairs(order) do if id==(b.liveMap or false) then at=i end end
            b.liveMap=order[at%#order+1]
            b:update()
        end)
        label(simple,"CREATE_PER",202,0)
        b.simplePerPick=dropdown(simple,202,-16,200,function()
            local entries={}
            for _,p in ipairs(Simple.relations(b.simpleValue)) do
                entries[#entries+1]={Simple.name(p,lang()),function() pickSimple(b.simpleValue,p.id) end}
            end
            return entries
        end)
        label(simple,"CREATE_VALUES",0,-60)
        b.addValue=button(simple,"CREATE_ADD_VALUE",0,-78,105,function(self) S.BoardPopup(self,chooseTemplate("value")) end)
        button(simple,"CREATE_CLEAR",111,-78,85,function()
            b.values={}
            if b.item.parts then b.item.parts.values={} end
            b:update()
        end)
        -- R4-41: continue the sentence in the advanced mode (same logic, editable there)
        b.toAdvanced=button(simple,"CREATE_TO_ADVANCED",202,-78,200,function()
            local draft=b.simpleValue and Simple.toAdvanced(b.simpleValue,b.simplePer,b.view)
            if not draft then b.message:SetText(T("CREATE_PICK_VALUE")); return end
            b.terms,b.termIndex,b.group,b.perHour,b.view=draft.terms,1,draft.group,draft.perHour,draft.view
            if draft.view=="histogram" then
                b.group=draft.group.field
                b.histAdvancedBounds:SetText(b.histSimpleBounds:GetText())
            elseif draft.axes then
                b.group,b.terms[1].field=draft.axes.x,draft.axes.y
            end
            b.liveMap=false
            b.advanced=true
            b:update()
        end)
        b.valueText=C.text(simple,"small","text")
        b.valueText:SetPoint("TOPLEFT",0,-112); b.valueText:SetPoint("RIGHT",0,0)
        b.valueText:SetJustifyH("LEFT")
        -- R4-32: own map cut (map ID and a rectangle in game coordinates), like "mapCut" for an AI
        b.cutRow=CreateFrame("Frame",nil,simple)
        b.cutRow:SetPoint("TOPLEFT",0,-134); b.cutRow:SetSize(402,72)
        local cutLabel=label(b.cutRow,"CREATE_CUT",0,0)
        cutLabel:SetPoint("RIGHT",b.cutRow,"RIGHT",0,0); cutLabel:SetJustifyH("LEFT")
        b.cutFields={}
        for i,w in ipairs({62,44,44,44,44}) do
            local x=i==1 and 0 or 68+(i-2)*48
            local edit=input(b.cutRow,x,-16,w,i==1 and 9 or 5)
            edit:SetScript("OnTextChanged",function() if rawget(b,"ready") then b:drawPreview() end end)
            b.cutFields[i]=edit
        end
        b.cutHere=button(b.cutRow,"CREATE_CUT_HERE",264,-16,80,function()
            local id=ns.WorkspaceMapView.playerMap()
            if id then b.cutFields[1]:SetText(tostring(id)) end
            b:drawPreview()
        end)
        b.cutClear=button(b.cutRow,"CREATE_CUT_CLEAR",348,-16,54,function()
            for _,f in ipairs(b.cutFields) do f:SetText("") end
            b:drawPreview()
        end)
        b.cutClear:SetLabel("×")
        b.histSimpleLabel=label(simple,"HIST_BOUNDS",0,-142)
        b.histSimpleBounds=input(simple,0,-160,260,140)
        b.histSimpleBounds:SetScript("OnTextChanged",function() if rawget(b,"ready") then b:drawPreview() end end)
        b.cutState=C.text(b.cutRow,"small","muted")
        b.cutState:SetPoint("TOPLEFT",0,-46); b.cutState:SetPoint("RIGHT",b.cutRow,"RIGHT",0,0)
        b.cutState:SetJustifyH("LEFT")

        -- E01/E02: a stopwatch has no data source; it is set up here (in both modes)
        local timerPanel=CreateFrame("Frame",nil,b)
        timerPanel:SetPoint("TOPLEFT",14,-165); timerPanel:SetSize(402,244)
        b.timerPanel=timerPanel
        b.timerAuto={}
        local hint=C.text(timerPanel,"small","muted")
        hint:SetPoint("TOPLEFT",0,0); hint:SetPoint("RIGHT",0,0); hint:SetJustifyH("LEFT"); hint:SetText(T("TIMER_HINT"))
        label(timerPanel,"TIMER_CATEGORY",0,-46)
        b.timerCategory=input(timerPanel,0,-62,190,40)
        b.timerCategory:SetScript("OnTextChanged",function() if rawget(b,"ready") then b:drawPreview() end end)
        label(timerPanel,"TIMER_IDLE_LABEL",0,-96)
        b.timerIdle=input(timerPanel,0,-112,60,3)
        b.timerIdle:SetScript("OnTextChanged",function(self)
            local n=tonumber(self:GetText())
            b.timerAuto.idle=n and n>=1 and n<=120 and n==math.floor(n) and n*60 or nil
            if not b.timerAuto.idle then b.timerAuto.resume=nil end
            b:update()
        end)
        b.timerResume=dropdown(timerPanel,70,-112,200,function()
            local entries={}
            for _,v in ipairs({{false,"TIMER_RESUME_NONE"},{"activity","TIMER_RESUME_ACTIVITY"},{"combat","TIMER_RESUME_COMBAT"}}) do
                entries[#entries+1]={T(v[2]),function() b.timerAuto.resume=v[1] or nil; b:update() end}
            end
            return entries
        end)
        b.timerZone=S.Chip(timerPanel,T("TIMER_ZONE"),function()
            b.timerAuto.zone=not b.timerAuto.zone or nil
            b:update()
        end,260)
        b.timerZone:SetPoint("TOPLEFT",0,-150)
        local use=C.text(timerPanel,"meta","muted")
        use:SetPoint("TOPLEFT",0,-186); use:SetPoint("RIGHT",0,0); use:SetJustifyH("LEFT"); use:SetText(T("TIMER_USE"))
        timerPanel:Hide()

        local advanced=CreateFrame("Frame",nil,b)
        advanced:SetPoint("TOPLEFT",14,-165); advanced:SetSize(402,244)
        b.advancedPanel=advanced
        b.term=dropdown(advanced,0,0,124,function()
            local entries={}
            for i,v in ipairs(b.terms) do
                entries[#entries+1]={T("CREATE_TERM",i).." · "..sourceName(v.source),function()
                    b.termIndex=i; b:update()
                end}
            end
            return entries
        end)
        b.addTerm=button(advanced,"CREATE_TERMS_ADD",130,0,104,function()
            if #b.terms>=8 then return end
            b.terms[#b.terms+1]=operand()
            b.termIndex=#b.terms
            b:update()
        end)
        b.removeTerm=button(advanced,"CREATE_REMOVE",240,0,82,function()
            if b.termIndex<=1 then return end
            table.remove(b.terms,b.termIndex)
            b.termIndex=math.min(b.termIndex,#b.terms)
            b:update()
        end)
        b.operation=dropdown(advanced,328,0,74,function()
            local entries={}
            for _,op in ipairs(OPERATORS) do
                entries[#entries+1]={op[2],function() term().op=op[1]; b:update() end}
            end
            return entries
        end)
        -- R4-40 (owner 13.12.2026, "wie SQL"): the logic in numbered steps, the display stays apart above:
        -- 1 data (FROM, JOIN), 2 filter (WHERE), 3 calculate and group, 4 order (ORDER BY, LIMIT), 5 controls
        local step={}
        b.steps,b.stepChips,b.step=step,{},1
        for i=1,5 do
            step[i]=CreateFrame("Frame",nil,advanced)
            step[i]:SetPoint("TOPLEFT",0,-72); step[i]:SetSize(402,172)
            b.stepChips[i]=S.Chip(advanced,i.." "..T("STEP_"..i),function() b.step=i; b:update() end,78)
            b.stepChips[i]:SetPoint("TOPLEFT",(i-1)*81,-27)
        end
        b.stepHint=C.text(advanced,"small","muted")
        b.stepHint:SetPoint("TOPLEFT",0,-53); b.stepHint:SetPoint("RIGHT",0,0); b.stepHint:SetJustifyH("LEFT")
        label(step[1],"CREATE_SOURCE",0,0)
        label(step[1],"STEP_JOIN",206,0)
        -- a page that prepared a source opens the builder with it
        function b:useSource(source,group)
            self.advanced,self.view,self.group=true,"table",group
            self.terms,self.termIndex={operand(source)},1
            self.filterField=nil
            self:update()
        end
        b.dataSource=dropdown(step[1],0,-15,196,function()
            local entries={}
            for _,source in ipairs(plainSources()) do
                local numeric
                if b.view=="histogram" or b.view=="scatter" or b.view=="boxplot" then
                    local fields=fieldsOf(operand(source))
                    for _,key in ipairs(sortedKeys(fields)) do
                        local f=fields[key]
                        if f[1]=="int" or f[1]=="number" then numeric=key; break end
                    end
                end
                if (b.view~="heatmap" or Q.checkHeatmap({source=source,measure={agg="count"}}))
                    and (b.view~="histogram" and b.view~="scatter" and b.view~="boxplot" or numeric) then
                    entries[#entries+1]={sourceName(source),source=source,tip=function() return Provider.sourceTip(source,lang()) end,function()
                        local op=term().op
                        b.terms[b.termIndex]=operand(source)
                        term().op=op
                        if b.view=="scatter" or b.view=="boxplot" then
                            term().field,b.group=numeric,"t"
                        elseif b.termIndex==1 then b.group=numeric or "day" end
                        b.filterField=nil
                        b:update()
                    end}
                end
            end
            table.sort(entries,function(x,y) return x[1]<y[1] end)
            local list=S.SourceTree(entries)
            if b.view=="heatmap" or b.view=="histogram" then return list end
            -- R4-103: the ready values under plain names; they fill source, calculation and filter at once
            if S.BuilderOrdered(b) or b.view=="metric" then
                local topics={}
                for _,topic in ipairs(ns.WorkspaceSimple.TOPICS) do
                    local sub={}
                    for _,v in ipairs(ns.WorkspaceSimple.VALUES) do
                        if v.topic==topic.id then
                            sub[#sub+1]={ns.WorkspaceSimple.name(v,lang()),tip=function() return ns.WorkspaceSimple.tip(v,lang()) end,function()
                                local t=operand(v.query.source)
                                local m=v.query.measure
                                t.op=term().op
                                if m then t.agg,t.field=m.agg,m.field else t.agg,t.field="count",nil end
                                t.filters=Spec.copy(v.query.where or {})
                                b.terms[b.termIndex]=t
                                if b.termIndex==1 then b.group="day" end
                                b.filterField=nil
                                b:update()
                            end}
                        end
                    end
                    if #sub>0 then topics[#topics+1]={ns.WorkspaceSimple.name(topic,lang()),nil,true,sub=sub} end
                end
                table.insert(list,1,{T("STEP_READY"),nil,true,tip=T("TIP_STEP_READY"),sub=topics})
            end
            -- Paket 4b: derived spans as a data source
            list[#list+1]={T("SPAN_MAKE"),function()
                S.OpenSpanMaker(b,function(id)
                    local op=term().op
                    b.terms[b.termIndex]=operand(id)
                    term().op=op
                    if b.termIndex==1 then b.group="day" end
                    b.filterField=nil
                    b:update()
                end)
            end}
            return list
        end)
        b.aggLabel=label(step[3],"CREATE_AGG",0,0)
        b.agg=dropdown(step[3],0,-15,130,function()
            local entries,t={},term()
            local check=b.view=="heatmap" and Q.checkHeatmap or Q.checkQuery
            for _,agg in ipairs(AGGREGATIONS) do
                local query={source=t.source,joins=t.joins,measure={agg=agg,p=agg=="percentile" and 50 or nil}}
                local possible=check(query)
                if not possible then
                    for _,field in ipairs(sortedKeys(fieldsOf(t))) do
                        query.measure.field=field
                        if check(query) then possible=true; break end
                    end
                end
                if possible then
                    entries[#entries+1]={T("AGGN_"..agg),function()
                        t.agg,t.field=agg,query.measure.field
                        if agg=="percentile" and not t.p then t.p=90 end
                        b:update()
                    end}
                end
            end
            return entries
        end)
        b.measureLabel=label(step[3],"CREATE_FIELD",136,0)
        b.measureField=dropdown(step[3],136,-15,130,function()
            local t=term()
            if b.view=="scatter" or b.view=="boxplot" then
                return fieldMenu(t,nil,function(key)
                    local f=fieldsOf(t)[key]
                    return f and (f[1]=="int" or f[1]=="number")
                end,function(key) t.field=key; b:update() end)
            end
            return fieldMenu(t,nil,function(field) return Q.checkQuery({source=t.source,joins=t.joins,measure={agg=t.agg,field=field}}) end,
                function(field) t.field=field; b:update() end)
        end)
        b.groupLabel=label(step[3],"CREATE_GROUP",272,0)
        b.groupPick=dropdown(step[3],272,-15,130,function()
            if b.view=="histogram" or b.view=="scatter" then
                return fieldMenu(b.terms[1],nil,function(key)
                    local f=fieldsOf(b.terms[1])[key]
                    return f and (f[1]=="int" or f[1]=="number")
                end,function(key) b.group=key; b:update() end)
            end
            return fieldMenu(b.terms[1],TIME_GROUPS,function(key) return Q.checkQuery(draftQuery(b.terms[1],key)) end,
                function(key) b.group=key; b:update() end)
        end)
        b.histAdvancedLabel=label(step[3],"HIST_BOUNDS",0,0)
        b.histAdvancedBounds=input(step[3],0,-15,262,140)
        b.histAdvancedBounds:SetScript("OnTextChanged",function() if rawget(b,"ready") then b:drawPreview() end end)
        label(step[2],"CREATE_FILTER",0,0)
        b.filterFieldPick=dropdown(step[2],0,-15,120,function()
            return fieldMenu(term(),nil,nil,function(key)
                if b.filterField~=key then b.filterPicked=nil; b.filterInList={}; b.filterValue:SetText("") end
                b.filterField=key; b:update()
            end)
        end)
        b.filterOpPick=dropdown(step[2],126,-15,74,function()
            local entries={}
            for _,op in ipairs(FILTER_OPS) do
                entries[#entries+1]={op[2],function()
                    if b.filterOp~=op[1] then b.filterInList={}; b.filterPicked=nil; b.filterValue:SetText("") end
                    b.filterOp=op[1]; b.filterOpPick:SetLabel(op[2]); b:update()
                end}
            end
            return entries
        end)
        -- R4-41 (owner 13.12.2026): values with a fixed set (cause, zone, item, yes/no …) are only picked from a
        -- list, never typed; typing stays for free values: numbers and "contains". Numbers also offer a list.
        local function typeable()
            local field=b.filterField and fieldsOf(term())[b.filterField]
            if not field or b.filterOp=="in" then return false end
            return b.filterOp=="contains" or field[1]=="int" or field[1]=="number"
        end
        local function valueName(v) return Provider.keyLabel(b.filterField,v,lang(),term() and term().source) end
        local function inListText()
            local names={}
            for _,v in ipairs(b.filterInList) do names[#names+1]=valueName(v) end
            return table.concat(names,", ")
        end
        local function pickValue(v,text)
            if b.filterOp=="in" then
                local at
                for i,known in ipairs(b.filterInList) do if known==v then at=i end end
                if at then table.remove(b.filterInList,at) elseif #b.filterInList<16 then b.filterInList[#b.filterInList+1]=v end
            else
                b.filterPicked,b.filterPickedText=v,text
                b.filterValue:SetText(text)
            end
            b:update()
        end
        local function valueMenu()
            local entries={}
            local field=b.filterField
            -- R4-41: an item type is picked by name within its class; picking it also filters the class
            if field=="itemSubclass" and not Q.linkField(field) and b.filterOp~="in" then
                local count,order={},{}
                for _,rec in ipairs(Provider.records(term().source) or {}) do
                    if rec.itemClass and rec.itemSubclass then
                        local k=rec.itemClass..":"..rec.itemSubclass
                        if not count[k] then count[k]=0; order[#order+1]={rec.itemClass,rec.itemSubclass,k} end
                        count[k]=count[k]+1
                    end
                end
                table.sort(order,function(x,y) if count[x[3]]~=count[y[3]] then return count[x[3]]>count[y[3]] end return x[3]<y[3] end)
                for n,pair in ipairs(order) do
                    if n>18 then break end
                    local text=Provider.subclassLabel(pair[1],pair[2],lang()).." ("..Provider.keyLabel("itemClass",pair[1],lang())..")"
                    entries[#entries+1]={text,function()
                        local t=term()
                        local has=false
                        for _,f in ipairs(t.filters) do if f[1]=="itemClass" then has=true end end
                        if not has and #t.filters<15 then t.filters[#t.filters+1]={"itemClass","eq",pair[1]} end
                        pickValue(pair[2],text)
                    end}
                end
                if #entries==0 then entries[1]={T("CREATE_NO_VALUES"),nil,false} end
                return entries
            end
            local values=field and valuesOf(term(),field) or {}
            local kind=field and fieldsOf(term())[field]
            if kind and (kind[1]=="int" or kind[1]=="number") then table.sort(values) end
            for _,v in ipairs(values) do
                local text=valueName(v)
                local chosen=false
                if b.filterOp=="in" then for _,known in ipairs(b.filterInList) do if known==v then chosen=true end end end
                entries[#entries+1]={(chosen and S.CHECK_MARK.." " or "")..text,function() pickValue(v,text) end}
            end
            -- R4-217: the own character by name, whoever is played
            if kind and kind[1]=="text" and (b.filterOp=="eq" or b.filterOp=="ne") then
                entries[#entries+1]={T("CREATE_ME"),function() pickValue({var=ns.WorkspaceControls.ME},T("CREATE_ME")) end}
            end
            -- R4-35: compare with the value of a control, so one switch or list steers several components
            if field and b.filterOp~="in" then
                for _,c in ipairs(ns.WorkspaceControls.choices(workspaceSettings(),{cycle=true,number=true,text=true,switch=true,select=true})) do
                    local value={var=c[1].var}
                    entries[#entries+1]={T("CREATE_CONTROL",c[2]),function() pickValue(value,T("CREATE_CONTROL",c[2])) end}
                end
            end
            if #entries==0 then entries[1]={T("CREATE_NO_VALUES"),nil,false} end
            return entries
        end
        b.filterInList={}
        -- free values: typed, with a list of values that occur ("…")
        b.filterValue=input(step[2],206,-15,94,80)
        b.filterValue:SetScript("OnTextChanged",function(self)
            if rawget(b,"filterPicked")~=nil and self:GetText()~=rawget(b,"filterPickedText") then b.filterPicked=nil end
        end)
        b.filterPick=dropdown(step[2],304,-15,26,valueMenu)
        b.filterPick:SetLabel("…")
        -- fixed values: one list button in the same place
        b.filterChoice=dropdown(step[2],206,-15,124,valueMenu)
        b.addFilter=button(step[2],"CREATE_FILTER_ADD",334,-15,68,function()
            local t=term()
            local field=fieldsOf(t)[b.filterField]
            if not field or #t.filters>=16 then return end
            local free=typeable()
            local raw=free and b.filterValue:GetText() or ""
            if b.filterOp=="in" then
                local list={}
                for _,v in ipairs(b.filterInList) do list[#list+1]=v end
                if #list==0 or #list>16 then b.message:SetText(T("CREATE_FILTER_PICK")); return end
                t.filters[#t.filters+1]={b.filterField,"in",list}
                b.filterInList={}
                b.filterPicked=nil
                b.filterValue:SetText("")
                b:update()
                return
            end
            local value
            if rawget(b,"filterPicked")~=nil and (not free or raw==rawget(b,"filterPickedText")) then value=b.filterPicked; raw=tostring(value)
            elseif free then value=filterValue(raw,field[1],(b.filterOp=="eq" or b.filterOp=="ne" or b.filterOp=="contains") and Provider.nameUnit(b.filterField,t.source)) end
            if value==nil and not free then b.message:SetText(T("CREATE_FILTER_PICK")); return end
            if value==nil or raw=="" or raw:find("[\1-\31]") or raw:find("|",1,true) then
                b.message:SetText(T("CREATE_FILTER_BAD")); return
            end
            t.filters[#t.filters+1]={b.filterField,b.filterOp,value}
            b.filterPicked=nil
            b.filterValue:SetText("")
            b:update()
        end)
        b.filterTypeable=typeable
        b.filterInText=inListText
        label(step[2],"CREATE_FILTERS",0,-50)
        b.removeFilter=dropdown(step[2],0,-65,402,function()
            local entries={}
            for i,filter in ipairs(term().filters) do
                entries[#entries+1]={T("CREATE_REMOVE").." · "..filterLabel(filter),function()
                    table.remove(term().filters,i); b:update()
                end}
            end
            return entries
        end)

        b.advancedAddValue=button(step[3],"CREATE_ADD_VALUE",0,-48,105,function(self)
            S.BoardPopup(self,chooseTemplate("value"))
        end)
        button(step[3],"CREATE_CLEAR",111,-48,85,function()
            b.values={}
            if b.item.parts then b.item.parts.values={} end
            b:update()
        end)
        local function addJoinKey(anchor,t,index)
            local target=index and t.joins[index]
            local fields=fieldsOf(t)
            local function leftAllowed(field)
                local linkIndex,key=Q.linkField(field)
                if target and linkIndex and linkIndex>=index then return false end
                return Q.linkCompatible(key or field,fields[field],key or field,fields[field])
            end
            S.BoardPopup(anchor,fieldMenu(t,nil,leftAllowed,function(left)
                local _,key=Q.linkField(left)
                local function chooseSource(id)
                    local rhs=Q.sourceFields(id)
                    local function compatible(right)
                        if target then
                            for _,pair in ipairs(Q.linkKeysOf(target)) do
                                if pair[1]==left and pair[2]==right then return false end
                            end
                        end
                        return Q.linkCompatible(key or left,fields[left],right,rhs[right])
                    end
                    local function pick()
                        S.BoardPopup(anchor,fieldMenu({source=id},nil,compatible,function(right)
                            if target then
                                target.on=Q.linkKeysOf(target)
                                target.left,target.right=nil,nil
                                target.on[#target.on+1]={left,right}
                            else
                                t.joins=t.joins or {}
                                t.joins[#t.joins+1]={source=id,left=left,right=right}
                            end
                            b:update()
                        end))
                    end
                    for right in pairs(rhs) do if compatible(right) then return pick end end
                end
                if target then
                    local pick=chooseSource(target.source)
                    if pick then pick() end
                else
                    local entries={}
                    for _,id in ipairs(plainSources()) do
                        local pick=chooseSource(id)
                        if pick then entries[#entries+1]={sourceName(id),source=id,pick} end
                    end
                    S.BoardPopup(anchor,S.SourceTree(entries))
                end
            end))
        end
        -- R4-41: per hour (metric) and valuation of loot (loot source)
        b.perHourButton=button(step[3],"CREATE_PER_HOUR_OFF",0,-98,140,function()
            b.perHour=not b.perHour
            b:update()
        end)
        b.valuationPick=dropdown(step[3],146,-98,256,function()
            local entries={{T("CREATE_VAL_DEFAULT"),function() term().valuation=nil; b:update() end}}
            for _,v in ipairs(ns.WorkspaceSimple.VALUATIONS) do
                entries[#entries+1]={ns.WorkspaceSimple.name(v,lang()),function() term().valuation=v.id; b:update() end}
            end
            for _,c in ipairs(ns.WorkspaceControls.choices(workspaceSettings(),{cycle=true})) do
                entries[#entries+1]={T("CREATE_CONTROL",c[2]),function() term().valuation="var:"..c[1].var; b:update() end}
            end
            return entries
        end)
        -- E07-E11, E29: the further calculation in its own small window
        b.more=button(step[3],"CREATE_MORE",202,-48,200,function(self)
            if b.view~="network" then S.OpenCalc(b); return end
            local entries={}
            for _,option in ipairs({{"size","NET_SIZE",{"weight","degree","uniform"}},
                {"strength","NET_STRENGTH",{"weight","uniform"}},{"color","NET_COLOR",{"weight","uniform"}},
                {"labels","NET_LABELS",{"auto","always","hover"}}}) do
                local choices={}
                for _,mode in ipairs(option[3]) do
                    choices[#choices+1]={T("NET_"..mode),function() b.networkStyle[option[1]]=mode; b:drawPreview() end}
                end
                entries[#entries+1]={T(option[2]),sub=choices}
            end
            S.BoardPopup(self,entries)
        end)
        b.more:SetTip(T("TIP_CREATE_MORE"))
        b.helpers={fieldMenu=fieldMenu,fieldName=fieldName,fieldsOf=fieldsOf,dropdown=dropdown,button=button,input=input,label=label,term=term}
        b.joins=dropdown(step[1],206,-15,196,function(anchor)
            local t=term()
            local room=b.view~="map" and #(t.joins or {})<Q.MAX_JOINS
            local entries={{T("CREATE_JOIN_ADD"),function() addJoinKey(anchor,t) end,room}}
            -- E04-E06 (Paket 4): links by time instead of equal values
            local timeSources={}
            if room then
                for _,id in ipairs(plainSources()) do
                    local kinds={}
                    for _,kind in ipairs(TIME_LINK_KINDS) do
                        local link={source=id,time=kind[1],within=kind[3]}
                        local joins={}
                        for j,l in ipairs(t.joins or {}) do joins[j]=l end
                        joins[#joins+1]=link
                        if Q.checkQuery({source=t.source,joins=joins}) then
                            kinds[#kinds+1]={T(kind[2]),function()
                                t.joins=t.joins or {}
                                t.joins[#t.joins+1]={source=id,time=kind[1],within=kind[3]}
                                b:update()
                            end}
                        end
                    end
                    if #kinds>0 then timeSources[#timeSources+1]={sourceName(id),nil,true,sub=kinds,source=id} end
                end
                table.sort(timeSources,function(x,y) return x[1]<y[1] end)
            end
            local timeList=#timeSources>0 and S.SourceTree(timeSources) or {}
            if room then
                table.insert(timeList,1,{T("SPAN_MAKE"),function()
                    S.OpenSpanMaker(b,function(id)
                        local base=Q.isIntervalSource(t.source)
                        t.joins=t.joins or {}
                        t.joins[#t.joins+1]={source=id,time=base and "overlap" or "during"}
                        b:update()
                    end)
                end})
            end
            entries[#entries+1]={T("CREATE_JOIN_TIME"),nil,#timeList>0,sub=timeList}
            for i,link in ipairs(t.joins or {}) do
                local keys=Q.linkKeysOf(link)
                local actions={
                    {T(link.mode=="left" and "CREATE_JOIN_INNER" or "CREATE_JOIN_KEEP"),function()
                        link.mode=link.mode=="left" and "inner" or "left"
                        b:update()
                    end},
                    {T("CREATE_JOIN_ADD_KEY"),function() addJoinKey(anchor,t,i) end,#keys<Q.MAX_JOIN_KEYS},
                }
                if link.time then
                    -- the time kind and the window can be changed afterwards
                    local kinds,windows={},{}
                    for _,kind in ipairs(TIME_LINK_KINDS) do
                        local try={source=link.source,time=kind[1],within=kind[3]}
                        if (link.time=="asof" or link.time=="before" or link.time=="after") and (kind[1]=="before" or kind[1]=="after" or kind[1]=="asof") then
                            try.within=link.within or kind[3]
                        end
                        local joins={}
                        for j,l in ipairs(t.joins) do joins[j]=(j==i) and try or l end
                        kinds[#kinds+1]={(link.time==kind[1] and S.CHECK_MARK.." " or "")..T(kind[2]),function()
                            link.time,link.within=try.time,try.within
                            b:update()
                        end,Q.checkQuery({source=t.source,joins=joins})~=nil}
                    end
                    actions[#actions+1]={T("CREATE_JOIN_KIND"),nil,true,sub=kinds}
                    -- S02: each pair once (no A+A, not A+B and B+A); by a field both sources have
                    local own,other=fieldsOf({source=t.source}),Q.sourceFields(link.source)
                    local uniq={{(link.unique==nil and S.CHECK_MARK.." " or "")..T("CREATE_UNIQUE_OFF"),function() link.unique=nil; b:update() end}}
                    for _,f in ipairs(sortedKeys(own)) do
                        if other[f] and #uniq<16 then
                            uniq[#uniq+1]={(link.unique==f and S.CHECK_MARK.." " or "")..fieldName(f),function() link.unique=f; b:update() end}
                        end
                    end
                    actions[#actions+1]={T("CREATE_UNIQUE",link.unique and fieldName(link.unique) or T("CREATE_UNIQUE_OFF")),nil,true,sub=uniq}
                    if link.time~="during" and link.time~="overlap" then
                        if link.time=="asof" then
                            windows[#windows+1]={(link.within==nil and S.CHECK_MARK.." " or "")..T("CREATE_WITHIN_ANY"),function() link.within=nil; b:update() end}
                        end
                        for _,sec in ipairs(TIME_WINDOWS) do
                            windows[#windows+1]={(link.within==sec and S.CHECK_MARK.." " or "")..format("seconds",sec),function() link.within=sec; b:update() end}
                        end
                        actions[#actions+1]={T("CREATE_WITHIN",link.within and format("seconds",link.within) or T("CREATE_WITHIN_ANY")),nil,true,sub=windows}
                    end
                end
                for k,pair in ipairs(keys) do
                    local name=fieldName(pair[1],t).." = "..Provider.fieldLabel(pair[2],lang())
                    actions[#actions+1]={name,nil,true,sub={{T("CREATE_JOIN_DROP_KEY",k),function()
                        link.on=Q.linkKeysOf(link)
                        link.left,link.right=nil,nil
                        table.remove(link.on,k)
                        if #link.on==0 then link.on=nil end
                        b:update()
                    end,#keys>1 or link.time~=nil}}}
                end
                actions[#actions+1]={T("CREATE_JOIN_REMOVE",i),function()
                    for j=#t.joins,i,-1 do t.joins[j]=nil end
                    if #t.joins==0 then t.joins=nil end
                    local fields=fieldsOf(t)
                    for j=#t.filters,1,-1 do if not fields[t.filters[j][1]] then table.remove(t.filters,j) end end
                    if t.field and not fields[t.field] then t.agg,t.field=Q.defaultMeasure(t.source),nil end
                    if t==b.terms[1] and Q.linkField(b.group) and not fields[b.group] then b.group="day" end
                    b:update()
                end}
                local kindName
                for _,kind in ipairs(TIME_LINK_KINDS) do if kind[1]==link.time then kindName=T(kind[2]) end end
                entries[#entries+1]={i..". "..sourceName(link.source)..(kindName and " ("..kindName..")" or ""),nil,true,sub=actions}
            end
            return entries
        end)
        b.advancedValueText=C.text(step[3],"small","text")
        b.advancedValueText:SetPoint("TOPLEFT",0,-76); b.advancedValueText:SetPoint("RIGHT",0,0)
        b.flowPanel=CreateFrame("Frame",nil,step[3])
        b.flowPanel:SetPoint("TOPLEFT",0,-128); b.flowPanel:SetSize(402,40)
        label(b.flowPanel,"FLOW_FROM",0,0)
        label(b.flowPanel,"FLOW_TO",160,0)
        b.flowFrom=input(b.flowPanel,0,-15,152,80)
        b.flowTo=input(b.flowPanel,160,-15,152,80)
        b.flowStage=button(b.flowPanel,"FLOW_STAGE",320,-15,82,function()
            local current=term()
            current.flow=current.flow or {}
            current.flow.stage=(current.flow.stage or 1)%ns.WorkspaceQuery.FLOW_STAGES+1
            b:update()
        end)
        local function changeEndpoint(key,field)
            if rawget(b,"ready") and not rawget(b,"updatingFlow") then
                local current=term()
                current.flow=current.flow or {}
                current.flow[key]=field:GetText()
                b:drawPreview()
            end
        end
        b.flowFrom:SetScript("OnTextChanged",function(field) changeEndpoint("from",field) end)
        b.flowTo:SetScript("OnTextChanged",function(field) changeEndpoint("to",field) end)
        b.advancedValueText:SetJustifyH("LEFT")
        -- step 4: order and number of rows
        label(step[4],"STEP_SORT",0,0)
        b.sortPick=dropdown(step[4],0,-15,196,function()
            local entries={}
            for _,how in ipairs({false,"value","asc","key","newest"}) do
                entries[#entries+1]={T("SORT_"..tostring(how or "auto")),function() b.sort=how; b:update() end}
            end
            return entries
        end)
        label(step[4],"STEP_LIMIT",206,0)
        b.limitField=input(step[4],206,-15,60,3)
        b.limitField:SetScript("OnTextChanged",function() if rawget(b,"ready") then b:drawPreview() end end)
        b.orderNote=C.text(step[4],"small","muted")
        b.orderNote:SetPoint("TOPLEFT",0,-50); b.orderNote:SetPoint("RIGHT",0,0); b.orderNote:SetJustifyH("LEFT")
        b.orderNote:SetText(T("STEP_NO_ORDER"))
        -- step 5: controls of this workspace; new ones come as a component of their own
        b.controlNew=dropdown(step[5],0,0,196,function()
            local entries={}
            for _,kind in ipairs(ns.WorkspaceCanvas.NEW_CONTROLS) do
                entries[#entries+1]={T("PIECE_NEW_"..kind),function() S.NewControlPanel(kind); b:update() end}
            end
            return entries
        end)
        b.controlNew:SetLabel(T("STEP_CONTROL_NEW"))
        b.controlText=C.text(step[5],"small","text")
        b.controlText:SetPoint("TOPLEFT",0,-32); b.controlText:SetPoint("RIGHT",0,0); b.controlText:SetJustifyH("LEFT")
        if b.controlText.SetWordWrap then b.controlText:SetWordWrap(true) end

        label(b,"CREATE_PREVIEW",433,-73)
        local surface=Theme.CreatePanel(b,"dark","border")
        surface:SetPoint("TOPLEFT",433,-91); surface:SetSize(303,234)
        b.previewCards={}
        b.context={content=surface,noPartBar=true,editing=true,redraw=function() b:drawPreview() end}
        button(b,"PARTS_TEXT",433,-335,70,function() S.AddPartLabel(b.context.partCard) end)
        button(b,"PARTS_ARROW",506,-335,71,function()
            local card=b.context.partCard
            if not card then return end
            if ns.WorkspaceParts.addArrow(card.item,card.kind,card.anchor.w,card.anchor.h,card.def) then b:drawPreview() end
        end)
        button(b,"PARTS_ELEMENTS",580,-335,77,function(self) S.OpenPartElements(b.context.partCard,self) end)
        -- R4-41: the result as a table, whatever display is chosen (lists, bars, lines)
        -- R4-71: top right beside the heading; at the bottom it covered „Form“
        b.previewTableButton=button(b,"PREVIEW_AS_TABLE",646,-66,90,function()
            b.previewTable=not b.previewTable
            b:drawPreview()
        end)
        button(b,"PARTS_SHAPE",660,-335,75,function(self) S.OpenPartShapes(b.context.partCard,self) end)
        b.message=C.text(b,"small","muted")
        b.message:SetPoint("BOTTOMLEFT",14,47); b.message:SetPoint("RIGHT",-14,0); b.message:SetJustifyH("LEFT")
        -- R4-41: the definition in plain words, literally; a sentence that makes no sense means a component that makes none
        b.sentence=C.text(b,"small","text")
        b.sentence:SetPoint("BOTTOMLEFT",14,66); b.sentence:SetPoint("RIGHT",-14,0); b.sentence:SetJustifyH("LEFT")
        if b.sentence.SetWordWrap then b.sentence:SetWordWrap(true) end
        if b.sentence.SetMaxLines then b.sentence:SetMaxLines(2) end
        function b:drawPreview()
            local def,errors=componentDefinition(self,true)
            local cut=self.view=="map" and S.BuilderCut(self)
            if cut then
                self.cutState:SetText(T("CREATE_CUT_STATE",cut.map,cut.box and T("CREATE_CUT_AREA",cut.box[1],cut.box[3],cut.box[2],cut.box[4]) or T("CREATE_CUT_WHOLE")))
            else self.cutState:SetText("") end
            self.sentence:SetText(def and T("CREATE_SENTENCE",ns.WorkspaceSpec.sentence(def,lang())) or "")
            local previous=self.context.partCard
            local shown=def
            local asTable=def and def.query and not def.liveMap and def.view~="map" and def.view~="heatmap" and def.view~="histogram" and def.view~="scatter" and def.view~="boxplot"
            self.previewTableButton:SetShown(asTable and true or false)
            self.previewTableButton:SetLabel(T(self.previewTable and "PREVIEW_AS_VIEW" or "PREVIEW_AS_TABLE"))
            if asTable and self.previewTable and def.view~="table" then
                shown=ns.WorkspaceSpec.copy(def); shown.view="table"
            end
            if not shown then
                shown={id="preview",title=self.name:GetText(),view=self.view}
                local e=errors and errors[1]
                if not self.advanced and not self.template and not self.simpleValue then self.message:SetText(T("CREATE_PICK_TEMPLATE"))
                else self.message:SetText(S.errorText(e)) end
            else
                self.message:SetText("")
            end
            local kind=ns.WorkspaceSpec.cardKind(shown)
            local card=self.previewCards[kind]
            if not card then
                card=newCard(surface,kind)
                card.anchor={x=6,y=8,w=290,h=214}
                card:SetPoint("TOPLEFT",surface,"TOPLEFT",6,-8)
                card:SetSize(290,214)
                card.onPartChanged=function() self:drawPreview() end
                card:SetScript("OnMouseUp",nil)
                self.previewCards[kind]=card
            end
            if previous and previous~=card then
                previous:Hide()
            end
            self.context.partCard=card
            card.item,card.def=self.item,shown
            card.title:SetText(shown.title)
            card.viewType:SetText(T(VIEW_NAMES[shown.view] or VIEW_NAMES[self.view]))
            card.period:SetText(S.RangeLabel(shown.range or {last="week"}))
            S.AdaptCard(card,290,214)
            if def then fillCard(card,workspaceSettings())
            elseif card.kind=="map" then card.mapPanel:update({},self.item,0,0)
            elseif card.kind=="line" then
                local sankey=rawget(card,"sankey")
                if sankey then sankey:Hide() end
                local network=rawget(card,"networkPlot")
                if network then network:Hide() end
                local distribution=rawget(card,"distribution")
                if distribution then distribution:Hide() end
                for _,point in ipairs(card.marks) do point:Hide() end
                for _,segment in ipairs(card.segs) do segment:Hide() end
                card.first:SetText(""); card.top:SetText(""); card.last:SetText("")
            elseif card.kind=="bars" then
                for _,column in ipairs(card.columns) do column:Hide() end
                card.first:SetText(""); card.top:SetText(""); card.last:SetText("")
            elseif card.kind=="metric" then card.value:SetText("–") end
            S.LayoutPartEditor(self.context,card)
            card:Show()
        end
        function b:update()
            self.tabs:SetValue(self.advanced and "advanced" or "simple")
            if self.view=="timer" then self.advancedPanel:Hide(); self.simple:Hide(); self.timerPanel:Show()
            elseif self.advanced then self.advancedPanel:Show(); self.simple:Hide(); self.timerPanel:Hide()
            else self.advancedPanel:Hide(); self.simple:Show(); self.timerPanel:Hide() end
            local auto=self.timerAuto
            self.timerResume:SetEnabled(auto.idle~=nil)
            self.timerResume:SetLabel(T(auto.resume=="activity" and "TIMER_RESUME_ACTIVITY" or auto.resume=="combat" and "TIMER_RESUME_COMBAT" or "TIMER_RESUME_NONE"))
            self.timerZone:SetActive(auto.zone==true)
            self.kind:SetLabel(T(VIEW_NAMES[self.view]))
            local Simple=ns.WorkspaceSimple
            self.simpleValuePick:SetLabel(self.simpleValue and Simple.name(Simple.value(self.simpleValue),lang()) or T("CREATE_PICK_VALUE"))
            self.simplePerPick:SetLabel(Simple.name(Simple.per(self.simplePer or "none"),lang()))
            for _,v in ipairs(COMPONENT_RANGES) do if v[1]==self.range then self.period:SetLabel(T(v[2])) end end
            local controlled=ns.WorkspaceControls.range(self.range)
            if controlled then self.period:SetLabel(S.RangeLabel(controlled)) end
            for _,v in ipairs(BUILDER_SCOPES) do if v[1]==self.scope then self.characters:SetLabel(T(v[2])) end end
            local names={}
            for i,def in ipairs(self.values) do names[i]=Spec.titleOf(def,nil,lang()) end
            self.valueText:SetText(table.concat(names," · "))
            local hist,scatter,boxplot=self.view=="histogram",self.view=="scatter",self.view=="boxplot"
            local network=self.view=="network"
            local flow=self.view=="sankey" or network
            self.flowPanel:SetShown(flow)
            self.flowStage:SetShown(not network)
            self.simpleValuePick:SetEnabled(not network)
            if network then self.simpleValuePick:SetLabel(T("NET_PRESET")) end
            self.more:SetLabel(T(network and "NET_STYLE" or "CREATE_MORE"))
            if flow then
                local endpoints=term().flow or {}
                self.updatingFlow=true
                self.flowFrom:SetText(endpoints.from or "")
                self.flowTo:SetText(endpoints.to or "")
                self.flowStage:SetLabel(T("FLOW_STAGE",endpoints.stage or 1))
                self.updatingFlow=nil
            end
            self.groupLabel:SetText(T(hist and "HIST_FIELD" or scatter and "SCATTER_X" or "CREATE_GROUP"))
            self.measureLabel:SetText(T(scatter and "SCATTER_Y" or "CREATE_FIELD"))
            self.groupLabel:SetShown(self.view~="heatmap" and not boxplot and not flow)
            self.groupPick:SetShown(self.view~="heatmap" and not boxplot and not flow)
            self.simplePerPick:SetShown(self.view~="heatmap" and not hist and not scatter and not boxplot and not flow)
            self.histSimpleLabel:SetShown(hist)
            self.histSimpleBounds:SetShown(hist)
            self.histAdvancedLabel:SetShown(hist)
            self.histAdvancedBounds:SetShown(hist)
            self.aggLabel:SetShown(not hist and not scatter and not boxplot)
            self.agg:SetShown(not hist and not scatter and not boxplot)
            self.measureLabel:SetShown(not hist)
            self.measureField:SetShown(not hist)
            self.cutRow:SetShown(self.view=="map")
            self.liveButton:SetShown(self.view=="map")
            local live=Simple.live(self.liveMap)
            self.liveButton:SetLabel(T("CREATE_LIVE",live and Simple.name(live,lang()) or T("CREATE_LIVE_OFF")))
            self.addValue:SetEnabled(#names<ns.WorkspaceParts.MAX_VALUES-1)
            self.advancedAddValue:SetEnabled(#names<ns.WorkspaceParts.MAX_VALUES-1)
            self.advancedValueText:SetText(table.concat(names," · "))
            local free=self.filterTypeable()
            self.filterValue:SetShown(free); self.filterPick:SetShown(free); self.filterChoice:SetShown(not free)
            if self.filterOp=="in" and #self.filterInList>0 then
                self.filterChoice:SetLabel(self.filterInText())
            else
                self.filterChoice:SetLabel(rawget(self,"filterPicked")~=nil and rawget(self,"filterPickedText") or T("CREATE_FILTER_CHOOSE"))
            end
            -- R4-41: per hour only for a single number, valuation only for loot
            self.perHourButton:SetShown(self.view=="metric")
            self.perHourButton:SetLabel(T(self.perHour and "CREATE_PER_HOUR_ON" or "CREATE_PER_HOUR_OFF"))
            local current=self.terms[self.termIndex]
            local val=current and current.source=="loot" and ns.WorkspaceSimple.valuation(current.valuation)
            self.valuationPick:SetShown(current~=nil and current.source=="loot")
            self.valuationPick:SetLabel(T("CREATE_VALUATION",val and ns.WorkspaceSimple.name(val,lang())
                or current and type(current.valuation)=="string" and current.valuation:match("^var:") and T("CREATE_CONTROL",current.valuation:sub(5))
                or T("CREATE_VAL_DEFAULT")))
            for i,frame in ipairs(self.steps) do
                frame:SetShown(i==self.step); self.stepChips[i]:SetActive(i==self.step)
            end
            self.stepHint:SetText(T("STEP_HINT_"..self.step))
            local ordered=S.BuilderOrdered(self)
            self.sortPick:SetEnabled(ordered)
            self.sortPick:SetLabel(T("SORT_"..(self.sort or "auto")))
            self.limitField:SetEnabled(ordered)
            self.orderNote:SetShown(not ordered)
            local controls={}
            for i,c in ipairs(ns.WorkspaceControls.choices(workspaceSettings())) do if i<=8 then controls[i]="· "..c[2] end end
            self.controlText:SetText(#controls>0 and T("STEP_CONTROLS").."\n"..table.concat(controls,"\n") or T("STEP_NO_CONTROLS"))
            local active=term()
            self.term:SetLabel(T("CREATE_TERM",self.termIndex))
            self.addTerm:SetEnabled(#self.terms<(flow and 6 or 8))
            self.removeTerm:SetEnabled(self.termIndex>1)
            self.dataSource:SetLabel(sourceName(active.source))
            self.agg:SetLabel(T("AGGN_"..active.agg))
            self.measureField:SetEnabled(scatter or boxplot or active.agg~="count" and active.source~="activity" and active.derive~="gap" and not active.of)
            self.measureField:SetLabel(active.field and active.derive~="gap" and not active.of and fieldName(active.field) or "–")
            if rawget(self,"calc") and self.calc:IsShown() then self.calc:Refresh() end
            self.groupPick:SetLabel(self.group and fieldName(self.group,self.terms[1]) or "–")
            self.groupPick:SetEnabled(self.view~="metric")
            self.operation:SetEnabled(self.termIndex>1)
            for _,v in ipairs(OPERATORS) do if v[1]==active.op then self.operation:SetLabel(v[2]) end end
            local fields=fieldsOf(active)
            self.joins:SetEnabled(self.view~="heatmap" and self.view~="histogram" and (active.joins~=nil or
                (self.view~="map" and active.source~="activity" and active.source~="combat_time")))
            self.joins:SetLabel(T("CREATE_JOINS",#(active.joins or {})))
            if not fields[self.filterField] then self.filterField=sortedKeys(fields)[1] end
            self.filterFieldPick:SetLabel(self.filterField and fieldName(self.filterField) or "–")
            self.addFilter:SetEnabled(self.filterField~=nil and #active.filters<16)
            self.removeFilter:SetEnabled(#active.filters>0)
            local summary={}
            for i,filter in ipairs(active.filters) do summary[i]=filterLabel(filter) end
            self.removeFilter:SetLabel(#summary>0 and table.concat(summary," · ") or T("CREATE_NO_FILTERS"))
            self:drawPreview()
        end
        local function save(place)
            local out,errors=componentDefinition(b)
            if not out then b.message:SetText(S.errorText(errors[1])); return end
            local target=rawget(b,"pieceTarget")
            if target then
                local ok,reason=target(out)
                if ok then b:Hide() else b.message:SetText(reason or T("CONTENT_INVALID")) end
                return
            end
            local id,storeErrors=Spec.store(out,"own")
            if not id then b.message:SetText(S.errorText(storeErrors[1])); return end
            if place then Spec.addItem(workspaceSettings(),id) end
            b:Hide()
            showOwnComponent(id)
        end
        b.saveOnly=Theme.CreateButton(b,T("CREATE_ONLY"),170,24,"default",function() save(false) end)
        b.save=Theme.CreateButton(b,T("CREATE_PLACE"),155,24,"primary",function() save(true) end)
        b.save:SetPoint("BOTTOMRIGHT",-14,12)
        b.saveOnly:SetPoint("RIGHT",b.save,"LEFT",-8,0)
        b:SetScript("OnHide",function() S.CancelBoardDrag(b.context) end)
        local elapsed=0
        b:SetScript("OnUpdate",function(_,dt)
            elapsed=elapsed+dt
            if elapsed>=2 and not rawget(b.context,"drag") then elapsed=0; b:drawPreview() end
        end)
        S.componentBuilder=b
    end
    b.ready=false
    b.pieceTarget=nil
    b.saveOnly:Show(); b.save:SetLabel(T("CREATE_PLACE"))
    b.item,b.view,b.template,b.values={},"metric",false,{}
    b.simpleValue,b.simplePer="kills","none"
    b.range,b.scope,b.advanced,b.terms,b.termIndex,b.group=false,false,false,{operand()},1,"day"
    b.moreGroups,b.classes=nil,nil
    if rawget(b,"calc") then b.calc:Hide() end
    b.timerAuto={}
    b.timerCategory:SetText(""); b.timerIdle:SetText("")
    b.perHour,b.liveMap,b.previewTable=false,false,false
    b.step,b.sort=1,false
    b.limitField:SetText("")
    b.networkStyle={}
    b.filterField,b.filterOp=nil,"eq"
    b.filterOpPick:SetLabel("="); b.filterValue:SetText("")
    b.filterInList,b.filterPicked=b.filterInList and {} or nil,nil
    b.name:SetText(""); b.message:SetText("")
    for _,f in ipairs(b.cutFields) do f:SetText("") end
    b.histSimpleBounds:SetText("0,100,200,300")
    b.histAdvancedBounds:SetText("0,100,200,300")
    b.ready=true
    b:update()
    S.ShowWindowChild(b)
    return b
end

-- R4-66. Reopen the creator with a copy. Unsupported expression trees require an
-- explicit rebuild action, so opening the editor never flattens an imported expression.
function S.PieceDraft(piece)
    local Spec,Q=ns.WorkspaceSpec,ns.WorkspaceQuery
    local draft={terms={},view=piece.type=="value" and "metric" or piece.type=="chart" and "line" or "table"}
    local function append(q,op)
        if not q or #draft.terms>=8 or not ns.WorkspaceProvider.sources[q.source] then return false end
        local term=operand(q.source)
        term.op=op or "add"
        for k,v in pairs(q.measure or {}) do term[k]=Spec.copy(v) end
        term.filters=Spec.copy(q.where or {})
        term.range,term.span,term.joins=Spec.copy(q.range),Spec.copy(q.span),Spec.copy(q.joins)
        if q.valuation and q.valuation.var then term.valuation="var:"..q.valuation.var
        elseif q.valuation then
            for _,val in ipairs(ns.WorkspaceSimple.VALUATIONS) do
                if Q.serialize(val.rule)==Q.serialize(q.valuation) then term.valuation=val.id end
            end
            if not term.valuation then return false end
        end
        draft.terms[#draft.terms+1]=term
        return true
    end
    if piece.query then
        local g=piece.query.group
        if type(g)~="string" or not append(piece.query) then return end
        draft.group=g
    else
        local function unpackFormula(n)
            if not n then return false end
            if n.query then return not n.query.group and append(n.query) end
            if not (n.op=="add" or n.op=="sub" or n.op=="mul" or n.op=="div") then return false end
            local right=n.args[2].query
            return right and not right.group and unpackFormula(n.args[1]) and append(right,n.op)
        end
        local node=piece.formula
        if node and node.op=="per_hour" and not node.range then draft.perHour=true; node=node.args[1] end
        if not unpackFormula(node) then return end
    end
    return draft
end

function S.OpenPieceCreator(draft,save)
    local b=S.OpenComponentBuilder()
    b.ready=false
    b.pieceTarget=save
    b.saveOnly:Hide()
    b.save:SetLabel(lang()=="de" and "Daten übernehmen" or "Apply data")
    b.advanced=true
    b.terms,b.view,b.group=draft.terms,draft.view,draft.group or "day"
    b.perHour=draft.perHour or false
    b.name:SetText(T(VIEW_NAMES[b.view]))
    b.ready=true
    b:update()
    return b
end

-- Library side bar ---------------------------------------------------------------------------------
S.LIB_W=282
local KIND_GLYPH={metric="123",list="=",bar="|TInterface\\Buttons\\WHITE8X8:7:3|t |TInterface\\Buttons\\WHITE8X8:12:3|t"}
local function dockLibrary(view,open)
    view.main:ClearAllPoints()
    view.main:SetPoint("TOPLEFT")
    view.main:SetPoint("BOTTOMRIGHT",open and -S.LIB_W or 0,0)
    if view.libraryButton and view.libraryButton.SetActive then view.libraryButton:SetActive(open) end
    if view.layout then view.layout() end
end
-- QA-091: every block explains itself: what it shows, where the value comes from, whether it is recorded.
function S.LibraryTip(e)
    if not e then return nil end
    local Spec,P=ns.WorkspaceSpec,ns.WorkspaceProvider
    local id=e.id or e.def.id
    if type(id)=="string" and id:sub(1,14)=="journal-field-" then
        return ns.WorkspaceFieldHelp.tip(e.def.query.source,e.def.query.group,lang())
    end
    local lines={Spec.titleOf(e.def,nil,lang())}
    local about=e.def.descriptions and e.def.descriptions[lang()] or e.def.description
    if type(about)=="string" and about~="" then lines[#lines+1]=about end
    local source=Spec.sourceOf(e.def)
    local src=source and P.sources[source]
    if src and src.label then
        lines[#lines+1]=T("LIB_TIP_SOURCE",src.label[lang()=="en" and 2 or 1])
        local tip=P.sourceTip(source,lang())
        if tip then lines[#lines+1]=tip end
    end
    lines[#lines+1]=T("LIB_TIP_VIEW",T(VIEW_NAMES[e.def.view] or "V_METRIC"))
    lines[#lines+1]=T("LIB_TIP_USE")
    return table.concat(lines,"\n")
end
function S.ToggleLibrary(force)
    local Theme,Spec,C=ns.Theme,ns.WorkspaceSpec,ns.WorkspaceChrome
    local view=S.views.workspace
    local lib=S.libraryPanel
    if not lib then
        lib=Theme.CreatePanel(view,"header","none")
        lib:SetPoint("TOPRIGHT",view,"TOPRIGHT",0,0); lib:SetPoint("BOTTOMRIGHT",view,"BOTTOMRIGHT",0,0)
        lib:SetWidth(S.LIB_W); lib:EnableMouse(true)
        lib:SetFrameLevel((view:GetFrameLevel() or 1)+10)
        local rule=C.rule(lib,true,"border")
        rule:SetPoint("TOPLEFT"); rule:SetPoint("BOTTOMLEFT")
        local title=C.text(lib,"title","text")
        title:SetPoint("TOPLEFT",12,-13); title:SetText(T("LIB_TITLE"))
        local sub=C.text(lib,"meta","muted")
        sub:SetPoint("TOPLEFT",12,-30); sub:SetText(T("LIB_SUB"))
        local close=Theme.CreateButton(lib,"×",22,22,"ghost",function() lib:Hide(); dockLibrary(view,false) end)
        close:SetPoint("TOPRIGHT",-8,-9)
        lib.filter,lib.query="all",""
        lib.seg=C.seg(lib,{{"all",T("LIB_ALL")},{"builtin",T("LIB_STD")},{"own",T("LIB_OWN")}},function(id)
            lib.filter=id; S.ToggleLibrary(true)
        end)
        lib.seg:SetPoint("TOPLEFT",12,-50)
        lib.create=Theme.CreateButton(lib,T("LIB_CREATE"),S.LIB_W-24,23,"primary",function() S.OpenComponentBuilder() end)
        lib.create:SetPoint("TOPLEFT",10,-80)
        lib.search=S.SearchBox(lib,S.LIB_W-24,function(query)
            lib.query,lib.fieldPage=query,1
            if lib:IsShown() then
                lib.scroll:SetVerticalScroll(0)
                S.ToggleLibrary(true)
            end
        end,T("LIB_SEARCH"))
        lib.search:SetPoint("TOPLEFT",10,-108)
        -- R4-31/R4-42: a soft, rounded hint that leads to the step-by-step guide; can be hidden for good
        lib.aiTip=CreateFrame("Button",nil,lib,Theme.BACKDROP_TEMPLATE)
        Theme.ApplySoftBackdrop(lib.aiTip,"dark","accentDim")
        lib.aiTip:SetPoint("TOPLEFT",10,-138); lib.aiTip:SetSize(S.LIB_W-24,40)
        lib.aiTip.icon=lib.aiTip:CreateTexture(nil,"ARTWORK")
        lib.aiTip.icon:SetTexture("Interface\\FriendsFrame\\InformationIcon")
        lib.aiTip.icon:SetSize(18,18); lib.aiTip.icon:SetPoint("LEFT",10,0)
        lib.aiTip.title=Theme.CreateText(lib.aiTip,"GameFontNormalSmall","accent")
        lib.aiTip.title:SetPoint("TOPLEFT",36,-7); lib.aiTip.title:SetPoint("RIGHT",-10,0)
        lib.aiTip.title:SetText(T("LIB_AI_TIP_TITLE"))
        lib.aiTip.text=Theme.CreateText(lib.aiTip,"GameFontHighlightSmall","muted")
        lib.aiTip.text:SetPoint("TOPLEFT",36,-21); lib.aiTip.text:SetPoint("RIGHT",-10,0)
        lib.aiTip.text:SetWordWrap(true); lib.aiTip.text:SetText(T("LIB_AI_TIP_SUB"))
        lib.aiTip:SetScript("OnClick",function() S.OpenAIGuide() end)
        lib.aiTip:SetScript("OnEnter",function(self) Theme.SetBackgroundColor(self,"highlight"); self.title:SetTextColor(Theme.Color("text")) end)
        lib.aiTip:SetScript("OnLeave",function(self) Theme.SetBackgroundColor(self,"dark"); self.title:SetTextColor(Theme.Color("accent")) end)
        -- footer: annotations, import and sharing (prototype library footer)
        local foot=CreateFrame("Frame",nil,lib)
        foot:SetPoint("BOTTOMLEFT",1,0); foot:SetPoint("BOTTOMRIGHT",0,0); foot:SetHeight(122)
        local frule=C.rule(foot,false,"border")
        frule:SetPoint("TOPLEFT"); frule:SetPoint("TOPRIGHT")
        lib.noteButtons={}
        for i,k in ipairs({"text","arrow","icon"}) do
            local b=Theme.CreateButton(foot,T(({"BOARD_ADD_TEXT","BOARD_ADD_ARROW","BOARD_ADD_ICON"})[i]),72,22,"default",
                function() S.AddNote(k) end)
            b:SetPoint("TOPLEFT",10+(i-1)*78,-10)
            lib.noteButtons[k]=b
        end
        lib.import=Theme.CreateButton(foot,T("LIB_IMPORT"),228,24,"primary",function() S.OpenImport() end)
        lib.import:SetPoint("TOPLEFT",10,-38)
        lib.share=Theme.CreateButton(foot,T("LIB_SHARE"),228,22,"default",function() S.ShareWorkspace() end)
        lib.share:SetPoint("TOPLEFT",10,-68)
        lib.spec=Theme.CreateButton(foot,T("LIB_SPEC"),228,20,"ghost",function()
            if ns.UI.CopyWindow and ns.UI.CopyWindow.ShowText then
                S.CloseWindowChildren()
                S.OpenAIGuide()
            end
        end)
        lib.spec:SetPoint("TOPLEFT",10,-96)
        local scroll=CreateFrame("ScrollFrame",nil,lib,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",6,-184); scroll:SetPoint("BOTTOMRIGHT",-26,126)
        lib.scroll=scroll
        local content=CreateFrame("Frame",nil,scroll)
        content:SetSize(S.LIB_W-34,1)
        scroll:SetScrollChild(content)
        lib.content,lib.rows=content,{}
        function lib:makeRow(i)
            local r=CreateFrame("Frame",nil,content,Theme.BACKDROP_TEMPLATE)
            Theme.ApplyBackdrop(r,"none","none")
            r:SetSize(S.LIB_W-34,42); r:SetPoint("TOPLEFT",0,-(i-1)*44)
            r:EnableMouse(true)
            r:SetScript("OnMouseDown",function(self,button)
                if button=="LeftButton" and self.id then self.libraryDrag=S.StartLibraryDrag(view,self.id) end
            end)
            r:SetScript("OnMouseUp",function(self,button)
                if button=="LeftButton" and rawget(self,"libraryDrag")==rawget(view,"drag") then S.FinishBoardDrag() end
                self.libraryDrag=nil
            end)
            r:SetScript("OnEnter",function(self) Theme.SetBackgroundColor(self,"highlight"); Theme.SetBorderColor(self,"edge") end)
            r:SetScript("OnLeave",function(self) Theme.SetBackgroundColor(self,"none"); Theme.SetBorderColor(self,"none") end)
            r.icon=Theme.CreatePanel(r,"highlight","none")
            r.icon:SetSize(30,30); r.icon:SetPoint("LEFT",6,0)
            r.glyph=C.text(r.icon,"meta","accent")
            r.glyph:SetPoint("CENTER",0,0); r.glyph:SetJustifyH("CENTER"); r.glyph:SetJustifyV("MIDDLE")
            r.name=C.text(r,"small","text")
            r.name:SetPoint("TOPLEFT",44,-6); r.name:SetPoint("RIGHT",-56,0); r.name:SetWordWrap(true)
            r.kind=C.text(r,"meta","muted")
            r.kind:SetPoint("TOPLEFT",r.name,"BOTTOMLEFT",0,-3); r.kind:SetPoint("RIGHT",-56,0); r.kind:SetWordWrap(true)
            r.add=Theme.CreateButton(r,"+",24,22,"ghost",function()
                if r.id and Spec.addItem(workspaceSettings(),r.id) then refreshWorkspace() end
            end)
            r.add.label:SetTextColor(Theme.Color("accent"))
            r.add:SetPoint("RIGHT",-2,0)
            r.remove=Theme.CreateButton(r,"×",24,22,"ghost",function()
                if r.id and r.origin~="builtin" then Spec.remove(r.id); S.ToggleLibrary(true); refreshWorkspace() end
            end)
            r.remove:SetPoint("RIGHT",r.add,"LEFT",-2,0)
            Theme.SetTip(r,function(self) return S.LibraryTip(self.entry) end)
            Theme.SetTip(r.add,T("LIB_ADD_TIP")); Theme.SetTip(r.remove,T("LIB_REMOVE_TIP"))
            r:Hide()
            self.rows[i]=r
            return r
        end
        lib.open,lib.heads={},{}
        function lib:makeHead(i)
            local h=CreateFrame("Button",nil,content)
            h:SetSize(S.LIB_W-34,22)
            h.text=C.text(h,"small","text")
            h.text:SetPoint("LEFT",4,0); h.text:SetPoint("RIGHT",-4,0); h.text:SetJustifyH("LEFT"); h.text:SetWordWrap(true)
            h:SetScript("OnClick",function(self)
                local action=rawget(self,"action")
                if action then action(); return end
                if not self.key then return end
                lib.open[self.key]=not self.open
                S.ToggleLibrary(true)
            end)
            Theme.SetTip(h,function(self) return rawget(self,"tip") end)
            h:Hide()
            self.heads[i]=h
            return h
        end
        S.libraryPanel=lib
        lib:Hide()
    end
    if force==nil and lib:IsShown() then lib:Hide(); dockLibrary(view,false); return lib end
    -- R4-42: without the AI hint the list moves up
    local tipHidden=OmniViewDB and OmniViewDB.ui and OmniViewDB.ui.hideAiTip
    lib.aiTip:SetShown(not tipHidden)
    lib.scroll:ClearAllPoints()
    lib.scroll:SetPoint("TOPLEFT",6,tipHidden and -138 or -184); lib.scroll:SetPoint("BOTTOMRIGHT",-26,126)
    lib.seg:SetValue(lib.filter)
    -- R4-10: collapsible groups. Built-in: basic building blocks (one query, nothing computed) and
    -- composed ones (rates, ratios, sums of several); then own. Inside each group topics like the
    -- source menu of the builder (Kampf, Gold und Beute …).
    local groups={}
    local function group(key,label)
        local g={key=key,label=label,entries={}}
        groups[#groups+1]=g
        return g
    end
    local basic,composed,own
    local Search=ns.CatalogSearch
    local words=Search.words(lib.query)
    local searching=#words>0
    local function matches(e)
        if not searching then return true end
        local source=ns.WorkspaceProvider.sources[Spec.sourceOf(e.def)]
        local sourceName=source and source.label and source.label[lang()=="en" and 2 or 1]
        local haystack=rawget(e,"haystack") or Search.normalize(table.concat({
            Spec.titleOf(e.def,nil,"de"),Spec.titleOf(e.def,nil,"en"),e.id or e.def.id,
            sourceName or "",T(VIEW_NAMES[e.def.view] or "V_METRIC"),
        }," "))
        if e.origin=="builtin" then e.haystack=haystack end
        for _,word in ipairs(words) do if not haystack:find(word,1,true) then return false end end
        return true
    end
    if lib.filter~="own" then basic=group("basic",T("LIB_BASIC")); composed=group("composed",T("LIB_COMPOSED")) end
    if lib.filter~="builtin" then own=group("own",T("LIB_OWN_GROUP")) end
    for _,e in ipairs(Spec.list()) do
        if matches(e) then
            if e.origin=="builtin" then
                local g=(e.premade or Spec.isComposite(e.def)) and composed
                if g then g.entries[#g.entries+1]=e end
            elseif own then own.entries[#own.entries+1]=e end
        end
    end
    local rows={}
    -- QA-090: building blocks as nested menus (category > sub category > data set > value). A search opens
    -- every branch with a hit and shows 60 hits per page.
    local function appendTree(g)
        local Tree,fields=ns.WorkspaceLibraryTree,Spec.rawFields()
        local cache=rawget(lib,"tree")
        if not cache or cache.fields~=fields or cache.lang~=lang() then
            local blocks={}
            for _,e in ipairs(Spec.list()) do
                if e.origin=="builtin" and not e.premade and not Spec.isComposite(e.def) then blocks[#blocks+1]=e end
            end
            cache={fields=fields,lang=lang(),tree=Tree.build(blocks,fields,lang())}
            lib.tree=cache
        end
        local tree,size=cache.tree,60
        g.head.count=tree.count
        if searching then
            local page=math.max(1,rawget(lib,"fieldPage") or 1)
            local hits
            tree,hits=Tree.filter(tree,matches,(page-1)*size,size)
            g.head.count=hits
            if hits==0 then rows[#rows+1]={empty=true}; return end
            if page>1 then rows[#rows+1]={action=function() lib.fieldPage=1; S.ToggleLibrary(true) end,label=T("LIB_FIELD_FIRST")} end
            if page*size<hits then
                g.more={action=function() lib.fieldPage=page+1; lib.scroll:SetVerticalScroll(0); S.ToggleLibrary(true) end,
                    label=T("LIB_FIELD_PAGE",page*size,hits)}
            end
        end
        if not g.head.open then return end
        local function append(node,level)
            for _,n in ipairs(node.nodes) do
                local open=searching or lib.open[n.key]==true
                rows[#rows+1]={head=true,level=level,key=n.key,label=n.label,tip=n.tip,count=n.count,open=open}
                if open then
                    for _,e in ipairs(n.entries) do rows[#rows+1]={entry=e,level=level} end
                    append(n,level+1)
                end
            end
        end
        append(tree,2)
        if g.more then rows[#rows+1]=g.more end
    end
    for _,g in ipairs(groups) do
        local open=searching or lib.open[g.key]~=false
        g.head={head=true,level=1,key=g.key,label=g.label,count=#g.entries,open=open,tip=T("LIB_GROUP_TIP_"..g.key)}
        rows[#rows+1]=g.head
        if g.key=="basic" then appendTree(g)
        elseif open then
            local topics=Spec.topics(g.entries,lang())
            if g.key=="composed" then topics={{label=T("LIB_PREMADE"),entries=g.entries}}
            elseif #g.entries<=8 then topics={{label=nil,entries=g.entries}} end
            for _,t in ipairs(topics) do
                local key=g.key..":"..tostring(t.label)
                -- topics start folded; own components start unfolded (a new one is visible at once)
                local topicOpen=searching or t.label==nil or lib.open[key]==true or (lib.open[key]==nil and (g.key=="own" or g.key=="composed"))
                if t.label then rows[#rows+1]={head=true,level=2,key=key,label=t.label,count=#t.entries,open=topicOpen} end
                if topicOpen then for _,e in ipairs(t.entries) do rows[#rows+1]={entry=e} end end
            end
            if #g.entries==0 then rows[#rows+1]={empty=true} end
        end
    end
    local y,item,head=0,0,0
    for _,row in ipairs(rows) do
        if row.head or row.empty or row.action then
            head=head+1
            local h=lib.heads[head] or lib:makeHead(head)
            h.key,h.open,h.action=row.key,row.open,row.action
            if row.action then
                h.text:SetText(row.label); h.text:SetTextColor(ns.Theme.Color("accent")); h.text:SetPoint("LEFT",14,0)
            elseif row.empty then
                h.key=nil
                h.text:SetText(T(searching and "LIB_NOT_FOUND" or "LIB_EMPTY")); h.text:SetTextColor(ns.Theme.Color("muted"))
                h.text:SetPoint("LEFT",14,0)
            else
                h.text:SetText((row.open and "–  " or "+  ")..row.label.."  ("..row.count..")")
                h.text:SetTextColor(ns.Theme.Color(row.level==1 and "accent" or "text"))
                h.text:SetPoint("LEFT",4+(row.level-1)*10,0)
            end
            h.tip=row.tip and (row.label.."\n"..row.tip) or nil
            h:ClearAllPoints(); h:SetPoint("TOPLEFT",0,-y)
            local height=math.max(22,(h.text:GetStringHeight() or 0)+4)
            h:SetHeight(height)
            h:Show()
            y=y+height+2
        else
            item=item+1
            local e=row.entry
            local r=lib.rows[item] or lib:makeRow(item)
            local indent=row.level and (row.level-1)*10 or 0
            r:ClearAllPoints(); r:SetPoint("TOPLEFT",indent,-y); r:SetWidth(S.LIB_W-34-indent)
            r.id,r.origin,r.entry=e.id or e.def.id,e.origin,e
            r.name:SetText(Spec.titleOf(e.def,nil,lang()))
            r.kind:SetText(e.source and (e.source[lang()=="en" and 2 or 1]..(e.unit and (" · "..T("LIB_UNIT_"..e.unit)) or ""))
                or (T(VIEW_NAMES[e.def.view] or "V_METRIC").." · "..T("ORIGIN_"..e.origin)))
            r.glyph:SetText(KIND_GLYPH[e.def.view] or "123")
            if e.origin=="builtin" then r.remove:Hide() else r.remove:Show() end
            local height=math.max(42,(r.name:GetStringHeight() or 0)+(r.kind:GetStringHeight() or 0)+15)
            r:SetHeight(height)
            r:Show()
            y=y+height+2
        end
    end
    for i=item+1,#lib.rows do lib.rows[i].id=nil; lib.rows[i]:Hide() end
    for i=head+1,#lib.heads do lib.heads[i].key=nil; lib.heads[i]:Hide() end
    lib.content:SetHeight(math.max(1,y))
    lib:Show()
    dockLibrary(view,true)
    return lib
end

-- Import dialog: paste, check, preview, save to library and place -------------------------------------
local IMPORT_DETAIL={
    ["network-display"]="NET_STYLE",["boxplot-measure"]="BOX_BAD",["scatter-axes"]="SCATTER_BAD",
    ["histogram-bins"]="HIST_BAD",["heatmap-position"]="HEAT_POSITION",["heatmap-measure"]="HEAT_MEASURE",
}
local function errorText(e)
    local special=type(e.detail)=="string" and (IMPORT_DETAIL[e.detail] or
        (e.detail:match("^flow%-") and "FLOW_BAD"))
    local key="E_"..tostring(e.code):gsub("%-","_"):upper()
    local text=L.TEXT[lang()] and L.TEXT[lang()][key] and T(key) or tostring(e.code)
    if special then text=T(special)
    elseif e.code=="json" then
        local jkey="J_"..tostring(e.detail):gsub("%-","_"):upper()
        local detail=L.TEXT[lang()] and L.TEXT[lang()][jkey] and T(jkey) or tostring(e.detail)
        text=e.line and T("E_JSON_AT",e.line,e.col or 0,detail) or detail
    elseif e.detail then text=text.." ("..tostring(e.detail)..")" end
    if e.index then text=T("E_IN_PACKAGE",e.index)..": "..text end
    return text
end
S.errorText=errorText
-- R4-293: looks the import did not know; the element works without them
function S.leftOut(list)
    if not list or #list==0 then return "" end
    return "\n"..T("IMP_LEFT",table.concat(list,", ",1,math.min(#list,8))..(#list>8 and " …" or ""))
end
function S.CheckImport(text)
    local Spec,Q=ns.WorkspaceSpec,ns.WorkspaceQuery
    local result,errs=Spec.parse(text)
    if not result then
        local lines={}
        for i=1,math.min(#errs,6) do lines[#lines+1]="• "..errorText(errs[i]) end
        return nil,table.concat(lines,"\n")
    end
    local lines={}
    if result.package then lines[1]=T("IMP_PACKAGE",result.package,#result.components) end
    local ws=workspaceSettings()
    -- R4-218: a reset button the definition forgot to connect would do nothing; it gets the numbers of its display
    for i,def in ipairs(result.components) do
        local K=ns.WorkspaceControls
        local idle=K.idle(def,ws,result.components)
        local draft=idle and Spec.export(def)
        if idle and K.linkReset(draft,idle.var)>0 then
            local clean=Spec.validate(draft)
            if clean then result.components[i]=clean; lines[#lines+1]=T("IMP_LINKED",idle.label or idle.var) end
        end
    end
    for i,def in ipairs(result.components) do
        if i>6 then lines[#lines+1]="…"; break end
        -- preview with live data (the definition is evaluated directly, not yet stored)
        local preview
        if def.view=="metric" then
            local r=Q.evaluate(def.formula,def.defs,def.range or rangeOf(ws),nil)
            preview=format(def.unit or r.unit,r.value,def.style)
        elseif def.view=="sankey" or def.view=="network" then
            preview=T("IMP_ROWS",#def.flows)
        elseif def.view=="boxplot" then
            preview=T("V_BOXPLOT")
        elseif def.view=="scatter" then
            preview=T("SCATTER_X").." "..def.axes.x.." · "..T("SCATTER_Y").." "..def.axes.y
        elseif def.view=="histogram" then
            local bins=def.query.group.bins
            preview=bins and T("IMP_ROWS",#bins+1) or T("V_HISTOGRAM")
        elseif def.view=="heatmap" then
            preview=T("HEAT_VALUES")
        elseif def.view=="map" then
            local r=S.evaluateItem({},ws,def)
            preview=T("IMP_ROWS",#r.maps)
        elseif def.view=="model" or def.view=="timer" then
            preview=T("IMP_READY")
        elseif def.view=="canvas" then
            preview=T("IMP_PIECES",#((def.canvas or {}).items or {}))
        else
            local r=Q.run(def.query,def.range or rangeOf(ws),nil)
            preview=T("IMP_ROWS",#(r.rows or {}))
        end
        lines[#lines+1]=S.CHECK_MARK.." "..def.title.." · "..T(VIEW_NAMES[def.view]).." · "..preview
        -- R4-41: what the AI actually built, literally, so a nonsensical component shows before it is saved
        if #result.components<=2 then lines[#lines+1]="   "..T("CREATE_SENTENCE",Spec.sentence(def,lang())) end
    end
    return result,table.concat(lines,"\n")..S.leftOut(result.left)
end
function S.SaveImport(result,target)
    local Spec=ns.WorkspaceSpec
    local ws=target or workspaceSettings()
    local size=0
    for _ in pairs(Spec.library()) do size=size+1 end
    if size+#result.components>Spec.MAX_LIBRARY or #Spec.items(ws)+#result.components>Spec.MAX_ITEMS then
        return {},T("IMP_SPACE")
    end
    local ids={}
    for _,def in ipairs(result.components) do
        local id=Spec.store(def,"import")
        if not id then
            for _,stored in ipairs(ids) do Spec.remove(stored) end
            return {},T("IMP_SPACE")
        end
        ids[#ids+1]=id
    end
    for _,id in ipairs(ids) do Spec.addItem(ws,id) end
    if target then
        S.workspaceState().active=target.id
        S.RefreshTabs()
    end
    if ns.Diag then ns.Diag.info("workspace","imported %d component(s)",#ids) end
    refreshWorkspace()
    if S.libraryPanel and S.libraryPanel:IsShown() then S.ToggleLibrary(true) end
    return ids
end
-- R4-31 (owner 13.12.2026): step-by-step guide "let your AI build it", for everyone
function S.OpenAIGuide()
    local Theme=ns.Theme
    local d=S.aiGuide
    if not d then
        d=dialog(T("AI_GUIDE_TITLE"),540,520)
        -- R4-42: a soft frame, the steps as numbered rows instead of one block of text
        Theme.ApplySoftBackdrop(d,"panel","accent")
        d.intro=Theme.CreateText(d,"GameFontHighlight","text")
        d.intro:SetPoint("TOPLEFT",20,-40); d.intro:SetPoint("TOPRIGHT",-20,-40); d.intro:SetWidth(540-40)
        if d.intro.SetSpacing then d.intro:SetSpacing(3) end
        d.steps={}
        for i=1,6 do
            local row=CreateFrame("Frame",nil,d)
            row:SetPoint("LEFT",20,0); row:SetPoint("RIGHT",-20,0); row:SetHeight(34)
            row.badge=CreateFrame("Frame",nil,row,Theme.BACKDROP_TEMPLATE)
            Theme.ApplySoftBackdrop(row.badge,"accentDim","accent")
            row.badge:SetSize(24,24); row.badge:SetPoint("TOPLEFT",0,0)
            row.number=Theme.CreateText(row.badge,"GameFontNormal","accent")
            row.number:SetPoint("CENTER",0,0); row.number:SetJustifyH("CENTER"); row.number:SetText(tostring(i))
            row.text=Theme.CreateText(row,"GameFontHighlightSmall","text")
            -- R4-51: anchored at the top on both sides with a fixed width, so the measured height is the
            -- wrapped height and nothing is cut off with "..."
            row.text:SetPoint("TOPLEFT",34,-3); row.text:SetPoint("TOPRIGHT",0,-3); row.text:SetWidth(540-40-34)
            if row.text.SetWordWrap then row.text:SetWordWrap(true) end
            if row.text.SetSpacing then row.text:SetSpacing(2) end
            d.steps[i]=row
        end
        d.where=CreateFrame("Frame",nil,d,Theme.BACKDROP_TEMPLATE)
        Theme.ApplySoftBackdrop(d.where,"dark","border")
        d.where:SetPoint("LEFT",20,0); d.where:SetPoint("RIGHT",-20,0)
        d.where.icon=d.where:CreateTexture(nil,"ARTWORK")
        d.where.icon:SetTexture("Interface\\FriendsFrame\\InformationIcon")
        d.where.icon:SetSize(16,16); d.where.icon:SetPoint("TOPLEFT",10,-10)
        d.where.text=Theme.CreateText(d.where,"GameFontHighlightSmall","text")
        d.where.text:SetPoint("TOPLEFT",34,-10); d.where.text:SetPoint("TOPRIGHT",-10,-10); d.where.text:SetWidth(540-40-34-10)
        if d.where.text.SetWordWrap then d.where.text:SetWordWrap(true) end
        if d.where.text.SetMaxLines then d.where.text:SetMaxLines(0) end
        d.safe=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        d.safe:SetPoint("LEFT",20,0); d.safe:SetPoint("RIGHT",-20,0); d.safe:SetWidth(540-40)
        -- hide the library hint for good (Options can show it again)
        d.hide=CreateFrame("CheckButton",nil,d,"UICheckButtonTemplate")
        d.hide:SetSize(24,24); d.hide:SetPoint("BOTTOMLEFT",16,48)
        d.hideText=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        d.hideText:SetPoint("LEFT",d.hide,"RIGHT",4,0)
        d.hide:SetScript("OnClick",function(self)
            ns.WorkspaceTheme.settings()
            OmniViewDB.ui.hideAiTip=not OmniViewDB.ui.hideAiTip or nil
            if self.SetChecked then self:SetChecked(OmniViewDB.ui.hideAiTip and true or false) end
            local lib=S.libraryPanel
            if lib and lib:IsShown() then S.ToggleLibrary(true) end
        end)
        local function copySpec(full)
            if not (ns.UI.CopyWindow and ns.UI.CopyWindow.ShowText) then return end
            -- the copy window lies below dialogs: step aside and come back when it closes
            d:Hide()
            S.ShowSpec(full)
            local copy=_G.OmniViewCopyWindow
            if copy and copy.HookScript and not rawget(d,"hooked") then
                d.hooked=true
                copy:HookScript("OnHide",function() if d.back then d.back=nil; d:Show() end end)
            end
            d.back=true
        end
        d.copy=Theme.CreateButton(d,T("SPEC_COMPACT"),130,26,"primary",function() copySpec(false) end)
        d.copy:SetPoint("BOTTOMLEFT",16,14)
        d.copy:SetTip(T("SPEC_COMPACT_TIP"))
        d.full=Theme.CreateButton(d,T("SPEC_FULL"),130,26,"default",function() copySpec(true) end)
        d.full:SetPoint("LEFT",d.copy,"RIGHT",8,0)
        d.full:SetTip(T("SPEC_FULL_TIP"))
        d.import=Theme.CreateButton(d,T("AI_GUIDE_IMPORT"),176,26,"primary",function()
            d:Hide(); d.pulse(false); S.OpenImport()
        end)
        d.import:SetPoint("BOTTOMRIGHT",-16,14)
        -- R4-52: while the guide is open, the two library buttons it talks about pulse in gold
        function d.pulse(on)
            local lib=S.libraryPanel
            if lib then Theme.SetPulse(rawget(lib,"import"),on); Theme.SetPulse(rawget(lib,"spec"),on) end
        end
        -- the client calls these on every show and hide (also Escape and the close button)
        d:HookScript("OnShow",function() d.pulse(true) end)
        d:HookScript("OnHide",function() d.pulse(false) end)
        S.aiGuide=d
    end
    -- texts and positions follow the language and the measured text heights
    d.titleText:SetText(T("AI_GUIDE_TITLE"))
    d.intro:SetText(T("AI_GUIDE_INTRO"))
    local function height(fs,fallback)
        local h=fs.GetStringHeight and fs:GetStringHeight()
        return type(h)=="number" and h>0 and h or fallback
    end
    local y=-40-height(d.intro,32)-16
    local all={T("AI_GUIDE_INTRO")}
    for i,row in ipairs(d.steps) do
        local text=T("AI_GUIDE_S"..i):gsub("{([A-Z_]+)}",function(key) return T(key) end)
        all[#all+1]=i..". "..text
        row.text:SetText(text)
        local h=math.max(26,height(row.text,26)+8)
        row:SetHeight(h)
        row:ClearAllPoints(); row:SetPoint("TOPLEFT",20,y); row:SetPoint("RIGHT",-20,0)
        y=y-h-6
    end
    d.where.text:SetText(T("AI_GUIDE_WHERE"))
    local wh=math.max(36,height(d.where.text,28)+20)
    d.where:SetHeight(wh)
    d.where:ClearAllPoints(); d.where:SetPoint("TOPLEFT",20,y-4); d.where:SetPoint("RIGHT",-20,0)
    y=y-4-wh-10
    d.safe:SetText(T("AI_GUIDE_SAFE"))
    d.safe:ClearAllPoints(); d.safe:SetPoint("TOPLEFT",20,y); d.safe:SetPoint("TOPRIGHT",-20,y)
    y=y-height(d.safe,24)
    d:SetHeight(math.max(420,-y+92))
    all[#all+1]=T("AI_GUIDE_WHERE"); all[#all+1]=T("AI_GUIDE_SAFE")
    -- one text for screen readers and tests
    d.body={text=table.concat(all,"\n")}
    local hidden=OmniViewDB and OmniViewDB.ui and OmniViewDB.ui.hideAiTip and true or false
    if d.hide.SetChecked then d.hide:SetChecked(hidden) end
    d.hideText:SetText(T("AI_GUIDE_HIDE"))
    d:Show(); d.pulse(true)
    return d
end
-- R4-149: the specification for an AI, one piece per AI profile; the last choice is kept
function S.ShowSpec(full)
    local Spec=ns.WorkspaceSpec
    local copy=ns.UI.CopyWindow
    local text=Spec.describe(lang(),full)
    if full then
        local ending=text:find("\n## Remember\n",1,true)
        if ending then
            text=text:sub(1,ending)..Spec.describeClient().."\n"..text:sub(ending)
        end
    end
    local count=select(2,text:gsub("[^\128-\191]",""))
    local title=T("LIB_SPEC_TITLE").." · "..T(full and "SPEC_FULL" or "SPEC_COMPACT")
    copy:ShowText(text,title,T("SPEC_NOTE",ns.Locale.number(count)))
    if full and copy.lost then
        -- R4-322: links alone left two of three wishes unanswered; the compact text works by itself and names the link
        copy:ShowText(Spec.describe(lang(),false),title,T("SPEC_FULL_LINK"))
    end
end
function S.OpenImport(fromBuilder)
    local Theme=ns.Theme
    local d=S.importDialog
    if not d then
        d=dialog(T("IMP_TITLE"),660,470)
        -- R2-04: opened from the builder, the same tabs lead back to Simple and Advanced
        d.tabs=ns.WorkspaceChrome.seg(d,{{"simple",T("CREATE_SIMPLE")},{"advanced",T("CREATE_ADVANCED")},{"import",T("CREATE_IMPORT")}},function(id)
            if id~="import" then S.OpenComponentBuilder(id) end
        end)
        d.tabs:SetPoint("TOPLEFT",14,-36)
        local hint=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        hint:SetPoint("TOPLEFT",14,-66); hint:SetPoint("RIGHT",-14,0); hint:SetText(T("IMP_HINT"))
        local box=CreateFrame("Frame",nil,d,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(box,"dark","border")
        box:SetPoint("TOPLEFT",14,-96); box:SetPoint("RIGHT",-14,0); box:SetHeight(200)
        local scroll=CreateFrame("ScrollFrame",nil,box,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",6,-6); scroll:SetPoint("BOTTOMRIGHT",-26,6)
        local edit=CreateFrame("EditBox",nil,scroll)
        edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetFontObject("GameFontHighlightSmall")
        edit:SetWidth(600); edit:SetMaxLetters(ns.WorkspaceJson.MAX_BYTES)
        edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        edit:SetScript("OnTextChanged",function() d:SetResult(nil,"") end)
        scroll:SetScrollChild(edit)
        box:EnableMouse(true)
        box:SetScript("OnMouseDown",function() edit:SetFocus() end)
        d.edit=edit
        d.status=Theme.CreateText(d,"GameFontHighlightSmall","text")
        d.status:SetPoint("TOPLEFT",box,"BOTTOMLEFT",0,-8); d.status:SetPoint("RIGHT",-14,0)
        d.status:SetJustifyH("LEFT")
        local function save(result,ws)
            if rawget(d,"result")~=result or not result or not d:IsShown() then return end
            local ids,message=S.SaveImport(result,ws)
            if #ids==0 then d.status:SetText(message or T("IMP_SPACE")); return end
            d.edit:SetText("")
            d:SetResult(nil,message or T("IMP_DONE",#ids))
        end
        d.save=Theme.CreateButton(d,T("IMP_CURRENT"),176,24,"primary",function() save(rawget(d,"result")) end)
        d.other=Theme.CreateButton(d,T("IMP_TARGET"),182,24,"default",function()
            local result=rawget(d,"result")
            if not result or result.workspace or result.look then return end
            local entries=S.workspaceChoices(S.visibleWorkspaces(),function(dest)
                for _,candidate in ipairs(S.visibleWorkspaces()) do
                    if candidate.ws==dest then return save(result,dest) end
                end
                d.status:SetText(T("IMP_SPACE"))
            end,S.activeWorkspace())
            if #entries>0 then S.BoardPopup(d.other,entries) end
        end)
        d.check=Theme.CreateButton(d,T("IMP_CHECK"),92,24,"default",function()
            local result,text=S.CheckImport(d.edit:GetText() or "")
            d:SetResult(result,text)
            -- R4-327: what was understood goes back to the AI, or the error it has to repair
            d.answer=not (result and result.look) and (d.edit:GetText() or "")~="" and ns.WorkspaceSpec.checkText(result and result.components,text,lang()) or nil
            if d.answer then d.ask:Show() end
        end)
        d.ask=Theme.CreateButton(d,T("IMP_ASK"),190,24,"default",function()
            local copy,answer=ns.UI.CopyWindow,rawget(d,"answer")
            if not answer or not (copy and copy.ShowText) then return end
            -- the copy window lies below dialogs: step aside and come back when it closes
            d:Hide(); copy:ShowText(answer,T("IMP_ASK"),T("IMP_ASK_NOTE"))
            local window=_G.OmniViewCopyWindow
            if window and window.HookScript and not rawget(d,"hooked") then
                d.hooked=true
                window:HookScript("OnHide",function() if rawget(d,"back") then d.back=nil; d:Show() end end)
            end
            d.back=true
        end)
        d.ask:SetPoint("BOTTOMLEFT",14,42); d.ask:SetTip(T("IMP_ASK_TIP"))
        d.save:SetPoint("BOTTOMRIGHT",-14,12)
        d.other:SetPoint("RIGHT",d.save,"LEFT",-8,0)
        d.check:SetPoint("RIGHT",d.other,"LEFT",-8,0)
        -- R3-04: notes other OmniView users posted in chat
        d.fromChat=Theme.CreateButton(d,T("CHAT_OFFERS"),150,24,"default",function() if S.OpenChatOffers then S.OpenChatOffers(d.fromChat) end end)
        d.fromChat:SetPoint("BOTTOMLEFT",14,12)
        function d:SetResult(result,text)
            self.result,self.answer=result,nil
            self.ask:Hide()
            self.status:SetText(text or "")
            self.status:SetTextColor(Theme.Color(result and "text" or "accent"))
            self.save:SetLabel(T(result and (result.look and "LOOK_APPLY" or result.workspace and "IMP_WORKSPACE_SAVE") or "IMP_CURRENT"))
            self.save:SetEnabled(result~=nil)
            self.other:SetEnabled(result~=nil and not result.workspace and not result.look and #S.visibleWorkspaces()>1)
        end
        d:SetResult(nil)
        S.importDialog=d
    end
    if fromBuilder and S.componentBuilder then d.tabs:Show(); d.tabs:SetValue("import") else d.tabs:Hide() end
    S.ShowWindowChild(d)
    d.edit:SetFocus()
    return d
end

-- HUD projections use the same renderer as the workspace and a saved copy of the definition.
local MAX_HUD=24 -- displays whose condition does not hold cost nothing (hudWaiting)
local function hudEntries()
    local state=S.workspaceState()
    if type(state.hud)~="table" then state.hud={} end
    return state.hud
end
-- R4-29 (owner 13.12.2026): a display stays linked to the workspace block it came from. The block gets a
-- stable id (item.uid, never exported or shared); the display shows the block itself, so every change in
-- the workspace or on the HUD shows in both places. Removing the block removes the display; removing the
-- display keeps the block. Displays from before the link stay independent copies.
function S.itemUid(item)
    if type(item)~="table" then return nil end
    if type(item.uid)~="string" then
        local n=S.workspaceState()
        n.nextUid=(tonumber(n.nextUid) or 0)+1
        item.uid="b"..n.nextUid
    end
    return item.uid
end
local function blocksOf(ws)
    local out={}
    for _,it in ipairs(type(ws.items)=="table" and ws.items or {}) do out[#out+1]=it end
    for p,page in pairs(type(ws.pages)=="table" and ws.pages or {}) do
        if p~=1 and type(page)=="table" and type(page.items)=="table" then
            for _,it in ipairs(page.items) do out[#out+1]={item=it,page=p} end
        end
    end
    for i,it in ipairs(out) do if not it.item then out[i]={item=it,page=1} end end
    return out
end
S.blocksOf=blocksOf
-- item, workspace, page of a linked display; false when its block or workspace is gone; nil when unlinked
function S.hudLink(entry)
    local l=type(entry)=="table" and entry.link
    if type(l)~="table" or type(l.uid)~="string" then return nil end
    for _,ws in ipairs(S.workspaceState().workspaces or {}) do
        if ws.id==l.ws then
            for _,b in ipairs(blocksOf(ws)) do if type(b.item)=="table" and b.item.uid==l.uid then return b.item,ws,b.page end end
            return false
        end
    end
    return false
end
-- Follows the linked blocks: same table, current definition, size of a canvas block; drops orphans.
local function syncHUD()
    local entries=hudEntries()
    local changed=false
    for i=#entries,1,-1 do
        local e=entries[i]
        local it=S.hudLink(e)
        if it==false then
            table.remove(entries,i); changed=true
        elseif it then
            e.item=it
            local def=ns.WorkspaceSpec.get(it.ref)
            if def and e.def~=def then e.def=def end
            if type(it.free)=="table" and tonumber(it.free.w) and tonumber(it.free.h)
                and (e.w~=it.free.w or e.h~=it.free.h) then e.w,e.h=it.free.w,it.free.h; changed=true end
        elseif type(e)=="table" and type(e.def)=="table" and e.def.builtin and e.def.id=="pre-damage-ability"
            and type(e.def.query)=="table" and e.def.query.source=="combat_damage" then
            e.def=ns.WorkspaceSpec.get(e.def.id)
            changed=true
        end
    end
    return changed
end
S.SyncHUD=syncHUD
-- the display's size goes to its linked canvas block as well
local function pushSize(entry)
    local it=S.hudLink(entry)
    if it and type(it.free)=="table" then it.free.w,it.free.h=entry.w,entry.h end
    return it
end
-- R3-12 (13.12.2026): the display's own look; redrawing the card shape (move, resize, refresh) restores
-- the card background, so this runs after every redraw, not only on refresh
local function styleProjection(card,entry)
    card:SetAlpha((rawget(card,"ruleAlpha") or 1)*math.max(0.2,math.min(1,tonumber(entry.opacity) or 1)))
    if entry.clear then
        hideStyledFrame(card)
        ns.Theme.SetBackdropAlpha(card,"card","border",0)
        if rawget(card,"shape") then card.shape:Hide() end
        for _,l in ipairs(rawget(card,"edges") or {}) do l:Hide() end
        for _,s in ipairs(rawget(card,"strips") or {}) do s:Hide() end
    end
end
S.StyleProjection=styleProjection
-- R4-74 (14.12.2026): lists, rows and other mouse-enabled parts of a display swallowed the mouse, so the
-- display moved and opened its menu only from its free edges. They now pass dragging and the right click on
-- to the display (a locked display does not move); their own left clicks (checklists, switches) stay.
local function forwardMouse(card,entry,frame,depth)
    depth=depth or 0
    if depth>8 then return end
    for _,child in ipairs({(frame or card):GetChildren()}) do
        if child~=card.grip and child~=card.menu and not rawget(child,"ovForward") then
            child.ovForward=true
            if child.IsMouseEnabled and child:IsMouseEnabled() then
                if child.RegisterForDrag then child:RegisterForDrag("LeftButton") end
                local up=child:GetScript("OnMouseUp")
                child:SetScript("OnMouseUp",function(self,button,...)
                    if button=="RightButton" and card.projection and not entry.locked and not rawget(self,"ovMenu") then S.OpenHUDMenu(entry,card) return end
                    if up then return up(self,button,...) end
                end)
                child:SetScript("OnDragStart",function() local f=card:GetScript("OnDragStart") if f then f(card) end end)
                child:SetScript("OnDragStop",function() local f=card:GetScript("OnDragStop") if f then f(card) end end)
            end
        end
        forwardMouse(card,entry,child,depth+1)
    end
end
S.ForwardHUDMouse=forwardMouse
local function positionProjection(card,entry)
    local screenW,screenH=UIParent:GetWidth(),UIParent:GetHeight()
    if not (screenW and screenH and screenW>0 and screenH>0) then return end
    local w=math.min(screenW,math.max(1,tonumber(entry.w) or 150))
    local h=math.min(screenH,math.max(1,tonumber(entry.h) or 70))
    local x=math.max(0,math.min(screenW-w,tonumber(entry.x) or (screenW-w)/2))
    local y=math.max(h,math.min(screenH,tonumber(entry.y) or (screenH+h)/2))
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x,y)
    card:SetSize(w,h)
    card.hudClear=entry.clear
    S.AdaptCard(card,w,h)
    local menu=type(entry.hudMenu)=="table" and entry.hudMenu or {}
    if menu.enabled then
        local size=math.min(w,h,math.max(12,math.min(48,tonumber(menu.size) or 20)))
        local x=math.max(0,math.min(100,tonumber(menu.x) or 100))/100
        local y=math.max(0,math.min(100,tonumber(menu.y) or 0))/100
        card.menu:ClearAllPoints()
        card.menu:SetPoint("TOPLEFT",card,"TOPLEFT",(w-size)*x,-(h-size)*y)
        card.menu:SetSize(size,size)
        card.menu:SetFrameLevel(card:GetFrameLevel()+ns.WorkspaceParts.MENU_LEVEL)
        card.menu.glyph:SetScale(size/16)
        local r,g,b=ns.WorkspaceTheme.rgb(menu.color or "#ffffff")
        for _,dot in ipairs(card.menu.glyph.parts) do dot:SetVertexColor(r,g,b,1) end
        card.menu:Show()
    end
    styleProjection(card,entry)
    forwardMouse(card,entry)
end
local function refreshHUDView()
    local view=S.views and S.views.hud
    if view and S.active=="hud" then S.pages.hud.refresh(view) end
end
local function projectionFrame(root,entry)
    local card=root.cards[entry]
    if card then return card end
    local view=entry.def.view
    local kind=ns.WorkspaceSpec.cardKind(entry.def)
    card=newCard(root,kind)
    card.projection,card.def,card.item,card.hudEntry=true,entry.def,entry.item,entry
    card.menu:SetScript("OnClick",function(self) S.OpenHUDMenu(entry,self) end)
    card.menu:SetScript("OnEnter",nil)
    card.menu:SetScript("OnLeave",nil)
    card:SetMovable(true)
    card:SetClampedToScreen(true)
    card:RegisterForDrag("LeftButton")
    -- R1-02: right click on a display: lock, options, hide, remove (no detour over the HUD tab)
    card:SetScript("OnMouseUp",function(self,button) if button=="RightButton" then S.OpenHUDMenu(entry,self) end end)
    card:SetScript("OnDragStart",function(self)
        if not entry.locked then self:StartMoving() end
    end)
    card:SetScript("OnDragStop",function(self)
        self:StopMovingOrSizing()
        local x,y=self:GetLeft(),self:GetTop()
        if x and y then entry.x,entry.y=x,y end
        positionProjection(self,entry)
    end)
    -- R3-02 (13.12.2026): size by dragging the lower right corner (pixel fields stay as an extra)
    local grip=CreateFrame("Frame",nil,card)
    grip:SetSize(16,16); grip:SetPoint("BOTTOMRIGHT",0,0)
    grip:SetFrameLevel((card:GetFrameLevel() or 1)+10)
    grip:EnableMouse(true)
    grip.tex=grip:CreateTexture(nil,"OVERLAY")
    grip.tex:SetAllPoints(); grip.tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetScript("OnMouseDown",function(self,button)
        if button~="LeftButton" or entry.locked or type(GetCursorPosition)~="function" then return end
        local scale=(UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
        local cx,cy=GetCursorPosition()
        local start={x=cx/scale,y=cy/scale,w=tonumber(entry.w) or 150,h=tonumber(entry.h) or 70}
        self:SetScript("OnUpdate",function()
            local nx,ny=GetCursorPosition()
            S.ResizeHUD(entry,start.w+(nx/scale-start.x),start.h-(ny/scale-start.y),true)
        end)
    end)
    grip:SetScript("OnMouseUp",function(self)
        self:SetScript("OnUpdate",nil)
        S.ResizeHUD(entry,entry.w,entry.h,false)
    end)
    card.grip=grip
    card.title:SetText(ns.WorkspaceSpec.titleOf(entry.def,entry.item,lang()))
    S.SetCardMeta(card,entry.def,entry.item.range or entry.def.range or entry.range)
    root.cards[entry]=card
    return card
end
S.HUD_ADAPT_EVERY=1/30
-- New size of a display (clamped like the options dialog); while dragging only the frame follows,
-- at the end the display is refreshed completely and an open options dialog shows the new numbers.
function S.ResizeHUD(entry,w,h,dragging)
    local root=S.hudRoot
    local card=root and root.cards[entry]
    local sw,sh=UIParent:GetWidth() or 1920,UIParent:GetHeight() or 1080
    local minW,minH=entry.bare and 24 or 60,entry.bare and 16 or 32
    local nw=math.floor(math.max(minW,math.min(sw,tonumber(w) or 150))+0.5)
    local nh=math.floor(math.max(minH,math.min(sh,tonumber(h) or 70))+0.5)
    -- R4-148 j: while dragging, a mouse standing still costs nothing, the frame follows every frame and
    -- its contents at most 30 times a second; the full refresh comes when the button is released
    if dragging then
        if nw==entry.w and nh==entry.h then return end
        entry.w,entry.h=nw,nh
        if not card then return end
        local screenW,screenH=UIParent:GetWidth(),UIParent:GetHeight()
        card:SetSize(math.min(screenW or nw,nw),math.min(screenH or nh,nh))
        local now=type(GetTime)=="function" and GetTime() or 0
        if now-(rawget(card,"adaptedAt") or -1)>=S.HUD_ADAPT_EVERY then
            card.adaptedAt=now
            S.AdaptCard(card,card:GetWidth() or nw,card:GetHeight() or nh)
            styleProjection(card,entry)
        end
        return
    end
    entry.w,entry.h=nw,nh
    -- R4-29: a linked canvas block takes the same size
    local it=pushSize(entry)
    if card then card.adaptedAt=nil; positionProjection(card,entry) end
    if it then refreshWorkspace() end
    if S.hudRebare then S.hudRebare(entry) end
    S.RefreshHUD()
    local d=S.hudOptions
    if d and d:IsShown() and rawget(d,"entry")==entry then
        d.loading=true
        d.w:SetText(tostring(entry.w)); d.h:SetText(tostring(entry.h))
        d.loading=nil
    end
end
function S.RemoveHUDEntry(entry)
    local list=hudEntries()
    for k,e in ipairs(list) do if e==entry then table.remove(list,k); break end end
    S.RefreshHUD()
    refreshHUDView()
end
-- R4-29: "Edit" on a display opens its block in the workspace with the same menu as there
function S.EditHUDLinked(entry)
    local it,ws,page=S.hudLink(entry)
    if not it then return nil end
    local n=S.workspaceState()
    n.active=ws.id
    ws.page=page>1 and page or nil
    S.Show("workspace")
    refreshWorkspace()
    local view=S.views and S.views.workspace
    for _,card in ipairs(view and view.cards or {}) do
        if rawget(card,"item")==it then return S.OpenItemMenu(card) end
    end
end
function S.OpenHUDMenu(entry,anchor)
    local entries={
        {T("HUD_FIX"),function() entry.locked=true; S.RefreshHUD(); refreshHUDView() end},
        {T("HUD_MENU_OPTIONS"),function() S.Show("hud"); S.OpenHUDOptions(entry) end},
        {T("HUD_WHEN"),topic="show",function() S.Show("hud"); S.OpenWhen(entry) end},
        {T("HUD_HIDE"),topic="show",function() entry.hidden=true; S.RefreshHUD(); refreshHUDView() end},
        -- R4-111: this display only on this character, or on all again
        {T(S.onlyThisChar(entry) and "WS_ALL_CHARS" or "WS_ONLY_CHAR"),topic="show",function()
            S.setCharProfile(entry,not S.onlyThisChar(entry)); S.RefreshHUD(); refreshHUDView()
        end},
        -- R4-19 (owner 13.12.2026): order among displays on the same layer (HUD_OPT_LAYER)
        S.LayerMenu(function(direction) S.MoveHUDLayer(entry,direction) end),
        {T("HUD_REMOVE"),function() S.RemoveHUDEntry(entry) end},
    }
    local linked=S.hudLink(entry)
    local shown=S.hudRoot and rawget(S.hudRoot,"cards") and S.hudRoot.cards[entry]
    if shown and not entry.locked then
        for _,e in ipairs(S.DataEntries(shown)) do entries[#entries+1]=e end
        for _,e in ipairs(S.TextEntries(shown)) do e.topic="text"; entries[#entries+1]=e end
    end
    if linked then table.insert(entries,1,{T("HUD_MENU_EDIT"),function() S.EditHUDLinked(entry) end}) end
    if not entry.locked then
        local item=linked or entry.item
        local inherited=item and item.parts and item.parts.bgHidden==true or false
        local hidden=entry.clear
        if hidden==nil then hidden=inherited end
        table.insert(entries,2,{T(hidden and "BG_SHOW" or "BG_HIDE"),function()
            local nextHidden=not hidden
            if nextHidden==inherited then entry.clear=nil else entry.clear=nextHidden end
            S.RefreshHUD()
        end})
        if entry.clear~=nil and linked then
            table.insert(entries,3,{T("HUD_BG_LINKED"),function() entry.clear=nil; S.RefreshHUD() end})
        end
    end
    return S.BoardPopup(anchor,S.MenuTopics(entries),true)
end
-- R4-19: displays on the same window layer (strata) are stacked by entry.z, then list order
S.HUD_LEVEL_STEP=ns.WorkspaceParts.MENU_LEVEL+4
local function sameStrata(entry)
    local s=S.HUD_STRATA[entry.layer] or "MEDIUM"
    return function(other) return type(other)=="table" and (S.HUD_STRATA[other.layer] or "MEDIUM")==s end
end
function S.MoveHUDLayer(entry,how)
    local entries=hudEntries()
    local index
    for i,e in ipairs(entries) do if e==entry then index=i end end
    if not index then return false end
    local ok=ns.WorkspaceLayout.restack(entries,function(e) return e.z end,function(e,z) e.z=z end,index,how,sameStrata(entry))
    S.RefreshHUD()
    return ok
end
local function stackHUD(root,entries)
    local order=ns.WorkspaceLayout.stackOrder(entries,function(e) return type(e)=="table" and e.z end)
    local base=(root.GetFrameLevel and root:GetFrameLevel()) or 1
    for n,i in ipairs(order) do
        local card=root.cards[entries[i]]
        if card and card.SetFrameLevel then card:SetFrameLevel(base+1+(n-1)*S.HUD_LEVEL_STEP) end
    end
end
-- R3-03 (13.12.2026): layer of a display against other windows (minimap, meters, chat …)
S.HUD_LAYERS={"back","normal","front","top"}
S.HUD_STRATA={back="BACKGROUND",normal="MEDIUM",front="HIGH",top="DIALOG"}
function S.RefreshHUD()
    local entries=hudEntries()
    local root=S.hudRoot
    if not root then
        if #entries==0 or not UIParent then return end
        root=CreateFrame("Frame",nil,UIParent)
        root:SetAllPoints(UIParent)
        root:SetFrameStrata("MEDIUM")
        root.cards={}
        local elapsed=0
        root:SetScript("OnUpdate",function(self,dt)
            elapsed=elapsed+dt
            S.SpreadFill(self)
            -- R4-82: once a second, like dedicated trackers (queries are cached, unchanged cards cost little)
            if elapsed<1 or rawget(self,"jobs") then return end
            elapsed=elapsed%1
            if syncHUD() then S.RefreshHUD(); return end
            local jobs={}
            for entry,card in pairs(self.cards) do
                if rawget(card,"def")~=entry.def then S.RefreshHUD(); return end
                jobs[#jobs+1]={card,entry}
            end
            S.SpreadFill(self,jobs)
        end)
        root:SetScript("OnSizeChanged",function(self)
            for entry,card in pairs(self.cards) do positionProjection(card,entry) end
        end)
        -- an event just happened (Workspace/Triggers.lua): look at the conditions in the next frame
        function S.WakeHUD() elapsed=1 end
        S.hudRoot=root
    end
    syncHUD()
    root.jobs=nil -- every display is filled below
    entries=hudEntries()
    local present={}
    local count=0
    for _,entry in ipairs(entries) do
        -- R4-111: displays of other characters are not built at all
        local mine=S.forThisChar(entry)
        if mine then count=count+1 end
        if count>MAX_HUD then break end
        -- a linked block may have changed its kind of view or its item table: build the display anew
        local old=root.cards[entry]
        if old and (rawget(old,"def")~=entry.def or rawget(old,"item")~=entry.item) then
            if old.kind~=ns.WorkspaceSpec.cardKind(entry.def) then old:Hide(); root.cards[entry]=nil
            else old.def,old.item=entry.def,entry.item end
        end
        if mine and type(entry)=="table" and type(entry.def)=="table" and type(entry.item)=="table" then
            present[entry]=true
            local card=projectionFrame(root,entry)
            S.UnmuteCard(card)
            card:EnableMouse(not entry.locked)
            if rawget(card,"grip") then if entry.locked then card.grip:Hide() else card.grip:Show() end end
            for _,col in ipairs(rawget(card,"columns") or {}) do col:EnableMouse(not entry.locked) end
            if rawget(card,"figure") then card.figure:lock(entry.locked) end
            positionProjection(card,entry)
            fillCard(card,entry)
            card:SetFrameStrata(S.HUD_STRATA[entry.layer] or "MEDIUM")
            -- the shape and colours come from AdaptCard (in positionProjection); repainting the plain card
            -- background here undid frameless shapes, own colours and "clear" until the next move (owner 13.12.2026)
            styleProjection(card,entry)
            forwardMouse(card,entry) -- rows made by fillCard
            if entry.hidden or rawget(card,"condHidden") then card:Hide() else card:Show() end
        end
    end
    for entry,card in pairs(root.cards) do
        if not present[entry] then
            card:Hide()
            root.cards[entry]=nil
        end
    end
    stackHUD(root,entries)
    if next(present) then root:Show() else root:Hide() end
    refreshHUDView()
end
function S.AddHUDCard(item,ws,w,h,x,y)
    local Spec=ns.WorkspaceSpec
    local def=Spec.get(item.ref)
    if not def then return nil end
    local entries=hudEntries()
    local mine=0
    for _,e in ipairs(entries) do if S.forThisChar(e) then mine=mine+1 end end
    if mine>=MAX_HUD then S.SetFooter(T("HUD_MAX",MAX_HUD)); return nil end
    local snapshot=Spec.export(def,lang())
    local entry={def=snapshot,item=Spec.copy(item),range=Spec.copy(ws.range),scope=ws.scope,scopeActor=ws.scopeActor,w=w,h=h,x=x,y=y,locked=false}
    -- R4-29: linked to the block (only blocks that live in a workspace)
    for _,b in ipairs(type(ws)=="table" and type(ws.id)=="number" and blocksOf(ws) or {}) do
        if b.item==item then entry.link={ws=ws.id,uid=S.itemUid(item)}; entry.item=item; break end
    end
    if not entry.link then entry.item.pos,entry.item.free=nil,nil end
    entries[#entries+1]=entry
    S.RefreshHUD()
    return entry
end

-- M5c (owner 12.12.2026): the HUD page follows Prototype_v5: one row per display with direct
-- actions (show/hide, lock, locate, options, remove), search, show/hide all and adding from the library.
local function hudTitle(entry) return ns.WorkspaceSpec.titleOf(entry.def,entry.item,lang()) end
local function hudState(entry)
    if not S.forThisChar(entry) then return T("HUD_STATE_OTHER") end
    local state=T(entry.hidden and "HUD_STATE_HIDDEN" or entry.locked and "HUD_STATE_LOCKED" or "HUD_STATE_FREE")
    return S.onlyThisChar(entry) and state.." · "..T("HUD_STATE_CHAR") or state
end
local BARE_HIDE={"title","period","viewType","caption"}
-- "Show value only" hides title, meta line and caption of this display (its own copy of the item).
local function setBare(entry,on)
    local P=ns.WorkspaceParts
    if not (P and entry.def.view=="metric") then entry.bare=nil; return end
    local w,h=tonumber(entry.w) or 150,tonumber(entry.h) or 70
    if on and not entry.bare then
        entry.savedParts=entry.item.parts and ns.WorkspaceSpec.copy(entry.item.parts) or false
        for _,id in ipairs(BARE_HIDE) do P.setHidden(entry.item,"metric",w,h,id,true,entry.def) end
        P.set(entry.item,"metric",w,h,"value",0,0,w,h,entry.def)
        entry.bare=true
    elseif not on and entry.bare then
        entry.item.parts=entry.savedParts or nil
        entry.savedParts,entry.bare=nil,nil
    end
end
-- "value only" depends on the size; re-apply it after a resize by dragging
function S.hudRebare(entry) if entry.bare then setBare(entry,false); setBare(entry,true) end end
local function flashProjection(entry)
    local root=S.hudRoot
    local card=root and root.cards[entry]
    if not card then return end
    local f=rawget(card,"flash")
    if not f then
        f=ns.Theme.CreatePanel(card,"none","accent")
        f:SetPoint("TOPLEFT",-3,3); f:SetPoint("BOTTOMRIGHT",3,-3)
        f:SetFrameLevel((card:GetFrameLevel() or 1)+20)
        card.flash=f
    end
    local shape=S.OutlineFor(card,card:GetWidth() or 1,card:GetHeight() or 1)
    for i=1,#(shape or {}),2 do shape[i],shape[i+1]=shape[i]+3,shape[i+1]+3 end
    ns.Theme.SetBackdropAlpha(f,"none","accent",S.ShapeFrame(f,shape,3) and 0 or 1)
    local left=2
    f:SetAlpha(1); f:Show()
    f:SetScript("OnUpdate",function(self,dt)
        left=left-(dt or 0)
        if left<=0 then self:SetScript("OnUpdate",nil); self:Hide() else self:SetAlpha(math.min(1,left)) end
    end)
end
function S.OpenHUDOptions(entry)
    local Theme,C=ns.Theme,ns.WorkspaceChrome
    local d=S.hudOptions
    if not d then
        d=dialog(T("HUD_OPT_TITLE"),420,416)
        local function field(key,y)
            local l=C.text(d,"small","muted"); l:SetPoint("TOPLEFT",14,y); l:SetText(T(key))
            local e=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
            Theme.ApplyBackdrop(e,"dark","border")
            e:SetPoint("TOPLEFT",150,y+5); e:SetSize(90,22)
            e:SetFontObject("GameFontHighlightSmall"); e:SetTextInsets(6,6,0,0)
            e:SetAutoFocus(false); e:SetNumeric(true); e:SetMaxLetters(4)
            e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
            e:SetScript("OnEnterPressed",function(self) self:ClearFocus(); d.apply() end)
            e:SetScript("OnEditFocusLost",function() d.apply() end)
            e:SetScript("OnTextChanged",function(self,user) if user then d.apply(true) end end)
            return e
        end
        -- R3-01 (13.12.2026): every change shows at once on the display; "Cancel" restores the state from
        -- opening, "Done" keeps it. While typing a size, incomplete numbers below the minimum wait for Enter.
        function d.apply(typing)
            local e=rawget(d,"entry")
            if not e or rawget(d,"loading") then return end
            local sw,sh=UIParent:GetWidth() or 1920,UIParent:GetHeight() or 1080
            local bare=d.bare:IsShown() and d.bare:GetChecked() and true or false
            local minW,minH=bare and 24 or 60,bare and 16 or 32
            local w,h=tonumber(d.w:GetText()),tonumber(d.h:GetText())
            if typing and ((w and w<minW) or (h and h<minH)) then return end
            e.w=math.max(minW,math.min(sw,w or e.w or 150))
            e.h=math.max(minH,math.min(sh,h or e.h or 70))
            e.opacity=math.max(0.2,math.min(1,(tonumber(rawget(d,"alphaValue")) or 100)/100))
            e.locked=d.lock:GetChecked() and true or false
            local clear=d.clear:GetChecked()==true
            if clear~=rawget(d,"clearChecked") then
                e.clear=clear and true or nil
                d.clearChecked=clear
            end
            local layer=rawget(d,"layerValue")
            e.layer=layer~="normal" and S.HUD_STRATA[layer] and layer or nil
            e.hudMenu={enabled=d.menuEnabled:GetChecked() and true or nil,
                x=math.max(0,math.min(100,tonumber(d.menuX:GetText()) or 100)),
                y=math.max(0,math.min(100,tonumber(d.menuY:GetText()) or 0)),
                size=math.max(12,math.min(48,tonumber(d.menuSize:GetText()) or 20)),color=rawget(d,"menuColorValue")}
            setBare(e,false); setBare(e,bare)
            pushSize(e)
            S.RefreshHUD()
        end
        d.w=field("HUD_OPT_W",-44)
        d.h=field("HUD_OPT_H",-74)
        d.alphaLabel=C.text(d,"small","muted"); d.alphaLabel:SetPoint("TOPLEFT",14,-106)
        d.alpha=Theme.CreateSlider(d,160,20,100,5,function(_,v) d.alphaValue=v; d.alphaLabel:SetText(T("HUD_OPT_ALPHA",v)); d.apply() end)
        d.alpha:SetPoint("TOPLEFT",150,-108)
        local function changed() d.apply() end
        d.lock=Theme.CreateCheckbox(d,T("HUD_OPT_LOCK"),changed); d.lock:SetPoint("TOPLEFT",14,-136)
        d.clear=Theme.CreateCheckbox(d,T("HUD_OPT_CLEAR"),changed); d.clear:SetPoint("TOPLEFT",14,-160)
        d.bare=Theme.CreateCheckbox(d,T("HUD_OPT_BARE"),changed); d.bare:SetPoint("TOPLEFT",14,-184)
        d.layer=Theme.CreateButton(d,"",150,22,"default",function()
            local i=1
            for k,id in ipairs(S.HUD_LAYERS) do if id==(rawget(d,"layerValue") or "normal") then i=k end end
            d.layerValue=S.HUD_LAYERS[i%#S.HUD_LAYERS+1]
            d.layer:SetLabel(T("HUD_OPT_LAYER",T("HUD_LAYER_"..d.layerValue)))
            d.apply()
        end)
        d.layer:SetPoint("TOPLEFT",254,-132)
        d.menuEnabled=Theme.CreateCheckbox(d,T("HUD_MENU_SHOW"),changed)
        d.menuEnabled:SetPoint("TOPLEFT",14,-210)
        d.menuX=field("HUD_MENU_X",-242)
        d.menuY=field("HUD_MENU_Y",-271)
        d.menuSize=field("HUD_MENU_SIZE",-300)
        d.menuColor=Theme.CreateButton(d,T("HUD_MENU_COLOR"),150,22,"default",function()
            ns.WorkspaceTheme.pick(rawget(d,"menuColorValue") or "#ffffff",nil,function(hex)
                if hex then d.menuColorValue=hex; d.apply() end
            end)
        end)
        d.menuColor:SetPoint("TOPLEFT",254,-237)
        local info=C.text(d,"small","muted"); info:SetPoint("TOPLEFT",14,-331); info:SetPoint("RIGHT",-14,0)
        info:SetJustifyH("LEFT"); info:SetText(T("HUD_OPT_INFO"))
        d.save=Theme.CreateButton(d,T("HUD_OPT_SAVE"),110,24,"primary",function()
            d.apply()
            d.before=nil
            d:Hide()
        end)
        d.save:SetPoint("BOTTOMRIGHT",-14,12)
        d.cancel=Theme.CreateButton(d,T("HUD_OPT_CANCEL"),100,24,"default",function()
            local e,b=rawget(d,"entry"),rawget(d,"before")
            if e and b then
                setBare(e,false)
                e.w,e.h,e.opacity,e.locked,e.clear,e.layer=b.w,b.h,b.opacity,b.locked,b.clear,b.layer
                e.hudMenu=b.hudMenu
                setBare(e,b.bare)
                pushSize(e)
                d.before=nil
                S.RefreshHUD()
            end
            d:Hide()
        end)
        d.cancel:SetPoint("RIGHT",d.save,"LEFT",-8,0)
        S.hudOptions=d
    end
    d.loading=true
    d.entry=entry
    d.before={w=entry.w,h=entry.h,opacity=entry.opacity,locked=entry.locked,clear=entry.clear,layer=entry.layer,bare=entry.bare and true or false,hudMenu=entry.hudMenu}
    local menu=type(entry.hudMenu)=="table" and entry.hudMenu or {}
    d.menuEnabled:SetChecked(menu.enabled==true)
    d.menuX:SetText(tostring(tonumber(menu.x) or 100)); d.menuY:SetText(tostring(tonumber(menu.y) or 0))
    d.menuSize:SetText(tostring(tonumber(menu.size) or 20)); d.menuColorValue=menu.color
    d.layerValue=S.HUD_STRATA[entry.layer] and entry.layer or "normal"
    d.layer:SetLabel(T("HUD_OPT_LAYER",T("HUD_LAYER_"..d.layerValue)))
    d.w:SetText(tostring(math.floor((tonumber(entry.w) or 150)+0.5)))
    d.h:SetText(tostring(math.floor((tonumber(entry.h) or 70)+0.5)))
    local alpha=math.floor((tonumber(entry.opacity) or 1)*100+0.5)
    d.alphaValue=alpha
    d.alpha:SetValue(alpha); d.alphaLabel:SetText(T("HUD_OPT_ALPHA",alpha))
    d.lock:SetChecked(entry.locked and true or false)
    d.clearChecked=entry.clear==true
    d.clear:SetChecked(d.clearChecked)
    d.bare:SetChecked(entry.bare and true or false)
    if entry.def.view=="metric" then d.bare:Show() else d.bare:Hide() end
    d.loading=nil
    S.ShowWindowChild(d)
    return d
end
local function hudRow(view,i)
    local Theme,C=ns.Theme,ns.WorkspaceChrome
    local row=view.rows[i]
    if row then return row end
    row=Theme.CreatePanel(view.list,"card","border")
    row:SetHeight(44)
    local function button(key,width,fn,style)
        local b=Theme.CreateButton(row,T(key),width,22,style or "default",function() if row.entry then fn(row.entry) end end)
        return b
    end
    row.remove=button("HUD_REMOVE",26,function(entry) S.RemoveHUDEntry(entry) end)
    row.remove:SetLabel("×")
    row.remove:SetPoint("RIGHT",-8,0)
    row.options=button("HUD_OPTIONS",78,function(entry) S.OpenHUDOptions(entry) end)
    row.options:SetPoint("RIGHT",row.remove,"LEFT",-4,0)
    row.locate=button("HUD_LOCATE",78,function(entry)
        entry.hidden=nil
        S.PreviewHUD(entry,10)
        S.Hide()
        flashProjection(entry)
    end)
    row.when=button("HUD_WHEN_ROW",70,function(entry) S.OpenWhen(entry) end)
    row.when:SetPoint("RIGHT",row.options,"LEFT",-4,0)
    row.locate:SetPoint("RIGHT",row.when,"LEFT",-4,0)
    row.lock=button("HUD_LOCK",88,function(entry) entry.locked=not entry.locked; S.RefreshHUD() end)
    row.lock:SetPoint("RIGHT",row.locate,"LEFT",-4,0)
    row.vis=button("HUD_HIDE",92,function(entry)
        -- R4-111: a display of another character can be shown here as well
        if not S.forThisChar(entry) then S.setCharProfile(entry,"add"); entry.hidden=nil
        else entry.hidden=not entry.hidden or nil end
        S.RefreshHUD()
    end)
    row.vis:SetPoint("RIGHT",row.lock,"LEFT",-4,0)
    row.title=C.text(row,"body","text")
    row.title:SetPoint("TOPLEFT",10,-6); row.title:SetPoint("RIGHT",row.vis,"LEFT",-8,0)
    row.title:SetJustifyH("LEFT"); row.title:SetWordWrap(false)
    row.geom=C.text(row,"small","muted")
    row.geom:SetPoint("TOPLEFT",10,-25); row.geom:SetPoint("RIGHT",row.vis,"LEFT",-8,0)
    row.geom:SetJustifyH("LEFT"); row.geom:SetWordWrap(false)
    view.rows[i]=row
    return row
end
local function refreshHUDPage(view)
    local entries=hudEntries()
    local visible=0
    for _,e in ipairs(entries) do if not e.hidden and S.forThisChar(e) then visible=visible+1 end end
    local mine=0
    for _,e in ipairs(entries) do if S.forThisChar(e) then mine=mine+1 end end
    view.summary:SetText(T("HUD_SUMMARY",#entries,visible))
    local q=(view.search:GetText() or ""):lower()
    local shown=0
    for _,entry in ipairs(entries) do
        local title=hudTitle(entry)
        if q=="" or title:lower():find(q,1,true) then
            shown=shown+1
            local row=hudRow(view,shown)
            row.entry=entry
            row.title:SetText(title)
            row.geom:SetText(T("HUD_GEOM",math.floor((tonumber(entry.w) or 0)+0.5),math.floor((tonumber(entry.h) or 0)+0.5),
                math.floor((tonumber(entry.x) or 0)+0.5),math.floor((tonumber(entry.y) or 0)+0.5),hudState(entry))
                ..(entry.def.visible and " · "..T("HUD_WHEN_STATE",ns.WorkspaceConditions.describe(entry.def.visible,lang(),S.Money)) or ""))
            row.vis:SetLabel(T(not S.forThisChar(entry) and "HUD_ADD_CHAR" or entry.hidden and "HUD_SHOW" or "HUD_HIDE"))
            row.lock:SetLabel(T(entry.locked and "HUD_UNLOCK" or "HUD_LOCK"))
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT",view.list,"TOPLEFT",0,-(shown-1)*48)
            row:SetPoint("RIGHT",view.list,"RIGHT",0,0)
            row:Show()
        end
    end
    for i=shown+1,#view.rows do view.rows[i].entry=nil; view.rows[i]:Hide() end
    view.list:SetHeight(math.max(1,shown*48))
    if shown==0 then
        view.empty:SetText(#entries==0 and (T("HUD_EMPTY").." "..T("HUD_TEXT")) or T("HUD_NONE_MATCH"))
        view.empty:Show()
    else view.empty:Hide() end
    view.showAll:SetEnabled(visible<mine)
    view.hideAll:SetEnabled(visible>0)
end
S.RegisterPage("hud","NAV_HUD",function(view)
    local Theme,C=ns.Theme,ns.WorkspaceChrome
    view.rows={}
    local eyebrow=C.eyebrow(view,T("HUD_EYEBROW"))
    eyebrow:SetPoint("TOPLEFT",0,0)
    view.summary=C.text(view,"h1","text")
    view.summary:SetPoint("TOPLEFT",0,-16)
    local function setAll(hidden)
        for _,e in ipairs(hudEntries()) do if S.forThisChar(e) then e.hidden=hidden or nil end end
        S.RefreshHUD()
    end
    view.hideAll=Theme.CreateButton(view,T("HUD_HIDE_ALL"),120,23,"default",function() setAll(true) end)
    view.hideAll:SetPoint("TOPRIGHT",0,-4)
    view.showAll=Theme.CreateButton(view,T("HUD_SHOW_ALL"),120,23,"default",function() setAll(false) end)
    view.showAll:SetPoint("RIGHT",view.hideAll,"LEFT",-6,0)
    local search=CreateFrame("EditBox",nil,view,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(search,"dark","border")
    search:SetPoint("TOPLEFT",0,-48); search:SetPoint("RIGHT",0,0); search:SetHeight(26)
    search:SetFontObject("GameFontHighlightSmall"); search:SetTextInsets(8,8,0,0)
    search:SetAutoFocus(false); search:SetMaxLetters(60)
    search:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    search:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    local hint=C.text(search,"small","muted")
    hint:SetPoint("LEFT",8,0); hint:SetText(T("HUD_SEARCH"))
    search:SetScript("OnTextChanged",function(self)
        if (self:GetText() or "")=="" then hint:Show() else hint:Hide() end
        refreshHUDPage(view)
    end)
    view.search=search
    local scroll=CreateFrame("ScrollFrame",nil,view,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",0,-84); scroll:SetPoint("BOTTOMRIGHT",-24,96)
    view.list=CreateFrame("Frame",nil,scroll)
    view.list:SetSize(600,1)
    scroll:SetScrollChild(view.list)
    scroll:SetScript("OnSizeChanged",function(self,w) view.list:SetWidth(math.max(200,tonumber(w) or self:GetWidth() or 600)) end)
    view.scroll=scroll
    view.empty=C.text(view,"body","muted")
    view.empty:SetPoint("TOPLEFT",0,-92); view.empty:SetPoint("RIGHT",0,0); view.empty:SetJustifyH("LEFT")
    local rule=C.rule(view,false)
    rule:SetPoint("BOTTOMLEFT",0,88); rule:SetPoint("BOTTOMRIGHT",0,88)
    -- R1-08: adding happens by dragging from the workspace; this tab only manages displays
    view.viewHUD=Theme.CreateButton(view,T("HUD_VIEW"),240,23,"default",function() S.Hide() end)
    view.viewHUD:SetPoint("BOTTOMRIGHT",0,52)
    local note=C.text(view,"small","muted")
    note:SetPoint("BOTTOMLEFT",0,20); note:SetPoint("RIGHT",0,0); note:SetJustifyH("LEFT")
    note:SetText(T("HUD_NOTE"))
end,refreshHUDPage)

-- Options -------------------------------------------------------------------------------------------
function S.ToggleOpenMap()
    local M=ns.WorkspaceMapView
    M.setOpenMap(not M.openMapOn())
    refreshWorkspace()
    S.RefreshHUD()
end
local function optionsBuild(view)
    local Theme,N=ns.Theme,ns.WorkspaceTheme
    local look=Theme.CreateCard(view,T("OPT_LOOK"))
    look:SetPoint("TOPLEFT"); look:SetPoint("RIGHT"); look:SetHeight(150)
    view.presets={}
    for i,p in ipairs(N.PRESETS) do
        local b=chip(look,N.presetName(p.id),function() N.choosePreset(p.id); S.Rebuild() end)
        b:SetWidth(160)
        b:SetPoint("TOPLEFT",12+(i-1)*168,-30)
        local swatch=b:CreateTexture(nil,"OVERLAY")
        swatch:SetTexture("Interface\\Buttons\\WHITE8x8"); swatch:SetSize(8,8); swatch:SetPoint("LEFT",8,0)
        swatch:SetVertexColor(N.rgb(p.id))
        b.id=p.id
        view.presets[i]=b
    end
    view.main=Theme.CreateButton(look,T("OPT_MAIN"),160,24,"default",function() S.header.mainOrb:Click() end)
    view.main:SetPoint("TOPLEFT",12,-64)
    view.accent=Theme.CreateButton(look,T("OPT_ACCENT"),160,24,"default",function() S.header.accentOrb:Click() end)
    view.accent:SetPoint("LEFT",view.main,"RIGHT",8,0)
    local hint=Theme.CreateText(look,"GameFontHighlightSmall","muted")
    hint:SetPoint("TOPLEFT",12,-100); hint:SetPoint("RIGHT",-12,0)
    hint:SetText(T("OPT_LOOK_HINT"))
    local lv=Theme.CreateCard(view,T("OPT_VIEW"))
    lv:SetPoint("TOPLEFT",look,"BOTTOMLEFT",0,-12); lv:SetPoint("RIGHT"); lv:SetHeight(160)
    view.lang=Theme.CreateButton(lv,"",180,24,"default",function() L.cycle(); S.Rebuild() end)
    view.lang:SetTip(T("TIP_OPT_LANG"))
    view.lang:SetPoint("TOPLEFT",12,-30)
    local function minimapLabel()
        local db=type(OmniViewDBChar)=="table" and OmniViewDBChar or {}
        return T(db.minimapIconVisible==false and "OPT_MINIMAP_OFF" or "OPT_MINIMAP_ON")
    end
    view.minimap=Theme.CreateButton(lv,minimapLabel(),180,24,"default",function()
        local db=type(OmniViewDBChar)=="table" and OmniViewDBChar or {}
        ns.UI.Launcher.SetShown(db.minimapIconVisible==false)
        view.minimap:SetLabel(minimapLabel())
    end)
    view.minimap:SetPoint("LEFT",view.lang,"RIGHT",8,0)
    -- R4-194 (owner 20.12.2026): the combat log question can be set here, not only by command
    local CL=ns.CombatLogConsent
    if CL and CL.mode then
        local function logLabel() return T("OPT_LOG",T("OPT_LOG_"..CL.mode())) end
        view.combatLog=Theme.CreateButton(lv,logLabel(),280,24,"default",function()
            local entries={}
            for _,mode in ipairs({"ask","always","never"}) do
                entries[#entries+1]={T("OPT_LOG_"..mode),function() CL.setMode(mode); view.combatLog:SetLabel(logLabel()) end}
            end
            S.BoardPopup(view.combatLog,entries)
        end)
        view.combatLog:SetTip(T("TIP_OPT_LOG"))
        view.combatLog:SetPoint("LEFT",view.minimap,"RIGHT",8,0)
    end
    view.history=Theme.CreateButton(lv,"",195,24,"default",function()
        ns.WorkspaceTheme.settings()
        OmniViewDB.ui.hideHistoryNotice=not OmniViewDB.ui.hideHistoryNotice or nil
        local board=S.views and S.views.workspace
        if board and board.content then S.RefreshBoard() end
        S.RefreshHUD()
        view.history:SetLabel(T(OmniViewDB.ui.hideHistoryNotice and "HISTORY_SHOW" or "HISTORY_HIDE"))
    end)
    view.history:SetTip(T("TIP_OPT_HISTORY"))
    view.history:SetPoint("TOPLEFT",12,-61)
    -- R4-42: the AI hint in the library can come back
    view.aiTip=Theme.CreateButton(lv,"",195,24,"default",function()
        ns.WorkspaceTheme.settings()
        OmniViewDB.ui.hideAiTip=not OmniViewDB.ui.hideAiTip or nil
        if S.libraryPanel and S.libraryPanel:IsShown() then S.ToggleLibrary(true) end
        view.aiTip:SetLabel(T(OmniViewDB.ui.hideAiTip and "AI_TIP_SHOW" or "AI_TIP_HIDE"))
    end)
    view.aiTip:SetTip(T("TIP_OPT_AITIP"))
    view.aiTip:SetPoint("LEFT",view.history,"RIGHT",8,0)
    -- R4-132 (owner 14.12.2026): explanations open on hover or on the middle mouse button
    local function tipLabel() return T("OPT_TIP_TRIGGER",T("OPT_TIP_"..Theme.TipTrigger())) end
    view.tipTrigger=Theme.CreateButton(lv,tipLabel(),230,24,"default",function()
        ns.WorkspaceTheme.settings()
        Theme.SetTipTrigger(Theme.TipTrigger()=="hover" and "middle" or "hover")
        view.tipTrigger:SetLabel(tipLabel())
    end)
    view.tipTrigger:SetTip(T("TIP_OPT_TIP_TRIGGER"))
    view.tipTrigger:SetPoint("LEFT",view.aiTip,"RIGHT",8,0)
    -- R4-80: the first setup can be run again
    view.setup=Theme.CreateButton(look,T("SETUP_AGAIN"),195,24,"primary",function()
        if ns.UI.Setup then ns.UI.Setup.Open(1) end
    end)
    view.setup:SetTip(T("TIP_OPT_SETUP"))
    view.setup:SetPoint("TOPRIGHT",-12,-4)
    -- R4-111: workspaces kept for other characters can be shown on this one as well
    view.otherWs=Theme.CreateButton(lv,"",260,24,"default",function()
        local entries={}
        for i,ws in ipairs(S.workspaceState().workspaces) do
            if not S.forThisChar(ws) then
                entries[#entries+1]={S.workspaceName(ws,i),function()
                    S.setCharProfile(ws,"add"); S.RefreshTabs(); S.Rebuild()
                end}
            end
        end
        if #entries>0 then S.BoardPopup(view.otherWs,entries) end
    end)
    view.otherWs:SetTip(T("TIP_OPT_OTHER_WS"))
    view.otherWs:SetPoint("TOPLEFT",12,-92)
    -- R4-237: only with OpenMap installed
    view.openMap=Theme.CreateButton(lv,"",230,24,"default",function()
        S.ToggleOpenMap()
        view.openMap:SetLabel(T(ns.WorkspaceMapView.openMapOn() and "OPT_OPENMAP_ON" or "OPT_OPENMAP_OFF"))
    end)
    view.openMap:SetTip(T("TIP_OPT_OPENMAP"))
    view.openMap:SetPoint("LEFT",view.otherWs,"RIGHT",8,0)
    local ch=Theme.CreateText(lv,"GameFontHighlightSmall","muted")
    ch:SetPoint("TOPLEFT",12,-126); ch:SetPoint("RIGHT",-12,0)
    ch:SetText(T("OPT_VIEW_HINT"))
    -- error report (owner's wish 11.12.2026: one or two clicks, evidence included)
    local rep=Theme.CreateCard(view,T("REP_TITLE"))
    rep:SetPoint("TOPLEFT",lv,"BOTTOMLEFT",0,-12); rep:SetPoint("RIGHT"); rep:SetHeight(150)
    -- R4-114 (owner 14.12.2026): problem or suggestion
    local kind="bug"
    local hint
    view.repKind=Theme.CreateButton(rep,T("REP_KIND_BUG"),150,24,"default",function()
        kind=kind=="bug" and "idea" or "bug"
        view.repKind:SetLabel(T(kind=="bug" and "REP_KIND_BUG" or "REP_KIND_IDEA"))
        hint:SetText(T(kind=="bug" and "REP_HINT" or "REP_HINT_IDEA"))
    end)
    view.repKind:SetPoint("TOPRIGHT",-12,-30)
    local box=CreateFrame("EditBox",nil,rep,Theme.BACKDROP_TEMPLATE)
    box:SetPoint("TOPLEFT",12,-30); box:SetPoint("RIGHT",view.repKind,"LEFT",-8,0); box:SetHeight(24)
    Theme.ApplyBackdrop(box,"dark","border")
    box:SetFontObject("GameFontHighlightSmall"); box:SetTextInsets(8,8,0,0); box:SetAutoFocus(false); box:SetMaxLetters(300)
    hint=Theme.CreateText(box,"GameFontHighlightSmall","disabled")
    hint:SetPoint("LEFT",8,0); hint:SetText(T("REP_HINT"))
    box:SetScript("OnTextChanged",function(self) if (self:GetText() or "")=="" then hint:Show() else hint:Hide() end end)
    box:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    view.comment=box
    local text=Theme.CreateText(rep,"GameFontHighlightSmall","muted")
    text:SetPoint("TOPLEFT",12,-60); text:SetPoint("RIGHT",-12,0)
    text:SetText(T("REP_TEXT"))
    local function queue()
        if not (box:GetText() or ""):find("%S") then view.repState:SetText(T("REP_EMPTY")); return end
        ns.Diag.queueReport(box:GetText(),nil,kind)
        box:SetText("")
        view.repState:SetText(T("REP_SENT"))
        S.ConfirmReport()
    end
    view.repCopy=Theme.CreateButton(rep,T("REP_COPY"),160,24,"default",function()
        local report="omniview.feedback@proton.me"
        if ns.UI.CopyWindow and ns.UI.CopyWindow.ShowText then ns.UI.CopyWindow:ShowText(report,T("REP_COPY")) end
    end)
    view.repCopy:SetPoint("BOTTOMLEFT",12,10)
    view.repQueue=Theme.CreateButton(rep,T("REP_SEND"),160,24,"primary",queue)
    view.repQueue:SetPoint("LEFT",view.repCopy,"RIGHT",8,0)
    view.repState=Theme.CreateText(rep,"GameFontHighlightSmall","text")
    view.repState:SetPoint("LEFT",view.repQueue,"RIGHT",12,0); view.repState:SetPoint("RIGHT",-12,0)
    view.repState:SetWordWrap(false)
end
-- R4-128 (owner 14.12.2026: sent twice because nothing visibly happened): a clear confirmation window
function S.ConfirmReport()
    if not StaticPopupDialogs or not StaticPopup_Show then return end
    StaticPopupDialogs.OMNIVIEW_REPORT_DONE={text=T("REP_CONFIRM"),button1=OKAY or "OK",timeout=0,whileDead=true,hideOnEscape=true}
    StaticPopup_Show("OMNIVIEW_REPORT_DONE")
end

-- R4-119/120 (owner 14.12.2026: the report card was not found): a small report window, opened from the
-- header of every page. Store local drafts only, including for older Companions.
function S.OpenReport()
    local Theme,C=ns.Theme,ns.WorkspaceChrome
    local d=rawget(S,"reportDialog")
    if not d then
        d=Theme.CreatePanel(UIParent,"panel","accent")
        d:SetSize(480,300); d:SetFrameStrata("DIALOG"); d:SetToplevel(true)
        d:SetPoint("CENTER",0,60); d:EnableMouse(true); d:SetMovable(true); d:SetClampedToScreen(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart",d.StartMoving); d:SetScript("OnDragStop",d.StopMovingOrSizing)
        local title=Theme.CreateText(d,"GameFontNormal","accent")
        title:SetPoint("TOPLEFT",14,-12); title:SetPoint("RIGHT",-44,0); title:SetJustifyH("LEFT")
        title:SetText(T("REP_TITLE"))
        local close=Theme.CreateCloseButton(d,function() d:Hide() end)
        close:SetPoint("TOPRIGHT",-10,-8)
        d.kind="bug"
        local hint
        d.kindButton=Theme.CreateButton(d,T("REP_KIND_BUG"),150,24,"default",function(self)
            d.kind=d.kind=="bug" and "idea" or "bug"
            self:SetLabel(T(d.kind=="bug" and "REP_KIND_BUG" or "REP_KIND_IDEA"))
            hint:SetText(T(d.kind=="bug" and "REP_HINT" or "REP_HINT_IDEA"))
        end)
        d.kindButton:SetPoint("TOPLEFT",14,-38)
        local frame=Theme.CreatePanel(d,"dark","border")
        frame:SetPoint("TOPLEFT",14,-68); frame:SetPoint("RIGHT",-14,0); frame:SetHeight(84)
        local box=CreateFrame("EditBox",nil,frame)
        box:SetPoint("TOPLEFT",8,-6); box:SetPoint("BOTTOMRIGHT",-8,6)
        box:SetMultiLine(true); box:SetAutoFocus(false); box:SetMaxLetters(300)
        box:SetFontObject("GameFontHighlightSmall")
        hint=Theme.CreateText(frame,"GameFontHighlightSmall","disabled")
        hint:SetPoint("TOPLEFT",10,-8); hint:SetText(T("REP_HINT"))
        box:SetScript("OnTextChanged",function(self) if (self:GetText() or "")=="" then hint:Show() else hint:Hide() end end)
        box:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        frame:EnableMouse(true); frame:SetScript("OnMouseDown",function() box:SetFocus() end)
        d.box=box
        local text=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        text:SetPoint("TOPLEFT",frame,"BOTTOMLEFT",0,-10); text:SetPoint("RIGHT",-14,0)
        text:SetJustifyH("LEFT"); text:SetWordWrap(true); text:SetText(T("REP_TEXT"))
        -- R4-125 (owner 14.12.2026): a short pointer to the Companion for players without it
        local tip=Theme.CreateText(d,"GameFontHighlightSmall","accent")
        tip:SetPoint("TOPLEFT",text,"BOTTOMLEFT",0,-8); tip:SetPoint("RIGHT",-14,0)
        tip:SetJustifyH("LEFT"); tip:SetWordWrap(true); tip:SetText(T("REP_COMPANION",ns.constants.COMPANION_URL or "").."\n"..ns.UI.CompanionNote.text(true))
        d.tip=tip
        d.state=Theme.CreateText(d,"GameFontHighlightSmall","good")
        d.state:SetPoint("BOTTOMLEFT",14,46); d.state:SetPoint("RIGHT",-14,0); d.state:SetJustifyH("LEFT")
        d.copy=Theme.CreateButton(d,T("REP_COPY"),150,24,"default",function()
            local report="omniview.feedback@proton.me"
            if ns.UI.CopyWindow and ns.UI.CopyWindow.ShowText then
                ns.UI.CopyWindow:ShowText(report,T("REP_COPY"),ns.UI.CompanionNote.offer() and T("REP_COMPANION",ns.constants.COMPANION_URL or "").."\n"..ns.UI.CompanionNote.text(true) or nil)
            end
        end)
        d.copy:SetPoint("BOTTOMLEFT",14,12)
        d.send=Theme.CreateButton(d,T("REP_SEND"),150,24,"primary",function()
            if not (box:GetText() or ""):find("%S") then d.state:SetText(T("REP_EMPTY")); return end
            ns.Diag.queueReport(box:GetText(),nil,d.kind)
            box:SetText(""); box:ClearFocus()
            d.state:SetText(T("REP_SENT"))
            d:Hide()
            S.ConfirmReport()
        end)
        d.send:SetPoint("BOTTOMRIGHT",-14,12)
        -- the info text decides the height, so nothing is cut off in either language
        local function high(fs) return math.ceil(fs.GetStringHeight and fs:GetStringHeight() or 40) end
        -- R4-206: no pointer to the Companion once it is installed
        function d.fit()
            local offer=ns.UI.CompanionNote.offer()
            tip:SetShown(offer)
            d:SetHeight(math.max(300,68+84+10+high(text)+(offer and 8+high(tip) or 0)+16+16+46))
        end
        S.reportDialog=d
    end
    d.fit()
    d.state:SetText("")
    d:Show(); d:Raise()
    d.box:SetFocus()
    return d
end

local function optionsRefresh(view)
    local N=ns.WorkspaceTheme
    local t=N.settings()
    view.history:SetLabel(T(OmniViewDB.ui.hideHistoryNotice and "HISTORY_SHOW" or "HISTORY_HIDE"))
    view.aiTip:SetLabel(T(OmniViewDB.ui.hideAiTip and "AI_TIP_SHOW" or "AI_TIP_HIDE"))
    view.openMap:SetShown(ns.WorkspaceMapView.openMap()~=nil)
    view.openMap:SetLabel(T(ns.WorkspaceMapView.openMapOn() and "OPT_OPENMAP_ON" or "OPT_OPENMAP_OFF"))
    if view.tipTrigger then view.tipTrigger:SetLabel(T("OPT_TIP_TRIGGER",T("OPT_TIP_"..ns.Theme.TipTrigger()))) end
    if view.otherWs then
        local n=0
        for _,ws in ipairs(S.workspaceState().workspaces) do if not S.forThisChar(ws) then n=n+1 end end
        view.otherWs:SetLabel(T("OPT_OTHER_WS",n)); view.otherWs:SetEnabled(n>0)
    end
    for _,b in ipairs(view.presets) do b:SetActive(b.id==t.preset and t.accent==t.preset and t.main==nil) end
    view.lang:SetLabel(T("LANGUAGE",T("LANG_"..L.choice())))
    if ns.Diag then
        local c=ns.Diag.counts()
        view.repState:SetText(T("REP_STATE",#ns.Diag.entries(),c.error or 0,c.warn or 0))
    end
end
S.RegisterPage("options","NAV_OPTIONS",optionsBuild,optionsRefresh)
