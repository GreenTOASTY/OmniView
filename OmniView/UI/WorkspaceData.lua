local _,ns=...
-- R4-201 (owner 20.12.2026): the data of an element by right click: which value, price, unit, calculation, grouping and
-- period. The look stays. What is possible is worked out by Workspace/Change.lua; this file only builds the menu. Long
-- lists are built when their sub menu opens (sub = function).
local S=ns.UI.Standalone
local C=ns.WorkspaceChange
local function T(key,...) return ns.Locale.get(key,...) end
local function lang() return ns.Locale.lang() end
local function mark(on,text) return (on and "» " or "   ")..text end

for l,list in pairs({
    de={DATA_SHOWS="Zeigt: %s",DATA_VALUE="Wert",DATA_PRICE="Preis",DATA_UNIT="Einheit",DATA_CALC="Berechnung",DATA_GROUP="Aufteilung",DATA_PERIOD="Zeitraum",
        DATA_FIELDS="Mehr aus denselben Daten",DATA_ALL="Alle Aufzeichnungen",DATA_COUNT="Anzahl: %s",DATA_DISTINCT="Verschiedene: %s",
        DATA_AUTO="Automatisch",DATA_FULL="Zahlen ausgeschrieben",DATA_SHORT="Zahlen gekürzt (12,5k)",DATA_CLOCK="Uhr (H:MM:SS)",
        DATA_U_gold="In Gold",DATA_U_silver="In Silber",DATA_U_copper="In Kupfer",DATA_U_seconds="In Sekunden",DATA_U_minutes="In Minuten",DATA_U_hours="In Stunden",DATA_U_days="In Tagen",
        DATA_U_yards="In Yards",DATA_U_meters="In Metern",DATA_U_km="In Kilometern",DATA_U_miles="In Meilen",
        DATA_DONE="Daten geändert: %s",DATA_PLAIN="Eine Farbe",DATA_SPEED="Nach Tempo färben",DATA_COMBAT="Kampf rot färben",
        DATA_PATH="Weg",DATA_FIGHTS="Kämpfe",DATA_GOLD="Gold",
        DATA_LIST="Feste Liste",DATA_LIST_NEW="Liste anlegen …",DATA_LIST_EDIT="Liste bearbeiten …",DATA_LIST_open="Nur Offenes zeigen",DATA_LIST_done="Nur Erledigtes zeigen",DATA_LIST_all="Alles zeigen",DATA_LIST_OFF="Liste entfernen",
        DATA_LIST_HINT="Eine Zeile je Eintrag: Kennung; Name; Bereich. Name und Bereich dürfen fehlen. Höchstens %d Zeilen.",
        TIP_DATA_LIST="Du legst fest, was vorkommen soll, zum Beispiel alle Bosse eines Dungeons. Das Element zeigt dann auch, was im Zeitraum noch fehlt.",
        DATA_CLICK="Klick auf eine Zeile",DATA_CLICK_mark="Hebt sie nur hier hervor",DATA_CLICK_page="Filtert die ganze Seite danach",
        TIP_DATA_CLICK="Was passiert, wenn du eine Zeile, einen Balken oder ein Kreisstück anklickst. Ein zweiter Klick hebt es wieder auf.",
        TIP_DATA_SHOWS="Das zeigt dieses Element gerade.",
        TIP_DATA_VALUE="Wähle einen anderen Wert. Farben, Form und Größe bleiben, die Überschrift passt sich an.",
        TIP_DATA_PRICE="Zu welchem Preis Gegenstände in Gold umgerechnet werden.",
        TIP_DATA_UNIT="Wie Zahlen geschrieben werden. Die Daten selbst ändern sich nicht.",
        TIP_DATA_CALC="Summe, Durchschnitt, größter Wert und mehr.",
        TIP_DATA_GROUP="Wonach die Werte aufgeteilt werden, zum Beispiel je Tag oder je Gebiet.",
        TIP_DATA_PERIOD="Aus welchem Zeitraum die Daten stammen."},
    en={DATA_SHOWS="Shows: %s",DATA_VALUE="Value",DATA_PRICE="Price",DATA_UNIT="Unit",DATA_CALC="Calculation",DATA_GROUP="Split by",DATA_PERIOD="Period",
        DATA_CLICK="Click on a row",DATA_CLICK_mark="Only highlights it here",DATA_CLICK_page="Filters the whole page by it",
        TIP_DATA_CLICK="What happens when you click a row, a bar or a slice. A second click takes it back.",
        DATA_FIELDS="More from the same data",DATA_ALL="All recordings",DATA_COUNT="Count: %s",DATA_DISTINCT="Different: %s",
        DATA_AUTO="Automatic",DATA_FULL="Numbers in full",DATA_SHORT="Numbers in short (12.5k)",DATA_CLOCK="Clock (H:MM:SS)",
        DATA_U_gold="In gold",DATA_U_silver="In silver",DATA_U_copper="In copper",DATA_U_seconds="In seconds",DATA_U_minutes="In minutes",DATA_U_hours="In hours",DATA_U_days="In days",
        DATA_U_yards="In yards",DATA_U_meters="In metres",DATA_U_km="In kilometres",DATA_U_miles="In miles",
        DATA_DONE="Data changed: %s",DATA_PLAIN="One colour",DATA_SPEED="Colour by speed",DATA_COMBAT="Combat in red",
        DATA_PATH="Trail",DATA_FIGHTS="Fights",DATA_GOLD="Gold",
        DATA_LIST="Fixed list",DATA_LIST_NEW="Create a list …",DATA_LIST_EDIT="Edit the list …",DATA_LIST_open="Show only what is open",DATA_LIST_done="Show only what is done",DATA_LIST_all="Show everything",DATA_LIST_OFF="Remove the list",
        DATA_LIST_HINT="One line per entry: ID; name; part. Name and part may be left out. At most %d lines.",
        TIP_DATA_LIST="You decide what should be there, for example every boss of a dungeon. The element then also shows what is still missing in the period.",
        TIP_DATA_SHOWS="What this element shows right now.",
        TIP_DATA_VALUE="Choose another value. Colours, shape and size stay, the title follows.",
        TIP_DATA_PRICE="The price used to turn items into gold.",
        TIP_DATA_UNIT="How numbers are written. The data itself does not change.",
        TIP_DATA_CALC="Total, average, largest value and more.",
        TIP_DATA_GROUP="What the values are split by, for example by day or by zone.",
        TIP_DATA_PERIOD="The time the data come from."},
}) do for key,text in pairs(list) do ns.Locale.TEXT[l][key]=text end end

