-- OmniView - (c) 2026 GreenTOASTY - MIT License
-- R4-252 (owner 22.12.2026): "Außerdem möchte ich dass es leichter ist farben einzelner bestandteile anzupassen, sei es
-- text, hintergrund, buttonfarbe, die linien einer tabelle oder sonst irgendwas." One window lists every colour of an
-- element: at the top its palette (one click replaces a colour everywhere), below every part by its name. What has a
-- colour is found by walking the definition, so new kinds of parts appear here without a line of their own.
local _,ns=...
local S=ns.UI.Standalone
local function tr(de,en) return ns.Locale.lang()=="en" and en or de end
local function T(key,...) return ns.Locale.get(key,...) end
local function P() return ns.WorkspaceParts end
local ROWS,ROW=15,22

for lang,list in pairs({
    de={HEAT_COLORS="Farben der Heatmap",TIP_HEAT_COLORS="Fertige Farbverläufe von wenig nach viel. Mit „Eigene Farben …“ stellst du jede Stufe selbst ein.",HEAT_OWN="Eigene Farben …",
    HEAT_FORM="Form der Heatmap",TIP_HEAT_FORM="Weich: ein fließender Farbverlauf, der beim Zoomen feiner wird. Kacheln: ein festes Raster.",HEAT_FORM_soft="Weicher Verlauf",HEAT_FORM_tiles="Kacheln",
    MAP_TONE="Kartenbild",TIP_MAP_TONE="Wie kräftig die Landkarte unter deinen Daten ist. Ruhiger heißt: Farben und Punkte fallen mehr auf.",MAP_TONE_original="Wie im Spiel",MAP_TONE_soft="Ruhig",MAP_TONE_dark="Dunkel",MAP_TONE_grey="Grau",MAP_TONE_night="Nacht",MAP_TONE_paper="Altes Papier",
    SORT_TIP="Klick: nach dieser Spalte sortieren. Zweiter Klick: andersherum. Dritter Klick: wie am Anfang.",
    MAP_OVERVIEW="Übersicht",MAP_NAVIGATION_FREE="Zurück zum Anfang: alles Gezeigte im Bild.\nMausrad: zoomen, ganz nah kommt die Minimap. Ziehen: die Karte frei bewegen.",MAP_CHOOSE_DATA="Wähle, aus welchen Gebieten Daten zu sehen sind. Die Karte selbst bleibt immer ganz Azeroth.",MAP_ZONES_N="%d Gebiete",MAP_ONLY_HERE="Nur hier: %s",MAP_ZONE_TIP="Ein Klick nimmt das Gebiet dazu oder wieder heraus.",MAP_OWN_MAPS="Dungeons und Karten für sich",MAP_OWN_TIP="Diese Orte haben keinen Platz auf der Karte von Azeroth und werden einzeln gezeigt.",
    MAP_WORLD="Ganz Azeroth",MAP_SEVERAL="Nur bestimmte Gebiete",MAP_ALL_ZONES="Alle Gebiete",MAP_GLOBE="Azeroth",MAP_GLOBE_BACK="Gebiet",MAP_GLOBE_TIP="Zeigt alle Gebiete zusammen auf der Karte von Azeroth. Mausrad: zoomen, ziehen: bewegen.",MAP_GLOBE_ZONE="Zurück zur Karte des einzelnen Gebiets.",
    FORM_MENU="Darstellung wechseln",TIP_FORM_MENU="Zeigt dieselben Daten als Balken, Kreis, Linie, Liste oder Tabelle. Schneller geht es mit den Pfeilen oben im Element.",COLORS_OPEN="Farben ändern …",TIP_COLORS_OPEN="Zeigt alle Farben dieses Elements in einer Liste: Text, Hintergrund, Knöpfe, Linien und jedes einzelne Teil. Ein Klick auf eine Farbe ändert sie sofort."},
    en={HEAT_COLORS="Colours of the heatmap",TIP_HEAT_COLORS="Ready colour courses from little to much. \"Own colours …\" sets every step yourself.",HEAT_OWN="Own colours …",
    HEAT_FORM="Form of the heatmap",TIP_HEAT_FORM="Soft: a flowing course of colours that gets finer when you zoom in. Tiles: a fixed grid.",HEAT_FORM_soft="Soft course",HEAT_FORM_tiles="Tiles",
    MAP_TONE="Look of the map",TIP_MAP_TONE="How strong the map is below your data. Calmer means that colours and points stand out more.",MAP_TONE_original="As in the game",MAP_TONE_soft="Calm",MAP_TONE_dark="Dark",MAP_TONE_grey="Grey",MAP_TONE_night="Night",MAP_TONE_paper="Old paper",
    SORT_TIP="Click: sort by this column. Second click: the other way round. Third click: as at the start.",
    MAP_OVERVIEW="Overview",MAP_NAVIGATION_FREE="Back to the start: everything shown is in the picture.\nScroll: zoom, close up the minimap appears. Drag: move the map freely.",MAP_CHOOSE_DATA="Choose from which zones data is shown. The map itself always is all of Azeroth.",MAP_ZONES_N="%d zones",MAP_ONLY_HERE="Only here: %s",MAP_ZONE_TIP="A click adds the zone or takes it out again.",MAP_OWN_MAPS="Dungeons and maps of their own",MAP_OWN_TIP="These places have no spot on the map of Azeroth and are shown one by one.",
    MAP_WORLD="All of Azeroth",MAP_SEVERAL="Only certain zones",MAP_ALL_ZONES="All zones",MAP_GLOBE="Azeroth",MAP_GLOBE_BACK="Zone",MAP_GLOBE_TIP="Shows all zones together on the map of Azeroth. Scroll: zoom, drag: move.",MAP_GLOBE_ZONE="Back to the map of the single zone.",
    FORM_MENU="Switch the form",TIP_FORM_MENU="Shows the same data as bars, pie, line, list or table. The arrows at the top of the element are quicker.",COLORS_OPEN="Change colours …",TIP_COLORS_OPEN="Lists every colour of this element: text, background, buttons, lines and every single part. A click on a colour changes it at once."},
}) do for key,text in pairs(list) do ns.Locale.TEXT[lang][key]=text end end

