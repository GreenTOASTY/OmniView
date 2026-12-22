local _,ns=...
-- R4-238/R4-239 (owner 22.12.2026): thirty ready-made displays, one per question. "mal rund, mal groß, mal interaktiv,
-- mal ohne hintergrund … immer so wie es sinn macht": each has the form of the thing it is about – a dial, a receipt, a
-- gravestone, a road sign. The front answers the question; a button turns to lists and settings on the back.
-- They are built only from general building blocks, so each of them can be taken apart, changed and rebuilt by hand.
-- Nothing is built before it is shown: T.LIST only holds titles and builders. FarmTracker (02) is "show-farmer".
local S=ns.WorkspaceSpec
local T={LIST={},IDS={["show-farmer"]=true}}
ns.WorkspaceTemplates=T

local GOOD,WARN,BAD,BLUE,GOLD="#7ddc93","#ffd166","#ff6b5e","#5aa9ff","#e5c478"
local WHITE,BLACK="#ffffff","#0b0d11"
local ALL={last="all"}

-- Queries and formulas -----------------------------------------------------------------------------
local function q(source,agg,field,where,range) return {source=source,measure={agg=agg or "count",field=field},where=where,range=range} end
local function F(query) return {query=query} end
local function f(...) return F(q(...)) end
local function op(o,a,b) return {op=o,args={a,b}} end
local function V(name) return {var=name} end
local function num(n,unit) return {const=n,unit=unit} end
local function by(query,group,sort,limit)
    query=S.copy(query)
    query.group,query.sort,query.limit=group,sort or "value",limit
    return query
