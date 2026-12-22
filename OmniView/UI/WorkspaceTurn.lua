local _,ns=...
-- QA-130 (owner 17.12.2026): a turned element turns with everything in it. The client can turn single pictures
-- and texts, never a whole frame. So every element is drawn upright as always; afterwards each picture, text and
-- line on it is moved around the middle and turned by the same angle. Before the next drawing all of them go back
-- (T.upright), so the code that draws never sees a turned element.
--   Clipping frames stay rectangles of the screen, so pictures are cut here instead (place and texture coordinates).
--   Frames with a mouse cannot turn either. They are invisible by then and are shifted under the cursor so that the
--   part seen there is the part that reacts (T.follow).
local T={}
ns.WorkspaceTurn=T
local rad,cos,sin,max,min,ceil=math.rad,math.cos,math.sin,math.max,math.min,math.ceil

local MODEL={Model=true,PlayerModel=true,DressUpModel=true,CinematicModel=true,TabardModel=true}
local PX={TOPLEFT=0,LEFT=0,BOTTOMLEFT=0,TOP=0.5,CENTER=0.5,BOTTOM=0.5,TOPRIGHT=1,RIGHT=1,BOTTOMRIGHT=1}
local PY={TOPLEFT=0,TOP=0,TOPRIGHT=0,LEFT=0.5,CENTER=0.5,RIGHT=0.5,BOTTOMLEFT=1,BOTTOM=1,BOTTOMRIGHT=1}

local function num(v) return type(v)=="number" and v==v and v or nil end
-- x, y (downwards), width and height inside the element, in its own units; nil while the client has no place yet
local function rectOf(state,region,scale)
    local l,b,w,h=region:GetRect()
    if not (num(l) and num(b) and num(w) and num(h)) then return nil end
    return l*scale-state.left,state.top-(b+h)*scale,w*scale,h*scale
end
local function around(state,x,y)
    local dx,dy=x-state.cx,y-state.cy
    return state.cx+dx*state.c-dy*state.s,state.cy+dx*state.s+dy*state.c
end
local function points(region)
    local out={}
    for i=1,num(region:GetNumPoints()) or 0 do out[i]={region:GetPoint(i)} end
    return out
end
local function setPoints(region,list,dx,dy,card)
    region:ClearAllPoints()
    for _,p in ipairs(list) do
        local move=dx and (p[2]==card or p[2]==nil and region:GetParent()==card)
        region:SetPoint(p[1],p[2],p[3],(p[4] or 0)+(move and dx or 0),(p[5] or 0)+(move and dy or 0))
    end
end

-- The letters inside the box of a text. R4-211 (two pictures of the owner, 20.12.2026): the client turns a text around the
-- point it is aligned to: the left end of left-aligned, the right end of right-aligned, the middle of centred letters.
-- A turned text therefore hangs on exactly this point (pivot), halfway up its lines.
local SIDE={LEFT={"LEFT",-0.5},RIGHT={"RIGHT",0.5}}
local function pivot(fs)
    local p=SIDE[fs:GetJustifyH()]
    if p then return p[1],p[2] end
    return "CENTER",0
end
T.pivot=pivot
local function middle(fs)
    local jv=fs:GetJustifyV()
    if jv~="MIDDLE" then fs:SetJustifyV("MIDDLE"); return jv end
end
local function letters(fs,x,y,w,h,scale)
    local tw,th=num(fs:GetStringWidth()),num(fs:GetStringHeight())
    if not tw or tw<=0 then return nil end
    if (num(fs.GetNumLines and fs:GetNumLines()) or 1)>1 then
        tw=num(fs.GetWrappedWidth and fs:GetWrappedWidth()) or w/scale
    end
    tw=min(w,ceil(tw+3)*scale)
    th=th and th>0 and ceil(th+1)*scale or h
    local jh,jv=fs:GetJustifyH(),fs:GetJustifyV()
    local tx=jh=="RIGHT" and x+w-tw or jh=="LEFT" and x or x+(w-tw)/2
    local ty=jv=="TOP" and y or jv=="BOTTOM" and y+h-th or y+(h-th)/2
    return tx,ty,tw,th
end

