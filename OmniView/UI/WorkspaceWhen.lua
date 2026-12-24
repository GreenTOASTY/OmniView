-- OmniView - (c) 2026 GreenTOASTY - MIT License
-- QA-128 (owner 17.12.2026): "When to show" for one HUD display: places and situations, things that just
-- happened, and how long. Writes the component's own "visible" condition (Workspace/Conditions.lua), so it stays
-- after a reload and travels with a shared component.
local _,ns=...
local S=ns.UI.Standalone
local function tr(de,en) return ns.Locale.lang()=="en" and en or de end
local STATES={city={"Hauptstadt","Capital city"},world={"Unterwegs","Out in the world"},battleground={"Schlachtfeld","Battleground"},
    dungeon={"Dungeon","Dungeon"},raidinstance={"Schlachtzugsdungeon","Raid dungeon"},group={"In einer Gruppe","In a group"},
    combat={"Im Kampf","In combat"},nocombat={"Außerhalb des Kampfes","Out of combat"},auction={"Auktionshaus offen","Auction house open"}}
local STATE_TIPS={city={"Sturmwind, Eisenschmiede, Darnassus, Orgrimmar, Donnerfels oder Unterstadt.","Stormwind, Ironforge, Darnassus, Orgrimmar, Thunder Bluff or Undercity."},
    world={"Überall außer in Hauptstädten, Dungeons und Schlachtfeldern.","Everywhere except capital cities, dungeons and battlegrounds."},
    battleground={"Solange du auf einem Schlachtfeld bist.","While you are on a battleground."},
    dungeon={"Solange du in einem Dungeon für fünf Spieler bist.","While you are in a five-player dungeon."},
    raidinstance={"Solange du in einem Dungeon für Schlachtzüge bist.","While you are in a raid dungeon."},
    group={"Solange du in einer Gruppe oder einem Schlachtzug bist.","While you are in a party or raid."},
    combat={"Solange dein Charakter kämpft.","While your character is fighting."},
    nocombat={"Solange dein Charakter nicht kämpft.","While your character is not fighting."},
    auction={"Solange das Auktionshausfenster offen ist.","While the auction house window is open."}}
local EVENTS={target={"Spieler anvisiert","Player targeted"},["player-kill"]={"Spieler besiegt","Player defeated"},loot={"Wertvolle Beute","Valuable loot"},["boss-kill"]={"Boss besiegt","Boss defeated"},
    ["level-up"]={"Stufenaufstieg","Level up"},["quest-done"]={"Quest abgegeben","Quest turned in"},death={"Eigener Tod","Own death"}}
local EVENT_TIPS={target={"Solange du einen Spieler im Ziel hast. Verlierst du das Ziel, bleibt die Anzeige noch die eingestellten Sekunden stehen.","While a player is your target. When you lose the target, the display stays for the seconds set below."},["player-kill"]={"Du oder dein Begleiter tötet draußen einen Spieler, oder du gewinnst ein Duell. Auf Schlachtfeldern verrät das Spiel Add-ons nicht, wer wen getötet hat.",
        "You or your pet kills a player outdoors, or you win a duel. On battlegrounds the game does not tell add-ons who killed whom."},
    loot={"Du erhältst einen Gegenstand, der mindestens so viel wert ist wie rechts eingestellt.","You receive an item worth at least the amount set on the right."},
    ["boss-kill"]={"Ein Bosskampf endet mit einem Sieg.","A boss fight ends in victory."},["level-up"]={"Du erreichst eine neue Stufe.","You reach a new level."},
    ["quest-done"]={"Du gibst eine Quest ab.","You turn in a quest."},death={"Dein Charakter stirbt.","Your character dies."}}

