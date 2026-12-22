local _,ns=...
-- R4-254 (owner 22.12.2026: "ein hero's path wie in zelda … das lässt sich mit dem zeitschieber verbinden"): the time of
-- what lies on a map as one line from start to end. Nights and breaks are shortened, so that the slider runs through what
-- happened and not through the hours in between. Pure arithmetic, UI/WorkspaceMapPlay.lua plays it.
local B={GAP=90,JUMP=4,MAX_EVENTS=4000}
ns.WorkspacePlayback=B

-- list: layers of a map (paths, points, rows). Returns the line, or nil when nothing has a time.
function B.build(list)
    local spans,paths,events={},{},{}
    for index,layer in ipairs(list) do if not layer.off then
        for _,entry in ipairs(layer.paths or {}) do
            local path=entry.src or entry
            local a,b=path[1],path[#path]
            if a and b and a[3] and b[3] and b[3]>=a[3] then
                spans[#spans+1]={a[3],b[3]}
                paths[#paths+1]={from=a[3],to=b[3],path=path,at=entry.at}
            end
        end
        for _,p in ipairs(layer.points or {}) do if p.t and #events<B.MAX_EVENTS then spans[#spans+1]={p.t,p.t}; events[#events+1]={t=p.t,layer=index,point=p} end end
        for _,p in ipairs(layer.rows or {}) do if p.t then spans[#spans+1]={p.t,p.t} end end
    end end
    if #spans==0 then return nil end
    table.sort(spans,function(a,b) if a[1]~=b[1] then return a[1]<b[1] end return a[2]<b[2] end)
    table.sort(paths,function(a,b) return a.from<b.from end)
    table.sort(events,function(a,b) return a.t<b.t end)
    local parts,total={},0
    local now
    for _,s in ipairs(spans) do
        if now and s[1]-now[2]<=B.GAP then now[2]=math.max(now[2],s[2])
        else
            if now then total=total+now[2]-now[1]+B.JUMP end
            now={s[1],s[2],total}
            parts[#parts+1]=now
        end
    end
    total=total+now[2]-now[1]
    return {parts=parts,total=math.max(1,total),paths=paths,events=events,from=parts[1][1],to=now[2]}
end
local function find(list,v,key)
    local a,b=1,#list
    while a<b do
        local m=math.ceil((a+b)/2)
        if list[m][key]<=v then a=m else b=m-1 end
    end
    return a
end
-- share of the line (0..1) -> time, and back
function B.time(line,p)
    local v=math.max(0,math.min(1,p))*line.total
    local part=line.parts[find(line.parts,v,3)]
    return math.min(part[2],part[1]+v-part[3])
end
function B.part(line,t)
    local part=line.parts[find(line.parts,t,1)]
    if t<part[1] then return 0 end
    return math.max(0,math.min(1,(part[3]+math.min(t,part[2])-part[1])/line.total))
end
-- where the player was at that time, in parts of the map (0..1); standing still between two ways
function B.place(line,t)
    if #line.paths==0 then
        local e=line.events[find(line.events,t,"t")]
        if e then return e.point.x,e.point.y end
        return nil
    end
    local w=line.paths[find(line.paths,t,"from")]
    local path=w.path
    local a,b=1,#path
    while a<b do
        local m=math.ceil((a+b)/2)
        if path[m][3]<=t then a=m else b=m-1 end
    end
    local p,q=path[a],path[a+1]
    local x,y=p[1],p[2]
    if q and t>p[3] and q[3]>p[3] then local f=math.min(1,(t-p[3])/(q[3]-p[3])); x,y=x+(q[1]-x)*f,y+(q[2]-y)*f end
    local S=ns.WorkspaceRoute.SCALE
    x,y=x/S,y/S
    if w.at then x,y=w.at[1]+x*(w.at[2]-w.at[1]),w.at[3]+y*(w.at[4]-w.at[3]) end
    return x,y,t>=w.from and t<=w.to
end
