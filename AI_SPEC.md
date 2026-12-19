# OmniView component specification
OmniView is an add-on for World of Warcraft (client "Forever") that records my play and shows it. You design a display element for it as JSON; I paste it into the game (Workspace > Component library > Import), where OmniView checks it and draws it live from my own data.
Answer me in the language of my wish, in simple words, and write every visible text of the element (titles, labels, column heads) in that language. Only this specification is English, to keep it short.
Add-on version 0.2.75. Full reference with every field of every source: https://github.com/GreenTOASTY/OmniView/blob/main/AI_SPEC.md. If you can browse, open it when a field is missing here; if its version differs, this text wins.
## How it works
Everything that happened is a row in a SOURCE (kills, money, list:instance.lockouts ...) with a time t. A QUERY picks one source, filters rows ("where"), optionally groups them ("group") and calculates one MEASURE per group. A FORMULA combines queries without group into one number. A component shows this in one VIEW; view "canvas" combines any number of texts, values, tables, charts, buttons and figures freely in ONE element. Displays refresh every second by themselves.
You never see my data: do not invent values or ask for them, describe them as queries. Elements only show and filter; nothing can cast, buy, move or send something in the game, and there are no forecasts.
## Method
1. What is asked: how many, how much, latest state, what runs out when, a ranking, a course over time, a place?
2. Find the source in DATA by meaning. State of now ("what do I have, where am I locked") = rows with ["current","eq",true] in list: sources, or agg "latest". Things that happened = count/sum over a range.
3. Build the query, then the smallest view that answers it. Several numbers, buttons or texts together = canvas.
4. Check every key and field against this text, then return it.
If no source in DATA, RAW or the reference holds it, say plainly that the game does not provide this information and name the closest thing that is recorded. Never call something impossible for another reason; if only a field name is missing, ask me to copy it from the in-game library.
## Patterns
- Locked dungeons and raids with time left: {"source":"list:instance.lockouts","range":{"last":"all"},"group":["name","difficulty","progress"],"where":[["current","eq",true],["locked","eq",true]],"measure":{"agg":"latest","field":"remaining","clock":"left"},"sort":"asc"}, unit countdown.
- New instances in the last hour (the client allows 5, for all characters: "scope":"all"): {"source":"dungeon_visits","range":{"last":"all"},"measure":{"agg":"count","field":"freeAt","clock":"until"}}; time until a place is free: same with agg "min".
- What runs out when (sources with endsAt: auras, raw:cooldown.start, raw:economy.mail, raw:economy.auction): {"source":"auras","range":{"last":"all"},"group":"spell","measure":{"agg":"latest","field":"endsAt","clock":"until"},"sort":"asc"}.
- What is something now: reputation {"source":"standings","range":{"last":"all"},"group":"name","where":[["list","eq","faction"],["current","eq",true]],"measure":{"agg":"latest","field":"value"}} (list: faction, skill, currency, durability; sum of gain = progress in a range).
- Latest word: hearthstone {"source":"raw:player.bind","range":{"last":"all"},"measure":{"agg":"latest","field":"location"}}.
- How long ago: {"source":"life","where":[["state","eq","dead"]],"measure":{"agg":"max","field":"t","clock":"since"}}. At what time: {"agg":"max","field":"t"} with unit time or datetime.
- Per hour of play: {"op":"per_hour","args":[F]}. Per dungeon run: join dungeon_visits with "time":"during", group ["link1.instanceName","link1.start"].
- Ranking: group + sort value + limit. Course: group day/hour/minute + sort key, view line or bar. Compare periods: two queries with "shift".
- Show several texts of an entry: group by up to 3 fields, or a canvas table with formula columns.
- Buttons: canvas controls set a variable; queries, periods, formulas and visibility read it.
## Output
Return one JSON object in one code block: component, package or workspace. Only keys and fields named here; no comments, placeholders or null. For an open design wish, first suggest a layout in two or three sentences; if I ask for JSON only, return just the block.
Check EVERY query, also in canvas pieces, series, table columns, formulas, refs and rules: canvas chart query.group MUST be one of day/hour/minute/weekday/session (categories go into a canvas table or a bar/pie); formula queries have no group; every field exists in ITS source, for joins left in query.source (or linkN.FIELD), right in joins[i].source, same type and meaning. money already has cause, target, npc, quest, itemID, map; use these before joining.
## Views
metric, list, bar, line, table, timeline, map, heatmap, histogram, scatter, boxplot, sankey, network, pie, canvas, timer, model
## Component
Required: omniview:"component/2", id (a-z0-9-_, starts with letter or digit, max 40, unique), title (max 40), view. Optional: range (else the workspace's), unit, caption and description (max 200), style, labels:"cause" (money by cause), scope:"character"/"all". metric uses formula (defs: name -> FORMULA for refs); list/bar/line/table/pie need a grouped query. component/1 = older format without the keys of component/2.
pie = 6 largest groups plus "other". line = values over time. table = key, value, count, share. timeline = single events on a time axis, group optional (names the event), limit = page size 1..500; wheel pages.
map = places of kills (query source kills; where, range) or a static "route" (route.version=1, ordered segments with map and integer points [x,y] 0..100000). Or omit query and route and use "liveMap":{"path":true,"combat":true,"gold":true} (current character and area) or "mapLayers":[LAYER,...] (1..6, drawn in order, with legend).
LAYER: kind path/points/cells, label, color, alpha 0.1..1, hidden, range. path: size 1..24, value speed/combat or {source,field,mode:"last"/"rate",within,where}. points: query (source with map,x,y), display each/cluster, size 4..24, show (tooltip field). cells: query, cells 5..60, numbers:true.
Map cut: mapCut={map (uiMapID),box:[x1,y1,x2,y2] 0..100 OR outline:[x1,y1,...] 3..160 points 0..1}; keep map and outline when editing. Marks: "layer":{"version":1,"map":UIMAPID,"pins":[{"x":10000,"y":25000,"shape":"diamond","color":"amber","label":"Start"}],"edges":[{"from":1,"to":2,"arrow":true}]}; 0..100000; square/diamond/cross; amber/cyan/rose/white; max 60 pins, 100 edges.
## STYLE
accent, colors (1..12), border, borderWidth 1..8, cornerRadius 0..24, outline (3..16 [x,y] per mille; no cornerRadius), barWidth 2..48, barGap 0..20, lineWidth 1..6, valueLabels (bool), durationClock (seconds as H:MM:SS), text (title), background (card). Colours #rrggbb.
## component/2
- "shape": rect, round, diamond, triangle, hexagon, octagon, pentagon, star, shield, none, free ("contour":[x1,y1,...] 3..160 points 0..1). "turn":0..359 clockwise.
- "visible":CONDITION. "rules":[{"when":CONDITION,"style":{...}}] up to 8, later wins; style: background, border, text, accent, alpha 0..100, caption, icon, hide:true, "parts":{"value":{"color":"#ff8800"},"label1":{"hide":true}}.
- CONDITION: {"state":"combat","is":true}, {"event":"loot","over":5000,"seconds":10}, {"target":"Name"}, {"timer":true} or a timer ID, {"value":"self","between":[10,20]} (upper exclusive), {"value":FORMULA or {"game":"powerPct"},"op":"lt","to":25} (lt le gt ge eq ne, raw units), {"variable":NAME,"equals":V}; {"all":[...]}, {"any":[...]}, {"not":C}; depth 6, 16 children.
- Events: target, player-kill, loot, boss-kill, level-up, quest-done, death; "seconds" 1-600 (default rest of session), "over" only for loot (copper). player-kill = outdoor kill or duel won. target seconds count from losing the target.
- States: combat, resting, mounted, flying, swimming, stealth, dead, afk, group, raid, instance, city, world, battleground, arena, dungeon, raidinstance, pvp, target, enemy, auction, merchant, mail, bank, trade (city = capital, world = outdoors). Game values: healthPct, powerPct, level, money, freeBagSlots, targetHealthPct.
- "interaction":{"send":"mob"} on a chart or table grouped by one field publishes the clicked key; receivers "interaction":{"listen":"mob","field":"npc"}; "toggle":"detail" adds a workspace switch. CONDITION {"variable":"detail"}.
- "parts" (views except canvas): title, meta, value, chart, axis, caption, menu, each RECT {"x":0,"y":0,"w":1000,"h":1000,"align":"LEFT/CENTER/RIGHT","hide":false} per mille from top left; "color", "bg", "fontSize" 6..96; without x,y,w,h = default place. Every visible text and button is such a part: {"hide":true} removes it, "text" rewords it ("{}" = the live text: "Gold: {}"). "bgHidden":true in parts = no background. Leave out what my wish does not need; a 3D figure alone = hide title, period, viewType and all fig parts.
  Also, by view (title, period, viewType, caption in all): model: figName figPrev figNext figNames figTime figRace figLook figLeft figRight figOut figIn; timer: clock clockState clockLast btnStart btnPause btnResume btnStop; map: mapName mapReset mapLegend mapTexts; list: rowNames rowValues; table: headKey headValue headCount headShare colKey colValue colCount colShare; pie: pieRing pieNames pieValues; bar, line: axisFirst axisTop axisLast axisTitle axisTicks, bar barValues, line plotNames. No own place: axisTicks barValues plotNames mapTexts.
- parts.labels: up to 8 RECTs with "text" (max 120 bytes) or "icon" (star, circle, diamond, triangle, moon, square, cross, skull, coin, quest, flag, info). parts.values: up to 6 RECTs with "formula", "unit". parts.arrows: up to 6 RECTs with "direction". "rot" 0..359 counterclockwise.
- model: model={who:"target/last-target/latest/self/last-kill/group/name",name,self (bool, for group)}; no query. latest = last inspected, last-kill = outdoor PvP or duel.
- "view":"timer" (stopwatch): "timer":{"category":"Farm","auto":{"idle":300,"resume":"activity/combat","zone":true}} (idle 60-7200 s). Its spans are source intervals.
- scatter: "axes":{"x":"t","y":"amount"}, numeric fields. histogram: query.group={field,bins} or {field,step}, measure count, no limit, sort, joins, span. heatmap: query on a source with map, x, y; count or an aggregate; "cells":5..60. boxplot: agg "median" with field or of, no group, limit, sort.
- sankey: "flows": up to 6 {"stage":1/2,"from","to","query"}, ends = fields or {"label":"Wallet"}, one unit, count/sum/latest. network: flows in stage 1; network={size:"weight/degree/uniform",strength:"weight/uniform",color:"weight/uniform",labels:"auto/always/hover"}.
- map = uiMapID, x/y 0..1.
## Package and workspace
package/1: omniview, name, components (up to 24), imports into the open workspace. workspace/2 = a new dashboard: name (max 24), range session/today/week/all or {from,to}, scope, pages (1..8) with name, layout grid/canvas, items, notes; item ref = component id, grid pos={x,y,w,h} in cells of 24 columns. Free placement: keep the geometry of my export.
## QUERY
{"source":SOURCE,"where":[[FIELD,OP,VALUE],...] (max 16, all must hold),"group":GROUP,"measure":MEASURE,"sort":"value (largest first)/asc (smallest first)/key","limit":1-1000,"range":RANGE}. OP: eq ne lt le gt ge in contains ("in": up to 64 values).
MEASURE {"agg":"count/sum/avg/min/max/distinct/latest/median/percentile/stddev/variance/spread","field":FIELD}; default count (activity, combat_time: sum). latest = newest value, also of a text field (metric, value piece, list, table). percentile "p":1-99.
"clock" (now counts): "left" = FIELD is a remaining time in seconds as recorded, counted on from its row; "until" = FIELD is a point in time, time until then; "since" = time passed since it. Result in seconds, ticks by itself; left and until drop what has run out, with agg count they count what still runs. Not with distinct, derive, of.
"derive":"gap" = seconds since the previous matching row, "diff" = change of FIELD since it, agg runs over these: {"agg":"median","derive":"gap"}. "of":{"agg":INNER,"field":F,"group":GROUP} = first per group, then agg: gold per day on average {"agg":"avg","of":{"agg":"sum","field":"amount","group":"day"}}.
GROUP: field, day/hour/minute/weekday/session, {"field":F,"step":N}, {"field":F,"bins":[0,100]} (max 24), or a list of up to 3 of these (key "Zone · Name"). Per minute: "group":"minute","sort":"key","limit":60, "range":{"hours":1}; empty minutes count 0.
RANGE: {"last":"session/today/yesterday/week/lastweek/month/lastmonth/all"}, {"minutes":N}, {"hours":N}, {"days":N}, {"from":EPOCH,"to":EPOCH}; "shift":N = N own lengths earlier. Each query may have its own; states of now need {"last":"all"}.
Joins: "joins":[{"source":"kills","left":"killSeq","right":"seq"}] or "on":[[left,right],...] (max 3), fields then linkN.FIELD, max 12; "mode":"left" keeps unmatched rows (link1.matched). Each match counts; distinct(seq) counts rows once.
Time joins, keys optional: "time":"during" (inside a span of intervals, combat_intervals, dungeon_visits), "overlap" (two span sources), "before"/"after" + "within":1-86400 s, "asof" = last joined row up to it. linkN.offset = seconds between. "unique":F drops mirrored pairs. Casts 5 s before each death {"source":"life","where":[["state","eq","dead"]],"joins":[{"source":"raw:player.cast","time":"before","within":5}],"group":"link1.spell"}.
Time sets: "span":{"of":[SET,...],"mode":"union/intersect","minus":[SET,...]} (max 4 each), SET {"source":"intervals/combat_intervals/dungeon_visits/activity","where":[...]}. Source "span_time" = seconds in the set: {"source":"span_time","span":{"of":[{"source":"intervals","where":[["category","eq","Farm"]]}],"minus":[{"source":"combat_intervals"}]}}.
Derived spans (\u007c = separator): "spans\u007cnext\u007cSOURCE\u007cBY" (a state lasts until the next row of the same BY), "spans\u007cpair\u007cSOURCE\u007cBY\u007cFIELD\u007cSTART\u007cSTOP", "spans\u007cgap\u007cSOURCE\u007cBY\u007cN" (rows at most N s apart); fields of the first row plus start, seconds, count, open.
## FORMULA
{"query":QUERY without group}, {"const":N}, {"now":true} (seconds since 1970, like t), {"ref":"name"}, {"op":"add/sub/mul/div/min/max","args":[A,B]}, {"op":"neg/abs/round","args":[A]}, {"op":"per_hour","args":[A]} (per active hour; own "range" possible). add/sub/min/max need equal units, div of equal units = ratio; no data or division by zero shows a dash, never 0.
## DATA
id: type fields. num, copper (1 gold = 10000), sec and xp are numbers. * = also actor seq session t (t = time, seconds since 1970). + = one row per entry of a recorded list, also entry (place in the list) and current (true = newest known state). Ids such as npc, map, spell, item are shown with their names when grouped.
achievements*: num id points; text name; bool again
action_slots*: num actionID slot spell; text actionKind trigger
activity: 
ammo*: num moved quantity refill spent; bool inCombat
auras*: num endsAt spell stacks; sec duration; text harmful state
bag_items*: num item itemClass itemSubclass quality quantity usedSlots; copper auctionValue marketValue vendorValue; text bagPlace className name priceSource subclassName; bool bound
bag_value*: num pieces unpriced usedSlots; copper auctionValue marketValue vendorValue; text bagPlace
collection*: num id item; text kind name state
combat_damage: num abilityID actor criticalHits damage hits map t; text ability instanceName zone; bool pet
combat_deaths: num actor amount map overkill t; text instanceName killer killerType spell zone; bool melee
combat_events*: num amount logFile logLine subsecond; sec elapsed; text ability environmentCause eventKey eventType sourceName sourceRole stamp targetName targetRole
combat_group: num actor damage healing map petDamage t; text instanceName player zone; bool own
combat_intervals*: num map start; sec seconds
combat_minutes: num actor deaths done healed kills map t taken; text instanceName zone
combat_sessions: num actor deaths done healed kills t taken; sec seconds
combat_time: 
crafts*: num count itemID; copper auctionValue marketValue vendorValue; text item name priceSource
duels*: text opponent result stage
dungeon_visits*: num copy difficulty freeAt instanceId map start; sec seconds; text instance instanceName; bool fresh inside
farm_values: num actor assumedReturnQuantity item map openSaleQuantity pricedSaleQuantity quantity soldQuantity t x y; copper historicalMarket observedNet
fishing*: num map x y
gather*: num map objectId spell x y; sec seconds; text gatherKind node nodeId
gear*: num item slot; text trigger
groupmates*: num class level; text name role; bool online
intervals*: num id start; sec paused seconds total; text category name state; bool running
key_bindings*: text command key; bool bound complete
key_use*: num slot spell; text key keySpell keyState
kills*: num levelDiff lootQuest map npc quest targetLevel x y; text classification creatureType credit killer lootQuestName name questName signal
life*: num map x y; text state
looks*: num class items sex; text name race; bool transmog
loot*: num item itemClass itemSubclass killSeq levelDiff lootQuest map npc objectId quality quantity targetLevel variantRef x y; copper auctionValue marketValue value vendorValue; text className fishing lootQuestName name priceSource sourceKind subclassName target; bool bound trackedQuest
money*: num itemID killSeq levelDiff lootQuest map npc quest targetLevel x y; copper amount expense income; text cause item lootQuestName questName target trigger; bool crafted trackedQuest
movement*: num jumps map samples yards; sec glideSeconds; text zone
pets*: num happiness level; text family name trigger
players*: num class level map sex x y; text faction guid guild name race
pvp_match*: num damage deaths healing honor honorableKills killingBlows map winner; sec seconds; text name
pvp_objective*: num left map max right value; text text
pvp_queue*: num slot; sec estimate expires waited; text name status
pvp_week*: num lastDK lastHK lastHonor lastStanding progress rank thisHK thisHonor
quest_items*: num item itemClass itemSubclass quality quantity quest; copper auctionValue marketValue vendorValue; text className name priceSource questName subclassName; bool bound
quest_objectives*: num gain have index need quest; text kill questName text; bool done
quests*: num id level; copper money; xp xp; text name state; bool complete
span_time: 
standings*: num gain maximum value; text key list name; bool current
wallet*: copper balance
xp*: num level map; xp amount max rested; text trigger zone
xp_kills*: num levelDiff targetLevel; xp amount; text target
zones*: num difficulty map; text instance instanceName subzone zone
money: cause merchant/auction/mail/trade/trainer/taxi/quest/loot/loot-model/early/unknown.
loot: a row per stack; sourceKind creature/object/item. vendorValue/auctionValue = price * quantity, marketValue = auction else vendor. loot.value follows "valuation" (loot only): {default:MODE,quality:{"0".. "7":MODE},items:{ITEMID:MODE},auctionCut:0..20,boundVendor:true}; MODE vendor/auction/max/none. itemClass/itemSubclass: 7/9 herb, 7/7 metal and stone, 7/5 cloth. Loot value per hour: per_hour(add(sum money.income filtered to loot, sum loot.marketValue)).
dungeon_visits: a row per stay in a dungeon or raid; start, seconds, instance party/raid, fresh = new copy, freeAt = when it stops counting towards 5 per hour, inside = still there.
gather: plants, veins (gatherKind herb, ore), skinned creatures (skin), chests (open); node = name. ammo: spent, inCombat. bag_value: value per bagPlace carried/bank/warband after each change. bag_items: contents now. intervals: my stopwatch spans. wallet: gold of each character after each change. activity: active play time. key_use: keys per own cast, keyState one/several/none. ["trackedQuest","eq",true] on money/loot follows the focused quest.
Combat log of finished sessions (Companion): combat_deaths, combat_sessions, combat_minutes (a row per minute), combat_damage (own abilities), combat_group; combat_events = newest 25,000 log lines, filter eventType, SWING_DAMAGE_LANDED is separate. farm_values: looted lots with value then and later proceeds.
## Lists
list:achievement.criteria*+: num achievement quantity required; text name; bool completed
list:achievement.list*+: num achievement category part points; text date name; bool completed
list:auction.seen*+: num itemID quantity total; copper bid buyout; text seller source
list:character.actions*+: num actionSlot id; text kind trigger
list:character.bindings*+: num part parts; text command key
list:character.collection*+: num id part total; text kind trigger
list:character.equipment*+: num itemID slot; text item link trigger
list:character.equipset*+: num itemID set slot; text name; bool equipped
list:character.itemlevels*+: num average equipment equipped itemLevel slot
list:character.macros*+: text icon name text; bool perCharacter
list:character.spells*+: num spell; text trigger
list:character.stats*+: num value; text stat trigger
list:character.talents*+: num rank unspent; text key name trigger
list:character.traits*+: num config entryID node rank spec spell; text name specName trigger
list:client.capabilities.events*+: num missing part parts; text build event
list:client.capabilities.namespaces*+: num missing part parts; text build namespace
list:client.settings*+: num part parts; text name value
list:combat.meter*+: num damage healing; sec seconds; text name source
list:craft.others*+: num anchor count start; text guid item player reason
list:diag.api*+: text kind name
list:diag.events*+: num count; text name
list:diag.eventshape*+: text event kind
list:diag.probe*+: text key value what
list:economy.delta*+: num context previous; copper after before delta; text trigger
list:game.notice*+: num anchor ms; text channel format message sender value; bool secret
list:group.listing*+: num activity itemLevel members result total; sec listedFor; text leaderName
list:group.roster*+: num class level online size; text role; bool leader raid
list:ignore.list*+: text name
list:inspect.gear*+: num itemID slot; text guid item link name
list:inspect.honor*+: num value; text guid
list:inspect.look*+: num appearance class illusion sex slot; text guid race
list:inspect.talents*+: num config entryID node rank spell; text guid key
list:instance.lockouts*+: num bosses bossesKilled id size; sec remaining; text difficulty name progress; bool locked
list:item.batch.contexts*+: num action context map; text trigger
list:item.batch.samples*+: num action map sample; text trigger
list:item.detail.effects*+: num bind class level previous quality requiredLevel stack subclass variant; copper sell; text build effect equip locale name
list:item.detail.stats*+: num bind class level previous quality requiredLevel stack subclass variant; copper sell; text build equip locale name stat
list:item.lootsource*+: num action context npc objectId quantity slot slotType; text guid
list:item.rating*+: num itemID value; text item scale source; bool upgrade
list:item.reagent*+: num action itemID quantity slot; bool required
list:item.sample*+: num container previous quantity size slot variantRef; text guid mode scope; bool bound
list:item.tooltip*+: num item slot; text line link
list:journal.recording*+: text reason type; bool all
list:loot.rollresult*+: num itemID roll state; text item key kind player source winner; bool done
list:mail.pending*+: text sender; bool new
list:merchant.offer*+: num available itemID npc stack; copper price; text merchant; bool extended
list:minimap.tracking*+: text icon name
list:npc.gossip.options*+: num npc optionID; text name option text
list:npc.gossip.quests*+: num npc quest; text name questName text
list:pet.stable*+: num level npc stableSlot; text family name
list:profession.recipes*+: num max rank recipe; text kind name skill
list:progress.list*+: num collapsed maximum value; text key list name trigger
list:pvp.match*+: num damage deaths faction healing honor honorableKills killingBlows map own winner; sec seconds; text class instance name
list:quest.meta*+: num level npc quest requiredLevel zone; text source
list:quest.text.choices*+: num itemID npc quantity quest xp; copper money; text objective stage text title
list:quest.text.rewards*+: num itemID npc quantity quest xp; copper money; text objective stage text title
list:statistic.list*+: num id part; text name value
list:trainer.offer*+: num npc requiredLevel; copper cost; text name rank service state
list:transmog.slots*+: num appearance baseAppearance slot; bool hidden
list:travel.taxinodes*+: num map x y; text kind name
list:who.result*+: num level total; text className guild name race zone
list:world.explored*+: num area map overlays
list:world.poi*+: num id map x y; text atlas name
## RAW SOURCES
raw:TYPE (journal), raw:st.FUNCTION (every client query, such as raw:st.GetRestState), raw:ev.EVENT (every client event); their lists: list:st.FUNCTION, list:ev.EVENT. All are * sources. Fields below and in the reference; of client queries and events in https://github.com/GreenTOASTY/OmniView/blob/main/AI_SPEC_CLIENT.md and in the in-game library.
## Free surface ("view":"canvas", component/2)
One element of freely placed pieces: no top-level query or formula, instead "canvas":{"background":{...},"items":[...]} (max 48 items). x,y,w,h per mille of the element, colours "#rrggbb".
Base colour and border go in canvas.background, only the paper itself as shapes with role "background"; every other shape gets role "shape" = movable and deletable on its own. Never draw text into the background: every text, value, chart, list, table and control is a piece with its own box.
- background: {shape: rect/round/none, color, border, borderWidth 0-8, radius 0-48}
- {type:"shape", role: background/shape, shape: rect/round/circle, x,y,w,h, fill, stroke, width 1-12, radius 0-48}; shape "line": x,y,x2,y2, stroke, width; shape "path": points [[x,y],...] 2-64, closed, stroke, fill, width (paper clip, ring)
- {type:"text", x,y,w,h, text, size 6-96, color, align LEFT/CENTER/RIGHT}
- {type:"value", x,y,w,h, formula, unit, size, color, align}
- {type:"chart", x,y,w,h, query grouped by day/hour/minute/weekday/session, color, width 1-6, bars:true (not with series), title (own heading, "" = none), axis:false (hides heading, value lines, first/last entry)}. "series":[{"title":"Kills","color":"#55bbff","formula":{"query":{"source":"kills"}}}] = up to 5 more formulas on the same time groups, each line scaled from its own min to max; newest 64 keys; cumulative:true sums from the left. Character balance = wallet, latest balance.
- {type:"checklist", x,y,w,h, symbols: check/status, rows:[{text,state}] 1-1000, size, color, reset: daily/session}; check = empty/check, status = empty/check/cross/warn (green tick, red cross, yellow !); a click steps on.
- {type:"sheet", x,y,w,h, columns:[{title,width}] 1-100, rows:[["cell",...]] 1-1000, header, size, color} = fixed texts the player fills in (recorded data: table).
- {type:"table", x,y,w,h, query (grouped, 50 rows unless limit, max 1000), columns:[{show: key/icon/value/check/toggle/formula, formula, title, width (per mille of the table, all 1000, the rest is shared)}], toggle:{states:["vendor","auction","farm"],labels:["","AH"]}, header}. check = tick box per row. toggle (loot only, one table grouped by item) = switch per row for its valuation, drives all loot values of the canvas; states vendor, auction, farm, none (ignore). Formula column {"show":"formula","title":"Kills","formula":{"query":{"source":"kills"}}}: the table query gives row keys and order, each formula query inherits its group unless it sets an own matching one, with own where, range, measure; missing keys show a dash. Max 100 columns; long lists scroll, never shrink text for them. "pivot":"map" = measure by row group with a second field as columns (up to 10 values plus total; no toggle).
- {type:"model", x,y,w,h, model as view "model"} = one 3D figure per surface; who "group" = party side by side. Its fig parts stand in the component's "parts", as for view model.
- "collapse":true beside "items" = arrow top right folds the element to just the arrow.
Build ONE element: stopwatch, figure and fold arrow go on the surface with the numbers they drive.
## Controls (canvas pieces)
{type:"control", control:KIND, var:NAME, x,y,w,h, label, ...}. Their values drive filters, formulas, periods, loot valuation and visibility of this and every other component in the workspace using the same NAME; NAME: letter or _, then letters, digits, _ -, max 32; one control per name.
- switch: value:false (tick box, true/false)
- cycle: options:[{label:"All"},{label:"Vendor",value:"vendor"}] 2-12, value (a click steps; no value = no restriction)
- number: value:10, min, max, step (minus, value, plus; click to type)
- text: value (note, search word)
- now: label:"New round" (a click stores the current time)
- stopwatch: label, category, auto (as "timer") = running time with Start, Pause/Resume, Stop on the surface, no extra "timer" component. Runs are spans of source "intervals" with that category (default label, else NAME; same category = same run). Value = start of the unstopped run: {"since":NAME} = this run; active time only: "span":{"of":[{"source":"intervals","where":[["category","eq",C],["running","eq",true]]}]}.
Use: filter ["zone","eq",{"var":NAME}] (any op but in; empty = condition dropped). Formula {"var":NAME} (number, switch 1/0) or {"switch":NAME,"cases":{"vendor":F,"auction":F},"default":F} (one unit; switch cases "true"/"false"). Period of a query, per_hour or component {"since":NAME} (from the stored time; all before the first click) or {"minutes":{"var":NAME}} (hours, days too). Loot "valuation":{"var":NAME} with vendor/auction/farm/none. "visible":{"variable":NAME} or {"variable":NAME,"equals":V} on a component or any piece: a switch plus pieces with that condition = a collapsible section.
## UNIT
copper copper/count copper/h count count/h countdown datetime item map npc number quest ratio seconds spell text time xp xp/count xp/h (countdown = 2 d 5 h, 3 h 12 min, 4:59 min; time = 18:30; datetime with day; item, map, npc, quest, spell = name behind the number)
## LIMITS
JSON 262144 bytes, depth 48; formula nodes 200, depth 12; condition depth 6.
## EXAMPLES
{"omniview":"workspace/2","name":"Farm overview","range":"today","pages":[{"name":"Today","layout":"grid","items":[{"ref":"farm-count","pos":{"x":0,"y":0,"w":8,"h":5}}]}],"components":[{"omniview":"component/2","id":"farm-count","title":"Kills today","view":"metric","formula":{"query":{"source":"kills"}}}]}
{"omniview":"component/2","id":"loot-gold-map","title":"Loot gold by location","view":"heatmap","query":{"source":"money","where":[["cause","eq","loot"],["income","gt",0]],"measure":{"agg":"sum","field":"income"}}}
Canvas with a button that steps through the period, a value, a chart over time and a table:
{"omniview":"component/2","id":"gold-canvas","title":"Gold","view":"canvas","canvas":{"items":[{"type":"control","control":"cycle","var":"days","label":"Days","options":[{"label":"1","value":1},{"label":"7","value":7}],"value":7,"x":0,"y":0,"w":400,"h":120},{"type":"value","x":420,"y":0,"w":580,"h":120,"unit":"copper","formula":{"query":{"source":"money","range":{"days":{"var":"days"}},"measure":{"agg":"sum","field":"income"}}}},{"type":"chart","x":0,"y":140,"w":1000,"h":380,"query":{"source":"money","range":{"days":{"var":"days"}},"group":"day","measure":{"agg":"sum","field":"income"}}},{"type":"table","x":0,"y":540,"w":1000,"h":460,"query":{"source":"money","range":{"days":{"var":"days"}},"group":"cause","measure":{"agg":"sum","field":"income"}},"columns":[{"show":"key"},{"show":"value"}]}]}}
## Registered raw schemas
raw:group.member*: num class level; text guid name realm role state unit; bool current online
raw:player.bind*: text location trigger
raw:player.played*: num level total
raw:player.status*: bool afk combat dead dnd ffa ghost mounted pvp resting
raw:player.title*: num title; text name
raw:cooldown.start*: num duration endsAt id itemID remaining slot spell; text kind
raw:chat.message*: num channelNumber line; text channel channelName chatName flags guid language message sender target
raw:economy.mail*: num attachment attachments basis context counterparty days endsAt postage slot; copper amount cod; text state; bool itemsComplete returned
raw:economy.auction*: num auctionID band context duration endsAt itemID quantity status; copper bid buyout depositQuote unitPrice; sec seconds; text link state
raw:loot.roll*: num count endsAt itemID quality roll; sec seconds; text item; bool bop greed need
raw:guild.member*: num level rankIndex; text class guid name rank state zone; bool current online
raw:friend.member*: num level; text area class guid name note state; bool current online
raw:item.bagspace*: num bags free specialFree specialTotal total
raw:world.holiday*: num endsAt event startsAt; text ends kind starts title
raw:player.cast*: num anchor ms spell; text bar by cast state
raw:pvp.stats*: num dk hk rank sessionHK sessionHonor yesterdayHK yesterdayHonor; text trigger
raw:encounter.state*: num anchor difficulty ms size; text id name source state; bool success
raw:raid.marker*: num marker; text guid name unit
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
raw:economy.performance*: num calls maxUs totalUs; text signal
raw:economy.receipt*: num basis context counterparty itemID quantity quest slot stack; copper amount; text item kind; bool extended guild
raw:economy.stock*: num context; copper after before delta; text item
raw:economy.stockcheck*: num context slots variants; text state
raw:economy.trade*: num context counterparty offer ownAccepted theirAccepted; copper incoming outgoing; text state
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
raw:mail.pending*: bool new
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
raw:row.same*: num of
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
raw:world.explored*: num map overlays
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
all: Whether recording as a whole was switched on.
amount: Size of the amount.
anchor: Reference to the last time sync, used to work out the exact moment.
appearance: Number of the appearance (transmog).
archive: Identifier of the archive that older data was moved to.
area: Zone the other player was in.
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
bosses: How many bosses the instance has.
bossesKilled: How many bosses you have already defeated in this instance.
bound: Whether the item is bound to you.
build: Version of the game.
buyout: Buyout price.
by: Who caused or interrupted something (ID).
calls: How often OmniView did this work.
cast: Identifier of this one cast. It ties start, success and interrupt together.
category: Number of the category the game files this under.
cause: What brought or took the money: loot, merchant, mail, quest, repair and so on.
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
duel.state.stage: Stage of the duel: requested, out of bounds or finished.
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
fishing: Whether the loot was fished.
flag: Extra about the hit, such as critical or glancing.
flags: Additional flags as the game's number.
form: Number of your form or stance. 0 means none.
format: Technical format of this entry.
forms: How many forms or stances you have.
fps: How smoothly the game ran, in frames per second times 100.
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
kind: Which kind of entry it is.
label: Caption as the game shows it.
language: Which language was spoken, such as Orcish.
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
method: How loot is shared in the group.
minimap.tracking.name: What can be shown on the minimap.
minute: Minute of the game clock.
missing: How many checked functions your game is missing.
mob: Identifier of the enemy the threat was measured on.
mode: Mode used for this record.
model: Number of the creature's 3D model.
money: Money the quest pays. Minus means it costs.
months: How many months ago it was.
mounted: Whether you were on a mount.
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
optionID: Number of the answer in the game.
outKBs: Data to the server, in bytes per second.
outgoing: Money you offered in the trade.
over2ms: How many runs took longer than two milliseconds.
overkill: Damage beyond the last health points.
overlays: How many parts of the map you had uncovered.
own: Which side you played on (the game's number).
ownAccepted: Whether you had accepted the trade. 1 means yes.
page: Which page of the book or sign.
parent: Reference to the window or transaction above it.
part: Which part of a long list this is.
parts: How many parts the list was split into.
paused: Whether the bar was paused.
perCharacter: Whether the macro belongs to this character only.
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
reaction: How the unit feels about you: 1 to 3 hostile, 4 neutral, 5 and up friendly.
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
result: How the duel ended.
returned: Whether the mail was returned.
right: State of the right side of the display, usually the Horde.
role: Role in the group: tank, healer or damage.
roll: Number rolled.
rollID: Number of the roll in the loot history.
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
string: Exact technical description of the item variant.
subclass: Finer item group, such as cloth, herbs or daggers.
subclassName: Item type as a word, as the game calls it.
subsecond: Fraction of the second for precise sequences.
subzone: Name of the place within the zone.
success: Whether the boss was defeated.
suffix: Random suffix of the item, such as "of the Bear", as a number.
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
weekday: Groups everything by weekday.
what: What the probe checked.
who.result.name: Name of the player found.
who.result.total: How many players the /who search found.
widget: Number of the score display at the top of the screen.
winner: Who won.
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
## My wish:
