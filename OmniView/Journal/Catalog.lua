local _,ns=...
-- P6.1 Data set catalog: the single description of every journal type. Recording filters, export
-- filters, the search, the format header of exports, the documentation tables of the Companion's
-- database and DATENSATZKATALOG.md are all built from this file. Data only; nothing is recorded here.
-- Keys are type names without version (all versions of a type share one entry).
-- level: 1 the basics, go on while the game file is 90 to 97 % full (Journal/Guard.lua); 2 and 3 pause then.
-- flags: E technically necessary (cannot be switched off), P contains names of other players,
-- T contains free game text (NPC or system text, never player chat), H high volume.
local Catalog={VERSION=1,categories={},order={},types={},fields={},concepts={},requires={}}
ns.Catalog=Catalog

local function C(id,parent,de,en,descDe,descEn)
    Catalog.categories[id]={id=id,parent=parent,de=de,en=en,descDe=descDe,descEn=descEn,children={},types={}}
    if parent then table.insert(Catalog.categories[parent].children,id) end
    Catalog.order[#Catalog.order+1]=id
end
local function T(kind,category,level,flags,de,en,descDe,descEn,tags)
    local t={kind=kind,category=category,level=level,essential=flags:find("E")~=nil,persons=flags:find("P")~=nil,
        gameText=flags:find("T")~=nil,volume=flags:find("H")~=nil,de=de,en=en,descDe=descDe,descEn=descEn,tags={}}
    for word in tags:gmatch("%S+") do t.tags[#t.tags+1]=word end
    Catalog.types[kind]=t
    table.insert(Catalog.categories[category].types,kind)
end

-- Category tree ---------------------------------------------------------------------------------
C("all",nil,"Gesamte Datenerfassung","All recording","Alles, was OmniView aufzeichnen kann.","Everything OmniView can record.")
C("economy","all","Wirtschaft","Economy","Gold, Händler, Auktionshaus, Post und Handel.","Money, merchants, auction house, mail and trade.")
C("economy.money","economy","Goldbestand und -bewegungen","Money balance and changes","Jede Änderung des Goldbestands mit Vorher- und Nachherwert.","Every change of the money balance with before and after.")
C("economy.windows","economy","Händler und Dienste","Merchants and services","Geöffnete Händler-, Lehrer-, Flug- und Bankfenster, Käufe, Verkäufe, Reparaturen.","Merchant, trainer, flight and bank windows, purchases, sales, repairs.")
C("economy.auction","economy","Auktionshaus","Auction house","Eigene Auktionen, Gebote, Käufe, gesehene Angebote und Rechnungen.","Own auctions, bids, purchases, seen offers and invoices.")
C("economy.mail","economy","Post","Mail","Eigene Post: Gold, Anhänge, Nachnahme, Porto (ohne Nachrichtentext).","Own mail: money, attachments, COD, postage (no message text).")
C("economy.trade","economy","Handel mit Spielern","Player trade","Handelsfenster mit anderen Spielern: Angebote und Gold.","Trade windows with other players: offers and money.")
C("economy.prices","economy","Preise","Prices","Preise aus installierten Preis-Add-ons mit Scanalter.","Prices from installed price add-ons with scan age.")
C("items","all","Gegenstände","Items","Taschen, Bank, Benutzen, Herstellen, Beute und Sammlung.","Bags, bank, use, crafting, loot and collections.")
C("items.inventory","items","Taschen und Bank","Bags and bank","Bestände in Taschen und Bank, Itemvarianten und Itemdaten.","Contents of bags and bank, item variants and item data.")
C("items.actions","items","Benutzen und Herstellen","Use and crafting","Eigene Itemaktionen: benutzen, herstellen, zerstören und auch plündern (welcher Gegenstand). Ohne sie fehlen Beutequellen.","Own item actions: use, craft, destroy and also looting (which item). Without them loot sources are missing.")
C("items.loot","items","Beute und Würfeln","Loot and rolls","Woher Beute stammt, Würfe und Würfelergebnisse. Welcher Gegenstand geplündert wurde, steht als „Itemaktion“ unter „Benutzen und Herstellen“.","Where loot came from, rolls and roll results. Which item was looted is an \"Item action\" under \"Use and crafting\".")
C("items.appearance","items","Aussehen und Sammlungen","Appearance and collections","Transmog, gesammelte Aussehen, Reittiere, Haustiere, Spielzeuge.","Transmog, collected appearances, mounts, pets, toys.")
C("items.info","items","Iteminformationen","Item information","Tooltiptexte und Bewertungen anderer Add-ons.","Tooltip texts and ratings from other add-ons.")
C("combat","all","Kampf","Combat","Kills, Gegner, Bosskämpfe, PvP und Kampfzustände.","Kills, enemies, encounters, PvP and combat states.")
C("combat.kills","combat","Kills und Tode","Kills and deaths","Getötete Gegner, wer den letzten Schlag hatte, eigene Tode.","Killed enemies, who landed the killing blow, own deaths.")
C("combat.units","combat","Gegner und NPCs","Enemies and NPCs","Gesehene Einheiten mit Stufe, Art, Modell, Ziel und Bedrohung.","Seen units with level, type, model, target and threat.")
C("combat.players","combat","Andere Spieler in der Nähe","Nearby players","Gesehene Spielercharaktere mit Klasse, Stufe und Gilde.","Seen player characters with class, level and guild.")
C("combat.encounters","combat","Bosskämpfe und Kampfstatus","Encounters and combat state","Kampfbeginn und -ende, Bosskämpfe, Zielmarkierungen.","Combat start and end, encounters, raid markers.")
C("combat.pvp","combat","PvP","PvP","Schlachtfelder, Ehre und Duelle.","Battlegrounds, honor and duels.")
C("combat.actions","combat","Zauber und Aktionen","Spells and actions","Zauberphasen aller Einheiten, Aktionsleisten, Reichweite und Abklingzeiten als Spielereignisse.","Cast phases of all units, action bars, range and cooldowns as game events.")
-- R4-159 (owner 18.12.2026: "er kann einfach ein eigenes topic werden"): damage meters on their own
C("meter","all","Schadensmesser","Damage meter","Ergebnisse des eingebauten Schadensmessers je Kampf und Zauber, dazu Schadensmesser-Add-ons.","Results of the built-in damage meter per fight and spell, plus damage meter add-ons.")
C("character","all","Charakter","Character","Ausrüstung, Talente, Zustand und Fortschritt des eigenen Charakters.","Gear, talents, state and progress of the own character.")
C("character.gear","character","Ausrüstung","Gear","Angelegte Ausrüstung, Gegenstandsstufen und Ausrüstungssets.","Equipped gear, item levels and equipment sets.")
C("character.build","character","Talente, Zauber und Bedienung","Talents, spells and controls","Talente, Zauberbuch, Aktionsleisten, Makros, Tastenbelegung, Werte.","Talents, spellbook, action bars, macros, key bindings, stats.")
C("character.state","character","Zustand und Zauber","State and casts","Eigene Zauber, Auren, Abklingzeiten, Leben und Tod, Statusmeldungen.","Own casts, auras, cooldowns, life and death, status messages.")
C("character.progress","character","Fortschritt","Progress","Erfahrung, Spielzeit, Ruf, Fertigkeiten, Erfolge, Statistiken, Berufe.","Experience, played time, reputation, skills, achievements, statistics, professions.")
C("character.pet","character","Begleiter","Pets","Eigenes Kampfbegleiter-Tier und Stall.","Own combat pet and stable.")
C("quests","all","Quests und NPC-Gespräche","Quests and NPC dialogs","Questverlauf, Questtexte, Gespräche und Lehrerangebote.","Quest progress, quest texts, dialogs and trainer offers.")
C("world","all","Bewegung und Welt","Movement and world","Positionsverlauf, Gebiete, Reisen, Karteninhalte und Zeit.","Position history, zones, travel, map content and time.")
C("world.movement","world","Positionsverlauf","Position history","Bewegungsproben und Bewegungswechsel des eigenen Charakters.","Movement samples and movement changes of the own character.")
C("world.zones","world","Gebiete und Instanzen","Zones and instances","Gebietswechsel, Ladebildschirme, Instanzsperren, erkundete Gebiete.","Zone changes, loading screens, instance lockouts, explored areas.")
C("world.travel","world","Reisen","Travel","Flugpunkte und Ruhestein.","Flight points and hearthstone.")
C("world.map","world","Karteninhalte","Map content","Kartenpunkte, Vignetten und seltene Gegner.","Map points, vignettes and rare enemies.")
C("world.time","world","Zeit und Ereignisse","Time and events","Spielzeit, Feiertage und Zeitanker.","Game time, holidays and time anchors.")
C("social","all","Andere Spieler","Other players","Gruppe, Gilde, Freunde und gesehene Spieler (nur lokal, Export optional pseudonymisiert).","Group, guild, friends and seen players (local only, export optionally pseudonymized).")
C("social.group","social","Gruppe und Schlachtzug","Group and raid","Gruppenmitglieder, Bereitschaftschecks, Gruppensuche.","Group members, ready checks, group finder.")
C("social.guild","social","Gilde","Guild","Eigene Gilde und Gildenliste (ohne Notizen und Gildennachricht).","Own guild and guild roster (no notes or guild message).")
C("social.friends","social","Freunde und Ignorierliste","Friends and ignore list","Charakter-Freundesliste mit eigener Notiz, Ignorierliste (kein Battle.net).","Character friend list with own note, ignore list (no Battle.net).")
C("social.seen","social","Gesehene Spieler","Seen players","Namen aus Systemmeldungen, /wer, Inspektion und Herstellungsmeldungen.","Names from system messages, /who, inspection and crafting messages.")
C("social.chat","social","Chat","Chat","Alle sichtbaren Chatkanäle, Flüstern und Emotes (nur lokal; Battle.net ausgenommen).","All visible chat channels, whispers and emotes (local only; Battle.net excluded).")
C("notices","all","Spielmeldungen","Game messages","Systemmeldungen und NPC-Sprache (kein Spielerchat).","System messages and NPC speech (no player chat).")
C("addons","all","Andere Add-ons","Other add-ons","Was installierte Add-ons wie Questie oder Details! bereitstellen.","What installed add-ons such as Questie or Details! provide.")
C("system","all","Technik","Technical","Diagnose, Einstellungen des Spiels und nötige Rahmendaten. Dazu ältere Rohdaten aus Versionen bis 0.2.72; neue stehen bei ihrem Thema.","Diagnostics, game settings and required frame data. Also older raw data from versions up to 0.2.72; new raw data is stored with its topic.")
C("system.core","system","Sitzungen und Integrität","Sessions and integrity","Technisch notwendige Rahmendaten; nicht abschaltbar.","Technically required frame data; cannot be switched off.")
C("system.diagnostics","system","Diagnose und Spielprogramm","Diagnostics and game client","Leistungsmessung, Schnittstellenprüfung, Einstellungen des Spiels und ältere Rohdaten ohne Thema.","Performance measurement, interface checks, game settings and older raw data without a topic.")

-- Types -----------------------------------------------------------------------------------------
-- economy
T("economy.baseline","economy.money",1,"","Goldstand","Money baseline","Goldbestand beim Betreten der Welt als Ausgangswert.","Money balance on entering the world as starting value.","gold geld kupfer bestand kontostand money balance copper")
T("economy.delta","economy.money",1,"","Goldänderung","Money change","Jede Änderung des Goldbestands mit Vorher-, Nachherwert und auslösendem Ereignis.","Every money change with before, after and trigger.","gold geld kupfer einnahmen ausgaben gewinn verlust money income expense profit loss")
T("economy.gap","economy.money",1,"","Lücke im Goldverlauf","Money history gap","Zeitraum, in dem eine Goldänderung nicht beobachtet werden konnte.","Period in which a money change could not be observed.","gold geld lücke fehlend money gap missing")
T("economy.interaction","economy.windows",1,"","Fenster geöffnet","Window opened","Händler-, Bank-, Post-, Auktions-, Handels-, Lehrer- oder Flugfenster mit Ort.","Merchant, bank, mail, auction, trade, trainer or flight window with location.","händler bank post auktion lehrer flugmeister fenster vendor merchant window trainer taxi")
T("economy.receipt","economy.windows",1,"","Kauf, Verkauf, Dienstleistung","Purchase, sale, service","Beleg einer Transaktion: Kauf, Verkauf, Rückkauf, Reparatur, Flug, Training, Questgold.","Receipt of a transaction: buy, sell, buyback, repair, flight, training, quest money.","kauf verkauf reparatur reparaturkosten reisekosten flug training preis kosten buy sell repair cost flight fee")
T("economy.item","economy.windows",2,"","Item einer Transaktion","Transaction item","Ein Item in einem Händler-, Post- oder Handelsvorgang.","An item in a merchant, mail or trade operation.","item ware gegenstand transaktion goods")
T("economy.stock","economy.windows",2,"","Bestandsänderung im Fenster","Stock change in window","Mengenänderung eines Items während ein Fenster offen war.","Quantity change of an item while a window was open.","bestand menge taschen stock quantity")
T("economy.stockcheck","economy.windows",3,"","Bestandsprüfung","Stock check","Technische Prüfung der Taschen beim Öffnen und Schließen eines Fensters.","Technical bag check when a window opens and closes.","bestand prüfung stock check")
T("merchant.offer","economy.windows",2,"","Händlerangebot","Merchant offer","Angebot eines Händlers mit Preisen, Stapelgrößen und Verfügbarkeit.","A merchant's offer with prices, stack sizes and availability.","händler angebot preis sortiment vendor offer price")
T("economy.auction","economy.auction",1,"","Eigene Auktion und Gebot","Own auction and bid","Eigene Auktionen, Einstellungen, Gebote, Käufe und Preisangebote mit Kaution.","Own auctions, postings, bids, purchases and price quotes with deposit.","auktion auktionshaus ah gebot sofortkauf kaution gebühr gebühren auction bid buyout deposit fee")
T("auction.seen","economy.auction",3,"P","Gesehene Auktionsseite","Seen auction page","Vom Spieler selbst geöffnete Auktionsseite mit Preisen und Verkäufern.","Auction page the player opened, with prices and sellers.","auktion preise markt angebot verkäufer auction market prices seller")
T("economy.mailorigin","economy.mail",1,"","Herkunft der Post","Origin of mail","Ob Post mit Gold vom Spiel oder von einem Spieler kam und was das Auktionshaus meldet. Betreffzeilen von Spielern werden nie gelesen.","Whether mail with money came from the game or a player, and what the auction house reports. Subjects written by players are never read.","post herkunft auktion überboten verkauft mail origin outbid sold")
T("economy.invoice","economy.auction",1,"","Auktionsrechnung","Auction invoice","Rechnung aus der Post: Gebot, Sofortkauf, Kaution, Provision.","Invoice from mail: bid, buyout, deposit, commission.","rechnung auktion verkauft gekauft provision gebühr invoice sold bought commission fee")
T("economy.mail","economy.mail",1,"","Post","Mail","Eigene Post mit Gold, Anhängen, Nachnahme und Porto; kein Nachrichtentext.","Own mail with money, attachments, COD and postage; no message text.","post brief anhang porto nachnahme mail attachment postage cod")
T("economy.trade","economy.trade",1,"P","Handel","Trade","Handelsfenster mit einem anderen Spieler: Angebote, Gold, Bestätigungen.","Trade window with another player: offers, money, confirmations.","handel tausch spieler trade exchange")
T("price.external","economy.prices",2,"","Preis aus Preis-Add-on","Price from price add-on","Marktpreis aus Auctionator oder TSM mit Alter des Scans in Tagen.","Market price from Auctionator or TSM with scan age in days.","preis marktwert wert auctionator tsm scan price market value")
-- items
T("item.sample","items.inventory",2,"H","Taschen- und Bankstand","Bag and bank snapshot","Inhalt eines Behälters (Slots, Varianten, Mengen).","Contents of a container (slots, variants, counts).","taschen bank inventar bestand bags inventory")
T("item.batch","items.inventory",2,"","Taschenänderung","Bag change","Zusammengehörige Behälterstände nach einer Änderung mit Auslöser.","Related container snapshots after a change, with trigger.","taschen änderung bags change")
T("item.coverage","items.inventory",3,"","Erfassungslücke Taschen","Bag coverage gap","Behälter, die gerade nicht lesbar waren (z. B. Bank geschlossen).","Containers that could not be read (e.g. bank closed).","lücke bank taschen coverage gap")
T("item.variant","items.inventory",2,"","Itemvariante","Item variant","Genaue Itemvariante mit Verzauberung und Suffix.","Exact item variant with enchant and suffix.","item variante verzauberung enchant suffix")
T("item.detail","items.inventory",2,"","Itemdaten","Item data","Name, Qualität, Stufe, Klasse, Händlerpreis und Werte eines Items.","Name, quality, level, class, vendor price and stats of an item.","item name qualität stufe händlerpreis wert sell price quality")
T("item.wealth","items.inventory",2,"","Vermögensstatistik","Wealth statistic","Statistikwerte des Clients zu Gold und Gegenständen.","Client statistics on money and items.","vermögen gold statistik wealth")
T("item.ammo","items.inventory",2,"","Munition","Ammunition","Munitionsslot und Menge.","Ammunition slot and quantity.","munition pfeile kugeln ammo arrows bullets verbrauch")
T("item.bagspace","items.inventory",1,"","Taschenplatz","Bag space","Freie und gesamte Taschenplätze, normale Taschen und Spezialtaschen getrennt.","Free and total bag slots, general and special bags apart.","taschen frei platz slots bag space free")
T("item.action","items.actions",1,"","Itemaktion","Item action","Benutzen, Herstellen, Zerstören, Entzaubern, Plündern und weitere eigene Itemaktionen.","Use, craft, destroy, disenchant, loot and other own item actions.","benutzen herstellen beruf verbrauch zerstören use craft consume destroy")
T("item.reagent","items.actions",2,"","Herstellungsreagenz","Crafting reagent","Reagenzien einer Herstellung.","Reagents of a craft.","reagenz material herstellen reagent craft")
T("item.lootsource","items.loot",1,"","Beutequelle","Loot source","Woher ein Beuteslot stammt (Gegner, Objekt) und wie viel.","Where a loot slot came from (enemy, object) and how much.","beute quelle loot source drop kräuter kräuterkunde bergbau erz kürschnerei sammeln abbauen vorkommen herb herbalism mining ore skinning gathering node")
T("item.lootkind","items.loot",2,"","Beuteart","Loot kind","Ob ein Beutefenster vom Angeln stammt (Angaben des Spiels).","Whether a loot window comes from fishing (as the game reports it).","angeln fischen angelbeute fang fishing fish catch loot")
T("item.lootposition","items.loot",2,"","Beuteort","Loot position","Eigene Position beim Öffnen eines Beutefensters.","Own position when a loot window opened.","beute position ort farmroute loot position route kräuter kräuterkunde bergbau erz kürschnerei sammeln abbauen vorkommen herb herbalism mining ore skinning gathering node")
T("loot.roll","items.loot",1,"","Würfelangebot","Loot roll","Gegenstand, um den gewürfelt wird, mit Optionen.","Item offered for a roll, with options.","würfeln bedarf gier roll need greed")
T("loot.rollresult","items.loot",1,"P","Würfelergebnis","Roll result","Würfe aller Teilnehmer und Gewinner.","Rolls of all participants and the winner.","würfeln ergebnis gewinner roll result winner")
T("loot.message","items.loot",2,"P","Beutemeldung","Loot message","Systemzeile, wer welches Item erhalten oder gewürfelt hat.","System line about who received or rolled which item.","beute meldung erhalten loot message received")
T("item.appearance","items.appearance",2,"","Aussehen gesehener Items","Appearance of seen items","Ob Aussehen und Quelle eines gesehenen Items schon gesammelt sind.","Whether the appearance and source of a seen item are collected.","transmog aussehen sammlung gesammelt appearance collected")
T("transmog.slots","items.appearance",2,"","Transmog angelegt","Applied transmog","Grund- und angelegtes Aussehen je Slot.","Base and applied appearance per slot.","transmog aussehen slot")
T("collection.unlock","items.appearance",1,"","Neu gesammelt","Newly collected","Neu freigeschaltete Aussehen, Reittiere, Haustiere oder Spielzeuge.","Newly unlocked appearances, mounts, pets or toys.","sammlung reittier haustier spielzeug aussehen mount pet toy collection")
T("character.collection","items.appearance",3,"H","Sammlungsliste","Collection list","Vollständige Liste gesammelter Dinge einer Art.","Full list of collected things of a kind.","sammlung liste collection list")
T("item.tooltip","items.info",3,"T","Tooltiptext","Tooltip text","Tooltipzeilen eines Ausrüstungsteils.","Tooltip lines of a gear piece.","tooltip text")
T("item.rating","items.info",3,"","Itembewertung","Item rating","Bewertung eines Items durch ein Add-on wie Pawn.","An item's rating by an add-on such as Pawn.","bewertung pawn upgrade rating")
-- combat
T("combat.feedback","combat.encounters",2,"","Kampfrückmeldung","Combat feedback","Treffer, Heilung, Ausweichen, Parieren, Blocken und Volltreffer am eigenen Charakter und Begleiter (Betrag, soweit das Spiel ihn freigibt).","Hits, heals, dodges, parries, blocks and crits on the own character and pet (amount where the game exposes it).","treffer ausweichen parieren blocken krit dodge parry block crit")
T("combat.kill","combat.kills",1,"","Kill","Kill","Getöteter Gegner mit Quelle des Signals, Ort und Gutschrift.","Killed enemy with signal source, location and credit.","kill getötet tot gegner mob farm kill slain")
T("combat.killer","combat.kills",2,"P","Letzter Schlag","Killing blow","Wer einen Gegner getötet hat.","Who killed an enemy.","killer letzter schlag killing blow")
T("player.life","combat.kills",1,"","Eigener Tod","Own death","Tod, Geist und Wiederbelebung des eigenen Charakters mit Ort.","Death, ghost and resurrection of the own character with location.","tod gestorben wiederbelebung death died resurrect")
T("combat.unit","combat.units",2,"H","Gesehene Einheit","Seen unit","NPC oder Gegner mit Stufe, Art, Familie, Klassifikation, Leben und Ort.","NPC or enemy with level, type, family, classification, health and location.","gegner npc mob einheit stufe art enemy unit creature")
T("combat.model","combat.units",2,"","Modell einer NPC-Art","NPC model","Modelldatei-ID, mit der eine NPC-Art gezeichnet wird (gruppiert z. B. Murlocs).","Model file ID used to draw an NPC kind (groups e.g. murlocs).","modell murloc eber gruppe art model group")
T("combat.target","combat.units",2,"","Ziel","Target","Wechsel des eigenen Ziels und Fokus.","Changes of the own target and focus.","ziel fokus target focus")
T("combat.threat","combat.units",3,"","Bedrohung","Threat","Bedrohungswerte gegenüber Gegnern.","Threat values against enemies.","bedrohung aggro threat")
T("combat.player","combat.players",2,"PH","Gesehener Spieler","Seen player","Spielercharakter in der Nähe mit Klasse, Stufe, Rasse, Geschlecht, Gilde und Ort. Eine Zeile je Spieler und Sitzung.","Nearby player character with class, level, race, sex, guild and location. One row per player and session.","spieler fremde klasse gilde player class guild")
T("combat.presence","combat.players",2,"PH","Spielerbegegnung","Player sighting","Erscheinen und Verschwinden sichtbarer Spielernamensplaketten mit eigenem Standort.","Player nameplates appearing and disappearing, with your own location.","begegnung sichtbarkeit namensplakette encounter sighting nameplate")
T("combat.state","combat.encounters",1,"","Kampfbeginn und -ende","Combat start and end","Eintritt in den Kampf und Ende des Kampfes.","Entering and leaving combat.","kampf kampfzeit combat fight")
T("combat.message","combat.encounters",2,"","Kampfmeldung","Combat message","Erfahrungs- und Todesmeldungen des Kampfes.","Experience and death messages of combat.","kampf erfahrung tod meldung combat message xp")
T("encounter.state","combat.encounters",1,"","Bosskampf","Encounter","Beginn und Ende eines Bosskampfes mit Erfolg.","Start and end of a boss encounter with success.","boss bosskampf raid dungeon encounter wipe")
-- Block 30 (R4-159b): event families in the compact event format (a row with data is a block of occurrences)
T("combat.auraevent","combat.units",2,"HP","Auren-Ereignisse","Aura events","Jede Änderung von Stärkungen und Schwächungen bei dir, Gruppe, Ziel und Namensplaketten, mit allen Werten des Spiels.","Every change of buffs and debuffs on you, group, target and nameplates, with all values the game reports.","aura buff debuff stärkung schwächung unit_aura")
T("combat.vitals","combat.units",2,"H","Leben und Ressourcen","Health and resources","Änderungen von Gesundheit, Mana, Wut, Energie und Zufriedenheit des Begleiters sowie Trefferanzeigen am Porträt, je Einheit.","Changes of health, mana, rage, energy and pet happiness plus portrait hit indicators, per unit.","leben gesundheit mana wut energie power health ressourcen")
T("combat.spellevent","combat.actions",2,"H","Zauber- und Aktionsereignisse","Spell and action events","Zauberphasen aller Einheiten, nutzbare Aktionen, Reichweite und Zauber-Hervorhebungen mit allen Werten des Spiels.","Cast phases of all units, usable actions, range and spell highlights with all values the game reports.","zauber cast aktion aktionsleiste reichweite spellcast")
T("meter.event","meter",2,"","Schadensmesser-Meldungen","Damage meter notifications","Wann der eingebaute Schadensmesser einen Kampf aktualisiert, zurückgesetzt oder neu begonnen hat.","When the built-in damage meter updated, reset or started a fight.","schadensmesser aktualisiert damage meter update")
T("notice.chatevent","notices",2,"PT","Weitere Chat- und Systemmeldungen","Other chat and system messages","Meldungen im Chatfenster, die keine eigene Quelle haben: Beute, System, Ruf, Kanalbeitritte, NPC-Rufe, Pings, mit allen Werten des Spiels.","Chat window messages without a source of their own: loot, system, reputation, channel joins, NPC yells, pings, with all values the game reports.","chat meldung system beute ruf kanal npc ruf ping")
T("combat.damagemeter","meter",2,"HP","Eingebauter Schadensmesser","Built-in damage meter","Was der Schadensmesser des Spiels nach einem Kampf zeigt: je Kampf und Art (Schaden, Heilung, erlittener Schaden …) jeder Teilnehmer mit Menge, und je Teilnehmer die Zauber mit Menge, Ziel, Überschaden, vermeidbar und tödlich. Gespeichert wird jede Menge einmal, danach nur, was sich ändert; „pro Sekunde“ ergibt sich aus Menge und Dauer. Im Kampf gesperrte Zwischenstände ohne Zahlen werden nicht gespeichert.","What the game's damage meter shows after a fight: per fight and kind (damage, healing, damage taken …) every participant with amount, and per participant the spells with amount, target, overkill, avoidable and deadly. Every amount is stored once, after that only what changes; 'per second' follows from amount and duration. Locked states without numbers during combat are not stored.","schaden heilung dps hps meter schadensmesser zauber aufschlüsselung damage healing spells breakdown details recount")
T("combat.meter","meter",2,"P","Schadensmesser-Add-on","Damage meter add-on","Schaden und Heilung je Teilnehmer aus einem Schadensmesser-Add-on wie Details; nur wenn das Spiel keinen eingebauten Schadensmesser hat, sonst wäre es doppelt.","Damage and healing per participant from a damage meter add-on such as Details; only when the game has no built-in damage meter, otherwise it would be recorded twice.","schaden heilung dps meter details damage healing addon")
T("combatlog.state","combat.encounters",2,"","Kampfprotokoll an/aus","Combat logging on/off","Wann das Kampfprotokoll (/combatlog) ein- oder ausgeschaltet wurde; die Einträge selbst liest der Companion aus der Datei.","When combat logging (/combatlog) was switched on or off; the companion reads the entries themselves from the file.","kampfprotokoll combatlog log")
T("raid.marker","combat.encounters",3,"P","Zielmarkierung","Raid marker","Gesetzte Zielmarkierungen.","Set raid target markers.","markierung totenkopf marker")
T("pvp.match","combat.pvp",1,"P","Schlachtfeldergebnis","Battleground result","Sieger, Dauer und Punktetafel eines Schlachtfelds.","Winner, duration and scoreboard of a battleground.","schlachtfeld pvp punktetafel sieg battleground scoreboard win")
T("pvp.stats","combat.pvp",1,"","Ehre und Ehrensiege","Honor and honorable kills","Ehrenhafte Siege, Ehre und Rang.","Honorable kills, honor and rank.","ehre ehrensieg pvp honor rank")
T("pvp.week","combat.pvp",1,"","Ehre der Woche und Rangfortschritt","Weekly honor and rank progress","Ehrensiege und Ehre dieser und der letzten Woche, Platzierung, Rang und Fortschritt zum nächsten Rang.","Honorable kills and honor this and last week, standing, rank and progress to the next rank.","ehre woche rang fortschritt platzierung pvp honor week rank progress standing")
T("pvp.queue","combat.pvp",1,"","Schlachtfeld-Warteschlange","Battleground queue","Anmeldung, Einladung, Betreten und Verlassen von Schlachtfeldern mit Wartezeit und Schätzung.","Queueing, invitation, entering and leaving battlegrounds with waiting time and estimate.","warteschlange schlachtfeld anmeldung wartezeit pvp queue battleground wait")
T("pvp.objective","combat.pvp",2,"","Schlachtfeldziele","Battleground objectives","Angezeigte Zwischenstände oben am Bildschirm: Flaggen, Basen, Ressourcen, Türme, bei jeder Änderung.","Objective states shown at the top of the screen: flags, bases, resources, towers, on every change.","schlachtfeld ziel flagge basis ressourcen turm punktestand pvp objective flag base resources tower score")
T("duel.state","combat.pvp",2,"P","Duell","Duel","Duellanfragen und -ergebnisse.","Duel requests and results.","duell duel")
-- character
T("character.equipment","character.gear",1,"","Ausrüstung","Equipment","Angelegte Ausrüstung je Slot bei jeder Änderung.","Equipped gear per slot on every change.","ausrüstung gear equipment slot")
T("character.itemlevels","character.gear",1,"","Gegenstandsstufe","Item level","Gegenstandsstufe je Slot und Durchschnitt laut Client.","Item level per slot and average as reported by the client.","gegenstandsstufe itemlevel ilvl ausrüstung gear")
T("character.equipset","character.gear",2,"","Ausrüstungsset","Equipment set","Gespeicherte Ausrüstungssets.","Saved equipment sets.","set ausrüstung equipment set")
T("character.talents","character.build",1,"","Talente","Talents","Talentränge und unverteilte Punkte.","Talent ranks and unspent points.","talente skillung talents")
T("character.traits","character.build",2,"","Talentkonfiguration","Talent configuration","Knoten, Einträge und Ränge der Talentkonfiguration.","Nodes, entries and ranks of the talent configuration.","talente konfiguration traits")
T("character.spells","character.build",2,"","Zauberbuch","Spellbook","Bekannte Zauber.","Known spells.","zauber fähigkeiten spells")
T("character.actions","character.build",3,"","Aktionsleisten","Action bars","Belegung der Aktionsleisten.","Action bar layout.","aktionsleiste leiste action bar")
T("character.macros","character.build",3,"","Makros","Macros","Eigene Makros mit Name, Symbol und Text.","Own macros with name, icon and text.","makro macro")
T("character.bindings","character.build",3,"","Tastenbelegung","Key bindings","Belegte Tasten.","Bound keys.","tasten belegung keybind")
T("character.stats","character.build",2,"","Charakterwerte","Character stats","Werte wie Stärke, Rüstung, Krit, Resistenzen.","Stats such as strength, armor, crit, resistances.","werte stats attribute")
T("player.cast","character.state",2,"H","Eigener Zauber","Own cast","Phasen eigener Zauber (Beginn, Erfolg, Abbruch).","Phases of own casts (start, success, interrupt).","zauber wirken cast spell")
T("player.casttarget","character.state",3,"P","Zauberziel","Cast target","Ziel eines eigenen Zaubers.","Target of an own cast.","zauber ziel cast target")
T("player.aura","character.state",2,"H","Aura","Aura","Eigene Stärkungs- und Schwächungszauber mit Dauer.","Own buffs and debuffs with duration.","buff debuff aura stärkung")
T("cooldown.start","character.state",2,"","Abklingzeit","Cooldown","Beginn einer längeren Abklingzeit eines Zaubers oder Items, auch wenn sie später verkürzt, verlängert oder zurückgesetzt wird (Dauer 0). Daraus ergibt sich die Restzeit zu jedem Zeitpunkt.","Start of a longer spell or item cooldown, also when it is later shortened, extended or reset (duration 0). The remaining time at any moment follows from it.","abklingzeit cooldown cd")
T("player.status","character.state",2,"","Spielerstatus","Player status","AFK, Nicht stören, PvP, Erholung, Kampf, Reittier.","AFK, do not disturb, PvP, resting, combat, mounted.","afk status erholung pvp resting")
T("player.timer","character.state",3,"","Leiste und Timer","Bar and timer","Atem, Erschöpfung und andere Leisten.","Breath, fatigue and other bars.","atem timer leiste breath")
T("player.control","character.state",2,"","Kontrollverlust","Loss of control","Beginn und Ende von Zeiten ohne Steuerung (Furcht, Flug, Zwischensequenz).","Start and end of periods without control (fear, flight, cinematic).","kontrolle furcht fear control flug")
T("player.message","character.state",3,"","Fehler- und Hinweismeldung","Error and info message","Meldungen der Spieloberfläche wie „Nicht genug Mana“.","UI messages such as “Not enough mana”.","fehler meldung hinweis error message")
T("player.xp","character.progress",1,"","Erfahrung","Experience","Erfahrung, Stufe und Erholungsbonus.","Experience, level and rested bonus.","erfahrung xp stufe level erholt rested")
T("player.played","character.progress",1,"","Gespielte Zeit","Played time","Gesamte gespielte Zeit und Zeit auf dieser Stufe.","Total played time and time on this level.","spielzeit played zeit time")
T("player.title","character.progress",2,"","Titel","Title","Gewählter Titel.","Selected title.","titel title")
T("progress.list","character.progress",2,"","Ruf und Fertigkeiten","Reputation and skills","Ruf, Fertigkeiten, Währungen als vollständige Liste.","Reputation, skills, currencies as full list.","ruf fertigkeit währung reputation skill currency beruf profession kräuterkunde bergbau kürschnerei herbalism mining skinning")
T("progress.change","character.progress",1,"","Ruf- und Fertigkeitsänderung","Reputation and skill change","Änderung eines Ruf-, Fertigkeits- oder Währungswerts.","Change of a reputation, skill or currency value.","ruf fertigkeit währung änderung reputation skill currency beruf profession kräuterkunde bergbau kürschnerei herbalism mining skinning")
T("achievement.earned","character.progress",1,"","Erfolg erhalten","Achievement earned","Neu erhaltener Erfolg mit Punkten.","Newly earned achievement with points.","erfolg achievement")
T("achievement.summary","character.progress",2,"","Erfolgspunkte","Achievement points","Punkte und Anzahl abgeschlossener Erfolge.","Points and number of completed achievements.","erfolg punkte achievement points")
T("achievement.list","character.progress",3,"H","Erfolgsliste","Achievement list","Vollständige Erfolgsliste.","Full achievement list.","erfolg liste achievement list")
T("achievement.criteria","character.progress",3,"","Erfolgskriterien","Achievement criteria","Kriterien eines Erfolgs mit Fortschritt.","Criteria of an achievement with progress.","erfolg kriterien criteria")
T("statistic.list","character.progress",3,"H","Statistiken","Statistics","Statistikwerte des Clients.","Client statistics.","statistik statistics")
T("profession.recipes","character.progress",2,"","Berufsrezepte","Profession recipes","Bekannte Rezepte und Fertigkeit eines Berufs.","Known recipes and skill of a profession.","beruf rezept herstellen profession recipe")
T("pet.state","character.pet",2,"","Begleiter","Pet","Eigenes Kampfbegleiter-Tier mit Stufe und Zufriedenheit.","Own combat pet with level and happiness.","begleiter tier pet jäger hunter")
T("pet.stable","character.pet",3,"","Stall","Stable","Tiere im Stall.","Pets in the stable.","stall tiere stable")
-- quests
T("quest.state","quests",1,"","Questverlauf","Quest progress","Annehmen, abschließen, abgeben und abbrechen von Quests mit Belohnung.","Accept, complete, turn in and abandon quests with reward.","quest aufgabe belohnung reward")
T("quest.removal","quests",1,"","Quest aus Log entfernt","Quest removed from log","Quest-ID und Spielerposition beim Entfernen, auch bei Abgabe.","Quest ID and player position when the quest leaves the log, including turn-in.","quest abbruch aufgegeben verlassen ort abandon removed")
T("quest.objective","quests",2,"","Questziel","Quest objective","Fortschritt der Questziele.","Progress of quest objectives.","quest ziel objective")
T("quest.text","quests",2,"T","Questtext","Quest text","Questtexte je Stufe (Beschreibung, Fortschritt, Abschluss, Questlog).","Quest texts per stage (description, progress, completion, quest log).","quest text beschreibung description")
T("quest.meta","quests",3,"","Questdaten aus Add-on","Quest data from add-on","Stufe, Gebiet und Startpunkte einer Quest aus Questie.","Level, zone and start points of a quest from Questie.","quest questie daten")
T("npc.gossip","quests",3,"T","NPC-Gespräch","NPC dialog","Gesprächstext und Optionen eines NPC.","Dialog text and options of an NPC.","gespräch npc dialog gossip")
T("trainer.offer","quests",3,"","Lehrerangebot","Trainer offer","Angebot eines Lehrers mit Kosten und Stufen.","A trainer's offer with costs and levels.","lehrer training kosten trainer")
-- world
T("movement.block","world.movement",2,"H","Bewegungsproben","Movement samples","Kodierte Positionsproben (Karte, Welt, Richtung, Tempo, Zustand, Leben, Gleitstatus wenn verfügbar).","Encoded position samples (map, world, facing, speed, state, health, gliding if available).","position bewegung route laufen weg movement position route path")
T("movement.edge","world.movement",2,"","Bewegungswechsel","Movement change","Losgehen, Anhalten, Springen, Reittier und andere Wechsel auf die Millisekunde.","Start, stop, jump, mount and other changes to the millisecond.","bewegung springen anhalten movement jump stop")
T("movement.flutter","world.movement",2,"","Bewegungsflattern","Movement flutter","Vom Client sehr schnell abwechselnd gemeldetes Anhalten und Losgehen, zusammengefasst mit Anzahl und Zeitraum.","Stop and start reported by the client in rapid alternation, folded into count and time span.","bewegung flattern movement flutter")
T("world.zone","world.zones",1,"","Gebietswechsel","Zone change","Karte, Gebiet, Untergebiet und Instanz bei jedem Wechsel.","Map, zone, subzone and instance on every change.","gebiet zone instanz dungeon raid area")
T("world.loading","world.zones",2,"","Ladebildschirm","Loading screen","Beginn und Ende von Ladebildschirmen.","Start and end of loading screens.","ladebildschirm laden loading")
T("instance.lockouts","world.zones",2,"","Instanzsperren","Instance lockouts","Gesperrte Instanzen mit Fortschritt und Zurücksetzung.","Locked instances with progress and reset.","sperre id raid dungeon lockout")
T("world.explored","world.zones",2,"","Erkundete Gebiete","Explored areas","Aufgedeckte Bereiche einer Karte.","Revealed areas of a map.","erkundung karte exploration")
T("travel.taxinodes","world.travel",2,"","Flugpunkte","Flight points","Flugpunkte auf der Flugkarte.","Flight points on the flight map.","flug flugpunkt reisen taxi flight")
T("player.bind","world.travel",2,"","Ruhestein","Hearthstone","Gebundener Ort des Ruhesteins.","Bound location of the hearthstone.","ruhestein gasthaus hearthstone inn")
T("world.poi","world.map",3,"","Kartenpunkte","Map points","Interessante Punkte einer Karte.","Points of interest on a map.","karte punkt poi map")
T("world.vignette","world.map",2,"","Vignette","Vignette","Vignetten auf der Minikarte (Schätze, seltene Gegner).","Minimap vignettes (treasures, rare enemies).","schatz selten vignette rare treasure")
T("rare.seen","world.map",1,"","Seltener Gegner gesehen","Rare seen","Gesichteter seltener Gegner mit Ort.","Spotted rare enemy with location.","selten rare elite gesehen")
T("world.clock","world.time",3,"","Spieluhr","Game clock","Uhrzeit des Servers.","Server time of day.","uhrzeit zeit clock")
T("world.holiday","world.time",2,"","Feiertag","Holiday","Aktive Feiertage und Ereignisse.","Active holidays and events.","feiertag ereignis holiday event")
T("time.anchor","world.time",1,"E","Zeitanker","Time anchor","Bezug zwischen Unix-Zeit und Client-Uhr für millisekundengenaue Zeiten.","Reference between Unix time and client clock for millisecond times.","zeit anker millisekunden time anchor")
-- social
T("group.member","social.group",1,"P","Gruppenmitglied","Group member","Mitglieder der Gruppe mit Klasse, Stufe und Rolle.","Group members with class, level and role.","gruppe mitglied party member")
T("group.look","social.group",1,"P","Aussehen von Mitspielern","Look of group members","Volk und Geschlecht eines Gruppenmitglieds (für 3D-Ansichten der Ausrüstung).","Race and sex of a group member (for 3D views of the gear).","gruppe volk geschlecht aussehen race sex look")
T("group.roster","social.group",2,"","Gruppenzusammensetzung","Group composition","Größe und Zusammensetzung der Gruppe ohne Namen.","Size and composition of the group without names.","gruppe zusammensetzung group roster")
T("group.readycheck","social.group",3,"P","Bereitschaftscheck","Ready check","Bereitschaftschecks und Antworten.","Ready checks and responses.","bereit check ready")
T("group.listing","social.group",3,"PH","Gruppensuche","Group finder","Einträge der Gruppensuche (ohne Kommentare).","Group finder entries (no comments).","gruppensuche lfg suche group finder")
T("guild.self","social.guild",1,"","Eigene Gilde","Own guild","Eigene Gilde und eigener Rang.","Own guild and rank.","gilde rang guild rank")
T("guild.member","social.guild",3,"P","Gildenliste","Guild roster","Änderungen der Gildenliste.","Changes of the guild roster.","gilde mitglied guild member")
T("friend.member","social.friends",3,"P","Freundesliste","Friend list","Änderungen der Charakter-Freundesliste mit eigener Notiz.","Changes of the character friend list with own note.","freunde freund friends")
T("ignore.list","social.friends",3,"P","Ignorierliste","Ignore list","Eigene Ignorierliste.","Own ignore list.","ignorieren ignore")
T("identity.observed","social.seen",3,"P","Beobachtete Identität","Observed identity","Andere eigene oder fremde Identitäten, die der Client gemeldet hat.","Other own or foreign identities reported by the client.","identität spieler identity")
T("who.result","social.seen",3,"P","/wer-Ergebnis","/who result","Ergebnis einer eigenen /wer-Suche.","Result of an own /who search.","wer suche who")
T("inspect.gear","social.seen",3,"P","Inspizierte Ausrüstung","Inspected gear","Ausrüstung inspizierter Spieler; Gruppenmitglieder und angewählte Spieler inspiziert OmniView selbst (außerhalb des Kampfes).","Gear of inspected players; OmniView inspects group members and targeted players itself (out of combat).","inspizieren ausrüstung inspect gear")
T("inspect.look","social.seen",3,"P","Aussehen inspizierter Spieler","Look of inspected players","Volk, Geschlecht und sichtbares Aussehen je Platz, für die 3D-Figur.","Race, sex and visible appearance per slot, for the 3D figure.","inspizieren aussehen transmog volk look appearance")
T("craft.others","social.seen",3,"PH","Herstellung anderer","Crafting of others","Systemzeilen über Hergestelltes anderer Spieler, je höchstens 5 Minuten in einem Datensatz: jeder Name und jeder Gegenstand einmal, jede Zeile mit genauer Zeit.","System lines about what other players crafted, up to 5 minutes per data set: every name and every item once, every line with its exact time.","herstellung hergestellt andere spieler craft crafted others")
T("craft.seen","social.seen",3,"PH","Herstellungsmeldung","Crafting message","Systemzeile, wer etwas hergestellt hat (auch man selbst).","System line about who crafted something (including oneself).","herstellen beruf meldung craft")
-- notices, add-ons
T("game.notice","notices",2,"TH","Spielmeldung","Game message","Systemmeldungen und NPC-Sprache; kein Spielerchat.","System messages and NPC speech; no player chat.","system meldung npc nachricht message notice")
T("addon.integration","addons",3,"","Installiertes Add-on","Installed add-on","Ob bekannte Add-ons geladen sind und welche Version.","Whether known add-ons are loaded and which version.","addon add-on version")
T("integration.status","addons",3,"","Add-on-Anbindung","Add-on connection","Zustand einer Anbindung an ein anderes Add-on.","State of a connection to another add-on.","addon anbindung integration")
-- system
T("session.started","system.core",1,"E","Sitzungsbeginn","Session start","Beginn einer Sitzung mit Client-, Add-on-Version und Sprache.","Session start with client and add-on version and locale.","sitzung session start version")
T("session.ended","system.core",1,"E","Sitzungsende","Session end","Ende einer Sitzung mit Grund.","Session end with reason.","sitzung ende session end logout")
T("identity.actor","system.core",1,"E","Eigener Charakter","Own character","Eigener Charakter mit GUID, Realm und Fraktion.","Own character with GUID, realm and faction.","charakter identität character identity")
T("coverage.gap","system.core",1,"E","Aufzeichnungslücke","Recording gap","Zeitraum ohne Aufzeichnung (z. B. Absturz) mit Grund.","Period without recording (e.g. crash) with reason.","lücke absturz gap crash")
T("journal.recording","system.core",1,"E","Aufzeichnungseinstellung","Recording setting","Welche Datensatztypen ab wann abgeschaltet waren (bei jeder Änderung und jedem Sitzungsbeginn).","Which data set types were switched off from when (on every change and session start).","aufzeichnung einstellung filter abgeschaltet recording setting filter")
T("journal.offload","system.core",1,"E","Entlastung","Offload","Archivierte und aus der Speicherdatei entfernte Abschnitte.","Archived sections removed from the save file.","archiv entlastung speicher archive offload storage")
T("journal.removed","system.core",1,"E","Gelöschte alte Daten","Removed old data","Ohne Companion auf eigenen Wunsch endgültig gelöschte älteste Abschnitte.","Oldest sections removed for good at the player's choice, without Companion.","löschen gelöscht älteste speicher platz removed delete oldest storage")
T("row.same","system.core",1,"E","Unveränderte Liste","Unchanged list","Verweis auf eine frühere, wortgleiche Liste (Einstellungen, Erfolge, Ausrüstung und ähnliche). Anzeigen und Exporte zeigen dafür die vollständige Liste.","Reference to an earlier list with exactly the same content (settings, achievements, equipment and similar). Displays and exports show the full list for it.","unverändert gleich verweis wiederholung same unchanged reference")
T("economy.diagnostic","system.diagnostics",3,"","Diagnose Wirtschaft","Economy diagnostic","Technische Hinweise der Wirtschaftserfassung.","Technical notes of the economy capture.","diagnose fehler diagnostic")
T("economy.performance","system.diagnostics",3,"","Leistung Wirtschaft","Economy performance","Laufzeit der Wirtschaftserfassung.","Runtime of the economy capture.","leistung laufzeit performance")
T("item.scanperf","system.diagnostics",3,"","Leistung Taschenscan","Bag scan performance","Laufzeit der Taschenscans.","Runtime of bag scans.","leistung taschen performance")
T("diag.frame","system.diagnostics",3,"","Laufzeitdiagnose","Runtime diagnostics","Bildrate, Latenz, Speicher und Laufzeit je Minute.","Frame rate, latency, memory and runtime per minute.","fps latenz speicher ram performance")
T("diag.api","system.diagnostics",3,"","Schnittstellenprüfung","Interface check","Welche Client-Funktionen vorhanden sind.","Which client functions exist.","api schnittstelle diagnose")
T("diag.events","system.diagnostics",3,"","Ereigniszählung","Event counts","Wie oft Client-Ereignisse eintrafen.","How often client events arrived.","ereignisse events diagnose")
T("diag.eventshape","system.diagnostics",3,"","Ereignisform","Event shape","Datentypen der Ereignisargumente.","Data types of event arguments.","ereignis diagnose")
T("diag.probe","system.diagnostics",3,"","Diagnoseprobe","Diagnostic probe","Einmalige technische Probe.","One-off technical probe.","probe diagnose")
T("chat.message","social.chat",2,"PH","Chatnachricht","Chat message","Nachricht eines sichtbaren Chatkanals mit Kanal, Absender, Empfänger und Sprache.","Message of a visible chat channel with channel, sender, recipient and language.","chat nachricht flüstern sagen gilde gruppe handel whisper say guild party trade")
T("player.form","character.state",2,"","Gestalt und Haltung","Form and stance","Druidenform, Kriegerhaltung, Verstohlenheit und ähnliche Gestalten.","Druid form, warrior stance, stealth and similar forms.","gestalt haltung form stance druide krieger")
T("social.request","social.seen",2,"P","Angebot eines Spielers","Offer from a player","Einladung in Gruppe oder Gilde, Handelsanfrage, Wiederbelebung, Beschwörung.","Group or guild invite, trade request, resurrection, summon.","einladung handel wiederbelebung beschwörung invite trade resurrect summon")
T("mail.pending","economy.mail",2,"P","Neue Post","New mail","Hinweis auf neue Post mit den letzten Absendern.","Notice of new mail with the latest senders.","post neu mail absender")
T("minimap.tracking","world.map",2,"","Minimap-Verfolgung","Minimap tracking","Aktive Verfolgung (Kräuter, Erze, Wild …).","Active tracking (herbs, minerals, beasts …).","verfolgung kräuter erze tracking")
T("item.weaponenchant","character.gear",2,"","Waffenverzauberung auf Zeit","Temporary weapon enchant","Gifte, Öle und Wetzsteine auf den Waffen mit Dauer und Ladungen.","Poisons, oils and stones on the weapons with duration and charges.","gift öl wetzstein poison oil enchant")
T("guild.motd","social.guild",2,"","Gildennachricht","Guild message","Nachricht des Tages der Gilde.","Guild message of the day.","gilde nachricht motd")
T("guild.event","social.guild",2,"P","Gildenprotokoll","Guild log","Beitritte, Austritte, Beförderungen und Degradierungen aus dem Gildenprotokoll.","Joins, leaves, promotions and demotions from the guild log.","gilde protokoll beitritt beförderung guild log")
T("player.attack","character.state",2,"","Automatischer Angriff","Auto attack","Beginn und Ende von Nahkampf-Angriff und Dauerschuss.","Start and end of auto attack and auto shot.","angriff autoattack schuss")
T("client.moment","system.diagnostics",2,"","Bildschirmfoto und Zwischensequenz","Screenshot and cinematic","Bildschirmfotos, Zwischensequenzen und Filme.","Screenshots, cinematics and movies.","screenshot bildschirmfoto film zwischensequenz")
T("world.itemtext","quests",2,"T","Gelesener Text","Read text","Bücher, Briefe und Tafeln, die gelesen wurden.","Books, letters and plaques that were read.","buch brief tafel text lesen book")
T("hardcore.death","social.seen",2,"P","Hardcore-Tod","Hardcore death","Todesmeldungen von Hardcore-Charakteren.","Death notices of hardcore characters.","hardcore tod death")
T("group.lootrules","social.group",2,"","Beuteregeln","Loot rules","Plündermethode, Plündermeister und Seltenheitsschwelle der Gruppe.","Loot method, master looter and quality threshold of the group.","beute regeln plündern loot method")
T("spell.learned","character.build",2,"","Neu gelernter Zauber","Learned spell","Zauber, die neu ins Zauberbuch kamen.","Spells newly added to the spellbook.","zauber gelernt spell learned")
T("player.cc","character.state",2,"","Kontrollverlust mit Art","Loss of control by type","Betäubung, Furcht und ähnliche Effekte mit Dauer.","Stun, fear and similar effects with duration.","betäubung furcht kontrollverlust stun fear")
T("client.capabilities","system.diagnostics",3,"","Fähigkeiten des Clients","Client capabilities","Welche dokumentierten Ereignisse und Schnittstellen dieser Client hat (einmal je Version).","Which documented events and interfaces this client has (once per version).","client fähigkeiten ereignisse api capabilities")
-- R4-171 step 32.3: the game's events, each under its topic (Journal/EventTopics.lua); aura, resource, spell, meter and
-- chat events have their own sources since 0.2.66 (above)
for _,q in ipairs({
    {"fight","combat.encounters","HP","Kampf","combat","Kampfbeginn und -ende, Nahkampfschläge, Bedrohung, Bosskämpfe und Tode","start and end of combat, melee swings, threat, encounters and deaths","kampf bedrohung boss tod combat threat encounter death"},
    {"unit","combat.units","HP","Einheiten","units","Ziel, Namensplaketten, Aussehen, Zustand und Reichweite von Einheiten","target, nameplates, looks, state and range of units","einheit ziel namensplakette unit target nameplate"},
    {"pet","character.pet","H","Begleiter","pets","Kampfbegleiter, Haustiere, Reittierliste und Stall","combat pet, companions and stable","begleiter haustier stall pet companion stable"},
    {"character","character.build","H","Charakterwerte","character values","Werte, Gestalten, Talente, Leben und Tod, Kontrolle und Fahrzeuge","values, forms, talents, life and death, control and vehicles","wert gestalt talent tod stats form talent death"},
    {"movement","world.movement","H","Drehen und Umsehen","turning and looking","Beginn und Ende von Drehen, Umsehen und Folgen","start and end of turning, looking and following","drehen umsehen folgen turn look follow"},
    {"item","items.inventory","H","Gegenstände","items","Taschen, Ausrüstung, Haltbarkeit, Beute und geladene Gegenstandsdaten","bags, gear, durability, loot and loaded item data","gegenstand tasche haltbarkeit beute item bag durability loot"},
    {"look","items.appearance","H","Aussehen und Sammlungen","appearance and collections","Transmogrifikation, Reittiere, Spielzeuge und Friseur","transmog, mounts, toys and barber","aussehen transmog reittier spielzeug mount toy barber"},
    {"trade","economy.windows","HP","Händler, Post und Bank","merchants, mail and bank","Öffnen, Schließen und Änderungen von Händler, Auktionshaus, Post, Handel, Lehrer und Bank","opening, closing and changes of merchant, auction house, mail, trade, trainer and bank","händler auktion post bank merchant auction mail bank"},
    {"quest","quests","H","Quests und Gespräche","quests and dialogs","Questlog, Questfenster, Gespräche und lesbare Gegenstände","quest log, quest windows, dialogs and readable items","quest aufgabe gespräch dialog gossip"},
    {"progress","character.progress","H","Fortschritt","progress","Erfolge, Ruf, Berufe, Währungen, Erfahrung und Stufe","achievements, reputation, professions, currencies, experience and level","erfolg ruf beruf währung erfahrung achievement reputation profession"},
    {"map","world.map","H","Karte und Orte","map and places","Gebiete, Ladebildschirme, Flugpunkte, Instanzen, Wetter und Kalender","zones, loading screens, flight points, instances, weather and calendar","karte gebiet ladebildschirm wetter map zone weather"},
    {"pvp","combat.pvp","HP","PvP","PvP","Schlachtfelder, Arena, Duelle, Ehre und Punktetafel","battlegrounds, arena, duels, honor and scoreboard","pvp schlachtfeld arena duell battleground duel"},
    {"group","social.group","HP","Gruppe, Gilde und Kanäle","group, guild and channels","Gruppe, Schlachtzug, Gruppensuche, Gilde, Freunde und Chatkanäle","party, raid, group finder, guild, friends and chat channels","gruppe schlachtzug gilde kanal party raid guild channel"},
    {"input","character.build","HP","Maus, Tasten und Tooltips","mouse, keys and tooltips","Mausklicks, Umschalttasten, Mauszeiger, Tooltips und das Ziel zum Ansprechen","mouse clicks, modifier keys, cursor, tooltips and the interact target","maus taste tooltip klick mouse key click"},
    {"addon","addons","HPT","Add-ons","add-ons","Geladene Add-ons und Nachrichten, die Add-ons einander schicken","loaded add-ons and messages add-ons send to each other","addon nachricht geladen message loaded"},
    {"client","system.diagnostics","H","Spielprogramm","game client","Einstellungen, Konsole, Bildschirm, Ton, Filme, An- und Abmelden","settings, console, screen, sound, films, login and logout","client einstellung konsole ton setting console sound"},
}) do
    T("event."..q[1],q[2],q[1]=="addon" and 3 or 2,q[3],"Spielereignisse: "..q[4],"Game events: "..q[5],
        q[6]..": jedes Auftreten mit Zeitpunkt und allen Werten des Spiels, gleiche Werte je Bündel nur einmal gespeichert. In den Anzeigen ist jedes Ereignis eine eigene Quelle mit benannten Feldern.",
        q[7]:sub(1,1):upper()..q[7]:sub(2)..": every occurrence with its time and all values of the game, equal values stored once per bundle. In the displays every event is its own source with named fields.",
        q[8].." ereignis event")
end
T("event.raw","system.diagnostics",2,"H","Spielereignis (älter)","Game event (older)","Einzelne Ereignisse des Spiels aus Versionen bis 0.2.72. Neue stehen unter ihrem Thema („Spielereignisse: …“); hier kommen nur noch Ereignisse ohne Thema dazu. In den Anzeigen ist jedes Ereignis eine eigene Quelle mit benannten Feldern.","Single game events from versions up to 0.2.72. New ones are stored under their topic (“Game events: …”); only events without a topic are still added here. In the displays every event is a source of its own with named fields.","ereignis event roh alle werte")
T("event.block","system.diagnostics",2,"H","Spielereignis (verdichtet, älter)","Game event (compact, older)","Ereignisse des Spiels aus Versionen bis 0.2.72, gebündelt. Neue stehen unter ihrem Thema („Spielereignisse: …“); hier kommen nur noch Ereignisse ohne Thema dazu.","Game events from versions up to 0.2.72, packed. New ones are stored under their topic (“Game events: …”); only events without a topic are still added here.","ereignis event block verdichtet alle")
-- R4-171 step 32.2: the answers of the game's state queries, each under its topic (Journal/StateTopics.lua)
for _,q in ipairs({
    {"spell","combat.actions","H","Zauber","spells","Zauber, Zauberbuch, Aktionsleisten und Abklingzeiten","spells, spell book, action bars and cooldowns","zauber aktion abklingzeit spell action cooldown"},
    {"aura","character.state","HP","Auren","auras","Stärkungen und Schwächungen","buffs and debuffs","aura buff debuff"},
    {"item","items.inventory","H","Gegenstände","items","Gegenstände, Taschen, Ausrüstung und Beute","items, bags, gear and loot","gegenstand tasche ausrüstung beute item bag gear loot"},
    {"tooltip","items.info","HT","Tooltips","tooltips","Tooltiptexte von Gegenständen, Zaubern, Einheiten und Erfolgen","tooltip texts of items, spells, units and achievements","tooltip text beschreibung"},
    {"look","items.appearance","H","Aussehen und Sammlungen","appearance and collections","Transmogrifikation, Reittiere, Haustiere und Spielzeuge","transmog, mounts, pets and toys","aussehen transmog reittier haustier spielzeug mount pet toy"},
    {"trade","economy.windows","HP","Händler, Post und Bank","merchants, mail and bank","Händler, Auktionshaus, Post, Handel, Lehrer, Bank und Gildenbank","merchants, auction house, mail, trade, trainers, bank and guild bank","händler auktion post bank merchant auction mail bank"},
    {"quest","quests","HT","Quests","quests","Questlog, Questtexte, Belohnungen und Gespräche","quest log, quest texts, rewards and dialogs","quest aufgabe gespräch dialog"},
    {"progress","character.progress","H","Fortschritt","progress","Erfolge, Ruf, Berufe, Währungen, Titel und Erfahrung","achievements, reputation, professions, currencies, titles and experience","erfolg ruf beruf währung titel achievement reputation profession"},
    {"character","character.build","H","Charakterwerte","character values","Talente, Kampfwerte, Gestalten, Makros und Begleiter","talents, combat values, forms, macros and pets","talent wert makro begleiter talent stats macro pet"},
    {"map","world.map","H","Karte und Orte","map and places","Karte, Flugpunkte, Gebiete, Instanzen, Kalender und Zeit","map, flight points, zones, instances, calendar and time","karte flugpunkt gebiet instanz map taxi zone instance"},
    {"pvp","combat.pvp","HP","PvP","PvP","Schlachtfelder, Arena, Ehre und Punktetafel","battlegrounds, arena, honor and scoreboard","pvp schlachtfeld arena ehre battleground honor"},
    {"group","social.group","HP","Gruppe, Gilde und Chat","group, guild and chat","Gruppe, Schlachtzug, Gruppensuche, Gilde und Chatkanäle","party, raid, group finder, guild and chat channels","gruppe schlachtzug gilde chat party raid guild"},
    {"unit","combat.units","HP","Einheiten","units","Werte und Zustände von dir, Ziel, Begleiter und Namensplaketten","values and states of you, target, pet and nameplates","einheit ziel npc unit target"},
    {"performance","system.diagnostics","H","Leistung","performance","Rechenzeit und Speicher der Add-ons, Netz und OmniViews eigene Prüfliste","computing time and memory of add-ons, network and OmniView's own check list","leistung speicher cpu performance memory"},
    {"client","system.diagnostics","H","Spielprogramm","game client","Einstellungen, Version, Bildschirm, Eingabe und geladene Add-ons","settings, version, screen, input and loaded add-ons","client einstellung version addon setting"},
}) do
    T("query."..q[1],q[2],2,q[3],"Spielabfragen: "..q[4],"Game queries: "..q[5],
        q[6]..": alle Antworten des Spiels, jede gleiche Antwort je Bündel nur einmal gespeichert. In den Anzeigen ist jede Abfrage eine eigene Quelle mit benannten Feldern.",
        q[7]:sub(1,1):upper()..q[7]:sub(2)..": all answers of the game, every equal answer stored once per bundle. In the displays every query is its own source with named fields.",
        q[8].." zustand abfrage state query")
end
T("state.block","system.diagnostics",2,"H","Spielzustand (verdichtet, älter)","Game state (compact, older)","Antworten der Zustandsabfragen aus Versionen bis 0.2.72, gebündelt. Neue Antworten stehen unter ihrem Thema („Spielabfragen: …“); hier kommen nur noch Abfragen ohne Thema dazu.","Answers of the state queries from versions up to 0.2.72, packed. New answers are stored under their topic (“Game queries: …”); only queries without a topic are still added here.","zustand abfrage state block verdichtet alle")
T("state.raw","system.diagnostics",2,"H","Spielzustand (älter)","Game state (older)","Einzelne Antworten der Zustandsabfragen aus Versionen bis 0.2.72. Neue Antworten stehen unter ihrem Thema („Spielabfragen: …“); hier kommen nur noch Abfragen ohne Thema dazu. Abfragen mit Nummer (Aktionstaste, Taschenplatz, Zauberbuch, Listeneintrag) für jede belegte Nummer. In den Anzeigen ist jede Abfrage eine eigene Quelle mit benannten Feldern.","Single answers of the state queries from versions up to 0.2.72. New answers are stored under their topic (“Game queries: …”); only queries without a topic are still added here. Numbered queries (action slot, bag slot, spell book, list entry) for every used number. In the displays every query is a source of its own with named fields.","zustand abfrage state alle werte")
T("player.combo","character.state",2,"","Combo-Punkte","Combo points","Combo-Punkte auf dem aktuellen Ziel bei jeder Änderung.","Combo points on the current target at every change.","combo punkte schurke druide combo points")
T("inspect.talents","social.seen",2,"P","Talente inspizierter Spieler","Talents of inspected players","Gewählte Talente eines inspizierten Spielers.","Chosen talents of an inspected player.","inspektion talente inspect talents")
T("inspect.honor","social.seen",2,"P","Ehre inspizierter Spieler","Honor of inspected players","Ehrenhafte Siege, Ehre und Rang eines inspizierten Spielers.","Honorable kills, honor and rank of an inspected player.","inspektion ehre rang inspect honor")
T("client.settings","system.diagnostics",3,"","Interface-Einstellungen","Interface settings","Alle Einstellungen des Spiels (Konsolenvariablen) einmal je Sitzung, ohne Konto- und Anmeldedaten.","All game settings (console variables) once per session, without account and login data.","einstellungen cvar konsole settings")
T("client.setting","system.diagnostics",2,"","Geänderte Einstellung","Changed setting","Jede Änderung einer Spieleinstellung, ohne Konto- und Anmeldedaten.","Every change of a game setting, without account and login data.","einstellung geändert cvar setting")

-- Dependencies: switching off the right side makes the left side incomplete (shown before saving).
Catalog.requires={
    ["economy.delta"]={"economy.baseline"},["economy.item"]={"economy.interaction"},
    ["economy.stock"]={"economy.interaction"},["economy.stockcheck"]={"economy.interaction"},
    ["economy.receipt"]={"economy.interaction"},["economy.invoice"]={"economy.mail"},["economy.mailorigin"]={"economy.mail"},
    ["economy.mail"]={"economy.interaction"},["economy.trade"]={"economy.interaction"},
    ["combat.killer"]={"combat.kill"},["item.batch"]={"item.sample"},["item.sample"]={"item.variant"},
    ["item.detail"]={"item.variant"},["item.reagent"]={"item.action"},["item.lootsource"]={"item.action"},
    ["character.itemlevels"]={"character.equipment"},["economy.auction"]={"economy.interaction"},
}

-- Field meanings and units (all types; per-type entries override). Every event also has seq (running
-- number), type, time (Unix seconds, client clock), session (seq of session.started) and actor (seq
-- of identity.actor).
local copper={"Kupfer (10.000 = 1 Gold)","copper (10,000 = 1 gold)"}
local ref={"Verweis auf die Sequenznummer eines anderen Ereignisses","reference to the sequence number of another event"}
Catalog.fields={
    ms={"Millisekunden seit dem Zeitanker in `anchor`","milliseconds since the time anchor in `anchor`"},
    anchor={"Verweis auf time.anchor","reference to time.anchor"},
    map={"uiMapID der Karte","uiMapID of the map"},instance={"Instanz-ID des Clients","client instance ID"},
    x={"Kartenkoordinate 0 bis 1","map coordinate 0 to 1"},y={"Kartenkoordinate 0 bis 1","map coordinate 0 to 1"},
    mx={"Kartenkoordinate × 1.000.000","map coordinate × 1,000,000"},my={"Kartenkoordinate × 1.000.000","map coordinate × 1,000,000"},
    wx={"Weltkoordinate in Yards × 100","world coordinate in yards × 100"},wy={"Weltkoordinate in Yards × 100","world coordinate in yards × 100"},
    z={"Höhe in Yards × 100 (Forever-Client liefert 0)","height in yards × 100 (Forever client reports 0)"},
    facing={"Blickrichtung im Bogenmaß × 1000","facing in radians × 1000"},
    amount=copper,before=copper,after=copper,delta=copper,money=copper,price=copper,bid=copper,buyout=copper,
    unitPrice=copper,depositQuote=copper,cod=copper,postage={"Versandpreis einschließlich beigelegtem Geld in Kupfer","quoted debit including attached money in copper"},deposit=copper,commission=copper,
    outgoing=copper,incoming=copper,sell=copper,prices=copper,costs=copper,
    age={"Alter des Preisscans in Tagen","age of the price scan in days"},
    seconds={"Sekunden","seconds"},epoch={"Unix-Sekunden","Unix seconds"},server={"Serverzeit in Unix-Sekunden","server time in Unix seconds"},
    clock={"Client-Uhr in Sekunden (GetTime)","client clock in seconds (GetTime)"},
    guid={"WoW-GUID","WoW GUID"},npc={"NPC-ID aus der GUID","NPC ID from the GUID"},itemID={"Item-ID","item ID"},
    item={"Item-Link oder Item-ID","item link or item ID"},link={"Item-Link (WoW-Markup)","item link (WoW markup)"},
    spell={"Zauber-ID","spell ID"},quest={"Quest-ID","quest ID"},
    parent=ref,context=ref,basis=ref,previous=ref,unit=ref,kill=ref,mail=ref,offer=ref,equipment=ref,variant=ref,
    action=ref,counterparty=ref,samples=ref,contexts=ref,
    flags={"Bits: 1 fallend, 2 fliegend, 4 schwimmend, 8 unter Wasser, 16 Reittier, 32 drinnen, 64 Flugroute, 128 Kampf, 256 tot, 512 Erholung, 1024 verstohlen, 2048 AFK, 4096 gleitend, 8192 Gleitstatus verfügbar",
        "bits: 1 falling, 2 flying, 4 swimming, 8 submerged, 16 mounted, 32 indoors, 64 taxi, 128 combat, 256 dead, 512 resting, 1024 stealth, 2048 AFK, 4096 gliding, 8192 gliding status available"},
    ["combat.presence.sighting"]={"Sichtungskennung innerhalb der Sitzung","sighting ID within the session"},
    ["combat.presence.stage"]={"appeared: eingeblendet, removed: ausgeblendet","appeared: shown, removed: hidden"},
    ["combat.presence.x"]={"Eigener Kartenstandort (0 bis 1)","own map position (0 to 1)"},
    ["combat.presence.y"]={"Eigener Kartenstandort (0 bis 1)","own map position (0 to 1)"},
    ["cooldown.start.duration"]={"Millisekunden","milliseconds"},["cooldown.start.remaining"]={"Millisekunden","milliseconds"},
    ["character.itemlevels.average"]={"Gegenstandsstufe × 100","item level × 100"},
    ["character.itemlevels.equipped"]={"Gegenstandsstufe × 100","item level × 100"},
}

-- Related terms for the search: a word in a group also finds every other word of that group.
Catalog.concepts={
    -- 11.12.2026 ingame test: groups were too broad ("Kosten" found threat and talents via "wert",
    -- "Beute" found kills and played time); every group now holds one idea only.
    {"gold","geld","kupfer","silber","money","copper","silver","einnahmen","ausgaben","income","expense","kosten","cost","gebühr","fee","preis","price","reparatur","repair","rechnung","invoice","porto","postage","goldstand","vermögen","wealth"},
    {"kill","kills","getötet","töten","gegner","mob","mobs","killed","enemy"},
    {"beute","loot","plündern","looten","würfeln","roll","drop","beutequelle"},
    {"kräuter","kräuterkunde","kraut","pflanze","bergbau","erz","kürschnerei","sammeln","abbauen","herb","herbalism","mining","ore","skinning","gathering"},
    {"position","bewegung","route","laufen","koordinaten","standort","movement","path","coordinates","location","farmroute"},
    {"zeit","dauer","millisekunden","uhr","time","duration","clock"},
    {"spieler","namen","name","fremde","player","players","person","gruppe","gilde","freunde","group","guild","friends"},
    {"ausrüstung","gear","itemlevel","ilvl","gegenstandsstufe","equipment","slot"},
    {"quest","quests","aufgabe","auftrag","questtext"},
    {"boss","raid","dungeon","instanz","schlachtzug","encounter","instance"},
    {"pvp","schlachtfeld","ehre","duell","battleground","honor","duel"},
    {"transmog","aussehen","sammlung","appearance","collection","reittier","mount","haustier","pet"},
    {"beruf","herstellen","rezept","craft","crafting","profession","recipe","reagenz","reagent"},
    {"speicher","diagnose","leistung","fps","memory","performance","diagnostic"},
}

function Catalog.kind(key)
    return type(key)=="string" and (key:match("^(.-)@%d+$") or key) or nil
end
function Catalog.entry(key) return Catalog.types[Catalog.kind(key) or ""] end
function Catalog.field(key,name)
    local f=Catalog.fields[(Catalog.kind(key) or "").."."..tostring(name)] or Catalog.fields[name]
    return f
end
-- Path from the root to a category, e.g. {"all","economy","economy.money"}.
function Catalog.path(category)
    local out={}
    while category do table.insert(out,1,category); category=Catalog.categories[category] and Catalog.categories[category].parent end
    return out
end

-- R1-07 storage classes. Measured bytes per active hour of play (journal rows as stored), real
-- journal of 15.12.2026: 7 sessions, 2.6 active hours with every raw event and query on (QA-017); types not
-- seen there keep the value of 12.12.2026 (15.2 active hours). Only sums per type, no content. The raw types hold
-- the same rows converted to the packed formats of 16.12.2026; movement.edge without one session that still had
-- the flapping fixed on 14.12.2026.
-- QA-136 (17.12.2026): pooled by hours with 7.0 active hours of 16./17.12.2026 in the packed formats, everything on;
-- state.* and event.* only from there. Before, "everything" was estimated at 6.2 MB per hour, measured were 2.6.
-- Types not seen there fall back to their volume flag. Classes: 1 <2 KB/h, 2 <10, 3 <40, 4 <200, 5 above.
Catalog.measuredRate={
    ["achievement.criteria"]=50033, ["achievement.list"]=11709, ["achievement.summary"]=139,
    ["addon.integration"]=23283, ["auction.seen"]=1393, ["character.actions"]=11816, ["character.bindings"]=9275,
    ["character.collection"]=20510, ["character.equipment"]=14238, ["character.equipset"]=1430,
    ["character.itemlevels"]=1840, ["character.macros"]=4052, ["character.spells"]=4604, ["character.stats"]=9028,
    ["character.traits"]=1402, ["chat.message"]=98216, ["client.capabilities"]=10657, ["client.moment"]=189,
    ["client.setting"]=2119, ["client.settings"]=118637, ["collection.unlock"]=67, ["combat.feedback"]=3735,
    ["combat.kill"]=5980, ["combat.message"]=835, ["combat.model"]=2116, ["combat.player"]=143330,
    ["combat.presence"]=387118, ["combat.state"]=980, ["combat.target"]=6061, ["combat.threat"]=9139,
    ["combat.unit"]=15097, ["combatlog.state"]=430, ["cooldown.start"]=635, ["coverage.gap"]=132,
    ["craft.seen"]=526327, ["diag.api"]=23294, ["diag.events"]=9101, ["diag.eventshape"]=4397, ["diag.frame"]=10492,
    ["diag.probe"]=987, ["duel.state"]=74, ["economy.auction"]=183, ["economy.baseline"]=180, ["economy.delta"]=407,
    ["economy.diagnostic"]=3234, ["economy.gap"]=168, ["economy.interaction"]=2888, ["economy.invoice"]=171,
    ["economy.item"]=293, ["economy.mail"]=646, ["economy.performance"]=16214, ["economy.receipt"]=688,
    ["economy.stock"]=3548, ["economy.stockcheck"]=158, ["economy.trade"]=252, ["encounter.state"]=48,
    ["event.block"]=100, ["event.raw"]=100,
    ["event.fight"]=12000, ["event.unit"]=27000, ["event.pet"]=26000, ["event.character"]=16000, ["event.movement"]=12000, ["event.item"]=24000, ["event.look"]=1600, ["event.trade"]=2400,
    ["event.quest"]=2400, ["event.progress"]=3200, ["event.map"]=4800, ["event.pvp"]=6400, ["event.group"]=12400, ["event.input"]=88000, ["event.addon"]=12000, ["event.client"]=14000,
    ["game.notice"]=12021, ["group.look"]=151, ["group.member"]=612,
    ["group.roster"]=1415, ["guild.self"]=110, ["ignore.list"]=167, ["inspect.gear"]=8802, ["inspect.look"]=2117, ["inspect.talents"]=10906,
    ["instance.lockouts"]=184, ["integration.status"]=914, ["item.action"]=5873, ["item.ammo"]=1154,
    ["item.appearance"]=954, ["item.bagspace"]=480, ["item.batch"]=5299, ["item.coverage"]=316,
    ["item.detail"]=13519, ["item.lootkind"]=486, ["item.lootposition"]=1004, ["item.lootsource"]=1185,
    ["item.sample"]=30490, ["item.scanperf"]=147, ["item.tooltip"]=14064, ["item.variant"]=7314,
    ["item.wealth"]=1142, ["item.weaponenchant"]=86, ["journal.offload"]=98, ["journal.recording"]=6357,
    ["loot.message"]=309, ["loot.roll"]=48, ["loot.rollresult"]=230, ["mail.pending"]=103, ["merchant.offer"]=305,
    ["minimap.tracking"]=948, ["movement.block"]=183891, ["movement.edge"]=35115, ["movement.flutter"]=1679,
    ["npc.gossip"]=724, ["pet.stable"]=9, ["pet.state"]=197, ["player.attack"]=1196, ["player.aura"]=13060,
    ["player.bind"]=158, ["player.cast"]=35966, ["player.casttarget"]=6404, ["player.combo"]=5309,
    ["player.control"]=22, ["player.form"]=344, ["player.life"]=73, ["player.message"]=9454, ["player.status"]=1804,
    ["player.timer"]=116, ["player.title"]=107, ["player.xp"]=924, ["price.external"]=16982,
    ["profession.recipes"]=89, ["progress.change"]=472, ["progress.list"]=1771, ["pvp.stats"]=205,
    ["quest.objective"]=4188, ["quest.state"]=2783, ["quest.text"]=536, ["session.ended"]=140,
    ["query.spell"]=14000, ["query.aura"]=9000, ["query.item"]=4000, ["query.tooltip"]=39000, ["query.look"]=1400, ["query.trade"]=200, ["query.quest"]=7000, ["query.progress"]=66000, ["query.character"]=3000, ["query.map"]=24000, ["query.pvp"]=35000, ["query.group"]=7000, ["query.unit"]=6000, ["query.performance"]=40000, ["query.client"]=9000,
    ["session.started"]=134, ["state.raw"]=100, ["combat.damagemeter"]=162000, ["combat.auraevent"]=330000, ["combat.vitals"]=230000, ["combat.spellevent"]=170000,
    ["meter.event"]=120000, ["notice.chatevent"]=90000,["state.block"]=100, ["statistic.list"]=25720, ["time.anchor"]=1252,
    ["trainer.offer"]=30, ["transmog.slots"]=668, ["travel.taxinodes"]=127, ["who.result"]=329, ["world.clock"]=215,
    ["world.explored"]=304, ["world.holiday"]=83, ["world.loading"]=110, ["world.poi"]=16, ["world.zone"]=2290,
}
Catalog.CLASS_LIMITS={2000,10000,40000,200000}
function Catalog.rate(kind)
    return Catalog.measuredRate[kind]
end
function Catalog.storageClass(kind,movementFactor)
    local rate=Catalog.measuredRate[kind]
    if rate and kind=="movement.block" and movementFactor then rate=rate*movementFactor end
    if not rate then
        local t=Catalog.types[kind]
        return t and t.volume and 4 or 1,false
    end
    for i,limit in ipairs(Catalog.CLASS_LIMITS) do if rate<limit then return i,true end end
    return 5,true
end
