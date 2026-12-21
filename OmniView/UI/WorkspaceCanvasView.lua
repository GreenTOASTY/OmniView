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
local function resetPools(view)
    for _,p in pairs(view.pools) do
        for i=1,#p.list do local o=p.list[i]; if o.Hide then o:Hide() end end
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
    t:Show()
    return t
end
local function line(view,x1,y1,x2,y2,width,r,g,b)
    if not view.layer.CreateLine then return end
    local l=pool(view,"line",function() return view.layer:CreateLine(nil,"ARTWORK") end)
    l:SetColorTexture(r,g,b,view.shade or 1)
    l:SetThickness(width or 1)
    l:SetStartPoint("TOPLEFT",view.layer,x1,-y1)
    l:SetEndPoint("TOPLEFT",view.layer,x2,-y2)
    l:Show()
    return l
end
local function text(view,x,y,w,h,value,size,r,g,b,align,fit)
    local fs=pool(view,"text",function()
        local f=view.layer:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        f:SetWordWrap(true)
        return f
    end)
    fs:ClearAllPoints()
    fs:SetPoint("TOPLEFT",view.layer,"TOPLEFT",x,-y)
    fs:SetSize(math.max(1,w),math.max(1,h))
    if fs.SetFont and ns.WorkspaceChrome and ns.WorkspaceChrome.FONT_TEXT then fs:SetFont(ns.WorkspaceChrome.FONT_TEXT,size or 12,"") end
    fs:SetJustifyH(align or "LEFT"); fs:SetJustifyV("MIDDLE")
    fs:SetTextColor(r,g,b,1)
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
        return f
    end)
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
-- Non-overlapping strips keep transparent corners at the same opacity as the centre.
local function roundFill(view,x,y,w,h,radius,r,g,b)
    local rr=math.min(radius,w/2,(h-1)/2)
    if rr<1 then return tex(view,x,y,w,h,r,g,b) end
    if h-2*rr>=1 then tex(view,x,y+rr,w,h-2*rr,r,g,b) end
    local count=math.min(10,math.floor(rr))
    local band=rr/count
    for i=0,count-1 do
        local dy=rr-(i+0.5)*band
        local inset=rr-math.sqrt(rr*rr-dy*dy)
        tex(view,x+inset,y+i*band,w-2*inset,band,r,g,b)
        tex(view,x+inset,y+h-(i+1)*band,w-2*inset,band,r,g,b)
    end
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
    local sx,sy=W/1000,H/1000
    local k=scaleOf(W,H)
    local width=math.max(1,(p.width or 2)*k)
    if p.shape=="line" or p.shape=="path" then
        local ox,oy=0,0
        if x then
            local bounds=ns.WorkspaceCanvas.pieceRect(p)
            sx,sy=w/bounds.w,h/bounds.h
            ox,oy=x-bounds.x*sx,y-bounds.y*sy
        end
        local r,g,b=rgb(p.stroke or p.fill)
        if p.shape=="line" then
            line(view,ox+p.x*sx,oy+p.y*sy,ox+p.x2*sx,oy+p.y2*sy,width,r,g,b)
        else
            -- a closed outline is an area of its own: filled with thin strips, like the shapes of an element
            if p.fill and #p.points>2 then
                local fr,fg,fb=rgb(p.fill)
                local x0,y0,x1,y1=1000,1000,0,0
                for _,pt in ipairs(p.points) do x0,y0,x1,y1=math.min(x0,pt[1]),math.min(y0,pt[2]),math.max(x1,pt[1]),math.max(y1,pt[2]) end
                if x1>x0 and y1>y0 then
                    local unit={}
                    for i,pt in ipairs(p.points) do unit[2*i-1],unit[2*i]=(pt[1]-x0)/(x1-x0),(pt[2]-y0)/(y1-y0) end
                    local fw,fh=(x1-x0)*sx,(y1-y0)*sy
                    for _,span in ipairs(ns.WorkspaceFreeform.spans(unit,math.max(6,math.min(90,math.floor(fh/2))))) do
                        tex(view,ox+x0*sx+span.l*fw,oy+y0*sy+span.t*fh,(span.r-span.l)*fw,(span.b-span.t)*fh+0.5,fr,fg,fb)
                    end
                end
            end
            if p.stroke then
                local pts={}
                for i,pt in ipairs(p.points) do pts[i]={ox+pt[1]*sx,oy+pt[2]*sy} end
                polyline(view,pts,p.closed or p.fill~=nil,width,r,g,b)
            end
        end
        return
    end
    if not x then x,y,w,h=p.x*sx,p.y*sy,p.w*sx,p.h*sy end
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
    if f.view.locked~=(ctx.locked==true) then f.view:lock(ctx.locked==true) end
    f.view:show(p.model,ctx.item)
