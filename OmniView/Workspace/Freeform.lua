local _,ns=...
-- R4-25 (owner 13.12.2026): freehand cut of a map ("scissors"). A cut is a closed outline in map
-- coordinates (0..1), stored flat as {x1,y1,x2,y2,...}. WoW cannot create images at run time, so the
-- cut is drawn as thin horizontal strips: every strip shows exactly its part of the map art through
-- texture coordinates. Pure geometry, no game calls.
local F={}
ns.WorkspaceFreeform=F

F.MIN_POINTS=3
F.MAX_POINTS=160
F.MAX_PIECES=2400

local function num(v) return type(v)=="number" and v==v and v>-math.huge and v<math.huge end

-- Checked copy of a stored cut (3 decimals), or nil.
function F.valid(cut)
    if type(cut)~="table" then return nil end
    local n=#cut
    if n%2~=0 or n<F.MIN_POINTS*2 or n>F.MAX_POINTS*2 then return nil end
    local out={}
    for i=1,n do
        local v=cut[i]
        if not num(v) then return nil end
        out[i]=math.floor(math.max(0,math.min(1,v))*1000+0.5)/1000
    end
    if F.area(out)<=0 then return nil end
    return out
end

function F.bounds(cut)
    local x0,y0,x1,y1=1,1,0,0
    for i=1,#cut,2 do
        local x,y=cut[i],cut[i+1]
        if x<x0 then x0=x end
        if x>x1 then x1=x end
        if y<y0 then y0=y end
        if y>y1 then y1=y end
    end
    return x0,y0,x1,y1
end

function F.area(cut)
    local sum,n=0,#cut
    for i=1,n,2 do
        local j=i+2>n and 1 or i+2
        sum=sum+cut[i]*cut[j+1]-cut[j]*cut[i+1]
    end
    return math.abs(sum)/2
end

-- Even-odd rule: works for any outline the player draws, also crossing ones.
function F.inside(cut,x,y)
    local hit,n=false,#cut
    local j=n-1
    for i=1,n,2 do
        local xi,yi,xj,yj=cut[i],cut[i+1],cut[j],cut[j+1]
        if (yi>y)~=(yj>y) and x<(xj-xi)*(y-yi)/(yj-yi)+xi then hit=not hit end
        j=i
    end
    return hit
end

