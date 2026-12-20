local _,ns=...
-- In-game AI export and orders for the Companion.
local S=ns.UI.Standalone
local L=ns.Locale
local X=ns.AIBrief
local function T(key,...) return L.get(key,...) end

local TEXT={
    de={
        EX_PERIOD_HEAD="Zeitraum",EX_PERIOD_ALL="Gesamter Zeitraum",EX_PERIOD_RESET="Alles",
        EX_SESSIONS="Sitzungen: alle",EX_SESSIONS_N="Sitzungen: %d gewählt",EX_SESSIONS_TITLE="Erkannte Sitzungen (je Einloggen)",
        EX_SESSIONS_TIP="Wähle eine oder mehrere Sitzungen. Der Export enthält dann nur diese, und „Zeitraum optimieren“ nimmt daraus die meiste Spielzeit, die passt.",
        EX_SESSIONS_ALL="Alle Sitzungen",EX_SESSIONS_NONE="Noch keine Sitzungen erkannt.",EX_SESSIONS_DONE="Fertig",
        EX_ACTUAL="Geprüfter Exportzeitraum: %s",EX_PERIOD_CHANGE="Kalender öffnen und Anfang und Ende wählen.",
        EX_SOURCE_COUNT="%d von %d Datenquellen ausgewählt",EX_SOURCE_SEARCH="Datenquellen suchen",
        EX_SOURCE_RESET="Vorauswahl wiederherstellen",EX_LIGHT="Leicht-Auswahl",
        EX_LIGHT_TIP="Hakt nur die Quellen für eine Geschichte deiner Spielzeit an: Quests, Gold, Gebiete, Ziele, Kills, Fähigkeiten, Erfahrung und Beute, alles als Einzelzeilen. Das sind etwa 40.000 Zeichen je Spielstunde statt mehrerer Millionen für alles. Die Häkchen siehst und änderst du in der Liste.",
        EX_TOPICS="Themen",EX_TOPIC_HOLDS="Enthält %d Datenquellen: %s",EX_TOPIC_SHARE="Letzte 30 Tage: %s, das sind %s %% der Aufzeichnung.",
        EX_TOPIC_TIP="Ein Häkchen wählt alle Datenquellen dieses Themas, ohne Häkchen fallen sie weg. Was ein anderes angehaktes Thema auch enthält, bleibt drin. Einzelne Häkchen unten kannst du weiter ändern. In der Vorauswahl bleiben die großen Quellen mit jedem Einzelwert des Spiels aus („Spielereignisse“ und „Spielabfragen“).",
        EX_TOPIC_ALL="Alle Themen",EX_TOPIC_ALL_TIP="Wählt alle Themen und damit alle Datenquellen.",
        EX_TOPIC_gold="Gold & Handel",EX_TOPIC_loot="Beute & Farmen",EX_TOPIC_progress="Fortschritt",
        EX_TOPIC_combat="Kampf & PvP",EX_TOPIC_meter="Schadensmesser",EX_TOPIC_world="Wege & Welt",EX_TOPIC_social="Chat & Mitspieler",
        EX_TOPIC_messages="Spielmeldungen",EX_TOPIC_addons="Andere Add-ons",EX_TOPIC_technical="Technik",
        EX_TOPIC_TIP_messages="Systemmeldungen und NPC-Sprache zeigen zum Beispiel, was das Spiel gemeldet oder ein NPC gesagt hat.",
        EX_TOPIC_TIP_addons="Zeigt, welche Add-ons Daten liefern, zum Beispiel Marktpreise oder Kampfstatistiken.",
        EX_TOPIC_TIP_technical="Hilft bei Fragen zu Aufzeichnungslücken, Einstellungen und Leistung des Spiels. Für Fragen zu deinem Spiel brauchst du es nicht, darum ist es in der Vorauswahl aus. Ältere Rohdaten aus Versionen bis 0.2.72 stehen auch hier.",
        EX_TOPIC_TIP_meter="Was der Schadensmesser des Spiels nach jedem Kampf zeigt: Schaden, Heilung und mehr je Teilnehmer und je Zauber. Sehr umfangreich und darum in der Vorauswahl aus.",
        EX_Q_LOOT="Was habe ich wo erbeutet?",EX_Q_WORLD="Wo war ich unterwegs?",
        EX_OPTIMIZE="Zeitraum optimieren",EX_OPTIMIZING="Suche passenden Abschnitt …",
        EX_TOO_LARGE="Zu groß für eine Nachricht. Optimiere den Zeitraum oder aktiviere mehrere Teile.",
        EX_FITS="Passt in eine Chatnachricht",EX_OPTIMIZED="Optimierter Zeitraum übernommen",
        EX_QUESTIONS="Was lässt sich damit beantworten?",
        EX_Q_ADVENTURE="Wie lief mein Abenteuer ab? Erzähle es als Geschichte.",
        EX_Q_MONEY="Wie viel Gold kam rein oder ging raus?",EX_Q_PROGRESS="Was habe ich geschafft (Kills, EP, Quests)?",
        EX_Q_CHAT="Was wurde im Chat gesagt?",EX_Q_CAST="Welche Zauber habe ich gewirkt?",
        EX_Q_PLAYERS="Wann bin ich welchen Spielern begegnet?",
        EX_Q_MESSAGES="Was haben das Spiel und NPCs gemeldet?",
        EX_Q_ADDONS="Welche Add-on-Anbindungen waren aktiv?",
        EX_Q_TECHNICAL="Wo gab es Aufzeichnungslücken?",
        EX_Q_ON="Quellen dabei",EX_Q_PART="Teilweise · fehlt: %s",EX_Q_OFF="Fehlt: %s",EX_Q_EMPTY="Im Zeitraum fehlen Daten: %s",
        EX_PERIOD_TEXT="%s bis %s",EX_PSEUDO="Namen pseudonymisieren",
        EX_BRIEF="Textpakete …",EX_BRIEF_TIP="Ein Thema und einen Charakter wählen. Das Paket deckt den gewählten Zeitraum in einem kopierbaren Text ab.",
        EX_BRIEF_WAIT="Die Spieldaten werden noch geladen. Versuche es gleich erneut.",
        EX_BRIEF_COPY="Ein Text (%s). Mit Strg+C kopieren und in die KI einfügen.",
        EX_RUN="KI-Export erstellen",EX_EXTENDED="Erweiterter Export …",EX_ASK_AI="Hilfe zum KI-Export",
        EX_SPLIT_TIP="Größere Zeiträume kannst du in Teilen im selben Chat auswerten. Das geht auch ohne Abo und Companion, wenn deine KI Textchats im Gastmodus anbietet.",
        EX_BUSY="Wird berechnet … %d %%",EX_BUSY_BUILD="Erstelle Teile … %d %% · Abbrechen",EX_BUSY_WAIT="Bitte kurz warten: OmniView rechnet noch aus, wie groß dein Export wird. Danach wird der Knopf frei.",
        EX_BUSY_PARTS="OmniView schreibt gerade alle Teile. Ein Klick auf den Knopf bricht ab.",
        EX_MANY="Etwa %s Teile. Das ist zu viel zum Kopieren: Wähle einen kürzeren Zeitraum oder weniger Themen, oder nimm mit „<“ nur die neuesten Teile. Alles auf einmal gibt es als Datei über „%s“.",
        EX_FITTING="Prüfe den gewählten Zeitraum …",EX_EMPTY="Für diese Quellen liegen im gewählten Zeitraum keine Ereignisse vor.",
        EX_NO_OPTIMUM="Die aufgezeichneten Einträge sind für eine Chatnachricht zu groß. Wähle weniger Quellen oder nutze den erweiterten Export.",
        EX_FAILED="Export fehlgeschlagen: %s",EX_CHANGED="Die Auswahl hat sich geändert. Wähle den Zeitraum erneut.",
        EX_DONE="%s Ereignisse · %s",EX_SKIPPED_ONE="1 Eintrag ist größer als eine Nachricht und fehlt · mit „In mehrere Teile aufteilen“ kommt er vollständig mit",
        EX_SKIPPED="%s Einträge sind größer als eine Nachricht und fehlen · mit „In mehrere Teile aufteilen“ kommen sie vollständig mit",EX_COPY="Alles ist markiert. Strg+C kopiert den Text.",
        EX_WINDOW="OmniView KI-Export",EX_COPY_REJECTED="Das Spiel hat den Text abgelehnt.",EX_JOURNAL="Das Journal ist noch nicht bereit.",
        EX_MULTIPART="In mehrere Teile aufteilen",
        EX_MULTIPART_TIP="Die Erklärungen stehen nur in Teil 1, die weiteren Teile enthalten nur Daten. Kopiere jeden Teil mit Strg+C. Füge ihn mit Strg+V als eigene Nachricht in denselben KI-Chat ein. Kehre zurück und klicke auf „Nächster Teil“. Stelle deine Gesamtfrage nach dem letzten Teil.",
        EX_MULTIPART_READY="%d Teile zum Kopieren",
        EX_PARTS_TIP="Anzahl der Teile. Beim Anhaken steht hier, wie viele für deine ganze Auswahl nötig sind; mehr geht nicht. Mit dem linken Pfeil nimmst du weniger, dann bestimmt „Ende behalten“ oder „Anfang behalten“, was hineinkommt.",
        EX_PARTS_LESS="Ein Teil weniger",EX_PARTS_MORE="Ein Teil mehr",
        EX_PARTS_CUT="%d Teile mit den neuesten Daten · für den ganzen Zeitraum etwa %d Teile",
        EX_PARTS_CUT_START="%d Teile ab dem Anfang · für den ganzen Zeitraum etwa %d Teile",
        EX_PARTS_FROM_END="Ende behalten",EX_PARTS_FROM_START="Anfang behalten",
        EX_PARTS_FROM_TIP="Reichen die Teile nicht für den ganzen Zeitraum, bestimmt das, was hineinkommt: „Ende behalten“ nimmt die neuesten Daten und reicht so weit zurück wie möglich, „Anfang behalten“ beginnt am Anfang des Zeitraums und reicht so weit nach vorn wie möglich. Klicken wechselt.",
        EX_PART_TITLE="KI-Export · Teil %d von %d",
        EX_PART_COPY="Drücke Strg+C und sende diesen Teil mit Strg+V als eigene Nachricht im selben KI-Chat.",
        EX_PART_NEXT="Kehre danach zu OmniView zurück und klicke auf „Nächster Teil“.",
        EX_PART_LAST="Wenn du diesen letzten Teil gesendet hast, stelle im Chat deine Frage zum gesamten Export.",
        EX_PART_TOO_LARGE="Ein Teil passt nicht in eine Nachricht. Wähle weniger Quellen oder nutze den erweiterten Export.",
        EX_ARCHIVE="Für archivierte Daten, einzelne Kampflog-Treffer und große Dateien gibt es den erweiterten Export mit dem Companion.",
        EX_SESSIONS_ARCHIVE="Archiv",EX_SESSIONS_PAGE="%d–%d von %d",EX_SESSIONS_NEWER="Neuere",EX_SESSIONS_OLDER="Ältere",
        EX_SESSIONS_PAGE_TIP="Blättert durch alle Sitzungen seit der Installation. Das Mausrad geht auch.",
        EX_SESSIONS_NOTE="„Archiv“: wird erst aus dem Archiv geladen. Dabei kann es kurz ruckeln.",
        EX_ARCHIVE_LOADING="Sitzungen werden aus dem Archiv geladen. Dabei kann es kurz ruckeln …",
        EX_ARCHIVE_COMBAT="Archivierte Sitzungen werden erst nach dem Kampf geladen.",
        EX_ARCHIVE_NONE="Das Archiv fehlt im Spiel. Über „%s“ exportiert der Companion diese Sitzungen.",
        EX_ARCHIVE_LOST="%s Einträge dieser Sitzungen hat nur noch der Companion („%s“).",
        DLG_TITLE="Erweiterter Export mit dem OmniView Companion",
        DLG_TEXT="Größere Exporte, archivierte Daten und Dateien erstellt der OmniView Companion (Windows) außerhalb des Spiels.\n\n%sWähle Text (für den Chat mit einer KI) oder SQLite-Datenbank (eine Datei mit allen Einzelheiten des Zeitraums). Das Spiel speichert den Auftrag beim Neuladen der Oberfläche; ein laufender Companion erledigt ihn dann von selbst, ohne dass du WoW schließen musst.",
        DLG_RETRY="Jetzt Oberfläche neu laden",DLG_CLOSE="Schließen",
        DLG_GET="Kein aktuelles Lebenszeichen. Wenn der Companion schon installiert ist, starte ihn. Andernfalls kopiere den Download-Link mit Strg+C und füge ihn im Browser ein.\n\n",
        DLG_QUEUED="Auftrag angelegt. Bleibt dieses Fenster offen, nach dem Kampf neu laden oder /reload eingeben. Ein laufender Companion erledigt den Auftrag danach von selbst.",
        DLG_QUEUE_RELOAD="Text-Auftrag und neu laden",
        DLG_QUEUE_SQLITE="SQLite-Auftrag und neu laden",
        DLG_RELOAD_HINT="Ein Klick legt den Auftrag an und lädt die Oberfläche neu (wie /reload). Läuft der Companion, erledigt er ihn sofort, sonst bei seinem nächsten Start."},
    en={
        EX_PERIOD_HEAD="Period",EX_PERIOD_ALL="All dates",EX_PERIOD_RESET="Reset dates",
        EX_SESSIONS="Sessions: all",EX_SESSIONS_N="Sessions: %d chosen",EX_SESSIONS_TITLE="Detected sessions (one per login)",
        EX_SESSIONS_TIP="Choose one or more sessions. The export then holds only those, and Optimize period takes the most play time from them that fits.",
        EX_SESSIONS_ALL="All sessions",EX_SESSIONS_NONE="No sessions detected yet.",EX_SESSIONS_DONE="Done",
        EX_ACTUAL="Checked export period: %s",EX_PERIOD_CHANGE="Open the calendar and choose a start and end.",
        EX_SOURCE_COUNT="%d of %d sources selected",EX_SOURCE_SEARCH="Search sources",
        EX_SOURCE_RESET="Restore preset",EX_LIGHT="Light choice",
        EX_LIGHT_TIP="Ticks only the sources for a story of your play time: quests, gold, zones, targets, kills, abilities, experience and loot, all as single lines. That is about 40,000 characters per hour of play instead of several million for everything. You see and change the ticks in the list.",
        EX_TOPICS="Topics",EX_TOPIC_HOLDS="Holds %d data sources: %s",EX_TOPIC_SHARE="Last 30 days: %s, that is %s %% of the recording.",
        EX_TOPIC_TIP="A tick selects every data source of this topic, removing it drops them. Sources another ticked topic also holds stay in. You can still change single boxes below. The preset leaves out the large sources with every single value of the game (\"Game events\" and \"Game queries\").",
        EX_TOPIC_ALL="All topics",EX_TOPIC_ALL_TIP="Selects every topic and so every data source.",
        EX_TOPIC_gold="Gold & trade",EX_TOPIC_loot="Loot & farming",EX_TOPIC_progress="Progress",
        EX_TOPIC_combat="Combat & PvP",EX_TOPIC_meter="Damage meter",EX_TOPIC_world="Travel & world",EX_TOPIC_social="Chat & players",
        EX_TOPIC_messages="Game messages",EX_TOPIC_addons="Other add-ons",EX_TOPIC_technical="Technical",
        EX_TOPIC_TIP_messages="System messages and NPC speech show what the game reported or what an NPC said.",
        EX_TOPIC_TIP_addons="Shows which add-ons provide data, such as market prices or combat statistics.",
        EX_TOPIC_TIP_technical="Helps with questions about recording gaps, settings and performance of the game. You do not need it for questions about your play, so the preset leaves it out. Older raw data from versions up to 0.2.72 is here as well.",
        EX_TOPIC_TIP_meter="What the game's damage meter shows after each fight: damage, healing and more per participant and per spell. Very large, so the preset leaves it out.",
        EX_Q_LOOT="What did I loot and where?",EX_Q_WORLD="Where did I travel?",
        EX_OPTIMIZE="Optimize period",EX_OPTIMIZING="Finding a period that fits …",
        EX_TOO_LARGE="Too large for one message. Optimize the period or turn on multipart export.",
        EX_FITS="Fits in one chat message",EX_OPTIMIZED="Optimized period selected",
        EX_QUESTIONS="What can you answer?",
        EX_Q_ADVENTURE="What happened on my adventure? Tell it as a story.",
        EX_Q_MONEY="How much gold came in or went out?",EX_Q_PROGRESS="What did I achieve (kills, XP, quests)?",
        EX_Q_CHAT="What was said in chat?",EX_Q_CAST="Which spells did I cast?",
        EX_Q_PLAYERS="When did I encounter other players?",
        EX_Q_MESSAGES="What did the game and NPCs report?",
        EX_Q_ADDONS="Which add-on connections were active?",
        EX_Q_TECHNICAL="Where were there gaps in the recording?",
        EX_Q_ON="Sources included",EX_Q_PART="Partial · missing: %s",EX_Q_OFF="Missing: %s",EX_Q_EMPTY="No data in period: %s",
        EX_PERIOD_TEXT="%s to %s",EX_PSEUDO="Pseudonymize names",
        EX_BRIEF="Text packages …",EX_BRIEF_TIP="Choose a topic and character. The package covers the selected period in one copyable text.",
        EX_BRIEF_WAIT="Game data is still loading. Try again shortly.",
        EX_BRIEF_COPY="One text (%s). Copy with Ctrl+C and paste it into your AI.",
        EX_RUN="Create AI export",EX_EXTENDED="Extended export …",EX_ASK_AI="AI export help",
        EX_SPLIT_TIP="Analyze longer periods in parts in the same chat. This also works without a subscription or the Companion if your AI offers guest text chats.",
        EX_BUSY="Calculating … %d %%",EX_BUSY_BUILD="Creating parts … %d %% · Cancel",EX_BUSY_WAIT="One moment: OmniView is still working out how large your export will be. Then the button unlocks.",
        EX_BUSY_PARTS="OmniView is writing all parts. Click the button to cancel.",
        EX_MANY="About %s parts. That is too much to copy: choose a shorter period or fewer topics, or press \"<\" for only the newest parts. Everything at once is available as a file through \"%s\".",
        EX_FITTING="Checking the chosen period …",EX_EMPTY="There are no events from these sources in the selected period.",
        EX_NO_OPTIMUM="The recorded entries are too large for a chat message. Choose fewer sources or use the extended export.",
        EX_FAILED="Export failed: %s",EX_CHANGED="The selection changed. Select the period again.",
        EX_DONE="%s events · %s",EX_SKIPPED_ONE="1 entry is larger than one message and missing · Split into multiple parts includes it completely",
        EX_SKIPPED="%s entries are larger than one message and missing · Split into multiple parts includes them completely",EX_COPY="Everything is selected. Press Ctrl+C to copy.",
        EX_WINDOW="OmniView AI export",EX_COPY_REJECTED="The game rejected the text.",EX_JOURNAL="The journal is still loading.",
        EX_MULTIPART="Split into multiple parts",
        EX_MULTIPART_TIP="Explanations are in part 1 only, the other parts hold data only. Copy each part with Ctrl+C. Paste and send it as a separate message in the same AI chat. Return and click Next part. Ask your overall question after sending the last part.",
        EX_MULTIPART_READY="%d parts ready to copy",
        EX_PARTS_TIP="Number of parts. When you tick the box, this shows how many your whole choice needs; more is not possible. The left arrow takes fewer, then Keep the end or Keep the start decides what goes in.",
        EX_PARTS_LESS="One part less",EX_PARTS_MORE="One part more",
        EX_PARTS_CUT="%d parts with the newest data · about %d parts for the whole period",
        EX_PARTS_CUT_START="%d parts from the start · about %d parts for the whole period",
        EX_PARTS_FROM_END="Keep the end",EX_PARTS_FROM_START="Keep the start",
        EX_PARTS_FROM_TIP="When the parts cannot hold the whole period, this decides what goes in: Keep the end takes the newest data and reaches back as far as it can, Keep the start begins at the start of the period and reaches forward as far as it can. Click to switch.",
        EX_PART_TITLE="AI export · Part %d of %d",
        EX_PART_COPY="Press Ctrl+C, then paste and send this part as a separate message in the same AI chat.",
        EX_PART_NEXT="Return to OmniView and click Next part after sending it.",
        EX_PART_LAST="After sending this last part, ask your question about the whole export.",
        EX_PART_TOO_LARGE="A part cannot fit into one message. Choose fewer sources or use the extended export.",
        EX_ARCHIVE="Use the extended Companion export for archived data, individual combat log hits and large files.",
        EX_SESSIONS_ARCHIVE="Archive",EX_SESSIONS_PAGE="%d–%d of %d",EX_SESSIONS_NEWER="Newer",EX_SESSIONS_OLDER="Older",
        EX_SESSIONS_PAGE_TIP="Turns the pages of all sessions since the installation. The mouse wheel works too.",
        EX_SESSIONS_NOTE="\"Archive\": has to be loaded from the archive first. The game may stutter briefly.",
        EX_ARCHIVE_LOADING="Loading sessions from the archive. The game may stutter briefly …",
        EX_ARCHIVE_COMBAT="Archived sessions are loaded after combat.",
        EX_ARCHIVE_NONE="The archive is missing in the game. With \"%s\" the Companion exports these sessions.",
        EX_ARCHIVE_LOST="Only the Companion still has %s records of these sessions (\"%s\").",
        DLG_TITLE="Extended export with the OmniView Companion",
        DLG_TEXT="Larger exports, archived data and files are created by the OmniView Companion (Windows) outside the game.\n\n%sChoose text (for a chat with an AI) or SQLite database (one file with every detail of the period). The game saves the order when the interface reloads; a running Companion then does it on its own, without closing WoW.",
        DLG_RETRY="Reload interface now",DLG_CLOSE="Close",
        DLG_GET="No recent heartbeat. If the Companion is installed, start it. Otherwise copy the download link with Ctrl+C and paste it into your browser.\n\n",
        DLG_QUEUED="Order saved. If this window stays open, reload after combat or enter /reload. A running Companion then does the order on its own.",
        DLG_QUEUE_RELOAD="Text order and reload",
        DLG_QUEUE_SQLITE="SQLite order and reload",
        DLG_RELOAD_HINT="One click creates the order and reloads the interface (like /reload). A running Companion does it right away, otherwise at its next start."},
}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do L.TEXT[lang][k]=v end end

