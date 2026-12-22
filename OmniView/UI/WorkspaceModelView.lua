local _,ns=...
-- S07/E19: a figure wearing what a player wore when their gear was recorded (source "looks"). Three steps,
-- always the best one possible:
--   3  the player stands there: the client shows their own face, hair and body
--   2  a body of the same race and sex (the client has no function for it; the standard figures of the races serve)
--   1  the own character
-- Dressing uses the client's own try-on, per slot the recorded appearance, otherwise the item itself.
local V={
    -- standard figures of the playable races in the game data: {male, female}
    BODY={Human={49,50},Orc={51,52},Dwarf={53,54},NightElf={55,56},Scourge={57,58},Tauren={59,60},Gnome={1563,1564},Troll={1478,1479},
        BloodElf={15476,15475},Draenei={16125,16126}},
    -- race numbers of the client for SetCustomRace
    RACE_ID={Human=1,Orc=2,Dwarf=3,NightElf=4,Scourge=5,Tauren=6,Gnome=7,Troll=8,Goblin=9,BloodElf=10,Draenei=11},
    WEAPON={[16]="MAINHANDSLOT",[17]="SECONDARYHANDSLOT",[18]="MAINHANDSLOT"},views={}}
ns.WorkspaceModelView=V

local function readable(v)
    if type(issecretvalue)=="function" and issecretvalue(v) then return nil end
    return v
end
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b=pcall(fn,...)
    if ok then return readable(a),readable(b) end
end

-- Current and last targeted player, only while the game runs.
local function track()
    if call(UnitExists,"target")==true and call(UnitIsPlayer,"target")==true then
        local guid=call(UnitGUID,"target")
        if type(guid)=="string" then
            local name=call(UnitName,"target")
            V.target,V.targetName,V.last,V.lastName,V.lastAt=guid,name,guid,name,type(time)=="function" and time() or 0
            local raceToken=select(2,call(UnitRace,"target"))
            V.lastBody={guid=guid,name=name,race=raceToken,sex=call(UnitSex,"target"),slots={},links={}}
            return
        end
    end
    V.target,V.targetName=nil,nil
end
if CreateFrame then
    local events=CreateFrame("Frame")
    for _,e in ipairs({"PLAYER_TARGET_CHANGED","INSPECT_READY","GROUP_ROSTER_UPDATE","UNIT_MODEL_CHANGED"}) do pcall(events.RegisterEvent,events,e) end
    events:SetScript("OnEvent",function(_,event,unit)
        if event=="UNIT_MODEL_CHANGED" then
            -- other clothes or another shape: the figure of this member is built anew
            if type(unit)~="string" then return end
            local guid=call(UnitGUID,unit)
            if not guid then return end
            for _,v in ipairs(V.views) do
                if v.members and v.members:IsVisible() then
                    if unit=="player" or unit:find("^party%d$") then v:changed(unit) end
                elseif v.stage==3 and v.shownGuid==guid and v.frame:IsVisible() then v.key=nil; v:refresh() end
            end
            return
        end
        track()
        -- a fresh inspection is written to the journal a moment later
        local delay=event=="INSPECT_READY" and 1.5 or 0.1
        if C_Timer and C_Timer.After then
            C_Timer.After(delay,function() for _,v in ipairs(V.views) do if v.frame:IsVisible() then v:refresh() end end end)
        end
    end)
end

