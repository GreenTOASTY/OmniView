local _,ns=...
-- strict JSON reader and writer for component definitions. Text is parsed character by
-- character into plain tables; nothing is ever compiled or executed. Limits on size, depth and node
-- count keep pasted input harmless. null is refused (definitions never need it), keys must be strings,
-- duplicate keys are an error. Errors carry the line and column for the import dialog.
-- R4-148 h: 16 levels were too few for a real formula inside a canvas (AI answer of 17.12.2026: 20 levels)
local J={MAX_BYTES=262144,MAX_DEPTH=48,MAX_NODES=20000}
ns.WorkspaceJson=J

local ESC={['"']='"',["\\"]="\\",["/"]="/",b="\b",f="\f",n="\n",r="\r",t="\t"}

local function utf8char(c)
    if c<0x80 then return string.char(c) end
    if c<0x800 then return string.char(0xC0+math.floor(c/64),0x80+c%64) end
    if c<0x10000 then return string.char(0xE0+math.floor(c/4096),0x80+math.floor(c/64)%64,0x80+c%64) end
    return string.char(0xF0+math.floor(c/262144),0x80+math.floor(c/4096)%64,0x80+math.floor(c/64)%64,0x80+c%64)
end

-- Returns value or nil, {message, line, column}.
function J.decode(text)
    if type(text)~="string" then return nil,{msg="text"} end
    if #text>J.MAX_BYTES then return nil,{msg="too-large"} end
    if text:find("\0",1,true) then return nil,{msg="control-character"} end
    local pos,nodes=1,0
    local function fail(msg)
        local line,col=1,1
        for i=1,math.min(pos-1,#text) do
            if text:sub(i,i)=="\n" then line=line+1; col=1 else col=col+1 end
        end
        error({msg=msg,line=line,col=col,at=pos},0)
    end
    local function skip()
        local _,e=text:find("^[ \t\r\n]*",pos)
        pos=e+1
    end
    local value
    local function str()
        pos=pos+1
        local out={}
        while true do
            local c=text:sub(pos,pos)
            if c=="" then fail("unterminated-string") end
            if c=='"' then pos=pos+1; break end
            if c=="\\" then
                local e=text:sub(pos+1,pos+1)
                if ESC[e] then out[#out+1]=ESC[e]; pos=pos+2
                elseif e=="u" then
                    local hex=text:sub(pos+2,pos+5)
                    if not hex:find("^%x%x%x%x$") then fail("bad-escape") end
                    local code=tonumber(hex,16)
                    pos=pos+6
                    if code>=0xD800 and code<=0xDBFF then
                        local lo=text:match("^\\u(%x%x%x%x)",pos)
                        local low=lo and tonumber(lo,16)
                        if not low or low<0xDC00 or low>0xDFFF then fail("bad-escape") end
                        code=0x10000+(code-0xD800)*1024+(low-0xDC00)
                        pos=pos+6
                    elseif code>=0xDC00 and code<=0xDFFF then fail("bad-escape") end
                    if code==0 then fail("control-character") end
                    out[#out+1]=utf8char(code)
                else fail("bad-escape") end
            elseif c:byte()<32 then fail("control-character")
            else
                -- not %c: depending on the system it also counts bytes of characters like the arrow to the left (R4-300)
                local s,e=text:find('^[^"\\\1-\31]+',pos)
                out[#out+1]=text:sub(s,e); pos=e+1
            end
        end
        return table.concat(out)
    end
    function value(depth)
        if depth>J.MAX_DEPTH then fail("too-deep") end
        nodes=nodes+1
        if nodes>J.MAX_NODES then fail("too-many-values") end
        skip()
        local c=text:sub(pos,pos)
        if c=="{" then
            pos=pos+1
            local t,seen={},{}
            skip()
            if text:sub(pos,pos)=="}" then pos=pos+1; return t end
            while true do
                skip()
                if text:sub(pos,pos)~='"' then fail("expected-key") end
                local k=str()
                if seen[k] then fail("duplicate-key") end
                seen[k]=true
                skip()
                if text:sub(pos,pos)~=":" then fail("expected-colon") end
                pos=pos+1
                t[k]=value(depth+1)
                skip()
                local d=text:sub(pos,pos)
                pos=pos+1
                if d=="}" then return t end
                if d~="," then pos=pos-1; fail("expected-comma") end
            end
        elseif c=="[" then
            pos=pos+1
            local t={}
            skip()
            if text:sub(pos,pos)=="]" then pos=pos+1; return t end
            while true do
                t[#t+1]=value(depth+1)
                skip()
                local d=text:sub(pos,pos)
                pos=pos+1
                if d=="]" then return t end
                if d~="," then pos=pos-1; fail("expected-comma") end
            end
        elseif c=='"' then return str()
        elseif text:find("^true",pos) then pos=pos+4; return true
        elseif text:find("^false",pos) then pos=pos+5; return false
        elseif text:find("^null",pos) then fail("null")
        else
            local s=pos
            if text:sub(pos,pos)=="-" then pos=pos+1 end
            local int=text:match("^%d+",pos)
            if not int or (#int>1 and int:sub(1,1)=="0") then pos=s; fail("unexpected") end
            pos=pos+#int
            local frac=text:match("^%.%d+",pos)
            if frac then pos=pos+#frac elseif text:sub(pos,pos)=="." then fail("bad-number") end
            local exp=text:match("^[eE][-+]?%d+",pos)
            if exp then pos=pos+#exp elseif text:find("^[eE]",pos) then fail("bad-number") end
            local num=text:sub(s,pos-1)
            local v=tonumber(num)
            if not v or v~=v or v==math.huge or v==-math.huge then fail("bad-number") end
            return v
        end
    end
    local ok,result=pcall(function()
        local v=value(1)
        skip()
        if pos<=#text then fail("trailing-text") end
        return v
    end)
    if ok then return result end
    if type(result)=="table" then return nil,result end
    return nil,{msg=tostring(result)}
end

-- Canonical text: sorted keys, two-space indent (pretty) or compact. Tables with keys 1..n are arrays.
local function isArray(t)
    local n=0
    for _ in pairs(t) do n=n+1 end
    if n==0 then return false end
    for i=1,n do if t[i]==nil then return false end end
    return true
end
local function quote(s)
    return '"'..s:gsub('[\1-\31"\\]',function(c)
        local m={['"']='\\"',["\\"]="\\\\",["\n"]="\\n",["\r"]="\\r",["\t"]="\\t"}
        return m[c] or string.format("\\u%04x",c:byte())
    end)..'"'
end
function J.encode(v,pretty,indent)
    indent=indent or ""
    local t=type(v)
    if t=="string" then return quote(v) end
    if t=="boolean" then return tostring(v) end
    if t=="number" then
        if v==math.floor(v) and math.abs(v)<2^53 then return string.format("%.0f",v) end
        return string.format("%.10g",v)
    end
    if t~="table" then return "null" end
    local nl=pretty and "\n" or ""
    local inner=pretty and indent.."  " or ""
    local sep=pretty and ": " or ":"
    local parts={}
    if isArray(v) then
        local simple=true
        for _,x in ipairs(v) do if type(x)=="table" then simple=false end end
        for _,x in ipairs(v) do parts[#parts+1]=J.encode(x,pretty,inner) end
        if simple or not pretty then return "["..table.concat(parts,pretty and ", " or ",").."]" end
        return "["..nl..inner..table.concat(parts,","..nl..inner)..nl..indent.."]"
    end
    local keys={}
    for k in pairs(v) do keys[#keys+1]=tostring(k) end
    table.sort(keys)
    for _,k in ipairs(keys) do
        local x=v[k]
        if x==nil then x=v[tonumber(k)] end
        parts[#parts+1]=quote(k)..sep..J.encode(x,pretty,inner)
    end
    if #parts==0 then return "{}" end
    return "{"..nl..inner..table.concat(parts,","..nl..inner)..nl..indent.."}"
end
