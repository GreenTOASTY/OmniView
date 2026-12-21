local _,ns=...
-- R4-35 (owner 13.12.2026): building blocks for interactive components. A control is a piece of a free
-- surface with a name and a value. Filters, formulas, periods, the valuation of loot and the visibility of
-- pieces and components can refer to that value, on the same component or anywhere in the workspace.
--
-- piece: {type="control", control="switch"|"cycle"|"number"|"text"|"now", var=NAME, x,y,w,h, label?, value?,
--   options={{label,value?},...} (cycle, 2-12), min?,max?,step? (number), size?,color?,align?}
-- references in a definition:
--   filter value   [field, op, {"var":NAME}]            no value = the condition does not apply
--   formula        {"var":NAME, "unit"?}                 number
--                  {"switch":NAME, "cases":{VALUE:FORMULA,...}, "default":FORMULA}
--   period         {"since":NAME} · {"minutes"|"hours"|"days":{"var":NAME}}
--   loot valuation {"var":NAME} with option values vendor|auction|farm|none
-- References are replaced before anything is calculated, so queries, caches and charts only see plain values.
-- The player's values are saved with the workspace and never shared; a shared component brings start values.
local K={KINDS={"switch","cycle","number","text","now","stopwatch","fold"},MAX_OPTIONS=12,MAX_CASES=12}
ns.WorkspaceControls=K
local KIND={}
for _,k in ipairs(K.KINDS) do KIND[k]=true end
local SPANS={seconds=true,minutes=true,hours=true,days=true}

local function isNumber(v) return type(v)=="number" and v==v and math.abs(v)<=1e12 end
local function plain(v,max)
    return type(v)=="string" and #v<=max and not v:find("|",1,true) and not v:find("%c") and v or nil
end
function K.validName(name) return type(name)=="string" and #name<=32 and name:match("^[%a_][%w_%-]*$")~=nil end
function K.isVar(v)
    if type(v)~="table" or not K.validName(v.var) then return false end
    for k in pairs(v) do if k~="var" then return false end end
    return true
end
function K.isValuation(v) return K.isVar(v) end

-- R4-227 (owner 21.12.2026): buttons may look different: shape, colours, border, symbol, font and the look of their
-- states (active, under the mouse, pressed, unavailable). One "style" for every button of a piece; canvas.buttons is the
-- default of a whole surface. Symbols are drawn as vector figures, so they need no game texture.
K.ICONS={"play","pause","stop","record","menu","plus","minus","check","cross","up","down","left","right","reset","trash","dot","star"}
K.ICON={}
for _,n in ipairs(K.ICONS) do K.ICON[n]=true end
K.BUTTON_SHAPES={round=true,rect=true,pill=true,circle=true,none=true}
K.FONTS={text=true,head=true}
K.SHOW={text=true,icon=true,both=true}
K.LOOKS={"active","hover","pressed","disabled"}
-- what a piece may set as "display": how the control itself is laid out
K.DISPLAYS={switch={check=true,button=true},cycle={button=true,tabs=true},stopwatch={text=true,icons=true}}
local function hexColor(v) return ns.WorkspaceLayout and ns.WorkspaceLayout.hex(v) or (type(v)=="string" and v:match("^#%x%x%x%x%x%x$") and v:lower()) or nil end
local function wholeIn(v,lo,hi) return type(v)=="number" and v==math.floor(v) and v>=lo and v<=hi end
local function checkLook(look,where)
    if type(look)~="table" then return nil,where end
    local out={}
    for k,v in pairs(look) do
        if k=="fill" or k=="border" or k=="text" then
            out[k]=hexColor(v)
            if not out[k] then return nil,where.." "..k end
        elseif k=="icon" then
            if not K.ICON[v] then return nil,where.." icon" end
            out.icon=v
        else return nil,where.." "..tostring(k) end
    end
    return out