local function valid(v) return type(v)=="string" and v:match("^#%x%x%x%x%x%x$")~=nil end
local KEYS={color={"Schrift","Text"},text={"Schrift","Text"},fill={"Füllung","Fill"},stroke={"Rand","Outline"},border={"Rahmen","Frame"},background={"Hintergrund","Background"},
    bg={"Hintergrund","Background"},track={"Balken, leerer Teil","Bar, empty part"},barColor={"Balken","Bar"},line={"Linien","Lines"},accent={"Balken und Zahlen","Bars and numbers"},grid={"Linien","Lines"}}
local STATES={active={"gewählt","chosen"},hover={"Maus darüber","mouse over"},pressed={"gedrückt","pressed"},disabled={"gesperrt","locked"}}
-- the colours a kind of piece can have, even when none is set yet
local OPTIONAL={text={"color"},value={"color"},live={"color"},stack={"color"},chart={"color","line"},table={"color","line"},sheet={"color"},checklist={"color"},
    control={"style.fill","style.border","style.text","style.active.fill","style.active.border","style.hover.border"}}
local function word(piece,key)
    if key=="color" and piece and piece.type=="chart" then return tr("Balken oder Linie","Bars or line") end
    if key=="color" and piece and (piece.type=="icon") then return tr("Symbol","Symbol") end
    local k=KEYS[key]
    return k and tr(k[1],k[2]) or key
