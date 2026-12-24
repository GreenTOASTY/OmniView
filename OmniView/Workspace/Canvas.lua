local _,ns=...
-- R4-47 (owner 13.12.2026, sketch of a notepad): a free surface. One element made only of freely
-- placed pieces: shapes (rectangle, rounded, circle, line, polyline), text, numbers from a formula, a
-- line chart, a checklist whose symbols switch on click, and a table with check and switch columns
-- (a switch picks the valuation of its row, e.g. vendor or auction value).
--
-- def.canvas = {
--   background = {shape="rect"|"round"|"none", color="#rrggbb", border="#rrggbb", borderWidth=0..8, radius=0..48},
--   items = { up to 48 pieces, positions in per mille of the element (x,y,w,h 0..1000) }
-- }
-- A shape with role="shape" is independent. A missing role or "background" keeps it in the artwork.
-- pieces:
--   {type="shape", shape="rect"|"round"|"circle", x,y,w,h, fill?, stroke?, width?, radius?}
--   {type="shape", shape="line", x,y,x2,y2, stroke, width}
--   {type="shape", shape="path", points={{x,y},...} (2-64), closed?, stroke, width}
--   {type="text", x,y,w,h, text, size?, color?, align?}
--   {type="value", x,y,w,h, formula, unit?, size?, color?, align?}
--   {type="chart", x,y,w,h, query (grouped by day|hour|minute|weekday|session), color?, width?}
--   {type="checklist", x,y,w,h, symbols="check"|"status", rows={{text, state?},...} (1-1000), size?, color?}
--   {type="table", x,y,w,h, query (grouped, 50 rows unless limit says more, at most 1000), columns={{show="key"|"icon"|"value"|"check"|"toggle", title?, width? per mille},...},
--    toggle={states={"vendor","auction",...}, labels={"","AH",...}}?, header?, size?, color?}
--   {type="sheet", x,y,w,h, columns={{title?, width? per mille},...} (1-100), rows={{"cell",...},...} (1-1000), header?, size?, color?}
--    a table filled in by hand, without any query
-- What a player clicks (checklist symbols, table checks and switches) belongs to the placed element:
-- item.canvasState[piece index] = {rows={[row]=state}} or {keys={[key]={check=bool, toggle=n}}}.
-- R4-64 (owner 14.12.2026): "1 or 10 tasks, 1 or 100 columns, 1 or 1000 entries". What does not fit the box
-- scrolls (WorkspaceChrome.scroll)
local M={MAX_MAPS=2,ALL_MAPS=6,MAX_ITEMS=48,MAX_ROWS=1000,ROWS=50,MAX_POINTS=64,MAX_TEXT=200,MAX_COLUMNS=100,MAX_CELLS=10000}
ns.WorkspaceCanvas=M

M.SHAPES={rect=true,round=true,circle=true,line=true,path=true}
M.BACKGROUNDS={rect=true,round=true,none=true}
M.ALIGN={LEFT=true,CENTER=true,RIGHT=true}
M.TIME_GROUP_NAMES="day/week/month/hour/minute/weekday/session"
M.TIME_GROUPS={}
for group in M.TIME_GROUP_NAMES:gmatch("%a+") do M.TIME_GROUPS[group]=true end
-- symbol sets of a checklist, in click order
M.SYMBOLS={check={"empty","check"},status={"empty","check","cross","warn"}}
-- R4-217: count = rows behind the group, share = its part of all shown rows (0..1), as in the view "table"
M.COMPUTED={formula=true,count=true,share=true}
M.COLUMNS={count=true,share=true,delete_interval=true,entry_done=true,delete_entry=true,formula=true,key=true,value=true,check=true,toggle=true,icon=true}

-- groups whose rows have a picture in the game
M.ICON_GROUPS={item=true,itemID=true,variantRef=true,spell=true}

local function int(v) return type(v)=="number" and v==v and v==math.floor(v) and v or nil end
local function within(v,lo,hi) v=int(v); return v and v>=lo and v<=hi and v or nil end
local function hex(v) return ns.WorkspaceLayout and ns.WorkspaceLayout.hex(v) or nil end
local function isList(t)
    if type(t)~="table" then return false end
    local n=0
    for k in pairs(t) do
        if type(k)~="number" then return false end
        n=n+1
    end
    return n==#t
end
local function text(v,max)
    if type(v)~="string" then return nil end
    v=v:gsub("\r\n","\n")
    if #v>(max or M.MAX_TEXT) or v:find("|",1,true) or v:gsub("\n",""):find("[\1-\31]") then return nil end
    return v
end

-- Lines and paths keep their point geometry when the rectangular placement is resized.
-- Where 1000 x 1000 of a piece lie on a surface of W x H: left, top, width, height
function M.box(piece,W,H)
    if not piece.fit then return 0,0,W,H end
    local side=math.min(W,H)
    return (W-side)/2,(H-side)/2,side,side
end
-- R4-251: a chart as bars or as a line, as the player switched it at the chart itself
function M.barsOf(item,index,piece)
    local s=type(item)=="table" and type(item.canvasState)=="table" and item.canvasState[index]
    if type(s)=="table" and type(s.bars)=="boolean" then return s.bars end
    return piece.bars==true
end
function M.setBars(item,index,on)
    if type(item.canvasState)~="table" then item.canvasState={} end
    local s=item.canvasState[index]
    if type(s)~="table" then s={}; item.canvasState[index]=s end
    s.bars=on==true
end
function M.pieceRect(piece)
    if piece.shape=="line" then
        local x,y=math.min(piece.x,piece.x2),math.min(piece.y,piece.y2)
        return {x=x,y=y,w=math.max(1,math.abs(piece.x2-piece.x)),h=math.max(1,math.abs(piece.y2-piece.y))}
    elseif piece.shape=="path" then
        local x,y,right,bottom=1000,1000,0,0
        for _,pt in ipairs(piece.points) do
            x,y=math.min(x,pt[1]),math.min(y,pt[2])
            right,bottom=math.max(right,pt[1]),math.max(bottom,pt[2])
        end
        return {x=x,y=y,w=math.max(1,right-x),h=math.max(1,bottom-y)}
    end
    return {x=piece.x or 0,y=piece.y or 0,w=math.max(1,piece.w or 100),h=math.max(1,piece.h or 100)}
end

-- R4-238: warning colours of a number: {{"op":"lt","to":5,"color":"#ff6b5e"},...}, the first that holds counts. "to" is a
-- number, a control {"var":NAME}, with eq/ne a word, and beside one single value also a formula of the same unit.
M.MAX_COLORS=8
local COLOR_OPS={lt=true,le=true,gt=true,ge=true,eq=true,ne=true}
function M.checkColors(list,formulas,defs)
    if not isList(list) or #list<1 or #list>M.MAX_COLORS then return nil,"colors 1-"..M.MAX_COLORS end
    local out={}
    for i,c in ipairs(list) do
        if type(c)~="table" or not COLOR_OPS[c.op] or not hex(c.color) then return nil,"colors "..i..": op, to, color" end
        for k in pairs(c) do if k~="op" and k~="to" and k~="color" then return nil,"colors "..i.." "..tostring(k) end end
        local to=c.to
        if type(to)=="table" then
            if not ns.WorkspaceControls.isVar(to) then
                local u=formulas and ns.WorkspaceQuery.check(to,defs)
                if not u then return nil,"colors "..i.." to" end
            end
            to=ns.WorkspaceSpec.copy(to)
        elseif type(to)=="string" then
            to=text(to,60)
            if not to or c.op~="eq" and c.op~="ne" then return nil,"colors "..i.." to" end
        elseif type(to)~="number" or to~=to then return nil,"colors "..i.." to" end
        out[i]={op=c.op,to=to,color=hex(c.color)}
    end
    return out
end
-- The colour for a value or nil. number(formula) works out a "to" that is not a plain number.
function M.colorOf(list,value,number)
    if value==nil then return nil end
    for i,c in ipairs(list or {}) do
        local to=c.to
        if type(to)=="table" then to=type(to.const)=="number" and to.const or number and number(to,i) or nil end
        local hit
        if c.op=="eq" then hit=to~=nil and value==to
        elseif c.op=="ne" then hit=to~=nil and value~=to
        elseif type(value)=="number" and type(to)=="number" then
            hit=c.op=="lt" and value<to or c.op=="le" and value<=to or c.op=="gt" and value>to or c.op=="ge" and value>=to
        end
        if hit then return c.color end
    end
end
-- the same for a cell: a threshold that belongs to the row was worked out with it
function M.cellColor(col,n,row,value)
    return M.colorOf(col.colors,value,function(_,at) return row.limits and row.limits[n] and row.limits[n][at] end)
end
M.LOOKS={bar=true,column=true,ring=true,arc=true,cells=true}
-- parts of a stacked bar: {{title,color,value},...}, their sum, and the unit
function M.stackRows(piece,defs,range,scope)
    local rows,sum,unit,loading={},0,nil,false
    for i,part in ipairs(piece.parts) do
        local res=ns.WorkspaceQuery.evaluate(part.formula,defs,range,scope)
        unit=unit or res.unit
        if res.status=="indexing" then loading=true end
        local v=type(res.value)=="number" and res.value==res.value and res.value or nil
        rows[i]={title=part.title,color=part.color,value=v}
        if v and v>0 then sum=sum+v end
    end
    return {rows=rows,sum=sum,unit=unit,loading=loading}
end

function M.symbolStates(set) return M.SYMBOLS[set] or M.SYMBOLS.check end
function M.valuationIds()
    local out={}
    for _,v in ipairs(ns.WorkspaceSimple and ns.WorkspaceSimple.VALUATIONS or {}) do out[v.id]=v end
    out.none={id="none",rule={default="none"}}
    out["auction-only"]={id="auction-only",rule={default="auction-only"}}
    return out
