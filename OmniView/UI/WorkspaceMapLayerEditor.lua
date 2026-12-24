local _,ns=...
-- E21: put map layers together without an AI. Every row is one layer: what it shows, its own period, colour
-- and opacity. The result is a component of its own; the block on the board shows it at once.
local S,L,Spec,Layers=ns.UI.Standalone,ns.Locale,ns.WorkspaceSpec,ns.WorkspaceMapLayers
local locale={
    de={MAPL_TITLE="Kartenebenen",MAPL_HINT="Jede Zeile ist eine Ebene. Klicke auf ein Feld, um es zu ändern. Weiter unten liegende Ebenen sind vorne.",
        MAPL_ICON="Symbol",MAPL_ICON_DEFAULT="Standard",MAPL_ICON_OWN="Bild der Sache selbst",MAPL_BADGE="Auf farbiger Scheibe",MAPL_EACH="Jeden Ort einzeln zeigen",MAPL_ADD="+ Ebene",MAPL_SAVE="Übernehmen",MAPL_PAGE="wie Seite",MAPL_CUSTOM="Eigene Auswahl",MAPL_FULL="Mehr als %d Ebenen gehen nicht.",
        MAPL_RANGE_session="Sitzung",MAPL_RANGE_today="Heute",MAPL_RANGE_yesterday="Gestern",MAPL_RANGE_week="7 Tage",MAPL_RANGE_days30="30 Tage",MAPL_RANGE_all="Alles",
        TIP_MAP_LAYERS="Mehrere eigene Wege, Markierungen und Raster übereinander, jede Ebene mit eigenem Zeitraum und eigener Farbe."},
    en={MAPL_TITLE="Map layers",MAPL_HINT="Each row is a layer. Click a field to change it. Lower layers lie in front.",
        MAPL_ICON="Symbol",MAPL_ICON_DEFAULT="Default",MAPL_ICON_OWN="Picture of the thing itself",MAPL_BADGE="On a coloured disc",MAPL_EACH="Show every place on its own",MAPL_ADD="+ Layer",MAPL_SAVE="Apply",MAPL_PAGE="as page",MAPL_CUSTOM="Own selection",MAPL_FULL="No more than %d layers are possible.",
        MAPL_RANGE_session="Session",MAPL_RANGE_today="Today",MAPL_RANGE_yesterday="Yesterday",MAPL_RANGE_week="7 days",MAPL_RANGE_days30="30 days",MAPL_RANGE_all="All",
        TIP_MAP_LAYERS="Several trails, markers and grids on top of each other, each layer with its own period and colour."},
}
for lang,values in pairs(locale) do for k,v in pairs(values) do L.TEXT[lang][k]=v end end
local function T(key,...) return L.get(key,...) end

-- What a layer can show. Anything else (from an AI) stays as it is until the player picks one of these.
Layers.CHOICES={
    {de="Eigener Weg",en="Own trail",make={kind="path"}},
    {de="Weg nach Tempo",en="Trail by speed",make={kind="path",value="speed"}},
    {de="Weg, Kampf rot",en="Trail, combat in red",make={kind="path",value="combat"}},
    {de="Weg nach Gold/h",en="Trail by gold/h",make={kind="path",value={source="money",field="income",mode="rate",within=300}}},
    {de="Weg nach Erfahrung/h",en="Trail by experience/h",make={kind="path",value={source="xp",field="amount",mode="rate",within=300}}},
    {de="Kills",en="Kills",make={kind="points",query={source="kills"}}},
    {de="Kills einzeln",en="Kills, single",make={kind="points",display="each",size=6,query={source="kills"}}},
    {de="Kills als Heatmap",en="Kills as a heat map",make={kind="cells",query={source="kills"}}},
    {de="Beute",en="Loot",make={kind="points",query={source="loot"},show="name",icon="own"}},
    {de="Beutewert als Heatmap",en="Loot value as a heat map",make={kind="cells",query={source="loot",measure={agg="sum",field="value"}}}},
    {de="Goldeinnahmen",en="Gold income",make={kind="points",query={source="money",where={{"income","gt",0}}},icon="goldcoin"}},
    {de="Goldeinnahmen als Heatmap",en="Gold income as a heat map",make={kind="cells",query={source="money",measure={agg="sum",field="income"}}}},
    {de="Kräuter und Erz",en="Herbs and ore",make={kind="points",query={source="gather"},show="node",icon="own"}},
    {de="Angelplätze",en="Fishing spots",make={kind="points",query={source="fishing"},icon="fish"}},
    {de="Begegnungsorte",en="Places of encounters",make={kind="points",query={source="players"}}},
    {de="Begegnungen als Heatmap",en="Encounters as a heat map",make={kind="cells",query={source="players"}}},
    {de="Tode",en="Deaths",make={kind="points",query={source="life",where={{"state","eq","dead"}}},icon="xmark"}},
    {de="Aufenthaltsdauer",en="Time spent",make={kind="cells",value="time"}},
}
local RANGES={false,"session","today","yesterday","week","days30","all"}
local ALPHAS={1,0.75,0.5,0.25}

