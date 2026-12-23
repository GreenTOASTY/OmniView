local _,ns=...
-- R4-04 (13.12.2026, draft 4 agreed with the owner, ENTWURF_SPEICHERSEITE.md): page "Storage" in three
-- states. A: with Companion (verdict, tiles, safety net, the way of the data, what takes the space,
-- forecast, files, questions). B: without Companion (decision keep / remove the oldest, Companion offer,
-- safety net, forecast, what takes the space). C: paused at 99 % without Companion (two ways out).
-- "Occupied space in the game file" is StorageGuard.status().share (load limit or size, see Forecast).
local S=ns.UI.Standalone
local L=ns.Locale
local F=ns.Forecast
local function T(key,...) return L.get(key,...) end

local TEXT={
    de={
        ST_SUB="Datennutzung, Auslastung und Sicherheitsnetz von OmniView",
        ST_OV_TITLE="OmniView – Speicherbelegung",
        ST_OV_USED="belegt",
        ST_OV_OF="%s von %s",
        ST_OV_VALUES="%s Werte",ST_OV_OFV="%s von %s Werten",
        ST_OV_L1="Belegt: %s",
        ST_OV_L2="Frei: %s",
        ST_OV_L3="Gesamt: %s",
        ST_OV_BASIS_slots="Maßgeblich ist die Zahl verschiedener Werte: Mehr als 262.143 lädt das Spiel nicht. Die Datei ist gerade %s groß; größere Dateien können länger laden und speichern.",
        ST_OV_RAM="ARBEITSSPEICHER GERADE JETZT",
        ST_C_CORE="OmniView selbst",
        ST_C_HISTORY="Verlauf",
        ST_C_CHAT="Chat",
        ST_C_LOG="Kampflog",
        ST_C_PC="PC frei",
        ST_C_CLEAN="Letzte Bereinigung",
        ST_C_NONE_YET="noch keine",
        ST_C_AFTER="nach dem Kampf",
        ST_TREND="Verlauf (7 Tage)",
        ST_TREND_WAIT="OmniView merkt sich ab jetzt jeden Tag den höchsten Stand. Ab zwei Tagen erscheint hier die Kurve.",
        ST_PATH_GAME="World of Warcraft\\_forever_\\WTF\\Account\\(dein Konto)\\SavedVariables",
        ST_PATH_AT="Ort: %s",
        ST_PATH_UNKNOWN="Ort: Der nächste Lauf des Companion trägt ihn hier ein.",
        ST_FILES_REST="Dazu kommen Programm, Add-on und Berichte mit %s. In der Summe sind sie enthalten.",
        ST_CMP_TITLE="Wofür ist der Companion da?",
        ST_CMP_EYEBROW="MIT UND OHNE COMPANION",
        ST_CMP_TEXT="OmniView läuft auch allein. Der Companion ist ein Windows-Programm, das außerhalb des Spiels sichert, aufräumt und das Kampflog auswertet. Beides darf ein Add-on nicht.",
        ST_CMP_6="Workspace, HUD, Karte, Teilen",
        ST_CMP_6A="alles nutzbar",
        ST_CMP_6C="alles nutzbar",
        TIP_ST_FILE_saves="Die Speicherdateien des Spiels für OmniView (SavedVariables) samt Sicherungskopien. Das Spiel lädt sie bei jedem Login.",
        TIP_ST_FILE_historyBytes="Dateien, die der Companion für die Anzeige im Spiel schreibt: ältere Ereignisse, Ergebnisse aus dem Kampflog und Farmwerte. Das Spiel lädt sie erst, wenn du sie ansiehst.",
        TIP_ST_FILE_accountBytes="Die eine Datei, die für alle deine Charaktere gilt und in die OmniView gerade schreibt. Nur sie hat eine Grenze.",
        TIP_ST_FILE_archiveBytes="Vom Companion dauerhaft ausgelagerte Ereignisse außerhalb des Spiels. Belastet die Spieldatei nicht.",
        TIP_ST_FILE_vault="Zweite Sicherung des Archivs, die der Companion zusätzlich pflegt.",
        TIP_ST_FILE_combat="Das Kampfprotokoll des Spiels (WoWCombatLog.txt), entsteht mit /combatlog. Der Companion liest es offline.",
        TIP_ST_FILE_combatCache="Vom Companion schon gelesene Teile des Kampfprotokolls, damit er nicht alles neu lesen muss.",
        TIP_ST_FILE_sqlite="Datenbank des Companion für schnelle Auswertungen außerhalb des Spiels.",
        TIP_ST_FILE_zipBytes="Gepackte Datenbanken, die du erstellt hast, z. B. zum Weitergeben.",
        TIP_ST_FILE_textBytes="Textdateien für eine KI, die du exportiert hast.",
        TIP_ST_FILE_combatArchive="Gepackte, geprüfte Kopien der Kampfprotokolle.",
        TIP_ST_FILE_backupBytes="Alles Übrige im Sicherungsordner, z. B. Sicherungen vor einer Installation.",


        TIP_ST_KEEP="Nichts wird gelöscht. Wird die Spieldatei voll, zeichnet OmniView schrittweise weniger auf.",
        TIP_ST_OLD="Wird die Spieldatei voll, löscht OmniView die ältesten Einträge, damit Neues Platz hat.",
        TIP_ST_THRESHOLD="Ab dieser Füllung der Spieldatei wird mit dem Löschen der ältesten Daten begonnen.",
        TIP_ST_TO_RECORDING="Öffnet die Aufzeichnung. Dort schaltest du ab, was viel Platz braucht.",
        TIP_ST_TOPIC="Klappt das Thema auf oder zu. Darin stehen seine Datenarten und Einstellungen, die Platz sparen.",
        ST_P_MOVE="Wie oft deine Position gespeichert wird",ST_P_MOVE_T="Seltener spart am meisten. Dafür werden Wege auf der Karte eckiger und Strecken ungenauer.",
        ST_P_GAP="Wann eine neue Begegnung zählt",ST_P_GAP_T="Kommt ein Spieler innerhalb dieser Zeit wieder in Sicht, bleibt es dieselbe Begegnung. Gemessen spart eine Minute etwa ein Fünftel, fünf Minuten ein Drittel der Begegnungen. Dafür fehlen kurze Pausen dazwischen.",
        ST_P_GAP_10="nach 10 Sekunden",ST_P_GAP_60="nach 1 Minute",ST_P_GAP_300="nach 5 Minuten",
        ST_P_CROWD="Was um dich herum erfasst wird",
        ST_P_QUERY="Wie oft OmniView nachfragt",ST_P_QUERY_T="Werte, die das Spiel nur auf Nachfrage nennt. Seltener spart etwa ein Fünftel davon. Dafür fehlen Zwischenstände.",
        ST_P_QUERY_0="laufend",ST_P_QUERY_300="alle 5 Minuten",ST_P_QUERY_1800="alle 30 Minuten",
        ST_P_STD="%s (Standard)",ST_P_KINDS="Datenarten in diesem Thema",ST_P_KINDS_T="Ohne Haken wird diese Datenart nicht mehr aufgezeichnet. Gespeichertes bleibt erhalten.",
        ST_P_REST="%d weitere, zusammen %s. Alle stehen auf der Seite „Aufzeichnung“.",ST_P_FIXED="%s (immer an)",
        TIP_ST_KIND="Haken gesetzt: wird aufgezeichnet. Ohne Haken kommt davon nichts Neues dazu. Daten, die darauf aufbauen, fehlen dann auch.",
        TIP_ST_CHOICE="Gilt sofort für neue Daten. Was schon gespeichert ist, bleibt, wie es ist.",
        TIP_ST_MORE="Wechselt zwischen den Themen und der Liste jeder einzelnen Datenart.",
        TIP_ST_FC_HOURS="Wie viele Stunden du am Tag spielst. Daraus schätzt OmniView, wann die Spieldatei voll ist.",
        TIP_ST_C_HOW="Wie viele Stunden der ältesten Aufzeichnung gelöscht werden sollen.",
        TIP_ST_C_AUTO="Löscht künftig selbst die ältesten Daten, sobald die gewählte Größe erreicht ist.",
        TIP_ST_C_BUTTON="Löscht die gewählte Menge ältester Daten endgültig. Vorher kommt eine Rückfrage.",
        ST_TITLE="Speicher",

        ST_CHIP_ON="Companion läuft gerade nicht",ST_CHIP_OFF="Kein Companion gefunden",ST_CHIP_RUN="Companion läuft · geprüft %s",
        ST_CHIP_TIP="Der Companion hinterlegt alle zwei Minuten ein Lebenszeichen. OmniView liest es beim Einloggen, bei /reload und einige Male beim Öffnen dieser Seite, nie im Kampf. Gerade gestartet oder beendet? Nach /reload stimmt die Anzeige sicher.",





        ST_COUNTING="Wird gerade gezählt …",
        ST_V_OK="Alles in Ordnung",ST_V_OK_TEXT="Es ist reichlich Platz, OmniView zeichnet alles auf. Letzter Archivabgleich: %s. Du musst nichts tun.",
        ST_V_OK_NOTIME="Es ist reichlich Platz, OmniView zeichnet alles auf. Der Companion räumt nach dem Spielen auf. Du musst nichts tun.",
        ST_V_TIGHT="Es wird eng",ST_V_TIGHT_A="OmniView zeichnet weniger auf. Beende WoW und starte den Companion, um ältere Abschnitte zu archivieren.",
        ST_V_PAUSE="Aufzeichnung pausiert",ST_V_PAUSE_A="Beende WoW und starte den Companion. Nach geprüfter Archivierung kann OmniView beim nächsten Start Platz schaffen.",
        ST_V_FEWER="Läuft, aber der Platz wird weniger",
        ST_V_FEWER_TEXT="Ohne Companion wird nie aufgeräumt. Bei deinem Spielverhalten wird es in etwa %s Spielstunden eng. Was dann passiert, entscheidest du direkt hier drunter.",
        ST_V_SAVE="Sparmodus aktiv",ST_V_SAVE_TEXT="Der Platz wird knapp, OmniView zeichnet weniger auf. Bis zur Pause bleiben etwa %s Spielstunden. Hier drunter kannst du das ändern.",
        ST_V_TRIM="Läuft, alte Daten werden gelöscht",ST_V_TRIM_TEXT="Ab %d %% der geschätzten Größenreserve entfernt OmniView alte Daten endgültig. Das entspricht derzeit etwa %s Spielstunden im Journal.",
        ST_V_PAUSED_TEXT="Die Spieldatei ist zu %d %% belegt. Alles Gespeicherte ist sicher und weiter sichtbar, aber seit %s wird nichts Neues mehr festgehalten.",
        ST_V_PAUSED_RIGHT="Damit WoW die Datei weiter laden kann, nimmt OmniView gerade nichts mehr auf. Damit es weitergeht, muss Platz frei werden. Dafür gibt es zwei Wege.",
        ST_TO_RECORDING="Aufzeichnung anpassen",
        ST_TILE_FILE="In der Spieldatei",ST_TILE_FILE_TEXT="%s Ereignisse",ST_TILE_REACH="Im Spiel abrufbar",ST_TILE_REACH_VALUE="seit %s",
        ST_PAST_TITLE="Wie weit der Verlauf im Spiel zurückreicht",
        ST_PAST_ALL="Der ganze Verlauf ist geladen: %s Ereignisse.",
        ST_PAST_PART="Geladen sind die neuesten %s von %s Ereignissen, seit %s.",
        ST_PAST_OLDER="Älteres als %s liegt vollständig im Archiv auf deinem PC und steht in den Exporten des Companion.",
        ST_PAST_TEXT="Mehr Ereignisse zeigen einen längeren Zeitraum, brauchen aber mehr Arbeitsspeicher und nach dem Einloggen länger. Als Faustregel: 1.000.000 Ereignisse belegen etwa 150 MB. * ist die Voreinstellung.",
        TIP_ST_PAST="So viele Ereignisse aus dem Verlauf lädt das Spiel höchstens. Es geht nichts verloren; du kannst jederzeit umstellen.",
        ST_TILE_REACH_TEXT="Spieldatei und Verlauf zusammen",ST_TILE_SAFE="Sicher archiviert",ST_TILE_SAFE_TEXT="Ereignisse auf deinem PC",
        ST_TILE_LOG="Kampflog zusammengeführt",ST_TILE_LOG_VALUE="%s Sitzungen",ST_TILE_LOG_TEXT="Treffer, Tode und Kills ergänzt",ST_TILE_LOG_NONE="noch nichts",
        ST_SPAN_DAYS="letzte %d Tage",ST_SPAN_WEEKS="letzte %d Wochen",ST_SPAN_MONTHS="letzte %d Monate",ST_SPAN_TODAY="heute",
        ST_NET_EYEBROW="SICHERHEITSNETZ",ST_NET_TITLE="Was passiert, wenn der Platz knapp wird?",
        ST_NET_TEXT="OmniView lässt die Datei nie überlaufen. Je weniger Platz frei ist, desto weniger zeichnet es auf, bis es ganz kurz vor der Grenze anhält. Was schon gespeichert ist, bleibt dabei immer erhalten.",
        ST_HERE="du bist hier",ST_RECORDS="Zeichnet auf: %s",
        ST_NET_1R="bis 90 %",ST_NET_1N="Normalbetrieb",ST_NET_1W="alles",ST_NET_1T="Jeder Datentyp, den du eingeschaltet hast.",
        ST_NET_2R="90 bis 97 %",ST_NET_2N="Sparmodus",ST_NET_2W="das Wichtigste",ST_NET_2T="Quests, Beute und Gold laufen weiter. Laufwege und Kampfdetails pausieren.",
        ST_NET_3R="97 bis 99 %",ST_NET_3N="Notmodus",ST_NET_3W="das Nötigste",ST_NET_3T="Nur, was OmniView selbst zum Funktionieren braucht.",
        ST_NET_4R="ab 99 %",ST_NET_4N="Pause",ST_NET_4W="nichts",ST_NET_4T="So wird die Grenze nie erreicht. Gespeichertes bleibt erhalten.",
        ST_NET_NOTE_A="Mit Companion kommst du da praktisch nie hin. Er räumt nach jedem Spielen auf, der Platz wird wieder frei, und OmniView zeichnet sofort wieder alles auf. Zusätzlich packt OmniView ältere Abschnitte selbst platzsparend zusammen.",
        ST_NET_THEN="Und dann, ohne Companion?",ST_NET_THEN_TEXT="OmniView bleibt in der Pause. Alles Gespeicherte kannst du weiter ansehen, Neues wird nicht festgehalten. Weiter geht es, wenn du oben auf „Älteste Daten löschen“ wechselst oder einmalig Platz schaffst.",
        ST_NET_WITH="Mit Companion",ST_NET_WITH_TEXT="Er räumt nach dem nächsten Spielen auf, der Platz wird frei und OmniView zeichnet sofort wieder alles auf. Auch wenn du ihn erst bei 99 % installierst.",
        ST_NET_T1R="bis %d %%",ST_NET_T1T="Jeder Datentyp, den du eingeschaltet hast.",ST_NET_T2R="ab %d %%",ST_NET_T2N="Platz wird freigehalten",
        ST_NET_T2T="Die ältesten Daten fallen endgültig weg, damit Neues Platz hat.",
        ST_PATH_EYEBROW="SO FUNKTIONIERT'S",ST_PATH_TITLE="Der Weg deiner Daten",
        ST_PATH_TEXT="Neues landet zuerst in der Spieldatei. Nach dem Spielen sichert der Companion Älteres auf deinem PC und gibt es dem Spiel als Verlauf zurück. Der Verlauf ist eine eigene Datei und nimmt der Spieldatei keinen Platz weg.",
        ST_PATH_1="1 · Du spielst",ST_PATH_1T="OmniView zeichnet Quests, Beute, Gold, Kämpfe und Wege auf.",
        ST_PATH_2="2 · Spieldatei",ST_PATH_2T="Die neuesten Daten. Hat begrenzten Platz.",
        ST_PATH_3="3 · Companion",ST_PATH_3T="Läuft nach Spielende. Sichert und verbindet alles mit dem Kampflog des Spiels.",
        ST_PATH_4="4 · Archiv",ST_PATH_4T="Alles, vollständig und geprüft, auf deinem PC.",
        ST_PATH_5="5 · Verlauf im Spiel",ST_PATH_5T="Älteres, nur zum Ansehen. Ohne Platzgrenze für die Spieldatei.",
        ST_PATH_WHY="Warum ein eigenes Programm? WoW erlaubt Add-ons weder, Dateien zu schreiben, noch das Kampflog zu lesen. Der Companion erledigt das außerhalb, rein lokal und ohne ins Spiel einzugreifen. Mit der Einstellung „Mit Windows starten“ läuft er im Hintergrund; im Spiel musst du dafür nichts anklicken.",
        ST_USE_EYEBROW="LETZTE 30 TAGE",ST_USE_TITLE="Was belegt den Platz?",
        ST_USE_TEXT_A="So viel Platz hat jedes Thema gebraucht, das größte zuerst. Älteres packt OmniView zusammen; es belegt dann viel weniger. Du musst nichts ändern. Klick auf ein Thema, um es aufzuklappen.",
        ST_USE_TEXT_B="So viel Platz hat jedes Thema gebraucht, das größte zuerst. Wird es ohne Companion eng, klick auf ein großes Thema: Dort stellst du ein, wie genau es aufgezeichnet wird.",
        ST_USE_ALL="jede Datenart",ST_USE_LESS="nach Thema",ST_USE_EMPTY="Noch keine Daten aus den letzten 30 Tagen.",
        ST_CHIP_HUNGRY="platzhungrig",ST_CHIP_MID="mittel",ST_CHIP_LOW="sparsam",
        ST_FC_EYEBROW="BLICK NACH VORN",ST_FC_TITLE="Wie entwickelt sich der belegte Platz?",

        ST_FC_TEXT_B="Größe deiner Spieldatei bei gleicher Spielweise, mit und ohne Companion.",

        ST_FC_WITHOUT_NEVER="Bleibt im gezeigten Zeitraum unter 90 %.",
        ST_FC_NOW_B="So wie jetzt (du)",ST_FC_NOW_B_T="Eng wird es in etwa %s bzw. %s Spielstunden.",ST_FC_NOW_TRIM_T="Bleibt um %d %%, weil OmniView das Älteste löscht.",
        ST_FC_WITH_B="Mit Companion",ST_FC_WITH_B_T="Fällt nach dem ersten Lauf auf etwa %d %% und bleibt dort.",
        ST_FC_BASIS="Berechnet aus deinen %d Spieltagen. Wird mit jedem Tag genauer.",ST_FC_BASIS_DEFAULT="Noch zu wenig eigene Daten: OmniView rechnet mit Standardwerten.",
        ST_FC_HOURS="Angenommene Spielzeit pro Tag",ST_FC_AUTO="automatisch",ST_FC_ZONE="ab 90 % wird es eng",
        ST_H_0="heute",ST_H_30="1 Monat",ST_H_90="3 Monate",ST_H_182="6 Monate",ST_H_365="1 Jahr",ST_H_730="2 Jahre",
        ST_IN_DAYS="%d Tagen",ST_IN_MONTHS="%d Monaten",ST_IN_YEAR="einem Jahr",ST_IN_YEARS="%d Jahren",
        ST_FILES_EYEBROW="AUF DEINEM RECHNER",ST_FILES_TITLE="Wo deine Daten liegen",
        ST_FILES_TEXT="Gemessen vom Companion am %s. Einige Inhalte liegen bewusst doppelt, als zusätzliche Sicherheit.",
        ST_FILES_NONE="Noch keine Messung. Nach dem nächsten Lauf des Companions erscheint sie hier.",
        ST_DISK="≈ %s",ST_DISK_TEXT="auf der Festplatte",
        ST_G_GAME="Spieldateien",ST_G_GAME_T="Das lädt WoW. Nur die aktuelle Datei kann voll werden.",ST_G_ARCHIVE="Dein Archiv",ST_G_ARCHIVE_T="Geprüfte Kopien früherer Spielstände.",
        ST_G_RAW="Rohdaten & Auswertungen",ST_G_RAW_T="Arbeitsdateien, lassen sich neu erzeugen.",
        ST_FILE_accountBytes="davon die aktuelle Datei",ST_FILE_saves="Speicherdateien von OmniView",ST_FILE_historyBytes="Verlauf, Kampflog, Farmwerte",ST_FILE_archiveBytes="Journal-Archiv",ST_FILE_vault="Gemeinsame Sicherung",
        ST_FILE_combat="Kampflog im Spielordner",ST_FILE_combatCache="Kampflog-Zwischenspeicher",ST_FILE_sqlite="SQLite-Auswertungen",ST_FILE_zipBytes="ZIP-Exporte",
        ST_FILE_textBytes="KI-Textexporte",ST_FILE_combatArchive="Kampflog-Archiv",ST_FILE_backupBytes="Weitere Sicherungen",





        ST_FAQ_EYEBROW="HÄUFIGE FRAGEN",ST_FAQ_TITLE="Kurz erklärt",
        ST_Q1="Macht eine vollere Spieldatei das Spiel langsamer?",ST_A1="Wie lange Laden und Speichern bei großen gepackten Dateien dauern, ist noch offen. Zu viele verschiedene Werte können das Laden der ganzen Accountdatei verhindern. Dann fehlen auch Einstellungen, Arbeitsbereiche und noch nicht archivierte Ereignisse.",
        ST_Q2="Was passiert, wenn die Datei voll ist?",ST_A2="Ab 90 % zeichnet OmniView weniger auf, ab 97 % nur das Nötigste und ab 99 % pausiert es. Beende WoW und starte den Companion. Nach geprüfter Archivierung kann OmniView beim nächsten Start Platz schaffen.",
        ST_Q3="Was ist der Unterschied zwischen Spieldatei und Verlauf?",ST_A3="Die Spieldatei enthält die neuesten Daten und hat begrenzten Platz. Der Verlauf ist eine eigene Datei, die der Companion aus dem Archiv schreibt: Älteres, nur zum Ansehen, ohne der Spieldatei Platz wegzunehmen. In Workspace und HUD merkst du keinen Unterschied. Nur der KI-Export im Spiel nimmt ausschließlich die Spieldatei; für Älteres gibt es den Export im Companion.",
        ST_Q4="Löscht OmniView jemals Daten?",ST_A4="Mit Companion nie endgültig: Er sichert alles auf deinem PC, erst danach verlässt Älteres die Spieldatei. Ohne Companion nur, wenn du es selbst wählst („Älteste Daten löschen“).",
        ST_Q5="Was passiert, wenn der Companion mal nicht läuft?",ST_A5="Nichts geht verloren. OmniView zeichnet weiter auf, bis es eng wird, und schaltet dann stufenweise herunter. Beim nächsten Lauf räumt der Companion auf, und alles läuft wieder normal.",
        ST_DEC_EYEBROW="DEINE ENTSCHEIDUNG",ST_DEC_TITLE="Was soll passieren, wenn der Platz knapp wird?",
        ST_DEC_TEXT="Ohne Companion kann OmniView nur Platz schaffen, indem es etwas wegwirft. Du entscheidest, was dir wichtiger ist: alte Daten oder neue.",
        ST_KEEP="Alles behalten",ST_KEEP_TEXT="Nichts wird gelöscht. Wird es eng, zeichnet OmniView immer weniger auf und pausiert am Ende.",ST_KEEP_EST="Noch ≈ %s Spielstunden bis zur Pause",
        ST_OLD="Älteste Daten löschen",ST_OLD_TEXT="Ab der gewählten Größe löscht OmniView die ältesten Abschnitte endgültig. Die Werte-Grenze bleibt aktiv.",
        ST_OLD_EST="Du behältst immer die letzten ≈ %s Spielstunden, bei deinen ~%s h am Tag rund %s Tage.",ST_OLD_AT="Löschen ab %d %% belegt",ST_OLD_RECOMMENDED="%d %% · Standard",
        ST_OLD_WARN="Gelöschtes ist endgültig weg. Mit dem Companion würde es gesichert.",
        ST_DEC_BASIS="Schätzung aus deinen %d Spieltagen, etwa %s %% Platz pro Spielstunde.",ST_DEC_DEFAULT="Solange es zu wenige eigene Daten gibt, rechnet OmniView mit Standardwerten (etwa %s %% pro Spielstunde).",
        ST_AD_EYEBROW="EMPFOHLEN",ST_AD_TITLE="Hol dir den OmniView Companion",
        ST_AD_TEXT="Ein kleines Programm für Windows, das nach dem Spielen im Hintergrund aufräumt. Damit bekommst du den vollen Funktionsumfang von OmniView, und die Spieldatei bleibt dauerhaft leicht.",
        ST_AD_LINK="Download-Link anzeigen",ST_AD_LINK_NOTE="WoW lässt Add-ons keine Webseiten öffnen. Du bekommst den Link zum Kopieren.",
        ST_CMP_HEAD="Was du bekommst",ST_CMP_ADDON="Nur Add-on",ST_CMP_COMP="Mit Companion",
        ST_CMP_1="Vollständige Aufzeichnung",ST_CMP_1A="bis 90 %, dann immer weniger, ab 99 % gar nichts mehr",ST_CMP_1C="weiter alles, solange der Companion regelmäßig läuft",
        ST_CMP_2="Alte Daten im Spiel",ST_CMP_2A="nur, was in die Spieldatei passt",ST_CMP_2C="alles, über den Verlauf",
        ST_CMP_3="Kampflog-Auswertung",ST_CMP_3A="nicht möglich, WoW sperrt den Zugriff",ST_CMP_3C="Treffer, Tode und Kills ergänzt",
        ST_CMP_4="Sicherung außerhalb des Spiels",ST_CMP_4A="nur die Sicherungskopie des Spiels",ST_CMP_4C="geprüftes Archiv auf deinem PC",
        ST_CMP_5="Export für KI und Auswertung",ST_CMP_5A="Kopieren bis 4 MB",ST_CMP_5C="alles als Datei, auch SQLite",
        ST_STEP_1="Herunterladen",ST_STEP_1T="Link kopieren und im Browser öffnen.",ST_STEP_2="Einmal starten",ST_STEP_2T="Er findet WoW und deine Spieldateien selbst.",
        ST_STEP_3="Fertig",ST_STEP_3T="Ab jetzt läuft er nach jedem Spielen automatisch.",
        ST_TRUST_1="rein lokal, nichts geht ins Internet",ST_TRUST_2="liest nur Dateien",ST_TRUST_3="greift nie ins laufende Spiel ein",ST_TRUST_4="ändert nie deine Spieldatei direkt",
        ST_C_GET="Companion holen",ST_C_GET_CHIP="empfohlen · nichts geht verloren",
        ST_C_GET_TEXT="Er sichert die älteren Daten auf deinem PC, statt sie zu löschen. Nach dem ersten Lauf ist der Platz wieder frei, und OmniView zeichnet sofort wieder alles auf. Im Spiel siehst du das Alte weiter über den Verlauf.",
        ST_C_GET_TIME="Dauer: einmal installieren, danach läuft er nach jedem Spielen von selbst.",
        ST_C_DEL="Älteste Daten löschen",ST_C_DEL_CHIP="sofort · im Spiel",ST_C_DEL_TEXT="OmniView löscht die ältesten Einträge endgültig und macht so Platz für Neues.",
        ST_C_HOW="Wie viel Platz schaffen?",ST_C_HOURS="Platz für ≈ %d Spielstunden (löscht bis %s)",ST_C_HOURS_NODATE="Platz für ≈ %d Spielstunden",
        ST_C_AUTO="Künftig die ältesten Daten ab der gewählten Größe automatisch löschen. Eine Pause bleibt bei zu vielen Werten möglich.",
        ST_C_WARN="Gelöschtes kann nicht wiederhergestellt werden.",ST_C_BUTTON="Älteste Daten löschen …",
        ST_C_CONFIRM="Wirklich die ältesten Daten bis %s endgültig löschen (Platz für etwa %d Spielstunden)? Das kann nicht rückgängig gemacht werden.",
        ST_C_DONE="%s Ereignisse gelöscht.",ST_C_NONE="Es gibt nichts Älteres, das gelöscht werden kann.",
        ST_C_FOOT="Der Knopf fragt vor dem Löschen noch einmal nach und nennt genau, welcher Zeitraum wegfällt. Nichts zu tun ist auch in Ordnung: Dann bleibt alles, wie es ist, und OmniView wartet.",
        ST_TODAY="heute um %s",ST_YESTERDAY="gestern um %s",ST_DATE="am %s",
    },
    en={
        ST_SUB="Data usage, load and safety net of OmniView",
        ST_OV_TITLE="OmniView – storage usage",
        ST_OV_USED="used",
        ST_OV_OF="%s of %s",
        ST_OV_VALUES="%s values",ST_OV_OFV="%s of %s values",
        ST_OV_L1="Used: %s",
        ST_OV_L2="Free: %s",
        ST_OV_L3="Total: %s",
        ST_OV_BASIS_slots="What counts is the number of distinct values: the game does not load more than 262,143. The file is %s right now; larger files may take longer to load and save.",
        ST_OV_RAM="MEMORY (RAM) RIGHT NOW",
        ST_C_CORE="OmniView itself",
        ST_C_HISTORY="History",
        ST_C_CHAT="Chat",
        ST_C_LOG="Combat log",
        ST_C_PC="PC free",
        ST_C_CLEAN="Last cleanup",
        ST_C_NONE_YET="none yet",
        ST_C_AFTER="after combat",
        ST_TREND="History (7 days)",
        ST_TREND_WAIT="From now on OmniView keeps the highest level of every day. The curve appears here after two days.",
        ST_PATH_GAME="World of Warcraft\\_forever_\\WTF\\Account\\(your account)\\SavedVariables",
        ST_PATH_AT="Location: %s",
        ST_PATH_UNKNOWN="Location: the next run of the Companion adds it here.",
        ST_FILES_REST="Program, add-on and reports add another %s. They are included in the total.",
        ST_CMP_TITLE="What is the Companion for?",
        ST_CMP_EYEBROW="WITH AND WITHOUT THE COMPANION",
        ST_CMP_TEXT="OmniView also works alone. The Companion is a Windows program that backs up, cleans up and evaluates the combat log outside the game. An add-on is not allowed to do either.",
        ST_CMP_6="Workspace, HUD, map, sharing",
        ST_CMP_6A="fully usable",
        ST_CMP_6C="fully usable",
        TIP_ST_FILE_saves="The game's save files for OmniView (SavedVariables) with backup copies. The game loads them at every login.",
        TIP_ST_FILE_historyBytes="Files the Companion writes for display in the game: older events, results from the combat log and farm values. The game loads them only when you look at them.",
        TIP_ST_FILE_accountBytes="The one file shared by all your characters that OmniView writes to right now. Only this one has a limit.",
        TIP_ST_FILE_archiveBytes="Events the Companion moved out of the game for good. They do not weigh on the game file.",
        TIP_ST_FILE_vault="A second backup of the archive the Companion keeps as well.",
        TIP_ST_FILE_combat="The game's combat log (WoWCombatLog.txt), written with /combatlog. The Companion reads it offline.",
        TIP_ST_FILE_combatCache="Parts of the combat log the Companion already read, so it need not read everything again.",
        TIP_ST_FILE_sqlite="The Companion's database for fast analysis outside the game.",
        TIP_ST_FILE_zipBytes="Packed databases you created, e.g. to pass on.",
        TIP_ST_FILE_textBytes="Text files for an AI that you exported.",
        TIP_ST_FILE_combatArchive="Packed, verified copies of the combat logs.",
        TIP_ST_FILE_backupBytes="Everything else in the backup folder, e.g. backups made before an installation.",


        TIP_ST_KEEP="Nothing is deleted. When the game file fills up, OmniView records less step by step.",
        TIP_ST_OLD="When the game file fills up, OmniView removes the oldest entries to make room.",
        TIP_ST_THRESHOLD="From this fill level of the game file the oldest data is removed.",
        TIP_ST_TO_RECORDING="Opens the recording page, where you switch off what takes much room.",
        TIP_ST_TOPIC="Unfolds or folds the topic. It holds its kinds of data and settings that save space.",
        ST_P_MOVE="How often your position is saved",ST_P_MOVE_T="Less often saves the most. In return, trails on the map get angular and distances less exact.",
        ST_P_GAP="When a new encounter counts",ST_P_GAP_T="If a player comes back into view within this time, it stays the same encounter. Measured, one minute saves about a fifth and five minutes a third of the encounters. In return, short breaks in between are missing.",
        ST_P_GAP_10="after 10 seconds",ST_P_GAP_60="after 1 minute",ST_P_GAP_300="after 5 minutes",
        ST_P_CROWD="What is recorded around you",
        ST_P_QUERY="How often OmniView asks",ST_P_QUERY_T="Values the game only gives when asked. Less often saves about a fifth of them. In return, values in between are missing.",
        ST_P_QUERY_0="all the time",ST_P_QUERY_300="every 5 minutes",ST_P_QUERY_1800="every 30 minutes",
        ST_P_STD="%s (default)",ST_P_KINDS="Kinds of data in this topic",ST_P_KINDS_T="Without the check, this kind of data is no longer recorded. Stored data is kept.",
        ST_P_REST="%d more, %s together. All are on the \"Recording\" page.",ST_P_FIXED="%s (always on)",
        TIP_ST_KIND="Checked: recorded. Without the check nothing new is added. Data that builds on it is then missing too.",
        TIP_ST_CHOICE="Applies at once to new data. What is stored stays as it is.",
        TIP_ST_MORE="Switches between the topics and the list of every single kind of data.",
        TIP_ST_FC_HOURS="How many hours a day you play. OmniView estimates from it when the game file will be full.",
        TIP_ST_C_HOW="How many hours of the oldest recording to remove.",
        TIP_ST_C_AUTO="From now on removes the oldest data itself once the chosen size is reached.",
        TIP_ST_C_BUTTON="Removes the chosen amount of oldest data for good. You are asked first.",
        ST_TITLE="Storage",

        ST_CHIP_ON="Companion is not running",ST_CHIP_OFF="No Companion found",ST_CHIP_RUN="Companion running · checked %s",
        ST_CHIP_TIP="The Companion leaves a sign of life every two minutes. OmniView reads it at login, on /reload and a few times when this page opens, never in combat. Just started or closed it? After /reload the display is certain.",





        ST_COUNTING="Counting …",
        ST_V_OK="All good",ST_V_OK_TEXT="There is plenty of room, OmniView records everything. Last archive update: %s. You do not have to do anything.",
        ST_V_OK_NOTIME="There is plenty of room, OmniView records everything. The Companion cleans up after playing. You do not have to do anything.",
        ST_V_TIGHT="Getting tight",ST_V_TIGHT_A="OmniView is recording less. Close WoW and run the Companion to archive older sections.",
        ST_V_PAUSE="Recording paused",ST_V_PAUSE_A="Close WoW and run the Companion. After the archive is verified, OmniView can free space on the next launch.",
        ST_V_FEWER="Running, but room is shrinking",
        ST_V_FEWER_TEXT="Without the Companion nothing is ever cleaned up. With the way you play it gets tight in about %s play hours. What happens then is up to you, right below.",
        ST_V_SAVE="Saving mode on",ST_V_SAVE_TEXT="Room is getting short, OmniView records less. About %s play hours remain until the pause. You can change that below.",
        ST_V_TRIM="Running, old data is removed",ST_V_TRIM_TEXT="At %d %% of the estimated size allowance, OmniView permanently removes older data. The journal currently holds about %s hours at that threshold.",
        ST_V_PAUSED_TEXT="The game file is %d %% occupied. Everything stored is safe and still visible, but since %s nothing new has been kept.",
        ST_V_PAUSED_RIGHT="So that WoW can still load the file, OmniView records nothing right now. To continue, room has to be made. There are two ways.",
        ST_TO_RECORDING="Adjust recording",
        ST_TILE_FILE="In the game file",ST_TILE_FILE_TEXT="%s events",ST_TILE_REACH="Available in the game",ST_TILE_REACH_VALUE="since %s",
        ST_PAST_TITLE="How far the history in the game reaches back",
        ST_PAST_ALL="The whole history is loaded: %s events.",
        ST_PAST_PART="The newest %s of %s events are loaded, since %s.",
        ST_PAST_OLDER="Everything older than %s is kept completely in the archive on your PC and is part of the Companion's exports.",
        ST_PAST_TEXT="More events show a longer period but need more memory and more time after login. As a rule of thumb, 1,000,000 events take about 150 MB. * is the default.",
        TIP_ST_PAST="The game loads at most this many events from the history. Nothing is lost, and you can change this at any time.",
        ST_TILE_REACH_TEXT="Game file and history together",ST_TILE_SAFE="Safely archived",ST_TILE_SAFE_TEXT="events on your PC",
        ST_TILE_LOG="Combat log merged",ST_TILE_LOG_VALUE="%s sessions",ST_TILE_LOG_TEXT="Hits, deaths and kills added",ST_TILE_LOG_NONE="nothing yet",
        ST_SPAN_DAYS="last %d days",ST_SPAN_WEEKS="last %d weeks",ST_SPAN_MONTHS="last %d months",ST_SPAN_TODAY="today",
        ST_NET_EYEBROW="SAFETY NET",ST_NET_TITLE="What happens when room gets short?",
        ST_NET_TEXT="OmniView never lets the file overflow. The less room is free, the less it records, until it stops just before the limit. What is already stored is always kept.",
        ST_HERE="you are here",ST_RECORDS="Records: %s",
        ST_NET_1R="up to 90 %",ST_NET_1N="Normal",ST_NET_1W="everything",ST_NET_1T="Every data type you switched on.",
        ST_NET_2R="90 to 97 %",ST_NET_2N="Saving mode",ST_NET_2W="the important things",ST_NET_2T="Quests, loot and gold continue. Routes and combat details pause.",
        ST_NET_3R="97 to 99 %",ST_NET_3N="Emergency mode",ST_NET_3W="the necessary",ST_NET_3T="Only what OmniView itself needs to work.",
        ST_NET_4R="from 99 %",ST_NET_4N="Pause",ST_NET_4W="nothing",ST_NET_4T="This way the limit is never reached. What is stored is kept.",
        ST_NET_NOTE_A="With the Companion you practically never get there. It cleans up after every game, room becomes free again and OmniView records everything again at once. In addition OmniView packs older sections compactly by itself.",
        ST_NET_THEN="And then, without the Companion?",ST_NET_THEN_TEXT="OmniView stays paused. You can still view everything stored, nothing new is kept. It continues when you switch to \"Remove the oldest data\" above or make room once.",
        ST_NET_WITH="With the Companion",ST_NET_WITH_TEXT="It cleans up after the next game, room becomes free and OmniView records everything again at once. Even if you install it only at 99 %.",
        ST_NET_T1R="up to %d %%",ST_NET_T1T="Every data type you switched on.",ST_NET_T2R="from %d %%",ST_NET_T2N="Room is kept free",
        ST_NET_T2T="The oldest data goes for good so new data has room.",
        ST_PATH_EYEBROW="HOW IT WORKS",ST_PATH_TITLE="The way of your data",
        ST_PATH_TEXT="New data lands in the game file first. After playing, the Companion saves older data on your PC and gives it back to the game as history. The history is a file of its own and takes no room from the game file.",
        ST_PATH_1="1 · You play",ST_PATH_1T="OmniView records quests, loot, gold, fights and routes.",
        ST_PATH_2="2 · Game file",ST_PATH_2T="The newest data. Has limited room.",
        ST_PATH_3="3 · Companion",ST_PATH_3T="Runs after the game ends. Saves and links everything with the game's combat log.",
        ST_PATH_4="4 · Archive",ST_PATH_4T="Everything, complete and checked, on your PC.",
        ST_PATH_5="5 · History in the game",ST_PATH_5T="Older data, for viewing. No room limit for the game file.",
        ST_PATH_WHY="Why a separate program? WoW allows add-ons neither to write files nor to read the combat log. The Companion does that outside, purely local and without touching the game. With \"Start with Windows\" it runs in the background; you do not have to click anything in the game.",
        ST_USE_EYEBROW="LAST 30 DAYS",ST_USE_TITLE="What takes the space?",
        ST_USE_TEXT_A="How much room each topic took, the largest first. OmniView packs older data, which then takes far less. You need not change anything. Click a topic to unfold it.",
        ST_USE_TEXT_B="How much room each topic took, the largest first. If it gets tight without the Companion, click a large topic: there you set how exactly it is recorded.",
        ST_USE_ALL="every data type",ST_USE_LESS="by topic",ST_USE_EMPTY="No data from the last 30 days yet.",
        ST_CHIP_HUNGRY="space-hungry",ST_CHIP_MID="medium",ST_CHIP_LOW="frugal",
        ST_FC_EYEBROW="LOOKING AHEAD",ST_FC_TITLE="How does the occupied space develop?",

        ST_FC_TEXT_B="Size of your game file if you keep playing the same way, with and without the Companion.",

        ST_FC_WITHOUT_NEVER="Stays below 90 % in the period shown.",
        ST_FC_NOW_B="As now (you)",ST_FC_NOW_B_T="It gets tight in about %s or %s play hours.",ST_FC_NOW_TRIM_T="Stays around %d %% because OmniView removes the oldest data.",
        ST_FC_WITH_B="With Companion",ST_FC_WITH_B_T="Drops to about %d %% after the first run and stays there.",
        ST_FC_BASIS="Calculated from your %d play days. Gets more exact every day.",ST_FC_BASIS_DEFAULT="Too little own data yet: OmniView uses default values.",
        ST_FC_HOURS="Assumed play time per day",ST_FC_AUTO="automatic",ST_FC_ZONE="from 90 % it gets tight",
        ST_H_0="today",ST_H_30="1 month",ST_H_90="3 months",ST_H_182="6 months",ST_H_365="1 year",ST_H_730="2 years",
        ST_IN_DAYS="%d days",ST_IN_MONTHS="%d months",ST_IN_YEAR="one year",ST_IN_YEARS="%d years",
        ST_FILES_EYEBROW="ON YOUR COMPUTER",ST_FILES_TITLE="Where your data is",
        ST_FILES_TEXT="Measured by the Companion on %s. Some content is kept twice on purpose, as extra safety.",
        ST_FILES_NONE="No measurement yet. It appears here after the Companion's next run.",
        ST_DISK="≈ %s",ST_DISK_TEXT="on disk",
        ST_G_GAME="Game files",ST_G_GAME_T="WoW loads these. Only the current file can fill up.",ST_G_ARCHIVE="Your archive",ST_G_ARCHIVE_T="Verified copies of previous saves.",
        ST_G_RAW="Raw data & evaluations",ST_G_RAW_T="Working files, can be created again.",
        ST_FILE_accountBytes="of which the current file",ST_FILE_saves="OmniView save files",ST_FILE_historyBytes="History, combat log, farm values",ST_FILE_archiveBytes="Journal archive",ST_FILE_vault="Shared backup",
        ST_FILE_combat="Combat log in the game folder",ST_FILE_combatCache="Combat log cache",ST_FILE_sqlite="SQLite evaluations",ST_FILE_zipBytes="ZIP exports",
        ST_FILE_textBytes="AI text exports",ST_FILE_combatArchive="Combat log archive",ST_FILE_backupBytes="Other backups",





        ST_FAQ_EYEBROW="FREQUENT QUESTIONS",ST_FAQ_TITLE="In short",
        ST_Q1="Does a fuller game file make the game slower?",ST_A1="Load and save times for large packed files are still unknown. Too many distinct values can prevent the entire account file from loading, including settings, workspaces and events not yet archived.",
        ST_Q2="What happens when the file is full?",ST_A2="OmniView records less at 90 %, only essentials at 97 % and pauses at 99 %. Close WoW and run the Companion. Once the archive is verified, OmniView can free space on the next launch.",
        ST_Q3="What is the difference between the game file and the history?",ST_A3="The game file holds the newest data and has limited room. The history is a file of its own that the Companion writes from the archive: older data, for viewing, without taking room from the game file. In the workspace and the HUD you notice no difference. Only the AI export in the game takes the game file alone; for older data there is the export in the Companion.",
        ST_Q4="Does OmniView ever delete data?",ST_A4="With the Companion never for good: it saves everything on your PC, only then older data leaves the game file. Without the Companion only if you choose it yourself (\"Remove the oldest data\").",
        ST_Q5="What happens if the Companion does not run for a while?",ST_A5="Nothing is lost. OmniView keeps recording until it gets tight and then steps down. At the next run the Companion cleans up and everything runs normally again.",
        ST_DEC_EYEBROW="YOUR DECISION",ST_DEC_TITLE="What should happen when room gets short?",
        ST_DEC_TEXT="Without the Companion OmniView can only make room by throwing something away. You decide what matters more to you: old data or new.",
        ST_KEEP="Keep everything",ST_KEEP_TEXT="Nothing is deleted. When it gets tight, OmniView records less and less and pauses at the end.",ST_KEEP_EST="About %s play hours left until the pause",
        ST_OLD="Remove the oldest data",ST_OLD_TEXT="At the selected size, OmniView permanently removes the oldest sections. The limit on distinct values still applies.",
        ST_OLD_EST="You always keep the last ≈ %s play hours; at your ~%s h a day that is about %s days.",ST_OLD_AT="Remove from %d %% occupied",ST_OLD_RECOMMENDED="%d %% · default",
        ST_OLD_WARN="What is removed is gone for good. With the Companion it would be saved.",
        ST_DEC_BASIS="Estimated from your %d play days, about %s %% room per play hour.",ST_DEC_DEFAULT="While there is too little own data, OmniView uses default values (about %s %% per play hour).",
        ST_AD_EYEBROW="RECOMMENDED",ST_AD_TITLE="Get the OmniView Companion",
        ST_AD_TEXT="A small program for Windows that cleans up in the background after playing. With it you get the full range of OmniView and the game file stays light for good.",
        ST_AD_LINK="Show download link",ST_AD_LINK_NOTE="WoW does not let add-ons open web pages. You get the link to copy.",
        ST_CMP_HEAD="What you get",ST_CMP_ADDON="Add-on only",ST_CMP_COMP="With Companion",
        ST_CMP_1="Complete recording",ST_CMP_1A="up to 90 %, then less and less, from 99 % nothing at all",ST_CMP_1C="still everything, as long as the Companion runs regularly",
        ST_CMP_2="Old data in the game",ST_CMP_2A="only what fits into the game file",ST_CMP_2C="everything, through the history",
        ST_CMP_3="Combat log evaluation",ST_CMP_3A="not possible, WoW blocks the access",ST_CMP_3C="hits, deaths and kills added",
        ST_CMP_4="Backup outside the game",ST_CMP_4A="only the game's backup copy",ST_CMP_4C="checked archive on your PC",
        ST_CMP_5="Export for AI and evaluation",ST_CMP_5A="copy up to 4 MB",ST_CMP_5C="everything as a file, SQLite too",
        ST_STEP_1="Download",ST_STEP_1T="Copy the link and open it in the browser.",ST_STEP_2="Start once",ST_STEP_2T="It finds WoW and your game files by itself.",
        ST_STEP_3="Done",ST_STEP_3T="From now on it runs after every game automatically.",
        ST_TRUST_1="purely local, nothing goes to the internet",ST_TRUST_2="only reads files",ST_TRUST_3="never touches the running game",ST_TRUST_4="never changes your game file directly",
        ST_C_GET="Get the Companion",ST_C_GET_CHIP="recommended · nothing is lost",
        ST_C_GET_TEXT="It saves the older data on your PC instead of deleting it. After the first run the room is free again and OmniView records everything again at once. In the game you still see the old data through the history.",
        ST_C_GET_TIME="Effort: install once, then it runs after every game by itself.",
        ST_C_DEL="Remove the oldest data",ST_C_DEL_CHIP="at once · in the game",ST_C_DEL_TEXT="OmniView removes the oldest entries for good and so makes room for new ones.",
        ST_C_HOW="How much room?",ST_C_HOURS="Room for ≈ %d play hours (removes up to %s)",ST_C_HOURS_NODATE="Room for ≈ %d play hours",
        ST_C_AUTO="Automatically remove the oldest data at the selected size. Too many distinct values can still pause recording.",
        ST_C_WARN="What is removed cannot be restored.",ST_C_BUTTON="Remove the oldest data …",
        ST_C_CONFIRM="Really remove the oldest data up to %s for good (room for about %d play hours)? This cannot be undone.",
        ST_C_DONE="%s events removed.",ST_C_NONE="There is nothing older that can be removed.",
        ST_C_FOOT="The button asks again before removing and names exactly which period goes. Doing nothing is fine too: then everything stays as it is and OmniView waits.",
        ST_TODAY="today at %s",ST_YESTERDAY="yesterday at %s",ST_DATE="on %s",
    },
}
for lang,list in pairs(TEXT) do
    L.TEXT[lang]=L.TEXT[lang] or {}
    for k,v in pairs(list) do L.TEXT[lang][k]=v end
