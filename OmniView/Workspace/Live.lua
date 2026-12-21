local _,ns=...
-- R4-219 (owner 20.12.2026): the fight as it happens. During a fight WoW locks the numbers of its damage meter: an
-- add-on may put them on the screen, but neither read, compare, add nor store them ("secret values"). So this piece
-- asks the client directly and hands each value straight to a font string. Nothing here is recorded or calculated,
-- and the player's own meter is never reset. After the fight everything is readable in the sources attackers,
-- fight_spells and fight_stats.
local M={SHOW={target=true,class=true,level=true,taken=true,done=true,healing=true,time=true,attackers=true,spells=true},
    ORDER={"target","class","level","taken","done","healing","time","attackers","spells"},MAX_ROWS=12,INTERVAL=0.3}
ns.WorkspaceLive=M
local CURRENT=1 -- Enum.DamageMeterSessionType.Current
local KIND={taken=7,done=0,healing=2}
local state={fighting=false,ended=0}
M.state=state
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c=pcall(fn,...)
    if ok then return a,b,c end
end
local function secret(v) return type(issecretvalue)=="function" and issecretvalue(v)==true end
local function known(v) return secret(v) or v~=nil and v~="" end
-- what stands on the screen for a number; a locked one is only shortened by the client itself
function M.number(v,format)
    if secret(v) then
        local short=call(AbbreviateNumbers,v)
        if secret(short) or short~=nil then return short end
        return v
    end
    return type(v)=="number" and format("count",math.floor(v+0.5)) or "–"
end
function M.className(code)
    if secret(code) then return code end
    local id=ns.WorkspaceProvider.CLASS_CODE[code]
    return id and ns.WorkspaceProvider.keyLabel("class",id,ns.Locale.lang()) or "–"
end
local function source(what,session)
    local api=type(C_DamageMeter)=="table" and C_DamageMeter
    local guid=call(UnitGUID,"player")
    if not api or not guid then return nil end
    local s=call(api.GetCombatSessionSourceFromType,session or CURRENT,what,guid)
    return type(s)=="table" and not secret(s) and s or nil
end
-- Notices where a fight begins and ends and who stands opposite; asked by every piece, at most once per moment.
function M.look()
    local now=call(GetTime) or 0
    if state.at==now then return end
    state.at=now
    local fighting=call(UnitAffectingCombat,"player")==true
    if fighting and not state.fighting then state.name,state.class,state.level=nil,nil,nil end
    if state.fighting and not fighting then state.ended=(time or os.time)() end
    state.fighting=fighting
    if call(UnitExists,"target")==true and call(UnitCanAttack,"player","target")==true then
        local name=call(UnitName,"target")
        if known(name) then
            state.name=name
            state.class=call(UnitClass,"target")
            state.level=call(UnitLevel,"target")
            state.player=call(UnitIsPlayer,"target")==true
        end
    end
end
-- pressed "now" buttons of the same element empty what the last fight left behind; a running fight goes on
local function cleared(ws,def)
    if state.fighting then return false end
    local K=ns.WorkspaceControls
    for _,p in ipairs(type(def)=="table" and type(def.canvas)=="table" and def.canvas.items or {}) do
        if p.type=="control" and p.control=="now" then
            local at=K.get(ws,p.var,def)
            if type(at)=="number" and at>=state.ended then return true end
        end
    end
    return false
end
M.cleared=cleared
-- one value of the fight, ready for SetText
function M.value(show,ws,def,format)
    M.look()
    if cleared(ws,def) then return "–" end
    if show=="target" then return known(state.name) and state.name or "–"
    elseif show=="class" then return known(state.class) and state.class or "–"
    elseif show=="level" then
        if secret(state.level) then return state.level end
        return state.level==-1 and "??" or state.level and tostring(state.level) or "–"
    elseif show=="time" then
        local s=type(C_DamageMeter)=="table" and call(C_DamageMeter.GetSessionDurationSeconds,CURRENT)
        if secret(s) then return s end
        return type(s)=="number" and format("seconds",math.floor(s)) or "–"
    end
    local s=source(KIND[show])
    if not s then return "–" end
    local amount=s.totalAmount
    return M.number(amount,format)
