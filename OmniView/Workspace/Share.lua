local _,ns=...
-- BL-09a Sharing protocol for workspace definitions (owner 12.12.2026). Transport-neutral: it only turns a
-- definition text into numbered fragments that fit one add-on message and reassembles them on the other
-- side. Only declarative JSON definitions travel; nothing received is ever executed. Every transfer is
-- size-limited, checksummed, versioned and expires; incomplete, oversized, inconsistent or incompatible
-- transfers are rejected. Wiring to the client's add-on channel and the import preview come in BL-09b.
local H={VERSION=1,PREFIX="OmniViewNX",MAX_MESSAGE=255,MAX_BYTES=24576,TIMEOUT=60,MAX_OPEN=8,MAX_PER_SENDER=2}
ns.WorkspaceShare=H

-- Fragment: "D<version>|<id>|<seq>|<total>|<checksum>|<data>". Header is at most 33 bytes.
H.HEADER=33
H.CHUNK=H.MAX_MESSAGE-H.HEADER
H.MAX_FRAGMENTS=math.ceil(H.MAX_BYTES*2/H.CHUNK) -- escaping can at most double the text

-- Adler-32 in plain Lua 5.1 arithmetic (no bit library needed).
function H.checksum(text)
    local a,b=1,0
    for i=1,#text do
        a=(a+text:byte(i))%65521
        b=(b+a)%65521
    end
    return string.format("%04x%04x",b,a)
end

-- "|" separates header fields and starts chat escapes: escape it (and the escape mark itself) so any text
-- round-trips exactly. Add-on messages cannot carry NUL; definition JSON never contains one, so it is refused.
local ESC={["~"]="~t",["|"]="~p"}
local UNESC={t="~",p="|"}
function H.escape(text) return (text:gsub("[~|]",ESC)) end
function H.unescape(text)
    local bad=false
    local out=text:gsub("~(.?)",function(c)
        local v=UNESC[c]
        if not v then bad=true; return "" end
        return v
    end)
    if bad then return nil end
    return out
end

-- R4-222: packed by the client where it can (DEFLATE), a workspace then needs about a fifth of the messages.
-- "Z<length>:<base64>"; a definition itself always starts with "{", so both forms are told apart.
function H.pack(text)
    local C=ns.WorkspaceHistoryCodec
    local packed=type(text)=="string" and #text>H.CHUNK and C and C.deflate and C.deflate(text)
    packed=packed and "Z"..#text..":"..packed
    return packed and #packed<#text and packed or text
end
function H.unpack(text)
    local size,packed=tostring(text):match("^Z(%d+):(.+)$")
    if not size then return text end
    local C=ns.WorkspaceHistoryCodec
    size=tonumber(size)
    if not (C and C.inflate) or size>ns.WorkspaceJson.MAX_BYTES then return nil end
    return C.inflate(packed,size)
end

