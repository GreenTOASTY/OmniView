local _,ns=...
-- P5.32 Automatic relief of the SavedVariables file without loss. tools/journal_offload.py archives
-- the journal outside the game after a session, verifies the archive and replaces the add-on's own
-- data-only file Journal/ArchiveReceipt.lua (ns.ArchiveReceipt): stream, the event number up to which whole
-- segments may leave the file, and a checksum per segment. In the next session this module
-- recomputes every checksum over its own rows, spread over many frames. Only if all of them match
-- are those segments removed; context rows stay pinned. Any difference leaves everything in place.
local E,J,Store=ns.Economy,ns.ReloadedJournal,ns.JournalStore
local O={DELAY=20,ROWS=200,PAUSE=0.05}
ns.JournalOffload=O

assert(J:RegisterType("journal.offload@1","omniview.core",{"state:text","through:int?","removed:int?",
    "pinned:int?","segment:int?","archive:text?","reason:text?"}))
local function emit(f)
    if J.active and not J.loggingOut then return J:Emit("journal.offload@1",f,E.int(E.read(time))) end
end

-- R4-04 (13.12.2026, new rule of the owner): without the Companion the player may choose to remove the
-- oldest data for good (automatically from a threshold, or once for a number of play hours). Only whole
-- segments from the oldest on; context rows stay pinned as in the verified relief. Logged as journal.removed.
assert(J:RegisterType("journal.removed@1","omniview.core",{"through:int","removed:int?","pinned:int?",
    "reason:text","hours:int?"}))

local SEGMENT=Store.SEGMENT
local function integer(v) return type(v)=="number" and v==math.floor(v) and v>=0 and v<=9007199254740991 end

function O.check(receipt,store)
    if type(receipt)~="table" or receipt.version~=1 then return nil,"format" end
    if receipt.stream~=store.data.stream then return nil,"stream" end
    local through=receipt.through
    if not integer(through) or through%SEGMENT~=0 then return nil,"range" end
    if through<=store.base then return nil,"done" end
    if through-store.base>=#store.data.segments*SEGMENT or through>store.size then return nil,"range" end
    if type(receipt.checks)~="table" then return nil,"format" end
    for g=math.floor(store.base/SEGMENT)+1,math.floor(through/SEGMENT) do
        if type(receipt.checks[g])~="string" then return nil,"checks" end
    end
    return through
end

local running
local function finish(f)
    running=nil
    if ns.Diag then ns.Diag.log(f.state=="done" and "info" or "warn","offload","%s through=%s removed=%s reason=%s",
        tostring(f.state),tostring(f.through),tostring(f.removed),tostring(f.reason)) end
    emit(f)
    -- the history in the game folder holds other rows than this file: the index reads them from the file again
    local H,P=ns.WorkspaceHistory,ns.WorkspaceProvider
    if f.state=="mismatch" and H and P and not H.differs then
        H.differs=true
        if ns.WorkspaceSnapshot then ns.WorkspaceSnapshot.drop() end
        local built=P.state and (P.state.ready or P.state.building)
        if P.reset then P.reset() end
        if ns.WorkspaceQuery then ns.WorkspaceQuery.forget() end
        if built then P.ensure() end
    end
end
local function step()
    local r=running
    if not r then return end
    if J.loggingOut or J.store~=r.store then running=nil; return end
    local stop=math.min(r.seq+O.ROWS-1,r.through)
    for seq=r.seq,stop do
        if not r.store:Feed(r.sum,seq) then return finish({state="mismatch",through=r.through,reason="row"}) end
        if seq%SEGMENT==0 then
            local g=math.floor(seq/SEGMENT)
            if Store.SumText(r.sum)~=r.receipt.checks[g] then
                return finish({state="mismatch",through=r.through,segment=g,archive=r.archive})
            end
            r.sum=Store.Sum()
        end
    end
    r.seq=stop+1
    if r.seq<=r.through then
        if C_Timer and C_Timer.After then C_Timer.After(O.PAUSE,step) else return step() end
        return
    end
    local removed,pinned=r.store:Offload(r.through)
    if not removed then return finish({state="failed",through=r.through,reason=pinned}) end
    finish({state="done",through=r.through,removed=removed,pinned=pinned,archive=r.archive})
