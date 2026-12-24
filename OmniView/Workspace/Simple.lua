local _,ns=...
-- R4-41 (owner 13.12.2026): the simple mode of the creator as a sentence
-- "[value] [per/by] [period] as [display]". Only atomic values are offered; "per hour", "per kill"
-- and "by zone" are built here into the same query/formula the advanced mode uses. Pure, no game calls.
local M={}
ns.WorkspaceSimple=M

local function q(source,agg,field,where)
    local query={source=source}
    if agg then query.measure={agg=agg,field=field} end
    if where then query.where=where end
    return query
end

-- R4-43: topics of the value menu
M.TOPICS={
    {id="money",de="Gold",en="Gold"},{id="fight",de="Kampf",en="Combat"},{id="amounts",de="Schaden und Heilung",en="Damage and healing"},
    {id="defense",de="Tode, Abwehr und Effekte",en="Deaths, defense and effects"},{id="pvp",de="Spieler gegen Spieler",en="Player versus player"},
    {id="loot",de="Beute und Handwerk",en="Loot and crafting"},{id="stock",de="Sammeln, Taschen und Bank",en="Gathering, bags and bank"},
    {id="travel",de="Unterwegs",en="Travel"},{id="progress",de="Fortschritt",en="Progress"},
    {id="social",de="Soziales und Chat",en="Social and chat"},
}
-- Atomic values: one source, one measurement, at most a fixed filter.
M.VALUES={
    {id="gold",topic="money",de="Gold (netto)",en="Gold (net)",query=q("money","sum","amount")},
    {id="wallet",topic="money",de="Goldbestand (letzter Stand)",en="Gold balance (latest)",query=q("wallet","latest","balance")},
    {id="income",topic="money",de="Einnahmen",en="Income",query=q("money","sum","income")},
    {id="expense",topic="money",de="Ausgaben",en="Expenses",query=q("money","sum","expense")},
    {id="loot_gold",topic="money",de="Beutegold (Münzen)",en="Loot gold (coins)",query=q("money","sum","income",{{"cause","in",{"loot","loot-model"}}})},
    {id="xp",topic="progress",de="Erfahrung",en="Experience",query=q("xp","sum","amount")},
    {id="kills",topic="fight",de="Kills",en="Kills",query=q("kills")},
    {id="deaths",topic="defense",de="Eigene Tode",en="Own deaths",query=q("life",nil,nil,{{"state","eq","dead"}})},
    {id="loot_items",topic="loot",de="Beute (Stück)",en="Loot (pieces)",query=q("loot","sum","quantity")},
    {id="loot_value",topic="loot",de="Beutewert",en="Loot value",query=q("loot","sum","value")},
    {id="farm_market",topic="loot",de="Damaliger Farmwert",en="Farm value when acquired",query=q("farm_values","sum","historicalMarket")},
    {id="farm_net",topic="loot",de="Späterer Nettoerlös",en="Later net proceeds",query=q("farm_values","sum","observedNet")},
    {id="playtime",topic="travel",de="Aktive Spielzeit",en="Active play time",query=q("activity")},
    {id="zone_changes",topic="travel",de="Gebietswechsel",en="Zone changes",query=q("zones")},
    {id="damage",topic="amounts",de="Schaden (Kampflog)",en="Damage (combat log)",query=q("combat_minutes","sum","done")},
    {id="ability_damage",topic="amounts",de="Eigener Fähigkeitsschaden",en="Own ability damage",query=q("combat_damage","sum","damage")},
    {id="key_use",topic="fight",de="Eigene Zauber",en="Own casts",query=q("key_use")},
    {id="group_damage",topic="amounts",de="Schaden der Gruppe",en="Group damage",query=q("combat_group","sum","damage")},
    {id="group_healing",topic="amounts",de="Heilung der Gruppe",en="Group healing",query=q("combat_group","sum","healing")},
    {id="healing",topic="amounts",de="Heilung (Kampflog)",en="Healing (combat log)",query=q("combat_minutes","sum","healed")},
    {id="crafted",topic="loot",de="Hergestelltes (Stück)",en="Crafted (pieces)",query=q("crafts","sum","count")},
    {id="fishing",topic="loot",de="Angelfänge",en="Fishing catches",query=q("fishing")},
    {id="distance",topic="travel",de="Strecke (Yards)",en="Distance (yards)",query=q("movement","sum","yards")},
    -- R4-43 (owner: "Schaden, Heilung, Sprünge?"): more single values from what is recorded anyway
    {id="jumps",topic="travel",de="Fallphasen",en="Falling episodes",query=q("movement","sum","jumps")},
    {id="air-time",topic="travel",de="Zeit in der Luft",en="Time in the air",query=q("movement","sum","airSeconds")},
    {id="long-falls",topic="travel",de="Lange Fallphasen (ab 1,5 s)",en="Long falls (1.5 s or more)",query=q("movement","sum","longFalls")},
    {id="glide-time",topic="travel",de="Gleitzeit (Spielsignal)",en="Gliding time (client signal)",query=q("movement","sum","glideSeconds")},
    {id="damage_taken",topic="amounts",de="Schaden erlitten (Kampflog)",en="Damage taken (combat log)",query=q("combat_minutes","sum","taken")},
    {id="quests_done",topic="progress",de="Abgegebene Quests",en="Quests turned in",query=q("quests",nil,nil,{{"state","eq","turned-in"}})},
    {id="achievements",topic="progress",de="Erfolge",en="Achievements",query=q("achievements")},
    {id="achievement_points",topic="progress",de="Erfolgspunkte",en="Achievement points",query=q("achievements","sum","points")},
    {id="collection",topic="progress",de="Sammlungszugänge",en="Collection unlocks",query=q("collection")},
    {id="honor_kills",topic="pvp",de="Ehrenhafte Siege",en="Honorable kills",query=q("pvp_match","sum","honorableKills")},
    -- R4-18 (owner: "PvP und Ähnliches muss alles mit rein"): more PvP single values
    {id="bg_matches",topic="pvp",de="Schlachtfelder gespielt",en="Battlegrounds played",query=q("pvp_match")},
    {id="bg_honor",topic="pvp",de="Ehre aus Schlachtfeldern",en="Honor from battlegrounds",query=q("pvp_match","sum","honor")},
    {id="bg_time",topic="pvp",de="Zeit in Schlachtfeldern",en="Time in battlegrounds",query=q("pvp_match","sum","seconds")},
    {id="bg_killing_blows",topic="pvp",de="Todesstöße (BG)",en="Killing blows (BG)",query=q("pvp_match","sum","killingBlows")},
    {id="duels_won",topic="pvp",de="Gewonnene Duelle",en="Duels won",query=q("duels",nil,nil,{{"result","eq","won"}})},
    {id="duels_lost",topic="pvp",de="Verlorene Duelle",en="Duels lost",query=q("duels",nil,nil,{{"result","in",{"lost","fled"}}})},
    -- R4-49/R4-18: values from the types added by the capture audit (raw sources of the journal)
    {id="chat_messages",topic="social",de="Chatnachrichten",en="Chat messages",query=q("raw:chat.message")},
    {id="whispers",topic="social",de="Geflüsterte Nachrichten",en="Whispered messages",query=q("raw:chat.message",nil,nil,{{"channel","in",{"whisper","whisper_out"}}})},
    {id="requests",topic="social",de="Angebote anderer Spieler",en="Offers from other players",query=q("raw:social.request")},
    {id="screenshots",topic="social",de="Bildschirmfotos",en="Screenshots",query=q("raw:client.moment",nil,nil,{{"kind","eq","screenshot"}})},
    {id="spells_learned",topic="progress",de="Gelernte Zauber",en="Spells learned",query=q("raw:spell.learned")},
    {id="cc_taken",topic="defense",de="Kontrollverluste",en="Loss of control",query=q("raw:player.cc")},
    -- R4-103: more of the often useful data under plain names
    {id="sales",topic="money",de="Verkäufe an Händler",en="Sales to merchants",query=q("money","sum","income",{{"cause","eq","merchant"}})},
    {id="auction_income",topic="money",de="Auktionshaus: Einnahmen",en="Auction house: income",query=q("money","sum","income",{{"cause","eq","auction"}})},
    {id="mail_income",topic="money",de="Gold aus der Post",en="Gold from mail",query=q("money","sum","income",{{"cause","eq","mail"}})},
    {id="quest_gold",topic="money",de="Gold aus Quests",en="Gold from quests",query=q("money","sum","income",{{"cause","eq","quest"}})},
    {id="merchant_spend",topic="money",de="Ausgaben bei Händlern",en="Spent at merchants",query=q("money","sum","expense",{{"cause","eq","merchant"}})},
    {id="flight_cost",topic="money",de="Flugkosten",en="Flight costs",query=q("money","sum","expense",{{"cause","eq","taxi"}})},
    {id="training_cost",topic="money",de="Ausgaben bei Lehrern",en="Spent at trainers",query=q("money","sum","expense",{{"cause","eq","trainer"}})},
    {id="auction_spend",topic="money",de="Auktionshaus: Ausgaben",en="Auction house: expenses",query=q("money","sum","expense",{{"cause","eq","auction"}})},
    {id="elite_kills",topic="fight",de="Elite-Kills",en="Elite kills",query=q("kills",nil,nil,{{"classification","in",{"elite","rareelite","worldboss"}}})},
    {id="enemy_kinds",topic="fight",de="Verschiedene Gegner",en="Different enemies",query=q("kills","distinct","name")},
    {id="combat_seconds",topic="fight",de="Zeit im Kampf",en="Time in combat",query=q("combat_intervals","sum","seconds")},
    {id="combats",topic="fight",de="Kämpfe",en="Fights",query=q("combat_intervals")},
    {id="longest_fight",topic="fight",de="Längster Kampf",en="Longest fight",query=q("combat_intervals","max","seconds")},
    {id="boss_pulls",topic="fight",de="Bosskämpfe begonnen",en="Boss fights started",query=q("raw:encounter.state",nil,nil,{{"state","eq","start"}})},
    {id="boss_wins",topic="fight",de="Bosse besiegt",en="Bosses defeated",query=q("raw:encounter.state",nil,nil,{{"state","eq","end"},{"success","eq",true}})},
    {id="casts_stopped",topic="fight",de="Unterbrochene Zauber",en="Own casts interrupted",query=q("raw:player.cast",nil,nil,{{"state","eq","interrupted"}})},
    {id="dodged",topic="defense",de="Ausgewichen",en="Dodged",query=q("raw:combat.feedback",nil,nil,{{"unit","eq","player"},{"action","eq","DODGE"}})},
    {id="parried",topic="defense",de="Pariert",en="Parried",query=q("raw:combat.feedback",nil,nil,{{"unit","eq","player"},{"action","eq","PARRY"}})},
    {id="blocked",topic="defense",de="Geblockt",en="Blocked",query=q("raw:combat.feedback",nil,nil,{{"unit","eq","player"},{"action","eq","BLOCK"}})},
    {id="buffs",topic="defense",de="Stärkungszauber",en="Buffs received",query=q("auras",nil,nil,{{"state","eq","added"},{"harmful","eq","helpful"}})},
    {id="debuffs",topic="defense",de="Schwächungszauber",en="Debuffs received",query=q("auras",nil,nil,{{"state","eq","added"},{"harmful","eq","harmful"}})},
    {id="ammo_spent",topic="fight",de="Verbrauchte Munition",en="Ammunition spent",query=q("ammo","sum","spent")},
    -- plan block 4 (16.12.2026)
    {id="ammo_combat",topic="fight",de="Munition im Kampf",en="Ammunition in combat",query=q("ammo","sum","spent",{{"inCombat","eq",true}})},
    {id="bag_worth",topic="stock",de="Wert des Tascheninhalts",en="Value of the bags",query=q("bag_value","latest","marketValue",{{"bagPlace","eq","carried"}})},
    {id="bank_worth",topic="stock",de="Wert des Bankinhalts",en="Value of the bank",query=q("bag_value","latest","marketValue",{{"bagPlace","eq","bank"}})},
    {id="bag_pieces",topic="stock",de="Besitz jetzt (Stück)",en="Stored now (pieces)",query=q("bag_items","sum","quantity")},
    {id="bag_items_value",topic="stock",de="Besitz jetzt (Wert)",en="Stored now (value)",query=q("bag_items","sum","marketValue")},
    {id="herbs",topic="stock",de="Gepflückte Pflanzen",en="Plants picked",query=q("gather","distinct","nodeId",{{"gatherKind","eq","herb"}})},
    {id="veins",topic="stock",de="Abgebaute Adern",en="Veins mined",query=q("gather","distinct","nodeId",{{"gatherKind","eq","ore"}})},
    {id="skinned",topic="stock",de="Gekürschnerte Tiere",en="Creatures skinned",query=q("gather",nil,nil,{{"gatherKind","eq","skin"}})},
    {id="pet_damage",topic="amounts",de="Begleiterschaden",en="Damage of own pets",query=q("combat_damage","sum","damage",{{"pet","eq",true}})},
    {id="gathered",topic="stock",de="Gesammelte Rohstoffe",en="Gathered resources",query=q("loot","sum","quantity",{{"sourceKind","eq","object"}})},
    {id="creature_loot",topic="loot",de="Beute von Gegnern (Stück)",en="Loot from enemies (pieces)",query=q("loot","sum","quantity",{{"sourceKind","eq","creature"}})},
    {id="good_loot",topic="loot",de="Beute ab grüner Qualität",en="Loot, green or better",query=q("loot","sum","quantity",{{"quality","ge",2}})},
    {id="loot_kinds",topic="loot",de="Verschiedene Gegenstände",en="Different items",query=q("loot","distinct","item")},
    {id="quest_rewards",topic="loot",de="Gegenstände aus Quests",en="Items from quests",query=q("quest_items","sum","quantity")},
    {id="rolls",topic="loot",de="Würfelrunden um Beute",en="Loot rolls",query=q("raw:loot.roll")},
    {id="flights",topic="travel",de="Bezahlte Flüge",en="Paid flights",query=q("money",nil,nil,{{"cause","eq","taxi"},{"expense","gt",0}})},
    {id="zones_visited",topic="travel",de="Verschiedene Gebiete",en="Different zones",query=q("zones","distinct","zone")},
    {id="loadings",topic="travel",de="Ladebildschirme",en="Loading screens",query=q("raw:world.loading",nil,nil,{{"state","eq","enabled"}})},
    {id="quests_accepted",topic="progress",de="Angenommene Quests",en="Quests accepted",query=q("quests",nil,nil,{{"state","eq","accepted"}})},
    {id="quest_steps",topic="progress",de="Questziel-Fortschritte",en="Quest objective steps",query=q("quest_objectives","sum","gain")},
    {id="quest_xp",topic="progress",de="Erfahrung aus Quests",en="Experience from quests",query=q("quests","sum","xp",{{"state","eq","turned-in"}})},
    {id="level",topic="progress",de="Stufe (letzter Stand)",en="Level (latest)",query=q("xp","latest","level")},
    {id="honor_kills_total",topic="pvp",de="Ehrensiege (Gesamt)",en="Honorable kills (total)",query=q("raw:pvp.stats","latest","hk")},
    {id="players_met",topic="social",de="Verschiedene Spieler",en="Different players met",query=q("players","distinct","guid")},
    {id="player_sightings",topic="social",de="Spielerbegegnungen",en="Player encounters",query=q("players")},
    {id="guilds_met",topic="social",de="Verschiedene Gilden",en="Different guilds seen",query=q("players","distinct","guild")},
    {id="mates",topic="social",de="Verschiedene Mitspieler",en="Different group members",query=q("groupmates","distinct","name")},
    {id="npc_talks",topic="social",de="Gespräche mit NPCs",en="Talks with NPCs",query=q("raw:npc.gossip")},
}