function S.OpenWhen(entry)
    local Cn,Tr,C,Theme=ns.WorkspaceConditions,ns.WorkspaceTriggers,ns.WorkspaceChrome,ns.Theme
    local d=rawget(S,"whenDialog")
    if not d then
        d=S.Dialog(tr("HUD-Anzeige · Wann anzeigen","HUD display · When to show"),520,426)
        S.whenDialog=d
        local function label(x,y,text,role)
            local l=C.text(d,"small",role or "muted")
            l:SetPoint("TOPLEFT",x,-y); l:SetJustifyH("LEFT"); l:SetText(text)
            return l
        end
        local function number(x,y,width,letters,tip)
            local e=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
            Theme.ApplyBackdrop(e,"dark","border")
            e:SetPoint("TOPLEFT",x,-y); e:SetSize(width,22)
            e:SetFontObject("GameFontHighlightSmall"); e:SetTextInsets(6,6,0,0)
            e:SetAutoFocus(false); e:SetNumeric(true); e:SetMaxLetters(letters)
            e:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
            e:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
            e:SetScript("OnTextChanged",function(_,user) if user then d.changed() end end)
            Theme.SetTip(e,tip)
            return e
        end
        local function check(x,y,text,tip)
            local c=Theme.CreateCheckbox(d,text,function() d.changed() end)
            c:SetPoint("TOPLEFT",x,-y)
            Theme.SetTip(c,tip)
            return c
        end
        d.what=label(14,36,"","text"); d.what:SetPoint("RIGHT",-14,0)
        label(14,62,tr("Wo und in welcher Lage? Nichts angekreuzt heißt: immer.","Where and in which situation? Nothing ticked means: always."))
        d.states,d.events={},{}
        for i,id in ipairs(Cn.WHEN_STATES) do
            d.states[id]=check(14+(i-1)%3*166,84+math.floor((i-1)/3)*24,tr(unpack(STATES[id])),tr(unpack(STATE_TIPS[id])))
        end
        label(14,166,tr("Wenn gerade etwas passiert ist","When something just happened"))
        for i,id in ipairs(Tr.EVENTS) do
            d.events[id]=check(14+(i-1)%3*166,188+math.floor((i-1)/3)*24,tr(unpack(EVENTS[id])),tr(unpack(EVENT_TIPS[id])))
        end
        label(14,271,tr("Anzeigen für","Show for"))
        d.seconds=number(92,266,48,3,tr("Wie viele Sekunden die Anzeige nach dem Ereignis stehen bleibt, höchstens 600.","How many seconds the display stays after the event, 600 at most."))
        label(146,271,tr("Sekunden","seconds"))
        d.forever=check(214,270,tr("bleibt stehen","stays"),tr("Die Anzeige bleibt nach dem Ereignis bis zum Ausloggen oder Neuladen stehen.","After the event the display stays until you log out or reload."))
        label(320,271,tr("Beute ab","Loot from"))
        d.over=number(384,266,62,6,tr("Ab welchem Wert Beute zählt. 100 Silber sind 1 Gold. Ohne Preis-Add-on gilt der Händlerpreis.","From which value loot counts. 100 silver are 1 gold. Without a price add-on the merchant price counts."))
        label(452,271,tr("Silber","silver"))
        -- R4-295: loot from a rarity on
        label(14,299,tr("Seltenheit der Beute","Rarity of the loot"))
        function d.setQuality(q)
            d.rarityMin=q
            d.rarity:SetLabel(q and tr("mindestens ","at least ")..tr(unpack(Cn.RARITY[q+1])) or tr("jede","any"))
        end
        d.rarity=Theme.CreateButton(d,"",150,20,nil,function()
            local q=rawget(d,"rarityMin")
            d.setQuality(q==nil and 2 or q<5 and q+1 or nil); d.changed()
        end)
        d.rarity:SetPoint("TOPLEFT",150,-296)
        d.rarity:SetTip(tr("Ab welcher Seltenheit Beute zählt. Jeder Klick wählt die nächste. Der Wert daneben gilt zusätzlich.","From which rarity loot counts. Each click picks the next one. The value above counts as well."))
        d.all=check(14,320,tr("Nur wenn alles Angekreuzte zugleich zutrifft","Only when everything ticked holds at the same time"),
            tr("Aus: eines davon genügt. An: zum Beispiel nur in einer Gruppe und zugleich in einem Dungeon.","Off: one of them is enough. On: for example only in a group and in a dungeon at once."))
        d.result=label(14,343,"","accent"); d.result:SetPoint("RIGHT",-14,0); d.result:SetHeight(42); d.result:SetJustifyV("TOP")
        local function button(x,width,text,style,fn,tip)
            local b=Theme.CreateButton(d,text,width,24,style,fn)
            b:SetPoint("TOPLEFT",x,-388)
            b:SetTip(tip)
            return b
        end
        function d.read()
            local w={states={},events={},all=d.all:GetChecked()==true or nil}
            for id,c in pairs(d.states) do if c:GetChecked() then w.states[id]=true end end
            for id,c in pairs(d.events) do if c:GetChecked() then w.events[id]=true end end
            if not d.forever:GetChecked() then w.seconds=math.max(1,math.min(Tr.MAX_SECONDS,tonumber(d.seconds:GetText()) or 10)) end
            w.over=(tonumber(d.over:GetText()) or 0)*100
            w.quality=rawget(d,"rarityMin")
            return w
        end
        function d.changed()
            d.custom=false
            local w=d.read()
            local text=tr("Erscheint: ","Appears: ")..Cn.describe(Cn.build(w),ns.Locale.lang(),S.Money)
            -- QA-146: seconds without anything that happened do nothing; say so instead of a silent "always"
            if next(w.events)==nil then
                text=text..tr(" · Die Sekunden gelten erst mit einem Häkchen unter „Wenn gerade etwas passiert ist“."," · The seconds count only with a tick under \"When something just happened\".")
            end
            d.result:SetText(text)
            d.seconds:SetEnabled(next(w.events)~=nil and not d.forever:GetChecked())
        end
        function d.fill(w)
            for id,c in pairs(d.states) do c:SetChecked(w.states[id]==true) end
            for id,c in pairs(d.events) do c:SetChecked(w.events[id]==true) end
            d.all:SetChecked(w.all==true)
            d.forever:SetChecked(next(w.events)~=nil and w.seconds==nil)
            d.seconds:SetText(tostring(w.seconds or 10))
            d.over:SetText(tostring(math.floor((w.over or 5000)/100)))
            d.setQuality(w.quality)
            d.changed()
        end
        function d.apply()
            -- a condition written by hand stays untouched until something here is changed
            if not rawget(d,"custom") then
                local e=d.entry
                local def,errors=ns.WorkspaceSpec.setBehavior(e.item,{visible=Cn.build(d.read()),rules=e.def.rules,interaction=e.def.interaction},ns.Locale.lang())
                if not def then
                    d.result:SetText(errors and errors[1] and S.errorText(errors[1]) or tr("Das ließ sich nicht speichern.","This could not be saved."))
                    return false
                end
                e.def=def
                S.RefreshBehavior()
            end
            return true
        end
        button(14,100,tr("Immer zeigen","Show always"),"default",function() d.fill({states={},events={}}) end,
            tr("Nimmt alle Häkchen heraus.","Clears every tick."))
        button(120,130,tr("Kurz vorführen","Show briefly"),"default",function()
            if not d.apply() then return end
            S.Hide()
            S.PreviewHUD(d.entry,10)
        end,tr("Speichert, schließt OmniView und zeigt die Anzeige zehn Sekunden lang.","Saves, closes OmniView and shows the display for ten seconds."))
        button(296,100,tr("Abbrechen","Cancel"),"default",function() d:Hide() end,tr("Schließt ohne Änderung.","Closes without a change."))
        button(402,104,tr("Übernehmen","Apply"),"primary",function() if d.apply() then d:Hide() end end,
            tr("Speichert, wann diese Anzeige erscheint.","Saves when this display appears."))
    end
    d.entry=entry
    d.what:SetText(ns.WorkspaceSpec.titleOf(entry.def,entry.item,ns.Locale.lang()))
    local w=Cn.simple(entry.def.visible)
    d.fill(w or {states={},events={}})
    if not w then
        d.custom=true
        d.result:SetText(tr("Diese Anzeige hat eine eigene Bedingung aus „Regeln und Schalter“. Sie bleibt, solange du hier nichts änderst.",
            "This display has a custom condition from \"Rules and switches\". It stays as long as you change nothing here."))
    end
    S.ShowWindowChild(d)
    return d
end
