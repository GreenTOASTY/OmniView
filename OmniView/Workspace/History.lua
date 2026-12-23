local _,ns=...
-- M11 (decision D2, 11.12.2026): read-only access to the local history add-on OmniView_History, written
-- by tools/journal_history.py from the private archive after a relief. It holds journal rows 1..through
-- of one stream in the packed row format of Journal/Store.lua. The provider reads them with the same
-- readers as live rows, so archived days stay in the statistics. Without the add-on (not created yet,
-- disabled, other stream) nothing changes: the provider reports such ranges as incomplete.
local H={CACHE=2,NAME="OmniView_History"}
-- Companions up to .67 look for the text H.READS=5 and then keep writing version 5, which is still read here.
H.INDEX=2 -- optional prepared startup rows
H.INDEXPARTS=1 -- R4-264: in parts of any size (indexPart); the Companion checks this marker, older ones write 25 segments each
H.READS=6 -- newest history version; the Companion checks this marker before writing compressed volumes
-- Version 6 (R4-146, 17.12.2026): compressed segments in a fixed number of add-ons. A volume lies in slot
-- (volume-1)%slots+1; only the volumes a period touches are opened, and a segment is unpacked when it is read.
-- The version 5 reader remains available for an existing installation.
-- Version 5 (16.12.2026): the rows live in parts (OmniView_History_NNN, 50,000 rows each). The game loads only the
-- newest parts; memory and index time stay limited however long somebody plays. Measured with real data: 40 hours
-- are 530,000 rows, 50 MB of text and 60 MB of index. Older rows stay in the archive and in the Companion.
H.WINDOWS={500000,1000000,2000000,4000000}
H.WINDOW=1000000
function H.window()
    local n=type(OmniViewDB)=="table" and OmniViewDB.historyRows
    for _,v in ipairs(H.WINDOWS) do if v==n then return v end end
    return H.WINDOW
end
ns.WorkspaceHistory=H

local state -- nil: not tried, false: unavailable, table: {data,schemas,cache,order}