end
-- calls fn(holder,key,path) for every colour below t, always in the same order
local function walk(t,fn,path)
    local keys={}
    for k in pairs(t) do keys[#keys+1]=k end
    table.sort(keys,function(a,b)
        if type(a)==type(b) then return a<b end
        return type(a)=="number"
    end)
    for _,k in ipairs(keys) do
        local v=t[k]
        local at=path and path.."."..tostring(k) or tostring(k)
        if type(v)=="table" then walk(v,fn,at) elseif valid(v) then fn(t,k,at) end
    end
end
local function at(root,path,make)
    local t=root
    local keys={}
    for k in path:gmatch("[^%.]+") do keys[#keys+1]=tonumber(k) or k end
    for i=1,#keys-1 do
        if type(t[keys[i]])~="table" then
            if not make then return nil end
            t[keys[i]]={}
        end
        t=t[keys[i]]
    end
    return t,keys[#keys]
end
-- "columns.2.barColor" -> "Spalte 2 · Balken"
local function describe(piece,path)
    local out={}
    local keys={}
    for k in path:gmatch("[^%.]+") do keys[#keys+1]=k end
    for i,k in ipairs(keys) do
        local n=tonumber(k)
        if i==#keys then out[#out+1]=word(piece,k)
        elseif STATES[k] then out[#out+1]=tr(STATES[k][1],STATES[k][2])
        elseif n and keys[i-1]=="columns" then
            local c=piece and piece.columns and piece.columns[n]
            out[#out+1]=c and (c.title or "")~="" and tr("Spalte „","Column \"")..c.title..tr("“","\"") or tr("Spalte ","Column ")..n
        elseif n and keys[i-1]=="parts" then
            local c=piece and piece.parts and piece.parts[n]
            out[#out+1]=c and c.title or tr("Teil ","Part ")..n
        elseif n and keys[i-1]=="colors" then out[#out+1]=tr("Warnfarbe ","Warning colour ")..n end
    end
    return table.concat(out," · ")
end
local function pieceName(p,i)
    local text=p.type=="text" and p.text or p.type=="control" and p.label or p.type=="shape" and T("SHAPE_KIND_"..p.shape) or p.title
    if type(text)=="string" and text~="" then return text end
    return (T("PIECE_"..p.type,i))
end

-- Slots: {title} = heading, else {name,color?,set=function(hex or nil)->ok,uses?}
function S.ColorSlots(card)
    local item,def=rawget(card,"item"),rawget(card,"def")
    local out={}
    if type(item)~="table" or type(def)~="table" then return out end
    local Spec=ns.WorkspaceSpec
    local function done(clean,errors)
        if not clean then S.SetFooter(errors and S.errorText(errors[1]) or T("CONTENT_INVALID")); return false end
        card.def=clean
        return true
    end
    local function head(text) out[#out+1]={title=text} end
    local function add(name,color,set,uses) out[#out+1]={name=name,color=color,set=set,uses=uses} end
    if def.view=="canvas" and type(def.canvas)=="table" then
        local own=type(item.parts)=="table" and type(item.parts.pieces)=="table" and item.parts.pieces or {}
        -- the palette: every colour once, the most used first
        local order,seen={},{}
        local function count(hex)
            hex=hex:lower()
            if not seen[hex] then seen[hex]={hex=hex,n=0,at=#order+1}; order[#order+1]=seen[hex] end
            seen[hex].n=seen[hex].n+1
        end
        walk(def.canvas,function(t,k) count(t[k]) end)
        walk(own,function(t,k) count(t[k]) end)
        table.sort(order,function(a,b) if a.n~=b.n then return a.n>b.n end return a.at<b.at end)
        head(tr("Palette: tauscht eine Farbe überall im Element","Palette: replaces a colour everywhere in the element"))
        for _,c in ipairs(order) do
            local hex=c.hex
            add(hex,hex,function(new)
                if not new then return false end
                local ok=done(Spec.editCanvas(item,function(canvas) walk(canvas,function(t,k) if t[k]:lower()==hex then t[k]=new end end) end))
                if ok then walk(own,function(t,k) if t[k]:lower()==hex then t[k]=new end end); hex=new end
                return ok
            end,c.n)
        end
        head(tr("Hintergrund und alle Knöpfe","Background and all buttons"))
        for _,path in ipairs({"background.color","background.border","buttons.fill","buttons.border","buttons.text","buttons.active.fill","buttons.active.border","buttons.active.text","buttons.hover.border","buttons.hover.fill"}) do
            if path:find("^buttons") or def.canvas.background and def.canvas.background.shape~="none" then
                local t,k=at(def.canvas,path)
                local tail=path:gsub("^%a+%.","")
                add((path:find("^buttons") and tr("Knöpfe","Buttons") or tr("Fläche","Area")).." · "..describe(nil,path=="background.color" and "background" or tail),t and t[k],function(new)
                    return done(Spec.editCanvas(item,function(canvas) local a,b=at(canvas,path,true); a[b]=new end))
                end)
            end
        end
        for i,p in ipairs(def.canvas.items) do
            local paths,have={},{}
            for _,path in ipairs(OPTIONAL[p.type] or {}) do paths[#paths+1]=path; have[path]=true end
            walk(p,function(_,_,path) if not have[path] then paths[#paths+1]=path; have[path]=true end end)
            if #paths>0 then
                local _,name=nil,pieceName(p,i)
                head(name)
                for _,path in ipairs(paths) do
                    local t,k=at(p,path)
                    local r=path=="color" and own[i]
                    add(describe(p,path),r and r.color or t and t[k],function(new)
                        if r then r.color=nil end
                        return done(Spec.editPiece(item,i,function(piece) local a,b=at(piece,path,true); a[b]=new end))
                    end)
                end
            end
        end
        return out
    end
    -- every other kind of element: its paint, then its texts
    local function assign(key,v)
        item.paint=item.paint or {}
        item.paint[key]=v
        if not next(item.paint) then item.paint=nil end
        return true
    end
    local function get(key) return item.paint and item.paint[key] or def.style and def.style[key] end
    head(tr("Das ganze Element","The whole element"))
    for _,key in ipairs({"background","border","text","accent"}) do
        add(word(nil,key),get(key),function(new) return assign(key,new) end)
    end
    if S.GRID_KINDS[card.kind] then add(word(nil,"grid"),get("grid"),function(new) return assign("grid",new) end) end
    if S.HEAT_COLORS and S.UsesHeat and S.UsesHeat(def) then
        head(tr("Farbverlauf der Heatmap, von wenig nach viel","Colours of the heatmap, from little to much"))
        local list=get("heat") or S.HEAT_COLORS
        for i=1,#list do
            add(i==1 and tr("wenig","little") or i==#list and tr("viel","much") or tr("Stufe ","Step ")..i,list[i],function(new)
                local copy=ns.WorkspaceSpec.copy(get("heat") or S.HEAT_COLORS)
                if not new then return assign("heat",nil) end
                copy[i]=new
                return assign("heat",copy)
            end)
        end
    end
    if card.kind=="bars" or card.kind=="pie" then
        head(tr("Einzelne Balken oder Stücke","Single bars or slices"))
        local list=get("colors")
        for i=1,card.kind=="pie" and 7 or 12 do
            add(T("PAINT_SLOT",i),list and list[(i-1)%#list+1],function(new)
                local copy=ns.WorkspaceSpec.copy(get("colors") or S.PIE_HEX)
                if not new then return assign("colors",nil) end
                local n=#copy
                for j=n+1,i do copy[j]=copy[(j-1)%n+1] end
                copy[i]=new
                return assign("colors",copy)
            end)
        end
    end
    local ids=S.TextParts and S.TextParts(card) or {}
    if #ids>0 then
        head(tr("Texte","Texts"))
        local box=rawget(card,"anchor")
        local w,h=box and box.w or card:GetWidth(),box and box.h or card:GetHeight()
        for _,id in ipairs(ids) do
            local r=P().get(card.resolvedParts,id)
            local name=type(id)=="number" and T("LAYER_ITEM_LABEL",id) or P().valueIndex(id) and T("PART_EXTRA",P().valueIndex(id)) or T("PART_"..id)
            add(name,r and r.color,function(new) P().setColor(item,card.kind,w,h,id,"color",new,rawget(card,"def")); return true end)
        end
    end
    return out
end
-- kinds whose lines have a colour of their own
S.GRID_KINDS={bars=true,line=true,table=true,rows=true}

function S.OpenColors(card)
    local C,Theme=ns.WorkspaceChrome,ns.Theme
    local item=rawget(card,"item")
    if type(item)~="table" or not rawget(card,"def") then return end
    local d=rawget(S,"colorDialog")
    if not d then
        d=S.Dialog(tr("Farben","Colours"),360,60+ROWS*ROW+34)
        S.colorDialog=d
        d.offset=0
        d.rows={}
        for n=1,ROWS do
            local b=CreateFrame("Button",nil,d)
            b:SetSize(330,ROW-2); b:SetPoint("TOPLEFT",12,-36-(n-1)*ROW)
            b.back=b:CreateTexture(nil,"BACKGROUND"); b.back:SetAllPoints(b)
            b.edge=b:CreateTexture(nil,"BORDER"); b.edge:SetSize(42,ROW-6); b.edge:SetPoint("LEFT",4,0); b.edge:SetColorTexture(Theme.Color("edge"))
            b.swatch=b:CreateTexture(nil,"ARTWORK"); b.swatch:SetSize(40,ROW-8); b.swatch:SetPoint("CENTER",b.edge,"CENTER",0,0)
            b.name=C.text(b,"small","text"); b.name:SetPoint("LEFT",54,0); b.name:SetPoint("RIGHT",-70,0); b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
            b.note=C.text(b,"small","muted"); b.note:SetPoint("RIGHT",-8,0); b.note:SetJustifyH("RIGHT")
            b:RegisterForClicks("LeftButtonUp","RightButtonUp")
            b:SetScript("OnEnter",function(self) if self.slot and not self.slot.title then self.back:SetColorTexture(Theme.Color("highlight")) end end)
            b:SetScript("OnLeave",function(self) self.back:SetColorTexture(0,0,0,0) end)
            b:SetScript("OnClick",function(self,button)
                local index=self.index
                local slot=index and d.slots[index]
                if not slot or slot.title then return end
                if button=="RightButton" then
                    if not slot.uses then d.apply(index,nil) end
                    return
                end
                -- the element follows while the colour is being chosen
                local before,last=slot.color,0
                ns.WorkspaceTheme.pick(slot.color or "#ffffff",function(hex)
                    local now=GetTime and GetTime() or 0
                    if now-last<0.15 then return end
                    last=now
                    d.apply(index,hex)
                end,function(hex)
                    if hex then d.apply(index,hex) elseif slot.color~=before then d.apply(index,before) end
                end)
            end)
            d.rows[n]=b
        end
        d.hint=C.text(d,"small","muted")
        d.hint:SetPoint("BOTTOMLEFT",14,12); d.hint:SetPoint("BOTTOMRIGHT",-14,12); d.hint:SetJustifyH("LEFT")
        d.hint:SetText(tr("Klick: Farbe wählen · Rechtsklick: wieder automatisch","Click: choose a colour · right click: automatic again"))
        d:EnableMouseWheel(true)
        d:SetScript("OnMouseWheel",function(_,delta)
            d.offset=math.max(0,math.min(math.max(0,#d.slots-ROWS),d.offset-delta*3))
            d.draw()
        end)
        function d.draw()
            for n,b in ipairs(d.rows) do
                local index=d.offset+n
                local slot=d.slots[index]
                b.slot,b.index=slot,slot and index or nil
                if slot then
                    b.edge:SetShown(not slot.title); b.swatch:SetShown(not slot.title and slot.color~=nil)
                    b.name:ClearAllPoints(); b.name:SetPoint("LEFT",slot.title and 4 or 54,0); b.name:SetPoint("RIGHT",slot.title and -4 or -70,0)
                    b.name:SetText(slot.title or slot.name)
                    b.name:SetTextColor(Theme.Color(slot.title and "accent" or "text"))
                    b.note:SetText(slot.title and "" or slot.uses and slot.uses.."×" or not slot.color and tr("automatisch","automatic") or "")
                    if slot.color then b.swatch:SetColorTexture(ns.WorkspaceTheme.rgb(slot.color)) end
                    b:Show()
                else b:Hide() end
            end
        end
        -- the slot keeps its place while the element is redrawn, so the choice can go on
        function d.apply(index,hex)
            local slot=d.slots[index]
            if not slot or not d.card or rawget(d.card,"item")~=d.item then d:Hide(); return end
            if slot.set(hex)==false then return end
            slot.color=hex
            local redraw=rawget(d.card,"onPartChanged") or S.refreshWorkspace
            redraw(); S.RefreshHUD()
            -- the page may have built the card anew
            if rawget(d.card,"item")~=d.item then d.card=S.CardOf(d.item) or d.card end
            if not hex or not slot.uses then
                local fresh=S.ColorSlots(d.card)
                if #fresh==#d.slots then d.slots=fresh end
            end
            d.draw()
        end
    end
    d.card,d.item=card,item
    d.slots=S.ColorSlots(card)
    d.offset=0
    d.titleText:SetText(tr("Farben: ","Colours: ")..tostring(item.title or card.def.title or ""))
    d.draw()
    d:Show(); d:Raise()
    return d
end
function S.CardOf(item)
    local view=S.views and S.views.workspace
    for _,card in ipairs(view and view.cards or {}) do if rawget(card,"item")==item then return card end end
    for _,card in pairs(S.hudRoot and S.hudRoot.cards or {}) do if rawget(card,"item")==item then return card end end
end
