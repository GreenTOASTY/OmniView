local _,ns=...
-- layout of a workspace: pages, magnetic grid, free canvas and annotations.
-- Pure data and arithmetic; the UI (UI/WorkspacePages.lua) only draws what this module computes.
--
-- Grid: 24 columns, rows of ROW pixels; an item's grid place is item.pos={x,y,w,h} in cells.
-- M4e (owner 11.12.2026: finer grid, tiny sizes allowed): the grid was 12 columns x 46 px rows until
-- enhanced.52. Stored places of older workspaces are doubled once (ws.grid=2), workspace/1 texts are
-- doubled on import; exports are workspace/2.
-- Canvas: item.free={x,y,w,h} in pixels from the top left of the page. Each mode keeps its own
-- place, so switching never loses one. Conversion rule (Abnahme 3): the first time an item is shown
-- in the other mode, its place is derived once - grid -> canvas exactly (the drawn rectangle at the
-- current cell width), canvas -> grid by rounding to the nearest cell and then pushing overlapped
-- items down. Afterwards only the player's own drag or resize changes a place; window size, view
-- and edit mode never do.
-- Annotations (text, arrow, icon) have no data source. They lie above the components, always in
-- free pixel coordinates, take no part in collision and are kept per page.
local L={COLS=24,ROW=20,GAP=4,GRID=2,MAX_PAGES=8,MAX_NOTES=32,MAX_NOTE_TEXT=400,FORMAT="workspace/2",FORMATS={["workspace/1"]=2,["workspace/2"]=1}}
ns.WorkspaceLayout=L

