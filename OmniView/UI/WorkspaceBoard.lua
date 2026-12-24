local _,ns=...
-- the workspace board: components at their grid or canvas places, pages, edit mode
-- (drag, resize, snap preview), annotations (text, arrow, icon) and workspace sharing (workspace/1).
-- All places and annotations live in Workspace/Layout.lua; this file only draws them and turns the
-- player's own mouse actions into Layout calls. Nothing is recalculated when the window changes
-- size or the edit mode toggles: the same stored values give the same anchors.
local S=ns.UI.Standalone
local Loc=ns.Locale
local function T(key,...) return Loc.get(key,...) end

local TEXT={
    de={CHART_BARS="Als Säulen zeigen",CHART_LINE="Als Linie zeigen",CHART_AXIS_ON="Achsen zeigen",CHART_AXIS_OFF="Achsen ausblenden",CONTENT_TEXT="Text bearbeiten",CONTENT_TASKS="Aufgaben bearbeiten",MENU_ELEMENT="Ganzes Element …",TASK_ADD="+ Aufgabe",SAVE="Speichern",ROW_ADD="+ Zeile",ROW_DELETE="Letzte Zeile löschen",AS_TEXT="Alles als Text bearbeiten …",AS_TEXT_LIST="Eine Aufgabe je Zeile. Höchstens %d Zeilen.",AS_TEXT_SHEET="Eine Tabellenzeile je Zeile, Zellen mit Tabulator oder Semikolon trennen. Aus Excel kopierte Zellen passen so.",CELL_TITLE="Spaltenname",HEADER_ON="Kopfzeile zeigen",HEADER_OFF="Kopfzeile ausblenden",TASK_DELETE="Aufgabe löschen",TASK_NEW="Aufgabe %d",COLUMN_ADD="+ Spalte",COLUMN_DELETE="Spalte löschen",SYMBOLS_CHECK="Symbole: nur Haken",SYMBOLS_STATUS="Symbole: Haken, Kreuz, Warnung",CONTENT_TITLE="Überschrift ändern",
        CONTENT_value="Zähler wählen",CONTENT_chart="Verlauf wählen",CONTENT_table="Tabellendaten wählen",
        CONTENT_TOTAL="Gesamt anzeigen",CONTENT_HOUR="Pro Stunde anzeigen",CONTENT_FLOOR="Auf ganze Zahl abrunden",CONTENT_FLOOR_OFF="Nicht mehr abrunden",CONTENT_COLUMNS="Spalten bearbeiten",
        COLUMN_formula="Formel aus Kennzahl",COLUMN_key="Gruppe",COLUMN_value="Messwert",COLUMN_count="Anzahl",COLUMN_share="Anteil",COLUMN_icon="Symbol",COLUMN_check="Häkchen",COLUMN_toggle="Preiswahl",
        PIECE_NEW_control_switch="Schalter (an/aus)",PIECE_NEW_control_cycle="Durchschalter",PIECE_NEW_control_number="Zahl",PIECE_NEW_control_text="Textfeld",PIECE_NEW_control_now="Knopf „Jetzt setzen“",PIECE_NEW_control_stopwatch="Stoppuhr",PIECE_NEW_control_button="Knopf mit Aktionen",PIECE_NEW_control_list="Aufklappliste",PIECE_NEW_control_select="Auswahl aus Tabellenklick",PIECE_NEW_control_slot="Feld zum Hineinziehen",TIP_PIECE_NEW_control_slot="Zieh einen Gegenstand aus der Tasche hinein. Zahlen, Listen und Diagramme, die dieses Feld benutzen, zeigen dann diesen Gegenstand.",DISPLAY_select_line="Textzeile",DISPLAY_select_slot="Feld zum Hineinziehen",SLOT_ONDROP="Beim Hineinziehen …",SLOT_NUMBER="Nummer oder Link eingeben …",SLOT_CLEAR="Feld leeren",PIECE_NEW_control_time="Zeitschieber",TIME_RANGE="Gesamter Zeitraum",TIME_WINDOW="Zeigt",TIME_WINDOW_all="alles bis zum Zeitpunkt",TIME_SPEED="Dauer beim Abspielen",TIME_SECONDS="%d Sekunden",ACT_time_start="%s an den Anfang",ACT_time_end="%s ans Ende (jetzt)",
        CTRL_ADD="Bedienelement hinzufügen",PIECE_control="Bedienelement %d",CTRL_NAME="Name (für Filter und Formeln)",CTRL_LABEL="Beschriftung",CTRL_OPTIONS="Auswahl",CTRL_OPTION_ADD="+ Auswahl",CTRL_OPTION_NEW="Auswahl %d",CTRL_OPTION_VALUE="Wert: %s",CTRL_NO_VALUE="keine Einschränkung",CTRL_OPTION_FREE="Anderer Wert …",CTRL_OPTION_DELETE="Auswahl löschen",
        CTRL_START="Startwert",CTRL_MIN="Kleinster Wert",CTRL_MAX="Größter Wert",CTRL_STEP="Schrittweite",CTRL_UNLIMITED="(leer = keine Grenze)",CTRL_BAD="Das passt nicht: Name nur aus Buchstaben, Ziffern, _ und -, jeden Wert nur einmal.",
        CTRL_RESET="Zahlen hier ab Klick neu zählen",CTRL_RESET_DONE="Der Knopf setzt jetzt die Zahlen dieser Anzeige zurück.",CTRL_RESET_NONE="Hier gibt es keine Zahlen, die der Knopf zurücksetzen könnte.",
        TIP_CTRL_RESET="Verbindet den Knopf mit den Zahlen dieser Anzeige. Nach jedem Klick beginnen sie wieder bei null.",
        BTN_ACTIONS="Aktionen beim Klick",BTN_ACTION_ADD="+ Aktion",BTN_NO_TARGET="Zuerst ein Bedienelement oder eine Stoppuhr hinzufügen",BTN_UP="Nach oben",BTN_DOWN="Nach unten",BTN_DELETE="Aktion löschen",BTN_MAX="Höchstens %d Aktionen",
        BTN_CONFIRM="Rückfrage vor dem Klick …",BTN_CONFIRM_HINT="Frage, die vor dem Ausführen kommt. Leer = keine Rückfrage.",BTN_ACTIVE="Hervorheben, wenn …",BTN_ENABLED="Nur nutzbar, wenn …",BTN_ALWAYS_PLAIN="Nie hervorheben",BTN_ALWAYS_ON="Immer nutzbar",BTN_TIMER="eine Stoppuhr läuft",
        ACT_set="%s auf %s setzen",WARNINGS="Warnungen",WARN_ADD="+ Warnung",WARN_RULE="Warnung",WARN_BAGS="Freie Taschenplätze unter …",WARN_BAGS_TEXT="Taschen fast voll",WARN_ALWAYS_ON="auch melden, wenn die Anzeige nicht zu sehen ist",WARN_ALWAYS_OFF="nur melden, wenn die Anzeige zu sehen ist",WARN_GROUP="Leben eines Gruppenmitglieds unter … %",WARN_GROUP_TEXT="Gruppe braucht Heilung",WARN_HEALTH="Leben unter … %",WARN_HEALTH_TEXT="Leben niedrig",WARN_GOLD="Gold unter …",WARN_GOLD_TEXT="Weniger als %s Gold",WARN_METRIC_ADD_lt="Kennzahl unter …",WARN_METRIC_ADD_gt="Kennzahl über …",WARN_FIXED="feste Zahl …",WARN_FIELD="Zahl aus „%s“",WARN_LIMIT="Grenze",WARN_LIMIT_GOLD="Grenze in Gold",WARN_METRIC_lt="%s unter %s",WARN_METRIC_gt="%s über %s",WARN_SOUND_OFF="ohne Ton",WARN_SOUND_warning="Ton: Warnung",WARN_SOUND_alarm="Ton: Wecker",WARN_SOUND_ping="Ton: kurzer Hinweis",WARN_TEXT="Text der Warnung …",WARN_FRAME_ON="roten Rahmen zeigen",WARN_FRAME_OFF="ohne roten Rahmen",LIVE_LOWEST="Wenigstes Leben zuerst",LIVE_LOWEST_OFF="Reihenfolge der Gruppe",WARN_BLINK_ON="Rahmen blinken lassen",WARN_BLINK_OFF="nicht mehr blinken",WARN_DELETE="Warnung löschen",WARN_PIECE="Einzelnen Baustein ändern",WARN_PIECE_HIDE="Dabei ausblenden",WARN_PIECE_KEEP="Dabei nicht mehr ausblenden",WARN_DO="Beim Beginn auch …",ACT_RECORD="Eintrag hinzufügen in …",ACT_RECORD_NEW="neue Liste …",ACT_RECORD_FROM="Text aus „%s“",ACT_RECORD_TEXT="fester Text …",ACT_RECORD_VALUE="Wert von jetzt festhalten …",ACT_RECORD_GOAL="Ziel, das ab dem Klick mitzählt …",ACT_GOAL_ASK="Ziel für „%s“ (Gold in Kupfer)",ACT_record_goal=" (Ziel %s)",ACT_record="Eintrag in „%s“: %s",ACT_record_kept=" (Wert festgehalten)",ACT_entry_toggle="%s: erledigt umschalten",ACT_entry_done="%s: als erledigt markieren",ACT_entry_undone="%s: wieder offen",ACT_entry_delete="%s: Eintrag löschen",ACT_entry_text="%s: Text ändern …",WATCH_ONSTOP="Beim Stopp …",COLUMN_entry_done="Erledigt-Häkchen",COLUMN_delete_entry="Löschen-Knopf",ACT_set_free="%s auf … setzen",ACT_add="%s um %s ändern",ACT_add_free="%s um … ändern",ACT_toggle="%s umlegen",ACT_on="%s einschalten",ACT_off="%s ausschalten",ACT_next="%s: nächste Auswahl",ACT_prev="%s: vorige Auswahl",ACT_reset="%s auf Anfang",ACT_now="%s: neu zählen ab jetzt",
        ACT_watch_start="%s starten",ACT_watch_pause="%s pausieren",ACT_watch_resume="%s fortsetzen",ACT_watch_stop="%s stoppen",ACT_watch_toggle="%s starten, pausieren, fortsetzen",ACT_watch_restart="%s: neue Runde (stoppen und neu starten)",
        ACT_fold_toggle="Fläche ein- und ausklappen",ACT_fold_open="Fläche aufklappen",ACT_fold_close="Fläche einklappen",ACT_ALL="alle",
        LOOK_FONT="Schriftart",BLOOK_font_quest="Schreibschrift",BLOOK_font_fight="Plakatschrift",LOOK_FONT_same="wie das Element",LOOK_KIND="Anzeigeform",LOOK_none="nur die Zahl",LOOK_bar="Balken",LOOK_column="Säule",LOOK_ring="Ring",LOOK_arc="Tacho",LOOK_cells="Kästchen",
        LOOK_GOAL="Voll bei …",LOOK_GOAL_ASK="Bei welchem Wert ist die Anzeige voll?",LOOK_THICK="Dicker Ring",LOOK_NUMBER="Zahl anzeigen",LOOK_TRACK="Farbe des leeren Teils",LOOK_CELLS="Anzahl Kästchen",LOOK_EVEN="Immer kreisrund",LOOK_FIT="Form halten beim Ziehen",LOOK_LINES="Trennlinien zeigen",
        COLUMN_COLOR="Schriftfarbe",COLUMN_BARCOLOR="Balkenfarbe",COLUMN_BARWIDE="Balken hinter der ganzen Zeile",ICON_SHOW="Bild",ICON_SYMBOL="Symbol wählen",ICON_ITEM="Bild eines Gegenstands (Nummer) …",ICON_SPELL="Bild einer Fähigkeit (Nummer) …",ICON_ROUND="Rundes Bild",ICON_ASK="Nummer eingeben",
        COLLAPSE_START="Beginnt eingeklappt",SIZE_START="Diese Größe als Startgröße merken",PIECE_icon="Bild %d",PIECE_NEW_icon="Bild oder Symbol",TIP_PIECE_NEW_icon="Ein Symbol, das Bild eines Gegenstands oder einer Fähigkeit.",
        BLOOK="Aussehen des Knopfs",BLOOK_SHAPE="Form",BLOOK_shape_round="Abgerundet",BLOOK_shape_rect="Eckig",BLOOK_shape_pill="Pille",BLOOK_shape_circle="Kreis",BLOOK_shape_none="Ohne Rahmen",BLOOK_FILL="Füllfarbe",BLOOK_BORDER="Rahmenfarbe",BLOOK_TEXT="Schriftfarbe",BLOOK_ICON="Symbol",BLOOK_NO_ICON="kein Symbol",BLOOK_SHOW="Zeigt",BLOOK_show_text="nur Text",BLOOK_show_icon="nur Symbol (Text als Hinweis)",BLOOK_show_both="Symbol und Text",
        BLOOK_FONT="Schrift",BLOOK_font_text="normal",BLOOK_font_head="Überschrift",BLOOK_OUTLINE="Schrift mit Umriss",BLOOK_SIZE="Schriftgröße",BLOOK_BW="Rahmendicke",BLOOK_RADIUS="Eckrundung",BLOOK_STATE_active="Wenn aktiv …",BLOOK_STATE_hover="Unter der Maus …",BLOOK_STATE_pressed="Beim Drücken …",BLOOK_STATE_disabled="Wenn ausgegraut …",BLOOK_RESET="Aussehen zurücksetzen",
        DISPLAY="Darstellung",DISPLAY_switch_check="Häkchen",DISPLAY_switch_button="Umschaltknopf",DISPLAY_cycle_button="Ein Knopf zum Durchschalten",DISPLAY_cycle_tabs="Reiter nebeneinander",DISPLAY_stopwatch_text="Uhr mit Textknöpfen",DISPLAY_stopwatch_icons="Symbolleiste (Start/Pause, Uhr, Stopp)",
        BLOOK_ALL="Knopf-Aussehen der ganzen Fläche",COLLAPSE="Einklappen",COLLAPSE_OFF="nicht einklappbar",COLLAPSE_ARROW="ganz, nur der Pfeil bleibt",COLLAPSE_KEEP="bis auf die obere Leiste (%d %% der Höhe)",COLLAPSE_WINDOW="bis auf einen Ausschnitt …",COLLAPSE_WINDOW_HINT="Ausschnitt in Prozent der Fläche: links, oben, Breite, Höhe, z. B. „60 0 40 15“",COLLAPSE_EDGE_left="linke Kante bleibt stehen",COLLAPSE_EDGE_right="rechte Kante bleibt stehen",FOLDED_PLACE="Eingeklappt …",FOLDED_PLACE_SET="eigene Stelle im Ausschnitt …",FOLDED_PLACE_CLEAR="an der normalen Stelle",
        SEL_EMPTY="Wenn nichts gewählt ist …",SEL_EMPTY_all="alles zeigen",SEL_EMPTY_none="nichts zeigen",SEL_UNIT="Gewählten Wert zeigen als …",SEL_UNIT_plain="Zahl oder Text",SEL_LIST="Aufklappliste mit …",SEL_LIST_none="Keine Liste, füllt ein Tabellenklick",SEL_SPAN="Auswahl ist eine Zeitspanne aus …",SEL_SPAN_none="keine Zeitspanne",
        SEL_TABLE="Klick auf Zeile wählt für …",SEL_TABLE_none="nichts (Zeilen nicht anklickbar)",SEL_TABLE_NEW="+ neue Auswahl anlegen",SEL_NONE_YET="Keine Auswahl auf dieser Fläche",
        COLUMN_EMPTY="Wort für leere Felder …",TABLE_EMPTY="Text für die leere Tabelle …",RANGE_PICK="Zeitraum aus Stoppuhr oder Auswahl …",CTRL_OPTION_DAY="Tag dieser Woche",CTRL_SCOPE="Schaltet zwischen diesem und allen Charakteren",TIP_CTRL_SCOPE="Alle Zahlen dieses Elements zählen dann entweder den gespielten Charakter oder alle. Bei einem Schalter heißt An: nur dieser Charakter.",CTRL_OPTION_PERIOD="Zeitraum",PIECE_NEW_control_period="Zeitraumwahl",TIP_PIECE_NEW_control_period="Knöpfe für Sitzung, heute, Woche und alles. Werte, Listen und Verläufe übernehmen den gewählten Zeitraum über „Zeitraum aus Stoppuhr oder Auswahl“.",SORTABLE="Spalten per Klick sortieren",SEL_U_item="Gegenstand",SEL_U_map="Karte",SEL_U_npc="Kreatur",SEL_U_quest="Quest",SEL_U_spell="Zauber",SEL_U_datetime="Datum und Uhrzeit",SEL_U_time="Uhrzeit",SEL_U_copper="Geld",SEL_U_seconds="Dauer",RANGE_PICK_none="eigener Zeitraum",RANGE_PICK_SPAN="nur aktive Teile zählen (Pausen weg)",
        CTRL_VISIBLE="Nur zeigen, wenn …",CTRL_ALWAYS="Immer zeigen",CTRL_ON="%s ist an",CTRL_OFF="%s ist aus",CTRL_IS="%s ist %s",CTRL_NONE="Zuerst ein Bedienelement hinzufügen",
        CHECK_RESET="Haken zurücksetzen",CHECK_RESET_never="nie",CHECK_RESET_daily="jeden Tag",CHECK_RESET_session="mit jeder Sitzung",
        CONTENT_INVALID="Änderung ungültig",PIECE_ADD="Baustein hinzufügen",PIECE_DELETE="Baustein löschen",PIECE_NEW_text="Text",PIECE_NEW_stack="Teilebalken",TIP_PIECE_NEW_stack="Ein Balken, der in farbige Teile geteilt ist, mit Namen, Werten und Anteilen darunter. Zeigt zum Beispiel, womit deine Zeit vergeht.",PIECE_stack="Teilebalken %d",LIVE_threat="Liste: Bedrohung am Ziel",TILES="Als Bilderraster zeigen",TILES_off="nein, als Tabelle",TILES_n="%d Bilder nebeneinander",WARN_COLORS="Farbe nach Wert",WARN_COLOR_ADD="+ Farbe bei …",WARN_COLOR_ROW="+ Farbe nach einem Wert der eigenen Zeile …",WARN_COLOR_ASK="Zahl, ab der die Farbe gilt",WARN_lt="kleiner als",WARN_le="höchstens",WARN_ge="mindestens",WARN_gt="größer als",WARN_eq="genau",WARN_ne="nicht",WARN_COLOR_OFF="Farbregel löschen",COLUMN_BAR="Balken hinter der Zahl",COLUMN_SORT="Tabelle beginnt sortiert",COLUMN_SORT_off="nicht nach dieser Spalte",COLUMN_SORT_desc="Größte zuerst",COLUMN_SORT_asc="Kleinste zuerst",COLUMN_KEEP="Nur bestimmte Zeilen",TIP_COLUMN_KEEP="Zeigt nur Zeilen, deren Zahl in dieser Spalte passt.",COLUMN_KEEP_off="alle Zeilen",COLUMN_KEEP_ge="mindestens …",COLUMN_KEEP_le="höchstens …",TABLE_TOP="Nur die ersten Zeilen: %s",TABLE_TOP_all="alle",COLUMN_BAR_off="kein Balken",COLUMN_BAR_auto="größter Wert = voll",COLUMN_BAR_free="voll bei …",COLUMN_BAR_row="voll beim Wert der eigenen Zeile …",PIECE_TIP="Erklärung beim Zeigen",STACK_PART="Teil hinzufügen",STACK_LEGEND="Namen und Werte darunter",STACK_DELETE="Teil entfernen",ACT_LIST_FROM="Liste aus „%s“",ACT_forget_done="Erledigte aus „%s“ löschen",ACT_forget_all="Alle Einträge aus „%s“ löschen",COUNTDOWN="Countdown: %s",COUNTDOWN_OFF="aus (zählt hoch)",COUNTDOWN_OWN="eigene Minuten …",COUNTDOWN_AGAIN="Nach dem Klingeln von vorn beginnen",COUNTDOWN_ONCE="Nach dem Klingeln anhalten",ACT_RECORD_STOCK="%s, bis genug da ist: Menge aus „%s“",COUNTDOWN_ASK="Wie viele Minuten soll der Countdown laufen?",TIP_COUNTDOWN="Zeigt die Restzeit, klingelt bei 0 und hält an.",COUNTDOWN_MIN="%s Min.",DONE_COLOR="Erledigte Zeilen: Farbe",RANGE_PICK_BACK="Ein Tag, so weit zurück: %s",TABLE_HEAT="Zahlen als farbige Kästchen",NOW_BEFORE="Vor dem ersten Klick zählt: %s",ACT_forget="Eintrag aus „%s“ nehmen: %s",ACT_ABOUT_item="Gegenstand aus „%s“",ACT_ABOUT_spell="Zauber aus „%s“",ACT_ABOUT_out_item="Gegenstand aus „%s“ wieder herausnehmen",ACT_ABOUT_out_spell="Zauber aus „%s“ wieder herausnehmen",PIECE_NEW_live="Live im Kampf",TIP_PIECE_NEW_live="Zeigt den laufenden Kampf, während er läuft: Gegner, Klasse, Schaden und wer dich trifft.",LIVE_SHOW="Was live gezeigt wird",TIP_LIVE_SHOW="Welcher Wert des laufenden Kampfes hier steht.",LIVE_target="Name meines Ziels",LIVE_class="Klasse meines Ziels",LIVE_level="Stufe meines Ziels",LIVE_taken="Schaden, den ich bekomme",LIVE_done="Schaden, den ich mache",LIVE_healing="Heilung, die ich mache",LIVE_dps="Mein Schaden pro Sekunde",LIVE_hps="Meine Heilung pro Sekunde",LIVE_time="Dauer des Kampfes",LIVE_attackers="Liste: wer mich womit trifft",LIVE_group="Liste: Leben meiner Gruppe",LIVE_VALUES="Spielwert …",PIECE_NEW_sheet="Freie Tabelle",PIECE_NEW_checklist="Checkliste",PIECE_NEW_value="Zahl",PIECE_NEW_chart="Verlauf",PIECE_NEW_table="Tabelle",PIECE_NEW_model="3D-Figur",PIECE_NEW_map="Karte",TIP_PIECE_NEW_map="Eine Karte mitten im Element: mit Umschaltmenü, Zeitleiste und allen Kartenanzeigen.",CANVAS_FOLD_ON="Einklapp-Pfeil zeigen",CANVAS_FOLD_OFF="Einklapp-Pfeil entfernen",CONTENT_SAVED="Eigene Komponente gespeichert",CONTENT_PICK="Inhalte ändern",
        PAINT_CARD="Bausteinfarben",PAINT_TEXT="Schrift",PAINT_ACCENT="Datenfarbe",PAINT_BORDER="Rahmen",
        PAINT_PALETTE="Diagrammfarben",PAINT_INFO="Rot/Grün unterscheidbar?",PAINT_SLOT="Farbe %d",PAINT_CLEAR="Zurücksetzen",PAINT_STANDARD="Standardpalette",
        TIP_PARTS_TURN="Zum Drehen dieses Subelements am Griff ziehen.",TIP_ELEMENT_TURN="Ziehen dreht das ganze Element samt Inhalt. Aufrecht und Vierteldrehungen rasten ein.",SHAPE_DRAW="Frei zeichnen …",SHAPE_free="Eigene Form",SHAPE_DRAW_HINT="Linke Maustaste halten und den Umriss zeichnen · Loslassen übernimmt · Rechtsklick bricht ab",PARTS_STACK="Ebenenreihenfolge",PARTS_NEW_ELEMENT="Neues Element",PARTS_NEW_TITLE="Leeres Element",PARTS_FONT="Schriftgröße",PARTS_AUTO="Automatisch",PARTS_HISTORY_SHOW="Historienhinweis anzeigen",PARTS_HISTORY_HIDE="Historienhinweis ausblenden",PARTS_EDIT="Inhalt gestalten",PARTS_DONE="Fertig",PARTS_PARENT="Hintergrundmenü",PARTS_DATA="Daten",PARTS_CONTENTS="Inhalte",PARTS_ADD_TEXT="+ Text",PARTS_ADD_VALUE="+ Kennzahl",TURN_RESET="Wieder gerade stellen",MENU_REMOVE="Aus Workspace entfernen",HUD_REMOVE="Vom HUD entfernen",PARTS_ADD_ARROW="+ Pfeil",PARTS_LAYERS="Ebenen (vorne zuerst)",SHAPE_FILL="Füllfarbe",SHAPE_STROKE="Linienfarbe",SHAPE_WIDTH="Linienstärke",SHAPE_RADIUS="Eckrundung",BG_SHOW="Hintergrund zeigen",BG_HIDE="Hintergrund ausblenden",CANVAS_BACKGROUND="Hintergrund der Fläche",PIECE_shape="Form %d",SHAPE_KIND_rect="Rechteck",SHAPE_KIND_round="abgerundet",SHAPE_KIND_circle="Kreis",SHAPE_KIND_triangle="Dreieck",SHAPE_KIND_hexagon="Sechseck",SHAPE_KIND_star="Stern",SHAPE_KIND_line="Linie",SHAPE_KIND_path="Linienzug",LAYER_ITEM_LABEL="Text %d",LAYER_ITEM_ARROW="Pfeil %d",PARTS_TEXT="+ Text",PARTS_ELEMENTS="Elemente",PARTS_SHAPE="Elementform",PARTS_ADD_SHAPE="+ Form",
        PARTS_SHOW="Einblenden: %s",PARTS_RESTORE="Hinzufügen: %s",PARTS_RESET="Standardanordnung",PARTS_HIDE="Ausblenden",PARTS_DELETE="Löschen",PARTS_RENAME="Text bearbeiten (Doppelklick)",TEXT_INTERACTIVE_ON="Doppelklick auch bei fixierter Anzeige erlauben",TEXT_INTERACTIVE_OFF="Doppelklick bei fixierter Anzeige abschalten",LAYER_front="Ganz nach vorn",LAYER_up="Eine Ebene nach vorn",LAYER_down="Eine Ebene nach hinten",LAYER_back="Ganz nach hinten",
        PARTS_LEFT="Links ausrichten",PARTS_CENTER="Mittig ausrichten",PARTS_RIGHT="Rechts ausrichten",PARTS_ASK="Text für dieses Element",
        PART_title="Titel",PART_figName="Name der Figur",PART_figPrev="Knopf: älterer Stand",PART_figNext="Knopf: neuerer Stand",PART_figNames="Namen der Gruppe",PART_figTime="Zeitpunkt der Figur",PART_figRace="Volk und Geschlecht",PART_figLook="Hinweis zum Aussehen",PART_figLeft="Knopf: links drehen",PART_figRight="Knopf: rechts drehen",PART_figOut="Knopf: kleiner",PART_figIn="Knopf: größer",PART_clock="Laufende Zeit",PART_clockState="Zustand der Uhr",PART_clockLast="Letzte Zeitspanne",PART_btnStart="Knopf: Start",PART_btnPause="Knopf: Pause",PART_btnResume="Knopf: Weiter",PART_btnStop="Knopf: Ende",PART_mapName="Name der Karte",PART_mapReset="Knopf: 1:1",PART_mapLegend="Legende der Karte",PART_mapTexts="Beschriftungen auf der Karte",PART_rowNames="Namen der Zeilen",PART_rowValues="Werte der Zeilen",PART_headKey="Überschrift: Eintrag",PART_headValue="Überschrift: Wert",PART_headCount="Überschrift: Anzahl",PART_headShare="Überschrift: Anteil",PART_colKey="Spalte: Eintrag",PART_colValue="Spalte: Wert",PART_colCount="Spalte: Anzahl",PART_colShare="Spalte: Anteil",PART_pieRing="Kreis",PART_pieNames="Namen der Anteile",PART_pieValues="Werte der Anteile",PART_axisFirst="Achse: Anfang",PART_axisTop="Achse: Mitte",PART_axisLast="Achse: Ende",PART_axisTitle="Name der Werteachse",PART_axisTicks="Zahlen der Werteachse",PART_barValues="Werte an den Säulen",PART_plotNames="Namen im Diagramm",PART_toggle="Aufklapp-Knopf",PARTS_SINGLE="Einzelne Teile",PARTS_ONLY="Nur das Diagramm zeigen",PARTS_ONLY_model="Nur die Figur zeigen",PARTS_ONLY_metric="Nur die Zahl zeigen",PARTS_OPEN="Einzelteile anordnen (Doppelklick)",PARTS_WHOLE="Einzelteile ausblenden, Anordnung behalten",PARTS_JOIN="Wieder zusammenfügen",TEXT_ALL="Alle Texte",PARTS_WORDS_RESET="Eigenen Text entfernen",PART_FRAME_OFF="Knopfrahmen ausblenden",PART_FRAME_ON="Knopfrahmen zeigen",PARTS_WORDS_HINT="Eingabetaste übernimmt. Was du vom angezeigten Text stehen lässt, ändert sich weiter von selbst; {} steht für den ganzen laufenden Text.",PIECE_model="3D-Figur %d",PIECE_map="Karte %d",TOPIC_ADD="Einfügen",TOPIC_PIECE="Inhalt bearbeiten",TOPIC_DATA="Inhalt und Daten",TOPIC_PARTS="Teile und Ebenen",TOPIC_TEXT="Schrift",TOPIC_SHOW="Sichtbarkeit",TOPIC_SHARE="Speichern und teilen",PIECE_text="Text %d",PIECE_value="Zahl %d",PIECE_chart="Diagramm %d",PIECE_checklist="Checkliste %d",PIECE_table="Tabelle %d",PIECE_live="Live im Kampf %d",PIECE_sheet="Freie Tabelle %d",PARTS_BG_ALPHA="Hintergrund-Deckkraft",PARTS_BG_PERCENT="%d %%",PART_meta="Zeitraum und Art",PART_period="Zeitraum",PART_viewType="Art",PARTS_FIT_SHAPE="An neue Form anpassen",PARTS_KEEP_POSITION="Positionen beibehalten",PARTS_CHANGE_PERIOD="Zeitraum wählen",PART_value="Kennzahl",PART_chart="Diagramm",PART_caption="Datenstatus",PART_axis="Diagrammachsen",PART_EXTRA="Kennzahl %d",PARTS_ARROW="+ Pfeil",ARROW_right="Nach rechts",ARROW_left="Nach links",ARROW_up="Nach oben",ARROW_down="Nach unten",
        SHAPE_rect="Rechteck",SHAPE_round="Rund",SHAPE_diamond="Raute",SHAPE_triangle="Dreieck",SHAPE_hexagon="Sechseck",SHAPE_octagon="Achteck",SHAPE_pentagon="Fünfeck",SHAPE_star="Stern",SHAPE_shield="Schild",SHAPE_none="Ohne Fläche",
        PARTS_HINT="Ziehe Subelemente zum Verschieben und ihre Ecke zum Skalieren. Doppelklick bearbeitet Text. Rechtsklick auf den Hintergrund öffnet das Menü zum Hinzufügen. Ist er verdeckt, wähle „Hintergrundmenü“ am Subelement. Ein Klick auf eine freie Fläche beendet die Bearbeitung.",
        BOARD_EDIT="Layout bearbeiten",BOARD_DONE="Bearbeitung beenden",BOARD_GRID="Raster",BOARD_CANVAS="Frei",
        BOARD_PAGE="Seite: %s",BOARD_PAGE_N="Seite %d",BOARD_NEW_PAGE="+ Neue Seite",BOARD_RENAME_PAGE="Seite umbenennen",
        BOARD_REMOVE_PAGE="Seite löschen",BOARD_REMOVE_PAGE_Q="Diese Seite mit ihren Komponenten und Anmerkungen löschen?",
        BOARD_DESIGN="Gestaltung",BOARD_ADD_TEXT="+ Text",BOARD_ADD_ARROW="+ Pfeil",BOARD_ADD_ICON="+ Symbol",
        BOARD_FOOT_GRID="Raster · 24 Spalten · %d Komponenten · %d Anmerkungen",BOARD_FOOT_CANVAS="Frei platziert · %d Komponenten · %d Anmerkungen",
        BOARD_EDIT_HINT="Ziehen verschiebt, die Ecke unten rechts ändert die Größe, Rechtsklick öffnet das Menü. Pfeile: Enden einzeln ziehen.",
        BOARD_NEW_TEXT="Text",NOTE_TITLE="Anmerkung bearbeiten",NOTE_TEXT="Text (mehrzeilig)",NOTE_SIZE="Größe",
        NOTE_ALIGN_H="Waagrecht",NOTE_ALIGN_V="Senkrecht",NOTE_ROT="Drehung %d°",NOTE_COLOR="Farbe",NOTE_PICK="Farbwähler …",
        NOTE_BG="Hintergrund",NOTE_ICON="Symbol",NOTE_THICK="Stärke",NOTE_SAVE="Übernehmen",NOTE_DELETE="Löschen",
        NOTE_EDIT="Bearbeiten",NOTE_INVALID="Ungültig: %s",
        A_LEFT="Links",A_CENTER="Mitte",A_RIGHT="Rechts",A_TOP="Oben",A_MIDDLE="Mitte",A_BOTTOM="Unten",
        ICON_star="Stern",ICON_circle="Kreis",ICON_diamond="Raute",ICON_triangle="Dreieck",ICON_moon="Mond",ICON_square="Quadrat",
        ICONS_FIGHT="Kampf",ICONS_LOOT="Beute und Gold",ICONS_GATHER="Sammeln und Tiere",ICONS_PLACES="Leute und Orte",ICONS_MARKS="Zeichen",
        ICON_swords="Gekreuzte Schwerter",ICON_sword="Schwert",ICON_bow="Bogen",ICON_shield="Schild",ICON_xmark="Rotes X",ICON_check="Grüner Haken",
        ICON_exclaim="Ausrufezeichen",ICON_target="Zielscheibe",ICON_goldcoin="Goldmünze",ICON_coins="Münzstapel",ICON_bag="Beutel",ICON_chest="Truhe",
        ICON_gem="Edelstein",ICON_flower="Blume",ICON_leaf="Blatt",ICON_ore="Erz",ICON_pick="Spitzhacke",ICON_fish="Fisch",ICON_hook="Angelhaken",
        ICON_paw="Pfote",ICON_grave="Grabstein",ICON_flame="Flamme",ICON_drop="Blutstropfen",ICON_bolt="Blitz",ICON_heart="Herz",ICON_person="Person",
        ICON_group="Gruppe",ICON_steps="Fußspuren",ICON_house="Haus",ICON_scroll="Schriftrolle",ICON_pin="Stecknadel",ICON_crown="Krone",
        BICON_play="Abspielen",BICON_pause="Pause",BICON_stop="Stopp",BICON_record="Aufnahme",BICON_menu="Menü",BICON_plus="Plus",BICON_minus="Minus",
        BICON_check="Haken",BICON_cross="Kreuz",BICON_up="Nach oben",BICON_down="Nach unten",BICON_left="Nach links",BICON_right="Nach rechts",
        BICON_reset="Zurücksetzen",BICON_trash="Papierkorb",BICON_dot="Punkt",BICON_star="Stern",
        ICON_cross="Kreuz",ICON_skull="Totenkopf",ICON_coin="Münze",ICON_quest="Quest",ICON_flag="Fahne",ICON_info="Frage",
        WS_SHARE="Workspace teilen (mit Layout)",WS_SHARE_TITLE="Workspace als Text (Seiten, Layout, Anmerkungen, eigene Komponenten)",
        IMP_WORKSPACE="Workspace „%s“: %d Seite(n), %d Komponente(n), %d Anmerkung(en), %d eigene Definition(en).",
        IMP_WS_DONE="Workspace „%s“ angelegt.",IMP_WS_FULL="Höchstens %d Workspaces. Erst einen entfernen.",
        E_PAGES="Seitenliste fehlt oder ist zu lang",E_PAGE="Ungültige Seite",E_ITEMS="Ungültige Komponentenliste",
        E_REF="Komponente unbekannt",E_NOTES="Ungültige Anmerkungsliste",E_NOTE="Ungültige Anmerkung",E_COMPONENTS="Ungültige Definitionsliste",
        E_COMPONENT="Ungültige Definition"},
    en={CHART_BARS="Show as columns",CHART_LINE="Show as line",CHART_AXIS_ON="Show axes",CHART_AXIS_OFF="Hide axes",CONTENT_TEXT="Edit text",CONTENT_TASKS="Edit tasks",MENU_ELEMENT="Whole element …",TASK_ADD="+ Task",SAVE="Save",ROW_ADD="+ Row",ROW_DELETE="Delete last row",AS_TEXT="Edit everything as text …",AS_TEXT_LIST="One task per line. At most %d lines.",AS_TEXT_SHEET="One table row per line, cells separated by tab or semicolon. Cells copied from Excel fit.",CELL_TITLE="Column name",HEADER_ON="Show header",HEADER_OFF="Hide header",TASK_DELETE="Delete task",TASK_NEW="Task %d",COLUMN_ADD="+ Column",COLUMN_DELETE="Delete column",SYMBOLS_CHECK="Symbols: tick only",SYMBOLS_STATUS="Symbols: tick, cross, warning",CONTENT_TITLE="Change header",
        CONTENT_value="Choose counter",CONTENT_chart="Choose trend",CONTENT_table="Choose table data",
        CONTENT_TOTAL="Show total",CONTENT_HOUR="Show per hour",CONTENT_FLOOR="Round down to a whole number",CONTENT_FLOOR_OFF="No longer round down",CONTENT_COLUMNS="Edit columns",
        COLUMN_formula="Formula from metric",COLUMN_key="Group",COLUMN_value="Value",COLUMN_count="Count",COLUMN_share="Share",COLUMN_icon="Icon",COLUMN_check="Checkbox",COLUMN_toggle="Price selector",
        PIECE_NEW_control_switch="Switch (on/off)",PIECE_NEW_control_cycle="Step button",PIECE_NEW_control_number="Number",PIECE_NEW_control_text="Text field",PIECE_NEW_control_now="\"Set now\" button",PIECE_NEW_control_stopwatch="Stopwatch",PIECE_NEW_control_button="Button with actions",PIECE_NEW_control_list="Drop-down list",PIECE_NEW_control_select="Choice from a table click",PIECE_NEW_control_slot="Field to drag into",TIP_PIECE_NEW_control_slot="Drag an item from your bags into it. Numbers, lists and charts that use this field then show that item.",DISPLAY_select_line="Line of text",DISPLAY_select_slot="Field to drag into",SLOT_ONDROP="When something is dropped …",SLOT_NUMBER="Enter a number or link …",SLOT_CLEAR="Empty the field",PIECE_NEW_control_time="Time slider",TIME_RANGE="Whole period",TIME_WINDOW="Shows",TIME_WINDOW_all="everything up to the moment",TIME_SPEED="Length when played",TIME_SECONDS="%d seconds",ACT_time_start="%s to the start",ACT_time_end="%s to the end (now)",
        CTRL_ADD="Add control",PIECE_control="Control %d",CTRL_NAME="Name (for filters and formulas)",CTRL_LABEL="Label",CTRL_OPTIONS="Options",CTRL_OPTION_ADD="+ Option",CTRL_OPTION_NEW="Option %d",CTRL_OPTION_VALUE="Value: %s",CTRL_NO_VALUE="no restriction",CTRL_OPTION_FREE="Other value …",CTRL_OPTION_DELETE="Delete option",
        CTRL_START="Start value",CTRL_MIN="Smallest value",CTRL_MAX="Largest value",CTRL_STEP="Step",CTRL_UNLIMITED="(empty = no limit)",CTRL_BAD="That does not fit: names use letters, digits, _ and - only, each value only once.",
        CTRL_RESET="Count numbers here from the click",CTRL_RESET_DONE="The button now resets the numbers of this display.",CTRL_RESET_NONE="There are no numbers here the button could reset.",
        TIP_CTRL_RESET="Connects the button with the numbers of this display. After every click they start at zero again.",
        BTN_ACTIONS="Actions on click",BTN_ACTION_ADD="+ Action",BTN_NO_TARGET="Add a control or a stopwatch first",BTN_UP="Move up",BTN_DOWN="Move down",BTN_DELETE="Delete action",BTN_MAX="At most %d actions",
        BTN_CONFIRM="Ask before the click …",BTN_CONFIRM_HINT="Question asked before the actions run. Empty = no question.",BTN_ACTIVE="Highlight when …",BTN_ENABLED="Usable only when …",BTN_ALWAYS_PLAIN="Never highlight",BTN_ALWAYS_ON="Always usable",BTN_TIMER="a stopwatch runs",
        ACT_RECORD="Add entry to …",ACT_RECORD_NEW="new list …",ACT_RECORD_FROM="text from \"%s\"",ACT_RECORD_TEXT="fixed text …",ACT_RECORD_VALUE="keep the value of now …",ACT_RECORD_GOAL="goal that counts from the click …",ACT_GOAL_ASK="Goal for \"%s\" (gold in copper)",ACT_record_goal=" (goal %s)",ACT_record="Entry in \"%s\": %s",ACT_record_kept=" (value kept)",ACT_entry_toggle="%s: toggle done",ACT_entry_done="%s: mark done",ACT_entry_undone="%s: open again",ACT_entry_delete="%s: delete entry",ACT_entry_text="%s: change text …",WATCH_ONSTOP="On stop …",COLUMN_entry_done="Done tick",COLUMN_delete_entry="Delete button",WARNINGS="Warnings",WARN_ADD="+ Warning",WARN_RULE="Warning",WARN_BAGS="Free bag slots below …",WARN_BAGS_TEXT="Bags almost full",WARN_ALWAYS_ON="also warn while the element is out of sight",WARN_ALWAYS_OFF="only warn while the element is visible",WARN_GROUP="Health of a group member below … %",WARN_GROUP_TEXT="Group needs healing",WARN_HEALTH="Health below … %",WARN_HEALTH_TEXT="Health low",WARN_GOLD="Gold below …",WARN_GOLD_TEXT="Less than %s gold",WARN_METRIC_ADD_lt="Metric below …",WARN_METRIC_ADD_gt="Metric above …",WARN_FIXED="fixed number …",WARN_FIELD="number from \"%s\"",WARN_LIMIT="Limit",WARN_LIMIT_GOLD="Limit in gold",WARN_METRIC_lt="%s below %s",WARN_METRIC_gt="%s above %s",WARN_SOUND_OFF="no sound",WARN_SOUND_warning="Sound: warning",WARN_SOUND_alarm="Sound: alarm clock",WARN_SOUND_ping="Sound: short ping",WARN_TEXT="Warning text …",WARN_FRAME_ON="show red frame",WARN_FRAME_OFF="no red frame",LIVE_LOWEST="Least health first",LIVE_LOWEST_OFF="Order of the group",WARN_BLINK_ON="Let the frame blink",WARN_BLINK_OFF="stop blinking",WARN_DELETE="Delete warning",WARN_PIECE="Change a single block",WARN_PIECE_HIDE="Hide it meanwhile",WARN_PIECE_KEEP="No longer hide it",WARN_DO="When it starts, also …",ACT_set="Set %s to %s",ACT_set_free="Set %s to …",ACT_add="Change %s by %s",ACT_add_free="Change %s by …",ACT_toggle="Toggle %s",ACT_on="Switch %s on",ACT_off="Switch %s off",ACT_next="%s: next option",ACT_prev="%s: previous option",ACT_reset="Reset %s",ACT_now="%s: count anew from now",
        ACT_watch_start="Start %s",ACT_watch_pause="Pause %s",ACT_watch_resume="Resume %s",ACT_watch_stop="Stop %s",ACT_watch_toggle="Start, pause, resume %s",ACT_watch_restart="%s: new run (stop and start)",
        ACT_fold_toggle="Fold and unfold the surface",ACT_fold_open="Unfold the surface",ACT_fold_close="Fold the surface",ACT_ALL="all",
        LOOK_FONT="Typeface",BLOOK_font_quest="Handwriting",BLOOK_font_fight="Poster type",LOOK_FONT_same="like the element",LOOK_KIND="Display form",LOOK_none="only the number",LOOK_bar="Bar",LOOK_column="Column",LOOK_ring="Ring",LOOK_arc="Speedometer",LOOK_cells="Boxes",
        LOOK_GOAL="Full at …",LOOK_GOAL_ASK="At which value is the display full?",LOOK_THICK="Thicker ring",LOOK_NUMBER="Show the number",LOOK_TRACK="Colour of the empty part",LOOK_CELLS="Number of boxes",LOOK_EVEN="Always a true circle",LOOK_FIT="Keep the form when resized",LOOK_LINES="Show dividing lines",
        COLUMN_COLOR="Text colour",COLUMN_BARCOLOR="Bar colour",COLUMN_BARWIDE="Bar behind the whole row",ICON_SHOW="Picture",ICON_SYMBOL="Choose a symbol",ICON_ITEM="Picture of an item (number) …",ICON_SPELL="Picture of an ability (number) …",ICON_ROUND="Round picture",ICON_ASK="Enter a number",
        COLLAPSE_START="Starts folded",SIZE_START="Remember this size as the starting size",PIECE_icon="Picture %d",PIECE_NEW_icon="Picture or symbol",TIP_PIECE_NEW_icon="A symbol, the picture of an item or of an ability.",
        BLOOK="Button look",BLOOK_SHAPE="Shape",BLOOK_shape_round="Rounded",BLOOK_shape_rect="Square",BLOOK_shape_pill="Pill",BLOOK_shape_circle="Circle",BLOOK_shape_none="No frame",BLOOK_FILL="Fill colour",BLOOK_BORDER="Border colour",BLOOK_TEXT="Text colour",BLOOK_ICON="Symbol",BLOOK_NO_ICON="no symbol",BLOOK_SHOW="Shows",BLOOK_show_text="text only",BLOOK_show_icon="symbol only (text as tooltip)",BLOOK_show_both="symbol and text",
        BLOOK_FONT="Font",BLOOK_font_text="normal",BLOOK_font_head="heading",BLOOK_OUTLINE="Outlined text",BLOOK_SIZE="Font size",BLOOK_BW="Border width",BLOOK_RADIUS="Corner radius",BLOOK_STATE_active="When active …",BLOOK_STATE_hover="Under the mouse …",BLOOK_STATE_pressed="While pressed …",BLOOK_STATE_disabled="When greyed out …",BLOOK_RESET="Reset look",
        DISPLAY="Display",DISPLAY_switch_check="Tick box",DISPLAY_switch_button="Toggle button",DISPLAY_cycle_button="One stepping button",DISPLAY_cycle_tabs="Tabs side by side",DISPLAY_stopwatch_text="Clock with text buttons",DISPLAY_stopwatch_icons="Symbol bar (start/pause, clock, stop)",
        BLOOK_ALL="Button look of the whole surface",COLLAPSE="Folding",COLLAPSE_OFF="cannot fold",COLLAPSE_ARROW="completely, only the arrow stays",COLLAPSE_KEEP="down to the top bar (%d %% of the height)",COLLAPSE_WINDOW="down to a window …",COLLAPSE_WINDOW_HINT="Window in percent of the surface: left top width height, e.g. \"60 0 40 15\"",COLLAPSE_EDGE_left="left edge stays",COLLAPSE_EDGE_right="right edge stays",FOLDED_PLACE="When folded …",FOLDED_PLACE_SET="own place in the window …",FOLDED_PLACE_CLEAR="at the normal place",
        SEL_EMPTY="When nothing is chosen …",SEL_EMPTY_all="show everything",SEL_EMPTY_none="show nothing",SEL_UNIT="Show the chosen value as …",SEL_UNIT_plain="number or text",SEL_LIST="Drop-down list with …",SEL_LIST_none="No list, a table click fills it",SEL_SPAN="The choice is a time span from …",SEL_SPAN_none="no time span",
        SEL_TABLE="A row click chooses for …",SEL_TABLE_none="nothing (rows not clickable)",SEL_TABLE_NEW="+ create a new choice",SEL_NONE_YET="No choice on this surface",
        COLUMN_EMPTY="Word for empty cells …",TABLE_EMPTY="Text for the empty table …",RANGE_PICK="Period from a stopwatch or choice …",CTRL_OPTION_DAY="Day of this week",CTRL_SCOPE="Switches between this and all characters",TIP_CTRL_SCOPE="Every figure of this element then counts either the character you play or all of them. On a switch, on means this character only.",CTRL_OPTION_PERIOD="Period",PIECE_NEW_control_period="Period choice",TIP_PIECE_NEW_control_period="Buttons for session, today, week and all. Values, lists and courses take the chosen period with \"Period from a stopwatch or choice\".",SORTABLE="Sort columns by click",SEL_U_item="Item",SEL_U_map="Map",SEL_U_npc="Creature",SEL_U_quest="Quest",SEL_U_spell="Spell",SEL_U_datetime="Date and time",SEL_U_time="Clock time",SEL_U_copper="Money",SEL_U_seconds="Duration",RANGE_PICK_none="own period",RANGE_PICK_SPAN="count only active parts (pauses out)",
        CTRL_VISIBLE="Show only when …",CTRL_ALWAYS="Always show",CTRL_ON="%s is on",CTRL_OFF="%s is off",CTRL_IS="%s is %s",CTRL_NONE="Add a control first",
        CHECK_RESET="Clear ticks",CHECK_RESET_never="never",CHECK_RESET_daily="every day",CHECK_RESET_session="with each session",
        CONTENT_INVALID="Invalid change",PIECE_ADD="Add building block",PIECE_DELETE="Delete building block",PIECE_NEW_text="Text",PIECE_NEW_stack="Divided bar",TIP_PIECE_NEW_stack="A bar divided into coloured parts, with names, values and shares below. Shows for example what your time goes into.",PIECE_stack="Divided bar %d",LIVE_threat="List: threat on the target",TILES="Show as a grid of pictures",TILES_off="no, as a table",TILES_n="%d pictures side by side",WARN_COLORS="Colour by value",WARN_COLOR_ADD="+ colour when …",WARN_COLOR_ROW="+ Colour by a value of the row itself …",WARN_COLOR_ASK="Number at which the colour applies",WARN_lt="less than",WARN_le="at most",WARN_ge="at least",WARN_gt="more than",WARN_eq="exactly",WARN_ne="not",WARN_COLOR_OFF="Delete this colour rule",COLUMN_BAR="Bar behind the number",COLUMN_SORT="Table starts sorted",COLUMN_SORT_off="not by this column",COLUMN_SORT_desc="Largest first",COLUMN_SORT_asc="Smallest first",COLUMN_KEEP="Only certain rows",TIP_COLUMN_KEEP="Shows only rows whose number in this column fits.",COLUMN_KEEP_off="all rows",COLUMN_KEEP_ge="at least …",COLUMN_KEEP_le="at most …",TABLE_TOP="Only the first rows: %s",TABLE_TOP_all="all",COLUMN_BAR_off="no bar",COLUMN_BAR_auto="largest value = full",COLUMN_BAR_free="full at …",COLUMN_BAR_row="full at a value of the row itself …",PIECE_TIP="Explanation when pointed at",STACK_PART="Add a part",STACK_LEGEND="Names and values below",STACK_DELETE="Remove this part",ACT_LIST_FROM="List from \"%s\"",ACT_forget_done="Delete finished entries of \"%s\"",ACT_forget_all="Delete all entries of \"%s\"",COUNTDOWN="Countdown: %s",COUNTDOWN_OFF="off (counts up)",COUNTDOWN_OWN="own minutes …",COUNTDOWN_AGAIN="Start over after the ring",COUNTDOWN_ONCE="Stop after the ring",ACT_RECORD_STOCK="%s, until there is enough: amount from \"%s\"",COUNTDOWN_ASK="How many minutes should the countdown run?",TIP_COUNTDOWN="Shows the time left, rings at 0 and stops.",COUNTDOWN_MIN="%s min",DONE_COLOR="Finished rows: colour",RANGE_PICK_BACK="One day, this far back: %s",TABLE_HEAT="Numbers as coloured boxes",NOW_BEFORE="Counts before the first click: %s",ACT_forget="Take the entry out of \"%s\": %s",ACT_ABOUT_item="item from \"%s\"",ACT_ABOUT_spell="ability from \"%s\"",ACT_ABOUT_out_item="take the item from \"%s\" out again",ACT_ABOUT_out_spell="take the ability from \"%s\" out again",PIECE_NEW_live="Live in a fight",TIP_PIECE_NEW_live="Shows the running fight while it happens: opponent, class, damage and who hits you.",LIVE_SHOW="What is shown live",TIP_LIVE_SHOW="Which value of the running fight stands here.",LIVE_target="Name of my target",LIVE_class="Class of my target",LIVE_level="Level of my target",LIVE_taken="Damage I take",LIVE_done="Damage I do",LIVE_healing="Healing I do",LIVE_dps="My damage per second",LIVE_hps="My healing per second",LIVE_time="Length of the fight",LIVE_attackers="List: who hits me with what",LIVE_group="List: health of my group",LIVE_VALUES="Game value …",PIECE_NEW_sheet="Hand-filled table",PIECE_NEW_checklist="Checklist",PIECE_NEW_value="Number",PIECE_NEW_chart="History",PIECE_NEW_table="Table",PIECE_NEW_model="3D figure",PIECE_NEW_map="Map",TIP_PIECE_NEW_map="A map inside the element: with its switch menu, time line and all map views.",CANVAS_FOLD_ON="Show fold arrow",CANVAS_FOLD_OFF="Remove fold arrow",CONTENT_SAVED="Custom component saved",CONTENT_PICK="Edit contents",
        PAINT_CARD="Card colours",PAINT_TEXT="Text",PAINT_ACCENT="Data colour",PAINT_BORDER="Border",
        PAINT_PALETTE="Chart colours",PAINT_INFO="Red/green distinct?",PAINT_SLOT="Colour %d",PAINT_CLEAR="Reset",PAINT_STANDARD="Default palette",
        TIP_PARTS_TURN="Drag this handle to rotate the selected part.",TIP_ELEMENT_TURN="Drag to turn the whole element with its contents. Upright and quarter turns catch.",SHAPE_DRAW="Draw freely …",SHAPE_free="Own shape",SHAPE_DRAW_HINT="Hold the left button and draw the outline · Release to apply · Right click cancels",PARTS_STACK="Layer order",PARTS_NEW_ELEMENT="New element",PARTS_NEW_TITLE="Empty element",PARTS_FONT="Font size",PARTS_AUTO="Automatic",PARTS_HISTORY_SHOW="Show history notice",PARTS_HISTORY_HIDE="Hide history notice",PARTS_EDIT="Design content",PARTS_DONE="Done",PARTS_PARENT="Background menu",PARTS_DATA="Data",PARTS_CONTENTS="Contents",PARTS_ADD_TEXT="+ Text",PARTS_ADD_VALUE="+ Value",TURN_RESET="Set upright again",MENU_REMOVE="Remove from workspace",HUD_REMOVE="Remove from HUD",PARTS_ADD_ARROW="+ Arrow",PARTS_LAYERS="Layers (front first)",SHAPE_FILL="Fill colour",SHAPE_STROKE="Line colour",SHAPE_WIDTH="Line width",SHAPE_RADIUS="Corner rounding",BG_SHOW="Show background",BG_HIDE="Hide background",CANVAS_BACKGROUND="Surface background",PIECE_shape="Shape %d",SHAPE_KIND_rect="rectangle",SHAPE_KIND_round="rounded",SHAPE_KIND_circle="circle",SHAPE_KIND_triangle="triangle",SHAPE_KIND_hexagon="hexagon",SHAPE_KIND_star="star",SHAPE_KIND_line="line",SHAPE_KIND_path="polyline",LAYER_ITEM_LABEL="Text %d",LAYER_ITEM_ARROW="Arrow %d",PARTS_TEXT="+ Text",PARTS_ELEMENTS="Elements",PARTS_SHAPE="Element shape",PARTS_ADD_SHAPE="+ Shape",
        PARTS_SHOW="Show: %s",PARTS_RESTORE="Add back: %s",PARTS_RESET="Default arrangement",PARTS_HIDE="Hide",PARTS_DELETE="Delete",PARTS_RENAME="Edit text (double-click)",TEXT_INTERACTIVE_ON="Allow double-click on a fixed display too",TEXT_INTERACTIVE_OFF="No double-click on a fixed display",LAYER_front="Bring to front",LAYER_up="Bring forward",LAYER_down="Send backward",LAYER_back="Send to back",
        PARTS_LEFT="Align left",PARTS_CENTER="Align centre",PARTS_RIGHT="Align right",PARTS_ASK="Text for this element",
        PART_title="Title",PART_figName="Name of the figure",PART_figPrev="Button: older look",PART_figNext="Button: newer look",PART_figNames="Names of the group",PART_figTime="Time of the figure",PART_figRace="Race and sex",PART_figLook="Note about the look",PART_figLeft="Button: turn left",PART_figRight="Button: turn right",PART_figOut="Button: smaller",PART_figIn="Button: larger",PART_clock="Running time",PART_clockState="State of the clock",PART_clockLast="Last span",PART_btnStart="Button: start",PART_btnPause="Button: pause",PART_btnResume="Button: resume",PART_btnStop="Button: stop",PART_mapName="Name of the map",PART_mapReset="Button: 1:1",PART_mapLegend="Map legend",PART_mapTexts="Texts on the map",PART_rowNames="Names of the rows",PART_rowValues="Values of the rows",PART_headKey="Heading: entry",PART_headValue="Heading: value",PART_headCount="Heading: count",PART_headShare="Heading: share",PART_colKey="Column: entry",PART_colValue="Column: value",PART_colCount="Column: count",PART_colShare="Column: share",PART_pieRing="Ring",PART_pieNames="Names of the shares",PART_pieValues="Values of the shares",PART_axisFirst="Axis: start",PART_axisTop="Axis: middle",PART_axisLast="Axis: end",PART_axisTitle="Name of the value axis",PART_axisTicks="Numbers of the value axis",PART_barValues="Values at the bars",PART_plotNames="Names in the chart",PART_toggle="Fold button",PARTS_SINGLE="Single parts",PARTS_ONLY="Show only the chart",PARTS_ONLY_model="Show only the figure",PARTS_ONLY_metric="Show only the number",PARTS_OPEN="Arrange single parts (double-click)",PARTS_WHOLE="Close single parts, keep arrangement",PARTS_JOIN="Put back together",TEXT_ALL="All texts",PARTS_WORDS_RESET="Remove own text",PART_FRAME_OFF="Hide button frame",PART_FRAME_ON="Show button frame",PARTS_WORDS_HINT="Enter keeps it. What you leave of the shown text goes on changing by itself; {} stands for the whole live text.",PIECE_model="3D figure %d",PIECE_map="Map %d",TOPIC_ADD="Insert",TOPIC_PIECE="Edit content",TOPIC_DATA="Content and data",TOPIC_PARTS="Parts and layers",TOPIC_TEXT="Text style",TOPIC_SHOW="Visibility",TOPIC_SHARE="Save and share",PIECE_text="Text %d",PIECE_value="Number %d",PIECE_chart="Chart %d",PIECE_checklist="Checklist %d",PIECE_table="Table %d",PIECE_live="Live in a fight %d",PIECE_sheet="Hand-filled table %d",PARTS_BG_ALPHA="Background opacity",PARTS_BG_PERCENT="%d %%",PART_meta="Period and kind",PART_period="Period",PART_viewType="Kind",PARTS_FIT_SHAPE="Fit parts to the new shape",PARTS_KEEP_POSITION="Keep positions",PARTS_CHANGE_PERIOD="Choose period",PART_value="Value",PART_chart="Chart",PART_caption="Data status",PART_axis="Chart axes",PART_EXTRA="Value %d",PARTS_ARROW="+ Arrow",ARROW_right="Right",ARROW_left="Left",ARROW_up="Up",ARROW_down="Down",
        SHAPE_rect="Rectangle",SHAPE_round="Round",SHAPE_diamond="Diamond",SHAPE_triangle="Triangle",SHAPE_hexagon="Hexagon",SHAPE_octagon="Octagon",SHAPE_pentagon="Pentagon",SHAPE_star="Star",SHAPE_shield="Shield",SHAPE_none="No surface",
        PARTS_HINT="Drag parts to move them or drag a corner to resize. Double-click to edit text. Right-click the background to add parts. If covered, choose Background menu on a part. A click on free space ends the editing.",
        BOARD_EDIT="Edit layout",BOARD_DONE="Finish editing",BOARD_GRID="Grid",BOARD_CANVAS="Free",
        BOARD_PAGE="Page: %s",BOARD_PAGE_N="Page %d",BOARD_NEW_PAGE="+ New page",BOARD_RENAME_PAGE="Rename page",
        BOARD_REMOVE_PAGE="Delete page",BOARD_REMOVE_PAGE_Q="Delete this page with its components and annotations?",
        BOARD_DESIGN="Design",BOARD_ADD_TEXT="+ Text",BOARD_ADD_ARROW="+ Arrow",BOARD_ADD_ICON="+ Icon",
        BOARD_FOOT_GRID="Grid · 24 columns · %d components · %d annotations",BOARD_FOOT_CANVAS="Free placement · %d components · %d annotations",
        BOARD_EDIT_HINT="Drag to move, the bottom right corner resizes, right click opens the menu. Arrows: drag each end.",
        BOARD_NEW_TEXT="Text",NOTE_TITLE="Edit annotation",NOTE_TEXT="Text (multi-line)",NOTE_SIZE="Size",
        NOTE_ALIGN_H="Horizontal",NOTE_ALIGN_V="Vertical",NOTE_ROT="Rotation %d°",NOTE_COLOR="Colour",NOTE_PICK="Colour picker …",
        NOTE_BG="Background",NOTE_ICON="Icon",NOTE_THICK="Thickness",NOTE_SAVE="Apply",NOTE_DELETE="Delete",
        NOTE_EDIT="Edit",NOTE_INVALID="Invalid: %s",
        A_LEFT="Left",A_CENTER="Centre",A_RIGHT="Right",A_TOP="Top",A_MIDDLE="Middle",A_BOTTOM="Bottom",
        ICON_star="Star",ICON_circle="Circle",ICON_diamond="Diamond",ICON_triangle="Triangle",ICON_moon="Moon",ICON_square="Square",
        ICONS_FIGHT="Combat",ICONS_LOOT="Loot and gold",ICONS_GATHER="Gathering and animals",ICONS_PLACES="People and places",ICONS_MARKS="Marks",
        ICON_swords="Crossed swords",ICON_sword="Sword",ICON_bow="Bow",ICON_shield="Shield",ICON_xmark="Red X",ICON_check="Green tick",
        ICON_exclaim="Exclamation mark",ICON_target="Target",ICON_goldcoin="Gold coin",ICON_coins="Stack of coins",ICON_bag="Pouch",ICON_chest="Chest",
        ICON_gem="Gem",ICON_flower="Flower",ICON_leaf="Leaf",ICON_ore="Ore",ICON_pick="Pickaxe",ICON_fish="Fish",ICON_hook="Fishing hook",
        ICON_paw="Paw",ICON_grave="Gravestone",ICON_flame="Flame",ICON_drop="Drop of blood",ICON_bolt="Lightning",ICON_heart="Heart",ICON_person="Person",
        ICON_group="Group",ICON_steps="Footprints",ICON_house="House",ICON_scroll="Scroll",ICON_pin="Pin",ICON_crown="Crown",
        BICON_play="Play",BICON_pause="Pause",BICON_stop="Stop",BICON_record="Record",BICON_menu="Menu",BICON_plus="Plus",BICON_minus="Minus",
        BICON_check="Tick",BICON_cross="Cross",BICON_up="Up",BICON_down="Down",BICON_left="Left",BICON_right="Right",
        BICON_reset="Reset",BICON_trash="Bin",BICON_dot="Dot",BICON_star="Star",
        ICON_cross="Cross",ICON_skull="Skull",ICON_coin="Coin",ICON_quest="Quest",ICON_flag="Flag",ICON_info="Question",
        WS_SHARE="Share workspace (with layout)",WS_SHARE_TITLE="Workspace as text (pages, layout, annotations, own components)",
        IMP_WORKSPACE="Workspace \"%s\": %d page(s), %d component(s), %d annotation(s), %d own definition(s).",
        IMP_WS_DONE="Workspace \"%s\" created.",IMP_WS_FULL="At most %d workspaces. Remove one first.",
        E_PAGES="Page list missing or too long",E_PAGE="Invalid page",E_ITEMS="Invalid component list",
        E_REF="Unknown component",E_NOTES="Invalid annotation list",E_NOTE="Invalid annotation",E_COMPONENTS="Invalid definition list",
        E_COMPONENT="Invalid definition"},
}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do Loc.TEXT[lang][k]=v end end