-- Relations. rate: one number; group: one row per key (first key the source knows is used).
local TIME={day=14,week=12,month=12,hour=48,minute=60,weekday=7,dayhour=24,session=20}
M.PER={
    {id="none",de="gesamt",en="in total",kind="total"},
    {id="per_hour",de="pro Stunde",en="per hour",kind="rate"},
    {id="per_kill",de="pro Kill",en="per kill",kind="rate"},
    {id="ability",de="je Fähigkeit",en="by ability",kind="group",keys={"ability"},bySource={combat_damage="ability",combat_events="ability",key_use="spell"}},
    {id="key",de="je Taste",en="by key",kind="group",keys={"key"},bySource={key_use="key"}},
    {id="keyspell",de="je Taste mit Zauber",en="by key and spell",kind="group",keys={"keySpell"},bySource={key_use="keySpell"}},
    {id="node",de="je Vorkommen",en="by node",kind="group",keys={"node"},bySource={gather="node"}},
    {id="instance",de="je Instanz",en="by instance",kind="group",keys={"instanceName"}},
    {id="player",de="je Spieler",en="by player",kind="group",keys={"player"},bySource={combat_group="player"}},
    {id="zone",de="je Gebiet",en="by zone",kind="group",keys={"map","zone"}},
    {id="place",de="je Ort",en="by place",kind="group",keys={"subzone"}},
    {id="target",de="je Gegner",en="by enemy",kind="group",keys={"target"},bySource={kills="name"}},
    {id="creaturetype",de="je Gegnertyp",en="by enemy type",kind="group",keys={"creatureType"}},
    {id="item",de="je Gegenstand",en="by item",kind="group",keys={"item"},bySource={crafts="name"}},
    {id="itemtype",de="je Warenart",en="by item type",kind="group",keys={"subclassName"}},
    {id="cause",de="je Anlass",en="by cause",kind="group",keys={"cause"}},
    {id="what",de="je Zweck",en="by purpose",kind="group",keys={"what"}},
    {id="quest",de="je Quest",en="by quest",kind="group",keys={"questName"}},
    {id="level",de="je Stufe",en="by level",kind="group",keys={"level"}},
    {id="day",de="je Tag",en="by day",kind="group",keys={"day"}},
    {id="week",de="je Woche",en="by week",kind="group",keys={"week"}},
    {id="month",de="je Monat",en="by month",kind="group",keys={"month"}},
    {id="hour",de="je Stunde",en="by hour",kind="group",keys={"hour"}},
    {id="minute",de="je Minute",en="by minute",kind="group",keys={"minute"}},
    {id="weekday",de="je Wochentag",en="by weekday",kind="group",keys={"weekday"}},
    {id="dayhour",de="je Uhrzeit",en="by hour of the day",kind="group",keys={"dayhour"}},
    {id="session",de="je Sitzung",en="by session",kind="group",keys={"session"}},
    {id="channel",de="je Kanal",en="by channel",kind="group",keys={"chatName","channel"}},
    {id="sender",de="je Absender",en="by sender",kind="group",keys={"sender"}},
    {id="kind",de="je Art",en="by kind",kind="group",keys={"kind"}},
}
-- R4-41: valuations of loot the creator offers (same presets as the former delivered blocks)
M.VALUATIONS={
    {id="vendor",de="Händlerwert",en="Vendor value",rule={default="vendor"}},
    {id="auction",de="Auktionswert",en="Auction value",rule={default="auction"}},
    {id="farm",de="Je Seltenheit (Grau/Weiß Händler, sonst Auktion −5 %)",en="By quality (grey/white vendor, else auction −5 %)",
        rule={default="auction",quality={["0"]="vendor",["1"]="vendor"},auctionCut=5}},
}
function M.valuation(id)
    for _,v in ipairs(M.VALUATIONS) do if v.id==id then return v end end
