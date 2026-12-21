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

-- R4-230: a row of tabs (a cycle control shown as tabs); list = {{label,value},...}, the first is chosen
local function tabs(var,list,x,y,w,h)
    local options={}
    for i,o in ipairs(list) do options[i]={label=o[1],value=o[2]} end
    return {type="control",control="cycle",display="tabs",var=var,value=list[1][2],x=x,y=y,w=w,h=h,options=options}
end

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
            -- R4-230: Stop keeps the run's value with the prices of that moment (own entries, "Ziele" tab)
            {type="control",control="stopwatch",display="icons",var=run.run,category="Farm",x=24,y=19,w=430,h=78,size=19,color=light,
                onStop={{record="Farmrunden",text=t("Runde","Run"),value=S.copy(revenue)}}},
            value(548,19,341,78,hourly(revenue),20,gold,"CENTER"),
            {type="control",control="fold",var="farm_fold",x=902,y=19,w=74,h=78,style={shape="rect"}},
            {type="control",control="cycle",display="tabs",var="farm_view",value="loot",x=24,y=379,w=952,h=65,
                options={{label=t("Beute","Loot"),value="loot"},{label=t("Verlauf","History"),value="chart"},
                    {label=t("Statistik","Statistics"),value="stats"},{label=t("Runden","Runs"),value="runs"},{label=t("Ziele","Goals"),value="goals"}}}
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
        -- R4-230 (owner 21.12.2026: "coole Schaltflächen, die den Nutzen und die Bandbreite zeigen"): a new run in one
        -- click (the old one keeps its value), goals that warn, and a note that keeps the value of now
        put({type="control",control="button",var="farm_new",label=t("Neue Runde","New run"),x=462,y=19,w=67,h=78,
            style={icon="reset",show="icon"},confirm=t("Neue Runde beginnen? Die laufende endet und behält ihren Ertrag.","Start a new run? The current one ends and keeps its value."),
            actions={{watch=run.run,["do"]="restart"}}})
        put({type="control",control="number",var="farm_goal",label=t("Ziel Gold pro Stunde (0 = aus)","Gold per hour goal (0 = off)"),
            value=0,min=0,step=100000,unit="copper",x=24,y=474,w=952,h=66,size=13,color=light},"goals")
        put({type="control",control="number",var="farm_bags",label=t("Warnen unter freien Taschenplätzen","Warn below free bag slots"),
            value=4,min=0,max=100,x=24,y=546,w=952,h=66,size=13,color=light},"goals")
        put({type="control",control="text",var="farm_note",label=t("Notiz","Note"),x=24,y=618,w=600,h=66,size=13,color=light},"goals")
        put({type="control",control="button",var="farm_keep",label=t("Zwischenstand merken","Keep current value"),x=636,y=618,w=340,h=66,
            actions={{record="Farmrunden",text={var="farm_note"},value=S.copy(revenue)},{reset="farm_note"}}},"goals")
        local kept=q("own_entries","sum","value",{{"list","eq","Farmrunden"}})
        kept.group,kept.range,kept.limit,kept.sort="id",{last="all"},200,"key"
        put({type="table",x=24,y=696,w=952,h=278,size=12,color=light,header=true,query=kept,
            columns={{show="key",title=t("Festgehalten","Kept"),width=330},
                {show="formula",title=t("Zeitpunkt","When"),width=290,format="start",formula=one(q("own_entries","max","t"))},
                {show="value",title=t("Ertrag","Value"),unit="copper",width=300},{show="delete_entry",width=80}}},"goals")
        return {background={shape="round",color="#15191f",border="#5c5036",borderWidth=2,radius=14},
            buttons={shape="round",radius=5,fill="#242830",border="#514d42",text=gold,borderWidth=1,size=13,
                active={fill="#514329"},hover={border=gold},pressed={fill="#3a3020"},disabled={text="#74777c"}},
            collapse={keep=109},items=items},
            -- warnings: below the goal while a run is on, bags almost full (later wins the text)
            {{when={all={{timer=true},{value=hourly(S.copy(revenue)),op="lt",to={var="farm_goal"}}}},
                style={border="#e5a03a",icon="coin",caption=t("Unter dem Gold-Ziel","Below the gold goal")}},
             {when={value={game="freeBagSlots"},op="lt",to={var="farm_bags"}},
                style={border="#e0453a",icon="triangle",caption=t("Taschen fast voll","Bags almost full"),sound="warning"}}}
    end},
    -- R4-230 (owner 21.12.2026: "die Vorlagen komplett überarbeiten, außer dem Farm-Tracker"): every lead shows other
    -- building blocks: tabs, buttons with actions, a row click that filters, own entries, warnings, celebrations, a fold.
    -- an account book: overview with a gold reserve, causes with a drilldown, own bookings
    {id="show-trader",de="Kontobuch",en="Account book",canvas=function(t)
        local light,soft,plus,minus,gold="#eaf3ec","#8fb39a","#7ddc93","#f0907a","#c9a24a"
        local items={
            box("rect",0,0,1000,110,gold),
            text(40,18,920,74,t("Kontobuch","Account book"),18,"#10231a"),
            tabs("book_tab",{{t("Übersicht","Overview"),"sum"},{t("Ursachen","Causes"),"cause"},{t("Buchungen","Bookings"),"own"}},40,125,920,58),
        }
        local function add(piece,tab) if tab then piece.visible={variable="book_tab",equals=tab} end; items[#items+1]=piece end
        add(text(60,205,400,45,t("Einnahmen","Income"),12,soft),"sum")
        add(value(60,250,400,95,one(q("money","sum","income")),24,plus),"sum")
        add(text(540,205,400,45,t("Ausgaben","Expenses"),12,soft),"sum")
        add(value(540,250,400,95,one(q("money","sum","expense")),24,minus),"sum")
        add(line(500,205,500,350,soft,1),"sum")
        add(line(60,368,940,368,gold,2),"sum"); add(line(60,378,940,378,gold,1),"sum")
        add(text(60,395,400,60,t("Unterm Strich","Bottom line"),14,light),"sum")
        add(value(460,390,480,70,one(q("money","sum","amount")),22,light,"RIGHT"),"sum")
        add({type="chart",x=60,y=480,w=880,h=280,query=grouped(q("money","sum","amount"),"day","key",14),color=gold,width=3,
            title=t("Je Tag","Per day")},"sum")
        add({type="control",control="number",var="book_reserve",label=t("Gold-Reserve (0 = aus)","Gold reserve (0 = off)"),value=0,min=0,
            step=100000,unit="copper",x=60,y=790,w=880,h=66,size=12,color=light},"sum")
        add(text(60,865,880,95,t("Fällt dein Gold unter die Reserve, leuchtet der Rahmen rot und es ertönt ein Warnton.",
            "When your gold falls below the reserve, the frame turns red and a warning sounds."),11,soft),"sum")
        -- causes: a click on a row filters the course; the × shows everything again
        add({type="control",control="select",var="book_cause",label=t("Verlauf für","Course for"),x=60,y=200,w=880,h=50,size=12,color=light},"cause")
        add({type="table",x=60,y=260,w=880,h=330,query=grouped(q("money","sum","amount"),"cause","value",12),color=light,select="book_cause",
            sortable=true,header=true,columns={{show="key",title=t("Ursache","Cause"),width=560},{show="value",title=t("Summe","Total"),width=440}}},"cause")
        add({type="chart",x=60,y=610,w=880,h=350,query=grouped(q("money","sum","amount",{{"cause","eq",{var="book_cause"}}}),"day","key",14),
            color=gold,width=3,bars=true,title=t("Je Tag · Klick auf eine Ursache filtert","Per day · click a cause to filter")},"cause")
        -- own bookings: what the game does not see (a deal in the trade channel, a loan to a friend)
        add({type="control",control="text",var="book_what",label=t("Wofür","What for"),x=60,y=200,w=880,h=60,size=12,color=light},"own")
        add({type="control",control="number",var="book_amount",label=t("Betrag","Amount"),value=0,min=0,step=10000,unit="copper",
            x=60,y=268,w=880,h=60,size=12,color=light},"own")
        add({type="control",control="button",var="book_in",label=t("+ Einnahme buchen","+ Book income"),x=60,y=338,w=430,h=60,
            actions={{record="Kontobuch",text={var="book_what"},value={var="book_amount"}},{reset="book_what"}},enabled={variable="book_what"}},"own")
        add({type="control",control="button",var="book_out",label=t("− Ausgabe buchen","− Book expense"),x=510,y=338,w=430,h=60,
            actions={{record="Kontobuch",text={var="book_what"},value={op="neg",args={{var="book_amount"}}}},{reset="book_what"}},enabled={variable="book_what"}},"own")
        local booked=q("own_entries","sum","value",{{"list","eq","Kontobuch"}})
        local list=S.copy(booked)
        list.group,list.sort,list.limit="id","key",200
        add({type="table",x=60,y=415,w=880,h=440,query=list,color=light,header=true,
            columns={{show="key",title=t("Buchung","Booking"),width=420},
                {show="formula",title=t("Wann","When"),width=220,format="start",formula=one(q("own_entries","max","t"))},
                {show="value",title=t("Betrag","Amount"),unit="copper",width=280},{show="delete_entry",width=80}}},"own")
        add(text(60,875,440,70,t("Eigene Buchungen gesamt","Own bookings in total"),12,soft),"own")
        local total=value(500,870,440,80,one(booked),18,light,"RIGHT")
        total.unit,total.empty="copper","—"
        add(total,"own")
        return {background={shape="rect",color="#10231a",border=gold,borderWidth=2},
            buttons={shape="rect",fill="#183326",border="#3d6b50",text=light,borderWidth=1,size=12,
                active={fill="#2c5a40",border=gold},hover={border=gold},disabled={text="#5d7466"}},items=items},
            {{when={value={game="money"},op="lt",to={var="book_reserve"}},
                style={border="#f0907a",icon="coin",caption=t("Unter der Gold-Reserve","Below the gold reserve"),sound="warning"}}}
    end},
    -- a banner with a crest for the level: fight, goals, and a diary the banner writes itself
    {id="show-pve",de="Heldenbanner",en="Hero banner",canvas=function(t)
        local light,soft,gold="#fff4e0","#d9b9ba","#ffd66b"
        local level=one(q("xp","latest","level"))
        local hourly=rate((function() local x=q("xp","sum","amount"); x.range={last="session"}; return x end)())
        local items={
            path({{40,60},{40,560},{150,740},{260,560},{260,60}},"#d6a545",4,true),
            text(40,130,220,80,t("Stufe","Level"),17,soft,"CENTER"),
            value(40,230,220,220,level,48,gold,"CENTER"),
            tabs("hero_tab",{{t("Kampf","Fight"),"fight"},{t("Ziele","Goals"),"goals"},{t("Tagebuch","Diary"),"diary"}},300,40,660,62),
        }
        local function add(piece,tab) piece.visible={variable="hero_tab",equals=tab}; items[#items+1]=piece end
        add(text(300,130,660,70,t("Erfahrung je Stunde (Sitzung)","Experience per hour (session)"),15,soft),"fight")
        add(value(300,200,660,160,hourly,38,light),"fight")
        add(line(300,385,960,385,"#d6a545",1),"fight")
        add(text(300,405,200,60,"Kills",15,soft),"fight"); add(value(300,465,200,120,one(q("kills")),28,light),"fight")
        add(text(530,405,200,60,t("Quests","Quests"),15,soft),"fight"); add(value(530,465,200,120,one(q("quests",nil,nil,DONE)),28,light),"fight")
        add(text(760,405,200,60,t("Tode","Deaths"),15,soft),"fight"); add(value(760,465,200,120,one(q("life",nil,nil,{{"state","eq","dead"}})),28,"#ff9b8a"),"fight")
        add({type="chart",x=300,y=620,w=660,h=340,query=grouped(q("xp","sum","amount"),"day","key",14),color=gold,bars=true,
            title=t("Erfahrung je Tag","Experience per day")},"fight")
        add({type="control",control="number",var="hero_goal",label=t("Ziel EP pro Stunde (0 = aus)","XP per hour goal (0 = off)"),value=0,min=0,step=1000,
            x=300,y=130,w=660,h=70,size=12,color=light},"goals")
        add(text(300,215,400,60,t("Gerade","Right now"),13,soft),"goals")
        add(value(700,210,260,70,hourly,20,light,"RIGHT"),"goals")
        add({type="control",control="number",var="hero_level",label=t("Zielstufe","Target level"),value=60,min=1,max=100,
            x=300,y=310,w=660,h=70,size=12,color=light},"goals")
        add(text(300,395,400,60,t("Noch Stufen","Levels to go"),13,soft),"goals")
        add(value(700,390,260,70,{op="sub",args={{var="hero_level"},level}},20,gold,"RIGHT"),"goals")
        add(text(300,500,660,300,t("Liegt die Erfahrung je Stunde unter dem Ziel, färbt sich der Rahmen. Stufenaufstiege und besiegte Bosse feiert das Banner eine halbe Minute lang und schreibt sie ins Tagebuch.",
            "When the experience per hour is below the goal, the frame changes colour. The banner celebrates level ups and bosses for half a minute and writes them into the diary."),12,soft),"goals")
        local diary=q("own_entries","max","value",{{"list","eq","Heldentagebuch"}})
        diary.group,diary.sort,diary.limit,diary.range="id","key",200,{last="all"}
        add({type="table",x=300,y=130,w=660,h=830,query=diary,color=light,header=true,
            columns={{show="key",title=t("Ereignis","Event"),width=330},
                {show="formula",title=t("Wann","When"),width=280,format="start",formula=one(q("own_entries","max","t"))},
                {show="value",title=t("Stufe","Level"),width=150},{show="delete_entry",width=80}}},"diary")
        return {background={shape="round",color="#4a1620",border="#d6a545",borderWidth=2,radius=10},
            buttons={shape="round",radius=4,fill="#5e1f2a",border="#d6a545",text=light,borderWidth=1,size=13,
                active={fill="#8a3040"},hover={border=gold}},items=items},
            {{when={value=hourly,op="lt",to={var="hero_goal"}},style={border="#ff9b8a",caption=t("EP pro Stunde unter dem Ziel","XP per hour below the goal")}},
             {when={event="boss-kill",seconds=30},style={border=gold,icon="skull",caption=t("Boss besiegt!","Boss defeated!"),sound="ping"},
                ["do"]={{record="Heldentagebuch",text=t("Boss besiegt","Boss defeated"),value=level}}},
             {when={event="level-up",seconds=30},style={border=gold,icon="star",caption=t("Stufenaufstieg!","Level up!"),sound="ping"},
                ["do"]={{record="Heldentagebuch",text=t("Stufenaufstieg","Level up"),value=level}}}}
    end},
    -- a boarding pass: stub on the right that stays when folded, a list of places to go
    {id="show-traveller",de="Reisepass",en="Travel pass",canvas=function(t)
        local ink,soft,blue="#12324a","#5d7f96","#1f7aa8"
        local items={box("rect",0,0,1000,170,blue),
            text(40,45,640,90,t("Unterwegs in Azeroth","Travelling Azeroth"),22,"#ffffff"),
            text(730,45,170,90,t("Fahrkarte","Ticket"),17,"#d7eefa","CENTER"),
            {type="control",control="button",var="pass_fold",label=t("Nur die Fahrkarte","Ticket only"),x=905,y=45,w=80,h=90,
                style={icon="menu",show="icon"},actions={{fold="toggle"}}},
            tabs("pass_tab",{{t("Pass","Pass"),"pass"},{t("Reiseziele","Destinations"),"plan"}},40,190,640,58),
        }
        local function add(piece,tab) piece.visible={variable="pass_tab",equals=tab}; items[#items+1]=piece end
        add(text(40,270,300,60,t("Gebiete","Zones"),15,soft),"pass"); add(value(40,330,300,130,one(q("zones","distinct","zone")),32,ink),"pass")
        add(text(360,270,320,60,t("Orte","Places"),15,soft),"pass"); add(value(360,330,320,130,one(q("zones","distinct","subzone")),32,ink),"pass")
        add(text(40,480,300,60,t("Strecke (Yards)","Distance (yards)"),15,soft),"pass"); add(value(40,540,300,100,one(q("movement","sum","yards")),22,ink),"pass")
        add(text(360,480,320,60,t("Reisekosten","Travel costs"),15,soft),"pass")
        add(value(360,540,320,100,one(q("money","sum","expense",{{"cause","eq","taxi"}})),22,ink),"pass")
        add({type="chart",x=40,y=670,w=640,h=290,query=grouped(q("movement","sum","yards"),"day","key",14),color=blue,width=2,
            title=t("Strecke je Tag","Distance per day")},"pass")
        add({type="control",control="text",var="pass_next",label=t("Nächstes Ziel","Next destination"),x=40,y=270,w=640,h=62,size=12,color=ink},"plan")
        add({type="control",control="button",var="pass_add",label=t("Auf die Liste","Add to the list"),x=40,y=342,w=640,h=60,
            actions={{record="Reiseziele",text={var="pass_next"}},{reset="pass_next"}},enabled={variable="pass_next"}},"plan")
        local plan=q("own_entries",nil,nil,{{"list","eq","Reiseziele"}})
        plan.group,plan.sort,plan.limit,plan.range="id","key",200,{last="all"}
        add({type="table",x=40,y=420,w=640,h=430,query=plan,color=ink,header=true,
            columns={{show="key",title=t("Ziel","Destination"),width=640},{show="entry_done",title=t("Dort","Been"),width=200},{show="delete_entry",width=160}}},"plan")
        add(text(40,870,420,80,t("Schon dort gewesen","Already been"),13,soft),"plan")
        local been=q("own_entries",nil,nil,{{"list","eq","Reiseziele"},{"done","eq",true}})
        been.range={last="all"}
        add(value(460,865,220,90,one(been),20,ink,"RIGHT"),"plan")
        items[#items+1]=text(740,240,240,80,t("Flüge","Flights"),15,soft,"CENTER")
        items[#items+1]=value(740,330,240,190,one(q("money",nil,nil,{{"cause","eq","taxi"},{"expense","gt",0}})),32,blue,"CENTER")
        items[#items+1]=text(740,600,240,80,t("Spielzeit","Play time"),15,soft,"CENTER")
        items[#items+1]=value(730,690,260,130,one({source="activity"}),18,ink,"CENTER")
        for i=0,9 do items[#items+1]=line(720,190+i*80,720,230+i*80,"#9dbccd",2) end
        return {background={shape="round",color="#eef6fa",border=blue,borderWidth=2,radius=16},
            buttons={shape="round",radius=6,fill="#dcebf3",border="#9dbccd",text=ink,borderWidth=1,size=12,
                active={fill=blue,text="#ffffff"},hover={border=blue},disabled={text="#9db1bf"}},
            collapse={x=720,y=0,w=280,h=1000,edge="right"},items=items}
    end},
    -- a display case: six compartments are buttons; the chosen one opens its list below
    {id="show-collector",de="Schaukasten",en="Display case",canvas=function(t)
        local cells={
            {"items",t("Gegenstände","Items"),q("loot","distinct","item"),"#3d2f66","#c9b4ff",
                {query=grouped(q("loot","sum","quantity"),"item","value",200),columns={{show="icon",width=80},{show="key",width=640},{show="value",width=280}}}},
            {"enemies",t("Gegnerarten","Enemy types"),q("kills","distinct","name"),"#5c2b2b","#ffb3a8",
                {query=grouped(q("kills"),"name","value",200),columns={{show="key",width=700},{show="value",width=300}}}},
            {"zones",t("Gebiete","Zones"),q("zones","distinct","zone"),"#1f4d4a","#9af0e2",
                {query=grouped(q("zones","distinct","subzone"),"zone","value",200),columns={{show="key",width=700},{show="value",title=t("Orte","Places"),width=300}}}},
            {"feats",t("Erfolge","Achievements"),q("achievements"),"#5a4716","#ffdf85",
                {query=grouped(q("achievements","sum","points"),"name","key",200),columns={{show="key",width=700},{show="value",title=t("Punkte","Points"),width=300}}}},
            {"collection",t("Sammlung","Collection"),q("collection"),"#22456b","#a9d5ff",
                {query=grouped(q("collection"),"kind","value",50),columns={{show="key",width=700},{show="value",width=300}}}},
            {"crafts",t("Hergestellt","Crafted"),q("crafts","sum","count"),"#2f5426","#b9f2a3",
                {query=grouped(q("crafts","sum","count"),"item","value",200),columns={{show="key",width=700},{show="value",width=300}}}},
        }
        local options={}
        for i,c in ipairs(cells) do options[i]={label=c[2],value=c[1]} end
        local items={{type="control",control="cycle",var="case_pick",value="items",options=options,x=0,y=970,w=300,h=30,size=10,visible={variable="case_never"}}}
        for i,c in ipairs(cells) do
            local x,y=30+((i-1)%3)*320,30+math.floor((i-1)/3)*215
            local shown={variable="case_pick",equals=c[1]}
            items[#items+1]=box("round",x,y,300,200,c[4],c[5],1,10)
            items[#items+1]=value(x+10,y+15,280,105,one(c[3]),26,c[5],"CENTER")
            items[#items+1]={type="control",control="button",var="case_"..c[1],label=c[2],x=x+20,y=y+128,w=260,h=56,
                style={fill=c[4],border=c[5],text="#ffffff",active={fill=c[5],text=c[4]}},
                actions={{set="case_pick",value=c[1]}},active=shown}
            local list=c[6]
            list.type,list.x,list.y,list.w,list.h,list.color,list.sortable,list.visible="table",30,480,940,490,"#ffffff",true,shown
            list.size=12
            items[#items+1]=list
        end
        return {background={shape="round",color="#17131f",border="#6d5a3a",borderWidth=6,radius=8},
            buttons={shape="pill",borderWidth=1,size=12,font="head",hover={border="#ffffff"}},items=items}
    end},
    -- a scoreboard: duels, battlegrounds and who you meet; a player in the target lights it up
    {id="show-pvp",de="Kampftafel",en="Scoreboard",canvas=function(t)
        local light,soft,red,blue="#ffffff","#a9b0bd","#ff5d5d","#5da8ff"
        local won,lost={{"result","eq","won"}},{{"result","in",{"lost","fled"}}}
        local items={box("rect",0,0,490,24,red),box("rect",510,0,490,24,blue),
            tabs("pvp_tab",{{t("Duelle","Duels"),"duel"},{t("Schlachtfelder","Battlegrounds"),"bg"},{t("Begegnungen","Encounters"),"seen"}},40,45,920,62)}
        local function add(piece,tab) piece.visible={variable="pvp_tab",equals=tab}; items[#items+1]=piece end
        add(text(40,130,400,60,t("Gewonnen","Won"),15,soft,"CENTER"),"duel")
        add(value(40,190,400,180,one(q("duels",nil,nil,won)),40,red,"CENTER"),"duel")
        add(text(450,200,100,140,":",30,light,"CENTER"),"duel")
        add(text(560,130,400,60,t("Verloren","Lost"),15,soft,"CENTER"),"duel")
        add(value(560,190,400,180,one(q("duels",nil,nil,lost)),40,blue,"CENTER"),"duel")
        add({type="table",x=40,y=400,w=920,h=560,query=grouped(q("duels"),"opponent","value",100),color=light,header=true,sortable=true,
            columns={{show="key",title=t("Gegner","Opponent"),width=460},{show="value",title=t("Duelle","Duels"),width=180},
                {show="formula",title=t("Siege","Won"),width=180,formula=one(q("duels",nil,nil,won))},
                {show="formula",title=t("Niederlagen","Lost"),width=180,formula=one(q("duels",nil,nil,lost))}}},"duel")
        add(text(40,130,290,60,t("Spiele","Matches"),15,soft,"CENTER"),"bg"); add(value(40,190,290,130,one(q("pvp_match")),32,light,"CENTER"),"bg")
        add(text(355,130,290,60,t("Ehre","Honor"),15,soft,"CENTER"),"bg"); add(value(355,190,290,130,one(q("pvp_match","sum","honor")),32,"#ffd66b","CENTER"),"bg")
        add(text(670,130,290,60,t("Zeit","Time"),15,soft,"CENTER"),"bg"); add(value(670,190,290,130,one(q("pvp_match","sum","seconds")),20,light,"CENTER"),"bg")
        add({type="table",x=40,y=360,w=920,h=600,query=grouped(q("pvp_match"),"name","value",50),color=light,header=true,sortable=true,
            columns={{show="key",title=t("Schlachtfeld","Battleground"),width=520},{show="value",title=t("Spiele","Matches"),width=200},
                {show="formula",title=t("Ehre","Honor"),width=280,formula=one(q("pvp_match","sum","honor"))}}},"bg")
        add(text(40,130,440,60,t("Spieler gesehen","Players seen"),15,soft,"CENTER"),"seen")
        add(value(40,190,440,130,one(q("players","distinct","guid")),32,light,"CENTER"),"seen")
        add(text(520,130,440,60,t("Angreifer","Attackers"),15,soft,"CENTER"),"seen")
        add(value(520,190,440,130,one(q("attackers","distinct","name")),32,red,"CENTER"),"seen")
        add({type="table",x=40,y=360,w=920,h=600,query=grouped(q("attackers"),"name","value",100),color=light,header=true,sortable=true,
            columns={{show="key",title=t("Wer dich angegriffen hat","Who attacked you"),width=700},{show="value",title=t("Mal","Times"),width=300}}},"seen")
        return {background={shape="rect",color="#0c0e13",border="#2c3240",borderWidth=3},
            buttons={shape="rect",fill="#161a22",border="#2c3240",text=light,borderWidth=1,size=13,font="head",
                active={fill="#2a1c22",border=red},hover={border=blue}},items=items},
            {{when={event="target",seconds=5},style={border=red,icon="skull",caption=t("Spieler im Ziel","Player targeted"),sound="ping"}}}
    end},
}
for _,lead in ipairs(W.LEADS) do
    local byLang={}
    for _,lang in ipairs({"de","en"}) do
        local canvas,rules=lead.canvas(function(de,en) return lang=="en" and en or de end)
        byLang[lang]={omniview=S.FORMAT2,id=lead.id,title=lead[lang],view="canvas",builtin=true,scope=lead.scope,
            titles={de=lead.de,en=lead.en},canvas=canvas,rules=rules}
    end
    S.addLocalized(byLang)
end

-- Further ready-made parts with words of their own: a notepad and the way of the gold as a flow.
W.EXTRAS={
    -- R4-230: notes are own entries: pin one, tick it off, throw it away; the free text stays below
    {id="show-notes",de="Notizblock",en="Notepad",view="canvas",canvas=function(t)
        local ink,red="#2a2a33","#c9463d"
        local items={box("rect",0,0,1000,110,red),text(50,18,900,80,t("Notizen","Notes"),18,"#ffffff"),line(120,110,120,1000,"#e8a09a",2)}
        for i=1,7 do items[#items+1]=line(0,110+i*118,1000,110+i*118,"#c9d6e6",1) end
        items[#items+1]={type="control",control="text",var="note_new",label=t("Neue Notiz","New note"),x=150,y=130,w=560,h=70,size=12,color=ink}
        items[#items+1]={type="control",control="button",var="note_pin",label=t("Anheften","Pin"),x=725,y=130,w=245,h=70,
            style={icon="plus"},actions={{record="Notizblock",text={var="note_new"}},{reset="note_new"}},enabled={variable="note_new"}}
        local notes=q("own_entries",nil,nil,{{"list","eq","Notizblock"}})
        notes.group,notes.sort,notes.limit,notes.range="id","key",200,{last="all"}
        items[#items+1]={type="table",x=150,y=215,w=820,h=470,query=notes,color=ink,size=12,
            columns={{show="entry_done",width=110},{show="key",width=770},{show="delete_entry",width=120}}}
        items[#items+1]=text(150,710,820,260,t("Platz für eigene Gedanken (Doppelklick zum Schreiben)","Room for your own thoughts (double-click to write)"),13,"#6a6f80")
        -- heading and free text can be changed on a fixed display too
        items[2].editable,items[#items].editable=true,true
        return {background={shape="rect",color="#fffbe8",border="#d8cfa8",borderWidth=1},
            buttons={shape="round",radius=4,fill=red,border="#a8352d",text="#ffffff",borderWidth=1,size=12,disabled={fill="#e3b4ae"}},items=items}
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
