local _,ns=...
-- R4-235/R4-236 (owner 22.12.2026): round charts that are really round and bands with smooth edges.
-- The client draws no curves, and its lines have hard steps. So a slice of a ring is put together from drawn ring
-- pieces with soft edges (Media/Ring*.tga, tools/make_ring_media.py), each turned to its place. A band is a row of
-- small four-cornered pieces whose corners meet exactly, so half-transparent colour shows no seams; a thin strip
-- with a soft edge runs along both sides.
local Shapes={}
ns.Shapes=Shapes
local min,max,sin,cos,rad,abs,sqrt,floor=math.min,math.max,math.sin,math.cos,math.rad,math.abs,math.sqrt,math.floor

-- must match tools/make_ring_media.py
local HOLE,THIN,MARGIN=0.58,0.84,0.02
local SPANS={90,45,22.5,11.25,5.625,2.8125}
local BOX,SLIM={},{}
for i,span in ipairs(SPANS) do
    local half=rad(span)/2
    BOX[i]={span=rad(span),half=half,wide=sin(half)+MARGIN,low=HOLE*cos(half)-MARGIN,high=1+MARGIN}
    SLIM[i]={span=rad(span),half=half,wide=sin(half)+MARGIN,low=THIN*cos(half)-MARGIN,high=1+MARGIN}
end
Shapes.HOLE,Shapes.THIN=HOLE,THIN
-- pixels of the screen per unit of a frame
local function density(frame)
    local scale=frame.GetEffectiveScale and frame:GetEffectiveScale()
    local _,high
    if GetPhysicalScreenSize then _,high=GetPhysicalScreenSize() end
    return max(0.2,(type(scale)=="number" and scale or 1)*(type(high)=="number" and high>0 and high or 768)/768)
end
Shapes.density=density
local function soft(texture)
    -- without this the client moves every corner to a full pixel and the edge gets steps
    if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false) end
    if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
    return texture
end

