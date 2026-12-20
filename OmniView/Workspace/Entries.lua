-- OmniView - (c) 2026 GreenTOASTY - MIT License
-- R4-189 (owner 19.12.2026: "man sollte doch ALLES in den Grundbausteinen finden"): every recorded list is
-- readable for displays, one record per list entry.
--   list:<type>            entries of a journal row, e.g. list:instance.lockouts (TYPES below)
--   list:<type>.<group>    a type with lists of different length has one source per group
--   list:st.<query>, list:ev.<EVENT>   entries of every list inside an answer or event payload
-- Each record keeps the single values of its row and has "entry" (position, from 1) and "current" (true = part of
-- the newest snapshot of this character, or of this merchant, map, list, …).
-- tests/questions.lua checks that every list field of the journal is named here.
local _,ns=...
local E={LIST="list:",MAX_DEPTH=4}
ns.WorkspaceEntries=E

-- Per type: groups of parallel lists as "recorded=field:kind", kind b = yes/no (recorded 1/0), s = seconds,
-- c = copper, l = item link (adds item name and itemID), none = as recorded. key: what one snapshot is about.
-- Without "key" the newest row of the type is the current one.
E.TYPES={
    ["achievement.criteria"]={key={"achievement"},{"names=name done=completed:b quantity=quantity required=required"}},
    ["achievement.list"]={{"ids=achievement names=name points=points done=completed:b dates=date categories=category"}},
    ["auction.seen"]={{"items=itemID counts=quantity bids=bid:c buyouts=buyout:c sellers=seller"}},
    ["character.actions"]={{"slots=actionSlot kinds=kind ids=id"}},
    ["character.bindings"]={{"commands=command keys=key"}},
    ["character.collection"]={key={"kind"},{"ids=id"}},
    ["character.equipment"]={{"slots=slot links=link:l"}},
    ["character.equipset"]={key={"name"},{"slots=slot items=itemID"}},
    ["character.itemlevels"]={{"slots=slot levels=itemLevel"}},
    ["character.macros"]={{"names=name icons=icon bodies=text perCharacter=perCharacter:b"}},
    ["character.spells"]={{"ids=spell"}},
    ["character.stats"]={{"keys=stat values=value"}},
    ["character.talents"]={{"keys=key ranks=rank names=name"}},
    ["character.traits"]={{"nodes=node entries=entryID ranks=rank spells=spell names=name"}},
    ["client.capabilities"]={{"events=event",id="events",de="Ereignisse",en="events"},{"namespaces=namespace",id="namespaces",de="Funktionsgruppen",en="namespaces"}},
    ["client.settings"]={{"names=name values=value"}},
    ["combat.meter"]={key={"source"},{"names=name damage=damage healing=healing"}},
    ["craft.others"]={special="crafts",{"players=player guids=guid items=item"}},
    ["diag.api"]={{"names=name kinds=kind"}},
    ["diag.events"]={{"names=name counts=count"}},
    ["diag.eventshape"]={key={"event"},{"types=kind"}},
    ["diag.probe"]={key={"what"},{"keys=key values=value"}},
    ["economy.delta"]={{"contexts=context"}},
    ["game.notice"]={{"values=value"}},
    ["group.listing"]={{"results=result activities=activity leaders=leaderName members=members ages=listedFor:s levels=itemLevel"}},
    ["group.roster"]={{"classes=class levels=level roles=role"}},
    ["ignore.list"]={{"names=name"}},
    ["inspect.gear"]={key={"guid"},{"slots=slot links=link:l"}},
    ["inspect.honor"]={key={"guid"},{"values=value"}},
    ["inspect.look"]={key={"guid"},{"slots=slot sources=appearance illusions=illusion"}},
    ["inspect.talents"]={key={"guid"},{"keys=key ranks=rank nodes=node entries=entryID spells=spell"}},
    ["instance.lockouts"]={special="lockouts",{"names=name ids=id resets=remaining:s locked=locked:b sizes=size difficulties=difficulty progress=progress",
        also="bosses:int bossesKilled:int"}},
    ["item.batch"]={{"samples=sample",id="samples",de="Proben",en="samples"},{"contexts=context",id="contexts",de="Zusammenhänge",en="contexts"}},
    ["item.detail"]={key={"variant"},{"stats=stat",id="stats",de="Werte",en="stats"},{"effects=effect",id="effects",de="Effekte",en="effects"}},
    ["item.lootsource"]={{"guids=guid counts=quantity",also="npc:int objectId:int"},special="guids"},
    ["item.rating"]={key={"item"},{"scales=scale values=value"}},
    ["item.reagent"]={{"options=itemID"}},
    ["item.sample"]={key={"container"},{"slots=slot variants=variantRef counts=quantity guids=guid bound=bound:b"}},
    ["item.tooltip"]={key={"slot"},{"lines=line"}},
    ["journal.recording"]={{"off=type"}},
    ["loot.rollresult"]={{"players=player kinds=kind rolls=roll states=state"}},
    ["mail.pending"]={{"senders=sender"}},
    ["merchant.offer"]={key={"npc"},{"items=itemID prices=price:c stacks=stack available=available extended=extended:b"}},
    ["minimap.tracking"]={{"names=name icons=icon"}},
    ["npc.gossip"]={key={"npc"},{"options=option optionIDs=optionID",id="options",de="Antworten",en="options"},{"quests=quest questTitles=questName",id="quests",de="Quests",en="quests"}},
    ["pet.stable"]={{"slots=stableSlot names=name levels=level families=family creatures=npc"}},
    ["profession.recipes"]={key={"skill"},{"names=name kinds=kind ids=recipe"}},
    ["progress.list"]={key={"list"},special="progress",{"keys=key values=value maxima=maximum",also="name:text"}},
    ["pvp.match"]={{"names=name factions=faction classes=class killingBlows=killingBlows honorableKills=honorableKills deaths=deaths honor=honor damage=damage healing=healing"}},
    ["quest.meta"]={key={"quest"},{"starts=npc"}},
    ["quest.text"]={key={"quest","stage"},{"rewards=itemID rewardCounts=quantity",id="rewards",de="Belohnungen",en="rewards"},
        {"choices=itemID choiceCounts=quantity",id="choices",de="Wahlbelohnungen",en="reward choices"}},
    ["statistic.list"]={{"ids=id names=name values=value"}},
    ["trainer.offer"]={key={"npc"},{"services=service ranks=rank states=state costs=cost:c levels=requiredLevel"}},
    ["transmog.slots"]={{"slots=slot bases=baseAppearance applied=appearance hidden=hidden:b"}},
    ["travel.taxinodes"]={key={"map"},{"names=name kinds=kind xs=x:f ys=y:f"},special="places"},
    ["who.result"]={{"names=name levels=level races=race classes=className guilds=guild zones=zone"}},
    ["world.explored"]={key={"map"},{"areas=area"}},
    ["world.poi"]={key={"map"},{"ids=id names=name xs=x:f ys=y:f atlases=atlas"},special="places"},
}
-- Packed forms whose content already has sources of its own (raw:ev.…, raw:st.…, meter).
local PACKED={["state.raw"]=true,["state.block"]=true,["event.raw"]=true,["event.block"]=true,["combat.damagemeter"]=true,["row.same"]=true}
function E.packed(kind)
    kind=tostring(kind):gsub("@%d+$","")
    if PACKED[kind] then return true end
    for _,set in ipairs({ns.EventStream and ns.EventStream.FAMILY,ns.StateTopics and ns.StateTopics.kinds}) do
        if type(set)=="table" and (set[kind.."@1"]) then return true end
    end
    return false
