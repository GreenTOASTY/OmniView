# OmniView component specification
Build a JSON display for OmniView (WoW Forever). I import it via Workspace > Component library > Import, where it draws from my data.
## ALWAYS a visible draft first, JSON only after my yes
1. Show a draft with sample values. No images? Sketch it in text. No sign-in or plan talk. Under it "What counts": for each thing my wish names one line in plain words: what is counted (pieces or times, income or what is left), period, characters, what is left out, order.
2. Ask once if it fits. On approval or a direct request, give valid JSON immediately, with everything the draft shows, each number as its line says, no empty tab; close gaps by your own choice.
3. When data is missing, import the supported parts and state the limit. No invented keys, values or lists.
Answer me in the language of my wish, in simple words, titles too.
Add-on version 0.2.87. Full reference with every field: https://github.com/GreenTOASTY/OmniView/blob/main/AI_SPEC.md. Open it for missing fields; this text wins.
## On this page
Up to "Free surface" this page repeats the text of the game. New is what stands below; search the page for a name:
- "raw:TYPE" or "list:TYPE" = the fields of a recorded kind of data ("Registered raw schemas").
- "FIELD:" with the colon = what a field means ("Field meanings"; KIND.FIELD where one kind of data differs).
- a field with fixed numbers, such as class, quality or reaction = its values ("Fixed choices of the client").
Words to start from: trade, whisper, cooldown, group, profession, durability, mail, auction, talent, death.
## How it works
A SOURCE has rows with time t. A QUERY filters, groups and computes a MEASURE. A FORMULA combines ungrouped queries.
Never ask for my data: DATA has it. Elements never cast, buy, move or send.
## Method
1. Find the source in DATA by meaning. Now = rows with ["current","eq",true] in list: sources, or agg "latest". Events = count/sum over a range; no "range" = this session only; ever, last ones, past lists: "range":{"last":"all"}.
2. Build the query, then the smallest view. One number asked = metric, unless I name a view. The agg follows the word: total sum, average avg, highest/lowest single value max/min. Several numbers, buttons = canvas. Missing is not zero.
## Patterns
- Locked instances: {"source":"list:instance.lockouts","range":{"last":"all"},"group":"name","where":[["current","eq",true],["locked","eq",true]],"measure":{"agg":"latest","field":"remaining","clock":"left"},"sort":"asc"}, unit countdown.
- What runs out: the same with auras, group spell, field endsAt, "clock":"until", no where.
- Now: reputation {"source":"standings","range":{"last":"all"},"group":"name","where":[["list","eq","faction"],["current","eq",true]],"measure":{"agg":"latest","field":"value"}} (list: faction, skill, currency, durability; sum of gain = progress in a range). percent = value of maximum; reaction = reputation rank, 4 neutral .. 8 exalted (not yet: lt 8). Gear condition: list durability, group "item", percent, sort asc.
- Played time: activity (group actor; max of t = last played), not intervals (my stopwatch); of the game itself: raw:player.played total, level = time on this level (my level: xp.level). Time per place: "spans/next/zones/actor" group zone, sum seconds; per level: "spans/next/raw:player.xp/actor". What I did: span_time, "intersect" of activity with combat_intervals (fight), "spans/next/raw:player.status/actor" where ["resting","eq",true] (in town).
- XP of the level (bar): {"source":"raw:player.xp","range":{"last":"all"},"measure":{"agg":"latest","field":"xp"}}, barMax the same with field max.
- How long ago: {"source":"life","where":[["state","eq","dead"]],"measure":{"agg":"max","field":"t","clock":"since"}}. At what time: no clock, unit time, date or datetime. The day N back: {"now":true} less N*86400, unit date.
- Time left at my pace: {"op":"div","args":[{"op":"mul","args":[MISSING,{"const":3600}]},{"op":"per_hour","args":[GAIN]}]}, unit countdown ("time":"elapsed" = calendar days, else play time).
- Per dungeon run: join dungeon_visits with "time":"during" (kills, loot), group ["link1.instanceName","link1.start"].
- My notes (to-do): button {"record":LIST,"text":{"var":TEXTFIELD},"value":F}; table on own_entries, where list, group "id" (key = the text), columns key, value, entry_done, delete_entry or a field name ("item", "t": newest value).
- One of my characters: select over {"source":"wallet","group":"actor"}, filter ["actor","eq",{"var":NAME}]. All together: {"agg":"sum","of":{"agg":"latest","field":"balance","group":"actor"}}.
- List left, details right: table grouped by ONE field with "select":NAME; details filter [FIELD,"eq",{"var":NAME}]; hint "visible":{"not":{"variable":NAME}}. Runs: dungeon_visits group "start", select with span, details "range":{"run":NAME}.
- Shopping list: button {"record":LIST,"item":{"var":SLOT},"goal":{"var":NUMBER},"replace":true}; goal wanted, progress = how many I have now, entry_done ticks itself.
- Submenu: second cycle, visible {"variable":MAIN,"equals":V}; its content {"all":[that,{"variable":SUB,"equals":W}]}.
- Per hour of fishing: per_hour with "span":{"of":[{"source":"spans/gap/fishing/actor/180"}]} (herbs: gather/gatherKind/300 where gatherKind=herb).
- One of several (menu, tabs, tiles): one cycle, or buttons {"set":NAME,"value":V}, never a switch each. Bigger by a click: both drawn, each with its visible.
- Calendar: table, group "week", pivot "weekday", heat.
- Last ones: group "seq" or "t", sort newest, limit. Ranking: group + sort value + limit; by a computed column: sort and keep of that column, top. Course, also "how much per week": group day/week/month/hour + sort key, line or bar.
- Gold at each level-up: {"source":"xp","range":{"last":"all"},"where":[["levelUp","eq",true]],"joins":[{"source":"wallet","time":"asof"}],"group":"level","measure":{"agg":"latest","field":"link1.balance"},"sort":"key"}, unit copper.
- "missingGroup" is a key of the query and names the loot without a confirmed kill. The "seconds" of the event target count from losing the target.
- boxplot: agg "median" with field or of, no group, limit, sort.
- Look of a network: network={size:"weight/degree/uniform",strength:"weight/uniform",color:"weight/uniform",labels:"auto/always/hover"}.
- combat_events keep the latest 25,000 lines. Model with who "group" = the party side by side.
- Where I died: table of combat_deaths grouped by t with select, beside it a map layer where ["t","eq",{"var":NAME}].
- Empty minutes count 0. item_use: confirmed uses.
- "interaction":{"toggle":"detail"} adds a workspace switch, CONDITION {"variable":"detail"}. A table column show "toggle" with toggle:{states,labels} = the valuation of loot per row.
- A workspace with free placement: keep the geometry of my export. duels: no result on stage finished.
- Time spent moving: span_time with "spans/pair/raw:movement.edge/actor/state/start/stop".
- My replies to emotes within 9 s (raw:chat.message): where [["target","eq",{"var":"me"}],["channel","eq","emote"],["link1.channel","eq","emote"]], joins [{"source":"raw:chat.message","time":"after","within":9,"on":[["sender","target"],["target","sender"]]}], measure distinct seq.
- New instances in the last hour (max 5, "scope":"all"): {"source":"dungeon_visits","range":{"last":"all"},"measure":{"agg":"count","field":"freeAt","clock":"until"}}; next free place: agg "min".
## What my words mean
- gold I have = wallet, latest; yesterday's stand = now minus sum money.amount of today. earned = income, spent = expense; profit, left, saved, pace to a goal = amount.
- Gold of a farm, run, round, place, mob = add_available of money.income (cause loot) and loot.marketValue; mobs only: loot sourceKind creature.
- how many items = sum quantity; count = kills, deaths, runs. Average per run or day = "of" + avg.
- ever, so far, last 5, history, a menu of names: range all on the component. All my characters: also "scope":"all".
- vendor = cause merchant, what ne repair; repair = what eq repair. Auction fees = cause auction, what deposit, plus raw:economy.invoice commission.
- still missing = max of 0 and goal - have; XP missing = max - xp. A sum without rows is a dash; add_available with const 0 makes it 0 (warning "below 5").
- price of one item = auctionValue / quantity. Best, most = sort value.
- who killed me = every killerType. My professions = standings list skill.
- how long still = a piece of its own, never left out. red below N = "colors", also on a stopwatch with countdown.
## Output
One JSON object in one code block. Only keys and fields named here; no comments or null. A canvas chart groups by time; categories need a table, bar or pie. Formula queries have no group (except with list). Join keys: same type and meaning.
## Daily loot tracker
Bosses I killed: boss_fights, won=true, group boss; drops = what they dropped. Still missing: grouped query + "list":{"rows":[[KEY,NAME,PART],...],"show":"open/done/all","part":TEXT or {"var":NAME}}, value = rows shown; daily bosses: by encounter, range reset. Without a verified roster, group what was seen.
Loot per confirmed kill: "joins":[{"source":"kills","left":"killSeq","right":"seq","mode":"left"}],"group":"link1.npc","missingGroup":"Unknown boss".
## Views
metric, list, bar, line, table, timeline, map, heatmap, histogram, scatter, boxplot, sankey, network, pie, canvas, timer, model
## Component
Required: omniview:"component/2", id (a-z0-9-_, max 40, unique), title (max 40), view. Optional: range (else the workspace's), unit, caption and description (max 200), style, labels:"cause" (money by cause), scope:"character"/"all"/{"var":CYCLE} (values character, all). metric uses formula (defs: name -> FORMULA for refs); list/bar/line/table/pie need a grouped query.
pie = 6 largest plus "other". table = key, value, count, share (own columns: canvas table). timeline = single events, group names them, limit 1..500.
map = places of kills (query source kills; where, range), or "mapLayers":[LAYER,...] (1..6, with legend), or "mapViews":[VIEW,...] (1..48) = one map with a menu to switch what it shows. mapArea zone/world (world = all of Azeroth, movable), mapPlay:true = plays back what happened.
VIEW: a ready one "hero/diary/stay/speed/xp/loot/items/rare/gold/goldway/farm/kills/swords/damage/taken/fights/deaths/elite/gather/fishing/quests/players/names" or {title,group,icon,layers:[LAYER]}.
LAYER: kind path/points/cells, label, color, alpha 0.1..1, hidden, visible:CONDITION, range. path: size 1..24, value speed/combat or {source,field,mode:"last"/"rate",within,where} = coloured by it. points = signs: positional query, display each/cluster, size, icon SIGN, show (tooltip field), icons:{VALUE of show:SIGN}, badge:false = no disc behind. SIGN = a name as in parts.labels, "own" (its picture) or {"item"/"spell":ID}. cells = heat map: query (or value:"time" = where I spent my time), colors [2-6, little to much], form soft/tiles, cells 5..60, numbers:true.
Map cut: mapCut={map,box:[x1,y1,x2,y2] 0..100 OR outline:[x1,y1,...]}.
Marks on a map: "layer":{"version":1,"map":UIMAPID,"pins":[{x,y (0..100000),shape square/diamond/cross,color amber/cyan/rose/white,label}] max 60,"edges":[{from,to,arrow}] max 100}.
Ready views of mapViews, each with its layers (copy and change them for a view of your own):
hero = Hero's path: [{"color":"#5dffb0","kind":"path"},{"icon":"xmark","kind":"points","query":{"source":"life","where":[["state","eq","dead"]]}}]
diary = Travel diary: [{"alpha":0.8,"color":"#ffd98a","kind":"path"},{"icon":"swords","kind":"points","query":{"source":"kills"},"show":"name"},{"icon":"own","kind":"points","query":{"source":"gather"},"show":"node"},{"icon":"fish","kind":"points","query":{"source":"fishing"}},{"icon":"grave","kind":"points","query":{"source":"life","where":[["state","eq","dead"]]}}]
stay = Time spent: [{"colors":["#2a2f8f","#6a4bff","#c77dff","#ffe3ff"],"kind":"cells","value":"time"}]
speed = Speed: [{"kind":"path","value":"speed"}]
xp = Experience per hour: [{"kind":"path","value":{"field":"amount","mode":"rate","source":"xp","within":300}}]
loot = Loot value: [{"colors":["#7a4a10","#d08a1c","#ffc93c","#fff0a8"],"kind":"cells","query":{"measure":{"agg":"sum","field":"value"},"source":"loot"}}]
items = Loot as pictures: [{"icon":"own","kind":"points","query":{"source":"loot","where":[["quality","ge",1]]},"show":"name"}]
rare = Rare loot: [{"icon":"own","kind":"points","query":{"source":"loot","where":[["quality","ge",3]]},"show":"name","size":26}]
gold = Gold income: [{"colors":["#5a3b00","#c98a00","#ffd84a","#fffbe0"],"kind":"cells","query":{"measure":{"agg":"sum","field":"income"},"source":"money"}},{"icon":"goldcoin","kind":"points","query":{"source":"money","where":[["income","gt",0]]},"show":"cause"}]
goldway = Gold per hour along the way: [{"kind":"path","value":{"field":"income","mode":"rate","source":"money","within":300}}]
farm = Farming round: [{"colors":["#5a2a00","#c65a10","#ffb02e","#fff0b8"],"kind":"cells","query":{"measure":{"agg":"sum","field":"value"},"source":"loot"}},{"alpha":0.8,"color":"#f0f0f5","kind":"path"},{"icon":"own","kind":"points","query":{"source":"gather"},"show":"node"}]
kills = Kills as a heat map: [{"kind":"cells","query":{"source":"kills"}}]
swords = Kills as symbols: [{"icon":"swords","kind":"points","query":{"source":"kills"},"show":"name"}]
damage = Damage along the way: [{"kind":"path","value":{"field":"amount","mode":"rate","source":"fight_spells","within":60}}]
taken = Damage taken: [{"kind":"path","value":{"field":"damage","mode":"rate","source":"attackers","within":60}}]
fights = Fighting or travelling: [{"kind":"path","value":"combat"}]
deaths = Deaths: [{"alpha":0.55,"color":"#9aa0ad","kind":"path"},{"icon":"xmark","kind":"points","query":{"source":"life","where":[["state","eq","dead"]]},"size":24}]
elite = Special enemies: [{"icon":"crown","kind":"points","query":{"source":"kills","where":[["classification","in",["elite","rare","rareelite","worldboss"]]]},"show":"name","size":24}]
gather = Herbs and ore: [{"icon":"own","icons":{"herb":"flower","open":"chest","ore":"ore","skin":"paw"},"kind":"points","query":{"source":"gather"},"show":"gatherKind"}]
fishing = Fishing spots: [{"icon":"fish","kind":"points","query":{"source":"fishing"}}]
quests = Kills for quests: [{"icon":"exclaim","kind":"points","query":{"source":"kills","where":[["questName","ne",""]]},"show":"questName"}]
players = Player encounters: [{"colors":["#3a1f8f","#8a3ff0","#e65cff","#ffd6ff"],"kind":"cells","query":{"source":"players"}}]
names = Whom I met where: [{"icon":"own","kind":"points","query":{"source":"players"},"show":"name"}]
Static route instead of a query: "route" (route.version=1, ordered segments with map and integer points [x,y] 0..100000). Older form of a live map: "liveMap":{"path":true,"combat":true,"gold":true} (current character and area).
## STYLE
accent, colors (1..12), border, borderWidth 1..8, cornerRadius 0..24, outline (3..16 [x,y] per mille; no cornerRadius), barWidth 2..48, barGap 0..20, lineWidth 1..6, valueLabels (bool), durationClock (seconds as H:MM:SS), numbers (write in gold/silver/copper, seconds/minutes/hours/days, yards/meters/km/miles), shortNumbers (bool, 12.5k), text (title), background (card), grid (lines), heat (2-6 colours of a heatmap, little to much), heatForm soft/tiles, mapTone original/soft/dark/grey/night/paper.
## component/2
- "shape": rect, round, diamond, triangle, hexagon, octagon, pentagon, star, shield, none, free ("contour":[x1,y1,...] 3..160 points 0..1). "turn":0..359 clockwise. "size":{"w":1-24,"h":1-120} = grid cells it starts with.
- "visible":CONDITION. "rules":[{"when":CONDITION,"style":{...}}] up to 8, later wins; style: background, border, text, accent, alpha 0..100, caption, icon, blink:true, hide:true, sound warning/alarm/ping (once at start), "parts":{"value":{"color":"#ff8800"},"label1":{"hide":true}}; canvas: "p2" = 2nd item. Rule "do":[ACTION] once at start. "always":true = also off screen.
- CONDITION: {"state":"combat","is":true}, {"event":"loot","over":5000,"quality":4,"seconds":10} (epic up), {"target":"Name"}, {"timer":true} or a timer ID, {"value":"self","between":[10,20]}, {"value":FORMULA or {"game":"powerPct"},"op":"lt","to":25} (lt le gt ge eq ne, raw units; "to":{"var":NAME} = goal from a number control), {"variable":NAME,"equals":V}; {"all":[...]}, {"any":[...]}, {"not":C}; depth 6, 16 children.
- Rule "do": button actions run once when the rule starts while the element is shown, e.g. {"record":"Diary","text":"Level up"}; style may then be left out.
- Events: target, player-kill, loot, boss-kill, level-up, quest-done, death; "seconds" 1-600, over (copper).
- The event player-kill = an outdoor kill or a duel won.
- States: combat, resting, mounted, flying, swimming, stealth, dead, afk, group, raid, instance, city, world, battleground, arena, dungeon, raidinstance, pvp, target, enemy, auction, merchant, mail, bank, trade. Game values: healthPct, powerPct, targetHealthPct, level, money, freeBagSlots, petHealthPct, petPowerPct, petHappiness, speedPct, threatPct, fps, ping, dailyReset, weeklyReset, groupSize, groupLowestHealthPct, groupLowestManaPct, groupDead, groupOffline (group: of the living members).
- "interaction":{"send":"mob"} on a chart or table grouped by one field publishes the clicked key; receivers "interaction":{"listen":"mob","field":"npc"}; {"page":true} = a click filters the whole page.
- "parts" (views except canvas): title, meta, value, chart, axis, caption, menu, each RECT {"x":0,"y":0,"w":1000,"h":1000,"align":"LEFT/CENTER/RIGHT","hide":false} per mille from top left; "color", "bg", "fontSize" 6..96; without x,y,w,h = default place. Every text and button is a part: {"hide":true} removes, "text" rewords it ("{}" = the live text: "Gold: {}"). "bgHidden":true in parts = no background.
  Also (title, period, viewType, caption in all): model: figName figPrev figNext figNames figTime figRace figLook figLeft figRight figOut figIn; map: mapName mapReset mapLegend mapTexts.
  Also, by view: model: figName figPrev figNext figNames figTime figRace figLook figLeft figRight figOut figIn; timer: clock clockState clockLast btnStart btnPause btnResume btnStop; map: mapName mapReset mapLegend mapTexts; list: rowNames rowValues; table: headKey headValue headCount headShare colKey colValue colCount colShare; pie: pieRing pieNames pieValues; bar, line: axisFirst axisTop axisLast axisTitle axisTicks, bar barValues, line plotNames.
- parts.labels: up to 8 RECTs with "text" (max 120 bytes) or "icon" (star, circle, diamond, triangle, moon, square, cross, skull, coin, quest, flag, info, swords, sword, bow, shield, xmark, check, exclaim, target, goldcoin, coins, bag, chest, gem, flower, leaf, ore, pick, fish, hook, paw, grave, flame, drop, bolt, heart, person, group, steps, house, scroll, pin, crown). parts.values: up to 6 RECTs with "formula", "unit". parts.arrows: up to 6 RECTs with "direction". "rot" 0..359 counterclockwise.
- model: model={who:"target/last-target/latest/self/last-kill/group/name",name (or {"var":SELECT} = clicked players.guid/name),self (bool)}; no query. latest = last inspected.
- "view":"timer" (stopwatch): "timer":{"category":"Farm","auto":{"idle":300,"resume":"activity" (or "combat"),"zone":true}}.
- scatter: "axes":{"x":"t","y":"amount"}, numeric fields. histogram: query.group={field,bins} or {field,step}, measure count, no limit, sort, joins, span. heatmap: query on a source with map, x, y; count or an aggregate; "cells":5..60.
- sankey: "flows": up to 6 {"stage":1-5,"from","to","query"}, stage n = column n to n+1 (the same end joins them); ends = fields or {"label":"Wallet"}, one unit. network: flows in stage 1.
- map = uiMapID, x/y 0..1.
## Package and workspace
package/1: omniview, name, components (up to 24), imports into the open workspace. workspace/2 = a new dashboard: name (max 24), range session/today/week/all or {from,to}, scope, pages (1..8) with name, layout grid/canvas, items, notes; item ref = component id, grid pos={x,y,w,h} in cells of 24 columns.
## QUERY
{"source":SOURCE,"where":[[FIELD,OP,VALUE],...] (max 16, all must hold),"group":GROUP,"measure":MEASURE,"sort":"value (largest first)/asc (smallest first)/key/newest","limit":1-1000,"range":RANGE}. OP: eq ne lt le gt ge in contains ("in": up to 64 values).
MEASURE {"agg":"count/sum/avg/min/max/distinct/latest/median/percentile/stddev/variance/spread","field":FIELD}; default count (activity, combat_time: sum). latest = newest value, also of a text field (metric, value piece, list, table). percentile "p":1-99.
"clock": "left" = FIELD is a remaining time in seconds as recorded, counted on from its row; "until" = FIELD is a point in time, time until then; "since" = time passed since it. In seconds; left and until drop what has run out. Not with distinct, derive, of.
"derive":"gap" = seconds since the previous matching row, "diff" = change of FIELD since it, agg runs over these: {"agg":"median","derive":"gap"}. "of":{"agg":INNER,"field":F,"group":GROUP} = first per group, then agg: gold per day on average {"agg":"avg","of":{"agg":"sum","field":"amount","group":"day"}}.
GROUP: field, day/week/month/hour/minute/weekday/dayhour (0-23)/session, {"field":F,"step":N}, {"field":F,"bins":[0,100]} (max 24), or a list of up to 3 of these.
RANGE: {"last":"session/today/yesterday/week/lastweek/month/lastmonth/reset/weekreset/all/mon..sun"} (reset = server day, mon..sun = that day of this week), {"seconds":N}, {"minutes":N}, {"hours":N}, {"days":N}, {"from":EPOCH,"to":EPOCH}; "last":{"var":NAME} = value of a cycle; "shift":N or {"var":NUMBER} = so many lengths earlier (the 7 days before: days 7, shift 1). States of now need {"last":"all"}.
Joins: "joins":[{"source":"kills","left":"killSeq","right":"seq"}] or "on":[[left,right],...] (max 3), fields then linkN.FIELD, max 12; "mode":"left" keeps unmatched rows (link1.matched). Each match counts; distinct(seq) counts rows once.
Time joins, keys optional: "time":"during" (inside a span of intervals, combat_intervals, dungeon_visits), "overlap" (two span sources), "before"/"after" + "within":1-86400 s or {"var":NAME}, "asof" = last joined row up to it. linkN.offset = seconds between.
A 3D figure alone (view model) = hide title, period, viewType and all fig parts. Casts 5 s before each death {"source":"life","where":[["state","eq","dead"]],"joins":[{"source":"raw:player.cast","time":"before","within":5}],"group":"link1.spell"}.
Time sets: "span":{"of":[SET,...],"mode":"union/intersect","minus":[SET,...]} (max 4 each), SET {"source":...,"where":[...]} (these, activity, spans/...). Any source gives spans: "spans/next/SOURCE/BY" = until the next row, "spans/pair/SOURCE/BY/FIELD/A/B" = from A to B. Source "span_time" = seconds in the set: {"source":"span_time","span":{"of":[{"source":"intervals","where":[["category","eq","Farm"]]}],"minus":[{"source":"combat_intervals"}]}}.
Derived spans (write ^ as \u007c): "spans^next^SOURCE^BY" (a state lasts until the next row of the same BY), "spans^pair^SOURCE^BY^FIELD^START^STOP", "spans^gap^SOURCE^BY^N" (rows at most N s apart); fields of the first row plus start, seconds, count, open.
## FORMULA
{"query":QUERY without group}, {"const":N}, {"var":NAME}, {"now":true} (like t), {"ref":"name"}, {"op":"add/add_available/sub/mul/div/min/max","args":[A,B]}, {"op":"neg/abs/round/floor/ceil","args":[A]}, {"op":"rate","args":[A,SECONDS_FORMULA]} = A per that many seconds of active time; time:"elapsed" uses the wall-clock range. Accepts range, span or run; per place or day: the time spent there. per_hour, per_minute too. add/add_available/sub/min/max need equal units; add_available uses the known part when only one part exists, div of equal units = ratio; no data or division by zero shows a dash, never 0.
## DATA
id: type fields. num, copper (1 gold = 10000), sec and xp are numbers. * = also actor seq session t (t = seconds since 1970). + = a row per entry of a recorded list, also entry (its place) and current (true = newest known state). Numbers for a thing (item, spell, map, class, states) show their name; filter by number or name: ["map","eq","Orgrimmar"]. ITEM = num item itemClass itemSubclass quality quantity text className subclassName. PRICE = copper auctionValue marketValue vendorValue text priceSource.
achievements*: num id points; text name; bool again
action_slots*: num actionID slot spell; text actionKind trigger
activity: num actor
ammo*: num item moved quantity refill spent; bool inCombat
attackers*: num class damage fight level spell; sec seconds; text boss name; bool current isPet isPlayer lastBoss
auras*: num endsAt spell stacks; sec duration; text harmful state
bag_items*: ITEM PRICE; num usedSlots; text bagPlace name; bool bound
bag_value*: num pieces unpriced usedSlots; copper auctionValue marketValue vendorValue; text bagPlace
boss_fights*: num difficulty dropCount encounter instanceId size start; sec seconds; text boss drops instanceName; bool won
collection*: num id item; text kind name state
combat_damage: num abilityID actor criticalHits damage hits map t; text ability instanceName zone; bool pet
combat_deaths: num actor amount map overkill t x y; text instanceName killer killerType spell zone; bool melee
combat_events*: num amount logFile logLine subsecond; sec elapsed; text ability environmentCause eventKey eventType sourceName sourceRole stamp targetName targetRole
combat_group: num actor damage healing map petDamage t; text instanceName player zone; bool own
combat_intervals*: num map start; sec seconds
combat_minutes: num actor deaths done healed kills map t taken; text instanceName zone
combat_sessions: num actor deaths done healed kills t taken; sec seconds
combat_time: num actor
craft_materials*: num actionSeq capturedSlots craftSeq item itemID optionCount quantity recipe slot slotCount; bool required
crafts*: PRICE; num count itemID; text item name
duels*: sec seconds; text opponent result stage
dungeon_visits*: num copy difficulty freeAt instanceId map start; sec seconds; text instance instanceName; bool fresh inside
farm_values: num actor assumedReturnQuantity item map openSaleQuantity pricedSaleQuantity quantity soldQuantity t x y; copper historicalMarket observedNet
fight_spells*: num amount fight spell; sec seconds; text boss meterKind; bool current lastBoss
fight_stats*: num amount class fight npc; sec seconds; text boss meterKind name; bool current lastBoss own
fishing*: num map x y
gather*: num map objectId spell x y; sec seconds; text gatherKind node nodeId
gear*: num item slot; text trigger
groupmates*: num class level; text name role; bool online
intervals*: num id start; sec paused seconds total; text category name state zone; bool running
item_use*: ITEM PRICE; num map spell; text name zone; bool bound
key_bindings*: text command key; bool bound complete
key_use*: num slot spell; text key keySpell keyState
kills*: num levelDiff lootQuest map npc quest targetLevel x y; text classification creatureType credit killer lootQuestName name questName signal; bool isPlayer
life*: num map x y; text state
looks*: num class items sex; text name race; bool transmog
loot*: ITEM PRICE; num killSeq levelDiff lootQuest map npc objectId targetLevel variantRef x y; copper value; text fishing lootQuestName name sourceKind target; bool bound trackedQuest
money*: num itemID killSeq levelDiff lootQuest map npc quest targetLevel x y; copper amount expense income; text cause item lootQuestName questName target trigger what; bool crafted trackedQuest
movement*: num jumps longFalls map mountedYards samples yards; sec airSeconds glideSeconds; text zone
own_entries*: num changed goal id item map percent progress reached spell stock value x y; text list text; bool done
pets*: num happiness level; text family name trigger
players*: num class level map sex x y; text faction guid guild name race
pvp_match*: num damage deaths healing honor honorableKills killingBlows map winner; sec seconds; text name result
pvp_objective*: num left map max right value; text text
pvp_queue*: num slot; sec estimate expires waited; text name status
pvp_week*: num lastDK lastHK lastHonor lastStanding progress rank thisHK thisHonor
quest_items*: ITEM PRICE; num quest; text name questName; bool bound
quest_objectives*: num gain have index need quest; text kill questName text; bool current done
quests*: num id level; copper money; xp xp; text name state; bool complete current
rolls*: num item quality rollID rolled; text boss player rollChoice; bool own won
span_time: num actor
standings*: num gain item maximum percent reaction value; text key list name; bool current
wallet*: copper balance
xp*: num level map; xp amount max rested; text trigger zone; bool levelUp
xp_kills*: num levelDiff targetLevel; xp amount; text target
zones*: num difficulty map; text instance instanceName subzone zone
quests: a row per change; current = in my log now (also quest_objectives), else state turned-in.
money: cause (reason) merchant/auction/mail/trade/trainer/taxi/quest/loot/loot-model/service/guildbank/early/unknown; what = name of the item (sales and purchases too), quest, creature or word (deposit = fee, outbid, repair, flight ...); sold: income gt 0.
rolls: rollChoice need/greed/pass/disenchant. duels: count stage=result; result won/lost/fled.
Words: chat.message.channel say/party/guild/whisper/channel, sender = who; loot.fishing fishing/other; killerType npc/other-player/group-player/environment; classification normal/elite/rare/rareelite/worldboss.
loot: a row per stack, pieces = sum quantity; sourceKind creature/object/item. vendorValue/auctionValue = price * quantity, marketValue = auction else vendor. loot.value follows "valuation" of the query. itemClass/itemSubclass: 7/9 herb, 7/7 metal and stone, 7/5 cloth.
dungeon_visits: instance party/raid, freeAt = when it leaves the 5 per hour, inside = now.
gather: own collection, herb/ore/skin/open; node = name. bag_value: value per bagPlace carried/bank/warband after each change. wallet.balance: gold now. bag_items: contents now, a row per stack (sum quantity), bank too; in my bags = ["bagPlace","eq","carried"].
## Combat intent
- Live: canvas piece "live", "show":"spells" (or done, dps, taken, healing), no filters or math.
- Recorded fights: fight_spells (group spell, sum amount, meterKind=damage), fight_stats (own and others, me: own=true; group name, meterKind=damage/healing), attackers. current=true = the latest one, lastBoss=true = the latest boss fight.
- Log history over a period (Companion): combat_damage (group ability, sum damage) and the other combat_ sources.
valuation (loot only): {default:MODE,quality:{"0".."7":MODE},items:{ID:MODE},auctionCut:0..20,boundVendor:true}; MODE vendor/auction/auction-only/max/none.
xp.levelUp = new level. pvp_match: result also draw. dungeon_visits.fresh = new copy. craft_materials: item = ingredient of the output itemID; use required=true, optionCount=1.
key_use: keys per own cast, keyState one/several/none. ["trackedQuest","eq",true] on money/loot follows the focused quest.
## Lists (all *+)
list:achievement.criteria: num achievement quantity required; text name; bool completed
list:achievement.list: num achievement category part points; text date name; bool completed
list:auction.seen: num itemID quantity total; copper bid buyout; text seller source
list:character.actions: num actionSlot id; text kind trigger
list:character.bindings: num part parts; text command key
list:character.collection: num id part total; text kind trigger
list:character.equipment: num itemID slot; text item link trigger
list:character.equipset: num itemID set slot; text name; bool equipped
list:character.itemlevels: num average equipment equipped itemLevel slot
list:character.macros: text icon name text; bool perCharacter
list:character.spells: num spell; text trigger
list:character.stats: num value; text stat trigger
list:character.talents: num rank unspent; text key name trigger
list:character.traits: num config entryID node rank spec spell; text name specName trigger
list:client.capabilities.events: num missing part parts; text build event
list:client.capabilities.namespaces: num missing part parts; text build namespace
list:client.settings: num part parts; text name value
list:combat.meter: num damage healing; sec seconds; text name source
list:craft.others: num anchor count start; text guid item player reason
list:diag.api: text kind name
list:diag.events: num count; text name
list:diag.eventshape: text event kind
list:diag.probe: text key value what
list:economy.delta: num context previous; copper after before delta; text trigger
list:game.notice: num anchor ms; text channel format message sender value; bool secret
list:group.listing: num activity itemLevel members result total; sec listedFor; text leaderName
list:group.roster: num class level online size; text role; bool leader raid
list:ignore.list: text name
list:inspect.gear: num itemID slot; text guid item link name
list:inspect.honor: num value; text guid
list:inspect.look: num appearance class illusion sex slot; text guid race
list:inspect.talents: num config entryID node rank spell; text guid key
list:instance.lockouts: num bosses bossesKilled id size; sec remaining; text difficulty name progress; bool locked
list:item.batch.contexts: num action context map; text trigger
list:item.batch.samples: num action map sample; text trigger
list:item.detail.effects: num bind class level previous quality requiredLevel stack subclass variant; copper sell; text build effect equip locale name
list:item.detail.stats: num bind class level previous quality requiredLevel stack subclass variant; copper sell; text build equip locale name stat
list:item.lootsource: num action context npc objectId quantity slot slotType; text guid
list:item.rating: num itemID value; text item scale source; bool upgrade
list:item.reagent: num action itemID quantity slot; bool required
list:item.sample: num container previous quantity size slot variantRef; text guid mode scope; bool bound
list:item.tooltip: num item slot; text line link
list:journal.recording: text reason type; bool all
list:loot.rollresult: num itemID roll state; text item key kind player source winner; bool done
list:mail.pending: text sender; bool new
list:merchant.offer: num available itemID npc stack; copper price; text merchant; bool extended
list:minimap.tracking: text icon name
list:npc.gossip.options: num npc optionID; text name option text
list:npc.gossip.quests: num npc quest; text name questName text
list:pet.stable: num level npc stableSlot; text family name
list:profession.recipes: num max rank recipe; text kind name skill
list:progress.list: num collapsed maximum value; text key list name trigger
list:pvp.match: num damage deaths faction healing honor honorableKills killingBlows map own winner; sec seconds; text class instance name
list:quest.meta: num level npc quest requiredLevel zone; text source
list:quest.text.choices, list:quest.text.rewards: num itemID npc quantity quest xp; copper money; text objective stage text title
list:statistic.list: num id part; text name value
list:trainer.offer: num npc requiredLevel; copper cost; text name rank service state
list:transmog.slots: num appearance baseAppearance slot; bool hidden
list:travel.taxinodes: num map x y; text kind name
list:who.result: num level total; text className guild name race zone
list:world.explored: num area map overlays
list:world.poi: num id map x y; text atlas name
## RAW SOURCES
raw:TYPE (journal), raw:st.FUNCTION (client queries: raw:st.GetRestState), raw:ev.EVENT (client events); their lists: list:st., list:ev. All are * sources. Fields below and in the reference; of client queries and events in AI_SPEC_CLIENT.md beside it.
## Free surface ("view":"canvas", component/2)
Placed pieces, no top-level query or formula: "canvas":{"background":{...},"items":[...]} (max 48 items). x,y,w,h per mille of the element, colours "#rrggbb".
Base: canvas.background; role "background" = only the paper, every other shape "shape" (movable).
- background: {shape: rect/round/none, color, border, borderWidth 0-8, radius 0-48}
- {type:"shape", role: background/shape/decoration, shape: rect/round/circle, x,y,w,h, fill, stroke, width 1-12, radius 0-48}; shape "line": x,y,x2,y2, stroke, width; shape "path": points [[x,y],...] 2-64, closed, stroke, fill, width
- {type:"text", x,y,w,h, text, size 6-96, color, align LEFT/CENTER/RIGHT}
- {type:"value", x,y,w,h, formula, unit, size, color, align, barMax:positive number or formula; empty:"—", colors:[{"op":"lt","to":5,"color":"#ff6b5e"}] 1-8, first hit, "to" number, {"var":NAME} or formula; tip (tooltip; also text, live, stack)}
- {type:"stack", x,y,w,h, parts:[{title,color,formula}] 1-8 of one unit, legend:false, unit} = one divided bar.
- {type:"chart", x,y,w,h, query grouped by a time, color, width 1-6, bars:true, title (max 40, "" = none), axis:false, formula (one series from queries with the same time key), "series":[{title,color,formula}] up to 5 more (cumulative:true sums; with bars side by side; title, color name the first)}; the mouse shows each value.
  Details: {type:"chart", x,y,w,h, query grouped by day/week/month/hour/minute/weekday/session, color, width 1-6, bars:true (with series: columns side by side), title (own heading max 40 bytes, "" = none), axis:false (hides heading, value lines, first/last entry)}. Optional formula combines queries grouped by the same time key into one series, also for bars. It keeps newest query.limit keys, sums available parts, and includes covered zero-minute buckets. cumulative only inside series. "series":[{"title":"Kills","color":"#55bbff","formula":{"query":{"source":"kills"}}}] = up to 5 more formulas on the same time groups, each line scaled from its own min to max; newest 64 keys; cumulative:true sums from the left. Character balance = wallet, latest balance; the mouse shows each value.
- {type:"checklist", x,y,w,h, symbols: check/status, rows:[{text,state}] 1-1000, size, color, reset: daily/session}; status = empty/check/cross/warn.
- {type:"sheet", x,y,w,h, columns:[{title,width}], rows:[["cell",...]], header, size, color} = fixed texts to fill in (recorded data: table).
- {type:"table", x,y,w,h, query (grouped, 50 rows unless limit, max 1000), columns:[{show: key/icon/value/count/share/check/formula/delete_interval/entry_done/delete_entry, formula, unit (formula/value), title, width per mille, format:"start", bar:true, full value or formula, sort:"desc"/"asc" (starting order), keep:{"op":"ge","to":5} (only such rows), colors (to: formula too), tip}], header (click sorts), top:N (rows after sorting), doneColor (ticked rows), sortable:false, heat:"#rrggbb" = numbers as coloured boxes (when do I play: group "dayhour", pivot "weekday"), tiles:1-12 = grid of item/spell icons with their first number, "select":NAME (row click chooses its key), "pivot":FIELD}. Formula columns inherit the row group; agg latest of a source without that field = one number for every row (kills to the level: XP missing / avg XP). delete_interval: intervals by id; entry_done/delete_entry: own_entries by id.
  Details: {type:"table", x,y,w,h, query (grouped, 50 rows unless limit, max 1000), columns:[{show: key/icon/value/count/share/check/toggle/formula, formula, unit (formula/value), title, width (per mille of the table, all 1000, the rest is shared)}], toggle:{states:["vendor","auction","farm"],labels:["","AH"]}, header}. check = tick box per row. toggle (loot only, one table grouped by item) = switch per row for its valuation, drives all loot values of the canvas; states vendor, auction (vendor fallback), auction-only (unknown remains missing), farm, none (ignore). Formula column {"show":"formula","title":"Kills","formula":{"query":{"source":"kills"}}}: the table query gives row keys and order, each formula query inherits its group unless it sets an own matching one, with own where, range, measure; missing keys show a dash. Max 100 columns; long lists scroll, never shrink text for them. "pivot":"map" = measure by row group with a second field as columns (up to 10 values plus total; no toggle). Item names and icons show the game item tooltip on hover. "style" (see buttons) styles its buttons. With header, a click on a heading sorts ("sortable":false = not). "select":NAME = a row click chooses its key for the control "select" NAME (see controls). Formula column "format":"start" formats a Unix timestamp with a full date tooltip. Column "show":"delete_interval" only with source intervals grouped by id asks to remove a finished span of the current character; journal events stay. "tiles":1-12 shows the rows as that many pictures side by side (group item or spell), below each the first formula or value column in its colour, the other columns in the tooltip. Column "bar":true draws a bar behind the number (largest = full), "bar":100 is full at 100, "bar":FORMULA at a value of the row itself (its maximum); "colors" as for value ("to": number, word, {"var":NAME} or a formula of the row: green once the maximum is reached); "tip" explains the heading; "empty":"ready" stands in a formula cell without a value, "empty" of the table while it has no row. With own_entries grouped by id: "entry_done" (tick = done) and "delete_entry" (asks, then removes the entry).
- {type:"model", x,y,w,h, model as view "model"} = one 3D figure per surface. Its fig parts: component's "parts".
- {type:"live", x,y,w,h, show: target/class/level/taken/done/healing/dps/hps/time/attackers/spells/group/threat or a game value (see conditions; level = target), size, color, align} = now, display only. group = members with health and power, "lowest":true = least health first, colors = each by its health %; spells = my damage by ability; attackers = who hit me; threat = group on my target.
- {type:"map", x,y,w,h, mapLayers or mapViews, mapPlay, mapArea, mapTone, heatForm} as in view map.
- {type:"icon", x,y,w,h, symbol (names as parts.labels icon) or item or spell: number or {"var":NAME}, round:true}
- Form of a number: value with barMax or live percentage: look bar/column/ring/arc/cells, thick, track (colour behind), number:false, cells:N; stack look:"ring". Circle even:true = stays round; fit:true = a drawn picture keeps its form. "font" text/head/quest/fight and "outline":true on any text. Table lines:false; table/chart line = colour of the lines; column color, barColor, barWide (behind the row).
- "collapse" beside "items": true = an arrow folds the element to itself; {"keep":120} = to the band y+h<=120 (stays usable); {x,y,w,h,"edge":"right"} = to any window. "folded":true in it = starts folded. Piece "folded":{x,y,w,h} = its place while folded.
- "buttons":{STYLE} beside "items" = look of every button on the surface; a piece's "style" goes on top. STYLE: shape round/rect/pill/circle/none, fill, border, text (colours), borderWidth 0-6, radius 0-24, size 6-48, font as above, outline, icon play/pause/stop/record/menu/plus/minus/check/cross/up/down/left/right/reset/trash/dot/star or SIGN, show text/icon/both (icon alone: label = tooltip), and states "active" (on, chosen tab, running), "hover", "pressed", "disabled": {fill,border,text,icon}.
Build ONE element: stopwatch, figure, fold arrow on one surface.
## Controls (canvas pieces)
{type:"control", control:KIND, var:NAME, x,y,w,h, label, ...}. Values drive filters, formulas, periods, valuation and visibility in every component using the same NAME (letters, digits, _ -, max 32; one control per name).
- switch: value:false (tick box, true/false)
- cycle: options:[{label:"All"},{label:"Vendor",value:"vendor"}] 2-16, value (a click steps; no value = no restriction)
- number: value:10, min, max, step
- text: value
- now: label:"Reset", confirm, value:"session"/"today" = period before the first click (default all). A click starts a new count of queries with "range":{"since":NAME}, only those; old rounds too = stopwatch, button restart, table of its intervals
- stopwatch: label, category, auto, display "icons", onStop:[ACTION], countdown:SECONDS (rings and stops at 0, "repeat":true = starts over). Runs = spans of source "intervals" with that category. {"run":NAME} = its current run. EVERY query of a run gets both: "range":{"run":NAME},"span":{"of":[{"run":NAME}]} (span leaves pauses out); pace: {"op":"rate","run":NAME,"args":[F,{"var":"pace"}]}.
  Details stopwatch: label, category, auto (as "timer") = running time with Start, Pause/Resume, Stop on the surface, no extra "timer" component. countdown:SECONDS (5-86400) = it shows the time left instead, rings and stops at 0 (onStop runs only after a click on Stop), with "repeat":true it rings and starts over until Stop; colors:[{"op":"lt","to":300,"color":"#ff3b30"}] by the seconds left. Runs are spans of source "intervals" with that category (default label, else NAME; same character and category = same run). {"run":NAME} = its current run, after Stop the last one (frozen), before the first start nothing: "range":{"run":NAME} (start to now, pause or stop), "span":{"of":[{"run":NAME}]} (running parts only, pauses out), {"op":"rate","run":NAME,"args":[F,{"var":"pace"}]} (per pace seconds of running time). Use run for session trackers.
- fold: folds its own surface (needs canvas "collapse").
- select: label, unit, empty "all"/"none". Filled by "query":{grouped by one field} = a drop-down list of its keys ({"next":NAME} pages through them) or by a table "select":NAME (row click). span:{"source":SRC,"field":F} = {"run":NAME} is the chosen span. display "slot" (unit item/spell; square) = drag an item or spell in, filter field item/spell; onDrop:[ACTION].
  Details select: label, unit (shows the key: item/map/npc/quest/spell/datetime …), empty "all" (default, no choice = no filter) or "none" (no choice = nothing), span:{"source":SRC,"field":F} (SRC with start and seconds: intervals/id, dungeon_visits/start, combat_intervals/start). A table "select":NAME puts a clicked row's key in it (again = clear, row marked; × clears). display:"slot" with unit item or spell = a square the player drags an item (bags, bank, gear, merchant) or an ability (spellbook) into, Shift-click empties it, empty is "none" there; wide pieces show the name beside it. Everything with {"var":NAME} follows the thing: stock, price, week, course. Several slots with own names = a packed bag. onDrop:[ACTION] runs after dropping, e.g. [{"record":"Shopping","item":{"var":NAME},"value":{"const":1},"replace":true},{"reset":NAME}] = a list that grows with every item. Use {"var":NAME} in where, {"variable":NAME,"equals":KEY}, with span {"run":NAME} as period/span (chosen run, stay, fight). "query":{"source":"zones","range":{"last":"all"},"group":"zone","measure":{"agg":"count"}} = a drop-down list: a click opens the groups of this query (one group field, sort and limit as usual, filters may use other controls, so a second list can depend on the first); {"next":NAME,"by":1} and -1 page through it.
- time: time slider with play. range (whole period, default session), window:SECONDS (default from its start), speed 5-600 s, value 0-1000. Pieces follow with "range":{"run":NAME}; {"var":NAME} = its moment.
  Details time: label, range:RANGE (the whole period, default {"last":"session"}, without a control inside), window:SECONDS (only that long before the place; default everything from the start of the period), speed:5-600 (seconds to play the whole period, default 30), value:0-1000 (start place per mille, default 1000 = end, stays live). Dragged by hand or played with its button. Every query with "range":{"run":NAME} shows the time up to that place, also maps and "latest" (what was true then); {"var":NAME} = the moment itself (unit datetime). Actions: {"set":NAME,"value":0}, {"reset":NAME}.
- button: label, actions:[ACTION] 1-8 in order, confirm, active/enabled:CONDITION. ACTION {"set":NAME,"value":V} {"add":NAME,"by":N} {"toggle":NAME} {"next":NAME (cycle, select),"by":-1 or 1} {"reset":NAME} {"watch":NAME,"do":"start/pause/resume/stop/toggle/restart"} {"fold":"toggle/open/close"} {"record":LIST or {"var":NAME} (chosen list),"text":T,"value":FORMULA,"goal":N,"count":FORMULA,"item"/"spell":{"var":SELECT},"replace":true} (goal: counts from the click, own_entries.progress/percent, done by itself; replace: one entry per thing) {"forget":LIST,"item":{"var":SELECT}} ({"forget":LIST} = empty the list, "done":true = only finished) {"entry":SELECT,"do":"done/undone/toggle/delete/update"}.
  Details button: label, actions:[ACTION] 1-8 in order, confirm:"Question?", active:CONDITION (marked), enabled:CONDITION (greyed out while false). ACTION {"set":NAME,"value":V} (no value = all/clear), {"add":NAME,"by":N}, {"toggle":NAME}, {"next":NAME (cycle, select),"by":-1 or 1}, {"reset":NAME} (now: new count; else start value), {"watch":NAME,"do":"start/pause/resume/stop/toggle/restart"}, {"fold":"toggle/open/close"} (needs collapse), {"record":LIST or {"var":NAME} (the list a control stands at; at "all" one named like the control),"text":"…" or {"var":NAME},"value":FORMULA,"done":false,"goal":N or {"var":NAME},"count":FORMULA} (new own entry in source own_entries; value is worked out at the click and kept: a snapshot. With goal and count the entry counts by itself from the click on: fields goal, progress, percent, reached; done at the goal. Queries in count need no range. "item" or "spell": number or {"var":SELECT} = what the entry stands for: group own_entries by item or spell and add formula columns from bag_items, auras or cooldowns for an own watch list; "replace":true keeps one entry per thing), {"forget":LIST,"item"/"spell"/"text":…,"range":RANGE} (takes that entry out; range = only entries made in it; without item, spell and text the whole list, asks first; "done":true = only its finished entries), {"entry":SELECT,"do":"done/undone/toggle/delete/update","text":…,"value":FORMULA} (the entry chosen in that select control). A stopwatch's "onStop":[ACTION] runs right after Stop, before a restart starts the next run: {"record":"Runs","value":earnings with "range":{"run":NAME}} keeps the run value with the prices of that moment. Changes only this workspace and own entries, never anything in the game. Tab: {"actions":[{"set":"tab","value":"loot"}],"active":{"variable":"tab","equals":"loot"}}.
"display": switch "button" (active when on), cycle "tabs" (options side by side; option "icon"), stopwatch "icons" ([play/pause] clock [stop]). "style":{STYLE} on any control.
Use: filter ["zone","eq",{"var":NAME}] (any op but in; empty = condition dropped); {"var":"me"} = my character's name, no control needed. Formula {"var":NAME} (number, switch 1/0) or {"switch":NAME,"cases":{"vendor":F,"auction":F},"default":F} (one unit; switch cases "true"/"false"). Period of a query, rate or component {"since":NAME} or {"seconds":{"var":NAME}}. Loot "valuation":{"var":NAME} with vendor/auction/farm/none. "visible":{"variable":NAME} or {"variable":NAME,"equals":V} on a component or any piece.
Session dashboard: scope "character"; bind earnings to range.run and span.of.run, one loot valuation everywhere; past runs: join intervals "during", group link1.id. Bag slots now: raw:item.bagspace, latest free and total, range last all.
## Worked example: an editable session dashboard
{"canvas":{"background":{"border":"#5c5036","borderWidth":2,"color":"#15191f","radius":14,"shape":"round"},"buttons":{"active":{"fill":"#514329"},"border":"#514d42","borderWidth":1,"disabled":{"text":"#74777c"},"fill":"#242830","hover":{"border":"#e5c478"},"pressed":{"fill":"#3a3020"},"radius":5,"shape":"round","size":13,"text":"#e5c478"},"collapse":{"keep":109},"items":[{"category":"Farm","color":"#f0f3f6","control":"stopwatch","display":"icons","h":78,"onStop":[{"record":"Farmrunden","text":{"var":"farm_name"},"value":{"args":[{"query":{"measure":{"agg":"sum","field":"income"},"range":{"run":"farm_run"},"source":"money","span":{"of":[{"run":"farm_run"}]},"where":[["cause","in",["loot","loot-model"]]]}},{"query":{"measure":{"agg":"sum","field":"value"},"range":{"run":"farm_run"},"source":"loot","span":{"of":[{"run":"farm_run"}]}}}],"op":"add"}}],"size":19,"type":"control","var":"farm_run","w":430,"x":24,"y":19},{"align":"CENTER","color":"#e5c478","empty":"—","formula":{"args":[{"args":[{"query":{"measure":{"agg":"sum","field":"income"},"range":{"run":"farm_run"},"source":"money","span":{"of":[{"run":"farm_run"}]},"where":[["cause","in",["loot","loot-model"]]]}},{"query":{"measure":{"agg":"sum","field":"value"},"range":{"run":"farm_run"},"source":"loot","span":{"of":[{"run":"farm_run"}]}}}],"op":"add"}],"op":"per_hour","run":"farm_run"},"h":78,"size":20,"type":"value","w":341,"x":548,"y":19},{"control":"fold","h":78,"style":{"shape":"rect"},"type":"control","var":"farm_fold","w":74,"x":902,"y":19},{"control":"cycle","display":"tabs","h":65,"options":[{"label":"Loot","value":"loot"},{"label":"History","value":"chart"},{"label":"Statistics","value":"stats"},{"label":"Runs","value":"runs"},{"label":"Goals","value":"goals"}],"type":"control","value":"loot","var":"farm_view","w":952,"x":24,"y":379},{"fill":"#20252d","h":140,"radius":8,"role":"decoration","shape":"round","type":"shape","w":308,"x":24,"y":117},{"align":"CENTER","color":"#aeb8c6","h":38,"size":12,"text":"Total value","type":"text","w":292,"x":32,"y":124},{"align":"CENTER","color":"#e5c478","empty":"—","formula":{"args":[{"query":{"measure":{"agg":"sum","field":"income"},"range":{"run":"farm_run"},"source":"money","span":{"of":[{"run":"farm_run"}]},"where":[["cause","in",["loot","loot-model"]]]}},{"query":{"measure":{"agg":"sum","field":"value"},"range":{"run":"farm_run"},"source":"loot","span":{"of":[{"run":"farm_run"}]}}}],"op":"add"},"h":87,"size":23,"type":"value","w":292,"x":32,"y":165},{"fill":"#20252d","h":140,"radius":8,"role":"decoration","shape":"round","type":"shape","w":308,"x":346,"y":117},{"align":"CENTER","color":"#aeb8c6","h":38,"size":12,"text":"XP per hour","type":"text","w":292,"x":354,"y":124},{"align":"CENTER","color":"#f0f3f6","empty":"—","formula":{"args":[{"query":{"measure":{"agg":"sum","field":"amount"},"range":{"run":"farm_run"},"source":"xp","span":{"of":[{"run":"farm_run"}]}}}],"op":"per_hour","run":"farm_run"},"h":87,"size":23,"type":"value","w":292,"x":354,"y":165},{"fill":"#20252d","h":140,"radius":8,"role":"decoration","shape":"round","type":"shape","w":308,"x":668,"y":117},{"align":"CENTER","color":"#aeb8c6","h":38,"size":12,"text":"Bag slots free / total","type":"text","w":292,"x":676,"y":124},{"align":"RIGHT","color":"#9bcba8","empty":"—","formula":{"query":{"measure":{"agg":"latest","field":"free"},"range":{"last":"all"},"source":"raw:item.bagspace"}},"h":87,"size":23,"type":"value","w":102,"x":697,"y":165},{"align":"CENTER","color":"#aeb8c6","h":87,"size":19,"text":"/","type":"text","w":35,"x":799,"y":165},{"align":"LEFT","color":"#9bcba8","empty":"—","formula":{"query":{"measure":{"agg":"latest","field":"total"},"range":{"last":"all"},"source":"raw:item.bagspace"}},"h":87,"size":23,"type":"value","w":113,"x":835,"y":165},{"align":"CENTER","color":"#f0f3f6","empty":"—","formula":{"query":{"measure":{"agg":"count"},"range":{"run":"farm_run"},"source":"kills","span":{"of":[{"run":"farm_run"}]}}},"h":52,"size":18,"type":"value","w":306,"x":24,"y":268},{"align":"CENTER","color":"#aeb8c6","h":42,"size":12,"text":"Kills","type":"text","w":306,"x":24,"y":319},{"align":"CENTER","color":"#f0f3f6","empty":"—","formula":{"query":{"measure":{"agg":"sum","field":"quantity"},"range":{"run":"farm_run"},"source":"loot","span":{"of":[{"run":"farm_run"}]}}},"h":52,"size":18,"type":"value","w":306,"x":346,"y":268},{"align":"CENTER","color":"#aeb8c6","h":42,"size":12,"text":"Items looted","type":"text","w":306,"x":346,"y":319},{"align":"CENTER","color":"#e5c478","empty":"—","formula":{"query":{"measure":{"agg":"sum","field":"income"},"range":{"run":"farm_run"},"source":"money","span":{"of":[{"run":"farm_run"}]},"where":[["cause","in",["loot","loot-model"]]]}},"h":52,"size":18,"type":"value","w":306,"x":668,"y":268},{"align":"CENTER","color":"#aeb8c6","h":42,"size":12,"text":"Loot coins","type":"text","w":306,"x":668,"y":319},{"color":"#f0f3f6","columns":[{"show":"icon","width":58},{"show":"key","title":"Item","width":360},{"formula":{"query":{"measure":{"agg":"sum","field":"quantity"},"range":{"run":"farm_run"},"source":"loot","span":{"of":[{"run":"farm_run"}]}}},"show":"formula","title":"Qty","width":110},{"formula":{"args":[{"query":{"measure":{"agg":"sum","field":"value"},"range":{"run":"farm_run"},"source":"loot","span":{"of":[{"run":"farm_run"}]}}},{"query":{"measure":{"agg":"sum","field":"quantity"},"range":{"run":"farm_run"},"source":"loot","span":{"of":[{"run":"farm_run"}]}}}],"op":"div"},"show":"formula","title":"Each","width":155},{"show":"value","title":"Value","width":180},{"show":"toggle","title":"Mode","width":137}],"h":500,"header":true,"query":{"group":"item","limit":500,"measure":{"agg":"sum","field":"value"},"range":{"run":"farm_run"},"sort":"value","source":"loot","span":{"of":[{"run":"farm_run"}]}},"size":12,"toggle":{"labels":["NPC","AH","—"],"states":["vendor","auction-only","none"]},"type":"table","visible":{"equals":"loot","variable":"farm_view"},"w":952,"x":24,"y":474},{"bars":true,"color":"#e5c478","formula":{"args":[{"query":{"group":"minute","limit":30,"measure":{"agg":"sum","field":"value"},"range":{"run":"farm_run"},"sort":"key","source":"loot","span":{"of":[{"run":"farm_run"}]}}},{"query":{"group":"minute","limit":30,"measure":{"agg":"sum","field":"income"},"range":{"run":"farm_run"},"sort":"key","source":"money","span":{"of":[{"run":"farm_run"}]},"where":[["cause","in",["loot","loot-model"]]]}}],"op":"add"},"h":500,"query":{"group":"minute","limit":30,"measure":{"agg":"sum","field":"value"},"range":{"run":"farm_run"},"sort":"key","source":"loot","span":{"of":[{"run":"farm_run"}]}},"title":"Value per minute · last 30","type":"chart","visible":{"equals":"chart","variable":"farm_view"},"w":952,"x":24,"y":474},{"fill":"#20252d","h":170,"radius":8,"role":"decoration","shape":"round","type":"shape","visible":{"equals":"stats","variable":"farm_view"},"w":465,"x":24,"y":474},{"align":"CENTER","color":"#aeb8c6","h":38,"size":12,"text":"Kills per minute","type":"text","visible":{"equals":"stats","variable":"farm_view"},"w":449,"x":32,"y":481},{"align":"CENTER","color":"#f0f3f6","empty":"—","formula":{"args":[{"query":{"measure":{"agg":"count"},"range":{"run":"farm_run"},"source":"kills","span":{"of":[{"run":"farm_run"}]}}}],"op":"per_minute","run":"farm_run"},"h":117,"size":23,"type":"value","visible":{"equals":"stats","variable":"farm_view"},"w":449,"x":32,"y":522},{"fill":"#20252d","h":170,"radius":8,"role":"decoration","shape":"round","type":"shape","visible":{"equals":"stats","variable":"farm_view"},"w":465,"x":511,"y":474},{"align":"CENTER","color":"#aeb8c6","h":38,"size":12,"text":"Value per kill","type":"text","visible":{"equals":"stats","variable":"farm_view"},"w":449,"x":519,"y":481},{"align":"CENTER","color":"#e5c478","empty":"—","formula":{"args":[{"args":[{"query":{"measure":{"agg":"sum","field":"income"},"range":{"run":"farm_run"},"source":"money","span":{"of":[{"run":"farm_run"}]},"where":[["cause","in",["loot","loot-model"]]]}},{"query":{"measure":{"agg":"sum","field":"value"},"range":{"run":"farm_run"},"source":"loot","span":{"of":[{"run":"farm_run"}]}}}],"op":"add"},{"query":{"measure":{"agg":"count"},"range":{"run":"farm_run"},"source":"kills","span":{"of":[{"run":"farm_run"}]}}}],"op":"div"},"h":117,"size":23,"type":"value","visible":{"equals":"stats","variable":"farm_view"},"w":449,"x":519,"y":522},{"fill":"#20252d","h":170,"radius":8,"role":"decoration","shape":"round","type":"shape","visible":{"equals":"stats","variable":"farm_view"},"w":465,"x":24,"y":662},{"align":"CENTER","color":"#aeb8c6","h":38,"size":12,"text":"Items per minute","type":"text","visible":{"equals":"stats","variable":"farm_view"},"w":449,"x":32,"y":669},{"align":"CENTER","color":"#f0f3f6","empty":"—","formula":{"args":[{"query":{"measure":{"agg":"sum","field":"quantity"},"range":{"run":"farm_run"},"source":"loot","span":{"of":[{"run":"farm_run"}]}}}],"op":"per_minute","run":"farm_run"},"h":117,"size":23,"type":"value","visible":{"equals":"stats","variable":"farm_view"},"w":449,"x":32,"y":710},{"fill":"#20252d","h":170,"radius":8,"role":"decoration","shape":"round","type":"shape","visible":{"equals":"stats","variable":"farm_view"},"w":465,"x":511,"y":662},{"align":"CENTER","color":"#aeb8c6","h":38,"size":12,"text":"Total XP","type":"text","visible":{"equals":"stats","variable":"farm_view"},"w":449,"x":519,"y":669},{"align":"CENTER","color":"#f0f3f6","empty":"—","formula":{"query":{"measure":{"agg":"sum","field":"amount"},"range":{"run":"farm_run"},"source":"xp","span":{"of":[{"run":"farm_run"}]}}},"h":117,"size":23,"type":"value","visible":{"equals":"stats","variable":"farm_view"},"w":449,"x":519,"y":710},{"align":"LEFT","color":"#aeb8c6","h":50,"size":12,"text":"No auction price: value is missing.","type":"text","visible":{"equals":"stats","variable":"farm_view"},"w":952,"x":24,"y":854},{"color":"#f0f3f6","control":"text","h":60,"label":"Name of the run","size":12,"type":"control","value":"Run","var":"farm_name","visible":{"equals":"runs","variable":"farm_view"},"w":470,"x":24,"y":474},{"color":"#f0f3f6","control":"number","h":60,"label":"From seconds","max":36000,"min":0,"size":12,"step":60,"type":"control","value":0,"var":"farm_least","visible":{"equals":"runs","variable":"farm_view"},"w":470,"x":506,"y":474},{"color":"#f0f3f6","columns":[{"format":"start","formula":{"query":{"group":"id","measure":{"agg":"max","field":"start"},"range":{"last":"all"},"source":"intervals","where":[["category","eq","Farm"],["state","eq","stopped"]]}},"show":"formula","title":"Date","width":224},{"formula":{"query":{"group":"id","measure":{"agg":"latest","field":"zone"},"range":{"last":"all"},"source":"intervals","where":[["category","eq","Farm"],["state","eq","stopped"]]}},"show":"formula","title":"Start zone","width":208},{"formula":{"query":{"group":"id","measure":{"agg":"max","field":"seconds"},"range":{"last":"all"},"source":"intervals","where":[["category","eq","Farm"],["state","eq","stopped"]]}},"show":"formula","title":"Duration","width":145},{"formula":{"args":[{"query":{"group":"link1.id","joins":[{"source":"intervals","time":"during"}],"measure":{"agg":"sum","field":"income"},"range":{"last":"all"},"source":"money","where":[["cause","in",["loot","loot-model"]]]}},{"query":{"group":"link1.id","joins":[{"source":"intervals","time":"during"}],"measure":{"agg":"sum","field":"value"},"range":{"last":"all"},"source":"loot"}}],"op":"add_available"},"show":"formula","title":"Value","width":175},{"formula":{"args":[{"args":[{"args":[{"query":{"group":"link1.id","joins":[{"source":"intervals","time":"during"}],"measure":{"agg":"sum","field":"income"},"range":{"last":"all"},"source":"money","where":[["cause","in",["loot","loot-model"]]]}},{"query":{"group":"link1.id","joins":[{"source":"intervals","time":"during"}],"measure":{"agg":"sum","field":"value"},"range":{"last":"all"},"source":"loot"}}],"op":"add_available"},{"const":3600}],"op":"mul"},{"query":{"group":"id","measure":{"agg":"max","field":"seconds"},"range":{"last":"all"},"source":"intervals","where":[["category","eq","Farm"],["state","eq","stopped"]]}}],"op":"div"},"show":"formula","title":"Gold/h","unit":"copper/h","width":175},{"show":"delete_interval","width":73}],"h":430,"query":{"group":"id","limit":500,"measure":{"agg":"max","field":"start"},"range":{"last":"all"},"sort":"value","source":"intervals","where":[["category","eq","Farm"],["state","eq","stopped"],["seconds","ge",{"var":"farm_least"}]]},"size":12,"sortable":true,"type":"table","visible":{"equals":"runs","variable":"farm_view"},"w":952,"x":24,"y":544},{"actions":[{"do":"restart","watch":"farm_run"}],"confirm":"Start a new run? The current one ends and keeps its value.","control":"button","h":78,"label":"New run","style":{"icon":"reset","show":"icon"},"type":"control","var":"farm_new","w":67,"x":462,"y":19},{"color":"#f0f3f6","control":"number","h":66,"label":"Gold per hour goal (0 = off)","min":0,"size":13,"step":100000,"type":"control","unit":"copper","value":0,"var":"farm_goal","visible":{"equals":"goals","variable":"farm_view"},"w":952,"x":24,"y":474},{"color":"#f0f3f6","control":"number","h":66,"label":"Warn below free bag slots","max":100,"min":0,"size":13,"type":"control","value":4,"var":"farm_bags","visible":{"equals":"goals","variable":"farm_view"},"w":952,"x":24,"y":546},{"color":"#f0f3f6","control":"text","h":66,"label":"Note","size":13,"type":"control","var":"farm_note","visible":{"equals":"goals","variable":"farm_view"},"w":600,"x":24,"y":618},{"actions":[{"record":"Farmrunden","text":{"var":"farm_note"},"value":{"args":[{"query":{"measure":{"agg":"sum","field":"income"},"range":{"run":"farm_run"},"source":"money","span":{"of":[{"run":"farm_run"}]},"where":[["cause","in",["loot","loot-model"]]]}},{"query":{"measure":{"agg":"sum","field":"value"},"range":{"run":"farm_run"},"source":"loot","span":{"of":[{"run":"farm_run"}]}}}],"op":"add"}},{"reset":"farm_note"}],"control":"button","h":66,"label":"Keep current value","type":"control","var":"farm_keep","visible":{"equals":"goals","variable":"farm_view"},"w":340,"x":636,"y":618},{"color":"#f0f3f6","columns":[{"show":"key","title":"Kept","width":330},{"format":"start","formula":{"query":{"measure":{"agg":"max","field":"t"},"source":"own_entries"}},"show":"formula","title":"When","width":290},{"show":"value","title":"Value","unit":"copper","width":300},{"show":"delete_entry","width":80}],"h":278,"header":true,"query":{"group":"id","limit":200,"measure":{"agg":"sum","field":"value"},"range":{"last":"all"},"sort":"key","source":"own_entries","where":[["list","eq","Farmrunden"]]},"size":12,"type":"table","visible":{"equals":"goals","variable":"farm_view"},"w":952,"x":24,"y":696}]},"id":"show-farmer","omniview":"component/2","rules":[{"style":{"border":"#e5a03a","caption":"Below the gold goal","icon":"coin"},"when":{"all":[{"timer":true},{"op":"lt","to":{"var":"farm_goal"},"value":{"args":[{"args":[{"query":{"measure":{"agg":"sum","field":"income"},"range":{"run":"farm_run"},"source":"money","span":{"of":[{"run":"farm_run"}]},"where":[["cause","in",["loot","loot-model"]]]}},{"query":{"measure":{"agg":"sum","field":"value"},"range":{"run":"farm_run"},"source":"loot","span":{"of":[{"run":"farm_run"}]}}}],"op":"add"}],"op":"per_hour","run":"farm_run"}}]}},{"style":{"border":"#e0453a","caption":"Bags almost full","icon":"triangle","sound":"warning"},"when":{"op":"lt","to":{"var":"farm_bags"},"value":{"game":"freeBagSlots"}}}],"scope":"character","title":"Farm tracker","view":"canvas"}
## UNIT
class copper copper/count copper/h copper/min count count/h count/min countdown date datetime item map npc number number/min quest race ratio seconds sex spell text time xp xp/count xp/h xp/min (countdown = 2 d 5 h; time = 18:30; item, map, npc, quest, spell = name behind the number)
## LIMITS
JSON 262144 bytes; formula nodes 200, depth 12.
## EXAMPLES
{"omniview":"component/2","id":"goal","title":"Kill goal","view":"canvas","canvas":{"items":[{"type":"value","x":0,"y":0,"w":1000,"h":300,"formula":{"query":{"source":"kills"}},"barMax":20,"look":"ring"}]}}
{"omniview":"workspace/2","name":"Farm","range":"today","pages":[{"name":"Today","layout":"grid","items":[{"ref":"map","pos":{"x":0,"y":0,"w":8,"h":5}}]}],"components":[{"omniview":"component/2","id":"map","title":"Kills","view":"heatmap","query":{"source":"kills"}}]}
Canvas with a button that steps through the period, a value and a table:
{"omniview":"component/2","id":"gold-canvas","title":"Gold","view":"canvas","canvas":{"items":[{"type":"control","control":"cycle","var":"days","label":"Days","options":[{"label":"1","value":1},{"label":"7","value":7}],"value":7,"x":0,"y":0,"w":400,"h":120},{"type":"value","x":420,"y":0,"w":580,"h":120,"unit":"copper","formula":{"query":{"source":"money","range":{"days":{"var":"days"}},"measure":{"agg":"sum","field":"income"}}}},{"type":"table","x":0,"y":140,"w":1000,"h":860,"query":{"source":"money","range":{"days":{"var":"days"}},"group":"cause","measure":{"agg":"sum","field":"income"}},"columns":[{"show":"key"},{"show":"value"}]}]}}
## Registered raw schemas
raw:group.member*: num class level; text guid name realm role state unit; bool current online
raw:player.played*: num level total
raw:player.status*: bool afk combat dead dnd ffa ghost mounted pvp resting
raw:item.bagspace*: num bags free specialFree specialTotal total
raw:player.cast*: num anchor ms spell; text bar by cast state
raw:chat.message*: num channelNumber line; text channel channelName chatName flags guid language message sender target
raw:guild.member*: num level rankIndex; text class guid name rank state zone; bool current online
raw:friend.member*: num level; text area class guid name note state; bool current online
raw:cooldown.start*: num duration endsAt id itemID remaining slot spell; text kind
raw:player.title*: num title; text name
raw:player.bind*: text location trigger
raw:mail.pending*: bool new
raw:world.explored*: num map overlays
raw:raid.marker*: num marker; text guid name unit
raw:world.holiday*: num endsAt event startsAt; text ends kind starts title
raw:pvp.stats*: num dk hk rank sessionHK sessionHonor yesterdayHK yesterdayHonor; text trigger
raw:economy.mail*: num attachment attachments basis context counterparty days endsAt postage slot; copper amount cod; text state; bool itemsComplete returned
raw:economy.auction*: num auctionID band context duration endsAt itemID quantity status; copper bid buyout depositQuote unitPrice; sec seconds; text link state
raw:loot.roll*: num count endsAt itemID quality roll; sec seconds; text item; bool bop greed need
raw:achievement.criteria*: num achievement
raw:achievement.earned*: num id points; text name; bool again
raw:achievement.list*: num part
raw:achievement.summary*: num completed points total
raw:addon.integration*: text name version; bool loaded
raw:auction.seen*: num total; text source
raw:character.actions*: text trigger
raw:character.bindings*: num part parts
raw:character.collection*: num part total; text kind trigger
raw:character.equipment*: text trigger
raw:character.equipset*: num set; text name; bool equipped
raw:character.itemlevels*: num average equipment equipped
raw:character.macros*: 
raw:character.spells*: text trigger
raw:character.stats*: text trigger
raw:character.talents*: num unspent; text trigger
raw:character.traits*: num config spec; text specName trigger
raw:collection.unlock*: num appearance category id item; text guid kind name; bool removed
raw:combat.auraevent*: num anchor count epoch n skipped start; text data event reason
raw:combat.damagemeter*: num base n; text data head name order reason seconds
raw:combat.feedback*: num school; copper amount; text action flag unit
raw:combat.kill*: num map npc unit x y; text guid killer name signal; bool tapDenied
raw:combat.killer*: num kill; text guid name realm
raw:combat.message*: copper amount; text kind message name
raw:combat.meter*: sec seconds; text source
raw:combat.model*: num model npc; text guid token
raw:combat.player*: num class level map reaction sex x y; text faction guid guild name race realm token
raw:combat.presence*: num map sighting x y; text guid stage
raw:combat.spellevent*: num anchor count epoch n skipped start; text data event reason
raw:combat.state*: num map; text state
raw:combat.target*: num npc unit; text guid kind
raw:combat.threat*: num raw scaled status value; text mob unit; bool tanking
raw:combat.unit*: num level map maxHealth npc reaction x y; text classification creatureType family guid name token; bool dead tapDenied
raw:combat.vitals*: num anchor count epoch n skipped start; text data event reason
raw:combatlog.state*: num anchor epoch ms; text action detail mode; bool active remember
raw:coverage.gap*: num lastSeen previous; text reason
raw:craft.others*: num anchor count start; text data reason
raw:craft.seen*: num anchor count ms; text guid item player; bool self
raw:duel.state*: text opponent stage
raw:economy.baseline*: copper amount; text trigger
raw:economy.diagnostic*: num count; text reason source
raw:economy.gap*: num previous; text reason
raw:economy.interaction*: num map parent x y; text kind state zone
raw:economy.invoice*: num mail quantity; copper bid buyout commission deposit; text itemName role
raw:economy.item*: num itemID parent quantity slot; text link side
raw:economy.mailorigin*: num mail; text itemName notice; bool system
raw:economy.performance*: num calls maxUs totalUs; text signal
raw:economy.receipt*: num basis context counterparty itemID quantity quest slot stack; copper amount; text item kind; bool extended guild
raw:economy.stock*: num context; copper after before delta; text item
raw:economy.stockcheck*: num context slots variants; text state
raw:economy.trade*: num context counterparty offer ownAccepted theirAccepted; copper incoming outgoing; text state
raw:encounter.state*: num anchor difficulty ms size; text id name source state; bool success
raw:event.addon*: num anchor count epoch n skipped start; text data event reason
raw:event.block*: num anchor count epoch start; text data event reason
raw:event.character*: num anchor count epoch n skipped start; text data event reason
raw:event.client*: num anchor count epoch n skipped start; text data event reason
raw:event.fight*: num anchor count epoch n skipped start; text data event reason
raw:event.group*: num anchor count epoch n skipped start; text data event reason
raw:event.input*: num anchor count epoch n skipped start; text data event reason
raw:event.item*: num anchor count epoch n skipped start; text data event reason
raw:event.look*: num anchor count epoch n skipped start; text data event reason
raw:event.map*: num anchor count epoch n skipped start; text data event reason
raw:event.movement*: num anchor count epoch n skipped start; text data event reason
raw:event.pet*: num anchor count epoch n skipped start; text data event reason
raw:event.progress*: num anchor count epoch n skipped start; text data event reason
raw:event.pvp*: num anchor count epoch n skipped start; text data event reason
raw:event.quest*: num anchor count epoch n skipped start; text data event reason
raw:event.raw*: num n skipped; text event
raw:event.trade*: num anchor count epoch n skipped start; text data event reason
raw:event.unit*: num anchor count epoch n skipped start; text data event reason
raw:game.notice*: num anchor ms; text channel format message sender; bool secret
raw:group.listing*: num total
raw:group.look*: num class sex; text guid race
raw:group.lootrules*: num master threshold; text method
raw:group.readycheck*: sec seconds; text name stage unit; bool ready
raw:group.roster*: num online size; bool leader raid
raw:guild.event*: num days hours months years; text kind player rank target
raw:guild.motd*: text message
raw:guild.self*: num rankIndex; text guild rank realm
raw:hardcore.death*: text name
raw:identity.actor*: num region; text faction guid guidStatus name realm
raw:identity.observed*: num region; text faction guid guidStatus name realm
raw:ignore.list*: 
raw:inspect.gear*: text guid name
raw:inspect.honor*: text guid
raw:inspect.look*: num class sex; text guid race
raw:inspect.talents*: num config; text guid
raw:instance.lockouts*: 
raw:integration.status*: text detail name state
raw:item.action*: num basis context itemID map multicraft operation quality quantity quest recipe requiredSlots slot spell variant; text guid kind state; bool enchant
raw:item.ammo*: num quantity slot variant; text state
raw:item.appearance*: num appearance item source; text context link; bool collected sourceCollected
raw:item.coverage*: num container; text reason scope
raw:item.detail*: num bind class level previous quality requiredLevel stack subclass variant; copper sell; text build equip locale name
raw:item.lootkind*: num context; bool fishing
raw:item.lootposition*: num anchor context instance map ms mx my wx wy z
raw:item.lootsource*: num action context slot slotType
raw:item.rating*: num itemID; text item source; bool upgrade
raw:item.reagent*: num action quantity slot; bool required
raw:item.scanperf*: num calls maxUs over2ms totalUs
raw:item.tooltip*: num item slot; text link
raw:item.variant*: num enchant itemID suffix; text link string
raw:item.wealth*: num stat; text label trigger value
raw:item.weaponenchant*: num mainCharges mainId mainMs offCharges offId offMs; bool main off
raw:loot.message*: num count itemID line roll rollID; text guid item kind player rest text; bool itemFirst
raw:loot.rollresult*: num itemID; text item key source winner; bool done
raw:merchant.offer*: num npc; text merchant
raw:meter.event*: num anchor count epoch n skipped start; text data event reason
raw:minimap.tracking*: 
raw:movement.block*: num anchor instance map samples start; text data reason
raw:movement.edge*: num anchor facing flags instance map ms mx my wx wy z; text state
raw:movement.flutter*: num anchor count from to
raw:notice.chatevent*: num anchor count epoch n skipped start; text data event reason
raw:npc.gossip*: num npc; text name text
raw:pet.stable*: 
raw:pet.state*: num happiness level; text family name trigger; bool present
raw:player.attack*: text state
raw:player.aura*: num duration endsAt instance ms remaining spell stacks; text source state; bool harmful
raw:player.casttarget*: num spell; text cast target
raw:player.cc*: num ms school spell; text kind name
raw:player.combo*: num points; text target
raw:player.control*: text stage
raw:player.form*: num form forms spell; text name
raw:player.life*: num map ms x y; text state
raw:player.message*: num code ms; text kind message
raw:player.timer*: num max scale value; text label stage timer; bool paused
raw:player.xp*: num level max rested xp; text trigger
raw:price.external*: num age itemID; copper price; text item source
raw:profession.recipes*: num max rank; text skill
raw:progress.change*: num maximum value; copper before; text key list; bool removed
raw:progress.list*: num collapsed; text list trigger
raw:pvp.match*: num map own winner; sec seconds; text instance
raw:pvp.objective*: num kind left map max right value widget; text instance text
raw:pvp.queue*: num estimate expires instance slot waited; text map status
raw:pvp.week*: num lastDK lastHK lastHonor lastStanding progress rank thisHK thisHonor; text trigger
raw:query.aura*: num count epoch n; text data name reason
raw:query.character*: num count epoch n; text data name reason
raw:query.client*: num count epoch n; text data name reason
raw:query.group*: num count epoch n; text data name reason
raw:query.item*: num count epoch n; text data name reason
raw:query.look*: num count epoch n; text data name reason
raw:query.map*: num count epoch n; text data name reason
raw:query.performance*: num count epoch n; text data name reason
raw:query.progress*: num count epoch n; text data name reason
raw:query.pvp*: num count epoch n; text data name reason
raw:query.quest*: num count epoch n; text data name reason
raw:query.spell*: num count epoch n; text data name reason
raw:query.tooltip*: num count epoch n; text data name reason
raw:query.trade*: num count epoch n; text data name reason
raw:query.unit*: num count epoch n; text data name reason
raw:quest.meta*: num level quest requiredLevel zone; text source
raw:quest.objective*: num have index need quest; text kind text; bool done
raw:quest.removal*: num anchor map ms quest x y
raw:quest.state*: num level ms quest xp; copper money; text state title; bool complete
raw:quest.text*: num npc quest xp; copper money; text objective stage text title
raw:rare.seen*: num map npc x y; text source via; bool dead
raw:session.ended*: text reason
raw:session.started*: num interface; text addon build locale
raw:social.request*: text area detail kind name
raw:spell.learned*: num spell tab; text name
raw:state.block*: num count epoch; text data reason
raw:state.raw*: num n; text name reason
raw:statistic.list*: num part
raw:time.anchor*: num clock epoch heartbeat interval server; text format reason
raw:trainer.offer*: num npc; text name
raw:transmog.slots*: 
raw:travel.taxinodes*: num map
raw:who.result*: num total
raw:world.clock*: num hour minute server; text trigger
raw:world.itemtext*: num page; text creator material text title
raw:world.loading*: num anchor ms; text state
raw:world.poi*: num map
raw:world.vignette*: num id map x y; text atlas key name object
raw:world.zone*: num difficulty instance map; text instanceName instanceType signal subzone zone
raw:client.capabilities*: num missing part parts; text build
raw:client.moment*: num id; text kind
raw:client.setting*: text name value
raw:client.settings*: num part parts
raw:diag.api*: 
raw:diag.events*: 
raw:diag.eventshape*: text event
raw:diag.frame*: num addonKB fps home inKBs luaKB memoryUs ms outKBs samplerCalls samplerMaxUs samplerUs world
raw:diag.probe*: text what
raw:economy.delta*: num previous; copper after before delta; text trigger
raw:item.batch*: num action map; text trigger
raw:item.sample*: num container previous size; text mode scope
raw:journal.offload*: num pinned removed segment through; text archive reason state
raw:journal.recording*: text reason; bool all
raw:journal.removed*: num hours pinned removed through; text reason
raw:row.same*: num of
## Fixed choices of the client
OWNER (query, event or structure): value=choice; $ copper, s seconds, t point in time. Then every choice with its numbers.
AnimaDiversionNodeInfo: state=AnimaDiversionNodeState
AppearanceSourceInfo: categoryID=TransmogCollectionType,useErrorType=TransmogUseErrorType
ArdenwealdGardenData: remainingSeconds=t
AuctionHouseFilterGroup: category=AuctionHouseFilterCategory
BankTabData: bankType=BankType,depositFlags=BagSlotFlags
BattlemasterListInfo: matchmakingType=PvPMatchmakingType
BidInfo: timeLeft=AuctionHouseTimeLeftBand
BulkPurchaseIndividualProductResult: status=SimpleOrderStatus
BulletTextListWidgetVisualizationInfo: shownState=WidgetShownState,enabledState=WidgetEnabledState,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
ButtonHeaderWidgetVisualizationInfo: shownState=WidgetShownState,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
CalendarDayEvent: eventType=CalendarEventType,inviteStatus=CalendarStatus,inviteType=CalendarInviteType
CalendarEventInfo: eventType=CalendarEventType,repeatOption=CalendarEventRepeatOptions,inviteStatus=CalendarStatus,inviteType=CalendarInviteType
CalendarEventInviteInfo: inviteStatus=CalendarStatus,type=CalendarInviteType
CalendarEventStatusOption: status=CalendarStatus
CalendarEventTypeDisplayInfo: eventType=CalendarEventType
CalendarGuildEventInfo: eventType=CalendarEventType,inviteStatus=CalendarStatus
CaptureBarWidgetVisualizationInfo: shownState=WidgetShownState,glowAnimType=WidgetGlowAnimType,fillDirectionType=CaptureBarWidgetFillDirectionType,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
CaptureZoneVisualizationInfo: shownState=WidgetShownState,mode=ZoneControlMode,leadingEdgeType=ZoneControlLeadingEdgeType,dangerFlashType=ZoneControlDangerFlashType,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
ClickBindingInfo: type=ClickBindingType
ClubInfo: clubType=ClubType
ClubMemberInfo: role=ClubRoleIdentifier,presence=ClubMemberPresence,clubType=ClubType,faction=PvPFaction
ColorOverrideInfo: overrideType=ColorOverride
ConduitCollectionData: conduitType=SoulbindConduitType
ConsoleCommandInfo: category=ConsoleCategory,commandType=ConsoleCommandType
ContainerItemInfo: quality=ItemQuality
CovenantAbilityInfo: type=CovenantAbilityType
CraftingOrderBucketInfo: tipAmountAvg=$,tipAmountMax=$
CraftingOrderCustomerCategory: type=CraftingOrderCustomerCategoryType
CraftingOrderInfo: orderType=CraftingOrderType,orderState=CraftingOrderState,expirationTime=t,claimEndTime=t,tipAmount=$,consortiumCut=$,reagentState=CraftingOrderReagentsType
CraftingOrderMailInfo: reason=RcoCloseReason,commissionPaid=$
CraftingOrderPersonalOrdersInfo: profession=Profession
CraftingOrderReagentInfo: source=CraftingOrderReagentSource
CraftingReagentSlotSchematic: reagentType=CraftingReagentType,dataSlotType=TradeskillSlotDataType,orderSource=CraftingOrderReagentSource
CraftingRecipeRequirement: type=RecipeRequirementType
CraftingRecipeSchematic: recipeType=TradeskillRecipeType
CurrencyInfo: quality=ItemQuality
DamageMeterCombatSource: sourceDisplayType=DamageMeterSourceDisplayType
DelveAssistActionData: assistAction=AssistActionType
DiscordChatInfo: type=DiscordDisplayNameType
DiscreteProgressStepsVisualizationInfo: shownState=WidgetShownState,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
DoubleIconAndTextWidgetVisualizationInfo: shownState=WidgetShownState,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
DoubleStateIconRowVisualizationInfo: shownState=WidgetShownState,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
DoubleStatusBarWidgetVisualizationInfo: shownState=WidgetShownState,barValueTextType=StatusBarValueTextType,leftBarTooltipLoc=UIWidgetTooltipLocation,rightBarTooltipLoc=UIWidgetTooltipLocation,fillMotionType=UIWidgetMotionType,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
EditModeLayoutInfo: layoutType=EditModeLayoutType,interfaceStyle=InputDeviceInterfaceType
EditModeSystemInfo: system=EditModeSystem
EncounterJournalItemInfo: filterType=ItemSlotFilterType
EncounterLootDropInfo: playerRollState=EncounterLootDropRollState
EncounterLootDropRollInfo: state=EncounterLootDropRollState
EncounterTimelineEventInfo: source=EncounterTimelineEventSource,duration=s,maxQueueDuration=s,icons=EncounterEventIconmask,severity=EncounterEventSeverity
EncounterWarningInfo: duration=s,severity=EncounterEventSeverity
EngravingData: equipmentSlot=InventoryType
EventToastInfo: eventType=EventToastEventType,displayType=EventToastDisplayType
FillUpFramesWidgetVisualizationInfo: shownState=WidgetShownState,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
GossipOptionRewardInfo: rewardType=GossipOptionRewardType
GossipOptionUIInfo: status=GossipOptionStatus
GroupBuffItem: flags=GroupBuffItemFlags
GroupBuffVisualAlertInfo: visualValue=VisualAlertType
GroupFinderActivityInfo: displayType=LFGListDisplayType
GuildRenameStatus: refundEligibleEndTime=t,nextRenameTime=t,renamePrice=$,refundAmount=$,currentGuildMoney=$,result=GuildErrorType,reservedNameExpirationTime=t
HorizontalCurrenciesWidgetVisualizationInfo: shownState=WidgetShownState,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
HouseInfo: moveOutTime=t
HouseLevelReward: type=HouseLevelRewardType,valueType=HouseLevelRewardValueType
HouseOwnerCharacterInfo: error=HouseOwnerError
HousingBlueprintBudgetEntry: budgetType=HousingBudgetType
HousingBlueprintContentEntry: contentType=HousingBlueprintContentType
HousingBlueprintContentGroup: contentType=HousingBlueprintContentType
HousingBlueprintContentInfo: unmetRequirementFlags=HousingBlueprintUnmetRequirementFlags,blockingRequirementFlags=HousingBlueprintUnmetRequirementFlags
HousingBlueprintInfo: blueprintType=HousingBlueprintType,creationTime=t
HousingCatalogEntryVariantID: entryType=HousingCatalogEntryType
IconAndTextWidgetVisualizationInfo: state=IconAndTextWidgetState,tooltipLoc=UIWidgetTooltipLocation,shiftTextType=IconAndTextShiftTextType,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
IconTextAndBackgroundWidgetVisualizationInfo: shownState=WidgetShownState,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
IconTextAndCurrenciesWidgetVisualizationInfo: shownState=WidgetShownState,enabledState=WidgetEnabledState,descriptionShownState=WidgetShownState,descriptionEnabledState=WidgetEnabledState,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
IncreasedTraitData: itemQualityIncreasing=ItemQuality
ItemDisplayVisualizationInfo: shownState=WidgetShownState,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
ItemInteractionFrameInfo: interactionType=UIItemInteractionType,flags=UIItemInteractionFlags
ItemPurchaseInfo: money=$,refundSeconds=t
ItemUpgradeLevelInfo: moneyCost=$
LfgEntryData: voiceMode=LFGEntryVoiceMode,duration=t,playstyle=LFGEntryPlaystyle,generalPlaystyle=LFGEntryGeneralPlaystyle
LfgSearchResultData: voiceMode=LFGEntryVoiceMode,age=t,playstyle=LFGEntryPlaystyle,generalPlaystyle=LFGEntryGeneralPlaystyle
MapTaxiNodeInfo: faction=FlightPathFaction
MatchDetail: type=MatchDetailType
MatchDetails: matchType=EndOfMatchType
MinimapScriptTrackingFilter: filterID=MinimapTrackingFilter
NeighborhoodInfo: suggestionReason=HouseFinderSuggestionReason
NeighborhoodPlotMapInfo: ownerType=HousingPlotOwnerType
OwnedAuctionInfo: status=AuctionStatus,timeLeft=AuctionHouseTimeLeftBand
PartyPoseInfo: flags=PartyPoseFlags
PingTypeInfo: type=PingSubjectType
PlayerChoiceInfo: playerChoiceLayout=PlayerChoiceLayout
PlayerChoiceOptionInfo: rarity=PlayerChoiceRarity
PlayerInfoCharacterData: sex=UnitSex
PowerTypeChange: powerType=PowerType
PreyHuntProgressWidgetVisualizationInfo: shownState=WidgetShownState,progressState=PreyHuntProgressState,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
ProfessionInfo: profession=Profession
PvpBrawlInfo: brawlType=BrawlType
QuestInfo: frequency=QuestFrequency,questClassification=QuestClassification
QuestLineInfo: floorLocation=QuestLineFloorLocation
QuestPOIMapInfo: questTagType=QuestTagType
QuestRewardCurrencyInfo: questRewardContextFlags=QuestRewardContextFlags
QuestRewardSpellInfo: type=QuestCompleteSpellType
QuestTagInfo: quality=WorldQuestQuality
RafRecruit: subStatus=RafRecruitSubStatus,versionRecruited=RecruitAFriendRewardsVersion
RafRecruitActivity: state=RafRecruitActivityState
RafReward: rafVersion=RecruitAFriendRewardsVersion,rewardType=RafRewardType
RafVersionInfo: rafVersion=RecruitAFriendRewardsVersion
ScenarioHeaderCurrenciesAndBackgroundWidgetVisualizationInfo: shownState=WidgetShownState,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
ScenarioHeaderTimerWidgetVisualizationInfo: shownState=WidgetShownState,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
ScheduledEventInfo: startTime=t,endTime=t,duration=t
SelfResurrectOption: optionType=SelfResurrectOptionType
SpacerVisualizationInfo: shownState=WidgetShownState,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
SpellBookItemInfo: itemType=SpellBookItemType
SpellDiminishTrackerInfo: category=SpellDiminishCategory
SpellDisplayVisualizationInfo: tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
SpellPowerCostInfo: type=PowerType
SplashScreenInfo: screenType=SplashScreenType
StackedResourceTrackerWidgetVisualizationInfo: shownState=WidgetShownState,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
StatusBarWidgetVisualizationInfo: shownState=WidgetShownState,barValueTextType=StatusBarValueTextType,overrideBarTextShownType=StatusBarOverrideBarTextShownType,colorTint=StatusBarColorTintValue,tooltipLoc=UIWidgetTooltipLocation,fillMotionType=UIWidgetMotionType,barTextEnabledState=WidgetEnabledState,barTextFontType=UIWidgetFontType,barTextSizeType=UIWidgetTextSizeType,textEnabledState=WidgetEnabledState,textFontType=UIWidgetFontType,textSizeType=UIWidgetTextSizeType,glowAnimType=WidgetGlowAnimType,showGlowState=WidgetShowGlowState,fillMinOpacity=WidgetOpacityType,fillMaxOpacity=WidgetOpacityType,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
TaxiNodeInfo: state=FlightPathState
TextColumnRowEntryInfo: enabledState=WidgetEnabledState,hAlign=WidgetTextHorizontalAlignmentType
TextColumnRowVisualizationInfo: shownState=WidgetShownState,textSizeType=UIWidgetTextSizeType,fontType=UIWidgetFontType,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
TextWithStateWidgetVisualizationInfo: shownState=WidgetShownState,enabledState=WidgetEnabledState,textSizeType=UIWidgetTextSizeType,fontType=UIWidgetFontType,tooltipLoc=UIWidgetTooltipLocation,hAlign=WidgetTextHorizontalAlignmentType,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
TextWithSubtextWidgetVisualizationInfo: shownState=WidgetShownState,enabledState=WidgetEnabledState,textSizeType=UIWidgetTextSizeType,fontType=UIWidgetFontType,tooltipLoc=UIWidgetTooltipLocation,hAlign=WidgetTextHorizontalAlignmentType,subTextSizeType=UIWidgetTextSizeType,subTextFontType=UIWidgetFontType,subTextHAlign=WidgetTextHorizontalAlignmentType,subTextEnabledState=WidgetEnabledState,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
TextureAndTextRowVisualizationInfo: shownState=WidgetShownState,textSizeType=UIWidgetTextureAndTextSizeType,groupAlignment=UIWidgetHorizontalDirection,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
TextureAndTextVisualizationInfo: shownState=WidgetShownState,tooltipLoc=UIWidgetTooltipLocation,textSizeType=UIWidgetTextureAndTextSizeType,textFormatType=UIWidgetTextFormatType,updateAnimType=UIWidgetUpdateAnimType,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
TieredEntranceRewardInfo: rewardType=TieredEntranceRewardType
TradeSkillRecipeInfo: relativeDifficulty=TradeskillRelativeDifficulty
TraitConfigInfo: type=TraitConfigType
TraitDefinitionInfo: subType=TraitDefinitionSubType
TraitEntryInfo: type=TraitNodeEntryType
TraitNodeInfo: type=TraitNodeType
TransmogAppearanceSourceInfoData: category=TransmogCollectionType
TransmogOutfitOptionInfo: type=TransmogOutfitSlotOption
TransmogOutfitOptionSheatheCategoryInfo: sheatheCategory=TransmogOutfitSlotOptionSheatheCategory
TransmogOutfitSlotGroup: position=TransmogOutfitSlotPosition
TransmogOutfitSlotInfo: slot=TransmogOutfitSlot,type=TransmogType,collectionType=TransmogCollectionType
TugOfWarWidgetVisualizationInfo: shownState=WidgetShownState,glowAnimType=WidgetGlowAnimType,tooltipLoc=UIWidgetTooltipLocation,neutralFillStyle=TugOfWarStyleValue,markerArrowShownState=TugOfWarMarkerArrowShownState,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
UIModelSceneCameraInfo: flags=ModelSceneSetting
UIWidgetCurrencyInfo: textFontType=UIWidgetFontType,textSizeType=UIWidgetTextSizeType,textEnabledState=WidgetEnabledState,iconSizeType=WidgetIconSizeType,updateAnimType=UIWidgetUpdateAnimType
UIWidgetIconInfo: sourceType=WidgetIconSourceType,sizeType=WidgetIconSizeType,tooltipLoc=UIWidgetTooltipLocation
UIWidgetInfo: widgetType=UIWidgetVisualizationType
UIWidgetItemInfo: textDisplayStyle=ItemDisplayTextDisplayStyle,iconSizeType=WidgetIconSizeType,infoTextEnabledState=WidgetEnabledState,itemNameTextFontType=UIWidgetFontType,itemNameTextSizeType=UIWidgetTextSizeType,infoTextFontType=UIWidgetFontType,infoTextSizeType=UIWidgetTextSizeType,itemNameCustomColor=WidgetEnabledState,itemNameCustomColorOverrideState=UIWidgetOverrideState
UIWidgetSetInfo: layoutDirection=UIWidgetSetLayoutDirection
UIWidgetSpellButtonInfo: icon=UIWidgetButtonIconType,enabledState=UIWidgetButtonEnabledState,cooldownType=UIWidgetSpellButtonCooldownType
UIWidgetSpellInfo: shownState=WidgetShownState,enabledState=WidgetEnabledState,iconSizeType=WidgetIconSizeType,iconDisplayType=SpellDisplayIconDisplayType,textShownState=SpellDisplayTextShownStateType,borderColor=SpellDisplayBorderColor,textFontType=UIWidgetFontType,textSizeType=UIWidgetTextSizeType,hAlignType=WidgetTextHorizontalAlignmentType,tint=SpellDisplayTint,showGlowState=WidgetShowGlowState
UIWidgetStateIconInfo: iconState=IconState
UiMapDetails: mapType=UIMapType,flags=UIMapFlag
UnitPowerBarWidgetVisualizationInfo: shownState=WidgetShownState,barValueTextType=StatusBarValueTextType,overrideBarTextShownType=StatusBarOverrideBarTextShownType,tooltipLoc=UIWidgetTooltipLocation,fillMotionType=UIWidgetMotionType,flashBlendModeType=UIWidgetBlendModeType,sparkBlendModeType=UIWidgetBlendModeType,flashMomentType=WidgetUnitPowerBarFlashMomentType,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
ViewedTransmogOutfitSlotInfo: displayType=TransmogOutfitDisplayType,warning=TransmogOutfitSlotWarning,error=TransmogOutfitSlotError,sheatheCategory=TransmogOutfitSlotOptionSheatheCategory
WeaponEnchantInfo: enchantType=ItemEnchantType
WeatherInfo: type=WeatherType
WorldLootObjectInfo: inventoryType=InventoryType
WorldPVPBattlegroundInfo: startTime=t
ZoneControlVisualizationInfo: shownState=WidgetShownState,mode=ZoneControlMode,leadingEdgeType=ZoneControlLeadingEdgeType,dangerFlashType=ZoneControlDangerFlashType,tooltipLoc=UIWidgetTooltipLocation,inAnimType=WidgetAnimationType,outAnimType=WidgetAnimationType,widgetScale=UIWidgetScale,layoutDirection=UIWidgetLayoutDirection,modelSceneLayer=UIWidgetModelSceneLayer
ZoneEntry: state=ZoneControlState,activeState=ZoneControlActiveState,fillType=ZoneControlFillType
C_AddOns.GetAddOnEnableState: state=AddOnEnableState
C_AddOns.GetAddOnSecurity: security=AddOnSecurityStatus
C_Bank.FetchDepositedMoney: amount=$
C_ChatInfo.GetChannelRuleset: ruleset=ChatChannelRuleset
C_ChatInfo.GetChannelRulesetForChannelID: ruleset=ChatChannelRuleset
C_Commentator.GetMatchDuration: seconds=t
C_ContentTracking.GetBestMapForTrackable: result=ContentTrackingResult
C_ContentTracking.GetCurrentTrackingTarget: targetType=ContentTrackingTargetType
C_ContentTracking.IsNavigable: result=ContentTrackingResult
C_CurrencyInfo.CanTransferCurrency: failureReason=AccountCurrencyTransferResult
C_CurrencyInfo.GetCurrencyFilter: filterType=CurrencyFilterType
C_DateAndTime.GetSecondsUntilDailyReset: seconds=t
C_DateAndTime.GetSecondsUntilWeeklyReset: seconds=t
C_DateAndTime.GetServerTimeLocal: serverTimeLocal=t
C_DateAndTime.GetWeeklyResetStartTime: seconds=t
C_DelvesUI.GetTieredEntranceType: entranceType=TieredEntranceType
C_DelvesUI.GetWorldTierDifficultyForActivePlayer: difficulty=WorldTierDifficulty
C_EncounterJournal.GetSlotFilter: filter=ItemSlotFilterType
C_Engraving.GetExclusiveCategoryFilter: category=InventoryType
C_GamePad.GetPowerLevel: powerLevel=GamePadPowerLevel
C_GameRules.GetCurrentEventRealmQueues: eventRealmQueues=EventRealmQueues
C_GameRules.GetForeverExperiencePreset: preset=ForeverExperiencePreset
C_GuildInfo.GetPreferredPlaySettings: lastPreferredLocaleChangeDate=t,lastPreferredDatacenterLocalityChangeDate=t
C_InputInterfaceStyle.GetCurrentStyle: style=InputDeviceInterfaceType
C_Item.GetItemInfo: itemQuality=ItemQuality
C_Item.GetItemInventoryType: inventoryType=InventoryType
C_Item.GetItemInventoryTypeByID: inventoryType=InventoryType
C_Item.GetItemQuality: itemQuality=ItemQuality
C_Item.GetItemQualityByID: itemQuality=ItemQuality
C_ItemSocketInfo.GetCurrUIType: uiType=ItemSocketInfoUIType
C_ItemSocketInfo.GetSocketItemInfo: quality=ItemQuality
C_KeyBindings.GetCustomBindingType: customBindingType=CustomBindingType
C_KeyBindings.GetTurnStrafeStyle: style=TurnStrafeStyle
C_LFGList.GetPremadeGroupFinderStyle: style=PremadeGroupFinderStyle
C_LobbyMatchmakerInfo.GetCurrQueueState: queueState=PlunderstormQueueState
C_Map.GetMapArtHelpTextPosition: position=MapCanvasPosition
C_Map.GetMapArtZoneTextPosition: position=MapCanvasPosition
C_ModelInfo.GetModelSceneInfoByID: modelSceneType=ModelSceneType
C_MountJournal.GetDisplayedMountInfo: faction=PvPFaction
C_MountJournal.GetMountInfoByID: faction=PvPFaction
C_Navigation.GetTargetState: state=NavigationState
C_PartyInfo.GetLootMethod: method=LootMethod
C_PartyInfo.GetLootMethodStyle: methodStyle=LootMethodStyles
C_PartyInfo.GetRestrictPings: restrictTo=RestrictPingsTo
C_PlayerInfo.GetContentDifficultyCreatureForPlayer: difficulty=RelativeContentDifficulty
C_PlayerInfo.GetContentDifficultyQuestForPlayer: difficulty=RelativeContentDifficulty
C_PlayerInfo.GetSex: sex=UnitSex
C_PvP.GetActiveMatchDuration: seconds=t
C_PvP.GetActiveMatchState: state=PvPMatchState
C_PvP.GetOutdoorPvPWaitTime: pvpWaitTime=t
C_PvP.GetWorldPvPWaitTime: pvpWaitTime=t
C_QuestInfoSystem.GetQuestClassification: classification=QuestClassification
C_QuestLog.GetBountySetInfoForMapID: displayLocation=MapOverlayDisplayLocation
C_QuestLog.GetQuestWatchType: watchType=QuestWatchType
C_QuestSession.GetAvailableSessionCommand: command=QuestSessionCommand
C_QuestSession.GetPendingCommand: command=QuestSessionCommand
C_Reputation.GetReputationSortType: sortType=ReputationSortType
C_RestrictedActions.GetAddOnRestrictionState: state=AddOnRestrictionState
C_Secrets.GetPowerTypeSecrecy: secrecy=SecrecyLevel
C_Secrets.GetSpellAuraSecrecy: secrecy=SecrecyLevel
C_Secrets.GetSpellCastSecrecy: secrecy=SecrecyLevel
C_SpellBook.FindSpellBookSlotForSpell: spellBookItemSpellBank=SpellBookSpellBank
C_SpellBook.GetSpellBookItemType: itemType=SpellBookItemType
C_SuperTrack.GetHighestPrioritySuperTrackingType: type=SuperTrackingType
C_SuperTrack.GetSuperTrackedContent: trackableType=ContentTrackingType
C_SuperTrack.GetSuperTrackedMapPin: type=SuperTrackingMapPinType
C_TradeSkillUI.GetProfessionByInventorySlot: profession=Profession
C_TradeSkillUI.GetProfessionForCursorItem: profession=Profession
C_Trainer.GetTrainerType: trainerType=TrainerType
C_TransmogOutfitInfo.GetEquippedSlotOptionFromTransmogSlot: option=TransmogOutfitSlotOption
C_TransmogOutfitInfo.GetItemModifiedAppearanceEffectiveCategory: categoryID=TransmogCollectionType
GetPVPLifetimeStats: lifetimeMaxPVPRank=PvPRanks
GetSpecializationSystem: system=SpecializationSystem
UnitPhaseReason: reason=PhaseReason
UnitPowerType: powerType=PowerType
UnitPvpClassification: classification=PvPUnitClassification
UnitSexBase: sex=UnitSex
ADDON_RESTRICTION_STATE_CHANGED: type=AddOnRestrictionType,state=AddOnRestrictionState
AUCTION_HOUSE_SHOW_ERROR: error=AuctionHouseError
AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION: notification=AuctionHouseNotification
AUCTION_HOUSE_SHOW_NOTIFICATION: notification=AuctionHouseNotification
AVATAR_LIST_UPDATED: clubType=ClubType
AZERITE_ESSENCE_ACTIVATED: slot=AzeriteEssenceSlot
AZERITE_ESSENCE_ACTIVATION_FAILED: slot=AzeriteEssenceSlot
BAG_CLOSED: bagID=BagIndex
BAG_UPDATE: bagID=BagIndex
BANK_TABS_CHANGED: bankType=BankType
BANK_TAB_SETTINGS_UPDATED: bankType=BankType
BC_26_EXPERIENCE_CHANGED: newExperience=Bc26Experience,oldExperience=Bc26Experience
BULK_PURCHASE_RESULT_RECEIVED: result=BulkPurchaseResult
BULK_REFUND_RESULT_RECEIVED: result=BulkRefundResult
B_NET_NEIGHBORHOOD_LIST_UPDATED: result=HousingResult
CANCEL_NEIGHBORHOOD_INVITE_RESPONSE: result=NeighborhoodInviteResult
CAN_LOCAL_WHISPER_TARGET_RESPONSE: status=ChatWhisperTargetStatus
CINEMATIC_START: forcedAspectRatio=CameraModeAspectRatio
CLIENT_SCENE_OPENED: sceneType=ClientSceneType
CLUB_ERROR: action=ClubActionType,error=ClubErrorType,clubType=ClubType
CLUB_FINDER_APPLICATIONS_UPDATED: type=ClubFinderRequestType
CLUB_FINDER_CLUB_LIST_RETURNED: type=ClubFinderRequestType
CLUB_FINDER_CLUB_REPORTED: type=ClubFinderRequestType
CLUB_FINDER_PLAYER_PENDING_LIST_RECIEVED: type=ClubFinderRequestType
CLUB_FINDER_RECRUITMENT_POST_RETURNED: type=ClubFinderRequestType
CLUB_FINDER_RECRUITS_UPDATED: type=ClubFinderRequestType
CLUB_MEMBER_PRESENCE_UPDATED: presence=ClubMemberPresence
CLUB_REMOVED_MESSAGE: clubRemovedReason=ClubRemovedReason
COLOR_OVERRIDE_UPDATED: overrideType=ColorOverride
COMBAT_LOG_MESSAGE: order=CombatLogMessageOrder
CONFIRM_BATTLE_NET_FRIEND_INVITE_SHOW: friendLevel=BattleNetFriendLevel
CONTENT_TRACKING_UPDATE: type=ContentTrackingType
CONTRIBUTION_CHANGED: state=ContributionState,result=ContributionResult
CRAFTINGORDERS_CLAIM_ORDER_RESPONSE: result=CraftingOrderResult
CRAFTINGORDERS_CRAFT_ORDER_RESPONSE: result=CraftingOrderResult
CRAFTINGORDERS_DISPLAY_CRAFTER_FULFILLED_MSG: tipAmount=$
CRAFTINGORDERS_FULFILL_ORDER_RESPONSE: result=CraftingOrderResult
CRAFTINGORDERS_ORDER_CANCEL_RESPONSE: result=CraftingOrderResult
CRAFTINGORDERS_ORDER_PLACEMENT_RESPONSE: result=CraftingOrderResult
CRAFTINGORDERS_REJECT_ORDER_RESPONSE: result=CraftingOrderResult
CRAFTINGORDERS_RELEASE_ORDER_RESPONSE: result=CraftingOrderResult
CRAFTINGORDERS_UPDATE_ORDER_COUNT: orderType=CraftingOrderType
CREATE_NEIGHBORHOOD_RESULT: result=HousingResult
CURRENCY_TRANSFER_FAILED: failureReason=AccountCurrencyTransferResult
CURSOR_CHANGED: newCursorType=UICursorType,oldCursorType=UICursorType
DAMAGE_METER_COMBAT_SESSION_UPDATED: type=DamageMeterType
ENCOUNTER_TIMELINE_VIEW_ACTIVATED: viewType=EncounterTimelineViewType
ENCOUNTER_TIMELINE_VIEW_DEACTIVATED: viewType=EncounterTimelineViewType
ENTITLEMENT_DELIVERED: entitlementType=WoWEntitlementType
EVENT_REALM_QUEUES_UPDATED: eventRealmQueues=EventRealmQueues
FRAME_MANAGER_UPDATE_FRAME: type=UIFrameType
GAMEPAD_POSSESS_BAR_OVERRIDE_CHANGED: oldOverride=GamepadPossessBarOverride,newOverride=GamepadPossessBarOverride
GAMEPAD_STANCE_BAR_OVERRIDE_CHANGED: oldOverride=GamepadStanceBarOverride,newOverride=GamepadStanceBarOverride
GAME_PAD_POWER_CHANGED: powerLevel=GamePadPowerLevel
GOSSIP_CONFIRM: cost=$
GUILD_PREFERRED_PLAY_SETTINGS_UPDATED: lastPreferredLocaleChangeDate=t,lastPreferredDatacenterLocalityChangeDate=t
GUILD_RENAME_NAME_CHECK: status=GuildErrorType
GUILD_RENAME_REFUND_RESULT: status=GuildErrorType
HANDLE_UI_ACTION: actionType=UIActionType
HOUSE_EDITOR_MODE_CHANGED: currentEditMode=HouseEditorMode
HOUSE_EDITOR_MODE_CHANGE_FAILURE: result=HousingResult
HOUSE_EXTERIOR_POSITION_FAILURE: housingResult=HousingResult
HOUSE_RESERVATION_RESPONSE_RECIEVED: result=HousingResult
HOUSE_RESET_FAILED: result=HousingResult
HOUSING_BASIC_MODE_HOVERED_TARGET_CHANGED: targetType=HousingBasicModeTargetType
HOUSING_BASIC_MODE_PLACEMENT_FLAGS_UPDATED: targetType=HousingBasicModeTargetType,activeFlags=HousingDecorPlacementRestriction
HOUSING_BASIC_MODE_SELECTED_TARGET_CHANGED: targetType=HousingBasicModeTargetType
HOUSING_BLUEPRINT_COLLECTION_FAILURE: result=HousingResult
HOUSING_BLUEPRINT_CONTENTS_FAILURE: result=HousingResult
HOUSING_BLUEPRINT_DELETE_FAILURE: result=HousingResult
HOUSING_BLUEPRINT_EXPORT_FAILURE: result=HousingResult
HOUSING_BLUEPRINT_IMPORT_FAILURE: result=HousingResult
HOUSING_BLUEPRINT_RENAME_FAILURE: result=HousingResult
HOUSING_CLEANUP_MODE_HOVERED_TARGET_CHANGED: targetType=HousingCleanupModeTargetType
HOUSING_CORE_FIXTURE_CHANGED: coreFixtureType=HousingFixtureType
HOUSING_CUSTOMIZE_MODE_HOVERED_TARGET_CHANGED: targetType=HousingCustomizeModeTargetType
HOUSING_CUSTOMIZE_MODE_SELECTED_TARGET_CHANGED: targetType=HousingCustomizeModeTargetType
HOUSING_DECOR_DYE_FAILURE: housingResult=HousingResult
HOUSING_DECOR_PLACE_FAILURE: housingResult=HousingResult
HOUSING_DECOR_PLACE_SUCCESS: size=HousingCatalogEntrySize
HOUSING_DECOR_PRECISION_MANIPULATION_EVENT: event=TransformManipulatorEvent
HOUSING_DECOR_PRECISION_SUBMODE_CHANGED: activeSubmode=HousingPrecisionSubmode
HOUSING_DECOR_SELECT_RESPONSE: result=HousingResult
HOUSING_EXPERT_MODE_HOVERED_TARGET_CHANGED: targetType=HousingExpertModeTargetType
HOUSING_EXPERT_MODE_PLACEMENT_FLAGS_UPDATED: targetType=HousingExpertModeTargetType,activeFlags=HousingDecorPlacementRestriction
HOUSING_EXPERT_MODE_SELECTED_TARGET_CHANGED: targetType=HousingExpertModeTargetType
HOUSING_LAYOUT_ROOM_COMPONENT_THEME_SET_CHANGED: result=HousingResult
HOUSING_ROOM_COMPONENT_CUSTOMIZATION_CHANGE_FAILED: housingResult=HousingResult
HOUSING_SET_EXTERIOR_HOUSE_SIZE_RESPONSE: result=HousingResult
HOUSING_SET_EXTERIOR_HOUSE_TYPE_RESPONSE: result=HousingResult
HOUSING_SET_FIXTURE_RESPONSE: result=HousingResult
INPUT_DEVICE_INTERFACE_TRANSITION: newMode=InputDeviceInterfaceType,oldMode=InputDeviceInterfaceType
ITEM_LOCKED: bagOrSlotIndex=BagIndex
ITEM_LOCK_CHANGED: bagOrSlotIndex=BagIndex
ITEM_UNLOCKED: bagOrSlotIndex=BagIndex
JAILERS_TOWER_LEVEL_UPDATE: type=JailersTowerType
LEAVE_PARTY_CONFIRMATION: reason=LeavePartyConfirmReason
NEIGHBORHOOD_INVITE_RESPONSE: result=NeighborhoodInviteResult
NEIGHBORHOOD_LIST_UPDATED: result=HousingResult
NEW_HOUSING_ITEM_ACQUIRED: itemType=HousingItemToastType
PENDING_NEIGHBORHOOD_INVITES_RECIEVED: result=NeighborhoodInviteResult
PHOTO_SHARING_PHOTO_UPLOAD_STATUS: uploadStatus=PhotoSharingUploadStatus
PLAYER_INTERACTION_MANAGER_FRAME_HIDE: type=PlayerInteractionType
PLAYER_INTERACTION_MANAGER_FRAME_SHOW: type=PlayerInteractionType
PLAYER_SWING: swingType=PlayerSwingType
PLAYER_SWING_RANGE_UPDATE: swingType=PlayerSwingType
PVP_MATCH_COMPLETE: duration=t
QUEST_SESSION_NOTIFICATION: result=QuestSessionResult
RAF_ENTITLEMENT_DELIVERED: entitlementType=WoWEntitlementType,rafVersion=RecruitAFriendRewardsVersion
READY_CHECK: readyCheckTimeLeft=t
REPORT_PLAYER_RESULT: result=SendReportResult,reportType=ReportType
REQUESTED_GUILD_RENAME_RESULT: status=GuildErrorType
SHOW_SUBSCRIPTION_INTERSTITIAL: type=SubscriptionInterstitialType
SOCKET_INFO_UI_EVENT_REGISTRATION_UPDATE: uiType=ItemSocketInfoUIType
SPELL_ACTIVATION_OVERLAY_SHOW: locationType=ScreenLocationType
START_PLAYER_COUNTDOWN: timeRemaining=t,totalTime=t
START_TIMER: timerType=StartTimerType,timeRemaining=t,totalTime=t
STOP_TIMER_OF_TYPE: timerType=StartTimerType
TRACKABLE_INFO_UPDATE: type=ContentTrackingType
TRACKED_ACHIEVEMENT_UPDATE: elapsed=t
TRACKING_TARGET_INFO_UPDATE: targetType=ContentTrackingTargetType
TRANSMOG_SEARCH_UPDATED: searchType=TransmogSearchType,collectionType=TransmogCollectionType
URL_TEXTURE_REQUEST_RESULT: result=UrlTextureResult
VIEWED_TRANSMOG_OUTFIT_SLOT_OPTION_CHANGED: slot=TransmogOutfitSlot,option=TransmogOutfitSlotOption
VIEWED_TRANSMOG_OUTFIT_SLOT_SAVE_SUCCESS: slot=TransmogOutfitSlot,type=TransmogType,option=TransmogOutfitSlotOption
VIEWED_TRANSMOG_OUTFIT_SLOT_WEAPON_OPTION_CHANGED: slot=TransmogOutfitSlot,weaponOption=TransmogOutfitSlotOption
VOICE_CHAT_ACTIVE_VOICE_PROVIDER_CHANGED: voiceProviderID=VoiceProviderID
VOICE_CHAT_CHANNEL_JOINED: status=VoiceChatStatusCode,channelType=ChatChannelType
VOICE_CHAT_COMMUNICATION_MODE_CHANGED: communicationMode=CommunicationMode
VOICE_CHAT_ERROR: statusCode=VoiceChatStatusCode
VOICE_CHAT_LOGIN: status=VoiceChatStatusCode
VOICE_CHAT_LOGOUT: status=VoiceChatStatusCode
VOICE_CHAT_PENDING_CHANNEL_JOIN_STATE: channelType=ChatChannelType
VOICE_CHAT_TTS_PLAYBACK_FAILED: status=VoiceTtsStatusCode
VOICE_CHAT_TTS_SPEAK_TEXT_UPDATE: status=VoiceTtsStatusCode
VOICE_CHAT_VOICE_PROVIDER_CHANGED: voiceProviderID=VoiceProviderID
WARGAME_REQUESTED: timeoutSeconds=t
WORLD_CURSOR_TOOLTIP_UPDATE: anchorType=WorldCursorAnchorType
AccountCurrencyTransferResult: 0=Success,1=InvalidCharacter,2=CharacterLoggedIn,3=InsufficientCurrency,4=MaxQuantity,5=InvalidCurrency,6=NoValidSourceCharacter,7=ServerError,8=CannotUseCurrency,9=TransactionInProgress,10=CurrencyTransferDisabled
AddOnEnableState: 0=None,1=Some,2=All
AddOnRestrictionState: 0=Inactive,1=Activating,2=Active
AddOnRestrictionType: 0=Combat,1=Encounter,2=ChallengeMode,3=PvPMatch,4=Map,5=Chat
AddOnSecurityStatus: 0=Secure,1=Insecure,2=Banned,3=NotAvailable
AnimaDiversionNodeState: 0=Unavailable,1=Available,2=SelectedTemporary,3=SelectedPermanent,4=Cooldown
AssistActionType: 0=None,1=LoungingPlayer,2=GraveMarker,3=PlacedVo,4=PlayerGuardian,5=PlayerSlayer,6=CapturedBuff
AuctionHouseError: 0=NotEnoughMoney,1=HigherBid,2=BidIncrement,3=BidOwn,4=ItemNotFound,5=RestrictedAccountTrial,6=HasRestriction,7=IsBusy,8=Unavailable,9=ItemHasQuote,10=DatabaseError,11=MinBid,12=NotEnoughItems,13=RepairItem,14=UsedCharges,15=QuestItem,16=BoundItem,17=ConjuredItem,18=LimitedDurationItem,19=IsBag,20=EquippedBag,21=WrappedItem,22=LootItem,23=DoubleBid,24=FavoritesMaxed,25=ItemNotAvailable,26=ItemBoundToAccountUntilEquip
AuctionHouseFilterCategory: 0=Uncategorized,1=Equipment,2=Rarity
AuctionHouseNotification: 0=BidPlaced,1=AuctionRemoved,2=AuctionWon,3=AuctionOutbid,4=AuctionSold,5=AuctionExpired
AuctionHouseTimeLeftBand: 0=Short,1=Medium,2=Long,3=VeryLong
AuctionStatus: 0=Active,1=Sold
AzeriteEssenceSlot: 0=MainSlot,1=PassiveOneSlot,2=PassiveTwoSlot,3=PassiveThreeSlot
BagIndex: -3=Accountbanktab,-2=Characterbanktab,-1=Keyring,0=Backpack,1=Bag_1,2=Bag_2,3=Bag_3,4=Bag_4,5=ReagentBag,6=CharacterBankTab_1,7=CharacterBankTab_2,8=CharacterBankTab_3,9=CharacterBankTab_4,10=CharacterBankTab_5,11=CharacterBankTab_6,12=CharacterBankTab_7,13=CharacterBankTab_8,14=CharacterBankTab_9,15=AccountBankTab_1,16=AccountBankTab_2,17=AccountBankTab_3,18=AccountBankTab_4,19=AccountBankTab_5,20=AccountBankTab_6,21=AccountBankTab_7,22=AccountBankTab_8,23=AccountBankTab_9
BagSlotFlags: 1=DisableAutoSort,2=ClassEquipment,4=ClassConsumables,8=ClassProfessionGoods,16=ClassJunk,32=ClassQuestItems,64=ExcludeJunkSell,128=ClassReagents,256=ExpansionCurrent,512=ExpansionLegacy
BankType: 0=Character,1=Guild,2=Account
BattleNetFriendLevel: 1=BattleTag,2=RealID,3=Title
Bc26Experience: 0=Skyborne,1=Dungeon
BrawlType: 0=None,1=Battleground,2=Arena,3=LFG,4=SoloShuffle,5=SoloRbg
BulkPurchaseResult: 0=ResultOk,1=ResultInProgress,2=ResultPartialSuccess,3=ResultFailed,4=ResultTooManyProducts,5=ResultSystemDisabled,6=ResultInsufficientFunds,7=ResultPurchaseTimeout
BulkRefundResult: 0=ResultOk,1=ResultFailed,2=ResultInvalidRequest,3=ResultRefundWindowExpired,4=ResultSystemDisabled,5=ResultTimeout
CalendarEventRepeatOptions: 0=Never,1=Weekly,2=Biweekly,3=Monthly
CalendarEventType: 0=Raid,1=Dungeon,2=PvP,3=Meeting,4=Other,5=HeroicDeprecated
CalendarInviteType: 0=Normal,1=Signup
CalendarStatus: 0=Invited,1=Available,2=Declined,3=Confirmed,4=Out,5=Standby,6=Signedup,7=NotSignedup,8=Tentative
CameraModeAspectRatio: 0=Default,1=LegacyLetterbox,2=HighDefinition_16_X_9,3=Cinemascope_2_Dot_4_X_1
CaptureBarWidgetFillDirectionType: 0=RightToLeft,1=LeftToRight
ChatChannelRuleset: 0=None,1=Mentor,2=Disabled,3=ChromieTimeCataclysm,4=ChromieTimeBuringCrusade,5=ChromieTimeWrath,6=ChromieTimeMists,7=ChromieTimeWoD,8=ChromieTimeLegion
ChatChannelType: 0=None,1=Custom,2=PrivateParty,3=PublicParty,4=Communities,5=DiscordParty,6=DiscordGuild,7=DiscordSolo
ChatWhisperTargetStatus: 0=CanWhisper,1=CanWhisperGuild,2=Offline,3=WrongFaction
ClickBindingType: 0=None,1=Spell,2=Macro,3=Interaction,4=PetAction
ClientSceneType: 0=DefaultSceneType,1=MinigameSceneType
ClubActionType: 0=ErrorClubActionSubscribe,1=ErrorClubActionCreate,2=ErrorClubActionEdit,3=ErrorClubActionDestroy,4=ErrorClubActionLeave,5=ErrorClubActionCreateTicket,6=ErrorClubActionDestroyTicket,7=ErrorClubActionRedeemTicket,8=ErrorClubActionGetTicket,9=ErrorClubActionGetTickets,10=ErrorClubActionGetBans,11=ErrorClubActionGetInvitations,12=ErrorClubActionRevokeInvitation,13=ErrorClubActionAcceptInvitation,14=ErrorClubActionDeclineInvitation,15=ErrorClubActionCreateStream,16=ErrorClubActionEditStream,17=ErrorClubActionDestroyStream,18=ErrorClubActionInviteMember,19=ErrorClubActionEditMember,20=ErrorClubActionEditMemberNote,21=ErrorClubActionKickMember,22=ErrorClubActionAddBan,23=ErrorClubActionRemoveBan,24=ErrorClubActionCreateMessage,25=ErrorClubActionEditMessage,26=ErrorClubActionDestroyMessage
ClubErrorType: 0=ErrorCommunitiesNone,1=ErrorCommunitiesUnknown,2=ErrorCommunitiesNeutralFaction,3=ErrorCommunitiesUnknownRealm,4=ErrorCommunitiesBadTarget,5=ErrorCommunitiesWrongFaction,6=ErrorCommunitiesRestricted,7=ErrorCommunitiesIgnored,8=ErrorCommunitiesGuild,9=ErrorCommunitiesWrongRegion,10=ErrorCommunitiesUnknownTicket,11=ErrorCommunitiesMissingShortName,12=ErrorCommunitiesProfanity,13=ErrorCommunitiesTrial,14=ErrorCommunitiesVeteranTrial,15=ErrorCommunitiesChatMute,16=ErrorClubFull,17=ErrorClubNoClub,18=ErrorClubNotMember,19=ErrorClubAlreadyMember,20=ErrorClubNoSuchMember,21=ErrorClubNoSuchInvitation,22=ErrorClubInvitationAlreadyExists,23=ErrorClubInvalidRoleID,24=ErrorClubInsufficientPrivileges,25=ErrorClubTooManyClubsJoined,26=ErrorClubVoiceFull,27=ErrorClubStreamNoStream,28=ErrorClubStreamInvalidName,29=ErrorClubStreamCountAtMin,30=ErrorClubStreamCountAtMax,31=ErrorClubMemberHasRequiredRole,32=ErrorClubSentInvitationCountAtMax,33=ErrorClubReceivedInvitationCountAtMax,34=ErrorClubTargetIsBanned,35=ErrorClubBanAlreadyExists,36=ErrorClubBanCountAtMax,37=ErrorClubTicketCountAtMax,38=ErrorClubTicketNoSuchTicket,39=ErrorClubTicketHasConsumedAllowedRedeemCount,40=ErrorClubDoesntAllowCrossFaction,41=ErrorClubEditHasCrossFactionMembers
ClubFinderRequestType: 0=None,1=Guild,2=Community,3=All
ClubMemberPresence: 0=Unknown,1=Online,2=OnlineMobile,3=Offline,4=Away,5=Busy
ClubRemovedReason: 0=None,1=Banned,2=Removed,3=ClubDestroyed
ClubRoleIdentifier: 1=Owner,2=Leader,3=Moderator,4=Member
ClubType: 0=BattleNet,1=Character,2=Guild,3=Other
ColorOverride: 0=ItemQualityPoor,1=ItemQualityCommon,2=ItemQualityUncommon,3=ItemQualityRare,4=ItemQualityEpic,5=ItemQualityLegendary,6=ItemQualityArtifact,7=ItemQualityAccount
CombatLogMessageOrder: 0=Newest,1=Oldest
CommunicationMode: 0=PushToTalk,1=OpenMic
ConsoleCategory: 0=Debug,1=Graphics,2=Console,3=Combat,4=Game,5=Default,6=Net,7=Sound,8=Gm,9=Reveal,10=None
ConsoleCommandType: 0=Cvar,1=Command,2=Macro,3=Script
ContentTrackingResult: 0=Success,1=DataPending,2=Failure
ContentTrackingTargetType: 0=JournalEncounter,1=Vendor,2=Achievement,3=Profession,4=Quest
ContentTrackingType: 0=Appearance,1=Mount,2=Achievement,3=Decor
ContributionResult: 0=Success,1=MustBeNearNpc,2=IncorrectState,3=InvalidID,4=QuestDataMissing,5=FailedConditionCheck,6=UnableToCompleteTurnIn,7=InternalError
ContributionState: 0=None,1=Building,2=Active,3=UnderAttack,4=Destroyed
CovenantAbilityType: 0=Class,1=Signature,2=Soulbind
CraftingOrderCustomerCategoryType: 0=Primary,1=Secondary,2=Tertiary
CraftingOrderReagentSource: 0=Any,1=Customer,2=Crafter,3=None
CraftingOrderReagentsType: 0=All,1=Some,2=None
CraftingOrderResult: 0=Ok,1=Aborted,2=AlreadyClaimed,3=AlreadyCrafted,4=CannotBeOrdered,5=CannotCancel,6=CannotClaim,7=CannotClaimOwnOrder,8=CannotCraft,9=CannotCreate,10=CannotFulfill,11=CannotRecraft,12=CannotReject,13=CannotRelease,14=CrafterIsIgnored,15=DatabaseError,16=Expired,17=Locked,18=InvalidDuration,19=InvalidMinQuality,20=InvalidNotes,21=InvalidReagent,22=InvalidRealm,23=InvalidRecipe,24=InvalidRecraftItem,25=InvalidSort,26=InvalidTarget,27=InvalidType,28=MaxOrdersReached,29=MissingCraftingTable,30=MissingCurrency,31=MissingItem,32=MissingNpc,33=MissingOrder,34=MissingRecraftItem,35=NoAccountItems,36=NotClaimed,37=NotCrafted,38=NotInGuild,39=NotYetImplemented,40=OutOfPublicOrderCapacity,41=ServerIsNotAvailable,42=ThrottleViolation,43=TargetCannotCraft,44=TargetLocked,45=Timeout,46=TooManyCurrencies,47=TooManyItems,48=WrongVersion
CraftingOrderState: 0=None,1=Creating,2=Created,3=Claiming,4=Claimed,5=Rejecting,6=Rejected,7=Releasing,8=Crafting,9=Recrafting,10=Fulfilling,11=Fulfilled,12=Canceling,13=Canceled,14=Expiring,15=Expired
CraftingOrderType: 0=Public,1=Guild,2=Personal,3=Npc
CraftingReagentType: 0=Modifying,1=Basic,2=Finishing,3=Automatic
CurrencyFilterType: 0=None,1=DiscoveredOnly,2=DiscoveredAndAllAccountTransferable
CustomBindingType: 0=VoicePushToTalk
DamageMeterSourceDisplayType: 0=None,1=Ally,2=Enemy
DamageMeterType: 0=DamageDone,1=Dps,2=HealingDone,3=Hps,4=Absorbs,5=Interrupts,6=Dispels,7=DamageTaken,8=AvoidableDamageTaken,9=Deaths,10=EnemyDamageTaken
DiscordDisplayNameType: 0=Default,1=LastOnline,2=GlobalName
EditModeLayoutType: 0=Preset,1=Account,2=Character,3=Override
EditModeSystem: 0=ActionBar,1=CastBar,2=Minimap,3=UnitFrame,4=EncounterBar,5=ExtraAbilities,6=AuraFrame,7=TalkingHeadFrame,8=ChatFrame,9=VehicleLeaveButton,10=LootFrame,11=HudTooltip,12=ObjectiveTracker,13=MicroMenu,14=Bags,15=StatusTrackingBar,16=DurabilityFrame,17=TimerBars,18=VehicleSeatIndicator,19=ArchaeologyBar,20=CooldownViewer,21=PersonalResourceDisplay,22=EncounterEvents,23=DamageMeter,24=RaidWarning,25=TotemActionBar,26=MainActionBarEndCap,27=GroupFinder,28=LossOfControl,29=SwingTimer,30=GamepadMainActionBar
EncounterEventIconmask: 1=DeadlyEffect,2=EnrageEffect,4=BleedEffect,8=MagicEffect,16=DiseaseEffect,32=CurseEffect,64=PoisonEffect,128=TankRole,256=HealerRole,512=DpsRole
EncounterEventSeverity: 0=Low,1=Medium,2=High
EncounterLootDropRollState: 0=NeedMainSpec,1=NeedOffSpec,2=Transmog,3=Greed,4=NoRoll,5=Pass
EncounterTimelineEventSource: 0=Encounter,1=Script,2=EditMode
EncounterTimelineViewType: 0=None,1=Timeline,2=Bars
EndOfMatchType: 0=None,1=Plunderstorm
EventRealmQueues: 0=None,1=PlunderstormSolo,2=PlunderstormDuo,4=PlunderstormTrio,8=PlunderstormTraining
EventToastDisplayType: 0=NormalSingleLine,1=NormalBlockText,2=NormalTitleAndSubTitle,3=NormalTextWithIcon,4=LargeTextWithIcon,5=NormalTextWithIconAndRarity,6=Scenario,7=ChallengeMode,8=ScenarioClickExpand,9=WeeklyRewardUnlock,10=WeeklyRewardUpgrade,11=FlightpointDiscovered,12=CapstoneUnlocked,13=SingleLineWithIcon,14=Scoreboard,15=HouseUpgradeAvailable
EventToastEventType: 0=LevelUp,1=LevelUpSpell,2=LevelUpDungeon,3=LevelUpRaid,4=LevelUpPvP,5=PetBattleNewAbility,6=PetBattleFinalRound,7=PetBattleCapture,8=BattlePetLevelChanged,9=BattlePetLevelUpAbility,10=QuestBossEmote,11=MythicPlusWeeklyRecord,12=QuestTurnedIn,13=WorldStateChange,14=Scenario,15=LevelUpOther,16=PlayerAuraAdded,17=PlayerAuraRemoved,18=SpellScript,19=CriteriaUpdated,20=PvPTierUpdate,21=SpellLearned,22=TreasureItem,23=WeeklyRewardUnlock,24=WeeklyRewardUpgrade,25=FlightpointDiscovered,26=HouseUpgradeAvailable,27=RenownFactionLeveledUp
FlightPathFaction: 0=Neutral,1=Horde,2=Alliance
FlightPathState: 0=Current,1=Reachable,2=Unreachable
ForeverExperiencePreset: 0=Classic,1=Enhanced
GamePadPowerLevel: 0=Critical,1=Low,2=Medium,3=High,4=Wired,5=Unknown
GamepadPossessBarOverride: 1=SpecialPageTopBar,2=Page1LeftBar,3=Page1RightBar,4=Page1BottomBar,5=Page2TopBar,6=Page2LeftBar,7=Page2RightBar,8=Page2BottomBar,9=Page3TopBar,10=Page3LeftBar,11=Page3RightBar,12=Page3BottomBar
GamepadStanceBarOverride: 1=None,2=Page1LeftBar,3=Page1RightBar,4=Page1BottomBar,5=Page2TopBar,6=Page2LeftBar,7=Page2RightBar,8=Page2BottomBar,9=Page3TopBar,10=Page3LeftBar,11=Page3RightBar,12=Page3BottomBar
GossipOptionRewardType: 0=Item,1=Currency
GossipOptionStatus: 0=Available,1=Unavailable,2=Locked,3=AlreadyComplete
GroupBuffItemFlags: 1=HideByDefault
GuildErrorType: 0=Success,1=UnknownError,2=AlreadyInGuild,3=TargetAlreadyInGuild,4=InvitedToGuild,5=TargetInvitedToGuild,6=NameInvalid,7=NameAlreadyExists,8=NoPermisson,9=NotInGuild,10=TargetNotInGuild,11=PlayerNotFound,12=WrongFaction,13=TargetTooHigh,14=TargetTooLow,15=TooManyRanks,16=TooFewRanks,17=RanksLocked,18=RankInUse,19=Ignored,20=Busy,21=TargetLevelTooLow,22=TargetLevelTooHigh,23=TooManyMembers,24=InvalidBankTab,25=WithdrawLimit,26=NotEnoughMoney,27=TeamNotFound,28=BankTabFull,29=BadItem,30=TeamsLocked,31=TooMuchMoney,32=WrongBankTab,33=TooManyCreate,34=RankRequiresAuthenticator,35=BankTabLocked,36=TrialAccount,37=VeteranAccount,38=UndeletableDueToLevel,39=LockedForMove,40=GuildRepTooLow,41=CantInviteSelf,42=HasRestriction,43=BankNotFound,44=NewLeaderWrongFaction,45=GuildBankNotAvailable,46=NewLeaderWrongRealm,47=DeleteNoAppropriateLeader,48=RealmMismatch,49=InCooldown,50=ReservationExpired,51=HousingEvictError,52=Throttled,53=BankSelfFound,54=InviteBadSuperDistrict
HouseEditorMode: 0=None,1=BasicDecor,2=ExpertDecor,3=Layout,4=Customize,5=Cleanup,6=ExteriorCustomization
HouseFinderSuggestionReason: 0=None,1=Owner,2=CharterInvite,4=Guild,8=BNetFriends,16=PartySync,32=Random,64=HomeOwner,128=Relinquished
HouseLevelRewardType: 0=Value,1=Object
HouseLevelRewardValueType: 0=ExteriorDecor,1=InteriorDecor,2=Rooms,3=Fixtures
HouseOwnerError: 0=None,1=Faction,2=Guild,3=GenericPermission
HousingBasicModeTargetType: 0=None,1=Decor,2=House
HousingBlueprintContentType: 0=None,1=HouseType,2=Room,3=Decor,4=Dye,5=Fixture,6=Other
HousingBlueprintType: 0=None,1=House,2=Room,3=Interior,4=Exterior
HousingBlueprintUnmetRequirementFlags: 1=InsufficientBudget,2=MissingRoom,4=MissingFixture,8=MissingDecor,16=MissingDye,32=MismatchedExteriorFaction,64=HouseTypeLocked,128=HouseSizeLocked
HousingBudgetType: 0=RoomPlacement,1=DecorPlacement,2=PetDecor
HousingCatalogEntrySize: 0=None,65=Tiny,66=Small,67=Medium,68=Large,69=Huge
HousingCatalogEntryType: 0=Invalid,1=Decor,2=Room
HousingCleanupModeTargetType: 0=None,1=Decor,2=HouseExterior
HousingCustomizeModeTargetType: 0=None,1=Decor,2=RoomComponent,3=ExteriorHouse
HousingDecorPlacementRestriction: 1=TooFarAway,2=OutsideRoomBounds,4=OutsidePlotBounds,8=ChildOutsideBounds,16=InvalidTarget,32=InvalidCollision,64=InvalidLightOverlap
HousingExpertModeTargetType: 0=None,1=Decor,2=House
HousingFixtureType: 0=None,9=Base,10=Roof,11=Door,12=Window,13=RoofDetail,14=RoofWindow,15=Tower,16=Chimney
HousingItemToastType: 0=Room,1=Fixture,2=Customization,3=Decor,4=HouseType
HousingPlotOwnerType: 0=None,1=Stranger,2=Friend,3=Self
HousingPrecisionSubmode: 0=Translate,1=Rotate,2=Scale
HousingResult: 0=Success,1=AccountBanned,2=ActionLockedByCombat,3=BlueprintCodeInvalid,4=BlueprintDyeFailed,5=BlueprintGenericExportError,6=BlueprintGenericImportError,7=BlueprintLocationInvalid,8=BlueprintNameInvalid,9=BlueprintNotFound,10=BlueprintRequirementsUnmet,11=BlueprintRoomPlacementRequired,12=BlueprintTypeInvalid,13=BlueprintTypeLocationInvalid,14=BlueprintStorageLimit,15=BlueprintVersionInvalid,16=BoundsFailureChildren,17=BoundsFailurePlot,18=BoundsFailureRoom,19=BoundToStartingArea,20=CannotAfford,21=CharterComplete,22=CollisionInvalid,23=DbError,24=DecorCannotBeRedeemed,25=DecorItemNotDestroyable,26=DecorNotFound,27=DecorNotFoundInStorage,28=DuplicateCharterSignature,29=FilterRejected,30=FixtureCantDeleteDoor,31=FixtureHookEmpty,32=FixtureHookOccupied,33=FixtureHouseTypeMismatch,34=FixtureNotFound,35=FixtureSizeMismatch,36=FixtureTypeMismatch,37=GenericFailure,38=GuildMoreAccountsNeeded,39=GuildMoreActivePlayersNeeded,40=GuildNotLoaded,41=HouseEditLockFailed,42=HouseExteriorAlreadyThatSize,43=HouseExteriorAlreadyThatType,44=HouseExteriorRootNotFound,45=HouseExteriorTypeNeighborhoodMismatch,46=HouseExteriorTypeNotFound,47=HouseExteriorTypeSizeMismatch,48=HouseExteriorSizeNotAvailable,49=HookNotChildOfFixture,50=HouseNotFound,51=IncorrectFaction,52=InvalidDecorItem,53=InvalidDistance,54=InvalidExteriorDocument,55=InvalidGuild,56=InvalidHouse,57=InvalidInstance,58=InvalidInteraction,59=InvalidInteriorDocument,60=InvalidLightOverlap,61=InvalidMap,62=InvalidNeighborhoodName,63=InvalidRoomLayout,64=InsufficientRoomBudget,65=LockedByOtherPlayer,66=LockOperationFailed,67=MaxPlacedDecorReached,68=MaxPetDecorReached,69=MaxPreviewDecorReached,70=MaxStorageDecorReached,71=MessageTooLong,72=MissingCoreFixture,73=MissingDye,74=MissingExpansionAccess,75=MissingFactionMap,76=MissingPrivateNeighborhoodInvite,77=MoreHouseSlotsNeeded,78=MoreSignaturesNeeded,79=NeighborhoodNotFound,80=NoNeighborhoodOwnershipRequests,81=NotInDecorEditMode,82=NotInFixtureEditMode,83=NotInLayoutEditMode,84=NotInsideHouse,85=NotOnOwnedPlot,86=OperationAborted,87=OwnerNotInGuild,88=PermissionDenied,89=PlacementTargetInvalid,90=PlayerNotFound,91=PlayerNotInInstance,92=PlotNotFound,93=PlotNotVacant,94=PlotReservationCooldown,95=PlotReserved,96=RoomNotFound,97=RoomPlacementOutOfBounds,98=RoomUpdateFailed,99=RpcFailure,100=ServiceNotAvailable,101=StaticDataNotFound,102=TimeoutLimit,103=TimerunningNotAllowed,104=TokenRequired,105=TooManyRequests,106=TransactionFailure,107=UncollectedExteriorFixture,108=UncollectedHouseType,109=UncollectedRoom,110=UncollectedRoomMaterial,111=UncollectedRoomTheme,112=UnlockOperationFailed
IconAndTextShiftTextType: 0=None,1=ShiftText
IconAndTextWidgetState: 0=Hidden,1=Shown,2=ShownWithDynamicIconFlashing,3=ShownWithDynamicIconNotFlashing
IconState: 0=Hidden,1=ShowState1,2=ShowState2
InputDeviceInterfaceType: 0=Mkb,1=Gamepad
InventoryType: 0=IndexNonEquipType,1=IndexHeadType,2=IndexNeckType,3=IndexShoulderType,4=IndexBodyType,5=IndexChestType,6=IndexWaistType,7=IndexLegsType,8=IndexFeetType,9=IndexWristType,10=IndexHandType,11=IndexFingerType,12=IndexTrinketType,13=IndexWeaponType,14=IndexShieldType,15=IndexRangedType,16=IndexCloakType,17=Index2HweaponType,18=IndexBagType,19=IndexTabardType,20=IndexRobeType,21=IndexWeaponmainhandType,22=IndexWeaponoffhandType,23=IndexHoldableType,24=IndexAmmoType,25=IndexThrownType,26=IndexRangedrightType,27=IndexQuiverType,28=IndexRelicType,29=IndexProfessionToolType,30=IndexProfessionGearType,31=IndexEquipablespellOffensiveType,32=IndexEquipablespellUtilityType,33=IndexEquipablespellDefensiveType,34=IndexEquipablespellWeaponType
ItemDisplayTextDisplayStyle: 0=WorldQuestReward,1=ItemNameAndInfoText,2=ItemNameOnlyCentered,3=PlayerChoiceReward
ItemEnchantType: 0=None,1=Permanent,2=Temporary,3=Imbue
ItemQuality: 0=Poor,1=Common,2=Uncommon,3=Rare,4=Epic,5=Legendary,6=Artifact,7=Heirloom,8=WoWToken
ItemSlotFilterType: 0=Head,1=Neck,2=Shoulder,3=Cloak,4=Chest,5=Wrist,6=Hand,7=Waist,8=Legs,9=Feet,10=MainHand,11=OffHand,12=Finger,13=Trinket,14=Other,15=NoFilter
ItemSocketInfoUIType: 0=Default
JailersTowerType: 0=TwistingCorridors,1=SkoldusHalls,2=FractureChambers,3=Soulforges,4=Coldheart,5=Mortregar,6=UpperReaches,7=ArkobanHall,8=TormentChamberJaina,9=TormentChamberThrall,10=TormentChamberAnduin,11=AdamantVaults,12=ForgottenCatacombs,13=Ossuary,14=BossRush
LFGEntryGeneralPlaystyle: 0=None,1=Learning,2=FunRelaxed,3=FunSerious,4=Expert
LFGEntryPlaystyle: 0=None,1=Standard,2=Casual,3=Hardcore
LFGEntryVoiceMode: 0=None,1=Legacy,2=Discord,3=Custom
LFGListDisplayType: 0=RoleCount,1=RoleEnumerate,2=ClassEnumerate,3=HideAll,4=PlayerCount,5=Comment
LeavePartyConfirmReason: 0=QuestSync,1=RestrictedChallengeMode
LootMethod: 0=Freeforall,1=Roundrobin,2=Masterlooter,3=Group,4=Needbeforegreed,5=Personal
LootMethodStyles: 0=Mainline,1=Vanilla
MapCanvasPosition: 0=None,1=BottomLeft,2=BottomRight,3=TopLeft,4=TopRight
MapOverlayDisplayLocation: 0=Default,1=BottomLeft,2=TopLeft,3=BottomRight,4=TopRight,5=Hidden
MatchDetailType: 0=Placement,1=Kills,2=PlunderAcquired
MinimapTrackingFilter: 0=Unfiltered,1=Auctioneer,2=Banker,4=Battlemaster,8=TaxiNode,16=VenderFood,32=Innkeeper,64=Mailbox,128=TrainerProfession,256=VendorReagent,512=Repair,1024=TrivialQuests,2048=Stablemaster,4096=Transmogrifier,8192=POI,16384=Target,32768=Focus,65536=QuestPOIs,131072=Digsites,262144=Barber,524288=ItemUpgrade,1048576=VendorPoison,2097152=AccountCompletedQuests,4194304=AccountBanker,8388608=TrainerClass,16777216=VendorAmmo
ModelSceneSetting: 1=AlignLightToOrbitDelta
ModelSceneType: 0=MountJournal,1=PetJournalCard,2=ShopCard,3=EncounterJournal,4=PetJournalLoadout,5=ArtifactTier2,6=ArtifactTier2ForgingScene,7=ArtifactTier2SlamEffect,8=CommentatorVictoryFanfare,9=ArtifactRelicTalentEffect,10=PvPWarModeOrb,11=PvPWarModeFire,12=PartyPose,13=AzeriteItemLevelUpToast,14=AzeritePowers,15=AzeriteRewardGlow,16=HeartOfAzeroth,17=WorldMapThreat,18=Soulbinds,19=JailersTowerAnimaGlow
NavigationState: 0=Invalid,1=Occluded,2=InRange,3=Disabled
NeighborhoodInviteResult: 0=Success,1=DbError,2=RpcFailure,3=GenericFailure,4=Permission,5=Faction,6=PendingInvitation,7=InviteLimit,8=NotEnoughPlots,9=NotFound,10=TooManyRequests,11=AlreadyInNeighborhood
PartyPoseFlags: 1=HideLeaveInstanceButton
PhaseReason: 0=Phasing,1=Sharding,2=WarMode,3=ChromieTime,4=TimerunningHwt,5=RuleSet
PhotoSharingUploadStatus: 0=Disabled,1=Failed,2=Success,3=Locked,4=ListPagesApiCallFailed,5=ListPagesBadRequest,6=ListPagesUnauthorized,7=ListPagesForbidden,8=ListPagesNotFound,9=ListPagesTooManyRequests,10=ListPagesGenericFailure,11=ListPagesEmptyBoardID,12=ListPagesInvalidBookmark,13=CreatePageApiCallFailed,14=CreatePageBadRequest,15=CreatePageUnauthorized,16=CreatePageForbidden,17=CreatePageNotFound,18=CreatePageTooManyRequests,19=CreatePageGenericFailure,20=CreatePageNoBoardIDFound,21=CreatePostApiCallFailed,22=CreatePostBadRequest,23=CreatePostUnauthorized,24=CreatePostForbidden,25=CreatePostNotFound,26=CreatePostTooManyRequests,27=CreatePostGenericFailure,28=CreatePostNoIDFound,29=CreatePostThrottled
PingSubjectType: 0=Attack,1=Warning,2=Assist,3=OnMyWay,4=AlertThreat,5=AlertNotThreat,6=ActionReady,7=ActionOnCooldown,8=ActionUnavailable,9=ActionNotReady
PlayerChoiceLayout: 0=Default,1=Grid,2=List,3=Columns
PlayerChoiceRarity: 0=Common,1=Uncommon,2=Rare,3=Epic
PlayerInteractionType: 0=None,1=TradePartner,2=Item,3=Gossip,4=QuestGiver,5=Merchant,6=TaxiNode,7=Trainer,8=Banker,9=AlliedRaceDetailsGiver,10=GuildBanker,11=Registrar,12=Vendor,13=PetitionVendor,14=GuildTabardVendor,15=TalentMaster,16=SpecializationMaster,17=MailInfo,18=SpiritHealer,19=AreaSpiritHealer,20=Binder,21=Auctioneer,22=StableMaster,23=BattleMaster,24=Transmogrifier,25=LFGDungeon,26=VoidStorageBanker,27=BlackMarketAuctioneer,28=AdventureMap,29=WorldMap,30=GarrArchitect,31=GarrTradeskill,32=GarrMission,33=ShipmentCrafter,34=GarrRecruitment,35=GarrTalent,36=Trophy,37=PlayerChoice,38=ArtifactForge,39=ObliterumForge,40=ScrappingMachine,41=ContributionCollector,42=AzeriteRespec,43=IslandQueue,44=ItemInteraction,45=ChromieTime,46=CovenantPreview,47=AnimaDiversion,48=LegendaryCrafting,49=WeeklyRewards,50=Soulbind,51=CovenantSanctum,52=NewPlayerGuide,53=ItemUpgrade,54=AdventureJournal,55=Renown,56=AzeriteForge,57=PerksProgramVendor,58=ProfessionsCraftingOrder,59=Professions,60=ProfessionsCustomerOrder,61=TraitSystem,62=BarbersChoice,63=JailersTowerBuffs,64=MajorFactionRenown,65=PersonalTabardVendor,66=ForgeMaster,67=CharacterBanker,68=AccountBanker,69=ProfessionRespec,70=CornerstoneInteraction,71=RenameNeighborhood,72=HousingBulletinBoard,73=HousingPedestal,74=CreateGuildNeighborhood,75=NeighborhoodCharter,76=GuildRename,77=OpenNeighborhoodCharterConfirmation,78=OpenHouseFinder,79=TieredEntrance,80=PetUntrainer,81=RewardsShop
PlayerSwingType: 0=MainHand,1=OffHand,2=Ranged
PlunderstormQueueState: 0=None,1=Queued,2=Proposed,3=Suspended
PowerType: 0=Mana,1=Rage,2=Focus,3=Energy,4=ComboPoints,5=Runes,6=RunicPower,7=SoulShards,8=LunarPower,9=HolyPower,10=Alternate,11=Maelstrom,12=Chi,13=Insanity,14=BurningEmbers,15=DemonicFury,16=ArcaneCharges,17=Fury,18=Pain,19=Essence,20=RuneBlood,21=RuneFrost,22=RuneUnholy,23=AlternateQuest,24=AlternateEncounter,25=AlternateMount,26=Balance,27=Happiness,28=ShadowOrbs,29=RuneChromatic
PremadeGroupFinderStyle: 0=Disabled,1=Mainline,2=Vanilla
PreyHuntProgressState: 0=Cold,1=Warm,2=Hot,3=Final
Profession: 0=FirstAid,1=Blacksmithing,2=Leatherworking,3=Alchemy,4=Herbalism,5=Cooking,6=Mining,7=Tailoring,8=Engineering,9=Enchanting,10=Fishing,11=Skinning,12=Jewelcrafting,13=Inscription,14=Archaeology
PvPFaction: 0=Horde,1=Alliance
PvPMatchState: 0=Inactive,1=Waiting,2=StartUp,3=Engaged,4=PostRound,5=Complete
PvPMatchmakingType: 0=Battleground,1=Arena
PvPRanks: 0=RankNone,1=RankPariah,2=RankOutlaw,3=RankExiled,4=RankDishonored,5=Rank_1,6=Rank_2,7=Rank_3,8=Rank_4,9=Rank_5,10=Rank_6,11=Rank_7,12=Rank_8,13=Rank_9,14=Rank_10,15=Rank_11,16=Rank_12,17=Rank_13,18=Rank_14
PvPUnitClassification: 0=FlagCarrierHorde,1=FlagCarrierAlliance,2=FlagCarrierNeutral,3=CartRunnerHorde,4=CartRunnerAlliance,5=AssassinHorde,6=AssassinAlliance,7=OrbCarrierBlue,8=OrbCarrierGreen,9=OrbCarrierOrange,10=OrbCarrierPurple
QuestClassification: 0=Important,1=Legendary,2=Campaign,3=Calling,4=Meta,5=Recurring,6=Questline,7=Normal,8=BonusObjective,9=Threat,10=WorldQuest
QuestCompleteSpellType: 0=LegacyBehavior,1=Follower,2=Tradeskill,3=Ability,4=Aura,5=Spell,6=Unlock,7=Companion,8=QuestlineUnlock,9=QuestlineReward,10=QuestlineUnlockPart,11=PossibleReward
QuestFrequency: 0=Default,1=Daily,2=Weekly,3=ResetByScheduler
QuestLineFloorLocation: 0=Above,1=Below,2=Same
QuestRewardContextFlags: 0=None,1=FirstCompletionBonus,2=RepeatCompletionBonus
QuestSessionCommand: 0=None,1=Start,2=Stop,3=SessionActiveNoCommand
QuestSessionResult: 0=Ok,1=NotInParty,2=InvalidOwner,3=AlreadyActive,4=NotActive,5=InRaid,6=OwnerRefused,7=Timeout,8=Disabled,9=Started,10=Stopped,11=Joined,12=Left,13=OwnerLeft,14=ReadyCheckFailed,15=PartyDestroyed,16=MemberTimeout,17=AlreadyMember,18=NotOwner,19=AlreadyOwner,20=AlreadyJoined,21=NotMember,22=Busy,23=JoinRejected,24=Logout,25=Empty,26=QuestNotCompleted,27=Resync,28=Restricted,29=InPetBattle,30=InvalidPublicParty,31=Unknown,32=InCombat,33=MemberInCombat,34=RestrictedCrossFaction
QuestTagType: 0=Tag,1=Profession,2=Normal,3=PvP,4=PetBattle,5=Bounty,6=Dungeon,7=Invasion,8=Raid,9=Contribution,10=RatedReward,11=InvasionWrapper,12=FactionAssault,13=Islands,14=Threat,15=CovenantCalling,16=DragonRiderRacing,17=Capstone,18=WorldBoss,19=Prey
QuestWatchType: 0=Automatic,1=Manual
RafRecruitActivityState: 0=Incomplete,1=Complete,2=RewardClaimed
RafRecruitSubStatus: 0=Trial,1=Active,2=Inactive
RafRewardType: 0=Pet,1=Mount,2=Appearance,3=Title,4=GameTime,5=AppearanceSet,6=Illusion,7=Invalid
RcoCloseReason: 0=Fulfill,1=Expire,2=Cancel,3=Reject,4=GmCancel,5=CrafterFulfill,6=Invalid
RecipeRequirementType: 0=SpellFocus,1=Totem,2=Area
RecruitAFriendRewardsVersion: 0=InvalidVersion,1=UnusedVersionOne,2=VersionTwo,3=VersionThree
RelativeContentDifficulty: 0=Trivial,1=Easy,2=Fair,3=Difficult,4=Impossible
ReportType: 0=Chat,1=InWorld,2=ClubFinderPosting,3=ClubFinderApplicant,4=GroupFinderPosting,5=GroupFinderApplicant,6=ClubMember,7=GroupMember,8=Friend,9=Pet,10=BattlePet,11=Calendar,12=Mail,13=PvP,14=PvPScoreboard,15=PvPGroupMember,16=CraftingOrder,17=RecentAlly,18=HousingDecor,19=Neighborhood,20=NeighborhoodRoster,21=HousingBlueprint
ReputationSortType: 0=None,1=Account,2=Character
RestrictPingsTo: 0=None,1=Lead,2=Assist,3=TankHealer
ScreenLocationType: 0=Center,1=Left,2=Right,3=Top,4=Bottom,5=TopLeft,6=TopRight,7=LeftOutside,8=RightOutside,9=LeftRight,10=TopBottom,11=LeftRightOutside
SecrecyLevel: 0=NeverSecret,1=AlwaysSecret,2=ContextuallySecret
SelfResurrectOptionType: 0=Spell,1=Item
SendReportResult: 0=Success,1=GeneralError,2=TooManyReports,3=RequiresChatLine,4=RequiresChatLineOrVoice,5=RequiresScreenshot
SimpleOrderStatus: 0=Invalid,1=Creating,2=InProgress,3=Success,4=Failed
SoulbindConduitType: 0=Finesse,1=Potency,2=Endurance,3=Flex
SpecializationSystem: 0=TalentTab,1=ChrSpecialization
SpellBookItemType: 0=None,1=Spell,2=FutureSpell,3=PetAction,4=Flyout
SpellBookSpellBank: 0=Player,1=Pet
SpellDiminishCategory: 0=Root,1=Taunt,2=Stun,3=AoEKnockback,4=Incapacitate,5=Disorient,6=Silence,7=Disarm
SpellDisplayBorderColor: 0=None,1=Black,2=White,3=Red,4=Yellow,5=Orange,6=Purple,7=Green,8=Blue
SpellDisplayIconDisplayType: 0=Buff,1=Debuff,2=Circular,3=NoBorder
SpellDisplayTextShownStateType: 0=Shown,1=Hidden
SpellDisplayTint: 0=None,1=Red
SplashScreenType: 0=WhatsNew,1=SeasonRollOver
StartTimerType: 0=PvPBeginTimer,1=ChallengeModeCountdown,2=PlayerCountdown,3=PlunderstormCountdown
StatusBarColorTintValue: 0=None,1=Black,2=White,3=Red,4=Yellow,5=Orange,6=Purple,7=Green,8=Blue
StatusBarOverrideBarTextShownType: 0=Never,1=Always,2=OnlyOnMouseover,3=OnlyNotOnMouseover
StatusBarValueTextType: 0=Hidden,1=Percentage,2=Value,3=Time,4=TimeShowOneLevelOnly,5=ValueOverMax,6=ValueOverMaxNormalized
SubscriptionInterstitialType: 0=Standard,1=LeftNpeArea,2=MaxLevel,3=SubscriptionPeriod
SuperTrackingMapPinType: 0=AreaPOI,1=QuestOffer,2=TaxiNode,3=DigSite,4=HousingPlot
SuperTrackingType: 0=Quest,1=UserWaypoint,2=Corpse,3=Scenario,4=Content,5=PartyMember,6=MapPin,7=Vignette
TieredEntranceRewardType: 0=Item,1=Currency
TieredEntranceType: 0=Invalid,1=Delve,2=Sites,3=WorldTier,4=Lairs,5=Placeholder_5,6=Placeholder_6
TradeskillRecipeType: 1=Item,2=Salvage,3=Enchant,4=Gathering
TradeskillRelativeDifficulty: 0=Optimal,1=Medium,2=Easy,3=Trivial
TradeskillSlotDataType: 1=Reagent,2=ModifiedReagent,3=Currency
TrainerType: 0=General,1=TalentsObsolete,2=Tradeskills,3=Pet
TraitConfigType: 0=Invalid,1=Combat,2=Profession,3=Generic,4=CamelotCombat
TraitDefinitionSubType: 0=DragonflightRed,1=DragonflightBlue,2=DragonflightGreen,3=DragonflightBronze,4=DragonflightBlack
TraitNodeEntryType: 0=SpendHex,1=SpendSquare,2=SpendCircle,3=SpendSmallCircle,4=DeprecatedSelect,5=DragAndDrop,6=SpendDiamond,7=ProfPath,8=ProfPerk,9=ProfPathUnlock,10=RedButton,11=ArmorSet,12=SpendInfinite,13=SpendCapstoneCircle,14=SpendCapstoneSquare
TraitNodeType: 0=Single,1=Tiered,2=Selection,3=SubTreeSelection
TransformManipulatorEvent: 0=Start,1=Change,2=Complete,3=Cancel,4=Hover,5=MouseDown,6=MouseUp
TransmogCollectionType: 0=None,1=Head,2=Shoulder,3=Back,4=Chest,5=Shirt,6=Tabard,7=Wrist,8=Hands,9=Waist,10=Legs,11=Feet,12=Wand,13=OneHAxe,14=OneHSword,15=OneHMace,16=Dagger,17=Fist,18=Shield,19=Holdable,20=TwoHAxe,21=TwoHSword,22=TwoHMace,23=Staff,24=Polearm,25=Bow,26=Gun,27=Crossbow,28=Warglaives,29=Paired
TransmogOutfitDisplayType: 0=Unassigned,1=Assigned,2=Equipped,3=Hidden,4=Disabled
TransmogOutfitSlot: 0=Head,1=ShoulderRight,2=ShoulderLeft,3=Back,4=Chest,5=Tabard,6=Body,7=Wrist,8=Hand,9=Waist,10=Legs,11=Feet,12=WeaponMainHand,13=WeaponOffHand,14=WeaponRanged
TransmogOutfitSlotError: 0=Ok,1=NoItem,2=NotSoulbound,3=Legendary,4=InvalidItemType,5=InvalidDestination,6=Mismatch,7=SameItem,8=InvalidSource,9=InvalidSourceQuality,10=CannotUseItem,11=InvalidSlotForRace,12=NoIllusion,13=InvalidSlotForForm,14=IncompatibleWithMainHand
TransmogOutfitSlotOption: 0=None,1=OneHandedWeapon,2=TwoHandedWeapon,3=RangedWeapon,4=OffHand,5=Shield,6=DeprecatedReuseMe,7=FuryTwoHandedWeapon,8=ArtifactSpecOne,9=ArtifactSpecTwo,10=ArtifactSpecThree,11=ArtifactSpecFour,12=ArmorCloth,13=ArmorLeather,14=ArmorMail,15=ArmorPlate
TransmogOutfitSlotOptionSheatheCategory: 0=Default,1=Back,2=Side,3=Hide
TransmogOutfitSlotPosition: 0=Left,1=Right,2=Bottom
TransmogOutfitSlotWarning: 0=Ok,1=InvalidEquippedDestinationItem,2=WrongWeaponCategoryEquipped,3=WrongArmorTypeEquipped,4=EquippedItemLowLevel,5=PendingWeaponChanges,6=WeaponDoesNotSupportIllusions,7=NothingEquipped
TransmogSearchType: 1=Items,2=BaseSets,3=UsableSets
TransmogType: 0=Appearance,1=Illusion
TransmogUseErrorType: 0=None,1=PlayerCondition,2=Skill,3=Ability,4=Reputation,5=Holiday,6=HotRecheckFailed,7=Class,8=Race,9=Faction,10=ItemProficiency
TugOfWarMarkerArrowShownState: 0=Never,1=Always,2=FlashOnMove
TugOfWarStyleValue: 0=DefaultYellow,1=ArchaeologyBrown
TurnStrafeStyle: 0=Modern,1=Legacy,2=Custom
UIActionType: 0=DefaultAction,1=UpdateMapSystem
UICursorType: 0=Default,1=Item,2=Money,3=Spell,4=PetAction,5=Merchant,6=ActionBar,7=Macro,8=Ammo,9=Pet,10=GuildBank,11=GuildBankMoney,12=EquipmentSet,13=Currency,14=Flyout,15=VoidItem,16=BattlePet,17=Mount,18=Toy,19=ConduitCollectionItem,20=PerksProgramVendorItem,21=Outfit
UIFrameType: 0=JailersTowerBuffs,1=InterruptTutorial
UIItemInteractionFlags: 1=DisplayWithInset,2=ConfirmationHasDelay,4=ConversionMode,8=ClickShowsFlyout,16=AddCurrency,32=UsesCharges
UIItemInteractionType: 0=None,1=CastSpell,2=CleanseCorruption,3=RunecarverScrapping,4=ItemConversion
UIMapFlag: 1=NoHighlight,2=ShowOverlays,4=ShowTaxiNodes,8=GarrisonMap,16=FallbackToParentMap,32=NoHighlightTexture,64=ShowTaskObjectives,128=NoWorldPositions,256=HideArchaeologyDigs,512=DoNotTranslateBranches,1024=HideIcons,2048=HideVignettes,4096=ForceAllOverlayExplored,8192=FlightMapShowZoomOut,16384=FlightMapAutoZoom,32768=ForceOnNavbar,65536=AlwaysAllowUserWaypoints,131072=AlwaysAllowTaxiPathing,262144=ForceAllowMapLinks,524288=DoNotShowOnNavbar,1048576=IsCityMap,2097152=IgnoreInTranslationsToParent
UIMapType: 0=Cosmic,1=World,2=Continent,3=Zone,4=Dungeon,5=Micro,6=Orphan
UIWidgetBlendModeType: 0=Opaque,1=Additive
UIWidgetButtonEnabledState: 0=Disabled,1=Enabled
UIWidgetButtonIconType: 0=Exit,1=Speak,2=Undo,3=Checkmark,4=RedX
UIWidgetFontType: 0=Normal,1=Shadow,2=Outline
UIWidgetHorizontalDirection: 0=LeftToRight,1=RightToLeft
UIWidgetLayoutDirection: 0=Default,1=Vertical,2=Horizontal,3=Overlap,4=HorizontalForceNewRow
UIWidgetModelSceneLayer: 0=None,1=Front,2=Back
UIWidgetMotionType: 0=Instant,1=Smooth
UIWidgetOverrideState: 0=Inactive,1=Active
UIWidgetScale: 0=OneHundred,1=Ninty,2=Eighty,3=Seventy,4=Sixty,5=Fifty,6=OneHundredTen,7=OneHundredTwenty,8=OneHundredThirty,9=OneHundredForty,10=OneHundredFifty,11=OneHundredSixty,12=OneHundredSeventy,13=OneHundredEighty,14=OneHundredNinety,15=TwoHundred
UIWidgetSetLayoutDirection: 0=Vertical,1=Horizontal,2=Overlap
UIWidgetSpellButtonCooldownType: 0=HideCooldown,1=ShowCooldown,2=ShowCooldownAndDisableOnCooldown
UIWidgetTextFormatType: 0=None,1=TimeOneLevel,2=TimeTwoLevel,3=LeadingZeroesWithSixDigits
UIWidgetTextSizeType: 0=Small12Pt,1=Medium16Pt,2=Large24Pt,3=Huge27Pt,4=Standard14Pt,5=Small10Pt,6=Small11Pt,7=Medium18Pt,8=Large20Pt
UIWidgetTextureAndTextSizeType: 0=Small,1=Medium,2=Large,3=Huge,4=Standard,5=Medium2
UIWidgetTooltipLocation: 0=Default,1=BottomLeft,2=Left,3=TopLeft,4=Top,5=TopRight,6=Right,7=BottomRight,8=Bottom
UIWidgetUpdateAnimType: 0=None,1=Flash,2=FlashAndAnimateNumber
UIWidgetVisualizationType: 0=IconAndText,1=CaptureBar,2=StatusBar,3=DoubleStatusBar,4=IconTextAndBackground,5=DoubleIconAndText,6=StackedResourceTracker,7=IconTextAndCurrencies,8=TextWithState,9=HorizontalCurrencies,10=BulletTextList,11=ScenarioHeaderCurrenciesAndBackground,12=TextureAndText,13=SpellDisplay,14=DoubleStateIconRow,15=TextureAndTextRow,16=ZoneControl,17=CaptureZone,18=TextureWithAnimation,19=DiscreteProgressSteps,20=ScenarioHeaderTimer,21=TextColumnRow,22=Spacer,23=UnitPowerBar,24=FillUpFrames,25=TextWithSubtext,26=MapPinAnimation,27=ItemDisplay,28=TugOfWar,29=ScenarioHeaderDelves,30=ButtonHeader,31=PreyHuntProgress
UnitSex: 0=Male,1=Female,2=None,3=Both,4=Neutral
UrlTextureResult: 1=Found,2=NotFound,3=Requested,4=NotAllowed
VisualAlertType: 1=MarchingAnts,2=MarchingAntsCyan,3=MarchingAntsRed,4=MarchingAntsGreen,5=MarchingAntsBlue,6=Flash,7=FlashCyan,8=FlashRed,9=FlashGreen,10=FlashBlue
VoiceChatStatusCode: 0=Success,1=OperationPending,2=TooManyRequests,3=LoginProhibited,4=ClientNotInitialized,5=ClientNotLoggedIn,6=ClientAlreadyLoggedIn,7=ChannelNameTooShort,8=ChannelNameTooLong,9=ChannelAlreadyExists,10=AlreadyInChannel,11=TargetNotFound,12=Failure,13=ServiceLost,14=UnableToLaunchProxy,15=ProxyConnectionTimeOut,16=ProxyConnectionUnableToConnect,17=ProxyConnectionUnexpectedDisconnect,18=Disabled,19=UnsupportedChatChannelType,20=InvalidCommunityStream,21=PlayerSilenced,22=PlayerVoiceChatParentalDisabled,23=InvalidInputDevice,24=InvalidOutputDevice,25=PlayerVoiceChatAgeVerificationRestricted
VoiceProviderID: 0=Legacy,1=Discord
VoiceTtsStatusCode: 0=Success,1=InvalidEngineType,2=EngineAllocationFailed,3=NotSupported,4=MaxCharactersExceeded,5=UtteranceBelowMinimumDuration,6=InputTextEnqueued,7=SdkNotInitialized,8=DestinationQueueFull,9=EnqueueNotNecessary,10=UtteranceNotFound,11=ManagerNotFound,12=InvalidArgument,13=InternalError
WeatherType: 0=Clear,1=Rain,2=Snow,3=Sandstorm,4=Miscellaneous
WidgetAnimationType: 0=None,1=Fade
WidgetEnabledState: 0=Disabled,1=Yellow,2=Red,3=White,4=Green,5=Artifact,6=Black,7=BrightBlue
WidgetGlowAnimType: 0=None,1=Pulse
WidgetIconSizeType: 0=Small,1=Medium,2=Large,3=Standard
WidgetIconSourceType: 0=Spell,1=Item
WidgetOpacityType: 0=OneHundred,1=Ninety,2=Eighty,3=Seventy,4=Sixty,5=Fifty,6=Forty,7=Thirty,8=Twenty,9=Ten,10=Zero
WidgetShowGlowState: 0=HideGlow,1=ShowGlow
WidgetShownState: 0=Hidden,1=Shown
WidgetTextHorizontalAlignmentType: 0=Left,1=Center,2=Right
WidgetUnitPowerBarFlashMomentType: 0=FlashWhenMax,1=FlashWhenMin,2=NeverFlash
WoWEntitlementType: 0=Item,1=Mount,2=Battlepet,3=Toy,4=Appearance,5=AppearanceSet,6=GameTime,7=Title,8=Illusion,9=Invalid
WorldCursorAnchorType: 0=None,1=Default,2=Cursor,3=Nameplate
WorldQuestQuality: 0=Common,1=Rare,2=Epic
WorldTierDifficulty: 1=Normal,2=Heroic,3=Mythic
ZoneControlActiveState: 0=Inactive,1=Active
ZoneControlDangerFlashType: 0=ShowOnGoodStates,1=ShowOnBadStates,2=ShowOnBoth,3=ShowOnNeither
ZoneControlFillType: 0=SingleFillClockwise,1=SingleFillCounterClockwise,2=DoubleFillClockwise,3=DoubleFillCounterClockwise
ZoneControlLeadingEdgeType: 0=NoLeadingEdge,1=UseLeadingEdge
ZoneControlMode: 0=BothStatesAreGood,1=State1IsGood,2=State2IsGood,3=NeitherStateIsGood
ZoneControlState: 0=State1,1=State2
## Field meanings
kind.field holds for that source only, field for all others.
ability: Name of the ability from the combat log.
abilityID: Number of the ability in the game.
achievement: Number of the achievement in the game.
achievement.criteria.completed: Whether this part is done.
achievement.criteria.name: What has to be done for the achievement.
achievement.criteria.quantity: How much of it is done.
achievement.criteria.required: How much is needed.
achievement.earned.points: Points the achievement gives.
achievement.list.category: Number of the achievement category.
achievement.list.completed: Whether the achievement is earned.
achievement.list.name: Name of the achievement.
achievement.summary.points: Your achievement points in total.
action: What happened or was triggered.
actionID: Number of the spell, item or macro on the bar slot.
actionKind: Whether the bar slot holds a spell, an item or a macro.
actionSeq: Journal row number of the craft start.
actionSlot: Number of the slot on the action bars (1 to 120).
active: Whether the combat log was running at that moment.
activity: Number of the activity in the group finder.
actor: Which of your characters it happened on.
addon: Version of OmniView in this session.
addonKB: Memory used by add-ons at that moment, in kilobytes.
afk: Whether you were flagged as away (AFK).
after: Value after the change.
again: Whether the achievement had already been earned on the account.
age: How old the price was, in days since the price add-on's last scan.
airSeconds: Time the game reported you as falling: jumps, falls and slow falls, without flying and swimming.
all: Whether recording as a whole was switched on.
ammo.item: Which ammunition lay in the ammunition slot.
amount: Size of the amount.
anchor: Reference to the last time sync, used to work out the exact moment.
appearance: Number of the appearance (transmog).
archive: Identifier of the archive that older data was moved to.
area: Zone the other player was in.
askedFor: What was asked about, such as the name of an add-on or a setting.
assumedReturnQuantity: Estimated number of pieces that come back unsold from the auction house.
atlas: Name of the symbol the game shows on the map.
attachment: Which attachment of the mail is meant.
attachments: How many attachments the mail had.
auction.seen.quantity: Pieces in the auction.
auctionID: Number of the auction in the auction house.
auctionValue: Value according to the auction house, minus the cut. Needs a price add-on.
available: How many pieces the merchant has in stock. -1 means unlimited.
average: Your average item level times 100, counting better pieces in your bags as well.
b: Yes or no from a game query.
bag: Number of the bag. 0 is the backpack.
bagPlace: Where the item is: bags, bank or account bank.
bags: How many bags were counted.
balance: How much money you had at that moment.
band: Rough time left on the auction as the step the game shows (short to very long).
bar: ID of the cast bar the game sends along.
baseAppearance: Number of the item's own look.
basis: Reference to the entry this one builds on, such as the request behind a result.
before: Value before the change.
bid: Size of the bid.
bind: Whether and when the item binds to you (the game's number).
bop: Whether the item binds when picked up.
boss: Name of the boss this fight was about. Empty for ordinary fights.
boss_fights.seconds: Duration of the boss fight.
boss_fights.size: How many players the boss fight is made for.
boss_fights.won: Whether the boss was defeated.
bosses: How many bosses the instance has.
bossesKilled: How many bosses you have already defeated in this instance.
bound: Whether the item is bound to you.
build: Version of the game.
buyout: Buyout price.
by: Who caused or interrupted something (ID).
calls: How often OmniView did this work.
capturedSlots: Number of recorded recipe slots for the completed craft.
cast: Identifier of this one cast. It ties start, success and interrupt together.
category: Number of the category the game files this under.
cause: What brought or took the money: loot, merchant, mail, quest, trainer, services such as resetting talents and so on. Unknown means that the game gave no receipt.
changed: Whether the value changed compared to before.
channel: How the message arrived, such as say, whisper, guild or a channel.
channelName: Full name of the chat channel, such as "2. Trade".
channelNumber: Number of the chat channel in your channel list.
character.actions.id: Number of the spell, item or macro.
character.actions.kind: What is on the slot: spell, item or macro.
character.bindings.command: What the key triggers.
character.bindings.key: The bound key.
character.collection.id: Number of the collected thing in the game.
character.collection.kind: Which collection: mounts, pets, toys or appearances.
character.itemlevels.equipped: Average item level times 100, from only the pieces you are wearing.
character.macros.name: Name of the macro.
character.macros.text: Commands of the macro.
character.stats.stat: Name of the character stat.
character.stats.value: Value of the character stat.
character.talents.key: Place in the talent tree.
character.talents.name: Name of the talent.
character.talents.rank: Points spent in this talent.
chat.message.flags: Marker of the sender, such as AFK or game master.
chat.message.target: Who the message went to.
chatName: Readable name of the channel or kind of message.
class: The player's class.
className: Item group as a word, as the game calls it.
classification: Rank of the enemy: normal, elite, rare or world boss.
client.moment.kind: Screenshot, cutscene or movie.
client.setting.name: Technical name of the changed game setting.
client.setting.value: New value of the game setting.
client.settings.name: Name of the game setting.
client.settings.value: Value of the game setting.
clock: The game's internal clock at the time sync.
cod: Amount the recipient has to pay as cash on delivery.
code: Number of the error or hint message in the game.
collapsed: How many headings of the list were folded. Folded entries are missing from the record.
collected: Whether you had already collected this appearance.
combat: Whether you were in combat.
combat.feedback.action: Kind of hit, such as WOUND (hit), HEAL (healed), DODGE, PARRY or MISS.
combat.feedback.amount: Damage or healing of this hit, as far as the game reveals the number.
combat.kill.name: Name of the defeated enemy.
combat.kill.unit: Reference to the entry with the details of the enemy.
combat.message.amount: Number from the combat message, such as the experience for the kill.
combat.meter.name: Player the values belong to.
combat.presence.stage: Whether the player has just appeared or disappeared.
combat.state.state: Whether combat began or was over.
combat.threat.status: How firmly the enemy attacks you, from 0 (not) to 3 (secure).
combat.threat.value: Your threat as a number.
combat.unit.level: Level of the enemy. -1 means far above you.
combatlog.state.action: What happened to the combat log, such as switched on or off.
command: Which command the key has.
commission: Cut the auction house kept from the sale.
complete: Whether all objectives of the quest were done.
completed: How many achievements you had earned in total.
config: Number of the talent setup.
container: Number of the bag or bank slot.
context: Reference to the opened window. It ties together everything that happened during one merchant, mail or auction visit.
cooldown.start.duration: How long the cooldown lasts in total, in milliseconds.
cooldown.start.kind: Whether a spell or an item is on cooldown.
copy: Number by which the game knows this one instance. The same number means the same instance.
cost: Price at the trainer.
count: Number of pieces or events concerned.
counterparty: Internal number of the trade partner, sender or recipient. The name is not stored here.
craft.others.data: Every line as "milliseconds since the previous one.player.item"; the numbers point into the lists beside it.
craft.seen.count: How many pieces were crafted.
craftSeq: Journal row number confirming the craft.
craft_materials.item: Unambiguous ingredient for the recipe slot. Empty when alternatives exist.
craft_materials.itemID: The item produced by the recipe.
craft_materials.quantity: Quantity required by the recipe for this slot. Does not establish actual consumption or whether it came from gathering, trade or storage.
crafted: Whether the sold item was crafted by you.
creator: Who made the item or text.
creatureType: Creature type, such as beast, humanoid or undead.
credit: Whether the kill counted for you, so it gave loot or experience.
criticalHits: How many hits were critical.
current: Whether this entry belongs to the newest known state. Filter for yes to see only what applied last.
damage: Damage done.
data: Densely packed original data. Not readable for people; OmniView and the Companion unpack it.
date: Day it was reached (year-month-day).
day: Groups everything by calendar day.
dayhour: Groups everything by the hour of the day, whatever day it was.
days: Days until it expires or since the event.
dead: Whether the unit was dead.
deaths: How often someone died.
delta: Size of the change. Minus means less.
deposit: Deposit for the auction.
depositQuote: Deposit the auction house showed before posting.
detail: Additional information about this entry.
diag.api.name: Name of the checked game function.
diag.events.name: Name of the game event.
diag.probe.key: What was checked.
diag.probe.value: Result of the check.
dict: Several named values in one entry.
difficulty: Difficulty of the instance (the game's number).
dk: Your dishonorable kills in total.
dnd: Whether you were set to "Do not disturb".
done: Whether it was finished.
dropCount: How many different items were rolled for after this boss fight.
drops: Names of the items rolled for after this boss fight.
duel.state.stage: Stage of the duel: requested, out of bounds or finished.
duels.seconds: Duration of the duel from the end of the countdown.
duration: Total duration.
economy.auction.duration: Chosen run time of the auction (the game's number).
economy.auction.seconds: Time left on the auction in seconds.
economy.auction.state: What happened to the auction: posted, bid on, bought or gone.
economy.baseline.amount: Your money when entering the world.
economy.delta.after: Your money right after the change.
economy.delta.before: Your money right before the change.
economy.delta.delta: How much money came in or went out. Minus is an expense.
economy.delta.trigger: Game signal that reported the money change.
economy.interaction.kind: Which window was open: merchant, bank, mail, auction house, trade, trainer or flight master.
economy.interaction.state: Whether the window was opened or closed.
economy.invoice.role: Whether you were buyer or seller on this invoice.
economy.mail.amount: Money inside the mail or sent with it.
economy.mail.days: How many days the mail will stay.
economy.mail.state: What happened to the mail: seen, taken, drafted or sent.
economy.receipt.amount: What the purchase, sale or service cost or brought in.
economy.receipt.guild: Whether the guild bank paid for the repair.
economy.receipt.kind: What you did: buy, sell, buy back, repair, fly, train or receive quest money.
economy.receipt.stack: How many pieces one stack at the merchant holds.
economy.stock.after: How many pieces you had afterwards.
economy.stock.before: How many pieces you had before.
economy.stock.delta: How many pieces were added or removed.
effect: Line with an effect of the item.
elapsed: Seconds since the combat log file began.
elite: Whether the enemy was elite.
enchant: Enchantment on the item.
encounter: The game's number of the boss fight. It is the same in every language.
encounter.state.id: Number of the boss encounter.
encounter.state.size: How many players the boss encounter is made for.
ends: When the holiday ends.
endsAt: Point in time when it runs out. With the clock "until" the display counts down by itself.
entry: Position of the entry in the recorded list, starting at 1.
entryID: Number of the chosen option at this talent place.
environmentCause: What hurt someone without an enemy, such as falling, drowning or fire.
epoch: Moment as computer time (seconds since 1970).
equip: Where the item is worn (the game's name).
equipment: Reference to the list of worn gear these levels belong to.
equipped: Whether the equipment set was currently worn.
estimate: Waiting time estimated by the game.
event: Name of the event in the game.
event.block.count: How many game events this block sums up.
eventKey: Number of the log line, so every event counts exactly once.
eventType: Kind of log line, such as melee hit, spell damage or healing.
expense: Money you spent.
expires: How long the battleground invitation was still valid.
extended: Whether the merchant asked for special currency instead of just money.
facing: Which way you were facing, as an angle times 1000. 0 is north, counter-clockwise.
faction: Faction: Horde or Alliance.
family: Beast family, such as wolf or cat.
ffa: Whether you were in an area where everyone may attack everyone.
fight: Number of the fight. All rows of one fight share it.
fishing: Whether the loot was fished.
flag: Extra about the hit, such as critical or glancing.
flags: Additional flags as the game's number.
form: Number of your form or stance. 0 means none.
format: Technical format of this entry.
forms: How many forms or stances you have.
fps: How smoothly the game ran, in frames per second times 100. The live game value "fps" is the plain number.
free: Free slots in your normal bags.
freeAt: Point in time from which this instance no longer counts towards the five per hour.
fresh: Whether it was a new instance. Going back into the same one does not count as new.
from: Start of the quick back and forth, in milliseconds.
gain: How much the quest objective advanced.
game.notice.channel: Which kind of game message it was, such as system or NPC speech.
game.notice.value: Inserted part of the message, such as a name or a number.
gatherKind: What was gathered: herbs, ore, a skinned creature or an opened chest.
ghost: Whether you were running as a ghost.
glideSeconds: Time your character was gliding, according to the game.
goal: The goal you gave the entry.
greed: Whether a greed roll was possible.
group.roster.online: How many group members were online.
group.roster.size: How many players were in the group.
guid: Unique identifier of a player, creature or item. OmniView recognises the same one by it.
guidStatus: Whether the character's identifier was known for certain.
guild: The player's guild.
happiness: How happy your pet was: 1 unhappy, 2 content, 3 happy.
harmful: Whether the effect harms (debuff) or helps (buff).
have: How much of the quest objective you already had.
healed: Health healed.
healing: Healing done.
heartbeat: Regular sign of life of the recording.
hidden: Whether the piece is made invisible.
historicalMarket: Market value at the time you got the item.
hits: How often it hit.
hk: Your honorable kills in total.
home: Delay (ping) to the login server in milliseconds.
honor: Honor in this battleground.
honorableKills: Honorable kills in this battleground.
hour: Hour of the game clock.
hours: How many hours ago it was.
icon: Number or name of the icon in the game.
id: Number of the entry in the game.
ignore.list.name: Name of the ignored player.
illusion: Number of the enchantment look.
inCombat: Whether the shot belonged to a fight, including the first shot that starts it.
inKBs: Data from the server, in bytes per second.
income: Money you earned.
incoming: Money the other player offered in the trade.
index: Which objective of the quest it is.
inside: Whether you are still inside now.
instance: Identifier of the continent or instance.
instance.lockouts.id: Number of the saved instance. The same number means the same instance.
instance.lockouts.name: Name of the instance the lockout is for.
instance.lockouts.progress: Defeated bosses and all bosses, such as 3/8.
instance.lockouts.remaining: How long the lockout still ran when it was recorded. Use the clock "left" for the current value.
instance.lockouts.size: How many players the instance takes.
instanceId: Number of the dungeon or raid in the game.
instanceName: Name of the continent, dungeon or battleground.
instanceType: Kind of area: open world, dungeon, raid or battleground.
interface: Version number of the game interface.
interval: How many seconds lie between two time syncs.
isPet: Whether a pet or minion did it.
isPlayer: Whether it was a player.
item: Which item is meant.
item.action.enchant: Whether the action enchanted something.
item.action.kind: What happened to the item: used, crafted, looted, destroyed or disenchanted.
item.ammo.quantity: How much ammunition you had left.
item.appearance.source: Number of the source the appearance comes from.
item.bagspace.total: Slots in your normal bags in total.
item.batch.action: Reference to the item action that caused this bag change.
item.detail.class: Item group, such as weapon, armor or trade goods.
item.detail.level: Item level.
item.lootsource.action: Reference to the item action this loot source belongs to.
item.lootsource.quantity: Pieces from this source.
item.reagent.action: Reference to the craft this material was used for.
item.reagent.itemID: Item that fits as a material.
item.sample.size: How many slots the bag has.
item.tooltip.line: One line of the item description.
item.wealth.value: Value of the wealth statistic as the game shows it.
itemClass: Item group, such as weapon, armor or trade goods.
itemFirst: Whether the item comes before the player name in the line.
itemID: Number of the item. OmniView shows its name.
itemLevel: Item level.
itemName: Name of the item on the invoice.
itemSubclass: Finer item type, such as herbs, cloth or daggers.
items: How many gear pieces are known.
itemsComplete: Whether all attachments of the mail could be read.
journal.offload.removed: How many entries left the game file after they were backed up.
journal.removed.removed: How many of the oldest entries were deleted.
jumps: How often you jumped or fell.
key: Identifier of the entry.
keyID: Number under which the game keeps this entry.
keySpell: Key and spell together: what you cast with which key.
keyState: Whether the key clearly belonged to this spell.
key_bindings.bound: Whether this bar slot has a key.
kill: Reference to the kill this entry belongs to.
killSeq: Which single kill it was. Counts every enemy exactly once.
killer: Who landed the killing blow.
killerType: Whether a player, a creature or the environment was responsible.
killingBlows: How often someone landed the last hit.
kills: How many enemies were defeated.
kills.isPlayer: Whether the defeated one was another player.
kind: Which kind of entry it is.
label: Caption as the game shows it.
language: Which language was spoken, such as Orcish.
lastBoss: Whether this entry belongs to your latest boss fight. Filter for yes to see only that fight.
lastDK: Your dishonorable kills of last week.
lastHK: Your honorable kills of last week.
lastHonor: Your honor of last week.
lastSeen: Last moment before the gap that was still recorded.
lastStanding: Your place in last week's ranking.
leader: Whether you led the group.
leaderName: Leader of the listed group.
left: State of the left side of the display, usually the Alliance.
level: Level.
levelDiff: How many levels the enemy was above or below you.
levelUp: With this experience you reached a new level.
line: Running number of the chat line.
link: Exact description of the item including enchantment, as the game stores it.
list: Which list: reputation, skills, durability or currencies.
listedFor: How long the group had been listed.
loaded: Whether the add-on was loaded.
locale: Language of the game.
location: Where your hearthstone leads.
locked: Whether the lockout is in force.
logFile: Which combat log file the line comes from.
logLine: Line number in the combat log file.
longFalls: Falling episodes of 1.5 seconds or more. A normal jump takes about one second at most, so this was a long way down or a slow fall.
loot.message.count: How many pieces someone received.
loot.message.guid: ID of the player the line names.
loot.message.itemFirst: The item comes before the player name in the line (to give the text back exactly).
loot.message.line: Line number of the game.
loot.message.rest: Remaining values of the game event in fixed order (\30 = stands in a field of this row).
loot.message.text: Wording of the line, only where kind and parts do not give it back exactly.
loot.roll.need: Whether a need roll was possible.
loot.roll.roll: Number of the loot roll.
loot.rollresult.key: Identifier of the loot roll.
loot.rollresult.kind: How the roll was made, such as need or greed.
loot.rollresult.roll: Number rolled.
lootQuest: Quest that fits this enemy's loot. Derived from the data, not confirmed by the game.
lootQuestName: Name of the quest that fits this enemy's loot. Derived.
luaKB: Memory of the whole game interface, in kilobytes.
mail: Reference to the mail the invoice came from.
mail.pending.sender: Who the waiting mail is from.
main: Whether the main hand was temporarily enchanted, such as with oil or poison.
mainCharges: How many charges the main hand enchantment had left.
mainId: Which enchantment was on the main hand.
mainMs: How long the main hand enchantment lasted, in milliseconds.
map: In which zone it happened. OmniView shows its name.
marker: Which target marker was set: 1 star to 8 skull.
market: Auction house price according to the price add-on.
marketValue: Value by market price. Needs a price add-on.
master: Who was set as master looter.
matched: Whether the link found a matching entry.
material: What the text is written on, such as parchment or stone.
max: Highest possible value.
maxHealth: Full health of the unit.
maxUs: Longest single run, in millionths of a second.
maximum: Highest value this reputation or skill can reach.
melee: Whether the fatal hit was a melee attack.
members: How many members the group had.
memoryUs: How long the memory check took, in millionths of a second.
merchant: Name of the merchant.
merchant.offer.price: Price at the merchant.
message: Wording of the message.
meterKind: What was measured: damage, healing, damage taken, interrupts and so on.
method: How loot is shared in the group.
minimap.tracking.name: What can be shown on the minimap.
minute: Minute of the game clock.
missing: How many checked functions your game is missing.
mob: Identifier of the enemy the threat was measured on.
mode: Mode used for this record.
model: Number of the creature's 3D model.
money: Money the quest pays. Minus means it costs.
month: Groups everything by month.
months: How many months ago it was.
mounted: Whether you were on a mount.
mountedYards: This much of the distance you were on a mount, without flight masters.
moved: Ammunition that was only moved, not fired.
movement.edge.flags: State of your movement as a number, such as running, swimming or riding.
movement.edge.state: What changed in your movement, such as started or stopped.
ms: Exact moment in milliseconds. Useful for comparing quick sequences.
multicraft: How many pieces were made at once.
mx: Your place on the map from left to right, in millionths.
my: Your place on the map from top to bottom, in millionths.
n: How many values the game delivered.
name: Name as the game shows it.
namespace: Group of functions the game offers to add-ons.
need: How much the quest objective needs.
new: Whether new mail was waiting.
node: Name of the plant, vein or chest as the game gives it while gathering.
nodeId: Identity of exactly this node. Counts a vein once even if you mine it several times.
note: Your own note about this friend.
notice: What the auction house reports in the subject: sold, outbid, won, expired, cancelled.
npc: Number of the creature or NPC.
npc.gossip.quest: Quest the NPC offers or accepts.
number: A running number.
object: Identifier of the object in the world.
objectId: Which vein, plant or chest it was.
objective: The quest's task in words.
observedNet: What really reached you after the auction cut.
of: Number of the earlier row that is referred to.
off: Whether the off hand was temporarily enchanted.
offCharges: How many charges the off hand enchantment had left.
offId: Which enchantment was on the off hand.
offMs: How long the off hand enchantment lasted, in milliseconds.
offer: Reference to the last offer in this trade.
offset: Time between the two linked entries.
ok: Whether the query worked.
online: Whether the player was online.
openSaleQuantity: Pieces not sold yet.
operation: Reference to the process this action belongs to.
opponent: Name of your duel opponent.
option: Answer the NPC offers in the conversation.
optionCount: Number of eligible items for the recipe slot.
optionID: Number of the answer in the game.
outKBs: Data to the server, in bytes per second.
outgoing: Money you offered in the trade.
over2ms: How many runs took longer than two milliseconds.
overkill: Damage beyond the last health points.
overlays: How many parts of the map you had uncovered.
own: Which side you played on (the game's number).
ownAccepted: Whether you had accepted the trade. 1 means yes.
own_entries.item: The item the entry stands for.
own_entries.progress: What has been counted since the entry was made. For an item without a count: how many are there now.
own_entries.spell: The ability the entry stands for.
page: Which page of the book or sign.
parent: Reference to the window or transaction above it.
part: Which part of a long list this is.
parts: How many parts the list was split into.
paused: Whether the bar was paused.
perCharacter: Whether the macro belongs to this character only.
percent: Progress in percent, at most 100: towards the goal, the next reputation rank or full.
pet: Whether your pet did the damage.
pet.stable.name: Name of the pet.
petDamage: Share of the damage done by this player's pets.
pieces: How many pieces are stored there in total.
pinned: How many older entries were kept because others still need them.
player: Name of the player concerned.
player.aura.duration: How long the effect lasts in total, in milliseconds. 0 means without limit.
player.aura.instance: Identifier of exactly this one effect while it lasts.
player.aura.source: Who cast the effect, as far as the game reveals it.
player.aura.state: Whether the effect was added, changed or ended.
player.cast.bar: ID of the cast bar the game sends along.
player.cast.by: Who interrupted the cast (ID).
player.cast.state: Stage of the cast: started, succeeded, interrupted or failed.
player.combo.points: Combo points on your target.
player.life.state: Whether you died, became a ghost or live again.
player.message.kind: Whether it was an error or a hint.
player.played.total: Your total time played on this character, in seconds.
player.status.dead: Whether you were dead at that moment.
player.title.title: Number of the title you were wearing.
player.xp.max: Experience you need in total for the next level.
player.xp.xp: Experience you already had on the current level.
points: Points.
postage: Postage for the mail.
present: Whether your pet was with you.
previous: Reference to the previous entry of this kind. OmniView finds gaps that way.
price: Price the price add-on gives for one piece.
price.external.source: Which price add-on supplied the price.
priceSource: Which add-on supplied the price.
pricedSaleQuantity: Pieces with a confirmed sale price.
profession.recipes.kind: Difficulty of the recipe, such as optimal (sure skill gain) or trivial (no gain).
profession.recipes.name: Name of the recipe.
profession.recipes.rank: Your skill in this profession.
progress: Progress to the next PvP rank in thousandths. 1000 means done.
progress.change.before: Reputation, skill or currency value before the change.
progress.change.key: Which reputation, skill or currency changed.
progress.change.value: Reputation, skill or currency value after the change.
progress.list.gain: By how much the value rose or fell.
progress.list.key: Number or name: the faction for reputation, the gear slot for durability, otherwise the currency or skill.
progress.list.maximum: Highest or next value.
progress.list.name: Name of the faction, skill, currency or gear slot.
progress.list.value: Value at that moment: reputation, skill points, amount or durability.
pvp: Whether you were flagged for PvP and could be attacked.
pvp.match.name: Name of the player.
pvp.queue.status: Whether you were waiting, invited or inside the battleground.
pvp.stats.rank: Your PvP rank as a number.
quality: Rarity of the item: 0 grey, 1 white, 2 green, 3 blue, 4 purple.
quantity: How many pieces.
quest: Number of the quest. OmniView shows its name.
quest.meta.npc: NPC that starts the quest.
quest.meta.zone: Number of the zone the quest belongs to.
quest.objective.done: Whether this quest objective was done.
quest.state.state: What happened to the quest: accepted, completed, turned in or abandoned.
quest.state.xp: Experience the quest gives.
quest.text.itemID: Item the quest gives.
quest.text.quantity: Pieces of this reward.
quest.text.stage: Where the text appeared: description, progress or completion.
quest.text.xp: Experience the quest gives.
questName: Name of the quest.
race: The player's race.
raid: Whether it was a raid and not a normal group.
rank: Rank.
rankIndex: Guild rank as a number. 0 is the guild master.
raw: Unscaled threat in percent.
reached: When the goal was reached.
reaction: How a unit or faction feels about you: 1 to 3 hostile, 4 neutral, 5 and up friendly, 8 exalted.
ready: Whether the player was ready at the ready check.
realm: The player's realm.
reason: Why this entry was made.
recipe: Number of the recipe.
refill: Ammunition you refilled.
region: Game region as a number, such as 3 for Europe.
remaining: How much time was left, in milliseconds.
remember: Whether your answer to the combat log question was remembered.
removed: Whether the entry disappeared.
required: Whether the material was mandatory.
requiredLevel: Level you need for it.
requiredSlots: How many different materials the recipe asks for.
rest: Remaining values of a game event in fixed order.
rested: How much rested experience you had left.
resting: Whether you were resting, such as in an inn or a city.
result: How the duel or battleground ended for you.
returned: Whether the mail was returned.
right: State of the right side of the display, usually the Horde.
role: Role in the group: tank, healer or damage.
roll: Number rolled.
rollChoice: What the player chose: need, greed, passed or disenchant.
rollID: Number of the roll in the loot history.
rolled: The number rolled, from 1 to 100.
rolls.boss: Boss this item came from. Empty for loot of ordinary enemies.
row.same.of: Number of the earlier row whose content still holds unchanged.
running: Whether the time span is still running.
s: Text from a game query.
sample: Reference to the sample with the bag contents.
samplerCalls: How often OmniView read your position.
samplerMaxUs: Longest single position reading, in millionths of a second.
samplerUs: Time of all position readings together, in millionths of a second.
samples: How many position samples this block holds.
scale: How fast the bar runs.
scaled: Your threat in percent. At 100 the enemy attacks you.
school: School of magic as a number, such as 1 physical, 4 fire, 16 frost.
scope: Which area was read, such as bags or bank.
second: Second of the time of day.
seconds: Duration in seconds.
secret: Whether the game withheld the wording.
segment: Number of the data section that was moved out.
self: Whether you crafted something yourself and not another player.
sell: What a merchant pays for one piece.
seller: Who sells the item.
sender: Who wrote or said the message.
seq: Running number of every entry. Counts each entry exactly once.
server: Time of the server (seconds since 1970).
service: What the trainer teaches.
session: One play session from login to logout.
sessionHK: Your honorable kills since login.
sessionHonor: Your honor since login.
set: Number of the equipment set.
sex: Sex of the character: 2 male, 3 female.
side: Which side of the deal the item was on.
sighting: Number of the encounter. A player's appearing and disappearing share it.
signal: Which game signal told OmniView about it.
size: Size.
skill: Name of the profession.
skipped: How many equal events before it were summed up.
slot: Slot number, such as in a bag, loot window or your gear.
slotCount: Number of recipe slots reported when crafting began.
slotType: Whether the loot window held money, an item or a currency.
slots: How many slots were compared.
social.request.kind: What the other player wanted: invitation, trade, duel or summon.
soldQuantity: How many pieces you sold.
source: Where the information comes from.
sourceCollected: Whether you already had exactly this source of the appearance.
sourceKind: Where the loot came from: enemy, vein, plant, chest or fishing.
sourceName: Who carried out the action.
sourceRole: Whether the source was you, another player or an enemy.
spec: Number of your specialization.
specName: Name of your specialization.
specialFree: Free slots in special bags such as quivers or herb bags.
specialTotal: Slots in special bags in total.
spell: Number of the spell. OmniView shows its name.
spent: How many shots you used.
stableSlot: Slot in the stable.
stack: How many pieces fit into one slot.
stacks: How many stacks the effect had.
stage: Which stage it was in.
stamp: Time of day with fractions of a second.
start: Start of the section, in milliseconds.
starts: When the holiday begins.
startsAt: Point in time when it begins.
stat: Number of the statistic in the game.
state: State after this event.
statistic.list.id: Number of the statistic.
statistic.list.name: Name of the statistic.
statistic.list.value: Value of the statistic as the game shows it.
status: Status of the process.
stock: How many of it you have in bags and bank now.
string: Exact technical description of the item variant.
subclass: Finer item group, such as cloth, herbs or daggers.
subclassName: Item type as a word, as the game calls it.
subsecond: Fraction of the second for precise sequences.
subzone: Name of the place within the zone.
success: Whether the boss was defeated.
suffix: Random suffix of the item, such as "of the Bear", as a number.
system: Whether the mail came from the game (auction house, reward), so no answer is possible.
t: Date and time of the entry.
tab: Which tab of the spellbook the spell is in.
taken: Damage you took.
tanking: Whether the enemy was attacking you.
tapDenied: Whether the enemy belonged to someone else and gave you nothing.
target: Who or what it was aimed at.
targetLevel: Level of the defeated enemy.
targetName: Who the action hit.
targetRole: Whether the target was you, another player or an enemy.
text: Wording.
theirAccepted: Whether the other player had accepted the trade. 1 means yes.
thisHK: Your honorable kills of this week.
thisHonor: Your honor of this week.
threshold: From which rarity on loot is rolled for.
through: Up to which entry was moved out or deleted.
timer: Which bar it was, such as breath, fatigue or fire.
title: Heading.
to: End of the quick back and forth, in milliseconds.
token: Through which display the unit was seen, such as target, nameplate or party.
total: Total number.
totalUs: Total computing time, in millionths of a second.
trackedQuest: Whether the loot belongs to a quest you are tracking.
trainer.offer.rank: Rank of the ability.
trainer.offer.state: available (can be learned), unavailable (not yet) or used (already learned).
transmog: Whether the look of every gear slot is known.
travel.taxinodes.kind: State of the flight point, such as reachable or unknown.
travel.taxinodes.name: Name of the flight point.
trigger: What made OmniView look. Usually the name of a game signal.
type: Data type that was switched off.
unit: Which unit is meant, such as player, pet or party member.
unitPrice: Price for a single piece.
units: How many units the entry holds.
unpriced: Used slots without a known price. They are missing from the value.
unspent: How many talent points you had not spent yet.
upgrade: Whether another add-on rates the item as an upgrade.
usedSlots: How many slots are used.
v: Number from a game query.
value: The measured or chosen value.
values: List of several values.
variant: Reference to the exact version of the item with enchantment and suffix.
variantRef: Exact version of the item with suffix and enchantment.
variants: How many different items were compared.
vendorValue: What a merchant pays for it.
version: Version of the add-on.
via: How the rare enemy was found.
waited: How long you had already waited.
week: Groups everything by calendar week, named by its Monday.
weekday: Groups everything by weekday.
what: What exactly the money was for: the item sold, the quest, the creature or a word like repair, flight, bid.
who.result.name: Name of the player found.
who.result.total: How many players the /who search found.
widget: Number of the score display at the top of the screen.
winner: Who won.
won: Whether this player won the roll. That is not yet proof that the item arrived.
world: Delay (ping) to the game server in milliseconds.
world.explored.area: Number of the uncovered area.
world.holiday.event: Number of the holiday in the game calendar.
world.poi.name: Name of the place on the map.
world.zone.seconds: How long you were inside.
world.zone.start: Point in time when you went in.
wx: Your place in the world in hundredths of a yard, west-east.
wy: Your place in the world in hundredths of a yard, north-south.
x: Place on the zone map from left to right.
xp: Experience points.
y: Place on the zone map from top to bottom.
yards: Distance covered in yards.
years: How many years ago it was.
yesterdayHK: Your honorable kills of yesterday.
yesterdayHonor: Your honor of yesterday.
z: Your height in the world in hundredths of a yard.
zone: Name of the zone.
## Remember
First answer = only the visible draft with "What counts", no JSON. After approval the valid import, also after a mere thanks or when my yes brings a change ("yes, but yellow"): put it in, no second draft, no further question: choose and say what you chose. A different wish instead = its own draft.
## My wish:
