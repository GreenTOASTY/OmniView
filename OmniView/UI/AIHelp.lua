local _,ns=...
-- QA-094/QA-095 (owner 16.12.2026): the AI is the recommended way to use OmniView. Help topics that explain
-- every way step by step, with questions to copy. Every example names the recordings it needs, and the page
-- shows which of them are switched off for this player, so nobody expects an answer the data cannot give.
local H=ns.UI.Help
local L=ns.Locale
local A={}
ns.UI.AIHelp=A
local function lang() return L.lang()=="en" and "en" or "de" end
local function i() return lang()=="en" and 2 or 1 end

-- needs = recorded types, level = smallest export profile that holds them in detail, file = Companion only
A.QUESTIONS={
    {needs={"economy.delta","economy.receipt"},
     "Womit habe ich in diesem Zeitraum am meisten Gold verdient, und wofür habe ich es ausgegeben? Zeig mir beides als Diagramm und nenne mir drei Dinge, die ich ändern sollte.",
     "What earned me the most money in this period, and what did I spend it on? Show both as a chart and name three things I should change."},
    {needs={"combat.kill","player.xp","item.batch"},
     "Welche Gegner haben sich für mich wirklich gelohnt? Rechne Gold, Beute und Erfahrung pro Minute aus und sortiere die Liste.",
     "Which enemies were really worth it for me? Work out gold, loot and experience per minute and sort the list."},
    {needs={"economy.auction","economy.invoice"},
     "Welche meiner Auktionen laufen immer wieder ab und kosten mich nur Gebühren? Was sollte ich nicht mehr einstellen?",
     "Which of my auctions keep expiring and only cost me fees? What should I stop posting?"},
    {needs={"player.life","player.cast","player.aura"},
     "Woran bin ich gestorben? Beschreibe für jeden Tod, was in den 30 Sekunden davor passiert ist und was ich hätte anders machen können.",
     "What did I die of? For every death describe what happened in the 30 seconds before it and what I could have done differently."},
    {needs={"movement.block","world.zone","item.lootposition"},
     "Zeichne meine Laufwege auf und zeig mir, wo ich Zeit verloren habe. Schlag mir eine kürzere Farmroute vor.",
     "Draw my trails and show me where I lost time. Suggest a shorter farming route."},
    {needs={"movement.block","combat.state","world.zone"},
     "Wie viel meiner Spielzeit verbringe ich im Kampf, beim Laufen, in Städten und mit Herumstehen? Zeig es als Kreisdiagramm.",
     "How much of my playing time do I spend fighting, running, in cities and standing around? Show it as a pie chart."},
    {needs={"character.actions","player.cast"},
     "Welche Zauber liegen auf meinen Leisten, die ich nie benutze? Welche benutze ich zu selten?",
     "Which spells are on my bars that I never use? Which do I use too rarely?"},
    {needs={"economy.delta","combat.kill"},
     "An welchen Wochentagen und zu welcher Uhrzeit läuft es für mich am besten? Werde ich nach zwei Stunden schlechter?",
     "On which weekdays and at what time do I do best? Do I get worse after two hours?"},
    {needs={"combat.player"},
     "Wo und wann treffe ich die meisten Spieler der gegnerischen Fraktion? Wann ist meine Farmstelle leer?",
     "Where and when do I meet most players of the other faction? When is my farming spot empty?"},
    {needs={"item.bagspace","economy.interaction"},
     "Wie oft musste ich zum Händler, weil meine Taschen voll waren, und wie viel Zeit hat mich das gekostet?",
     "How often did I have to visit a merchant because my bags were full, and how much time did it cost me?"},
    {needs={"item.lootsource","economy.receipt","quest.state"},
     "Ich glaube, dass ich mit Kräutern mehr verdiene als mit Quests. Prüfe das mit meinen Daten und sag mir ehrlich, ob es stimmt.",
     "I believe I earn more with herbs than with quests. Check it with my data and tell me honestly whether it is true."},
    {needs={"quest.state","world.zone","combat.kill"},
     "Erzähl meinen letzten Spielabend als kurze Abenteuergeschichte. Benutze nur, was wirklich in den Daten steht.",
     "Tell my last evening of play as a short adventure story. Use only what is really in the data."},
}
A.LOGQUESTIONS={
    {"Welche Fähigkeit macht bei mir wie viel Schaden, wie oft trifft sie kritisch, und was sollte ich öfter benutzen?",
     "How much damage does each of my abilities do, how often does it crit, and what should I use more often?"},
    {"Vergleiche meinen letzten Monat mit dem davor: Gold, Erfahrung, Tode und Schaden. Was hat sich verbessert?",
     "Compare my last month with the one before: money, experience, deaths and damage. What improved?"},
    {"Wer hat in unserem letzten Bosskampf wie viel Schaden und Heilung beigetragen, und woran ist der Versuch gescheitert?",
     "Who contributed how much damage and healing in our last boss fight, and why did the attempt fail?"},
    {"Geh alle Tabellen durch und such etwas Überraschendes, nach dem ich nie gefragt hätte. Zeig mir die drei spannendsten Funde mit Belegen.",
     "Go through all tables and look for something surprising I would never have asked about. Show me the three most interesting finds with evidence."},
}
local RULES={"Benutze nur die mitgeschickten Daten. Wenn etwas darin fehlt, sag mir das, statt zu raten. Erkläre alles in einfachen Worten.",
    "Use only the data I sent. If something is missing, say so instead of guessing. Explain everything in plain words."}

