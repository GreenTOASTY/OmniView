local _,ns=...
-- R4-257/R4-262 (owner 22.12.2026: "nahtlos über die gebiete schweben … überall auch nah ranzoomen können sodass die
-- minimap ansicht kommt"): the picture of Azeroth below everything a map of OmniView draws. Far out the world map of the
-- game, closer the continents, then the zone tiles and painted gaps of the player's own OpenMap, and close up the
-- minimap of the game, whose file numbers OpenMap lists. Every step covers the whole view or is left out, so no single
-- piece ever lies on the map by itself. Files are only read where the player has them, nothing in OpenMap is changed.
local A={TILES=1200,OPEN_FROM=80,CONT_FROM=1.2,YARDS=1600/3,MINI_FROM=96,MINI_FULL=440,MINI_MAX=1536,MINI_TILES=170}
ns.WorkspaceMapArt=A
local M=ns.WorkspaceMapView
local CONTINENT={[0]=1415,[1]=1414}

local function number(v) return type(v)=="number" and not (type(issecretvalue)=="function" and issecretvalue(v)) and v==v end
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local r={pcall(fn,...)}
    if r[1] then return r[2],r[3],r[4],r[5] end
end

-- where the continents and zones lie on the map of Azeroth
local parts
function A.world()
    if parts then return parts end
    local W=ns.WorkspaceWorldMap
    local art=C_Map and M.tiles(C_Map,W.ID)
    if not art then return nil end
    local out={w=art.w,h=art.h,ratio=art.ratio,continents={},zones={}}
    for kind,name in pairs({[2]="continents",[3]="zones"}) do
        for _,info in ipairs(call(C_Map.GetMapChildrenInfo,W.ID,kind,true) or {}) do
            local id=type(info)=="table" and info.mapID
            local r=number(id) and W.rect(id)
            if r then out[name][#out[name]+1]={id=id,r=r} end
        end
    end
    parts=out
    return out
end
function A.forget() parts=nil; A.scales=nil end
function A.seamless() return M.openMapOn() and A.world()~=nil end

-- The zone at a place of the map of Azeroth and the place within it.
function A.zoneAt(x,y)
    local W,world=ns.WorkspaceWorldMap,A.world()
    if not world then return nil end
    local function has(r) return r and x>=r[1] and x<=r[2] and y>=r[3] and y<=r[4] end
    local found
    for _,c in ipairs(world.continents) do
        local r=c.r
        if has(r) then
            local info=call(C_Map.GetMapInfoAtPosition,c.id,(x-r[1])/(r[2]-r[1]),(y-r[3])/(r[4]-r[3]))
            local id=type(info)=="table" and info.mapID
            if number(id) and id~=c.id and has(W.rect(id)) then found=id; break end
        end
    end
    if not found then
        local size
        for _,z in ipairs(world.zones) do
            local s=(z.r[2]-z.r[1])*(z.r[4]-z.r[3])
            if has(z.r) and (not size or s<size) then found,size=z.id,s end
        end
    end
    local r=found and W.rect(found)
    if r then return found,(x-r[1])/(r[2]-r[1]),(y-r[3])/(r[4]-r[3]),r end
end

-- Yards of the game world on the map of Azeroth: {left, per yard west to east, top, per yard north to south} for a
-- continent. The game names the two numbers of a place in an order of its own; a zone whose place is known settles it.
local function corner(map,x,y)
    if type(CreateVector2D)~="function" then return nil end
    local cont,pos=call(C_Map.GetWorldPosFromMapPos,map,CreateVector2D(x,y))
    if type(pos)~="table" then return nil end
    local a,b=pos.x,pos.y
    if type(pos.GetXY)=="function" then local ok,p,q=pcall(pos.GetXY,pos); if ok then a,b=p,q end end
    if number(a) and number(b) then return a,b,cont end
end
function A.yards(cont)
    A.scales=A.scales or {}
    local known=A.scales[cont]
    if known~=nil then return known or nil end
    A.scales[cont]=false
    local W,world=ns.WorkspaceWorldMap,A.world()
    local map=CONTINENT[cont]
    local r=map and W.rect(map)
    if not (world and r) then return nil end
    local a0,b0=corner(map,0,0)
    local a1,b1=corner(map,1,1)
    if not (a0 and a1) or a0==a1 or b0==b1 then return nil end
    -- north (first number of the game) and west (second number) of the two corners
    local function scale(n0,w0,n1,w1)
        local sx,sy=(r[2]-r[1])/(w0-w1),(r[4]-r[3])/(n0-n1)
        return {left=r[1]+w0*sx,sx=sx,top=r[3]+n0*sy,sy=sy}
    end
    local best,off
    for _,swap in ipairs({false,true}) do
        local s=swap and scale(b0,a0,b1,a1) or scale(a0,b0,a1,b1)
        local sum,n=0,0
        for _,z in ipairs(world.zones) do
            if n<6 and z.r[1]>=r[1] and z.r[2]<=r[2] and z.r[3]>=r[3] and z.r[4]<=r[4] then
                local a,b=corner(z.id,0.5,0.5)
                if a then
                    if swap then a,b=b,a end
                    n=n+1
                    sum=sum+math.abs(s.left-b*s.sx-(z.r[1]+z.r[2])/2)+math.abs(s.top-a*s.sy-(z.r[3]+z.r[4])/2)
                end
            end
        end
        if s.sx>0 and s.sy>0 and (not best or n>0 and sum/n<off) then best,off=s,n>0 and sum/n or 1 end
    end
    A.scales[cont]=best or false
    return best
end

local function smooth(v,a,b)
    local t=math.max(0,math.min(1,(v-a)/(b-a)))
    return t*t*(3-2*t)
end
A.smooth=smooth

-- how far in a map of Azeroth goes: until the minimap is drawn out as far as it stays readable. width: of the map at 1
function A.maxZoom(width)
    local most=0
    for cont in pairs(CONTINENT) do
        local s=A.yards(cont)
        if s then most=math.max(most,A.MINI_MAX/(s.sx*A.YARDS*width)) end
    end
    return most>0 and most or 40
end

local gaps=setmetatable({},{__mode="k"})
local function painted(O,world)
    local list=rawget(O,"MapGapFills")
    if type(list)~="table" then return {} end
    if gaps[list] then return gaps[list] end
    local out={}
    for _,g in ipairs(list) do
        local name,r,w,h,cols,tiles=g[1],g[2],g[3],g[4],g[5],g[6]
        if type(name)=="string" and type(r)=="table" and number(w) and number(h) and number(cols) and cols>0 and type(tiles)=="table" then
            local sx,sy=(r[3]-r[1])/w,(r[4]-r[2])/h
            for _,i in ipairs(tiles) do
                local col,row=(i-1)%cols,math.floor((i-1)/cols)
                local pw,ph=math.min(256,w-col*256),math.min(256,h-row*256)
                out[#out+1]={id=name.."_"..i,x=r[1]+col*256*sx,y=r[2]+row*256*sy,w=pw*sx,h=ph*sy,u=pw/256,v=ph/256}
            end
        end
    end
    gaps[list]=out
    return out
end

-- c: {width,height} of the whole map, {left,top,vw,vh} the visible part, all in pixels. Returns what lies there from the
-- lowest to the highest: {id,x,y,w,h (0..1 of the map),l,u,t,v (part of the file),level,alpha}
function A.list(c)
    local world,out=A.world(),{}
    if not world then return out end
    local mx,my=c.vw*0.22,c.vh*0.22
    local x0,x1,y0,y1=(-c.left-mx)/c.width,(-c.left+c.vw+mx)/c.width,(-c.top-my)/c.height,(-c.top+c.vh+my)/c.height
    local function put(level,id,x,y,w,h,l,u,t,v,alpha)
        if x+w<=x0 or x>=x1 or y+h<=y0 or y>=y1 or #out>=A.TILES then return end
        out[#out+1]={id=id,x=x,y=y,w=w,h=h,l=l,u=u,t=t,v=v,level=level,alpha=alpha}
    end
    local unit=c.width/world.w
    local O=rawget(_G,"OpenMap")
    local art,dir,base,shared
    if M.openMapOn() then art,dir,base,shared=M.openMap() end
    if not (art and unit*art.step/art.px>=A.OPEN_FROM) then art=nil end
    if unit>=A.CONT_FROM or art then
        for _,part in ipairs(world.continents) do
            local own,r=M.tiles(C_Map,part.id),part.r
            for _,t in ipairs(own and own.tiles or {}) do
                put(-5,t.id,r[1]+t.x*(r[2]-r[1]),r[3]+t.y*(r[4]-r[3]),t.w*(r[2]-r[1]),t.h*(r[4]-r[3]),0,t.u,0,t.v)
            end
        end
    end
    if not art then return out end
    for _,p in ipairs(painted(O,world)) do put(-3,O.Media.tex.."MapGapFill\\"..p.id,p.x,p.y,p.w,p.h,0,p.u,0,p.v) end
    local same={}
    for _,key in ipairs(shared or {}) do same[key]=true end
    local size,inset=art.step/art.px,(art.size-art.step)/2/art.size
    for _,key in ipairs(art.tiles) do
        if number(key) then
            local i,j=math.floor(key/256),key%256
            put(-1,(same[key] and base or dir)..i.."_"..j,i*size/world.w,j*size/world.h,size/world.w,size/world.h,inset,1-inset,inset,1-inset)
        end
    end
    -- the minimap: all tiles of the view or none
    local mini=rawget(O,"MapMinimap")
    for cont,map in pairs(CONTINENT) do
        local list=type(mini)=="table" and mini[cont]
        local s=type(list)=="table" and A.yards(cont)
        local r=s and ns.WorkspaceWorldMap.rect(map)
        local side=s and s.sx*A.YARDS*c.width or 0
        if side>=A.MINI_FROM and r and r[2]>x0 and r[1]<x1 and r[4]>y0 and r[3]<y1 then
            local tw,th=s.sx*A.YARDS,s.sy*A.YARDS
            local ox,oy=s.left-32*tw,s.top-32*th
            local a,b,e,f=math.floor((x0-ox)/tw),math.floor((x1-ox)/tw),math.floor((y0-oy)/th),math.floor((y1-oy)/th)
            local alpha=0.55*smooth(side,A.MINI_FROM,A.MINI_FROM*2)+0.45*smooth(side,A.MINI_FROM*2,A.MINI_FULL)
            if (b-a+1)*(f-e+1)<=A.MINI_TILES and alpha>0.01 then
                for i=math.max(0,a),math.min(63,b) do
                    for j=math.max(0,e),math.min(63,f) do
                        local id=list[i*64+j]
                        if number(id) and id>0 then put(1,id,ox+i*tw,oy+j*th,tw,th,0,1,0,1,alpha) end
                    end
                end
            end
        end
    end
    return out
end

-- The textures of one map. A tile that stays in view keeps its texture, so nothing flickers while the map moves.
function A.pool(map,toned)
    local used,free={},{}
    local pool={}
    function pool:draw(list,w,h)
        local now={}
        for _,part in ipairs(list) do
            local key=part.level..":"..tostring(part.id)
            local tex=used[key]
            if not tex then
                tex=table.remove(free) or map:CreateTexture(nil,"ARTWORK")
                if tex.SetDrawLayer then tex:SetDrawLayer("ARTWORK",part.level) end
                local found
                if type(part.id)=="string" then found=tex:SetTexture(part.id,nil,nil,"TRILINEAR") else tex:SetTexture(part.id) end
                -- a file the game does not find would be a green square
                tex.missing=found==false
                tex:SetTexCoord(part.l,part.u,part.t,part.v)
            end
            now[key]=tex
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT",map,"TOPLEFT",part.x*w,-part.y*h)
            tex:SetSize(part.w*w,part.h*h)
            toned(tex,part.alpha and {1,0.98,0.92,part.alpha} or nil)
            tex:SetShown(not tex.missing)
        end
        for key,tex in pairs(used) do
            if now[key]~=tex then tex:Hide(); tex:ClearAllPoints(); free[#free+1]=tex end
        end
        used=now
        self.used=used
    end
    return pool
end
