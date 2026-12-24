local _,ns=...
-- R4-27: basic widgets of every OmniView window (panels, texts, buttons, checkboxes, sliders, cards,
-- scrolling text, windows with header). Colours live in Theme.COLORS; WorkspaceTheme fills them from the
-- player's colour scheme before a window is built. Only own frames, textures and font strings.
local Theme={}
ns.Theme=Theme
ns.UI=ns.UI or {}
ns.UI.Theme=Theme

local WHITE="Interface\\Buttons\\WHITE8x8"
Theme.BACKDROP_TEMPLATE=BackdropTemplateMixin and "BackdropTemplate" or nil
Theme.HEADER_HEIGHT=56
Theme.MEDIA="Interface\\AddOns\\OmniView\\Media\\"

-- Fallback palette; WorkspaceTheme.apply() overwrites the entries with the chosen scheme.
Theme.COLORS={
    panel={0.06,0.08,0.10,0.96},header={0.08,0.11,0.13,1},card={0.09,0.12,0.14,1},cardHover={0.12,0.16,0.19,1},
    border={0.16,0.34,0.36,1},accent={0.25,0.78,0.82,1},accentDim={0.14,0.40,0.43,1},
    text={0.92,0.94,0.95,1},muted={0.58,0.63,0.67,1},disabled={0.36,0.39,0.42,1},
    warning={0.95,0.74,0.30,1},danger={0.95,0.42,0.36,1},good={0.52,0.73,0.67,1},
    dark={0.04,0.05,0.06,1},onAccent={0.04,0.05,0.06,1},none={0,0,0,0},
    highlight={0.20,0.22,0.25,1},edge={0.26,0.27,0.30,1},
}

function Theme.LogoPath() return Theme.MEDIA.."Logo" end
function Theme.WordmarkPath() return Theme.MEDIA.."Wordmark" end

-- r,g,b,a of a named colour; unknown names fall back to the text colour
function Theme.Color(name)
    local c=Theme.COLORS[name] or Theme.COLORS.text
    return c[1],c[2],c[3],c[4] or 1
end

function Theme.ColorCode(name)
    local r,g,b=Theme.Color(name)
    local function byte(v) return math.floor(v*255+0.5) end
    return ("|cff%02x%02x%02x"):format(byte(r),byte(g),byte(b))
end

-- Frames with the backdrop mixin get a flat 1 px frame; other frames get a plain fill texture.
local function fill(frame)
    if not frame.ovFill then
        local t=frame:CreateTexture(nil,"BACKGROUND")
        t:SetAllPoints(); t:SetTexture(WHITE)
        frame.ovFill=t
    end
    return frame.ovFill
end

function Theme.SetBackgroundColor(frame,background)
    if not frame then return end
    if frame.SetBackdropColor then frame:SetBackdropColor(Theme.Color(background or "panel"))
    elseif frame.ovFill then frame.ovFill:SetVertexColor(Theme.Color(background or "panel")) end
end

function Theme.SetBorderColor(frame,border)
    if frame and frame.SetBackdropBorderColor then frame:SetBackdropBorderColor(Theme.Color(border or "border")) end
end

function Theme.ApplyBackdrop(frame,background,border)
    if not frame then return end
    if frame.SetBackdrop then
        frame:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1})
        Theme.SetBackgroundColor(frame,background)
        Theme.SetBorderColor(frame,border)
    else
        fill(frame):SetVertexColor(Theme.Color(background or "panel"))
    end
end

-- R4-42: a soft frame with rounded corners (client tooltip edge) for hints and guides
local SOFT_EDGE="Interface\\Tooltips\\UI-Tooltip-Border"
function Theme.ApplySoftBackdrop(frame,background,border)
    if not frame then return end
    if frame.SetBackdrop then
        frame:SetBackdrop({bgFile=WHITE,edgeFile=SOFT_EDGE,edgeSize=12,insets={left=3,right=3,top=3,bottom=3}})
        Theme.SetBackgroundColor(frame,background)
        Theme.SetBorderColor(frame,border)
    else
        fill(frame):SetVertexColor(Theme.Color(background or "panel"))
    end
end

-- same colours, own transparency (HUD displays)
function Theme.SetBackdropAlpha(frame,background,border,alpha)
    if not frame then return end
    local r,g,b,a=Theme.Color(background or "panel")
    if frame.SetBackdropColor then
        frame:SetBackdropColor(r,g,b,a*alpha)
        local er,eg,eb,ea=Theme.Color(border or "border")
        frame:SetBackdropBorderColor(er,eg,eb,ea*alpha)
    elseif frame.ovFill then
        frame.ovFill:SetVertexColor(r,g,b,a*alpha)
    end
