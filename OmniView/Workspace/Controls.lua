local _,ns=...
-- R4-35 (owner 13.12.2026): building blocks for interactive components. A control is a piece of a free
-- surface with a name and a value. Filters, formulas, periods, the valuation of loot and the visibility of
-- pieces and components can refer to that value, on the same component or anywhere in the workspace.
--
-- piece: {type="control", control="switch"|"cycle"|"number"|"text"|"now", var=NAME, x,y,w,h, label?, value?,
--   options={{label,value?},...} (cycle, 2-16), min?,max?,step? (number), size?,color?,align?}
-- references in a definition:
--   filter value   [field, op, {"var":NAME}]            no value = the condition does not apply
--   formula        {"var":NAME, "unit"?}                 number
--                  {"switch":NAME, "cases":{VALUE:FORMULA,...}, "default":FORMULA}
--   period         {"since":NAME} · {"minutes"|"hours"|"days":{"var":NAME}}
--   loot valuation {"var":NAME} with option values vendor|auction|farm|none
-- References are replaced before anything is calculated, so queries, caches and charts only see plain values.
-- The player's values are saved with the workspace and never shared; a shared component brings start values.
local K={KINDS={"switch","cycle","number","text","now","stopwatch","fold","button","select","time"},MAX_OPTIONS=16,MAX_CASES=16,MAX_ACTIONS=8}
ns.WorkspaceControls=K
local KIND={}
for _,k in ipairs(K.KINDS) do KIND[k]=true end
local SPANS={seconds=true,minutes=true,hours=true,days=true}

local function isNumber(v) return type(v)=="number" and v==v and math.abs(v)<=1e12 end
local function plain(v,max)
    return type(v)=="string" and #v<=max and not v:find("|",1,true) and not v:find("[\1-\31]") and v or nil
end
function K.validName(name) return type(name)=="string" and #name<=32 and name:match("^[%a_][%w_%-]*$")~=nil end
function K.isVar(v)
    if type(v)~="table" or not K.validName(v.var) then return false end
    for k in pairs(v) do if k~="var" then return false end end
    return true
end
-- R4-217: {"var":"me"} in a filter = the own character of the row, without a control. A control of that name goes first.
K.ME="me"
function K.isValuation(v) return K.isVar(v) end