local function dialog()
    local Theme=ns.Theme
    if S.exportDialog then return S.exportDialog end
    local d=Theme.CreateWindow("OmniViewExportCompanionDialog",560,350)
    Theme.CreateHeader(d,T("DLG_TITLE"),"")
    local text=Theme.CreateText(d,"GameFontHighlightSmall","text")
    text:SetPoint("TOPLEFT",16,-Theme.HEADER_HEIGHT-12); text:SetPoint("RIGHT",-16,0)
    text:SetJustifyH("LEFT")
    local link=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
    link:SetSize(528,26); link:SetPoint("TOPLEFT",text,"BOTTOMLEFT",0,-14)
    Theme.ApplyBackdrop(link,"dark","accent")
    link:SetFontObject("GameFontHighlight"); link:SetTextInsets(8,8,0,0); link:SetAutoFocus(false)
    link:SetText(X.DOWNLOAD)
    link:SetScript("OnTextChanged",function(self,user) if user then self:SetText(X.DOWNLOAD); self:HighlightText() end end)
    link:SetScript("OnEditFocusGained",function(self) self:HighlightText() end)
    link:SetScript("OnEscapePressed",function(self) self:ClearFocus(); d:Hide() end)
    d.link=link
    -- R4-205/R4-206: link and Windows notice unless the game has a recent Companion signal
    local warn=Theme.CreateText(d,"GameFontHighlightSmall","muted")
    warn:SetPoint("TOPLEFT",link,"BOTTOMLEFT",0,-10); warn:SetPoint("RIGHT",-16,0); warn:SetJustifyH("LEFT")
    warn:SetText(ns.UI.CompanionNote.text())
    d.warn=warn
    function d.fit()
        local offer=ns.UI.CompanionNote.offer()
        text:SetText(T("DLG_TEXT",offer and T("DLG_GET") or "")); link:SetShown(offer); warn:SetShown(offer)
        local function high(fs) return math.ceil(fs.GetStringHeight and tonumber(fs:GetStringHeight()) or 60) end
        d:SetHeight(Theme.HEADER_HEIGHT+12+high(text)+(offer and 14+26+10+high(warn) or 0)+14+high(d.status)+46+8)
        return offer
    end
    local status=Theme.CreateText(d,"GameFontHighlightSmall","muted")
    status:SetPoint("BOTTOMLEFT",16,46); status:SetPoint("RIGHT",-16,0); status:SetJustifyH("LEFT")
    d.status=status
    -- one order per opening of the dialog; a second click only reloads (the order is already saved)
    local function order(output)
        return function(self)
            if not d.queued then
                d.queued=X.queueJob(nil,output)
                d.queue:SetLabel(T("DLG_RETRY")); d.queueSqlite:SetLabel(T("DLG_RETRY"))
            end
            status:SetText(T("DLG_QUEUED"))
            if ns.ReloadButton then ns.ReloadButton.click() end
        end
    end
    local queue=Theme.CreateButton(d,T("DLG_QUEUE_RELOAD"),200,26,"primary",order(nil))
    queue:SetPoint("BOTTOMLEFT",16,12)
    local queueSqlite=Theme.CreateButton(d,T("DLG_QUEUE_SQLITE"),210,26,"primary",order("sqlite"))
    queueSqlite:SetPoint("LEFT",queue,"RIGHT",8,0)
    local close=Theme.CreateButton(d,T("DLG_CLOSE"),100,26,"default",function() d:Hide() end)
    close:SetPoint("BOTTOMRIGHT",-16,12)
    d.queue,d.queueSqlite=queue,queueSqlite
    S.exportDialog=d
    return d
