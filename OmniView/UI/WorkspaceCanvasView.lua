local _,ns=...
-- R4-47: draws a free surface (WorkspaceCanvas) into the chart area of a card, in the workspace, the
-- creator preview and on the HUD. Shapes are filled with plain and circle-masked textures and outlined
-- with lines; checklist symbols and table switches are buttons whose state belongs to the placed element.
local V={}
ns.WorkspaceCanvasView=V

local FLAT="Interface\\Buttons\\WHITE8X8"
local CIRCLE="Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
V.SYMBOL_TEXTURES={
    check="Interface\\RaidFrame\\ReadyCheck-Ready",
    cross="Interface\\RaidFrame\\ReadyCheck-NotReady",
    warn="Interface\\GossipFrame\\AvailableQuestIcon",
}
local function rgb(hex,fallback)
    if hex and ns.WorkspaceTheme and ns.WorkspaceTheme.rgb then return ns.WorkspaceTheme.rgb(hex) end
    return ns.Theme.Color(fallback or "text")
end

-- pools: everything drawn last time is hidden, then reused in order
local function pool(view,kind,make)
    view.pools[kind]=view.pools[kind] or {list={},used=0}
    local p=view.pools[kind]
    p.used=p.used+1
    local obj=p.list[p.used]
    if not obj then obj=make(); p.list[p.used]=obj end
    return obj
end
local function clearLive(view)
    for _,p in pairs(view.livePools or {}) do p.used=0; for _,t in ipairs(p.list) do t:Hide() end end
end
local function resetPools(view)
    clearLive(view)
    for kind,p in pairs(view.pools) do
        -- Retain hovered cells across refreshes. Unused cells are hidden after layout.
        if kind~="itemTip" then
            for i=1,#p.list do local o=p.list[i]; if o.Hide then o:Hide() end end
        end
        p.used=0
    end
end

function V.create(parent,card)
    local view={parent=parent,card=card,pools={},slots={}}
    view.layer=CreateFrame("Frame",nil,parent)
    view.layer:SetAllPoints(parent)
    setmetatable(view,{__index=V})
    return view
end

-- R4-239: what lies above what inside one layer. The client gives no order to pictures of the same level, and reused
-- ones keep the order of an earlier drawing; so every fill names its place: view.sub -8..7, 0 when nothing is said.
local function rank(view,t,above)
    local layer,sub=above and not view.paper and "ARTWORK" or "BACKGROUND",view.sub or 0
    if t.SetDrawLayer and (rawget(t,"ovLayer")~=layer or rawget(t,"ovSub")~=sub) then
        t.ovLayer,t.ovSub=layer,sub
        t:SetDrawLayer(layer,sub)
    end