end

local GAP=14
local PAD=16
local HOURS={"auto",1,2,4,8}
local HORIZONS={0,30,90,182,365,730}
local NET_COLORS={{0.16,0.62,0.40,1},{0.70,0.58,0.16,1},{0.78,0.45,0.13,1},{0.70,0.24,0.24,1}}
local NET_BOUNDS={0,0.9,0.97,0.99,1}
local PALETTE={{0.91,0.66,0.48,1},{0.52,0.66,0.89,1},{0.47,0.70,0.62,1},{0.68,0.58,0.88,1},{0.86,0.76,0.48,1},{0.88,0.55,0.62,1},{0.36,0.38,0.42,1}}
local STORAGE_GROUPS={
    {"ST_G_GAME","ST_G_GAME_T","accent",{"saves","historyBytes","accountBytes"}},
    {"ST_G_ARCHIVE","ST_G_ARCHIVE_T","accent",{"archiveBytes","vault","combatArchive","backupBytes"}},
    {"ST_G_RAW","ST_G_RAW_T","accent",{"combat","combatCache","sqlite","zipBytes","textBytes"}},
}

local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,value=pcall(fn,...)
    if ok then return value end
end
local function binarySize(bytes)
    local label=L.bytes(bytes)
    return (label:gsub(" GB$"," GiB"):gsub(" MB$"," MiB"):gsub(" KB$"," KiB"))
