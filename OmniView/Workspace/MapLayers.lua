local _,ns=...
-- E20/E21/E22 (S06, G04, G06, G07): a map shows any number of independent layers. Each layer has its own
-- data, period, filters, colour, opacity and visibility:
--   path    own trail, optionally coloured by speed, combat or any recorded value (as-of link in time)
--   points  every record of a source with a position, single or grouped by the current zoom
--   cells   the same records added up in a grid
-- Nothing is stored: a layer is a question, the answer is worked out for the map on screen.
local L={MAX=6,MAX_POINTS=20000,KINDS={path=true,points=true,cells=true},DISPLAYS={each=true,cluster=true},
    MODES={last=true,rate=true},RAMP={{0.25,0.55,1},{0.3,0.85,0.45},{1,0.85,0.25},{1,0.3,0.2}},
    COLORS={"#ffad3b","#4ad4f2","#66d973","#f26685","#b98cff","#f0f0f5"}}
ns.WorkspaceMapLayers=L

local KEYS={kind=true,label=true,color=true,alpha=true,hidden=true,range=true,query=true,display=true,size=true,cells=true,
    numbers=true,value=true,show=true,icon=true}
local VALUE_KEYS={source=true,field=true,mode=true,where=true,within=true}

local function int(v,a,b) return type(v)=="number" and v%1==0 and v>=a and v<=b end

