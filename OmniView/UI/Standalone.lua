local _,ns=...
-- P6.4 The new OmniView window (standalone interface), the workspace frame: top bar with
-- workspace tabs, colour orbs and recording state; navigation workspace, HUD, recording, storage, export, options.
-- Opened by /omniview, /ov and the minimap button (UI/Launcher.lua).
-- M4d: sizes of the prototype frame (title bar 48, rail 72, footer 27); the window can be resized.
local S={WIDTH=1060,HEIGHT=680,NAV=72,TITLE=48,BRAND_W=136,FOOT=27,MIN_W=860,MIN_H=560,pages={},order={}}
ns.UI=ns.UI or {}
ns.UI.Standalone=S

local function L() return ns.Locale end
local function T(key,...) return ns.Locale.get(key,...) end

local function ui()
    OmniViewDB=OmniViewDB or {}
    if type(OmniViewDB.ui)~="table" then OmniViewDB.ui={} end
    return OmniViewDB.ui
end

-- Pages register themselves: build(parent) once, refresh() on every show.
function S.RegisterPage(id,labelKey,build,refresh)
    if not S.pages[id] then S.order[#S.order+1]=id end
    S.pages[id]={id=id,label=labelKey,build=build,refresh=refresh}
end

-- navigation order of the window. Pages registered under other ids are not shown.
S.NAV_ORDER={"workspace","hud","recording","storage","export","options","help"}

-- Workspaces (tabs in the top bar). OmniViewDB.workspace = {workspaces={{id,name?,profile?}}, active, next, library}
-- (Workspace/Spec.lua, S.savedState). A workspace without a name shows the localized default name.
function S.workspaceState()
    local n=ns.WorkspaceSpec.savedState()
    if type(n.workspaces)~="table" or #n.workspaces==0 then
        n.workspaces,n.active,n.next={{id=1,items={}}},1,2
    end
    return n
end
function S.workspaceName(ws,index)
    if type(ws.name)=="string" and ws.name~="" then
        -- QA-014: a name OmniView gave itself follows the language, a name of the player stays
        local st=ws.starter and ns.WorkspaceSpec and ns.WorkspaceSpec.starter(ws.starter)
        if st and (ws.name==st.de or ws.name==st.en) then return ns.Locale.lang()=="de" and st.de or st.en end
        if not (index==1 and (ws.name==ns.Locale.TEXT.de.WS_DEFAULT or ws.name==ns.Locale.TEXT.en.WS_DEFAULT)) then return ws.name end
    end
    return index==1 and T("WS_DEFAULT") or T("WS_NUMBER",index)
end
-- R4-111/R4-86 (owner 13./14.12.2026): character profiles. A workspace or HUD display can belong to some
-- characters only (x.chars = {[player GUID]=true}); on other characters it is neither shown nor computed.
-- The GUIDs stay in the SavedVariables (export and sharing copy only whitelisted keys).
function S.charKey()
    local ok,guid=pcall(UnitGUID or function() end,"player")
    return ok and type(guid)=="string" and guid~="" and guid or nil
end
function S.forThisChar(x)
    if type(x)~="table" or type(x.chars)~="table" or next(x.chars)==nil then return true end
    local key=S.charKey()
    return key==nil or x.chars[key]==true
end
function S.onlyThisChar(x) return type(x)=="table" and type(x.chars)=="table" and next(x.chars)~=nil end
-- on=true: this character only; on=false: all characters; on="add": this character as well
function S.setCharProfile(x,on)
    local key=S.charKey()
    if type(x)~="table" or not key then return false end
    if on=="add" then x.chars=type(x.chars)=="table" and x.chars or {}; x.chars[key]=true
    elseif on then x.chars={[key]=true}
    else x.chars=nil end
    return true
end
-- Workspaces of this character with their place in the list; all of them when none is left.
function S.visibleWorkspaces()
    local n,out=S.workspaceState(),{}
    for i,ws in ipairs(n.workspaces) do if S.forThisChar(ws) then out[#out+1]={ws=ws,index=i} end end
    if #out==0 then for i,ws in ipairs(n.workspaces) do out[#out+1]={ws=ws,index=i} end end
    return out
end
-- Keep long lists usable in both the header menu and the import destination picker.
function S.workspaceChoices(entries,onChoose,except)
    local choices={}
    for _,entry in ipairs(entries) do
        local dest=entry.ws
        if dest~=except then
            choices[#choices+1]={S.workspaceName(dest,entry.index),function() onChoose(dest) end}
        end
    end
    if #choices<=10 then return choices end
    local groups={}
    for i=1,#choices,8 do
        local last=math.min(i+7,#choices)
        local sub={}
        for j=i,last do sub[#sub+1]=choices[j] end
        groups[#groups+1]={i.."–"..last,sub=sub}
    end
    return groups
end
function S.activeWorkspace()
    local n=S.workspaceState()
    local visible=S.visibleWorkspaces()
    for _,v in ipairs(visible) do if v.ws.id==n.active then return v.ws,v.index end end
    n.active=visible[1].ws.id
    return visible[1].ws,visible[1].index
end
S.MAX_WORKSPACES=48
-- the limit counts the tabs this character sees (R4-111)
function S.workspaceRoom() return #S.visibleWorkspaces()<S.MAX_WORKSPACES end
function S.addWorkspace(name)
    local n=S.workspaceState()
    if not S.workspaceRoom() then return nil end
    local ws={id=n.next,name=name,items={}}
    n.next=n.next+1
    n.workspaces[#n.workspaces+1]=ws
    n.active=ws.id
    return ws
end
function S.renameWorkspace(id,name)
    for _,ws in ipairs(S.workspaceState().workspaces) do
        if ws.id==id then
            name=type(name)=="string" and name:gsub("^%s+",""):gsub("%s+$",""):sub(1,24) or ""
            ws.name=name~="" and name or nil
        end
    end
end
function S.removeWorkspace(id)
    local n=S.workspaceState()
    if #n.workspaces<=1 then return false end
    for i,ws in ipairs(n.workspaces) do
        if ws.id==id then table.remove(n.workspaces,i); break end
    end
    if n.active==id then n.active=n.workspaces[1].id end
    return true
end
function S.selectWorkspace(id)
    S.workspaceState().active=id
    S.RefreshTabs()
    S.Select("workspace")
end

local function topTab(parent,label,onClick)
    return ns.WorkspaceChrome.titleTab(parent,label,onClick)
end

-- A small round-looking colour swatch (the client has no circles without a texture: a square with
-- a border is the honest fallback).
local function orb(parent,tooltip,onClick)
    local Theme=ns.Theme
    local b=CreateFrame("Button",nil,parent,Theme.BACKDROP_TEMPLATE)
    b:SetSize(18,18)
    Theme.ApplyBackdrop(b,"header","edge")
    local swatch=b:CreateTexture(nil,"ARTWORK")
    swatch:SetPoint("TOPLEFT",2,-2); swatch:SetPoint("BOTTOMRIGHT",-2,2)
    swatch:SetTexture("Interface\\Buttons\\WHITE8x8")
    b.swatch=swatch
    function b:SetHex(hex)
        local N=ns.WorkspaceTheme
        if N and N.valid(hex) then swatch:SetVertexColor(N.rgb(hex)) end
        self.hex=hex
    end
    b:SetScript("OnClick",onClick)
    b:SetScript("OnEnter",function(self) Theme.SetBorderColor(self,"accent") end)
    b:SetScript("OnLeave",function(self) Theme.SetBorderColor(self,"edge") end)
    Theme.SetTip(b,tooltip,"ANCHOR_BOTTOM")
    return b
end

local function pickColor(button,setter)
    local N=ns.WorkspaceTheme
    N.pick(button.hex,function(hex) button:SetHex(hex) end,function(hex)
        if hex then setter(hex); S.Rebuild() else N.apply(); S.RefreshHeader() end
    end)
end

local function renamePopup(ws,index)
    if type(StaticPopupDialogs)~="table" or type(StaticPopup_Show)~="function" then return end
    StaticPopupDialogs.OMNIVIEW_WORKSPACE_RENAME={
        text=T("WS_RENAME"),button1=OKAY or "OK",button2=CANCEL or T("CANCEL"),
        hasEditBox=true,maxLetters=24,timeout=0,whileDead=true,hideOnEscape=true,preferredIndex=3,
        OnShow=function(self) local box=self.editBox or self.EditBox; if box then box:SetText(S.workspaceName(ws,index)); box:HighlightText() end end,
        OnAccept=function(self) local box=self.editBox or self.EditBox; S.renameWorkspace(ws.id,box and box:GetText()); S.RefreshTabs() end,
        EditBoxOnEnterPressed=function(self) local p=self:GetParent(); S.renameWorkspace(ws.id,self:GetText()); S.RefreshTabs(); p:Hide() end,
    }
    StaticPopup_Show("OMNIVIEW_WORKSPACE_RENAME")
end

-- Cursor pixels and offsets of the menu can have different UI scales.
function S.AtCursor(menu)
    if type(GetCursorPosition)~="function" then return false end
    local x,y=GetCursorPosition()
    local scale=menu:GetEffectiveScale()
    if type(x)~="number" or type(y)~="number" or type(scale)~="number" or scale<=0 then return false end
    menu:SetClampedToScreen(true)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",x/scale,y/scale)
    return true
end

local function tabMenu(tab,ws,index)
    S.CloseWindowChildren()
    local menu=S.header.workspaceMenu
    if not menu then
        local Theme=ns.Theme
        menu=CreateFrame("Frame",nil,S.header,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(menu,"panel","accent")
        menu:SetFrameStrata("DIALOG")
        menu:EnableMouse(true)
        menu:SetSize(220,242)
        menu.buttons={}
        local function option(key,fn)
            local button=Theme.CreateButton(menu,T(key),204,22,"default",function()
                menu:Hide()
                fn(menu.ws,menu.index)
            end)
            button:SetPoint("TOPLEFT",8,-6-#menu.buttons*26)
            menu.buttons[#menu.buttons+1]=button
            return button
        end
        option("WS_RENAME",renamePopup)
        -- R4-222: everything about passing on is in one window
        option("WS_SEND",function(w) S.ShareWorkspace(w) end)
        menu.duplicate=option("WS_DUP",function(w,i)
            local copy=ns.WorkspaceSpec.copy(w)
            local dest=S.addWorkspace(T("WS_COPY",S.workspaceName(w,i)))
            if dest then
                copy.id,copy.name=dest.id,dest.name
                local list=S.workspaceState().workspaces
                list[#list]=copy
                S.selectWorkspace(copy.id)
            end
        end)
        -- R4-111: this workspace only on this character, or on all again
        menu.chars=option("WS_ONLY_CHAR",function(w)
            S.setCharProfile(w,not S.onlyThisChar(w))
            S.RefreshTabs()
        end)
        menu.remove=option("WS_REMOVE",function(w)
            if type(StaticPopup_Show)~="function" then return end
            StaticPopupDialogs.OMNIVIEW_WORKSPACE_DELETE={text=T("WS_DELETE"),button1=T("WS_REMOVE"),
                button2=CANCEL or T("CANCEL"),timeout=0,whileDead=true,hideOnEscape=true,
                OnAccept=function() if S.removeWorkspace(w.id) then S.RefreshTabs(); S.Select("workspace") end end}
            StaticPopup_Show("OMNIVIEW_WORKSPACE_DELETE")
        end)
        S.header:HookScript("OnHide",function() menu:Hide() end)
        S.header.workspaceMenu=menu
    end
    menu.ws,menu.index=ws,index
    menu.duplicate:SetEnabled(S.workspaceRoom())
    menu.remove:SetEnabled(#S.workspaceState().workspaces>1)
    menu.chars:SetLabel(T(S.onlyThisChar(ws) and "WS_ALL_CHARS" or "WS_ONLY_CHAR"))
    menu.chars:SetEnabled(S.charKey()~=nil)
    menu:SetHeight(14+#menu.buttons*26)
    menu:ClearAllPoints()
    if not S.AtCursor(menu) then menu:SetPoint("TOPLEFT",tab,"BOTTOMLEFT",0,0) end
    S.ShowPopup(menu)
end

local function header(frame)
    local Theme,C=ns.Theme,ns.WorkspaceChrome
    local h=Theme.CreatePanel(frame,"header","none")
    h:SetPoint("TOPLEFT",1,-1); h:SetPoint("TOPRIGHT",-1,-1); h:SetHeight(S.TITLE)
    h:EnableMouse(true)
    h:SetScript("OnMouseDown",function(_,button) if button=="LeftButton" then frame:StartMoving() end end)
    h:SetScript("OnMouseUp",function() frame:StopMovingOrSizing(); S.SavePosition() end)
    local rule=C.rule(h,false,"border")
    rule:SetPoint("BOTTOMLEFT"); rule:SetPoint("BOTTOMRIGHT")
    -- R4-05: the OmniView wordmark (Media/Wordmark.tga, 512x128, artwork 508x109 from the owner's logo)
    local brand=h:CreateTexture(nil,"ARTWORK")
    brand:SetTexture(Theme.WordmarkPath())
    brand:SetSize(S.BRAND_W,S.BRAND_W/4)
    brand:SetPoint("LEFT",10,0)
    h.title=brand
    h.sep=C.rule(h,true,"border")
    h.sep:SetPoint("LEFT",brand,"RIGHT",10,0); h.sep:SetHeight(26)
    h.close=Theme.CreateCloseButton(h,S.Hide)
    h.close:SetPoint("RIGHT",-12,0)
    local N=ns.WorkspaceTheme
    h.accentOrb=orb(h,T("ORB_ACCENT"),function(self) pickColor(self,N.setAccent) end)
    h.accentOrb:SetPoint("RIGHT",h.close,"LEFT",-14,0)
    h.mainOrb=orb(h,T("ORB_MAIN"),function(self) pickColor(self,N.setMain) end)
    h.mainOrb:SetPoint("RIGHT",h.accentOrb,"LEFT",-6,0)
    -- R4-118 (owner 14.12.2026): language as flag and DE/EN beside the colours, as in the Companion
    local L=ns.Locale
    local lang=CreateFrame("Button",nil,h,Theme.BACKDROP_TEMPLATE)
    lang:SetSize(52,20)
    Theme.ApplyBackdrop(lang,"header","edge")
    local flag=lang:CreateTexture(nil,"ARTWORK")
    flag:SetSize(20,10); flag:SetPoint("LEFT",6,0)
    flag:SetTexture(Theme.MEDIA..(L.lang()=="de" and "FlagDE" or "FlagEN"))
    local code=C.text(lang,"small","text")
    code:SetPoint("LEFT",flag,"RIGHT",5,0); code:SetText(L.lang()=="de" and "DE" or "EN")
    lang:SetScript("OnClick",function()
        OmniViewDB=OmniViewDB or {}
        OmniViewDB.ui=type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
        OmniViewDB.ui.lang=L.lang()=="de" and "en" or "de"
        S.Rebuild()
    end)
    lang:SetScript("OnEnter",function(self) Theme.SetBorderColor(self,"accent") end)
    lang:SetScript("OnLeave",function(self) Theme.SetBorderColor(self,"edge") end)
    Theme.SetTip(lang,function() return T("LANG_SWITCH") end,"ANCHOR_BOTTOM")
    lang:SetPoint("RIGHT",h.mainOrb,"LEFT",-10,0)
    h.lang=lang
    -- R4-119 (owner 14.12.2026): reporting is reachable from every page
    h.report=Theme.CreateButton(h,T("REP_OPEN"),70,20,"default",function() S.OpenReport() end)
    h.report:SetPoint("RIGHT",lang,"LEFT",-10,0)
    Theme.SetTip(h.report,function() return T("REP_OPEN_TIP") end,"ANCHOR_BOTTOM")
    -- R4-231 (owner 21.12.2026): "die Tour muss wesentlich besser zu finden sein": always in the title bar,
    -- glowing until it has been started once
    h.tour=Theme.CreateButton(h,T("TOUR_HEAD"),86,20,"primary",function() ns.UI.Tour.Start() end)
    h.tour:SetPoint("RIGHT",h.report,"LEFT",-8,0)
    Theme.SetTip(h.tour,function() return T("TOUR_HEAD_TIP") end,"ANCHOR_BOTTOM")
    h.status=C.text(h,"meta","good")
    h.status:SetPoint("RIGHT",h.tour,"LEFT",-14,0); h.status:SetJustifyH("RIGHT"); h.status:SetJustifyV("MIDDLE")
    h.tabs={}
    h.workspaceMenu=false
    -- M8: "+" offers an empty standard workspace or a starter for an archetype
    h.add=topTab(h,"+",function(self) S.OpenNewWorkspaceMenu(self) end)
    h.more=topTab(h,"…",function(self)
        local entries=S.workspaceChoices(S.visibleWorkspaces(),function(dest) S.selectWorkspace(dest.id) end)
        S.BoardPopup(self,entries)
    end)
    ns.Theme.SetTip(h.more,T("WS_MORE"))
    h.more:Hide()
    return h
end

-- the tour button glows until the tour has been started once
function S.MarkTour()
    local h=S.header
    local ui=type(OmniViewDB)=="table" and type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
    if h and h.tour then ns.Theme.SetPulse(h.tour,not ui.tourSeen) end
end

local function applyStarter(ws,id)
    return ns.WorkspaceSpec.applyStarter(ws,id,ns.Locale.lang(),ns.WorkspaceMapView.hereMap)
end

-- R4-195 (owner 20.12.2026): a new workspace is empty or one of the templates; the old standard page is gone.
function S.NewWorkspace(starter)
    local ws=S.addWorkspace()
    if not ws then return nil end
    if starter then applyStarter(ws,starter) end
    S.RefreshTabs(); S.Select("workspace")
    return ws
end
-- Swap only the untouched first tab (empty, or the standard page of earlier versions) on first setup. A later setup reuses
-- visible starter tabs and leaves any player-created page in place.
local function untouchedWorkspace()
    local state,Spec,L=S.workspaceState(),ns.WorkspaceSpec,ns.WorkspaceLayout
    local ws=state.workspaces[1]
    if #state.workspaces~=1 or ws.id~=1 or ws.name or ws.starter or ws.chars
        or ws.range and ws.range~="session" or ws.scope=="all" or ws.scopeActor or ws.where or ws.select or ws.controls then return end
    for _,hud in pairs(state.hud or {}) do if type(hud)=="table" then return end end
    if ws.pages then
        local page=ws.pages[1]
        if #ws.pages~=1 or page.name or page.layout~="grid" or next(page.notes or {}) then return end
    end
    if ws.items and #ws.items>0 then
        local defaults=L.ensure(Spec.items({}),function(item) return L.kindOf(Spec.get(item.ref)) end)
        if #ws.items~=#defaults then return end
        for i,item in ipairs(ws.items) do
            local default=defaults[i]
            if item.ref~=default.ref then return end
            for key in pairs(item) do if key~="ref" and key~="pos" and key~="uid" then return end end
            if item.pos then
                for _,key in ipairs({"x","y","w","h"}) do if item.pos[key]~=default.pos[key] then return end end
            end
        end
    end
    return ws
end

function S.OpenStarterWorkspaces(kind,firstSetup)
    local Spec=ns.WorkspaceSpec
    local selected=Spec.starter(kind)
    if kind~="mixed" and not selected then return nil end
    local visible=S.visibleWorkspaces()
    local existing={}
    for _,entry in ipairs(visible) do
        if entry.ws.starter then existing[entry.ws.starter]=entry.ws end
    end
    local starters={selected}
    if not selected then for _,st in ipairs(Spec.STARTERS) do if st.first then starters[#starters+1]=st end end end
    local spare=firstSetup and untouchedWorkspace()
    local needed=0
    for _,starter in ipairs(starters) do if not existing[starter.id] then needed=needed+1 end end
    if #visible+needed-(spare and 1 or 0)>S.MAX_WORKSPACES then return nil end
    local first
    for _,starter in ipairs(starters) do
        local ws=existing[starter.id]
        if not ws then
            ws=spare or S.addWorkspace()
            spare=nil
            applyStarter(ws,starter.id)
        end
        first=first or ws
    end
    S.workspaceState().active=first.id
    S.RefreshTabs(); S.Select("workspace")
    return first
end

function S.OpenNewWorkspaceMenu(anchor)
    local Spec=ns.WorkspaceSpec
    local full=not S.workspaceRoom()
    local entries={{T("WS_NEW_EMPTY"),function() S.NewWorkspace() end,not full}}
    local lang=ns.Locale.lang and ns.Locale.lang() or "de"
    -- R4-247: one list in groups, what shows something at once on top
    for _,group in ipairs(Spec and Spec.STARTER_GROUPS or {}) do
        entries[#entries+1]={lang=="en" and group[3] or group[2],head=true,tip=group[4][lang=="en" and 2 or 1]}
        for _,st in ipairs(Spec.STARTERS) do
            if st.group==group[1] then
                entries[#entries+1]={lang=="en" and st.en or st.de,function() S.NewWorkspace(st.id) end,not full,symbol=st.icon,tip=st.about[lang=="en" and 2 or 1]}
            end
        end
    end
    return S.BoardPopup(anchor or S.header.add,entries)
end
function S.RefreshTabs()
    local h=S.header
    if not h then return end
    local n=S.workspaceState()
    local x=10+S.BRAND_W+10+10
    local visible=S.visibleWorkspaces()
    local total,activeIndex=0,nil
    for i,v in ipairs(visible) do
        local ws=v.ws
        local tab=h.tabs[i]
        if not tab then
            tab=topTab(h,"",function(self,button)
                local current=self.ws
                if not current then return end
                if button=="RightButton" then tabMenu(self,current,self.index)
                else
                    if h.workspaceMenu then h.workspaceMenu:Hide() end
                    S.selectWorkspace(current.id)
                end
            end)
            h.tabs[i]=tab
        end
        tab.index,tab.ws=v.index,ws
        tab:SetLabel(S.workspaceName(ws,v.index))
        tab:SetSelected(ws.id==n.active and S.active=="workspace")
        total=total+tab:GetWidth()+2
        if ws.id==n.active then activeIndex=i end
    end
    local width=S.frame and S.frame:GetWidth() or S.WIDTH
    local right=width-344-(h.status:GetStringWidth() or 0)
    local allowNew=S.workspaceRoom()
    local plusWidth=allowNew and h.add:GetWidth()+4 or 0
    local overflow=x+total+plusWidth>right
    local limit=right-plusWidth-(overflow and h.more:GetWidth()+4 or 0)
    local activeWidth=activeIndex and h.tabs[activeIndex]:GetWidth()+2 or 0
    for i=1,#visible do
        local tab=h.tabs[i]
        local tabWidth=tab:GetWidth()+2
        local reserve=activeIndex and i<activeIndex and activeWidth or 0
        if i==activeIndex or x+tabWidth+reserve<=limit then
            tab:ClearAllPoints()
            tab:SetPoint("LEFT",h,"LEFT",x,0)
            tab:Show()
            x=x+tabWidth
        else
            tab:Hide()
        end
    end
    for i=#visible+1,#h.tabs do h.tabs[i]:Hide() end
    h.more:ClearAllPoints()
    h.more:SetPoint("LEFT",h,"LEFT",x+2,0)
    h.more:SetShown(overflow)
    if overflow then x=x+h.more:GetWidth()+4 end
    h.add:ClearAllPoints()
    h.add:SetPoint("LEFT",h,"LEFT",x+2,0)
    h.add:SetShown(allowNew)
end

function S.RefreshHeader()
    local h=S.header
    if not h then return end
    local N=ns.WorkspaceTheme
    if N and N.current then h.mainOrb:SetHex(N.current.main); h.accentOrb:SetHex(N.current.accent) end
    local J,R=ns.ReloadedJournal,ns.Recording
    local status=J and J.status or "-"
    local text
    if status~="ready" then
        text=ns.Theme.Swatch("warning",8,8).." "..T("OV_STATUS",tostring(status))
    elseif R and R.settings().all==false then
        text=ns.Theme.Swatch("danger",8,8).." "..T("REC_OFF")
    else
        text=ns.Theme.Swatch("good",8,8).." "..T("REC_ACTIVE")
    end
    h.status:SetText(text)
    S.RefreshTabs()
end

function S.SavePosition()
    local f=S.frame
    if not (f and f.GetPoint) then return end
    local point,_,rel,x,y=f:GetPoint(1)
    if type(point)=="string" and type(x)=="number" then ui().position={point,rel,x,y} end
end
local function restorePosition(frame)
    local p=ui().position
    if type(p)=="table" and type(p[1])=="string" and type(p[3])=="number" and type(p[4])=="number" then
        frame:ClearAllPoints()
        frame:SetPoint(p[1],UIParent,p[2] or p[1],p[3],p[4])
    end
end

-- Window glyphs of the side rail (prototype order: workspace, HUD | recording, storage, export ... options).
S.RAIL={workspace="workspace",hud="hud",recording="recording",storage="storage",export="export",options="options"}

local function footer(frame)
    local Theme,C=ns.Theme,ns.WorkspaceChrome
    local f=Theme.CreatePanel(frame,"header","none")
    f:SetPoint("BOTTOMLEFT",1,1); f:SetPoint("BOTTOMRIGHT",-1,1); f:SetHeight(S.FOOT)
    local rule=C.rule(f,false,"border")
    rule:SetPoint("TOPLEFT"); rule:SetPoint("TOPRIGHT")
    f.left=C.text(f,"meta","muted")
    f.left:SetPoint("LEFT",12,0); f.left:SetJustifyV("MIDDLE")
    f.right=C.text(f,"meta","muted")
    f.right:SetPoint("RIGHT",-26,0); f.right:SetJustifyH("RIGHT"); f.right:SetJustifyV("MIDDLE")
    return f
end
-- Footer line of the active page (left) and a hint (right); the version when a page sets nothing.
function S.SetFooter(left,right)
    local f=S.footer
    if not f then return end
    f.left:SetText(left or "")
    f.right:SetText(right or ("v"..tostring(ns.constants and ns.constants.VERSION or "")))
end

-- Own sizing instead of StartSizing: the client keeps a clamped window on screen by pushing its left
-- edge outwards when the cursor leaves the screen (ingame report enhanced.52). Here the top left corner
-- stays fixed and width and height stop at the screen edge.
function S.ClampSize(left,top,w,h)
    local maxW,maxH=w,h
    if UIParent and UIParent.GetRight then
        local right,bottom=tonumber(UIParent:GetRight()),tonumber(UIParent:GetBottom()) or 0
        if right and left then maxW=right-left end
        if top then maxH=top-bottom end
    end
    w=math.max(S.MIN_W,math.min(w,maxW or w))
    h=math.max(S.MIN_H,math.min(h,maxH or h))
    return math.floor(w),math.floor(h)
end
local function sizeGrip(frame)
    local grip=CreateFrame("Button",nil,frame)
    grip:SetSize(16,16); grip:SetPoint("BOTTOMRIGHT",-2,2)
    grip:SetFrameLevel((frame:GetFrameLevel() or 1)+20)
    local C=ns.WorkspaceChrome
    for i=1,2 do
        local l=C.rule(grip,false,"muted")
        l:SetSize(i*6,1); l:SetPoint("BOTTOMRIGHT",-2,2+i*3)
    end
    local function stop()
        grip:SetScript("OnUpdate",nil)
        local w,h=frame:GetWidth(),frame:GetHeight()
        if type(w)=="number" and type(h)=="number" then ui().size={math.floor(w),math.floor(h)} end
        S.SavePosition()
    end
    grip:SetScript("OnMouseDown",function()
        if type(GetCursorPosition)~="function" then return end
        local left,top=frame:GetLeft(),frame:GetTop()
        if not (left and top) then return end
        local scale=frame:GetEffectiveScale() or 1
        local cx,cy=GetCursorPosition()
        cx,cy=cx/scale,cy/scale
        local dx,dy=left+frame:GetWidth()-cx,cy-(top-frame:GetHeight())
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT",UIParent,"BOTTOMLEFT",left,top)
        grip:SetScript("OnUpdate",function()
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then stop(); return end
            local x,y=GetCursorPosition()
            x,y=x/scale,y/scale
            frame:SetSize(S.ClampSize(left,top,x+dx-left,top-(y-dy)))
            S.RefreshTabs()
        end)
    end)
    grip:SetScript("OnMouseUp",stop)
end

local function build()
    local Theme,C=ns.Theme,ns.WorkspaceChrome
    if ns.WorkspaceTheme then ns.WorkspaceTheme.apply() end
    local size=ui().size
    local w,h=S.WIDTH,S.HEIGHT
    if type(size)=="table" and type(size[1])=="number" and type(size[2])=="number" then
        w,h=math.max(S.MIN_W,size[1]),math.max(S.MIN_H,size[2])
    end
    -- never larger than the screen (also for sizes saved by enhanced.52)
    local sw,sh=UIParent and tonumber(UIParent:GetWidth()),UIParent and tonumber(UIParent:GetHeight())
    if sw and sw>0 then w=math.max(S.MIN_W,math.min(w,math.floor(sw))) end
    if sh and sh>0 then h=math.max(S.MIN_H,math.min(h,math.floor(sh))) end
    local frame=Theme.CreateWindow("OmniViewStandaloneFrame",w,h)
    Theme.ApplyBackdrop(frame,"panel","edge")
    S.frame=frame
    restorePosition(frame)
    S.header=header(frame)
    S.MarkTour()
    S.footer=footer(frame)
    local nav=Theme.CreatePanel(frame,"header","none")
    nav:SetPoint("TOPLEFT",1,-S.TITLE-1)
    nav:SetPoint("BOTTOMLEFT",1,S.FOOT+1)
    nav:SetWidth(S.NAV)
    local navRule=C.rule(nav,true,"border")
    navRule:SetPoint("TOPRIGHT"); navRule:SetPoint("BOTTOMRIGHT")
    local body=CreateFrame("Frame",nil,frame)
    body:SetPoint("TOPLEFT",S.NAV+1,-S.TITLE-1)
    body:SetPoint("BOTTOMRIGHT",-1,S.FOOT+1)
    S.body=body
    S.tabs,S.views={},{}
    local y=-10
    for _,id in ipairs(S.NAV_ORDER) do
        local page=S.pages[id]
        if page then
            local tab=C.railButton(nav,S.RAIL[id] or "workspace",T(page.label),function() S.Select(id) end)
            if id=="options" then
                tab:SetPoint("BOTTOM",nav,"BOTTOM",0,10)
            else
                tab:SetPoint("TOP",nav,"TOP",0,y)
                y=y-56
                if id=="hud" then
                    local sep=C.rule(nav,false,"border")
                    sep:SetPoint("TOPLEFT",nav,"TOPLEFT",8,y+2); sep:SetPoint("TOPRIGHT",nav,"TOPRIGHT",-8,y+2)
                    y=y-6
                end
            end
            S.tabs[id]=tab
        end
    end
    sizeGrip(frame)
    S.SetFooter()
end

function S.Select(id)
    if not S.frame then build() end
    S.CloseWindowChildren()
    local page=S.pages[id] or S.pages[S.NAV_ORDER[1]] or S.pages[S.order[1]]
    id=page.id
    S.active=id
    for other,view in pairs(S.views) do if other~=id then view:Hide() end end
    for other,tab in pairs(S.tabs) do if tab.SetSelected then tab:SetSelected(other==id) end end
    local view=S.views[id]
    if not view then
        view=CreateFrame("Frame",nil,S.body)
        if page.full then view:SetAllPoints()
        else view:SetPoint("TOPLEFT",16,-14); view:SetPoint("BOTTOMRIGHT",-16,12) end
        page.build(view)
        S.views[id]=view
    end
    view:Show()
    if not page.full then S.SetFooter(T(page.label)) end
    if page.refresh then page.refresh(view) end
    S.RefreshHeader()
    if ns.Diag then ns.Diag.info("ui","page %s",id) end
end

function S.Show(id)
    if not S.frame then build() end
    S.frame:Show()
    if type(OmniViewDB)=="table" and type(time)=="function" then OmniViewDB.windowSeen=time() end -- see P.startEarly
    if ns.WorkspaceProvider and ns.WorkspaceProvider.nameSources then ns.WorkspaceProvider.nameSources() end
    S.Select(id or S.active or "workspace")
    -- R4-80: the first setup comes once, the first time the window opens
    local setup=ns.UI.Setup
    if setup and setup.MaybeOpen then pcall(setup.MaybeOpen) end
end
function S.Hide()
    if ns.UI.Tour then ns.UI.Tour.Stop() end
    if S.frame then S.CloseWindowChildren(); S.frame:Hide() end
end
function S.IsShown() return S.frame~=nil and S.frame:IsShown() end
function S.Toggle()
    if S.IsShown() then S.Hide() else S.Show() end
end
-- Language or colour change: rebuild the window with the new texts and colours.
-- Menus, dialogs and the library are made once and hang on the window; the new window needs new ones
-- (otherwise they would open on the hidden old window and stay invisible).
S.WINDOW_CHILDREN={"boardMenu","noteEditor","itemMenu","importDialog","exportDialog","libraryPanel","builder","componentBuilder","hudOptions","whenDialog","filterDialog","behaviorDialog","routeDialog","mapEditor","shareDialog","receiveDialog","rangeDialog","aiGuide","reportDialog"}
function S.ClosePopup()
    if S.activePopup then
        S.activePopup:Hide()
        S.activePopup=nil
    end
end
function S.ShowPopup(menu)
    if S.activePopup~=menu then S.ClosePopup() end
    S.activePopup=menu
    if not S.popupWatcher then
        local watcher=CreateFrame("Frame",nil,UIParent)
        watcher:RegisterEvent("GLOBAL_MOUSE_DOWN")
        watcher:SetScript("OnEvent",function()
            local frame=S.activePopup
            if frame and frame:IsShown() and frame.IsMouseOver and not frame:IsMouseOver() then
                S.ClosePopup()
            end
        end)
        S.popupWatcher=watcher
    end
    menu:Show()
end
function S.CloseWindowChildren(except)
    S.ClosePopup()
    for _,key in ipairs(S.WINDOW_CHILDREN) do
        local frame=S[key]
        if key~="libraryPanel" and frame and frame~=except then frame:Hide() end
    end
end
function S.ShowWindowChild(frame)
    S.CloseWindowChildren(frame)
    frame:Show()
end
function S.Rebuild()
    local setup=ns.UI.Setup
    local setupStep=setup and setup.window and setup.window:IsShown() and setup.window.index
    local active=S.active
    S.ClosePopup()
    if S.frame then S.SavePosition(); S.frame:Hide() end
    for _,key in ipairs(S.WINDOW_CHILDREN) do
        local f=rawget(S,key)
        if f and f.Hide then f:Hide() end
        S[key]=nil
    end
    S.frame=nil
    if ns.UI.Setup and ns.UI.Setup.Reset then ns.UI.Setup.Reset() end
    if ns.UI.Lessons then ns.UI.Lessons.Reset() end
    S.Show(active)
    if setupStep then setup.Open(setupStep) end
    if ns.UI.Tour then ns.UI.Tour.RefreshLanguage() end
end


-- Recording ------------------------------------------------------------------------------------------
local function chatChannels(R)
    local seen,names={},{}
    if type(GetChannelList)=="function" then
        local list={GetChannelList()}
        for i=1,#list,3 do
            local name=list[i+1]
            local key=R.channelKey(name)
            if key and not seen[key] then seen[key]=true; names[#names+1]={key,name} end
        end
    end
    for key in pairs(type(R.settings().chatOff)=="table" and R.settings().chatOff or {}) do
        if key:sub(1,3)=="ch:" and not seen[key] then names[#names+1]={key,key:sub(4)} end
    end
    table.sort(names,function(a,b) return a[1]<b[1] end)
    return names
end

-- R4-145: what an update has taken away, in words. First line what it means, then the names.
function S.HealthLines(h,limit)
    local out={T(h.lost and "HEALTH_LOST" or (#h.errors>0 and #h.calls+#h.events+#h.failing+#h.queries==0) and "HEALTH_ERROR" or "HEALTH_PART")}
    for _,key in ipairs({"events","calls","failing","queries","errors"}) do
        local list=h[key]
        if #list>0 then
            local n=limit and math.min(limit,#list) or #list
            local names=table.concat(list,", ",1,n):gsub("|"," / ")
            out[#out+1]=T("HEALTH_"..key,#list,names..(n<#list and " …" or ""))
        end
    end
    return out
end
-- The whole list as text to read and copy.
function S.HealthText()
    local K=ns.Catalog
    local r=ns.Health.report(true)
    local out={T(r.update and "HEALTH_HEAD" or "HEALTH_HEAD_ERRORS",tostring(r.build),r.count),""}
    local kinds={}
    for kind in pairs(r.types) do kinds[#kinds+1]=kind end
    table.sort(kinds,function(a,b)
        local x,y=r.types[a].lost and 1 or 0,r.types[b].lost and 1 or 0
        if x~=y then return x>y end
        return a<b
    end)
    for _,kind in ipairs(kinds) do
        -- a block type repeats the list of its single rows
        if kind~="state.block" and kind~="event.block" then
            out[#out+1]=(K.types[kind] and L().label(K.types[kind]) or kind)
            for _,line in ipairs(S.HealthLines(r.types[kind])) do out[#out+1]="   "..line end
            out[#out+1]=""
        end
    end
    return table.concat(out,"\n")
end

local function recordingModel(view)
    local K,R,St=ns.Catalog,ns.Recording,ns.JournalStats
    local model={groupColumns=true}
    local filters,groups={},{}
    local recent,movementFactor,components={},nil,{}
    function model.prepare()
        groups={}
        recent=St and St.byKind(St.day(time()-29*86400)) or {}
        movementFactor=ns.Forecast and ns.Forecast.movementFactor(true)
        -- R4-01: types the player's own components (workspaces and HUD) read
        local Spec=ns.WorkspaceSpec
        local ok,map=pcall(function() return Spec and Spec.usedKinds and Spec.usedKinds(L().lang and L().lang() or "de") end)
        components=ok and type(map)=="table" and map or {}
    end
    function model.components(kind) return components[kind] or {} end
    local function usedCount(node)
        if node.kind then return #(components[node.kind] or {}) end
        local n=0
        for _,kind in ipairs(R.typesOf(node.category)) do if components[kind] then n=n+1 end end
        return n
    end
    local function storageClass(kind)
        return K.storageClass(kind,movementFactor)
    end
    -- R4-145: an exclamation mark in front of everything the game no longer gives out (completely)
    function model.mark(node)
        local H=ns.Health
        if not H or node.chat then return nil end
        local worst=0
        for _,kind in ipairs(node.kind and {node.kind} or R.typesOf(node.category)) do
            local h=H.problem(kind)
            if h then worst=math.max(worst,h.lost and 2 or 1) end
        end
        return worst==2 and "|cffff5544(!)|r " or worst==1 and "|cffffc24d(!)|r " or nil
    end
    function model.childRows(kind)
        local children={}
        if kind=="chat.message" then
            for _,group in ipairs(R.CHAT_GROUPS) do children[#children+1]={chat=group,label=T("REC_CHAT_"..group)} end
            for _,channel in ipairs(chatChannels(R)) do
                children[#children+1]={chat=channel[1],label=T("REC_CHAT_CHANNEL",channel[2])}
            end
        end
        return children
    end
    function model.state(node)
        if node.chat then return R.chatOn(node.chat) and (R.state("chat.message") and "on" or "locked") or "off" end
        if node.kind then
            local t=K.types[node.kind]
            if t.essential then return "locked" end
            return R.state(node.kind) and "on" or "off"
        end
        return R.categoryState(node.category)
    end
    function model.toggle(node)
        local dependents
        if node.chat then
            R.setChat(node.chat,not R.chatOn(node.chat))
            view.refreshChat()
            view.notice:SetText(T("REC_CHAT_HINT"))
            return
        end
        if node.kind then
            local t=K.types[node.kind]
            if t.essential then return end
            dependents=R.set({node.kind},not R.own(node.kind) or not R.state(node.kind))
        else
            local state=R.categoryState(node.category)
            if state=="locked" then return end
            dependents=R.setCategory(node.category,state~="on")
        end
        local names={}
        for _,kind in ipairs(dependents or {}) do names[#names+1]=L().label(K.types[kind]) end
        view.notice:SetText(#names>0 and T("REC_ALSO_OFF",table.concat(names,", ")) or (model.minClass() and T("REC_MIN_HINT") or T("REC_HINT")))
        -- R2 finding 11.12.2026: switching off "Loot and rolls" does not stop the looting lines (item actions)
        if node.category=="items.loot" and R.categoryState("items.loot")=="off" and R.state("item.action") then
            view.notice:SetText(T("REC_LOOT_NOTE"))
        end
        -- R4-01: switching off something an own component reads says which ones stop working
        local hit,seen={},{}
        local kinds={}
        for _,kind in ipairs(node.kind and {node.kind} or R.typesOf(node.category)) do kinds[#kinds+1]=kind end
        for _,kind in ipairs(dependents or {}) do kinds[#kinds+1]=kind end
        for _,kind in ipairs(kinds) do
            if not R.state(kind) then
                for _,title in ipairs(components[kind] or {}) do
                    if not seen[title] then seen[title]=true; hit[#hit+1]=title end
                end
            end
        end
        if #hit>0 then
            table.sort(hit)
            view.notice:SetText((view.notice:GetText() or "").."\n".."|cffff9966"..T("REC_USED_OFF",table.concat(hit,", ",1,math.min(#hit,4))..(#hit>4 and " …" or "")).."|r")
        end
        view.global:SetChecked(R.settings().all~=false)
        view.move:Refresh()
        view.refreshOff()
    end
    -- R1-07: storage class 1-5 per type (measured bytes per hour of play, see Catalog), always
    -- visible, also before anything was recorded; actual use of the last 30 days beside it
    local function used(kind) return (recent[kind] or {0,0})[2] end
    -- R4-171 step 32.5: a topic also says its part of everything recorded in these 30 days
    local function share(category,bytes)
        local all=0
        for _,e in pairs(recent) do all=all+e[2] end
        if category=="all" or all<=0 or bytes<=0 then return "" end
        local part=bytes/all*100
        return " · "..(part<1 and "<1" or string.format("%.0f",part)).." %"
    end
    function model.info(node)
        local bytes=0
        if node.kind then bytes=used(node.kind)
        else for _,kind in ipairs(R.typesOf(node.category)) do bytes=bytes+used(kind) end end
        local text=bytes>0 and T("REC_LAST30",L().bytes(bytes)..(node.category and share(node.category,bytes) or "")) or ""
        if node.kind and K.storageClass then
            local cls=storageClass(node.kind)
            text=T("REC_CLASS",cls)..(text~="" and " · "..text or "")
        end
        local n=usedCount(node)
        if n>0 then
            text="|cff66ccff"..T(node.kind and "REC_USED_BY" or "REC_USED_TYPES",n).."|r"..(text~="" and " · "..text or "")
        end
        return text
    end
    -- R3-09: the tree keeps the catalog order; sorting happens in the flat table (column headers)
    function model.compare() return false end
    model.columns={
        {key="used",label=T("REC_COL_USED"),width=130},
        {key="class",label=T("REC_COL_CLASS"),width=70},
        {key="category",label=T("REC_COL_CATEGORY"),width=190,flatOnly=true},
        {key="components",label=T("REC_COL_COMPONENTS"),width=96},
    }
    local function categoryName(kind)
        local c=K.categories[K.types[kind].category]
        return c and L().label(c) or ""
    end
    function model.cell(kind,key)
        if key=="used" then local b=used(kind); return b>0 and L().bytes(b) or "–" end
        if key=="class" then return K.storageClass and tostring((storageClass(kind))) or "" end
        if key=="category" then return categoryName(kind) end
        if key=="components" then local n=#(components[kind] or {}); return n>0 and "|cff66ccff"..n.."|r" or "–" end
    end
    function model.sortValue(kind,key)
        if key=="used" then return used(kind) end
        if key=="class" then return K.storageClass and (storageClass(kind)) or 0 end
        if key=="category" then return categoryName(kind) end
        if key=="components" then return #(components[kind] or {}) end
    end
    local function describeGroup(category)
        if groups[category] then return groups[category] end
        local data={used=0,class=0,components=0,name=L().label(K.categories[category])}
        data.category=data.name
        for _,kind in ipairs(R.typesOf(category)) do
            data.used=data.used+used(kind)
            data.class=math.max(data.class,(storageClass(kind)))
            if components[kind] then data.components=data.components+1 end
        end
        groups[category]=data
        return data
    end
    function model.groupCell(category,key)
        local value=describeGroup(category)[key]
        if key=="used" then return value>0 and L().bytes(value)..share(category,value) or "–" end
        if key=="class" then return value>0 and tostring(value) or "–" end
        if key=="components" then return value>0 and tostring(value) or "–" end
    end
    function model.groupValue(node,key)
        if key=="state" then
            local state=model.state(node)
            return ({off=0,some=1,on=2,locked=3})[state]
        end
        if node.category then return describeGroup(node.category)[key] end
        if key=="name" then return L().label(K.types[node.kind]) end
        return model.sortValue(node.kind,key)
    end
    function model.filterActive(key) return filters[key]~=nil end
    function model.headerFilter(key,anchor)
        if key=="name" then view.search:SetFocus(); return end
        local entries={}
        local function option(label,predicate)
            entries[#entries+1]={label,function()
                filters[key]=predicate
                view.notice:SetText((next(filters) or model.minClass()) and T("REC_MIN_HINT") or T("REC_HINT"))
                view.tree:PaintHeader()
                view.tree:Refresh()
            end}
        end
        option(T("REC_FILTER_CLEAR"))
        if key=="state" then
            for _,state in ipairs({"on","off","locked"}) do
                option(T("REC_FILTER_"..state),function(kind) return model.state({kind=kind})==state end)
            end
            option(T("REC_FILTER_PROBLEM"),function(kind) return ns.Health and ns.Health.problem(kind)~=nil end)
        elseif key=="class" then
            for n=1,5 do
                local class=n
                option(T("REC_CLASS",class),function(kind) return storageClass(kind)==class end)
            end
        elseif key=="category" then
            for _,id in ipairs(K.categories.all.children) do
                option(L().label(K.categories[id]),function(kind)
                    local category=K.types[kind].category
                    return category==id or category:sub(1,#id+1)==id.."."
                end)
            end
        else
            option(T("REC_FILTER_PRESENT"),function(kind) return model.sortValue(kind,key)>0 end)
            option(T("REC_FILTER_ABSENT"),function(kind) return model.sortValue(kind,key)==0 end)
        end
        S.BoardPopup(anchor,entries)
    end
    -- R1-07: show only types of storage class >= n (Recording settings minClass 2..5, nil = all)
    function model.minClass()
        local n=tonumber(R.settings().minClass)
        return n and n>=2 and n<=5 and math.floor(n) or nil
    end
    function model.include(kind)
        local n=model.minClass()
        if n and K.storageClass and storageClass(kind)<n then return false end
        for _,allows in pairs(filters) do if not allows(kind) then return false end end
        return true
    end
    function model.tooltip(node,tip)
        if not node.kind then return end
        local t=K.types[node.kind]
        local function names(list)
            local out={}
            for _,k in ipairs(list) do out[#out+1]=L().label(K.types[k]) end
            return table.concat(out,", ")
        end
        tip:AddLine(T(t.essential and "TIP_ESSENTIAL" or (t.level or 3)<=1 and "TIP_GUARD_ON" or "TIP_GUARD_OFF"),0.6,0.8,0.8)
        if t.persons then tip:AddLine(T("TIP_PERSONS"),0.9,0.8,0.5,true) end
        if t.gameText then tip:AddLine(T("TIP_TEXT"),0.6,0.8,0.8,true) end
        if t.volume then tip:AddLine(T("TIP_VOLUME"),0.9,0.8,0.5) end
        if K.storageClass then
            local cls,measured=storageClass(node.kind)
            if measured and node.kind=="movement.block" and movementFactor and math.abs(movementFactor-1)>0.001 then
                tip:AddLine(T("TIP_CLASS_MOVEMENT",cls,L().bytes(K.rate(node.kind)*movementFactor)),0.9,0.8,0.5,true)
            elseif measured then tip:AddLine(T("TIP_CLASS",cls,L().bytes(K.rate(node.kind))),0.9,0.8,0.5,true)
            else tip:AddLine(T("TIP_CLASS_GUESS",cls),0.9,0.8,0.5,true) end
        end
        local mine=components[node.kind]
        if mine and #mine>0 then
            tip:AddLine(T("TIP_COMPONENTS",table.concat(mine,", ",1,math.min(#mine,6))..(#mine>6 and " …" or "")),0.4,0.8,1,true)
        end
        if K.requires[node.kind] then tip:AddLine(T("TIP_REQUIRES",names(K.requires[node.kind])),0.7,0.7,0.7,true) end
        local deps=R.dependentsOf(node.kind)
        if #deps>0 then tip:AddLine(T("TIP_DEPENDENTS",names(deps)),0.7,0.7,0.7,true) end
        local on,why=R.state(node.kind)
        local h=ns.Health and ns.Health.problem(node.kind)
        if h then
            for i,line in ipairs(S.HealthLines(h,8)) do
                if i==1 then tip:AddLine(line,0.95,0.42,0.36,true) else tip:AddLine(line,0.95,0.8,0.5,true) end
            end
        end
        if not on and why and why:find("^requires:") then
            tip:AddLine(T("TIP_REASON_requires",L().label(K.types[why:sub(10)])),0.95,0.42,0.36,true)
        end
    end
    return model
end

-- Search box with placeholder; calls onChange(text) on every change.
function S.SearchBox(parent,width,onChange,placeholder)
    local Theme=ns.Theme
    local box=CreateFrame("EditBox",nil,parent,Theme.BACKDROP_TEMPLATE)
    box:SetSize(width,24)
    Theme.ApplyBackdrop(box,"dark","border")
    box:SetFontObject("GameFontHighlightSmall")
    box:SetTextInsets(8,8,0,0)
    box:SetAutoFocus(false)
    local hint=Theme.CreateText(box,"GameFontHighlightSmall","disabled")
    hint:SetPoint("LEFT",8,0)
    hint:SetText(placeholder or T("REC_SEARCH"))
    -- Typing stays fluid: the tree is filtered once typing pauses for a moment (ingame test
    -- 11.12.2026: letters appeared late because every key press rebuilt the tree).
    local pending=0
    box:SetScript("OnTextChanged",function(self)
        local text=self:GetText() or ""
        if text=="" then hint:Show() else hint:Hide() end
        pending=pending+1
        local mine=pending
        if text=="" or not (C_Timer and C_Timer.After) then onChange(text); return end
        C_Timer.After(0.25,function() if mine==pending then onChange(self:GetText() or "") end end)
    end)
    box:SetScript("OnEscapePressed",function(self) self:SetText(""); self:ClearFocus() end)
    box:SetScript("OnEnterPressed",function(self) pending=pending+1; onChange(self:GetText() or ""); self:ClearFocus() end)
    return box
end

S.REC_SORTS={"standard","class","used","name"}
function S.RecordingSort()
    local st=ns.Recording.settings()
    local m=st.sort
    for _,v in ipairs(S.REC_SORTS) do if v==m then return m end end
    return "standard"
end
function S.MovementSlider(parent,width,onChange)
    local R,Theme=ns.Recording,ns.Theme
    local control=CreateFrame("Frame",nil,parent)
    control:SetSize(width,39)
    local label=Theme.CreateText(control,"GameFontHighlightSmall","text")
    label:SetPoint("TOPLEFT",0,0)
    control.label=label
    local updating=false
    local slider=Theme.CreateSlider(control,width,1,#R.MOVE_RATES,1,function(_,step)
        if updating or not R.MOVE_RATES[step] then return end
        R.setMovementInterval(R.MOVE_RATES[step])
        control:Refresh()
        onChange()
    end)
    slider:SetPoint("BOTTOMLEFT",0,4)
    Theme.SetTip(slider,T("TIP_REC_MOVE"))
    control.slider=slider
    function control:Refresh()
        local ms=R.movementInterval()
        updating=true
        for i,rate in ipairs(R.MOVE_RATES) do
            if rate==ms then slider:SetValue(i); break end
        end
        updating=false
        local rate=R.movementRate()
        label:SetText(T("REC_MOVE",T("REC_MOVE_"..ms)).." · "..(rate and ns.UI.Setup.hourText(rate) or T("SETUP_HOUR_UNKNOWN")))
    end
    return control
end

local function recordingBuild(view)
    local Theme=ns.Theme
    local R=ns.Recording
    local global=Theme.CreateCheckbox(view,T("REC_ACTIVE"),function(self)
        R.setAll(self:GetChecked() and true or false)
        view.refreshOff()
        view.move:Refresh()
        view.tree:Refresh()
    end)
    global:SetPoint("TOPLEFT",2,-4)
    view.global=global
    if ns.Theme.SetTip then ns.Theme.SetTip(global,T("TIP_REC_ACTIVE")) end
    local move=S.MovementSlider(view,270,function()
        view.notice:SetText(T("REC_MOVE_HINT"))
        view.model.prepare()
        view.tree:Refresh()
    end)
    move:SetPoint("TOPRIGHT",0,-1)
    view.move=move
    -- R4-55 (owner 13.12.2026): which chat groups and channels are recorded
    local function chatLabel()
        local n=0
        for _ in pairs(type(R.settings().chatOff)=="table" and R.settings().chatOff or {}) do n=n+1 end
        return T("REC_CHAT",n==0 and T("REC_CHAT_ALL") or T("REC_CHAT_SOME",n))
    end
    local chat
    local function openChat()
        local mark=S.CHECK_MARK or "+"
        local entries={}
        local function entry(key,label)
            entries[#entries+1]={(R.chatOn(key) and mark or "    ").." "..label,function()
                R.setChat(key,not R.chatOn(key))
                view.refreshChat()
                view.tree:Refresh()
                view.notice:SetText(T("REC_CHAT_HINT"))
                -- stays open for the next choice
                if C_Timer and C_Timer.After then C_Timer.After(0,openChat) end
            end}
        end
        for _,g in ipairs(R.CHAT_GROUPS) do entry(g,T("REC_CHAT_"..g)) end
        for _,n in ipairs(chatChannels(R)) do entry(n[1],T("REC_CHAT_CHANNEL",n[2])) end
        entries[#entries+1]={T("REC_CHAT_ON"),function() R.settings().chatOff={}; R.setChat("say",true); view.refreshChat(); view.tree:Refresh() end}
        entries[#entries+1]={T("REC_CHAT_OFF"),function()
            for _,g in ipairs(R.CHAT_GROUPS) do R.settings().chatOff=R.settings().chatOff or {}; R.settings().chatOff[g]=true end
            R.setChat("say",false); view.refreshChat(); view.tree:Refresh()
        end}
        S.BoardPopup(chat,entries)
    end
    chat=Theme.CreateButton(view,"",200,22,"default",openChat)
    chat:SetPoint("TOPRIGHT",move,"TOPLEFT",-12,0)
    chat:SetTip(T("TIP_REC_CHAT"))
    function view.refreshChat() chat:SetLabel(chatLabel()); if view.refreshOff then view.refreshOff() end end
    view.refreshChat()
    view.chat=chat
    -- R4-185: how exactly each topic is recorded is set where its size is shown, on the storage page
    local more=Theme.CreateButton(view,T("REC_MORE"),190,22,"default",function()
        local entries={{T("REC_PRECISION"),function() S.Select("storage") end}}
        -- R4-150: experiment mode for development, only with the Companion's crash guard
        local Q=ns.StateStream
        if Q then entries[2]={Q.exp and T("REC_EXP_OFF") or T("REC_EXP_ON"),function() S.ToggleExperiment(view) end} end
        S.BoardPopup(view.more,entries)
    end)
    more:SetPoint("RIGHT",chat,"LEFT",-6,0)
    more:SetTip(T("TIP_REC_MORE"))
    view.more=more
    S.recordingView=view
    local model=recordingModel(view)
    view.model=model
    local search=S.SearchBox(view,240,function(text) view.tree:SetQuery(text) end)
    search:SetPoint("TOPLEFT",0,-46)
    view.search=search
    local expand=Theme.CreateButton(view,T("REC_EXPAND"),104,24,"default",function() view.tree:ExpandAll() end)
    expand:SetPoint("LEFT",search,"RIGHT",10,0)
    local collapse=Theme.CreateButton(view,T("REC_COLLAPSE"),104,24,"default",function() view.tree:CollapseAll() end)
    collapse:SetPoint("LEFT",expand,"RIGHT",6,0)
    -- R3-09: view "tree" (categories) or "table" (one flat row per data type, sortable columns)
    local mode=Theme.CreateButton(view,"",150,24,"default",function()
        local st=ns.Recording.settings()
        st.view=st.view~="table" and "table" or nil
        view.applyMode()
    end)
    mode:SetPoint("LEFT",collapse,"RIGHT",6,0)
    view.mode=mode
    local sort=mode
    -- R1-07: filter "class >= n" beside the sort order
    local function minText(n) return n==nil and T("REC_MIN_all") or n==5 and T("REC_MIN_5") or T("REC_MIN_n",n) end
    local minClass=Theme.CreateButton(view,"",170,24,"default",function()
        local entries={}
        for _,n in ipairs({false,2,3,4,5}) do
            local value=n or nil
            entries[#entries+1]={minText(value),function()
                ns.Recording.settings().minClass=value
                view.minClass:SetLabel(T("REC_MIN",minText(value)))
                view.notice:SetText(value and T("REC_MIN_HINT") or T("REC_HINT"))
                view.tree:Refresh()
            end}
        end
        S.BoardPopup(view.minClass,entries)
    end)
    minClass:SetPoint("LEFT",sort,"RIGHT",6,0)
    minClass:SetLabel(T("REC_MIN",minText(model.minClass())))
    view.minClass=minClass
    local tree=ns.UI.Tree.Create(view,model)
    tree.box:SetPoint("TOPLEFT",0,-76)
    tree.box:SetPoint("BOTTOMRIGHT",0,40)
    view.tree=tree
    do
        local st=ns.Recording.settings()
        local valid={name=true,state=true,used=true,class=true,category=true}
        tree.sortKey=valid[st.tableSort] and st.tableSort or "class"
        tree.sortDesc=st.tableSort==nil or st.tableDesc==true
        tree.onSort=function(key,desc) st.tableSort,st.tableDesc=key,desc or nil end
    end
    function view.applyMode()
        local table_=ns.Recording.settings().view=="table"
        view.mode:SetLabel(T("REC_VIEW",T(table_ and "REC_VIEW_TABLE" or "REC_VIEW_TREE")))
        if table_ then expand:Hide(); collapse:Hide() else expand:Show(); collapse:Show() end
        view.mode:ClearAllPoints()
        if table_ then view.mode:SetPoint("LEFT",search,"RIGHT",10,0) else view.mode:SetPoint("LEFT",collapse,"RIGHT",6,0) end
        tree:SetFlat(table_)
    end
    view.applyMode()
    local notice=Theme.CreateText(view,"GameFontHighlightSmall","muted")
    local health=Theme.CreateButton(view,"",210,24,"default",function()
        ns.UI.CopyWindow:ShowText(S.HealthText(),T("HEALTH_TITLE"))
    end)
    health:SetPoint("BOTTOMRIGHT",0,6)
    health:SetTip(T("TIP_HEALTH"))
    health:Hide()
    view.health=health
    -- R4-181: everything is recorded unless switched off by hand; one click brings it all back
    local allOn=Theme.CreateButton(view,"",210,24,"default",function()
        R.everythingOn()
        view.global:SetChecked(true)
        view.move:Refresh(); view.refreshChat(); view.tree:Refresh()
    end)
    allOn:SetTip(T("TIP_REC_ALL_ON"))
    view.allOn=allOn
    function view.refreshOff()
        local n=R.offCount()
        allOn:SetLabel(T("REC_ALL_ON_N",n)); allOn:SetShown(n>0)
        allOn:ClearAllPoints()
        allOn:SetPoint("BOTTOMRIGHT",health:IsShown() and -216 or 0,6)
        notice:ClearAllPoints()
        notice:SetPoint("BOTTOMLEFT",2,6); notice:SetPoint("RIGHT",n>0 and (health:IsShown() and -436 or -220) or -220,0)
    end
    notice:SetJustifyH("LEFT")
    view.refreshOff()
    notice:SetText(model.minClass() and T("REC_MIN_HINT") or T("REC_HINT"))
    view.notice=notice
end
local function recordingRefresh(view)
    view.model.prepare()
    local n=ns.Health and ns.Health.report(true).count or 0
    view.health:SetLabel(T("HEALTH_BUTTON",n))
    if n>0 then view.health:Show() else view.health:Hide() end
    view.global:SetChecked(ns.Recording.settings().all~=false)
    view.move:Refresh()
    view.refreshChat()
    view.tree:Refresh()
end
S.RegisterPage("recording","NAV_RECORDING",recordingBuild,recordingRefresh)

-- Placeholders until P6.5 and P6.6 register the real pages under the same ids.
local function soon(view)
    local text=ns.Theme.CreateText(view,"GameFontHighlight","muted")
    text:SetPoint("TOPLEFT",4,-4); text:SetText(T("SOON"))
end
S.RegisterPage("export","NAV_EXPORT",soon)
S.RegisterPage("storage","NAV_STORAGE",soon)

-- R4-150 (owner 18.12.2026): "nur ich" may run into crashes. The experiment mode also asks the queries without
-- proof; it is off by default, warns, and needs the Companion's crash guard (Journal/StateStream.lua).
function S.ToggleExperiment(view)
    local Q=ns.StateStream
    local function tell(text) if view and view.notice then view.notice:SetText(text) end end
    if Q.exp then Q.setExperimental(false); tell(T("REC_EXP_OFF_HINT")); return end
    if not Q.guarded() then tell(T("REC_EXP_NO_GUARD")); return end
    local function on()
        if Q.setExperimental(true) then
            local n=0
            for _,e in ipairs(ns.ClientGetters or {}) do if e.x then n=n+1 end end
            tell(T("REC_EXP_ON_HINT",n))
        else tell(T("REC_EXP_NO_GUARD")) end
    end
    if not StaticPopupDialogs or not StaticPopup_Show then return on() end
    StaticPopupDialogs.OMNIVIEW_EXPERIMENT={text=T("EXP_ASK"),button1=T("EXP_YES"),button2=T("EXP_NO"),
        timeout=0,whileDead=true,hideOnEscape=true,showAlert=true,OnAccept=on}
    StaticPopup_Show("OMNIVIEW_EXPERIMENT")
end