end
-- R4-41: live map of the current area (map display in the creator)
M.LIVE={
    {id="path",de="Weg",en="Trail",opt={path=true}},
    {id="pathcombat",de="Weg und Kämpfe",en="Trail and fights",opt={path=true,combat=true}},
    {id="all",de="Weg, Kämpfe und Gold",en="Trail, fights and gold",opt={path=true,combat=true,gold=true}},
    -- E21: not only the current area; further layers through "Kartenebenen" in the menu of the card
    {id="layers",de="Eigene Ebenen",en="Own layers",layers={{kind="path"}}},
}
function M.live(id)
    for _,v in ipairs(M.LIVE) do if v.id==id then return v end end
end
local byValue,byPer={},{}
for _,v in ipairs(M.VALUES) do byValue[v.id]=v end
for _,p in ipairs(M.PER) do byPer[p.id]=p end
M.GROUP_VIEWS={list=true,bar=true,line=true,table=true,pie=true,timeline=true}

local function copy(v) return ns.WorkspaceSpec.copy(v) end
local function checked(query)
    local Q=ns.WorkspaceQuery
    return not (Q and Q.checkQuery) or Q.checkQuery(query)
end

function M.value(id) return byValue[id] end
-- R4-103: what a value counts, as the sentence of its own definition (tooltip of the menus)
function M.tip(entry,lang)
    local Spec=ns.WorkspaceSpec
    if not (Spec and Spec.sentence) then return nil end
    local body=M.build(entry.id,"none","metric")
    if not body then return nil end
    body.omniview,body.id,body.title=Spec.FORMAT2,"tip",M.name(entry,lang)
    local clean=Spec.validate(body)
    return clean and Spec.sentence(clean,lang) or nil