-- A single text turned by its own angle inside a box of w x h: the box turns around its middle, the letters go with it.
function T.text(fs,box,w,h,degrees,alignH,alignV,inset)
    if not fs.SetRotation then return end
    degrees=(degrees or 0)%360
    fs:SetRotation(rad(degrees))
    if degrees==0 then
        if rawget(fs,"turnedBox") then
            if rawget(fs,"turnedV") then fs:SetJustifyV(fs.turnedV); fs.turnedV=nil end
            fs.turnedBox=nil
            fs:ClearAllPoints(); fs:SetSize(0,0)
            fs:SetPoint("TOPLEFT",box,"TOPLEFT",inset or 0,-(inset or 0)); fs:SetPoint("BOTTOMRIGHT",box,"BOTTOMRIGHT",-(inset or 0),inset or 0)
        end
        return
    end
    w,h=max(1,w-2*(inset or 0)),max(1,h-2*(inset or 0))
    fs.turnedBox=true
    fs:ClearAllPoints(); fs:SetSize(w,h)
    local tw,th=num(fs:GetStringWidth()) or w,num(fs:GetStringHeight()) or h
    if (num(fs.GetNumLines and fs:GetNumLines()) or 1)>1 then tw=num(fs.GetWrappedWidth and fs:GetWrappedWidth()) or w end
    tw,th=min(w,ceil(tw+3)),min(h,ceil(th+1))
    local dx=alignH=="LEFT" and (tw-w)/2 or alignH=="RIGHT" and (w-tw)/2 or 0
    local dy=alignV=="TOP" and (h-th)/2 or alignV=="BOTTOM" and (th-h)/2 or 0
    local c,s=cos(rad(degrees)),sin(rad(degrees))
    fs.turnedV=middle(fs) or rawget(fs,"turnedV")
    fs:SetSize(tw,th)
    local side,part=pivot(fs)
    dx=dx+part*tw
    fs:SetPoint(side,box,"CENTER",dx*c-dy*s,dx*s+dy*c)
end

-- the part of a picture inside its clip: new place and texture coordinates
local function cut(clip,x,y,w,h,uv)
    if not clip or w<=0 or h<=0 then return x,y,w,h end
    local x0,y0,x1,y1=max(x,clip[1]),max(y,clip[2]),min(x+w,clip[3]),min(y+h,clip[4])
    if x1-x0<=0.01 or y1-y0<=0.01 then return nil end
    if x0==x and y0==y and x1==x+w and y1==y+h then return x,y,w,h end
    local l,r,t,b=(x0-x)/w,(x1-x)/w,(y0-y)/h,(y1-y)/h
    local out
    if uv and num(uv[8]) then
        -- upper left, lower left, upper right, lower right
        local function at(u,v,n)
            return (uv[n]*(1-u)+uv[n+4]*u)*(1-v)+(uv[n+2]*(1-u)+uv[n+6]*u)*v
        end
        out={at(l,t,1),at(l,t,2),at(l,b,1),at(l,b,2),at(r,t,1),at(r,t,2),at(r,b,1),at(r,b,2)}
    end
    return x0,y0,x1-x0,y1-y0,out
end
-- the part of a line inside its clip
local function cutLine(clip,x1,y1,x2,y2)
    if not clip then return x1,y1,x2,y2 end
    local from,to,dx,dy=0,1,x2-x1,y2-y1
    for _,e in ipairs({{-dx,x1-clip[1]},{dx,clip[3]-x1},{-dy,y1-clip[2]},{dy,clip[4]-y1}}) do
        local p,q=e[1],e[2]
        if p==0 then if q<0 then return nil end
        else
            local at=q/p
            if p<0 then from=max(from,at) else to=min(to,at) end
            if from>to then return nil end
        end
    end
    return x1+from*dx,y1+from*dy,x1+to*dx,y1+to*dy
end
T.cut,T.cutLine=cut,cutLine

