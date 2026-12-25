local _,ns=...
-- QA-091 (owner 16.12.2026): an explanation for every single recorded value. One line per field name:
-- name|German|English. "type.name" wins over "name" where the same name means something else. The text is
-- parsed when the first tooltip needs it. Values of raw game events and queries get a composed explanation,
-- because the game itself defines them.
local H={}
ns.WorkspaceFieldHelp=H

local TEXT=[[
achievement|Nummer des Erfolgs im Spiel.|Number of the achievement in the game.
action|Was passiert ist oder ausgelöst wurde.|What happened or was triggered.
combat.feedback.action|Art des Treffers, etwa WOUND (getroffen), HEAL (geheilt), DODGE (ausgewichen), PARRY (pariert) oder MISS (verfehlt).|Kind of hit, such as WOUND (hit), HEAL (healed), DODGE, PARRY or MISS.
combatlog.state.action|Was mit dem Kampfprotokoll geschah, etwa eingeschaltet oder ausgeschaltet.|What happened to the combat log, such as switched on or off.
item.batch.action|Verweis auf die Itemaktion, die diese Taschenänderung ausgelöst hat.|Reference to the item action that caused this bag change.
item.lootsource.action|Verweis auf die Itemaktion, zu der diese Beutequelle gehört.|Reference to the item action this loot source belongs to.
craft_materials.itemID|Das Ergebnis des Rezepts.|The item produced by the recipe.
craft_materials.item|Eindeutiges Material des Rezeptplatzes. Leer bei mehreren möglichen Materialien.|Unambiguous ingredient for the recipe slot. Empty when alternatives exist.
craft_materials.quantity|Laut Rezept benötigte Stückzahl für diesen Platz. Belegt weder die tatsächliche Entnahme noch die Herkunft aus Sammeln, Handel oder Lager.|Quantity required by the recipe for this slot. Does not establish actual consumption or whether it came from gathering, trade or storage.
optionCount|Zahl der möglichen Materialien für den Rezeptplatz.|Number of eligible items for the recipe slot.
actionSeq|Journalnummer des Herstellungsbeginns.|Journal row number of the craft start.
craftSeq|Journalnummer der bestätigten Herstellung.|Journal row number confirming the craft.
slotCount|Zahl der Rezeptplätze laut Spiel beim Herstellungsbeginn.|Number of recipe slots reported when crafting began.
capturedSlots|Zahl der protokollierten Rezeptplätze zur bestätigten Herstellung.|Number of recorded recipe slots for the completed craft.
item.reagent.action|Verweis auf die Herstellung, für die dieses Material gebraucht wurde.|Reference to the craft this material was used for.
active|Ob das Kampfprotokoll in diesem Moment lief.|Whether the combat log was running at that moment.
addon|Version von OmniView in dieser Sitzung.|Version of OmniView in this session.
addonKB|Speicher, den Add-ons zu diesem Zeitpunkt belegten, in Kilobyte.|Memory used by add-ons at that moment, in kilobytes.
afk|Ob du als abwesend (AFK) gemeldet warst.|Whether you were flagged as away (AFK).
after|Wert nach der Änderung.|Value after the change.
economy.delta.after|Dein Goldbestand direkt nach der Änderung.|Your money right after the change.
economy.stock.after|Wie viele Stück du danach hattest.|How many pieces you had afterwards.
again|Ob der Erfolg schon vorher auf dem Konto erreicht war.|Whether the achievement had already been earned on the account.
age|Wie alt der Preis war, in Tagen seit dem letzten Scan des Preis-Add-ons.|How old the price was, in days since the price add-on's last scan.
all|Ob die Aufzeichnung insgesamt eingeschaltet war.|Whether recording as a whole was switched on.
amount|Höhe des Betrags.|Size of the amount.
combat.feedback.amount|Höhe von Schaden oder Heilung bei diesem Treffer, soweit das Spiel die Zahl freigibt.|Damage or healing of this hit, as far as the game reveals the number.
combat.message.amount|Zahl aus der Kampfmeldung, zum Beispiel die Erfahrung für den Kill.|Number from the combat message, such as the experience for the kill.
economy.baseline.amount|Dein Goldbestand beim Betreten der Welt.|Your money when entering the world.
economy.mail.amount|Gold, das in der Post liegt oder verschickt wurde.|Money inside the mail or sent with it.
economy.receipt.amount|Was der Kauf, Verkauf oder Dienst gekostet oder eingebracht hat.|What the purchase, sale or service cost or brought in.
anchor|Verweis auf den letzten Zeitabgleich. Damit lässt sich der genaue Zeitpunkt bestimmen.|Reference to the last time sync, used to work out the exact moment.
appearance|Nummer des Aussehens (Transmog).|Number of the appearance (transmog).
archive|Kennung des Archivs, in das ältere Daten ausgelagert wurden.|Identifier of the archive that older data was moved to.
area|Gebiet, in dem sich der andere Spieler befand.|Zone the other player was in.
atlas|Name des Symbols, das das Spiel auf der Karte zeigt.|Name of the symbol the game shows on the map.
attachment|Welcher Anhang der Post gemeint ist.|Which attachment of the mail is meant.
attachments|Wie viele Anhänge die Post hatte.|How many attachments the mail had.
auctionID|Nummer der Auktion im Auktionshaus.|Number of the auction in the auction house.
average|Deine durchschnittliche Gegenstandsstufe mal 100, auch mit besseren Teilen aus den Taschen gerechnet.|Your average item level times 100, counting better pieces in your bags as well.
bags|Wie viele Taschen gezählt wurden.|How many bags were counted.
band|Grobe Restlaufzeit der Auktion als Stufe, wie sie das Spiel anzeigt (kurz bis sehr lang).|Rough time left on the auction as the step the game shows (short to very long).
basis|Verweis auf den Eintrag, auf dem dieser aufbaut, etwa die Anfrage zu einem Ergebnis.|Reference to the entry this one builds on, such as the request behind a result.
before|Wert vor der Änderung.|Value before the change.
economy.delta.before|Dein Goldbestand direkt vor der Änderung.|Your money right before the change.
economy.stock.before|Wie viele Stück du vorher hattest.|How many pieces you had before.
progress.change.before|Ruf-, Fertigkeits- oder Währungswert vor der Änderung.|Reputation, skill or currency value before the change.
bid|Höhe des Gebots.|Size of the bid.
bind|Ob und wann der Gegenstand an dich gebunden wird (Zahl des Spiels).|Whether and when the item binds to you (the game's number).
bop|Ob der Gegenstand beim Aufheben gebunden wird.|Whether the item binds when picked up.
build|Version des Spiels.|Version of the game.
buyout|Sofortkaufpreis.|Buyout price.
calls|Wie oft OmniView diese Arbeit ausgeführt hat.|How often OmniView did this work.
cast|Kennung des einzelnen Zaubervorgangs. Damit gehören Beginn, Erfolg und Abbruch zusammen.|Identifier of this one cast. It ties start, success and interrupt together.
category|Nummer der Kategorie, in die das Spiel den Eintrag einordnet.|Number of the category the game files this under.
channel|Auf welchem Weg die Nachricht kam, etwa Sagen, Flüstern, Gilde oder ein Kanal.|How the message arrived, such as say, whisper, guild or a channel.
game.notice.channel|Welche Art Spielmeldung es war, etwa System oder NPC-Sprache.|Which kind of game message it was, such as system or NPC speech.
channelName|Voller Name des Chatkanals, etwa „2. Handel“.|Full name of the chat channel, such as "2. Trade".
channelNumber|Nummer des Chatkanals in deiner Kanalliste.|Number of the chat channel in your channel list.
chatName|Verständlicher Name des Kanals oder der Nachrichtenart.|Readable name of the channel or kind of message.
class|Klasse des Spielers.|The player's class.
item.detail.class|Warengruppe des Gegenstands, etwa Waffe, Rüstung oder Handwerksware.|Item group, such as weapon, armor or trade goods.
classification|Einstufung des Gegners: normal, Elite, selten oder Weltboss.|Rank of the enemy: normal, elite, rare or world boss.
clock|Interne Uhr des Spiels beim Zeitabgleich.|The game's internal clock at the time sync.
cod|Betrag, den der Empfänger als Nachnahme zahlen muss.|Amount the recipient has to pay as cash on delivery.
code|Nummer der Fehler- oder Hinweismeldung im Spiel.|Number of the error or hint message in the game.
collapsed|Wie viele Überschriften der Liste eingeklappt waren. Eingeklappte Einträge fehlen in der Aufnahme.|How many headings of the list were folded. Folded entries are missing from the record.
collected|Ob du dieses Aussehen schon gesammelt hattest.|Whether you had already collected this appearance.
combat|Ob du im Kampf warst.|Whether you were in combat.
commission|Gebühr, die das Auktionshaus vom Verkaufserlös behalten hat.|Cut the auction house kept from the sale.
complete|Ob alle Ziele der Quest erfüllt waren.|Whether all objectives of the quest were done.
completed|Wie viele Erfolge du insgesamt erreicht hattest.|How many achievements you had earned in total.
config|Nummer der Talentverteilung.|Number of the talent setup.
container|Nummer der Tasche oder des Bankfachs.|Number of the bag or bank slot.
context|Verweis auf das geöffnete Fenster. Damit gehört alles zusammen, was bei einem Händler-, Post- oder Auktionsbesuch geschah.|Reference to the opened window. It ties together everything that happened during one merchant, mail or auction visit.
count|Anzahl der betroffenen Stücke oder Ereignisse.|Number of pieces or events concerned.
craft.others.data|Jede Zeile als „Millisekunden seit der vorigen.Spieler.Gegenstand“; die Zahlen zeigen in die Listen daneben.|Every line as "milliseconds since the previous one.player.item"; the numbers point into the lists beside it.
craft.seen.count|Wie viele Stück hergestellt wurden.|How many pieces were crafted.
event.block.count|Wie viele Spielereignisse in diesem Block zusammengefasst sind.|How many game events this block sums up.
row.same.of|Nummer der früheren Zeile, deren Inhalt unverändert gilt.|Number of the earlier row whose content still holds unchanged.
loot.message.count|Wie viele Stück jemand erhalten hat.|How many pieces someone received.
loot.message.itemFirst|Gegenstand steht in der Zeile vor dem Spielernamen (für die genaue Wiederherstellung des Texts).|The item comes before the player name in the line (to give the text back exactly).
loot.message.text|Wortlaut der Zeile, nur wenn er sich nicht aus Art und Teilen genau ergibt.|Wording of the line, only where kind and parts do not give it back exactly.
loot.message.line|Zeilennummer des Spiels.|Line number of the game.
loot.message.guid|Kennung des Spielers, den die Zeile nennt.|ID of the player the line names.
loot.message.rest|Übrige Werte der Spielmeldung in fester Reihenfolge (\30 = steht in einem eigenen Feld dieser Zeile).|Remaining values of the game event in fixed order (\30 = stands in a field of this row).
counterparty|Interne Nummer des Handelspartners, Absenders oder Empfängers. Der Name steht nicht dabei.|Internal number of the trade partner, sender or recipient. The name is not stored here.
creator|Wer den Gegenstand oder Text hergestellt hat.|Who made the item or text.
creatureType|Kreaturtyp, etwa Wildtier, Humanoid oder Untoter.|Creature type, such as beast, humanoid or undead.
data|Dicht gepackte Originaldaten. Für Menschen nicht lesbar; OmniView und der Companion entpacken sie.|Densely packed original data. Not readable for people; OmniView and the Companion unpack it.
days|Tage bis zum Ablauf oder seit dem Ereignis.|Days until it expires or since the event.
economy.mail.days|Wie viele Tage die Post noch liegen bleibt.|How many days the mail will stay.
dead|Ob die Einheit tot war.|Whether the unit was dead.
player.status.dead|Ob du in diesem Moment tot warst.|Whether you were dead at that moment.
delta|Höhe der Änderung. Minus bedeutet weniger.|Size of the change. Minus means less.
economy.delta.delta|Wie viel Gold hinzukam oder wegging. Minus ist eine Ausgabe.|How much money came in or went out. Minus is an expense.
economy.stock.delta|Wie viele Stück hinzukamen oder weggingen.|How many pieces were added or removed.
deposit|Kaution für die Auktion.|Deposit for the auction.
depositQuote|Kaution, die das Auktionshaus vor dem Einstellen angezeigt hat.|Deposit the auction house showed before posting.
detail|Zusätzliche Angabe zu diesem Eintrag.|Additional information about this entry.
difficulty|Schwierigkeitsgrad der Instanz (Zahl des Spiels).|Difficulty of the instance (the game's number).
dk|Deine unehrenhaften Siege insgesamt.|Your dishonorable kills in total.
dnd|Ob du auf „Nicht stören“ gestellt warst.|Whether you were set to "Do not disturb".
done|Ob der Vorgang abgeschlossen war.|Whether it was finished.
quest.objective.done|Ob dieses Questziel erfüllt war.|Whether this quest objective was done.
duration|Gesamte Dauer.|Total duration.
cooldown.start.duration|Wie lange die Abklingzeit insgesamt dauert, in Millisekunden.|How long the cooldown lasts in total, in milliseconds.
economy.auction.duration|Gewählte Laufzeit der Auktion (Zahl des Spiels).|Chosen run time of the auction (the game's number).
player.aura.duration|Wie lange der Effekt insgesamt hält, in Millisekunden. 0 bedeutet unbegrenzt.|How long the effect lasts in total, in milliseconds. 0 means without limit.
enchant|Verzauberung auf dem Gegenstand.|Enchantment on the item.
item.action.enchant|Ob bei der Aktion etwas verzaubert wurde.|Whether the action enchanted something.
ends|Wann der Feiertag endet.|When the holiday ends.
epoch|Zeitpunkt als Computerzeit (Sekunden seit 1970).|Moment as computer time (seconds since 1970).
equip|An welchem Platz der Gegenstand getragen wird (Name des Spiels).|Where the item is worn (the game's name).
equipment|Verweis auf die Liste der getragenen Ausrüstung, für die diese Stufen gelten.|Reference to the list of worn gear these levels belong to.
equipped|Ob das Ausrüstungsset gerade angelegt war.|Whether the equipment set was currently worn.
character.itemlevels.equipped|Durchschnittliche Gegenstandsstufe mal 100, nur aus den Teilen, die du gerade trägst.|Average item level times 100, from only the pieces you are wearing.
estimate|Vom Spiel geschätzte Wartezeit.|Waiting time estimated by the game.
event|Name des Ereignisses im Spiel.|Name of the event in the game.
world.holiday.event|Nummer des Feiertags im Spielkalender.|Number of the holiday in the game calendar.
expires|Wie lange die Einladung ins Schlachtfeld noch gültig war.|How long the battleground invitation was still valid.
extended|Ob der Händler besondere Währungen statt nur Gold verlangt hat.|Whether the merchant asked for special currency instead of just money.
facing|In welche Richtung du geschaut hast, als Winkel mal 1000. 0 ist Norden, gegen den Uhrzeigersinn.|Which way you were facing, as an angle times 1000. 0 is north, counter-clockwise.
faction|Fraktion: Horde oder Allianz.|Faction: Horde or Alliance.
family|Tierfamilie, etwa Wolf oder Katze.|Beast family, such as wolf or cat.
ffa|Ob du in einem Gebiet warst, in dem jeder jeden angreifen darf.|Whether you were in an area where everyone may attack everyone.
fishing|Ob die Beute geangelt wurde.|Whether the loot was fished.
flag|Zusatz zum Treffer, etwa kritisch oder gestreift.|Extra about the hit, such as critical or glancing.
flags|Zusatzangaben als Zahl des Spiels.|Additional flags as the game's number.
chat.message.flags|Kennzeichen des Absenders, etwa AFK oder Spielleiter.|Marker of the sender, such as AFK or game master.
movement.edge.flags|Zustand deiner Bewegung als Zahl, etwa laufen, schwimmen oder reiten.|State of your movement as a number, such as running, swimming or riding.
form|Nummer deiner Gestalt oder Haltung. 0 bedeutet keine.|Number of your form or stance. 0 means none.
format|Technisches Format dieses Eintrags.|Technical format of this entry.
forms|Wie viele Gestalten oder Haltungen du hast.|How many forms or stances you have.
fps|Wie flüssig das Spiel lief, in Bildern je Sekunde mal 100. Der laufende Wert „fps“ ist die einfache Zahl.|How smoothly the game ran, in frames per second times 100. The live game value "fps" is the plain number.
free|Freie Plätze in deinen normalen Taschen.|Free slots in your normal bags.
from|Beginn des schnellen Hin und Her, in Millisekunden.|Start of the quick back and forth, in milliseconds.
ghost|Ob du als Geist unterwegs warst.|Whether you were running as a ghost.
greed|Ob ein Wurf aus Gier möglich war.|Whether a greed roll was possible.
guid|Eindeutige Kennung von Spieler, Kreatur oder Gegenstand. Damit erkennt OmniView dieselbe Figur wieder.|Unique identifier of a player, creature or item. OmniView recognises the same one by it.
guidStatus|Ob die Kennung des Charakters sicher bekannt war.|Whether the character's identifier was known for certain.
guild|Gilde des Spielers.|The player's guild.
economy.receipt.guild|Ob die Gildenbank die Reparatur bezahlt hat.|Whether the guild bank paid for the repair.
happiness|Wie zufrieden dein Begleiter war: 1 unzufrieden, 2 zufrieden, 3 glücklich.|How happy your pet was: 1 unhappy, 2 content, 3 happy.
harmful|Ob der Effekt schadet (Schwächung) oder hilft (Stärkung).|Whether the effect harms (debuff) or helps (buff).
have|Wie viel vom Questziel du schon hattest.|How much of the quest objective you already had.
heartbeat|Regelmäßiges Lebenszeichen der Aufzeichnung.|Regular sign of life of the recording.
hk|Deine ehrenhaften Siege insgesamt.|Your honorable kills in total.
home|Verzögerung (Ping) zum Anmeldeserver in Millisekunden.|Delay (ping) to the login server in milliseconds.
hour|Stunde der Spieluhr.|Hour of the game clock.
hours|Wie viele Stunden es her ist.|How many hours ago it was.
id|Nummer des Eintrags im Spiel.|Number of the entry in the game.
encounter.state.id|Nummer des Bosskampfes.|Number of the boss encounter.
inKBs|Daten vom Server, in Byte je Sekunde.|Data from the server, in bytes per second.
incoming|Gold, das der andere Spieler im Handel anbot.|Money the other player offered in the trade.
index|Wievieltes Ziel der Quest es ist.|Which objective of the quest it is.
askedFor|Wonach gefragt wurde, etwa der Name eines Add-ons oder einer Einstellung.|What was asked about, such as the name of an add-on or a setting.
instance|Kennung des Kontinents oder der Instanz.|Identifier of the continent or instance.
player.aura.instance|Kennung genau dieses einen Effekts, solange er läuft.|Identifier of exactly this one effect while it lasts.
instanceName|Name des Kontinents, Dungeons oder Schlachtfelds.|Name of the continent, dungeon or battleground.
instanceType|Art des Gebiets: offene Welt, Dungeon, Schlachtzug oder Schlachtfeld.|Kind of area: open world, dungeon, raid or battleground.
interface|Versionsnummer der Spieloberfläche.|Version number of the game interface.
interval|Wie viele Sekunden zwischen zwei Zeitabgleichen liegen.|How many seconds lie between two time syncs.
item|Welcher Gegenstand gemeint ist.|Which item is meant.
itemID|Nummer des Gegenstands. OmniView zeigt dazu den Namen.|Number of the item. OmniView shows its name.
itemName|Name des Gegenstands auf der Rechnung.|Name of the item on the invoice.
itemsComplete|Ob alle Anhänge der Post gelesen werden konnten.|Whether all attachments of the mail could be read.
key|Kennung des Eintrags.|Identifier of the entry.
progress.change.key|Welcher Ruf, welche Fertigkeit oder welche Währung sich geändert hat.|Which reputation, skill or currency changed.
loot.rollresult.key|Kennung der Würfelrunde.|Identifier of the loot roll.
kill|Verweis auf den Kill, zu dem dieser Eintrag gehört.|Reference to the kill this entry belongs to.
fight|Nummer des Kampfes. Alle Zeilen eines Kampfes tragen dieselbe.|Number of the fight. All rows of one fight share it.
boss|Name des Bosses, um den es in diesem Kampf ging. Leer bei gewöhnlichen Kämpfen.|Name of the boss this fight was about. Empty for ordinary fights.
lastBoss|Ob dieser Eintrag zu deinem letzten Bosskampf gehört. Mit dem Filter „Ja“ siehst du nur diesen Kampf.|Whether this entry belongs to your latest boss fight. Filter for yes to see only that fight.
meterKind|Was gemessen wurde: Schaden, Heilung, erlittener Schaden, Unterbrechungen und so weiter.|What was measured: damage, healing, damage taken, interrupts and so on.
isPlayer|Ob es ein Spieler war.|Whether it was a player.
isPet|Ob ein Begleiter oder Diener zugeschlagen hat.|Whether a pet or minion did it.
killer|Wer den letzten Schlag hatte.|Who landed the killing blow.
kind|Um welche Art von Eintrag es geht.|Which kind of entry it is.
character.collection.kind|Welche Sammlung: Reittiere, Haustiere, Spielzeug oder Aussehen.|Which collection: mounts, pets, toys or appearances.
client.moment.kind|Bildschirmfoto, Zwischensequenz oder Film.|Screenshot, cutscene or movie.
cooldown.start.kind|Ob ein Zauber oder ein Gegenstand abklingt.|Whether a spell or an item is on cooldown.
economy.interaction.kind|Welches Fenster offen war: Händler, Bank, Post, Auktionshaus, Handel, Lehrer oder Flugmeister.|Which window was open: merchant, bank, mail, auction house, trade, trainer or flight master.
economy.receipt.kind|Was du getan hast: kaufen, verkaufen, zurückkaufen, reparieren, fliegen, lernen oder Questgold erhalten.|What you did: buy, sell, buy back, repair, fly, train or receive quest money.
item.action.kind|Was mit dem Gegenstand geschah: benutzt, hergestellt, geplündert, zerstört oder entzaubert.|What happened to the item: used, crafted, looted, destroyed or disenchanted.
player.message.kind|Ob es eine Fehlermeldung oder ein Hinweis war.|Whether it was an error or a hint.
social.request.kind|Was der andere Spieler wollte: Einladung, Handel, Duell oder Beschwörung.|What the other player wanted: invitation, trade, duel or summon.
label|Beschriftung, wie sie das Spiel zeigt.|Caption as the game shows it.
language|In welcher Sprache gesprochen wurde, etwa Orcisch.|Which language was spoken, such as Orcish.
itemFirst|Ob der Gegenstand in der Zeile vor dem Spielernamen steht.|Whether the item comes before the player name in the line.
rest|Übrige Werte einer Spielmeldung in fester Reihenfolge.|Remaining values of a game event in fixed order.
bar|Kennung des Zauberbalkens, die das Spiel mitschickt.|ID of the cast bar the game sends along.
by|Wer etwas ausgelöst oder unterbrochen hat (Kennung).|Who caused or interrupted something (ID).
lastDK|Deine unehrenhaften Siege der letzten Woche.|Your dishonorable kills of last week.
lastHK|Deine ehrenhaften Siege der letzten Woche.|Your honorable kills of last week.
lastHonor|Deine Ehre der letzten Woche.|Your honor of last week.
lastSeen|Letzter Zeitpunkt vor der Lücke, an dem noch aufgezeichnet wurde.|Last moment before the gap that was still recorded.
lastStanding|Dein Platz in der Rangliste der letzten Woche.|Your place in last week's ranking.
leader|Ob du die Gruppe angeführt hast.|Whether you led the group.
left|Stand der linken Seite in der Anzeige, meist die Allianz.|State of the left side of the display, usually the Alliance.
level|Stufe.|Level.
combat.unit.level|Stufe des Gegners. -1 bedeutet weit über dir.|Level of the enemy. -1 means far above you.
item.detail.level|Gegenstandsstufe.|Item level.
line|Laufende Nummer der Chatzeile.|Running number of the chat line.
link|Genaue Beschreibung des Gegenstands samt Verzauberung, wie sie das Spiel speichert.|Exact description of the item including enchantment, as the game stores it.
list|Welche Liste: Ruf, Fertigkeiten, Haltbarkeit oder Währungen.|Which list: reputation, skills, durability or currencies.
loaded|Ob das Add-on geladen war.|Whether the add-on was loaded.
locale|Sprache des Spiels.|Language of the game.
location|Wo dein Ruhestein hinführt.|Where your hearthstone leads.
luaKB|Speicher der gesamten Spieloberfläche, in Kilobyte.|Memory of the whole game interface, in kilobytes.
mail|Verweis auf die Post, aus der die Rechnung stammt.|Reference to the mail the invoice came from.
main|Ob die Haupthand vorübergehend verzaubert war, etwa mit Öl oder Gift.|Whether the main hand was temporarily enchanted, such as with oil or poison.
mainCharges|Wie viele Aufladungen die Verzauberung der Haupthand noch hatte.|How many charges the main hand enchantment had left.
mainId|Welche Verzauberung auf der Haupthand lag.|Which enchantment was on the main hand.
mainMs|Wie lange die Verzauberung der Haupthand noch hielt, in Millisekunden.|How long the main hand enchantment lasted, in milliseconds.
map|In welchem Gebiet es geschah. OmniView zeigt dazu den Namen.|In which zone it happened. OmniView shows its name.
marker|Welche Zielmarkierung gesetzt wurde: 1 Stern bis 8 Totenkopf.|Which target marker was set: 1 star to 8 skull.
master|Wer als Plündermeister eingestellt war.|Who was set as master looter.
material|Woraus der Schriftträger besteht, etwa Pergament oder Stein.|What the text is written on, such as parchment or stone.
max|Höchster möglicher Wert.|Highest possible value.
player.xp.max|Erfahrung, die du für die nächste Stufe insgesamt brauchst.|Experience you need in total for the next level.
maxHealth|Volle Lebenspunkte der Einheit.|Full health of the unit.
maxUs|Längster einzelner Durchlauf, in Millionstel Sekunden.|Longest single run, in millionths of a second.
maximum|Höchster Wert, den dieser Ruf oder diese Fertigkeit erreichen kann.|Highest value this reputation or skill can reach.
memoryUs|Wie lange die Speichermessung dauerte, in Millionstel Sekunden.|How long the memory check took, in millionths of a second.
merchant|Name des Händlers.|Name of the merchant.
message|Wortlaut der Meldung.|Wording of the message.
method|Wie die Beute in der Gruppe verteilt wird.|How loot is shared in the group.
minute|Minute der Spieluhr.|Minute of the game clock.
missing|Wie viele geprüfte Funktionen deinem Spiel fehlen.|How many checked functions your game is missing.
mob|Kennung des Gegners, bei dem die Bedrohung gemessen wurde.|Identifier of the enemy the threat was measured on.
mode|Betriebsart bei dieser Aufnahme.|Mode used for this record.
model|Nummer des 3D-Modells der Kreatur.|Number of the creature's 3D model.
money|Gold, das die Quest einbringt. Minus bedeutet Kosten.|Money the quest pays. Minus means it costs.
months|Wie viele Monate es her ist.|How many months ago it was.
mounted|Ob du auf einem Reittier gesessen hast.|Whether you were on a mount.
ms|Genauer Zeitpunkt in Millisekunden. Nützlich, um schnelle Abfolgen zu vergleichen.|Exact moment in milliseconds. Useful for comparing quick sequences.
multicraft|Wie viele Stück auf einmal hergestellt wurden.|How many pieces were made at once.
mx|Deine Lage auf der Karte von links nach rechts, in Millionsteln.|Your place on the map from left to right, in millionths.
my|Deine Lage auf der Karte von oben nach unten, in Millionsteln.|Your place on the map from top to bottom, in millionths.
n|Wie viele Werte das Spiel mitgeliefert hat.|How many values the game delivered.
name|Name, wie ihn das Spiel anzeigt.|Name as the game shows it.
client.setting.name|Technischer Name der geänderten Spieleinstellung.|Technical name of the changed game setting.
combat.kill.name|Name des besiegten Gegners.|Name of the defeated enemy.
need|Wie viel für das Questziel gebraucht wird.|How much the quest objective needs.
loot.roll.need|Ob ein Wurf aus Bedarf möglich war.|Whether a need roll was possible.
new|Ob neue Post wartete.|Whether new mail was waiting.
note|Deine eigene Notiz zu diesem Freund.|Your own note about this friend.
npc|Nummer der Kreatur oder des NPCs.|Number of the creature or NPC.
object|Kennung des Objekts in der Welt.|Identifier of the object in the world.
of|Nummer der früheren Zeile, auf die verwiesen wird.|Number of the earlier row that is referred to.
objective|Aufgabe der Quest in Worten.|The quest's task in words.
off|Ob die Nebenhand vorübergehend verzaubert war.|Whether the off hand was temporarily enchanted.
offCharges|Wie viele Aufladungen die Verzauberung der Nebenhand noch hatte.|How many charges the off hand enchantment had left.
offId|Welche Verzauberung auf der Nebenhand lag.|Which enchantment was on the off hand.
offMs|Wie lange die Verzauberung der Nebenhand noch hielt, in Millisekunden.|How long the off hand enchantment lasted, in milliseconds.
offer|Verweis auf das letzte Angebot in diesem Handel.|Reference to the last offer in this trade.
online|Ob der Spieler online war.|Whether the player was online.
group.roster.online|Wie viele Mitglieder der Gruppe online waren.|How many group members were online.
operation|Verweis auf den Vorgang, zu dem diese Aktion gehört.|Reference to the process this action belongs to.
opponent|Name deines Gegners im Duell.|Name of your duel opponent.
outKBs|Daten zum Server, in Byte je Sekunde.|Data to the server, in bytes per second.
outgoing|Gold, das du im Handel angeboten hast.|Money you offered in the trade.
over2ms|Wie viele Durchläufe länger als zwei Millisekunden dauerten.|How many runs took longer than two milliseconds.
overlays|Wie viele Teile der Karte du aufgedeckt hattest.|How many parts of the map you had uncovered.
own|Auf welcher Seite du gespielt hast (Zahl des Spiels).|Which side you played on (the game's number).
ownAccepted|Ob du den Handel bestätigt hattest. 1 bedeutet ja.|Whether you had accepted the trade. 1 means yes.
page|Welche Seite des Buchs oder Schilds.|Which page of the book or sign.
parent|Verweis auf das übergeordnete Fenster oder die Transaktion.|Reference to the window or transaction above it.
part|Wievielter Teil einer langen Liste es ist.|Which part of a long list this is.
parts|In wie viele Teile die Liste aufgeteilt wurde.|How many parts the list was split into.
paused|Ob die Leiste angehalten war.|Whether the bar was paused.
pinned|Wie viele ältere Einträge behalten wurden, weil andere sie noch brauchen.|How many older entries were kept because others still need them.
player|Name des Spielers, um den es geht.|Name of the player concerned.
points|Punkte.|Points.
achievement.earned.points|Punkte, die der Erfolg bringt.|Points the achievement gives.
achievement.summary.points|Deine Erfolgspunkte insgesamt.|Your achievement points in total.
player.combo.points|Combopunkte auf deinem Ziel.|Combo points on your target.
postage|Porto für die Post.|Postage for the mail.
present|Ob dein Begleiter bei dir war.|Whether your pet was with you.
previous|Verweis auf den vorherigen Eintrag dieser Art. So erkennt OmniView Lücken.|Reference to the previous entry of this kind. OmniView finds gaps that way.
price|Preis, den das Preis-Add-on für ein Stück nennt.|Price the price add-on gives for one piece.
own_entries.progress|So viel wurde seit dem Anlegen gezählt. Beim Gegenstand ohne Zählung: so viele sind jetzt da.|What has been counted since the entry was made. For an item without a count: how many are there now.
goal|Das Ziel, das du dem Eintrag gegeben hast.|The goal you gave the entry.
percent|Fortschritt in Prozent, höchstens 100: zum Ziel, zur nächsten Rufstufe oder bis voll.|Progress in percent, at most 100: towards the goal, the next reputation rank or full.
kills.isPlayer|Ob der Besiegte ein anderer Spieler war.|Whether the defeated one was another player.
boss_fights.won|Ob der Boss besiegt wurde.|Whether the boss was defeated.
boss_fights.seconds|Dauer des Bosskampfs.|Duration of the boss fight.
boss_fights.size|Wie viele Spieler am Bosskampf teilnehmen können.|How many players the boss fight is made for.
drops|Namen der Gegenstände, um die nach diesem Bosskampf gewürfelt wurde.|Names of the items rolled for after this boss fight.
dropCount|Um wie viele verschiedene Gegenstände nach diesem Bosskampf gewürfelt wurde.|How many different items were rolled for after this boss fight.
encounter|Nummer des Bosskampfs im Spiel. Sie ist in jeder Sprache gleich.|The game's number of the boss fight. It is the same in every language.
rolls.boss|Boss, von dem dieser Gegenstand stammt. Leer bei Beute gewöhnlicher Gegner.|Boss this item came from. Empty for loot of ordinary enemies.
duels.seconds|Dauer des Duells ab dem Ende des Countdowns.|Duration of the duel from the end of the countdown.
rollChoice|Wofür sich der Spieler entschieden hat: Bedarf, Gier, gepasst oder Entzaubern.|What the player chose: need, greed, passed or disenchant.
rolled|Die gewürfelte Zahl von 1 bis 100.|The number rolled, from 1 to 100.
won|Ob dieser Spieler den Wurf gewonnen hat. Das belegt noch nicht, dass der Gegenstand auch angekommen ist.|Whether this player won the roll. That is not yet proof that the item arrived.
own_entries.item|Der Gegenstand, für den der Eintrag steht.|The item the entry stands for.
stock|So viele hast du davon jetzt in Taschen und Bank.|How many of it you have in bags and bank now.
own_entries.spell|Der Zauber, für den der Eintrag steht.|The ability the entry stands for.
ammo.item|Welche Munition im Munitionsplatz lag.|Which ammunition lay in the ammunition slot.
reached|Wann das Ziel erreicht wurde.|When the goal was reached.
progress|Fortschritt zum nächsten PvP-Rang in Tausendsteln. 1000 bedeutet geschafft.|Progress to the next PvP rank in thousandths. 1000 means done.
pvp|Ob du für PvP markiert und damit angreifbar warst.|Whether you were flagged for PvP and could be attacked.
quality|Seltenheit des Gegenstands: 0 grau, 1 weiß, 2 grün, 3 blau, 4 lila.|Rarity of the item: 0 grey, 1 white, 2 green, 3 blue, 4 purple.
quantity|Wie viele Stück.|How many pieces.
item.ammo.quantity|Wie viel Munition du noch hattest.|How much ammunition you had left.
quest|Nummer der Quest. OmniView zeigt dazu den Namen.|Number of the quest. OmniView shows its name.
race|Volk des Spielers.|The player's race.
raid|Ob es ein Schlachtzug war und keine normale Gruppe.|Whether it was a raid and not a normal group.
rank|Rang.|Rank.
profession.recipes.rank|Deine Fertigkeit in diesem Beruf.|Your skill in this profession.
pvp.stats.rank|Dein PvP-Rang als Zahl.|Your PvP rank as a number.
rankIndex|Gildenrang als Zahl. 0 ist der Gildenmeister.|Guild rank as a number. 0 is the guild master.
raw|Unverrechnete Bedrohung in Prozent.|Unscaled threat in percent.
reaction|Wie eine Einheit oder Fraktion zu dir steht: 1 bis 3 feindlich, 4 neutral, ab 5 freundlich, 8 ehrfürchtig.|How a unit or faction feels about you: 1 to 3 hostile, 4 neutral, 5 and up friendly, 8 exalted.
ready|Ob der Spieler beim Bereitschaftscheck bereit war.|Whether the player was ready at the ready check.
realm|Realm des Spielers.|The player's realm.
reason|Warum dieser Eintrag entstanden ist.|Why this entry was made.
recipe|Nummer des Rezepts.|Number of the recipe.
region|Spielregion als Zahl, etwa 3 für Europa.|Game region as a number, such as 3 for Europe.
remaining|Wie lange es noch dauerte, in Millisekunden.|How much time was left, in milliseconds.
remember|Ob deine Antwort auf die Kampflog-Frage gemerkt wurde.|Whether your answer to the combat log question was remembered.
removed|Ob der Eintrag verschwunden ist.|Whether the entry disappeared.
journal.offload.removed|Wie viele Einträge nach der Sicherung aus der Spieldatei entfernt wurden.|How many entries left the game file after they were backed up.
journal.removed.removed|Wie viele der ältesten Einträge gelöscht wurden.|How many of the oldest entries were deleted.
required|Ob das Material zwingend nötig war.|Whether the material was mandatory.
requiredLevel|Stufe, die du dafür brauchst.|Level you need for it.
requiredSlots|Wie viele verschiedene Materialien das Rezept verlangt.|How many different materials the recipe asks for.
rested|Wie viel erholte Erfahrung du noch hattest.|How much rested experience you had left.
resting|Ob du dich erholt hast, etwa im Gasthaus oder in einer Stadt.|Whether you were resting, such as in an inn or a city.
returned|Ob die Post zurückgeschickt wurde.|Whether the mail was returned.
right|Stand der rechten Seite in der Anzeige, meist die Horde.|State of the right side of the display, usually the Horde.
role|Rolle in der Gruppe: Schutz, Heilung oder Schaden.|Role in the group: tank, healer or damage.
economy.invoice.role|Ob du auf dieser Rechnung Käufer oder Verkäufer warst.|Whether you were buyer or seller on this invoice.
roll|Gewürfelte Zahl.|Number rolled.
loot.roll.roll|Nummer der Würfelrunde.|Number of the loot roll.
rollID|Nummer der Würfelrunde in der Beuteliste.|Number of the roll in the loot history.
samplerCalls|Wie oft OmniView deine Position gelesen hat.|How often OmniView read your position.
samplerMaxUs|Längste einzelne Positionsmessung, in Millionstel Sekunden.|Longest single position reading, in millionths of a second.
samplerUs|Zeit aller Positionsmessungen zusammen, in Millionstel Sekunden.|Time of all position readings together, in millionths of a second.
samples|Wie viele Wegpunkte in diesem Block stecken.|How many position samples this block holds.
scale|Wie schnell die Leiste läuft.|How fast the bar runs.
scaled|Deine Bedrohung in Prozent. Bei 100 greift der Gegner dich an.|Your threat in percent. At 100 the enemy attacks you.
school|Magieschule als Zahl, etwa 1 körperlich, 4 Feuer, 16 Frost.|School of magic as a number, such as 1 physical, 4 fire, 16 frost.
scope|Welcher Bereich gelesen wurde, etwa Taschen oder Bank.|Which area was read, such as bags or bank.
seconds|Dauer in Sekunden.|Duration in seconds.
economy.auction.seconds|Restlaufzeit der Auktion in Sekunden.|Time left on the auction in seconds.
secret|Ob das Spiel den Wortlaut zurückgehalten hat.|Whether the game withheld the wording.
segment|Nummer des ausgelagerten Datenabschnitts.|Number of the data section that was moved out.
self|Ob du selbst etwas hergestellt hast und kein anderer Spieler.|Whether you crafted something yourself and not another player.
sell|Was ein Händler für ein Stück bezahlt.|What a merchant pays for one piece.
sender|Wer die Nachricht geschrieben oder gesagt hat.|Who wrote or said the message.
server|Uhrzeit des Servers (Sekunden seit 1970).|Time of the server (seconds since 1970).
sessionHK|Deine ehrenhaften Siege seit dem Einloggen.|Your honorable kills since login.
sessionHonor|Deine Ehre seit dem Einloggen.|Your honor since login.
set|Nummer des Ausrüstungssets.|Number of the equipment set.
sex|Geschlecht der Figur: 2 männlich, 3 weiblich.|Sex of the character: 2 male, 3 female.
side|Auf welcher Seite des Handels der Gegenstand lag.|Which side of the deal the item was on.
sighting|Nummer der Begegnung. Auftauchen und Verschwinden eines Spielers tragen dieselbe.|Number of the encounter. A player's appearing and disappearing share it.
signal|Durch welches Spielsignal OmniView davon erfahren hat.|Which game signal told OmniView about it.
size|Größe.|Size.
encounter.state.size|Wie viele Spieler am Bosskampf teilnehmen können.|How many players the boss encounter is made for.
group.roster.size|Wie viele Spieler in der Gruppe waren.|How many players were in the group.
item.sample.size|Wie viele Plätze die Tasche hat.|How many slots the bag has.
skill|Name des Berufs.|Name of the profession.
skipped|Wie viele gleiche Ereignisse davor zusammengefasst wurden.|How many equal events before it were summed up.
slot|Platznummer, etwa in Tasche, Beutefenster oder Ausrüstung.|Slot number, such as in a bag, loot window or your gear.
slotType|Ob im Beutefenster Gold, ein Gegenstand oder eine Währung lag.|Whether the loot window held money, an item or a currency.
slots|Wie viele Plätze verglichen wurden.|How many slots were compared.
source|Woher die Angabe stammt.|Where the information comes from.
player.aura.source|Wer den Effekt gewirkt hat, soweit das Spiel es verrät.|Who cast the effect, as far as the game reveals it.
price.external.source|Welches Preis-Add-on den Preis geliefert hat.|Which price add-on supplied the price.
item.appearance.source|Nummer der Quelle, aus der das Aussehen stammt.|Number of the source the appearance comes from.
sourceCollected|Ob du genau diese Quelle des Aussehens schon hattest.|Whether you already had exactly this source of the appearance.
spec|Nummer deiner Spezialisierung.|Number of your specialization.
specName|Name deiner Spezialisierung.|Name of your specialization.
specialFree|Freie Plätze in Spezialtaschen wie Köcher oder Kräutertasche.|Free slots in special bags such as quivers or herb bags.
specialTotal|Plätze in Spezialtaschen insgesamt.|Slots in special bags in total.
spell|Nummer des Zaubers. OmniView zeigt dazu den Namen.|Number of the spell. OmniView shows its name.
stack|Wie viele Stück auf einen Platz passen.|How many pieces fit into one slot.
economy.receipt.stack|Wie viele Stück ein Stapel beim Händler hat.|How many pieces one stack at the merchant holds.
stacks|Wie oft der Effekt gestapelt war.|How many stacks the effect had.
stage|In welchem Abschnitt der Vorgang war.|Which stage it was in.
combat.presence.stage|Ob der Spieler gerade aufgetaucht oder verschwunden ist.|Whether the player has just appeared or disappeared.
duel.state.stage|Abschnitt des Duells: gefordert, außerhalb des Bereichs oder beendet.|Stage of the duel: requested, out of bounds or finished.
quest.text.stage|An welcher Stelle der Text stand: Beschreibung, Fortschritt oder Abschluss.|Where the text appeared: description, progress or completion.
start|Beginn des Abschnitts, in Millisekunden.|Start of the section, in milliseconds.
starts|Wann der Feiertag beginnt.|When the holiday begins.
stat|Nummer der Statistik im Spiel.|Number of the statistic in the game.
state|Zustand nach diesem Ereignis.|State after this event.
combat.state.state|Ob der Kampf begonnen hat oder vorbei war.|Whether combat began or was over.
economy.auction.state|Was mit der Auktion geschah: eingestellt, geboten, gekauft oder nicht mehr vorhanden.|What happened to the auction: posted, bid on, bought or gone.
economy.interaction.state|Ob das Fenster geöffnet oder geschlossen wurde.|Whether the window was opened or closed.
economy.mail.state|Was mit der Post geschah: gesehen, entnommen, entworfen oder verschickt.|What happened to the mail: seen, taken, drafted or sent.
movement.edge.state|Was sich an deiner Bewegung geändert hat, etwa losgelaufen oder stehen geblieben.|What changed in your movement, such as started or stopped.
player.aura.state|Ob der Effekt dazukam, sich änderte oder endete.|Whether the effect was added, changed or ended.
player.cast.state|Abschnitt des Zaubers: begonnen, gelungen, unterbrochen oder fehlgeschlagen.|Stage of the cast: started, succeeded, interrupted or failed.
player.cast.bar|Kennung des Zauberbalkens, die das Spiel mitschickt.|ID of the cast bar the game sends along.
player.cast.by|Wer den Zauber unterbrochen hat (Kennung).|Who interrupted the cast (ID).
player.life.state|Ob du gestorben bist, zum Geist wurdest oder wieder lebst.|Whether you died, became a ghost or live again.
quest.state.state|Was mit der Quest geschah: angenommen, erfüllt, abgegeben oder abgebrochen.|What happened to the quest: accepted, completed, turned in or abandoned.
status|Stand des Vorgangs.|Status of the process.
combat.threat.status|Wie sicher der Gegner dich angreift, von 0 (nicht) bis 3 (sicher).|How firmly the enemy attacks you, from 0 (not) to 3 (secure).
pvp.queue.status|Ob du wartest, eingeladen oder im Schlachtfeld warst.|Whether you were waiting, invited or inside the battleground.
string|Genaue technische Beschreibung der Gegenstandsvariante.|Exact technical description of the item variant.
subclass|Genauere Warengruppe, etwa Stoff, Kräuter oder Dolche.|Finer item group, such as cloth, herbs or daggers.
subzone|Name des Ortes innerhalb des Gebiets.|Name of the place within the zone.
success|Ob der Boss besiegt wurde.|Whether the boss was defeated.
suffix|Zufälliger Namenszusatz des Gegenstands, etwa „des Bären“, als Zahl.|Random suffix of the item, such as "of the Bear", as a number.
tab|In welchem Reiter des Zauberbuchs der Zauber steht.|Which tab of the spellbook the spell is in.
tanking|Ob der Gegner gerade dich angegriffen hat.|Whether the enemy was attacking you.
tapDenied|Ob der Gegner jemand anderem gehörte und dir nichts brachte.|Whether the enemy belonged to someone else and gave you nothing.
target|Auf wen oder was es gerichtet war.|Who or what it was aimed at.
chat.message.target|An wen die Nachricht ging.|Who the message went to.
text|Wortlaut.|Wording.
theirAccepted|Ob der andere Spieler den Handel bestätigt hatte. 1 bedeutet ja.|Whether the other player had accepted the trade. 1 means yes.
thisHK|Deine ehrenhaften Siege dieser Woche.|Your honorable kills of this week.
thisHonor|Deine Ehre dieser Woche.|Your honor of this week.
threshold|Ab welcher Seltenheit um Beute gewürfelt wird.|From which rarity on loot is rolled for.
through|Bis zu welchem Eintrag ausgelagert oder gelöscht wurde.|Up to which entry was moved out or deleted.
timer|Welche Leiste es war, etwa Atem, Erschöpfung oder Feuer.|Which bar it was, such as breath, fatigue or fire.
title|Überschrift.|Heading.
player.title.title|Nummer des Titels, den du getragen hast.|Number of the title you were wearing.
to|Ende des schnellen Hin und Her, in Millisekunden.|End of the quick back and forth, in milliseconds.
token|Über welche Anzeige die Einheit gesehen wurde, etwa Ziel, Namensplakette oder Gruppe.|Through which display the unit was seen, such as target, nameplate or party.
total|Gesamtzahl.|Total number.
player.played.total|Deine gesamte Spielzeit mit diesem Charakter, in Sekunden.|Your total time played on this character, in seconds.
item.bagspace.total|Plätze in deinen normalen Taschen insgesamt.|Slots in your normal bags in total.
who.result.total|Wie viele Spieler die /wer-Suche gefunden hat.|How many players the /who search found.
totalUs|Gesamte Rechenzeit, in Millionstel Sekunden.|Total computing time, in millionths of a second.
trigger|Was OmniView veranlasst hat, hinzusehen. Meist der Name eines Spielsignals.|What made OmniView look. Usually the name of a game signal.
economy.delta.trigger|Spielsignal, das die Goldänderung gemeldet hat.|Game signal that reported the money change.
unit|Welche Einheit gemeint ist, etwa Spieler, Begleiter oder Gruppenmitglied.|Which unit is meant, such as player, pet or party member.
combat.kill.unit|Verweis auf den Eintrag mit den Einzelheiten zum Gegner.|Reference to the entry with the details of the enemy.
unitPrice|Preis für ein einzelnes Stück.|Price for a single piece.
unspent|Wie viele Talentpunkte du noch nicht verteilt hattest.|How many talent points you had not spent yet.
upgrade|Ob ein anderes Add-on den Gegenstand als Verbesserung einstuft.|Whether another add-on rates the item as an upgrade.
value|Der gemessene oder eingestellte Wert.|The measured or chosen value.
client.setting.value|Neuer Wert der Spieleinstellung.|New value of the game setting.
combat.threat.value|Deine Bedrohung als Zahl.|Your threat as a number.
item.wealth.value|Wert der Vermögensstatistik, so wie das Spiel ihn anzeigt.|Value of the wealth statistic as the game shows it.
progress.change.value|Ruf-, Fertigkeits- oder Währungswert nach der Änderung.|Reputation, skill or currency value after the change.
variant|Verweis auf die genaue Ausführung des Gegenstands mit Verzauberung und Zusatz.|Reference to the exact version of the item with enchantment and suffix.
variants|Wie viele verschiedene Gegenstände verglichen wurden.|How many different items were compared.
version|Version des Add-ons.|Version of the add-on.
via|Wie der seltene Gegner entdeckt wurde.|How the rare enemy was found.
waited|Wie lange du schon gewartet hattest.|How long you had already waited.
what|Was bei der Probe geprüft wurde.|What the probe checked.
widget|Nummer der Punkteanzeige am oberen Bildschirmrand.|Number of the score display at the top of the screen.
winner|Wer gewonnen hat.|Who won.
world|Verzögerung (Ping) zum Spielserver in Millisekunden.|Delay (ping) to the game server in milliseconds.
wx|Deine Lage in der Welt in Hundertstel Yards, West-Ost.|Your place in the world in hundredths of a yard, west-east.
wy|Deine Lage in der Welt in Hundertstel Yards, Nord-Süd.|Your place in the world in hundredths of a yard, north-south.
x|Lage auf der Gebietskarte von links nach rechts.|Place on the zone map from left to right.
xp|Erfahrungspunkte.|Experience points.
player.xp.xp|Erfahrung, die du auf der aktuellen Stufe schon hattest.|Experience you already had on the current level.
quest.state.xp|Erfahrung, die die Quest bringt.|Experience the quest gives.
quest.text.xp|Erfahrung, die die Quest bringt.|Experience the quest gives.
y|Lage auf der Gebietskarte von oben nach unten.|Place on the zone map from top to bottom.
years|Wie viele Jahre es her ist.|How many years ago it was.
yesterdayHK|Deine ehrenhaften Siege von gestern.|Your honorable kills of yesterday.
yesterdayHonor|Deine Ehre von gestern.|Your honor of yesterday.
z|Deine Höhe in der Welt in Hundertstel Yards.|Your height in the world in hundredths of a yard.
zone|Name des Gebiets.|Name of the zone.
quest.meta.zone|Nummer des Gebiets, zu dem die Quest gehört.|Number of the zone the quest belongs to.
ability|Name der Fähigkeit aus dem Kampflog.|Name of the ability from the combat log.
abilityID|Nummer der Fähigkeit im Spiel.|Number of the ability in the game.
actionID|Nummer des Zaubers, Gegenstands oder Makros auf dem Leistenplatz.|Number of the spell, item or macro on the bar slot.
actionKind|Ob auf dem Leistenplatz ein Zauber, ein Gegenstand oder ein Makro liegt.|Whether the bar slot holds a spell, an item or a macro.
actor|Mit welchem deiner Charaktere es geschah.|Which of your characters it happened on.
assumedReturnQuantity|Geschätzte Stückzahl, die unverkauft aus dem Auktionshaus zurückkommt.|Estimated number of pieces that come back unsold from the auction house.
auctionValue|Wert laut Auktionshaus, abzüglich der Gebühr. Braucht ein Preis-Add-on.|Value according to the auction house, minus the cut. Needs a price add-on.
b|Ja oder Nein aus einer Spielabfrage.|Yes or no from a game query.
bag|Nummer der Tasche. 0 ist der Rucksack.|Number of the bag. 0 is the backpack.
balance|Wie viel Gold du zu diesem Zeitpunkt hattest.|How much money you had at that moment.
bound|Ob der Gegenstand an dich gebunden ist.|Whether the item is bound to you.
key_bindings.bound|Ob auf diesem Leistenplatz eine Taste liegt.|Whether this bar slot has a key.
cause|Wodurch das Gold kam oder ging: Beute, Händler, Post, Quest, Lehrer, Dienste wie Talente verlernen und so weiter. Unbekannt heißt: Das Spiel hat keinen Beleg geliefert.|What brought or took the money: loot, merchant, mail, quest, trainer, services such as resetting talents and so on. Unknown means that the game gave no receipt.
changed|Ob sich der Wert gegenüber vorher geändert hat.|Whether the value changed compared to before.
className|Warengruppe als Wort, wie das Spiel sie nennt.|Item group as a word, as the game calls it.
command|Welcher Befehl auf der Taste liegt.|Which command the key has.
what|Wofür das Gold genau war: der verkaufte Gegenstand, die Quest, die Kreatur oder ein Wort wie Reparatur, Flug, Gebot.|What exactly the money was for: the item sold, the quest, the creature or a word like repair, flight, bid.
system|Ob die Post vom Spiel kam (Auktionshaus, Belohnung), also keine Antwort möglich ist.|Whether the mail came from the game (auction house, reward), so no answer is possible.
notice|Was das Auktionshaus im Betreff meldet: verkauft, überboten, ersteigert, abgelaufen, zurückgezogen.|What the auction house reports in the subject: sold, outbid, won, expired, cancelled.
crafted|Ob der verkaufte Gegenstand selbst hergestellt war.|Whether the sold item was crafted by you.
credit|Ob der Kill dir zählte, also Beute oder Erfahrung brachte.|Whether the kill counted for you, so it gave loot or experience.
criticalHits|Wie viele Treffer kritisch waren.|How many hits were critical.
damage|Verursachter Schaden.|Damage done.
day|Fasst alles nach Kalendertag zusammen.|Groups everything by calendar day.
deaths|Wie oft jemand gestorben ist.|How often someone died.
dict|Mehrere benannte Werte in einem Eintrag.|Several named values in one entry.
elapsed|Sekunden seit dem Beginn der Kampflogdatei.|Seconds since the combat log file began.
elite|Ob der Gegner Elite war.|Whether the enemy was elite.
environmentCause|Woran jemand ohne Gegner Schaden nahm, etwa Sturz, Ertrinken oder Feuer.|What hurt someone without an enemy, such as falling, drowning or fire.
eventKey|Nummer der Logzeile. Damit zählt jedes Ereignis genau einmal.|Number of the log line, so every event counts exactly once.
eventType|Art der Logzeile, etwa Nahkampftreffer, Zauberschaden oder Heilung.|Kind of log line, such as melee hit, spell damage or healing.
expense|Gold, das du ausgegeben hast.|Money you spent.
gatherKind|Was gesammelt wurde: Kräuter, Erz, Gekürschnertes oder eine geöffnete Truhe.|What was gathered: herbs, ore, a skinned creature or an opened chest.
inCombat|Ob der Schuss zu einem Kampf gehörte, auch der erste Schuss, der ihn eröffnet.|Whether the shot belonged to a fight, including the first shot that starts it.
node|Name der Pflanze, Ader oder Truhe, wie das Spiel ihn beim Sammeln nennt.|Name of the plant, vein or chest as the game gives it while gathering.
nodeId|Kennung genau dieses einen Vorkommens. Zählt eine Ader einmal, auch wenn du sie mehrmals abbaust.|Identity of exactly this node. Counts a vein once even if you mine it several times.
bagPlace|Wo der Gegenstand liegt: Taschen, Bank oder Accountbank.|Where the item is: bags, bank or account bank.
petDamage|Anteil des Schadens, den Begleiter dieses Spielers gemacht haben.|Share of the damage done by this player's pets.
pieces|Wie viele Stück insgesamt dort liegen.|How many pieces are stored there in total.
usedSlots|Wie viele Plätze belegt sind.|How many slots are used.
unpriced|Belegte Plätze, für die kein Preis bekannt ist. Sie fehlen im Wert.|Used slots without a known price. They are missing from the value.
gain|Um wie viel das Questziel vorankam.|How much the quest objective advanced.
airSeconds|Zeit, in der das Spiel dich als fallend meldete: Sprünge, Stürze und langsames Fallen, ohne Fliegen und Schwimmen.|Time the game reported you as falling: jumps, falls and slow falls, without flying and swimming.
longFalls|Fallphasen ab 1,5 Sekunden. Ein normaler Sprung dauert höchstens etwa eine Sekunde, hier ging es also tief hinunter oder langsam abwärts.|Falling episodes of 1.5 seconds or more. A normal jump takes about one second at most, so this was a long way down or a slow fall.
levelUp|Mit dieser Erfahrung hast du eine neue Stufe erreicht.|With this experience you reached a new level.
mountedYards|So viel der Strecke warst du auf einem Reittier unterwegs, ohne Flugmeister.|This much of the distance you were on a mount, without flight masters.
glideSeconds|Zeit, in der dein Charakter geglitten ist, laut Spiel.|Time your character was gliding, according to the game.
healed|Geheilte Lebenspunkte.|Health healed.
healing|Geleistete Heilung.|Healing done.
historicalMarket|Marktwert zu dem Zeitpunkt, als du den Gegenstand bekommen hast.|Market value at the time you got the item.
hits|Wie oft getroffen wurde.|How often it hit.
honor|Ehre in diesem Schlachtfeld.|Honor in this battleground.
honorableKills|Ehrenhafte Siege in diesem Schlachtfeld.|Honorable kills in this battleground.
income|Gold, das du eingenommen hast.|Money you earned.
itemClass|Warengruppe, etwa Waffe, Rüstung oder Handwerksware.|Item group, such as weapon, armor or trade goods.
itemSubclass|Genauere Warenart, etwa Kräuter, Stoff oder Dolche.|Finer item type, such as herbs, cloth or daggers.
items|Wie viele Ausrüstungsteile bekannt sind.|How many gear pieces are known.
jumps|Wie oft du gesprungen oder gefallen bist.|How often you jumped or fell.
keySpell|Taste und Zauber zusammen, also was du mit welcher Taste gewirkt hast.|Key and spell together: what you cast with which key.
keyState|Ob die Taste eindeutig zu diesem Zauber gehörte.|Whether the key clearly belonged to this spell.
killSeq|Welcher einzelne Kill es war. Zählt jeden Gegner genau einmal.|Which single kill it was. Counts every enemy exactly once.
killerType|Ob ein Spieler, eine Kreatur oder die Umgebung schuld war.|Whether a player, a creature or the environment was responsible.
killingBlows|Wie oft jemand den letzten Schlag hatte.|How often someone landed the last hit.
kills|Wie viele Gegner besiegt wurden.|How many enemies were defeated.
levelDiff|Wie viele Stufen der Gegner über oder unter dir war.|How many levels the enemy was above or below you.
logFile|Aus welcher Kampflogdatei die Zeile stammt.|Which combat log file the line comes from.
logLine|Zeilennummer in der Kampflogdatei.|Line number in the combat log file.
lootQuest|Quest, die zu der Beute dieses Gegners passt. Aus den Daten abgeleitet, nicht vom Spiel bestätigt.|Quest that fits this enemy's loot. Derived from the data, not confirmed by the game.
lootQuestName|Name der Quest, die zu der Beute dieses Gegners passt. Abgeleitet.|Name of the quest that fits this enemy's loot. Derived.
market|Preis im Auktionshaus laut Preis-Add-on.|Auction house price according to the price add-on.
marketValue|Wert nach dem Marktpreis. Braucht ein Preis-Add-on.|Value by market price. Needs a price add-on.
matched|Ob die Verknüpfung einen passenden Eintrag gefunden hat.|Whether the link found a matching entry.
melee|Ob der tödliche Treffer ein Nahkampfangriff war.|Whether the fatal hit was a melee attack.
moved|Munition, die nur umgelagert und nicht verschossen wurde.|Ammunition that was only moved, not fired.
number|Eine laufende Nummer.|A running number.
objectId|Welche Ader, Pflanze oder Kiste es war.|Which vein, plant or chest it was.
observedNet|Was nach der Auktionsgebühr wirklich bei dir ankam.|What really reached you after the auction cut.
offset|Zeit zwischen den beiden verknüpften Einträgen.|Time between the two linked entries.
ok|Ob die Abfrage gelungen ist.|Whether the query worked.
openSaleQuantity|Stück, die noch nicht verkauft sind.|Pieces not sold yet.
overkill|Schaden, der über die letzten Lebenspunkte hinausging.|Damage beyond the last health points.
pet|Ob dein Begleiter den Schaden gemacht hat.|Whether your pet did the damage.
priceSource|Welches Add-on den Preis geliefert hat.|Which add-on supplied the price.
pricedSaleQuantity|Stück, deren Verkaufserlös belegt ist.|Pieces with a confirmed sale price.
questName|Name der Quest.|Name of the quest.
refill|Munition, die du aufgefüllt hast.|Ammunition you refilled.
result|Wie das Duell oder Schlachtfeld für dich ausging.|How the duel or battleground ended for you.
running|Ob die Zeitspanne noch läuft.|Whether the time span is still running.
s|Text aus einer Spielabfrage.|Text from a game query.
second|Sekunde der Uhrzeit.|Second of the time of day.
seq|Laufende Nummer jedes Eintrags. Zählt jeden Eintrag genau einmal.|Running number of every entry. Counts each entry exactly once.
session|Eine Spielsitzung vom Einloggen bis zum Ausloggen.|One play session from login to logout.
soldQuantity|Wie viele Stück du verkauft hast.|How many pieces you sold.
sourceKind|Woher die Beute kam: Gegner, Ader, Pflanze, Kiste oder Angeln.|Where the loot came from: enemy, vein, plant, chest or fishing.
sourceName|Wer die Aktion ausgeführt hat.|Who carried out the action.
sourceRole|Ob der Verursacher du, ein anderer Spieler oder ein Gegner war.|Whether the source was you, another player or an enemy.
spent|Wie viele Schuss du verbraucht hast.|How many shots you used.
stamp|Uhrzeit mit Sekundenbruchteilen.|Time of day with fractions of a second.
subclassName|Warenart als Wort, wie das Spiel sie nennt.|Item type as a word, as the game calls it.
subsecond|Bruchteil der Sekunde für genaue Abläufe.|Fraction of the second for precise sequences.
t|Datum und Uhrzeit des Eintrags.|Date and time of the entry.
taken|Schaden, den du erlitten hast.|Damage you took.
targetLevel|Stufe des besiegten Gegners.|Level of the defeated enemy.
targetName|Wen die Aktion getroffen hat.|Who the action hit.
targetRole|Ob das Ziel du, ein anderer Spieler oder ein Gegner war.|Whether the target was you, another player or an enemy.
trackedQuest|Ob die Beute zu einer Quest gehört, die du gerade verfolgst.|Whether the loot belongs to a quest you are tracking.
transmog|Ob das Aussehen jedes Ausrüstungsplatzes bekannt ist.|Whether the look of every gear slot is known.
units|Wie viele Einheiten im Eintrag stehen.|How many units the entry holds.
v|Zahl aus einer Spielabfrage.|Number from a game query.
values|Liste mehrerer Werte.|List of several values.
variantRef|Genaue Ausführung des Gegenstands mit Zusatz und Verzauberung.|Exact version of the item with suffix and enchantment.
vendorValue|Was ein Händler dafür bezahlt.|What a merchant pays for it.
week|Fasst alles nach Kalenderwoche zusammen, benannt nach dem Montag.|Groups everything by calendar week, named by its Monday.
month|Fasst alles nach Monat zusammen.|Groups everything by month.
weekday|Fasst alles nach Wochentag zusammen.|Groups everything by weekday.
dayhour|Fasst alles nach der Stunde des Tages zusammen, egal an welchem Tag.|Groups everything by the hour of the day, whatever day it was.
yards|Zurückgelegte Strecke in Yards.|Distance covered in yards.
entry|Platz des Eintrags in der aufgezeichneten Liste, beginnend bei 1.|Position of the entry in the recorded list, starting at 1.
current|Ob dieser Eintrag zum neuesten bekannten Stand gehört. Mit dem Filter „Ja“ siehst du nur, was zuletzt galt.|Whether this entry belongs to the newest known state. Filter for yes to see only what applied last.
keyID|Nummer, unter der das Spiel diesen Eintrag führt.|Number under which the game keeps this entry.
date|Tag, an dem es erreicht wurde (Jahr-Monat-Tag).|Day it was reached (year-month-day).
seller|Wer den Gegenstand verkauft.|Who sells the item.
actionSlot|Nummer des Platzes auf den Aktionsleisten (1 bis 120).|Number of the slot on the action bars (1 to 120).
itemLevel|Gegenstandsstufe.|Item level.
icon|Nummer oder Name des Symbols im Spiel.|Number or name of the icon in the game.
perCharacter|Ob das Makro nur zu diesem Charakter gehört.|Whether the macro belongs to this character only.
entryID|Nummer der gewählten Möglichkeit an diesem Talentplatz.|Number of the chosen option at this talent place.
namespace|Funktionsgruppe, die das Spiel Add-ons anbietet.|Group of functions the game offers to add-ons.
activity|Nummer der Aktivität in der Gruppensuche.|Number of the activity in the group finder.
leaderName|Anführer der angebotenen Gruppe.|Leader of the listed group.
listedFor|Wie lange die Gruppe schon angeboten wurde.|How long the group had been listed.
members|Wie viele Mitglieder die Gruppe hatte.|How many members the group had.
illusion|Nummer des Verzauberungs-Aussehens.|Number of the enchantment look.
bosses|Wie viele Bosse die Instanz hat.|How many bosses the instance has.
bossesKilled|Wie viele Bosse du in dieser Instanz schon besiegt hast.|How many bosses you have already defeated in this instance.
locked|Ob die Sperre gilt.|Whether the lockout is in force.
sample|Verweis auf die Probe mit dem Tascheninhalt.|Reference to the sample with the bag contents.
effect|Zeile mit einem Effekt des Gegenstands.|Line with an effect of the item.
type|Datenart, die ausgeschaltet war.|Data type that was switched off.
available|Wie viele Stück der Händler vorrätig hat. -1 bedeutet unbegrenzt.|How many pieces the merchant has in stock. -1 means unlimited.
option|Antwort, die der NPC im Gespräch anbietet.|Answer the NPC offers in the conversation.
optionID|Nummer der Antwort im Spiel.|Number of the answer in the game.
stableSlot|Platz im Stall.|Slot in the stable.
cost|Preis beim Lehrer.|Price at the trainer.
service|Was der Lehrer beibringt.|What the trainer teaches.
baseAppearance|Nummer des eigentlichen Aussehens des Gegenstands.|Number of the item's own look.
hidden|Ob das Teil unsichtbar gemacht ist.|Whether the piece is made invisible.
instance.lockouts.name|Name der Instanz, für die die Sperre gilt.|Name of the instance the lockout is for.
instance.lockouts.id|Nummer der gespeicherten Instanz. Gleiche Nummer heißt: dieselbe Instanz.|Number of the saved instance. The same number means the same instance.
instance.lockouts.remaining|Wie lange die Sperre beim Aufzeichnen noch galt. Für den aktuellen Stand die Zählart „Restzeit“ nehmen.|How long the lockout still ran when it was recorded. Use the clock "left" for the current value.
instance.lockouts.progress|Besiegte Bosse und Bosse insgesamt, etwa 3/8.|Defeated bosses and all bosses, such as 3/8.
instance.lockouts.size|Wie viele Spieler in die Instanz passen.|How many players the instance takes.
achievement.list.completed|Ob der Erfolg erreicht ist.|Whether the achievement is earned.
achievement.list.name|Name des Erfolgs.|Name of the achievement.
achievement.list.category|Nummer der Erfolgsgruppe.|Number of the achievement category.
achievement.criteria.name|Was für den Erfolg zu tun ist.|What has to be done for the achievement.
achievement.criteria.completed|Ob diese Teilaufgabe erfüllt ist.|Whether this part is done.
achievement.criteria.quantity|Wie viel davon geschafft ist.|How much of it is done.
achievement.criteria.required|Wie viel nötig ist.|How much is needed.
auction.seen.quantity|Stück in der Auktion.|Pieces in the auction.
character.actions.kind|Was auf dem Platz liegt: spell (Zauber), item (Gegenstand) oder macro (Makro).|What is on the slot: spell, item or macro.
character.actions.id|Nummer des Zaubers, Gegenstands oder Makros.|Number of the spell, item or macro.
character.bindings.command|Was die Taste auslöst.|What the key triggers.
character.bindings.key|Die belegte Taste.|The bound key.
character.collection.id|Nummer des gesammelten Dings im Spiel.|Number of the collected thing in the game.
character.macros.name|Name des Makros.|Name of the macro.
character.macros.text|Befehle des Makros.|Commands of the macro.
character.stats.stat|Name des Charakterwerts.|Name of the character stat.
character.stats.value|Höhe des Charakterwerts.|Value of the character stat.
character.talents.key|Stelle im Talentbaum.|Place in the talent tree.
character.talents.name|Name des Talents.|Name of the talent.
character.talents.rank|Verteilte Punkte in diesem Talent.|Points spent in this talent.
client.settings.name|Name der Spieleinstellung.|Name of the game setting.
client.settings.value|Wert der Spieleinstellung.|Value of the game setting.
game.notice.value|Eingesetzter Teil der Meldung, etwa ein Name oder eine Zahl.|Inserted part of the message, such as a name or a number.
ignore.list.name|Name des ignorierten Spielers.|Name of the ignored player.
item.tooltip.line|Eine Zeile der Gegenstandsbeschreibung.|One line of the item description.
item.reagent.itemID|Gegenstand, der als Material passt.|Item that fits as a material.
item.lootsource.quantity|Stück aus dieser Quelle.|Pieces from this source.
loot.rollresult.kind|Wie gewürfelt wurde, etwa Bedarf oder Gier.|How the roll was made, such as need or greed.
loot.rollresult.roll|Gewürfelte Zahl.|Number rolled.
mail.pending.sender|Von wem noch Post wartet.|Who the waiting mail is from.
merchant.offer.price|Preis beim Händler.|Price at the merchant.
minimap.tracking.name|Was auf der Minikarte angezeigt werden kann.|What can be shown on the minimap.
npc.gossip.quest|Quest, die der NPC anbietet oder annimmt.|Quest the NPC offers or accepts.
pet.stable.name|Name des Begleiters.|Name of the pet.
profession.recipes.name|Name des Rezepts.|Name of the recipe.
profession.recipes.kind|Schwierigkeit des Rezepts, etwa optimal (steigert sicher) oder trivial (steigert nicht mehr).|Difficulty of the recipe, such as optimal (sure skill gain) or trivial (no gain).
progress.list.key|Nummer oder Name: bei Ruf die Fraktion, bei Haltbarkeit der Ausrüstungsplatz, sonst Währung oder Fertigkeit.|Number or name: the faction for reputation, the gear slot for durability, otherwise the currency or skill.
progress.list.name|Name der Fraktion, Fertigkeit, Währung oder des Ausrüstungsplatzes.|Name of the faction, skill, currency or gear slot.
progress.list.value|Stand in diesem Moment: Ruf, Fertigkeitspunkte, Menge oder Haltbarkeit.|Value at that moment: reputation, skill points, amount or durability.
progress.list.maximum|Höchster oder nächster Stand.|Highest or next value.
pvp.match.name|Name des Mitspielers oder Gegners.|Name of the player.
quest.text.itemID|Gegenstand, den die Quest gibt.|Item the quest gives.
quest.text.quantity|Stück dieser Belohnung.|Pieces of this reward.
quest.meta.npc|NPC, der die Quest vergibt.|NPC that starts the quest.
statistic.list.name|Name der Statistik.|Name of the statistic.
statistic.list.value|Stand der Statistik, so wie das Spiel ihn anzeigt.|Value of the statistic as the game shows it.
statistic.list.id|Nummer der Statistik.|Number of the statistic.
trainer.offer.rank|Rang der Fähigkeit.|Rank of the ability.
trainer.offer.state|available (lernbar), unavailable (noch nicht lernbar) oder used (schon gelernt).|available (can be learned), unavailable (not yet) or used (already learned).
travel.taxinodes.name|Name des Flugpunkts.|Name of the flight point.
travel.taxinodes.kind|Zustand des Flugpunkts, etwa erreichbar oder unbekannt.|State of the flight point, such as reachable or unknown.
who.result.name|Name des gefundenen Spielers.|Name of the player found.
world.poi.name|Name des Orts auf der Karte.|Name of the place on the map.
world.explored.area|Nummer des aufgedeckten Gebiets.|Number of the uncovered area.
combat.meter.name|Spieler, zu dem die Werte gehören.|Player the values belong to.
diag.events.name|Name des Spielereignisses.|Name of the game event.
diag.api.name|Name der geprüften Spielfunktion.|Name of the checked game function.
diag.probe.key|Was geprüft wurde.|What was checked.
diag.probe.value|Ergebnis der Prüfung.|Result of the check.
copy|Nummer, an der das Spiel diese eine Instanz erkennt. Gleiche Nummer heißt: dieselbe Instanz.|Number by which the game knows this one instance. The same number means the same instance.
fresh|Ob es eine neue Instanz war. Wieder in dieselbe hineinzugehen zählt nicht als neu.|Whether it was a new instance. Going back into the same one does not count as new.
freeAt|Zeitpunkt, ab dem diese Instanz nicht mehr zu den fünf pro Stunde zählt.|Point in time from which this instance no longer counts towards the five per hour.
inside|Ob du jetzt noch darin bist.|Whether you are still inside now.
instanceId|Nummer des Dungeons oder Raids im Spiel.|Number of the dungeon or raid in the game.
world.zone.start|Zeitpunkt, an dem du hineingegangen bist.|Point in time when you went in.
world.zone.seconds|Wie lange du drin warst.|How long you were inside.
endsAt|Zeitpunkt, zu dem es abläuft. Mit der Zählart „Zeit bis dahin“ läuft die Anzeige von selbst herunter.|Point in time when it runs out. With the clock "until" the display counts down by itself.
startsAt|Zeitpunkt, zu dem es beginnt.|Point in time when it begins.
progress.list.gain|Um wie viel der Stand gestiegen oder gefallen ist.|By how much the value rose or fell.
]]
local help
local function parsed()
    if help then return help end
    help={}
    for name,de,en in TEXT:gmatch("([^|\n]+)|([^|\n]+)|([^\n]+)") do help[name]={de,en} end
    TEXT=nil
    return help
end
-- Explanation of one field, or nil when the dictionary does not know it.
function H.field(kind,field,lang)
    local h=parsed()
    local e=h[tostring(kind).."."..tostring(field)] or h[field]
    return e and e[lang=="en" and 2 or 1]
end
H.all=parsed

local WORDS={
    de={kinds={int="Zahl",number="Zahl",text="Text",bool="Ja oder Nein"},units={copper="Goldbetrag",seconds="Dauer"},
        form="Art: %s",from="Datenart: %s. %s",unknown="Wert „%s“ dieser Datenart.",
        event="Wert „%s“, den das Spiel beim Ereignis %s mitliefert. Eine eigene Erklärung gibt das Spiel dazu nicht.",
        state="Wert „%s“ aus der Spielabfrage %s. Eine eigene Erklärung gibt das Spiel dazu nicht.",
        numbered="%s. Wert, den das Spiel bei %s mitliefert. Das Spiel nennt dafür keinen Namen.",
        reason="Warum OmniView diesen Zustand abgefragt hat.",unit="Für welche Einheit gefragt wurde, etwa dich selbst oder dein Ziel.",index="Für welchen Platz oder Listeneintrag gefragt wurde.",askedFor="Wonach gefragt wurde, etwa der Name eines Add-ons oder einer Einstellung.",
        off="Wird gerade nicht aufgezeichnet. Einschalten unter „Aufzeichnung“.",use="Als Verlauf mit „+“ hinzufügen oder in den Workspace ziehen."},
    en={kinds={int="number",number="number",text="text",bool="yes or no"},units={copper="money",seconds="duration"},
        form="Type: %s",from="Data set: %s. %s",unknown="Value \"%s\" of this data set.",
        event="Value \"%s\" the game delivers with the event %s. The game gives no explanation of its own.",
        state="Value \"%s\" from the game query %s. The game gives no explanation of its own.",
        numbered="Value no. %s the game delivers with %s. The game has no name for it.",
        reason="Why OmniView asked for this state.",unit="Which unit was asked about, such as yourself or your target.",index="Which slot or list entry was asked about.",askedFor="What was asked about, such as the name of an add-on or a setting.",
        off="Not being recorded at the moment. Switch it on under \"Recording\".",use="Add it as a timeline with \"+\" or drag it into the workspace."},
}
-- Full tooltip of a recorded value: what it is, its kind, where it comes from and whether it is recorded now.
function H.tip(source,field,lang)
    local P=ns.WorkspaceProvider
    local src=P.sources[source]
    if not src then return nil end
    local w=WORDS[lang=="en" and "en" or "de"]
    local i=lang=="en" and 2 or 1
    local meta=src.fields[field] or {}
    local first
    if src.generic then
        local number=tostring(field):match("^v(%d+)$")
        first=src.generic=="st" and (field=="reason" or field=="unit" or field=="index" or field=="askedFor") and w[field]
            or number and string.format(w.numbered,number,src.genericName)
            or string.format(src.generic=="ev" and w.event or w.state,P.fieldLabel(field,lang),src.genericName)
    else first=H.field(src.raw,field,lang) or string.format(w.unknown,P.fieldLabel(field,lang)) end
    local lines={P.fieldLabel(field,lang),first,string.format(w.form,w.units[meta[2]] or w.kinds[meta[1]] or w.kinds.text)}
    if not src.generic then lines[#lines+1]=string.format(w.from,src.label[i],P.sourceTip(source,lang) or "") end
    local R=ns.Recording
    local recorded=not (R and R.enabled)
    for _,kind in ipairs(src.types or {}) do if recorded or R.enabled(kind) then recorded=true; break end end
    if not recorded then lines[#lines+1]=w.off end
    lines[#lines+1]=w.use
    return table.concat(lines,"\n")
end
