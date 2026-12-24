local _,ns=...
-- R4-201 (owner 20.12.2026): change what an element shows without touching its look. One place for every kind of
-- element: number, list, table, ring, bars, line, timeline, histogram, box plot, scatter plot, flows, network, all maps
-- and every piece of a free surface. A target is one measurement inside a definition; each choice is tried on a small
-- copy first, so only what the engine accepts is ever offered. Pure, no game calls.
local M={DISTANCE={yards=true,mountedYards=true}}
ns.WorkspaceChange=M

local function copy(v) return ns.WorkspaceSpec.copy(v) end
local function en(lang) return lang=="en" end
local function same(a,b)
    if type(a)~=type(b) then return false end
    if type(a)~="table" then return a==b end
    for k,v in pairs(a) do if not same(v,b[k]) then return false end end
    for k in pairs(b) do if a[k]==nil then return false end end
    return true
end
local function at(node,path) for _,k in ipairs(path) do node=type(node)=="table" and node[k] or nil end return node end
local function joined(path,...)
    local out={}
    for i,k in ipairs(path) do out[i]=k end
    for _,k in ipairs({...}) do out[#out+1]=k end
    return out
end

-- Units ------------------------------------------------------------------------------------------------------
M.NUMBERS={auto=true,gold=true,silver=true,copper=true,seconds=true,minutes=true,hours=true,days=true,
    yards=true,meters=true,km=true,miles=true}
local SCALE={gold={"money",10000},silver={"money",100},copper={"money",1},
    seconds={"time",1," s"},minutes={"time",60," min"},hours={"time",3600," h"},days={"time",86400," d"},
    yards={"distance",1," yd"},meters={"distance",1/0.9144," m"},km={"distance",1000/0.9144," km"},miles={"distance",1760," mi"}}
M.SCALE=SCALE
local KIND={copper="money",["copper/h"]="money",["copper/count"]="money",seconds="time",yards="distance",["yards/h"]="distance",
    count="number",number="number",xp="number",["xp/h"]="number",["count/h"]="number",["xp/count"]="number"}
local CHOICES={money={"gold","silver","copper"},time={"seconds","minutes","hours","days"},distance={"yards","meters","km","miles"}}
function M.kind(unit) return KIND[unit] end
function M.choices(kind) return CHOICES[kind] or {} end
-- the scale a style asks for, if it belongs to this unit
function M.scale(unit,style)
    local s=style and SCALE[style.numbers]
    return s and s[1]==KIND[unit] and s or nil
end
-- 12.5 -> "12,5"; as many places as help, never more than two
function M.decimal(v)
    local L=ns.Locale
    local a=math.abs(v)
    local places=a<10 and 2 or a<1000 and 1 or 0
    if places==0 then return L.number(v) end
    local p=10^places
    local n=math.floor(a*p+0.5)/p
    local whole=math.floor(n)
    local rest=string.format("%."..places.."f",n-whole):sub(3):gsub("0+$","")
    return (v<0 and n>0 and "-" or "")..L.number(whole)..(rest~="" and (L.lang()=="de" and "," or ".")..rest or "")
end
-- distances are plain numbers in the engine; only their writing has units
local function measured(node,depth)
    if type(node)~="table" or (depth or 0)>12 then return nil end
    if node.query then
        local m=node.query.measure
        local f=m and (m.field or type(m.of)=="table" and m.of.field)
        if f then f=tostring(f):match("^link%d+%.(.+)$") or f end
        return f and M.DISTANCE[f] and m.agg~="count" and m.agg~="distinct" and m.agg~="variance"
            and not (type(m.of)=="table" and (m.of.agg=="count" or m.of.agg=="distinct")) and "yards" or nil
    end
    local a=node.args
    if node.op=="per_hour" then return measured(a and a[1],(depth or 0)+1)=="yards" and "yards/h" or nil end
    if node.op=="add" or node.op=="sub" or node.op=="min" or node.op=="max" then
        local x,y=measured(a and a[1],(depth or 0)+1),measured(a and a[2],(depth or 0)+1)
        return x==y and x or nil
    end
    if node.op=="neg" or node.op=="abs" or node.op=="round" or node.op=="floor" or node.op=="ceil" then return measured(a and a[1],(depth or 0)+1) end
end
function M.unit(node,unit)
    if unit~="number" then return unit end
    return measured(node) or unit
end

-- Targets ----------------------------------------------------------------------------------------------------
-- {path=way to the query, owner=way to what carries it, form="formula"|"query"|"flow"|"layer"|"path"|"live", piece, value}
function M.targets(def)
    local out={}
    local function add(t) out[#out+1]=t end
    local function formula(node,path,owner,more)
        if type(node)~="table" or #path>40 then return end
        if node.query then
            local t={path=joined(path,"query"),owner=owner,form="formula",root=more.root}
            for k,v in pairs(more) do t[k]=v end
            add(t); return
        end
        if node.switch then
            formula(node.default,joined(path,"default"),owner,more)
            local keys={}
            for k in pairs(type(node.cases)=="table" and node.cases or {}) do keys[#keys+1]=k end
            table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
            for _,k in ipairs(keys) do formula(node.cases[k],joined(path,"cases",k),owner,more) end
        end
        for i,a in ipairs(type(node.args)=="table" and node.args or {}) do formula(a,joined(path,"args",i),owner,more) end
    end
    if type(def)~="table" then return out end
    if def.formula then
        formula(def.formula,{"formula"},{},{root={"formula"}})
        local names={}
        for k in pairs(def.defs or {}) do names[#names+1]=k end
        table.sort(names)
        for _,k in ipairs(names) do formula(def.defs[k],{"defs",k},{},{root={"defs",k},part=true}) end
    end
    if def.query then add({path={"query"},owner={},form="query"}) end
    for i in ipairs(def.flows or {}) do add({path={"flows",i,"query"},owner={"flows",i},form="flow"}) end
    for i,layer in ipairs(def.mapLayers or {}) do
        if layer.query or layer.kind=="path" then add({path={"mapLayers",i,"query"},owner={"mapLayers",i},form=layer.kind=="path" and "path" or "layer",layer=i}) end
    end
    if def.liveMap then add({path={"liveMap"},owner={},form="live"}) end
    for i,v in ipairs(def.parts and def.parts.values or {}) do
        formula(v.formula,{"parts","values",i,"formula"},{"parts","values",i},{root={"parts","values",i,"formula"},value=i})
    end
    for i,p in ipairs(def.canvas and def.canvas.items or {}) do
        local base={"canvas","items",i}
        if p.formula then formula(p.formula,joined(base,"formula"),base,{root=joined(base,"formula"),piece=i}) end
        if p.query then add({path=joined(base,"query"),owner=base,form="query",piece=i}) end
        for s,line in ipairs(p.series or {}) do
            formula(line.formula,joined(base,"series",s,"formula"),joined(base,"series",s),{root=joined(base,"series",s,"formula"),piece=i,series=s})
        end
        for s,part in ipairs(p.type=="stack" and p.parts or {}) do
            formula(part.formula,joined(base,"parts",s,"formula"),joined(base,"parts",s),{root=joined(base,"parts",s,"formula"),piece=i,series=s})
        end
        for c,col in ipairs(p.type=="table" and p.columns or {}) do
            if col.formula then formula(col.formula,joined(base,"columns",c,"formula"),joined(base,"columns",c),
                {root=joined(base,"columns",c,"formula"),piece=i,column=c}) end
            if type(col.bar)=="table" then formula(col.bar,joined(base,"columns",c,"bar"),joined(base,"columns",c),
                {root=joined(base,"columns",c,"bar"),piece=i,column=c}) end
        end
    end
    return out
end
function M.get(def,t) return at(def,t.path) end

-- A small copy with only this target; nil when the target needs the rest of the element (shared controls).
local function small(def,t)
    local S=ns.WorkspaceSpec
    local out={omniview=S.FORMAT2,id="x",title="x"}
    local path,owner,root=copy(t.path),copy(t.owner),copy(t.root)
    if t.piece then
        out.view="canvas"
        out.canvas={items={copy(def.canvas.items[t.piece])}}
        path[3],owner[3]=1,1
        if root then root[3]=1 end
    elseif t.value then
        out.view="metric"; out.defs=copy(def.defs)
        out.formula=copy(def.parts.values[t.value].formula)
        local rest={"formula"}
        for i=5,#path do rest[#rest+1]=path[i] end
        path,owner,root=rest,{},{"formula"}
    else
        for _,k in ipairs({"view","formula","defs","query","flows","network","axes","mapLayers","mapViews","mapPlay","liveMap","layer","cells","unit","scope"}) do out[k]=copy(def[k]) end
    end
    local clean=S.validate(out)
    if not clean then return nil end
    return out,{path=path,owner=owner,root=root,form=t.form,piece=t.piece and 1,value=nil,column=t.column,layer=t.layer,series=t.series}
end
-- Tests a change; returns true when the engine accepts the result. Keeps the small copy for the next question.
function M.try(def,t,change)
    if t.tried~=def then t.tried=def; t.small,t.local_=small(def,t) end
    local base,own=t.small,t.local_
    if not base then base,own=ns.WorkspaceSpec.export(def),t; base.omniview=ns.WorkspaceSpec.FORMAT2 end
    local draft=copy(base)
    if change(draft,own)==false then return false end
    return ns.WorkspaceSpec.validate(draft)~=nil
end

-- What fits after a change ----------------------------------------------------------------------------------------
local TIME={day=true,week=true,month=true,hour=true,minute=true,weekday=true,session=true,dayhour=true}
local LIMIT={day=31,week=26,month=24,hour=48,minute=60,weekday=7,dayhour=24,session=20}
local function view(draft,t)
    if t.piece then return at(draft,t.owner).type end
    return draft.view
end
-- unit and wording are derived again, words about the old data go
local function settle(draft,t,reworded)
    local Q,S=ns.WorkspaceQuery,ns.WorkspaceSpec
    local owner=at(draft,t.owner)
    if t.form=="formula" then
        local u=Q.check(at(draft,t.root),draft.defs)
        if t.series then
            if reworded then owner.title=ns.WorkspaceSpec.plain(M.valueName(draft,t,ns.Locale.lang()),40) or owner.title end
        elseif not t.column then
            local custom=#t.owner==0 and draft or owner
            if t.root[1]~="defs" then custom.unit=u and not S.UNITS[u] and "number" or nil end
        end
    elseif #t.owner==0 then draft.unit=nil
    elseif t.form=="flow" then draft.unit=nil end
    if #t.owner==0 then
        local q=draft.query
        draft.labels=q and q.group=="cause" and "cause" or nil
        if reworded then draft.description=nil; if draft.caption~="per-active" then draft.caption=nil end end
    end
end
local function ok(q) return ns.WorkspaceQuery.checkQuery(q)~=nil end
-- the same question to other data: "by enemy" stays "by enemy", whatever the field is called there
local function regroup(q,group,before)
    if group==nil then q.group=nil; return end
    local function try(g) q.group=g; return ok(q) end
    if try(group) then return end
    local Simple=ns.WorkspaceSimple
    for _,per in ipairs(Simple.PER) do
        if per.kind=="group" then
            local old=per.bySource and per.bySource[before] and {per.bySource[before]} or per.keys
            local hit=false
            for _,k in ipairs(old) do hit=hit or k==group end
            if hit then
                for _,k in ipairs(per.bySource and per.bySource[q.source] and {per.bySource[q.source]} or per.keys) do if try(k) then return end end
            end
        end
    end
    for _,g in ipairs(type(group)=="string" and TIME[group] and {"day","session"} or {"cause","item","spell","ability","name","target","zone","map","state","kind","day"}) do
        if try(g) then return end
    end
    q.group="day"
end
local function order(q,group)
    if type(group)=="string" and TIME[group] then q.sort="key"; q.limit=LIMIT[group]
    else q.sort="value"; if not q.limit or q.limit==31 or q.limit==48 or q.limit==60 or q.limit==7 or q.limit==20 then q.limit=nil end end
end

-- Values -----------------------------------------------------------------------------------------------------
-- the named value a query counts (Simple.VALUES), and its own conditions
function M.known(q)
    local best,count
    local m=q.measure or {}
    for _,v in ipairs(ns.WorkspaceSimple.VALUES) do
        local w=v.query
        local n=w.measure or {}
        if w.source==q.source and (n.field==m.field and (n.agg or "count")==(m.agg or "count") or m.field and n.field==m.field and m.agg~="distinct" and n.agg~="distinct") then
            local all=true
            for _,c in ipairs(w.where or {}) do
                local hit=false
                for _,o in ipairs(q.where or {}) do hit=hit or same(c,o) end
                all=all and hit
            end
            local n2=#(w.where or {})+((n.agg or "count")==(m.agg or "count") and 0.5 or 0)
            if all and (not best or n2>count) then best,count=v,n2 end
        end
    end
    return best
end
-- want: {source, measure, where}. Own filters stay where the new data know the field; the rest of the question stays too.
function M.value(want)
    return function(draft,t)
        local q=at(draft,t.path)
        local field=want.measure and want.measure.field
        if t.form=="query" and #t.owner==0 and draft.view=="map" then
            -- places of kills become a layer of the map: there every value with a place can be shown
            if want.source=="kills" and not want.measure then q.where=copy(want.where); return end
            draft.mapLayers={{kind="points",display="cluster",query={source=want.source,measure=copy(want.measure),where=copy(want.where),range=q.range}}}
            draft.query=nil
            return
        end
        -- a timeline shows record by record: nothing to count there
        if draft.view=="timeline" and want.measure and want.measure.agg=="distinct" then return false end
        local old=copy(q)
        local gone=M.known(old)
        for k in pairs(q) do q[k]=nil end
        q.source,q.measure,q.where=want.source,copy(want.measure),copy(want.where)
        q.range=old.range
        local fields=ns.WorkspaceQuery.sourceFields(want.source)
        if not fields then return false end
        for _,c in ipairs(old.where or {}) do
            local preset=false
            for _,o in ipairs(gone and gone.query.where or {}) do preset=preset or same(o,c) end
            if not preset then
                q.where=q.where or {}
                q.where[#q.where+1]=c
                if not ok(q) or old.source~=want.source and c[1]=="state" then table.remove(q.where) end
                if #q.where==0 then q.where=nil end
            end
        end
        if old.source==want.source then q.joins,q.valuation=old.joins,old.valuation end
        if old.span then q.span=old.span; if not ok(q) then q.span=nil end end
        local kind=view(draft,t)
        if kind=="boxplot" then
            if not field then return false end
            q.measure={agg="median",field=field}
        elseif kind=="scatter" then
            if not field then return false end
            draft.axes=draft.axes or {}
            draft.axes.y=field
            if not fields[draft.axes.x] then draft.axes.x="t" end
            q.measure={agg="count"}
        elseif kind=="histogram" then
            if not (field and fields[field]) then return false end
            local unit=fields[field][2]
            q.measure,q.group={agg="count"},{field=field,step=unit=="copper" and 10000 or unit=="seconds" and 60 or unit=="xp" and 100 or 10}
        elseif t.form=="query" and old.group~=nil then
            local group=old.group
            regroup(q,type(group)=="table" and old.source~=want.source and (group.field or type(group[1])=="string" and group[1]) or group,old.source)
            q.sort,q.limit=old.sort,old.limit
            if not same(q.group,old.group) then order(q,q.group); if not q.limit then q.limit=old.limit end end
        else q.group,q.sort,q.limit=old.group,old.sort,old.limit end
        if q.group then q.missingGroup=old.missingGroup end
        if t.piece and at(draft,t.owner).toggle and want.source~="loot" then at(draft,t.owner).toggle=nil end
        settle(draft,t,true)
    end
end
-- Calculations over the same field ---------------------------------------------------------------------------------
M.CALC={
    {id="sum",de="Summe",en="Total"},{id="avg",de="Durchschnitt",en="Average"},{id="median",de="Mittlerer Wert",en="Median"},
    {id="min",de="Kleinster Wert",en="Smallest value"},{id="max",de="Größter Wert",en="Largest value"},
    {id="spread",de="Abstand größter zu kleinster",en="Largest minus smallest"},{id="latest",de="Letzter Stand",en="Latest value"},
    {id="count",de="Anzahl der Einträge",en="Number of entries"},{id="distinct",de="Verschiedene",en="Different ones"},
    {id="daily",de="Durchschnitt je Tag",en="Average per day"},{id="hourly",de="pro Stunde",en="per hour"},
}
function M.calcOf(def,t)
    local q=at(def,t.path)
    local m=q and q.measure or {}
    if t.form=="formula" and at(def,t.root).op=="per_hour" then return "hourly" end
    if type(m.of)=="table" then return m.agg=="avg" and m.of.group=="day" and "daily" or nil end
    if m.derive or m.clock or m.agg=="percentile" or m.agg=="stddev" or m.agg=="variance" then return nil end
    return m.agg or ns.WorkspaceQuery.defaultMeasure(q.source)
end
function M.calc(id)
    return function(draft,t)
        local q=at(draft,t.path)
        local root=t.root and at(draft,t.root)
        local rate=t.form=="formula" and root.op=="per_hour"
        local function plain()
            if not rate then return end
            local parent=draft
            for i=1,#t.root-1 do parent=parent[t.root[i]] end
            parent[t.root[#t.root]]=root.args[1]
            if #t.owner==0 and draft.caption=="per-active" then draft.caption=nil end
        end
        local m=q.measure or {}
        local field=m.field or type(m.of)=="table" and m.of.field or nil
        local agg=type(m.of)=="table" and m.of.agg or m.agg
        if id=="hourly" then
            if t.form~="formula" or rate then return rate or false end
            local parent=draft
            for i=1,#t.root-1 do parent=parent[t.root[i]] end
            if type(m.of)=="table" then q.measure={agg=agg,field=field} end
            parent[t.root[#t.root]]={op="per_hour",args={root}}
            if #t.owner==0 then draft.caption="per-active" end
        else
            if rate and not same(t.path,joined(t.root,"args",1,"query")) then return false end
            plain()
            if id=="daily" then
                if t.form~="formula" then return false end
                q.measure={agg="avg",of={agg=field and (agg=="distinct" and "distinct" or "sum") or "count",field=field,group="day"}}
            elseif id=="count" then q.measure={agg="count"}
            else
                if not field then return false end
                q.measure={agg=id,field=field}
            end
        end
        settle(draft,t)
    end
end
-- Grouping ---------------------------------------------------------------------------------------------------
function M.group(g)
    return function(draft,t)
        local q=at(draft,t.path)
        if t.form~="query" or q.group==nil then return false end
        local kind=view(draft,t)
        if kind=="histogram" then return false end
        if q.group~=g then q.list=nil end
        q.group=g
        -- further lines of a chart run over the same steps
        local function follow(node)
            if type(node)~="table" then return end
            if node.query then node.query.group=g~=nil and copy(g) or nil end
            for _,a in ipairs(node.args or {}) do follow(a) end
        end
        if t.piece then for _,s in ipairs(at(draft,t.owner).series or {}) do follow(s.formula) end end
        order(q,g)
        if not q.limit then q.limit=(kind=="list" or kind=="table") and 100 or kind=="timeline" and 20 or 12 end
        local unit=draft.unit
        settle(draft,t)
        if #t.owner==0 then draft.unit=unit end
    end
end
-- Price ------------------------------------------------------------------------------------------------------
local PRICE={vendorValue=true,auctionValue=true,marketValue=true}
M.PRICES={{id="vendor",field="vendorValue",de="Händlerpreis",en="Vendor price"},
    {id="auction",field="marketValue",de="Auktionshaus, sonst Händler",en="Auction house, else vendor"},
    {id="only",field="auctionValue",de="Nur Auktionshaus",en="Auction house only"},
    {id="max",de="Höchster bekannter Preis",en="Highest known price"},
    {id="farm",de="Grau und Weiß Händler, sonst Auktionshaus −5 %",en="Grey and white vendor, else auction house −5 %"}}
local function rule(id)
    if id=="farm" then local v=ns.WorkspaceSimple.valuation("farm"); return v and v.rule end
    return (id=="vendor" or id=="auction" or id=="max") and {default=id} or nil
end
local function priced(q) local m=q and q.measure; return m and (m.field or type(m.of)=="table" and m.of.field) end
function M.priceOf(q)
    local f=priced(q)
    if not f then return nil end
    if q.source=="loot" and f=="value" then
        local v=q.valuation
        if v==nil then return "auction" end
        for _,p in ipairs(M.PRICES) do if same(rule(p.id),v) then return p.id end end
        return v.default and not v.quality and not v.items and v.default or "own"
    end
    for _,p in ipairs(M.PRICES) do if p.field==f then return p.id end end
end
function M.price(id)
    return function(draft,t)
        local q=at(draft,t.path)
        local f=priced(q)
        if not f then return false end
        local m=q.measure.of or q.measure
        if q.source=="loot" and (f=="value" or PRICE[f]) then
            if id=="only" then m.field,q.valuation="auctionValue",nil
            else m.field,q.valuation="value",copy(rule(id)) end
        else
            local field
            for _,p in ipairs(M.PRICES) do if p.id==id then field=p.field end end
            if not (PRICE[f] and field) then return false end
            m.field=field
        end
    end
end
-- Period of a target with its own one ------------------------------------------------------------------------------
function M.period(range)
    return function(draft,t)
        if t.form=="path" or t.form=="layer" then
            local layer=at(draft,t.owner)
            layer.range=copy(range)
            if layer.query then layer.query.range=nil end
        else at(draft,t.path).range=copy(range) end
    end
end
function M.ownPeriod(def,t)
    if t.form=="live" then return nil end
    local layer=(t.form=="path" or t.form=="layer") and at(def,t.owner)
    local q=at(def,t.path)
    return layer and layer.range or q and q.range
end

-- Words ------------------------------------------------------------------------------------------------------
function M.valueName(def,t,lang)
    local P,Simple=ns.WorkspaceProvider,ns.WorkspaceSimple
    if t.form=="path" then return ns.WorkspaceMapLayers.label(at(def,t.owner),lang) end
    if t.form=="live" then return en(lang) and "Own trail" or "Eigener Weg" end
    local q=at(def,t.path)
    if not t.piece and (def.view=="scatter" or def.view=="histogram") then
        local f=def.view=="scatter" and def.axes and def.axes.y or type(q.group)=="table" and q.group.field
        if f then return P.fieldLabel(f,lang) end
    end
    local m=q.measure or {}
    local probe=q
    if type(m.of)=="table" then probe={source=q.source,where=q.where,measure={agg=m.of.agg,field=m.of.field}} end
    local v=M.known(probe)
    if v then return Simple.name(v,lang),v end
    local field=priced(q)
    if not field then
        local src=P.sources[q.source]
        return src and src.label and src.label[en(lang) and 2 or 1] or P.recordNoun(q.source,lang)
    end
    return P.fieldLabel(field:match("^link%d+%.(.+)$") or field,lang)
end
function M.groupName(g,source,lang)
    if type(g)=="table" and #g>0 then
        local names={}
        for i,part in ipairs(g) do names[i]=ns.WorkspaceProvider.fieldLabel(type(part)=="table" and part.field or part,lang) end
        return table.concat(names,", ")
    end
    local field=type(g)=="table" and g.field or g
    for _,per in ipairs(ns.WorkspaceSimple.PER) do
        if per.kind=="group" then
            local own=per.bySource and per.bySource[source]
            if own==field then return ns.WorkspaceSimple.name(per,lang) end
            if not own then for _,k in ipairs(per.keys) do if k==field then return ns.WorkspaceSimple.name(per,lang) end end end
        end
    end
    return (en(lang) and "by " or "je ")..ns.WorkspaceProvider.fieldLabel(tostring(field):match("^link%d+%.(.+)$") or field,lang)
end
function M.calcName(id,lang)
    for _,c in ipairs(M.CALC) do if c.id==id then return en(lang) and c.en or c.de end end
end
-- "Gold (net), average, by day": what a target shows, without its period
function M.words(def,t,lang)
    local name,known=M.valueName(def,t,lang)
    local out={name}
    if t.form=="path" or t.form=="live" then return name,out end
    local q=at(def,t.path)
    local calc=M.calcOf(def,t)
    local usual=known and (known.query.measure and known.query.measure.agg or ns.WorkspaceQuery.defaultMeasure(q.source)) or q.measure and "sum" or "count"
    if calc and calc~=usual and def.view~="boxplot" and def.view~="scatter" and def.view~="histogram" then out[#out+1]=M.calcName(calc,lang) end
    local grouped=q.group and not (def.view=="histogram" and not t.piece)
    if grouped then out[#out+1]=M.groupName(q.group,q.source,lang) end
    return table.concat(out,", "),out
end
-- a title for an element whose data were exchanged; shorter forms until it fits
function M.title(def,t,lang)
    local S=ns.WorkspaceSpec
    local _,words=M.words(def,t,lang)
    for n=#words,1,-1 do
        local s=words[1]
        if n>1 then s=s.." "..words[n] end
        if n==3 then s=words[1]..", "..words[2].." "..words[3] end
        local clean=S.plain(s,S.MAX_TITLE)
        if clean then return clean end
    end
    local name=words[1]:gsub("%s*%b()","")
    local clean=S.plain(name,S.MAX_TITLE)
    if clean then return clean end
    local last=S.MAX_TITLE
    for i=last+1,1,-1 do
        local byte=name:byte(i)
        if not byte or byte<128 or byte>=192 then last=i-1; break end
    end
    local short=name:sub(1,last)
    return S.plain(short:match("^(.*)%s+%S*$"),S.MAX_TITLE) or S.plain(short,S.MAX_TITLE)
end

-- R4-251 (owner 22.12.2026: "statistiken/diagramme in ihrer darstellung per button durchschalten, also balken, kreis,
-- linie usw."): the forms the same grouped data can take. A line needs an order in time.
local FORMS={"bar","pie","line","list","table"}
local COURSE={day=true,week=true,month=true,hour=true,minute=true,weekday=true,session=true,dayhour=true}
function M.forms(def)
    local out={}
    local q=type(def)=="table" and type(def.query)=="table" and def.query
    if not q or q.group==nil or def.flows or def.axes then return out end
    local can
    for _,v in ipairs(FORMS) do if def.view==v then can=true end end
    if not can then return out end
    for _,v in ipairs(FORMS) do
        if v~="line" or COURSE[q.group] or def.view=="line" then out[#out+1]=v end
    end
    return out
end
-- step: 1 = the next form, -1 = the one before; view: exactly this one
function M.setForm(item,view,step,lang)
    local def=ns.WorkspaceSpec.get(item.ref)
    local list=M.forms(def)
    if #list<2 then return nil end
    if not view then
        for i,v in ipairs(list) do if v==def.view then view=list[(i-1+(step or 1))%#list+1] end end
    end
    return ns.WorkspaceSpec.editPlacement(item,lang or "de",function(draft) draft.view=view end)
end