local LOOK={label=true,color=true,alpha=true,hidden=true,range=true,icon=true,badge=true,size=true,colors=true,visible=true}
local function content(layer)
    local out={}
    for k,v in pairs(layer) do if not LOOK[k] then out[k]=v end end
    return ns.WorkspaceQuery.serialize(out)
end
function Layers.choice(layer)
    local key=content(layer)
    for i,c in ipairs(Layers.CHOICES) do if content(c.make)==key then return i end end
end
local function rangeKey(layer)
    local r=layer.range or layer.query and layer.query.range
    if not r then return false end
    local key=ns.WorkspaceQuery.serialize(r)
    for _,k in ipairs(RANGES) do if k and ns.WorkspaceQuery.serialize(Spec.ITEM_RANGES[k])==key then return k end end
end
local function after(list,v)
    for i,x in ipairs(list) do if x==v then return list[i%#list+1] end end
    return list[1]
end

local dialog
local function create()
    local Theme=ns.Theme
    local d=S.Dialog(T("MAPL_TITLE"),644,272)
    local hint=Theme.CreateText(d,"GameFontHighlightSmall","muted")
    hint:SetPoint("TOPLEFT",14,-38); hint:SetPoint("RIGHT",-14,0)
    hint:SetJustifyH("LEFT"); hint:SetText(T("MAPL_HINT"))
    d.rows={}
    local function redraw() d:draw() end
    for i=1,Layers.MAX do
        local row={}
        local y=-64-(i-1)*26
        local function button(x,w,fn)
            local b=Theme.CreateButton(d,"",w,22,"default",function(self) fn(d.layers[i],self); redraw() end)
            b:SetPoint("TOPLEFT",x,y)
            row[#row+1]=b
            return b
        end
        row.what=button(14,200,function(layer,self)
            local entries={}
            for _,c in ipairs(Layers.CHOICES) do
                entries[#entries+1]={L.lang()=="en" and c.en or c.de,function()
                    local made=Spec.copy(c.make)
                    made.color,made.alpha,made.range,made.visible=layer.color,layer.alpha,layer.range,layer.visible
                    if made.kind=="points" and layer.icon~=nil then made.icon=layer.icon end
                    d.layers[i]=made
                    redraw()
                end}
            end
            entries[#entries+1]={T("CTRL_VISIBLE"),line=true,sub=S.VisibleEntries(d.card.owner or d.card,layer,function(change) change(layer); redraw() end)}
            S.BoardPopup(self,entries)
        end)
        row.range=button(220,110,function(layer)
            local key=after(RANGES,rangeKey(layer))
            layer.range=key and Spec.copy(Spec.ITEM_RANGES[key]) or nil
            if layer.query then layer.query.range=nil end
        end)
        row.color=button(336,60,function(layer,self)
            if layer.kind=="cells" then
                -- a field of amounts has a whole course of colours
                local entries={}
                for _,p in ipairs(ns.WorkspaceHeat.PALETTES) do
                    local mark=""
                    for _,hex in ipairs(p.colors) do mark=mark.."|cff"..hex:sub(2).."■|r" end
                    entries[#entries+1]={mark.."  "..p[L.lang()=="de" and "de" or "en"],function() layer.colors,layer.color=Spec.copy(p.colors),nil; redraw() end}
                end
                S.BoardPopup(self,entries)
                return
            end
            layer.color=after(Layers.COLORS,layer.color or Layers.COLORS[(i-1)%#Layers.COLORS+1])
        end)
        row.swatch=row.color:CreateTexture(nil,"OVERLAY")
        row.swatch:SetPoint("CENTER"); row.swatch:SetSize(44,10)
        row.alpha=button(402,60,function(layer) layer.alpha=after(ALPHAS,layer.alpha or 1) end)
        row.icon=button(468,78,function(layer,self)
            local entries={{T("MAPL_ICON_DEFAULT"),function() layer.icon,layer.badge=nil,nil; redraw() end},
                {(layer.icon=="own" and "» " or "")..T("MAPL_ICON_OWN"),function() layer.icon=layer.icon~="own" and "own" or nil; redraw() end,symbol="bag"}}
            for _,e in ipairs(S.IconEntries(layer.icon,function(name) layer.icon=name; redraw() end)) do entries[#entries+1]=e end
            for _,k in ipairs({{"ICON_ITEM","item"},{"ICON_SPELL","spell"}}) do
                entries[#entries+1]={T(k[1]),function() S.AskText(T("ICON_ASK"),type(layer.icon)=="table" and tostring(layer.icon[k[2]] or "") or "",function(v)
                    local n=tonumber(v); if n and n>=1 and n%1==0 then layer.icon={[k[2]]=n}; redraw() end
                end,10) end}
            end
            local sizes={}
            for _,v in ipairs({12,16,20,24,30,36}) do sizes[#sizes+1]={(layer.size==v and "» " or "")..v,function() layer.size=v; redraw() end} end
            entries[#entries+1]={T("NOTE_SIZE"),sub=sizes,line=true}
            entries[#entries+1]={(layer.badge and "» " or "")..T("MAPL_BADGE"),function() layer.badge=not layer.badge or nil; redraw() end}
            entries[#entries+1]={(layer.display=="each" and "» " or "")..T("MAPL_EACH"),function() layer.display=layer.display~="each" and "each" or nil; redraw() end}
            S.BoardPopup(self,entries)
        end)
        Theme.SetTip(row.icon,T("MAPL_ICON"))
        row.up=button(552,36,function(layer)
            if i>1 then d.layers[i],d.layers[i-1]=d.layers[i-1],layer end
        end)
        row.up:SetLabel("^")
        row.remove=button(594,36,function() if #d.layers>1 then table.remove(d.layers,i) end end)
        row.remove:SetLabel("x")
        d.rows[i]=row
    end
    d.status=Theme.CreateText(d,"GameFontHighlightSmall","accent")
    d.status:SetPoint("BOTTOMLEFT",124,17)
    d.add=Theme.CreateButton(d,T("MAPL_ADD"),100,24,"default",function()
        if #d.layers>=Layers.MAX then d.status:SetText(T("MAPL_FULL",Layers.MAX)); return end
        d.layers[#d.layers+1]={kind="path",color=Layers.COLORS[#d.layers%#Layers.COLORS+1]}
        redraw()
    end)
    d.add:SetPoint("BOTTOMLEFT",14,12)
    d.save=Theme.CreateButton(d,T("MAPL_SAVE"),130,24,"primary",function()
        local item=d.card.item
        local def,errors=S.EditMap(d.card,function(draft)
            local n=d.view
            local v=n and draft.mapViews and ns.WorkspaceMapViews.entry(draft.mapViews[n],L.lang())
            if v then draft.mapViews[n]={title=v.title,group=v.group,icon=v.icon,layers=d.layers}
            else draft.mapLayers,draft.query=d.layers,nil end
        end)
        if not def then d.status:SetText(type(errors)=="table" and S.errorText(errors[1]) or T("CREATE_BAD")); return end
        item.mapOff=nil
        d:Hide()
        S.refreshWorkspace()
    end)
    d.save:SetPoint("BOTTOMRIGHT",-14,12)
    function d:draw()
        for i,row in ipairs(self.rows) do
            local layer=self.layers[i]
            for _,b in ipairs(row) do b:SetShown(layer~=nil) end
            if layer then
                local c=Layers.CHOICES[Layers.choice(layer)]
                row.what:SetLabel(layer.label or c and (L.lang()=="en" and c.en or c.de) or Layers.label(layer,L.lang()))
                local key=rangeKey(layer)
                row.range:SetLabel(key==false and T("MAPL_PAGE") or key and T("MAPL_RANGE_"..key) or T("MAPL_CUSTOM"))
                local rgb=Layers.color(layer,i)
                row.swatch:SetColorTexture(rgb[1],rgb[2],rgb[3],1)
                if layer.kind=="cells" then row.swatch:SetColorTexture(ns.WorkspaceHeat.color(Layers.course(self.layers,i),0.7)) end
                row.alpha:SetLabel(string.format("%d %%",math.floor((layer.alpha or 1)*100+0.5)))
                row.icon:SetEnabled(layer.kind=="points")
                row.icon:SetLabel(layer.kind=="points" and (type(layer.icon)=="table" and T(layer.icon.item and "ICON_ITEM" or "ICON_SPELL") or layer.icon=="own" and T("MAPL_ICON_OWN") or layer.icon and T("ICON_"..layer.icon) or T("MAPL_ICON")) or "–")
                row.up:SetEnabled(i>1)
                row.remove:SetEnabled(#self.layers>1)
            end
        end
    end
    return d
end

-- view: number of the view of a switch menu whose layers are meant
function S.OpenMapLayers(card,view)
    local def=card.def
    if not dialog then dialog=create(); S.mapLayerDialog=dialog end
    dialog.card=card
    dialog.status:SetText("")
    dialog.view=view
    local own=view and ns.WorkspaceMapViews.entry(def.mapViews[view],L.lang())
    dialog.layers=own and Spec.copy(own.layers) or def.mapLayers and Spec.copy(def.mapLayers) or {{kind="points",query=Spec.copy(def.query),color=Layers.COLORS[4]}}
    dialog:draw()
    dialog:Show()
    return dialog
end
