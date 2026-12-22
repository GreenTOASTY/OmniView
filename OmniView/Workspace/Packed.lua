local _,ns=...
-- R4-224 (owner 20.12.2026: 180 MB at a colleague's): what the index must remember but rarely shows is kept as text
-- instead of as tables. A row of fifteen fields costs about 700 bytes as a table and about 40 as text. Nothing is
-- left out: every value comes back exactly as it was put in (tests/workspace.lua, "packed").
local K={BLOCK=256,SEQS=64}
ns.WorkspacePacked=K
local char,byte,concat,format=string.char,string.byte,table.concat,string.format

local CHAR={}
for i=0,255 do CHAR[i]=char(i) end

-- 1. Ascending row numbers. The newest ones are plain entries of the list itself; every SEQS of them become one
-- text of differences. R4-225 (22.12.2026): 91 printable characters instead of 256, because the text is saved with the
-- index (Snapshot.lua): one character up to LAST-1, above that in steps of MORE.
local LAST,MORE=59,32
local PRINT,VALUE={},{}
for i=0,90 do local b=i<57 and i+35 or i+36; PRINT[i]=char(b); VALUE[b]=i end
-- R4-224 (22.12.2026): the list of pieces is used again and again; a new one per block was 200 MB of waste per build.
local PIECES={}
function K.add(list,seq)
    local n=#list+1
    list[n]=seq
    if n<2*K.SEQS then return end
    local out,size,before=PIECES,0,list.last or 0
    local start=before
    for i=1,K.SEQS do
        local v=list[i]
        local d=v-before
        before=v
        while d>=LAST do
            local low=d%MORE
            size=size+1; out[size]=PRINT[LAST+low]; d=(d-low)/MORE
        end
        size=size+1; out[size]=PRINT[d]
    end
    local blocks=list.blocks
    if not blocks then blocks={}; list.blocks,list.starts=blocks,{} end
    blocks[#blocks+1]=concat(out,"",1,size)
    list.starts[#blocks]=start
    list.last=before
    for i=1,K.SEQS do list[i]=list[i+K.SEQS] end
    for i=2*K.SEQS,K.SEQS+1,-1 do list[i]=nil end
end
function K.count(list) return list and (list.blocks and #list.blocks*K.SEQS or 0)+#list or 0 end
-- Calls visit(seq) for every number in order. Numbers added meanwhile (visit may pause a coroutine) come too.
function K.each(list,visit)
    local b,done=1,0        -- done: how many numbers were visited
    while true do
        local blocks=list.blocks
        if blocks and done<#blocks*K.SEQS then
            b=math.floor(done/K.SEQS)+1
            local text,seq,skip=blocks[b],list.starts[b],done%K.SEQS
            local d,f=0,1
            for i=1,#text do
                local c=VALUE[byte(text,i)]
                if c>=LAST then d=d+(c-LAST)*f; f=f*MORE
                else
                    seq=seq+d+c*f
                    d,f=0,1
                    if skip>0 then skip=skip-1 else done=done+1; visit(seq) end
                end
            end
        else
            local seq=list[done-(blocks and #blocks*K.SEQS or 0)+1]
            if not seq then return end
            done=done+1
            visit(seq)
        end
    end
end

-- 2. Records of one source. fields: every field a record can have. A value equal to the one above it is "=".
local SEP,ROW,ESC="\31","\30","\28"
local function write(v)
    local t=type(v)
    if v==nil then return "" end
    if t=="boolean" then return v and "t" or "f" end
    if t=="number" then
        if v%1==0 and v<1e14 and v>-1e14 then return "n"..v end
        local s=format("%.14g",v)
        if tonumber(s)~=v then s=format("%.17g",v) end
        return "n"..s
    end
    if v:find("[\28-\31]") then v=v:gsub("[\28-\31]",function(c) return ESC..char(byte(c)+32) end) end
    return "s"..v
end
local function read(s)
    local c=byte(s,1)
    if not c then return nil end
    if c==110 then return tonumber(s:sub(2)) end
    if c==116 then return true elseif c==102 then return false end
    s=s:sub(2)
    if s:find(ESC,1,true) then s=s:gsub(ESC.."(.)",function(x) return char(byte(x)-32) end) end
    return s
end
function K.shelf(fields) return {fields=fields,blocks={},latest={},tail={}} end
function K.put(shelf,rec)
    local tail=shelf.tail
    tail[#tail+1]=rec
    shelf.first=shelf.first or rec.t
    if #tail<K.BLOCK then return end
    local out,n,above,latest,fields=PIECES,0,{},rec.t,shelf.fields
    for _,r in ipairs(tail) do
        if r.t>latest then latest=r.t end
        for i=1,#fields do
            local v=r[fields[i]]
            if v==nil then out[n+1]=""
            elseif v==above[i] then out[n+1]="="
            else out[n+1]=write(v) end
            above[i]=v
            out[n+2]=SEP
            n=n+2
        end
        n=n+1; out[n]=ROW
    end
    local at=#shelf.blocks+1
    shelf.blocks[at],shelf.latest[at],shelf.tail=concat(out,"",1,n),latest,{}
end
function K.size(shelf) return #shelf.blocks*K.BLOCK+#shelf.tail end
-- Appends the records of all blocks that reach `from` or later to out; pause() after every few of them.
function K.take(shelf,from,out,pause)
    local fields,b=shelf.fields,1
    while b<=#shelf.blocks do
        if shelf.latest[b]>=from then
            local above,i,rec,rows={},1,{},0
            for text,sep in shelf.blocks[b]:gmatch("([^\31\30]*)([\31\30])") do
                if sep==SEP then
                    if text~="=" then above[i]=read(text) end
                    rec[fields[i]]=above[i]
                end
                if sep==ROW then
                    out[#out+1]=rec
                    i,rec,rows=1,{},rows+1
                    if pause and rows%32==0 then pause() end
                else i=i+1 end
            end
        end
        b=b+1
    end
    for _,r in ipairs(shelf.tail) do out[#out+1]=r end
end
