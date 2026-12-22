local _,ns=...
-- R4-250 (owner 22.12.2026: "heatmaps ... nur grobe rechtecke ... sehen eigentlich etwas schöner aus", "selbst bei einer
-- heatmap soll man auswählen können welche farben eingefärbt werden"): the amounts of the cells are spread out softly
-- and read again on a grid that follows the zoom, so that a heat map is a smooth field in every size. Nothing here
-- draws; UI/WorkspaceMapLayers.lua shows the result.
local H={NODES=1300,FORMS={soft=true,tiles=true},CELLS=40}
ns.WorkspaceHeat=H

H.PALETTES={
    {id="classic",de="Klassisch",en="Classic",colors={"#2f5bff","#16c7d8","#57e05a","#ffd52e","#ff3a1c"}},
    {id="fire",de="Glut",en="Embers",colors={"#5a1a6e","#c4283c","#ff7a1a","#ffd84a","#fff6cf"}},
    {id="gold",de="Gold",en="Gold",colors={"#7a4a10","#d08a1c","#ffc93c","#fff0a8"}},
    {id="sea",de="Meer",en="Sea",colors={"#1b2f8f","#1f7fe0","#35d0e8","#d8fbff"}},
    {id="forest",de="Wald",en="Forest",colors={"#0f5a44","#2ea44f","#a6e04a","#f7ffb0"}},
    {id="violet",de="Arkan",en="Arcane",colors={"#3a1f8f","#8a3ff0","#e65cff","#ffd6ff"}},
    {id="blood",de="Blut",en="Blood",colors={"#4a0a14","#a3121f","#ff3b30","#ffb3a0"}},
}
H.COLD={"#9adcff","#2f7dff","#1a2fae"}

local parsed={}
local function rgb(hex)
    local c=parsed[hex]
    if not c then
        local r,g,b=tostring(hex):match("^#(%x%x)(%x%x)(%x%x)$")
        c=r and {tonumber(r,16)/255,tonumber(g,16)/255,tonumber(b,16)/255} or {1,1,1}
        parsed[hex]=c
    end
    return c
end
-- 0..1 -> colour of a list of colours, from little to much
function H.color(list,f)
    local n=#list
    if n==1 then local c=rgb(list[1]); return c[1],c[2],c[3] end
    local x=math.max(0,math.min(1,f))*(n-1)
    local i=math.min(n-1,math.floor(x)+1)
    local a,b,t=rgb(list[i]),rgb(list[i+1]),x-(i-1)
    return a[1]+(b[1]-a[1])*t,a[2]+(b[2]-a[2])*t,a[3]+(b[3]-a[3])*t
end
-- one colour as a course: dark, itself, nearly white
function H.course(hex)
    local c=rgb(hex)
    local function make(k,white)
        local out="#"
        for i=1,3 do out=out..string.format("%02x",math.floor((c[i]*k+(1-c[i]*k)*white)*255+0.5)) end
        return out
    end
    return {make(0.45,0),make(0.8,0),make(1,0.1),make(1,0.65)}
end

-- how strong a value counts between nothing and the highest one
function H.weight(v,max) return max>0 and math.min(1,math.abs(v)/max*1.06)^0.5 or 0 end

-- Cells of a raster as sources: the middle of what lies in the cell, in parts of the map (0..1), and the size of a cell.
local kept=setmetatable({},{__mode="k"})
function H.sources(cells,n)
    local out=kept[cells]
    if out then return out end
    out={}
    for i,c in ipairs(cells) do
        out[i]={x=c.x or (c.col+0.5)/n,y=c.y or (c.row+0.5)/n,v=c.value,s=1/n}
    end
    kept[cells]=out
    return out
end

-- R4-254: the field as it was at a time: rows are single records {x,y,t,v} in the order of time. state keeps the running
-- sums, so that playing on only adds what is new. single: every record counts one.
function H.upTo(rows,t,state,single)
    if state.rows~=rows or t<(state.t or -math.huge) then state.rows,state.at,state.bins,state.sources=rows,0,{},{} end
    local i=state.at
    while rows[i+1] and rows[i+1].t<=t do
        i=i+1
        local r=rows[i]
        local s=r.s or 1/H.CELLS
        local key=math.floor(r.x/s)*65536+math.floor(r.y/s)
        local b=state.bins[key]
        if not b then b={x=0,y=0,v=0,s=s,n=0}; state.bins[key]=b; state.sources[#state.sources+1]=b end
        b.x,b.y,b.v,b.n=(b.x*b.n+r.x)/(b.n+1),(b.y*b.n+r.y)/(b.n+1),b.v+(single and 1 or r.v or 0),b.n+1
    end
    state.at,state.t=i,t
    return state.sources
end

-- The highest amount anywhere on this map at this scale, so that the colours stay while the map is moved.
local peaks=setmetatable({},{__mode="k"})
local function peak(sources,w,h,sigma,mean)
    local own=peaks[sources]
    if not own then own={}; peaks[sources]=own end
    local key=math.floor(w).."/"..math.floor(sigma*4)
    if own[key] then return own[key] end
    local best=0
    if mean then for _,s in ipairs(sources) do best=math.max(best,math.abs(s.v)) end
    else
        local bins,full={},{}
        for _,s in ipairs(sources) do
            local k=math.floor(s.y*h/sigma/2)*65536+math.floor(s.x*w/sigma/2)
            local b=bins[k]
            if not b then b={v=0,s=s}; bins[k]=b; full[#full+1]=b end
            b.v=b.v+math.abs(s.v)
            if math.abs(s.v)>math.abs(b.s.v) then b.s=s end
        end
        table.sort(full,function(a,b) if a.v~=b.v then return a.v>b.v end return a.s.x<b.s.x end)
        local cut=9*sigma*sigma
        for i=1,math.min(20,#full) do
            local at,sum=full[i].s,0
            for _,s in ipairs(sources) do
                local dx,dy=(s.x-at.x)*w,(s.y-at.y)*h
                local d=dx*dx+dy*dy
                if d<cut then sum=sum+s.v*math.exp(-d/(2*sigma*sigma)) end
            end
            best=math.max(best,math.abs(sum))
        end
    end
    own[key]=best
    return best
end

-- c: {width,height} of the whole map in pixels, x0,x1,y0,y1 the part to work out, vw,vh the visible part.
-- mean: the cells hold averages, which do not add up. Returns {{x,y,f=-1..1,a=0..1},…} from weak to strong and the
-- diameter of a spot in pixels.
function H.field(sources,c,mean,whole)
    local w,h=c.width,c.height
    local x0,x1,y0,y1=math.max(0,c.x0),math.min(w,c.x1),math.max(0,c.y0),math.min(h,c.y1)
    if #sources==0 or x1<=x0 or y1<=y0 then return {},1 end
    local size,seen=0,0
    for _,s in ipairs(sources) do
        local x,y=s.x*w,s.y*h
        if x>=x0-60 and x<=x1+60 and y>=y0-60 and y<=y1+60 then size,seen=size+s.s,seen+1 end
    end
    if seen==0 then return {},1 end
    local cell=size/seen*(w+h)/2
    local sigma=math.max(7,math.min(c.vw,c.vh)/26,math.min(cell*0.62,math.min(c.vw,c.vh)/5))
    local d=math.max(sigma*0.75,math.sqrt((x1-x0)*(y1-y0)/H.NODES))
    sigma=math.max(sigma,d*1.1)
    local i0,j0=math.floor(x0/d)-1,math.floor(y0/d)-1
    local nx,ny=math.ceil(x1/d)-i0+2,math.ceil(y1/d)-j0+2
    local reach=math.ceil(2.6*sigma/d)
    local wide,tall=nx+2*reach,ny+2*reach
    local V,W={},{}
    for _,s in ipairs(sources) do
        local gx,gy=s.x*w/d-i0+reach,s.y*h/d-j0+reach
        local i,j=math.floor(gx),math.floor(gy)
        if i>=0 and j>=0 and i<wide-1 and j<tall-1 then
            local fx,fy=gx-i,gy-j
            for b=0,1 do for a=0,1 do
                local part=(a==0 and 1-fx or fx)*(b==0 and 1-fy or fy)
                if part>0 then
                    local k=(j+b)*wide+i+a
                    V[k]=(V[k] or 0)+s.v*part
                    W[k]=(W[k] or 0)+part
                end
            end end
        end
    end
    local kernel={}
    for k=-reach,reach do kernel[k]=math.exp(-(k*d)^2/(2*sigma*sigma)) end
    local function blur(from,step)
        local out={}
        for k,v in pairs(from) do
            local at=step==1 and k%wide or math.floor(k/wide)
            local last=step==1 and wide or tall
            for n=math.max(-reach,-at),math.min(reach,last-1-at) do
                local t=k+n*step
                out[t]=(out[t] or 0)+v*kernel[n]
            end
        end
        return out
    end
    V=blur(blur(V,1),wide)
    if mean then W=blur(blur(W,1),wide) end
    local top=peak(whole or sources,w,h,sigma,mean)     -- whole: colours measured by the finished field
    local out={}
    for k,v in pairs(V) do
        local i,j=k%wide-reach,math.floor(k/wide)-reach
        if i>=0 and j>=0 and i<nx and j<ny then
            local cover=1
            if mean then local n=W[k] or 0; cover=math.min(1,n*1.6); v=n>0 and v/n or 0 end
            local f=H.weight(v,top)
            local x,y=(i0+i)*d,(j0+j)*d
            local rise=math.max(0,math.min(1,((mean and cover or f)-0.1)/0.3))
            rise=rise*rise*(3-2*rise)
            if rise>0.02 and x>=0 and y>=0 and x<=w and y<=h then
                out[#out+1]={x=x,y=y,f=v<0 and -f or f,a=rise*(0.2+0.2*f)}
            end
        end
    end
    table.sort(out,function(a,b)
        local p,q=math.abs(a.f),math.abs(b.f)
        if p~=q then return p<q end
        if a.y~=b.y then return a.y<b.y end
        return a.x<b.x
    end)
    return out,d*3.3
end
