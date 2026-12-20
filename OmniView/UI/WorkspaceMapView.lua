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

function M.heatCell(group,x,y)
    local n=group and group.cells
    if not n or not (x and y and x>=0 and x<=1 and y>=0 and y<=1) then return nil end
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
        left=math.max(math.min(0,vw-width*zoom),math.min(0,left))
        top=math.max(math.min(0,vh-height*zoom),math.min(0,top))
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
        local function r3(v) return math.floor(v*1000+0.5)/1000 end
        local old=type(item.mapView)=="table" and item.mapView or {}
        item.mapView={fit=old.fit,map=rawget(root,"mapID"),z=r3(zoom),x=r3(-offsetX/(width*zoom)),y=r3(-offsetY/(height*zoom))}
    end
    local function stopDrag()
        if dragX then dragX=nil; upright(function() drawLines() end); save() end
        viewport:SetScript("OnUpdate",nil)
    end
    viewport:SetScript("OnHide",stopDrag)

    local function applyZoom(value,x,y)
        if value==zoom then return end
        local ratio=value/zoom
        local left,top=x-(x-offsetX)*ratio,y-(y-offsetY)*ratio
        zoom=value
        upright(function() paint(); move(left,top,true) end)
        save()
    end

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
            applyZoom(math.max(1,math.min(4,zoom*2^(delta/2))),x,y)
        end)
        frame:SetScript("OnMouseDown",function(_,button)
            -- without editor events the left button pans as well (card on the board or the HUD)
            local held=button=="MiddleButton" and "MiddleButton" or (button=="LeftButton" and not events and "LeftButton")
            if cut or not held or not IsMouseButtonDown then return end
            if width*zoom<=vw+0.5 and height*zoom<=vh+0.5 then return end
            local x,y=cursor()
            if not inside(x,y) then return end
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
                        cell=tip and tip.key or group.heat and M.heatCell(group,(x-offsetX)/(width*zoom),(y-offsetY)/(height*zoom))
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
        reset=ns.Theme.CreateButton(root,"1:1",32,20,"default",function() applyZoom(1,0,0) end)
        reset:SetPoint("TOPRIGHT",root,"TOPRIGHT",0,0)
        ns.Theme.SetTip(reset,function() return t("MAP_NAVIGATION") end,"ANCHOR_TOP")
    end
    function root:chooseMap(id)
        self.mapID=id
        -- QA-140: the chosen map stays with the element
        local item=rawget(self,"item")
        if not events and type(item)=="table" and not M.cutOf(item) then
            local old=type(item.mapView)=="table" and item.mapView or {}
            item.mapView={fit=old.fit,map=id}
        end
        upright(function() self:update(rawget(self,"allMaps") or self.maps,self.item,self.w,self.h) end)
    end
    -- QA-079/080: all areas with data in one list instead of stepping through them
    local selector
    selector=ns.Theme.CreateButton(root,"",180,20,"default",function()
        local list={}
        for i,group in ipairs(root.maps) do
            local id,count=group.id,tonumber(group.count)
            list[i]={(i==root.index and "» " or "   ")..mapName(id,t)..(count and count>0 and "  ("..ns.Locale.number(count)..")" or ""),
                function() root:chooseMap(id) end}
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
        return ns.UI.Standalone.BoardPopup(selector,entries)
    end)
    ns.Theme.SetTip(selector,function() return t("MAP_CHOOSE") end,"ANCHOR_TOP")
    selector:SetPoint("TOPLEFT",root,"TOPLEFT",0,0)
    local name=ns.WorkspaceChrome.text(root,"meta","muted")
    name:SetPoint("TOPLEFT",root,"TOPLEFT",0,0)
    name:SetWordWrap(false)
    root.resetButton,root.selector,root.nameText=reset,selector,name
    local textures,markers,pins,edges,explored={},{},{},{},{}
    local heatTiles={}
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
        texture:SetColorTexture(ns.Theme.Color("accent"))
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
        for _,layer in ipairs(group.layers or {}) do list[#list+1]=layer end
        if not drawer then
            if #list==0 then return end
            drawer=ns.WorkspaceMapDraw.create(map,viewport,root,t,formatHeat)
            root.drawer=drawer
        end
        drawer:draw(list,{width=width*zoom,height=height*zoom,vw=vw,vh=vh,left=offsetX,top=offsetY,keep=keep,dragging=dragging,
            thick=M.routeThickness(vw,vh,map)})
        declutter()
    end
    -- QA-079: what the colours of the grid mean. Same colours and scale as the cells.
    local function heatColor(value,weight)
        if value<0 then return 0.18,0.6,1,0.22+0.65*weight end
        if value>0 then return 1,0.7-0.5*weight,0.12,0.22+0.65*weight end
        return 0.7,0.7,0.7,0.3
    end
    local function drawHeatLegend(group,w,h)
        local heat=group and group.heat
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
            for i=1,8 do heatLegend[i]=heatLegend:CreateTexture(nil,"ARTWORK") end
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
        for i=1,8 do
            -- evenly spaced amounts from the lowest to the highest cell
            local value=low+(high-low)*(i-1)/7
            local tex=heatLegend[i]
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT",heatLegend,"TOPLEFT",5+(i-1)*(width-10)/8,-4)
            tex:SetSize((width-10)/8,7)
            tex:SetColorTexture(heatColor(value,math.sqrt(math.abs(value)/group.heatMax)))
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
            if not tex then tex=map:CreateTexture(nil,"ARTWORK"); textures[i]=tex end
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT",map,"TOPLEFT",list.x*width,-list.y*height)
            tex:SetSize(list.w*width,list.h*height)
            tex:SetTexture(list.id)
            tex:SetTexCoord(0,list.u,0,list.v)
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
            tex:SetTexture(list.id)
            tex:SetTexCoord(0,list.u,0,list.v)
            local c=list.tint
            tex:SetVertexColor(c and c[1] or 1,c and c[2] or 1,c and c[3] or 1,c and c[4] or 1)
            tex:Show()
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
        local heat=group.heat or {}
        showHeatHover(#heat>0 or group.layers~=nil or group.routes~=nil and #group.routes>0)
        for i,cell in ipairs(heat) do
            local tile=heatTiles[i]
            if not tile then
                tile=map:CreateTexture(nil,"ARTWORK",nil,2)
                heatTiles[i]=tile
            end
            local weight=group.heatMax>0 and math.sqrt(math.abs(cell.value)/group.heatMax) or 0
            tile:ClearAllPoints()
            tile:SetPoint("TOPLEFT",map,"TOPLEFT",cell.col*width/group.cells,-cell.row*height/group.cells)
            tile:SetSize(width/group.cells,height/group.cells)
            tile:SetColorTexture(heatColor(cell.value,weight))
            tile:SetShown(keep((cell.col+0.5)/group.cells,(cell.row+0.5)/group.cells))
        end
        for i=#heat+1,#heatTiles do heatTiles[i]:Hide() end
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
        -- QA-140: a chosen map without data yet is shown empty instead of another one
        if not cutMap and saved and type(saved.map)=="number" then
            local found=false
            for _,group in ipairs(groups) do if group.id==saved.map then found=true end end
            if not found then
                local list={{id=saved.map,points={},routes={}}}
                for _,group in ipairs(groups) do list[#list+1]=group end
                groups=list
            end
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
        self.index,self.mapID=index,group.id
        local wasFill=fill
        fill=not events and not cutMap and rawget(self,"recut")~=item and M.fitOf(item)=="fill"
        local restore=changedItem or rawget(self,"artID")~=group.id or wasFill~=fill or cut~=cutShape
        if restore then
            zoom,offsetX,offsetY=1,0,0
            dragX=nil
            viewport:SetScript("OnUpdate",nil)
        end
        local newMap=rawget(self,"artID")~=group.id
        local now=GetTime and GetTime() or os.clock()
        if newMap or not rawget(self,"art") and now>=(rawget(self,"artRetryAt") or 0) then
            self.artID=group.id
            self.art=M.tiles(C_Map,group.id)
            self.artRetryAt=now+2
            self.mapName=mapName(group.id,t)
            restore=restore or self.art~=nil
        end
        local art=rawget(self,"art")
        if art then
            local own,seen=M.overlays(C_MapExplorationInfo,group.id,art),M.mirrored[group.id]
            art.explored=seen and #seen>=#own and seen or own
        end
        cut=art and cutShape or nil
        if cut then
            -- R4-25: only the outline, as large as the element allows, without header and zoom
            if cutter then cutter:Hide() end
            if reset then reset:Hide() end
            selector:Hide(); name:Hide()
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
        local showReset=reset and w>=115 and h>=55
        if reset then
            reset:SetShown(showReset and true or false); self.resetShown=showReset and true or nil
            reset:ClearAllPoints(); reset:SetSize(32,20); reset:SetPoint("TOPRIGHT",root,"TOPRIGHT",0,0)
        end
        local headerWidth=w-(showReset and 38 or 0)
        name:ClearAllPoints()
        name:SetPoint("TOPLEFT",root,"TOPLEFT",0,0)
        name:SetWidth(headerWidth)
        if #groups>1 and w>=60 and h>=55 then
            selector:ClearAllPoints(); selector:SetPoint("TOPLEFT",root,"TOPLEFT",0,0)
            selector:SetSize(math.min(180,headerWidth),20)
            self.nameLine="selector"
            selector:SetLabel(t("MAP_CYCLE",self.mapName))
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
        if restore and fill and saved and saved.map==group.id then
            zoom=math.max(1,math.min(4,tonumber(saved.z) or 1))
            paint()
            move(-(tonumber(saved.x) or 0)*width*zoom,-(tonumber(saved.y) or 0)*height*zoom,true)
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
                valid=F.valid(F.simplify(outline))
                if valid and F.area(valid)*width*zoom*height*zoom<400 then valid=nil end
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
                local name=inside(x,y) and M.areaAt(rawget(root,"mapID"),place(x,y)) or nil
                if name~=shown then shown=name; cutter.hint:SetText(name and t("MAP_AREA_TAKE",name) or t("MAP_AREA_HINT")) end
            end
            cutter:SetScript("OnUpdate",cutter.look)
        end
        cutter:EnableMouse(true)
        cutter:EnableMouseWheel(true)
        cutter:SetScript("OnMouseWheel",function(_,delta)
            if #points>0 or cutter.tracing then return end
            local x,y=cursor()
            if inside(x,y) then applyZoom(math.max(1,math.min(4,zoom*2^(delta/2))),x,y) end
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