-- The ring pieces that cover the angles from..to: list of {piece, middle, squeeze}. overlap: angle by which two
-- neighbours cover each other, so their soft sides do not show.
function Shapes.cover(from,to,overlap)
    local out,at,total={},from,to-from
    if total<=0 then return out end
    local function largest(limit) for i,b in ipairs(BOX) do if b.span<=limit+1e-9 then return i,b end end end
    while #out<64 do
        local rest=to-at
        local i,b=largest(rest)
        if i and (#out==0 or b.span>2*overlap) then
            out[#out+1]={i,at+b.half,1}
            at=at+b.span
            if to-at<1e-6 then break end
            at=max(from,at-overlap)
        else
            local fit
            for n=#BOX,1,-1 do if BOX[n].span>=rest and BOX[n].span<=total then fit=n; break end end
            fit=fit or largest(total)
            if fit then out[#out+1]={fit,to-BOX[fit].half,1}
            else out[#out+1]={#BOX,at+rest/2,sin(rest/2)/sin(BOX[#BOX].half)} end
            break
        end
    end
    return out
end
-- Draws one slice of a ring into `parent`; angles clockwise from the top, x and y of the middle from its bottom left
-- corner. pool holds the textures, n is the number in use; returns the new number. slim: the narrow ring of a gauge.
function Shapes.slice(parent,pool,n,x,y,radius,from,to,r,g,b,slim)
    local pixels=radius*density(parent)
    local size=pixels>120 and "L" or pixels>60 and "M" or "S"
    for _,piece in ipairs(Shapes.cover(from,to,1.6/max(1,(slim and THIN or HOLE)*pixels))) do
        local box,angle=(slim and SLIM or BOX)[piece[1]],piece[2]
        n=n+1
        local t=pool[n]
        if not t then t=soft(parent:CreateTexture(nil,"ARTWORK")); pool[n]=t end
        local file=ns.Theme.MEDIA..(slim and "Hoop" or "Ring")..size..piece[1]..".tga"
        if rawget(t,"file")~=file then t.file=file; t:SetTexture(file) end
        t:SetVertexColor(r,g,b,1)
        local middle=(box.low+box.high)/2*radius
        t.slice={x=x,y=y,radius=radius,from=angle-box.half*piece[3],to=angle+box.half*piece[3]}
        t:ClearAllPoints()
        t:SetPoint("CENTER",parent,"BOTTOMLEFT",x+sin(angle)*middle,y+cos(angle)*middle)
        t:SetSize(2*box.wide*piece[3]*radius,(box.high-box.low)*radius)
        t:SetRotation(-angle)
        t:Show()
    end
    return n
end

-- A piece with four free corners: q={left x, its top, its bottom, right x, its top, its bottom}, downwards from the top
-- left corner of the parent. WorkspaceTurn turns such pieces by their corners.
function Shapes.corners(t,parent,x1,y1,x2,y2,x3,y3,x4,y4)
    -- order of the client: upper left, lower left, upper right, lower right
    local w,h=max(0.01,x3-x1),max(0.01,y2-y1)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT",parent,"TOPLEFT",x1,-y1)
    t:SetSize(w,h)
    t:SetVertexOffset(1,0,0)
    t:SetVertexOffset(2,x2-x1,y1+h-y2)
    t:SetVertexOffset(3,x3-x1-w,y1-y3)
    t:SetVertexOffset(4,x4-x1-w,y1+h-y4)
end
function Shapes.place(t)
    local q=t.quad
    Shapes.corners(t,t:GetParent(),q[1],q[2],q[1],q[3],q[4],q[5],q[4],q[6])
end
local function quad(parent,pool,n,layer,file)
    n=n+1
    local t=pool[n]
    if not t then t=soft(parent:CreateTexture(nil,layer)); t.quad={}; pool[n]=t end
    -- 22.12.2026 (owner: "die geschwungenen balken nicht ausgefüllt"): a new piece had no file and none was asked for,
    -- so the filling never got a texture and only the soft edges showed
    file=file and ns.Theme.MEDIA..file or "Interface\\Buttons\\WHITE8X8"
    if rawget(t,"file")~=file then t.file=file; t:SetTexture(file) end
    return t,n
end
-- R4-239: any closed outline {{x,y},...} filled with slanted pieces, so its edges are straight lines and no steps.
-- Between two neighbouring corners the outline has no bend: each stretch is one or more pieces with upright sides.
function Shapes.polygon(parent,pool,used,points,r,g,b,alpha,each)
    local xs={}
    for i,p in ipairs(points) do xs[i]=p[1] end
    table.sort(xs)
    local n=used or 0
    local left
    for _,x in ipairs(xs) do
        if left and x-left>0.05 then
            local middle=(left+x)/2
            local cuts={}
            for i,p in ipairs(points) do
                local o=points[i%#points+1]
                if (p[1]<=middle)~=(o[1]<=middle) then
                    local slope=(o[2]-p[2])/(o[1]-p[1])
                    cuts[#cuts+1]={p[2]+(middle-p[1])*slope,p[2]+(left-p[1])*slope,p[2]+(x-p[1])*slope}
                end
            end
            table.sort(cuts,function(a,b) return a[1]<b[1] end)
            for i=1,#cuts-1,2 do
                local piece
                piece,n=quad(parent,pool,n,"BACKGROUND")
                local q=piece.quad
                q[1],q[2],q[3],q[4],q[5],q[6]=left,cuts[i][2],cuts[i+1][2],x,cuts[i][3],cuts[i+1][3]
                piece:SetVertexColor(r,g,b,alpha or 1)
                Shapes.place(piece)
                piece:Show()
                if each then each[#each+1]=piece end
            end
            left=x
        elseif not left then left=x end
    end
    return n
end
-- A band from (x0,y0) to (x1,y1), thick units high everywhere; y is its middle, downwards.
function Shapes.band(parent,pool,x0,y0,x1,y1,thick,steps,r,g,b,alpha)
    local n=0
    local pixel=1/density(parent)
    local width=x1-x0
    local px,ptop,pbottom,pf
    for i=0,steps do
        local t=i/steps
        local slope=(y1-y0)*6*t*(1-t)/max(0.01,width)
        local x,y=x0+width*t,y0+(y1-y0)*t*t*(3-2*t)
        -- the soft edge is one pixel wide across the band, so on a steep stretch it is higher
        local top,bottom,f=y-thick/2,y+thick/2,pixel*min(5,sqrt(1+slope*slope))
        if i>0 then
            for edge=1,3 do
                local piece
                piece,n=quad(parent,pool,n,"ARTWORK",edge>1 and "Feather.tga" or nil)
                local q=piece.quad
                q[1],q[4]=px,x
                if edge==1 then q[2],q[3],q[5],q[6]=ptop,pbottom,top,bottom
                elseif edge==2 then q[2],q[3],q[5],q[6]=ptop-pf,ptop,top-f,top; piece:SetTexCoord(0,1,0,1)
                else q[2],q[3],q[5],q[6]=pbottom,pbottom+pf,bottom,bottom+f; piece:SetTexCoord(0,1,1,0) end
                piece:SetVertexColor(r,g,b,alpha)
                Shapes.place(piece)
                piece:Show()
            end
        end
        px,ptop,pbottom,pf=x,top,bottom,f
    end
    for i=n+1,#pool do pool[i]:Hide() end
end
