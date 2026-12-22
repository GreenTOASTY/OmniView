local _,ns=...
-- R4-253 (owner 22.12.2026: "eine art interaktive karte … wo man in einem umschaltmenü leicht zwischen den verschiedensten
-- dingen wechseln kann … nur ein kartenelement welches für alle zwecke genutzt werden kann"): one map with a menu of
-- views. A view is a named list of layers (Workspace/MapLayers.lua), either one of the ready ones below, named by its
-- id, or one of the player's own. What is chosen is kept with the element (item.mapShow); the views stay as they are.
local V={MAX=48}
ns.WorkspaceMapViews=V

local function rate(source,field,within,where) return {source=source,field=field,mode="rate",within=within or 300,where=where} end
local function dead() return {{"state","eq","dead"}} end
local ME={"Ich","Me"}
local GAIN={"Beute und Gold","Loot and gold"}
local FIGHT={"Kampf","Combat"}
local WORLD={"Sammeln und Quests","Gathering and quests"}
local FOLK={"Leute","People"}
-- pictures of places: a drawn sign, or "own" for the picture of the item, plant or class itself
local function spots(source,show,icon,where,more)
    local out={kind="points",query={source=source,where=where},show=show,icon=icon}
    for k,v in pairs(more or {}) do out[k]=v end
    return out
end
local function heat(source,field,colors) return {kind="cells",query={source=source,measure=field and {agg="sum",field=field} or nil},colors=colors} end
V.PRESETS={
    {id="hero",group=ME,de="Heldenpfad",en="Hero's path",icon="steps",layers={{kind="path",color="#5dffb0"},spots("life",nil,"xmark",dead())}},
    {id="diary",group=ME,de="Reisetagebuch",en="Travel diary",icon="scroll",layers={{kind="path",color="#ffd98a",alpha=0.8},spots("kills","name","swords"),spots("gather","node","own"),spots("fishing",nil,"fish"),spots("life",nil,"grave",dead())}},
    {id="stay",group=ME,de="Aufenthaltsdauer",en="Time spent",icon="house",layers={{kind="cells",value="time",colors={"#2a2f8f","#6a4bff","#c77dff","#ffe3ff"}}}},
    {id="speed",group=ME,de="Tempo",en="Speed",icon="bolt",layers={{kind="path",value="speed"}}},
    {id="xp",group=ME,de="Erfahrung je Stunde",en="Experience per hour",icon="crown",layers={{kind="path",value=rate("xp","amount")}}},
    {id="loot",group=GAIN,de="Beutewert",en="Loot value",icon="chest",layers={heat("loot","value",{"#7a4a10","#d08a1c","#ffc93c","#fff0a8"})}},
    {id="items",group=GAIN,de="Beute als Bilder",en="Loot as pictures",icon="bag",layers={spots("loot","name","own",{{"quality","ge",1}})}},
    {id="rare",group=GAIN,de="Seltene Beute",en="Rare loot",icon="gem",layers={spots("loot","name","own",{{"quality","ge",3}},{size=26})}},
    {id="gold",group=GAIN,de="Goldeinnahmen",en="Gold income",icon="goldcoin",layers={heat("money","income",{"#5a3b00","#c98a00","#ffd84a","#fffbe0"}),spots("money","cause","goldcoin",{{"income","gt",0}})}},
    {id="goldway",group=GAIN,de="Gold je Stunde am Weg",en="Gold per hour along the way",icon="coins",layers={{kind="path",value=rate("money","income")}}},
    {id="farm",group=GAIN,de="Farmrunde",en="Farming round",icon="pick",layers={heat("loot","value",{"#5a2a00","#c65a10","#ffb02e","#fff0b8"}),{kind="path",color="#f0f0f5",alpha=0.8},spots("gather","node","own")}},
    {id="kills",group=FIGHT,de="Kills als Verlauf",en="Kills as a heat map",icon="flame",layers={heat("kills")}},
    {id="swords",group=FIGHT,de="Kills als Symbole",en="Kills as symbols",icon="swords",layers={spots("kills","name","swords")}},
    {id="damage",group=FIGHT,de="Schadensverlauf",en="Damage along the way",icon="sword",layers={{kind="path",value=rate("fight_spells","amount",60)}}},
    {id="taken",group=FIGHT,de="Erlittener Schaden",en="Damage taken",icon="shield",layers={{kind="path",value=rate("attackers","damage",60)}}},
    {id="fights",group=FIGHT,de="Im Kampf oder unterwegs",en="Fighting or travelling",icon="heart",layers={{kind="path",value="combat"}}},
    {id="deaths",group=FIGHT,de="Tode",en="Deaths",icon="xmark",layers={{kind="path",color="#9aa0ad",alpha=0.55},spots("life",nil,"xmark",dead(),{size=24})}},
    {id="elite",group=FIGHT,de="Besondere Gegner",en="Special enemies",icon="exclaim",layers={spots("kills","name","crown",{{"classification","in",{"elite","rare","rareelite","worldboss"}}},{size=24})}},
    {id="gather",group=WORLD,de="Kräuter und Erz",en="Herbs and ore",icon="flower",layers={spots("gather","gatherKind","own",nil,{icons={herb="flower",ore="ore",skin="paw",open="chest"}})}},
    {id="fishing",group=WORLD,de="Angelplätze",en="Fishing spots",icon="fish",layers={spots("fishing",nil,"fish")}},
    {id="quests",group=WORLD,de="Kills für Quests",en="Kills for quests",icon="scroll",layers={spots("kills","questName","exclaim",{{"questName","ne",""}})}},
    {id="players",group=FOLK,de="Spielerbegegnungen",en="Player encounters",icon="group",layers={heat("players",nil,{"#3a1f8f","#8a3ff0","#e65cff","#ffd6ff"})}},
    {id="names",group=FOLK,de="Wen ich wo traf",en="Whom I met where",icon="person",layers={spots("players","name","own")}},
}
local byId={}
for _,p in ipairs(V.PRESETS) do byId[p.id]=p end
function V.preset(id) return byId[id] end

local KEYS={title=true,group=true,icon=true,layers=true}
function V.validate(list)
    local S,L=ns.WorkspaceSpec,ns.WorkspaceMapLayers
    if type(list)~="table" or #list<1 or #list>V.MAX then return nil,"mapViews count" end
    for k in pairs(list) do if type(k)~="number" or k%1~=0 or k<1 or k>#list then return nil,"mapViews" end end
    for i,v in ipairs(list) do
        local where="mapViews "..i.." "
        if type(v)=="string" then
            if not byId[v] then return nil,where..v end
        elseif type(v)=="table" then
            for k in pairs(v) do if not KEYS[k] then return nil,where..tostring(k) end end
            if not S.plain(v.title,40) then return nil,where.."title" end
            if v.group~=nil and not S.plain(v.group,40) then return nil,where.."group" end
            if v.icon~=nil and not ns.WorkspaceLayout.isIcon(v.icon) then return nil,where.."icon" end
            local ok,why=L.validate(v.layers)
            if not ok then return nil,where..tostring(why) end
        else return nil,where.."view" end
    end
    return true
end
-- {title,group,icon,layers} of one entry in the language of the player
function V.entry(v,lang)
    local p=type(v)=="string" and byId[v]
    if not p then return type(v)=="table" and v or nil end
    local i=lang=="en" and 2 or 1
    return {id=p.id,title=i==2 and p.en or p.de,group=p.group[i],icon=p.icon,layers=p.layers}
end
function V.all() local out={}; for i,p in ipairs(V.PRESETS) do out[i]=p.id end return out end

-- What the player has chosen on this element ----------------------------------------------------------------------------
V.FORMS={heat=true,points=true}
function V.clean(v)
    if type(v)~="table" then return nil end
    local out={}
    if type(v.on)=="table" then
        out.on={}
        for i=1,math.min(#v.on,6) do local n=v.on[i]; if type(n)=="number" and n%1==0 and n>=1 and n<=V.MAX then out.on[#out.on+1]=n end end
        if #out.on==0 then out.on=nil end
    end
    if V.FORMS[v.form] then out.form=v.form end
    for _,k in ipairs({"folded","play","follow"}) do if type(v[k])=="boolean" then out[k]=v[k] end end
    if type(v.speed)=="number" and v.speed>=0.25 and v.speed<=8 then out.speed=v.speed end
    return next(out) and out or nil
end
function V.selected(def,item)
    local show=type(item)=="table" and type(item.mapShow)=="table" and item.mapShow or {}
    local out={}
    for _,n in ipairs(type(show.on)=="table" and show.on or {}) do if def.mapViews[n] then out[#out+1]=n end end
    if #out==0 then out[1]=1 end
    return out
end
-- whether the time line stands below the map
function V.timed(def,item)
    local show=type(item)=="table" and type(item.mapShow)=="table" and item.mapShow or {}
    if type(show.play)=="boolean" then return show.play end
    return type(def)=="table" and def.mapPlay==true
end
-- one view alone, or (add) one more on top of the others, a second time takes it away
function V.pick(def,item,n,add)
    if not def.mapViews[n] then return false end
    local on=V.selected(def,item)
    if add then
        local at
        for i,x in ipairs(on) do if x==n then at=i end end
        if at then if #on>1 then table.remove(on,at) end
        elseif #on<4 then on[#on+1]=n
        else return false end
    else on={n} end
    item.mapShow=type(item.mapShow)=="table" and item.mapShow or {}
    item.mapShow.on=on
    item.mapOff=nil
    return true
end

-- the sign of a source where a field of amounts is asked for as places
V.SIGNS={kills="swords",loot="own",money="goldcoin",players="own",gather="own",fishing="fish",life="xmark",farm_values="own"}
-- a list of places as a field of amounts, or a field as single places
local function as(layer,form)
    local kind=form=="heat" and "cells" or "points"
    if not layer.query or layer.kind==kind or kind=="cells" and layer.kind~="points" then return layer end
    local out={kind=kind,query=layer.query,label=layer.label,alpha=layer.alpha,hidden=layer.hidden,range=layer.range}
    if kind=="points" then
        local s=layer.query.source
        out.icon=V.SIGNS[s] or "pin"
    end
    return out
end
-- The layers of the chosen views, at most as many as a map takes.
function V.layers(def,item)
    if type(def)~="table" then return nil end
    if type(def.mapViews)~="table" then return def.mapLayers end
    local show=type(item)=="table" and type(item.mapShow)=="table" and item.mapShow or {}
    local out,seen={},{}
    local Q=ns.WorkspaceQuery
    for _,n in ipairs(V.selected(def,item)) do
        local e=V.entry(def.mapViews[n])
        for _,layer in ipairs(e and e.layers or {}) do
            layer=show.form and as(layer,show.form) or layer
            local key=Q.serialize({layer.kind,layer.query or false,layer.value or false})
            if not seen[key] and #out<ns.WorkspaceMapLayers.MAX then seen[key]=true; out[#out+1]=layer end
        end
    end
    return out
end
-- every layer any view can show: for the sources an element needs
function V.every(def)
    local out={}
    if type(def)=="table" and type(def.mapLayers)=="table" then return def.mapLayers end
    for _,v in ipairs(type(def)=="table" and type(def.mapViews)=="table" and def.mapViews or {}) do
        local e=V.entry(v)
        for _,layer in ipairs(e and e.layers or {}) do out[#out+1]=layer end
    end
    return out
end
