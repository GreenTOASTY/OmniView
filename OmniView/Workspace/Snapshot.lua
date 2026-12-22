local _,ns=...
-- R4-225 (owner 22.12.2026: "cpu auslastung oftmals auf 25-30%"): until now every login and every /reload read all
-- 950,000 rows again and worked out the same index. The finished index is now kept, packed, with the character
-- (OmniViewDBChar.index, a file of its own); the next start opens it and reads only the rows after it.
-- It is only a copy of what the rows say: whenever anything does not fit exactly, it is dropped and the index is
-- built from the rows as before. Long texts are the same objects as in the index, they take no memory twice; short
-- ones are joined, because the client allows 262143 different texts and numbers in a file (see Guard.lua).
local S={FORMAT=1,EVERY=30000,MAX_STRINGS=100000,CHUNK=6000,SHORT=48,JOIN=250}
ns.WorkspaceSnapshot=S
local P=ns.WorkspaceProvider
local byte,char,concat,floor,format,sub=string.byte,string.char,table.concat,math.floor,string.format,string.sub

-- 91 printable characters without backslash and quotes: 35..91 and 93..126
local CH,DI={},{}
for i=0,90 do local b=i<57 and i+35 or i+36; CH[i]=char(b); DI[b]=i end
-- Tokens: 0..59 number, difference -30..29 to the number before in the same column; 61..69 and 70..78 difference with
-- 1..9 digits, up and down; then:
local FLOAT,YES,NO,LONG,TEXT,SAME,REF,NEW,COMBO,SCALED=79,80,81,82,83,84,85,86,87,88
local RECORD,ARRAY,MAP,CHARACTERS=0,1,2,6        -- +3: with a shared table of faction, class, race and sex behind it
-- Belongs to the running session or is worked out again:
local PASSING={fill=1,fillUntil=1,rawRec=1,rawUsed=1,rawFrom=1,rawJobs=1,rawMissing=1,view=1,decoder=1,building=1,ready=1,stepAt=1,lastBegin=1,
    lastUsed=1,budget=1,buildId=1,generation=1,catchUp=1,refs=1,from=1,gap=1,skipped=1,archived=1,limited=1,damaged=1,
    frozen=1,restored=1,snapshotTried=1,keptOnce=1,swept=1,stream=1,trackRange=1,trail=1,trackJob=1,trackNew=1}
S.PASSING=PASSING

local function own()
    if type(UnitGUID)~="function" then return "" end
    local ok,guid=pcall(UnitGUID,"player")
    if not ok then return "" end
    if ns.Economy and ns.Economy.text then guid=ns.Economy.text(guid) end
    return type(guid)=="string" and guid or ""
end
-- What the last row says. A file from a backup or merged from two computers has another one there.
local function mark(src,seq)
    local ok,row=pcall(src.Get,src,seq)
    if not ok or not row then return nil end
    return tostring(row.type).."|"..tostring(row.observedAt).."|"..tostring(row.session).."|"..tostring(row.actor)
end
local function home() return type(OmniViewDBChar)=="table" and OmniViewDBChar or nil end
function S.drop() local h=home(); if h then h.index=nil end end

