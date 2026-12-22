local _,ns=...
-- the look of the owner's prototype in client frames: fonts,
-- line glyphs for the side rail, segmented control, dropdown button, rail button, title bar tab, pill.
-- Only own frames, textures, lines and font strings; colours come from ns.Theme.COLORS (WorkspaceTheme).
local C={}
ns.WorkspaceChrome=C

local FLAT="Interface\\Buttons\\WHITE8x8"
-- Arial Narrow for text (the closest to the prototype's Segoe UI that every client ships), Friz Quadrata
-- for headings and values.
C.FONT_TEXT="Fonts\\ARIALN.TTF"
C.FONT_HEAD="Fonts\\FRIZQT__.TTF"
-- R4-239: the four fonts of the client itself, for texts and numbers on a free surface
C.FONTS={text=C.FONT_TEXT,head=C.FONT_HEAD,quest="Fonts\\MORPHEUS.TTF",fight="Fonts\\SKURRI.TTF"}
function C.setFont(fs,font,size,flags)
    -- a client without this font keeps the normal one
    if fs:SetFont(C.FONTS[font] or C.FONT_TEXT,size,flags or "")==false then fs:SetFont(C.FONT_TEXT,size,flags or "") end
end
local SPEC={brand={"HEAD",20},h1={"HEAD",19},value={"HEAD",24},valueSmall={"HEAD",15},
    title={"TEXT",13},body={"TEXT",13},small={"TEXT",12},meta={"TEXT",11},eyebrow={"TEXT",10},rail={"TEXT",10}}
local FALLBACK={brand="GameFontNormalLarge",h1="GameFontNormalLarge",value="GameFontNormalHuge",
    valueSmall="GameFontNormalLarge",title="GameFontHighlight",body="GameFontHighlight",small="GameFontHighlightSmall",
    meta="GameFontHighlightSmall",eyebrow="GameFontDisableSmall",rail="GameFontHighlightSmall"}

function C.font(key)
    local spec=SPEC[key] or SPEC.body
    if type(CreateFont)~="function" then return FALLBACK[key] or "GameFontHighlight" end
    local name="OmniViewUI_"..key
    if not _G[name] then
        local f=CreateFont(name)
        if f and f.SetFont then
            f:SetFont(spec[1]=="HEAD" and C.FONT_HEAD or C.FONT_TEXT,spec[2],"")
            if f.SetShadowOffset then f:SetShadowOffset(1,-1) end
            if f.SetShadowColor then f:SetShadowColor(0,0,0,0.6) end
        end
    end
    return name
end
function C.text(parent,key,color)
    return ns.Theme.CreateText(parent,C.font(key),color)
end

-- Glyphs from lines and squares (the client fonts have no symbol glyphs) ------------------------------
local function part(f,p) f.parts[#f.parts+1]=p; return p end
local function line(f,x1,y1,x2,y2,t)
    local l=part(f,f:CreateLine(nil,"ARTWORK"))
    l:SetThickness(t or 1.6)
    l:SetColorTexture(1,1,1,1)
    l:SetStartPoint("CENTER",f,x1,y1)
    l:SetEndPoint("CENTER",f,x2,y2)
    return l
end
local function box(f,x,y,w,h)
    local t=part(f,f:CreateTexture(nil,"ARTWORK"))
    t:SetTexture(FLAT)
    t:SetSize(w,h)
    t:SetPoint("CENTER",f,"CENTER",x,y)
    return t
end
local function poly(f,points,t)
    for i=1,#points do
        local a,b=points[i],points[i%#points+1]
        line(f,a[1],a[2],b[1],b[2],t)
    end
end
local function ring(f,r,n,t)
    local pts={}
    for i=0,n-1 do local a=2*math.pi*i/n; pts[#pts+1]={r*math.cos(a),r*math.sin(a)} end
    poly(f,pts,t)
end
C.GLYPHS={
    workspace=function(f) for _,p in ipairs({{-4,4},{4,4},{-4,-4},{4,-4}}) do box(f,p[1],p[2],6,6) end end,
    hud=function(f) poly(f,{{-8,7},{8,7},{8,-7},{-8,-7}}); line(f,0,7,0,-7); line(f,-8,0,8,0) end,
    recording=function(f) ring(f,8,14); box(f,0,0,7,7) end,
    log=function(f) poly(f,{{-9,0},{-5,0},{-3,6},{1,-7},{4,3},{6,0},{9,0}}) end,
    storage=function(f) poly(f,{{-8,-5},{5,-5},{8,5},{-5,5}}) end,
    export=function(f) line(f,0,8,0,-4); line(f,-5,1,0,-4); line(f,5,1,0,-4); line(f,-7,-8,7,-8) end,
    options=function(f)
        ring(f,4.5,10)
        for i=0,7 do
            local a=2*math.pi*i/8
            line(f,5*math.cos(a),5*math.sin(a),8.5*math.cos(a),8.5*math.sin(a),2.4)
        end
    end,
    undo=function(f)
        local pts={}
        for i=0,8 do local a=math.pi*(1.15-1.5*i/8); pts[#pts+1]={5*math.cos(a),5*math.sin(a)-1} end
        for i=1,8 do line(f,pts[i][1],pts[i][2],pts[i+1][1],pts[i+1][2]) end
        line(f,-5,0,-7.5,4.5); line(f,-5,0,-0.5,1.5)
    end,
    redo=function(f)
        local pts={}
        for i=0,8 do local a=math.pi*(1.15-1.5*i/8); pts[#pts+1]={-5*math.cos(a),5*math.sin(a)-1} end
        for i=1,8 do line(f,pts[i][1],pts[i][2],pts[i+1][1],pts[i+1][2]) end
        line(f,5,0,7.5,4.5); line(f,5,0,0.5,1.5)
    end,
    chevron=function(f) line(f,-3.5,1.8,0,-1.8,1.4); line(f,0,-1.8,3.5,1.8,1.4) end,
    grid=function(f) for _,p in ipairs({{-3,3},{3,3},{-3,-3},{3,-3}}) do box(f,p[1],p[2],4,4) end end,
    canvas=function(f) poly(f,{{-6,5},{6,5},{6,-5},{-6,-5}},1.2); box(f,-1,1,4,3) end,
    dots=function(f) for _,x in ipairs({-5,0,5}) do box(f,x,0,2.5,2.5) end end,
    drag=function(f) for _,p in ipairs({{-2,4},{2,4},{-2,0},{2,0},{-2,-4},{2,-4}}) do box(f,p[1],p[2],2,2) end end,
}
function C.glyph(parent,kind,size)
    local f=CreateFrame("Frame",nil,parent)
    f:SetSize(size or 20,size or 20)
    f.parts={}
    if f.CreateLine and f.CreateTexture then (C.GLYPHS[kind] or C.GLYPHS.workspace)(f) end
    function f:SetColor(name)
        local r,g,b,a=ns.Theme.Color(name)
        for _,p in ipairs(self.parts) do if p.SetVertexColor then p:SetVertexColor(r,g,b,a) end end
    end
    f:SetColor("muted")
    return f
end

-- Controls --------------------------------------------------------------------------------------------
local function plain(parent,kind)
    local Theme=ns.Theme
    local b=CreateFrame(kind or "Button",nil,parent,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(b,"none","none")
    return b
end

-- Segmented control (Grid | Canvas): options {{id,label,glyph?}}, onPick(id).
function C.seg(parent,options,onPick)
    local Theme=ns.Theme
    local f=Theme.CreatePanel(parent,"dark","border")
    f:SetHeight(24)
    f.buttons={}
    local x=2
    for i,o in ipairs(options) do
        local b=plain(f)
        b.id=o[1]
        b.glyph=false
        local left=8
        if o[3] then
            b.glyph=C.glyph(b,o[3],14)
            b.glyph:SetPoint("LEFT",6,0)
            left=22
        end
        b.label=C.text(b,"small","muted")
        b.label:SetPoint("LEFT",left,0)
        b.label:SetText(o[2])
        local w=math.floor((b.label:GetStringWidth() or 40)+left+10)
        b:SetSize(w,20)
        b:SetPoint("LEFT",x,0)
        x=x+w+2
        b:SetScript("OnClick",function() onPick(o[1]) end)
        b:SetScript("OnEnter",function(self) if not self.on then self.label:SetTextColor(Theme.Color("text")) end end)
        b:SetScript("OnLeave",function(self) if not self.on then self.label:SetTextColor(Theme.Color("muted")) end end)
        Theme.LabelTip(b,o[2])
        f.buttons[i]=b
    end
    f:SetWidth(x+1)
    function f:SetValue(id)
        for _,b in ipairs(self.buttons) do
            b.on=b.id==id
            Theme.SetBackgroundColor(b,b.on and "accentDim" or "none")
            b.label:SetTextColor(Theme.Color(b.on and "accent" or "muted"))
            if b.glyph then b.glyph:SetColor(b.on and "accent" or "muted") end
        end
        self.value=id
    end
    return f
end

-- Dropdown-looking button (input colours, chevron right): onClick(self) opens a menu.
function C.dropdown(parent,width,onClick)
    local Theme=ns.Theme
    local b=CreateFrame("Button",nil,parent,Theme.BACKDROP_TEMPLATE)
    Theme.ApplyBackdrop(b,"dark","border")
    b:SetSize(width or 140,24)
    b.label=C.text(b,"small","text")
    b.label:SetPoint("LEFT",8,0); b.label:SetPoint("RIGHT",-20,0)
    b.label:SetJustifyV("MIDDLE"); b.label:SetWordWrap(false)
    b.chevron=C.glyph(b,"chevron",12)
    b.chevron:SetPoint("RIGHT",-6,0)
    b:SetScript("OnClick",onClick)
    b:SetScript("OnEnter",function(self) Theme.SetBorderColor(self,"accent") end)
    b:SetScript("OnLeave",function(self) Theme.SetBorderColor(self,"border") end)
    function b:SetLabel(v) self.label:SetText(v or ""); Theme.NoteLabel(self,v) end
    Theme.LabelTip(b)
    return b
end

-- Side rail button: glyph over a small label; selected = tinted with accent border.
function C.railButton(parent,glyph,label,onClick)
    local Theme=ns.Theme
    local b=plain(parent)
    b:SetSize(60,53)
    b.glyph=C.glyph(b,glyph,20)
    b.glyph:SetPoint("CENTER",0,7)
    b.label=C.text(b,"rail","muted")
    b.label:SetPoint("BOTTOM",0,7); b.label:SetJustifyH("CENTER")
    b.label:SetText(label or "")
    b:SetScript("OnClick",onClick)
    local function paint(self,hover)
        local on=self.selected
        Theme.SetBackgroundColor(self,on and "accentDim" or (hover and "highlight" or "none"))
        Theme.SetBorderColor(self,on and "accent" or (hover and "border" or "none"))
        self.glyph:SetColor(on and "accent" or (hover and "text" or "muted"))
        self.label:SetTextColor(Theme.Color(on and "accent" or "muted"))
    end
    b:SetScript("OnEnter",function(self) paint(self,true) end)
    b:SetScript("OnLeave",function(self) paint(self,false) end)
    function b:SetSelected(on) self.selected=on and true or false; paint(self,false) end
    b:SetSelected(false)
    Theme.LabelTip(b,label)
    return b
end

-- Workspace tab in the title bar: ghost, the active one tinted with accent border.
function C.titleTab(parent,label,onClick)
    local Theme=ns.Theme
    local b=plain(parent)
    b:SetHeight(26)
    b.label=C.text(b,"small","muted")
    b.label:SetPoint("CENTER",0,0); b.label:SetJustifyH("CENTER"); b.label:SetJustifyV("MIDDLE")
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:SetScript("OnClick",onClick)
    local function paint(self,hover)
        local on=self.selected
        Theme.SetBackgroundColor(self,on and "accentDim" or (hover and "highlight" or "none"))
        Theme.SetBorderColor(self,on and "accent" or "none")
        self.label:SetTextColor(Theme.Color(on and "accent" or (hover and "text" or "muted")))
    end
    b:SetScript("OnEnter",function(self) paint(self,true) end)
    b:SetScript("OnLeave",function(self) paint(self,false) end)
    function b:SetLabel(v)
        self.label:SetText(v or "")
        self:SetWidth(math.max(40,math.min(170,(self.label:GetStringWidth() or 60)+20)))
    end
    function b:SetSelected(on) self.selected=on and true or false; paint(self,false) end
    b:SetLabel(label)
    b:SetSelected(false)
    return b
end

-- Small rounded-looking info pill (border line, muted text).
function C.pill(parent)
    local Theme=ns.Theme
    local f=Theme.CreatePanel(parent,"none","border")
    f:SetHeight(20)
    f.text=C.text(f,"meta","muted")
    f.text:SetPoint("CENTER",0,0); f.text:SetJustifyV("MIDDLE")
    function f:SetText(v)
        self.text:SetText(v or "")
        self:SetWidth((self.text:GetStringWidth() or 60)+18)
    end
    return f
end

-- Upper-case small label (prototype .eyebrow).
function C.eyebrow(parent,text)
    local t=C.text(parent,"eyebrow","muted")
    t:SetText(string.upper(text or ""))
    return t
end

-- QA-089: round steps for a value axis from lo to hi (at most want+1 values, seconds in clock steps)
function C.ticks(lo,hi,unit,want)
    local out={}
    local span=hi-lo
    if not (span>0 and span<math.huge) then return out end
    local raw=span/math.max(1,want or 3)
    local step
    if unit=="seconds" then
        for _,s in ipairs({1,5,10,30,60,300,600,1800,3600,7200,14400,28800,43200,86400}) do if s>=raw then step=s; break end end
        step=step or math.ceil(raw/86400)*86400
    else
        local power=10^math.floor(math.log(raw)/math.log(10)+1e-9)
        for _,f in ipairs({1,2,5,10}) do if f*power>=raw*(1-1e-9) then step=f*power; break end end
        step=step or 10*power
        if unit=="count" or unit=="copper" or unit=="xp" then step=math.max(1,math.floor(step+0.5)) end
    end
    for i=math.ceil(lo/step-1e-9),math.floor(hi/step+1e-9) do out[#out+1]=i*step end
    return out
end
-- R4-64: a list longer than its place scrolls with the mouse wheel, wide tables sideways with Shift. Only an
-- area that really has more to show takes the wheel; at its end the wheel goes on to the page (or the camera).
-- state keeps the position {offset,side}. Returns the first row and column offset.
function C.scroll(frame,state,total,fit,redraw,sideMax)
    local function clamp(v,max) return math.max(0,math.min(max,math.floor(v or 0))) end
    state.max,state.sideMax=math.max(0,total-fit),math.max(0,sideMax or 0)
    state.offset,state.side=clamp(state.offset,state.max),clamp(state.side,state.sideMax)
    state.step=fit>=6 and 3 or 1
    frame.wheelState,frame.wheelRedraw=state,redraw
    local on=state.max>0 or state.sideMax>0
    if on and not rawget(frame,"wheelReady") then
        frame.wheelReady=true
        frame:SetScript("OnMouseWheel",function(self,delta)
            local s=self.wheelState
            local side=s.sideMax>0 and (s.max==0 or IsShiftKeyDown and IsShiftKeyDown())
            local key,max,step="offset",s.max,s.step
            if side then key,max,step="side",s.sideMax,1 end
            local to=clamp(s[key]-delta*step,max)
            if to~=s[key] then s[key]=to; self.wheelRedraw(); return end
            local up=self:GetParent()
            while up do
                local handler=up.GetScript and up:GetScript("OnMouseWheel")
                if handler then handler(up,delta); return end
                up=up.GetParent and up:GetParent()
            end
        end)
    end
    if frame.EnableMouseWheel then frame:EnableMouseWheel(on) end
    local thumb=rawget(frame,"wheelThumb")
    if state.max>0 then
        if not thumb then
            thumb=CreateFrame("Frame",nil,frame)
            local mark=thumb:CreateTexture(nil,"OVERLAY")
            mark:SetPoint("TOPRIGHT"); mark:SetPoint("BOTTOMRIGHT"); mark:SetWidth(3)
            mark:SetTexture(FLAT); mark:SetVertexColor(ns.Theme.Color("muted"))
            thumb:EnableMouse(true)
            thumb.ovForward=true -- keep scrollbar dragging separate from HUD dragging
            thumb:SetScript("OnMouseDown",function(self,button)
                if button~="LeftButton" or type(GetCursorPosition)~="function" then return end
                local _,start=GetCursorPosition()
                local startOffset=frame.wheelState.offset
                self:SetScript("OnUpdate",function(handle)
                    if type(IsMouseButtonDown)=="function" and not IsMouseButtonDown("LeftButton") then
                        handle:SetScript("OnUpdate",nil)
                        return
                    end
                    local _,y=GetCursorPosition()
                    local current=frame.wheelState
                    local travel=handle.travel*((frame.GetEffectiveScale and frame:GetEffectiveScale()) or 1)
                    if travel<=0 then return end
                    local offset=clamp(startOffset+(start-y)*current.max/travel+0.5,current.max)
                    if offset~=current.offset then current.offset=offset; frame.wheelRedraw() end
                end)
            end)
            thumb:SetScript("OnMouseUp",function(self,button) if button=="LeftButton" then self:SetScript("OnUpdate",nil) end end)
            frame.wheelThumb=thumb
        end
        local h=frame:GetHeight() or 0
        local size=math.max(math.min(h,12),h*fit/total)
        thumb.travel=h-size
        thumb:SetFrameLevel((frame:GetFrameLevel() or 1)+2)
        thumb:ClearAllPoints(); thumb:SetSize(9,math.max(1,size))
        thumb:SetPoint("TOPRIGHT",frame,"TOPRIGHT",0,-thumb.travel*state.offset/state.max)
        thumb:Show()
    elseif thumb then
        thumb:SetScript("OnUpdate",nil)
        thumb:Hide()
    end
    return state.offset,state.side
end

-- One-pixel line texture.
function C.rule(parent,vertical,color)
    local t=parent:CreateTexture(nil,"BORDER")
    t:SetTexture(FLAT)
    t:SetVertexColor(ns.Theme.Color(color or "border"))
    if vertical then t:SetWidth(1) else t:SetHeight(1) end
    return t
end
