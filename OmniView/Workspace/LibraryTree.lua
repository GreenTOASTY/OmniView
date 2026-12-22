local _,ns=...
-- QA-090 (owner 16.12.2026): the building blocks of the library as classic nested menus. The tree follows the
-- data set catalog (category > sub category > data set > value) and starts directly with the categories;
-- ready-made blocks such as "Kills" sit at the top of the category their data comes from. Game events and
-- game states follow as their own branches.
-- node: {key,label,tip,count,nodes={...},entries={...}}
local L={}
ns.WorkspaceLibraryTree=L

-- Sources without a recorded type of their own (combat log, Companion results, own time spans).
local HOME={activity="world.time",intervals="world.time",span_time="world.time",farm_values="economy.prices",
    combat_damage="combat.encounters",combat_events="combat.encounters",combat_deaths="combat.kills",
    combat_sessions="combat.encounters",combat_minutes="combat.encounters",combat_group="combat.encounters"}
-- Catalog category a source reads from; derived sources use the first recorded type behind them.
function L.category(source)
    local P,C=ns.WorkspaceProvider,ns.Catalog
    local src=P.sources[source]
    if not (src and C) then return nil end
    if src.category then return src.category end
    for _,kind in ipairs(src.types or {}) do
        local t=C.types[(kind:gsub("@%d+$",""))]
        if t then return t.category end
    end
    return HOME[source]
end
-- Top category ("combat" of "combat.kills")
function L.top(source)
    local id=L.category(source)
    local path=id and ns.Catalog.path(id)
    return path and (path[2] or path[1])
end

local function byLabel(a,b)
    if a.label~=b.label then return a.label<b.label end
    return a.key<b.key
