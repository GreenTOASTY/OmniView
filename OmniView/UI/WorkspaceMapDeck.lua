local _,ns=...
-- R4-253/R4-254: what stands around a map. On the left the menu of its views (Workspace/MapViews.lua): one click shows
-- something else on the same map. Below it the time line: play, pause, drag, and everything on the map comes to light in
-- the order in which it happened, with the hero walking along (Workspace/Playback.lua). Both only change what this
-- element shows; nothing is recorded or triggered.
local S,L,Spec=ns.UI.Standalone,ns.Locale,ns.WorkspaceSpec
local D={NEAR=6,MENU=172,MENU_MAX=300,BAR=38,ROW=20,WIDE=390,FOLD=24}
ns.WorkspaceMapDeck=D
local MEDIA="Interface\\AddOns\\OmniView\\Media\\"
local TEXT={
    de={DECK_MENU="Anzeige wählen",DECK_FOLD="Menü einklappen",DECK_OPEN="Menü aufklappen",DECK_ADD="Klick: nur dies zeigen\nKlick auf das Plus oder Strg+Klick: zusätzlich zeigen",DECK_PLUS="Zusätzlich zeigen",DECK_MINUS="Nicht mehr zeigen",
        DECK_PERIOD="Zeitraum: %s",DECK_page="wie die Seite",DECK_own="eigener",DECK_today="heute",DECK_week="7 Tage",DECK_days30="30 Tage",DECK_all="alles",TIP_DECK_PERIOD="Aus welcher Zeit die Karte etwas zeigt.",
        DECK_FORM="Orte als: %s",DECK_FORM_auto="Automatisch",DECK_FORM_heat="Farbfläche",DECK_FORM_points="Symbole",
        TIP_DECK_FORM="Wie Orte auf der Karte aussehen.\nAutomatisch: Jede Anzeige nimmt, was zu ihr passt.\nFarbfläche: Je mehr an einem Ort war, desto kräftiger die Farbe.\nSymbole: Jeder Ort bekommt ein Zeichen.",
        DECK_PLAY="Abspielen: Alles erscheint in der Reihenfolge, in der es passiert ist",DECK_PAUSE="Anhalten",DECK_SPEED="Tempo beim Abspielen",DECK_FOLLOW="Die Karte folgt deinem Weg",DECK_NOFOLLOW="Die Karte bleibt stehen",
        DECK_SLIDE="Ziehen, um einen Zeitpunkt zu wählen. Die Säulen zeigen, wann viel passiert ist.",DECK_EMPTY="Noch nichts mit Zeit und Ort",DECK_WHOLE="%s bis %s",
        MAP_VIEWS="Umschaltmenü",MAP_START="Karte beginnt mit",MAP_START_zone="Gebiet",MAP_START_world="Ganz Azeroth",TIP_MAP_START="Wo die Karte aufgeht. Bewegen und zoomen kannst du sie danach frei.",TIP_MAP_VIEWS="Eine Karte für alles: links steht ein Menü, mit dem du zwischen vielen Anzeigen wechselst.",MAP_VIEWS_MAKE="Umschaltmenü einbauen",MAP_VIEWS_ALL="Alle fertigen Anzeigen aufnehmen",
        MAP_VIEWS_READY="Fertige Anzeigen",MAP_VIEWS_EDIT="Ebenen dieser Anzeige …",MAP_VIEWS_NEW="Eigene Anzeige anlegen",MAP_VIEWS_NAME="Diese Anzeige umbenennen",MAP_VIEWS_ICON="Symbol dieser Anzeige",MAP_VIEWS_REMOVE="Diese Anzeige entfernen",MAP_VIEWS_OWN="Eigene Anzeige",MAP_VIEWS_MINE="Eigene",MAP_VIEWS_OFF="Umschaltmenü entfernen",
        MAP_TIMELINE="Zeitleiste zum Abspielen",TIP_MAP_TIMELINE="Unter der Karte steht ein Zeitschieber. Weg, Kills, Beute und alles andere erscheinen in ihrer Reihenfolge."},
    en={DECK_MENU="Choose what to show",DECK_FOLD="Fold the menu",DECK_OPEN="Open the menu",DECK_ADD="Click: show only this\nClick the plus or Ctrl+click: show it as well",DECK_PLUS="Show as well",DECK_MINUS="No longer show",
        DECK_PERIOD="Period: %s",DECK_page="as the page",DECK_own="own",DECK_today="today",DECK_week="7 days",DECK_days30="30 days",DECK_all="everything",TIP_DECK_PERIOD="From which time the map shows something.",
        DECK_FORM="Places as: %s",DECK_FORM_auto="automatic",DECK_FORM_heat="coloured area",DECK_FORM_points="symbols",
        TIP_DECK_FORM="How places look on the map.\nAutomatic: every view takes what suits it.\nColoured area: the more happened at a place, the stronger the colour.\nSymbols: every place gets a sign.",
        DECK_PLAY="Play: everything appears in the order in which it happened",DECK_PAUSE="Pause",DECK_SPEED="Speed of playing",DECK_FOLLOW="The map follows your way",DECK_NOFOLLOW="The map stays where it is",
        DECK_SLIDE="Drag to choose a moment. The columns show when much happened.",DECK_EMPTY="Nothing with a time and a place yet",DECK_WHOLE="%s to %s",
        MAP_VIEWS="Switch menu",MAP_START="Map starts with",MAP_START_zone="Zone",MAP_START_world="All of Azeroth",TIP_MAP_START="Where the map opens. After that you can move and zoom it freely.",TIP_MAP_VIEWS="One map for everything: a menu on the left switches between many views.",MAP_VIEWS_MAKE="Add a switch menu",MAP_VIEWS_ALL="Add all ready views",
        MAP_VIEWS_READY="Ready views",MAP_VIEWS_EDIT="Layers of this view …",MAP_VIEWS_NEW="Create an own view",MAP_VIEWS_NAME="Rename this view",MAP_VIEWS_ICON="Symbol of this view",MAP_VIEWS_REMOVE="Remove this view",MAP_VIEWS_OWN="Own view",MAP_VIEWS_MINE="Own",MAP_VIEWS_OFF="Remove the switch menu",
        MAP_TIMELINE="Time line for playing",TIP_MAP_TIMELINE="A time slider stands below the map. Way, kills, loot and everything else appear in their order."},
}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do L.TEXT[lang][k]=v end end
local function T(key,...) return L.get(key,...) end
local function V() return ns.WorkspaceMapViews end
local function show(item) item.mapShow=type(item.mapShow)=="table" and item.mapShow or {}; return item.mapShow end