end

function Theme.CreatePanel(parent,background,border,name)
    local frame=CreateFrame("Frame",name,parent,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(frame,background,border)
    return frame
end

function Theme.CreateText(parent,template,color,layer)
    local fs=parent:CreateFontString(nil,layer or "OVERLAY",template or "GameFontHighlight")
    fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")
    fs:SetTextColor(Theme.Color(color or "text"))
    return fs
end

-- A movable top-level window, hidden until shown; Escape closes it when it has a name.
function Theme.CreateWindow(name,width,height)
    local w=Theme.CreatePanel(UIParent,"panel","border",name)
    w:SetSize(width,height); w:SetPoint("CENTER")
    w:SetFrameStrata("HIGH"); w:SetMovable(true); w:EnableMouse(true)
    if w.SetClampedToScreen then w:SetClampedToScreen(true) end
    if w.SetToplevel then w:SetToplevel(true) end
    w:Hide()
    if name and type(UISpecialFrames)=="table" then UISpecialFrames[#UISpecialFrames+1]=name end
    return w
end

function Theme.CreateCloseButton(parent,onClick)
    local b=CreateFrame("Button",nil,parent,Theme.BACKDROP_TEMPLATE)
    b:SetSize(22,22)
    Theme.ApplyBackdrop(b,"header","header")
    local x=Theme.CreateText(b,"GameFontHighlight","muted")
    x:SetPoint("CENTER",0,1); x:SetJustifyH("CENTER"); x:SetText("x")
    b:SetScript("OnEnter",function(self) x:SetTextColor(Theme.Color("text")); Theme.SetBorderColor(self,"accent") end)
    b:SetScript("OnLeave",function(self) x:SetTextColor(Theme.Color("muted")); Theme.SetBorderColor(self,"header") end)
    b:SetScript("OnClick",onClick)
    Theme.SetTip(b,function() return ns.Locale and ns.Locale.tip and ns.Locale.tip("CLOSE") end)
    return b
end

-- Title bar with logo, title, version and close button; dragging it moves the window.
function Theme.CreateHeader(window,title,subtitle)
    local h=Theme.CreatePanel(window,"header","border")
    h:SetPoint("TOPLEFT"); h:SetPoint("TOPRIGHT"); h:SetHeight(Theme.HEADER_HEIGHT)
    h:EnableMouse(true)
    h:SetScript("OnMouseDown",function(_,button) if button=="LeftButton" then window:StartMoving() end end)
    h:SetScript("OnMouseUp",function() window:StopMovingOrSizing() end)
    h.logo=h:CreateTexture(nil,"ARTWORK")
    h.logo:SetSize(40,40); h.logo:SetPoint("LEFT",10,0); h.logo:SetTexture(Theme.LogoPath())
    h.title=Theme.CreateText(h,"GameFontNormalLarge","text")
    h.title:SetPoint("TOPLEFT",h.logo,"TOPRIGHT",10,-3)
    h.title:SetText(title or "OmniView")
    h.version=Theme.CreateText(h,"GameFontHighlightSmall","accent")
    h.version:SetPoint("BOTTOMLEFT",h.title,"BOTTOMRIGHT",8,1)
    h.version:SetText("v"..tostring(ns.constants and ns.constants.VERSION or ""))
    h.subtitle=Theme.CreateText(h,"GameFontHighlightSmall","muted")
    h.subtitle:SetPoint("TOPLEFT",h.title,"BOTTOMLEFT",0,-4)
    h.subtitle:SetText(subtitle or "")
    h.close=Theme.CreateCloseButton(h,function() window:Hide() end)
    h.close:SetPoint("RIGHT",-10,0)
    return h
end

-- Button looks: background, background on hover, frame, frame on hover, text, text on hover.
local LOOK={
    default={"cardHover","highlight","edge","muted","text","text"},
    ghost={"none","highlight","none","none","muted","text"},
    primary={"accent","accent","accent","text","onAccent","onAccent"},
}

-- `template` adds a client template (e.g. SecureActionButtonTemplate for the reload button).
-- R4-69 (owner 14.12.2026): a short explanation after a moment of hovering (0.6 s), on any frame.
-- text may be a string or a function returning one; nil or "" shows nothing.
Theme.TIP_DELAY=0.6
-- R4-132 (owner 14.12.2026): how explanations open, chosen in the options and at first setup:
-- "hover" = keep the mouse still for TIP_DELAY seconds, "middle" = press the middle mouse button.
Theme.TIP_TRIGGERS={"hover","middle"}
function Theme.TipTrigger()
    local ui=type(OmniViewDB)=="table" and type(OmniViewDB.ui)=="table" and OmniViewDB.ui or nil
    local v=ui and ui.tipTrigger
    return (v=="middle" or v=="hover") and v or "hover"
end
function Theme.SetTipTrigger(v)
    if v~="hover" and v~="middle" then return false end
    if type(OmniViewDB)~="table" then return false end
    OmniViewDB.ui=type(OmniViewDB.ui)=="table" and OmniViewDB.ui or {}
    OmniViewDB.ui.tipTrigger=v
    return true
end
function Theme.AnchorTooltip(owner)
    GameTooltip:SetOwner(owner,"ANCHOR_CURSOR",14,-14)
    if GameTooltip.SetClampedToScreen then GameTooltip:SetClampedToScreen(true) end
end

-- QA-092: a labelled button without an explanation of its own is explained by its label (UI/Tips.lua).
function Theme.TipText(self,tooltip)
    local tip=rawget(self,"ovTip")
    if type(tip)=="function" then tip=tip(self,tooltip) end
    if (tip==nil or tip=="") and ns.Locale and ns.Locale.tipForLabel then tip=ns.Locale.tipForLabel(rawget(self,"ovLabel")) end
    return tip
end
function Theme.NoteLabel(frame,label)
    frame.ovLabel=label
    if Theme.TEST_LABEL then Theme.TEST_LABEL(frame,label) end
end
function Theme.LabelTip(frame,label)
    Theme.NoteLabel(frame,label)
    if not rawget(frame,"ovTipHooked") then Theme.SetTip(frame,rawget(frame,"ovTip")) end
end
-- ovTip is a text or a function(frame, GameTooltip) that returns text or fills the tooltip and returns true.
local function showTip(self)
    if not GameTooltip or not GameTooltip.SetOwner then return end
    Theme.AnchorTooltip(self)
    local tip=Theme.TipText(self,GameTooltip)
    if tip==true then GameTooltip:Show(); return end
    if type(tip)~="string" or tip=="" then GameTooltip:Hide(); return end
    GameTooltip:SetText(tip,1,1,1,1,true)
    GameTooltip:Show()
end
Theme.ShowTip=showTip
function Theme.SetTip(frame,text)
    frame.ovTip=text
    if frame.ovTipHooked or not frame.HookScript then return frame end
    frame.ovTipHooked=true
    frame:HookScript("OnEnter",function(self)
        local token={}
        self.ovTipToken=token
        if Theme.TipTrigger()~="hover" then return end
        local function show() if self.ovTipToken==token then showTip(self) end end
        if C_Timer and C_Timer.After then C_Timer.After(Theme.TIP_DELAY,show) else show() end
    end)
    frame:HookScript("OnMouseDown",function(self,button)
        if button=="MiddleButton" and Theme.TipTrigger()=="middle" and self.ovTipToken then showTip(self) end
    end)
    frame:HookScript("OnLeave",function(self)
        self.ovTipToken=nil
        if GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner()==self then GameTooltip:Hide() end
    end)
    return frame
end
-- a coloured field inside a text; the game fonts have no character for it
function Theme.Swatch(color,height,width)
    local r,g,b
    if color:sub(1,1)=="#" then r,g,b=ns.WorkspaceTheme.rgb(color) else r,g,b=Theme.Color(color) end
    return ("|TInterface\\Buttons\\WHITE8X8:%d:%d:0:0:8:8:0:8:0:8:%d:%d:%d|t"):format(height,width,math.floor((r or 1)*255+0.5),math.floor((g or 1)*255+0.5),math.floor((b or 1)*255+0.5))
end
-- QA-131: the game fonts have no turn arrows; the picture is drawn by tools/make_turn_icon.py
function Theme.TurnIcon(parent,size,color,left)
    local t=parent:CreateTexture(nil,"OVERLAY")
    t:SetTexture("Interface\\AddOns\\OmniView\\Media\\Turn.tga")
    if left then t:SetTexCoord(1,0,0,1) end
    t:SetSize(size,size); t:SetPoint("CENTER")
    t:SetVertexColor(Theme.Color(color or "text"))
    return t
end
function Theme.CreateButton(parent,label,width,height,style,onClick,template)
    local look=LOOK[style] or LOOK.default
    local tpl=Theme.BACKDROP_TEMPLATE
    if template then tpl=tpl and (template..","..tpl) or template end
    local b=CreateFrame("Button",nil,parent,tpl)
    b:SetSize(width or 100,height or 22)
    Theme.ApplyBackdrop(b,look[1],look[3])
    local chrome=ns.WorkspaceChrome
    local font=chrome and chrome.font(style=="primary" and "title" or "small")
        or (style=="primary" and "GameFontNormal" or "GameFontHighlightSmall")
    local fs=Theme.CreateText(b,font,look[5])
    fs:SetPoint("LEFT",4,0); fs:SetPoint("RIGHT",-4,0)
    fs:SetJustifyH("CENTER"); fs:SetJustifyV("MIDDLE"); fs:SetWordWrap(false)
    fs:SetText(label or "")
    if style=="primary" then fs:SetShadowOffset(0,0); fs:SetShadowColor(0,0,0,0) end
    b.label=fs
    local function paint(self,over)
        if not self:IsEnabled() then
            Theme.SetBackgroundColor(self,"card"); Theme.SetBorderColor(self,"card")
            fs:SetTextColor(Theme.Color("disabled"))
            return
        end
        Theme.SetBackgroundColor(self,over and look[2] or look[1])
        Theme.SetBorderColor(self,over and look[4] or look[3])
        -- R4-190: a button that is part of an element can have a text colour of its own
        local ink=rawget(self,"ink")
        if ink then fs:SetTextColor(ink[1],ink[2],ink[3]) else fs:SetTextColor(Theme.Color(over and look[6] or look[5])) end
        if rawget(self,"plain") then Theme.SetBackdropAlpha(self,look[1],look[3],0) end
    end
    b.paint=paint
    b:SetScript("OnEnter",function(self) paint(self,true) end)
    b:SetScript("OnLeave",function(self) paint(self,false) end)
    b:SetScript("OnEnable",function(self) paint(self,false) end)
    b:SetScript("OnDisable",function(self) paint(self,false) end)
    if onClick then b:SetScript("OnClick",onClick) end
    function b:SetLabel(text) fs:SetText(text or ""); Theme.NoteLabel(self,text) end
    Theme.LabelTip(b,label)
    function b:SetTip(text) return Theme.SetTip(self,text) end
    return b
end

local function mark(box,color)
    local t=box:CreateTexture(nil,"ARTWORK")
    t:SetTexture(WHITE); t:SetPoint("TOPLEFT",3,-3); t:SetPoint("BOTTOMRIGHT",-3,3)
    t:SetVertexColor(Theme.Color(color))
    return t
end

function Theme.CreateCheckbox(parent,label,onClick)
    local c=CreateFrame("CheckButton",nil,parent,Theme.BACKDROP_TEMPLATE)
    c:SetSize(14,14)
    Theme.ApplyBackdrop(c,"dark","border")
    c:SetCheckedTexture(mark(c,"accent"))
    if c.SetDisabledCheckedTexture then c:SetDisabledCheckedTexture(mark(c,"disabled")) end
    local fs=Theme.CreateText(c,"GameFontHighlightSmall","text")
    fs:SetPoint("LEFT",c,"RIGHT",7,0); fs:SetJustifyV("MIDDLE"); fs:SetText(label or "")
    c.label=fs
    -- the label is part of the click area
    c:SetHitRectInsets(0,-(math.max(fs:GetStringWidth() or 0,60)+10),-3,-3)
    c:SetScript("OnEnter",function(self) if self:IsEnabled() then Theme.SetBorderColor(self,"accent") end end)
    c:SetScript("OnLeave",function(self) Theme.SetBorderColor(self,"border") end)
    c:SetScript("OnEnable",function() fs:SetTextColor(Theme.Color("text")) end)
    c:SetScript("OnDisable",function(self) fs:SetTextColor(Theme.Color("disabled")); Theme.SetBorderColor(self,"card") end)
    if onClick then c:SetScript("OnClick",onClick) end
    Theme.LabelTip(c,label)
    return c
end

-- R4-52 (owner 13.12.2026): a softly pulsing gold-yellow frame around a button, the classic WoW way of
-- pointing at something. Theme.SetPulse(button,true) starts it, false stops it.
local GOLD={1,0.82,0.2}
function Theme.SetPulse(button,on,color)
    if not button then return end
    local g=rawget(button,"pulse")
    if not g and on then
        g=CreateFrame("Frame",nil,button,Theme.BACKDROP_TEMPLATE)
        g:SetPoint("TOPLEFT",-3,3); g:SetPoint("BOTTOMRIGHT",3,-3)
        g:SetFrameLevel((button:GetFrameLevel() or 1)+5)
        if g.SetBackdrop then
            g:SetBackdrop({edgeFile=WHITE,edgeSize=2})
            g:SetBackdropBorderColor(GOLD[1],GOLD[2],GOLD[3],1)
        end
        g.glow=g:CreateTexture(nil,"OVERLAY")
        g.glow:SetTexture(WHITE); g.glow:SetAllPoints()
        if g.glow.SetBlendMode then g.glow:SetBlendMode("ADD") end
        g.glow:SetVertexColor(GOLD[1],GOLD[2],GOLD[3],0.22)
        if g.EnableMouse then g:EnableMouse(false) end
        if type(g.CreateAnimationGroup)=="function" then
            local ok,ag=pcall(g.CreateAnimationGroup,g)
            if ok and ag then
                local a=ag:CreateAnimation("Alpha")
                if a then
                    if a.SetFromAlpha then a:SetFromAlpha(1); a:SetToAlpha(0.25) end
                    a:SetDuration(0.8)
                    if a.SetSmoothing then a:SetSmoothing("IN_OUT") end
                end
                ag:SetLooping("BOUNCE")
                g.anim=ag
            end
        end
        button.pulse=g
    end
    if not g then return end
    -- R4-296: a blinking warning uses its own colour
    if on and color then
        if g.SetBackdropBorderColor then g:SetBackdropBorderColor(color[1],color[2],color[3],1) end
        g.glow:SetVertexColor(color[1],color[2],color[3],0.22)
    end
    g.on=on and true or false
    if on then
        g:Show()
        if rawget(g,"anim") then g.anim:Play() end
    else
        if rawget(g,"anim") then g.anim:Stop() end
        g:Hide()
    end
end

-- horizontal slider; onChange gets whole numbers
function Theme.CreateSlider(parent,width,low,high,step,onChange)
    local s=CreateFrame("Slider",nil,parent,Theme.BACKDROP_TEMPLATE)
    s:SetSize(width or 120,10); s:SetOrientation("HORIZONTAL")
    s:SetMinMaxValues(low,high); s:SetValueStep(step or 1); s:EnableMouse(true)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    Theme.ApplyBackdrop(s,"dark","border")
    local knob=s:CreateTexture(nil,"ARTWORK")
    knob:SetTexture(WHITE); knob:SetSize(8,14); knob:SetVertexColor(Theme.Color("accent"))
    s:SetThumbTexture(knob)
    s:SetScript("OnEnter",function(self) Theme.SetBorderColor(self,"accent") end)
    s:SetScript("OnLeave",function(self) Theme.SetBorderColor(self,"border") end)
    if onChange then
        s:SetScript("OnValueChanged",function(self,v) onChange(self,math.floor((tonumber(v) or 0)+0.5)) end)
    end
    return s
end

function Theme.CreateCard(parent,title)
    local card=Theme.CreatePanel(parent,"card","border")
    if title then
        card.title=Theme.CreateText(card,"GameFontNormalSmall","accent")
        card.title:SetPoint("TOPLEFT",10,-8)
        card.title:SetText(title:upper())
    end
    return card
end

-- read-only text in a scrolling box; box:SetText(text) lays it out and scrolls to the top
function Theme.CreateScrollText(parent,name,template)
    local box=Theme.CreatePanel(parent,"dark","border")
    local scroll=CreateFrame("ScrollFrame",name,box,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",8,-8); scroll:SetPoint("BOTTOMRIGHT",-28,8)
    local inner=CreateFrame("Frame",nil,scroll)
    inner:SetSize(1,1)
    scroll:SetScrollChild(inner)
    local fs=Theme.CreateText(inner,template or "GameFontHighlight","text","ARTWORK")
    fs:SetPoint("TOPLEFT",4,-4)
    function box:SetText(text)
        local width=math.max(scroll:GetWidth() or 0,50)
        inner:SetWidth(width); fs:SetWidth(width-8); fs:SetText(text or "")
        inner:SetHeight(math.max((fs:GetStringHeight() or 0)+12,scroll:GetHeight() or 1))
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        scroll:SetVerticalScroll(0)
    end
    box.scrollFrame,box.content,box.text=scroll,inner,fs
    return box
end