-- Recorded types of a list that are switched off right now, as names
-- off (optional): the types a level would leave out, instead of the present settings
function A.missing(needs)
    local R,K=ns.Recording,ns.Catalog
    local out={}
    for _,kind in ipairs(needs or {}) do
        local t=K and K.types[kind]
        local gone=R and R.enabled and not R.enabled(kind)
        if t and gone then out[#out+1]=lang()=="en" and t.en or t.de end
    end
    return out
end
function A.questionText()
    local de=lang()=="de"
    local out={}
    for _,q in ipairs(A.QUESTIONS) do
        local missing=A.missing(q.needs)
        out[#out+1]="> "..q[i()]
        if #missing>0 then
            out[#out+1]="! "..(de and "Geht bei dir gerade nicht vollständig. Ausgeschaltet ist: " or "Not fully possible for you right now. Switched off: ")..table.concat(missing,", ")
        end
    end
    return table.concat(out,"\n")
end
function A.logText()
    local out={}
    for _,q in ipairs(A.LOGQUESTIONS) do out[#out+1]="> "..q[i()] end
    return table.concat(out,"\n")
end
function A.missingText()
    local de=lang()=="de"
    local R,K=ns.Recording,ns.Catalog
    if not (R and K and R.typesOf) then return "" end
    local off={}
    for _,kind in ipairs(R.typesOf("all")) do
        local t=K.types[kind]
        if not t.essential and not R.enabled(kind) then off[#off+1]=de and t.de or t.en end
    end
    if #off==0 then return de and "Bei dir ist gerade alles eingeschaltet. Sehr gut für ungewöhnliche Fragen." or "Everything is switched on for you right now. Very good for unusual questions." end
    table.sort(off)
    local shown={}
    for n=1,math.min(#off,12) do shown[n]=off[n] end
    local text=(de and "Bei dir ausgeschaltet (%d): " or "Switched off for you (%d): "):format(#off)..table.concat(shown,", ")
    if #off>12 then text=text..(de and " und weitere." or " and more.") end
    return text.." "..((de and "Fragen dazu kann die KI nicht beantworten. Einschalten kannst du alles unter „%s“; es zählt ab diesem Moment."
        or "The AI cannot answer questions about these. Switch them on under \"%s\"; they count from that moment."):format(L.get("NAV_RECORDING")))
end
-- Ready text to paste into the AI
function A.prompt(id)
    local list=id=="ai_companion" and A.LOGQUESTIONS or A.QUESTIONS
    local out={lang()=="de" and "Such dir eine Frage aus, lösche die anderen und füge sie zusammen mit deinem Export bei der KI ein.\n" or "Pick one question, delete the others and paste it into the AI together with your export.\n"}
    for _,q in ipairs(list) do out[#out+1]="· "..q[i()].." "..RULES[i()] end
    return table.concat(out,"\n\n")
end

-- R4-202/R4-210: short periods are copied as text, long ones are the Companion's database; an AI that builds a
-- display shows a draft first. Marks at the start of a line: see H.parse in HelpView.lua.
local TOPICS={
    {id="ai_build",group="ai",acts={"guide"},
     de={"Anzeige bauen lassen","Du sagst, was du willst. Die KI zeigt dir zuerst ein Bild davon und schreibt danach den Bauplan für OmniView. Das geht mit ChatGPT, Claude, Gemini und anderen.\n1. Klicke unten auf „{HELP_OPEN_GUIDE}“ und wähle „{SPEC_COMPACT}“ oder „{SPEC_FULL}“. Der Text ist schon markiert: Strg+C.\n2. Öffne deine KI im Browser, starte einen neuen Chat und drücke Strg+V. Lesen musst du den Text nicht.\n3. Schreibe darunter, was du sehen willst. Ganz normal, wie an einen Freund. Ein Bild oder eine Skizze hilft auch.\n4. Die KI zeigt dir einen Entwurf mit Beispielwerten. Sag, ob er passt oder was anders sein soll.\n5. Erst danach schickt sie einen Codeblock. Kopiere ihn ganz, am besten mit dem Kopierknopf.\n6. Zurück im Spiel: „{LIB_OPEN}“ › „{LIB_IMPORT}“ › Strg+V › „{IMP_CHECK}“ › „{IMP_CURRENT}“.\n# Sätze, die funktionieren\n> Zeig mir mein Gold pro Stunde als große Zahl, grün wenn es über 50 Gold liegt.\n> Eine Tabelle: Welche Gegner geben mir am meisten Gold? Die besten zehn.\n> Eine Karte mit allen Stellen, an denen ich heute Kräuter gefunden habe.\n> Eine ganze Seite für Schlachtfelder: Ehre, Siege, Tode und wie lange ich warte.\n> Ein kleiner Kreis für den Bildschirm: Wie lange bin ich schon in diesem Gebiet?\n# Passt etwas nicht?\n- Sag es der KI, zum Beispiel: größere Schrift, nur diese Woche, andere Farbe. Sie schickt eine neue Fassung.\n- Kleinigkeiten änderst du schneller selbst mit einem Rechtsklick.\n- Meldet OmniView beim Prüfen einen Fehler oder stimmt eine Zahl nicht: „{IMP_ASK}“ kopiert den Fehler oder was jede Zahl zählt. Füge das in denselben Chat ein, die KI bessert nach.\n! Die KI sieht nichts aus deinem Spiel. Die Anzeige füllt sich erst bei dir mit deinen Daten."},
     en={"Have a display built","You say what you want. The AI first shows you a picture of it and then writes the building plan for OmniView. This works with ChatGPT, Claude, Gemini and others.\n1. Click \"{HELP_OPEN_GUIDE}\" below and choose \"{SPEC_COMPACT}\" or \"{SPEC_FULL}\". The text is already selected: Ctrl+C.\n2. Open your AI in the browser, start a new chat and press Ctrl+V. You do not need to read the text.\n3. Write below it what you want to see. Plainly, as if to a friend. A picture or sketch helps too.\n4. The AI shows you a draft with sample values. Say whether it fits or what should be different.\n5. Only then it sends a code block. Copy all of it, best with the copy button.\n6. Back in the game: \"{LIB_OPEN}\" › \"{LIB_IMPORT}\" › Ctrl+V › \"{IMP_CHECK}\" › \"{IMP_CURRENT}\".\n# Sentences that work\n> Show my gold per hour as a large number, green when it is above 50 gold.\n> A table: which enemies give me the most gold? The best ten.\n> A map with all spots where I found herbs today.\n> A whole page for battlegrounds: honor, wins, deaths and how long I wait.\n> A small circle for my screen: how long have I been in this zone?\n# Something is off?\n- Tell the AI, for example: larger text, this week only, another colour. It sends a new version.\n- Small things are quicker to change yourself with a right click.\n- If OmniView reports an error while checking, or a number is not right: \"{IMP_ASK}\" copies the error or what every number counts. Paste it into the same chat and the AI corrects it.\n! The AI sees nothing from your game. The display fills with your data only on your side."}},
    {id="ai_data",group="ai",page="export",
     de={"Kurzer Zeitraum: Text kopieren","Für einen Spielabend bis zu wenigen Tagen. Dafür brauchst du nur das Spiel und eine KI.\nFür einen Spielabend oder ein Thema wählst du oben „{EX_BRIEF}“. Jedes Paket passt in eine Nachricht und fängt mit deinen Charakterdaten an. Für einzelne Ereignisse nutzt du die Quellenauswahl darunter.\n1. Öffne „{NAV_EXPORT}“ und wähle den Zeitraum im Kalender oder einzelne Sitzungen.\n2. Hake an, worum es gehen soll. „{EX_LIGHT}“ nimmt nur, was man für eine Geschichte braucht, und passt deshalb für längere Abende.\n3. Klicke auf „{EX_RUN}“ und drücke Strg+C.\n4. Füge den Text mit Strg+V in einen neuen KI-Chat ein und schreibe deine Frage darunter.\n# Zu lang für eine Nachricht?\n- „{EX_OPTIMIZE}“ findet den Abschnitt, der hineinpasst.\n- „{EX_MULTIPART}“ macht mehrere Nachrichten daraus. Sende sie der Reihe nach in denselben Chat und stelle deine Frage nach der letzten.\n- Eine ganze Woche oder mehr? Dann ist die Datenbank vom Companion der bessere Weg.\n+ ai_companion | Langer Zeitraum: Datenbank hochladen\n+ ai_ask | Gute Fragen zum Kopieren\n! „{EX_PSEUDO}“ ersetzt die Namen anderer Spieler. Der Text verlässt dein Spiel nur, wenn du ihn selbst irgendwo einfügst."},
     en={"Short period: copy text","For one evening up to a few days. All you need is the game and an AI.\nFor a play session or a topic, select \"{EX_BRIEF}\" at the top. Each package fits in one message and starts with character details. Use the source selection below for individual events.\n1. Open \"{NAV_EXPORT}\" and choose the period in the calendar or single sessions.\n2. Tick what it should be about. \"{EX_LIGHT}\" takes only what a story needs and therefore suits longer evenings.\n3. Click \"{EX_RUN}\" and press Ctrl+C.\n4. Paste the text into a new AI chat with Ctrl+V and write your question below it.\n# Too long for one message?\n- \"{EX_OPTIMIZE}\" finds the section that fits.\n- \"{EX_MULTIPART}\" turns it into several messages. Send them in order into the same chat and ask your question after the last one.\n- A whole week or more? Then the Companion's database is the better way.\n+ ai_companion | Long period: upload a database\n+ ai_ask | Good questions to copy\n! \"{EX_PSEUDO}\" replaces the names of other players. The text leaves your game only if you paste it somewhere yourself."}},
    {id="ai_companion",group="ai",page="export",link=true,acts={"prompts"},
     de={"Langer Zeitraum: Datenbank","Der OmniView Companion für Windows schreibt deine Wochen und Monate in eine echte Datenbank (SQLite). Für eine KI ist das die beste Form: Alles hängt zusammen, jeder Eintrag ist da, auch einzelne Treffer aus dem Kampflog.\n# Datei erstellen\n1. Beende WoW oder gib /reload ein. Erst dann sind die neuesten Daten geschrieben.\n2. Öffne im Companion „Exporte“ und wähle „SQLite-Datenbank (empfohlen)“.\n3. Wähle den Zeitraum und klicke auf „Export erstellen“, danach auf „Ordner öffnen“.\nAus dem Spiel geht es auch: „{NAV_EXPORT}“ › „{EX_EXTENDED}“ › „{DLG_QUEUE_SQLITE}“.\n# Bei der KI hochladen\n1. Starte einen neuen Chat und ziehe die Datei hinein.\n2. Schreibe dazu, was du wissen willst. Was in welcher Tabelle steht, erklärt die Datei selbst.\n# Zum Beispiel\n%LOGQUESTIONS%\n! Deine KI muss Dateien auswerten können. Das bieten nicht alle kostenlosen Zugänge. Nimmt sie die Datenbank nicht an, wähle im Companion „Textdatei“.\n%WINDOWS%"},
     en={"Long period: database","The OmniView Companion for Windows writes your weeks and months into a real database (SQLite). For an AI this is the best form: everything is connected, every entry is there, even single hits from the combat log.\n# Create the file\n1. Quit WoW or type /reload. Only then the latest data is written.\n2. In the Companion open \"Exports\" and choose \"SQLite database (recommended)\".\n3. Choose the period and click \"Create export\", then \"Open folder\".\nIt also works from the game: \"{NAV_EXPORT}\" › \"{EX_EXTENDED}\" › \"{DLG_QUEUE_SQLITE}\".\n# Upload it to the AI\n1. Start a new chat and drag the file into it.\n2. Write what you want to know. The file itself explains what is in which table.\n# For example\n%LOGQUESTIONS%\n! Your AI has to be able to work with files. Not every free plan offers that. If it does not accept the database, choose \"Text file\" in the Companion.\n%WINDOWS%"}},
    {id="ai_ask",group="ai",page="export",acts={"prompts"},
     de={"Gute Fragen","Die KI kann rechnen, vergleichen, zeichnen, deine Vermutungen prüfen und Geschichten erzählen. Klicke auf eine Frage, um sie zu kopieren.\n%QUESTIONS%\n# So werden die Antworten besser\n- Sag, was du sehen willst: Diagramm, Tabelle, Bild oder kurze Antwort.\n- Lass sie prüfen statt raten: Sie soll zeigen, woran sie das erkennt.\n- Frag nach dem Unerwarteten: Was würde sie an deiner Stelle als Nächstes untersuchen?"},
     en={"Good questions","The AI can calculate, compare, draw, check your hunches and tell stories. Click a question to copy it.\n%QUESTIONS%\n# How to get better answers\n- Say what you want to see: chart, table, picture or a short answer.\n- Let it check instead of guess: it should show how it can tell.\n- Ask for the unexpected: what would it look into next in your place?"}},
    {id="ai_limits",group="ai",page="recording",
     de={"Was die KI nicht wissen kann","Sie kennt nur, was bei dir aufgezeichnet wurde. Das ist viel, aber nicht alles.\n! %MISSING%\n- Aus der Zeit vor OmniView gibt es keine Daten.\n- Einzelne Treffer brauchen das Kampflog und den Companion.\n- Auktionspreise gibt es nur mit einem Preis-Add-on.\n- Manches hält das Spiel absichtlich zurück, vor allem in Dungeons und auf Schlachtfeldern.\n# KIs können sich irren\nFrag bei wichtigen Zahlen nach, aus welchen Einträgen sie das hat. Fehlt etwas, soll sie es sagen, statt zu raten. In den fertigen Fragen steht das schon drin.\n# Und deine Daten?\nOmniView schickt nichts von selbst. Erst wenn du etwas bei einer KI einfügst oder hochlädst, hat dieser Anbieter es."},
     en={"What the AI cannot know","It knows only what was recorded on your side. That is a lot, but not everything.\n! %MISSING%\n- There is no data from before you used OmniView.\n- Single hits need the combat log and the Companion.\n- Auction prices exist only with a price add-on.\n- The game withholds some things on purpose, above all in dungeons and on battlegrounds.\n# AIs can be wrong\nFor important numbers ask which entries they come from. If something is missing it should say so instead of guessing. The ready-made questions already contain that.\n# And your data?\nOmniView sends nothing by itself. Only when you paste or upload something does that provider have it."}},
}
A.TOPICS=TOPICS
for _,t in ipairs(TOPICS) do H.TOPICS[#H.TOPICS+1]=t end
