local _,ns=...
-- R4-171 (owner 19.12.2026: "alles atomar speichern … ohne redundanzen … dass nach wie vor alle daten aufgezeichnet
-- werden"): the answers of the built-in damage meter as single amounts. Before, every answer was written whole, although
-- in four of five only "per second" had moved with the fight's clock.
--   A list (combatSources / combatSpells) is taken apart: each entry has a fixed part (spell, creature, player …)
--   with \2 in the place of every number, and its numbers. combat.damagemeter@2 then holds
--     base     row whose state this one changes (nil: complete in itself; always in the same store segment)
--     seconds  clock of the fight, from amount / per second
--     head     what stands around the list, only without base
--     keys     fixed parts new in this row; they continue the numbering of the base. "\4r.i" stands for the fixed
--              part i in keys of the row from[r], so that each one is written once per store segment
--     from     rows the keys point to
--     data     "number:values" separated by ";", only entries whose numbers changed. 0 = the values around the list
--              (longer than one stored text: the rest goes on behind the keys, in entries that begin with "\6")
--     order    entries in their order, only when it is not "largest total first, then by number" of all entries
--   Values begin with totalAmount, the others follow in the order of the fixed part. An empty value is:
--     amountPerSecond = totalAmount / seconds, amount = totalAmount, maxAmount = the largest and totalAmount
--     (around the list) = the sum of the totals, durationSeconds = seconds without decimals, others 0.
--   A value is only left empty when exactly this comes out (per second: within the seven digits the client has).
-- Same format in tools/meter_format.py.
local M={MARK="\2",POINT="\4",REST="\6",MAX_LIST=60,MAX_TEXT=8000}
ns.MeterFormat=M

local NUMBERS={amountPerSecond=true,amount=true,overkillAmount=true,totalAmount=true,deathTimeSeconds=true,
    deathRecapID=true,maxAmount=true,durationSeconds=true}
local floor,abs=math.floor,math.abs
function M.breathe() end    -- called between entries, so that a long list can be spread over several frames
local function number(v) return string.format("%.14g",v) end

-- fixed part, names and texts of the numbers
local function apart(text)
    local names,values={},{}
    local fixed=text:gsub("([%a]+)=(%-?[%d][%d%.eE+-]*)%f[,}%z]",function(name,value)
        if not NUMBERS[name] or not tonumber(value) then return end
        names[#names+1]=name; values[#values+1]=value
        return name.."="..M.MARK
    end)
    return fixed,names,values
end
local function together(fixed,values)
    local i=0
    return (fixed:gsub(M.MARK,function() i=i+1; return values[i] end))
end
local namesOf=setmetatable({},{__mode="k"})
local function namesIn(keys,i)
    local cache=namesOf[keys]
    if not cache then cache={}; namesOf[keys]=cache end
    if not cache[i] then
        local names={}
        for name in keys[i]:gmatch("(%a+)="..M.MARK) do names[#names+1]=name end
        cache[i]=names
    end
    return cache[i]
end

-- "{combatSpells.{1.{…},2.{…}},maxAmount=5,totalAmount=9}" -> head, list of entries; nil when it has another shape
local function parse(text)
    local front,list,back=text:match("^({%a+%.)(%b{})(.*})$")
    if not list then return end
    local entries,long={},list:sub(1,3)=="{n="
    local at=2
    if long then at=(list:find(",",1,true) or #list)+1 end
    while at<#list do
        local index,body,after=list:match("^(%d*)%.?(%b{})()",at)
        if not body then return end
        if long then entries[#entries+1]=body else entries[tonumber(index) or 0]=body end
        at=after+1
    end
    local head,names,values=apart(front..M.MARK.."L"..back)
    return {entries=entries,head=head,headNames=names,headValues=values}
end
local function listText(entries)
    local n,out=#entries,{}
    if n>M.MAX_LIST then return "{n="..n..","..table.concat(entries,",").."}" end
    for i=1,n do out[i]=tostring(i) end
    table.sort(out)
    for i=1,n do out[i]=out[i]..".{"..entries[tonumber(out[i])]:sub(2) end
    return "{"..table.concat(out,",").."}"
end
local function headText(head,values,entries)
    local i=0
    local text=head:gsub(M.MARK.."(L?)",function(l)
        if l=="L" then return "\3" end
        i=i+1; return values[i]
    end)
    local a,b=text:find("\3",1,true)
    return text:sub(1,a-1)..listText(entries)..text:sub(b+1)
end

local function total(names,values)
    for i,name in ipairs(names) do if name=="totalAmount" then return values[i],i end end
end
local function sameRate(v,amount,seconds)
    v=tonumber(v)
    if v==0 and amount==0 then return true end
    return v and seconds and abs(v-amount/seconds)<=2e-6*abs(v) or false
end
-- the numbers of one entry as stored text
local function packValues(names,values,seconds)
    local whole,at=total(names,values)
    local amount=tonumber(whole)
    local out={whole or ""}
    for i,name in ipairs(names) do
        if i~=at then
            local v=values[i]
            if name=="amountPerSecond" then if amount and sameRate(v,amount,seconds) then v="" end
            elseif name=="amount" then if v==whole then v="" end
            elseif v=="0" then v="" end
            out[#out+1]=v
        end
    end
    return (table.concat(out,","):gsub(",+$",""))
end
local function split(text)
    local out={}
    for v in (text..","):gmatch("([^,]*),") do out[#out+1]=v end
    return out
end
local function unpackValues(names,text,seconds)
    local stored,out=split(text),{}
    local whole=stored[1] or ""
    local n=1
    for i,name in ipairs(names) do
        if name=="totalAmount" then out[i]=whole
        else
            n=n+1
            local v=stored[n] or ""
            if v=="" then
                if name=="amountPerSecond" then
                    local amount=tonumber(whole) or 0
                    v=amount==0 and "0" or number(amount/(tonumber(seconds) or 1))
                elseif name=="amount" then v=whole
                else v="0" end
            end
            out[i]=v
        end
    end
    return out
end
local function sums(s)
    local most,sum=0,0
    for _,i in ipairs(s.order) do
        local v=tonumber(s.values[i]:match("^[^,]*")) or 0
        if v>most then most=v end
        sum=sum+v
    end
    return most,sum
end
local function headDefault(name,s,most,sum)
    if name=="maxAmount" then return number(most) end
    if name=="totalAmount" then return number(sum) end
    if name=="durationSeconds" then return s.seconds and number(floor(tonumber(s.seconds))) or "0" end
    return "0"
end
-- all entries, largest total first, then by number
local function usual(count,values)
    local out,amount={},{}
    for i=1,count do out[i]=i; amount[i]=tonumber(values[i]:match("^[^,]*")) or 0 end
    table.sort(out,function(a,b)
        if amount[a]~=amount[b] then return amount[a]>amount[b] end
        return a<b
    end)
    return out
end
local function equal(a,b)
    if #a~=#b then return false end
    for i=1,#a do if a[i]~=b[i] then return false end end
    return true
end

-- Answer text -> state {head, headValues, keys, values, order, seconds, content}; nil when the answer has another
-- shape. old: a state whose numbering goes on. content: the same for two answers that differ only in the clock.
function M.state(text,old)
    local p=parse(text)
    if not p then return end
    if old and old.head~=p.head then old=nil end
    local s={head=p.head,keys={},values={},order={},known=old and #old.keys or 0}
    local index={}
    for i=1,s.known do
        s.keys[i]=old.keys[i]; s.values[i]=old.values[i]
        local list=index[old.keys[i]]
        if list then list[#list+1]=i else index[old.keys[i]]={i,at=0} end
    end
    local names,values={},{}
    local best=0
    for n,body in ipairs(p.entries) do
        M.breathe()
        local key
        key,names[n],values[n]=apart(body)
        if together(key,values[n])~=body then return end
        local list=index[key]
        if not list then list={at=0}; index[key]=list end
        list.at=list.at+1
        local i=list[list.at]
        if not i then i=#s.keys+1; s.keys[i]=key; list[list.at]=i end
        s.order[n]=i
        -- the clock from the entry with the largest amount
        local amount,rate=tonumber((total(names[n],values[n]))),nil
        for k,name in ipairs(names[n]) do if name=="amountPerSecond" then rate=tonumber(values[n][k]) end end
        if amount and rate and rate>0 and amount>best then best=amount; s.seconds=string.format("%.9g",amount/rate) end
    end
    if headText(p.head,p.headValues,p.entries)~=text then return end
    local seconds=tonumber(s.seconds)
    for n,i in ipairs(s.order) do s.values[i]=packValues(names[n],values[n],seconds) end
    local most,sum=sums(s)
    local around,content={},{}
    for i,name in ipairs(p.headNames) do
        local v=p.headValues[i]
        local short=v==headDefault(name,s,most,sum) and "" or v
        around[i]=short
        content[i]=name=="durationSeconds" and "" or short
        if name=="durationSeconds" and not s.seconds then s.clock=v end
    end
    s.headValues=table.concat(around,","):gsub(",+$","")
    local parts={s.head,table.concat(content,",")}
    for _,i in ipairs(s.order) do parts[#parts+1]=s.keys[i]; parts[#parts+1]=s.values[i] end
    s.content=table.concat(parts,"\31")
    s.clock=s.seconds or s.clock
    return s
end

-- Fields of combat.damagemeter@2 for state s, as a change of base state old (nil: complete). s must have been
-- made with the same old. known: optional, key -> {row, number} of a fixed part already written in this store
-- segment. nil when a field would get too long for the store.
function M.fields(s,old,known)
    local f={seconds=s.seconds}
    if old and old.head~=s.head then old=nil end
    if not old then f.head=s.head end
    local first=old and #old.keys or 0
    local keys,data,from,number={},{},{},{}
    if s.headValues~="" then data[1]="0:"..s.headValues end
    for i=first+1,#s.keys do
        local key=s.keys[i]
        local at=known and #key>12 and known[key]
        if at then
            if not number[at[1]] then from[#from+1]=at[1]; number[at[1]]=#from end
            key=M.POINT..number[at[1]].."."..at[2]
        end
        keys[#keys+1]=key
    end
    if #from>0 then f.from=from end
    for i=1,#s.keys do
        if i>first or old.values[i]~=s.values[i] then data[#data+1]=i..":"..s.values[i] end
    end
    -- 22.12.2026: 350 participants of a battleground were 75 KB in every row, because their first row was too long here
    local whole,from1=table.concat(data,";"),1
    while #whole-from1>=M.MAX_TEXT do
        local cut=from1+M.MAX_TEXT-1
        while cut>from1 and whole:byte(cut)~=59 do cut=cut-1 end
        if cut==from1 then return end
        if from1==1 then f.data=whole:sub(1,cut-1) else keys[#keys+1]=M.REST..whole:sub(from1,cut-1) end
        from1=cut+1
    end
    if from1>1 then keys[#keys+1]=M.REST..whole:sub(from1) elseif whole~="" then f.data=whole end
    if #keys>0 then f.keys=keys end
    if not equal(s.order,usual(#s.keys,s.values)) then f.order=#s.order>0 and table.concat(s.order,",") or "-" end
    if #keys>500 or #from>500 or #(f.data or "")>8000 or #(f.order or "")>8000 or #s.head>8000 then return end
    for _,k in ipairs(keys) do if #k>8001 then return end end
    return f
end

-- State of a row; old: state of its base row, get(seq): the fields of another row of the journal.
function M.read(f,old,get)
    if not f.head and not old then return end
    local s={head=f.head or old.head,keys={},values={},seconds=f.seconds,headValues=""}
    if not f.head then
        for i=1,#old.keys do s.keys[i]=old.keys[i]; s.values[i]=old.values[i] end
    end
    local data=f.data or ""
    for _,key in ipairs(f.keys or {}) do
        if key:sub(1,1)==M.REST then data=data..";"..key:sub(2) else
        local r,i=key:match("^"..M.POINT.."(%d+)%.(%d+)$")
        if r then
            local row=get and f.from and f.from[tonumber(r)] and get(f.from[tonumber(r)])
            key=row and row.keys and row.keys[tonumber(i)]
            if not key then return end
        end
        s.keys[#s.keys+1]=key
        end
    end
    for part in data:gmatch("[^;]+") do
        local i,v=part:match("^(%d+):(.*)$")
        i=tonumber(i)
        if i==0 then s.headValues=v elseif i then s.values[i]=v end
    end
    for i=1,#s.keys do if not s.values[i] then return end end
    if f.order then
        s.order={}
        for i in f.order:gmatch("%d+") do s.order[#s.order+1]=tonumber(i) end
    else s.order=usual(#s.keys,s.values) end
    return s
end
-- The client's answer again, as text in the form of Journal/StateStream.lua.
function M.text(s)
    local entries={}
    for n,i in ipairs(s.order) do entries[n]=together(s.keys[i],unpackValues(namesIn(s.keys,i),s.values[i],s.seconds)) end
    local most,sum=sums(s)
    local stored,values,i=split(s.headValues),{},0
    for name in s.head:gsub(M.MARK.."L",""):gmatch("(%a+)="..M.MARK) do
        i=i+1
        local v=stored[i] or ""
        values[i]=v=="" and headDefault(name,s,most,sum) or v
    end
    return headText(s.head,values,entries)
end

-- Reader for rows of a journal: fn(seq,fields) gives the answer as text, nil when a row it needs is missing.
-- get(seq) returns the fields of a row.
function M.reader(get)
    local new,old,count={},{},0
    local function state(seq,f)
        if type(f)~="table" then return end
        local s=new[seq] or old[seq]
        if not s then
            -- the chain of changes back to a known state, then forward again
            local chain,at,row={},seq,f
            while row do
                chain[#chain+1]={at,row}
                if not row.base or row.base>=at then break end
                at=row.base
                s=new[at] or old[at]
                if s then break end
                row=get(at)
                if type(row)~="table" then return end
            end
            for i=#chain,1,-1 do
                s=M.read(chain[i][2],s,get)
                if not s then return end
            end
        end
        if not new[seq] then
            if count>=400 then new,old,count={},new,0 end
            new[seq]=s; count=count+1
        end
        return s
    end
    return function(seq,f)
        local s=state(seq,f)
        return s and M.text(s)
    end
end
