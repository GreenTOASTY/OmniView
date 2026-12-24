local _,ns=...
-- Query and formula engine. Definitions are plain data trees (from the component
-- specification); nothing here is executed as code. Every node is checked against a whitelist,
-- node count and depth are limited, named references are checked for cycles, units are inferred
-- before anything runs. A value that cannot be computed is nil with a status, never 0 or NaN.
--
-- Query:   {source="kills", range=RANGE?, where={{field,op,value},...}?, group=FIELD|"day"|"hour"|"minute"|
--           "weekday"|"session"|GROUP_LIST?, measure=MEASURE?, sort="value"|"key"?, limit=N?}
-- Measure: {agg="count"|"sum"|"avg"|"min"|"max"|"distinct"|"latest"|"median"|"percentile"|"stddev"|"variance"|
--           "spread", field=?, p=1..99 (percentile), derive="gap"|"diff"?, of={agg,field?,group}?}
--           derive: the measure runs over the change to the previous record (gap = seconds, diff = field).
--           of: aggregate over aggregates, e.g. the average of the daily sums (E11).
-- Group list (E10): up to 3 parts; a part is a field, a time group or a value class {field, step=N | bins={..}} (E07).
-- Range:   {last="session"|"today"|"yesterday"|"week"|"lastweek"|"month"|"lastmonth"|"reset"|"weekreset"|"all"} | {minutes=N} |
--           {hours=N} | {days=N} | {from=EPOCH?, to=EPOCH?}; shift=N moves the window N lengths back (E29).
-- Fixed list (R4-234): list={rows={{key,name?,part?},...}, show="open"|"done"|"all"?, part=TEXT?}: only these keys of
--           the group, and what has no record in the period stays visible as open. The value counts the shown rows.
-- Formula: {const=N, unit=?} | {query=QUERY} | {ref="name"} | {op="add"|"sub"|"mul"|"div"|"min"|"max",
--           args={A,B}} | {op="neg"|"abs"|"round"|"floor"|"ceil", args={A}} | {op="per_hour", args={A}, time="active", range=RANGE?}
local Q={MAX_NODES=200,MAX_DEPTH=12,MAX_LIMIT=1000,CACHE=64,MAX_JOINS=12,MAX_JOIN_KEYS=3,MAX_JOIN_WORK=250000}
ns.WorkspaceQuery=Q
local P=ns.WorkspaceProvider

-- R4-35: "latest" = the most recent value of a field (current stock, XP still needed)
local AGG={count=true,sum=true,avg=true,min=true,max=true,distinct=true,latest=true,
    median=true,percentile=true,stddev=true,variance=true,spread=true}
-- E09 (catalog extension 14.12.2026): measures that need every value, not a running sum
local LIST_AGG={median=true,percentile=true,stddev=true,variance=true,spread=true}
Q.TEXT_VIEWS={metric=true,list=true,table=true,timeline=true}
local INNER_AGG={count=true,sum=true,avg=true,min=true,max=true,distinct=true,latest=true}
local DERIVE={gap=true,diff=true}
local MEASURE_KEYS={agg=true,field=true,p=true,derive=true,of=true,clock=true}
-- R4-189: the clock of a measure. left = a recorded remaining time, counted on from its record (record time + FIELD - now);
-- until = FIELD is a point in time (FIELD - now); since = time passed since the point in time FIELD.
-- What has run out does not count for left and until.
local CLOCK={left=true,["until"]=true,since=true}
Q.CLOCK=CLOCK
Q.MAX_GROUP_PARTS=3
Q.MAX_BINS=24
local OPS={eq=true,ne=true,lt=true,le=true,gt=true,ge=true,["in"]=true,contains=true}
local MOMENTS={day=true,week=true,month=true,hour=true}
local TIME_GROUPS={day=true,week=true,month=true,hour=true,minute=true,weekday=true,session=true,dayhour=true}
local BINARY={add=true,add_available=true,sub=true,mul=true,div=true,min=true,max=true}
local UNARY={neg=true,abs=true,round=true,floor=true,ceil=true}
local RATE={per_hour=3600,per_minute=60,rate=true}
function Q.isRate(op) return RATE[op]~=nil end
function Q.displayUnit(unit,override)
    if type(unit)=="string" then
        local base,seconds=unit:match("^rate|([^|]+)|([^|]+)$")
        if base then return "rate|"..(override or base).."|"..seconds end
        -- R4-314: "text" for a value that stands for a name means the name, not its number
        if override=="text" and (unit:sub(1,5)=="name|" or unit=="class" or unit=="race" or unit=="sex") then return unit end
    end
    return override or unit
end
local QUERY_KEYS={source=true,range=true,where=true,group=true,measure=true,sort=true,limit=true,valuation=true,joins=true,span=true,missingGroup=true,list=true}

-- Valuation of loot (field "value"): which price counts, per quality and per item, like a farming
-- tracker. vendor = vendor price; auction = auction price, else vendor; max = the higher; none = 0.
-- {default=MODE, quality={["0"]=MODE..}, items={["2449"]=MODE..}, auctionCut=0..20 (%), boundVendor=bool}
Q.VALUE_MODES={vendor=true,auction=true,["auction-only"]=true,max=true,none=true}
Q.DEFAULT_VALUATION={default="auction"}
function Q.checkValuation(v)
    if v==nil then return true end
    if type(v)~="table" then return nil,"valuation" end
    if v.var~=nil then return ns.WorkspaceControls and ns.WorkspaceControls.isVar(v) or nil,"valuation var" end
    for k in pairs(v) do
        if k~="default" and k~="quality" and k~="items" and k~="auctionCut" and k~="boundVendor" then return nil,"valuation key "..tostring(k) end
    end
    if v.default~=nil and not Q.VALUE_MODES[v.default] then return nil,"valuation default" end
    if v.quality~=nil then
        if type(v.quality)~="table" then return nil,"valuation quality" end
        for k,m in pairs(v.quality) do
            if not (tostring(k):find("^[0-7]$")) or not Q.VALUE_MODES[m] then return nil,"valuation quality "..tostring(k) end
        end
    end
    if v.items~=nil then
        if type(v.items)~="table" then return nil,"valuation items" end
        local n=0
        for k,m in pairs(v.items) do
            n=n+1
            if n>200 or not (tostring(k):find("^%d+$")) or not Q.VALUE_MODES[m] then return nil,"valuation item "..tostring(k) end
        end
    end
    if v.auctionCut~=nil and not (type(v.auctionCut)=="number" and v.auctionCut>=0 and v.auctionCut<=20) then return nil,"valuation cut" end
    if v.boundVendor~=nil and type(v.boundVendor)~="boolean" then return nil,"valuation bound" end
    return true
end
-- The player's own per-item choices (set in the game with a right click) apply in every component
-- and beat the component's rules. Q.userValuation returns {items={["ID"]=MODE},version=n} or nil.
Q.userValuation=nil
local function userItems()
    local u=type(Q.userValuation)=="function" and Q.userValuation() or nil
    return type(u)=="table" and type(u.items)=="table" and u or nil
end
function Q.userMode(item)
    local u=userItems()
    local m=u and item and u.items[tostring(item)]
    return Q.VALUE_MODES[m] and m or nil
end
function Q.modeOf(rec,v,localChoice)
    v=v or Q.DEFAULT_VALUATION
    local mode=not localChoice and Q.userMode(rec.item)
    mode=mode or v.items and rec.item and (v.items[tostring(rec.item)] or v.items[rec.item])
    if not mode and rec.quality and v.quality then mode=v.quality[tostring(rec.quality)] or v.quality[rec.quality] end
    mode=mode or v.default or "auction"
    -- bound items cannot be sold at the auction house
    if rec.bound and v.boundVendor~=false and (mode=="auction" or mode=="max") then mode="vendor" end
    return mode
end
function Q.valueOf(rec,v,localChoice)
    local mode=Q.modeOf(rec,v,localChoice)
    if mode=="none" then return 0 end
    local qty=rec.quantity or 1
    local vendor=rec.vendorEach and rec.vendorEach*qty or nil
    if mode=="vendor" then return vendor end
    local each=rec.auctionEach
    if each and v and v.auctionCut then each=math.floor(each*(100-v.auctionCut)/100) end
    local auction=each and each*qty or nil
    if mode=="auction-only" then return not rec.bound and auction or nil end
    if mode=="auction" then return auction or vendor end
    if auction and vendor then return math.max(auction,vendor) end
    return auction or vendor
end
-- R4-35: minutes for short comparisons ("last 10 minutes"), also per sub-formula
local RANGE_KEYS={last=true,seconds=true,minutes=true,hours=true,days=true,from=true,to=true,shift=true,since=true,run=true}
local LAST={session=true,today=true,all=true,yesterday=true,week=true,lastweek=true,month=true,lastmonth=true,reset=true,weekreset=true}
-- R4-302: one day of the current week, Monday first
Q.DAYS={"mon","tue","wed","thu","fri","sat","sun"}
local DAY_AT={}
for i,name in ipairs(Q.DAYS) do LAST[name]=true; DAY_AT[name]=i-1 end
Q.LAST=LAST

function Q.defaultMeasure(source)
    return (source=="activity" or source=="combat_time" or source=="span_time") and "sum" or "count"
end
local function measureOf(q) return q.measure or {agg=Q.defaultMeasure(q.source)} end
local function isInt(v) return type(v)=="number" and v==v and v==math.floor(v) and math.abs(v)<2^53 end
local function scalar(v)
    if type(v)=="table" then return ns.WorkspaceControls~=nil and ns.WorkspaceControls.isVar(v) end
    local t=type(v)
    return t=="string" or t=="boolean" or (t=="number" and v==v)
end

local function checkRange(r)
    if r==nil then return true end
    if type(r)~="table" then return nil,"range" end
    for k in pairs(r) do if not RANGE_KEYS[k] then return nil,"range key "..tostring(k) end end
    -- R4-35: periods from a control of the workspace
    local K=ns.WorkspaceControls
    -- R4-238: the player chooses the period itself (session, today, week ...)
    if K and K.isVar(r.last) then
        for k in pairs(r) do if k~="last" then return nil,"range last" end end
        return true
    end
    if r.last~=nil and not LAST[r.last] then return nil,"range last" end
    if r.since~=nil then
        for k in pairs(r) do if k~="since" then return nil,"range since" end end
        return K and K.validName(r.since) and true or nil,"range since"
    end
    -- R4-227: the current or last run of a stopwatch
    if r.run~=nil then
        for k in pairs(r) do if k~="run" then return nil,"range run" end end
        return K and K.validName(r.run) and true or nil,"range run"
    end
    for _,k in ipairs({"seconds","minutes","hours","days"}) do
        if K and K.isVar(r[k]) then
            for other in pairs(r) do if other~=k then return nil,"range "..k end end
            return true
        end
    end
    for _,k in ipairs({"seconds","minutes","hours","days","from","to"}) do
        if r[k]~=nil and not (isInt(r[k]) and r[k]>=0) then return nil,"range "..k end
    end
    -- R4-292: how far back may come from a control (leafing through days)
    if r.shift~=nil and not (K and K.isVar(r.shift) or isInt(r.shift) and r.shift>=0 and r.shift<=520) then return nil,"range shift" end
    if r.shift and (r.last=="session" or r.last=="all") then return nil,"range shift" end
    return true
end

Q.checkRange=checkRange