end
local function pct(share) return math.min(100,math.floor(math.max(0,share or 0)*100+0.5)) end
local function number(n) return L.number(math.floor((n or 0)+0.5)) end
local function hoursText(h)
    if not h or h~=h or h==math.huge then return "–" end
    if h>=10 then return L.number(math.floor(h/5+0.5)*5) end
    return L.number(math.max(1,math.floor(h+0.5)))
end
local function now() return type(time)=="function" and time() or 0 end
local function fmt(pattern,at)
    local ok,value=pcall(date or os.date,pattern,math.max(0,tonumber(at) or 0))
    return ok and value or "?"
end
-- "today at 23:40", "yesterday at 21:14", "on 12.12.2026"
local function when(at)
    if type(at)~="number" or at<=0 then return "–" end
    local today=fmt("%Y-%m-%d",now())
    if fmt("%Y-%m-%d",at)==today then return T("ST_TODAY",fmt("%H:%M",at)) end
    if fmt("%Y-%m-%d",at+86400)==today then return T("ST_YESTERDAY",fmt("%H:%M",at)) end
    return T("ST_DATE",fmt(L.lang()=="de" and "%d.%m.%Y" or "%Y-%m-%d",at))
end
local function day(at) return fmt(L.lang()=="de" and "%d.%m.%Y" or "%Y-%m-%d",at) end
local function inTime(days)
    if days<45 then return T("ST_IN_DAYS",math.max(1,math.floor(days+0.5))) end
    if days<330 then return T("ST_IN_MONTHS",math.floor(days/30.4+0.5)) end
    if days<540 then return T("ST_IN_YEAR") end
    return T("ST_IN_YEARS",math.floor(days/365+0.5))
