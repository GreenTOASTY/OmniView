local _,ns=...
-- R4-249 (owner 22.12.2026: "daten aus allen oder mehreren gebieten gleichzeitig anzeigen … gesamten laufpfad auf der
-- gesamten karte azeroths auf einer bewegbaren interaktiven karte"): the maps of a question as one map. The game says
-- where each zone lies on the map of Azeroth (947); every place is carried over by that. Dungeons have no place there
-- and stay maps of their own.
local W={ID=947,MAX_ZONES=40}
ns.WorkspaceWorldMap=W

local rects={}
function W.rect(map)
    if map==W.ID then return {0,1,0,1} end
    local r=rects[map]
    if r~=nil then return r or nil end
    local fn=C_Map and C_Map.GetMapRectOnMap
    if type(fn)~="function" or type(map)~="number" then return nil end
    local ok,x0,x1,y0,y1=pcall(fn,map,W.ID)
    if not ok then return nil end
    if type(issecretvalue)=="function" and issecretvalue(x0) then return nil end
    if not (type(x0)=="number" and type(x1)=="number" and type(y0)=="number" and type(y1)=="number") or x1-x0<=0 or y1-y0<=0
        or x0<-0.5 or y0<-0.5 or x1>1.5 or y1>1.5 then rects[map]=false; return nil end
    r={x0,x1,y0,y1}
    rects[map]=r
    return r
end
function W.forget() rects={} end

local function sorted(paths)
    local function start(p) local a=(p.src or p)[1]; return a and a[3] or 0 end
    table.sort(paths,function(a,b) return start(a)<start(b) end)
    return paths
end
local function places(list,r,into)
    for _,p in ipairs(list or {}) do
        local c={}
        for k,v in pairs(p) do c[k]=v end
        c.x,c.y=r[1]+p.x*(r[2]-r[1]),r[3]+p.y*(r[4]-r[3])
        into[#into+1]=c
    end
end
local function ways(list,r,into,value)
    for _,p in ipairs(list or {}) do into[#into+1]={src=p.src or p,at=r,value=value,session=p.session,actor=p.actor} end
end
local function cells(group,r,into)
    local n=group.cells
    if not (group.heat and n) then return 0 end
    for _,c in ipairs(group.heat) do
        into[#into+1]={x=r[1]+(c.x or (c.col+0.5)/n)*(r[2]-r[1]),y=r[3]+(c.y or (c.row+0.5)/n)*(r[4]-r[3]),
            v=c.value,s=((r[2]-r[1])+(r[4]-r[3]))/2/n,cell=c,left=r[1]+c.col/n*(r[2]-r[1]),top=r[3]+c.row/n*(r[4]-r[3]),
            w=(r[2]-r[1])/n,h=(r[4]-r[3])/n}
    end
end

local function build(self)
    if self.built then return end
    self.built=true
    local layers,byIndex
    local spots
    for _,g in ipairs(self.members) do
        local r=W.rect(g.id)
        if g.load then g:load() end
        if g.points and #g.points>0 then
            spots=spots or {}
            for _,p in ipairs(g.points) do spots[#spots+1]={x=r[1]+p.x*(r[2]-r[1]),y=r[3]+p.y*(r[4]-r[3]),n=p.count or 1} end
        end
        ways(g.routes,r,self.routes)
        if g.fights then self.fights=self.fights or {}; places(g.fights,r,self.fights) end
        if g.coins then self.coins=self.coins or {}; places(g.coins,r,self.coins) end
        if g.heat then
            self.sources=self.sources or {}
            cells(g,r,self.sources)
            self.heatMax=math.max(self.heatMax or 0,g.heatMax or 0)
            self.unit,self.mean=g.unit,g.mean
        end
        for i,d in ipairs(g.layers or {}) do
            layers,byIndex=layers or {},byIndex or {}
            local m=byIndex[i]
            if not m then
                m={kind=d.kind,index=d.index,layer=d.layer,color=d.color,alpha=d.alpha,off=d.off,ramp=d.ramp}
                byIndex[i]=m; layers[i]=m
            end
            if d.unit and (m.unit==nil or m.unit=="count") then m.unit=d.unit end
            m.busy=m.busy or d.busy
            if d.paths then
                m.paths=m.paths or {}
                ways(d.paths,r,m.paths,d.value)
                if d.value then m.value=function() end end
                if d.low then m.low,m.high=math.min(m.low or d.low,d.low),math.max(m.high or d.high,d.high) end
            end
            if d.points then m.points=m.points or {}; places(d.points,r,m.points) end
            if d.rows then
                m.rows=m.rows or {}; m.single=d.single
                local from=#m.rows
                places(d.rows,r,m.rows)
                for k=from+1,#m.rows do m.rows[k].s=((r[2]-r[1])+(r[4]-r[3]))/2/ns.WorkspaceHeat.CELLS end
            end
            if d.heat then
                m.sources=m.sources or {}
                cells(d,r,m.sources)
                m.max,m.mean=math.max(m.max or 0,d.max or 0),d.mean
            end
        end
    end
    sorted(self.routes)
    for _,m in ipairs(layers or {}) do if m.paths then sorted(m.paths) end end
    self.layers=layers
    if spots then self.spots={kind="points",points=spots,layer={kind="points"},alpha=0.95,plain=true} end
end

-- The question on the map of Azeroth, nil where no zone has a place on it. only: map ids to show (nil: all).
local kept=setmetatable({},{__mode="k"})
function W.group(groups,only)
    local world=C_Map and C_Map.GetMapRectOnMap
    if type(world)~="function" then return nil end
    local want
    if type(only)=="table" and #only>0 then want={}; for _,id in ipairs(only) do want[id]=true end end
    local key=want and table.concat(only,",") or "all"
    local own=kept[groups]
    if own and own[key] then return own[key] end
    local out={id=W.ID,world=true,count=0,points={},routes={},members={},load=build}
    for _,g in ipairs(groups) do
        if W.rect(g.id) and (not want or want[g.id]) then
            out.members[#out.members+1]=g
            out.count=out.count+(tonumber(g.count) or 0)
        end
    end
    own=own or {}; kept[groups]=own; own[key]=out
    return out
end