-- Checked copy of the layer list, or nil and the reason.
function L.validate(list)
    local S,Q,P=ns.WorkspaceSpec,ns.WorkspaceQuery,ns.WorkspaceProvider
    if type(list)~="table" or #list<1 or #list>L.MAX then return nil,"count" end
    for k in pairs(list) do if not int(k,1,#list) then return nil,"list" end end
    local out={}
    for i,v in ipairs(list) do
        local where="layer "..i.." "
        if type(v)~="table" or not L.KINDS[v.kind] then return nil,where.."kind" end
        for k in pairs(v) do if not KEYS[k] then return nil,where..tostring(k) end end
        if v.label~=nil and not S.plain(v.label,40) then return nil,where.."label" end
        if v.color~=nil and not ns.WorkspaceLayout.hex(v.color) then return nil,where.."color" end
        if v.alpha~=nil and not (type(v.alpha)=="number" and v.alpha>=0.1 and v.alpha<=1) then return nil,where.."alpha" end
        if v.hidden~=nil and type(v.hidden)~="boolean" then return nil,where.."hidden" end
        if v.size~=nil and not int(v.size,1,24) then return nil,where.."size" end
        if v.range~=nil and not Q.checkQuery({source="movement",range=v.range}) then return nil,where.."range" end
        if v.icon~=nil and (v.kind~="points" or not ns.WorkspaceLayout.isIcon(v.icon)) then return nil,where.."icon" end
        if v.kind=="path" then
            if v.query~=nil or v.display~=nil or v.cells~=nil or v.numbers~=nil or v.show~=nil then return nil,where.."path" end
            local c=v.value
            if type(c)=="table" then
                for k in pairs(c) do if not VALUE_KEYS[k] then return nil,where.."value "..tostring(k) end end
                if c.mode~=nil and not L.MODES[c.mode] then return nil,where.."value mode" end
                if c.within~=nil and not int(c.within,1,86400) then return nil,where.."value within" end
                local ok,why=Q.checkQuery({source=c.source,where=c.where,measure={agg="sum",field=c.field}})
                if not ok then return nil,where..tostring(why) end
                if P.isSpans(c.source) then return nil,where.."value source" end
            elseif c~=nil and c~="speed" and c~="combat" then return nil,where.."value" end
        else
            if v.value~=nil then return nil,where.."value" end
            local ok,why=Q.checkHeatmap(v.query)
            if not ok then return nil,where..tostring(why) end
            if v.kind=="points" then
                if v.cells~=nil or v.numbers~=nil then return nil,where.."points" end
                if v.display~=nil and not L.DISPLAYS[v.display] then return nil,where.."display" end
                if v.show~=nil and not Q.fields(v.query)[v.show] then return nil,where.."show" end
            else
                if v.display~=nil or v.size~=nil or v.show~=nil then return nil,where.."cells" end
                if v.cells~=nil and not int(v.cells,5,60) then return nil,where.."cells" end
                if v.numbers~=nil and type(v.numbers)~="boolean" then return nil,where.."numbers" end
            end
        end
        out[i]=S.copy(v)
    end
    return out
end

function L.rgb(hex)
    local r,g,b=tostring(hex):match("^#(%x%x)(%x%x)(%x%x)$")
    if not r then return nil end
    return {tonumber(r,16)/255,tonumber(g,16)/255,tonumber(b,16)/255}
end
function L.color(layer,index) return L.rgb(layer.color) or L.rgb(L.COLORS[(index-1)%#L.COLORS+1]) end

-- 0..1 -> colour from low (blue) to high (red)
function L.ramp(f)
    local R=L.RAMP
    local x=math.max(0,math.min(1,f))*(#R-1)
    local i=math.min(#R-1,math.floor(x)+1)
    local a,b,t=R[i],R[i+1],x-(i-1)
    return a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t,a[3]+(b[3]-a[3])*t
end

local WORDS={path={"Eigener Weg","Own trail"},speed={"Eigener Weg nach Tempo","Own trail by speed"},
    combat={"Eigener Weg, Kampf rot","Own trail, combat in red"},players={"Begegnungsorte (eigener Standort)","Places of encounters (own position)"}}
function L.label(layer,lang)
    if layer.label then return layer.label end
    local P=ns.WorkspaceProvider
    local i=lang=="en" and 2 or 1
    if layer.kind=="path" then
        local v=layer.value
        if type(v)=="table" then return WORDS.path[i].." · "..P.fieldLabel(v.field,lang) end
        return WORDS[v or "path"][i]
    end
    if layer.query.source=="players" then return WORDS.players[i] end
    local src=P.sources[layer.query.source]
    return src and src.label and src.label[i] or layer.query.source
end

-- Value along the path ----------------------------------------------------------------------------------
-- Returns fn(a,b) for the stretch between two path points, and the unit.
local function firstAfter(list,t)
    local a,b=1,#list+1
    while a<b do
        local m=math.floor((a+b)/2)
        if list[m].t<=t then a=m+1 else b=m end
    end
    return a
end
local function valueReader(layer,map,actor)
    local P,Q,R=ns.WorkspaceProvider,ns.WorkspaceQuery,ns.WorkspaceRoute
    local v=layer.value
    if v=="speed" then
        local yards
        local fn=C_Map and C_Map.GetMapWorldSize
        if type(fn)=="function" then
            local ok,w,h=pcall(fn,map)
            if ok and not (type(issecretvalue)=="function" and issecretvalue(h)) and type(h)=="number" and h>0 then yards=h end
        end
        -- percent of the normal running speed (7 yards per second)
        local factor=yards and yards/R.SCALE/7*100 or nil
        return function(a,b)
            local dt=(b[6] or 0)-(a[6] or 0)
            if dt<=0 then return nil end
            return (b[5]-a[5])/dt*(factor or 1)
        end,factor and "speed" or "relative"
    end
    if v=="combat" then
        local list={}
        for _,r in ipairs(P.records("combat_intervals")) do
            if actor==nil or r.actor==actor then list[#list+1]=r end
        end
        -- records are ordered by their end
        return function(a,b)
            local i=firstAfter(list,a[3])
            return list[i] and list[i].start<b[3] and 1 or 0
        end,"combat"
    end
    local list={}
    local passes=Q.matcher({source=v.source,where=v.where})
    for _,r in ipairs(P.records(v.source)) do
        if type(r[v.field])=="number" and type(r.t)=="number" and (actor==nil or r.actor==nil or r.actor==actor) and passes(r) then list[#list+1]=r end
    end
    local meta=P.sources[v.source] and P.sources[v.source].fields[v.field]
    local unit=meta and meta[2] or "count"
    if v.mode=="rate" then
        local half=(v.within or 120)/2
        local sums={[0]=0}
        for i,r in ipairs(list) do sums[i]=sums[i-1]+r[v.field] end
        return function(a,b)
            local mid=(a[3]+b[3])/2
            return (sums[firstAfter(list,mid+half)-1]-sums[firstAfter(list,mid-half)-1])*1800/half
        end,unit.."/h"
    end
    local within=v.within or 300
    return function(a,b)
        local mid=(a[3]+b[3])/2
        local r=list[firstAfter(list,mid)-1]
        return r and mid-r.t<=within and r[v.field] or nil
    end,unit
end
-- value span without outliers, so that one odd stretch does not flatten all colours
local function span(paths,fn,rate)
    local list={}
    for _,path in ipairs(paths) do
        for k=2,#path do
            local v=fn(path[k-1],path[k])
            if v and not (rate and v==0) then list[#list+1]=v end
        end
    end
    if #list==0 then return nil end
    table.sort(list)
    local lo,hi=list[math.max(1,math.floor(#list*0.05))],list[math.max(1,math.ceil(#list*0.95))]
    if hi<=lo then hi=list[#list] end
    return rate and math.min(0,lo) or lo,hi
end

-- Reading values along months of trail costs some milliseconds: keep them for a few seconds per question.
local KEEP=20
local function colours(d,layer,map,actor,key)
    local s=ns.WorkspaceProvider.state
    local cache=s.layerValues or {order={}}
    s.layerValues=cache
    local now=GetTime and GetTime() or os.clock()
    local e=cache[key]
    if not e or e.busy or now-e.at>=KEEP or now<e.at then
        if not e then
            cache.order[#cache.order+1]=key
            if #cache.order>24 then cache[table.remove(cache.order,1)]=nil end
        end
        e={at=now,busy=d.busy}
        e.value,e.unit=valueReader(layer,map,actor)
        e.low,e.high=span(d.paths,e.value,type(layer.value)=="table" and layer.value.mode=="rate")
        if e.unit=="combat" then e.low,e.high=0,1 end
        cache[key]=e
    end
    d.value,d.unit,d.low,d.high=e.value,e.unit,e.low,e.high
end

-- Evaluation --------------------------------------------------------------------------------------------
local RANK={ok=0,empty=0,partial=1,indexing=2,error=3}

-- Returns the maps with data ({id,count,points={},load=function}) and {status,historyMissing,...}.
-- load() works out the layers for this one map; only the map on screen costs anything. off: layers the
-- player switched on or off on this card, by position in the list.
function L.evaluate(list,range,scope,off)
    local P,Q,R=ns.WorkspaceProvider,ns.WorkspaceQuery,ns.WorkspaceRoute
    local coverage={status="ok"}
    local function worse(status) if (RANK[status] or 1)>(RANK[coverage.status] or 0) then coverage.status=status end end
    local groups,byMap={},{}
    local function group(id)
        local g=byMap[id]
        if not g then g={id=id,count=0,points={}}; byMap[id]=g; groups[#groups+1]=g end
        return g
    end
    if not P.ensure() then return {},{status="indexing"} end
    local actor=type(scope)=="table" and scope.actor or nil
    local results={}
    for i,layer in ipairs(list) do
        do
            local from,to=Q.resolveRange(layer.range or layer.query and layer.query.range,range)
            if layer.kind=="path" then
                local passes=Q.matchesScope("movement",scope)
                local records,partial=R.records(from,to+32)
                for _,r in ipairs(records) do
                    if r.t>=from and r.t<=to+32 and int(r.map,1,2^31-1) and (actor==nil or r.actor==actor) and passes(r) then
                        local g=group(r.map)
                        g.count=g.count+1
                    end
                end
                results[i]={from=from,to=to}
                local c=P.coverage("movement",from,to+32)
                if partial or c.historyMissing and not (ns.WorkspaceHistory and ns.WorkspaceHistory.hasFullRoutes()) then
                    coverage.historyMissing=true; worse("partial")
                end
                coverage.recordingOff=coverage.recordingOff or c.recordingOff
            else
                local r=layer.kind=="cells" and Q.heatPoints(layer.query,layer.range or range,scope,layer.cells)
                    or Q.mapRows(layer.query,layer.range or range,scope,layer.show)
                results[i]={maps={},unit=r.unit,limited=r.limited,missing=r.missingPosition}
                worse(r.coverage.status=="off" and "empty" or r.coverage.status or "ok")
                coverage.historyMissing=coverage.historyMissing or r.coverage.historyMissing
                coverage.recordingOff=coverage.recordingOff or r.coverage.recordingOff
                coverage.missing=(coverage.missing or 0)+(r.missingPosition or 0)
                coverage.limited=coverage.limited or r.limited
                for _,m in ipairs(r.maps) do
                    results[i].maps[m.id]=m
                    local g=group(m.id)
                    g.count=g.count+m.count
                end
            end
        end
    end
    local here=ns.WorkspaceMapView and ns.WorkspaceMapView.playerMap()
    table.sort(groups,function(a,b)
        if (a.id==here)~=(b.id==here) then return a.id==here end
        return a.count>b.count or a.count==b.count and a.id<b.id
    end)
    local function load(g)
        if g.layers then return g.layers end
        local out={}
        for i,layer in ipairs(list) do
            local r=results[i]
            local d={kind=layer.kind,index=i,layer=layer,color=L.color(layer,i),alpha=layer.alpha or 1,off=layer.hidden or false}
            if type(off)=="table" and off[i]~=nil then d.off=off[i] end
            if r and layer.kind=="path" then
                local state
                d.paths,state=R.tracks(g.id,actor,r.from,r.to,scope)
                d.busy=state.busy
                if layer.value then
                    local where=type(scope)=="table" and scope.where or false
                    colours(d,layer,g.id,actor,Q.serialize({layer.value,g.id,actor or false,where,layer.range or range or false}))
                end
            elseif r and r.maps[g.id] then
                local m=r.maps[g.id]
                d.unit=r.unit
                if layer.kind=="points" then d.points=m.points else d.cells,d.heat,d.max,d.bins=m.cells,m.heat,m.heatMax,m.bins end
            end
            out[i]=d
        end
        g.layers=out
        return out
    end
    for _,g in ipairs(groups) do g.load=load end
    if #groups==0 and coverage.status=="ok" then coverage.status="empty" end
    return groups,coverage
end

-- Groups points by the pixel grid of the current zoom: zooming in splits a group.
function L.cluster(points,width,height,size)
    local out,bins={},{}
    local cols=math.max(1,math.floor(width/size))
    local rows=math.max(1,math.floor(height/size))
    for _,p in ipairs(points) do
        local key=math.min(rows-1,math.floor(p.y*rows))*cols+math.min(cols-1,math.floor(p.x*cols))
        local b=bins[key]
        if not b then b={x=0,y=0,n=0,v=0,names={}}; bins[key]=b; out[#out+1]=b end
        b.x,b.y,b.n,b.v=b.x+p.x,b.y+p.y,b.n+1,b.v+(p.v or 0)
        b.first=math.min(b.first or p.t,p.t); b.last=math.max(b.last or p.t,p.t)
        if p.name then
            local e=b.names[p.name]
            if not e then e={p.name,0}; b.names[p.name]=e; b.names[#b.names+1]=e end
            e[2]=e[2]+1
        end
    end
    for _,b in ipairs(out) do b.x,b.y=b.x/b.n,b.y/b.n end
    return out
end
