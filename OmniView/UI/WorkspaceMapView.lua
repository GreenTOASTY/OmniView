local _,ns=...
-- Native map art in a workspace card. The data provider supplies normalized coordinates.
local M={}
ns.WorkspaceMapView=M

local function restricted(value)
    return (type(issecretvalue)=="function" and issecretvalue(value))
        or (type(canaccessvalue)=="function" and not canaccessvalue(value))
end

local function fromAPI(call,...)
    if type(call)~="function" then return nil end
    local ok,value=pcall(call,...)
    if not ok or restricted(value) then return nil end
    if type(value)=="table" and type(canaccesstable)=="function" and not canaccesstable(value) then return nil end
    return value
end

local function dimension(value)
    return not restricted(value) and type(value)=="number" and value>0 and value<=32768 and value%1==0
end

-- size of one screen pixel in UI units of the given frame (lines thinner than that break up)
function M.pixel(frame)
    local scale=frame and frame.GetEffectiveScale and frame:GetEffectiveScale() or 1
    local ph=type(GetPhysicalScreenSize)=="function" and select(2,GetPhysicalScreenSize()) or nil
    if not (ph and ph>0 and scale and scale>0) then return 1 end
    return 768/ph/scale
end
-- route line: grows with the shown map, never thinner than 2 screen pixels (owner 13.12.2026: the
-- trail was tiny and broke up in small elements)
function M.routeThickness(vw,vh,frame)
    local side=math.min(tonumber(vw) or 0,tonumber(vh) or 0)
    return math.max(2*M.pixel(frame),math.min(5,math.max(2,side/60)))
end

function M.tiles(api,map)
    local layers=api and fromAPI(api.GetMapArtLayers,map)
    local layer=type(layers)=="table" and layers[1]
    if restricted(layer) or type(layer)~="table"
        or (type(canaccesstable)=="function" and not canaccesstable(layer)) then return nil end
    local w,h,tw,th=layer.layerWidth,layer.layerHeight,layer.tileWidth,layer.tileHeight
    if not (dimension(w) and dimension(h) and dimension(tw) and dimension(th)) then return nil end
    local cols,rows=math.ceil(w/tw),math.ceil(h/th)
    if cols*rows>64 then return nil end
    local files=fromAPI(api.GetMapArtLayerTextures,map,1)
    if type(files)~="table" or #files~=cols*rows then return nil end
    local tiles={}
    for i=1,cols*rows do
        local id=files[i]
        if restricted(id) or type(id)~="number" or id<=0 or id>=2^31 or id%1~=0 then return nil end
        local x,y=(i-1)%cols*tw,math.floor((i-1)/cols)*th
        local width,height=math.min(tw,w-x),math.min(th,h-y)
        tiles[i]={id=id,x=x/w,y=y/h,w=width/w,h=height/h,u=width/tw,v=height/th}
    end
    return {ratio=w/h,tiles=tiles,w=w,h=h,tw=tw,th=th}
end