local function loadAddOn()
    if type(_G.OmniViewHistory)=="table" then return end
    local fn=(C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
    if type(fn)=="function" then pcall(fn,H.NAME) end
end

local function open()
    if state~=nil then return state end
    state=false
    loadAddOn()
    local d=_G.OmniViewHistory
    local S=ns.JournalStore
    local SEGMENT=S and S.SEGMENT
    if type(d)=="table" and (d.version==5 or d.version==6) and SEGMENT then
        local ok=type(d.stream)=="string" and type(d.through)=="number" and d.through>0 and d.through%SEGMENT==0
            and type(d.part)=="number" and d.part>=1 and type(d.rawPart)=="number" and d.rawPart>=1
            and type(d.first)=="number" and d.first>=1 and (d.first-1)%(d.part*SEGMENT)==0 and d.first<d.through
            and type(d.parts)=="table" and type(d.deferred)=="table"
        if d.version==6 then
            ok=ok and type(d.volume)=="number" and d.volume>=1 and type(d.slots)=="table"
                and type(d.slots.History)=="number" and d.slots.History>=1 and type(d.slots.Raw)=="number" and d.slots.Raw>=1
                and type(d.generation)=="number"
        end
        if not ok then return state end
    elseif not SEGMENT or type(d)~="table" or (d.version~=1 and d.version~=2 and d.version~=3 and d.version~=4) or type(d.stream)~="string"
        or type(d.through)~="number" or d.through<0 or d.through%SEGMENT~=0
        or (d.version==4 and (type(d.deferred)~="table" or type(d.rawPart)~="number" or d.rawPart<1))
        or type(d.segments)~="table" or #d.segments*SEGMENT~=d.through then
        return state
    end
    if type(d.catalog)~="table" then return state end
    local schemas={}
    for key,def in pairs(d.catalog) do
        if type(def)~="table" or not S.Definition(key,def.source,def.fields) then return state end
        local names={}
        for i,spec in ipairs(def.fields) do names[i]=spec:match("^([%w_]+):") end
        schemas[key]=names
    end
    state={data=d,schemas=schemas,cache={},order={},tried={},raw={},rawOrder={},rawTried={},triedPrepared={},first=1}
    if d.version>=5 then
        local size=d.part*SEGMENT
        local last=math.floor((d.through-1)/size)
        state.first=math.max(d.first,math.max(0,last+1-math.ceil(H.window()/size))*size+1)
    end
    return state
end

-- First row of the loaded period (1: the whole history), and since when: for the messages about older data.
function H.first() return state and state.first or 1 end
-- A part of the loaded period could not be read: results are incomplete.
function H.damaged() return state and state.damaged or false end
-- Takes effect at once: parts that are no longer needed leave the memory, the index is built again.
function H.setWindow(n)
    if type(OmniViewDB)~="table" then return end
    OmniViewDB.historyRows=n~=H.WINDOW and n or nil
    local d=_G.OmniViewHistory
    if type(d)=="table" and d.version==5 then
        for part in pairs(d.parts) do _G[string.format("OmniViewHistory%03d",part)]=nil end
    end
    H.reset()
    if ns.WorkspaceProvider then ns.WorkspaceProvider.reset() end
    if ns.WorkspaceQuery then ns.WorkspaceQuery.forget() end
    if ns.WorkspaceProvider then ns.WorkspaceProvider.ensure() end
end
-- Rows in the game folder, rows loaded from them, time of the oldest row in the folder and of the oldest loaded one.
function H.info()
    local s=open()
    if not s then return nil end
    local d=s.data
    local out={rows=d.through-(d.first or 1)+1,loaded=d.through-s.first+1,total=d.through}
    if d.version>=5 then
        local size=d.part*ns.JournalStore.SEGMENT
        local function at(seq) local p=d.parts[math.floor((seq-1)/size)+1]; return type(p)=="table" and p[1]~=0 and p[1] or nil end
        out.oldest,out.since=at(d.first),at(s.first)
    end
    return out
end

-- The segments of the volume that holds segment `index` of a role. A volume written before an interrupted run may
-- reach further than the directory; another volume in the slot means the rows are only in the Companion now.
local function volume(s,role,index)
    local d=s.data
    local number,slot=0,1
    if role~="Tracks" then
        number=math.floor((index-1)/d.volume)+1
        slot=(number-1)%d.slots[role]+1
    end
    local key="OmniViewPacked"..role..slot
    local name="OmniView_"..role.."_Packed"..slot
    if type(_G[key])~="table" then
        if type(InCombatLockdown)=="function" and InCombatLockdown() then return nil,"combat" end
        if not s.tried[name] then
            s.tried[name]=true
            local load=(C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
            if type(load)=="function" then pcall(load,name) end
        end
    end
    local pack=_G[key]
    local through=number==0 and d.through or math.min(d.through,number*d.volume*ns.JournalStore.SEGMENT)
    if type(pack)~="table" or pack.stream~=d.stream or pack.volume~=number or pack.generation~=d.generation
        or type(pack.through)~="number" or pack.through<through or type(pack.segments)~="table" then return nil,"missing" end
    if H.loadedTracks then H.loadedTracks[name]=true end
    return pack.segments
end
local function packedText(s,role,index,probe)
    local segments,reason=volume(s,role,index)
    local block=segments and segments[index]
    if probe then return type(block)=="table" and "" or nil,reason end
    if block and role=="Tracks" then block=block[1] end
    local text=block and ns.WorkspaceHistoryCodec.unpack(block)
    if not text then return nil,reason or "missing" end
    return text
end

local function segmentText(s,index,probe)
    local d=s.data
    if d.version==6 then
        local text,reason=packedText(s,"History",index,probe)
        if not text and reason~="combat" then s.damaged=true end
        return text
    end
    if d.version~=5 then return d.segments[index] end
    local part=math.floor((index-1)/d.part)+1
    local key=string.format("OmniViewHistory%03d",part)
    if type(_G[key])~="table" and not s.tried[key] then
        s.tried[key]=true
        local fn=(C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
        if type(fn)=="function" then pcall(fn,string.format("OmniView_History_%03d",part)) end
    end
    local p=_G[key]
    local text=type(p)=="table" and p.version==1 and p.stream==d.stream and type(p.segments)=="table" and p.segments[index]
    if type(text)=="string" then return text end
    s.damaged=true
end

-- Rows 1..through of `stream` are available (loads the add-on on first use). Returns through or nil.
function H.through(stream)
    local s=open()
    if not s or s.data.stream~=stream then return nil end
    return s.data.through
end

-- Version 5: last known item names and prices, quest titles and own characters from before the loaded period, in
-- small chunks ({kind,key,seq,time,values...}); nil when there is no further chunk.
function H.refs(index)
    local s=open()
    local refs=s and s.first>1 and s.data.refs
    local text=type(refs)=="table" and type(refs.rows)=="table" and refs.rows[index]
    if type(text)~="string" then return nil end
    return ns.JournalStore.unpackRows(text) or {}
end

-- R4-225: the index needs only the header of most rows. It opens its segments with s.skip (kind -> true: header only)
-- into a place of its own, so a row without its values is never handed to anybody else.
function H.light(skip)
    local s=open()
    if s then s.skip,s.lightIndex,s.lightRows=skip or nil,nil,nil end
end
-- Prepared startup projection. Detail queries still use the original History and Raw volumes.
local function prepared(s,index)
    local d=s.data
    if d.version~=6 then return nil end
    local size=type(d.indexPart)=="number" and d.indexPart>=1 and d.indexPart or d.part
    local part=math.floor((index-1)/size)+1
    local key=string.format("OmniViewArchiveIndex%03d",part)
    local name=string.format("OmniView_Index_%03d",part)
    if type(_G[key])~="table" and not s.triedPrepared[name] then
        if type(InCombatLockdown)=="function" and InCombatLockdown() then return nil,"combat" end
        s.triedPrepared[name]=true
        local load=(C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
        if type(load)=="function" then pcall(load,name) end
    end
    local pack=_G[key]
    if type(pack)=="table" and pack.version==H.INDEX and pack.stream==d.stream and pack.part==part and (pack.size or d.part)==size
        and pack.generation==d.generation and type(pack.through)=="number"
        and pack.through>=index*ns.JournalStore.SEGMENT and type(pack.segments)=="table"
        and type(pack.headers)=="table" and s.skip then
        for _,kind in ipairs(pack.headers) do
            if not s.skip(kind) then return nil end
        end
        return pack.segments[index],pack.segments
    end
    return nil
end

function H.NeedsLight(seq)
    local s=open()
    if not s or seq<1 or seq>s.data.through then return false end
    local index=math.floor((seq-1)/ns.JournalStore.SEGMENT)+1
    if s.lightIndex==index or s.lightTried==index then return false end
    local block=prepared(s,index)
    return type(block)=="table" or type(segmentText(s,index,true))=="string"
end
function H.PrefetchLight(seq,pause)
    local s=open()
    local index=math.floor((seq-1)/ns.JournalStore.SEGMENT)+1
    s.lightTried=index
    -- the rows of the segment before are done with: H.light starts and H.forget ends their use
    local pool=s.lightRows
    s.lightRows,s.lightIndex=nil,nil
    local block,cache=prepared(s,index)
    local text=block and ns.WorkspaceHistoryCodec.unpack(block,pause)
    local rows
    if text then
        rows=ns.JournalStore.decode(text,pause,s.skip,pool)
        if #rows~=ns.JournalStore.SEGMENT then rows=nil end
        -- The prepared data is disposable. Future queries use the exact original rows.
        cache[index]=nil
    end
    if not rows then rows=ns.JournalStore.decode(segmentText(s,index),pause,s.skip,pool) end
    s.lightIndex,s.lightRows,s.lightTried=index,rows,nil
end
-- The opened segment itself: its rows, the number before its first row and its last number.
function H.lightSegment(seq)
    local s=open()
    local index=s and math.floor((seq-1)/ns.JournalStore.SEGMENT)+1
    if not s or not s.lightRows or s.lightIndex~=index then return nil end
    return s.lightRows,(index-1)*ns.JournalStore.SEGMENT,math.min(index*ns.JournalStore.SEGMENT,s.data.through),s.schemas
end
local function keep(s,index,rows)
    if s.cache[index]==nil then s.order[#s.order+1]=index end
    s.cache[index]=rows
    if #s.order>H.CACHE then s.cache[table.remove(s.order,1)]=nil end
    return rows
end
local function segment(s,index)
    local rows=s.cache[index]
    if rows~=nil then return rows end
    local text=segmentText(s,index)
    return keep(s,index,type(text)=="string" and ns.JournalStore.unpackRows(text) or false)
end
-- QA-031: 2,000 rows take 12 ms and more to open. Inside a coroutine the opening pauses between rows.
-- A damaged segment raises an error once and is then left to segment(), which reports it as missing.
-- Version 4: the full rows of the bulky raw types, one load-on-demand add-on per rawPart segments.
H.loadedTracks={}
local function rawText(s,index,probe)
    if s.data.version==6 then return packedText(s,"Raw",index,probe) end
    local part=math.floor((index-1)/s.data.rawPart)+1
    local key=string.format("OmniViewRaw%03d",part)
    if type(_G[key])~="table" then
        if type(InCombatLockdown)=="function" and InCombatLockdown() then return nil,"combat" end
        local name=string.format("OmniView_Raw_%03d",part)
        local fn=(C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
        if type(fn)=="function" then pcall(fn,name) end
        if type(_G[key])=="table" then H.loadedTracks[name]=true end
    end
    local d=_G[key]
    local text=type(d)=="table" and d.version==1 and d.stream==s.data.stream and type(d.segments)=="table" and d.segments[index]
    if type(text)~="string" then return nil,"missing" end
    return text
end
local function keepRaw(s,index,rows)
    if s.raw[index]==nil then s.rawOrder[#s.rawOrder+1]=index end
    s.raw[index]=rows
    if #s.rawOrder>H.CACHE then s.raw[table.remove(s.rawOrder,1)]=nil end
    return rows
end
local function rawRow(s,index,header)
    local rows=s.raw[index]
    if rows==nil then
        local text,reason=rawText(s,index)
        if not text then return nil,reason end
        rows=keepRaw(s,index,ns.JournalStore.unpackRows(text) or false)
    end
    local row=rows and rows[header[5]]
    if not row then return nil,"missing" end
    for i=1,4 do if row[i]~=header[i] then return nil,"missing" end end
    return row
end
-- Version 5 keeps some rows of a deferred type in full (the player's own crafting lines); a header has its ordinal
-- as a number and nothing behind the kept value.
local function deferred(s,row)
    if not row or s.data.version<4 then return nil end
    if s.data.version>=5 and (type(row[5])~="number" or row[7]~=nil) then return nil end
    return s.data.deferred[row[1]]
end

function H.needsBagDetails(seq)
    local s=open()
    return s and s.data.version==4 and seq<=s.data.through and s.data.deferred["item.sample@1"]~=nil
end

-- full: also the bulky part of the row, not only its header
function H.NeedsDecode(seq,full)
    local s=open()
    if not s or type(seq)~="number" or seq<1 or seq>s.data.through then return false end
    local SEGMENT=ns.JournalStore.SEGMENT
    local index=math.floor((seq-1)/SEGMENT)+1
    local rows=s.cache[index]
    if rows==nil then return not s.tried[index] and type(segmentText(s,index,true))=="string" end
    return full==true and rows and deferred(s,rows[(seq-1)%SEGMENT+1])
        and s.raw[index]==nil and not s.rawTried[index] and rawText(s,index,true)~=nil
end
function H.Prefetch(seq,pause,full)
    if not H.NeedsDecode(seq,full) then return end
    local s=state
    local index=math.floor((seq-1)/ns.JournalStore.SEGMENT)+1
    if s.cache[index] then
        s.rawTried[index]=true
        local rows=ns.JournalStore.decode(rawText(s,index),pause)
        s.rawTried[index]=nil
        keepRaw(s,index,rows)
        return
    end
    s.tried[index]=true
    local rows=ns.JournalStore.decode(segmentText(s,index),pause)
    s.tried[index]=nil
    keep(s,index,rows)
end

-- Version 2 keeps only the header and the ordinal in the main history.
-- The payload is local and is opened only for an explicit chat query.
local function chatRow(s,index,header)
    if s.chat==nil then
        if type(_G.OmniViewChat)~="table" then
            if type(InCombatLockdown)=="function" and InCombatLockdown() then return nil,"combat" end
            local fn=(C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
            if type(fn)=="function" then pcall(fn,"OmniView_Chat") end
        end
        local d=_G.OmniViewChat
        s.chat=type(d)=="table" and d.version==1 and d.stream==s.data.stream
            and type(d.through)=="number" and d.through>=s.data.through
            and type(d.segments)=="table" and d or false
    end
    if not s.chat then return nil,"missing" end
    if s.chatIndex~=index then
        local packed=s.chat.segments[index]
        s.chatRows=type(packed)=="string" and ns.JournalStore.unpackRows(packed) or false
        s.chatIndex=index
    end
    local row=s.chatRows and s.chatRows[header[5]]
    if not row then return nil,"missing" end
    for i=1,4 do if row[i]~=header[i] then return nil,"missing" end end
    return row
end

local function routeSegment(s,index)
    if s.routeIndex~=index then
        local text,reason=packedText(s,"Tracks",index)
        if not text then return nil,reason end
        s.routeIndex=index
        s.routeRows=ns.JournalStore.unpackRows(text)
        -- R4-224: by sequence, so loading every path of a segment no longer searches the segment each time
        local bySeq={}
        for _,r in ipairs(s.routeRows) do if r[2]~=nil and bySeq[r[2]]==nil then bySeq[r[2]]=r end end
        s.routeSeq=bySeq
    end
    return s.routeRows,nil,s.routeSeq
end

-- Headers from before the regular history window. Only the paths are opened.
function H.hasFullRoutes()
    local s=open()
    return s and s.data.version==6 and volume(s,"Tracks",1)~=nil or false
end

function H.oldRoutes(from,to)
    local s=open()
    if not s or s.data.version~=6 or s.first<=1 then return nil end
    local perPart=s.data.part*ns.JournalStore.SEGMENT
    local lastOld=s.data.parts[math.floor((s.first-2)/perPart)+1]
    if lastOld and type(lastOld[2])=="number" and lastOld[2]>0 then to=math.min(to,lastOld[2]) end
    if to<from then return nil end
    local firstIndex=math.floor((s.first-1)/ns.JournalStore.SEGMENT)+1
    local cache=s.routeWindow
    if cache and cache.from<=from and cache.to>=to then return cache.rows,cache.partial end
    local segments=volume(s,"Tracks",1)
    if not segments then return {},true end
    local found,partial={},false
    for index=1,firstIndex-1 do
        local entry=segments[index]
        if entry and entry[2]<=to and entry[3]>=from then
            local text=ns.WorkspaceHistoryCodec.unpack(entry[4])
            local rows=text and ns.JournalStore.unpackRows(text)
            if not rows then partial=true end
            for _,r in ipairs(rows or {}) do
                if r[3] and r[3]>=from and r[3]<=to then
                    found[#found+1]={seq=r[2],t=r[3],session=r[4],actor=r[5],map=r[6],samples=r[7],
                        trackDay="00000000",archiveRoute=true,startAt=r[9],zone=r[10]}
                end
            end
        end
    end
    s.routeWindow={rows=found,from=from,to=to,partial=partial}
    return found,partial
end

-- The index retains block times and context. Only an explicit movement request opens a day.
function H.track(day,seq)
    local s=open()
    if not s or type(day)~="string" or not day:match("^%d%d%d%d%d%d%d%d$") then return nil,"missing" end
    if s.data.version==6 then
        local index=math.floor((seq-1)/ns.JournalStore.SEGMENT)+1
        local rows,reason,bySeq=routeSegment(s,index)
        local r=bySeq and bySeq[seq]
        if r then return r[8] end
        return nil,reason or "missing"
    end
    local key,name="OmniViewTrack"..day,"OmniView_Track_"..day
    if type(_G[key])~="table" then
        if type(InCombatLockdown)=="function" and InCombatLockdown() then return nil,"combat" end
        local fn=(C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
        if type(fn)=="function" then pcall(fn,name) end
    end
    local d=_G[key]
    if type(d)~="table" or d.stream~=s.data.stream or type(d.through)~="number"
        or (d.through<s.data.through and s.data.version~=5) or type(d.rows)~="table" or type(d.rows[seq])~="string" then
        return nil,"missing"
    end
    H.loadedTracks[name]=true
    return d.rows[seq]
end

-- Row of the history in the shape of Store:Get, or nil.
-- light: for the index (see H.light); third result true: only the header was read.
-- The index is done with a row before it asks for the next: it gets the same table every time, and for the kinds
-- P.passing names also the same table of values. Two new tables per row were 350 MB of waste per build (R4-224).
local onceRow,onceFields={},{}
local function answer(out,s,seq,row,fields)
    out.stream,out.seq,out.type,out.observedAt,out.session,out.actor,out.fields=s.data.stream,seq,row[1],row[2] or nil,row[3],row[4],fields
    return out
end
function H.Get(seq,headerOnly,light)
    local s=open()
    if not s or type(seq)~="number" or seq<1 or seq>s.data.through or seq~=math.floor(seq) then return nil end
    local SEGMENT=ns.JournalStore.SEGMENT
    local index=math.floor((seq-1)/SEGMENT)+1
    local rows
    if light and s.lightIndex==index then
        rows=s.lightRows
        local head=rows[(seq-1)%SEGMENT+1]
        if head and s.skip and s.skip(head[1]) and s.schemas[head[1]] then return head,nil,true end
    else rows=segment(s,index) end
    local row=rows and rows[(seq-1)%SEGMENT+1]
    local names=row and s.schemas[row[1]]
    if not names then return nil end
    local fields,out
    if light then
        local P=ns.WorkspaceProvider
        out=onceRow
        if P and P.passing and P.passing(row[1]) then
            fields=onceFields
            for k in pairs(fields) do fields[k]=nil end
        end
    end
    fields,out=fields or {},out or {}
    local split=s.data.version>=2 and s.data.version<5 and row[1]=="chat.message@1"
    if split and not headerOnly then
        local full,reason=chatRow(s,index,row)
        if not full then return nil,reason end
        row=full
    end
    local hint=deferred(s,row)
    -- a state query's block keeps the names of its queries there (R4-171 step 32.2)
    if hint=="name" and type(row[6])=="table" then hint="names" end
    if hint then
        if headerOnly then
            if hint~="" then fields[hint]=row[6] end
            return answer(out,s,seq,row,fields)
        end
        local full,reason=rawRow(s,index,row)
        if not full then return nil,reason end
        row=full
    end
    if not split or not headerOnly then
        for i,name in ipairs(names) do fields[name]=row[i+4] end
    end
    if s.data.version>=3 and (row[1]=="movement.block@1" or row[1]=="movement.block@2") then
        if headerOnly then
            fields.trackDay,fields.data=fields.data,nil
        else
            local data,reason=H.track(fields.data,seq)
            if not data then return nil,reason end
            fields.data=data
        end
    end
    return answer(out,s,seq,row,fields)
end

-- Releases the decoded segments (the provider keeps only its own compact records).
function H.forget()
    if state then
        state.cache,state.order,state.tried,state.chatIndex,state.chatRows={},{},{},nil,nil
        state.raw,state.rawOrder,state.rawTried={},{},{}
        state.lightIndex,state.lightRows,state.lightTried,state.skip=nil,nil,nil,nil
        state.routeIndex,state.routeRows,state.routeWindow=nil,nil,nil
    end
end

-- R4-171 step 32.4: the full row of a repeated list when it already left the game file (see Store:Get).
local function preparedRepeat(s,seq)
    local pack=_G.OmniViewArchiveIndexRefs
    if not pack and not s.triedPrepared.anchors then
        if type(InCombatLockdown)=="function" and InCombatLockdown() then return nil end
        s.triedPrepared.anchors=true
        local load=(C_AddOns and C_AddOns.LoadAddOn) or _G.LoadAddOn
        if type(load)=="function" then pcall(load,"OmniView_Index_Refs") end
        pack=_G.OmniViewArchiveIndexRefs
    end
    local d=s.data
    if type(pack)~="table" or pack.version~=H.INDEX or pack.stream~=d.stream or pack.generation~=d.generation
        or type(pack.through)~="number" or pack.through<seq or type(pack.rows)~="table" then return nil end
    local text=pack.rows[seq]
    local rows=type(text)=="string" and ns.JournalStore.unpackRows(text)
    local row=rows and rows[1]
    local names=row and s.schemas[row[1]]
    if not names or not ns.JournalStore.REPEAT[row[1]] then return nil end
    local fields={}
    for i,name in ipairs(names) do fields[name]=row[i+4] end
    return {stream=d.stream,seq=seq,type=row[1],observedAt=row[2] or nil,session=row[3],actor=row[4],fields=fields}
end

ns.JournalStore.outside=function(store,seq)
    if (H.through(store.data.stream) or 0)<seq then return nil end
    return preparedRepeat(state,seq) or H.Get(seq)
end

-- Tests: forget the cached state (after changing _G.OmniViewHistory).
function H.reset() state=nil end
