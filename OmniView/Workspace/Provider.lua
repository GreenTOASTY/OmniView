local _,ns=...
-- Data provider. Turns journal rows into semantic sources the query engine reads:
-- kills, money, experience, zones, movement and active time. The journal stays the only truth;
-- the indexes here live in memory only and are rebuilt from it (lazily, a batch per frame).
-- Coverage: every answer says how far back the data reaches and whether older rows were archived
-- out of the game file ("archived") or the type is not recorded ("off"). Missing data is never 0.
local P={BATCH=400,IDLE=300,DEDUPE=60,FRAME_MS=3,PART=500}
ns.WorkspaceProvider=P

local function num(v) if type(v)=="number" and v==v and v~=math.huge and v~=-math.huge then return v end end

-- Source definitions. fields: name -> {type, unit}. types lists the journal kinds a source reads,
-- for coverage (recording state) only.
P.sources={
    kills={types={"combat.kill@1"},label={"Kills","Kills"},unit="count",
        fields={npc={"int"},name={"text"},map={"int"},x={"number"},y={"number"},killer={"text"},signal={"text"},credit={"text"},isPlayer={"bool"},actor={"int"},
            targetLevel={"int"},levelDiff={"int"},classification={"text"},creatureType={"text"},
            -- Zuordnung 13.12.2026: the quest whose objective advanced right after this kill (within 2 s)
            quest={"int"},questName={"text"},lootQuest={"int"},lootQuestName={"text"}}},
    wallet={types={"economy.baseline@1","economy.delta@1"},label={"Goldbestand","Gold balance"},unit="count",
        fields={balance={"int","copper"},actor={"int"},session={"int"}}},
    money={types={"economy.delta@1"},label={"Goldänderungen","Money changes"},unit="count",
        fields={amount={"int","copper"},income={"int","copper"},expense={"int","copper"},trigger={"text"},cause={"text"},actor={"int"},session={"int"},
            -- loot money with the creature it dropped from (loot window -> money slot source -> unit)
            npc={"int"},target={"text"},targetLevel={"int"},levelDiff={"int"},map={"int"},x={"number"},y={"number"},
            -- what the money was for: sold/bought item, quest of a reward
            item={"text"},itemID={"int"},quest={"int"},questName={"text"},what={"text"},
            -- Zuordnung 13.12.2026: the sold item was crafted by the player before
            crafted={"bool"},killSeq={"int"},lootQuest={"int"},lootQuestName={"text"},trackedQuest={"bool"}}},
    xp={types={"player.xp@1"},label={"Erfahrung","Experience"},unit="count",
        fields={amount={"int","xp"},level={"int"},actor={"int"},
            -- R4-41: area of the gain = last zone change of the character before it (derived on reading)
            map={"int"},zone={"text"},
            -- R2-11 fine check: rested bonus and level size at the time of the gain, what triggered it
            rested={"int","xp"},max={"int","xp"},trigger={"text"},
            -- R4-287: the gain that raised the level
            levelUp={"bool"}}},
    -- R4-82 (14.12.2026): ammunition with the real use per shot. Every drop of the count is spent, unless a
    -- merchant, bank, mail, trade or auction window is open (then it was moved); a rise is a refill.
    ammo={types={"item.ammo@1"},label={"Munition","Ammunition"},unit="count",
        fields={quantity={"int"},spent={"int","count"},refill={"int","count"},moved={"int","count"},inCombat={"bool"},
            -- R4-238: which ammunition lay in the slot
            item={"int"},actor={"int"}}},
    -- 16.12.2026: one row per harvested plant, vein, skinned creature or opened chest, at the moment the own
    -- cast succeeded. The name of the node is the cast target the client reports.
    gather={types={"player.cast@1","player.cast@2","player.casttarget@1","item.lootsource@1","item.lootposition@1"},label={"Sammeln","Gathering"},
        tip={"Jede Pflanze, Ader, gekürschnerte Kreatur und geöffnete Truhe mit Name, Ort und genauem Zeitpunkt.","Every plant, vein, skinned creature and opened chest with name, place and exact time."},unit="count",
        fields={gatherKind={"text"},node={"text"},nodeId={"text"},objectId={"int"},spell={"int"},seconds={"number","seconds"},
            map={"int"},x={"number"},y={"number"},actor={"int"}}},
    -- 16.12.2026: value of what is carried or banked, one row per place after every change of its contents
    bag_value={types={"item.batch@1","item.sample@1","item.variant@1","item.detail@1","price.external@1"},label={"Wert von Taschen und Bank","Value of bags and bank"},
        tip={"Was der Inhalt von Taschen und Bank wert war, nach jeder Änderung. Marktpreise brauchen Auctionator oder TSM, sonst zählt der Händlerpreis.","What the contents of bags and bank were worth after every change. Market prices need Auctionator or TSM, otherwise the vendor price counts."},unit="count",
        fields={bagPlace={"text"},marketValue={"int","copper"},auctionValue={"int","copper"},vendorValue={"int","copper"},
            pieces={"int"},usedSlots={"int"},unpriced={"int"},actor={"int"}}},
    bag_items={types={"item.batch@1","item.sample@1","item.variant@1","item.detail@1","price.external@1"},label={"Inhalt von Taschen und Bank (jetzt)","Contents of bags and bank (now)"},
        tip={"Was jetzt in Taschen und Bank liegt, je Gegenstand eine Zeile. Die Bank zeigt den Stand beim letzten Öffnen.","What is in the bags and the bank now, one row per item. The bank shows the state when it was last opened."},unit="count",
        fields={bagPlace={"text"},item={"int"},name={"text"},quality={"int"},quantity={"int"},usedSlots={"int"},
            itemClass={"int"},itemSubclass={"int"},className={"text"},subclassName={"text"},bound={"bool"},
            vendorValue={"int","copper"},auctionValue={"int","copper"},marketValue={"int","copper"},priceSource={"text"},actor={"int"}}},
    zones={types={"world.zone@1"},label={"Gebietswechsel","Zone changes"},unit="count",
        fields={map={"int"},zone={"text"},subzone={"text"},instance={"text"},actor={"int"},
            difficulty={"int"},instanceName={"text"}}},
    -- R4-189: reputation, professions, currencies and durability. The client's full list comes once, then only what
    -- changes; here both are one course, "current" marks the newest value of each entry.
    standings={types={"progress.list@1","progress.change@1"},label={"Ruf, Fertigkeiten, Währungen, Haltbarkeit","Reputation, skills, currencies, durability"},
        tip={"Stand und jede Änderung von Ruf, Berufen, Währungen und Haltbarkeit der Ausrüstung.","Value and every change of reputation, professions, currencies and gear durability."},unit="count",
        fields={list={"text"},key={"text"},name={"text"},value={"int"},maximum={"int"},percent={"number"},reaction={"int"},gain={"int"},current={"bool"},item={"int"},actor={"int"}}},
    -- R4-189: one row per stay in a dungeon or raid. The same copy entered again is not a new one ("fresh"); the
    -- client lets an account enter five new copies an hour, so every new one gives its place back at freeAt.
    dungeon_visits={types={"world.zone@1"},label={"Dungeon- und Raidbesuche","Dungeon and raid visits"},
        tip={"Jeder Aufenthalt in einem Dungeon oder Raid mit Beginn, Dauer und ob es eine neue Instanz war.","Every stay in a dungeon or raid with start, duration and whether it was a new instance."},unit="count",
        fields={start={"int"},seconds={"int","seconds"},instanceName={"text"},instance={"text"},instanceId={"int"},difficulty={"int"},
            map={"int"},copy={"int"},fresh={"bool"},freeAt={"int"},inside={"bool"},actor={"int"}}},
    movement={types={"movement.block@1","movement.block@2"},label={"Bewegung","Movement"},unit="count",
        fields={map={"int"},zone={"text"},samples={"int"},actor={"int"},yards={"number"},mountedYards={"number"},jumps={"int"},longFalls={"int"},airSeconds={"number","seconds"},glideSeconds={"number","seconds"}}},
    pvp_week={types={"pvp.week@1"},label={"PvP-Wochenstände","Weekly PvP snapshots"},unit="count",
        fields={thisHonor={"int"},thisHK={"int"},lastHonor={"int"},lastHK={"int"},lastDK={"int"},lastStanding={"int"},
            rank={"int"},progress={"int"},actor={"int"}}},
    pvp_queue={types={"pvp.queue@1"},label={"Schlachtfeld-Warteschlange","Battleground queue"},unit="count",
        fields={status={"text"},name={"text"},slot={"int"},waited={"int","seconds"},estimate={"int","seconds"},
            expires={"int","seconds"},actor={"int"}}},
    pvp_match={types={"pvp.match@1"},label={"Schlachtfeldergebnisse","Battleground results"},unit="count",
        fields={name={"text"},map={"int"},winner={"int"},seconds={"int","seconds"},honor={"int"},
            killingBlows={"int"},honorableKills={"int"},deaths={"int"},damage={"int"},healing={"int"},result={"text"},actor={"int"}}},
    -- R4-220 (owner 20.12.2026: "uns fehlen nach allem was wir gemacht haben datenquellen?"): what the game's own damage
    -- meter said about finished fights, ready to use. Each fight counts once, in its last state; the recorded
    -- answers behind it stay readable as "raw:st.C_DamageMeter…". Read when shown, also for older recordings.
    attackers={types={"combat.damagemeter@2","combat.damagemeter@1","state.raw@1"},meter="Source",label={"Wer mir Schaden gemacht hat","Who damaged me"},
        tip={"Je beendetem Kampf, Angreifer und Zauber eine Zeile: Name, Klasse, Schaden an dir. Aus dem Schadensmesser des Spiels, ohne Companion. Während des Kampfes sperrt WoW diese Zahlen für Auswertungen.",
            "One row per finished fight, attacker and spell: name, class, damage to you. From the game's own damage meter, without the Companion. During a fight WoW locks these numbers for evaluation."},unit="count",
        fields={name={"text"},class={"int"},level={"int"},isPlayer={"bool"},isPet={"bool"},spell={"int"},damage={"int"},fight={"int"},seconds={"number","seconds"},boss={"text"},lastBoss={"bool"},current={"bool"},actor={"int"}}},
    fight_spells={types={"combat.damagemeter@2","combat.damagemeter@1","state.raw@1"},meter="Source",label={"Meine Zauber je Kampf","My spells per fight"},
        tip={"Je beendetem Kampf und Zauber eine Zeile: dein Schaden, deine Heilung, Absorption, Unterbrechungen und Bannungen. Aus dem Schadensmesser des Spiels, ohne Companion.",
            "One row per finished fight and spell: your damage, healing, absorption, interrupts and dispels. From the game's own damage meter, without the Companion."},unit="count",
        fields={meterKind={"text"},spell={"int"},amount={"int"},fight={"int"},seconds={"number","seconds"},boss={"text"},lastBoss={"bool"},current={"bool"},actor={"int"}}},
    fight_stats={types={"combat.damagemeter@2","combat.damagemeter@1","state.raw@1"},meter="",label={"Alle Beteiligten je Kampf","Everyone in a fight"},
        tip={"Je beendetem Kampf, Beteiligtem und Messart eine Zeile: Schaden, Heilung, erlittener Schaden, Tode und mehr mit Name und Klasse. Aus dem Schadensmesser des Spiels, ohne Companion.",
            "One row per finished fight, participant and kind: damage, healing, damage taken, deaths and more with name and class. From the game's own damage meter, without the Companion."},unit="count",
        fields={meterKind={"text"},name={"text"},class={"int"},own={"bool"},npc={"int"},amount={"int"},fight={"int"},seconds={"number","seconds"},boss={"text"},lastBoss={"bool"},current={"bool"},actor={"int"}}},
    -- ANFORDERUNGSKATALOG A39: duel course and the client's own result line (local only)
    duels={types={"duel.state@1","game.notice@2"},label={"Duelle","Duels"},unit="count",
        fields={stage={"text"},opponent={"text"},result={"text"},seconds={"number","seconds"},actor={"int"}}},
    -- R4-238: one row per roll and player, built from the client's own loot lines. Each line carries the number of its
    -- roll, so two rolls for the same item at the same time stay apart.
    rolls={types={"loot.message@1","loot.message@2","loot.message@3"},label={"Würfelrunden","Loot rolls"},
        tip={"Wer um welchen Gegenstand gewürfelt hat: Bedarf, Gier oder gepasst, die gewürfelte Zahl und der Gewinner. Ein gewonnener Wurf ist noch kein Beleg, dass der Gegenstand auch angekommen ist.",
            "Who rolled for which item: need, greed or passed, the number rolled and the winner. A won roll is not yet proof that the item arrived."},unit="count",
        fields={rollID={"int"},item={"int"},quality={"int"},player={"text"},own={"bool"},rollChoice={"text"},rolled={"int"},won={"bool"},boss={"text"},actor={"int"}}},
    -- R4-267: one row per finished boss fight. In dungeons the client hides which creature died and what a corpse held;
    -- its list of rolls names the fight instead, so only what was rolled for can be told for certain.
    boss_fights={types={"encounter.state@1","loot.roll@1","loot.rollresult@1","loot.rollresult@2"},label={"Bosskämpfe","Boss fights"},
        tip={"Jeder beendete Bosskampf: welcher Boss, ob besiegt, wie lange, in welcher Instanz und um welche Beute danach gewürfelt wurde. Beute ohne Würfeln nennt das Spiel nicht zu einem Boss.",
            "Every finished boss fight: which boss, whether defeated, how long, in which instance and which loot was rolled for afterwards. The game does not say which boss loot without a roll came from."},unit="count",
        fields={boss={"text"},won={"bool"},start={"int"},seconds={"int","seconds"},drops={"text"},dropCount={"int"},instanceName={"text"},instanceId={"int"},
            encounter={"int"},difficulty={"int"},size={"int"},actor={"int"}}},
    -- A17.01/A19.02: one record per nameplate sighting of another player, with the last seen details (local only)
    players={types={"combat.presence@1","combat.player@1","combat.player@2"},label={"Spielerbegegnungen","Player encounters"},unit="count",
        fields={name={"text"},guid={"text"},faction={"text"},class={"int"},race={"text"},sex={"int"},level={"int"},guild={"text"},map={"int"},
            x={"number"},y={"number"},actor={"int"}}},
    -- A07.01: own deaths, ghost and revival with place; A21.01: group members joining (local only)
    life={types={"player.life@1"},label={"Tode und Wiederbelebungen","Deaths and revivals"},unit="count",
        fields={state={"text"},map={"int"},x={"number"},y={"number"},actor={"int"}}},
    groupmates={types={"group.member@1"},label={"Gruppenmitglieder","Group members"},unit="count",
        fields={name={"text"},class={"int"},level={"int"},role={"text"},online={"bool"},actor={"int"}}},
    -- S07/E31: what inspected players wore, one record per change of gear or look
    looks={types={"inspect.gear@1","inspect.look@1","group.look@1"},label={"Aussehen anderer Spieler","Looks of other players"},unit="count",
        fields={name={"text"},race={"text"},sex={"int"},class={"int"},items={"int","count"},transmog={"bool"},actor={"int"}}},
    -- A40 pet state, A29.01 own auras, K005/A16/A30 equipment history (one record per slot and snapshot)
    pets={types={"pet.state@1"},label={"Begleiter","Pet"},unit="count",
        fields={trigger={"text"},name={"text"},family={"text"},level={"int"},happiness={"int"},actor={"int"}}},
    auras={types={"player.aura@1"},label={"Eigene Auren","Own auras"},unit="count",
        fields={state={"text"},spell={"int"},harmful={"text"},duration={"number","seconds"},stacks={"int"},endsAt={"int"},actor={"int"}}},
    gear={types={"character.equipment@1"},label={"Ausrüstung","Equipment"},unit="count",
        fields={slot={"int"},item={"int"},trigger={"text"},actor={"int"}}},
    -- A04: fishing loot windows with the map of the loot position of the same window
    fishing={types={"item.lootkind@1","item.lootposition@1"},label={"Angeln","Fishing"},unit="count",
        fields={map={"int"},x={"number"},y={"number"},actor={"int"}}},
    -- A10: own crafting from the client's "you create" line
    crafts={types={"craft.seen@1","craft.seen@2","craft.seen@3","item.detail@1","price.external@1"},label={"Hergestellt","Crafted"},unit="count",
        fields={item={"text"},count={"int"},actor={"int"},
            -- Zuordnung 13.12.2026: item id and name from the game's own link, value like loot
            itemID={"int"},name={"text"},vendorValue={"int","copper"},auctionValue={"int","copper"},marketValue={"int","copper"},priceSource={"text"}}},
    craft_materials={types={"item.action@1","item.reagent@1"},label={"Rezeptmaterial je fertiger Herstellung","Recipe materials per completed craft"},unit="count",
        fields={recipe={"int"},itemID={"int"},item={"int"},slot={"int"},required={"bool"},quantity={"int","count"},
            optionCount={"int","count"},craftSeq={"int"},actionSeq={"int"},slotCount={"int","count"},capturedSlots={"int","count"}}},
    -- A18.02: battleground objective states shown on screen (enhanced.60 pvp.objective@1)
    pvp_objective={types={"pvp.objective@1"},label={"Schlachtfeldziele","Battleground objectives"},unit="count",
        fields={text={"text"},value={"int"},max={"int"},left={"int"},right={"int"},map={"int"},actor={"int"}}},
    quests={types={"quest.state@1"},label={"Questverlauf","Quest history"},unit="count",
        fields={id={"int"},name={"text"},state={"text"},level={"int"},xp={"int","xp"},money={"int","copper"},complete={"bool"},current={"bool"},actor={"int"}}},
    achievements={types={"achievement.earned@1"},label={"Erfolgsmeldungen","Achievements earned"},unit="count",
        fields={id={"int"},name={"text"},points={"int"},again={"bool"},actor={"int"}}},
    collection={types={"collection.unlock@1"},label={"Sammlungsänderungen","Collection changes"},unit="count",
        fields={id={"int"},kind={"text"},item={"int"},name={"text"},state={"text"},actor={"int"}}},
    combat_intervals={types={"combat.state@1"},label={"Beendete Kampfintervalle","Completed combat intervals"},unit="count",
        fields={start={"int"},seconds={"int","seconds"},map={"int"},actor={"int"},session={"int"}}},
    combat_time={types={"combat.state@1"},label={"Belegte Kampfzeit","Observed time in combat"},unit="seconds",fields={actor={"num"}}},
    -- E01/E02 (Paket 4): own time spans from the stopwatch (Workspace/Intervals.lua); t is the end, start the
    -- beginning, seconds the active time without pauses
    intervals={types={},own=true,label={"Eigene Zeitspannen","Own time spans"},unit="count",
        fields={id={"int"},name={"text"},category={"text"},zone={"text"},start={"int"},seconds={"int","seconds"},paused={"int","seconds"},
            total={"int","seconds"},running={"bool"},state={"text"},actor={"int"}}},
    -- E03: the length of a time set built with "span" (union, intersection, minus)
    -- R4-230 Block 39: the player's own entries (Workspace/OwnEntries.lua); value stays as it was at the click
    own_entries={types={},own=true,label={"Eigene Einträge","Own entries"},unit="count",
        tip={"Einträge, die du selbst per Knopf anlegst: Aufgaben, Notizen, festgehaltene Werte.","Entries you add yourself with buttons: tasks, notes, values kept at a moment."},
        fields={id={"int"},list={"text"},text={"text"},value={"number"},done={"bool"},changed={"int","datetime"},goal={"number"},progress={"number"},percent={"number"},reached={"int","datetime"},
            -- R4-238: the item or ability an entry stands for, so own lists line up with bags, buffs and cooldowns
            item={"int"},spell={"int"},stock={"int"},
            -- R4-271: where the player stood at the click (entries from before that have no place)
            map={"int"},x={"number"},y={"number"},actor={"int"}}},
    span_time={types={},own=true,label={"Zeit in Zeitspannen","Time in time spans"},unit="seconds",fields={actor={"num"}}},
    -- Grundfunktion Zuordnung: every looted item with the creature it came from and the place
    loot={types={"item.action@1","item.lootsource@1","item.variant@1","item.detail@1","price.external@1"},label={"Beute","Loot"},unit="count",
        fields={item={"int"},name={"text"},quality={"int"},quantity={"int"},npc={"int"},target={"text"},targetLevel={"int"},
            levelDiff={"int"},map={"int"},x={"number"},y={"number"},fishing={"text"},actor={"int"},
            -- R1-01/R2-05: item attributes and value; sourceKind: creature (corpse, skinning), object (herb, ore, chest), item (container)
            itemClass={"int"},itemSubclass={"int"},className={"text"},subclassName={"text"},sourceKind={"text"},objectId={"int"},
            vendorValue={"int","copper"},auctionValue={"int","copper"},marketValue={"int","copper"},priceSource={"text"},
            -- value by the query's valuation rules (per quality, per item; Query.valueOf), bound: soulbound/quest item
            value={"int","copper"},bound={"bool"},variantRef={"int"},killSeq={"int"},lootQuest={"int"},lootQuestName={"text"},trackedQuest={"bool"}}},
    -- Zuordnung 13.12.2026: items received as a quest reward, with the quest and the item's value. Separate from
    -- "loot" so farming values per hour stay pure loot.
    quest_items={types={"item.action@1","item.variant@1","item.detail@1","quest.state@1","price.external@1"},
        label={"Questbelohnungen (Gegenstände)","Quest rewards (items)"},unit="count",
        fields={quest={"int"},questName={"text"},item={"int"},name={"text"},quality={"int"},quantity={"int"},
            itemClass={"int"},itemSubclass={"int"},className={"text"},subclassName={"text"},
            vendorValue={"int","copper"},auctionValue={"int","copper"},marketValue={"int","copper"},priceSource={"text"},
            bound={"bool"},actor={"int"}}},
    -- R4-238: items really used (a potion drunk, food eaten), confirmed by the client. Selling, trading or destroying
    -- an item is no use. The value is the price of the used piece.
    item_use={types={"item.action@1","item.variant@1","item.detail@1","price.external@1"},label={"Benutzte Gegenstände","Used items"},
        tip={"Jeder Gegenstand, den du wirklich benutzt hast, z. B. Trank, Essen oder Verband, mit seinem Preis. Verkaufen, Handeln und Zerstören zählt nicht.",
            "Every item you really used, e.g. a potion, food or a bandage, with its price. Selling, trading and destroying do not count."},unit="count",
        fields={item={"int"},name={"text"},quality={"int"},quantity={"int"},spell={"int"},map={"int"},zone={"text"},itemClass={"int"},itemSubclass={"int"},className={"text"},
            subclassName={"text"},vendorValue={"int","copper"},auctionValue={"int","copper"},marketValue={"int","copper"},priceSource={"text"},bound={"bool"},actor={"int"}}},
    -- Zuordnung 13.12.2026: quest objective progress over time; gain is the step since the last state
    quest_objectives={types={"quest.objective@1","quest.state@1"},label={"Questziele","Quest objectives"},unit="count",
        fields={quest={"int"},questName={"text"},index={"int"},text={"text"},have={"int"},need={"int"},done={"bool"},current={"bool"},
            gain={"int"},kill={"text"},actor={"int"}}},
    -- experience from each kill, from the game's own kill message (name and amount). R4-21: one row per
    -- message, no ratio; "experience per kill" is the composed formula xp-per-kill in Spec.lua
    xp_kills={types={"combat.message@1"},label={"Erfahrung aus Kills","Experience from kills"},unit="count",
        fields={target={"text"},amount={"int","xp"},targetLevel={"int"},levelDiff={"int"},actor={"int"}}},
    activity={types={},label={"Aktive Spielzeit","Active play time"},unit="seconds",fields={actor={"num"}}},
    -- 13.12.2026 (BACKLOG "Kampflogdaten der letzten Sitzung im Spiel"): results of past sessions from the
    -- official combat log, computed by the Companion after the game (tools/combatlog_ingame.py) and read from
    -- the load-on-demand data add-on OmniView_CombatLog. Never live, never raw lines.
    key_bindings={types={"character.bindings@1","character.bindings@2"},label={"Tastenbelegung im Verlauf","Key binding history"},unit="count",
        fields={key={"text"},command={"text"},bound={"bool"},complete={"bool"},actor={"int"}}},
    action_slots={types={"character.actions@1"},label={"Aktionsleisten im Verlauf","Action bar history"},unit="count",
        fields={slot={"int"},actionKind={"text"},actionID={"int"},spell={"int"},trigger={"text"},actor={"int"}}},
    -- K02/E30: own casts with the key they can be reached by at that moment. Derived from bar and binding,
    -- never a proven key press: "several" and "none" say so (mouse click, macro, other bar page).
    key_use={types={"player.cast@1","player.cast@2"},label={"Tastennutzung (abgeleitet)","Key use (derived)"},unit="count",
        fields={key={"text"},spell={"int"},keySpell={"text"},keyState={"text"},slot={"int"},actor={"int"}}},
    combat_damage={types={},external="OmniView_CombatLog",separate="OmniView_CombatDamage",global="OmniViewCombatDamage",label={"Fähigkeitsschaden (Kampflog)","Ability damage (combat log)"},
        unit="count",fields={ability={"text"},abilityID={"int"},damage={"int"},hits={"int","count"},criticalHits={"int","count"},pet={"bool"},map={"int"},zone={"text"},instanceName={"text"},actor={"int"}}},
    combat_events={types={},label={"Einzelne Treffer und Ereignisse (Kampflog)","Single hits and events (combat log)"},unit="count",
        fields={logFile={"int"},logLine={"int"},eventType={"text"},stamp={"text"},elapsed={"number","seconds"},
            eventKey={"text"},subsecond={"number"},amount={"int"},sourceName={"text"},targetName={"text"},ability={"text"},sourceRole={"text"},targetRole={"text"},
            environmentCause={"text"}}},
    farm_values={types={},external="OmniView_CombatLog",separate="OmniView_FarmValues",global="OmniViewFarmValues",label={"Farmwert und Erlös","Farm value and proceeds"},unit="count",
        fields={item={"int"},map={"int"},x={"number"},y={"number"},quantity={"int","count"},soldQuantity={"int","count"},
            openSaleQuantity={"int","count"},pricedSaleQuantity={"int","count"},historicalMarket={"number","copper"},
            observedNet={"number","copper"},assumedReturnQuantity={"int","count"},actor={"int"}}},
    combat_deaths={types={},external="OmniView_CombatLog",label={"Tode laut Kampflog","Deaths from the combat log"},unit="count",
        fields={x={"number"},y={"number"},killer={"text"},killerType={"text"},spell={"text"},melee={"bool"},amount={"int"},overkill={"int"},map={"int"},zone={"text"},instanceName={"text"},actor={"int"}}},
    combat_sessions={types={},external="OmniView_CombatLog",label={"Kampflog je Sitzung","Combat log per session"},unit="count",
        fields={done={"int"},taken={"int"},healed={"int"},kills={"int"},deaths={"int"},seconds={"int","seconds"},actor={"int"}}},
    -- R4-39 (owner 13.12.2026): every minute with combat of all past sessions (damage done/taken, healing,
    -- kills, deaths), e.g. "damage per minute ever" or "yesterday minute by minute"
    combat_minutes={types={},external="OmniView_CombatLog",label={"Kampflog je Minute","Combat log per minute"},unit="count",
        fields={done={"int"},taken={"int"},healed={"int"},kills={"int"},deaths={"int"},map={"int"},zone={"text"},instanceName={"text"},actor={"int"}}},
    -- QA-028: the own group per minute (the player and other group members, own pets count for the player)
    combat_group={types={},external="OmniView_CombatLog",label={"Schaden und Heilung je Spieler (Kampflog)","Damage and healing by player (combat log)"},unit="count",
        fields={player={"text"},own={"bool"},damage={"int"},healing={"int"},petDamage={"int"},map={"int"},zone={"text"},instanceName={"text"},actor={"int"}}},
}