local function measureRegion(state,region,clip,scale)
    local kind=region:GetObjectType()
    if kind=="Line" then
        local ends={}
        for i,get in ipairs({region.GetStartPoint,region.GetEndPoint}) do
            local point,to,x,y=get(region)
            if not (point and to and PX[point]) then return end
            local rx,ry,rw,rh=rectOf(state,to,to:GetEffectiveScale()/state.scale)
            if not rx then state.waiting=true; return end
            ends[i]={rx+rw*PX[point]+(x or 0)*scale,ry+rh*PY[point]-(y or 0)*scale,{point,to,x,y}}
        end
        local a,b=ends[1],ends[2]
        state.list[#state.list+1]={line=region,from=a[3],to=b[3],scale=scale,place={cutLine(clip,a[1],a[2],b[1],b[2])}}
        return
    end
    if kind~="Texture" and kind~="FontString" and kind~="MaskTexture" then return end
    if (num(region:GetNumPoints()) or 0)==0 then return end
    local quad=rawget(region,"quad")
    if quad then
        -- R4-236: a piece with four free corners (bands of a flow chart) turns by its corners
        if not region:IsShown() then return end
        local px,py=rectOf(state,region:GetParent(),scale)
        if not px then state.waiting=true; return end
        local out={}
        for i,c in ipairs({{1,2},{1,3},{4,5},{4,6}}) do out[i]={px+quad[c[1]]*scale,py+quad[c[2]]*scale} end
        local outside=clip and (max(out[1][1],out[3][1])<clip[1] or min(out[1][1],out[3][1])>clip[3]
            or max(out[2][2],out[4][2])<clip[2] or min(out[1][2],out[3][2])>clip[4])
        state.list[#state.list+1]={region=region,quad=out,outside=outside,scale=scale}
        return
    end
    local x,y,w,h=rectOf(state,region,scale)
    if not x then state.waiting=state.waiting or region:IsShown()==true; return end
    local entry={region=region,points=points(region),scale=scale,base=num(region.GetRotation and region:GetRotation()) or 0}
    entry.w,entry.h=region:GetSize(true)
    if kind=="FontString" then
        x,y,w,h=letters(region,x,y,w,h,scale)
        if not x then return end
        -- a text is shown whole or not at all
        local mx,my=x+w/2,y+h/2
        if clip and (mx<clip[1] or my<clip[2] or mx>clip[3] or my>clip[4]) then x=nil end
    elseif kind=="Texture" then
        local uv=clip and {region:GetTexCoord()}
        local crop
        x,y,w,h,crop=cut(clip,x,y,w,h,uv)
        if crop then entry.uv,entry.crop=uv,crop end
    end
    entry.x,entry.y,entry.tw,entry.th=x,y,w,h
    state.list[#state.list+1]=entry
end
local function measureFrame(state,frame,clip,skip,depth)
    local scale=frame:GetEffectiveScale()/state.scale
    if frame~=state.card then
        local list=points(frame)
        if MODEL[frame:GetObjectType()] then
            local x,y,w,h=rectOf(state,frame,scale)
            if x then
                local fw,fh=frame:GetSize(true)
                state.list[#state.list+1]={region=frame,model=true,points=list,scale=scale,x=x,y=y,tw=w,th=h,w=fw,h=fh}
            end
            return
        end
        for _,p in ipairs(list) do
            if p[2]==state.card or p[2]==nil and frame:GetParent()==state.card then
                state.frames[#state.frames+1]={frame=frame,points=list,scale=scale}
                break
            end
        end
        if frame.DoesClipChildren and frame:DoesClipChildren()==true then
            local x,y,w,h=rectOf(state,frame,scale)
            if x then
                clip=clip and {max(clip[1],x),max(clip[2],y),min(clip[3],x+w),min(clip[4],y+h)} or {x,y,x+w,y+h}
                state.clips[#state.clips+1]=frame
            end
        end
    end
    for _,region in ipairs({frame:GetRegions()}) do
        if not skip[region] then measureRegion(state,region,clip,scale) end
    end
    if depth>12 then return end
    for _,child in ipairs({frame:GetChildren()}) do
        if not skip[child] and child:IsShown()==true then measureFrame(state,child,clip,skip,depth+1) end
    end
end

-- Turns everything on the element clockwise by `degrees`. skip: regions and frames that stay as they are.
-- Returns false while the client has no places yet (shown for the first time in this very frame).
function T.apply(card,degrees,skip)
    T.upright(card)
    if not degrees or degrees%360==0 or type(card.GetRegions)~="function" then return true end
    local scale=card:GetEffectiveScale()
    local l,b,w,h=card:GetRect()
    if not (num(l) and num(b) and num(w) and num(h) and num(scale) and scale>0) then return false end
    local angle=rad(degrees)
    local state={card=card,degrees=degrees,skip=skip,left=l,top=b+h,scale=scale,cx=w/2,cy=h/2,w=w,h=h,c=cos(angle),s=sin(angle),list={},frames={},clips={}}
    measureFrame(state,card,nil,skip or {},0)
    -- measured completely: from here on places change
    for _,frame in ipairs(state.clips) do frame:SetClipsChildren(false) end
    for _,e in ipairs(state.list) do
        local s=e.scale
        if e.line then
            local p=e.place
            if p[1] then
                local x1,y1=around(state,p[1],p[2])
                local x2,y2=around(state,p[3],p[4])
                e.line:SetStartPoint("TOPLEFT",card,x1/s,-y1/s)
                e.line:SetEndPoint("TOPLEFT",card,x2/s,-y2/s)
            else e.alpha=e.line:GetAlpha(); e.line:SetAlpha(0) end
        elseif e.quad and not e.outside then
            local c={}
            for i,p in ipairs(e.quad) do local x,y=around(state,p[1],p[2]); c[2*i-1],c[2*i]=x/s,y/s end
            ns.Shapes.corners(e.region,card,unpack(c,1,8))
        elseif e.x then
            local region=e.region
            local side,part="CENTER",0
            if region:GetObjectType()=="FontString" then side,part=pivot(region); e.jv=middle(region) end
            local mx,my=around(state,e.x+e.tw*(0.5+part),e.y+e.th/2)
            region:ClearAllPoints()
            region:SetPoint(side,card,"TOPLEFT",mx/s,-my/s)
            region:SetSize(max(0.01,e.tw/s),max(0.01,e.th/s))
            if e.crop then region:SetTexCoord(unpack(e.crop)) end
            if e.model then region.tilt=-angle; if region.SetRoll then region:SetRoll(-angle) end
            elseif region.SetRotation then region:SetRotation(e.base-angle) end
        else e.alpha=e.region:GetAlpha(); e.region:SetAlpha(0) end
    end
    card.turned=state
    T.follow(card)
    return not state.waiting
end
-- Everything back to the upright element.
function T.upright(card)
    local state=rawget(card,"turned")
    if not state then return false end
    card.turned=nil
    for _,e in ipairs(state.list) do
        if e.line then
            e.line:SetStartPoint(unpack(e.from,1,4)); e.line:SetEndPoint(unpack(e.to,1,4))
            if e.alpha then e.line:SetAlpha(e.alpha) end
        elseif e.quad then
            if e.alpha then e.region:SetAlpha(e.alpha) end
            ns.Shapes.place(e.region)
        else
            local region=e.region
            if e.alpha then region:SetAlpha(e.alpha) end
            setPoints(region,e.points)
            if e.jv then region:SetJustifyV(e.jv) end
            region:SetSize(e.w or 0,e.h or 0)
            if e.uv then region:SetTexCoord(unpack(e.uv)) end
            if e.model then region.tilt=nil; if region.SetRoll then region:SetRoll(0) end
            elseif region.SetRotation then region:SetRotation(e.base) end
        end
    end
    for _,e in ipairs(state.frames) do if e.moved then setPoints(e.frame,e.points) end end
    for _,frame in ipairs(state.clips) do frame:SetClipsChildren(true) end
    return true
end
-- Draws with `draw` on the upright element and turns it again afterwards.
function T.redraw(card,draw)
    local state=rawget(card,"turned")
    if not state then draw(); return end
    T.upright(card)
    draw()
    T.apply(card,state.degrees,state.skip)
end
-- The upright, invisible frames move so that the part seen under the cursor lies under the cursor.
-- x,y: cursor in the units of the element; without them the frames go back to their places.
function T.follow(card,x,y)
    local state=rawget(card,"turned")
    if not state then return end
    local dx,dy=0,0
    if x then
        local left,top=card:GetLeft(),card:GetTop()
        if not (num(left) and num(top)) then return end
        local lx,ly=x-left,top-y
        local ux,uy=lx-state.cx,ly-state.cy
        dx=lx-(state.cx+ux*state.c+uy*state.s)
        dy=ly-(state.cy-ux*state.s+uy*state.c)
    end
    if state.dx==dx and state.dy==dy or not x and not state.dx then return end
    state.dx,state.dy=dx,dy
    for _,e in ipairs(state.frames) do
        e.moved=true
        setPoints(e.frame,e.points,dx/e.scale,-dy/e.scale,card)
    end
end