end

-- R4-35: a control: tick box, stepping button, number with minus and plus, text field, "now" button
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
    local function box(bx,by,bw,bh,label,onClick,align)
        polyline(v,roundOutline(bx,by,bw,bh,4*k),true,1.5,r,g,b)
        text(v,bx+4*k,by,math.max(1,bw-8*k),bh,label,size,r,g,b,align or "CENTER",true)
        return button(v,bx,by,bw,bh,onClick)
    end
    local label=p.label or ""
    local bt,minus,plus
    if p.control=="switch" then
        local side=math.max(6,math.min(h-2,size+4))
        local by=y+(h-side)/2
        polyline(v,{{x,by},{x+side,by},{x+side,by+side},{x,by+side}},true,1.5,r,g,b)
        if value then
            local t=tex(v,x+1,by+1,side-2,side-2)
            t:SetTexture(V.SYMBOL_TEXTURES.check); t:SetVertexColor(1,1,1,1)
        end
        text(v,x+side+6*k,y,w-side-6*k,h,label,size,r,g,b,"LEFT",true)
        bt=button(v,x,y,w,h,press())
    elseif p.control=="cycle" then
        local name=K.optionLabel(p,value)
        bt=box(x,y,w,h,label~="" and label..": "..name or name,press(),p.align)
    elseif p.control=="now" then
        local at=value and (date or os.date)(ns.Locale.lang()=="de" and "%d.%m. %H:%M" or "%m/%d %H:%M",value)
        bt=box(x,y,w,h,at and label.." · "..at or label,press(),p.align)
    elseif p.control=="stopwatch" then
        -- R4-148 i: running time, then Start or Pause/Resume, then Stop, all on the surface
        local I=ns.WorkspaceIntervals
        local run=K.watchRun(p)
        local de=ns.Locale.lang()=="de"
        local secs=run and I and I.measure(run) or 0
        local clock=string.format("%d:%02d:%02d",math.floor(secs/3600),math.floor(secs/60)%60,math.floor(secs)%60)
        if run and run.state=="paused" then clock=clock..(de and " (Pause)" or " (paused)") end
        local function act(which) return function() if K.watch(p,which) then redraw() end end end
        local tw=w*0.45
        text(v,x,y,tw-4*k,h,label~="" and label.." "..clock or clock,size,r,g,b,"LEFT",true)
        local bw=(w-tw-4*k)/2
        local first,which
        if not run then first,which=de and "Start" or "Start","start"
        elseif run.state=="running" then first,which=de and "Pause" or "Pause","pause"
        else first,which=de and "Weiter" or "Resume","resume" end
        bt=box(x+tw,y,bw,h,first,act(which))
        plus=box(x+tw+bw+4*k,y,bw,h,de and "Stopp" or "Stop",act("stop"))
        if run and run.state=="running" then self.ticking=true end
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
    self.drawn[#self.drawn+1]={index=index,control=p,button=bt,minus=minus,plus=plus}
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
        if fs.SetFont and ns.WorkspaceChrome and ns.WorkspaceChrome.FONT_TEXT then fs:SetFont(ns.WorkspaceChrome.FONT_TEXT,size,"") end
        fs:SetJustifyH(align); fs:SetJustifyV("MIDDLE")
        fs:SetTextColor(r,g,b,1)
        fs:Show()
        return fs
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
        slot.layer:Hide()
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
    for _,f in pairs(self.figures or {}) do f.frame:Hide() end
    if self.fold then self.fold:Hide() end
    if type(canvas)~="table" then return end
    -- R4-148 i: folded up, only the small arrow stays
    if canvas.collapse then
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
        if folded then return end
    end
    local Cv,Q=ns.WorkspaceCanvas,ns.WorkspaceQuery
    W,H=math.max(1,W or 1),math.max(1,H or 1)
    local sx,sy=W/1000,H/1000
    local k=scaleOf(W,H)
    self.shade=math.max(0.2,math.min(1,(tonumber(parts and parts.bgAlpha) or 100)/100))
    local P=ns.WorkspaceParts
    local ranks=parts and (parts.ranks or P.ranks(parts,P.ids("canvas",parts))) or {chart=0}
    self.layer:SetFrameLevel(P.level(self.card,ranks,"chart"))
    local bg=canvas.background
    local hideBackground=(parts and parts.bgHidden) or (area and area.hide)
    if bg and bg.shape~="none" and not hideBackground then
        local r,g,b=rgb(bg.color,"card")
        if bg.shape=="round" then roundFill(self,0,0,W,H,(bg.radius or 16)*k,r,g,b) else tex(self,0,0,W,H,r,g,b) end
        if bg.border and (bg.borderWidth or 1)>0 then
            local br,bgc,bb=rgb(bg.border)
            local pts=bg.shape=="round" and roundOutline(0,0,W,H,(bg.radius or 16)*k) or {{0,0},{W,0},{W,H},{0,H}}
            polyline(self,pts,true,math.max(1,(bg.borderWidth or 1)*k),br,bgc,bb)
        end
    end
    local item=ctx.item
    -- background first, then the building blocks on top (opaque)
    if not hideBackground then
        for _,p in ipairs(canvas.items or {}) do
            if p.type=="shape" and p.role~="shape" then shape(self,p,W,H) end
        end
    end
    self.shade=1
    for index,p in ipairs(canvas.items or {}) do
        local v=self.slots[index]
        local own=parts and parts.pieces and parts.pieces[index]
        local wheel=self.wheels[index] or {}
        self.wheels[index]=wheel
        local separate=p.type~="shape" or p.role=="shape"
        -- R4-35: shown only while its condition holds (collapsible sections, modes)
        if p.visible and not ns.WorkspaceConditions.eval(p.visible,{defs=ctx.defs,range=ctx.range,scope=ctx.scope,
            workspace=ns.WorkspaceControls.owner(ctx.ws),def=ctx.def}) then separate=false end
        if separate and not (own and own.hide) then
            if not v then
                v={card=self.card,pools={},layer=CreateFrame("Frame",nil,self.parent)}
                v.layer:SetAllPoints(self.parent)
                self.slots[index]=v
            end
            local container=rawget(self.card,"activeContentClip") or self.parent
            if v.layer:GetParent()~=container then v.layer:SetParent(container) end
            v.layer:SetFrameLevel(P.level(self.card,ranks,"p"..index)+(ranks["p"..index] and 0 or 2*index))
            v.layer:Show()
        end
        local x,y,w,h=(p.x or 0)*sx,(p.y or 0)*sy,(p.w or 0)*sx,(p.h or 0)*sy
        if own then x,y,w,h=own.x-ox,own.y-oy,math.max(1,own.w),math.max(1,own.h) end
        local r,g,b=rgb(own and own.color or p.color,"text")
        local background
        if own and not own.hide and own.bg and not own.bgHidden and p.type~="shape" then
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
        if not separate or (own and own.hide) then
            -- Background artwork is painted above. Hidden pools remain inactive.
        elseif p.type=="shape" then
            if own then shape(v,p,W,H,x,y,w,h) else shape(v,p,W,H) end
        elseif p.type=="text" then
            self.pieceText[index]=text(v,x,y,w,h,p.text,fsz(12),r,g,b,palign,true)
            -- a fixed display lets the mouse through, unless this text was released for it
            if ctx.editText and (p.editable or not ctx.locked) then textArea(v,x,y,w,h,ctx,index,nil,p.editable) end
        elseif p.type=="live" then
            local size=fsz((p.show=="attackers" or p.show=="spells") and 12 or 24)
            ns.WorkspaceLive.draw(self,v,p,{x=x,y=y,w=w,h=h,align=palign,size=size},liveText(v,size,r,g,b))
            liveTicker(self)
        elseif p.type=="value" then
            local res=ctx.results[index] or Q.evaluate(p.formula,ctx.defs,ctx.range,ctx.scope)
            ctx.results[index]=res
            local unit=ns.WorkspaceChange.unit(p.formula,p.unit or res.unit)
            local value=ctx.valueText and ctx.valueText(unit,res) or ctx.format(unit,res.value)
            if p.barMax and type(res.value)=="number" and res.value==res.value then
                local fill=math.max(0,math.min(1,res.value/p.barMax))
                tex(v,x,y,w,h,r,g,b,0.12)
                if fill>0 then tex(v,x,y,w*fill,h,r,g,b,0.4) end
            end
            self.pieceText[index]=text(v,x,y,w,h,value,fsz(res.value==nil and 14 or 24),r,g,b,palign or "CENTER",true)
        elseif p.type=="chart" and p.series then
            local res=ctx.results[index] or Cv.chartSeries(p,ctx.defs,ctx.range,ctx.scope)
            ctx.results[index]=res
            local rows=res.rows
            local lh=math.min(fsz(11)+4,h/(#res.lines+3))
            local top=y+lh*#res.lines
            local bottom=y+h-lh
            for n,s in ipairs(res.lines) do
                local cr,cg,cb=rgb(s.color,"accent")
                local bounds=s.lo and (ctx.format(s.unit,s.lo).." – "..ctx.format(s.unit,s.hi)) or "–"
                text(v,x,y+(n-1)*lh,w,lh,(s.cumulative and "Σ " or "")..s.title.." · "..bounds,fsz(11),cr,cg,cb,"LEFT")
                local px,py
                for i=1,#rows do
                    local val=s.values[i]
                    if val then
                        local fraction=s.hi>s.lo and (val-s.lo)/(s.hi-s.lo) or 0.5
                        local dx=x+3+math.max(0,w-6)*(#rows==1 and 0.5 or (i-1)/(#rows-1))
                        local dy=bottom-(bottom-top)*fraction
                        if px then line(v,px,py,dx,dy,p.width or 2,cr,cg,cb) end
                        if not px and not s.values[i+1] then line(v,dx-1,dy,dx+1,dy,3,cr,cg,cb) end
                        px,py=dx,dy
                    else px,py=nil,nil end
                end
            end
            if rows[1] then
                text(v,x,bottom,w/2,lh,tostring(rows[1].key),fsz(10),r,g,b,"LEFT")
                if #rows>1 then text(v,x+w/2,bottom,w/2,lh,tostring(rows[#rows].key),fsz(10),r,g,b,"RIGHT") end
            end
        elseif p.type=="chart" then
            local res=ctx.results[index] or Q.run(p.query,ctx.range,ctx.scope)
            ctx.results[index]=res
            local rows=res.rows or {}
            local lo,hi
            for _,row in ipairs(rows) do
                local v=tonumber(row.value) or 0
                lo=lo and math.min(lo,v) or v; hi=hi and math.max(hi,v) or v
            end
            local cr,cg,cb=rgb(p.color,"accent")
            -- QA-089: title, value lines and the first and last entry, where the piece has room for them
            local page=ns.UI and ns.UI.Standalone
            if p.axis~=false and hi and w>=110 and h>=54 and page and page.ChartTitle then
                local size=math.min(fsz(10),12)
                local lh=size+3
                local low,high=math.min(lo,p.bars and 0 or lo),math.max(hi,p.bars and 0 or hi)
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
                if title~="" then text(v,x,y,w,lh,title,size,cr,cg,cb,"LEFT",true) end
                local function key(row) return ns.WorkspaceProvider.keyLabel(p.query.group,row.key,ns.Locale.lang(),p.query.source) end
                local px,pw=x+gutter,w-gutter
                text(v,px,y+h-lh,pw/2,lh,key(rows[1]),size,cr,cg,cb,"LEFT",true)
                if #rows>1 then text(v,px+pw/2,y+h-lh,pw/2,lh,key(rows[#rows]),size,cr,cg,cb,"RIGHT",true) end
                x,w,y,h=px,pw,y+head+1,h-head-lh-2
                for i,value in ipairs(ticks) do
                    local at=y+h-4-(h-8)*(high>low and (value-low)/(high-low) or 0.5)
                    labels[i]:ClearAllPoints()
                    labels[i]:SetPoint("TOPLEFT",v.layer,"TOPLEFT",x-gutter,-(at-lh/2))
                    labels[i]:SetSize(math.max(1,gutter-4),lh)
                    tex(v,x,at,w,1,cr,cg,cb,0.25)
                end
            end
            -- frame of the chart, then the line
            polyline(v,{{x,y},{x+w,y},{x+w,y+h},{x,y+h}},true,1,cr,cg,cb)
            if p.bars and hi then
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
        elseif p.type=="model" then
            V.figure(self,index,p,x,y,w,h,ctx)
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
                local rows,_,units,columns=Cv.tableRows(p,item,index,ctx.range,ctx.scope,ctx.defs)
                result={rows=rows,units=units or {},columns=columns}
                ctx.results[index]=result
            end
            local rows=result.rows
            local cols=result.columns or p.columns
            local head=(p.header or p.pivot) and 1 or 0
            local rowH,fit=rowPitch(h,#rows+head,fsz(12)+1,fsz(13)+4)
            rowH=math.min(rowH,fsz(13)+10)
            fit=math.max(0,fit-head)
            local cx,sideMax=columnPlaces(cols,x,w-(#rows>fit and 6 or 0),k,wheel)
            local offset=scroller(v,wheel,x,y,w,h,#rows,fit,again,sideMax)
            self.windows[index]={first=offset+1,rowH=rowH,top=head*rowH,cx=cx,h=h,w=w}
            local shown=math.min(#rows-offset,fit)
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
                    if cx[n] then text(v,cx[n][1]+3,top,cx[n][2]-6,rowH,title,fsz(12),r,g,b,"LEFT") end
                end
                top=top+rowH
                line(v,x,top,x+w,top,1.5,r,g,b)
            end
            for n=2,#cols do if cx[n] then line(v,cx[n][1],y,cx[n][1],top+shown*rowH,1,r,g,b) end end
            for i=offset+1,offset+shown do
                local row=rows[i]
                local ry=top+(i-1-offset)*rowH
                for n,c in ipairs(cols) do
                    local cxn,cw=0,0
                    if cx[n] then cxn,cw=cx[n][1],cx[n][2] end
                    if not cx[n] then -- scrolled out sideways
                    elseif c.show=="icon" then
                        -- item icon of the row (group item), like the sketch's bag icons
                        local side=math.min(rowH-4,cw-4)
                        local ask=C_Item and rawget(C_Item,"GetItemIconByID") or GetItemIcon
                        local icon=type(ask)=="function" and type(row.key)=="number" and ask(row.key) or nil
                        if icon and side>4 then
                            local t=tex(v,cxn+(cw-side)/2,ry+(rowH-side)/2,side,side)
                            t:SetTexture(icon); t:SetVertexColor(1,1,1,1)
                        end
                    elseif c.show=="key" then
                        text(v,cxn+3,ry,cw-6,rowH,ctx.label(p.query.group,row.key,p.query.source),fsz(12),r,g,b,"LEFT")
                    elseif c.show=="formula" then
                        local value=row.cells and row.cells[n]
                        text(v,cxn+3,ry,cw-6,rowH,value~=nil and ctx.format(ns.WorkspaceChange.unit(c.formula,result.units[n]),value) or "–",fsz(12),r,g,b,"RIGHT")
                    elseif c.show=="value" then
                        text(v,cxn+3,ry,cw-6,rowH,ctx.format(ns.WorkspaceChange.unit(p,Q.checkQuery(p.query) or "number"),row.value),fsz(12),r,g,b,"RIGHT")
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
                        local bt=button(v,bx,by,bw,bh,function()
                            Cv.nextToggle(item,index,p,row.key)
                            everywhere()
                        end)
                        polyline(v,roundOutline(bx,by,bw,bh,4),true,1.5,r,g,b)
                        local label=p.toggle.labels and p.toggle.labels[row.toggle] or ""
                        text(v,bx,by,bw,bh,label,math.max(8,fsz(12)-1),r,g,b,"CENTER")
                        bt.toggle=row.toggle
                        self.drawn[#self.drawn+1]={index=index,key=row.key,toggle=bt}
                    end
                end
            end
        end
    end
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