end
local RAM_SECONDS=10
local ramAt,ramNow
-- Memory of the add-ons right now: {core,history,chat,log,days} in bytes; nil and a reason otherwise.
local function memoryNow()
    if type(UpdateAddOnMemoryUsage)~="function" or type(GetAddOnMemoryUsage)~="function" then return nil,"missing" end
    local t=tonumber(call(GetTime)) or 0
    if ramNow and ramAt and t>=ramAt and t-ramAt<RAM_SECONDS then return ramNow end
    if call(InCombatLockdown)==true or call(UnitAffectingCombat,"player")==true then return nil,"combat" end
    call(UpdateAddOnMemoryUsage)
    local kb=tonumber(call(GetAddOnMemoryUsage,"OmniView"))
    if not kb or kb<0 then return nil,"missing" end
    local function usage(name) return math.max(0,tonumber(call(GetAddOnMemoryUsage,name)) or 0)*1024 end
    local H=ns.WorkspaceHistory
    local out={core=kb*1024,history=usage("OmniView_History"),chat=usage("OmniView_Chat"),log=usage("OmniView_CombatLog"),days=0}
    for part in pairs(H and type(_G.OmniViewHistory)=="table" and _G.OmniViewHistory.version==5 and _G.OmniViewHistory.parts or {}) do
        if type(_G[string.format("OmniViewHistory%03d",part)])=="table" then
            out.history=out.history+usage(string.format("OmniView_History_%03d",part))
        end
    end
    for name in pairs(ns.WorkspaceHistory and ns.WorkspaceHistory.loadedTracks or {}) do out.history=out.history+usage(name) end
    for slot=1,9 do
        if type(_G["OmniViewPackedCombatLog"..slot])=="table" then out.log,out.days=out.log+usage("OmniView_Log_Packed"..slot),out.days+1 end
    end
    for slot=1,ns.LiveLog and ns.LiveLog.used or 0 do out.log=out.log+usage("OmniView_Live"..slot) end
    local index=_G.OmniViewCombatLog
    if type(index)=="table" and type(index.days)=="table" then
        for _,info in ipairs(index.days) do
            if type(info)=="table" and type(info.day)=="string" and type(_G["OmniViewLog"..info.day])=="table" then
                out.log,out.days=out.log+usage("OmniView_Log_"..info.day),out.days+1
            end
        end
    end
    ramAt,ramNow=t,out
    return out
end

-- Situation of the page: state "A" (Companion), "B" (none) or "C" (paused without Companion).
local function situation()
    local G=ns.StorageGuard
    local g=G and G.status()
    local share=g and g.share or (F.sizeShare and F.sizeShare()) or 0
    local stage=g and g.stage or (G and G.stageOf(share)) or "ok"
    local companion=F.companion()
    local mode,at=F.trim()
    local m=F.model()
    local state=companion and "A" or (stage=="pause" and "C" or "B")
    return {g=g,share=share,stage=stage,companion=companion,running=F.companionRunning and F.companionRunning() or false,
        mode=mode,at=at,model=m,state=state}
end
S.StorageSituation=situation