end
function M.per(id) return byPer[id] end
function M.name(entry,lang) return entry and (lang=="en" and entry.en or entry.de) or "" end

-- The group key a relation uses for a value, or nil when the source has none of its keys.
function M.groupKey(value,per)
    if not (value and per and per.kind=="group") then return nil end
    -- some sources name the same thing differently (kills: "name" is the enemy, crafts: the item)
    local own=per.bySource and per.bySource[value.query.source]
    for _,key in ipairs(own and {own} or per.keys) do
        local query=copy(value.query)
        query.group=key
        if checked(query) then return key end
    end
end

-- Relations that fit a value (a value is never counted per itself, e.g. kills per kill).
function M.relations(valueId)
    local value=byValue[valueId]
    local out={}
    if not value then return out end
    for _,per in ipairs(M.PER) do
        local fits=per.kind=="total" or per.id=="per_hour"
            or (per.id=="per_kill" and value.id~="kills")
            or (per.kind=="group" and M.groupKey(value,per)~=nil)
        if fits then out[#out+1]=per end
    end
    return out
end

-- Definition body (view plus query or formula) for value, relation and wished display.
function M.build(valueId,perId,view,classes)
    local value,per=byValue[valueId],byPer[perId or "none"]
    if not (value and per) then return nil end
    local query=copy(value.query)
    if view=="heatmap" then return {view="heatmap",query=query} end
    if view=="network" then
        local source="spans|pair|raw:combat.presence|guid|stage|appeared|removed"
        local spans={source=source,joins={{source=source,time="overlap",unique="guid"}},measure={agg="sum",field="link1.offset"}}
        return {view="network",flows={{stage=1,from="guid",to="link1.guid",query=spans}}}
    end
    if view=="sankey" then
        if query.source~="money" then return nil end
        local label=ns.Locale and ns.Locale.lang()=="de" and "Goldbeutel" or "Wallet"
        return {view="sankey",flows={
            {stage=1,from="what",to="cause",query=q("money","sum","income")},
            {stage=2,from="cause",to={label=label},query=q("money","sum","income")},
            {stage=3,from={label=label},to="cause",query=q("money","sum","expense")},
            {stage=4,from="cause",to="what",query=q("money","sum","expense")}
        }}
    end
    if view=="boxplot" then
        local field=query.measure and query.measure.field
        if not field then return nil end
        query.measure={agg="median",field=field}
        return {view="boxplot",query=query}
    end
    if view=="scatter" then
        local field=query.measure and query.measure.field
        if not field then return nil end
        query.measure={agg="count"}
        return {view="scatter",query=query,axes={x="t",y=field}}
    end
    if view=="histogram" then
        local field=query.measure and query.measure.field
        if not field then return nil end
        query.group=copy(classes or {bins={0,100,200,300}})
        query.group.field=field
        query.measure={agg="count"}
        return {view="histogram",query=query}
    end
    if per.kind=="group" then
        local key=M.groupKey(value,per)
        if not key then return nil end
        query.group=key
        query.sort=TIME[key] and "key" or "value"
        local out={view=M.GROUP_VIEWS[view] and view or (TIME[key] and "bar" or "list"),query=query}
        -- QA-073: lists and tables scroll, so they need not stop after a dozen rows
        query.limit=TIME[key] or (out.view=="list" or out.view=="table") and 100 or 12
        if key=="cause" then out.labels="cause" end
        return out
    end
    if view=="map" then return {view="map",query=query} end
    local formula={query=query}
    local out={view="metric",formula=formula}
    if per.id=="per_hour" then out.formula,out.caption={op="per_hour",args={formula}},"per-active"
    elseif per.id=="per_kill" then out.formula={op="div",args={formula,{query={source="kills"}}}} end
    -- a rate of a plain amount (e.g. loot pieces per hour) has no named unit: shown as a number
    local Q,Spec=ns.WorkspaceQuery,ns.WorkspaceSpec
    local unit=Q and Q.check and Q.check(out.formula)
    if unit and Spec.UNITS and not Spec.UNITS[unit] then out.unit="number" end
    return out
end

-- R4-41: the sentence as a draft of the advanced mode: terms (source, measurement, filters, operator),
-- grouping and "per hour". Returns nil when the logic does not fit the advanced mode.
function M.toAdvanced(valueId,perId,view)
    local out=M.build(valueId,perId,view)
    if not out then return nil end
    local function term(q,op)
        local m=q.measure or {}
        return {source=q.source,agg=m.agg or "count",field=m.field,filters=copy(q.where or {}),joins=copy(q.joins),
            range=copy(q.range),span=copy(q.span),op=op or "add"}
    end
    if out.flows then
        local terms={}
        for i,flow in ipairs(out.flows) do
            terms[i]=term(flow.query)
            local function endpoint(which) return type(which)=="table" and "="..which.label or which end
            terms[i].flow={stage=flow.stage,from=endpoint(flow.from),to=endpoint(flow.to)}
        end
        return {view=out.view,terms=terms,group=false,perHour=false}
    end
    if out.query then
        return {view=out.view,terms={term(out.query)},group=out.query.group or false,axes=out.axes,perHour=false}
    end
    local f,perHour=out.formula,false
    if f.op=="per_hour" then f,perHour=f.args[1],true end
    if f.query then return {view="metric",terms={term(f.query)},group=false,perHour=perHour} end
    if f.op and f.args and #f.args==2 and f.args[1].query and f.args[2].query then
        return {view="metric",terms={term(f.args[1].query),term(f.args[2].query,f.op)},group=false,perHour=perHour}
    end
end

-- Title in everyday words, e.g. "Gold (netto) pro Stunde".
function M.title(valueId,perId,lang)
    local value,per=byValue[valueId],byPer[perId or "none"]
    if not value then return "" end
    if not per or per.kind=="total" then return M.name(value,lang) end
    return M.name(value,lang).." "..M.name(per,lang)
end

-- The logic of a definition without display details (limit, sort, labels, caption, unit, range).
local function core(node)
    if type(node)~="table" then return node end
    if node.query then
        local q=node.query
        local m=q.measure
        local agg=m and m.agg or "count"
        return {query={source=q.source,agg=agg,field=(agg~="count" or m and m.clock) and m and m.field or nil,clock=m and m.clock,where=q.where,group=q.group,joins=q.joins,valuation=q.valuation}}
    end
    local out={op=node.op,const=node.const,now=node.now,ref=node.ref,args={}}
    for i,a in ipairs(node.args or {}) do out.args[i]=core(a) end
    return out
end
local function same(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function logic(def)
    if type(def)~="table" then return nil end
    if def.formula then return core(def.formula) end
    if def.query then return core({query=def.query}) end
end

-- Value and relation of the sentence that builds exactly this logic, or nil.
function M.match(def)
    local want=logic(def)
    if not want or def.liveMap or def.mapLayers or def.parts or def.defs then return nil end
    for _,v in ipairs(M.VALUES) do
        for _,per in ipairs(M.relations(v.id)) do
            local classes=def.view=="histogram" and def.query and def.query.group
            local body=M.build(v.id,per.id,def.view,classes)
            if body and body.view==def.view and same(logic(body),want) then return v.id,per.id end
        end
    end
end

-- R4-41: can the advanced mode build this logic (sources, filters with its operators, one grouping,
-- joins, formulas of + - x /)? Display details do not count.
local ADVANCED_OPS={eq=true,ne=true,lt=true,le=true,gt=true,ge=true,contains=true,["in"]=true}
local ADVANCED_MATH={add=true,sub=true,mul=true,div=true}
local function presetValuation(rule)
    if ns.WorkspaceControls and ns.WorkspaceControls.isVar(rule) then return true end
    for _,v in ipairs(M.VALUATIONS) do if same(v.rule,rule) then return true end end
    return false
end
-- E29: the periods "More …" offers for a single value (optionally shifted back)
local CALC_RANGE_KEYS={session=true,today=true,yesterday=true,week=true,lastweek=true,month=true,lastmonth=true,reset=true,weekreset=true,all=true,mon=true,tue=true,wed=true,thu=true,fri=true,sat=true,sun=true}
local function plainRange(r)
    if r==nil then return true end
    if type(r)~="table" then return false end
    for k,v in pairs(r) do
        if k=="last" then if not CALC_RANGE_KEYS[v] then return false end
        elseif k=="minutes" or k=="hours" or k=="days" then if type(v)~="number" then return false end
        elseif k~="shift" then return false end
    end
    return true
end
local function plainQuery(q,grouped)
    if type(q)~="table" or not plainRange(q.range) then return false end
    if q.valuation~=nil and not (q.source=="loot" and presetValuation(q.valuation)) then return false end
    if q.group and not grouped then return false end
    -- E07-E11 (owner 14.12.2026): "More …" builds up to three group parts with value classes, percentiles,
    -- gap/diff and aggregates of aggregates; only the outer measure over an inner one that is itself derived is out
    local m=q.measure
    if type(m)=="table" and type(m.of)=="table" and type(m.of.group)=="table" and #m.of.group>0 then return false end
    for _,w in ipairs(q.where or {}) do if not ADVANCED_OPS[w[2]] then return false end end
    -- E03 (Paket 4): "More …" builds up to two sets (and / or) minus up to two; a set is all own spans, one
    -- category of them, fights or active play time
    if q.span~=nil then
        local sp=q.span
        local function plainSet(set)
            if type(set)~="table" then return false end
            if set.source=="intervals" then
                local w=set.where
                return w==nil or (#w==1 and w[1][1]=="category" and w[1][2]=="eq")
            end
            local P=ns.WorkspaceProvider
            return (set.source=="combat_intervals" or set.source=="activity" or (P.isSpans(set.source) and P.spanSpec(set.source)~=nil)) and set.where==nil
        end
        if type(sp.of)~="table" or #sp.of>2 or (sp.minus and #sp.minus>2) then return false end
        for _,set in ipairs(sp.of) do if not plainSet(set) then return false end end
        for _,set in ipairs(sp.minus or {}) do if not plainSet(set) then return false end end
    end
    return true
end
function M.advancedFits(def)
    if type(def)~="table" or def.liveMap or def.mapLayers or def.parts or def.defs then return false end
    if def.query then return plainQuery(def.query,true) end
    local function walk(n)
        if type(n)~="table" then return false end
        if n.query then return plainQuery(n.query,false) end
        if not ADVANCED_MATH[n.op] or #(n.args or {})~=2 then return false end
        return walk(n.args[1]) and walk(n.args[2])
    end
    if def.view~="metric" then return false end
    -- "per hour" applies to the whole formula (switch in the advanced mode)
    local f=def.formula
    if type(f)=="table" and f.op=="per_hour" and type(f.args)=="table" and #f.args==1 and not f.range then f=f.args[1] end
    return walk(f)
end

-- The creator as a whole: sentence, advanced mode, live map, or values added to a block
-- (each value itself buildable). Layout of parts and display details do not count.
function M.creatorFits(def)
    if type(def)~="table" then return false end
    if def.mapLayers then return false end
    if def.liveMap then
        if def.query or def.formula or def.parts or def.defs or def.view~="map" then return false end
        for _,v in ipairs(M.LIVE) do if v.opt and same(v.opt,def.liveMap) then return true end end
        return false
    end
    local base=def
    if type(def.parts)=="table" then
        for _,v in ipairs(def.parts.values or {}) do
            if not M.advancedFits({view="metric",formula=v.formula}) then return false end
        end
        base={}
        for k,v in pairs(def) do if k~="parts" then base[k]=v end end
    end
    return M.match(base)~=nil or M.advancedFits(base)
end

-- Atomic: one value, no relation (a single query without grouping, joins or formula operators).
function M.atomic(def)
    return type(def)=="table" and def.view=="metric" and type(def.formula)=="table" and def.formula.query~=nil
        and not def.formula.query.group and not def.formula.query.joins and not def.parts and not def.defs and true or false
end