end
-- drawing helpers (pixels inside the layer, y downwards) ------------------------------------------------
local function tex(view,x,y,w,h,r,g,b,a,round)
    local t=pool(view,round and "circle" or "rect",function()
        local t=view.layer:CreateTexture(nil,"BACKGROUND")
        t:SetTexture(FLAT)
        if round and view.layer.CreateMaskTexture and t.AddMaskTexture then
            local m=view.layer:CreateMaskTexture()
            if m then
                m:SetTexture(CIRCLE,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
                m:SetAllPoints(t)
                t:AddMaskTexture(m)
            end
        end
        return t
    end)
    t:ClearAllPoints()
    -- pooled: an item icon may have been on this texture before
    t:SetTexture(FLAT)
    t:SetPoint("TOPLEFT",view.layer,"TOPLEFT",x,-y)
    t:SetSize(math.max(1,w),math.max(1,h))
    t:SetVertexColor(r or 1,g or 1,b or 1,(a or 1)*(view.shade or 1))
    rank(view,t)
    t:Show()
    if view.capture then view.capture[#view.capture+1]=t end
    return t
end
local function line(view,x1,y1,x2,y2,width,r,g,b)
    if not view.layer.CreateLine then return end
    local l=pool(view,"line",function() return view.layer:CreateLine(nil,"ARTWORK") end)
    l:SetColorTexture(r,g,b,view.shade or 1)
    l:SetThickness(width or 1)
    l:SetStartPoint("TOPLEFT",view.layer,x1,-y1)
    l:SetEndPoint("TOPLEFT",view.layer,x2,-y2)
    rank(view,l,true)
    l:Show()
    if view.capture then view.capture[#view.capture+1]=l end
    return l
end
local function text(view,x,y,w,h,value,size,r,g,b,align,fit,font,outline)
    local fs=pool(view,"text",function()
        local f=view.layer:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        f:SetWordWrap(true)
        return f
    end)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT",view.layer,"TOPLEFT",x,-y)
    fs:SetSize(math.max(1,w),math.max(1,h))
    if fs.SetFont and ns.WorkspaceChrome and ns.WorkspaceChrome.FONT_TEXT then
        if outline==nil then outline=view.outline end
        ns.WorkspaceChrome.setFont(fs,font or view.font,size or 12,outline and "OUTLINE" or "")
    end
    fs:SetJustifyH(align or "LEFT"); fs:SetJustifyV("MIDDLE")
    fs:SetTextColor(r,g,b,1)
    -- dark ink on light paper has no shadow, it would only blur it
    if fs.SetShadowColor then fs:SetShadowColor(0,0,0,r*0.3+g*0.59+b*0.11>0.42 and 1 or 0) end
    if fs.SetTextScale and rawget(fs,"canvasScaled") then
        fs:SetTextScale(1)
        fs.canvasScaled=nil
    end
    fs:SetText(value or "")
    fs:Show()
    if fit and fs.IsTruncated and fs.SetTextScale then
        local scale=1
        for _=1,6 do
            if not fs:IsTruncated() then break end
            scale=scale*0.8
            fs:SetTextScale(scale)
            fs.canvasScaled=true
        end
    end
    return fs
end
-- R4-218: a press counts at once. A display is drawn anew every second and after every event; a click that waits for
-- the mouse button to come up was lost whenever that happened in between.
local function button(view,x,y,w,h,onClick)
    local bt=pool(view,"button",function()
        local f=CreateFrame("Button",nil,view.layer)
        if f.RegisterForClicks then f:RegisterForClicks("LeftButtonDown","RightButtonUp") end
        f.icon=f:CreateTexture(nil,"OVERLAY")
        f.icon:SetAllPoints()
        -- R4-227: a styled button changes its look under the mouse and while pressed, without a redraw
        if f.HookScript then
            for _,event in ipairs({"OnEnter","OnLeave","OnMouseDown","OnMouseUp"}) do
                f:HookScript(event,function(self) local paint=rawget(self,"ovPaint"); if paint then paint(event) end end)
            end
        end
        return f
    end)
    bt.ovPaint=nil
    bt.ovTip=nil
    if rawget(bt,"ovDrop") then bt.ovDrop=nil; bt:SetScript("OnReceiveDrag",nil) end
    bt:ClearAllPoints()
    bt:SetPoint("TOPLEFT",view.layer,"TOPLEFT",x,-y)
    bt:SetSize(math.max(1,w),math.max(1,h))
    bt:SetFrameLevel((view.layer:GetFrameLevel() or 1)+1)
    bt:SetScript("OnClick",function(_,key)
        if key=="RightButton" then
            local handler=view.card:GetScript("OnMouseUp")
            if handler then handler(view.card,key) end
        else onClick() end
    end)
    bt.icon:Hide()
    bt:Show()
    return bt
end

local function hideItemTip(frame)
    local tip=GameTooltip
    if tip and tip.GetOwner and tip:GetOwner()==frame then tip:Hide() end
end

local function showItemTip(frame)
    local tip=GameTooltip
    if not (tip and tip.SetOwner and tip.SetHyperlink) then return end
    local link=ns.WorkspaceProvider.itemLink(frame.itemID,frame.variantRef)
    ns.Theme.AnchorTooltip(frame)
    local base="item:"..frame.itemID
    if (link and pcall(tip.SetHyperlink,tip,link)) or pcall(tip.SetHyperlink,tip,base) then
        tip:Show()
    else
        tip:Hide()
    end
end

-- Item cells always use native mouseover. Keep hit frames separate from clickable table controls.
-- R4-243: click = what a click on the row below does. The frame only wants the mouse for its tooltip, but the game may
-- still hand it the click; then it passes it on.
local function itemTip(view,x,y,w,h,id,variant,click,lit)
    local frame=pool(view,"itemTip",function()
        local f=CreateFrame("Frame",nil,view.layer)
        f:EnableMouse(true)
        if f.SetMouseClickEnabled then f:SetMouseClickEnabled(false) end
        f:SetScript("OnEnter",function(self) local lit=rawget(self,"ovLit"); if lit then lit("OnEnter") end; showItemTip(self) end)
        f:SetScript("OnLeave",function(self) local lit=rawget(self,"ovLit"); if lit then lit("OnLeave") end; hideItemTip(self) end)
        f:SetScript("OnHide",hideItemTip)
        f:SetScript("OnMouseDown",function(self,key)
            local act=rawget(self,"ovClick")
            if key=="LeftButton" and act then act() end
        end)
        f:SetScript("OnMouseUp",function(_,key)
            local handler=key=="RightButton" and view.card and view.card:GetScript("OnMouseUp")
            if handler then handler(view.card,key) end
        end)
        if f.SetMouseClickEnabled then f:SetMouseClickEnabled(false) end
        f.ovTipOnly=true
        f:SetScript("OnMouseWheel",function(_,delta)
            local wheel=view.wheel
            local handler=wheel and wheel:GetScript("OnMouseWheel")
            if handler then handler(wheel,delta) end
        end)
        return f
    end)
    local changed=rawget(frame,"itemID")~=id or rawget(frame,"variantRef")~=variant
    frame.itemID,frame.variantRef,frame.ovClick,frame.ovLit=id,variant,click,lit
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT",view.layer,"TOPLEFT",x,-y)
    frame:SetSize(w,h)
    if frame.EnableMouseWheel then frame:EnableMouseWheel(view.wheel and view.wheel:IsShown() or false) end
    frame:Show()
    if GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner()==frame then
        if not frame:IsMouseOver() then hideItemTip(frame)
        elseif changed then showItemTip(frame) end
    end
end

local function finishSlots(slots)
    for _,slot in pairs(slots) do
        if not slot.placed then slot.layer:Hide() end
        local tips=slot.pools.itemTip
        if tips then for i=tips.used+1,#tips.list do tips.list[i]:Hide() end end
    end
end

-- QA-132 (owner 17.12.2026): a text, a line of a checklist or a free table is changed right where it stands, on the
-- workspace and on the screen. Two presses in a row open the text. Presses, not clicks: a display is redrawn every
-- second, and a button that is drawn anew in between loses its click.
local function textArea(view,x,y,w,h,ctx,index,row,menu)
    local a=pool(view,"area",function()
        local f=CreateFrame("Button",nil,view.layer)
        f:SetScript("OnMouseDown",function(self,key)
            if key~="LeftButton" then return end
            local now,last=GetTime(),rawget(self,"pressed")
            self.pressed=now
            if last and now-last<0.4 then self.pressed=nil; self.edit(self.index,self,self.row) end
        end)
        f:SetScript("OnMouseUp",function(self,key)
            if key~="RightButton" then return end
            if rawget(self,"ovMenu") then self.menu(self.index,self,self.row); return end
            local handler=view.card:GetScript("OnMouseUp")
            if handler then handler(view.card,key) end
        end)
        return f
    end)
    if rawget(a,"index")~=index or rawget(a,"row")~=row then a.pressed=nil end
    a.index,a.row,a.edit,a.menu=index,row,ctx.editText,ctx.pieceMenu
    a.ovMenu=menu and ctx.pieceMenu~=nil or false
    a:ClearAllPoints()
    a:SetPoint("TOPLEFT",view.layer,"TOPLEFT",x,-y)
    a:SetSize(math.max(1,w),math.max(1,h))
    a:SetFrameLevel((view.layer:GetFrameLevel() or 1)+1)
    a:Show()
    return a
end

-- R4-64: the area of a list or table that takes the mouse wheel when more rows exist than fit
local function scroller(view,state,x,y,w,h,total,fit,redraw,sideMax)
    local f=view.wheel
    if not f then f=CreateFrame("Frame",nil,view.layer); view.wheel=f end
    f:ClearAllPoints(); f:SetPoint("TOPLEFT",view.layer,"TOPLEFT",x,-y)
    f:SetSize(math.max(1,w),math.max(1,h))
    f:SetFrameLevel(view.layer:GetFrameLevel() or 1)
    f:SetShown(total>fit or (sideMax or 0)>0)
    return ns.WorkspaceChrome.scroll(f,state,total,fit,redraw or function() end,sideMax)
end
-- Rows keep their design height while they stay readable; otherwise as many as fit at a comfortable height.
local function rowPitch(h,count,least,comfortable)
    if count<1 then return h,0 end
    if h/count>=least then return h/count,count end
    local fit=math.max(1,math.floor(h/comfortable))
    return h/fit,fit
end

-- outline of a rectangle with rounded corners (or an ellipse) as points
local function roundOutline(x,y,w,h,radius)
    local pts={}
    local r=math.min(radius,w/2,h/2)
    local corners={{x+w-r,y+r,-90},{x+w-r,y+h-r,0},{x+r,y+h-r,90},{x+r,y+r,180}}
    for _,c in ipairs(corners) do
        for s=0,6 do
            local a=math.rad(c[3]+s*15)
            pts[#pts+1]={c[1]+math.cos(a)*r,c[2]+math.sin(a)*r}
        end
    end
    return pts
end
local function ellipse(x,y,w,h)
    local pts={}
    for s=0,35 do
        local a=math.rad(s*10)
        pts[#pts+1]={x+w/2+math.cos(a)*w/2,y+h/2+math.sin(a)*h/2}
    end
    return pts
end
local function polyline(view,pts,closed,width,r,g,b)
    for i=1,#pts-1 do line(view,pts[i][1],pts[i][2],pts[i+1][1],pts[i+1][2],width,r,g,b) end
    if closed and #pts>2 then line(view,pts[#pts][1],pts[#pts][2],pts[1][1],pts[1][2],width,r,g,b) end
end
-- R4-239: an area with straight slanted edges (UI/Shapes.lua) instead of steps
local function area(view,pts,r,g,b,a)
    local p=view.pools.quad
    if not p then p={list={},used=0}; view.pools.quad=p end
    local first=p.used
    p.used=ns.Shapes.polygon(view.layer,p.list,first,pts,r or 1,g or 1,b or 1,(a or 1)*(view.shade or 1),view.capture)
    for i=first+1,p.used do rank(view,p.list[i]) end
end
local function roundFill(view,x,y,w,h,radius,r,g,b,a)
    if math.min(radius,w/2,h/2)<1 then return tex(view,x,y,w,h,r,g,b,a) end
    area(view,roundOutline(x,y,w,h,radius),r,g,b,a)
end

-- R4-227 (owner 21.12.2026): buttons with their own look. Symbols are vector figures in 0..1 of a square.
local ICON_POLY={
    play={0.2,0.1, 0.9,0.5, 0.2,0.9},
    up={0.1,0.75, 0.5,0.25, 0.9,0.75},
    down={0.1,0.25, 0.9,0.25, 0.5,0.75},
    left={0.75,0.1, 0.75,0.9, 0.25,0.5},
    right={0.25,0.1, 0.75,0.5, 0.25,0.9},
}
local ICON_BARS={
    pause={{0.18,0.12,0.24,0.76},{0.58,0.12,0.24,0.76}},
    stop={{0.15,0.15,0.7,0.7}},
    menu={{0.1,0.18,0.8,0.12},{0.1,0.44,0.8,0.12},{0.1,0.7,0.8,0.12}},
    plus={{0.1,0.44,0.8,0.12},{0.44,0.1,0.12,0.8}},
    minus={{0.1,0.44,0.8,0.12}},
}
local function fillPoly(view,flat,x,y,w,h,r,g,b,a)
    local pts={}
    for i=1,#flat,2 do pts[#pts+1]={x+flat[i]*w,y+flat[i+1]*h} end
    area(view,pts,r,g,b,a)
end
V.ICON_NAMES={}
function V.icon(view,name,x,y,side,r,g,b)
    local lw=math.max(1,side/8)
    if ICON_POLY[name] then fillPoly(view,ICON_POLY[name],x,y,side,side,r,g,b)
    elseif ICON_BARS[name] then
        for _,bar in ipairs(ICON_BARS[name]) do tex(view,x+bar[1]*side,y+bar[2]*side,bar[3]*side,bar[4]*side,r,g,b) end
    elseif name=="record" or name=="dot" then
        local d=name=="dot" and side*0.4 or side*0.7
        tex(view,x+(side-d)/2,y+(side-d)/2,d,d,r,g,b,1,true)
    elseif name=="check" then
        line(view,x+side*0.12,y+side*0.55,x+side*0.4,y+side*0.82,lw*1.4,r,g,b)
        line(view,x+side*0.4,y+side*0.82,x+side*0.9,y+side*0.18,lw*1.4,r,g,b)
    elseif name=="cross" then
        line(view,x+side*0.18,y+side*0.18,x+side*0.82,y+side*0.82,lw*1.4,r,g,b)
        line(view,x+side*0.82,y+side*0.18,x+side*0.18,y+side*0.82,lw*1.4,r,g,b)
    elseif name=="reset" then
        local pts={}
        for s=0,10 do
            local a=math.rad(-60+s*30)
            pts[#pts+1]={x+side/2+math.cos(a)*side*0.36,y+side/2+math.sin(a)*side*0.36}
        end
        polyline(view,pts,false,lw,r,g,b)
        local tip=pts[#pts]
        fillPoly(view,{0,0, 1,0.5, 0,1},tip[1]-side*0.06,tip[2]-side*0.26,side*0.26,side*0.26,r,g,b)
    elseif name=="trash" then
        polyline(view,{{x+side*0.25,y+side*0.3},{x+side*0.75,y+side*0.3},{x+side*0.7,y+side*0.9},{x+side*0.3,y+side*0.9}},true,lw,r,g,b)
        tex(view,x+side*0.15,y+side*0.18,side*0.7,lw,r,g,b)
        tex(view,x+side*0.4,y+side*0.08,side*0.2,side*0.1,r,g,b)
    elseif name=="star" then
        fillPoly(view,ns.WorkspaceParts.POLYGONS.star,x,y,side,side,r,g,b)
    elseif ns.WorkspaceLayout.isIcon(name) then
        -- R4-255: a drawn sign on a button
        local t=pool(view,"sign",function() return view.layer:CreateTexture(nil,"OVERLAY",nil,2) end)
        t:ClearAllPoints(); t:SetPoint("TOPLEFT",view.layer,"TOPLEFT",x,-y); t:SetSize(math.max(1,side),math.max(1,side))
        ns.UI.Standalone.SetPartIcon(t,name,side<28)
        ns.UI.Standalone.TintIcon(t,name)
        t.ovSign=true
        t:Show()
    end
end
local function dim(r,g,b) return r*0.45+0.12,g*0.45+0.12,b*0.45+0.12 end
-- One button. o: {style, fallback (canvas.buttons), active, disabled, label, icon, size, k, r,g,b, align, onClick}.
-- Without any style it looks as before: an outlined rounded box with its text.
-- R4-238: an explanation under the mouse; clicks go through to what lies below
local function tipArea(view,x,y,w,h,words)
    if not words or not (ns.Theme and ns.Theme.SetTip) then return end
    local f=pool(view,"tipArea",function()
        local f=CreateFrame("Frame",nil,view.layer)
        f:EnableMouse(true)
        if f.SetMouseClickEnabled then f:SetMouseClickEnabled(false) end
        f.ovTipOnly=true
        return f
    end)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT",view.layer,"TOPLEFT",x,-y)
    f:SetSize(math.max(1,w),math.max(1,h))
    f:SetFrameLevel((view.layer:GetFrameLevel() or 1)+1)
    ns.Theme.SetTip(f,words)
    f:Show()
    return f
end
-- R4-298: every value of a chart under the mouse. Columns fill their slot, the points of a line sit in the middle of
-- theirs; words(i) = the text. At most 120 areas, a longer series tells every 2nd, 3rd … value.
local function hoverPoints(view,n,x,y,w,h,columns,words)
    if n<1 then return end
    local slot=columns and w/n or w/math.max(1,n-1)
    local step=math.ceil(n/120)
    for i=1,n,step do
        local tip=words(i)
        if tip then
            local from=columns and (i-1)*slot or (i-1)*slot-slot*step/2
            local to=math.min(w,from+slot*step)
            from=math.max(0,from)
            if n==1 then from,to=0,w end
            tipArea(view,x+from,y,to-from,h,tip)
        end
    end
end
-- picture of a row's item or ability
local function pictureOf(group,key,itemID)
    if group=="spell" then
        local ask=type(C_Spell)=="table" and C_Spell.GetSpellTexture or GetSpellTexture
        if type(ask)~="function" or type(key)~="number" then return nil end
        local ok,icon=pcall(ask,key)
        return ok and icon or nil
    end
    local ask=C_Item and rawget(C_Item,"GetItemIconByID") or GetItemIcon
    return type(ask)=="function" and itemID and ask(itemID) or nil
end
function V.picture(group,id) return pictureOf(group,id,id) end
-- pictures lie above the bars and fields of their piece
local function picture(v,x,y,side,file)
    local t=pool(v,"picture",function() return v.layer:CreateTexture(nil,"ARTWORK",nil,1) end)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT",v.layer,"TOPLEFT",x,-y)
    t:SetSize(math.max(1,side),math.max(1,side))
    t:SetTexture(file); t:SetTexCoord(0,1,0,1); t:SetVertexColor(1,1,1,1)
    t:Show()
    return t
end
-- R4-239: a picture on the surface: a symbol of the workspace, or the picture of an item or a spell of the game
function V.pictureOf(self,v,p,x,y,w,h,color)
    local side=math.min(w,h)
    local t=pool(v,p.round and "pictureRound" or "picture",function()
        local t=v.layer:CreateTexture(nil,"ARTWORK",nil,1)
        if p.round and v.layer.CreateMaskTexture and t.AddMaskTexture then
            local m=v.layer:CreateMaskTexture()
            if m then
                m:SetTexture(CIRCLE,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
                m:SetAllPoints(t)
                t:AddMaskTexture(m)
            end
        end
        return t
    end)
    t:ClearAllPoints()
    t:SetPoint("TOPLEFT",v.layer,"TOPLEFT",x+(w-side)/2,-(y+(h-side)/2))
    t:SetSize(math.max(1,side),math.max(1,side))
    if p.symbol then
        ns.UI.Standalone.SetPartIcon(t,p.symbol,side<28)
    else
        local id=p.item or p.spell
        if type(id)=="table" then id=tonumber(ns.WorkspaceControls.get(self.context.ws,id.var,self.context.def)) end
        local file=id and pictureOf(p.spell and "spell" or "item",id,id)
        if not file then t:Hide(); return nil end
        t:SetTexture(file); t:SetTexCoord(0.06,0.94,0.06,0.94)
        if p.item and not p.quiet then itemTip(v,x,y,w,h,id) end
    end
    if color then ns.UI.Standalone.TintIcon(t,p.symbol,rgb(color)) else ns.UI.Standalone.TintIcon(t,p.symbol) end
    t:Show()
    return t
end
local function rowItem(group,row)
    local itemID,variantRef
    if group=="item" or group=="itemID" then itemID,variantRef=row.key,row.variantRef
    elseif group=="variantRef" then
        variantRef=row.key
        local variant=ns.WorkspaceProvider.state.variants[variantRef]
        itemID=variant and variant.item
    end
    if type(itemID)~="number" or itemID<=0 then itemID=nil end
    return itemID,variantRef
end
local WORDS={text=true,class=true,race=true,sex=true,map=true,item=true,spell=true,quest=true,npc=true}
-- the value a table column shows for a row, as number and as text
local function cellOf(ctx,p,c,n,row,units)
    local Q=ns.WorkspaceQuery
    if ns.WorkspaceCanvas.COMPUTED[c.show] then
        local v=row.cells and row.cells[n]
        if v==nil then return nil,c.empty or "–" end
        if c.format=="start" and type(v)=="number" then return v,ctx.label("start",v) end
        return v,ctx.format(ns.WorkspaceChange.unit(c.formula,Q.displayUnit(units[n],c.unit)),v)
    elseif c.show=="value" then
        return row.value,ctx.format(c.unit or ns.WorkspaceChange.unit(p,Q.checkQuery(p.query) or "number"),row.value)
    end
end
-- R4-238: the rows of a table as a grid of pictures, p.tiles beside each other. Below each picture the first number of
-- the row in its warning colour; everything else stands in the tooltip. A row click chooses, as in the table.
function V.tiles(self,v,p,rows,result,x,y,w,h,size,k,r,g,b,wheel,again,choose)
    local ctx=self.context
    local gap=4*k
    local perRow=p.tiles
    local label=size+4
    local side=math.max(8,(w-6-gap*(perRow-1))/perRow)
    local pitch=side+label+gap
    -- pictures never get higher than the piece
    if pitch>h then side=math.max(8,h-label-gap); pitch=side+label+gap end
    local lines=math.ceil(#rows/perRow)
    local fit=math.max(1,math.floor((h+gap)/pitch))
    local offset=scroller(v,wheel,x,y,w,h,lines,fit,again)
    local main
    for n,c in ipairs(p.columns) do if not main and (ns.WorkspaceCanvas.COMPUTED[c.show] or c.show=="value") then main=n end end
    for i=offset*perRow+1,math.min(#rows,(offset+fit)*perRow) do
        local row=rows[i]
        local at=i-offset*perRow-1
        local tx,ty=x+(at%perRow)*(side+gap),y+math.floor(at/perRow)*pitch
        local itemID=rowItem(p.query.group,row)
        local name=row.label or ctx.label(p.query.group,row.key,p.query.source)
        local icon=pictureOf(p.query.group,row.key,itemID)
        if choose and choose.is(row) then tex(v,tx-2,ty-2,side+4,side+label+4,0.2,0.55,0.93,0.6) end
        if icon then
            picture(v,tx,ty,side,icon)
        else
            tex(v,tx,ty,side,side,r,g,b,0.12)
            text(v,tx+2,ty,side-4,side,name,math.max(6,size-2),r,g,b,"CENTER",true)
        end
        local words={name}
        for n,c in ipairs(p.columns) do
            local value,shown=cellOf(ctx,p,c,n,row,result.units)
            if shown then
                if n==main then
                    local warn=ns.WorkspaceCanvas.cellColor(c,n,row,value)
                    local cr,cg,cb=r,g,b
                    if warn then cr,cg,cb=rgb(warn) end
                    text(v,tx-gap/2,ty+side,side+gap,label,shown,size,cr,cg,cb,"CENTER",true)
                end
                words[#words+1]=((c.title or "")~="" and c.title or ns.WorkspaceProvider.fieldLabel("value",ns.Locale.lang()))..": "..shown
            end
        end
        if choose then
            local bt=button(v,tx,ty,side,side+label,function() choose.pick(row) end)
            ns.Theme.SetTip(bt,table.concat(words,"\n"))
        else tipArea(v,tx,ty,side,side+label,table.concat(words,"\n")) end
        self.drawn[#self.drawn+1]={tile=row.key,value=main and select(2,cellOf(ctx,p,p.columns[main],main,row,result.units)),label=name}
    end
end
-- R4-239 (owner 22.12.2026: "mal rund, mal groß, mal ohne hintergrund"): a number against its goal as a ring, a
-- speedometer, a filling column or a grid of boxes. share 0..1 or nil (unknown: only the empty track).
local TURN=2*math.pi
local function ringPool(v)
    v.pools.ring=v.pools.ring or {list={},used=0}
    return v.pools.ring
end
local function slices(v,x,y,w,h,list,slim)
    local rings=ringPool(v)
    local radius=math.max(3,math.min(w,h)/2)
    -- the middle counts from the bottom left corner of the layer
    local cx,cy=x+w/2,(v.high or 0)-(y+h/2)
    for _,s in ipairs(list) do
        if s[2]-s[1]>1e-4 then rings.used=ns.Shapes.slice(v.layer,rings.list,rings.used,cx,cy,radius,s[1],s[2],s[3],s[4],s[5],slim) end
    end
end
function V.gauge(v,p,x,y,w,h,share,most,r,g,b)
    share=type(share)=="number" and share==share and math.max(0,math.min(1,share)) or nil
    local tr,tg,tb
    if p.track then tr,tg,tb=rgb(p.track) else tr,tg,tb=0.08+r*0.2,0.08+g*0.2,0.08+b*0.2 end
    if p.look=="ring" or p.look=="arc" then
        local from,span=0,TURN
        if p.look=="arc" then from,span=-TURN*0.375,TURN*0.75 end
        local at=from+span*(share or 0)
        local whole=p.look=="ring" and 0.05 or 0
        slices(v,x,y,w,h,{{at,from+span+((share or 0)<=0 and whole or 0),tr,tg,tb},{from,at+(share==1 and whole or 0),r,g,b}},not p.thick)
    elseif p.look=="bar" then
        tex(v,x,y,w,h,tr,tg,tb)
        -- the number stands on the bar: it stays readable
        if share and share>0 then tex(v,x,y,w*share,h,r,g,b,p.number==false and 1 or 0.45) end
    elseif p.look=="column" then
        tex(v,x,y,w,h,tr,tg,tb)
        if share and share>0 then tex(v,x,y+h*(1-share),w,h*share,r,g,b) end
    elseif p.look=="cells" then
        local n=math.max(1,math.min(200,p.cells or type(most)=="number" and most==most and math.floor(most+0.5) or 10))
        -- as many beside each other as give the largest boxes; even rows are preferred
        local per,best=n,0
        for try=1,n do
            local side=math.min(w/try,h/math.ceil(n/try))*(n%try==0 and 1.15 or 1)
            if side>best then per,best=try,side end
        end
        local lines=math.ceil(n/per)
        local upward=h>w*1.5
        local cw,ch=w/per,h/lines
        local gap=math.max(1,math.min(cw,ch)*0.14)
        local full=math.floor((share or 0)*n+0.5)
        if share and share>0 and full<1 then full=1 end
        for i=0,n-1 do
            local on=i<full
            local at=math.floor(i/per)
            if upward then at=lines-1-at end
            tex(v,x+(i%per)*cw+gap/2,y+at*ch+gap/2,cw-gap,ch-gap,on and r or tr,on and g or tg,on and b or tb)
        end
    end
end
-- R4-238: one bar divided into parts, below it each part with its colour, value and share. R4-239: or a ring, its names beside it
function V.stack(v,p,res,x,y,w,h,size,r,g,b,format)
    local legend=p.legend~=false
    if p.look=="ring" then
        local side=math.min(legend and w*0.55 or w,h)
        local left=legend and x or x+(w-side)/2
        local list,at={},0
        for _,part in ipairs(res.rows) do
            local share=part.value and part.value>0 and res.sum>0 and part.value/res.sum or 0
            if share>0 then
                local cr,cg,cb=rgb(part.color)
                local gap=share<1 and math.min(share*0.3,0.006)*TURN or 0
                list[#list+1]={at+gap/2,at+share*TURN-gap/2+(share==1 and 0.05 or 0),cr,cg,cb}
                at=at+share*TURN
            end
        end
        if #list==0 then list[1]={0,TURN+0.05,0.08+r*0.2,0.08+g*0.2,0.08+b*0.2} end
        slices(v,left,y,side,h,list,not p.thick)
        if legend then
            local lh=math.min(h/#res.rows,size*2.2)
            local top=y+(h-lh*#res.rows)/2
            local lx=x+side+size*0.8
            for i,part in ipairs(res.rows) do
                local cr,cg,cb=rgb(part.color)
                local ly=top+(i-1)*lh
                tex(v,lx,ly+(lh-size*0.8)/2,size*0.8,size*0.8,cr,cg,cb,1,true)
                local shown=part.value and format(p.unit or res.unit,part.value) or "–"
                if part.value and part.value>0 and res.sum>0 then shown=shown.." ("..math.floor(part.value/res.sum*100+0.5).." %)" end
                text(v,lx+size*1.2,ly,x+w-lx-size*1.2,lh,part.title.."  "..shown,size,r,g,b,"LEFT",true)
            end
        end
        return
    end
    local lh=size+5
    local per=w>=420 and 3 or w>=240 and 2 or 1
    local lines=legend and math.ceil(#res.rows/per) or 0
    local bh=math.max(6,h-lines*lh-(lines>0 and 4 or 0))
    tex(v,x,y,w,bh,r,g,b,0.1)
    local at=x
    for i,part in ipairs(res.rows) do
        local cr,cg,cb=rgb(part.color)
        local share=part.value and part.value>0 and res.sum>0 and part.value/res.sum or 0
        if share>0 then
            tex(v,at,y,math.max(1,w*share),bh,cr,cg,cb)
            at=at+w*share
        end
        local shown=part.value and format(p.unit or res.unit,part.value) or "–"
        if share>0 then shown=shown.." ("..math.floor(share*100+0.5).." %)" end
        if legend then
            local lx,ly=x+((i-1)%per)*w/per,y+bh+4+math.floor((i-1)/per)*lh
            tex(v,lx,ly+(lh-8)/2,8,8,cr,cg,cb)
            text(v,lx+12,ly,w/per-16,lh,part.title.."  "..shown,size,r,g,b,"LEFT",true)
        end
    end
end

-- A click that asks first where the control has a question ("confirm").
function V.asked(p,run)
    if not p.confirm then return run end
    return function(...)
        if type(StaticPopup_Show)~="function" or type(StaticPopupDialogs)~="table" then return end
        local de=ns.Locale.lang()=="de"
        local args={...}
        StaticPopupDialogs.OMNIVIEW_CANVAS_BUTTON={text=p.confirm,button1=YES or (de and "Ja" or "Yes"),
            button2=CANCEL or (de and "Abbrechen" or "Cancel"),timeout=0,whileDead=true,hideOnEscape=true,OnAccept=function() run(unpack(args)) end}
        StaticPopup_Show("OMNIVIEW_CANVAS_BUTTON")
    end
end
function V.styledButton(view,x,y,w,h,o)
    local K=ns.WorkspaceControls
    local style,fallback=o.style,o.fallback
    local k=o.k or 1
    local function lookOf(hover,down)
        return K.look(style,fallback,{active=o.active,disabled=o.disabled,hover=hover,pressed=down and hover})
    end
    local look=lookOf(false,false)
    -- does any state bring a fill? then the fill is laid down once and only its colour changes
    local anyFill=look.fill~=nil
    for _,name in ipairs(K.LOOKS) do
        local own,base=style and style[name],fallback and fallback[name]
        if (own and own.fill) or (base and base.fill) then anyFill=true end
    end
    if o.active and not anyFill and not ((style and style.active) or (fallback and fallback.active)) then anyFill=true end
    local shapeName=look.shape or "round"
    -- R4-244: a round button with a symbol is a true circle in every size
    if shapeName=="circle" and (look.icon or o.icon) and (look.show or o.show or (o.label or "")=="" and "icon")=="icon" then
        local side=math.min(w,h)
        x,y,w,h=x+(w-side)/2,y+(h-side)/2,side,side
    end
    local radius=shapeName=="pill" and h/2 or (look.radius or 4)*k
    local bw=look.borderWidth and look.borderWidth*k or 1.5
    local fills,borders,marks={},{},{}
    local saved=view.capture
    view.sub=-2
    local disc=anyFill and shapeName=="circle"
    if disc and bw>0 then view.capture=borders; tex(view,x,y,w,h,1,1,1,1,true) end
    if anyFill and shapeName~="none" then
        view.capture=fills
        if disc then local rim=bw>0 and math.max(1,bw) or 0; tex(view,x+rim,y+rim,w-2*rim,h-2*rim,1,1,1,1,true)
        elseif shapeName=="rect" then tex(view,x,y,w,h,1,1,1)
        else roundFill(view,x,y,w,h,radius,1,1,1) end
    end
    if bw>0 and shapeName~="none" and not disc then
        view.capture=borders
        local pts=shapeName=="circle" and ellipse(x,y,w,h) or shapeName=="rect" and {{x,y},{x+w,y},{x+w,y+h},{x,y+h}} or roundOutline(x,y,w,h,radius)
        polyline(view,pts,true,math.max(1,bw),1,1,1)
    end
    view.sub=nil
    local label=o.label or ""
    local icon=look.icon or o.icon
    local show=look.show or o.show or (icon and (label~="" and "both" or "icon")) or "text"
    if not icon and not look.show then show="text" end
    local size=look.size and math.max(6,math.floor(look.size*k+0.5)) or o.size or 12
    local fs
    if show~="text" then
        local side=math.max(4,math.min(h*0.6,w*0.6,size*1.25))
        local ix=show=="icon" and x+(w-side)/2 or x+math.max(4*k,(h-side)/2)
        local function collect(name)
            if name and not marks[name] then
                marks[name]={}
                view.capture=marks[name]
                V.icon(view,name,ix,y+(h-side)/2,side,1,1,1)
            end
        end
        collect(icon)
        for _,state in ipairs(K.LOOKS) do
            collect(style and style[state] and style[state].icon)
            collect(fallback and fallback[state] and fallback[state].icon)
        end
        view.capture=saved
        if show=="both" then
            local tx=ix+side+4*k
            fs=text(view,tx,y,math.max(1,x+w-tx-4*k),h,label,size,1,1,1,o.align or "LEFT",true,look.font,look.outline)
        end
    else
        fs=text(view,x+4*k,y,math.max(1,w-8*k),h,label,size,1,1,1,o.align or "CENTER",true,look.font,look.outline)
    end
    view.capture=saved
    local bt=button(view,x,y,w,h,o.disabled and function() end or o.onClick)
    -- a symbol without text explains itself by its label
    if show=="icon" and label~="" and ns.Theme and ns.Theme.SetTip then ns.Theme.SetTip(bt,label) end
    local function paint(l)
        local tr,tg,tb=o.r or 1,o.g or 1,o.b or 1
        if l.text then tr,tg,tb=rgb(l.text) end
        local br,bgc,bb=tr,tg,tb
        if l.border then br,bgc,bb=rgb(l.border) end
        local fr,fg,fb,fa=tr,tg,tb,0
        if l.fill then fr,fg,fb=rgb(l.fill); fa=1
        elseif o.active and not ((style and style.active) or (fallback and fallback.active)) then fa=0.22 end
        if o.disabled and not ((style and style.disabled) or (fallback and fallback.disabled)) then
            tr,tg,tb=dim(tr,tg,tb); br,bgc,bb=dim(br,bgc,bb); fr,fg,fb=dim(fr,fg,fb)
        end
        for _,t in ipairs(fills) do t:SetVertexColor(fr,fg,fb,fa) end
        for _,l2 in ipairs(borders) do if l2.SetStartPoint then l2:SetColorTexture(br,bgc,bb,1) else l2:SetVertexColor(br,bgc,bb,1) end end
        local shown=l.icon or o.icon
        for name,all in pairs(marks) do
            for _,m in ipairs(all) do
                if name~=shown then m:Hide()
                else
                    if rawget(m,"ovSign") then m:SetVertexColor(1,1,1,1)      -- a drawn sign keeps its colours
                    elseif m.SetStartPoint then m:SetColorTexture(tr,tg,tb,1)
                    else m:SetVertexColor(tr,tg,tb,1) end
                    m:Show()
                end
            end
        end
        bt.iconName=show~="text" and shown or nil
        if fs then
            fs:SetTextColor(tr,tg,tb,1)
            if fs.SetShadowColor then fs:SetShadowColor(0,0,0,tr*0.3+tg*0.59+tb*0.11>0.42 and 1 or 0) end
        end
    end
    local hover=bt.IsMouseOver and bt:IsMouseOver() or false
    local down=false
    paint(lookOf(hover,false))
    local live=false
    for _,name in ipairs({"hover","pressed"}) do
        if (style and style[name]) or (fallback and fallback[name]) then live=true end
    end
    if live then
        bt.ovPaint=function(event)
            if event=="OnEnter" then hover=true elseif event=="OnLeave" then hover,down=false,false
            elseif event=="OnMouseDown" then down=true elseif event=="OnMouseUp" then down=false end
            paint(lookOf(hover,down))
        end
    end
    bt.look,bt.label,bt.active,bt.disabled=look,label,o.active or nil,o.disabled or nil
    return bt
end

-- R4-67 (owner 14.12.2026): text, corners and lines scale with the element, so shrinking the whole
-- element shrinks everything evenly (no "…" cut, no corner circles poking into the paper).
-- Column places {x,width}; columns that no longer fit at a readable width scroll sideways, the first one stays.
local function columnPlaces(cols,x,w,k,wheel)
    local fixed,free=0,0
    for _,c in ipairs(cols) do if c.width then fixed=fixed+c.width else free=free+1 end end
    local rest=math.max(0,1000-fixed)/math.max(1,free)
    local narrow=free>0 and rest/1000*w<28*k or fixed>1010
    local widths,total={},0
    for n,c in ipairs(cols) do
        widths[n]=narrow and math.max(64*k,math.min(w*0.6,(c.width or 0)/1000*w)) or (c.width or rest)/1000*w
        total=total+widths[n]
    end
    local out,sideMax={},0
    if #cols<3 or total<=w+1 then
        local at=x
        for n=1,#cols do out[n]={at,widths[n]}; at=at+widths[n] end
        return out,0
    end
    -- last start column from which the remaining ones all fit
    local room,last=w-widths[1],#cols
    local sum=widths[last]
    while last>2 and sum+widths[last-1]<=room do last=last-1; sum=sum+widths[last] end
    sideMax=last-2
    local start=math.max(0,math.min(sideMax,wheel.side or 0))
    out[1]={x,widths[1]}
    local at=x+widths[1]
    for n=2+start,#cols do
        if at+widths[n]>x+w+1 then break end
        out[n]={at,widths[n]}; at=at+widths[n]
    end
    return out,sideMax
end

local function scaleOf(W,H) return math.max(0.25,math.min(4,math.min(W,H)/300)) end
V.scaleOf=scaleOf
local function shape(view,p,W,H,x,y,w,h)
    local k=scaleOf(W,H)
    local ox,oy
    ox,oy,W,H=ns.WorkspaceCanvas.box(p,W,H)
    local sx,sy=W/1000,H/1000
    local width=math.max(1,(p.width or 2)*k)
    if p.shape=="line" or p.shape=="path" then
        if x then
            local bounds=ns.WorkspaceCanvas.pieceRect(p)
            sx,sy=w/bounds.w,h/bounds.h
            ox,oy=x-bounds.x*sx,y-bounds.y*sy
        end
        local r,g,b=rgb(p.stroke or p.fill)
        if p.shape=="line" then
            line(view,ox+p.x*sx,oy+p.y*sy,ox+p.x2*sx,oy+p.y2*sy,width,r,g,b)
        else
            -- a closed outline is an area of its own
            if p.fill and #p.points>2 then
                local fr,fg,fb=rgb(p.fill)
                local pts={}
                for i,pt in ipairs(p.points) do pts[i]={ox+pt[1]*sx,oy+pt[2]*sy} end
                area(view,pts,fr,fg,fb)
            end
            if p.stroke then
                local pts={}
                for i,pt in ipairs(p.points) do pts[i]={ox+pt[1]*sx,oy+pt[2]*sy} end
                polyline(view,pts,p.closed or p.fill~=nil,width,r,g,b)
            end
        end
        return
    end
    if not x then x,y,w,h=ox+p.x*sx,oy+p.y*sy,p.w*sx,p.h*sy end
    if p.even then local side=math.min(w,h); x,y,w,h=x+(w-side)/2,y+(h-side)/2,side,side end
    -- a filled circle with a rim: two discs, because short thick lines leave gaps at their joints
    if p.shape=="circle" and p.fill and p.stroke then
        local r,g,b=rgb(p.stroke)
        tex(view,x,y,w,h,r,g,b,1,true)
        r,g,b=rgb(p.fill)
        tex(view,x+width,y+width,w-2*width,h-2*width,r,g,b,1,true)
        return
    end
    if p.fill then
        local r,g,b=rgb(p.fill)
        if p.shape=="circle" then tex(view,x,y,w,h,r,g,b,1,true)
        elseif p.shape=="round" then roundFill(view,x,y,w,h,(p.radius or 8)*k,r,g,b)
        else tex(view,x,y,w,h,r,g,b) end
    end
    if p.stroke then
        local r,g,b=rgb(p.stroke)
        if p.shape=="circle" then polyline(view,ellipse(x,y,w,h),true,width,r,g,b)
        elseif p.shape=="round" then polyline(view,roundOutline(x,y,w,h,(p.radius or 8)*k),true,width,r,g,b)
        else polyline(view,{{x,y},{x+w,y},{x+w,y+h},{x,y+h}},true,width,r,g,b) end
    end
end

-- R4-148 i: a 3D figure placed on the surface. Its frame lives as long as the card; the choice of player,
-- mode and hidden controls belong to the placed element, as with a figure component.
function V.figure(self,index,p,x,y,w,h,ctx)
    self.figures=self.figures or {}
    local f=self.figures[index]
    if not f then
        local frame=CreateFrame("Frame",nil,self.parent)
        local card=self.card
        f={frame=frame}
        f.view=ns.WorkspaceModelView.create(frame,function(key,...) return ns.Locale.get(key,...) end,function()
            local S=ns.UI and ns.UI.Standalone
            if S and S.OpenItemMenu then S.OpenItemMenu(card) end
        end,card)
        self.figures[index]=f
        local S=ns.UI and ns.UI.Standalone
        if S and S.AdoptFigure then S.AdoptFigure(card,f.view) end
    end
    f.frame:ClearAllPoints()
    f.frame:SetPoint("TOPLEFT",self.parent,"TOPLEFT",x,-y)
    f.frame:SetSize(math.max(1,w),math.max(1,h))
    f.frame:SetFrameLevel((self.slots[index] and self.slots[index].layer:GetFrameLevel() or self.layer:GetFrameLevel() or 1)+1)
    f.frame:Show()
    for b in pairs(f.away or {}) do b:Show() end
    f.away=nil
    if f.view.locked~=(ctx.locked==true) then f.view:lock(ctx.locked==true) end
    f.view:show(p.model,ctx.item)
end

-- R4-253: a map as a piece. Zoom, chosen view and place on the time line belong to the placed element
-- (item.canvasState[index]), so the map piece behaves like a map element of its own.
V.MAP_LEVELS=26
function V.mapPiece(card,index)
    local def,item=rawget(card,"def"),rawget(card,"item")
    local p=def and def.canvas and def.canvas.items[index]
    if not p or p.type~="map" or type(item)~="table" then return nil end
    if type(item.canvasState)~="table" then item.canvasState={} end
    if type(item.canvasState[index])~="table" then item.canvasState[index]={} end
    return {owner=card,piece=index,item=item.canvasState[index],
        def={view="map",mapLayers=p.mapLayers,mapViews=p.mapViews,mapPlay=p.mapPlay,mapArea=p.mapArea}}
end
function V.map(self,index,p,x,y,w,h,ctx)
    self.maps=self.maps or {}
    local S=ns.UI and ns.UI.Standalone
    local m=self.maps[index]
    local owner=self.card
    if not m then
        local frame=CreateFrame("Frame",nil,self.parent)
        m={frame=frame}
        m.root=ns.WorkspaceMapView.create(frame,ns.Locale.get,function() if S.OpenItemMenu then S.OpenItemMenu(owner) end end,nil,
            function(unit,v) return S.FormatValue(unit,v) end)
        m.root.redraw=function(draw) ns.WorkspaceTurn.redraw(owner,draw) end
        self.maps[index]=m
    end
    local layer=self.slots[index] and self.slots[index].layer
    m.frame:ClearAllPoints()
    m.frame:SetPoint("TOPLEFT",self.parent,"TOPLEFT",x,-y)
    m.frame:SetSize(math.max(1,w),math.max(1,h))
    m.frame:SetFrameLevel((layer and layer:GetFrameLevel() or self.layer:GetFrameLevel() or 1)+1)
    m.frame:Show()
    local card=V.mapPiece(owner,index) or {owner=owner,piece=index,item={},def=p}
    if m.deck and m.deck.card.item~=card.item then m.shown=nil end
    if not m.deck then m.deck=ns.WorkspaceMapDeck.create(m.frame,m.root,card) end
    m.deck.card=card
    local MV,D=ns.WorkspaceMapViews,ns.WorkspaceMapDeck
    local item=card.item
    local res=ctx.results[index]
    if not res then
        -- a surface with a running clock is drawn every second; the map behind it needs that only now and then
        local layers=MV.layers(card.def,item)
        local off=ns.WorkspaceMapLayers.offNow(layers,item.mapOff,{defs=ctx.defs,range=ctx.range,scope=ctx.scope,
            workspace=ns.WorkspaceControls.owner(ctx.ws),def=ctx.def})
        local now=type(GetTime)=="function" and GetTime() or 0
        local sign=ns.WorkspaceQuery.serialize({layers,ctx.range or 0,ctx.scope and ctx.scope.actor or 0,off or 0,D.wants(item)})
        if not m.result or m.sign~=sign or now-(m.at or 0)>=5 or now<(m.at or 0) then
            local maps,c=ns.WorkspaceMapLayers.evaluate(layers,ctx.range,ctx.scope,off,D.wants(item))
            m.result,m.sign,m.at={maps=maps,status=c.status},sign,now
        end
        res=m.result
        ctx.results[index]=res
    end
    m.root.look={heat=nil,form=p.heatForm,tone=p.mapTone,area=p.mapArea}
    local shown=table.concat({math.floor(w+0.5),math.floor(h+0.5),tostring(p.heatForm),tostring(p.mapTone),tostring(p.mapArea),tostring(card.def.mapViews),tostring(item.mapView and item.mapView.map),
        tostring(item.mapShow and item.mapShow.folded),tostring(item.mapShow and item.mapShow.follow),tostring(item.mapShow and item.mapShow.speed),tostring(item.mapShow and item.mapShow.form),ns.Locale.lang()},":")
    if m.shown==shown and m.drawn==res then return end
    m.shown,m.drawn=shown,res
    local mw,mh=D.fit(m.deck,card.def,item,w,h)
    m.root:update(res.maps,item,mw,mh)
    D.after(m.deck)
end

-- R4-230: fold the element's own surface: toggle, open or close; true when it changed
function V.foldTo(ctx,mode)
    local Cv=ns.WorkspaceCanvas
    local folded=Cv.collapsed(ctx.item)
    local want=mode=="close" or (mode=="toggle" and not folded)
    if want==folded then return false end
    Cv.setCollapsed(ctx.item,want)
    return true
end
-- R4-230a: a time slider is dragged while the left button is down, or plays by itself; both only while it is visible.
function V.timeStep(self,dt)
    local K,ctx=ns.WorkspaceControls,self.context
    local drag,moved=self.scrub,false
    if drag then
        if type(IsMouseButtonDown)~="function" or not IsMouseButtonDown("LeftButton") then self.scrub=nil end
        local cx=type(GetCursorPosition)=="function" and GetCursorPosition()
        local left=self.layer:GetLeft()
        if cx and left then
            local at=cx/(self.layer:GetEffectiveScale() or 1)-left-drag.x
            local v=math.floor(math.max(0,math.min(1,at/drag.w))*1000+0.5)
            if v~=K.get(ctx.ws,drag.p.var,ctx.def) then moved=K.set(ctx.ws,drag.p,v)~=nil end
        end
    else
        for name,p in pairs(self.playing or {}) do
            local v=(K.get(ctx.ws,name,ctx.def) or 1000)+1000*dt/(p.speed or 30)
            if v>=1000 then v=1000; self.playing[name]=nil end
            moved=K.set(ctx.ws,p,v)~=nil or moved
        end
    end
    if not self.scrub and not next(self.playing or {}) then self.timeFrame:Hide() end
    if moved then if ctx.changed then ctx.changed() elseif ctx.redraw then ctx.redraw() end end
end
V.TIME_STEP=0.25
V.MAX_PICK=24 -- entries of a drop-down list before it is split into parts
local function timeTicker(self)
    if not self.timeFrame then
        local f,acc=CreateFrame("Frame",nil,self.layer),0
        f:SetScript("OnUpdate",function(_,dt)
            acc=acc+(dt or 0)
            if acc<V.TIME_STEP then return end
            local step=math.min(acc,1)
            acc=0
            V.timeStep(self,step)
        end)
        self.timeFrame=f
    end
    self.timeFrame:Show()
end
-- R4-35: a control: tick box, stepping button, number with minus and plus, text field, "now" button
-- R4-227: every button follows the piece's "style" over the surface's "buttons"; "display" lays a control out
-- differently (switch as a button, cycle as tabs, stopwatch with symbols); "fold" folds the surface.
function V.control(self,v,p,index,x,y,w,h,size,k,r,g,b)
    local ctx,K=self.context,ns.WorkspaceControls
    local S=ns.UI and ns.UI.Standalone
    local value=K.get(ctx.ws,p.var,ctx.def)
    local function redraw() if ctx.changed then ctx.changed() elseif ctx.redraw then ctx.redraw() end end
    local function press(back) return function()
        if not K.press(ctx.ws,p,ctx.def,back) then return end
        redraw()
        local idle=p.control=="now" and S and S.SetFooter and K.idle(rawget(self.card,"def") or ctx.def,ctx.ws)
        if idle and idle.var==p.var then S.SetFooter(ns.Locale.get("CTRL_IDLE",p.label or p.var)) end
    end end
    local fallback=self.canvas and self.canvas.buttons
    local function box(bx,by,bw,bh,label,onClick,align,more)
        local o={style=p.style,fallback=fallback,label=label,onClick=onClick,align=align,size=size,k=k,r=r,g=g,b=b}
        for key,val in pairs(more or {}) do o[key]=val end
        return V.styledButton(v,bx,by,bw,bh,o)
    end
    local de=ns.Locale.lang()=="de"
    local label=p.label or ""
    local bt,minus,plus,tabs
    if p.control=="switch" and p.display=="button" then
        bt=box(x,y,w,h,label,press(),p.align,{active=value==true})
    elseif p.control=="switch" then
        local side=math.max(6,math.min(h-2,size+4))
        local by=y+(h-side)/2
        polyline(v,{{x,by},{x+side,by},{x+side,by+side},{x,by+side}},true,1.5,r,g,b)
        if value then
            local t=tex(v,x+1,by+1,side-2,side-2)
            t:SetTexture(V.SYMBOL_TEXTURES.check); t:SetVertexColor(1,1,1,1)
        end
        text(v,x+side+6*k,y,w-side-6*k,h,label,size,r,g,b,"LEFT",true)
        bt=button(v,x,y,w,h,press())
    elseif p.control=="cycle" and p.display=="tabs" then
        -- all options side by side; the chosen one is marked
        local n=#p.options
        local gap=math.min(4*k,w/(n*8))
        local tw=(w-gap*(n-1))/n
        tabs={}
        for i,o in ipairs(p.options) do
            local chosen=o.value==value
            tabs[i]=box(x+(i-1)*(tw+gap),y,tw,h,o.label,function()
                if K.set(ctx.ws,p,o.value)~=nil or o.value==nil then redraw() end
            end,"CENTER",{active=chosen,icon=o.icon})
        end
        bt=tabs[1]
    elseif p.control=="cycle" then
        local name=K.optionLabel(p,value)
        local icon
        for _,o in ipairs(p.options) do if o.value==value then icon=o.icon end end
        bt=box(x,y,w,h,label~="" and label..": "..name or name,press(),p.align,{icon=icon})
    elseif p.control=="now" then
        local at=value and (date or os.date)(de and "%d.%m. %H:%M" or "%m/%d %H:%M",value)
        bt=box(x,y,w,h,at and label.." · "..at or label,V.asked(p,press()),p.align)
    elseif p.control=="fold" then
        local folded=ns.WorkspaceCanvas.collapsed(ctx.item)
        local tip=label~="" and label or (de and (folded and "Aufklappen" or "Einklappen") or (folded and "Open" or "Fold up"))
        local more={active=not folded}
        more.icon,more.show="menu","icon"
        bt=box(x,y,w,h,tip,function()
            ns.WorkspaceCanvas.setCollapsed(ctx.item,not ns.WorkspaceCanvas.collapsed(ctx.item))
            redraw()
        end,p.align,more)
        if label=="" and not (p.style and p.style.icon) then bt.label=tip end
    elseif p.control=="button" then
        -- R4-230: its own actions; "active" marks it, "enabled" false greys it out; "confirm" asks first
        local cx={defs=ctx.defs,range=ctx.range,scope=ctx.scope,workspace=K.owner(ctx.ws),def=ctx.def}
        local Cn=ns.WorkspaceConditions
        local active=p.active~=nil and Cn.eval(p.active,cx) or false
        local disabled=p.enabled~=nil and not Cn.eval(p.enabled,cx) or false
        local function run()
            local changed=K.act(ctx.ws,p,ctx.def,function(mode) return V.foldTo(ctx,mode) end,{range=ctx.range,scope=ctx.scope})
            if changed then redraw() end
        end
        bt=box(x,y,w,h,label,function()
            if disabled then return end
            V.asked(p,run)()
        end,p.align,{active=active,disabled=disabled})
    elseif p.control=="select" and p.display=="slot" then
        -- R4-241: drag an item or an ability in; Shift-click takes it out again
        local side=math.min(w,h)
        local wide=w>=side*1.8
        local sx,sy=wide and x or x+(w-side)/2,y+(h-side)/2
        local spell=p.unit=="spell"
        local hint=label~="" and label or spell and (de and "Fähigkeit hierher ziehen" or "Drag an ability here") or (de and "Gegenstand hierher ziehen" or "Drag an item here")
        local function drop()
            if not K.drop(ctx.ws,p,ctx.def,function(mode) return V.foldTo(ctx,mode) end,{range=ctx.range,scope=ctx.scope}) then return false end
            redraw()
            return true
        end
        bt=box(sx,sy,side,side,"",function()
            if drop() or value==nil then return end
            if type(IsShiftKeyDown)=="function" and IsShiftKeyDown() then K.set(ctx.ws,p,nil); redraw() end
        end,nil,value==nil and {icon="plus",show="icon"} or nil)
        bt.ovDrop=true
        bt:SetScript("OnReceiveDrag",drop)
        local name=value~=nil and (ctx.format and ctx.format(p.unit,value) or tostring(value)) or nil
        if value~=nil then
            local rim=math.max(2,side*0.07)
            local circle=(p.style and p.style.shape or fallback and fallback.shape)=="circle"
            -- a thing without a picture stands there by its name
            if not V.pictureOf(self,v,{[p.unit]=value,round=circle,quiet=true},sx+rim,sy+rim,side-2*rim,side-2*rim) and not wide then
                text(v,sx+rim,sy,side-2*rim,side,name,math.max(6,math.min(size,side*0.2)),r,g,b,"CENTER",true)
            end
        end
        if ns.Theme and ns.Theme.SetTip then
            ns.Theme.SetTip(bt,function(_,tip)
                if value==nil then return hint end
                local out=de and "Umschalt-Klick leert das Feld." or "Shift-click empties the field."
                local link=not spell and ns.WorkspaceProvider.itemLink(value) or (spell and "spell:" or "item:")..value
                if tip and tip.SetHyperlink and pcall(tip.SetHyperlink,tip,link) then
                    if tip.AddLine then tip:AddLine(out,0.6,0.6,0.6) end
                    return true
                end
                return name.."\n"..out
            end)
        end
        if wide then text(v,x+side+8*k,y,math.max(1,w-side-8*k),h,name or hint,size,r,g,b,p.align or "LEFT",true) end
    elseif p.control=="select" then
        -- R4-230 Block 37: what a table row click chose, with × to clear it
        local shown
        if value==nil then shown=p.empty=="none" and (de and "keine Auswahl" or "nothing chosen") or (de and "alle" or "all")
        elseif p.unit and ctx.format then shown=ctx.format(p.unit,value)
        else shown=K.pickName(ctx.def,p,value,de and "de" or "en") end
        local side=value~=nil and math.min(h,w*0.25) or 0
        -- R4-270: with a query of its own the button opens its list
        local function open()
            if not (p.query and S and S.BoardPopup) then return end
            local entries={{(value==nil and "» " or "   ")..(p.empty=="none" and (de and "keine Auswahl" or "nothing chosen") or (de and "alle" or "all")),
                function() K.set(ctx.ws,p,nil); redraw() end}}
            local list={}
            for _,row in ipairs(K.pickRows(ctx.ws,p,ctx.def,{scope=ctx.scope})) do
                local key=row.key
                local name=p.unit and ctx.format and ctx.format(p.unit,key) or K.pickName(ctx.def,p,key,de and "de" or "en")
                list[#list+1]={(key==value and "» " or "   ")..name,function() K.set(ctx.ws,p,key); redraw() end,name=name}
            end
            -- a long list goes by the alphabet, in parts that fit the screen
            local n=V.MAX_PICK
            if #list<=n then for _,e in ipairs(list) do entries[#entries+1]=e end
            else
                local word=ns.WorkspaceCanvas.sortWord
                table.sort(list,function(a,b) return tostring(word(nil,a.name,a.name))<tostring(word(nil,b.name,b.name)) end)
                n=math.max(n,math.ceil(#list/n))
                for i=1,#list,n do
                    local part={}
                    for j=i,math.min(#list,i+n-1) do part[#part+1]=list[j] end
                    entries[#entries+1]={part[1].name.." … "..part[#part].name,sub=part}
                end
            end
            S.BoardPopup(bt,entries,true)
        end
        bt=box(x,y,w-side-(side>0 and 4*k or 0),h,label~="" and label..": "..shown or shown,open,p.align or "LEFT",{active=value~=nil,icon=p.query and "down" or nil})
        if value~=nil then
            plus=box(x+w-side,y,side,h,de and "Auswahl löschen" or "Clear selection",function()
                K.set(ctx.ws,p,nil); redraw()
            end,nil,{icon="cross",show="icon"})
        end
    elseif p.control=="time" then
        -- R4-230a: [play] the moment, below it the whole period as a bar with its handle
        local at=type(value)=="number" and value or p.value or 1000
        local run=K.timeRun(p,at)
        self.playing=self.playing or {}
        local playing=self.playing[p.var]~=nil
        local side=math.min(h,w*0.2)
        bt=box(x,y+(h-side)/2,side,side,playing and "Pause" or (de and "Abspielen" or "Play"),function()
            if self.playing[p.var] then self.playing[p.var]=nil
            else
                self.playing[p.var]=p
                if (K.get(ctx.ws,p.var,ctx.def) or 1000)>=1000 then K.set(ctx.ws,p,0) end
                timeTicker(self)
            end
            redraw()
        end,nil,{icon=playing and "pause" or "play",active=playing,show="icon"})
        local tx,tw=x+side+8*k,math.max(1,w-side-8*k)
        local th=math.min(h*0.6,size*1.5)
        local stamp=(date or os.date)(de and "%d.%m. %H:%M" or "%m/%d %H:%M",run.at)
        text(v,tx,y,tw,th,label~="" and label.." · "..stamp or stamp,size,r,g,b,p.align or "LEFT",true)
        local bar=math.max(2,math.min(6*k,(h-th)*0.35))
        local knob=math.max(bar,math.min((h-th)*0.9,bar*2.6))
        local mid,far=y+th+(h-th)/2,(tw-knob)*at/1000
        local look=K.look(p.style,fallback,{})
        local fr,fg,fb=rgb(look.fill or "#338ced")
        tex(v,tx,mid-bar/2,tw,bar,r,g,b,0.25)
        tex(v,tx,mid-bar/2,far+knob/2,bar,fr,fg,fb)
        tex(v,tx+far,mid-knob/2,knob,knob,r,g,b,1,true)
        plus=button(v,tx,y+th,tw,h-th,function()
            self.playing[p.var]=nil
            self.scrub={p=p,x=tx+knob/2,w=math.max(1,tw-knob)}
            timeTicker(self)
            V.timeStep(self,0)
        end)
    elseif p.control=="stopwatch" then
        -- R4-148 i: running time, then Start or Pause/Resume, then Stop, all on the surface
        local I=ns.WorkspaceIntervals
        local run=K.watchRun(p)
        if run and I and I.due(run) then run=nil end
        local secs=run and I and I.measure(run) or 0
        -- R4-279: a countdown shows what is left
        if p.countdown then
            local whole=run and run.limit or p.countdown
            if run and run.again then secs=secs%whole end
            secs=math.max(0,whole-secs)
            local warn=ns.WorkspaceCanvas.colorOf(p.colors,secs)
            if warn then r,g,b=rgb(warn) end
        end
        local clock=string.format("%d:%02d:%02d",math.floor(secs/3600),math.floor(secs/60)%60,math.floor(secs)%60)
        if run and run.state=="paused" then clock=clock..(de and " (Pause)" or " (paused)") end
        local function act(which) return function()
            if not K.watch(p,which) then return end
            -- R4-230 Block 39: what happens right after Stop
            if which=="stop" and p.onStop then K.act(ctx.ws,{actions=p.onStop},ctx.def,function(mode) return V.foldTo(ctx,mode) end,{range=ctx.range,scope=ctx.scope}) end
            redraw()
        end end
        local first,which
        if not run then first,which=de and "Start" or "Start","start"
        elseif run.state=="running" then first,which=de and "Pause" or "Pause","pause"
        else first,which=de and "Weiter" or "Resume","resume" end
        local running=run and run.state=="running" or false
        if p.display=="icons" then
            -- R4-227: [play/pause] clock [stop], the bar of a farm tracker
            local side=math.min(h,w*0.22)
            bt=box(x,y+(h-side)/2,side,side,first,act(which),nil,{icon=running and "pause" or "play",active=running,show="icon"})
            plus=box(x+w-side,y+(h-side)/2,side,side,de and "Stopp" or "Stop",act("stop"),nil,{icon="stop",disabled=not run,show="icon"})
            local tx=x+side+6*k
            local look=K.look(p.style,fallback,{})
            local tr,tg,tb=r,g,b
            if look.text and not (p.countdown and ns.WorkspaceCanvas.colorOf(p.colors,secs)) then tr,tg,tb=rgb(look.text) end
            text(v,tx,y,math.max(1,x+w-side-6*k-tx),h,label~="" and label.." "..clock or clock,size,tr,tg,tb,p.align or "LEFT",true,look.font,look.outline)
        else
            local tw=w*0.45
            text(v,x,y,tw-4*k,h,label~="" and label.." "..clock or clock,size,r,g,b,"LEFT",true)
            local bw=(w-tw-4*k)/2
            bt=box(x+tw,y,bw,h,first,act(which),nil,{active=running})
            plus=box(x+tw+bw+4*k,y,bw,h,de and "Stopp" or "Stop",act("stop"),nil,{disabled=not run})
        end
        if running then self.ticking=true end
    else
        local fw=label~="" and w*0.55 or w
        if label~="" then text(v,x,y,w-fw-4*k,h,label,size,r,g,b,"LEFT",true) end
        local fx,side=x+w-fw,0
        if p.control=="number" then
            side=math.min(h,fw/3)
            minus=box(fx,y,side,h,"-",press(true))
            plus=box(fx+fw-side,y,side,h,"+",press())
        end
        local function edit()
            if not (S and S.EditInline) then return end
            S.EditInline(bt,value~=nil and tostring(value) or "",100,function(new) if K.type(ctx.ws,p,new) then redraw() end end,nil,p.control=="text")
        end
        bt=box(fx+side,y,fw-2*side,h,value~=nil and value~="" and tostring(value) or "…",edit,side==0 and "LEFT" or nil)
    end
    self.drawn[#self.drawn+1]={index=index,control=p,button=bt,minus=minus,plus=plus,tabs=tabs}
end

-- one draw of the whole surface. ctx: {item, range, scope, defs, format(unit,v), label(field,key), redraw(),
-- pieces?, bgAlpha?}. R4-54: ctx.pieces[index] places a building block in pixels of this layer (the
-- player's own arrangement). Background shapes follow the canvas and share its opacity.
-- A normal refresh supplies a new context. Geometry previews reuse only this card's
-- current results, including empty tables, until the next refresh.
-- R4-219: locked values of a running fight, in font strings of their own that are never measured
local function liveText(v,size,r,g,b)
    return function(x,y,w,h,align)
        local fs=pool(v,"live",function()
            local f=v.layer:CreateFontString(nil,"OVERLAY","GameFontHighlight")
            f:SetWordWrap(false)
            return f
        end)
        fs:ClearAllPoints()
        fs:SetPoint("TOPLEFT",v.layer,"TOPLEFT",x,-y)
        fs:SetSize(math.max(1,w),math.max(1,h))
        if fs.SetFont and ns.WorkspaceChrome and ns.WorkspaceChrome.FONT_TEXT then ns.WorkspaceChrome.setFont(fs,v.font,size,v.outline and "OUTLINE" or "") end
        fs:SetJustifyH(align); fs:SetJustifyV("MIDDLE")
        fs:SetTextColor(r,g,b,1)
        fs:Show()
        return fs
    end
end
-- R4-238: a bar that may show a locked value; only the client reads it
local function liveBar(v)
    return function(x,y,w,h)
        local bar=pool(v,"liveBar",function()
            local f=CreateFrame("StatusBar",nil,v.layer)
            f:SetStatusBarTexture(FLAT)
            f:SetMinMaxValues(0,100)
            return f
        end)
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT",v.layer,"TOPLEFT",x,-y)
        bar:SetSize(math.max(1,w),math.max(1,h))
        bar:SetFrameLevel(math.max(0,(v.layer:GetFrameLevel() or 1)-1))
        bar:SetStatusBarColor(0.85,0.3,0.25,0.45)
        bar:Show()
        return bar
    end
end
-- The client is asked again a few times a second, only while the element is visible.
local function liveTicker(self)
    if not self.lives[1] then if self.liveFrame then self.liveFrame:Hide() end return end
    if not self.liveFrame then
        local f,acc=CreateFrame("Frame",nil,self.layer),0
        f:SetScript("OnUpdate",function(_,dt)
            acc=acc+(dt or 0)
            if acc<ns.WorkspaceLive.INTERVAL then return end
            acc=0
            for _,fill in ipairs(self.lives) do fill() end
        end)
        self.liveFrame=f
    end
    self.liveFrame:Show()
end
function V:draw(canvas,ctx,W,H,parts)
    self.canvas,self.context=canvas,ctx
    ctx.results={}
    self.ticking=false
    self.lastLayout={parts,W,H}
    self:layout(parts,W,H)
    -- a running stopwatch counts up without a workspace refresh
    if self.ticking and not self.ticker then
        local acc=0
        self.ticker=true
        self.layer:SetScript("OnUpdate",function(_,dt)
            acc=acc+(dt or 0)
            if acc<1 then return end
            acc=0
            if not self.ticking then return end
            self.ticking=false
            local last=self.lastLayout
            ns.WorkspaceTurn.redraw(self.card,function() self:layout(last[1],last[2],last[3]) end)
        end)
    end
end

function V:layout(parts,W,H)
    local canvas,ctx=self.canvas,self.context
    local area=parts and parts.chart
    local ox,oy=area and area.x or 0,area and area.y or 0
    resetPools(self)
    for _,slot in pairs(self.slots) do
        resetPools(slot)
        slot.placed=false
        if slot.wheel then slot.wheel:Hide() end
    end
    self.drawn={}
    self.lives={}
    -- where the rows of a list or table lie now: {first,rowH,top,cx} for editing the one under the cursor
    self.windows={}
    if self.wheelItem~=ctx.item then self.wheelItem,self.wheels=ctx.item,{} end
    local function again() ns.WorkspaceTurn.redraw(self.card,function() self:layout(parts,W,H) end) end
    -- a tick belongs to the element: its copy on the screen shows it at once as well
    local function everywhere() if ctx.changed then ctx.changed() elseif ctx.redraw then ctx.redraw() end end
    self.pieceText={}
    self.pieceBackground={}
    for _,f in pairs(self.figures or {}) do
        f.frame:Hide()
        -- name and arrows hang on the card: they leave with the figure
        f.away=f.away or {}
        for b in pairs(rawget(f.view,"seats") or {}) do if b:IsShown() then f.away[b]=true; b:Hide() end end
    end
    for index,m in pairs(self.maps or {}) do
        local p=type(canvas)=="table" and canvas.items and canvas.items[index]
        if not (p and p.type=="map") then m.frame:Hide(); m.shown=nil end
    end
    if self.fold then self.fold:Hide() end
    self.band=nil
    if type(canvas)~="table" then finishSlots(self.slots); return end
    -- R4-148 i: folded up, only the small arrow stays
    -- R4-227: with "keep" the band at the top stays, with its pieces; a fold button of its own replaces the arrow
    if canvas.collapse then
        local folded=ns.WorkspaceCanvas.collapsed(ctx.item)
        self.band=folded and ns.WorkspaceCanvas.band(canvas) or nil
    end
    if canvas.collapse and not ns.WorkspaceCanvas.ownFold(canvas) then
        local folded=ns.WorkspaceCanvas.collapsed(ctx.item)
        if not self.fold then
            local f=CreateFrame("Button",nil,self.parent)
            f:SetSize(18,18)
            f.icon=f:CreateTexture(nil,"OVERLAY")
            f.icon:SetAllPoints()
            f.icon:SetTexture("Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up")
            if f.RegisterForClicks then f:RegisterForClicks("LeftButtonUp") end
            self.fold=f
        end
        local f=self.fold
        f:ClearAllPoints()
        f:SetPoint("TOPRIGHT",self.parent,"TOPRIGHT",0,0)
        f:SetFrameLevel((self.layer:GetFrameLevel() or 1)+40)
        -- open: arrow points up (fold), folded: down (open)
        if f.icon.SetRotation then f.icon:SetRotation(folded and -math.pi/2 or math.pi/2) end
        f:SetScript("OnClick",function()
            ns.WorkspaceCanvas.setCollapsed(ctx.item,not ns.WorkspaceCanvas.collapsed(ctx.item))
            if ctx.changed then ctx.changed() elseif ctx.redraw then ctx.redraw() end
        end)
        if ns.Theme and ns.Theme.SetTip then
            ns.Theme.SetTip(f,ns.Locale.lang()=="de" and (folded and "Aufklappen" or "Einklappen") or (folded and "Open" or "Fold up"))
        end
        f:Show()
    end
    if canvas.collapse and ns.WorkspaceCanvas.collapsed(ctx.item) and not self.band then finishSlots(self.slots); return end
    local Cv,Q=ns.WorkspaceCanvas,ns.WorkspaceQuery
    W,H=math.max(1,W or 1),math.max(1,H or 1)
    local sx,sy=W/1000,H/1000
    -- R4-230 Block 38: folded to a window, the surface moves so the window starts at the element's corner
    local dx,dy=0,0
    if self.band then
        local b=self.band
        dx=-b.x*sx+(b.edge=="right" and W-b.w*sx or 0)
        dy=-b.y*sy
    end
    local function anchor(layer)
        layer:ClearAllPoints()
        if dx==0 and dy==0 then layer:SetAllPoints(self.parent)
        else layer:SetPoint("TOPLEFT",self.parent,"TOPLEFT",dx,-dy); layer:SetSize(W,H) end
    end
    anchor(self.layer)
    local k=scaleOf(W,H)
    self.shade=math.max(0.2,math.min(1,(tonumber(parts and parts.bgAlpha) or 100)/100))
    local P=ns.WorkspaceParts
    local ranks=parts and (parts.ranks or P.ranks(parts,P.ids("canvas",parts))) or {chart=0}
    self.layer:SetFrameLevel(P.level(self.card,ranks,"chart"))
    local bg=canvas.background
    local band=self.band
    local hideBackground=(parts and parts.bgHidden and not (band and parts.foldedBg)) or (area and area.hide)
    -- folded to a band or window: the paper lies only behind it
    local BX,BY,BW,BH=0,0,W,H
    if band then BX,BY,BW,BH=band.x*sx,band.y*sy,math.max(1,band.w*sx),math.max(1,band.h*sy) end
    self.paper,self.sub=true,-8
    if bg and bg.shape~="none" and not hideBackground then
        -- R4-278: a rule (or a switch behind it) may paint the paper anew
        local paper=ctx.paper or {}
        local r,g,b=rgb(paper.background or bg.color,"card")
        if bg.shape=="round" then roundFill(self,BX,BY,BW,BH,(bg.radius or 16)*k,r,g,b) else tex(self,BX,BY,BW,BH,r,g,b) end
        if bg.border and (bg.borderWidth or 1)>0 then
            local br,bgc,bb=rgb(paper.border or bg.border)
            local pts=bg.shape=="round" and roundOutline(BX,BY,BW,BH,(bg.radius or 16)*k) or {{BX,BY},{BX+BW,BY},{BX+BW,BY+BH},{BX,BY+BH}}
            polyline(self,pts,true,math.max(1,(bg.borderWidth or 1)*k),br,bgc,bb)
        end
    end
    local item=ctx.item
    -- background first, then the building blocks on top (opaque)
    local function seen(p)
        return not p.visible or ns.WorkspaceConditions.eval(p.visible,{defs=ctx.defs,range=ctx.range,scope=ctx.scope,
            workspace=ns.WorkspaceControls.owner(ctx.ws),def=ctx.def})
    end
    if not hideBackground then
        for _,p in ipairs(canvas.items or {}) do
            -- R4-259: a line or a field that belongs to one tab leaves with it
            if p.type=="shape" and not P.editablePiece(p) and (not band or Cv.inBand(p,band)) and seen(p) then
                self.sub=math.min(7,self.sub+1)
                shape(self,p,W,H)
            end
        end
    end
    self.sub=nil
    self.shade=1
    for index,p in ipairs(canvas.items or {}) do
        local v=self.slots[index]
        local own=parts and parts.pieces and parts.pieces[index]
        local wheel=self.wheels[index] or {}
        self.wheels[index]=wheel
        local separate=(p.type~="shape" or P.editablePiece(p)) and not (hideBackground and p.role=="decoration")
        -- R4-35: shown only while its condition holds (collapsible sections, modes)
        if separate and not seen(p) then separate=false end
        if band and not Cv.inBand(p,band) then separate=false end
        if separate and not (own and own.hide) then
            if not v then
                v={card=self.card,pools={},layer=CreateFrame("Frame",nil,self.parent)}
                self.slots[index]=v
            end
            anchor(v.layer)
            local container=rawget(self.card,"activeContentClip") or self.parent
            if v.layer:GetParent()~=container then v.layer:SetParent(container) end
            -- a map needs several levels of its own; what lies in front of it stays in front
            local lift,rank=0,ranks["p"..index] or index
            for n,other in ipairs(canvas.items) do if other.type=="map" and n~=index and (ranks["p"..n] or n)<rank then lift=lift+V.MAP_LEVELS end end
            v.layer:SetFrameLevel(P.level(self.card,ranks,"p"..index)+(ranks["p"..index] and 0 or 2*index)+lift)
            v.layer:Show()
            v.high,v.font,v.outline=H,p.font,p.outline
            v.placed=true
        end
        local fx,fy,fw,fh=Cv.box(p,W,H)
        local sx,sy=fw/1000,fh/1000
        local x,y,w,h=fx+(p.x or 0)*sx,fy+(p.y or 0)*sy,(p.w or 0)*sx,(p.h or 0)*sy
        if band and p.folded then x,y,w,h=p.folded.x*W/1000,p.folded.y*H/1000,p.folded.w*W/1000,p.folded.h*H/1000 end
        if own then x,y,w,h=own.x-ox,own.y-oy,math.max(1,own.w),math.max(1,own.h) end
        local r,g,b=rgb(own and own.color or p.color,"text")
        local background
        if separate and not hideBackground and own and not own.hide and own.bg and not own.bgHidden and p.type~="shape" then
            local br,bgc,bb=rgb(own.bg)
            background=tex(v,x,y,w,h,br,bgc,bb)
            self.pieceBackground[index]={texture=background,layer=v.layer}
        end
        local palign=own and own.align or p.align
        -- R4-67: a block drawn larger than designed (own rectangle) gets larger text too
        local grow=1
        if own and (p.h or 0)>0 and (p.w or 0)>0 then 
            -- QA-078: a moved text keeps the narrow box around its letters; only the height sets its size
            local tall,wide=h/(p.h*sy),w/(p.w*sx)
            local lettering=p.type=="text" or p.type=="value"
            grow=math.max(0.25,math.min(4,lettering and tall or math.min(tall,wide)))
        end
        local base=own and own.fontSize or p.size
        local function fsz(default) return math.max(6,math.min(96,math.floor((base or default)*k*grow+0.5))) end
        if p.type=="map" and (not separate or own and own.hide) and self.maps and self.maps[index] then self.maps[index].frame:Hide(); self.maps[index].shown=nil end
        if not separate or (own and own.hide) then
            -- Background artwork is painted above. Hidden pools remain inactive.
        elseif p.type=="shape" then
            if own then shape(v,p,W,H,x,y,w,h) else shape(v,p,W,H) end
        elseif p.type=="icon" then
            V.pictureOf(self,v,p,x,y,w,h,own and own.color or p.color)
        elseif p.type=="text" then
            self.pieceText[index]=text(v,x,y,w,h,p.text,fsz(12),r,g,b,palign,true)
            tipArea(v,x,y,w,h,p.tip)
            -- a fixed display lets the mouse through, unless this text was released for it
            if ctx.editText and (p.editable or not ctx.locked) then textArea(v,x,y,w,h,ctx,index,nil,p.editable) end
        elseif p.type=="live" then
            local size=fsz(ns.WorkspaceLive.LISTS[p.show] and 12 or 24)
            local round=p.look=="ring" or p.look=="arc"
            local side=round and math.min(w,h)*(p.thick and 0.54 or 0.78) or w
            local drawn
            if p.look then
                v.livePools=v.livePools or {}
                local own={layer=v.layer,pools=v.livePools,high=H,card=v.card}
                drawn=function(share)
                    clearLive(v)
                    return function(cr,cg,cb) V.gauge(own,p,x,y,w,h,share,p.barMax or 100,cr,cg,cb) end
                end
            end
            ns.WorkspaceLive.draw(self,v,p,{x=x+(w-side)/2,y=y,w=side,h=h,align=palign,size=size,color={r,g,b},rgb=rgb,gauge=drawn},liveText(v,size,r,g,b),liveBar(v))
            tipArea(v,x,y,w,h,p.tip)
            liveTicker(self)
        elseif p.type=="value" then
            local res=ctx.results[index] or Q.evaluate(p.formula,ctx.defs,ctx.range,ctx.scope)
            ctx.results[index]=res
            local unit=ns.WorkspaceChange.unit(p.formula,Q.displayUnit(res.unit,p.unit))
            local value=res.value==nil and res.status~="indexing" and p.empty or (ctx.valueText and ctx.valueText(unit,res) or ctx.format(unit,res.value))
            local target=p.barMax
            if type(target)=="table" then
                local key="barMax:"..index
                local goal=ctx.results[key] or Q.evaluate(target,ctx.defs,ctx.range,ctx.scope)
                ctx.results[key]=goal
                target=goal.value
            end
            if p.colors then
                local warn=Cv.colorOf(p.colors,res.value,function(to,n)
                    local key="to:"..index..":"..n
                    ctx.results[key]=ctx.results[key] or Q.evaluate(to,ctx.defs,ctx.range,ctx.scope)
                    return ctx.results[key].value
                end)
                if warn then r,g,b=rgb(warn) end
            end
            if type(target)=="number" and target>0 and target<=1e15 and type(res.value)=="number" and res.value==res.value then
                local fill=math.max(0,math.min(1,res.value/target))
                if p.look then V.gauge(v,p,x,y,w,h,fill,target,r,g,b) else
                    tex(v,x,y,w,h,r,g,b,0.12)
                    -- without a number on it the bar shows its full colour
                    if fill>0 then tex(v,x,y,w*fill,h,r,g,b,p.number==false and 1 or 0.4) end
                end
            elseif p.look then V.gauge(v,p,x,y,w,h,nil,target,r,g,b) end
            if p.number~=false then
                -- inside a ring the number keeps clear of the rim
                local round=p.look=="ring" or p.look=="arc"
                local side=round and math.min(w,h)*(p.thick and 0.54 or 0.78) or w
                self.pieceText[index]=text(v,x+(w-side)/2,y,side,h,value,fsz(res.value==nil and 14 or 24),r,g,b,palign or "CENTER",true)
            end
            tipArea(v,x,y,w,h,p.tip)
        elseif p.type=="stack" then
            local res=ctx.results[index] or Cv.stackRows(p,ctx.defs,ctx.range,ctx.scope)
            ctx.results[index]=res
            V.stack(v,p,res,x,y,w,h,fsz(12),r,g,b,ctx.format)
            tipArea(v,x,y,w,h,p.tip)
        elseif p.type=="chart" and p.series then
            local res=ctx.results[index] or Cv.chartSeries(p,ctx.defs,ctx.range,ctx.scope)
            ctx.results[index]=res
            local rows=res.rows
            local lh=math.min(fsz(11)+4,h/(#res.lines+3))
            local top=y+lh*#res.lines
            local bottom=y+h-lh
            -- R4-280: columns side by side start at zero; series of one unit share one scale
            local bars=Cv.barsOf(item,index,p)
            local low,high=0,0
            for _,s in ipairs(res.lines) do low,high=math.min(low,s.lo or 0),math.max(high,s.hi or 0) end
            for _,s in ipairs(res.lines) do if s.unit~=res.lines[1].unit then low=nil end end
            local slot=#rows>0 and (w-6)/#rows or 0
            local group=slot*(slot>6 and 0.8 or 1)
            for n,s in ipairs(res.lines) do
                local cr,cg,cb=rgb(s.color,"accent")
                local bounds=s.lo and (ctx.format(s.unit,s.lo).." – "..ctx.format(s.unit,s.hi)) or "–"
                text(v,x,y+(n-1)*lh,w,lh,(s.cumulative and "Σ " or "")..s.title.." · "..bounds,fsz(11),cr,cg,cb,"LEFT")
                local px,py
                for i=1,#rows do
                    local val=s.values[i]
                    if val and bars then
                        local lo,hi=low or math.min(0,s.lo),low and high or math.max(0,s.hi)
                        local zero=bottom-(bottom-top)*(hi>lo and -lo/(hi-lo) or 0)
                        local height=hi>lo and (bottom-top)*math.abs(val)/(hi-lo) or 0
                        local wide=group/#res.lines
                        if height>0 then tex(v,x+3+(i-1)*slot+(slot-group)/2+(n-1)*wide,val<0 and zero or zero-height,math.max(1,wide-(wide>4 and 1 or 0)),math.max(1,height),cr,cg,cb,1) end
                    elseif val then
                        local fraction=s.hi>s.lo and (val-s.lo)/(s.hi-s.lo) or 0.5
                        local dx=x+3+math.max(0,w-6)*(#rows==1 and 0.5 or (i-1)/(#rows-1))
                        local dy=bottom-(bottom-top)*fraction
                        if px then line(v,px,py,dx,dy,p.width or 2,cr,cg,cb) end
                        if not px and not s.values[i+1] then line(v,dx-1,dy,dx+1,dy,3,cr,cg,cb) end
                        px,py=dx,dy
                    else px,py=nil,nil end
                end
            end
            local function key(row) return ns.WorkspaceProvider.keyLabel(p.query.group,row.key,ns.Locale.lang(),p.query.source) end
            hoverPoints(v,#rows,x+3,top,math.max(1,w-6),bottom-top,bars,function(i)
                local tip={key(rows[i])}
                for _,s in ipairs(res.lines) do if s.values[i] then tip[#tip+1]=s.title..": "..ctx.format(s.unit,s.values[i]) end end
                return tip[2] and table.concat(tip,"\n")
            end)
            if rows[1] then
                text(v,x,bottom,w/2,lh,key(rows[1]),fsz(10),r,g,b,"LEFT")
                if #rows>1 then text(v,x+w/2,bottom,w/2,lh,key(rows[#rows]),fsz(10),r,g,b,"RIGHT") end
            end
        elseif p.type=="chart" then
            local res=ctx.results[index] or Cv.chart(p,ctx.defs,ctx.range,ctx.scope)
            ctx.results[index]=res
            local rows=res.rows or {}
            local lo,hi
            for _,row in ipairs(rows) do
                local v=tonumber(row.value) or 0
                lo=lo and math.min(lo,v) or v; hi=hi and math.max(hi,v) or v
            end
            local cr,cg,cb=rgb(p.color,"accent")
            local lr,lg,lb=cr,cg,cb
            local bars=p.series==nil and Cv.barsOf(item,index,p)
            if p.line then lr,lg,lb=rgb(p.line) end
            -- QA-089: title, value lines and the first and last entry, where the piece has room for them
            local page=ns.UI and ns.UI.Standalone
            if p.axis~=false and hi and w>=110 and h>=54 and page and page.ChartTitle then
                local size=math.min(fsz(10),12)
                local lh=size+3
                local low,high=math.min(lo,bars and 0 or lo),math.max(hi,bars and 0 or hi)
                local ticks=ns.WorkspaceChrome.ticks(low,high,res.unit,math.max(1,math.min(4,math.floor((h-2*lh)/(2*lh)))))
                local labels,gutter={},0
                for i,value in ipairs(ticks) do
                    labels[i]=text(v,x,y,w*0.35,lh,page.FormatTick(res.unit,value),size,cr,cg,cb,"RIGHT")
                    local width=labels[i].GetStringWidth and labels[i]:GetStringWidth()
                    gutter=math.max(gutter,type(width)=="number" and width or 0)
                end
                gutter=#ticks>0 and math.min(w*0.35,math.ceil(gutter)+5) or 0
                local title=p.title or page.ChartTitle(p.query)
                local head=title~="" and lh or 0
                if title~="" then
                    text(v,x,y,w-size*1.6,lh,title,size,cr,cg,cb,"LEFT",true)
                    -- R4-251: bars or line, one click each
                    if not ctx.locked and p.series==nil then
                        local side=math.floor(size)
                        local bt=button(v,x+w-side-6,y,side+6,lh,function()
                            Cv.setBars(item,index,not bars)
                            everywhere()
                        end)
                        if ns.Theme and ns.Theme.SetTip then ns.Theme.SetTip(bt,ns.Locale.lang()=="de" and (bars and "Als Linie zeigen" or "Als Balken zeigen") or (bars and "Show as a line" or "Show as bars")) end
                        local ix,iy=x+w-side-2,y+(lh-side)/2+1
                        if bars then polyline(v,{{ix,iy+side*0.8},{ix+side*0.3,iy+side*0.35},{ix+side*0.6,iy+side*0.6},{ix+side*0.9,iy+side*0.1}},false,1.5,cr,cg,cb)
                        else for n,part in ipairs({0.45,0.9,0.65}) do tex(v,ix+(n-1)*side*0.32,iy+side*(0.9-part),math.max(1,side*0.22),side*part,cr,cg,cb,0.8) end end
                    end
                end
                local function key(row) return row.label or ns.WorkspaceProvider.keyLabel(p.query.group,row.key,ns.Locale.lang(),p.query.source) end
                local px,pw=x+gutter,w-gutter
                text(v,px,y+h-lh,pw/2,lh,key(rows[1]),size,cr,cg,cb,"LEFT",true)
                if #rows>1 then text(v,px+pw/2,y+h-lh,pw/2,lh,key(rows[#rows]),size,cr,cg,cb,"RIGHT",true) end
                x,w,y,h=px,pw,y+head+1,h-head-lh-2
                for i,value in ipairs(ticks) do
                    local at=y+h-4-(h-8)*(high>low and (value-low)/(high-low) or 0.5)
                    labels[i]:ClearAllPoints()
                    labels[i]:SetPoint("TOPLEFT",v.layer,"TOPLEFT",x-gutter,-(at-lh/2))
                    labels[i]:SetSize(math.max(1,gutter-4),lh)
                    tex(v,x,at,w,1,lr,lg,lb,p.line and 0.6 or 0.25)
                end
            end
            -- frame of the chart, then the line
            polyline(v,{{x,y},{x+w,y},{x+w,y+h},{x,y+h}},true,1,lr,lg,lb)
            if bars and hi then
                -- columns start at zero; negative values hang below the zero line
                local top,bottom=math.max(hi,0),math.min(lo,0)
                local span=top-bottom>0 and top-bottom or 1
                local slot=(w-8)/#rows
                local gap=slot>3 and math.min(slot*0.2,4) or 0
                local zero=y+4+(h-8)*top/span
                for i,row in ipairs(rows) do
                    local height=(h-8)*math.abs(tonumber(row.value) or 0)/span
                    if height>0 then
                        local below=(tonumber(row.value) or 0)<0
                        tex(v,x+4+(i-1)*slot+gap/2,below and zero or zero-height,math.max(slot-gap,1),math.max(height,1),cr,cg,cb,1)
                    end
                end
            elseif #rows>=2 and hi then
                local span=(hi-lo)>0 and hi-lo or 1
                local pts={}
                for i,row in ipairs(rows) do
                    local v=tonumber(row.value) or 0
                    pts[i]={x+4+(w-8)*(i-1)/(#rows-1),y+h-4-(h-8)*(v-lo)/span}
                end
                polyline(v,pts,false,p.width or 2,cr,cg,cb)
            end
            if hi then
                hoverPoints(v,#rows,x+4,y,math.max(1,w-8),h,bars,function(i)
                    local row=rows[i]
                    return row.value~=nil and (row.label or ns.WorkspaceProvider.keyLabel(p.query.group,row.key,ns.Locale.lang(),p.query.source)).." · "..ctx.format(res.unit,row.value) or nil
                end)
            end
        elseif p.type=="model" then
            V.figure(self,index,p,x,y,w,h,ctx)
        elseif p.type=="map" then
            V.map(self,index,p,x,y,w,h,ctx)
        elseif p.type=="control" then
            V.control(self,v,p,index,x,y,w,h,fsz(13),k,r,g,b)
        elseif p.type=="checklist" then
            local rowH,fit=rowPitch(h,#p.rows,fsz(13)*0.85,fsz(13)+6)
            local offset=scroller(v,wheel,x,y,w,h,#p.rows,fit,again)
            self.windows[index]={first=offset+1,rowH=rowH,h=h}
            if #p.rows>fit then w=w-6 end
            local side=math.max(6,math.min(rowH-2,fsz(14)+4))
            for n=offset+1,math.min(#p.rows,offset+fit) do
                local row=p.rows[n]
                local ry=y+(n-1-offset)*rowH
                local state=Cv.rowState(item,index,p,n)
                local bt=button(v,x,ry+(rowH-side)/2,side,side,function()
                    Cv.cycleRow(item,index,p,n)
                    everywhere()
                end)
                bt.state=state
                -- an empty circle stays visible behind every symbol
                polyline(v,ellipse(x,ry+(rowH-side)/2,side,side),true,1.5,r,g,b)
                if V.SYMBOL_TEXTURES[state] then
                    bt.icon:SetTexture(V.SYMBOL_TEXTURES[state]); bt.icon:Show()
                end
                text(v,x+side+6*k,ry,w-side-6*k,rowH,row.text,fsz(13),r,g,b,"LEFT",true)
                local words=ctx.editText and textArea(v,x+side+6*k,ry,w-side-6*k,rowH,ctx,index,n,true) or nil
                self.drawn[#self.drawn+1]={index=index,row=n,button=bt,words=words}
            end
        elseif p.type=="sheet" then
            local head=p.header and 1 or 0
            local rowH,fit=rowPitch(h,#p.rows+head,fsz(12)+1,fsz(12)+6)
            if h/(#p.rows+head)>fsz(12)+12 then rowH=fsz(12)+12 end
            fit=math.max(1,fit-head)
            local cx,sideMax=columnPlaces(p.columns,x,w-(#p.rows>fit and 6 or 0),k,wheel)
            local offset=scroller(v,wheel,x,y,w,h,#p.rows,fit,again,sideMax)
            self.windows[index]={first=offset+1,rowH=rowH,top=head*rowH,cx=cx,h=h,w=w}
            if head==1 then
                for n,c in ipairs(p.columns) do
                    if cx[n] then text(v,cx[n][1]+3,y,cx[n][2]-6,rowH,c.title or "",fsz(12),r,g,b,"LEFT") end
                end
                line(v,x,y+rowH,x+w,y+rowH,1.5,r,g,b)
            end
            local shown=math.min(#p.rows-offset,fit)
            if ctx.editText then
                self.drawn[#self.drawn+1]={index=index,words=textArea(v,x,y,w,(head+shown)*rowH,ctx,index,nil,true)}
            end
            for n=1,#p.columns do
                if cx[n] and cx[n][1]>x then line(v,cx[n][1],y,cx[n][1],y+(head+shown)*rowH,1,r,g,b) end
            end
            for i=1,shown do
                local ry=y+(head+i-1)*rowH
                line(v,x,ry+rowH,x+w,ry+rowH,0.5,r,g,b)
                for n=1,#p.columns do
                    local cell=p.rows[i+offset][n] or ""
                    if cx[n] then text(v,cx[n][1]+3,ry,cx[n][2]-6,rowH,cell,fsz(12),r,g,b,tonumber(cell) and "RIGHT" or "LEFT") end
                end
            end
        elseif p.type=="table" then
            local result=ctx.results[index]
            if not result then
                local rows,base,units,columns=Cv.tableRows(p,item,index,ctx.range,ctx.scope,ctx.defs)
                result={rows=rows,units=units or {},columns=columns,status=base and base.status}
                ctx.results[index]=result
            end
            local rows=result.rows
            local cols=result.columns or p.columns
            -- R4-260: every table with headings sorts on a click, unless it says sortable:false. The choice is kept.
            local sortable=(p.sortable or p.header and p.sortable==nil) and true or false
            local state=type(item.canvasState)=="table" and item.canvasState[index]
            local order=type(state)=="table" and type(state.sort)=="table" and cols[state.sort.n] and state.sort or Cv.firstSort(cols)
            local function wordOf(n)
                local c=cols[n]
                if c.show=="key" then return function(key,row) return Cv.sortWord(p.query.group,key,row.label or ctx.label(p.query.group,key,p.query.source)) end end
                local unit=Cv.COMPUTED[c.show] and Q.displayUnit(result.units and result.units[n],c.unit)
                if type(unit)=="string" and unit:sub(1,5)=="name|" then return function(value) return value~=nil and Cv.sortWord(nil,value,ctx.format(unit,value)) or nil end end
            end
            if order.n and (sortable or cols[order.n].sort) then rows=Cv.sortedRows(rows,cols[order.n],order.n,order.desc,wordOf(order.n)) end
            if p.top and #rows>p.top then
                local first={}
                for i=1,p.top do first[i]=rows[i] end
                rows=first
            end
            local pick
            if p.select then
                local K=ns.WorkspaceControls
                local target=K.find(K.owner(ctx.ws),p.select,ctx.def)
                if target and target.control=="select" then
                    pick={is=function(row) return K.get(ctx.ws,p.select,ctx.def)==row.key end,
                        pick=function(row) K.choose(ctx.ws,target,row.key); everywhere() end}
                end
            end
            if #rows==0 and p.empty then
                local waiting=result.status=="indexing" and ctx.valueText and ctx.valueText("number",{status="indexing"})
                text(v,x+4,y,w-8,h,waiting or p.empty,fsz(12),r,g,b,"CENTER")
            elseif p.tiles and not p.pivot then
                V.tiles(self,v,p,rows,result,x,y,w,h,fsz(12),k,r,g,b,wheel,again,pick)
            else
            -- the longest bar of a column is its full length, unless the column names one
            local full={}
            for n,c in ipairs(cols) do
                if type(c.bar)=="number" then full[n]=c.bar
                elseif type(c.bar)=="table" then full[n]=false -- each row has its own
                elseif c.bar then
                    for _,row in ipairs(rows) do
                        local value=c.show=="value" and row.value or Cv.COMPUTED[c.show] and row.cells and row.cells[n] or nil
                        if type(value)=="number" and value>(full[n] or 0) then full[n]=value end
                    end
                end
            end
            local head=(p.header or p.pivot) and 1 or 0
            local rowH,fit=rowPitch(h,#rows+head,fsz(12)+1,fsz(13)+4)
            rowH=math.min(rowH,fsz(13)+10)
            fit=math.max(0,fit-head)
            local cx,sideMax=columnPlaces(cols,x,w-(#rows>fit and 6 or 0),k,wheel)
            local offset=scroller(v,wheel,x,y,w,h,#rows,fit,again,sideMax)
            self.windows[index]={first=offset+1,rowH=rowH,top=head*rowH,cx=cx,h=h,w=w}
            local shown=math.min(#rows-offset,fit)
            -- R4-288: how strong the boxes are: all columns of a pivot share one scale, other columns have their own
            local peak={}
            if p.heat then
                for n,c in ipairs(cols) do
                    if (c.show=="value" or Cv.COMPUTED[c.show]) and not c.total then
                        local at=p.pivot and "all" or n
                        for _,row in ipairs(rows) do
                            local value=c.show=="value" and row.value or c.show~="value" and row.cells and row.cells[n] or nil
                            if type(value)=="number" and value>(peak[at] or 0) then peak[at]=value end
                        end
                    end
                end
            end
            -- R4-238: words stand on the left like the names in front, numbers on the right; the heading stands above them
            local wordy={}
            for n,c in ipairs(cols) do
                if c.show=="key" or c.format=="start" then wordy[n]=true
                elseif Cv.COMPUTED[c.show] then
                    local unit=Q.displayUnit(result.units and result.units[n],c.unit)
                    wordy[n]=WORDS[unit] or type(unit)=="string" and unit:sub(1,5)=="name|" or false
                    for i=1,math.min(#rows,20) do
                        local value=rows[i].cells and rows[i].cells[n]
                        if type(value)=="string" then wordy[n]=true; break elseif value~=nil then break end
                    end
                end
            end
            local function side(n,c) return (c.show=="value" or Cv.COMPUTED[c.show]) and not wordy[n] and "RIGHT" or "LEFT" end
            -- grid like on paper: header line and column lines
            local top=y
            if p.header or p.pivot then
                for n,c in ipairs(cols) do
                    local title=c.title or ""
                    if p.pivot then
                        if n==1 then title=title..ns.WorkspaceProvider.fieldLabel(p.pivot,ns.Locale.lang())
                        elseif c.total then title=ns.Locale.lang()=="de" and "Gesamt" or "Total"
                        else title=ctx.label(p.pivot,c.key,p.query.source) end
                    end
                    if cx[n] then
                        if sortable and title~="" and (c.show=="key" or c.show=="value" or Cv.COMPUTED[c.show]) then
                            local active=order.n==n
                            local label=title..(active and (order.desc and " ↓" or " ↑") or "")
                            local function sort()
                                if type(item.canvasState)~="table" then item.canvasState={} end
                                if type(item.canvasState[index])~="table" then item.canvasState[index]={} end
                                local column,desc=Cv.nextSort(order.n,order.desc,n,wordy[n]==true)
                                item.canvasState[index].sort=column and {n=column,desc=desc or nil} or nil
                                wheel.offset=0
                                again()
                            end
                            local bt
                            if p.sortable then
                                bt=V.styledButton(v,cx[n][1],top,cx[n][2],rowH,{style=p.style,fallback=canvas.buttons,label=label,
                                    size=fsz(12),k=k,r=r,g=g,b=b,active=active,align=side(n,c),onClick=sort})
                            else
                                -- the heading looks as designed and lights up under the mouse
                                text(v,cx[n][1]+3,top,cx[n][2]-6,rowH,label,fsz(12),r,g,b,side(n,c),true)
                                local glow=tex(v,cx[n][1],top,cx[n][2],rowH,r,g,b,0.12)
                                glow:Hide()
                                bt=button(v,cx[n][1],top,cx[n][2],rowH,sort)
                                bt.ovPaint=function(event) if event=="OnEnter" then glow:Show() elseif event=="OnLeave" then glow:Hide() end end
                            end
                            ns.Theme.SetTip(bt,(c.tip and c.tip.."\n" or "")..ns.Locale.get("SORT_TIP"))
                        else text(v,cx[n][1]+3,top,cx[n][2]-6,rowH,title,fsz(12),r,g,b,side(n,c),true); tipArea(v,cx[n][1],top,cx[n][2],rowH,c.tip) end
                    end
                end
                top=top+rowH
                local lr,lg,lb=r,g,b
                if p.line then lr,lg,lb=rgb(p.line) end
                if p.lines==false then tex(v,x,top-1,w,1,lr,lg,lb,p.line and 1 or 0.25) else line(v,x,top,x+w,top,1.5,lr,lg,lb) end
            end
            for n=2,#cols do if cx[n] and p.lines~=false then line(v,cx[n][1],y,cx[n][1],top+shown*rowH,1,rgb(p.line or p.color,"text")) end end
            for i=offset+1,offset+shown do
                local row=rows[i]
                local itemID,variantRef=rowItem(p.query.group,row)
                local ry=top+(i-1-offset)*rowH
                local off=p.doneColor and row.checked
                if p.doneColor and not off and p.query.source=="own_entries" and p.query.group=="id" then
                    local rec=ns.WorkspaceOwnEntries and ns.WorkspaceOwnEntries.find(row.key)
                    off=rec and rec.done
                end
                -- R4-230 Block 37: the row publishes its key; the chosen row is marked
                local choose,lit
                if pick then
                    if pick.is(row) then
                        local look=ns.WorkspaceControls.look(p.style,canvas.buttons,{active=true})
                        local fr,fg,fb=r,g,b
                        if look.fill then fr,fg,fb=rgb(look.fill) end
                        tex(v,x,ry,w,rowH,fr,fg,fb,look.fill and 0.85 or 0.18)
                    end
                    choose=function() pick.pick(row) end
                    -- the row under the mouse lights up, so everyone sees that it can be clicked
                    local glow=tex(v,x,ry,w,rowH,r,g,b,0.1)
                    glow:Hide()
                    local bt=button(v,x,ry,w,rowH,choose)
                    lit=function(event) if event=="OnEnter" then glow:Show() elseif event=="OnLeave" then glow:Hide() end end
                    bt.ovPaint=lit
                end
                for n,c in ipairs(cols) do
                    local cxn,cw=0,0
                    if cx[n] then cxn,cw=cx[n][1],cx[n][2] end
                    -- warning colour and bar of this cell
                    local cr,cg,cb=r,g,b
                    if c.color then cr,cg,cb=rgb(c.color) end
                    if off then cr,cg,cb=rgb(p.doneColor) end
                    local most=cx[n] and not c.total and (peak[n] or (c.show=="value" or Cv.COMPUTED[c.show]) and peak.all)
                    if most then
                        local value=c.show=="value" and row.value or c.show~="value" and row.cells and row.cells[n] or nil
                        if type(value)=="number" and value>0 then
                            local hr,hg,hb=rgb(p.heat)
                            tex(v,cxn+1,ry+1,math.max(1,cw-2),math.max(1,rowH-2),hr,hg,hb,0.15+0.75*math.min(1,value/most))
                        end
                    end
                    local most=full[n]
                    if most==false then most=row.full and row.full[n] or nil end
                    if cx[n] and (c.colors or most) then
                        local value=c.show=="value" and row.value or Cv.COMPUTED[c.show] and row.cells and row.cells[n] or nil
                        local warn=Cv.cellColor(c,n,row,value)
                        if warn then cr,cg,cb=rgb(warn) end
                        if type(most)=="number" and most>0 and type(value)=="number" and value>0 then
                            local br,bg2,bb,ba=cr,cg,cb,0.3
                            if c.barColor and not warn then br,bg2,bb=rgb(c.barColor) end
                            if c.barColor then ba=0.9 end
                            local bx,bwide=c.barWide and x or cxn,c.barWide and w or cw
                            tex(v,bx+1,ry+1,math.max(1,(bwide-2)*math.min(1,value/most)),rowH-2,br,bg2,bb,ba)
                            if c.barColor and warn then cr,cg,cb=r,g,b end
                        end
                    end
                    if not cx[n] then -- scrolled out sideways
                    elseif c.show=="icon" then
                        -- item icon of the row (group item), like the sketch's bag icons
                        local side=math.min(rowH-4,cw-4)
                        local icon=pictureOf(p.query.group,row.key,itemID)
                        if icon and side>4 then
                            picture(v,cxn+(cw-side)/2,ry+(rowH-side)/2,side,icon)
                            if itemID then itemTip(v,cxn,ry,cw,rowH,itemID,variantRef,choose,lit) end
                        end
                    elseif c.show=="key" then
                        local label=row.label or ctx.label(p.query.group,row.key,p.query.source)
                        text(v,cxn+3,ry,cw-6,rowH,label,fsz(12),cr,cg,cb,"LEFT")
                        if itemID then itemTip(v,cxn,ry,cw,rowH,itemID,variantRef,choose,lit) end
                    elseif Cv.COMPUTED[c.show] then
                        local value=row.cells and row.cells[n]
                        if c.format=="start" and type(value)=="number" then
                            local de=ns.Locale.lang()=="de"
                            text(v,cxn+3,ry,cw-6,rowH,(date or os.date)(de and "%d.%m. %H:%M" or "%m/%d %H:%M",value),fsz(12),r,g,b,"LEFT",true)
                            ns.Theme.SetTip(button(v,cxn,ry,cw,rowH,function() end),ctx.label("start",value))
                        else
                            text(v,cxn+3,ry,cw-6,rowH,value~=nil and ctx.format(ns.WorkspaceChange.unit(c.formula,Q.displayUnit(result.units[n],c.unit)),value) or c.empty or "–",fsz(12),cr,cg,cb,side(n,c),true)
                        end
                    elseif c.show=="delete_interval" then
                        local de=ns.Locale.lang()=="de"
                        local label=de and "Runde löschen" or "Delete run"
                        V.styledButton(v,cxn+3,ry+2,math.max(1,cw-6),rowH-4,{style=p.style,fallback=canvas.buttons,
                            label=label,icon="trash",show="icon",size=fsz(11),k=k,r=r,g=g,b=b,onClick=function()
                                if type(StaticPopup_Show)~="function" or type(StaticPopupDialogs)~="table" then return end
                                local id=row.key
                                StaticPopupDialogs.OMNIVIEW_CANVAS_DELETE_INTERVAL={
                                    text=de and "Diese Runde löschen?" or "Delete this run?",button1=label,
                                    button2=CANCEL or (de and "Abbrechen" or "Cancel"),timeout=0,whileDead=true,hideOnEscape=true,
                                    OnAccept=function() if ns.WorkspaceIntervals.deleteFinished(id) then everywhere() end end,
                                }
                                StaticPopup_Show("OMNIVIEW_CANVAS_DELETE_INTERVAL")
                            end})
                    elseif c.show=="entry_done" or c.show=="delete_entry" then
                        -- R4-230 Block 39: own entries are ticked off or removed right in the table
                        local O=ns.WorkspaceOwnEntries
                        local rec=O and O.find(row.key)
                        if rec and c.show=="entry_done" then
                            local side=math.min(rowH-4,16)
                            local bt=button(v,cxn+(cw-side)/2,ry+(rowH-side)/2,side,side,function() O.update(row.key,{toggle=true}); everywhere() end)
                            polyline(v,{{cxn+(cw-side)/2,ry+(rowH-side)/2},{cxn+(cw+side)/2,ry+(rowH-side)/2},{cxn+(cw+side)/2,ry+(rowH+side)/2},{cxn+(cw-side)/2,ry+(rowH+side)/2}},true,1,r,g,b)
                            local ticked=O.isDone(rec)
                            if ticked then bt.icon:SetTexture(V.SYMBOL_TEXTURES.check); bt.icon:Show() end
                            bt.checked=ticked or nil
                        elseif rec then
                            local de=ns.Locale.lang()=="de"
                            local label=de and "Eintrag löschen" or "Delete entry"
                            V.styledButton(v,cxn+3,ry+2,math.max(1,cw-6),rowH-4,{style=p.style,fallback=canvas.buttons,
                                label=label,icon="trash",show="icon",size=fsz(11),k=k,r=r,g=g,b=b,onClick=function()
                                    if type(StaticPopup_Show)~="function" or type(StaticPopupDialogs)~="table" then return end
                                    local id=row.key
                                    StaticPopupDialogs.OMNIVIEW_CANVAS_DELETE_ENTRY={
                                        text=(de and "Eintrag löschen?\n" or "Delete this entry?\n")..(rec.text or ""),button1=label,
                                        button2=CANCEL or (de and "Abbrechen" or "Cancel"),timeout=0,whileDead=true,hideOnEscape=true,
                                        OnAccept=function() if O.delete(id) then everywhere() end end,
                                    }
                                    StaticPopup_Show("OMNIVIEW_CANVAS_DELETE_ENTRY")
                                end})
                        end
                    elseif c.show=="value" then
                        text(v,cxn+3,ry,cw-6,rowH,ctx.format(c.unit or ns.WorkspaceChange.unit(p,Q.checkQuery(p.query) or "number"),row.value),fsz(12),cr,cg,cb,"RIGHT")
                    elseif c.show=="check" then
                        local side=math.min(rowH-4,16)
                        local bt=button(v,cxn+(cw-side)/2,ry+(rowH-side)/2,side,side,function()
                            Cv.toggleCheck(item,index,row.key)
                            everywhere()
                        end)
                        polyline(v,{{cxn+(cw-side)/2,ry+(rowH-side)/2},{cxn+(cw+side)/2,ry+(rowH-side)/2},{cxn+(cw+side)/2,ry+(rowH+side)/2},{cxn+(cw-side)/2,ry+(rowH+side)/2}},true,1,r,g,b)
                        if row.checked then bt.icon:SetTexture(V.SYMBOL_TEXTURES.check); bt.icon:Show() end
                        bt.checked=row.checked
                        self.drawn[#self.drawn+1]={index=index,key=row.key,check=bt}
                    elseif c.show=="toggle" and p.toggle then
                        local bw,bh=math.min(cw-6,40),math.max(8,rowH-6)
                        local bx,by=cxn+(cw-bw)/2,ry+3
                        local label=p.toggle.labels and p.toggle.labels[row.toggle] or ""
                        -- R4-227: the switch is a button like any other, with the table's style
                        local bt=V.styledButton(v,bx,by,bw,bh,{style=p.style,fallback=canvas.buttons,label=label,size=math.max(8,fsz(12)-1),k=k,r=r,g=g,b=b,
                            onClick=function()
                                Cv.nextToggle(item,index,p,row.key)
                                everywhere()
                            end})
                        bt.toggle=row.toggle
                        self.drawn[#self.drawn+1]={index=index,key=row.key,toggle=bt}
                    end
                end
            end
            end
        end
    end
    finishSlots(self.slots)
    local standalone=ns.UI and ns.UI.Standalone
    if standalone and standalone.FitTextRect and parts then
        for index,bg in pairs(self.pieceBackground) do
            local own=parts.pieces[index]
            local fitted=standalone.FitTextRect(self.card,"p"..index,own)
            if fitted~=own then
                local texture=bg.texture
                texture:ClearAllPoints()
                texture:SetPoint("TOPLEFT",bg.layer,"TOPLEFT",fitted.x-ox,-(fitted.y-oy))
                texture:SetSize(fitted.w,fitted.h)
            end
        end
    end
end