local function source(id)
    if type(id)~="string" then return end
    if not P.sources[id] and P.isRaw(id) then P.syncRaw() end
    if not P.sources[id] and id:sub(1,7)=="raw:ev." then P.defineEvents(id) end
    if not P.sources[id] and id:sub(1,8)=="list:ev." then P.defineEvents("raw:"..id:sub(6)) end
    if not P.sources[id] and P.isList(id) then P.genericList(P.RAW..id:sub(#P.LIST+1)) end
    if not P.sources[id] and P.isSpans and P.isSpans(id) then P.defineSpans(id) end
    return P.sources[id]
end

local function isRowSource(id)
    return id~="activity" and id~="combat_time" and id~="span_time"
end
-- E03-E05: sources whose records are time spans (start .. t); "activity" adds the active play spans for span sets
function Q.isIntervalSource(id)
    if id=="intervals" or id=="combat_intervals" then return true end
    local src=source(id)
    return src~=nil and src.fields~=nil and src.fields.start~=nil and src.fields.start[1]=="int" and not P.isRaw(id)
end
-- E04-E06 time links: during (the event lies in the right span), overlap (two spans overlap), before/after
-- (within N seconds), asof (the last right record up to the event, optionally not older than N seconds)
Q.TIME_LINKS={during=true,overlap=true,before=true,after=true,asof=true}
Q.MAX_WITHIN=86400

function Q.linkField(field)
    if type(field)~="string" then return end
    local index,key=field:match("^link([1-9]%d*)%.(.+)$")
    if index then return tonumber(index),key end
end

function Q.sourceFields(id)
    local src=source(id)
    if not src then return {} end
    if not isRowSource(id) then return src.fields end
    local fields={t={"int"}}
    if not src.external then fields.actor,fields.seq,fields.session={"int"},{"int"},{"int"} end
    for key,meta in pairs(src.fields) do fields[key]=meta end
    return fields
end

function Q.linkCompatible(leftKey,leftMeta,rightKey,rightMeta)
    if not (leftMeta and rightMeta) then return false end
    if leftKey=="trackedQuest" or rightKey=="trackedQuest" or leftKey=="value" or rightKey=="value" then return false end
    local a,b=leftMeta[1],rightMeta[1]
    return a==b or (a=="int" and b=="number") or (a=="number" and b=="int")
end

function Q.linkKeys(link)
    return link.on or {{link.left,link.right}}
end

-- Field names in each successive join are qualified as link1.name, link2.name, etc.
function Q.fields(q)
    local id=q.source
    local src=source(id)
    if not src then return nil,"source "..tostring(id) end
    if q.joins==nil then return Q.sourceFields(id) end
    if not isRowSource(id) or type(q.joins)~="table" or #q.joins<1 or #q.joins>Q.MAX_JOINS then
        return nil,"joins"
    end
    for i in pairs(q.joins) do
        if not isInt(i) or i<1 or i>#q.joins then return nil,"joins" end
    end
    local fields=Q.sourceFields(id)
    for i=1,#q.joins do
        local link=q.joins[i]
        if type(link)~="table" or not source(link.source) or not isRowSource(link.source) then return nil,"join source" end
        for key in pairs(link) do
            if key~="source" and key~="left" and key~="right" and key~="on" and key~="mode" and key~="time" and key~="within" and key~="unique" then return nil,"join key" end
        end
        if link.mode~=nil and link.mode~="inner" and link.mode~="left" then return nil,"join mode" end
        if link.on~=nil and (link.left~=nil or link.right~=nil or type(link.on)~="table") then return nil,"join keys" end
        if link.time~=nil then
            if not Q.TIME_LINKS[link.time] then return nil,"join time" end
            local needs=link.time=="before" or link.time=="after"
            local may=needs or link.time=="asof"
            if link.within~=nil and not (may and ns.WorkspaceControls and ns.WorkspaceControls.isVar(link.within)) and not (may and isInt(link.within) and link.within>=1 and link.within<=Q.MAX_WITHIN) then return nil,"join within" end
            if needs and link.within==nil then return nil,"join within" end
            if (link.time=="during" or link.time=="overlap") and not Q.isIntervalSource(link.source) then return nil,"join time source" end
            if link.time=="overlap" and not Q.isIntervalSource(id) then return nil,"join time source" end
        elseif link.within~=nil then return nil,"join within" end
        -- S02: unique pairs. Only matches whose FIELD sorts after the record's own value: no A+A, not both A+B and B+A
        if link.unique~=nil then
            local right=Q.sourceFields(link.source)
            if link.time==nil or type(link.unique)~="string" or not fields[link.unique] or not right[link.unique] then return nil,"join unique" end
        end
        local keys=Q.linkKeys(link)
        if link.time~=nil and link.on==nil and link.left==nil and link.right==nil then keys={} end
        if (#keys<1 and link.time==nil) or #keys>Q.MAX_JOIN_KEYS then return nil,"join keys" end
        for k in pairs(keys) do
            if not isInt(k) or k<1 or k>#keys then return nil,"join keys" end
        end
        local right=Q.sourceFields(link.source)
        for k=1,#keys do
            local pair=keys[k]
            if type(pair)~="table" or type(pair[1])~="string" or type(pair[2])~="string" then return nil,"join fields" end
            for key in pairs(pair) do if key~=1 and key~=2 then return nil,"join fields" end end
            local _,leftKey=Q.linkField(pair[1])
            local leftMeta,rightMeta=fields[pair[1]],right[pair[2]]
            if not Q.linkCompatible(leftKey or pair[1],leftMeta,pair[2],rightMeta) then
                local function name(field)
                    return field:sub(1,80):gsub("[\1-\31|]","?")
                end
                local detail
                if not leftMeta then detail="unknown left field "..name(pair[1]).." ("..name(id).." or earlier join)"
                elseif not rightMeta then detail="unknown right field "..name(pair[2]).." ("..name(link.source)..")"
                else detail="incompatible keys "..name(pair[1]).." and "..name(pair[2]) end
                return nil,"join fields "..i..": "..detail
            end
        end
        for key,meta in pairs(right) do
            -- Loot value depends on the valuation rules of the base query.
            if key~="value" then fields["link"..i.."."..key]=meta end
        end
        fields["link"..i..".matched"]={"bool"}
        if link.time~=nil then fields["link"..i..".offset"]={"number","seconds"} end
    end
    return fields
end
Q.linkKeysOf=function(link)
    if link.time~=nil and link.on==nil and link.left==nil and link.right==nil then return {} end
    return Q.linkKeys(link)
end

-- Returns the unit of the query result or nil, err.
-- A group: a field, a time group, a value class {field, step | bins} or a list of up to 3 of these.
local function checkGroupPart(g,fields)
    if type(g)=="string" then
        if TIME_GROUPS[g] or fields[g] then return true end
        return nil,"group "..g
    end
    if type(g)~="table" or #g>0 then return nil,"group" end
    for k in pairs(g) do if k~="field" and k~="step" and k~="bins" then return nil,"group key "..tostring(k) end end
    local f=fields[g.field]
    if not f or (f[1]~="int" and f[1]~="number") then return nil,"group field" end
    if (g.step==nil)==(g.bins==nil) then return nil,"group class" end
    if g.step~=nil and not (type(g.step)=="number" and g.step>0 and g.step==g.step and g.step<2^40) then return nil,"group step" end
    if g.bins~=nil then
        if type(g.bins)~="table" or #g.bins<1 or #g.bins>Q.MAX_BINS then return nil,"group bins" end
        for i,b in ipairs(g.bins) do
            if type(b)~="number" or b~=b or (i>1 and b<=g.bins[i-1]) then return nil,"group bins" end
        end
    end
    return true
end
function Q.checkGroup(g,fields)
    if type(g)=="table" and #g>0 then
        if #g>Q.MAX_GROUP_PARTS then return nil,"group parts" end
        for k in pairs(g) do if type(k)~="number" then return nil,"group" end end
        for _,part in ipairs(g) do
            if type(part)=="table" and #part>0 then return nil,"group" end
            local ok,why=checkGroupPart(part,fields)
            if not ok then return nil,why end
        end
        return true
    end
    return checkGroupPart(g,fields)
end
function Q.isMoment(g) return MOMENTS[g]==true or g=="minute" end
function Q.isTimeGroup(g) return type(g)=="string" and TIME_GROUPS[g]==true end

-- E03: a time set. span={of={SET,...},mode="union"|"intersect",minus={SET,...}}, SET={source=<span source>,where=?}
Q.MAX_SPAN_SETS=4
local function checkWhereList(list,fields)
    if list==nil then return true end
    if type(list)~="table" or #list>16 then return nil,"where" end
    for k in pairs(list) do if not isInt(k) or k<1 or k>#list then return nil,"where" end end
    for _,c in ipairs(list) do
        if type(c)~="table" then return nil,"where condition" end
        if not fields[c[1]] or not OPS[c[2]] then return nil,"where "..tostring(c[1]) end
        if c[2]=="in" then
            if type(c[3])~="table" or #c[3]>64 then return nil,"where in" end
            for _,v in ipairs(c[3]) do if type(v)=="table" or not scalar(v) then return nil,"where value" end end
        elseif not scalar(c[3]) then return nil,"where value" end
    end
    return true
end
local function checkSpanSet(set)
    if type(set)~="table" then return nil,"span set" end
    -- R4-227: {"run":NAME} = the running parts of a stopwatch's current or last run
    if set.run~=nil then
        for k in pairs(set) do if k~="run" then return nil,"span set run" end end
        return ns.WorkspaceControls and ns.WorkspaceControls.validName(set.run) and true or nil,"span set run"
    end
    -- R4-230a: one stretch from a moment to a moment, what a time slider stands for
    if set.at~=nil then
        for k in pairs(set) do if k~="at" then return nil,"span set at" end end
        local a=set.at
        return type(a)=="table" and #a==2 and isInt(a[1]) and isInt(a[2]) and a[1]<=a[2] or nil,"span set at"
    end
    for k in pairs(set) do if k~="source" and k~="where" then return nil,"span set key "..tostring(k) end end
    if set.source~="activity" and not Q.isIntervalSource(set.source) then return nil,"span source" end
    if set.source=="activity" and set.where~=nil then return nil,"span where" end
    return checkWhereList(set.where,Q.sourceFields(set.source))
end
local function checkSpanList(list,need)
    if list==nil then return not need,"span of" end
    if type(list)~="table" or #list<1 or #list>Q.MAX_SPAN_SETS then return nil,"span list" end
    for k in pairs(list) do if not isInt(k) or k<1 or k>#list then return nil,"span list" end end
    for _,set in ipairs(list) do
        local ok,why=checkSpanSet(set)
        if not ok then return nil,why end
    end
    return true
end
function Q.checkSpan(span)
    if span==nil then return true end
    if type(span)~="table" then return nil,"span" end
    for k in pairs(span) do if k~="of" and k~="mode" and k~="minus" then return nil,"span key "..tostring(k) end end
    if span.mode~=nil and span.mode~="union" and span.mode~="intersect" then return nil,"span mode" end
    local ok,why=checkSpanList(span.of,true)
    if not ok then return nil,why end
    if span.minus~=nil then
        ok,why=checkSpanList(span.minus,true)
        if not ok then return nil,why end
    end
    return true
end
Q.MAX_LIST=300
local SHOWN={open=true,done=true,all=true}
-- A fixed list belongs to one plain field: a time group or value class has no keys known beforehand.
local function checkList(list,group)
    if type(group)~="string" or TIME_GROUPS[group] then return nil,"list group" end
    if type(list)~="table" or type(list.rows)~="table" then return nil,"list rows" end
    for k in pairs(list) do if k~="rows" and k~="show" and k~="part" then return nil,"list key "..tostring(k) end end
    if list.show~=nil and not SHOWN[list.show] then return nil,"list show" end
    local function text(v,max) return type(v)=="string" and v~="" and #v<=max and not v:find("[\1-\31|]") end
    if list.part~=nil and not text(list.part,64) and not (ns.WorkspaceControls and ns.WorkspaceControls.isVar(list.part)) then return nil,"list part" end
    local n,seen=#list.rows,{}
    if n<1 or n>Q.MAX_LIST then return nil,"list rows" end
    for k in pairs(list.rows) do if not isInt(k) or k<1 or k>n then return nil,"list rows" end end
    for i,row in ipairs(list.rows) do
        if type(row)~="table" then return nil,"list row "..i end
        for k in pairs(row) do if k~=1 and k~=2 and k~=3 then return nil,"list row "..i end end
        local key=row[1]
        if not (isInt(key) or text(key,96)) or seen[tostring(key)] then return nil,"list row "..i end
        seen[tostring(key)]=true
        if row[2]~=nil and not text(row[2],96) or row[3]~=nil and not (row[2]~=nil and text(row[3],64)) then return nil,"list row "..i end
    end
    return true
end
function Q.checkQuery(q)
    if type(q)~="table" then return nil,"query" end
    for k in pairs(q) do if not QUERY_KEYS[k] then return nil,"query key "..tostring(k) end end
    local fields,why=Q.fields(q)
    if not fields then return nil,why end
    local src=P.sources[q.source]
    if q.valuation~=nil and q.source~="loot" then return nil,"valuation source" end
    local okv,errv=Q.checkValuation(q.valuation)
    if not okv then return nil,errv end
    local ok,err=checkRange(q.range)
    if not ok then return nil,err end
    local okSpan,errSpan=Q.checkSpan(q.span)
    if not okSpan then return nil,errSpan end
    if q.source=="span_time" and q.span==nil then return nil,"span of" end
    if q.where~=nil then
        if type(q.where)~="table" or #q.where>16 then return nil,"where" end
        for _,c in ipairs(q.where) do
            if type(c)~="table" then return nil,"where condition" end
            if not fields[c[1]] or not OPS[c[2]] then return nil,"where "..tostring(c[1]) end
            if c[2]=="in" then
                if type(c[3])~="table" or #c[3]>64 then return nil,"where in" end
                for _,v in ipairs(c[3]) do if type(v)=="table" or not scalar(v) then return nil,"where value" end end
            elseif not scalar(c[3]) then return nil,"where value" end
            local index=Q.linkField(c[1])
            Q.nameSource(c,index and q.joins and q.joins[index] and q.joins[index].source or q.source)
        end
    end
    if q.group~=nil then
        local ok,why=Q.checkGroup(q.group,fields)
        if not ok then return nil,why end
    end
    if q.missingGroup~=nil and (not q.group or type(q.missingGroup)~="string" or #q.missingGroup>64
        or q.missingGroup:match("^%s*$") or q.missingGroup:find("[\1-\31|]")) then return nil,"missing group label" end
    if q.list~=nil then
        local ok,why=checkList(q.list,q.group)
        if not ok then return nil,why end
    end
    local m=measureOf(q)
    if type(m)~="table" or not AGG[m.agg] then return nil,"measure" end
    for k in pairs(m) do if not MEASURE_KEYS[k] then return nil,"measure key "..tostring(k) end end
    if m.agg=="percentile" then
        if not (isInt(m.p) and m.p>=1 and m.p<=99) then return nil,"measure p" end
    elseif m.p~=nil then return nil,"measure p" end
    local unit=src.unit
    -- seconds have no fields: nothing, one time group, or several of them
    local function timed(g)
        if type(g)~="table" then return g==nil or TIME_GROUPS[g]==true end
        for _,part in ipairs(g) do if not TIME_GROUPS[part] then return false end end
        return #g>0
    end
    if q.source=="span_time" then
        if m.agg~="sum" or m.field~=nil or m.derive~=nil or m.of~=nil or not timed(q.group) then return nil,"span time" end
        return "seconds"
    end
    if q.source=="combat_time" then
        if m.agg~="sum" or m.field~=nil or q.group~=nil or q.limit~=nil or q.sort~=nil then return nil,"combat time" end
        return "seconds"
    end
    if q.source=="activity" then
        -- R4-312: when a character was played last (or first): the end or beginning of the play time
        if m.field=="t" and (m.agg=="max" or m.agg=="min" or m.agg=="latest") and (q.group==nil or q.group=="actor") and m.derive==nil and m.of==nil then
            if m.clock~=nil and m.clock~="since" then return nil,"measure clock" end
            return m.clock and "seconds" or "number"
        end
        if m.agg~="sum" or q.group~="actor" and not timed(q.group) then return nil,"activity" end
        return "seconds"
    end
    local function numeric(field)
        local f=fields[field]
        if not f or (f[1]~="int" and f[1]~="number") then return nil end
        return f[2] or "number"
    end
    if m.derive~=nil or m.of~=nil then
        if m.derive~=nil and m.of~=nil then return nil,"measure derive" end
        if m.agg=="distinct" then return nil,"measure" end
    end
    if m.clock~=nil then
        if not CLOCK[m.clock] or m.derive~=nil or m.of~=nil or m.agg=="distinct" then return nil,"measure clock" end
        local known=numeric(m.field)
        if not known or (known~="seconds" and known~="datetime" and known~="time" and (known~="number" or m.clock=="left")) then return nil,"measure clock field" end
    end
    if m.derive~=nil then
        -- E08: change to the previous record (within the same group)
        if not DERIVE[m.derive] then return nil,"measure derive" end
        if m.derive=="gap" then
            if m.field~=nil then return nil,"measure field" end
            unit="seconds"
        else
            unit=numeric(m.field)
            if not unit then return nil,"measure field" end
        end
        if m.agg=="count" then unit="count" end
    elseif m.of~=nil then
        -- E11: the outer measure runs over the values of the inner groups
        local o=m.of
        if type(o)~="table" or not INNER_AGG[o.agg] or o.group==nil then return nil,"measure of" end
        for k in pairs(o) do if k~="agg" and k~="field" and k~="group" then return nil,"measure of key "..tostring(k) end end
        local ok,why=Q.checkGroup(o.group,fields)
        if not ok then return nil,why end
        if o.agg=="count" or o.agg=="distinct" then
            if o.agg=="distinct" and not fields[o.field] then return nil,"measure field" end
            unit="count"
        else
            unit=numeric(o.field)
            if not unit then return nil,"measure field" end
        end
        if m.field~=nil then return nil,"measure field" end
        if m.agg=="count" then unit="count" end
    elseif m.agg=="count" or m.agg=="distinct" then
        if m.agg=="distinct" and not fields[m.field] then return nil,"measure field" end
        unit="count"
    else
        unit=numeric(m.field)
        -- R4-220 (owner 20.12.2026: "klasse muss korrekt identifiziert werden können"): the newest class, race or sex is
        -- shown by its name, not as the number or code the client uses
        if m.agg=="latest" and fields[m.field] and not m.clock then unit=ns.WorkspaceProvider.nameUnit(m.field,q.source) or unit end
        -- R4-189: the newest word of a text field (last whisperer, home inn, title) is a value as well
        if not unit and m.agg=="latest" and fields[m.field] and not m.clock then unit="text" end
        if not unit then return nil,"measure field" end
        if m.clock then unit="seconds" end
    end
    if m.agg=="variance" then unit="number" end
    if q.sort~=nil and q.sort~="value" and q.sort~="key" and q.sort~="asc" and q.sort~="newest" then return nil,"sort" end
    if q.limit~=nil and not (isInt(q.limit) and q.limit>=1 and q.limit<=Q.MAX_LIMIT) then return nil,"limit" end
    return unit
end

-- a newest value shown by its name still counts as a number in a formula
local NAMED={class=true,race=true,sex=true}
local BARE_UNITS={count=true,number=true,ratio=true}
local function combine(op,a,b)
    if NAMED[a] or a:sub(1,5)=="name|" then a="number" end
    if NAMED[b] or b:sub(1,5)=="name|" then b="number" end
    if op=="add" or op=="add_available" or op=="sub" or op=="min" or op=="max" then
        -- a count, a plain number and a share have no unit of their own
        if a~=b and BARE_UNITS[a] and BARE_UNITS[b] then return "number" end
        if a~=b then return nil,"unit "..a.." vs "..b end
        return a
    elseif op=="mul" then
        if a=="number" then return b elseif b=="number" then return a end
        return a.."*"..b
    else
        if a==b then return "ratio" end
        if b=="number" then return a end
        return a.."/"..b
    end
end

-- R4-268: a bare number (a constant or a control without a unit) means the unit of what it is added to or compared with:
-- 900*10000 less the gold in the purse is copper.
local function bare(n)
    if n.const~=nil or n.var~=nil then return n.unit==nil end
    if type(n.args)~="table" or not (BINARY[n.op] or UNARY[n.op]) then return false end
    for _,arg in ipairs(n.args) do if type(arg)~="table" or not bare(arg) then return false end end
    return true
end
-- Static check of a formula tree. defs: optional table name -> formula (for refs).
-- Returns unit or nil, err.
function Q.check(node,defs)
    local count=0
    local visiting={}
    local function walk(n,depth)
        count=count+1
        if count>Q.MAX_NODES then return nil,"too many nodes" end
        if depth>Q.MAX_DEPTH then return nil,"too deep" end
        if type(n)~="table" then return nil,"node" end
        if n.const~=nil then
            if type(n.const)~="number" or n.const~=n.const or math.abs(n.const)>1e15 then return nil,"const" end
            return n.unit or "number"
        elseif n.now~=nil then
            -- R4-189: the current moment in seconds since 1970, like the field t
            if n.now~=true then return nil,"now" end
            for k in pairs(n) do if k~="now" and k~="unit" then return nil,"now key "..tostring(k) end end
            return n.unit or "number"
        elseif n.var~=nil then
            for k in pairs(n) do if k~="var" and k~="unit" then return nil,"var key "..tostring(k) end end
            if not (ns.WorkspaceControls and ns.WorkspaceControls.validName(n.var)) then return nil,"var" end
            return n.unit or "number"
        elseif n.switch~=nil then
            if not (ns.WorkspaceControls and ns.WorkspaceControls.validName(n.switch)) or type(n.cases)~="table" then return nil,"switch" end
            local unit,why=walk(n.default,depth+1)
            if not unit then return nil,"switch default "..tostring(why) end
            local cases=0
            for k,case in pairs(n.cases) do
                cases=cases+1
                local u,e=walk(case,depth+1)
                if not u then return nil,"case "..tostring(k).." "..tostring(e) end
                -- R4-317: a count and a plain number are the same kind of figure
                local plain={count=true,number=true}
                if u~=unit and not (plain[u] and plain[unit]) then return nil,"case "..tostring(k).." unit" end
            end
            if cases<1 or cases>ns.WorkspaceControls.MAX_CASES then return nil,"switch cases" end
            return unit
        elseif n.query~=nil then
            return Q.checkQuery(n.query)
        elseif n.ref~=nil then
            local target=type(defs)=="table" and type(n.ref)=="string" and defs[n.ref]
            if not target then return nil,"ref "..tostring(n.ref) end
            if visiting[n.ref] then return nil,"cycle "..n.ref end
            visiting[n.ref]=true
            local u,err=walk(target,depth+1)
            visiting[n.ref]=nil
            return u,err
        elseif BINARY[n.op] then
            if type(n.args)~="table" or #n.args~=2 then return nil,"args" end
            local a,e1=walk(n.args[1],depth+1); if not a then return nil,e1 end
            local b,e2=walk(n.args[2],depth+1); if not b then return nil,e2 end
            if a=="text" or b=="text" then return nil,"text in a calculation" end
            if n.op~="mul" and n.op~="div" and a~=b then
                if bare(n.args[1]) then a=b elseif bare(n.args[2]) then b=a end
            end
            return combine(n.op,a,b)
        elseif UNARY[n.op] or RATE[n.op] then
            local custom=n.op=="rate"
            if type(n.args)~="table" or #n.args~=(custom and 2 or 1) then return nil,"args" end
            local a,e=walk(n.args[1],depth+1); if not a then return nil,e end
            if a=="text" then return nil,"text in a calculation" end
            if RATE[n.op] then
                if n.time~=nil and n.time~="active" and not (n.time=="elapsed" and not n.span and not n.run) then return nil,"time" end
                if custom then
                    local base,why=walk(n.args[2],depth+1)
                    if base~="number" and base~="seconds" then return nil,why or "rate base unit" end
                    local amount=n.args[2].const
                    if amount~=nil and amount<=0 then return nil,"rate base positive" end
                end
                -- R4-35: its own period, e.g. the pace of the last 10 minutes next to the whole run
                if n.range~=nil and not checkRange(n.range) then return nil,"range" end
                -- R4-227: per hour of the running time of a stopwatch run, or of a span set
                if n.run~=nil and not (ns.WorkspaceControls and ns.WorkspaceControls.validName(n.run)) then return nil,"run" end
                if n.span~=nil and (n.run~=nil or not Q.checkSpan(n.span)) then return nil,"span" end
                if custom then
                    if type(a)~="string" or a:find("|",1,true) then return nil,"rate numerator unit" end
                    local base=n.args[2]
                    return "rate|"..a.."|"..(base.const and tostring(base.const) or Q.serialize({base,defs or {}}))
                end
                return a..(n.op=="per_minute" and "/min" or "/h")
            end
            return a
        end
        return nil,"op "..tostring(n.op)
    end
    return walk(node,0)
end

-- Ranges -----------------------------------------------------------------------------------------
local function now() return (time and time()) or os.time() end
-- E29: calendar periods start at local midnight (week on Monday); "last week" and "last month" are the
-- whole previous period. shift=N moves the window back by N of its own lengths (calendar periods by
-- N whole periods), so "this week" and "the week before" can stand side by side.
local function midnight(t)
    local d=(date or os.date)("*t",t)
    return t-(d.hour*3600+d.min*60+d.sec),d
end
local function monthStart(t,back)
    local d=(date or os.date)("*t",t)
    local y,m=d.year,d.month-(back or 0)
    while m<1 do m=m+12; y=y-1 end
    -- a calendar table needs the real conversion (the client offers os.time as well)
    local ok,t=pcall((os and os.time) or time,{year=y,month=m,day=1,hour=0,min=0,sec=0})
    return ok and type(t)=="number" and t or 0
end
-- R4-234: the game's own day and week begin at the reset, not at midnight. Rounded to the minute, so the answer of
-- the client, which counts down in seconds, always names the same moment. Without the answer: the calendar.
local function resetStart(week,t)
    local D=rawget(_G,"C_DateAndTime")
    local ask=type(D)=="table" and D[week and "GetSecondsUntilWeeklyReset" or "GetSecondsUntilDailyReset"]
    local ok,left=false,nil
    if type(ask)=="function" then ok,left=pcall(ask) end
    local secret=rawget(_G,"issecretvalue")
    if ok and type(secret)=="function" and secret(left) then left=nil end
    local length=week and 7*86400 or 86400
    if ok and type(left)=="number" and left>=0 and left<=length then
        return math.floor((t+left)/60+0.5)*60-length,length
    end
    local m,d=midnight(t)
    return week and m-((d.wday+5)%7)*86400 or m,length
end
local function window(r,t)
    if r.last=="reset" or r.last=="weekreset" then
        local start,length=resetStart(r.last=="weekreset",t)
        local back=r.shift or 0
        if back==0 then return math.min(start,t),t end
        return start-back*length,start-(back-1)*length-1
    end
    if r.last=="session" then return P.sessionStart() or t,t end
    if DAY_AT[r.last] then
        -- noon, so that a day of 23 or 25 hours in between moves nothing
        local m,d=midnight(t)
        local from=midnight(m+43200+(DAY_AT[r.last]-(d.wday+5)%7-7*(r.shift or 0))*86400)
        local to=midnight(from+129600)-1
        return from,from<=t and math.min(to,t) or to
    end
    if r.last=="today" or r.last=="yesterday" then
        local m=midnight(t)
        local back=(r.last=="yesterday" and 1 or 0)+(r.shift or 0)
        if back==0 then return m,t end
        return m-back*86400,m-(back-1)*86400-1
    end
    if r.last=="week" or r.last=="lastweek" then
        local m,d=midnight(t)
        local start=m-((d.wday+5)%7)*86400
        local back=(r.last=="lastweek" and 1 or 0)+(r.shift or 0)
        if back==0 then return start,t end
        return start-back*7*86400,start-(back-1)*7*86400-1
    end
    if r.last=="month" or r.last=="lastmonth" then
        local back=(r.last=="lastmonth" and 1 or 0)+(r.shift or 0)
        if back==0 then return monthStart(t),t end
        return monthStart(t,back),monthStart(t,back-1)-1
    end
    local from,to
    if r.run then return 1,0 end
    if r.seconds then from,to=t-r.seconds,t
    elseif r.minutes then from,to=t-r.minutes*60,t
    elseif r.hours then from,to=t-r.hours*3600,t
    elseif r.days then from,to=t-r.days*86400,t
    elseif r.from or r.to then from,to=r.from or 0,r.to or t
    else return 0,t end
    if r.shift and r.shift>0 then
        local len=to-from
        from,to=from-len*r.shift,to-len*r.shift
    end
    return from,to
end
function Q.resolveRange(r,parent)
    r=r or parent or {last="all"}
    return window(r,now())
end

-- Execution -------------------------------------------------------------------------------------
local function test(v,op,ref)
    if op=="eq" then return v==ref elseif op=="ne" then return v~=ref end
    if op=="in" then for _,x in ipairs(ref) do if v==x then return true end end return false end
    if v==nil then return false end
    if op=="contains" then
        return type(v)=="string" and type(ref)=="string" and v:lower():find(ref:lower(),1,true)~=nil
    end
    if type(v)~=type(ref) or (type(v)~="number" and type(v)~="string") then return false end
    if op=="lt" then return v<ref elseif op=="le" then return v<=ref elseif op=="gt" then return v>ref end
    return v>=ref
end

-- R4-217: a number that stands for something also answers to its shown name in either language
-- (map "Orgrimmar", item "Lorenhallreal"), so nobody has to know the number. The source of a
-- condition is remembered beside it: the names of a choice depend on it.
local NAME_OPS={eq=true,ne=true,contains=true}
local conditionSource=setmetatable({},{__mode="k"})
local shown,shownAt={},-1
local function hasText(ref)
    if type(ref)~="table" then return type(ref)=="string" and ref~="" end
    for _,x in ipairs(ref) do if type(x)=="string" and x~="" then return true end end
end
local function byName(v,c)
    local op,ref,source=c[2],c[3],conditionSource[c]
    local at=now()
    -- names of items, spells and creatures arrive from the client over time
    if at-shownAt>=5 or at<shownAt then shown,shownAt={},at end
    local slot=(source or "").."|"..tostring(c[1])
    local names=shown[slot]
    if not names then names={}; shown[slot]=names end
    local both=names[v]
    if not both then
        both={}
        for i,lang in ipairs({"de","en"}) do both[i]=tostring(P.keyLabel(c[1],v,lang,source) or ""):lower() end
        names[v]=both
    end
    local function same(x)
        if type(x)~="string" then return x==v end
        x=x:lower()
        if op=="contains" then return both[1]:find(x,1,true)~=nil or both[2]:find(x,1,true)~=nil end
        return both[1]==x or both[2]==x or tonumber(x)==v
    end
    if op=="in" then for _,x in ipairs(ref) do if same(x) then return true end end return false end
    if op=="ne" then return not same(ref) end
    return same(ref)
end

-- Resolve the tracked quest once per query so a switch invalidates cached results even
-- without a journal event. A cross-character workspace still uses only the current character.
local function trackedField(field)
    local _,key=Q.linkField(field)
    return (key or field)=="trackedQuest"
end

local function hasTrackedCondition(conditions)
    for _,c in ipairs(conditions or {}) do if trackedField(c[1]) then return true end end
end

local function trackedContext(q,more)
    if trackedField(q.group) or trackedField(measureOf(q).field)
        or hasTrackedCondition(q.where) or hasTrackedCondition(more) then
        return P.trackedQuest()
    end
end

local function valueOf(rec,field,quest,questActor,related)
    if related then
        local index,key=Q.linkField(field)
        if index then
            if key=="offset" then return related.offset and related.offset[index] end
            rec,field=related[index],key
            if key=="matched" then return rec~=nil end
        end
    end
    if not rec then return end
    if field~="trackedQuest" then return rec[field] end
    if quest then return rec.actor==questActor and rec.lootQuest==quest end
end

local WEEKDAY={"So","Mo","Di","Mi","Do","Fr","Sa"}
local groupKey
-- E07 value class: the label "from–to" and a number that sorts the classes
local function classOf(v,g)
    if type(v)~="number" then return nil end
    if g.step then
        local low=math.floor(v/g.step)*g.step
        return string.format("%s–%s",tostring(low),tostring(low+g.step)),low
    end
    local b=g.bins
    if v<b[1] then return "< "..tostring(b[1]),-math.huge end
    for i=2,#b do if v<b[i] then return string.format("%s–%s",tostring(b[i-1]),tostring(b[i])),b[i-1] end end
    return "≥ "..tostring(b[#b]),b[#b]
end
local function partKey(rec,g,quest,questActor,related)
    if type(g)=="table" then
        return classOf(valueOf(rec,g.field,quest,questActor,related),g)
    end
    -- days of the week in their order, Monday first
    if g=="weekday" then return groupKey(rec,g),(tonumber((date or os.date)("%w",rec.t))+6)%7 end
    return groupKey(rec,g,quest,questActor,related)
end
-- Returns the key and, for value classes, a number to sort by.
local function keyOf(rec,group,quest,questActor,related)
    if type(group)=="table" and #group>0 then
        local parts,ord={},nil
        for i,g in ipairs(group) do
            local k,o=partKey(rec,g,quest,questActor,related)
            if k==nil then return nil end
            parts[i]=tostring(k)
            if i==1 then ord=o end
        end
        return table.concat(parts," · "),ord
    end
    return partKey(rec,group,quest,questActor,related)
end
Q.keyOf=keyOf
function groupKey(rec,group,quest,questActor,related)
    if group=="day" then return (date or os.date)("%Y-%m-%d",rec.t) end
    -- R4-276: a week is named by its Monday, a month by year and month
    if group=="week" then
        local d=(date or os.date)("*t",rec.t)
        -- counted from noon, so the change to summer time never moves it to another day
        return (date or os.date)("%Y-%m-%d",rec.t+(12-d.hour)*3600-((d.wday+5)%7)*86400)
    end
    if group=="month" then return (date or os.date)("%Y-%m",rec.t) end
    if group=="hour" then return (date or os.date)("%Y-%m-%d %H",rec.t) end
    if group=="minute" then return (date or os.date)("%Y-%m-%d %H:%M",rec.t) end
    -- R4-288: the hour of the day, whatever day it was
    if group=="dayhour" then return (date or os.date)("%H",rec.t) end
    if group=="weekday" then return WEEKDAY[tonumber((date or os.date)("%w",rec.t))+1] end
    if group=="session" then
        local key
        for _,s in ipairs(P.state.sessions) do if s.start<=rec.t then key=s.seq else break end end
        return key
    end
    return valueOf(rec,group,quest,questActor,related)
end

local function aggregate(acc,m,rec,quest,questActor,related)
    -- E08/E11: keep what the later step needs
    if m.derive then
        local v=m.derive=="gap" and 0 or valueOf(rec,m.field,quest,questActor,related)
        if type(v)=="number" then
            acc.n=acc.n+1
            acc.series=acc.series or {}
            acc.series[#acc.series+1]={t=tonumber(rec.t) or 0,v=v,i=#acc.series+1}
        end
        return
    end
    if m.of then
        local k=keyOf(rec,m.of.group,quest,questActor,related)
        if k==nil then return end
        acc.n=acc.n+1
        acc.inner=acc.inner or {}
        local a=acc.inner[k]
        if not a then a={n=0,sum=0,set={}}; acc.inner[k]=a end
        aggregate(a,m.of,rec,quest,questActor,related)
        return
    end
    if m.agg=="count" and not m.clock then acc.n=acc.n+1; return end
    if m.agg=="distinct" then
        local v=valueOf(rec,m.field,quest,questActor,related)
        if v~=nil and not acc.set[v] then acc.set[v]=true; acc.n=acc.n+1 end
        return
    end
    local v=valueOf(rec,m.field,quest,questActor,related)
    if m.agg=="latest" and (type(v)=="string" or type(v)=="boolean") then
        acc.n=acc.n+1
        local t=tonumber(rec.t) or 0
        if acc.latestT==nil or t>=acc.latestT then acc.latestT,acc.latest=t,v end
        return
    end
    if type(v)~="number" then return end
    -- the sums keep the point in time; only the result handed out is counted from now (clocked)
    if m.clock and m.clock~="since" then
        if m.clock=="left" then v=v+(tonumber(rec.t) or 0) end
        -- "latest" first finds the newest record and then asks whether that one still runs
        if m.agg~="latest" then
            if v<=acc.now then return end
            acc.ends=acc.ends and math.min(acc.ends,v) or v
        end
    end
    acc.n=acc.n+1
    acc.sum=acc.sum+v
    acc.min=acc.min and math.min(acc.min,v) or v
    acc.max=acc.max and math.max(acc.max,v) or v
    local t=tonumber(rec.t) or 0
    if acc.latestT==nil or t>=acc.latestT then acc.latestT,acc.latest=t,v end
    if LIST_AGG[m.agg] then acc.values=acc.values or {}; acc.values[#acc.values+1]=v end
end

-- E09: measures over a list of numbers. Percentiles interpolate linearly between ranks (median = 50);
-- standard deviation and variance are those of the sample (n-1), 0 for a single value.
local function percentile(sorted,p)
    local n=#sorted
    if n==0 then return nil end
    local pos=(n-1)*p/100+1
    local lo=math.floor(pos)
    local hi=math.min(lo+1,n)
    return sorted[lo]+(sorted[hi]-sorted[lo])*(pos-lo)
end
local function overList(list,m)
    local n=#list
    if m.agg=="count" then return n end
    if n==0 then return nil end
    if m.agg=="distinct" then
        local seen,c={},0
        for _,v in ipairs(list) do if not seen[v] then seen[v]=true; c=c+1 end end
        return c
    end
    if m.agg=="latest" then return list[n] end
    local sum,lo,hi=0,list[1],list[1]
    for _,v in ipairs(list) do sum=sum+v; if v<lo then lo=v end; if v>hi then hi=v end end
    if m.agg=="sum" then return sum elseif m.agg=="avg" then return sum/n
    elseif m.agg=="min" then return lo elseif m.agg=="max" then return hi elseif m.agg=="spread" then return hi-lo end
    if m.agg=="stddev" or m.agg=="variance" then
        if n<2 then return 0 end
        local mean,sq=sum/n,0
        for _,v in ipairs(list) do sq=sq+(v-mean)^2 end
        local var=sq/(n-1)
        return m.agg=="variance" and var or math.sqrt(var)
    end
    local sorted={}
    for i,v in ipairs(list) do sorted[i]=v end
    table.sort(sorted)
    return percentile(sorted,m.agg=="median" and 50 or m.p)
end
Q.overList=overList

local function final(acc,m)
    if m.clock and m.clock~="since" and m.agg=="latest" and acc.n>0 then
        if acc.latest<=acc.now then return nil end
        acc.ends=acc.latest
    end
    if m.derive then
        local series=acc.series or {}
        table.sort(series,function(a,b) if a.t~=b.t then return a.t<b.t end return a.i<b.i end)
        local list={}
        for i=2,#series do
            list[#list+1]=m.derive=="gap" and series[i].t-series[i-1].t or series[i].v-series[i-1].v
        end
        return overList(list,m)
    end
    if m.of then
        local keys={}
        for k in pairs(acc.inner or {}) do keys[#keys+1]=k end
        table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
        local list={}
        for _,k in ipairs(keys) do
            local v=final(acc.inner[k],m.of)
            if type(v)=="number" then list[#list+1]=v end
        end
        return overList(list,m)
    end
    if m.agg=="count" or m.agg=="distinct" then return acc.n end
    if acc.n==0 then return nil end
    if m.agg=="sum" then return acc.sum elseif m.agg=="avg" then return acc.sum/acc.n end
    if LIST_AGG[m.agg] then return overList(acc.values or {},m) end
    return acc[m.agg]
end

local cache,order={},{}
local chartCache,chartOrder,chartQueue={},{},{}
local function serialize(v,out)
    local t=type(v)
    if t=="table" then
        local keys={}
        for k in pairs(v) do keys[#keys+1]=k end
        table.sort(keys,function(a,b) return tostring(a)<tostring(b) end)
        out[#out+1]="{"
        for _,k in ipairs(keys) do out[#out+1]=tostring(k).."="; serialize(v[k],out); out[#out+1]="," end
        out[#out+1]="}"
    else out[#out+1]=t:sub(1,1)..tostring(v) end
    return out
end
Q.serialize=function(v) return table.concat(serialize(v,{})) end

local function remember(key,value)
    if not cache[key] then
        order[#order+1]=key
        if #order>Q.CACHE then cache[table.remove(order,1)]=nil end
    end
    cache[key]=value
    return value
end
function Q.forget()
    cache,order={},{}
    chartCache,chartOrder,chartQueue={},{},{}
end

-- M5: extra filters of the workspace (global filter bar, linked selection) and of one card. Only
-- conditions on fields the source has apply; the rest are ignored for that source.
local function extraWhere(src,scope)
    local list=type(scope)=="table" and scope.where
    if type(list)~="table" then return nil end
    local out={}
    for _,c in ipairs(list) do
        if type(c)=="table" and src.fields[c[1]] and OPS[c[2]] and (scalar(c[3]) or (c[2]=="in" and type(c[3])=="table")) then
            out[#out+1]=c
        end
        if #out>=18 then break end -- 8 workspace + 8 card + selection + named binding
    end
    return #out>0 and out or nil
end
Q.extraWhere=extraWhere
-- {"var":"me"}: the own character the row belongs to, with or without its realm; so it also holds for all characters
Q.ME="\1me"
local function isMe(rec,v,op)
    local s=P.state
    local own=s and s.own[P.character(rec and rec.actor or s.actor)]
    if type(v)=="number" and s then return (P.character(v)==P.character(s.actor))~=(op=="ne") end
    if type(own)~="string" or type(v)~="string" then return op=="ne" end
    own,v=own:lower(),v:lower()
    local same=v==own or v:match("^[^%-]+")==own:match("^[^%-]+") and (not v:find("-",1,true) or not own:find("-",1,true))
    if op=="contains" then same=same or v:find(own,1,true)~=nil end
    if op=="ne" then return not same end
    return same
end
function Q.nameSource(c,source) conditionSource[c]=source; return c end
local function passes(rec,list,quest,questActor,related)
    if not list then return true end
    for _,c in ipairs(list) do
        local want=c[3]
        -- R4-192: a stored filter may hold a later number of the same character
        if c[1]=="actor" and type(want)=="number" then want=P.character(want) end
        local v=valueOf(rec,c[1],quest,questActor,related)
        if want==Q.ME or type(want)=="table" and want.var=="me" then
            if not (NAME_OPS[c[2]] and isMe(rec,v,c[2])) then return false end
        elseif type(v)=="number" and (NAME_OPS[c[2]] or c[2]=="in") and hasText(want) then
            if not byName(v,c) then return false end
        elseif not test(v,c[2],want) then return false end
    end
    return true
end

-- R4-310: a character chosen in the query itself goes before the character of the component or workspace
-- (both together could only ever give nothing).
-- queries whose menu of characters stands on "all" (set when the menu's value is put in)
Q.everyone=setmetatable({},{__mode="k"})
function Q.groupsBy(group,field)
    if group==field then return true end
    for _,g in ipairs(type(group)=="table" and group or {}) do if g==field then return true end end
    return false
end
local function scopeActor(q,scope)
    local actor=type(scope)=="table" and scope.actor or nil
    if actor==nil then return nil end
    -- R4-315: "all" chosen in a menu of characters, and a list by character on a workspace that nobody
    -- limited on purpose, mean every character
    if type(q)=="table" then
        if Q.everyone[q] then return nil end
        local of=type(q.measure)=="table" and q.measure.of
        if scope.loose and (Q.groupsBy(q.group,"actor") or type(of)=="table" and Q.groupsBy(of.group,"actor")) then return nil end
    end
    for _,c in ipairs(type(q)=="table" and type(q.where)=="table" and q.where or {}) do
        if type(c)=="table" and c[1]=="actor" and c[2]=="eq" and c[3]~=nil and type(c[3])~="table" then return nil end
        -- R4-312: "all but this one" inside this one could only ever be empty: the others are meant
        if type(c)=="table" and c[1]=="actor" and c[2]=="ne" then
            local not_=c[3]
            if not_==Q.ME or type(not_)=="table" and not_.var=="me" then not_=P.state and P.state.actor end
            if type(not_)=="number" and P.character(not_)==P.character(actor) then return nil end
        end
    end
    return actor
end
-- R4-310: play time and other lengths have no rows; a filter on the character picks whose spans count.
local function spanActors(q,actor)
    if not q.where then return actor end
    local set={}
    for _,list in ipairs({P.state.spans or {},P.records("combat_intervals") or {}}) do
        for _,sp in ipairs(list) do
            local id=sp.actor
            if id~=nil and set[id]==nil then set[id]=(actor==nil or id==actor) and passes({actor=id},q.where) or false end
        end
    end
    return set
end
local function counts(actor,id) return actor==nil or id==actor or type(actor)=="table" and actor[id]==true end

function Q.matcher(q) return function(row) return passes(row,q.where) end end
function Q.matchesScope(source,scope)
    local list=extraWhere(P.sources[source],scope)
    return function(row) return passes(row,list) end
end

local RANK={ok=0,partial=1,indexing=2,empty=3,off=3,archived=3,["join-limit"]=4}
local function queryCoverage(q,from,to,actor,near)
    if q.source=="combat_events" then ns.LogEvents.request(q,from,to) end
    for _,link in ipairs(q.joins or {}) do
        if link.source=="combat_events" then ns.LogEvents.request({},from,to) end
    end
    local cov=P.coverage(q.source,from,to,near)
    local log=P.logState(q.source,from,to,actor)
    if log and cov.status~="indexing" then
        cov.log=log
        if not log.covered then cov.status="empty" elseif cov.status=="empty" then cov.status="ok" end
    end
    for _,link in ipairs(q.joins or {}) do
        local other=P.coverage(link.source)
        local status=other.status
        if link.mode=="left" then
            if status=="off" or status=="archived" then status="partial"
            elseif status=="empty" then status="ok" end
        end
        if (RANK[status] or 0)>(RANK[cov.status] or 0) then cov.status=status end
        cov.historyMissing=cov.historyMissing or other.historyMissing
        cov.recordingOff=cov.recordingOff or other.recordingOff
    end
    return cov
end

-- Each key adds one hash level, so tuples keep their types and cannot collide by concatenation.
local function bucket(index,keys,column,rec,related,insert)
    for _,pair in ipairs(keys) do
        local key=valueOf(rec,pair[column],nil,nil,related)
        if not scalar(key) then return end
        local nextIndex=index[key]
        if not nextIndex then
            if not insert then return end
            nextIndex={}
            index[key]=nextIndex
        end
        index=nextIndex
    end
    return index
end

-- Hash each right-hand key once. Traverse matches without allocating a row per combination.
-- Bound both the index and its fan-out so a broad join cannot stall a workspace refresh.
-- E03 time sets: sorted, non-overlapping lists of {a,b}
local function normalize(list)
    table.sort(list,function(x,y) return x[1]<y[1] end)
    local out={}
    for _,iv in ipairs(list) do
        local last=out[#out]
        if iv[2]>=iv[1] then
            if last and iv[1]<=last[2] then
                if iv[2]>last[2] then last[2]=iv[2] end
            else
                out[#out+1]={iv[1],iv[2]}
            end
        end
    end
    return out
end
local function intersect(a,b)
    local out,i,j={},1,1
    while i<=#a and j<=#b do
        local lo,hi=math.max(a[i][1],b[j][1]),math.min(a[i][2],b[j][2])
        if hi>lo then out[#out+1]={lo,hi} end
        if a[i][2]<b[j][2] then i=i+1 else j=j+1 end
    end
    return out
end
local function subtract(a,b)
    local out,j={},1
    for _,iv in ipairs(a) do
        local lo,hi=iv[1],iv[2]
        while j<=#b and b[j][2]<=lo do j=j+1 end
        local k=j
        while k<=#b and b[k][1]<hi do
            if b[k][1]>lo then out[#out+1]={lo,b[k][1]} end
            lo=math.max(lo,b[k][2])
            k=k+1
        end
        if hi>lo then out[#out+1]={lo,hi} end
    end
    return out
end
Q.spanOps={normalize=normalize,intersect=intersect,subtract=subtract}
local function setSpans(set,actor)
    local list={}
    if set.run then return list end
    if set.at then return {{set.at[1],set.at[2]}} end
    if set.source=="activity" then
        for _,sp in ipairs(P.state.spans or {}) do
            if counts(actor,sp.actor) then list[#list+1]={sp.start,sp.stop} end
        end
        return normalize(list)
    end
    for _,r in ipairs(P.records(set.source) or {}) do
        if (r.actor==nil or counts(actor,r.actor)) and passes(r,set.where) then
            if type(r.segs)=="table" then
                for _,seg in ipairs(r.segs) do list[#list+1]={seg[1],seg[2]} end
            elseif type(r.start)=="number" and type(r.t)=="number" then
                list[#list+1]={r.start,r.t}
            end
        end
    end
    return normalize(list)
end
-- The time set of a checked span spec (union or intersection of "of", minus the union of "minus")
function Q.spanSet(span,actor)
    local result
    for _,set in ipairs(span.of) do
        local one=setSpans(set,actor)
        if not result then result=one
        elseif span.mode=="intersect" then result=intersect(result,one)
        else
            for _,iv in ipairs(one) do result[#result+1]=iv end
            result=normalize(result)
        end
    end
    if span.minus then
        local cut={}
        for _,set in ipairs(span.minus) do for _,iv in ipairs(setSpans(set,actor)) do cut[#cut+1]=iv end end
        result=subtract(result,normalize(cut))
    end
    return result
end
local function inSpan(list,t)
    local lo,hi=1,#list
    while lo<=hi do
        local mid=math.floor((lo+hi)/2)
        local iv=list[mid]
        if t<iv[1] then hi=mid-1 elseif t>iv[2] then lo=mid+1 else return true end
    end
    return false
end
Q.inSpan=inSpan
function Q.spanSeconds(list,from,to)
    local total=0
    for _,iv in ipairs(list) do
        local a,b=math.max(iv[1],from or iv[1]),math.min(iv[2],to or iv[2])
        if b>a then total=total+(b-a) end
    end
    return total
end

-- E04-E06: matches of one time link for a base record, with the time offset of each match
local function startOf(r) return type(r.start)=="number" and r.start or r.t end
local function firstAtLeast(list,t,key)
    local lo,hi=1,#list+1
    while lo<hi do
        local mid=math.floor((lo+hi)/2)
        if key(list[mid])<t then lo=mid+1 else hi=mid end
    end
    return lo
end
local function timeMatches(index,base,out,offsets)
    local link,list=index.link,index.sorted
    local kind,within=link.time,link.within
    local n=0
    local unique=link.unique
    local function add(r,offset)
        if index.keyed and not index.keyed(base,r) then return end
        if unique then
            local a,b=base[unique],r[unique]
            if a==nil or b==nil or not (tostring(a)<tostring(b)) then return end
        end
        if base.actor~=nil and r.actor~=nil and base.actor~=r.actor then return end
        n=n+1; out[n]=r; offsets[n]=offset
    end
    if kind=="during" then
        -- spans that contain the event (pauses of own spans excluded)
        local t=base.t
        local i=firstAtLeast(list,t-index.longest,startOf)
        while i<=#list and startOf(list[i])<=t do
            local r=list[i]
            if r.t>=t then
                local inside=true
                if type(r.segs)=="table" then
                    inside=false
                    for _,seg in ipairs(r.segs) do if t>=seg[1] and t<=seg[2] then inside=true end end
                end
                if inside then add(r,t-startOf(r)) end
            end
            i=i+1
        end
    elseif kind=="overlap" then
        local a,b=startOf(base),base.t
        local i=firstAtLeast(list,a-index.longest,startOf)
        while i<=#list and startOf(list[i])<=b do
            local r=list[i]
            local lo,hi=math.max(a,startOf(r)),math.min(b,r.t)
            if hi>=lo and r~=base then add(r,hi-lo) end
            i=i+1
        end
    elseif kind=="before" or kind=="asof" then
        local ref=startOf(base)
        local i=firstAtLeast(list,ref+1e-6,function(r) return r.t end)-1 -- 1e-9 vanished beside a time of today
        while i>=1 do
            local r=list[i]
            local gap=ref-r.t
            if within and gap>within then break end
            local before=n
            if r~=base then add(r,gap) end
            if kind=="asof" and n>before then break end
            i=i-1
        end
    elseif kind=="after" then
        local ref=base.t
        local i=firstAtLeast(list,ref,function(r) return r.t end)
        while i<=#list and list[i].t-ref<=within do
            if list[i]~=base then add(list[i],list[i].t-ref) end
            i=i+1
        end
    end
    return n
end

local function eachMatch(q,actor,from,to,more,quest,questActor,visit,includeValue,scope,checkpoint,records)
    local indexes,related,remaining={},nil,Q.MAX_JOIN_WORK
    local baseWhere,postWhere=q.where,nil
    if q.joins then
        postWhere={}
        related,baseWhere={},{}
        local rightWhere={}
        for i=1,#q.joins do rightWhere[i]={} end
        for _,c in ipairs(q.where or {}) do
            local index,key=Q.linkField(c[1])
            if index then
                if q.joins[index].mode=="left" or key=="matched" or (key=="offset" and q.joins[index].time) then
                    postWhere[#postWhere+1]=c
                else
                    local list=rightWhere[index]
                    list[#list+1]=Q.nameSource({key,c[2],c[3]},q.joins[index].source)
                end
            else
                baseWhere[#baseWhere+1]=c
            end
        end
        related.offset={}
        for i,link in ipairs(q.joins) do
            local byKey,keys={},Q.linkKeysOf(link)
            local records=P.records(link.source)
            remaining=remaining-#records
            if remaining<0 then return false end
            if link.time then
                local sorted,longest={},0
                for n,r in ipairs(records) do
                    if checkpoint then checkpoint(n) end
                    if type(r.t)=="number" and (actor==nil or r.actor==nil or r.actor==actor) and passes(r,rightWhere[i],quest,questActor) then
                        sorted[#sorted+1]=r
                        longest=math.max(longest,r.t-startOf(r))
                    end
                end
                local interval=link.time=="during" or link.time=="overlap"
                table.sort(sorted,function(x,y)
                    if interval then return startOf(x)<startOf(y) end
                    return x.t<y.t
                end)
                local keyed
                if #keys>0 then
                    keyed=function(base,r)
                        for _,pair in ipairs(keys) do
                            local a=valueOf(base,pair[1],nil,nil,related)
                            if not scalar(a) or a~=r[pair[2]] then return false end
                        end
                        return true
                    end
                end
                indexes[i]={link=link,sorted=sorted,longest=longest,keyed=keyed,time=true,buf={},offs={}}
            else
                for n,r in ipairs(records) do
                    if checkpoint then checkpoint(n) end
                    if (actor==nil or r.actor==nil or r.actor==actor) and passes(r,rightWhere[i],quest,questActor) then
                        local rows=bucket(byKey,keys,2,r,nil,true)
                        if rows then rows[#rows+1]=r end
                    end
                end
                indexes[i]={byKey=byKey,keys=keys}
            end
        end
    end
    local function walk(base,i)
        local index=indexes[i]
        if not index then
            if passes(base,postWhere,quest,questActor,related) then visit(base,related) end
            return true
        end
        local matches,offsets,count
        if index.time then
            matches,offsets={},{}
            count=timeMatches(index,base,matches,offsets)
        else
            matches=bucket(index.byKey,index.keys,1,base,related)
            count=matches and #matches or 0
        end
        if count>0 then
            remaining=remaining-count
            if remaining<0 then return false end
            for n=1,count do
                if checkpoint then checkpoint(n) end
                related[i]=matches[n]
                related.offset[i]=offsets and offsets[n] or nil
                if not walk(base,i+1) then return false end
            end
        elseif q.joins[i].mode=="left" then
            remaining=remaining-1
            if remaining<0 then return false end
            related[i]=nil
            related.offset[i]=nil
            return walk(base,i+1)
        end
        return true
    end
    local span=q.span and Q.spanSet(q.span,actor)
    for i,r in ipairs(records or P.records(q.source,from,to)) do
        if checkpoint then checkpoint(i) end
        if r.t>=from and r.t<=to and (actor==nil or r.actor==actor or q.source=="combat_events") and passes(r,more,quest,questActor)
            and (not span or inSpan(span,r.t)) then
            if includeValue and q.source=="loot" then
                local price=scope and scope.price
                local localRule=price and scope.priceRules[price.items[tostring(r.item)] or price.default]
                r.value=Q.valueOf(r,localRule and localRule.rule or q.valuation,localRule~=nil)
            end
            if passes(r,baseWhere,quest,questActor) then
                if related then
                    remaining=remaining-1
                    if remaining<0 or not walk(r,1) then return false end
                else
                    visit(r)
                end
            end
        end
    end
    return true
end

-- A live distance total combines the cached journal value with the still-open movement block.
-- Keep the preview out of the query cache: it changes without a new journal row and vanishes on flush.
-- R4-189: the kept result holds points in time, so it stays right until the first of them has passed. What is
-- handed out is counted from this second.
local function clocked(result,m)
    if not m.clock or m.agg=="count" or LIST_AGG[m.agg] and m.agg~="median" and m.agg~="percentile" then return result end
    local t,sign=now(),m.clock=="since" and -1 or 1
    local function turn(v,n)
        if type(v)~="number" then return v end
        return math.max(0,sign*(v-t*(m.agg=="sum" and n or 1)))
    end
    local out={}
    for k,v in pairs(result) do out[k]=v end
    out.value=turn(result.value,result.n)
    if result.rows then
        out.rows={}
        for i,row in ipairs(result.rows) do
            local new={}
            for k,v in pairs(row) do new[k]=v end
            new.value=turn(row.value,row.n)
            if row.cells then
                new.cells={}
                for j,v in pairs(row.cells) do new.cells[j]=turn(v,row.counts and row.counts[j] or 1) end
            end
            out.rows[i]=new
        end
    end
    return out
end
local function addLiveDistance(result,actor)
    local yards=P.pendingDistance(result.from,result.to,actor)
    if yards==nil then return result end
    local out={}
    for k,v in pairs(result) do out[k]=v end
    out.value=(out.value or 0)+yards
    out.n=(out.n or 0)+1
    if out.coverage.status=="empty" then
        local coverage={}
        for k,v in pairs(out.coverage) do coverage[k]=v end
        coverage.status="ok"
        out.coverage=coverage
    end
    return out
end

-- Runs a checked query. scope: global filters of the workspace ({actor=N} = one character,
-- where={{field,op,value},...} = extra conditions, see extraWhere).
-- Result: {value=?, rows={{key,value,n}}?, unit, coverage, from, to}
function Q.run(q,parentRange,scope,pivot)
    local unit,err=Q.checkQuery(q)
    if not unit then return {error=err} end
    P.ensure()
    local actor=scopeActor(q,scope)
    local from,to=Q.resolveRange(q.range,parentRange)
    if from>to then return {unit=unit,coverage={status="empty"},from=from,to=to,rows=q.group and {} or nil} end
    local m=measureOf(q)
    -- R4-224: the latest value of all rows is looked for among the newest first
    local near,current=nil,false
    if not (q.joins or q.span) then
        for _,w in ipairs(q.where or {}) do if type(w)=="table" and w[1]=="current" and w[2]=="eq" and w[3]==true then current=true end end
        current=current and P.isList(q.source)
        if current then near=P.currentRows(q.source)
        elseif m.agg=="latest" and not (q.group or pivot or m.of or m.derive) then
            near=P.recentFrom(q.source)
            if near and (near<=from or near>to) then near=nil end
        end
    end
    local records=type(near)=="table" and near or nil
    local cov=queryCoverage(q,from,to,actor,near)
    local more=extraWhere(P.sources[q.source],scope)
    local u=q.source=="loot" and userItems()
    local quest,questActor=trackedContext(q,more)
    local I=ns.WorkspaceIntervals
    -- QA-054: a period that ends "now" keeps its result as long as no matching row was added and none has
    -- dropped out at its beginning. Before, every second made a new key and everything was computed again.
    local stamp=P.stamp(q)
    local open=stamp and to==now()
    local minute=open and q.group=="minute"
    local liveDistance=open and q.source=="movement" and m.agg=="sum" and m.field=="yards"
        and not (q.group or q.where or more or m.of or m.derive)
    local key=Q.serialize({q,open and (q.range or parentRange or false) or from,
        open and (minute and math.floor(from/60)..":"..math.floor(to/60) or "open") or to,stamp or P.state.version,cov.status,actor or false,more or false,u and u.version or 0,pivot or false,
        q.source=="loot" and scope and scope.priceKey or false,
        quest or false,questActor or false,I and I.stamp() or 0,q.source=="own_entries" and ns.WorkspaceOwnEntries and ns.WorkspaceOwnEntries.version or 0})
    local hit=cache[key]
    if hit and (not hit.ends or hit.ends>now()) and (not open or from==hit.from or from>hit.from and (not hit.earliest or hit.earliest>=from)) then
        hit.from,hit.to=from,to
        return liveDistance and addLiveDistance(hit,actor) or clocked(hit,m)
    end
    local result={unit=unit,coverage=cov,from=from,to=to}
    if q.source=="combat_time" then
        if cov.status=="ok" or cov.status=="partial" then result.value=P.combatSeconds(from,to,spanActors(q,actor)) end
        return remember(key,result)
    end
    -- E03: length of the time set inside the range, optionally per time group (split at group borders)
    -- R4-288: also per several time groups and with columns by one (weekday and hour of the day)
    local function parted(list)
        local fine=false
        for _,g in ipairs(type(q.group)=="table" and q.group or {q.group}) do fine=fine or g=="minute" end
        local whole=q.group=="session" and not pivot
        local rows,columns,seen={},{},{}
        for _,iv in ipairs(list) do
            local a,b=math.max(iv[1],from),math.min(iv[2],to)
            while b>a do
                local rec={t=a}
                local k,ord=keyOf(rec,q.group)
                k=k or "?"
                local step=fine and 60 or 3600
                local cut=whole and b or math.min(b,(math.floor(a/step)+1)*step)
                local row=rows[k]
                if not row then row={key=k,value=0,ord=ord,parts={}}; rows[k]=row end
                row.value=row.value+(cut-a)
                if pivot then
                    local col,o=keyOf(rec,pivot)
                    if col~=nil then
                        if not seen[col] then seen[col]=true; columns[#columns+1]={col,o} end
                        row.parts[col]=(row.parts[col] or 0)+(cut-a)
                    end
                end
                a=cut
            end
        end
        local out={}
        for _,row in pairs(rows) do out[#out+1]=row end
        table.sort(out,function(x,y)
            if q.sort=="value" and x.value~=y.value then return x.value>y.value end
            if x.ord and y.ord and x.ord~=y.ord then return x.ord<y.ord end
            return tostring(x.key)<tostring(y.key)
        end)
        if q.limit then for i=#out,q.limit+1,-1 do out[i]=nil end end
        if pivot then
            table.sort(columns,function(x,y) if x[2] and y[2] and x[2]~=y[2] then return x[2]<y[2] end; return tostring(x[1])<tostring(y[1]) end)
            result.columns={}
            for i,c in ipairs(columns) do if i<=(pivot=="dayhour" and 24 or 10) then result.columns[i]=c[1] else result.moreColumns=true end end
        end
        for _,row in ipairs(out) do
            if pivot then row.cells={}; for i,c in ipairs(result.columns) do row.cells[i+1]=row.parts[c] end end
            row.parts=nil
        end
        return out
    end
    if q.source=="span_time" then
        local list=Q.spanSet(q.span,spanActors(q,actor))
        if q.group then
            result.rows=parted(list)
        else
            result.value=Q.spanSeconds(list,from,to)
        end
        return remember(key,result)
    end
    if q.source=="activity" then
        actor=spanActors(q,actor)
        if m.field=="t" then
            local best={}
            for _,sp in ipairs(P.state.spans) do
                if counts(actor,sp.actor) and sp.stop>=from and sp.start<=to then
                    local at=m.agg=="min" and math.max(sp.start,from) or math.min(sp.stop,to)
                    local id=q.group and sp.actor or 0
                    if best[id]==nil or (m.agg=="min" and at<best[id] or m.agg~="min" and at>best[id]) then best[id]=at end
                end
            end
            if q.group then
                local out={}
                for id,at in pairs(best) do out[#out+1]={key=keyOf({actor=id,t=from},"actor"),value=at} end
                table.sort(out,function(x,y)
                    if x.value~=y.value and q.sort~="key" and q.sort~="newest" and q.sort~=nil then
                        if q.sort=="asc" then return x.value<y.value end
                        return x.value>y.value
                    end
                    return tostring(x.key)<tostring(y.key)
                end)
                if q.limit then for i=#out,q.limit+1,-1 do out[i]=nil end end
                result.rows=out
            else result.value=best[0] end
            remember(key,result)
            return clocked(result,m)
        end
        if q.group=="actor" then
            local seen,out={},{}
            for _,sp in ipairs(P.state.spans) do
                if not seen[sp.actor] and counts(actor,sp.actor) then
                    seen[sp.actor]=true
                    local value=P.activeSeconds(from,to,sp.actor)
                    if value>0 then out[#out+1]={key=keyOf({actor=sp.actor,t=from},"actor"),value=value} end
                end
            end
            table.sort(out,function(x,y)
                if q.sort=="value" and x.value~=y.value then return x.value>y.value end
                return tostring(x.key)<tostring(y.key)
            end)
            if q.limit then for i=#out,q.limit+1,-1 do out[i]=nil end end
            result.rows=out
        elseif q.group then
            -- a long stretch counts for every hour it covers, not only for the one it began in
            local list={}
            for _,sp in ipairs(P.state.spans) do
                if counts(actor,sp.actor) then list[#list+1]={sp.start,sp.stop} end
            end
            result.rows=parted(list)
        else
            result.value=P.activeSeconds(from,to,actor)
        end
        return remember(key,result)
    end
    local clockNow=m.clock and now() or nil
    local function ends(acc)
        if acc.ends then result.ends=result.ends and math.min(result.ends,acc.ends) or acc.ends end
    end
    local groups,total={},{n=0,sum=0,set={},now=clockNow}
    -- A private key keeps the unknown bucket separate from a real group spelled like its display label.
    local missing=q.missingGroup and {}
    local pivotIndex={}
    local itemGroup=q.group=="item" or q.group=="itemID"
    if pivot then result.columns={} end
    local function visit(rec,related)
        if open and (not result.earliest or rec.t<result.earliest) then result.earliest=rec.t end
        aggregate(total,m,rec,quest,questActor,related)
        if q.group then
            local k,o=keyOf(rec,q.group,quest,questActor,related)
            if k==nil then k=missing end
            if k~=nil then
                local acc=groups[k]
                if not acc then
                    acc={n=0,sum=0,set={},ord=o,now=clockNow,variantRef=itemGroup and rec.variantRef or nil}
                    groups[k]=acc
                elseif itemGroup and acc.variantRef~=rec.variantRef then
                    -- A row combining variant references must use the tooltip for the base item.
                    acc.variantRef=nil
                end
                aggregate(acc,m,rec,quest,questActor,related)
                if pivot then
                    local col=keyOf(rec,pivot,quest,questActor,related)
                    if col~=nil then
                        local index=pivotIndex[col]
                        if not index and #result.columns<(pivot=="dayhour" and 24 or 10) then
                            index=#result.columns+1
                            result.columns[index],pivotIndex[col]=col,index
                        end
                        if index then
                            acc.cells=acc.cells or {}
                            local cell=acc.cells[index] or {n=0,sum=0,set={},now=clockNow}
                            acc.cells[index]=cell
                            aggregate(cell,m,rec,quest,questActor,related)
                        else result.moreColumns=true end
                    end
                end
            end
        end
    end
    local complete=eachMatch(q,actor,not records and near or from,to,more,quest,questActor,visit,true,scope,nil,records)
    if near and not records and total.n==0 and cov.status~="indexing" then     -- none of the newest matches: all of them
        cov=queryCoverage(q,from,to,actor)
        result.coverage=cov
        complete=eachMatch(q,actor,from,to,more,quest,questActor,visit,true,scope)
        if cov.status=="indexing" then return result end        -- not kept: the key names the state before
    end
    if not complete then
        cov.status="join-limit"
        return remember(key,result)
    end
    -- columns by a time group stand in its order, not in the order they were met
    if pivot and TIME_GROUPS[pivot] then
        local order,place={},{}
        for i,col in ipairs(result.columns) do order[i]=i end
        local function rank(col) for i=2,8 do if WEEKDAY[(i-1)%7+1]==col then return i end end end
        table.sort(order,function(x,y)
            local a,b=result.columns[x],result.columns[y]
            if pivot=="weekday" then return rank(a)<rank(b) end
            return tostring(a)<tostring(b)
        end)
        local names={}
        for i,old in ipairs(order) do names[i]=result.columns[old]; place[old]=i end
        for _,acc in pairs(groups) do
            local cells={}
            for old,cell in pairs(acc.cells or {}) do cells[place[old]]=cell end
            if acc.cells then acc.cells=cells end
        end
        result.columns=names
    end
    result.value=final(total,m)
    -- R4-320: what is in the bags is known as a whole: none of a kind is 0, not "no data"
    if q.source=="bag_items" and total.n==0 and result.value==nil and m.agg=="sum" and not q.joins and #(P.records("bag_items") or {})>0 then
        local asked=true
        for _,w in ipairs(q.where or {}) do if type(w)=="table" and w[3]==ns.WorkspaceControls.NOTHING then asked=false end end
        if asked then result.value=0 end
    end
    ends(total)
    -- Nothing observable in an archived or switched-off range: no value instead of a false 0.
    if total.n==0 and (cov.status=="archived" or cov.status=="off" or (cov.status=="empty" and (q.joins or cov.log))) then result.value=nil end
    result.n=total.n
    if q.group then
        local rows={}
        for k,acc in pairs(groups) do
            local unknown=k==missing
            local row={key=unknown and q.missingGroup or k,value=final(acc,m),n=acc.n,ord=acc.ord,missing=unknown or nil,variantRef=acc.variantRef}
            if acc.cells then
                row.cells={}
                if m.clock then row.counts={} end
                for j,cell in pairs(acc.cells) do
                    row.cells[j+1]=final(cell,m)
                    if m.clock then row.counts[j+1]=cell.n; ends(cell) end
                end
            end
            ends(acc)
            -- a group where nothing runs any more is gone, not zero
            if not (m.clock and (acc.n==0 or row.value==nil)) then rows[#rows+1]=row end
        end
        -- R4-07: minutes without records are 0 bars (count and sum), and the newest minutes are kept,
        -- so "one bar per minute, the last 60 minutes" shows a steady time axis.
        local newest=q.group=="minute"
        local canFill=cov.status=="ok" or cov.status=="partial" and cov.log and cov.log.covered
        if newest and canFill and (m.agg==nil or m.agg=="count" or m.agg=="sum") then
            local limit=math.min(q.limit or 60,Q.MAX_LIMIT)
            local last=math.floor((to or 0)/60)
            -- nothing is known after the last finished log: no false 0 bars there
            if cov.log then last=math.min(last,math.floor((cov.log.covered and (cov.log.dataNewest or cov.log.newest) or -60)/60)) end
            local first=math.max(0,math.floor((from or 0)/60),last-limit+1)
            if last>=first then
                local present={}
                for _,row in ipairs(rows) do present[row.key]=true end
                for minute=first,last do
                    local k=(date or os.date)("%Y-%m-%d %H:%M",minute*60)
                    if not present[k] then rows[#rows+1]={key=k,value=0,n=0} end
                end
            end
        end
        if q.list then
            -- R4-234: what is on the list decides, not what was recorded
            local show,part=q.list.show or "open",q.list.part
            local found,kind={},(Q.fields(q)[q.group] or {})[1]
            for _,row in ipairs(rows) do if not row.missing then found[tostring(row.key)]=row end end
            rows={}
            for i,want in ipairs(q.list.rows) do
                if part==nil or want[3]==part then
                    local row=found[tostring(want[1])]
                    local done=row~=nil
                    if show=="all" or done==(show=="done") then
                        row=row or {key=(kind=="int" or kind=="number") and tonumber(want[1]) or want[1],value=(m.agg=="count" or m.agg=="sum" or m.agg=="distinct") and 0 or nil,n=0}
                        row.open,row.ord=not done,i
                        if want[2] then row.label=part==nil and want[3] and want[3].." · "..want[2] or want[2] end
                        rows[#rows+1]=row
                    end
                end
            end
            if result.value~=nil then result.value=#rows end
        end
        -- time groups and value classes read in their own order (E07)
        local first=type(q.group)=="table" and #q.group>0 and q.group[1] or q.group
        -- R4-318: "newest" = by the key as well, the last one first
        local last=q.sort=="newest"
        local byKey=last or q.sort=="key" or (q.sort==nil and (q.list or TIME_GROUPS[first] or type(first)=="table"))
        table.sort(rows,function(a,b)
            if last then a,b=b,a end
            if byKey then
                if a.ord and b.ord and a.ord~=b.ord then return a.ord<b.ord end
                return tostring(a.key)<tostring(b.key)
            end
            local x,y=a.value or -math.huge,b.value or -math.huge
            if unit=="text" then
                x,y=tostring(b.value),tostring(a.value)
                if x==y then return tostring(a.key)<tostring(b.key) end
                return y<x
            end
            -- "since" keeps the point in time: the longest ago is the smallest number
            local up=q.sort=="asc"
            if m.clock=="since" and m.agg~="count" and not LIST_AGG[m.agg] then up=not up end
            if x~=y then
                if up then return (a.value or math.huge)<(b.value or math.huge) end
                return x>y
            end
            return tostring(a.key)<tostring(b.key)
        end)
        -- R4-318: a course of days, weeks, months or hours with a limit keeps its newest part, still in its own order
        if (newest or q.limit and MOMENTS[q.group]) and byKey and not last and #rows>(q.limit or 60) then
            local keep={}
            for i=#rows-(q.limit or 60)+1,#rows do keep[#keep+1]=rows[i] end
            rows=keep
        elseif q.limit and #rows>q.limit then for i=#rows,q.limit+1,-1 do rows[i]=nil end end
        result.rows=rows
    end
    remember(key,result)
    return liveDistance and addLiveDistance(result,actor) or clocked(result,m)
end

-- M5 timeline: the single records of a query in time order (the newest `max`, default 60), each
-- {t, label, value}. The label is the group field, else a descriptive field of the source.
local LABEL_FIELDS={"name","zone","cause","trigger","subzone"}
function Q.events(q,parentRange,scope,max,before,frozen)
    local unit,err=Q.checkQuery(q)
    if not unit then return {error=err,events={}} end
    P.ensure()
    max=math.floor(math.max(1,math.min(Q.MAX_LIMIT,tonumber(max) or 60)))
    local src=P.sources[q.source]
    local actor=scopeActor(q,scope)
    local from,to=Q.resolveRange(q.range,parentRange)
    if frozen then from,to=frozen.from,frozen.to end
    local more=extraWhere(src,scope)
    local quest,questActor=trackedContext(q,more)
    local label=q.group and Q.fields(q)[q.group] and q.group
    if not label then for _,f in ipairs(LABEL_FIELDS) do if src.fields[f] then label=f; break end end end
    local m=measureOf(q)
    local out={}
    if q.source=="activity" or q.source=="combat_time" or q.source=="span_time" then return {events=out,from=from,to=to,unit=unit,coverage=P.coverage(q.source,from,to)} end
    local cov=queryCoverage(q,from,to,actor)
    local order,morePages=0,false
    local function earlier(a,b)
        if a.t~=b.t then return a.t<b.t end
        local x,y=a.subsecond or 0,b.subsecond or 0
        if x~=y then return x<y end
        return a.order<b.order
    end
    -- A min-heap retains only the newest page, even for an unordered source.
    local function keep(event)
        local i=#out+1
        if i<=max then
            while i>1 do
                local parent=math.floor(i/2)
                if not earlier(event,out[parent]) then break end
                out[i]=out[parent]; i=parent
            end
        else
            morePages=true
            if not earlier(out[1],event) then return end
            i=1
            while i*2<=max do
                local child=i*2
                if child<max and earlier(out[child+1],out[child]) then child=child+1 end
                if not earlier(out[child],event) then break end
                out[i]=out[child]; i=child
            end
        end
        out[i]=event
    end
    local complete=eachMatch(q,actor,from,to,more,quest,questActor,function(rec,related)
        order=order+1
        local event={t=rec.t,stamp=rec.stamp,subsecond=rec.subsecond,order=order}
        if before and not earlier(event,before) then return end
        if label then event.label=valueOf(rec,label,quest,questActor,related) end
        if m.field then event.value=valueOf(rec,m.field,quest,questActor,related) end
        if m.clock then
            local v=type(event.value)=="number" and event.value
            if v and m.clock=="left" then v=v+rec.t end
            if v and m.clock~="since" and v<=now() then return end
            event.value=v and math.max(0,m.clock=="since" and now()-v or v-now()) or nil
        end
        keep(event)
    end,q.joins~=nil)
    if not complete then
        cov.status="join-limit"
        return {events={},from=from,to=to,unit=unit,coverage=cov}
    end
    table.sort(out,earlier)
    return {events=out,from=from,to=to,unit=unit,coverage=cov,older=morePages}
end

-- Evaluates a formula tree. Returns {value=?, unit, status="ok"|"no-data"|"partial"|..., coverage}
-- Aggregate located kills into a fixed grid, preserving all counts inside the selected range.
function Q.mapPoints(q,parentRange,scope)
    if not Q.checkQuery(q) or q.source~="kills" or q.joins then return {maps={},coverage={status="error"}} end
    P.ensure()
    local from,to=Q.resolveRange(q.range,parentRange)
    local cov=P.coverage(q.source,from,to)
    local actor=scopeActor(q,scope)
    local more=extraWhere(P.sources.kills,scope)
    local key=Q.serialize({"map",q,from,to,P.state.version,cov.status,actor or false,more or false})
    if cache[key] then return cache[key] end
    local maps,byMap={},{}
    if P.state.ready then
        local cells=10
        for _,r in ipairs(P.records("kills")) do
            if isInt(r.map) and r.map>0 and r.map<2^31 and type(r.x)=="number" and r.x>=0 and r.x<=1
                and type(r.y)=="number" and r.y>=0 and r.y<=1 and r.t>=from and r.t<=to
                and (actor==nil or r.actor==actor) and passes(r,more) and passes(r,q.where) then
                local map=byMap[r.map]
                if not map then
                    map={id=r.map,count=0,points={},bins={}}
                    byMap[r.map]=map; maps[#maps+1]=map
                end
                local col=math.min(cells-1,math.floor(r.x*cells))
                local row=math.min(cells-1,math.floor(r.y*cells))
                local bin=row*cells+col
                local point=map.bins[bin]
                if not point then
                    point={x=0,y=0,count=0}
                    map.bins[bin]=point; map.points[#map.points+1]=point
                end
                point.x,point.y,point.count=point.x+r.x,point.y+r.y,point.count+1
                map.count=map.count+1
            end
        end
        for _,map in ipairs(maps) do
            map.bins=nil
            for _,p in ipairs(map.points) do p.x,p.y=p.x/p.count,p.y/p.count end
        end
        table.sort(maps,function(a,b) return a.count>b.count or (a.count==b.count and a.id<b.id) end)
    end
    return remember(key,{maps=maps,coverage=cov})
end

-- E12: geographic cells use recorded, normalized positions. Missing values never contribute zero.
local HEAT_CELLS,HEAT_MAX_CELLS,CHART_CACHE=20,20000,48
local HEAT_MEASURES={count=true,sum=true,avg=true,min=true,max=true,latest=true}
function Q.checkHeatmap(q)
    local unit,err=Q.checkQuery(q)
    if not unit then return nil,err end
    local measure=measureOf(q)
    if q.group or q.joins or q.span or q.sort or q.limit or measure.derive or measure.of or measure.clock or not HEAT_MEASURES[measure.agg] then
        return nil,"heatmap-measure"
    end
    local fields=P.sources[q.source].fields
    if not (fields.map and fields.x and fields.y) or P.isRaw(q.source) or P.isSpans(q.source) then
        return nil,"heatmap-position"
    end
    return unit
end

local function coordinates(r)
    return isInt(r.map) and r.map>0 and r.map<2^31
        and type(r.x)=="number" and r.x>=0 and r.x<=1 and type(r.y)=="number" and r.y>=0 and r.y<=1
end

local function heatRaster(q,unit,cov,actor,from,to,more,quest,questActor,scope,checkpoint,options)
    local result={maps={},unit=unit,coverage=cov,missingPosition=0,missingValue=0}
    local maps,total={},0
    local measure=measureOf(q)
    local cells=options and options.cells or HEAT_CELLS
    eachMatch(q,actor,from,to,more,quest,questActor,function(r)
        if not coordinates(r) then result.missingPosition=result.missingPosition+1; return end
        local v=measure.field and valueOf(r,measure.field,quest,questActor)
        if measure.agg~="count" and type(v)~="number" then result.missingValue=result.missingValue+1; return end
        local col=math.min(cells-1,math.floor(r.x*cells))
        local row=math.min(cells-1,math.floor(r.y*cells))
        local key=row*cells+col
        local map=maps[r.map]
        local cell=map and map.bins[key]
        if not cell then
            if total>=HEAT_MAX_CELLS then result.limited=true; return end
            if not map then
                map={id=r.map,count=0,points={},bins={},heat={},heatMax=0,cells=cells,unit=unit,mean=measure.agg~="count" and measure.agg~="sum" or nil}
                maps[r.map]=map
                result.maps[#result.maps+1]=map
            end
            cell={n=0,sum=0,col=col,row=row,x=0,y=0,seen=0}
            map.bins[key]=cell
            map.heat[#map.heat+1]=cell
            total=total+1
        end
        aggregate(cell,measure,r,quest,questActor)
        cell.x,cell.y,cell.seen=cell.x+r.x,cell.y+r.y,cell.seen+1
        map.count=map.count+1
    end,measure.field=="value",scope,checkpoint)
    local processed=0
    for _,map in ipairs(result.maps) do
        for _,cell in ipairs(map.heat) do
            processed=processed+1
            if checkpoint then checkpoint(processed) end
            cell.value=final(cell,measure)
            cell.x,cell.y,cell.seen=cell.x/cell.seen,cell.y/cell.seen,nil
            map.heatMax=math.max(map.heatMax,math.abs(cell.value))
        end
    end
    table.sort(result.maps,function(a,b) return a.count>b.count or (a.count==b.count and a.id<b.id) end)
    return result
end

-- One coroutine gets a slice per frame. An edited or closed card's unrequested work expires.
local chartScheduled=false
local chartDeadline
local function chartCheckpoint(i)
    if i%128==0 and (not chartDeadline or debugprofilestop()>=chartDeadline) then coroutine.yield() end
end
local function chartFrame()
    chartScheduled=false
    local job=table.remove(chartQueue,1)
    if job and chartCache[job.key]==job and job.state==P.state and now()-job.used<=8 then
        chartDeadline=debugprofilestop and P.stopAt(3) or nil
        local ok,result=coroutine.resume(job.thread)
        if not ok or coroutine.status(job.thread)=="dead" then
            job.result=ok and result or {maps={},coverage={status="error"}}
            job.thread=nil
            if not ok and geterrorhandler then geterrorhandler()(result) end
        else
            chartQueue[#chartQueue+1]=job
        end
    elseif job then
        job.thread=nil
        job.stamp=nil
    end
    if #chartQueue>0 and not chartScheduled then
        chartScheduled=true
        if debugprofilestop then P.later(chartFrame,"diagram") else C_Timer.After(0,chartFrame) end
    end
end

local function scheduledChart(kind,calculate,q,unit,parentRange,scope,options)
    if not P.ensure() then return {maps={},rows={},unit=unit,coverage={status="indexing"},pending=true} end
    local actor=scopeActor(q,scope)
    local src=P.sources[q.source]
    local more=extraWhere(src,scope)
    local quest,questActor=trackedContext(q,more)
    local valuation=q.source=="loot" and userItems()
    local key=Q.serialize({kind,q,options or false,parentRange or false,actor or false,more or false,quest or false,questActor or false,
        valuation and valuation.version or 0,scope and scope.priceKey or false})
    local job=chartCache[key]
    if not job then
        if #chartOrder>=CHART_CACHE then
            local old=chartCache[table.remove(chartOrder,1)]
            for i,queued in ipairs(chartQueue) do if queued==old then table.remove(chartQueue,i); break end end
            chartCache[old.key]=nil
        end
        job={key=key}
        chartCache[key]=job
        chartOrder[#chartOrder+1]=key
    end
    local current=now()
    local from,to=Q.resolveRange(q.range,parentRange)
    local async=C_Timer and type(C_Timer.After)=="function"
    local stamp=Q.serialize({P.state.version,from,to})
    local state=P.state
    job.used=current
    if job.state~=state then
        for i,queued in ipairs(chartQueue) do if queued==job then table.remove(chartQueue,i); break end end
        job.thread,job.result,job.stamp=nil,nil,nil
        job.state=state
    end
    if not job.thread and (not job.result or job.stamp~=stamp and (not async or current-job.started>=4)) then
        local cov=queryCoverage(q,from,to,actor)
        job.started,job.stamp=current,stamp
        if not async then
            job.result=calculate(q,unit,cov,actor,from,to,more,quest,questActor,scope,nil,options)
        else
            job.thread=coroutine.create(function()
                return calculate(q,unit,cov,actor,from,to,more,quest,questActor,scope,chartCheckpoint,options)
            end)
            chartQueue[#chartQueue+1]=job
            if not chartScheduled then
                chartScheduled=true
                if debugprofilestop then P.later(chartFrame,"diagram") else C_Timer.After(0,chartFrame) end
            end
        end
    end
    if job.thread then
        local snapshot=job.result or {maps={},rows={},unit=unit,coverage={status="indexing"}}
        local display={pending=true}
        for field,v in pairs(snapshot) do display[field]=v end
        return display
    end
    return job.result
end

function Q.heatPoints(q,parentRange,scope,cells)
    local unit,err=Q.checkHeatmap(q)
    if not unit then return {maps={},coverage={status="error"},error=err} end
    return scheduledChart("heatmap",heatRaster,q,unit,parentRange,scope,cells and {cells=cells} or nil)
end

-- G04/S06: every single record with its position, for map layers. The name shown on a marker is the first
-- of these fields the source has, or the one the layer asks for.
local NAME_FIELDS={"name","itemName","npcName","target","player","text","cause","state","signal"}
local function mapRows(q,unit,cov,actor,from,to,more,quest,questActor,scope,checkpoint,options)
    local result={maps={},unit=unit,coverage=cov,missingPosition=0}
    local maps,total,names={},0,{}
    local measure=measureOf(q)
    local fields=P.sources[q.source].fields
    local show=options and options.show
    for _,f in ipairs(NAME_FIELDS) do if not show and fields[f] then show=f end end
    -- R4-255: the symbol of a place, by the value it shows or by what lies there
    local own,byKey=options and options.own,options and options.icons
    local ownField
    if own then for _,f in ipairs({"item","itemID","gatherKind","spell","class"}) do if not ownField and fields[f] then ownField=f end end end
    local pics={}
    local function pictured(r,key)
        local sign=byKey and key~=nil and (byKey[tostring(key)] or byKey[names[key]])
        if sign then return sign end
        local v=ownField and valueOf(r,ownField,quest,questActor)
        if v==nil then return nil end
        local pic=pics[v]
        if not pic then
            if ownField=="gatherKind" then pic=({herb="flower",ore="ore",skin="paw",open="chest"})[v] or "leaf" else pic={[ownField=="itemID" and "item" or ownField]=v} end
            pics[v]=pic
        end
        return pic
    end
    eachMatch(q,actor,from,to,more,quest,questActor,function(r)
        if not coordinates(r) then result.missingPosition=result.missingPosition+1; return end
        if total>=ns.WorkspaceMapLayers.MAX_POINTS then result.limited=true; return end
        total=total+1
        local map=maps[r.map]
        if not map then
            map={id=r.map,count=0,points={}}
            maps[r.map]=map
            result.maps[#result.maps+1]=map
        end
        local key=show and valueOf(r,show,quest,questActor)
        if key~=nil and names[key]==nil then names[key]=P.keyLabel(show,key,ns.Locale and ns.Locale.lang() or "de",q.source) end
        local v=measure.field and valueOf(r,measure.field,quest,questActor)
        map.count=map.count+1
        map.points[map.count]={x=r.x,y=r.y,t=r.t,name=key~=nil and names[key] or nil,v=type(v)=="number" and v or nil,
            pic=(own or byKey) and pictured(r,key) or nil}
    end,measure.field=="value",scope,checkpoint)
    table.sort(result.maps,function(a,b) return a.count>b.count or (a.count==b.count and a.id<b.id) end)
    return result
end
function Q.mapRows(q,parentRange,scope,show,signs)
    local unit,err=Q.checkHeatmap(q)
    if not unit then return {maps={},coverage={status="error"},error=err} end
    return scheduledChart("maprows",mapRows,q,unit,parentRange,scope,{show=show,own=signs and signs.own,icons=signs and signs.icons})
end

function Q.checkHistogram(q)
    local unit,err=Q.checkQuery(q)
    if not unit then return nil,err end
    local g=q.group
    local m=measureOf(q)
    if type(g)~="table" or not g.step and (type(g.bins)~="table" or #g.bins<2) or m.agg~="count"
        or m.derive or m.of or m.clock or m.field or q.limit or q.sort or q.joins or q.span then return nil,"histogram-bins" end
    for _,boundary in ipairs(g.bins or {}) do
        if boundary==math.huge or boundary==-math.huge then return nil,"histogram-bins" end
    end
    return "count"
end

local function histogram(q,unit,cov,actor,from,to,more,quest,questActor,scope,checkpoint)
    local g=q.group
    local limits=g.bins
    local result={unit=unit,coverage=cov,rows={},missing=0}
    local rows,n=result.rows,0
    local function bin(label) return {key=label,value=0,n=0} end
    local function scan(visit)
        eachMatch(q,actor,from,to,more,quest,questActor,function(rec)
            visit(valueOf(rec,g.field,quest,questActor))
        end,g.field=="value",scope,checkpoint)
    end
    if g.step then
        local first,last
        local function index(value)
            local number=type(value)=="number" and value/g.step
            if number and math.abs(number)<2^52 then return math.floor(number) end
        end
        scan(function(value)
            local i=index(value)
            if i then
                first=first and math.min(first,i) or i
                last=last and math.max(last,i) or i
            else result.missing=result.missing+1 end
        end)
        if not first then return result end
        local lastVisible=math.min(last,first+57)
        for i=first,lastVisible do rows[#rows+1]=bin(string.format("%.12g–%.12g",i*g.step,(i+1)*g.step)) end
        local below,above=bin(string.format("< %.12g",first*g.step)),bin(string.format("≥ %.12g",(lastVisible+1)*g.step))
        result.missing=0
        scan(function(value)
            local i=index(value)
            if not i then result.missing=result.missing+1; return end
            local row=rows[i-first+1] or (i<first and below or above)
            row.value,row.n=row.value+1,row.n+1
        end)
        if below.n>0 then table.insert(rows,1,below) end
        if above.n>0 then rows[#rows+1]=above end
        return result
    end
    rows[1]=bin("< "..tostring(limits[1]))
    for i=2,#limits do rows[i]=bin(tostring(limits[i-1]).."–"..tostring(limits[i])) end
    rows[#limits+1]=bin("> "..tostring(limits[#limits]))
    scan(function(value)
        if type(value)~="number" or value~=value then result.missing=result.missing+1; return end
        local low,high=2,#limits+1
        if value<limits[1] then low=1 else
            while low<high do
                local mid=math.floor((low+high)/2)
                if value<=limits[mid] then high=mid else low=mid+1 end
            end
        end
        local row=rows[low]
        row.value,row.n=row.value+1,row.n+1
        n=n+1
    end)
    if n==0 then result.rows={} end
    return result
end

function Q.histogram(q,parentRange,scope)
    local unit,err=Q.checkHistogram(q)
    if not unit then return {rows={},coverage={status="error"},error=err} end
    return scheduledChart("histogram",histogram,q,unit,parentRange,scope)
end

-- E13: retain a bounded sample while the range and missing count cover every matched pair.
local SCATTER_MARKS=200
function Q.checkScatter(q,axes)
    local unit,err=Q.checkQuery(q)
    if not unit then return nil,err end
    if type(axes)~="table" or q.group or q.limit or q.sort or not isRowSource(q.source) then return nil,"scatter-axes" end
    for key in pairs(axes) do if key~="x" and key~="y" then return nil,"scatter-axes" end end
    local fields=Q.fields(q)
    local x,y=fields[axes.x],fields[axes.y]
    if not (x and (x[1]=="int" or x[1]=="number") and y and (y[1]=="int" or y[1]=="number")) then
        return nil,"scatter-axes"
    end
    return {x=x[2] or "number",y=y[2] or "number"}
end

local function scatter(q,unit,cov,actor,from,to,more,quest,questActor,scope,checkpoint,axes)
    local out={coverage=cov,points={},unit=unit,missing=0,count=0}
    local rng=1
    local complete=eachMatch(q,actor,from,to,more,quest,questActor,function(rec,related)
        local x=valueOf(rec,axes.x,quest,questActor,related)
        local y=valueOf(rec,axes.y,quest,questActor,related)
        if type(x)~="number" or type(y)~="number" or not (math.abs(x)<math.huge and math.abs(y)<math.huge) then
            out.missing=out.missing+1; return
        end
        out.count=out.count+1
        out.minX=out.minX and math.min(out.minX,x) or x
        out.maxX=out.maxX and math.max(out.maxX,x) or x
        out.minY=out.minY and math.min(out.minY,y) or y
        out.maxY=out.maxY and math.max(out.maxY,y) or y
        local slot=out.count
        if slot>SCATTER_MARKS then
            rng=(rng*48271)%2147483647
            slot=rng%slot+1
        end
        if slot<=SCATTER_MARKS then out.points[slot]={x=x,y=y} end
    end,axes.x=="value" or axes.y=="value",scope,checkpoint)
    if not complete then
        cov.status="join-limit"
        return {coverage=cov,unit=unit,points={}}
    end
    return out
end

function Q.scatter(q,axes,parentRange,scope)
    local unit,err=Q.checkScatter(q,axes)
    if not unit then return {points={},coverage={status="error"},error=err} end
    return scheduledChart("scatter",scatter,q,unit,parentRange,scope,axes)
end

-- E14: Tukey box for one distribution, optionally aggregated by a query group first.
local BOX_SAMPLE,BOX_GROUP_LIMIT=4096,16000
function Q.checkBoxplot(q)
    local unit,err=Q.checkQuery(q)
    if not unit then return nil,err end
    local measure=measureOf(q)
    if measure.agg~="median" or measure.derive or measure.clock or q.group or q.limit or q.sort then return nil,"boxplot-measure" end
    return unit
end

local function boxplot(q,unit,cov,actor,from,to,more,quest,questActor,scope,checkpoint)
    local out={coverage=cov,unit=unit,count=0,missing=0}
    local rng,values=1,{}
    local function add(v)
        if type(v)~="number" or not (math.abs(v)<math.huge) then out.missing=out.missing+1; return end
        out.count=out.count+1
        local slot=out.count
        if slot>BOX_SAMPLE then
            rng=(rng*48271)%2147483647
            slot=rng%slot+1
        end
        if slot<=BOX_SAMPLE then values[slot]=v end
    end
    local measure=measureOf(q)
    local inner=measure.of
    local byKey,groups={},{}
    local complete=eachMatch(q,actor,from,to,more,quest,questActor,function(rec,related)
        if inner then
            local key=keyOf(rec,inner.group,quest,questActor,related)
            if key==nil then out.missing=out.missing+1; return end
            local g=byKey[key]
            if not g then
                if #groups>=BOX_GROUP_LIMIT then out.limited=true; return end
                g={n=0,sum=0,set={}}
                byKey[key]=g
                groups[#groups+1]=g
            end
            aggregate(g,inner,rec,quest,questActor,related)
        else add(valueOf(rec,measure.field,quest,questActor,related)) end
    end,(inner and inner.field or measure.field)=="value",scope,checkpoint)
    if not complete or out.limited then
        cov.status=not complete and "join-limit" or "chart-limit"
        return {coverage=cov,unit=unit}
    end
    for i,group in ipairs(groups) do
        if checkpoint then checkpoint(i) end
        add(final(group,inner))
    end
    if #values==0 then return out end
    table.sort(values)
    local q1,q2,q3=percentile(values,25),percentile(values,50),percentile(values,75)
    local iqr=q3-q1
    local low,high=q1-1.5*iqr,q3+1.5*iqr
    local lower,upper,outliers=nil,nil,0
    for _,v in ipairs(values) do
        if v<low or v>high then outliers=outliers+1
        else
            lower=lower or v
            upper=v
        end
    end
    out.box={min=values[1],max=values[#values],q1=q1,median=q2,q3=q3,lower=lower,upper=upper,outliers=outliers,n=#values}
    return out
end

function Q.boxplot(q,parentRange,scope)
    local unit,err=Q.checkBoxplot(q)
    if not unit then return {coverage={status="error"},error=err} end
    return scheduledChart("boxplot",boxplot,q,unit,parentRange,scope)
end

-- E16: each layer describes observed transitions with non-negative weights.
local FLOW_EDGE_LIMIT=600 -- small entries are added up by the picture, so more may come in
Q.FLOW_STAGES=5  -- steps one after the other, so up to six columns (R4-236)
local function flowEndpoint(endpoint,fields)
    if type(endpoint)=="string" then return fields[endpoint]~=nil end
    if type(endpoint)~="table" or type(endpoint.label)~="string" or not endpoint.label:find("%S")
        or #endpoint.label>80 or endpoint.label:find("[\1-\31|]") then return false end
    for key in pairs(endpoint) do if key~="label" then return false end end
    return true
end

function Q.checkFlow(flow)
    if type(flow)~="table" or type(flow.stage)~="number" or flow.stage%1~=0 or flow.stage<1 or flow.stage>Q.FLOW_STAGES then return nil,"flow-endpoint" end
    for key in pairs(flow) do
        if key~="stage" and key~="from" and key~="to" and key~="query" then return nil,"flow-endpoint" end
    end
    local q=flow.query
    local unit,err=Q.checkQuery(q)
    if not unit then return nil,err end
    local m=measureOf(q)
    if q.group or q.limit or q.sort or not isRowSource(q.source) or m.of or m.derive or m.clock
        or m.agg~="count" and m.agg~="sum" and m.agg~="latest" then return nil,"flow-measure" end
    local fields=Q.fields(q)
    if not flowEndpoint(flow.from,fields) or not flowEndpoint(flow.to,fields) then return nil,"flow-endpoint" end
    return unit
end

local function flowEdges(q,unit,cov,actor,from,to,more,quest,questActor,scope,checkpoint,flow)
    local edges,byKey={},{}
    local result={unit=unit,coverage=cov,edges=edges,missing=0,negative=0}
    local m=measureOf(q)
    local function endpoint(which,rec,related)
        if type(which)=="table" then return which.label end
        local v=valueOf(rec,which,quest,questActor,related)
        if scalar(v) then return v end
    end
    local complete=eachMatch(q,actor,from,to,more,quest,questActor,function(rec,related)
        local a,b=endpoint(flow.from,rec,related),endpoint(flow.to,rec,related)
        local value=m.agg=="count" and 1 or valueOf(rec,m.field,quest,questActor,related)
        if a==nil or b==nil or type(value)~="number" or not (math.abs(value)<math.huge) then
            result.missing=result.missing+1; return
        end
        if value<0 then result.negative=result.negative+1; return end
        if value==0 and m.agg~="latest" then return end
        local key=Q.serialize({a,b})
        local edge=byKey[key]
        if not edge then
            if #edges>=FLOW_EDGE_LIMIT then result.limited=true; return end
            edge={from=a,to=b,value=0}
            byKey[key]=edge
            edges[#edges+1]=edge
        end
        if m.agg=="latest" then
            if not edge.t or rec.t>=edge.t then edge.t,edge.value=rec.t,value end
        else edge.value=edge.value+value end
    end,m.field=="value",scope,checkpoint)
    if not complete then
        cov.status="join-limit"
        result.edges={}
    else
        for i=#edges,1,-1 do if edges[i].value==0 then table.remove(edges,i) end end
    end
    return result
end

function Q.flow(flow,parentRange,scope)
    local unit,err=Q.checkFlow(flow)
    if not unit then return {edges={},coverage={status="error"},error=err} end
    return scheduledChart("sankey",flowEdges,flow.query,unit,parentRange,scope,flow)
end

local function evaluate(node,defs,range,scope,unit,lookup,addAvailable)
    local worst="ok"
    local historyMissing,recordingOff,log
    local scale
    local function note(coverage)
        if not coverage then return end
        local s=coverage.status
        if (RANK[s] or 0)>(RANK[worst] or 0) then worst=s end
        historyMissing=historyMissing or coverage.historyMissing
        recordingOff=recordingOff or coverage.recordingOff
        -- the query without log data explains the missing value
        if coverage.log and (not log or not coverage.log.covered) then log=coverage.log end
    end
    local function eval(n,top)
        if n.const~=nil then return n.const end
        if n.now then return now() end
        -- references are replaced before (WorkspaceControls.resolve); outside a workspace the defaults apply
        if n.var then return 0 end
        if n.switch then return eval(n.default,top) end
        if n.query then
            if lookup then
                local value,coverage=lookup(n.query)
                note(coverage)
                return value
            end
            local r=Q.run(n.query,range,scope)
            note(r.coverage)
            return r.value
        end
        if n.ref then return eval(defs[n.ref],top) end
        local a=eval(n.args[1])
        if RATE[n.op] then
            local base=RATE[n.op]
            if n.op=="rate" then base=eval(n.args[2]) end
            if not (base and base>0 and base<=1e15) then return nil end
            if top and unit:match("^rate|") and n.op=="rate" then scale=base end
            local from,to=Q.resolveRange(n.range,range)
            local seconds
            if n.time=="elapsed" then seconds=to-from
            elseif n.span or n.run then
                -- R4-227: running time of the given spans (a stopwatch run without its pauses)
                seconds=n.span and Q.spanSeconds(Q.spanSet(n.span,type(scope)=="table" and scope.actor or nil),from,to) or 0
            else
                -- R4-286: in a row of a place or a day the time spent there and then, not the whole time played
                local own,coverage,unknown
                if lookup and n.time~="elapsed" then own,coverage,unknown=lookup(n) else unknown=true end
                note(unknown and P.coverage("activity",from,to) or coverage)
                seconds=not unknown and (own or 0) or P.activeSeconds(from,to,type(scope)=="table" and scope.actor or nil)
            end
            if a==nil or seconds<=0 then return nil end
            return a*(base/seconds)
        end
        if UNARY[n.op] then
            if a==nil then return nil end
            if n.op=="neg" then return -a elseif n.op=="abs" then return math.abs(a) end
            -- whole numbers only, "how many potions can I brew" (R4-294); a tiny rest of the division does not count
            if n.op=="floor" then return math.floor(a+1e-9) elseif n.op=="ceil" then return math.ceil(a-1e-9) end
            return math.floor(a+0.5)
        end
        local b=eval(n.args[2])
        -- a sum of parts: an empty part counts as 0 as long as another part has a value
        -- (coin loot + item value while the creatures drop no coins, R1-01)
        if (n.op=="add_available" or (not lookup or addAvailable) and n.op=="add") and (a==nil)~=(b==nil) then return a or b end
        if a==nil or b==nil then return nil end
        if n.op=="add" or n.op=="add_available" then return a+b elseif n.op=="sub" then return a-b elseif n.op=="mul" then return a*b
        elseif n.op=="min" then return math.min(a,b) elseif n.op=="max" then return math.max(a,b) end
        if b==0 then return nil end
        return a/b
    end
    local value=eval(node,true)
    if worst=="join-limit" or (value~=nil and (value~=value or value==math.huge or value==-math.huge)) then value=nil end
    local status=worst
    if value==nil and status=="ok" then status="no-data" end
    return {value=value,unit=scale and (unit:match("^rate|[^|]+|")..tostring(scale)) or unit,status=status,historyMissing=historyMissing,recordingOff=recordingOff,log=log}
end

function Q.evaluate(node,defs,range,scope)
    local unit,err=Q.check(node,defs)
    if not unit then return {error=err} end
    return evaluate(node,defs,range,scope,unit)
end

-- E26/E27. Validate first, then prepare a keyed lookup per distinct query.
-- Group only at the leaves. Dividing totals and then joining would give every row the same ratio.
function Q.groupPlan(node,defs,group)
    local unit,err=Q.check(node,defs)
    if not unit then return nil,err end
    local queries,seen,parts,wholes={},{},{},{}
    local function walk(n)
        if seen[n] then return true end
        seen[n]=true
        if n.const~=nil or n.var or n.now then return true end
        if n.switch then
            for _,case in pairs(n.cases) do
                local ok,why=walk(case)
                if not ok then return nil,why end
            end
            return walk(n.default)
        end
        if not n.query and n.ref then return walk(defs[n.ref]) end
        if n.query then
            local query={}
            for k,v in pairs(n.query) do query[k]=v end
            query.group=query.group or group
            query.limit=nil
            -- R4-307: what holds now from a source that does not know the rows (XP still missing, gold) counts for each of them
            if not n.query.group and type(n.query.measure)=="table" and n.query.measure.agg=="latest" and n.query.joins==nil and group then
                local fields,strange=Q.sourceFields(n.query.source),next(Q.sourceFields(n.query.source))~=nil
                for _,g in ipairs(type(group)=="table" and group or {group}) do
                    if type(g)~="string" or g:find(".",1,true) or Q.isTimeGroup(g) or fields[g] then strange=false end
                end
                if strange then
                    local whole={}
                    for k,v in pairs(n.query) do whole[k]=v end
                    whole.limit=nil
                    local ok,why=Q.checkQuery(whole)
                    if not ok then return nil,why end
                    queries[n.query]=whole; wholes[n.query]=true
                    return true
                end
            end
            if not query.group then return nil,"group" end
            local ok,why=Q.checkQuery(query)
            if not ok then return nil,why end
            queries[n.query]=query
            return true
        end
        for _,child in ipairs(n.args) do
            local ok,why=walk(child)
            if not ok then return nil,why end
        end
        if RATE[n.op] and n.time~="elapsed" and not n.span and not n.run then
            -- of several group fields the place, else the time (area and plant: the time spent in that area)
            local by,at=group,nil
            if type(group)=="table" and #group>0 then
                for want=1,2 do
                    for i,g in ipairs(group) do
                        if not at and (want==1 and (g=="map" or g=="zone" or g=="subzone") or want==2 and Q.isTimeGroup(g)) then by,at=g,i end
                    end
                end
            end
            local place=by=="map" or by=="zone" or by=="subzone"
            if place or Q.isTimeGroup(by) then
                local query=place and {source="spans|next|zones|actor",group=by,measure={agg="sum",field="seconds"},range=n.range}
                    or {source="activity",group=by,range=n.range}
                if Q.checkQuery(query) then queries[n]=query; if at then parts[n]={at,#group} end end
            end
        end
        return true
    end
    local ok,why=walk(node)
    if not ok then return nil,why end
    return {unit=unit,queries=queries,node=node,defs=defs,parts=parts,wholes=wholes}
end

function Q.groupValues(plan,rows,range,scope,cache,chart)
    local maps,values={},{}
    cache=cache or {}
    if rows and #rows==0 then return values end
    for original,query in pairs(plan.queries) do
        local id=Q.serialize(query)
        if chart then id="chart:"..id end
        local map=cache[id]
        if not map then
            local result=Q.run(query,range,scope)
            map={values={},coverage=result.coverage,whole=result.value}
            for _,r in ipairs(result.rows or {}) do
                if chart or r.n~=0 then map.values[r.key]=r.value end
            end
            cache[id]=map
        end
        maps[original]=map
    end
    if not rows then return maps end -- collect the common time axis before evaluating series
    local key
    local function lookup(query)
        local map=maps[query]
        if not map then return nil,nil,true end
        if plan.wholes and plan.wholes[query] then return map.whole,map.coverage end
        local part=plan.parts and plan.parts[query]
        if part then
            local names={}
            for piece in (tostring(key).." · "):gmatch("(.-) · ") do names[#names+1]=piece end
            if #names~=part[2] then return nil,map.coverage end
            if not map.named then map.named={}; for k,v in pairs(map.values) do map.named[tostring(k)]=v end end
            return map.named[names[part[1]]],map.coverage
        end
        return map.values[key],map.coverage
    end
    for i,row in ipairs(rows) do
        key=row.key
        values[i]=evaluate(plan.node,plan.defs,range,scope,plan.unit,lookup,chart).value
    end
    return values
end
