local _,ns=...
-- Draws the layers of Workspace/MapLayers.lua on the map frame of a card, plus their legend. Only what lies in
-- or next to the visible part is drawn, with as much detail as the zoom can show.
local D={LEGEND_ROW=15,BARE=300}
ns.WorkspaceMapDraw=D

local DOT=10
local CLUSTER=26

-- R4-172: every line on the map moves with it in every frame of a drag, so only the visible part plus this
-- edge is drawn; the map view draws the next part before the edge comes into sight.
function D.margin(side) return math.max(40,side*0.15) end
local function near(c)
    local mx,my=D.margin(c.vw),D.margin(c.vh)
    return -c.left-mx,-c.left+c.vw+mx,-c.top-my,-c.top+c.vh+my
end
-- Only what differs from the last drawing goes to the client (a refresh without changes costs nothing).
local function show(o) if o.on~=true then o.on=true; o:Show() end end
local function place(o,point,map,x,y,w,h)
    if o.atX==x and o.atY==y and o.atW==w and o.atH==h then return end
    o.atX,o.atY,o.atW,o.atH=x,y,w,h
    o:ClearAllPoints()
    o:SetPoint(point,map,"TOPLEFT",x,-y)
    if w then o:SetSize(w,h) end
end
local function tint(o,r,g,b,a)
    if o.cR==r and o.cG==g and o.cB==b and o.cA==a then return end
    o.cR,o.cG,o.cB,o.cA=r,g,b,a
    o:SetColorTexture(r,g,b,a)
end
local function turn(o,angle)
    if o.SetRotation and o.angle~=angle then o.angle=angle; o:SetRotation(angle) end
end
local function say(o,text)
    if o.said~=text then o.said=text; o:SetTextColor(1,1,1); o:SetText(text) end
end