end

-- Returns the clean canvas or nil plus a list of reasons ("items 3: query" …).
function M.validate(canvas,defs)
    local Q=ns.WorkspaceQuery
    local errors={}
    local function err(where,why) errors[#errors+1]=where..(why and (": "..why) or "") end
    if type(canvas)~="table" then return nil,{"canvas"} end
    for k in pairs(canvas) do if k~="background" and k~="items" and k~="collapse" and k~="buttons" then err("canvas",tostring(k)) end end
    local out={items={}}
    -- R4-148 i: a small arrow folds the whole surface up and opens it again
    -- R4-227: {"keep":N} folds it down to the band from the top to N per mille; pieces inside the band stay usable
    if canvas.collapse~=nil then
        local c=canvas.collapse
        if type(c)=="table" and c.keep~=nil then
            local ok=within(c.keep,20,900)~=nil
            for k in pairs(c) do if k~="keep" and k~="edge" and k~="folded" then ok=false end end
            if c.edge~=nil and c.edge~="left" and c.edge~="right" then ok=false end
            if ok then out.collapse={keep=c.keep,edge=c.edge,folded=c.folded==true or nil} else err("canvas","collapse keep 20-900") end
        elseif type(c)=="table" then
            -- R4-230 Block 38: any window of the surface stays (x,y,w,h per mille); "edge":"right" keeps the right edge
            local ok=within(c.x,0,980) and within(c.y,0,980) and within(c.w,20,1000) and within(c.h,20,1000)
                and c.x+c.w<=1000 and c.y+c.h<=1000 and (c.edge==nil or c.edge=="left" or c.edge=="right")
            for k in pairs(c) do if k~="x" and k~="y" and k~="w" and k~="h" and k~="edge" and k~="folded" then ok=false end end
            if ok then out.collapse={x=c.x,y=c.y,w=c.w,h=c.h,edge=c.edge,folded=c.folded==true or nil} else err("canvas","collapse {keep} or {x,y,w,h inside 0-1000, edge left/right}") end
        elseif type(c)~="boolean" then err("canvas","collapse")
        else out.collapse=c==true or nil end
    end
    -- R4-227: the look of every button on the surface; a piece's own "style" goes on top
    if canvas.buttons~=nil then
        local st,why=ns.WorkspaceControls.checkStyle(canvas.buttons)
        if st then out.buttons=st else err("canvas","buttons "..tostring(why)) end
    end
    local figures,mapsHere,mapsAll=0,0,0
    -- R4-310: maps that take turns (each visible for another value of one menu) count as one place
    do
        local menus={}
        for _,p in ipairs(type(canvas.items)=="table" and canvas.items or {}) do
            if type(p)=="table" and p.type=="map" then
                local v=p.visible
                mapsAll=mapsAll+1
                if type(v)=="table" and type(v.variable)=="string" and v.equals~=nil and type(v.equals)~="table" then
                    local menu=menus[v.variable] or {}
                    menus[v.variable]=menu; menu[v.equals]=(menu[v.equals] or 0)+1
                else mapsHere=mapsHere+1 end
            end
        end
        for _,menu in pairs(menus) do
            local most=0
            for _,n in pairs(menu) do most=math.max(most,n) end
            mapsHere=mapsHere+most
        end
    end
    local bg=canvas.background
    if bg~=nil then
        if type(bg)~="table" then err("background") else
            local b={shape=bg.shape or "round",color=bg.color,border=bg.border,borderWidth=bg.borderWidth,radius=bg.radius}
            if not M.BACKGROUNDS[b.shape] then err("background","shape") end
            if b.color~=nil and not hex(b.color) then err("background","color") end
            if b.border~=nil and not hex(b.border) then err("background","border") end
            if b.borderWidth~=nil and not within(b.borderWidth,0,8) then err("background","borderWidth") end
            if b.radius~=nil and not within(b.radius,0,48) then err("background","radius") end
            for k in pairs(bg) do
                if k~="shape" and k~="color" and k~="border" and k~="borderWidth" and k~="radius" then err("background",tostring(k)) end
            end
            b.color,b.border=hex(b.color),hex(b.border)
            out.background=b
        end
    end
    local items=canvas.items
    if not isList(items) or #items>M.MAX_ITEMS then
        err("items","count")
        return nil,errors
    end
    local ALLOWED={type=true,role=true,x=true,y=true,w=true,h=true,x2=true,y2=true,shape=true,fill=true,stroke=true,width=true,radius=true,
        points=true,closed=true,text=true,editable=true,size=true,color=true,align=true,formula=true,unit=true,barMax=true,query=true,symbols=true,rows=true,
        columns=true,toggle=true,header=true,series=true,bars=true,axis=true,title=true,pivot=true,
        visible=true,reset=true,control=true,var=true,label=true,value=true,options=true,min=true,max=true,step=true,
        category=true,auto=true,model=true,show=true,style=true,display=true,empty=true,sortable=true,top=true,heat=true,
        colors=true,tiles=true,lowest=true,tip=true,parts=true,legend=true,font=true,outline=true,even=true,fit=true,lines=true,line=true,symbol=true,item=true,spell=true,round=true,look=true,thick=true,track=true,number=true,cells=true,
        actions=true,confirm=true,active=true,enabled=true,span=true,select=true,folded=true,onStop=true,onDrop=true,countdown=true,["repeat"]=true,doneColor=true,range=true,window=true,speed=true,
        mapLayers=true,mapViews=true,mapPlay=true,mapArea=true,mapTone=true,heatForm=true}
    local names={}
    for i,p in ipairs(items) do
        local where="items "..i
        if type(p)~="table" then err(where) else
            for k in pairs(p) do if not ALLOWED[k] then err(where,tostring(k)) end end
            local c={type=p.type}
            -- R4-230 Block 38: own place while the surface is folded
            if p.folded~=nil then
                local f=p.folded
                local ok=type(f)=="table" and within(f.x,0,1000) and within(f.y,0,1000) and within(f.w,1,1000) and within(f.h,1,1000)
                for k in pairs(type(f)=="table" and f or {}) do if k~="x" and k~="y" and k~="w" and k~="h" then ok=false end end
                if ok then c.folded={x=f.x,y=f.y,w=f.w,h=f.h} else err(where,"folded {x,y,w,h}") end
            end
            if p.title~=nil and p.type~="chart" then err(where,"title") end
            if p.empty~=nil and p.type~="value" and p.type~="control" and p.type~="table" then err(where,"empty") end
            if p.heat~=nil and p.type~="table" then err(where,"heat") end
            if p.top~=nil and p.type~="table" then err(where,"top") end
            if p.sortable~=nil and (p.type~="table" or type(p.sortable)~="boolean") then err(where,"sortable") end
            if p.select~=nil and p.type~="table" then err(where,"select (tables)") end
            -- R4-239: a circle that stays round in every size, a table without lines, a picture of an item, a spell or a symbol
            -- a ring and a speedometer are round anyway
            if p.even~=nil and not (p.even==true and (p.look=="ring" or p.look=="arc")) then if p.shape~="circle" or type(p.even)~="boolean" then err(where,"even (circle)") else c.even=p.even or nil end end
            -- R4-244: pieces with fit share the largest centred square, so a picture made of several shapes keeps its form
            if p.fit~=nil then if type(p.fit)~="boolean" then err(where,"fit") else c.fit=p.fit or nil end end
            if p.line~=nil then c.line=(p.type=="table" or p.type=="chart") and hex(p.line) or nil; if not c.line then err(where,"line: #rrggbb (table, chart)") end end
            if p.lines~=nil then if p.type~="table" or type(p.lines)~="boolean" then err(where,"lines (table)") else c.lines=p.lines end end
            if p.type~="icon" and (p.symbol~=nil or p.item~=nil or p.spell~=nil or p.round~=nil) then err(where,"symbol, item, spell, round (icon)") end
            if p.font~=nil then c.font=p.type~="shape" and p.type~="model" and ns.WorkspaceControls.FONTS[p.font] and p.font or nil; if not c.font then err(where,"font: text/head/quest/fight") end end
            if p.outline~=nil then if type(p.outline)~="boolean" or p.type=="shape" then err(where,"outline") else c.outline=p.outline or nil end end
            -- R4-239: how a number is drawn against its goal (barMax; live percentages: 100)
            if p.look~=nil then
                local ok=p.type=="value" and M.LOOKS[p.look] or p.type=="live" and M.LOOKS[p.look] and ns.WorkspaceLive.GAME[p.show]
                    or p.type=="stack" and (p.look=="ring" or p.look=="bar")
                if not ok then err(where,"look: bar/column/ring/arc/cells (value and live game values with barMax), ring (stack)")
                elseif p.type=="value" and p.barMax==nil then err(where,"look needs barMax")
                -- R4-268: a bar of a live value, or with its own colour behind, is a form like the others; else it is the default
                elseif p.look~="bar" or p.type=="live" or p.type=="value" and p.track~=nil then c.look=p.look end
            elseif p.type=="value" and p.barMax~=nil and p.track~=nil then c.look="bar"
            end
            if p.thick~=nil then if type(p.thick)~="boolean" or not (c.look=="ring" or c.look=="arc") then err(where,"thick (ring, arc)") else c.thick=p.thick or nil end end
            if p.track~=nil then c.track=c.look and hex(p.track) or nil; if not c.track then err(where,"track (look)") end end
            if p.number~=nil then if type(p.number)~="boolean" or not (p.barMax~=nil or c.look) then err(where,"number (look)") else c.number=p.number end end
            if p.cells~=nil then c.cells=c.look=="cells" and within(p.cells,2,200) or nil; if not c.cells then err(where,"cells 2-200 (look cells)") end end
            if p.colors~=nil then
                if p.type=="live" and (p.show=="group" or ns.WorkspaceLive.GAME[p.show]) then
                    local list,why=M.checkColors(p.colors,false,defs)
                    if list then c.colors=list else err(where,why) end
                elseif p.control=="stopwatch" and p.countdown~=nil then
                    -- R4-279: the time left of a countdown changes its colour
                    local list,why=M.checkColors(p.colors,false,defs)
                    if list then c.colors=list else err(where,why) end
                elseif p.type~="value" then err(where,"colors (values, live game values and table columns)")
                else
                    local list,why=M.checkColors(p.colors,true,defs)
                    if list then c.colors=list else err(where,why) end
                end
            end
            if p.lowest~=nil then
                if p.type~="live" or p.show~="group" or type(p.lowest)~="boolean" then err(where,"lowest: true (live group)") else c.lowest=p.lowest or nil end
            end
            if p.tiles~=nil then
                if p.type~="table" or p.pivot~=nil or not within(p.tiles,1,12) then err(where,"tiles 1-12 (tables without pivot)") else c.tiles=p.tiles end
            end
            if p.tip~=nil then
                c.tip=({value=true,text=true,live=true,stack=true})[p.type] and text(p.tip,300) or nil
                if not c.tip then err(where,"tip (value, text, live, stack; tables: per column)") end
            end
            if (p.parts~=nil or p.legend~=nil) and p.type~="stack" then err(where,"parts and legend (stack)") end
            if p.barMax~=nil and p.type=="live" and ns.WorkspaceLive.GAME[p.show] then
                if type(p.barMax)=="number" and p.barMax>0 and p.barMax<=1e15 then c.barMax=p.barMax else err(where,"barMax (a number)") end
            elseif p.barMax~=nil and p.type~="value" then err(where,"barMax") end
            if p.type~="control" then
                for _,k in ipairs({"control","var","label","value","options","min","max","step","category","auto","display","actions","confirm","active","enabled","span","onStop","onDrop","range","window","speed"}) do if p[k]~=nil then err(where,k) end end
            end
            if p.style~=nil and p.type~="control" and p.type~="table" then err(where,"style (controls and tables)") end
            if p.reset~=nil and p.type~="checklist" then err(where,"reset") end
            if p.editable~=nil and (p.type~="text" or type(p.editable)~="boolean") then err(where,"editable") end
            if p.visible~=nil then
                local ok,why=ns.WorkspaceConditions.check(p.visible,defs)
                if ok then c.visible=ns.WorkspaceSpec.copy(p.visible) else err(where,"visible "..tostring(why)) end
            end
            if p.role~=nil and (p.type~="shape" or p.role~="shape" and p.role~="background" and p.role~="decoration") then err(where,"role") end
            if p.pivot~=nil and p.type~="table" then err(where,"pivot") end
            if p.series~=nil and p.type~="chart" then err(where,"series") end
            if p.model~=nil and p.type~="model" then err(where,"model") end
            if p.show~=nil and p.type~="live" then err(where,"show") end
            if p.type~="map" and (p.mapLayers~=nil or p.mapViews~=nil or p.mapPlay~=nil or p.mapArea~=nil or p.mapTone~=nil or p.heatForm~=nil) then err(where,"mapLayers, mapViews, mapPlay, mapArea, mapTone, heatForm (map)") end
            local box=p.type~="shape" or (p.shape~="line" and p.shape~="path")
            if box then
                c.x,c.y,c.w,c.h=within(p.x,0,1000),within(p.y,0,1000),within(p.w,1,1000),within(p.h,1,1000)
                if not (c.x and c.y and c.w and c.h) then err(where,"position") end
            end
            if p.color~=nil then c.color=hex(p.color); if not c.color then err(where,"color") end end
            if p.size~=nil then c.size=within(p.size,6,96); if not c.size then err(where,"size") end end
            if p.align~=nil then c.align=M.ALIGN[p.align] and p.align or nil; if not c.align then err(where,"align") end end
            if p.type=="shape" then
                c.shape,c.role=p.shape,p.role
                if not M.SHAPES[p.shape] then err(where,"shape") end
                if p.fill~=nil then c.fill=hex(p.fill); if not c.fill then err(where,"fill") end end
                if p.stroke~=nil then c.stroke=hex(p.stroke); if not c.stroke then err(where,"stroke") end end
                if p.width~=nil then c.width=within(p.width,1,12); if not c.width then err(where,"width") end end
                if p.radius~=nil then c.radius=within(p.radius,0,48); if not c.radius then err(where,"radius") end end
                if p.shape=="line" then
                    c.x,c.y,c.x2,c.y2=within(p.x,0,1000),within(p.y,0,1000),within(p.x2,0,1000),within(p.y2,0,1000)
                    if not (c.x and c.y and c.x2 and c.y2) then err(where,"position") end
                elseif p.shape=="path" then
                    local ok=isList(p.points) and #p.points>=2 and #p.points<=M.MAX_POINTS
                    c.points={}
                    if ok then
                        for n,pt in ipairs(p.points) do
                            local x,y=isList(pt) and #pt==2 and within(pt[1],0,1000),isList(pt) and #pt==2 and within(pt[2],0,1000)
                            if not (x and y) then ok=false; break end
                            c.points[n]={x,y}
                        end
                    end
                    if not ok then err(where,"points") end
                    if p.closed~=nil and type(p.closed)~="boolean" then err(where,"closed") end
                    c.closed=p.closed==true or nil
                end
                if not (c.fill or c.stroke) then err(where,"fill or stroke") end
            elseif p.type=="icon" then
                local id=p.item or p.spell
                local one=(p.symbol and 1 or 0)+(p.item and 1 or 0)+(p.spell and 1 or 0)
                if one~=1 or p.symbol and not ns.WorkspaceLayout.isIcon(p.symbol)
                    or id and not (ns.WorkspaceControls.isVar(id) or type(id)=="number" and id%1==0 and id>0 and id<2^31) then
                    err(where,"icon: one of symbol ("..table.concat(ns.WorkspaceLayout.ICONS,"/").."), item, spell (number or {\"var\":NAME})")
                end
                c.symbol,c.item,c.spell=p.symbol,ns.WorkspaceSpec.copy(p.item),ns.WorkspaceSpec.copy(p.spell)
                if p.round~=nil and type(p.round)~="boolean" then err(where,"round") else c.round=p.round or nil end
            elseif p.type=="text" then
                c.text,c.editable=text(p.text),p.editable==true or nil
                if not c.text or c.text=="" then err(where,"text") end
            elseif p.type=="value" then
                local u,why=Q.check(p.formula,defs)
                if not u then err(where,"formula "..tostring(why)) end
                if p.unit~=nil and not (ns.WorkspaceSpec.UNITS[p.unit]) then err(where,"unit") end
                c.formula=ns.WorkspaceSpec.copy(p.formula)
                local base=type(u)=="string" and (u:match("^rate|([^|]+)|") or u)
                c.unit=p.unit or (base and ns.WorkspaceSpec.UNITS[base] and base) or "number"
                if type(p.barMax)=="table" then
                    local target=Q.check(p.barMax,defs)
                    if target and target~="text" and (target=="number" or target==u) then
                        c.barMax=ns.WorkspaceSpec.copy(p.barMax)
                    else err(where,"barMax formula unit") end
                elseif p.barMax~=nil then
                    if type(p.barMax)=="number" and p.barMax>0 and p.barMax<=1e15 then c.barMax=p.barMax
                    else err(where,"barMax") end
                end
                if p.empty~=nil then
                    c.empty=text(p.empty,40)
                    if not c.empty then err(where,"empty") end
                end
            elseif p.type=="stack" then
                -- R4-238: one bar divided into parts, with their names and values below
                c.parts={}
                if p.legend~=nil and type(p.legend)~="boolean" then err(where,"legend") else c.legend=p.legend end
                if p.unit~=nil then if ns.WorkspaceSpec.UNITS[p.unit] then c.unit=p.unit else err(where,"unit") end end
                local first
                if not isList(p.parts) or #p.parts<1 or #p.parts>8 then err(where,"parts 1-8") else
                    for n,part in ipairs(p.parts) do
                        local title=type(part)=="table" and text(part.title,40)
                        if not title or title=="" or not hex(part.color) then err(where,"part "..n..": title, color, formula") else
                            local u,why=Q.check(part.formula,defs)
                            if not u or u=="text" then err(where,"part "..n.." formula "..tostring(why))
                            elseif first and u~=first then err(where,"part "..n..": unit "..tostring(u).." instead of "..tostring(first)) end
                            first=first or u
                            c.parts[n]={title=title,color=hex(part.color),formula=ns.WorkspaceSpec.copy(part.formula)}
                        end
                    end
                end
            elseif p.type=="chart" then
                local u,why=Q.checkQuery(p.query)
                if not u then err(where,"query "..tostring(why))
                elseif not M.TIME_GROUPS[p.query.group] then err(where,"group: "..M.TIME_GROUP_NAMES.."; use a table for categories") end
                if p.width~=nil then c.width=within(p.width,1,6); if not c.width then err(where,"width") end end
                c.query=ns.WorkspaceSpec.copy(p.query)
                if p.formula~=nil then
                    local plan,reason
                    if u then plan,reason=Q.groupPlan(p.formula,defs,p.query.group) end
                    if not plan then err(where,"formula "..tostring(reason or "query"))
                    elseif p.series then err(where,"formula with series")
                    else
                        for _,leaf in pairs(plan.queries) do
                            if leaf.group~=p.query.group then err(where,"formula group must match chart") end
                        end
                        c.formula=ns.WorkspaceSpec.copy(p.formula)
                    end
                end
                -- R4-83, R4-280: the same values as columns instead of a line; several series stand side by side
                if p.bars~=nil then
                    if type(p.bars)~="boolean" then err(where,"bars") else c.bars=p.bars or nil end
                end
                if p.title~=nil then if p.title=="" or text(p.title,40) then c.title=p.title=="" and "" or text(p.title,40) else err(where,"title") end end
                if p.axis~=nil then if type(p.axis)~="boolean" then err(where,"axis") else c.axis=p.axis end end
                if p.series~=nil then
                    if not isList(p.series) or #p.series<1 or #p.series>5 then err(where,"series")
                    elseif u then
                        c.series={}
                        for i,s in ipairs(p.series) do
                            local title=type(s)=="table" and text(s.title,40)
                            local plan,reason
                            if title then plan,reason=Q.groupPlan(s.formula,defs,p.query.group) end
                            if not plan then err(where,"series "..i..(reason and ": "..reason or ""))
                            elseif title=="" or not hex(s.color) or (s.cumulative~=nil and type(s.cumulative)~="boolean") then err(where,"series "..i)
                            else
                                for _,query in pairs(plan.queries) do
                                    if query.group~=p.query.group then err(where,"series "..i..": group must match chart") end
                                end
                                c.series[i]={title=title,color=hex(s.color),cumulative=s.cumulative or nil,formula=ns.WorkspaceSpec.copy(s.formula)}
                            end
                        end
                    end
                end
            elseif p.type=="model" then
                -- R4-148 i: a 3D figure (or the party side by side) as a piece of the surface; one per surface
                figures=figures+1
                if not ns.WorkspaceSpec.model(p.model) or figures>1 then err(where,"model") end
                c.model=ns.WorkspaceSpec.copy(p.model)
            elseif p.type=="map" then
                -- R4-253: a map inside another element, with the same layers, switch menu and time line as an element of its own
                if mapsHere>M.MAX_MAPS then err(where,"at most "..M.MAX_MAPS.." maps at once")
                elseif mapsAll>M.ALL_MAPS then err(where,"at most "..M.ALL_MAPS.." maps") end
                local ok,why
                if (p.mapViews~=nil)==(p.mapLayers~=nil) then ok,why=false,"map needs mapLayers or mapViews"
                elseif p.mapViews~=nil then ok,why=ns.WorkspaceMapViews.validate(p.mapViews)
                else ok,why=ns.WorkspaceMapLayers.validate(p.mapLayers) end
                if not ok then err(where,tostring(why)) end
                if p.mapPlay~=nil and type(p.mapPlay)~="boolean" then err(where,"mapPlay") end
                if p.mapArea~=nil and p.mapArea~="world" and p.mapArea~="zone" then err(where,"mapArea") end
                if p.mapTone~=nil and not ns.WorkspaceLayout.MAP_TONES[p.mapTone] then err(where,"mapTone") end
                if p.heatForm~=nil and not ns.WorkspaceHeat.FORMS[p.heatForm] then err(where,"heatForm") end
                c.mapLayers,c.mapViews=ns.WorkspaceSpec.copy(p.mapLayers),ns.WorkspaceSpec.copy(p.mapViews)
                c.mapPlay,c.mapArea,c.mapTone,c.heatForm=p.mapPlay or nil,p.mapArea,p.mapTone,p.heatForm
            elseif p.type=="live" then
                -- R4-219: what the client shows of the running fight (Workspace/Live.lua)
                if not ns.WorkspaceLive.SHOW[p.show] then err(where,"show: "..table.concat(ns.WorkspaceLive.ORDER,"/")) end
                c.show=p.show
            elseif p.type=="control" then
                ns.WorkspaceControls.check(p,c,function(why) err(where,why) end)
                if c.control=="fold" and (not M.inBand(c,M.band(out)) or p.visible) then
                    err(where,"fold needs an always visible position inside canvas.collapse.keep")
                end
                if c.var and names[c.var] then err(where,"var twice") end
                names[c.var or ""]=true
            elseif p.type=="checklist" then
                if p.reset~=nil and p.reset~="daily" and p.reset~="session" then err(where,"reset") end
                c.reset=p.reset
                c.symbols=p.symbols or "check"
                if not M.SYMBOLS[c.symbols] then err(where,"symbols") end
                local states={}
                for _,s in ipairs(M.symbolStates(c.symbols)) do states[s]=true end
                c.rows={}
                if not isList(p.rows) or #p.rows==0 or #p.rows>M.MAX_ROWS then err(where,"rows") else
                    for n,row in ipairs(p.rows) do
                        local t=type(row)=="table" and text(row.text,80)
                        local state=type(row)=="table" and (row.state or "empty")
                        if not t or (state and not states[state]) then err(where,"row "..n) else c.rows[n]={text=t,state=state} end
                    end
                end
            elseif p.type=="sheet" then
                c.columns,c.rows={},{}
                if not isList(p.columns) or #p.columns==0 or #p.columns>M.MAX_COLUMNS then err(where,"columns") else
                    for n,col in ipairs(p.columns) do
                        local title=type(col)=="table" and col.title~=nil and text(col.title,24) or nil
                        local width=type(col)=="table" and col.width~=nil and within(col.width,1,1000) or nil
                        if type(col)~="table" or (col.title~=nil and not title) or (col.width~=nil and not width) then err(where,"column "..n)
                        else c.columns[n]={title=title,width=width} end
                    end
                end
                if not isList(p.rows) or #p.rows==0 or #p.rows>M.MAX_ROWS or #p.rows*#c.columns>M.MAX_CELLS then err(where,"rows") else
                    for n,row in ipairs(p.rows) do
                        local cells={}
                        for i=1,#c.columns do
                            local v=type(row)=="table" and row[i]
                            if type(v)=="number" then v=tostring(v) end
                            v=v and text(v,80) or (v==nil or v==false or v=="") and "" or nil
                            if type(row)~="table" or not v then err(where,"row "..n); break end
                            cells[i]=v
                        end
                        c.rows[n]=cells
                    end
                end
                if p.header~=nil and type(p.header)~="boolean" then err(where,"header") end
                c.header=p.header~=false
            elseif p.type=="table" then
                local u,why=Q.checkQuery(p.query)
                if not u then err(where,"query "..tostring(why))
                elseif p.query.group==nil then err(where,"group") end
                c.query=ns.WorkspaceSpec.copy(p.query)
                -- an order or a filter by a column needs all rows before the first ones are chosen
                local whole=p.top~=nil
                for _,col in ipairs(type(p.columns)=="table" and p.columns or {}) do whole=whole or type(col)=="table" and (col.sort~=nil or col.keep~=nil) end
                if type(c.query)=="table" then c.query.limit=math.min(tonumber(c.query.limit) or whole and M.MAX_ROWS or M.ROWS,M.MAX_ROWS) end
                if p.pivot~=nil then
                    if not u or type(p.pivot)~="string" or p.pivot==p.query.group
                        or not Q.checkGroup(p.pivot,Q.fields(p.query)) or p.toggle then err(where,"pivot")
                    else c.pivot=p.pivot end
                end
                c.sortable=p.sortable
                -- R4-288: numbers as coloured boxes, the higher the stronger
                if p.heat~=nil then c.heat=hex(p.heat); if not c.heat then err(where,"heat #rrggbb") end end
                -- R4-284: so many rows, counted after the order and the kept rows of the columns
                if p.top~=nil then c.top=within(p.top,1,1000); if not c.top or p.top%1~=0 then err(where,"top 1-1000") end end
                -- R4-238: what stands there while the table has no row
                if p.empty~=nil then
                    c.empty=text(p.empty,120)
                    if not c.empty then err(where,"empty") end
                end
                -- R4-230 Block 37: a click on a row publishes its key into a "select" control
                if p.select~=nil then
                    if not ns.WorkspaceControls.validName(p.select) or type(p.query)~="table" or type(p.query.group)~="string" then err(where,"select needs a grouped query and a control name")
                    else c.select=p.select end
                end
                c.columns={}
                local toggles=0
                if not isList(p.columns) or #p.columns==0 or #p.columns>M.MAX_COLUMNS then err(where,"columns") else
                    for n,col in ipairs(p.columns) do
                        local show=type(col)=="table" and col.show
                        if not M.COLUMNS[show] then err(where,"column "..n) else
                            local title=col.title~=nil and text(col.title,40) or nil
                            if col.title~=nil and not title then err(where,"column "..n.." title") end
                            local width=col.width~=nil and within(col.width,1,1000) or nil
                            if col.width~=nil and not width then err(where,"column "..n.." width") end
                            c.columns[n]={show=show,title=title,width=width}
                            if col.unit~=nil then
                                -- R4-230: a value column may name its unit too (own entries keep plain numbers)
                                if not (M.COMPUTED[show] or show=="value") or not ns.WorkspaceSpec.UNITS[col.unit] then err(where,"column "..n.." unit")
                                else c.columns[n].unit=col.unit end
                            end
                            -- R4-238: warning colours, a bar behind the number, an explanation at the heading
                            if col.colors~=nil then
                                local list,why=nil,"colors (formula and value columns)"
                                if M.COMPUTED[show] or show=="value" then list,why=M.checkColors(col.colors,true,defs) end
                                -- R4-309: a threshold may be a value of the row itself (full = its own maximum)
                                for _,o in ipairs(list or {}) do
                                    if type(o.to)=="table" and not ns.WorkspaceControls.isVar(o.to) then
                                        local plan,reason=Q.groupPlan(o.to,defs,type(p.query)=="table" and p.query.group)
                                        if not plan then list,why=nil,"colors to: "..tostring(reason); break end
                                    end
                                end
                                if list then c.columns[n].colors=list else err(where,"column "..n.." "..tostring(why)) end
                            end
                            -- R4-284: the order a table starts with, and rows whose number does not fit stay away
                            if col.sort~=nil then
                                if (col.sort~="desc" and col.sort~="asc") or not (M.COMPUTED[show] or show=="value" or show=="key") then err(where,"column "..n.." sort: desc/asc") else c.columns[n].sort=col.sort end
                            end
                            if col.keep~=nil then
                                local list=type(col.keep)=="table" and (M.COMPUTED[show] or show=="value") and M.checkColors({{op=col.keep.op,to=col.keep.to,color="#ffffff"}})
                                for k in pairs(type(col.keep)=="table" and col.keep or {}) do if k~="op" and k~="to" then list=nil end end
                                if not list then err(where,"column "..n.." keep: op, to") else c.columns[n].keep={op=list[1].op,to=list[1].to} end
                            end
                            if col.empty~=nil then
                                c.columns[n].empty=show=="formula" and text(col.empty,24) or nil
                                if not c.columns[n].empty then err(where,"column "..n.." empty") end
                            end
                            if col.bar~=nil then
                                -- R4-306: full at a value of the row itself (the maximum of this profession)
                                if type(col.bar)=="table" and (M.COMPUTED[show] or show=="value") then
                                    local plan,reason=Q.groupPlan(col.bar,defs,type(p.query)=="table" and p.query.group)
                                    if not plan or plan.unit=="text" then err(where,"column "..n.." bar formula "..tostring(reason or "text")) else c.columns[n].bar=ns.WorkspaceSpec.copy(col.bar) end
                                elseif not (M.COMPUTED[show] or show=="value") or not (type(col.bar)=="boolean" or type(col.bar)=="number" and col.bar>0 and col.bar<=1e15) then err(where,"column "..n.." bar: true, its full value or a formula")
                                else c.columns[n].bar=col.bar or nil end
                            end
                            -- R4-239: the bar in a colour of its own, as wide as its column or behind the whole row
                            if col.barColor~=nil then
                                c.columns[n].barColor=col.bar and hex(col.barColor) or nil
                                if not c.columns[n].barColor then err(where,"column "..n.." barColor (with bar)") end
                            end
                            if col.barWide~=nil then
                                if not col.bar or type(col.barWide)~="boolean" then err(where,"column "..n.." barWide (with bar)") else c.columns[n].barWide=col.barWide or nil end
                            end
                            if col.color~=nil then
                                c.columns[n].color=hex(col.color)
                                if not c.columns[n].color then err(where,"column "..n.." color") end
                            end
                            if col.tip~=nil then
                                c.columns[n].tip=text(col.tip,300)
                                if not c.columns[n].tip then err(where,"column "..n.." tip") end
                            end
                            if col.format~=nil then
                                if show~="formula" or col.format~="start" then err(where,"column "..n.." format")
                                else c.columns[n].format=col.format end
                            end
                            if show=="delete_interval" and (not u or p.query.source~="intervals" or p.query.group~="id") then
                                err(where,"delete_interval needs intervals grouped by id")
                            end
                            if (show=="entry_done" or show=="delete_entry") and (not u or p.query.source~="own_entries" or p.query.group~="id") then
                                err(where,show.." needs own_entries grouped by id")
                            end
                            if show=="formula" then
                                local plan,reason=Q.groupPlan(col.formula,defs,type(p.query)=="table" and p.query.group)
                                if not plan then err(where,"column "..n.." "..tostring(reason))
                                else c.columns[n].formula=ns.WorkspaceSpec.copy(col.formula) end
                            elseif col.formula~=nil then err(where,"column "..n.." formula") end
                            if show=="toggle" then toggles=toggles+1 end
                        end
                    end
                    -- an AI may give percent (70/30) instead of per mille: a sum of at most 100 counts as percent
                    local sum=0
                    for _,col in ipairs(c.columns) do sum=sum+(col.width or 0) end
                    if sum>0 and sum<=100 then for _,col in ipairs(c.columns) do if col.width then col.width=col.width*10 end end end
                end
                if toggles>1 then err(where,"one toggle column") end
                if toggles==1 or p.toggle~=nil then
                    local t=p.toggle
                    local known=M.valuationIds()
                    local ok=type(t)=="table" and isList(t.states) and #t.states>=2 and #t.states<=4
                        and (t.labels==nil or (isList(t.labels) and #t.labels==#t.states))
                    if ok then
                        for n,s in ipairs(t.states) do if not known[s] then ok=false end end
                        for _,l in ipairs(t.labels or {}) do if not (text(l,8)) then ok=false end end
                    end
                    if ok and type(p.query)=="table" and p.query.source~="loot" then ok=false end
                    if not ok or toggles~=1 then err(where,"toggle") end
                    c.toggle={states=ns.WorkspaceSpec.copy(t and t.states),labels=t and ns.WorkspaceSpec.copy(t.labels)}
                end
                -- R4-277: rows that are ticked off step back into this colour
                if p.doneColor~=nil then
                    local ticks=false
                    for _,col in ipairs(c.columns) do ticks=ticks or col.show=="entry_done" or col.show=="check" end
                    c.doneColor=ticks and hex(p.doneColor) or nil
                    if not c.doneColor then err(where,"doneColor (with a column entry_done or check)") end
                end
                if p.header~=nil and type(p.header)~="boolean" then err(where,"header") end
                c.header=p.header~=false
                if p.style~=nil then
                    local st,why=ns.WorkspaceControls.checkStyle(p.style)
                    if st then c.style=st else err(where,why) end
                end
            else
                err(where,"type")
            end
            out.items[i]=c
        end
        -- R4-230: a button's targets on this surface must be of a fitting kind; "fold" needs canvas.collapse
        for i,c in ipairs(out.items) do
            if c.select then
                for _,o in ipairs(out.items) do
                    if o.type=="control" and o.var==c.select and o.control~="select" then err("items["..i.."]","select: "..c.select.." is no select control") end
                end
            end
            for n,act in ipairs(c.control=="button" and c.actions or {}) do
                local name=ns.WorkspaceControls.actionTarget(act)
                local target
                for _,o in ipairs(out.items) do if o.type=="control" and o.var==name then target=o end end
                if act.fold and not out.collapse then err("items["..i.."]","action "..n.." fold needs canvas.collapse") end
                if target and not ns.WorkspaceControls.actionFits(act,target) then err("items["..i.."]","action "..n.." does not fit control "..name) end
            end
        end
    end
    if #errors>0 then return nil,errors end
    return out
end

-- Keep manually chosen column titles. A price switch needs loot values, icons need item keys.
function M.setQuery(piece,query)
    local q=ns.WorkspaceSpec.copy(query)
    if piece.query.limit then q.limit=piece.query.limit end
    piece.query=q
    piece.pivot=nil
    for _,col in ipairs(piece.columns or {}) do
        if col.show=="toggle" and not (q.source=="loot" and q.measure and q.measure.field=="value") then
            piece.toggle=nil
            col.show,col.title="check",""
        elseif col.show=="icon" and not M.ICON_GROUPS[q.group] then
            col.show,col.title="key",""
        end
    end
end

-- Click state of one placed element ---------------------------------------------------------------------
local function stateOf(item,index,create)
    if type(item)~="table" then return nil end
    if type(item.canvasState)~="table" then
        if not create then return nil end
        item.canvasState={}
    end
    local s=item.canvasState[index]
    if type(s)~="table" then
        if not create then return nil end
        s={}
        item.canvasState[index]=s
    end
    return s
end
-- R4-35: a daily plan starts empty again each day, or with each session
local function period(piece)
    if piece.reset=="daily" then return (date or os.date)("%Y-%m-%d") end
    if piece.reset=="session" then return tostring(ns.WorkspaceProvider.sessionStart() or 0) end
end
-- R4-227: the band that stays when folded (per mille from the top), nil = only the arrow
function M.keep(canvas)
    local b=M.band(canvas)
    return b and b.x==0 and b.y==0 and b.w==1000 and b.h or nil
end
-- R4-230 Block 38: the window that stays when folded {x,y,w,h,edge}, nil = only the arrow
function M.band(canvas)
    local c=type(canvas)=="table" and canvas.collapse
    if type(c)~="table" then return nil end
    if c.keep then return {x=0,y=0,w=1000,h=c.keep,edge=c.edge} end
    return {x=c.x,y=c.y,w=c.w,h=c.h,edge=c.edge}
end
-- a piece stays on a folded surface when it lies inside the band; "folded" places it there in that state
function M.inBand(piece,band)
    if not band then return false end
    if type(band)=="number" then band={x=0,y=0,w=1000,h=band} end
    local r=piece.folded or M.pieceRect(piece)
    if r.y<band.y or r.y+r.h>band.y+band.h then return false end
    if band.x>0 or band.w<1000 then return r.x>=band.x and r.x+r.w<=band.x+band.w end
    return true
end
-- the surface has its own fold button, so the corner arrow is left out
function M.ownFold(canvas)
    for _,p in ipairs(type(canvas)=="table" and canvas.items or {}) do
        if p.type=="control" and p.control=="fold" then return true end
        -- R4-230: a button that folds the surface replaces the arrow as well
        for _,a in ipairs(p.type=="control" and p.control=="button" and p.actions or {}) do if a.fold then return true end end
    end
    return false
end
-- folded up with the small arrow (canvas.collapse)
-- R4-239: "folded":true in canvas.collapse = a freshly placed element starts folded up
local function startsFolded(item)
    local def=item.ref and ns.WorkspaceSpec.get(item.ref)
    local c=def and def.canvas and def.canvas.collapse
    return type(c)=="table" and c.folded==true
end
function M.collapsed(item)
    if type(item)~="table" then return false end
    local own
    if type(item.canvasState)=="table" then own=item.canvasState.collapsed end
    if type(own)=="boolean" then return own end
    return startsFolded(item)
end
function M.setCollapsed(item,on)
    if type(item)~="table" then return end
    if type(item.canvasState)~="table" then item.canvasState={} end
    if on then item.canvasState.collapsed=true elseif startsFolded(item) then item.canvasState.collapsed=false else item.canvasState.collapsed=nil end
end
function M.rowState(item,index,piece,row)
    local s=stateOf(item,index)
    local stamp=period(piece)
    if s and stamp and s.period~=stamp then s=nil end
    local own=s and type(s.rows)=="table" and s.rows[row]
    local states=M.symbolStates(piece.symbols)
    for _,v in ipairs(states) do if v==own then return own end end
    return piece.rows[row] and piece.rows[row].state or states[1]
end
-- Task `row` leaves the list: the ticks of the tasks after it move up with them.
function M.removeRow(item,index,piece,row)
    local s=stateOf(item,index)
    if not s or type(s.rows)~="table" then return end
    for n=row,#piece.rows do s.rows[n]=s.rows[n+1] end
end
-- next symbol of a checklist row (empty → check → cross → warn → empty)
function M.cycleRow(item,index,piece,row)
    local states=M.symbolStates(piece.symbols)
    local now=M.rowState(item,index,piece,row)
    local at=1
    for i,v in ipairs(states) do if v==now then at=i end end
    local s=stateOf(item,index,true)
    local stamp=period(piece)
    if s.period~=stamp then s.rows,s.period=nil,stamp end
    s.rows=type(s.rows)=="table" and s.rows or {}
    s.rows[row]=states[at%#states+1]
    return s.rows[row]
end
local function keyState(item,index,key,create)
    local s=stateOf(item,index,create)
    if not s then return nil end
    if type(s.keys)~="table" then
        if not create then return nil end
        s.keys={}
    end
    local k=tostring(key)
    if type(s.keys[k])~="table" then
        if not create then return nil end
        s.keys[k]={}
    end
    return s.keys[k]
end
function M.checked(item,index,key)
    local k=keyState(item,index,key)
    return k and k.check==true or false
end
function M.toggleCheck(item,index,key)
    local k=keyState(item,index,key,true)
    k.check=not k.check or nil
    return k.check==true
end
function M.toggleIndex(item,index,piece,key)
    local k=keyState(item,index,key)
    local n=k and int(k.toggle)
    local count=piece.toggle and #piece.toggle.states or 1
    return n and n>=1 and n<=count and n or 1
end
function M.nextToggle(item,index,piece,key)
    local count=piece.toggle and #piece.toggle.states or 1
    local k=keyState(item,index,key,true)
    k.toggle=M.toggleIndex(item,index,piece,key)%count+1
    return k.toggle
end

-- One item-price switch controls the whole surface. Multiple independent switch
-- tables retain their original per-table behavior, without an arbitrary winner.
function M.priceScope(canvas,item,scope)
    local price
    for i,piece in ipairs(canvas.items) do
        if piece.type=="table" and piece.toggle and piece.query.source=="loot" and piece.query.group=="item" then
            if price then return scope end
            local states=piece.toggle.states
            local s=stateOf(item,i)
            price={default=states[1],items={}}
            for key,entry in pairs(s and s.keys or {}) do
                local id=type(entry)=="table" and states[entry.toggle]
                if id and id~=price.default then price.items[key]=id end
            end
        end
    end
    if not price then return scope end
    local out={}
    for k,v in pairs(scope or {}) do out[k]=v end
    out.price=price
    out.priceKey=ns.WorkspaceQuery.serialize(price)
    out.priceRules=M.valuationIds()
    return out
end

-- Rows of a table piece: {key, value, toggle=n, checked=bool}. With a switch column each row is valued with
-- the valuation its switch shows (one query per valuation in use).
function M.tableRows(piece,item,index,range,scope,defs)
    local Q=ns.WorkspaceQuery
    local base=Q.run(piece.query,range,scope,piece.pivot)
    if piece.pivot and base.columns then
        local columns={{show="key",title=base.moreColumns and "… " or ""}}
        local units={}
        for i,k in ipairs(base.columns) do
            columns[i+1]={show="formula",key=k}
            units[i+1]=base.unit
        end
        columns[#columns+1]={show="value",total=true}
        return base.rows or {},base,units,columns
    end
    local rows={}
    if base.error then return rows,base end
    local byState={}
    local vals=M.valuationIds()
    for n,r in ipairs(base.rows or {}) do
        local row={key=r.key,value=r.value,n=r.n,variantRef=r.variantRef,label=r.label,open=r.open}
        if piece.toggle then
            row.toggle=M.toggleIndex(item,index,piece,r.key)
        end
        if piece.toggle and not (scope and scope.price and piece.query.group=="item") then
            local id=piece.toggle.states[row.toggle]
            if not byState[id] then
                local q=ns.WorkspaceSpec.copy(piece.query)
                q.valuation=ns.WorkspaceSpec.copy(vals[id] and vals[id].rule)
                q.limit=nil
                local res=Q.run(q,range,scope)
                local map={}
                for _,x in ipairs(res.rows or {}) do map[tostring(x.key)]=x.value end
                byState[id]=map
            end
            local v=byState[id][tostring(r.key)]
            if v~=nil then row.value=v end
        end
        row.checked=M.checked(item,index,r.key)
        rows[n]=row
    end
    local cache,units={},{}
    for n,col in ipairs(piece.columns) do
        local whole=type(col.bar)=="table" and Q.groupPlan(col.bar,defs,piece.query.group)
        if whole then
            local values=Q.groupValues(whole,rows,range,scope,cache)
            for i,row in ipairs(rows) do row.full=row.full or {}; row.full[n]=values[i] end
        end
        for at,o in ipairs(col.colors or {}) do
            local plan=type(o.to)=="table" and type(o.to.const)~="number" and Q.groupPlan(o.to,defs,piece.query.group)
            if plan then
                local values=Q.groupValues(plan,rows,range,scope,cache)
                for i,row in ipairs(rows) do row.limits=row.limits or {}; row.limits[n]=row.limits[n] or {}; row.limits[n][at]=values[i] end
            end
        end
        if col.show=="formula" then
            local plan=Q.groupPlan(col.formula,defs,piece.query.group)
            if plan then
                local values=Q.groupValues(plan,rows,range,scope,cache)
                units[n]=plan.unit
                for i,row in ipairs(rows) do
                    row.cells=row.cells or {}
                    row.cells[n]=values[i]
                end
            end
        elseif col.show=="count" or col.show=="share" then
            units[n]=col.show=="count" and "count" or "ratio"
            local total=0
            for _,row in ipairs(rows) do if type(row.value)=="number" then total=total+math.abs(row.value) end end
            for _,row in ipairs(rows) do
                row.cells=row.cells or {}
                if col.show=="count" then row.cells[n]=row.n
                elseif total>0 and type(row.value)=="number" then row.cells[n]=math.abs(row.value)/total end
            end
        end
    end
    -- R4-284: only rows whose number fits; a number that is not known does not fit
    for n,col in ipairs(piece.columns) do
        if col.keep then
            local rule,left={{op=col.keep.op,to=col.keep.to,color=true}},{}
            for _,row in ipairs(rows) do
                local value=col.show=="value" and row.value or col.show~="value" and row.cells and row.cells[n] or nil
                if type(col.keep.to)=="table" and type(col.keep.to.const)~="number" or M.colorOf(rule,value) then left[#left+1]=row end
            end
            rows=left
        end
    end
    return rows,base,units
end
-- the column a table is ordered by before anybody clicks a heading
function M.firstSort(columns)
    for n,col in ipairs(columns or {}) do if col.sort then return {n=n,desc=col.sort=="desc" or nil} end end
    return {}
end

-- R4-260 (owner 22.12.2026: "Wieso kann man bei einer Liste … nicht mit Klick auf die Spalten sortieren?"): what a word is
-- sorted by. Days, hours and the like keep the order of their keys, everything else goes by the name that is shown.
local TIMES={dayhour=true,day=true,hour=true,week=true,weekday=true,month=true,year=true,minute=true,t=true,start=true}
local FOLD={["ä"]="a",["ö"]="o",["ü"]="u",["Ä"]="a",["Ö"]="o",["Ü"]="u",["ß"]="ss",["é"]="e",["è"]="e",["á"]="a",["à"]="a"}
function M.sortWord(group,key,shown)
    if type(group)=="string" and TIMES[group:match("([%w_]+)$") or ""] or shown==nil then return key end
    -- without colours and pictures; numbers in front of a name count as numbers
    local s=tostring(shown):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|T.-|t",""):gsub("|A.-|a","")
    if type(key)=="number" and s:match("^%s*%-?%d") then return key end
    s=s:gsub("[\195][\128-\191]",FOLD):lower()
    return s
end
-- The next state after a click on a heading: numbers begin with the largest, words with A; the third click is the usual order.
function M.nextSort(column,descending,clicked,word)
    if column~=clicked then return clicked,not word end
    if (descending==true)==(not word) then return clicked,word and true or false end
    return nil,nil
end
function M.sortedRows(rows,column,index,descending,word)
    local sorted,order={},{}
    for i,row in ipairs(rows) do sorted[i],order[row]=row,i end
    local function cell(row)
        if column.show=="key" then return row.key end
        if column.show=="value" then return row.value end
        return row.cells and row.cells[index]
    end
    if word then
        local plain,known=cell,{}
        cell=function(row)
            local v=known[row]
            if v==nil then v=word(plain(row),row); known[row]=v==nil and false or v end
            return v~=false and v or nil
        end
    end
    table.sort(sorted,function(a,b)
        local av,bv=cell(a),cell(b)
        if av==bv then return order[a]<order[b] end
        if av==nil then return false elseif bv==nil then return true end
        if type(av)~=type(bv) or type(av)=="boolean" then av,bv=tostring(av),tostring(bv) end
        if descending then return av>bv end
        return av<bv
    end)
    return sorted
end

-- A formula chart combines queried values on a common time axis.
function M.chart(piece,defs,range,scope)
    local Q=ns.WorkspaceQuery
    if not piece.formula then return Q.run(piece.query,range,scope) end
    local plan=Q.groupPlan(piece.formula,defs,piece.query.group)
    if not plan then return {rows={}} end
    local cache,rows,keys={},{},{}
    for _,map in pairs(Q.groupValues(plan,nil,range,scope,cache,true)) do
        for key in pairs(map.values) do
            if not keys[key] then rows[#rows+1]={key=key}; keys[key]=true end
        end
    end
    table.sort(rows,function(a,b) return a.key<b.key end)
    local limit=math.min(piece.query.limit or M.MAX_POINTS,M.MAX_POINTS)
    local tail={}
    for i=math.max(1,#rows-limit+1),#rows do tail[#tail+1]=rows[i] end
    local values=Q.groupValues(plan,tail,range,scope,cache,true)
    local result={unit=plan.unit,rows={}}
    for i,row in ipairs(tail) do
        if values[i]~=nil then result.rows[#result.rows+1]={key=row.key,value=values[i]} end
    end
    return result
end

-- E27. Keep gaps, use the union of keys, and normalize separately with labelled extrema.
function M.chartSeries(piece,defs,range,scope)
    local Q=ns.WorkspaceQuery
    local source=ns.WorkspaceProvider.sources[piece.query.source]
    local title=source and source.label and source.label[ns.Locale and ns.Locale.lang and ns.Locale.lang()=="en" and 2 or 1]
    local series={{title=piece.title and piece.title~="" and piece.title or title or piece.query.source,
        color=piece.color,formula={query=piece.query}}}
    for _,s in ipairs(piece.series) do series[#series+1]=s end
    local keys,cache,rows,lines={},{},{},{}
    for i,s in ipairs(series) do
        local plan=Q.groupPlan(s.formula,defs,piece.query.group)
        if not plan then return {rows={},lines={}} end
        local maps=Q.groupValues(plan,nil,range,scope,cache)
        for _,map in pairs(maps) do
            for key in pairs(map.values) do
                if not keys[key] then rows[#rows+1]={key=key}; keys[key]=true end
            end
        end
        lines[i]={title=s.title,color=s.color,unit=plan.unit,plan=plan,cumulative=s.cumulative}
    end
    table.sort(rows,function(a,b)
        if type(a.key)=="number" and type(b.key)=="number" then return a.key<b.key end
        return tostring(a.key)<tostring(b.key)
    end)
    local limit=math.min(piece.query.limit or M.MAX_POINTS,M.MAX_POINTS)
    if #rows>limit then
        local tail={}
        for i=#rows-limit+1,#rows do tail[#tail+1]=rows[i] end
        rows=tail
    end
    for _,s in ipairs(lines) do
        s.values=Q.groupValues(s.plan,rows,range,scope,cache)
        if s.cumulative then
            local sum
            for i=1,#rows do
                if s.values[i]~=nil then sum=(sum or 0)+s.values[i] end
                s.values[i]=sum
            end
        end
        for _,value in pairs(s.values) do
            s.lo=math.min(s.lo or value,value)
            s.hi=math.max(s.hi or value,value)
        end
        s.plan=nil
    end
    return {rows=rows,lines=lines}
end

-- The free surface explained for an AI (part of WorkspaceSpec.describe).
-- R4-230: the compact AI text gets short lines for the longest pieces, so the raw schemas most questions need fit
-- too; the full reference keeps the short line and the details right below it.
M.SHORT={
    ['- {type:"chart"']='- {type:"chart", x,y,w,h, query grouped by a time, color, width 1-6, bars:true, title (max 40, "" = none), axis:false, formula (one series from queries with the same time key), "series":[{title,color,formula}] up to 5 more (cumulative:true sums; with bars side by side; title, color name the first)}; the mouse shows each value.',
    ['- {type:"table"']='- {type:"table", x,y,w,h, query (grouped, 50 rows unless limit, max 1000), columns:[{show: key/icon/value/count/share/check/formula/delete_interval/entry_done/delete_entry, formula, unit (formula/value), title, width per mille, format:"start", bar:true, full value or formula, sort:"desc"/"asc" (starting order), keep:{"op":"ge","to":5} (only such rows), colors (to: formula too), tip}], header (click sorts), top:N (rows after sorting), doneColor (ticked rows), sortable:false, heat:"#rrggbb" = numbers as coloured boxes (when do I play: group "dayhour", pivot "weekday"), tiles:1-12 = grid of item/spell icons with their first number, "select":NAME (row click chooses its key), "pivot":FIELD}. Formula columns inherit the row group; agg latest of a source without that field = one number for every row (kills to the level: XP missing / avg XP). delete_interval: intervals by id; entry_done/delete_entry: own_entries by id.',
}
function M.describe(full)
    local out={}
    for line in (M.describeFull().."\n"):gmatch("(.-)\n") do
        local short
        for head,text in pairs(M.SHORT) do if line:sub(1,#head)==head then short=text end end
        if short then
            out[#out+1]=short
            if full then out[#out+1]="  Details: "..line:sub(3) end
        else out[#out+1]=line end
    end
    return table.concat(out,"\n")
end
function M.describeFull()
    return [=[## Free surface ("view":"canvas", component/2)
Placed pieces, no top-level query or formula: "canvas":{"background":{...},"items":[...]} (max 48 items). x,y,w,h per mille of the element, colours "#rrggbb".
Base: canvas.background; role "background" = only the paper, every other shape "shape" (movable).
- background: {shape: rect/round/none, color, border, borderWidth 0-8, radius 0-48}
- {type:"shape", role: background/shape/decoration, shape: rect/round/circle, x,y,w,h, fill, stroke, width 1-12, radius 0-48}; shape "line": x,y,x2,y2, stroke, width; shape "path": points [[x,y],...] 2-64, closed, stroke, fill, width
- {type:"text", x,y,w,h, text, size 6-96, color, align LEFT/CENTER/RIGHT}
- {type:"value", x,y,w,h, formula, unit, size, color, align, barMax:positive number or formula; empty:"—", colors:[{"op":"lt","to":5,"color":"#ff6b5e"}] 1-8, first hit, "to" number, {"var":NAME} or formula; tip (tooltip; also text, live, stack)}
- {type:"stack", x,y,w,h, parts:[{title,color,formula}] 1-8 of one unit, legend:false, unit} = one divided bar.
- {type:"chart", x,y,w,h, query grouped by ]=]..M.TIME_GROUP_NAMES..[=[, color, width 1-6, bars:true (with series: columns side by side), title (own heading max 40 bytes, "" = none), axis:false (hides heading, value lines, first/last entry)}. Optional formula combines queries grouped by the same time key into one series, also for bars. It keeps newest query.limit keys, sums available parts, and includes covered zero-minute buckets. cumulative only inside series. "series":[{"title":"Kills","color":"#55bbff","formula":{"query":{"source":"kills"}}}] = up to 5 more formulas on the same time groups, each line scaled from its own min to max; newest 64 keys; cumulative:true sums from the left. Character balance = wallet, latest balance; the mouse shows each value.
- {type:"checklist", x,y,w,h, symbols: check/status, rows:[{text,state}] 1-1000, size, color, reset: daily/session}; status = empty/check/cross/warn.
- {type:"sheet", x,y,w,h, columns:[{title,width}], rows:[["cell",...]], header, size, color} = fixed texts to fill in (recorded data: table).
- {type:"table", x,y,w,h, query (grouped, 50 rows unless limit, max 1000), columns:[{show: key/icon/value/count/share/check/toggle/formula, formula, unit (formula/value), title, width (per mille of the table, all 1000, the rest is shared)}], toggle:{states:["vendor","auction","farm"],labels:["","AH"]}, header}. check = tick box per row. toggle (loot only, one table grouped by item) = switch per row for its valuation, drives all loot values of the canvas; states vendor, auction (vendor fallback), auction-only (unknown remains missing), farm, none (ignore). Formula column {"show":"formula","title":"Kills","formula":{"query":{"source":"kills"}}}: the table query gives row keys and order, each formula query inherits its group unless it sets an own matching one, with own where, range, measure; missing keys show a dash. Max 100 columns; long lists scroll, never shrink text for them. "pivot":"map" = measure by row group with a second field as columns (up to 10 values plus total; no toggle). Item names and icons show the game item tooltip on hover. "style" (see buttons) styles its buttons. With header, a click on a heading sorts ("sortable":false = not). "select":NAME = a row click chooses its key for the control "select" NAME (see controls). Formula column "format":"start" formats a Unix timestamp with a full date tooltip. Column "show":"delete_interval" only with source intervals grouped by id asks to remove a finished span of the current character; journal events stay. "tiles":1-12 shows the rows as that many pictures side by side (group item or spell), below each the first formula or value column in its colour, the other columns in the tooltip. Column "bar":true draws a bar behind the number (largest = full), "bar":100 is full at 100, "bar":FORMULA at a value of the row itself (its maximum); "colors" as for value ("to": number, word, {"var":NAME} or a formula of the row: green once the maximum is reached); "tip" explains the heading; "empty":"ready" stands in a formula cell without a value, "empty" of the table while it has no row. With own_entries grouped by id: "entry_done" (tick = done) and "delete_entry" (asks, then removes the entry).
- {type:"model", x,y,w,h, model as view "model"} = one 3D figure per surface. Its fig parts: component's "parts".
- {type:"live", x,y,w,h, show: target/class/level/taken/done/healing/dps/hps/time/attackers/spells/group/threat or a game value (see conditions; level = target), size, color, align} = now, display only. group = members with health and power, "lowest":true = least health first, colors = each by its health %; spells = my damage by ability; attackers = who hit me; threat = group on my target.
- {type:"map", x,y,w,h, mapLayers or mapViews, mapPlay, mapArea, mapTone, heatForm} as in view map.
- {type:"icon", x,y,w,h, symbol (names as parts.labels icon) or item or spell: number or {"var":NAME}, round:true}
- Form of a number: value with barMax or live percentage: look bar/column/ring/arc/cells, thick, track (colour behind), number:false, cells:N; stack look:"ring". Circle even:true = stays round; fit:true = a drawn picture keeps its form. "font" text/head/quest/fight and "outline":true on any text. Table lines:false; table/chart line = colour of the lines; column color, barColor, barWide (behind the row).
- "collapse" beside "items": true = an arrow folds the element to itself; {"keep":120} = to the band y+h<=120 (stays usable); {x,y,w,h,"edge":"right"} = to any window. "folded":true in it = starts folded. Piece "folded":{x,y,w,h} = its place while folded.
- "buttons":{STYLE} beside "items" = look of every button on the surface; a piece's "style" goes on top. STYLE: shape round/rect/pill/circle/none, fill, border, text (colours), borderWidth 0-6, radius 0-24, size 6-48, font as above, outline, icon ]=]..table.concat(ns.WorkspaceControls and ns.WorkspaceControls.ICONS or {},"/")..[=[ or SIGN, show text/icon/both (icon alone: label = tooltip), and states "active" (on, chosen tab, running), "hover", "pressed", "disabled": {fill,border,text,icon}.
Build ONE element: stopwatch, figure, fold arrow on one surface.]=]
end

-- Example close to the owner's sketch (a notepad on a clipboard).
-- R4-47 stage E: new building blocks added in the game start in the middle with simple contents;
-- text, tasks and data are then changed with "Edit contents".
function M.newPiece(kind,lang)
    local en=lang=="en"
    local box={x=300,y=380,w=400,h=240}
    local p
    if kind=="text" then p={type="text",text=en and "New text" or "Neuer Text",size=14,align="LEFT"}
    elseif kind=="checklist" then p={type="checklist",symbols="status",rows={{text=en and "Task 1" or "Aufgabe 1"},{text=en and "Task 2" or "Aufgabe 2"}}}
    elseif ns.WorkspaceControls and kind:match("^control_") then
        local control=kind:match("^control_(.+)$")
        p={type="control",control=control,var=control.."1",size=14}
        if control=="switch" then p.label=en and "Show details" or "Details zeigen"; p.value=false
        elseif control=="cycle" then p.label=en and "Price" or "Preis"; p.options={{label=en and "Vendor" or "Händler",value="vendor"},{label=en and "Auction" or "Auktion",value="auction"}}
        elseif control=="period" then
            p.control,p.display,p.label="cycle","tabs",en and "Period" or "Zeitraum"
            p.options={{label=en and "Session" or "Sitzung",value="session"},{label=en and "Today" or "Heute",value="today"},
                {label=en and "Week" or "Woche",value="week"},{label=en and "All" or "Alles",value="all"}}
        elseif control=="number" then p.label=en and "Minutes" or "Minuten"; p.value,p.min,p.max,p.step=10,1,1440,5
        elseif control=="text" then p.label=en and "Note" or "Notiz"
        elseif control=="now" then p.label=en and "New round" or "Neue Runde"
        elseif control=="stopwatch" then p.label=en and "Run" or "Lauf"; p.category=en and "Run" or "Lauf"
        elseif control=="time" then p.label=en and "Time" or "Zeit"; p.range={last="today"}
        elseif control=="slot" then
            p.control,p.display,p.unit,p.label="select","slot","item",en and "Drag an item here" or "Gegenstand hierher ziehen"
            p.x,p.y,p.w,p.h=400,400,200,200
            return p
        elseif control=="select" then p.label=en and "Chosen" or "Auswahl"
        elseif control=="list" then
            p.control,p.label="select",en and "Zone" or "Gebiet"
            p.query={source="zones",range={last="all"},group="zone",measure={agg="count"},sort="value",limit=200}
        elseif control=="button" then p.label=en and "Switch details" or "Details umschalten"; p.actions={{toggle="switch1"}}
        else return nil end
        p.x,p.y,p.w,p.h=300,450,400,90
        return p
    elseif kind=="model" then p={type="model",model={who="latest"}}
    elseif kind=="map" then p={type="map",mapViews=ns.WorkspaceMapViews.all(),mapPlay=true,mapArea="world"}; box={x=50,y=250,w=900,h=500}
    elseif kind=="icon" then p={type="icon",symbol="star"}; box={x=420,y=420,w=160,h=160}
    elseif kind=="live" then p={type="live",show="attackers",size=12,align="LEFT"}; box={x=50,y=380,w=900,h=300}
    elseif kind=="stack" then
        p={type="stack",size=12,parts={
            {title=en and "Fighting" or "Kampf",color="#ff6b5e",formula={query={source="span_time",span={of={{source="combat_intervals"}}}}}},
            {title=en and "Other active time" or "Übrige aktive Zeit",color="#338ced",formula={query={source="span_time",span={of={{source="activity"}},minus={{source="combat_intervals"}}}}}}}}
        box={x=50,y=380,w=900,h=240}
    elseif kind=="value" then p={type="value",formula={query={source="kills"}},size=24,align="CENTER"}
    elseif kind=="chart" then p={type="chart",query={source="kills",group="minute",sort="key",limit=30}}
    elseif kind=="sheet" then p={type="sheet",header=true,columns={{title=en and "What" or "Was"},{title=en and "How many" or "Wie viel",width=300}},rows={{"",""},{"",""},{"",""}}}
    elseif kind=="table" then p={type="table",header=true,query={source="loot",group="item",measure={agg="sum",field="value"},sort="value",limit=5},
        columns={{show="key",title=en and "Item" or "Gegenstand"},{show="value",title=en and "Value" or "Wert",width=300}}}
    else return nil end
    for k,v in pairs(box) do p[k]=v end
    return p
end
M.NEW_KINDS={"text","checklist","value","live","stack","chart","table","icon","map","model","sheet"}
M.NEW_CONTROLS={"control_switch","control_cycle","control_number","control_text","control_now","control_stopwatch","control_button","control_select","control_list","control_slot","control_time","control_period"}
M.NEW_SHAPES={"rect","round","circle","triangle","hexagon","star","line"}
-- A drawn or ready-made outline (0..1 of the surface, flat list) as a filled piece of its own.
function M.outlineShape(points,x,y,w,h)
    local list={}
    for i=1,#points,2 do
        list[#list+1]={math.max(0,math.min(1000,math.floor(x+points[i]*w+0.5))),math.max(0,math.min(1000,math.floor(y+points[i+1]*h+0.5)))}
    end
    return {type="shape",role="shape",shape="path",points=list,closed=true,fill="#338ced"}
end
function M.newShape(kind)
    if kind=="line" then
        return {type="shape",role="shape",shape=kind,x=300,y=500,x2=700,y2=500,stroke="#338ced",width=3}
    end
    if kind=="triangle" or kind=="hexagon" or kind=="star" then
        return M.outlineShape(ns.WorkspaceParts.POLYGONS[kind],300,350,400,300)
    end
    if kind=="rect" or kind=="round" or kind=="circle" then
        return {type="shape",role="shape",shape=kind,x=300,y=380,w=400,h=240,fill="#338ced"}
    end
end

function M.example(lang)
    local en=lang=="en"
    return {
    background={shape="round",color="#6b4f2a",radius=24},
    items={
        {type="shape",role="background",shape="rect",x=80,y=70,w=840,h=880,fill="#ffffff",stroke="#000000",width=2},
        {type="shape",role="background",shape="path",points={{700,10},{700,150},{740,180},{780,150},{780,40},{750,20},{720,40},{720,130}},stroke="#222222",width=3},
        {type="checklist",x=120,y=100,w=760,h=210,symbols="status",rows={{text=en and "Gather herbs" or "Kräuter sammeln",state="check"},{text=en and "Sell ore" or "Erz verkaufen",state="cross"},{text=en and "Turn in quest" or "Quest abgeben",state="warn"}},color="#111111"},
        {type="table",x=120,y=340,w=760,h=300,query={source="loot",group="item",measure={agg="sum",field="value"},sort="value",limit=3},
            columns={{show="key",title=en and "Item" or "Gegenstand"},{show="value",title=en and "Value" or "Wert"},{show="toggle",title=en and "Price" or "Preis"}},
            toggle={states={"vendor","auction"},labels={"","AH"}},color="#111111"},
        {type="value",x=120,y=700,w=240,h=150,formula={op="per_hour",args={{query={source="kills"}}}},size=28,color="#111111"},
        {type="value",x=400,y=700,w=160,h=150,formula={query={source="kills"}},size=28,color="#111111"},
        {type="chart",x=600,y=690,w=280,h=180,query={source="money",group="minute",measure={agg="sum",field="amount"},sort="key",limit=30},color="#333333"},
    },
    }
end