end
local function newNode(key,label,tip) return {key=key,label=label,tip=tip,count=0,nodes={},entries={}} end
local OTHER={de="Sonstiges",en="Other"}
local GENERIC_TIP={
    ev={"Jedes Ereignis, das das Spiel gemeldet hat, mit allen mitgelieferten Werten. Die Namen stammen vom Spiel selbst und sind englisch.",
        "Every event the game reported, with all delivered values. The names come from the game itself."},
    st={"Alles, was OmniView beim Spiel abgefragt hat, mit allen Antworten. Die Namen stammen vom Spiel selbst und sind englisch.",
        "Everything OmniView asked the game about, with all answers. The names come from the game itself."},
}
-- blocks: entries of the ready-made blocks, fields: Spec.rawFields()
function L.build(blocks,fields,lang)
    local P,C=ns.WorkspaceProvider,ns.Catalog
    local i=lang=="en" and 2 or 1
    local nodes,roots={}, {}
    local function categoryNode(id)
        local cat=C.categories[id]
        if not cat or id=="all" then id="other" end
        if nodes[id] then return nodes[id] end
        local node
        if id=="other" then node=newNode("cat:other",OTHER[i==2 and "en" or "de"])
        else node=newNode("cat:"..id,cat[i==2 and "en" or "de"],cat[i==2 and "descEn" or "descDe"]) end
        nodes[id]=node
        local parent=cat and cat.parent
        if id~="other" and parent and parent~="all" then
            local p=categoryNode(parent); p.nodes[#p.nodes+1]=node
        else roots[#roots+1]=node end
        node.order=id
        return node
    end
    -- R4-238: the ready-made templates stand together at the very top, one folder per topic
    local kit=ns.WorkspaceTemplates
    local own=kit and newNode("templates",i==2 and "Templates" or "Vorlagen",
        i==2 and "Ready-made displays, each in a form of its own. Each can be changed and taken apart."
        or "Fertige Anzeigen, jede mit eigener Form. Jede lässt sich ändern und zerlegen.")
    local topics={}
    if own then
        own.order="#templates"
        for n,topic in ipairs(kit.TOPICS) do
            local node=newNode("templates:"..topic.id,topic[i==2 and "en" or "de"],topic.about[i])
            node.order="#t"..n
            for _,id in ipairs(topic.ids) do topics[id]=node end
            own.nodes[n]=node
        end
    end
    for _,e in ipairs(blocks) do
        local node=own and e.origin=="builtin" and kit.IDS[e.def.id] and (topics[e.def.id] or own)
            or categoryNode(L.category(ns.WorkspaceSpec.sourceOf(e.def) or "") or "other")
        node.entries[#node.entries+1]=e
    end
    local filled=own and #own.entries>0
    for _,node in pairs(topics) do filled=filled or #node.entries>0 end
    if filled then roots[#roots+1]=own end
    local sources={}
    local function sourceNode(source)
        local node=sources[source]
        if node then return node end
        local src=P.sources[source]
        if src.generic then
            local rootKey="gen:"..src.generic
            local root=nodes[rootKey]
            if not root then
                root=newNode(rootKey,P.GENERIC_GROUPS[src.generic][i],GENERIC_TIP[src.generic][i])
                nodes[rootKey]=root; roots[#roots+1]=root; root.order="~"..src.generic
            end
            local system=(src.groupKey or ""):match("^%a+:(.*)$") or "Other"
            local systemKey=rootKey..":"..system
            local parent=nodes[systemKey]
            if not parent then
                local label=system
                if system=="Other" then label=src.generic=="st" and (i==2 and "Old queries" or "Alte Abfragen") or OTHER[i==2 and "en" or "de"] end
                parent=newNode(systemKey,label,root.tip); nodes[systemKey]=parent
                root.nodes[#root.nodes+1]=parent
            end
            node=newNode("src:"..source,(src.label[i]:gsub("^[^:]+: ","")),src.label[i].."\n"..src.genericName)
            parent.nodes[#parent.nodes+1]=node
        else
            local parent=categoryNode(src.category or "other")
            node=newNode("src:"..source,src.label[i],P.sourceTip(source,lang))
            parent.nodes[#parent.nodes+1]=node
        end
        sources[source]=node
        return node
    end
    for _,e in ipairs(fields) do
        local node=sourceNode(e.def.query.source)
        node.entries[#node.entries+1]=e
    end
    local rank={["#templates"]=0}
    for n=1,#(kit and kit.TOPICS or {}) do rank["#t"..n]=n end
    for n,id in ipairs(C.order) do rank[id]=n end
    local function finish(node)
        table.sort(node.nodes,function(a,b)
            local x,y=rank[a.order or ""],rank[b.order or ""]
            if x and y and x~=y then return x<y end
            if (x~=nil)~=(y~=nil) then return x~=nil end
            return byLabel(a,b)
        end)
        local count=#node.entries
        for _,n in ipairs(node.nodes) do count=count+finish(n) end
        node.count=count
        return count
    end
    local top=newNode("root","",nil)
    top.nodes=roots
    finish(top)
    for _,source in pairs(sources) do
        table.sort(source.entries,function(a,b)
            local x,y=P.fieldLabel(a.def.query.group,lang),P.fieldLabel(b.def.query.group,lang)
            if x~=y then return x<y end
            return a.id<b.id
        end)
    end
    return top
end
-- Entries in display order that satisfy matches(e), at most limit after skipping offset; nodes without a
-- hit disappear. Returns the reduced tree and the number of all hits.
function L.filter(tree,matches,offset,limit)
    local seen=0
    local function walk(node)
        local out=newNode(node.key,node.label,node.tip)
        for _,e in ipairs(node.entries) do
            if matches(e) then
                seen=seen+1
                if seen>offset and seen<=offset+limit then out.entries[#out.entries+1]=e end
            end
        end
        out.count=#out.entries
        for _,n in ipairs(node.nodes) do
            local child=walk(n)
            if child.count>0 then out.nodes[#out.nodes+1]=child; out.count=out.count+child.count end
        end
        return out
    end
    return walk(tree),seen
end