-- R4-227 (owner 21.12.2026): buttons may look different: shape, colours, border, symbol, font and the look of their
-- states (active, under the mouse, pressed, unavailable). One "style" for every button of a piece; canvas.buttons is the
-- default of a whole surface. Symbols are drawn as vector figures, so they need no game texture.
K.ICONS={"play","pause","stop","record","menu","plus","minus","check","cross","up","down","left","right","reset","trash","dot","star"}
K.ICON={}
for _,n in ipairs(K.ICONS) do K.ICON[n]=true end
K.BUTTON_SHAPES={round=true,rect=true,pill=true,circle=true,none=true}
K.FONTS={text=true,head=true,quest=true,fight=true}
K.FONT_ORDER={"text","head","quest","fight"}
K.SHOW={text=true,icon=true,both=true}
K.LOOKS={"active","hover","pressed","disabled"}
-- what a piece may set as "display": how the control itself is laid out
K.DISPLAYS={switch={check=true,button=true},cycle={button=true,tabs=true},stopwatch={text=true,icons=true},select={slot=true}}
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
    if type(st.states)=="table" then
        -- R4-270: the looks of the states written into a group of their own
        local flat={}
        for k,v in pairs(st) do if k~="states" then flat[k]=v end end
        for k,v in pairs(st.states) do
            k=(k=="selected" or k=="on") and "active" or k
            if k~="normal" and k~="default" and flat[k]==nil then flat[k]=v end
        end
        st=flat
    end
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
        elseif k=="icon" then if not (K.ICON[v] or ns.WorkspaceLayout.isIcon(v)) then return nil,"style icon: "..table.concat(K.ICONS,"/").." or a symbol" end out.icon=v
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
    -- R4-291: starting a new count may ask first, too
    if p.control=="now" and p.confirm~=nil then c.confirm=plain(p.confirm,80); if not c.confirm or c.confirm=="" then err("confirm") end end
    if (p.actions~=nil or p.confirm~=nil and p.control~="now" or p.active~=nil or p.enabled~=nil) and p.control~="button" then err("actions/confirm/active/enabled") end
    if (p.span~=nil or p.empty~=nil or p.query~=nil) and p.control~="select" then err("span/empty/query") end
    if p.onStop~=nil and p.control~="stopwatch" then err("onStop") end
    if p.countdown~=nil then
        -- R4-279: seconds this stopwatch counts down from
        if p.control~="stopwatch" or not wholeIn(p.countdown,5,86400) then err("countdown 5-86400 seconds (stopwatch)") else c.countdown=p.countdown end
    end
    if p["repeat"]~=nil then
        -- R4-282: the countdown starts over by itself
        if type(p["repeat"])~="boolean" or p["repeat"] and p.countdown==nil then err("repeat (true, with countdown)") else c["repeat"]=p["repeat"] or nil end
    end
    if p.onDrop~=nil and p.display~="slot" then err("onDrop needs display slot") end
    if (p.range~=nil or p.window~=nil or p.speed~=nil) and p.control~="time" then err("range/window/speed") end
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
                if not label or label=="" or not known or seen[tostring(v)] or extra or (icon~=nil and not (K.ICON[icon] or ns.WorkspaceLayout.isIcon(icon))) then err("option "..i) else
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
        -- R4-230 Block 39: actions right after Stop (keep the run's earnings, count, reset …)
        if p.onStop~=nil then
            local list,why2=K.checkActions(p.onStop)
            if not list then err("onStop "..tostring(why2))
            else
                for _,a in ipairs(list) do
                    if a.watch then err("onStop without watch") elseif K.wholeList(a) then err("onStop forget: item, spell or text") end
                end
                c.onStop=list
            end
        end
    elseif p.control=="fold" then
        -- R4-227: folds its own surface (canvas.collapse) down to the band of pieces that stay
        if p.value~=nil then err("value") end
    elseif p.control=="button" then
        -- R4-230 Block 36: a button with its own actions
        if p.value~=nil then err("value") end
        local list,why=K.checkActions(p.actions)
        if list then c.actions=list else err(why) end
        if p.confirm~=nil then c.confirm=plain(p.confirm,80); if not c.confirm or c.confirm=="" then err("confirm") end end
        -- R4-272: emptying a whole list always asks first
        for _,a in ipairs(list or {}) do
            if K.wholeList(a) and a.done~=true and p.confirm==nil then
                local de=ns.Locale and ns.Locale.lang and ns.Locale.lang()=="de"
                c.confirm=(de and "Alle Einträge löschen: " or "Delete all entries: ")..(K.isVar(a.forget) and a.forget.var or a.forget).."?"
            end
        end
        for _,key in ipairs({"active","enabled"}) do
            if p[key]~=nil then
                local ok,reason=ns.WorkspaceConditions.check(p[key])
                if ok then c[key]=ns.WorkspaceSpec.copy(p[key]) else err(key.." "..tostring(reason)) end
            end
        end
    elseif p.control=="time" then
        -- R4-230a: a place in a period, dragged or played: {"run":NAME} = from its start (or the last "window" seconds) to there
        if p.value~=nil and not (isNumber(p.value) and p.value>=0 and p.value<=1000) then err("value 0-1000") else c.value=p.value or 1000 end
        local ok,why=ns.WorkspaceQuery.checkRange(p.range)
        local r=type(p.range)=="table" and p.range or {}
        local tied=r.since or r.run
        for _,v in pairs(r) do tied=tied or type(v)=="table" end
        if not ok or tied then err(ok and "range without a control" or tostring(why)) else c.range=p.range and ns.WorkspaceSpec.copy(p.range) or nil end
        if p.window~=nil then if wholeIn(p.window,1,31622400) then c.window=p.window else err("window: seconds") end end
        if p.speed~=nil then if wholeIn(p.speed,5,600) then c.speed=p.speed else err("speed 5-600 (seconds for the whole period)") end end
    elseif p.control=="select" then
        -- R4-230 Block 37: the key a table row click publishes, shown with a clear button
        if p.value~=nil then err("value") end
        if p.empty~=nil then if p.empty~="all" and p.empty~="none" then err("empty: all/none") else c.empty=p.empty end end
        if p.unit~=nil then
            if not (ns.WorkspaceSpec.UNITS and ns.WorkspaceSpec.UNITS[p.unit]) then err("unit") else c.unit=p.unit end
        end
        -- R4-241: a square the player drags an item or an ability into; everything that reads this name follows it
        if p.display=="slot" then
            if p.unit~="item" and p.unit~="spell" then err("slot: unit item or spell") end
            c.empty=c.empty or "none"
            if p.onDrop~=nil then
                local list,why=K.checkActions(p.onDrop)
                if list then c.onDrop=list else err("onDrop "..tostring(why)) end
                for _,a in ipairs(list or {}) do if K.wholeList(a) then err("onDrop forget: item, spell or text") end end
            end
        end
        -- R4-270: a drop-down list of its own: the groups of a query, or a few fixed rows are a "cycle"
        if p.query~=nil then
            local ok,why=ns.WorkspaceQuery.checkQuery(p.query)
            if not ok then err("query "..tostring(why))
            elseif type(p.query.group)~="string" then err("query: one group field")
            elseif p.display=="slot" then err("query: not with display slot")
            else c.query=ns.WorkspaceSpec.copy(p.query) end
        end
        if p.span~=nil then
            local sp=p.span
            local src=type(sp)=="table" and ns.WorkspaceProvider.sources[sp.source]
            local f=src and src.fields or {}
            local only=type(sp)=="table"
            for k in pairs(only and sp or {}) do if k~="source" and k~="field" then only=false end end
            if not (only and src and f.start and (f.seconds or f.total) and type(sp.field)=="string" and f[sp.field]) then
                err("span: {source with start and seconds, field}")
            else c.span={source=sp.source,field=sp.field} end
        end
    elseif p.value~=nil then
        -- R4-273: a "now" button may name the period that counts before its first click (default: all time)
        if p.control=="now" and type(p.value)=="string" and ns.WorkspaceQuery.LAST[p.value] then c.value=p.value~="all" and p.value or nil
        else err("value") end
    end
end
-- R4-274: the list of an own entry may be the one a control stands at: {"record":{"var":NAME}}
local function listName(v) if K.isVar(v) then return {var=v.var} end return plain(v,40) end
-- {"forget":LIST} alone takes every entry out of that list
function K.wholeList(a) return a.forget~=nil and a.text==nil and a.item==nil and a.spell==nil end

-- R4-230 Block 36 (owner 21.12.2026: "anständig frei konfigurierbare Schaltflächen"): what a button does, in order.
-- Every action changes only values of this workspace, a stopwatch run or the fold of its own surface; nothing in the
-- game. Targets are controls by name, on this component or anywhere in the workspace.
--   {"set":NAME,"value":V}      give a switch, choice, number or text this value (choice: one of its option values);
--                               V {"var":X} = what control X holds now, {"var":"me"} = the own character
--   {"add":NAME,"by":N}         count a number up or down (default 1), inside its min and max
--   {"toggle":NAME}             switch on/off
--   {"next":NAME,"by":-1|1}     the next or previous option of a choice, or row of the list that sets a selection
--   {"reset":NAME}              a "now" control starts a new count; any other control returns to its start value
--   {"watch":NAME,"do":D}       stopwatch: start, pause, resume, stop, toggle (start/pause/resume), restart (stop and start)
--   {"fold":"toggle"|"open"|"close"}   its own surface (needs canvas collapse)
K.WATCH_DO={start=true,pause=true,resume=true,stop=true,toggle=true,restart=true}
K.FOLD_DO={toggle=true,open=true,close=true}
K.ENTRY_DO={done=true,undone=true,toggle=true,delete=true,update=true}
local function only(a,...)
    local allowed={}
    for _,k in ipairs({...}) do allowed[k]=true end
    for k in pairs(a) do if not allowed[k] then return false end end
    return true
end
function K.checkActions(list)
    if type(list)~="table" or #list<1 or #list>K.MAX_ACTIONS then return nil,"actions 1-"..K.MAX_ACTIONS end
    for k in pairs(list) do if type(k)~="number" or k<1 or k>#list then return nil,"actions" end end
    local out={}
    for i,a in ipairs(list) do
        local bad="action "..i
        if type(a)~="table" then return nil,bad end
        local c
        if a.set~=nil then
            local v=a.value
            if not (K.validName(a.set) and only(a,"set","value")) or not (v==nil or isNumber(v) or type(v)=="boolean" or plain(v,100)~=nil or K.isVar(v)) then return nil,bad.." set" end
            c={set=a.set,value=K.isVar(v) and {var=v.var} or v}
        elseif a.add~=nil then
            if not (K.validName(a.add) and only(a,"add","by")) or (a.by~=nil and not isNumber(a.by)) then return nil,bad.." add" end
            c={add=a.add,by=a.by or 1}
        elseif a.toggle~=nil then
            if not (K.validName(a.toggle) and only(a,"toggle")) then return nil,bad.." toggle" end
            c={toggle=a.toggle}
        elseif a.next~=nil then
            if not (K.validName(a.next) and only(a,"next","by")) or (a.by~=nil and a.by~=1 and a.by~=-1) then return nil,bad.." next" end
            c={next=a.next,by=a.by or 1}
        elseif a.reset~=nil then
            if not (K.validName(a.reset) and only(a,"reset")) then return nil,bad.." reset" end
            c={reset=a.reset}
        elseif a.watch~=nil then
            if not (K.validName(a.watch) and only(a,"watch","do") and K.WATCH_DO[a["do"]]) then return nil,bad.." watch: do start/pause/resume/stop/toggle/restart" end
            c={watch=a.watch,["do"]=a["do"]}
        elseif a.fold~=nil then
            if not (K.FOLD_DO[a.fold] and only(a,"fold")) then return nil,bad.." fold" end
            c={fold=a.fold}
        elseif a.record~=nil then
            -- R4-230 Block 39: a new own entry; "value" is a formula worked out at the click and then kept
            local list=listName(a.record)
            if not (list and list~="" and only(a,"record","text","value","done","goal","count","item","spell","replace")) then return nil,bad.." record" end
            for _,k in ipairs({"item","spell"}) do if a[k]~=nil and not (K.isVar(a[k]) or wholeIn(a[k],1,1e9)) then return nil,bad.." record "..k end end
            if a.replace~=nil and type(a.replace)~="boolean" then return nil,bad.." record replace" end
            if a.text~=nil and not (plain(a.text,200) or K.isVar(a.text)) then return nil,bad.." record text" end
            if a.done~=nil and type(a.done)~="boolean" then return nil,bad.." record done" end
            if a.value~=nil then
                local u,why=ns.WorkspaceQuery.check(a.value)
                if not u then return nil,bad.." record value "..tostring(why) end
            end
            -- R4-230b: a goal and what counts towards it from now on
            -- R4-281: without count, a goal of an item is reached once so many are in bags and bank
            -- R4-321: a goal alone is only a number wanted ("5 x cloth"), ticked by hand
            if a.goal==nil and a.count~=nil or a.goal~=nil and not (K.isVar(a.goal) or isNumber(a.goal) and a.goal>0) then return nil,bad.." record: count needs a goal above 0" end
            if a.count~=nil then
                local u,why=ns.WorkspaceQuery.check(a.count)
                if not u then return nil,bad.." record count "..tostring(why) end
            end
            c={record=list,text=K.isVar(a.text) and {var=a.text.var} or a.text,value=a.value~=nil and ns.WorkspaceSpec.copy(a.value) or nil,done=a.done,
                goal=K.isVar(a.goal) and {var=a.goal.var} or a.goal,count=a.count~=nil and ns.WorkspaceSpec.copy(a.count) or nil,replace=a.replace or nil,
                item=K.isVar(a.item) and {var=a.item.var} or a.item,spell=K.isVar(a.spell) and {var=a.spell.var} or a.spell}
        elseif a.forget~=nil then
            -- R4-238: takes the entry about this item, ability or text out of a list again
            local list=listName(a.forget)
            if not (list and list~="" and only(a,"forget","text","item","spell","range","all","done") and (a.done==nil or type(a.done)=="boolean")) then return nil,bad.." forget" end
            for _,k in ipairs({"item","spell"}) do if a[k]~=nil and not (K.isVar(a[k]) or wholeIn(a[k],1,1e9)) then return nil,bad.." forget "..k end end
            if a.text~=nil and not (plain(a.text,200) or K.isVar(a.text)) then return nil,bad.." forget text" end
            if a.range~=nil and (type(a.range)~="table" or type(a.range.last)=="table" or not ns.WorkspaceQuery.checkRange(a.range)) then return nil,bad.." forget range" end
            c={forget=list,done=a.done,range=a.range and ns.WorkspaceSpec.copy(a.range) or nil,text=K.isVar(a.text) and {var=a.text.var} or a.text,item=K.isVar(a.item) and {var=a.item.var} or a.item,spell=K.isVar(a.spell) and {var=a.spell.var} or a.spell}
        elseif a.entry~=nil then
            -- the entry chosen in a "select" control (or its number): done, undone, toggle, delete, update
            if not (K.validName(a.entry) and only(a,"entry","do","text","value") and K.ENTRY_DO[a["do"]]) then return nil,bad.." entry: do done/undone/toggle/delete/update" end
            if a.text~=nil and not (plain(a.text,200) or K.isVar(a.text)) then return nil,bad.." entry text" end
            if a.value~=nil then
                local u,why=ns.WorkspaceQuery.check(a.value)
                if not u then return nil,bad.." entry value "..tostring(why) end
            end
            c={entry=a.entry,["do"]=a["do"],text=K.isVar(a.text) and {var=a.text.var} or a.text,value=a.value~=nil and ns.WorkspaceSpec.copy(a.value) or nil}
        else return nil,bad end
        out[i]=c
    end
    return out
end
-- Targets that must exist on the same surface or be checked in the workspace; kinds a target must have.
local NEEDS={set={switch=true,cycle=true,number=true,text=true,select=true,time=true},add={number=true},toggle={switch=true},next={cycle=true,select=true},
    reset={switch=true,cycle=true,number=true,text=true,now=true,select=true,time=true},watch={stopwatch=true},entry={select=true}}
function K.actionTarget(a)
    for key in pairs(NEEDS) do if a[key]~=nil then return a[key],key end end
end
function K.actionFits(a,target)
    local _,key=K.actionTarget(a)
    if not key then return true end
    if not (target and NEEDS[key][target.control]) then return false end
    if key=="set" and a.value~=nil and not K.isVar(a.value) and not (function()
        if target.control=="switch" then return type(a.value)=="boolean" end
        if target.control=="number" then return isNumber(a.value) end
        if target.control=="time" then return isNumber(a.value) and a.value>=0 and a.value<=1000 end
        if target.control=="text" then return type(a.value)=="string" end
        if target.control=="select" then return isNumber(a.value) or type(a.value)=="string" end
        for _,o in ipairs(target.options or {}) do if o.value==a.value then return true end end
        return false end)() then return false end
    return true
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
    if p.control=="time" then return isNumber(v) and v>=0 and v<=1000 end
    if p.control=="select" then return isNumber(v) or plain(v,100)~=nil end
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
    if which=="start" then return run==nil and I.Start(K.watchKey(p),p.label,K.watchCategory(p),p.auto,nil,true,p.countdown,p["repeat"])~=nil end
    if which=="pause" then return I.Pause(run) end
    -- "go on" on a stopwatch that does not run yet starts it
    if which=="resume" then if run==nil then return K.watch(p,"start") end return I.Resume(run) end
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
    if p.control=="now" then return nil end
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
-- What the key chosen in a table is called there: its own row name, else the word for a value of that field.
function K.pickName(def,p,value,lang)
    if p.query then return ns.WorkspaceProvider.keyLabel(p.query.group,value,lang,p.query.source) end
    for _,it in ipairs(type(def)=="table" and type(def.canvas)=="table" and def.canvas.items or {}) do
        local q=it.select==p.var and it.query
        if q then
            for _,row in ipairs(type(q.list)=="table" and q.list.rows or {}) do
                if tostring(row[1])==tostring(value) then return row[2] or tostring(value) end
            end
            return ns.WorkspaceProvider.keyLabel(q.group,value,lang,q.source)
        end
    end
    return tostring(value)
end
-- R4-270: the rows of a drop-down list ({key, value}), with the controls its own query names put in. Without a period of
-- its own it offers everything ever recorded: a list to choose from must not be empty after a fresh start.
function K.pickRows(ws,p,def,env)
    local out={}
    if not p.query then return out end
    local q=K.frozen(ws,def,{query=p.query}).query
    local res=ns.WorkspaceQuery.run(q,q.range or {last="all"},env and env.scope)
    for _,r in ipairs(res and res.rows or {}) do if r.key~=nil and tostring(r.key)~="" then out[#out+1]=r end end
    return out
end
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
-- R4-230: runs the actions of a button. fold(mode) folds the button's own surface. Returns true when anything
-- changed; actions whose target is missing or of another kind are skipped.
-- An action's formula with the controls of the element put in as they are now.
function K.frozen(ws,def,formula)
    local items={}
    for _,it in ipairs(type(def)=="table" and type(def.canvas)=="table" and def.canvas.items or {}) do
        if it.type=="control" then items[#items+1]=it end
    end
    items[#items+1]={type="value",formula=formula}
    local temp={id=def and def.id,defs=def and def.defs,canvas={items=items}}
    local done=K.resolve(temp,ws)
    return done.canvas.items[#items].formula
end
-- Its value now (a snapshot).
function K.valueNow(ws,def,formula,env)
    local f=K.frozen(ws,def,formula)
    local res=ns.WorkspaceQuery.evaluate(f,def and def.defs,env and env.range or {last="all"},env and env.scope)
    return res and res.value
end
local function textOf(ws,def,t)
    if K.isVar(t) then local v=K.get(ws,t.var,def); return v~=nil and tostring(v) or "" end
    return t
end
-- The list an action means. A control that stands at "all" names none: a new entry then goes to a list with the
-- control's own name, so a text that was typed is never lost; nothing is deleted there.
local function listOf(ws,def,v,new)
    if not K.isVar(v) then return v end
    local chosen=K.get(ws,v.var,def)
    if chosen==true or chosen==false or chosen=="" then chosen=nil end
    if chosen~=nil then return tostring(chosen):sub(1,40) end
    local p=new and K.find(K.owner(ws),v.var,def)
    return new and (p and p.label and p.label~="" and p.label or v.var) or nil
end
-- R4-238: the item or ability of an entry; nil when it is to come from a control that holds none
local function about(ws,def,a)
    local out={}
    for _,k in ipairs({"item","spell"}) do
        local v=a[k]
        if K.isVar(v) then v=tonumber(K.get(ws,v.var,def)); if not v or v<=0 then return nil end end
        out[k]=v
    end
    return out
end
function K.act(ws,p,def,fold,env,depth)
    local owner=K.owner(ws)
    local changed=false
    local O=ns.WorkspaceOwnEntries
    for _,a in ipairs((depth or 0)<=2 and p.actions or {}) do
        local name=K.actionTarget(a)
        local target=name and K.find(owner,name,def)
        if a.fold then
            if fold and fold(a.fold) then changed=true end
        elseif (a.record or a.forget) and O and not about(ws,def,a) then
            -- nothing chosen yet: no entry about nothing
        elseif a.forget then
            local list=listOf(ws,def,a.forget)
            if O and list and O.forget(list,textOf(ws,def,a.text) or "",about(ws,def,a),a.range and (ns.WorkspaceQuery.resolveRange(a.range)) or nil,K.wholeList(a),a.done) then changed=true end
        elseif a.record then
            local value=a.value and K.valueNow(ws,def,a.value,env)
            local goal=a.goal
            if K.isVar(goal) then goal=tonumber(K.get(ws,goal.var,def)) end
            goal=goal and {goal=goal,count=a.count and ns.WorkspaceSpec.copy(K.frozen(ws,def,a.count)) or nil,actor=env and env.scope and env.scope.actor or nil}
            if O and O.add(listOf(ws,def,a.record,true),textOf(ws,def,a.text) or "",value,a.done,nil,goal or nil,about(ws,def,a),a.replace) then changed=true end
        elseif a.entry and target and target.control=="select" then
            local id=K.get(ws,a.entry,def)
            if O and type(id)=="number" and O.find(id) then
                local d=a["do"]
                if d=="delete" then O.delete(id); K.set(ws,target,nil)
                elseif d=="toggle" then O.update(id,{toggle=true})
                elseif d=="done" or d=="undone" then O.update(id,{done=d=="done"})
                else O.update(id,{text=a.text~=nil and textOf(ws,def,a.text) or nil,value=a.value and K.valueNow(ws,def,a.value,env) or nil}) end
                changed=true
            end
        elseif target and K.actionFits(a,target) then
            local v=K.get(ws,name,def)
            if a.set~=nil then
                local to=a.value
                if K.isVar(to) then
                    -- R4-270: what another control holds now; "me" is the own character, a list of characters needs its number
                    local s=ns.WorkspaceProvider.state
                    if to.var==K.ME and not K.find(K.owner(ws),K.ME,def) then
                        if target.query and target.query.group=="actor" then to=s and ns.WorkspaceProvider.character(s.actor)
                        else to=s and s.own[s.actor] end
                    else to=K.get(ws,to.var,def) end
                    if target.control=="text" and to~=nil then to=tostring(to) end
                end
                changed=K.set(ws,target,to)~=nil or to==nil or changed
            elseif a.add then
                local n=(tonumber(v) or 0)+a.by
                if target.min then n=math.max(target.min,n) end
                if target.max then n=math.min(target.max,n) end
                changed=K.set(ws,target,math.floor(n*1e6+0.5)/1e6)~=nil or changed
            elseif a.toggle then changed=K.set(ws,target,not v)~=nil or changed
            elseif a.next and target.control=="select" then
                -- R4-239: the row before or after the chosen one in the list that sets this selection
                local C=ns.WorkspaceCanvas
                local function step(rows)
                    local at=0
                    for n,row in ipairs(rows) do if row.key==v then at=n end end
                    if #rows>0 then K.set(ws,target,rows[at==0 and (a.by>0 and 1 or #rows) or (at-1+a.by)%#rows+1].key); changed=true end
                end
                local shown=K.resolve(def,ws) or def
                if target.query then step(K.pickRows(ws,target,def,env)) end
                for i,p in ipairs(not target.query and shown.canvas and shown.canvas.items or {}) do
                    if p.type=="table" and p.select==name then
                        step((C.tableRows(p,{ref=def.id},i,env and env.range,env and env.scope,shown.defs)))
                        break
                    end
                end
            elseif a.next then
                local at,n=0,#target.options
                for i,o in ipairs(target.options) do if o.value==v then at=i end end
                if at==0 then at=a.by>0 and n or 1 end
                K.set(ws,target,target.options[(at-1+a.by)%n+1].value)
                changed=true
            elseif a.reset then
                if target.control=="now" then K.set(ws,target,now())
                elseif type(owner)=="table" and type(owner.controls)=="table" then owner.controls[name]=nil end
                changed=true
            elseif a.watch then
                local run=K.watchRun(target)
                local d=a["do"]
                if d=="toggle" then d=not run and "start" or run.state=="running" and "pause" or "resume" end
                -- what the stopwatch does right after Stop runs before a new run starts
                local function stop()
                    local ok=K.watch(target,"stop")
                    if ok and target.onStop then K.act(ws,{actions=target.onStop},def,fold,env,(depth or 0)+1) end
                    return ok
                end
                if d=="restart" then
                    if run then changed=stop() or changed end
                    changed=K.watch(target,"start") or changed
                elseif d=="stop" then changed=stop() or changed
                else changed=K.watch(target,d) or changed end
            end
        end
    end
    return changed
end
-- R4-230 Block 37: a click on a row publishes its key; the same key again clears the selection
function K.choose(ws,p,key)
    if p.control~="select" or key==nil then return nil end
    if K.get(ws,p.var)==key then K.set(ws,p,nil); return nil end
    return K.set(ws,p,key)
end
-- R4-241: what hangs on the mouse pointer and fits a slot: its number and link. An item comes from bags, bank, gear or
-- a merchant's shelf, an ability from the spellbook. Reading it changes nothing in the game.
function K.cursor(p)
    if type(GetCursorInfo)~="function" then return nil end
    local ok,kind,a,b,c=pcall(GetCursorInfo)
    if not ok or type(kind)~="string" then return nil end
    local id,link
    if p.unit=="spell" then id=kind=="spell" and c or nil
    elseif kind=="item" then id,link=a,b
    elseif kind=="merchant" and type(GetMerchantItemLink)=="function" then
        local got,l=pcall(GetMerchantItemLink,a)
        link=got and type(l)=="string" and l or nil
        id=link and link:match("item:(%d+)")
    end
    id=tonumber(id)
    if not id or id<=0 then return nil end
    return id,type(link)=="string" and link or nil
end
-- Puts the thing into the slot and runs its onDrop actions. The pointer lets go; the item stays where it was.
function K.drop(ws,p,def,fold,env)
    local id,link=K.cursor(p)
    if not id or K.set(ws,p,id)==nil then return nil end
    if type(ClearCursor)=="function" then ClearCursor() end
    local C=ns.CharacterJournal
    if link and C and C.priceOf then C.priceOf(link) end
    if p.onDrop then K.act(ws,{actions=p.onDrop},def,fold,env) end
    return id
end
-- A selection that names a span (a run, a dungeon stay, a fight): what {"run":NAME} reads. Own stopwatch runs keep
-- their pauses; other spans are one stretch from start to start+seconds.
K.NOTHING="\1nothing"
function K.pickRun(p,v)
    if v==nil or v==K.NOTHING or not p.span then return nil end
    local sp=p.span
    if sp.source=="intervals" and sp.field=="id" then
        local run=ns.WorkspaceIntervals and ns.WorkspaceIntervals.find(v)
        return run
    end
    local found
    for _,rec in ipairs(ns.WorkspaceProvider.records(sp.source) or {}) do
        if rec[sp.field]==v then found=rec end
    end
    if not found or type(found.start)~="number" then return nil end
    local stop=found.start+(found.total or found.seconds or 0)
    return {id=tostring(v),start=found.start,stop=stop,state="stopped",segs={{found.start,stop}},
        set={source=sp.source,where={{sp.field,"eq",v}}}}
end
-- R4-230a: the whole period of a time slider and the part chosen now. At the right end it stays open: new rows count.
function K.timeSpan(p)
    local from,to=ns.WorkspaceQuery.resolveRange(p.range or {last="session"})
    local first=ns.WorkspaceProvider.state.first
    if first and from<first then from=math.min(first,to) end
    return from,math.max(from,to)
end
function K.timeRun(p,v)
    local from,to=K.timeSpan(p)
    v=type(v)=="number" and v or p.value or 1000
    local open=v>=1000 and not (p.range and (p.range.to or p.range.shift or p.range.last=="yesterday" or p.range.last=="lastweek" or p.range.last=="lastmonth"))
    local at=math.floor(from+(to-from)*v/1000+0.5)
    local start=p.window and math.max(from,at-p.window) or from
    return {id="time",start=start,stop=not open and at or nil,at=at,state="stopped",segs={{start,at}},set={at={start,at}}}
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

-- "all", off or nothing = every character; anything else = the one that is played
function K.scope(v) return (v==nil or v==false or v=="" or v=="all") and "all" or "character" end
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
    if key=="list" and K.isVar(n.part) then
        local out={rows=n.rows,show=n.show}
        local v=value(n.part.var)
        if v~=nil and v~="" then out.part=tostring(v) end
        return out
    end
    if key=="valuation" and K.isVar(n) then
        local known=ns.WorkspaceCanvas and ns.WorkspaceCanvas.valuationIds()[value(n.var)]
        return known and ns.WorkspaceSpec.copy(known.rule) or nil
    end
    -- R4-303: a control chooses whose data count
    if key=="scope" and K.isVar(n) then return K.scope(value(n.var)) end
    -- R4-238: {"last":{"var":NAME}} = the period chosen there; no choice = the element's own period
    if K.isVar(n.last) then
        local v=value(n.last.var)
        return ns.WorkspaceQuery.LAST[v] and {last=v} or nil
    end
    if type(n.since)=="string" then
        local at=value(n.since,true)
        if type(at)=="string" and ns.WorkspaceQuery.LAST[at] then return {last=at} end
        at=number(at)
        return at and {from=math.floor(at)} or {last="all"}
    end
    -- R4-227: {"run":NAME} = the current or last run of a stopwatch. As a period its start to its end (now while it is
    -- not stopped); as a span set and on per_hour only its running parts, pauses left out. No run yet: nothing at all.
    if type(n.run)=="string" then
        local run=value(n.run,"run")
        local set=run and run.set or {source="intervals",where={{"id","eq",run and run.id or -1}}}
        if ns.WorkspaceQuery.isRate(n.op) then
            local out={}
            for k,v in pairs(n) do if k~="run" then out[k]=type(v)=="table" and substitute(v,value,k) or v end end
            out.span={of={set}}
            return out
        end
        if key~="range" then return set end
        if not run then
            -- a cleared selection that shows everything keeps the element's own period
            local p=value(n.run,"select")
            if type(p)=="table" and p.control=="select" and value(n.run)==nil then return nil end
            return {from=2,to=1}
        end
        return {from=run.start,to=run.stop or (run.state=="paused" and run.segs[#run.segs][2]) or nil}
    end
    -- R4-238: the figure of a chosen player (name or lasting number)
    if key=="name" and K.isVar(n) then
        local v=value(n.var)
        if v==ns.WorkspaceQuery.ME then local s=ns.WorkspaceProvider.state; v=s and s.own[s.actor] end
        return v~=nil and tostring(v) or ""
    end
    if type(n.var)=="string" then return {const=number(value(n.var)) or 0,unit=n.unit} end
    if type(n.switch)=="string" and type(n.cases)=="table" then
        local v=value(n.switch)
        return substitute(v~=nil and n.cases[tostring(v)] or n.default,value)
    end
    local out={}
    for k,v in pairs(n) do
        -- R4-315: no choice in a menu of characters = all of them, not only the one of the workspace
        for _,c in ipairs(k=="where" and type(v)=="table" and v or {}) do
            if type(c)=="table" and c[1]=="actor" and c[2]=="eq" and K.isVar(c[3]) then
                local chosen=value(c[3].var)
                if chosen==nil or chosen=="" then ns.WorkspaceQuery.everyone[out]=true end
            end
        end
        if k=="within" and K.isVar(v) then out[k]=math.max(1,math.min(ns.WorkspaceQuery.MAX_WITHIN,math.floor(number(value(v.var)) or 1)))
        elseif k=="shift" and K.isVar(v) then out[k]=math.max(0,math.min(520,math.floor(number(value(v.var)) or 0)))
        elseif SPANS[k] and K.isVar(v) then out[k]=math.max(1,math.floor(number(value(v.var)) or 1))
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
    local p=K.find(K.owner(ws),name,def)
    if v==nil and p and p.control=="now" then return p.value end
    if type(v)~="number" then return v end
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
        if not p and name==K.ME then values[name]=ns.WorkspaceQuery.ME end
        if p and p.control=="stopwatch" then
            local run=K.lastRun(p)
            runs[name]=run
            sig[i]=sig[i]..":"..(run and run.id..run.state..#(run.segs or {}) or "-")
        elseif p and p.control=="select" then
            -- R4-230: "none" = nothing is shown until a row is chosen; "all" (default) = the filter is dropped
            if v==nil and p.empty=="none" then values[name]=K.NOTHING end
            local run=K.pickRun(p,v)
            runs[name]=run
            sig[i]=sig[i]..":"..(run and tostring(run.id)..tostring(run.state)..#(run.segs or {})..tostring(run.stop) or "-")..":"..tostring(p.empty)
        elseif p and p.control=="time" then
            -- {"var":NAME} is the moment it stands at
            local run=K.timeRun(p,v)
            runs[name]=run
            values[name]=run.at
            sig[i]="time:"..run.start..":"..run.at..":"..tostring(run.stop)
        end
    end
    sig=table.concat(sig,"\1")
    local cache=ready[def]
    if not cache or cache.count>=24 then cache={count=0}; ready[def]=cache end
    local out=cache[sig]
    if not out then
        out=substitute(def,function(name,since)
            if since=="run" then return runs[name] end
            if since=="select" then return K.find(K.owner(ws),name,def) end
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
    for _,name in ipairs(K.needs(def) or {}) do if name~=K.ME and not K.find(owner,name,def) then return name end end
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
-- R4-230: every query of a piece takes the period of a stopwatch run or a chosen span ({"run":NAME}); span=true
-- also counts only its running parts. name=nil gives the queries their own period back.
function K.linkRun(piece,name,span,states,period)
    local changed=0
    local function walk(n,depth)
        if depth>24 or type(n)~="table" then return end
        if type(n.source)=="string" and n.type~="control" then
            local m=type(n.measure)=="table" and n.measure or {}
            -- a time slider also moves what was true then ("latest")
            if not (m.agg=="latest" and not states or m.clock~=nil) then
                if name then n.range=period=="shift" and {last="today",shift={var=name}} or period and {last={var=name}} or {run=name}
                elseif type(n.range)=="table" and (n.range.run or type(n.range.last)=="table" or type(n.range.shift)=="table") then n.range=nil end
                if name and span then n.span={of={{run=name}}}
                elseif type(n.span)=="table" and type(n.span.of)=="table" and #n.span.of==1 and n.span.of[1].run then n.span=nil end
                changed=changed+1
            end
        end
        for k,v in pairs(n) do if type(v)=="table" and k~="range" and k~="where" and k~="span" then walk(v,depth+1) end end
    end
    walk(piece,0)
    return changed
end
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

-- A step button whose values are periods ("session", "today", ...): queries may take their period from it.
function K.isPeriod(p)
    if p.control~="cycle" then return false end
    for _,o in ipairs(p.options or {}) do if ns.WorkspaceQuery.LAST[o.value] then return true end end
    return false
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
    if kind=="run" then return {run=name} end
    if kind=="last" then return {last={var=name}} end
    if SPANS[kind] then return {[kind]={var=name}} end
end

-- R4-230: the compact AI text gets short lines for the newest controls; the full reference keeps everything
K.SHORT={
    ["- stopwatch:"]='- stopwatch: label, category, auto, display "icons", onStop:[ACTION], countdown:SECONDS (rings and stops at 0, "repeat":true = starts over). Runs = spans of source "intervals" with that category. {"run":NAME} = its current run. EVERY query of a run gets both: "range":{"run":NAME},"span":{"of":[{"run":NAME}]} (span leaves pauses out); pace: {"op":"rate","run":NAME,"args":[F,{"var":"pace"}]}.',
    ["- button:"]='- button: label, actions:[ACTION] 1-8 in order, confirm, active/enabled:CONDITION. ACTION {"set":NAME,"value":V} {"add":NAME,"by":N} {"toggle":NAME} {"next":NAME (cycle, select),"by":-1 or 1} {"reset":NAME} {"watch":NAME,"do":"start/pause/resume/stop/toggle/restart"} {"fold":"toggle/open/close"} {"record":LIST or {"var":NAME} (chosen list),"text":T,"value":FORMULA,"goal":N,"count":FORMULA,"item"/"spell":{"var":SELECT},"replace":true} (goal: counts from the click, own_entries.progress/percent, done by itself; replace: one entry per thing) {"forget":LIST,"item":{"var":SELECT}} ({"forget":LIST} = empty the list, "done":true = only finished) {"entry":SELECT,"do":"done/undone/toggle/delete/update"}.',
    ["- time:"]='- time: time slider with play. range (whole period, default session), window:SECONDS (default from its start), speed 5-600 s, value 0-1000. Pieces follow with "range":{"run":NAME}; {"var":NAME} = its moment.',
    ["- select:"]='- select: label, unit, empty "all"/"none". Filled by "query":{grouped by one field} = a drop-down list of its keys ({"next":NAME} pages through them) or by a table "select":NAME (row click). span:{"source":SRC,"field":F} = {"run":NAME} is the chosen span. display "slot" (unit item/spell; square) = drag an item or spell in, filter field item/spell; onDrop:[ACTION].',
}
function K.describe(full)
    local text=K.describeFull()
    -- every line of the compact text stands unchanged in the full reference: short line, then the details
    return (text:gsub("\n(%- %a+:)([^\n]*)",function(head,rest)
        local short=K.SHORT[head]
        if not short then return nil end
        return "\n"..short..(full and "\n  Details "..head:sub(3)..rest or "")
    end))
end
function K.describeFull()
    return [=[## Controls (canvas pieces)
{type:"control", control:KIND, var:NAME, x,y,w,h, label, ...}. Values drive filters, formulas, periods, valuation and visibility in every component using the same NAME (letters, digits, _ -, max 32; one control per name).
- switch: value:false (tick box, true/false)
- cycle: options:[{label:"All"},{label:"Vendor",value:"vendor"}] 2-16, value (a click steps; no value = no restriction)
- number: value:10, min, max, step
- text: value
- now: label:"Reset", confirm, value:"session"/"today" = period before the first click (default all). A click starts a new count of queries with "range":{"since":NAME}, only those; old rounds too = stopwatch, button restart, table of its intervals
- stopwatch: label, category, auto (as "timer") = running time with Start, Pause/Resume, Stop on the surface, no extra "timer" component. countdown:SECONDS (5-86400) = it shows the time left instead, rings and stops at 0 (onStop runs only after a click on Stop), with "repeat":true it rings and starts over until Stop; colors:[{"op":"lt","to":300,"color":"#ff3b30"}] by the seconds left. Runs are spans of source "intervals" with that category (default label, else NAME; same character and category = same run). {"run":NAME} = its current run, after Stop the last one (frozen), before the first start nothing: "range":{"run":NAME} (start to now, pause or stop), "span":{"of":[{"run":NAME}]} (running parts only, pauses out), {"op":"rate","run":NAME,"args":[F,{"var":"pace"}]} (per pace seconds of running time). Use run for session trackers.
- fold: folds its own surface (needs canvas "collapse").
- select: label, unit (shows the key: item/map/npc/quest/spell/datetime …), empty "all" (default, no choice = no filter) or "none" (no choice = nothing), span:{"source":SRC,"field":F} (SRC with start and seconds: intervals/id, dungeon_visits/start, combat_intervals/start). A table "select":NAME puts a clicked row's key in it (again = clear, row marked; × clears). display:"slot" with unit item or spell = a square the player drags an item (bags, bank, gear, merchant) or an ability (spellbook) into, Shift-click empties it, empty is "none" there; wide pieces show the name beside it. Everything with {"var":NAME} follows the thing: stock, price, week, course. Several slots with own names = a packed bag. onDrop:[ACTION] runs after dropping, e.g. [{"record":"Shopping","item":{"var":NAME},"value":{"const":1},"replace":true},{"reset":NAME}] = a list that grows with every item. Use {"var":NAME} in where, {"variable":NAME,"equals":KEY}, with span {"run":NAME} as period/span (chosen run, stay, fight). "query":{"source":"zones","range":{"last":"all"},"group":"zone","measure":{"agg":"count"}} = a drop-down list: a click opens the groups of this query (one group field, sort and limit as usual, filters may use other controls, so a second list can depend on the first); {"next":NAME,"by":1} and -1 page through it.
- time: label, range:RANGE (the whole period, default {"last":"session"}, without a control inside), window:SECONDS (only that long before the place; default everything from the start of the period), speed:5-600 (seconds to play the whole period, default 30), value:0-1000 (start place per mille, default 1000 = end, stays live). Dragged by hand or played with its button. Every query with "range":{"run":NAME} shows the time up to that place, also maps and "latest" (what was true then); {"var":NAME} = the moment itself (unit datetime). Actions: {"set":NAME,"value":0}, {"reset":NAME}.
- button: label, actions:[ACTION] 1-8 in order, confirm:"Question?", active:CONDITION (marked), enabled:CONDITION (greyed out while false). ACTION {"set":NAME,"value":V} (no value = all/clear), {"add":NAME,"by":N}, {"toggle":NAME}, {"next":NAME (cycle, select),"by":-1 or 1}, {"reset":NAME} (now: new count; else start value), {"watch":NAME,"do":"start/pause/resume/stop/toggle/restart"}, {"fold":"toggle/open/close"} (needs collapse), {"record":LIST or {"var":NAME} (the list a control stands at; at "all" one named like the control),"text":"…" or {"var":NAME},"value":FORMULA,"done":false,"goal":N or {"var":NAME},"count":FORMULA} (new own entry in source own_entries; value is worked out at the click and kept: a snapshot. With goal and count the entry counts by itself from the click on: fields goal, progress, percent, reached; done at the goal. Queries in count need no range. "item" or "spell": number or {"var":SELECT} = what the entry stands for: group own_entries by item or spell and add formula columns from bag_items, auras or cooldowns for an own watch list; "replace":true keeps one entry per thing), {"forget":LIST,"item"/"spell"/"text":…,"range":RANGE} (takes that entry out; range = only entries made in it; without item, spell and text the whole list, asks first; "done":true = only its finished entries), {"entry":SELECT,"do":"done/undone/toggle/delete/update","text":…,"value":FORMULA} (the entry chosen in that select control). A stopwatch's "onStop":[ACTION] runs right after Stop, before a restart starts the next run: {"record":"Runs","value":earnings with "range":{"run":NAME}} keeps the run value with the prices of that moment. Changes only this workspace and own entries, never anything in the game. Tab: {"actions":[{"set":"tab","value":"loot"}],"active":{"variable":"tab","equals":"loot"}}.
"display": switch "button" (active when on), cycle "tabs" (options side by side; option "icon"), stopwatch "icons" ([play/pause] clock [stop]). "style":{STYLE} on any control.
Use: filter ["zone","eq",{"var":NAME}] (any op but in; empty = condition dropped); {"var":"me"} = my character's name, no control needed. Formula {"var":NAME} (number, switch 1/0) or {"switch":NAME,"cases":{"vendor":F,"auction":F},"default":F} (one unit; switch cases "true"/"false"). Period of a query, rate or component {"since":NAME} or {"seconds":{"var":NAME}}. Loot "valuation":{"var":NAME} with vendor/auction/farm/none. "visible":{"variable":NAME} or {"variable":NAME,"equals":V} on a component or any piece.]=]
end