-- 1. Packing. pause() may stop between two values; the index stands still meanwhile (P.state.frozen).
function S.pack(state,sources,pause)
    local out,n,chunks={},0,{}
    local strings,longs,stringId,tables,tableId,shapes,shapeId={},{},{},0,{},{},{}
    local characters=getmetatable(state.characters)
    local function digits(v,count)
        for i=count,1,-1 do
            local p=91^(i-1)
            local d=floor(v/p)
            n=n+1; out[n]=CH[d]; v=v-d*p
        end
    end
    local looked=0
    -- id > 0: number of a short text, id < 0: of a long one
    local function text(s)
        local id=stringId[s]
        if not id then
            local list=#s<=S.SHORT and strings or longs
            id=#list+1
            if list==longs and id>S.MAX_STRINGS or id>=91^3 then error("too many strings",0) end
            -- a long text stays the same object unless the file could not hold it
            local odd=list==longs and (s:find("[%z\26]") or byte(s,1)==29) or list==strings and s:find("[%z\26\29\30]")
            looked=looked+#s
            if looked>50000 then looked=0; if pause then pause() end end
            list[id]=odd and "\29"..s:gsub("[%z\26\29\30]",function(c) return "\29"..char(byte(c)+64) end) or s
            if list==longs then id=-id end
            stringId[s]=id
        end
        return id
    end
    local function number(d)
        if d>=-30 and d<30 then n=n+1; out[n]=CH[d+30]; return end
        local base=60
        if d<0 then d,base=-d,69 end
        local count,top=1,91
        while d>=top do count,top=count+1,top*91 end
        if count>9 then error("number too large",0) end
        n=n+1; out[n]=CH[base+count]
        digits(d,count)
    end
    local function float(v)
        for k=1,3 do
            local p=100^k
            local i=floor(v*p+0.5)
            if i/p==v and i<1e14 and i>-1e14 then out[n+1],out[n+2]=CH[SCALED],CH[k]; n=n+2; number(i); return end
        end
        if v~=v or v==math.huge or v==-math.huge then error("not a number",0) end
        local s=format("%.17g",v)
        out[n+1],out[n+2],out[n+3]=CH[FLOAT],CH[#s],s; n=n+3
    end
    local value
    local function shape(keys)
        table.sort(keys)
        local name=concat(keys,"\30")
        local sh=shapeId[name]
        if not sh then
            sh={id=#shapes+1,keys=keys,pn={},ps={}}
            if sh.id>=91*91 then error("too many shapes",0) end
            shapeId[name]=sh
            local ids={}
            for i,k in ipairs(keys) do
                ids[i]=text(k); sh.pn[i]=0
            end
            shapes[sh.id]=ids
        end
        return sh
    end
    local function whole(t)
        tables=tables+1
        tableId[t]=tables
        if tables%32==0 and pause then pause() end
        local meta=getmetatable(t)
        if rawget(t,"__index")==t then
            n=n+1; out[n]=CH[COMBO]
            local pn,ps=0
            for _,k in ipairs({"faction","class","race","sex"}) do
                local v=rawget(t,k)
                pn,ps=value(v==nil and "\1" or v,pn,ps)
            end
            return
        end
        n=n+1; out[n]=CH[NEW]
        local keys,count,simple,list,top={},0,true,true,0
        for k in pairs(t) do
            count=count+1; keys[count]=k
            if type(k)~="string" or #k>S.SHORT then simple=false end
            if type(k)~="number" or k<1 or k%1~=0 then list=false elseif k>top then top=k end
        end
        local kind=simple and count>0 and count<=48 and RECORD or list and top==count and ARRAY or MAP
        if meta==characters and meta then kind,simple=CHARACTERS,false
        elseif meta then
            if rawget(meta,"__index")~=meta then error("unknown metatable",0) end
            kind=kind+3
        end
        n=n+1; out[n]=CH[kind]
        if kind==CHARACTERS then number(count) kind=MAP
        elseif meta then value(meta,0); kind=kind-3; if kind~=RECORD then number(count) end
        elseif kind~=RECORD then number(count) end
        if kind==RECORD then
            local sh=shape(keys)
            digits(sh.id,2)
            local pn,ps,list=sh.pn,sh.ps,sh.keys
            for i=1,count do
                local a,b=value(rawget(t,list[i]),pn[i],ps[i])
                pn[i],ps[i]=a,b
            end
        elseif kind==ARRAY then
            local pn,ps=0
            for i=1,count do pn,ps=value(t[i],pn,ps) end
        else
            local kn,vn,ks,vs=0,0
            for i=1,count do
                local k=keys[i]
                kn,ks=value(k,kn,ks)
                vn,vs=value(rawget(t,k),vn,vs)
            end
        end
    end
    value=function(v,pn,ps)
        if n>S.CHUNK then chunks[#chunks+1]=concat(out,"",1,n); n=0; if pause then pause() end end
        local t=type(v)
        if t=="number" then
            if v%1==0 and v<1e15 and v>-1e15 then number(v-pn); return v,ps end
            float(v)
        elseif t=="string" then
            if v==ps then n=n+1; out[n]=CH[SAME]
            else
                local id=text(v)
                n=n+1; out[n]=CH[id>0 and TEXT or LONG]
                digits(id>0 and id or -id,3)
            end
            return pn,v
        elseif t=="boolean" then n=n+1; out[n]=CH[v and YES or NO]
        elseif t=="table" then
            local id=tableId[v]
            if id then n=n+1; out[n]=CH[REF]; digits(id,4) else whole(v) end
        else error("cannot keep a "..t,0) end
        return pn,ps
    end
    local top={}
    for k,v in pairs(state) do if not PASSING[k] and k~="records" then top[k]=v end end
    top.records={}
    for id,list in pairs(state.records) do
        if id~="combat_events" and (type(list)~="table" or next(list)~=nil) then top.records[id]=list end
    end
    top.names={}
    for id in pairs(state.rawSeq) do
        local src=sources[id]
        if src and src.generic then top.names[id]={p=src.generic,name=src.genericName} end
    end
    value(top,0)
    chunks[#chunks+1]=concat(out,"",1,n)
    local lines={}
    for i,ids in ipairs(shapes) do
        n=0
        for _,id in ipairs(ids) do digits(id,3) end
        lines[i]=concat(out,"",1,n)
    end
    local joined={}
    for i=1,#strings,S.JOIN do joined[#joined+1]=concat(strings,"\30",i,math.min(#strings,i+S.JOIN-1)).."\30"; if pause then pause() end end
    return {short=joined,long=longs,shapes=lines,code=chunks,tables=tables}
end

-- 2. Opening. Returns the table of S.pack; a damaged text raises an error, the caller builds from the rows then.
function S.open(data,combo,pause)
    local function back(s)
        if byte(s,1)~=29 then return s end
        return (sub(s,2):gsub("\29(.)",function(c) return char(byte(c)-64) end))
    end
    local strings,longs,n={},{},0
    for _,text in ipairs(data.short) do
        for s in text:gmatch("([^\30]*)\30") do n=n+1; strings[n]=back(s) end
        if pause then pause() end
    end
    for i,s in ipairs(data.long) do longs[i]=back(s); if i%1000==0 and pause then pause() end end
    local shapes={}
    for i,line in ipairs(data.shapes) do
        local sh={pn={},ps={}}
        for k=1,#line/3 do
            local a,b,c=byte(line,3*k-2,3*k)
            sh[k],sh.pn[k]=strings[DI[a]*8281+DI[b]*91+DI[c]],0
        end
        shapes[i]=sh
    end
    local code,at,text,pos,len=data.code,1,data.code[1],1,#data.code[1]
    local tables,count={},0
    local value
    local function digits(k)
        local v=0
        for i=pos,pos+k-1 do v=v*91+DI[byte(text,i)] end
        pos=pos+k
        return v
    end
    local function number()
        local c=DI[byte(text,pos)]
        pos=pos+1
        if c<60 then return c-30 elseif c<70 then return digits(c-60) else return -digits(c-69) end
    end
    local function whole(combined)
        count=count+1
        if count%64==0 and pause then pause() end
        local id=count
        if combined then
            local f,pn,ps={},0
            for i=1,4 do
                local v
                v,pn,ps=value(pn,ps)
                if v~="\1" then f[i]=v end
            end
            local t=combo(f[1],f[2],f[3],f[4])
            tables[id]=t
            return t
        end
        local kind=DI[byte(text,pos)]
        pos=pos+1
        local t
        if kind==CHARACTERS then t,kind=ns.JournalStore.Characters(),MAP
        else t={} end
        tables[id]=t
        if kind>2 then setmetatable(t,(value(0))); kind=kind-3 end
        if kind==RECORD then
            local sh=shapes[digits(2)]
            local pn,ps=sh.pn,sh.ps
            for i=1,#sh do
                local v
                v,pn[i],ps[i]=value(pn[i],ps[i])
                rawset(t,sh[i],v)
            end
        elseif kind==ARRAY then
            local pn,ps=0
            for i=1,number() do t[i],pn,ps=value(pn,ps) end
        else
            local kn,vn,ks,vs=0,0
            for _=1,number() do
                local k,v
                k,kn,ks=value(kn,ks)
                v,vn,vs=value(vn,vs)
                rawset(t,k,v)
            end
        end
        return t
    end
    value=function(pn,ps)
        if pos>len then at=at+1; text=code[at]; pos,len=1,#text; if pause then pause() end end
        local c=DI[byte(text,pos)]
        pos=pos+1
        if c<60 then local v=pn+c-30; return v,v,ps
        elseif c<70 then local v=pn+digits(c-60); return v,v,ps
        elseif c<79 then local v=pn-digits(c-69); return v,v,ps
        elseif c==SAME then return ps,pn,ps
        elseif c==TEXT then
            local x,y,z=byte(text,pos,pos+2)
            pos=pos+3
            local v=strings[DI[x]*8281+DI[y]*91+DI[z]]
            if v==nil then error("unknown string",0) end
            return v,pn,v
        elseif c==LONG then
            local v=longs[digits(3)]
            if v==nil then error("unknown string",0) end
            return v,pn,v
        elseif c==NEW then return whole(),pn,ps
        elseif c==COMBO then return whole(true),pn,ps
        elseif c==REF then
            local v=tables[digits(4)]
            if v==nil then error("unknown table",0) end
            return v,pn,ps
        elseif c==YES then return true,pn,ps
        elseif c==NO then return false,pn,ps
        elseif c==SCALED then local p=100^digits(1); return number()/p,pn,ps
        elseif c==FLOAT then
            local k=digits(1)
            local v=tonumber(sub(text,pos,pos+k-1))
            pos=pos+k
            if not v then error("unknown number",0) end
            return v,pn,ps
        end
        error("unknown token "..tostring(c),0)
    end
    local top=value(0)
    if count~=data.tables or at~=#code or pos~=len+1 then error("wrong length",0) end
    return top
end

-- 3. When it fits. src: the rows as the index reads them; covered, first: what the history holds.
function S.usable(st,src,covered,first)
    local h=home()
    local d=h and h.index
    if type(d)~="table" then return nil end
    local why
    if d.format~=S.FORMAT or d.version~=ns.constants.INDEX then why="version"
    elseif type(d.short)~="table" or type(d.long)~="table" or type(d.shapes)~="table" or type(d.code)~="table" or type(d.code[1])~="string" then why="form"
    elseif d.stream~=st.data.stream then why="journal"
    elseif d.guid~=own() then why="character"
    elseif d.first~=first then why="period"
    elseif type(d.upto)~="number" or d.upto>st.size or d.upto<first then why="rows"
    elseif st.base>covered then why="gap"       -- rows neither in the file nor in the history: the index must show that
    elseif mark(src,d.upto)~=d.mark then why="last row" end
    if why then
        S.drop()
        if ns.Diag then ns.Diag.info("provider","kept index dropped: %s",why) end
        return nil
    end
    return d
end
-- Runs work(pause) over frames with the share all loading has per frame; done(ok,result).
local function overFrames(s,work,done)
    local timer=C_Timer and C_Timer.After
    local clock=type(debugprofilestop)=="function" and debugprofilestop
    local used,stop,most,frames=0,nil,0,0
    local co=coroutine.create(work)
    local pause=timer and clock and function() if clock()>=stop then coroutine.yield() end end or nil
    local spent
    local function step()
        if P.state~=s then return done(false,"replaced") end
        s.stepAt=type(GetTime)=="function" and GetTime() or s.stepAt
        local a=clock and clock()
        if a then stop=P.stopAt() end
        local ok,result=coroutine.resume(co,pause)
        if a then spent=clock()-a; used=used+spent; most=math.max(most,spent); frames=frames+1; P.watched(spent,false) end
        if ok and coroutine.status(co)~="dead" then P.later(step,"kept index"); return end
        return done(ok,result,used,frames,most)
    end
    if pause then P.later(step,"kept index") else step() end
end
-- Fills the empty state s from the kept index. done() is called in every case.
function S.restore(s,d,done)
    overFrames(s,function(pause) return S.open(d,P.inside.combo,pause) end,function(ok,top,used,frames,most)
        if top=="replaced" and not ok then return end
        if ok and type(top)=="table" and top.upto==d.upto and type(top.records)=="table" and type(top.names)=="table" then
            local st=ns.ReloadedJournal.store
            for id,list in pairs(top.records) do s.records[id]=list end
            for id,x in pairs(top.names) do P.inside.genericSource(id,x.p,x.name) end
            for kind in pairs(top.rawKey) do P.inside.rawSource(kind,st.schemas and st.schemas[kind]) end
            top.records,top.names=nil,nil
            for k,v in pairs(top) do s[k]=v end
            s.restored=d.upto
        else S.drop() end
        if ns.Diag then (s.restored and ns.Diag.info or ns.Diag.warn)("provider","kept index %s upto=%s tables=%s ms=%.0f frames=%d stepMax=%.0f",
            s.restored and "opened" or "unreadable: "..tostring(top):sub(1,80),tostring(d.upto),tostring(d.tables),used or 0,frames or 0,most or 0) end
        done()
    end)
end
-- After a build that read many rows: keep it for the next start. The index stands still for the moment.
function S.keep(s,st,src,covered,first,done)
    local h=home()
    local H=ns.WorkspaceHistory
    if S.off or not h or H and H.differs or st.base>covered or s.damaged or s.missingBagSamples or s.indexErrors or s.upto<1
        or s.restored and s.upto-s.restored<S.EVERY then return done() end
    local kept={format=S.FORMAT,version=ns.constants.INDEX,stream=st.data.stream,guid=own(),first=first,upto=s.upto,mark=mark(src,s.upto)}
    if not kept.mark then return done() end
    s.frozen=true
    overFrames(s,function(pause) return S.pack(s,P.sources,pause) end,function(ok,data,used,frames,most)
        s.frozen=nil
        if data=="replaced" and not ok then return end
        -- the history can have turned out not to fit meanwhile (Offload.lua)
        if ok and not (H and H.differs) then
            for k,v in pairs(data) do kept[k]=v end
            h.index=kept
            s.restored=s.upto
        elseif not ok then S.off=true; S.drop() end
        if ns.Diag then (ok and ns.Diag.info or ns.Diag.warn)("provider","index %s upto=%d long texts=%d ms=%.0f frames=%d stepMax=%.0f",
            ok and "kept" or "not kept: "..tostring(data):sub(1,80),s.upto,ok and #data.long or 0,used or 0,frames or 0,most or 0) end
        done()
    end)
end