-- Snapshots of one player, oldest first.
function V.snapshots(guid)
    local out={}
    for _,r in ipairs(ns.WorkspaceProvider.records("looks")) do if r.guid==guid then out[#out+1]=r end end
    return out
end
-- Recorded players, most recent first: {guid,name,n,t}
function V.players()
    local out,by={},{}
    local list=ns.WorkspaceProvider.records("looks")
    for i=#list,1,-1 do
        local r=list[i]
        local e=by[r.guid]
        if not e then e={guid=r.guid,name=r.name,n=0,t=r.t,class=r.class}; by[r.guid]=e; out[#out+1]=e end
        e.n=e.n+1
        e.name=e.name or r.name
    end
    return out
end
-- Whom a component means right now: guid, name
function V.who(model)
    if model.who=="self" then return call(UnitGUID,"player"),call(UnitName,"player") end
    if model.who=="name" then
        -- R4-238: a row click may choose the player by the lasting number (GUID) as well
        if type(model.name)~="string" or model.name=="" then return nil end
        if model.name:find("^Player%-") then
            for _,p in ipairs(V.players()) do if p.guid==model.name then return p.guid,p.name end end
            local seen=ns.WorkspaceProvider.state.players[model.name]
            return model.name,seen and seen.name
        end
        local want=model.name:lower()
        for _,p in ipairs(V.players()) do if p.name and p.name:lower()==want then return p.guid,p.name end end
        return nil,model.name
    end
    if model.who=="target" then return V.target,V.targetName end
    if model.who=="last-target" then return V.last,V.lastName end
    if model.who=="last-kill" then
        local e=ns.WorkspaceTriggers.latest("player-kill")
        if not e then return nil end
        if e.guid then return e.guid,e.name end
        -- a duel won while the opponent was not targeted: only the name is known
        for _,p in ipairs(V.players()) do if p.name and e.name and p.name:lower()==e.name:lower() then return p.guid,p.name end end
        return nil,e.name
    end
    -- "latest": whoever is targeted now or was last is inspected as well; the record follows a moment later
    local p=V.players()[1]
    if V.target then return V.target,V.targetName end
    if V.last and (not p or (V.lastAt or 0)>=(p.t or 0)) then return V.last,V.lastName end
    if p then return p.guid,p.name end
end

function V.unitOf(guid)
    if not guid then return nil end
    if call(UnitGUID,"player")==guid then return "player" end
    for _,u in ipairs({"target","mouseover","party1","party2","party3","party4"}) do
        if call(UnitGUID,u)==guid and call(UnitIsVisible,u)~=false then return u end
    end
end

-- Dresses `model` in a recorded look; state.worn counts the pieces that fit.
local function dresser(model,rec,state)
    return function()
        call(model.Undress,model)
        local worn=0
        for i,slot in ipairs(rec.slots) do
            local source=rec.sources and rec.sources[slot]
            local what=source or rec.links[i]
            local function try(value)
                local ok,result=pcall(model.TryOn,model,value,V.WEAPON[slot])
                return ok and (result==nil or result==true or result==0)
            end
            if try(what) or (source and try(rec.links[i])) then worn=worn+1 end
        end
        state.worn=worn
    end
end
-- The best body available. unit: the player stands there; rec: recorded look.
-- Returns stage, race, sex, race name; state.dress dresses again once the body has loaded.
local function paint(model,rec,unit,state)
    state.dress=nil
    if unit then
        call(model.SetUnit,model,unit)
        local label,race=call(UnitRace,unit)
        return 3,race,call(UnitSex,unit),label
    end
    local stage=1
    call(model.SetUnit,model,"player")
    -- QA-144: the race body of the client carries skin and colours; the bare standard figure was drawn white.
    -- Unknown sex: the male body, said so in the line below.
    local female=rec.sex==3
    local id=V.RACE_ID[rec.race]
    state.method=nil
    if id and type(model.SetCustomRace)=="function" and pcall(model.SetCustomRace,model,id,female and 1 or 0) then
        stage,state.method=2,"race"
    else
        local figure=V.BODY[rec.race]
        figure=figure and (female and figure[2] or figure[1])
        if figure and type(model.SetDisplayInfo)=="function" then
            if pcall(model.SetDisplayInfo,model,figure) then stage,state.method=2,"display" else call(model.SetUnit,model,"player") end
        end
    end
    if #rec.slots>0 then state.dress=dresser(model,rec,state); state.dress() end
    if stage==2 then return stage,rec.race,rec.sex end
    local label,own=call(UnitRace,"player")
    return stage,own,call(UnitSex,"player"),label
end
local function body(frame)
    for _,kind in ipairs({"DressUpModel","PlayerModel"}) do
        local ok,m=pcall(CreateFrame,kind,nil,frame)
        if ok and m then
            -- a hidden display keeps its figure, also when the player has left in the meantime
            call(m.SetKeepModelOnHide,m,true)
            return m
        end
    end
end

-- QA-127 (owner 17.12.2026): the party side by side. Returns the units to show.
function V.group(own)
    local out={}
    if own then out[1]="player" end
    if call(IsInGroup)==true then
        for i=1,4 do if call(UnitExists,"party"..i)==true then out[#out+1]="party"..i end end
    end
    return out
end
local function createMembers(view,frame,t)
    local C=ns.WorkspaceChrome
    local members=CreateFrame("Frame",nil,frame)
    members:SetPoint("TOPLEFT",0,-22); members:SetPoint("BOTTOMRIGHT",0,0)
    members.slots={}
    view.members=members
    members.empty={SetText=function(_,text) view:say(nil,nil,text) end}
    local function slot(i)
        local s=members.slots[i]
        if s then return s end
        s={model=body(members),name=C.text(view.namesSeat or members,"small","text")}
        s.name:SetJustifyH("CENTER"); s.name:SetWordWrap(false)
        if s.model then
            s.model:EnableMouse(false)
            pcall(s.model.SetScript,s.model,"OnModelLoaded",function() if s.dress then s.dress() end; view.turn() end)
        end
        members.slots[i]=s
        return s
    end
    function members:layout()
        local w,h=self:GetWidth() or 0,self:GetHeight() or 0
        local n=self.count or 0
        if n<1 or w<=0 or h<=0 then return end
        local band=view.parts and view.parts.figNames
        local own=band and band.own and view.namesSeat
        local room=band and (band.hide or own) and 0 or 16
        for i=1,n do
            local s=self.slots[i]
            if s.model then
                s.model:ClearAllPoints()
                s.model:SetPoint("TOPLEFT",(i-1)*w/n,0)
                s.model:SetSize(w/n,math.max(1,h-room))
            end
            s.name:ClearAllPoints()
            local wide=(own and band.w or w)/n
            s.name:SetPoint("BOTTOMLEFT",view.namesSeat or self,"BOTTOMLEFT",(i-1)*wide,0)
            s.name:SetWidth(math.max(1,wide-4))
            if view.ink then view.ink("figNames",s.name,"small","text") end
        end
    end
    members:SetScript("OnSizeChanged",function(self) self:layout() end)
    function members:refresh(own)
        local units=V.group(own)
        if self.count~=#units then self.count=#units; for i=1,#units do slot(i) end; self:layout() end
        for i,unit in ipairs(units) do
            local s=slot(i)
            local guid=call(UnitGUID,unit)
            local near=unit=="player" or call(UnitIsVisible,unit)~=false
            local list=guid and V.snapshots(guid) or {}
            local rec=list[#list]
            s.name:SetText(call(UnitName,unit) or t("MODEL_UNKNOWN"))
            s.name:Show()
            -- someone who walked out of sight keeps the figure that was already shown
            local keep=guid~=nil and s.guid==guid and s.stage==3 and not near and not s.stale
            local key=table.concat({tostring(guid),tostring(near),tostring(rec and rec.seq)},"|")
            if s.model and not keep and (key~=s.key or s.stale) then
                s.key,s.guid,s.stale=key,guid,nil
                if not near and not rec then
                    rec={race=select(2,call(UnitRace,unit)),sex=call(UnitSex,unit),slots={},links={}}
                end
                s.stage=paint(s.model,rec,near and unit or nil,s)
            end
            if s.model then s.model:Show() end
        end
        for i=#units+1,#self.slots do
            local s=self.slots[i]
            if s.model then s.model:Hide() end
            s.name:Hide(); s.key,s.guid,s.stage=nil,nil,nil
        end
        self.empty:SetText(#units==0 and t("MODEL_NO_GROUP") or "")
    end
    return members
end

-- QA-133: the client draws all 3D figures into the same depth. A figure under a game window with a figure of its own
-- (character, inspection, dressing room) cut holes into it. Figures are hidden while such a window lies over them.
local ORDER={BACKGROUND=1,LOW=2,MEDIUM=3,HIGH=4,DIALOG=5,FULLSCREEN=6,FULLSCREEN_DIALOG=7,TOOLTIP=8}
local WINDOWS={"InspectFrame","CharacterFrame","DressUpFrame","SideDressUpFrame","WorldMapFrame","GameMenuFrame"}
local function windows()
    local out,seen={},{}
    local function add(name)
        local f=type(name)=="string" and _G[name]
        if type(f)=="table" and not seen[f] and type(f.GetRect)=="function" and f.IsVisible and f:IsVisible()==true then seen[f]=true; out[#out+1]=f end
    end
    for _,name in ipairs(WINDOWS) do add(name) end
    for name in pairs(type(UIPanelWindows)=="table" and UIPanelWindows or {}) do add(name) end
    for _,name in ipairs(type(UISpecialFrames)=="table" and UISpecialFrames or {}) do add(name) end
    return out
end
local function screenRect(f)
    local l,b,w,h=f:GetRect()
    local s=f:GetEffectiveScale()
    if type(readable(l))~="number" or type(readable(w))~="number" or type(s)~="number" then return nil end
    return l*s,b*s,(l+w)*s,(b+h)*s
end
function V.covered(frame)
    local l,b,r,t=screenRect(frame)
    if not l then return false end
    local own=ORDER[frame:GetFrameStrata()] or 3
    for _,f in ipairs(windows()) do
        if (ORDER[f:GetFrameStrata()] or 3)>=own then
            local x0,y0,x1,y1=screenRect(f)
            if x0 and x0<r and x1>l and y0<t and y1>b then
                local up=frame
                while up and up~=f do up=up:GetParent() end
                if not up then return true end
            end
        end
    end
    return false
end

function V.create(parent,t,menu,card)
    local view={zoom=1,facing=0}
    -- R4-190: name, arrows, every text and every button are parts of the element (Workspace/Parts.lua) and sit in
    -- boxes of their own, so each can be moved, reworded, coloured, hidden and deleted
    local function seat(id)
        local b=card and rawget(card,"box") and rawget(card.box,id)
        if not b and card and rawget(card,"box") then b=CreateFrame("Frame",nil,card); card.box[id]=b end
        if not b then b=CreateFrame("Frame",nil,parent); b:SetSize(80,14); b:SetPoint("TOPLEFT",0,0) end
        view.seats=view.seats or {}
        view.seats[b]=true
        return b
    end
    V.views[#V.views+1]=view
    local frame=CreateFrame("Frame",nil,parent)
    frame:SetAllPoints(parent)
    view.frame=frame
    local C,Theme=ns.WorkspaceChrome,ns.Theme
    local model=body(frame)
    view.model=model
    view.namesSeat=card and rawget(card,"box") and seat("figNames") or nil
    view.name=Theme.CreateButton(seat("figName"),"",150,20,"default",function(self)
        if view:isGroup() then
            return ns.UI.Standalone.BoardPopup(self,{
                {t(view:withSelf() and "MODEL_GROUP_WITHOUT_SELF" or "MODEL_GROUP_WITH_SELF"),function()
                    local own=not view:withSelf()
                    if view.item then view.item.figureSelf=own else view.own=own end
                    view:refresh()
                end},
                {t(view.controlsHidden and "MODEL_SHOW_CONTROLS" or "MODEL_HIDE_CONTROLS"),function()
                    view.controlsHidden=not view.controlsHidden
                    if view.item then view.item.figureControlsHidden=view.controlsHidden or nil end
                    view:updateControls()
                end}})
        end
        local entries={{t("MODEL_AUTO"),function() view:setMode(nil) end},
            {t("MODEL_TARGET"),function() view:setMode("target") end},
            {t("MODEL_LAST_TARGET"),function() view:setMode("last-target") end},
            {t(view.controlsHidden and "MODEL_SHOW_CONTROLS" or "MODEL_HIDE_CONTROLS"),function()
                view.controlsHidden=not view.controlsHidden
                if view.item then view.item.figureControlsHidden=view.controlsHidden or nil end
                view:updateControls()
            end}}
        for i,p in ipairs(V.players()) do
            if i>25 then break end
            entries[#entries+1]={(p.name or t("MODEL_UNKNOWN")).." ("..p.n..")",function() view:choose(p.guid) end}
        end
        ns.UI.Standalone.BoardPopup(self,entries)
    end)
    view.name:ClearAllPoints(); view.name:SetAllPoints(seat("figName"))
    Theme.SetTip(view.name,t("MODEL_PICK_TIP"))
    view.prev=Theme.CreateButton(seat("figPrev"),"<",22,20,"default",function() view:step(-1) end)
    view.prev:SetAllPoints(view.prev:GetParent())
    view.next=Theme.CreateButton(seat("figNext"),">",22,20,"default",function() view:step(1) end)
    view.next:SetAllPoints(view.next:GetParent())
    for _,id in ipairs({"figTime","figRace","figLook"}) do
        local line=C.text(seat(id),"small","muted")
        line:SetAllPoints(line:GetParent()); line:SetJustifyH("LEFT"); line:SetJustifyV("MIDDLE"); line:SetWordWrap(false)
        view[id]=line
        if card then card[id]=line end
    end
    if card then card.figName=view.name.label end
    -- time, race and state of the look: three texts
    function view:say(when,race,look)
        self.figTime:SetText(when or ""); self.figRace:SetText(race or ""); self.figLook:SetText(look or "")
        self.said=table.concat({when or "",race or "",look or ""}," · ")
    end
    -- The figure takes the room of the name row and of the two lines below as soon as nothing stands there any more.
    function view:arrange(parts)
        parts=parts or {}
        local function there(...)
            for _,id in ipairs({...}) do local r=parts[id]; if not r or r.attached and not r.hide then return true end end
            return false
        end
        self.parts=parts
        local top=there("figName","figPrev","figNext") and 22 or 0
        local bottom=there("figTime","figRace","figLook") and 30 or 0
        if model then model:ClearAllPoints(); model:SetPoint("TOPLEFT",0,-top); model:SetPoint("BOTTOMRIGHT",0,bottom) end
        if self.members then
            self.members:ClearAllPoints(); self.members:SetPoint("TOPLEFT",0,-top); self.members:SetPoint("BOTTOMRIGHT",0,0)
            self.members:layout()
        end
    end
    if model then
        model:SetPoint("TOPLEFT",0,-22); model:SetPoint("BOTTOMRIGHT",0,30)
        local function turn()
            call(model.SetFacing,model,view.facing)
            -- a turned element (WorkspaceTurn) tilts its figure as well
            if rawget(model,"tilt") then call(model.SetRoll,model,model.tilt) end
            call(model.SetCamDistanceScale,model,1/view.zoom)
            for _,s in ipairs(view.members and view.members.slots or {}) do
                if s.model then
                    call(s.model.SetFacing,s.model,view.facing)
                    if rawget(s.model,"tilt") then call(s.model.SetRoll,s.model,s.model.tilt) end
                    call(s.model.SetCamDistanceScale,s.model,1/view.zoom)
                end
            end
        end
        view.turn=turn
        model:EnableMouse(false)
        view.controls={}
        local actions={
            {"left","MODEL_ROTATE_LEFT",function() view.facing=view.facing-0.35 end},
            {"right","MODEL_ROTATE_RIGHT",function() view.facing=view.facing+0.35 end},
            {"–","MODEL_ZOOM_OUT",function() view.zoom=math.max(0.6,view.zoom/1.15) end},
            {"+","MODEL_ZOOM_IN",function() view.zoom=math.min(3,view.zoom*1.15) end},
        }
        for i,action in ipairs(actions) do
            local arrow=action[1]=="left" or action[1]=="right"
            local control=Theme.CreateButton(seat(({"figLeft","figRight","figOut","figIn"})[i]),arrow and "" or action[1],22,20,"default",function() action[3](); turn() end)
            if arrow then
                control.arrow=Theme.TurnIcon(control,12,"text",action[1]=="left")
                -- QA-145: held down, the figure keeps turning; a single click still steps once
                if control.HookScript then
                    local dir=action[1]=="left" and -1 or 1
                    control:HookScript("OnMouseDown",function(_,key) if key==nil or key=="LeftButton" then view.held,view.heldFor=dir,0 end end)
                    control:HookScript("OnMouseUp",function() view.held=nil end)
                    control:HookScript("OnHide",function() view.held=nil end)
                end
            end
            control.ovForward=true
            control:SetAllPoints(control:GetParent())
            Theme.SetTip(control,t(action[2]))
            view.controls[i]=control
        end
        -- the body arrives later than the call: dress again as soon as it is there
        pcall(model.SetScript,model,"OnModelLoaded",function() if view.dress then view.dress(); turn() end end)
    end

    -- hides the figures under a game window and brings them back
    function view:cover(on)
        if (self.hiddenFigures or false)==on then return end
        self.hiddenFigures=on
        local group=self:isGroup()
        if model then model:SetShown(not on and not group and (self.stage or 0)>0) end
        for i,s in ipairs(self.members and self.members.slots or {}) do
            if s.model then s.model:SetShown(not on and group and i<=(self.members.count or 0)) end
        end
        if not on and self.paintedCovered then
            self.paintedCovered,self.key=nil,nil
            for _,s in ipairs(self.members and self.members.slots or {}) do s.stale=true end
            self:refresh()
        end
    end
    local waited=0
    -- QA-145: about a third of a turn per second while a turn button is held
    V.HOLD_DELAY,V.HOLD_SPEED=0.3,2.2
    frame:SetScript("OnUpdate",function(_,dt)
        dt=tonumber(dt) or 0
        if view.held and view.turn then
            view.heldFor=(view.heldFor or 0)+dt
            if view.heldFor>V.HOLD_DELAY then view.facing=view.facing+view.held*V.HOLD_SPEED*dt; view.turn() end
        end
        waited=waited+dt
        if waited<0.25 then return end
        waited=0
        view:cover(V.covered(frame))
    end)

    function view:step(d)
        if not self.list or #self.list==0 then return end
        self.index=math.max(1,math.min(#self.list,(self.index or #self.list)+d))
        if self.index==#self.list then self.index=nil end
        self:refresh()
    end

    function view:isGroup() return self.def~=nil and self.def.who=="group" end
    function view:withSelf()
        local own=self.item and self.item.figureSelf
        if own==nil then own=self.own end
        if own==nil then own=self.def and self.def.self==true end
        return own
    end
    function view:changed(unit)
        local guid=call(UnitGUID,unit)
        for _,s in ipairs(self.members.slots) do if s.guid==guid then s.stale=true end end
        self:refresh()
    end
    function view:draw()
        local def=self.def
        if model and self:isGroup() then
            local group=self.members or createMembers(self,frame,t)
            model:Hide(); self.prev:Hide(); self.next:Hide(); self:say()
            self.name:SetLabel(t("MODEL_GROUP"))
            group:Show()
            group:refresh(self:withSelf())
            self.turn()
            if self.hiddenFigures then
                self.paintedCovered=true
                for _,s in ipairs(group.slots) do if s.model then s.model:Hide() end end
            end
            self.key=nil
            return
        end
        if self.members and self.members:IsShown() then
            self.members:Hide()
            self.prev:SetShown(not self.locked); self.next:SetShown(not self.locked)
        end
        if not def or not model then
            self:say(nil,nil,t("MODEL_NONE"))
            return
        end
        track()
        local mode=self.mode or def.who
        local guid,name=self.pick,nil
        if not guid then guid,name=V.who(self.mode and {who=self.mode} or def) end
        self.list=guid and V.snapshots(guid) or {}
        if self.index and self.index>#self.list then self.index=nil end
        local rec=self.list[self.index or #self.list]
        local unit=V.unitOf(guid)
        -- QA-133: whoever stands there is shown as they are, whichever way they were chosen; only an older look
        -- picked with < is put on a substitute
        local current=unit~=nil and not self.index
        if not rec and mode=="last-kill" then
            local e=ns.WorkspaceTriggers.latest("player-kill")
            if e then rec={guid=e.guid,name=e.name,race=e.race,sex=e.sex,slots={},links={}} end
        end
        if not rec and V.lastBody and V.lastBody.guid==guid then rec=V.lastBody end
        name=name or rec and rec.name or t("MODEL_UNKNOWN")
        self.name:SetLabel(guid and name or t("MODEL_PICK"))
        self.prev:SetEnabled(#self.list>1 and (self.index or #self.list)>1)
        self.next:SetEnabled(self.index~=nil)
        -- the same picture again would restart the animation
        local key=table.concat({tostring(guid),tostring(rec and rec.seq),tostring(unit),tostring(self.index),tostring(mode),tostring(current)},"|")
        if key==self.key then return end
        -- the player is gone (no longer targeted, out of sight): the figure already shown stays
        if self.stage==3 and not unit and guid and self.shownGuid==guid and not self.index then return end
        self.key,self.shownGuid=key,guid
        self.dress=nil
        if not (guid or mode=="last-kill" and rec) or not (current or rec) then
            model:Hide()
            self.stage=0
            self:say(nil,nil,t(mode=="target" and "MODEL_NO_TARGET" or mode=="last-kill" and "MODEL_NO_KILL" or "MODEL_EMPTY"))
            return
        end
        model:Show()
        local shownRace,shownSex,shownRaceLabel
        self.stage,shownRace,shownSex,shownRaceLabel=paint(model,rec,current and unit or nil,self)
        self.turn()
        if self.hiddenFigures then self.paintedCovered=true; model:Hide() end
        local P,L=ns.WorkspaceProvider,ns.Locale.lang()
        local when,kin
        if rec and rec.t and not current then
            when=(date or os.date)(L=="de" and "%d.%m.%Y %H:%M" or "%Y-%m-%d %H:%M",rec.t)
            if #self.list>1 then when=when.." ("..(self.index or #self.list).."/"..#self.list..")" end
        elseif current then when=t("MODEL_NOW") end
        if type(shownRace)=="string" or type(shownRaceLabel)=="string" then
            local raceName=type(shownRaceLabel)=="string" and shownRaceLabel or P.keyLabel("race",shownRace,L)
            kin=raceName..(type(shownSex)=="number" and shownSex>1 and ", "..P.keyLabel("sex",shownSex,L) or "")
        else kin=t("MODEL_UNKNOWN_RACE") end
        self:say(when,kin,t(self.stage==1 and rec and not current and rec.race and "MODEL_STAGE1_CLIENT" or "MODEL_STAGE"..self.stage))
        if ns.Diag and ns.Diag.info then
            ns.Diag.info("workspace","figure stage=%d method=%s slots=%d worn=%d sources=%s race=%s sex=%s",self.stage,tostring(self.method),rec and #rec.slots or -1,self.worn or -1,
                tostring(rec and rec.sources~=nil),tostring(rec and rec.race),tostring(rec and rec.sex))
        end
    end
    -- target changes and new records come between two drawings of the element
    function view:refresh()
        if card then ns.WorkspaceTurn.redraw(card,function() self:draw() end) else self:draw() end
    end
    -- The chosen player stays with this placement. The key is not part of shared workspaces.
    function view:choose(guid)
        self.pick,self.index=guid,nil
        if self.item then self.item.figure=guid end
        self:refresh()
    end
    function view:setMode(mode)
        self.mode=mode
        if self.item then self.item.figureMode=mode end
        self:choose(nil)
    end
    function view:updateControls()
        for _,button in ipairs(self.controls or {}) do button:SetShown(not self.controlsHidden) end
    end
    -- Lock the HUD position. Only the optional model controls remain interactive.
    function view:lock(locked)
        self.locked=locked
        local group=self:isGroup()
        -- a name that has a place of its own stays readable on a fixed display
        local own=self.parts and self.parts.figName and self.parts.figName.own
        self.name:SetShown(not locked or own==true)
        self.name:EnableMouse(not locked)
        for _,b in ipairs({self.prev,self.next}) do b:SetShown(not locked and not group) end
        self:updateControls()
    end
    function view:show(def,item)
        if self.def~=def or self.item~=item then
            self.def,self.item,self.key,self.index,self.shownGuid=def,item,nil,nil,nil
            self.pick=item and type(item.figure)=="string" and item.figure or nil
            local mode=item and item.figureMode
            self.mode=(mode=="target" or mode=="last-target") and mode or nil
            self.controlsHidden=item and item.figureControlsHidden==true
            self:updateControls()
        end
        self:refresh()
    end
    return view
end