-- Top-level categories of the last 30 days, largest first, with their types.
local function usage()
    local K=ns.Catalog
    local groups,total={},0
    for _,e in ipairs(F.volumeByType()) do
        local entry=K.types[e.kind]
        local path=K.path(entry and entry.category)
        local top=path[2] or "system"
        local g=groups[top]
        if not g then
            local c=K.categories[top]
            g={id=top,label=c and L.label(c) or top,desc=c and (L.lang()=="de" and c.descDe or c.descEn) or "",bytes=0,types={}}
            groups[top]=g
        end
        g.bytes=g.bytes+e.bytes
        g.types[#g.types+1]={kind=e.kind,label=entry and L.label(entry) or e.kind,bytes=e.bytes}
        total=total+e.bytes
    end
    local list={}
    for _,g in pairs(groups) do
        table.sort(g.types,function(a,b) if a.bytes~=b.bytes then return a.bytes>b.bytes end return a.label<b.label end)
        list[#list+1]=g
    end
    table.sort(list,function(a,b) if a.bytes~=b.bytes then return a.bytes>b.bytes end return a.id<b.id end)
    return list,total
end

-- Building blocks --------------------------------------------------------------------------------------
local function text(parent,font,color,wrap)
    local t=ns.Theme.CreateText(parent,font or "GameFontHighlightSmall",color or "text")
    t:SetJustifyH("LEFT")
    if wrap==false then t:SetWordWrap(false) end
    return t
end
local function tex(parent,layer,color)
    local t=parent:CreateTexture(nil,layer or "ARTWORK")
    if type(color)=="table" then t:SetColorTexture(unpack(color)) elseif color then t:SetColorTexture(ns.Theme.Color(color)) end
    return t
end
local function h(t) return math.max(12,tonumber(t:GetStringHeight()) or 14) end
-- places a wrapping text at (x,y) with width w inside its parent; returns the next y
local function put(t,x,y,w)
    t:ClearAllPoints(); t:SetPoint("TOPLEFT",x,-y); t:SetWidth(math.max(20,w))
    if not t:IsShown() then return y end
    return y+h(t)
end
-- a card with optional eyebrow, title and intro text
local function section(parent,eyebrow,title)
    local c=ns.Theme.CreateCard(parent)
    if eyebrow then c.eyebrow=text(c,"GameFontNormalSmall","accent",false); c.eyebrow:SetText(T(eyebrow)) end
    if title then c.heading=text(c,"GameFontHighlightLarge","text"); c.heading:SetText(T(title)) end
    c.intro=text(c,"GameFontHighlightSmall","muted")
    return c
end
local function head(c,w,right)
    local y=PAD
    if rawget(c,"eyebrow") then y=put(c.eyebrow,PAD,y,w-2*PAD-(right or 0))+4 end
    if rawget(c,"heading") then y=put(c.heading,PAD,y,w-2*PAD-(right or 0))+4 end
    if c.intro:GetText() and c.intro:GetText()~="" then c.intro:Show(); y=put(c.intro,PAD,y,w-2*PAD-(right or 0))+10 else c.intro:Hide() end
    return y
end
local function chip(parent,color)
    local f=CreateFrame("Frame",nil,parent,ns.Theme.BACKDROP_TEMPLATE)
    ns.Theme.ApplyBackdrop(f,"dark","edge")
    f.label=text(f,"GameFontHighlightSmall",color or "muted",false)
    f.label:SetPoint("LEFT",8,0)
    function f:Set(value,c)
        self.label:SetText(value or "")
        if c then self.label:SetTextColor(ns.Theme.Color(c)) end
        self:SetSize(math.max(30,(tonumber(self.label:GetStringWidth()) or 60)+16),18)
    end
    return f
end
local function confirm(key,message,onAccept)
    if type(StaticPopup_Show)~="function" or type(StaticPopupDialogs)~="table" then onAccept(); return end
    StaticPopupDialogs[key]={text=message,button1=OKAY or "OK",button2=CANCEL or "Cancel",timeout=0,whileDead=true,
        hideOnEscape=true,preferredIndex=3,OnAccept=onAccept}
    StaticPopup_Show(key)
end
local function line(pool,parent,index,thickness,color)
    local l=pool[index]
    if not l then
        if not parent.CreateLine then return nil end
        l=parent:CreateLine(nil,"OVERLAY")
        pool[index]=l
    end
    l:SetThickness(thickness or 2)
    l:SetColorTexture(unpack(color))
    l:Show()
    return l
end

-- Page -------------------------------------------------------------------------------------------------
local function build(view)
    local Theme=ns.Theme
    local scroll=CreateFrame("ScrollFrame",nil,view,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT"); scroll:SetPoint("BOTTOMRIGHT",-24,0)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(700,600)
    scroll:SetScrollChild(content)
    view.scroll,view.content=scroll,content
    local sec={}
    view.sections=sec

    -- 1 head
    local top=CreateFrame("Frame",nil,content)
    top.glyph=ns.WorkspaceChrome.glyph(top,"storage",24)
    top.title=text(top,"GameFontNormalHuge","text",false); top.title:SetText(T("ST_TITLE"))
    top.sub=text(top,"GameFontHighlightSmall","muted"); top.sub:SetText(T("ST_SUB"))
    top.chip=chip(top)
    local Note=ns.UI.CompanionNote
    top.link=Theme.CreateButton(top,T("ST_AD_LINK"),190,24,"default",function() Note.Show() end)
    top.link:SetTip(T("ST_AD_LINK_NOTE"))
    top.link:SetPoint("RIGHT",top.chip,"LEFT",-8,0)
    Theme.SetTip(top.chip,T("ST_CHIP_TIP"))
    function top.refreshStatus(opened)
        if ns.LiveLog and ns.LiveLog.look then ns.LiveLog.look(opened) end
        local offer=Note.offer()
        local known=Note.installed()
        local _,at=F.companionRunning()
        if top.offer~=offer or top.known~=known or top.at~=at then
            top.offer,top.known,top.at=offer,known,at
            local clock=not offer and at and (rawget(_G,"date") or os.date)("%H:%M",at) or ""
            top.chip:Set(offer and T(known and "ST_CHIP_ON" or "ST_CHIP_OFF") or T("ST_CHIP_RUN",clock),offer and "muted" or "good")
            top.link:SetShown(offer)
        end
    end
    local statusElapsed=0
    top:SetScript("OnUpdate",function(_,elapsed)
        statusElapsed=statusElapsed+elapsed
        if statusElapsed>=10 then statusElapsed=0; top.refreshStatus() end
    end)
    function top.layout(w)
        top.glyph:ClearAllPoints(); top.glyph:SetPoint("TOPLEFT",2,-10)
        top.title:ClearAllPoints(); top.title:SetPoint("TOPLEFT",38,-2)
        top.chip:ClearAllPoints(); top.chip:SetPoint("TOPRIGHT",0,-8)
        return put(top.sub,38,28,w-38-190)+6
    end
    sec.top=top

    -- 2 overview (QA-059): how full is the game file, what uses memory, how did it develop
    local over=CreateFrame("Frame",nil,content)
    local RING,RING_SEGMENTS=132,72
    local oc=Theme.CreateCard(over)
    over.card=oc
    oc.ringBox=CreateFrame("Frame",nil,oc); oc.ringBox:SetSize(RING,RING)
    oc.segments={}
    oc.percent=text(oc.ringBox,"GameFontNormalHuge","text",false); oc.percent:SetPoint("CENTER",0,7); oc.percent:SetJustifyH("CENTER")
    oc.percentNote=text(oc.ringBox,"GameFontHighlightSmall","muted",false); oc.percentNote:SetPoint("CENTER",0,-14); oc.percentNote:SetText(T("ST_OV_USED"))
    oc.title=text(oc,"GameFontHighlightLarge","text",false); oc.title:SetText(T("ST_OV_TITLE"))
    oc.amount=text(oc,"GameFontHighlight","text",false); oc.amount:SetJustifyH("RIGHT")
    oc.track=tex(oc,"BORDER","dark"); oc.fill=tex(oc,"ARTWORK","good")
    oc.legend={}
    for i=1,3 do oc.legend[i]=text(oc,"GameFontHighlightSmall","text",false) end
    oc.basis=text(oc,"GameFontHighlightSmall","muted")
    oc.rule=tex(oc,"BORDER","edge")
    oc.ramHead=text(oc,"GameFontNormalSmall","muted",false); oc.ramHead:SetText(T("ST_OV_RAM"))
    oc.cells={}
    for i,key in ipairs({"CORE","HISTORY","CHAT","LOG","PC","CLEAN"}) do
        oc.cells[i]={label=text(oc,"GameFontHighlightSmall","muted",false),value=text(oc,"GameFontHighlight","text",false)}
        oc.cells[i].label:SetText(T("ST_C_"..key))
    end
    oc.share,oc.color=0,"good"
    function oc.layout(w)
        local x=PAD+RING+20
        local iw=w-x-PAD
        local y=PAD
        oc.title:ClearAllPoints(); oc.title:SetPoint("TOPLEFT",x,-y)
        oc.amount:ClearAllPoints(); oc.amount:SetPoint("TOPRIGHT",-PAD,-(y+2))
        y=y+24
        oc.track:ClearAllPoints(); oc.track:SetPoint("TOPLEFT",x,-y); oc.track:SetSize(iw,12)
        oc.fill:ClearAllPoints(); oc.fill:SetPoint("TOPLEFT",x,-y); oc.fill:SetSize(math.max(2,iw*math.min(1,oc.share)),12)
        oc.fill:SetColorTexture(Theme.Color(oc.color))
        y=y+18
        for i,l in ipairs(oc.legend) do l:ClearAllPoints(); l:SetPoint("TOPLEFT",x+(i-1)*math.floor(iw/3),-y) end
        y=put(oc.basis,x,y+18,iw)+8
        oc.rule:ClearAllPoints(); oc.rule:SetPoint("TOPLEFT",x,-y); oc.rule:SetSize(iw,1)
        y=y+8
        oc.ramHead:ClearAllPoints(); oc.ramHead:SetPoint("TOPLEFT",x,-y); y=y+16
        for i,c in ipairs(oc.cells) do
            local cx=x+((i-1)%3)*math.floor(iw/3)
            local cy=y+math.floor((i-1)/3)*36
            c.label:ClearAllPoints(); c.label:SetPoint("TOPLEFT",cx,-cy)
            c.value:ClearAllPoints(); c.value:SetPoint("TOPLEFT",cx,-(cy+14))
        end
        y=y+72
        local total=math.max(y,RING+2*PAD)+4
        oc.ringBox:ClearAllPoints(); oc.ringBox:SetPoint("LEFT",PAD,0)
        -- the ring: one short line per segment, filled clockwise from the top
        local r=RING/2-9
        local full={Theme.Color(oc.color)}
        local empty={Theme.Color("edge")}
        for i=1,RING_SEGMENTS do
            local on=(i-0.5)/RING_SEGMENTS<=oc.share
            local l=line(oc.segments,oc.ringBox,i,13,on and full or empty)
            if l then
                local a,b=2*math.pi*(i-1)/RING_SEGMENTS,2*math.pi*(i+0.15)/RING_SEGMENTS
                l:SetStartPoint("CENTER",oc.ringBox,r*math.sin(a),r*math.cos(a))
                l:SetEndPoint("CENTER",oc.ringBox,r*math.sin(b),r*math.cos(b))
            end
        end
        return total
    end
    local tc=Theme.CreateCard(over)
    over.trend=tc
    tc.title=text(tc,"GameFontHighlight","text",false); tc.title:SetText(T("ST_TREND"))
    tc.plot=CreateFrame("Frame",nil,tc)
    tc.grid,tc.xlabels,tc.area,tc.lines={},{},{},{}
    for i=1,3 do tc.grid[i]={line=tex(tc.plot,"BORDER","edge"),label=text(tc.plot,"GameFontHighlightSmall","muted",false)} end
    for i=1,7 do tc.xlabels[i]=text(tc.plot,"GameFontHighlightSmall","muted",false) end
    tc.dot=tex(tc.plot,"OVERLAY","accent"); tc.dot:SetSize(7,7)
    tc.wait=text(tc,"GameFontHighlightSmall","muted"); tc.wait:SetText(T("ST_TREND_WAIT"))
    tc.days={}
    function tc.draw(w,hh)
        tc.title:ClearAllPoints(); tc.title:SetPoint("TOPLEFT",PAD,-PAD)
        local pw,ph=w-PAD-PAD-34,hh-PAD-22-34
        local points={}
        for i,d in ipairs(tc.days) do if d.share then points[#points+1]={x=(i-1)/6*pw,share=d.share} end end
        local used=0
        if #points<2 then
            tc.plot:Hide(); tc.wait:Show(); put(tc.wait,PAD,PAD+28,w-2*PAD)
        else
            tc.plot:Show(); tc.wait:Hide()
            tc.plot:ClearAllPoints(); tc.plot:SetPoint("TOPLEFT",PAD+34,-(PAD+24)); tc.plot:SetSize(pw,ph)
            local high=0
            for _,p in ipairs(points) do high=math.max(high,p.share) end
            local scale=1
            for _,s in ipairs({0.05,0.1,0.2,0.5,1}) do if high<=s then scale=s; break end end
            tc.scale=scale
            for i,g in ipairs(tc.grid) do
                local part=(3-i)/2
                g.line:ClearAllPoints(); g.line:SetPoint("TOPLEFT",0,-ph*(1-part)); g.line:SetSize(pw,1)
                g.label:ClearAllPoints(); g.label:SetPoint("RIGHT",tc.plot,"TOPLEFT",-6,-ph*(1-part))
                g.label:SetText(L.number(math.floor(scale*part*1000+0.5)/10).." %")
            end
            for i,l in ipairs(tc.xlabels) do
                l:ClearAllPoints(); l:SetPoint("TOP",tc.plot,"TOPLEFT",(i-1)/6*pw,-(ph+6))
                l:SetText(tc.days[i] and tc.days[i].label or ""); l:SetShown(i%2==1 or w>=330)
            end
            local STEP=3
            for n=1,#points-1 do
                local a,b=points[n],points[n+1]
                for x=a.x,b.x-0.01,STEP do
                    local width=math.min(STEP,b.x-x)
                    local share=a.share+(b.share-a.share)*(x+width/2-a.x)/(b.x-a.x)
                    used=used+1
                    local c=tc.area[used]
                    if not c then c=tex(tc.plot,"ARTWORK"); tc.area[used]=c end
                    local r,g,bl=Theme.Color("accent")
                    c:SetColorTexture(r,g,bl,0.22)
                    c:ClearAllPoints(); c:SetPoint("BOTTOMLEFT",x,0); c:SetSize(width,math.max(1,ph*share/scale)); c:Show()
                end
                local l=line(tc.lines,tc.plot,n,2,{Theme.Color("accent")})
                if l then
                    l:SetStartPoint("BOTTOMLEFT",tc.plot,a.x,ph*a.share/scale)
                    l:SetEndPoint("BOTTOMLEFT",tc.plot,b.x,ph*b.share/scale)
                end
            end
            local last=points[#points]
            tc.dot:ClearAllPoints(); tc.dot:SetPoint("CENTER",tc.plot,"BOTTOMLEFT",last.x,ph*last.share/scale)
        end
        for i=used+1,#tc.area do tc.area[i]:Hide() end
        for i=math.max(#points,1),#tc.lines do tc.lines[i]:Hide() end
    end
    function over.layout(w)
        local wide=w>=760
        local cw=wide and math.floor((w-GAP)*0.66) or w
        local hh=oc.layout(cw)
        oc:ClearAllPoints(); oc:SetPoint("TOPLEFT",0,0); oc:SetSize(cw,hh)
        tc:ClearAllPoints()
        if wide then
            tc:SetPoint("TOPLEFT",cw+GAP,0); tc:SetSize(w-cw-GAP,hh); tc.draw(w-cw-GAP,hh)
            return hh
        end
        tc:SetPoint("TOPLEFT",0,-(hh+GAP)); tc:SetSize(w,170); tc.draw(w,170)
        return hh+GAP+170
    end
    sec.over=over

    -- 3 what it means, as one banner
    local verdict=Theme.CreateCard(content)
    verdict.tint=tex(verdict,"BACKGROUND")
    verdict.badge=tex(verdict,"ARTWORK")
    verdict.glyph=text(verdict,"GameFontHighlightLarge","onAccent",false); verdict.glyph:SetJustifyH("CENTER")
    verdict.title=text(verdict,"GameFontHighlightLarge","text")
    verdict.body=text(verdict,"GameFontHighlight","text")
    verdict.explain=text(verdict,"GameFontHighlightSmall","muted")
    function verdict.layout(w)
        local wide=w>=640
        local x=PAD+46
        local tw=wide and math.floor(w*0.30) or w-x-PAD
        verdict.badge:ClearAllPoints(); verdict.badge:SetPoint("TOPLEFT",PAD,-PAD); verdict.badge:SetSize(32,32)
        verdict.glyph:ClearAllPoints(); verdict.glyph:SetPoint("CENTER",verdict.badge,"CENTER",0,0)
        local y=put(verdict.title,x,PAD+7,tw-8)
        local bx,by=wide and x+tw or PAD,wide and PAD+4 or math.max(y,PAD+36)+8
        by=put(verdict.body,bx,by,w-bx-PAD)
        if verdict.explain:IsShown() then by=put(verdict.explain,bx,by+6,w-bx-PAD) end
        local total=math.max(y,by,PAD+32)+PAD
        verdict.tint:ClearAllPoints(); verdict.tint:SetPoint("TOPLEFT",1,-1); verdict.tint:SetSize(w-2,total-2)
        return total
    end
    sec.verdict=verdict

    -- (R4-09: the former settings bar only linked to the recording page; removed)

    -- 4 tiles (A)
    local tiles=CreateFrame("Frame",nil,content)
    tiles.items={}
    for i=1,4 do
        local c=Theme.CreateCard(tiles)
        c.label=text(c,"GameFontHighlightSmall","muted",false)
        c.value=text(c,"GameFontHighlightLarge","text")
        c.note=text(c,"GameFontHighlightSmall","muted")
        tiles.items[i]=c
    end
    function tiles.layout(w)
        local columns=w>=640 and 4 or 2
        local tw=math.floor((w-(columns-1)*GAP)/columns)
        local rowH,y=0,0
        local heights={}
        for i,c in ipairs(tiles.items) do
            local yy=put(c.label,PAD,PAD,tw-2*PAD)+6
            yy=put(c.value,PAD,yy,tw-2*PAD)+6
            yy=put(c.note,PAD,yy,tw-2*PAD)+PAD
            heights[i]=yy
        end
        for i,c in ipairs(tiles.items) do
            local row=math.floor((i-1)/columns)
            local rowStart=row*columns+1
            rowH=0
            for j=rowStart,math.min(rowStart+columns-1,4) do rowH=math.max(rowH,heights[j]) end
            y=0
            for r=0,row-1 do
                local m=0
                for j=r*columns+1,math.min(r*columns+columns,4) do m=math.max(m,heights[j]) end
                y=y+m+GAP
            end
            c:ClearAllPoints(); c:SetPoint("TOPLEFT",((i-1)%columns)*(tw+GAP),-y); c:SetSize(tw,rowH)
        end
        return y+rowH
    end
    sec.tiles=tiles

    -- how far the history in the game reaches back (16.12.2026, history version 5)
    local past=Theme.CreateCard(content)
    past.title=text(past,"GameFontHighlight","text",false); past.title:SetText(T("ST_PAST_TITLE"))
    past.text=text(past,"GameFontHighlightSmall","muted")
    past.buttons={}
    local function choices()
        if past.buttons[1] then return end
        for i,n in ipairs(ns.WorkspaceHistory.WINDOWS) do
            local b=Theme.CreateButton(past,"",118,22,"default",function()
                ns.WorkspaceHistory.setWindow(n)
                ramAt=nil
                view.refresh()
            end)
            b.rows=n
            b:SetTip(T("TIP_ST_PAST"))
            past.buttons[i]=b
        end
    end
    function past.available()
        local H=ns.WorkspaceHistory
        return H and H.info()~=nil
    end
    function past.update()
        local H=ns.WorkspaceHistory
        local i=H and H.info()
        if not i then return end
        choices()
        local line=i.loaded<i.rows and T("ST_PAST_PART",number(i.loaded),number(i.rows),i.since and day(i.since) or "?")
            or T("ST_PAST_ALL",number(i.rows))
        if i.rows<i.total then line=line.." "..T("ST_PAST_OLDER",i.oldest and day(i.oldest) or "?") end
        past.text:SetText(line.." "..T("ST_PAST_TEXT"))
        for _,b in ipairs(past.buttons) do
            b:SetLabel((b.rows==H.window() and "» " or "")..number(b.rows)..(b.rows==H.WINDOW and " *" or ""))
        end
    end
    function past.layout(w)
        past.title:ClearAllPoints(); past.title:SetPoint("TOPLEFT",PAD,-PAD)
        local y=put(past.text,PAD,PAD+22,w-2*PAD)+8
        local x=PAD
        for _,b in ipairs(past.buttons) do
            if x+118>w-PAD and x>PAD then x,y=PAD,y+26 end
            b:ClearAllPoints(); b:SetPoint("TOPLEFT",x,-y); x=x+124
        end
        return y+22+PAD
    end
    sec.past=past

    -- 5 decision (B)
    local decision=section(content,"ST_DEC_EYEBROW","ST_DEC_TITLE")
    decision.intro:SetText(T("ST_DEC_TEXT"))
    decision.options={}
    for i,id in ipairs({"keep","oldest"}) do
        local o=CreateFrame("Button",nil,decision,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(o,"dark","edge")
        o.mode=id
        o.radio=text(o,"GameFontHighlight","accent",false)
        o.title=text(o,"GameFontHighlight","text",false); o.title:SetText(T(i==1 and "ST_KEEP" or "ST_OLD"))
        o.text=text(o,"GameFontHighlightSmall","muted"); o.text:SetText(T(i==1 and "ST_KEEP_TEXT" or "ST_OLD_TEXT"))
        o.est=text(o,"GameFontHighlightSmall","text")
        o:SetScript("OnClick",function() F.setTrim(id); view.refresh() end)
        Theme.SetTip(o,T(i==1 and "TIP_ST_KEEP" or "TIP_ST_OLD"))
        decision.options[i]=o
    end
    local oldest=decision.options[2]
    oldest.thresholds={}
    for i,a in ipairs(F.TRIM_AT) do
        local b=Theme.CreateButton(oldest,"",100,22,"default",function() F.setTrim("oldest",a); view.refresh() end)
        b.at=a
        b:SetTip(T("TIP_ST_THRESHOLD"))
        oldest.thresholds[i]=b
    end
    oldest.atLabel=text(oldest,"GameFontHighlightSmall","muted",false)
    oldest.warn=text(oldest,"GameFontHighlightSmall","warning"); oldest.warn:SetText(T("ST_OLD_WARN"))
    decision.basis=text(decision,"GameFontHighlightSmall","muted")
    function decision.layout(w)
        local y=head(decision,w)
        local two=w>=640
        local ow=two and math.floor((w-2*PAD-GAP)/2) or w-2*PAD
        local heights={}
        for i,o in ipairs(decision.options) do
            local yy=PAD
            o.radio:ClearAllPoints(); o.radio:SetPoint("TOPLEFT",PAD,-yy)
            o.title:ClearAllPoints(); o.title:SetPoint("TOPLEFT",PAD+18,-yy)
            yy=yy+22
            yy=put(o.text,PAD,yy,ow-2*PAD)+8
            if o==oldest and rawget(o,"selected") then
                o.atLabel:ClearAllPoints(); o.atLabel:SetPoint("TOPLEFT",PAD,-yy); yy=yy+18
                local bx=PAD
                for _,b in ipairs(o.thresholds) do
                    b:SetWidth(math.floor((ow-2*PAD-12)/3))
                    b:ClearAllPoints(); b:SetPoint("TOPLEFT",bx,-yy); b:Show()
                    bx=bx+math.floor((ow-2*PAD-12)/3)+6
                end
                yy=yy+30
                yy=put(o.est,PAD,yy,ow-2*PAD)+6
                o.warn:Show(); yy=put(o.warn,PAD,yy,ow-2*PAD)+PAD
                o.atLabel:Show()
            else
                for _,b in ipairs(rawget(o,"thresholds") or {}) do b:Hide() end
                if rawget(o,"atLabel") then o.atLabel:Hide(); o.warn:Hide() end
                yy=put(o.est,PAD,yy,ow-2*PAD)+PAD
            end
            heights[i]=yy
        end
        local oh=two and math.max(heights[1],heights[2]) or nil
        for i,o in ipairs(decision.options) do
            o:ClearAllPoints()
            if two then o:SetPoint("TOPLEFT",PAD+(i-1)*(ow+GAP),-y); o:SetSize(ow,oh)
            else o:SetPoint("TOPLEFT",PAD,-y); o:SetSize(ow,heights[i]); y=y+heights[i]+GAP end
        end
        if two then y=y+oh+GAP end
        y=put(decision.basis,PAD,y,w-2*PAD)+PAD
        return y
    end
    sec.decision=decision

    -- 6 Companion offer (B)
    local ad=section(content,"ST_AD_EYEBROW","ST_AD_TITLE")
    ad.intro:SetText(T("ST_AD_TEXT"))
    ad.link=Theme.CreateButton(ad,T("ST_AD_LINK"),200,28,"primary",function() if S.ShowCompanionDialog then S.ShowCompanionDialog() end end)
    ad.linkNote=text(ad,"GameFontHighlightSmall","muted"); ad.linkNote:SetText(T("ST_AD_LINK_NOTE")); ad.linkNote:SetJustifyH("RIGHT")
    -- R4-205: the honest word about the Windows warning
    ad.warn=text(ad,"GameFontHighlightSmall","muted"); ad.warn:SetText(ns.UI.CompanionNote.text())
    ad.table=CreateFrame("Frame",nil,ad,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(ad.table,"dark","edge")
    ad.compBack=tex(ad.table,"BACKGROUND",{0.95,0.74,0.30,0.06})
    ad.cells={}
    for r=0,6 do
        ad.cells[r]={}
        for col=1,3 do
            local key=r==0 and ({"ST_CMP_HEAD","ST_CMP_ADDON","ST_CMP_COMP"})[col] or ("ST_CMP_"..r..({"","A","C"})[col])
            local t=text(ad.table,r==0 and "GameFontHighlightSmall" or (col==1 and "GameFontHighlight" or "GameFontHighlightSmall"),
                r==0 and (col==3 and "warning" or "muted") or (col==2 and "muted" or "text"))
            t:SetText(T(key))
            ad.cells[r][col]=t
        end
        if r>0 then ad.cells[r].sep=tex(ad.table,"BORDER","edge") end
    end
    ad.steps={}
    for i=1,3 do
        local n=text(ad,"GameFontNormalLarge","warning",false); n:SetText(tostring(i))
        local t=text(ad,"GameFontHighlight","text",false); t:SetText(T("ST_STEP_"..i))
        local d=text(ad,"GameFontHighlightSmall","muted"); d:SetText(T("ST_STEP_"..i.."T"))
        ad.steps[i]={n=n,t=t,d=d}
    end
    ad.trust={}
    ad.plain=false
    for i=1,4 do local c=chip(ad,"muted"); c:Set(T("ST_TRUST_"..i)); ad.trust[i]=c end
    function ad.layout(w)
        local y=head(ad,w,ad.plain and 0 or 220)
        for _,f in ipairs({ad.link,ad.linkNote,ad.warn}) do f:SetShown(not ad.plain) end
        for _,s in ipairs(ad.steps) do s.n:SetShown(not ad.plain); s.t:SetShown(not ad.plain); s.d:SetShown(not ad.plain) end
        for _,c in ipairs(ad.trust) do c:SetShown(not ad.plain) end
        ad.link:ClearAllPoints(); ad.link:SetPoint("TOPRIGHT",-PAD,-PAD)
        if not ad.plain then
            put(ad.linkNote,w-PAD-200,PAD+34,200)
            y=math.max(y,PAD+34+h(ad.linkNote)+10)
        end
        local tw=w-2*PAD
        local cw={math.floor(tw*0.34),math.floor(tw*0.33)}
        cw[3]=tw-cw[1]-cw[2]
        local ty=10
        for r=0,6 do
            local rowH=0
            local x=12
            for col=1,3 do
                local t=ad.cells[r][col]
                local hh=put(t,x,ty,cw[col]-20)-ty
                rowH=math.max(rowH,hh)
                x=x+cw[col]
            end
            if r>0 then
                local s=ad.cells[r].sep
                s:ClearAllPoints(); s:SetPoint("TOPLEFT",1,-(ty-7)); s:SetSize(tw-2,1)
            end
            ty=ty+rowH+14
        end
        ad.compBack:ClearAllPoints(); ad.compBack:SetPoint("TOPLEFT",cw[1]+cw[2],-1); ad.compBack:SetSize(cw[3]-1,ty-2)
        ad.table:ClearAllPoints(); ad.table:SetPoint("TOPLEFT",PAD,-y); ad.table:SetSize(tw,ty)
        y=y+ty+GAP
        if ad.plain then return y+PAD-GAP end
        local sw=math.floor(tw/3)
        local sh=0
        for i,s in ipairs(ad.steps) do
            local x=PAD+(i-1)*sw
            s.n:ClearAllPoints(); s.n:SetPoint("TOPLEFT",x,-y)
            local yy=put(s.t,x+20,y,sw-28)
            yy=put(s.d,x+20,yy+2,sw-28)
            sh=math.max(sh,yy-y)
        end
        y=y+sh+GAP
        y=put(ad.warn,PAD,y,tw)+GAP
        local x=PAD
        for _,c in ipairs(ad.trust) do
            local cwid=tonumber(c:GetWidth()) or 100
            if x+cwid>w-PAD then x=PAD; y=y+24 end
            c:ClearAllPoints(); c:SetPoint("TOPLEFT",x,-y)
            x=x+cwid+8
        end
        return y+18+PAD
    end
    sec.ad=ad

    -- 7 safety net (A, B)
    local net=section(content,"ST_NET_EYEBROW","ST_NET_TITLE")
    net.intro:SetText(T("ST_NET_TEXT"))
    net.cols={}
    for i=1,4 do
        local c={bar=tex(net,"ARTWORK",NET_COLORS[i])}
        c.range=text(net,"GameFontHighlight","text",false); c.range:SetJustifyH("CENTER")
        c.name=text(net,"GameFontHighlight","text",false)
        c.records=text(net,"GameFontHighlightSmall","text")
        c.desc=text(net,"GameFontHighlightSmall","muted")
        net.cols[i]=c
    end
    net.here=chip(net,"text"); net.here:Set(T("ST_HERE"))
    net.pin=tex(net,"OVERLAY","text"); net.pin:SetSize(2,29)
    net.note=CreateFrame("Frame",nil,net,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(net.note,"dark","edge")
    net.noteText=text(net.note,"GameFontHighlightSmall","text")
    net.boxes={}
    for i=1,2 do
        local b=CreateFrame("Frame",nil,net,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(b,"dark","edge")
        b.title=text(b,"GameFontHighlight",i==2 and "good" or "text",false); b.title:SetText(T(i==1 and "ST_NET_THEN" or "ST_NET_WITH"))
        b.text=text(b,"GameFontHighlightSmall","muted"); b.text:SetText(T(i==1 and "ST_NET_THEN_TEXT" or "ST_NET_WITH_TEXT"))
        net.boxes[i]=b
    end
    function net.layout(w)
        local y=head(net,w)
        local n=net.count or 4
        local tw=w-2*PAD
        local cw=math.floor((tw-(n-1)*6)/n)
        local colH=0
        y=y+24
        for i,c in ipairs(net.cols) do
            if i<=n then
                local x=PAD+(i-1)*(cw+6)
                c.bar:ClearAllPoints(); c.bar:SetPoint("TOPLEFT",PAD+(i-1)*tw/n,-y); c.bar:SetSize(math.max(1,tw/n-1),24); c.bar:Show()
                c.range:ClearAllPoints(); c.range:SetPoint("CENTER",c.bar,"CENTER",0,0); c.range:Show()
                if net.hereIndex==i then
                    local half=(tonumber(net.here:GetWidth()) or 80)/2
                    local at=PAD+(i-1+(net.hereAt or 0.5))*tw/n
                    net.here:ClearAllPoints(); net.here:SetPoint("TOPLEFT",math.max(PAD,math.min(at-half,w-PAD-2*half)),-(y-23)); net.here:Show()
                    net.pin:ClearAllPoints(); net.pin:SetPoint("TOPLEFT",at-1,-(y-5)); net.pin:Show()
                end
                local yy=y+34
                yy=put(c.name,x,yy,cw-6)+2
                c.records:Show(); yy=put(c.records,x,yy,cw-6)+2
                c.desc:Show(); yy=put(c.desc,x,yy,cw-6)
                c.name:Show()
                colH=math.max(colH,yy-y)
            else
                c.bar:Hide(); c.range:Hide(); c.name:Hide(); c.records:Hide(); c.desc:Hide()
            end
        end
        if not net.hereIndex then net.here:Hide(); net.pin:Hide() end
        y=y+colH+GAP
        if net.noteShown then
            net.note:Show()
            local yy=put(net.noteText,12,10,tw-24)+10
            net.note:ClearAllPoints(); net.note:SetPoint("TOPLEFT",PAD,-y); net.note:SetSize(tw,yy)
            y=y+yy+GAP
        else net.note:Hide() end
        if net.boxesShown then
            local two=w>=640
            local bw=two and math.floor((tw-GAP)/2) or tw
            local bh=0
            local hs={}
            for i,b in ipairs(net.boxes) do
                b:Show()
                local yy=put(b.title,12,12,bw-24)+6
                hs[i]=put(b.text,12,yy,bw-24)+12
                bh=math.max(bh,hs[i])
            end
            for i,b in ipairs(net.boxes) do
                b:ClearAllPoints()
                if two then b:SetPoint("TOPLEFT",PAD+(i-1)*(bw+GAP),-y); b:SetSize(bw,bh)
                else b:SetPoint("TOPLEFT",PAD,-y); b:SetSize(bw,hs[i]); y=y+hs[i]+GAP end
            end
            if two then y=y+bh+GAP end
        else for _,b in ipairs(net.boxes) do b:Hide() end end
        return y-GAP+PAD
    end
    net.count,net.hereIndex,net.hereAt,net.noteShown,net.boxesShown=4,false,false,false,false
    sec.net=net

    -- 8 the way of the data (A)
    local path=section(content,"ST_PATH_EYEBROW","ST_PATH_TITLE")
    path.intro:SetText(T("ST_PATH_TEXT"))
    path.boxes={}
    for i=1,5 do
        local b=CreateFrame("Frame",nil,path,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(b,i==4 and "dark" or "dark","edge")
        b.title=text(b,"GameFontHighlight","text"); b.title:SetText(T("ST_PATH_"..i))
        b.text=text(b,"GameFontHighlightSmall","muted"); b.text:SetText(T("ST_PATH_"..i.."T"))
        path.boxes[i]=b
        if i<5 then b.arrow=text(path,"GameFontHighlight","muted",false); b.arrow:SetText(">") end
    end
    path.why=text(path,"GameFontHighlightSmall","muted"); path.why:SetText(T("ST_PATH_WHY"))
    function path.layout(w)
        local y=head(path,w)
        local tw=w-2*PAD
        local wide=w>=640
        local bw=wide and math.floor((tw-4*18)/5) or tw
        local bh=0
        local hs={}
        for i,b in ipairs(path.boxes) do
            local yy=put(b.title,10,10,bw-20)+4
            hs[i]=put(b.text,10,yy,bw-20)+10
            bh=math.max(bh,hs[i])
        end
        for i,b in ipairs(path.boxes) do
            b:ClearAllPoints()
            if wide then
                b:SetPoint("TOPLEFT",PAD+(i-1)*(bw+18),-y); b:SetSize(bw,bh)
                if rawget(b,"arrow") then b.arrow:ClearAllPoints(); b.arrow:SetPoint("LEFT",b,"RIGHT",5,0); b.arrow:Show() end
            else
                b:SetPoint("TOPLEFT",PAD,-y); b:SetSize(bw,hs[i]); y=y+hs[i]+6
                if rawget(b,"arrow") then b.arrow:Hide() end
            end
        end
        if wide then y=y+bh+GAP else y=y+GAP end
        return put(path.why,PAD,y,tw)+PAD
    end
    sec.path=path

    -- 9 what takes the space (A, B)
    local use=section(content,"ST_USE_EYEBROW","ST_USE_TITLE")
    use.button=Theme.CreateButton(use,T("ST_TO_RECORDING"),170,26,"default",function() S.Select("recording") end)
    use.button:SetTip(T("TIP_ST_TO_RECORDING"))
    use.stack={}
    use.rows={}
    use.more=Theme.CreateButton(use,"",130,20,"default",function()
        local s=F.settings(); s.breakdownAll=not s.breakdownAll or nil; view.refresh()
    end)
    use.more:SetTip(T("TIP_ST_MORE"))
    local function useRow(i)
        local r=use.rows[i]
        if r then return r end
        r={dot=tex(use,"ARTWORK"),name=text(use,"GameFontHighlight","text",false),desc=text(use,"GameFontHighlightSmall","muted",false),
            share=text(use,"GameFontHighlight","text",false),chip=chip(use),sep=tex(use,"BORDER","edge"),
            arrow=text(use,"GameFontNormal","accent",false)}
        r.share:SetJustifyH("RIGHT")
        r.hit=CreateFrame("Button",nil,use)
        r.hit.glow=tex(r.hit,"HIGHLIGHT","accent"); r.hit.glow:SetAllPoints(r.hit); r.hit.glow:SetAlpha(0.08)
        r.hit:SetScript("OnClick",function() if r.topic then use.toggle(r.topic) end end)
        ns.Theme.SetTip(r.hit,T("TIP_ST_TOPIC"))
        use.rows[i]=r
        return r
    end
    use.row=useRow
    -- R4-185: a topic unfolds and shows its settings (detail against space) and its largest kinds of data
    use.panels,use.open={},false
    use.MAX_KINDS=10
    local function panelFor(id)
        local p=use.panels[id]
        if p then return p end
        local R,K=ns.Recording,ns.Catalog
        p=CreateFrame("Frame",nil,use)
        p.back=tex(p,"BACKGROUND","dark"); p.back:SetAllPoints(p)
        p.id,p.blocks,p.kinds=id,{},{}
        local has={}
        for kind in pairs(K.types) do if R.topOf(kind)==id then has[kind]=true; if kind:find("^query%.") then has.query=true end end end
        local function block(title,about)
            local b={title=text(p,"GameFontHighlight","text"),about=about and text(p,"GameFontHighlightSmall","muted") or nil,chips={}}
            b.title:SetText(T(title)); if about then b.about:SetText(T(about)) end
            p.blocks[#p.blocks+1]=b
            return b
        end
        local function choice(title,about,key,values,get,set)
            local b=block(title,about)
            for i,v in ipairs(values) do
                local name=T(key..v)
                local c=S.Chip(p,i==1 and T("ST_P_STD",name) or name,function() set(v); p:Refresh() end,178)
                ns.Theme.SetTip(c,T("TIP_ST_CHOICE"))
                c.value=v; b.chips[i]=c
            end
            b.get=get
            return b
        end
        if has["movement.block"] then
            local b=block("ST_P_MOVE","ST_P_MOVE_T")
            b.slider=S.MovementSlider(p,320,function() end)
        end
        if has["combat.presence"] then
            choice("ST_P_GAP","ST_P_GAP_T","ST_P_GAP_",R.SIGHTING_GAPS,R.sightingGap,R.setSightingGap)
            local b=block("ST_P_CROWD")
            b.heads={text(p,"GameFontHighlightSmall","accent"),text(p,"GameFontHighlightSmall","accent")}
            b.heads[1]:SetText(T("Q_CITY")); b.heads[2]:SetText(T("Q_FIELD"))
            b.parts={}
            for i,part in ipairs(R.PARTS) do
                local r={name=text(p,"GameFontHighlightSmall","text"),about=text(p,"GameFontHighlightSmall","muted"),checks={}}
                r.name:SetText(T("Q_"..part)); r.about:SetText(T("Q_"..part.."_T"))
                for col,city in ipairs({true,false}) do
                    local c=ns.Theme.CreateCheckbox(p,"",function(self) R.setPart(part,city,self:GetChecked() and true or false); p:Refresh() end)
                    c:SetHitRectInsets(-30,-30,-6,-6)
                    ns.Theme.SetTip(c,T("Q_"..part.."_T"))
                    c.part,c.city=part,city; r.checks[col]=c
                end
                b.parts[i]=r
            end
        end
        if has.query then
            choice("ST_P_QUERY","ST_P_QUERY_T","ST_P_QUERY_",R.QUERY_RATES,function() return R.queryRate(id) end,function(v) R.setQueryRate(id,v) end)
        end
        p.kindsBlock=block("ST_P_KINDS","ST_P_KINDS_T")
        p.rest=text(p,"GameFontHighlightSmall","muted")
        function p:Refresh()
            for _,b in ipairs(self.blocks) do
                if b.get then for _,c in ipairs(b.chips) do c:SetActive(c.value==b.get()) end end
                if b.slider then b.slider:Refresh() end
                for _,r in ipairs(b.parts or {}) do for _,c in ipairs(r.checks) do c:SetChecked(R.partSetting(c.part,c.city)) end end
            end
            for _,r in ipairs(self.kinds) do if r.kind then r.check:SetChecked((R.settings().all~=false and not R.settings().off[r.kind])) end end
        end
        -- the largest kinds, then whatever is switched off; the rest as one line
        function p:Fill(group)
            local n,rest,bytes=0,0,0
            local known={}
            local function add(kind,label,size)
                n=n+1
                local r=self.kinds[n]
                if not r then
                    r={size=text(self,"GameFontHighlightSmall","muted",false)}
                    r.check=ns.Theme.CreateCheckbox(self,"",function(box)
                        if r.kind then R.set({r.kind},box:GetChecked() and true or false) end
                        self:Refresh()
                    end)
                    ns.Theme.SetTip(r.check,T("TIP_ST_KIND"))
                    r.size:SetJustifyH("RIGHT")
                    self.kinds[n]=r
                end
                local fixed=K.types[kind].essential
                r.kind=not fixed and kind or nil
                r.check.label:SetText(fixed and T("ST_P_FIXED",label) or label)
                r.check:SetEnabled(not fixed); if fixed then r.check:SetChecked(true) end
                r.size:SetText(size and L.bytes(size) or "–"); r.shown=true
            end
            for _,t in ipairs(group.types) do
                if K.types[t.kind] then
                    known[t.kind]=true
                    if n<use.MAX_KINDS or R.settings().off[t.kind] then add(t.kind,t.label,t.bytes) else rest=rest+1; bytes=bytes+t.bytes end
                end
            end
            local off={}
            for kind in pairs(R.settings().off) do if not known[kind] and has[kind] then off[#off+1]=kind end end
            table.sort(off)
            for _,kind in ipairs(off) do add(kind,L.label(K.types[kind])) end
            for i=n+1,#self.kinds do self.kinds[i].shown=false end
            self.rest:SetText(rest>0 and T("ST_P_REST",rest,L.bytes(bytes)) or "")
            self.rest:SetShown(rest>0)
            self:Refresh()
        end
        function p:Layout(w)
            local x,inner,yy=32,w-32-PAD,10
            for _,b in ipairs(self.blocks) do
                yy=put(b.title,x,yy,inner)+2
                if b.about then yy=put(b.about,x,yy,inner)+6 end
                local cx=x
                for _,c in ipairs(b.chips) do
                    if cx>x and cx+178>x+inner then cx=x; yy=yy+26 end
                    c:ClearAllPoints(); c:SetPoint("TOPLEFT",cx,-yy); cx=cx+184
                end
                if #b.chips>0 then yy=yy+26 end
                if b.slider then b.slider:ClearAllPoints(); b.slider:SetPoint("TOPLEFT",x,-yy); yy=yy+44 end
                if b.parts then
                    local col=x+inner-200
                    local a=put(b.heads[1],col,yy,96); local c=put(b.heads[2],col+104,yy,96)
                    yy=math.max(a,c)+4
                    for _,r in ipairs(b.parts) do
                        for i,check in ipairs(r.checks) do check:ClearAllPoints(); check:SetPoint("TOPLEFT",col+36+(i-1)*104,-(yy+4)) end
                        yy=put(r.about,x,put(r.name,x,yy,inner-216)+1,inner-216)+8
                    end
                end
                if b==self.kindsBlock then
                    for _,r in ipairs(self.kinds) do
                        r.check:SetShown(r.shown); r.size:SetShown(r.shown)
                        if r.shown then
                            r.check:ClearAllPoints(); r.check:SetPoint("TOPLEFT",x,-(yy+2))
                            r.size:ClearAllPoints(); r.size:SetPoint("TOPRIGHT",-PAD,-yy); r.size:SetWidth(90)
                            yy=yy+20
                        end
                    end
                    if self.rest:IsShown() then yy=put(self.rest,x,yy+2,inner) end
                end
                yy=yy+10
            end
            self:SetSize(w,yy)
            return yy
        end
        use.panels[id]=p
        return p
    end
    use.panelFor=panelFor
    function use.toggle(id)
        use.open=use.open~=id and id or false
        view.refresh()
    end
    function use.layout(w)
        local right=use.buttonShown and 190 or 0
        if use.buttonShown then use.button:Show(); use.button:ClearAllPoints(); use.button:SetPoint("TOPRIGHT",-PAD,-PAD) else use.button:Hide() end
        local y=head(use,w,right)
        local tw=w-2*PAD
        local x=PAD
        for i,s in ipairs(use.stack) do
            if s.shown then
                local sw=math.max(2,math.floor(tw*s.share))
                s.tex:ClearAllPoints(); s.tex:SetPoint("TOPLEFT",x,-y); s.tex:SetSize(math.max(1,sw-2),12); s.tex:Show()
                x=x+sw
            else s.tex:Hide() end
        end
        y=y+26
        local wide=w>=640
        for id,p in pairs(use.panels) do if id~=use.open then p:Hide() end end
        for i,r in ipairs(use.rows) do
            local in1=r.topic and 14 or 0
            r.arrow:SetShown(r.shown and r.topic~=nil); r.hit:SetShown(r.shown and r.topic~=nil)
            if r.shown then
                if r.topic then
                    r.arrow:SetText(use.open==r.topic and "–" or "+")
                    r.arrow:ClearAllPoints(); r.arrow:SetPoint("TOPLEFT",PAD,-y)
                    r.hit:ClearAllPoints(); r.hit:SetPoint("TOPLEFT",PAD-4,-(y-4)); r.hit:SetSize(tw+8,22)
                end
                r.dot:ClearAllPoints(); r.dot:SetPoint("TOPLEFT",PAD+in1,-(y+3)); r.dot:SetSize(9,9); r.dot:Show()
                r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT",PAD+18+in1,-y); r.name:SetWidth((wide and math.floor(tw*0.3) or tw-240)-in1); r.name:Show()
                if wide then
                    r.desc:ClearAllPoints(); r.desc:SetPoint("TOPLEFT",PAD+18+math.floor(tw*0.3)+8,-(y+1)); r.desc:SetWidth(math.floor(tw*0.3)); r.desc:Show()
                else r.desc:Hide() end
                r.chip:ClearAllPoints(); r.chip:SetPoint("TOPRIGHT",-PAD,-(y-2)); r.chip:Show()
                r.share:ClearAllPoints(); r.share:SetPoint("TOPRIGHT",-(PAD+100),-y); r.share:SetWidth(120); r.share:Show()
                y=y+24
                r.sep:ClearAllPoints(); r.sep:SetPoint("TOPLEFT",PAD,-(y-6)); r.sep:SetSize(tw,1); r.sep:Show()
                if r.topic and use.open==r.topic then
                    local p=panelFor(r.topic)
                    p:ClearAllPoints(); p:SetPoint("TOPLEFT",PAD,-(y-4)); p:Show()
                    y=y+p:Layout(tw)+10
                end
            else
                r.dot:Hide(); r.name:Hide(); r.desc:Hide(); r.share:Hide(); r.chip:Hide(); r.sep:Hide()
            end
        end
        if use.moreShown then
            use.more:Show(); use.more:ClearAllPoints(); use.more:SetPoint("TOPRIGHT",-PAD,-(y+2)); y=y+28
        else use.more:Hide() end
        return y+PAD-6
    end
    use.buttonShown,use.moreShown=false,false
    sec.use=use

    -- 10 forecast (A, B)
    local fc=section(content,"ST_FC_EYEBROW","ST_FC_TITLE")
    fc.plot=CreateFrame("Frame",nil,fc)
    fc.zone=tex(fc.plot,"BACKGROUND",{0.95,0.74,0.30,0.10})
    fc.zoneLabel=text(fc.plot,"GameFontHighlightSmall","warning",false); fc.zoneLabel:SetText(T("ST_FC_ZONE"))
    fc.grid={}
    for i,v in ipairs({0,50,90}) do
        fc.grid[i]={line=tex(fc.plot,"BORDER","edge"),label=text(fc.plot,"GameFontHighlightSmall","muted",false),v=v}
        fc.grid[i].label:SetText(v.." %"); fc.grid[i].label:SetJustifyH("RIGHT")
    end
    fc.xlabels={}
    for i,d in ipairs(HORIZONS) do fc.xlabels[i]=text(fc.plot,"GameFontHighlightSmall","muted",false); fc.xlabels[i]:SetText(T("ST_H_"..d)) end
    fc.solid,fc.dashed={},{}
    fc.dot=tex(fc.plot,"OVERLAY")
    fc.legend={}
    for i=1,2 do
        fc.legend[i]={mark=tex(fc,"ARTWORK"),title=text(fc,"GameFontHighlightSmall","text",false),text=text(fc,"GameFontHighlightSmall","muted")}
    end
    fc.basisBox=CreateFrame("Frame",nil,fc,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(fc.basisBox,"dark","edge")
    fc.basis=text(fc.basisBox,"GameFontHighlightSmall","muted")
    fc.hoursLabel=text(fc,"GameFontHighlightSmall","muted",false); fc.hoursLabel:SetText(T("ST_FC_HOURS"))
    fc.hours={}
    for i,v in ipairs(HOURS) do
        fc.hours[i]=Theme.CreateButton(fc,v=="auto" and T("ST_FC_AUTO") or (v.." h"),v=="auto" and 90 or 44,22,"default",function()
            F.settings().hours=v; view.refresh()
        end)
        fc.hours[i]:SetTip(T("TIP_ST_FC_HOURS"))
        fc.hours[i].value=v
    end
    local function drawSeries(pool,values,pw,ph,color,dashed)
        local n=0
        for i=1,#values-1 do
            local x1,x2=(i-1)/(#values-1)*pw,i/(#values-1)*pw
            local y1,y2=ph*(1-values[i]),ph*(1-values[i+1])
            local pieces=1
            if dashed then pieces=math.max(1,math.floor(math.sqrt((x2-x1)^2+(y2-y1)^2)/10)) end
            for p=0,pieces-1 do
                local a,b=p/pieces,(p+(dashed and 0.55 or 1))/pieces
                n=n+1
                local l=line(pool,fc.plot,n,2,color)
                if l then
                    l:SetStartPoint("TOPLEFT",fc.plot,x1+(x2-x1)*a,-(y1+(y2-y1)*a))
                    l:SetEndPoint("TOPLEFT",fc.plot,x1+(x2-x1)*b,-(y1+(y2-y1)*b))
                end
            end
        end
        for i=n+1,#pool do pool[i]:Hide() end
    end
    function fc.layout(w)
        local y=head(fc,w)
        local wide=w>=640
        local tw=w-2*PAD
        local cw=wide and math.floor(tw*0.64) or tw
        local ph=150
        local left=40
        local pw=cw-left-10
        fc.plot:ClearAllPoints(); fc.plot:SetPoint("TOPLEFT",PAD+left,-y); fc.plot:SetSize(pw,ph)
        fc.zone:ClearAllPoints(); fc.zone:SetPoint("TOPLEFT",0,0); fc.zone:SetSize(pw,ph*0.1)
        fc.zoneLabel:ClearAllPoints(); fc.zoneLabel:SetPoint("TOPLEFT",4,-2)
        for _,g in ipairs(fc.grid) do
            local gy=ph*(1-g.v/100)
            g.line:ClearAllPoints(); g.line:SetPoint("TOPLEFT",0,-gy); g.line:SetSize(pw,1)
            g.label:ClearAllPoints(); g.label:SetPoint("RIGHT",fc.plot,"TOPLEFT",-6,-gy)
        end
        for i,l in ipairs(fc.xlabels) do
            l:ClearAllPoints(); l:SetPoint("TOP",fc.plot,"TOPLEFT",(i-1)/(#HORIZONS-1)*pw,-(ph+6))
        end
        if fc.series then
            drawSeries(fc.solid,fc.series.solid,pw,ph,fc.series.solidColor,false)
            drawSeries(fc.dashed,fc.series.dashed,pw,ph,fc.series.dashedColor,true)
            fc.dot:ClearAllPoints(); fc.dot:SetPoint("CENTER",fc.plot,"TOPLEFT",0,-ph*(1-fc.series.solid[1])); fc.dot:SetSize(8,8)
            fc.dot:SetColorTexture(unpack(fc.series.solidColor))
        end
        local chartBottom=y+ph+28
        local lx,ly,lw=wide and PAD+cw+GAP or PAD,wide and y or chartBottom+GAP,wide and tw-cw-GAP or tw
        for _,e in ipairs(fc.legend) do
            e.mark:ClearAllPoints(); e.mark:SetPoint("TOPLEFT",lx,-(ly+6)); e.mark:SetSize(16,2)
            e.title:ClearAllPoints(); e.title:SetPoint("TOPLEFT",lx+24,-ly)
            ly=put(e.text,lx+24,ly+16,lw-24)+12
        end
        local by=put(fc.basis,10,10,lw-20)+10
        fc.basisBox:ClearAllPoints(); fc.basisBox:SetPoint("TOPLEFT",lx,-ly); fc.basisBox:SetSize(lw,by)
        ly=ly+by+GAP
        fc.hoursLabel:ClearAllPoints(); fc.hoursLabel:SetPoint("TOPLEFT",lx,-ly); ly=ly+18
        local hx=lx
        for _,b in ipairs(fc.hours) do
            local bw=tonumber(b:GetWidth()) or 44
            if hx+bw>lx+lw then hx=lx; ly=ly+26 end
            b:ClearAllPoints(); b:SetPoint("TOPLEFT",hx,-ly); hx=hx+bw+6
        end
        ly=ly+26
        return math.max(chartBottom,ly)+PAD
    end
    fc.series=false
    sec.fc=fc

    -- 11 files (A)
    local files=section(content,"ST_FILES_EYEBROW","ST_FILES_TITLE")
    files.disk=text(files,"GameFontHighlightLarge","text",false); files.disk:SetJustifyH("RIGHT")
    files.diskText=text(files,"GameFontHighlightSmall","muted",false); files.diskText:SetJustifyH("RIGHT"); files.diskText:SetText(T("ST_DISK_TEXT"))
    files.rest=text(files,"GameFontHighlightSmall","muted")
    files.groups={}
    for i,g in ipairs(STORAGE_GROUPS) do
        local b=CreateFrame("Frame",nil,files,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(b,"dark","edge")
        b.title=text(b,"GameFontHighlight",g[3],false); b.title:SetText(T(g[1]))
        b.text=text(b,"GameFontHighlightSmall","muted"); b.text:SetText(T(g[2]))
        b.path=text(b,"GameFontHighlightSmall","muted")
        b.rows={}
        for j,key in ipairs(g[4]) do
            b.rows[j]={key=key,name=text(b,"GameFontHighlightSmall","text",false),value=text(b,"GameFontHighlightSmall","text",false)}
            b.rows[j].name:SetWordWrap(true)
            b.rows[j].name:SetText(T("ST_FILE_"..key)); b.rows[j].value:SetJustifyH("RIGHT")
            -- R4-69: what this file is, after a moment of hovering
            local hit=CreateFrame("Frame",nil,b); hit:EnableMouse(true)
            Theme.SetTip(hit,T("TIP_ST_FILE_"..key))
            b.rows[j].hit=hit
        end
        files.groups[i]=b
    end
    function files.layout(w)
        local y=head(files,w,140)
        files.disk:ClearAllPoints(); files.disk:SetPoint("TOPRIGHT",-PAD,-PAD)
        files.diskText:ClearAllPoints(); files.diskText:SetPoint("TOPRIGHT",-PAD,-(PAD+24))
        local tw=w-2*PAD
        local wide=w>=640
        local gw=wide and math.floor((tw-GAP)/2) or tw
        local hs={}
        for i,b in ipairs(files.groups) do
            local yy=put(b.title,12,12,gw-24)+4
            yy=put(b.text,12,yy,gw-24)+8
            for _,r in ipairs(b.rows) do
                if r.shown then
                    r.name:Show(); r.value:Show()
                    r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT",12,-yy); r.name:SetWidth(gw-100)
                    r.value:ClearAllPoints(); r.value:SetPoint("TOPRIGHT",-12,-yy)
                    local rh=math.max(18,(r.name:GetStringHeight() or 14)+4)
                    r.hit:ClearAllPoints(); r.hit:SetPoint("TOPLEFT",12,-yy); r.hit:SetSize(gw-24,rh); r.hit:Show()
                    yy=yy+rh
                else r.name:Hide(); r.value:Hide(); r.hit:Hide() end
            end
            yy=put(b.path,12,yy+4,gw-24)
            hs[i]=yy+10
        end
        for i,b in ipairs(files.groups) do
            b:ClearAllPoints()
            if wide then  -- two cards per row, both as tall as the taller one
                local left=i%2==1
                local rowHeight=math.max(hs[i],hs[left and i+1 or i-1] or 0)
                b:SetPoint("TOPLEFT",PAD+(left and 0 or gw+GAP),-y); b:SetSize(gw,rowHeight)
                if not left or i==#files.groups then y=y+rowHeight+GAP end
            else b:SetPoint("TOPLEFT",PAD,-y); b:SetSize(gw,hs[i]); y=y+hs[i]+GAP end
        end
        if files.rest:IsShown() then y=put(files.rest,PAD,y,tw) end
        return y+PAD
    end
    sec.files=files

    -- 12 questions (A)
    local faq=section(content,"ST_FAQ_EYEBROW","ST_FAQ_TITLE")
    faq.items={}
    for i=1,5 do
        local q=CreateFrame("Button",nil,faq)
        q.label=text(q,"GameFontHighlight","text"); q.label:SetText(T("ST_Q"..i))
        q.sign=text(q,"GameFontHighlight","accent",false); q.sign:SetJustifyH("RIGHT")
        q.answer=text(faq,"GameFontHighlightSmall","muted"); q.answer:SetText(T("ST_A"..i))
        q.sep=tex(faq,"BORDER","edge")
        q:SetScript("OnClick",function()
            local s=F.settings()
            s.faqOpen=s.faqOpen~=i and i or nil
            view.refresh()
        end)
        faq.items[i]=q
    end
    function faq.layout(w)
        local y=head(faq,w)
        local tw=w-2*PAD
        local open=F.settings().faqOpen
        for i,q in ipairs(faq.items) do
            q.sep:ClearAllPoints(); q.sep:SetPoint("TOPLEFT",PAD,-y); q.sep:SetSize(tw,1)
            y=y+10
            q.label:ClearAllPoints(); q.label:SetPoint("TOPLEFT",0,0); q.label:SetWidth(tw-30)
            q.sign:ClearAllPoints(); q.sign:SetPoint("TOPRIGHT",0,0)
            q.sign:SetText(open==i and "–" or "+")
            local qh=h(q.label)
            q:ClearAllPoints(); q:SetPoint("TOPLEFT",PAD,-y); q:SetSize(tw,qh)
            y=y+qh+10
            if open==i then q.answer:Show(); y=put(q.answer,PAD,y,tw)+12 else q.answer:Hide() end
        end
        return y+PAD-10
    end
    sec.faq=faq

    -- 13 paused: two ways out (C)
    local rescue=CreateFrame("Frame",nil,content)
    rescue.get=Theme.CreateCard(rescue)
    rescue.get.chip=chip(rescue.get,"warning"); rescue.get.chip:Set(T("ST_C_GET_CHIP"))
    rescue.get.title=text(rescue.get,"GameFontHighlightLarge","text"); rescue.get.title:SetText(T("ST_C_GET"))
    rescue.get.text=text(rescue.get,"GameFontHighlightSmall","text"); rescue.get.text:SetText(T("ST_C_GET_TEXT"))
    rescue.get.time=text(rescue.get,"GameFontHighlightSmall","muted"); rescue.get.time:SetText(T("ST_C_GET_TIME"))
    rescue.get.warn=text(rescue.get,"GameFontHighlightSmall","muted"); rescue.get.warn:SetText(ns.UI.CompanionNote.text(true))
    rescue.get.button=Theme.CreateButton(rescue.get,T("ST_AD_LINK"),200,28,"primary",function() if S.ShowCompanionDialog then S.ShowCompanionDialog() end end)
    rescue.del=Theme.CreateCard(rescue)
    rescue.del.chip=chip(rescue.del,"muted"); rescue.del.chip:Set(T("ST_C_DEL_CHIP"))
    rescue.del.title=text(rescue.del,"GameFontHighlightLarge","text"); rescue.del.title:SetText(T("ST_C_DEL"))
    rescue.del.text=text(rescue.del,"GameFontHighlightSmall","text"); rescue.del.text:SetText(T("ST_C_DEL_TEXT"))
    rescue.del.how=text(rescue.del,"GameFontHighlightSmall","muted",false); rescue.del.how:SetText(T("ST_C_HOW"))
    rescue.del.choice=Theme.CreateButton(rescue.del,"",300,26,"default",function()
        local entries={}
        for _,hours in ipairs(F.FREE_HOURS) do
            entries[#entries+1]={view.freeLabel(hours),function() view.freeHours=hours; view.refresh() end}
        end
        if S.BoardPopup then S.BoardPopup(rescue.del.choice,entries) end
    end)
    rescue.del.choice:SetTip(T("TIP_ST_C_HOW"))
    rescue.del.auto=Theme.CreateCheckbox(rescue.del,T("ST_C_AUTO"),function(self)
        F.setTrim(self:GetChecked() and "oldest" or "keep")
    end)
    if Theme.SetTip then Theme.SetTip(rescue.del.auto,T("TIP_ST_C_AUTO")) end
    rescue.del.warn=text(rescue.del,"GameFontHighlightSmall","warning"); rescue.del.warn:SetText(T("ST_C_WARN"))
    rescue.del.button=Theme.CreateButton(rescue.del,T("ST_C_BUTTON"),200,28,"default",function() view.deleteOnce() end)
    rescue.del.button:SetTip(T("TIP_ST_C_BUTTON"))
    rescue.del.result=text(rescue.del,"GameFontHighlightSmall","good")
    rescue.foot=text(rescue,"GameFontHighlightSmall","muted"); rescue.foot:SetText(T("ST_C_FOOT"))
    function rescue.layout(w)
        local two=w>=640
        local cw=two and math.floor((w-GAP)/2) or w
        local function card(c,items)
            local y=PAD
            c.chip:ClearAllPoints(); c.chip:SetPoint("TOPLEFT",PAD,-y); y=y+28
            for _,it in ipairs(items) do
                if rawget(it,"frame") then
                    local off=rawget(it,"off") or 0
                    it.frame:ClearAllPoints(); it.frame:SetPoint("TOPLEFT",PAD,-(y+off)); y=y+(rawget(it,"h") or 30)
                else y=put(it,PAD,y,cw-2*PAD)+8 end
            end
            return y+PAD
        end
        rescue.del.choice:SetWidth(math.max(160,cw-2*PAD))
        local label=rescue.del.auto.label
        label:SetWidth(math.max(60,cw-2*PAD-30)); label:SetWordWrap(true)
        local lh=h(label)
        local a=card(rescue.get,{rescue.get.title,rescue.get.text,rescue.get.time,{frame=rescue.get.button,h=34},rescue.get.warn})
        local b=card(rescue.del,{rescue.del.title,rescue.del.text,rescue.del.how,{frame=rescue.del.choice,h=34},{frame=rescue.del.auto,h=math.max(30,lh+12),off=math.max(0,lh/2-8)},
            rescue.del.warn,{frame=rescue.del.button,h=34},rescue.del.result})
        rescue.get:ClearAllPoints(); rescue.del:ClearAllPoints()
        local y
        if two then
            local hh=math.max(a,b)
            rescue.get:SetPoint("TOPLEFT",0,0); rescue.get:SetSize(cw,hh)
            rescue.del:SetPoint("TOPLEFT",cw+GAP,0); rescue.del:SetSize(cw,hh)
            y=hh+GAP
        else
            rescue.get:SetPoint("TOPLEFT",0,0); rescue.get:SetSize(cw,a)
            rescue.del:SetPoint("TOPLEFT",0,-(a+GAP)); rescue.del:SetSize(cw,b)
            y=a+b+2*GAP
        end
        return put(rescue.foot,0,y,w)+4
    end
    sec.rescue=rescue

    view.ORDER={A={"top","over","tiles","past","verdict","net","ad","path","use","files","faq"},
        B={"top","over","verdict","decision","ad","net","fc","use"},C={"top","over","verdict","rescue"}}

    function view.freeLabel(hours)
        local O=ns.JournalOffload
        local plan=O and O.trimPlan(hours*(F.model().bytesPerHour or F.DEFAULT_BYTES_PER_HOUR))
        if plan and plan.upto then return T("ST_C_HOURS",hours,day(plan.upto)) end
        return T("ST_C_HOURS_NODATE",hours)
    end
    function view.deleteOnce()
        local O=ns.JournalOffload
        local hours=rawget(view,"freeHours") or F.FREE_HOURS[1]
        local plan=O and O.trimPlan(hours*(F.model().bytesPerHour or F.DEFAULT_BYTES_PER_HOUR))
        if not plan then rescue.del.result:SetText(T("ST_C_NONE")); view.layout(); return end
        confirm("OMNIVIEW_STORAGE_DELETE",T("ST_C_CONFIRM",plan.upto and day(plan.upto) or "?",hours),function()
            local removed=O.trim(plan.through,"manual",hours)
            rescue.del.result:SetText(removed and T("ST_C_DONE",number(removed)) or T("ST_C_NONE"))
            if ns.StorageGuard then pcall(ns.StorageGuard.evaluate) end
            view.refresh()
        end)
    end

    function view.layout()
        local width=tonumber(scroll:GetWidth()) or 0
        if width<=0 then width=760 end
        content:SetWidth(width)
        local y=0
        local shown={}
        local state=rawget(view,"state") or "A"
        for _,id in ipairs(view.ORDER[state]) do shown[id]=true end
        for id,f in pairs(sec) do if not shown[id] then f:Hide() end end
        for _,id in ipairs(view.ORDER[state]) do
            local f=sec[id]
            if f==past and not past.available() then f:Hide() else
                f:Show()
                f:ClearAllPoints(); f:SetPoint("TOPLEFT",content,"TOPLEFT",0,-y); f:SetWidth(width)
                local hh=f.layout(width)
                f:SetHeight(hh)
                y=y+hh+GAP
            end
        end
        content:SetHeight(y)
    end
    scroll:SetScript("OnSizeChanged",function() view.layout() end)

    function view.refresh()
        local x=situation()
        view.state,view.situation=x.state,x
        local G=ns.StorageGuard
        if not x.g and G and not G.running() then G.scan(function() if view:IsShown() then view.refresh() end end) end
        local m=x.model
        local s=F.settings()
        local A,C=x.state=="A",x.state=="C"
        -- head
        top.refreshStatus()
        top.glyph:SetColor("accent")
        -- overview: one reference per statement. The share is the larger of two limits, so the amounts
        -- below always name the one that counts; the other one is mentioned, never mixed in.
        local tone=x.share>=0.97 and "danger" or x.share>=0.9 and "warning" or "good"
        oc.color,oc.share=tone,x.share
        oc.percent:SetText(x.g and (math.floor(x.share*100+0.5).." %") or "…")
        oc.percent:SetTextColor(Theme.Color(tone=="good" and "text" or tone))
        local slots=x.g~=nil
        local size=F.fileBytes()
        local used,free,total
        if slots then
            local limit=ns.StorageGuard.LIMIT
            used,free,total=T("ST_OV_VALUES",number(x.g.count)),T("ST_OV_VALUES",number(math.max(0,limit-x.g.count))),T("ST_OV_VALUES",number(limit))
            oc.basis:SetText(T("ST_OV_BASIS_slots",L.bytes(size))) 
        else
            -- before the first count: only the file size is known
            used,free,total=L.bytes(size),"–","–"
            oc.basis:SetText(T("ST_COUNTING"))
        end
        oc.amount:SetText(slots and T("ST_OV_OFV",number(x.g.count),number(ns.StorageGuard.LIMIT)) or T("ST_OV_OF",used,total))
        oc.legend[1]:SetText(T("ST_OV_L1",used)); oc.legend[2]:SetText(T("ST_OV_L2",free)); oc.legend[3]:SetText(T("ST_OV_L3",total))
        oc.legend[1]:SetTextColor(Theme.Color(tone))
        do
            local ram,why=memoryNow()
            local receipt=type(ns.StorageReceipt)=="table" and ns.StorageReceipt.version==1 and ns.StorageReceipt or nil
            local none=why=="combat" and T("ST_C_AFTER") or "–"
            for i,k in ipairs({"core","history","chat","log"}) do oc.cells[i].value:SetText(ram and L.bytes(math.floor(ram[k])) or none) end
            local pc,available=receipt and tonumber(receipt.pcRam),receipt and tonumber(receipt.pcRamAvailable)
            local valid=pc and pc>0 and available and available>=0 and available<=pc
            oc.cells[5].value:SetText(valid and L.bytes(available).." ("..pct(available/pc).." %)" or "–")
            oc.cells[6].value:SetText(F.lastRun() and (when(F.lastRun()):gsub("^%l",string.upper)) or T("ST_C_NONE_YET"))
        end
        tc.days=F.week(now(),L.lang()=="de" and "%d.%m." or "%m/%d")
        -- verdict
        local glyph,title,body
        -- QA-060: playing adds bytes, not distinct values. The growth therefore starts at the size, and the
        -- values only set the floor; starting at the larger of the two would mix both limits.
        local sizeNow,slotNow=F.sizeShare(),x.g and x.g.slotShare or 0
        local function hoursTo(target) return slotNow>=target and 0 or F.hoursUntil(sizeNow,target,m) end
        local until90,untilPause=hoursTo(0.9),hoursTo(0.99)
        if x.stage=="pause" then
            tone,glyph,title="danger","II",T("ST_V_PAUSE")
            body=A and T("ST_V_PAUSE_A") or T("ST_V_PAUSED_TEXT",pct(x.share),when(s.pausedAt))
        elseif x.stage=="protect" or x.stage=="emergency" then
            tone,glyph="warning","!"
            title=A and T("ST_V_TIGHT") or T("ST_V_SAVE")
            body=A and T("ST_V_TIGHT_A") or T("ST_V_SAVE_TEXT",hoursText(untilPause))
        elseif A then
            tone,glyph,title="good","OK",T("ST_V_OK")
            body=F.lastRun() and T("ST_V_OK_TEXT",when(F.lastRun())) or T("ST_V_OK_NOTIME")
        elseif x.mode=="oldest" then
            tone,glyph,title="good","OK",T("ST_V_TRIM")
            body=T("ST_V_TRIM_TEXT",pct(x.at),hoursText(F.hoursFor(x.at,m)))
        else
            tone,glyph,title="warning","!",T("ST_V_FEWER")
            body=T("ST_V_FEWER_TEXT",hoursText(until90))
        end
        verdict.tone=tone
        verdict.badge:SetColorTexture(Theme.Color(tone))
        verdict.glyph:SetText(glyph)
        verdict.title:SetText(title); verdict.body:SetText(body)
        local r,g,b=Theme.Color(tone)
        verdict.tint:SetColorTexture(r,g,b,0.10)
        Theme.SetBorderColor(verdict,tone)
        verdict.explain:SetText(C and T("ST_V_PAUSED_RIGHT") or "")
        verdict.explain:SetShown(C)
        ad.plain=A
        ad.eyebrow:SetText(T(A and "ST_CMP_EYEBROW" or "ST_AD_EYEBROW"))
        ad.heading:SetText(T(A and "ST_CMP_TITLE" or "ST_AD_TITLE"))
        ad.intro:SetText(T(A and "ST_CMP_TEXT" or "ST_AD_TEXT"))
        -- tiles (A)
        local J=ns.ReloadedJournal
        local store=J and J.store
        local live=store and store.size-store.base or 0
        local first=store and store.size>store.base and call(store.Get,store,store.base+1)
        local firstAt=first and first.observedAt
        local span=firstAt and math.max(0,(now()-firstAt)/86400) or 0
        local t1=tiles.items[1]
        t1.label:SetText(T("ST_TILE_FILE"))
        t1.value:SetText(span<1 and T("ST_SPAN_TODAY") or span<14 and T("ST_SPAN_DAYS",math.floor(span+0.5)) or span<60 and T("ST_SPAN_WEEKS",math.floor(span/7+0.5))
            or T("ST_SPAN_MONTHS",math.floor(span/30.4+0.5)))
        t1.note:SetText(T("ST_TILE_FILE_TEXT",number(live)))
        local t2=tiles.items[2]
        local St=ns.JournalStats
        local days=St and St.days and St.days() or {}
        local reach=firstAt
        local history=type(ns.StorageReceipt)=="table" and tonumber(ns.StorageReceipt.historyBytes)
        if history and history>0 and days[1] then
            local y4,mo,d=tostring(days[1]):match("^(%d+)%-(%d+)%-(%d+)$")
            if y4 then reach=call(function() return time({year=tonumber(y4),month=tonumber(mo),day=tonumber(d),hour=12}) end) or reach end
        end
        t2.label:SetText(T("ST_TILE_REACH")); t2.value:SetText(reach and T("ST_TILE_REACH_VALUE",day(reach)) or "–"); t2.note:SetText(T("ST_TILE_REACH_TEXT"))
        local loaded=ns.WorkspaceHistory and ns.WorkspaceHistory.info()
        if loaded and loaded.since and loaded.loaded<loaded.total then t2.value:SetText(T("ST_TILE_REACH_VALUE",day(loaded.since))) end
        past.update()
        local t3=tiles.items[3]
        local receipt=type(ns.ArchiveReceipt)=="table" and ns.ArchiveReceipt or nil
        t3.label:SetText(T("ST_TILE_SAFE")); t3.value:SetText(number(receipt and tonumber(receipt.through) or (store and store.base) or 0))
        t3.value:SetTextColor(Theme.Color("good")); t3.note:SetText(T("ST_TILE_SAFE_TEXT"))
        local t4=tiles.items[4]
        local log=_G.OmniViewCombatLog
        if type(log)~="table" then
            local load=(C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
            if type(load)=="function" then pcall(load,"OmniView_CombatLog") end
            log=_G.OmniViewCombatLog
        end
        local sessions=type(log)=="table" and type(log.sessions)=="table" and #log.sessions or 0
        t4.label:SetText(T("ST_TILE_LOG")); t4.value:SetText(sessions>0 and T("ST_TILE_LOG_VALUE",number(sessions)) or T("ST_TILE_LOG_NONE"))
        t4.note:SetText(T("ST_TILE_LOG_TEXT"))
        -- decision (B)
        for _,o in ipairs(decision.options) do
            o.selected=o.mode==x.mode
            o.radio:SetText(o.selected and "(o)" or "( )")
            Theme.SetBorderColor(o,o.selected and "warning" or "edge")
        end
        decision.options[1].est:SetText(T("ST_KEEP_EST",hoursText(untilPause)))
        local keepHours=F.hoursFor(x.at,m)
        local perDay=math.max(m.hoursPerDay or F.DEFAULT_HOURS_PER_DAY,0.1)
        decision.options[2].est:SetText(T("ST_OLD_EST",hoursText(keepHours),L.number(math.floor(perDay*10+0.5)/10),L.number(math.floor(keepHours/perDay+0.5))))
        oldest.atLabel:SetText(T("ST_OLD_AT",pct(x.at)))
        for _,bt in ipairs(oldest.thresholds) do
            bt:SetLabel((math.abs(bt.at-x.at)<1e-9 and "» " or "")..(bt.at==F.TRIM_DEFAULT and T("ST_OLD_RECOMMENDED",pct(bt.at)) or pct(bt.at).." %"))
        end
        local perHour=L.number(math.floor(F.sharePerHour(m)*1000+0.5)/10)
        decision.basis:SetText(m.quality=="default" and T("ST_DEC_DEFAULT",perHour) or T("ST_DEC_BASIS",m.days or 0,perHour))
        -- safety net
        local trimming=not A and x.mode=="oldest"
        net.count=trimming and 2 or 4
        local stageIndex={ok=1,notice=1,warning=1,protect=2,emergency=3,pause=4}
        net.hereIndex=x.g and (trimming and (x.share>=x.at and 2 or 1) or stageIndex[x.stage]) or false
        if net.hereIndex then
            local low=trimming and (net.hereIndex==1 and 0 or x.at) or NET_BOUNDS[net.hereIndex]
            local high=trimming and (net.hereIndex==1 and x.at or 1) or NET_BOUNDS[net.hereIndex+1]
            net.hereAt=math.max(0,math.min(1,(x.share-low)/(high-low)))
        end
        for i,c in ipairs(net.cols) do
            if trimming and i<=2 then
                c.range:SetText(T(i==1 and "ST_NET_T1R" or "ST_NET_T2R",pct(x.at)))
                c.name:SetText(T(i==1 and "ST_NET_1N" or "ST_NET_T2N"))
                c.records:SetText(T("ST_RECORDS",T("ST_NET_1W")))
                c.desc:SetText(T(i==1 and "ST_NET_T1T" or "ST_NET_T2T"))
                c.bar:SetColorTexture(unpack(NET_COLORS[i==1 and 1 or 2]))
            else
                c.range:SetText(T("ST_NET_"..i.."R")); c.name:SetText(T("ST_NET_"..i.."N"))
                c.records:SetText(T("ST_RECORDS",T("ST_NET_"..i.."W"))); c.desc:SetText(T("ST_NET_"..i.."T"))
                c.bar:SetColorTexture(unpack(NET_COLORS[i]))
            end
        end
        net.noteShown=A
        net.noteText:SetText(T("ST_NET_NOTE_A"))
        net.boxesShown=not A and not trimming
        -- what takes the space
        use.buttonShown=not A
        use.intro:SetText(T(A and "ST_USE_TEXT_A" or "ST_USE_TEXT_B"))
        local list,total=usage()
        local all=s.breakdownAll==true
        local rows={}
        if all then
            for gi,g in ipairs(list) do
                for _,ty in ipairs(g.types) do rows[#rows+1]={label=ty.label,desc=g.label,bytes=ty.bytes,color=PALETTE[math.min(gi,#PALETTE)]} end
            end
            table.sort(rows,function(a,b) return a.bytes>b.bytes end)
        else
            -- R4-171 step 32.5: every topic has its own line; the small ones only share the grey in the bar
            for gi,g in ipairs(list) do rows[#rows+1]={topic=g.id,label=g.label,desc=g.desc,bytes=g.bytes,color=PALETTE[math.min(gi,#PALETTE)]} end
        end
        for i=1,7 do
            local st=use.stack[i]
            if not st then st={tex=tex(use,"ARTWORK")}; use.stack[i]=st end
            local gi=list[i]
            local bytes=0
            if i<7 then bytes=gi and gi.bytes or 0 else for j=7,#list do bytes=bytes+list[j].bytes end end
            st.share=total>0 and bytes/total or 0
            st.shown=st.share>0
            st.tex:SetColorTexture(unpack(PALETTE[i]))
        end
        for i,row in ipairs(rows) do
            local r=use.row(i)
            r.shown=true; r.topic=row.topic
            if row.topic and use.open==row.topic then panelFor(row.topic):Fill(list[i]) end
            r.dot:SetColorTexture(unpack(row.color))
            r.name:SetText(row.label); r.desc:SetText(row.desc or "")
            local share=total>0 and row.bytes/total or 0
            r.share:SetText((share>0 and share<0.01 and "<1" or pct(share)).." % · "..L.bytes(row.bytes))
            local key=share>=0.15 and "ST_CHIP_HUNGRY" or share>=0.08 and "ST_CHIP_MID" or "ST_CHIP_LOW"
            r.chip:Set(T(key),key=="ST_CHIP_HUNGRY" and "warning" or key=="ST_CHIP_MID" and "muted" or "good")
        end
        if #rows==0 then
            local r=use.row(1); r.shown=true; r.topic=nil
            r.dot:SetColorTexture(0,0,0,0); r.name:SetText(T("ST_USE_EMPTY")); r.desc:SetText(""); r.share:SetText(""); r.chip:Set("")
            rows[1]=true
        end
        for i=#rows+1,#use.rows do use.rows[i].shown=false end
        use.moreShown=#list>0
        use.more:SetLabel(T(all and "ST_USE_LESS" or "ST_USE_ALL"))
        -- forecast
        local perDayShare=F.sharePerHour(m)*perDay
        local steady=math.min(x.share,math.max(0.01,F.shareOfBytes(F.steady(m) or 0)))
        local cap=(not A and x.mode=="oldest") and x.at or 0.99
        local without,with={},{}
        for i,d in ipairs(HORIZONS) do
            without[i]=math.min(cap,math.max(slotNow,sizeNow+perDayShare*d))
            with[i]=i==1 and x.share or steady
        end
        local amber,teal={0.91,0.66,0.48,1},{0.52,0.73,0.67,1}
        local daysTo90=until90/perDay
        fc.intro:SetText(T("ST_FC_TEXT_B"))
        do -- shown without Companion only: with it the curve would be flat and say nothing
            fc.series={solid=without,dashed=with,solidColor=amber,dashedColor=teal}
            fc.legend[1].title:SetText(T("ST_FC_NOW_B"))
            if x.mode=="oldest" then fc.legend[1].text:SetText(T("ST_FC_NOW_TRIM_T",pct(x.at)))
            elseif x.share<0.9 and daysTo90<=730 then fc.legend[1].text:SetText(T("ST_FC_NOW_B_T",inTime(daysTo90),hoursText(until90)))
            else fc.legend[1].text:SetText(T("ST_FC_WITHOUT_NEVER")) end
            fc.legend[1].mark:SetColorTexture(unpack(amber))
            fc.legend[2].title:SetText(T("ST_FC_WITH_B")); fc.legend[2].text:SetText(T("ST_FC_WITH_B_T",pct(steady)))
            fc.legend[2].mark:SetColorTexture(unpack(teal))
        end
        fc.basis:SetText(m.quality=="default" and T("ST_FC_BASIS_DEFAULT") or T("ST_FC_BASIS",m.days or 0))
        for _,bt in ipairs(fc.hours) do
            local active=tostring(bt.value)==tostring(s.hours or "auto")
            bt:SetLabel((active and "» " or "")..(bt.value=="auto" and T("ST_FC_AUTO") or (bt.value.." h")))
        end
        -- files (A)
        local mm=type(ns.StorageReceipt)=="table" and ns.StorageReceipt.version==1 and ns.StorageReceipt or nil
        local stamp=mm and tonumber(mm.measuredAt)
        files.intro:SetText(stamp and T("ST_FILES_TEXT",day(stamp).." "..fmt("%H:%M",stamp)) or T("ST_FILES_NONE"))
        for _,bx in ipairs(files.groups) do
            for _,row in ipairs(bx.rows) do
                local v=mm and mm[row.key]
                if row.key=="accountBytes" then v=F.lastAccountBytes() end
                row.shown=type(v)=="number" and v>=0 and v<2^53
                if row.shown then row.value:SetText(L.bytes(v)) end
            end
        end
        local paths=type(ns.StoragePaths)=="table" and ns.StoragePaths or {}
        for i,path in ipairs({T("ST_PATH_GAME"),paths.archive or false,paths.exports or false}) do
            files.groups[i].path:SetText(type(path)=="string" and T("ST_PATH_AT",(path:gsub("|","||"))) or T("ST_PATH_UNKNOWN"))
        end
        local rest=mm and (tonumber(mm.programBytes) or 0)+(tonumber(mm.reportBytes) or 0) or 0
        files.rest:SetText(rest>0 and T("ST_FILES_REST",L.bytes(rest)) or ""); files.rest:SetShown(rest>0)
        local disk=mm and tonumber(mm.diskBytes)
        files.disk:SetText(disk and T("ST_DISK",L.bytes(disk)) or "")
        if disk then files.diskText:Show() else files.diskText:Hide() end
        -- paused (C)
        view.freeHours=rawget(view,"freeHours") or F.FREE_HOURS[1]
        rescue.del.choice:SetLabel(view.freeLabel(view.freeHours))
        rescue.del.auto:SetChecked(x.mode=="oldest")
        view.layout()
    end
end

S.RegisterPage("storage","NAV_STORAGE",build,function(view) view.refresh() end)
