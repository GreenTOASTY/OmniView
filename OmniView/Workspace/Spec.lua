local _,ns=...
-- OmniView Component Specification v1. A component is a declarative definition (JSON text
-- or the same table in Lua): title, view, and either a formula (one value) or a grouped query (rows).
-- Definitions come from the built-in library, the player's own library or an import (for example
-- written by an AI from S.describe()). Every definition passes S.validate before it is stored or shown:
-- whitelisted keys only, plain text without escape codes, formulas and queries checked by WorkspaceQuery
-- (fields, operators, units, size, depth, cycles). Nothing in a definition is ever executed.
--
--   {"omniview": "component/1", "id": "gold-per-hour", "title": "Gold/h", "view": "metric",
--    "formula": {"op": "per_hour", "args": [{"query": {"source": "money",
--                "measure": {"agg": "sum", "field": "amount"}}}]}}
--   {"omniview": "package/1", "name": "...", "components": [ ...components... ]}
local S={FORMAT="component/1",FORMAT2="component/2",PACKAGE="package/1",MAX_TITLE=40,MAX_TEXT=200,MAX_PACKAGE=24,MAX_LIBRARY=200}
-- M4e component/2 = component/1 plus "shape" and "parts": the arrangement of the block's elements in
-- per mille, own labels and up to WorkspaceParts.MAX_VALUES further values with their own formula (owner 11.12.2026:
-- the rules should allow any block, several labels and values, a chart, arrows). component/1 stays valid.
ns.WorkspaceSpec=S

S.VIEWS={metric=true,list=true,bar=true,line=true,table=true,timeline=true,map=true,heatmap=true,histogram=true,scatter=true,boxplot=true,sankey=true,network=true,pie=true,canvas=true,timer=true,model=true}
-- M5: card kind of a view (UI/WorkspacePages.lua builds one frame type per kind)
S.CARD_KINDS={metric="metric",list="rows",bar="bars",line="line",table="table",timeline="timeline",map="map",heatmap="map",histogram="bars",scatter="line",boxplot="line",sankey="line",network="line",pie="pie",canvas="canvas",timer="timer",model="model"}
function S.cardKind(def) return def and S.CARD_KINDS[def.view] or "metric" end
S.UNITS={count=true,number=true,ratio=true,map=true,copper=true,["copper/h"]=true,["copper/count"]=true,xp=true,["xp/count"]=true,["xp/h"]=true,seconds=true,["count/h"]=true,["count/min"]=true,["copper/min"]=true,["xp/min"]=true,["number/min"]=true,
    -- R4-189: a running time with days, hours, minutes and seconds; a point in time as clock time or with its day
    countdown=true,time=true,datetime=true,date=true,
    -- a word as it was recorded, or the name behind a number of the game
    text=true,item=true,spell=true,quest=true,npc=true,class=true,race=true,sex=true}
S.LABELS={cause=true}
local KEYS={omniview=true,id=true,title=true,view=true,formula=true,defs=true,query=true,unit=true,
    caption=true,range=true,labels=true,description=true,style=true}
local KEYS2={network=true,flows=true,axes=true,parts=true,shape=true,turn=true,contour=true,scope=true,route=true,layer=true,liveMap=true,mapLayers=true,mapCut=true,mapArea=true,mapViews=true,mapPlay=true,cells=true,canvas=true,timer=true,model=true,rules=true,visible=true,interaction=true,size=true}
-- R4-08: what a player can ask their AI for: colours, bar width and gap, line width, values on bars
local STYLE={border="color",borderWidth={1,8},cornerRadius={0,24},outline="polygon",accent="color",text="color",background="color",grid="color",heat="heat",heatForm="heatForm",mapTone="mapTone",colors="colors",barWidth={2,48},barGap={0,20},lineWidth={1,6},valueLabels="bool",durationClock="bool",
    -- R4-201: the unit numbers are written in (Workspace/Change.lua), in full or in short
    numbers="numbers",shortNumbers="bool"}
S.STYLE=STYLE

local function plain(v,max)
    if type(v)~="string" then return nil end
    v=v:gsub("^%s+",""):gsub("%s+$","")
    if v=="" or #v>max then return nil end
    -- no escape sequences (colors, textures, links) and no control characters
    if v:find("|",1,true) or v:find("[\1-\31]") then return nil end
    return v
end
S.plain=plain

local function copy(v,depth)
    depth=depth or 0
    if type(v)~="table" or depth>20 then return v end
    local out={}
    for k,x in pairs(v) do out[k]=copy(x,depth+1) end
    return out
end
S.copy=copy

local function isList(list)
    if type(list)~="table" then return false end
    for i in pairs(list) do
        if type(i)~="number" or i%1~=0 or i<1 or i>#list then return false end
    end
    for i=1,#list do if list[i]==nil then return false end end
    return true
end