local function lang() return Loc.lang and Loc.lang() or "de" end
-- headings of a prepared page in the language of the add-on
local function noteWords(n) return n.text and ns.WorkspaceSpec.starterText(S.activeWorkspace().starter,n.text,lang()) or "" end
local function L() return ns.WorkspaceLayout end
local function P() return ns.WorkspaceParts end
local function rgb(hex)
    hex=type(hex)=="string" and hex:match("^#(%x%x%x%x%x%x)$")
    if not hex then return 1,1,1 end
    return tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255
end
local function ws() return S.activeWorkspace() end
local function kindOf(item) return L().kindOf(ns.WorkspaceSpec.get(item.ref)) end

-- Icon textures: raid target icons (always part of the client) and a few standard icons.
local RAID={star=1,circle=2,diamond=3,triangle=4,moon=5,square=6,cross=7,skull=8}
local FILES={coin="Interface\\Icons\\INV_Misc_Coin_01",quest="Interface\\GossipFrame\\AvailableQuestIcon",
    flag="Interface\\Icons\\INV_BannerPVP_02",info="Interface\\Icons\\INV_Misc_QuestionMark"}
local function setIcon(tex,id,small)
    local n,sign=RAID[id],ns.WorkspaceLayout.SIGN[id]
    if tex.SetDesaturated then tex:SetDesaturated(false) end
    if sign then
        tex:SetTexture("Interface\\AddOns\\OmniView\\Media\\"..(small and "SignsS.tga" or "Signs.tga"))
        local col,row=(sign-1)%8,math.floor((sign-1)/8)
        tex:SetTexCoord(col*0.125,(col+1)*0.125,row*0.25,(row+1)*0.25)
    elseif n then
        tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
        local col,row=(n-1)%4,math.floor((n-1)/4)
        tex:SetTexCoord(col*0.25,(col+1)*0.25,row*0.25,(row+1)*0.25)
    else
        tex:SetTexture(FILES[id] or FILES.info)
        tex:SetTexCoord(0,1,0,1)
    end
end

S.SetPartIcon=setIcon
-- The colour of a symbol: a drawn sign keeps its own colours until another one is chosen, then it is tinted as a whole.
function S.TintIcon(tex,id,r,g,b,a)
    local own=not r or r>0.99 and g>0.99 and b>0.99
    if tex.SetDesaturated then tex:SetDesaturated(not own and ns.WorkspaceLayout.SIGN[id]~=nil) end
    if own then r,g,b=1,1,1 end
    tex:SetVertexColor(r,g,b,a or 1)
end
-- The picture of an item, an ability or a class: {item=ID}, {spell=ID}, {class=ID}
local CLASS="Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
function S.SetPicture(tex,what)
    if tex.SetDesaturated then tex:SetDesaturated(false) end
    if what.class then
        local file=type(GetClassInfo)=="function" and select(2,GetClassInfo(what.class))
        local at=file and type(CLASS_ICON_TCOORDS)=="table" and CLASS_ICON_TCOORDS[file]
        if at then tex:SetTexture(CLASS); tex:SetTexCoord(at[1],at[2],at[3],at[4]); return true end
        setIcon(tex,"person",true); return false
    end
    local file=ns.WorkspaceCanvasView.picture(what.spell and "spell" or "item",what.spell or what.item)
    if not file then setIcon(tex,what.spell and "bolt" or "bag",true); return false end
    tex:SetTexture(file); tex:SetTexCoord(0.06,0.94,0.06,0.94)
    return true