end

-- R4-168 (19.12.2026): an add-on update replaced Journal/ArchiveReceipt.lua with the empty published file, so the
-- relief the Companion had prepared was lost and the file kept growing. The Companion now also writes the receipt
-- into its data add-on OmniView_History (global OmniViewReceipt), which updates leave alone. That copy wins.
function O.adopt()
    local g=rawget(_G,"OmniViewReceipt")
    if type(g)~="table" then
        local load=(C_AddOns and C_AddOns.LoadAddOn) or rawget(_G,"LoadAddOn")
        if type(load)=="function" then pcall(load,"OmniView_History") end
        g=rawget(_G,"OmniViewReceipt")
    end
    if type(g)~="table" then return false end
    if type(g.archive)=="table" then ns.ArchiveReceipt=g.archive end
    if type(g.storage)=="table" then ns.StorageReceipt=g.storage end
    if type(g.paths)=="table" then ns.StoragePaths=g.paths end
    if type(g.reads)=="table" then ns.CompanionReads=g.reads end -- 32.4: forms of the save file this Companion reads
    if type(g.sessions)=="table" then ns.ArchivedSessions=g.sessions end -- R4-174
    return true
end

function O.start()
    if running or J.status~="ready" or not J.store or not J.active or J.loggingOut then return end
    local receipt=ns.ArchiveReceipt
    if receipt==nil then return end
    local store=J.store
    local through,reason=O.check(receipt,store)
    local archive=type(receipt)=="table" and type(receipt.archive)=="string" and receipt.archive:sub(1,64) or nil
    if not through then
        if reason~="done" then emit({state="invalid",reason=reason,archive=archive}) end
        return
    end
    running={store=store,receipt=receipt,through=through,seq=store.base+1,sum=Store.Sum(),archive=archive}
    step()
end
O.running=function() return running~=nil end

-- Smallest range of whole oldest segments holding about `bytes` (estimated from the average row size).
-- Never the newest segment. Returns {through, segments, bytes, upto=time of the last removed row} or nil.
function O.trimPlan(bytes)
    local store=J.store
    if not store or type(bytes)~="number" or bytes<=0 then return nil end
    local live=store.size-store.base
    local maxSegments=#store.data.segments-1
    if live<=0 or maxSegments<1 then return nil end
    -- R4-157: the real size of the oldest segments (packed text or estimated plain rows), not an average
    -- of the unpacked estimate, which made packed segments look several times larger than they are
    local n,sum=0,0
    while n<maxSegments and (n==0 or sum<bytes) do
        n=n+1
        local segment=store.data.segments[n]
        if type(segment)=="string" then sum=sum+#segment
        elseif type(segment)=="table" then for _,row in ipairs(segment) do sum=sum+Store.estimate(row) end end
    end
    local through=store.base+n*SEGMENT
    local ok,row=pcall(store.Get,store,through)
    return {through=through,segments=n,bytes=sum,upto=ok and row and row.observedAt or nil}
end
-- Removes the oldest segments through `through` for good. reason: "auto" or "manual".
function O.trim(through,reason,hours)
    local store=J.store
    if running or not store or J.loggingOut then return nil,"busy" end
    local removed,pinned=store:Offload(through)
    if not removed then return nil,pinned end
    if ns.WorkspaceSnapshot then ns.WorkspaceSnapshot.drop() end       -- removed rows must not live on in the kept index
    if J.active then
        J:Emit("journal.removed@1",{through=through,removed=removed,pinned=pinned,reason=reason=="auto" and "auto" or "manual",
            hours=type(hours)=="number" and math.floor(hours) or nil},E.int(E.read(time)))
    end
    if ns.Diag then ns.Diag.warn("trim","%s removed=%d through=%d",tostring(reason),removed,through) end
    return removed
end

E.on("OMNIVIEW_SESSION_STARTED",function()
    pcall(O.adopt)
    if C_Timer and C_Timer.After then C_Timer.After(O.DELAY,O.start) end
end)