L.SIZE={timer={8,7},metric={6,4},list={12,8},bar={12,8},line={12,8},table={12,10},timeline={12,6},map={12,12}}
-- every block may be as small as one cell, even if unreadable (owner, 11.12.2026)
L.MIN={timer={1,1},metric={1,1},list={1,1},bar={1,1},line={1,1},table={1,1},timeline={1,1},map={1,1}}
L.MAX={timer={24,120},metric={24,120},list={24,120},bar={24,120},line={24,120},table={24,120},timeline={24,120},map={24,120}}
L.MAX_Y=400
L.MAX_PX=4000
L.ICONS={"star","circle","diamond","triangle","moon","square","cross","skull","coin","quest","flag","info"}
-- R4-255 (owner 22.12.2026: "kills und loots und so weiter sollten verschiedene symbole bekommen können … gekreuzte schwerter,
-- rotes X, goldmünze, ausrufezeichen, blumenicon"): drawn signs in colour (Media/Signs.tga, tools/make_signs.py), in this
-- order on the sheet. They stand wherever a symbol can be chosen: maps, surfaces, buttons, annotations, rules.
L.SIGNS={"swords","sword","bow","shield","xmark","check","exclaim","target","goldcoin","coins","bag","chest","gem","flower","leaf","ore",
    "pick","fish","hook","paw","grave","flame","drop","bolt","heart","person","group","steps","house","scroll","pin","crown"}
L.SIGN={}
for i,id in ipairs(L.SIGNS) do L.SIGN[id]=i; L.ICONS[#L.ICONS+1]=id end
-- topics of the menus, every symbol stands in one of them
L.ICON_TOPICS={{"FIGHT",{"swords","sword","bow","shield","target","skull","grave","drop","flame","bolt","heart"}},
    {"LOOT",{"goldcoin","coins","bag","chest","gem","crown","coin"}},
    {"GATHER",{"flower","leaf","ore","pick","fish","hook","paw"}},
    {"PLACES",{"person","group","steps","house","pin","flag","scroll"}},
    {"MARKS",{"xmark","check","exclaim","quest","info","star","circle","diamond","triangle","moon","square","cross"}}}
local ICON={}
for i,id in ipairs(L.ICONS) do ICON[id]=i end
function L.isIcon(id) return ICON[id]~=nil end
L.ALIGN_H={LEFT=true,CENTER=true,RIGHT=true}
L.ALIGN_V={TOP=true,MIDDLE=true,BOTTOM=true}

local function int(v) return type(v)=="number" and v==v and math.floor(v+0.5) or nil end
local function clamp(v,lo,hi) if v<lo then return lo elseif v>hi then return hi end return v end

function L.kindOf(def)
    if not def or def.view=="metric" then return "metric" end
    if def.view=="line" or def.view=="table" or def.view=="timeline" or def.view=="map" or def.view=="timer" or def.view=="model" then return def.view end
    return def.view=="bar" and "bar" or "list"
end

-- R4-239: cells a new block takes: its own wish (component/2 "size"), else what suits its kind
function L.sizeOf(def)
    local own=type(def)=="table" and def.size
    if type(own)=="table" and int(own.w) and int(own.h) then return {clamp(int(own.w),1,L.COLS),clamp(int(own.h),1,120)} end
    return L.SIZE[L.kindOf(def)] or L.SIZE.metric
end

-- Pages ------------------------------------------------------------------------------------------
-- ws.pages[p] = {name=?, layout="grid"|"canvas", notes={...}, items={...} (p>1)}; the items of the
-- first page stay in ws.items so older versions keep reading them.
-- Doubles every grid place once: old 12-column places become the same rectangle on the 24 grid.
local function double(items)
    for _,it in ipairs(items or {}) do
        local p=it.pos
        if type(p)=="table" then
            for _,k in ipairs({"x","y","w","h"}) do if type(p[k])=="number" then p[k]=p[k]*2 end end
        end
    end
end
L.double=double
function L.pages(ws)
    if type(ws.pages)~="table" or #ws.pages==0 then ws.pages={{layout="grid"}} end
    if ws.grid~=L.GRID then
        double(ws.items)
        for p=2,#ws.pages do if type(ws.pages[p])=="table" then double(ws.pages[p].items) end end
        ws.grid=L.GRID
    end
    for _,p in ipairs(ws.pages) do
        if p.layout~="canvas" then p.layout="grid" end
        if type(p.notes)~="table" then p.notes={} end
    end
    local n=int(ws.page)
    ws.page=(n and n>=1 and n<=#ws.pages) and n or 1
    return ws.pages
end
function L.page(ws) return L.pages(ws)[ws.page] end
function L.itemsOf(ws,index)
    local pages=L.pages(ws)
    if index==1 then return nil end -- page 1: ws.items (WorkspaceSpec.items)
    local p=pages[index]
    if type(p.items)~="table" then p.items={} end
    return p.items
end
function L.addPage(ws,name)
    local pages=L.pages(ws)
    if #pages>=L.MAX_PAGES then return nil end
    pages[#pages+1]={name=ns.WorkspaceSpec.plain(name,24),layout=L.page(ws).layout,notes={},items={}}
    ws.page=#pages
    return #pages
end
function L.renamePage(ws,index,name)
    local p=L.pages(ws)[index]
    if not p then return false end
    p.name=name and ns.WorkspaceSpec.plain(name,24) or nil
    return true
end
function L.removePage(ws,index)
    local pages=L.pages(ws)
    if #pages<=1 or not pages[index] then return false end
    if index==1 then
        -- the second page moves into the first slot, its items into ws.items
        ws.items=L.itemsOf(ws,2)
        pages[2].items=nil
    end
    table.remove(pages,index)
    if ws.page>#pages then ws.page=#pages elseif ws.page>index then ws.page=ws.page-1 end
    return true
end
function L.selectPage(ws,index)
    if not L.pages(ws)[index] then return false end
    ws.page=index
    return true
end

-- Grid ---------------------------------------------------------------------------------------------
local function overlaps(a,b) return a.x<b.x+b.w and b.x<a.x+a.w and a.y<b.y+b.h and b.y<a.y+a.h end
L.overlaps=overlaps

local function sizeFor(kind,w,h)
    local mn,mx=L.MIN[kind] or L.MIN.metric,L.MAX[kind] or L.MAX.metric
    return clamp(int(w) or mn[1],mn[1],mx[1]),clamp(int(h) or mn[2],mn[2],mx[2])
end

-- A first free place for a w x h block, row by row (left to right).
function L.free(items,w,h,skip)
    for y=0,L.MAX_Y do
        for x=0,L.COLS-w do
            local box,ok={x=x,y=y,w=w,h=h},true
            for i,it in ipairs(items) do
                if i~=skip and it.pos and overlaps(box,it.pos) then ok=false; break end
            end
            if ok then return x,y end
        end
    end
    return 0,L.MAX_Y
end

-- Every item gets a valid grid place; items without one are placed in the first free spot. Valid
-- places stay exactly where they are (no re-layout).
function L.ensure(items,kindOf)
    for i,it in ipairs(items) do
        local kind=kindOf(it)
        local p=it.pos
        if type(p)=="table" and int(p.x) and int(p.y) then
            local w,h=sizeFor(kind,p.w,p.h)
            w=math.min(w,L.COLS)
            it.pos={x=clamp(int(p.x),0,L.COLS-w),y=clamp(int(p.y),0,L.MAX_Y),w=w,h=h}
        else
            it.pos=nil
        end
    end
    for i,it in ipairs(items) do
        if not it.pos then
            local s=ns.WorkspaceSpec and it.ref~=nil and L.sizeOf(ns.WorkspaceSpec.get(it.ref)) or L.SIZE[kindOf(it)] or L.SIZE.metric
            local x,y=L.free(items,s[1],s[2],i)
            it.pos={x=x,y=y,w=s[1],h=s[2]}
        end
    end
    return items
end

-- Pushes items that overlap the fixed one (or each other) downwards until nothing overlaps.
-- The item the player moved keeps its place; others keep their column.
function L.resolve(items,fixed)
    local order={}
    for i,it in ipairs(items) do if it.pos then order[#order+1]=i end end
    for _=1,#order*#order+1 do
        local moved=false
        table.sort(order,function(a,b)
            if a==fixed then return b~=fixed end
            if b==fixed then return false end
            local pa,pb=items[a].pos,items[b].pos
            if pa.y~=pb.y then return pa.y<pb.y end
            return a<b
        end)
        for n=1,#order do
            local a=items[order[n]].pos
            for m=n+1,#order do
                local b=items[order[m]].pos
                if overlaps(a,b) then b.y=a.y+a.h; moved=true end
            end
        end
        if not moved then return items end
    end
    return items
end

function L.move(items,index,x,y)
    local it=items[index]
    if not (it and it.pos) then return false end
    local p=it.pos
    p.x=clamp(int(x) or p.x,0,L.COLS-p.w)
    p.y=clamp(int(y) or p.y,0,L.MAX_Y)
    L.resolve(items,index)
    return true
end

function L.resize(items,index,w,h,kind)
    local it=items[index]
    if not (it and it.pos) then return false end
    local p=it.pos
    p.w,p.h=sizeFor(kind,w,h)
    p.w=math.min(p.w,L.COLS-p.x)
    L.resolve(items,index)
    return true
end

-- Pixel rectangle of a grid place at a given cell width (cell = column width without gap).
function L.cell(width) return math.max(8,((width or 740)-(L.COLS-1)*L.GAP)/L.COLS) end
function L.rect(pos,cellW)
    return pos.x*(cellW+L.GAP),pos.y*(L.ROW+L.GAP),pos.w*cellW+(pos.w-1)*L.GAP,pos.h*L.ROW+(pos.h-1)*L.GAP
end
-- Nearest cell for a pixel position (top left corner).
function L.snap(px,py,cellW)
    return int(px/(cellW+L.GAP)) or 0,int(py/(L.ROW+L.GAP)) or 0
end
function L.bottom(items,mode,cellW)
    local max=0
    for _,it in ipairs(items) do
        if mode=="canvas" and it.free then max=math.max(max,it.free.y+it.free.h)
        elseif it.pos then local _,y,_,h=L.rect(it.pos,cellW); max=math.max(max,y+h) end
    end
    return max
end

-- Canvas -------------------------------------------------------------------------------------------
local function freeRect(f)
    if type(f)~="table" then return nil end
    local x,y,w,h=int(f.x),int(f.y),int(f.w),int(f.h)
    if not (x and y and w and h) then return nil end
    local z=int(f.z)
    return {x=clamp(x,0,L.MAX_PX),y=clamp(y,0,L.MAX_PX),w=clamp(w,8,L.MAX_PX),h=clamp(h,8,L.MAX_PX),
        z=z and clamp(z,1,L.MAX_Z) or nil}
end
L.freeRect=freeRect

-- QA-079: grid of a heatmap card, cells per side (nil: the component decides)
function L.mapCells(v) v=int(v); return v and clamp(v,5,60) or nil end
-- R4-23: shown part of a map card (fit mode, map id, zoom, top left corner 0..1 of the map)
function L.mapView(v)
    if type(v)~="table" then return nil end
    local function frac(n) n=tonumber(n); return n and n==n and clamp(n,0,1) or nil end
    local map=int(v.map)
    local out={fit=v.fit=="whole" and "whole" or nil,map=map and map>0 and map<2^31 and map or nil,
        z=tonumber(v.z) and tonumber(v.z)==tonumber(v.z) and clamp(tonumber(v.z),map==947 and 0.1 or 1,map==947 and 2000 or 40) or nil,x=frac(v.x),y=frac(v.y)}
    if type(v.zones)=="table" then
        local zones={}
        for i=1,math.min(#v.zones,40) do local id=int(v.zones[i]); if id and id>0 and id<2^31 then zones[#zones+1]=id end end
        out.zones=#zones>0 and zones or nil
    end
    -- R4-25: freehand cut of one map (outline in map coordinates)
    out.cut=out.map and ns.WorkspaceFreeform and ns.WorkspaceFreeform.valid(v.cut) or nil
    if not (out.fit or out.map) then return nil end
    return out
end

-- R4-19 (owner 13.12.2026): stacking order of overlapping blocks in the canvas and on the HUD.
-- Higher z lies in front; without z (or with equal z) the list order decides, later in front.
-- A move rewrites z as 1..n for the peers, so the order stays stable and small.
L.MAX_Z=99
L.LAYER_MOVES={"front","up","down","back"}
function L.stackOrder(list,zOf,peer)
    local order={}
    for i,v in ipairs(list) do
        if not peer or peer(v) then order[#order+1]={i=i,z=tonumber(zOf(v)) or 0} end
    end
    table.sort(order,function(a,b) if a.z~=b.z then return a.z<b.z end return a.i<b.i end)
    local out={}
    for n,o in ipairs(order) do out[n]=o.i end
    return out
end
function L.restack(list,zOf,setZ,target,how,peer)
    local order=L.stackOrder(list,zOf,peer)
    local at
    for n,i in ipairs(order) do if i==target then at=n end end
    if not at then return false end
    local to
    if how=="up" then to=math.min(#order,at+1)
    elseif how=="down" then to=math.max(1,at-1)
    elseif how=="front" then to=#order
    elseif how=="back" then to=1
    else return false end
    table.remove(order,at)
    table.insert(order,to,target)
    for n,i in ipairs(order) do setZ(list[i],math.min(n,L.MAX_Z)) end
    return to~=at
end
-- Canvas: z lives in item.free, so it travels with the free place (grid mode has no overlap).
function L.canvasOrder(items)
    return L.stackOrder(items,function(it) return type(it.free)=="table" and it.free.z end)
end
function L.moveCanvasLayer(items,index,how)
    for _,it in ipairs(items) do it.free=freeRect(it.free) end
    if not (items[index] and items[index].free) then return false end
    return L.restack(items,function(it) return it.free and it.free.z end,
        function(it,z) if it.free then it.free.z=z end end,index,how,function(it) return it.free~=nil end)
end

-- Items shown in the canvas get a free place derived once from their grid place.
function L.toCanvas(items,kindOf,cellW)
    L.ensure(items,kindOf)
    for _,it in ipairs(items) do
        it.free=freeRect(it.free)
        if not it.free then
            local x,y,w,h=L.rect(it.pos,cellW)
            it.free={x=int(x),y=int(y),w=int(w),h=int(h)}
        end
    end
    return items
end
-- Items without a grid place get one from their free place: rounded, then overlaps pushed down.
function L.toGrid(items,kindOf,cellW)
    local derived={}
    for i,it in ipairs(items) do
        if not (type(it.pos)=="table" and int(it.pos.x)) and freeRect(it.free) then
            local f=freeRect(it.free)
            local x,y=L.snap(f.x,f.y,cellW)
            local w=int((f.w+L.GAP)/(cellW+L.GAP)) or 1
            local h=int((f.h+L.GAP)/(L.ROW+L.GAP)) or 1
            it.pos={x=x,y=y,w=w,h=h}
            derived[#derived+1]=i
        end
    end
    L.ensure(items,kindOf)
    if #derived>0 then L.resolve(items,nil) end
    return items
end
function L.setLayout(ws,mode,kindOf,cellW,items)
    local page=L.page(ws)
    if mode~="grid" and mode~="canvas" then return false end
    if mode=="canvas" then L.toCanvas(items,kindOf,cellW) else L.toGrid(items,kindOf,cellW) end
    page.layout=mode
    return true
end
function L.moveFree(items,index,x,y)
    local it=items[index]
    local f=it and freeRect(it.free)
    if not f then return false end
    f.x,f.y=clamp(int(x) or f.x,0,L.MAX_PX),clamp(int(y) or f.y,0,L.MAX_PX)
    it.free=f
    return true
end
function L.resizeFree(items,index,w,h)
    local it=items[index]
    local f=it and freeRect(it.free)
    if not f then return false end
    f.w,f.h=clamp(int(w) or f.w,8,L.MAX_PX),clamp(int(h) or f.h,8,L.MAX_PX)
    it.free=f
    return true
end

-- Annotations ----------------------------------------------------------------------------------------
-- text:  {kind="text", x,y,w,h, text, size 8-48, color "#rrggbb", bg "#rrggbb"|nil, alignH, alignV, rot}
-- arrow: {kind="arrow", x,y (tail), x2,y2 (tip), color, size (thickness 1-12)}
-- icon:  {kind="icon", x,y,w (square), icon=one of L.ICONS, color, rot}
local function hex(v)
    if type(v)~="string" then return nil end
    v=v:lower()
    return v:find("^#%x%x%x%x%x%x$") and v or nil
end
L.hex=hex
local function noteText(v)
    if type(v)~="string" then return nil end
    v=v:gsub("\r\n","\n"):gsub("^%s+",""):gsub("%s+$","")
    -- multi-line text is allowed; no escape codes and no other control characters
    if v=="" or #v>L.MAX_NOTE_TEXT or v:find("|",1,true) or v:gsub("\n",""):find("[\1-\31]") then return nil end
    return v
end
L.noteText=noteText
local function rot(v)
    v=int(v) or 0
    return v%360
end
local function px(v) local n=int(v); return n and clamp(n,0,L.MAX_PX) or nil end

-- Clean copy of an annotation, or nil and a reason.
function L.validNote(n)
    if type(n)~="table" then return nil,"not-object" end
    local x,y=px(n.x),px(n.y)
    if not (x and y) then return nil,"position" end
    local color=hex(n.color) or "#ffffff"
    if n.kind=="text" then
        local text=noteText(n.text)
        if not text then return nil,"text" end
        local w,h=px(n.w) or 200,px(n.h) or 40
        return {kind="text",x=x,y=y,w=clamp(w,20,L.MAX_PX),h=clamp(h,12,L.MAX_PX),text=text,
            size=clamp(int(n.size) or 14,8,48),color=color,bg=hex(n.bg),
            alignH=L.ALIGN_H[n.alignH] and n.alignH or "LEFT",alignV=L.ALIGN_V[n.alignV] and n.alignV or "TOP",rot=rot(n.rot)}
    elseif n.kind=="arrow" then
        local x2,y2=px(n.x2),px(n.y2)
        if not (x2 and y2) then return nil,"position" end
        if x2==x and y2==y then return nil,"length" end
        return {kind="arrow",x=x,y=y,x2=x2,y2=y2,color=color,size=clamp(int(n.size) or 3,1,12)}
    elseif n.kind=="icon" then
        if not ICON[n.icon] then return nil,"icon" end
        return {kind="icon",x=x,y=y,w=clamp(px(n.w) or 32,12,256),icon=n.icon,color=color,rot=rot(n.rot)}
    end
    return nil,"kind"
end
function L.addNote(ws,n)
    local notes=L.page(ws).notes
    if #notes>=L.MAX_NOTES then return nil,"full" end
    local clean,why=L.validNote(n)
    if not clean then return nil,why end
    notes[#notes+1]=clean
    return #notes
end
function L.setNote(ws,index,changes)
    local notes=L.page(ws).notes
    local old=notes[index]
    if not old then return nil,"missing" end
    local merged={}
    for k,v in pairs(old) do merged[k]=v end
    for k,v in pairs(changes) do merged[k]=v end
    if changes.bg==false then merged.bg=nil end
    local clean,why=L.validNote(merged)
    if not clean then return nil,why end
    notes[index]=clean
    return true
end
function L.removeNote(ws,index)
    local notes=L.page(ws).notes
    if not notes[index] then return false end
    table.remove(notes,index)
    return true
end
-- Moves an annotation by a pixel delta; an arrow moves both ends, so the tip keeps its offset.
function L.shiftNote(ws,index,dx,dy)
    local n=L.page(ws).notes[index]
    if not n then return false end
    dx,dy=int(dx) or 0,int(dy) or 0
    if n.kind=="arrow" then
        dx=clamp(dx,-math.min(n.x,n.x2),L.MAX_PX-math.max(n.x,n.x2))
        dy=clamp(dy,-math.min(n.y,n.y2),L.MAX_PX-math.max(n.y,n.y2))
        n.x2,n.y2=n.x2+dx,n.y2+dy
    end
    n.x,n.y=clamp(n.x+dx,0,L.MAX_PX),clamp(n.y+dy,0,L.MAX_PX)
    return true
end
-- Geometry of an arrow: length and angle in radians (0 = to the right, counter-clockwise positive,
-- screen y grows downwards).
function L.arrowGeometry(n)
    local dx,dy=n.x2-n.x,n.y2-n.y
    return math.sqrt(dx*dx+dy*dy),math.atan2 and math.atan2(-dy,dx) or math.atan(-dy,dx)
end

-- Workspace export and import (workspace/1) ---------------------------------------------------------
-- Definitions only: pages, layout modes, places, instance settings, annotations and the player's own
-- components the workspace uses. Never recorded data.
-- Overrides belong to one card. They never mutate the shared library.
L.MAP_TONES={original=true,soft=true,dark=true,grey=true,night=true,paper=true}
function L.paint(value)
    if type(value)~="table" then return nil end
    local out={}
    for k,v in pairs(value) do
        if k=="colors" or k=="heat" then
            if type(v)~="table" or #v<(k=="heat" and 2 or 1) or #v>(k=="heat" and 6 or 12) then return nil end
            out[k]={}
            for i=1,#v do
                if not hex(v[i]) then return nil end
                out[k][i]=hex(v[i])
            end
        elseif (k=="grid" or k=="accent" or k=="text" or k=="background" or k=="border") and hex(v) then out[k]=hex(v)
        elseif (k=="durationClock" or k=="shortNumbers") and type(v)=="boolean" then out[k]=v
        elseif k=="numbers" and ns.WorkspaceChange.NUMBERS[v] then out[k]=v
        elseif k=="heatForm" and ns.WorkspaceHeat.FORMS[v] or k=="mapTone" and L.MAP_TONES[v] then out[k]=v
        else return nil end
    end
    return out
end
local ITEM_KEYS={sortBy=true,mapShow=true,paint=true,ref=true,title=true,range=true,scope=true,pos=true,free=true,parts=true,shape=true,turn=true,contour=true,where=true,hideHistoryNotice=true,mapView=true,mapCells=true,mapOff=true}
function L.export(ws,name)
    local Spec=ns.WorkspaceSpec
    L.pages(ws)
    local out={omniview=L.FORMAT,name=Spec.plain(name,24) or "Workspace",range=L.workspaceRange(ws.range),scope=ws.scope,pages={},components={}}
    local seen={}
    local savedPage=ws.page
    for p,page in ipairs(L.pages(ws)) do
        ws.page=p
        local items={}
        for _,it in ipairs(Spec.items(ws)) do
            local copy={}
            for k in pairs(ITEM_KEYS) do copy[k]=Spec.copy(it[k]) end
            items[#items+1]=copy
            local def=Spec.get(it.ref)
            if def and not def.builtin and not seen[it.ref] then
                seen[it.ref]=true
                out.components[#out.components+1]=Spec.export(def)
            end
        end
        local notes={}
        for _,n in ipairs(page.notes) do notes[#notes+1]=Spec.copy(n) end
        out.pages[p]={name=page.name,layout=page.layout,items=items,notes=notes}
    end
    ws.page=savedPage
    if #out.components==0 then out.components=nil end
    return out
end

local RANGES={session=true,today=true,week=true,all=true}
function L.workspaceRange(value)
    if type(value)=="string" then return RANGES[value] and value or nil end
    if type(value)~="table" or type(value.from)~="number" or type(value.to)~="number" then return nil end
    for key in pairs(value) do if key~="from" and key~="to" then return nil end end
    if value.from<0 or value.to>=4102444800 or value.from>value.to or value.from%1~=0 or value.to%1~=0 then return nil end
    return {from=value.from,to=value.to}
end
-- Checks a workspace/1 table. Returns a clean workspace (without id) plus the components to store,
-- or nil and a list of {code, detail}.
function L.validate(t)
    local Spec=ns.WorkspaceSpec
    local errors={}
    local function err(code,detail) errors[#errors+1]={code=code,detail=detail} end
    local factor=type(t)=="table" and L.FORMATS[t.omniview]
    if not factor then return nil,{{code="format",detail=tostring(type(t)=="table" and t.omniview)}} end
    for k in pairs(t) do
        if k~="omniview" and k~="name" and k~="range" and k~="scope" and k~="pages" and k~="components" then err("unknown-key",tostring(k)) end
    end
    local components,known,knownDefs={},{},{}
    if t.components~=nil then
        if type(t.components)~="table" or #t.components>Spec.MAX_PACKAGE then err("components")
        else
            for i,def in ipairs(t.components) do
                local clean,errs=Spec.validate(def)
                if clean and known[clean.id] then
                    errors[#errors+1]={code="duplicate-id",detail=clean.id,index=i}
                elseif clean then
                    components[#components+1]=clean
                    known[clean.id],knownDefs[clean.id]=true,clean
                else
                    for _,problem in ipairs(errs) do
                        problem.index=i
                        errors[#errors+1]=problem
                    end
                end
            end
        end
    end
    local range=L.workspaceRange(t.range)
    if type(t.range)=="table" and not range then err("range","workspace") end
    local ws={name=Spec.plain(t.name,24),range=range or "session",
        scope=(t.scope=="all" or t.scope=="character") and t.scope or "all",pages={},page=1}
    if type(t.pages)~="table" or #t.pages<1 or #t.pages>L.MAX_PAGES then err("pages")
    else
        for p,page in ipairs(t.pages) do
            if type(page)~="table" then err("page",tostring(p)) else
                local items={}
                if type(page.items)~="table" or #page.items>Spec.MAX_ITEMS then err("items",tostring(p)) else
                    for i,it in ipairs(page.items) do
                        if type(it)~="table" or type(it.ref)~="string" or not (known[it.ref] or (Spec.get(it.ref) and Spec.get(it.ref).builtin)) then
                            err("ref",tostring(p).."/"..tostring(i))
                        else
                            for k in pairs(it) do if not ITEM_KEYS[k] then err("unknown-key",tostring(k)) end end
                            local clean={ref=it.ref,title=it.title~=nil and Spec.plain(it.title,Spec.MAX_TITLE) or nil,
                                range=Spec.ITEM_RANGES[it.range] and it.range or Spec.customRange(it.range) or nil,
                                scope=(it.scope=="all" or it.scope=="character") and it.scope or nil}
                            if type(it.pos)=="table" then
                                local function cell(v) v=int(v); return v and v*factor end
                                clean.pos={x=cell(it.pos.x),y=cell(it.pos.y),w=cell(it.pos.w),h=cell(it.pos.h)}
                            end
                            clean.free=freeRect(it.free)
                            if it.parts~=nil then clean.parts=ns.WorkspaceParts.validate(it.parts) end
                            clean.shape=ns.WorkspaceParts.validShape(it.shape)
                            local turn=ns.WorkspaceParts.turnOf(it)
                            clean.turn=turn~=0 and turn or nil
                            clean.contour=clean.shape=="free" and ns.WorkspaceParts.contourOf(it) or nil
                            if clean.shape=="free" and not clean.contour then clean.shape=nil end
                            if it.paint~=nil then
                                clean.paint=L.paint(it.paint)
                                if not clean.paint then err("paint",tostring(i)) end
                            end
                            clean.hideHistoryNotice=it.hideHistoryNotice==true or nil
                            clean.mapView=L.mapView(it.mapView)
                            local by=type(it.sortBy)=="table" and it.sortBy.by
                            if by=="key" or by=="value" or by=="n" or by=="share" then clean.sortBy={by=by,desc=it.sortBy.desc==true or nil} end
                            clean.mapShow=ns.WorkspaceMapViews.clean(it.mapShow)
                            clean.mapCells=L.mapCells(it.mapCells)
                            if type(it.mapOff)=="table" then
                                clean.mapOff={}
                                for n=1,ns.WorkspaceMapLayers.MAX do
                                    local off=it.mapOff[n]
                                    if type(off)=="boolean" then clean.mapOff[n]=off end
                                end
                            end
                            if it.where~=nil then
                                local def=knownDefs[it.ref] or Spec.get(it.ref)
                                clean.where=Spec.checkWhere(def,it.where)
                                if not clean.where then err("where",tostring(p).."/"..tostring(i)) end
                                if clean.where and #clean.where==0 then clean.where=nil end
                            end
                            items[#items+1]=clean
                        end
                    end
                end
                local notes={}
                if page.notes~=nil then
                    if type(page.notes)~="table" or #page.notes>L.MAX_NOTES then err("notes",tostring(p)) else
                        for i,n in ipairs(page.notes) do
                            local clean,why=L.validNote(n)
                            if clean then notes[#notes+1]=clean else err("note",tostring(p).."/"..tostring(i)..": "..tostring(why)) end
                        end
                    end
                end
                ws.pages[p]={name=Spec.plain(page.name,24),layout=page.layout=="canvas" and "canvas" or "grid",notes=notes,items=items}
            end
        end
    end
    if #errors>0 then return nil,errors end
    ws.grid=L.GRID
    -- page 1 items live in ws.items
    ws.items=ws.pages[1].items
    ws.pages[1].items=nil
    return ws,components
end

-- Stores the components of a validated import in the player's library and points the items at the
-- stored ids (an id already taken gets a new one, see WorkspaceSpec.store).
function L.install(ws,components)
    local Spec=ns.WorkspaceSpec
    local map={}
    for _,def in ipairs(components or {}) do
        local id=Spec.store(def,"import")
        if not id then return nil,"library" end
        map[def.id]=id
    end
    local function remap(items) for _,it in ipairs(items or {}) do it.ref=map[it.ref] or it.ref end end
    remap(ws.items)
    for p=2,#ws.pages do remap(ws.pages[p].items) end
    return ws
end
