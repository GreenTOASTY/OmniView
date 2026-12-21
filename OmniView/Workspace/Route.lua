local _,ns=...
-- Portable routes contain normalized integer coordinates in observation order.
-- No journal sequence, timestamp, actor identity or source row belongs in this format.
local R={MAX_POINTS=600,MAX_SEGMENTS=100,SCALE=100000}
ns.WorkspaceRoute=R

local function integer(v,min,max)
    return type(v)=="number" and v>=min and v<=max and v%1==0
end

local function list(t,min,max)
    if type(t)~="table" or #t<min or #t>max then return nil end
    for k in pairs(t) do if not integer(k,1,#t) then return nil end end
    for i=1,#t do if t[i]==nil then return nil end end
    return true
end

function R.validate(route)
    if type(route)~="table" or route.version~=1 or not list(route.segments,1,R.MAX_SEGMENTS) then return nil end
    for k in pairs(route) do if k~="version" and k~="segments" then return nil end end
    local points=0
    for _,segment in ipairs(route.segments) do
        if type(segment)~="table" or not integer(segment.map,1,2^31-1)
            or not list(segment.points,2,R.MAX_POINTS) then return nil end
        for k in pairs(segment) do if k~="map" and k~="points" then return nil end end
        for _,xy in ipairs(segment.points) do
            if not list(xy,2,2) or not integer(xy[1],0,R.SCALE) or not integer(xy[2],0,R.SCALE) then return nil end
        end
        points=points+#segment.points
        if points>R.MAX_POINTS then return nil end
    end
    return true
end

-- G02/E22: own paths of any length. A movement block is decoded once and thinned so that the position at
-- every moment stays within R.DETAIL of the recording; therefore speed and places in time can still be read
-- from the thinned path. The recording itself is not touched. Point: {x,y,time,rank,length,moving seconds}.
R.DETAIL=40
R.PAUSE=12
R.MAX_LINES=1500
R.RANK_NOW=2000
local PATHS=16

local function thin(points,from,to)
    local S=R.SCALE
    local function at(p) return math.floor(p.x*S+0.5),math.floor(p.y*S+0.5) end
    local keep={[from]=true,[to]=true}
    local stack,limit={from,to},R.DETAIL*R.DETAIL
    while #stack>0 do
        local b=table.remove(stack); local a=table.remove(stack)
        if b-a>1 then
            local pa,pb=points[a],points[b]
            local ax,ay=at(pa); local bx,by=at(pb)
            local span=pb.t-pa.t
            local worst,index=limit
            for k=a+1,b-1 do
                local p=points[k]
                local f=span>0 and (p.t-pa.t)/span or 0
                local x,y=at(p)
                local d=(x-ax-(bx-ax)*f)^2+(y-ay-(by-ay)*f)^2
                if d>worst then worst,index=d,k end
            end
            if index then
                keep[index]=true
                stack[#stack+1]=a; stack[#stack+1]=index
                stack[#stack+1]=index; stack[#stack+1]=b
            end
        end
    end
    local run={gap=points[from].gap}
    for k=from,to do
        if keep[k] then
            local x,y=at(points[k])
            run[#run+1]={x,y,points[k].t}
        end
    end
    return run
end

local function inside(p) return p.x>=0 and p.x<=1 and p.y>=0 and p.y<=1 end
local function compact(points)
    local runs,i={},1
    while i<=#points do
        local j=i
        if inside(points[i]) then
            while points[j+1] do
                local a,b=points[j],points[j+1]
                if b.gap or not inside(b) or b.t<a.t or b.t-a.t>R.PAUSE then break end
                j=j+1
            end
            runs[#runs+1]=thin(points,i,j)
        end
        i=j+1
    end
    return runs
end

local function trail()
    local s=ns.WorkspaceProvider.state
    local T=s.trail
    if not T then
        T={blocks={},queue={},queued={},paths={},order={},rev=0,jobs={},ranking={}}
        s.trail=T
    end
    return T,s
end

local function load(T,r,failed)
    if r.trackDay and failed[r.trackDay] then return nil end
    local points,known=ns.WorkspaceProvider.points(r)
    if not known then
        if r.trackDay then failed[r.trackDay]=true end
        return nil
    end
    T.blocks[r.seq]=compact(points)
    T.rev=T.rev+1
    return true
end

-- R4-224 (21.12.2026): a block whose archive segment is still packed needs that segment opened first (in the
-- game up to 90 ms at once). Such blocks are loaded in the following frames, and the segment is opened there in
-- small steps (the same pause as the index uses). The result is the same; only the moment differs.
local function heavy(r)
    local v=ns.WorkspaceProvider.state.view
    return not r.archiveRoute and type(v)=="table" and type(v.NeedsDecode)=="function" and v:NeedsDecode(r.seq,true) or false
end
local function warm(r,pause)
    local v=ns.WorkspaceProvider.state.view
    if r.archiveRoute or type(v)~="table" or type(v.NeedsDecode)~="function" then return end
    if v:NeedsDecode(r.seq,true) then v:Prefetch(r.seq,pause,true) end
    local row=v:Get(r.seq)
    local anchor=row and row.fields and row.fields.anchor
    if type(anchor)=="number" and v:NeedsDecode(anchor) then v:Prefetch(anchor,pause) end
end

-- The loader: queued blocks, then background jobs (ranking a long period), a few milliseconds per frame.
local function clocked()
    local timer=C_Timer and type(C_Timer.After)=="function" and C_Timer.After
    local clock=timer and type(debugprofilestop)=="function" and debugprofilestop
    return timer,clock
end
local function run(T,s)
    if T.running then return end
    local P=ns.WorkspaceProvider
    local timer,clock=clocked()
    T.running=true
    local frames,lost,worker,till,begun,used=0,{},nil,0,nil,nil
    local function pause() if clock()>=till then coroutine.yield() end end
    local function work()
        while true do
            local r=table.remove(T.queue,1)
            if r then
                T.queued[r.seq]=nil
                if not T.blocks[r.seq] then warm(r,pause); load(T,r,lost) end
            else
                local job=table.remove(T.jobs,1)
                if not job then return end
                job(pause)
            end
            pause()
        end
    end
    local function tick()
        if P.state~=s then return end
        -- R4-224: the same share of a frame as the index (more while standing still)
        local now=clock()
        till=now+(begun and P.frameMs(now-begun,used) or P.FRAME_MS)
        begun=now
        frames=frames+1
        worker=worker or coroutine.create(work)
        local ok,err=coroutine.resume(worker)
        if not ok or coroutine.status(worker)=="dead" then worker=nil end
        if not ok and ns.Diag then ns.Diag.error("route","loading paths: %s",tostring(err):sub(1,160)) end
        used=clock()-now
        if worker or #T.queue>0 or #T.jobs>0 then timer(0,tick) else T.running=nil end
        if not T.running or frames%240==0 then P.touch() end
    end
    timer(0,tick)
end

-- Newest blocks first; what does not fit into this frame follows in the next ones.
local function decode(list)
    local P=ns.WorkspaceProvider
    local T,s=trail()
    local _,clock=clocked()
    local stop=clock and clock()+2*P.FRAME_MS
    local failed,missing,busy={},false,false
    for i=#list,1,-1 do
        local r=list[i]
        if not T.blocks[r.seq] then
            if busy or stop and (clock()>=stop or heavy(r)) then
                busy=true
                if not T.queued[r.seq] then T.queued[r.seq]=true; T.queue[#T.queue+1]=r end
            elseif not load(T,r,failed) then missing=true end
        end
    end
    if busy then run(T,s) end
    return busy,missing
end

-- rank: up to which tolerance a point belongs to the simplified line (one pass for every zoom level)
local function rank(path,pause)
    local n=#path
    local length,moving=0,0
    path[1][5],path[1][6]=0,0
    for k=2,n do
        local a,b=path[k-1],path[k]
        local dx,dy,dt=b[1]-a[1],b[2]-a[2],b[3]-a[3]
        local d=math.sqrt(dx*dx*2.25+dy*dy) -- maps are 3:2
        length=length+d
        if d>0 and dt>0 and d/dt>=10 then moving=moving+dt end
        b[4],b[5],b[6]=0,length,moving
    end
    path[1][4],path[n][4]=math.huge,math.huge
    local stack={1,n,math.huge}
    while #stack>0 do
        local cap=table.remove(stack); local b=table.remove(stack); local a=table.remove(stack)
        if b-a>1 then
            local ax,ay=path[a][1],path[a][2]
            local dx,dy=path[b][1]-ax,path[b][2]-ay
            local q=dx*dx+dy*dy
            local worst,index=-1,nil
            for k=a+1,b-1 do
                local x,y=path[k][1]-ax,path[k][2]-ay
                local f=q>0 and math.max(0,math.min(1,(x*dx+y*dy)/q)) or 0
                local d=(x-f*dx)^2+(y-f*dy)^2
                if d>worst then worst,index=d,k end
            end
            if pause and b-a>64 then pause() end
            local r=math.min(cap,math.sqrt(worst))
            path[index][4]=r
            stack[#stack+1]=a; stack[#stack+1]=index; stack[#stack+1]=r
            stack[#stack+1]=index; stack[#stack+1]=b; stack[#stack+1]=r
        end
    end
    return path
end

-- Joins blocks to paths one after the other, so new blocks at the end can be added to an earlier result (R4-224,
-- 21.12.2026: a map refreshed after every new waypoint joined and ranked all paths of its period again, up to
-- 150 ms per refresh in the game). Only paths that were started or extended are ranked again.
local function joiner() return {paths={},touched={}} end
local function feed(J,b)
    if not b then J.path=nil; return end
    for _,run in ipairs(b.runs) do
        local path=J.path
        local p,last=run[1],path and path[#path]
        -- a gap, another session, a pause or a jump in time starts a new path
        if not last or run.gap or J.before~=b.session or p[3]<last[3] or p[3]-last[3]>R.PAUSE then
            path={session=b.session,map=b.map,actor=b.actor}
            J.paths[#J.paths+1]=path
            J.path=path
        end
        for _,q in ipairs(run) do
            path[#path+1]={q[1],q[2],q[3]}
        end
        J.touched[path]=true
        J.before=b.session
    end
    if #b.runs==0 then J.path=nil end
end
local function settle(J,pause)
    for _,p in ipairs(J.paths) do if J.touched[p] then rank(p,pause); if pause then pause() end end end
    J.touched={}
    return J.paths
end
local function joinRuns(blocks)
    local J=joiner()
    for _,b in ipairs(blocks) do feed(J,b) end
    return settle(J)
end

local function between(a,b,t)
    local f=b[3]>a[3] and (t-a[3])/(b[3]-a[3]) or 0
    local function mix(i) return a[i]+(b[i]-a[i])*f end
    return {math.floor(mix(1)+0.5),math.floor(mix(2)+0.5),t,math.huge,mix(5),mix(6)}
end
-- part of a path inside the period; a path completely inside is returned as it is
local function clip(path,from,to)
    local n=#path
    if path[1][3]>=from and path[n][3]<=to then return path end
    if path[n][3]<from or path[1][3]>to then return nil end
    local out={session=path.session,map=path.map,actor=path.actor}
    for k=1,n do
        local p,prior=path[k],path[k-1]
        if prior and prior[3]<from and p[3]>from then out[#out+1]=between(prior,p,from) end
        if p[3]>=from and p[3]<=to then out[#out+1]=p end
        if prior and prior[3]<to and p[3]>to then out[#out+1]=between(prior,p,to) end
    end
    if #out==0 then return nil end
    return out
end

local function moved(path)
    local a=path[1]
    for k=2,#path do
        if (path[k][1]-a[1])^2+(path[k][2]-a[2])^2>=150^2 then return true end
    end
end

-- Own paths of one map (nil = all maps) and character (nil = all) in the period, oldest first.
-- Second result: {busy=..., missing=...}.
-- A route can extend beyond the general history window without expanding that window.
function R.records(from,to)
    local P,H=ns.WorkspaceProvider,ns.WorkspaceHistory
    local current=P.state.records.movement
    local old,partial
    if H then old,partial=H.oldRoutes(from,to) end
    if not old or #old==0 then return current,partial end
    local all={}
    for _,r in ipairs(old) do all[#all+1]=r end
    for _,r in ipairs(current) do all[#all+1]=r end
    return all,partial
end

function R.tracks(map,actor,from,to,scope)
    local P,Q=ns.WorkspaceProvider,ns.WorkspaceQuery
    local T,s=trail()
    local passes=Q.matchesScope("movement",scope)
    local list,marks={},{}
    local records,partial=R.records(from,to+32)
    for _,r in ipairs(records) do
        if r.t>=from and r.t<=to+32 and (actor==nil or r.actor==actor) and integer(r.map,1,2^31-1) then
            if (map==nil or r.map==map) and passes(r) then
                list[#list+1]=r; marks[#marks+1]=r
            elseif marks[#marks] then marks[#marks+1]=false end
        end
    end
    local state={}
    state.busy,state.missing=decode(list)
    state.missing=state.missing or partial
    local first,last=list[1],list[#list]
    local where=type(scope)=="table" and scope.where or false
    local key=Q.serialize({map or false,actor or false,where,first and first.seq or 0,last and last.seq or 0,#list,T.rev})
    local paths=T.paths[key]
    local base=Q.serialize({map or false,actor or false,where})
    T.held=T.held or {}
    -- R4-224 (21.12.2026): while blocks are still loading, the paths are not joined again at every refresh (in the
    -- game up to 140 ms each time, every second until the map was complete). The last complete result stays
    -- visible; the status says that more is coming. Joined once everything is there.
    if not paths and (state.busy or T.ranking[base]) then paths,state.busy=T.held[base] or {},true end
    if not paths then
        local function block(r)
            local runs=r and T.blocks[r.seq]
            if r and not runs then T.partial=true end
            return runs and {runs=runs,session=r.session,map=r.map,actor=r.actor} or false,not r or runs~=nil
        end
        -- another map or character in between ends the path
        local function add(J,b)
            local a=J.last
            if a and b and (a.map~=b.map or a.actor~=b.actor) then feed(J,false) end
            feed(J,b)
            J.last=b
        end
        T.joined=T.joined or {}
        local J=T.joined[base]
        local function seqOf(r) return r and r.seq or false end
        -- the same blocks as last time and only new ones behind them: those are added (same result as anew)
        if not (J and J.complete and #marks>=J.n and J.n>0 and seqOf(marks[1])==J.first and seqOf(marks[J.n])==J.lastSeq) then
            J=joiner(); J.n,J.complete=0,true
            T.joined[base]=J
        end
        for i=J.n+1,#marks do
            local b,known=block(marks[i])
            if not known then J.complete=false end
            add(J,b)
        end
        J.n,J.first,J.lastSeq=#marks,seqOf(marks[1]),seqOf(marks[#marks])
        local function finish()
            local done={}
            for i,p in ipairs(J.paths) do done[i]=p end
            T.paths[key]=done
            T.held[base]=done
            T.order[#T.order+1]=key
            if #T.order>PATHS then T.paths[table.remove(T.order,1)]=nil end
            return done
        end
        -- R4-224: many new points (the first drawing of a long period: in the game over 100 ms) are ranked in the
        -- background; until then the last complete result stays visible
        local points=0
        for p in pairs(J.touched) do points=points+#p end
        local timer=clocked()
        if timer and points>R.RANK_NOW then
            T.ranking[base]=J
            T.jobs[#T.jobs+1]=function(pause)
                settle(J,pause)
                finish()
                if T.ranking[base]==J then T.ranking[base]=nil end
            end
            run(T,s)
            state.busy=true
            paths=T.held[base] or {}
        else
            settle(J)
            paths=finish()
        end
    end
    local out={}
    for _,path in ipairs(paths) do
        local part=clip(path,from,to)
        if part then out[#out+1]=part end
    end
    -- the block being recorded right now
    local current=ns.MovementJournal and ns.MovementJournal.pending()
    if current and current.t and (actor==nil or current.actor==actor) and (map==nil or current.map==map)
        and integer(current.map,1,2^31-1) and passes(current) then
        local live=joinRuns({{runs=compact((P.points(current))),session=current.session,map=current.map,actor=current.actor}})
        local prior=paths[#paths]
        local head,tail=live[1],prior and prior[#prior]
        if head and tail and marks[#marks] and prior.session==head.session and prior.map==head.map and prior.actor==head.actor
            and head[1][3]>=tail[3] and head[1][3]-tail[3]<=R.PAUSE then
            table.insert(head,1,{tail[1],tail[2],tail[3]})
            rank(head)
        end
        for _,path in ipairs(live) do
            local part=clip(path,from,to)
            if part then out[#out+1]=part end
        end
    end
    return out,state
end

-- Position at a moment, from paths of one session in order of time: the place at the start of the span, or
-- the first known one inside it.
function R.position(paths,start,stop,hint)
    for i=hint or 1,#paths do
        local path=paths[i]
        if path[#path][3]>=start then
            if path[1][3]>stop then return nil,i end
            if path[1][3]>=start then return path[1],i end
            local a,b=1,#path
            while b-a>1 do
                local m=math.floor((a+b)/2)
                if path[m][3]<=start then a=m else b=m end
            end
            return between(path[a],path[b],start),i
        end
    end
    return nil,#paths+1
end

-- Tolerance (map units) at which all paths together need at most `lines` lines, at least `least`.
function R.tolerance(paths,least,lines)
    local ranks={}
    for _,path in ipairs(paths) do
        for k=2,#path-1 do if path[k][4]>least then ranks[#ranks+1]=path[k][4] end end
    end
    local room=lines-#paths
    if #ranks<=room then return least end
    table.sort(ranks,function(a,b) return a>b end)
    return ranks[math.max(1,room)]
end

-- The static, shareable form: no times, at most MAX_POINTS points. Longer ways are simplified further.
function R.capture(range,actor)
    local P,Q=ns.WorkspaceProvider,ns.WorkspaceQuery
    if not P.ensure() then return nil,"indexing" end
    local from,to=Q.resolveRange(nil,range)
    local paths,state=R.tracks(nil,actor,from,to)
    if state.busy then return nil,"indexing" end
    if state.missing then return nil,"history" end
    local coverage=P.coverage("movement",from,to+32)
    if coverage.historyMissing then return nil,"history" end
    local list={}
    for _,path in ipairs(paths) do if moved(path) then list[#list+1]=path end end
    if #list==0 then return nil,"empty" end
    if #list>R.MAX_SEGMENTS then return nil,"limit" end
    local tolerance=R.tolerance(list,0,R.MAX_POINTS-#list)
    local segments={}
    for _,path in ipairs(list) do
        local points={}
        for k,p in ipairs(path) do
            local prior=points[#points]
            if (k==#path or p[4]>tolerance or tolerance==0) and not (prior and prior[1]==p[1] and prior[2]==p[2]) then
                points[#points+1]={p[1],p[2]}
            end
        end
        if #points>=2 then segments[#segments+1]={map=path.map,points=points} end
    end
    local route={version=1,segments=segments}
    if not R.validate(route) then return nil,"limit" end
    return route
end

function R.groups(route)
    local out,byMap={},{}
    for _,segment in ipairs(route.segments) do
        local group=byMap[segment.map]
        if not group then
            group={id=segment.map,points={},routes={}}
            byMap[segment.map]=group
            out[#out+1]=group
        end
        group.routes[#group.routes+1]=segment.points
    end
    return out
end


-- R4-12: derived only in memory. A shared definition contains no points or session IDs.
function R.live(map,actor,range,options,scope)
    local P,Q=ns.WorkspaceProvider,ns.WorkspaceQuery
    if not integer(map,1,2^31-1) then return {},{status="empty"} end
    local group={id=map,points={},routes={},fights={},coins={},count=0}
    if not actor then return {group},{status="empty"} end
    if not P.ensure() then return {group},{status="indexing"} end
    local from,to=Q.resolveRange(nil,range)
    local coverage={status="ok"}
    local function source(id)
        local untilTime=id=="movement" and to+32 or to
        local c=P.coverage(id,from,untilTime)
        if c.historyMissing or c.recordingOff then coverage.status="partial" end
        coverage.historyMissing=coverage.historyMissing or c.historyMissing
        coverage.recordingOff=coverage.recordingOff or c.recordingOff
        return P.records(id,from,untilTime),Q.matchesScope(id,scope)
    end
    local fights={}
    if options.combat then
        local list,passes=source("combat_intervals")
        for _,r in ipairs(list) do
            if r.actor==actor and r.map==map and r.start>=from and r.t<=to and passes(r) then
                local bucket=fights[r.session] or {}
                fights[r.session]=bucket
                bucket[#bucket+1]=r
            end
        end
    end
    if options.path or options.combat then
        local paths,state=R.tracks(map,actor,from,to,scope)
        local c=P.coverage("movement",from,to+32)
        if state.missing or c.historyMissing then coverage.historyMissing=true end
        if state.missing or c.historyMissing or c.recordingOff then coverage.status="partial" end
        coverage.recordingOff=coverage.recordingOff or c.recordingOff
        if state.busy then coverage.status="indexing" end
        local bySession={}
        for _,path in ipairs(paths) do
            if options.combat then
                local list=bySession[path.session] or {}
                bySession[path.session]=list
                list[#list+1]=path
            end
        end
        for i=#paths,1,-1 do
            if options.path and moved(paths[i]) then group.routes[#group.routes+1]=paths[i] end
        end
        for session,bucket in pairs(fights) do
            local hint
            for _,r in ipairs(bucket) do
                local p
                p,hint=R.position(bySession[session] or {},r.start,r.t,hint)
                if p then group.fights[#group.fights+1]={x=p[1]/R.SCALE,y=p[2]/R.SCALE}
                elseif coverage.status=="ok" then coverage.status="partial" end
            end
        end
    end
    if options.gold then
        local list,passes=source("money")
        for _,r in ipairs(list) do
            if r.actor==actor and r.cause=="loot" and r.amount>0 and r.t>=from and r.t<=to and passes(r) then
                if r.map==map and r.x and r.y then
                    group.coins[#group.coins+1]={x=r.x,y=r.y,amount=r.amount}
                elseif r.map==map or not r.map then coverage.status="partial" end
            end
        end
    end
    return {group},coverage
end

-- Merge overlapping screen labels. Accumulate in copper, then format once per visible group.
function R.clusters(points,width,height,boxW,boxH)
    local out={}
    -- Keep the number of labels bounded even on very large zoomed maps.
    local w,h=math.min(width,math.max(boxW,width/15)),math.min(height,math.max(boxH,height/12))
    local function place(p)
        p.left=math.max(0,math.min(width-math.min(width,boxW),p.x/p.n*width-math.min(width,boxW)/2))
        p.top=math.max(0,math.min(height-math.min(height,boxH),p.y/p.n*height-math.min(height,boxH)/2))
    end
    for _,v in ipairs(points) do
        local p={x=v.x,y=v.y,n=1,amount=v.amount or 0}
        place(p)
        local i=1
        while i<=#out do
            local other=out[i]
            if math.abs(p.left-other.left)<w and math.abs(p.top-other.top)<h then
                p.x,p.y,p.n,p.amount=p.x+other.x,p.y+other.y,p.n+other.n,p.amount+other.amount
                table.remove(out,i)
                place(p)
                i=1
            else i=i+1 end
        end
        out[#out+1]=p
    end
    return out
end
