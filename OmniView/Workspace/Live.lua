local _,ns=...
-- R4-219 (owner 20.12.2026): the fight as it happens. During a fight WoW locks the numbers of its damage meter: an
-- add-on may put them on the screen, but neither read, compare, add nor store them ("secret values"). So this piece
-- asks the client directly and hands each value straight to a font string. Nothing here is recorded or calculated,
-- and the player's own meter is never reset. After the fight everything is readable in the sources attackers,
-- fight_spells and fight_stats.
local M={SHOW={target=true,class=true,level=true,taken=true,done=true,healing=true,dps=true,hps=true,time=true,attackers=true,spells=true,group=true,threat=true},
    ORDER={"target","class","level","taken","done","healing","dps","hps","time","attackers","spells","group","threat"},LISTS={attackers=true,spells=true,group=true,threat=true},MAX_ROWS=12,INTERVAL=0.3}
-- R4-230c: every game value of the conditions can stand on the surface too
-- ("level" is already the level of the target here)
M.GAME={}
for name,game in pairs(ns.WorkspaceConditions.GAME) do if not M.SHOW[name] then M.SHOW[name]=true; M.GAME[name]=game end end
ns.WorkspaceLive=M
local CURRENT=1 -- Enum.DamageMeterSessionType.Current
-- R4-305: dps and hps are the amounts per second the meter of the game works out itself
local KIND={taken=7,done=0,healing=2,dps=0,hps=2}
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
    local game=M.GAME[show]
    if game then
        local v=game[1]()
        if type(v)~="number" then return "–" end
        local words=game[3] and game[3][v]
        if words then return words[(not ns.Locale or ns.Locale.lang()=="de") and 1 or 2] end
        return game[2]=="percent" and math.floor(v+0.5).." %" or format(game[2],v)
    end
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
    local amount=s[(show=="dps" or show=="hps") and "amountPerSecond" or "totalAmount"]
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
-- R4-230c: the own group as it is now: {{name,health,power},...}. What the client locks in a fight goes to the
-- screen as it is.
local function share(unit,now,most,percent,format)
    local v,max=call(now,unit),call(most,unit)
    if not secret(v) and not secret(max) then
        return type(v)=="number" and type(max)=="number" and max>0 and math.floor(v/max*100+0.5).." %" or "–"
    end
    local curve=type(CurveConstants)=="table" and CurveConstants.ScaleTo100 or nil
    local p=percent=="health" and call(UnitHealthPercent,unit,true,curve) or percent=="power" and call(UnitPowerPercent,unit,nil,true,curve) or nil
    if secret(p) or p~=nil then return M.number(p,format) end
    return M.number(v,format)
end
function M.group(ws,def,format,limit)
    local out={}
    local Cn=ns.WorkspaceConditions
    local de=not ns.Locale or ns.Locale.lang()=="de"
    for i,unit in ipairs(Cn.units()) do
        if i>limit then break end
        local name=call(UnitName,unit)
        local dead,on=call(UnitIsDeadOrGhost,unit),call(UnitIsConnected,unit)
        local state=not secret(on) and on==false and "offline" or not secret(dead) and dead==true and (de and "tot" or "dead")
        local v,max=call(UnitHealth,unit),call(UnitHealthMax,unit)
        local readable=not state and not secret(v) and not secret(max) and type(v)=="number" and type(max)=="number" and max>0
        out[i]={known(name) and name or "–",state or share(unit,UnitHealth,UnitHealthMax,"health",format),state and "" or share(unit,UnitPower,UnitPowerMax,"power",format),
            unit=not state and unit or nil,health=readable and v/max*100 or nil,at=i}
    end
    return out
end
-- R4-299: the member with the least health on top, as long as the client gives readable numbers; the locked ones of a
-- fight keep the order of the group. Dead and offline members stand at the end.
function M.byHealth(rows)
    for _,r in ipairs(rows) do if r.unit and not r.health then return rows end end
    table.sort(rows,function(a,b)
        local x,y=a.health or 1000,b.health or 1000
        if x~=y then return x<y end
        return a.at<b.at
    end)
    return rows
end
-- The colour of one member by its health. A locked health colours itself: the client reads it off a colour curve and
-- hands the colour straight to the text; the add-on never learns the number.
function M.healthColor(r,colors,base,rgb,number)
    if not r.unit then return base end
    local function at(v)
        local hit=ns.WorkspaceCanvas.colorOf(colors,v,number)
        if hit then return {rgb(hit)} end
        return base
    end
    if r.health then return at(r.health) end
    local util=C_CurveUtil
    local curve=type(util)=="table" and type(CreateColor)=="function" and call(util.CreateColorCurve) or nil
    if type(curve)~="table" and type(curve)~="userdata" then return base end
    local ok,color=pcall(function()
        local last
        for n=0,100 do
            local c=at(n)
            local key=table.concat({c[1],c[2],c[3]}," ")
            if key~=last or n==100 then
                if last and n>0 and key~=last then local b=at(n-1); curve:AddPoint(n/100-0.0001,CreateColor(b[1],b[2],b[3],1)) end
                curve:AddPoint(n/100,CreateColor(c[1],c[2],c[3],1)); last=key
            end
        end
        return UnitHealthPercent(r.unit,true,curve)
    end)
    if not ok or secret(color) or type(color)~="table" or type(color.GetRGB)~="function" then return base end
    local fine,cr,cg,cb=pcall(color.GetRGB,color)
    return fine and {cr,cg,cb} or base
