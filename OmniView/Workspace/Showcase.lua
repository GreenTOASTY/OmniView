local _,ns=...
-- R4-26 (owner 13.12.2026): the prepared workspaces show what OmniView can do, and no two components look
-- the same. Every archetype has one freely designed lead component (view "canvas") plus standard cards in
-- different displays. Delivered like the other ready-made components; a player can take them apart.
local S=ns.WorkspaceSpec
local W={}
ns.WorkspaceShowcase=W

local function q(source,agg,field,where)
    return {source=source,measure={agg=agg or "count",field=field},where=where}
end
local function grouped(query,group,sort,limit)
    query.group,query.sort,query.limit=group,sort,limit
    return query
end
local function rate(query) return {op="per_hour",args={{query=query}}} end
local function one(query) return {query=query} end
local function text(x,y,w,h,s,size,color,align) return {type="text",x=x,y=y,w=w,h=h,text=s,size=size,color=color,align=align or "LEFT"} end
local function value(x,y,w,h,formula,size,color,align) return {type="value",x=x,y=y,w=w,h=h,formula=formula,size=size,color=color,align=align or "LEFT"} end
local function box(kind,x,y,w,h,fill,stroke,width,radius)
    return {type="shape",role="background",shape=kind,x=x,y=y,w=w,h=h,fill=fill,stroke=stroke,width=width,radius=radius}
end
local function line(x,y,x2,y2,stroke,width) return {type="shape",role="background",shape="line",x=x,y=y,x2=x2,y2=y2,stroke=stroke,width=width} end
local function path(points,stroke,width,closed) return {type="shape",role="background",shape="path",points=points,stroke=stroke,width=width,closed=closed} end

local LOOT={{"cause","in",{"loot","loot-model"}}}
local DONE={{"state","eq","turned-in"}}

-- R4-227 follow-up: the dev1 QA import made its movable metric panels independent shapes.
-- Recognize those panels by their imported id and original artwork. Their positions stay editable.
function W.upgradeFarmImport(def)
    local id=type(def)=="table" and def.id
    if type(id)~="string" or not (id=="farmer-run-tracker-v2" or id:match("^farmer%-run%-tracker%-v2%-%d+$")) then return end
    for _,piece in ipairs(def.canvas and def.canvas.items or {}) do
        if piece.type=="shape" and piece.role=="shape" and piece.shape=="round" and piece.fill=="#20252d" and piece.radius==8 then
            piece.role="decoration"
        end
    end
end