end
function S.ShowCompanionDialog()
    local d=dialog()
    S.ShowWindowChild(d)
    d.queued=false
    d.queue:SetLabel(T("DLG_QUEUE_RELOAD"))
    d.queueSqlite:SetLabel(T("DLG_QUEUE_SQLITE"))
    d.status:SetText(T("DLG_RELOAD_HINT"))
    if d.fit() then
        d.link:SetFocus()
        d.link:HighlightText()
    end
    return d
end

local function build(view)
    local Theme=ns.Theme
    local refresh,checkPeriod
    local preview,issue,optimizing,optimized
    -- R4-158: parts the whole choice needs, measured while no own number was set (a new choice resets it)
    local autoParts
    local request,pending,requestedKey,checkedKey=0,false
    local byteLimit=X.BYTE_LIMIT
    -- R4-154 (owner 18.12.2026): no detail level any more ("zu unaussagekräftig und verwirrend");
    -- topics and the source list decide, the page starts with the period
    local dateFormat=L.lang()=="de" and "%d.%m.%Y %H:%M:%S" or "%Y-%m-%d %H:%M:%S"
    local periodHead=Theme.CreateText(view,"GameFontNormalSmall","muted")
    periodHead:SetPoint("TOPLEFT",0,-10)
    periodHead:SetText(T("EX_PERIOD_HEAD"))
    local choosePeriod=Theme.CreateButton(view,T("EX_PERIOD_ALL"),326,24,"default",function()
        local from,to=X.period()
        local now=time()
        S.OpenDates(function(range)
            if not X.setPeriod(range.from,range.to) then return false end
            refresh()
            return true
        end,from or now-6*86400,to or now)
    end)
    choosePeriod:SetPoint("LEFT",periodHead,"RIGHT",12,0)
    choosePeriod:SetTip(T("EX_PERIOD_CHANGE"))
    local clearPeriod=Theme.CreateButton(view,T("EX_PERIOD_RESET"),84,24,"default",function()
        X.setSessions()
        X.setPeriod()
        refresh()
    end)
    clearPeriod:SetPoint("LEFT",choosePeriod,"RIGHT",6,0)
    -- R4-153: logins to combine; the export and the optimizer stay inside the chosen ones
    local sessionPanel
    local function duration(seconds)
        seconds=math.max(0,math.floor(seconds or 0))
        local h,m=math.floor(seconds/3600),math.floor(seconds%3600/60)
        return h>0 and ("%d h %02d min"):format(h,m) or ("%d min"):format(math.max(m,seconds>0 and 1 or 0))
    end
    local function openSessions(anchor)
        local list=X.sessionList()
        local PAGE=14
        local spans={}
        for _,e in ipairs(list) do spans[e.id]=e end
        local panel=sessionPanel
        if not panel then
            panel=CreateFrame("Frame",nil,S.frame or UIParent,Theme.BACKDROP_TEMPLATE)
            Theme.ApplyBackdrop(panel,"header","edge")
            panel:SetFrameStrata("FULLSCREEN_DIALOG"); panel:EnableMouse(true); panel:SetClampedToScreen(true)
            panel.title=Theme.CreateText(panel,"GameFontNormalSmall","muted")
            panel.title:SetPoint("TOPLEFT",10,-8)
            panel.rows={}
            panel.all=Theme.CreateButton(panel,T("EX_SESSIONS_ALL"),130,22,"default",function()
                X.setSessions(); refresh(); panel.fill()
            end)
            panel.done=Theme.CreateButton(panel,T("EX_SESSIONS_DONE"),90,22,"default",function()
                if S.ClosePopup then S.ClosePopup() end
                panel:Hide()
            end)
            -- R4-174: every session since the installation, page by page (buttons or mouse wheel)
            panel.newer=Theme.CreateButton(panel,T("EX_SESSIONS_NEWER"),80,22,"default",function() panel.turn(-1) end)
            panel.older=Theme.CreateButton(panel,T("EX_SESSIONS_OLDER"),80,22,"default",function() panel.turn(1) end)
            panel.newer:SetTip(T("EX_SESSIONS_PAGE_TIP")); panel.older:SetTip(T("EX_SESSIONS_PAGE_TIP"))
            panel.page=Theme.CreateText(panel,"GameFontNormalSmall","muted")
            panel.note=Theme.CreateText(panel,"GameFontNormalSmall","muted")
            panel:EnableMouseWheel(true)
            panel:SetScript("OnMouseWheel",function(_,delta) panel.turn(delta>0 and -1 or 1) end)
            sessionPanel=panel
        end
        local offset,archived=0,false
        for _,e in ipairs(list) do archived=archived or e.archived end
        panel.title:SetText(#list>0 and T("EX_SESSIONS_TITLE") or T("EX_SESSIONS_NONE"))
        local format=date or os.date
        panel.fill=function()
            local chosen=X.sessions() or {}
            for _,row in ipairs(panel.rows) do row:Hide() end
            for i=1,math.min(PAGE,#list-offset) do
                local e=list[offset+i]
                local box=panel.rows[i]
                if not box then
                    box=Theme.CreateCheckbox(panel,"",function(self)
                        local ids={}
                        for id in pairs(X.sessions() or {}) do ids[#ids+1]=id end
                        if self:GetChecked() then ids[#ids+1]=self.id
                        else for k=#ids,1,-1 do if ids[k]==self.id then table.remove(ids,k) end end end
                        X.setSessions(ids,self.spans)
                        refresh()
                    end)
                    box:SetPoint("TOPLEFT",10,-8-i*22)
                    panel.rows[i]=box
                end
                box.id,box.spans=e.id,spans
                local text=format(dateFormat,e.from)
                if not e.guess then text=text.." – "..format("%H:%M",e.to) end
                text=text.." · "..(e.name or "?")
                if not e.guess then text=text.." · "..duration(e.to-e.from) end
                if e.archived then text=text.." · "..T("EX_SESSIONS_ARCHIVE") end
                if box.label and box.label.SetText then box.label:SetText(text) end
                box:SetHitRectInsets(0,-400,-3,-3)
                box:SetChecked(chosen[e.id]==true)
                box:Show()
            end
            panel.page:SetText(#list>PAGE and T("EX_SESSIONS_PAGE",offset+1,math.min(offset+PAGE,#list),#list) or "")
            panel.newer:SetEnabled(offset>0)
            panel.older:SetEnabled(offset+PAGE<#list)
        end
        panel.turn=function(step)
            local last=math.max(0,math.floor((#list-1)/PAGE)*PAGE)
            local at=math.max(0,math.min(last,offset+step*PAGE))
            if at~=offset then offset=at; panel.fill() end
        end
        panel.fill()
        local paged=#list>PAGE
        local bottom=36
        panel.newer:SetShown(paged); panel.older:SetShown(paged)
        panel.newer:ClearAllPoints(); panel.newer:SetPoint("BOTTOMLEFT",10,bottom+4)
        panel.older:ClearAllPoints(); panel.older:SetPoint("LEFT",panel.newer,"RIGHT",6,0)
        panel.page:ClearAllPoints(); panel.page:SetPoint("LEFT",panel.older,"RIGHT",12,0)
        if paged then bottom=bottom+30 end
        panel.note:SetText(archived and T("EX_SESSIONS_NOTE") or "")
        panel.note:ClearAllPoints(); panel.note:SetPoint("BOTTOMLEFT",10,bottom+4)
        if archived then bottom=bottom+20 end
        local height=8+(math.min(PAGE,#list)+1)*22+bottom
        panel:SetSize(480,height)
        panel.all:ClearAllPoints(); panel.all:SetPoint("BOTTOMLEFT",10,8)
        panel.done:ClearAllPoints(); panel.done:SetPoint("BOTTOMRIGHT",-10,8)
        panel:ClearAllPoints()
        panel:SetPoint("TOPLEFT",anchor,"BOTTOMLEFT",0,-2)
        if S.ShowPopup then S.ShowPopup(panel) else panel:Show() end
        return panel
    end
    local chooseSessions
    chooseSessions=Theme.CreateButton(view,T("EX_SESSIONS"),150,24,"default",function() openSessions(chooseSessions) end)
    chooseSessions:SetPoint("LEFT",clearPeriod,"RIGHT",6,0)
    chooseSessions:SetTip(T("EX_SESSIONS_TIP"))

    local packs
    packs=Theme.CreateButton(view,T("EX_BRIEF"),135,24,"primary",function()
        local P,B=ns.WorkspaceProvider,ns.WorkspaceBrief
        local copy=ns.UI.CopyWindow
        if not P.ensure() then
            copy:ShowText("",T("EX_BRIEF"),T("EX_BRIEF_WAIT"))
            return
        end
        local actors=B.characters()
        if #actors==0 then copy:ShowText("",T("EX_BRIEF"),T("EX_EMPTY")); return end
        local entries={}
        local function open(topic,id)
            local from,to=X.period()
            local title=B.label(topic,L.lang())
            local text,why=B.build(topic,id,from,to,X.sessions(),X.settings().pseudonymize,L.lang())
            local message=text and T("EX_BRIEF_COPY",L.bytes(#text))
                or T(why=="indexing" and "EX_BRIEF_WAIT" or why=="too-large" and "EX_TOO_LARGE" or "EX_EMPTY")
            copy:ShowText(text or "",title,message)
        end
        for _,id in ipairs(B.TOPICS) do
            local topic=id
            local title=B.label(topic,L.lang())
            if #actors==1 then entries[#entries+1]={title,function() open(topic,actors[1].id) end}
            else
                local choices={}
                for _,entry in ipairs(actors) do
                    local actor=entry
                    choices[#choices+1]={actor.name or ("#"..actor.id),function() open(topic,actor.id) end}
                end
                entries[#entries+1]={title,sub=choices}
            end
        end
        S.BoardPopup(packs,entries)
    end)
    packs:SetPoint("TOPRIGHT",0,-36)
    packs:SetTip(T("EX_BRIEF_TIP"))
    view.packs=packs

    local topicTitle=Theme.CreateText(view,"GameFontNormalSmall","muted")
    topicTitle:SetPoint("TOPLEFT",0,-36)
    local allTopics=Theme.CreateCheckbox(view,T("EX_TOPIC_ALL"),function(self)
        X.setAllTopics(self:GetChecked()==true)
        refresh()
    end)
    allTopics:SetPoint("LEFT",topicTitle,"RIGHT",16,0)
    Theme.SetTip(allTopics,T("EX_TOPIC_ALL_TIP"))
    local topicButtons={}
    local topicTips={messages="EX_TOPIC_TIP_messages",addons="EX_TOPIC_TIP_addons",technical="EX_TOPIC_TIP_technical",meter="EX_TOPIC_TIP_meter"}
    local previous
    for index,id in ipairs(X.TOPICS) do
        -- R4-155: each topic names how many sources it brings and which ones
        local kinds=X.topicKinds(id)
        local box=Theme.CreateCheckbox(view,T("EX_TOPIC_"..id).." ("..#kinds..")",function(self)
            X.setTopic(id,self:GetChecked()==true)
            refresh()
        end)
        if index==1 or index==7 then box:SetPoint("TOPLEFT",0,index==1 and -56 or -78)
        else box:SetPoint("LEFT",previous.label,"RIGHT",14,0) end
        local names={}
        for _,kind in ipairs(kinds) do
            local entry=ns.Catalog.types[kind]
            names[#names+1]=entry and L.label(entry) or kind
        end
        table.sort(names)
        box.tipHead,box.tipTail=T(topicTips[id] or "EX_TOPIC_TIP"),T("EX_TOPIC_HOLDS",#names,table.concat(names,", "))
        Theme.SetTip(box,box.tipHead.."\n\n"..box.tipTail)
        topicButtons[id]=box
        previous=box
    end

    -- R4-171 step 32.5: each topic's part of the last 30 days, measured when the page opens
    function view.topicShares()
        local by,all={},0
        for _,e in ipairs(ns.Forecast and ns.Forecast.volumeByType() or {}) do by[e.kind]=e.bytes; all=all+e.bytes end
        for id,box in pairs(topicButtons) do
            local bytes=0
            for _,kind in ipairs(X.topicKinds(id)) do bytes=bytes+(by[kind] or 0) end
            local part=all>0 and bytes/all*100 or 0
            Theme.SetTip(box,box.tipHead..(bytes>0 and "\n\n"..T("EX_TOPIC_SHARE",L.bytes(bytes),part<1 and "<1" or string.format("%.0f",part)) or "").."\n\n"..box.tipTail)
        end
    end

    local selected,groups={},{}
    local function types(category)
        if not groups[category] then groups[category]=ns.Recording.typesOf(category) end
        return groups[category]
    end
    local function count(kinds)
        local on=0
        for _,kind in ipairs(kinds) do if selected[kind] then on=on+1 end end
        return on,#kinds
    end
    local model={}
    function model.state(node)
        if node.kind then return selected[node.kind] and "on" or "off" end
        local on,total=count(types(node.category))
        return on==0 and "off" or on==total and "on" or "some"
    end
    function model.info(node)
        if node.category then
            local on,total=count(types(node.category))
            return on.."/"..total
        end
    end
    function model.toggle(node)
        local kinds=node.kind and {node.kind} or types(node.category)
        X.setSources(kinds,model.state(node)~="on")
        refresh()
    end
    local examples=Theme.CreatePanel(view,"dark","border")
    examples:SetPoint("TOPRIGHT",0,-139)
    examples:SetPoint("BOTTOMRIGHT",0,108)
    examples:SetWidth(262)
    local title=Theme.CreateText(examples,"GameFontNormalSmall","text")
    title:SetPoint("TOPLEFT",10,-9)
    title:SetText(T("EX_QUESTIONS"))
    local scroll=CreateFrame("ScrollFrame",nil,examples,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",8,-28); scroll:SetPoint("BOTTOMRIGHT",-26,5)
    local list=CreateFrame("Frame",nil,scroll)
    list:SetSize(216,1)
    scroll:SetScrollChild(list)
    scroll:SetScript("OnSizeChanged",function(_,width) list:SetWidth(width) end)
    local questions={
        {key="ADVENTURE","world.zone","movement.block","quest.state","npc.gossip","chat.message",
            "combat.player","player.aura","player.cast","combat.kill","item.action","game.notice"},
        {key="MONEY","economy.delta"},
        {key="LOOT","item.lootsource","item.lootposition"},
        {key="PROGRESS","player.xp","quest.state"},
        {key="CHAT","chat.message"},
        {key="CAST","player.cast"},
        {key="WORLD","world.zone","movement.block"},
        {key="PLAYERS","combat.player","combat.presence"},
        {key="MESSAGES","game.notice"},
        {key="ADDONS","integration.status"},
        {key="TECHNICAL","coverage.gap","journal.recording"},
    }
    for _,q in ipairs(questions) do
        q.title=Theme.CreateText(list,"GameFontHighlightSmall","text")
        q.state=Theme.CreateText(list,"GameFontNormalSmall","muted")
        for _,label in ipairs({q.title,q.state}) do
            label:SetJustifyH("LEFT")
            label:SetWordWrap(true)
            label:SetPoint("RIGHT",-2,0)
        end
        q.title:SetText(T("EX_Q_"..q.key))
    end
    local function refreshQuestions()
        local y=0
        for _,q in ipairs(questions) do
            local absent,empty={},{}
            for _,kind in ipairs(q) do
                local label=L.label(ns.Catalog.types[kind])
                if not selected[kind] then absent[#absent+1]=label
                elseif preview and not preview.counts[kind] then empty[#empty+1]=label end
            end
            local hint=T("EX_Q_ON")
            if #absent>0 then hint=T(#absent==#q and "EX_Q_OFF" or "EX_Q_PART",table.concat(absent,", ")) end
            if #empty>0 then
                local missing=T("EX_Q_EMPTY",table.concat(empty,", "))
                hint=#absent>0 and hint.." · "..missing or missing
            end
            q.title:SetPoint("TOPLEFT",0,-y)
            q.state:SetText(hint)
            y=y+q.title:GetStringHeight()+2
            q.state:SetPoint("TOPLEFT",0,-y)
            y=y+q.state:GetStringHeight()+9
        end
        list:SetHeight(math.max(1,y))
    end
    local tree=ns.UI.Tree.Create(view,model)
    tree.box:SetPoint("TOPLEFT",0,-139)
    tree.box:SetPoint("BOTTOMRIGHT",examples,"BOTTOMLEFT",-12,0)
    local sourceCount=Theme.CreateText(view,"GameFontNormalSmall","muted")
    local search=S.SearchBox(view,210,function(value) tree:SetQuery(value) end,T("EX_SOURCE_SEARCH"))
    search:SetPoint("TOPLEFT",0,-107)
    sourceCount:SetPoint("LEFT",search,"RIGHT",10,0)
    local light=Theme.CreateButton(view,T("EX_LIGHT"),174,24,"default",function()
        X.setLight()
        refresh()
    end)
    Theme.SetTip(light,T("EX_LIGHT_TIP"))
    local resetSources=Theme.CreateButton(view,T("EX_SOURCE_RESET"),174,24,"default",function()
        X.resetSources()
        refresh()
    end)
    resetSources:SetPoint("TOPRIGHT",0,-107)
    light:SetPoint("RIGHT",resetSources,"LEFT",-8,0)

    local period=Theme.CreateText(view,"GameFontHighlightSmall","text")
    period:SetPoint("BOTTOMLEFT",0,86)
    period:SetPoint("RIGHT",0,0)
    period:SetJustifyH("LEFT")
    local stats=Theme.CreateText(view,"GameFontHighlightSmall","muted")
    stats:SetPoint("BOTTOMLEFT",0,68)
    stats:SetPoint("RIGHT",0,0)
    stats:SetJustifyH("LEFT")
    local function exportStats(fit)
        local summary=T("EX_DONE",L.number(fit.rows),L.bytes(fit.bytes))
        if fit.skipped>0 then
            summary=summary.." · "..T(fit.skipped==1 and "EX_SKIPPED_ONE" or "EX_SKIPPED",L.number(fit.skipped))
            local kind=next(fit.omitted)
            if kind and not next(fit.omitted,kind) then
                local entry=ns.Catalog.types[kind]
                summary=summary.." ("..(entry and L.label(entry) or kind)..")"
            end
        end
        return summary
    end

    local pseudo=Theme.CreateCheckbox(view,T("EX_PSEUDO"),function(self)
        X.setPseudonymize(self:GetChecked()==true)
        refresh()
    end)
    pseudo:SetPoint("BOTTOMLEFT",0,45)
    local multipart=Theme.CreateCheckbox(view,T("EX_MULTIPART"),function(self)
        X.setMultipart(self:GetChecked()==true)
        refresh()
    end)
    multipart:SetPoint("LEFT",pseudo.label,"RIGHT",16,0)
    Theme.SetTip(multipart,T("EX_MULTIPART_TIP"))
    -- R4-154: number of parts, one step per arrow, the number between the arrows
    local function shownParts()
        return X.partCount() or (preview and (preview.parts and #preview.parts or preview.estimate)) or X.PART_MIN
    end
    -- R4-158 (owner 18.12.2026): "es macht keinen sinn dass man jetzt mehr parts auswählen kann als eigentlich
    -- überhaupt notwendig wären": the needed number is the upper end; reaching it means "as many as needed".
    local function neededParts()
        if preview and preview.estimate then return preview.estimate end
        if not (preview and preview.parts) then return nil end
        if not X.partCount() then return #preview.parts end
        return autoParts or preview.needed
    end
    local function stepParts(delta)
        local now=shownParts()
        local need=neededParts()
        -- from thousands of parts one step down is a number somebody can really copy
        if delta<0 and not X.partCount() and now>X.BUILD_NOW then now=X.BUILD_NOW+1 end
        local n=math.max(X.PART_MIN,math.min(X.PART_MAX,now+delta))
        if need and n>=need then X.setPartCount(nil) else X.setPartCount(n) end
        refresh()
    end
    local partsLess=Theme.CreateButton(view,"<",22,20,"default",function() stepParts(-1) end)
    partsLess:SetPoint("LEFT",multipart.label,"RIGHT",10,0)
    partsLess:SetTip(T("EX_PARTS_LESS"))
    local partsCount=Theme.CreateText(view,"GameFontHighlight","text")
    partsCount:SetPoint("LEFT",partsLess,"RIGHT",0,0)
    partsCount:SetWidth(30)
    partsCount:SetJustifyH("CENTER")
    local partsMore=Theme.CreateButton(view,">",22,20,"default",function() stepParts(1) end)
    partsMore:SetPoint("LEFT",partsCount,"RIGHT",0,0)
    partsMore:SetTip(T("EX_PARTS_MORE"))
    Theme.SetTip(partsLess,T("EX_PARTS_TIP")); Theme.SetTip(partsMore,T("EX_PARTS_TIP"))
    -- R4-156: with fewer parts than needed, keep the start or the end of the period
    local partsFrom=Theme.CreateButton(view,"",150,20,"default",function()
        X.setPartsFrom(X.partsFrom()=="start" and "end" or "start")
        refresh()
    end)
    partsFrom:SetPoint("LEFT",partsMore,"RIGHT",10,0)
    Theme.SetTip(partsFrom,T("EX_PARTS_FROM_TIP"))

    local message=Theme.CreateText(view,"GameFontHighlightSmall","muted")
    message:SetPoint("LEFT",multipart.label,"RIGHT",16,0)
    message:SetPoint("RIGHT",0,0)
    message:SetJustifyH("LEFT")
    message:SetWordWrap(true)

    local building
    local openParts
    local run=Theme.CreateButton(view,T("EX_RUN"),230,28,"primary",function()
        if building then -- R4-208: the long way can be stopped
            building=false
            X.cancel()
            refresh()
            return
        end
        if not preview or X.running or X.fitting then return end
        if preview.estimate then checkPeriod(false,true); return end
        openParts()
    end)
    -- R4-208 (owner 20.12.2026): "es muss halt deutlicher gemacht werden, dass da gerade was berechnet wird": the
    -- button itself shows the progress and says why it cannot be clicked yet
    local bar=run:CreateTexture(nil,"BORDER")
    bar:SetTexture("Interface\\Buttons\\WHITE8X8")
    bar:SetPoint("TOPLEFT",1,-1); bar:SetPoint("BOTTOMLEFT",1,1)
    bar:SetVertexColor(Theme.Color("accent"))
    bar:SetAlpha(0.45); bar:Hide()
    local shownBusy=false
    local function showProgress()
        if not pending then
            if shownBusy then
                shownBusy=false
                bar:Hide(); run:SetLabel(T("EX_RUN")); run.paint(run,false)
            end
            return
        end
        local p=X.progress
        local part=p and p.total>0 and math.min(1,p.done/p.total) or 0
        shownBusy=true
        run:SetLabel(T(building and "EX_BUSY_BUILD" or "EX_BUSY",math.floor(part*100)))
        run.label:SetTextColor(Theme.Color("text"))
        bar:SetWidth(math.max(1,(run:GetWidth()-2)*part)); bar:Show()
    end
    local waited=0
    view:HookScript("OnUpdate",function(_,elapsed)
        waited=waited+(elapsed or 0)
        if waited<0.1 then return end
        waited=0
        if pending or shownBusy then showProgress() end
    end)
    view:HookScript("OnHide",function() if not X.fitting then X.forgetScan() end end)
    openParts=function()
        local frame=ns.UI.CopyWindow
        local parts=preview.parts
        if parts and #parts>1 then
            local function showPart(index)
                local part=parts[index]
                local note=T("EX_PART_COPY").." "..T(index<#parts and "EX_PART_NEXT" or "EX_PART_LAST")
                local format=date or os.date
                local dates=T("EX_PERIOD_TEXT",format(dateFormat,part.lo),format(dateFormat,part.hi))
                frame:ShowText(part.output,T("EX_PART_TITLE",index,#parts),dates.." · "..exportStats(part).."\n"..note,
                    {index=index,total=#parts,show=showPart})
                if frame.frame and frame.frame.Raise then frame.frame:Raise() end
            end
            showPart(1)
            return
        end
        local content=parts and parts[1] or preview
        frame:ShowText(content.output,T("EX_WINDOW"),period:GetText().." · "..exportStats(preview).."\n"..T("EX_COPY"))
        if not frame.lost then
            if frame.frame and frame.frame.Raise then frame.frame:Raise() end
            return
        end
        local held=tonumber(frame.held) or 0
        frame:Hide()
        if byteLimit==X.BYTE_LIMIT then
            byteLimit=held>0 and math.floor(held*0.9) or math.floor(X.BYTE_LIMIT*0.6)
            checkPeriod(false)
        else
            preview,issue=nil,"copy"
            refresh(false)
        end
    end
    run:SetPoint("BOTTOMLEFT",0,5)
    local optimize=Theme.CreateButton(view,T("EX_OPTIMIZE"),160,28,"default",function()
        if issue=="too-large" and not X.settings().multipart then checkPeriod(true) end
    end)
    optimize:SetPoint("LEFT",run,"RIGHT",8,0)
    local extended=Theme.CreateButton(view,T("EX_EXTENDED"),150,28,"default",function() S.ShowCompanionDialog() end)
    extended:SetPoint("LEFT",optimize,"RIGHT",8,0)
    extended:SetTip(T("EX_ARCHIVE"))
    local help=Theme.CreateButton(view,T("EX_ASK_AI"),140,28,"default",function()
        S.Select("help")
        ns.UI.Help.Select(S.views.help,"ai_data")
    end)
    help:SetPoint("BOTTOMRIGHT",0,5)
    help:SetTip(T("EX_SPLIT_TIP"))

    local errors={empty="EX_EMPTY",journal="EX_JOURNAL",changed="EX_CHANGED",copy="EX_COPY_REJECTED",["too-large"]="EX_TOO_LARGE"}
    refresh=function(recheck)
        local settings=X.settings()
        local busy=pending or X.fitting or X.running
        selected=X.selection(settings.profile)
        local on,total=count(types("all"))
        if recheck~=false then
            local key=X.previewKey()
            if on==0 then
                request=request+1
                pending,preview,issue,checkedKey=false,nil,"empty",key
            elseif key~=checkedKey and (not pending or key~=requestedKey) then
                checkPeriod(false)
                return
            end
        end
        pseudo:SetChecked(settings.pseudonymize==true)
        multipart:SetChecked(settings.multipart==true)
        local split=settings.multipart==true
        partsLess:SetShown(split); partsCount:SetShown(split); partsMore:SetShown(split)
        local short=split and X.partCount()~=nil and preview and preview.needed~=nil
        partsFrom:SetShown(short or false)
        partsFrom:SetLabel(T(X.partsFrom()=="start" and "EX_PARTS_FROM_START" or "EX_PARTS_FROM_END"))
        message:ClearAllPoints()
        message:SetPoint("LEFT",short and partsFrom or split and partsMore or multipart.label,"RIGHT",16,0)
        message:SetPoint("RIGHT",0,0)
        if split then
            local n=shownParts()
            partsCount:SetText(pending and not X.partCount() and "…" or tostring(n))
            local need=neededParts()
            partsLess:SetEnabled(n>X.PART_MIN and not pending)
            partsMore:SetEnabled(X.partCount()~=nil and (need==nil or n<need) and not pending)
        end
        local from,to=X.period()
        local format=date or os.date
        choosePeriod:SetLabel(from and T("EX_PERIOD_TEXT",format(dateFormat,from),format(dateFormat,to)) or T("EX_PERIOD_ALL"))
        clearPeriod:SetShown(from~=nil)
        local chosen=X.sessions()
        local n=0
        for _ in pairs(chosen or {}) do n=n+1 end
        chooseSessions:SetLabel(n>0 and T("EX_SESSIONS_N",n) or T("EX_SESSIONS"))
        local active=X.topics()
        topicTitle:SetText(T("EX_TOPICS"))
        allTopics:SetChecked(X.allTopicsSelected(active))
        for id,button in pairs(topicButtons) do
            button:SetChecked(active and active[id]==true or false)
        end
        sourceCount:SetText(T("EX_SOURCE_COUNT",on,total))
        resetSources:SetEnabled(X.customSources())
        light:SetEnabled(not X.isLight())
        tree:Refresh()
        refreshQuestions()
        if preview then
            period:SetText(T("EX_ACTUAL",T("EX_PERIOD_TEXT",format(dateFormat,preview.lo),format(dateFormat,preview.hi))))
            stats:SetText(exportStats(preview))
        else
            period:SetText("")
            stats:SetText("")
        end
        message:SetTextColor(Theme.Color((pending or issue or preview and preview.estimate) and "accent" or "muted"))
        if pending then message:SetText(T(optimizing and "EX_OPTIMIZING" or building and "EX_BUSY_PARTS" or "EX_BUSY_WAIT"))
        elseif preview and preview.estimate then message:SetText(T("EX_MANY",L.number(preview.estimate),T("EX_EXTENDED")))
        elseif preview and preview.parts and preview.needed then
            message:SetText(T(X.partsFrom()=="start" and "EX_PARTS_CUT_START" or "EX_PARTS_CUT",#preview.parts,preview.needed))
        elseif preview and preview.parts and #preview.parts>1 then message:SetText(T("EX_MULTIPART_READY",#preview.parts))
        elseif preview then message:SetText(T(optimized and "EX_OPTIMIZED" or "EX_FITS"))
        elseif issue=="too-large" and settings.multipart then message:SetText(T("EX_PART_TOO_LARGE"))
        elseif issue=="too-large" and optimizing then message:SetText(T("EX_NO_OPTIMUM"))
        elseif issue then message:SetText(T(errors[issue] or "EX_FAILED",tostring(issue)))
        else message:SetText("") end
        if X.archivedChosen()>0 then
            if issue=="combat" then message:SetText(T("EX_ARCHIVE_COMBAT"))
            elseif not X.archiveReady() then message:SetText(T("EX_ARCHIVE_NONE",T("EX_EXTENDED")))
            elseif pending and not optimizing then message:SetText(T("EX_ARCHIVE_LOADING"))
            elseif preview and (preview.lost or 0)>0 then
                message:SetText((message:GetText() or "").." "..T("EX_ARCHIVE_LOST",L.number(preview.lost),T("EX_EXTENDED")))
            end
        end
        run:SetEnabled(building==true or not busy and preview~=nil)
        showProgress()
        optimize:SetEnabled(not busy and issue=="too-large" and not settings.multipart)
        extended:SetEnabled(on>0)
    end
    checkPeriod=function(fitPeriod,full)
        building=full==true
        request=request+1
        local current=request
        local after=C_Timer and C_Timer.After
        pending,requestedKey,checkedKey=true,X.previewKey(),nil
        preview,issue,optimizing,optimized=nil,nil,fitPeriod,false
        local function start()
            if request~=current then return end
            if after and (X.fitting or X.running) then after(0.05,start); return end
            local key=X.previewKey()
            requestedKey=key
            local ok,err=X.prepare(nil,function(fit,why)
                if request~=current then return end
                if why=="changed" and X.previewKey()~=key then
                    checkPeriod(fitPeriod,full)
                    return
                end
                if fit and fitPeriod and fit.cut then
                    X.setPeriod(fit.lo,fit.hi)
                    optimized=true
                end
                pending,preview,issue,building=false,fit,why,false
                if fit and fit.parts and not X.partCount() then autoParts=#fit.parts elseif fit and fit.estimate then autoParts=fit.estimate end
                checkedKey=optimized and X.previewKey() or key
                refresh(false)
                if full and fit and fit.parts then openParts() end
            end,byteLimit,fitPeriod,X.settings().multipart==true,full)
            if not ok and err and request==current then
                building=false
                pending,issue,checkedKey=false,err,key
                refresh(false)
                -- R4-174: archived sessions wait for the end of combat
                local function again()
                    if request~=current or not view:IsShown() then return end
                    if InCombatLockdown() then after(1,again) else checkPeriod(fitPeriod) end
                end
                if err=="combat" and after then after(1,again) end
            end
        end
        refresh(false)
        if after and not fitPeriod then after(0.12,start) else start() end
    end
    view.update=refresh
    -- for the tests and the tour: the controls of the page
    view.chooseSessions,view.openSessions=chooseSessions,openSessions
    view.choosePeriod,view.clearPeriod,view.allTopics,view.topics=choosePeriod,clearPeriod,allTopics,topicButtons
    view.light=light
    view.partsLess,view.partsCount,view.partsMore,view.partsFrom=partsLess,partsCount,partsMore,partsFrom
    view.tree,view.sourceCount,view.resetSources,view.pseudo,view.multipart=tree,sourceCount,resetSources,pseudo,multipart
    view.period,view.stats,view.message,view.run,view.optimize,view.extended,view.help=period,stats,message,run,optimize,extended,help
end

S.RegisterPage("export","NAV_EXPORT",build,function(view) view.topicShares(); view.update() end)