-- Splits a definition text into fragments. id: 1-8 characters [A-Za-z0-9]. Returns list or nil, code.
function H.fragment(text,id)
    if type(text)~="string" or text=="" then return nil,"empty" end
    if #text>H.MAX_BYTES then return nil,"too-large" end
    if text:find("\0",1,true) then return nil,"malformed" end
    if type(id)~="string" or not id:match("^[%w]+$") or #id>8 then return nil,"id" end
    local sum=H.checksum(text)
    local data=H.escape(text)
    local pieces,i={},1
    while i<=#data do
        local j=i+H.CHUNK-1
        -- never cut an escape pair apart
        if data:sub(j,j)=="~" then j=j-1 end
        pieces[#pieces+1]=data:sub(i,j)
        i=j+1
    end
    if #pieces>H.MAX_FRAGMENTS then return nil,"too-large" end
    local out={}
    for n,piece in ipairs(pieces) do
        out[n]=string.format("D%d|%s|%d|%d|%s|%s",H.VERSION,id,n,#pieces,sum,piece)
        assert(#out[n]<=H.MAX_MESSAGE)
    end
    return out
end

-- Parses one fragment. Returns {version,id,seq,total,sum,data} or nil, code.
function H.parseFragment(message)
    if type(message)~="string" or #message>H.MAX_MESSAGE then return nil,"malformed" end
    local version,id,seq,total,sum,data=message:match("^D(%d+)|(%w+)|(%d+)|(%d+)|(%x+)|(.*)$")
    if not version then return nil,"malformed" end
    version,seq,total=tonumber(version),tonumber(seq),tonumber(total)
    if version~=H.VERSION then return nil,"version" end
    if #id>8 or #sum~=8 then return nil,"malformed" end
    if total<1 or total>H.MAX_FRAGMENTS or seq<1 or seq>total then return nil,"range" end
    return {version=version,id=id,seq=seq,total=total,sum=sum,data=data}
end

-- Reassembly. One receiver per session; senders are opaque keys supplied by the transport.
local Receiver={}
Receiver.__index=Receiver
function H.receiver() return setmetatable({open={},count=0},Receiver) end

function Receiver:expire(now)
    for key,t in pairs(self.open) do
        if now-t.at>H.TIMEOUT then
            self.open[key]=nil
            self.count=self.count-1
        end
    end
end

-- Returns "partial", received, total | "done", text | nil, code. A rejected transfer is dropped whole.
function Receiver:accept(sender,message,now)
    now=tonumber(now) or 0
    self:expire(now)
    if type(sender)~="string" or sender=="" then return nil,"sender" end
    local f,why=H.parseFragment(message)
    if not f then return nil,why end
    local key=sender.."\0"..f.id
    local t=self.open[key]
    if not t then
        local mine=0
        for k in pairs(self.open) do if k:sub(1,#sender+1)==sender.."\0" then mine=mine+1 end end
        if self.count>=H.MAX_OPEN or mine>=H.MAX_PER_SENDER then return nil,"busy" end
        t={total=f.total,sum=f.sum,parts={},have=0,bytes=0,at=now}
        self.open[key]=t
        self.count=self.count+1
    end
    local function drop(code)
        self.open[key]=nil
        self.count=self.count-1
        return nil,code
    end
    if t.total~=f.total or t.sum~=f.sum then return drop("inconsistent") end
    t.at=now
    if not t.parts[f.seq] then
        t.parts[f.seq]=f.data
        t.have=t.have+1
        t.bytes=t.bytes+#f.data
        if t.bytes>H.MAX_BYTES*2 then return drop("too-large") end
    elseif t.parts[f.seq]~=f.data then
        return drop("inconsistent")
    end
    if t.have<t.total then return "partial",t.have,t.total end
    self.open[key]=nil
    self.count=self.count-1
    local text=H.unescape(table.concat(t.parts))
    if not text or text:find("\0",1,true) then return nil,"malformed" end
    if #text>H.MAX_BYTES then return nil,"too-large" end
    if H.checksum(text)~=t.sum then return nil,"checksum" end
    return "done",text
end

-- Checks a received text without changing anything. Returns {kind=..., title=..., count=..., value=...}
-- or nil, errors. Only formats OmniView already imports by hand are accepted.
function H.inspect(text)
    local Js,Spec,Layout=ns.WorkspaceJson,ns.WorkspaceSpec,ns.WorkspaceLayout
    local v=Js.decode(text)
    if type(v)~="table" then return nil,{{code="json"}} end
    Spec.ready(v)
    if Layout and Layout.FORMATS[v.omniview] then
        local ws,components=Layout.validate(v)
        if not ws then return nil,components end
        return {kind="workspace",title=ws.name or v.name,count=components and #components or 0,value=ws,components=components}
    end
    local parsed,errs=Spec.parse(text)
    if not parsed then return nil,errs end
    local first=parsed.components[1]
    return {kind=parsed.package and "package" or "component",title=parsed.package or first.title,
        count=#parsed.components,value=parsed}
end