-- R4-23 (owner 13.12.2026): the areas the player has explored, drawn over the base art like the game's
-- own world map (same tiling as Blizzard's map exploration pins). Read-only, nothing is recorded.
M.MAX_OVERLAY_TILES=512
function M.overlays(api,map,art)
    if type(art)~="table" or not art.w then return {} end
    local list=api and fromAPI(api.GetExploredMapTextures,map)
    if type(list)~="table" then return {} end
    local out={}
    local W,H,TW,TH=art.w,art.h,art.tw,art.th
    local function fileSize(pixels,tile,last)
        if not last then return tile end
        local size=16
        while size<pixels do size=size*2 end
        return size
    end
    for _,info in ipairs(list) do
        if type(info)=="table" and not restricted(info) and not info.isShownByMouseOver then
            local tw,th,ox,oy,ids=info.textureWidth,info.textureHeight,info.offsetX,info.offsetY,info.fileDataIDs
            if dimension(tw) and dimension(th) and type(ox)=="number" and type(oy)=="number" and type(ids)=="table" then
                local wide,tall=math.ceil(tw/TW),math.ceil(th/TH)
                for j=1,tall do
                    local ph=j<tall and TH or (th%TH==0 and TH or th%TH)
                    local fh=fileSize(ph,TH,j==tall)
                    for k=1,wide do
                        local pw=k<wide and TW or (tw%TW==0 and TW or tw%TW)
                        local fw=fileSize(pw,TW,k==wide)
                        local id=ids[(j-1)*wide+k]
                        if type(id)=="number" and not restricted(id) and id>0 and id<2^31 and id%1==0 then
                            if #out>=M.MAX_OVERLAY_TILES then return out end
                            out[#out+1]={id=id,x=(ox+TW*(k-1))/W,y=(oy+TH*(j-1))/H,w=pw/W,h=ph/H,u=pw/fw,v=ph/fh}
                        end
                    end
                end
            end
        end
    end
    return out
end

-- R4-237 (owner 22.12.2026: "openmap mit integrieren … und diese karten nutzen, wenn man selbst openmap installiert hat.
-- man soll es aber bei bedarf auch ausschalten können"): the map add-on OpenMap carries every zone as finished tiles that
-- meet at the borders without a seam. With OpenMap installed and switched on, the zone maps of OmniView show these files
-- from the player's own OpenMap folder. Nothing of it is part of OmniView, and nothing in OpenMap is changed. Whatever
-- does not look as expected (another version, a missing language) leaves the map of the game.
M.OPEN_MAX=48           -- more tiles than this: a continent, the game's own map is clearer there
M.OPEN_COARSE=0.6       -- a city's own map is much finer than its place on the zone tiles
function M.openMap()
    local O=rawget(_G,"OpenMap")
    local art=type(O)=="table" and rawget(O,"MapZoneArt")
    local media=type(O)=="table" and rawget(O,"Media")
    if type(art)~="table" or type(media)~="table" or type(media.tex)~="string" or type(art.tiles)~="table" then return nil end
    if not (dimension(art.px) and dimension(art.size) and dimension(art.step)) or art.step>art.size then return nil end
    local lang=type(GetLocale)=="function" and GetLocale() or "enUS"
    local base=media.tex.."MapZones\\"
    if lang:sub(1,2)=="en" then return art,base,base end
    if type(art.locales)~="table" or not art.locales[lang] then return nil end
    return art,base..lang.."\\",base,type(art.shared)=="table" and art.shared[lang] or nil
end
function M.openMapOn()
    local ui=type(OmniViewDB)=="table" and OmniViewDB.ui
    return M.openMap()~=nil and not (type(ui)=="table" and ui.gameMaps)
end
function M.setOpenMap(on)
    if type(OmniViewDB)~="table" then return end
    OmniViewDB.ui=type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
    OmniViewDB.ui.gameMaps=not on or nil
end
local openCache,openFor={},nil
-- The tiles over one map in its own coordinates (0..1), l,t,u,v: the part of the file; nil: use the game's map.
function M.openTiles(map,own)
    if type(own)~="table" or not own.w or not M.openMapOn() then return nil end
    local art,dir,base,shared=M.openMap()
    if openFor~=art then openFor,openCache=art,{} end
    local known=openCache[map]
    if known~=nil then return known or nil end
    openCache[map]=false
    local world=M.tiles(C_Map,947)
    if map==947 or not world or type(C_Map.GetMapRectOnMap)~="function" then return nil end
    local ok,x0,x1,y0,y1=pcall(C_Map.GetMapRectOnMap,map,947)
    if not ok or restricted(x0) or not (type(x0)=="number" and type(x1)=="number" and type(y0)=="number" and type(y1)=="number")
        or x1<=x0 or y1<=y0 or (x1-x0)*world.w*art.px<own.w*M.OPEN_COARSE then return nil end
    local same={}
    for _,key in ipairs(shared or {}) do same[key]=true end
    local size,inset=art.step/art.px,(art.size-art.step)/2/art.size
    local out={}
    for _,key in ipairs(art.tiles) do
        if type(key)~="number" then return nil end
        local i,j=math.floor(key/256),key%256
        local w,h=size/world.w/(x1-x0),size/world.h/(y1-y0)
        local x,y=(i*size/world.w-x0)/(x1-x0),(j*size/world.h-y0)/(y1-y0)
        local l,r,t,b=math.max(0,x),math.min(1,x+w),math.max(0,y),math.min(1,y+h)
        if r-l>1e-6 and b-t>1e-6 then
            if #out>=M.OPEN_MAX then return nil end
            local function at(part) return inset+part*(1-2*inset) end
            out[#out+1]={id=(same[key] and base or dir)..i.."_"..j,x=l,y=t,w=r-l,h=b-t,
                l=at((l-x)/w),u=at((r-x)/w),t=at((t-y)/h),v=at((b-y)/h)}
        end
    end
    if #out==0 then return nil end
    openCache[map]=out
    return out
end

-- R4-24 (owner 13.12.2026): maps look like the world map the player knows, whichever map add-on draws it.
-- While the world map is open, the overlays it shows are read (file, place, tint), also those a map add-on
-- laid over unexplored areas. Reading only, kept until logout, for maps that were opened at least once.
M.mirrored={}
function M.readWorldMap()
    local frame=WorldMapFrame
    if type(frame)~="table" or not frame.IsShown or not frame:IsShown() or type(frame.EnumeratePinsByTemplate)~="function" then return nil end
    local map=fromAPI(frame.GetMapID,frame)
    if type(map)~="number" then return nil end
    local art=M.tiles(C_Map,map)
    if not art then return nil end
    local out={}
    for pin in frame:EnumeratePinsByTemplate("MapExplorationPinTemplate") do
        for _,region in ipairs({pin:GetRegions()}) do
            if #out>=M.MAX_OVERLAY_TILES then break end
            if region.GetTexture and region:IsShown() then
                local id=region:GetTexture()
                local point,_,_,x,y=region:GetPoint(1)
                local w,h=region:GetSize()
                local l,top,_,v,u=region:GetTexCoord()
                local ok=not (restricted(id) or restricted(x) or restricted(w) or restricted(u)) and (type(id)=="number" and id>0 or type(id)=="string" and id~="")
                    and point=="TOPLEFT" and type(x)=="number" and type(y)=="number" and type(w)=="number" and w>0 and type(h)=="number" and h>0
                    and l==0 and top==0 and type(u)=="number" and u>0 and type(v)=="number" and v>0
                if ok then
                    local r,g,b,a=region:GetVertexColor()
                    out[#out+1]={id=id,x=x/art.w,y=-y/art.h,w=w/art.w,h=h/art.h,u=u,v=v,tint={r or 1,g or 1,b or 1,a or 1}}
                end
            end
        end
    end
    if #out>0 then M.mirrored[map]=out end
    return #out
end
function M.watchWorldMap()
    local frame=WorldMapFrame
    if M.watching or type(frame)~="table" or not frame.HookScript or not (C_Timer and C_Timer.After) then return end
    M.watching=true
    local waiting=false
    -- a moment later: the map add-ons run their own hooks first
    local function soon()
        if waiting then return end
        waiting=true
        C_Timer.After(0.3,function() waiting=false; pcall(M.readWorldMap) end)
    end
    frame:HookScript("OnShow",soon)
    if type(hooksecurefunc)=="function" and type(frame.OnMapChanged)=="function" then hooksecurefunc(frame,"OnMapChanged",soon) end
end

-- R4-23: how a card shows its map. fill (default): the map covers the whole element, the player picks
-- the part with zoom and drag (kept per item and map); whole: the complete map, letterboxed.
function M.viewOf(item)
    local v=type(item)=="table" and type(item.mapView)=="table" and item.mapView or nil
    return v
end
-- R4-25: a freehand cut shows only its outline of one map (map id and outline), else nil
function M.cutOf(item)
    local v=M.viewOf(item)
    local cut=v and type(v.map)=="number" and ns.WorkspaceFreeform and ns.WorkspaceFreeform.valid(v.cut)
    if cut then return v.map,cut end
end
function M.fitOf(item)
    local v=M.viewOf(item)
    return v and v.fit=="whole" and "whole" or "fill"
end

local function mapName(id,t)
    local info=C_Map and fromAPI(C_Map.GetMapInfo,id)
    local name=type(info)=="table" and info.name
    if id==947 then return t("MAP_WORLD") end
    return not restricted(name) and ns.WorkspaceSpec.plain(name,90) or t("MAP_ZONE",id)
end

function M.nameOf(id,t) return mapName(id,t) end
-- QA-139: a prepared workspace shows the whole map of the zone the player is in, no cut of its own
function M.hereMap()
    local id=M.playerMap()
    return id and {map=id,fit="whole"} or nil
end
function M.playerMap()
    local id=C_Map and fromAPI(C_Map.GetBestMapForUnit,"player")
    if type(id)=="number" and id>0 and id<2^31 and id%1==0 then return id end
end

-- The area of the game at a place of a map: its name and a test whether another place belongs to it.
-- Explored sub-areas first (valley, camp), then the zone or city on the map above it, and for a city on its
-- own map the place it takes up on the surrounding map. Reading only, nil where the game names nothing.
function M.areaAt(map,x,y)
    if type(map)~="number" or not C_Map then return nil end
    local X=C_MapExplorationInfo
    local vector=type(CreateVector2D)=="function" and CreateVector2D
    local function areas(px,py)
        local list=X and vector and fromAPI(X.GetExploredAreaIDsAtPosition,map,vector(px,py))
        return type(list)=="table" and list or nil
    end
    local here=areas(x,y)
    for _,id in ipairs(here or {}) do
        local name=fromAPI(C_Map.GetAreaInfo,id)
        if type(id)=="number" and not restricted(id) and type(name)=="string" and name~="" then
            return name,function(px,py)
                for _,other in ipairs(areas(px,py) or {}) do if other==id then return true end end
                return false
            end,"area:"..id
        end
    end
    local function zone(where,px,py)
        local info=fromAPI(C_Map.GetMapInfoAtPosition,where,px,py)
        if type(info)=="table" and type(info.mapID)=="number" then return info.mapID,info.name end
    end
    local id,name=zone(map,x,y)
    if id and id~=map and type(name)=="string" and name~="" then
        return name,function(px,py) return zone(map,px,py)==id end,"map:"..id
    end
    local own=fromAPI(C_Map.GetMapInfo,map)
    local parent=type(own)=="table" and own.parentMapID
    if type(parent)~="number" or parent<=0 or type(C_Map.GetMapRectOnMap)~="function" then return nil end
    local ok,x0,x1,y0,y1=pcall(C_Map.GetMapRectOnMap,map,parent)
    if not ok or restricted(x0) or not (type(x0)=="number" and type(x1)=="number" and type(y0)=="number" and type(y1)=="number")
        or x1<=x0 or y1<=y0 then return nil end
    local function has(px,py) return zone(parent,x0+px*(x1-x0),y0+py*(y1-y0))==map end
    if has(x,y) and type(own.name)=="string" then return own.name,has,"own:"..map end
end
M.AREA_COLS,M.AREA_ROWS=150,100
function M.areaOutline(map,x,y,checkpoint)
    local name,has=M.areaAt(map,x,y)
    if not name then return nil end
    local cols,rows=M.AREA_COLS,M.AREA_ROWS
    return ns.WorkspaceFreeform.region(cols,rows,math.min(cols-1,math.floor(x*cols)),math.min(rows-1,math.floor(y*rows)),has,checkpoint),name
end

-- The area the player stands in as a cut {map,cut}, or nil (in a building, unknown area).
function M.hereCut()
    local ok,map,x,y=pcall(function()
        local id=C_Map.GetBestMapForUnit("player")
        local pos=id and C_Map.GetPlayerMapPosition(id,"player")
        if pos then return id,pos:GetXY() end
    end)
    if not ok or type(map)~="number" or type(x)~="number" or type(y)~="number" or x<=0 or x>=1 or y<=0 or y>=1 then return nil end
    local good,outline=pcall(M.areaOutline,map,x,y)
    outline=good and ns.WorkspaceFreeform.valid(outline) or nil
    return outline and {map=map,cut=outline} or nil
end

-- R4-250: how strongly the map itself speaks below what is drawn on it: grey 0..1, then a tint
M.TONES={original={0,1,1,1},soft={0.45,0.78,0.78,0.8},dark={0.55,0.46,0.47,0.5},grey={1,0.72,0.72,0.72},night={1,0.36,0.44,0.66},paper={1,1,0.86,0.66}}
M.TONE_ORDER={"original","soft","dark","grey","night","paper"}

-- where on the map (0..1) anything is to be seen, or nil
function M.extent(group)
    local x0,x1,y0,y1
    -- R4-249: with places on both continents a map of Azeroth opens on the one where more happened
    local side
    if group.world and group.members then
        local W,west,east=ns.WorkspaceWorldMap,0,0
        for _,g in ipairs(group.members) do
            local r=W.rect(g.id)
            if r and (r[1]+r[2])/2<0.5 then west=west+(tonumber(g.count) or 1) elseif r then east=east+(tonumber(g.count) or 1) end
        end
        if west>0 and east>0 then side=west>=east and 0 or 0.5 end
    end
    local function add(x,y,r)
        r=r or 0
        if side and (x<side or x>side+0.5) then return end
        x0=math.min(x0 or x,x-r); x1=math.max(x1 or x,x+r); y0=math.min(y0 or y,y-r); y1=math.max(y1 or y,y+r)
    end
    local S=ns.WorkspaceRoute.SCALE
    local function ways(list)
        for _,entry in ipairs(list or {}) do
            local path,at=entry.src or entry,entry.at
            local step=math.max(1,math.floor(#path/200))
            for i=1,#path+step-1,step do
                local p=path[math.min(i,#path)]
                local x,y=p[1]/S,p[2]/S
                if at then x,y=at[1]+x*(at[2]-at[1]),at[3]+y*(at[4]-at[3]) end
                add(x,y)
            end
        end
    end
    local function cells(d)
        if d.sources then for _,s in ipairs(d.sources) do add(s.x,s.y,s.s) end
        elseif d.heat and d.cells then for _,c in ipairs(d.heat) do add((c.col+0.5)/d.cells,(c.row+0.5)/d.cells,1/d.cells) end end
    end
    for _,list in ipairs({group.points or {},group.fights or {},group.coins or {},group.spots and group.spots.points or {}}) do for _,p in ipairs(list) do add(p.x,p.y) end end
    ways(group.routes); cells(group)
    for _,layer in ipairs(group.layers or {}) do if not layer.off then
        ways(layer.paths); cells(layer)
        for _,p in ipairs(layer.points or {}) do add(p.x,p.y) end
    end end
    if group.layer then for _,p in ipairs(group.layer.pins or {}) do add(p.x/S,p.y/S) end end
    if x0 then return math.max(0,x0),math.min(1,x1),math.max(0,y0),math.min(1,y1) end
end

function M.heatCell(group,x,y)
    if group and group.sources then
        local best,size
        for _,s in ipairs(group.sources) do
            if x>=s.left and x<=s.left+s.w and y>=s.top and y<=s.top+s.h and (not best or s.w<size) then best,size=s.cell,s.w end
        end
        return best
    end
    local n=group and group.cells
    if not n or not group.bins or not (x and y and x>=0 and x<=1 and y>=0 and y<=1) then return nil end
    return group.bins[math.min(n-1,math.floor(y*n))*n+math.min(n-1,math.floor(x*n))]
end

function M.create(parent,t,menu,events,formatHeat)
    M.watchWorldMap()
    local root=CreateFrame("Frame",nil,parent)
    root:SetAllPoints(parent)
    local viewport=CreateFrame("Frame",nil,root)
    local map=CreateFrame("Frame",nil,viewport)
    local interactive=viewport.SetClipsChildren and viewport.EnableMouseWheel and GetCursorPosition
    if viewport.SetClipsChildren then viewport:SetClipsChildren(true) end
    local floor=map:CreateTexture(nil,"BACKGROUND")
    floor:SetAllPoints(map)
    floor:SetColorTexture(ns.Theme.Color("card"))

    local zoom,offsetX,offsetY=1,0,0
    local width,height
    local fill,vw,vh=false,0,0
    local header
    local paint
    local dragX,dragY,dragLeft,dragTop
    local hitFrames={}
    local drawer,drawLines
    local drawnX,drawnY=0,0 -- offset at the last drawing of the trails
    local glide -- R4-257: the map on its way to another zoom {scale,x,y}
    local dragged=false -- the map has moved since the mouse button went down
    local heatLegend
    local F=ns.WorkspaceFreeform
    local cut,cutter
    local cutBase,cutOver={},{}
    -- in a cut only what lies inside the outline is shown
    local function keep(x,y) return not cut or F.inside(cut,x,y) end
    -- QA-130: a turned element is drawn upright and turned again
    local function upright(draw) local turned=rawget(root,"redraw"); if turned then turned(draw) else draw() end end
    local function move(left,top,repainted)
        left=width*zoom<vw and (vw-width*zoom)/2 or math.max(vw-width*zoom,math.min(0,left))
        top=height*zoom<vh and (vh-height*zoom)/2 or math.max(vh-height*zoom,math.min(0,top))
        if not repainted and left==offsetX and top==offsetY then return end
        offsetX,offsetY=left,top
        if repainted then drawLines(dragX~=nil)
        elseif drawer then
            -- R4-172: while dragging, the next part is drawn before the edge of the drawn one comes into sight
            local edge=ns.WorkspaceMapDraw.margin
            if dragX and not dragged or math.abs(offsetX-drawnX)>edge(vw)-8 or math.abs(offsetY-drawnY)>edge(vh)-8 then
                dragged=dragX~=nil
                drawLines(dragged)
            end
        end
        if glide then root:endGlide() end
        map:ClearAllPoints()
        map:SetPoint("TOPLEFT",viewport,"TOPLEFT",offsetX,-offsetY)
        -- Clipped markers can extend beyond the viewport's mouse area.
        for _,frame in ipairs(hitFrames) do
            local x,y=frame.hitX+offsetX,frame.hitY+offsetY
            local w,h=frame.hitW,frame.hitH
            local visible=x+w>0 and y+h>0 and x<vw and y<vh
            frame:EnableMouse(visible)
            if visible and frame.SetHitRectInsets then
                frame:SetHitRectInsets(math.max(0,-x),math.max(0,x+w-vw),
                    math.max(0,-y),math.max(0,y+h-vh))
            end
        end
    end

    local function cursor()
        if not GetCursorPosition then return nil end
        local x,y=GetCursorPosition()
        local scale,left,top=viewport:GetEffectiveScale(),viewport:GetLeft(),viewport:GetTop()
        if scale and scale>0 and left and top then return x/scale-left,top-y/scale end
    end

    local function inside(x,y)
        return x and x>=0 and y>=0 and x<=vw and y<=vh
    end

    -- R4-23: the chosen part (zoom and position) stays with the item, per map
    local function save()
        local item=rawget(root,"item")
        if events or not fill or type(item)~="table" or not width or width<=0 then return end
        -- on the map of Azeroth a thousandth is a whole field
        local fine=root.seam and 1e7 or 1000
        local function r3(v) return math.floor(v*fine+0.5)/fine end
        local old=type(item.mapView)=="table" and item.mapView or {}
        item.mapView={fit=old.fit,zones=old.zones,map=rawget(root,"mapID"),z=math.floor(zoom*1000+0.5)/1000,x=r3(-offsetX/(width*zoom)),y=r3(-offsetY/(height*zoom))}
        if root.seam then root.artID="saved" end
    end
    local function stopDrag()
        if dragX then dragX=nil; upright(function() drawLines() end); save() end
        viewport:SetScript("OnUpdate",nil)
    end
    viewport:SetScript("OnHide",stopDrag)

    -- R4-257: the new part is drawn at once in its final size and then grows or shrinks into place, as on OpenMap's map
    local GLIDE=0.16
    function root:endGlide()
        glide=nil
        map:SetScale(1)
        if not dragX then viewport:SetScript("OnUpdate",nil) end
    end
    local function startGlide(from,x,y)
        local spent=0
        glide={from,x,y}
        local function step(_,dt)
            spent=spent+(dt or 0)
            local t=math.min(1,spent/GLIDE)
            local scale=from+(1-from)*t*(2-t)
            if t>=1 or not glide then
                root:endGlide()
                map:ClearAllPoints(); map:SetPoint("TOPLEFT",viewport,"TOPLEFT",offsetX,-offsetY)
                return
            end
            glide[1]=scale
            map:SetScale(scale)
            map:ClearAllPoints()
            map:SetPoint("TOPLEFT",viewport,"TOPLEFT",(x-(x-offsetX)*scale)/scale,-(y-(y-offsetY)*scale)/scale)
        end
        viewport:SetScript("OnUpdate",step)
        step(nil,0)
    end
    local function applyZoom(value,x,y)
        if value==zoom then return end
        local ratio=value/zoom
        local before=glide and glide[1] or 1
        local left,top=x-(x-offsetX)*ratio,y-(y-offsetY)*ratio
        zoom=value
        upright(function() paint(); move(left,top,true) end)
        save()
        if root.seam and not dragX and map.SetScale then startGlide(math.max(0.5,math.min(2.4,before/ratio)),x,y) end
    end

    -- a single zone gets blurred beyond that; the map of Azeroth has every zone in it
    function root.maxZoom()
        local group=root.maps and root.maps[root.index]
        if group and group.world then return root.seam and width and ns.WorkspaceMapArt.maxZoom(width) or 40 end
        return 6
    end
    -- far enough out to see all of Azeroth
    function root.minZoom() return root.seam and width and math.min(1,vw/width,vh/height) or 1 end
    local function input(frame,pin)
        frame:EnableMouse(true)
        frame:SetScript("OnMouseUp",function(self,button)
            if button=="MiddleButton" or (button=="LeftButton" and not events and dragX) then stopDrag(); return end
            if button=="RightButton" then menu()
            elseif button=="LeftButton" and events then
                local x,y=cursor()
                if not inside(x,y) then return end
                if pin then events.pin(self.index)
                else events.position((x-offsetX)/(width*zoom),(y-offsetY)/(height*zoom)) end
            end
        end)
        if not interactive then return end
        frame:EnableMouseWheel(true)
        frame:SetScript("OnMouseWheel",function(_,delta)
            local x,y=cursor()
            if cut or dragX or not inside(x,y) then return end
            applyZoom(math.max(root.minZoom(),math.min(root.maxZoom(),zoom*2^(delta/2))),x,y)
        end)
        frame:SetScript("OnMouseDown",function(_,button)
            -- without editor events the left button pans as well (card on the board or the HUD)
            local held=button=="MiddleButton" and "MiddleButton" or (button=="LeftButton" and not events and "LeftButton")
            if cut or not held or not IsMouseButtonDown then return end
            if width*zoom<=vw+0.5 and height*zoom<=vh+0.5 then return end
            local x,y=cursor()
            if not inside(x,y) then return end
            if glide then root:endGlide(); map:ClearAllPoints(); map:SetPoint("TOPLEFT",viewport,"TOPLEFT",offsetX,-offsetY) end
            dragX,dragY,dragLeft,dragTop=x,y,offsetX,offsetY
            dragged=false
            viewport:SetScript("OnUpdate",function()
                if not IsMouseButtonDown(held) then stopDrag(); return end
                local cx,cy=cursor()
                if cx then upright(function() move(dragLeft+cx-dragX,dragTop+cy-dragY) end) end
            end)
        end)
    end
    input(viewport)
    local hover
    local function clearHeatTip()
        if GameTooltip and GameTooltip:IsOwned(viewport) then GameTooltip:Hide() end
    end
    local function showHeatHover(enabled)
        if not (interactive and (formatHeat or drawer)) then return end
        if enabled and not hover then
            hover=CreateFrame("Frame",nil,viewport)
            local elapsed,shown=0,nil
            hover:SetScript("OnHide",function() shown=nil; clearHeatTip() end)
            hover:SetScript("OnUpdate",function(_,dt)
                elapsed=elapsed+dt
                if elapsed<0.12 then return end
                elapsed=0
                local group=root.maps[root.index]
                local cell,tip
                if GameTooltip and viewport:IsMouseOver() and not dragX then
                    local x,y=cursor()
                    if inside(x,y) then
                        tip=drawer and drawer:tip(x-offsetX,y-offsetY)
                        cell=tip and tip.key or (group.heat or group.sources) and M.heatCell(group,(x-offsetX)/(width*zoom),(y-offsetY)/(height*zoom))
                    end
                end
                if cell==shown then return end
                shown=cell
                if tip then
                    ns.Theme.AnchorTooltip(viewport)
                    GameTooltip:SetText(tip[1])
                    for i=2,#tip do GameTooltip:AddLine(tip[i]) end
                    GameTooltip:Show()
                elseif cell then
                    ns.Theme.AnchorTooltip(viewport)
                    GameTooltip:SetText(formatHeat(group.unit,cell.value))
                    GameTooltip:AddLine(t("HEAT_RECORDS",ns.Locale.number(cell.n)))
                    GameTooltip:Show()
                else clearHeatTip() end
            end)
        end
        if hover then hover:SetShown(enabled) end
    end
    local reset
    if interactive then
        reset=ns.Theme.CreateButton(root,"1:1",32,20,"default",function()
            if not root.seam then applyZoom(1,0,0); return end
            local item=rawget(root,"item")
            local old=type(item)=="table" and type(item.mapView)=="table" and item.mapView
            if old then item.mapView=old.zones and {zones=old.zones,map=ns.WorkspaceWorldMap.ID} or nil end
            root.artID=nil
            upright(function() root:update(root.allMaps,item,root.w,root.h) end)
        end)
        reset:SetPoint("TOPRIGHT",root,"TOPRIGHT",0,0)
        ns.Theme.SetTip(reset,function() return t(root.seam and "MAP_NAVIGATION_FREE" or "MAP_NAVIGATION") end,"ANCHOR_TOP")
    end
    -- one click between the zone and all of Azeroth
    local globe=not events and ns.Theme.CreateButton(root,"",58,20,"default",function()
        local here=root.maps[root.index]
        if here and not here.world then root.lastZone=here.id; root:chooseMap(ns.WorkspaceWorldMap.ID)
        else
            local zone=rawget(root,"lastZone")
            for _,group in ipairs(root.maps) do if not group.world and not zone then zone=group.id end end
            if zone then root:chooseMap(zone) end
        end
    end)
    if globe then
        ns.Theme.SetTip(globe,function() return t(root.world and "MAP_GLOBE_ZONE" or "MAP_GLOBE_TIP") end,"ANCHOR_TOP")
        globe:Hide()
        root.globe=globe
    end
    function root:chooseMap(id)
        self.mapID=id
        -- QA-140: the chosen map stays with the element
        local item=rawget(self,"item")
        if not events and type(item)=="table" and not M.cutOf(item) then
            local old=type(item.mapView)=="table" and item.mapView or {}
            item.mapView={fit=old.fit,zones=old.zones,map=id}
        end
        upright(function() self:update(rawget(self,"allMaps") or self.maps,self.item,self.w,self.h) end)
    end
    -- R4-249: the zones the map of Azeroth shows; none ticked means all of them
    function root:zoneEntries()
        local item=rawget(self,"item")
        if events or type(item)~="table" then return nil end
        local W=ns.WorkspaceWorldMap
        local view=type(item.mapView)=="table" and item.mapView or {}
        local on={}
        for _,id in ipairs(view.zones or {}) do on[id]=true end
        local function set(zones)
            item.mapView={fit=view.fit,map=W.ID,zones=zones}
            self.mapID=nil; self.artID=nil
            upright(function() self:update(self.allMaps,item,self.w,self.h) end)
        end
        local out={{(next(on) and "   " or "» ")..t("MAP_ALL_ZONES"),function() set(nil) end}}
        for _,group in ipairs(self.allMaps or {}) do
            if #out<=W.MAX_ZONES and not group.world and W.rect(group.id) then
                local id=group.id
                out[#out+1]={(on[id] and "» " or "   ")..mapName(id,t),function()
                    local zones={}
                    for _,g in ipairs(self.allMaps) do if (g.id==id)~=(on[g.id]==true) then zones[#zones+1]=g.id end end
                    set(#zones>0 and zones or nil)
                end}
            end
        end
        return #out>2 and out or nil
    end
    -- QA-079/080: all areas with data in one list instead of stepping through them
    -- R4-257: whose data the map shows; the map itself always is all of Azeroth
    function root:pickEntries()
        local item=rawget(self,"item")
        if type(item)~="table" then return {} end
        local W,A=ns.WorkspaceWorldMap,ns.WorkspaceMapArt
        local view=type(item.mapView)=="table" and item.mapView or {}
        local alone=not self.seam and rawget(self,"mapID")
        local on,number={},0
        for _,id in ipairs(view.zones or {}) do on[id]=true; number=number+1 end
        local function set(zones)
            item.mapView={zones=zones,map=W.ID}
            self.mapID,self.artID=nil,nil
            upright(function() self:update(self.allMaps,item,self.w,self.h) end)
        end
        local function mark(yes) return yes and "» " or "   " end
        local lists,own={},{}
        local world=A.world()
        local names={}
        for _,g in ipairs(self.allMaps or {}) do
            local id,count=g.id,tonumber(g.count)
            local r=W.rect(id)
            local label=mapName(id,t)..(count and count>0 and "  ("..ns.Locale.number(count)..")" or "")
            if g.world or id==W.ID then
            elseif r then
                local where=0
                for i,c in ipairs(world and world.continents or {}) do
                    local x,y=(r[1]+r[2])/2,(r[3]+r[4])/2
                    if x>=c.r[1] and x<=c.r[2] and y>=c.r[3] and y<=c.r[4] then where=i; names[i]=mapName(c.id,t) end
                end
                lists[where]=lists[where] or {}
                table.insert(lists[where],{mark(on[id])..label,function()
                    local zones={}
                    for _,other in ipairs(view.zones or {}) do if other~=id then zones[#zones+1]=other end end
                    if not on[id] and #zones<W.MAX_ZONES then zones[#zones+1]=id end
                    set(#zones>0 and zones or nil)
                end,count=count or 0,where=where,tip=t("MAP_ZONE_TIP")})
            else own[#own+1]={mark(alone==id)..label,function() self:chooseMap(id) end} end
        end
        local out={{mark(number==0 and not alone)..t("MAP_ALL_ZONES"),function() set(nil) end}}
        local here=M.playerMap()
        if here and W.rect(here) then out[2]={mark(number==1 and on[here])..t("MAP_ONLY_HERE",mapName(here,t)),function() set({here}) end} end
        local all=0
        for _,list in pairs(lists) do all=all+#list; table.sort(list,function(a,b) if a.count~=b.count then return a.count>b.count end return a[1]<b[1] end) end
        for i=0,#(world and world.continents or {}) do
            local list=lists[i]
            if list and (all<=12 or i==0) then
                for n,e in ipairs(list) do e.line=n==1; out[#out+1]=e end
            elseif list then out[#out+1]={names[i],sub=list,line=true} end
        end
        -- a choice stays open, so that several zones can be ticked one after the other
        local function again(where)
            return function()
                local entries=self:pickEntries()
                if where then for _,e in ipairs(entries) do if e.sub and e.sub[1] and e.sub[1].where==where then return e.sub end end end
                return entries
            end
        end
        for _,e in ipairs(out) do
            if e.where then e.again=again() elseif e.sub then for _,s in ipairs(e.sub) do s.again=again(s.where) end end
        end
        if #own>0 and #out+#own<=9 then for i,e in ipairs(own) do e.line,e.tip=i==1,t("MAP_OWN_TIP"); out[#out+1]=e end
        elseif #own>0 then out[#out+1]={t("MAP_OWN_MAPS"),sub=own,line=true,tip=t("MAP_OWN_TIP")} end
        return out
    end
    local selector
    selector=ns.Theme.CreateButton(root,"",180,20,"default",function()
        if root.picks then return ns.UI.Standalone.BoardPopup(selector,root:pickEntries()) end
        local list,world={},nil
        for i,group in ipairs(root.maps) do
            local id,count=group.id,tonumber(group.count)
            if group.world then world=i
            else list[#list+1]={(i==root.index and "» " or "   ")..mapName(id,t)..(count and count>0 and "  ("..ns.Locale.number(count)..")" or ""),
                function() root:chooseMap(id) end} end
        end
        local entries=list
        if #list>14 then
            entries={}
            for i=1,#list,14 do
                local sub={}
                for j=i,math.min(i+13,#list) do sub[#sub+1]=list[j] end
                entries[#entries+1]={i.."–"..math.min(i+13,#list),sub=sub}
            end
        end
        if world then
            entries={{(world==root.index and "» " or "   ")..t("MAP_WORLD"),function() root:chooseMap(root.maps[world].id) end},unpack(entries)}
            local pick=root:zoneEntries()
            if pick then table.insert(entries,2,{t("MAP_SEVERAL"),sub=pick}) end
        end
        return ns.UI.Standalone.BoardPopup(selector,entries)
    end)
    ns.Theme.SetTip(selector,function() return t(root.picks and "MAP_CHOOSE_DATA" or "MAP_CHOOSE") end,"ANCHOR_TOP")
    selector:SetPoint("TOPLEFT",root,"TOPLEFT",0,0)
    local name=ns.WorkspaceChrome.text(root,"meta","muted")
    name:SetPoint("TOPLEFT",root,"TOPLEFT",0,0)
    name:SetWordWrap(false)
    root.resetButton,root.selector,root.nameText=reset,selector,name
    local textures,markers,pins,edges,explored={},{},{},{},{}
    local detail,rim=nil,nil
    local heatLayer
    -- the map itself, quieter or in another tone
    local function toned(tex,own)
        local look=rawget(root,"look") or {}
        local group=root.maps and root.maps[root.index]
        local busy=group and (group.heat or group.sources)
        for _,layer in ipairs(group and group.layers or {}) do busy=busy or layer.kind=="cells" and not layer.off end
        local tone=M.TONES[look.tone or busy and "soft" or "original"] or M.TONES.original
        if tex.SetDesaturation then tex:SetDesaturation(tone[1]) elseif tex.SetDesaturated then tex:SetDesaturated(tone[1]>=0.5) end
        tex:SetVertexColor((own and own[1] or 1)*tone[2],(own and own[2] or 1)*tone[3],(own and own[3] or 1)*tone[4],own and own[4] or 1)
    end
    detail=ns.WorkspaceMapArt.pool(map,toned)
    root.detail=detail
    function root:paintDetail()
        local group=self.maps[self.index]
        local w,h=width*zoom,height*zoom
        detail:draw(group.world and not cut and ns.WorkspaceMapArt.list({width=w,height=h,left=offsetX,top=offsetY,vw=vw,vh=vh}) or {},w,h)
    end
    -- soft dark edges, so that the map lies in the element instead of being cut off hard
    local function paintRim(on)
        if not on then if rim then rim:Hide() end return end
        if not rim then
            rim=CreateFrame("Frame",nil,viewport)
            rim:SetAllPoints(viewport)
            for i=1,4 do rim[i]=rim:CreateTexture(nil,"OVERLAY"); rim[i]:SetTexture("Interface\\AddOns\\OmniView\\Media\\Feather.tga"); rim[i]:SetVertexColor(0,0,0,0.5) end
            rim[1]:SetPoint("TOPLEFT"); rim[1]:SetPoint("TOPRIGHT"); rim[1]:SetTexCoord(0,1,1,0)
            rim[2]:SetPoint("BOTTOMLEFT"); rim[2]:SetPoint("BOTTOMRIGHT"); rim[2]:SetTexCoord(0,1,0,1)
            rim[3]:SetPoint("TOPLEFT"); rim[3]:SetPoint("BOTTOMLEFT"); rim[3]:SetTexCoord(0,1,1,1,0,0,1,0)
            rim[4]:SetPoint("TOPRIGHT"); rim[4]:SetPoint("BOTTOMRIGHT"); rim[4]:SetTexCoord(0,0,1,0,0,1,1,1)
        end
        if rim.SetFrameLevel and viewport.GetFrameLevel then rim:SetFrameLevel(viewport:GetFrameLevel()+4) end
        local deep=math.max(4,math.min(18,math.min(vw,vh)/12))
        rim[1]:SetHeight(deep); rim[2]:SetHeight(deep); rim[3]:SetWidth(deep); rim[4]:SetWidth(deep)
        rim:Show()
    end
    local function hit(frame,x,y,w,h)
        frame.hitX,frame.hitY,frame.hitW,frame.hitH=x,y,w,h
        hitFrames[#hitFrames+1]=frame
    end
    local function drawLayer(layer,width,height)
        local data=layer and layer.pins or {}
        local scale=ns.WorkspaceRoute.SCALE
        for i,pin in ipairs(data) do
            local frame=pins[i]
            if not frame then
                frame=CreateFrame("Frame",nil,map)
                frame:SetSize(12,12)
                frame[1]=frame:CreateTexture(nil,"OVERLAY")
                frame[2]=frame:CreateTexture(nil,"OVERLAY")
                frame.label=ns.WorkspaceChrome.text(frame,"meta","text")
                frame.label:SetPoint("TOP",frame,"BOTTOM",0,-1)
                input(frame,true)
                pins[i]=frame
            end
            frame.index=i
            frame:ClearAllPoints()
            local x,y=pin.x/scale*width,pin.y/scale*height
            frame:SetPoint("CENTER",map,"TOPLEFT",x,-y)
            frame.outside=not keep(pin.x/scale,pin.y/scale)
            hit(frame,x-6,y-6,12,12)
            local rgb=ns.WorkspacePinLayer.RGB[pin.color]
            local h=pin.shape=="cross" and 3 or 8
            for n=1,2 do
                local shape=frame[n]
                shape:SetPoint("CENTER")
                shape:SetSize(8,h)
                shape:SetColorTexture(rgb[1],rgb[2],rgb[3],1)
                if shape.SetRotation then shape:SetRotation(pin.shape=="diamond" and math.pi/4 or (n-1)*math.pi/2) end
            end
            frame[2]:SetShown(pin.shape=="cross")
            frame.label:SetText(pin.label or "")
            if rawget(root,"ink") then root.ink("mapTexts",frame.label,"meta","text") end
            frame:SetShown(not frame.outside)
        end
        for i=#data+1,#pins do pins[i]:Hide() end

        local used=0
        local function line(x1,y1,x2,y2)
            used=used+1
            local l=edges[used]
            if not l then
                l=map:CreateLine(nil,"OVERLAY")
                l:SetThickness(2)
                l:SetColorTexture(ns.Theme.Color("text"))
                edges[used]=l
            end
            l:SetStartPoint("TOPLEFT",map,x1,-y1)
            l:SetEndPoint("TOPLEFT",map,x2,-y2)
            l:Show()
        end
        for _,edge in ipairs(layer and layer.edges or {}) do
            local a,b=data[edge.from],data[edge.to]
            local x1,y1,x2,y2=a.x/scale*width,a.y/scale*height,b.x/scale*width,b.y/scale*height
            local shown=keep(a.x/scale,a.y/scale) and keep(b.x/scale,b.y/scale)
            if shown then line(x1,y1,x2,y2) end
            if shown and edge.arrow then
                local dx,dy=x2-x1,y2-y1
                local distance=math.sqrt(dx*dx+dy*dy)
                if distance>=8 then
                    dx,dy=dx/distance,dy/distance
                    line(x2,y2,x2-8*dx-4*dy,y2-8*dy+4*dx)
                    line(x2,y2,x2-8*dx+4*dy,y2-8*dy-4*dx)
                end
            end
        end
        for i=used+1,#edges do edges[i]:Hide() end
    end
    local function marker()
        local point=CreateFrame("Frame",nil,map)
        local texture=point:CreateTexture(nil,"OVERLAY")
        texture:SetAllPoints(point)
        texture:SetTexture("Interface\\AddOns\\OmniView\\Media\\Dot.tga")
        texture:SetVertexColor(ns.Theme.Color("accent"))
        local under=point:CreateTexture(nil,"BORDER")
        under:SetTexture("Interface\\AddOns\\OmniView\\Media\\Dot.tga")
        under:SetVertexColor(0.03,0.03,0.05,0.85)
        under:SetPoint("TOPLEFT",-2,2); under:SetPoint("BOTTOMRIGHT",2,-2)
        input(point)
        point:SetScript("OnEnter",function(self)
            if GameTooltip then
                ns.Theme.AnchorTooltip(self)
                GameTooltip:SetText(t("MAP_COUNT",ns.Locale.number(self.count)))
                GameTooltip:Show()
            end
        end)
        local function hide(self)
            if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end
        point:SetScript("OnLeave",hide)
        point:SetScript("OnHide",hide)
        return point
    end

    -- Coordinates stay local. Recompute label groups at the current display scale.
    local moneyLabels,combatLabels={},{}
    local function drawReadings(pool,points,w,h,gold)
        local boxW,boxH=gold and 82 or 15,17
        if points and cut then
            local list={}
            for _,p in ipairs(points) do if keep(p.x,p.y) then list[#list+1]=p end end
            points=list
        end
        local clusters=points and ns.WorkspaceRoute.clusters(points,w,h,boxW,boxH) or {}
        for i,p in ipairs(clusters) do
            local label=pool[i]
            if not label then
                label=ns.WorkspaceChrome.text(map,gold and "meta" or "title","text")
                label:SetWordWrap(false)
                label:SetDrawLayer("OVERLAY",gold and 4 or 5)
                label:SetShadowColor(0,0,0,1)
                label:SetShadowOffset(1,-1)
                if gold then label:SetTextColor(1,0.84,0.2) else label:SetTextColor(1,0.18,0.12) end
                pool[i]=label
            end
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT",map,"TOPLEFT",p.left,-p.top)
            label.mapX,label.mapY=p.left,p.top+math.min(h,boxH)/2
            label:SetSize(math.min(w,boxW),math.min(h,boxH))
            if gold then
                local value=string.format("%d.%04d",math.floor(p.amount/10000),p.amount%10000)
                value=value:gsub("0+$",""):gsub("%.$","")
                if ns.Locale.lang()=="de" then value=value:gsub("%.",",") end
                label:SetText(value.." g")
                local size=math.min(12,math.max(6,math.floor(math.min(w,boxW)/(#value+2)*1.5)))
                label:SetFont(ns.WorkspaceChrome.FONT_TEXT,size,"OUTLINE")
            else
                label:SetText("!")
            end
            label:Show()
            if rawget(root,"ink") then root.ink("mapTexts",label) end
        end
        for i=#clusters+1,#pool do pool[i]:Hide() end
    end
    root.moneyLabels,root.combatLabels=moneyLabels,combatLabels
    -- R4-197: names of the own pins first, then gold, fights and the numbers of the layers
    local function declutter()
        local list={}
        for _,frame in ipairs(pins) do
            if frame:IsShown() and (frame.label:GetText() or "")~="" then list[#list+1]={frame.label,frame.hitX+6,frame.hitY+12+1+ns.WorkspaceRoom.size(frame.label,11)/2} end
        end
        for _,pool in ipairs({moneyLabels,combatLabels}) do
            for _,label in ipairs(pool) do if label:IsShown() and rawget(label,"mapX") then list[#list+1]={label,label.mapX+ns.WorkspaceRoom.width(label)/2,label.mapY} end end
        end
        for _,text in ipairs(drawer and rawget(drawer,"texts") or {}) do if rawget(text,"mapX") then list[#list+1]={text,text.mapX,text.mapY} end end
        ns.WorkspaceRoom.clear(list)
    end
    -- Trails and layers depend on the visible part: drawn after every move that ends.
    -- dragging: detail and thickness stay as they are until the mouse button is released
    drawLines=function(dragging)
        drawnX,drawnY=offsetX,offsetY
        local group=root.maps[root.index]
        local list={}
        if group.routes and #group.routes>0 then
            local r,g,b=ns.Theme.Color("accent")
            list[1]={paths=group.routes,color={r,g,b},alpha=1}
        end
        if group.heat and #group.heat>0 or group.sources then
            local look=rawget(root,"look") or {}
            heatLayer={kind="cells",whole=true,heat=group.heat,sources=group.sources,cells=group.cells,bins=group.bins,mean=group.mean,max=group.heatMax,unit=group.unit,
                layer={kind="cells"},alpha=1,form=look.form,ramp=look.heat or ns.WorkspaceHeat.PALETTES[1].colors}
            list[#list+1]=heatLayer
        end
        local chosen=rawget(root,"look") or {}
        local first=true
        for _,layer in ipairs(group.layers or {}) do
            list[#list+1]=layer
            if layer.kind=="cells" then
                -- the colours of the element are those of its first field of amounts
                layer.ownRamp=layer.ownRamp or layer.ramp
                layer.ramp=first and chosen.heat or layer.ownRamp
                layer.form=chosen.form
                first=false
            end
        end
        if group.spots then list[#list+1]=group.spots; group.spots.color={ns.Theme.Color("accent")} end
        root:paintDetail()
        if not drawer then
            if #list==0 then return end
            drawer=ns.WorkspaceMapDraw.create(map,viewport,root,t,formatHeat)
            root.drawer=drawer
        end
        drawer:draw(list,{width=width*zoom,height=height*zoom,vw=vw,vh=vh,left=offsetX,top=offsetY,keep=keep,dragging=dragging,
            thick=M.routeThickness(vw,vh,map),clock=rawget(root,"clock")})
        if not rawget(root,"clock") then declutter() end
        if rawget(root,"onDrawn") then root.onDrawn() end
    end
    -- QA-079: what the colours of the grid mean. Same colours and scale as the cells.
    local STEPS=24
    local function drawHeatLegend(group,w,h)
        local heat=group and group.heat
        if group and group.sources then heat={}; for i,s in ipairs(group.sources) do heat[i]=s.cell end end
        if not heat or #heat==0 or w<110 or h<70 or group.heatMax<=0 then
            if heatLegend then heatLegend:Hide() end
            return
        end
        local low,high=math.huge,-math.huge
        for _,cell in ipairs(heat) do low,high=math.min(low,cell.value),math.max(high,cell.value) end
        if not heatLegend then
            heatLegend=CreateFrame("Frame",nil,root)
            heatLegend.bg=heatLegend:CreateTexture(nil,"BACKGROUND")
            heatLegend.bg:SetAllPoints(heatLegend)
            heatLegend.bg:SetColorTexture(0,0,0,0.6)
            for i=1,STEPS do heatLegend[i]=heatLegend:CreateTexture(nil,"ARTWORK") end
            heatLegend.text=ns.WorkspaceChrome.text(heatLegend,"meta","text")
            heatLegend.text:SetPoint("BOTTOMLEFT",heatLegend,"BOTTOMLEFT",5,3)
            heatLegend.text:SetWordWrap(false)
            root.heatLegend=heatLegend
        end
        if heatLegend.SetFrameLevel and viewport.GetFrameLevel then heatLegend:SetFrameLevel(viewport:GetFrameLevel()+6) end
        local function text(v) return formatHeat and formatHeat(group.unit,v) or ns.Locale.number(v) end
        heatLegend.text:SetText(t("HEAT_SCALE",text(low),text(high)))
        local width=math.min(w-8,math.max(96,(heatLegend.text.GetStringWidth and heatLegend.text:GetStringWidth() or 96)+10))
        heatLegend.text:SetWidth(width-10)
        local look=rawget(root,"look") or {}
        local ramp=look.heat or ns.WorkspaceHeat.PALETTES[1].colors
        for i=1,STEPS do
            -- evenly spaced amounts from the lowest to the highest cell
            local value=low+(high-low)*(i-1)/(STEPS-1)
            local tex=heatLegend[i]
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT",heatLegend,"TOPLEFT",5+(i-1)*(width-10)/STEPS,-4)
            tex:SetSize((width-10)/STEPS+0.5,7)
            tex:SetColorTexture(ns.WorkspaceHeat.color(value<0 and ns.WorkspaceHeat.COLD or ramp,ns.WorkspaceHeat.weight(value,group.heatMax)))
        end
        heatLegend:ClearAllPoints()
        heatLegend:SetPoint("BOTTOMLEFT",root,"BOTTOMLEFT",4,4)
        heatLegend:SetSize(width,28)
        heatLegend:Show()
    end
    local function toggleLayer(index,off)
        local item=rawget(root,"item")
        if type(item)~="table" then return end
        item.mapOff=type(item.mapOff)=="table" and item.mapOff or {}
        item.mapOff[index]=off
        local layers=root.maps[root.index].layers
        for _,layer in ipairs(layers) do if layer.index==index then layer.off=off end end
        upright(function()
            drawLines()
            drawer:legend(layers,root.w,root.h,23,root.toggleLayer)
        end)
    end
    root.toggleLayer=toggleLayer
    -- R4-254: what a companion of the map needs (UI/WorkspaceMapDeck.lua)
    function root:geometry() return {width=(width or 0)*zoom,height=(height or 0)*zoom,vw=vw,vh=vh,left=offsetX,top=offsetY,zoom=zoom} end
    function root:repaint() if width and self.maps and self.maps[self.index] then upright(function() drawLines() end) end end
    -- brings a place of the map (0..1) into the middle; nothing is stored
    function root:center(x,y)
        if cut or dragX or not width then return end
        upright(function() move(vw/2-x*width*zoom,vh/2-y*height*zoom,true) end)
    end
    -- another part of the map for a while, without keeping it: zoom and the place (0..1) in the middle
    function root:aim(value,x,y)
        if cut or dragX or not width then return end
        upright(function()
            zoom=math.max(root.minZoom(),math.min(root.maxZoom(),value))
            paint()
            move(vw/2-x*width*zoom,vh/2-y*height*zoom,true)
        end)
    end
    -- the map glides after a place (0..1) while it is played back
    function root:follow(x,y,dt)
        if cut or dragX or not width then return end
        local left,top=vw/2-x*width*zoom,vh/2-y*height*zoom
        local f=dt and math.min(1,dt*3) or 1
        local dx,dy=left-offsetX,top-offsetY
        if math.abs(dx)<0.5 and math.abs(dy)<0.5 then return end
        move(offsetX+dx*f,offsetY+dy*f)
    end
    root.canvas,root.viewport=map,viewport
    paint=function()
        local group=root.maps[root.index]
        local art=rawget(root,"art")
        local width,height=width*zoom,height*zoom
        map:SetSize(width,height)
        hitFrames={}
        floor:SetShown(not cut)
        local tiles=art and not cut and art.tiles or {}
        for i,list in ipairs(tiles) do
            local tex=textures[i]
            if not tex then tex=map:CreateTexture(nil,"ARTWORK",nil,-8); textures[i]=tex end
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT",map,"TOPLEFT",list.x*width,-list.y*height)
            tex:SetSize(list.w*width,list.h*height)
            tex:SetTexture(list.id)
            tex:SetTexCoord(0,list.u,0,list.v)
            toned(tex)
            tex:Show()
        end
        for i=#tiles+1,#textures do textures[i]:Hide() end
        local fog=art and not cut and art.explored or {}
        for i,list in ipairs(fog) do
            local tex=explored[i]
            if not tex then tex=map:CreateTexture(nil,"ARTWORK",nil,1); explored[i]=tex end
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT",map,"TOPLEFT",list.x*width,-list.y*height)
            tex:SetSize(list.w*width,list.h*height)
            local found
            if list.l then found=tex:SetTexture(list.id,nil,nil,"TRILINEAR") else tex:SetTexture(list.id) end
            tex:SetTexCoord(list.l or 0,list.u,list.t or 0,list.v)
            toned(tex,list.tint)
            tex:SetShown(found~=false)      -- a file the game does not find would be a green square
        end
        for i=#fog+1,#explored do explored[i]:Hide() end
        -- R4-25: the cut as strips of about 2 px, each showing exactly its part of the map art
        local base,over={},{}
        if cut and art then
            base,over=F.pieces(cut,art.tiles,art.explored,math.max(8,math.min(240,math.floor(vh/2))))
        end
        local function strips(pool,list,sub)
            for i,piece in ipairs(list) do
                local tex=pool[i]
                if not tex then tex=map:CreateTexture(nil,"ARTWORK",nil,sub); pool[i]=tex end
                tex:ClearAllPoints()
                tex:SetPoint("TOPLEFT",map,"TOPLEFT",piece.x*width,-piece.y*height)
                tex:SetSize(math.max(0.01,piece.w*width),math.max(0.01,piece.h*height))
                tex:SetTexture(piece.id)
                tex:SetTexCoord(piece.l,piece.r,piece.t,piece.b)
                toned(tex)
                tex:Show()
            end
            for i=#list+1,#pool do pool[i]:Hide() end
        end
        strips(cutBase,base,0)
        strips(cutOver,over,1)
        for i,p in ipairs(group.points) do
            local dot=markers[i]
            if not dot then dot=marker(); markers[i]=dot end
            dot.count=p.count
            local size=math.min(14,4+math.sqrt(p.count),width,height)
            dot:ClearAllPoints()
            local x=math.max(0,math.min(width-size,p.x*width-size/2))
            local y=math.max(0,math.min(height-size,p.y*height-size/2))
            dot:SetPoint("TOPLEFT",map,"TOPLEFT",x,-y)
            dot:SetSize(size,size)
            if keep(p.x,p.y) then hit(dot,x,y,size,size); dot:Show() else dot:Hide() end
        end
        for i=#group.points+1,#markers do markers[i]:Hide() end
        showHeatHover(group.heat~=nil and #group.heat>0 or group.sources~=nil or group.layers~=nil or group.routes~=nil and #group.routes>0)
        drawLayer(group.layer,width,height)
        drawReadings(moneyLabels,group.coins,width,height,true)
        drawReadings(combatLabels,group.fights,width,height,false)
        declutter()
    end

    -- R4-23: in fill mode the header lies on a dark strip over the map
    -- R4-190: name, 1:1 and legend are parts of the element (Workspace/Parts.lua). card gives part(id) -> arrangement, box.
    local function place(id) if rawget(root,"part") then return root.part(id) end end
    local function stands(id) local e=place(id); return not e or e.attached==true and not e.hide end
    local function seat(frame,id,level)
        local e,b=place(id)
        if not e then return end
        if e.hide then frame:Hide(); return end
        if e.own and b then
            if frame.SetParent then frame:SetParent(b) end
            frame:ClearAllPoints(); frame:SetAllPoints(b)
        elseif frame.SetParent and rawget(frame,"seated") then frame:SetParent(root) end
        frame.seated=e.own or nil
        return e.own
    end
    function root:seatParts()
        if not rawget(self,"part") then return end
        local e=place("mapName")
        if rawget(self,"nameLine") then
            local shown=self.nameLine=="selector" and selector or name
            if e and not e.hide then shown:Show() end
            seat(shown,"mapName")
        end
        if reset and rawget(self,"resetShown") then reset:Show(); seat(reset,"mapReset") end
        for _,legend in ipairs({heatLegend or false,drawer and rawget(drawer,"legendFrame") or false}) do
            if legend and (legend:IsShown() or rawget(legend,"partHidden")) then
                local l,b=place("mapLegend")
                legend.partHidden=l and l.hide or nil
                legend:SetShown(not (l and l.hide))
                if l and l.own then
                    -- the legend keeps its size, its place is free
                    legend:ClearAllPoints(); legend:SetPoint("BOTTOMLEFT",b,"BOTTOMLEFT",0,0)
                end
            end
        end
    end
    function root:layoutHeader(on,w)
        on=on and (stands("mapName") or stands("mapReset"))
        if on then
            if not header then
                header=CreateFrame("Frame",nil,root)
                header.bg=header:CreateTexture(nil,"BACKGROUND")
                header.bg:SetAllPoints(header)
                header.bg:SetColorTexture(0,0,0,0.55)
            end
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT",root,"TOPLEFT",0,0)
            header:SetSize(math.max(1,w),22)
            local level=(viewport.GetFrameLevel and viewport:GetFrameLevel() or 1)+6
            if header.SetFrameLevel then header:SetFrameLevel(level) end
            if reset and reset.SetFrameLevel then reset:SetFrameLevel(level+1) end
            if selector.SetFrameLevel then selector:SetFrameLevel(level+1) end
            if name.SetParent then name:SetParent(header) end
            header:Show()
        else
            if header then header:Hide() end
            if name.SetParent then name:SetParent(root) end
        end
    end

    function root:update(groups,item,w,h)
        local changedItem=rawget(self,"item")~=item
        local saved=not events and M.viewOf(item)
        if saved and type(saved.map)=="number" then self.mapID=saved.map
        elseif changedItem then self.mapID=nil end
        self.allMaps=groups
        local cutMap,cutShape
        if not events and rawget(self,"recut")~=item then cutMap,cutShape=M.cutOf(item) end
        local W,Art=ns.WorkspaceWorldMap,ns.WorkspaceMapArt
        local area=(rawget(self,"look") or {}).area
        -- R4-257: with OpenMap every map is all of Azeroth, opened at its zone. Dungeons keep their own maps.
        local free=not events and not cutMap and rawget(self,"recut")~=item and type(item)=="table" and Art.seamless()
        self.picks=free or nil
        local start,startKey
        if free then
            local first=groups[1]
            local id=saved and saved.map or area~="world" and first and first.id or nil
            if id and not W.rect(id) then free=false
            elseif saved and saved.map==W.ID and saved.z then startKey="saved"
            elseif saved and saved.zones then
                startKey="zones "..table.concat(saved.zones,",")
                for _,zone in ipairs(saved.zones) do
                    local r=W.rect(zone)
                    if r then
                        start=start or {1,0,1,0}
                        start={math.min(start[1],r[1]),math.max(start[2],r[2]),math.min(start[3],r[3]),math.max(start[4],r[4])}
                    end
                end
            elseif id and id~=W.ID then startKey,start="zone "..id,W.rect(id)
            else startKey="data" end
        end
        self.seam=free or false
        if free then
            groups={W.group(groups,saved and saved.zones)}
            self.mapID=W.ID
        end
        -- QA-140: a chosen map without data yet is shown empty instead of another one
        if not cutMap and not free and saved and type(saved.map)=="number" then
            local found=false
            for _,group in ipairs(groups) do if group.id==saved.map then found=true end end
            if saved.map==ns.WorkspaceWorldMap.ID then found=true end
            if not found then
                local list={{id=saved.map,points={},routes={}}}
                for _,group in ipairs(groups) do list[#list+1]=group end
                groups=list
            end
        end
        local world=not events and not free and W.group(groups,saved and saved.zones)
        if world and (#world.members>0 or area=="world") then
            -- last in the list: the zone the player is in stays the first map
            local list={}
            for _,group in ipairs(groups) do if group.id~=W.ID then list[#list+1]=group end end
            list[#list+1]=world
            groups=list
            if area=="world" and not rawget(self,"mapID") then self.mapID=W.ID end
        end
        if cutMap then
            local own
            for _,group in ipairs(groups) do if group.id==cutMap then own=group end end
            groups={own or {id=cutMap,points={},routes={}}}
        end
        self.maps,self.item,self.w,self.h=groups,item,w,h
        if #groups==0 or w<12 or h<12 then self:Hide(); return nil end
        local index=1
        for i,group in ipairs(groups) do if group.id==rawget(self,"mapID") then index=i; break end end
        local group=groups[index]
        if group.load then group:load() end
        self.index,self.mapID,self.world=index,group.id,group.world
        local wasFill=fill
        fill=not events and not cutMap and rawget(self,"recut")~=item and (free or M.fitOf(item)=="fill")
        local artID=free and startKey or group.id
        local restore=changedItem or rawget(self,"artID")~=artID or wasFill~=fill or cut~=cutShape
        if restore then
            zoom,offsetX,offsetY=1,0,0
            dragX=nil
            if glide then self:endGlide() end
            viewport:SetScript("OnUpdate",nil)
        end
        local newMap=rawget(self,"artID")~=artID
        local now=GetTime and GetTime() or os.clock()
        if newMap or not rawget(self,"art") and now>=(rawget(self,"artRetryAt") or 0) then
            self.artID=artID
            self.art=M.tiles(C_Map,group.id)
            self.artRetryAt=now+2
            self.mapName=mapName(group.id,t)
            restore=restore or self.art~=nil
        end
        local art=rawget(self,"art")
        if art then
            if group.world then art.explored={}
            else
                local own,seen=M.overlays(C_MapExplorationInfo,group.id,art),M.mirrored[group.id]
                art.explored=M.openTiles(group.id,art) or seen and #seen>=#own and seen or own
            end
        end
        cut=art and cutShape or nil
        if cut then
            -- R4-25: only the outline, as large as the element allows, without header and zoom
            if cutter then cutter:Hide() end
            if reset then reset:Hide() end
            selector:Hide(); name:Hide(); paintRim(false)
            if globe then globe:Hide() end
            self:layoutHeader(false,w)
            local x0,y0,x1,y1=F.bounds(cut)
            local bw,bh=(x1-x0)*art.ratio,y1-y0
            local s=math.min(w/bw,h/bh)
            width,height=s*art.ratio,s
            vw,vh=bw*s,bh*s
            viewport:ClearAllPoints()
            viewport:SetPoint("TOPLEFT",root,"TOPLEFT",(w-vw)/2,-(h-vh)/2)
            viewport:SetSize(vw,vh)
            zoom=1
            paint()
            move(-x0*width,-y0*height,true)
            if drawer then drawer:hideLegend() end
            drawHeatLegend(nil)
            self:Show()
            return true
        end
        local showReset=reset and w>=(free and 200 or 115) and h>=55
        local resetWidth=32
        if reset then
            reset:SetShown(showReset and true or false); self.resetShown=showReset and true or nil
            reset:SetLabel(free and t("MAP_OVERVIEW") or "1:1")
            resetWidth=free and math.ceil(ns.WorkspaceRoom.width(reset.label))+16 or 32
            reset:ClearAllPoints(); reset:SetSize(resetWidth,20); reset:SetPoint("TOPRIGHT",root,"TOPRIGHT",0,0)
        end
        local hasWorld
        for _,g in ipairs(groups) do hasWorld=hasWorld or g.world and #groups>1 end
        local showGlobe=globe and showReset and hasWorld and not self.picks and w>=230 and stands("mapReset")
        if globe then
            globe:SetShown(showGlobe and true or false)
            globe:ClearAllPoints(); globe:SetPoint("TOPRIGHT",root,"TOPRIGHT",-36,0)
            globe:SetLabel(t(group.world and "MAP_GLOBE_BACK" or "MAP_GLOBE"))
        end
        if globe and globe.SetFrameLevel and viewport.GetFrameLevel then globe:SetFrameLevel(viewport:GetFrameLevel()+7) end
        local lead=rawget(self,"lead") or 0
        local headerWidth=w-lead-(showReset and resetWidth+6 or 0)-(showGlobe and 64 or 0)
        name:ClearAllPoints()
        name:SetPoint("TOPLEFT",root,"TOPLEFT",lead,0)
        name:SetWidth(headerWidth)
        if (#groups>1 or self.picks) and w>=60 and h>=55 then
            self.nameLine="selector"
            local label=self.mapName
            local zones=free and saved and saved.zones
            if free then label=zones and (#zones==1 and mapName(zones[1],t) or t("MAP_ZONES_N",#zones)) or t("MAP_ALL_ZONES") end
            selector:SetLabel(t("MAP_CYCLE",label))
            -- the button is as wide as its name, nothing is cut off
            local wide=math.ceil(ns.WorkspaceRoom.width(selector.label))+20
            if wide>headerWidth then selector:SetLabel(label) end
            selector:ClearAllPoints(); selector:SetPoint("TOPLEFT",root,"TOPLEFT",lead,0)
            selector:SetSize(math.max(60,math.min(wide,headerWidth)),20)
            selector:Show()
            name:Hide()
        elseif #groups==1 and h>=55 then
            selector:Hide(); name:SetText(self.mapName); name:Show(); self.nameLine="name"
        else
            selector:Hide(); name:Hide(); self.nameLine=nil
        end
        local ratio=art and art.ratio or 1.5
        local previousWidth,previousHeight=width,height
        local previousVw,previousVh=vw,vh
        if fill then
            -- the map covers the element; name and 1:1 lie on a dark strip above the map
            vw,vh=w,h
            width=math.max(w,h*ratio)
            height=width/ratio
            viewport:ClearAllPoints()
            viewport:SetPoint("TOPLEFT",root,"TOPLEFT",0,0)
            viewport:SetSize(vw,vh)
        else
            local top=h>=55 and (stands("mapName") or stands("mapReset")) and 23 or 0
            width=math.min(w,(h-top)*ratio)
            height=width/ratio
            vw,vh=width,height
            viewport:ClearAllPoints()
            viewport:SetPoint("TOPLEFT",root,"TOPLEFT",(w-width)/2,-top-(h-top-height)/2)
            viewport:SetSize(width,height)
        end
        self:layoutHeader(fill,w)
        local saved=M.viewOf(item)
        if restore and free and startKey~="saved" then
            -- the chosen zones, the zone of the player or everything there is to see
            local r,part=start,0.96
            if not r then
                local ax,bx,ay,by=M.extent(group)
                if ax then r,part={ax,bx,ay,by},0.72 else local here=M.playerMap(); r=here and W.rect(here) or {0,1,0,1} end
            end
            local old=saved and saved.map~=W.ID and saved.z and start
            if old then
                -- a part of a single zone kept from before: the same part on the map of Azeroth
                local own=math.max(w,h*1.5)*saved.z
                local wide=(start[2]-start[1])*vw/own
                r={start[1]+(saved.x or 0)*(start[2]-start[1]),0,start[3]+(saved.y or 0)*(start[4]-start[3]),0}
                r[2],r[4]=r[1]+wide,r[3]+wide*(vh/vw)*(width/height); part=1
            end
            local wide,tall=math.max(r[2]-r[1],0.012)*width,math.max(r[4]-r[3],0.012)*height
            zoom=math.max(1,math.min(self.maxZoom(),math.min(vw*part/wide,vh*part/tall)))
            paint()
            move(vw/2-(r[1]+r[2])/2*width*zoom,vh/2-(r[3]+r[4])/2*height*zoom,true)
        elseif restore and fill and saved and saved.map==group.id then
            zoom=math.max(self.minZoom(),math.min(self.maxZoom(),tonumber(saved.z) or 1))
            paint()
            move(-(tonumber(saved.x) or 0)*width*zoom,-(tonumber(saved.y) or 0)*height*zoom,true)
        elseif restore and fill and art and not events and M.extent(group) then
            -- R4-250: a map opens where something is, not on the empty sea around it
            local ax,bx,ay,by=M.extent(group)
            local wide,tall=math.max(bx-ax,0.02)*width,math.max(by-ay,0.02)*height
            zoom=math.max(1,math.min(group.world and 14 or 3,vw*0.72/wide,vh*0.72/tall))
            paint()
            move(vw/2-(ax+bx)/2*width*zoom,vh/2-(ay+by)/2*height*zoom,true)
        else
            paint()
            -- owner 13.12.2026: the part in the middle stays in the middle when the element changes its
            -- size, and a cropped map is cut evenly on both sides instead of only at the bottom right
            local left,top=(vw-width)/2,(vh-height)/2
            if previousWidth and previousWidth>0 and previousHeight and previousHeight>0 and not restore then
                left=vw/2-((previousVw or 0)/2-offsetX)*width/previousWidth
                top=vh/2-((previousVh or 0)/2-offsetY)*height/previousHeight
            end
            move(left,top,true)
        end
        drawHeatLegend(group,w,h)
        paintRim(vw>=80 and vh>=60)
        if drawer then
            if group.layers then drawer:legend(group.layers,w,h,23,toggleLayer) else drawer:hideLegend() end
        end
        self:seatParts()
        self:Show()
        return art~=nil
    end
    -- R4-142: outline of the cut in pixels of this frame, or nil; a line along it as the frame of the element
    function root:outline()
        if not cut or not width then return nil end
        local out={}
        local left,top=(self.w-vw)/2,(self.h-vh)/2
        for i=1,#cut,2 do out[i],out[i+1]=left+cut[i]*width+offsetX,top+cut[i+1]*height+offsetY end
        return out
    end
    local frameLines
    function root:frameLine(thick,r,g,b)
        local points=thick and self:outline()
        if not points then if frameLines then frameLines:Hide() end return end
        if not frameLines then
            frameLines=CreateFrame("Frame",nil,root)
            frameLines:SetAllPoints(root)
            frameLines.pool={}
        end
        if frameLines.SetFrameLevel and viewport.GetFrameLevel then frameLines:SetFrameLevel(viewport:GetFrameLevel()+5) end
        ns.UI.Standalone.DrawOutline(frameLines,frameLines.pool,points,thick,r,g,b,1,"OVERLAY")
        frameLines:Show()
    end
    -- R4-25 (owner 13.12.2026): scissors. Hold the left button and draw the outline; on release the
    -- outline (map coordinates) goes to done(mapID,cut). A right click cancels.
    function root:canCut()
        return not events and not cut and (rawget(self,"recut")==self.item or not M.cutOf(self.item))
            and type(interactive)=="function" and self:IsShown()
            and rawget(self,"art")~=nil and type(IsMouseButtonDown)=="function"
    end
    -- area: one click takes the outline of the named area under the mouse instead of a drawn line
    function root:startCut(done,area)
        if not self:canCut() then return false end
        if not cutter then
            cutter=CreateFrame("Frame",nil,viewport)
            cutter:SetAllPoints(viewport)
            cutter.shade=cutter:CreateTexture(nil,"BACKGROUND")
            cutter.shade:SetAllPoints(cutter)
            cutter.shade:SetColorTexture(0,0,0,0.3)
            cutter.hint=ns.WorkspaceChrome.text(cutter,"meta","text")
            cutter.hint:SetPoint("TOPLEFT",cutter,"TOPLEFT",6,-6)
            cutter.hint:SetPoint("TOPRIGHT",cutter,"TOPRIGHT",-6,-6)
            cutter.lines={}
        end
        if cutter.SetFrameLevel and viewport.GetFrameLevel then cutter:SetFrameLevel(viewport:GetFrameLevel()+20) end
        cutter.hint:SetText(t(area and "MAP_AREA_HINT" or "MAP_CUT_HINT"))
        local points,used,closed={},0,false
        local function finish(ok)
            if closed then return end
            closed=true
            cutter:SetScript("OnUpdate",nil)
            cutter:Hide()
            for _,l in ipairs(cutter.lines) do l:Hide() end
            local id=rawget(root,"mapID")
            local valid
            if ok and #points>=F.MIN_POINTS*2 then
                local outline={}
                for i=1,#points,2 do
                    outline[#outline+1]=math.max(0,math.min(1,(points[i]-offsetX)/(width*zoom)))
                    outline[#outline+1]=math.max(0,math.min(1,(points[i+1]-offsetY)/(height*zoom)))
                end
                -- on the map of Azeroth the outline belongs to the zone in its middle
                if root.world then
                    local cx,cy=0,0
                    for i=1,#outline,2 do cx,cy=cx+outline[i],cy+outline[i+1] end
                    local zone,_,_,r=ns.WorkspaceMapArt.zoneAt(cx*2/#outline,cy*2/#outline)
                    if zone then
                        id=zone
                        for i=1,#outline,2 do
                            outline[i]=math.max(0,math.min(1,(outline[i]-r[1])/(r[2]-r[1])))
                            outline[i+1]=math.max(0,math.min(1,(outline[i+1]-r[3])/(r[4]-r[3])))
                        end
                    end
                end
                valid=F.valid(F.simplify(outline))
                if valid and id==rawget(root,"mapID") and F.area(valid)*width*zoom*height*zoom<400 then valid=nil end
            end
            local ended=rawget(root,"cutEnded"); if ended then ended() end
            if valid then done(id,valid) end
        end
        local function add(x,y)
            local n=#points
            if n>=2 then
                local dx,dy=x-points[n-1],y-points[n]
                if dx*dx+dy*dy<9 or n>=2400 then return end
                used=used+1
                local l=cutter.lines[used]
                if not l then
                    l=cutter:CreateLine(nil,"OVERLAY")
                    l:SetThickness(2)
                    l:SetColorTexture(ns.Theme.Color("accent"))
                    cutter.lines[used]=l
                end
                l:SetStartPoint("TOPLEFT",cutter,points[n-1],-points[n])
                l:SetEndPoint("TOPLEFT",cutter,x,-y)
                l:Show()
            end
            points[n+1]=x; points[n+2]=y
        end
        local function place(x,y) return (x-offsetX)/(width*zoom),(y-offsetY)/(height*zoom) end
        local function trace(x,y)
            local clock=type(debugprofilestop)=="function" and debugprofilestop
            local stop
            local mapID=rawget(root,"mapID")
            if root.world then local zone,zx,zy=ns.WorkspaceMapArt.zoneAt(x,y); if zone then mapID,x,y=zone,zx,zy end end
            local work=coroutine.create(function()
                return M.areaOutline(mapID,x,y,function() if clock and clock()>=stop then coroutine.yield() end end)
            end)
            local function step()
                stop=clock and clock()+4
                local ok,outline,name=coroutine.resume(work)
                if ok and coroutine.status(work)~="dead" then cutter.hint:SetText(t("MAP_AREA_BUSY")); return end
                cutter:SetScript("OnUpdate",cutter.look)
                if ok and outline then finish(false); done(mapID,outline,name)
                else cutter.hint:SetText(t("MAP_AREA_NONE")); cutter.tracing=false end
            end
            cutter.tracing=true
            cutter:SetScript("OnUpdate",step)
            step()
        end
        cutter.tracing=false
        if area then
            local elapsed,shown=0,nil
            cutter.look=function(_,dt)
                elapsed=elapsed+(tonumber(dt) or 0)
                if elapsed<0.1 then return end
                elapsed=0
                local x,y=cursor()
                local name
                if inside(x,y) then
                    local id,px,py=rawget(root,"mapID"),place(x,y)
                    if root.world then local zone,zx,zy=ns.WorkspaceMapArt.zoneAt(px,py); if zone then id,px,py=zone,zx,zy end end
                    name=M.areaAt(id,px,py)
                end
                if name~=shown then shown=name; cutter.hint:SetText(name and t("MAP_AREA_TAKE",name) or t("MAP_AREA_HINT")) end
            end
            cutter:SetScript("OnUpdate",cutter.look)
        end
        cutter:EnableMouse(true)
        cutter:EnableMouseWheel(true)
        cutter:SetScript("OnMouseWheel",function(_,delta)
            if #points>0 or cutter.tracing then return end
            local x,y=cursor()
            if inside(x,y) then applyZoom(math.max(root.minZoom(),math.min(root.maxZoom(),zoom*2^(delta/2))),x,y) end
        end)
        cutter:SetScript("OnMouseDown",function(_,button)
            if button~="LeftButton" then finish(false); return end
            local x,y=cursor()
            if not inside(x,y) then return end
            if area then if not cutter.tracing then trace(place(x,y)) end return end
            add(x,y)
            cutter:SetScript("OnUpdate",function()
                local cx,cy=cursor()
                if cx then add(math.max(0,math.min(vw,cx)),math.max(0,math.min(vh,cy))) end
                if not IsMouseButtonDown("LeftButton") then finish(true) end
            end)
        end)
        cutter:SetScript("OnMouseUp",function(_,button)
            if button=="LeftButton" and #points>0 then finish(true) end
        end)
        cutter:SetScript("OnHide",function() finish(false) end)
        cutter:Show()
        return true
    end
    function root:cutting() return cutter~=nil and cutter:IsShown() end
    return root
end

