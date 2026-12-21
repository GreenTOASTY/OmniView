local _,ns=...
-- Private archive blocks use raw DEFLATE in Base64. The client unpacks them itself; should an update take that
-- function away, the decoder below does it, slower. It caps the output at the advertised size and checks the Adler-32.
local C={MAX=16*1024*1024}
ns.WorkspaceHistoryCodec=C

local alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local decode={}
for i=1,#alphabet do decode[alphabet:byte(i)]=i-1 end
local function base64(s,pause)
    if #s%4~=0 then return nil end
    local out={}
    for i=1,#s,4 do
        if pause and i%4096==1 then pause() end
        local a,b,c,d=s:byte(i,i+3)
        local x,y,z,w=decode[a],decode[b],decode[c],decode[d]
        if not x or not y or (not z and c~=61) or (not w and d~=61) then return nil end
        local one=math.floor(x*4+y/16)
        if c==61 then
            if d~=61 or i+3~=#s then return nil end
            out[#out+1]=string.char(one)
        elseif d==61 then
            if i+3~=#s then return nil end
            out[#out+1]=string.char(one,(y*16+math.floor(z/4))%256)
        else
            out[#out+1]=string.char(one,(y*16+math.floor(z/4))%256,(z*64+w)%256)
        end
    end
    return table.concat(out)
end

local ORDER={16,17,18,0,8,7,9,6,10,5,11,4,12,3,13,2,14,1,15}
local lengths={3,4,5,6,7,8,9,10,11,13,15,17,19,23,27,31,35,43,51,59,67,83,99,115,131,163,195,227,258}
local distances={1,2,3,4,5,7,9,13,17,25,33,49,65,97,129,193,257,385,513,769,1025,1537,2049,3073,4097,6145,8193,12289,16385,24577}
local char={}
for i=0,255 do char[i]=string.char(i) end

local function inflate(s,expected,pause)
    local pos,bits,carry=1,0,0
    local out,n={},0
    local function read(k)
        while bits<k do
            local byte=s:byte(pos)
            if not byte then error("truncated DEFLATE block") end
            carry,bits,pos=carry+byte*2^bits,bits+8,pos+1
        end
        local size=2^k
        local value=carry%size
        carry,bits=math.floor(carry/size),bits-k
        return value
    end
    -- canonical codes: {count per length, symbols in order}
    local function tree(sizes,from,to)
        local count,at,symbols={},{},{}
        for i=0,15 do count[i]=0 end
        for i=from,to do count[sizes[i]]=count[sizes[i]]+1 end
        count[0]=0
        at[1]=1
        for i=1,14 do at[i+1]=at[i]+count[i] end
        for i=from,to do
            local size=sizes[i]
            if size>0 then symbols[at[size]]=i-from; at[size]=at[size]+1 end
        end
        return {count,symbols}
    end
    local function symbol(t)
        local count,key,first,index=t[1],0,0,1
        for size=1,15 do
            key=key+read(1)
            local c=count[size]
            if key-c<first then return t[2][index+key-first] end
            index,first=index+c,(first+c)*2
            key=key*2
        end
        error("invalid Huffman code")
    end
    local fixedLiterals,fixedDistances
    local function dynamic()
        local literals,dists,used=read(5)+257,read(5)+1,read(4)+4
        local sizes={}
        for i=0,18 do sizes[i]=0 end
        for i=1,used do sizes[ORDER[i]]=read(3) end
        local t=tree(sizes,0,18)
        local all,i={},0
        while i<literals+dists do
            local s=symbol(t)
            if s<16 then all[i]=s; i=i+1
            else
                local value,times=0,0
                if s==16 then
                    if i==0 then error("invalid code lengths") end
                    value,times=all[i-1],3+read(2)
                elseif s==17 then times=3+read(3) else times=11+read(7) end
                if i+times>literals+dists then error("invalid code lengths") end
                for _=1,times do all[i]=value; i=i+1 end
            end
        end
        return tree(all,0,literals-1),tree(all,literals,literals+dists-1)
    end
    local final,checkAt=nil,0
    repeat
        final=read(1)==1
        local kind=read(2)
        if kind==0 then
            read(bits%8)
            local length=read(16)
            if length+read(16)~=65535 or n+length>expected then return nil end
            for _=1,length do
                if pause and n>=checkAt then pause(); checkAt=n+2048 end
                n=n+1; out[n]=char[read(8)]
            end
        elseif kind==1 or kind==2 then
            local literals,dists
            if kind==2 then literals,dists=dynamic()
            else
                if not fixedLiterals then
                    local sizes={}
                    for i=0,287 do sizes[i]=i<144 and 8 or i<256 and 9 or i<280 and 7 or 8 end
                    fixedLiterals=tree(sizes,0,287)
                    for i=0,29 do sizes[i]=5 end
                    fixedDistances=tree(sizes,0,29)
                end
                literals,dists=fixedLiterals,fixedDistances
            end
            while true do
                if pause and n>=checkAt then pause(); checkAt=n+2048 end
                local symbol_=symbol(literals)
                if symbol_<256 then
                    if n>=expected then return nil end
                    n=n+1
                    out[n]=char[symbol_]
                elseif symbol_==256 then
                    break
                else
                    local i=symbol_-256
                    local length=lengths[i]
                    if not length then return nil end
                    if i>=9 and i<29 then length=length+read(math.floor((i-5)/4)) end
                    local d=symbol(dists)+1
                    local distance=distances[d]
                    if not distance then return nil end
                    if d>=5 then distance=distance+read(math.floor((d-3)/2)) end
                    if distance>n or n+length>expected then return nil end
                    for _=1,length do n=n+1; out[n]=out[n-distance] end
                end
            end
        else
            return nil
        end
    until final
    return n==expected and table.concat(out) or nil
end

local function checksum(s,pause)
    local a,b=1,0
    for i=1,#s do
        if pause and i%4096==1 then pause() end
        a=(a+s:byte(i))%65521; b=(b+a)%65521
    end
    return b*65536+a
end

-- R4-171 step 32.4: DEFLATE by the client itself, in the form the decoder above reads. nil when this client lacks it
-- or when the text does not come back exactly.
function C.canDeflate()
    local native=C_EncodingUtil
    local methods=Enum and Enum.CompressionMethod
    return native and methods and methods.Deflate~=nil and type(native.CompressString)=="function"
        and type(native.DecompressString)=="function" and type(native.EncodeBase64)=="function"
        and type(native.DecodeBase64)=="function" or false
end
function C.deflate(text)
    if not C.canDeflate() then return nil end
    local native,method=C_EncodingUtil,Enum.CompressionMethod.Deflate
    local ok,packed=pcall(native.CompressString,text,method)
    if not ok or type(packed)~="string" then return nil end
    local ok2,out=pcall(native.EncodeBase64,packed)
    if not ok2 or type(out)~="string" or out:find("[^%w+/=]") then return nil end
    return C.inflate(out,#text)==text and out or nil
end
function C.inflate(packed,expected)
    local native=C_EncodingUtil
    local methods=Enum and Enum.CompressionMethod
    local raw
    if native and type(native.DecodeBase64)=="function" then
        local ok,value=pcall(native.DecodeBase64,packed)
        if ok and type(value)=="string" then raw=value end
    end
    raw=raw or base64(packed)
    if not raw then return nil end
    if native and methods and methods.Deflate and type(native.DecompressString)=="function" then
        local ok,value=pcall(native.DecompressString,raw,methods.Deflate)
        if ok and type(value)=="string" and #value==expected then return value end
    end
    local ok,value=pcall(inflate,raw,expected)
    return ok and value or nil
end

function C.unpack(block,pause)
    if type(block)~="table" then return nil end
    local expected,sum,packed=block[1],block[2],block[3]
    if type(expected)~="number" or expected<0 or expected>C.MAX or expected~=math.floor(expected)
        or type(sum)~="number" or type(packed)~="string" or #packed>(C.MAX+2048)*2 then return nil end
    local native=C_EncodingUtil
    local methods=Enum and Enum.CompressionMethod
    local raw,result
    if native and type(native.DecodeBase64)=="function" then
        local ok,value=pcall(native.DecodeBase64,packed)
        if ok and type(value)=="string" then raw=value end
    end
    raw=raw or base64(packed,pause)
    if not raw then return nil end
    if native and methods and methods.Deflate and type(native.DecompressString)=="function" then
        local ok,value=pcall(native.DecompressString,raw,methods.Deflate)
        if ok and type(value)=="string" and #value==expected then return value end
    end
    local ok,value
    if pause then
        -- Lua 5.1 cannot yield through pcall. Resume catches the same decoder errors.
        local decoder=coroutine.create(inflate)
        ok,value=coroutine.resume(decoder,raw,expected,coroutine.yield)
        while ok and coroutine.status(decoder)~="dead" do
            pause()
            ok,value=coroutine.resume(decoder)
        end
    else ok,value=pcall(inflate,raw,expected) end
    if ok and value and checksum(value,pause)==sum then result=value end
    return result
end