-- R2-11: one raw source per catalog type ("raw:<type>", e.g. raw:loot.roll) with every scalar field
-- of the journal schema, so nothing the journal records is out of reach of filters and groups.
-- While indexing only the sequence numbers are kept; the records of a raw source are read from the
-- journal (and OmniView_History) the first time a query uses it, then kept and extended live.
P.RAW="raw:"
local RAW_TYPES={int="int",ref="int",number="number",text="text",bool="bool"}
P.rawFieldRevision=0
local RAW_RESERVED={t=true,seq=true,actor=true,session=true}
-- R4-189: "list:<type>" has one record per entry of the recorded lists (Workspace/Entries.lua)
local E=ns.WorkspaceEntries
P.LIST=E.LIST
function P.isList(id) return type(id)=="string" and id:sub(1,#P.LIST)==P.LIST end
function P.isRaw(id) return type(id)=="string" and (id:sub(1,#P.RAW)==P.RAW or P.isList(id)) end
-- the source whose journal rows feed this one
local function feedOf(id)
    local src=P.sources[id]
    return src and (src.listOf or src.feed) or id
end
-- R4-224: sources with very many rows that are rarely shown. Their rows are kept as text (Workspace/Packed.lua) and
-- opened like the raw sources: only when something shows them, only as far back as needed, and closed again later.
local K=ns.WorkspacePacked
local SHELF={
    players={"t","seq","actor","session","guid","name","faction","class","race","sex","level","guild","map","x","y"},
    action_slots={"t","seq","actor","session","slot","actionKind","actionID","spell","trigger"},
    craft_materials={"t","seq","actor","session","recipe","itemID","item","slot","required","quantity",
        "optionCount","craftSeq","actionSeq","slotCount","capturedSlots"},
    key_bindings={"t","seq","actor","session","key","command","bound","complete"},
    auras={"t","seq","actor","session","state","spell","harmful","stacks","duration","endsAt"},
}
P.SHELF=SHELF
local listsOf={}
for _,id in ipairs({"attackers","fight_spells","fight_stats"}) do
    local src=P.sources[id]
    src.id=id
    src.query="C_DamageMeter.GetCombatSession"..src.meter.."FromID"
    src.feed=P.RAW.."st."..src.query
    listsOf[src.feed]=listsOf[src.feed] or {}
    table.insert(listsOf[src.feed],id)
end
-- read from the journal only when something shows it
local function onDemand(id)
    local src=P.sources[id]
    return src and src.meter~=nil or P.isRaw(id)
end
-- K06, S02, S03 (Paket 4b): time spans derived from any row source, as a source of their own.
--   spans|next|SOURCE|BY             each record (a snapshot of the same time) lasts until the next one (of the
--                                    same BY value), e.g. the equipment state until the next equipment change
--   spans|pair|SOURCE|BY|FIELD|A|B   from a record with FIELD = A to the next with FIELD = B (same BY value),
--                                    e.g. group membership from "joined" to "left"
--   spans|gap|SOURCE|BY|SECONDS      records of the same BY value no further apart than SECONDS form one span,
--                                    e.g. sightings of one player
-- A span never crosses a session: one still open ends with the session ("open" = true). BY may be empty.
P.SPANS="spans|"
P.SPAN_RULES={next=true,pair=true,gap=true}
function P.isSpans(id) return type(id)=="string" and id:sub(1,#P.SPANS)==P.SPANS end
local function splitBar(id)
    local out={}
    for part in (id.."|"):gmatch("([^|]*)|") do out[#out+1]=part end
    return out
end
function P.spanSpec(id)
    if not P.isSpans(id) then return nil end
    local p=splitBar(id)
    local spec={rule=p[2],base=p[3],by=p[4]~="" and p[4] or nil}
    if not P.SPAN_RULES[spec.rule] or type(spec.base)~="string" or spec.base=="" then return nil end
    if spec.rule=="next" and #p~=4 then return nil end
    if spec.rule=="pair" then
        if #p~=7 or p[5]=="" or p[6]=="" or p[7]=="" or p[6]==p[7] then return nil end
        spec.field,spec.on,spec.off=p[5],p[6],p[7]
    end
    if spec.rule=="gap" then
        local n=tonumber(p[5])
        if #p~=5 or not n or n~=math.floor(n) or n<1 or n>86400 then return nil end
        spec.gap=n
    end
    return spec
end
function P.spanId(spec)
    local parts={"spans",spec.rule,spec.base,spec.by or ""}
    if spec.rule=="pair" then parts[5],parts[6],parts[7]=spec.field,tostring(spec.on),tostring(spec.off) end
    if spec.rule=="gap" then parts[5]=tostring(spec.gap) end
    return table.concat(parts,"|")
end
local SPAN_EXCLUDED={activity=true,combat_time=true,span_time=true,movement=true}
-- Defines the source on first use (like raw sources); nil when the id is not valid.
function P.defineSpans(id)
    if P.sources[id] then return P.sources[id] end
    local spec=P.spanSpec(id)
    if not spec or SPAN_EXCLUDED[spec.base] or P.isSpans(spec.base) then return nil end
    if P.isRaw(spec.base) and not P.sources[spec.base] then P.syncRaw() end
    local base=P.sources[spec.base]
    if not base or base.external then return nil end
    local fields={}
    for k,meta in pairs(base.fields) do fields[k]=meta end
    if spec.by and not (fields[spec.by] or spec.by=="actor") then return nil end
    if spec.field and not fields[spec.field] then return nil end
    fields.start,fields.seconds,fields.count,fields.open={"int"},{"int","seconds"},{"int"},{"bool"}
    local de,en=base.label[1],base.label[2]
    P.sources[id]={types=base.types,derived=spec,unit="count",fields=fields,
        label={"Zeitspannen aus „"..de.."“","Time spans of \""..en.."\""}}
    return P.sources[id]
end
-- end of each session (per actor): the last active moment, at least the last record of the base source
local function sessionEnds(list)
    local ends={}
    local function note(actor,session,t)
        if session==nil then return end
        local k=tostring(actor).."\0"..tostring(session)
        if not ends[k] or t>ends[k] then ends[k]=t end
    end
    for _,sp in ipairs(P.state.spans or {}) do note(sp.actor,sp.session,sp.stop) end
    for _,r in ipairs(list) do note(r.actor,r.session,r.t) end
    return function(actor,session,fallback)
        return ends[tostring(actor).."\0"..tostring(session)] or fallback
    end
end
local spanCache={}
local function buildSpans(id,spec)
    local list=P.records(spec.base) or {}
    local stamp=P.state.version..":"..#list
    local hit=spanCache[id]
    if hit and hit.stamp==stamp then return hit.list end
    local sorted={}
    for i,r in ipairs(list) do if type(r.t)=="number" then sorted[#sorted+1]=r end end
    table.sort(sorted,function(a,b) if a.t~=b.t then return a.t<b.t end return (a.seq or 0)<(b.seq or 0) end)
    local endOf=sessionEnds(sorted)
    local parts,order={},{}
    for _,r in ipairs(sorted) do
        local k=tostring(r.actor).."\0"..(spec.by and tostring(r[spec.by]) or "")
        if not parts[k] then parts[k]={}; order[#order+1]=k end
        table.insert(parts[k],r)
    end
    local out={}
    local function emit(first,stop,count,open)
        local rec={}
        for k,v in pairs(first) do rec[k]=v end
        rec.start,rec.t=first.t,math.max(first.t,stop)
        rec.seconds,rec.count,rec.open=rec.t-rec.start,count,open
        out[#out+1]=rec
    end
    for _,k in ipairs(order) do
        local rows=parts[k]
        if spec.rule=="next" then
            local i=1
            while i<=#rows do
                local first,j=rows[i],i
                while j<#rows and rows[j+1].t==first.t do j=j+1 end
                local nxt=rows[j+1]
                if nxt and nxt.session==first.session then emit(first,nxt.t,j-i+1,false)
                else emit(first,endOf(first.actor,first.session,first.t),j-i+1,true) end
                i=j+1
            end
        elseif spec.rule=="pair" then
            local open
            for _,r in ipairs(rows) do
                local v=r[spec.field]
                if v~=nil then v=tostring(v) end
                if open and r.session~=open.session then
                    emit(open,endOf(open.actor,open.session,open.t),1,true); open=nil
                end
                if v==spec.on and not open then open=r
                elseif v==spec.off and open then emit(open,r.t,1,false); open=nil end
            end
            if open then emit(open,endOf(open.actor,open.session,open.t),1,true) end
        else
            local first,last,count
            for _,r in ipairs(rows) do
                if first and r.session==first.session and r.t-last.t<=spec.gap then
                    last,count=r,count+1
                else
                    if first then emit(first,last.t,count,false) end
                    first,last,count=r,r,1
                end
            end
            if first then emit(first,last.t,count,false) end
        end
    end
    table.sort(out,function(a,b) return a.start<b.start end)
    spanCache[id]={stamp=stamp,list=out}
    return out
end
local function rawUnit(kind,name)
    local C=ns.Catalog
    local f=C and C.field(kind,name)
    if f and f==C.fields.money then return "copper" end
    if f and f==C.fields.seconds then return "seconds" end
end
local function luaType(v)
    local t=type(v)
    if t=="number" then return v==math.floor(v) and "int" or "number" end
    if t=="string" then return "text" end
    if t=="boolean" then return "bool" end
end
-- Creates or extends the raw source of a journal key (type@version). schema: store schema or nil.
-- R4-189: whatever the client reported with a remaining time also has the point in time when it ends ("endsAt"),
-- in one unit for all, so a countdown needs no knowledge of milliseconds, days or texts.
local function moment(v)
    local y,m,d,h,mi=tostring(v or ""):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)[T ]?(%d*):?(%d*)")
    if not y then return nil end
    local ok,at=pcall(time or os.time,{year=tonumber(y),month=tonumber(m),day=tonumber(d),hour=tonumber(h) or 0,min=tonumber(mi) or 0,sec=0})
    return ok and type(at)=="number" and at or nil
end
-- rows about one person each (first sight, change, left): "current" marks the newest row of everybody who is still
-- in. Each session begins with everybody again.
P.MEMBERS={["group.member"]=true,["guild.member"]=true,["friend.member"]=true}
local function member(rec,kind)
    local who=kind.."\0"..tostring(rec.actor)
    local all=P.state.members[who]
    if not all then all={rows={}}; P.state.members[who]=all end
    if all.session~=rec.session then
        for _,old in pairs(all.rows) do old.current=false end
        all.rows,all.session={},rec.session
    end
    local old=rec.guid and all.rows[rec.guid] or rec.name and all.rows[rec.name]
    if old then
        old.current=false
        if old.guid then all.rows[old.guid]=nil end
        if old.name then all.rows[old.name]=nil end
        rec.name=rec.name or old.name
    end
    rec.current=rec.state~="left"
    if rec.current then
        if rec.guid then all.rows[rec.guid]=rec end
        if rec.name then all.rows[rec.name]=rec end
    end
end
P.MOMENTS={
    ["cooldown.start"]={endsAt=function(r) return r.remaining and r.t+math.floor(r.remaining/1000+0.5) or r.duration and r.t+math.floor(r.duration/1000+0.5) end},
    ["player.aura"]={endsAt=function(r) return r.state=="removed" and r.t or r.remaining and r.t+math.floor(r.remaining/1000+0.5) or nil end},
    ["economy.mail"]={endsAt=function(r) return r.days and r.t+math.floor(r.days*86400) or nil end},
    ["economy.auction"]={endsAt=function(r)
        if r.state=="absent-from-complete-list" or r.state=="cancelled" then return r.t end
        return r.seconds and r.t+r.seconds or nil
    end},
    ["loot.roll"]={endsAt=function(r) return r.seconds and r.t+r.seconds or nil end},
    ["world.holiday"]={startsAt=function(r) return moment(r.starts) end,endsAt=function(r) return moment(r.ends) end},
}
local function rawSource(key,schema)
    local C=ns.Catalog
    local kind=C and C.kind(key)
    local entry=kind and C.types[kind]
    if not entry then return nil end
    local id=P.RAW..kind
    local src=P.sources[id]
    if not src then
        src={types={},label={entry.de,entry.en},unit="count",fields={},raw=kind,category=entry.category}
        P.sources[id]=src
    end
    local known=false
    for _,k in ipairs(src.types) do if k==key then known=true; break end end
    if not known then src.types[#src.types+1]=key end
    for _,f in ipairs(type(schema)=="table" and schema.fields or {}) do
        local t=RAW_TYPES[f.kind]
        if t and not RAW_RESERVED[f.name] and not src.fields[f.name] then
            src.fields[f.name]={t,rawUnit(kind,f.name)}
            P.rawFieldRevision=P.rawFieldRevision+1
        end
    end
    if kind=="chat.message" and not src.fields.chatName then src.fields.chatName={"text"} end -- R4-75, see rawRecord
    if P.MEMBERS[kind] then src.fields.current={"bool"} end
    for name in pairs(P.MOMENTS[kind] or {}) do src.fields[name]=src.fields[name] or {"int"} end
    if kind=="cooldown.start" then src.fields.spell,src.fields.itemID={"int"},{"int"} end -- "id" is one or the other
    for _,group in ipairs(E.groups(kind,schema) or {}) do
        local lid=P.LIST..kind..(group.id and "."..group.id or "")
        local lsrc=P.sources[lid]
        if not lsrc then
            local of={group.de or "Einträge",group.en or "entries"}
            lsrc={types=src.types,label={entry.de.." · "..of[1],entry.en.." · "..of[2]},unit="count",fields={},raw=kind,
                category=entry.category,listOf=id,entries=E.TYPES[kind],group=group}
            P.sources[lid]=lsrc
            listsOf[id]=listsOf[id] or {}
            table.insert(listsOf[id],lid)
        end
        for name,meta in pairs(E.fields(group,schema,src.fields)) do
            if name~="data" and not RAW_RESERVED[name] and not lsrc.fields[name] then
                lsrc.fields[name]={meta[1],meta[2] or rawUnit(kind,name)}
                P.rawFieldRevision=P.rawFieldRevision+1
            end
        end
    end
    return id
end
-- One record of a raw source; fields missing from the schema (older versions) are added by value type.
local function rawRecord(seq,fields,at,session,actor,src)
    local rec={t=at,seq=seq,actor=actor,session=session}
    for name,v in pairs(type(fields)=="table" and fields or {}) do
        local t=not RAW_RESERVED[name] and luaType(v)
        if t then
            rec[name]=v
            if src and not src.fields[name] then
                src.fields[name]={t,rawUnit(src.raw,name)}
                P.rawFieldRevision=P.rawFieldRevision+1
            end
        end
    end
    -- R4-75: chat by channel shows the channel's name ("2. Handel - Orgrimmar" -> "Handel"), the kind otherwise
    if src and src.raw=="chat.message" then
        local name=rec.channel=="channel" and type(rec.channelName)=="string" and
            rec.channelName:gsub("^%d+%.%s*",""):gsub("%s+%-%s+.*$","") or nil
        rec.chatName=(name and name~="") and name or rec.channel
        if not src.fields.chatName then src.fields.chatName={"text"} end
    end
    if src and src.raw=="economy.auction" and rec.auctionID then
        -- only the first row of an auction names its item
        local known=P.state.auctionItems
        if rec.itemID then known[rec.auctionID]=rec.itemID else rec.itemID=known[rec.auctionID] end
    end
    if src and P.MEMBERS[src.raw] then member(rec,src.raw) end
    for name,of in pairs(src and P.MOMENTS[src.raw] or {}) do rec[name]=of(rec) end
    if src and src.raw=="cooldown.start" then
        if rec.kind=="spell" then rec.spell=rec.id elseif rec.kind=="item" then rec.itemID=rec.id end
    end
    return rec
end

-- R4-79 (owner 14.12.2026: "möglichst alle Sachen aufbereitet und strukturiert und verwertbar"): every
-- recorded game event (event.raw, event.block) and every asked state (state.raw) is its own source
-- "raw:ev.<EVENT>" / "raw:st.<query>" with one record per occurrence and one named, typed field per value.
-- Names and kinds come from Blizzard's documentation (Journal/ClientFields.lua); undocumented values are
-- v1, v2, … with the kind read from the value. A flattened table "{a=1,b=x}" also gives the fields
-- <name>_a and <name>_b, so its parts can be filtered, grouped and summed on their own.
local GENERIC={["event.raw@1"]="ev",["event.block@1"]="ev",["state.raw@1"]="st",["state.block@1"]="st",["combat.damagemeter@1"]="st",["combat.damagemeter@2"]="st"}
-- Block 30: event families are their own types in the event format
local EVENT_TYPES={"event.raw@1","event.block@1"}
for kind in pairs(ns.EventStream and ns.EventStream.FAMILY or {}) do GENERIC[kind]="ev"; EVENT_TYPES[#EVENT_TYPES+1]=kind end
-- R4-171 step 32.2: so are the state queries of each topic
local STATE_TYPES={"state.raw@1","state.block@1","combat.damagemeter@1","combat.damagemeter@2"}
for kind in pairs(ns.StateTopics and ns.StateTopics.kinds or {}) do GENERIC[kind]="st"; STATE_TYPES[#STATE_TYPES+1]=kind end
P.GENERIC_GROUPS={ev={"Spielereignisse","Game events"},st={"Spielzustände","Game states"}}
local function genericId(kind,f)
    local p=GENERIC[kind]
    if not p or type(f)~="table" then return end
    local name=p=="ev" and f.event or f.name
    if type(name)~="string" or name=="" then return end
    -- one source per query: "GetX(target)" and "GetX[3]" / "GetX[0,5]" are the fields unit, index, bag/slot
    local unit,index,id
    if p=="st" then
        local base,arg=name:match("^(.-)%[([^%[%]]+)%]$")
        if base then name,index=base,arg end
        local base3,i=name:match("^(.-)%{(%d+)%}$")
        if base3 then name,id=base3,tonumber(i) end
        local base2,u=name:match("^(.-)%((%a+)%)$")
        if base2 then name,unit=base2,u end
    end
    return P.RAW..p.."."..name,p,name,unit,index,id
end
-- R4-225: the same without unit, index and ID, remembered per plain name (the index asks this for every row).
local sourceIds={ev={},st={}}
local function genericSourceId(kind,f,name)
    local p=GENERIC[kind]
    if type(f)~="table" then return end
    name=name or p=="ev" and f.event or f.name
    if type(name)~="string" or name=="" then return end
    local id=sourceIds[p][name]
    if id then return id,p,name end
    if p=="ev" or not name:find("[%[{(]") then
        id=P.RAW..p.."."..name
        sourceIds[p][name]=id
        return id,p,name
    end
    local gid,_,base=genericId(kind,{name=name})
    return gid,p,base
end
local function fieldName(name)
    name=tostring(name):gsub("[^%w_]","_")
    if RAW_RESERVED[name] then name=name.."_" end
    return name
end
local KINDS={n="number",b="bool",t="text"}
local unitQueries={}
-- R4-224 (22.12.2026): about 4,800 of these sources exist from the start and took 13 to 15 MB, although a session
-- shows a handful of them. Names, groups and fields of a source are worked out when something first asks for them.
-- The name comes apart from the fields: lists of all sources need only the names.
local NAMES={label=true,groupKey=true,groupLabel=true}
local LAZY={fields=true,spec=true,alias=true,entryFields=true,unitQuery=true}
local function lazily(name,fill)
    return {__index=function(src,key)
        local work
        if NAMES[key] then work=rawget(src,"label")==nil and name
        elseif LAZY[key] then work=rawget(src,"fields")==nil and fill end
        if not work then return nil end
        work(src)
        return rawget(src,key)
    end}
end
local function documented(src)
    local CF=ns.ClientFields or {}
    return (src.generic=="ev" and CF.events or CF.calls or {})[src.genericName]
end
local genericFill=lazily(function(src)
    local p,name,spec=src.generic,src.genericName,documented(src)
    local de,en=p=="ev" and "Ereignis: " or "Zustand: ",p=="ev" and "Event: " or "State: "
    local W=ns.WorkspaceWords
    local say=function(lang) return W and W.source(name,p=="ev",lang) or name end
    src.label={de..say("de"),en..say("en")}
    src.groupKey=p..":"..(spec and spec[1] or "Other")
    src.groupLabel={(P.GENERIC_GROUPS[p][1]).." · "..(spec and spec[1] or (p=="st" and "Alte Abfragen" or "Sonstige")),
        (P.GENERIC_GROUPS[p][2]).." · "..(spec and spec[1] or (p=="st" and "Old queries" or "Other"))}
end,function(src)
    local p,name,spec=src.generic,src.genericName,documented(src)
    src.fields,src.spec={},{}
    for i=2,#(spec or {}) do
        local n,k=spec[i]:match("^(.-):(%a)$")
        if n then
            src.spec[i-1]={fieldName(n),k}
            local unit,choice=E.meaning((p=="ev" and "e:" or "c:")..name,n)
            src.fields[fieldName(n)]={KINDS[k] or "text",unit or P.unitOf(n,KINDS[k]),choice}
        end
    end
    -- R4-189: names of old queries the documentation leaves out; their numbered fields v1, v2, … stay valid
    if p=="st" and not spec then
        for i,v in ipairs(E.oldNames(name) or {}) do
            if not v[1]:match("^v%d+$") then
                src.spec[i]={fieldName(v[1]),v[2],old=true}
                src.fields[fieldName(v[1])]={KINDS[v[2]] or "text"}
                src.alias=src.alias or {}
                src.alias["v"..i]=fieldName(v[1])
            end
        end
    end
    -- R4-189: the parts of table answers are known from the documentation before the first answer
    local parts,entries=E.shape((p=="ev" and "e:" or "c:")..name)
    for path,meta in pairs(parts) do
        local n=fieldName(path)
        if not src.fields[n] then src.fields[n]={meta[1],meta[2] or P.unitOf(path,meta[1]),meta[3]} end
    end
    src.entryFields=entries
    if p=="st" then src.fields.reason={"text"}; src.fields.unit={"text"}; src.fields.index={"int"}; src.fields.askedFor={"text"}; src.fields.current={"bool"} end
    if p=="st" then
        -- one pass over the list instead of one per query (this was the whole cost of setting up the sources)
        if unitQueries.of~=ns.ClientGetters then
            unitQueries={of=ns.ClientGetters}
            for _,e in ipairs(ns.ClientGetters or {}) do if unitQueries[e[1]]==nil then unitQueries[e[1]]=e[2]==1 end end
        end
        src.unitQuery=unitQueries[name] or nil
    end
end)
local function genericSource(id,p,name)
    local src=P.sources[id]
    if src then return src end
    src=setmetatable({types=p=="ev" and EVENT_TYPES or STATE_TYPES,unit="count",generic=p,genericName=name},genericFill)
    local _,entries=E.shape((p=="ev" and "e:" or "c:")..name)
    P.sources[id]=src
    if entries then P.genericList(id) end
    return src
end
local listFill=lazily(function(src)
    local base=P.sources[src.listOf]
    src.label={base.label[1].." · Einträge",base.label[2].." · entries"}
    src.groupKey,src.groupLabel=base.groupKey,base.groupLabel
end,function(src)
    local base=P.sources[src.listOf]
    src.fields={}
    for _,v in pairs(base.spec) do src.fields[v[1]]=base.fields[v[1]] end
    src.unitQuery=base.unitQuery
    for path,meta in pairs(base.entryFields or {}) do src.fields[fieldName(path)]={meta[1],meta[2] or P.unitOf(path,meta[1]),meta[3]} end
    for name,t in pairs({list="text",entry="int",parent="int",key="text",keyID="int",current="bool"}) do src.fields[name]={t} end
    if base.generic=="st" then src.fields.reason,src.fields.unit,src.fields.index,src.fields.askedFor={"text"},{"text"},{"int"},{"text"} end
end)
-- R4-189: the source of the list entries inside the answers of a query or event ("list:st.<query>")
function P.genericList(id)
    local base=P.sources[id]
    if not base or not base.generic then return nil end
    local lid=P.LIST..id:sub(#P.RAW+1)
    if P.sources[lid] then return P.sources[lid] end
    local src=setmetatable({types=base.types,unit="count",generic=base.generic,genericName=base.genericName,listOf=id},listFill)
    P.sources[lid]=src
    listsOf[id]=listsOf[id] or {}
    table.insert(listsOf[id],lid)
    P.state.records[lid]=P.state.records[lid] or {}
    P.rawFieldRevision=P.rawFieldRevision+1
    return src
end
-- The names of all sources cost about a tenth of a second the first time a list shows them. Once the window is open they
-- are worked out ahead, about 1 ms per frame, so that opening the library does not stutter.
function P.nameSources()
    local timer=C_Timer and type(C_Timer.After)=="function" and C_Timer.After
    local now=type(debugprofilestop)=="function" and debugprofilestop
    if P.naming or not timer or not now then return end
    P.naming=true
    local ids,i={},0
    for id,src in pairs(P.sources) do if src.generic and rawget(src,"label")==nil then ids[#ids+1]=id end end
    local function tick()
        local till=P.stopAt(1)
        repeat
            i=i+1
            local src=ids[i] and P.sources[ids[i]]
            local _=src and src.label
        until i>=#ids or now()>=till
        if i<#ids then P.later(tick,"names") else P.naming=nil end
    end
    P.later(tick,"names")
end
local function inferred(text)
    if text=="true" then return true,"bool" end
    if text=="false" then return false,"bool" end
    local n=tonumber(text)
    if n then return n,"number" end
    return text,"text"
end
local function typedValue(text,k)
    if type(text)~="string" or text=="<nil>" or text=="<secret>" then return nil end
    if k=="n" then local n=tonumber(text); return n,"number" end
    if k=="b" then if text=="true" then return true,"bool" elseif text=="false" then return false,"bool" end return nil end
    if k=="t" then return text,"text" end
    return inferred(text)
end
-- R4-189: a value in the kind its field has (the first value seen decides where nothing is documented)
P.MAX_PARTS=300
local function setPart(src,rec,name,text)
    if text=="<nil>" or text=="<secret>" then return end
    local v,t=inferred(text)
    if v==nil then return end
    local meta=src.fields[name]
    if not meta then
        src.partCount=(src.partCount or 0)+1
        if src.partCount>P.MAX_PARTS then return end
        src.fields[name]={t,P.unitOf(name,t)}
        P.rawFieldRevision=P.rawFieldRevision+1
    elseif meta[1]=="text" then v=text
    elseif meta[1]=="bool" then
        if v==1 or v==0 then v=v==1 elseif t~="bool" then return end
    elseif t~="number" then return end
    rec[name]=v
end
-- A flattened table "{a=1,b.{x=2},c=y}" (StateStream/EventStream format) gives <name>_a, <name>_b_x and <name>_c;
-- the entries of its lists are the records of the "list:" source.
local function setField(src,rec,name,text,k)
    local v,t=typedValue(text,k)
    if v==nil then return end
    rec[name]=v
    if not src.fields[name] then src.fields[name]={t,P.unitOf(name,t)} end
    if t=="text" and text:sub(1,1)=="{" then
        local tree=E.tree(text)
        if tree then
            if not src.listSeen and src.generic and not src.listOf then
                E.eachList(tree,name,function() src.listSeen=true end)
                if src.listSeen then P.genericList(P.RAW..src.generic.."."..src.genericName) end
            end
            if not tree.list then E.flatten(tree,name,function(path,part) setPart(src,rec,fieldName(path),part) end) end
        end
    end
end
local function genericRecord(src,list,values,at,seq,session,actor)
    local rec={t=at,seq=seq,actor=actor,session=session}
    if values and ns.StateStream then values=ns.StateStream.join(values) end
    for i,text in ipairs(values or {}) do
        local spec=src.spec[i]
        if spec and spec.old then
            setField(src,rec,"v"..i,text)
            setPart(src,rec,spec[1],text)
        else setField(src,rec,spec and spec[1] or "v"..i,text,spec and spec[2]) end
    end
    if list.answers then list.answers[rec]=values end
    list[#list+1]=rec
    return rec
end
local function split(text)
    local values,from={},1
    while true do
        local a,b=text:find("\31",from,true)
        if not a then values[#values+1]=text:sub(from); break end
        values[#values+1]=text:sub(from,a-1)
        from=b+1
    end
    return values
end
local REASONS={f="first",e="event",[""]="change"}
-- Every answer of a state.block (format: Journal/StateStream.lua) as fn(name,values,at,reason); base limits it
-- to one query.
function P.stateRows(f,base,fn)
    if type(f.data)~="string" or type(f.names)~="table" then return end
    local at,cache,dict=tonumber(f.epoch) or 0,{},f.dict or {}
    for dt,q,a,flag,arg in f.data:gmatch("(%d+)%.(%d+)%.(%d+)(%l?)([^;]*)") do
        at=at+tonumber(dt)
        local name=f.names[tonumber(q)]
        if name and (base==nil or name==base) then
            local values=cache[a]
            if values==nil then
                local text=dict[tonumber(a)]
                -- a running clock (Journal/StateStream.lua, CLOCKS) depends on the time of the row
                local runs=type(text)=="string" and text:find("\5",1,true)
                if runs and ns.StateStream then text=ns.StateStream.unclock(text,at) end
                values=type(text)=="string" and split(text) or {}
                if not runs then cache[a]=values end
            end
            fn(name..arg,values,at,REASONS[flag])
        end
    end
end
-- Values of the full row a "same:" reference means. R4-171: merging two journals before 19.12.2026 moved all rows but
-- not the number inside this text. The row meant is the latest earlier full answer of that query; the distance found
-- once holds for the whole merged part, so it is tried first.
local sameShift,sameMissed=0,0
function P.sameAnswer(seq,query,ref)
    local view=P.state and P.state.view or (ns.ReloadedJournal and ns.ReloadedJournal.store)
    if not view then return end
    local function at(n)
        if n<1 or n>=seq or seq-n>4000 then return end
        local row=view:Get(n)
        local f=row and row.fields
        return f and f.name==query and f.values or nil
    end
    local values=at(ref) or at(ref+sameShift)
    if values then return values end
    if sameMissed>=5 then return end -- the rows meant are gone (archived): no long search for each of them
    for n=seq-1,math.max(1,seq-4000),-1 do
        values=at(n)
        if values then sameShift,sameMissed=n-ref,0; return values end
    end
    sameMissed=sameMissed+1
end
-- R4-171: a row of combat.damagemeter@2 holds only what changed; the reader puts the whole answer together again
local meterReader,meterView
function P.meterText(seq,f)
    local view=P.state and P.state.view or (ns.ReloadedJournal and ns.ReloadedJournal.store)
    if not view or not ns.MeterFormat then return end
    if meterView~=view or not meterReader then
        meterView=view
        meterReader=ns.MeterFormat.reader(function(at)
            local row=view:Get(at)
            return row and row.fields
        end)
    end
    return meterReader(seq,f)
end
-- Appends the records of one journal row of a generic source to list.
local genericDecode
-- R4-189: one record per entry of every list inside the answers of this row
local COPIED={"t","seq","actor","session","reason","unit","index","id","bag","slot","current"}
local function genericEntries(src,list,seq,kind,f,at,session,actor)
    local base=P.sources[src.listOf]
    local answers=E.stateOf(list)
    local found={answers={}}
    genericDecode(base,found,seq,kind,f,at,session,actor)
    for _,rec in ipairs(found) do
        local entries={}
        for i,text in ipairs(found.answers[rec] or {}) do
            local tree=E.tree(text)
            local spec=base.spec[i]
            if tree then E.eachList(tree,spec and spec[1] or "v"..i,function(path,n,key,element,parent)
                local e={list=fieldName(path),entry=n,parent=parent}
                for _,k in ipairs(COPIED) do e[k]=rec[k] end
                for _,v in pairs(base.spec) do if not base.fields[v[1]] or rec[v[1]]~=nil and tostring(rec[v[1]]):sub(1,1)~="{" then e[v[1]]=rec[v[1]] end end
                if key~=n then e.key=tostring(key); e.keyID=type(key)=="number" and key==math.floor(key) and key or nil end
                if type(element)~="table" then setPart(src,e,"value",element)
                elseif not element.list then E.flatten(element,nil,function(p,part) setPart(src,e,fieldName(p),part) end) end
                if e.bag and not src.fields.bag then src.fields.bag,src.fields.slot={"int"},{"int"} end
                if e.id and not src.fields.id then src.fields.id={"int"} end
                entries[#entries+1]=e
                list[#list+1]=e
            end) end
        end
        if GENERIC[kind]=="st" then
            local key=table.concat({tostring(actor),tostring(rec.unit),tostring(rec.index),tostring(rec.id),tostring(rec.bag),tostring(rec.slot)},"\31")
            for _,e in ipairs(answers[key] or {}) do e.current=false end
            for _,e in ipairs(entries) do e.current=true end
            answers[key]=entries
        end
    end
end
-- R4-220: the client names a class by number (journal) or by code such as "WARRIOR" (damage meter)
local CLASS_OF={WARRIOR=1,PALADIN=2,HUNTER=3,ROGUE=4,PRIEST=5,DEATHKNIGHT=6,SHAMAN=7,MAGE=8,WARLOCK=9,MONK=10,DRUID=11}
P.CLASS_CODE=CLASS_OF
local METER_FIELDS={"meterKind","name","class","level","isPlayer","isPet","own","npc","spell","damage","amount","seconds"}
-- R4-220: attackers, fight_spells and fight_stats from the answers about one finished fight. The same fight is
-- answered several times (while the client completes it, and again after /reload); its rows are then replaced.
local METER_KIND={[0]="damage",[2]="healing",[4]="absorb",[5]="interrupt",[6]="dispel",[7]="taken",[8]="avoidable",[9]="death",[10]="enemy_taken"}
local OWN_KIND={[0]=true,[2]=true,[4]=true,[5]=true,[6]=true}
local function plainText(v) return type(v)=="string" and v~="" and v~="<secret>" and v~="<nil>" and v or nil end
local function sameFight(old,rows,seconds,session)
    if #rows<#old.rows then return false end
    if old.session==session then
        if old.seconds and seconds and seconds<old.seconds-0.05 then return false end
    elseif old.seconds and seconds then
        if math.abs(seconds-old.seconds)>0.05 then return false end
    elseif #rows~=#old.rows then return false end
    local amount=rows[1] and rows[1].damage and "damage" or "amount"
    local now={}
    for _,r in ipairs(rows) do local k=tostring(r.spell or r.npc or r.name); now[k]=(now[k] or 0)+r[amount] end
    for _,r in ipairs(old.rows) do local k=tostring(r.spell or r.npc or r.name); now[k]=(now[k] or -1)-r[amount] end
    for _,left in pairs(now) do if left<0 or old.session~=session and not (old.seconds and seconds) and left>0 then return false end end
    return true
end
local function meterDecode(id,src,list,seq,kind,f,at,session,actor)
    if type(f.data)=="string" and kind~="combat.damagemeter@2" then
        P.stateRows(f,src.query,function(name,values,when,reason)
            meterDecode(id,src,list,seq,"state.raw@1",{name=name,values=values,reason=reason},when,session,actor)
        end)
        return
    end
    local number,what,who=tostring(f.name):match("%[(%d+),(%d+),?(.-)%]$")
    what=tonumber(what)
    if not what or not METER_KIND[what] then return end
    local s=P.state
    if src.meter=="Source" then
        -- only the breakdown of an own character
        local owner=s.ownGuid[who]
        if not owner or (id=="attackers")~=(what==7) or id=="fight_spells" and not OWN_KIND[what] then return end
        actor=owner
    end
    local values=f.values
    if kind=="combat.damagemeter@2" then
        local text=P.meterText(seq,f)
        values=text and {text} or nil
    elseif values==nil and type(f.reason)=="string" then
        local query,ref=f.reason:match("^same:(.+)@(%d+)$")
        values=ref and P.sameAnswer(seq,query,tonumber(ref)) or nil
    end
    if values and ns.StateStream then values=ns.StateStream.join(values) end
    local tree=values and type(values[1])=="string" and E.tree(values[1])
    if not tree then return end
    local seconds,entries=tonumber(f.seconds),nil
    for _,kv in ipairs(tree) do
        if kv[1]=="durationSeconds" then seconds=seconds or tonumber(kv[2])
        elseif (kv[1]=="combatSpells" or kv[1]=="combatSources") and type(kv[2])=="table" then entries=kv[2] end
    end
    local rows={}
    for _,kv in ipairs(entries or {}) do
        local e={}
        if type(kv[2])=="table" then E.flatten(kv[2],nil,function(path,v) e[path]=v end) end
        local amount=tonumber(e.totalAmount)
        if what==9 then amount=1 end
        if amount then
            local r={seconds=seconds}
            if src.meter=="Source" then
                r.spell=tonumber(e.spellID)
                if id=="attackers" then
                    r.damage=amount
                    r.name=plainText(e.combatSpellDetails_unitName) or plainText(e.creatureName)
                    r.class=CLASS_OF[e.combatSpellDetails_unitClassFilename]
                    r.isPet=e.combatSpellDetails_isPet=="true"
                    -- creatures can carry a class as well; only players are neither creature nor pet
                    r.isPlayer=r.class~=nil and e.combatSpellDetails_isMob~="true" and not r.isPet
                else r.amount=amount end
            else
                r.amount,r.name,r.own=amount,plainText(e.name),e.isLocalPlayer=="true"
                r.npc=tonumber(e.sourceCreatureID)
                if r.npc==0 then r.npc=nil end
                r.class=CLASS_OF[e.classFilename]
            end
            if id~="attackers" then r.meterKind=METER_KIND[what] end
            local known=r.name and not r.npc and s.playerNames[r.name]
            if known then
                r.class=r.class or known.class
                if id=="attackers" and r.isPlayer then r.level=known.level end
            end
            rows[#rows+1]=r
        end
    end
    local state=E.stateOf(list)
    local key=tostring(actor)..":"..number..","..what
    local old=state[key]
    if not old and #rows==0 then return end
    if not old or not sameFight(old,rows,seconds,session) then
        if #rows==0 then return end
        old={rows={},session=session,at=at}
        state[key]=old
        -- "current": the newest fight of this character
        local newest=state[tostring(actor)]
        number=tonumber(number)
        if not newest or newest.number~=number or newest.session~=session then
            if not newest or newest.session~=session or number>newest.number then
                for _,r in ipairs(newest and newest.rows or {}) do r.current=false end
                newest={number=number,session=session,rows={},at=at}
                state[tostring(actor)]=newest
            else newest=nil end
        end
        old.newest=newest
    end
    old.seconds,old.session=seconds or old.seconds,session
    if old.boss==nil then
        local fight=tonumber(tostring(number)) or 0
        old.boss=P.fightBoss(actor,old.at,old.seconds,fight,session) or false
        local last=old.boss and state["boss:"..tostring(actor)]
        if old.boss and (not last or last.session~=session or fight>last.number) then
            for _,r in ipairs(last and last.rows or {}) do r.lastBoss=false end
            last={number=fight,session=session,rows={}}
            state["boss:"..tostring(actor)]=last
        end
        old.lastBoss=last and last.number==fight and last or nil
    end
    for i,r in ipairs(rows) do
        local rec=old.rows[i]
        if not rec then
            rec={t=old.at,seq=seq,actor=actor,session=session,current=false}
            old.rows[i],list[#list+1]=rec,rec
            local newest=old.newest
            if newest and state[tostring(actor)]==newest then rec.current=true; newest.rows[#newest.rows+1]=rec end
            rec.fight=newest and newest.at or old.at
            rec.boss,rec.lastBoss=old.boss or nil,false
            local last=old.lastBoss
            if last and state["boss:"..tostring(actor)]==last then rec.lastBoss=true; last.rows[#last.rows+1]=rec end
        end
        for _,k in ipairs(METER_FIELDS) do rec[k]=r[k] end
    end
end
-- R4-311: the boss a finished fight was about. The encounter lay inside the fight, and the first fight that covers it
-- keeps it: the next group of creatures right after the boss is a fight of its own.
function P.fightBoss(actor,at,seconds,number,session)
    local all=P.state.bosses[actor]
    for i=all and #all or 0,1,-1 do
        local b=all[i]
        if b.start<=at then
            if b.stop and b.stop<at-(seconds or 0)-2 then return end
            local fight=tostring(session)..":"..tostring(number)
            b.fight=b.fight or fight
            return b.fight==fight and b.name or nil
        end
    end
end
function genericDecode(src,list,seq,kind,f,at,session,actor)
    if src.meter then return meterDecode(src.id,src,list,seq,kind,f,at,session,actor) end
    if src.listOf then return genericEntries(src,list,seq,kind,f,at,session,actor) end
    if GENERIC[kind]=="st" and type(f.data)=="string" and kind~="combat.damagemeter@2" then
        P.stateRows(f,src.genericName,function(name,values,when,reason)
            genericDecode(src,list,seq,"state.raw@1",{name=name,values=values,reason=reason},when,session,actor)
        end)
    elseif kind=="event.raw@1" or (GENERIC[kind]=="ev" and kind~="event.block@1" and type(f.data)~="string") then
        genericRecord(src,list,f.args,at,seq,session,actor)
    elseif GENERIC[kind]=="st" then
        local values=f.values
        if kind=="combat.damagemeter@2" then
            local text=P.meterText(seq,f)
            values=text and {text} or nil
        end
        -- R4-159: "same:<query>@<seq>" carries no values; they are the ones of that full row
        local query,ref=nil,nil
        if values==nil and type(f.reason)=="string" then query,ref=f.reason:match("^same:(.+)@(%d+)$") end
        if ref then values=P.sameAnswer(seq,query,tonumber(ref)) end
        -- a running clock in an answer too long for a block
        if values and ns.StateStream and ns.StateStream.CLOCKS[src.genericName] then
            local plain={}
            for i,text in ipairs(ns.StateStream.join(values)) do plain[i]=ns.StateStream.unclock(text,at) end
            values=plain
        end
        local rec=genericRecord(src,list,values,at,seq,session,actor)
        rec.reason=f.reason
        local _,_,_,unit,index,id=genericId(kind,f)
        rec.unit=unit or (src.unitQuery and "player") or nil
        if id then rec.id=id; src.fields.id=src.fields.id or {"int"} end
        if index then
            local a,b=index:match("^(%-?%d+),(%d+)$")
            if a then
                rec.bag,rec.slot=tonumber(a),tonumber(b)
                src.fields.bag,src.fields.slot=src.fields.bag or {"int"},src.fields.slot or {"int"}
            else
                rec.index=tonumber(index)
                -- a name, e.g. of an add-on or a setting (before 22.12.2026 those with "_" were sources of their own)
                if not rec.index then rec.askedFor=index end
            end
        end
        -- R4-189: the newest answer to this very question (function and arguments) is the current state
        local newest,key=E.stateOf(list),tostring(actor).."\31"..tostring(f.name)
        if newest[key] then newest[key].current=false end
        rec.current,newest[key]=true,rec
    elseif GENERIC[kind]=="ev" and type(f.data)=="string" then
        local dict,cache,ms=f.dict or {},{},0
        local epoch=tonumber(f.epoch) or at
        for dt,i in f.data:gmatch("(%d+)%.(%d+)") do
            ms=ms+tonumber(dt)
            i=tonumber(i)
            local values=cache[i]
            if values==nil then
                values=i>0 and type(dict[i])=="string" and split(dict[i]) or {}
                cache[i]=values
            end
            genericRecord(src,list,values,epoch+math.floor(ms/1000),seq,session,actor)
        end
    end
end

-- QA-054: every journal row raised one counter, so in a crowd each display computed everything anew each
-- second. Now a row that only feeds its own source raises that source's counter; everything that may touch
-- older rows or several sources still raises the common one.
local function touch(s) s.version,s.common=s.version+1,s.common+1 end
-- kinds whose reader only appends to these sources (or keeps names for display) and never changes a row
local ISOLATED={["combat.unit@1"]={},["combat.player@1"]={},["combat.player@2"]={},["combat.presence@1"]={"players"},["player.cast@1"]={"key_use","gather"},["player.cast@2"]={"key_use","gather"},
    ["player.aura@1"]={"auras"},["movement.block@1"]={"movement"},["movement.block@2"]={"movement"}}
local COMPUTED={bag_items=true,activity=true,combat_time=true,span_time=true,intervals=true,dungeon_visits=true,own_entries=true}
-- A value that changes whenever the result of a query on this source can change; nil if only the overall
-- version says so (raw rows, time spans, computed durations, links to other sources).
function P.stamp(q)
    if q.joins or q.span or COMPUTED[q.source] or P.isSpans(q.source) then return nil end
    local s=P.state
    if onDemand(q.source) then
        -- R4-224: a source read from the journal changes with its own rows; before, every row of any kind had each such
        -- display worked out again.
        local src=P.sources[q.source]
        local seqs=src and not src.meter and q.source~="raw:movement.block" and not SHELF[q.source] and s.rawSeq[feedOf(q.source)]
        if not seqs then return nil end
        return s.generation..":"..s.common..":"..K.count(seqs)..":"..tostring(s.rawFrom[q.source])
    end
    return s.generation..":"..s.common..":"..(s.revision[q.source] or 0)
end

local logSelection={}
function P.setLogSelection(list)
    logSelection=list
    P.state.records.combat_events=list
    touch(P.state)
    if ns.WorkspaceQuery then ns.WorkspaceQuery.forget() end
end

function P.touch()
    touch(P.state)
    if ns.WorkspaceQuery then ns.WorkspaceQuery.forget() end
end

local generation=0
local function fresh()
    generation=generation+1
    local s={upto=0,first=nil,last=nil,version=0,common=0,revision={},generation=generation,visitCopies={},auctionItems={},standing={},worn={},questNow={},objectiveNow={},members={},records={},seen={},bodies={},killsByGuid={},killOrder={},npcNames={},sessions={},spans={},
        mailFrom={},mailSent={},mailOrder={},xp={},place={},own={},ownGuid={},duel={},bosses={},rollSeen={},dropBoss={},characters=ns.JournalStore.Characters(),bindings={},players={},playerNames={},lootAt={},lootXY={},lootXYOrder={},lootMoney={},lootOrder={},lootSrc={},lootSrcOrder={},questNames={},objectiveHave={},prices={},sellByItem={},craftByItem={},craftedItems={},craftedNames={},craftActions={},invoices={},invoiceOrder={},lootByItem={},lootByVariant={},classNames={},itemNames={},lootFish={},lootFishOrder={},lootAtOrder={},variants={},rawKey={},rawSeq={},rawUsed={},shelf={},rawRec={},rawFirst={},rawLast={},nowRows={},rawFrom={},rawJobs={},rawMissing={},segLast={},nameLevels={},units={},unitOrder={},npcLevels={},combatOpen={},interactions={},windows={},ammo={},ammoWait={},combatEnd={},castStart={},castTarget={},gatherLast={},stock={},samples={},claims={},pending={},traces={},talentPoints={},offers={},mails={},evidence={},signals={},building=false,ready=false}
    for id in pairs(P.sources) do s.records[id]={} end
    s.records.combat_events=logSelection
    s.records.combat_time=s.records.combat_intervals
    return s
end
P.state=fresh()

local function store()
    local J=ns.ReloadedJournal
    return J and J.store
end

-- M11: rows 1..base left the game file; OmniView_History (Workspace/History.lua) may still hold them. The
-- readers get a view whose Get answers those rows from the history and every other row from the store.
local function rows(st)
    local H=ns.WorkspaceHistory
    -- 22.12.2026: everything the history holds is read from there, also rows still in the game file. The game removes
    -- those about 20 s after the login, often while the index is being built: before, rows not yet indexed by then were
    -- missing until the next /reload, and two whole volumes (47 MB) were opened for the rows they refer to.
    local covered=H and H.through(st.data.stream) or 0
    -- a history that does not fit this file (see Offload.lua, "mismatch") counts only for rows the file no longer has
    if covered>st.size or H and H.differs then covered=math.min(covered,st.base) end
    if covered<=0 then return st,0,1 end
    local first=H.first()
    local view=setmetatable({},{__index=st})
    function view:Get(seq,headerOnly,light)
        if type(seq)=="number" and seq>=first and seq<=covered then
            local row,reason,head=H.Get(seq,headerOnly,light)
            if row or reason and seq<=st.base then return row,reason,head end
        end
        return st:Get(seq)
    end
    local function old(seq) return seq>=first and seq<=covered end
    function view:NeedsDecode(seq,full,light)
        if light and old(seq) then return H.NeedsLight(seq) end
        if old(seq) then return H.NeedsDecode(seq,full) end
        return st:NeedsDecode(seq)
    end
    function view:Prefetch(seq,pause,full,light)
        if light and old(seq) then return H.PrefetchLight(seq,pause) end
        if old(seq) then return H.Prefetch(seq,pause,full) end
        return st:Prefetch(seq,pause)
    end
    return view,covered,first
end
P.rows=rows

-- Fetch the original link only when a display needs it. Keep the provider index light.
function P.itemLink(item,variant)
    local st=variant and store()
    if not st then return nil end
    local source=rows(st)
    local row=source:Get(variant)
    local f=row and row.type=="item.variant@1" and row.fields
    if f and f.itemID==item and type(f.link)=="string" and f.link~="" then return f.link end
end

-- evidence: the session recorded loot money messages; signals: loot windows and kills per session
local function evidence(session)
    if session then P.state.evidence[session]=true end
end
local function signal(session,at)
    if not session then return end
    local list=P.state.signals[session]
    if not list then list={}; P.state.signals[session]=list end
    list[#list+1]=at
end

local function push(id,rec)
    rec.actor,rec.session=P.state.actor,rec.session or P.state.questSession
    local s=P.state
    local list=s.records[id]
    if SHELF[id] then
        local shelf=s.shelf[id]
        if not shelf then shelf=K.shelf(SHELF[id]); s.shelf[id]=shelf end
        K.put(shelf,rec)
        list=s.rawRec[id]
        if not list then return end
    end
    list[#list+1]=rec
end

-- Active time: the player's own actions of a session no further apart than IDLE seconds form one span.
-- R4-130 (14.12.2026, hint of an external AI, owner: top priority): only rows the player causes count.
-- Background rows (state.raw, event.raw, diag.*, auras running out, others nearby, standing-still
-- heartbeats of movement) arrive while AFK too and made an hour AFK "active" time, which falsified
-- every per-hour figure. Movement counts only when the player moved; chat only the player's own lines.
P.ACTIVE={["player.cast@1"]=true,["player.cast@2"]=true,["player.casttarget@1"]=true,["player.attack@1"]=true,["player.message@1"]=true,
    ["player.form@1"]=true,["player.combo@1"]=true,["player.xp@1"]=true,["cooldown.start@1"]=true,
    ["combat.kill@1"]=true,["combat.target@1"]=true,["combat.state@1"]=true,["combat.feedback@1"]=true,
    ["movement.edge@1"]=true,["item.action@1"]=true,["item.lootposition@1"]=true,["item.lootkind@1"]=true,
    ["item.lootsource@1"]=true,["loot.message@1"]=true,["loot.message@2"]=true,["loot.message@3"]=true,["loot.rollresult@1"]=true,
    ["loot.rollresult@2"]=true,["economy.delta@1"]=true,["economy.mail@1"]=true,["economy.trade@1"]=true,
    ["economy.interaction@1"]=true,["economy.receipt@1"]=true,["quest.state@1"]=true,["quest.objective@1"]=true,
    ["progress.change@1"]=true,["npc.gossip@1"]=true,["merchant.offer@1"]=true,["trainer.offer@1"]=true,
    ["auction.seen@1"]=true,["duel.state@1"]=true,["pvp.objective@1"]=true,["hardcore.death@1"]=true,
    ["group.readycheck@1"]=true,["social.request@1"]=true}
P.MOVED_YARDS=1
local function active(kind,fields,rec)
    if P.ACTIVE[kind] then return true end
    if kind=="movement.block@1" or kind=="movement.block@2" then return rec~=nil and (rec.yards or 0)>=P.MOVED_YARDS end
    if kind=="chat.message@1" then
        local own=P.playerGuid
        if own==nil and type(UnitGUID)=="function" then
            local ok,guid=pcall(UnitGUID,"player")
            if ok then
                local economy=ns.Economy
                if economy then own=economy.text(guid)
                elseif type(guid)=="string" then own=guid end
            end
        end
        return fields~=nil and own~=nil and fields.guid==own
    end
    return false
end
P.isActive=active
local function activity(at,session)
    local s=P.state
    local spans=s.spans
    local last=spans[#spans]
    local actor=s.actor
    if last and last.session==session and last.actor==actor and at>=last.stop and at-last.stop<=P.IDLE then
        last.stop=at
    elseif not last or at>last.stop or last.session~=session or last.actor~=actor then
        spans[#spans+1]={start=at,stop=at,session=session,actor=actor}
    end
end

local function unitName(st,ref)
    if type(ref)~="number" or not st then return nil end
    local ok,row=pcall(st.Get,st,ref)
    if ok and row and row.fields then return row.fields.name end
end

local readers={}
-- Ü1.65: a kill counts only with the player's part in it. PARTY_KILL credit (player, pet, own
-- flags, group) or loot rights on the dead unit (UnitIsTapDenied false). A death nearby without
-- that (unit-died near a city, a tapped creature) is not the player's kill.
local function credit(f)
    local k=f.killer
    -- same order as tools/kill_history.py: someone else's tap wins over a killing blow
    if f.tapDenied==true then return "foreign" end
    if k=="player" or k=="pet" or k=="mine" then return "own" end
    if k=="group" then return "group" end
    if f.tapDenied==false then return "tapped" end
    if k=="other" then return "foreign" end
    return "unknown"
end
P.credit=credit
local function remember(map,order,key,value,keep)
    if map[key]==nil then order[#order+1]=key end
    map[key]=value
    while #order>keep do map[table.remove(order,1)]=nil end
end
readers["combat.kill@1"]=function(seq,f,at,st,session)
    local s=P.state
    local c=credit(f)
    local guid=f.guid
    if guid then
        -- several signals for the same unit within DEDUPE seconds are one death; it counts once
        -- as soon as one of them shows the player's part
        local prev=s.seen[guid]
        if prev and at-prev.at<=P.DEDUPE and (prev.counted or c=="foreign" or c=="unknown") then return end
        s.seen[guid]={at=prev and at-prev.at<=P.DEDUPE and prev.at or at,counted=c~="foreign" and c~="unknown"}
    end
    if c=="foreign" or c=="unknown" then return end
    signal(session,at)
    local name=f.name
    if f.npc then
        name=name or s.npcNames[f.npc]
        if not name then
            name=unitName(st,f.unit)
            if name then s.npcNames[f.npc]=name end
        end
    end
    local u=guid and s.units[guid]
    local level=u and u.level or f.npc and s.npcLevels[f.npc]
    local own=s.xp[s.actor or 0]
    local rec={t=at,seq=seq,npc=f.npc,name=name,map=f.map,x=num(f.x),y=num(f.y),killer=f.killer,signal=f.signal,credit=c,isPlayer=type(guid)=="string" and guid:find("^Player%-")~=nil or false,
        targetLevel=level,levelDiff=level and own and own.level and level-own.level or nil,
        classification=u and u.classification,creatureType=u and u.creatureType}
    if s.lastKill then s.lastKill.lootRows=nil end
    s.previousKill,s.lastKill=s.lastKill,rec
    if guid then remember(s.killsByGuid,s.killOrder,guid,rec,2048) end
    push("kills",rec)
end

-- A precise creature source can be joined to a kill even if it has no quest. Quest progress
-- can arrive after the loot, so keep the rows of the latest candidate until it is resolved.
local function linkLootKill(rec,guid)
    local s=P.state
    local kill=s.killsByGuid[guid]
    if not kill or rec.t<kill.t then return end
    rec.killSeq=kill.seq
    rec.lootQuest,rec.lootQuestName=kill.lootQuest,kill.lootQuestName
    if not kill.lootQuest and kill==s.lastKill and rec.t-kill.t<=P.QUEST_KILL_WINDOW then
        local list=kill.lootRows or {}
        kill.lootRows=list
        list[#list+1]=rec
    end
end
-- Cause of a money change (rule of the owner, 11.12.2026: no gain may stay unknown). Evidence in
-- this order, as in tools/history_views.py:
--  1. the interaction open while the client reported the change (contexts of the delta row),
--  2. a receipt with the same signed amount within CLAIM seconds before or after (loot money message,
--     quest reward, repair, flight, trainer, buyback, vendor purchase, trade, mail money, auction),
--  3. an interaction window closed at most GRACE seconds before (loot money arriving after the window).
-- What is still open waits CLAIM seconds for a later receipt. Sessions recorded before OmniView wrote the
-- client's loot money messages (no such receipt in the whole session) are closed when the next session
-- starts: a gain within MODEL seconds of a loot window or kill becomes "loot-model" (inferred from the
-- pattern, labelled as such), any other change "early" (no evidence was recorded). Only a change in a
-- session with full evidence and without any match stays "unknown".
P.CAUSES={"merchant","auction","mail","trade","trainer","taxi","quest","loot","service","guildbank"}
P.CLAIM,P.GRACE,P.MODEL,P.MAILED=5,3,10,15
P.BOUGHT,P.BIDDING=900,3*86400
local RECEIPTS={["loot-money-message"]={1,"loot"},["loot-money-share"]={1,"loot"},["quest-reward"]={1,"quest"},
    ["repair-request"]={-1,"merchant"},["taxi-request"]={-1,"taxi"},["trainer-request"]={-1,"trainer"},
    ["vendor-buyback-added"]={1,"merchant"},["vendor-buyback-request"]={-1,"merchant"},
    ["service-talents"]={-1,"service"},["service-bankslot"]={-1,"service"},["service-stable"]={-1,"service"},
    ["service-charter"]={-1,"service"},["service-guildtab"]={-1,"service"},
    ["guildbank-deposit"]={-1,"guildbank"},["guildbank-withdraw"]={1,"guildbank"}}
-- receipts written after the money moved; all others are written when the player asks for it, before it moves
local AFTER={["loot-money-message"]=true,["loot-money-share"]=true,["quest-reward"]=true,["vendor-buyback-added"]=true}

local CAUSE_WORD={merchant=true,auction=true,mail=true,trade=true,trainer=true,taxi=true,quest=true,loot=true,["loot-model"]=true,early=true,unknown=true,service=true,guildbank=true}
local WHAT={["repair-request"]="repair",["taxi-request"]="flight",["trainer-request"]="training",["vendor-buyback-added"]="sold",["vendor-buyback-request"]="buyback",
    ["service-talents"]="talents",["service-bankslot"]="bankslot",["service-stable"]="stable",["service-charter"]="charter",
    ["service-guildtab"]="guildtab",["guildbank-deposit"]="deposited",["guildbank-withdraw"]="withdrawn"}

local function trim(list,keep) while #list>keep do table.remove(list,1) end end

-- A receipt or completed transfer claims a money change of exactly this signed amount.
local function detailed(rec,detail)
    if not detail then return end
    for k,v in pairs(detail) do if rec[k]==nil then rec[k]=v end end
end
-- R4-261 (owner 22.12.2026: "könnte man nicht aufschlüsseln wodurch das Geld was durch Mail eingenommen wurde kommt?"):
-- what a money change was for in one word or name: the item, the quest, the creature, else a word for the kind.
local function specify(rec)
    local c,w=rec.cause,rec.what
    if w and CAUSE_WORD[w] then w=nil end
    local item=rec.item
    if type(item)=="string" then item=item:match("|h%[(.-)%]|h") or item~="" and not item:find("|",1,true) and item or nil else item=nil end
    if c=="quest" then w=rec.questName or w or "reward"
    elseif c=="loot" or c=="loot-model" then w=rec.target or w
    elseif c=="auction" then w=item or w or (rec.amount<0 and "bid" or "sale")
    elseif c=="mail" then w=w or (rec.amount<0 and "sent" or "post")
    elseif c=="merchant" then w=item or w or (rec.amount<0 and "purchase" or "sold")
    end
    rec.what=w or c
end
-- Money of a sold auction arrives while the mailbox is open: its receipt knows better than the window.
local function fits(cause,receipt) return not cause or cause==receipt or cause=="mail" and receipt=="auction" end
-- R4-269: a receipt of exactly this amount also knows better than any window that merely stood open ("after": only
-- receipts written once the money had moved, the others belong to a change still to come).
local function claim(at,amount,cause,session,detail,after)
    local s=P.state
    if type(amount)~="number" or amount==0 then return end
    for _,rec in ipairs(s.pending) do
        if rec.cause=="unknown" and rec.session==session and rec.amount==amount and math.abs(rec.t-at)<=P.CLAIM then
            rec.cause,rec.what=cause,nil
            detailed(rec,detail); specify(rec)
            touch(s)
            return
        end
    end
    -- the change may already carry its cause from the open window: only add what it was for
    if detail or after then
        local list=s.records.money
        for turn=1,after and 2 or 1 do
            for i=#list,math.max(1,#list-7),-1 do
                local rec=list[i]
                if rec.session==session and rec.amount==amount and (turn==2 or fits(rec.cause,cause)) and not rec.detailed and math.abs(rec.t-at)<=P.CLAIM then
                    if rec.cause~=cause then rec.cause,rec.what=cause,nil end
                    if detail and (detail.item or detail.questName) then rec.what=nil end
                    detailed(rec,detail); rec.detailed=true; specify(rec)
                    touch(s)
                    return
                end
            end
        end
    end
    local list=s.claims
    list[#list+1]={t=at,amount=amount,cause=cause,session=session,detail=detail}
    trim(list,64)
end

-- R4-269 (owner 23.12.2026: a mount and a ring were booked as mail): recordings up to 0.2.83 kept the mailbox open until
-- the next loading screen. An open mailbox therefore only explains money when the player sent or took something just now.
local function mailed(session,at)
    local act=P.state.mailAct
    return act and act.session==session and at>=act.t-1 and at-act.t<=P.MAILED or false
end
-- What a purchase or a lesson left behind explains an expense whose window is not known (rows before and after it).
local function trace(at,session,cause,detail)
    local s=P.state
    for i=#s.pending,1,-1 do
        local rec=s.pending[i]
        if rec.cause=="unknown" and rec.amount<0 and rec.session==session and math.abs(rec.t-at)<=P.GRACE then
            rec.cause,rec.what=cause,nil
            detailed(rec,detail); rec.detailed=true; specify(rec); touch(s)
            return
        end
    end
    s.traces[#s.traces+1]={t=at,session=session,cause=cause,detail=detail}
    trim(s.traces,16)
end

readers["economy.interaction@1"]=function(seq,f,at,_,session)
    local s=P.state
    if f.state=="open" and f.kind=="loot" then signal(session,at) end
    if f.state=="open" and type(f.kind)=="string" then
        s.interactions[seq]={kind=f.kind,open=at,session=session}
    elseif f.state=="close" and f.parent and s.interactions[f.parent] then
        local w=s.interactions[f.parent]
        w.close=at
        s.windows[#s.windows+1]=w
        trim(s.windows,16)
        -- changes reported shortly before the window closed but after it opened
        for _,rec in ipairs(s.pending) do
            if rec.session==w.session and (w.kind~="loot" or rec.amount>0) and (w.kind~="mail" or mailed(session,rec.t)) and rec.cause=="unknown" and rec.t>=w.open-1 and rec.t<=at then rec.cause=w.kind; specify(rec); touch(s) end
        end
    end
end
readers["economy.receipt@1"]=function(seq,f,at,_,session)
    if f.kind=="loot-money-message" or f.kind=="loot-money-share" then evidence(session) end
    local spec=RECEIPTS[f.kind]
    local s=P.state
    local detail
    if f.item or f.itemID then
        detail={item=f.item,itemID=num(f.itemID)}
        if detail.itemID and s.craftedItems[detail.itemID] then detail.crafted=true end
    end
    if f.quest then detail={quest=num(f.quest),questName=s.questNames[f.quest]} end
    if WHAT[f.kind] then detail=detail or {}; detail.what=WHAT[f.kind] end
    if spec and type(f.amount)=="number" then
        claim(at,spec[1]*f.amount,spec[2],session,detail,AFTER[f.kind])
    elseif f.kind=="vendor-purchase-request" and type(f.amount)=="number" then
        -- the price is that of one stack as the merchant offers it
        claim(at,-f.amount*math.max(1,math.ceil((num(f.quantity) or 1)/math.max(1,num(f.stack) or 1))),"merchant",session,detail)
    end
end
-- Fewer talent points in use than before: they were unlearned, and the money that left just then paid for it.
readers["character.talents@1"]=function(_,f,at,_,session)
    if type(f.ranks)~="table" then return end
    local s,sum=P.state,0
    for _,n in ipairs(f.ranks) do sum=sum+(num(n) or 0) end
    local before=s.talentPoints[s.actor or 0]
    s.talentPoints[s.actor or 0]=sum
    if before and sum<before then trace(at,session,"service",{what="talents"}) end
end
readers["economy.trade@1"]=function(seq,f,at,_,session)
    local s=P.state
    if type(f.incoming)=="number" or type(f.outgoing)=="number" then
        s.offers[seq]=(tonumber(f.incoming) or 0)-(tonumber(f.outgoing) or 0)
    end
    if f.state=="completed" and f.offer and s.offers[f.offer] then claim(at,s.offers[f.offer],"trade",session,nil,true) end
end
local MAIL_ACT={["send-request"]=true,sent=true,["take-money-request"]=true,["take-all-request"]=true,["take-item-request"]=true}
readers["economy.mail@1"]=function(seq,f,at,_,session)
    local s=P.state
    if MAIL_ACT[f.state] then s.mailAct={t=at,session=session} end
    if f.state=="visible" then
        local order=s.mailOrder
        order[#order+1]=seq
        if #order>1024 then
            for i=1,512 do s.mails[order[i]],s.mailFrom[order[i]],s.mailSent[order[i]]=nil,nil,nil end
            local keep={}
            for i=513,#order do keep[#keep+1]=order[i] end
            s.mailOrder=keep
        end
        -- a mail lives 30 days, so the rest of its life tells when it was sent
        if type(f.days)=="number" and f.days<=30 then s.mailSent[seq]={at=at+math.floor((f.days-30)*86400),visit=f.context} end
    end
    if type(f.amount)=="number" and f.amount>0 then
        s.mails[seq]=f.amount
        s.mailFrom[seq]={what=f.returned and "returned" or f.counterparty and "own" or nil}
    end
    if (f.state=="take-money-request" or f.state=="take-all-request") and f.basis and s.mails[f.basis] then
        -- Zuordnung 13.12.2026: money from an auction sale invoice is an auction income with the item sold
        local inv=s.invoices[f.basis]
        local from=s.mailFrom[f.basis] or {}
        local seller=inv and (inv.role=="seller" or inv.role=="seller_temp")
        if seller or from.sold then
            local item=seller and inv.itemName or from.item
            claim(at,s.mails[f.basis],"auction",session,{what="sale",item=item,crafted=item and s.craftedNames[item] or nil})
        else
            claim(at,s.mails[f.basis],"mail",session,{what=from.what or "post"})
        end
    elseif f.state=="draft" and type(f.amount)=="number" and type(f.postage)=="number" and f.postage>=f.amount then
        P.state.mailDraft={seq=seq,context=f.context,session=session,total=f.postage}
    elseif f.state=="send-request" then
        local draft=P.state.mailDraft
        P.state.mailRequest=draft and draft.seq==f.basis and draft.context==f.context and draft.session==session
            and {seq=seq,context=f.context,session=session,total=draft.total} or nil
    elseif f.state=="sent" then
        local req=P.state.mailRequest
        if req and req.seq==f.basis and req.context==f.context and req.session==session then
            claim(at,-req.total,"mail",session,nil,true)
        end
        P.state.mailRequest=nil
    end
end
-- The invoice of a purchase names the item of an amount paid at the auction house. The same mail is seen again at every
-- visit, so an invoice only counts when this visit shows more of its kind than already found their payment.
local function bought(s,f,session)
    local sent=s.mailSent[f.mail]
    local price=num(f.bid)
    if not (sent and price and price>0 and type(f.itemName)=="string" and f.itemName~="") then return end
    if s.boughtVisit~=sent.visit then s.boughtVisit,s.boughtSeen=sent.visit,{} end
    local key=f.itemName.."/"..price
    local shown={}
    for _,at in ipairs(s.boughtSeen[key] or {}) do if math.abs(at-sent.at)<=P.BOUGHT then shown[#shown+1]=at end end
    s.boughtSeen[key]=s.boughtSeen[key] or {}
    table.insert(s.boughtSeen[key],sent.at)
    local list,found,open=s.records.money,0,nil
    for i=#list,1,-1 do
        local rec=list[i]
        if rec.t<sent.at-P.BIDDING then break end
        if rec.amount==-price and rec.cause=="auction" then
            if rec.item==f.itemName and rec.sentAt and math.abs(rec.sentAt-sent.at)<=P.BOUGHT then found=found+1
            elseif not rec.item and rec.t<=sent.at+P.BOUGHT and not open then open=rec end
        end
    end
    if open and #shown+1>found then
        open.item,open.sentAt,open.what=f.itemName,sent.at,nil
        specify(open)
        touch(s)
    end
end
readers["economy.mailorigin@1"]=function(_,f)
    local from=P.state.mailFrom[f.mail]
    if not from then return end
    from.what=f.notice=="outbid" and "outbid" or from.what or (f.system and "system" or "player")
    from.item,from.sold=f.itemName,f.notice=="sold" or nil
end
readers["economy.invoice@1"]=function(seq,f,_,_,session)
    if f.mail then
        local s=P.state
        if f.role=="buyer" then bought(s,f,session) end
        if s.invoices[f.mail]==nil then s.invoiceOrder[#s.invoiceOrder+1]=f.mail end
        s.invoices[f.mail]={role=f.role,itemName=type(f.itemName)=="string" and f.itemName or nil}
        while #s.invoiceOrder>256 do s.invoices[table.remove(s.invoiceOrder,1)]=nil end
    end
end
readers["economy.auction@1"]=function(seq,f,at,_,session)
    local amount=(f.state=="post-request" and f.depositQuote) or (f.state=="bid-request" and f.bid)
        or (f.state=="commodity-quote" and f.buyout)
    if type(amount)=="number" then
        claim(at,-amount,"auction",session,{what=f.state=="post-request" and "deposit" or f.state=="bid-request" and "bid" or "purchase",itemID=num(f.itemID)})
    end
end
local lootParts
local function npcOf(guid)
    return tonumber(type(guid)=="string" and guid:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-") or nil)
end
readers["combat.unit@1"]=function(seq,f)
    local s=P.state
    if type(f.guid)~="string" or f.guid:find("^Player") then return end
    P.visitCopy(f.guid)
    local npc=num(f.npc) or npcOf(f.guid)
    local old=s.units[f.guid]
    remember(s.units,s.unitOrder,f.guid,{npc=npc,name=f.name or old and old.name,level=num(f.level) or old and old.level,
        classification=f.classification or old and old.classification,creatureType=f.creatureType or old and old.creatureType},2048)
    if npc and f.name then s.npcNames[npc]=f.name end
    if npc and num(f.level) then s.npcLevels[npc]=num(f.level) end
    if f.name and num(f.level) then s.nameLevels[f.name]=num(f.level) end
end
-- LOOT_SLOT_MONEY (2): the money slot's sources and their copper amounts per loot window
readers["item.lootsource@1"]=function(seq,f,at,_,session)
    local s=P.state
    local g=s.gatherLast
    if g.rec and g.session==session and not g.rec.nodeId and at>=g.rec.t and at-g.rec.t<=P.GATHER_LOOT and type(f.guids)=="table" then
        for _,guid in ipairs(f.guids) do
            if type(guid)=="string" and (g.rec.gatherKind~="skin" and guid:find("^GameObject") or g.rec.gatherKind=="skin" and guid:find("^Creature")) then
                g.rec.nodeId=guid
                if g.rec.gatherKind~="skin" then g.rec.objectId=npcOf(guid) end
                if not g.listed then g.listed=true; g.rec.gatherKind="open"; push("gather",g.rec) end
                break
            end
        end
    end
    if f.action and type(f.guids)=="table" then
        -- item slots: sources per visible loot action (a slot may report up to 512 sources in parts)
        local entry=s.lootSrc[f.action] or {guids={},counts={}}
        for i,guid in ipairs(f.guids) do
            entry.guids[#entry.guids+1]=guid
            entry.counts[#entry.counts+1]=type(f.counts)=="table" and num(f.counts[i]) or nil
        end
        remember(s.lootSrc,s.lootSrcOrder,f.action,entry,256)
    end
    if f.slotType~=2 or not f.context or type(f.guids)~="table" then return end
    local entry=s.lootMoney[f.context] or {guids={},counts={}}
    for i,guid in ipairs(f.guids) do
        entry.guids[#entry.guids+1]=guid
        entry.counts[#entry.counts+1]=type(f.counts)=="table" and num(f.counts[i]) or nil
    end
    remember(s.lootMoney,s.lootOrder,f.context,entry,64)
end
local function creature(guid,ref)
    local s=P.state
    local u=s.units[guid]
    local npc=u and u.npc or npcOf(guid)
    local level=u and u.level or npc and s.npcLevels[npc]
    local own=s.xp[s.actor or 0]
    return {npc=npc,target=u and u.name or npc and s.npcNames[npc],targetLevel=level,
        levelDiff=level and own and own.level and level-own.level or nil,map=ref and s.lootAt[ref] or nil}
end
P.creature=creature
lootParts=function(contexts,amount)
    local s=P.state
    if type(contexts)~="table" then return end
    for _,ref in ipairs(contexts) do
        local entry=s.lootMoney[ref]
        if entry and #entry.guids>0 then
            local function part(guid,value)
                local c=creature(guid,ref)
                c.amount,c.guid,c.pos=value,guid,s.lootXY[ref]
                return c
            end
            local sum,complete=0,true
            for i=1,#entry.guids do local c=entry.counts[i]; if c and c>0 then sum=sum+c else complete=false end end
            if #entry.guids==1 then return {part(entry.guids[1],amount)} end
            if complete and sum==amount then
                local parts={}
                for i,guid in ipairs(entry.guids) do parts[#parts+1]=part(guid,entry.counts[i]) end
                return parts
            end
            -- several sources without exact amounts: the record keeps the place, not a creature
            return {{amount=amount,map=s.lootAt[ref] or nil,pos=s.lootXY[ref]}}
        end
    end
end
local function wallet(seq,at,session,amount)
    local balance=num(amount)
    if balance then push("wallet",{seq=seq,t=at,session=session,balance=balance}) end
end
readers["economy.baseline@1"]=function(seq,f,at,_,session)
    wallet(seq,at,session,f.amount)
end
readers["economy.delta@1"]=function(seq,f,at,_,session)
    wallet(seq,at,session,f.after)
    local s=P.state
    local d=num(f.delta)
    if not d then return end
    local cause,best,box
    if type(f.contexts)=="table" then
        for _,ref in ipairs(f.contexts) do
            local w=s.interactions[ref]
            local kind=w and w.kind
            if kind=="mail" and not mailed(session,at) then box=true
            -- a loot window cannot explain a loss (repair while looting is the merchant); else the window opened last
            elseif kind and not (kind=="loot" and d<0) and (not best or ref>best) then cause,best=kind,ref end
        end
    end
    local detail,receipt
    for turn=1,2 do
        for i,c in ipairs(s.claims) do
            if c.session==session and c.amount==d and math.abs(c.t-at)<=P.CLAIM and (turn==2 or fits(cause,c.cause)) then
                cause=c.cause; detail=c.detail; receipt=true; table.remove(s.claims,i); break
            end
        end
        if receipt then break end
    end
    -- several mails taken in one go arrive as one amount: the row of receipts that adds up to it names each of them
    if not receipt and d>0 and (not cause or cause=="mail") then
        local list={}
        for i,c in ipairs(s.claims) do
            if c.session==session and c.amount>0 and (c.cause=="mail" or c.cause=="auction") and math.abs(c.t-at)<=P.CLAIM then list[#list+1]=i end
        end
        for a=1,#list do
            local sum=0
            for b=a,#list do
                sum=sum+s.claims[list[b]].amount
                if sum>d then break end
                if sum==d and b>a then
                    for i=b,a,-1 do
                        local c=table.remove(s.claims,list[i])
                        local rec={t=at,seq=seq,amount=c.amount,income=c.amount,expense=0,trigger=f.trigger,cause=c.cause,session=session}
                        detailed(rec,c.detail); rec.detailed=true; specify(rec)
                        push("money",rec)
                    end
                    return
                end
            end
        end
    end
    if not cause then
        for i=#s.windows,1,-1 do
            local w=s.windows[i]
            if w.session==session and w.close and at>=w.close and at-w.close<=P.GRACE and not (w.kind=="loot" and d<0) and (w.kind~="mail" or mailed(session,at)) then cause=w.kind; break end
        end
    end
    if not cause and d<0 then
        for i=#s.traces,1,-1 do
            local c=s.traces[i]
            if c.session==session and math.abs(c.t-at)<=P.GRACE then cause,detail=c.cause,c.detail; table.remove(s.traces,i); break end
        end
    end
    -- money that came in with nothing but the mailbox open: the mail stays the likeliest source
    if not cause and box and d>0 then cause="mail" end
    local rec={t=at,seq=seq,amount=d,income=d>0 and d or 0,expense=d<0 and -d or 0,trigger=f.trigger,
        cause=cause or "unknown",session=session}
    if detail or receipt then detailed(rec,detail); rec.detailed=true end
    local parts=cause=="loot" and d>0 and lootParts(f.contexts,d)
    if parts then
        -- one record per creature when the slot's per-source amounts add up exactly; else one record
        local first=true
        for _,part in ipairs(parts) do
            local r=first and rec or {t=at,seq=seq,trigger=f.trigger,cause=cause,session=session}
            r.amount,r.income,r.expense=part.amount,part.amount,0
            r.npc,r.target,r.targetLevel,r.levelDiff,r.map=part.npc,part.target,part.targetLevel,part.levelDiff,part.map
            if part.pos then r.x,r.y=part.pos.x,part.pos.y end
            linkLootKill(r,part.guid)
            specify(r)
            push("money",r)
            first=false
        end
        return
    end
    specify(rec)
    push("money",rec)
    if not cause then
        local pending=s.pending
        pending[#pending+1]=rec
        while pending[1] and at-pending[1].t>P.CLAIM do table.remove(pending,1) end
    end
end
-- A new session closes the previous one (see above: loot-model and early).
local function closeSession(previous)
    local s=P.state
    if not previous or s.evidence[previous] then return end
    local signals=s.signals[previous] or {}
    for _,rec in ipairs(s.records.money) do
        if rec.session==previous and rec.cause=="unknown" then
            local near=false
            if rec.amount>0 then
                for _,at in ipairs(signals) do if math.abs(at-rec.t)<=P.MODEL then near=true; break end end
            end
            rec.cause=near and "loot-model" or "early"
            specify(rec)
            touch(s)
        end
    end
    s.signals[previous]=nil
end
readers["pvp.week@1"]=function(seq,f,at)
    push("pvp_week",{t=at,seq=seq,thisHonor=f.thisHonor,thisHK=f.thisHK,lastHonor=f.lastHonor,
        lastHK=f.lastHK,lastDK=f.lastDK,lastStanding=f.lastStanding,rank=f.rank,progress=f.progress})
end
readers["pvp.queue@1"]=function(seq,f,at)
    push("pvp_queue",{t=at,seq=seq,status=f.status,name=f.map,slot=f.slot,waited=f.waited,
        estimate=f.estimate,expires=f.expires})
end
readers["pvp.match@1"]=function(seq,f,at)
    local rec={t=at,seq=seq,name=f.instance,map=f.map,winner=f.winner,seconds=f.seconds}
    if f.own and f.own>=1 then
        for _,field in ipairs({"honor","killingBlows","honorableKills","deaths","damage","healing"}) do
            local scores=f[field]
            if type(scores)=="table" then rec[field]=scores[f.own] end
        end
        -- the client names the winning side: 0 Horde, 1 Alliance, anything else a draw
        local side=type(f.factions)=="table" and f.factions[f.own]
        if side and f.winner then rec.result=(f.winner==0 or f.winner==1) and (f.winner==side and "won" or "lost") or "draw" end
    end
    push("pvp_match",rec)
end
-- R4-192: the number of the character behind the number of a row; the same character may have several (merged journal)
function P.character(actor)
    if type(actor)~="number" or actor<=0 then return actor end
    local J=ns.ReloadedJournal
    if J and J.Character then actor=J:Character(actor) end
    return P.state.characters:Of(actor)
end
local function ownIdentity(actor,f)
    if not actor or actor<=0 then return end
    local s=P.state
    s.characters:Add(actor,f)
    actor=P.character(actor)
    if type(f.name)=="string" then s.own[actor]=f.name end
    if type(f.guid)=="string" then
        local known=s.ownGuid[f.guid]
        -- Ambiguous identities should not assign the same hit to multiple characters.
        if known==nil then s.ownGuid[f.guid]=actor elseif known~=actor then s.ownGuid[f.guid]=false end
        -- combat log rows read before this character was known are assigned again
        if known~=s.ownGuid[f.guid] and s.extLoaded then
            for id in pairs(P.COMBATLOG) do s.extLoaded[id]=nil end
        end
    end
end
readers["identity.actor@1"]=ownIdentity
readers["identity.observed@1"]=function(_,f) ownIdentity(P.state.actor,f) end

-- Older rows show bindings that were observed, but have no complete-snapshot marker.
-- The command a bar slot belongs to. Slots 13-24 and 73-120 are other pages of the main bar.
local BARS={[3]="MULTIACTIONBAR3",[4]="MULTIACTIONBAR4",[5]="MULTIACTIONBAR2",[6]="MULTIACTIONBAR1",
    [13]="MULTIACTIONBAR5",[14]="MULTIACTIONBAR6",[15]="MULTIACTIONBAR7"}
local function slotCommand(slot)
    local page,button=math.floor((slot-1)/12)+1,(slot-1)%12+1
    if BARS[page] then return BARS[page].."BUTTON"..button end
    if page<=2 or (page>=7 and page<=10) then return "ACTIONBUTTON"..button end
end
local function barState(s)
    s.bars=s.bars or {}
    local b=s.bars[s.actor]
    if not b then b={slots={},partial={},known={}}; s.bars[s.actor]=b end
    return b
end
local function keysOf(s,bar,spell)
    local hit=bar.known[spell]
    if hit then return hit end
    local commands,keys,slot={},{},nil
    for number,id in pairs(bar.slots) do
        local command=id==spell and slotCommand(number)
        if command then commands[command]=number end
    end
    local full=s.bindings[s.actor]
    for key,command in pairs(full and full.keys or bar.partial) do
        if commands[command] then keys[#keys+1]=key; slot=commands[command] end
    end
    table.sort(keys)
    hit={key=#keys>0 and table.concat(keys," / ") or nil,state=#keys==1 and "one" or #keys>1 and "several" or "none",slot=#keys==1 and slot or nil}
    bar.known[spell]=hit
    return hit
end
readers["player.cast@1"]=function(seq,f,at,_,session)
    local s=P.state
    if not s.actor or s.actor<=0 or not num(f.spell) or type(f.cast)~="string" then return end
    if f.state=="sent" then s.castSent=f.cast; return end
    if f.state=="start" then s.castStart={cast=f.cast,t=at,ms=num(f.ms)}; return end
    -- only casts the player started: shots and effects that repeat by themselves send no "sent"
    if f.state~="succeeded" or s.castSent~=f.cast then return end
    s.castSent=nil
    local use=keysOf(s,barState(s),f.spell)
    push("key_use",{t=at,seq=seq,spell=f.spell,key=use.key,keySpell=string.format("%d %s",f.spell,use.key or ""),keyState=use.state,slot=use.slot})
    local begun=s.castStart.cast==f.cast and s.castStart or nil
    if not begun then return end
    local ms=num(f.ms)
    local rec={t=at,seq=seq,spell=f.spell,gatherKind=P.GATHER[f.spell],node=s.castTarget.cast==f.cast and s.castTarget.name or nil,
        seconds=ms and begun.ms and ms>=begun.ms and (ms-begun.ms)/1000 or at-begun.t}
    s.gatherLast={rec=rec,session=session,listed=rec.gatherKind~=nil}
    if rec.gatherKind then
        local place=s.place[s.actor]
        rec.map=place and place.map
        push("gather",rec)
    end
end
readers["player.cast@2"]=readers["player.cast@1"]
readers["player.casttarget@1"]=function(_,f)
    if type(f.cast)=="string" and type(f.target)=="string" then P.state.castTarget={cast=f.cast,name=f.target} end
end
-- The loot window that follows names the place and the node; any other own cast that opened a world object
-- (chest, lockbox, quest object) becomes a row of its own here.
P.GATHER={}
for kind,ids in pairs({herb={2366,2368,3570,11993,28695},ore={2575,2576,3564,10248,29354},skin={8613,8617,8618,10768,32678}}) do
    for _,id in ipairs(ids) do P.GATHER[id]=kind end
end
P.GATHER_LOOT=8
local function gathered(at,session)
    local g=P.state.gatherLast
    if g.rec and g.session==session and at>=g.rec.t and at-g.rec.t<=P.GATHER_LOOT then return g end
end
readers["character.bindings@1"]=function(seq,f,at)
    if type(f.commands)~="table" or type(f.keys)~="table" then return end
    local bar=P.state.actor and barState(P.state)
    for i,command in ipairs(f.commands) do
        if type(command)=="string" and type(f.keys[i])=="string" then
            for key in f.keys[i]:gmatch("[^|]+") do
                push("key_bindings",{t=at,seq=seq,key=key,command=command,bound=true,complete=false})
                if bar then bar.partial[key]=command; bar.known={} end
            end
        end
    end
end

readers["character.bindings@2"]=function(seq,f,at,_,session)
    local s=P.state
    if not s.actor or s.actor<=0 or type(f.commands)~="table" or type(f.keys)~="table"
        or #f.commands~=#f.keys or not num(f.part) or not num(f.parts)
        or f.part<1 or f.parts<f.part or f.part%1~=0 or f.parts%1~=0 then
        s.bindingPending=nil
        return
    end
    if f.part==1 then
        s.bindingPending={actor=s.actor,session=session,t=at,parts=f.parts,nextPart=1,last=seq-1,keys={}}
    end
    local pending=s.bindingPending
    if not pending or pending.actor~=s.actor or pending.session~=session or pending.t~=at
        or pending.parts~=f.parts or pending.nextPart~=f.part or pending.last+1~=seq then
        s.bindingPending=nil
        return
    end
    for i,command in ipairs(f.commands) do
        local key=f.keys[i]
        if type(key)~="string" or key=="" or type(command)~="string" or command==""
            or (pending.keys[key] and pending.keys[key]~=command) then
            s.bindingPending=nil
            return
        end
        pending.keys[key]=command
    end
    if f.part<f.parts then
        pending.last,pending.nextPart=seq,f.part+1
        return
    end
    s.bindingPending=nil
    local current=pending.keys
    local previous=s.bindings[s.actor]
    local changed={}
    for key,command in pairs(current) do
        if not previous or previous.session~=session or previous.keys[key]~=command then changed[#changed+1]=key end
    end
    if previous then
        for key in pairs(previous.keys) do if not current[key] then changed[#changed+1]=key end end
    end
    table.sort(changed)
    for _,key in ipairs(changed) do
        local command=current[key]
        push("key_bindings",{t=at,seq=seq,key=key,command=command,bound=command~=nil,complete=true})
    end
    s.bindings[s.actor]={keys=current,session=session}
    barState(s).known={}
end

readers["character.actions@1"]=function(seq,f,at)
    if type(f.slots)~="table" or type(f.kinds)~="table" or type(f.ids)~="table" then return end
    local bar=P.state.actor and barState(P.state)
    if bar then bar.known={} end
    for i,slot in ipairs(f.slots) do
        local kind,id=f.kinds[i],num(f.ids[i])
        if num(slot) and type(kind)=="string" then
            if bar then bar.slots[slot]=kind=="spell" and id or nil end
            push("action_slots",{t=at,seq=seq,slot=slot,actionKind=kind,actionID=id,
                 spell=kind=="spell" and id and id>0 and id or nil,trigger=f.trigger})
        end
    end
end
-- R4-224: thousands of players share a few hundred combinations of faction, class, race and sex. Each combination is
-- one table that never changes; a player points to it (as metatable), so known.class reads as before.
local combos={}
local function combo(faction,class,race,sex)
    local key=tostring(faction).."\31"..tostring(class).."\31"..tostring(race).."\31"..tostring(sex)
    local c=combos[key]
    if not c then c={faction=faction,class=class,race=race,sex=sex}; c.__index=c; combos[key]=c end
    return c
end
-- What is known of a body; the shared table as long as no look belongs to it.
local function setBody(guid,race,sex,class,own)
    local b=P.state.bodies[guid]
    if b and b.own then b.race,b.sex,b.class=race,sex,class; return b end
    if own then b={own=true,race=race,sex=sex,class=class}
    elseif b and b.race==race and b.sex==sex and b.class==class then return b
    else b=combo(nil,class,race,sex) end
    P.state.bodies[guid]=b
    return b
end
local NOBODY={}
readers["combat.player@1"]=function(seq,f)
    if type(f.guid)~="string" then return end
    local known=P.state.players[f.guid]
    if not known then known={}; P.state.players[f.guid]=known end
    if f.name~=nil then known.name=f.name end
    if f.level~=nil then known.level=f.level end
    if f.guild~=nil then known.guild=f.guild end
    local function now(k) if f[k]~=nil then return f[k] end return known[k] end
    local faction,class,race,sex=now("faction"),now("class"),now("race"),now("sex")
    if known.faction~=faction or known.class~=class or known.race~=race or known.sex~=sex then
        setmetatable(known,combo(faction,class,race,sex))
    end
    if known.name then P.state.playerNames[known.name]=known end
    -- QA-143: whoever was seen in combat leaves their race, also for a look recorded without it
    if f.race then
        local b=P.state.bodies[f.guid] or NOBODY
        b=setBody(f.guid,b.race or f.race,b.sex or f.sex,b.class or f.class)
        if b.last and not b.last.race then b.last.race=b.race end
    end
end
readers["combat.player@2"]=readers["combat.player@1"]
readers["combat.presence@1"]=function(seq,f,at)
    if f.stage~="appeared" or type(f.guid)~="string" then return end
    local known=P.state.players[f.guid] or {}
    push("players",{t=at,seq=seq,guid=f.guid,name=known.name,faction=known.faction,class=known.class,
        race=known.race,sex=known.sex,level=known.level,guild=known.guild,map=f.map,x=num(f.x),y=num(f.y)})
end
readers["player.life@1"]=function(seq,f,at)
    push("life",{t=at,seq=seq,state=f.state,map=f.map,x=num(f.x),y=num(f.y)})
end
readers["group.member@1"]=function(seq,f,at)
    if f.state~="joined" then return end
    push("groupmates",{t=at,seq=seq,name=f.name,class=f.class,level=f.level,role=f.role,
        online=type(f.online)=="boolean" and f.online or nil})
end
local function body(f,own)
    if type(f.guid)~="string" then return nil end
    local b=P.state.bodies[f.guid] or NOBODY
    return setBody(f.guid,f.race or b.race,f.sex or b.sex,f.class or b.class,own)
end
readers["group.look@1"]=function(_,f)
    local b=body(f)
    if b and b.last then b.last.race,b.last.sex,b.last.class=b.race,b.sex,b.class end
end
readers["inspect.gear@1"]=function(seq,f,at)
    if type(f.slots)~="table" or type(f.links)~="table" then return end
    local b=body({guid=f.guid},true)
    if not b then return end
    b.last={t=at,seq=seq,guid=f.guid,name=f.name,race=b.race,sex=b.sex,class=b.class,items=#f.links,transmog=false,slots=f.slots,links=f.links}
    push("looks",b.last)
end
readers["inspect.look@1"]=function(seq,f,at)
    local b=body(f)
    if not b or not b.last then return end
    local r=b.last
    if at-r.t>10 then
        -- same gear, another appearance: a snapshot of its own
        local copy={}
        for k,v in pairs(r) do copy[k]=v end
        copy.t,copy.seq=at,seq
        r,b.last=copy,copy
        push("looks",r)
    end
    r.race,r.sex,r.class=b.race,b.sex,b.class
    r.sources=nil
    if type(f.slots)=="table" and type(f.sources)=="table" and #f.slots>0 then
        r.sources={}
        for i,slot in ipairs(f.slots) do r.sources[slot]=f.sources[i] end
    end
    r.transmog=r.sources~=nil
end
readers["pet.state@1"]=function(seq,f,at)
    if not f.present then return end
    push("pets",{t=at,seq=seq,trigger=f.trigger,name=f.name,family=f.family,level=f.level,happiness=f.happiness})
end
readers["player.aura@1"]=function(seq,f,at)
    push("auras",{t=at,seq=seq,state=f.state,spell=f.spell,harmful=f.harmful and "harmful" or "helpful",stacks=f.stacks,
        -- recorded in milliseconds
        duration=num(f.duration) and f.duration/1000 or nil,endsAt=P.MOMENTS["player.aura"].endsAt({t=at,state=f.state,remaining=num(f.remaining)})})
end
readers["character.equipment@1"]=function(seq,f,at)
    local slots,links=f.slots,f.links
    if type(slots)~="table" or type(links)~="table" then return end
    for i,slot in ipairs(slots) do
        local id=type(links[i])=="string" and tonumber(links[i]:match("item:(%d+)"))
        if id then
            push("gear",{t=at,seq=seq,slot=slot,item=id,trigger=f.trigger})
            local s=P.state
            s.worn[tostring(s.actor).."\0"..tostring(slot)]=id
            local now=s.standing[tostring(s.actor).."\0durability\0"..tostring(slot)]
            -- another piece with the same condition brings no new state of the durability
            if now and now.item==nil then now.item=id
            elseif now and now.item~=id then
                local row={}
                for k,v in pairs(now) do row[k]=v end
                now.current=false
                row.t,row.seq,row.item,row.gain=at,seq,id,nil
                push("standings",row)
                s.standing[tostring(s.actor).."\0durability\0"..tostring(slot)]=row
            end
        end
    end
end
readers["item.lootposition@1"]=function(seq,f,at,_,session)
    local x,y=num(f.mx),num(f.my)
    local pos=x and y and x>=0 and x<=1e6 and y>=0 and y<=1e6 and {x=x/1e6,y=y/1e6}
    local g=gathered(at,session)
    if g and not g.placed then
        g.placed=true
        g.rec.map=num(f.map) or g.rec.map
        if pos then g.rec.x,g.rec.y=pos.x,pos.y end
    end
    if not f.context then return end
    remember(P.state.lootAt,P.state.lootAtOrder,f.context,f.map or false,256)
    remember(P.state.lootXY,P.state.lootXYOrder,f.context,pos or false,256)
end
-- item class names from the client, once per class; nil where the client has no answer
local function className(cls,sub)
    if not cls then return end
    local cache=P.state.classNames
    local key=sub and cls..":"..sub or tostring(cls)
    if cache[key]==nil then
        -- Forever only has the C_Item forms
        local C,ok,name=C_Item or {}
        local ask=sub and (rawget(C,"GetItemSubClassInfo") or GetItemSubClassInfo) or not sub and (rawget(C,"GetItemClassInfo") or GetItemClassInfo)
        if type(ask)=="function" then ok,name=pcall(ask,cls,sub) end
        cache[key]=ok and type(name)=="string" and name~="" and name or false
    end
    return cache[key] or nil
end
local function sourceKind(guid)
    local kind=type(guid)=="string" and guid:match("^(%a+)%-")
    if kind=="Creature" or kind=="Vehicle" then return "creature" end
    if kind=="GameObject" then return "object" end
    if kind=="Item" then return "item" end
    return kind and "other" or nil
end
-- value of one loot record from the item's unit prices; the market value falls back to the vendor price
local function valued(rec)
    local s=P.state
    local v=rec.variantRef and s.variants[rec.variantRef]
    local qty=rec.quantity or 1
    if not v and rec.item and s.sellByItem[rec.item] then
        rec.vendorValue=s.sellByItem[rec.item]*qty; rec.vendorEach=s.sellByItem[rec.item]
    end
    if v then
        rec.itemClass,rec.itemSubclass=v.class,v.subclass
        rec.className,rec.subclassName=className(v.class),className(v.class,v.subclass)
        rec.vendorValue=v.sell and v.sell*qty or nil
        rec.vendorEach=v.sell
        rec.bound=v.bind==1 or v.bind==4 or nil
    end
    local p=rec.item and s.prices[rec.item]
    rec.auctionEach=p and p.price or nil
    rec.auctionValue=p and p.price*qty or nil
    if rec.auctionValue then rec.marketValue,rec.priceSource=rec.auctionValue,p.source
    elseif rec.vendorValue then rec.marketValue,rec.priceSource=rec.vendorValue,"vendor"
    else rec.marketValue,rec.priceSource=nil,nil end
end
local function indexLoot(rec)
    local s=P.state
    if rec.item then local l=s.lootByItem[rec.item] or {}; l[#l+1]=rec; s.lootByItem[rec.item]=l end
    if rec.variantRef then local l=s.lootByVariant[rec.variantRef] or {}; l[#l+1]=rec; s.lootByVariant[rec.variantRef]=l end
    valued(rec)
end
-- the newest known market price counts for all loot of that item ("current or at least last known")
readers["price.external@1"]=function(seq,f,at)
    local s=P.state
    local id,price=num(f.itemID),num(f.price)
    if not id and type(f.item)=="string" then id=tonumber(f.item:match("|Hitem:(%d+)") or f.item:match("^item:(%d+)")) end
    if not id or not price or price<=0 then return end
    local old=s.prices[id]
    -- one source wins per item: Auctionator before TSM, newer before older
    if old and old.source=="auctionator" and f.source~="auctionator" then return end
    s.prices[id]={price=price,source=f.source,t=at}
    for _,rec in ipairs(s.lootByItem[id] or {}) do valued(rec) end
    if P.revalueCrafts then P.revalueCrafts(id) end
    P.revalueStock(id)
end
-- A shot belongs to a fight when it fell inside one, up to P.SHOT_LEAD seconds before it (the shot that starts
-- the fight) or up to P.SHOT_LAG seconds after it (the client reports the new count late).
P.SHOT_LEAD,P.SHOT_LAG=5,2
readers["item.ammo@1"]=function(seq,f,at,_,session)
    local s=P.state
    local q=num(f.quantity)
    if not q then return end
    local who=s.actor or 0
    local prev=s.ammo[who]
    s.ammo[who]=q
    local item=f.variant and s.variants[f.variant] and s.variants[f.variant].item or nil
    -- R4-238: another kind of ammunition in the slot is a change, not a shot and not a refill
    local kind="item"..who
    if item and s.ammo[kind] and s.ammo[kind]~=item then prev=nil end
    if item then s.ammo[kind]=item end
    local rec={t=at,seq=seq,quantity=q,spent=0,refill=0,moved=0,item=item}
    if prev and q<prev then
        local open=false
        for _,w in pairs(s.interactions) do
            if not w.close and w.kind~="loot" and at-(w.open or at)<3600 then open=true; break end
        end
        if open then rec.moved=prev-q
        else
            rec.spent=prev-q
            local ended=s.combatEnd[session]
            rec.inCombat=s.combatOpen[session]~=nil or ended~=nil and at-ended<=P.SHOT_LAG or false
            if not rec.inCombat then
                local wait=s.ammoWait[session] or {}
                wait[#wait+1]=rec; s.ammoWait[session]=wait
                trim(wait,16)
            end
        end
    elseif prev and q>prev then
        rec.refill=q-prev
    end
    push("ammo",rec)
end
-- 16.12.2026: what lies in the bags and the bank and what it is worth. The journal keeps every container as a
-- full state at the start of a session and as changed slots afterwards; a batch closes one moment. The sums
-- are carried along slot by slot, so a change costs only the slots it touched.
P.BAG_PLACES={carried="carried",["personal-bank"]="bank",["account-bank"]="warband"}
do
    local function worth(slot)
        local s=P.state
        local v=s.variants[slot.variant] or {}
        local sell=v.sell and v.sell*slot.count or nil
        local p=v.item and s.prices[v.item]
        -- bound items cannot be auctioned
        local auction=p and not slot.bound and p.price*slot.count or nil
        return sell,auction,auction or sell,auction and p.source or sell and "vendor" or nil
    end
    local function count(place,slot,sign)
        place.vendor=place.vendor+sign*(slot.vendor or 0)
        place.auction=place.auction+sign*(slot.auction or 0)
        place.market=place.market+sign*(slot.market or 0)
        place.pieces=place.pieces+sign*slot.count
        place.stacks=place.stacks+sign
        if not slot.market or slot.market==0 then place.unpriced=place.unpriced+sign end
        local have=(place.variants[slot.variant] or 0)+sign
        place.variants[slot.variant]=have>0 and have or nil
        local item=slot.item
        if item then place.items[item]=(place.items[item] or 0)+sign; if place.items[item]<=0 then place.items[item]=nil end end
    end
    local function drop(place,bag,number)
        local slot=bag.slots[number]
        if slot then count(place,slot,-1); bag.slots[number]=nil end
    end
    local function value(slot)
        local v=P.state.variants[slot.variant]
        slot.item=v and v.item
        slot.vendor,slot.auction,slot.market,slot.source=worth(slot)
    end
    local function placeOf(s,id,create)
        local owner=id=="warband" and 0 or s.actor or 0
        local mine=s.stock[owner]
        if not mine then mine={}; s.stock[owner]=mine end
        if not mine[id] and create then
            mine[id]={bags={},items={},variants={},vendor=0,auction=0,market=0,pieces=0,stacks=0,unpriced=0}
        end
        return mine[id]
    end
    local function row(place,rec)
        rec.vendorValue,rec.auctionValue,rec.marketValue=place.vendor,place.auction,place.market
        rec.pieces,rec.usedSlots,rec.unpriced=place.pieces,place.stacks,place.unpriced
    end
    readers["item.sample@1"]=function(seq,f) P.state.samples[seq]=f end
    readers["item.batch@1"]=function(seq,f,at,_,session)
        local s=P.state
        local samples=s.samples
        s.samples={}
        if type(f.samples)~="table" then return end
        local touched={}
        for _,ref in ipairs(f.samples) do
            local x=samples[ref]
            local id=x and P.BAG_PLACES[x.scope]
            if id and type(x.slots)=="table" and type(x.variants)=="table" and type(x.counts)=="table" then
                local place=placeOf(s,id,true)
                -- a new session starts from full states only: containers that are gone must not stay
                if place.session~=session and x.mode=="full" then
                    place.session=session
                    place.bags,place.items,place.variants={},{},{}
                    place.vendor,place.auction,place.market,place.pieces,place.stacks,place.unpriced=0,0,0,0,0,0
                end
                local bag=place.bags[x.container]
                if x.mode=="full" then
                    if bag then for number in pairs(bag.slots) do drop(place,bag,number) end end
                    bag={slots={}}; place.bags[x.container]=bag
                elseif not bag or bag.last~=x.previous then bag=nil end
                if bag then
                    bag.last=ref
                    for i,number in ipairs(x.slots) do
                        drop(place,bag,number)
                        local variant,pieces=num(x.variants[i]),num(x.counts[i])
                        if variant and variant>0 and pieces and pieces>0 then
                            local slot={variant=variant,count=pieces,bound=type(x.bound)=="table" and x.bound[i]==1 or nil}
                            value(slot); bag.slots[number]=slot; count(place,slot,1)
                        end
                    end
                    touched[id]=place
                end
            end
        end
        for id,place in pairs(touched) do
            place.t=at
            local rec={t=at,seq=seq,bagPlace=id}
            row(place,rec)
            place.rec=rec
            push("bag_value",rec)
        end
    end
    -- a price or item data that arrives later counts for what lies there now, not for earlier moments
    function P.revalueStock(item,variant)
        local s=P.state
        for _,mine in pairs(s.stock) do for _,place in pairs(mine) do
            if variant and place.variants[variant] or not variant and place.items[item] then
                local hit=false
                for _,bag in pairs(place.bags) do for _,slot in pairs(bag.slots) do
                    if variant and slot.variant==variant or not variant and slot.item==item then
                        count(place,slot,-1); value(slot); count(place,slot,1); hit=true
                    end
                end end
                if hit and place.rec then row(place,place.rec) end
            end
        end end
    end
    -- The contents as they are now: one row per item and place, for the character played now at the newest
    -- moment of the recording, for others at their last change.
    -- R4-281: how many of an item the character has in bags, bank and account bank; nil while nothing is known
    function P.owned(item)
        local s,n=P.state,nil
        for owner,mine in pairs(s.stock) do if owner==s.actor or owner==0 then
            for _,place in pairs(mine) do for _,bag in pairs(place.bags) do
                n=n or 0
                for _,slot in pairs(bag.slots) do if slot.item==item then n=n+slot.count end end
            end end
        end end
        return n
    end
    function P.stockRows()
        local s=P.state
        local out={}
        for owner,mine in pairs(s.stock) do for id,place in pairs(mine) do
            local rows={}
            for _,bag in pairs(place.bags) do for _,slot in pairs(bag.slots) do
                local v=s.variants[slot.variant] or {}
                local key=(slot.item or 0)..(slot.bound and "b" or "")
                local r=rows[key]
                if not r then
                    r={t=(owner==s.actor or owner==0) and s.last or place.t,seq=place.rec and place.rec.seq or 0,session=place.session,actor=owner>0 and owner or s.actor,
                        bagPlace=id,item=slot.item,name=v.name,quality=v.quality,quantity=0,usedSlots=0,bound=slot.bound,
                        itemClass=v.class,itemSubclass=v.subclass,className=className(v.class),subclassName=className(v.class,v.subclass)}
                    rows[key]=r; out[#out+1]=r
                end
                r.quantity=r.quantity+slot.count; r.usedSlots=r.usedSlots+1
                for _,f in ipairs({{"vendorValue","vendor"},{"auctionValue","auction"},{"marketValue","market"}}) do
                    if slot[f[2]] then r[f[1]]=(r[f[1]] or 0)+slot[f[2]] end
                end
                r.priceSource=r.priceSource or slot.source
            end end
        end end
        table.sort(out,function(a,b)
            if a.actor~=b.actor then return (a.actor or 0)<(b.actor or 0) end
            if a.bagPlace~=b.bagPlace then return a.bagPlace<b.bagPlace end
            if a.item~=b.item then return (a.item or 0)<(b.item or 0) end
            return not a.bound and b.bound or false
        end)
        return out
    end
end
readers["item.variant@1"]=function(seq,f)
    if num(f.itemID) then P.state.variants[seq]={item=num(f.itemID)} end
end
readers["item.detail@1"]=function(seq,f)
    local s=P.state
    local v=f.variant and s.variants[f.variant]
    if not v then return end
    v.name,v.quality,v.class,v.subclass,v.sell,v.bind=f.name,num(f.quality),num(f.class),num(f.subclass),num(f.sell),num(f.bind)
    if v.item and type(f.name)=="string" then s.itemNames[v.item]=f.name end
    if v.item and v.sell then s.sellByItem[v.item]=v.sell; if P.revalueCrafts then P.revalueCrafts(v.item) end end
    P.revalueStock(v.item,f.variant)
    -- details can arrive after the loot (item cache): complete those records
    for _,rec in ipairs(s.lootByVariant[f.variant] or {}) do
        rec.name=rec.name or v.name; rec.quality=rec.quality or v.quality
        valued(rec)
    end
end
local function craftAction(seq,f,at)
    local s=P.state
    local actor,session=s.actor,s.questSession
    if not actor or actor<=0 then return end
    if f.state=="begin" then
        s.craftActions[actor]={seq=seq,session=session,recipe=f.recipe,itemID=f.itemID,slotCount=f.requiredSlots,slots={},seen={}}
        return
    end
    local pending=s.craftActions[actor]
    if f.state~="result" or not pending or pending.seq~=f.basis or pending.session~=session then return end
    s.craftActions[actor]=nil
    for _,slot in ipairs(pending.slots) do
        push("craft_materials",{t=at,seq=slot.seq,recipe=pending.recipe,itemID=f.itemID or pending.itemID,item=slot.item,
            slot=slot.slot,required=slot.required,quantity=slot.quantity,optionCount=slot.optionCount,
            actionSeq=pending.seq,craftSeq=seq,slotCount=pending.slotCount,capturedSlots=#pending.slots})
    end
end

readers["item.reagent@1"]=function(seq,f)
    local s=P.state
    local pending=s.craftActions[s.actor]
    if not pending or pending.seq~=f.action or pending.session~=s.questSession or not f.slot or pending.seen[f.slot] then return end
    pending.seen[f.slot]=true
    local count,only,seen=0,nil,{}
    for _,item in ipairs(f.options or {}) do
        if not seen[item] then seen[item]=true; count,only=count+1,item end
    end
    pending.slots[#pending.slots+1]={seq=seq,slot=f.slot,required=f.required,quantity=f.quantity,
        item=count==1 and only or nil,optionCount=count}
end

readers["item.action@1"]=function(seq,f,at,_,session)
    if f.kind=="craft" then craftAction(seq,f,at); return end
    if f.state=="message-pushed" then
        local v=f.variant and P.state.variants[f.variant] or {}
        trace(at,session,"merchant",{itemID=v.item or num(f.itemID),item=v.name})
        return
    end
    if f.kind=="quest" and f.state=="received" then
        local s=P.state
        local v=f.variant and s.variants[f.variant] or {}
        local q=num(f.quest)
        local rec={t=at,seq=seq,quest=q,questName=q and s.questNames[q] or nil,item=v.item or num(f.itemID),name=v.name,
            quality=v.quality,quantity=num(f.quantity) or 1,variantRef=f.variant}
        indexLoot(rec)
        push("quest_items",rec)
        return
    end
    if f.kind=="use" and f.state=="cast-succeeded" then
        local s=P.state
        local v=f.variant and s.variants[f.variant] or {}
        local place=s.place[s.actor or 0]
        local rec={t=at,seq=seq,item=v.item or num(f.itemID),name=v.name,quality=v.quality,quantity=1,spell=num(f.spell),variantRef=f.variant,
            map=place and place.map,zone=place and place.zone}
        indexLoot(rec)
        push("item_use",rec)
        return
    end
    if f.kind~="loot" or f.state~="cleared" then return end
    local s=P.state
    local v=f.variant and s.variants[f.variant] or {}
    local qty=num(f.quantity) or 1
    local ref=f.context
    local windowMap=ref and s.lootAt[ref] or nil
    local map=num(f.map) or windowMap
    -- The recorded position is where the player opened the loot window.
    local pos=ref and windowMap and windowMap==map and s.lootXY[ref]
    local base={t=at,seq=seq,item=v.item or num(f.itemID),name=v.name,quality=v.quality,quantity=qty,variantRef=f.variant,
        map=map,x=pos and pos.x or nil,y=pos and pos.y or nil,fishing=ref and s.lootFish[ref] or nil}
    local src=f.basis and s.lootSrc[f.basis]
    local parts
    if src and #src.guids==1 then
        parts={{guid=src.guids[1],quantity=qty}}
    elseif src and #src.guids>1 then
        local sum,complete=0,true
        for i=1,#src.guids do local c=src.counts[i]; if c and c>0 then sum=sum+c else complete=false end end
        if complete and sum==qty then
            parts={}
            for i,guid in ipairs(src.guids) do parts[#parts+1]={guid=guid,quantity=src.counts[i]} end
        end
    end
    if not parts then indexLoot(base); push("loot",base); return end
    for _,p in ipairs(parts) do
        local rec={}
        for k,val in pairs(base) do rec[k]=val end
        local kind=sourceKind(p.guid)
        rec.sourceKind=kind
        if kind=="object" then rec.objectId=npcOf(p.guid) end
        if kind=="creature" then
            local c=creature(p.guid,ref)
            rec.npc,rec.target,rec.targetLevel,rec.levelDiff=c.npc,c.target,c.targetLevel,c.levelDiff
            rec.map=rec.map or c.map
            linkLootKill(rec,p.guid)
        end
        rec.quantity=p.quantity
        indexLoot(rec)
        push("loot",rec)
    end
end
readers["combat.message@1"]=function(seq,f,at)
    if f.kind~="xp-kill" or not num(f.amount) then return end
    local s=P.state
    local level=f.name and s.nameLevels[f.name]
    local own=s.xp[s.actor or 0]
    push("xp_kills",{t=at,seq=seq,target=f.name,amount=num(f.amount),targetLevel=level,
        levelDiff=level and own and own.level and level-own.level or nil})
end
readers["item.lootkind@1"]=function(seq,f,at)
    if f.context then remember(P.state.lootFish,P.state.lootFishOrder,f.context,f.fishing==true and "fishing" or "other",256) end
    if f.fishing~=true then return end
    local map=f.context and P.state.lootAt[f.context] or nil
    local pos=map and P.state.lootXY[f.context]
    push("fishing",{t=at,seq=seq,map=map,x=pos and pos.x or nil,y=pos and pos.y or nil})
end
readers["craft.seen@1"]=function(seq,f,at)
    if f.self~=true or type(f.item)~="string" then return end
    local id=tonumber(f.item:match("|Hitem:(%d+)"))
    local rec={t=at,seq=seq,item=f.item,count=num(f.count) or 1,itemID=id,
        name=f.item:match("|h%[(.-)%]|h") or (not f.item:find("|",1,true) and f.item) or (id and P.state.itemNames[id]) or nil}
    if id then
        P.state.craftedItems[id]=true
        if rec.name then P.state.craftedNames[rec.name]=true end
        -- valued() works on item/quantity; the record keeps "item" as the original text for existing views
        local probe={item=id,quantity=rec.count}
        valued(probe)
        rec.vendorValue,rec.auctionValue,rec.marketValue,rec.priceSource=probe.vendorValue,probe.auctionValue,probe.marketValue,probe.priceSource
        local s=P.state
        local l=s.craftByItem[id] or {}; l[#l+1]=rec; s.craftByItem[id]=l
    end
    push("crafts",rec)
end
local function revalueCrafts(id)
    for _,rec in ipairs(P.state.craftByItem[id] or {}) do
        local probe={item=id,quantity=rec.count}
        valued(probe)
        rec.vendorValue,rec.auctionValue,rec.marketValue,rec.priceSource=probe.vendorValue,probe.auctionValue,probe.marketValue,probe.priceSource
    end
end
P.revalueCrafts=revalueCrafts
readers["craft.seen@2"]=readers["craft.seen@1"]
readers["craft.seen@3"]=readers["craft.seen@1"]
local function nameOf(label,id)
    if type(label)=="string" and label~="" then return label end
    return type(id)=="number" and ("#"..id) or nil
end
readers["quest.state@1"]=function(seq,f,at)
    if f.quest and f.title then P.state.questNames[f.quest]=f.title end
    if f.quest and (f.state=="accepted" or f.state=="removed" or f.state=="turned-in") then
        P.state.objectiveHave[f.quest]=nil
    end
    -- R4-287: "current" marks the newest row of every quest that is still in the log
    local who=tostring(P.state.actor).."\0"..tostring(f.quest)
    local known=P.state.questNow[who]
    if known then known.current=false end
    local rec={t=at,seq=seq,id=f.quest,name=nameOf(f.title or known and known.title,f.quest),state=f.state,
        level=f.level or f.state=="complete" and known and known.level or nil,xp=f.xp,money=f.money,
        complete=(f.state=="complete" or f.state=="turned-in") or type(f.complete)=="boolean" and f.complete or nil,
        current=f.quest~=nil and (f.state=="accepted" or f.state=="present" or f.state=="complete")}
    push("quests",rec)
    P.state.questNow[who]=rec.current and rec or nil
    if not rec.current then
        for _,row in pairs(P.state.objectiveNow[who] or {}) do row.current=false end
        P.state.objectiveNow[who]=nil
    end
end
P.QUEST_KILL_WINDOW=2
readers["quest.objective@1"]=function(seq,f,at)
    local s=P.state
    local q,i=num(f.quest),num(f.index)
    if not q or not i then return end
    local objectives=s.objectiveHave[q] or {}
    s.objectiveHave[q]=objectives
    -- R4-289: "current" marks the newest row of every objective of a quest in the log
    local who=tostring(s.actor).."\0"..tostring(q)
    local newest=s.objectiveNow[who] or {}
    s.objectiveNow[who]=newest
    if newest[i] then newest[i].current=false end
    local have=num(f.have)
    local before=objectives[i]
    objectives[i]=have
    local gain=have and before and have>before and have-before or nil
    local rec={t=at,seq=seq,quest=q,questName=s.questNames[q] or ("#"..q),index=i,text=f.text,have=have,need=num(f.need),
        done=type(f.done)=="boolean" and f.done or nil,gain=gain,current=true}
    newest[i]=rec
    local k=s.lastKill
    if gain and k and not k.quest and at-k.t>=0 and at-k.t<=P.QUEST_KILL_WINDOW then
        k.quest,k.questName=q,rec.questName
        rec.kill=k.name
        touch(s)
    end
    -- Item pickups and other objectives can also advance near a kill. For creature loot,
    -- require one monster credit and a single recent kill candidate.
    local previous=s.previousKill
    if f.kind=="monster" and gain==1 and k and not k.lootQuest
        and at>=k.t and at-k.t<=P.QUEST_KILL_WINDOW
        and (not previous or at-previous.t>P.QUEST_KILL_WINDOW) then
        k.lootQuest,k.lootQuestName=q,rec.questName
        for _,loot in ipairs(k.lootRows or {}) do
            loot.lootQuest,loot.lootQuestName=q,rec.questName
        end
        k.lootRows=nil
    end
    push("quest_objectives",rec)
end
readers["achievement.earned@1"]=function(seq,f,at)
    push("achievements",{t=at,seq=seq,id=f.id,name=nameOf(f.name,f.id),points=f.points,again=f.again==true})
end
readers["collection.unlock@1"]=function(seq,f,at)
    push("collection",{t=at,seq=seq,id=f.id,kind=f.kind,item=f.item,name=nameOf(f.name,f.id or f.item) or f.kind,
        state=f.removed==true and "removed" or "unlocked"})
end
readers["pvp.objective@1"]=function(seq,f,at)
    push("pvp_objective",{t=at,seq=seq,text=f.text,value=f.value,max=f.max,left=f.left,right=f.right,map=f.map})
end
-- R4-238: WoW Forever writes first name and surname in its messages, UnitName("player") gives the first name alone.
-- Before, no duel won or lost and no own roll was ever recognised there.
function P.isMe(me,name)
    if type(me)~="string" or type(name)~="string" or me=="" then return false end
    if name==me then return true end
    local after=name:sub(1,#me)==me and name:sub(#me+1,#me+1)
    return after==" " or after=="-"
end
-- A duel begins with the countdown of the client. It ended without a result when no winner is named within a few
-- seconds; a request that was turned down never began and gets no result at all.
P.DUEL_LAG=5
-- R4-267: the list of rolls names the encounter of an item. It is read again after a reload, so an item belongs to a
-- fight only if a roll for it began after the fight.
P.DROP_SECONDS=600
function P.bossDrop(item,at,encounter,link)
    local s=P.state
    local who=s.actor or 0
    local d=s.dropBoss[item]
    if encounter then
        local all,fight=s.bosses[who],nil
        for i=all and #all or 0,1,-1 do if all[i].id==encounter and all[i].rec then fight=all[i]; break end end
        if not fight or at-fight.stop>P.DROP_SECONDS then return end
        if not d or d.fight~=fight then d={fight=fight}; s.dropBoss[item]=d end
        d.name=d.name or type(link)=="string" and link:match("|h%[(.-)%]|h") or nil
    end
    if not d or d.fight.rec.actor~=s.actor or at-d.fight.stop>P.DROP_SECONDS or (s.rollSeen[item] or 0)<d.fight.stop-5 then return end
    local rec=d.fight.rec
    if not d.done then
        d.done=true
        rec.dropCount=(rec.dropCount or 0)+1
        local name=d.name or s.itemNames[item]
        if name then rec.drops=(rec.drops and rec.drops..", " or "")..name end
        local list=s.records.rolls
        for i=#list,1,-1 do
            local r=list[i]
            if r.t<d.fight.stop-5 then break end
            if r.item==item and r.actor==s.actor then r.boss=rec.boss end
        end
        touch(s)
    end
    return rec.boss
end
readers["loot.roll@1"]=function(_,f,at)
    local item=num(f.itemID)
    if item then P.state.rollSeen[item]=at; P.bossDrop(item,at) end
end
readers["loot.rollresult@1"]=function(_,f,at)
    local item,encounter=num(f.itemID),f.source=="encounter" and type(f.key)=="string" and tonumber(f.key:match("^(%d+):")) or 0
    if item and encounter>0 then P.bossDrop(item,at,encounter,f.item) end
end
readers["loot.rollresult@2"]=readers["loot.rollresult@1"]
readers["encounter.state@1"]=function(seq,f,at)
    local s=P.state
    local who=s.actor or 0
    local all=s.bosses[who]
    if not all then all={}; s.bosses[who]=all end
    -- the client and boss add-ons report the same encounter
    local last=all[#all]
    if f.state=="start" or f.state=="pull" then
        if not last or last.stop or at-last.start>10 then all[#all+1]={name=f.name,start=at} end
        last=all[#all]
        last.name=last.name or f.name
    elseif last and not last.stop then last.stop,last.name=at,last.name or f.name
    elseif not last or at-last.stop>10 then last={name=f.name,start=at,stop=at}; all[#all+1]=last end
    -- boss add-ons number their fights differently; only the client's number is also the one of its rolls
    if f.source=="client" then last.id=tonumber(f.id) or last.id; last.client=last.stop~=nil end
    if not last.stop then return end
    local rec=last.rec
    if not rec then
        local visit=s.visit and s.visit.actor==s.actor and s.visit or nil
        rec={t=last.stop,seq=seq,start=last.start,seconds=last.stop>last.start and last.stop-last.start or nil,won=false,dropCount=0,
            instanceName=visit and visit.instanceName,instanceId=visit and visit.instanceId}
        last.rec=rec
        push("boss_fights",rec)
    end
    rec.boss,rec.encounter,rec.difficulty,rec.size=last.name,last.id,num(f.difficulty) or rec.difficulty,num(f.size) or rec.size
    if f.source=="client" or not last.client then rec.won=f.success==true or f.state=="kill" end
end
readers["duel.state@1"]=function(seq,f,at)
    local s=P.state
    local rec={t=at,seq=seq,stage=f.stage,opponent=f.opponent}
    local who=s.actor or 0
    local d=s.duel[who]
    if f.stage=="requested" then s.duel[who]={opponent=f.opponent}
    elseif f.stage=="finished" and d then
        if d.start and not d.result then
            rec.result,rec.seconds="none",math.max(0,at-d.start)
            rec.opponent=rec.opponent or d.opponent
            d.open=rec
        end
        d.start=nil
    end
    push("duels",rec)
end
-- R4-238: LOOT_ROLL_* lines. A choice, the number rolled and the win arrive as separate lines with the same roll number;
-- they become one row per roll and player. Older rows kept the roll number as "roll".
local ROLL_CHOICE={NEED="need",GREED="greed",PASSED="pass",DISENCHANT="disenchant",ROLLED_NEED="need",ROLLED_GREED="greed",ROLLED_DE="disenchant",
    WON_NO_SPAM_NEED="need",WON_NO_SPAM_GREED="greed",WON_NO_SPAM_DE="disenchant"}
local LINK_QUALITY={["9d9d9d"]=0,ffffff=1,["1eff00"]=2,["0070dd"]=3,a335ee=4,ff8000=5}
P.ROLL_SECONDS=300
local function lootRoll(seq,f,at)
    local what=type(f.kind)=="string" and f.kind:match("^LOOT_ROLL_(.+)$")
    if not what or what=="ALL_PASSED" then return end
    local s=P.state
    local own=what:match("_SELF$")~=nil or what=="YOU_WON"
    what=what:gsub("_SELF$","")
    local me=s.own[s.actor]
    local player=not own and type(f.player)=="string" and f.player or nil
    if player and P.isMe(me,player) then own=true end
    if own then player=me end
    local link=type(f.item)=="string" and f.item or ""
    local item=num(f.itemID) or tonumber(link:match("|Hitem:(%d+)"))
    local id,rolled=num(f.rollID),num(f.roll)
    if rolled and rolled>1000 then id,rolled=id or rolled,nil end
    if not (player or own) or not (item or id) then return end
    if item then s.rollSeen[item]=at end
    local list=s.records.rolls
    local rec
    for i=#list,math.max(1,#list-400),-1 do
        local r=list[i]
        if at-r.t>P.ROLL_SECONDS then break end
        if r.player==player and r.own==own and r.actor==s.actor then
            if id and r.rollID==id or not (id and r.rollID) and r.item==item and not r.won then rec=r; break end
        end
    end
    if not rec then
        local quality=tonumber(link:match("|cnIQ(%d)")) or LINK_QUALITY[(link:match("|c%x%x(%x%x%x%x%x%x)") or ""):lower()]
        rec={t=at,seq=seq,rollID=id,item=item,quality=quality,player=player,own=own,won=false}
        push("rolls",rec)
    else touch(s) end
    rec.rollChoice=ROLL_CHOICE[what] or rec.rollChoice
    rec.rolled=rolled or rec.rolled
    if what:find("WON",1,true) then rec.won=true end
    if rec.item then rec.boss=rec.boss or P.bossDrop(rec.item,at) end
end
readers["loot.message@1"],readers["loot.message@2"],readers["loot.message@3"]=lootRoll,lootRoll,lootRoll
-- DUEL_WINNER, DUEL_WINNER_KNOCKOUT, DUEL_WINNER_RETREAT: values = winner, loser
local DUEL_FORMATS={DUEL_WINNER="win",DUEL_WINNER_KNOCKOUT="knockout",DUEL_WINNER_RETREAT="retreat"}
readers["game.notice@2"]=function(seq,f,at)
    local v=f.values
    if f.format=="DUEL_COUNTDOWN" and type(v)=="table" and tonumber(v[1]) then
        local who=P.state.actor or 0
        local d=P.state.duel[who]
        if not d or d.result or d.open then d={opponent=d and not (d.result or d.open) and d.opponent or nil}; P.state.duel[who]=d end
        d.start=at+tonumber(v[1])
        return
    end
    local how=DUEL_FORMATS[f.format]
    if not how or type(v)~="table" then return end
    -- the names stand in the order of the line; the client may name the loser first ("%2$s has fled from %1$s")
    local format=_G[f.format]
    if type(format)=="string" and (format:find("%2$s",1,true) or 1e9)<(format:find("%1$s",1,true) or 0) then v={v[2],v[1]} end
    local me=P.state.own[P.state.actor]
    local result,opponent="unknown",nil
    if P.isMe(me,v[1]) then result,opponent="won",v[2]
    elseif P.isMe(me,v[2]) then result,opponent=how=="retreat" and "fled" or "lost",v[1] end
    if result=="unknown" then return end -- someone else's duel nearby
    local who=P.state.actor or 0
    local d=P.state.duel[who]
    local seconds
    if d then
        seconds=d.start and math.max(0,at-d.start) or nil
        if d.open and at-d.open.t<=P.DUEL_LAG then
            -- the winner was named after the end: that end has its result after all
            seconds=d.open.seconds
            d.open.result,d.open.seconds=nil,nil
            touch(P.state)
        end
    end
    P.state.duel[who]={result=true}
    push("duels",{t=at,seq=seq,stage="result",opponent=opponent,result=result,seconds=seconds})
end
readers["player.xp@1"]=function(seq,f,at)
    local s=P.state
    local level,xp,max=num(f.level),num(f.xp),num(f.max)
    -- per character: snapshots of two characters must not be compared
    local who=s.actor or 0
    local prev=s.xp[who]
    if level and xp then s.xp[who]={level=level,xp=xp,max=max} end
    if not (prev and level and xp) then return end
    local gain
    if level==prev.level then
        if xp>prev.xp then gain=xp-prev.xp end
    elseif level==prev.level+1 and prev.max then
        gain=math.max(prev.max-prev.xp,0)+xp
    end
    local place=s.place[who]
    if gain and gain>0 then push("xp",{t=at,seq=seq,amount=gain,level=level,levelUp=level>prev.level,rested=num(f.rested),max=max,trigger=f.trigger,
        map=place and place.map,zone=place and place.zone}) end
end
-- R4-313: the rank of a reputation (1 hated .. 8 exalted) and the progress in percent. The client gives the whole
-- standing and the threshold of the next rank; any other threshold (friendships) says no rank.
P.RANKS={{-6000,-42000,1},{-3000,-6000,2},{0,-3000,3},{3000,0,4},{9000,3000,5},{21000,9000,6},{42000,21000,7}}
P.RANK_NAMES={{"Hasserfüllt","Hated"},{"Feindselig","Hostile"},{"Unfreundlich","Unfriendly"},{"Neutral","Neutral"},
    {"Freundlich","Friendly"},{"Wohlwollend","Honored"},{"Respektvoll","Revered"},{"Ehrfürchtig","Exalted"}}
function P.standingLevel(list,value,maximum)
    if type(value)~="number" or type(maximum)~="number" then return nil end
    if list~="faction" then return maximum>0 and math.floor(math.min(100,value/maximum*100)) or nil end
    if value>=42000 and maximum>=42000 and maximum<=43000 then return 100,8 end
    for _,r in ipairs(P.RANKS) do
        if maximum==r[1] and value>=r[2] and value<r[1] then return math.floor((value-r[2])/(r[1]-r[2])*100),r[3] end
    end
end
-- R4-189: value and course of reputation, skills, currencies and durability
local function standing(seq,at,list,key,value,maximum,before)
    local s=P.state
    -- R4-301: a row of the durability names the piece that is worn there
    local worn=list=="durability" and s.worn[tostring(s.actor).."\0"..tostring(key)] or nil
    local id=tostring(s.actor).."\0"..tostring(list).."\0"..tostring(key)
    local old=s.standing[id]
    if old and old.value==value and old.maximum==(maximum or old.maximum) and old.item==(worn or old.item) then return end
    if before==nil then before=old and old.value end
    if old then old.current=false end
    local rec={t=at,seq=seq,list=list,key=key,name=E.progressName(list,key) or key,value=value,maximum=maximum or old and old.maximum,
        gain=value and before and value-before or nil,current=value~=nil,item=worn}
    rec.percent,rec.reaction=P.standingLevel(list,value,rec.maximum)
    push("standings",rec)
    s.standing[id]=rec
end
readers["progress.list@1"]=function(seq,f,at)
    if type(f.keys)~="table" or type(f.values)~="table" then return end
    local here={}
    for i,key in ipairs(f.keys) do here[key]=true; standing(seq,at,f.list,key,num(f.values[i]),num(type(f.maxima)=="table" and f.maxima[i] or nil)) end
    -- a full list without an entry: it is gone (a collapsed header hides entries, then nothing is known)
    if (f.collapsed or 0)==0 then
        local prefix=tostring(P.state.actor).."\0"..tostring(f.list).."\0"
        for id,rec in pairs(P.state.standing) do
            if id:sub(1,#prefix)==prefix and not here[id:sub(#prefix+1)] then rec.current=false; P.state.standing[id]=nil end
        end
    end
end
readers["progress.change@1"]=function(seq,f,at)
    if f.removed then
        local id=tostring(P.state.actor).."\0"..tostring(f.list).."\0"..tostring(f.key)
        if P.state.standing[id] then P.state.standing[id].current=false; P.state.standing[id]=nil end
        return
    end
    standing(seq,at,f.list,f.key,num(f.value),num(f.maximum),num(f.before))
end
-- R4-189: stays in dungeons and raids. The number of the copy comes from the creatures seen inside (their GUID
-- names it). Without one, coming back within VISIT_BACK seconds counts as the same copy: the way back after a death
-- is far more common than a reset.
P.VISIT_KINDS={party=true,raid=true}
P.VISIT_BACK,P.VISIT_HOUR=1800,3600
local function visitFresh(rec,fresh)
    rec.fresh=fresh
    rec.freeAt=fresh and rec.start+P.VISIT_HOUR or nil
end
function P.visitCopy(guid)
    local s=P.state
    local rec=s.visit
    if not rec or rec.copy or rec.actor~=s.actor or type(guid)~="string" then return end
    local kind,instance,copy=guid:match("^(%a+)%-%d+%-%d+%-(%d+)%-(%d+)%-")
    instance,copy=tonumber(instance),tonumber(copy)
    -- a pet keeps the number of the place where it was called
    if kind=="Pet" or not copy or copy==0 or instance~=rec.instanceId then return end
    rec.copy=copy
    local key=tostring(rec.actor)..":"..instance..":"..copy
    visitFresh(rec,not s.visitCopies[key])
    s.visitCopies[key]=true
end
local function visitZone(seq,f,at)
    local s=P.state
    local rec=s.visit
    local kind,id=f.instanceType,num(f.instance)
    if rec and rec.actor==s.actor and P.VISIT_KINDS[kind] and rec.instanceId==id and at-rec.t<=P.VISIT_BACK then return end
    if rec then rec.inside=false; s.visit=nil end
    if not P.VISIT_KINDS[kind] then return end
    local back
    for i=#s.records.dungeon_visits,1,-1 do
        local old=s.records.dungeon_visits[i]
        if old.actor==s.actor and old.instanceId==id then back=at-old.t<=P.VISIT_BACK; break end
    end
    rec={t=at,seq=seq,start=at,seconds=0,instanceName=f.instanceName,instance=kind,instanceId=id,difficulty=num(f.difficulty),
        map=num(f.map),inside=true}
    visitFresh(rec,not back)
    push("dungeon_visits",rec)
    s.visit=rec
end
readers["world.zone@1"]=function(seq,f,at)
    visitZone(seq,f,at)
    P.state.place[P.state.actor or 0]={map=num(f.map),zone=f.zone}
    push("zones",{t=at,seq=seq,map=f.map,zone=f.zone,subzone=f.subzone,instance=f.instanceType,
        difficulty=f.difficulty,instanceName=f.instanceName})
end
-- R4-41: distance covered in one block, from the world position (centi-yards, column 4/5 as differences).
-- Taxi flights, missing positions and jumps over 200 yards between two rows (portals, teleports) do not count.
-- R4-43: jumps are the moments the client starts reporting "falling" on foot (not flying, swimming or on a
-- taxi). Falling off a ledge counts too; the client does not tell a jump apart.
-- R4-87: a jump on level ground lasts up to about one second (measured 22.12.2026: 397 of 467 episodes); from
-- LONG_FALL on it was a ledge, a long way down or a slow fall.
local TAXI=2^6
local LONG_FALL=1500
local function bit(flags,value) return flags%(2*value)>=value end
local function movementSums(data)
    if type(data)~="string" then return 0,0 end
    local wx,wy,px,py=nil,nil,nil,nil
    local total,jumps,air,ridden=0,0,false,0
    local airMs,episode,long=0,0,0
    local glideMs,previousGlide,glideMeasured=0,false,false
    for line in data:gmatch("[^;]+") do
        local dt,_,_,dx,dy,_,_,fl=line:match("^([^,]*),([^,]*),([^,]*),([^,]*),([^,]*),([^,]*),([^,]*),([^,]*)")
        dx,dy=tonumber(dx),tonumber(dy)
        if dx then wx=(wx or 0)+dx end
        if dy then wy=(wy or 0)+dy end
        local flags=tonumber(fl) or 0
        local taxi=bit(flags,TAXI)
        local known=bit(flags,2^13)
        local gliding=known and bit(flags,2^12)
        if known and previousGlide then glideMs=glideMs+(tonumber(dt) or 0) end
        glideMeasured=glideMeasured or known
        previousGlide=gliding
        local falling=bit(flags,1) and not bit(flags,2) and not bit(flags,4) and not taxi
        if falling and not air and not gliding then jumps=jumps+1 end
        if air then
            local ms=tonumber(dt) or 0
            airMs=airMs+ms; episode=episode+ms
            if not falling then if episode>=LONG_FALL then long=long+1 end episode=0 end
        end
        air=falling
        if dx and dy and wx and wy and not taxi then
            if px then
                local d=math.sqrt((wx-px)^2+(wy-py)^2)/100
                if d<=200 then
                    total=total+d
                    -- R4-285: the part of the way on a mount (bit 5 of the recorded flags)
                    if bit(flags,2^4) then ridden=ridden+d end
                end
            end
            px,py=wx,wy
        else
            px,py=nil,nil
        end
    end
    if episode>=LONG_FALL then long=long+1 end
    return math.floor(total*10+0.5)/10,jumps,glideMeasured and glideMs/1000 or nil,airMs/1000,long,math.floor(ridden*10+0.5)/10
end
P.movementSums=movementSums
function P.blockYards(data) return (movementSums(data)) end

-- Distance metrics share one calculation of the current block. The journal still writes full blocks.
local previewData,previewYards
function P.pendingDistance(from,to,actor)
    local movement=ns.MovementJournal
    local current=movement and movement.pending()
    if not current or not current.t or current.t<from or current.t>to or (actor~=nil and current.actor~=actor) then return end
    local data=current.pending.data
    if data~=previewData then
        previewData,previewYards=data,P.blockYards(data)
    end
    return previewYards
end
function P.blockJumps(data) local _,jumps=movementSums(data); return jumps end
local function block(seq,f,at,_,session)
    local place=P.state.place[P.state.actor or 0]
    local rec={t=at,seq=seq,map=f.map,zone=place and place.zone,samples=f.samples or 0,session=session,trackDay=f.trackDay}
    if not f.trackDay then rec.yards,rec.jumps,rec.glideSeconds,rec.airSeconds,rec.longFalls,rec.mountedYards=movementSums(f.data) else P.state.trackRange=nil end
    push("movement",rec)
    P.lastMovement=rec
end
readers["movement.block@1"]=block
readers["movement.block@2"]=block
readers["combat.state@1"]=function(seq,f,at,_,session)
    if not session or session<=0 then return end
    local s=P.state
    if f.state=="combat-start" then
        s.combatOpen[session]={start=at,map=f.map,actor=s.actor}
        for _,rec in ipairs(s.ammoWait[session] or {}) do
            if at-rec.t<=P.SHOT_LEAD then rec.inCombat=true end
        end
        s.ammoWait[session]=nil
    elseif f.state=="combat-end" then
        local prior=s.combatOpen[session]
        s.combatOpen[session]=nil
        s.combatEnd[session]=at
        if prior and prior.actor==s.actor and prior.start<=at then
            push("combat_intervals",{t=at,seq=seq,start=prior.start,seconds=at-prior.start,
                map=prior.map,session=session})
        end
    end
end
readers["session.started@1"]=function(seq,f,at)
    local list=P.state.sessions
    if list[#list] then closeSession(list[#list].seq) end
    list[#list+1]={seq=seq,start=at}
end

-- What was known before the loaded period (History.lua, H.refs): later rows point to it.
local REFS={
    actor=function(seq,_,name,guid) readers["identity.actor@1"](seq,{name=name,guid=guid}) end,
    item=function(seq,_,id) readers["item.variant@1"](seq,{itemID=id}) end,
    detail=function(seq,_,variant,name,quality,class,subclass,sell,bind)
        readers["item.detail@1"](seq,{variant=variant,name=name,quality=quality,class=class,subclass=subclass,sell=sell,bind=bind})
    end,
    price=function(seq,at,item,id,source,price) readers["price.external@1"](seq,{item=item,itemID=id,source=source,price=price},at) end,
    quest=function(_,_,id,title) if id and title then P.state.questNames[id]=title end end,
}
local function indexRefs(list,first)
    for _,r in ipairs(list) do
        local use=REFS[r[1]]
        if use and num(r[3]) and r[3]<first then use(r[3],r[4],r[5],r[6],r[7],r[8],r[9],r[10],r[11]) end
    end
end

-- Rows of these kinds add nothing to the index but their place and time: their values stay unread until something
-- shows them (R4-225).
local function headerOnly(kind) return not readers[kind] and not GENERIC[kind] and kind~="chat.message@1" end
P.headerOnly=headerOnly
-- Rows whose values nobody keeps while the index is being built: queries and events without a reader of their own.
local PASSING={}
function P.passing(kind)
    local v=PASSING[kind]
    if v==nil then v=GENERIC[kind]~=nil and not readers[kind]; PASSING[kind]=v end
    return v
end
local ONE,NONE={false},{}
local sessionKind=setmetatable({},{__index=function(t,kind) local v=kind:sub(1,8)=="session."; t[kind]=v; return v end})
local function index(seq,kind,fields,at,session,st,actor)
    local s=P.state
    if seq<=s.upto then return end
    s.upto=seq
    actor=P.character(actor)
    local context=s.actor~=actor or s.questSession~=session or kind=="coverage.gap@1" or kind=="journal.recording@1"
        or sessionKind[kind] or not s.first
    if context then
        if s.lastKill then s.lastKill.lootRows=nil end
        s.actor,s.questSession=actor,session
        s.lastKill,s.previousKill=nil,nil
        s.killsByGuid,s.killOrder,s.objectiveHave={},{},{}
    end
    if kind=="coverage.gap@1" or kind=="journal.recording@1" then
        s.combatOpen,s.craftActions={},{}
    elseif kind=="session.ended@1" and session then
        s.combatOpen[session]=nil
        local pending=s.craftActions[actor]
        if pending and pending.session==session then s.craftActions[actor]=nil end
    end
    if type(at)~="number" then return end
    if not s.first or at<s.first then s.first=at end
    if not s.last or at>s.last then s.last=at end
    local part=math.floor(seq/P.PART)
    if at>(s.segLast[part] or 0) then s.segLast[part]=at end
    local visit=s.visit
    if visit and visit.actor==actor and at>visit.t and (kind~="world.zone@1" or at-visit.t<=P.VISIT_BACK) and kind~="session.started@1" then visit.t,visit.seconds=at,at-visit.start end
    local reader=readers[kind]
    if reader then reader(seq,fields or {},at,st,session) end
    if session and active(kind,fields,(kind=="movement.block@1" or kind=="movement.block@2") and P.lastMovement or nil) then
        activity(at,session)
    end
    local generic=GENERIC[kind]
    for _,query in ipairs(not generic and NONE or generic=="st" and type(fields)=="table" and type(fields.names)=="table" and fields.names
        or ONE) do
        local gid,p,name=genericSourceId(kind,fields,query or nil)
        if gid then
            local src=genericSource(gid,p,name)
            local seqs=s.rawSeq[gid]
            if not seqs then seqs={}; s.rawSeq[gid]=seqs; s.rawFirst[gid]=at end
            K.add(seqs,seq)
            local list=s.rawRec[gid]
            if list then genericDecode(src,list,seq,kind,fields,at,session,actor) end
            for _,lid in ipairs(listsOf[gid] or NONE) do
                if s.rawRec[lid] then genericDecode(P.sources[lid],s.rawRec[lid],seq,kind,fields,at,session,actor) end
            end
        end
    end
    local rid=s.rawKey[kind]
    if rid==nil then
        rid=rawSource(kind,st and st.schemas and st.schemas[kind]) or false
        s.rawKey[kind]=rid
    end
    if rid then
        local seqs=s.rawSeq[rid]
        if not seqs then seqs={}; s.rawSeq[rid]=seqs; s.rawFirst[rid]=at; s.rawLast[rid]={} end
        K.add(seqs,seq)
        s.rawLast[rid][actor or 0]=seq
        if s.ready and fields and not s.building then P.keepCurrent(rid,actor or 0,seq,at,session,fields) end
        local list=s.rawRec[rid]
        if list then list[#list+1]=rawRecord(seq,fields,at,session,actor,P.sources[rid]) end
        for _,lid in ipairs(listsOf[rid] or NONE) do
            if s.rawRec[lid] then E.decode(P.sources[lid],s.rawRec[lid],seq,fields,at,session,actor) end
        end
    end
    s.version=s.version+1
    -- QA-054: which results this row can change (see P.stamp)
    if context or reader and not ISOLATED[kind] then s.common=s.common+1
    elseif ISOLATED[kind] then
        for _,id in ipairs(ISOLATED[kind]) do s.revision[id]=(s.revision[id] or 0)+1 end
    end
end

-- R4-225: the rows from seq on that count only by their header, in one go. Returns the first one that needs more.
local function headers(rows,before,seq,last,schemas,src)
    for q=seq,last do
        local r=rows[q-before]
        local kind=r and r[1]
        if not kind or not headerOnly(kind) or not schemas[kind] then return q end
        index(q,kind,nil,r[2] or nil,r[3],src,r[4])
    end
    return last+1
end

-- Live rows from Runtime:Emit. Ignored until the first build ran (it then catches up).
function P.add(seq,kind,fields,at,session,actor)
    local s=P.state
    if not s.ready or s.frozen then return end
    if seq~=s.upto+1 then
        -- R4-148 a: a row was missed (it failed or came in between). Before, every later row was ignored
        -- until the next /reload; now the index catches up on the next frame.
        if seq>s.upto+1 and not s.building and not s.catchUp then
            s.catchUp=true
            local timer=C_Timer and C_Timer.After
            local function go() s.catchUp=nil; if P.state==s then P.ensure() end end
            if timer then timer(0,go) else go() end
        end
        return
    end
    index(seq,kind,fields,at,session,store(),actor)
    P.sweep()
end

-- R2-11: raw sources for every journal type the store knows, also before the first row of a type.
-- R4-148 b: every query and every event OmniView records is a source from the start, not only after its
-- first row (the library showed a few building blocks after the installation and more after every /reload).
local genericKnown
function P.syncGeneric()
    local ES=ns.EventStream
    local events=ES and type(ES.registered)=="table" and #ES.registered>0 and ES.registered or nil
    local getters=type(ns.ClientGetters)=="table" and ns.ClientGetters or {}
    local key=#getters..":"..(events and #events or 0)
    if genericKnown==key then return end
    genericKnown=key
    for _,e in ipairs(getters) do
        if type(e[1])=="string" and e[1]~="" then genericSource(P.RAW.."st."..e[1],"st",e[1]) end
    end
    for _,name in ipairs(events or {}) do
        if type(name)=="string" and name~="" then genericSource(P.RAW.."ev."..name,"ev",name) end
    end
    P.rawFieldRevision=P.rawFieldRevision+1
end
-- R4-189: an event the client has not registered yet (or has not sent so far) is a valid source all the same
local eventNames
function P.defineEvents(id)
    local ES=ns.EventStream
    if not (ES and ES.records) then return end
    if not eventNames then
        eventNames={}
        for _,name in ipairs(ns.ClientEvents or {}) do eventNames[name]=true end
    end
    if id then
        local name=id:match("^raw:ev%.([%u%d_]+)$")
        if name and eventNames[name] and ES.records(name) then genericSource(id,"ev",name) end
        return
    end
    for name in pairs(eventNames) do if ES.records(name) and not P.sources[P.RAW.."ev."..name] then genericSource(P.RAW.."ev."..name,"ev",name) end end
end
-- R4-225: every evaluation of every element comes through here. Types that are known already cost nothing; before,
-- the fields of all 219 types were worked out again each time (136 KB of waste per evaluation).
local syncedType={}
function P.syncRaw(st)
    P.syncGeneric()
    st=st or store()
    if not st or type(st.schemas)~="table" then return end
    for key,schema in pairs(st.schemas) do
        if syncedType[key]~=schema then
            rawSource(key,schema)
            syncedType[key]=schema
        end
    end
end

P.STALL_SECONDS=5
-- Index work shares visible frames with the world and other add-ons. Keep a
-- small but nonzero budget on slow frames so the index can still finish.
-- R4-224 (21.12.2026, "die elemente sollten so schnell es geht laden"): up to 3 instead of 2 ms on a fast frame; a
-- frame of the game itself plus OmniView's share still stays within FRAME_AIM
-- R4-224 (21.12.2026, dev7: "die elemente laden immernoch genauso langsam", "performance muss trotzdem besser werden"):
-- 22.12.2026 (owner, picture with 61 %: "die cpu immernoch stark belastet"): the game's figure is OmniView's share of
-- the last 60 frames. Loading took up to 10 ms of a frame, and every loading job took its own few milliseconds on
-- top. All of them now wait in one queue (P.later) and share one budget: SHARE of the frame, SHARE_OPEN while the
-- window is open and somebody waits for it, minus what OmniView already used in this frame.
P.FRAME_MIN,P.FRAME_MAX,P.FRAME_AIM,P.COMBAT_MS=0.5,3,1000/60,0.5
P.SHARE,P.SHARE_OPEN,P.FRAME_OPEN,P.FLOOR=0.25,0.5,6,0.06
function P.frameMs(gap,used)
    if type(InCombatLockdown)=="function" and InCombatLockdown() then return P.COMBAT_MS end
    if not gap or not used or gap>250 then return P.FRAME_MIN end
    local game=math.max(0,gap-used)
    local S=ns.UI and ns.UI.Standalone
    local open=S and S.IsShown and S.IsShown()
    local share=open and P.SHARE_OPEN or P.SHARE
    local most=math.min(open and P.FRAME_OPEN or P.FRAME_MAX,game*share/(1-share),P.FRAME_AIM-game)
    -- a computer that never reaches 60 frames still gets on: a small part of its long frames
    most=math.max(most,math.min(2,game*P.FLOOR))
    local E=ns.Economy
    return math.max(P.FRAME_MIN,most-(E and E.frameLoad and E.frameLoad() or 0)/1000)
end
-- The queue: P.later(step,name) runs step once in one of the next frames. A step works until P.stopAt() and queues
-- itself again when something is left; the others get their turn first. Needs C_Timer and debugprofilestop.
local queue,sliceEnd,pumpedBy,pumpAt,pumpUsed={},nil,nil,nil,nil
function P.stopAt(ms) return sliceEnd or debugprofilestop()+(ms or 1) end
local function pump()
    pumpedBy=nil
    if type(debugprofilestop)~="function" then      -- no clock: every waiting step once
        for _=1,#queue do table.remove(queue,1)[1]() end
        if #queue>0 then P.wake() end
        return
    end
    local begin=debugprofilestop()
    local stop=begin+P.frameMs(pumpAt and begin-pumpAt,pumpUsed)
    pumpAt=begin
    local E=ns.Economy
    local at=begin
    for _=1,#queue do
        local job=table.remove(queue,1)
        sliceEnd=stop
        local ok,err=pcall(job[1])
        sliceEnd=nil
        local t=debugprofilestop()
        if E and E.tally then E.tally("load:"..job[2],math.floor((t-at)*1000)) end
        at=t
        if not ok and geterrorhandler then geterrorhandler()(err) end
        if at>=stop then break end
    end
    pumpUsed=at-begin
    if E and E.cost then E.cost("loading",begin,at) end
    if #queue>0 then P.wake() end
end
function P.wake()
    local after=C_Timer and C_Timer.After
    if after and pumpedBy~=after then pumpedBy=after; after(0,pump) end
end
function P.later(step,name)
    queue[#queue+1]={step,name or "other"}
    if not sliceEnd then P.wake() end
end
-- How much of the rows is read, 0..1 (nil: not building). Until the first row it is 0.
function P.progress()
    local s,st=P.state,store()
    if not st or s.ready or not s.building then return nil end
    local from=s.from or 0
    return math.max(0,math.min(1,(s.upto-from-(s.skipped or 0))/math.max(1,st.size-from-(s.gap or 0))))
end
-- Once the journal is open the index starts by itself for a player who uses the windows (opened in the last EARLY_DAYS
-- days), so it is mostly ready when the window opens. Everybody else pays neither time nor memory.
P.EARLY_DAYS=14
function P.startEarly()
    local timer=C_Timer and C_Timer.After
    local seen=type(OmniViewDB)=="table" and OmniViewDB.windowSeen
    local now=type(time)=="function" and time() or 0
    if not timer or type(seen)~="number" or now-seen>P.EARLY_DAYS*86400 then return false end
    timer(0,function() P.ensure() end)
    return true
end
-- Build or continue the index. Lazy: the first query or the OmniView window starts it.
-- With C_Timer a batch per frame, else synchronously (tests, logout).
function P.ensure()
    local s=P.state
    local st=store()
    if not st then return false end
    if s.stream~=st.data.stream then P.state=fresh(); s=P.state; s.stream=st.data.stream end
    P.syncRaw(st)
    if s.ready and (s.upto>=st.size or s.frozen) then return true end
    local clockNow=type(GetTime)=="function" and GetTime() or nil
    if s.building then
        -- R4-148 a: a build whose frame chain ended (error in a frame, lost timer) restarts after a few seconds
        -- instead of showing "building" until the next /reload
        if not (clockNow and s.stepAt and clockNow-s.stepAt>P.STALL_SECONDS) then return false end
        if ns.Diag then ns.Diag.warn("provider","index stalled at %d of %d, restarting",s.upto,st.size) end
    end
    s.building=true
    s.buildId=(s.buildId or 0)+1
    local buildId=s.buildId
    s.stepAt=clockNow
    local started=type(debugprofilestop)=="function" and debugprofilestop() or nil
    local src,covered,first=rows(st)
    s.view=src
    -- R4-225: the index of the last session is opened and only the rows after it are read (Workspace/Snapshot.lua)
    local Kept=ns.WorkspaceSnapshot
    if Kept and s.upto==0 and not s.snapshotTried and not s.refsDone then
        s.snapshotTried=true
        local kept=Kept.usable(st,src,covered,first)
        if kept then
            P.watch(C_Timer and C_Timer.After and true)
            local reading
            Kept.restore(s,kept,function()
                if P.state~=s or s.buildId~=buildId then return end
                s.building,reading=false,true
                P.ensure()
            end)
            return reading and s.ready or false
        end
    end
    if s.upto<st.base and s.upto>=covered then s.upto=st.base end
    -- only the newest parts of a long history are loaded (see Workspace/History.lua)
    if s.upto<first-1 then s.upto=first-1 end
    s.from,s.gap,s.skipped=s.upto,math.max(0,st.base-math.max(covered,s.upto)),nil
    s.archived=(st.base>covered or first>1) and true or nil
    s.limited=first>1 or nil
    local timer=C_Timer and C_Timer.After
    local light=covered>0 and ns.WorkspaceHistory and ns.WorkspaceHistory.light and true or nil
    if light then ns.WorkspaceHistory.light(headerOnly) end
    s.refs=first>1 and not s.refsDone and (s.refs or 1) or nil
    P.watch(timer and true)
    if timer then P.keepTidy() end
    local step
    local function work()
        local cur=store()
        if cur~=st or P.state~=s or s.buildId~=buildId then return end
        s.stepAt=type(GetTime)=="function" and GetTime() or s.stepAt
        while s.refs do
            local list=ns.WorkspaceHistory.refs(s.refs)
            if list then indexRefs(list,first); s.refs=s.refs+1 else s.refs,s.refsDone=nil,true end
            if list and timer then P.later(step,"index"); return end
        end
        -- 14.12.2026 (real session: 30 s of low frame rate after login): with a clock the batch ends after
        -- FRAME_MS per frame instead of after a fixed 400 rows (packed rows cost far more than plain ones).
        local clock=timer and type(debugprofilestop)=="function" and debugprofilestop
        local begin=clock and clock()
        if begin then s.budget=P.stopAt()-begin end
        local function again() P.later(step,"index") end
        local stop=clock and st.size or math.min(st.size,s.upto+P.BATCH)
        -- 14.12.2026: the next packed segment is decoded over several frames first (see Store:Prefetch)
        if clock and s.decoder then
            P.decodeDeadline=begin+s.budget
            coroutine.resume(s.decoder)
            if coroutine.status(s.decoder)~="dead" then again(); return end
            s.decoder=nil
        end
        local function prefetch(seq,full)
            if not clock or not src.NeedsDecode or not src:NeedsDecode(seq,full,light and not full) then return true end
            s.decoder=coroutine.create(function()
                src:Prefetch(seq,function()
                    if debugprofilestop()>=(P.decodeDeadline or 0) then coroutine.yield() end
                end,full,light and not full)
            end)
            P.decodeDeadline=begin+s.budget
            coroutine.resume(s.decoder)
            if coroutine.status(s.decoder)~="dead" then return false end
            s.decoder=nil
            return true
        end
        local H=ns.WorkspaceHistory
        local function faulty(seq,kind,err)
            s.indexErrors=(s.indexErrors or 0)+1
            if ns.Diag and s.indexErrors<=5 then ns.Diag.error("provider","row %d %s: %s",seq,tostring(kind),tostring(err):sub(1,160)) end
        end
        local opened=0      -- up to this row the segment is open
        local heads,before,schemas
        for pass=1,math.huge do
            local seq=s.upto+1
            if seq>stop then break end
            if begin and pass>1 and clock()-begin>=s.budget then break end
            if seq>opened then
                if not prefetch(seq) then break end
                if light and seq<=covered then
                    local last
                    heads,before,last,schemas=H.lightSegment(seq)
                    if heads then opened=math.min(last,covered) end
                end
            end
            if seq<=opened then
                if heads and headerOnly((heads[seq-before] or NONE)[1] or "chat.message@1") then
                    local ok,err=pcall(headers,heads,before,seq,math.min(opened,stop,seq+(begin and 15 or 63)),schemas,src)
                    if not ok then faulty(s.upto,(heads[s.upto-before] or NONE)[1],err) end
                    if s.upto>=seq then seq=nil end      -- otherwise a row of an unknown type: below
                end
            end
            if seq then
            -- after the history the indexing continues behind the base
            if seq>covered and seq<=st.base then s.skipped=s.gap; s.upto=st.base; break end
            local row,_,head=src:Get(seq,true,light)
            -- Format 4 kept only the header of bag samples. The batch reader needs the slot arrays.
            if not head and row and row.type=="item.sample@1" and row.fields.scope==nil
                and light and seq<=covered and H.needsBagDetails(seq) then
                if not prefetch(seq,true) then break end
                local reason
                row,reason=src:Get(seq)
                if not row and reason=="combat" and timer then timer(0.25,step); return end
                if not row then s.missingBagSamples=true end
            end
            if row then
                -- R4-148 a: one faulty row must not stop the whole index
                local ok,err
                if head then ok,err=pcall(index,seq,row[1],nil,row[2] or nil,row[3],src,row[4])
                else ok,err=pcall(index,seq,row.type,row.fields,row.observedAt,row.session,src,row.actor) end
                if not ok then
                    if s.upto<seq then s.upto=seq end
                    faulty(seq,head and row[1] or row.type,err)
                end
            else s.upto=seq end
            end
        end
        if s.upto<st.size then
            if timer then again() else step() end
        elseif P.fillCurrent() and timer then again()
        else
            s.building=false; s.ready=true
            if covered>0 and ns.WorkspaceHistory then
                s.damaged=ns.WorkspaceHistory.damaged()
                ns.WorkspaceHistory.forget()
            end
            if st.ForgetCache then st:ForgetCache() end
            if started then P.buildMs=math.floor(debugprofilestop()-started) end
            local function rest() if timer then P.tidy() end; if s.upto<st.size then P.ensure() end end
            if Kept and not s.keptOnce then s.keptOnce=true; Kept.keep(s,st,src,covered,first,rest) else rest() end
            if ns.Diag then ns.Diag.info("provider","index ready upto=%d kills=%d money=%d ms=%s",s.upto,
                #s.records.kills,#s.records.money,tostring(P.buildMs)) end
        end
    end
    local clockAt=type(debugprofilestop)=="function" and debugprofilestop
    step=function()
        local a=clockAt and clockAt()
        work()
        if a then P.watched(clockAt()-a,s.ready) end
    end
    step()
    return s.ready
end

-- R4-224/R4-225 (21.12.2026): what the build costs in the game, as one line in the diagnostic log (OmniViewDB.diag):
-- duration, own computing time and longest piece, longest frame and frames over 50/100 ms, whole Lua memory at the
-- start, highest, at 100 % and AFTER seconds later. Frames during a loading screen (over 5 s) are left out. Read only.
P.AFTER=30
local watch,watcher
local function heap() return type(collectgarbage)=="function" and collectgarbage("count") or 0 end
local function phase() return {gapMax=0,over50=0,over100=0,heapMax=0,slow={}} end
-- R4-224 (21.12.2026): which display took long while the index or the paths were loading (name, count, longest)
P.SLOW_MS=20
function P.noteSlow(name,ms)
    local cur=watch and watch.cur
    if not cur or type(ms)~="number" or ms<P.SLOW_MS then return end
    local e=cur.slow[name]
    if not e then e={n=0,max=0}; cur.slow[name]=e end
    e.n,e.max=e.n+1,math.max(e.max,ms)
end
local function slowest(slow)
    local list={}
    for name,e in pairs(slow) do list[#list+1]={name,e} end
    table.sort(list,function(a,b) return a[2].max>b[2].max end)
    local out={}
    for i=1,math.min(5,#list) do out[i]=("%s %dx%.0f"):format(tostring(list[i][1]):sub(1,40),list[i][2].n,list[i][2].max) end
    return #out>0 and table.concat(out,", ") or "-"
end
function P.watch(on)
    local now=type(debugprofilestop)=="function" and debugprofilestop
    if not on or watch or not now or type(CreateFrame)~="function" then return end
    watch={at=now(),last=now(),cpu=0,stepMax=0,steps=0,heapStart=heap(),build=phase()}
    watch.cur=watch.build
    watcher=watcher or CreateFrame("Frame")
    if not watcher or not watcher.SetScript then watch=nil; return end
    watcher:SetScript("OnUpdate",function()
        local w=watch
        if not w then return end
        local t=now()
        local gap=t-w.last
        w.last=t
        local cur=w.cur
        if gap<5000 then
            if gap>cur.gapMax then cur.gapMax=gap end
            if gap>50 then cur.over50=cur.over50+1 end
            if gap>100 then cur.over100=cur.over100+1 end
        end
        local kb=heap()
        if kb>cur.heapMax then cur.heapMax=kb end
        if w.readyAt and t-w.readyAt>=P.AFTER*1000 then
            if ns.Diag then
                local b,a=w.build,w.after
                ns.Diag.info("provider","build profile s=%.1f cpu=%.1f steps=%d stepMax=%.0f | build gapMax=%.0f over50=%d over100=%d"
                    .." | after gapMax=%.0f over50=%d over100=%d | MB start=%.0f max=%.0f ready=%.0f afterMax=%.0f end=%.0f"
                    .." | slow build %s | slow after %s",
                    (w.readyAt-w.at)/1000,w.cpu/1000,w.steps,w.stepMax,b.gapMax,b.over50,b.over100,a.gapMax,a.over50,a.over100,
                    w.heapStart/1024,b.heapMax/1024,w.heapReady/1024,a.heapMax/1024,kb/1024,slowest(b.slow),slowest(a.slow))
            end
            P.lastProfile,watch=w,nil
            watcher:SetScript("OnUpdate",nil)
        end
    end)
end
function P.watched(ms,ready)
    local w=watch
    if not w then return end
    w.cpu,w.steps=w.cpu+ms,w.steps+1
    if ms>w.stepMax then w.stepMax=ms end
    if ready and not w.readyAt then
        w.readyAt,w.heapReady=debugprofilestop(),heap()
        w.after=phase()
        w.cur=w.after
    end
end

-- R4-224 (21.12.2026, owner: "es steigt immernoch auf weit über 400MB ram"): building the index passes about 1 GB
-- through memory and keeps about a tenth. The game clears the rest only much later, so the add-on list showed it as
-- OmniView's memory. After the build, and once the maps have loaded, OmniView finishes two collection cycles in
-- small steps of about TIDY_MS per frame (never in combat). Nothing is removed that is still in use.
-- 22.12.2026: once was not enough. The game's own readings show 283 to 388 MB after a while with about 120 MB in use,
-- and 294 MB in the seconds around the build. OmniView therefore looks every TIDY_LOOK seconds, from the start of the
-- build on, and finishes a cycle once TIDY_GROW MB have piled up since the last one: at most every TIDY_REST seconds
-- afterwards, while building as soon as TIDY_BUILD MB are reached and with TIDY_BUILD_MS per frame.
P.TIDY_MS,P.TIDY_DELAY,P.TIDY_MAX,P.TIDY_CYCLES=1,5,120,2
P.TIDY_LOOK,P.TIDY_GROW,P.TIDY_REST,P.TIDY_LOGS=2,30,10,10
P.TIDY_BUILD,P.TIDY_BUILD_MS,P.TIDY_KB=40,2,64
local function collect(cycles,delay,finished)
    local timer=C_Timer and type(C_Timer.After)=="function" and C_Timer.After
    local now=type(debugprofilestop)=="function" and debugprofilestop
    if P.tidying or P.noTidy or not timer or not now or type(collectgarbage)~="function" then return false end
    local t={kb=P.TIDY_KB,steps=0,ms=0,maxMs=0,cycles=0,start=heap()}
    P.tidying=t
    local function tick()
        if P.tidying~=t then return end
        if type(InCombatLockdown)=="function" and InCombatLockdown() then timer(0.5,tick); return end
        t.at=t.at or now()
        local a=now()
        local most=P.state and P.state.building and P.TIDY_BUILD_MS or P.TIDY_MS
        most=math.min(most,P.stopAt(most)-a)
        -- many small steps until the share of this frame is used up: one big step cannot be stopped half way
        local ok,done,d
        repeat
            ok,done=pcall(collectgarbage,"step",t.kb)
            t.steps=t.steps+1
            if not ok then P.tidying,P.noTidy=nil,true; return end
            if done then t.cycles=t.cycles+1 end
            d=now()-a
        until done or d>=most
        t.ms=t.ms+d
        if d>t.maxMs then t.maxMs=d end
        if t.cycles>=cycles or now()-t.at>P.TIDY_MAX*1000 then
            P.lastTidy,P.tidying=t,nil
            t.stop=heap()
            finished(t)
            return
        end
        P.later(tick,"tidy")
    end
    timer(delay,function() P.later(tick,"tidy") end)
    return true
end
-- One look at a time for the whole session.
function P.keepTidy()
    local timer=C_Timer and type(C_Timer.After)=="function" and C_Timer.After
    local now=type(debugprofilestop)=="function" and debugprofilestop
    if P.looking or not timer or not now then return end
    P.looking=true
    local base,rested=heap(),now()
    local function look()
        if P.noTidy then P.looking=nil; return end
        local building=P.state and P.state.building
        if not P.tidying then
            local last=P.lastTidy
            if last and last~=P.seenTidy then P.seenTidy,base,rested=last,last.stop,now() end
            local kb=heap()
            if kb<base then base=kb end
            if building and kb-base>=P.TIDY_BUILD*1024 or not building and kb-base>=P.TIDY_GROW*1024 and now()-rested>=P.TIDY_REST*1000 then
                collect(1,0,function(t)
                    P.tidies=(P.tidies or 0)+1
                    P.tidyMs,P.tidyMax=(P.tidyMs or 0)+t.ms,math.max(P.tidyMax or 0,t.maxMs)
                end)
            end
        end
        timer(building and 0.25 or P.TIDY_LOOK,look)
    end
    timer(0.25,look)
end
-- After the build: two whole cycles, then the sizes of the parts once.
function P.tidy()
    if P.tidied then return end
    local timer=C_Timer and type(C_Timer.After)=="function" and C_Timer.After
    if not timer or P.noTidy then return end
    if P.tidying then timer(0.5,P.tidy); return end
    collect(P.TIDY_CYCLES,P.TIDY_DELAY,function(t)
        P.tidied=true
        if ns.Diag then
            ns.Diag.info("provider","tidy cycles=%d steps=%d ms=%.0f stepMax=%.1f | MB before=%.0f after=%.0f | while building %d times, %.0f ms, stepMax=%.1f",
                t.cycles,t.steps,t.ms,t.maxMs,t.start/1024,t.stop/1024,P.tidies or 0,P.tidyMs or 0,P.tidyMax or 0)
        end
        P.weigh()
    end)
end

-- R4-224 (21.12.2026): the game shows 341 MB for OmniView where a copy on the PC keeps about 106 MB. Once per session,
-- after tidying, OmniView estimates the size of its own parts in small steps (WEIGH_MS per frame) and writes the
-- largest ones as one line into the diagnostic log. Estimates for the game's Lua: table 56 bytes, array slot 16,
-- hash entry 40, text 25 plus its length. Shared parts count once, for the first owner.
P.WEIGH_MS,P.WEIGH_TOP=1,14
function P.weigh()
    local timer=C_Timer and type(C_Timer.After)=="function" and C_Timer.After
    local now=type(debugprofilestop)=="function" and debugprofilestop
    if P.weighed or not timer or not now then return end
    P.weighed=true
    local seen,till,nodes={},0,0
    local function pause()
        nodes=nodes+1
        if nodes%256==0 and now()>=till then coroutine.yield() end
    end
    local function size(o)
        local ty=type(o)
        if ty=="string" then return 25+#o end
        if ty~="table" or seen[o] then return 0 end
        seen[o]=true
        pause()
        local n,count=56,#o
        n=n+count*16
        for k,v in pairs(o) do
            if not (type(k)=="number" and k>=1 and k<=count and k%1==0) then n=n+40+size(k) end
            n=n+size(v)
        end
        return n
    end
    local parts={}
    local function weigh(name,o) if type(o)=="table" then parts[#parts+1]={name,size(o)} end end
    local worker=coroutine.create(function()
        local s=P.state
        seen[ns]=true; seen[P]=true; seen[s]=true; seen[s.records]=true
        for k,v in pairs(s.records) do weigh("records."..tostring(k),v) end
        for k,v in pairs(s) do if k~="records" then weigh("state."..tostring(k),v) end end
        if type(OmniViewDB)=="table" then
            seen[OmniViewDB]=true
            for k,v in pairs(OmniViewDB) do weigh("saved."..tostring(k),v) end
        end
        for k,v in pairs(P) do weigh("provider."..tostring(k),v) end
        for k,v in pairs(ns) do weigh("ns."..tostring(k),v) end
        for k,v in pairs(_G) do
            if type(k)=="string" and k:find("^OmniView") and k~="OmniViewDB" then weigh("global."..k,v) end
        end
    end)
    local function tick()
        till=math.min(now()+P.WEIGH_MS,P.stopAt(P.WEIGH_MS))
        local ok,err=coroutine.resume(worker)
        if ok and coroutine.status(worker)~="dead" then P.later(tick,"weigh"); return end
        seen=nil
        if not ok then if ns.Diag then ns.Diag.error("provider","weigh: %s",tostring(err):sub(1,160)) end return end
        table.sort(parts,function(a,b) return a[2]>b[2] end)
        local total,out=0,{}
        for i,e in ipairs(parts) do
            total=total+e[2]
            if i<=P.WEIGH_TOP then out[#out+1]=("%s %.1f"):format(e[1],e[2]/1048576) end
        end
        P.lastWeigh=parts
        if ns.Diag then ns.Diag.info("provider","memory parts MB total=%.0f | %s",total/1048576,table.concat(out,", ")) end
    end
    P.later(tick,"weigh")
end

function P.reset() P.state=fresh() end
P.inside={combo=combo,genericSource=genericSource,rawSource=rawSource}      -- for Workspace/Snapshot.lua

-- Coverage of a source for [from,to]: status ok | partial | archived | off | empty | indexing
local RAW_TRACK="raw:movement.block"
local function inRange(r,from,to)
    return (not from or r.t>=from) and (not to or r.t<=to)
end

-- Keep only the derived fields in the index. Retry deferred loads after combat.
-- QA-031: adding up the waypoints of many days runs over several frames; third result: still at work.
local movementRows
function movementRows(s,from,to,untilAt)
    local prior=s.trackRange
    if prior and (not prior.from or from and from>=prior.from) and (not prior.to or to and to<=prior.to) then
        return s.records.movement,false
    end
    local missing,failed=false,{}
    local timer=s.ready and C_Timer and type(C_Timer.After)=="function" and C_Timer.After
    local clock=timer and type(debugprofilestop)=="function" and debugprofilestop
    local stop=clock and (untilAt or P.stopAt())
    for _,r in ipairs(s.records.movement) do
        if r.trackDay and not r.yards and inRange(r,from,to) then
            local data=not failed[r.trackDay] and ns.WorkspaceHistory.track(r.trackDay,r.seq)
            if data then
                r.yards,r.jumps,r.glideSeconds,r.airSeconds,r.longFalls,r.mountedYards=movementSums(data)
                s.trackNew=true
                if stop and clock()>=stop then
                    local job=s.trackJob
                    if not job then
                        job={from=from,to=to}
                        s.trackJob=job
                        local function tick()
                            if P.state~=s then return end
                            local _,_,busy=movementRows(s,job.from,job.to,P.stopAt())
                            if busy then P.later(tick,"movement") else s.trackJob=nil; P.touch() end
                        end
                        P.later(tick,"movement")
                    else
                        -- a second element with another period joins the running work
                        if not from or job.from and from<job.from then job.from=from end
                        if not to or job.to and to>job.to then job.to=to end
                    end
                    local part={}
                    for _,x in ipairs(s.records.movement) do if x.yards then part[#part+1]=x end end
                    return part,false,true
                end
            else
                missing=true
                failed[r.trackDay]=true
            end
        end
    end
    if s.trackNew then s.trackNew=nil; touch(s) end
    if not missing then
        if s.ready then s.trackRange={from=from,to=to} end
        return s.records.movement,false
    end
    local available={}
    for _,r in ipairs(s.records.movement) do
        if r.yards then available[#available+1]=r end
    end
    return available,true
end

-- QA-031: the rows of a raw source are read from the journal only when an element shows them. With a long
-- history that took 0.4 to 1.9 s in a single frame. Now the first slice runs at once, the rest over the next
-- frames, and only as far back as the chosen period reaches. Returns the list and whether it is still growing.
local function rawRows(id,from)
    local s=P.state
    local src,want=P.sources[id],from or 0
    if s.rawMissing[id]=="combat" and not (type(InCombatLockdown)=="function" and InCombatLockdown()) then
        s.rawRec[id],s.rawMissing[id]=nil,nil
        touch(s)
    end
    s.rawUsed[id]=type(GetTime)=="function" and GetTime() or 0
    local list=s.rawRec[id]
    if list and want>=s.rawFrom[id] then return list,false end
    if not s.ready then return list or {},true end
    local job=s.rawJobs[id]
    if job and job.from<=want then return list or {},true end
    job={from=want}
    s.rawJobs[id]=job
    local timer=C_Timer and type(C_Timer.After)=="function" and C_Timer.After
    local clock=timer and type(debugprofilestop)=="function" and debugprofilestop
    local out,view,seqs=({}),s.view or store(),s.rawSeq[feedOf(id)] or {}
    local function pause() if clock and clock()>=job.deadline then coroutine.yield() end end
    local worker=coroutine.create(function()
        if SHELF[id] then
            if s.shelf[id] then K.take(s.shelf[id],want,out,pause) end
            return
        end
        K.each(seqs,function(seq)
            if (s.segLast[math.floor(seq/P.PART)] or math.huge)>=want then
                while clock and view and view.NeedsDecode and view:NeedsDecode(seq,true) do view:Prefetch(seq,pause,true) end
                local row,reason
                if view then row,reason=view:Get(seq) end
                if not row and reason then s.rawMissing[id]=reason end
                if row and (src.generic or src.meter) then
                    genericDecode(src,out,seq,row.type,row.fields,row.observedAt,row.session,P.character(row.actor))
                elseif row and src.listOf then
                    E.decode(src,out,seq,row.fields,row.observedAt,row.session,P.character(row.actor))
                elseif row then
                    out[#out+1]=rawRecord(seq,row.fields,row.observedAt,row.session,P.character(row.actor),src)
                end
                pause()
            end
        end)
    end)
    local function step()
        if P.state~=s or s.rawJobs[id]~=job then return true end
        job.deadline=clock and P.stopAt()
        local ok,err=coroutine.resume(worker)
        if ok and coroutine.status(worker)~="dead" then return false end
        s.rawJobs[id]=nil
        if not ok then s.rawMissing[id]="missing"; if ns.Diag then ns.Diag.info("provider","raw %s: %s",id,tostring(err)) end end
        s.rawRec[id],s.rawFrom[id]=out,want
        if not next(s.rawJobs) then
            if ns.WorkspaceHistory then ns.WorkspaceHistory.forget() end
            local st=store()
            if st and st.ForgetCache then st:ForgetCache() end      -- R4-224: up to four opened segments stayed in memory
        end
        return true
    end
    if step() then return s.rawRec[id] or {},false end
    local function tick()
        if not step() then if clock then P.later(tick,"rows") else timer(0,tick) end elseif P.state==s then P.touch() end
    end
    if clock then P.later(tick,"rows") else timer(0,tick) end
    return list or {},true
end

-- R4-224: "the latest value" needs the newest rows only. One such number over "everything" opened a history package of
-- 23 MB, which the game never unloads. Returns the time from which the newest part of a raw source's rows lies; every
-- row not older than that is found by reading from there. nil: no shorter way.
function P.recentFrom(id)
    local s,src=P.state,P.sources[id]
    if not src or not P.isRaw(id) or src.meter or src.listOf or id==RAW_TRACK or SHELF[id] then return end
    if s.rawRec[id] and s.rawFrom[id]==0 then return end
    local list=s.rawSeq[feedOf(id)]
    local seq=list and (list[#list-7] or list.blocks and list.starts[#list.blocks] or list[1])
    local before=seq and s.segLast[math.floor(seq/P.PART)-1]
    return before and before+1 or nil
end

-- R4-224: what is current of a list (Entries.lua, field "current") is the newest row of every character, e.g. the
-- instance lockouts of all of them. Of an alt that row lies far back, so short ones are kept here.
P.NOW_ENTRIES,P.NOW_TEXT=60,3000
local function nowable(rid)
    local id=(listsOf[rid] or NONE)[1]
    local src=id and P.sources[id]
    return src and src.entries and not src.entries.key and not src.fields.part or false
end
local function shortCopy(fields)
    local copy,n,size={},0,0
    for k,v in pairs(fields) do
        if type(v)=="table" then
            local list={}
            for i,x in pairs(v) do
                if type(x)=="table" then return end
                n=n+1; size=size+(type(x)=="string" and #x or 0)
                if n>P.NOW_ENTRIES or size>P.NOW_TEXT then return end
                list[i]=x
            end
            v=list
        elseif type(v)=="string" then size=size+#v end
        copy[k]=v
    end
    return size<=P.NOW_TEXT and copy or nil
end
function P.keepCurrent(rid,actor,seq,at,session,fields)
    if not nowable(rid) then return end
    local s=P.state
    local rows=s.nowRows[rid]
    if not rows then rows={}; s.nowRows[rid]=rows end
    rows[actor]={seq=seq,at=at,session=session,fields=shortCopy(fields)}
end
-- After the index was built: the newest rows the build did not keep, over several frames. True while some are left.
function P.fillCurrent()
    local s=P.state
    if s.fill==nil then
        local jobs={}
        for rid,last in pairs(s.rawLast) do
            if nowable(rid) then
                for actor,seq in pairs(last) do
                    local row=(s.nowRows[rid] or NONE)[actor]
                    if not row or row.seq~=seq then jobs[#jobs+1]={rid,actor,seq} end
                end
            end
        end
        if #jobs==0 then return false end
        table.sort(jobs,function(a,b) return a[3]<b[3] end)
        local clock=C_Timer and type(C_Timer.After)=="function" and type(debugprofilestop)=="function" and debugprofilestop
        local function pause() if clock and clock()>=s.fillUntil then coroutine.yield() end end
        s.fill=coroutine.create(function()
            local view=s.view or store()
            for _,job in ipairs(jobs) do
                while clock and view.NeedsDecode and view:NeedsDecode(job[3],true) do view:Prefetch(job[3],pause,true) end
                local row=view:Get(job[3])
                if row and row.fields then P.keepCurrent(job[1],job[2],job[3],row.observedAt,row.session,row.fields) end
                pause()
            end
        end)
    end
    s.fillUntil=type(debugprofilestop)=="function" and debugprofilestop()+P.FRAME_MS or 0
    local ok,err=coroutine.resume(s.fill)
    if ok and coroutine.status(s.fill)~="dead" then return true end
    if not ok and ns.Diag then ns.Diag.info("provider","current lists: %s",tostring(err)) end
    s.fill=nil
    return false
end
-- The records of the current lists of all characters without opening older rows; nil when a long one is among them.
function P.currentRows(id)
    local s,src=P.state,P.sources[id]
    local last=src and src.listOf and s.rawLast[src.listOf]
    if not last or not nowable(src.listOf) or s.rawRec[id] and s.rawFrom[id]==0 then return end
    local rows={}
    for actor,seq in pairs(last) do
        local row=(s.nowRows[src.listOf] or NONE)[actor]
        if not row or row.seq~=seq or not row.fields then return end
        rows[#rows+1]={row=row,actor=actor~=0 and actor or nil}
    end
    table.sort(rows,function(a,b) return a.row.seq<b.row.seq end)
    local out={}
    for _,r in ipairs(rows) do E.decode(src,out,r.row.seq,r.row.fields,r.row.at,r.row.session,r.actor) end
    return out
end

-- R4-224: opened rows nobody asked for in KEEP_OPEN seconds are closed again; they are read anew when needed.
P.KEEP_OPEN,P.SWEEP=300,60
function P.sweep()
    local s,now=P.state,type(GetTime)=="function" and GetTime()
    if not now or now-(s.swept or 0)<P.SWEEP then return end
    s.swept=now
    for id in pairs(s.rawRec) do
        if now-(s.rawUsed[id] or 0)>=P.KEEP_OPEN and not s.rawJobs[id] then s.rawRec[id],s.rawFrom[id]=nil,nil end
    end
end

-- near: only the rows from there on are read (P.recentFrom), or the records themselves (P.currentRows); from stays
-- the period asked for
function P.coverage(id,from,to,near)
    local s=P.state
    local src=P.sources[id]
    if not src then return {status="unknown"} end
    local out={first=s.first,last=s.last}
    if not s.ready then out.status="indexing"; return out end
    local off=#src.types>0
    local R=ns.Recording
    for _,kind in ipairs(src.types) do
        if not R or R.enabled(kind) then off=false end
    end
    if id=="craft_materials" and R then off=not (R.enabled("item.action@1") and R.enabled("item.reagent@1")) end
    if id=="combat_events" then
        local log=ns.LogEvents.status
        out.status=(log.state=="loading" or log.state=="idle") and "indexing" or #logSelection>0 and "ok" or "empty"
        if out.status=="ok" and log.limited and (not from or from<log.since) then out.status,out.since="partial",log.since end
        return out
    end
    if id=="farm_values" or id=="combat_damage" then
        local list=P.records(id)
        out.status=s.extPending and s.extPending[id] and "indexing" or (#list>0 and "ok" or "empty")
        if id=="combat_damage" and s.damageLimited and out.status~="indexing" and (not from or from<s.damageFirst) then
            out.status="partial"
            out.since=s.damageFirst
        end
        return out
    end
    -- own spans do not depend on the journal history
    if id=="intervals" or id=="own_entries" then out.status=#P.records(id)>0 and "ok" or "empty"; return out end
    -- derived spans: as complete as their base source
    if src.derived then
        local base=P.coverage(src.derived.base,from,to)
        if base.status=="ok" and #P.records(id)==0 then base.status="empty" end
        return base
    end
    if id=="span_time" then out.status="ok"; return out end
    local archived=s.archived
    out.recordingOff=off or nil
    local missing=(id=="bag_items" or id=="bag_value") and s.missingBagSamples
    local shelf=SHELF[id] and (s.shelf[id] or {blocks={},tail={}})
    if shelf or onDemand(id) and id~=RAW_TRACK and s.rawSeq[feedOf(id)] then
        local growing
        if type(near)~="table" then growing=select(2,rawRows(id,near or from)) end
        if growing then out.status="indexing"; return out end
        missing=s.rawMissing[id]~=nil
    end
    if id=="movement" or id==RAW_TRACK then
        local _,busy
        _,missing,busy=movementRows(s,from,to)
        if busy then out.status="indexing"; return out end
    end
    if missing or s.damaged then
        out.historyMissing=true
        out.status="partial"
    elseif s.first and (from or s.limited) and (from or 0)<s.first and archived then
        out.historyMissing=true
        out.status=(to and to<s.first) and "archived" or "partial"
    elseif (src.meter and #rawRows(id,from) or P.isRaw(id) and K.count(s.rawSeq[feedOf(id)]) or shelf and K.size(shelf) or #P.records(id,from,to))==0 and id~="activity" then
        out.status=off and "off" or "empty"
    else
        out.status=off and "partial" or "ok"
    end
    out.archived=archived or nil
    -- R1-04: a source that only started later (new data type, switched on later) says since when;
    -- otherwise identical lists for "today" and "7 days" look like a broken period filter
    local list=s.records[id]
    local firstRec=shelf and shelf.first or onDemand(id) and s.rawFirst[feedOf(id)] or (list and list[1] and list[1].t)
    if firstRec and from and from<firstRec and s.first and firstRec>s.first+3600 then out.since=firstRec end
    return out
end

-- QA-030: sources from the official combat log exist only for finished sessions. state() says whether the
-- period holds any log data of this character, so that "no log" never looks like "no damage".
P.COMBATLOG={combat_deaths=true,combat_sessions=true,combat_minutes=true,combat_group=true,combat_damage=true}
function P.logState(id,from,to,actor)
    if id=="combat_events" then
        local log=ns.LogEvents.status
        return {covered=#logSelection>0,newest=#logSelection>0 and logSelection[#logSelection].t or nil,big=log.big,
            combat=log.state=="combat" or nil}
    end
    if not P.COMBATLOG[id] or not P.state.ready then return nil end
    local out={covered=false}
    if id=="combat_damage" then
        local rows=P.records(id)
        for _,r in ipairs(rows) do
            if actor==nil or r.actor==actor then
                if (not from or r.t>=from) and (not to or r.t<=to) then out.covered=true end
                if not out.newest or r.t>out.newest then out.newest=r.t end
            end
        end
        if not out.covered then
            if out.newest then out.reason="period"
            elseif #rows>0 then out.reason="character"
            else out.reason="damage_missing" end
        end
        return out
    end
    local sources=id=="combat_minutes" and {id} or {"combat_minutes","combat_sessions",id}
    for _,source in ipairs(sources) do
        for _,r in ipairs(P.records(source)) do
            if actor==nil or r.actor==actor then
                local stop=r.t+(r.seconds or (source=="combat_minutes" and 59 or 0))
                if (from==nil or stop>=from) and (to==nil or r.t<=to) then out.covered=true end
                if not out.newest or stop>out.newest then out.newest=stop end
            end
        end
    end
    if id=="combat_minutes" then
        out.dataNewest=out.newest
        if not out.covered then out.reason=out.dataNewest and "minutes_period" or "minutes_missing" end
        for _,r in ipairs(P.records("combat_sessions")) do
            if actor==nil or r.actor==actor then
                local stop=r.t+(r.seconds or 0)
                if not out.newest or stop>out.newest then out.newest=stop end
            end
        end
    end
    return out
end
-- The own character of a combat log row: its GUID; rows of older Companion versions carry none and belong
-- to the character only when the journal knows a single one.
local function logActor(s,guid)
    if type(guid)=="string" then return s.ownGuid[guid] or nil end
    local only
    for _,actor in pairs(s.ownGuid) do
        if not actor or (only and only~=actor) then return nil end
        only=actor
    end
    return only
end

-- Local data add-ons written by the Companion are loaded on first use. Older Companion versions wrote one add-on
-- per file (separate).
local function loadExternal(src)
    local fn=(C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
    if type(fn)~="function" then return end
    pcall(fn,src.external)
    if src.separate and type(_G[src.global])~="table" then pcall(fn,src.separate) end
end

local function externalRows(id,s,st,rows,convert)
    if type(rows)~="table" or #rows==0 then return end
    local again=s.extAgain and s.extAgain[id]       -- newer rows replace shown ones: those stay until then
    local timer=C_Timer and type(C_Timer.After)=="function" and C_Timer.After
    local clock=timer and type(debugprofilestop)=="function" and debugprofilestop
    local list,cursor={},1
    s.extPending=s.extPending or {}
    s.extPending[id]=not again or nil
    local function step()
        if P.state~=s or store()~=st then return end
        local started=clock and clock()
        local till=started and P.stopAt()
        local stop=timer and math.min(#rows,cursor+P.BATCH-1) or #rows
        while cursor<=stop do
            local x=rows[cursor]
            local rec=type(x)=="table" and convert(x,cursor)
            if rec then list[#list+1]=rec end
            cursor=cursor+1
            if started and cursor%8==0 and clock()>=till then break end
        end
        if cursor<=#rows then
            if started then P.later(step,"external") else timer(0,step) end
        else
            s.records[id]=list
            s.extPending[id]=nil
            touch(s)
        end
    end
    step()
end

local function farmValues(src,s,st)
    if type(_G.OmniViewFarmValues)~="table" then loadExternal(src) end
    local data=_G.OmniViewFarmValues
    if type(data)~="table" or data.version~=1 or type(data.streams)~="table" then return end
    externalRows("farm_values",s,st,data.streams[st.data.stream],function(x)
        if num(x[1]) and num(x[2]) and num(x[3]) then
            return {t=x[1],seq=0,actor=P.character(x[2]),item=x[3],map=num(x[4]),x=num(x[5]),y=num(x[6]),
                quantity=num(x[7]),soldQuantity=num(x[8]),openSaleQuantity=num(x[9]),pricedSaleQuantity=num(x[10]),
                historicalMarket=num(x[11]),observedNet=num(x[12]),assumedReturnQuantity=num(x[13])}
        end
    end)
end

local function combatDamage(src,s,st)
    if type(_G.OmniViewCombatDamage)~="table" then loadExternal(src) end
    local data=_G.OmniViewCombatDamage
    local function valid(d) return type(d)=="table" and d.version==1 and type(d.rows)=="table" and type(d.spells)=="table" end
    local live=ns.LiveLog and ns.LiveLog.packet()
    local running=live and valid(live.damage) and live.damage
    if not valid(data) then
        if not running then return end
        data={rows={},spells={}}
    end
    -- R4-226: from live.cut on the running log says it all
    local rows,prepared=data.rows,#data.rows
    if running then
        rows={}
        for _,x in ipairs(data.rows) do if type(x)=="table" and num(x[1]) and x[1]<live.cut then rows[#rows+1]=x end end
        prepared=#rows
        for _,x in ipairs(running.rows) do rows[#rows+1]=x end
    end
    local first=rows[1]
    s.damageFirst=type(first)=="table" and num(first[1]) or nil
    s.damageLimited=data.limited==true and s.damageFirst~=nil
    externalRows("combat_damage",s,st,rows,function(x,at)
        local actor=logActor(s,x[2] or "")
        local abilityID=num(x[3])
        if num(x[1]) and abilityID and num(x[4]) and num(x[5]) and num(x[6]) then
            local ability=(at>prepared and running or data).spells[abilityID]
            if type(ability)~="string" then
                local de=ns.Locale and ns.Locale.lang()=="de"
                ability=abilityID==0 and (de and "Nahkampf" or "Melee") or tostring(abilityID)
            end
            return P.placed(s,{t=x[1],seq=0,actor=actor,ability=ability:gsub("|","||"),abilityID=abilityID,damage=x[4],hits=x[5],criticalHits=x[6],pet=x[7]==1},x[1]+59)
        end
    end)
end

-- Where the character was at that time, from the zone changes of the journal. The combat log itself names no
-- place that could be grouped by. rows: ascending zone changes of one character.
local function placed(s,rec,at)
    local index=s.zoneIndex
    if not index or index.n~=#s.records.zones then
        index={n=#s.records.zones}
        for _,r in ipairs(s.records.zones) do
            local l=index[r.actor or 0] or {}; l[#l+1]=r; index[r.actor or 0]=l
        end
        s.zoneIndex=index
    end
    local l=rec.actor and index[rec.actor]
    if not l then return rec end
    local lo,hi=0,#l
    while lo<hi do
        local mid=math.floor((lo+hi+1)/2)
        if l[mid].t<=at then lo=mid else hi=mid-1 end
    end
    local r=l[lo]
    if r then
        rec.map,rec.zone=num(r.map),r.zone
        if r.instance and r.instance~="none" then rec.instanceName=r.instanceName end
    end
    return rec
end
P.placed=placed
local function external(id,src)
    local s=P.state
    s.extLoaded=s.extLoaded or {}
    if ns.LiveLog and P.COMBATLOG[id] and s.ready then ns.LiveLog.request() end
    if s.extLoaded[id] then return end
    if id=="farm_values" or id=="combat_damage" then
        local st=store()
        local data=_G[id=="farm_values" and "OmniViewFarmValues" or "OmniViewCombatDamage"]
        if not st or not s.ready or (type(data)~="table" and type(InCombatLockdown)=="function" and InCombatLockdown()) then return end
        s.extLoaded[id]=true
        if id=="farm_values" then farmValues(src,s,st) else combatDamage(src,s,st) end
        return
    end
    if not s.ready then return end  -- the own characters are known only then
    s.extLoaded[id]=true
    if type(_G.OmniViewCombatLog)~="table" then loadExternal(src) end
    local list={}
    -- R4-226: the prepared file up to live.cut, then the running log
    local live=ns.LiveLog and ns.LiveLog.packet()
    local running=live and type(live.results)=="table" and live.results or nil
    local prepared=_G.OmniViewCombatLog
    local function usable(d) return type(d)=="table" and d.version==1 end
    if not usable(prepared) and not usable(running) then return end
    s.records[id]=list
    local function add(d,to)
    local owners=type(d.owners)=="table" and d.owners or {}
    -- own=number of the character in owners; a new file without it could not name the character
    local function actorOf(own)
        if type(d.owners)=="table" then return own and logActor(s,owners[own] or "") or nil end
        return logActor(s)
    end
    if id=="combat_deaths" then
        for _,x in ipairs(type(d.deaths)=="table" and d.deaths or {}) do
            if type(x)=="table" and num(x.t) and x.t<to then
                -- R4-283: the journal knows the place of the same death
                local near
                for _,l in ipairs(s.records.life or {}) do
                    if l.state=="dead" and l.x and math.abs(l.t-x.t)<=5 and (not near or math.abs(l.t-x.t)<math.abs(near.t-x.t)) then near=l end
                end
                local rec=placed(s,{t=x.t,seq=0,killer=type(x.killer)=="string" and x.killer or nil,
                    killerType=type(x.killerType)=="string" and x.killerType or nil,spell=type(x.spell)=="string" and x.spell or nil,
                    melee=x.melee==true or nil,amount=num(x.amount),overkill=num(x.overkill),actor=actorOf(x.own)},x.t)
                if near then rec.map,rec.x,rec.y=near.map or rec.map,near.x,near.y end
                list[#list+1]=rec
            end
        end
    elseif id=="combat_minutes" then
        for _,x in ipairs(type(d.minutes)=="table" and d.minutes or {}) do
            if type(x)=="table" and num(x[1]) and x[1]<to then
                list[#list+1]=placed(s,{t=x[1],seq=0,done=num(x[2]),taken=num(x[3]),healed=num(x[4]),kills=num(x[5]),deaths=num(x[6]),actor=actorOf(x[7])},x[1]+59)
            end
        end
    elseif id=="combat_group" then
        local names=type(d.players)=="table" and d.players or {}
        for _,x in ipairs(type(d.group)=="table" and d.group or {}) do
            if type(x)=="table" and num(x[1]) and num(x[3]) and x[1]<to then
                local actor,own=actorOf(x[2]),x[3]==0
                local name=own and (actor and s.own[actor] or (ns.Locale and ns.Locale.lang()=="de" and "Ich" or "Me")) or names[x[3]]
                if type(name)=="string" then
                    list[#list+1]=placed(s,{t=x[1],seq=0,player=name:gsub("%-.*",""):gsub("|","||"),own=own,damage=num(x[4]),healing=num(x[5]),petDamage=num(x[6]),actor=actor},x[1]+59)
                end
            end
        end
    else
        for _,x in ipairs(type(d.sessions)=="table" and d.sessions or {}) do
            if type(x)=="table" and num(x.start) and num(x.stop) and x.start<to then
                list[#list+1]={t=x.start,seq=0,done=num(x.done),taken=num(x.taken),healed=num(x.healed),kills=num(x.kills),
                    deaths=num(x.deaths),seconds=math.max(0,x.stop-x.start),actor=actorOf(x.own)}
            end
        end
    end
    end
    if usable(prepared) then add(prepared,usable(running) and live.cut or math.huge) end
    if usable(running) then add(running,math.huge) end
    touch(s)
end
-- R4-226: a slot with newer combat log data was opened: read these sources again when they are shown next.
function P.reloadExternal()
    local s=P.state
    s.extAgain=s.extAgain or {}
    for id in pairs(P.COMBATLOG) do
        if s.extLoaded and s.extLoaded[id] then s.extLoaded[id]=nil; s.extAgain[id]=true end
    end
    P.touch()
end

function P.records(id,from,to)
    local s=P.state
    if id=="movement" then
        local list=movementRows(s,from,to)
        return list
    end
    if id==RAW_TRACK and P.sources[id] then
        local out={}
        local view=s.view or store()
        for _,r in ipairs(s.records.movement) do
            if view and inRange(r,from,to) then
                local row=view:Get(r.seq)
                if row then out[#out+1]=rawRecord(r.seq,row.fields,row.observedAt,row.session,P.character(row.actor),P.sources[id]) end
            end
        end
        return out
    end
    if id=="intervals" then return ns.WorkspaceIntervals and ns.WorkspaceIntervals.records() or {} end
    if id=="own_entries" then return ns.WorkspaceOwnEntries and ns.WorkspaceOwnEntries.records() or {} end
    if P.isSpans(id) then
        local src=P.defineSpans(id)
        return src and buildSpans(id,src.derived) or {}
    end
    if id=="span_time" then return {} end
    if id=="dungeon_visits" then
        -- the stay that is still going on ends now
        local rec,J=s.visit,ns.ReloadedJournal
        local t=(time or os.time)()
        if rec and J and J.active and J.actor==rec.actor and t>rec.t and t-rec.t<=P.VISIT_BACK then rec.t,rec.seconds=t,t-rec.start end
        return s.records[id]
    end
    if id=="bag_items" then return P.stockRows() end
    local src=P.sources[id]
    if src and src.external then external(id,src) end
    if src and src.meter then
        if ns.StateStream and ns.StateStream.show then pcall(ns.StateStream.show,src.query) end
        return (rawRows(id,from))
    end
    if P.isRaw(id) and P.sources[id] then
        local generic=P.sources[id].generic
        -- shown by a component: the recorders write this event or query at once from now on
        local recorder=generic=="ev" and ns.EventStream or generic=="st" and ns.StateStream
        if recorder and recorder.show then pcall(recorder.show,P.sources[id].genericName) end
        return (rawRows(id,from))
    end
    if SHELF[id] then return (rawRows(id,from)) end
    return s.records[id]
end
-- Number of journal rows of a raw source (without reading them).
function P.rawCount(id) return K.count(P.state.rawSeq[feedOf(id)]) end

function P.combatSeconds(from,to,actor)
    local total=0
    for _,interval in ipairs(P.records("combat_intervals")) do
        if actor==nil or interval.actor==actor or type(actor)=="table" and actor[interval.actor] then
            total=total+math.max(0,math.min(interval.t,to)-math.max(interval.start,from))
        end
    end
    return total
end

-- Read the objective tracker without changing the selected quest or recording UI state.
function P.trackedQuest()
    local J,E=ns.ReloadedJournal,ns.Economy
    local actor=J and J.actor
    if not actor or not E then return end
    local id=E.int(E.read(C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID))
    if id and id>0 then return id,actor end
end

-- Active seconds inside [from,to] (both epoch seconds, inclusive), optionally of one character.
function P.activeSeconds(from,to,actor)
    local total=0
    for _,sp in ipairs(P.state.spans) do
        local a,b=math.max(sp.start,from or sp.start),math.min(sp.stop,to or sp.stop)
        if b>a and (actor==nil or sp.actor==actor or type(actor)=="table" and actor[sp.actor]) then total=total+(b-a) end
    end
    return total
end

function P.sessionStart()
    local list=P.state.sessions
    local last=list[#list]
    return last and last.start
end

-- Movement samples of one block row as map points {t,x,y} (map coordinates 0..1), decoded on demand.
-- Second result: whether the samples could be read (the file of that day may be missing).
function P.points(rec,out)
    out=out or {}
    local st=P.state.view or store()
    local row
    if rec.archiveRoute then
        local data=ns.WorkspaceHistory.track(rec.trackDay,rec.seq)
        row={fields={data=data}}
    else row=rec.pending and {fields=rec.pending} or st and st:Get(rec.seq) end
    local data=row and row.fields and row.fields.data
    if type(data)~="string" then return out,false end
    local f=row.fields
    local anchor=type(f.anchor)=="number" and st:Get(f.anchor)
    local epoch=anchor and anchor.type=="time.anchor@1" and anchor.fields and anchor.fields.epoch
    local starts=rec.startAt or (type(epoch)=="number" and type(f.start)=="number" and epoch+f.start/1000)
    -- R4-224 (21.12.2026): one table per sample instead of five; the first three columns of each line as before
    local bx,by
    local ms,gap,first=0,false,#out+1
    for line in data:gmatch("[^;]+") do
        local a,b,c=line:match("^([^,]*),?([^,]*),?([^,]*)")
        ms=ms+(tonumber(a) or 0)
        local x,y=tonumber(b),tonumber(c)
        if x then bx=(bx or 0)+x end
        if y then by=(by or 0)+y end
        if x and y and bx and by then
            out[#out+1]={t=ms,x=bx/1e6,y=by/1e6,map=rec.map,gap=gap}
            gap=false
        else
            gap=true
        end
    end
    for k=first,#out do
        local p=out[k]
        p.t=starts and starts+p.t/1000 or rec.t-(ms-p.t)/1000
    end
    return out,true
end

-- R2-08/R2-12: readable names for fields and group keys, German and English. Raw IDs (map, item,
-- NPC, quest) become names wherever the journal or the client knows them; the ID stays visible
-- only as a fallback ("Karte 1449").
P.FIELD_LABELS={
    optionCount={"Mögliche Materialien","Eligible ingredients"},craftSeq={"Bestätigte Herstellung","Confirmed craft"},
    actionSeq={"Herstellungsbeginn","Craft start"},slotCount={"Rezeptplätze","Recipe slots"},capturedSlots={"Erfasste Rezeptplätze","Recorded recipe slots"},
    keySpell={"Taste und Zauber","Key and spell"},
    petDamage={"Schaden der Begleiter","Pet damage"},
    inCombat={"Im Kampf","In combat"},gatherKind={"Sammelart","Kind of gathering"},node={"Vorkommen","Node"},nodeId={"Einzelnes Vorkommen","Single node"},
    bagPlace={"Aufbewahrung","Storage"},pieces={"Stückzahl","Pieces"},usedSlots={"Belegte Plätze","Used slots"},unpriced={"Plätze ohne Preis","Slots without a price"},
    rested={"Erholt","Rested"},levelUp={"Stufenaufstieg","Level-up"},yards={"Strecke (Yards)","Distance (yards)"},mountedYards={"Davon geritten (Yards)","Of it on a mount (yards)"},jumps={"Fallphasen","Falling episodes"},longFalls={"Lange Fallphasen (ab 1,5 s)","Long falls (1.5 s or more)"},airSeconds={"Zeit in der Luft","Time in the air"},glideSeconds={"Gleitzeit (Spielsignal)","Gliding time (client signal)"},crafted={"Hergestellt","Crafted"},difficulty={"Schwierigkeit","Difficulty"},
    bag={"Tasche","Bag"},spent={"Verbraucht","Spent"},refill={"Nachgefüllt","Refilled"},moved={"Verschoben","Moved"},values={"Werte","Values"},dict={"Werteliste","Value list"},free={"Frei","Free"},specialFree={"Frei in Spezialtaschen","Free in special bags"},specialTotal={"Plätze in Spezialtaschen","Special bag slots"},bags={"Taschen","Bags"},from={"Von (ms)","From (ms)"},to={"Bis (ms)","To (ms)"},instanceName={"Instanzname","Instance name"},complete={"Abgeschlossen","Complete"},
    balance={"Goldbestand","Gold balance"},actor={"Charakter","Character"},amount={"Betrag","Amount"},auctionValue={"Auktionswert","Auction value"},
    bound={"Gebunden","Bound"},what={"Wofür genau","What exactly"},system={"Vom Spiel verschickt","Sent by the game"},notice={"Meldung des Auktionshauses","Notice of the auction house"},cause={"Anlass","Cause"},class={"Klasse","Class"},className={"Warenklasse (Text im Spiel)","Item class (game text)"},
    classification={"Einstufung","Classification"},creatureType={"Kreaturtyp","Creature type"},credit={"Gutschrift","Credit"},
    keyState={"Zuordnung zur Taste","Key assignment"},sourceRole={"Art der Quelle","Source type"},targetRole={"Art des Ziels","Target type"},damage={"Schaden","Damage"},pet={"Treffer des Begleiters","Pet hit"},abilityID={"Fähigkeits-ID","Ability ID"},hits={"Treffer","Hits"},
    criticalHits={"Kritische Treffer","Critical hits"},key={"Taste","Key"},command={"Belegter Befehl","Bound command"},
    actionKind={"Art der Leistenaktion","Action type"},actionID={"Kennung der Leistenaktion","Action ID"},deaths={"Tode","Deaths"},duration={"Dauer","Duration"},estimate={"Schätzung","Estimate"},
    expense={"Ausgabe","Expense"},expires={"Läuft ab","Expires"},faction={"Fraktion","Faction"},family={"Familie","Family"},
    fishing={"Angeln","Fishing"},guid={"Kennung","Identifier"},guild={"Gilde","Guild"},happiness={"Zufriedenheit","Happiness"},
    historicalMarket={"Damaliger Marktwert","Market value when acquired"},observedNet={"Belegter Nettoerlös","Confirmed net proceeds"},
    soldQuantity={"Verkaufte Stückzahl","Sold quantity"},openSaleQuantity={"Offene Stückzahl","Open quantity"},
    pricedSaleQuantity={"Stück mit belegtem Erlös","Quantity with confirmed proceeds"},
    assumedReturnQuantity={"Stück nach modelliertem Auktionsrücklauf","Quantity after modeled auction return"},
    harmful={"Schädlich","Harmful"},healing={"Heilung","Healing"},honor={"Ehre","Honor"},honorableKills={"Ehrenhafte Siege","Honorable kills"},
    id={"Nummer","ID"},income={"Einnahme","Income"},instance={"Instanz","Instance"},item={"Gegenstand","Item"},
    itemClass={"Warenklasse","Item class"},itemID={"Gegenstand","Item"},itemSubclass={"Warenart","Item type"},
    killSeq={"Tötungsereignis","Kill event"},lootQuest={"Quest der Gegnerbeute (abgeleitet)","Creature loot quest (inferred)"},
    lootQuestName={"Questname der Gegnerbeute (abgeleitet)","Creature loot quest name (inferred)"},
    trackedQuest={"Beute der verfolgten Quest","Loot of the tracked quest"},
    transmog={"Aussehen je Platz bekannt","Look per slot known"},items={"Gegenstände","Items"},
    killer={"Getötet von","Killed by"},killingBlows={"Todesstöße","Killing blows"},kind={"Art","Kind"},
    lastDK={"Ehrlose Siege (letzte Woche)","Dishonorable kills (last week)"},lastHK={"Ehrenhafte Siege (letzte Woche)","Honorable kills (last week)"},
    lastHonor={"Ehre (letzte Woche)","Honor (last week)"},lastStanding={"Platz (letzte Woche)","Standing (last week)"},
    left={"Verlassen","Left"},level={"Stufe","Level"},levelDiff={"Stufenabstand","Level difference"},map={"Gebiet","Zone"},
    matched={"Passender Datensatz","Matching record"},offset={"Zeitabstand","Time offset"},running={"Läuft noch","Still running"},marketValue={"Marktwert","Market value"},max={"Höchstwert","Maximum"},money={"Gold","Money"},name={"Name","Name"},
    fight={"Kampf","Fight"},boss={"Boss","Boss"},drops={"Gewürfelte Beute","Loot rolled for"},dropCount={"Anzahl gewürfelter Beute","Number of items rolled for"},encounter={"Nummer des Bosskampfs","Number of the boss fight"},lastBoss={"Letzter Bosskampf","Latest boss fight"},meterKind={"Messart","Kind of amount"},isPlayer={"Ist ein Spieler","Is a player"},isPet={"Ist ein Begleiter","Is a pet"},
    npc={"Gegner","Creature"},objectId={"Vorkommen","Node"},opponent={"Gegner","Opponent"},points={"Punkte","Points"},
    priceSource={"Preisquelle","Price source"},progress={"Fortschritt","Progress"},goal={"Ziel","Goal"},stock={"Vorhanden (jetzt)","In stock (now)"},percent={"Fortschritt (%)","Progress (%)"},reached={"Geschafft am","Reached at"},quality={"Seltenheit","Quality"},
    quantity={"Stück","Pieces"},quest={"Quest","Quest"},questName={"Quest","Quest"},rank={"Rang","Rank"},result={"Ergebnis","Result"},
    right={"Rechts","Right"},role={"Rolle","Role"},samples={"Proben","Samples"},seconds={"Sekunden","Seconds"},
    seq={"Ereignisnummer","Event sequence"},session={"Sitzung","Session"},signal={"Signal","Signal"},slot={"Platz","Slot"},sourceKind={"Beutequelle","Loot source"},
    spell={"Zauber","Spell"},stage={"Phase","Stage"},start={"Beginn","Start"},state={"Zustand","State"},status={"Status","Status"},
    variantRef={"Gegenstandsvariante","Item variant"},subclassName={"Warenart (Text im Spiel)","Item type (game text)"},subzone={"Teilgebiet","Subzone"},target={"Gegner","Creature"},
    t={"Zeitpunkt","Timestamp"},targetLevel={"Gegnerstufe","Creature level"},text={"Text","Text"},thisHK={"Ehrenhafte Siege (Woche)","Honorable kills (week)"},
    thisHonor={"Ehre (Woche)","Honor (week)"},trigger={"Auslöser","Trigger"},value={"Wert","Value"},vendorValue={"Händlerwert","Vendor value"},
    waited={"Gewartet","Waited"},winner={"Sieger","Winner"},x={"X","X"},xp={"Erfahrung","Experience"},y={"Y","Y"},zone={"Gebiet","Zone"},
    logFile={"Logdatei","Log file"},logLine={"Logzeile","Log line"},stamp={"Exakte Uhrzeit","Exact time"},
    elapsed={"Sekunden ab Dateistart","Seconds from file start"},eventKey={"Einzelereignis","Individual event"},environmentCause={"Umweltursache","Environmental cause"},
    subsecond={"Sekundenbruchteil","Fraction of second"},sourceName={"Quelle","Source"},targetName={"Ziel","Target"},
    ability={"Fähigkeit","Ability"},eventType={"Ereignistyp","Event type"},
    -- QA-035: the remaining recorded fields, so every library block has a readable name
    channelName={"Kanalname","Channel name"},channelNumber={"Kanalnummer","Channel number"},creator={"Hersteller","Maker"},
    form={"Gestalt","Form"},forms={"Verfügbare Gestalten","Available forms"},hours={"Stunden","Hours"},months={"Monate","Months"},
    -- Block 30: loot.message@3 and player.cast@2
    itemFirst={"Gegenstand zuerst","Item first"},rest={"Übrige Werte","Other values"},bar={"Zauberbalken","Cast bar"},
    by={"Unterbrochen von","Interrupted by"},
    years={"Jahre","Years"},language={"Sprache","Language"},line={"Nachrichtennummer","Message number"},page={"Seite","Page"},
    main={"Haupthand verzaubert","Main hand enchanted"},mainCharges={"Haupthand: Aufladungen","Main hand: charges"},
    mainId={"Haupthand: Verzauberung","Main hand: enchantment"},mainMs={"Haupthand: Restzeit (ms)","Main hand: time left (ms)"},
    off={"Nebenhand verzaubert","Off hand enchanted"},offCharges={"Nebenhand: Aufladungen","Off hand: charges"},
    offId={"Nebenhand: Verzauberung","Off hand: enchantment"},offMs={"Nebenhand: Restzeit (ms)","Off hand: time left (ms)"},
    rollID={"Würfelnummer","Roll number"},rollChoice={"Entscheidung","Choice"},rolled={"Gewürfelt","Rolled"},won={"Gewonnen","Won"},
    master={"Plündermeister","Master looter"},method={"Beuteverteilung","Loot method"},threshold={"Würfelgrenze (Seltenheit)","Roll threshold (quality)"},
    material={"Schriftträger","Writing material"},missing={"Fehlend","Missing"},new={"Neu","New"},skipped={"Ausgelassen","Skipped"},
    tab={"Reiter","Tab"},
    -- time groups
    day={"Tag","Day"},week={"Woche","Week"},month={"Monat","Month"},hour={"Stunde","Hour"},minute={"Minute","Minute"},weekday={"Wochentag","Weekday"},dayhour={"Uhrzeit","Hour of the day"},
}
-- what one record of a source is, for the count column of tables
-- R2-11: German and English names for the single fields of the raw sources ("raw:<type>").
-- Fields of topic sources above keep their own names; unknown fields fall back to a readable form.
local RAW_LABELS={
    -- R4-189: entries of recorded lists
    gain={"Zuwachs","Gain"},
    endsAt={"Läuft ab um","Ends at"},startsAt={"Beginnt um","Starts at"},
    copy={"Nummer der Instanz","Instance copy"},fresh={"Neue Instanz","New instance"},freeAt={"Platz wieder frei um","Place free again at"},inside={"Gerade drin","Inside now"},instanceId={"Dungeon-Nummer","Dungeon number"},
    entry={"Eintrag Nr.","Entry no."},current={"Aktueller Stand","Current state"},parent={"Gehört zu Eintrag","Belongs to entry"},keyID={"Nummer im Spiel","Number in the game"},
    date={"Datum","Date"},seller={"Verkäufer","Seller"},actionSlot={"Aktionsplatz","Action slot"},itemLevel={"Gegenstandsstufe","Item level"},icon={"Symbol","Icon"},
    perCharacter={"Nur dieser Charakter","This character only"},entryID={"Talentwahl","Talent choice"},namespace={"Funktionsgruppe","Function group"},
    activity={"Aktivität","Activity"},leaderName={"Gruppenanführer","Group leader"},listedFor={"Angeboten seit","Listed for"},members={"Mitglieder","Members"},
    illusion={"Verzauberungs-Aussehen","Enchantment look"},bosses={"Bosse","Bosses"},bossesKilled={"Besiegte Bosse","Bosses killed"},locked={"Gesperrt","Locked"},
    sample={"Probe","Sample"},effect={"Effekt","Effect"},type={"Datenart","Data type"},available={"Vorrat","In stock"},option={"Antwort","Answer"},optionID={"Antwortnummer","Answer number"},
    stableSlot={"Stallplatz","Stable slot"},cost={"Kosten","Cost"},service={"Lehrangebot","Service"},baseAppearance={"Eigenes Aussehen","Own look"},hidden={"Versteckt","Hidden"},
    achievement={"Erfolg","Achievement"},action={"Aktion","Action"},active={"Aktiv","Active"},addon={"Add-on","Add-on"},
    addonKB={"Add-on-Speicher (KB)","Add-on memory (KB)"},afk={"Abwesend (AFK)","Away (AFK)"},after={"Nachher","After"},
    again={"Wiederholt","Repeated"},age={"Alter (Tage)","Age (days)"},all={"Alle","All"},anchor={"Zeitanker","Time anchor"},
    appearance={"Aussehen","Appearance"},archive={"Archiv","Archive"},area={"Bereich","Area"},atlas={"Atlas-Symbol","Atlas icon"},
    attachment={"Anhang","Attachment"},attachments={"Anhänge","Attachments"},auctionID={"Auktions-ID","Auction ID"},
    average={"Durchschnitt","Average"},b={"Ja/Nein-Wert","Flag value"},band={"Spanne","Band"},basis={"Bezug","Basis"},
    before={"Vorher","Before"},bid={"Gebot","Bid"},bind={"Bindung","Binding"},bop={"Beim Aufheben gebunden","Bind on pickup"},
    build={"Build","Build"},buyout={"Sofortkauf","Buyout"},calls={"Aufrufe","Calls"},cast={"Zauber","Cast"},
    category={"Kategorie","Category"},changed={"Geändert","Changed"},channel={"Kanal","Channel"},clock={"Client-Uhr","Client clock"},
    cod={"Nachnahme","COD"},code={"Code","Code"},collapsed={"Eingeklappt","Collapsed"},collected={"Gesammelt","Collected"},
    combat={"Im Kampf","In combat"},commission={"Provision","Commission"},complete={"Abgeschlossen","Complete"},
    completed={"Erledigt","Completed"},config={"Einstellung","Setting"},container={"Behälter","Container"},context={"Kontext","Context"},
    count={"Anzahl","Count"},counterparty={"Gegenseite","Counterparty"},data={"Daten","Data"},days={"Tage","Days"},dead={"Tot","Dead"},
    delta={"Änderung","Change"},deposit={"Einzahlung","Deposit"},depositQuote={"Angebotene Gebühr","Deposit quote"},
    detail={"Detail","Detail"},difficulty={"Schwierigkeit","Difficulty"},dk={"Unehrenhafte Siege","Dishonorable kills"},
    dnd={"Nicht stören","Do not disturb"},done={"Fertig","Done"},elite={"Elite","Elite"},enchant={"Verzauberung","Enchantment"},
    ends={"Endet","Ends"},epoch={"Unix-Zeit","Unix time"},equip={"Anlegeplatz","Equip slot"},equipment={"Ausrüstung","Equipment"},
    equipped={"Angelegt","Equipped"},event={"Ereignis","Event"},extended={"Verlängert","Extended"},facing={"Blickrichtung","Facing"},
    ffa={"Jeder gegen jeden","Free for all"},flag={"Kennzeichen","Flag"},school={"Magieschule","School"},flags={"Zustandsbits","State bits"},format={"Format","Format"},
    fps={"Bilder je Sekunde","Frames per second"},ghost={"Geist","Ghost"},greed={"Gier","Greed"},guidStatus={"GUID-Status","GUID status"},
    gain={"Zuwachs","Gain"},kills={"Siege","Kills"},killerType={"Art des Verursachers","Killer type"},taken={"Erlittener Schaden","Damage taken"},healed={"Geheilt","Healed"},melee={"Nahkampf","Melee"},overkill={"Überschuss","Overkill"},crafted={"Selbst hergestellt","Crafted by you"},have={"Vorhanden","Have"},heartbeat={"Lebenszeichen","Heartbeat"},hk={"Ehrenhafte Siege","Honorable kills"},home={"Heimat","Home"},
    inKBs={"Eingang (KB/s)","Incoming (KB/s)"},incoming={"Eingehend","Incoming"},index={"Index","Index"},askedFor={"Gefragt für","Asked about"},
    instanceName={"Instanzname","Instance name"},instanceType={"Instanzart","Instance type"},interface={"Interface-Version","Interface version"},
    interval={"Intervall","Interval"},itemName={"Gegenstandsname","Item name"},itemsComplete={"Gegenstände vollständig","Items complete"},
    key={"Schlüssel","Key"},kill={"Kill","Kill"},label={"Bezeichnung","Label"},lastSeen={"Zuletzt gesehen","Last seen"},
    leader={"Anführer","Leader"},link={"Gegenstandslink","Item link"},list={"Liste","List"},loaded={"Geladen","Loaded"},
    locale={"Sprache","Locale"},location={"Ort","Location"},luaKB={"Lua-Speicher (KB)","Lua memory (KB)"},mail={"Post","Mail"},
    marker={"Markierung","Marker"},market={"Marktpreis","Market price"},maxHealth={"Höchste Gesundheit","Maximum health"},
    maxUs={"Höchstdauer (µs)","Maximum (µs)"},maximum={"Höchstwert","Maximum"},memoryUs={"Speicherzeit (µs)","Memory time (µs)"},
    merchant={"Händler","Merchant"},message={"Meldung","Message"},minute={"Minute","Minute"},mob={"Gegner","Enemy"},mode={"Modus","Mode"},
    model={"Modell","Model"},mounted={"Beritten","Mounted"},ms={"Millisekunden","Milliseconds"},multicraft={"Mehrfach hergestellt","Multicraft"},
    mx={"Karte X (× 1.000.000)","Map X (× 1,000,000)"},my={"Karte Y (× 1.000.000)","Map Y (× 1,000,000)"},n={"Anzahl","Count"},
    need={"Bedarf","Need"},note={"Notiz","Note"},number={"Nummer","Number"},object={"Objekt","Object"},objective={"Ziel","Objective"},
    offer={"Angebot","Offer"},ok={"In Ordnung","OK"},online={"Online","Online"},operation={"Vorgang","Operation"},
    outKBs={"Ausgang (KB/s)","Outgoing (KB/s)"},outgoing={"Ausgehend","Outgoing"},over2ms={"Über 2 ms","Over 2 ms"},
    overlays={"Überlagerungen","Overlays"},own={"Eigene","Own"},ownAccepted={"Selbst angenommen","Accepted by me"},
    part={"Teil","Part"},parts={"Teile insgesamt","Total parts"},paused={"Pausiert","Paused"},pinned={"Angeheftet","Pinned"},player={"Spieler","Player"},postage={"Porto","Postage"},
    present={"Vorhanden","Present"},previous={"Vorheriger Eintrag","Previous entry"},price={"Preis","Price"},pvp={"PvP","PvP"},
    race={"Volk","Race"},sex={"Geschlecht","Sex"},raid={"Schlachtzug","Raid"},rankIndex={"Rangstufe","Rank index"},raw={"Rohwert","Raw value"},
    reaction={"Gesinnung","Reaction"},ready={"Bereit","Ready"},realm={"Realm","Realm"},reason={"Grund","Reason"},recipe={"Rezept","Recipe"},
    region={"Region","Region"},remaining={"Verbleibend","Remaining"},remember={"Merken","Remember"},removed={"Entfernt","Removed"},
    required={"Benötigt","Required"},requiredLevel={"Benötigte Stufe","Required level"},requiredSlots={"Benötigte Plätze","Required slots"},
    rested={"Erholt","Rested"},resting={"Erholung","Resting"},returned={"Zurückgeschickt","Returned"},roll={"Wurf","Roll"},rollID={"Wurf-ID","Roll ID"},
    s={"Textwert","Text value"},samplerCalls={"Messaufrufe","Sampler calls"},samplerMaxUs={"Messung höchstens (µs)","Sampler maximum (µs)"},
    samplerUs={"Messdauer (µs)","Sampler time (µs)"},scale={"Maßstab","Scale"},scaled={"Skaliert","Scaled"},scope={"Bereich","Scope"},
    second={"Sekunde","Second"},secret={"Geschützter Wert","Secret value"},segment={"Abschnitt","Segment"},self={"Eigene Meldung","Own message"},
    of={"Zeile mit dem Inhalt","Row with the content"},sell={"Verkaufspreis","Sell price"},sender={"Absender","Sender"},server={"Serverzeit","Server time"},sessionHK={"Siege der Sitzung","Session kills"},
    sessionHonor={"Ehre der Sitzung","Session honor"},set={"Set","Set"},side={"Seite","Side"},sighting={"Sichtung","Sighting"},size={"Größe","Size"},
    skill={"Fertigkeit","Skill"},slotType={"Platzart","Slot type"},slots={"Plätze","Slots"},source={"Quelle","Source"},
    sourceCollected={"Quelle gesammelt","Source collected"},spec={"Spezialisierung","Specialization"},specName={"Name der Spezialisierung","Specialization name"},
    stack={"Stapel","Stack"},stacks={"Stapel","Stacks"},starts={"Beginnt","Starts"},stat={"Wert","Stat"},string={"Text","String"},
    subclass={"Unterklasse","Subclass"},success={"Erfolgreich","Success"},suffix={"Zusatz","Suffix"},tanking={"Tankt","Tanking"},
    tapDenied={"Von anderen markiert","Tapped by others"},theirAccepted={"Von der Gegenseite angenommen","Accepted by them"},
    through={"Bis Eintrag","Through entry"},timer={"Zeitgeber","Timer"},title={"Titel","Title"},token={"Kennung","Token"},total={"Gesamt","Total"},
    totalUs={"Gesamtdauer (µs)","Total (µs)"},unit={"Einheit","Unit"},unitPrice={"Stückpreis","Unit price"},units={"Einheiten","Units"},
    unspent={"Nicht verteilt","Unspent"},upgrade={"Aufwertung","Upgrade"},v={"Zahlenwert","Number value"},variant={"Variante","Variant"},
    variants={"Varianten","Variants"},version={"Version","Version"},via={"Über","Via"},what={"Was","What"},widget={"Anzeige","Widget"},
    world={"Welt","World"},wx={"Welt X (Yards × 100)","World X (yards × 100)"},wy={"Welt Y (Yards × 100)","World Y (yards × 100)"},
    yesterdayHK={"Siege gestern","Kills yesterday"},yesterdayHonor={"Ehre gestern","Honor yesterday"},z={"Höhe","Height"},
}
for k,v in pairs(RAW_LABELS) do if not P.FIELD_LABELS[k] then P.FIELD_LABELS[k]=v end end
P.RECORD_NOUNS={craft_materials={"Rezeptplätze","Recipe slots"},gather={"Funde","Finds"},bag_value={"Stände","States"},bag_items={"Gegenstände","Items"},ammo={"Änderungen","Changes"},wallet={"Kontostände","Balances"},kills={"Kills","Kills"},money={"Buchungen","Entries"},loot={"Plünderungen","Loots"},xp={"Gutschriften","Gains"},
    xp_kills={"Kills","Kills"},quests={"Ereignisse","Events"},fishing={"Fänge","Catches"},crafts={"Herstellungen","Crafts"},
    attackers={"Treffer","Hits"},fight_spells={"Zauber","Spells"},fight_stats={"Einträge","Entries"},looks={"Aussehen","Looks"},players={"Begegnungen","Encounters"},duels={"Duelle","Duels"},rolls={"Würfe","Rolls"},boss_fights={"Bosskämpfe","Boss fights"},item_use={"Benutzungen","Uses"},life={"Ereignisse","Events"},dungeon_visits={"Besuche","Visits"},standings={"Stände","Values"},zones={"Wechsel","Changes"}}
local CHAT_WORDS={say={"Sagen","Say"},yell={"Schreien","Yell"},emote={"Emote","Emote"},text_emote={"Emote (/winken …)","Emote (/wave …)"},
    party={"Gruppe","Party"},party_leader={"Gruppe (Anführer)","Party (leader)"},raid={"Schlachtzug","Raid"},
    raid_leader={"Schlachtzug (Anführer)","Raid (leader)"},raid_warning={"Schlachtzugwarnung","Raid warning"},
    guild={"Gilde","Guild"},officer={"Offiziere","Officers"},whisper={"Geflüstert (erhalten)","Whisper (received)"},
    whisper_out={"Geflüstert (gesendet)","Whisper (sent)"},channel={"Kanal","Channel"},instance={"Instanz","Instance"},
    instance_leader={"Instanz (Anführer)","Instance (leader)"},battleground={"Schlachtfeld","Battleground"},
    battleground_leader={"Schlachtfeld (Anführer)","Battleground (leader)"},afk={"Abwesend","Away"},dnd={"Nicht stören","Busy"},
    ignored={"Ignoriert","Ignored"},channel_notice={"Kanalhinweis","Channel notice"},guild_system={"Gildenmeldung","Guild notice"}}
local VALUE_WORDS={
    channel=CHAT_WORDS,chatName=CHAT_WORDS,
    what={sale={"Verkauf im Auktionshaus","Auction sale"},outbid={"Überboten, Gebot zurück","Outbid, bid returned"},returned={"Zurückgekommene Post","Returned mail"},
        own={"Eigener Charakter","Own character"},player={"Post von Spielern","Mail from players"},system={"Post vom Spiel","Mail from the game"},
        post={"Andere Post","Other mail"},sent={"Verschickt und Porto","Sent and postage"},repair={"Reparatur","Repair"},flight={"Flug","Flight"},
        talents={"Talente verlernt","Talents reset"},bankslot={"Bankfach","Bank slot"},stable={"Stallplatz","Stable slot"},
        charter={"Gildensatzung","Guild charter"},guildtab={"Gildenbankfach","Guild bank tab"},deposited={"Eingezahlt","Deposited"},
        withdrawn={"Abgehoben","Withdrawn"},training={"Ausbildung","Training"},sold={"Verkauf an Händler","Sale to a merchant"},buyback={"Rückkauf","Buyback"},purchase={"Einkauf","Purchase"},
        deposit={"Anzeigengebühr","Auction deposit"},bid={"Gebot oder Sofortkauf","Bid or buyout"},reward={"Belohnung","Reward"}},
    cause={merchant={"Händler","Merchant"},auction={"Auktionshaus","Auction house"},mail={"Post","Mail"},trade={"Handel","Trade"},
        trainer={"Lehrer","Trainer"},taxi={"Flugmeister","Flight master"},loot={"Beute","Loot"},quest={"Questbelohnung","Quest reward"},
        ["loot-model"]={"Beute (vermutet)","Loot (presumed)"},early={"Ohne Beleg (älter)","No receipt (older)"},
        service={"Dienste (Talente, Bankfach …)","Services (talents, bank slot …)"},guildbank={"Gildenbank","Guild bank"},
        unknown={"Unbekannt","Unknown"}},
    meterKind={damage={"Schaden","Damage"},healing={"Heilung","Healing"},absorb={"Absorbiert","Absorbed"},interrupt={"Unterbrechungen","Interrupts"},
        dispel={"Bannungen","Dispels"},taken={"Erlittener Schaden","Damage taken"},avoidable={"Vermeidbarer Schaden","Avoidable damage"},
        death={"Tode","Deaths"},enemy_taken={"Schaden am Gegner","Damage to the enemy"}},
    result={won={"Gewonnen","Won"},lost={"Verloren","Lost"},fled={"Geflohen","Fled"},draw={"Unentschieden","Draw"},none={"ohne Ergebnis","no result"}},
    rollChoice={need={"Bedarf","Need"},greed={"Gier","Greed"},pass={"Gepasst","Passed"},disenchant={"Entzaubern","Disenchant"}},
    gatherKind={herb={"Kräuter","Herbs"},ore={"Erz und Stein","Ore and stone"},skin={"Gekürschnert","Skinned"},open={"Geöffnet (Truhe, Kiste …)","Opened (chest, box …)"}},
    bagPlace={carried={"Taschen","Bags"},bank={"Bank","Bank"},warband={"Accountbank","Account bank"}},
    sourceKind={creature={"Kreatur","Creature"},object={"Vorkommen","Node"},item={"Behälter","Container"},other={"Sonstige","Other"}},
    fishing={fishing={"Angeln","Fishing"},other={"Sonstige Beute","Other loot"}},
    priceSource={vendor={"Händler","Vendor"},auctionator={"Auctionator","Auctionator"},["tsm-dbmarket"]={"TSM","TSM"}},
    killerType={npc={"NPC","NPC"},["other-player"]={"Anderer Spieler","Other player"},["group-player"]={"Gruppenmitglied","Group member"},
        environment={"Umgebung (Sturz, Lava, Ertrinken …)","Environment (falling, lava, drowning …)"},pet={"Begleiter","Pet"},
        other={"Sonstige","Other"}},
    classification={normal={"Normal","Normal"},elite={"Elite","Elite"},rare={"Selten","Rare"},rareelite={"Seltene Elite","Rare elite"},
        worldboss={"Weltboss","World boss"},trivial={"Unbedeutend","Trivial"},minus={"Schwach","Minor"}},
}
for word,label in pairs(VALUE_WORDS.cause) do VALUE_WORDS.what[word]=VALUE_WORDS.what[word] or label end
VALUE_WORDS["auras.state"]={added={"neu aktiv","newly active"},changed={"erneuert","renewed"},present={"aktiv","active"},removed={"abgelaufen","ended"}}
VALUE_WORDS["pvp_match.winner"]={[0]={"Horde","Horde"},[1]={"Allianz","Alliance"},[255]={"Unentschieden","Draw"}}
VALUE_WORDS.sourceRole,VALUE_WORDS.targetRole=VALUE_WORDS.killerType,VALUE_WORDS.killerType
VALUE_WORDS.keyState={one={"Eine Taste","One key"},several={"Mehrere Tasten möglich","Several keys possible"},none={"Keine Taste (Klick, Makro)","No key (click, macro)"}}
local QUALITY={{"Schlecht","Poor"},{"Gewöhnlich","Common"},{"Selten","Uncommon"},{"Rar","Rare"},{"Episch","Epic"},
    {"Legendär","Legendary"},{"Artefakt","Artifact"},{"Erbstück","Heirloom"}}
local WEEKDAY_EN={So="Sun",Mo="Mon",Di="Tue",Mi="Wed",Do="Thu",Fr="Fri",Sa="Sat"}
-- R4-41 (owner 13.12.2026): names instead of numbers wherever an ID is stored. The client's own names come
-- first; these tables only answer where the client has none (tests, items never seen).
local function li(lang) return lang=="en" and 2 or 1 end
local ITEM_CLASS={[0]={"Verbrauchbar","Consumable"},[1]={"Behälter","Container"},[2]={"Waffe","Weapon"},[3]={"Edelstein","Gem"},
    [4]={"Rüstung","Armor"},[5]={"Reagenz","Reagent"},[6]={"Projektil","Projectile"},[7]={"Handwerkswaren","Trade goods"},
    [8]={"Gegenstandsverbesserung","Item enhancement"},[9]={"Rezept","Recipe"},[11]={"Köcher","Quiver"},[12]={"Quest","Quest"},
    [13]={"Schlüssel","Key"},[15]={"Verschiedenes","Miscellaneous"}}
local ITEM_SUBCLASS={["7:5"]={"Stoff","Cloth"},["7:6"]={"Leder","Leather"},["7:7"]={"Metall und Stein","Metal and stone"},
    ["7:8"]={"Fleisch","Meat"},["7:9"]={"Kräuter","Herbs"},["7:10"]={"Elementar","Elemental"},["7:11"]={"Sonstige Handwerkswaren","Other trade goods"},
    ["7:12"]={"Verzauberkunst","Enchanting"},["0:0"]={"Verbrauchbar","Consumable"},["15:0"]={"Plunder","Junk"},["12:0"]={"Quest","Quest"}}
-- R4-245: the client names item classes in its own language only. These are the names for the other language.
local ITEM_TYPES={
    [0]={[1]={"Trank","Potion"},[2]={"Elixier","Elixir"},[3]={"Fläschchen","Flask"},[4]={"Schriftrolle","Scroll"},[5]={"Essen und Trinken","Food and drink"},
        [6]={"Gegenstandsverbesserung","Item enhancement"},[7]={"Verband","Bandage"},[8]={"Sonstiges","Other"}},
    [1]={[0]={"Tasche","Bag"},[1]={"Seelentasche","Soul bag"},[2]={"Kräutertasche","Herb bag"},[3]={"Verzauberertasche","Enchanting bag"},[4]={"Ingenieurstasche","Engineering bag"}},
    [2]={[0]={"Einhandäxte","One-handed axes"},[1]={"Zweihandäxte","Two-handed axes"},[2]={"Bogen","Bows"},[3]={"Schusswaffen","Guns"},[4]={"Einhandstreitkolben","One-handed maces"},
        [5]={"Zweihandstreitkolben","Two-handed maces"},[6]={"Stangenwaffen","Polearms"},[7]={"Einhandschwerter","One-handed swords"},[8]={"Zweihandschwerter","Two-handed swords"},
        [10]={"Stäbe","Staves"},[13]={"Faustwaffen","Fist weapons"},[14]={"Verschiedenes","Miscellaneous"},[15]={"Dolche","Daggers"},[16]={"Wurfwaffen","Thrown"},[17]={"Speere","Spears"},
        [18]={"Armbrüste","Crossbows"},[19]={"Zauberstäbe","Wands"},[20]={"Angelruten","Fishing poles"}},
    [4]={[0]={"Verschiedenes","Miscellaneous"},[1]={"Stoff","Cloth"},[2]={"Leder","Leather"},[3]={"Schwere Rüstung","Mail"},[4]={"Platte","Plate"},[6]={"Schilde","Shields"},
        [7]={"Buchbände","Librams"},[8]={"Götzen","Idols"},[9]={"Totems","Totems"}},
    [5]={[0]={"Reagenz","Reagent"}},
    [6]={[2]={"Pfeil","Arrow"},[3]={"Kugel","Bullet"}},
    [7]={[0]={"Handwerkswaren","Trade goods"},[1]={"Teile","Parts"},[2]={"Sprengstoff","Explosives"},[3]={"Geräte","Devices"},[4]={"Juwelenschleifen","Jewelcrafting"}},
    [9]={[0]={"Buch","Book"},[1]={"Lederverarbeitung","Leatherworking"},[2]={"Schneiderei","Tailoring"},[3]={"Ingenieurskunst","Engineering"},[4]={"Schmiedekunst","Blacksmithing"},
        [5]={"Kochkunst","Cooking"},[6]={"Alchimie","Alchemy"},[7]={"Erste Hilfe","First aid"},[8]={"Verzauberkunst","Enchanting"},[9]={"Angeln","Fishing"}},
    [11]={[2]={"Köcher","Quiver"},[3]={"Munitionsbeutel","Ammo pouch"}},
    [13]={[0]={"Schlüssel","Key"},[1]={"Dietrich","Lockpick"}},
    [15]={[1]={"Reagenz","Reagent"},[2]={"Haustier","Pet"},[3]={"Feiertag","Holiday"},[4]={"Sonstiges","Other"},[5]={"Reittier","Mount"}}}
local function clientLang()
    local code=type(GetLocale)=="function" and tostring(GetLocale()):sub(1,2)
    return code=="de" and 1 or code=="en" and 2 or 0
end
local function typeName(cls,sub,i)
    local t
    if sub then t=ITEM_SUBCLASS[cls..":"..sub] or ITEM_TYPES[cls] and ITEM_TYPES[cls][sub] else t=ITEM_CLASS[cls] end
    if clientLang()==i then return className(cls,sub) or t and t[i] end
    return t and t[i] or className(cls,sub)
end
-- a class name as the client wrote it into a record -> its name in the language of the window
local typeWords
local function typeWord(text,field,i)
    if clientLang()==i then return nil end
    if not typeWords or typeWords.client~=clientLang() then
        typeWords={client=clientLang(),className={},subclassName={}}
        local C=C_Item or {}
        local function note(kind,cls,sub,t)
            if t then for l=1,2 do local at=typeWords[kind]; at[t[l]]=at[t[l]] or t end end
            local ask=sub and (rawget(C,"GetItemSubClassInfo") or GetItemSubClassInfo) or not sub and (rawget(C,"GetItemClassInfo") or GetItemClassInfo)
            if not t or type(ask)~="function" then return end
            local ok,name=pcall(ask,cls,sub)
            if ok and type(name)=="string" and name~="" then typeWords[kind][name]=t end
        end
        for cls,t in pairs(ITEM_CLASS) do note("className",cls,nil,t) end
        for key,t in pairs(ITEM_SUBCLASS) do
            local c,s=key:match("^(%d+):(%d+)$")
            note("subclassName",tonumber(c),tonumber(s),t)
        end
        for cls,list in pairs(ITEM_TYPES) do for s,t in pairs(list) do note("subclassName",cls,s,t) end end
    end
    local t=typeWords[field][text]
    return t and t[i]
end
local PLAYER_CLASS={{"Krieger","Warrior"},{"Paladin","Paladin"},{"Jäger","Hunter"},{"Schurke","Rogue"},{"Priester","Priest"},
    {"Todesritter","Death knight"},{"Schamane","Shaman"},{"Magier","Mage"},{"Hexenmeister","Warlock"},{"Mönch","Monk"},{"Druide","Druid"}}
-- R4-221: values that point to something with a name. The last part of the client's field name says what it is
-- ("rewardItemID" -> item); the name itself comes from the journal or from the client.
local REFS_BY_END={{"itemid","item"},{"spellid","spell"},{"mapid","map"},{"questid","quest"},{"creatureid","npc"},{"npcid","npc"},{"achievementid","achievement"},
    {"factionid","faction"},{"currencyid","currency"},{"currencytype","currency"},{"currencytypesid","currency"},{"mountid","mount"},{"skilllineid","skillLine"},
    {"specid","spec"},{"specializationid","spec"},{"classid","class"},{"classfilename","class"},{"classtag","class"},{"raceid","raceNumber"},{"difficultyid","difficulty"},{"guid","guid"}}
local refs={}
function P.refOf(field)
    if type(field)~="string" then return nil end
    local known=refs[field]
    if known==nil then
        known=false
        local low=field:lower()
        for _,r in ipairs(REFS_BY_END) do if low:sub(-#r[1])==r[1] then known=r[2]; break end end
        refs[field]=known
    end
    return known or nil
end
-- Unit of a number of the game that its documentation leaves open; only names that cannot mean anything else.
local MONEY={money=true,moneycost=true,copper=true,price=true,buyoutprice=true,buyoutamount=true,bidamount=true,minbid=true,minincrement=true,sellprice=true,vendorprice=true,
    repaircost=true,repairallcost=true,tipamount=true,consortiumcut=true,unitprice=true,totalprice=true,codamount=true,rewardmoney=true,requiredmoney=true}
local SECONDS={duration=true,durationseconds=true,timeleftseconds=true,secondsremaining=true,remainingseconds=true,totalseconds=true,timeleftuntilnextchange=true,
    queuetime=true,averagewaittime=true,averagewait=true,cooldownduration=true,startcooldownduration=true}
function P.unitOf(field,kind)
    if kind~="number" and kind~="int" then return nil end
    local low=tostring(field):match("([^_]+)$"):lower()
    return MONEY[low] and "copper" or SECONDS[low] and "seconds" or nil
end
local choices={}
local function splitChoice(text) return ns.WorkspaceWords and ns.WorkspaceWords.pieces(text)[1] or {text} end
-- name of one value of a fixed choice of the client: ("DamageMeterType",7) -> "Schaden (erlitten)"
function P.choiceLabel(choice,key,lang)
    local CM,W=ns.ClientMeaning,ns.WorkspaceWords
    if not (CM and W) or not CM.enums[choice] then return nil end
    local c=choices[choice]
    if not c then
        c={}
        local head,tail,n={},{},0
        for value,name in CM.enums[choice]:gmatch("(%-?%d+)=([^,]+)") do
            c[tonumber(value)]=name
            local p=splitChoice(name)
            n=n+1
            if #p>1 then head[p[1]]=(head[p[1]] or 0)+1; tail[p[#p]]=(tail[p[#p]] or 0)+1 end
        end
        -- "IndexHeadType", "IndexNeckType": what every value carries says nothing
        for value,name in pairs(c) do
            local p=splitChoice(name)
            if n>2 and #p>1 and tail[p[#p]]==n then p[#p]=nil end
            if n>2 and #p>1 and head[p[1]]==n then table.remove(p,1) end
            for i,w in ipairs(p) do p[i]=w:sub(1,1):upper()..w:sub(2) end
            c[value]=table.concat(p)
        end
        choices[choice]=c
    end
    local name=c[key]
    return name and W.label(name,lang) or nil
end
-- "name|source|field": unit of a newest value that is shown by its name
P.NAME_UNIT="name|"
function P.unitLabel(unit,v,lang)
    local source,field=tostring(unit):match("^name|(.+)|([^|]+)$")
    return field and P.keyLabel(field,v,lang,source) or nil
end
-- R4-238: numbers and marks of the prepared sources that stand for a name (4711 = the sword, "need" = Bedarf)
local NAMED={item=true,itemID=true,map=true,npc=true,quest=true,lootQuest=true,trackedQuest=true,spell=true,itemClass=true,itemSubclass=true}
function P.nameUnit(field,source)
    local src=source and P.sources[source]
    local meta=src and src.fields[field]
    if meta and (meta[3] or P.refOf(field) or NAMED[field] and meta[1]=="int" or field=="reaction" and source=="standings" or VALUE_WORDS[field] and meta[1]=="text" or type(field)=="string" and VALUE_WORDS[source.."."..field]) and not source:find("|",1,true) then return P.NAME_UNIT..source.."|"..field end
    if type(field)~="string" then return nil end
    field=field:match("^link%d+%.(.+)$") or field
    if field=="class" or field:find("[cC]lassFilename$") then return "class" end
    if field=="race" or field=="sex" then return field end
end
local SLOT={{"Kopf","Head"},{"Hals","Neck"},{"Schultern","Shoulders"},{"Hemd","Shirt"},{"Brust","Chest"},{"Taille","Waist"},
    {"Beine","Legs"},{"Füße","Feet"},{"Handgelenke","Wrists"},{"Hände","Hands"},{"Finger 1","Finger 1"},{"Finger 2","Finger 2"},
    {"Schmuck 1","Trinket 1"},{"Schmuck 2","Trinket 2"},{"Rücken","Back"},{"Waffenhand","Main hand"},{"Schildhand","Off hand"},
    {"Distanz","Ranged"},{"Wappenrock","Tabard"}}
local function spellName(id)
    local ok,name
    if type(C_Spell)=="table" and type(C_Spell.GetSpellName)=="function" then ok,name=pcall(C_Spell.GetSpellName,id)
    elseif type(GetSpellInfo)=="function" then ok,name=pcall(GetSpellInfo,id) end
    return ok and type(name)=="string" and name~="" and name or nil
end
-- name of an item type: client first, then what loot records carried, then the table above
function P.subclassLabel(cls,sub,lang)
    local i=li(lang)
    if cls==nil then
        -- without its class a type number is ambiguous: name every class it occurs in
        local names,seen={},{}
        for key,t in pairs(ITEM_SUBCLASS) do
            local c,su=key:match("^(%d+):(%d+)$")
            if tonumber(su)==sub then
                local n=typeName(tonumber(c),sub,i) or t[i]
                if not seen[n] then seen[n]=true; names[#names+1]=n end
            end
        end
        for key,n in pairs(P.state and P.state.classNames or {}) do
            local c,su=key:match("^(%d+):(%d+)$")
            if su and n then n=typeName(tonumber(c),tonumber(su),i) or n end
            if n and tonumber(su)==sub and not seen[n] then seen[n]=true; names[#names+1]=n end
        end
        table.sort(names)
        if #names>0 then return table.concat(names," / ") end
        return (i==2 and "Type " or "Warenart ")..tostring(sub)
    end
    return typeName(cls,sub,i) or ((i==2 and "Type " or "Warenart ")..cls.."/"..sub)
end
-- a node has no name the add-on may read; it is named after what was looted from it most often
local function objectLabel(id,i)
    local s=P.state
    if not s then return nil end
    if s.objectNamesVersion~=s.version then
        local best,count={},{}
        for _,rec in ipairs(s.records and s.records.loot or {}) do
            if rec.objectId and rec.name then
                local per=count[rec.objectId] or {}
                count[rec.objectId]=per
                per[rec.name]=(per[rec.name] or 0)+1
                if not best[rec.objectId] or per[rec.name]>per[best[rec.objectId]] then best[rec.objectId]=rec.name end
            end
        end
        s.objectNames,s.objectNamesVersion=best,s.version
    end
    local name=s.objectNames[id]
    return name and (i==2 and "Node with " or "Vorkommen mit ")..name or nil
end
-- unknown field: "instanceType" -> "instance type" (same in both languages, never empty)
local function readable(field)
    local text=tostring(field):gsub("(%l)(%u)",function(a,b) return a.." "..b:lower() end):gsub("_"," ")
    return text
end
function P.fieldLabel(field,lang)
    local l=P.FIELD_LABELS[field]
    if l then return l[li(lang)] end
    local n=tostring(field):match("^v(%d+)$")
    if n then return (li(lang)==2 and "Value " or "Wert ")..n end
    local W=ns.WorkspaceWords
    if W and field~=nil then return W.label(field,lang,P.refOf(field)~=nil) end
    return readable(field)
end
function P.recordNoun(source,lang)
    local l=P.RECORD_NOUNS[source]
    return l and l[li(lang)] or (lang=="en" and "Entries" or "Einträge")
end
local mapNames={}
local function mapName(id)
    if mapNames[id]==nil then
        local name=false
        if type(C_Map)=="table" and type(C_Map.GetMapInfo)=="function" then
            local ok,info=pcall(C_Map.GetMapInfo,id)
            if ok and type(info)=="table" and type(info.name)=="string" and info.name~="" then name=info.name end
        end
        mapNames[id]=name
    end
    return mapNames[id] or nil
end
-- A battleground is recorded with the number of its instance, not of a world map.
local INSTANCE_MAP={pvp_match=true,pvp_objective=true}
local function instanceName(id)
    if type(GetRealZoneText)~="function" then return nil end
    local ok,name=pcall(GetRealZoneText,id)
    return ok and type(name)=="string" and name~="" and name or nil
end
local function itemName(id)
    local n=P.state and P.state.itemNames[id]
    if n then return n end
    local info=C_Item and rawget(C_Item,"GetItemInfo") or GetItemInfo
    if type(info)=="function" then
        local ok,name=pcall(info,id)
        if ok and type(name)=="string" and name~="" then return name end
    end
end
-- Display text of one group key. Falls back to the raw value, never errors.
local RACE={Human={"Mensch","Human"},Orc={"Orc","Orc"},Dwarf={"Zwerg","Dwarf"},NightElf={"Nachtelf","Night elf"},Scourge={"Untoter","Undead"},
    Tauren={"Tauren","Tauren"},Gnome={"Gnom","Gnome"},Troll={"Troll","Troll"},Goblin={"Goblin","Goblin"},BloodElf={"Blutelf","Blood elf"},Draenei={"Draenei","Draenei"}}
-- Names the client knows for its own numbers. Asked once per number.
local asked={}
local function clientName(kind,n)
    local id=kind..n
    if asked[id]==nil then
        local ok,name=pcall(function()
            if kind=="achievement" then return (select(2,GetAchievementInfo(n)))
            elseif kind=="faction" then
                local d=C_Reputation and C_Reputation.GetFactionDataByID and C_Reputation.GetFactionDataByID(n)
                return d and d.name
            elseif kind=="currency" then local d=C_CurrencyInfo.GetCurrencyInfo(n); return d and d.name
            elseif kind=="mount" then return (C_MountJournal.GetMountInfoByID(n))
            elseif kind=="skillLine" then return C_TradeSkillUI.GetTradeSkillDisplayName(n)
            elseif kind=="spec" then return (select(2,GetSpecializationInfoByID(n)))
            elseif kind=="raceNumber" then local d=C_CreatureInfo.GetRaceInfo(n); return d and d.raceName
            elseif kind=="difficulty" then return (GetDifficultyInfo(n)) end
        end)
        if not (ok and type(name)=="string" and name~="") or type(issecretvalue)=="function" and issecretvalue(name) then name=false end
        asked[id]=name
    end
    return asked[id] or nil
end
local MOMENT_FIELDS={t=true,fight=true,endsAt=true,startsAt=true,freeAt=true,start=true}
function P.keyLabel(field,key,lang,source)
    if type(field)=="string" then field=field:match("^link%d+%.(.+)$") or field end
    local i=li(lang)
    if key==nil then return "" end
    if type(key)=="boolean" then return key and (i==2 and "Yes" or "Ja") or (i==2 and "No" or "Nein") end
    if key=="true" or key=="false" then return P.keyLabel(field,key=="true",lang) end
    -- R4-230: an own entry is named by its text
    if source=="own_entries" and field=="id" and type(key)=="number" and ns.WorkspaceOwnEntries then
        local text=ns.WorkspaceOwnEntries.text(key)
        if text and text~="" then return text end
        -- R4-317: without words of its own it is named by what it stands for
        local e=ns.WorkspaceOwnEntries.find(key)
        for _,what in ipairs({"item","spell","map"}) do
            if e and e[what] then return P.keyLabel(what,e[what],lang) end
        end
    end
    local n=type(key)=="number" and key or nil
    -- R4-221: fixed choices and numbers of the client by name, in every source
    local src=source and P.sources[source]
    local meta=src and src.fields[field]
    if n and meta and meta[3] then
        local text=P.choiceLabel(meta[3],n,lang)
        if text then return text end
    end
    local ref=not P.FIELD_LABELS[field] and P.refOf(field)
    if (ref=="guid" or field=="guid") and type(key)=="string" then
        local known=P.state.players[key]
        if known and known.name then return known.name end
        local npc=key:match("^%a+%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
        if npc then return P.keyLabel("npc",tonumber(npc),lang) end
        return key
    elseif ref and n and n~=0 then
        if ref=="item" or ref=="spell" or ref=="map" or ref=="quest" or ref=="npc" or ref=="class" then return P.keyLabel(ref,n,lang) end
        return clientName(ref,n) or P.fieldLabel(field,lang).." "..n
    end
    if n and n>10^9 and n<4*10^9 and tostring(field):find("[tT]ime$") and not (meta and meta[2]) then
        return (date or os.date)(i==2 and "%Y-%m-%d %H:%M:%S" or "%d.%m.%Y %H:%M:%S",n)
    end
    if (field=="map" and INSTANCE_MAP[source] or field=="instanceId") and n then return instanceName(n) or (i==2 and "Instance " or "Instanz ")..n end
    if field=="map" and n then return mapName(n) or ((i==2 and "Map " or "Karte ")..n) end
    if field=="variantRef" and n then
        local variant=P.state.variants[n]
        if variant then return variant.name or itemName(variant.item) or tostring(variant.item) end
    end
    if (field=="item" or field=="itemID") and n then return itemName(n) or ((i==2 and "Item " or "Gegenstand ")..n) end
    if field=="npc" and n then return P.state and P.state.npcNames[n] or ("NPC "..n) end
    if (field=="quest" or field=="lootQuest") and n then return P.state and P.state.questNames[n] or ("Quest "..n) end
    if MOMENT_FIELDS[field] and n and n>10^8 then return (date or os.date)(i==2 and "%Y-%m-%d %H:%M:%S" or "%d.%m.%Y %H:%M:%S",n) end
    if field=="reaction" and source=="standings" and n and P.RANK_NAMES[n] then return P.RANK_NAMES[n][i] end
    if field=="quality" and n and QUALITY[n+1] then return QUALITY[n+1][i] end
    if (field=="levelDiff") and n then return n>0 and "+"..n or tostring(n) end
    if field=="itemClass" and n then return typeName(n,nil,i) or ((i==2 and "Class " or "Warenklasse ")..n) end
    if field=="itemSubclass" and n then return P.subclassLabel(nil,n,lang) end
    if field=="actor" and n then
        n=P.character(n)
        return P.state and P.state.own[n] or ((i==2 and "Character " or "Charakter ")..n)
    end
    if P.nameUnit(field)=="class" then
        local class=PLAYER_CLASS[n or P.CLASS_CODE[key]]
        if class then return class[i] end
    end
    if field=="race" and RACE[key] then return RACE[key][i] end
    if field=="sex" and (n==2 or n==3) then return n==2 and (i==2 and "male" or "männlich") or (i==2 and "female" or "weiblich") end
    if field=="slot" and n and SLOT[n] then return SLOT[n][i] end
    if field=="spell" and n then return spellName(n) or ((i==2 and "Spell " or "Zauber ")..n) end
    if field=="keySpell" and type(key)=="string" then
        local spell,used=key:match("^(%d+) (.*)$")
        if spell then
            return (used~="" and used or (i==2 and "no key" or "keine Taste"))..": "..(spellName(tonumber(spell)) or ((i==2 and "Spell " or "Zauber ")..spell))
        end
    end
    if field=="objectId" and n then return objectLabel(n,i) or ((i==2 and "Node " or "Vorkommen ")..n) end
    if field=="minute" and type(key)=="string" then
        local h,mi=key:match("^%d+%-%d+%-%d+ (%d+):(%d+)$")
        if h then return h..":"..mi end
    end
    if field=="hour" and type(key)=="string" then
        local y,m,d,h=key:match("^(%d+)%-(%d+)%-(%d+) (%d+)$")
        if y then return i==2 and string.format("%s/%s %s:00",m,d,h) or string.format("%s.%s. %s Uhr",d,m,h) end
    end
    if field=="week" and type(key)=="string" then
        local y,m,d=key:match("^(%d+)%-(%d+)%-(%d+)$")
        if y then return i==2 and string.format("from %s/%s",m,d) or string.format("ab %s.%s.",d,m) end
    end
    if field=="month" and type(key)=="string" then
        local y,m=key:match("^(%d+)%-(%d+)$")
        if y then return i==2 and m.."/"..y or m.."."..y end
    end
    if field=="day" and type(key)=="string" then
        local y,m,d=key:match("^(%d+)%-(%d+)%-(%d+)$")
        if y then return i==2 and string.format("%s/%s",m,d) or string.format("%s.%s.",d,m) end
    end
    if (field=="className" or field=="subclassName") and type(key)=="string" then return typeWord(key,field,i) or key end
    -- R4-245: a play session is named by when it began, its number means nothing to anyone
    if field=="session" and n and P.state then
        for _,s in ipairs(P.state.sessions or {}) do
            if s.seq==n and s.start then return (date or os.date)(i==2 and "%m/%d, %H:%M" or "%d.%m., %H:%M",s.start) end
        end
    end
    if field=="dayhour" then return tostring(key)..":00" end
    if field=="weekday" and i==2 then return WEEKDAY_EN[key] or tostring(key) end
    local words=source and type(field)=="string" and VALUE_WORDS[source.."."..field] or VALUE_WORDS[field]
    if words and words[key] then return words[key][i] end
    return tostring(key)
end

-- R2-06: sources and fields as a tree for menus (topic › source, topic › field).
-- Third field (R4-113, owner 14.12.2026): the data set categories whose recorded types are offered nested in
-- the topic as well ("most used"); everything stays in "All recorded data" too.
P.SOURCE_GROUPS={
    {{"Kampf","Combat"},{"kills","xp_kills","boss_fights","combat_intervals","combat_time","life","auras","combat_deaths","combat_minutes","combat_events","ammo","key_use"},
        {"combat.kills","combat.units","combat.encounters","character.state"},
        {{"Kampfmesser","Combat meter"},{"fight_stats","fight_spells","attackers","combat_sessions","combat_damage","combat_group"}}},
    {{"Gold und Beute","Gold and loot"},{"money","wallet","bag_value","bag_items","loot","rolls","item_use","gather","farm_values","fishing","crafts"},
        {"economy.money","economy.windows","economy.auction","economy.mail","economy.trade","economy.prices","items.loot","items.actions","items.inventory"}},
    {{"Fortschritt","Progress"},{"xp","standings","quests","quest_objectives","quest_items","achievements","collection","gear","pets","key_bindings","action_slots"},
        {"character.progress","character.gear","character.build","quests","items.appearance"}},
    {{"Unterwegs","Travel"},{"zones","dungeon_visits","movement","activity","intervals","span_time"},
        {"world.movement","world.zones","world.travel","world.map","world.time"}},
    {{"Spieler und PvP","Players and PvP"},{"attackers","players","looks","groupmates","duels","pvp_week","pvp_queue","pvp_match","pvp_objective"},
        {"combat.players","combat.pvp","social.group","social.guild","social.friends","social.seen","social.chat"}},
}
-- R4-103: the explanation of a source is the description of the recorded type it reads first.
function P.sourceTip(id,lang)
    local src=P.sources[id]
    local types=ns.Catalog and ns.Catalog.types
    if src and src.tip then return src.tip[li(lang)] end
    if not (src and types) or src.generic then return nil end
    for _,kind in ipairs(src.types or {}) do
        local t=types[(kind:gsub("@%d+$",""))]
        if t then return lang=="en" and t.descEn or t.descDe end
    end
end
P.OTHER_CATEGORIES={"notices","character.pet","items.info","addons"}
local FIELD_TOPICS={
    {{"Gegenstand","Item"},{"item","itemID","name","quality","quantity","itemClass","itemSubclass","className","subclassName","bound","slot","variantRef"}},
    {{"Gegner","Creature"},{"npc","target","targetLevel","levelDiff","classification","creatureType","opponent","killer","family","killSeq"}},
    {{"Quest","Quest"},{"quest","questName","lootQuest","lootQuestName","trackedQuest"}},
    {{"Ort","Place"},{"map","zone","subzone","instance","x","y","objectId","node","nodeId","gatherKind","sourceKind","fishing","bagPlace"}},
    {{"Wert und Menge","Value and amount"},{"amount","income","expense","value","vendorValue","auctionValue","marketValue","priceSource","credit","money","xp","honor","points","damage","healing","seconds","duration","paused","total","offset"}},
}
P.TIME_FIELDS={"day","week","month","hour","minute","weekday","dayhour","session"}
-- {label,{fields}} for one source; few fields stay one flat list. extra: appended keys (time groups).
function P.fieldTree(source,lang,extra,fields)
    local src=P.sources[source]
    if not src then return {} end
    fields=fields or src.fields
    local i=li(lang)
    local names={}
    for f in pairs(fields) do names[#names+1]=f end
    local function byLabel(a,b) return P.fieldLabel(a,lang)<P.fieldLabel(b,lang) end
    table.sort(names,byLabel)
    local tree={}
    if #names<=10 then tree[1]={nil,names}
    else
        local used={}
        for _,topic in ipairs(FIELD_TOPICS) do
            local list={}
            for _,f in ipairs(topic[2]) do if fields[f] then list[#list+1]=f; used[f]=true end end
            if #list>0 then table.sort(list,byLabel); tree[#tree+1]={topic[1][i],list} end
        end
        local rest={}
        for _,f in ipairs(names) do if not used[f] then rest[#rest+1]=f end end
        if #rest>0 then tree[#tree+1]={i==2 and "Other" or "Sonstiges",rest} end
    end
    if extra and #extra>0 then tree[#tree+1]={i==2 and "Time" or "Zeit",extra} end
    return tree
end