end
-- Menu entries for choosing a symbol, in topics and with a picture beside each name
function S.IconEntries(current,choose)
    local out={}
    for _,topic in ipairs(ns.WorkspaceLayout.ICON_TOPICS) do
        local list={}
        for _,id in ipairs(topic[2]) do
            list[#list+1]={(id==current and "» " or "")..T("ICON_"..id),function() choose(id) end,symbol=id}
        end
        out[#out+1]={T("ICONS_"..topic[1]),sub=list,symbol=topic[2][1]}
    end
    return out
end

-- Small menu used for pages, the design menu and annotations ---------------------------------------
-- An entry is {label, action, enabled} or {label, nil, enabled, sub=entries}: a sub menu opens to the
-- right on hover or click, like a context menu (R2-06). Long flat lists fold into sub menus of 15.
local MENU_ROWS,MENU_DEPTH=18,6
local function folded(entries)
    if #entries<=MENU_ROWS then return entries end
    local out={}
    for first=1,#entries,15 do
        local last=math.min(#entries,first+14)
        local part={}
        for i=first,last do part[#part+1]=entries[i] end
        -- 14.12.2026 (owner): never cut names; a part is named by its full first and last entry
        local a,z=tostring(entries[first][1]),tostring(entries[last][1])
        out[#out+1]={a.." … "..z,nil,true,sub=part}
    end
    return folded(out)
end
-- R4-191: a right-click menu in topics, as in programs everybody knows: what is used most stands open at the top,
-- the rest lies in a sub menu named after what it is about, removing stands last below a line. An entry says with
-- topic= where it belongs; topics come in this order. A topic with too few entries stays open, nothing is dropped.
S.MENU_TOPICS={{"add","TOPIC_ADD"},{"piece","TOPIC_PIECE",4},{"data","TOPIC_DATA"},{"map","MAP_OPTIONS"},{"parts","TOPIC_PARTS"},{"text","TOPIC_TEXT"},
    {"look","LOOK_MENU"},{"show","TOPIC_SHOW"},{"share","TOPIC_SHARE"}}
function S.MenuTopics(entries)
    local lists,open,last={},{},{}
    for _,topic in ipairs(S.MENU_TOPICS) do lists[topic[1]]={} end
    for _,e in ipairs(entries) do
        local list=e.topic and lists[e.topic] or e.last and last or open
        list[#list+1]=e
    end
    local first,rest={},{}
    for _,topic in ipairs(S.MENU_TOPICS) do
        local list=lists[topic[1]]
        -- adding and the piece's own actions come before everything else
        local target=(topic[1]=="add" or topic[1]=="piece") and first or rest
        if #list>=(topic[3] or 2) then
            target[#target+1]={T(topic[2]),sub=list,topic=true,key=topic[2],tip=ns.Locale.tip(topic[2])}
        else for _,e in ipairs(list) do target[#target+1]=e end end
    end
    local out={}
    for _,block in ipairs({first,open,rest,last}) do
        for i,e in ipairs(block) do
            e.line=i==1 and #out>0 or nil
            out[#out+1]=e
        end
    end
    return out
end
-- marks all entries of a list for a topic
local function into(topic,entries,target)
    target=target or entries
    for _,e in ipairs(entries) do
        if not S.MenuLast(e[1]) then e.topic=e.topic or topic end
        if target~=entries then target[#target+1]=e end
    end
    return target
end
S.IntoTopic=into
-- QA-076: deleting and removing always stand at the bottom, so they are found at the same place everywhere
local LAST={"CTRL_OPTION_DELETE","ROW_DELETE","COLUMN_DELETE","PIECE_DELETE","PARTS_DELETE","NOTE_DELETE","HUD_REMOVE","MENU_REMOVE"}
function S.MenuLast(label)
    for _,key in ipairs(LAST) do if T(key)==label then return true end end
    return false
end
local function deletingLast(entries)
    local last={}
    for i,key in ipairs(LAST) do last[T(key)]=i end
    local out,tail={},{}
    for _,e in ipairs(entries) do
        if last[e[1]] then tail[#tail+1]=e else out[#out+1]=e end
    end
    -- the whole element stands below its pieces
    table.sort(tail,function(a,b) return last[a[1]]<last[b[1]] end)
    if #tail>0 and #out>MENU_ROWS-#tail then out=folded(out) end
    for i,e in ipairs(tail) do if i==1 and #out>0 then e.line=true end out[#out+1]=e end
    return out
end
local fillMenu
-- per button: {sub=entries, depth=n}; kept apart from the frame
local menuInfo=setmetatable({},{__mode="k"})
local function closeFrom(root,depth)
    for d=depth,MENU_DEPTH do local f=root.subs[d]; if f then f:Hide() end end
end
local function openSub(root,depth,button,entries)
    closeFrom(root,depth)
    if depth>MENU_DEPTH then return end
    -- R4-201: long lists are built only when they are opened
    if type(entries)=="function" then entries=entries(); menuInfo[button].sub=entries end
    local f=root.subs[depth]
    if not f then
        local Theme=ns.Theme
        f=CreateFrame("Frame",nil,root,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(f,"header","edge")
        f:SetFrameStrata("FULLSCREEN_DIALOG"); f:EnableMouse(true); f:SetClampedToScreen(true)
        if f.SetFrameLevel and root.GetFrameLevel then f:SetFrameLevel((root:GetFrameLevel() or 1)+depth*5) end
        f.buttons={}
        root.subs[depth]=f
    end
    fillMenu(root,f,entries,depth)
    f:ClearAllPoints()
    local right=button:GetRight()
    local left=button:GetLeft()
    local scale=f:GetEffectiveScale()
    local screen=UIParent:GetWidth()
    local uiScale=UIParent:GetEffectiveScale()
    local parent=depth>1 and root.subs[depth-1] or root
    local flip=type(left)=="number" and left>=210 and type(right)=="number"
        and type(screen)=="number" and type(scale)=="number" and type(uiScale)=="number"
        and (rawget(parent,"opensLeft") or (right+210)*scale>screen*uiScale)
    f.opensLeft=flip
    if flip then f:SetPoint("TOPRIGHT",button,"TOPLEFT",-10,6)
    else f:SetPoint("TOPLEFT",button,"TOPRIGHT",10,6) end
    f:Show()
    return f
end
-- Width of a label in the menu font (a hidden font string measures it); the menu grows to the longest one.
local MENU_MIN,MENU_MAX=184,520
local function labelWidth(m,label)
    local f=rawget(m,"ovMeasure")
    if not f and type(m.CreateFontString)=="function" then
        f=m:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
        rawset(m,"ovMeasure",f)
        if type(f)=="table" and type(f.Hide)=="function" then f:Hide() end
    end
    if type(f)~="table" or type(f.SetText)~="function" or type(f.GetStringWidth)~="function" then return 0 end
    f:SetText(label)
    local w=f:GetStringWidth()
    return type(w)=="number" and w or 0
end
fillMenu=function(root,m,entries,depth)
    local Theme=ns.Theme
    entries=folded(deletingLast(entries))
    local width=MENU_MIN
    for _,e in ipairs(entries) do
        local w=labelWidth(m,e.sub and tostring(e[1]).."  ›" or tostring(e[1]))+(e.symbol and 58 or 28)
        if w>width then width=math.min(MENU_MAX,math.ceil(w)) end
    end
    for _,b in ipairs(m.buttons) do b:Hide() end
    m.byKey={}
    for i,e in ipairs(entries) do
        local b=m.buttons[i]
        if not b then
            local own
            own=Theme.CreateButton(m,"",184,22,"ghost",function()
                local info=menuInfo[own]
                if info.sub then openSub(root,info.depth+1,own,info.sub); return end
                -- again: the list stays open and shows the new state (several entries one after the other)
                if info.again then
                    if info.fn then info.fn() end
                    fillMenu(root,info.depth==0 and root or root.subs[info.depth],info.again(),info.depth)
                    return
                end
                root:Hide(); if info.fn then info.fn() end
            end)
            b=own
            b:SetPoint("TOPLEFT",8,-6-(i-1)*26)
            if b.HookScript then b:HookScript("OnEnter",function()
                local info=menuInfo[own]
                if info.sub then openSub(root,info.depth+1,own,info.sub) else closeFrom(root,info.depth+1) end
            end) end
            m.buttons[i]=b
        end
        menuInfo[b]={sub=e.sub,depth=depth,fn=e[2],again=e.again}
        if e.key then m.byKey[e.key]=b end
        -- a thin line between blocks of entries
        if e.line and not rawget(b,"rule") and b.CreateTexture then
            b.rule=b:CreateTexture(nil,"OVERLAY")
            b.rule:SetPoint("TOPLEFT",b,"TOPLEFT",2,3); b.rule:SetPoint("TOPRIGHT",b,"TOPRIGHT",-2,3); b.rule:SetHeight(1)
        end
        if rawget(b,"rule") then
            b.rule:SetColorTexture(Theme.Color("edge"))
            if e.line and i>1 then b.rule:Show() else b.rule:Hide() end
        end
        Theme.SetTip(b,e.tip)
        if b.SetWidth then b:SetWidth(width) end
        local pic=rawget(b,"symbol")
        if e.symbol and not pic and b.CreateTexture then
            pic=b:CreateTexture(nil,"OVERLAY"); pic:SetSize(16,16); pic:SetPoint("LEFT",b,"LEFT",4,0)
            b.symbol=pic
        end
        if pic then
            if e.symbol then setIcon(pic,e.symbol,true); pic:Show() else pic:Hide() end
        end
        b:SetLabel(e.sub and e[1].."  ›" or e[1]); b.fn=e[2]
        -- head = the name of a group of entries, nothing to click
        if e[3]==false or e.head then b:Disable() else b:Enable() end
        b.ink=e.head and {Theme.Color("accent")} or nil
        if b.paint then b:paint(false) end
        b:Show()
    end
    m:SetSize(width+16,10+#entries*26)
    m.entries=entries
    return entries
end
local function popup(anchor,entries,atCursor,menuKey)
    local Theme=ns.Theme
    menuKey=menuKey or "boardMenu"
    local m=S[menuKey]
    if not m then
        m=CreateFrame("Frame",nil,S.frame or UIParent,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(m,"header","edge")
        m:SetFrameStrata("FULLSCREEN_DIALOG"); m:EnableMouse(true)
        m:SetClampedToScreen(true)
        m.buttons,m.subs={},{}
        -- clicks inside an open sub menu count as inside the menu
        local own=m.IsMouseOver
        m.IsMouseOver=function(self,...)
            if own and own(self,...) then return true end
            for _,f in pairs(self.subs) do if f:IsShown() and f:IsMouseOver() then return true end end
            return false
        end
        S[menuKey]=m
    end
    -- R3-13 (13.12.2026): a menu of a HUD display must also open while the OmniView window is closed;
    -- as a child of the hidden window it would stay invisible
    local host=(S.frame and S.frame:IsShown()) and S.frame or UIParent
    if m:GetParent()~=host then m:SetParent(host); m:SetFrameStrata("FULLSCREEN_DIALOG") end
    closeFrom(m,1)
    entries=fillMenu(m,m,entries,0)
    local height=10+#entries*26
    m:ClearAllPoints()
    if atCursor and S.AtCursor(m) then S.ShowPopup(m); return m end
    local below=anchor:GetBottom()
    if type(below)=="number" and below<height+2 then
        m:SetPoint("BOTTOMLEFT",anchor,"TOPLEFT",0,2)
    else
        m:SetPoint("TOPLEFT",anchor,"BOTTOMLEFT",0,-2)
    end
    S.ShowPopup(m)
    return m
end
S.BoardPopup=popup
function S.LayerMenu(move)
    local entries={}
    for _,direction in ipairs(P().LAYER_MOVES) do
        entries[#entries+1]={T("LAYER_"..direction),function() move(direction) end,key="LAYER_"..direction}
    end
    return {T("PARTS_STACK"),sub=entries,key="PARTS_STACK"}
end

local function confirm(key,text,onAccept)
    if type(StaticPopup_Show)~="function" or type(StaticPopupDialogs)~="table" then onAccept(); return end
    StaticPopupDialogs[key]={text=text,button1=OKAY or "OK",button2=CANCEL or T("CANCEL"),timeout=0,whileDead=true,
        hideOnEscape=true,preferredIndex=3,OnAccept=onAccept}
    StaticPopup_Show(key)
end
local function ask(key,title,value,onAccept,maxLetters)
    if type(StaticPopup_Show)~="function" or type(StaticPopupDialogs)~="table" then return end
    StaticPopupDialogs[key]={text=title,button1=OKAY or "OK",button2=CANCEL or T("CANCEL"),hasEditBox=true,maxLetters=maxLetters or 24,
        timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3,
        OnShow=function(self) local box=self.editBox or self.EditBox; if box then box:SetText(value or ""); box:HighlightText() end end,
        OnAccept=function(self) local box=self.editBox or self.EditBox; onAccept(box and box:GetText()) end,
        EditBoxOnEnterPressed=function(self) onAccept(self:GetText()); self:GetParent():Hide() end}
    StaticPopup_Show(key)
end

function S.AskText(title,value,onAccept,max) ask("OMNIVIEW_CANVAS_TEXT",title,value or "",onAccept,max) end
function S.TimelineMenu(card)
    local de=lang()=="de"
    local function step(action) return function() S.TimelineStep(card,action) end end
    local item=card.item
    popup(card,{
        {de and "Ältere Ereignisse" or "Older events",step("older")},
        {de and "Neuere Ereignisse" or "Newer events",step("newer")},
        {de and "Vergrößern" or "Zoom in",step("in")},
        {de and "Verkleinern" or "Zoom out",step("out")},
        {de and "Ereignisse pro Seite …" or "Events per page …",function()
            ask("OMNIVIEW_PAGE_SIZE",de and "Ereignisse pro Seite (1–500)" or "Events per page (1–500)","60",function(value)
                if card.item==item then S.TimelineStep(card,value) end
            end,3)
        end},
        {de and "Zurück zu den neuesten" or "Reset to latest",step("latest")}
    },true)
end

-- Toolbar ------------------------------------------------------------------------------------------
function S.PageName(w,index)
    index=tonumber(index) or 1
    local p=L().pages(w)[index]
    return p and p.name or T("BOARD_PAGE_N",index)
end
local function refresh() S.RefreshBoard() end
function S.RefreshBoard()
    local view=S.views and S.views.workspace
    if not view then return end
    view.dirty=true
    S.pages.workspace.refresh(view)
end
function S.SelectPage(index)
    if L().selectPage(ws(),index) then refresh() end
end
function S.AddPage(name)
    local index=L().addPage(ws(),name)
    if index then refresh() end
    return index
end
function S.OpenPageMenu(anchor)
    local w=ws()
    local entries={}
    for i in ipairs(L().pages(w)) do
        entries[#entries+1]={(i==w.page and "» " or "   ")..S.PageName(w,i),function() S.SelectPage(i) end}
    end
    entries[#entries+1]={T("BOARD_NEW_PAGE"),function() S.AddPage() end,#L().pages(w)<L().MAX_PAGES}
    entries[#entries+1]={T("BOARD_RENAME_PAGE"),function()
        ask("OMNIVIEW_WORKSPACE_PAGE",T("BOARD_RENAME_PAGE"),S.PageName(w,w.page),function(text)
            L().renamePage(w,w.page,text); refresh()
        end)
    end}
    entries[#entries+1]={T("BOARD_REMOVE_PAGE"),function()
        confirm("OMNIVIEW_WORKSPACE_PAGE_DELETE",T("BOARD_REMOVE_PAGE_Q"),function() if L().removePage(w,w.page) then refresh() end end)
    end,#L().pages(w)>1}
    entries[#entries+1]={T("CANCEL"),function() end}
    return popup(anchor or S.views.workspace.pageButton,entries)
end
function S.SetBoardMode(mode)
    local view=S.views.workspace
    local w=ws()
    local cell=L().cell(view.content:GetWidth() or 740)
    if L().setLayout(w,mode,kindOf,cell,ns.WorkspaceSpec.items(w)) then refresh() end
end
function S.ToggleEdit(on)
    local view=S.views.workspace
    if on==nil then on=not view.editing end
    view.editing=on and true or false
    if not view.editing then view.drag=nil; view.partCard=nil end
    refresh()
    return view.editing
end

-- R4-112 (owner 14.12.2026): the library button looks unlike the other buttons and shows that it folds a side
-- panel in and out: a small panel symbol with the side column filled, and an arrow in the folding direction.
function S.SidebarToggle(parent,onClick)
    local Theme=ns.Theme
    local b=S.Chip(parent,"",onClick,124)
    local icon=CreateFrame("Frame",nil,b)
    icon:SetSize(16,12); icon:SetPoint("LEFT",8,0)
    local function bar(w,h,a,x,y)
        local t=icon:CreateTexture(nil,"ARTWORK")
        t:SetSize(w,h); t:SetPoint(a,x,y)
        return t
    end
    local edges={bar(16,1,"TOPLEFT",0,0),bar(16,1,"BOTTOMLEFT",0,0),bar(1,12,"TOPLEFT",0,0),bar(1,12,"TOPRIGHT",0,0)}
    local side=bar(6,12,"TOPRIGHT",0,0)
    b.label:ClearAllPoints(); b.label:SetPoint("LEFT",icon,"RIGHT",6,0)
    local setActive=b.SetActive
    function b:SetActive(open)
        setActive(self,open)
        local tone=open and "accent" or "muted"
        for _,t in ipairs(edges) do t:SetColorTexture(Theme.Color(tone)) end
        side:SetColorTexture(Theme.Color(tone))
        side:SetAlpha(open and 1 or 0.45)
        self.label:SetText(open and (T("LIB_OPEN").."  »") or ("«  "..T("LIB_OPEN")))
    end
    ns.Theme.SetTip(b,function(self) return T(self.active and "LIB_FOLD_IN" or "LIB_FOLD_OUT") end,"ANCHOR_BOTTOMLEFT")
    b:SetActive(false)
    return b
end

-- QA-032/034: keep the horizontal opener in the toolbar above the scroll viewport.
function S.LibraryTab(view,onClick)
    local Theme=ns.Theme
    local b=Theme.CreateButton(view,T("LIB_OPEN").."  ›",112,24,"default",onClick)
    b:SetFrameLevel((view:GetFrameLevel() or 1)+12)
    b:SetPoint("TOPRIGHT",view,"TOPRIGHT",-12,-53)
    b:SetTip(T("LIB_FOLD_OUT"))
    function b:SetActive(open)
        self.active=open and true or false
        if open then self:Hide() else self:Show() end
    end
    b:SetActive(false)
    return b
end

-- M4d: tools on the right of the toolbar (prototype order: page, Grid | Canvas, edit, library).
function S.BuildBoardBar(view)
    local Theme,C=ns.Theme,ns.WorkspaceChrome
    local main=view.main or view
    local bar=CreateFrame("Frame",nil,main)
    bar:SetPoint("TOPRIGHT",main,"TOPRIGHT",-16,-20); bar:SetSize(10,24)
    view.libraryButton=S.LibraryTab(view,function() S.ToggleLibrary() end)
    view.editButton=Theme.CreateButton(bar,T("BOARD_EDIT"),150,22,"default",function() S.ToggleEdit(true) end)
    view.editButton:SetPoint("TOPRIGHT",0,0)
    view.doneButton=Theme.CreateButton(bar,T("BOARD_DONE"),150,22,"primary",function() S.ToggleEdit(false) end)
    view.doneButton:SetPoint("TOPRIGHT",0,0)
    view.doneButton:Hide()
    view.modeSeg=C.seg(bar,{{"grid",T("BOARD_GRID"),"grid"},{"canvas",T("BOARD_CANVAS"),"canvas"}},function(id) S.SetBoardMode(id) end)
    view.modeSeg:SetPoint("RIGHT",view.editButton,"LEFT",-6,0)
    view.pageButton=C.dropdown(bar,140,function(self) S.OpenPageMenu(self) end)
    view.pageButton:SetPoint("RIGHT",view.modeSeg,"LEFT",-6,0)
    view.boardBar=bar
    if ns.WorkspaceUndo then ns.WorkspaceUndo.buttons(view,bar) end
    -- faint grid lines (columns and rows), only while editing; dotted look in canvas mode is not drawn
    view.rowGuides={}
    view.guides={}
    for i=1,L().COLS-1 do
        local g=view.content:CreateTexture(nil,"BACKGROUND")
        g:SetColorTexture(1,1,1,0.06)
        g:Hide()
        view.guides[i]=g
    end
    view.preview=CreateFrame("Frame",nil,view.content,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(view.preview,"dark","accent")
    view.preview:SetFrameLevel((view.content:GetFrameLevel() or 1)+40)
    view.preview:Hide()
    -- annotations lie above the cards; the layer itself never takes the mouse
    view.noteLayer=CreateFrame("Frame",nil,view.content)
    view.noteLayer:SetPoint("TOPLEFT"); view.noteLayer:SetPoint("BOTTOMRIGHT")
    view.noteLayer:SetFrameLevel((view.content:GetFrameLevel() or 1)+30)
    view.noteLayer:EnableMouse(false)
    view.notePool={text={},arrow={},icon={}}
end

-- Dragging -------------------------------------------------------------------------------------------
local function cursor(frame)
    local x,y=GetCursorPosition()
    local s=frame:GetEffectiveScale() or 1
    return x/s,y/s
end
local function finishDrag(view,cancel)
    local d=rawget(view,"drag")
    if not d then return end
    if not cancel and d.moved then d:update() end
    view.drag=nil
    if rawget(view,"preview") then view.preview:Hide() end
    if rawget(view,"hudPreview") then view.hudPreview:Hide() end
    view.content:SetScript("OnUpdate",nil)
    local redraw=rawget(view,"redraw") or refresh
    if cancel or not d.commit then
        if d.cancel then d.cancel() end
        if d.moved then redraw() end
        return
    end
    d.commit()
    redraw()
end
-- Only moving a card can scroll the workspace. Outside the viewport the HUD drop wins.
local function edgeScroll(view,x,y,elapsed)
    local scroll=view.scroll
    if not scroll or not elapsed or elapsed<=0 then return 0 end
    local left,bottom,w,h=scroll:GetRect()
    if not left or x<left or x>left+w or y<bottom or y>bottom+h or h<=0 then return 0 end
    local band=math.min(36,h/4)
    local speed=math.max(0,1-(y-bottom)/band)-math.max(0,1-(bottom+h-y)/band)
    if speed==0 then return 0 end
    local old,limit=scroll:GetVerticalScroll(),scroll:GetVerticalScrollRange()
    if type(old)~="number" or type(limit)~="number" or limit<=0 then return 0 end
    local target=math.max(0,math.min(limit,old+speed*220*math.min(elapsed,0.05)))
    if target==old then return 0 end
    scroll:SetVerticalScroll(target)
    return scroll:GetVerticalScroll()-old
end
local function startDrag(view,update,allowInView,scrollCard)
    if (not view.editing and not allowInView) or type(GetCursorPosition)~="function" then return end
    if rawget(view,"drag") then finishDrag(view,true) end
    local cx,cy=cursor(view.content)
    local d={cx=cx,cy=cy}
    view.drag=d
    function d:update(elapsed)
        local x,y=cursor(view.content)
        local dx,dy=x-self.cx,self.cy-y
        self.moved=self.moved or math.abs(dx)+math.abs(dy)>=4
        if self.moved then
            if scrollCard then
                self.offset=(self.offset or 0)+edgeScroll(view,x,y,elapsed)
                dy=dy+self.offset
            end
            self.commit=update(dx,dy,x,y)
        end
    end
    view.content:SetScript("OnUpdate",function(_,elapsed)
        -- owner 13.12.2026: an error while dragging must stop the drag at once, reported a single time;
        -- otherwise it repeats on every frame (a storm of errors and error sounds)
        local ok,err=pcall(d.update,d,elapsed)
        if not ok then
            view.content:SetScript("OnUpdate",nil)
            pcall(finishDrag,view,true)
            view.drag=nil
            if ns.Diag then ns.Diag.error("drag","%s",tostring(err)) end
            return
        end
        if type(IsMouseButtonDown)=="function" and not IsMouseButtonDown("LeftButton") then finishDrag(view) end
    end)
    d.finish=function() d:update(); finishDrag(view) end
    return d
end
function S.CancelBoardDrag(view)
    if view and rawget(view,"drag") then finishDrag(view,true) end
end
S.FinishBoardDrag=function() local v=S.views.workspace; if v then finishDrag(v) end end

-- Card places ------------------------------------------------------------------------------------------
local function place(frame,content,x,y,w,h)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT",content,"TOPLEFT",x,-y)
    frame:SetSize(w,h)
    frame.anchor={x=x,y=y,w=w,h=h}
    if S.AdaptCard then S.AdaptCard(frame,w,h) end
end

-- R4-142: helper frames (drop preview, HUD ghost, edit frame) show the real outline of the element.
-- extra: size the outline is asked for, else the size of the card
local function shapeHelper(frame,card,w,h,bg,border,alpha)
    local shaped=S.ShapeFrame(frame,S.OutlineFor(card,w,h))
    if shaped then ns.Theme.SetBackdropAlpha(frame,"none","none",0)
    else ns.Theme.SetBackdropAlpha(frame,bg,border,alpha) end
    return shaped
end
-- Corner grip and turning handle sit on the outline of the element and turn with it.
local HANDLE=22
local function placeHandles(view,card,o)
    local a=card.anchor
    local designing=rawget(view,"partCard")==card
    local turn=designing and 0 or P().turnOf(card.item,rawget(card,"def"))
    local points=rawget(card,"outlinePx") or P().turnOf(card.item,rawget(card,"def"))~=0 and S.OutlineFor(card,a.w,a.h)
    local rad=math.rad(turn)
    local c,s=math.cos(rad),math.sin(rad)
    local function at(dx,dy)
        local x,y
        local ux,uy=dx*c-dy*s,dx*s+dy*c
        if points then x,y=ns.WorkspaceFreeform.ray(points,a.w/2,a.h/2,ux,uy) end
        if x then return x,y end
        return a.w/2+ux,a.h/2+uy
    end
    local gx,gy=at(a.w/2,a.h/2)
    o.grip:ClearAllPoints()
    if points then o.grip:SetPoint("CENTER",o,"TOPLEFT",gx,-gy) else o.grip:SetPoint("BOTTOMRIGHT",o,"TOPLEFT",gx,-gy) end
    local tx,ty=at(0,-a.h/2)
    o.turn:ClearAllPoints()
    -- at the very top of the page the handle moves inside, otherwise it would be cut off
    local out=HANDLE*(a.y+ty<HANDLE and c>0.7 and -0.6 or 0.6)
    o.turn:SetPoint("CENTER",o,"TOPLEFT",tx+s*out,-(ty-c*out))
    o.turn:SetShown(view.editing and not designing)
end

local function contains(frame,x,y)
    local l,b,w,h=frame:GetRect()
    return type(l)=="number" and x>=l and x<=l+w and y>=b and y<=b+h
end

function S.AddLibraryCardAt(view,id,x,y)
    local w=ws()
    local Spec,Layout=ns.WorkspaceSpec,L()
    local index=Spec.addItem(w,id)
    if not index then return end
    local items=Spec.items(w)
    local size=Layout.sizeOf(Spec.get(items[index].ref))
    if Layout.page(w).layout=="grid" then
        local gx,gy=Layout.snap(x,y,view.cell)
        items[index].pos={x=0,y=0,w=size[1],h=size[2]}
        Layout.move(items,index,gx,gy)
    else
        local _,_,width,height=Layout.rect({x=0,y=0,w=size[1],h=size[2]},view.cell)
        items[index].free={x=0,y=0,w=width,h=height}
        Layout.moveFree(items,index,x,y)
    end
    return index
end

-- QA-037: use the same grid snapping or free placement as dropping a library component.
function S.NewBlankElement(view,shape,x,y)
    local workspace,Spec=ws(),ns.WorkspaceSpec
    if #Spec.items(workspace)>=Spec.MAX_ITEMS then return end
    local id=Spec.store({omniview=Spec.FORMAT2,id="empty-element",title=T("PARTS_NEW_TITLE"),
        view="canvas",shape=shape,canvas={background={shape="none"},items={}}},"own")
    if not id then return end
    local index=S.AddLibraryCardAt(view,id,x,y)
    if not index then Spec.remove(id); return end
    local item=Spec.items(workspace)[index]
    refresh()
    for _,card in ipairs(view.cards) do
        if rawget(card,"item")==item then S.EditParts(card); break end
    end
    return index
end

-- R4-196 (owner 19.12.2026): while an element is being edited every right-click menu ends with "Done", and a left click
-- on free space does the same. Only the editing of the element ends; moving elements stays on.
function S.WithDone(entries)
    local view=S.views and S.views.workspace
    if view and view.editing and rawget(view,"partCard") then
        entries[#entries+1]={T("PARTS_DONE"),last=true,key="PARTS_DONE",function() S.EditParts(nil) end}
    end
    return entries
end
function S.ClickFreeSpace(view)
    if not (view.editing and rawget(view,"partCard")) or rawget(view,"drag") then return false end
    S.EditParts(nil)
    return true
end
function S.OpenWorkspaceBackgroundMenu(view)
    local content=view.content
    local left,top=content:GetLeft(),content:GetTop()
    if not (left and top) then return end
    local x,y=cursor(content)
    local workspace,page=ws(),L().page(ws())
    local shapes={}
    for _,shape in ipairs(P().SHAPES) do
        shapes[#shapes+1]={T("SHAPE_"..shape),function()
            if ws()==workspace and L().page(workspace)==page then
                S.NewBlankElement(view,shape,math.max(0,x-left),math.max(0,top-y))
            end
        end}
    end
    return popup(content,S.WithDone({{T("PARTS_NEW_ELEMENT"),nil,#ns.WorkspaceSpec.items(workspace)<ns.WorkspaceSpec.MAX_ITEMS,sub=shapes}}),true)
end

-- R4-25 (owner 13.12.2026): a freehand cut of a map becomes an element of its own: same data, only the
-- outline of the map, no frame, placed next to the map and freely resizable (also onto the HUD).
function S.AddMapCut(card,mapID,cut,name)
    local w=ws()
    local Spec,Layout=ns.WorkspaceSpec,L()
    local items=Spec.items(w)
    local item=rawget(card,"item")
    if type(item)~="table" or #items>=Spec.MAX_ITEMS or not ns.WorkspaceFreeform.valid(cut) then return nil end
    local copy=Spec.copy(item)
    copy.pos,copy.free,copy.mapView,copy.z=nil,nil,{map=mapID,cut=ns.WorkspaceFreeform.valid(cut)},nil
    copy.uid=nil
    copy.shape="none"
    if type(name)=="string" and name~="" then copy.title=ns.WorkspaceSpec.plain(name,40) end
    items[#items+1]=copy
    local index=#items
    local art=rawget(card,"mapPanel") and rawget(card.mapPanel,"art")
    local ratio=ns.WorkspaceFreeform.ratio(copy.mapView.cut,art and art.ratio)
    if Layout.page(w).layout=="canvas" and type(item.free)=="table" then
        local side=260
        local width,height=ratio>=1 and side or math.floor(side*ratio),ratio>=1 and math.floor(side/ratio) or side
        copy.free={x=0,y=0,w=math.max(40,width),h=math.max(40,height)}
        Layout.moveFree(items,index,item.free.x+item.free.w+16,item.free.y)
    elseif type(item.pos)=="table" then
        local cols=math.max(3,math.min(12,math.floor(6*math.min(2,ratio)+0.5)))
        copy.pos={x=0,y=0,w=cols,h=math.max(3,math.min(12,math.floor(cols/ratio+0.5)))}
        Layout.move(items,index,item.pos.x+item.pos.w,item.pos.y)
    end
    refresh()
    return index
end

function S.CanCutMap(card)
    local map=rawget(card,"mapPanel")
    return map and map:canCut() or false
end

-- replace: the cut becomes this element's own outline instead of a new element beside it (QA-141)
function S.StartMapCut(card,area,replace)
    if not S.CanCutMap(card) then return false end
    local view=S.views and S.views.workspace
    if view and view.editing then S.ToggleEdit(false) end
    local turned=S.TurnNow(card)~=0
    local ok=card.mapPanel:startCut(function(map,cut,name)
        if not replace then return S.AddMapCut(card,map,cut,name) end
        local item=rawget(card,"item")
        local valid=ns.WorkspaceFreeform.valid(cut)
        if type(item)~="table" or not valid then return nil end
        item.mapView={map=map,cut=valid,fit=item.mapView and item.mapView.fit}
        item.shape="none"
        refresh()
        return true
    end,area)
    if ok and turned then S.DrawCardForSize(card,card.anchor.w,card.anchor.h,ws()) end
    return ok
end

function S.StartLibraryDrag(view,id)
    local w=ws()
    local page=L().page(w)
    return startDrag(view,function(_,_,x,y)
        local Spec,Layout=ns.WorkspaceSpec,L()
        local def=Spec.get(id)
        if not (def and w==ws() and page==Layout.page(w) and contains(view.scroll,x,y) and #Spec.items(w)<Spec.MAX_ITEMS) then
            view.preview:Hide()
            return
        end
        local left,top=view.content:GetLeft(),view.content:GetTop()
        if not (left and top) then return end
        local px,py=math.max(0,x-left),math.max(0,top-y)
        local size=Layout.sizeOf(def)
        local _,_,width,height=Layout.rect({x=0,y=0,w=size[1],h=size[2]},view.cell)
        if page.layout=="grid" then
            local gx,gy=Layout.snap(px,py,view.cell)
            px,py=Layout.rect({x=math.min(gx,Layout.COLS-size[1]),y=math.min(gy,Layout.MAX_Y),w=size[1],h=size[2]},view.cell)
        end
        place(view.preview,view.content,px,py,width,height)
        view.preview:Show()
        return function() S.AddLibraryCardAt(view,id,px,py) end
    end,true)
end

local function editOverlay(view,card)
    local Theme=ns.Theme
    local o=rawget(card,"edit")
    if o then return o end
    o=CreateFrame("Frame",nil,card,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(o,"none","none")
    o:SetAllPoints(card)
    o:EnableMouse(true)
    o.grip=CreateFrame("Frame",nil,o)
    o.grip:SetSize(16,16); o.grip:SetPoint("BOTTOMRIGHT",0,0)
    o.grip:EnableMouse(true)
    o.grip.tex=o.grip:CreateTexture(nil,"OVERLAY")
    o.grip.tex:SetAllPoints(); o.grip.tex:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    o.turn=CreateFrame("Frame",nil,o,Theme.BACKDROP_TEMPLATE)
    o.turn:SetSize(HANDLE,HANDLE)
    o.turn:EnableMouse(true)
    Theme.ApplyBackdrop(o.turn,"panel","accent")
    o.turn.glyph=Theme.TurnIcon(o.turn,14,"accent")
    Theme.SetTip(o.turn,T("TIP_ELEMENT_TURN"))
    o.turn:SetScript("OnMouseDown",function(_,button)
        if button~="LeftButton" then return end
        local item=ns.WorkspaceSpec.items(ws())[card.index]
        local a=card.anchor
        local before,default=item.turn,P().turnOf(item,rawget(card,"def"))
        local cx,cy=card:GetLeft()+a.w/2,card:GetTop()-a.h/2
        local function angle(x,y) return math.deg((math.atan2 or math.atan)(y-cy,x-cx)) end
        local first=angle(cursor(view.content))
        local drag=startDrag(view,function(_,_,x,y)
            local degrees=default-(angle(x,y)-first)
            -- upright and the quarter turns catch within a few degrees
            local quarter=math.floor(degrees/90+0.5)*90
            if math.abs(degrees-quarter)<4 then degrees=quarter end
            P().setTurn(item,degrees)
            S.DrawCardForSize(card,a.w,a.h,ws())
            S.ShapeFrame(o,S.OutlineFor(card,a.w,a.h))
            placeHandles(view,card,o)
            return function() before=item.turn end
        end)
        if drag then drag.cancel=function() item.turn=before end end
    end)
    o.turn:SetScript("OnMouseUp",function(_,button)
        if button=="RightButton" then S.OpenItemMenu(card)
        elseif view.drag and view.drag.finish then view.drag.finish() end
    end)
    local function items() return ns.WorkspaceSpec.items(ws()) end
    local function drawGeometry(x,y,w,h,resize)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT",view.content,"TOPLEFT",x,-y)
        if resize then
            card:SetSize(w,h)
            S.DrawCardForSize(card,w,h,ws())
        end
        if rawget(view,"partCard")==card then
            card.anchor={x=x,y=y,w=w,h=h}
            S.LayoutPartEditor(view,card)
        end
    end
    local function moveBlock(_,button)
        if button~="LeftButton" then return end
        local w=ws()
        local mode=L().page(w).layout
        local a=card.anchor
        local item=items()[card.index]
        startDrag(view,function(dx,dy,cx,cy)
            if rawget(view,"partCard")~=card and S.AddHUDCard and not contains(S.frame,cx,cy) then
                view.preview:Hide()
                local rootScale=UIParent:GetEffectiveScale() or 1
                local scale=(view.content:GetEffectiveScale() or 1)/rootScale
                local x=(view.content:GetLeft()+a.x+dx)*scale
                local y=(view.content:GetTop()-a.y-dy)*scale
                local width,height=a.w*scale,a.h*scale
                if not rawget(view,"hudPreview") then
                    local ghost=Theme.CreatePanel(S.frame,"none","accent")
                    ghost:SetFrameStrata("TOOLTIP")
                    view.hudPreview=ghost
                end
                local ghost=view.hudPreview
                ghost:ClearAllPoints()
                ghost:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x,y)
                ghost:SetSize(width,height)
                shapeHelper(ghost,card,width,height,"none","accent",1)
                ghost:Show()
                return function() S.AddHUDCard(item,w,width,height,x,y) end
            end
            if rawget(view,"hudPreview") then view.hudPreview:Hide() end
            local x,y=math.max(0,a.x+dx),math.max(0,a.y+dy)
            if mode=="grid" then
                local gx,gy=L().snap(x,y,view.cell)
                local pos=items()[card.index].pos
                local px,py,pw,ph=L().rect({x=math.max(0,math.min(gx,L().COLS-pos.w)),y=math.max(0,gy),w=pos.w,h=pos.h},view.cell)
                drawGeometry(px,py,pw,ph,false)
                place(view.preview,view.content,px,py,pw,ph); view.preview:Show()
                shapeHelper(view.preview,card,pw,ph,"dark","accent",1)
                return function() L().move(items(),card.index,gx,gy) end
            end
            drawGeometry(x,y,a.w,a.h,false)
            place(view.preview,view.content,x,y,a.w,a.h)
            view.preview:Show()
            shapeHelper(view.preview,card,a.w,a.h,"dark","accent",1)
            return function() L().moveFree(items(),card.index,x,y) end
        end,false,true)
    end
    o.startMove=moveBlock
    o:SetScript("OnMouseDown",moveBlock)
    o:SetScript("OnMouseUp",function(_,button)
        if button=="RightButton" then
            if rawget(view,"partCard")==card then S.PartMenu(card) else S.OpenItemMenu(card) end
        elseif view.drag and view.drag.finish then view.drag.finish() end
    end)
    local function resizeBlock(_,button)
        if button~="LeftButton" then return end
        local mode=L().page(ws()).layout
        local a=card.anchor
        -- a turned element grows along its own sides, not along the screen
        local rad=math.rad(P().turnOf(items()[card.index],rawget(card,"def")))
        startDrag(view,function(dx,dy)
            dx,dy=dx*math.cos(rad)+dy*math.sin(rad),dy*math.cos(rad)-dx*math.sin(rad)
            local w,h=math.max(1,a.w+dx),math.max(1,a.h+dy)
            if mode=="grid" then
                local pos=items()[card.index].pos
                local gw=math.max(1,math.min(L().COLS-pos.x,math.floor((w+L().GAP)/(view.cell+L().GAP)+0.5)))
                local gh=math.max(1,math.min(120,math.floor((h+L().GAP)/(L().ROW+L().GAP)+0.5)))
                local px,py,pw,ph=L().rect({x=pos.x,y=pos.y,w=gw,h=gh},view.cell)
                drawGeometry(px,py,pw,ph,true)
                place(view.preview,view.content,px,py,pw,ph); view.preview:Show()
                shapeHelper(view.preview,card,pw,ph,"dark","accent",1)
                return function() L().resize(items(),card.index,gw,gh,kindOf(items()[card.index])) end
            end
            w,h=math.max(40,w),math.max(24,h)
            drawGeometry(a.x,a.y,w,h,true)
            return function() L().resizeFree(items(),card.index,w,h) end
        end)
    end
    o.startResize=resizeBlock
    o.grip:SetScript("OnMouseDown",resizeBlock)
    o.grip:SetScript("OnMouseUp",function(_,button)
        if button=="RightButton" then S.OpenItemMenu(card)
        elseif view.drag and view.drag.finish then view.drag.finish() end
    end)
    card.edit=o
    return o
end

-- Annotations -------------------------------------------------------------------------------------------
local function noteFrame(view,kind,n)
    local pool=view.notePool[kind]
    local f=pool[n]
    if f then return f end
    local layer=view.noteLayer
    f=CreateFrame("Frame",nil,layer)
    f.kind=kind
    f:SetFrameLevel((layer:GetFrameLevel() or 1)+1)
    if kind=="text" then
        f.bg=f:CreateTexture(nil,"BACKGROUND"); f.bg:SetAllPoints()
        f.text=f:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        f.text:SetAllPoints()
    elseif kind=="icon" then
        f.tex=f:CreateTexture(nil,"ARTWORK"); f.tex:SetAllPoints()
    else
        f.lines={layer:CreateLine(nil,"OVERLAY"),layer:CreateLine(nil,"OVERLAY"),layer:CreateLine(nil,"OVERLAY")}
        f.handles={}
        for i=1,3 do
            local h=CreateFrame("Frame",nil,layer)
            h:SetSize(14,14); h:SetFrameLevel((layer:GetFrameLevel() or 1)+3)
            h.tex=h:CreateTexture(nil,"OVERLAY"); h.tex:SetAllPoints(); h.tex:SetColorTexture(1,1,1,0.5)
            f.handles[i]=h
        end
    end
    pool[n]=f
    return f
end

local function drawArrow(view,f,n)
    local layer=view.noteLayer
    local r,g,b=rgb(n.color)
    local len,angle=L().arrowGeometry(n)
    local head=math.min(len*0.6,8+n.size*2)
    local function at(line,x1,y1,x2,y2)
        line:SetStartPoint("TOPLEFT",layer,x1,-y1)
        line:SetEndPoint("TOPLEFT",layer,x2,-y2)
        line:SetThickness(n.size)
        line:SetColorTexture(r,g,b,1)
        line:Show()
    end
    at(f.lines[1],n.x,n.y,n.x2,n.y2)
    for i,side in ipairs({1,-1}) do
        local a=angle+math.pi+side*math.pi/6
        at(f.lines[i+1],n.x2,n.y2,n.x2+head*math.cos(a),n.y2-head*math.sin(a))
    end
    f.anchor={x=n.x,y=n.y,x2=n.x2,y2=n.y2}
end

local function noteDrag(view,index,part)
    local w=ws()
    local n=L().page(w).notes[index]
    if not n then return end
    local start={x=n.x,y=n.y,x2=n.x2,y2=n.y2}
    startDrag(view,function(dx,dy)
        dx,dy=math.floor(dx+0.5),math.floor(dy+0.5)
        local changes
        if part=="tail" then changes={x=start.x+dx,y=start.y+dy}
        elseif part=="tip" then changes={x2=start.x2+dx,y2=start.y2+dy}
        else
            changes={x=start.x+dx,y=start.y+dy}
            if n.kind=="arrow" then changes.x2,changes.y2=start.x2+dx,start.y2+dy end
        end
        local preview={}
        for k,v in pairs(n) do preview[k]=v end
        for k,v in pairs(changes) do preview[k]=math.max(0,v) end
        if n.kind=="arrow" then drawArrow(view,view.notePool.arrow[view.noteIndex[index]],preview)
        else
            local f=view.notePool[n.kind][view.noteIndex[index]]
            f:ClearAllPoints(); f:SetPoint("TOPLEFT",view.noteLayer,"TOPLEFT",preview.x,-preview.y)
        end
        return function() L().setNote(w,index,changes) end
    end)
end

function S.OpenNoteMenu(anchor,index)
    return popup(anchor,{{T("NOTE_EDIT"),function() S.OpenNoteEditor(index) end},
        {T("NOTE_DELETE"),function() L().removeNote(ws(),index); refresh() end},S.WithDone({})[1] or {T("CANCEL"),function() end}},true)
end

local function bindNote(view,f,index,editing)
    f.index=index
    local function down(part) return function(_,button) if button=="LeftButton" then noteDrag(view,index,part) end end end
    local function up(_,button)
        if button=="RightButton" then S.OpenNoteMenu(f,index)
        elseif view.drag and view.drag.finish then view.drag.finish() end
    end
    if f.kind=="arrow" then
        for i,h in ipairs(f.handles) do
            h:EnableMouse(editing)
            h:SetScript("OnMouseDown",down(i==1 and "tail" or i==2 and "tip" or "move"))
            h:SetScript("OnMouseUp",up)
            if editing then h:Show() else h:Hide() end
        end
    else
        f:EnableMouse(editing)
        f:SetScript("OnMouseDown",down("move"))
        f:SetScript("OnMouseUp",up)
    end
end

local function layoutNotes(view,w)
    local notes=L().page(w).notes
    local used={text=0,arrow=0,icon=0}
    view.noteIndex={}
    for _,kind in pairs({"text","arrow","icon"}) do
        for _,f in ipairs(view.notePool[kind]) do
            f:Hide()
            if f.kind=="arrow" then for _,l in ipairs(f.lines) do l:Hide() end; for _,h in ipairs(f.handles) do h:Hide() end end
        end
    end
    for index,n in ipairs(notes) do
        used[n.kind]=used[n.kind]+1
        local f=noteFrame(view,n.kind,used[n.kind])
        view.noteIndex[index]=used[n.kind]
        local r,g,b=rgb(n.color)
        if n.kind=="text" then
            place(f,view.noteLayer,n.x,n.y,n.w,n.h)
            local font,_,flags=(GameFontHighlight and GameFontHighlight.GetFont and GameFontHighlight:GetFont())
            if font then f.text:SetFont(font,n.size,flags or "") end
            f.text:SetText(noteWords(n))
            f.text:SetTextColor(r,g,b)
            f.text:SetJustifyH(n.alignH)
            f.text:SetJustifyV(n.alignV)
            ns.WorkspaceTurn.text(f.text,f,n.w,n.h,n.rot,n.alignH,n.alignV)
            if n.bg then local br,bg,bb=rgb(n.bg); f.bg:SetColorTexture(br,bg,bb,0.7); f.bg:Show() else f.bg:Hide() end
            f:Show()
        elseif n.kind=="icon" then
            place(f,view.noteLayer,n.x,n.y,n.w,n.w)
            setIcon(f.tex,n.icon)
            S.TintIcon(f.tex,n.icon,r,g,b)
            if f.tex.SetRotation then f.tex:SetRotation(math.rad(n.rot)) end
            f:Show()
        else
            drawArrow(view,f,n)
            local mx,my=(n.x+n.x2)/2,(n.y+n.y2)/2
            for i,p in ipairs({{n.x,n.y},{n.x2,n.y2},{mx,my}}) do
                local h=f.handles[i]
                h:ClearAllPoints(); h:SetPoint("CENTER",view.noteLayer,"TOPLEFT",p[1],-p[2])
            end
        end
        bindNote(view,f,index,view.editing)
    end
    return #notes
end

function S.AddNote(kind)
    local view=S.views.workspace
    local w=ws()
    local top=math.floor((tonumber(view.scroll and view.scroll:GetVerticalScroll()) or 0)+0.5)
    local def={text={kind="text",x=20,y=top+20,w=220,h=60,text=T("BOARD_NEW_TEXT"),size=16,color="#ffffff",bg="#000000"},
        arrow={kind="arrow",x=40,y=top+80,x2=160,y2=top+40,color="#ffd100",size=3},
        icon={kind="icon",x=40,y=top+40,w=32,icon="star",color="#ffffff"}}
    local index=L().addNote(w,def[kind])
    if not index then return nil end
    if not view.editing then view.editing=true end
    refresh()
    if kind~="arrow" then S.OpenNoteEditor(index) end
    return index
end

-- Annotation editor ---------------------------------------------------------------------------------------
local SIZES,THICK,ICON_SIZES={10,12,14,18,24,32},{2,3,5,8},{24,32,48,64}
local COLORS={"#ffffff","#a0a0a0","#ffd100","#ff8000","#ff4040","#40c040","#4090ff","#c080ff"}
function S.OpenNoteEditor(index)
    local Theme=ns.Theme
    local w=ws()
    local n=L().page(w).notes[index]
    if not n then return nil end
    local d=S.noteEditor
    if not d then
        d=S.Dialog(T("NOTE_TITLE"),560,420)
        local box=CreateFrame("Frame",nil,d,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(box,"dark","border")
        box:SetPoint("TOPLEFT",14,-56); box:SetPoint("RIGHT",-14,0); box:SetHeight(90)
        local scroll=CreateFrame("ScrollFrame",nil,box,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",6,-6); scroll:SetPoint("BOTTOMRIGHT",-26,6)
        local edit=CreateFrame("EditBox",nil,scroll)
        edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetFontObject("GameFontHighlight")
        edit:SetWidth(490); edit:SetMaxLetters(L().MAX_NOTE_TEXT)
        edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        scroll:SetScrollChild(edit)
        box:EnableMouse(true); box:SetScript("OnMouseDown",function() edit:SetFocus() end)
        d.box,d.edit=box,edit
        d.textLabel=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        d.textLabel:SetPoint("BOTTOMLEFT",box,"TOPLEFT",0,4); d.textLabel:SetText(T("NOTE_TEXT"))
        local function row(y,label)
            local t=Theme.CreateText(d,"GameFontHighlightSmall","muted")
            t:SetPoint("TOPLEFT",14,y); t:SetWidth(90); t:SetText(label)
            return t
        end
        local function chips(y,label,values,name,width)
            local list={label=row(y,label)}
            for i,v in ipairs(values) do
                local c=S.Chip(d,tostring(v[2]),function() d.pending[name]=v[1]; S.RefreshNoteEditor() end,width or 56)
                c:SetPoint("TOPLEFT",110+(i-1)*((width or 56)+4),y+4)
                c.value=v[1]
                list[i]=c
            end
            d.groups[name]=list
            return list
        end
        d.groups={}
        local sizes,thick,iconSizes,ah,av,icons={}, {}, {}, {}, {}, {}
        for _,v in ipairs(SIZES) do sizes[#sizes+1]={v,v} end
        for _,v in ipairs(THICK) do thick[#thick+1]={v,v} end
        for _,v in ipairs(ICON_SIZES) do iconSizes[#iconSizes+1]={v,v} end
        for _,v in ipairs({"LEFT","CENTER","RIGHT"}) do ah[#ah+1]={v,T("A_"..v)} end
        for _,v in ipairs({"TOP","MIDDLE","BOTTOM"}) do av[#av+1]={v,T("A_"..v)} end
        chips(-160,T("NOTE_SIZE"),sizes,"size")
        chips(-160,T("NOTE_THICK"),thick,"thick")
        chips(-160,T("NOTE_SIZE"),iconSizes,"w")
        chips(-188,T("NOTE_ALIGN_H"),ah,"alignH",80)
        chips(-216,T("NOTE_ALIGN_V"),av,"alignV",80)
        for i,id in ipairs(ns.WorkspaceLayout.ICONS) do icons[i]={id,T("ICON_"..id)} end
        -- icons: two rows of pictures
        local iconList={label=row(-188,T("NOTE_ICON"))}
        for i,v in ipairs(icons) do
            local c=S.Chip(d,"",function() d.pending.icon=v[1]; S.RefreshNoteEditor() end,20)
            local half=math.ceil(#icons/2)
            c:SetPoint("TOPLEFT",100+((i-1)%half)*21,-184-math.floor((i-1)/half)*26)
            local pic=c:CreateTexture(nil,"OVERLAY"); pic:SetSize(16,16); pic:SetPoint("CENTER")
            setIcon(pic,v[1],true)
            Theme.SetTip(c,v[2])
            c.value=v[1]
            iconList[i]=c
        end
        d.groups.icon=iconList
        d.rotLabel=row(-244,"")
        d.rotMinus=Theme.CreateButton(d,"-15°",56,22,"default",function() d.pending.rot=((d.pending.rot or 0)-15)%360; S.RefreshNoteEditor() end)
        d.rotMinus:SetPoint("TOPLEFT",110,-240)
        d.rotPlus=Theme.CreateButton(d,"+15°",56,22,"default",function() d.pending.rot=((d.pending.rot or 0)+15)%360; S.RefreshNoteEditor() end)
        d.rotPlus:SetPoint("LEFT",d.rotMinus,"RIGHT",4,0)
        d.rotZero=Theme.CreateButton(d,"0°",44,22,"default",function() d.pending.rot=0; S.RefreshNoteEditor() end)
        d.rotZero:SetPoint("LEFT",d.rotPlus,"RIGHT",4,0)
        d.colorLabel=row(-276,T("NOTE_COLOR"))
        d.swatches={}
        for i,hex in ipairs(COLORS) do
            local s=CreateFrame("Button",nil,d)
            s:SetSize(22,22); s:SetPoint("TOPLEFT",110+(i-1)*26,-272)
            s.tex=s:CreateTexture(nil,"ARTWORK"); s.tex:SetAllPoints(); s.tex:SetColorTexture(rgb(hex))
            s:SetScript("OnClick",function() d.pending.color=hex; S.RefreshNoteEditor() end)
            d.swatches[i]=s
        end
        d.pick=Theme.CreateButton(d,T("NOTE_PICK"),120,22,"default",function()
            ns.WorkspaceTheme.pick(d.pending.color,function(hex) d.pending.color=hex; S.RefreshNoteEditor() end,function(hex)
                if hex then d.pending.color=hex end; S.RefreshNoteEditor()
            end)
        end)
        d.pick:SetPoint("TOPLEFT",110+#COLORS*26+8,-272)
        d.bg=Theme.CreateCheckbox(d,T("NOTE_BG"),function(self) d.pending.bg=self:GetChecked() and "#000000" or false; S.RefreshNoteEditor() end)
        d.bg:SetPoint("TOPLEFT",14,-306)
        d.status=Theme.CreateText(d,"GameFontHighlightSmall","accent")
        d.status:SetPoint("BOTTOMLEFT",14,46); d.status:SetPoint("RIGHT",-14,0)
        d.save=Theme.CreateButton(d,T("NOTE_SAVE"),140,24,"primary",function() S.SaveNoteEditor() end)
        d.save:SetPoint("BOTTOMRIGHT",-14,12)
        d.delete=Theme.CreateButton(d,T("NOTE_DELETE"),110,24,"default",function()
            L().removeNote(ws(),d.index); d:Hide(); refresh()
        end)
        d.delete:SetPoint("RIGHT",d.save,"LEFT",-8,0)
        S.noteEditor=d
    end
    d.index,d.kind=index,n.kind
    d.pending={size=n.size,thick=n.size,w=n.w,alignH=n.alignH,alignV=n.alignV,rot=n.rot,color=n.color,bg=n.bg,icon=n.icon}
    d.edit:SetText(noteWords(n))
    d.status:SetText("")
    S.RefreshNoteEditor()
    S.ShowWindowChild(d)
    return d
end
function S.RefreshNoteEditor()
    local d=S.noteEditor
    if not d then return end
    local kind,p=d.kind,d.pending
    local show={size=kind=="text",thick=kind=="arrow",w=kind=="icon",alignH=kind=="text",alignV=kind=="text",icon=kind=="icon"}
    for name,list in pairs(d.groups) do
        local on=show[name]
        if on then list.label:Show() else list.label:Hide() end
        for _,c in ipairs(list) do
            if on then c:Show() else c:Hide() end
            c:SetActive(p[name]==c.value)
        end
    end
    for _,f in ipairs({d.box,d.textLabel,d.bg}) do if kind=="text" then f:Show() else f:Hide() end end
    local rot=kind~="arrow"
    for _,f in ipairs({d.rotLabel,d.rotMinus,d.rotPlus,d.rotZero}) do if rot then f:Show() else f:Hide() end end
    d.rotLabel:SetText(T("NOTE_ROT",p.rot or 0))
    d.bg:SetChecked(p.bg and true or false)
    d.colorLabel:SetText(T("NOTE_COLOR").."  "..tostring(p.color))
end
function S.SaveNoteEditor()
    local d=S.noteEditor
    local p=d.pending
    local changes={color=p.color,rot=p.rot}
    if d.kind=="text" then
        changes.text=d.edit:GetText(); changes.size=p.size; changes.alignH=p.alignH; changes.alignV=p.alignV
        changes.bg=p.bg or false
    elseif d.kind=="arrow" then changes.size=p.thick; changes.rot=nil
    else changes.icon=p.icon; changes.w=p.w end
    local ok,why=L().setNote(ws(),d.index,changes)
    if not ok then d.status:SetText(T("NOTE_INVALID",tostring(why))); return false end
    d:Hide()
    refresh()
    return true
end

-- R4-19 (owner 13.12.2026): stacking order of the blocks. In the canvas the stored z decides (right
-- click: one layer forward/back, to front/back), in the grid blocks never overlap and keep list order.
-- Every block gets its own band of frame levels so its elements and edit handles stay with it;
-- annotations, snap preview and the element toolbar stay above all blocks.
S.BOARD_LEVEL_STEP=300
function S.StackBoard(view,items,mode)
    local base=(view.content.GetFrameLevel and view.content:GetFrameLevel()) or 1
    local rank={}
    if mode=="canvas" then
        for n,i in ipairs(L().canvasOrder(items)) do rank[i]=n end
    else
        for i in ipairs(items) do rank[i]=i end
    end
    local top=base+1
    -- R4-240: an element that starts folded and is open now lies above everything else, headings and arrows included
    local opened={}
    for _,card in ipairs(view.cards) do
        local r=rank[card.index]
        local state=r and items[card.index].canvasState
        if type(state)=="table" and state.collapsed==false and card.SetFrameLevel then
            opened[#opened+1]={card=card,rank=r}
        elseif r and card.SetFrameLevel then
            local level=base+1+(r-1)*S.BOARD_LEVEL_STEP
            card:SetFrameLevel(level)
            top=math.max(top,level+S.BOARD_LEVEL_STEP)
        end
    end
    if rawget(view,"noteLayer") then view.noteLayer:SetFrameLevel(top+10) end
    table.sort(opened,function(a,b) return a.rank<b.rank end)
    if opened[1] then top=top+30 end
    for _,o in ipairs(opened) do o.card:SetFrameLevel(top); top=top+S.BOARD_LEVEL_STEP end
    if rawget(view,"preview") then view.preview:SetFrameLevel(top+20) end
    view.stackTop=top
end
function S.MoveBoardLayer(card,how)
    local w=ws()
    if L().page(w).layout~="canvas" then return false end
    local ok=L().moveCanvasLayer(ns.WorkspaceSpec.items(w),card.index,how)
    if ok then refresh() end
    return ok
end

-- Board layout (called by the workspace page) --------------------------------------------------------------
function S.LayoutBoard(view)
    local w=ws()
    local page=L().page(w)
    local width=(view.scroll and view.scroll:GetWidth()) or (view:GetWidth() or 740)
    view.content:SetWidth(width)
    local cell=L().cell(width)
    view.cell=cell
    local items=ns.WorkspaceSpec.items(w)
    local mode=page.layout
    if mode=="canvas" then L().toCanvas(items,kindOf,cell) else L().ensure(items,kindOf) end
    S.StackBoard(view,items,mode)
    for _,card in ipairs(view.cards) do
        local it=items[card.index]
        if it then
            if mode=="canvas" then local f=it.free; place(card,view.content,f.x,f.y,f.w,f.h)
            else place(card,view.content,L().rect(it.pos,cell)) end
            -- M5c (owner 12.12.2026): in "Inhalt gestalten" the block stays movable and resizable exactly
            -- as in edit mode. The overlay lies under the element frames (free block area moves the
            -- block, an element moves the element) and its corner grip lies above them.
            local o=editOverlay(view,card)
            local designing=rawget(view,"partCard")==card
            local level=card:GetFrameLevel() or 1
            o:SetFrameLevel(level+P().MENU_LEVEL+1)
            o.grip:SetFrameLevel(level+P().GRIP_LEVEL)
            if view.editing then o:Show() else o:Hide() end
            o.turn:SetFrameLevel(level+P().GRIP_LEVEL)
            if S.ShapeFrame(o,view.editing and rawget(card,"outlinePx") or nil,1.5) or designing
                or P().shapeOf(it,rawget(card,"def"))=="none" then
                ns.Theme.SetBackdropAlpha(o,"none","none",0)
            else ns.Theme.SetBackdropAlpha(o,"none","accent",1) end
            placeHandles(view,card,o)
            S.LayoutPartEditor(view,card)
        end
    end
    -- guides: columns and rows of the grid while editing
    local rows=0
    if view.editing and mode=="grid" then
        local height=math.max(view.scroll and view.scroll:GetHeight() or 400,L().bottom(items,mode,cell)+200)
        rows=math.min(80,math.floor(height/(L().ROW+L().GAP)))
    end
    for r=1,math.max(rows,#view.rowGuides) do
        local g=view.rowGuides[r]
        if not g and r<=rows then
            g=view.content:CreateTexture(nil,"BACKGROUND")
            g:SetColorTexture(1,1,1,0.05)
            view.rowGuides[r]=g
        end
        if g then
            if r<=rows then
                g:ClearAllPoints()
                g:SetPoint("TOPLEFT",view.content,"TOPLEFT",0,-(r*(L().ROW+L().GAP)-L().GAP/2))
                g:SetPoint("RIGHT",view.content,"RIGHT",0,0)
                g:SetHeight(1)
                g:Show()
            else g:Hide() end
        end
    end
    for i,g in ipairs(view.guides) do
        if view.editing and mode=="grid" then
            g:ClearAllPoints()
            g:SetPoint("TOPLEFT",view.content,"TOPLEFT",i*(cell+L().GAP)-L().GAP/2,0)
            g:SetPoint("BOTTOM",view.content,"BOTTOM",0,0)
            g:SetWidth(1)
            g:Show()
        else g:Hide() end
    end
    local notes=layoutNotes(view,w)
    local bottom=L().bottom(items,mode,cell)
    for _,n in ipairs(page.notes) do bottom=math.max(bottom,(n.y2 or n.y)+(n.h or n.w or 0),n.y+(n.h or n.w or 0)) end
    local visibleHeight=view.scroll and view.scroll:GetHeight() or 1
    local contentHeight=math.max(bottom+(view.editing and 200 or 20),visibleHeight,1)
    view.content:SetHeight(contentHeight)
    local scrollbar=view.scroll and rawget(view.scroll,"ScrollBar")
    if scrollbar then
        local overflow=math.max(0,contentHeight-visibleHeight)
        scrollbar:SetShown(overflow>1)
        if overflow<=1 then view.scroll:SetVerticalScroll(0) end
    end
    -- toolbar
    view.pageButton:SetLabel(S.PageName(w,w.page))
    view.modeSeg:SetValue(mode)
    if view.editing then view.editButton:Hide(); view.doneButton:Show() else view.doneButton:Hide(); view.editButton:Show() end
    if ns.WorkspaceUndo then ns.WorkspaceUndo.show(view,view.editing) end
    local partCard=rawget(view,"partCard")
    if partCard and not (view.editing and partCard:IsShown()) then view.partCard=nil end
    if S.active=="workspace" and S.SetFooter then
        S.SetFooter(rawget(view,"partCard") and view.editing and T("PARTS_HINT") or view.editing and T("BOARD_EDIT_HINT") or T(mode=="grid" and "BOARD_FOOT_GRID" or "BOARD_FOOT_CANVAS",#items,notes),
            not view.editing and T("FOOT_TIP") or nil)
    end
    if view.empty then if #view.cards==0 and notes==0 then view.empty:Show() else view.empty:Hide() end end
end

-- Elements inside a block (M4e) -------------------------------------------------------------------------
-- "Inhalt gestalten" puts one card into element mode: every visible element gets a frame to drag and a
-- corner to resize, right-click aligns, hides, renames or deletes; a bar below the card adds texts,
-- shows hidden elements, picks the shape and fixes everything ("Fertig"). Data: Workspace/Parts.lua.
local function cardItem(card) return card.item end
local function changed(card)
    local redraw=rawget(card,"onPartChanged") or refresh
    redraw()
end
-- R4-45: edit an added text right where it stands: a box over the element, Enter keeps, Escape discards
-- R4-64 (owner 14.12.2026): type directly in the element instead of a game popup. One edit field
-- placed over anchor; Enter or clicking elsewhere keeps the text, Escape drops it.
function S.EditInline(anchor,text,maxLetters,apply,height,empty)
    local Theme=ns.Theme
    local e=S.partTextEdit
    if not e then
        e=CreateFrame("EditBox",nil,S.frame or UIParent,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(e,"dark","accent")
        e:SetFrameStrata("FULLSCREEN_DIALOG")
        e:SetFontObject("GameFontHighlight"); e:SetTextInsets(6,6,0,0); e:SetAutoFocus(false)
        local function close(keep)
            local fn=rawget(e,"apply")
            e.apply=nil
            e:Hide()
            local value=e:GetText()
            if keep and fn and value and (value~="" or rawget(e,"empty")) then fn(value) end
        end
        e.close=close
        e:SetScript("OnEnterPressed",function() close(true) end)
        e:SetScript("OnEscapePressed",function() close(false) end)
        e:SetScript("OnEditFocusLost",function() if rawget(e,"apply") then close(true) end end)
        S.partTextEdit=e
    end
    e.apply,e.empty=apply,empty
    -- a display on the screen is edited while the main window is closed
    local window=S.frame
    local home=window and window:IsVisible()==true and window or UIParent
    if e:GetParent()~=home then e:SetParent(home); e:SetFrameStrata("FULLSCREEN_DIALOG") end
    if e.SetMaxLetters then e:SetMaxLetters(maxLetters or 200) end
    e:ClearAllPoints()
    e:SetPoint("LEFT",anchor,"LEFT",0,0)
    e:SetSize(math.max(140,(anchor.GetWidth and anchor:GetWidth() or 0)),height or 24)
    e:SetText(text or "")
    e:Show(); e:SetFocus(); e:HighlightText()
    return e
end
function S.EditPartText(card,id,frame)
    if type(id)~="number" or not card then return nil end
    local item=cardItem(card)
    local a=card.anchor or {}
    P().ensure(item,card.kind,a.w or 1,a.h or 1,rawget(card,"def"))
    local label=item.parts and item.parts.labels and item.parts.labels[id]
    if not label or label.icon then return nil end
    return S.EditInline(frame or card,label.text,P().MAX_LABEL_TEXT,function(text)
        if P().setLabel(item,id,text) then changed(card); if rawget(card,"hudEntry") then S.RefreshHUD() end end
    end)
end
-- Changes one building block of the surface shown on this card and draws it everywhere. A display without a link to
-- a workspace keeps its own copy of the component; only that copy changes.
function S.ChangePiece(card,index,change)
    local item,def=cardItem(card),rawget(card,"def")
    local entry=rawget(card,"hudEntry")
    local Spec=ns.WorkspaceSpec
    local clean,errors
    if entry and not S.hudLink(entry) then
        local draft=Spec.export(def)
        change(draft.canvas.items[index])
        clean,errors=Spec.validate(draft)
        if clean then entry.def=clean end
    elseif Spec.get(item.ref)==def then clean,errors=Spec.editPiece(item,index,change)
    else return nil end
    if not clean then S.SetFooter(errors and S.errorText(errors[1]) or T("CONTENT_INVALID")); return nil end
    card.def=clean; changed(card); S.RefreshHUD()
    return true
end
-- QA-132: right click on a checklist, a free table or a released text outside the editor
function S.OpenTextMenu(card,index,anchor,row)
    local item,def=cardItem(card),rawget(card,"def")
    local p=def and def.canvas and def.canvas.items[index]
    if not p then return nil end
    local Cv=ns.WorkspaceCanvas
    local entries={{T("PARTS_RENAME"),function() S.EditPieceInline(card,index,anchor,row) end}}
    local list=p.type=="checklist"
    if list or p.type=="sheet" then
        if #p.rows<Cv.MAX_ROWS then
            entries[#entries+1]={T(list and "TASK_ADD" or "ROW_ADD"),function()
                local at=#p.rows+1
                local ok=S.ChangePiece(card,index,function(piece) piece.rows[at]=list and {text=T("TASK_NEW",at)} or {} end)
                -- write into the new line at once
                for _,d in ipairs(ok and list and rawget(card,"canvasView") and card.canvasView.drawn or {}) do
                    if d.index==index and d.row==at and d.words then S.EditPieceInline(card,index,d.words,at) end
                end
            end}
        end
        if #p.rows>1 then
            entries[#entries+1]={T(list and "TASK_DELETE" or "ROW_DELETE"),function()
                local before=p.rows
                local at=row or #before
                if S.ChangePiece(card,index,function(piece) table.remove(piece.rows,at) end) and list then
                    Cv.removeRow(item,index,{rows=before},at); changed(card); S.RefreshHUD()
                end
            end}
        end
    end
    local handler=card:GetScript("OnMouseUp")
    if handler then entries[#entries+1]={T("MENU_ELEMENT"),function() handler(card,"RightButton") end} end
    return S.BoardPopup(anchor,entries,true)
end
-- R4-64: double click on a text block edits its text, on a checklist the task under the cursor
function S.EditPieceInline(card,index,frame,row)
    local def=rawget(card,"def")
    local p=def and def.canvas and def.canvas.items[index]
    if not p then return nil end
    local function apply(change) S.ChangePiece(card,index,change) end
    if p.type=="text" then
        return S.EditInline(frame,p.text,ns.WorkspaceCanvas.MAX_TEXT,function(text) apply(function(x) x.text=text end) end)
    elseif p.type=="checklist" or p.type=="sheet" then
        local view=rawget(card,"canvasView")
        local window=view and view.windows and view.windows[index] or {}
        local column=1
        if not row then
            row=1
            local top,left=frame.GetTop and frame:GetTop(),frame.GetLeft and frame:GetLeft()
            local height=frame.GetHeight and frame:GetHeight()
            local x,y
            if type(GetCursorPosition)=="function" then x,y=GetCursorPosition() end
            local scale=frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
            if type(top)=="number" and type(height)=="number" and height>0 and type(y)=="number" then
                -- the frame can be a little larger than the drawn list
                local grow=window.h and height/window.h or 1
                row=math.floor(((top-y/scale)/grow-(window.top or 0))/(window.rowH or height/#p.rows))+(window.first or 1)
            end
            if window.cx and type(left)=="number" and type(x)=="number" then
                local start=window.cx[1] and window.cx[1][1] or 0
                local width=frame.GetWidth and frame:GetWidth()
                local grow=type(width)=="number" and width>0 and width/window.w or 1
                for n=1,#p.columns do
                    local place=window.cx[n]
                    if place and (x/scale-left)/grow>=place[1]-start then column=n end
                end
            end
        end
        if p.type=="sheet" then
            if row<(window.first or 1) and p.header then
                return S.EditInline(frame,p.columns[column].title or "",40,function(text) apply(function(x) x.columns[column].title=text end) end,nil,true)
            end
            row=math.max(1,math.min(#p.rows,row))
            return S.EditInline(frame,p.rows[row][column] or "",80,function(text) apply(function(x) x.rows[row][column]=text end) end,nil,true)
        end
        row=math.max(1,math.min(#p.rows,row))
        return S.EditInline(frame,p.rows[row].text,80,function(text) apply(function(x) x.rows[row].text=text end) end)
    end
end
local function partRect(card,id)
    local a=card.anchor
    local r=P().resolve(cardItem(card),card.kind,a.w,a.h,rawget(card,"def"))
    return P().get(r,id)
end
-- QA-078: frame, resize corner and turning handle of a part turn with it. The round handle above appears at
-- the part last touched, so neighbouring parts do not cover each other with handles.
local function placePartHandles(card,f,r)
    local rot=P().canRotate(f.id) and r.rot or 0
    local points=rot~=0 and ns.WorkspaceFreeform.pixels(P().POLYGONS.rect,r.w,r.h,-rot) or nil
    ns.Theme.SetBackdropAlpha(f,"none","accent",S.ShapeFrame(f,points,1.5) and 0 or 1)
    local rad=math.rad(-rot)
    local c,s=math.cos(rad),math.sin(rad)
    f.grip:ClearAllPoints(); f.turn:ClearAllPoints()
    if points then
        f.grip:SetPoint("CENTER",f,"TOPLEFT",points[5],-points[6])
        local out=r.h/2+13
        f.turn:SetPoint("CENTER",f,"TOPLEFT",r.w/2+s*out,-(r.h/2-c*out))
        local x0,y0,x1,y1=ns.WorkspaceFreeform.box(points)
        if f.SetHitRectInsets then f:SetHitRectInsets(x0,r.w-x1,y0,r.h-y1) end
    else
        f.grip:SetPoint("BOTTOMRIGHT",0,0)
        -- a part at the upper edge keeps the handle inside reach, beside it
        if r.y+(card.anchor and card.anchor.y or 0)<24 then f.turn:SetPoint("LEFT",f,"RIGHT",2,0)
        else f.turn:SetPoint("BOTTOM",f,"TOP",0,2) end
        if f.SetHitRectInsets then f:SetHitRectInsets(0,0,0,0) end
    end
    f.turn:SetShown(P().canRotate(f.id) and rawget(card,"activePart")==f.id)
end
local function activatePart(card,f)
    local view=S.views and S.views.workspace
    if view and rawget(view,"drag") or rawget(card,"activePart")==f.id then return end
    card.activePart=f.id
    for _,other in ipairs(rawget(card,"partFrames") or {}) do
        other.turn:SetShown(other.id==f.id and P().canRotate(f.id))
    end
end
local function partFrame(view,card,n)
    local Theme=ns.Theme
    card.partFrames=rawget(card,"partFrames") or {}
    local f=card.partFrames[n]
    if f then return f end
    f=CreateFrame("Frame",nil,card,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(f,"none","accent")
    f:SetFrameLevel((card:GetFrameLevel() or 1)+8)
    f:EnableMouse(true)
    f.grip=CreateFrame("Frame",nil,f)
    f.grip:SetSize(10,10); f.grip:SetPoint("BOTTOMRIGHT",0,0); f.grip:EnableMouse(true)
    f.grip.tex=f.grip:CreateTexture(nil,"OVERLAY"); f.grip.tex:SetAllPoints()
    f.grip.tex:SetColorTexture(ns.Theme.Color("accent"))
    -- Draw on a local copy while dragging. Escape/closing the editor discards the preview.
    local function preview(change)
        local a=card.anchor
        local original=card.item
        local draft={parts=ns.WorkspaceSpec.copy(original.parts),shape=original.shape}
        change(draft)
        S.AdaptCard(card,a.w,a.h,draft)
        -- names and values are drawn by the chart itself
        if P().MULTI[f.id] or f.id=="pieRing" then S.FillCard(card,S.activeWorkspace and S.activeWorkspace() or nil) end
        return function() original.parts=draft.parts end
    end
    f.turn=CreateFrame("Frame",nil,f,Theme.BACKDROP_TEMPLATE)
    f.turn:SetSize(22,22)
    f.turn:SetPoint("BOTTOM",f,"TOP",0,2)
    f.turn:EnableMouse(true)
    Theme.ApplyBackdrop(f.turn,"panel","accent")
    Theme.TurnIcon(f.turn,14,"accent")
    Theme.SetTip(f.turn,T("TIP_PARTS_TURN"))
    f.turn:SetScript("OnMouseDown",function(_,button)
        if button~="LeftButton" or not P().canRotate(f.id) then return end
        local r=partRect(card,f.id)
        local a=card.anchor
        local cx,cy=card:GetLeft()+r.x+r.w/2,card:GetTop()-r.y-r.h/2
        local function angle(x,y)
            local _,rad=L().arrowGeometry({x=cx,y=-cy,x2=x,y2=-y})
            return math.deg(rad)
        end
        local initial=angle(cursor(view.content))
        startDrag(view,function(_,_,x,y)
            local rotation=(r.rot or 0)+angle(x,y)-initial
            return preview(function(item)
                P().setRotation(item,card.kind,a.w,a.h,f.id,rotation,rawget(card,"def"))
            end)
        end)
    end)
    f.turn:SetScript("OnMouseUp",function(_,button)
        if button=="RightButton" then f:GetScript("OnMouseUp")(f,button)
        else
            local drag=rawget(view,"drag")
            if drag and drag.finish then drag.finish() end
        end
    end)
    f:SetScript("OnEnter",function() activatePart(card,f) end)
    local function geometry(x,y,w,h)
        return preview(function(item)
            local a=card.anchor
            P().set(item,card.kind,a.w,a.h,f.id,x,y,w,h,rawget(card,"def"))
        end)
    end
    f:SetScript("OnMouseDown",function(_,button)
        if button~="LeftButton" then return end
        -- R4-44: move the box as shown (fitted to its text), not the wide stored box; otherwise a title
        -- or number spanning the card could hardly move to the right
        local r=partRect(card,f.id)
        if r and S.FitTextRect then r=S.FitTextRect(card,f.id,r) end
        if not r then return end
        startDrag(view,function(dx,dy)
            local a=card.anchor
            local lx,ly,bw,bh=P().shapeArea(card.item.parts and card.item.parts.fitShape,a.w,a.h)
            local x=P().clamp(r.x+dx,lx,lx+math.max(0,bw-r.w))
            local y=P().clamp(r.y+dy,ly,ly+math.max(0,bh-r.h))
            f:ClearAllPoints(); f:SetPoint("TOPLEFT",card,"TOPLEFT",x,-y)
            return geometry(x,y,r.w,r.h)
        end)
    end)
    f:SetScript("OnMouseUp",function(_,button)
        if button=="RightButton" then
            if card.kind=="canvas" and f.id=="chart" and not rawget(view,"noPartBar") then S.PartMenu(card)
            else S.OpenPartMenu(card,f.id,f) end
            return
        end
        if button~="LeftButton" then return end
        local drag=rawget(view,"drag")
        if drag and drag.finish then drag.finish() end
        -- R4-45: a double click on an added text edits it in place
        local now=type(GetTime)=="function" and GetTime() or 0
        if rawget(f,"lastClick") and now-f.lastClick<0.4 and P().pieceIndex(f.id) then
            f.lastClick=nil
            S.EditPieceInline(card,P().pieceIndex(f.id),f)
        elseif type(f.id)=="number" and rawget(f,"lastClick") and now-f.lastClick<0.4 then
            f.lastClick=nil
            S.EditPartText(card,f.id,f)
        elseif rawget(f,"lastClick") and now-f.lastClick<0.4 and S.HasSingleParts(card,f.id) then
            f.lastClick=nil
            S.OpenSingleParts(card,f.id)
        elseif rawget(f,"lastClick") and now-f.lastClick<0.4 and (P().TEXT[f.id] or P().valueIndex(f.id)) then
            f.lastClick=nil
            S.EditPartWords(card,f.id,f)
        else
            f.lastClick=now
        end
    end)
    f.grip:SetScript("OnMouseDown",function(_,button)
        if button~="LeftButton" then return end
        local r=partRect(card,f.id)
        if r and S.FitTextRect then r=S.FitTextRect(card,f.id,r) end
        if not r then return end
        local rad=math.rad(-(r.rot or 0))
        startDrag(view,function(dx,dy)
            dx,dy=dx*math.cos(rad)+dy*math.sin(rad),dy*math.cos(rad)-dx*math.sin(rad)
            local a=card.anchor
            local lx,ly,bw,bh=P().shapeArea(card.item.parts and card.item.parts.fitShape,a.w,a.h)
            local w=math.max(1,math.min(lx+bw-r.x,r.w+dx))
            local h=math.max(1,math.min(ly+bh-r.y,r.h+dy))
            f:SetSize(w,h)
            return geometry(r.x,r.y,w,h)
        end)
    end)
    f.grip:SetScript("OnMouseUp",function(_,button)
        if button=="RightButton" then f:GetScript("OnMouseUp")(f,button)
        else
            local drag=rawget(view,"drag")
            if drag and drag.finish then drag.finish() end
        end
    end)
    card.partFrames[n]=f
    return f
end
-- Shows or hides the element frames of one card (called for every card by LayoutBoard).
function S.LayoutPartEditor(view,card)
    local frames=rawget(card,"partFrames") or {}
    local active=view.editing and rawget(view,"partCard")==card
    if not active then
        for _,f in ipairs(frames) do f:Hide() end
        return
    end
    local a=card.anchor
    local parts=rawget(card,"resolvedParts") or P().resolve(cardItem(card),card.kind,a.w,a.h,rawget(card,"def"))
    local open=rawget(card,"partOpen")
    local ids=P().ids(card.kind,parts,open)
    local ranks=not open and parts.ranks or P().ranks(parts,ids)
    local base=(card:GetFrameLevel() or 1)+P().HIT_LEVEL
    for n,id in ipairs(ids) do
        local f=partFrame(view,card,n)
        local r=P().get(parts,id)
        if r and S.FitTextRect then r=S.FitTextRect(card,id,r) end
        if rawget(f,"id")~=id then f.lastClick=nil end
        f.id=id
        local level=base+(id=="menu" and #ids-1 or ranks[id])*2
        f:SetFrameLevel(level)
        f.grip:SetFrameLevel(level+1)
        f.turn:SetFrameLevel(level+1)
        f.rank=ranks[id]
        if r and not r.hide then
            placePartHandles(card,f,r)
            f:ClearAllPoints(); f:SetPoint("TOPLEFT",card,"TOPLEFT",r.x,-r.y); f:SetSize(math.max(4,r.w),math.max(4,r.h)); f:Show()
        else f:Hide() end
    end
    for n=#ids+1,#(rawget(card,"partFrames") or {}) do card.partFrames[n]:Hide() end
    if rawget(view,"noPartBar") then return end
    if S.SetFooter then S.SetFooter(T("PARTS_HINT")) end
end
-- R4-70: every part by layer, front first; choosing one opens its menu, also when it is covered
local function partName(card,id)
    if card.kind=="canvas" and id=="chart" then return T("CANVAS_BACKGROUND") end
    if type(id)=="number" then
        local r=partRect(card,id)
        local text=r and (r.text or r.icon)
        return T("LAYER_ITEM_LABEL",id)..(text and (": "..tostring(text):sub(1,24)) or "")
    end
    local v,a,pc=P().valueIndex(id),P().arrowIndex(id),P().pieceIndex(id)
    if v then return T("PART_EXTRA",v) end
    if a then return T("LAYER_ITEM_ARROW",a) end
    if pc then local rp=partRect(card,id); return T("PIECE_"..((rp and rp.type) or "text"),pc) end
    return T("PART_"..id)
end
-- R4-190: names, values, headings and axis texts belong to the chart until they are arranged one by one
function S.HasSingleParts(card,id)
    if id~="chart" and id~="axis" then return false end
    for _,inner in ipairs(P().INNER[card.kind] or {}) do if P().GROUPED[inner]==id and not P().FIXED[inner] then return true end end
    return false
end
-- R4-198 (owner 20.12.2026): what was taken apart goes back to its place; colours, sizes and own words stay
function S.JoinParts(card)
    local w,h=card.anchor.w,card.anchor.h
    local ok=P().join(cardItem(card),card.kind,w,h,rawget(card,"def"))
    local open=rawget(card,"partOpen")
    card.partOpen=nil
    if ok or open then changed(card) end
    return ok
end
function S.OpenSingleParts(card,id)
    card.partOpen=rawget(card,"partOpen")~=id and id or nil
    S.LayoutPartEditor(S.views.workspace,card)
end
local function liveText(card,id)
    local v=P().valueIndex(id)
    local fs=v and rawget(card,"extraValues") and card.extraValues[v] and card.extraValues[v].text
        or ({axisFirst=rawget(card,"first"),axisTop=rawget(card,"top"),axisLast=rawget(card,"last"),axisTitle=rawget(card,"axisLines") and card.axisLines.title,
            headKey=rawget(card,"head") and card.head.key,headValue=rawget(card,"head") and card.head.value,headCount=rawget(card,"head") and card.head.n,
            headShare=rawget(card,"head") and card.head.share})[id] or rawget(card,id)
    if id=="mapName" and rawget(card,"mapPanel") and rawget(card.mapPanel,"nameLine")=="selector" then fs=card.mapPick end
    return fs and rawget(fs,"live") or ""
end
S.PartLiveText=liveText
-- The wording of any text. What the player leaves of the live text goes on changing by itself.
function S.SetPartWords(card,id,text)
    local a=card.anchor or {}
    local live=liveText(card,id)
    if text==live or text=="" then text=nil
    elseif text and live~="" and not text:find("{}",1,true) then
        local from,to=text:find(live,1,true)
        if from then text=text:sub(1,from-1).."{}"..text:sub(to+1) end
    end
    if not P().setText(cardItem(card),card.kind,a.w or 1,a.h or 1,id,text,rawget(card,"def")) then S.SetFooter(T("CONTENT_INVALID")); return false end
    changed(card)
    if rawget(card,"hudEntry") then S.RefreshHUD() end
    return true
end
function S.EditPartWords(card,id,frame)
    local own=P().stored(cardItem(card),id)
    S.SetFooter(T("PARTS_WORDS_HINT"))
    return S.EditInline(frame or card,own and own.text or liveText(card,id),P().MAX_LABEL_TEXT,function(text) S.SetPartWords(card,id,text) end,nil,true)
end
function S.SinglePartEntries(card)
    local list={}
    for _,id in ipairs(P().KINDS[card.kind] or {}) do
        local r=id~="menu" and id~="meta" and (card.kind~="canvas" or id~="chart") and partRect(card,id)
        if r then
            local own=P().stored(cardItem(card),id)
            local gone=own and (own.hide or own.deleted)
            list[#list+1]={(gone and "– " or "")..T("PART_"..id),function() S.OpenPartMenu(card,id,card) end}
        end
    end
    return list
end
function S.PartLayerEntries(card)
    local a=card.anchor
    local parts=rawget(card,"resolvedParts") or P().resolve(cardItem(card),card.kind,a.w,a.h,rawget(card,"def"))
    local ids=P().ids(card.kind,parts)
    local ranks=parts.ranks or P().ranks(parts,ids)
    table.sort(ids,function(x,y) return (ranks[x] or 0)>(ranks[y] or 0) end)
    local list={}
    for n,id in ipairs(ids) do
        list[#list+1]={n..". "..partName(card,id),function() S.OpenPartMenu(card,id,card) end}
    end
    return list
end
-- R4-68: right click on the card being designed: add parts and reach data, contents, done
local function hasCanvasContents(card)
    local def=rawget(card,"def")
    return card.kind=="canvas" and type(def)=="table" and type(def.canvas)=="table" and type(def.canvas.items)=="table"
end
-- R4-25: a further number on any element, for example "Gold here" on a map cut
function S.CanAddValue(card)
    local def=rawget(card,"def")
    if not def or card.kind=="canvas" then return false end
    return #(def.parts and def.parts.values or {})<P().MAX_VALUES
end
function S.PartMenu(card)
    local entries={
        {T("PARTS_ADD_TEXT"),topic="add",function() S.AddPartLabel(card) end},
        {T("PARTS_ADD_ARROW"),topic="add",function()
            local a=card.anchor
            if P().addArrow(cardItem(card),card.kind,a.w,a.h,rawget(card,"def")) then refresh() end
        end},
        {T("PARTS_ADD_VALUE"),topic="add",tip=ns.Locale.tip("PARTS_ADD_VALUE"),S.CanAddValue(card),sub=S.ValueEntries(card)},
        {T("PARTS_LAYERS"),topic="parts",sub=S.PartLayerEntries(card)},
        {T("PARTS_ELEMENTS"),topic="parts",tip=ns.Locale.tip("PARTS_ELEMENTS"),function() S.OpenPartElements(card,card) end},
        {T("PARTS_SHAPE"),topic="look",tip=ns.Locale.tip("PARTS_SHAPE"),function() S.OpenPartShapes(card,card) end},
    }
    for _,e in ipairs(S.DataEntries(card)) do entries[#entries+1]=e end
    entries[#entries+1]={T("PARTS_DATA"),topic="data",tip=ns.Locale.tip("PARTS_DATA"),function() S.OpenBuilder(card.index) end}
    if card.kind~="canvas" then
        entries[#entries+1]={T("PARTS_SINGLE"),topic="parts",tip=ns.Locale.tip("PARTS_SINGLE"),sub=S.SinglePartEntries(card)}
        local only=card.kind=="model" and "PARTS_ONLY_model" or card.kind=="metric" and "PARTS_ONLY_metric" or "PARTS_ONLY"
        entries[#entries+1]={T(only),topic="parts",tip=ns.Locale.tip(only),function()
            local a=card.anchor
            if P().only(cardItem(card),card.kind,a.w,a.h,rawget(card,"def")) then changed(card) end
        end}
    end
    if P().apart(cardItem(card),card.kind) then
        entries[#entries+1]={T("PARTS_JOIN"),tip=ns.Locale.tip("PARTS_JOIN"),function() S.JoinParts(card) end}
    end
    if hasCanvasContents(card) then
        local shapes={}
        for _,shape in ipairs(ns.WorkspaceCanvas.NEW_SHAPES) do
            shapes[#shapes+1]={T("SHAPE_KIND_"..shape),function() S.AddCanvasPiece(card,shape,true) end}
        end
        shapes[#shapes+1]={T("SHAPE_DRAW"),function() S.DrawCanvasShape(card) end}
        entries[#entries+1]={T("PARTS_ADD_SHAPE"),topic="add",sub=shapes}
        entries[#entries+1]={T("PARTS_CONTENTS"),topic="parts",tip=ns.Locale.tip("PARTS_CONTENTS"),function() S.OpenCanvasContents(card) end}
    end
    if card.kind=="map" and rawget(card,"def") and (card.def.view=="map" or card.def.view=="heatmap") and not ns.WorkspaceMapView.cutOf(cardItem(card)) then
        local ready=S.CanCutMap(card)
        entries[#entries+1]={T("MAP_CUT"),function() S.StartMapCut(card) end,ready,topic="map",
            tip=ns.Locale.tip("MAP_CUT")..(ready and "" or "\n"..T("MAP_CUT_WAIT"))}
        entries[#entries+1]={T("MAP_AREA"),function() S.StartMapCut(card,true) end,ready,topic="map",
            tip=ns.Locale.tip("MAP_AREA")..(ready and "" or "\n"..T("MAP_CUT_WAIT"))}
    end
    into("text",S.TextEntries(card),entries)
    into("look",S.CardBackgroundEntries(card),entries)
    if S.OpenColors then entries[#entries+1]={T("COLORS_OPEN"),tip=ns.Locale.tip("COLORS_OPEN"),function() S.OpenColors(card) end} end
    entries[#entries+1]={T("PARTS_DONE"),last=true,function() S.EditParts(nil) end}
    return S.BoardPopup(card,S.MenuTopics(entries),true)
end
function S.EditParts(card)
    local view=S.views.workspace
    if rawget(view,"partCard") and view.partCard~=card then view.partCard.partOpen=nil end
    if card and not view.editing then view.editing=true end
    view.partCard=card
    refresh()
    return card
end
local function cardSize(card) local a=card.anchor; return a.w,a.h end
local function colourChoices(current,apply)
    local list={{T("PAINT_CLEAR"),function() apply(nil) end},
        {T("NOTE_PICK"),function() ns.WorkspaceTheme.pick(current or "#ffffff",nil,function(hex) if hex then apply(hex) end end) end}}
    for _,hex in ipairs(COLORS) do
        list[#list+1]={ns.Theme.Swatch(hex,10,20).."  "..hex,function() apply(hex) end}
    end
    return list
end
-- R4-200 (owner 20.12.2026): every text of an element with its size and colour: one right click on the list, the table,
-- the ring, the bars, the line, the map or the timeline is enough, nothing has to be taken apart.
S.FONT_SIZES={6,8,10,11,12,13,14,16,18,20,24,28,32,40,48,64,80,96}
function S.TextParts(card)
    local out={}
    if card.kind=="canvas" then return out end
    local parts=rawget(card,"resolvedParts")
    if not parts then return out end
    local function add(id)
        local r=P().get(parts,id)
        if r and not r.hide and not r.icon then out[#out+1]=id end
    end
    for _,id in ipairs(P().KINDS[card.kind] or {}) do
        if id~="meta" and (P().TEXT[id] or P().MULTI[id]) and not P().BUTTON[id] then add(id) end
    end
    for i in ipairs(parts.values or {}) do add("v"..i) end
    for i in ipairs(parts.labels or {}) do add(i) end
    return out
end
function S.TextEntries(card)
    local ids=S.TextParts(card)
    if #ids==0 then return {} end
    local item,def=cardItem(card),rawget(card,"def")
    local box=rawget(card,"anchor")
    local w,h=box and box.w or card:GetWidth(),box and box.h or card:GetHeight()
    local function style(list)
        local first=P().get(card.resolvedParts,list[1]) or {}
        local same=function(key) for _,id in ipairs(list) do local r=P().get(card.resolvedParts,id); if (r and r[key])~=first[key] then return nil end end return first[key] end
        local sizes={}
        local size=same("fontSize")
        local function choose(n)
            for _,id in ipairs(list) do P().setFontSize(item,card.kind,w,h,id,n,def) end
            changed(card)
            if rawget(card,"projection") then S.RefreshHUD() end
        end
        sizes[1]={(size==nil and #list==1 and "» " or "")..T("PARTS_AUTO"),function() choose(nil) end}
        for _,n in ipairs(S.FONT_SIZES) do sizes[#sizes+1]={(size==n and "» " or "")..n,function() choose(n) end} end
        return {{T("PARTS_FONT"),sub=sizes},{T("NOTE_COLOR"),sub=colourChoices(same("color"),function(hex)
            for _,id in ipairs(list) do P().setColor(item,card.kind,w,h,id,"color",hex,def) end
            changed(card)
            if rawget(card,"projection") then S.RefreshHUD() end
        end)}}
    end
    local out={}
    if #ids>1 then out[1]={T("TEXT_ALL"),sub=style(ids),tip=ns.Locale.tip("TEXT_ALL")} end
    for _,id in ipairs(ids) do
        local name=type(id)=="number" and T("LAYER_ITEM_LABEL",id) or P().valueIndex(id) and T("PART_EXTRA",P().valueIndex(id)) or T("PART_"..id)
        out[#out+1]={name,sub=style({id})}
    end
    return out
end
local PALETTE={"#338ced","#e76624","#00a888","#d28e05","#e24d8b","#0aac23"}
local function cardColours(card,item,def)
    local entries={}
    local function assign(key,v)
        item.paint=item.paint or {}
        item.paint[key]=v
        if not next(item.paint) then item.paint=nil end
        changed(card)
    end
    local function get(key) return item.paint and item.paint[key] or def and def.style and def.style[key] end
    for _,entry in ipairs({{"NOTE_BG","background"},{"PAINT_TEXT","text"},{"PAINT_ACCENT","accent"},{"PAINT_BORDER","border"}}) do
        local key=entry[2]
        entries[#entries+1]={T(entry[1]),sub=colourChoices(get(key),function(hex) assign(key,hex) end)}
    end
    if card.kind=="bars" or card.kind=="pie" then
        local list={{T("PAINT_INFO"),nil,false},
            {T("PAINT_STANDARD"),function() assign("colors",ns.WorkspaceSpec.copy(PALETTE)) end},
            {T("PAINT_CLEAR"),function() assign("colors",nil) end}}
        for i=1,12 do
            local index=i
            list[#list+1]={T("PAINT_SLOT",i),function()
                local colours=ns.WorkspaceSpec.copy(get("colors") or PALETTE)
                ns.WorkspaceTheme.pick(colours[index] or PALETTE[(index-1)%6+1],nil,function(hex)
                    if not hex then return end
                    local n=#colours
                    for j=n+1,index do colours[j]=colours[(j-1)%n+1] end
                    colours[index]=hex
                    assign("colors",colours)
                end)
            end}
        end
        entries[#entries+1]={T("PAINT_PALETTE"),sub=list}
    end
    entries[#entries+1]={T("PAINT_CLEAR"),function() item.paint=nil; changed(card) end}
    return entries
end
-- Copy a validated library metric into a block without retaining a library dependency.
-- R4-306: the numbers of the same source as the full length of a bar; with a "maximum" that one comes first
function S.RowValues(query,choose)
    local Q,P=ns.WorkspaceQuery,ns.WorkspaceProvider
    local list={}
    for name,meta in pairs(type(query)=="table" and type(query.measure)=="table" and Q.sourceFields(query.source) or {}) do
        if name~="actor" and name~="id" and (meta[1]=="int" or meta[1]=="number") then
            local own=ns.WorkspaceSpec.copy(query)
            own.group,own.sort,own.limit,own.measure=nil,nil,nil,{agg="latest",field=name}
            local formula={query=own}
            if Q.groupPlan(formula,nil,query.group) then
                list[#list+1]={P.fieldLabel(name,ns.Locale.lang()),function() choose(formula) end,name=(name=="maximum" or name=="max") and "" or name}
            end
        end
    end
    table.sort(list,function(a,b) return a.name<b.name end)
    return list
end
local function metricChoices(group,choose)
    local Spec,Q=ns.WorkspaceSpec,ns.WorkspaceQuery
    local choices={}
    for _,entry in ipairs(Spec.list()) do
        local def=entry.def
        if def.view=="metric" and (group and Q.groupPlan(def.formula,def.defs,group) or not group and Q.check(def.formula,def.defs)) then
            local title=Spec.titleOf(def,nil,lang())
            choices[#choices+1]={title,function()
                local function expand(node)
                    if node.const~=nil then return {const=node.const,unit=node.unit} end
                    if not node.query and node.ref then return expand(def.defs[node.ref]) end
                    local out=Spec.copy(node)
                    if out.query and not out.query.range then out.query.range=Spec.copy(def.range) end
                    if out.query then return {query=out.query} end
                    for i,arg in ipairs(node.args or {}) do out.args[i]=expand(arg) end
                    return out
                end
                choose(expand(def.formula),#title<=24 and title or T("COLUMN_value"))
            end}
        end
    end
    return choices
end

function S.ValueEntries(card)
    local list={}
    for _,entry in ipairs(metricChoices(nil,function(formula,title) S.AddCardValue(card,formula,title) end)) do list[#list+1]=entry end
    return list
end
function S.AddCardValue(card,formula,title)
    local item,def=cardItem(card),rawget(card,"def")
    if not S.CanAddValue(card) or ns.WorkspaceSpec.get(item.ref)~=def then return nil end
    local a=card.anchor
    local count=#(def.parts and def.parts.values or {})
    local wide=math.min(P().UNIT,math.max(120,math.floor(110000/a.w)))
    local high=math.min(400,math.max(60,math.floor(22000/a.h)))
    local y=math.max(0,math.min(P().UNIT-high,math.floor(P().UNIT*0.62)-count*high))
    local rect={x=math.floor((P().UNIT-wide)/2),y=y,w=wide,h=high,align="CENTER",formula=formula}
    local clean,errors=ns.WorkspaceSpec.addValue(item,rect,lang())
    if not clean then S.SetFooter(errors and S.errorText(errors[1]) or T("CONTENT_INVALID")); return nil end
    card.def=clean
    -- the name stands above the number as a text of its own
    local label=P().addLabel(item,card.kind,a.w,a.h,title,clean)
    if type(label)=="number" then
        local small=math.max(40,math.floor(high*0.6))
        P().set(item,card.kind,a.w,a.h,label,rect.x*a.w/1000,math.max(0,y-small)*a.h/1000,wide*a.w/1000,small*a.h/1000,clean)
    end
    changed(card)
    S.RefreshHUD()
    S.SetFooter(T("CONTENT_SAVED"))
    return count+1
end

-- R4-230 (owner 21.12.2026: "jede Funktion auch manuell nachbaubar"): what a button does and how any button looks,
-- all from menus. Targets are the controls of this element and of the workspace.
local function controlsFound(card,p)
    local K=ns.WorkspaceControls
    local found={}
    for _,c in ipairs(card.def.canvas and card.def.canvas.items or {}) do if c.type=="control" then found[c.var]=c end end
    for _,c in ipairs(K.list(S.activeWorkspace and S.activeWorkspace() or nil)) do found[c.var]=found[c.var] or c end
    local names={}
    for name in pairs(found) do if name~=p.var then names[#names+1]=name end end
    table.sort(names)
    return names,found
end
local function titleOf(c,name) return c and c.label and c.label~="" and c.label or name end
function S.ActionText(a,found)
    local function t(name) return titleOf(found and found[name],name) end
    if a.set~=nil then
        local v=a.value
        local c=found and found[a.set]
        if c and c.control=="cycle" then for _,o in ipairs(c.options) do if o.value==v then v=o.label end end end
        if v==nil then v=T("ACT_ALL") end
        if v==true then return T("ACT_on",t(a.set)) elseif v==false then return T("ACT_off",t(a.set)) end
        return T("ACT_set",t(a.set),tostring(v))
    end
    if a.add then return T("ACT_add",t(a.add),(a.by>0 and "+" or "")..tostring(a.by)) end
    if a.toggle then return T("ACT_toggle",t(a.toggle)) end
    if a.next then return T(a.by<0 and "ACT_prev" or "ACT_next",t(a.next)) end
    if a.reset then return T((found and found[a.reset] and found[a.reset].control=="now") and "ACT_now" or "ACT_reset",t(a.reset)) end
    if a.watch then return T("ACT_watch_"..a["do"],t(a.watch)) end
    if a.fold then return T("ACT_fold_"..a.fold) end
    local function listed(v) return type(v)=="table" and T("ACT_LIST_FROM",t(v.var)) or v end
    if a.record then return T("ACT_record",listed(a.record),(function(about) return type(about)=="table" and t(about.var) or tostring(about or "") end)(a.item or a.spell or a.text))..(a.value and T("ACT_record_kept") or "")..(a.goal and T("ACT_record_goal",type(a.goal)=="table" and t(a.goal.var) or tostring(a.goal)) or "") end
    if a.forget then
        local about=a.item or a.spell or a.text
        if about==nil then return T(a.done and "ACT_forget_done" or "ACT_forget_all",listed(a.forget)) end
        return T("ACT_forget",listed(a.forget),type(about)=="table" and t(about.var) or tostring(about or ""))
    end
    if a.entry then return a["do"]=="update" and T("ACT_entry_text",t(a.entry)) or T("ACT_entry_"..a["do"],t(a.entry)) end
    return "?"
end
-- the list of actions under p[key] ("actions" of a button, "onStop" of a stopwatch) with order, delete and add
local function actionListEntries(card,p,apply,key,noWatch)
    local K=ns.WorkspaceControls
    local function try(change) if not apply(change) then S.SetFooter(T("CTRL_BAD")) end end
    local function numeric(v) return tonumber((tostring(v):gsub(",","."))) end
    -- a slot may use what was just dropped into it
    local names,found=controlsFound(card,key~="onDrop" and p or {})
    local actions=p[key] or {}
    local list={}
    for i,a in ipairs(actions) do
        local one={}
        if i>1 then one[#one+1]={T("BTN_UP"),function() try(function(piece) local l=piece[key]; l[i],l[i-1]=l[i-1],l[i] end) end} end
        if i<#actions then one[#one+1]={T("BTN_DOWN"),function() try(function(piece) local l=piece[key]; l[i],l[i+1]=l[i+1],l[i] end) end} end
        if #actions>1 or key~="actions" then one[#one+1]={T("BTN_DELETE"),function() try(function(piece) table.remove(piece[key],i); if #piece[key]==0 and key~="actions" then piece[key]=nil end end) end} end
        list[#list+1]={i..". "..S.ActionText(a,found),sub=one}
    end
    -- the choices to add, grouped by target
    local function push(piece,action) piece[key]=piece[key] or {}; piece[key][#piece[key]+1]=action end
    local function add(action) return function() try(function(piece) push(piece,action) end) end end
    local function addAsk(label,make,max)
        return {label,function()
            ask("OMNIVIEW_CANVAS_TEXT",label,"",function(new) if new and new~="" then local a=make(new); if a then try(function(piece) push(piece,a) end) end end end,max or 100)
        end}
    end
    local adds={}
    for _,name in ipairs(names) do
        local c,title=found[name],titleOf(found[name],name)
        local sub={}
        if c.control=="switch" then
            sub={{T("ACT_toggle",title),add({toggle=name})},{T("ACT_on",title),add({set=name,value=true})},{T("ACT_off",title),add({set=name,value=false})}}
        elseif c.control=="number" then
            local step=c.step or 1
            sub={{T("ACT_add",title,"+"..step),add({add=name,by=step})},{T("ACT_add",title,"-"..step),add({add=name,by=-step})},
                addAsk(T("ACT_add_free",title),function(v) local n=numeric(v); return n and {add=name,by=n} end,12),
                addAsk(T("ACT_set_free",title),function(v) local n=numeric(v); return n and {set=name,value=n} end,12)}
        elseif c.control=="cycle" then
            sub={{T("ACT_next",title),add({next=name,by=1})},{T("ACT_prev",title),add({next=name,by=-1})}}
            for _,o in ipairs(c.options) do sub[#sub+1]={T("ACT_set",title,o.label),add({set=name,value=o.value})} end
        elseif c.control=="time" then
            sub={{T("ACT_time_start",title),add({set=name,value=0})},{T("ACT_time_end",title),add({set=name,value=1000})}}
        elseif c.control=="text" then
            sub={addAsk(T("ACT_set_free",title),function(v) return {set=name,value=v} end)}
        elseif c.control=="stopwatch" and not noWatch then
            for _,d in ipairs({"toggle","start","pause","resume","stop","restart"}) do sub[#sub+1]={T("ACT_watch_"..d,title),add({watch=name,["do"]=d})} end
        elseif c.control=="select" then
            -- R4-239: the row before or after the chosen one in the list that sets it
            sub={{T("ACT_next",title),add({next=name,by=1})},{T("ACT_prev",title),add({next=name,by=-1})}}
            -- R4-230 Block 39: the own entry chosen in this select control
            for _,d in ipairs({"toggle","done","undone","delete"}) do sub[#sub+1]={T("ACT_entry_"..d,title),add({entry=name,["do"]=d})} end
            sub[#sub+1]=addAsk(T("ACT_entry_text",title),function(v) return {entry=name,["do"]="update",text=v} end,200)
        end
        if c.control=="now" then sub[#sub+1]={T("ACT_now",title),add({reset=name})}
        elseif c.control~="stopwatch" and c.control~="button" and c.control~="fold" then sub[#sub+1]={T("ACT_reset",title),add({reset=name})} end
        if #sub>0 then adds[#adds+1]={title,sub=sub} end
    end
    -- R4-230 Block 39: a new own entry in a list, with a text and a value kept from this moment
    adds[#adds+1]={T("ACT_RECORD"),sub=(function()
        local lists,seen={},{}
        for _,r in ipairs(ns.WorkspaceProvider.records("own_entries") or {}) do
            if not seen[r.list] then seen[r.list]=true; lists[#lists+1]=r.list end
        end
        for _,a in ipairs(p[key] or {}) do if type(a.record)=="string" and not seen[a.record] then seen[a.record]=true; lists[#lists+1]=a.record end end
        table.sort(lists)
        local out={}
        local function forList(list)
            local texts={}
            for _,name in ipairs(names) do
                if found[name].control=="text" then texts[#texts+1]={T("ACT_RECORD_FROM",titleOf(found[name],name)),add({record=list,text={var=name}})} end
            end
            -- R4-238: the item or ability a row click chose; one entry per thing, with the number of a number control
            for _,name in ipairs(names) do
                local unit=found[name].control=="select" and found[name].unit
                if unit=="item" or unit=="spell" then
                    local title=titleOf(found[name],name)
                    texts[#texts+1]={T("ACT_ABOUT_"..unit,title),add({record=list,[unit]={var=name},replace=true})}
                    for _,other in ipairs(names) do
                        if found[other].control=="number" then
                            texts[#texts+1]={T("ACT_ABOUT_"..unit,title).." + "..titleOf(found[other],other),add({record=list,[unit]={var=name},value={var=other},replace=true})}
                            -- R4-281: an item with a goal: how many are there, ticked once there are enough
                            if unit=="item" then texts[#texts+1]={T("ACT_RECORD_STOCK",T("ACT_ABOUT_item",title),titleOf(found[other],other)),add({record=list,item={var=name},goal={var=other},replace=true})} end
                        end
                    end
                    texts[#texts+1]={T("ACT_ABOUT_out_"..unit,title),add({forget=list,[unit]={var=name}})}
                end
            end
            texts[#texts+1]=addAsk(T("ACT_RECORD_TEXT"),function(v) return {record=list,text=v} end,200)
            -- a value kept as it is now: any metric of the creator, bound to a stopwatch run when there is one
            texts[#texts+1]={T("ACT_RECORD_VALUE"),function()
                popup(card,metricChoices(nil,function(formula,title)
                    for _,name in ipairs(names) do
                        if found[name].control=="stopwatch" then
                            formula=ns.WorkspaceSpec.copy(formula)
                            ns.WorkspaceControls.linkRun({formula=formula},name,false)
                            break
                        end
                    end
                    try(function(piece) push(piece,{record=list,text=title,value=formula}) end)
                end),true)
            end}
            -- R4-230b: a goal that counts by itself from the click on
            texts[#texts+1]={T("ACT_RECORD_GOAL"),function()
                popup(card,metricChoices(nil,function(formula,title)
                    ask("OMNIVIEW_CANVAS_TEXT",T("ACT_GOAL_ASK",title),"",function(v)
                        local n=v and numeric(v)
                        if n then try(function(piece) push(piece,{record=list,text=title,goal=n,count=formula}) end) end
                    end,15)
                end),true)
            end}
            -- R4-272: empties the list, after a question
            if key=="actions" then
                local title=type(list)=="table" and T("ACT_LIST_FROM",titleOf(found[list.var],list.var)) or list
                texts[#texts+1]={T("ACT_forget_done",title),add({forget=list,done=true})}
                texts[#texts+1]={T("ACT_forget_all",title),add({forget=list})}
            end
            return texts
        end
        for _,list in ipairs(lists) do out[#out+1]={list,sub=forList(list)} end
        -- R4-274: the list a choice stands at, so one button writes into several lists
        for _,name in ipairs(names) do
            local c=found[name].control
            if c=="cycle" or c=="text" or c=="select" and found[name].display~="slot" then out[#out+1]={T("ACT_LIST_FROM",titleOf(found[name],name)),sub=forList({var=name})} end
        end
        out[#out+1]={T("ACT_RECORD_NEW"),function()
            ask("OMNIVIEW_CANVAS_TEXT",T("ACT_RECORD_NEW"),"",function(list)
                if list and list~="" then try(function(piece) push(piece,{record=list:sub(1,40),text=""}) end) end
            end,40)
        end}
        return out
    end)()}
    if card.def.canvas and card.def.canvas.collapse then
        adds[#adds+1]={T("ACT_fold_toggle"),add({fold="toggle"})}
        adds[#adds+1]={T("ACT_fold_open"),add({fold="open"})}
        adds[#adds+1]={T("ACT_fold_close"),add({fold="close"})}
    end
    if #actions<K.MAX_ACTIONS then list[#list+1]={T("BTN_ACTION_ADD"),sub=adds}
    else list[#list+1]={T("BTN_MAX",K.MAX_ACTIONS),nil,false} end
    return list,names,found
end
S.ActionListEntries=actionListEntries
local function buttonEntries(card,p,apply,entries)
    local function try(change) if not apply(change) then S.SetFooter(T("CTRL_BAD")) end end
    local list,names,found=actionListEntries(card,p,apply,"actions")
    entries[#entries+1]={T("BTN_ACTIONS"),sub=list}
    entries[#entries+1]={T("BTN_CONFIRM"),function()
        ask("OMNIVIEW_CANVAS_TEXT",T("BTN_CONFIRM_HINT"),p.confirm or "",function(new)
            if new then try(function(piece) piece.confirm=new~="" and new or nil end) end
        end,80)
    end}
    -- conditions: the same choices as "show only when", plus a running stopwatch
    local function conditions(key,none)
        local function set(c) return function() try(function(piece) piece[key]=c end) end end
        local out={{(p[key] and "   " or "» ")..T(none),set(nil)}}
        for _,name in ipairs(names) do
            local c,title=found[name],titleOf(found[name],name)
            if c.control=="switch" or c.control=="text" or c.control=="now" then
                out[#out+1]={T("CTRL_ON",title),set({variable=name})}
                out[#out+1]={T("CTRL_OFF",title),set({["not"]={variable=name}})}
            elseif c.control=="cycle" then
                for _,o in ipairs(c.options) do
                    out[#out+1]={T("CTRL_IS",title,o.label),set(o.value~=nil and {variable=name,equals=o.value} or {["not"]={variable=name}})}
                end
            end
        end
        out[#out+1]={T("BTN_TIMER"),set({timer=true})}
        return out
    end
    entries[#entries+1]={T("BTN_ACTIVE"),sub=conditions("active","BTN_ALWAYS_PLAIN")}
    entries[#entries+1]={T("BTN_ENABLED"),sub=conditions("enabled","BTN_ALWAYS_ON")}
end
-- the look of a button: one style table (piece "style" or canvas "buttons")
function S.ButtonLookEntries(style,set)
    local K=ns.WorkspaceControls
    style=style or {}
    local function put(key,value,state)
        return function()
            set(function(st)
                local into=st
                if state then st[state]=st[state] or {}; into=st[state] end
                into[key]=value
                if state and next(st[state])==nil then st[state]=nil end
            end)
        end
    end
    local function mark(on,label) return (on and "» " or "   ")..label end
    local list={}
    local shapes={}
    for _,v in ipairs({"round","rect","pill","circle","none"}) do shapes[#shapes+1]={mark(style.shape==v,T("BLOOK_shape_"..v)),put("shape",v)} end
    list[#list+1]={T("BLOOK_SHAPE"),sub=shapes}
    local function colours(state,s)
        local out={}
        for _,k in ipairs({{"BLOOK_FILL","fill"},{"BLOOK_BORDER","border"},{"BLOOK_TEXT","text"}}) do
            out[#out+1]={T(k[1]),sub=colourChoices(s[k[2]],function(hex) put(k[2],hex,state)() end)}
        end
        return out
    end
    for _,e in ipairs(colours(nil,style)) do list[#list+1]=e end
    local function icons(state,s)
        local out={{mark(not s.icon,T("BLOOK_NO_ICON")),put("icon",nil,state)}}
        for _,n in ipairs(K.ICONS) do out[#out+1]={mark(s.icon==n,T("BICON_"..n)),put("icon",n,state)} end
        out[#out+1]={T("ICON_SYMBOL"),sub=S.IconEntries(s.icon,function(id) put("icon",id,state)() end)}
        return out
    end
    list[#list+1]={T("BLOOK_ICON"),sub=icons(nil,style)}
    local shows={}
    for _,v in ipairs({"text","icon","both"}) do shows[#shows+1]={mark(style.show==v,T("BLOOK_show_"..v)),put("show",v)} end
    list[#list+1]={T("BLOOK_SHOW"),sub=shows}
    local fonts={}
    for _,v in ipairs(K.FONT_ORDER) do fonts[#fonts+1]={mark(style.font==v,T("BLOOK_font_"..v)),put("font",v)} end
    fonts[#fonts+1]={mark(style.outline,T("BLOOK_OUTLINE")),put("outline",not style.outline or nil)}
    list[#list+1]={T("BLOOK_FONT"),sub=fonts}
    local function numbers(label,key,values)
        local out={}
        for _,v in ipairs(values) do out[#out+1]={mark(style[key]==v,tostring(v)),put(key,v)} end
        return {T(label),sub=out}
    end
    list[#list+1]=numbers("BLOOK_SIZE","size",{8,10,11,12,13,14,16,18,20,24,28,32,40,48})
    list[#list+1]=numbers("BLOOK_BW","borderWidth",{0,1,2,3,4,6})
    list[#list+1]=numbers("BLOOK_RADIUS","radius",{0,2,3,4,6,8,12,16,24})
    for _,state in ipairs(K.LOOKS) do
        local s=style[state] or {}
        local sub=colours(state,s)
        sub[#sub+1]={T("BLOOK_ICON"),sub=icons(state,s)}
        list[#list+1]={T("BLOOK_STATE_"..state),sub=sub}
    end
    list[#list+1]={T("BLOOK_RESET"),function() set(function(st) for k in pairs(st) do st[k]=nil end end) end}
    return list
end
local function lookAndDisplay(card,p,apply,entries)
    local K=ns.WorkspaceControls
    local function try(change) if not apply(change) then S.SetFooter(T("CTRL_BAD")) end end
    local kinds=K.DISPLAYS[p.control]
    if kinds then
        local order={switch={"check","button"},cycle={"button","tabs"},stopwatch={"text","icons"},select={"line","slot"}}
        local list={}
        local current=p.display or order[p.control][1]
        for _,d in ipairs(order[p.control]) do
            list[#list+1]={(current==d and "» " or "   ")..T("DISPLAY_"..p.control.."_"..d),function()
                try(function(piece)
                    piece.display=d~=order[p.control][1] and d or nil
                    if d=="slot" and piece.unit~="spell" then piece.unit="item" end
                    if d=="line" then piece.onDrop=nil end
                end)
            end}
        end
        entries[#entries+1]={T("DISPLAY"),sub=list}
    end
    entries[#entries+1]={T("BLOOK"),sub=S.ButtonLookEntries(p.style,function(change)
        try(function(piece)
            piece.style=piece.style or {}
            change(piece.style)
            if next(piece.style)==nil then piece.style=nil end
        end)
    end)}
end
-- R4-35: the settings of a control and the condition any piece can be tied to
local function controlActions(card,p,apply,entries)
    local K=ns.WorkspaceControls
    local function try(change) if not apply(change) then S.SetFooter(T("CTRL_BAD")) end end
    local function edit(label,value,max,set)
        return {label,function()
            ask("OMNIVIEW_CANVAS_TEXT",label,value or "",function(new) if new then try(function(piece) set(piece,new) end) end end,max)
        end}
    end
    local function numeric(v) return tonumber((tostring(v):gsub(",","."))) end
    entries[#entries+1]=edit(T("CTRL_LABEL"),p.label,40,function(piece,v) piece.label=v end)
    entries[#entries+1]=edit(T("CTRL_NAME"),p.var,32,function(piece,v) piece.var=v end)
    -- R4-230 Block 39: what happens right after Stop (keep the run value, count up, reset …)
    if p.control=="stopwatch" then
        entries[#entries+1]={T("WATCH_ONSTOP"),sub=(actionListEntries(card,p,apply,"onStop",true))}
        -- R4-279: count down instead of up
        local function minutes(sec) return T("COUNTDOWN_MIN",(tostring(math.floor(sec/6+0.5)/10):gsub("%.0$",""))) end
        local function count(sec) try(function(piece) piece.countdown=sec; if not sec then piece.colors=nil; piece["repeat"]=nil end end) end
        local list={{T("COUNTDOWN_OFF"),function() count(nil) end}}
        for _,m in ipairs({5,10,15,30,45,60}) do list[#list+1]={minutes(m*60),function() count(m*60) end} end
        list[#list+1]={T("COUNTDOWN_OWN"),function()
            ask("OMNIVIEW_CANVAS_TEXT",T("COUNTDOWN_ASK"),"",function(v)
                local n=v and numeric(v)
                if n and n*60>=5 and n<=1440 then count(math.floor(n*60+0.5)) elseif v and v~="" then S.SetFooter(T("CTRL_BAD")) end
            end,10)
        end}
        entries[#entries+1]={T("COUNTDOWN",p.countdown and minutes(p.countdown) or T("COUNTDOWN_OFF")),sub=list,tip=T("TIP_COUNTDOWN")}
        if p.countdown then entries[#entries+1]={T(p["repeat"] and "COUNTDOWN_ONCE" or "COUNTDOWN_AGAIN"),function() try(function(piece) piece["repeat"]=not piece["repeat"] or nil end) end} end
        if p.countdown then entries[#entries+1]=S.WarnColours(p.colors,function(change) try(change) end) end
    end
    if p.control=="select" and p.display=="slot" then
        entries[#entries+1]={T("SLOT_ONDROP"),sub=(actionListEntries(card,p,apply,"onDrop",true))}
        local function fill(value)
            K.set(S.activeWorkspace and S.activeWorkspace() or nil,p,value); changed(card)
        end
        entries[#entries+1]={T("SLOT_NUMBER"),function()
            ask("OMNIVIEW_CANVAS_TEXT",T("ICON_ASK"),"",function(v)
                -- a link works as well as the bare number
                local n=v and tonumber(v:match("item:(%d+)") or v:match("spell:(%d+)") or v)
                if n and n>0 then fill(math.floor(n)) elseif v and v~="" then S.SetFooter(T("CTRL_BAD")) end
            end,200)
        end}
        entries[#entries+1]={T("SLOT_CLEAR"),function() fill(nil) end}
    end
    if p.control=="now" then
        entries[#entries+1]={T("BTN_CONFIRM"),function()
            ask("OMNIVIEW_CANVAS_TEXT",T("BTN_CONFIRM_HINT"),p.confirm or "",function(new)
                if new then try(function(piece) piece.confirm=new~="" and new or nil end) end
            end,80)
        end}
        entries[#entries+1]={T("CTRL_RESET"),function()
            local clean=ns.WorkspaceSpec.linkReset(cardItem(card),p.var)
            if clean then card.def=clean; changed(card); S.RefreshHUD() end
            S.SetFooter(T(clean and "CTRL_RESET_DONE" or "CTRL_RESET_NONE"))
        end,tip=T("TIP_CTRL_RESET")}
        local periods={}
        for _,v in ipairs({"all","session","today","week","month"}) do
            periods[#periods+1]={ns.WorkspaceSpec.rangeText({last=v},lang()),function() try(function(piece) piece.value=v~="all" and v or nil end) end}
        end
        entries[#entries+1]={T("NOW_BEFORE",ns.WorkspaceSpec.rangeText({last=p.value or "all"},lang())),sub=periods}
    end
    if (p.control=="cycle" or p.control=="switch") and rawget(card,"def") and card.def.canvas then
        local on=type(card.def.scope)=="table" and card.def.scope.var==p.var
        entries[#entries+1]={(on and "» " or "")..T("CTRL_SCOPE"),function()
            local clean=ns.WorkspaceSpec.editScope(cardItem(card),not on and p.var or nil)
            if clean then card.def=clean; changed(card); S.RefreshHUD() end
        end,tip=T("TIP_CTRL_SCOPE")}
    end
    if p.control=="cycle" then
        local list={}
        for i,o in ipairs(p.options) do
            local function set(value) return function() try(function(piece) piece.options[i].value=value; piece.value=piece.options[1].value end) end end
            local values={{T("CTRL_NO_VALUE"),set(nil)}}
            for _,v in ipairs(ns.WorkspaceSimple.VALUATIONS) do values[#values+1]={ns.WorkspaceSimple.name(v,lang()),set(v.id)} end
            local periods={}
            for _,v in ipairs({"session","today","yesterday","week","lastweek","month","lastmonth","reset","weekreset","all"}) do
                periods[#periods+1]={ns.WorkspaceSpec.rangeText({last=v},lang()),set(v)}
            end
            local days={}
            for _,v in ipairs(ns.WorkspaceQuery.DAYS) do days[#days+1]={ns.WorkspaceSpec.rangeText({last=v},lang()),set(v)} end
            periods[#periods+1]={T("CTRL_OPTION_DAY"),sub=days}
            values[#values+1]={T("CTRL_OPTION_PERIOD"),sub=periods}
            values[#values+1]=edit(T("CTRL_OPTION_FREE"),o.value~=nil and tostring(o.value) or "",100,function(piece,v)
                piece.options[i].value=numeric(v) or v; piece.value=piece.options[1].value
            end)
            local one={edit(T("CTRL_LABEL"),o.label,40,function(piece,v) piece.options[i].label=v end),
                {T("CTRL_OPTION_VALUE",o.value==nil and T("CTRL_NO_VALUE") or tostring(o.value)),sub=values}}
            if #p.options>2 then
                one[3]={T("CTRL_OPTION_DELETE"),function() try(function(piece) table.remove(piece.options,i); piece.value=piece.options[1].value end) end}
            end
            list[i]={i..". "..o.label,sub=one}
        end
        if #p.options<K.MAX_OPTIONS then
            list[#list+1]={T("CTRL_OPTION_ADD"),function()
                try(function(piece) local n=#piece.options+1; piece.options[n]={label=T("CTRL_OPTION_NEW",n),value="option"..n} end)
            end}
        end
        entries[#entries+1]={T("CTRL_OPTIONS"),sub=list}
    elseif p.control=="number" then
        for _,v in ipairs({{"CTRL_START","value"},{"CTRL_MIN","min"},{"CTRL_MAX","max"},{"CTRL_STEP","step"}}) do
            local key=v[2]
            entries[#entries+1]=edit(T(v[1]),p[key] and tostring(p[key]) or "",12,function(piece,new) piece[key]=numeric(new) end)
        end
    elseif p.control=="button" then
        buttonEntries(card,p,apply,entries)
    elseif p.control=="time" then
        -- R4-230a: which period it covers, how much of it counts, how fast it plays
        local function pick(key,choices)
            local list={}
            for _,c in ipairs(choices) do
                local on=ns.WorkspaceSpec.encode({v=p[key]})==ns.WorkspaceSpec.encode({v=c[2]})
                list[#list+1]={(on and "» " or "   ")..c[1],function() try(function(piece) piece[key]=c[2] end) end}
            end
            return list
        end
        local function hours(n) return n*3600 end
        entries[#entries+1]={T("TIME_RANGE"),sub=pick("range",{{S.RangeLabel({last="session"}),nil},{S.RangeLabel({last="today"}),{last="today"}},
            {S.RangeLabel({hours=24}),{hours=24}},{S.RangeLabel({days=7}),{days=7}},{S.RangeLabel({days=30}),{days=30}},{S.RangeLabel({last="all"}),{last="all"}}})}
        entries[#entries+1]={T("TIME_WINDOW"),sub=pick("window",{{T("TIME_WINDOW_all"),nil},{S.RangeLabel({minutes=5}),300},{S.RangeLabel({minutes=15}),900},
            {S.RangeLabel({hours=1}),hours(1)},{S.RangeLabel({hours=6}),hours(6)},{S.RangeLabel({hours=24}),hours(24)}})}
        entries[#entries+1]={T("TIME_SPEED"),sub=pick("speed",{{T("TIME_SECONDS",10),10},{T("TIME_SECONDS",30),nil},{T("TIME_SECONDS",60),60},{T("TIME_SECONDS",120),120}})}
    elseif p.control=="select" then
        local function mark(on,label) return (on and "» " or "   ")..label end
        entries[#entries+1]={T("SEL_EMPTY"),sub={
            {mark(p.empty~="none",T("SEL_EMPTY_all")),function() try(function(piece) piece.empty=nil end) end},
            {mark(p.empty=="none",T("SEL_EMPTY_none")),function() try(function(piece) piece.empty="none" end) end}}}
        local units={{mark(not p.unit,T("SEL_UNIT_plain")),function() try(function(piece) piece.unit=nil end) end}}
        if p.display=="slot" then units={} end
        for _,u in ipairs(p.display=="slot" and {"item","spell"} or {"item","map","npc","quest","spell","datetime","time","copper","seconds"}) do
            if ns.WorkspaceSpec.UNITS[u] then units[#units+1]={mark(p.unit==u,T("SEL_U_"..u)),function() try(function(piece) piece.unit=u end) end} end
        end
        entries[#entries+1]={T("SEL_UNIT"),sub=units}
        local spans={{mark(not p.span,T("SEL_SPAN_none")),function() try(function(piece) piece.span=nil end) end}}
        for _,sp in ipairs({{"intervals","id"},{"dungeon_visits","start"},{"combat_intervals","start"}}) do
            local src=ns.WorkspaceProvider.sources[sp[1]]
            if src then
                local on=p.span and p.span.source==sp[1]
                spans[#spans+1]={mark(on,src.label and src.label[lang()=="de" and 1 or 2] or sp[1]),function()
                    try(function(piece) piece.span={source=sp[1],field=sp[2]} end)
                end}
            end
        end
        entries[#entries+1]={T("SEL_SPAN"),sub=spans}
        if p.display~="slot" then
            local P=ns.WorkspaceProvider
            local lists={{mark(not p.query,T("SEL_LIST_none")),function() try(function(piece) piece.query=nil end) end}}
            for _,l in ipairs({{"zones","zone"},{"kills","npc"},{"loot","item"},{"money","actor"},{"dungeon_visits","instanceName"},{"quests","quest"},{"own_entries","list"}}) do
                local src=P.sources[l[1]]
                if src and src.fields[l[2]] then
                    local on=p.query and p.query.source==l[1] and p.query.group==l[2]
                    lists[#lists+1]={mark(on,P.fieldLabel(l[2],lang(),l[1])..": "..(src.label and src.label[lang()=="de" and 1 or 2] or l[1])),function()
                        try(function(piece) piece.query={source=l[1],range={last="all"},group=l[2],measure={agg="count"}}; piece.span=nil end)
                    end}
                end
            end
            entries[#entries+1]={T("SEL_LIST"),sub=lists}
        end
    end
    lookAndDisplay(card,p,apply,entries)
end
-- R4-238: "Colour by value": one entry per rule and one to add a rule. set(change) changes the piece or column.
local WARN_OPS={"lt","le","ge","gt","eq","ne"}
function S.WarnColours(colors,set,own)
    local list={}
    for i,c in ipairs(colors or {}) do
        local to=type(c.to)=="table" and (c.to.var or "…") or tostring(c.to)
        local one=colourChoices(c.color,function(hex) if hex then set(function(o) o.colors[i].color=hex end) end end)
        table.remove(one,1)
        table.insert(one,1,{T("WARN_COLOR_OFF"),function() set(function(o) table.remove(o.colors,i); if #o.colors==0 then o.colors=nil end end) end})
        list[#list+1]={ns.Theme.Swatch(c.color,10,10).." "..T("WARN_"..c.op).." "..to,sub=one}
    end
    if #list<ns.WorkspaceCanvas.MAX_COLORS then
        local ops={}
        for _,op in ipairs(WARN_OPS) do
            ops[#ops+1]={T("WARN_"..op).." …",function()
                ask("OMNIVIEW_CANVAS_TEXT",T("WARN_COLOR_ASK"),"",function(v)
                    local n=v and tonumber((v:gsub(",",".")))
                    if n then set(function(o) o.colors=o.colors or {}; o.colors[#o.colors+1]={op=op,to=n,color="#ff6b5e"} end) end
                end,15)
            end}
        end
        list[#list+1]={T("WARN_COLOR_ADD"),sub=ops}
        -- R4-309: compared with a value of the same row, e.g. green once the maximum is reached
        local rows={}
        for _,op in ipairs(own and WARN_OPS or {}) do
            local values=own(function(formula) set(function(o) o.colors=o.colors or {}; o.colors[#o.colors+1]={op=op,to=formula,color="#ff6b5e"} end) end)
            if #values>0 then rows[#rows+1]={T("WARN_"..op).." …",sub=values} end
        end
        if #rows>0 then list[#list+1]={T("WARN_COLOR_ROW"),sub=rows} end
    end
    return {T("WARN_COLORS"),sub=list}
end
-- R4-239: typeface, display form, picture and lines of one building block, the same words as in its JSON
function S.PieceLookEntries(p,apply)
    local K,list=ns.WorkspaceControls,{}
    local function try(change) if not apply(change) then S.SetFooter(T("CTRL_BAD")) end end
    local function mark(on,text) return (on and "» " or "   ")..text end
    local function askNumber(label,value,set)
        ask("OMNIVIEW_CANVAS_TEXT",label,value and tostring(value) or "",function(v)
            local n=v and tonumber((v:gsub(",",".")))
            if n and n>0 then set(n) elseif v and v~="" then S.SetFooter(T("CTRL_BAD")) end
        end,15)
    end
    if p.type=="icon" then
        local symbols=S.IconEntries(p.symbol,function(name) try(function(x) x.symbol,x.item,x.spell=name,nil,nil end) end)
        list[#list+1]={T("ICON_SYMBOL"),sub=symbols}
        for _,k in ipairs({{"ICON_ITEM","item"},{"ICON_SPELL","spell"}}) do
            list[#list+1]={mark(p[k[2]]~=nil,T(k[1])),function()
                askNumber(T("ICON_ASK"),type(p[k[2]])=="number" and p[k[2]] or nil,function(n) try(function(x) x.symbol,x.item,x.spell=nil,nil,nil; x[k[2]]=math.floor(n) end) end)
            end}
        end
        list[#list+1]={mark(p.round,T("ICON_ROUND")),function() try(function(x) x.round=not p.round or nil end) end}
        return list
    end
    if p.type~="shape" and p.type~="model" and p.type~="control" and p.type~="map" then
        local fonts={{mark(not p.font,T("LOOK_FONT_same")),function() try(function(x) x.font=nil end) end}}
        for _,name in ipairs(K.FONT_ORDER) do fonts[#fonts+1]={mark(p.font==name,T("BLOOK_font_"..name)),function() try(function(x) x.font=name end) end} end
        fonts[#fonts+1]={mark(p.outline,T("BLOOK_OUTLINE")),function() try(function(x) x.outline=not p.outline or nil end) end}
        list[#list+1]={T("LOOK_FONT"),sub=fonts}
    end
    local gauge=p.type=="value" or p.type=="live" and ns.WorkspaceLive.GAME[p.show]~=nil
    if gauge or p.type=="stack" then
        local forms={}
        local now=p.look or (p.type=="stack" or p.barMax~=nil) and "bar" or "none"
        local function plain(x) x.look,x.thick,x.track,x.cells,x.number=nil,nil,nil,nil,nil end
        for _,name in ipairs(p.type=="stack" and {"bar","ring"} or {"none","bar","column","ring","arc","cells"}) do
            forms[#forms+1]={mark(now==name,T("LOOK_"..name)),function()
                if name=="none" then try(function(x) plain(x); x.barMax=nil end); return end
                local function set(goal) try(function(x)
                    local track=x.track
                    if name~=now then plain(x) end
                    if goal then x.barMax=goal end
                    x.look=(name~="bar" or p.type=="live" or track) and name or nil
                    if x.look then x.track=track end
                end) end
                if p.type=="value" and p.barMax==nil then askNumber(T("LOOK_GOAL_ASK"),nil,set) else set() end
            end}
        end
        list[#list+1]={T("LOOK_KIND"),sub=forms}
        if gauge and now~="none" then
            list[#list+1]={T("LOOK_GOAL"),function() askNumber(T("LOOK_GOAL_ASK"),type(p.barMax)=="number" and p.barMax or nil,function(n) try(function(x) x.barMax=n end) end) end}
            list[#list+1]={mark(p.number~=false,T("LOOK_NUMBER")),function() try(function(x) if p.number==false then x.number=nil else x.number=false end end) end}
        end
        if p.look=="ring" or p.look=="arc" then list[#list+1]={mark(p.thick,T("LOOK_THICK")),function() try(function(x) x.thick=not p.thick or nil end) end} end
        if gauge and now~="none" then list[#list+1]={T("LOOK_TRACK"),sub=colourChoices(p.track,function(hex) try(function(x) x.track=hex; x.look=x.look or hex and "bar" or nil end) end)} end
        if p.look=="cells" then
            local counts={}
            for _,n in ipairs({5,8,10,12,16,20,28,40,60,100}) do counts[#counts+1]={mark(p.cells==n,tostring(n)),function() try(function(x) x.cells=n end) end} end
            list[#list+1]={T("LOOK_CELLS"),sub=counts}
        end
    end
    if p.type=="table" then list[#list+1]={mark(p.lines~=false,T("LOOK_LINES")),function() try(function(x) if p.lines==false then x.lines=nil else x.lines=false end end) end} end
    return list
end
local function visibleEntries(card,p,apply)
    local K=ns.WorkspaceControls
    local function set(condition) return function() apply(function(piece) piece.visible=condition end) end end
    local list={{(p.visible and "   " or "» ")..T("CTRL_ALWAYS"),set(nil)}}
    local found={}
    for _,c in ipairs(card.def.canvas and card.def.canvas.items or {}) do if c.type=="control" then found[c.var]=c end end
    for _,c in ipairs(K.list(S.activeWorkspace and S.activeWorkspace() or nil)) do found[c.var]=found[c.var] or c end
    local names={}
    for name,c in pairs(found) do if name~=p.var then names[#names+1]=name end end
    table.sort(names)
    for _,name in ipairs(names) do
        local c=found[name]
        local title=c.label and c.label~="" and c.label or name
        if c.control=="switch" or c.control=="text" or c.control=="now" then
            list[#list+1]={T("CTRL_ON",title),set({variable=name})}
            list[#list+1]={T("CTRL_OFF",title),set({["not"]={variable=name}})}
        elseif c.control=="cycle" then
            for _,o in ipairs(c.options) do
                list[#list+1]={T("CTRL_IS",title,o.label),set(o.value~=nil and {variable=name,equals=o.value} or {["not"]={variable=name}})}
            end
        end
    end
    if #list==1 then list[2]={T("CTRL_NONE"),nil,false} end
    return list
end
S.VisibleEntries=visibleEntries
-- R4-64: many lines at once (tasks, table rows); save returns true when the text was accepted
function S.OpenTextDialog(title,hint,value,save)
    local Theme=ns.Theme
    local d=S.textDialog
    if not d then
        d=S.Dialog(title,560,420)
        d.hint=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        d.hint:SetPoint("TOPLEFT",14,-40); d.hint:SetPoint("RIGHT",-14,0); d.hint:SetJustifyH("LEFT"); d.hint:SetWordWrap(true)
        local box=CreateFrame("Frame",nil,d,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(box,"dark","border")
        box:SetPoint("TOPLEFT",14,-76); box:SetPoint("BOTTOMRIGHT",-14,46)
        local scroll=CreateFrame("ScrollFrame",nil,box,"UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT",6,-6); scroll:SetPoint("BOTTOMRIGHT",-26,6)
        local edit=CreateFrame("EditBox",nil,scroll)
        edit:SetMultiLine(true); edit:SetAutoFocus(false); edit:SetFontObject("GameFontHighlight"); edit:SetWidth(490)
        edit:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        scroll:SetScrollChild(edit)
        box:EnableMouse(true); box:SetScript("OnMouseDown",function() edit:SetFocus() end)
        d.edit=edit
        d.save=Theme.CreateButton(d,T("SAVE"),110,24,"primary",function()
            if d.apply and d.apply(d.edit:GetText() or "") then d:Hide() end
        end)
        d.save:SetPoint("BOTTOMRIGHT",-14,12)
        S.textDialog=d
    end
    d.titleText:SetText(title)
    d.hint:SetText(hint); d.apply=save
    d.edit:SetText(value or ""); d:Show(); d.edit:SetFocus()
    return d
end
-- cells of one line: tab first (Excel), else semicolon
local function cellsOf(line)
    local out,mark={},line:find("\t",1,true) and "\t" or ";"
    for cell in (line..mark):gmatch("(.-)"..mark) do out[#out+1]=cell:match("^%s*(.-)%s*$") end
    return out
end
local function sheetActions(card,p,apply,edit,entries)
    local Cv=ns.WorkspaceCanvas
    entries[#entries+1]={T("AS_TEXT"),function()
        local lines={}
        for i,row in ipairs(p.rows) do lines[i]=table.concat(row,"\t") end
        S.OpenTextDialog(T("PIECE_NEW_sheet"),T("AS_TEXT_SHEET"),table.concat(lines,"\n"),function(value)
            return apply(function(piece)
                piece.rows={}
                for line in value:gmatch("[^\r\n]+") do
                    local cells=cellsOf(line)
                    for n=#piece.columns+1,math.min(#cells,Cv.MAX_COLUMNS) do piece.columns[n]={} end
                    piece.rows[#piece.rows+1]=cells
                end
            end)
        end)
    end}
    if #p.rows<Cv.MAX_ROWS then entries[#entries+1]={T("ROW_ADD"),function() apply(function(piece) piece.rows[#piece.rows+1]={} end) end} end
    if #p.rows>1 then entries[#entries+1]={T("ROW_DELETE"),function() apply(function(piece) table.remove(piece.rows) end) end} end
    local cols={}
    for i,col in ipairs(p.columns) do
        local one={edit(T("CELL_TITLE"),col.title or "",24,function(piece,text) piece.columns[i].title=text end)}
        if #p.columns>1 then
            one[2]={T("COLUMN_DELETE"),function()
                apply(function(piece)
                    table.remove(piece.columns,i)
                    for _,row in ipairs(piece.rows) do table.remove(row,i) end
                end)
            end}
        end
        cols[i]={i..". "..(col.title or ""),sub=one}
    end
    if #p.columns<Cv.MAX_COLUMNS then
        cols[#cols+1]={T("COLUMN_ADD"),function()
            apply(function(piece)
                for _,c in ipairs(piece.columns) do c.width=nil end
                piece.columns[#piece.columns+1]={}
            end)
        end}
    end
    entries[#entries+1]={T("CONTENT_COLUMNS"),sub=cols}
    entries[#entries+1]={T(p.header and "HEADER_OFF" or "HEADER_ON"),function() apply(function(piece) piece.header=not p.header end) end}
end
-- R4-58: use the same validated measurements and relations as the creator.
local function pieceActions(card,index,entries)
    local Cv,Simple=ns.WorkspaceCanvas,ns.WorkspaceSimple
    local item,def=card.item,card.def
    local p=def and def.canvas and def.canvas.items[index]
    if not p or not P().PIECES[p.type] then return end
    local function apply(change)
        -- A text dialog may outlive the card that opened it.
        if card.item~=item or ns.WorkspaceSpec.get(item.ref)~=def then return end
        local clean,errors=ns.WorkspaceSpec.editPiece(item,index,change)
        if not clean then
            S.SetFooter(errors and S.errorText(errors[1]) or T("CONTENT_INVALID"))
            return
        end
        card.def=clean
        changed(card)
        S.RefreshHUD()
        S.SetFooter(T("CONTENT_SAVED"))
        return true
    end
    local function creator(target,column)
        local draft=S.PieceDraft(target)
        local label=lang()=="de" and (draft and "Daten bearbeiten …" or "Daten neu aufbauen …")
            or (draft and "Edit data …" or "Rebuild data …")
        return {label,function()
            local initial=draft or {terms={{source="kills",agg="count",filters={},op="add"}},
                view=target.type=="value" and "metric" or target.type=="chart" and "line" or "table",group="day"}
            return S.OpenPieceCreator(initial,function(out)
                if out.scope or out.parts and out.parts.values and #out.parts.values>0 then
                    return nil,lang()=="de" and "Charakterwahl und Zusatzwerte gehören zur ganzen Karte." or "Scope and extra values belong to the whole card."
                end
                if target.type=="value" then
                    if not out.formula or out.defs then return nil,T("CONTENT_INVALID") end
                    local function inherit(node)
                        if node.query and not node.query.range then node.query.range=out.range end
                        for _,child in ipairs(node.args or {}) do inherit(child) end
                    end
                    inherit(out.formula)
                    return apply(function(piece)
                        if column then
                            local col=piece.columns[column]
                            if col.show=="toggle" then piece.toggle=nil end
                            col.show,col.formula="formula",out.formula
                        else piece.formula,piece.unit=out.formula,out.unit end
                    end)
                end
                if not (out.query and out.query.group) or target.type=="chart" and not Cv.TIME_GROUPS[out.query.group] then
                    return nil,lang()=="de" and "Eine passende Gruppierung wählen." or "Choose a compatible grouping."
                end
                out.query.range=out.query.range or out.range
                out.query.limit=target.query.limit
                if ns.WorkspaceQuery.serialize(target.query.group)==ns.WorkspaceQuery.serialize(out.query.group) then
                    out.query.sort=target.query.sort
                end
                return apply(function(piece)
                    local pivot=piece.pivot
                    Cv.setQuery(piece,out.query)
                    if target.query.source==out.query.source and target.query.group==out.query.group then piece.pivot=pivot end
                end)
            end)
        end}
    end
    local function edit(label,value,max,set)
        return {label,function()
            ask("OMNIVIEW_CANVAS_TEXT",T("CONTENT_TEXT"),value,function(text)
                if text then apply(function(piece) set(piece,text) end) end
            end,max)
        end}
    end
    entries[#entries+1]={(p.fit and "» " or "   ")..T("LOOK_FIT"),topic="look",function() apply(function(piece) piece.fit=not p.fit or nil end) end}
    if p.type=="control" then controlActions(card,p,apply,entries)
    elseif p.type=="model" then
        entries[#entries+1]={T("PARTS_SINGLE"),tip=ns.Locale.tip("PARTS_SINGLE"),sub=S.SinglePartEntries(card)}
        entries[#entries+1]={T("PARTS_ONLY_model"),tip=ns.Locale.tip("PARTS_ONLY_model"),function()
            local a=card.anchor
            for _,id in ipairs(P().INNER.model) do P().setHidden(item,card.kind,a.w,a.h,id,true,def) end
            changed(card)
        end}
    elseif p.type=="map" then
        S.MapPieceEntries(card,index,p,apply,entries)
    elseif p.type=="live" then
        local shows={}
        for _,show in ipairs(ns.WorkspaceLive.ORDER) do
            shows[#shows+1]={(p.show==show and "» " or "   ")..T("LIVE_"..show),function() apply(function(piece) piece.show=show; if show~="group" then piece.lowest,piece.colors=nil,nil end end) end}
        end
        local values={}
        for _,name in ipairs(ns.WorkspaceConditions.GAME_ORDER) do
            if ns.WorkspaceLive.GAME[name] then values[#values+1]={(p.show==name and "» " or "   ")..ns.WorkspaceConditions.GAME_LABELS[name][ns.Locale.lang()=="en" and 2 or 1],function() apply(function(piece) piece.show,piece.lowest,piece.colors=name,nil,piece.show~="group" and piece.colors or nil end) end} end
        end
        shows[#shows+1]={T("LIVE_VALUES"),sub=values}
        entries[#entries+1]={T("LIVE_SHOW"),tip=ns.Locale.tip("LIVE_SHOW"),sub=shows}
        if p.show=="group" then
            entries[#entries+1]={T(p.lowest and "LIVE_LOWEST_OFF" or "LIVE_LOWEST"),function() apply(function(piece) piece.lowest=not p.lowest or nil end) end}
            entries[#entries+1]=S.WarnColours(p.colors,function(change) apply(change) end)
        end
    elseif p.type=="stack" then
        for i,part in ipairs(p.parts) do
            local one={edit(T("CONTENT_TITLE"),part.title,40,function(piece,v) piece.parts[i].title=v end)}
            for _,e in ipairs(colourChoices(part.color,function(hex) if hex then apply(function(piece) piece.parts[i].color=hex end) end end)) do one[#one+1]=e end
            table.remove(one,2)
            if #p.parts>1 then one[#one+1]={T("STACK_DELETE"),function() apply(function(piece) table.remove(piece.parts,i) end) end} end
            entries[#entries+1]={ns.Theme.Swatch(part.color,10,10).." "..part.title,sub=one}
        end
        if #p.parts<8 then
            entries[#entries+1]={T("STACK_PART"),function()
                popup(card,metricChoices(nil,function(formula,title)
                    if not apply(function(piece) piece.parts[#piece.parts+1]={title=title,color=COLORS[(#piece.parts*3)%#COLORS+1],formula=formula} end) then S.SetFooter(T("CTRL_BAD")) end
                end),true)
            end}
        end
        entries[#entries+1]={(p.legend~=false and "» " or "   ")..T("STACK_LEGEND"),function() apply(function(piece) if piece.legend==false then piece.legend=nil else piece.legend=false end end) end}
    elseif p.type=="text" then
        entries[#entries+1]=edit(T("CONTENT_TEXT"),p.text,Cv.MAX_TEXT,function(piece,text) piece.text=text end)
    elseif p.type=="sheet" then
        sheetActions(card,p,apply,edit,entries)
    elseif p.type=="checklist" then
        local rows={}
        for i,row in ipairs(p.rows) do
            local one={edit(T("CONTENT_TEXT"),row.text,80,function(piece,text) piece.rows[i].text=text end)}
            if #p.rows>1 then
                one[2]={T("TASK_DELETE"),function()
                    local before=p.rows
                    if apply(function(piece) table.remove(piece.rows,i) end) then
                        Cv.removeRow(item,index,{rows=before},i); changed(card)
                    end
                end}
            end
            rows[i]={i..". "..row.text,sub=one}
        end
        -- R4-64: new tasks with "+"; the symbol set (tick only, or tick/cross/warning) is selectable
        if #p.rows<Cv.MAX_ROWS then
            rows[#rows+1]={T("TASK_ADD"),function()
                apply(function(piece) piece.rows[#piece.rows+1]={text=T("TASK_NEW",#piece.rows+1)} end)
            end}
        end
        rows[#rows+1]={T("AS_TEXT"),function()
            local lines={}
            for i,row in ipairs(p.rows) do lines[i]=row.text end
            S.OpenTextDialog(T("CONTENT_TASKS"),T("AS_TEXT_LIST",Cv.MAX_ROWS),table.concat(lines,"\n"),function(value)
                local old={}
                for n,row in ipairs(p.rows) do old[row.text]=Cv.rowState(item,index,p,n) end
                local done=apply(function(piece)
                    piece.rows={}
                    for line in value:gmatch("[^\r\n]+") do piece.rows[#piece.rows+1]={text=line,state=old[line]} end
                end)
                if done and type(item.canvasState)=="table" then item.canvasState[index]=nil; changed(card) end
                return done
            end)
        end}
        entries[#entries+1]={T("CONTENT_TASKS"),sub=rows}
        local resets={}
        for _,how in ipairs({"never","daily","session"}) do
            resets[#resets+1]={((p.reset or "never")==how and "» " or "   ")..T("CHECK_RESET_"..how),function()
                apply(function(piece) piece.reset=how~="never" and how or nil end)
            end}
        end
        entries[#entries+1]={T("CHECK_RESET"),sub=resets}
        entries[#entries+1]={T(p.symbols=="status" and "SYMBOLS_CHECK" or "SYMBOLS_STATUS"),function()
            apply(function(piece)
                piece.symbols=piece.symbols=="status" and "check" or "status"
                if piece.symbols=="check" then for _,r in ipairs(piece.rows) do if r.state and r.state~="check" then r.state=nil end end end
            end)
        end}
    else
        local function chooseData()
            local topics={}
            for _,topic in ipairs(Simple.TOPICS) do
                local values={}
                for _,v in ipairs(Simple.VALUES) do
                    if v.topic==topic.id then
                        local options={}
                        for _,per in ipairs(Simple.relations(v.id)) do
                            local group=Simple.groupKey(v,per)
                            if (p.type=="value" and per.kind~="group") or (p.type=="table" and group)
                                or (p.type=="chart" and Cv.TIME_GROUPS[group]) then
                                local built=Simple.build(v.id,per.id)
                                options[#options+1]={Simple.name(per,lang()),function()
                                    apply(function(piece)
                                        if p.type=="value" then piece.formula,piece.unit=built.formula,built.unit
                                        else Cv.setQuery(piece,built.query) end
                                    end)
                                end}
                            end
                        end
                        if #options>0 then values[#values+1]={Simple.name(v,lang()),tip=function() return Simple.tip(v,lang()) end,sub=options} end
                    end
                end
                if #values>0 then topics[#topics+1]={Simple.name(topic,lang()),sub=values} end
            end
            popup(card,topics,true)
        end
        entries[#entries+1]={T("CONTENT_"..p.type),chooseData}
        if p.type=="value" then
            local rate=p.formula.op=="per_hour"
            entries[#entries+1]={T(rate and "CONTENT_TOTAL" or "CONTENT_HOUR"),function()
                apply(function(piece)
                    piece.formula=rate and piece.formula.args[1] or {op="per_hour",args={piece.formula}}
                    piece.unit=nil
                end)
            end}
            local down=p.formula.op=="floor"
            entries[#entries+1]={T(down and "CONTENT_FLOOR_OFF" or "CONTENT_FLOOR"),function()
                apply(function(piece) piece.formula=down and piece.formula.args[1] or {op="floor",args={piece.formula}} end)
            end}
            entries[#entries+1]=S.WarnColours(p.colors,function(change) apply(change) end)
        elseif p.type=="chart" then
            local palette={"#e7a84a","#87cd79","#d997ec","#f27c81","#69c3d6"}
            if #(p.series or {})<#palette then
                entries[#entries+1]={lang()=="de" and "Datenreihe ergänzen" or "Add series",function()
                    popup(card,metricChoices(p.query.group,function(formula,title)
                        apply(function(piece)
                            local series=piece.series or {}
                            series[#series+1]={title=title,color=palette[#series+1],formula=formula}
                            piece.series=series
                        end)
                    end),true)
                end}
            end
            for i,s in ipairs(p.series or {}) do
                local opts={edit(T("CONTENT_TITLE"),s.title,40,function(piece,title) piece.series[i].title=title end)}
                local sumLabel=lang()=="de" and (s.cumulative and "Einzelwerte" or "Ab linkem Rand summieren") or (s.cumulative and "Individual values" or "Sum from left edge")
                opts[#opts+1]={sumLabel,function()
                    apply(function(piece) piece.series[i].cumulative=not s.cumulative or nil end)
                end}
                for _,color in ipairs(palette) do
                    opts[#opts+1]={ns.Theme.Swatch(color,10,10).." |cff"..color:sub(2)..color.."|r",function()
                        apply(function(piece) piece.series[i].color=color end)
                    end}
                end
                opts[#opts+1]={lang()=="de" and "Reihe entfernen" or "Remove series",function()
                    apply(function(piece)
                        table.remove(piece.series,i)
                        if #piece.series==0 then piece.series=nil end
                    end)
                end}
                entries[#entries+1]={s.title,sub=opts}
            end
        elseif p.type=="table" then
            local cols={}
            local function pivotMenu()
                local options={{lang()=="de" and "Normale Spalten" or "Regular columns",function()
                    apply(function(piece) piece.pivot=nil end)
                end}}
                local fields=ns.WorkspaceQuery.fields(p.query)
                for _,key in ipairs({"weekday","dayhour","day","week","month"}) do
                    if key~=p.query.group then
                        options[#options+1]={ns.WorkspaceProvider.fieldLabel(key,lang()),function() apply(function(piece) piece.pivot=key end) end}
                    end
                end
                for key in pairs(fields or {}) do
                    if key~=p.query.group and ns.WorkspaceProvider.FIELD_LABELS[key] then
                        options[#options+1]={ns.WorkspaceProvider.fieldLabel(key,lang()),function()
                            apply(function(piece) piece.pivot=key end)
                        end}
                    end
                end
                popup(card,options,true)
            end
            for i,col in ipairs(p.columns) do
                local actions={edit(T("CONTENT_TITLE"),col.title or "",40,function(piece,text)
                    piece.columns[i].title=text
                    piece.header=true
                end)}
                for _,role in ipairs({"key","value","count","share","icon","check","toggle","entry_done","delete_entry"}) do
                    local q=p.query
                    local allowed=role~="icon" or Cv.ICON_GROUPS[q.group]==true
                    if role=="entry_done" or role=="delete_entry" then allowed=q.source=="own_entries" and q.group=="id" end
                    if role=="toggle" then
                        allowed=q.source=="loot" and q.measure and q.measure.field=="value" and not p.toggle
                    end
                    if role~=col.show and allowed then
                        actions[#actions+1]={T("COLUMN_"..role),function()
                            apply(function(piece)
                                local c=piece.columns[i]
                                if c.show=="toggle" then piece.toggle=nil end
                                c.formula=nil
                                c.show,c.title=role,T("COLUMN_"..role)
                                if role=="toggle" then
                                    piece.toggle={states={"auction","vendor","farm","none"},labels={"AH","NPC","–5%","–"}}
                                end
                            end)
                        end}
                    end
                end
                actions[#actions+1]={T("COLUMN_formula"),function()
                    popup(card,metricChoices(p.query.group,function(formula,title)
                        apply(function(piece)
                            local column=piece.columns[i]
                            if column.show=="toggle" then piece.toggle=nil end
                            column.show,column.formula,column.title="formula",formula,title
                            piece.header=true
                        end)
                    end),true)
                end}
                if Cv.COMPUTED[col.show] or col.show=="value" then
                    actions[#actions+1]=S.WarnColours(col.colors,function(change) apply(function(piece) change(piece.columns[i]) end) end,function(choose) return S.RowValues(p.query,choose) end)
                    local bars={{(col.bar and "   " or "» ")..T("COLUMN_BAR_off"),function() apply(function(piece) local c=piece.columns[i]; c.bar,c.barColor,c.barWide=nil,nil,nil end) end},
                        {(col.bar==true and "» " or "   ")..T("COLUMN_BAR_auto"),function() apply(function(piece) piece.columns[i].bar=true end) end},
                        {(type(col.bar)=="number" and "» " or "   ")..T("COLUMN_BAR_free"),function()
                            ask("OMNIVIEW_CANVAS_TEXT",T("COLUMN_BAR_free"),type(col.bar)=="number" and tostring(col.bar) or "",function(v)
                                local n=v and tonumber((v:gsub(",",".")))
                                if n and n>0 then apply(function(piece) piece.columns[i].bar=n end) end
                            end,15)
                        end}}
                    local own=S.RowValues(p.query,function(formula) apply(function(piece) piece.columns[i].bar=formula end) end)
                    if #own>0 then bars[#bars+1]={(type(col.bar)=="table" and "» " or "   ")..T("COLUMN_BAR_row"),sub=own} end
                    if col.bar then
                        bars[#bars+1]={T("COLUMN_BARCOLOR"),sub=colourChoices(col.barColor,function(hex) apply(function(piece) piece.columns[i].barColor=hex end) end)}
                        bars[#bars+1]={(col.barWide and "» " or "   ")..T("COLUMN_BARWIDE"),function() apply(function(piece) piece.columns[i].barWide=not col.barWide or nil end) end}
                    end
                    actions[#actions+1]={T("COLUMN_BAR"),sub=bars}
                    -- R4-284: the starting order and rows that stay away
                    local function first(dir) return function() apply(function(piece)
                        for _,c in ipairs(piece.columns) do c.sort=nil end
                        piece.columns[i].sort=dir
                        if dir and not piece.top and (piece.query.limit or 50)<=100 then piece.top,piece.query.limit=piece.query.limit or 50,nil end
                    end) end end
                    actions[#actions+1]={T("COLUMN_SORT"),sub={{(col.sort and "   " or "» ")..T("COLUMN_SORT_off"),first(nil)},
                        {(col.sort=="desc" and "» " or "   ")..T("COLUMN_SORT_desc"),first("desc")},{(col.sort=="asc" and "» " or "   ")..T("COLUMN_SORT_asc"),first("asc")}}}
                    local function only(op) return function()
                        ask("OMNIVIEW_CANVAS_TEXT",T("COLUMN_KEEP_"..op),"",function(v)
                            local n=v and tonumber((v:gsub(",",".")))
                            if n then apply(function(piece)
                                piece.columns[i].keep={op=op,to=n}
                                if not piece.top and (piece.query.limit or 50)<=100 then piece.top,piece.query.limit=piece.query.limit or 50,nil end
                            end) end
                        end,15)
                    end end
                    actions[#actions+1]={T("COLUMN_KEEP"),tip=T("TIP_COLUMN_KEEP"),sub={{(col.keep and "   " or "» ")..T("COLUMN_KEEP_off"),function() apply(function(piece) piece.columns[i].keep=nil end) end},
                        {(col.keep and col.keep.op=="ge" and "» " or "   ")..T("COLUMN_KEEP_ge"),only("ge")},{(col.keep and col.keep.op=="le" and "» " or "   ")..T("COLUMN_KEEP_le"),only("le")}}}
                    actions[#actions+1]={T("COLUMN_COLOR"),sub=colourChoices(col.color,function(hex) apply(function(piece) piece.columns[i].color=hex end) end)}
                end
                if col.show=="formula" then
                    actions[#actions+1]=edit(T("COLUMN_EMPTY"),col.empty or "",24,function(piece,v) piece.columns[i].empty=v~="" and v or nil end)
                end
                actions[#actions+1]=edit(T("PIECE_TIP"),col.tip or "",300,function(piece,v) piece.columns[i].tip=v~="" and v or nil end)
                actions[#actions+1]=creator({type="value",formula=col.formula or {query={source=p.query.source,measure=p.query.measure}}},i)
                if #p.columns>1 then
                    actions[#actions+1]={T("COLUMN_DELETE"),function()
                        apply(function(piece)
                            if piece.columns[i].show=="toggle" then piece.toggle=nil end
                            table.remove(piece.columns,i)
                        end)
                    end}
                end
                cols[i]={i..". "..((col.title or "")~="" and col.title or T("COLUMN_"..col.show)),sub=actions}
            end
            -- R4-64: more columns with "+"
            if #p.columns<Cv.MAX_COLUMNS then
                cols[#cols+1]={T("COLUMN_ADD"),function()
                    apply(function(piece)
                        for _,c in ipairs(piece.columns) do c.width=nil end
                        piece.columns[#piece.columns+1]={show="value",title=T("COLUMN_value")}
                    end)
                end}
            end
            entries[#entries+1]={T("CONTENT_COLUMNS"),sub=cols}
            entries[#entries+1]=edit(T("TABLE_TOP",p.top or T("TABLE_TOP_all")),p.top and tostring(p.top) or "",4,function(piece,v)
                local n=tonumber(v)
                piece.top=n and n>=1 and n<=1000 and math.floor(n) or nil
            end)
            -- R4-277: ticked rows step back
            local ticks=false
            for _,c in ipairs(p.columns) do ticks=ticks or c.show=="entry_done" or c.show=="check" end
            if ticks then entries[#entries+1]={T("DONE_COLOR"),sub=colourChoices(p.doneColor,function(hex) apply(function(piece) piece.doneColor=hex end) end)} end
            entries[#entries+1]={T("TABLE_HEAT"),sub=colourChoices(p.heat,function(hex) apply(function(piece) piece.heat=hex end) end)}
            if not p.toggle then
                entries[#entries+1]={lang()=="de" and "Pivot · Spalten nach …" or "Pivot · Columns by …",pivotMenu}
            end
        end
        if p.type=="chart" then
            entries[#entries+1]={T("CONTENT_TITLE"),function()
                ask("OMNIVIEW_CANVAS_TEXT",T("CONTENT_TITLE"),p.title or S.ChartTitle(p.query),function(text)
                    if text then apply(function(piece) piece.title=text end) end
                end,40)
            end}
            entries[#entries+1]={T(p.bars and "CHART_LINE" or "CHART_BARS"),function()
                apply(function(piece) piece.bars=not piece.bars or nil end)
            end}
            if not p.series then entries[#entries+1]={T(p.axis==false and "CHART_AXIS_ON" or "CHART_AXIS_OFF"),function()
                apply(function(piece) if piece.axis==false then piece.axis=nil else piece.axis=false end end)
            end} end
        end
        if p.type=="value" or p.type=="chart" or p.type=="table" then
            entries[#entries+1]=creator(p)
            -- R4-230: the period of a stopwatch run or of a chosen run, stay or fight
            local runs={{T("RANGE_PICK_none"),function() apply(function(piece) ns.WorkspaceControls.linkRun(piece,nil) end) end}}
            for _,c in ipairs(card.def.canvas.items) do
                if c.type=="control" and (c.control=="stopwatch" or c.control=="time" or c.control=="number" or c.control=="select" and c.span or ns.WorkspaceControls.isPeriod(c)) then
                    local period=c.control=="cycle" or c.control=="number" and "shift" or nil
                    local title=c.label and c.label~="" and c.label or c.var
                    if period=="shift" then title=T("RANGE_PICK_BACK",title) end
                    runs[#runs+1]={title,function() apply(function(piece) ns.WorkspaceControls.linkRun(piece,c.var,nil,c.control=="time",period) end) end}
                    if c.control~="time" and not period then runs[#runs+1]={title.." · "..T("RANGE_PICK_SPAN"),function() apply(function(piece) ns.WorkspaceControls.linkRun(piece,c.var,true) end) end} end
                end
            end
            if #runs>1 then entries[#entries+1]={T("RANGE_PICK"),sub=runs} end
        end
        if p.type=="table" then
            entries[#entries+1]={T("TABLE_EMPTY"),function()
                ask("OMNIVIEW_CANVAS_TEXT",T("TABLE_EMPTY"),p.empty or "",function(v) if v then apply(function(piece) piece.empty=v~="" and v or nil end) end end,120)
            end}
        end
        if p.type=="table" and type(p.query.group)=="string" then
            local sel={{((not p.select) and "» " or "   ")..T("SEL_TABLE_none"),function() apply(function(piece) piece.select=nil end) end}}
            local any=false
            for _,c in ipairs(card.def.canvas.items) do
                if c.type=="control" and c.control=="select" then
                    any=true
                    sel[#sel+1]={((p.select==c.var) and "» " or "   ")..(c.label and c.label~="" and c.label or c.var),function() apply(function(piece) piece.select=c.var end) end}
                end
            end
            if not any then sel[#sel+1]={T("SEL_NONE_YET"),nil,false} end
            entries[#entries+1]={T("SEL_TABLE"),sub=sel}
            if not p.pivot then
                local grid={{(p.tiles and "   " or "» ")..T("TILES_off"),function() apply(function(piece) piece.tiles=nil end) end}}
                for _,n in ipairs({3,4,5,6,8,10,12}) do
                    grid[#grid+1]={(p.tiles==n and "» " or "   ")..T("TILES_n",n),function() apply(function(piece) piece.tiles=n end) end}
                end
                entries[#entries+1]={T("TILES"),sub=grid}
            end
            local sorts=p.sortable or p.header and p.sortable==nil
            entries[#entries+1]={(sorts and "» " or "   ")..T("SORTABLE"),function() apply(function(piece) if sorts then piece.sortable=false else piece.sortable=true end end) end}
        end
    end
    if p.type=="value" or p.type=="text" or p.type=="live" or p.type=="stack" then
        entries[#entries+1]=edit(T("PIECE_TIP"),p.tip or "",300,function(piece,v) piece.tip=v~="" and v or nil end)
    end
    if p.type=="text" then
        entries[#entries+1]={T(p.editable and "TEXT_INTERACTIVE_OFF" or "TEXT_INTERACTIVE_ON"),function()
            apply(function(piece) piece.editable=not p.editable or nil end)
        end}
    end
    for _,e in ipairs(S.PieceLookEntries(p,apply)) do entries[#entries+1]=e end
    entries[#entries+1]={T("CTRL_VISIBLE"),sub=visibleEntries(card,p,apply)}
    -- R4-230 Block 38: an own place while the surface is folded to a window
    if card.def.canvas.collapse then
        entries[#entries+1]={T("FOLDED_PLACE"),sub={
            {T("FOLDED_PLACE_SET"),function()
                local f=p.folded
                local cur=f and string.format("%g %g %g %g",f.x/10,f.y/10,f.w/10,f.h/10) or string.format("%g %g %g %g",(p.x or 0)/10,(p.y or 0)/10,(p.w or 100)/10,(p.h or 100)/10)
                ask("OMNIVIEW_CANVAS_TEXT",T("COLLAPSE_WINDOW_HINT"),cur,function(text)
                    local r=S.ParseRect(text)
                    if r then apply(function(piece) piece.folded=r end) else S.SetFooter(T("CTRL_BAD")) end
                end,30)
            end},
            {T("FOLDED_PLACE_CLEAR"),function() apply(function(piece) piece.folded=nil end) end}}}
    end
end

function S.OpenPartMenu(card,id,anchor)
    local item=cardItem(card)
    local w,h=cardSize(card)
    local def=rawget(card,"def")
    if id=="menu" then return end
    local inner=P().INNER_ID[id]
    local arrow=P().arrowIndex(id)
    local piece=P().pieceIndex(id)
    local element=partRect(card,id)
    local icon=element and element.icon
    local ownShape=piece and element and element.type=="shape"
    local entries=ownShape and into("look",S.ShapeEntries(card,piece)) or {}
    if piece and not ownShape then
        into("piece",pieceActions(card,piece,entries) or entries)
        for _,e in ipairs(S.DataEntries(card,piece)) do entries[#entries+1]=e end
        entries[#entries+1]={T("PIECE_DELETE"),function() S.DeleteCanvasPiece(card,piece) end}
    end
    if P().valueIndex(id) or id=="value" or id=="chart" and card.kind~="canvas" then
        for _,e in ipairs(S.DataEntries(card,nil,P().valueIndex(id))) do entries[#entries+1]=e end
    end
    if P().TEXT[id] or P().valueIndex(id) then
        local own=P().stored(item,id)
        entries[#entries+1]={T("PARTS_RENAME"),function() S.EditPartWords(card,id,anchor) end}
        if own and own.text then entries[#entries+1]={T("PARTS_WORDS_RESET"),function() S.SetPartWords(card,id,nil) end} end
    end
    if S.HasSingleParts(card,id) and S.views.workspace and rawget(S.views.workspace,"partCard")==card then
        entries[#entries+1]={T(rawget(card,"partOpen")==id and "PARTS_WHOLE" or "PARTS_OPEN"),function() S.OpenSingleParts(card,id) end}
    end
    if P().apart(item,card.kind) and (P().GROUPED[id] or id=="chart" or id=="axis") then
        entries[#entries+1]={T("PARTS_JOIN"),tip=ns.Locale.tip("PARTS_JOIN"),function() S.JoinParts(card) end}
    end
    -- R4-200: the texts inside the chart or the axis, right where they stand
    if id=="chart" or id=="axis" then
        for _,e in ipairs(S.TextEntries(card)) do if e[1]~=T("TEXT_ALL") then e.topic="text"; entries[#entries+1]=e end end
    end
    -- R4-70: canvas pieces and their hit frames use this same order.
    if not P().FIXED[id] and not (P().GROUPED[id] and not (element and element.own)) then entries[#entries+1]=S.LayerMenu(function(how)
        if P().moveLayer(item,card.kind,w,h,id,how,def) then changed(card) end
    end) end
    for _,al in ipairs({{"PARTS_LEFT","LEFT"},{"PARTS_CENTER","CENTER"},{"PARTS_RIGHT","RIGHT"}}) do
        if not arrow and not icon and id~="chart" and id~="axis" and not P().FIXED[id] and id~="pieRing" and id~="mapLegend" and not (P().BUTTON[id] and not P().TEXT[id]) and (not piece or element.type=="text" or element.type=="value") then entries[#entries+1]={T(al[1]),topic="text",function() P().setAlign(item,card.kind,w,h,id,al[2],def); changed(card) end} end
    end
    if arrow then
        P().ensure(item,card.kind,w,h,def)
        for _,direction in ipairs(P().DIRECTIONS) do
            entries[#entries+1]={T("ARROW_"..direction),function() P().setArrow(item,arrow,direction); changed(card) end}
        end
        entries[#entries+1]={T("PARTS_DELETE"),function() P().removeArrow(item,arrow); changed(card) end}
    elseif type(id)=="number" then
        P().ensure(item,card.kind,w,h,def)
        if not icon then entries[#entries+1]={T("PARTS_RENAME"),function()
            if not S.EditPartText(card,id,anchor) then
                ask("OMNIVIEW_WORKSPACE_PART",T("PARTS_ASK"),item.parts.labels[id].text,function(text) P().setLabel(item,id,text); changed(card) end,P().MAX_LABEL_TEXT)
            end
        end} end
        entries[#entries+1]={T("PARTS_DELETE"),function() P().removeLabel(item,id); changed(card) end}
    else
        local own=inner and P().stored(item,id)
        if own and (own.hide or own.deleted) then
            entries[#entries+1]={T("PARTS_SHOW",T("PART_"..id)),function()
                P().setDeleted(item,card.kind,w,h,id,false,def); P().setHidden(item,card.kind,w,h,id,false,def); changed(card)
            end}
        else entries[#entries+1]={T("PARTS_HIDE"),function() P().setHidden(item,card.kind,w,h,id,true,def); changed(card) end,key="PARTS_HIDE"} end
        if not piece then
            entries[#entries+1]={T("PARTS_DELETE"),function()
                if P().setDeleted(item,card.kind,w,h,id,true,def) then changed(card) end
            end,key="PARTS_DELETE"}
        end
    end
    if id=="period" and not rawget(card,"projection") and type(rawget(card,"index"))=="number" then
        entries[#entries+1]={T("PARTS_CHANGE_PERIOD"),function() S.OpenItemDates(card.index) end}
    end
    local function addColour(name,key)
        entries[#entries+1]={T(name),topic=name=="NOTE_COLOR" and "text" or "look",sub=colourChoices(element and element[key],function(hex)
            if P().setColor(item,card.kind,w,h,id,key,hex,def) then changed(card) end
        end)}
    end
    if S.OpenColors then entries[#entries+1]={T("COLORS_OPEN"),tip=ns.Locale.tip("COLORS_OPEN"),function() S.OpenColors(card) end} end
    if P().BUTTON[id] then
        entries[#entries+1]={T(element and element.bgHidden and "PART_FRAME_ON" or "PART_FRAME_OFF"),topic="look",function()
            if P().toggleBackground(item,card.kind,w,h,id,def) then changed(card) end
        end}
    end
    if (P().MULTI[id] or P().BUTTON[id] and not P().TEXT[id]) then addColour("NOTE_COLOR","color") end
    if not arrow and not ownShape and not P().FIXED[id] then
        addColour("NOTE_BG","bg")
        if element and element.bg and not P().BUTTON[id] then
            entries[#entries+1]={T(element.bgHidden and "BG_SHOW" or "BG_HIDE"),topic="look",function()
                if P().toggleBackground(item,card.kind,w,h,id,def) then changed(card) end
            end}
        end
    end
    -- R4-67: text colour of building blocks (text, number, checklist, table) too
    if piece and element and element.type~="chart" and element.type~="shape" then addColour("NOTE_COLOR","color") end
    if P().canRotate(id) then
        addColour("NOTE_COLOR","color")
        if element and element.rot and element.rot~=0 then
            entries[#entries+1]={T("TURN_RESET"),topic="look",tip=ns.Locale.tip("TURN_RESET"),function()
                if P().setRotation(item,card.kind,w,h,id,0,def) then changed(card) end
            end}
        end
    end
    if not icon and (P().TEXT[id] or P().MULTI[id] or type(id)=="number" or P().valueIndex(id) or (piece and element and not ownShape and element.type~="chart")) then
        local sizes={}
        local function choice(size)
            local label=size and tostring(size) or T("PARTS_AUTO")
            sizes[#sizes+1]={(element and element.fontSize==size and "» " or "")..label,function()
                if P().setFontSize(item,card.kind,w,h,id,size,def) then changed(card) end
            end}
        end
        choice(nil)
        for _,n in ipairs(S.FONT_SIZES) do choice(n) end
        entries[#entries+1]={T("PARTS_FONT"),topic="text",sub=sizes}
    end
    -- A full-size imported part may cover every free pixel. Keep its own actions first.
    local ws=S.views and S.views.workspace
    if ws and ws.editing and rawget(ws,"partCard")==card then
        entries[#entries+1]={T("PARTS_PARENT"),last=true,function() S.PartMenu(card) end}
        S.WithDone(entries)
    end
    return popup(anchor or card,S.MenuTopics(entries),true)
end
-- Also offer a direct route for overlapping or very small pieces.
-- R4-98: shapes (background lines, frames, accents) and the surface background, editable
-- "x y w h" in percent (comma or point) to a rect per mille
function S.ParseRect(text)
    local n={}
    for part in tostring(text or ""):gsub(",","."):gmatch("[%d%.]+") do n[#n+1]=tonumber(part) end
    if #n~=4 then return nil end
    local r={x=math.floor(n[1]*10+0.5),y=math.floor(n[2]*10+0.5),w=math.floor(n[3]*10+0.5),h=math.floor(n[4]*10+0.5)}
    if r.w<1 or r.h<1 or r.x+r.w>1000 or r.y+r.h>1000 then return nil end
    return r
end
local function storeDef(card,clean,errors)
    if not clean then S.SetFooter(errors and S.errorText(errors[1]) or T("CONTENT_INVALID")); return false end
    card.def=clean
    changed(card)
    S.RefreshHUD()
    S.SetFooter(T("CONTENT_SAVED"))
    return true
end
function S.ShapeEntries(card,index)
    local item,def=cardItem(card),rawget(card,"def")
    local p=def and def.canvas and def.canvas.items[index]
    if not (p and p.type=="shape") then return {} end
    local function apply(change) return storeDef(card,ns.WorkspaceSpec.editPiece(item,index,change)) end
    local list={}
    if p.shape~="line" and (p.shape~="path" or p.closed) then
        list[#list+1]={T("SHAPE_FILL"),sub=colourChoices(p.fill,function(hex) apply(function(x) x.fill=hex end) end)}
    end
    list[#list+1]={T("SHAPE_STROKE"),sub=colourChoices(p.stroke,function(hex) apply(function(x) x.stroke=hex end) end)}
    local widths={}
    for _,n in ipairs({1,2,3,4,6,8}) do
        widths[#widths+1]={(p.width==n and "» " or "")..n,function() apply(function(x) x.width=n end) end}
    end
    list[#list+1]={T("SHAPE_WIDTH"),sub=widths}
    if p.shape=="round" then
        local radii={}
        for _,n in ipairs({0,4,8,12,16,24}) do
            radii[#radii+1]={(p.radius==n and "» " or "")..n,function() apply(function(x) x.radius=n end) end}
        end
        list[#list+1]={T("SHAPE_RADIUS"),sub=radii}
    end
    if p.shape=="circle" then list[#list+1]={(p.even and "» " or "   ")..T("LOOK_EVEN"),function() apply(function(x) x.even=not p.even or nil end) end} end
    list[#list+1]={(p.fit and "» " or "   ")..T("LOOK_FIT"),function() apply(function(x) x.fit=not p.fit or nil end) end}
    list[#list+1]={T("PIECE_DELETE"),function() storeDef(card,ns.WorkspaceSpec.removePiece(item,index)) end}
    return list
end
function S.CardBackgroundEntries(card)
    local item,def=cardItem(card),rawget(card,"def")
    local canvasBg=def and def.canvas and def.canvas.background
    local colour
    if canvasBg and canvasBg.shape~="none" then colour=S.BackgroundEntries(card)[1]
    else colour=cardColours(card,item,def)[1] end
    local resolved=rawget(card,"resolvedParts") or {}
    return {colour,{T(resolved.bgHidden and "BG_SHOW" or "BG_HIDE"),function()
        local w,h=cardSize(card)
        if P().toggleBackground(item,card.kind,w,h,nil,def) then changed(card); S.RefreshHUD() end
    end}}
end

-- R4-230 Block 40: own warnings of an element from the menu: a condition, a red frame, a sign, a text and a sound.
-- Never anything in the game. Rules stay in "rules" of the element, so JSON and menu build the same thing.
local WARN_STYLE={border="#e0453a",icon="triangle"}
function S.WarningEntries(card)
    local item,def=cardItem(card),rawget(card,"def")
    local Cn,Q=ns.WorkspaceConditions,ns.WorkspaceQuery
    local rules=def and def.rules or {}
    local function edit(change)
        if not storeDef(card,ns.WorkspaceSpec.editRules(item,change)) then S.SetFooter(T("CTRL_BAD")) end
    end
    local function numeric(v) return tonumber((tostring(v or ""):gsub(",","."))) end
    local out={}
    for i,rule in ipairs(rules) do
        local st=rule.style
        local sub={}
        for _,name in ipairs({false,"warning","alarm","ping"}) do
            sub[#sub+1]={((st.sound or false)==name and "» " or "   ")..T(name and "WARN_SOUND_"..name or "WARN_SOUND_OFF"),function()
                edit(function(list) list[i].style.sound=name or nil end)
            end}
        end
        sub[#sub+1]={T("WARN_TEXT"),function()
            ask("OMNIVIEW_CANVAS_TEXT",T("WARN_TEXT"),st.caption or "",function(text)
                if text then edit(function(list) list[i].style.caption=text~="" and text:gsub("[\1-\31|]",""):sub(1,Cn.MAX_CAPTION) or nil end) end
            end,Cn.MAX_CAPTION)
        end}
        sub[#sub+1]={T(st.border and "WARN_FRAME_OFF" or "WARN_FRAME_ON"),function()
            edit(function(list) list[i].style.border=not st.border and WARN_STYLE.border or nil end)
        end}
        sub[#sub+1]={T(st.blink and "WARN_BLINK_OFF" or "WARN_BLINK_ON"),function()
            edit(function(list) list[i].style.blink=not st.blink or nil end)
        end}
        -- a single block takes another colour or disappears while the condition holds
        local pieces={}
        for n,piece in ipairs(def.canvas and def.canvas.items or {}) do
            if P().PIECES[piece.type] and piece.type~="shape" then
                local id="p"..n
                local now=st.parts and st.parts[id]
                local function change(key,value)
                    edit(function(list)
                        local style=list[i].style
                        style.parts=style.parts or {}
                        local part=style.parts[id] or {}
                        part[key]=value
                        style.parts[id]=next(part) and part or nil
                        if not next(style.parts) then style.parts=nil end
                    end)
                end
                local choices=colourChoices(now and now.color,function(hex) change("color",hex) end)
                table.insert(choices,1,{T(now and now.hide and "WARN_PIECE_KEEP" or "WARN_PIECE_HIDE"),function() change("hide",not (now and now.hide) or nil) end})
                pieces[#pieces+1]={(now and "» " or "   ")..(piece.type=="text" and piece.text or piece.type=="control" and (piece.label or "")~="" and piece.label or T("PIECE_"..piece.type,n)),sub=choices}
            end
        end
        if #pieces>0 then sub[#sub+1]={T("WARN_PIECE"),sub=pieces} end
        sub[#sub+1]={T(rule.always and "WARN_ALWAYS_OFF" or "WARN_ALWAYS_ON"),function()
            edit(function(list) list[i].always=not rule.always or nil end)
        end}
        -- R4-230 Block 41: what happens when the warning starts (own entry, value, stopwatch …)
        local doList=(actionListEntries(card,{["do"]=rule["do"]},function(change)
            local ok=false
            edit(function(list) local holder={["do"]=list[i]["do"]}; change(holder); list[i]["do"]=holder["do"]; ok=true end)
            return ok
        end,"do"))
        sub[#sub+1]={T("WARN_DO"),sub=doList}
        sub[#sub+1]={T("WARN_DELETE"),function() edit(function(list) table.remove(list,i) end) end}
        out[#out+1]={i..". "..(st.caption or T("WARN_RULE")),sub=sub}
    end
    local function add(when,caption)
        edit(function(list)
            if #list>=Cn.MAX_RULES then return end
            list[#list+1]={when=when,style={border=WARN_STYLE.border,icon=WARN_STYLE.icon,caption=caption:sub(1,Cn.MAX_CAPTION),sound="warning"},always=true}
        end)
    end
    local function askNumber(label,make)
        return {label,function()
            ask("OMNIVIEW_CANVAS_TEXT",label,"",function(v)
                local n=numeric(v)
                if n then make(n) elseif v and v~="" then S.SetFooter(T("CTRL_BAD")) end
            end,12)
        end}
    end
    local adds={
        askNumber(T("WARN_BAGS"),function(n) add({value={game="freeBagSlots"},op="lt",to=n},T("WARN_BAGS_TEXT")) end),
        askNumber(T("WARN_HEALTH"),function(n) add({value={game="healthPct"},op="lt",to=n},T("WARN_HEALTH_TEXT")) end),
        askNumber(T("WARN_GROUP"),function(n) add({value={game="groupLowestHealthPct"},op="lt",to=n},T("WARN_GROUP_TEXT")) end),
        askNumber(T("WARN_GOLD"),function(n) add({value={game="money"},op="lt",to=math.floor(n*10000+0.5)},T("WARN_GOLD_TEXT",n)) end),
    }
    -- any metric of the creator below or above a fixed number or the number typed into a number field
    local numbers={}
    for _,c in ipairs(def and def.canvas and def.canvas.items or {}) do
        if c.type=="control" and c.control=="number" then numbers[#numbers+1]=c end
    end
    for _,op in ipairs({"lt","gt"}) do
        local sub={{T("WARN_FIXED"),function()
            popup(card,metricChoices(nil,function(formula,title)
                local money=Q.check(formula)=="copper"
                ask("OMNIVIEW_CANVAS_TEXT",T(money and "WARN_LIMIT_GOLD" or "WARN_LIMIT"),"",function(v)
                    local n=numeric(v)
                    if not n then return end
                    add({value=formula,op=op,to=money and math.floor(n*10000+0.5) or n},T("WARN_METRIC_"..op,title,v))
                end,12)
            end),true)
        end}}
        for _,c in ipairs(numbers) do
            sub[#sub+1]={T("WARN_FIELD",c.label~="" and c.label or c.var),function()
                popup(card,metricChoices(nil,function(formula,title)
                    add({value=formula,op=op,to={var=c.var}},T("WARN_METRIC_"..op,title,c.label~="" and c.label or c.var))
                end),true)
            end}
        end
        adds[#adds+1]={T("WARN_METRIC_ADD_"..op),sub=sub}
    end
    if #rules<Cn.MAX_RULES then out[#out+1]={T("WARN_ADD"),sub=adds} end
    return out
end
function S.BackgroundEntries(card)
    local item,def=cardItem(card),rawget(card,"def")
    local bg=def and def.canvas and def.canvas.background or {}
    local function apply(change) return storeDef(card,ns.WorkspaceSpec.editBackground(item,change)) end
    return {
        {T("SHAPE_FILL"),sub=colourChoices(bg.color,function(hex) apply(function(b) b.color=hex end) end)},
        {T("SHAPE_STROKE"),sub=colourChoices(bg.border,function(hex) apply(function(b) b.border=hex end) end)},
        {T((card.resolvedParts or {}).bgHidden and "BG_SHOW" or "BG_HIDE"),function()
            local w,h=cardSize(card)
            if P().toggleBackground(item,card.kind,w,h,nil,def) then changed(card); S.RefreshHUD() end
        end},
        -- R4-230: what the JSON keys "buttons" and "collapse" do, from the menu
        {T("BLOOK_ALL"),sub=S.ButtonLookEntries(def and def.canvas and def.canvas.buttons,function(change)
            if not storeDef(card,ns.WorkspaceSpec.editCanvas(item,function(c)
                c.buttons=c.buttons or {}
                change(c.buttons)
                if next(c.buttons)==nil then c.buttons=nil end
            end)) then S.SetFooter(T("CTRL_BAD")) end
        end)},
        {T("WARNINGS"),sub=S.WarningEntries(card)},
        {T("SIZE_START"),function()
            -- on a free page the pixels count, rounded to the grid
            local size=item.pos
            if L().page(ws()).layout=="canvas" and type(item.free)=="table" then
                size={w=math.max(1,math.min(24,math.floor((item.free.w+4)/31+0.5))),h=math.max(1,math.floor((item.free.h+4)/24+0.5))}
            end
            if type(size)~="table" or not storeDef(card,ns.WorkspaceSpec.editSize(item,size.w,size.h)) then S.SetFooter(T("CTRL_BAD")) end
        end},
        {T("COLLAPSE"),sub=(function()
            local now=def and def.canvas and def.canvas.collapse
            local function set(v) return function() storeDef(card,ns.WorkspaceSpec.editCanvas(item,function(c) c.collapse=v end)) end end
            local out={{(not now and "» " or "   ")..T("COLLAPSE_OFF"),set(nil)},{(now==true and "» " or "   ")..T("COLLAPSE_ARROW"),set(true)}}
            for _,keep in ipairs({80,100,130,150,200,300}) do
                out[#out+1]={((type(now)=="table" and now.keep==keep) and "» " or "   ")..T("COLLAPSE_KEEP",keep/10),set({keep=keep,edge=type(now)=="table" and now.edge or nil,folded=type(now)=="table" and now.folded or nil})}
            end
            -- R4-230 Block 38: any window of the surface, typed as "x y width height" in percent
            out[#out+1]={T("COLLAPSE_WINDOW"),function()
                local cur=type(now)=="table" and now.x and string.format("%g %g %g %g",now.x/10,now.y/10,now.w/10,now.h/10) or "60 0 40 15"
                ask("OMNIVIEW_CANVAS_TEXT",T("COLLAPSE_WINDOW_HINT"),cur,function(text)
                    local r=S.ParseRect(text)
                    if not r then S.SetFooter(T("CTRL_BAD")); return end
                    r.edge=type(now)=="table" and now.edge or nil
                    r.folded=type(now)=="table" and now.folded or nil
                    if not storeDef(card,ns.WorkspaceSpec.editCanvas(item,function(c) c.collapse=r end)) then S.SetFooter(T("CTRL_BAD")) end
                end,30)
            end}
            if type(now)=="table" then
                for _,edge in ipairs({"left","right"}) do
                    out[#out+1]={(((now.edge or "left")==edge) and "» " or "   ")..T("COLLAPSE_EDGE_"..edge),function()
                        storeDef(card,ns.WorkspaceSpec.editCanvas(item,function(c) c.collapse.edge=edge~="left" and edge or nil end))
                    end}
                end
                out[#out+1]={(now.folded and "» " or "   ")..T("COLLAPSE_START"),function()
                    storeDef(card,ns.WorkspaceSpec.editCanvas(item,function(c) c.collapse.folded=not now.folded or nil end))
                end}
            end
            return out
        end)()},
    }
end
function S.OpenCanvasContents(card)
    if not hasCanvasContents(card) then return end
    local list={}
    list[#list+1]={T("CANVAS_BACKGROUND"),sub=S.BackgroundEntries(card)}
    for i,piece in ipairs(card.def.canvas.items) do
        if piece.type=="shape" then
            local title=T("PIECE_shape",i).." ("..T("SHAPE_KIND_"..piece.shape)..")"
            if piece.role=="shape" or piece.role=="decoration" then
                list[#list+1]={title,function() S.OpenPartMenu(card,"p"..i,card) end}
            else
                list[#list+1]={title,sub=S.ShapeEntries(card,i)}
            end
        elseif P().PIECES[piece.type] then
            local title=piece.type=="text" and piece.text or piece.type=="control" and (piece.label or "")~="" and piece.label or T("PIECE_"..piece.type,i)
            list[#list+1]={title,function()
                local actions={}
                pieceActions(card,i,actions)
                popup(card,actions,true)
            end}
        end
    end
    if #list>0 then return popup(card,list,true) end
end

function S.AddCanvasPiece(card,kind,isShape)
    local item,def=cardItem(card),rawget(card,"def")
    if not (def and def.canvas) or ns.WorkspaceSpec.get(item.ref)~=def then return nil end
    local Cv=ns.WorkspaceCanvas
    local piece=isShape and (type(kind)=="table" and kind or Cv.newShape(kind)) or not isShape and Cv.newPiece(kind,lang())
    if piece and piece.type=="control" then
        local used={}
        for _,c in ipairs(ns.WorkspaceControls.list(S.activeWorkspace and S.activeWorkspace() or nil)) do used[c.var]=true end
        for _,c in ipairs(def.canvas.items) do if c.type=="control" then used[c.var]=true end end
        local n=1
        while used[piece.control..n] do n=n+1 end
        piece.var=piece.control..n
    end
    local clean,errors,index=ns.WorkspaceSpec.addPiece(item,piece)
    if not clean then S.SetFooter(errors and S.errorText(errors[1]) or T("CONTENT_INVALID")); return nil end
    card.def=clean
    -- R4-70 (owner 14.12.2026: a new shape lay hidden behind the clipboard): new pieces in front
    local a=card.anchor
    if index and a and not isShape then P().moveLayer(item,card.kind,a.w,a.h,"p"..index,"front",clean) end
    changed(card)
    S.RefreshHUD()
    S.SetFooter(T("CONTENT_SAVED"))
    return index
end
function S.DeleteCanvasPiece(card,index)
    local item,def=cardItem(card),rawget(card,"def")
    if not (def and def.canvas) or ns.WorkspaceSpec.get(item.ref)~=def then return false end
    -- shapes are deleted only from their own menu (R4-98), never by the block delete
    if not (def.canvas.items[index] and def.canvas.items[index].type~="shape") then return false end
    local clean,errors=ns.WorkspaceSpec.removePiece(item,index)
    if not clean then S.SetFooter(errors and S.errorText(errors[1]) or T("CONTENT_INVALID")); return false end
    card.def=clean
    changed(card)
    S.RefreshHUD()
    S.SetFooter(T("CONTENT_SAVED"))
    return true
end
function S.OpenPartElements(card,anchor)
    if not card then return end
    local item=cardItem(card)
    local w,h=cardSize(card)
    local def=rawget(card,"def")
    P().ensure(item,card.kind,w,h,def)
    local entries={}
    for _,id in ipairs(P().hidden(item)) do
        local v=P().valueIndex(id)
        local pc=P().pieceIndex(id)
        local rp=pc and partRect(card,id)
        local name=v and T("PART_EXTRA",v) or pc and T("PIECE_"..((rp and rp.type) or "text"),pc) or T("PART_"..id)
        entries[#entries+1]={T("PARTS_SHOW",name),function() P().setHidden(item,card.kind,w,h,id,false,def); changed(card) end}
    end
    local function restore(id,name)
        entries[#entries+1]={T("PARTS_RESTORE",name),function()
            if P().setDeleted(item,card.kind,w,h,id,false,def) then changed(card) end
        end,key="restore-"..id}
    end
    for _,id in ipairs(P().KINDS[card.kind] or {}) do
        if item.parts[id] and item.parts[id].deleted then restore(id,T("PART_"..id)) end
    end
    for i,r in ipairs(item.parts.values or {}) do
        if r.deleted then restore("v"..i,T("PART_EXTRA",i)) end
    end
    entries[#entries+1]={T(item.hideHistoryNotice and "PARTS_HISTORY_SHOW" or "PARTS_HISTORY_HIDE"),tip=T("TIP_PARTS_HISTORY"),function()
        item.hideHistoryNotice=not item.hideHistoryNotice or nil
        changed(card)
    end}
    entries[#entries+1]={T("PAINT_CARD"),sub=cardColours(card,item,def)}
    if card.kind=="canvas" then
        -- R4-54: the background (shapes) can be made see-through; the building blocks stay opaque
        local now=item.parts.bgAlpha or 100
        local list={}
        for _,pct in ipairs(P().BG_ALPHAS) do
            list[#list+1]={(now==pct and "» " or "   ")..T("PARTS_BG_PERCENT",pct),function()
                if P().setBackgroundAlpha(item,card.kind,w,h,pct,def) then changed(card) end
            end}
        end
        entries[#entries+1]={T("PARTS_BG_ALPHA"),sub=list}
        -- R4-47 stage E: new building blocks in the game, then moved and changed like the others
        local kinds={}
        for _,kind in ipairs(ns.WorkspaceCanvas.NEW_KINDS) do
            kinds[#kinds+1]={T("PIECE_NEW_"..kind),function() S.AddCanvasPiece(card,kind) end,tip=kind=="icon" and T("TIP_PIECE_NEW_icon") or nil}
        end
        entries[#entries+1]={T("PIECE_ADD"),sub=kinds}
        local controls={}
        for _,kind in ipairs(ns.WorkspaceCanvas.NEW_CONTROLS) do
            controls[#controls+1]={T("PIECE_NEW_"..kind),function() S.AddCanvasPiece(card,kind) end,tip=(kind=="control_period" or kind=="control_slot") and T("TIP_PIECE_NEW_"..kind) or nil}
        end
        entries[#entries+1]={T("CTRL_ADD"),sub=controls}
        -- R4-148 i: the whole element folds to a small arrow
        entries[#entries+1]={T(def.canvas.collapse and "CANVAS_FOLD_OFF" or "CANVAS_FOLD_ON"),function()
            local clean=ns.WorkspaceSpec.setCollapse(item,not def.canvas.collapse)
            if clean then
                card.def=clean
                if not clean.canvas.collapse then ns.WorkspaceCanvas.setCollapsed(item,false) end
                changed(card); S.RefreshHUD()
            end
        end}
    end
    local icons=S.IconEntries(nil,function(name) if P().addIcon(item,card.kind,w,h,name,def) then changed(card) end end)
    entries[#entries+1]={T("BOARD_ADD_ICON"),nil,#item.parts.labels<P().MAX_LABELS,sub=icons}
    entries[#entries+1]={T("PARTS_RESET"),function() P().reset(item); changed(card) end}
    return popup(anchor or card,entries)
end
function S.OpenPartShapes(card,anchor)
    if not card then return end
    local item=cardItem(card)
    local entries={}
    local def=rawget(card,"def")
    local w,h=cardSize(card)
    local resolved=P().resolve(item,card.kind,w,h,def)
    local ids=P().ids(card.kind,resolved)
    local hasParts=#ids>(card.kind=="canvas" and 1 or 0)
    for _,shape in ipairs(P().SHAPES) do
        local current=P().shapeOf(item,def)==shape
        local name=(current and "» " or "   ")..T("SHAPE_"..shape)
        local function keep()
            if item.parts then item.parts.fitShape=nil end
            P().setShape(item,shape)
            changed(card)
        end
        if hasParts and not current then
            entries[#entries+1]={name,sub={
                {T("PARTS_FIT_SHAPE"),function() P().reflowShape(item,card.kind,w,h,shape,def); changed(card) end},
                {T("PARTS_KEEP_POSITION"),keep},
            }}
        else
            entries[#entries+1]={name,keep,not current}
        end
    end
    if not ns.WorkspaceMapView.cutOf(item) then entries[#entries+1]={T("SHAPE_DRAW"),function() S.DrawCardShape(card) end} end
    return popup(anchor or card,entries)
end
-- Free shapes: the player draws the outline over the element with the mouse. The drawn part becomes the
-- element, so an outline in one corner does not leave an empty frame around it.
function S.DrawCardShape(card) return S.DrawFreely(card,S.SetCardContour) end
-- on a free surface the drawn outline becomes a piece of its own; several of them make up any figure
function S.DrawCanvasShape(card)
    return S.DrawFreely(card,function(c,contour)
        -- the surface keeps fewer corners than a contour of a whole element
        local step=math.ceil(#contour/2/ns.WorkspaceCanvas.MAX_POINTS)
        local points={}
        for i=1,#contour/2,step do points[#points+1],points[#points+2]=contour[2*i-1],contour[2*i] end
        S.AddCanvasPiece(c,ns.WorkspaceCanvas.outlineShape(points,0,0,1000,1000),true)
    end)
end
function S.DrawFreely(card,done)
    local view=S.views and S.views.workspace
    local F=ns.WorkspaceFreeform
    if not view or type(GetCursorPosition)~="function" or type(IsMouseButtonDown)~="function" then return false end
    local pen=rawget(view,"pen")
    if not pen then
        pen=CreateFrame("Frame",nil,view.content)
        pen.shade=pen:CreateTexture(nil,"BACKGROUND")
        pen.shade:SetAllPoints(pen); pen.shade:SetColorTexture(0,0,0,0.35)
        pen.hint=ns.WorkspaceChrome.text(pen,"meta","text")
        pen.hint:SetPoint("TOPLEFT",6,-6); pen.hint:SetPoint("TOPRIGHT",-6,-6)
        pen:EnableMouse(true)
        view.pen=pen
    end
    local a=card.anchor
    pen:ClearAllPoints()
    pen:SetPoint("TOPLEFT",view.content,"TOPLEFT",a.x,-a.y)
    pen:SetSize(a.w,a.h)
    pen:SetFrameLevel((rawget(view,"stackTop") or 100)+40)
    pen.hint:SetText(T("SHAPE_DRAW_HINT"))
    pen.shapeLines=rawget(pen,"shapeLines") or {}
    for _,line in ipairs(pen.shapeLines) do line:Hide() end
    local points={}
    local function stop(ok)
        pen:SetScript("OnUpdate",nil); pen:SetScript("OnMouseDown",nil); pen:SetScript("OnMouseUp",nil); pen:SetScript("OnHide",nil)
        pen:Hide()
        if not ok or #points<6 then return false end
        local unit={}
        for i=1,#points,2 do unit[i],unit[i+1]=points[i]/a.w,points[i+1]/a.h end
        local contour=F.valid(F.simplify(unit))
        if not contour or F.area(contour)*a.w*a.h<300 then return false end
        done(card,contour)
        return true
    end
    local function add()
        local x,y=cursor(view.content)
        x,y=x-view.content:GetLeft()-a.x,view.content:GetTop()-y-a.y
        x,y=math.max(0,math.min(a.w,x)),math.max(0,math.min(a.h,y))
        local n=#points
        if n>=2 and (x-points[n-1])^2+(y-points[n])^2<9 or n>=1600 then return end
        points[n+1],points[n+2]=x,y
        if n>=2 then S.ShapeFrame(pen,points,2) end
    end
    pen:SetScript("OnMouseDown",function(_,button)
        if button~="LeftButton" then stop(false); return end
        add()
        pen:SetScript("OnUpdate",function()
            add()
            if not IsMouseButtonDown("LeftButton") then stop(true) end
        end)
    end)
    pen:SetScript("OnMouseUp",function(_,button) if button=="LeftButton" and #points>0 then stop(true) end end)
    pen:SetScript("OnHide",function() stop(false) end)
    pen:Show()
    return true
end
-- contour in 0..1 of the element as it was when drawn
function S.SetCardContour(card,contour)
    local item,a=cardItem(card),card.anchor
    contour=ns.WorkspaceFreeform.valid(contour)
    if not contour then return false end
    item.contour,item.turn=contour,nil
    if item.parts then item.parts.fitShape=nil end
    P().setShape(item,"free")
    -- in the free layout the frame closes around the drawn outline; in the grid the outline fills the cells
    local x0,y0,x1,y1=ns.WorkspaceFreeform.bounds(contour)
    if x1-x0>0.02 and y1-y0>0.02 then
        for i=1,#contour,2 do
            contour[i],contour[i+1]=(contour[i]-x0)/(x1-x0),(contour[i+1]-y0)/(y1-y0)
        end
        item.contour=ns.WorkspaceFreeform.valid(contour)
        if L().page(ws()).layout=="canvas" and type(item.free)=="table" then
            local f=item.free
            f.x,f.y=math.floor(f.x+x0*a.w+0.5),math.floor(f.y+y0*a.h+0.5)
            f.w,f.h=math.max(24,math.floor((x1-x0)*a.w+0.5)),math.max(24,math.floor((y1-y0)*a.h+0.5))
        end
    end
    changed(card)
    return true
end
function S.AddPartLabel(card,text)
    if not card then return end
    local item=cardItem(card)
    local w,h=cardSize(card)
    local def=rawget(card,"def")
    if text then local i=P().addLabel(item,card.kind,w,h,text,def); changed(card); return i end
    ask("OMNIVIEW_WORKSPACE_PART",T("PARTS_ASK"),"",function(value) P().addLabel(item,card.kind,w,h,value,def); changed(card) end,P().MAX_LABEL_TEXT)
end

-- Workspace sharing (workspace/2, imports workspace/1) -----------------------------------------------------------------------
function S.ExportWorkspaceLayout(w)
    w=w or ws()
    local index=1
    for i,x in ipairs(S.workspaceState().workspaces) do if x==w then index=i end end
    local text=ns.WorkspaceSpec.encode(L().export(w,S.workspaceName(w,index)),true)
    if ns.UI.CopyWindow and ns.UI.CopyWindow.ShowText then ns.UI.CopyWindow:ShowText(text,T("WS_SHARE_TITLE")) end
    return text
end

local baseCheck,baseSave=S.CheckImport,S.SaveImport
function S.CheckImport(text)
    local value=ns.WorkspaceSpec.decode(ns.WorkspaceSpec.importText(text))
    if type(value)~="table" or not L().FORMATS[value.omniview] then return baseCheck(text) end
    -- a whole workspace gets the same help as a single element
    local left=ns.WorkspaceSpec.ready(value)
    local clean,detail=L().validate(value)
    if not clean then
        local errs=detail
        local lines={}
        for i=1,math.min(#errs,6) do lines[#lines+1]="• "..S.errorText(errs[i]) end
        return nil,table.concat(lines,"\n")
    end
    local items,notes=#(clean.items or {}),0
    for p,page in ipairs(clean.pages) do
        notes=notes+#page.notes
        if p>1 then items=items+#page.items end
    end
    if not S.workspaceRoom() then return nil,T("IMP_WS_FULL",S.MAX_WORKSPACES) end
    -- on success validate returns the own component definitions as second value
    return {workspace=clean,components=detail},T("IMP_WORKSPACE",clean.name or "Workspace",#clean.pages,items,notes,#detail)..S.leftOut(left)
end
function S.SaveImport(result,target)
    if not result.workspace then return baseSave(result,target) end
    if not S.workspaceRoom() then return {},T("IMP_WS_FULL",S.MAX_WORKSPACES) end
    local clean=L().install(result.workspace,result.components)
    if not clean then return {} end
    local dest=S.addWorkspace(clean.name)
    if not dest then return {} end
    for k,v in pairs(clean) do if k~="id" then dest[k]=v end end
    if ns.Diag then ns.Diag.info("workspace","imported workspace with %d page(s)",#clean.pages) end
    S.RefreshTabs()
    S.Select("workspace")
    refresh()
    return {dest.id},T("IMP_WS_DONE",clean.name or S.workspaceName(dest,#S.workspaceState().workspaces))
end