-- c: {width,height} of the whole map in pixels, {vw,vh,left,top} the visible part, keep(x,y) inside a cut
function D.create(map,viewport,root,t,format)
    local draw={}
    local strokes,dots,labels,tiles,icons={},{},{},{},{}
    local round,used=0,0
    local byPlace={}
    local styles={}
    -- a long way is dragged without its dark edge: half as many lines to move, the way itself stays the same
    local bare=false
    local legend
    local hitPoints={}
    local function pool(list,make)
        local n=0
        return function()
            n=n+1
            local o=list[n]
            if not o then o=make(); list[n]=o end
            return o
        end,function() 
            for i=n+1,#list do
                local o=list[i]
                if o.on~=false then o.on=false; o:Hide() end
            end
        end
    end

    -- One stretch of way: the coloured line and a dark one below, which keeps the trail readable on the light
    -- map art (owner 13.12.2026).
    local function newStroke()
        local o={map:CreateLine(nil,"OVERLAY",nil,5),map:CreateLine(nil,"OVERLAY",nil,6)}
        strokes[#strokes+1]=o
        return o
    end
    -- an unused line lets go of the map, so that it no longer moves with it
    local function release(l)
        l:Hide()
        if l.ClearAllPoints then l:ClearAllPoints() end
    end
    local function put(o,ax,ay,bx,by,thick,edge,r,g,b,alpha)
        o.round=round
        used=used+1
        local under,line=o[1],o[2]
        if o.r~=r or o.g~=g or o.b~=b or o.alpha~=alpha then
            if o.alpha~=alpha then under:SetColorTexture(0,0,0,0.65*alpha) end
            line:SetColorTexture(r,g,b,alpha)
            o.r,o.g,o.b,o.alpha=r,g,b,alpha
        end
        if o.thick~=thick or o.edge~=edge then
            under:SetThickness(thick+edge); line:SetThickness(thick)
            o.thick,o.edge=thick,edge
        end
        if o.ax~=ax or o.ay~=ay then line:SetStartPoint("TOPLEFT",map,ax,ay); o.ax,o.ay=ax,ay end
        if o.bx~=bx or o.by~=by then line:SetEndPoint("TOPLEFT",map,bx,by); o.bx,o.by=bx,by end
        if not o.on then o.on=true; line:Show() end
        if bare then
            if o.dark then o.dark=false; release(under) end
        elseif not o.dark or o.ux~=ax or o.uy~=ay or o.vx~=bx or o.vy~=by then
            under:SetStartPoint("TOPLEFT",map,ax,ay)
            under:SetEndPoint("TOPLEFT",map,bx,by)
            o.ux,o.uy,o.vx,o.vy=ax,ay,bx,by
            if not o.dark then o.dark=true; under:Show() end
        end
    end
    local function endStrokes()
        for _,o in ipairs(strokes) do
            if o.round~=round and o.on then
                if o.dark then release(o[1]) end
                release(o[2])
                o.on,o.dark,o.ax,o.ay,o.bx,o.by,o.from=false,false,nil,nil,nil,nil,nil
            end
        end
    end

    -- single: the only way on this map and in one colour, so any free line may show any stretch
    local function paths(layer,c,index,single)
        local S=ns.WorkspaceRoute.SCALE
        local thick=(layer.layer and layer.layer.size) or c.thick
        local px=ns.WorkspaceMapView.pixel(map)
        local w,h=c.width/S,c.height/S
        -- detail and thickness follow the visible part plus half a view on each side, in map units
        local x0,x1=(-c.left-c.vw/2)/w,(-c.left+c.vw*1.5)/w
        local y0,y1=(-c.top-c.vh/2)/h,(-c.top+c.vh*1.5)/h
        local nx0,nx1,ny0,ny1=near(c)
        nx0,nx1,ny0,ny1=nx0/w,nx1/w,ny0/h,ny1/h
        local limit=ns.WorkspaceRoute.MAX_LINES
        local style=c.dragging and styles[index]
        local tolerance=style and style.tolerance or 0.6/math.max(w,h)
        local segments,count
        for _=1,12 do
            segments,count={},0
            for _,path in ipairs(layer.paths) do
                local a=path[1]
                for k=2,#path do
                    local b=path[k]
                    if (b[4] or math.huge)>tolerance or k==#path then
                        local left,right,top,bottom=a[1],b[1],a[2],b[2]
                        if left>right then left,right=right,left end
                        if top>bottom then top,bottom=bottom,top end
                        if right>=x0 and left<=x1 and bottom>=y0 and top<=y1 then
                            count=count+1
                            if right>=nx0 and left<=nx1 and bottom>=ny0 and top<=ny1 then
                                segments[#segments+1]=a; segments[#segments+1]=b
                            end
                        end
                        a=b
                    end
                end
                if not style and count>limit*1.5 then break end
            end
            if style or count<=limit then break end
            tolerance=tolerance*1.8
        end
        -- QA-080: many passes on top of each other stay apart when the line gets thinner (never below 2 px)
        if style then thick=style.thick
        elseif not (layer.layer and layer.layer.size) and count>300 then
            thick=math.max(2*px,thick*math.max(0.45,math.sqrt(300/count)))
        end
        styles[index]={tolerance=tolerance,thick=thick}
        local base,low,high,edge=layer.color,layer.low,layer.high,2*px
        local late={}
        for i=1,#segments,2 do
            local a,b=segments[i],segments[i+1]
            if c.keep(a[1]/S,a[2]/S) and c.keep(b[1]/S,b[2]/S) then
                local r,g,bl,alpha=base[1],base[2],base[3],layer.alpha
                if layer.value then
                    local v=layer.value(a,b)
                    if v and low then r,g,bl=ns.WorkspaceMapLayers.ramp(high>low and (v-low)/(high-low) or 0.5)
                    else r,g,bl,alpha=0.6,0.6,0.6,alpha*0.6 end
                end
                local o
                if single then
                    local from,to=a[1]*131072+a[2],b[1]*131072+b[2]
                    o=byPlace[from]
                    while o and (o.to~=to or o.round==round) do o=o.follow end
                    if not o then late[#late+1]=a; late[#late+1]=b end
                else o=strokes[used+1] or newStroke(); o.from=nil end
                if o then put(o,a[1]*w,-a[2]*h,b[1]*w,-b[2]*h,thick,edge,r,g,bl,alpha) end
            end
        end
        local free=1
        for i=1,#late,2 do
            local a,b=late[i],late[i+1]
            while strokes[free] and strokes[free].round==round do free=free+1 end
            local o=strokes[free] or newStroke()
            o.from,o.to=a[1]*131072+a[2],b[1]*131072+b[2]
            put(o,a[1]*w,-a[2]*h,b[1]*w,-b[2]*h,thick,edge,base[1],base[2],base[3],layer.alpha)
        end
    end

    -- QA-080: where the recording of one session breaks off and goes on elsewhere on this map. Both ends are
    -- marked and loose dots show which belong together; no way is drawn, because none was recorded.
    local function gaps(layer,c,nextDot)
        local S=ns.WorkspaceRoute.SCALE
        local count=0
        local date=date or os.date
        local x0,x1,y0,y1=near(c)
        for i=1,#layer.paths-1 do
            local before,after=layer.paths[i],layer.paths[i+1]
            local a,b=before[#before],after[1]
            if before.session and before.session==after.session and before.actor==after.actor and a and b and a[3] and b[3] and b[3]>=a[3] then
                local ax,ay,bx,by=a[1]/S*c.width,a[2]/S*c.height,b[1]/S*c.width,b[2]/S*c.height
                local length=math.sqrt((bx-ax)^2+(by-ay)^2)
                if length>=14 and count<40 and c.keep(a[1]/S,a[2]/S) and c.keep(b[1]/S,b[2]/S) then
                    count=count+1
                    local steps=math.max(1,math.min(14,math.floor(length/14)))
                    local tip={key=after,t("MAP_GAP"),t("MAP_GAP_TEXT",date("%H:%M:%S",a[3]),date("%H:%M:%S",b[3]))}
                    for k=0,steps do
                        local x,y=ax+(bx-ax)*k/steps,ay+(by-ay)*k/steps
                        local last=k==0 or k==steps
                        local seen=x>=x0 and x<=x1 and y>=y0 and y<=y1
                        for n=1,seen and 2 or 0 do
                            local dot=nextDot()
                            local side=(last and 7 or 3)+(n==1 and 2 or 0)
                            place(dot,"CENTER",map,x,y,side,side)
                            if n==1 then tint(dot,0,0,0,0.6*layer.alpha) else tint(dot,1,1,1,(last and 0.9 or 0.55)*layer.alpha) end
                            turn(dot,0)
                            show(dot)
                        end
                        if seen and (last or k%2==0) then hitPoints[#hitPoints+1]={x=x,y=y,r=last and 8 or 5,lines=tip} end
                    end
                end
            end
        end
        return count
    end

    local function points(layer,c,nextDot,nextLabel,nextIcon)
        local size=layer.layer.size or DOT
        local list=layer.points
        local each=layer.layer.display=="each" and #list<=ns.WorkspaceRoute.MAX_LINES
        local groups=ns.WorkspaceMapLayers.cluster(list,c.width,c.height,each and 2 or math.max(CLUSTER,size*1.8))
        local rgb=layer.color
        local shownCount=0
        local x0,x1,y0,y1=near(c)
        for _,p in ipairs(groups) do
            local x,y=p.x*c.width,p.y*c.height
            if c.keep(p.x,p.y) and x>=x0 and x<=x1 and y>=y0 and y<=y1
                and shownCount<ns.WorkspaceRoute.MAX_LINES then
                shownCount=shownCount+1
                local big=each and size or math.min(30,size+5*math.log(p.n))
                for n=1,2 do
                    local dot=nextDot()
                    local side=n==1 and big+2 or big
                    place(dot,"CENTER",map,x,y,side,side)
                    if n==1 then tint(dot,0,0,0,0.7*layer.alpha) else tint(dot,rgb[1],rgb[2],rgb[3],layer.alpha) end
                    turn(dot,math.pi/4)
                    show(dot)
                end
                if layer.layer.icon then
                    local icon=nextIcon()
                    if icon.symbol~=layer.layer.icon then
                        ns.UI.Standalone.SetPartIcon(icon,layer.layer.icon)
                        icon.symbol=layer.layer.icon
                    end
                    place(icon,"CENTER",map,x,y,big,big)
                    icon:SetAlpha(layer.alpha)
                    show(icon)
                end
                if not each and p.n>1 then
                    local text=nextLabel()
                    local labelY=layer.layer.icon and y+big/2+7 or y
                    place(text,"CENTER",map,x,labelY)
                    text.mapX,text.mapY=x,labelY
                    say(text,ns.Locale.number(p.n))
                    show(text)
                end
                hitPoints[#hitPoints+1]={x=x,y=y,r=math.max(7,big/2+2),point=p,layer=layer}
            end
        end
    end

    local function cells(layer,c,nextTile,nextLabel)
        local n,rgb=layer.cells,layer.color
        local w,h=c.width/n,c.height/n
        local x0,x1,y0,y1=near(c)
        for _,cell in ipairs(layer.heat) do
            local x,y=cell.col*w,cell.row*h
            if x+w>=x0 and x<=x1 and y+h>=y0 and y<=y1 and c.keep((cell.col+0.5)/n,(cell.row+0.5)/n) then
                local f=layer.max>0 and math.sqrt(math.abs(cell.value)/layer.max) or 0
                local tile=nextTile()
                place(tile,"TOPLEFT",map,cell.col*w,cell.row*h,w,h)
                if cell.value<0 then tint(tile,0.18,0.6,1,(0.2+0.6*f)*layer.alpha)
                else tint(tile,rgb[1],rgb[2],rgb[3],(0.2+0.6*f)*layer.alpha) end
                show(tile)
                if layer.layer.numbers and w>=26 and h>=12 then
                    local text=nextLabel()
                    place(text,"CENTER",map,(cell.col+0.5)*w,(cell.row+0.5)*h)
                    text.mapX,text.mapY=(cell.col+0.5)*w,(cell.row+0.5)*h
                    say(text,format and format(layer.unit,cell.value) or ns.Locale.number(cell.value))
                    if format and ns.WorkspaceRoom.width(text)>w-2 then say(text,ns.WorkspaceRoom.short(layer.unit,cell.value)) end
                    show(text)
                end
            end
        end
    end

    function draw:draw(list,c)
        hitPoints={}
        bare=c.dragging and (bare or used>D.BARE) or false
        round,used=round+1,0
        local ways,single=0,true
        for _,layer in ipairs(list) do
            if layer.paths and not layer.off then ways=ways+1; single=single and not layer.value end
        end
        single=single and ways==1
        local nextTile,endTiles=pool(tiles,function() return map:CreateTexture(nil,"ARTWORK",nil,2) end)
        local nextDot,endDots=pool(dots,function() return map:CreateTexture(nil,"OVERLAY",nil,7) end)
        local nextIcon,endIcons=pool(icons,function() return map:CreateTexture(nil,"OVERLAY",nil,7) end)
        local drawn={}
        local takeLabel,endLabels=pool(labels,function()
            local text=ns.WorkspaceChrome.text(map,"meta","text")
            text:SetWordWrap(false)
            text:SetShadowColor(0,0,0,1); text:SetShadowOffset(1,-1)
            return text
        end)
        local function nextLabel() local text=takeLabel(); drawn[#drawn+1]=text; return text end
        for i,layer in ipairs(list) do if not layer.off then
            if layer.paths then paths(layer,c,i,single) end
            if layer.heat then cells(layer,c,nextTile,nextLabel) end
            if layer.paths then layer.gaps=gaps(layer,c,nextDot) end
            if layer.points then points(layer,c,nextDot,nextLabel,nextIcon) end
        end end
        endTiles(); endStrokes(); endDots(); endIcons(); endLabels()
        -- R4-190: numbers on the map are the part "mapTexts"
        if rawget(root,"ink") then for _,text in ipairs(drawn) do
            local inked=rawget(text,"partInked")
            root.ink("mapTexts",text,"meta")
            if inked and not rawget(text,"partInked") then text:SetTextColor(1,1,1) end
        end end
        -- where each line lies now, so that it can stay there in the next drawing
        byPlace={}
        if single then
            for _,o in ipairs(strokes) do
                if o.round==round and o.from then o.follow=byPlace[o.from]; byPlace[o.from]=o end
            end
        end
        self.lineCount=used
        self.texts=drawn
        self.hits=hitPoints
    end

    local function valueText(unit,v)
        if not v then return "–" end
        if unit=="speed" then return string.format("%d %%",math.floor(v+0.5)) end
        if unit=="relative" then return "" end
        local base=unit:match("^(.-)/h$")
        if base and not ns.WorkspaceSpec.UNITS[unit] then return (format and format(base,v) or ns.Locale.number(v)).."/h" end
        return format and format(unit,v) or ns.Locale.number(v)
    end

    -- Tooltip lines under the mouse (map pixels), or nil
    function draw:tip(x,y)
        local best,distance
        for _,h in ipairs(hitPoints) do
            local d=(h.x-x)^2+(h.y-y)^2
            if d<=h.r*h.r and (not best or d<distance) then best,distance=h,d end
        end
        if not best then return nil end
        if best.lines then return best.lines end
        local p,layer=best.point,best.layer
        local out={key=p,ns.WorkspaceMapLayers.label(layer.layer,ns.Locale.lang())}
        table.sort(p.names,function(a,b) return a[2]>b[2] or a[2]==b[2] and tostring(a[1])<tostring(b[1]) end)
        for i=1,math.min(5,#p.names) do
            local e=p.names[i]
            out[#out+1]=p.n>1 and tostring(e[1]).." × "..ns.Locale.number(e[2]) or tostring(e[1])
        end
        if #p.names>5 then out[#out+1]=t("MAP_MORE",#p.names-5) end
        if layer.unit and layer.unit~="count" and p.v~=0 then out[#out+1]=valueText(layer.unit,p.v) end
        local date=date or os.date
        local shape=ns.Locale.lang()=="de" and "%d.%m.%Y %H:%M" or "%Y-%m-%d %H:%M"
        local a,b=date(shape,p.first),date(shape,p.last)
        out[#out+1]=p.n>1 and t("MAP_RECORDS",ns.Locale.number(p.n))..(a~=b and " · "..a.." – "..b or " · "..a) or a
        return out
    end

    -- One row per layer: colour, name, for coloured paths the value span. A click switches the layer.
    function draw:legend(list,w,h,top,toggle)
        local room=math.floor((h-(top or 0)-8)/D.LEGEND_ROW/2)
        if not list or w<150 or room<1 then if legend then legend:Hide() end return end
        if not legend then
            legend=CreateFrame("Frame",nil,root)
            legend.bg=legend:CreateTexture(nil,"BACKGROUND")
            legend.bg:SetAllPoints(legend)
            legend.bg:SetColorTexture(0,0,0,0.55)
            legend.rows={}
            draw.legendFrame=legend
        end
        if legend.SetFrameLevel and viewport.GetFrameLevel then legend:SetFrameLevel(viewport:GetFrameLevel()+6) end
        local widest=0
        for i,layer in ipairs(list) do
            local row=legend.rows[i]
            if not row and i<=room then
                row=CreateFrame("Button",nil,legend)
                row:SetHeight(D.LEGEND_ROW)
                row.mark={}
                for n=1,4 do
                    row.mark[n]=row:CreateTexture(nil,"ARTWORK")
                    row.mark[n]:SetPoint("LEFT",row,"LEFT",4+(n-1)*4,0)
                    row.mark[n]:SetSize(4,8)
                end
                row.text=ns.WorkspaceChrome.text(row,"meta","text")
                row.text:SetPoint("LEFT",row,"LEFT",25,0)
                row.text:SetWordWrap(false)
                row:SetScript("OnClick",function(self) self.toggle(self.index,not self.off) end)
                ns.Theme.SetTip(row,function() return t(row.off and "MAP_LAYER_ON" or "MAP_LAYER_OFF") end,"ANCHOR_TOP")
                legend.rows[i]=row
            end
            if row then
                row:SetShown(i<=room)
                row.index,row.off,row.toggle=layer.index,layer.off,toggle
                row:SetPoint("TOPLEFT",legend,"TOPLEFT",0,-2-(i-1)*D.LEGEND_ROW)
                for n,mark in ipairs(row.mark) do
                    local r,g,b=layer.color[1],layer.color[2],layer.color[3]
                    if layer.value and layer.layer.value~="combat" then r,g,b=ns.WorkspaceMapLayers.ramp((n-1)/3)
                    elseif layer.layer.value=="combat" then r,g,b=ns.WorkspaceMapLayers.ramp(n>2 and 1 or 0) end
                    mark:SetColorTexture(r,g,b,layer.off and 0.25 or 1)
                end
                local text=ns.WorkspaceMapLayers.label(layer.layer,ns.Locale.lang())
                if layer.low and layer.layer.value~="combat" and layer.unit~="relative" then
                    text=text.."  "..valueText(layer.unit,layer.low).." – "..valueText(layer.unit,layer.high)
                end
                if layer.heat and layer.max and layer.max>0 then text=text.."  ≤ "..valueText(layer.unit,layer.max) end
                if layer.busy then text=text.." · "..ns.UI.Standalone.IndexingText() end
                row.text:SetTextColor(ns.Theme.Color(layer.off and "muted" or "text"))
                row.text:SetText(text)
                widest=math.max(widest,(row.text.GetStringWidth and row.text:GetStringWidth() or 100)+32)
            end
        end
        for i=#list+1,#legend.rows do legend.rows[i]:Hide() end
        local width=math.min(w-8,widest)
        for _,row in ipairs(legend.rows) do row:SetWidth(width); row.text:SetWidth(width-28) end
        legend:ClearAllPoints()
        legend:SetPoint("BOTTOMLEFT",root,"BOTTOMLEFT",4,4)
        legend:SetSize(width,math.min(room,#list)*D.LEGEND_ROW+4)
        legend:Show()
    end
    function draw:hideLegend() if legend then legend:Hide() end end
    return draw
end