-- Thin out a drawn line to at most max points (keeps the outline, drops near points first).
function F.simplify(points,max)
    max=max or F.MAX_POINTS
    local list=points
    local step=0
    while #list/2>max do
        step=step==0 and 0.002 or step*1.5
        local out={list[1],list[2]}
        for i=3,#list,2 do
            local dx,dy=list[i]-out[#out-1],list[i+1]-out[#out]
            if dx*dx+dy*dy>=step*step then out[#out+1]=list[i]; out[#out+1]=list[i+1] end
        end
        list=out
    end
    return list
end

-- R4-142: outline (0..1 of a w x h element) in pixels, turned clockwise around the middle of the element
function F.pixels(poly,w,h,degrees)
    local angle=math.rad(tonumber(degrees) or 0)
    local c,s=math.cos(angle),math.sin(angle)
    local out={}
    for i=1,#poly,2 do
        local x,y=(poly[i]-0.5)*w,(poly[i+1]-0.5)*h
        out[i],out[i+1]=w/2+x*c-y*s,h/2+x*s+y*c
    end
    return out
end
function F.box(points)
    local x0,y0,x1,y1=math.huge,math.huge,-math.huge,-math.huge
    for i=1,#points,2 do
        x0,x1=math.min(x0,points[i]),math.max(x1,points[i])
        y0,y1=math.min(y0,points[i+1]),math.max(y1,points[i+1])
    end
    return x0,y0,x1,y1
end
-- Where a ray from (cx,cy) in direction (dx,dy) leaves the outline (the last crossing), or nil
function F.ray(points,cx,cy,dx,dy)
    local n,best=#points,nil
    local j=n-1
    for i=1,n,2 do
        local ax,ay,bx,by=points[j]-cx,points[j+1]-cy,points[i]-cx,points[i+1]-cy
        local ex,ey=bx-ax,by-ay
        local det=ex*dy-ey*dx
        if math.abs(det)>1e-9 then
            local u=(ay*dx-ax*dy)/det      -- place on the edge
            local t=(ex*ay-ey*ax)/det      -- distance along the ray
            if u>=-1e-9 and u<=1+1e-9 and t>=0 and (not best or t>best) then best=t end
        end
        j=i
    end
    if best then return cx+dx*best,cy+dy*best end
end

-- Outline of a connected area: starts in the cell (col,row) of a cols x rows grid and follows every
-- neighbour for which has(x,y) is true (map coordinates of the cell centre). Only the area and its border
-- are asked. checkpoint() is called regularly so a caller can spread the work over frames.
F.MAX_AREA_CELLS=20000
function F.region(cols,rows,col,row,has,checkpoint)
    local function at(c,r) return c>=0 and r>=0 and c<cols and r<rows and has((c+0.5)/cols,(r+0.5)/rows) or false end
    if not at(col,row) then return nil end
    local cells,queue,asked={[row*cols+col]=true},{row*cols+col},{[row*cols+col]=true}
    local i=1
    while queue[i] do
        if #queue>F.MAX_AREA_CELLS then return nil end
        local c,r=queue[i]%cols,math.floor(queue[i]/cols)
        for n=1,4 do
            local nc,nr=c+(n==1 and 1 or n==2 and -1 or 0),r+(n==3 and 1 or n==4 and -1 or 0)
            local key=nr*cols+nc
            if nc>=0 and nr>=0 and nc<cols and nr<rows and not asked[key] then
                asked[key]=true
                if at(nc,nr) then cells[key]=true; queue[#queue+1]=key end
            end
        end
        i=i+1
        if checkpoint and i%16==0 then checkpoint(i) end
    end
    -- border edges, always with the area on the right; corners are numbered row by row
    local wide=cols+1
    local edges,count={},0
    local function edge(a,b) local list=edges[a] or {}; edges[a]=list; list[#list+1]=b; count=count+1 end
    local function filled(c,r) return c>=0 and r>=0 and c<cols and r<rows and cells[r*cols+c] end
    for _,key in ipairs(queue) do
        local c,r=key%cols,math.floor(key/cols)
        local tl,tr,bl,br=r*wide+c,r*wide+c+1,(r+1)*wide+c,(r+1)*wide+c+1
        if not filled(c,r-1) then edge(tl,tr) end
        if not filled(c+1,r) then edge(tr,br) end
        if not filled(c,r+1) then edge(br,bl) end
        if not filled(c-1,r) then edge(bl,tl) end
    end
    local starts={}
    for a in pairs(edges) do starts[#starts+1]=a end
    table.sort(starts)
    local best,bestArea=nil,0
    for _,start in ipairs(starts) do
        while edges[start] and #edges[start]>0 do
            local loop,a={},start
            repeat
                local list=edges[a]
                local b=list and table.remove(list)
                if not b then break end
                -- the middle of each edge instead of its corners takes the steps out of slanted borders
                loop[#loop+1]=(a%wide+b%wide)/2/cols
                loop[#loop+1]=(math.floor(a/wide)+math.floor(b/wide))/2/rows
                a=b
            until a==start
            local area=#loop>=6 and F.area(loop) or 0
            if area>bestArea then best,bestArea=loop,area end
        end
    end
    if not best then return nil end
    for _=1,2 do
        local n,smooth=#best,{}
        for k=1,n,2 do
            local p,q=k>1 and k-2 or n-1,k+2<=n and k+2 or 1
            smooth[k]=(best[p]+2*best[k]+best[q])/4
            smooth[k+1]=(best[p+1]+2*best[k+1]+best[q+1])/4
        end
        best=smooth
    end
    return F.valid(F.simplify(best))
end

-- Horizontal strips of the cut: rows over its height, each with the inside intervals of its middle line.
function F.spans(cut,rows)
    local x0,y0,x1,y1=F.bounds(cut)
    local out={}
    if y1<=y0 or x1<=x0 then return out end
    local h=(y1-y0)/rows
    local n=#cut
    for r=1,rows do
        local top=y0+(r-1)*h
        local y=top+h/2
        local xs={}
        local j=n-1
        for i=1,n,2 do
            local xi,yi,xj,yj=cut[i],cut[i+1],cut[j],cut[j+1]
            if (yi>y)~=(yj>y) then xs[#xs+1]=(xj-xi)*(y-yi)/(yj-yi)+xi end
            j=i
        end
        table.sort(xs)
        for k=1,#xs-1,2 do
            if xs[k+1]>xs[k] then out[#out+1]={l=xs[k],r=xs[k+1],t=top,b=top+h} end
        end
    end
    return out
end

-- The parts of tiles (x,y,w,h in map coordinates, u,v used texture extent, l,t where it starts) that lie in one strip.
function F.crop(tiles,span,out)
    out=out or {}
    for _,tile in ipairs(tiles or {}) do
        local l,r=math.max(tile.x,span.l),math.min(tile.x+tile.w,span.r)
        local t,b=math.max(tile.y,span.t),math.min(tile.y+tile.h,span.b)
        if r>l and b>t then
            local left,top=tile.l or 0,tile.t or 0      -- R4-237: some files are used from an inner edge on
            out[#out+1]={id=tile.id,x=l,y=t,w=r-l,h=b-t,
                l=left+(l-tile.x)/tile.w*(tile.u-left),r=left+(r-tile.x)/tile.w*(tile.u-left),
                t=top+(t-tile.y)/tile.h*(tile.v-top),b=top+(b-tile.y)/tile.h*(tile.v-top)}
        end
    end
    return out
end

-- All pieces for base art and explored areas; fewer rows if the piece limit would be exceeded.
function F.pieces(cut,base,over,rows)
    rows=math.max(4,math.floor(rows or 100))
    while true do
        local a,b={},{}
        for _,span in ipairs(F.spans(cut,rows)) do
            F.crop(base,span,a)
            F.crop(over,span,b)
        end
        if #a+#b<=F.MAX_PIECES or rows<=4 then return a,b,rows end
        rows=math.max(4,math.floor(rows/2))
    end
end

-- Aspect ratio of a cut on a map with the given width/height ratio.
function F.ratio(cut,mapRatio)
    local x0,y0,x1,y1=F.bounds(cut)
    if y1<=y0 then return 1 end
    return (x1-x0)*(mapRatio or 1.5)/(y1-y0)
end
