local _,ns=...
-- Draws the layers of Workspace/MapLayers.lua on the map frame of a card, plus their legend. Only what lies in
-- or next to the visible part is drawn, with as much detail as the zoom can show.
local D={LEGEND_ROW=15,BARE=300}
ns.WorkspaceMapDraw=D

local DOT=10
local SIGN=18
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
-- the same for a drawn file (Media/Dot.tga, Media/Glow.tga), whose colour is a tint
local MEDIA="Interface\\AddOns\\OmniView\\Media\\"
local function ink(o,r,g,b,a)
    if o.cR==r and o.cG==g and o.cB==b and o.cA==a then return end
    o.cR,o.cG,o.cB,o.cA=r,g,b,a
    o:SetVertexColor(r,g,b,a)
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
    local strokes,dots,labels,tiles,icons,glows={},{},{},{},{},{}
    local fields={}
    local round,used=0,0
    local byPlace={}
    local styles={}
    -- a long way is dragged without its dark edge: half as many lines to move, the way itself stays the same
    local bare=false
    local legend
    local hitPoints={}
    -- R4-254: while the map is played back, what has a time comes to light in its order
    local timeline,marks,popping={},{},{}
    local shownWays,shownMarks,open=0,0,{}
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
            for _,entry in ipairs(layer.paths) do
                -- R4-249: on the map of Azeroth a way lies in its zone (at); the points themselves stay as they are
                local path,at=entry.src or entry,entry.at
                local ox,sx,oy,sy=0,1,0,1
                if at then ox,sx,oy,sy=at[1]*S,at[2]-at[1],at[3]*S,at[4]-at[3] end
                local own=tolerance/math.max(sx,sy)
                local a=path[1]
                if at and (ox+sx*S<x0 or ox>x1 or oy+sy*S<y0 or oy>y1) then a=nil end
                for k=2,a and #path or 0 do
                    local b=path[k]
                    if (b[4] or math.huge)>own or k==#path then
                        local ax,ay,bx,by=ox+a[1]*sx,oy+a[2]*sy,ox+b[1]*sx,oy+b[2]*sy
                        local left,right,top,bottom=ax,bx,ay,by
                        if left>right then left,right=right,left end
                        if top>bottom then top,bottom=bottom,top end
                        if right>=x0 and left<=x1 and bottom>=y0 and top<=y1 then
                            count=count+1
                            if right>=nx0 and left<=nx1 and bottom>=ny0 and top<=ny1 then
                                local n=#segments
                                segments[n+1],segments[n+2],segments[n+3],segments[n+4],segments[n+5],segments[n+6],segments[n+7]=ax,ay,bx,by,a,b,entry.value or false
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
        for i=1,#segments,7 do
            local ax,ay,bx,by=segments[i],segments[i+1],segments[i+2],segments[i+3]
            if c.keep(ax/S,ay/S) and c.keep(bx/S,by/S) then
                local r,g,bl,alpha=base[1],base[2],base[3],layer.alpha
                if layer.value then
                    local v=(segments[i+6] or layer.value)(segments[i+4],segments[i+5])
                    if v and low then r,g,bl=ns.WorkspaceMapLayers.ramp(high>low and (v-low)/(high-low) or 0.5)
                    else r,g,bl,alpha=0.6,0.6,0.6,alpha*0.6 end
                end
                local o
                if single then
                    local from,to=ax*131072+ay,bx*131072+by
                    o=byPlace[from]
                    while o and (o.to~=to or o.round==round) do o=o.follow end
                    if not o then local n=#late; late[n+1],late[n+2],late[n+3],late[n+4]=ax,ay,bx,by end
                else o=strokes[used+1] or newStroke(); o.from=nil end
                if o then
                    put(o,ax*w,-ay*h,bx*w,-by*h,thick,edge,r,g,bl,alpha)
                    if c.clock then o.t0,o.t1=segments[i+4][3] or 0,segments[i+5][3] or 0; timeline[#timeline+1]=o end
                end
            end
        end
        local free=1
        for i=1,#late,4 do
            local ax,ay,bx,by=late[i],late[i+1],late[i+2],late[i+3]
            while strokes[free] and strokes[free].round==round do free=free+1 end
            local o=strokes[free] or newStroke()
            o.from,o.to=ax*131072+ay,bx*131072+by
            put(o,ax*w,-ay*h,bx*w,-by*h,thick,edge,base[1],base[2],base[3],layer.alpha)
        end
    end

    -- QA-080: where the recording of one session breaks off and goes on elsewhere on this map. Both ends are
    -- marked and loose dots show which belong together; no way is drawn, because none was recorded.
    local function gaps(layer,c,nextDot)
        local S=ns.WorkspaceRoute.SCALE
        local count=0
        -- over all zones and many sessions the breaks would only be noise
        if #layer.paths>24 and layer.paths[1].at then return 0 end
        local date=date or os.date
        local x0,x1,y0,y1=near(c)
        for i=1,#layer.paths-1 do
            local before,after=layer.paths[i],layer.paths[i+1]
            local first,last=before.src or before,after.src or after
            local a,b=first[#first],last[1]
            if before.session and before.session==after.session and before.actor==after.actor and a and b and a[3] and b[3] and b[3]>=a[3] then
                local ax,ay,bx,by=a[1]/S,a[2]/S,b[1]/S,b[2]/S
                local p,q=before.at,after.at
                if p then ax,ay=p[1]+ax*(p[2]-p[1]),p[3]+ay*(p[4]-p[3]) end
                if q then bx,by=q[1]+bx*(q[2]-q[1]),q[3]+by*(q[4]-q[3]) end
                local seen=c.keep(ax,ay) and c.keep(bx,by)
                -- a journey across half the world is no way that is missing
                if p and (bx-ax)^2+(by-ay)^2>0.004 then seen=false end
                ax,ay,bx,by=ax*c.width,ay*c.height,bx*c.width,by*c.height
                local length=math.sqrt((bx-ax)^2+(by-ay)^2)
                if length>=14 and count<40 and seen then
                    count=count+1
                    local steps=math.max(1,math.min(14,math.floor(length/14)))
                    local tip={key=after,t("MAP_GAP"),t("MAP_GAP_TEXT",date("%H:%M:%S",a[3]),date("%H:%M:%S",b[3]))}
                    for k=0,steps do
                        local x,y=ax+(bx-ax)*k/steps,ay+(by-ay)*k/steps
                        local last=k==0 or k==steps
                        local seen=x>=x0 and x<=x1 and y>=y0 and y<=y1
                        for n=1,seen and 2 or 0 do
                            local dot=nextDot()
                            local side=(last and 5 or 2.5)+(n==1 and 2 or 0)
                            place(dot,"CENTER",map,x,y,side,side)
                            if n==1 then ink(dot,0,0,0,0.6*layer.alpha) else ink(dot,1,1,1,(last and 0.75 or 0.4)*layer.alpha) end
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

    -- R4-262: signs of different layers at the same place stand next to each other instead of on top of each other
    local seats={}
    local AROUND={{0,0},{1,0},{-1,0},{0,1},{0,-1},{0.8,0.8},{-0.8,0.8},{0.8,-0.8},{-0.8,-0.8}}
    local function seat(x,y,side)
        for _,d in ipairs(AROUND) do
            local px,py=x+d[1]*side*0.8,y+d[2]*side*0.8
            local col,row,free=math.floor(px/40),math.floor(py/40),true
            for i=col-1,col+1 do for j=row-1,row+1 do
                for _,o in ipairs(seats[i*1048576+j] or {}) do
                    local far=(o[3]+side)*0.36
                    if (o[1]-px)^2+(o[2]-py)^2<far*far then free=false end
                end
            end end
            if free then x,y=px,py; break end
        end
        local key=math.floor(x/40)*1048576+math.floor(y/40)
        seats[key]=seats[key] or {}
        table.insert(seats[key],{x,y,side})
        return x,y
    end
    local function points(layer,c,nextDot,nextLabel,nextIcon)
        local size=layer.layer.size or DOT
        local list=layer.points
        local each=layer.layer.display=="each" and #list<=ns.WorkspaceRoute.MAX_LINES
        local groups=ns.WorkspaceMapLayers.cluster(list,c.width,c.height,each and 2 or math.max(CLUSTER,size*1.8),c.clock~=nil)
        local rgb=layer.color
        local shownCount=0
        local x0,x1,y0,y1=near(c)
        for _,p in ipairs(groups) do
            local x,y=p.x*c.width,p.y*c.height
            if c.keep(p.x,p.y) and x>=x0 and x<=x1 and y>=y0 and y<=y1
                and shownCount<ns.WorkspaceRoute.MAX_LINES then
                shownCount=shownCount+1
                local big=each and size or math.min(30,size+5*math.log(p.n))
                -- R4-255: a drawn sign stands by itself, badge puts it on a coloured disc
                local sign=p.pic or layer.layer.icon
                if sign=="own" then sign=nil end
                local alone=sign and not layer.layer.badge and (layer.layer.badge==false or type(sign)=="table" or ns.WorkspaceLayout.SIGN[sign])
                if sign then big=math.max(big,layer.layer.size or SIGN); if alone and not each then big=math.min(40,big*1.15) end end
                if sign and not each then x,y=seat(x,y,big) end
                local mark=c.clock and {t=p.first or -math.huge,times=p.times,x=x,y=y}
                if mark then marks[#marks+1]=mark end
                for n=1,alone and 0 or 2 do
                    local dot=nextDot()
                    local side=n==1 and big+4 or big
                    place(dot,"CENTER",map,x,y,side,side)
                    if n==1 then ink(dot,0.03,0.03,0.05,0.85*layer.alpha) else ink(dot,rgb[1],rgb[2],rgb[3],layer.alpha) end
                    turn(dot,0)
                    show(dot)
                    if mark then mark[#mark+1]={dot,side} end
                end
                if sign then
                    local icon=nextIcon()
                    local tone=alone and layer.layer.color or false
                    if icon.symbol~=sign or icon.tone~=tone then
                        if type(sign)=="table" then ns.UI.Standalone.SetPicture(icon,sign) else ns.UI.Standalone.SetPartIcon(icon,sign,big<28) end
                        if tone then ns.UI.Standalone.TintIcon(icon,sign,rgb[1],rgb[2],rgb[3]) else ns.UI.Standalone.TintIcon(icon,sign) end
                        icon.symbol,icon.tone=sign,tone
                    end
                    local side=alone and big or big*0.86
                    place(icon,"CENTER",map,x,y,side,side)
                    icon:SetAlpha(layer.alpha)
                    show(icon)
                    if mark then mark[#mark+1]={icon,side} end
                end
                if not each and p.n>1 then
                    local text=nextLabel()
                    local labelY=sign and y+big/2+5 or y
                    place(text,"CENTER",map,x,labelY)
                    text.mapX,text.mapY,text.mapN=x,labelY,p.n
                    say(text,ns.Locale.number(p.n))
                    show(text)
                    if mark then mark.text=text end
                end
                hitPoints[#hitPoints+1]={x=x,y=y,r=math.max(7,big/2+2),point=p,layer=layer,mark=mark or nil}
            end
        end
    end

    -- R4-250: amounts as a soft field; numbers and the form "tiles" keep the grid
    local function soft(layer,c,nextGlow)
        local H=ns.WorkspaceHeat
        local whole=layer.sources or H.sources(layer.heat,layer.cells)
        local sources=whole
        if c.clock and layer.rows and not layer.mean then
            layer.played=layer.played or {}
            sources=H.upTo(layer.rows,c.clock,layer.played,layer.single)
        end
        local x0,x1,y0,y1=near(c)
        local spots,side=H.field(sources,{width=c.width,height=c.height,x0=x0,x1=x1,y0=y0,y1=y1,vw=c.vw,vh=c.vh},layer.mean,whole)
        for _,s in ipairs(spots) do
            if c.keep(s.x/c.width,s.y/c.height) then
                local glow=nextGlow()
                local r,g,b=H.color(s.f<0 and H.COLD or layer.ramp or H.PALETTES[1].colors,math.abs(s.f))
                place(glow,"CENTER",map,s.x,s.y,side,side)
                ink(glow,r,g,b,s.a*layer.alpha)
                show(glow)
            end
        end
    end
    local function cells(layer,c,nextTile,nextLabel,nextGlow)
        fields[#fields+1]=layer
        if layer.form~="tiles" and not layer.layer.numbers and layer.layer.form~="tiles" then return soft(layer,c,nextGlow) end
        local H=ns.WorkspaceHeat
        local n=layer.cells
        local x0,x1,y0,y1=near(c)
        for _,cell in ipairs(layer.sources or layer.heat) do
            local x,y,w,h
            if layer.sources then x,y,w,h=cell.left*c.width,cell.top*c.height,cell.w*c.width,cell.h*c.height; cell=cell.cell
            else w,h=c.width/n,c.height/n; x,y=cell.col*w,cell.row*h end
            if x+w>=x0 and x<=x1 and y+h>=y0 and y<=y1 and c.keep((x+w/2)/c.width,(y+h/2)/c.height) then
                local f=H.weight(cell.value,layer.max)
                local tile=nextTile()
                place(tile,"TOPLEFT",map,x,y,w,h)
                local r,g,b=H.color(cell.value<0 and H.COLD or layer.ramp or H.PALETTES[1].colors,f)
                tint(tile,r,g,b,(0.3+0.45*f)*layer.alpha)
                show(tile)
                if layer.layer.numbers and w>=26 and h>=12 then
                    local text=nextLabel()
                    place(text,"CENTER",map,x+w/2,y+h/2)
                    text.mapX,text.mapY,text.mapN=x+w/2,y+h/2,cell.value
                    say(text,format and format(layer.unit,cell.value) or ns.Locale.number(cell.value))
                    if format and ns.WorkspaceRoom.width(text)>w-2 then say(text,ns.WorkspaceRoom.short(layer.unit,cell.value)) end
                    show(text)
                end
            end
        end
    end

    function draw:draw(list,c)
        hitPoints={}
        fields={}
        seats={}
        self.size=c
        bare=c.dragging and (bare or used>D.BARE) or false
        round,used=round+1,0
        self.list=list
        for _,o in ipairs(timeline) do
            if o.veiled then o.veiled=nil; if o.on then o[2]:Show(); if o.dark then o[1]:Show() end end end
            if o.cutShort then o.cutShort=nil; o.bx,o.vx=nil,nil end
        end
        timeline,marks,popping,open={},{},{},{}
        shownWays,shownMarks=0,0
        local ways,single=0,true
        for _,layer in ipairs(list) do
            if layer.paths and not layer.off then ways=ways+1; single=single and not layer.value end
        end
        single=single and ways==1 and not c.clock
        local nextTile,endTiles=pool(tiles,function() return map:CreateTexture(nil,"ARTWORK",nil,2) end)
        local function file(name,layer,level)
            return function()
                local o=map:CreateTexture(nil,layer,nil,level)
                o:SetTexture(MEDIA..name)
                return o
            end
        end
        local nextGlow,endGlows=pool(glows,file("Glow.tga","ARTWORK",3))
        local nextDot,endDots=pool(dots,file("Dot.tga","OVERLAY",7))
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
            if layer.heat or layer.sources then cells(layer,c,nextTile,nextLabel,nextGlow) end
            if layer.paths and not c.clock then layer.gaps=gaps(layer,c,nextDot) end
            if layer.points then points(layer,c,nextDot,nextLabel,nextIcon) end
        end end
        endTiles(); endGlows(); endStrokes(); endDots(); endIcons(); endLabels()
        -- R4-190: numbers on the map are the part "mapTexts"
        if rawget(root,"ink") then for _,text in ipairs(drawn) do
            local inked=rawget(text,"partInked")
            root.ink("mapTexts",text,"meta")
            if inked and not rawget(text,"partInked") then text:SetTextColor(1,1,1) end
        end end
        -- the number of the larger group stays readable, one that would cover it is left out
        -- (WorkspaceMapView clears the texts in this order)
        for i,text in ipairs(drawn) do text.mapI=i end
        table.sort(drawn,function(a,b)
            local x,y=math.abs(tonumber(a.mapN) or 0),math.abs(tonumber(b.mapN) or 0)
            if x~=y then return x>y end
            return a.mapI<b.mapI
        end)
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
        self.nextField=function()
            local nextOne,done=pool(glows,file("Glow.tga","ARTWORK",3))
            for _,layer in ipairs(list) do
                if not layer.off and (layer.heat or layer.sources) and layer.form~="tiles" and layer.layer.form~="tiles" and not layer.layer.numbers then soft(layer,c,nextOne) end
            end
            done()
        end
        if c.clock then
            table.sort(timeline,function(a,b) return a.t0<b.t0 end)
            table.sort(marks,function(a,b) return a.t<b.t end)
            for _,o in ipairs(timeline) do o.veiled=true; o[2]:Hide(); if o.dark then o[1]:Hide() end end
            for _,m in ipairs(marks) do
                for _,part in ipairs(m) do part[1].on=false; part[1]:Hide() end
                if m.text then m.text.on=false; m.text:Hide() end
            end
            self:reveal(c.clock)
        end
    end

    -- Shows everything up to the time t. pace: seconds of the record per second of playing, nil when the slider is moved.
    local function stretch(o,f)
        -- put works with y downwards as negative numbers already
        local bx,by=o.ax+(o.tx-o.ax)*f,o.ay+(o.ty-o.ay)*f
        o[2]:SetEndPoint("TOPLEFT",map,bx,by)
        if o.dark then o[1]:SetEndPoint("TOPLEFT",map,bx,by) end
        o.cutShort=f<1 or nil
    end
    local function sized(m,k)
        for _,part in ipairs(m) do
            local side=part[2]*k
            part[1]:SetSize(side,side)
            part[1].atW,part[1].atH=nil,nil
        end
    end
    local function appear(m,on)
        for _,part in ipairs(m) do part[1].on=on; if on then part[1]:Show() else part[1]:Hide() end end
        if m.text then m.text.on=on; if on then m.text:Show() else m.text:Hide() end end
        m.shown=on
    end
    function draw:reveal(t,pace)
        local c=self.size
        if not c then return end
        c.clock=t
        -- back in time: everything later disappears again
        while shownWays>0 and timeline[shownWays].t0>t do
            local o=timeline[shownWays]
            o.veiled=true; o[2]:Hide(); if o.dark then o[1]:Hide() end
            shownWays=shownWays-1
        end
        while shownWays<#timeline and timeline[shownWays+1].t0<=t do
            shownWays=shownWays+1
            local o=timeline[shownWays]
            o.tx,o.ty=o.bx,o.by
            o.veiled=nil; o[2]:Show(); if o.dark then o[1]:Show() end
            open[#open+1]=o
        end
        for i=#open,1,-1 do
            local o=open[i]
            if o.veiled then table.remove(open,i)
            elseif t>=o.t1 then stretch(o,1); table.remove(open,i)
            else stretch(o,o.t1>o.t0 and (t-o.t0)/(o.t1-o.t0) or 1) end
        end
        -- a stretch that was finished may be open again after going back
        for i=shownWays,math.max(1,shownWays-60),-1 do
            local o=timeline[i]
            if o.t1>t and not o.cutShort then
                local listed=false
                for _,x in ipairs(open) do listed=listed or x==o end
                if not listed then open[#open+1]=o; stretch(o,o.t1>o.t0 and (t-o.t0)/(o.t1-o.t0) or 1) end
            end
        end
        while shownMarks>0 and marks[shownMarks].t>t do appear(marks[shownMarks],false); shownMarks=shownMarks-1 end
        while shownMarks<#marks and marks[shownMarks+1].t<=t do
            shownMarks=shownMarks+1
            local m=marks[shownMarks]
            appear(m,true)
            if pace then m.pop=0; popping[#popping+1]=m end
        end
        for i=1,shownMarks do
            local m=marks[i]
            local times=m.times
            if m.text and times then
                local a,b=0,#times
                while a<b do local k=math.ceil((a+b)/2); if times[k]<=t then a=k else b=k-1 end end
                if m.said~=a then m.said=a; m.text:SetText(a>1 and ns.Locale.number(a) or ""); m.text.said=nil end
            end
        end
        self.latest=marks[shownMarks]
        self.marksShown,self.waysShown=shownMarks,shownWays
        local now=GetTime and GetTime() or os.clock()
        local fields=false
        for _,layer in ipairs(self.list or {}) do fields=fields or not layer.off and layer.rows and not layer.mean end
        if fields and self.nextField and (not pace or now-(self.fieldAt or 0)>=0.15) then self.fieldAt=now; self.nextField() end
    end
    -- a new mark jumps out a little and settles
    function draw:animate(dt)
        for i=#popping,1,-1 do
            local m=popping[i]
            m.pop=m.pop+dt/0.35
            if m.pop>=1 or not m.shown then sized(m,1); table.remove(popping,i)
            else sized(m,1+0.9*(1-m.pop)*(1-m.pop)) end
        end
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
            if d<=h.r*h.r and not (h.mark and not h.mark.shown) and (not best or d<distance) then best,distance=h,d end
        end
        if not best then
            -- the amount of the place under the mouse
            for i=#fields,1,-1 do
                local layer=fields[i]
                local cell=ns.WorkspaceMapView.heatCell(layer,x/self.size.width,y/self.size.height)
                if cell and not layer.whole then
                    local out={key=cell,ns.WorkspaceMapLayers.label(layer.layer,ns.Locale.lang()),valueText(layer.unit or "count",cell.value)}
                    if layer.unit and layer.unit~="count" and cell.n then out[3]=t("HEAT_RECORDS",ns.Locale.number(cell.n)) end
                    return out
                end
            end
            return nil
        end
        if best.lines then return best.lines end
        local p,layer=best.point,best.layer
        if layer.plain then return {key=p,t("MAP_COUNT",ns.Locale.number(p.n))} end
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
        if not p.first then return out end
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
                row.icon=row:CreateTexture(nil,"OVERLAY"); row.icon:SetPoint("LEFT",row,"LEFT",5,0); row.icon:SetSize(14,14)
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
                    if layer.ramp then r,g,b=ns.WorkspaceHeat.color(layer.ramp,(n-1)/3)
                    elseif layer.value and layer.layer.value~="combat" then r,g,b=ns.WorkspaceMapLayers.ramp((n-1)/3)
                    elseif layer.layer.value=="combat" then r,g,b=ns.WorkspaceMapLayers.ramp(n>2 and 1 or 0) end
                    mark:SetColorTexture(r,g,b,layer.off and 0.25 or 1)
                end
                local sign=layer.layer.icon
                if sign=="own" then sign=nil; for _,p in ipairs(layer.points or {}) do sign=sign or p.pic end end
                for _,mark in ipairs(row.mark) do mark:SetShown(sign==nil) end
                row.icon:SetShown(sign~=nil)
                if sign then
                    if type(sign)=="table" then ns.UI.Standalone.SetPicture(row.icon,sign) else ns.UI.Standalone.SetPartIcon(row.icon,sign,true) end
                    if layer.layer.color and not layer.layer.badge then ns.UI.Standalone.TintIcon(row.icon,sign,layer.color[1],layer.color[2],layer.color[3],layer.off and 0.3 or 1)
                    else ns.UI.Standalone.TintIcon(row.icon,sign,nil,nil,nil,layer.off and 0.3 or 1) end
                end
                local text=ns.WorkspaceMapLayers.label(layer.layer,ns.Locale.lang())
                if layer.low and layer.layer.value~="combat" and layer.unit~="relative" then
                    text=text.."  "..valueText(layer.unit,layer.low).." – "..valueText(layer.unit,layer.high)
                end
                if (layer.heat or layer.sources) and layer.max and layer.max>0 then text=text.."  ≤ "..valueText(layer.unit,layer.max) end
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