-- Where the definition of a card is kept: the element of the workspace, or a HUD display with its own copy.
local function unlinked(card)
    local entry=rawget(card,"hudEntry")
    return entry and not S.hudLink(entry) and entry or nil
end
function S.StoreData(card,t,change,retitle)
    local Spec=ns.WorkspaceSpec
    local item,def=card.item,rawget(card,"def")
    local entry=unlinked(card)
    local alone=#C.targets(def)==1
    local function edit(draft)
        if change(draft,t)==false then return false end
        if retitle and alone then
            local now=C.targets(draft)[1]
            draft.title=now and C.title(draft,now,lang()) or draft.title
        end
    end
    local clean,errors
    if entry or def.canvas then
        local draft=Spec.export(def,lang())
        draft.omniview=Spec.FORMAT2
        if edit(draft)==false then return nil end
        if entry then
            clean,errors=Spec.validate(draft)
            if clean then entry.def=clean end
        else clean,errors=Spec.editPiece(item,t.piece,function(piece)
                local from=draft.canvas.items[t.piece]
                for k in pairs(piece) do piece[k]=nil end
                for k,v in pairs(from) do piece[k]=v end
            end)
        end
    else
        local refused
        clean,errors=Spec.editPlacement(item,lang(),function(draft) refused=edit(draft)==false end)
        if refused then return nil end
    end
    if not clean then S.SetFooter(errors and S.errorText(errors[1]) or T("CONTENT_INVALID")); return nil end
    card.def=clean
    -- a filter of this element that the new data do not know would hide everything
    if type(item.where)=="table" then
        local keep={}
        for _,c in ipairs(item.where) do if Spec.checkWhere(clean,{c}) then keep[#keep+1]=c end end
        item.where=#keep>0 and keep or nil
    end
    local now
    for _,x in ipairs(C.targets(clean)) do if x.piece==t.piece and x.value==t.value and x.layer==t.layer then now=now or x end end
    S.RefreshBehavior()
    S.SetFooter(T("DATA_DONE",now and C.words(clean,now,lang()) or ""))
    return clean
end

-- one choice, offered only when the engine accepts it
local function choice(card,t,label,change,on,retitle)
    if not C.try(card.def,t,change) then return nil end
    return {mark(on,label),function() S.StoreData(card,t,change,retitle) end}
end
local function push(list,e) if e then list[#list+1]=e end end

local function fieldEntries(card,t,source)
    local P,Q=ns.WorkspaceProvider,ns.WorkspaceQuery
    local fields=Q.sourceFields(source) or {}
    local out={}
    push(out,choice(card,t,T("DATA_COUNT",P.recordNoun(source,lang())),C.value({source=source}),false,true))
    for _,topic in ipairs(P.fieldTree(source,lang(),nil,fields)) do
        local list={}
        for _,f in ipairs(topic[2]) do
            local kind=fields[f] and fields[f][1]
            local name=P.fieldLabel(f,lang())
            if kind=="int" or kind=="number" then
                push(list,choice(card,t,name,C.value({source=source,measure={agg="sum",field=f}}),false,true))
            else push(list,choice(card,t,T("DATA_DISTINCT",name),C.value({source=source,measure={agg="distinct",field=f}}),false,true)) end
        end
        if #list>0 then
            if topic[1] then out[#out+1]={topic[1],nil,true,sub=list} else for _,e in ipairs(list) do out[#out+1]=e end end
        end
    end
    return out
end
local function valueEntries(card,t)
    local P,Simple=ns.WorkspaceProvider,ns.WorkspaceSimple
    local q=C.get(card.def,t)
    local now=select(2,C.valueName(card.def,t,lang()))
    local out={}
    for _,topic in ipairs(Simple.TOPICS) do
        local list={}
        for _,v in ipairs(Simple.VALUES) do
            if v.topic==topic.id then push(list,choice(card,t,Simple.name(v,lang()),C.value(v.query),now==v,true)) end
        end
        if #list>0 then out[#out+1]={mark(now and now.topic==topic.id,Simple.name(topic,lang())),nil,true,sub=list} end
    end
    out[#out+1]={T("DATA_FIELDS"),nil,true,sub=function() return fieldEntries(card,t,q.source) end,line=true}
    out[#out+1]={T("DATA_ALL"),nil,true,sub=function()
        local list={}
        for id,src in pairs(P.sources) do
            if id~="span_time" and id~="combat_time" and not (src.hidden) and src.label then
                list[#list+1]={src.label[lang()=="en" and 2 or 1],nil,true,source=id,sub=function() return fieldEntries(card,t,id) end}
            end
        end
        table.sort(list,function(a,b) if a[1]~=b[1] then return a[1]<b[1] end return a.source<b.source end)
        return S.SourceTree(list)
    end}
    return out
end
local function calcEntries(card,t)
    local out={}
    local now=C.calcOf(card.def,t)
    for _,c in ipairs(C.CALC) do push(out,choice(card,t,lang()=="en" and c.en or c.de,C.calc(c.id),now==c.id,true)) end
    return out
end
local function groupEntries(card,t)
    local P,Q=ns.WorkspaceProvider,ns.WorkspaceQuery
    local q=C.get(card.def,t)
    local out,times,used={},{},{}
    for _,g in ipairs(P.TIME_FIELDS) do push(times,choice(card,t,C.groupName(g,q.source,lang()),C.group(g),q.group==g,true)) end
    for _,per in ipairs(ns.WorkspaceSimple.PER) do
        if per.kind=="group" then
            for _,g in ipairs(per.bySource and per.bySource[q.source] and {per.bySource[q.source]} or per.keys) do
                local time=false
                for _,x in ipairs(P.TIME_FIELDS) do time=time or x==g end
                if not time and not used[g] then
                    local e=choice(card,t,C.groupName(g,q.source,lang()),C.group(g),q.group==g,true)
                    if e then used[g]=true; out[#out+1]=e end
                end
            end
        end
    end
    for i,e in ipairs(out) do if i==1 and #times>0 then e.line=true end times[#times+1]=e end
    local more={}
    for _,topic in ipairs(P.fieldTree(q.source,lang(),nil,Q.fields(q) or {})) do
        local list={}
        for _,f in ipairs(topic[2]) do
            if not used[f] then push(list,choice(card,t,P.fieldLabel(tostring(f):match("^link%d+%.(.+)$") or f,lang()),C.group(f),q.group==f,true)) end
        end
        if #list>0 then if topic[1] then more[#more+1]={topic[1],nil,true,sub=list} else for _,e in ipairs(list) do more[#more+1]=e end end end
    end
    if #more>0 then times[#times+1]={T("DATA_FIELDS"),nil,true,sub=more,line=true} end
    return times
end
local function priceEntries(card,t)
    local out={}
    local now=C.priceOf(C.get(card.def,t))
    for _,p in ipairs(C.PRICES) do push(out,choice(card,t,lang()=="en" and p.en or p.de,C.price(p.id),now==p.id)) end
    return out
end
-- How numbers are written belongs to the look of the element (paint), so it needs no copy of the component.
function S.UnitEntries(card,units)
    local item=card.item
    local style=S.StyleOf(rawget(card,"def"),item)
    local kinds={}
    for _,u in ipairs(units) do local k=C.kind(u); if k then kinds[k]=true end end
    if next(kinds)==nil then return {} end
    local function set(numbers,clock)
        item.paint=item.paint or {}
        item.paint.numbers=numbers
        if clock~=nil then item.paint.durationClock=clock end
        S.RefreshBehavior()
    end
    local out={}
    local scaled=style.numbers and C.SCALE[style.numbers]
    if kinds.money or kinds.time or kinds.distance then
        out[1]={mark(not (scaled and kinds[scaled[1]]) and not (kinds.time and style.durationClock),T("DATA_AUTO")),function() set("auto",style.durationClock and false or nil) end}
        for _,kind in ipairs({"money","time","distance"}) do if kinds[kind] then
            for _,id in ipairs(C.choices(kind)) do out[#out+1]={mark(style.numbers==id,T("DATA_U_"..id)),function() set(id,style.durationClock and kind=="time" and false or nil) end} end
            if kind=="time" then out[#out+1]={mark(style.durationClock==true,T("DATA_CLOCK")),function() set("auto",true) end} end
        end end
    end
    for i,short in ipairs({false,true}) do
        out[#out+1]={mark((style.shortNumbers==true)==short,T(short and "DATA_SHORT" or "DATA_FULL")),line=i==1 and #out>0 or nil,function()
            item.paint=item.paint or {}; item.paint.shortNumbers=short; S.RefreshBehavior()
        end}
    end
    return out
end
local function unitsOf(def,t)
    local Q=ns.WorkspaceQuery
    local out={}
    local function add(node,query)
        local u=query and Q.checkQuery(query) or node and Q.check(node,def.defs)
        if u then out[#out+1]=C.unit(node or {query=query},u) end
    end
    for _,x in ipairs(t and {t} or C.targets(def)) do
        if x.root then
            local node=def
            for _,k in ipairs(x.root) do node=node and node[k] end
            add(node)
        elseif x.form~="path" and x.form~="live" then
            local q=C.get(def,x)
            add(nil,q)
            if not x.piece and def.view=="boxplot" then add(nil,q) end
            local fields=Q.fields(q) or {}
            local f=not x.piece and (def.view=="scatter" and def.axes and fields[def.axes.y] or def.view=="histogram" and type(q.group)=="table" and fields[q.group.field])
            if f then out[#out+1]=f[2] or "number" end
        end
    end
    if def.view=="timer" then out[#out+1]="seconds" end
    return out
end
S.DataUnits=unitsOf
-- Period: the element has one for everything; a measurement with a period of its own gets it changed right there.
local PERIODS={{false,"B_RANGE_WS"},{"session","RANGE_SESSION"},{"today","RANGE_TODAY"},{"yesterday","RANGE_YESTERDAY"},{"calweek","RANGE_CALWEEK"},
    {"lastweek","RANGE_LASTWEEK"},{"week","RANGE_WEEK"},{"month","RANGE_MONTH"},{"lastmonth","RANGE_LASTMONTH"},{"reset","RANGE_RESET"},{"weekreset","RANGE_WEEKRESET"},{"days30","RANGE_30"},{"all","RANGE_ALL"}}
local function periodEntries(card,t)
    local Spec=ns.WorkspaceSpec
    local item,def=card.item,card.def
    local own=t and C.ownPeriod(def,t)
    local function same(a,b) return type(a)=="table" and type(b)=="table" and ns.WorkspaceQuery.serialize(a)==ns.WorkspaceQuery.serialize(b) end
    local out={}
    for _,p in ipairs(PERIODS) do
        local range=p[1] and Spec.ITEM_RANGES[p[1]] or nil
        if own then push(out,choice(card,t,T(p[1] and p[2] or "DATA_AUTO"),C.period(range),same(own,range)))
        else
            local on
            if item.range~=nil then on=item.range==p[1] elseif def.range then on=same(def.range,range) else on=not p[1] end
            out[#out+1]={mark(on,T(p[2])),function()
                -- a component with its own period follows the workspace only when that period goes
                if not p[1] and def.range then S.StoreData(card,t or {},function(draft) draft.range=nil end) end
                item.range=p[1] or nil
                S.RefreshBehavior()
            end}
        end
    end
    if not own and not rawget(card,"projection") and card.index then
        out[#out+1]={T("RANGE_CUSTOM").." …",function() S.OpenItemDates(card.index) end}
    end
    return out
end
local function livePieces(card,t)
    local out={}
    for _,k in ipairs({{"path","DATA_PATH"},{"combat","DATA_FIGHTS"},{"gold","DATA_GOLD"}}) do
        local on=card.def.liveMap[k[1]]==true
        push(out,choice(card,t,T(k[2]),function(draft,x)
            local live=C.get(draft,x)
            live[k[1]]=not on or nil
        end,on))
    end
    return out
end
local function pathEntries(card,t)
    local layer=card.def.mapLayers[t.layer]
    local out={}
    for _,v in ipairs({{nil,"DATA_PLAIN"},{"speed","DATA_SPEED"},{"combat","DATA_COMBAT"}}) do
        push(out,choice(card,t,T(v[2]),function(draft,x) draft.mapLayers[x.layer].value=v[1] end,layer.value==v[1]))
    end
    return out
end
local function add(list,key,entries,more)
    if type(entries)=="table" and #entries==0 then return end
    local e={T(key),nil,true,sub=entries,tip=ns.Locale.tip(key),key=key,topic="data"}
    for k,v in pairs(more or {}) do e[k]=v end
    list[#list+1]=e
end
-- R4-234: what should be there. A new list starts with the keys the element shows right now, with their names.
function S.ParseList(text,number)
    local rows={}
    for line in tostring(text or ""):gmatch("[^\r\n]+") do
        local cells={}
        for cell in (line:gsub("\t",";")..";"):gmatch("(.-);") do cells[#cells+1]=cell:match("^%s*(.-)%s*$") end
        local key=cells[1]
        if key and key~="" then
            if number then key=tonumber(key) or key end
            local name,part=cells[2]~="" and cells[2] or nil,cells[3]~="" and cells[3] or nil
            rows[#rows+1]={key,name or part and tostring(key) or nil,part}
        end
    end
    return rows
end
local function listEntries(card,t)
    local P,Q=ns.WorkspaceProvider,ns.WorkspaceQuery
    local q=C.get(card.def,t)
    local list=q.list
    local kind=(Q.fields(q)[q.group] or {})[1]
    local function edit()
        local lines={}
        local rows=list and list.rows
        if not rows then
            rows={}
            local plain=ns.WorkspaceSpec.copy(q)
            plain.limit=Q.MAX_LIST
            for i,row in ipairs(Q.run(plain,card.def.range or {last="all"}).rows or {}) do
                rows[i]={row.key,P.keyLabel(q.group,row.key,lang(),q.source)}
            end
        end
        for i,row in ipairs(rows) do lines[i]=table.concat({tostring(row[1]),row[2],row[3]},"; ") end
        S.OpenTextDialog(T("DATA_LIST"),T("DATA_LIST_HINT",Q.MAX_LIST),table.concat(lines,"\n"),function(value)
            local new=S.ParseList(value,kind=="int" or kind=="number")
            return S.StoreData(card,t,function(draft,x)
                C.get(draft,x).list=#new>0 and {rows=new,show=list and list.show or nil,part=list and list.part or nil} or nil
            end)
        end)
    end
    local out={{T(list and "DATA_LIST_EDIT" or "DATA_LIST_NEW"),edit}}
    if list then
        for _,show in ipairs({"open","done","all"}) do
            push(out,choice(card,t,T("DATA_LIST_"..show),function(draft,x) C.get(draft,x).list.show=show end,(list.show or "open")==show))
        end
        out[#out+1]={T("DATA_LIST_OFF"),function() S.StoreData(card,t,function(draft,x) C.get(draft,x).list=nil end) end}
    end
    return out
end
local function targetEntries(card,t)
    local def=card.def
    local list={}
    if t.form=="live" then add(list,"DATA_VALUE",livePieces(card,t)); return list end
    if t.form=="path" then add(list,"DATA_VALUE",pathEntries(card,t))
    else
        local q=C.get(def,t)
        add(list,"DATA_VALUE",function() return valueEntries(card,t) end)
        if C.priceOf(q) then add(list,"DATA_PRICE",priceEntries(card,t)) end
        if t.piece or not ((def.view=="map" and def.query) or def.view=="timeline" or def.view=="scatter") then add(list,"DATA_CALC",calcEntries(card,t)) end
        if t.form=="query" and q.group~=nil and not (def.view=="histogram" and not t.piece) then add(list,"DATA_GROUP",function() return groupEntries(card,t) end) end
        if t.form=="query" and type(q.group)=="string" and C.try(def,t,function(draft,x) C.get(draft,x).list={rows={{"1"}}} end) then add(list,"DATA_LIST",listEntries(card,t)) end
    end
    if C.ownPeriod(def,t) then add(list,"DATA_PERIOD",periodEntries(card,t)) end
    return list
end
-- piece: only this piece of a free surface; value: only this further number
function S.DataEntries(card,piece,value)
    local def,item=rawget(card,"def"),rawget(card,"item")
    if not def or type(item)~="table" or def.view=="model" then return {} end
    local targets={}
    for _,t in ipairs(C.targets(def)) do if (not piece or t.piece==piece) and (not value or t.value==value) then targets[#targets+1]=t end end
    local list={}
    if #targets==1 then
        list[1]={T("DATA_SHOWS",C.words(def,targets[1],lang())),nil,false,tip=ns.Locale.tip("DATA_SHOWS"),topic="data"}
        for _,e in ipairs(targetEntries(card,targets[1])) do list[#list+1]=e end
    else
        for i,t in ipairs(targets) do
            list[#list+1]={i..". "..C.words(def,t,lang()),nil,true,topic="data",tip=ns.Locale.tip("DATA_VALUE"),sub=function() return targetEntries(card,t) end}
        end
    end
    add(list,"DATA_UNIT",S.UnitEntries(card,unitsOf(def,(piece or value) and targets[1])))
    -- R4-246: whether a click filters the page is the player's choice for each element
    local link=def.interaction
    if not piece and not value and not (link and link.send) and ns.WorkspaceConditions.binding({page=true},def) and def.view~="canvas" then
        local function set(page)
            return function()
                local new={}
                for k,v in pairs(link or {}) do new[k]=v end
                new.page=page or nil
                if ns.WorkspaceSpec.setBehavior(item,{visible=def.visible,rules=def.rules,interaction=next(new) and new or nil},lang()) then
                    local ws=S.activeWorkspace()
                    if ws then ws.select=nil end
                    S.marked[item]=nil
                    S.RefreshBehavior()
                end
            end
        end
        local on=link and link.page
        add(list,"DATA_CLICK",{{mark(not on,T("DATA_CLICK_mark")),set(false)},{mark(on,T("DATA_CLICK_page")),set(true)}})
    end
    if not piece and not value and (#targets>0) and not (#targets==1 and C.ownPeriod(def,targets[1])) then add(list,"DATA_PERIOD",periodEntries(card)) end
    return list
end