end
-- Returns the clean style or nil and a reason ("style fill" ...).
function K.checkStyle(st)
    if type(st)~="table" then return nil,"style" end
    local out={}
    for k,v in pairs(st) do
        if k=="shape" then if not K.BUTTON_SHAPES[v] then return nil,"style shape" end out.shape=v
        elseif k=="fill" or k=="border" or k=="text" then
            out[k]=hexColor(v)
            if not out[k] then return nil,"style "..k end
        elseif k=="borderWidth" then if not wholeIn(v,0,6) then return nil,"style borderWidth" end out.borderWidth=v
        elseif k=="radius" then if not wholeIn(v,0,24) then return nil,"style radius" end out.radius=v
        elseif k=="size" then if not wholeIn(v,6,48) then return nil,"style size" end out.size=v
        elseif k=="font" then if not K.FONTS[v] then return nil,"style font" end out.font=v
        elseif k=="outline" then if type(v)~="boolean" then return nil,"style outline" end out.outline=v
        elseif k=="icon" then if not K.ICON[v] then return nil,"style icon: "..table.concat(K.ICONS,"/") end out.icon=v
        elseif k=="show" then if not K.SHOW[v] then return nil,"style show" end out.show=v
        elseif k=="active" or k=="hover" or k=="pressed" or k=="disabled" then
            local look,why=checkLook(v,"style "..k)
            if not look then return nil,why end
            out[k]=look
        else return nil,"style "..tostring(k) end
    end
    return out
end
-- The look of one button in one state: base style, then the canvas default below it, then the state on top.
function K.look(style,fallback,state)
    local base={}
    for _,src in ipairs({fallback or {},style or {}}) do
        for k,v in pairs(src) do
            if type(v)~="table" then base[k]=v end
        end
    end
    for _,name in ipairs(K.LOOKS) do
        if state and state[name] then
            for k,v in pairs(fallback and fallback[name] or {}) do base[k]=v end
            for k,v in pairs(style and style[name] or {}) do base[k]=v end
        end
    end
    return base
end

-- Copies the checked keys of a control piece into c; err(why) for each fault.
function K.check(p,c,err)
    c.control=KIND[p.control] and p.control or nil
    if not c.control then err("control"); return end
    if not K.validName(p.var) then err("var") end
    c.var=p.var
    if p.label~=nil then c.label=plain(p.label,40); if not c.label then err("label") end end
    if p.options~=nil and p.control~="cycle" then err("options") end
    if (p.min~=nil or p.max~=nil or p.step~=nil) and p.control~="number" then err("min/max/step") end
    if (p.category~=nil or p.auto~=nil) and p.control~="stopwatch" then err("category/auto") end
    if p.style~=nil then
        local st,why=K.checkStyle(p.style)
        if st then c.style=st else err(why) end
    end
    if p.display~=nil then
        if not (K.DISPLAYS[p.control] and K.DISPLAYS[p.control][p.display]) then err("display") else c.display=p.display end
    end
    if p.control=="switch" then
        if p.value~=nil and type(p.value)~="boolean" then err("value") end
        c.value=p.value==true
    elseif p.control=="cycle" then
        c.options={}
        if type(p.options)~="table" or #p.options<2 or #p.options>K.MAX_OPTIONS then err("options") else
            local seen={}
            for i,o in ipairs(p.options) do
                local label=type(o)=="table" and plain(o.label,40)
                local v=type(o)=="table" and o.value
                local known=v==nil or isNumber(v) or type(v)=="boolean" or plain(v,100)~=nil
                local icon=type(o)=="table" and o.icon
                local extra=false
                for k in pairs(type(o)=="table" and o or {}) do if k~="label" and k~="value" and k~="icon" then extra=true end end
                if not label or label=="" or not known or seen[tostring(v)] or extra or (icon~=nil and not K.ICON[icon]) then err("option "..i) else
                    seen[tostring(v)]=true
                    c.options[i]={label=label,value=v,icon=icon}
                end
            end
            if p.value~=nil and not seen[tostring(p.value)] then err("value") end
        end
        c.value=p.value
        if c.value==nil and c.options[1] then c.value=c.options[1].value end
    elseif p.control=="number" then
        for _,k in ipairs({"min","max","step","value"}) do
            if p[k]~=nil and not isNumber(p[k]) then err(k) else c[k]=p[k] end
        end
        if c.min and c.max and c.min>=c.max or c.step and c.step<=0 then err("min/max/step") end
        c.value=c.value or c.min or 0
        if c.min and c.value<c.min or c.max and c.value>c.max then err("value") end
    elseif p.control=="text" then
        if p.value~=nil then c.value=plain(p.value,100); if not c.value then err("value") end end
    elseif p.control=="stopwatch" then
        -- R4-148 i: start, pause and stop right on the surface; its runs are spans of the source "intervals"
        if p.value~=nil then err("value") end
        local t,why=ns.WorkspaceSpec.timer({category=p.category,auto=p.auto})
        if not t then err(why or "auto") else c.category,c.auto=t.category,t.auto end
    elseif p.control=="fold" then
        -- R4-227: folds its own surface (canvas.collapse) down to the band of pieces that stay
        if p.value~=nil then err("value") end
    elseif p.value~=nil then err("value") end