-- Each entry: id, titles and a function(t) -> canvas; t(german,english) picks the text.
W.LEADS={
    {id="show-farmer",scope="character",de="Farm-Tracker",en="Farm tracker",canvas=function(t)
        local gold,soft,light="#e5c478","#aeb8c6","#f0f3f6"
        local run={run="farm_run"}
        local span={of={run}}
        local function during(source,agg,field,where)
            local query=q(source,agg,field,where)
            query.range,query.span=run,span
            return query
        end
        local money=during("money","sum","income",LOOT)
        local loot=during("loot","sum","value")
        local quantity=during("loot","sum","quantity")
        local kills=during("kills")
        local xp=during("xp","sum","amount")
        local function calc(op,a,b) return {op=op,args={a,b}} end
        local revenue=calc("add",one(money),one(loot))
        local function hourly(f) return {op="per_hour",run=run.run,args={f}} end
        local function perMinute(query)
            return {op="per_minute",run=run.run,args={one(query)}}
        end
        local function tab(v) return {variable="farm_view",equals=v} end
        local items={
            {type="control",control="stopwatch",display="icons",var=run.run,category="Farm",x=24,y=19,w=505,h=78,size=19,color=light},
            value(548,19,341,78,hourly(revenue),20,gold,"CENTER"),
            {type="control",control="fold",var="farm_fold",x=902,y=19,w=74,h=78,style={shape="rect"}},
            {type="control",control="cycle",display="tabs",var="farm_view",value="loot",x=24,y=379,w=952,h=65,
                options={{label=t("Beute","Loot"),value="loot"},{label=t("Verlauf","History"),value="chart"},
                    {label=t("Statistik","Statistics"),value="stats"},{label=t("Runden","Runs"),value="runs"}}}
        }
        local function put(piece,section)
            if piece.type=="value" then piece.empty="—" end
            if section then piece.visible=tab(section) end
            items[#items+1]=piece
        end
        items[2].empty="—"
        local function metric(x,y,w,h,label,formula,color,section)
            local card=box("round",x,y,w,h,"#20252d",nil,nil,8)
            card.role="decoration"
            put(card,section)
            put(text(x+8,y+7,w-16,38,label,12,soft,"CENTER"),section)
            put(value(x+8,y+48,w-16,h-53,formula,23,color or light,"CENTER"),section)
        end
        metric(24,117,308,140,t("Gesamtertrag","Total value"),revenue,gold)
        metric(346,117,308,140,t("XP pro Stunde","XP per hour"),hourly(one(xp)))
        local function bags(field)
            local query=q("raw:item.bagspace","latest",field)
            query.range={last="all"}
            return one(query)
        end
        local green="#9bcba8"
        local card=box("round",668,117,308,140,"#20252d",nil,nil,8)
        card.role="decoration"
        put(card)
        put(text(676,124,292,38,t("Taschen frei / gesamt","Bag slots free / total"),12,soft,"CENTER"))
        put(value(697,165,102,87,bags("free"),23,green,"RIGHT"))
        put(text(799,165,35,87,"/",19,soft,"CENTER"))
        put(value(835,165,113,87,bags("total"),23,green,"LEFT"))
        local function small(x,label,formula,color)
            put(value(x,268,306,52,formula,18,color or light,"CENTER"))
            put(text(x,319,306,42,label,12,soft,"CENTER"))
        end
        small(24,t("Besiegte Gegner","Kills"),one(kills))
        small(346,t("Beutestücke","Items looted"),one(quantity))
        small(668,t("Beutegold","Loot coins"),one(money),gold)
        put({type="table",x=24,y=474,w=952,h=500,size=12,color=light,header=true,
            query=grouped(S.copy(loot),"item","value",500),
            columns={{show="icon",width=58},{show="key",title=t("Gegenstand","Item"),width=360},
                {show="formula",title=t("Menge","Qty"),width=110,formula=one(quantity)},
                {show="formula",title=t("Stück","Each"),width=155,formula=calc("div",one(loot),one(quantity))},
                {show="value",title=t("Wert","Value"),width=180},{show="toggle",title=t("Modus","Mode"),width=137}},
            toggle={states={"vendor","auction-only","none"},labels={t("NPC","NPC"),"AH","—"}}},"loot")
        local minuteLoot=grouped(S.copy(loot),"minute","key",30)
        local minuteMoney=grouped(S.copy(money),"minute","key",30)
        put({type="chart",x=24,y=474,w=952,h=500,color=gold,bars=true,query=minuteLoot,
            title=t("Ertrag je Minute · letzte 30","Value per minute · last 30"),
            formula=calc("add",one(minuteLoot),one(minuteMoney))},"chart")
        metric(24,474,465,170,t("Kills pro Minute","Kills per minute"),perMinute(kills),nil,"stats")
        metric(511,474,465,170,t("Ertrag pro Kill","Value per kill"),calc("div",revenue,one(kills)),gold,"stats")
        metric(24,662,465,170,t("Beutestücke pro Minute","Items per minute"),perMinute(quantity),nil,"stats")
        metric(511,662,465,170,t("XP gesamt","Total XP"),one(xp),nil,"stats")
        put(text(24,854,952,50,t("AH ohne Preis: Wert fehlt.","No auction price: value is missing."),12,soft),"stats")

        local finished={{"category","eq","Farm"},{"state","eq","stopped"}}
        local function history(agg,field)
            local query=grouped(q("intervals",agg,field,finished),"id")
            query.range={last="all"}
            return one(query)
        end
        local function joined(query)
            query=S.copy(query)
            query.range,query.span={last="all"},nil
            query.joins={{source="intervals",time="during"}}
            query.group="link1.id"
            return one(query)
        end
        local historical=calc("add_available",joined(money),joined(loot))
        local duration=history("max","seconds")
        local order=history("max","start").query
        order.limit,order.sort=500,"value"
        put({type="table",x=24,y=474,w=952,h=500,size=12,color=light,query=order,sortable=true,
            columns={{show="formula",title=t("Datum","Date"),width=224,format="start",formula=history("max","start")},
                {show="formula",title=t("Startgebiet","Start zone"),width=208,formula=history("latest","zone")},
                {show="formula",title=t("Dauer","Duration"),width=145,formula=duration},
                {show="formula",title=t("Ertrag","Value"),width=175,formula=historical},
                {show="formula",title=t("Gold/h","Gold/h"),width=175,unit="copper/h",formula=calc("div",calc("mul",historical,{const=3600}),duration)},
                {show="delete_interval",width=73}}},"runs")
        return {background={shape="round",color="#15191f",border="#5c5036",borderWidth=2,radius=14},
            buttons={shape="round",radius=5,fill="#242830",border="#514d42",text=gold,borderWidth=1,size=13,
                active={fill="#514329"},hover={border=gold},pressed={fill="#3a3020"},disabled={text="#74777c"}},
            collapse={keep=109},items=items}
    end},
    -- an account book: two columns, a total and the course
    {id="show-trader",de="Kontobuch",en="Account book",canvas=function(t)
        local light,soft,plus,minus="#eaf3ec","#8fb39a","#7ddc93","#f0907a"
        return {background={shape="rect",color="#10231a",border="#c9a24a",borderWidth=2},items={
            box("rect",0,0,1000,120,"#c9a24a"),
            text(40,28,920,70,t("Kontobuch","Account book"),18,"#10231a"),
            text(60,150,400,50,t("Einnahmen","Income"),12,soft),
            value(60,200,400,100,one(q("money","sum","income")),24,plus),
            text(540,150,400,50,t("Ausgaben","Expenses"),12,soft),
            value(540,200,400,100,one(q("money","sum","expense")),24,minus),
            line(500,150,500,320,soft,1),
            line(60,340,940,340,"#c9a24a",2),line(60,352,940,352,"#c9a24a",1),
            text(60,380,400,60,t("Unterm Strich","Bottom line"),14,light),
            value(460,370,480,90,one(q("money","sum","amount")),24,light,"RIGHT"),
            {type="chart",x=60,y=490,w=880,h=230,query=grouped(q("money","sum","amount"),"day","key",14),color="#c9a24a",width=3},
            {type="table",x=60,y=745,w=880,h=225,query=grouped(q("money","sum","amount"),"cause","value",4),color=light,
                columns={{show="key",width=620},{show="value",width=380}}},
        }}
    end},
    -- a banner with a crest for the level
    {id="show-pve",de="Heldenbanner",en="Hero banner",canvas=function(t)
        local light,soft="#fff4e0","#d9b9ba"
        return {background={shape="round",color="#4a1620",border="#d6a545",borderWidth=2,radius=10},items={
            path({{60,120},{60,620},{170,800},{280,620},{280,120}},"#d6a545",4,true),
            text(60,190,220,90,t("Stufe","Level"),17,soft,"CENTER"),
            value(60,300,220,220,one(q("xp","latest","level")),48,"#ffd66b","CENTER"),
            text(330,90,620,100,t("Erfahrung je Stunde","Experience per hour"),17,soft),
            value(330,190,620,200,rate(q("xp","sum","amount")),40,light),
            line(330,430,950,430,"#d6a545",1),
            text(330,480,190,100,"Kills",17,soft),value(330,590,190,180,one(q("kills")),32,light),
            text(540,480,190,100,t("Quests","Quests"),17,soft),value(540,590,190,180,one(q("quests",nil,nil,DONE)),32,light),
            text(750,480,200,100,t("Tode","Deaths"),17,soft),value(750,590,200,180,one(q("life",nil,nil,{{"state","eq","dead"}})),32,"#ff9b8a"),
        }}
    end},
    -- a boarding pass: stub on the right, dashed tear line
    {id="show-traveller",de="Reisepass",en="Travel pass",canvas=function(t)
        local ink,soft="#12324a","#5d7f96"
        local items={box("rect",0,0,1000,170,"#1f7aa8"),
            text(40,45,640,90,t("Unterwegs in Azeroth","Travelling Azeroth"),22,"#ffffff"),
            text(760,45,200,90,t("Fahrkarte","Ticket"),17,"#d7eefa","CENTER"),
            text(40,220,300,80,t("Gebiete","Zones"),17,soft),value(40,300,300,170,one(q("zones","distinct","zone")),36,ink),
            text(360,220,320,80,t("Orte","Places"),17,soft),value(360,300,320,170,one(q("zones","distinct","subzone")),36,ink),
            text(40,520,300,80,t("Strecke (Yards)","Distance (yards)"),17,soft),value(40,600,300,130,one(q("movement","sum","yards")),24,ink),
            text(360,520,320,80,t("Reisekosten","Travel costs"),17,soft),value(360,600,320,130,one(q("money","sum","expense",{{"cause","eq","taxi"}})),24,ink),
            {type="chart",x=40,y=760,w=640,h=200,query=grouped(q("movement","sum","yards"),"day","key",14),color="#1f7aa8",width=2},
            text(760,240,200,90,t("Flüge","Flights"),17,soft,"CENTER"),
            value(760,340,200,200,one(q("money",nil,nil,{{"cause","eq","taxi"},{"expense","gt",0}})),34,"#1f7aa8","CENTER"),
            text(760,600,200,90,t("Spielzeit","Play time"),17,soft,"CENTER"),
            value(740,700,240,130,one({source="activity"}),18,ink,"CENTER"),
        }
        for i=0,9 do items[#items+1]=line(720,190+i*80,720,230+i*80,"#9dbccd",2) end
        return {background={shape="round",color="#eef6fa",border="#1f7aa8",borderWidth=2,radius=16},items=items}
    end},
    -- a display case with six coloured compartments
    {id="show-collector",de="Schaukasten",en="Display case",canvas=function(t)
        local items={}
        local cells={
            {t("Gegenstände","Items"),q("loot","distinct","item"),"#3d2f66","#c9b4ff"},
            {t("Gegnerarten","Enemy types"),q("kills","distinct","name"),"#5c2b2b","#ffb3a8"},
            {t("Gebiete","Zones"),q("zones","distinct","zone"),"#1f4d4a","#9af0e2"},
            {t("Erfolge","Achievements"),q("achievements"),"#5a4716","#ffdf85"},
            {t("Sammlung","Collection"),q("collection"),"#22456b","#a9d5ff"},
            {t("Hergestellt","Crafted"),q("crafts","sum","count"),"#2f5426","#b9f2a3"},
        }
        for i,c in ipairs(cells) do
            local x,y=35+((i-1)%3)*315,60+math.floor((i-1)/3)*455
            items[#items+1]=box("round",x,y,300,425,c[3],c[4],1,10)
            items[#items+1]=value(x+10,y+70,280,190,one(c[2]),30,c[4],"CENTER")
            items[#items+1]=text(x+10,y+300,280,90,c[1],12,"#ffffff","CENTER")
        end
        return {background={shape="round",color="#17131f",border="#6d5a3a",borderWidth=6,radius=8},items=items}
    end},
    -- a scoreboard
    {id="show-pvp",de="Kampftafel",en="Scoreboard",canvas=function(t)
        local light,soft,red,blue="#ffffff","#a9b0bd","#ff5d5d","#5da8ff"
        return {background={shape="rect",color="#0c0e13",border="#2c3240",borderWidth=3},items={
            box("rect",0,0,490,30,red),box("rect",510,0,490,30,blue),
            text(40,80,400,90,t("Duelle gewonnen","Duels won"),17,soft,"CENTER"),
            value(40,180,400,260,one(q("duels",nil,nil,{{"result","eq","won"}})),44,red,"CENTER"),
            text(450,230,100,160,":",34,light,"CENTER"),
            text(560,80,400,90,t("Duelle verloren","Duels lost"),17,soft,"CENTER"),
            value(560,180,400,260,one(q("duels",nil,nil,{{"result","in",{"lost","fled"}}})),44,blue,"CENTER"),
            line(60,500,940,500,"#2c3240",2),
            text(40,550,290,90,t("Schlachtfelder","Battlegrounds"),17,soft,"CENTER"),value(40,650,290,200,one(q("pvp_match")),34,light,"CENTER"),
            text(355,550,290,90,t("Ehre","Honor"),17,soft,"CENTER"),value(355,650,290,200,one(q("pvp_match","sum","honor")),34,"#ffd66b","CENTER"),
            text(670,550,290,90,t("Spieler gesehen","Players seen"),17,soft,"CENTER"),value(670,650,290,200,one(q("players","distinct","guid")),34,light,"CENTER"),
        }}
    end},
}
for _,lead in ipairs(W.LEADS) do
    local byLang={}
    for _,lang in ipairs({"de","en"}) do
        byLang[lang]={omniview=S.FORMAT2,id=lead.id,title=lead[lang],view="canvas",builtin=true,scope=lead.scope,
            titles={de=lead.de,en=lead.en},canvas=lead.canvas(function(de,en) return lang=="en" and en or de end)}
    end
    S.addLocalized(byLang)
end

-- Further ready-made parts with words of their own: a notepad and the way of the gold as a flow.
W.EXTRAS={
    {id="show-notes",de="Notizblock",en="Notepad",view="canvas",canvas=function(t)
        local ink="#2a2a33"
        local items={box("rect",0,0,1000,110,"#c9463d"),text(50,18,900,80,t("Notizen","Notes"),18,"#ffffff"),line(120,110,120,1000,"#e8a09a",2)}
        for i=1,7 do items[#items+1]=line(0,110+i*118,1000,110+i*118,"#c9d6e6",1) end
        items[#items+1]={type="checklist",x=150,y=125,w=820,h=460,symbols="check",color=ink,rows={
            {text=t("Doppelklick: Text ändern","Double-click: change the text")},{text=t("Rechtsklick: Zeile dazu","Right click: add a line")},{text="…"},{text="…"}}}
        items[#items+1]=text(150,610,820,330,t("Platz für eigene Gedanken","Room for your own thoughts"),14,"#6a6f80")
        -- heading and free text can be changed on a fixed display too
        items[2].editable,items[#items].editable=true,true
        return {background={shape="rect",color="#fffbe8",border="#d8cfa8",borderWidth=1},items=items}
    end},
    {id="show-flow",de="Woher das Gold kommt, wohin es geht",en="Where the gold comes from and goes",view="sankey",flows=function(t)
        local purse={label=t("Geldbeutel","Purse")}
        return {{stage=1,from="cause",to=purse,query=q("money","sum","income",{{"income","gt",0}})},
            {stage=2,from=purse,to="cause",query=q("money","sum","expense",{{"expense","gt",0}})}}
    end},
}
for _,extra in ipairs(W.EXTRAS) do
    local byLang={}
    for _,lang in ipairs({"de","en"}) do
        local function pick(de,en) return lang=="en" and en or de end
        byLang[lang]={omniview=S.FORMAT2,id=extra.id,title=extra[lang],view=extra.view,builtin=true,
            titles={de=extra.de,en=extra.en},canvas=extra.canvas and extra.canvas(pick),flows=extra.flows and extra.flows(pick)}
    end
    S.addLocalized(byLang)
end

-- Prepared workspaces: {library id, x, y, w, h, look?} on the 24 column grid. Owner 16.12.2026: they show the
-- range of tools. R4-230 (owner 21.12.2026: "die hässlichen und nicht nützlichen Schaltflächen aus den Templates
-- entfernen"): no more row of small single numbers in special shapes; the large displays fill the page.
local AREA={area=true}
local function starter(id,de,en,range,items)
    return {id=id,de=de,en=en,range=range,items=items}
end
S.STARTERS={
    starter("farmer","Farmer","Farmer","week",{
        {"show-farmer",0,0,9,20},{"pre-loot-type",9,0,8,10},{"pre-top-mobs",17,0,7,20},
        {"pre-loot-heat",9,10,8,10},{"pre-map-loot",0,20,13,14,AREA},{"pre-gather-node",13,20,11,14}}),
    starter("trader","Händler","Trader","week",{
        {"show-trader",0,0,9,20},{"show-flow",9,0,15,10},{"pre-income-pie",9,10,8,10},{"pre-gold-day",17,10,7,10},
        {"pre-bag-items",0,20,14,10},{"show-notes",14,20,10,10}}),
    starter("pve","PvE und Leveln","PvE and levelling","week",{
        {"show-pve",0,0,14,10},{"pre-top-mobs",14,0,10,10},{"pre-damage-time",0,10,14,9},{"pre-damage-ability",14,10,10,9},
        {"pre-map-kills",0,19,12,14,AREA},{"pre-xp-day",12,19,12,14}}),
    starter("traveller","Reisender","Traveller","week",{
        {"show-traveller",0,0,14,12},{"current-zone",14,0,10,4},{"zone-changes",14,4,10,8},
        {"pre-map-routes",0,12,12,14},{"pre-map-speed",12,12,12,14,AREA},{"pre-loot-heat",0,26,12,10},{"show-notes",12,26,12,10}}),
    starter("collector","Sammler","Collector","week",{
        {"show-collector",0,0,13,14},{"pre-loot-type",13,0,11,14},{"pre-look-latest",0,14,8,14},{"pre-gather-map",8,14,16,14,AREA},
        {"pre-gather-node",0,28,13,10},{"show-notes",13,28,11,10}}),
    starter("pvp","Spieler gegen Spieler","Player versus player","week",{
        {"show-pvp",0,0,13,12},{"pre-look-target",13,0,11,12},{"pre-map-encounters",0,12,14,14,AREA},{"pvp-match-honor",14,12,10,14},
        {"pre-death-killer",0,26,13,9},{"pre-damage-time",13,26,11,9}}),
}