end
-- R4-238: who of the group (pets included) has how much threat against the current target. Asked anew each time, so a new
-- target starts empty. Percent as the client gives it: 100 = this one gets or already has the target. {name,percent,share}
function M.threat(ws,def,format,limit)
    local out={}
    if type(UnitDetailedThreatSituation)~="function" or call(UnitExists,"target")~=true or call(UnitCanAttack,"player","target")~=true then return out end
    local plain=true
    for _,unit in ipairs(ns.WorkspaceConditions.units()) do
        for _,who in ipairs({unit,unit=="player" and "pet" or (unit:gsub("^(%a+)","%1pet"))}) do
            if call(UnitExists,who)==true then
                local tanking,_,share=call(UnitDetailedThreatSituation,who,"target")
                if secret(share) then plain=false end
                if secret(share) or type(share)=="number" then
                    local name=call(UnitName,who)
                    out[#out+1]={known(name) and name or "–",secret(share) and M.number(share,format) or math.floor(share+0.5).." %",share,
                        not secret(tanking) and tanking==true}
                end
            end
        end
    end
    if plain then table.sort(out,function(a,b) return a[3]>b[3] end) end
    for i,r in ipairs(out) do
        if i>limit then out[i]=nil elseif r[4] and not secret(r[1]) then r[1]="> "..r[1] end
    end
    return out
end
local THREAT_COLUMNS={0.68,0.32}
local ATTACK_COLUMNS={0.32,0.2,0.3,0.18}
local GROUP_COLUMNS={0.5,0.25,0.25}
local SPELL_COLUMNS={0.72,0.28}

-- Drawing: own font strings that nothing measures, because a font string with a locked value has no readable size.
function M.draw(view,v,p,box,make,bar)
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
    if not M.LISTS[p.show] and M.GAME[p.show] and (p.look or p.colors) then
        -- R4-239: a value of the game with its warning colour, as a ring, speedometer, column or boxes
        local fs=p.number~=false and make(box.x,box.y,box.w,box.h,box.align or "CENTER") or nil
        local last
        local function fill()
            local v=M.GAME[p.show][1]()
            if secret(v) or type(v)~="number" then v=nil end
            local c=box.color
            local hit=v and ns.WorkspaceCanvas.colorOf(p.colors,v,function(to)
                return ns.WorkspaceControls.isVar(to) and tonumber(ns.WorkspaceControls.get(ctx.ws,to.var,ctx.def)) or nil
            end)
            if hit then c={box.rgb(hit)} end
            if fs then
                fs:SetText(M.value(p.show,ctx.ws,ctx.def,ctx.format))
                fs:SetTextColor(c[1],c[2],c[3],1)
            end
            local key=tostring(v)..tostring(hit)
            if box.gauge and key~=last then last=key; box.gauge(v and v/(p.barMax or 100))(c[1],c[2],c[3]) end
        end
        fill()
        fills[#fills+1]=fill
        return fs
    end
    if not M.LISTS[p.show] then
        return put(box.x,box.y,box.w,box.h,box.align or "CENTER",function() return M.value(p.show,ctx.ws,ctx.def,ctx.format) end)
    end
    local lang=ns.Locale.lang()
    local rowH=math.max(box.size*1.35,8)
    local count=math.max(1,math.min(p.show=="group" and 40 or M.MAX_ROWS,math.floor(box.h/rowH)-1))
    local spells=p.show=="spells"
    local read=spells and M.spells or p.show=="group" and M.group or p.show=="threat" and M.threat or M.attackers
    local columns=spells and SPELL_COLUMNS or p.show=="group" and GROUP_COLUMNS or p.show=="threat" and THREAT_COLUMNS or ATTACK_COLUMNS
    local rows,asked={},nil
    local function cell(n,c) return function()
        if c==1 and n==1 and not (p.show=="threat" and bar) or not asked then asked=true; 
            rows=read(ctx.ws,ctx.def,ctx.format,p.lowest and 40 or count)
            if p.lowest then rows=M.byHealth(rows) end
        end
        local r=rows[n]
        if r then return r[c] end
        return n==1 and c==1 and "–" or ""
    end end
    local head
    if spells then head=lang=="de" and {"Fähigkeit","Schaden"} or {"Ability","Damage"}
    elseif p.show=="threat" then head=lang=="de" and {"Bedrohung am Ziel","Anteil"} or {"Threat on the target","Share"}
    elseif p.show=="group" then head=lang=="de" and {"Mitglied","Leben","Ressource"} or {"Member","Health","Power"}
    else head=lang=="de" and {"Wer","Klasse","Zauber","Schaden"} or {"Who","Class","Spell","Damage"} end
    -- a bar behind each row; a status bar may show a locked value too
    if p.show=="threat" and bar then
        for n=1,count do
            local b=bar(box.x,box.y+n*rowH+1,box.w,rowH-2)
            local function fill()
                if n==1 then asked=true; rows=read(ctx.ws,ctx.def,ctx.format,count) end
                local r=rows[n]
                if r and pcall(b.SetValue,b,r[3]) then b:Show() else b:Hide() end
            end
            fill()
            fills[#fills+1]=fill
        end
    end
    local x=box.x
    for c,share in ipairs(columns) do
        local w=box.w*share
        local align=(c==#columns or p.show=="group" and c>1) and "RIGHT" or "LEFT"
        make(x,box.y,w-4,rowH,align):SetText(head[c])
        for n=1,count do
            local fs=put(x,box.y+n*rowH,w-4,rowH,align,cell(n,c))
            if p.show=="group" and p.colors then
                local function tint()
                    local r=rows[n]
                    local t=r and M.healthColor(r,p.colors,box.color,box.rgb,function(to)
                        return ns.WorkspaceControls.isVar(to) and tonumber(ns.WorkspaceControls.get(ctx.ws,to.var,ctx.def)) or nil
                    end) or box.color
                    pcall(fs.SetTextColor,fs,t[1],t[2],t[3],1)
                end
                tint()
                fills[#fills+1]=tint
            end
        end
        x=x+w
    end
end