end

-- Values -------------------------------------------------------------------------------------------------
-- The table the values belong to: the workspace, for a linked HUD element the workspace it came from.
function K.owner(ws)
    local S=ns.UI and ns.UI.Standalone
    if type(ws)=="table" and ws.link and S and S.hudLink then
        local _,linked=S.hudLink(ws)
        return linked or ws
    end
    return ws
end
local function pieceIn(def,name)
    for _,p in ipairs(type(def)=="table" and type(def.canvas)=="table" and def.canvas.items or {}) do
        if p.type=="control" and p.var==name then return p end
    end
end
-- The control with that name: on the component itself first, then anywhere in the workspace.
function K.find(ws,name,def)
    local p=pieceIn(def,name)
    if p then return p end
    for _,c in ipairs(K.list(ws)) do if c.var==name then return c end end
end
function K.list(ws)
    local out,seen={},{}
    local Spec=ns.WorkspaceSpec
    local function add(items)
        for _,it in ipairs(type(items)=="table" and items or {}) do
            local def=type(it)=="table" and type(it.ref)=="string" and Spec and Spec.get(it.ref)
            for _,p in ipairs(def and type(def.canvas)=="table" and def.canvas.items or {}) do
                if p.type=="control" and not seen[p.var] then seen[p.var]=true; out[#out+1]=p end
            end
        end
    end
    if type(ws)=="table" then
        add(ws.items)
        for _,page in ipairs(type(ws.pages)=="table" and ws.pages or {}) do add(page.items) end
    end
    return out
end
local function fits(p,v)
    if p.control=="switch" then return type(v)=="boolean" end
    if p.control=="number" then return isNumber(v) and (not p.min or v>=p.min) and (not p.max or v<=p.max) end
    if p.control=="text" then return plain(v,100)~=nil end
    if p.control=="now" then return isNumber(v) end
    for _,o in ipairs(p.options or {}) do if o.value==v then return true end end
    return false
end
local NONE="\1none" -- a chosen option without a value ("all")
-- A stopwatch belongs to its category: two components with the same category show the same run.
function K.watchKey(p) return "sw:"..(p.category or p.label or p.var or "") end
function K.watchCategory(p) return p.category or p.label or p.var end
function K.watchRun(p)
    local I=ns.WorkspaceIntervals
    return I and I.current(K.watchKey(p),true)
end
-- R4-227: the run a farm display shows: the one not stopped yet, else the last finished one. Nil before the first start.
function K.lastRun(p)
    local I=ns.WorkspaceIntervals
    if not I then return nil end
    return K.watchRun(p) or I.history(K.watchKey(p),1,true)[1]
end
-- which: "start" | "pause" | "resume" | "stop"
function K.watch(p,which)
    local I=ns.WorkspaceIntervals
    if not I then return false end
    local run=K.watchRun(p)
    if which=="start" then return run==nil and I.Start(K.watchKey(p),p.label,K.watchCategory(p),p.auto,nil,true)~=nil end
    if which=="pause" then return I.Pause(run) end
    if which=="resume" then return I.Resume(run) end
    if which=="stop" then return I.Stop(run) end
    return false
end
function K.get(ws,name,def)
    local owner=K.owner(ws)
    local p=K.find(owner,name,def)
    if not p then return nil end
    -- a stopwatch: the start of the run that is not stopped yet, so {"since":NAME} is this run
    if p.control=="stopwatch" then local run=K.watchRun(p); return run and run.start or nil end
    local own
    if type(owner)=="table" and type(owner.controls)=="table" then own=owner.controls[name] end
    if own==NONE and p.control=="cycle" then return nil end
    if own~=nil and fits(p,own) then return own end
    return p.value
end
function K.set(ws,p,value)
    local owner=K.owner(ws)
    if type(owner)~="table" or p.control=="stopwatch" then return nil end
    if value==nil and p.control=="cycle" then value=NONE
    elseif value~=nil and not fits(p,value) then return nil end
    owner.controls=type(owner.controls)=="table" and owner.controls or {}
    owner.controls[p.var]=value
    return value
end
local function now() return (time or os.time)() end
-- One click on a control. back: number minus. Returns true when something changed.
function K.press(ws,p,def,back)
    local v=K.get(ws,p.var,def)
    if p.control=="switch" then K.set(ws,p,not v)
    elseif p.control=="cycle" then
        local at=0
        for i,o in ipairs(p.options) do if o.value==v then at=i end end
        K.set(ws,p,p.options[at%#p.options+1].value)
    elseif p.control=="number" then
        local n=(v or 0)+(back and -1 or 1)*(p.step or 1)
        if p.min then n=math.max(p.min,n) end
        if p.max then n=math.min(p.max,n) end
        -- 0.1 steps must not drift
        K.set(ws,p,math.floor(n*1e6+0.5)/1e6)
    elseif p.control=="now" then K.set(ws,p,now())
    else return false end
    return true
end
function K.type(ws,p,value)
    if p.control=="number" then
        local n=tonumber((tostring(value):gsub(",",".")))
        if not n then return false end
        if p.min then n=math.max(p.min,n) end
        if p.max then n=math.min(p.max,n) end
        return K.set(ws,p,n)~=nil
    end
    return K.set(ws,p,(tostring(value):gsub("|","")))~=nil
end
function K.optionLabel(p,v)
    for _,o in ipairs(p.options or {}) do if o.value==v then return o.label end end
    return ""
end

-- References ---------------------------------------------------------------------------------------------
local needs=setmetatable({},{__mode="k"})
-- Names a definition refers to, or false. Definitions are replaced as a whole when they change.
function K.needs(def)
    if type(def)~="table" then return false end
    local known=needs[def]
    if known~=nil then return known end
    local names,any={},false
    local function walk(n,depth)
        if depth>24 then return end
        local name
        if n.type~="control" then
            name=type(n.var)=="string" and n.var or type(n.switch)=="string" and type(n.cases)=="table" and n.switch
                or type(n.since)=="string" and n.since or type(n.run)=="string" and n.run
        end
        if name and not names[name] then names[name]=true; any=true end
        for _,v in pairs(n) do if type(v)=="table" then walk(v,depth+1) end end
    end
    walk(def,0)
    local list=false
    if any then
        list={}
        for name in pairs(names) do list[#list+1]=name end
        table.sort(list)
    end
    needs[def]=list
    return list
end

local function number(v)
    if v==true then return 1 elseif v==false then return 0 end
    return tonumber(v)
end
local function substitute(n,value,key)
    if type(n)~="table" then return n end
    if n.type=="control" then return n end
    if key=="where" then
        local out={}
        for _,c in ipairs(n) do
            if type(c)=="table" and K.isVar(c[3]) then
                local v=value(c[3].var)
                if v~=nil and v~="" then out[#out+1]={c[1],c[2],v} end
            else out[#out+1]=c end
        end
        return out
    end
    if key=="valuation" and K.isVar(n) then
        local known=ns.WorkspaceCanvas and ns.WorkspaceCanvas.valuationIds()[value(n.var)]
        return known and ns.WorkspaceSpec.copy(known.rule) or nil
    end
    if type(n.since)=="string" then
        local at=number(value(n.since,true))
        return at and {from=math.floor(at)} or {last="all"}
    end
    -- R4-227: {"run":NAME} = the current or last run of a stopwatch. As a period its start to its end (now while it is
    -- not stopped); as a span set and on per_hour only its running parts, pauses left out. No run yet: nothing at all.
    if type(n.run)=="string" then
        local run=value(n.run,"run")
        local set={source="intervals",where={{"id","eq",run and run.id or -1}}}
        if ns.WorkspaceQuery.isRate(n.op) then
            local out={}
            for k,v in pairs(n) do if k~="run" then out[k]=type(v)=="table" and substitute(v,value,k) or v end end
            out.span={of={set}}
            return out
        end
        if key~="range" then return set end
        if not run then return {from=2,to=1} end
        return {from=run.start,to=run.stop or (run.state=="paused" and run.segs[#run.segs][2]) or nil}
    end
    if type(n.var)=="string" then return {const=number(value(n.var)) or 0,unit=n.unit} end
    if type(n.switch)=="string" and type(n.cases)=="table" then
        local v=value(n.switch)
        return substitute(v~=nil and n.cases[tostring(v)] or n.default,value)
    end
    local out={}
    for k,v in pairs(n) do
        if SPANS[k] and K.isVar(v) then out[k]=math.max(1,math.floor(number(value(v.var)) or 1))
        elseif type(v)=="table" then out[k]=substitute(v,value,k)
        else out[k]=v end
    end
    return out
end
-- The definition with the current values put in. The same values give the same table, so displays that
-- compare definitions do not rebuild.
local ready=setmetatable({},{__mode="k"})
-- R4-218 (owner 20.12.2026: "reset buttons ... sauber funktionieren"): a "now" button starts a new count. Times are
-- whole seconds, so counting begins with the second after the click: what happened just before it never stays in the
-- number. A stopwatch keeps the second of its start.
local function startOf(ws,def,name,v)
    if type(v)~="number" then return v end
    local p=K.find(K.owner(ws),name,def)
    return p and p.control=="now" and v+1 or v
end
function K.resolve(def,ws)
    local names=K.needs(def)
    if not names then return def end
    local values,sig={},{}
    local runs={}
    for i,name in ipairs(names) do
        local v=K.get(ws,name,def)
        values[name]=v
        sig[i]=type(v)..":"..tostring(v)
        -- R4-227: a stopwatch's run changes with start, pause, resume and stop
        local p=K.find(K.owner(ws),name,def)
        if p and p.control=="stopwatch" then
            local run=K.lastRun(p)
            runs[name]=run
            sig[i]=sig[i]..":"..(run and run.id..run.state..#(run.segs or {}) or "-")
        end
    end
    sig=table.concat(sig,"\1")
    local cache=ready[def]
    if not cache or cache.count>=24 then cache={count=0}; ready[def]=cache end
    local out=cache[sig]
    if not out then
        out=substitute(def,function(name,since)
            if since=="run" then return runs[name] end
            return since and startOf(ws,def,name,values[name]) or values[name]
        end)
        cache[sig]=out
        cache.count=cache.count+1
    end
    return out
end
-- What a definition refers to but no control provides (shown to the player instead of a silent zero).
function K.missing(def,ws)
    local owner=K.owner(ws)
    for _,name in ipairs(K.needs(def) or {}) do if not K.find(owner,name,def) then return name end end
end

-- R4-218: a button nothing listens to looks broken. Names used anywhere in a definition, conditions included.
local function uses(def,name)
    for _,n in ipairs(K.needs(def) or {}) do if n==name then return true end end
    local function walk(n,depth)
        if depth>24 then return false end
        if n.type~="control" and n.variable==name then return true end
        for _,v in pairs(n) do if type(v)=="table" and walk(v,depth+1) then return true end end
        return false
    end
    return type(def)=="table" and walk(def,0)
end
-- The first "now" button of def that neither its own component, the ones given in more nor the workspace use.
function K.idle(def,ws,more)
    for _,p in ipairs(type(def)=="table" and type(def.canvas)=="table" and def.canvas.items or {}) do
        if p.type=="control" and p.control=="now" then
            local used=uses(def,p.var)
            for _,q in ipairs(def.canvas.items) do used=used or q.type=="live" end
            for _,d in ipairs(more or {}) do used=used or uses(d,p.var) end
            local Spec,owner=ns.WorkspaceSpec,K.owner(ws)
            local function items(list)
                for _,it in ipairs(type(list)=="table" and list or {}) do
                    if type(it)=="table" and type(it.ref)=="string" and uses(Spec.get(it.ref),p.var) then used=true end
                end
            end
            if not used and type(owner)=="table" then
                items(owner.items)
                for _,page in ipairs(type(owner.pages)=="table" and owner.pages or {}) do items(page.items) end
            end
            if not used then return p end
        end
    end
end
-- Makes the numbers of a component count from the click: every query without a period of its own (all: also the
-- others). States ("latest", what is true now) stay as they are. Returns how many queries changed.
function K.linkReset(def,name,all)
    local changed=0
    local function walk(n,depth)
        if depth>24 then return end
        if type(n.source)=="string" and n.type~="control" then
            local m=type(n.measure)=="table" and n.measure or {}
            local r=n.range
            local state=m.agg=="latest" or m.clock~=nil
            for _,c in ipairs(type(n.where)=="table" and n.where or {}) do if type(c)=="table" and c[1]=="current" then state=true end end
            if not state and (all or r==nil or type(r)=="table" and r.last=="all") then n.range={since=name}; changed=changed+1 end
        end
        for k,v in pairs(n) do if type(v)=="table" and k~="range" and k~="where" then walk(v,depth+1) end end
    end
    walk(def,0)
    return changed
end

-- Names for menus: {piece, name}; only the kinds asked for.
function K.choices(ws,kinds)
    local out={}
    for _,p in ipairs(K.list(K.owner(ws))) do
        if not kinds or kinds[p.control] then
            out[#out+1]={p,(p.label and p.label~="" and p.label.." · " or "")..p.var}
        end
    end
    return out
end
-- Period choices of the creator as one string: "since:NAME", "minutes:NAME"
function K.range(id)
    local kind,name=tostring(id):match("^(%l+):(.+)$")
    if not K.validName(name) then return nil end
    if kind=="since" then return {since=name} end
    if SPANS[kind] then return {[kind]={var=name}} end
end

function K.describe()
    return [=[## Controls (canvas pieces)
{type:"control", control:KIND, var:NAME, x,y,w,h, label, ...}. Their values drive filters, formulas, periods, loot valuation and visibility of this and every other component in the workspace using the same NAME; NAME: letter or _, then letters, digits, _ -, max 32; one control per name.
- switch: value:false (tick box, true/false)
- cycle: options:[{label:"All"},{label:"Vendor",value:"vendor"}] 2-12, value (a click steps; no value = no restriction)
- number: value:10, min, max, step (minus, value, plus; click to type)
- text: value (note, search word)
- now: label:"Reset" (a click starts a new count; works ONLY on queries with "range":{"since":NAME}, so give that range to every query it resets)
- stopwatch: label, category, auto (as "timer") = running time with Start, Pause/Resume, Stop on the surface, no extra "timer" component. Runs are spans of source "intervals" with that category (default label, else NAME; same character and category = same run). {"run":NAME} = its current run, after Stop the last one (frozen), before the first start nothing: "range":{"run":NAME} (start to now, pause or stop), "span":{"of":[{"run":NAME}]} (running parts only, pauses out), {"op":"rate","run":NAME,"args":[F,{"var":"pace"}]} (per pace seconds of running time). Use run for session trackers.
- fold: folds its own surface (needs canvas "collapse"; with "keep" the bar stays). Default icon menu.
"display": switch "button" (toggle button, active when on), cycle "tabs" (every option a tab, chosen one active; option "icon"), stopwatch "icons" ([play/pause] clock [stop]). "style":{STYLE} on any control (see canvas "buttons").
Use: filter ["zone","eq",{"var":NAME}] (any op but in; empty = condition dropped). Formula {"var":NAME} (number, switch 1/0) or {"switch":NAME,"cases":{"vendor":F,"auction":F},"default":F} (one unit; switch cases "true"/"false"). Period of a query, rate or component {"since":NAME} (from the stored time; all before the first click) or {"seconds":{"var":NAME}} (minutes, hours, days too). Loot "valuation":{"var":NAME} with vendor/auction/farm/none. "visible":{"variable":NAME} or {"variable":NAME,"equals":V} on a component or any piece: a switch plus pieces with that condition = a collapsible section.]=]
end