-- R4-32 (owner 13.12.2026): a map component can bring its own cut, so an AI can build "only the
-- Valley of Strength, with my live trail" or work on an existing cut. {map=uiMapID} plus either
-- "outline" (flat x,y list 0..1, like the scissors store it) or "box" [x1,y1,x2,y2] in the game's map
-- coordinates 0..100 (as /way shows them); neither = the whole map. Returns {map,outline} or nil.
function S.mapCut(v)
    if type(v)~="table" then return nil end
    for k in pairs(v) do if k~="map" and k~="outline" and k~="box" then return nil end end
    local map=v.map
    if type(map)~="number" or map%1~=0 or map<1 or map>=2^31 then return nil end
    local F=ns.WorkspaceFreeform
    if v.outline~=nil and v.box~=nil then return nil end
    local outline
    if v.outline~=nil then
        outline=isList(v.outline) and F.valid(v.outline)
    else
        local box=v.box or {0,0,100,100}
        if not (isList(box) and #box==4) then return nil end
        for i=1,4 do if type(box[i])~="number" or box[i]~=box[i] or box[i]<0 or box[i]>100 then return nil end end
        local x1,y1,x2,y2=math.min(box[1],box[3])/100,math.min(box[2],box[4])/100,math.max(box[1],box[3])/100,math.max(box[2],box[4])/100
        -- at least one coordinate unit wide and high (a line is no area)
        if x2-x1<0.01 or y2-y1<0.01 then return nil end
        outline=F.valid({x1,y1,x2,y1,x2,y2,x1,y2})
    end
    if not outline then return nil end
    return {map=map,outline=outline}
end

-- Validates one component. Returns a clean copy, or nil and a list of {code, detail}.
function S.validate(def)
    local errors={}
    local function err(code,detail) errors[#errors+1]={code=code,detail=detail} end
    if type(def)~="table" then return nil,{{code="not-object"}} end
    local v2=def.omniview==S.FORMAT2
    for k in pairs(def) do if not (KEYS[k] or (v2 and KEYS2[k])) then err("unknown-key",tostring(k)) end end
    if def.omniview~=S.FORMAT and not v2 then err("format",tostring(def.omniview)) end
    if type(def.id)~="string" or not def.id:find("^[a-z0-9][a-z0-9_%-]*$") or #def.id>40 then err("id",tostring(def.id)) end
    local title=plain(def.title,S.MAX_TITLE)
    if not title then err("title") end
    if not S.VIEWS[def.view] then err("view",tostring(def.view)) end
    for _,k in ipairs({"caption","description"}) do
        if def[k]~=nil and not plain(def[k],S.MAX_TEXT) then err("text",k) end
    end
    if def.unit~=nil and not S.UNITS[def.unit] then err("unit",tostring(def.unit)) end
    if def.labels~=nil and not S.LABELS[def.labels] then err("labels",tostring(def.labels)) end
    local Q=ns.WorkspaceQuery
    if def.range~=nil then
        local ok,why=Q.checkRange(def.range)
        if not ok then err("range",why) end
    end
    if def.style~=nil then
        if type(def.style)~="table" then err("style") else
            for k,v in pairs(def.style) do
                local kind=STYLE[k]
                local valid=function(c) return type(c)=="string" and c:match("^#%x%x%x%x%x%x$")~=nil end
                if not kind then err("style",tostring(k))
                elseif kind=="color" and not (valid and valid(v)) then err("style",k)
                elseif kind=="bool" and type(v)~="boolean" then err("style",k)
                elseif kind=="numbers" and not ns.WorkspaceChange.NUMBERS[v] then err("style",k)
                elseif kind=="heatForm" and not ns.WorkspaceHeat.FORMS[v] or kind=="mapTone" and not ns.WorkspaceLayout.MAP_TONES[v] then err("style",k)
                elseif kind=="polygon" then
                    local ok=isList(v) and #v>=3 and #v<=16 and not def.style.cornerRadius
                    local area=0
                    if ok then
                        for i,p in ipairs(v) do
                            if not isList(p) or #p~=2 then ok=false; break end
                            for _,n in ipairs(p) do
                                if type(n)~="number" or n<0 or n>1000 or n~=math.floor(n) then ok=false; break end
                            end
                            if not ok then break end
                            if i>1 then
                                local prev=v[i-1]
                                if p[1]==prev[1] and p[2]==prev[2] then ok=false; break end
                                area=area+prev[1]*p[2]-prev[2]*p[1]
                            end
                        end
                    end
                    if ok then
                        local a,b=v[#v],v[1]
                        ok=(a[1]~=b[1] or a[2]~=b[2]) and area+a[1]*b[2]-a[2]*b[1]~=0
                    end
                    if not ok then err("style",k) end
                elseif kind=="colors" or kind=="heat" then
                    local ok=type(v)=="table" and #v>=(kind=="heat" and 2 or 1) and #v<=(kind=="heat" and 6 or 12)
                    if ok then for i=1,#v do if not (valid and valid(v[i])) then ok=false end end end
                    if ok then for key in pairs(v) do if type(key)~="number" then ok=false end end end
                    if not ok then err("style",k) end
                elseif type(kind)=="table" and not (type(v)=="number" and v==math.floor(v) and v>=kind[1] and v<=kind[2]) then err("style",k) end
            end
        end
    end
    local unit
    if def.view=="metric" then
        if def.query~=nil then err("metric-query") end
        if def.defs~=nil then
            if type(def.defs)~="table" then err("defs") else
                local n=0
                for k in pairs(def.defs) do
                    n=n+1
                    if type(k)~="string" or not k:find("^[%a_][%w_]*$") then err("defs",tostring(k)) end
                end
                if n>16 then err("defs","count") end
            end
        end
        if def.formula==nil then err("formula","missing") else
            local u,why=Q.check(def.formula,type(def.defs)=="table" and def.defs or nil)
            if not u then err("formula",why) end
            if u and not S.UNITS[u] and def.unit==nil then err("unit",u) end
            unit=u
        end
    elseif def.view=="sankey" or def.view=="network" then
        if not v2 then err("view","component/2") end
        if def.formula~=nil or def.defs~=nil or def.query~=nil then err("rows-formula") end
        if not isList(def.flows) or #def.flows<1 or #def.flows>6 then err("query","flow-count")
        else
            for _,flow in ipairs(def.flows) do
                local u,why=Q.checkFlow(flow)
                if not u then err("query",why)
                elseif def.view=="network" and flow.stage~=1 then err("query","flow-endpoint")
                elseif unit and u~=unit then err("unit",u)
                else unit=u end
            end
        end
    elseif def.view=="boxplot" then
        if not v2 then err("view","component/2") end
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        local u,why=Q.checkBoxplot(def.query)
        if not u then err("query",why) end
        unit=u
    elseif def.view=="scatter" then
        if not v2 then err("view","component/2") end
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        local units,why=Q.checkScatter(def.query,def.axes)
        if not units then err("query",why) end
        unit="count"
    elseif def.view=="histogram" then
        if not v2 then err("view","component/2") end
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        local u,why=Q.checkHistogram(def.query)
        if not u then err("query",why) end
        unit=u
    elseif def.view=="heatmap" then
        if not v2 then err("view","component/2") end
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        if def.route~=nil or def.layer~=nil then err("query","heatmap-layer") end
        local u,why=Q.checkHeatmap(def.query)
        if not u then err("query",why) end
        if def.cells~=nil and not (type(def.cells)=="number" and def.cells%1==0 and def.cells>=5 and def.cells<=60) then err("query","heatmap-cells") end
        unit=u
    elseif def.view=="map" then
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        local q=def.query
        if def.mapViews~=nil then
            local ok,why=ns.WorkspaceMapViews.validate(def.mapViews)
            if not v2 or not ok then err("query",why or "component/2") end
            if q~=nil or def.route~=nil or def.liveMap~=nil or def.mapLayers~=nil then err("query","mapViews") end
        elseif def.mapLayers~=nil then
            local ok,why=ns.WorkspaceMapLayers.validate(def.mapLayers)
            if not v2 or not ok then err("query",why or "component/2") end
            if q~=nil or def.route~=nil or def.liveMap~=nil then err("query","mapLayers") end
        elseif def.liveMap~=nil then
            local opt=def.liveMap
            local valid=type(opt)=="table" and (opt.path or opt.combat or opt.gold)
            if valid then
                for key,flag in pairs(opt) do
                    if (key~="path" and key~="combat" and key~="gold") or type(flag)~="boolean" then valid=false end
                end
            end
            if not valid or q~=nil or def.route~=nil or def.layer~=nil or def.scope=="all" then err("query","liveMap") end
        elseif def.route~=nil then
            if not (v2 and ns.WorkspaceRoute and ns.WorkspaceRoute.validate(def.route)) then err("route") end
            if q~=nil then err("query","static route") end
        elseif q~=nil or def.layer==nil then
            if not Q.checkQuery(q) or q.source~="kills" or q.joins or q.group or q.measure or q.limit or q.sort then
                err("query","kills map")
            end
        end
        if def.layer~=nil and not (v2 and ns.WorkspacePinLayer and ns.WorkspacePinLayer.validate(def.layer)) then err("layer") end
        unit="count"
    elseif def.view=="list" or def.view=="bar" or def.view=="line" or def.view=="table" or def.view=="timeline" or def.view=="pie" then
        if def.formula~=nil or def.defs~=nil then err("rows-formula") end
        if def.query==nil then err("query","missing") else
            local u,why=Q.checkQuery(def.query)
            if not u then err("query",why)
            elseif def.query.group==nil and def.view~="timeline" then err("query","group")
            elseif u=="text" and not Q.TEXT_VIEWS[def.view] then err("query","text has no length: use table, list or metric") end
            if u and not S.UNITS[u] and def.unit==nil then err("unit",u) end
            unit=u
        end
    end
    local canvas
    if def.view=="canvas" then
        -- R4-47: a free surface of placed pieces
        if def.formula~=nil or def.query~=nil then err("rows-formula") end
        if not v2 then err("canvas","component/2") end
        local why
        canvas,why=ns.WorkspaceCanvas.validate(def.canvas,type(def.defs)=="table" and def.defs or nil)
        if not canvas then err("canvas",table.concat(why or {},"; ")) end
        unit="count"
    elseif def.canvas~=nil then err("canvas","view") end
    local timer
    if def.view=="timer" then
        -- E01/E02: a stopwatch; its spans become the source "intervals"
        if def.formula~=nil or def.query~=nil then err("rows-formula") end
        if not v2 then err("timer","component/2") end
        local why
        timer,why=S.timer(def.timer)
        if not timer then err("timer",why) end
        unit="seconds"
    elseif def.timer~=nil then err("timer","view") end
    if def.view=="model" then
        if def.formula~=nil or def.query~=nil then err("rows-formula") end
        if not v2 or not S.model(def.model) then err("view","model") end
        unit="count"
    elseif def.model~=nil then err("view","model") end
    -- Paket 6 (E23, E24): conditional style and visibility
    local rules
    if def.interaction~=nil then
        local ok,why=ns.WorkspaceConditions.binding(def.interaction,def)
        if not ok then err("interaction",why) end
    end
    if def.rules~=nil then
        local Cn=ns.WorkspaceConditions
        local why
        rules,why=Cn.checkRules(def.rules,type(def.defs)=="table" and def.defs or nil)
        if not rules then err("rules",why) end
    end
    if def.visible~=nil then
        local ok,why=ns.WorkspaceConditions.check(def.visible,type(def.defs)=="table" and def.defs or nil)
        if not ok then err("visible",why) end
    end
    if def.flows~=nil and def.view~="sankey" and def.view~="network" then err("query","flow-endpoint") end
    if def.network~=nil then
        local modes={size={weight=true,degree=true,uniform=true},strength={weight=true,uniform=true},
            color={weight=true,uniform=true},labels={auto=true,always=true,hover=true}}
        if def.view~="network" or type(def.network)~="table" then err("query","network-display")
        else
            for key,choice in pairs(def.network) do
                if not modes[key] or not modes[key][choice] then err("query","network-display") end
            end
        end
    end
    if def.axes~=nil and def.view~="scatter" then err("query","scatter-axes") end
    if def.liveMap~=nil and def.view~="map" then err("query","liveMap") end
    if def.mapLayers~=nil and def.view~="map" then err("query","mapLayers") end
    if def.mapViews~=nil and def.view~="map" then err("query","mapViews") end
    if def.mapPlay~=nil and (type(def.mapPlay)~="boolean" or not (def.mapLayers or def.mapViews)) then err("query","mapPlay") end
    if def.mapArea~=nil and (def.view~="map" and def.view~="heatmap" or def.mapArea~="world" and def.mapArea~="zone") then err("query","mapArea") end
    local mapCut
    if def.mapCut~=nil then
        mapCut=(def.view=="map" or def.view=="heatmap") and S.mapCut(def.mapCut) or nil
        if not mapCut then err("mapCut") end
    end
    if def.route~=nil and def.view~="map" then err("route") end
    if def.layer~=nil and def.view~="map" then err("layer") end
    local parts,shape
    if v2 then
        if def.scope~=nil and def.scope~="character" and def.scope~="all" and not ns.WorkspaceControls.isVar(def.scope) then err("scope",tostring(def.scope)) end
        -- R4-239: the size it takes when it is placed, in cells of the grid
        if def.size~=nil then
            local z=def.size
            local ok=type(z)=="table"
            for k,v in pairs(ok and z or {}) do
                if k~="w" and k~="h" or type(v)~="number" or v%1~=0 or v<1 or v>(k=="w" and 24 or 120) then ok=false end
            end
            if not (ok and z.w and z.h) then err("size",'{"w":1-24,"h":1-120}') end
        end
        local Pt=ns.WorkspaceParts
        if def.shape~=nil then
            shape=Pt.validShape(def.shape)
            if not shape or shape=="free" and not Pt.contourOf(def) then err("shape",tostring(def.shape)) end
        end
        if def.turn~=nil and not (type(def.turn)=="number" and def.turn==def.turn and def.turn>=0 and def.turn<360) then err("shape","turn") end
        if def.parts~=nil then
            if type(def.parts)~="table" then err("parts") else
                for k in pairs(def.parts) do
                    if not (Pt.KNOWN[k] or k=="labels" or k=="values" or k=="arrows" or k=="bgHidden" or k=="fitShape"
                        or (canvas and (k=="pieces" or k=="bgAlpha"))) then err("parts",tostring(k)) end
                end
                parts=Pt.validate(def.parts)
                if def.parts.bgHidden~=nil and type(def.parts.bgHidden)~="boolean" then err("parts","bgHidden") end
                for _,key in ipairs(Pt.ALL) do
                    if def.parts[key]~=nil and (not parts[key] or parts[key].text==nil and def.parts[key].text~=nil) then err("parts",key) end
                end
                for _,key in ipairs({"labels","arrows"}) do
                    local list=def.parts[key]
                    if list~=nil and (not isList(list) or #parts[key]~=#list) then err("parts",key) end
                end
                if canvas then
                    if def.parts.bgAlpha~=nil and not parts.bgAlpha then err("parts","bgAlpha") end
                    local pieces=def.parts.pieces
                    if pieces~=nil and type(pieces)~="table" then err("parts","pieces")
                    elseif pieces then
                        local seen={}
                        for key in pairs(pieces) do
                            local i=tonumber(key)
                            local p=i and canvas.items[i]
                            if not p or not Pt.editablePiece(p) or not parts.pieces[i] or seen[i]
                                or (type(key)=="string" and tostring(i)~=key) then err("parts","pieces")
                            else seen[i]=true end
                        end
                    end
                end
                local values=def.parts.values
                if values~=nil then
                    if not isList(values) or #values>Pt.MAX_VALUES then err("parts","values") else
                        parts.values={}
                        for i,v in ipairs(values) do
                            local r=type(v)=="table" and Pt.validate({value=v}).value
                            local u,why
                            if type(v)=="table" then u,why=Q.check(v.formula,type(def.defs)=="table" and def.defs or nil) end
                            if not (r and u) then err("value",tostring(i)..": "..tostring(why or "rect"))
                            elseif v.unit~=nil and not S.UNITS[v.unit] then err("unit",tostring(v.unit))
                            elseif v.unit==nil and not S.UNITS[u] then err("unit",tostring(u))
                            else
                                r.formula=copy(v.formula); r.unit=v.unit or u
                                r.color=ns.WorkspaceLayout and ns.WorkspaceLayout.hex(v.color) or nil
                                parts.values[i]=r
                            end
                        end
                    end
                end
            end
        end
    end
    if #errors>0 then return nil,errors end
    local clean=copy(def)
    clean.title=title
    clean.unit=def.unit or unit
    if v2 then
        clean.contour=shape=="free" and ns.WorkspaceParts.contourOf(def) or nil
        clean.parts,clean.shape,clean.mapCut,clean.canvas,clean.timer,clean.rules=parts,shape,mapCut,canvas,timer,rules end
    return clean
end

-- S07/E19 figure: {who="target" | "last-target" | "latest" | "self" | "last-kill" | "name", name=...};
-- QA-127: {who="group", self=true|nil} shows up to five figures side by side
function S.model(m)
    if type(m)~="table" or not ({target=true,["last-target"]=true,latest=true,self=true,name=true,group=true,["last-kill"]=true})[m.who] then return nil end
    for k in pairs(m) do if k~="who" and k~="name" and not (k=="self" and m.who=="group") then return nil end end
    if m.self~=nil and type(m.self)~="boolean" then return nil end
    if (m.who=="name")~=(plain(m.name,40)~=nil or ns.WorkspaceControls~=nil and ns.WorkspaceControls.isVar(m.name)) then return nil end
    return true
end
-- E01/E02 stopwatch settings: {name?, category?, auto={idle=seconds 60..7200, resume="activity"|"combat", zone=true}}
S.TIMER_RESUME={activity=true,combat=true}
function S.timer(t)
    if t==nil then return {} end
    if type(t)~="table" then return nil,"timer" end
    local out={}
    for k,v in pairs(t) do
        if k=="name" or k=="category" then
            local text=plain(v,40)
            if not text then return nil,k end
            out[k]=text
        elseif k=="auto" then
            if type(v)~="table" then return nil,"auto" end
            local auto={}
            for ak,av in pairs(v) do
                if ak=="idle" then
                    if type(av)~="number" or av~=math.floor(av) or av<60 or av>7200 then return nil,"auto idle" end
                    auto.idle=av
                elseif ak=="resume" then
                    if not S.TIMER_RESUME[av] then return nil,"auto resume" end
                    auto.resume=av
                elseif ak=="zone" then
                    if av~=true and av~=false then return nil,"auto zone" end
                    auto.zone=av or nil
                else return nil,"auto "..tostring(ak) end
            end
            if auto.resume and not auto.idle then return nil,"auto resume" end
            if next(auto) then out.auto=auto end
        else return nil,tostring(k) end
    end
    return out
end

-- Accept one fenced JSON block as displayed by a chat, its copied contents, or the whole chat answer
-- around it (R4-217: people copy the full reply). Two blocks stay an error: which one is meant is open.
function S.importText(text)
    if type(text)~="string" then return text end
    local language,body=text:match("^%s*```(%a*)[ \t]*\r?\n(.-)\r?\n```%s*$")
    if body and (language=="" or language:lower()=="json") and not body:find("```",1,true) then return body end
    if text:match("^%s*[{%[]") or not text:find('"omniview"',1,true) then return text end
    local found
    for inside in text:gmatch("```%a*[ \t]*\r?\n(.-)\r?\n[ \t]*```") do
        if inside:find('"omniview"',1,true) then
            if found then return text end
            found=inside
        end
    end
    return found or not text:find("```",1,true) and text:match("(%b{})%s*[^{}]*$") or text
end

-- R4-217: what an AI often writes slightly differently although only one thing can be meant. Works on the
-- decoded import before the check; everything else stays an error with its exact place.
--   optional lists left empty -> left out; missingGroup inside a join -> of the query;
--   "format" on a column that is no formula -> left out (a start already shows as date and time);
--   a pace over a stopwatch run whose query forgot the pauses -> without them, like its time;
--   a source of time spans written with slashes, as the AI text has to show it -> with its bars;
--   view "table" with "columns" -> the same table with its columns on a free surface
local EMPTY={onStop=true,onDrop=true,where=true,joins=true,rules=true,labels=true,values=true,arrows=true,colors=true,columns=true,["do"]=true}
local BARE={switch=true,cycle=true,number=true,now=true,stopwatch=true,button=true,fold=true,select=true} -- "text" and "time" mean more
-- the usual words for the worth of something, where the source calls it otherwise
local WORTH={copper=true,gold=true,price=true,worth=true,total=true,value=true,amount=true}
local TABLE_ONLY={"header","select","top","sortable","heat","pivot","tiles","doneColor","lines","line"}
local OWN={entry_done="own_entries",delete_entry="own_entries",delete_interval="intervals"}
-- the strongest colour of a colour scale written for the whole element
function S.heatOf(def)
    local list=type(def)=="table" and type(def.style)=="table" and def.style.heat
    local last=type(list)=="table" and list[#list] or list
    return type(last)=="string" and last:match("^#%x%x%x%x%x%x$") or nil
end
function S.weekGrid(q)
    local g=q.group
    return type(g)=="table" and #g==2 and (g[1]=="weekday" and (g[2]=="hour" or g[2]=="dayhour") or g[2]=="weekday" and (g[1]=="hour" or g[1]=="dayhour"))
end
-- a period for every question of a formula that names none
function S.lendRange(n,range,depth)
    depth=depth or 0
    if type(n)~="table" or depth>12 or n.range~=nil then return end
    if type(n.query)=="table" and n.query.range==nil then n.query.range=S.copy(range) end
    if ns.WorkspaceQuery.isRate(n.op) and n.run==nil and (n.time==nil or n.time=="elapsed") then n.range=S.copy(range) end
    for _,a in pairs(type(n.args)=="table" and n.args or {}) do S.lendRange(a,range,depth+1) end
    if type(n.cases)=="table" then for _,a in pairs(n.cases) do S.lendRange(a,range,depth+1) end end
    S.lendRange(n.default,range,depth+1)
end
local function middle(p) if type(p)=="table" and tonumber(p.x) and tonumber(p.y) and tonumber(p.w) and tonumber(p.h) then return p.x+p.w/2,p.y+p.h/2 end end
local function covers(a,b)
    return middle(a) and middle(b) and a.x<b.x+b.w and b.x<a.x+a.w and a.y<b.y+b.h and b.y<a.y+a.h
end
local function filteredBy(n,name,depth)
    if type(n)~="table" or (depth or 0)>12 then return false end
    for _,w in pairs(type(n.where)=="table" and n.where or {}) do
        if type(w)=="table" and type(w[3])=="table" and w[3].var==name then return true end
    end
    for _,x in pairs(n) do if type(x)=="table" and filteredBy(x,name,(depth or 0)+1) then return true end end
    return false
end
-- R4-318: what lies on top of each other although only one of the two can be meant
function S.mendLayers(items)
    for _,p in pairs(items) do
        -- "click a row on the left" and the list for that row share one place: the list waits for the click
        local no=type(p)=="table" and p.type=="text" and type(p.visible)=="table" and p.visible["not"]
        local name=type(no)=="table" and no.equals==nil and no.variable
        for _,other in pairs(type(name)=="string" and items or {}) do
            if type(other)=="table" and other~=p and other.type~="control" and other.visible==nil and covers(p,other)
                and filteredBy({other.query or false,other.formula or false},name) then other.visible={variable=name} end
        end
        -- a ring with something else written into its middle does not write its own number there, too
        if type(p)=="table" and p.type=="value" and (p.look=="ring" or p.look=="arc") and p.number==nil then
            local cx,cy=middle(p)
            for _,other in pairs(cx and items or {}) do
                if type(other)=="table" and other~=p and (other.type=="value" and other.look==nil or other.type=="live") and other.visible==nil then
                    local x,y=middle(other)
                    if x and math.abs(x-cx)<p.w*0.2 and math.abs(y-cy)<p.h*0.15 then p.number=false end
                end
            end
        end
    end
end
function S.mendSurface(items)
    local K,taken,chosen=ns.WorkspaceControls,{},{}
    for _,p in pairs(items) do
        if type(p)=="table" then
            if BARE[p.type] and p.control==nil then p.type,p.control="control",p.type end
            if type(p.var)=="string" then taken[p.var]=true end
        end
    end
    -- controls of the other elements that come with this one
    for _,c in ipairs(S.mendRoot and type(S.mendRoot.components)=="table" and S.mendRoot.components or {}) do
        local others=type(c)=="table" and type(c.canvas)=="table" and type(c.canvas.items)=="table" and c.canvas.items
        for _,p in pairs(others and others~=items and others or {}) do
            if type(p)=="table" and type(p.var)=="string" and (p.type=="control" or BARE[p.type]) then taken[p.var]=true end
        end
    end
    -- R4-304: two maps on the same spot, each with its own switch, hide each other: they are layers of one map
    local first
    for i=1,#items do
        local p=items[i]
        if type(p)=="table" and p.type=="map" and type(p.mapLayers)=="table" and #p.mapLayers>0 and p.mapViews==nil then
            if first and p.x==first.x and p.y==first.y and p.w==first.w and p.h==first.h and #first.mapLayers+#p.mapLayers<=ns.WorkspaceMapLayers.MAX then
                for _,m in ipairs({first,p}) do
                    for _,layer in ipairs(m.visible~=nil and m.mapLayers or {}) do
                        if type(layer)=="table" then layer.visible=layer.visible==nil and S.copy(m.visible) or {all={layer.visible,S.copy(m.visible)}} end
                    end
                    m.visible=nil
                end
                for _,layer in ipairs(p.mapLayers) do first.mapLayers[#first.mapLayers+1]=layer end
                p.mapLayers=false
            elseif not first then first=p end
        end
    end
    for i=#items,1,-1 do if type(items[i])=="table" and items[i].type=="map" and items[i].mapLayers==false then table.remove(items,i) end end
    -- a field an item or ability is dragged into holds its number, never its name
    local slots={}
    for _,p in pairs(items) do if type(p)=="table" and p.control=="select" and p.display=="slot" and type(p.var)=="string" then slots[p.var]=p.unit=="spell" and "spell" or "item" end end
    if next(slots) then
        local function walk(n,depth)
            if type(n)~="table" or depth>24 then return end
            local src=type(n.source)=="string" and ns.WorkspaceProvider.sources[n.source]
            for _,w in ipairs(src and type(n.where)=="table" and n.where or {}) do
                local unit=type(w)=="table" and K.isVar(w[3]) and slots[w[3].var]
                if unit and w[1]=="name" and (w[2]=="eq" or w[2]=="contains") then
                    if src.fields[unit] then w[1],w[2]=unit,"eq" elseif unit=="item" and src.fields.itemID then w[1],w[2]="itemID","eq" end
                end
            end
            for _,x in pairs(n) do walk(x,depth+1) end
        end
        walk(items,0)
    end
    local goals=false
    for _,p in pairs(items) do for _,a in ipairs(type(p)=="table" and type(p.actions)=="table" and p.actions or {}) do if type(a)=="table" and a.record~=nil and a.goal~=nil then goals=true end end end
    -- what a selection holds: an ability or an item; an action that notes it the other way round would never find it
    local holds={}
    for _,p in pairs(items) do
        if type(p)=="table" and p.control=="select" and type(p.var)=="string" then
            local by=type(p.query)=="table" and p.query.group
            holds[p.var]=(p.unit=="spell" or by=="spell" or by=="spellID") and "spell" or (p.unit=="item" or by=="item" or by=="itemID") and "item" or nil
        end
    end
    for _,p in pairs(items) do
        for _,a in ipairs(type(p)=="table" and type(p.actions)=="table" and p.actions or {}) do
            if type(a)=="table" and (a.record~=nil or a.forget~=nil) then
                for own,other in pairs({item="spell",spell="item"}) do
                    if K.isVar(a[own]) and holds[a[own].var]==other and a[other]==nil then a[other],a[own]=a[own],nil; break end
                end
            end
        end
    end
    for i,p in ipairs(items) do
        if type(p)=="table" and p.type=="control" then
            -- nothing refers to a button or a fold arrow by name
            if p.var==nil and (p.control=="button" or p.control=="fold" or p.control=="stopwatch") then
                local name=p.control.."_"..i
                while taken[name] do name=name.."x" end
                p.var,taken[name]=name,true
            end
            -- a field to drag into is filled by hand, not by a list
            if p.control=="select" and p.display=="slot" and p.query~=nil then p.query=nil end
            if type(p.confirm)=="boolean" then
                local de=ns.Locale and ns.Locale.lang and ns.Locale.lang()=="de"
                p.confirm=p.confirm and (de and "Wirklich?" or "Are you sure?") or nil
            end
            -- a list to choose from, written as a span of a source that has none
            local sp=p.control=="select" and p.span
            local src=type(sp)=="table" and ns.WorkspaceProvider.sources[sp.source]
            if src and src.fields[sp.field] and not (src.fields.start and (src.fields.seconds or src.fields.total)) then
                if p.display~="slot" and p.query==nil then
                    p.query={source=sp.source,range={last="all"},group=sp.field,measure={agg="count"},limit=200}
                end
                p.span=nil
            end
        elseif type(p)=="table" and p.type=="table" then
            local q=type(p.query)=="table" and p.query
            if q and p.columns==nil then p.columns={{show="key"},{show="value"}} end
            -- weekday and hour together are a grid of boxes, not a list of up to 168 lines
            if q and p.pivot==nil and S.weekGrid(q) then p.pivot,p.heat,q.group="weekday",p.heat or S.heatOf(S.mendRoot) or "#e07b20","dayhour" end
            -- a pivot of the two reads the hour of the day as well
            if q and (q.group=="hour" and p.pivot=="weekday") then q.group="dayhour" end
            if q and (q.group=="weekday" and p.pivot=="hour") then p.pivot="dayhour" end
            -- creatures by name next to loot or money of the same creature: there "name" is the item, the creature is its number
            if q and q.source=="kills" and q.group=="name" then
                local other=false
                local function look(n,deep)
                    if type(n)~="table" or deep>12 then return end
                    local src=type(n.query)=="table" and ns.WorkspaceProvider.sources[n.query.source]
                    if src and n.query.source~="kills" and n.query.group==nil and src.fields.npc then other=true end
                    for _,a in pairs(type(n.args)=="table" and n.args or {}) do look(a,deep+1) end
                end
                for _,c in ipairs(p.columns) do look(type(c)=="table" and c.formula,1) end
                if other then q.group="npc" end
            end
            -- a column over another source that reaches the row's field only through its join
            for _,c in ipairs(q and type(q.group)=="string" and type(p.columns)=="table" and p.columns or {}) do
                local function reach(n,deep)
                    if type(n)~="table" or deep>12 then return end
                    local own=type(n.query)=="table" and n.query
                    local src=own and ns.WorkspaceProvider.sources[own.source]
                    if src and own.group==nil and type(own.joins)=="table" and not src.fields[q.group] then
                        for i,link in ipairs(own.joins) do
                            local far=type(link)=="table" and ns.WorkspaceProvider.sources[link.source]
                            if far and far.fields[q.group] and own.group==nil then own.group="link"..i.."."..q.group end
                        end
                    end
                    for _,a in pairs(type(n.args)=="table" and n.args or {}) do reach(a,deep+1) end
                end
                if type(c)=="table" then reach(c.formula,1) end
            end
            -- R4-326: per area, and a column's source knows only the map: then all of them go by the map
            if q and q.group=="zone" and q.joins==nil then
                local all,lacks=true,false
                local function look(x,deep)
                    if type(x)~="table" or deep>12 then return end
                    if type(x.query)=="table" and x.query.group==nil then
                        local name=type(x.query.source)=="string" and x.query.source or ""
                        local fields=(ns.WorkspaceProvider.sources[name:match("^spans[/|]next[/|]([%w_]+)") or name] or {}).fields or {}
                        all,lacks=all and fields.map~=nil and x.query.joins==nil,lacks or fields.zone==nil
                    end
                    for _,a in pairs(type(x.args)=="table" and x.args or {}) do look(a,deep+1) end
                end
                look({query={source=q.source}},1)
                for _,c in pairs(type(p.columns)=="table" and p.columns or {}) do if type(c)=="table" then look(c.formula,1) end end
                if all and lacks then q.group="map" end
            end
            -- R4-321: the other way round: rows of a joined source (gold per run), a column of that source itself (how long the run took)
            local n,own=(q and type(q.group)=="string" and q.group or ""):match("^link(%d+)%.(.+)$")
            local far=n and type(q.joins)=="table" and q.joins[tonumber(n)]
            local function there(x,deep)
                if type(x)~="table" or deep>12 then return end
                if type(x.query)=="table" and x.query.source==far.source and x.query.group==nil and x.query.joins==nil then x.query.group=own end
                for _,a in pairs(type(x.args)=="table" and x.args or {}) do there(a,deep+1) end
            end
            if type(far)=="table" and type(far.source)=="string" then
                for _,c in pairs(type(p.columns)=="table" and p.columns or {}) do if type(c)=="table" then there(c.formula,1) end end
            end
            -- R4-318: columns speak of the same period as their table
            if q and q.range~=nil then
                for _,c in pairs(type(p.columns)=="table" and p.columns or {}) do
                    if type(c)=="table" then S.lendRange(c.formula,q.range); S.lendRange(c.bar,q.range) end
                end
            end
            -- an order or a filter by a column with a small limit means: so many rows of the result
            for _,c in ipairs(q and p.top==nil and type(p.columns)=="table" and p.columns or {}) do
                if type(c)=="table" and (c.keep~=nil or c.sort~=nil and c.show~="key" and c.show~="value") and type(q.limit)=="number" and q.limit<=100 then
                    p.top,q.limit=q.limit,nil; break
                end
            end
            for _,c in ipairs(type(p.columns)=="table" and p.columns or {}) do
                -- the full length of a bar under a name of its own
                if type(c)=="table" and (c.bar==true or c.bar==nil) then
                    for _,k in ipairs({"barMax","full"}) do
                        if type(c[k])=="table" or type(c[k])=="number" then c.bar,c[k]=c[k],nil end
                    end
                end
                if type(c)=="table" and type(c.bar)=="string" then c.bar=tonumber(c.bar) or true end
                -- a column that ticks or deletes one entry needs one row per entry; that row is named by its text
                if q and type(c)=="table" and OWN[c.show] and q.source==OWN[c.show] and q.group~="id" then q.group="id" end
                -- the key names itself; only numbers carry a unit
                if type(c)=="table" and c.unit~=nil and (c.show=="key" or c.show=="icon" or c.show=="count" or c.show=="share") then c.unit=nil end
                -- a column named after its field or its contents instead of "formula"
                if q and type(c)=="table" and type(c.show)=="string" and not ns.WorkspaceCanvas.COLUMNS[c.show] then
                    local src=ns.WorkspaceProvider.sources[q.source]
                    local field=src and (src.fields[c.show] and c.show or (c.show=="t" or c.show=="time" or c.show=="date") and "t")
                    if type(c.formula)=="table" then c.show="formula"
                    elseif field and field==q.group then c.show="key"
                    elseif field then
                        c.show,c.formula="formula",{query={source=q.source,range=S.copy(q.range),measure={agg="latest",field=field}}}
                        if field=="t" and c.unit==nil then c.unit="datetime" end
                    end
                end
                -- a bar of percent is full at 100, not at the largest row
                if q and type(c)=="table" and c.bar==true then
                    local m=c.show=="value" and q.measure or c.show=="formula" and type(c.formula)=="table" and type(c.formula.query)=="table" and c.formula.query.measure
                    if type(m)=="table" and m.agg=="latest" and m.field=="percent" then c.bar=100 end
                end
            end
            -- a list of own entries with goals says how much of what: "12" alone does not
            if q and q.source=="own_entries" and q.group=="id" and goals and #p.columns<=5 and not ns.WorkspaceJson.encode(p):find('"goal"',1,true)
                and type(q.measure)=="table" and q.measure.field=="progress" then
                local de=ns.Locale and ns.Locale.lang and ns.Locale.lang()=="de"
                for n,c in ipairs(p.columns) do
                    if type(c)=="table" and c.show=="value" then
                        table.insert(p.columns,n+1,{show="formula",title=de and "Ziel" or "Goal",formula={query={source="own_entries",where=S.copy(q.where),range=S.copy(q.range),measure={agg="latest",field="goal"}}}})
                        -- the widths no longer add up
                        for _,x in ipairs(p.columns) do if type(x)=="table" then x.width=nil end end
                        break
                    end
                end
            end
            if K.validName(p.select) then
                chosen[p.select]=true
                -- a row publishes one key: of several group fields the one the details filter by
                if q and type(q.group)=="table" and q.group[1]~=nil and q.group.field==nil then
                    local by
                    local function look(n,depth)
                        if type(n)~="table" or depth>24 or by then return end
                        for _,w in ipairs(type(n.where)=="table" and n.where or {}) do
                            if type(w)=="table" and K.isVar(w[3]) and w[3].var==p.select and type(w[1])=="string" then
                                for _,g in ipairs(q.group) do if g==w[1] or g==w[1]:match("^link%d+%.(.+)$") then by=g end end
                            end
                        end
                        for _,x in pairs(n) do look(x,depth+1) end
                    end
                    look(items,0)
                    if by then q.group=by end
                end
            end
        end
    end
    -- buttons that set or switch a value nobody holds, though pieces here depend on it: an unseen control holds it
    local sets,order,asked={},{},{}
    local function ask(n,depth)
        if type(n)~="table" or depth>24 then return end
        local name=type(n.variable)=="string" and n.variable or K.isVar(n) and n.var
        if name then
            asked[name]=asked[name] or {}
            local v=n.equals
            if type(v)=="string" or type(v)=="number" then table.insert(asked[name],v) end
        end
        for _,x in pairs(n) do ask(x,depth+1) end
    end
    ask(items,0)
    if S.mendRoot then ask(S.mendRoot,0) end
    -- a text field that only holds the page buttons switch to: nobody types there, so it stays unseen
    local start={}
    for i=#items,1,-1 do
        local p=items[i]
        if type(p)=="table" and p.type=="control" and p.control=="text" and type(p.value)=="string" and asked[p.var] then
            local known,pages=false,0
            for _,v in ipairs(asked[p.var]) do known=known or v==p.value end
            for _,b in ipairs(items) do for _,a in ipairs(type(b)=="table" and type(b.actions)=="table" and b.actions or {}) do
                if type(a)=="table" and a.set==p.var and type(a.value)=="string" then pages=pages+1 end
            end end
            if known and pages>=2 then start[p.var],taken[p.var]=p.value,nil; table.remove(items,i) end
        end
    end
    for _,p in ipairs(items) do
        for _,a in ipairs(type(p)=="table" and type(p.actions)=="table" and p.actions or {}) do
            local name=type(a)=="table" and (a.set or a.toggle)
            if K.validName(name) and not taken[name] and asked[name] then
                local s=sets[name]
                if not s then s={values={}}; sets[name]=s; order[#order+1]=name end
                if a.toggle or type(a.value)=="boolean" then s.switch=true
                elseif type(a.value)=="string" or type(a.value)=="number" then
                    s.values[#s.values+1]=a.value
                    local label=type(p.label)=="string" and p.label:lower() or ""
                    if label:find("%f[%a]zur") or label:find("%f[%a]back") then s.home=a.value end
                end
            end
        end
    end
    local unseen={["not"]={["any"]={{["state"]="combat",["is"]=true},{["state"]="combat",["is"]=false}}}}
    for _,name in ipairs(order) do
        local s,seen,options=sets[name],{},{}
        for _,list in ipairs({s.values,asked[name]}) do
            for _,v in ipairs(list) do
                if not seen[v] and #options<K.MAX_OPTIONS then seen[v]=true; options[#options+1]={label=tostring(v),value=v} end
            end
        end
        local c={type="control",var=name,x=0,y=0,w=10,h=10,visible=S.copy(unseen)}
        if s.switch and #s.values==0 then c.control="switch"
        elseif #options>=2 then c.control="cycle"; c.options=options; c.value=start[name] or s.home or options[1].value end
        if c.control and #items<ns.WorkspaceCanvas.MAX_ITEMS then items[#items+1]=c; taken[name]=true end
    end
    -- a click on a row needs a place for the choice: an unseen one, a second click on the row clears it
    for name in pairs(chosen) do
        if not taken[name] and #items<ns.WorkspaceCanvas.MAX_ITEMS then
            items[#items+1]={type="control",control="select",var=name,x=0,y=0,w=10,h=10,visible={["not"]={any={{variable=name},{["not"]={variable=name}}}}}}
        end
    end
end
-- R4-302/303: tabs for the days of a week and "this character / all" are written as conditions on a field the data do
-- not have. With a control on the same surface that offers exactly these, they mean a period and the element's scope.
local DAY_WORDS={mo=1,mon=1,monday=1,montag=1,di=2,tue=2,tuesday=2,dienstag=2,mi=3,wed=3,wednesday=3,mittwoch=3,["do"]=4,thu=4,thursday=4,donnerstag=4,
    fr=5,fri=5,friday=5,freitag=5,sa=6,sat=6,saturday=6,samstag=6,so=7,sun=7,sunday=7,sonntag=7}
local function dayOf(o)
    return DAY_WORDS[type(o.value)=="string" and o.value:lower() or ""] or DAY_WORDS[type(o.label)=="string" and o.label:lower():gsub("%.$","") or ""]
end
local function wide(o)
    local label=type(o.label)=="string" and o.label:lower() or ""
    return o.value==nil or o.value=="all" or o.value=="" or label:find("^all") or label:find(" all") or false
end
function S.mendChoices(v)
    local K,by=ns.WorkspaceControls,{}
    for _,p in pairs(v.canvas.items) do
        if type(p)=="table" and type(p.var)=="string" and (p.control=="cycle" or p.control=="switch") then by[p.var]=p end
    end
    local hits={actor={},weekday={}}
    local function week(r) return type(r)=="table" and r.last=="week" and r.shift==nil end
    local function look(n,depth)
        if type(n)~="table" or depth>24 then return end
        if type(n.source)=="string" and type(n.where)=="table" then
            for i,w in ipairs(n.where) do
                if type(w)=="table" and w[2]=="eq" and K.isVar(w[3]) and by[w[3].var] and hits[w[1]]
                    and (w[1]=="actor" or week(n.range) or n.range==nil and week(v.range)) then
                    local list=hits[w[1]]
                    list[w[3].var]=list[w[3].var] or {}
                    table.insert(list[w[3].var],{n,i})
                end
            end
        end
        for _,x in pairs(n) do look(x,depth+1) end
    end
    look(v.canvas,0)
    local function drop(list,with)
        for i=#list,1,-1 do
            local n=list[i][1]
            table.remove(n.where,list[i][2])
            if #n.where==0 then n.where=nil end
            if with then n.range=S.copy(with) end
        end
    end
    for name,list in pairs(hits.weekday) do
        local p,fits=by[name],by[name].control=="cycle" and type(by[name].options)=="table"
        for _,o in ipairs(fits and p.options or {}) do if type(o)~="table" or not (dayOf(o) or wide(o)) then fits=false end end
        if fits then
            for _,o in ipairs(p.options) do
                local day=ns.WorkspaceQuery.DAYS[dayOf(o) or 0] or "week"
                if p.value~=nil and p.value==o.value then p.value=day end
                o.value=day
            end
            drop(list,{last={var=name}})
        end
    end
    for name,list in pairs(v.scope==nil and hits.actor or {}) do
        local p,fits=by[name],false
        if p.control=="switch" then fits=not wide({label=p.label,value=true})
        elseif type(p.options)=="table" and #p.options==2 and type(p.options[1])=="table" and type(p.options[2])=="table" then
            fits=(wide(p.options[1]) and true or false)~=(wide(p.options[2]) and true or false)
            for _,o in ipairs(fits and p.options or {}) do
                local new=wide(o) and "all" or "character"
                if p.value~=nil and p.value==o.value then p.value=new end
                o.value=new
            end
        end
        if fits then drop(list); v.scope={var=name}; break end
    end
    -- the gold of all characters is the sum of what each one has, whenever it was last seen
    if v.scope=="all" or K.isVar(v.scope) then
        local function gold(n,depth)
            if type(n)~="table" or depth>24 then return end
            local m=n.measure
            if n.source=="wallet" and n.group==nil and n.where==nil and type(m)=="table" and m.agg=="latest" and m.field=="balance" then
                n.measure={agg="sum",of={agg="latest",field="balance",group="actor"}}
                n.range=n.range or {last="all"}
            end
            for _,x in pairs(n) do gold(x,depth+1) end
        end
        gold(v.canvas.items,0)
    end
end
function S.usesClock(n,depth)
    depth=depth or 0
    if type(n)~="table" or depth>12 then return false end
    if n.now~=nil or n.ref~=nil or n.clock~=nil then return true end
    if n.field=="t" or n.type=="t" then return true end
    for _,x in pairs(n) do if S.usesClock(x,depth+1) then return true end end
    return false
end
function S.mend(v,depth)
    depth=depth or 0
    if type(v)~="table" or depth>24 then return v end
    for k,x in pairs(v) do
        if type(x)=="table" then
            if EMPTY[k] and next(x)==nil then v[k]=nil else S.mend(x,depth+1) end
        end
    end
    -- R4-321: a filter written at the join belongs to the query, under the name of the joined row
    for i,link in pairs(type(v.source)=="string" and type(v.joins)=="table" and v.joins or {}) do
        if type(link)=="table" and type(link.where)=="table" and link.mode~="left" and (v.where==nil or type(v.where)=="table") then
            v.where=v.where or {}
            for _,w in ipairs(link.where) do
                if type(w)=="table" and type(w[1])=="string" then v.where[#v.where+1]={"link"..i.."."..w[1],w[2],w[3]} end
            end
            link.where=nil
        end
    end
    -- "level" of the time played is a length of time; as a plain number the level of the character is meant
    if (v.unit=="number" or v.unit=="count") and type(v.formula)=="table" then
        local q=v.formula.query
        if type(q)=="table" and (q.source=="raw:player.played" or q.source=="raw|player.played") and type(q.measure)=="table" and q.measure.agg=="latest" and q.measure.field=="level" then q.source="xp" end
    end
    -- colours of the map written beside the view instead of in the style
    if v.omniview~=nil or v.view~=nil then
        for _,k in ipairs({"mapTone","heatForm"}) do
            if type(v[k])=="string" and (v.style==nil or type(v.style)=="table") then
                v.style=v.style or {}
                if v.style[k]==nil then v.style[k]=v[k] end
                v[k]=nil
            end
        end
    end
    local at=type(v.measure)=="table" and type(v.source)=="string" and ns.WorkspaceProvider.sources[v.source]
    if at and WORTH[v.measure.field] and not at.fields[v.measure.field] then
        local money=at.fields.amount and "amount" or at.fields.value and "value"
        v.measure.field=money or v.measure.field
    end
    -- a source with a single amount of money, asked for under another name
    if at and v.measure.field~=nil and WORTH[v.measure.field] and not at.fields[v.measure.field] then
        local only,several
        for name,meta in pairs(at.fields) do if meta[2]=="copper" then several,only=only~=nil,name end end
        if only and not several then v.measure.field=only end
    end
    -- a sum over the values of inner groups: their field is named inside
    if at and type(v.measure.of)=="table" and v.measure.field~=nil and (v.measure.of.field==v.measure.field or v.measure.of.field==nil and v.measure.of.agg~="count") then
        v.measure.of.field,v.measure.field=v.measure.field,nil
    end
    -- time played is a sum of seconds; counting its rows has no meaning
    if (v.source=="activity" or v.source=="combat_time" or v.source=="span_time") and type(v.measure)=="table" and v.measure.agg=="count" and v.measure.field==nil then v.measure=nil end
    -- time played has no place of its own; how long I was somewhere = from one change of area to the next
    if v.source=="activity" and (v.group=="map" or v.group=="zone" or v.group=="subzone") and v.span==nil then
        v.source,v.measure="spans|next|zones|actor",{agg="sum",field="seconds"}
    end
    -- R4-326: a long label loses its remark in brackets, then its last words
    if v.type=="control" and type(v.label)=="string" and #v.label>40 then
        local s=v.label:gsub("%s*%b()","")
        if #s>40 then s=s:sub(1,41):match("^(.*)%s%S*$") or "" end
        s=s:gsub("[%s,;:%-]+$","")
        if #s>=3 then v.label=s end
    end
    -- R4-326: coins and the worth of the loot belong together; where one of them has no rows, the other is the sum
    if v.op=="add" and type(v.args)=="table" and #v.args==2 then
        local function of(n,source) return type(n)=="table" and type(n.query)=="table" and n.query.source==source end
        local a,b=v.args[1],v.args[2]
        if of(a,"money") and of(b,"loot") or of(a,"loot") and of(b,"money") then v.op="add_available" end
    end
    -- choosing "" means no restriction
    if type(v.set)=="string" and v.value=="" then v.value=nil end
    -- a colour for a whole control: its writing and its rim
    if v.type=="control" and type(v.style)=="table" and v.style.accent~=nil then
        local st=v.style
        st.text,st.border,st.accent=st.text or st.accent,st.border or st.accent,nil
    end
    -- a button that only turns itself on and off is a switch
    if v.type=="control" and v.control=="button" and type(v.actions)=="table" and #v.actions==1 and type(v.actions[1])=="table"
        and v.var~=nil and v.actions[1].toggle==v.var and v.confirm==nil and v.enabled==nil then
        v.control,v.display,v.value,v.actions,v.active="switch","button",false,nil,nil
    end
    -- the guide names both ways to go on after a break in one string
    if type(v.auto)=="table" and v.auto.resume=="activity/combat" then v.auto.resume="activity" end
    -- R4-317: a column with a formula is a formula column (also as "check": those boxes are ticked by hand)
    for _,c in pairs(type(v.columns)=="table" and v.columns or {}) do
        if type(c)=="table" and (c.show==nil or c.show=="check") and type(c.formula)=="table" then c.show="formula" end
    end
    -- whose data count is said once for the whole element
    if type(v.canvas)=="table" and type(v.canvas.items)=="table" then
        for _,p in pairs(v.canvas.items) do
            if type(p)=="table" and p.type~=nil and p.scope~=nil then
                if v.scope==nil then v.scope=p.scope end
                p.scope=nil
            end
            if type(p)=="table" and p.type=="value" and type(p.numbers)=="string" and (p.style==nil or type(p.style)=="table") then
                p.style=p.style or {}
                p.style.numbers,p.numbers=p.style.numbers or p.numbers,nil
            end
        end
    end
    -- yes and no are all the answers a switch has: one of them is what else holds
    if type(v.switch)=="string" and type(v.cases)=="table" and v.default==nil then
        v.default=v.cases["false"]~=nil and v.cases["false"] or nil
    end
    -- a period inside a set of times is the period of the question
    if type(v.span)=="table" and type(v.source)=="string" then
        for _,list in ipairs({v.span.of or false,v.span.minus or false}) do
            for _,set in pairs(type(list)=="table" and list or {}) do
                if type(set)=="table" and set.range~=nil then
                    if v.range==nil then v.range=set.range end
                    set.range=nil
                end
            end
        end
    end
    -- time played already is a length of time, not a row that lasts until the next one
    if type(v.source)=="string" and (v.source:find("^spans[/|]next[/|]activity") or v.source:find("^spans[/|]gap[/|]activity")) then
        v.source="activity"
        if type(v.measure)=="table" and v.measure.field=="seconds" then v.measure=nil end
    end
    -- what is left of something counts from the moment it ends; how long ago something was, from when it was
    if type(v.source)=="string" and type(v.measure)=="table" and v.measure.clock~=nil and type(v.measure.field)=="string" then
        local fields=ns.WorkspaceQuery.sourceFields(v.source)
        if v.measure.clock=="left" and (v.measure.field=="remaining" or v.measure.field=="duration") and fields.endsAt then v.measure.field,v.measure.clock="endsAt","until" end
        if v.measure.clock=="since" and not fields[v.measure.field] then v.measure.field="t" end
    end
    -- rows named by their moment, with a limit: the last ones, newest first
    if type(v.source)=="string" and (v.sort==nil or v.sort=="key") and type(v.limit)=="number" then
        local first=type(v.group)=="table" and v.group[1] or v.group
        if first=="t" or first=="seq" then v.sort="newest" end
    end
    -- a course is drawn from left to right
    if (v.type=="chart" or v.view=="line" or v.view=="bar" or v.view=="area") and type(v.query)=="table" and v.query.sort=="newest" then v.query.sort="key" end
    -- the reasons of money, named but not asked for as groups
    if (v.view=="pie" or v.view=="bar" or v.view=="list" or v.view=="table") and v.labels=="cause" and type(v.query)=="table" and v.query.source=="money" and v.query.group==nil then v.query.group="cause" end
    -- R4-323: time played, asked for as a set of times made of time played
    if v.source=="span_time" and type(v.span)=="table" and v.span.minus==nil and type(v.span.of)=="table" and #v.span.of==1
        and type(v.span.of[1])=="table" and v.span.of[1].where==nil
        and type(v.span.of[1].source)=="string" and (v.span.of[1].source=="activity" or v.span.of[1].source:find("^spans[/|]%a+[/|]activity")) then
        v.source,v.span="activity",nil
    end
    -- a sum of one thing is that thing
    if (v.op=="add" or v.op=="mul") and type(v.args)=="table" and #v.args==1 and type(v.args[1])=="table" then
        local only=v.args[1]
        v.op,v.args=nil,nil
        for k,x in pairs(only) do v[k]=x end
    end
    -- a measure standing alone as a formula: the balance is known to one source only
    if type(v.formula)=="table" and v.formula.op==nil and v.formula.query==nil and v.formula.const==nil and type(v.formula.agg)=="string" then
        local m=v.formula
        if (type(m.of)=="table" and m.of.field or m.field)=="balance" then v.formula={query={source="wallet",measure=m}} end
    end
    -- (the guide explains the words in brackets: "value (largest first)")
    if type(v.source)=="string" and type(v.sort)=="string" then v.sort=v.sort:match("^(%l+) %(.*%)$") or v.sort end
    if type(v.source)=="string" and v.sort=="desc" then v.sort="value" end
    -- a unit nobody knows: what is counted or measured has one already
    if type(v.formula)=="table" and v.formula.op=="mul" and (v.unit=="%" or v.unit=="percent" or v.unit=="ratio" and v.colors==nil) then
        local a=type(v.formula.args)=="table" and #v.formula.args==2 and v.formula.args
        local at=a and (type(a[1])=="table" and a[1].const==100 and 2 or type(a[2])=="table" and a[2].const==100 and 1)
        -- a share is written in percent by itself
        if at and v.colors==nil and type(a[at])=="table" and a[at].op=="div" then v.formula,v.unit=a[at],"ratio"
        elseif v.unit~="ratio" then v.unit="number" end
    end
    if type(v.unit)=="string" and not S.UNITS[v.unit] and (type(v.formula)=="table" or type(v.query)=="table") then v.unit=nil end
    -- a menu shows the names behind the numbers by itself
    if v.type=="control" and v.control=="select" and v.unit=="text" then v.unit=nil end
    -- the pieces of a surface written beside it instead of inside
    if v.view=="canvas" and v.canvas==nil and type(v.items)=="table" then v.canvas,v.items={items=v.items},nil end
    -- R4-324: life, mana and other live values of the game have a piece of their own
    if v.type=="value" and type(v.formula)=="table" and type(v.formula.game)=="string" and next(v.formula,next(v.formula))==nil
        and ns.WorkspaceLive and ns.WorkspaceLive.GAME[v.formula.game] then
        v.type,v.show,v.formula,v.unit,v.empty="live",v.formula.game,nil,nil,nil
    end
    -- a goal typed in gold: the field shows gold, its formulas count in copper
    if type(v.canvas)=="table" and type(v.canvas.items)=="table" then
        for _,p in ipairs(v.canvas.items) do
            if type(p)=="table" and p.type=="control" and p.control=="number" and p.unit~=nil then
                local whole=p.unit=="copper" and type(p.var)=="string"
                for _,k in ipairs({"value","min","max","step"}) do if p[k]~=nil and (type(p[k])~="number" or p[k]%10000~=0) then whole=false end end
                local refs={}
                local function walk(n,depth)
                    for k,x in pairs(n) do
                        if type(x)=="table" and x~=p then
                            if x.var==p.var and next(x,next(x))==nil then
                                if type(k)=="number" and depth>0 or k=="barMax" or k=="formula" then refs[#refs+1]={n,k} else whole=false end
                            elseif x.variable==p.var then whole=false
                            elseif depth<16 then walk(x,depth+1) end
                        end
                    end
                end
                if whole then walk(v,0) end
                if whole then
                    for _,k in ipairs({"value","min","max","step"}) do if p[k] then p[k]=p[k]/10000 end end
                    for _,r in ipairs(refs) do r[1][r[2]]={op="mul",args={{var=p.var},{const=10000}}} end
                end
                p.unit=nil
            end
        end
    end
    -- a heading on one piece of a surface becomes a text above it, in the space of the piece
    if type(v.canvas)=="table" and type(v.canvas.items)=="table" then
        local heads={}
        for _,p in ipairs(v.canvas.items) do
            if type(p)=="table" and (p.type=="value" or p.type=="table") then
                local name=type(p.title)=="string" and p.title or type(p.label)=="string" and p.label
                if name and type(p.x)=="number" and type(p.y)=="number" and type(p.w)=="number" and type(p.h)=="number" then
                    local h=math.floor(math.min(90,p.h*0.35))
                    if name~="" then heads[#heads+1]={type="text",x=p.x,y=p.y,w=p.w,h=h,text=name,align=p.align,visible=S.copy(p.visible)} end
                    if name~="" then p.y,p.h=p.y+h,p.h-h end
                    p.title,p.label=nil,nil
                end
            end
        end
        for _,t in ipairs(heads) do v.canvas.items[#v.canvas.items+1]=t end
    end
    -- the title of an element has a place of its own
    local head=v.omniview==S.FORMAT2 and type(v.parts)=="table" and v.parts.title
    if type(head)=="table" and type(head.text)=="string" then
        if v.title==nil or v.title=="" then v.title=head.text end
        head.text=nil
        if next(head)==nil then v.parts.title=nil end
        if next(v.parts)==nil then v.parts=nil end
    end
    if type(v.model)=="table" and v.model.who~="group" then v.model.self=nil end
    -- some sources know the map a thing happened on, not the area
    local place=type(v.source)=="string" and ns.WorkspaceProvider.sources[v.source]
    if place and place.fields and not place.fields.zone and place.fields.map then
        if v.group=="zone" then v.group="map" end
        for i,g in pairs(type(v.group)=="table" and v.group or {}) do if g=="zone" then v.group[i]="map" end end
    end
    -- a length of time is no time of day
    if v.unit=="time" and type(v.formula)=="table" and not S.usesClock(v.formula) and ns.WorkspaceQuery.check(v.formula)=="seconds" then v.unit="seconds" end
    -- experience under its own name where only one field holds it
    if at and type(v.measure)=="table" and v.measure.field=="xp" and not at.fields.xp then
        local only,several
        for name,meta in pairs(at.fields) do if meta[2]=="xp" then several,only=only~=nil,name end end
        if only and not several then v.measure.field=only end
    end
    -- R4-316: the difference of two lengths of time may be below zero; "countdown" (what is left) ends at zero
    if v.unit=="countdown" and type(v.formula)=="table" and v.formula.op=="sub" and not S.usesClock(v.formula) then v.unit="seconds" end
    -- the clock form of durations belongs to the whole element, not to one piece
    if type(v.canvas)=="table" and type(v.canvas.items)=="table" and (v.style==nil or type(v.style)=="table") then
        for _,p in pairs(v.canvas.items) do
            if type(p)=="table" and type(p.durationClock)=="boolean" then
                v.style=v.style or {}
                if v.style.durationClock==nil then v.style.durationClock=p.durationClock end
                p.durationClock=nil
            end
            if type(p)=="table" and type(p.style)=="table" and type(p.style.durationClock)=="boolean" then
                v.style=v.style or {}
                if v.style.durationClock==nil then v.style.durationClock=p.style.durationClock end
                p.style.durationClock=nil
                if next(p.style)==nil then p.style=nil end
            end
        end
    end
    -- so does the unit lengths, times or money are written in
    if type(v.canvas)=="table" and type(v.canvas.items)=="table" and (v.style==nil or type(v.style)=="table") then
        for _,p in pairs(v.canvas.items) do
            local st=type(p)=="table" and p.type=="value" and type(p.style)=="table" and p.style
            if st and type(st.numbers)=="string" and (v.style==nil or v.style.numbers==nil or v.style.numbers==st.numbers) then
                v.style=v.style or {}
                v.style.numbers,st.numbers=st.numbers,nil
                if next(st)==nil then p.style=nil end
            end
        end
    end
    -- "starts folded" without saying to what: to where its pieces stand while folded, else to the band at the top
    local fold=type(v.items)=="table" and v.collapse
    if type(fold)=="table" and fold.folded==true and fold.keep==nil and fold.x==nil and fold.y==nil and fold.w==nil and fold.h==nil then
        local x1,y1,x2,y2
        for _,p in pairs(v.items) do
            local r=type(p)=="table" and p.folded
            if type(r)=="table" and tonumber(r.x) and tonumber(r.y) and tonumber(r.w) and tonumber(r.h) then
                x1,y1=math.min(x1 or r.x,r.x),math.min(y1 or r.y,r.y)
                x2,y2=math.max(x2 or 0,r.x+r.w),math.max(y2 or 0,r.y+r.h)
            end
        end
        if x1 then fold.x,fold.y,fold.w,fold.h=x1,y1,x2-x1,y2-y1 else fold.keep=120 end
    end
    -- the button that folds must stay on the folded surface: alone if nothing else does, else the band reaches down to it
    if type(v.items)=="table" and (v.collapse==nil or v.collapse==true or type(v.collapse)=="table") then
        local button,several
        for _,p in pairs(v.items) do if type(p)=="table" and (p.control=="fold" or p.type=="fold") then several,button=button,p end end
        local r=button and not several and type(button.folded)=="table" and button.folded or button
        if button and not several and type(r.x)=="number" and type(r.y)=="number" and type(r.w)=="number" and type(r.h)=="number" then
            local c=type(v.collapse)=="table" and v.collapse or {}
            local band=type(c.keep)=="number" and {x=0,y=0,w=1000,h=c.keep}
                or type(c.x)=="number" and type(c.y)=="number" and type(c.w)=="number" and type(c.h)=="number" and c
            if not band or r.x<band.x or r.y<band.y or r.x+r.w>band.x+band.w or r.y+r.h>band.y+band.h then
                local company=false
                for _,p in pairs(band and v.items or {}) do
                    if type(p)=="table" and p~=button and p.type~="shape" and type(p.y)=="number" and type(p.h)=="number" and p.y>=band.y and p.y+p.h<=band.y+band.h then company=true end
                end
                if company and c.keep then c.keep=math.max(c.keep,r.y+r.h)
                -- a window of its own with other pieces in it was placed on purpose
                elseif not company then c.keep=nil; c.x,c.y,c.w,c.h=r.x,r.y,r.w,r.h end
                v.collapse=c
            end
        end
    end
    -- a rule names a piece directly ("p1") or gives a button another background while it holds
    for _,rule in pairs(type(v.canvas)=="table" and type(v.canvas.items)=="table" and type(v.rules)=="table" and v.rules or {}) do
        local st=type(rule)=="table" and rule.style
        if type(st)=="table" then
            local loose={}
            for k,x in pairs(st) do if type(k)=="string" and k:match("^p[1-9]%d*$") and type(x)=="table" then loose[#loose+1]=k end end
            for _,k in ipairs(loose) do
                if st.parts==nil then st.parts={} end
                if type(st.parts)=="table" and st.parts[k]==nil then st.parts[k],st[k]=st[k],nil end
            end
            for _,part in pairs(type(st.parts)=="table" and st.parts or {}) do
                if type(part)=="table" and part.color==nil and type(part.text)=="string" and part.text:find("^#%x%x%x%x%x%x$") then part.color,part.text=part.text,nil end
            end
            local emptied={}
            for id,part in pairs(type(st.parts)=="table" and st.parts or {}) do
                local p=type(id)=="string" and v.canvas.items[tonumber(id:match("^p(%d+)$") or 0)]
                if type(part)=="table" and type(p)=="table" then
                    local fill=part.background or part.fill or part.bg
                    if fill~=nil and p.type=="control" and p.control=="button" and p.active==nil and type(rule.when)=="table" then
                        p.style=type(p.style)=="table" and p.style or {}
                        p.style.active=type(p.style.active)=="table" and p.style.active or {}
                        p.style.active.fill=p.style.active.fill or fill
                        if type(part.color)=="string" then p.style.active.text=p.style.active.text or part.color; part.color=nil end
                        p.active=S.copy(rule.when)
                    elseif fill~=nil and p.type=="shape" and part.color==nil then part.color=fill end
                    if fill~=nil then part.background,part.fill,part.bg=nil,nil,nil end
                    if next(part)==nil then emptied[#emptied+1]=id end
                end
            end
            for _,id in ipairs(emptied) do st.parts[id]=nil end
            if type(st.parts)=="table" and next(st.parts)==nil then st.parts=nil end
        end
    end
    if type(v.rules)=="table" and type(v.canvas)=="table" then
        for i=#v.rules,1,-1 do
            local r=v.rules[i]
            if type(r)=="table" and type(r.style)=="table" and next(r.style)==nil and r["do"]==nil then table.remove(v.rules,i) end
        end
        if #v.rules==0 then v.rules=nil end
    end
    if type(v.canvas)=="table" and type(v.canvas.items)=="table" then S.mendChoices(v) end
    -- the line below the number has its own key; a rule may still change it
    if v.omniview==S.FORMAT2 and type(v.style)=="table" and type(v.style.caption)=="string" and v.canvas==nil then
        if v.caption==nil then v.caption=v.style.caption end
        v.style.caption=nil
        if next(v.style)==nil then v.style=nil end
    end
    -- a recorded kind of data without its prefix
    if type(v.source)=="string" and v.source:find("^%l+%.[%w%.]+$") and next(ns.WorkspaceQuery.sourceFields(v.source))==nil and next(ns.WorkspaceQuery.sourceFields("raw:"..v.source))~=nil then v.source="raw:"..v.source end
    -- the look of all buttons belongs to the surface
    if type(v.canvas)=="table" and type(v.buttons)=="table" and v.canvas.buttons==nil then v.canvas.buttons,v.buttons=v.buttons,nil end
    -- a period by its bare name (a whole workspace keeps it that way)
    if type(v.range)=="string" and (v.view~=nil or v.source~=nil) and ns.WorkspaceQuery.checkRange({last=v.range}) then v.range={last=v.range} end
    -- "numbers" names a unit; yes or no says nothing
    if type(v.style)=="table" and type(v.style.numbers)=="boolean" then v.style.numbers=nil end
    -- the latest state of a yes/no field, looked for only among its yes rows, would always say yes
    if type(v.source)=="string" and type(v.measure)=="table" and v.measure.agg=="latest" and type(v.where)=="table" then
        for i=#v.where,1,-1 do
            local w=v.where[i]
            if type(w)=="table" and w[1]==v.measure.field and w[2]=="eq" and type(w[3])=="boolean" then table.remove(v.where,i) end
        end
        if #v.where==0 then v.where=nil end
    end
    -- R4-325: an auction carries the name of its item; "sale" and "purchase" say which way the money went
    if v.source=="money" and type(v.where)=="table" then
        local auction=false
        for _,w in pairs(v.where) do auction=auction or type(w)=="table" and w[1]=="cause" and w[2]=="eq" and w[3]=="auction" end
        for i,w in pairs(auction and v.where or {}) do
            if type(w)=="table" and w[1]=="what" and w[2]=="eq" then
                if w[3]=="sale" or w[3]=="sold" then v.where[i]={"income","gt",0}
                elseif w[3]=="purchase" then v.where[i]={"expense","gt",0}; v.where[#v.where+1]={"what","ne","deposit"}; break end
            end
        end
    end
    -- what holds now, and own lists, do not end with the period of the workspace
    if type(v.source)=="string" and v.range==nil and type(v.where)=="table" then
        for _,w in pairs(v.where) do
            if type(w)=="table" and (w[1]=="current" and w[3]==true or v.source=="own_entries" and w[1]=="list") then v.range={last="all"} end
        end
        -- objectives still open: only their newest state, not every step on the way
        if v.source=="quest_objectives" then
            local open,known=false,false
            for _,w in pairs(v.where) do if type(w)=="table" then open=open or w[1]=="done" and w[3]==false; known=known or w[1]=="current" end end
            if open and not known then v.where[#v.where+1]={"current","eq",true}; v.range={last="all"} end
        end
    end
    -- a list by the kind of field ("text") instead of its name
    local from=type(v.source)=="string" and ns.WorkspaceProvider.sources[v.source]
    if from and v.group=="text" and not from.fields.text and from.fields.name then v.group="name" end
    for _,w in pairs(from and not from.fields.text and from.fields.name and type(v.where)=="table" and v.where or {}) do
        if type(w)=="table" and w[1]=="text" then w[1]="name" end
    end
    -- a pace over the period its numbers come from, unless it says another one
    if (v.op=="per_hour" or v.op=="per_minute" or v.op=="rate") and type(v.args)=="table" and v.range==nil and v.run==nil and (v.time==nil or v.time=="elapsed") then
        local Js,range,same=ns.WorkspaceJson,nil,true
        local function look(n,deep)
            if type(n)~="table" or deep>12 then return end
            if type(n.query)=="table" then
                local r=n.query.range
                if type(r)~="table" or range and Js.encode(r)~=Js.encode(range) then same=false else range=r end
            end
            if n.ref then same=false end
            for _,a in pairs(type(n.args)=="table" and n.args or {}) do look(a,deep+1) end
        end
        look(v.args[1],1)
        if same and range then if type(range.run)=="string" then if v.time==nil and v.span==nil then v.run=range.run end else v.range=S.copy(range) end end
    end
    -- R4-270: what fresh models leave out on a surface, wherever only one meaning is possible
    if type(v.items)=="table" then S.mendSurface(v.items); S.mendLayers(v.items) end
    if type(v.source)=="string" and v.source:sub(1,6)=="spans/" then v.source=v.source:gsub("/","|") end
    if (v.show=="key" or v.show=="value") and v.format~=nil and v.type==nil then v.format=nil end
    if type(v.joins)=="table" and type(v.source)=="string" then
        for _,link in pairs(v.joins) do
            if type(link)=="table" and link.missingGroup~=nil and (v.missingGroup==nil or v.missingGroup==link.missingGroup) then
                v.missingGroup,link.missingGroup=link.missingGroup,nil
            end
        end
    end
    -- a pace leaves the pauses of its stopwatch out of the time, so it counts nothing from them either
    if v.op=="rate" and type(v.run)=="string" and type(v.args)=="table" then
        local function inside(node,deep)
            if type(node)~="table" or deep>12 then return end
            local q=node.query
            if type(q)=="table" and type(q.range)=="table" and q.range.run==v.run and q.span==nil then q.span={of={{run=v.run}}} end
            for _,a in pairs(type(node.args)=="table" and node.args or {}) do inside(a,deep+1) end
        end
        inside(v.args[1],1)
    end
    -- signs, texts and arrows on the element stay where they are; other parts belong to the plain table
    local loose,sized=true,true
    for k,part in pairs(type(v.parts)=="table" and v.parts or {}) do
        if k~="labels" and k~="arrows" then
            loose=false
            for key in pairs(type(part)=="table" and part or {}) do if key~="fontSize" and key~="color" and key~="align" then sized=false end end
        end
    end
    -- names of columns are left out where clicks link two tables: the plain table has the same columns by itself
    -- the same holds where title or numbers have a size of their own
    if v.omniview==S.FORMAT2 and v.view=="table" and type(v.columns)=="table" and (v.interaction~=nil or not loose and sized) and v.canvas==nil then
        local plain=true
        for _,c in pairs(v.columns) do if type(c)~="table" or c.show~="key" and c.show~="value" and c.show~="count" and c.show~="share" then plain=false end end
        if plain then
            v.columns=nil
            if type(v.top)=="number" and type(v.query)=="table" then v.query.limit,v.top=v.query.limit or v.top,nil end
        end
    end
    -- what only a table on a surface knows makes it one
    local only=false
    if v.omniview==S.FORMAT2 and v.view=="table" and v.canvas==nil and type(v.query)=="table" then
        for _,k in ipairs(TABLE_ONLY) do if k~="select" and v[k]~=nil then only=true end end
        if only and v.columns==nil and v.interaction==nil and loose then v.columns={{show="key"},{show="value"}} end
    end
    -- a "heatmap" of weekday and hour is a grid of boxes; the view of that name belongs to the map
    if v.omniview==S.FORMAT2 and (v.view=="heatmap" or v.view=="table") and type(v.query)=="table" and S.weekGrid(v.query) and v.canvas==nil and v.formula==nil then
        v.view,v.cells,v.columns="table",nil,v.columns or {{show="key"},{show="value",unit=v.unit}}
    end
    if v.omniview==S.FORMAT2 and v.view=="table" and type(v.columns)=="table" and type(v.query)=="table"
        and v.canvas==nil and loose and v.interaction==nil and v.formula==nil then
        v.view,v.canvas="canvas",{items={{type="table",x=0,y=0,w=1000,h=1000,query=v.query,columns=v.columns}}}
        for _,k in ipairs(TABLE_ONLY) do v.canvas.items[1][k],v[k]=v[k],nil end
        -- the unit of the element is the unit of its value column
        for _,c in pairs(v.columns) do if type(c)=="table" and c.show=="value" and c.unit==nil then c.unit=v.unit end end
        v.query,v.columns,v.unit=nil,nil,nil
        S.mendSurface(v.canvas.items)
    end
    return v
end

-- R4-328: what I own, carry or have reached now does not end with the session, and a menu of my characters names all of
-- them. Only where neither the query nor its element speaks of a period; runs last, so that no neighbour borrows it.
local STANDS={wallet=true,bag_items=true,bag_value=true,standings=true,gear=true}
function S.mendNow(v)
    for _,c in ipairs(type(v.components)=="table" and v.components or {v}) do
        local function look(n,depth)
            if type(n)~="table" or depth>24 then return end
            if type(n.source)=="string" and n.range==nil and n.span==nil then
                local m=type(n.measure)=="table" and n.measure or {}
                local newest=m.agg=="latest" or type(m.of)=="table" and m.of.agg=="latest"
                if n.source=="bag_items" or STANDS[n.source] and newest then n.range={last="all"} end
            end
            if n.control=="select" and type(n.query)=="table" and n.query.group=="actor" and n.query.range==nil and n.query.span==nil then n.query.range={last="all"} end
            for k,x in pairs(n) do if k~="range" then look(x,depth+1) end end
        end
        if type(c)=="table" and c.range==nil then look(c,0) end
    end
end

-- R4-270: "select" belongs to a table on a canvas. On a table element it means the same as a click that others listen to:
-- the elements that filter by {"var":NAME} get "listen" with their field, the table gets "send".
function S.mendLinks(v)
    local K,list=ns.WorkspaceControls,type(v.components)=="table" and v.components or {v}
    for _,c in ipairs(list) do
        local name=type(c)=="table" and c.view=="table" and c.canvas==nil and K.validName(c.select) and c.select
        if name and type(c.query)=="table" and type(c.query.group)=="string" then
            local heard=false
            for _,r in ipairs(list) do
                if r~=c and type(r)=="table" and r.interaction==nil and r.canvas==nil then
                    local field,plain,hits=nil,true,{}
                    local function look(n,depth)
                        if type(n)~="table" or depth>24 then return end
                        for i,w in ipairs(type(n.where)=="table" and n.where or {}) do
                            if type(w)=="table" and K.isVar(w[3]) and w[3].var==name then
                                if w[2]~="eq" or type(w[1])~="string" or field and field~=w[1] then plain=false end
                                field=w[1]; hits[#hits+1]={n,i}
                            end
                        end
                        for _,x in pairs(n) do look(x,depth+1) end
                    end
                    look(r,0)
                    if field and plain then
                        for i=#hits,1,-1 do table.remove(hits[i][1].where,hits[i][2]); if #hits[i][1].where==0 then hits[i][1].where=nil end end
                        r.interaction={listen=name,field=field}; heard=true
                        -- the click reaches the listener by itself; as a condition its name would never come true
                        local see=r.visible
                        if type(see)=="table" and see.variable==name and see.equals==nil then r.visible=nil end
                    end
                end
            end
            if heard and c.interaction==nil then c.interaction={send=name} end
            c.select=nil
        end
    end
end

-- R4-268: long answers of an AI often carry one closing bracket too many. It stands in the last run of brackets before the
-- place where reading stopped; it is left out only when exactly one text without it can be read.
local function lessOne(text,why)
    local Js,stop=ns.WorkspaceJson,why and tonumber(why.at)
    if not stop then return nil end
    local from,found=stop,nil
    while from>1 and stop-from<24 and not text:sub(from,from):find("[%]}]") do from=from-1 end
    for i=from,math.max(1,from-24),-1 do
        local c=text:sub(i,i)
        if c:find("[%]}]") then
            -- of equal neighbours one is enough
            if text:sub(i+1,i+1)~=c or i==from then
                local v=Js.decode(text:sub(1,i-1)..text:sub(i+1))
                if v~=nil then if found~=nil then return nil end; found=v end
            end
        elseif not c:find("%s") then break end
    end
    return found
end
-- R4-270: a piece closed once too often ("}]" twice): what follows then stands one level too high, so reading stops much
-- later. The surplus pair is left out only when exactly one text without it can be read.
local function lessTwo(text,why)
    local Js,stop=ns.WorkspaceJson,why and tonumber(why.at)
    if not stop or #text>65536 then return nil end
    local found,tries,at=nil,0,stop
    while at>1 and tries<60 do
        local last=text:sub(1,at):match("^.*()}%s*%]")
        if not last then break end
        local stopAt=text:find("]",last,true)
        local rest=text:sub(1,last-1)..text:sub(stopAt+1)
        -- the same pair further left in one run gives the same text
        if not text:sub(1,last-1):find("}%]$") then
            tries=tries+1
            local v=Js.decode(rest)
            if v~=nil then if found~=nil then return nil end; found=v end
        end
        at=last-1
    end
    return found
end
function S.decode(text)
    if type(text)=="string" then text=text:gsub("^%s+",""):gsub("%s+$","") end
    local v,why=ns.WorkspaceJson.decode(text)
    if v==nil and type(text)=="string" then v=lessOne(text,why) or lessTwo(text,why) end
    return v,why
end
-- Text input (JSON) -> {components=..., package=name?} or nil, errors.
-- R4-293: looks an AI writes where they do not exist, or with a value that is none. Without them the element is the
-- same, so they are left out and named in the import window; everything that has a meaning stays an error.
local LOOKS={}
for name in ([[accent align axis background barColor barWide bold border borderColor borderWidth caption color cornerRadius
    description display_name durationClock even fit fontSize fontWeight font gap grid header heat icon labels legend line lineHeight
    lines look margin number opacity outline padding placeholder radius round rounded role shadow shortNumbers size sortable stroke
    style textAlign textColor theme thick tip title tooltip track transparent valueLabels width zIndex]]):gmatch("%S+") do LOOKS[name]=true end
function S.forgive(c,left)
    if type(c)~="table" then return end
    for _=1,12 do
        local clean,errs=S.validate(c)
        if clean then return end
        local changed=false
        local function drop(t,key,where)
            if type(t)=="table" and LOOKS[key] and t[key]~=nil then
                t[key]=nil; changed=true
                left[#left+1]=where and key.." ("..where..")" or key
            end
        end
        for _,e in ipairs(errs) do
            local detail=type(e.detail)=="string" and e.detail or ""
            if e.code=="unknown-key" or e.code=="text" then drop(c,detail)
            elseif e.code=="style" then
                -- every key there is a look
                if type(c.style)=="table" and c.style[detail]~=nil then c.style[detail]=nil; changed=true; left[#left+1]=detail end
            elseif e.code=="canvas" and type(c.canvas)=="table" and type(c.canvas.items)=="table" then
                for part in (detail..";"):gmatch("(.-);%s*") do
                    local n,rest=part:match("^items (%d+): (.*)$")
                    local p=n and c.canvas.items[tonumber(n)]
                    -- the first word names the key; a title of a table or value is no look: its text would be missing
                    local key=rest and rest:match("^(%a+)")
                    -- of a style only what is wrong in it
                    local inner=key=="style" and rest:match("^style (%w+)")
                    if p and inner and type(p.style)=="table" and p.style[inner]~=nil then
                        p.style[inner]=nil; changed=true; left[#left+1]=inner.." ("..n..")"
                    elseif p and key and key~="title" and key~="role" then drop(p,key,n) end
                end
            end
        end
        if not changed then return end
    end
end
-- Everything an answer goes through before the check: help where only one thing can be meant, then the looks.
function S.ready(v)
    local left={}
    if type(v)~="table" then return left end
    S.mendRoot=v
    local ok,err=pcall(function() S.mend(v); S.mendNow(v); S.mendLinks(v) end)
    S.mendRoot=nil
    if not ok then error(err,0) end
    for _,c in ipairs(type(v.components)=="table" and v.components or v.view~=nil and {v} or {}) do S.forgive(c,left) end
    return left
end
function S.parse(text)
    local v,why=S.decode(S.importText(text))
    if v==nil then return nil,{{code="json",detail=why and why.msg,line=why and why.line,col=why and why.col}} end
    if type(v)~="table" then return nil,{{code="not-object"}} end
    local left=S.ready(v)
    if v.omniview==S.PACKAGE then
        for k in pairs(v) do if k~="omniview" and k~="name" and k~="components" then return nil,{{code="unknown-key",detail=tostring(k)}} end end
        if type(v.components)~="table" or #v.components==0 or #v.components>S.MAX_PACKAGE then return nil,{{code="package"}} end
        local out,ids={},{}
        for i,c in ipairs(v.components) do
            local clean,errs=S.validate(c)
            if not clean then
                for _,e in ipairs(errs) do e.index=i end
                return nil,errs
            end
            if ids[clean.id] then return nil,{{code="duplicate-id",detail=clean.id}} end
            ids[clean.id]=true
            out[#out+1]=clean
        end
        return {components=out,package=plain(v.name,S.MAX_TITLE),left=left}
    end
    local clean,errs=S.validate(v)
    if not clean then return nil,errs end
    return {components={clean},left=left}
end

function S.encode(def,pretty) return ns.WorkspaceJson.encode(def,pretty) end
function S.encodePackage(name,defs,pretty)
    return ns.WorkspaceJson.encode({omniview=S.PACKAGE,name=name,components=defs},pretty)
end

-- Built-in library ----------------------------------------------------------------------------------
local function sum(source,field) return {query={source=source,measure={agg="sum",field=field}}} end
local function C(id,de,en,view,body)
    local d={omniview=S.FORMAT,id=id,title=de,view=view,builtin=true,titles={de=de,en=en}}
    for k,v in pairs(body) do d[k]=v end
    return d
end
S.BUILTIN={
    C("kills","Kills","Kills","metric",{formula={query={source="kills"}}}),
    C("net-gold","Netto-Gold","Net gold","metric",{formula=sum("money","amount")}),
    C("active-time","Aktive Spielzeit","Active play time","metric",{formula={query={source="activity"}},caption="active"}),
    C("combat-time","Belegte Kampfzeit","Observed time in combat","metric",{formula={query={source="combat_time"}}}),
    C("income","Einnahmen","Income","metric",{formula=sum("money","income")}),
    C("expense","Ausgaben","Expenses","metric",{formula=sum("money","expense")}),
    C("xp","Erfahrung","Experience","metric",{formula=sum("xp","amount")}),
    C("zone-changes","Gebietswechsel","Zone changes","metric",{formula={query={source="zones"}}}),
    C("pvp-match-honor","Eigene Ehre aus Schlachtfeldergebnissen","Own honor from battleground results","metric",
        {formula={query={source="pvp_match",measure={agg="sum",field="honor"}}}}),
    C("players-distinct","Verschiedene Spieler gesehen","Distinct players seen","metric",{formula={query={source="players",measure={agg="distinct",field="guid"}}}}),
    C("deaths","Eigene Tode","Own deaths","metric",{formula={query={source="life",where={{"state","eq","dead"}}}}}),
    C("gear-changes","Verschiedene getragene Gegenstände","Distinct items worn","metric",{formula={query={source="gear",measure={agg="distinct",field="item"}}}}),
    C("pet-level","Höchste Begleiterstufe","Highest pet level","metric",{formula={query={source="pets",measure={agg="max",field="level"}}}}),
    C("fishing-catches","Angelfänge","Fishing catches","metric",{formula={query={source="fishing"}}}),
    -- R4-41 (owner 13.12.2026): only atomic values are delivered; composite ones are built in the creator
    -- (sentence builder, advanced mode with per hour and valuation, live map, added values).
    C("mob-kinds","Gegnerarten","Enemy types","metric",{formula={query={source="kills",measure={agg="distinct",field="name"}}}}),
    C("current-zone","Aktuelles Gebiet","Current zone","metric",{unit="map",formula={query={source="zones",measure={agg="latest",field="map"},range={last="session"}}}}),
    C("zones-visited","Besuchte Gebiete","Zones visited","metric",{formula={query={source="zones",measure={agg="distinct",field="zone"}}}}),
    C("subzones-visited","Besuchte Orte","Places visited","metric",{formula={query={source="zones",measure={agg="distinct",field="subzone"}}}}),
    C("loot-gold","Beutegold","Loot gold","metric",{formula={query={source="money",where={{"cause","in",{"loot","loot-model"}}},measure={agg="sum",field="income"}}}}),
    C("vendor-gold","Händlererlös","Vendor income","metric",{formula={query={source="money",where={{"cause","eq","merchant"}},measure={agg="sum",field="income"}}}}),
    C("auction-net","Auktionshaus netto","Auction house net","metric",{formula={query={source="money",where={{"cause","eq","auction"}},measure={agg="sum",field="amount"}}}}),
    C("travel-cost","Reisekosten","Travel costs","metric",{formula={query={source="money",where={{"cause","eq","taxi"}},measure={agg="sum",field="expense"}}}}),
    C("loot-gold-above","Beutegold von höherstufigen Gegnern","Loot gold from higher-level enemies","metric",{formula={query={source="money",where={{"cause","eq","loot"},{"levelDiff","gt",0}},measure={agg="sum",field="income"}}}}),
    C("crafted-sales","Erlös aus Selbstgemachtem","Income from own crafts","metric",{formula={query={source="money",where={{"crafted","eq",true}},measure={agg="sum",field="income"}}}}),
    C("kills-above","Kills über eigener Stufe","Kills above own level","metric",{formula={query={source="kills",where={{"levelDiff","gt",0}}}}}),
    -- R4-43 (owner 13.12.2026): more single values, so damage, healing, jumps and the like are there as blocks
    C("damage-done","Verursachter Schaden","Damage done","metric",{formula={query={source="combat_minutes",measure={agg="sum",field="done"}}}}),
    C("damage-taken","Erlittener Schaden","Damage taken","metric",{formula={query={source="combat_minutes",measure={agg="sum",field="taken"}}}}),
    C("healing-done","Heilung","Healing done","metric",{formula={query={source="combat_minutes",measure={agg="sum",field="healed"}}}}),
    C("loot-pieces","Beute (Stück)","Loot (pieces)","metric",{formula={query={source="loot",measure={agg="sum",field="quantity"}}}}),
    C("loot-value","Beutewert","Loot value","metric",{formula={query={source="loot",measure={agg="sum",field="value"}}}}),
    C("crafted-pieces","Hergestelltes (Stück)","Crafted (pieces)","metric",{formula={query={source="crafts",measure={agg="sum",field="count"}}}}),
    C("distance","Strecke (Yards)","Distance (yards)","metric",{formula={query={source="movement",measure={agg="sum",field="yards"}}}}),
    C("jumps","Fallphasen","Falling episodes","metric",{formula={query={source="movement",measure={agg="sum",field="jumps"}}}}),
    C("glide-time","Gleitzeit (Spielsignal)","Gliding time (client signal)","metric",{formula={query={source="movement",measure={agg="sum",field="glideSeconds"}}}}),
    C("quests-done","Abgegebene Quests","Quests turned in","metric",{formula={query={source="quests",where={{"state","eq","turned-in"}}}}}),
    C("achievements","Erfolge","Achievements","metric",{formula={query={source="achievements"}}}),
    C("achievement-points","Erfolgspunkte","Achievement points","metric",{formula={query={source="achievements",measure={agg="sum",field="points"}}}}),
    C("collection-unlocks","Sammlungszugänge","Collection unlocks","metric",{formula={query={source="collection"}}}),
    C("honor-kills","Ehrenhafte Siege (Schlachtfeld)","Honorable kills (battleground)","metric",{formula={query={source="pvp_match",measure={agg="sum",field="honorableKills"}}}}),
    C("groupmates-seen","Verschiedene Gruppenmitglieder","Distinct group members","metric",{formula={query={source="groupmates",measure={agg="distinct",field="name"}}}}),
}
-- QA-036 (owner 15.12.2026): a few ready-made evaluations, listed apart from the building blocks under
-- "Ready-made". Deliberately short: the many combinations of R4-41 are built in the creator.
local function perHour(formula) return {op="per_hour",args={formula}} end
local LOOT={"cause","in",{"loot","loot-model"}}
-- new dungeon and raid copies that still count towards the five an hour
local function INSTANCES(agg)
    return {query={source="dungeon_visits",measure={agg=agg,field="freeAt",clock="until"}}}
end
S.PREMADE={
    C("pre-gold-hour","Gold pro Stunde","Gold per hour","metric",{caption="per-active",formula=perHour(sum("money","amount"))}),
    C("pre-loot-hour","Beutewert pro Stunde","Loot value per hour","metric",{caption="per-active",formula=perHour(sum("loot","value"))}),
    C("pre-xp-hour","Erfahrung pro Stunde","Experience per hour","metric",{caption="per-active",formula=perHour(sum("xp","amount"))}),
    C("pre-kills-hour","Kills pro Stunde","Kills per hour","metric",{caption="per-active",formula=perHour({query={source="kills"}})}),
    C("pre-gold-kill","Beutegold je Kill","Loot gold per kill","metric",{formula={op="div",args={
        {query={source="money",where={LOOT},measure={agg="sum",field="income"}}},{query={source="kills"}}}}}),
    C("pre-gold-cause","Gold nach Anlass","Gold by cause","list",{labels="cause",query={source="money",group="cause",measure={agg="sum",field="amount"},limit=8}}),
    C("pre-gold-day","Gold je Tag","Gold per day","bar",{query={source="money",group="day",measure={agg="sum",field="amount"},sort="key",limit=14}}),
    C("pre-top-mobs","Häufigste Gegner","Most killed enemies","list",{query={source="kills",group="name",limit=8}}),
    C("pre-loot-type","Beutewert nach Warenart","Loot value by item type","pie",{query={source="loot",group="subclassName",measure={agg="sum",field="value"},limit=10}}),
    C("pre-damage-ability","Schaden je Fähigkeit","Damage by ability","canvas",{omniview=S.FORMAT2,canvas={items={
        {type="live",show="spells",x=20,y=15,w=960,h=970,size=12}}}}),
    C("pre-damage-ability-history","Historischer Schaden je Fähigkeit","Historical damage by ability","table",
        {range={days=30},query={source="combat_damage",group="ability",measure={agg="sum",field="damage"},limit=12}}),
    C("pre-damage-time","Schaden über Zeit","Damage over time","line",{range={days=30},query={source="combat_minutes",group="day",measure={agg="sum",field="done"},sort="key",limit=31}}),
    C("pre-damage-player","Schaden je Spieler","Damage by player","table",{range={days=30},query={source="combat_group",group="player",measure={agg="sum",field="damage"},limit=12}}),
    C("pre-damage-source","Schaden je Quelle","Damage by source","table",{range={days=7},query={source="combat_events",group="sourceName",
        measure={agg="sum",field="amount"},limit=12,where={{"eventType","contains","_DAMAGE"},{"eventType","ne","SWING_DAMAGE_LANDED"}}}}),
    C("pre-damage-hits","Treffer für Treffer","Hit by hit","bar",{range={days=7},query={source="combat_events",group="eventKey",
        measure={agg="sum",field="amount"},sort="key",limit=40,where={{"eventType","contains","_DAMAGE"},{"eventType","ne","SWING_DAMAGE_LANDED"}}}}),
    -- plan block 4 (16.12.2026): keys, gathering, bag contents, ammunition, pets and dungeons
    C("pre-key-spell","Zauber je Taste","Spells by key","table",{range={days=7},query={source="key_use",group="keySpell",measure={agg="count"},limit=20}}),
    C("pre-key-count","Meistgenutzte Tasten","Most used keys","bar",{range={days=7},query={source="key_use",group="key",measure={agg="count"},limit=15}}),
    C("pre-bag-value","Wert des Tascheninhalts","Value of the bags","metric",{range={last="all"},formula={query={source="bag_value",where={{"bagPlace","eq","carried"}},measure={agg="latest",field="marketValue"}}}}),
    C("pre-bag-items","Wertvollstes in Taschen und Bank","Most valuable in bags and bank","table",{range={last="all"},query={source="bag_items",group="item",measure={agg="sum",field="marketValue"},limit=15}}),
    C("pre-wealth","Gold und Tascheninhalt zusammen","Gold and bags together","metric",{range={last="all"},formula={op="add",args={
        {query={source="wallet",measure={agg="latest",field="balance"}}},{query={source="bag_value",where={{"bagPlace","eq","carried"}},measure={agg="latest",field="marketValue"}}}}}}),
    C("pre-gather-node","Gesammelt nach Vorkommen","Gathered by node","table",{range={days=30},query={source="gather",group="node",measure={agg="count"},limit=15}}),
    C("pre-gather-map","Wo ich gesammelt habe","Where I gathered","map",{omniview=S.FORMAT2,range={days=30},mapLayers={
        {kind="points",query={source="gather",where={{"gatherKind","in",{"herb","ore"}}}},color="#66d973"}}}),
    C("pre-ammo-combat","Munition im Kampf je Stunde","Ammunition in combat per hour","metric",{caption="per-active",formula=perHour({query={source="ammo",where={{"inCombat","eq",true}},measure={agg="sum",field="spent"}}})}),
    C("pre-pet-damage","Schaden meiner Begleiter","Damage of my pets","table",{range={days=30},query={source="combat_damage",group="ability",where={{"pet","eq",true}},measure={agg="sum",field="damage"},limit=12}}),
    -- R4-219: the opponent while the fight runs, and how the fights against players went
    C("pre-pvp-live","Gegner live","Opponent live","canvas",{omniview=S.FORMAT2,range={last="all"},canvas={background={shape="round",radius=12},items={
        {type="live",show="target",x=30,y=20,w=560,h=130,size=22,align="LEFT"},{type="live",show="class",x=30,y=150,w=560,h=90,size=14,align="LEFT",color="#9fb4c8"},
        {type="live",show="taken",x=600,y=20,w=370,h=130,size=26,align="RIGHT",color="#ff6b5e"},{type="live",show="done",x=600,y=150,w=370,h=90,size=16,align="RIGHT",color="#66d973"},
        {type="live",show="attackers",x=30,y=270,w=940,h=560,size=12},
        {type="control",control="now",var="pvplive",label="Reset",x=30,y=870,w=400,h=100,size=13},
        {type="live",show="time",x=600,y=870,w=370,h=100,size=14,align="RIGHT",color="#9fb4c8"}}}}),
    C("pre-attackers","Wer mir Schaden gemacht hat","Who damaged me","table",{range={last="all"},query={source="attackers",where={{"isPlayer","eq",true}},group={"name","class"},measure={agg="sum",field="damage"},limit=15}}),
    C("pre-dungeon-damage","Schaden je Dungeon","Damage by dungeon","table",{range={days=30},query={source="combat_minutes",group="instanceName",measure={agg="sum",field="done"},limit=12}}),
    -- R4-88: what OmniView itself costs, measured per trigger (Journal/Economy.lua, E.measure)
    C("pre-own-cost","Rechenzeit von OmniView","Computing time of OmniView","table",{range={days=7},query={source="raw:economy.performance",group="signal",
        measure={agg="sum",field="totalUs"},limit=20}}),
    C("pre-look-target","Aussehen des Ziels","Look of the target","model",{omniview=S.FORMAT2,model={who="target"}}),
    C("pre-look-latest","Zuletzt inspizierter Spieler","Last inspected player","model",{omniview=S.FORMAT2,model={who="latest"}}),
    -- QA-127/128: figures of the group, and displays that only appear when something happens
    C("pre-look-group","Meine Gruppe als Figuren","My group as figures","model",{omniview=S.FORMAT2,model={who="group",self=true}}),
    C("pre-look-kill","Besiegter Spieler (10 Sekunden)","Defeated player (10 seconds)","model",{omniview=S.FORMAT2,model={who="last-kill"},
        visible={event="player-kill",seconds=10}}),
    C("pre-loot-flash","Wertvolle Beute (10 Sekunden)","Valuable loot (10 seconds)","timeline",{omniview=S.FORMAT2,range={minutes=10},
        query={source="loot",where={{"marketValue","ge",5000}},limit=3},visible={event="loot",over=5000,seconds=10}}),
    -- E20/E21: map layers (Workspace/MapLayers.lua)
    C("pre-map-routes","Meine Wege: heute und gestern","My trails: today and yesterday","map",{omniview=S.FORMAT2,mapLayers={
        {kind="path",range={last="yesterday"},color="#4ad4f2",alpha=0.7},{kind="path",range={last="today"},color="#66d973"}}}),
    C("pre-map-speed","Weg nach Tempo","Trail by speed","map",{omniview=S.FORMAT2,range={days=7},mapLayers={{kind="path",value="speed"}}}),
    C("pre-map-kills","Kills auf der Karte","Kills on the map","map",{omniview=S.FORMAT2,range={days=30},mapLayers={
        {kind="points",query={source="kills"},color="#f26685"}}}),
    C("pre-map-encounters","Orte der Spielerbegegnungen","Places of player encounters","map",{omniview=S.FORMAT2,range={days=30},mapLayers={
        {kind="points",query={source="players"},color="#4ad4f2"}}}),
    C("pre-map-loot","Beutewert und eigener Weg","Loot value and own trail","map",{omniview=S.FORMAT2,range={days=7},mapLayers={
        {kind="cells",query={source="loot",measure={agg="sum",field="value"}},color="#ffad3b"},{kind="path",color="#f0f0f5",alpha=0.8}}}),
    -- R4-189: what still runs. "left" and "until" count down by themselves and drop what has run out.
    C("pre-lockouts","Instanzsperren mit Restzeit","Instance lockouts with time left","table",{omniview=S.FORMAT2,range={last="all"},unit="countdown",
        query={source="list:instance.lockouts",group={"name","difficulty","progress"},where={{"current","eq",true},{"locked","eq",true}},
            measure={agg="latest",field="remaining",clock="left"},sort="asc",limit=20}}),
    C("pre-dungeon-cap","Instanzen diese Stunde","Instances this hour","canvas",{omniview=S.FORMAT2,range={last="all"},scope="all",
        description="New dungeon and raid copies of the last hour. The client allows five. Below: when the next place is free again.",
        canvas={background={shape="round",radius=12},items={
            {type="value",x=40,y=60,w=440,h=440,size=34,formula=INSTANCES("count"),unit="count",align="RIGHT"},
            {type="text",x=500,y=60,w=460,h=440,size=34,text="/ 5",align="LEFT"},
            {type="text",x=40,y=560,w=300,h=340,size=15,text="+1",align="RIGHT"},
            {type="value",x=360,y=560,w=600,h=340,size=15,formula=INSTANCES("min"),unit="countdown",align="LEFT"}}}}),
    C("pre-dungeon-visits","Dungeonbesuche je Dungeon","Dungeon visits by dungeon","table",{range={days=30},query={source="dungeon_visits",group="instanceName",where={{"fresh","eq",true}},measure={agg="count"},limit=20}}),
    C("pre-dungeon-time","Dauer je Dungeon im Schnitt","Average time by dungeon","table",{range={days=30},query={source="dungeon_visits",group="instanceName",measure={agg="avg",field="seconds"},limit=20}}),
    C("pre-reputation","Ruf jetzt","Reputation now","table",{range={last="all"},query={source="standings",group="name",where={{"list","eq","faction"},{"current","eq",true}},measure={agg="latest",field="value"},limit=40}}),
    C("pre-buffs","Laufende Effekte mit Restzeit","Running effects with time left","table",{omniview=S.FORMAT2,range={last="all"},unit="countdown",
        query={source="auras",group="spell",measure={agg="latest",field="endsAt",clock="until"},sort="asc",limit=30}}),
    C("pre-cooldowns","Abklingzeiten mit Restzeit","Cooldowns with time left","table",{omniview=S.FORMAT2,range={last="all"},unit="countdown",
        query={source="raw:cooldown.start",group="spell",where={{"kind","eq","spell"}},measure={agg="latest",field="endsAt",clock="until"},sort="asc",limit=30}}),
    C("pre-income-pie","Einnahmen nach Anlass","Income by cause","pie",{query={source="money",group="cause",where={{"income","gt",0}},measure={agg="sum",field="income"},limit=8}}),
    C("pre-xp-day","Erfahrung im Verlauf","Experience over time","line",{range={days=30},query={source="xp",group="day",measure={agg="sum",field="amount"},sort="key",limit=30}}),
    C("pre-loot-heat","Beutewert als Wärmekarte","Loot value as a heat map","heatmap",{omniview=S.FORMAT2,range={days=30},query={source="loot",measure={agg="sum",field="value"}}}),
    C("pre-death-killer","Tode nach Verursacher","Deaths by killer","table",{range={days=30},query={source="combat_deaths",group="killer",measure={agg="count"},limit=12}}),
}
-- Starter workspaces (M8, R4-26): name, range and placed library ids; filled by Workspace/Templates.lua.
S.STARTERS={}
-- R4-240/R4-247: headings, icons and arrows between the elements (notes); free = {x,y,w,h} are pixels of a free page
S.STARTER_GROUPS={}
function S.starter(id)
    for _,s in ipairs(S.STARTERS) do if s.id==id then return s end end
end
-- A heading that came with a prepared page follows the language of the add-on; own words stay as they are.
local words={}
function S.starterText(id,text,lang)
    local st=id and S.starter(id)
    if not (st and st.notes) then return text end
    local map=words[id]
    if not map then
        map={}; words[id]=map
        for _,n in ipairs(st.notes(function(de,en) return {de=de,en=en} end)) do
            local t=n.text
            if type(t)=="table" then map[t.de],map[t.en]=t,t end
        end
    end
    return map[text] and map[text][lang=="en" and "en" or "de"] or text
end
-- Fills a (new) workspace from a starter; returns true or nil. Unknown library ids are skipped.
-- place = {library id, x, y, w, h, look?}. Live cards use a session override.
-- here() supplies the whole map for places that start in the player's zone.
function S.applyStarter(ws,id,lang,here)
    local st=S.starter(id)
    if not st or type(ws)~="table" then return nil end
    ws.items={}
    for _,place in ipairs(st.items) do
        local def=S.get(place[1])
        if def and def.builtin and #ws.items<S.MAX_ITEMS then
            local item={ref=place[1]}
            if st.free then item.free={x=place[2],y=place[3],w=place[4],h=place[5],z=#ws.items+1}
            else item.pos={x=place[2],y=place[3],w=place[4],h=place[5]} end
            local look=place[6] or {}
            item.paint=copy(look.paint)
            item.range=look.range
            if look.shape and ns.WorkspaceParts then
                local parts,kind=ns.WorkspaceParts,S.cardKind(def)
                parts.reflowShape(item,kind,place[4]*30,place[5]*24-4,look.shape,def)
                if kind=="metric" then
                    local x,y,w,h=parts.shapeArea(look.shape,1000,1000)
                    local function placeText(id,top,height,align)
                        local rect=item.parts[id]
                        rect.x,rect.y=x,math.floor(y+h*top)
                        rect.w,rect.h=w,math.floor(h*height)
                        rect.align=align
                    end
                    if look.shape=="shield" then
                        placeText("title",0.02,0.33,"CENTER")
                        placeText("value",0.39,0.48,"CENTER")
                    elseif look.shape=="round" or look.shape=="rect" then
                        placeText("value",0.04,0.54,"LEFT")
                        placeText("title",0.65,0.27,"LEFT")
                    else
                        placeText("title",0.08,0.24,"CENTER")
                        placeText("value",0.34,0.56,"CENTER")
                    end
                    for _,id in ipairs({"period","viewType","meta","caption"}) do item.parts[id].hide=true end
                end
            end
            local at=look.area and here and here()
            if at then item.mapView={map=at.map,cut=at.cut,fit=at.fit} end
            -- the view a map with a switch menu starts with
            for n,v in ipairs(look.show and def.mapViews or {}) do if v==look.show then item.mapShow={on={n}} end end
            ws.items[#ws.items+1]=item
        end
    end
    ws.range=st.range
    ws.starter=st.id
    ws.name=ws.name or (lang=="en" and st.en or st.de)
    local L=ns.WorkspaceLayout
    if L then
        ws.grid=L.GRID
        if st.free or st.notes then
            local page=L.page(ws)
            page.layout=st.free and "canvas" or "grid"
            page.notes={}
            for _,n in ipairs(st.notes and st.notes(function(de,en) return lang=="en" and en or de end) or {}) do L.addNote(ws,n) end
        end
    end
    return true
end
-- R4-195: only for pages saved by earlier versions without an own list of items; new pages start empty.
S.DEFAULT_ITEMS={"kills","net-gold","income","expense","xp","active-time"}
local builtinById={}
for _,list in ipairs({S.BUILTIN,S.PREMADE}) do for _,d in ipairs(list) do builtinById[d.id]=d end end
-- A ready-made component whose content carries words: one definition per language, never mixed.
local localized={}
function S.addLocalized(byLang)
    localized[#localized+1]=byLang
    builtinById[byLang.id or byLang.de.id]=byLang
end
local function inLanguage(d)
    if d.view then return d end
    return ns.Locale and ns.Locale.lang and ns.Locale.lang()=="en" and d.en or d.de
end

-- Workspaces and the player's library: OmniViewDB.workspace = {workspaces={...}, active, next,
-- library={[id]={def=..., origin="own"|"import", at=time}}}. R4-148 g: up to 0.2.62 this table was saved under
-- the project's former name; it moves over once, the old key is removed.
S.OLD_STATE_KEY="nexus"
function S.savedState()
    OmniViewDB=OmniViewDB or {}
    local old=OmniViewDB[S.OLD_STATE_KEY]
    if type(OmniViewDB.workspace)~="table" and type(old)=="table" then OmniViewDB.workspace=old end
    OmniViewDB[S.OLD_STATE_KEY]=nil
    if type(OmniViewDB.workspace)~="table" then OmniViewDB.workspace={} end
    return OmniViewDB.workspace
end
local function workspaceState()
    local N=ns.UI and ns.UI.Standalone and ns.UI.Standalone.workspaceState
    if N then return N() end
    return S.savedState()
end
local upgradedLibraries=setmetatable({},{__mode="k"})
function S.library()
    local n=workspaceState()
    n.library=type(n.library)=="table" and n.library or {}
    local W=ns.WorkspaceShowcase
    if W and not upgradedLibraries[n.library] then
        for _,entry in pairs(n.library) do
            if type(entry)=="table" then W.upgradeFarmImport(entry.def) end
        end
        upgradedLibraries[n.library]=true
    end
    return n.library
end
-- QA-035: one timeline per scalar journal field. Group is the label of each original row;
-- the timeline does not aggregate, merge repeated values, or replace a missing value with zero.
local rawFieldEntries,rawFieldsById,rawFieldRevision
function S.rawFields()
    local P=ns.WorkspaceProvider
    P.syncRaw()
    if rawFieldRevision==P.rawFieldRevision and rawFieldEntries then return rawFieldEntries end
    rawFieldRevision=P.rawFieldRevision
    rawFieldEntries,rawFieldsById={},{}
    local function idOf(source,field)
        local a,b=1,7
        local key=source.."|"..field
        for i=1,#key do
            local byte=key:byte(i)
            a=(a*131+byte)%2147483647
            b=(b*257+byte)%2147483629
        end
        return string.format("journal-field-%08x%08x",a,b)
    end
    for source,meta in pairs(P.sources) do
        if P.isRaw(source) then
            for field,fieldMeta in pairs(meta.fields) do
                if field~="chatName" and not (meta.alias and meta.alias[field]) then
                    local id=idOf(source,field)
                    local de=plain(P.fieldLabel(field,"de"),S.MAX_TITLE) or plain(field,S.MAX_TITLE) or "Feld"
                    local en=plain(P.fieldLabel(field,"en"),S.MAX_TITLE) or plain(field,S.MAX_TITLE) or "Field"
                    local def={omniview=S.FORMAT,id=id,title=de,titles={de=de,en=en},
                        builtin=true,view="timeline",query={source=source,group=field,limit=20}}
                    rawFieldsById[id]=def
                    rawFieldEntries[#rawFieldEntries+1]={id=id,def=def,origin="builtin",source=meta.label,unit=fieldMeta[2]}
                end
            end
        end
    end
    table.sort(rawFieldEntries,function(a,b)
        local x,y=a.def.query,b.def.query
        if x.source~=y.source then return x.source<y.source end
        return x.group<y.group
    end)
    return rawFieldEntries
end

-- Returns the definition for an id (own components first: they may shadow nothing, ids are unique).
function S.get(id)
    local own=S.library()[id]
    if own and type(own.def)=="table" then return own.def,own.origin end
    local b=builtinById[id]
    if b then return inLanguage(b),"builtin" end
    if type(id)=="string" and id:sub(1,14)=="journal-field-" then
        S.rawFields()
        local generated=rawFieldsById[id]
        if generated then return generated,"builtin" end
    end
end
function S.list()
    local out={}
    for _,d in ipairs(S.BUILTIN) do out[#out+1]={def=d,origin="builtin"} end
    for _,d in ipairs(S.PREMADE) do out[#out+1]={def=d,origin="builtin",premade=true} end
    for _,d in ipairs(localized) do out[#out+1]={def=inLanguage(d),origin="builtin",premade=true} end
    local own={}
    for id,e in pairs(S.library()) do if type(e)=="table" and type(e.def)=="table" then own[#own+1]={def=e.def,origin=e.origin or "own",at=e.at or 0,id=id} end end
    table.sort(own,function(a,b) return a.def.title<b.def.title end)
    for _,e in ipairs(own) do out[#out+1]=e end
    return out
end
-- A free id: the wanted one, or wanted-2, -3 ... (built-in ids are never overwritten).
function S.freeId(id)
    local base,n=id,1
    while S.get(id) do n=n+1; id=base:sub(1,36).."-"..n end
    return id
end
-- Stores a validated definition in the library. Returns the stored id or nil, err.
function S.store(def,origin)
    local clean,errs=S.validate(def)
    if not clean then return nil,errs end
    local lib=S.library()
    local count=0
    for _ in pairs(lib) do count=count+1 end
    if count>=S.MAX_LIBRARY then return nil,{{code="library-full"}} end
    clean.id=S.freeId(clean.id)
    clean.builtin,clean.titles=nil,nil
    if ns.WorkspaceShowcase then ns.WorkspaceShowcase.upgradeFarmImport(clean) end
    lib[clean.id]={def=clean,origin=origin or "own",at=type(time)=="function" and time() or 0}
    return clean.id
end
-- R4-58. Edit one placement. Keep imports and other placements intact, even after
-- duplicating a workspace. The ordinary library/export path carries the edited data.
local function shared(item)
    for _,ws in ipairs(workspaceState().workspaces or {}) do
        local function contains(list)
            for _,other in ipairs(list or {}) do
                if other~=item and other.ref==item.ref then return true end
            end
        end
        if contains(ws.items) then return true end
        for _,page in ipairs(ws.pages or {}) do if contains(page.items) then return true end end
    end
    return false
end

function S.editPiece(item,index,change)
    local def=S.get(item.ref)
    local original=def and def.canvas and def.canvas.items[index]
    -- R4-98 (owner 14.12.2026): background shapes of an imported component are editable too
    if not original then return nil end
    local draft=S.export(def)
    local piece=draft.canvas.items[index]
    change(piece)
    local clean,errors=S.validate(draft)
    if not clean then return nil,errors end
    local entry=S.library()[item.ref]
    if entry and entry.canvasEdit and not shared(item) then
        entry.def=clean
    else
        local id,why=S.store(clean,"own")
        if not id then return nil,why end
        S.library()[id].canvasEdit=true
        item.ref=id
    end
    if piece.type=="table" and type(item.canvasState)=="table" and (original.query.source~=piece.query.source
        or original.query.group~=piece.query.group) then item.canvasState[index]=nil end
    return S.get(item.ref)
end

-- R4-47 stage E: whole-surface changes (add or delete a building block). Same storage rule as
-- editPiece: the first change makes an own copy, later ones change that copy.
local function storeCanvas(item,draft)
    local clean,errors=S.validate(draft)
    if not clean then return nil,errors end
    local entry=S.library()[item.ref]
    if entry and entry.canvasEdit and not shared(item) then
        entry.def=clean
    else
        local id,why=S.store(clean,"own")
        if not id then return nil,why end
        S.library()[id].canvasEdit=true
        item.ref=id
    end
    return S.get(item.ref)
end
-- R4-218: the numbers of this element count from the click on its button
function S.linkReset(item,name)
    local def=S.get(item.ref)
    if not (def and def.canvas) then return nil end
    local K,draft=ns.WorkspaceControls,S.export(def)
    if K.linkReset(draft,name)==0 and K.linkReset(draft,name,true)==0 then return nil end
    return storeCanvas(item,draft)
end
-- a further number (parts.values) on an element that is not a free surface
function S.addValue(item,value,lang)
    local def=S.get(item.ref)
    if not def or def.canvas or type(value)~="table" then return nil end
    return S.editPlacement(item,lang,function(draft)
        draft.parts=draft.parts or {}
        draft.parts.values=draft.parts.values or {}
        draft.parts.values[#draft.parts.values+1]=copy(value)
    end)
end
-- R4-98: the surface background (shape, colour, border) of a free surface
-- R4-230: settings of the whole surface (button look, folding)
function S.editCanvas(item,change)
    local def=S.get(item.ref)
    if not (def and def.canvas) then return nil end
    local draft=S.export(def)
    change(draft.canvas)
    return storeCanvas(item,draft)
end
-- R4-303: a choice or switch on the surface decides whose data count (nil = as set for the element)
function S.editScope(item,name)
    local def=S.get(item.ref)
    if not (def and def.canvas) then return nil end
    local draft=S.export(def)
    draft.scope=name and {var=name} or nil
    if name then
        item.scope=nil
        for _,p in ipairs(draft.canvas.items) do
            if p.var==name and p.control=="cycle" then
                local fits=false
                for _,o in ipairs(p.options) do fits=fits or o.value=="character" or o.value=="all" end
                if not fits then
                    p.options={{label=S.scopeText("character"),value="character"},{label=S.scopeText("allChars"),value="all"}}
                    p.value="character"
                end
            end
        end
    end
    return storeCanvas(item,draft)
end
-- R4-239: how many cells the element takes when it is put down anew
function S.editSize(item,w,h)
    local def=S.get(item.ref)
    if not (def and def.canvas) then return nil end
    local draft=S.export(def)
    draft.size={w=w,h=h}
    return storeCanvas(item,draft)
end
-- R4-230 Block 40: the element's rules (warnings) from the menu; change gets the rule list (may empty it)
function S.editRules(item,change)
    local def=S.get(item.ref)
    if not (def and def.canvas) then return nil end
    local draft=S.export(def)
    draft.rules=draft.rules or {}
    change(draft.rules)
    if #draft.rules==0 then draft.rules=nil end
    return storeCanvas(item,draft)
end
function S.editBackground(item,change)
    local def=S.get(item.ref)
    if not (def and def.canvas) then return nil end
    local draft=S.export(def)
    draft.canvas.background=draft.canvas.background or {shape="rect"}
    change(draft.canvas.background)
    return storeCanvas(item,draft)
end
function S.addPiece(item,piece)
    local def=S.get(item.ref)
    if not (def and def.canvas and type(piece)=="table") then return nil end
    local draft=S.export(def)
    local Cv=ns.WorkspaceCanvas
    if #draft.canvas.items>=Cv.MAX_ITEMS then return nil,{"canvas:items"} end
    draft.canvas.items[#draft.canvas.items+1]=copy(piece)
    local out,errors=storeCanvas(item,draft)
    return out,errors,out and #out.canvas.items
end
-- R4-148 i: the fold arrow of a free surface on or off
function S.setCollapse(item,on)
    local def=S.get(item.ref)
    if not (def and def.canvas) then return nil end
    local draft=S.export(def)
    if on then draft.canvas.collapse=draft.canvas.collapse or true
    else
        if ns.WorkspaceCanvas.ownFold(draft.canvas) then return nil end
        draft.canvas.collapse=nil
    end
    return storeCanvas(item,draft)
end
-- Removes a building block; the player's places and click states of the later blocks move up one index.
function S.removePiece(item,index)
    local def=S.get(item.ref)
    local original=def and def.canvas and def.canvas.items[index]
    if not original then return nil end  -- R4-98: shapes may be deleted as well
    local draft=S.export(def)
    table.remove(draft.canvas.items,index)
    -- rules name a block by its number
    for i=#(draft.rules or {}),1,-1 do
        local style=draft.rules[i].style
        if style and style.parts then
            local moved={}
            for id,part in pairs(style.parts) do
                local n=tonumber(id:match("^p(%d+)$"))
                if not n or n<index then moved[id]=part elseif n>index then moved["p"..(n-1)]=part end
            end
            style.parts=next(moved) and moved or nil
            if not next(style) and not draft.rules[i]["do"] then table.remove(draft.rules,i) end
        end
    end
    if draft.rules and #draft.rules==0 then draft.rules=nil end
    local out,errors=storeCanvas(item,draft)
    if not out then return nil,errors end
    local function shift(map)
        if type(map)~="table" then return map end
        local moved={}
        for k,v in pairs(map) do
            if type(k)=="number" then
                if k<index then moved[k]=v elseif k>index then moved[k-1]=v end
            else moved[k]=v end
        end
        return moved
    end
    if type(item.parts)=="table" then item.parts.pieces=shift(item.parts.pieces) end
    item.canvasState=shift(item.canvasState)
    return out
end

function S.remove(id)
    local lib=S.library()
    if not lib[id] then return false end
    lib[id]=nil
    return true
end
-- Definition as shared text: no library bookkeeping, the title in the current language.
function S.export(def,lang)
    local out=copy(def)
    -- an own copy keeps the name the player sees, never the German one in the English interface
    lang=lang or ns.Locale and ns.Locale.lang and ns.Locale.lang() or "de"
    if out.titles then out.title=out.titles[lang] or out.title end
    out.builtin,out.titles=nil,nil
    return out
end

-- Change only this placement. Settings travel through the normal component export.
function S.setBehavior(item,settings,lang)
    return S.editPlacement(item,lang,function(draft)
        draft.rules,draft.visible,draft.interaction=settings.rules,settings.visible,settings.interaction
    end)
end
function S.editPlacement(item,lang,change)
    local original=S.get(item.ref)
    if not original then return nil end
    local draft=S.export(original,lang)
    draft.omniview=S.FORMAT2
    change(draft)
    local clean,errors=S.validate(draft)
    if not clean then return nil,errors end
    local entry=S.library()[item.ref]
    if entry and entry.behaviorEdit and not shared(item) then
        entry.def=clean
    else
        local id,why=S.store(clean,"own")
        if not id then return nil,why end
        S.library()[id].behaviorEdit=true
        item.ref=id
    end
    return S.get(item.ref)
end

-- Exports the designed card. Extra formulas belong to the definition, even when their boxes
-- have been edited in the workspace.
function S.exportItem(def,item,lang)
    local out=S.export(def,lang)
    if item.title then out.title=item.title end
    if item.paint then
        out.style=out.style or {}
        for k,v in pairs(ns.WorkspaceLayout.paint(item.paint) or {}) do out.style[k]=v end
    end
    local ir=S.itemRange(item)
    if ir then out.range=ir end
    -- R4-32: a cut of this block travels with the export, so an AI can build on it
    local view=type(item.mapView)=="table" and item.mapView
    if out.view=="heatmap" and item.mapCells then out.omniview,out.cells=S.FORMAT2,item.mapCells end
    if (out.view=="map" or out.view=="heatmap") and view and view.map and view.cut then
        out.omniview=S.FORMAT2
        out.mapCut={map=view.map,outline=copy(view.cut)}
    end
    if item.shape or item.parts or out.omniview==S.FORMAT2 then
        out.omniview=S.FORMAT2
        out.shape=item.shape or out.shape
        local turn=ns.WorkspaceParts.turnOf(item,def)
        out.turn=turn~=0 and turn or nil
        if out.shape=="free" then out.contour=copy(ns.WorkspaceParts.contourOf(item,def)) else out.contour=nil end
        out.scope=out.liveMap and "character" or item.scope or out.scope
        if item.parts then
            local parts=ns.WorkspaceParts.validate(item.parts)
            parts.values={}
            for i,v in ipairs(out.parts and out.parts.values or {}) do
                local r=ns.WorkspaceParts.validate({value=item.parts.values and item.parts.values[i]}).value or copy(v)
                r.formula,r.unit,r.color=v.formula,v.unit,r.color or v.color
                parts.values[i]=r
            end
            out.parts=parts
        end
    end
    return out
end

-- Workspace items: ws.items = {{ref=id, title=?, range=?, scope=?}, ...}; nil = default set.
S.MAX_ITEMS=32
S.ITEM_RANGES={session={last="session"},today={last="today"},week={days=7},all={last="all"},
    -- E29 calendar periods
    yesterday={last="yesterday"},calweek={last="week"},lastweek={last="lastweek"},month={last="month"},lastmonth={last="lastmonth"},reset={last="reset"},weekreset={last="weekreset"},days30={days=30}}
-- R1-03: an item's period is a preset key or its own {from,to} (seconds, from<=to)
function S.customRange(r)
    if type(r)~="table" or type(r.from)~="number" or type(r.to)~="number" then return nil end
    for k in pairs(r) do if k~="from" and k~="to" then return nil end end
    if r.from<0 or r.to>=4102444800 or r.from>r.to or r.from%1~=0 or r.to%1~=0 then return nil end
    return {from=r.from,to=r.to}
end
function S.itemRange(item)
    local r=item and item.range
    if type(r)=="table" then return S.customRange(r) end
    return r and S.ITEM_RANGES[r] and copy(S.ITEM_RANGES[r]) or nil
end
-- R4-41 (owner 13.12.2026): blocks whose definition no longer exists (removed composite building blocks,
-- deleted own components) simply disappear from the workspace instead of leaving broken cards.
local function prune(items)
    for i=#items,1,-1 do
        local it=items[i]
        -- a data field of the journal is known only once its records are loaded: such an element waits (QA-073)
        if type(it)~="table" or (type(it.ref)=="string" and it.ref:sub(1,14)~="journal-field-" and not S.get(it.ref)) then table.remove(items,i) end
    end
    return items
end
S.pruneItems=prune
function S.items(ws)
    -- M4: pages after the first keep their own items (WorkspaceLayout); page 1 stays in ws.items
    local p=tonumber(ws.page)
    if p and p>1 and type(ws.pages)=="table" and type(ws.pages[p])=="table" then
        local page=ws.pages[p]
        if type(page.items)~="table" then page.items={} end
        return prune(page.items)
    end
    if type(ws.items)~="table" then
        -- a new workspace starts on the current grid (no doubling of places, WorkspaceLayout.pages)
        if type(ws.pages)~="table" then ws.grid=ns.WorkspaceLayout and ns.WorkspaceLayout.GRID or ws.grid end
        ws.items={}
        for _,id in ipairs(S.DEFAULT_ITEMS) do ws.items[#ws.items+1]={ref=id} end
    end
    return prune(ws.items)
end
function S.addItem(ws,id)
    local items=S.items(ws)
    local def=S.get(id)
    if not def or #items>=S.MAX_ITEMS then return nil end
    local item={ref=id}
    -- R4-32: a component with its own cut becomes a cut block (the block keeps it from then on)
    local cut=def.mapCut and S.mapCut(def.mapCut)
    if cut then item.mapView={map=cut.map,cut=cut.outline} end
    items[#items+1]=item
    return #items
end
function S.removeItem(ws,index)
    local items=S.items(ws)
    if not items[index] then return false end
    table.remove(items,index)
    return true
end
-- Simple builder: instance settings only (title, range, scope); the definition stays shared.
function S.setItem(ws,index,changes)
    local item=S.items(ws)[index]
    if not item then return false end
    if changes.title~=nil then item.title=changes.title~="" and plain(changes.title,S.MAX_TITLE) or nil end
    if changes.range~=nil then
        item.range=S.ITEM_RANGES[changes.range] and changes.range or S.customRange(changes.range) or nil
    end
    if changes.scope~=nil then item.scope=(changes.scope=="all" or changes.scope=="character") and changes.scope or nil end
    if changes.where~=nil then
        local list=S.checkWhere(S.get(item.ref),changes.where)
        if not list then return false end
        item.where=#list>0 and list or nil
    end
    return true
end
-- M5: own filter of one card (item.where), checked against the source of its definition. Returns the
-- copied list or nil. Metric definitions use the sources of their formula queries (first one).
local function sourceOf(node,depth)
    if type(node)~="table" or (depth or 0)>12 then return nil end
    if type(node.query)=="table" then return node.query.source end
    if node.switch then local s=sourceOf(node.default,(depth or 0)+1); if s then return s end end
    for _,a in ipairs(node.args or {}) do local s=sourceOf(a,(depth or 0)+1); if s then return s end end
end
function S.sourceOf(def)
    if not def then return nil end
    if def.liveMap then return (def.liveMap.path or def.liveMap.combat) and "movement" or "money" end
    if def.model then return "looks" end
    if def.mapViews then local first=ns.WorkspaceMapViews.every(def)[1]; return first and first.query and first.query.source or "movement" end
    if def.mapLayers then return def.mapLayers[1].query and def.mapLayers[1].query.source or "movement" end
    if type(def.query)=="table" then return def.query.source end
    if def.flows and def.flows[1] then return def.flows[1].query.source end
    return sourceOf(def.formula)
end
-- R4-10 (13.12.2026): library groups. Composite = computed from more than one value: a formula with an
-- operator (rate per hour, ratio, sum), extra values, or linked sources. Everything else is a basic
-- building block (one source, one measure, optionally grouped).
local function hasOp(node,depth)
    if type(node)~="table" or (depth or 0)>12 then return false end
    if node.op then return true end
    for _,a in ipairs(node.args or {}) do if hasOp(a,(depth or 0)+1) then return true end end
    return false
end
function S.isComposite(def)
    if type(def)~="table" then return false end
    if def.liveMap and (def.liveMap.combat or (def.liveMap.gold and def.liveMap.path)) then return true end
    if def.mapViews or def.mapLayers and #def.mapLayers>1 then return true end
    if hasOp(def.formula) or def.flows and #def.flows>1 then return true end
    if type(def.parts)=="table" and type(def.parts.values)=="table" and #def.parts.values>0 then return true end
    if type(def.query)=="table" and type(def.query.joins)=="table" and #def.query.joins>0 then return true end
    return false
end
-- entries ({def=...}) -> {{label,entries}} in the topic order of the source menu; "Sonstiges" last.
function S.topics(entries,lang)
    -- QA-090: the same main categories as the building blocks, in catalog order
    local C,Tree=ns.Catalog,ns.WorkspaceLibraryTree
    local byTop={}
    local other={label=lang=="en" and "Other" or "Sonstiges",entries={}}
    for _,e in ipairs(entries) do
        local id=Tree.top(S.sourceOf(e.def) or "")
        local t=other
        if id then
            if not byTop[id] then byTop[id]={label=C.categories[id][lang=="en" and "en" or "de"],entries={}} end
            t=byTop[id]
        end
        t.entries[#t.entries+1]=e
    end
    local out={}
    for _,id in ipairs(C.order) do if byTop[id] then out[#out+1]=byTop[id] end end
    if #other.entries>0 then out[#out+1]=other end
    return out
end
function S.checkWhere(def,list)
    if type(list)~="table" or #list>8 then return nil end
    local src=S.sourceOf(def)
    if not src then return #list==0 and {} or nil end
    if #list==0 then return {} end
    if not ns.WorkspaceQuery.checkQuery({source=src,where=list}) then return nil end
    return copy(list)
end
function S.titleOf(def,item,lang)
    if item and item.title then return item.title end
    return def.titles and def.titles[lang or "de"] or def.title
end

-- R4-01 (13.12.2026): which recorded types the player's existing components read. Walks every
-- workspace (all pages, the default set when a workspace has no own list yet) and every HUD display,
-- collects each "source" in the definitions (queries, formulas, joins, extra values) and maps the
-- sources to catalog kinds. Returns {[kind]={title,...}} (titles unique, sorted).
local function kindOf(key)
    local C=ns.Catalog
    local k=C and C.kind and C.kind(key) or (type(key)=="string" and key:match("^([^@]+)")) or nil
    return k
end
local function sourcesIn(node,out,depth)
    if type(node)~="table" or depth>16 then return end
    if type(node.source)=="string" then out[node.source]=true end
    if type(node.liveMap)=="table" then
        local m=node.liveMap
        if m.path or m.combat then out.movement=true end
        if m.combat then out.combat_intervals=true end
        if m.gold then
            out.money=true
            out["raw:item.lootposition"],out["raw:item.lootsource"],out["raw:economy.interaction"]=true,true,true
        end
    end
    if type(node.model)=="table" then out.looks=true end
    if type(node.mapViews)=="table" then sourcesIn(ns.WorkspaceMapViews.every(node),out,depth+1) end
    if node.kind=="path" or node.kind=="cells" and node.value=="time" then
        out.movement=true
        if node.value=="combat" then out.combat_intervals=true end
    end
    for _,v in pairs(node) do if type(v)=="table" then sourcesIn(v,out,depth+1) end end
end
-- With a list of items only those count, without one all workspaces and the HUD.
function S.usedKinds(lang,only)
    local P=ns.WorkspaceProvider
    local used,seen={},{}
    local function add(def,item)
        if type(def)~="table" then return end
        local title=S.titleOf(def,item,lang) or def.id or "?"
        local srcs={}
        sourcesIn(def,srcs,0)
        for id in pairs(srcs) do
            local kinds={}
            local src=P and P.sources and P.sources[id]
            if src then
                for _,key in ipairs(src.types or {}) do local k=kindOf(key); if k then kinds[#kinds+1]=k end end
                if src.raw then kinds[#kinds+1]=src.raw end
            elseif P and P.isRaw and P.isRaw(id) then
                kinds[#kinds+1]=kindOf(id:sub(#P.RAW+1))
            end
            for _,k in ipairs(kinds) do
                used[k]=used[k] or {}
                seen[k]=seen[k] or {}
                if not seen[k][title] then seen[k][title]=true; used[k][#used[k]+1]=title end
            end
        end
    end
    for _,item in ipairs(only or {}) do add((S.get(item.ref)),item) end
    if only then return used end
    local n=workspaceState()
    for _,ws in ipairs(type(n.workspaces)=="table" and n.workspaces or {}) do
        if type(ws)=="table" then
            local lists={}
            if type(ws.items)=="table" then lists[1]=ws.items
            else
                local d={}
                for _,id in ipairs(S.DEFAULT_ITEMS) do d[#d+1]={ref=id} end
                lists[1]=d
            end
            for _,page in pairs(type(ws.pages)=="table" and ws.pages or {}) do
                if type(page)=="table" and type(page.items)=="table" then lists[#lists+1]=page.items end
            end
            for _,list in ipairs(lists) do
                for _,item in ipairs(list) do
                    if type(item)=="table" then add((S.get(item.ref)),item) end
                end
            end
        end
    end
    for _,entry in ipairs(type(n.hud)=="table" and n.hud or {}) do
        if type(entry)=="table" then add(entry.def,entry.item) end
    end
    for _,list in pairs(used) do table.sort(list) end
    return used
end

-- Specification text for an AI of the player's choice --------------------------------------------------
-- R4-41 (owner 13.12.2026): one sentence in plain words that translates the definition literally (source,
-- links, filters, calculation, grouping, period, formula parts). It is a plausibility check: if the sentence
-- makes no sense the component probably makes none either, so it never smooths anything over.
local SW={
    shows={"Zeigt","Shows"},count={"Anzahl","Number of"},sum={"Summe von %s","Sum of %s"},avg={"Durchschnitt von %s","Average of %s"},
    min={"kleinster Wert von %s","Lowest %s"},max={"größter Wert von %s","Highest %s"},distinct={"Anzahl verschiedener %s","Number of distinct %s"},
    latest={"neuester Wert von %s","Latest %s"},
    median={"Median von %s","Median of %s"},percentile={"%d. Perzentil von %s","%dth percentile of %s"},
    stddev={"Standardabweichung von %s","Standard deviation of %s"},variance={"Varianz von %s","Variance of %s"},
    spread={"Spannweite von %s","Range of %s"},gap={"Abstand in Sekunden zum vorherigen Eintrag","seconds since the previous record"},
    diff={"Änderung von %s zum vorherigen Eintrag","change of %s since the previous record"},
    ofGroup={"%s, je %s","%s, per %s"},classStep={"%s in Stufen von %s","%s in steps of %s"},classBins={"%s in Klassen bis %s","%s in classes up to %s"},
    yesterday={"gestern","yesterday"},week={"diese Woche","this week"},lastweek={"letzte Woche","last week"},
    mon={"Montag dieser Woche","Monday of this week"},tue={"Dienstag dieser Woche","Tuesday of this week"},wed={"Mittwoch dieser Woche","Wednesday of this week"},
    thu={"Donnerstag dieser Woche","Thursday of this week"},fri={"Freitag dieser Woche","Friday of this week"},sat={"Samstag dieser Woche","Saturday of this week"},sun={"Sonntag dieser Woche","Sunday of this week"},
    month={"dieser Monat","this month"},lastmonth={"letzter Monat","last month"},reset={"seit dem täglichen Reset","since the daily reset"},weekreset={"seit dem wöchentlichen Reset","since the weekly reset"},list_open={"was von %d Einträgen einer festen Liste noch offen ist","what is still open of a fixed list of %d entries"},list_done={"was von %d Einträgen einer festen Liste erledigt ist","what is done of a fixed list of %d entries"},list_all={"alle %d Einträge einer festen Liste","all %d entries of a fixed list"},shift={"%s, %d Zeiträume davor","%s, %d periods before"},from={"aus „%s“","from \"%s\""},by={"je %s","by %s"},where={"nur wo %s","only where %s"},
    time_during={"je Zeitspanne aus „%s“%s","per time span of \"%s\"%s"},time_overlap={"mit überlappenden Einträgen aus „%s“%s","with overlapping records of \"%s\"%s"},
    time_before={"mit Einträgen aus „%s“ bis %s davor","with records of \"%s\" up to %s before"},time_after={"mit Einträgen aus „%s“ bis %s danach","with records of \"%s\" up to %s after"},
    time_asof={"mit dem letzten Eintrag aus „%s“ davor%s","with the last record of \"%s\" before%s"},asofWithin={" (höchstens %s alt)"," (at most %s old)"},
    spanIn={"nur innerhalb von %s","only inside %s"},spanMinus={"abzüglich %s","minus %s"},spanAnd={" und zugleich "," and at the same time "},spanOr={" oder "," or "},
    setOwn={"eigenen Zeitspannen","own time spans"},setCombat={"Kämpfen","fights"},setActive={"aktiver Spielzeit","active play time"},
    timer={"eine Stoppuhr mit Start, Pause, Weiter und Stopp","a stopwatch with start, pause, resume and stop"},
    andw={" und "," and "},link={"verknüpft mit „%s“ über %s","linked with \"%s\" on %s"},linkLeft={" (auch ohne Treffer)"," (also without a match)"},
    clock_left={"Restzeit aus %s","time left from %s"},clock_until={"Zeit bis %s","time until %s"},clock_since={"Zeit seit %s","time since %s"},
    now={"jetzt","now"},lowest={"die %d kleinsten","the lowest %d"},lowestAll={"kleinster Wert zuerst","lowest value first"},
    top={"die %d größten","the top %d"},firstKeys={"die ersten %d nach Schlüssel","the first %d by key"},newestKeys={"die neuesten %d","the newest %d"},newestAll={"neueste zuerst","newest first"},topAll={"sortiert nach Wert","sorted by value"},
    keys={"sortiert nach Schlüssel","sorted by key"},period={"im Zeitraum %s","over %s"},
    per_hour={"%s pro aktiver Spielstunde","%s per active play hour"},per_minute={"%s pro aktiver Spielminute","%s per active play minute"},div={"%s geteilt durch %s","%s divided by %s"},mul={"%s mal %s","%s times %s"},
    add={"%s plus %s","%s plus %s"},sub={"%s minus %s","%s minus %s"},minOf={"den kleineren Wert von %s und %s","the lower of %s and %s"},
    maxOf={"den größeren Wert von %s und %s","the higher of %s and %s"},neg={"minus %s","minus %s"},abs={"den Betrag von %s","the absolute value of %s"},
    round={"%s gerundet","%s rounded"},floor={"%s abgerundet","%s rounded down"},ceil={"%s aufgerundet","%s rounded up"},ref={"Wert „%s“","value \"%s\""},
    session={"letzte Sitzung","the last session"},today={"heute","today"},all={"gesamte Zeit","all time"},
    seconds={"letzte %d Sekunden","the last %d seconds"},minutes={"letzte %d Minuten","the last %d minutes"},hours={"letzte %d Stunden","the last %d hours"},days={"letzte %d Tage","the last %d days"},
    fromTo={"%s bis %s","%s to %s"},since={"seit %s","since %s"},untilT={"bis %s","until %s"},wsRange={"Zeitraum des Workspace","the workspace period"},
    day={"Tag","day"},hour={"Stunde","hour"},minute={"Minute","minute"},weekday={"Wochentag","weekday"},dayhour={"Uhrzeit","hour of the day"},sessionG={"Sitzung","session"},weekG={"Woche","week"},monthG={"Monat","month"},
    metric={"als Zahl","as a number"},list={"als Liste","as a list"},bar={"als Balken","as bars"},line={"als Linie","as a line"},
    table={"als Tabelle","as a table"},timeline={"als Zeitleiste","as a timeline"},map={"als Karte","as a map"},pie={"als Kreis","as a pie"},
    opeq={"ist","is"},opne={"ist nicht","is not"},opcontains={"enthält","contains"},oplt={"kleiner als","less than"},opgt={"größer als","greater than"},
    ople={"höchstens","at most"},opge={"mindestens","at least"},opin={"ist eins von","is one of"},
    live={"die Live-Karte des aktuellen Gebiets mit %s","the live map of the current area with %s"},livePath={"eigenem Weg","own trail"},
    control={"Steuerwert „%s“",'control "%s"'},sinceVar={"seit „%s“",'since "%s"'},
    choose={"%s, umschaltbar mit „%s“ (%s)",'%s, switchable with "%s" (%s)'},
    model_target={"eine 3D-Figur des angewählten Spielers","a 3D figure of the targeted player"},
    ["model_last-kill"]={"eine 3D-Figur des zuletzt besiegten Spielers","a 3D figure of the last defeated player"},
    model_group={"die 3D-Figuren deiner Gruppe nebeneinander","the 3D figures of your group side by side"},
    ["model_last-target"]={"eine 3D-Figur des zuletzt angewählten Spielers","a 3D figure of the last targeted player"},
    model_latest={"eine 3D-Figur des zuletzt inspizierten Spielers","a 3D figure of the last inspected player"},
    model_self={"eine 3D-Figur des eigenen Charakters","a 3D figure of the own character"},
    model_name={"eine 3D-Figur von %s in der aufgezeichneten Ausrüstung","a 3D figure of %s in the recorded gear"},
    layers={"eine Karte mit den Ebenen: %s","a map with the layers: %s"},
    views={"eine Karte mit Umschaltmenü: %s","a map with a menu to switch between: %s"},
    liveCombat={"Kämpfen","fights"},liveGold={"Gold","gold"},route={"eine Route","a route"},layer={"eine Kartenebene mit Markierungen","a map layer with pins"},
    cut={"Ausschnitt von Karte %s","cut of map %s"},cutWhole={"ganze Karte %s","whole map %s"},character={"nur dieser Charakter","this character only"},
    allChars={"alle Charaktere","all characters"},
}
local function sw(key,i,...)
    local t=SW[key]
    local text=t and t[i] or key
    if select("#",...)>0 then return text:format(...) end
    return text
end
local sentenceRange
local function sentenceRangeBase(r,i)
    if type(r)~="table" then return nil end
    if type(r.since)=="string" then return sw("sinceVar",i,r.since) end
    if type(r.last)=="table" then return sw("control",i,tostring(r.last.var)) end
    for _,k in ipairs({"minutes","hours","days"}) do
        if type(r[k])=="table" then return sw(k,i,0):gsub("0","["..tostring(r[k].var).."]",1) end
    end
    if r.last=="session" or r.last=="today" or r.last=="all" or r.last=="yesterday" or r.last=="week"
        or r.last=="lastweek" or r.last=="month" or r.last=="lastmonth" or r.last=="reset" or r.last=="weekreset" then return sw(r.last,i) end
    if type(r.last)=="string" and SW[r.last] and ns.WorkspaceQuery.LAST[r.last] then return sw(r.last,i) end
    if type(r.seconds)=="number" then return sw("seconds",i,r.seconds) end
    if type(r.minutes)=="number" then return sw("minutes",i,r.minutes) end
    if type(r.hours)=="number" then return sw("hours",i,r.hours) end
    if type(r.days)=="number" then return sw("days",i,r.days) end
    local function at(t) return (date or os.date)("%d.%m.%Y %H:%M",t) end
    if type(r.from)=="number" and type(r.to)=="number" then return sw("fromTo",i,at(r.from),at(r.to)) end
    if type(r.from)=="number" then return sw("since",i,at(r.from)) end
    if type(r.to)=="number" then return sw("untilT",i,at(r.to)) end
end
function S.scopeText(key) return sw(key,ns.Locale.lang()=="en" and 2 or 1) end
function S.rangeText(r,lang) return sentenceRangeBase(r,lang=="en" and 2 or 1) end
function sentenceRange(r,i)
    local text=sentenceRangeBase(r,i)
    if text and type(r.shift)=="table" then return (sw("shift",i,text,0):gsub("0","["..tostring(r.shift.var).."]",1)) end
    if text and type(r.shift)=="number" and r.shift>0 then return sw("shift",i,text,r.shift) end
    return text
end
local function sentenceField(field,i)
    local P=ns.WorkspaceProvider
    local n,inner=tostring(field):match("^link(%d+)%.(.+)$")
    local label=P and P.fieldLabel and P.fieldLabel(inner or field,i==2 and "en" or "de") or tostring(field)
    return n and label.." ("..n..")" or label
end
local function sentenceValue(field,v,i)
    local P=ns.WorkspaceProvider
    if type(v)=="table" then
        if v.var=="me" then return i==2 and "my character" or "mein Charakter" end
        if v.var then return sw("control",i,tostring(v.var)) end
        local parts={}
        for k,x in ipairs(v) do if k<=6 then parts[#parts+1]=sentenceValue(field,x,i) end end
        if #v>6 then parts[#parts+1]="…" end
        return table.concat(parts,", ")
    end
    local text=P and P.keyLabel and P.keyLabel(field,v,i==2 and "en" or "de") or tostring(v)
    if type(v)=="string" or tostring(text)~=tostring(v) and not tostring(text):find("^[%+%-]?%d") then return i==2 and '"'..text..'"' or "„"..text.."“" end
    return tostring(text)
end
local function sentenceQuery(q,i)
    local P=ns.WorkspaceProvider
    if type(q)~="table" then return "?" end
    local src=P and P.sources and P.sources[q.source]
    local srcName=src and src.label and src.label[i] or tostring(q.source)
    local m=type(q.measure)=="table" and q.measure or {agg="count"}
    local function groupWord(g)
        if type(g)=="table" and #g>0 then
            local parts={}
            for k,x in ipairs(g) do parts[k]=groupWord(x) end
            return table.concat(parts,sw("andw",i))
        end
        if type(g)=="table" then
            local f=sentenceField(g.field or "?",i)
            if g.step then return sw("classStep",i,f,tostring(g.step)) end
            return sw("classBins",i,f,tostring(type(g.bins)=="table" and g.bins[#g.bins] or "?"))
        end
        return (g=="day" or g=="hour" or g=="minute" or g=="weekday" or g=="dayhour") and sw(g,i) or (g=="week" or g=="month") and sw(g.."G",i) or g=="session" and sw("sessionG",i) or sentenceField(g,i)
    end
    local function measureWord(mm)
        local agg=mm.agg or "count"
        local subject
        if mm.derive=="gap" then subject=sw("gap",i)
        elseif mm.derive=="diff" then subject=sw("diff",i,sentenceField(mm.field or "?",i))
        elseif type(mm.of)=="table" then subject=sw("ofGroup",i,measureWord(mm.of),groupWord(mm.of.group))
        else subject=mm.field and sentenceField(mm.field,i) end
        if mm.clock and subject then subject=sw("clock_"..tostring(mm.clock),i,subject) end
        if agg=="count" then
            if subject then return sw("count",i).." "..subject end
            return sw("count",i)..(i==2 and ' "'..srcName..'"' or " „"..srcName.."“")
        end
        if agg=="percentile" then return sw("percentile",i,tonumber(mm.p) or 0,subject or "?") end
        return sw(agg,i,subject or "?")
    end
    local text=measureWord(m)
    if not ((m.agg=="count" or m.agg==nil) and not m.derive and not m.of) then text=text.." "..sw("from",i,srcName) end
    local parts={text}
    if type(q.joins)=="table" then
        for _,link in ipairs(q.joins) do
            local ls=P and P.sources and P.sources[link.source]
            local keys={}
            local Q=ns.WorkspaceQuery
            for _,pair in ipairs(Q and Q.linkKeysOf and Q.linkKeysOf(link) or {}) do keys[#keys+1]=sentenceField(pair[1],i).." = "..sentenceField(pair[2],i) end
            local Q2=ns.WorkspaceQuery
            local keyList=Q2 and Q2.linkKeysOf and Q2.linkKeysOf(link) or {}
            if link.time then
                -- E04-E06: "with the last kill before", "with kills up to 10 s before"
                local name=ls and ls.label and ls.label[i] or tostring(link.source)
                local within=link.within and ((type(link.within)=="table" and "["..tostring(link.within.var).."]" or link.within).." s")
                if link.time=="asof" or link.time=="during" or link.time=="overlap" then within=within and sw("asofWithin",i,within) or "" end
                local text=sw("time_"..link.time,i,name,within or "")
                if #keyList>0 then text=text.." ("..table.concat(keys,sw("andw",i))..")" end
                parts[#parts+1]=text..(link.mode=="left" and sw("linkLeft",i) or "")
            else
                parts[#parts+1]=sw("link",i,ls and ls.label and ls.label[i] or tostring(link.source),table.concat(keys,sw("andw",i)))..(link.mode=="left" and sw("linkLeft",i) or "")
            end
        end
    end
    -- E03: "only inside own time spans and at the same time fights, minus active play time"
    if type(q.span)=="table" and type(q.span.of)=="table" then
        local function setWord(set)
            if type(set)~="table" then return "?" end
            local word=set.source=="intervals" and sw("setOwn",i) or set.source=="combat_intervals" and sw("setCombat",i)
                or set.source=="activity" and sw("setActive",i) or tostring(set.source)
            if type(set.where)=="table" and set.where[1] and set.where[1][1]=="category" then word=word.." („"..tostring(set.where[1][3]).."“)" end
            return word
        end
        local list={}
        for n,set in ipairs(q.span.of) do list[n]=setWord(set) end
        local text=sw("spanIn",i,table.concat(list,q.span.mode=="intersect" and sw("spanAnd",i) or sw("spanOr",i)))
        if type(q.span.minus)=="table" and #q.span.minus>0 then
            local cut={}
            for n,set in ipairs(q.span.minus) do cut[n]=setWord(set) end
            text=text..", "..sw("spanMinus",i,table.concat(cut,sw("andw",i)))
        end
        parts[#parts+1]=text
    end
    if type(q.where)=="table" and #q.where>0 then
        local conds={}
        -- an item type is named within its class when the class is filtered too ("Kräuter", not "7/9")
        local cls
        for _,c in ipairs(q.where) do if type(c)=="table" and c[1]=="itemClass" and c[2]=="eq" and type(c[3])=="number" then cls=c[3] end end
        for _,c in ipairs(q.where) do
            if type(c)=="table" then
                local value
                if c[1]=="itemSubclass" and cls and type(c[3])=="number" and P and P.subclassLabel then value="„"..P.subclassLabel(cls,c[3],i==2 and "en" or "de").."“"
                else value=sentenceValue(c[1],c[3],i) end
                conds[#conds+1]=sentenceField(c[1],i).." "..sw("op"..tostring(c[2]),i).." "..value
            end
        end
        parts[#parts+1]=sw("where",i,table.concat(conds,sw("andw",i)))
    end
    if q.group then
        parts[#parts+1]=sw("by",i,groupWord(q.group))
        if type(q.list)=="table" and type(q.list.rows)=="table" then parts[#parts+1]=sw("list_"..(q.list.show or "open"),i,#q.list.rows) end
        if type(q.limit)=="number" then parts[#parts+1]=(q.sort=="newest" or q.sort=="key" and ns.WorkspaceQuery.isMoment(q.group)) and sw("newestKeys",i,q.limit) or q.sort=="key" and sw("firstKeys",i,q.limit) or sw(q.sort=="asc" and "lowest" or "top",i,q.limit)
        elseif q.sort=="newest" then parts[#parts+1]=sw("newestAll",i)
        elseif q.sort=="key" then parts[#parts+1]=sw("keys",i)
        elseif q.sort=="asc" then parts[#parts+1]=sw("lowestAll",i) end
    end
    local r=sentenceRange(q.range,i)
    if r then parts[#parts+1]=sw("period",i,r) end
    return table.concat(parts,", ")
end
local function sentenceFormula(node,i,depth)
    depth=(depth or 0)+1
    if type(node)~="table" or depth>12 then return "?" end
    local function inner(n)
        local t=sentenceFormula(n,i,depth)
        if type(n)=="table" and (n.op or n.query) then return "("..t..")" end
        return t
    end
    if node.query then return sentenceQuery(node.query,i) end
    if node.now then return sw("now",i) end
    if node.var then return sw("control",i,tostring(node.var)) end
    if node.switch then
        local names={}
        for k in pairs(type(node.cases)=="table" and node.cases or {}) do names[#names+1]=tostring(k) end
        table.sort(names)
        return sw("choose",i,inner(node.default),tostring(node.switch),table.concat(names,", "))
    end
    if node.const~=nil then return tostring(node.const)..(node.unit and node.unit~="number" and node.unit~="count" and " "..tostring(node.unit) or "") end
    if node.ref then return sw("ref",i,tostring(node.ref)) end
    local a=type(node.args)=="table" and node.args or {}
    if node.op=="rate" then
        return inner(a[1])..(i==2 and " per " or " je ")..inner(a[2])..(i==2 and " seconds" or " Sekunden")
    end
    if node.op=="per_hour" or node.op=="per_minute" then
        local t=sw(node.op,i,inner(a[1]))
        local r=sentenceRange(node.range,i)
        return r and t.." ("..sw("period",i,r)..")" or t
    end
    local map={add="add",add_available="add",sub="sub",mul="mul",div="div",min="minOf",max="maxOf"}
    if map[node.op] then return sw(map[node.op],i,inner(a[1]),inner(a[2])) end
    if node.op=="neg" or node.op=="abs" or node.op=="round" or node.op=="floor" or node.op=="ceil" then return sw(node.op,i,inner(a[1])) end
    return "?"
end
-- R4-327: what every number of an imported element counts, line by line: {{piece,text},...}. The player and the AI
-- compare it with the wish. "+" marks what the element's own period adds.
function S.readBack(def,lang)
    local i=lang=="en" and 2 or 1
    local en=i==2
    local out={}
    local function add(piece,text) out[#out+1]={tostring(piece),tostring(text)} end
    local whole=sentenceRange(def.range,i)
    local function own(node,deep)  -- does one of its queries name a period of its own?
        if type(node)~="table" or deep>14 then return false end
        if node.source~=nil and (node.range~=nil or node.span~=nil) or node.op~=nil and node.range~=nil then return true end
        for _,x in pairs(node) do if own(x,deep+1) then return true end end
        return false
    end
    local function reads(node,deep)
        if type(node)~="table" or deep>14 then return false end
        if node.source~=nil then return true end
        for _,x in pairs(node) do if reads(x,deep+1) then return true end end
        return false
    end
    local function period(node)
        if not reads(node,1) or own(node,1) then return "" end
        return ", "..sw("period",i,whole or (en and "the period of the workspace (usually this session only)" or "der Zeitraum des Workspace (meist nur diese Sitzung)"))
    end
    local function formula(node) return sentenceFormula(node,i)..period(node) end
    local function query(q) return sentenceQuery(q,i)..period(q) end
    local function piece(p,name)
        local title=type(p.label)=="string" and p.label or type(p.title)=="string" and p.title~="" and p.title or name
        if p.type=="table" then
            add(en and "table" or "Tabelle",query(p.query))
            for _,c in ipairs(type(p.columns)=="table" and p.columns or {}) do
                if type(c.formula)=="table" then add((en and "  column " or "  Spalte ")..(c.title or "?"),formula(c.formula)) end
            end
        elseif p.type=="stack" then
            for _,part in ipairs(p.parts or {}) do add(part.title or title,formula(part.formula)) end
        elseif p.type=="control" then
            if type(p.query)=="table" then add((en and "choice " or "Auswahl ")..title,query(p.query))
            else add((en and "control " or "Bedienelement ")..title,tostring(p.control)..(p.var and " ["..p.var.."]" or "")) end
        else
            if type(p.query)=="table" then add(title,query(p.query)) end
            if type(p.formula)=="table" then add(title,formula(p.formula)) end
            for _,s in ipairs(type(p.series)=="table" and p.series or {}) do add(s.title or title,formula(s.formula)) end
        end
    end
    if type(def.canvas)=="table" then
        local before
        for _,p in ipairs(def.canvas.items or {}) do
            if p.type=="text" then before=p.text
            elseif p.type=="live" then add(before or p.show,(en and "live: " or "live: ")..tostring(p.show))
            elseif p.type~="shape" and p.type~="icon" then piece(p,before or (en and "number" or "Zahl")) end
        end
    elseif def.query or def.formula then piece({query=def.query,formula=def.formula},def.title or "?")
    else add(def.title or "?",S.sentence(def,lang)) end
    local who=def.scope=="all" and (en and "all characters" or "alle Charaktere") or type(def.scope)=="table" and (en and "one or all characters, by choice" or "ein oder alle Charaktere, je nach Auswahl")
        or (en and "the current character only (whatever is grouped by character covers all)" or "nur der aktuelle Charakter (was „je Charakter“ zählt, umfasst alle)")
    add(en and "characters" or "Charaktere",who)
    return out
end
-- R4-327: the message for the AI after a check of its answer: what was understood, or what stopped the import
function S.checkText(components,problems,lang)
    local en=lang=="en"
    if not components then
        return (en and "OmniView could not import your JSON. It reports:\n" or "OmniView konnte dein JSON nicht importieren. Es meldet:\n")..tostring(problems)
            ..(en and "\nRepair it and send the complete JSON again." or "\nBehebe das und schick das ganze JSON noch einmal.")
    end
    local out={en and "I checked your JSON in OmniView. It reads your definition back like this, one line per number:" or "Ich habe dein JSON in OmniView geprüft. Es liest deine Definition so zurück, eine Zeile je Zahl:"}
    for _,def in ipairs(components) do
        out[#out+1]=(en and "Element \"" or "Element „")..tostring(S.titleOf(def,nil,lang))..(en and "\"" or "“")
        for _,row in ipairs(S.readBack(def,lang)) do out[#out+1]="- "..row[1]..": "..row[2] end
    end
    out[#out+1]=en and [=[

Compare this with my wish and my replies word by word, as if somebody else had built it:
- Is something I asked for missing? Is there a line for every number I named?
- Does a line count something else than I meant (rows instead of pieces, income instead of what is left, only coins without loot, only a part)?
- Is the period right, and are all characters in it if I meant all?
- Does a filter let too much in or too little?
If everything is right, answer only "OK". Otherwise say in one sentence what was wrong and send the complete corrected JSON.]=] or [=[

Vergleiche das Wort für Wort mit meinem Wunsch und meinen Antworten, als hätte es jemand anderes gebaut:
- Fehlt etwas, das ich wollte? Gibt es eine Zeile für jede Zahl, die ich genannt habe?
- Zählt eine Zeile etwas anderes, als ich meinte (Zeilen statt Stück, Einnahmen statt was übrig bleibt, nur Münzen ohne Beute, nur einen Teil)?
- Stimmt der Zeitraum, und sind alle Charaktere dabei, falls ich alle meinte?
- Lässt ein Filter zu viel oder zu wenig durch?
Stimmt alles, antworte nur „OK“. Sonst sag in einem Satz, was falsch war, und schick das ganze berichtigte JSON.]=]
    return table.concat(out,"\n")
end
function S.sentence(def,lang)
    local i=lang=="en" and 2 or 1
    if type(def)~="table" then return "" end
    local body
    if def.formula~=nil then body=sentenceFormula(def.formula,i)
    elseif def.query~=nil then body=sentenceQuery(def.query,i)
    elseif type(def.liveMap)=="table" then
        local layers={}
        if def.liveMap.path then layers[#layers+1]=sw("livePath",i) end
        if def.liveMap.combat then layers[#layers+1]=sw("liveCombat",i) end
        if def.liveMap.gold then layers[#layers+1]=sw("liveGold",i) end
        body=sw("live",i,table.concat(layers,", "))
    elseif type(def.mapLayers)=="table" then
        local layers={}
        for n,layer in ipairs(def.mapLayers) do
            local r=sentenceRange(layer.range or layer.query and layer.query.range,i)
            layers[n]=ns.WorkspaceMapLayers.label(layer,lang)..(r and " ("..r..")" or "")
        end
        body=sw("layers",i,table.concat(layers,", "))
    elseif type(def.mapViews)=="table" then
        local names={}
        for n,v in ipairs(def.mapViews) do local e=ns.WorkspaceMapViews.entry(v,lang); if n<=6 and e then names[n]=e.title end end
        body=sw("views",i,table.concat(names,", ")..(#def.mapViews>6 and " …" or ""))
    elseif def.view=="sankey" then
        body=i==2 and "weighted flows between categories" or "gewichtete Flüsse zwischen Kategorien"
    elseif def.view=="network" then
        body=i==2 and "weighted relationships between nodes" or "gewichtete Beziehungen zwischen Knoten"
    elseif def.view=="timer" then
        body=sw("timer",i)
    elseif def.view=="model" then
        body=sw("model_"..def.model.who,i,type(def.model.name)=="table" and def.model.name.var or def.model.name)
    elseif def.view=="canvas" and type(def.canvas)=="table" then
        -- R4-47: name what lies on the surface, e.g. "a free surface with 1 checklist (3 rows), 2 tables, ..."
        local n={shape=0,text=0,value=0,chart=0,checklist=0,table=0,sheet=0,control=0,live=0,model=0,stack=0,map=0,icon=0}
        local rows=0
        for _,piece in ipairs(def.canvas.items or {}) do
            if n[piece.type] then n[piece.type]=n[piece.type]+1 end
            if piece.type=="checklist" and type(piece.rows)=="table" then rows=rows+#piece.rows end
        end
        local words={{"checklist","Checkliste","Checklisten","checklist","checklists"},{"table","Tabelle","Tabellen","table","tables"},{"sheet","freie Tabelle","freie Tabellen","hand-filled table","hand-filled tables"},
            {"stack","Teilebalken","Teilebalken","divided bar","divided bars"},{"live","Live-Anzeige","Live-Anzeigen","live display","live displays"},{"value","Zahl","Zahlen","number","numbers"},{"chart","Diagramm","Diagramme","chart","charts"},{"map","Karte","Karten","map","maps"},
            {"control","Bedienelement","Bedienelemente","control","controls"},{"text","Text","Texte","text","texts"},{"shape","Form","Formen","shape","shapes"}}
        local list={}
        for _,w in ipairs(words) do
            local c=n[w[1]]
            if c>0 then
                local s=c.." "..(i==2 and (c==1 and w[4] or w[5]) or (c==1 and w[2] or w[3]))
                if w[1]=="checklist" then s=s..(i==2 and " ("..rows.." rows)" or " ("..rows.." Zeilen)") end
                list[#list+1]=s
            end
        end
        body=(i==2 and "a free surface with " or "eine Freie Fläche mit ")..(#list>0 and table.concat(list,", ") or (i==2 and "nothing" or "nichts"))
    elseif def.route~=nil then body=sw("route",i)
    elseif def.layer~=nil then body=sw("layer",i)
    else body="?" end
    local text=sw("shows",i).." "..body
    if type(def.mapCut)=="table" and def.mapCut.map then
        local P=ns.WorkspaceProvider
        local name=P and P.keyLabel and P.keyLabel("map",def.mapCut.map,i==2 and "en" or "de") or tostring(def.mapCut.map)
        text=text..", "..(def.mapCut.outline and sw("cut",i,name) or sw("cutWhole",i,name))
    end
    if def.scope=="character" then text=text..", "..sw("character",i) elseif def.scope=="all" then text=text..", "..sw("allChars",i)
    elseif type(def.scope)=="table" then text=text..", "..sw("character",i).." / "..sw("allChars",i).." ("..sw("control",i,tostring(def.scope.var))..")" end
    if def.range~=nil then
        local r=sentenceRange(def.range,i)
        if r then text=text..", "..sw("period",i,r) end
    end
    if def.view and SW[def.view] then text=text.." "..sw(def.view,i) end
    if type(def.defs)=="table" then
        local names={}
        for name in pairs(def.defs) do names[#names+1]=tostring(name) end
        table.sort(names)
        for _,name in ipairs(names) do text=text..". "..sw("ref",i,name).." = "..sentenceFormula(def.defs[name],i) end
    end
    return text.."."
end

local VIEWS="metric, list, bar, line, table, timeline, map, heatmap, histogram, scatter, boxplot, sankey, network, pie, canvas, timer, model"

-- fields every journal source has; named once instead of in every source
local COMMON={actor=true,seq=true,session=true,t=true}
local ENTRY={entry=true,current=true}
local TYPE_ORDER={num=1,copper=2,sec=3,xp=4,text=5,bool=6}
local TYPE_UNIT={copper="copper",seconds="sec",xp="xp"}
-- "num a b; copper c; text d": the fields of a source, grouped by what can be done with them
S.SHORT={{"ITEM","num item itemClass itemSubclass quality quantity text className subclassName"},{"PRICE","copper auctionValue marketValue vendorValue text priceSource"}}
local function fieldList(fields,skipCommon,skipEntry,brief)
    local by,keys={},{}
    for f,m in pairs(fields) do
        if not (skipCommon and COMMON[f] or skipEntry and ENTRY[f]) then
            local key=(m[1]=="int" or m[1]=="number") and (TYPE_UNIT[m[2]] or "num") or m[1]
            if not by[key] then by[key]={}; keys[#keys+1]=key end
            table.insert(by[key],f)
        end
    end
    table.sort(keys,function(x,y)
        local a,b=TYPE_ORDER[x] or 9,TYPE_ORDER[y] or 9
        if a~=b then return a<b end
        return x<y
    end)
    local parts={}
    -- the same fields of every item stand once at the top of DATA
    local short={}
    if brief then
        for _,s in ipairs(S.SHORT) do
            local all=true
            for word in s[2]:gmatch("[%w]+") do if word:find("%u") or word=="item" or word=="quality" or word=="quantity" then if not (fields[word]) then all=false end end end
            if all then
                short[#short+1]=s[1]
                for _,key in ipairs(keys) do for i=#by[key],1,-1 do if (" "..s[2].." "):find(" "..by[key][i].." ",1,true) then table.remove(by[key],i) end end end
            end
        end
        for i=#keys,1,-1 do if #by[keys[i]]==0 then table.remove(keys,i) end end
        if #short>0 then parts[1]=table.concat(short," ") end
    end
    for _,key in ipairs(keys) do table.sort(by[key]); parts[#parts+1]=key.." "..table.concat(by[key]," ") end
    return table.concat(parts,"; ")
end
S.fieldList=fieldList
S.AI_REFERENCE="https://github.com/GreenTOASTY/OmniView/blob/main/AI_SPEC.md"
S.AI_CLIENT="https://github.com/GreenTOASTY/OmniView/blob/main/AI_SPEC_CLIENT.md"
-- the prompt is one text to paste; optional raw rows are added while it stays below this size
S.PROMPT_BYTES=31900
-- journal types most questions need, before the others fill what is left
local OFTEN={"group.member","player.played","player.status","item.bagspace","player.cast","chat.message","encounter.state","guild.member","friend.member","cooldown.start",
    "player.title","player.bind","mail.pending","world.explored","raid.marker","world.holiday","pvp.stats","economy.mail","economy.auction","loot.roll"}
-- sources few wishes need: the compact text names them, the reference has their fields
local RARE={craft_materials=true,looks=true,pvp_objective=true,pvp_queue=true,pvp_week=true,key_use=true,key_bindings=true,action_slots=true,
    ammo=true,farm_values=true,combat_events=true,combat_minutes=true,combat_group=true,combat_sessions=true,collection=true,gear=true,pets=true}
-- lists about the recording itself: only in the reference
local TECHNICAL={["diag"]=true,["client"]=true,["item.batch"]=true,["item.sample"]=true,["journal"]=true,["economy.delta"]=true,["row.same"]=true}
local function technical(id)
    local kind=id:gsub("^%a+:","")
    return TECHNICAL[kind:match("^[%a_]+")] or TECHNICAL[kind:match("^[%a_]+%.[%a_]+") or ""] or false
end

-- Every client query and client event with its fields, as a second file beside the reference.
function S.describeClient()
    local P,Q=ns.WorkspaceProvider,ns.WorkspaceQuery
    P.syncRaw()
    P.defineEvents()
    local ids={}
    for id,src in pairs(P.sources) do if src.generic and not P.isList(id) then ids[#ids+1]=id end end
    table.sort(ids)
    local out={"# OmniView client queries and events","Sources raw:st.FUNCTION and raw:ev.EVENT for queries of the OmniView specification ("..S.AI_REFERENCE.."). Each row also has actor seq session t. A second line list:... is a source with one row per entry of the answer's list, plus entry and current (true = newest known state). Fields named v1, v2 ... have no documented name."}
    for _,id in ipairs(ids) do
        out[#out+1]=id..": "..fieldList(Q.sourceFields(id),true)
        local list=P.LIST..id:sub(#P.RAW+1)
        if P.sources[id].entryFields and next(P.sources[id].entryFields) and P.genericList(id) then out[#out+1]=list..": "..fieldList(Q.sourceFields(list),true,true) end
    end
    return (table.concat(out,"\n"):gsub("|","/"))
end
-- R4-189: ONE specification for every AI, in English (shortest, and keys and fields are English anyway). Only the
-- line with the answer language and the last heading depend on the player. full = the public reference with every source.
function S.describe(lang,full)
    local P=ns.WorkspaceProvider
    local Q=ns.WorkspaceQuery
    local Canvas=ns.WorkspaceCanvas
    local out={}
    local function add(s) out[#out+1]=s end
    add("# OmniView component specification")
    add("Build a JSON display for OmniView (WoW Forever). I import it via Workspace > Component library > Import, where it draws from my data.")
    -- R4-210 (owner 20.12.2026): always a visible draft first. It stands at the very front and once more at the end.
    add([=[## ALWAYS a visible draft first, JSON only after my yes
1. Show a draft with sample values. No images? Sketch it in text. No sign-in or plan talk. Under it "What counts": for each thing my wish names one line in plain words: what is counted (pieces or times, income or what is left), period, characters, what is left out, order.
2. Ask once if it fits. On approval or a direct request, give valid JSON immediately, with everything the draft shows, each number as its line says, no empty tab; close gaps by your own choice.
3. When data is missing, import the supported parts and state the limit. No invented keys, values or lists.]=])
    add("Answer me in the language of my wish"..(lang=="de" and " (else German)" or "")..", in simple words, titles too.")
    add("Add-on version "..tostring(ns.constants and ns.constants.VERSION or "?")..". Full reference with every field: "..S.AI_REFERENCE..". Open it for missing fields; this text wins.")
    -- R4-319: on the web page the new part comes late; most readers only see its beginning
    if full then add([=[## On this page
Up to "Free surface" this page repeats the text of the game. New is what stands below; search the page for a name:
- "raw:TYPE" or "list:TYPE" = the fields of a recorded kind of data ("Registered raw schemas").
- "FIELD:" with the colon = what a field means ("Field meanings"; KIND.FIELD where one kind of data differs).
- a field with fixed numbers, such as class, quality or reaction = its values ("Fixed choices of the client").
Words to start from: trade, whisper, cooldown, group, profession, durability, mail, auction, talent, death.]=]) end
    add([=[## How it works
A SOURCE has rows with time t. A QUERY filters, groups and computes a MEASURE. A FORMULA combines ungrouped queries.
Never ask for my data: DATA has it. Elements never cast, buy, move or send.
## Method
1. Find the source in DATA by meaning. Now = rows with ["current","eq",true] in list: sources, or agg "latest". Events = count/sum over a range; no "range" = this session only; ever, last ones, past lists: "range":{"last":"all"}.
2. Build the query, then the smallest view. One number asked = metric, unless I name a view. The agg follows the word: total sum, average avg, highest/lowest single value max/min. Several numbers, buttons = canvas. Missing is not zero.
## Patterns
- Locked instances: {"source":"list:instance.lockouts","range":{"last":"all"},"group":"name","where":[["current","eq",true],["locked","eq",true]],"measure":{"agg":"latest","field":"remaining","clock":"left"},"sort":"asc"}, unit countdown.
- What runs out: the same with auras, group spell, field endsAt, "clock":"until", no where.
- Now: reputation {"source":"standings","range":{"last":"all"},"group":"name","where":[["list","eq","faction"],["current","eq",true]],"measure":{"agg":"latest","field":"value"}} (list: faction, skill, currency, durability; sum of gain = progress in a range). percent = value of maximum; reaction = reputation rank, 4 neutral .. 8 exalted (not yet: lt 8). Gear condition: list durability, group "item", percent, sort asc.
- Played time: activity (group actor; max of t = last played), not intervals (my stopwatch); of the game itself: raw:player.played total, level = time on this level (my level: xp.level). Time per place: "spans/next/zones/actor" group zone, sum seconds; per level: "spans/next/raw:player.xp/actor". What I did: span_time, "intersect" of activity with combat_intervals (fight), "spans|next|raw:player.status|actor" where ["resting","eq",true] (in town).
- XP of the level (bar): {"source":"raw:player.xp","range":{"last":"all"},"measure":{"agg":"latest","field":"xp"}}, barMax the same with field max.
- How long ago: {"source":"life","where":[["state","eq","dead"]],"measure":{"agg":"max","field":"t","clock":"since"}}. At what time: no clock, unit time, date or datetime. The day N back: {"now":true} less N*86400, unit date.
- Time left at my pace: {"op":"div","args":[{"op":"mul","args":[MISSING,{"const":3600}]},{"op":"per_hour","args":[GAIN]}]}, unit countdown ("time":"elapsed" = calendar days, else play time).
- Per dungeon run: join dungeon_visits with "time":"during" (kills, loot; bosses = raw:encounter.state), group ["link1.instanceName","link1.start"].
- My notes (to-do): button {"record":LIST,"text":{"var":TEXTFIELD},"value":F}; table on own_entries, where list, group "id" (key = the text), columns key, value, entry_done, delete_entry or a field name ("item", "t": newest value).
- One of my characters: select over {"source":"wallet","group":"actor"}, filter ["actor","eq",{"var":NAME}]. All together: {"agg":"sum","of":{"agg":"latest","field":"balance","group":"actor"}}.
- List left, details right: table grouped by ONE field with "select":NAME; details filter [FIELD,"eq",{"var":NAME}]; hint "visible":{"not":{"variable":NAME}}. Runs: dungeon_visits group "start", select with span, details "range":{"run":NAME}.
- Shopping list: button {"record":LIST,"item":{"var":SLOT},"goal":{"var":NUMBER},"replace":true}; goal wanted, progress = how many I have now, entry_done ticks itself.
- Submenu: second cycle, visible {"variable":MAIN,"equals":V}; its content {"all":[that,{"variable":SUB,"equals":W}]}.
- Per hour of fishing: per_hour with "span":{"of":[{"source":"spans/gap/fishing/actor/180"}]} (herbs: gather/gatherKind/300 where gatherKind=herb).
- One of several (menu, tabs, tiles): one cycle, or buttons {"set":NAME,"value":V}, never a switch each. Bigger by a click: both drawn, each with its visible.
- Calendar: table, group "week", pivot "weekday", heat.
- Last ones: group "seq" or "t", sort newest, limit. Ranking: group + sort value + limit; by a computed column: sort and keep of that column, top. Course, also "how much per week": group day/week/month/hour + sort key, line or bar.]=])
    if full then add([=[- Gold at each level-up: {"source":"xp","range":{"last":"all"},"where":[["levelUp","eq",true]],"joins":[{"source":"wallet","time":"asof"}],"group":"level","measure":{"agg":"latest","field":"link1.balance"},"sort":"key"}, unit copper.
- "missingGroup" is a key of the query and names the loot without a confirmed kill. The "seconds" of the event target count from losing the target.
- boxplot: agg "median" with field or of, no group, limit, sort.
- Look of a network: network={size:"weight/degree/uniform",strength:"weight/uniform",color:"weight/uniform",labels:"auto/always/hover"}.
- combat_events keep the latest 25,000 lines. Model with who "group" = the party side by side.
- Where I died: table of combat_deaths grouped by t with select, beside it a map layer where ["t","eq",{"var":NAME}].
- Empty minutes count 0. item_use: confirmed uses.
- "interaction":{"toggle":"detail"} adds a workspace switch, CONDITION {"variable":"detail"}. A table column show "toggle" with toggle:{states,labels} = the valuation of loot per row.
- A workspace with free placement: keep the geometry of my export. duels: no result on stage finished.
- Time spent moving: span_time with "spans|pair|raw:movement.edge|actor|state|start|stop".
- My replies to emotes within 9 s (raw:chat.message): where [["target","eq",{"var":"me"}],["channel","eq","emote"],["link1.channel","eq","emote"]], joins [{"source":"raw:chat.message","time":"after","within":9,"on":[["sender","target"],["target","sender"]]}], measure distinct seq.
- New instances in the last hour (max 5, "scope":"all"): {"source":"dungeon_visits","range":{"last":"all"},"measure":{"agg":"count","field":"freeAt","clock":"until"}}; next free place: agg "min".]=]) end
    -- R4-329: the traps most answers of small models fell into (test series 25.12.2026)
    add([=[## What my words mean
- gold I have = wallet, latest; yesterday's stand = now minus sum money.amount of today. earned = income, spent = expense; profit, left, saved, pace to a goal = amount.
- Gold of a farm, run, round, place, mob = add_available of money.income (cause loot) and loot.marketValue; mobs only: loot sourceKind creature.
- how many items = sum quantity; count = kills, deaths, runs. Average per run or day = "of" + avg.
- ever, so far, last 5, history, a menu of names: range all on the component. All my characters: also "scope":"all".
- vendor = cause merchant, what ne repair; repair = what eq repair. Auction fees = cause auction, what deposit, plus raw:economy.invoice commission.
- still missing = max of 0 and goal - have; XP missing = max - xp. A sum without rows is a dash; add_available with const 0 makes it 0 (warning "below 5").
- price of one item = auctionValue / quantity. Best, most = sort value.
- who killed me = every killerType. My professions = standings list skill.
- how long still = a piece of its own, never left out. red below N = "colors", also on a stopwatch with countdown.]=])
    add([=[## Output
One JSON object in one code block. Only keys and fields named here; no comments or null. A canvas chart groups by time; categories need a table, bar or pie. Formula queries have no group (except with list). Join keys: same type and meaning.]=])
    add([=[## Daily loot tracker
Bosses I killed: raw:encounter.state where state=end, success=true, group name. Still missing: grouped query + "list":{"rows":[[KEY,NAME,PART],...],"show":"open/done/all","part":TEXT or {"var":NAME}}, value = rows shown; daily bosses: by id, range reset. Without a verified roster, group what was observed.]=])
    if full then add([=[Loot per confirmed kill: "joins":[{"source":"kills","left":"killSeq","right":"seq","mode":"left"}],"group":"link1.npc","missingGroup":"Unknown boss".]=]) end
    add("## Views\n"..VIEWS)
    add([=[## Component
Required: omniview:"component/2", id (a-z0-9-_, max 40, unique), title (max 40), view. Optional: range (else the workspace's), unit, caption and description (max 200), style, labels:"cause" (money by cause), scope:"character"/"all"/{"var":CYCLE} (values character, all). metric uses formula (defs: name -> FORMULA for refs); list/bar/line/table/pie need a grouped query.
pie = 6 largest plus "other". table = key, value, count, share (own columns: canvas table). timeline = single events, group names them, limit 1..500.
map = places of kills (query source kills; where, range), or "mapLayers":[LAYER,...] (1..6, with legend), or "mapViews":[VIEW,...] (1..48) = one map with a menu to switch what it shows. mapArea zone/world (world = all of Azeroth, movable), mapPlay:true = plays back what happened.
VIEW: a ready one "]=]..table.concat(ns.WorkspaceMapViews.all(),"/")..[=[" or {title,group,icon,layers:[LAYER]}.
LAYER: kind path/points/cells, label, color, alpha 0.1..1, hidden, visible:CONDITION, range. path: size 1..24, value speed/combat or {source,field,mode:"last"/"rate",within,where} = coloured by it. points = signs: positional query, display each/cluster, size, icon SIGN, show (tooltip field), icons:{VALUE of show:SIGN}, badge:false = no disc behind. SIGN = a name as in parts.labels, "own" (its picture) or {"item"/"spell":ID}. cells = heat map: query (or value:"time" = where I spent my time), colors [2-6, little to much], form soft/tiles, cells 5..60, numbers:true.
Map cut: mapCut={map,box:[x1,y1,x2,y2] 0..100 OR outline:[x1,y1,...]}.]=])
    if full then add([=[Marks on a map: "layer":{"version":1,"map":UIMAPID,"pins":[{x,y (0..100000),shape square/diamond/cross,color amber/cyan/rose/white,label}] max 60,"edges":[{from,to,arrow}] max 100}.]=]) end
    if full then
        local V,list=ns.WorkspaceMapViews,{}
        for _,p in ipairs(V.PRESETS) do list[#list+1]=p.id.." = "..p.en..": "..ns.WorkspaceJson.encode(p.layers) end
        add("Ready views of mapViews, each with its layers (copy and change them for a view of your own):\n"..table.concat(list,"\n"))
    end
    if full then add([=[Static route instead of a query: "route" (route.version=1, ordered segments with map and integer points [x,y] 0..100000). Older form of a live map: "liveMap":{"path":true,"combat":true,"gold":true} (current character and area).]=]) end
    add([=[## STYLE
accent, colors (1..12), border, borderWidth 1..8, cornerRadius 0..24, outline (3..16 [x,y] per mille; no cornerRadius), barWidth 2..48, barGap 0..20, lineWidth 1..6, valueLabels (bool), durationClock (seconds as H:MM:SS), numbers (write in gold/silver/copper, seconds/minutes/hours/days, yards/meters/km/miles), shortNumbers (bool, 12.5k), text (title), background (card), grid (lines), heat (2-6 colours of a heatmap, little to much), heatForm soft/tiles, mapTone original/soft/dark/grey/night/paper.
## component/2
- "shape": rect, round, diamond, triangle, hexagon, octagon, pentagon, star, shield, none, free ("contour":[x1,y1,...] 3..160 points 0..1). "turn":0..359 clockwise. "size":{"w":1-24,"h":1-120} = grid cells it starts with.
- "visible":CONDITION. "rules":[{"when":CONDITION,"style":{...}}] up to 8, later wins; style: background, border, text, accent, alpha 0..100, caption, icon, blink:true, hide:true, sound warning/alarm/ping (once at start), "parts":{"value":{"color":"#ff8800"},"label1":{"hide":true}}; canvas: "p2" = 2nd item. Rule "do":[ACTION] once at start. "always":true = also off screen.
- CONDITION: {"state":"combat","is":true}, {"event":"loot","over":5000,"quality":4,"seconds":10} (epic up), {"target":"Name"}, {"timer":true} or a timer ID, {"value":"self","between":[10,20]}, {"value":FORMULA or {"game":"powerPct"},"op":"lt","to":25} (lt le gt ge eq ne, raw units; "to":{"var":NAME} = goal from a number control), {"variable":NAME,"equals":V}; {"all":[...]}, {"any":[...]}, {"not":C}; depth 6, 16 children.]=])
    if full then add('- Rule "do": button actions run once when the rule starts while the element is shown, e.g. {"record":"Diary","text":"Level up"}; style may then be left out.') end
    add("- Events: "..table.concat(ns.WorkspaceTriggers.EVENTS,", ")..'; "seconds" 1-'..ns.WorkspaceTriggers.MAX_SECONDS..', over (copper).')
    if full then add('- The event player-kill = an outdoor kill or a duel won.') end
    add("- States: "..table.concat(ns.WorkspaceConditions.STATE_ORDER,", ")..". Game values: "..table.concat(ns.WorkspaceConditions.GAME_ORDER,", ").." (group: of the living members).")
    add([=[- "interaction":{"send":"mob"} on a chart or table grouped by one field publishes the clicked key; receivers "interaction":{"listen":"mob","field":"npc"}; {"page":true} = a click filters the whole page.
- "parts" (views except canvas): title, meta, value, chart, axis, caption, menu, each RECT {"x":0,"y":0,"w":1000,"h":1000,"align":"LEFT/CENTER/RIGHT","hide":false} per mille from top left; "color", "bg", "fontSize" 6..96; without x,y,w,h = default place. Every text and button is a part: {"hide":true} removes, "text" rewords it ("{}" = the live text: "Gold: {}"). "bgHidden":true in parts = no background.]=])
    do
        local Pt,list=ns.WorkspaceParts,{}
        for _,v in ipairs({{"model","model"},{"timer","timer"},{"map","map"},{"rows","list"},{"table","table"},{"pie","pie"}}) do
            list[#list+1]=v[2]..": "..table.concat(Pt.INNER[v[1]]," ")
        end
        list[#list+1]="bar, line: axisFirst axisTop axisLast axisTitle axisTicks, bar barValues, line plotNames"
        -- the short text names only the parts of the figure and of the map: they are what gets hidden or moved most
        local short={}
        for _,entry in ipairs(list) do if entry:find("^model:") or entry:find("^map:") then short[#short+1]=entry end end
        if full then add("  Also (title, period, viewType, caption in all): "..table.concat(short,"; ")..".") end
        if full then add("  Also, by view: "..table.concat(list,"; ")..".") end
    end
    add('- parts.labels: up to '..ns.WorkspaceParts.MAX_LABELS..' RECTs with "text" (max '..ns.WorkspaceParts.MAX_LABEL_TEXT..' bytes) or "icon" ('..table.concat(ns.WorkspaceLayout.ICONS,", ")..'). parts.values: up to '..ns.WorkspaceParts.MAX_VALUES..' RECTs with "formula", "unit". parts.arrows: up to '..ns.WorkspaceParts.MAX_ARROWS..' RECTs with "direction". "rot" 0..359 counterclockwise.')
    add([=[- model: model={who:"target/last-target/latest/self/last-kill/group/name",name (or {"var":SELECT} = clicked players.guid/name),self (bool)}; no query. latest = last inspected.
- "view":"timer" (stopwatch): "timer":{"category":"Farm","auto":{"idle":300,"resume":"activity" (or "combat"),"zone":true}}.
- scatter: "axes":{"x":"t","y":"amount"}, numeric fields. histogram: query.group={field,bins} or {field,step}, measure count, no limit, sort, joins, span. heatmap: query on a source with map, x, y; count or an aggregate; "cells":5..60.
- sankey: "flows": up to 6 {"stage":1-5,"from","to","query"}, stage n = column n to n+1 (the same end joins them); ends = fields or {"label":"Wallet"}, one unit. network: flows in stage 1.
- map = uiMapID, x/y 0..1.]=])
    add('## Package and workspace\npackage/1: omniview, name, components (up to '..S.MAX_PACKAGE..'), imports into the open workspace. workspace/2 = a new dashboard: name (max 24), range session/today/week/all or {from,to}, scope, pages (1..'..ns.WorkspaceLayout.MAX_PAGES..') with name, layout grid/canvas, items, notes; item ref = component id, grid pos={x,y,w,h} in cells of '..ns.WorkspaceLayout.COLS..' columns.')
    add('## QUERY\n{"source":SOURCE,"where":[[FIELD,OP,VALUE],...] (max 16, all must hold),"group":GROUP,"measure":MEASURE,"sort":"value (largest first)/asc (smallest first)/key/newest","limit":1-'..Q.MAX_LIMIT..',"range":RANGE}. OP: eq ne lt le gt ge in contains ("in": up to 64 values).')
    add([=[MEASURE {"agg":"count/sum/avg/min/max/distinct/latest/median/percentile/stddev/variance/spread","field":FIELD}; default count (activity, combat_time: sum). latest = newest value, also of a text field (metric, value piece, list, table). percentile "p":1-99.
"clock": "left" = FIELD is a remaining time in seconds as recorded, counted on from its row; "until" = FIELD is a point in time, time until then; "since" = time passed since it. In seconds; left and until drop what has run out. Not with distinct, derive, of.
"derive":"gap" = seconds since the previous matching row, "diff" = change of FIELD since it, agg runs over these: {"agg":"median","derive":"gap"}. "of":{"agg":INNER,"field":F,"group":GROUP} = first per group, then agg: gold per day on average {"agg":"avg","of":{"agg":"sum","field":"amount","group":"day"}}.]=])
    add('GROUP: field, day/week/month/hour/minute/weekday/dayhour (0-23)/session, {"field":F,"step":N}, {"field":F,"bins":[0,100]} (max '..Q.MAX_BINS..'), or a list of up to '..Q.MAX_GROUP_PARTS..' of these.')
    add([=[RANGE: {"last":"session/today/yesterday/week/lastweek/month/lastmonth/reset/weekreset/all/mon..sun"} (reset = server day, mon..sun = that day of this week), {"seconds":N}, {"minutes":N}, {"hours":N}, {"days":N}, {"from":EPOCH,"to":EPOCH}; "last":{"var":NAME} = value of a cycle; "shift":N or {"var":NUMBER} = so many lengths earlier (the 7 days before: days 7, shift 1). States of now need {"last":"all"}.]=])
    add('Joins: "joins":[{"source":"kills","left":"killSeq","right":"seq"}] or "on":[[left,right],...] (max 3), fields then linkN.FIELD, max '..Q.MAX_JOINS..'; "mode":"left" keeps unmatched rows (link1.matched). Each match counts; distinct(seq) counts rows once.')
    add([=[Time joins, keys optional: "time":"during" (inside a span of intervals, combat_intervals, dungeon_visits), "overlap" (two span sources), "before"/"after" + "within":1-86400 s or {"var":NAME}, "asof" = last joined row up to it. linkN.offset = seconds between.]=])
    if full then add([=[A 3D figure alone (view model) = hide title, period, viewType and all fig parts. Casts 5 s before each death {"source":"life","where":[["state","eq","dead"]],"joins":[{"source":"raw:player.cast","time":"before","within":5}],"group":"link1.spell"}.]=]) end
    add('Time sets: "span":{"of":[SET,...],"mode":"union/intersect","minus":[SET,...]} (max '..Q.MAX_SPAN_SETS..' each), SET {"source":...,"where":[...]} (these, activity, spans|...). Any source gives spans: "spans|next|SOURCE|BY" = until the next row, "spans|pair|SOURCE|BY|FIELD|A|B" = from A to B. Source "span_time" = seconds in the set: {"source":"span_time","span":{"of":[{"source":"intervals","where":[["category","eq","Farm"]]}],"minus":[{"source":"combat_intervals"}]}}.')
    if full then add([=[Derived spans (write ^ as \u007c): "spans^next^SOURCE^BY" (a state lasts until the next row of the same BY), "spans^pair^SOURCE^BY^FIELD^START^STOP", "spans^gap^SOURCE^BY^N" (rows at most N s apart); fields of the first row plus start, seconds, count, open.]=]) end
    add([=[## FORMULA
{"query":QUERY without group}, {"const":N}, {"var":NAME}, {"now":true} (like t), {"ref":"name"}, {"op":"add/add_available/sub/mul/div/min/max","args":[A,B]}, {"op":"neg/abs/round/floor/ceil","args":[A]}, {"op":"rate","args":[A,SECONDS_FORMULA]} = A per that many seconds of active time; time:"elapsed" uses the wall-clock range. Accepts range, span or run; per place or day: the time spent there. per_hour, per_minute too. add/add_available/sub/min/max need equal units; add_available uses the known part when only one part exists, div of equal units = ratio; no data or division by zero shows a dash, never 0.]=])
    add("## DATA\nid: type fields. num, copper (1 gold = 10000), sec and xp are numbers. * = also actor seq session t (t = time, seconds since 1970). + = a row per entry of a recorded list, also entry (its place) and current (true = newest known state). Numbers for a thing (item, spell, map, class, states) show their name; filter by number or name: [\"map\",\"eq\",\"Orgrimmar\"]. ITEM = "..S.SHORT[1][2]..". PRICE = "..S.SHORT[2][2]..".")
    local ids,lists,raws={},{},{}
    if P.syncRaw then P.syncRaw() end
    for id,src in pairs(P.sources) do
        if P.isList(id) then
            if not src.generic and (full or not technical(id)) then lists[#lists+1]=id end
        elseif P.isRaw(id) then
            if not src.generic then raws[#raws+1]=id end
        elseif not src.derived then ids[#ids+1]=id end
    end
    table.sort(ids); table.sort(lists); table.sort(raws)
    local rare={}
    for _,id in ipairs(ids) do
        local f=Q.sourceFields(id)
        local common=f.actor and f.seq and f.session and f.t
        if RARE[id] and not full then rare[#rare+1]=id else add(id..(common and "*" or "")..": "..fieldList(f,common,nil,true)) end
    end
    if #rare>0 then add("Also there, their fields only in the reference: "..table.concat(rare," ")) end
    add([=[quests: a row per change; current = in my log now (also quest_objectives), else state turned-in.
money: cause (reason) merchant/auction/mail/trade/trainer/taxi/quest/loot/loot-model/service/guildbank/early/unknown; what = name of the item (sales and purchases too), quest, creature or word (deposit = fee, outbid, repair, flight ...); sold: income gt 0.
rolls: rollChoice need/greed/pass/disenchant. duels: count stage=result; result won/lost/fled.
Words: chat.message.channel say/party/guild/whisper/channel, sender = who; loot.fishing fishing/other; killerType npc/other-player/group-player/environment; classification normal/elite/rare/rareelite/worldboss.
loot: a row per stack, pieces = sum quantity; sourceKind creature/object/item. vendorValue/auctionValue = price * quantity, marketValue = auction else vendor. loot.value follows "valuation" of the query. itemClass/itemSubclass: 7/9 herb, 7/7 metal and stone, 7/5 cloth.
dungeon_visits: a row per stay; instance party/raid, freeAt = when it stops counting towards 5 per hour, inside = still there.
gather: own collection, herb/ore/skin/open; node = name. bag_value: value per bagPlace carried/bank/warband after each change. wallet.balance: gold now. bag_items: contents now, a row per stack (sum quantity), bank too; in my bags = ["bagPlace","eq","carried"].
## Combat intent
- Live: canvas piece "live", "show":"spells" (or done, dps, taken, healing), no filters or math.
- Recorded fights: fight_spells (group spell, sum amount, meterKind=damage), fight_stats (own and others, me: own=true; group name, meterKind=damage/healing), attackers. current=true = the latest one, lastBoss=true = the latest boss fight.
- Log history over a period (Companion): combat_damage (group ability, sum damage) and the other combat_ sources.]=])
    if full then add([=[valuation (loot only): {default:MODE,quality:{"0".."7":MODE},items:{ID:MODE},auctionCut:0..20,boundVendor:true}; MODE vendor/auction/auction-only/max/none.
xp.levelUp = new level. pvp_match: result also draw. dungeon_visits.fresh = new copy. craft_materials: item = ingredient of the output itemID; use required=true, optionCount=1.]=]) end
    if full then add([=[key_use: keys per own cast, keyState one/several/none. ["trackedQuest","eq",true] on money/loot follows the focused quest.]=]) end
    -- lists with the same fields share a line
    local at,shared={},{}
    for _,id in ipairs(lists) do
        local fields=fieldList(Q.sourceFields(id),true,true)
        if at[fields] then shared[at[fields]].ids=shared[at[fields]].ids..", "..id
        else shared[#shared+1]={ids=id,fields=fields}; at[fields]=#shared end
    end
    if full then
        add("## Lists (all *+)")
        for _,line in ipairs(shared) do add(line.ids..": "..line.fields) end
    end
    add([=[## RAW SOURCES
raw:TYPE (journal), raw:st.FUNCTION (client queries: raw:st.GetRestState), raw:ev.EVENT (client events); their lists: list:st., list:ev. All are * sources. Fields below and in the reference; of client queries and events in AI_SPEC_CLIENT.md beside it.]=])
    -- R4-47: the free surface (notepad, checklists, tables with switches), then the controls on it
    add(Canvas.describe(full))
    if ns.WorkspaceControls then add(ns.WorkspaceControls.describe(full)) end
    if full then add([=[Session dashboard: scope "character"; bind earnings to range.run and span.of.run, one loot valuation everywhere; past runs: join intervals "during", group link1.id. Bag slots now: raw:item.bagspace, latest free and total, range last all.]=]) end
    if full and ns.WorkspaceShowcase then
        local farm=S.get("show-farmer")
        if farm then
            add("## Worked example: an editable session dashboard")
            add(S.encode(S.export(farm,lang)))
        end
    end
    local units={}
    for u in pairs(S.UNITS) do units[#units+1]=u end
    table.sort(units)
    add("## UNIT\n"..table.concat(units," ").." (countdown = 2 d 5 h; time = 18:30; item, map, npc, quest, spell = name behind the number)")
    if full then add("## LIMITS\nJSON "..ns.WorkspaceJson.MAX_BYTES.." bytes; formula nodes "..Q.MAX_NODES..", depth "..Q.MAX_DEPTH..".") end
    add("## EXAMPLES")
    add('{"omniview":"component/2","id":"goal","title":"Kill goal","view":"canvas","canvas":{"items":[{"type":"value","x":0,"y":0,"w":1000,"h":300,"formula":{"query":{"source":"kills"}},"barMax":20,"look":"ring"}]}}')
    add('{"omniview":"workspace/2","name":"Farm","range":"today","pages":[{"name":"Today","layout":"grid","items":[{"ref":"map","pos":{"x":0,"y":0,"w":8,"h":5}}]}],"components":[{"omniview":"component/2","id":"map","title":"Kills","view":"heatmap","query":{"source":"kills"}}]}')
    if full then
        add('Canvas with a button that steps through the period, a value and a table:')
        add('{"omniview":"component/2","id":"gold-canvas","title":"Gold","view":"canvas","canvas":{"items":[{"type":"control","control":"cycle","var":"days","label":"Days","options":[{"label":"1","value":1},{"label":"7","value":7}],"value":7,"x":0,"y":0,"w":400,"h":120},{"type":"value","x":420,"y":0,"w":580,"h":120,"unit":"copper","formula":{"query":{"source":"money","range":{"days":{"var":"days"}},"measure":{"agg":"sum","field":"income"}}}},{"type":"table","x":0,"y":140,"w":1000,"h":860,"query":{"source":"money","range":{"days":{"var":"days"}},"group":"cause","measure":{"agg":"sum","field":"income"}},"columns":[{"show":"key"},{"show":"value"}]}]}}')
    end
    add(full and "## Registered raw schemas" or "## Selected raw schemas")
    local ending=lang=="de" and "## Mein Wunsch:" or "## My wish:"
    local reminder="## Remember\nFirst answer = only the visible draft with \"What counts\", no JSON. After approval the valid import, also after a mere thanks or when my yes brings a change (\"yes, but yellow\"): put it in, no second draft, no further question: choose and say what you chose. A different wish instead = its own draft."
    local bytes=#table.concat(out,"\n")+#reminder+1+#ending+2
    local shown={}
    local function raw(id)
        if shown[id] or not P.sources[id] then return end
        local list=fieldList(Q.sourceFields(id),true)
        if list=="" and not full then return end
        local line=id.."*: "..list
        if full or bytes+#line+1<=S.PROMPT_BYTES then
            shown[id]=true
            add(line)
            bytes=bytes+#line+1
        end
    end
    for _,kind in ipairs(OFTEN) do raw("raw:"..kind) end
    if not full then
        local heading="## Lists (all *+)"
        local first=true
        for _,entry in ipairs(shared) do
            local line=entry.ids..": "..entry.fields
            if bytes+#line+1+(first and #heading+1 or 0)<=S.PROMPT_BYTES then
                if first then add(heading); bytes=bytes+#heading+1; first=false end
                add(line); bytes=bytes+#line+1
            end
        end
    end
    for _,id in ipairs(raws) do if not technical(id) then raw(id) end end
    if full then for _,id in ipairs(raws) do raw(id) end end
    if full then
        -- R4-221: which values of the client are fixed choices, and what their numbers say
        local CM=ns.ClientMeaning
        if CM then
            add("## Fixed choices of the client\nOWNER (query, event or structure): value=choice; $ copper, s seconds, t point in time. Then every choice with its numbers.")
            for _,list in ipairs({CM.of,CM.enums}) do
                local names={}
                for name in pairs(list) do names[#names+1]=name end
                table.sort(names)
                for _,name in ipairs(names) do add(name:gsub("^[ce]:","")..": "..list[name]) end
            end
        end
        -- the reference also says what each field means
        add("## Field meanings\nkind.field holds for that source only, field for all others.")
        local names={}
        for name in pairs(ns.WorkspaceFieldHelp.all()) do names[#names+1]=name end
        table.sort(names)
        for _,name in ipairs(names) do add(name..": "..ns.WorkspaceFieldHelp.all()[name][2]) end
    end
    add(reminder)
    add(ending)
    -- Avoid pipes in the WoW edit box. JSON examples spell literal pipes as \\u007c.
    return (table.concat(out,"\n"):gsub("|","/"))
end