end
local function rate(o,a,range,span) return {op=o,args={a},range=range,span=span} end
-- a part without a value counts as nothing at all (0), not as unknown
local function zero(a,unit) return op("add_available",a,num(0,unit)) end
local AFK={source="spans|next|raw:player.status|actor",where={{"afk","eq",true}}}
local FIGHT={source="combat_intervals"}
local MOVE={source="spans|pair|raw:movement.edge|actor|state|start|stop"}
local PLAY={source="activity"}
local function join(a,b)
    local out={}
    for _,list in ipairs({a or {},b or {}}) do for _,x in ipairs(list) do out[#out+1]=x end end
    return out
end

-- The kit ------------------------------------------------------------------------------------------
-- look: colours, font and sizes of one template; everything else comes from the pieces themselves
local LOOK={ink="#e8ebf0",soft="#99a3b3",line="#333b47",card="#1e232b",accent=BLUE,size=12,row=62,corners="round",radius=5}
local Kit={}
Kit.__index=Kit
local function kit(t,name,look)
    local k={items={},rules={},t=t,name=name,ax=24,aw=952,bottom=976}
    for key,v in pairs(LOOK) do k[key]=v end
    for key,v in pairs(look or {}) do k[key]=v end
    return setmetatable(k,Kit)
end
function Kit:v(name) return self.name.."_"..name end
-- what follows stands only on this page of the element; nil = always
function Kit:on(tab) self.tab=tab; return self end
-- where lists and settings of the page go
function Kit:area(x,y,w,bottom) self.ax,self.y,self.aw,self.bottom=x,y,w,bottom; return self end
function Kit:put(piece,cond)
    local here=self.tab and {variable=self:v("view"),equals=self.tab} or nil
    if piece.visible==nil and cond~=false then
        if here and cond then piece.visible={all={here,cond}} else piece.visible=here or cond end
    end
    if self.round and piece.fit==nil then piece.fit=true end
    self.items[#self.items+1]=piece
    return piece
end
local function mix(piece,more) for k,v in pairs(more or {}) do piece[k]=v end return piece end
function Kit:shape(shape,x,y,w,h,fill,more) return self:put(mix({type="shape",role="shape",shape=shape,x=x,y=y,w=w,h=h,fill=fill},more)) end
function Kit:path(points,fill,more) return self:put(mix({type="shape",role="shape",shape="path",points=points,closed=true,fill=fill},more)) end
function Kit:stroke(x,y,x2,y2,color,width) return self:put({type="shape",role="shape",shape="line",x=x,y=y,x2=x2,y2=y2,stroke=color or self.line,width=width or 1}) end
function Kit:text(x,y,w,h,text,size,color,more) return self:put(mix({type="text",x=x,y=y,w=w,h=h,text=text,size=size or self.size,color=color or self.ink,align="LEFT",font=self.font,outline=self.outline},more)) end
function Kit:icon(x,y,side,h,what,more) return self:put(mix(mix({type="icon",x=x,y=y,w=side,h=h},what),more)) end
-- one number with its name: name, formula, box {x,y,w,h}, size, colour; the name stands below or in "at" {x,y,w,h}
function Kit:num(name,formula,box,size,color,more,at)
    more=more or {}
    local cond=more.cond; more.cond=nil
    local soft,small,align=more.soft,more.small,more.align or "CENTER"
    more.soft,more.small=nil,nil
    local tip=more.tip
    local piece={type="value",x=box[1],y=box[2],w=box[3],h=box[4],formula=formula,size=size,color=color or self.ink,align=align,empty="–",font=self.numfont or self.font,outline=self.outline}
    if type(formula)=="string" then piece.type,piece.show,piece.formula,piece.empty="live",formula,nil,nil end
    self:put(mix(piece,more),cond)
    if name==false then return piece end
    at=at or {box[1],box[2]+box[4],box[3],math.floor((small or self.size-1)*4.2)}
    self:put({type="text",x=at[1],y=at[2],w=at[3],h=at[4],text=name,size=small or self.size-1,color=soft or self.soft,align=at[5] or align,tip=tip,font=self.font,outline=self.outline},cond)
    return piece
end
function Kit:live(show,box,size,color,more)
    return self:put(mix({type="live",show=show,x=box[1],y=box[2],w=box[3],h=box[4],size=size,color=color or self.ink,align="CENTER",font=self.numfont or self.font,outline=self.outline},more))
end
-- the pages of the element: as tabs in a row …
function Kit:pages(box,list,style)
    local options={}
    for i,o in ipairs(list) do options[i]={label=o[1],value=o[2],icon=o[3]} end
    return self:put({type="control",control="cycle",display="tabs",var=self:v("view"),value=list[1][2],x=box[1],y=box[2],w=box[3],h=box[4],size=self.size,options=options,style=style,font=self.font},false)
end
-- … or as a front with a back: the back carries the tabs, the first one leads to the front again
function Kit:back(box,list,style)
    table.insert(list,1,{self.t("Vorn","Front"),"front"})
    local tabs=self:pages(box,list,style)
    tabs.visible={["not"]={variable=self:v("view"),equals="front"}}
    return tabs
end
-- a button that leads to a page (a word or an icon) or folds the element
function Kit:go(x,y,w,h,page,face,style)
    self.count=(self.count or 0)+1
    local icon=type(face)=="table" and face.icon
    local piece={type="control",control="button",var=self:v("go"..self.count),x=x,y=y,w=w,h=h,size=self.size,font=self.font,
        label=not icon and face or face.label,actions={page=="fold" and {fold="toggle"} or {set=self:v("view"),value=page}},
        style=icon and mix({shape="circle",icon=icon,show="icon"},style) or style}
    return self:put(piece)
end
-- … or one button that turns to the next one
function Kit:turn(box,list,style)
    local options={}
    for i,o in ipairs(list) do options[i]={label=o[1],value=o[2]} end
    style=mix({shape="circle",icon="menu",show="icon"},style)
    return self:put({type="control",control="cycle",var=self:v("view"),value=list[1][2],x=box[1],y=box[2],w=box[3],h=box[4],size=self.size,options=options,style=style},false)
end
-- the next free line of the page
function Kit:next(h,gap)
    local y=self.y
    self.y=y+h+(gap or 10)
    return y
end
local function fill(columns)
    local sum,out=0,{}
    for i,c in ipairs(columns) do out[i]=S.copy(c); sum=sum+(c.width or 0) end
    for _,c in ipairs(out) do c.width=math.floor(c.width*1000/sum) end
    return out
end
function Kit:table(h,query,columns,more)
    local y=self:next(h or 0)
    if not h then h=self.bottom-y end
    return self:put(mix({type="table",x=self.ax,y=y,w=self.aw,h=h,size=self.size,color=self.ink,header=true,sortable=true,lines=false,query=query,columns=fill(columns),font=self.font,outline=self.outline},more))
end
function Kit:chart(h,query,title,more)
    local y=self:next(h or 0)
    if not h then h=self.bottom-y end
    return self:put(mix({type="chart",x=self.ax,y=y,w=self.aw,h=h,color=self.accent,bars=true,query=query,title=title,font=self.font},more))
end
-- a remark, broken into lines: a text piece is one line
function Kit:note(s)
    local fit=math.floor(self.aw/952*78*11/(self.size-1))
    local line
    local h=math.floor((self.size-1)*3.1)
    local function out() self:put({type="text",x=self.ax,y=self:next(h,2),w=self.aw,h=h,text=line,size=self.size-1,color=self.soft,align="LEFT",font=self.font}) end
    for word in s:gmatch("%S+") do
        if line and #line+#word+1>fit then out(); line=word else line=line and line.." "..word or word end
    end
    out()
    self.y=self.y+8
end
function Kit:control(control,name,label,more)
    return self:put(mix({type="control",control=control,var=self:v(name),label=label,x=self.ax,y=self:next(self.row,8),w=self.aw,h=self.row,size=self.size,color=self.ink,font=self.font},more))
end
function Kit:number(name,label,value,min,max,step,unit)
    return self:control("number",name,label,{value=value,min=min,max=max,step=step,unit=unit})
end
function Kit:choice(name,options,value,more)
    local list={}
    for i,o in ipairs(options) do list[i]={label=o[1],value=o[2]} end
    if value==nil then value=options[1][2] end
    return self:control("cycle",name,nil,mix({display="tabs",options=list,value=value},more))
end
-- the period of every number and list that uses self:range()
function Kit:period(value,more)
    local t=self.t
    return self:choice("period",{{t("Sitzung","Session"),"session"},{t("Heute","Today"),"today"},{t("Woche","Week"),"week"},
        {t("Monat","Month"),"month"},{t("Alles","All"),"all"}},value or "session",more)
end
function Kit:range() return {last=V(self:v("period"))} end
function Kit:price()
    local t=self.t
    return self:choice("price",{{t("Auktion, sonst Händler","Auction, else vendor"),"auction"},{t("Nur Auktion","Auction only"),"auction-only"},
        {t("Händler","Vendor"),"vendor"}},"auction")
end
-- time that counts for "per hour": active play time, without AFK while that switch is on
function Kit:afk() return self:control("switch","afk",self.t("AFK-Zeit abziehen","Leave out AFK time"),{value=true}) end
function Kit:hourly(formula,range)
    return {switch=self:v("afk"),cases={["true"]=rate("per_hour",formula,range,{of={PLAY},minus={AFK}})},default=rate("per_hour",formula,range)}
end
-- a warning: coloured frame, caption, and a sound while the switch in the settings is on
function Kit:sound(value) return self:control("switch","sound",self.t("Warnton","Warning sound"),{value=value==true}) end
function Kit:warn(when,caption,color,icon)
    self.rules[#self.rules+1]={when=when,style={border=color or BAD,icon=icon or "triangle",caption=caption}}
    self.rules[#self.rules+1]={when={all={when,{variable=self:v("sound")}}},style={border=color or BAD,icon=icon or "triangle",caption=caption,sound="warning"}}
end
-- For an element without a rectangle: the warning is a small red label of its own; cond, words, {x,y,w,h}
function Kit:alarm(when,caption,box,color)
    local tab=self.tab
    local cond=tab and {all={{variable=self:v("view"),equals=tab},when}} or when
    self:shape("round",box[1],box[2],box[3],box[4],color or "#b3201a",{radius=20,stroke=WHITE,width=1,visible=S.copy(cond)})
    self:text(box[1],box[2],box[3],box[4],caption,self.size,WHITE,{align="CENTER",visible=S.copy(cond)})
    self.rules[#self.rules+1]={when={all={when,{variable=self:v("sound")}}},style={sound="warning"}}
end
-- An own list of things: choose in the lower table, set a target, remember. query groups by item or spell.
function Kit:picker(list,kind,query,columns,target)
    local t=self.t
    local chosen=V(self:v("pick"))
    self:control("select","pick",t("Gewählt","Chosen"),{unit=kind,empty="none"})
    if target then self:number("target",target,20,1,9999,1) end
    local y=self:next(self.row,8)
    local half=math.floor(self.aw/2)-6
    self:put({type="control",control="button",var=self:v("put"),label=t("Auf die Liste","Add to the list"),x=self.ax,y=y,w=half,h=self.row,size=self.size,font=self.font,
        enabled={variable=self:v("pick")},actions={{record=list,[kind]=chosen,value=target and V(self:v("target")) or num(1),replace=true}}})
    self:put({type="control",control="button",var=self:v("drop"),label=t("Von der Liste nehmen","Take off the list"),x=self.ax+self.aw-half,y=y,w=half,h=self.row,size=self.size,font=self.font,
        enabled={variable=self:v("pick")},actions={{forget=list,[kind]=chosen}}})
    self:table(nil,query,columns,{select=self:v("pick"),empty=t("Hier steht gleich, was zur Auswahl steht.","What you can choose appears here.")})
end
-- the plain card behind lists and settings of an element whose front has no paper
function Kit:panel(x,y,w,h,color,border)
    self:shape("round",x,y,w,h,color or "#141920",{radius=12,stroke=border or self.line,width=1})
    return self:area(x+28,y+28,w-56,y+h-24)
end
function Kit:done(background,more)
    local canvas={background=background or {shape="none"},items=self.items,
        buttons={shape=self.corners,radius=self.radius,fill=self.card,border=self.line,text=self.ink,borderWidth=1,size=self.size,font=self.font,
            active={fill=self.active or "#2d4059",border=self.accent,text=self.activeText},hover={border=self.accent},disabled={text=self.soft}}}
    return mix(canvas,more),#self.rules>0 and self.rules or nil
end

local function add(n,de,en,size,about,build,more)
    T.LIST[#T.LIST+1]={id=("ov-template-%02d"):format(n),de=de,en=en,size={w=size[1],h=size[2]},about=about,build=build,more=more or {}}
end
local function when(title,query,width) return {show="formula",format="start",title=title,width=width or 210,formula=F(query)} end
local function col(title,formula,width,more) return mix({show="formula",title=title,formula=formula,width=width},more) end
local ICON={show="icon",width=80}
local function KEY(title,width,more) return mix({show="key",title=title,width=width},more) end
local function VALUE(title,width,more) return mix({show="value",title=title,width=width},more) end
-- what lies in the bags now, per item
local function stock(place) return f("bag_items","sum","quantity",{{"bagPlace","eq",place or "carried"}},ALL) end
local function listed(list,agg,field,group,limit)
    return by(q("own_entries",agg or "latest",field or "value",{{"list","eq",list}},ALL),group,"key",limit or 60)
end

-- 01 AmmoTracker: a round gauge like on a dashboard; lists and settings open beside it ----------------
add(1,"Munition","Ammunition",{22,13},{"Restbestand als runde Anzeige, Verbrauch je Minute und wie lange die Munition noch reicht.","Stock as a round gauge, use per minute and how long the ammunition lasts."},function(t)
    local k=kit(t,"t01",{accent="#7ddc93",active="#1f4a33",numfont="head",row=88})
    local kind={{"item","eq",V(k:v("kind"))}}
    local recent={minutes=V(k:v("minutes"))}
    local slot=f("ammo","latest","quantity",kind,ALL)
    local all=f("bag_items","sum","quantity",{{"itemClass","eq",6},{"bagPlace","eq","carried"}},ALL)
    local left={switch=k:v("reserve"),cases={["true"]=all},default=slot}
    local perMinute=rate("per_minute",f("ammo","sum","spent",kind,recent),recent)
    k:shape("circle",4,8,436,984,"#0d131a",{even=true,role="background"})
    k:num(t("Restbestand","Ammunition left"),left,{16,30,412,940},38,GOOD,{look="ring",barMax=V(k:v("full")),track="#24303a",
        colors={{op="lt",to=V(k:v("warn")),color=BAD}},tip=t("So viele Schuss sind jetzt da. Der Ring ist voll beim eingestellten vollen Vorrat. Mit „Reserve“ zählt jede Munition in deinen Taschen.","Shots you have now. The ring is full at the full stock you set. With \"reserve\" all ammunition in your bags counts.")},{112,592,220,56})
    k:stroke(122,662,322,662,"#2c3945")
    k:num(t("je Minute","per minute"),perMinute,{96,676,126,76},15,nil,{tip=t("Schuss je aktiver Minute im eingestellten Zeitfenster. Kauf, Verkauf und Wechsel der Munition zählen nicht.","Shots per active minute in the chosen time window. Buying, selling and changing ammunition do not count.")})
    k:num(t("reicht noch","lasts for"),op("div",op("mul",left,num(60)),perMinute),{222,676,126,76},15,nil,{unit="seconds",tip=t("Restbestand geteilt durch den Verbrauch je Minute. Ohne Verbrauch gibt es keine Restzeit.","Stock divided by the use per minute. Without use there is no time left.")})
    k:go(199,190,46,102,"fold",{icon="menu",label=t("Sorten, Verlauf, Einstellungen","Kinds, history, settings")})
    k:shape("round",466,8,530,984,"#0d131a",{radius=14,stroke="#24303a",width=1})
    k:pages({484,40,494,86},{{t("Sorten","Kinds"),"kinds"},{t("Verlauf","History"),"course"},{t("Werte","Values"),"set"}})
    k:on("kinds"):area(484,146,494,970)
    k:control("select","kind",t("Nur","Only"),{unit="item"})
    k:table(nil,by(q("bag_items","sum","quantity",{{"itemClass","eq",6},{"bagPlace","eq","carried"}},ALL),"item"),
        {ICON,KEY(t("Munition","Ammunition"),440),VALUE(t("Taschen","Bags"),220,{bar=true}),col(t("Heute","Today"),f("ammo","sum","spent",nil,{last="today"}),220,{tip=t("Heute verschossen","Shot today")})},
        {select=k:v("kind"),empty=t("Keine Munition in den Taschen.","No ammunition in your bags.")})
    k:on("course"):area(484,150,494,970)
    k:num(t("Heute","Today"),f("ammo","sum","spent",kind,{last="today"}),{484,150,160,90},17)
    k:num(t("Im Kampf","In combat"),f("ammo","sum","spent",join(kind,{{"inCombat","eq",true}}),{last="today"}),{650,150,160,90},17)
    k:num(t("Nachgefüllt","Refilled"),f("ammo","sum","refill",kind,{last="today"}),{816,150,160,90},17)
    k:next(170)
    k:chart(nil,by(q("ammo","sum","spent",kind,{days=14}),"day","key",14),t("Verschossen je Tag","Shot per day"))
    k:on("set"):area(484,150,494,970)
    k:number("warn",t("Warnen unter","Warn below"),200,0,10000,50)
    k:number("full",t("Voller Ring","Full ring"),1000,1,20000,100)
    k:number("minutes",t("Fenster in Minuten","Window in minutes"),10,1,240,5)
    k:control("switch","reserve",t("Reserve in den Taschen mitzählen","Count the reserve in the bags"),{value=false})
    k:sound(true)
    k:on(nil):alarm({value=left,op="lt",to=V(k:v("warn"))},t("Nachfüllen!","Refill!"),{132,322,180,86})
    return k:done(nil,{collapse={x=0,y=0,w=444,h=1000,folded=true}})
end)

-- 03 Daily dungeon tracker: a page of an old travel journal with a wax seal -------------------------
-- instance numbers of the classic dungeons; anything else visited stands under "Visited"
local DUNGEONS={{389,"Ragefireabgrund","Ragefire Chasm","13–18"},{43,"Höhlen des Wehklagens","Wailing Caverns","17–24"},{36,"Todesminen","Deadmines","17–26"},
    {33,"Burg Schattenfang","Shadowfang Keep","22–30"},{48,"Tiefschwarze Grotte","Blackfathom Deeps","24–32"},{34,"Das Verlies","The Stockade","24–32"},
    {90,"Gnomeregan","Gnomeregan","29–38"},{47,"Kral der Klingenhauer","Razorfen Kraul","29–38"},{189,"Scharlachrotes Kloster","Scarlet Monastery","34–45"},
    {129,"Hügel der Klingenhauer","Razorfen Downs","37–46"},{70,"Uldaman","Uldaman","41–51"},{209,"Zul'Farrak","Zul'Farrak","44–54"},
    {349,"Maraudon","Maraudon","46–55"},{109,"Versunkener Tempel","Sunken Temple","50–60"},{230,"Schwarzfelstiefen","Blackrock Depths","52–60"},
    {229,"Schwarzfelsspitze","Blackrock Spire","55–60"},{429,"Düsterbruch","Dire Maul","55–60"},{289,"Scholomance","Scholomance","58–60"},{329,"Stratholme","Stratholme","58–60"}}
-- a sheet with a slightly torn edge
local TORN={{18,30},{140,18},{260,26},{400,14},{560,24},{700,12},{850,22},{980,16},{988,180},{978,330},{990,520},{980,700},{988,860},{976,984},{820,976},{660,988},{480,978},{330,990},{170,980},{22,986},{14,820},{24,640},{12,470},{22,300},{12,150}}
add(3,"Dungeons heute","Dungeons today",{13,19},{"Ein Reisetagebuch: welche Dungeons seit dem Tageswechsel besucht, geschafft oder noch offen sind.","A travel journal: which dungeons are visited, done or still open since the daily reset."},function(t)
    local k=kit(t,"t03",{ink="#38220f",soft="#7c5f3d",line="#a98a5c",card="#d9c391",accent="#8c1c13",active="#c9ad74",activeText="#8c1c13",font="text",corners="none",size=11,row=52})
    local TODAY={last="reset"}
    local NAME="Dungeons heute"
    local bosses={source="raw:encounter.state",range=TODAY,where={{"state","eq","end"},{"success","eq",true}},measure={agg="count"},joins={{source="dungeon_visits",time="during"}}}
    local mine=q("own_entries",nil,nil,{{"list","eq",NAME}},TODAY)
    k:path(TORN,"#e9d7a8",{role="background",stroke="#8f6f43",width=2})
    k:text(60,36,880,84,t("Dungeons des Tages","Dungeons of the day"),25,nil,{font="quest",align="CENTER"})
    k:stroke(150,122,850,122,k.accent,2)
    k:pages({50,132,900,56},{{t("Alle Dungeons","All dungeons"),"list"},{t("Heute besucht","Visited today"),"seen"},{t("Sperren","Lockouts"),"lock"}},{size=12})
    k:on("list"):area(56,196,888,790)
    k:choice("show",{{t("Offen","Open"),"open"},{t("Erledigt","Done"),"done"},{t("Alle","All"),"all"}},"all")
    local visits=q("dungeon_visits","count",nil,nil,TODAY)
    local rows={}
    for i,d in ipairs(DUNGEONS) do rows[i]={d[1],t(d[2],d[3]),d[4]} end
    local top=k.y
    for _,show in ipairs({"open","done","all"}) do
        k.y=top
        k:table(nil,{source="own_entries",range=TODAY,where={{"list","eq",NAME}},group="value",measure={agg="count"},limit=60,list={rows=rows,show=show}},
            {KEY(t("Dungeon","Dungeon"),520),col(t("Besuche","Visits"),F(by(visits,"instanceId")),140),col(t("Bosse","Bosses"),F(by(bosses,"link1.instanceId")),130),
                col(t("Erledigt","Done"),F(mine),160,{empty=t("offen","open"),colors={{op="gt",to=0,color="#1d6b2f"}}})},
            {select=k:v("pick"),empty=t("Keine Einträge.","No entries."),visible={all={{variable=k:v("view"),equals="list"},{variable=k:v("show"),equals=show}}}})
    end
    k:on("seen"):area(56,206,888,790)
    local loot=q("loot","sum","marketValue",nil,TODAY)
    loot.joins={{source="dungeon_visits",time="during"}}
    k:table(nil,by(visits,"instanceName"),{KEY(t("Heute besucht","Visited today"),350),VALUE(t("Besuche","Visits"),150),
        col(t("Bosse","Bosses"),F(by(bosses,"link1.instanceName")),130,{tip=t("Besiegte Bosse seit dem Tageswechsel.","Bosses defeated since the daily reset.")}),
        col(t("Zeit","Time"),f("dungeon_visits","sum","seconds",nil,TODAY),160),
        col(t("Beute","Loot"),F(by(loot,"link1.instanceName")),210,{tip=t("Wert der Beute dort: Auktionspreis, sonst Händlerpreis.","Value of the loot there: auction price, else vendor price.")})},
        {empty=t("Seit dem Tageswechsel warst du in keinem Dungeon.","You have been in no dungeon since the daily reset.")})
    k:on("lock"):area(56,206,888,790)
    k:table(nil,{source="list:instance.lockouts",range=ALL,group="name",where={{"current","eq",true},{"locked","eq",true}},measure={agg="latest",field="remaining",clock="left"},sort="asc",limit=40},
        {KEY(t("Gesperrt","Locked"),420),VALUE(t("Endet in","Ends in"),240),col(t("Bosse","Bosses"),f("list:instance.lockouts","latest","progress",{{"current","eq",true}},ALL),200)},
        {empty=t("Du bist nirgends gesperrt.","You are locked nowhere.")})
    -- the foot of the page: tick off, the day in numbers, and the seal with the time left
    k:on(nil):area(56,806,640,960)
    k:control("select","pick",t("Gewählt","Chosen"),{empty="none",style={shape="none"}})
    local y=k:next(56)
    k:put({type="control",control="button",var=k:v("put"),label=t("Heute erledigt","Done today"),x=56,y=y,w=300,h=54,size=11,style={shape="round",radius=3,border=k.line},enabled={variable=k:v("pick")},
        actions={{forget=NAME,text=V(k:v("pick")),range=TODAY},{record=NAME,text=V(k:v("pick")),value=V(k:v("pick"))}}})
    k:put({type="control",control="button",var=k:v("drop"),label=t("Doch noch offen","Still open"),x=368,y=y,w=300,h=54,size=11,style={shape="round",radius=3,border=k.line},
        enabled={variable=k:v("pick")},actions={{forget=NAME,text=V(k:v("pick")),range=TODAY}}})
    k:num(t("heute erledigt","done today"),F(mine),{56,924,60,46},14,"#1d6b2f",{align="RIGHT",tip=t("Dungeons, die du seit dem Tageswechsel als erledigt gemeldet hast. Ein besiegter Boss allein zählt nicht als erledigt, denn das Spiel nennt keine sichere Regel dafür.","Dungeons you marked as done since the daily reset. A defeated boss alone does not count, because the game names no certain rule for it.")},{124,924,220,46,"LEFT"})
    k:num(t("Bosse heute","bosses today"),F(bosses),{356,924,60,46},14,nil,{align="RIGHT"},{424,924,220,46,"LEFT"})
    k:shape("circle",716,792,226,196,"#8c1c13",{even=true})
    k:shape("circle",738,811,182,158,"#a82a1f",{even=true,stroke="#d9786c",width=1})
    k:live("dailyReset",{748,848,162,52},13,"#ffe9c9",{font="head",tip=t("Zeit bis zum Tageswechsel des Servers.","Time to the daily reset of the server.")})
    k:text(748,896,162,34,t("bis morgen","to reset"),9,"#f0c9b0",{align="CENTER"})
    return k:done()
end)

-- 04 XPTracker: a slim bar across the screen, without a paper; the rest folds out below --------------
add(4,"Erfahrung","Experience",{24,15},{"Ein schmaler Balken quer über den Bildschirm: Erfahrung je Stunde, was zur Stufe fehlt und wann sie erreicht ist. Der Knopf klappt mehr auf.","A slim bar across the screen: experience per hour, what is missing to the level and when it is reached. The button opens more."},function(t)
    local VIOLET="#9a6bff"
    local k=kit(t,"t04",{accent=VIOLET,active="#3a2a63",card="#1d1830",line="#3d3358",row=78})
    local function window(make)
        return {switch=k:v("window"),cases={roll=make({minutes=V(k:v("minutes"))})},default=make({last="session"})}
    end
    local now,full=f("raw:player.xp","latest","xp",nil,ALL),f("raw:player.xp","latest","max",nil,ALL)
    local rest=op("max",num(0),op("sub",full,now))
    local hour=window(function(range) return k:hourly(f("xp","sum","amount",nil,range),range) end)
    k.outline=true
    k:num(t("je Stunde","per hour"),hour,{10,4,120,66},15,WHITE,{align="RIGHT",soft="#d9ccff",tip=t("Gewonnene Erfahrung je Stunde aktiver Spielzeit, über die Sitzung oder die letzten Minuten.","Experience gained per hour of active play time, over the session or the last minutes.")},{138,8,150,62,"LEFT"})
    k:num(t("fehlen zur Stufe","to next level"),rest,{330,4,150,66},15,WHITE,{unit="xp",align="RIGHT",soft="#d9ccff"},{488,8,170,62,"LEFT"})
    k:num(t("bis zur Stufe","until the level"),op("div",op("mul",rest,num(3600)),hour),{670,4,130,66},15,WHITE,{unit="seconds",align="RIGHT",soft="#d9ccff",tip=t("Fehlende Erfahrung geteilt durch die Erfahrung je Stunde. Auf der höchsten Stufe oder ohne Gewinn steht hier ein Strich.","Missing experience divided by the experience per hour. A dash at the highest level or without gain.")},{808,8,130,62,"LEFT"})
    k:shape("rect",0,76,1000,100,BLACK,{role="background"})
    k:put({type="value",x=5,y=86,w=990,h=80,size=12,color=VIOLET,formula=now,barMax=full,number=false,tip=t("Erfahrung auf dieser Stufe. Der Balken ist voll, wenn die nächste Stufe erreicht ist.","Experience on this level. The bar is full when the next level is reached.")})
    for i=1,9 do k:stroke(i*100,86,i*100,166,BLACK,2) end
    k:go(957,6,36,62,"fold",{icon="menu",label=t("Mehr zeigen","Show more")})
    k.outline=nil
    k:shape("round",0,200,1000,800,"#120f1d",{radius=10,stroke="#3d3358",width=1})
    k:pages({20,226,960,78},{{t("Woher sie kam","Where it came from"),"now"},{t("Verlauf","History"),"course"},{t("Einstellungen","Settings"),"set"}})
    k:on("now")
    local session={last="session"}
    local quests=zero(f("quests","sum","xp",{{"state","eq","turned-in"}},session),"xp")
    local kills=zero(f("xp_kills","sum","amount",nil,session),"xp")
    local total=zero(f("xp","sum","amount",nil,session),"xp")
    k:put({type="stack",look="ring",thick=true,x=30,y=330,w=560,h=640,size=13,color=k.ink,unit="xp",tip=t("Woher die Erfahrung dieser Sitzung kam, soweit das Spiel es nennt.","Where the experience of this session came from, as far as the game says."),
        parts={{title=t("Gegner","Kills"),color=BAD,formula=kills},{title=t("Quests","Quests"),color=WARN,formula=quests},
            {title=t("Übrige","Other"),color=BLUE,formula=op("max",num(0,"xp"),op("sub",total,op("add",kills,quests)))}}})
    for i,m in ipairs({{t("diese Sitzung","this session"),total,"xp"},{t("erholt übrig","rested left"),f("raw:player.xp","latest","rested",nil,ALL)},
        {t("besiegte Gegner","kills"),f("kills",nil,nil,nil,session)},{t("Quests","quests"),f("quests",nil,nil,{{"state","eq","turned-in"}},session)}}) do
        k:num(m[1],m[2],{610,340+(i-1)*158,170,120},18,WHITE,{unit=m[3],align="RIGHT"},{800,340+(i-1)*158,180,120,"LEFT"})
    end
    k:on("course"):area(20,326,960,975)
    k:chart(310,by(q("xp","sum","amount",nil,{hours=24}),"hour","key",24),t("Je Stunde, letzte 24 Stunden","Per hour, last 24 hours"))
    k:chart(nil,by(q("xp","sum","amount",nil,{days=14}),"day","key",14),t("Je Tag","Per day"),{color=WARN})
    k:on("set"):area(120,340,760,975)
    k:choice("window",{{t("Ganze Sitzung","Whole session"),"session"},{t("Letzte Minuten","Last minutes"),"roll"}})
    k:number("minutes",t("Letzte Minuten: wie viele","Last minutes: how many"),30,1,600,5)
    k:afk()
    return k:done(nil,{collapse={keep=190,folded=true}})
end)

-- 05 LootTracker: a leather bag full of pictures ------------------------------------------------------
add(5,"Beute","Loot",{12,18},{"Deine Beute als Tasche voller Bilder, mit Gesamtwert auf der Klappe. Dahinter Liste, Herkunft und Verlauf.","Your loot as a bag full of pictures, its total value on the flap. Behind it the list, origin and history."},function(t)
    local k=kit(t,"t05",{ink="#f3e6cf",soft="#c9a77a",line="#7a5230",card="#3a2413",accent="#e5b567",active="#6b4322",size=11,row=58})
    local where={{"quality","ge",V(k:v("quality"))},{"sourceKind","eq",V(k:v("from"))},{"name","contains",V(k:v("search"))}}
    local function loot(agg,field,more) local x=q("loot",agg,field,join(where,more),k:range()); x.valuation=V(k:v("price")); return x end
    local total,pieces=loot("sum","value"),loot("sum","quantity")
    k:shape("round",10,60,980,930,"#54341c",{radius=24,stroke="#2b190b",width=3,role="background"})
    k:shape("round",50,250,900,650,"#24160b",{radius=10,stroke="#7a5230",width=1})
    -- the flap with its seam and clasp
    k:path({{10,60},{60,16},{940,16},{990,60},{990,140},{930,205},{560,232},{440,232},{70,205},{10,140}},"#6e4526",{stroke="#2b190b",width=2,role="background"})
    k:put({type="shape",role="background",shape="path",points={{44,68},{80,40},{920,40},{956,68},{956,130},{912,182},{560,206},{440,206},{88,182},{44,130}},closed=true,stroke="#a8753f",width=1})
    k:shape("circle",462,204,76,60,"#e5b567",{even=true,stroke="#7a5230",width=2})
    k:num(t("Wert der Beute","Value of the loot"),F(total),{250,44,500,86},24,"#ffd98a",{font="head",soft="#e0c196",tip=t("Geschätzter Wert nach der gewählten Preisart. Das ist kein erzielter Erlös. Käufe zählen nicht.","Estimated value by the chosen price. This is not money earned. Purchases do not count.")})
    k:on("front"):area(66,272,868,886)
    local columns={ICON,KEY(t("Gegenstand","Item"),290),col(t("Menge","Qty"),F(pieces),110),
        col(t("Stück","Each"),op("div",F(total),F(pieces)),180),VALUE(t("Gesamt","Total"),190),when(t("Zuletzt","Last"),loot("max","t"),200)}
    k:table(nil,by(total,"item","value",300),columns,{tiles=6,header=false,sortable=false,empty=t("Noch keine Beute.","No loot yet.")})
    k:num(t("Stück","pieces"),F(pieces),{60,912,150,54},15,nil,{align="RIGHT"},{220,912,150,54,"LEFT"})
    k:num(t("mit Preis","priced"),op("div",F(loot(nil,nil,{{"marketValue","gt",0}})),F(loot())),{360,912,150,54},15,nil,{unit="ratio",align="RIGHT",tip=t("Anteil der Beute, für die ein Preis bekannt ist. Der Rest fehlt im Wert.","Share of the loot with a known price. The rest is missing in the value.")},{520,912,170,54,"LEFT"})
    k:go(730,910,210,60,"list",t("Öffnen","Open"))
    k:on(nil)
    k:back({50,910,900,60},{{t("Liste","List"),"list"},{t("Herkunft","Origin"),"source"},{t("Verlauf","History"),"course"},{t("Wahl","Choice"),"set"}})
    k:on("list"):area(66,268,868,890)
    k:control("text","search",t("Suchen","Search"))
    columns[1]=ICON
    k:table(nil,by(total,"item","value",300),columns,{empty=t("Keine Beute in diesem Zeitraum.","No loot in this period.")})
    k:on("source"):area(66,268,868,890)
    k:table(nil,by(total,"target","value",200),{KEY(t("Von wem oder was","From whom or what"),440),col(t("Stück","Pieces"),F(pieces),140),VALUE(t("Wert","Value"),220)},{empty=t("Keine Beute mit bekannter Herkunft.","No loot with a known origin.")})
    k:on("course"):area(66,272,868,890)
    k:chart(nil,by(total,"day","key",30),t("Wert je Tag","Value per day"))
    k:on("set"):area(66,280,868,890)
    k:period()
    k:choice("quality",{{t("Alle","Any"),nil},{t("Ab grün","Green up"),2},{t("Ab blau","Blue up"),3},{t("Ab lila","Purple up"),4}})
    k:choice("from",{{t("Jede Quelle","Any source"),nil},{t("Gegner","Creatures"),"creature"},{t("Vorkommen","Nodes"),"object"},{t("Behälter","Containers"),"item"}})
    k:price()
    return k:done()
end)

-- 06 ReagentTracker: only a column of pictures, no paper; list and choice open beside it --------------
-- reagents each class carries; every one can be taken off the list and any other item added
local REAGENTS={{"mage",t={"Magier","Mage"},17031,17032,17020},{"warlock",t={"Hexer","Warlock"},6265},{"priest",t={"Priester","Priest"},17028,17029},
    {"druid",t={"Druide","Druid"},17021,17026,17038},{"paladin",t={"Paladin","Paladin"},17033,21177},{"shaman",t={"Schamane","Shaman"},17030},{"rogue",t={"Schurke","Rogue"},5140,5530}}
add(6,"Reagenzien","Reagents",{16,14},{"Eine schlichte Bilderspalte am Bildschirmrand: Bestand deiner Reagenzien, rot wenn es knapp wird. Der Knopf öffnet Einkaufsliste und Auswahl.","A plain column of pictures at the edge of the screen: stock of your reagents, red when short. The button opens shopping list and choice."},function(t)
    local k=kit(t,"t06",{accent="#c58bff",active="#43295c",row=76})
    local LIST="Reagenzien"
    local want=F(listed(LIST,nil,nil,"item"))
    local have=zero(stock())
    local need=op("max",num(0),op("sub",want,have))
    k:area(0,0,130,890)
    k.outline=true
    k:table(nil,listed(LIST,nil,nil,"item"),{ICON,col(t("In den Taschen","In the bags"),have,300,{colors={{op="lt",to=V(k:v("warn")),color=BAD}}}),
        col(t("Nachkaufen","To buy"),need,300)},{tiles=1,size=15,header=false,sortable=false,empty=t("leer","empty")})
    k.outline=nil
    k:go(35,900,64,96,"fold",{icon="plus",label=t("Einkaufsliste und Auswahl","Shopping list and choice")})
    k:shape("round",150,4,846,992,"#15101c",{radius=10,stroke="#43295c",width=1})
    k:pages({170,34,806,84},{{t("Einkauf","Shopping"),"now"},{t("Klasse","Class"),"class"},{t("Eigene","Own"),"pick"}})
    k:on("now"):area(170,136,806,880)
    k:table(nil,listed(LIST,nil,nil,"item"),{ICON,KEY(t("Reagenz","Reagent"),330),col(t("Taschen","Bags"),have,140,{colors={{op="lt",to=V(k:v("warn")),color=BAD}}}),
        VALUE(t("Ziel","Target"),110),col(t("Kaufen","Buy"),need,140,{colors={{op="gt",to=0,color=WARN}},tip=t("Ziel minus Bestand in den Taschen, nie unter null.","Target minus stock in the bags, never below zero.")}),
        col(t("Bank","Bank"),zero(stock("bank")),110,{tip=t("Liegt auf der Bank und zählt nicht zum Bestand.","Lies in the bank and does not count as stock.")})},
        {empty=t("Noch leer. Unter „Klasse“ geht es am schnellsten.","Still empty. \"Class\" is the fastest way.")})
    k:area(170,900,806,980)
    k:number("warn",t("Rot unter","Red below"),5,0,1000,1)
    k:on("class"):area(170,140,806,970)
    k:note(t("Ein Klick setzt die üblichen Reagenzien der Klasse mit Ziel 20 auf die Liste. Was du nicht brauchst, nimmst du unter „Eigene“ wieder herunter.",
        "One click puts the usual reagents of the class on the list with target 20. Take off what you do not need under \"Own\"."))
    for i=1,#REAGENTS,2 do
        local y=k:next(98,14)
        for j=0,1 do
            local c=REAGENTS[i+j]
            if c then
                local actions={}
                for _,id in ipairs(c) do if type(id)=="number" then actions[#actions+1]={record=LIST,item=id,value=num(20),replace=true} end end
                k:put({type="control",control="button",var=k:v(c[1]),label=t(c.t[1],c.t[2]),x=170+j*410,y=y,w=396,h=98,size=13,actions=actions})
            end
        end
    end
    k:on("pick"):area(170,136,806,980)
    k:picker(LIST,"item",by(q("bag_items","sum","quantity",{{"bagPlace","eq","carried"}},ALL),"item","value",200),
        {ICON,KEY(t("In deinen Taschen","In your bags"),500),VALUE(t("Menge","Quantity"),160),col(t("Art","Kind"),f("bag_items","latest","className",nil,ALL),230)},t("Zielbestand","Target stock"))
    return k:done(nil,{collapse={x=0,y=0,w=134,h=1000,folded=true}})
end)

-- 07 ConsumableTracker: a wooden shelf, the goods stand on its boards ---------------------------------
add(7,"Verbrauchsgüter","Consumables",{17,15},{"Ein Vorratsregal: oben dein Bestand, unten was du benutzt hast und was es gekostet hat.","A pantry shelf: your stock on top, below it what you used and what it cost."},function(t)
    local k=kit(t,"t07",{ink="#fff1dc",soft="#dcb88a",line="#6d4526",card="#432813",accent="#ffc46b",active="#7a4c26",size=12,row=74})
    local LIST="Verbrauchsgüter"
    local used=q("item_use","sum","quantity",nil,k:range())
    local cost=q("item_use","sum","marketValue",nil,k:range())
    local have=zero(stock())
    local need=op("max",num(0),op("sub",F(listed(LIST,nil,nil,"item")),have))
    k:shape("rect",0,0,1000,1000,"#2a180b",{role="background"})
    k:shape("rect",0,0,1000,34,"#8a5a30",{role="background"})
    k:shape("rect",0,0,28,1000,"#73481f",{role="background"}); k:shape("rect",972,0,28,1000,"#73481f",{role="background"})
    k:on("front")
    k:text(56,58,500,66,t("Vorrat","Stock"),17,"#ffd9a0",{font="quest"})
    k:shape("rect",28,404,944,64,"#8a5a30"); k:shape("rect",28,468,944,14,"#4a2c12")
    k:area(50,140,900,470)
    k:table(nil,listed(LIST,nil,nil,"item"),{ICON,col(t("Bestand","Stock"),have,140,{colors={{op="lt",to=5,color="#ff9d8a"}}}),VALUE(t("Ziel","Target"),120),col(t("Nachkaufen","To buy"),need,170)},
        {tiles=6,size=13,header=false,sortable=false,empty=t("Das Regal ist leer. Über „Wählen“ füllen.","The shelf is empty. Fill it with \"Choose\".")})
    k:text(56,500,500,66,t("Benutzt","Used"),17,"#ffd9a0",{font="quest"})
    k:shape("rect",28,820,944,64,"#8a5a30"); k:shape("rect",28,884,944,14,"#4a2c12")
    k:area(50,570,900,886)
    k:table(nil,by(used,"item","value",200),{ICON,VALUE(t("Menge","Quantity"),130),col(t("Kosten","Cost"),F(cost),200)},{tiles=7,size=13,header=false,sortable=false,empty=t("Noch nichts benutzt.","Nothing used yet.")})
    k:num(t("Stück benutzt","pieces used"),F(used),{50,910,90,70},15,nil,{align="RIGHT",tip=t("Nur wirklich benutzte Gegenstände. Verkauf, Handel und Zerstören zählen nicht.","Only items really used. Selling, trading and destroying do not count.")},{150,910,180,70,"LEFT"})
    k:num(t("gekostet","cost"),F(cost),{330,910,180,70},15,"#ffd98a",{align="RIGHT",tip=t("Menge mal letzter bekannter Preis: Auktion, sonst Händler. Ohne Preis fehlt der Gegenstand in der Summe.","Quantity times the last known price: auction, else vendor. Without a price the item is missing in the sum.")},{520,910,130,70,"LEFT"})
    k:go(650,908,150,74,"use",t("Mehr","More")); k:go(808,908,150,74,"pick",t("Wählen","Choose"))
    k:on(nil)
    k:back({50,54,900,76},{{t("Verbrauch","Use"),"use"},{t("Aktiv","Active"),"buff"},{t("Wählen","Choose"),"pick"}})
    k:on("use"):area(50,150,900,970)
    k:period()
    k:table(360,by(used,"item","value",200),{ICON,KEY(t("Benutzt","Used"),420),VALUE(t("Menge","Quantity"),130),col(t("Kosten","Cost"),F(cost),200),
        when(t("Zuletzt","Last"),q("item_use","max","t",nil,k:range()),190)},{empty=t("In diesem Zeitraum nichts benutzt.","Nothing used in this period.")})
    local run=S.copy(used); run.joins={{source="dungeon_visits",time="during"}}
    local runCost=S.copy(cost); runCost.joins={{source="dungeon_visits",time="during"}}
    k:table(nil,by(run,"link1.instanceName","value",40),{KEY(t("In welchem Dungeon","In which dungeon"),560),VALUE(t("Menge","Quantity"),180),col(t("Kosten","Cost"),F(runCost),260)},
        {empty=t("Nichts in Dungeons benutzt.","Nothing used in dungeons.")})
    k:on("buff"):area(50,150,900,970)
    k:table(nil,{source="auras",range=ALL,group="spell",where={{"harmful","eq","helpful"}},measure={agg="latest",field="endsAt",clock="until"},sort="asc",limit=40},
        {ICON,KEY(t("Läuft gerade","Running now"),640),VALUE(t("Endet in","Ends in"),300)},{empty=t("Kein Effekt mit Ablaufzeit.","No effect with a time limit.")})
    k:on("pick"):area(50,150,900,970)
    k:picker(LIST,"item",by(q("bag_items","sum","quantity",{{"bagPlace","eq","carried"},{"itemClass","eq",0}},ALL),"item","value",200),
        {ICON,KEY(t("In deinen Taschen","In your bags"),640),VALUE(t("Menge","Quantity"),300)},t("Zielbestand","Target stock"))
    return k:done()
end)

-- 08 DurabilityTracker: a shield that changes its colour -----------------------------------------------
local SHIELD={{500,14},{640,58},{790,84},{936,92},{936,360},{920,520},{874,660},{800,780},{690,886},{500,986},{310,886},{200,780},{126,660},{80,520},{64,360},{64,92},{210,84},{360,58}}
local function inner(points,by)
    local out={}
    for i,p in ipairs(points) do out[i]={math.floor(500+(p[1]-500)*by+0.5),math.floor(490+(p[2]-490)*by+0.5)} end
    return out
end
add(8,"Haltbarkeit","Durability",{11,15},{"Ein Schild, der grün, gelb oder rot wird: Zustand deiner Ausrüstung, jedes Teil einzeln, und was Reparaturen gekostet haben.","A shield that turns green, yellow or red: condition of your gear, piece by piece, and what repairs cost."},function(t)
    local k=kit(t,"t08",{accent="#9fb4c8",active="#33475a",numfont="head",row=70})
    local NOW={{"list","eq","durability"},{"current","eq",true}}
    local whole=op("div",f("standings","sum","value",NOW,ALL),f("standings","sum","maximum",NOW,ALL))
    local broken=f("standings",nil,nil,join(NOW,{{"value","le",0}}),ALL)
    local percent=op("mul",whole,num(100))
    local each=op("div",f("standings","latest","value",NOW,ALL),f("standings","latest","maximum",NOW,ALL))
    local repairs=q("raw:economy.receipt","sum","amount",{{"kind","eq","repair-request"}})
    local function paid(range) local x=S.copy(repairs); x.range=range; return F(x) end
    k:on("front")
    k:path(SHIELD,"#aeb9c4",{stroke="#39434d",width=2})
    local face=inner(SHIELD,0.88)
    k:path(face,"#39434d")
    local low,mid={value=percent,op="lt",to=V(k:v("warn"))},{value=percent,op="lt",to=60}
    k:path(face,"#7d221b",nil).visible={all={{variable=k:v("view"),equals="front"},low}}
    k:path(face,"#84661a",nil).visible={all={{variable=k:v("view"),equals="front"},{["not"]=low},mid}}
    k:path(face,"#1f6b3c",nil).visible={all={{variable=k:v("view"),equals="front"},{["not"]=low},{value=percent,op="ge",to=60}}}
    k:num(t("Haltbarkeit","Durability"),whole,{150,270,700,190},46,WHITE,{unit="ratio",outline=true,soft="#e6edf3",tip=t("Alle Teile zusammen: jetzige geteilt durch volle Haltbarkeit.","All pieces together: current divided by full durability.")})
    k:num(t("kaputt","broken"),broken,{250,570,240,80},20,WHITE,{soft="#e6edf3"})
    k:num(t("Reparatur, 7 Tage","repairs, 7 days"),paid({days=7}),{500,570,270,80},14,"#ffe3a1",{soft="#e6edf3",tip=t("Was du beim Händler fürs Reparieren bezahlt hast. Eine Schätzung für jetzt gibt es nicht.","What you paid at the vendor for repairs. There is no estimate for now.")})
    k:go(450,770,100,95,"now",{icon="menu",label=t("Einzelne Teile","Single pieces")})
    k:on(nil)
    local panel=k:shape("round",10,8,980,984,"#1a2129",{radius=14,stroke="#aeb9c4",width=2}); panel.visible={["not"]={variable=k:v("view"),equals="front"}}
    k:back({40,36,920,76},{{t("Teile","Pieces"),"now"},{t("Kosten","Costs"),"paid"},{t("Warnung","Warning"),"set"}})
    k:on("now"):area(40,134,920,965)
    k:table(nil,by(q("standings","latest","value",NOW,ALL),"name","asc",30),{KEY(t("Teil","Piece"),460),
        col(t("Zustand","Condition"),each,360,{unit="ratio",bar=1,barColor="#2f6d47",colors={{op="lt",to=0.25,color=BAD},{op="lt",to=0.5,color=WARN}}}),
        VALUE(t("Punkte","Points"),180)},{empty=t("Noch kein Stand aufgezeichnet.","No state recorded yet.")})
    k:on("paid"):area(40,330,920,965)
    k:num(t("Heute","Today"),paid({last="today"}),{40,150,300,90},15,GOLD); k:num(t("30 Tage","30 days"),paid({days=30}),{350,150,300,90},15,GOLD); k:num(t("Insgesamt","In total"),paid(ALL),{660,150,300,90},15,GOLD)
    local days=S.copy(repairs); days.range={days=30}
    k:chart(nil,by(days,"day","key",30),t("Reparaturen je Tag","Repairs per day"),{color=GOLD})
    k:on("set"):area(60,160,880,965)
    k:number("warn",t("Rot unter Prozent","Red below percent"),30,1,100,5)
    k:sound()
    k:note(t("Ein kaputtes Teil warnt immer.","A broken piece always warns."))
    k:on("front"):alarm({any={low,{value=broken,op="gt",to=0}}},t("Reparieren!","Repair!"),{330,180,340,80})
    return k:done()
end)

-- 09 GoldTracker: a till receipt -----------------------------------------------------------------------
local RECEIPT={{20,8}}
do
    for i=0,24 do RECEIPT[#RECEIPT+1]={20+i*40,i%2==0 and 14 or 4} end
    for i=24,0,-1 do RECEIPT[#RECEIPT+1]={20+i*40,i%2==0 and 986 or 996} end
end
add(9,"Gold","Gold",{10,20},{"Dein Kassenbon: Einnahmen und Ausgaben nach Ursache, unten die Summe und dein Kontostand.","Your receipt: income and expenses by cause, the sum and your balance at the bottom."},function(t)
    local k=kit(t,"t09",{ink="#23211d",soft="#77726a",line="#b9b3a6",card="#ece7da",accent="#23211d",active="#23211d",activeText="#ffffff",corners="rect",size=11,row=46})
    local GREEN,RED="#1c7a3d","#b3261e"
    local where={{"cause","eq",V(k:v("cause"))}}
    local function money(agg,field,w) return q("money",agg,field,w,k:range()) end
    k:path(RECEIPT,"#faf7ef",{role="background"})
    k:text(60,28,880,58,t("KASSENBON","RECEIPT"),20,nil,{align="CENTER",font="head"})
    k:stroke(60,92,940,92,k.ink,1)
    k:on("front"):area(50,102,900,600)
    k:period("today")
    k:table(nil,by(money("sum","amount"),"cause","value",20),{KEY(t("Posten","Item"),420),col(t("ein","in"),F(money("sum","income")),270,{colors={{op="gt",to=0,color=GREEN}}}),
        col(t("aus","out"),F(money("sum","expense")),270,{colors={{op="gt",to=0,color=RED}}})},{select=k:v("cause"),empty=t("Keine Buchungen.","No entries.")})
    k:stroke(60,612,940,612,k.ink,1)
    k:num(t("Einnahmen","Income"),F(money("sum","income")),{480,622,460,42},12,GREEN,{align="RIGHT",soft=k.ink,small=12},{60,622,400,42,"LEFT"})
    k:num(t("Ausgaben","Expenses"),F(money("sum","expense")),{480,664,460,42},12,RED,{align="RIGHT",soft=k.ink,small=12},{60,664,400,42,"LEFT"})
    k:stroke(60,714,940,714,k.ink,1); k:stroke(60,721,940,721,k.ink,1)
    k:num(t("SUMME","TOTAL"),F(money("sum","amount")),{360,728,580,64},21,nil,{align="RIGHT",soft=k.ink,small=17,tip=t("Einnahmen minus Ausgaben, auch Post und Handel zwischen eigenen Charakteren. Das ist genau der Unterschied zwischen Anfangs- und Endbestand.","Income minus expenses, also mail and trade between own characters. This is exactly the difference between opening and closing balance.")},{60,728,300,64,"LEFT"})
    k:num(t("Kontostand","Balance"),f("wallet","latest","balance",nil,ALL),{480,796,460,42},12,nil,{align="RIGHT",small=12},{60,796,400,42,"LEFT"})
    local x=70
    for i,w in ipairs({14,6,22,6,10,26,6,14,8,20,6,12,30,6,10,18,8,24}) do k:shape("rect",x,862,w,62,k.ink); x=x+w+(i%3==0 and 16 or 9) end
    k:go(610,866,330,54,"list",t("Alle Posten","All items"))
    k:text(60,932,880,36,t("Vielen Dank für dein Vertrauen","Thank you for your trust"),10,k.soft,{align="CENTER"})
    k:on(nil)
    k:back({50,102,900,48},{{t("Posten","Items"),"list"},{t("Verlauf","History"),"course"},{t("Hinweis","Note"),"set"}})
    k:on("list"):area(50,162,900,960)
    k:control("select","cause",t("Nur","Only"),{})
    k:table(nil,by(money("max","t",where),"seq","value",300),{when(t("Wann","When"),money("max","t"),260),col(t("Ursache","Cause"),F(money("latest","cause")),280),
        col(t("Betrag","Amount"),F(money("sum","amount")),260,{colors={{op="gt",to=0,color=GREEN},{op="lt",to=0,color=RED}}}),col(t("Bei","With"),F(money("latest","target")),200)},
        {empty=t("Keine Buchungen in diesem Zeitraum.","No entries in this period.")})
    k:on("course"):area(50,170,900,960)
    k:chart(370,by(q("wallet","latest","balance",nil,{days=30}),"day","key",30),t("Kontostand je Tag","Balance per day"),{color="#a5761a",bars=false})
    k:chart(nil,by(q("money","sum","amount",where,{days=30}),"day","key",30),t("Netto je Tag","Net per day"),{color="#4a4a4a"})
    k:on("set"):area(70,180,860,960)
    k:note(t("„Unbekannt“ heißt: Das Spiel hat keinen Anlass genannt. Auktionsgold zählt erst, wenn du es aus der Post nimmst. Welche Charaktere zählen, stellst du im Rechtsklickmenü des Elements ein.",
        "\"Unknown\" means the game named no cause. Auction gold counts when you take it out of the mail. Choose the characters in the right-click menu of the element."))
    return k:done()
end)

-- 10 GatheringTracker: three round medallions to click ------------------------------------------------
add(10,"Sammeln","Gathering",{16,17},{"Drei Medaillons für Kräuter, Erz und Leder. Ein Klick filtert die Liste darunter, mit Wert je Stunde und Fundorten.","Three medallions for herbs, ore and leather. A click filters the list below, with value per hour and places."},function(t)
    local k=kit(t,"t10",{ink="#eef5e6",soft="#a9c29a",line="#3f5a36",card="#22331d",accent="#c9e48a",active="#46653a",numfont="head",size=11,row=60})
    local function finds(kind,agg,field) return q("gather",agg,field,{{"gatherKind",kind and "eq" or "in",kind or {"herb","ore","skin"}},{"map","eq",V(k:v("zone"))}},k:range()) end
    -- goods of a gathering act: from a node, or skinned within a few seconds after the act
    local goods={{"sourceKind","eq","object"},{"fishing","ne","fishing"},{"itemClass","eq",7},{"itemSubclass","eq",V(k:v("job"))},{"map","eq",V(k:v("zone"))}}
    local function loot(agg,field) local x=q("loot",agg,field,goods,k:range()); x.valuation=V(k:v("price")); return x end
    local acts={switch=k:v("job"),cases={["9"]=F(finds("herb")),["7"]=F(finds("ore")),["6"]=F(finds("skin"))},default=F(finds())}
    for i,m in ipairs({{t("Kräuter","Herbs"),"herb",9,"#2f7d3b","#8fe08f"},{t("Erz","Ore"),"ore",7,"#59636e","#c5d3e0"},{t("Leder","Leather"),"skin",6,"#7a4a25","#e8b27a"}}) do
        local x=30+(i-1)*335
        k:put({type="control",control="button",var=k:v(m[2]),x=x,y=6,w=270,h=326,size=11,label=m[1],style={shape="circle",fill=m[4],border=m[5],borderWidth=4,icon="dot",show="icon",text=m[4],active={border=WHITE,fill=m[5],text=m[5]}},
            active={variable=k:v("job"),equals=m[3]},actions={{set=k:v("job"),value=m[3]}}})
        k:num(m[1],F(finds(m[2])),{x+20,84,230,100},28,WHITE,{outline=true,soft=WHITE,small=12},{x+20,186,230,56})
    end
    k:shape("round",10,356,980,636,"#16220f",{radius=12,stroke="#3f5a36",width=2,role="background"})
    k:num(t("Gesammelt","Gathered"),acts,{30,372,200,62},16,nil,{tip=t("Bestätigte eigene Sammelvorgänge. Gekaufte Ware zählt nicht.","Confirmed own gathering. Goods you bought do not count.")})
    k:num(t("je Stunde","per hour"),k:hourly(acts,k:range()),{240,372,200,62},16)
    k:num(t("Wert je Stunde","Value per hour"),k:hourly(F(loot("sum","value")),k:range()),{450,372,280,62},16,GOLD,{tip=t("Wert der Kräuter und Erze aus Vorkommen je Stunde aktiver Spielzeit.","Value of herbs and ore from nodes per hour of active play time.")})
    k:put({type="control",control="button",var=k:v("every"),x=750,y=388,w=220,h=66,size=11,label=t("Alles zeigen","Show all"),actions={{reset=k:v("job")}},enabled={variable=k:v("job")}})
    k:pages({30,494,940,58},{{t("Material","Goods"),"list"},{t("Fundorte","Places"),"place"},{t("Verlauf","History"),"course"},{t("Wahl","Choice"),"set"}})
    k:on("list"):area(30,566,940,980)
    k:table(nil,by(loot("sum","value"),"item","value",100),{ICON,KEY(t("Material","Goods"),400),col(t("Menge","Qty"),F(loot("sum","quantity")),150),
        col(t("Stück","Each"),op("div",F(loot("sum","value")),F(loot("sum","quantity"))),180),VALUE(t("Wert","Value"),200)},{empty=t("Noch nichts gesammelt.","Nothing gathered yet.")})
    k:on("place"):area(30,564,460,980)
    k:table(nil,by(q("gather",nil,nil,{{"gatherKind","in",{"herb","ore","skin"}}},k:range()),"map","value",60),{KEY(t("Gebiet","Zone"),680),VALUE(t("Funde","Finds"),320,{bar=true,barColor="#3f6b30"})},{select=k:v("zone"),empty=t("Noch keine Fundorte.","No places yet.")})
    k:area(506,564,464,980)
    k:table(340,by(finds(),"node","value",100),{KEY(t("Vorkommen","Node"),680),VALUE(t("Funde","Finds"),320,{bar=true,barColor="#3f6b30"})},{empty=t("Noch keine Funde.","No finds yet.")})
    k:control("select","zone",t("Nur","Only"),{unit="map"})
    k:on("course"):area(30,566,600,980)
    k:chart(nil,by(q("gather",nil,nil,{{"gatherKind","in",{"herb","ore","skin"}}},{days=14}),"day","key",14),t("Funde je Tag","Finds per day"))
    k:area(640,566,330,980)
    k:table(nil,by(q("gather",nil,nil,{{"gatherKind","in",{"herb","ore","skin"}}},{days=30}),"session","key",30),{KEY(t("Sitzung","Session"),560),VALUE(t("Funde","Finds"),440,{bar=true})})
    k:on("set"):area(30,570,940,985)
    k:period()
    k:choice("job",{{t("Alles","All"),nil},{t("Kräuter","Herbs"),9},{t("Erz","Ore"),7},{t("Leder","Leather"),6}})
    k:price()
    k:afk()
    k:note(t("Die Karte dazu heißt „Wo ich gesammelt habe“ und liegt in der Bibliothek.","The matching map \"Where I gathered\" is in the library."))
    return k:done()
end)

-- 11 KillTracker: one huge number, nothing around it ---------------------------------------------------
add(11,"Besiegte Gegner","Kills",{12,14},{"Eine riesige Zahl ohne Rahmen, darunter deine drei häufigsten Gegner.","A huge number without a frame, below it the three enemies you defeat most."},function(t)
    local k=kit(t,"t11",{accent="#ff6b5e",active="#5a1f1a",card="#231515",line="#5a2b26",row=70})
    local where={{"credit","eq",V(k:v("credit"))},{"map","eq",V(k:v("zone"))}}
    local function kills(agg,field,w) return q("kills",agg,field,w or where,k:range()) end
    local names=by(kills(),"name","value",300)
    names.missingGroup=t("Name unbekannt","Name unknown")
    k:on("front")
    k.outline=true
    k:num(t("besiegte Gegner","enemies defeated"),F(kills()),{0,0,1000,330},88,"#ff4a3d",{font="fight",soft=WHITE,small=16,tip=t("Jeder Gegner zählt genau einmal, auch wenn das Spiel seinen Tod mehrfach meldet.","Every enemy counts exactly once, even when the game reports its death several times.")},{0,330,1000,80})
    k:area(130,440,740,740)
    local three=S.copy(names); three.limit=3
    k:table(nil,three,{KEY("",700),VALUE("",300,{color="#ff8a7f"})},{size=16,color=WHITE,header=false,sortable=false,empty=t("Noch keiner.","None yet.")})
    k:num(t("je Stunde","per hour"),k:hourly(F(kills()),k:range()),{60,800,220,90},18,WHITE,{soft="#d6d6d6"})
    k:num(t("Arten","kinds"),F(kills("distinct","name")),{330,800,180,90},18,WHITE,{soft="#d6d6d6"})
    k.outline=nil
    k:go(600,820,110,120,"list",{icon="menu",label=t("Alle Gegner","All enemies")}); k:go(740,820,110,120,"set",{icon="dot",label=t("Einstellungen","Settings")})
    k:on(nil)
    local panel=k:shape("round",0,0,1000,1000,"#160c0c",{radius=12,stroke="#5a2b26",width=1}); panel.visible={["not"]={variable=k:v("view"),equals="front"}}
    k:back({28,28,944,78},{{t("Gegner","Enemies"),"list"},{t("Gebiete","Zones"),"zone"},{t("Verlauf","History"),"course"},{t("Wahl","Choice"),"set"}})
    k:on("list"):area(28,124,944,972)
    k:table(nil,names,{KEY(t("Gegner","Enemy"),400),VALUE(t("Besiegt","Defeated"),190,{bar=true,barColor="#7a251d"}),col(t("Stufe","Level"),F(kills("max","targetLevel")),130),
        when(t("Zuletzt","Last"),kills("max","t"),240)},{empty=t("Noch keine Gegner besiegt.","No enemies defeated yet.")})
    k:on("zone"):area(28,124,944,972)
    k:control("select","zone",t("Nur dieses Gebiet","Only this zone"),{unit="map"})
    k:table(nil,by(kills(nil,nil,{where[1]}),"map","value",60),{KEY(t("Gebiet","Zone"),600),VALUE(t("Besiegt","Defeated"),400,{bar=true,barColor="#7a251d"})},{select=k:v("zone"),empty=t("Noch keine Gegner besiegt.","No enemies defeated yet.")})
    k:on("course"):area(28,130,944,972)
    k:chart(400,by(kills(),"hour","key",24),t("Je Stunde","Per hour"))
    k:chart(nil,by(q("kills",nil,nil,where,{days=30}),"day","key",30),t("Je Tag","Per day"),{color=GOLD})
    k:on("set"):area(40,140,920,972)
    k:period()
    k:choice("credit",{{t("Alle","All"),nil},{t("Selbst","Own"),"own"},{t("Beteiligt","Took part"),"tapped"},{t("Gruppe","Group"),"group"}})
    k:afk()
    return k:done()
end)

-- 12 DungeonTimer: a black speedrun clock with neon digits ---------------------------------------------
add(12,"Dungeon-Zeit","Dungeon timer",{11,17},{"Eine schwarze Stoppuhr mit Leuchtziffern: Laufzeit, Zeit je Boss und Bestzeiten.","A black timer with glowing digits: time in the dungeon, time per boss and best times."},function(t)
    local NEON="#3dff7c"
    local k=kit(t,"t12",{ink="#d8f7e2",soft="#5f8a6d",line="#1f3a28",card="#0b140e",accent=NEON,active="#103d20",corners="rect",size=11,row=60})
    local function bosses(agg,field,w,more)
        return {source="raw:encounter.state",range=ALL,where=join({{"state","eq","end"},{"success","eq",true}},w),measure={agg=agg or "count",field=field},
            joins=join({{source="dungeon_visits",time="during"}},more)}
    end
    local before={{source="raw:encounter.state",time="before",within=7200}}
    local inside={{"inside","eq",true}}
    k:shape("rect",0,0,1000,1000,"#030604",{role="background",stroke="#1f3a28",width=2})
    local function splits(h,which,empty,more)
        local reached=F(bosses("max","link1.offset",which))
        local gap=F(bosses("min","link2.offset",join(which,{{"link2.state","eq","end"}}),before))
        local since=op("sub",reached,op("max",num(0,"seconds"),zero(op("sub",reached,gap),"seconds")))
        k:table(h,by(bosses("max","link1.offset",which),"name","asc",40),{KEY(t("Boss","Boss"),460),VALUE(t("Seit Betreten","Since entering"),270,{unit="seconds"}),
            col(t("Abschnitt","Split"),since,270,{unit="seconds",color=NEON,tip=t("Zeit seit dem Boss davor, beim ersten seit dem Betreten.","Time since the boss before, for the first one since entering.")})},mix({empty=empty},more))
    end
    k:on("front")
    k:num(false,f("dungeon_visits","latest","instanceName",inside,ALL),{40,24,920,80},17,WHITE,{font="head",empty=t("Kein Dungeon","No dungeon")})
    k:stroke(30,112,970,112)
    k:area(40,122,920,640)
    splits(nil,{{"link1.inside","eq",true}},t("Noch kein Boss gefallen.","No boss has fallen yet."),{size=12,sortable=false})
    k:stroke(30,654,970,654)
    k:num(t("Laufzeit","Time"),f("dungeon_visits","latest","seconds",inside,ALL),{40,664,920,170},50,NEON,{unit="seconds",align="RIGHT",tip=t("Zeit seit dem Betreten des Dungeons. Ein /reload setzt sie nicht zurück.","Time since you entered the dungeon. A /reload does not reset it.")},{40,836,400,44,"LEFT"})
    k:num(t("Bosse","bosses"),F(bosses(nil,nil,{{"link1.inside","eq",true}})),{700,832,90,54},15,NEON,{align="RIGHT"},{800,836,160,44,"LEFT"})
    k:go(40,904,300,66,"runs",t("Läufe","Runs")); k:go(350,904,300,66,"best",t("Bestzeiten","Best times")); k:go(660,904,300,66,"hand",t("Von Hand","By hand"))
    k:on(nil)
    k:back({30,28,940,64},{{t("Läufe","Runs"),"runs"},{t("Bestzeiten","Best times"),"best"},{t("Von Hand","By hand"),"hand"}})
    k:on("runs"):area(30,108,940,975)
    k:control("select","run",t("Lauf","Run"),{unit="datetime",empty="none",span={source="dungeon_visits",field="start"}})
    k:table(400,by(q("dungeon_visits","max","start",nil,ALL),"start","value",200),{when(t("Beginn","Start"),q("dungeon_visits","max","start",nil,ALL),240),
        col(t("Dungeon","Dungeon"),f("dungeon_visits","latest","instanceName",nil,ALL),340),col(t("Dauer","Duration"),f("dungeon_visits","max","seconds",nil,ALL),210),
        col(t("Bosse","Bosses"),F(by(bosses(),"link1.start")),140,{empty="0",tip=t("Wenige oder keine Bosse: ein Teillauf oder eine Rückkehr.","Few or no bosses: a partial run or a return.")})},
        {select=k:v("run"),empty=t("Noch keine Dungeonbesuche.","No dungeon visits yet.")})
    splits(nil,{{"link1.start","eq",V(k:v("run"))}},t("Oben einen Lauf anklicken.","Click a run above."))
    k:on("best"):area(30,108,940,975)
    local over={{"inside","eq",false},{"seconds","ge",V(k:v("least"))}}
    k:number("least",t("Nur Läufe ab","Only runs from"),600,0,36000,60,"seconds")
    k:table(nil,by(q("dungeon_visits","min","seconds",over,ALL),{"instanceName","difficulty"},"key",60),{KEY(t("Dungeon","Dungeon"),400),VALUE(t("Beste","Best"),200,{color=NEON}),
        col(t("Schnitt","Average"),f("dungeon_visits","avg","seconds",over,ALL),200),col(t("Läufe","Runs"),f("dungeon_visits",nil,nil,over,ALL),140)},
        {empty=t("Noch keine Läufe dieser Länge.","No runs of this length yet.")})
    k:on("hand"):area(30,108,940,975)
    k:note(t("Eigene Stoppuhr mit Pause, wenn du nicht ab dem Betreten messen willst.","Own stopwatch with pause, if you do not want to measure from entering."))
    k:put({type="control",control="stopwatch",display="icons",var=k:v("watch"),category="Dungeon",x=30,y=k:next(110),w=940,h=110,size=24,color=NEON})
    local own={{"category","eq","Dungeon"},{"state","eq","stopped"}}
    k:table(nil,by(q("intervals","max","start",own,ALL),"id","value",100),{when(t("Beginn","Start"),q("intervals","max","start",own,ALL),250),col(t("Gebiet","Zone"),f("intervals","latest","zone",own,ALL),350),
        col(t("Dauer","Duration"),f("intervals","max","seconds",own,ALL),240),{show="delete_interval",width=90}},{empty=t("Noch keine eigenen Zeiten.","No own times yet.")})
    return k:done()
end)

-- 13 RareLootAlert: a golden ribbon -----------------------------------------------------------------------
add(13,"Seltene Beute","Rare loot alert",{20,16},{"Ein goldenes Spruchband, das seltene oder wertvolle Beute für einige Sekunden meldet. Auf Wunsch nur dann sichtbar.","A golden ribbon that reports rare or valuable loot for some seconds. Visible only then, if you like."},function(t)
    local k=kit(t,"t13",{ink="#3d2703",soft="#7a5a1c",line="#8a6412",card="#f2cf6b",accent="#7a1f14",active="#fff0bf",activeText="#7a1f14",size=11,row=74})
    local recent={seconds=V(k:v("seconds"))}
    local rare={{"quality","ge",V(k:v("quality"))}}
    local dear={{"marketValue","ge",V(k:v("least"))}}
    local isRare={value=f("loot",nil,nil,rare,recent),op="gt",to=0}
    local isDear={all={{value=V(k:v("least")),op="gt",to=0},{value=f("loot",nil,nil,dear,recent),op="gt",to=0}}}
    local found={any={isRare,isDear}}
    -- the ends of the ribbon lie behind its middle
    k:path({{0,110},{130,110},{130,330},{0,330},{48,220}},"#a8781c",{role="background"}); k:path({{1000,110},{870,110},{870,330},{1000,330},{952,220}},"#a8781c",{role="background"})
    k:path({{80,280},{130,330},{130,280}},"#6b4a0c",{role="background"}); k:path({{920,280},{870,330},{870,280}},"#6b4a0c",{role="background"})
    k:path({{80,50},{290,34},{500,28},{710,34},{920,50},{920,282},{710,266},{500,260},{290,266},{80,282}},"#f0c24b",{role="background",stroke="#6b4a0c",width=2})
    k:put({type="shape",role="background",shape="path",points={{94,68},{290,52},{500,46},{710,52},{906,68}},stroke="#fff0bf",width=2}); k:put({type="shape",role="background",shape="path",points={{94,264},{290,248},{500,242},{710,248},{906,264}},stroke="#fff0bf",width=2})
    k:icon(112,92,96,150,{symbol="star"})
    local columns={ICON,KEY(t("Gefunden","Found"),560),VALUE(t("Wert","Value"),300)}
    local function hit(where,cond) k:area(226,96,560,226):table(nil,by(q("loot","sum","marketValue",where,recent),"item","value",3),columns,{size=16,header=false,sortable=false,visible=cond}) end
    hit(rare,isRare); hit(dear,{all={{["not"]=isRare},isDear}})
    k:text(226,84,560,82,t("Halte Ausschau …","Keep looking …"),23,nil,{font="quest",align="CENTER",visible={["not"]=found}})
    k:num(t("seltene Funde in dieser Sitzung","rare finds this session"),f("loot",nil,nil,rare,{last="session"}),{226,170,110,56},14,nil,{align="RIGHT",cond={["not"]=found}},{346,170,440,56,"LEFT"})
    k:go(812,106,60,96,"fold",{icon="menu",label=t("Verlauf und Einstellungen","History and settings")})
    k:shape("round",80,350,840,640,"#fbe7a8",{radius=8,stroke="#8a6412",width=2})
    k:pages({104,376,792,76},{{t("Bisherige Funde","Finds so far"),"list"},{t("Wann melden","When to report"),"set"}})
    k:on("list"):area(104,470,792,900)
    k:table(nil,by(q("loot","max","t",rare,{days=30}),"seq","value",200),{when(t("Wann","When"),q("loot","max","t",nil,{days=30}),200),col(t("Gegenstand","Item"),f("loot","latest","item",nil,{days=30}),400),
        col(t("Wert","Value"),f("loot","sum","marketValue",nil,{days=30}),200),col(t("Von","From"),f("loot","latest","target",nil,{days=30}),200)},{empty=t("In den letzten 30 Tagen kein seltener Fund.","No rare find in the last 30 days.")})
    k:num(t("wertvollster Fund der Sitzung","most valuable find this session"),f("loot","max","marketValue",nil,{last="session"}),{104,908,300,62},14,nil,{align="RIGHT",tip=t("Letzter bekannter Auktionspreis, sonst Händlerpreis.","Last known auction price, else vendor price.")},{416,908,480,62,"LEFT"})
    k:on("set"):area(104,470,792,985)
    k:choice("quality",{{t("Ab grün","Green up"),2},{t("Ab blau","Blue up"),3},{t("Ab lila","Purple up"),4},{t("Nur Wert","Value only"),9}},3)
    k:number("least",t("Oder ab Wert (0 = aus)","Or from value (0 = off)"),0,0,nil,10000,"copper")
    k:number("seconds",t("Sekunden sichtbar","Seconds visible"),10,3,120,1)
    k:control("switch","sound",t("Ton abspielen","Play a sound"),{value=true})
    k:control("switch","only",t("Band nur bei einem Fund zeigen","Show the ribbon only for a find"),{value=false})
    k.rules[1]={when={all={found,{variable=k:v("sound")}}},style={sound="warning"}}
    local canvas,rules=k:done(nil,{collapse={keep=340,folded=true}})
    return canvas,rules,{any={{["not"]={variable=k:v("only")}},found}}
end)

-- 14 BagTracker: every slot is a box ---------------------------------------------------------------------
add(14,"Taschenplätze","Bag space",{10,14},{"Jeder Taschenplatz als Kästchen, gefüllt oder frei. Spezialtaschen getrennt, Warnung bei wenig Platz.","Every bag slot as a box, filled or free. Special bags apart, warning when space is short."},function(t)
    local k=kit(t,"t14",{ink="#f6ead6",soft="#c2a27a",line="#6b4a2b",card="#38230f",accent="#f2b35e",active="#6b451e",numfont="head",row=74})
    local function bag(field) return f("raw:item.bagspace","latest",field,nil,ALL) end
    local used=op("sub",bag("total"),bag("free"))
    k:shape("round",0,40,1000,960,"#3b2511",{radius=20,stroke="#1d1005",width=3,role="background"})
    k:put({type="shape",role="background",shape="path",points={{360,60},{380,18},{430,6},{570,6},{620,18},{640,60}},stroke="#8a5a2c",width=9})
    k:put({type="shape",role="background",shape="round",x=30,y=66,w=940,h=908,radius=16,stroke="#8a5a2c",width=1})
    k:on("front")
    k:num(t("Plätze frei","slots free"),bag("free"),{70,90,270,150},38,"#8fe08f",{align="RIGHT",small=15,colors={{op="lt",to=V(k:v("warn")),color=BAD}},tip=t("Nur normale Taschen. Köcher, Seelentaschen und die Bank zählen nicht.","Normal bags only. Quivers, soul bags and the bank do not count.")},{360,120,340,90,"LEFT"})
    k:go(830,110,110,102,"what",{icon="menu",label=t("Inhalt und Einstellungen","Content and settings")})
    k:put({type="value",x=66,y=262,w=868,h=580,formula=used,look="cells",barMax=bag("total"),number=false,color="#d99a4e",track="#22140a",tip=t("Gefüllte Kästchen sind belegt, dunkle sind frei.","Filled boxes are in use, dark ones are free.")})
    k:num(t("belegt","in use"),used,{66,866,110,70},15,nil,{align="RIGHT"},{186,866,150,70,"LEFT"})
    k:num(t("gesamt","in total"),bag("total"),{330,866,110,70},15,nil,{align="RIGHT"},{450,866,150,70,"LEFT"})
    k:num(t("frei, Spezial","free, special"),bag("specialFree"),{600,866,90,70},15,nil,{align="RIGHT",tip=t("Freie Plätze in Köchern, Seelentaschen und anderen Spezialtaschen.","Free slots in quivers, soul bags and other special bags.")},{700,866,240,70,"LEFT"})
    k:on(nil)
    k:back({60,92,880,80},{{t("Inhalt","Content"),"what"},{t("Platz","Room"),"dear"},{t("Warnung","Warning"),"set"}})
    local HERE={{"bagPlace","eq","carried"}}
    k:on("what"):area(60,192,880,940)
    k:table(nil,by(q("bag_items","sum","usedSlots",HERE,ALL),"className","value",30),{KEY(t("Art","Kind"),400),VALUE(t("Plätze","Slots"),240,{bar=true,barColor="#8a5a2c"}),
        col(t("Wert","Value"),f("bag_items","sum","marketValue",HERE,ALL),300)},{empty=t("Taschen noch nicht gelesen.","Bags not read yet.")})
    k:on("dear"):area(60,192,880,940)
    k:table(nil,by(q("bag_items","sum","marketValue",HERE,ALL),"item","asc",300),{ICON,KEY(t("Billigstes zuerst","Cheapest first"),460),col(t("Plätze","Slots"),f("bag_items","sum","usedSlots",HERE,ALL),170),
        VALUE(t("Wert","Value"),260,{tip=t("Auktionspreis, sonst Händlerpreis.","Auction price, else vendor price.")})},{empty=t("Taschen noch nicht gelesen.","Bags not read yet.")})
    k:on("set"):area(70,210,860,940)
    k:number("warn",t("Warnen unter","Warn below"),5,0,200,1)
    k:sound(true)
    k:on("front"):alarm({value=bag("free"),op="lt",to=V(k:v("warn"))},t("Fast voll!","Almost full!"),{590,122,220,78})
    return k:done()
end)

-- 15 PetTracker: three rings inside each other -----------------------------------------------------------
add(15,"Begleiter","Pet",{10,15},{"Drei Ringe ineinander: Leben, Ressource und Zufriedenheit deines Begleiters, dazu dein Futtervorrat.","Three rings inside each other: health, power and happiness of your pet, and your stock of food."},function(t)
    local k=kit(t,"t15",{accent="#7ddc93",active="#26452f",numfont="head",row=70})
    local LIST="Tierfutter"
    local here={value={game="petHealthPct"},op="ge",to=0}
    k:on("front")
    k:live("petHealthPct",{0,0,1000,864},30,GOOD,{look="ring",barMax=100,colors={{op="lt",to=V(k:v("life")),color=BAD}},outline=true,visible={all={{variable=k:v("view"),equals="front"},here}}})
    k:live("petPowerPct",{120,104,760,656},12,BLUE,{look="ring",barMax=100,number=false,visible={all={{variable=k:v("view"),equals="front"},here}}})
    k:live("petHappiness",{232,200,536,464},12,WARN,{look="ring",barMax=3,number=false,colors={{op="lt",to=2,color=BAD}},visible={all={{variable=k:v("view"),equals="front"},here}},
        tip=t("Der innere Ring: nur für Tiere von Jägern. Das Spiel nennt drei Stufen: unzufrieden, zufrieden, glücklich.","The inner ring: hunter pets only. The game knows three levels: unhappy, content, happy.")})
    k:text(0,330,1000,120,t("Kein Begleiter","No pet"),18,WHITE,{align="CENTER",outline=true,visible={all={{variable=k:v("view"),equals="front"},{["not"]=here}}}})
    for i,m in ipairs({{t("Leben","Health"),GOOD},{t("Kraft","Power"),BLUE},{t("Laune","Mood"),WARN}}) do k:text(20+(i-1)*270,900,260,74,m[1],14,m[2],{align="CENTER",outline=true}) end
    k:go(870,894,100,90,"food",{icon="menu",label=t("Futter und Warnungen","Food and warnings")})
    k:on(nil)
    local panel=k:shape("round",0,0,1000,1000,"#111a14",{radius=14,stroke="#2f5a3b",width=1}); panel.visible={["not"]={variable=k:v("view"),equals="front"}}
    k:back({30,30,940,76},{{t("Futter","Food"),"food"},{t("Wählen","Choose"),"pick"},{t("Warnung","Warning"),"set"}})
    k:on("food"):area(30,126,940,970)
    k:table(nil,listed(LIST,nil,nil,"item"),{ICON,KEY(t("Futter","Food"),420),col(t("Bestand","Stock"),zero(stock()),210,{colors={{op="lt",to=V(k:v("few")),color=BAD}}}),
        col(t("In 7 Tagen","In 7 days"),f("item_use","sum","quantity",nil,{days=7}),240,{tip=t("In den letzten 7 Tagen verfüttert oder benutzt.","Fed or used in the last 7 days.")})},{empty=t("Noch kein Futter gewählt.","No food chosen yet.")})
    k:on("pick"):area(30,126,940,970)
    k:picker(LIST,"item",by(q("bag_items","sum","quantity",{{"bagPlace","eq","carried"},{"itemClass","in",{0,7}}},ALL),"item","value",200),{ICON,KEY(t("In deinen Taschen","In your bags"),640),VALUE(t("Menge","Quantity"),300)})
    k:on("set"):area(40,140,920,970)
    k:number("life",t("Leben unter %","Health below %"),30,0,100,5)
    k:number("few",t("Futter knapp unter","Food short below"),5,0,200,1)
    k:sound()
    k:on("front")
    k:alarm({value={game="petHappiness"},op="eq",to=1},t("Füttern!","Feed!"),{350,540,300,76},"#a8700e")
    k:alarm({value={game="petHealthPct"},op="lt",to=V(k:v("life"))},t("In Gefahr!","In danger!"),{350,276,300,76})
    return k:done()
end)

-- 16 BuffTracker: a strip of pictures without anything around it -----------------------------------------
add(16,"Effekte","Buffs",{20,16},{"Eine freistehende Bilderleiste deiner wichtigen Effekte mit Restzeit. Der Knopf öffnet Auswahl und Warnungen.","A free-standing strip of pictures: your important buffs with time left. The button opens choice and warnings."},function(t)
    local k=kit(t,"t16",{accent="#6ecbff",active="#1d4258",row=76})
    local LIST="Effekte"
    local left=q("auras","latest","endsAt",nil,ALL); left.measure.clock="until"
    local state=f("auras","latest","state",nil,ALL)
    local soon={{op="lt",to=V(k:v("warn")),color=BAD},{op="lt",to=300,color=WARN}}
    local nextEnd=q("auras","min","endsAt",{{"harmful","eq","helpful"}},ALL); nextEnd.measure.clock="until"
    k.outline=true
    k:area(0,6,930,234)
    k:table(nil,listed(LIST,nil,nil,"spell"),{ICON,col(t("Restzeit","Time left"),F(left),300,{colors=soon,empty="–"}),col(t("Stand","State"),state,300,{empty=t("fehlt","missing")})},
        {tiles=9,size=14,color=WHITE,header=false,sortable=false,empty=t("Rechts auf + klicken und Effekte wählen","Click + on the right and choose buffs")})
    k.outline=nil
    k:go(940,60,56,92,"fold",{icon="plus",label=t("Auswahl und Warnungen","Choice and warnings")})
    k:shape("round",0,258,1000,738,"#0e171d",{radius=10,stroke="#1d4258",width=1})
    k:pages({20,282,960,76},{{t("Meine Liste","My list"),"now"},{t("Alle aktiven","All active"),"all"},{t("Wählen","Choose"),"pick"},{t("Warnung","Warning"),"set"}})
    k:on("now"):area(20,374,960,880)
    k:table(nil,listed(LIST,nil,nil,"spell"),{ICON,KEY(t("Effekt","Buff"),440),col(t("Restzeit","Time left"),F(left),230,{colors=soon,empty="–",tip=t("Ein Strich heißt: fehlt, oder der Effekt läuft ohne Ende. Der Stand daneben sagt, was gilt.","A dash means missing, or the buff has no end. The state beside it says which.")}),
        col(t("Stand","State"),state,220,{empty=t("fehlt","missing")})},{empty=t("Noch keine Effekte gewählt.","No buffs chosen yet.")})
    k:num(t("bis der nächste Effekt endet","until the next buff ends"),F(nextEnd),{20,896,260,76},17,nil,{align="RIGHT",colors=soon,tip=t("Der hilfreiche Effekt mit der kürzesten Restzeit. Dauerhafte Effekte haben keine.","The helpful effect with the least time left. Permanent effects have none.")},{294,896,600,76,"LEFT"})
    k:on("all"):area(20,374,960,975)
    local helpful=S.copy(left); helpful.where={{"harmful","eq","helpful"}}
    k:table(nil,by(helpful,"spell","asc",60),{ICON,KEY(t("Aktiv","Active"),560),VALUE(t("Restzeit","Time left"),320,{colors=soon})},{empty=t("Kein Effekt mit Ablaufzeit.","No effect with a time limit.")})
    k:on("pick"):area(20,374,960,975)
    k:picker(LIST,"spell",by(q("auras","max","t",{{"harmful","eq","helpful"}},{days=7}),"spell","value",100),{ICON,KEY(t("In 7 Tagen gesehen","Seen in 7 days"),620),when(t("Zuletzt","Last"),q("auras","max","t",nil,{days=7}),260)})
    k:on("set"):area(120,390,760,975)
    k:number("warn",t("Rot unter","Red below"),60,1,3600,10,"seconds")
    k:sound()
    k:note(t("Angezeigt werden Effekte auf dir selbst. Effekte anderer Spieler zeichnet OmniView nicht auf.","These are effects on yourself. OmniView does not record the effects of other players."))
    k:on(nil):alarm({value=F(nextEnd),op="lt",to=V(k:v("warn"))},t("läuft ab","ends"),{932,166,66,66})
    return k:done(nil,{collapse={keep=244,folded=true}})
end)

-- 17 DeathRecap: a gravestone ------------------------------------------------------------------------------
local STONE={{120,900},{120,330},{128,240},{156,164},{206,100},{276,54},{360,26},{450,14},{550,14},{640,26},{724,54},{794,100},{844,164},{872,240},{880,330},{880,900}}
add(17,"Todesübersicht","Death recap",{11,18},{"Ein Grabstein: wann du zuletzt gestorben bist und wer dich davor angriff. Auf der Rückseite jeder Tod mit Angreifern und Treffern.","A gravestone: when you died last and who attacked you before. On its back every death with attackers and hits."},function(t)
    local k=kit(t,"t17",{ink="#22262b",soft="#4c545c",line="#6d757d",card="#a3abb2",accent="#22262b",active="#5d666f",activeText="#ffffff",corners="rect",size=11,row=54})
    local DEAD={{"state","eq","dead"}}
    local chosen={{"link1.state","eq","dead"},{"link1.t","eq",V(k:v("death"))}}
    -- the meter closes a fight right after the death
    local function attackers(agg,field,w) return {source="attackers",range=ALL,where=w or chosen,measure={agg=agg,field=field},joins={{source="life",time="before",within=15}}} end
    local function events(agg,field) return {source="combat_events",range=ALL,where=join(chosen,{{"eventType","contains",V(k:v("kind"))}}),measure={agg=agg,field=field},joins={{source="life",time="after",within=V(k:v("seconds"))}}} end
    k:on("front")
    k:path(STONE,"#9098a0",{stroke="#4c545c",width=3})
    local rim={}
    for i,p in ipairs(STONE) do rim[i]={math.floor(500+(p[1]-500)*0.9+0.5),math.floor(490+(p[2]-490)*0.94+0.5)} end
    k:put({type="shape",role="shape",shape="path",points=rim,stroke="#737b83",width=2})
    k:text(200,110,600,130,"R.I.P.",44,nil,{font="quest",align="CENTER"})
    k:put({type="shape",role="shape",shape="path",points={{260,256},{440,256},{500,270},{560,256},{740,256}},stroke="#4c545c",width=2})
    k:num(t("gestorben vor","died ago"),{query={source="life",range=ALL,where=DEAD,measure={agg="max",field="t",clock="since"}}},{180,326,640,78},22,nil,{empty=t("noch nie","never")},{180,282,640,44})
    k:num(t("davor griff an","attacked before"),F(attackers("latest","name",{{"link1.state","eq","dead"}})),{170,470,660,84},21,"#7d1712",{font="head",tip=t("Ein Angreifer aus dem Kampf, den dein letzter Tod beendete. Auf der Rückseite stehen alle.","An attacker from the fight your last death ended. All of them stand on the back.")},{180,424,640,44})
    k:num(t("Tode heute","Deaths today"),f("life",nil,nil,DEAD,{last="today"}),{200,590,290,86},24); k:num(t("diese Woche","this week"),f("life",nil,nil,DEAD,{last="week"}),{510,590,290,86},24)
    k:go(300,750,400,64,"who",t("Rückseite","Back side"),{shape="rect"})
    k:path({{40,900},{960,900},{960,960},{40,960}},"#59626b",{stroke="#3b4249",width=1})
    k:path({{0,1000},{0,930},{30,900},{52,944},{96,888},{120,946},{178,910},{210,950},{270,922},{330,956},{420,930},{500,958},{590,928},{660,954},{730,916},{780,950},{842,900},{872,944},{920,890},{950,946},{984,906},{1000,934},{1000,1000}},"#3f7a35")
    k:on(nil)
    local back=k:shape("round",10,8,980,984,"#8b939b",{radius=10,stroke="#4c545c",width=3}); back.visible={["not"]={variable=k:v("view"),equals="front"}}
    k:back({36,32,928,62},{{t("Angreifer","Attackers"),"who"},{t("Treffer","Hits"),"hits"},{t("Wahl","Choice"),"set"}})
    k:on("who"):area(36,110,928,975)
    k:control("select","death",t("Tod","Death"),{unit="datetime"})
    k:table(330,by(q("life","max","t",DEAD,ALL),"t","value",100),{when(t("Wann","When"),q("life","max","t",DEAD,ALL),290),col(t("Gebiet","Zone"),f("life","latest","map",DEAD,ALL),400),
        col(t("Schaden davor","Damage before"),F(by(attackers("sum","damage",{{"link1.state","eq","dead"}}),"link1.t")),270)},
        {select=k:v("death"),empty=t("Noch kein Tod aufgezeichnet.","No death recorded yet.")})
    k:table(nil,by(attackers("sum","damage"),{"name","spell"},"value",100),{KEY(t("Angreifer davor","Attackers before"),640),VALUE(t("Schaden","Damage"),300,{bar=true,barColor="#b05a50"})},
        {empty=t("Für diesen Tod sind keine Angreifer aufgezeichnet.","No attackers are recorded for this death.")})
    k:on("hits"):area(36,110,928,975)
    k:table(nil,by(events("min","link1.offset"),"seq","asc",300),{VALUE(t("Davor","Before"),170,{unit="seconds"}),col(t("Fähigkeit","Ability"),F(events("latest","ability")),270),
        col(t("Von","From"),F(events("latest","sourceName")),250),col(t("Menge","Amount"),F(events("sum","amount")),150),col(t("Art","Kind"),F(events("latest","eventType")),160)},
        {empty=t("Einzelne Treffer gibt es nur mit dem Companion.","Single hits need the Companion.")})
    k:on("set"):area(50,124,900,975)
    k:number("seconds",t("Sekunden davor","Seconds before"),15,5,30,5)
    k:choice("kind",{{t("Alles","All"),nil},{t("Schaden","Damage"),"DAMAGE"},{t("Heilung","Healing"),"HEAL"}})
    k:note(t("Es zählt nur, was vor dem Tod geschah. Was genau tödlich war, steht nur dort, wo das Spiel es nennt.","Only what happened before the death counts. What exactly was deadly is shown only where the game says so."))
    return k:done()
end)

-- 18 InterruptTracker: a bold leaderboard --------------------------------------------------------------------
add(18,"Unterbrechungen","Interrupts",{14,14},{"Eine Rangliste mit kräftigen Balken: wer in der Gruppe wie oft gegnerische Zauber unterbrochen hat.","A leaderboard with bold bars: who in the group interrupted enemy spells how often."},function(t)
    local PINK="#ff3f8e"
    local k=kit(t,"t18",{ink="#ffffff",soft="#b9a6d8",line="#4b3575",card="#2a1b47",accent=PINK,active="#6a1f4a",corners="pill",row=70})
    local where={{"meterKind","eq","interrupt"},{"amount","gt",0},{"name","contains",V(k:v("search"))}}
    local function cut(agg,field,w) return q("fight_stats",agg,field,join(where,w),k:range()) end
    k:shape("rect",0,0,1000,1000,"#1a1030",{role="background"})
    k:path({{0,0},{1000,0},{1000,96},{0,216}},PINK,{role="background"})
    k:path({{0,216},{1000,96},{1000,118},{0,238}},"#7a3cff",{role="background"})
    k:text(36,34,620,110,t("UNTERBROCHEN","INTERRUPTED"),27,WHITE,{font="fight",outline=true})
    k:num(false,zero(F(cut("sum","amount"))),{690,14,270,112},40,WHITE,{font="fight",outline=true,align="RIGHT",tip=t("Alle Unterbrechungen im Zeitraum, soweit das Spiel sie bestätigt. Betäuben zählt nicht dazu.","All interrupts in the period, as far as the game confirms them. Stuns do not count.")})
    k:on("list"):area(30,252,940,770)
    k:table(nil,by(cut("sum","amount"),"name","value",100),{KEY("",700),VALUE("",300,{bar=true,barWide=true,barColor="#7a3cff"})},{size=17,header=false,sortable=false,empty=t("Noch keine Unterbrechung in diesem Zeitraum.","No interrupts in this period yet.")})
    k:num(t("davon du","of these you"),F(cut("sum","amount",{{"own","eq",true}})),{36,790,110,84},20,PINK,{align="RIGHT"},{160,790,220,84,"LEFT"})
    k:num(t("Spieler","players"),F(cut("distinct","name")),{390,790,110,84},20,nil,{align="RIGHT"},{514,790,200,84,"LEFT"})
    k:num(t("Kämpfe","fights"),F(cut("distinct","fight")),{690,790,110,84},20,nil,{align="RIGHT"},{814,790,160,84,"LEFT"})
    k:on("boss"):area(30,252,940,880)
    local boss=cut("sum","amount"); boss.joins={{source="raw:encounter.state",time="before",within=30}}
    k:table(nil,by(boss,{"link1.name","name"},"value",100),{KEY(t("Boss · Spieler","Boss · Player"),660),VALUE(t("Erfolge","Successes"),300,{bar=true,barWide=true,barColor="#7a3cff"})},{empty=t("Keine Unterbrechungen bei Bossen.","No interrupts at bosses.")})
    k:on("course"):area(30,256,940,880)
    k:chart(nil,by(cut("sum","amount"),"day","key",30),t("Je Tag","Per day"))
    k:on("set"):area(60,270,880,885)
    k:period()
    k:control("text","search",t("Nur Spieler mit","Only players with"))
    k:note(t("Welcher Zauber unterbrochen wurde, nennt das Spiel für andere Spieler nicht.","The game does not say which spell was interrupted for other players."))
    k:on(nil)
    k:pages({30,896,940,76},{{t("Rangliste","Ranking"),"list"},{t("Bosse","Bosses"),"boss"},{t("Verlauf","History"),"course"},{t("Wahl","Choice"),"set"}})
    return k:done()
end)

-- 19 ThreatTracker: a speedometer ------------------------------------------------------------------------------
add(19,"Bedrohung","Threat",{22,13},{"Ein Tacho, der gelb und rot wird: wie nah du daran bist, dass das Ziel dich angreift. Der Knopf zeigt die ganze Gruppe.","A speedometer that turns yellow and red: how close you are to being attacked by the target. The button shows the whole group."},function(t)
    local k=kit(t,"t19",{accent="#ffb020",active="#5a3d0c",numfont="head",row=86})
    local tip=t("So nah bist du daran, dass das Ziel dich angreift. 100 % heißt: Es greift dich an. Der Wert kommt vom Spiel.","How close you are to being attacked by the target. 100 % means it attacks you. The value comes from the game.")
    k:shape("circle",4,8,436,984,"#101215",{even=true,role="background"})
    k:live("threatPct",{24,46,396,904},38,GOOD,{look="arc",thick=true,barMax=100,track="#2a2e34",tip=tip,colors={{op="ge",to=V(k:v("warn")),color=BAD},{op="ge",to=60,color=WARN}}})
    k:text(92,610,260,64,t("Bedrohung","Threat"),14,k.soft,{align="CENTER",tip=tip})
    k:live("target",{92,686,260,76},15,k.ink)
    k:go(199,796,46,102,"fold",{icon="menu",label=t("Gruppe und Warnung","Group and warning")})
    k:shape("round",466,8,530,984,"#101215",{radius=14,stroke="#5a3d0c",width=1})
    k:pages({484,40,494,86},{{t("Gruppe","Group"),"now"},{t("Warnung","Warning"),"set"}})
    k:on("now")
    k:live("threat",{484,150,494,820},14,k.ink,{align="LEFT",tip=t("Der längste Balken steht oben. Ein Pfeil zeigt, wen das Ziel angreift.","The longest bar stands on top. An arrow marks whom the target attacks.")})
    k:on("set"):area(484,156,494,970)
    k:number("warn",t("Rot ab Prozent","Red from percent"),80,1,100,5)
    k:control("switch","tank",t("Ich bin Tank: nicht warnen","I am the tank: no warning"),{value=false})
    k:sound(true)
    k:note(t("Ohne Ziel oder außerhalb eines Kampfes ist die Liste leer. Nach einem Zielwechsel beginnt sie sofort neu.","Without a target or outside a fight the list is empty. After a change of target it starts anew at once."))
    k:on(nil):alarm({all={{value={game="threatPct"},op="ge",to=V(k:v("warn"))},{["not"]={variable=k:v("tank")}},{state="group"}}},t("Zu viel!","Too much!"),{142,300,160,86})
    return k:done(nil,{collapse={x=0,y=0,w=444,h=1000,folded=true}})
end)

-- 20 CooldownTracker: free-standing bars that run out ------------------------------------------------------------
add(20,"Abklingzeiten","Cooldowns",{12,13},{"Freistehende Zeitbalken, die ablaufen: deine gewählten Fähigkeiten, bereit oder wie lange noch.","Free-standing bars that run out: your chosen abilities, ready or how long to wait."},function(t)
    local k=kit(t,"t20",{accent="#35c4e8",active="#134a59",card="#0f2229",line="#1f5262",row=74})
    local LIST="Abklingzeiten"
    local left=q("raw:cooldown.start","latest","endsAt",{{"kind","eq","spell"}},ALL); left.measure.clock="until"
    local soonest=S.copy(left); soonest.measure.agg="min"
    local ready=t("bereit","ready")
    k:on("front")
    k.outline=true
    k:area(0,0,1000,870)
    k:table(nil,listed(LIST,nil,nil,"spell"),{{show="icon",width=110},KEY("",560),col("",F(left),330,{empty=ready,color="#8ff0a4",bar=60,barWide=true,barColor="#1f7f9a",colors={{op="lt",to=5,color=WARN},{op="gt",to=0,color=WHITE}}})},
        {size=16,color=WHITE,header=false,sortable=false,empty=t("Unten Fähigkeiten wählen","Choose abilities below")})
    k:num(t("bis zur nächsten","to the next one"),F(soonest),{0,890,240,90},17,WHITE,{align="RIGHT",soft="#d6eef5",tip=t("Von allen laufenden Abklingzeiten. Die gemeinsame kurze Pause nach jedem Zauber zählt nicht.","Of all running cooldowns. The short pause every spell shares does not count.")},{256,890,420,90,"LEFT"})
    k.outline=nil
    k:go(700,896,290,82,"pick",t("Wählen","Choose"))
    k:on(nil)
    local panel=k:shape("round",0,0,1000,1000,"#0a1519",{radius=12,stroke="#1f5262",width=1}); panel.visible={["not"]={variable=k:v("view"),equals="front"}}
    k:back({28,28,944,78},{{t("Wählen","Choose"),"pick"},{t("Alle","All"),"all"},{t("Gegenstände","Items"),"items"}})
    k:on("pick"):area(28,124,944,972)
    k:picker(LIST,"spell",by(q("raw:cooldown.start","max","t",{{"kind","eq","spell"}},{days=14}),"spell","value",100),{ICON,KEY(t("Zuletzt benutzt","Used lately"),580),when(t("Zuletzt","Last"),q("raw:cooldown.start","max","t",nil,{days=14}),300)})
    k:on("all"):area(28,124,944,972)
    k:table(nil,by(left,"spell","asc",60),{ICON,KEY(t("Fähigkeit","Ability"),560),VALUE(t("Bereit in","Ready in"),320)},{empty=t("Alles ist bereit.","Everything is ready.")})
    local item=S.copy(left); item.where={{"kind","eq","item"}}
    k:on("items"):area(28,124,944,972)
    k:table(nil,by(item,"itemID","asc",60),{KEY(t("Gegenstand","Item"),640),VALUE(t("Bereit in","Ready in"),320)},{empty=t("Kein Gegenstand klingt gerade ab.","No item is on cooldown.")})
    return k:done()
end)

-- 21 FishingTracker: a look through a porthole ------------------------------------------------------------------
-- the part of a round window below the water line, with waves on top
local function water(level,high)
    local out={}
    local half=math.sqrt(1-((level-500)/470)^2)*470
    local n=16
    for i=0,n do
        local x=500-half+2*half*i/n
        out[#out+1]={math.floor(x+0.5),math.floor(level+math.sin(i*math.pi/2+(high or 0))*14+0.5)}
    end
    local a=math.asin((level-500)/470)
    for i=1,23 do
        local w=a+(math.pi-2*a)*i/24
        out[#out+1]={math.floor(500+math.cos(w)*470+0.5),math.floor(500+math.sin(w)*470+0.5)}
    end
    return out
end
add(21,"Angeln","Fishing",{12,15},{"Ein Blick durchs Bullauge: Fänge am Himmel, Wert im Wasser. Dahinter Beute, Gebiete und Verlauf.","A look through a porthole: catches in the sky, value in the water. Behind it loot, zones and history."},function(t)
    local k=kit(t,"t21",{ink="#0c2b3d",soft="#2f5a70",line="#7fb2c8",card="#d5edf6",accent="#0f6d97",active="#8fd0ea",numfont="head",row=70})
    local place={{"map","eq",V(k:v("zone"))}}
    local function loot(agg,field) local x=q("loot",agg,field,join({{"fishing","eq","fishing"}},place),k:range()); x.valuation=V(k:v("price")); return x end
    local function catch(agg,field,w) return q("fishing",agg,field,w or place,k:range()) end
    k:on("front")
    -- a porthole on a pier: everything in it keeps to one square, so the picture stays whole in every size
    k.round=true
    k:shape("circle",0,0,1000,1000,"#b98a3e",{even=true,stroke="#6b4a1a",width=2})
    k:shape("circle",30,30,940,940,"#bfe6f5",{even=true,stroke="#6b4a1a",width=2})
    k:shape("circle",672,120,130,130,"#ffe08a",{even=true})
    k:path(water(560,0),"#2f8fb8")
    -- the pier with its posts, the rod and the line
    for _,x in ipairs({128,236,344}) do k:shape("rect",x,520,24,190,"#5d3d1f") end
    k:path({{40,494},{410,494},{410,532},{34,532}},"#8a5d31",{stroke="#4b3018",width=1})
    k:path(water(640,1.6),"#1c6f98"); k:path(water(770,3.2),"#11506f")
    k:path({{372,496},{388,498},{600,338},{742,300},{741,294},{596,330}},"#4b3018")
    k:stroke(741,297,741,520,"#eef8fc",1)
    k:shape("circle",706,508,70,70,WHITE,{even=true})
    local half={}
    for i=0,12 do local w=i*math.pi/12; half[#half+1]={math.floor(741+35*math.cos(w)+0.5),math.floor(543+35*math.sin(w)+0.5)} end
    k:path(half,"#d8342a")
    k:num(t("Fänge","Catches"),F(catch()),{150,150,420,190},56,nil,{small=15,tip=t("Ein Fang ist ein geöffnetes Fenster beim Angeln, auch wenn mehrere Dinge darin lagen.","One catch is one opened fishing window, even with several things in it.")},{150,338,420,64})
    k:num(t("je Stunde","per hour"),k:hourly(F(catch()),k:range()),{170,656,310,84},22,WHITE,{soft="#cfeaf5"})
    k:num(t("Wert","Value"),F(loot("sum","value")),{520,656,310,84},22,"#ffe08a",{soft="#cfeaf5"})
    k:go(445,836,110,96,"list",{icon="menu",label=t("Beute, Gebiete, Verlauf","Loot, zones, history")})
    k.round=nil
    k:on(nil)
    local panel=k:shape("round",0,0,1000,1000,"#e9f6fb",{radius=14,stroke="#b98a3e",width=4}); panel.visible={["not"]={variable=k:v("view"),equals="front"}}
    k:back({34,34,932,74},{{t("Beute","Loot"),"list"},{t("Gebiete","Zones"),"zone"},{t("Verlauf","History"),"course"},{t("Wahl","Choice"),"set"}})
    k:on("list"):area(34,126,932,966)
    k:table(nil,by(loot("sum","quantity"),"item","value",100),{ICON,KEY(t("Gefangen","Caught"),460),VALUE(t("Menge","Quantity"),190,{bar=true,barColor="#9fd6ec"}),col(t("Wert","Value"),F(loot("sum","value")),240)},{empty=t("Noch nichts geangelt.","Nothing caught yet.")})
    k:on("zone"):area(34,126,932,966)
    k:control("select","zone",t("Nur dieses Gebiet","Only this zone"),{unit="map"})
    k:table(nil,by(catch(nil,nil,{}),"map","value",60),{KEY(t("Gebiet","Zone"),540),VALUE(t("Fänge","Catches"),200,{bar=true,barColor="#9fd6ec"}),when(t("Zuletzt","Last"),catch("max","t",{}),240)},{select=k:v("zone"),empty=t("Noch nichts geangelt.","Nothing caught yet.")})
    k:on("course"):area(34,130,932,966)
    k:chart(nil,by(q("fishing",nil,nil,place,{days=30}),"day","key",30),t("Fänge je Tag","Catches per day"))
    k:on("set"):area(44,140,912,966)
    k:period("today")
    k:price()
    k:afk()
    k:note(t("Würfe ohne Fang meldet das Spiel nicht sicher. Deshalb steht hier keine Erfolgsquote.","The game does not report casts without a catch reliably. So there is no success rate here."))
    return k:done()
end)

-- 22 PickpocketTracker: a purse with coins -----------------------------------------------------------------------
local PURSE={{360,150},{300,60},{400,96},{450,30},{520,92},{590,34},{630,98},{710,66},{650,150},{640,196},{760,270},{860,390},{930,540},{950,690},{920,820},{840,910},{700,966},{500,984},{300,966},{160,910},{80,820},{50,690},{70,540},{140,390},{240,270},{370,196}}
add(22,"Taschendiebstahl","Pickpocketing",{11,15},{"Ein praller Geldbeutel: was du aus fremden Taschen geholt hast, getrennt von normaler Beute.","A bulging purse: what you took from other pockets, apart from normal loot."},function(t)
    local k=kit(t,"t22",{ink="#f4e4ff",soft="#bfa3cf",line="#5b3a6b",card="#2b1735",accent="#e5b8ff",active="#59306d",numfont="head",row=70})
    local spell={"link1.spell","eq",V(k:v("spell"))}
    -- right after the own cast, and from a target that was not defeated
    local function pocket(source,agg,field,more)
        local x=q(source,agg,field,join({spell,{"link1.state","eq","succeeded"},{"link2.matched","eq",false}},more),k:range())
        x.joins={{source="raw:player.cast",time="before",within=3},{source="kills",left="killSeq",right="seq",mode="left"}}
        if source=="loot" then x.valuation=V(k:v("price")) end
        return x
    end
    local gold=zero(F(pocket("money","sum","income",{{"cause","in",{"loot","loot-model"}}})),"copper")
    local items=zero(F(pocket("loot","sum","value")),"copper")
    local tries=q("raw:player.cast",nil,nil,{{"spell","eq",V(k:v("spell"))},{"state","eq","succeeded"}},k:range())
    local all=op("add",gold,items)
    k:on("front")
    k:path(PURSE,"#4c2a5c",{stroke="#1e0f26",width=3})
    k:put({type="shape",role="shape",shape="path",points={{180,420},{120,560},{110,700},{150,820}},stroke="#7a4d8e",width=3})
    k:path({{350,158},{660,158},{668,206},{342,206}},"#d9a441",{stroke="#6b4a12",width=1}); k:put({type="shape",role="shape",shape="path",points={{640,190},{720,220},{700,300}},stroke="#d9a441",width=3})
    for i,c in ipairs({{640,850},{730,800},{560,880},{690,890}}) do k:shape("circle",c[1],c[2],104,80,i%2==0 and "#ffd76a" or "#f0b93a",{even=true,stroke="#8a5f12",width=2}) end
    k:num(t("erbeutet","taken"),all,{150,380,700,140},36,"#ffd76a",{outline=true,small=15,tip=t("Gold und Wert der Gegenstände. Beute besiegter Gegner zählt nicht.","Gold and value of the items. Loot of defeated enemies does not count.")},{150,520,700,64})
    k:num(t("je Stunde","per hour"),k:hourly(all,k:range()),{130,610,350,80},17); k:num(t("Versuche","attempts"),F(tries),{520,610,350,80},17)
    k:go(170,810,330,84,"list",t("Nachzählen","Count it"))
    k:on(nil)
    local panel=k:shape("round",0,0,1000,1000,"#1c0f24",{radius=14,stroke="#d9a441",width=2}); panel.visible={["not"]={variable=k:v("view"),equals="front"}}
    k:back({30,30,940,76},{{t("Beute","Loot"),"list"},{t("Opfer","Targets"),"who"},{t("Wahl","Choice"),"set"}})
    k:on("list")
    k:num(t("Gold","Gold"),gold,{30,124,300,84},16,GOLD); k:num(t("Gegenstände","Items"),items,{345,124,300,84},16,GOLD); k:num(t("Stück","Pieces"),F(pocket("loot","sum","quantity")),{660,124,300,84},16)
    k:area(30,276,940,970)
    k:table(nil,by(pocket("loot","sum","quantity"),"item","value",100),{ICON,KEY(t("Gestohlen","Stolen"),500),VALUE(t("Menge","Quantity"),160),col(t("Wert","Value"),F(pocket("loot","sum","value")),240)},{empty=t("Noch nichts gestohlen.","Nothing stolen yet.")})
    k:on("who"):area(30,124,940,970)
    k:table(nil,by(pocket("loot","sum","value"),"target","value",100),{KEY(t("Bestohlen","Robbed"),500),col(t("Stück","Pieces"),F(pocket("loot","sum","quantity")),200),VALUE(t("Wert","Value"),260)},{empty=t("Noch niemanden bestohlen.","Nobody robbed yet.")})
    k:on("set"):area(40,136,920,970)
    k:period()
    k:price()
    k:afk()
    k:number("spell",t("Nummer der Fähigkeit","Ability number"),921,1,9999999,1)
    k:note(t("921 ist „Taschendiebstahl“. Hat das Spiel eine andere Nummer dafür, steht sie in der Vorlage „Fähigkeiten“.","921 is \"Pick Pocket\". If the game uses another number, see the template \"Abilities\"."))
    return k:done()
end)

-- 23 DuelTracker: a split poster, wins against losses -------------------------------------------------------------
add(23,"Duelle","Duels",{15,18},{"Ein geteiltes Plakat: links deine Siege, rechts deine Niederlagen. Der Knopf zeigt jeden Gegner einzeln.","A split poster: your wins on the left, your losses on the right. The button shows every opponent."},function(t)
    local k=kit(t,"t23",{ink=WHITE,soft="#a9b0ba",accent="#ffd166",active="#4d4321",size=11,row=56})
    local who={{"opponent","eq",V(k:v("who"))}}
    local function duel(w,agg,field,any) return q("duels",agg,field,join(any and {} or who,w),k:range()) end
    local DONE,WON,LOST={{"stage","eq","result"}},{{"result","eq","won"}},{{"result","in",{"lost","fled"}}}
    k:path({{0,0},{580,0},{420,440},{0,440}},"#17713c",{role="background"}); k:path({{594,0},{1000,0},{1000,440},{434,440}},"#8f1f1a",{role="background"})
    k:path({{0,0},{120,0},{0,190}},"#239150",{role="background"}); k:path({{1000,440},{880,440},{1000,250}},"#b12d26",{role="background"})
    k.outline=true
    k:num(t("Siege","Wins"),F(duel(WON)),{40,70,360,220},66,WHITE,{font="fight",small=15,soft="#c9f5d8"},{40,290,360,70})
    k:num(t("Niederlagen","Losses"),F(duel(LOST)),{600,70,360,220},66,WHITE,{font="fight",small=15,soft="#ffd0cb"},{600,290,360,70})
    k:shape("circle",424,146,152,148,"#14161a",{even=true,stroke=GOLD,width=2})
    k:text(424,170,152,100,"VS",24,GOLD,{font="fight",align="CENTER"})
    k:num(t("Siegquote","Win rate"),op("div",F(duel(WON)),F(duel(DONE))),{424,310,152,60},15,WHITE,{unit="ratio",small=10,soft=WHITE,tip=t("Siege geteilt durch entschiedene Duelle. Abgebrochene Duelle zählen nicht.","Wins divided by decided duels. Duels called off do not count.")})
    k.outline=nil
    k:go(924,22,54,58,"fold",{icon="menu",label=t("Gegner und Verlauf","Opponents and history")})
    k:shape("round",0,458,1000,538,"#14161a",{radius=10,stroke="#3a3f48",width=1})
    k:pages({24,480,952,58},{{t("Gegner","Opponents"),"list"},{t("Verlauf","History"),"course"},{t("Zeitraum","Period"),"set"}})
    k:on("list"):area(24,552,952,980)
    k:table(nil,by(duel(DONE,nil,nil,true),"opponent","value",200),{KEY(t("Gegner","Opponent"),330),VALUE(t("Duelle","Duels"),140),col(t("Siege","Wins"),F(duel(WON,nil,nil,true)),130,{colors={{op="gt",to=0,color=GOOD}}}),
        col(t("Verloren","Lost"),F(duel(LOST,nil,nil,true)),160,{colors={{op="gt",to=0,color=BAD}}}),col(t("Dauer","Duration"),F(duel(DONE,"avg","seconds",true)),200,{tip=t("Durchschnitt ab dem Ende des Countdowns.","Average from the end of the countdown.")})},
        {select=k:v("who"),empty=t("Noch keine entschiedenen Duelle.","No decided duels yet.")})
    k:on("course"):area(24,552,952,980)
    k:table(nil,by(duel(DONE,"max","t"),"seq","value",200),{when(t("Wann","When"),duel(DONE,"max","t"),220),col(t("Gegner","Opponent"),F(duel(DONE,"latest","opponent")),340),
        col(t("Ergebnis","Result"),F(duel(DONE,"latest","result")),220,{colors={{op="eq",to="won",color=GOOD},{op="ne",to="won",color=BAD}}}),col(t("Dauer","Duration"),F(duel(DONE,"max","seconds")),180)},{empty=t("Noch keine entschiedenen Duelle.","No decided duels yet.")})
    k:on("set"):area(100,570,800,980)
    k:period("all")
    k:control("select","who",t("Plakat nur gegen","Poster only against"),{})
    k:num(t("Duelle ohne Ergebnis","duels without a result"),F(duel({{"result","eq","none"}},nil,nil,true)),{100,720,200,64},18,nil,{align="RIGHT",tip=t("Abgelehnt oder abgebrochen.","Declined or called off.")},{316,720,560,64,"LEFT"})
    return k:done(nil,{collapse={keep=446,folded=true}})
end)

-- 24 PvPTracker: a red pennant ---------------------------------------------------------------------------------------
add(24,"Spieler gegen Spieler","Player versus player",{23,18},{"Ein Kriegsbanner mit Todesstößen, Toden und Ehre. Der Knopf öffnet Schlachtfelder und offene Welt.","A war banner with killing blows, deaths and honor. The button opens battlegrounds and open world."},function(t)
    local k=kit(t,"t24",{accent="#e0b04a",active="#5c1712",card="#2a1110",line="#5c2a24",ink="#fbeedd",soft="#cfa894",size=11,row=58})
    local function bg(field,agg) return F(q("pvp_match",agg or "sum",field,nil,k:range())) end
    local world={{"isPlayer","eq",true}}
    local own=join(world,{{"credit","eq","own"}})
    k:shape("rect",0,14,300,26,"#8a6a3a"); k:shape("circle",0,4,24,46,"#e0b04a",{even=true}); k:shape("circle",276,4,24,46,"#e0b04a",{even=true})
    k:path({{26,40},{274,40},{274,986},{150,880},{26,986}},"#a31d18",{stroke="#e0b04a",width=2})
    k:put({type="shape",role="shape",shape="path",points={{42,40},{42,936},{150,846},{258,936},{258,40}},stroke="#e0b04a",width=1})
    k:shape("circle",96,66,108,164,"#5c0f0c",{even=true,stroke="#e0b04a",width=2}); k:icon(120,96,60,104,{symbol="skull"})
    k:num(t("Todesstöße","Killing blows"),bg("killingBlows"),{46,240,208,130},46,WHITE,{font="fight",outline=true,small=12,soft="#ffd9b0",tip=t("Auf Schlachtfeldern: nur Gegner, die du selbst getötet hast. Ehrenhafte Siege stehen getrennt.","In battlegrounds: only enemies you killed yourself. Honorable kills stand apart.")},{46,366,208,50})
    k:num(t("Tode","Deaths"),bg("deaths"),{46,432,100,80},22,nil,{font="fight",soft="#ffd9b0"}); k:num(t("je Tod","per death"),op("div",bg("killingBlows"),bg("deaths")),{154,432,100,80},22,nil,{unit="number",font="fight",soft="#ffd9b0",tip=t("Todesstöße je eigenem Tod. Ohne einen Tod steht hier ein Strich.","Killing blows per own death. Without a death there is a dash.")})
    k:stroke(70,574,230,574,"#e0b04a",1)
    k:num(t("Ehre","Honor"),bg("honor"),{46,586,208,88},26,"#ffd98a",{font="fight",soft="#ffd9b0",small=12})
    k:go(128,752,44,66,"fold",{icon="menu",label=t("Schlachtfelder und offene Welt","Battlegrounds and open world")})
    k:shape("round",320,8,676,984,"#1c0d0c",{radius=10,stroke="#5c2a24",width=1})
    k:pages({338,34,640,66},{{t("Schlachtfeld","Battleground"),"bg"},{t("Offene Welt","Open world"),"world"},{t("Angreifer","Attackers"),"seen"},{t("Zeitraum","Period"),"set"}})
    k:on("bg"):area(338,116,640,976)
    k:table(nil,by(q("pvp_match",nil,nil,nil,k:range()),"name","value",50),{KEY(t("Schlachtfeld","Battleground"),300),VALUE(t("Spiele","Matches"),120),col(t("Stöße","Blows"),bg("killingBlows"),120),
        col(t("Ehrenhaft","Honorable"),bg("honorableKills"),160),col(t("Tode","Deaths"),bg("deaths"),110),col(t("Ehre","Honor"),bg("honor"),160)},{empty=t("Kein Schlachtfeld in diesem Zeitraum.","No battleground in this period.")})
    k:on("world"):area(338,250,640,976)
    k:num(t("besiegte Spieler","players defeated"),f("kills",nil,nil,own,k:range()),{338,116,205,72},18,GOOD); k:num(t("ehrenhaft heute","honorable today"),f("raw:pvp.stats","latest","sessionHK",nil,ALL),{555,116,205,72},18); k:num(t("ehrenhaft gesamt","honorable in total"),f("raw:pvp.stats","latest","hk",nil,ALL),{772,116,205,72},18)
    k:table(nil,by(q("kills",nil,nil,world,k:range()),"name","value",200),{KEY(t("Besiegter Spieler","Defeated player"),520),VALUE(t("Mal","Times"),180),when(t("Zuletzt","Last"),q("kills","max","t",world,k:range()),240)},{empty=t("Noch keinen Spieler besiegt.","No player defeated yet.")})
    k:on("seen"):area(338,116,640,976)
    k:table(nil,by(q("attackers","sum","damage",{{"isPlayer","eq",true}},k:range()),"name","value",200),{KEY(t("Hat dich angegriffen","Attacked you"),480),VALUE(t("Schaden","Damage"),240,{bar=true,barColor="#7a1d18"}),when(t("Zuletzt","Last"),q("attackers","max","t",{{"isPlayer","eq",true}},k:range()),240)},
        {empty=t("Kein Spieler hat dich angegriffen.","No player attacked you.")})
    k:on("set"):area(338,120,640,976)
    k:period("week")
    k:chart(nil,by(q("pvp_match","sum","honor",nil,{days=30}),"day","key",30),t("Ehre je Tag","Honor per day"))
    return k:done(nil,{collapse={x=0,y=0,w=302,h=1000,folded=true}})
end)

-- 25 TravelTracker: a road sign with the speed limit beside it -------------------------------------------------------
add(25,"Unterwegs","Travel",{16,15},{"Ein Straßenschild: deine Strecken nach Gebiet, daneben dein Tempo auf einem runden Schild.","A road sign: your distances by zone, your speed on a round sign beside it."},function(t)
    local k=kit(t,"t25",{ink=WHITE,soft="#c4e6d2",line="#ffffff",card="#0a5c34",accent=WHITE,active="#ffffff",activeText="#0a5c34",numfont="head",radius=4,row=66})
    local place={{"map","eq",V(k:v("zone"))}}
    local function move(agg,field,w) return q("movement",agg,field,w or place,k:range()) end
    local yards,time=F(move("sum","yards")),{query={source="span_time",range=k:range(),span={of={MOVE}}}}
    k:shape("rect",176,820,38,180,"#8c949b",{role="background"}); k:shape("rect",786,820,38,180,"#8c949b",{role="background"})
    k:shape("round",0,60,1000,800,"#0b6e3f",{radius=14,role="background"})
    k:put({type="shape",role="background",shape="round",x=16,y=80,w=968,h=760,radius=11,stroke=WHITE,width=3})
    k:shape("circle",776,0,224,310,"#d2261f",{even=true}); k:shape("circle",808,44,160,222,WHITE,{even=true})
    k:live("speedPct",{808,96,160,116},19,"#141414",{font="head",tip=t("Dein Tempo jetzt. 100 % ist normales Laufen.","Your speed now. 100 % is normal running.")})
    k:on("front")
    k:num(t("Yards zurückgelegt","yards covered"),yards,{46,104,330,130},34,nil,{align="LEFT",tip=t("Gelaufene, gerittene und geschwommene Strecke. Teleport, Flug und Gebietswechsel zählen nicht.","Distance walked, ridden and swum. Teleports, flights and zone changes do not count.")},{46,232,330,54,"LEFT"})
    k:num(t("in Bewegung","on the move"),time,{400,150,350,80},19,nil,{unit="seconds",align="LEFT"},{400,232,350,54,"LEFT"})
    k:stroke(40,312,960,312,WHITE,2)
    k:area(46,330,908,716)
    local top=by(move("sum","yards",{}),"map","value",4)
    k:table(nil,top,{KEY("",680),VALUE("",320)},{size=19,header=false,sortable=false,empty=t("Noch keine Wege.","No trails yet.")})
    k:go(46,738,280,76,"zone",t("Gebiete","Zones")); k:go(340,738,280,76,"kind",t("Flüge, Sprünge","Flights, jumps")); k:go(634,738,320,76,"course",t("Verlauf","History"))
    k:on(nil)
    k:back({46,108,700,72},{{t("Gebiete","Zones"),"zone"},{t("Art","Kind"),"kind"},{t("Verlauf","History"),"course"},{t("Zeit","Time"),"set"}})
    k:on("zone"):area(46,196,908,816)
    k:control("select","zone",t("Nur","Only"),{unit="map",w=700})
    k:table(nil,by(move("sum","yards",{}),"map","value",80),{KEY(t("Gebiet","Zone"),560),VALUE(t("Yards","Yards"),400,{bar=true,barColor="#148a50"})},{select=k:v("zone"),empty=t("Noch keine Wege.","No trails yet.")})
    k:on("kind")
    for i,m in ipairs({{t("Sprünge","jumps"),F(move("sum","jumps"))},{t("in der Luft","in the air"),F(move("sum","airSeconds"))},{t("tiefe Stürze","long falls"),F(move("sum","longFalls"))},
        {t("Flüge","flights"),f("money",nil,nil,{{"cause","eq","taxi"},{"expense","gt",0}},k:range())},{t("Flugkosten","flight costs"),f("money","sum","expense",{{"cause","eq","taxi"}},k:range())},
        {t("Gebiete besucht","zones visited"),f("zones","distinct","zone",nil,k:range())}}) do
        k:num(m[1],m[2],{46+((i-1)%3)*310,330+math.floor((i-1)/3)*190,290,100},24)
    end
    k:area(46,716,908,820)
    k:note(t("Deine Wege auf der Karte zeigt „Meine Wege: heute und gestern“ aus der Bibliothek.","\"My trails: today and yesterday\" from the library shows your ways on the map."))
    k:on("course"):area(46,320,908,820)
    k:chart(nil,by(q("movement","sum","yards",place,{days=30}),"day","key",30),t("Yards je Tag","Yards per day"))
    k:on("set"):area(100,380,800,820)
    k:period()
    return k:done()
end)

-- 26 SessionTracker: a ring divided by what you did ---------------------------------------------------------------------
add(26,"Spielzeit","Play time",{11,16},{"Ein Ring, der zeigt, womit du deine Spielzeit verbracht hast: Kampf, Bewegung, Ruhe und AFK.","A ring that shows how you spent your play time: fighting, moving, resting and AFK."},function(t)
    local k=kit(t,"t26",{accent=BLUE,numfont="head",row=66})
    -- each second belongs to exactly one part: AFK before combat before movement before rest
    local function span(of,minus) return zero({query={source="span_time",range=k:range(),span={of=of,mode=#of>1 and "intersect" or nil,minus=minus}}},"seconds") end
    local function pick(with,without) return {switch=k:v("afk"),cases={["true"]=with},default=without} end
    local afk=pick(span({PLAY,AFK}),num(0,"seconds"))
    local fight=pick(span({PLAY,FIGHT},{AFK}),span({PLAY,FIGHT}))
    local move=pick(span({PLAY,MOVE},{FIGHT,AFK}),span({PLAY,MOVE},{FIGHT}))
    local rest=pick(span({PLAY},{AFK,FIGHT,MOVE}),span({PLAY},{FIGHT,MOVE}))
    local total=span({PLAY})
    local FIGHTING,MOVING,RESTING,AWAY="#ff6b5e","#5aa9ff","#7ddc93","#98a1af"
    k:on("front")
    k:put({type="stack",look="ring",thick=true,legend=false,x=0,y=0,w=1000,h=890,size=12,color=k.ink,unit="seconds",tip=t("Alle Teile zusammen ergeben genau die erfasste Spielzeit. Zeit ohne Aufzeichnung, etwa ein Ladebildschirm, fehlt.","All parts together are exactly the recorded play time. Time without a recording, such as a loading screen, is missing."),
        parts={{title=t("Kampf","Fighting"),color=FIGHTING,formula=fight},{title=t("Bewegung","Moving"),color=MOVING,formula=move},{title=t("Ruhe","Resting"),color=RESTING,formula=rest},{title="AFK",color=AWAY,formula=afk}}})
    k:num(t("gespielt","played"),total,{250,350,500,120},25,WHITE,{outline=true,soft=WHITE,small=13})
    k:go(444,552,112,98,"now",{icon="menu",label=t("Zahlen, Verlauf, Zeitraum","Numbers, history, period")})
    for i,m in ipairs({{t("Kampf","Fight"),FIGHTING},{t("Weg","Move"),MOVING},{t("Ruhe","Rest"),RESTING},{"AFK",AWAY}}) do k:text(10+(i-1)*248,916,236,70,m[1],14,m[2],{align="CENTER",outline=true}) end
    k:on(nil)
    local panel=k:shape("round",0,0,1000,1000,"#12161c",{radius=14,stroke="#2f3743",width=1}); panel.visible={["not"]={variable=k:v("view"),equals="front"}}
    k:back({30,30,940,72},{{t("Zahlen","Numbers"),"now"},{t("Verlauf","History"),"course"},{t("Zeitraum","Period"),"set"}})
    k:on("now")
    local login={query={source="raw:session.started",range=ALL,measure={agg="max",field="t",clock="since"}}}
    for i,m in ipairs({{t("Erfasste Spielzeit","Recorded play time"),total,WHITE},{t("Im Kampf","Fighting"),fight,FIGHTING},{t("In Bewegung","Moving"),move,MOVING},{t("In Ruhe","Resting"),rest,RESTING},{"AFK",afk,AWAY},
        {t("Kampfanteil","Share of fighting"),op("div",fight,total),k.ink,"ratio"},{t("Kämpfe","Fights"),f("combat_intervals",nil,nil,nil,k:range()),k.ink},{t("Seit dem Einloggen","Since login"),login,k.ink}}) do
        k:num(m[1],m[2],{520,130+(i-1)*104,430,84},18,m[3],{unit=m[4],align="RIGHT",small=13},{50,130+(i-1)*104,460,84,"LEFT"})
        k:stroke(50,220+(i-1)*104,950,220+(i-1)*104)
    end
    k:on("course"):area(30,124,940,970)
    k:chart(nil,by({source="activity",range={days=30}},"day","key",30),t("Spielzeit je Tag","Play time per day"))
    k:on("set"):area(40,136,920,970)
    k:period()
    k:control("switch","afk",t("AFK getrennt zeigen","Show AFK apart"),{value=true})
    return k:done()
end)

-- 27 ReputationTracker: a tall ladder in blue and gold ---------------------------------------------------------------------
add(27,"Ruf","Reputation",{11,20},{"Eine hohe Tafel in Blau und Gold: jede Fraktion mit Fortschrittsbalken, Ruf je Stunde und wann die nächste Stufe erreicht ist.","A tall board in blue and gold: every faction with its progress bar, reputation per hour and when the next level is reached."},function(t)
    local k=kit(t,"t27",{ink="#f3ead2",soft="#a9b4d6",line="#c79a3b",card="#142655",accent="#e7bd5c",active="#2b468f",size=11,row=50,corners="rect"})
    local LISTED={"list","eq","faction"}
    local NOW={LISTED,{"current","eq",true}}
    local one={{"name","eq",V(k:v("faction"))}}
    local range={hours=V(k:v("hours"))}
    local function plan(w)
        local value,full=f("standings","latest","value",join(NOW,w),ALL),f("standings","latest","maximum",join(NOW,w),ALL)
        -- a loss gives no time to the goal, just like no gain at all
        local gain=f("standings","sum","gain",join({LISTED},w),range)
        local hour,up=rate("per_hour",gain,range),rate("per_hour",op("max",num(0),gain),range)
        local rest=op("max",num(0),op("sub",op("max",full,V(k:v("goal"))),value))
        return value,full,hour,op("div",op("mul",rest,num(3600)),up),rest
    end
    local value,full,hour,eta=plan(one)
    k:shape("rect",0,0,1000,1000,"#0c1738",{role="background",stroke="#c79a3b",width=3})
    k:put({type="shape",role="background",shape="rect",x=18,y=12,w=964,h=976,stroke="#6e5622",width=1})
    k:path({{120,24},{880,24},{836,60},{880,98},{120,98},{164,60}},"#c79a3b",{role="background"})
    k:text(170,28,660,66,t("Ansehen","Reputation"),22,"#1a1204",{font="quest",align="CENTER"})
    k:pages({40,110,920,48},{{t("Fraktionen","Factions"),"list"},{t("Verlauf","History"),"course"},{t("Ziel","Goal"),"set"}})
    k:on("list"):area(40,170,920,760)
    local v2,f2,h2,e2=plan()
    k:table(nil,by(q("standings","latest","value",NOW,ALL),"name","key",100),{KEY(t("Fraktion","Faction"),470),col(t("Stufe","Level"),op("div",v2,f2),200,{unit="ratio",bar=1,barWide=true,barColor="#2b468f"}),
        col(t("Gewinn","Gain"),f("standings","sum","gain",{LISTED},range),150,{colors={{op="gt",to=0,color=GOOD},{op="lt",to=0,color=BAD}}}),col(t("noch","left"),e2,180,{unit="seconds",tip=t("Zeit bis zur nächsten Stufe beim jetzigen Tempo.","Time to the next level at the present speed.")})},
        {size=12,select=k:v("faction"),empty=t("Noch keine Fraktionen aufgezeichnet.","No factions recorded yet.")})
    k:on("course"):area(40,170,920,760)
    k:chart(280,by(q("standings","sum","gain",join({LISTED},one),{days=30}),"day","key",30),t("Gewinn je Tag","Gain per day"),{color=GOOD})
    k:table(nil,by(q("standings","max","t",{LISTED,{"gain","ne",0},one[1]},{days=30}),"seq","value",200),{when(t("Wann","When"),q("standings","max","t",nil,{days=30}),280),
        col(t("Änderung","Change"),f("standings","sum","gain",nil,{days=30}),220,{colors={{op="gt",to=0,color=GOOD},{op="lt",to=0,color=BAD}}}),col(t("Neuer Stand","New value"),f("standings","latest","value",nil,{days=30}),240)},
        {empty=t("In der Liste eine Fraktion anklicken.","Click a faction in the list.")})
    k:on("set"):area(40,176,920,760)
    k:number("hours",t("Letzte Stunden","Last hours"),3,1,168,1)
    k:number("goal",t("Eigenes Ziel","Own goal"),0,0,100000,500)
    k:note(t("Ziel 0 rechnet bis zur nächsten Stufe.","Goal 0 counts to the next level."))
    -- the chosen faction at the foot of the board
    k:on(nil):area(40,782,920,832)
    k:stroke(40,772,960,772)
    k:control("select","faction",nil,{empty="none",style={shape="none"},align="CENTER"})
    k:num(t("Ruf","Reputation"),value,{40,838,920,64},14,"#e7bd5c",{barMax=full,number=false,tip=t("Punkte auf dieser Stufe. Die Fraktion wählst du in der Liste.","Points on this level. Choose the faction in the list.")},{40,906,300,40})
    k:num(false,value,{40,838,920,64},15,WHITE,{outline=true})
    k:num(t("je Stunde","per hour"),hour,{350,904,130,44},14,nil,{align="RIGHT"},{490,906,160,42,"LEFT"})
    k:num(t("bis zum Ziel","to the goal"),eta,{610,904,150,44},14,nil,{unit="seconds",align="RIGHT",tip=t("Fehlender Ruf geteilt durch den Ruf je Stunde. Ohne Gewinn steht hier ein Strich.","Missing reputation divided by the reputation per hour. A dash without gain.")},{770,906,190,42,"LEFT"})
    return k:done()
end)

-- 28 SpellCounter: a neon equalizer --------------------------------------------------------------------------------------------
add(28,"Fähigkeiten","Abilities",{17,13},{"Leuchtende Balken wie bei einer Musikanlage: wie oft du deine Fähigkeiten einsetzt. Dahinter jede einzeln.","Glowing bars like on a stereo: how often you use your abilities. Behind it each of them."},function(t)
    local CYAN,PINK="#25e6ff","#ff2fb3"
    local k=kit(t,"t28",{ink="#eafcff",soft="#7fa6b8",line="#26304f",card="#11142a",accent=CYAN,active="#3a0f4e",corners="pill",row=72})
    local one={{"spell","eq",V(k:v("spell"))}}
    local function cast(w,agg,field) return q("raw:player.cast",agg,field,join({{"state","eq","succeeded"}},w),k:range()) end
    k:shape("round",0,0,1000,1000,"#07071a",{radius=10,role="background",stroke=PINK,width=2})
    k:on("front")
    k:put({type="chart",x=20,y=330,w=960,h=560,color=PINK,bars=true,query=by(q("raw:player.cast",nil,nil,join({{"state","eq","succeeded"}},one),{hours=24}),"hour","key",24)})
    k:num(t("Einsätze","uses"),F(cast(one)),{30,26,330,190},58,CYAN,{font="fight",align="LEFT",small=14,tip=t("Erfolgreiche eigene Einsätze. Ein Schaden über Zeit zählt einmal, nicht je Tick.","Successful own uses. Damage over time counts once, not per tick.")},{34,216,330,66,"LEFT"})
    local fights=cast(one); fights.span={of={FIGHT}}
    k:num(t("je Kampfminute","per combat minute"),rate("per_minute",F(fights),k:range(),{of={FIGHT}}),{400,60,270,120},30,WHITE,{font="fight"},{400,190,270,60}); k:num(t("verschiedene","different ones"),F(cast(nil,"distinct","spell")),{690,60,210,120},30,WHITE,{font="fight"},{690,190,210,60})
    k:text(30,900,560,72,t("letzte 24 Stunden mit Einsätzen","last 24 hours with uses"),11,k.soft)
    k:go(640,896,330,76,"list",t("Jede einzeln","Each of them"))
    k:on(nil)
    k:back({28,34,944,80},{{t("Liste","List"),"list"},{t("Misslungen","Failed"),"fail"},{t("Verlauf","History"),"course"},{t("Wahl","Choice"),"set"}})
    k:on("list"):area(28,134,944,970)
    k:table(nil,by(cast(),"spell","value",200),{ICON,KEY(t("Fähigkeit","Ability"),380),VALUE(t("Einsätze","Uses"),180,{bar=true,barWide=true,barColor="#4b1466"}),col(t("Je Stunde","Per hour"),k:hourly(F(cast()),k:range()),160),when(t("Zuletzt","Last"),cast(nil,"max","t"),200)},
        {select=k:v("spell"),empty=t("Noch nichts eingesetzt.","Nothing used yet.")})
    k:on("fail"):area(28,134,944,970)
    local bad={{"state","eq","interrupted"}}
    k:table(nil,by(q("raw:player.cast",nil,nil,bad,k:range()),"spell","value",100),{ICON,KEY(t("Unterbrochen","Interrupted"),560),VALUE(t("Mal","Times"),320,{bar=true,barColor="#4b1466"})},{empty=t("Nichts wurde unterbrochen.","Nothing was interrupted.")})
    k:on("course"):area(28,140,944,970)
    k:chart(nil,by(q("raw:player.cast",nil,nil,join({{"state","eq","succeeded"}},one),{days=14}),"day","key",14),t("Einsätze je Tag","Uses per day"))
    k:on("set"):area(80,150,840,970)
    k:period()
    k:control("select","spell",t("Vorne nur","On the front only"),{unit="spell"})
    k:afk()
    k:note(t("Gezählt werden deine eigenen Fähigkeiten. Die anderer Spieler nennt das Spiel nicht vollständig.","Your own abilities are counted. The game does not fully report those of other players."))
    return k:done()
end)

-- 29 RollTracker: a felt table with a die ----------------------------------------------------------------------------------------
add(29,"Würfelbeute","Loot rolls",{15,15},{"Ein Spieltisch mit Würfel: dein letzter Wurf, was du gewonnen hast und wer die letzten Runden holte.","A gaming table with a die: your last roll, what you won and who took the last rounds."},function(t)
    local k=kit(t,"t29",{ink="#f4f7ee",soft="#a9cdb3",line="#2f7a4b",card="#0f4527",accent="#ffd76a",active="#a83226",corners="pill",numfont="head",row=66})
    local good={{"quality","ge",V(k:v("quality"))}}
    local OWN={{"own","eq",true}}
    local function roll(w,agg,field) return q("rolls",agg,field,join(good,w),k:range()) end
    local won=join(OWN,{{"won","eq",true}})
    k:shape("round",0,0,1000,1000,"#5a3218",{radius=24,role="background",stroke="#2e180a",width=2})
    k:shape("round",26,28,948,944,"#14603a",{radius=20,role="background",stroke="#0b3a22",width=2})
    k:on("front")
    k:shape("round",82,104,250,328,"#0d4227",{radius=18})
    k:shape("round",66,84,250,328,"#fbfaf4",{radius=18,stroke="#c9c5b4",width=1})
    for _,p in ipairs({{90,114},{264,114},{90,356},{264,356}}) do k:shape("circle",p[1],p[2],28,28,"#b3261e",{even=true}) end
    k:num(false,F(roll({OWN[1],{"rolled","gt",0}},"latest","rolled")),{70,160,242,176},44,"#1b1b1b",{tip=t("Dein letzter Wurf.","Your last roll.")})
    k:text(66,424,250,56,t("dein letzter Wurf","your last roll"),12,k.soft,{align="CENTER"})
    k:num(t("Gewonnen","Won"),F(roll(won)),{360,84,280,150},42,"#ffd76a",{small=14,tip=t("Gewonnene Würfe. Ob der Gegenstand angekommen ist, siehst du in der Beute.","Rolls you won. Whether the item arrived is shown in the loot.")})
    k:num(t("Runden","Rounds"),F(roll(nil,"distinct","rollID")),{660,84,280,150},42,nil,{small=14})
    k:num(t("mitgewürfelt","rolled along"),F(roll(join(OWN,{{"rollChoice","ne","pass"}}))),{360,330,280,90},22); k:num(t("gepasst","passed"),F(roll(join(OWN,{{"rollChoice","eq","pass"}}))),{660,330,280,90},22)
    k:stroke(66,506,934,506,"#2f7a4b",2)
    k:area(66,522,868,850)
    k:table(nil,by(roll(nil,"max","t"),"rollID","value",200),{when(t("Wann","When"),roll(nil,"max","t"),190),col(t("Gegenstand","Item"),F(roll(nil,"latest","item")),280),
        col(t("Wahl","Choice"),F(roll(OWN,"latest","rollChoice")),150),col(t("Wurf","Roll"),F(roll(OWN,"max","rolled")),110),col(t("Gewinner","Winner"),F(roll({{"won","eq",true}},"latest","player")),240,{empty=t("offen","open"),color="#ffd76a"})},
        {empty=t("In diesem Zeitraum wurde nicht gewürfelt.","No rolls in this period.")})
    k:on("all"):area(66,84,868,850)
    k:table(nil,by(roll(nil,"max","rolled"),{"rollID","player"},"key",300),{KEY(t("Runde · Spieler","Round · Player"),400),col(t("Wahl","Choice"),F(roll(nil,"latest","rollChoice")),200),VALUE(t("Wurf","Roll"),160),col(t("Gewonnen","Won"),F(roll({{"won","eq",true}})),200,{colors={{op="gt",to=0,color="#ffd76a"}}})},
        {empty=t("In diesem Zeitraum wurde nicht gewürfelt.","No rolls in this period.")})
    k:on("set"):area(100,110,800,850)
    k:period("week")
    k:choice("quality",{{t("Alle","Any"),nil},{t("Ab grün","Green up"),2},{t("Ab blau","Blue up"),3},{t("Ab lila","Purple up"),4}})
    k:on(nil)
    k:pages({66,872,868,72},{{t("Tisch","Table"),"front"},{t("Alle Würfe","All rolls"),"all"},{t("Wahl","Choice"),"set"}})
    return k:done()
end)

-- 30 PlayerHistory: an identity card to leaf through --------------------------------------------------------------------------------
add(30,"Spielerbegegnungen","Players met",{17,13},{"Ein Ausweis zum Blättern: wen du getroffen hast, mit Figur, Gilde und wann zuletzt.","An identity card to leaf through: whom you met, with figure, guild and when last."},function(t)
    local k=kit(t,"t30",{ink="#17233a",soft="#5d6c86",line="#9fb0c8",card="#eef3f9",accent="#2a4fa3",active="#c6d6f0",radius=3,row=70})
    local where={{"name","contains",V(k:v("search"))}}
    local function met(agg,field,w) return q("players",agg,field,w or where,k:range()) end
    local one={{"guid","eq",V(k:v("who"))}}
    local function fact(agg,field) return f("players",agg,field,one,ALL) end
    k:shape("round",0,0,1000,1000,"#dbe5f1",{radius=14,role="background",stroke="#8095b5",width=2})
    k:put({type="shape",role="background",shape="path",points={{3,120},{997,120},{997,30},{990,14},{980,4},{20,4},{10,14},{3,30}},closed=true,fill="#2a4fa3"})
    k:on("front")
    k:text(36,22,640,84,t("AUSWEIS","IDENTITY CARD"),18,WHITE,{font="head"})
    k:icon(900,26,60,78,{symbol="star"})
    -- the lines the values are written on, as on a real card
    k:stroke(340,276,968,276,"#a9bbd3",1)
    for i=0,2 do k:stroke(340,416+i*142,968,416+i*142,"#c3d2e6",1) end
    k:shape("rect",32,160,270,560,"#a9bbd3",{stroke="#2a4fa3",width=1})
    k:put({type="model",x=36,y=166,w=262,h=548,model={who="name",name=V(k:v("who"))},visible={all={{variable=k:v("view"),equals="front"},{variable=k:v("figure")}}}})
    k:num(t("Name","Name"),fact("latest","name"),{340,190,620,90},27,nil,{font="head",align="LEFT",small=10},{340,150,300,46})
    for i,m in ipairs({{t("Klasse","Class"),fact("latest","class")},{t("Stufe","Level"),fact("latest","level")},{t("Volk","Race"),fact("latest","race")},{t("Gilde","Guild"),fact("latest","guild")},
        {t("Begegnungen","Encounters"),fact()},{t("Zuletzt gesehen","Last seen"),fact("max","t"),"datetime"}}) do
        local x,y=340+((i-1)%2)*320,296+math.floor((i-1)/2)*142
        k:num(m[1],m[2],{x,y+44,300,76},16,nil,{unit=m[3],align="LEFT",small=10},{x,y,300,44})
    end
    k:put({type="control",control="button",var=k:v("prev"),x=32,y=736,w=130,h=76,size=12,label=t("Vorheriger","Previous"),style={icon="left",show="icon"},actions={{next=k:v("who"),by=-1}}})
    k:put({type="control",control="button",var=k:v("following"),x=172,y=736,w=130,h=76,size=12,label=t("Nächster","Next"),style={icon="right",show="icon"},actions={{next=k:v("who"),by=1}}})
    k:go(660,736,300,76,"list",t("Alle zeigen","Show all"))
    k:stroke(0,836,1000,836,"#8095b5",1)
    k:text(36,850,928,56,"OMNIVIEW<<AZEROTH<<<<<<<<<<<<<<<<<<<<<<<<<<<<<",15,"#33456a",{font="text"})
    k:text(36,908,928,56,"<<<<<FOREVER<<1601<<<<<<<<<<<<<<<<<<<<<<<<<<<",15,"#33456a",{font="text"})
    k:on(nil)
    k:back({28,26,944,78},{{t("Getroffen","Met"),"list"},{t("Gruppen","Groups"),"group"},{t("Wahl","Choice"),"set"}})
    k:on("list"):area(28,140,944,900)
    k:control("text","search",t("Suchen","Search"))
    k:table(nil,by(met("max","t"),"guid","value",200),{col(t("Name","Name"),F(met("latest","name")),260),col(t("Stufe","Level"),F(met("latest","level")),100),col(t("Klasse","Class"),F(met("latest","class")),160),
        col(t("Gilde","Guild"),F(met("latest","guild")),230),when(t("Zuletzt","Last"),met("max","t"),190),col(t("Mal","Times"),F(met()),80)},{select=k:v("who"),empty=t("In diesem Zeitraum niemanden gesehen.","Nobody seen in this period.")})
    k:num(t("verschiedene Spieler","different players"),F(met("distinct","guid")),{28,908,110,70},16,nil,{align="RIGHT"},{150,908,300,70,"LEFT"}); k:num(t("Begegnungen","encounters"),F(met()),{430,908,110,70},16,nil,{align="RIGHT"},{552,908,200,70,"LEFT"})
    k:num(t("aus Gruppen","from groups"),f("groupmates","distinct","name",nil,k:range()),{700,908,100,70},16,nil,{align="RIGHT"},{812,908,180,70,"LEFT"})
    k:on("group"):area(28,140,944,970)
    k:table(nil,by(q("groupmates","max","t",nil,ALL),"name","value",300),{KEY(t("Mit dir in einer Gruppe","In a group with you"),400),col(t("Klasse","Class"),f("groupmates","latest","class",nil,ALL),200),col(t("Stufe","Level"),f("groupmates","latest","level",nil,ALL),110),
        when(t("Zuletzt","Last"),q("groupmates","max","t",nil,ALL),230)},{empty=t("Noch keine Gruppe aufgezeichnet.","No group recorded yet.")})
    k:on("set"):area(80,150,840,970)
    k:period("today")
    k:control("select","who",t("Auf dem Ausweis","On the card"),{empty="none"})
    k:control("switch","figure",t("Figur zeigen","Show the figure"),{value=true})
    k:note(t("Die Figur erscheint nur, wenn OmniView diesen Spieler inspiziert hat. Sonst steht dort, dass kein Aussehen vorliegt.","The figure appears only when OmniView has inspected this player. Otherwise it says that no look is recorded."))
    return k:done()
end)

-- R4-241 (owner 22.12.2026): displays around a slot. Drag an item or an ability in and everything on them follows it ------------
local SLOTS={topic="slot"}
function Kit:slot(name,x,y,w,h,label,more)
    return self:put(mix({type="control",control="select",display="slot",unit="item",var=self:v(name),label=label,x=x,y=y,w=w,h=h,size=self.size,color=self.ink,font=self.font,
        style={shape="round",radius=5,fill="#10131a",border=self.line,borderWidth=2,hover={border=self.accent}}},more))
end
-- what is known about the item in a slot
local function priceOf(id) return f("raw:price.external","latest","price",{{"itemID","eq",id}},ALL) end
local function owned(id,place) return f("bag_items","sum","quantity",{{"item","eq",id},{"bagPlace","eq",place or "carried"}},ALL) end
local function looted(id,range,field) return f("loot","sum",field or "quantity",{{"item","eq",id}},range) end
local function vendorOf(id)
    local function both(field) return op("add_available",looted(id,ALL,field),f("bag_items","sum",field,{{"item","eq",id}},ALL)) end
    return op("div",both("vendorValue"),both("quantity"))
end
-- the name of what lies in a slot
function Kit:called(slot,x,y,w,h,size,color,more)
    return self:put(mix({type="value",x=x,y=y,w=w,h=h,formula=V(self:v(slot)),unit=more and more.unit or "item",size=size,color=color or self.ink,align="CENTER",font=self.font,visible=not self.tab and {variable=self:v(slot)} or nil},more))
end

-- 31 Price lens: a magnifying glass; what it stands on is told beside it
add(31,"Preislupe","Price lens",{22,13},{"Eine Lupe für jeden Gegenstand: hineinziehen und Preis, Preisverlauf, Vorrat und Funde der Woche ablesen.","A magnifying glass for any item: drag it in and read price, price history, stock and what you found this week."},function(t)
    local k=kit(t,"t31",{ink="#f3ecd9",soft="#b7a98a",line="#5a4a2c",card="#2a2318",accent="#e5b75a",active="#5a4418",numfont="head",row=80})
    local it=V(k:v("item"))
    k:shape("round",430,20,566,960,"#1d1810",{radius=14,stroke="#5a4a2c",width=1})
    k:path({{322,742},{352,712},{470,930},{462,968},{436,976}},"#6b4522",{stroke="#3a2410",width=2})
    k:shape("circle",4,8,400,880,"#c99a3d",{even=true,stroke="#6d4d16",width=2})
    k:shape("circle",26,56,356,784,"#17323c",{even=true,stroke="#6d4d16",width=2})
    k:path({{84,330},{120,220},{170,150},{182,170},{136,240},{102,340}},"#3b6673")
    k:slot("item",146,170,116,256,t("Gegenstand hierher ziehen","Drag an item here"))
    k:called("item",70,440,268,86,13)
    k:num(t("je Stück im Auktionshaus","each at the auction house"),priceOf(it),{70,526,268,130},25,"#ffd76a",{small=10,tip=t("Der letzte Preis, den dein Preis-Add-on (Auctionator oder TSM) zu diesem Gegenstand kannte.","The last price your price add-on (Auctionator or TSM) knew for this item.")})
    k:pages({450,52,526,88},{{t("Überblick","Overview"),"front"},{t("Preisverlauf","Price history"),"price"},{t("Gefunden","Found"),"found"}})
    k:on("front")
    local w=170
    k:num(t("in den Taschen","in your bags"),owned(it),{452,190,w,120},22); k:num(t("auf der Bank","in the bank"),owned(it,"bank"),{628,190,w,120},22)
    k:num(t("Wert davon","worth"),op("mul",op("add_available",owned(it),owned(it,"bank")),priceOf(it)),{804,190,w,120},15,"#ffd76a",{tip=t("Vorrat in Taschen und Bank mal Auktionspreis.","Stock in bags and bank times the auction price.")})
    k:stroke(470,400,956,400)
    k:num(t("letzte 7 Tage","last 7 days"),looted(it,{days=7}),{452,430,w,120},22,"#a9e08a",{tip=t("So viele hast du in den letzten sieben Tagen erbeutet.","How many you looted in the last seven days.")}); k:num(t("heute","today"),looted(it,{last="today"}),{628,430,w,120},22,"#a9e08a")
    k:num(t("insgesamt","in total"),looted(it,ALL),{804,430,w,120},22,"#a9e08a")
    k:stroke(470,640,956,640)
    k:num(t("Händler zahlt","vendor pays"),vendorOf(it),{452,670,w,120},15,nil,{tip=t("Verkaufspreis beim Händler je Stück.","What a vendor pays for one.")}); k:num(t("30 Tage tief","30 days low"),f("raw:price.external","min","price",{{"itemID","eq",it}},{days=30}),{628,670,w,120},15,"#7fc8ff")
    k:num(t("30 Tage hoch","30 days high"),f("raw:price.external","max","price",{{"itemID","eq",it}},{days=30}),{804,670,w,120},15,"#ff9d7a")
    k:text(452,880,522,70,t("Preise kommen aus Auctionator oder TSM.","Prices come from Auctionator or TSM."),10,k.soft,{align="CENTER"})
    k:on("price"):area(446,160,534,960)
    k:chart(nil,by(q("raw:price.external","latest","price",{{"itemID","eq",it}},{days=30}),"day","key",30),t("Preis je Stück und Tag","Price each per day"),{bars=false})
    k:on("found"):area(446,160,534,960)
    k:chart(nil,by(q("loot","sum","quantity",{{"item","eq",it}},{days=30}),"day","key",30),t("Erbeutet je Tag","Looted per day"),{color="#a9e08a"})
    return k:done()
end,SLOTS)

-- 32 Packed bag: a backpack with eight places; each says how many are in the bags and how many you want
add(32,"Gepackter Rucksack","Packed backpack",{14,19},{"Ein Rucksack mit acht Plätzen: hineinziehen, was du heute brauchst, Menge einstellen und sehen, was noch fehlt.","A backpack with eight places: drag in what you need today, set the amount and see what is still missing."},function(t)
    local k=kit(t,"t32",{ink="#fbeed6",soft="#c9aa7c",line="#7a5327",card="#3a2511",accent="#ffcf7a",numfont="head",size=11,radius=8})
    k:path({{360,60},{380,14},{620,14},{640,60},{600,60},{590,42},{410,42},{400,60}},"#6b4522")
    k:path({{20,240},{60,120},{200,52},{800,52},{940,120},{980,240},{992,880},{940,984},{60,984},{8,880}},"#7d4f24",{role="background",stroke="#3d230c",width=3})
    k:path({{60,150},{200,76},{800,76},{940,150},{920,232},{560,250},{500,276},{440,250},{80,232}},"#96632f",{stroke="#3d230c",width=2})
    k:shape("round",460,236,80,46,"#e2b04a",{radius=4,stroke="#7a5a1a",width=1})
    k:text(120,104,760,76,t("Für heute Abend","For tonight"),21,"#ffe9c4",{font="quest",align="CENTER",editable=true})
    k:shape("round",48,296,904,574,"#2c1a0a",{radius=12,stroke="#54330f",width=2})
    local missing,cost
    for i=1,8 do
        local c,r=(i-1)%4,math.floor((i-1)/4)
        local x,y=66+c*221,316+r*276
        local it,want=V(k:v("item"..i)),V(k:v("want"..i))
        local have=zero(owned(it))
        k:slot("item"..i,x+34,y,136,130,t("Was brauchst du?","What do you need?"))
        k:put({type="value",x=x,y=y+134,w=205,h=58,formula=have,size=16,color="#8fe39b",align="CENTER",font="head",visible={variable=k:v("item"..i)},colors={{op="lt",to=want,color="#ff8a7a"}},
            tip=t("So viele hast du dabei. Rot: weniger als eingestellt.","How many you carry. Red: fewer than wanted.")})
        k:put({type="control",control="number",var=k:v("want"..i),label="",value=5,min=1,max=1000,step=1,x=x+6,y=y+194,w=193,h=58,size=11,color=k.ink})
        -- an empty place needs nothing
        local gap=zero({op="max",args={op("sub",want,owned(it)),num(0)}})
        local pay=zero(op("mul",gap,priceOf(it)),"copper")
        missing=missing and op("add",missing,gap) or gap
        cost=cost and op("add",cost,pay) or pay
    end
    k:num(t("fehlen noch","still missing"),missing,{70,884,150,76},22,nil,{align="RIGHT",colors={{op="gt",to=0,color="#ff8a7a"},{op="eq",to=0,color="#8fe39b"}}},{232,884,250,76,"LEFT"})
    k:num(t("im Auktionshaus","at the auction house"),cost,{470,884,210,76},14,"#ffd76a",{align="RIGHT",tip=t("Was die fehlenden Dinge nach dem letzten bekannten Preis zusammen kosten.","What the missing things cost together at the last known price.")},{692,884,260,76,"LEFT"})
    return k:done()
end,SLOTS)

-- 33 Shopping note: a yellow sticky note; what is dropped on it stands on the list
add(33,"Einkaufszettel","Shopping note",{13,17},{"Ein Klebezettel, der mitwächst: Gegenstand darauf ziehen und er steht mit Menge, Bestand und Preis auf der Liste.","A sticky note that grows: drag an item onto it and it stands on the list with amount, stock and price."},function(t)
    local k=kit(t,"t33",{ink="#3b3416",soft="#8a7a35",line="#d9c257",card="#fff3a6",accent="#c2571a",active="#ffd95e",activeText="#3b3416",corners="round",size=11,row=60})
    local LIST="Einkaufszettel"
    local it=V(k:v("item"))
    local wanted=q("own_entries","latest","value",{{"list","eq",LIST}},ALL)
    k:path({{22,46},{978,30},{990,900},{880,986},{14,972}},"#ffe873",{role="background",stroke="#d9c257",width=1})
    k:path({{880,986},{896,888},{990,900}},"#e3c94c")
    k:path({{380,0},{630,10},{624,74},{374,64}},"#efe6c4")
    k:text(60,80,880,90,t("Einkaufszettel","Shopping note"),25,nil,{font="quest",align="CENTER",editable=true})
    k:slot("item",60,184,150,150,t("Auf den Zettel ziehen","Drag onto the note"),{style={shape="round",radius=4,fill="#fff7c4",border="#c2571a",borderWidth=2,text="#c2571a"},
        onDrop={{record=LIST,item=it,value=V(k:v("many")),replace=true}}})
    k:text(232,184,440,70,t("Hineinziehen, fertig.","Drag in, done."),13,k.soft)
    k:put({type="control",control="number",var=k:v("many"),label=t("Menge","Amount"),value=20,min=1,max=5000,step=5,x=232,y=262,w=440,h=68,size=12,color=k.ink})
    k:put({type="control",control="button",var=k:v("off"),label=t("Streichen","Cross out"),x=700,y=262,w=240,h=68,size=11,enabled={variable=k:v("item")},actions={{forget=LIST,item=it},{reset=k:v("item")}}})
    k:area(50,350,890,880)
    local bags=by(q("bag_items","sum","quantity",{{"bagPlace","eq","carried"}},ALL),"item")
    local prices=by(q("raw:price.external","latest","price",nil,ALL),"itemID")
    local need={op="max",args={op("sub",F(wanted),zero(F(bags))),num(0)}}
    k:table(nil,by(wanted,"item","key",60),{{show="icon",width=80},KEY(t("Was","What"),340),VALUE(t("Soll","Want"),110),col(t("Fehlt","Missing"),need,130,{colors={{op="gt",to=0,color="#b3301a"},{op="eq",to=0,color="#2f7a35"}}}),
        col(t("Kostet","Costs"),op("mul",need,F(prices)),230,{tip=t("Fehlende Menge mal letzter bekannter Auktionspreis.","Missing amount times the last known auction price.")})},
        {select=k:v("item"),empty=t("Der Zettel ist noch leer.","The note is still empty.")})
    k:num(t("Dinge auf dem Zettel","things on the note"),f("own_entries","distinct","item",{{"list","eq",LIST}},ALL),{50,894,90,66},16,"#c2571a",{align="RIGHT",font="head"},{152,894,500,66,"LEFT"})
    return k:done()
end,SLOTS)

-- 34 Scales: two things against each other; the beam tips to the side that is worth more
add(34,"Waage","Scales",{20,17},{"Zwei Gegenstände auf der Waage: links und rechts hineinziehen, Mengen einstellen und sehen, was mehr wert ist.","Two items on the scales: drag one to each side, set the amounts and see which is worth more."},function(t)
    local k=kit(t,"t34",{ink="#f6ead0",soft="#bda77c",line="#a47c32",card="#1c1a22",accent="#f0c661",numfont="head"})
    local function side(s)
        local it=V(k:v(s))
        return it,op("mul",V(k:v(s.."n")),priceOf(it))
    end
    local left,lw=side("left")
    local right,rw=side("right")
    local gap=op("sub",lw,rw)
    local function when(o) return {value=gap,op=o,to=0} end
    local BRASS,DARK="#d9a441","#6e4f17"
    -- the post and its foot
    k:path({{484,110},{516,110},{524,590},{476,590}},BRASS,{stroke=DARK,width=2}); k:path({{360,640},{400,590},{600,590},{640,640}},BRASS,{stroke=DARK,width=2})
    k:shape("circle",470,34,60,104,"#f3cf7a",{even=true,stroke=DARK,width=2})
    -- the beam in its three positions with the chains to the pans
    for _,b in ipairs({{"gt",150,70},{"lt",70,150},{"eq",110,110}}) do
        local yl,yr=b[2],b[3]
        local cond=when(b[1])
        if b[1]=="eq" then cond={["not"]={any={when("gt"),when("lt")}}} end
        k:path({{150,yl},{500,100},{850,yr},{850,yr+22},{500,132},{150,yl+22}},"#f0c661",{stroke=DARK,width=1,visible=cond})
        for _,x in ipairs({40,260}) do local l=k:stroke(150,yl+20,x,470,"#c9b27a",1); l.visible=S.copy(cond) end
        for _,x in ipairs({740,960}) do local l=k:stroke(850,yr+20,x,470,"#c9b27a",1); l.visible=S.copy(cond) end
    end
    for _,x in ipairs({20,720}) do k:path({{x,470},{x+260,470},{x+216,556},{x+130,584},{x+44,556}},BRASS,{stroke=DARK,width=2}) end
    k:slot("left",94,274,112,193,t("Links hineinziehen","Drag in on the left")); k:slot("right",794,274,112,193,t("Rechts hineinziehen","Drag in on the right"))
    k:shape("round",10,660,980,330,"#1a1720",{radius=14,stroke="#4a3b1e",width=1})
    for _,s in ipairs({{"left",30,lw,left},{"right",700,rw,right}}) do
        k:called(s[1],s[2],674,270,64,12)
        k:put({type="control",control="number",var=k:v(s[1].."n"),label="",value=1,min=1,max=5000,step=1,x=s[2]+30,y=742,w=210,h=66,size=12,color=k.ink})
        k:num(t("wert","worth"),s[3],{s[2],816,270,84},18,"#ffd76a",{small=10})
    end
    k:put({type="text",x=310,y=676,w=380,h=80,text=t("Links ist mehr wert","Left is worth more"),size=17,color="#a9e08a",align="CENTER",font="head",visible=when("gt")})
    k:put({type="text",x=310,y=676,w=380,h=80,text=t("Rechts ist mehr wert","Right is worth more"),size=17,color="#a9e08a",align="CENTER",font="head",visible=when("lt")})
    k:put({type="text",x=310,y=676,w=380,h=80,text=t("Gleich viel wert","Worth the same"),size=17,color=k.ink,align="CENTER",font="head",visible=when("eq")})
    k:num(t("Unterschied","difference"),{op="abs",args={gap}},{310,770,380,90},20,nil,{small=10,tip=t("Menge mal letzter Auktionspreis, links gegen rechts.","Amount times the last auction price, left against right.")})
    k:put({type="text",x=310,y=914,w=380,h=60,text=t("Preise aus Auctionator oder TSM","Prices from Auctionator or TSM"),size=9,color=k.soft,align="CENTER"})
    return k:done()
end,SLOTS)

-- 35 Rune: an ability in a glowing hexagon
add(35,"Fähigkeitsrune","Ability rune",{13,16},{"Eine Rune für eine Fähigkeit: aus dem Zauberbuch hineinziehen und sehen, wie oft und wie erfolgreich du sie nutzt.","A rune for one ability: drag it in from the spellbook and see how often and how well you use it."},function(t)
    local k=kit(t,"t35",{ink="#efe6ff",soft="#a998d6",line="#5b3fa0",card="#1b1136",accent="#b07cff",active="#3d2280",numfont="head"})
    local sp=V(k:v("spell"))
    local function cast(state,range,agg,field) return q("raw:player.cast",agg,field,{{"spell","eq",sp},{"state","eq",state}},range or k:range()) end
    k:path({{500,4},{960,250},{960,750},{500,996},{40,750},{40,250}},"#140b2b",{role="background",stroke="#8b5cf0",width=4})
    k:path({{500,60},{908,278},{908,722},{500,940},{92,722},{92,278}},nil,{stroke="#4a2f8c",width=1})
    for _,s in ipairs({{500,60,500,98},{908,278,660,400},{92,278,340,400}}) do k:stroke(s[1],s[2],s[3],s[4],"#4a2f8c",1) end
    k:shape("circle",338,236,324,344,"#24124d",{even=true,stroke="#b07cff",width=3})
    k:slot("spell",382,282,236,252,t("Fähigkeit hierher ziehen","Drag an ability here"),{unit="spell",style={shape="circle",fill="#120a26",border="#d3b5ff",borderWidth=2,text="#d3b5ff"}})
    k:called("spell",250,588,500,66,14,nil,{unit="spell",font="quest"})
    k:num(t("Einsätze","uses"),F(cast("succeeded")),{108,418,216,104},24,"#d3b5ff",{small=10})
    k:num(t("unterbrochen","interrupted"),F(cast("interrupted")),{676,418,216,104},24,"#ff9ac0",{small=10})
    local fights=cast("succeeded"); fights.span={of={FIGHT}}
    k:num(t("je Kampfminute","per combat minute"),rate("per_minute",F(fights),k:range(),{of={FIGHT}}),{375,104,250,84},17,nil,{small=9})
    k:put({type="chart",x=170,y=650,w=660,h=150,color="#8b5cf0",bars=true,axis=false,title="",query=by(cast("succeeded",{days=14}),"day","key",14)})
    k:put({type="control",control="cycle",var=k:v("period"),value="today",x=350,y=822,w=300,h=62,size=11,options={{label=t("Heute","Today"),value="today"},{label=t("Woche","Week"),value="week"},{label=t("Monat","Month"),value="month"},{label=t("Alles","All"),value="all"}}})
    return k:done()
end,SLOTS)

-- an arrow stuck in something: from its point (x,y) back to the feathers (x2,y2)
local function arrowIn(k,x,y,x2,y2)
    local dx,dy=x2-x,y2-y
    local long=math.sqrt(dx*dx+dy*dy)
    dx,dy=dx/long,dy/long
    local function at(along,aside) return {math.max(0,math.min(1000,math.floor(x+dx*along-dy*aside+0.5))),math.max(0,math.min(1000,math.floor(y+dy*along+dx*aside+0.5)))} end
    k:path({at(-6,9),at(8,9),at(8,-9),at(-6,-9)},"#2a1a0a")
    k:path({at(0,6),at(long,6),at(long,-6),at(0,-6)},"#a8743c",{stroke="#4a2f14",width=1})
    k:path({at(long-105,6),at(long-78,30),at(long+14,30),at(long-14,6)},"#e8483a",{stroke="#7a1712",width=1})
    k:path({at(long-105,-6),at(long-78,-30),at(long+14,-30),at(long-14,-6)},"#f2f2ee",{stroke="#7a7f86",width=1})
end
-- 36 Gathering target: an archery target; the outer ring fills until the goal is reached
add(36,"Sammelziel","Gathering goal",{12,16},{"Eine Zielscheibe: Gegenstand in die Mitte ziehen, Ziel setzen und zusehen, wie sich der Ring füllt.","An archery target: drag an item into the middle, set the goal and watch the ring fill."},function(t)
    local k=kit(t,"t36",{ink=WHITE,soft="#c8d0dc",line="#46505f",card="#1c222c",accent="#5fd38a",numfont="head",outline=true})
    local it=V(k:v("item"))
    local since={since=k:v("start")}
    local got=zero(f("loot","sum","quantity",{{"item","eq",it}},since))
    local goal=V(k:v("goal"))
    local hourly=rate("per_hour",f("loot","sum","quantity",{{"item","eq",it}},since),since)
    k.round=true
    k:put({type="value",x=120,y=0,w=760,h=760,formula=got,size=10,color="#5fd38a",look="ring",barMax=goal,track="#2a313c",number=false,align="CENTER"})
    for i,c in ipairs({"#f2f2ee","#d8342a","#f2f2ee","#d8342a"}) do local side=600-(i-1)*104; k:shape("circle",500-side/2,380-side/2,side,side,c,{even=true,stroke="#7a1712",width=1}) end
    k:slot("item",400,280,200,200,t("Was sammelst du?","What do you gather?"),{style={shape="round",radius=6,fill="#1a1d22",border="#ffe08a",borderWidth=3,text="#ffe08a"}})
    arrowIn(k,612,268,905,22)
    k:shape("round",330,560,340,104,"#1a1d22",{radius=10,stroke="#ffe08a",width=1})
    k:num(false,got,{330,560,170,104},24,"#ffffff",{align="RIGHT"})
    k:num(false,goal,{512,560,158,104},14,"#c8d0dc",{align="LEFT"})
    k:text(250,150,500,80,t("Ziel erreicht!","Goal reached!"),20,"#fff2a8",{align="CENTER",font="fight",visible={value=op("sub",got,goal),op="ge",to=0}})
    k:num(t("noch","to go"),{op="max",args={op("sub",goal,got),num(0)}},{0,770,330,76},20); k:num(t("je Stunde","per hour"),hourly,{335,770,330,76},20)
    k:num(t("dauert noch","time left"),op("div",op("mul",{op="max",args={op("sub",goal,got),num(0)}},num(3600)),hourly),{670,770,330,76},20,nil,{unit="seconds",tip=t("Bei deinem jetzigen Tempo.","At your present pace.")})
    k:put({type="control",control="number",var=k:v("goal"),label=t("Ziel","Goal"),value=100,min=1,max=100000,step=10,x=0,y=918,w=610,h=80,size=12,color=k.ink})
    k:put({type="control",control="now",var=k:v("start"),label=t("Neu zählen","Count anew"),x=630,y=918,w=370,h=80,size=11,color=k.ink})
    return k:done()
end,SLOTS)

-- 37 Wanted poster: where an item came from and who sells it
add(37,"Steckbrief","Wanted poster",{13,20},{"Ein Steckbrief für einen Gegenstand: bei wem und wo du ihn gefunden hast, wer ihn verkauft und was er bringt.","A wanted poster for an item: from whom and where you got it, who sells it and what it is worth."},function(t)
    local k=kit(t,"t37",{ink="#3a2412",soft="#7d5c37",line="#a98350",card="#dcc190",accent="#7a1f12",active="#c9a468",activeText="#7a1f12",corners="none",size=11})
    local it=V(k:v("item"))
    local from=q("loot","sum","quantity",{{"item","eq",it}},ALL)
    k:path(TORN,"#e6cd9a",{role="background",stroke="#7d5930",width=2})
    for _,x in ipairs({52,908}) do k:shape("circle",x,34,40,40,"#5a5f66",{even=true,stroke="#2a2d31",width=1}) end
    k:text(80,40,840,130,t("GESUCHT","WANTED"),44,"#4a2008",{font="fight",align="CENTER"})
    k:stroke(110,176,890,176,"#7d5930",2)
    k:shape("rect",330,196,340,284,"#c9a468",{stroke="#4a2008",width=3})
    k:slot("item",380,224,240,200,t("Wen suchst du? Hineinziehen.","Whom do you seek? Drag it in."),{style={shape="rect",fill="#8f6f43",border="#4a2008",borderWidth=2,text="#ffe9c4"}})
    k:called("item",334,424,332,54,11)
    k:num(t("Belohnung","Reward"),priceOf(it),{50,250,270,80},19,"#7a1f12",{font="head",small=13,tip=t("Letzter bekannter Auktionspreis je Stück.","Last known auction price each.")})
    k:num(t("Mal gefasst","times caught"),F(from),{680,250,270,80},19,"#7a1f12",{font="head",small=13})
    k:pages({60,492,880,56},{{t("Gesehen bei","Seen with"),"who"},{t("Gegenden","Places"),"where"},{t("Zu kaufen bei","For sale at"),"shop"}},{size=12})
    k:on("who"):area(70,560,860,960)
    k:table(nil,by(from,"npc","value",50),{KEY(t("Verdächtiger","Suspect"),520),VALUE(t("Stück","Pieces"),180,{bar=true,barColor="#c9a468"}),when(t("Zuletzt","Last"),q("loot","max","t",{{"item","eq",it}},ALL),250)},{empty=t("Bei keiner Kreatur gefunden. Sieh bei „Gegenden“ nach.","Found with no creature. Look under \"Places\".")})
    k:on("where"):area(70,560,860,960)
    k:table(nil,by(from,"map","value",50),{KEY(t("Gegend","Place"),520),VALUE(t("Stück","Pieces"),180,{bar=true,barColor="#c9a468"}),when(t("Zuletzt","Last"),q("loot","max","t",{{"item","eq",it}},ALL),250)},{empty=t("Noch keine Spur.","No trace yet.")})
    k:on("shop"):area(70,560,860,960)
    k:table(nil,by(q("list:merchant.offer","latest","price",{{"itemID","eq",it}},ALL),"npc","value",50),{KEY(t("Händler","Merchant"),560),VALUE(t("Preis","Price"),300)},{empty=t("Bei keinem besuchten Händler gesehen.","Not seen at any visited merchant.")})
    return k:done()
end,SLOTS)

-- 38 Recipe calculator: a slate with a sum in chalk
add(38,"Rezeptrechner","Recipe calculator",{21,15},{"Eine Schiefertafel: Zutaten und Ergebnis hineinziehen und ausrechnen, ob sich das Herstellen lohnt.","A slate: drag in ingredients and the product and work out whether crafting pays."},function(t)
    local k=kit(t,"t38",{ink="#f1f4ee",soft="#9fb3a5",line="#6f8a7a",card="#22352d",accent="#ffe58a",active="#3b5a4b",font="quest",size=14})
    k:shape("round",0,0,1000,1000,"#8a5a2b",{radius=8,role="background",stroke="#4d2f12",width=2})
    k:shape("rect",24,42,952,916,"#1d2e27",{stroke="#4d2f12",width=2})
    k:text(50,56,900,96,t("Lohnt sich das?","Is it worth it?"),24,nil,{align="CENTER",editable=true})
    local cost
    local function place(name,x,first,label)
        k:slot(name,x,190,130,242,label,{style={shape="round",radius=4,fill="#14211b",border="#f1f4ee",borderWidth=1,text="#f1f4ee",hover={border="#ffe58a"}}})
        k:called(name,x-24,436,178,68,11,k.soft)
        k:put({type="control",control="number",var=k:v(name.."n"),label="",value=first,min=1,max=1000,step=1,x=x-16,y=508,w=162,h=78,size=13,color=k.ink,font="text"})
        return op("mul",V(k:v(name.."n")),priceOf(V(k:v(name))))
    end
    for i=1,3 do
        local x=60+(i-1)*224
        local part=zero(place("part"..i,x,1,t("Zutat hineinziehen","Drag in an ingredient")),"copper")
        cost=cost and op("add",cost,part) or part
        if i<3 then k:text(x+138,250,78,120,"+",34,nil,{align="CENTER"}) end
    end
    k:put({type="shape",role="shape",shape="path",points={{664,296},{724,296},{724,262},{774,310},{724,358},{724,324},{664,324}},closed=true,fill="#f1f4ee"})
    local gross=place("product",806,1,t("Ergebnis hineinziehen","Drag in the product"))
    local net={switch=k:v("cut"),cases={["true"]=op("mul",gross,num(0.95))},default=gross}
    k:stroke(60,612,940,612,"#f1f4ee",2)
    k:num(t("Zutaten kosten","ingredients cost"),cost,{50,630,270,120},19,"#ffb3a0",{font="head"}); k:num(t("Verkauf bringt","sale brings"),net,{365,630,270,120},19,"#a9e8b9",{font="head"})
    k:num(t("Gewinn","profit"),op("sub",net,cost),{680,622,270,128},25,"#a9e8b9",{font="head",colors={{op="lt",to=0,color="#ff7d66"}}})
    k:put({type="control",control="switch",var=k:v("cut"),label=t("5 % Gebühr des Auktionshauses abziehen","Take off the 5% auction house cut"),value=true,x=60,y=852,w=560,h=80,size=11,color=k.soft,font="text"})
    k:text(630,852,320,80,t("ohne bekannten Preis = 0","no known price = 0"),10,k.soft,{align="RIGHT",font="text"})
    return k:done()
end,SLOTS)

-- the folders of the library
local function topic(name,de,en,aboutDe,aboutEn,numbers)
    local ids={}
    for i,n in ipairs(numbers) do ids[i]=type(n)=="string" and n or n==2 and "show-farmer" or ("ov-template-%02d"):format(n) end
    return {id=name,de=de,en=en,about={aboutDe,aboutEn},ids=ids}
end
T.TOPICS={
    topic("easy","Karten und einfache Statistiken","Maps and simple statistics","Eine Karte für alles, Heldenpfad, Goldfluss, Kontobuch, Notizblock und Diagramme, die sich mit einem Klick umschalten lassen.","A map for everything, hero's path, gold flow, account book, notepad and charts that switch their form with one click.",
        {"show-map","show-map-here","show-hero","show-flow","show-ledger","show-notes","stat-income","stat-gold-what","stat-gold-day","stat-loot","stat-loot-day","stat-gather","stat-kinds","stat-mobs","stat-kills-day","stat-deaths","stat-xp","stat-xp-from","stat-when"}),
    topic("slot","Zum Hineinziehen","Drag things in","Zieh einen Gegenstand oder eine Fähigkeit hinein, und die Anzeige richtet sich danach.","Drag an item or an ability in, and the display follows it.",{31,32,33,34,35,36,37,38}),
    topic("fight","Kampf","Combat","Munition, Begleiter, Effekte, Bedrohung, Abklingzeiten und was dich besiegt hat.","Ammunition, pet, buffs, threat, cooldowns and what defeated you.",{1,8,11,15,16,17,18,19,20,28}),
    topic("gold","Gold und Beute","Gold and loot","Gold, Beute, seltene Funde, Würfelrunden und Taschendiebstahl.","Gold, loot, rare finds, rolls and pickpocketing.",{2,5,9,13,22,29}),
    topic("craft","Sammeln und Vorräte","Gathering and supplies","Kräuter, Erz, Fische, Reagenzien, Verbrauchsgüter und Taschenplätze.","Herbs, ore, fish, reagents, consumables and bag space.",{6,7,10,14,21}),
    topic("progress","Fortschritt und Dungeons","Progress and dungeons","Erfahrung, Ruf, Spielzeit, Wege und Dungeons.","Experience, reputation, play time, travel and dungeons.",{3,4,12,25,26,27}),
    topic("players","Andere Spieler","Other players","Schlachtfelder, Duelle und wen du getroffen hast.","Battlegrounds, duels and whom you met.",{23,24,30}),
}

for _,id in ipairs(T.TOPICS[1].ids) do T.IDS[id]=true end
-- Registration: a definition is built when it is first asked for, once per language.
for _,e in ipairs(T.LIST) do
    T.IDS[e.id]=true
    local titles={de=e.de,en=e.en}
    local function make(lang)
        local canvas,rules,visible=e.build(function(de,en) return lang=="en" and en or de end)
        return {omniview=S.FORMAT2,id=e.id,title=e[lang],view="canvas",builtin=true,scope=e.more.scope or "character",titles=titles,size=e.size,
            description=e.about[lang=="en" and 2 or 1],canvas=canvas,rules=rules,visible=visible}
    end
    S.addLocalized(setmetatable({id=e.id},{__index=function(self,lang)
        if lang~="de" and lang~="en" then return nil end
        local def=make(lang)
        rawset(self,lang,def)
        return def
    end}))
end

-- R4-240 (owner 22.12.2026: "Mit Text, Symbolen und Pfeilen kann man die Workspaces auch noch zusätzlich aufschmücken.
-- Nicht jedes Element muss zwangsläufig direkt an ein anderes angrenzen. Ebenso Canvas/Raster sollte mal beides genutzt
-- werden"): prepared workspaces with headings, icons, arrows and room between the elements. Elements that unfold stand
-- last: their open panel then lies above its neighbours. On grid pages the headings keep to the left edge, because the
-- columns grow with the window.
local function say(x,y,w,h,text,size,color,more)
    local n={kind="text",x=x,y=y,w=w,h=h,text=text,size=size,color=color}
    for key,v in pairs(more or {}) do n[key]=v end
    return n
end
local function sign(x,y,w,icon,color,turn) return {kind="icon",x=x,y=y,w=w,icon=icon,color=color,rot=turn} end
local function arrow(x,y,x2,y2,color,size) return {kind="arrow",x=x,y=y,x2=x2,y2=y2,color=color,size=size or 3} end
local MID={alignH="CENTER",alignV="MIDDLE"}
local function id(n) return ("ov-template-%02d"):format(n) end
-- R4-247 (owner 22.12.2026: "es sollte logisch strukturiert sein … am besten oben die live tracker, damit neue nutzer auch
-- direkt was sehen können. dann darunter folgend sind komplexere sachen und historische statistiken"): one list in four
-- groups. first = the pages of the first setup. {library id, x, y, w, h, look?}; look = {paint, show = view of a map, …}
local PAINT=ns.WorkspaceShowcase.PAINT
S.STARTER_GROUPS={
    {"live","Live dabei","Live",{"Zeigen sofort etwas, während du spielst.","Show something at once while you play."}},
    {"easy","Einfache Statistiken und Karten","Simple statistics and maps",{"Kreise, Balken, Linien und Karten aus dem, was schon aufgezeichnet ist.","Pies, bars, lines and maps from what is already recorded."}},
    {"drag","Zum Hineinziehen","Drag things in",{"Zieh Gegenstände oder Fähigkeiten hinein, und die Seite richtet sich danach.","Drag items or abilities in, and the page follows them."}},
    {"deep","Verlauf und Einzelheiten","History and details",{"Für alle, die es genau wissen wollen.","For everyone who wants to know exactly."}},
}
S.STARTERS={
    {id="farmer",de="Farmen",en="Farming",group="live",icon="pick",about={"Farm-Tracker und Karte zum Mitlaufen, darunter, was sich gelohnt hat.","Farm tracker and a map to follow along, below it what was worth it."},first=true,range="week",items={
        {"show-farmer",0,2,9,21},{"show-map-here",9,2,15,21,{show="farm"}},
        {"stat-loot",0,25,12,11},{"stat-gather",12,25,12,11},{"stat-loot-day",0,38,24,10}},
        notes=function(t) return {
            sign(4,5,34,"pick"),say(48,2,560,42,t("Auf Farmrunde","Out farming"),28,"#ffe2a0"),
            sign(4,557,34,"goldcoin"),say(48,554,560,42,t("Was hat sich gelohnt?","What was worth it?"),24,"#d8f5df"),
            sign(4,869,34,"scroll"),say(48,866,560,42,t("Auf lange Sicht","In the long run"),24,"#d8f5df")} end},
    {id="scene-hunt",de="Auf der Jagd",en="On the hunt",group="live",icon="bow",about={"Munition, Begleiter, Abklingzeiten und Tempo, während du jagst.","Ammunition, pet, cooldowns and speed while you hunt."},range="session",free=true,items={
        {id(15),412,196,306,356},{id(20),372,612,368,308},{id(16),0,72,616,380},{id(1),0,196,678,308},{id(19),0,560,678,308}},
        notes=function(t) return {
            sign(4,8,40,"diamond","#7fdc93",45),say(56,4,480,48,t("Auf der Jagd","On the hunt"),34,"#d8f5df"),arrow(56,56,470,56,"#3f7d50",2),
            say(300,512,108,36,t("hält die Bestie bei Laune","keeps the beast happy"),12,"#ffd067",MID),arrow(420,520,452,500,"#ffd067",3),
            say(560,574,170,26,t("Was ist bereit?","What is ready?"),17,"#8fd9ff",{alignH="RIGHT"}),arrow(640,600,640,622,"#8fd9ff",3),
            sign(700,8,28,"moon","#8fd9ff")} end},
    {id="scene-dungeon",de="Dungeonabend",en="Dungeon night",group="live",icon="skull",about={"Bedrohung, Effekte und dein Rhythmus für den laufenden Dungeon.","Threat, buffs and your rhythm for the dungeon you are in."},range="session",free=true,items={
        {id(12),0,72,337,404},{id(18),360,72,380,292},{id(8),384,420,337,356},{id(17),0,520,337,428},{id(28),108,990,523,308}},
        notes=function(t) return {
            sign(4,8,42,"skull","#ff5a4d"),say(56,4,480,48,t("Dungeonabend","Dungeon night"),34,"#ffd9d4"),arrow(56,56,430,56,"#8c2f28",2),
            say(384,788,337,44,t("Noch grün? Dann weiter zum nächsten Boss!","Still green? Then on to the next boss!"),14,"#a9e8b9",MID),arrow(552,788,552,766,"#a9e8b9",3),
            say(338,860,330,26,t("Hier liest du nach, was schiefging.","Read here what went wrong."),14,"#c9ced6"),arrow(334,872,318,850,"#c9ced6",3),
            say(108,956,420,28,t("Deine Fähigkeiten im Takt","Your abilities in rhythm"),18,"#ff7ad0")} end},
    {id="pvp",de="Kampfplatz",en="Battleground",group="live",icon="swords",about={"Duelle, Schlachtfelder, Angreifer und wen du wo getroffen hast.","Duels, battlegrounds, attackers and whom you met where."},first=true,range="week",free=true,items={
        {id(11),310,300,368,332},{id(30),128,706,523,308},{id(23),250,72,461,428},{id(24),0,72,709,428},{"show-map",0,1096,724,430,{show="names"}}},
        notes=function(t) return {
            sign(4,8,40,"flag","#e4483c"),say(56,4,480,48,t("Kampfplatz","Battleground"),34,"#ffe2b8"),arrow(56,56,360,56,"#e4b45a",2),
            say(8,596,250,30,t("Wer war das?","Who was that?"),20,"#a9c4ff"),arrow(76,632,132,700,"#a9c4ff",4),
            sign(690,8,34,"cross","#ffe2b8"),sign(690,650,26,"star","#ffd067",20),
            sign(4,1050,34,"pin"),say(48,1048,480,40,t("Wen ich wo traf","Whom I met where"),24,"#ffe2b8")} end},
    {id="trader",de="Gold auf einen Blick",en="Gold at a glance",group="easy",icon="goldcoin",about={"Woher das Gold kommt und wohin es geht: Fluss, Kreis, Balken, Kontobuch und Notizen.","Where the gold comes from and goes: flow, pie, bars, account book and notes."},first=true,range="week",items={
        {"show-flow",0,2,24,16,{paint=PAINT.green}},{"stat-income",0,18,12,11},{"stat-gold-what",12,18,12,11},{"stat-gold-day",0,29,24,9},
        {"show-ledger",0,40,24,20},{"show-notes",0,62,11,17},{"pre-bag-items",11,62,13,17,{paint=PAINT.green}}},
        notes=function(t) return {
            sign(4,5,34,"goldcoin"),say(48,2,560,42,t("Gold auf einen Blick","Gold at a glance"),28,"#ffe2a0"),
            sign(4,917,34,"scroll"),say(48,914,560,42,t("Buch geführt","Keeping the books"),24,"#e8d9b0"),
            sign(4,1445,34,"bag"),say(48,1442,560,42,t("Merken und verkaufen","Remember and sell"),24,"#e8d9b0")} end},
    {id="pve",de="Kämpfe und Stufen",en="Fights and levels",group="easy",icon="sword",about={"Deine Gegner in einfachen Diagrammen, dazu die Karte deiner Kills.","Your enemies in simple charts, plus the map of your kills."},first=true,range="week",items={
        {"show-pve",0,2,13,11},{"stat-kinds",13,2,11,11},{"stat-mobs",0,13,13,12},{"stat-kills-day",13,13,11,12},
        {"show-map",0,27,24,20,{show="swords"}},{"stat-deaths",0,49,13,12},{"stat-xp",13,49,11,12}},
        notes=function(t) return {
            sign(4,5,34,"sword"),say(48,2,560,42,t("Kämpfe und Stufen","Fights and levels"),28,"#ffd9d4"),
            sign(4,605,34,"pin"),say(48,602,560,42,t("Hier hast du gekämpft","Where you fought"),24,"#ffe2b8"),
            sign(4,1133,34,"flame"),say(48,1130,560,42,t("Tode und Fortschritt","Deaths and progress"),24,"#ffb8a8")} end},
    {id="collector",de="Sammeln und Handwerk",en="Gathering and crafting",group="easy",icon="flower",about={"Kräuter, Erz, Fische und Vorräte, mit Karte der Fundorte.","Herbs, ore, fish and supplies, with a map of the places."},first=true,range="week",items={
        {id(10),0,2,14,17},{id(14),15,3,9,14},{"stat-gather",0,22,9,18},{"show-map-here",9,22,15,18,{show="gather"}},{id(21),0,42,11,14},{id(7),12,42,12,17}},
        notes=function(t) return {
            sign(4,5,34,"flower"),say(48,2,560,42,t("Sammeln und verstauen","Gather and stow"),28,"#d8f5df"),
            sign(4,485,34,"pin"),say(48,482,560,42,t("Was und wo","What and where"),24,"#cfeeda"),
            sign(4,965,34,"fish"),say(48,962,560,42,t("Am Steg und im Regal","At the pier and on the shelf"),24,"#cfe9ff")} end},
    {id="traveller",de="Karten und Wege",en="Maps and trails",group="easy",icon="steps",about={"Eine Karte für alles mit deinem Heldenpfad zum Abspielen, dazu Reisepass und Spielzeiten.","One map for everything with your hero's path to play back, plus travel pass and play times."},first=true,range="week",items={
        {"show-map",0,2,24,23,{show="hero"}},{"show-traveller",0,27,14,12},{"stat-when",14,27,10,12},
        {"pre-map-speed",0,41,12,15,{paint={mapTone="night"}}},{"pre-loot-heat",12,41,12,15,{paint={mapTone="paper",heat={"#6b3d1a","#c4682a","#ffd27a"}}}}},
        notes=function(t) return {
            sign(4,5,34,"steps"),say(48,2,560,42,t("Karten und Wege","Maps and trails"),28,"#d9efff"),
            sign(4,605,34,"scroll"),say(48,602,560,42,t("Dein Reisepass","Your travel pass"),24,"#d9efff"),
            sign(4,941,34,"bolt"),say(48,938,560,42,t("So schnell, so wertvoll","How fast, how valuable"),24,"#d9efff")} end},
    {id="scene-shop",de="Krämerladen",en="General store",group="drag",icon="bag",about={"Zieh Gegenstände hinein: Preise, Einkaufszettel, Tausch und Herstellung.","Drag items in: prices, shopping list, trades and crafting."},range="week",free=true,items={
        {id(31),0,72,678,308},{id(33),0,446,399,404},{id(38),46,886,647,356},{id(34),62,1306,616,404}},
        notes=function(t) return {
            sign(4,6,42,"coin","#ffd76a"),say(58,4,480,48,t("Krämerladen","General store"),34,"#ffe9b8"),arrow(58,56,440,56,"#a97b2c",2),
            say(420,470,310,120,t("Zieh etwas aus deiner Tasche in ein Feld. Alles richtet sich danach.","Drag something from your bags into a field. Everything follows it."),17,"#e8d9b0"),
            arrow(560,460,360,390,"#ffd76a",4),arrow(430,580,404,600,"#ffd76a",4),
            sign(640,640,56,"star","#ffd76a",12),sign(560,720,34,"diamond","#8fd9ff",20),sign(660,770,28,"coin","#d99a2b"),
            say(46,1258,560,34,t("Tauschen? Erst wiegen.","A trade? Weigh it first."),22,"#ffe9b8"),arrow(330,1276,366,1300,"#ffd76a",3)} end},
    {id="scene-ready",de="Bevor es losgeht",en="Before you set out",group="drag",icon="check",about={"Rucksack packen und Ziele setzen, bevor du losziehst.","Pack your bags and set goals before you leave."},range="week",items={
        {id(32),0,2,14,19},{id(36),14,5,10,13},{id(37),0,24,13,20},{id(35),13,28,11,14}},
        notes=function(t) return {
            sign(4,4,34,"flag","#ffcf7a"),say(48,2,420,40,t("Alles eingepackt?","All packed?"),26,"#ffe9c4"),
            sign(4,528,30,"quest","#e6cd9a"),say(44,524,420,40,t("Was suchst du noch?","What are you still after?"),24,"#f1dfb6"),
            say(4,1064,390,40,t("Zieh Gegenstände aus der Tasche und Fähigkeiten aus dem Zauberbuch in die Felder.","Drag items from your bags and abilities from the spellbook into the fields."),13,"#c9ced6"),arrow(400,1080,470,1020,"#b07cff",4)} end},
    {id="scene-treasure",de="Schatzkammer",en="Treasure chamber",group="deep",icon="chest",about={"Beute im Einzelnen: Gold, seltene Funde, Würfelrunden und Taschendiebstahl.","Loot in detail: gold, rare finds, rolls and pickpocketing."},range="week",free=true,items={
        {id(5),0,170,368,428},{id(9),434,170,306,476},{id(29),0,690,440,340},{id(22),462,720,278,294},{id(13),62,8,616,380}},
        notes=function(t) return {
            sign(6,30,44,"coin","#ffd067"),sign(690,30,44,"coin","#ffd067"),sign(18,84,24,"coin","#d99a2b"),sign(704,84,24,"coin","#d99a2b"),
            arrow(374,392,428,392,"#ffd067",5),say(369,352,64,34,t("wird Gold","turns to gold"),12,"#ffd067",MID),
            say(0,624,420,44,t("Würfelglück und lange Finger","Lucky rolls and light fingers"),24,"#e8d9b0"),arrow(0,668,400,668,"#8c6a2f",2),
            arrow(588,654,600,712,"#b98be8",4),sign(462,672,26,"star","#ffd067",15)} end},
    {id="scene-journal",de="Abenteuertagebuch",en="Adventure journal",group="deep",icon="scroll",about={"Dein Weg über Wochen: Tage, Ruf, Stufen, Orte und Sammlungen.","Your way over weeks: days, reputation, levels, places and collections."},range="week",items={
        {id(3),0,2,13,19},{id(26),13,3,11,16},{id(25),0,24,13,13},{id(27),13,24,11,20},{id(4),0,46,24,15},{"show-collector",0,64,24,16}},
        notes=function(t) return {
            sign(4,4,34,"quest","#e9c46a"),say(48,2,420,40,t("Was erlebe ich heute?","What will today bring?"),26,"#f3e3bd"),
            sign(4,532,30,"flag","#7fdc93"),say(44,528,420,38,t("Wege und Freunde","Roads and friends"),24,"#cfeeda"),
            say(4,928,300,60,t("Gleich hier unten: wie weit es noch bis zur nächsten Stufe ist.","Right below: how far it is to the next level."),13,"#c9b8ff"),arrow(24,990,24,1088,"#9a6bff",4),
            sign(4,1484,30,"gem"),say(44,1480,420,40,t("Deine Sammlung","Your collection"),24,"#cfe9ff")} end},
}