-- elements whose single records are wanted for playing (only after the first touch of the time line)
local wanted=setmetatable({},{__mode="k"})
function D.wants(item) return type(item)=="table" and wanted[item] or false end

local function solid(parent,layer,r,g,b,a)
    local t=parent:CreateTexture(nil,layer or "BACKGROUND")
    t:SetColorTexture(r,g,b,a)
    return t
end
local function picture(button,file,size)
    local t=button:CreateTexture(nil,"OVERLAY")
    t:SetTexture(MEDIA..file); t:SetSize(size,size); t:SetPoint("CENTER")
    button.sign=t
    return t
end

-- The menu ------------------------------------------------------------------------------------------------------------
local function lines(def)
    local out,groups,order={},{},{}
    for i,v in ipairs(def.mapViews) do
        local e=V().entry(v,L.lang())
        if e then
            local name=e.group or T("MAP_VIEWS_MINE")
            if not groups[name] then groups[name]={}; order[#order+1]=name end
            table.insert(groups[name],{n=i,title=e.title,icon=e.icon})
        end
    end
    for _,name in ipairs(order) do
        if #order>1 then out[#out+1]={head=name} end
        for _,e in ipairs(groups[name]) do out[#out+1]=e end
    end
    return out
end
D.lines=lines

local PERIODS={"page","today","week","days30","all"}
local FORMS={"auto","heat","points"}
local function periodOf(deck) return deck.item.range or deck.def.range and "own" or "page" end
local function formOf(deck) return type(deck.item.mapShow)=="table" and deck.item.mapShow.form or "auto" end
local function periodText(deck)
    local id=periodOf(deck)
    local known=type(id)=="string" and rawget(L.TEXT.de,"DECK_"..id)
    return T("DECK_PERIOD",known and T("DECK_"..id) or S.RangeLabel(id))
end
-- one line that says what is set; a click lists the choices with full names
local function choice(m,entries,tip)
    local b
    b=ns.Theme.CreateButton(m,"",40,20,"ghost",function() S.BoardPopup(b,entries()) end)
    ns.Theme.SetTip(b,function() return L.tip(tip) end,"ANCHOR_TOP")
    return b
end
local function createMenu(deck)
    local m=CreateFrame("Frame",nil,deck.host)
    m.bg=solid(m,"BACKGROUND",0.035,0.04,0.055,0.94); m.bg:SetAllPoints(m)
    m.edge=solid(m,"BORDER",1,1,1,0.07); m.edge:SetWidth(1); m.edge:SetPoint("TOPRIGHT"); m.edge:SetPoint("BOTTOMRIGHT")
    m.rows,m.first={},0
    m:EnableMouse(true)
    m:SetScript("OnMouseUp",function(_,button) if button=="RightButton" and S.OpenItemMenu then S.OpenItemMenu(rawget(deck.card,"owner") or deck.card) end end)
    m.title=ns.WorkspaceChrome.text(m,"small","text")
    m.title:SetPoint("TOPLEFT",29,-7); m.title:SetWordWrap(false)
    if m.EnableMouseWheel then
        m:EnableMouseWheel(true)
        m:SetScript("OnMouseWheel",function(_,delta) m.first=math.max(0,m.first-delta*2); deck:paintMenu() end)
    end
    m.thumb=solid(m,"OVERLAY",1,1,1,0.22)
    m.period=choice(m,function()
        local out={}
        for _,key in ipairs(PERIODS) do
            out[#out+1]={(periodOf(deck)==key and "» " or "   ")..T("DECK_"..key),function() deck.item.range=key~="page" and key or nil; S.RefreshBehavior() end}
        end
        return out
    end,"DECK_PERIOD")
    m.form=choice(m,function()
        local out={}
        for _,key in ipairs(FORMS) do
            out[#out+1]={(formOf(deck)==key and "» " or "   ")..T("DECK_FORM_"..key),function() show(deck.item).form=key~="auto" and key or nil; S.RefreshBehavior() end}
        end
        return out
    end,"DECK_FORM")
    return m
end
local function rowOf(deck,i)
    local m=deck.menu
    local row=m.rows[i]
    if row then return row end
    row=CreateFrame("Button",nil,m)
    row:SetHeight(D.ROW)
    row.bg=solid(row,"BACKGROUND",1,1,1,0.08); row.bg:SetPoint("TOPLEFT",3,0); row.bg:SetPoint("BOTTOMRIGHT",-3,0)
    row.mark=solid(row,"ARTWORK",1,0.8,0.25,1); row.mark:SetPoint("TOPLEFT",3,-2); row.mark:SetSize(3,D.ROW-4)
    row.icon=row:CreateTexture(nil,"ARTWORK"); row.icon:SetSize(16,16); row.icon:SetPoint("LEFT",10,0)
    row.text=ns.WorkspaceChrome.text(row,"small","text")
    row.text:SetJustifyH("LEFT"); row.text:SetWordWrap(false)
    row.plus=CreateFrame("Button",nil,row)
    row.plus:SetSize(18,D.ROW); row.plus:SetPoint("RIGHT",-6,0)
    picture(row.plus,"Plus.tga",10)
    local function choose(add) if row.n and V().pick(deck.def,deck.item,row.n,add) then deck:choice() end end
    row:SetScript("OnClick",function(_,button)
        if button=="RightButton" then if S.OpenItemMenu then S.OpenItemMenu(rawget(deck.card,"owner") or deck.card) end return end
        choose(IsControlKeyDown and IsControlKeyDown() or false)
    end)
    row.plus:SetScript("OnClick",function() choose(true) end)
    if row.RegisterForClicks then row:RegisterForClicks("LeftButtonUp","RightButtonUp") end
    row:SetScript("OnEnter",function(self) self.over=true; self:Paint() end)
    row:SetScript("OnLeave",function(self) self.over=nil; self:Paint() end)
    ns.Theme.SetTip(row.plus,function() return T(row.on and "DECK_MINUS" or "DECK_PLUS") end)
    ns.Theme.SetTip(row,function() return row.n and row.title.."\n"..T("DECK_ADD") or nil end)
    function row:Paint()
        local on,over=rawget(self,"on"),rawget(self,"over")
        self.bg:SetShown(self.n~=nil and (on or over) and true or false)
        self.bg:SetColorTexture(1,1,1,on and 0.13 or 0.06)
        self.mark:SetShown(on and true or false)
        self.plus:SetShown(self.n~=nil and (on or over) and true or false)
        self.plus.sign:SetVertexColor(1,1,1,on and 0.9 or 0.5)
        if self.plus.sign.SetRotation then self.plus.sign:SetRotation(on and math.pi/4 or 0) end
    end
    m.rows[i]=row
    return row
end

local function paintMenu(deck)
    local m,def,item,h=deck.menu,deck.def,deck.item,deck.h
    local list=lines(def)
    local on={}
    for _,n in ipairs(V().selected(def,item)) do on[n]=true end
    local W=deck.menuW
    m.title:SetText(T("DECK_MENU")); m.title:SetWidth(W-36)
    local foot=h>=200 and 54 or 0
    local room=math.max(1,math.floor((h-28-foot)/D.ROW))
    m.first=math.max(0,math.min(#list-room,m.first))
    local ar,ag,ab=ns.Theme.Color("accent")
    for i=1,math.max(room,#m.rows) do
        local e=i<=room and list[i+m.first]
        local row=(e or m.rows[i]) and rowOf(deck,i)
        if row then
            row:SetShown(e and true or false)
            if e then
                row:ClearAllPoints(); row:SetPoint("TOPLEFT",0,-26-(i-1)*D.ROW); row:SetWidth(W-1)
                row.n,row.on,row.title=e.n,e.n and on[e.n] or nil,e.title
                row.mark:SetColorTexture(ar,ag,ab,1)
                row.text:ClearAllPoints()
                if e.head then
                    row.icon:Hide()
                    row.text:SetPoint("BOTTOMLEFT",9,3); row.text:SetWidth(W-20)
                    row.text:SetText(e.head); row.text:SetTextColor(ar,ag,ab)
                else
                    S.SetPartIcon(row.icon,e.icon or "pin",true); S.TintIcon(row.icon,e.icon or "pin"); row.icon:Show()
                    row.text:SetPoint("LEFT",31,0); row.text:SetWidth(W-58)
                    row.text:SetText(e.title); row.text:SetTextColor(ns.Theme.Color(on[e.n] and "text" or "muted"))
                end
                row:Paint()
            end
        end
    end
    local more=#list>room
    m.thumb:SetShown(more)
    if more then
        local track=room*D.ROW
        m.thumb:ClearAllPoints()
        m.thumb:SetPoint("TOPRIGHT",-2,-26-track*m.first/#list); m.thumb:SetSize(2,track*room/#list)
    end
    for n,b in ipairs({m.period,m.form}) do
        b:SetShown(foot>0)
        b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT",5,n==1 and 27 or 5); b:SetSize(W-11,20)
        b:SetLabel((n==1 and periodText(deck) or T("DECK_FORM",T("DECK_FORM_"..formOf(deck)))).."  ›")
        b.ink={ns.Theme.Color("text")}
        if b.paint then b:paint(false) end
        b.label:ClearAllPoints(); b.label:SetPoint("LEFT",4,0)
    end
    m.rule=rawget(m,"rule") or solid(m,"BORDER",1,1,1,0.07)
    m.rule:ClearAllPoints(); m.rule:SetPoint("BOTTOMLEFT",6,50); m.rule:SetSize(W-13,1); m.rule:SetShown(foot>0)
end
-- as wide as its longest line needs, so that no name is cut off
local function menuWidth(deck)
    local def=deck.def
    local key=L.lang()..tostring(def.mapViews)..#def.mapViews..tostring(periodOf(deck))..formOf(deck)
    if deck.menuKey==key then return deck.menuW end
    local m=deck.menu or createMenu(deck)
    deck.menu=m
    local ask=rawget(m,"ask")
    if not ask then ask=ns.WorkspaceChrome.text(m,"small","text"); ask:Hide(); m.ask=ask end
    local function long(text) ask:SetText(text); return ns.WorkspaceRoom.width(ask) end
    local most=long(T("DECK_MENU"))+38
    for _,e in ipairs(lines(def)) do most=math.max(most,long(e.head or e.title)+(e.head and 22 or 60)) end
    most=math.max(most,long(periodText(deck).."  ›")+24)
    for _,form in ipairs(FORMS) do most=math.max(most,long(T("DECK_FORM",T("DECK_FORM_"..form)).."  ›")+24) end
    deck.menuKey,deck.menuW=key,math.max(D.MENU,math.min(D.MENU_MAX,math.ceil(most)))
    return deck.menuW
end

-- The time line -------------------------------------------------------------------------------------------------------
local SPEEDS={0.5,1,2,4}
local BINS=72
local function createBar(deck)
    local b=CreateFrame("Frame",nil,deck.host)
    b.bg=solid(b,"BACKGROUND",0.035,0.04,0.055,0.94); b.bg:SetAllPoints(b)
    b.edge=solid(b,"BORDER",1,1,1,0.07); b.edge:SetHeight(1); b.edge:SetPoint("TOPLEFT"); b.edge:SetPoint("TOPRIGHT")
    b.play=ns.Theme.CreateButton(b,"",28,26,"default",function() deck:toggle() end)
    b.play:SetPoint("LEFT",6,0)
    picture(b.play,"Play.tga",14)
    ns.Theme.SetTip(b.play,function() return T(deck.playing and "DECK_PAUSE" or "DECK_PLAY") end,"ANCHOR_TOP")
    b.speed=ns.Theme.CreateButton(b,"1×",34,20,"ghost",function()
        local now=(deck.item.mapShow or {}).speed or 1
        local at=2
        for i,v in ipairs(SPEEDS) do if v==now then at=i end end
        show(deck.item).speed=SPEEDS[at%#SPEEDS+1]
        deck:paintBar()
    end)
    ns.Theme.SetTip(b.speed,function() return T("DECK_SPEED") end,"ANCHOR_TOP")
    b.aim=ns.Theme.CreateButton(b,"",22,20,"ghost",function()
        local s=show(deck.item)
        s.follow=s.follow==false
        deck:paintBar()
    end)
    picture(b.aim,"Aim.tga",14)
    ns.Theme.SetTip(b.aim,function() return T((deck.item.mapShow or {}).follow==false and "DECK_NOFOLLOW" or "DECK_FOLLOW") end,"ANCHOR_TOP")
    b.time=ns.WorkspaceChrome.text(b,"meta","text"); b.time:SetWordWrap(false); b.time:SetJustifyH("LEFT")
    b.track=CreateFrame("Button",nil,b)
    b.track.line=solid(b.track,"BACKGROUND",1,1,1,0.14); b.track.line:SetPoint("LEFT"); b.track.line:SetPoint("RIGHT"); b.track.line:SetHeight(3)
    b.track.done=solid(b.track,"BORDER",1,0.8,0.25,1); b.track.done:SetPoint("LEFT"); b.track.done:SetHeight(3)
    b.track.bins={}
    b.track.knob=b.track:CreateTexture(nil,"OVERLAY"); b.track.knob:SetTexture(MEDIA.."Dot.tga"); b.track.knob:SetSize(12,12)
    ns.Theme.SetTip(b.track,function() return T("DECK_SLIDE") end,"ANCHOR_TOP")
    local function cursorPart()
        local x=GetCursorPosition()
        local left,scale,w=b.track:GetLeft(),b.track:GetEffectiveScale(),b.track:GetWidth()
        if not (left and scale and scale>0 and w and w>0) then return nil end
        return math.max(0,math.min(1,(x/scale-left)/w))
    end
    b.track:SetScript("OnMouseDown",function(self,button)
        if button~="LeftButton" or not GetCursorPosition then return end
        deck:touch()
        local was=deck.playing
        deck:stop()
        self:SetScript("OnUpdate",function()
            local p=cursorPart()
            if p and p~=deck.p then deck:seek(p) end
            if not IsMouseButtonDown or not IsMouseButtonDown("LeftButton") then
                self:SetScript("OnUpdate",nil)
                if was and deck.p<1 then deck:start() end
            end
        end)
    end)
    b:SetScript("OnHide",function() deck:stop() end)
    return b
end
local function createHero(deck)
    local root=deck.root
    local f=CreateFrame("Frame",nil,root.canvas)
    f:SetSize(34,34)
    if f.SetFrameLevel and root.viewport.GetFrameLevel then f:SetFrameLevel(root.viewport:GetFrameLevel()+3) end
    f.glow=f:CreateTexture(nil,"BACKGROUND"); f.glow:SetTexture(MEDIA.."Glow.tga"); f.glow:SetPoint("CENTER"); f.glow:SetSize(74,74)
    f.ring=f:CreateTexture(nil,"BORDER"); f.ring:SetTexture(MEDIA.."Dot.tga"); f.ring:SetPoint("CENTER"); f.ring:SetSize(34,34)
    f.dark=f:CreateTexture(nil,"ARTWORK"); f.dark:SetTexture(MEDIA.."Dot.tga"); f.dark:SetPoint("CENTER"); f.dark:SetSize(29,29); f.dark:SetVertexColor(0.05,0.05,0.08,1)
    f.face=f:CreateTexture(nil,"OVERLAY"); f.face:SetPoint("CENTER"); f.face:SetSize(27,27)
    if type(SetPortraitTexture)=="function" then pcall(SetPortraitTexture,f.face,"player") else S.SetPartIcon(f.face,"person",true) end
    f:EnableMouse(false)
    f:Hide()
    return f
end

local function stamp(t,long)
    local date=date or os.date
    return date(long and (L.lang()=="de" and "%d.%m.%Y %H:%M" or "%Y-%m-%d %H:%M") or L.lang()=="de" and "%d.%m. %H:%M" or "%m-%d %H:%M",math.floor(t))
end

local Deck={}
Deck.__index=Deck
function Deck:paintMenu() paintMenu(self) end
-- another view: the time line starts anew with it
function Deck:choice() self:stop(); self.p,self.before=1,nil; self.root.clock=nil; self.sig=nil; S.RefreshBehavior() end
function Deck:touch()
    if not wanted[self.item] then wanted[self.item]=true; S.RefreshBehavior() end
end
-- the line of time of what is on the map now
function Deck:build()
    local root=self.root
    local group=root.maps and root.maps[root.index]
    local list=rawget(root,"drawer") and rawget(root,"drawer").list
    if not group or not list then self.line,self.sig=nil,nil; return end
    local key=tostring(group)
    for i,layer in ipairs(list) do key=key..(layer.off and "-" or "+")..tostring(layer.rows and #layer.rows or 0)..(layer.busy and "b" or "") end
    if key==self.sig then return end
    self.sig=key
    for _,layer in ipairs(list) do if layer.rows and not layer.sorted then table.sort(layer.rows,function(a,b) return a.t<b.t end); layer.sorted=true end end
    local before=self.line and self.p<1 and ns.WorkspacePlayback.time(self.line,self.p)
    self.line=ns.WorkspacePlayback.build(list)
    if self.line then
        local bins,top={},1
        local B=ns.WorkspacePlayback
        local function add(t) local i=math.min(BINS,math.floor(B.part(self.line,t)*BINS)+1); bins[i]=(bins[i] or 0)+1; top=math.max(top,bins[i]) end
        for _,layer in ipairs(list) do if not layer.off then
            for _,p in ipairs(layer.points or {}) do if p.t then add(p.t) end end
            for _,p in ipairs(layer.rows or {}) do if p.t then add(p.t) end end
        end end
        self.bins,self.top=bins,top
        if before then self.p=B.part(self.line,before) end
    end
end
function Deck:paintBar()
    local b,line=self.bar,self.line
    local s=self.item.mapShow or {}
    local w=self.barW
    local wide=w>=250
    b.speed:SetShown(wide); b.aim:SetShown(wide)
    b.speed:SetLabel(({[0.5]="½×"})[s.speed or 1] or (s.speed or 1).."×")
    b.speed:ClearAllPoints(); b.speed:SetPoint("RIGHT",-32,0)
    b.aim:ClearAllPoints(); b.aim:SetPoint("RIGHT",-6,0)
    local ar,ag,ab=ns.Theme.Color("accent")
    if s.follow==false then b.aim.sign:SetVertexColor(0.55,0.57,0.62,1) else b.aim.sign:SetVertexColor(ar,ag,ab,1) end
    b.play.sign:SetTexture(MEDIA..(self.playing and "Pause.tga" or "Play.tga")); b.play.sign:SetVertexColor(ar,ag,ab,1)
    local tw=math.max(20,w-42-(wide and 74 or 8))
    self.trackW=tw
    b.time:ClearAllPoints(); b.time:SetPoint("TOPLEFT",42,-5); b.time:SetWidth(tw)
    b.track:ClearAllPoints(); b.track:SetPoint("BOTTOMLEFT",42,3); b.track:SetSize(tw,18)
    b.track.done:SetColorTexture(ar,ag,ab,1); b.track.knob:SetVertexColor(ar,ag,ab,1)
    for i=1,BINS do
        local n=line and self.bins and self.bins[i]
        local tex=b.track.bins[i]
        if n and not tex then tex=b.track:CreateTexture(nil,"BACKGROUND"); b.track.bins[i]=tex end
        if tex then
            tex:SetShown(n~=nil)
            if n then
                tex:ClearAllPoints(); tex:SetPoint("BOTTOMLEFT",(i-1)*tw/BINS,8)
                tex:SetSize(math.max(1,tw/BINS-1),2+8*math.sqrt(n/self.top)); tex:SetColorTexture(1,1,1,0.3)
            end
        end
    end
    b.play:SetEnabled(line~=nil); b.track:EnableMouse(line~=nil)
    self:paintTime()
end
function Deck:paintTime()
    local b,line=self.bar,self.line
    if not (b and self.trackW) then return end
    if not line then
        b.time:SetText(T("DECK_EMPTY")); b.track.knob:Hide(); b.track.done:Hide(); return
    end
    local t=ns.WorkspacePlayback.time(line,self.p)
    b.track.knob:Show(); b.track.done:Show()
    b.track.knob:ClearAllPoints(); b.track.knob:SetPoint("CENTER",b.track,"LEFT",self.p*self.trackW,0)
    b.track.done:SetWidth(math.max(0.5,self.p*self.trackW))
    if not rawget(self.root,"clock") then b.time:SetText(T("DECK_WHOLE",stamp(line.from),stamp(line.to))); return end
    local text=stamp(t)
    local latest=rawget(self.root,"drawer") and rawget(self.root,"drawer").latest
    if latest and t-latest.t<900 then
        if latest.words==nil then
            latest.words=false
            for _,h in ipairs(rawget(self.root,"drawer").hits or {}) do
                if h.mark==latest then
                    local name=h.point.names[1] and tostring(h.point.names[1][1])
                    latest.words=ns.WorkspaceMapLayers.label(h.layer.layer,L.lang())..(name and ": "..name or "")
                end
            end
        end
        if latest.words then text=text.."  ·  "..latest.words end
    end
    b.time:SetText(text)
end
function Deck:place(dt)
    local hero=self.hero
    local root=self.root
    if not self.line or not rawget(root,"clock") then if hero then hero:Hide() end return end
    local x,y,walking=ns.WorkspacePlayback.place(self.line,rawget(root,"clock"))
    if not x then if hero then hero:Hide() end return end
    if not hero then hero=createHero(self); self.hero=hero end
    local g=root:geometry()
    hero:ClearAllPoints(); hero:SetPoint("CENTER",root.canvas,"TOPLEFT",x*g.width,-y*g.height)
    local ar,ag,ab=ns.Theme.Color("accent")
    hero.ring:SetVertexColor(ar,ag,ab,1)
    self.beat=(self.beat or 0)+(dt or 0)
    hero.glow:SetVertexColor(ar,ag,ab,(walking and 0.55 or 0.3)+0.2*math.sin(self.beat*5))
    hero:Show()
    if (self.item.mapShow or {}).follow~=false then root:follow(x,y,dt) end
end
function Deck:seek(p,pace)
    if not self.line then return end
    self.p=p
    local root=self.root
    local before=rawget(root,"clock")
    if p>=1 and not self.playing then root.clock=nil else root.clock=ns.WorkspacePlayback.time(self.line,p) end
    if (before==nil)~=(rawget(root,"clock")==nil) then root:repaint()
    elseif rawget(root,"clock") and rawget(root,"drawer") then rawget(root,"drawer"):reveal(rawget(root,"clock"),pace) end
    self:paintTime()
    self:place()
end
-- how long the whole line plays at normal speed
function Deck:duration() return math.max(20,math.min(90,self.line.total/200)) end
function Deck:start()
    if not self.line then return end
    self:touch()
    self.playing=true
    if self.p>=1 then self.p=0 end
    -- the walk is seen from close by; afterwards the map stands again as before
    local root=self.root
    if (self.item.mapShow or {}).follow~=false and rawget(root,"world") and #self.line.paths>0 and not self.before then
        local g=root:geometry()
        local near=root.seam and 16 or D.NEAR
        if g.zoom<near then
            local x,y=ns.WorkspacePlayback.place(self.line,ns.WorkspacePlayback.time(self.line,self.p))
            self.before={g.zoom,(g.vw/2-g.left)/g.width,(g.vh/2-g.top)/g.height}
            root.clock=ns.WorkspacePlayback.time(self.line,self.p)
            if x then root:aim(near,x,y) end
        end
    end
    self:seek(self.p)
    self.bar:SetScript("OnUpdate",function(_,dt) self:tick(dt) end)
    self:paintBar()
end
function Deck:tick(dt)
    if not self.line then self:stop(); return end
    dt=math.min(dt,0.1)
    local speed=(self.item.mapShow or {}).speed or 1
    local step=dt*speed/self:duration()
    local p=self.p+step
    if rawget(self.root,"drawer") then rawget(self.root,"drawer"):animate(dt) end
    if p>=1 then
        self:stop()
        self:seek(1)
        if self.before then self.root:aim(self.before[1],self.before[2],self.before[3]); self.before=nil end
        return
    end
    self.p=p
    self.root.clock=ns.WorkspacePlayback.time(self.line,p)
    if rawget(self.root,"drawer") then rawget(self.root,"drawer"):reveal(rawget(self.root,"clock"),self.line.total*step/dt) end
    self:paintTime()
    self:place(dt)
end
function Deck:stop()
    if not self.playing then return end
    self.playing=nil
    self.bar:SetScript("OnUpdate",nil)
    self:paintBar()
end
function Deck:toggle() if self.playing then self:stop() else self:start() end end

-- card.mapPanel stands in host (the chart field of an element or a piece of a surface). Returns the size left for the map.
function D.fit(deck,def,item,w,h)
    local root=deck.root
    local views=type(item)=="table" and type(def.mapViews)=="table" and not ns.WorkspaceMapView.cutOf(item)
    local timed=type(item)=="table" and ns.WorkspaceMapViews.timed(def,item) and not ns.WorkspaceMapView.cutOf(item) and w>=90 and h>=90
    if deck.item~=item then
        deck:stop(); deck.p,deck.line,deck.sig,deck.before=1,nil,nil,nil; root.clock=nil
        if deck.menu then deck.menu.first=0 end
    end
    deck.def,deck.item=def,item
    local folded=type(item)=="table" and type(item.mapShow)=="table" and item.mapShow.folded
    if folded==nil then folded=w<D.WIDE or h<150 end
    deck.room=views and w>=menuWidth(deck)+90
    local left=views and not folded and deck.room and deck.menuW or 0
    local bottom=timed and D.BAR or 0
    deck.views,deck.timed,deck.left,deck.bottom,deck.h,deck.barW=views,timed,left,bottom,h,w-left
    if left>0 then
        deck.menu=deck.menu or createMenu(deck)
        deck.menu:ClearAllPoints(); deck.menu:SetPoint("TOPLEFT",deck.host,"TOPLEFT",0,0); deck.menu:SetSize(left,h); deck.menu:Show()
        paintMenu(deck)
    elseif deck.menu then deck.menu:Hide() end
    if timed then
        deck.bar=deck.bar or createBar(deck)
        deck.bar:ClearAllPoints(); deck.bar:SetPoint("TOPLEFT",deck.host,"TOPLEFT",left,-(h-bottom)); deck.bar:SetSize(w-left,bottom); deck.bar:Show()
    else
        if deck.bar then deck.bar:Hide() end
        root.clock=nil
        if deck.hero then deck.hero:Hide() end
    end
    -- R4-258: the sign for the menu stays at the same place, folded or not
    if views and not deck.fold then
        deck.fold=ns.Theme.CreateButton(deck.host,"",20,20,"ghost",function(self)
            if deck.left>0 or deck.room then show(deck.item).folded=deck.left>0; S.RefreshBehavior()
            else S.BoardPopup(self,D.entries(deck)) end
        end)
        picture(deck.fold,"List.tga",13)
        ns.Theme.SetTip(deck.fold,function() return T(deck.left>0 and "DECK_FOLD" or deck.room and "DECK_OPEN" or "DECK_MENU") end,"ANCHOR_TOP")
    end
    root.lead=views and left==0 and D.FOLD or 0
    root:ClearAllPoints()
    root:SetPoint("TOPLEFT",deck.host,"TOPLEFT",left,0); root:SetPoint("BOTTOMRIGHT",deck.host,"BOTTOMRIGHT",0,bottom)
    return w-left,h-bottom
end
-- after the map is drawn: the folded menu as one button on the map, and the line of time
function D.after(deck)
    local root=deck.root
    local fold=rawget(deck,"fold")
    if fold then
        fold:SetShown(deck.views and (root.h or deck.h or 0)>=20 and true or false)
        fold:ClearAllPoints(); fold:SetPoint("TOPLEFT",deck.host,"TOPLEFT",deck.left>0 and 5 or 2,deck.left>0 and -4 or -1)
        if fold.SetFrameLevel and root.viewport.GetFrameLevel then fold:SetFrameLevel(root.viewport:GetFrameLevel()+9) end
    end
    if deck.timed then deck:drawn(); deck:paintBar() end
end
function Deck:drawn()
    if not self.timed then return end
    self:build()
    self:place()
end
-- the menu as a list to click through, for small maps
function D.entries(deck)
    local out,sub={},nil
    local on={}
    for _,n in ipairs(V().selected(deck.def,deck.item)) do on[n]=true end
    for _,e in ipairs(lines(deck.def)) do
        if e.head then sub={}; out[#out+1]={e.head,sub=sub}
        else
            local list=sub or out
            if sub and #sub==0 then out[#out].symbol=e.icon end
            list[#list+1]={(on[e.n] and "» " or "")..e.title,function() if V().pick(deck.def,deck.item,e.n,IsControlKeyDown and IsControlKeyDown() or false) then deck:choice() end end,symbol=e.icon or "pin",tip=T("DECK_ADD")}
        end
    end
    out[#out+1]={T("DECK_OPEN"),function() show(deck.item).folded=false; S.RefreshBehavior() end,deck.room and true or false,line=true}
    return out
end
function D.create(host,root,card)
    local deck=setmetatable({host=host,root=root,card=card,p=1},Deck)
    root.onDrawn=function() if deck.timed then deck:drawn(); if deck.line then deck:paintTime() end end end
    return deck
end

-- The right-click menu ------------------------------------------------------------------------------------------------
-- card.piece: the map is a piece of a free surface (UI/WorkspaceCanvasView.lua, V.mapPiece)
function S.EditMap(card,change)
    if not card.piece then return Spec.editPlacement(card.item,L.lang(),change) end
    return Spec.editPlacement(card.owner.item,L.lang(),function(draft)
        local p=draft.canvas.items[card.piece]
        change(p)
        p.view,p.query,p.cells=nil,nil,nil
    end)
end
local function edit(card,change)
    local item=card.item
    local def,errors=S.EditMap(card,change)
    if not def then S.SetFooter(type(errors)=="table" and errors[1] and S.errorText(errors[1]) or T("CREATE_BAD")); return false end
    S.RefreshBehavior()
    return true
end
-- what the map shows now as one view: {title,layers}
local function current(def)
    if type(def.mapLayers)=="table" then return Spec.copy(def.mapLayers) end
    if type(def.query)=="table" then
        if def.view=="heatmap" then return {{kind="cells",query=Spec.copy(def.query),colors=def.style and Spec.copy(def.style.heat) or nil}} end
        return {{kind="points",query=Spec.copy(def.query),icon=V().SIGNS[def.query.source]~="own" and V().SIGNS[def.query.source] or nil}}
    end
end
function S.CanMapViews(def)
    return type(def)=="table" and (def.view=="map" or def.view=="heatmap") and (def.mapViews~=nil or current(def)~=nil)
end
function S.AddMapViews(card)
    local item,def=card.item,card.def
    local layers=current(def)
    if not layers then return false end
    local name=card.piece and T("MAP_VIEWS_OWN") or S.plainTitle and S.plainTitle(item,def) or Spec.titleOf(def,item,L.lang())
    item.mapShow=nil
    return edit(card,function(d)
        d.view,d.query,d.mapLayers,d.cells="map",nil,nil,nil
        d.mapViews={{title=Spec.plain(tostring(name):sub(1,40),40) or T("MAP_VIEWS_OWN"),group=T("MAP_VIEWS_MINE"),icon="star",layers=layers}}
        for _,id in ipairs(V().all()) do if #d.mapViews<V().MAX then d.mapViews[#d.mapViews+1]=id end end
        d.mapPlay=true
    end)
end
function S.MapViewEntries(card)
    local item,def=card.item,card.def
    if not def.mapViews then return {{T("MAP_VIEWS_MAKE"),function() S.AddMapViews(card) end}} end
    local out,ready={},{}
    local n=V().selected(def,item)[1]
    local at={}
    for i,v in ipairs(def.mapViews) do if type(v)=="string" then at[v]=i end end
    local groups,order={},{}
    for _,id in ipairs(V().all()) do
        local e=V().entry(id,L.lang())
        if not groups[e.group] then groups[e.group]={}; order[#order+1]=e.group end
        table.insert(groups[e.group],{(at[id] and "» " or "")..e.title,function()
            item.mapShow=item.mapShow and {folded=item.mapShow.folded,play=item.mapShow.play} or nil
            edit(card,function(d)
                if at[id] then if #d.mapViews>1 then table.remove(d.mapViews,at[id]) end
                else d.mapViews[#d.mapViews+1]=id end
            end)
        end,at[id]~=nil or #def.mapViews<V().MAX,symbol=e.icon})
    end
    for _,name in ipairs(order) do ready[#ready+1]={name,sub=groups[name],symbol=groups[name][1].symbol} end
    local function change(fn)
        return edit(card,function(d)
            local e=V().entry(d.mapViews[n],L.lang())
            d.mapViews[n]={title=e.title,group=e.group,icon=e.icon,layers=Spec.copy(e.layers)}
            fn(d.mapViews[n],d)
        end)
    end
    out[#out+1]={T("MAP_VIEWS_READY"),sub=ready}
    out[#out+1]={T("MAP_VIEWS_EDIT"),function() S.OpenMapLayers(card,n) end}
    out[#out+1]={T("MAP_VIEWS_NAME"),function()
        S.AskText(T("MAP_VIEWS_NAME"),V().entry(def.mapViews[n],L.lang()).title,function(text)
            local name=Spec.plain(text or "",40)
            if name then change(function(v) v.title=name end) end
        end,40)
    end}
    out[#out+1]={T("MAP_VIEWS_ICON"),sub=S.IconEntries(V().entry(def.mapViews[n]).icon,function(id) change(function(v) v.icon=id end) end)}
    out[#out+1]={T("MAP_VIEWS_NEW"),function()
        local new=#def.mapViews+1
        if edit(card,function(d) d.mapViews[#d.mapViews+1]={title=T("MAP_VIEWS_OWN"),group=T("MAP_VIEWS_MINE"),icon="star",layers={{kind="path"}}} end) then
            show(item).on={new}
            S.RefreshBehavior()
        end
    end,#def.mapViews<V().MAX}
    out[#out+1]={T("MAP_VIEWS_REMOVE"),function()
        item.mapShow=item.mapShow and {folded=item.mapShow.folded,play=item.mapShow.play} or nil
        edit(card,function(d) table.remove(d.mapViews,n) end)
    end,#def.mapViews>1,line=true}
    out[#out+1]={T("MAP_VIEWS_OFF"),function()
        local e=V().entry(def.mapViews[n])
        item.mapShow=nil
        edit(card,function(d) d.mapViews=nil; d.mapLayers=Spec.copy(e.layers) end)
    end}
    return out
end
-- the menu of a map that is a piece of a free surface
function S.MapPieceEntries(card,index,p,apply,entries)
    local map=ns.WorkspaceCanvasView.mapPiece(card,index)
    if not map then return end
    entries[#entries+1]={T("MAP_VIEWS"),sub=S.MapViewEntries(map),tip=ns.Locale.tip("MAP_VIEWS")}
    if p.mapLayers then entries[#entries+1]={T("MAP_LAYERS"),function() S.OpenMapLayers(map) end,tip=ns.Locale.tip("MAP_LAYERS")} end
    entries[#entries+1]={T("MAP_TIMELINE"),function() S.ToggleTimeline(map) end,tip=ns.Locale.tip("MAP_TIMELINE")}
    local function choice(label,key,list,now)
        local sub={}
        for _,v in ipairs(list) do sub[#sub+1]={(v==now and "» " or "   ")..T(label.."_"..v),function() apply(function(piece) piece[key]=v end) end} end
        entries[#entries+1]={T(label),sub=sub,tip=ns.Locale.tip(label)}
    end
    choice("MAP_START","mapArea",{"zone","world"},p.mapArea or "zone")
    choice("MAP_TONE","mapTone",ns.WorkspaceMapView.TONE_ORDER,p.mapTone or "original")
    choice("HEAT_FORM","heatForm",{"soft","tiles"},p.heatForm or "soft")
end
function S.ToggleTimeline(card)
    local item,def=card.item,card.def
    if not def.mapLayers and not def.mapViews then
        local layers=current(def)
        if not layers then return false end
        return edit(card,function(d) d.view,d.query,d.cells="map",nil,nil; d.mapLayers=layers; d.mapPlay=true end)
    end
    show(item).play=not ns.WorkspaceMapViews.timed(def,item)
    S.RefreshBehavior()
    return true
end