end
-- who hit me with what: {{name,class,spell,amount},...}, in the order of the client (largest first)
function M.attackers(ws,def,format,limit)
    M.look()
    local out={}
    if cleared(ws,def) then return out end
    local s=source(KIND.taken)
    local list=s and s.combatSpells
    for i=1,type(list)=="table" and math.min(limit,M.MAX_ROWS) or 0 do
        local e=list[i]
        if type(e)~="table" then break end
        local d=type(e.combatSpellDetails)=="table" and e.combatSpellDetails or {}
        local name=d.unitName
        if not known(name) then name=e.creatureName end
        local spell=e.spellID
        out[i]={known(name) and name or "–",M.className(d.unitClassFilename),
            call(C_Spell and C_Spell.GetSpellName,spell) or "–",M.number(e.totalAmount,format)}
    end
    return out
end
-- The client retains the last ended fight as Expired. Keep protected
-- amounts in the display path, including during the transition from combat.
function M.spells(ws,def,format,limit)
    M.look()
    local out={}
    if cleared(ws,def) then return out end
    local sessions=Enum and Enum.DamageMeterSessionType
    local expired=not state.fighting and sessions and sessions.Expired
    local s=expired and source(KIND.done,expired) or source(KIND.done)
    local list=s and s.combatSpells
    local lang=ns.Locale.lang()
    for i=1,type(list)=="table" and not secret(list) and math.min(#list,limit,M.MAX_ROWS) or 0 do
        local e=list[i]
        if type(e)~="table" or secret(e) then break end
        local id=e.spellID
        local name=call(C_Spell and C_Spell.GetSpellName,id)
        if not known(name) and not secret(id) and id==0 then name=lang=="de" and "Nahkampf" or "Melee" end
        out[i]={known(name) and name or "–",M.number(e.totalAmount,format)}
    end
    return out
end
local ATTACK_COLUMNS={0.32,0.2,0.3,0.18}
local SPELL_COLUMNS={0.72,0.28}

-- Drawing: own font strings that nothing measures, because a font string with a locked value has no readable size.
function M.draw(view,v,p,box,make)
    local ctx=view.context
    local fills=view.lives
    local function put(x,y,w,h,align,value)
        local fs=make(x,y,w,h,align)
        local function fill()
            local ok,text=pcall(value)
            if not ok or not pcall(fs.SetText,fs,text) then fs:SetText("–") end
        end
        fill()
        fills[#fills+1]=fill
        return fs
    end
    if p.show~="attackers" and p.show~="spells" then
        return put(box.x,box.y,box.w,box.h,box.align or "CENTER",function() return M.value(p.show,ctx.ws,ctx.def,ctx.format) end)
    end
    local lang=ns.Locale.lang()
    local rowH=math.max(box.size*1.35,8)
    local count=math.max(1,math.min(M.MAX_ROWS,math.floor(box.h/rowH)-1))
    local spells=p.show=="spells"
    local read=spells and M.spells or M.attackers
    local columns=spells and SPELL_COLUMNS or ATTACK_COLUMNS
    local rows,asked={},nil
    local function cell(n,c) return function()
        if c==1 and n==1 or not asked then asked=true; rows=read(ctx.ws,ctx.def,ctx.format,count) end
        local r=rows[n]
        if r then return r[c] end
        return n==1 and c==1 and "–" or ""
    end end
    local head
    if spells then head=lang=="de" and {"Fähigkeit","Schaden"} or {"Ability","Damage"}
    else head=lang=="de" and {"Wer","Klasse","Zauber","Schaden"} or {"Who","Class","Spell","Damage"} end
    local x=box.x
    for c,share in ipairs(columns) do
        local w=box.w*share
        local align=c==#columns and "RIGHT" or "LEFT"
        make(x,box.y,w-4,rowH,align):SetText(head[c])
        for n=1,count do put(x,box.y+n*rowH,w-4,rowH,align,cell(n,c)) end
        x=x+w
    end
end