end
local KIND={b={"bool"},s={"int","seconds"},c={"int","copper"},l={"text"},f={"number"}}
local LISTKIND={texts="text",ints="int",refs="int",numbers="number",bools="bool"}
E.isListKind=function(kind) return LISTKIND[tostring(kind):gsub("%?$","")]~=nil end

-- Fields of one group: list of {recorded,field,suffix}. Parsed once.
local function columns(group)
    if group.columns then return group.columns end
    local out={}
    for recorded,field,suffix in group[1]:gmatch("(%w+)=(%w+):?(%a?)") do out[#out+1]={recorded,field,suffix~="" and suffix or nil} end
    group.columns=out
    return out
end
E.columns=columns
-- Groups of a type, {group,…}. A type that is not named above still gets one group with all its lists.
function E.groups(kind,schema)
    local def=E.TYPES[kind]
    if def then return def end
    if E.packed(kind) then return nil end
    local parts={}
    for _,f in ipairs(type(schema)=="table" and schema.fields or {}) do
        if LISTKIND[f.kind] then parts[#parts+1]=f.name.."="..f.name end
    end
    if #parts==0 then return nil end
    def={{table.concat(parts," ")}}
    E.TYPES[kind]=def
    return def
end
-- Every list field of a type that no group reads (checked by the tests).
function E.missing(kind,schema)
    local def,known,out=E.TYPES[kind],{},{}
    for _,g in ipairs(def or {}) do for _,c in ipairs(columns(g)) do known[c[1]]=true end end
    for _,f in ipairs(schema.fields) do if LISTKIND[f.kind] and not known[f.name] and not E.packed(kind) then out[#out+1]=f.name end end
    return out
end
-- Field table {name={type,unit}} of one group: the single values of the row plus the entry.
function E.fields(group,schema,scalars)
    local out={}
    for k,v in pairs(scalars) do out[k]=v end
    local kinds={}
    for _,f in ipairs(type(schema)=="table" and schema.fields or {}) do kinds[f.name]=LISTKIND[f.kind] end
    for _,c in ipairs(columns(group)) do
        out[c[2]]=c[3] and KIND[c[3]] or {kinds[c[1]] or "text"}
        if c[3]=="l" then out.item,out.itemID={"text"},{"int"} end
    end
    for name,t in tostring(group.also or ""):gmatch("(%w+):(%w+)") do out[name]={t} end
    out.entry,out.current={"int"},{"bool"}
    return out
end

-- Names of things the game only numbers, asked once each; nil where the client does not know them.
local names={}
local function nameOf(what,id)
    local key=what..tostring(id)
    if names[key]==nil then
        local name
        if what=="faction" then
            local R=C_Reputation
            local ok,d=pcall(function() return R and R.GetFactionDataByID and R.GetFactionDataByID(tonumber(id)) end)
            name=ok and type(d)=="table" and d.name
        elseif what=="currency" then
            local C=C_CurrencyInfo
            local ok,d=pcall(function() return C and C.GetCurrencyInfo and tonumber(id) and C.GetCurrencyInfo(tonumber(id)) end)
            name=ok and type(d)=="table" and d.name
        end
        names[key]=type(name)=="string" and name~="" and name or false
    end
    return names[key] or nil
end
-- word for one entry of progress.list / progress.change
function E.progressName(list,key)
    if list=="faction" or list=="currency" then return nameOf(list,key) end
    if list=="durability" then return ns.WorkspaceProvider.keyLabel("slot",tonumber(key),ns.Locale and ns.Locale.lang and ns.Locale.lang() or "de") end
    return key
end
local SPECIAL={
    lockouts=function(rec)
        local killed,total=tostring(rec.progress or ""):match("^(%d+)/(%d+)$")
        rec.bossesKilled,rec.bosses=tonumber(killed),tonumber(total)
    end,
    guids=function(rec)
        if type(rec.guid)~="string" then return end
        local what,id=rec.guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
        if what=="GameObject" then rec.objectId=tonumber(id) elseif what then rec.npc=tonumber(id) end
    end,
    -- recorded as whole numbers (0..10000), like every other place 0..1 here
    places=function(rec)
        rec.x=type(rec.x)=="number" and rec.x>=0 and rec.x/10000 or nil
        rec.y=type(rec.y)=="number" and rec.y>=0 and rec.y/10000 or nil
    end,
    progress=function(rec)
        rec.name=E.progressName(rec.list,rec.key) or rec.key
    end,
}

-- "current": the rows of the newest snapshot. state: {[key]={part=,list={records}}} of one loaded source.
local loaded=setmetatable({},{__mode="k"}) -- by record list, so a list that is read again starts anew
function E.stateOf(list)
    local s=loaded[list]
    if not s then s={}; loaded[list]=s end
    return s
end
local function snapshot(state,key,part)
    local s=state[key]
    if not s or not (part and s.part and part>s.part) then
        for _,r in ipairs(s and s.list or {}) do r.current=false end
        s={list={}}; state[key]=s
    end
    s.part=part
    return s
end
-- Appends the entries of one journal row to list.
function E.decode(src,list,seq,fields,at,session,actor)
    if type(fields)~="table" then return end
    local def,group=src.entries,src.group
    local base={}
    for k,v in pairs(fields) do
        if type(v)~="table" and k~="t" and k~="seq" and k~="actor" and k~="session" then base[k]=v end
    end
    local key={tostring(actor)}
    for _,k in ipairs(def.key or {}) do key[#key+1]=tostring(fields[k]) end
    local s=snapshot(E.stateOf(list),table.concat(key,"\31"),tonumber(fields.part))
    local function put(i,when,entry)
        local rec={}
        for k,v in pairs(base) do rec[k]=v end
        for k,v in pairs(entry) do rec[k]=v end
        rec.t,rec.seq,rec.session,rec.actor,rec.entry,rec.current=when,seq,session,actor,i,true
        local fn=SPECIAL[def.special]
        if fn then fn(rec) end
        s.list[#s.list+1]=rec
        list[#list+1]=rec
    end
    if def.special=="crafts" then
        local N,i=ns.NoticeJournal,0
        base.data=nil
        if N and N.craftLines and type(fields.data)=="string" then
            N.craftLines(fields,at,function(when,line) i=i+1; put(i,when,line) end)
        end
        return
    end
    local cols,n=columns(group),0
    for _,c in ipairs(cols) do local v=fields[c[1]]; if type(v)=="table" then n=math.max(n,#v) end end
    for i=1,n do
        local entry={}
        for _,c in ipairs(cols) do
            local v=type(fields[c[1]])=="table" and fields[c[1]][i]
            if v==nil or v==false then -- shorter list: nothing known for this entry
            elseif c[3]=="b" then
                if v==true or v==1 then entry[c[2]]=true elseif v==0 then entry[c[2]]=false end
            else
                if v~="" then entry[c[2]]=v end
                if c[3]=="l" and type(v)=="string" then
                    entry.item,entry.itemID=v:match("|h%[(.-)%]|h"),tonumber(v:match("item:(%d+)"))
                end
            end
        end
        put(i,at,entry)
    end
end

-- Flat table text of the recorders ("{a=1,b.{x=2},1=z}") ------------------------------------------------
-- Returns {{key,value or nested list},…}, isList (entries numbered), or nil when the text is no table.
local function split(text)
    if type(text)~="string" or text:sub(1,1)~="{" or text:sub(-1)~="}" then return nil end
    local body,parts,depth,start,i=text:sub(2,-2),{},0,1,0
    while i<=#body do
        i=body:find("[{},]",i+1) or #body+1
        local c=body:sub(i,i)
        if c=="{" then depth=depth+1 elseif c=="}" then depth=depth-1
        elseif depth<=0 then
            if i>start then parts[#parts+1]=body:sub(start,i-1) end
            start=i+1
        end
    end
    return parts
end
function E.tree(text,depth)
    local parts=split(text)
    if not parts then return nil end
    depth=depth or 1
    local out,numbered={},#parts>0
    local long=parts[1] and tonumber(parts[1]:match("^n=(%d+)$"))
    if long and #parts>=long then -- a long list without names
        for i=2,#parts do
            local v=parts[i]
            out[i-1]={i-1,v:sub(1,1)=="{" and depth<E.MAX_DEPTH and E.tree(v,depth+1) or v}
        end
        out.list=true
        return out
    end
    for _,part in ipairs(parts) do
        local k,v=part:match("^([^=%.{},]+)=(.*)$")
        if not k then
            local k2,v2=part:match("^([^={},]+)%.({.*})$")
            if k2 then k,v=k2,depth<E.MAX_DEPTH and E.tree(v2,depth+1) or v2 end
        end
        if k then
            k=tonumber(k) or k
            if type(k)~="number" then numbered=false end
            out[#out+1]={k,v}
        elseif #out>0 and type(out[#out][2])=="string" then
            out[#out][2]=out[#out][2]..","..part -- a text with a comma in it
        end
    end
    out.list=numbered
    return out
end
-- Single values below a node as fn(path,text); lists are left to eachList.
function E.flatten(node,prefix,fn,depth)
    if (depth or 0)>=3 then return end
    for _,kv in ipairs(node) do
        local name=(prefix and prefix.."_" or "")..tostring(kv[1])
        if type(kv[2])=="table" then
            if not kv[2].list then E.flatten(kv[2],name,fn,(depth or 0)+1) end
        else fn(name,kv[2]) end
    end
end
-- Every list inside a node as fn(path,position,key,element,parent position)
function E.eachList(node,path,fn,parent)
    if node.list then
        for i,kv in ipairs(node) do
            fn(path,i,kv[1],kv[2],parent)
            if type(kv[2])=="table" then
                if kv[2].list then E.eachList(kv[2],path.."_"..kv[1],fn,i)
                else for _,sub in ipairs(kv[2]) do if type(sub[2])=="table" then E.eachList(sub[2],path.."_"..tostring(sub[1]),fn,i) end end end
            end
        end
    else
        for _,kv in ipairs(node) do if type(kv[2])=="table" then E.eachList(kv[2],path.."_"..tostring(kv[1]),fn,parent) end end
    end
end

-- What the documentation says about table answers (Journal/ClientStructs.lua), as static fields -------------
local TYPES={n="number",b="bool",t="text"}
-- R4-221: what a value of the game means (Journal/ClientMeaning.lua): unit, name of the fixed choice, whole share
local PLAIN={["$"]="copper",s="seconds",["%"]="ratio"}
local meanings={}
function E.meaning(owner,field)
    local CM=ns.ClientMeaning
    local known=meanings[owner]
    if not known then
        known={of=CM}
        for name,what in tostring(CM and CM.of[owner] or ""):gmatch("([^=,]+)=([^,]+)") do known[name]=what end
        meanings[owner]=known
    end
    local what=known[field]
    if not what or what=="t" then return nil end
    if PLAIN[what] then return PLAIN[what] end
    return nil,what
end
local function structFields(name,prefix,out,lists,depth)
    local CS=ns.ClientStructs
    local text=CS and CS.structs[name]
    if not text or depth>3 then return end
    for field,kind in text:gmatch("([^:,]+):([^,]+)") do
        local path=(prefix and prefix.."_" or "")..field
        local first=kind:sub(1,1)
        if first=="{" then structFields(kind:sub(2),path,out,lists,depth+1)
        elseif first=="[" then lists[#lists+1]={path,kind:sub(2)}
        else
            local unit,choice=E.meaning(name,field)
            out[path]={TYPES[kind] or "text",unit,choice}
        end
    end
end
-- id "c:<query>" or "e:<EVENT>": fields of the table values, and the fields of their list entries (nil = no list).
function E.shape(id)
    local CS=ns.ClientStructs
    local fields,entries,lists={},nil,{}
    for value,kind in tostring(CS and CS.shapes[id] or ""):gmatch("([^:,]+):([^,]+)") do
        if kind:sub(1,1)=="{" then structFields(kind:sub(2),value,fields,lists,1)
        else lists[#lists+1]={value,kind:sub(2)} end
    end
    local i=1
    while lists[i] and i<=40 do
        entries=entries or {}
        local kind=lists[i][2]
        if TYPES[kind] then entries.value=entries.value or {TYPES[kind]}
        else structFields(kind,nil,entries,lists,1) end
        i=i+1
    end
    return fields,entries
end
-- Names of an old query without documentation: {{name,kind},…} or nil.
function E.oldNames(query)
    local text=ns.ClientStructs and ns.ClientStructs.names[query]
    if not text then return nil end
    local out={}
    for name,kind in text:gmatch("([^:,]+):(%a)") do out[#out+1]={name,kind} end
    return out
end
