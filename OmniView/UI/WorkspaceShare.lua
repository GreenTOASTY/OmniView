local _,ns=...
-- R4-222 (owner 20.12.2026), replaces BL-09b and R3-04: sharing works like a link in chat. One window puts
-- "[OmniView: Title]" into the player's own chat line (any channel, a whisper or the line that is open); the player
-- sends it. Others who have OmniView see a link in their own chat window. A click asks the author's add-on over the
-- add-on channel, the definition arrives in parts and is kept only when the reader picks a workspace.
-- Nothing is sent without a click, nothing received is executed, nothing is recorded.
local S=ns.UI.Standalone
local L=ns.Locale
local H=ns.WorkspaceShare
local function T(key,...) return L.get(key,...) end

local TEXT={
    de={MENU_SHARE="Teilen …",WS_SEND="Teilen …",SHARE_TITLE="Teilen",
        SHARE_WHAT="Geteilt wird: %s (%s)",SHARE_HOW="Wohin? Der Link kommt in deine Chatzeile. Schreib dazu, was du magst, und drück Enter.",
        SHARE_PART_all="Alles",SHARE_PART_look="Nur Aussehen",SHARE_PART_parts="Ohne Anordnung",SHARE_PART_colors="Nur Farben",SHARE_PART_layout="Nur Anordnung",
        SHARE_HERE="In die offene Chatzeile",SHARE_SAY="Sagen",SHARE_PARTY="Gruppe",SHARE_RAID="Schlachtzug",SHARE_GUILD="Gilde",SHARE_AIM="Mein Ziel anflüstern",
        SHARE_WHISPER="Anflüstern",SHARE_TARGET="Oder an einen Spieler: Vorname Nachname",SHARE_COPY="Als Text kopieren",
        SHARE_NOTE="Wer OmniView hat, klickt im Chat auf den Link und wählt seinen Workspace. Der Link gilt, bis du dich ausloggst oder neu lädst. Übertragen wird nur der Aufbau, nie deine aufgezeichneten Daten.",
        SHARE_CHAT_DONE="Der Link steht in deiner Chatzeile: %s",SHARE_CHAT_NOBOX="Die Chatzeile ließ sich nicht öffnen. Öffne sie mit Enter und klicke noch einmal.",
        CHAT_HINT="(OmniView: Importieren › Aus dem Chat holen)",CHAT_OFFERS="Aus dem Chat holen",CHAT_OFFERS_NONE="Noch kein OmniView-Link im Chat gesehen.",CHAT_OFFER_ENTRY="%s – von %s",
        GET_TITLE="Aus dem Chat übernehmen",GET_WAIT="Hole „%s“ von %s …",GET_QUEUE="%s verschickt gerade noch andere Links. Vor dir sind %d dran.",GET_PART="Hole „%s“ von %s: %d von %d Teilen",
        GET_NO_ANSWER="Keine Antwort von %s. Der andere muss online sein und OmniView 0.2.77 oder neuer haben.",GET_GONE="%s hat „%s“ nicht mehr bereit, zum Beispiel nach einem Neuladen. Bitte um einen neuen Link.",
        GET_BROKEN="Was von %s ankam, ist unvollständig oder ungültig. Klicke noch einmal auf den Link.",
        GET_FROM="„%s“ von %s",GET_WHERE="In welchen Workspace?",GET_NEW="In einen neuen Workspace",GET_MORE="Weitere …",GET_WHOLE="Als neuen Workspace",GET_DONE="Übernommen: %s",
        SHARE_SENT="„%s“ ist an %s verschickt.",SHARE_NO_API="Dieser Client bietet keinen Add-on-Kanal.",SHARE_NO_TARGET="Bitte einen Spielernamen eingeben.",SHARE_NO_AIM="Dein Ziel ist kein anderer Spieler.",
        SHARE_NO_GROUP="Du bist in keiner Gruppe.",SHARE_NO_RAID="Du bist in keinem Schlachtzug.",SHARE_NO_GUILD="Du bist in keiner Gilde.",
        SHARE_TOO_LARGE="Das ist zu groß für den Chat. Nimm „Als Text kopieren“ oder teile die Elemente einzeln.",SHARE_FAILED="Senden fehlgeschlagen (Fehler %s).",
        SHARE_LOCKED="Das Spiel sperrt Add-on-Nachrichten gerade, zum Beispiel im Bosskampf. Versuch es danach noch einmal.",SHARE_OFFLINE="%s ist nicht online.",SHARE_EMPTY="Nichts zum Teilen.",
        SHARE_KIND_component="Baustein",SHARE_KIND_package="Paket",SHARE_KIND_workspace="Workspace mit Anordnung",SHARE_KIND_look="nur Aussehen",LOOK_MENU="Aussehen",LOOK_COPY="Aussehen kopieren",LOOK_PASTE="Aussehen einfügen",LOOK_ALL="Auf alle Elemente der Seite",LOOK_RESET="Aussehen zurücksetzen",LOOK_COPIED="Aussehen gemerkt. Rechtsklick auf ein anderes Element › Aussehen › Aussehen einfügen.",LOOK_FOUND_colors="Aussehen „%s“: Farben und Formen von %d Elementen, keine Komponenten und keine Daten.",LOOK_FOUND_layout="Anordnung „%s“: %d Seiten, keine Komponenten und keine Daten.",LOOK_APPLY="Übernehmen",LOOK_WILL="Beim Übernehmen entsteht eine Kopie des aktuellen Workspaces. Das Original bleibt, wie es ist.",LOOK_ONE="Beim Übernehmen wird das Aussehen gemerkt. Danach fügst du es per Rechtsklick auf ein Element ein.",LOOK_DONE="Neuer Workspace „%s“ angelegt.",LOOK_TITLE="Nur Aussehen",E_LOOK="Das Aussehen ist unvollständig oder ungültig"},
    en={MENU_SHARE="Share …",WS_SEND="Share …",SHARE_TITLE="Share",
        SHARE_WHAT="Sharing: %s (%s)",SHARE_HOW="Where to? The link goes into your chat line. Add whatever you like and press Enter.",
        SHARE_PART_all="Everything",SHARE_PART_look="Look only",SHARE_PART_parts="Without arrangement",SHARE_PART_colors="Colours only",SHARE_PART_layout="Arrangement only",
        SHARE_HERE="Into the open chat line",SHARE_SAY="Say",SHARE_PARTY="Party",SHARE_RAID="Raid",SHARE_GUILD="Guild",SHARE_AIM="Whisper my target",
        SHARE_WHISPER="Whisper",SHARE_TARGET="Or to a player: first name last name",SHARE_COPY="Copy as text",
        SHARE_NOTE="Anyone with OmniView clicks the link in chat and picks a workspace. The link works until you log out or reload. Only the setup is sent, never your recorded data.",
        SHARE_CHAT_DONE="The link is in your chat line: %s",SHARE_CHAT_NOBOX="The chat line could not be opened. Open it with Enter and click again.",
        CHAT_HINT="(OmniView: Import › Fetch from chat)",CHAT_OFFERS="Fetch from chat",CHAT_OFFERS_NONE="No OmniView link seen in chat yet.",CHAT_OFFER_ENTRY="%s – from %s",
        GET_TITLE="Take over from chat",GET_WAIT="Fetching “%s” from %s …",GET_QUEUE="%s is still sending other links. %d are before you.",GET_PART="Fetching “%s” from %s: %d of %d parts",
        GET_NO_ANSWER="No answer from %s. They must be online and have OmniView 0.2.77 or newer.",GET_GONE="%s no longer has “%s” ready, for example after a reload. Ask for a new link.",
        GET_BROKEN="What arrived from %s is incomplete or invalid. Click the link again.",
        GET_FROM="“%s” from %s",GET_WHERE="Into which workspace?",GET_NEW="Into a new workspace",GET_MORE="More …",GET_WHOLE="As a new workspace",GET_DONE="Taken over: %s",
        SHARE_SENT="“%s” was sent to %s.",SHARE_NO_API="This client offers no add-on channel.",SHARE_NO_TARGET="Please enter a player name.",SHARE_NO_AIM="Your target is not another player.",
        SHARE_NO_GROUP="You are not in a group.",SHARE_NO_RAID="You are not in a raid.",SHARE_NO_GUILD="You are not in a guild.",
        SHARE_TOO_LARGE="This is too large for chat. Use “Copy as text” or share the elements one by one.",SHARE_FAILED="Sending failed (error %s).",
        SHARE_LOCKED="The game is blocking add-on messages right now, for example during a boss fight. Try again afterwards.",SHARE_OFFLINE="%s is not online.",SHARE_EMPTY="Nothing to share.",
        SHARE_KIND_component="Component",SHARE_KIND_package="Package",SHARE_KIND_workspace="Workspace with layout",SHARE_KIND_look="look only",LOOK_MENU="Look",LOOK_COPY="Copy look",LOOK_PASTE="Paste look",LOOK_ALL="Apply to all elements of the page",LOOK_RESET="Reset look",LOOK_COPIED="Look remembered. Right click another element › Look › Paste look.",LOOK_FOUND_colors="Look “%s”: colours and shapes of %d elements, no components and no data.",LOOK_FOUND_layout="Arrangement “%s”: %d pages, no components and no data.",LOOK_APPLY="Apply",LOOK_WILL="Applying creates a copy of the current workspace. The original stays as it is.",LOOK_ONE="Applying remembers the look. Then paste it by right clicking an element.",LOOK_DONE="New workspace “%s” created.",LOOK_TITLE="Look only",E_LOOK="The look is incomplete or invalid"}}
for lang,t in pairs(TEXT) do for k,v in pairs(t) do L.TEXT[lang][k]=v end end

local function call(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b=pcall(fn,...)
    if not ok then return nil end
    -- a secret answer counts as unknown: comparing one is a Lua error
    if type(issecretvalue)=="function" then
        if issecretvalue(a) then a=nil end
        if issecretvalue(b) then b=nil end
    end
    return a,b
end
local function api() return type(C_ChatInfo)=="table" and type(C_ChatInfo.SendAddonMessage)=="function" end
local function lang() return L.lang and L.lang() or "de" end
local function shortName(name) return tostring(name):match("^([^%-]+)") or tostring(name) end

-- Sending -------------------------------------------------------------------------------------------------
-- The client answers every add-on message with a number (Enum.SendAddonMessageResult): 0 sent, 3 and 8 too many at
-- once (the same part goes again later), everything else is an error that must be said.
S.SHARE_BURST,S.SHARE_INTERVAL,S.SHARE_RETRIES,S.SHARE_QUEUE=6,1.1,40,20
local queue={}
local serial=0
local ticker
local function post(message,target)
    if not api() then return "SHARE_NO_API" end
    local ok,result=pcall(C_ChatInfo.SendAddonMessage,H.PREFIX,message,"WHISPER",target)
    if not ok or result==false then return "SHARE_FAILED",0 end
    if type(result)~="number" or result==0 then return nil end
    if result==3 or result==8 then return "later" end
    return result==11 and "SHARE_LOCKED" or result==12 and "SHARE_OFFLINE" or "SHARE_FAILED",result
end
function S.PumpShare(limit)
    for _=1,limit or 1 do
        local o=queue[1]
        if not o then break end
        local why,code=post(o.parts[o.next],o.target)
        if why=="later" then
            o.retries=(o.retries or 0)+1
            if o.retries<=S.SHARE_RETRIES then break end
            why,code="SHARE_FAILED",3
        end
        if why then
            table.remove(queue,1)
            if o.done then o.done(false,why,code) end
        else
            o.next=o.next+1
            if o.next>#o.parts then
                table.remove(queue,1)
                if o.done then o.done(true) end
            end
        end
    end
    if #queue==0 and ticker then ticker:Cancel(); ticker=nil end
end
-- Parts for one player, in order behind what is already waiting; short answers (first) go ahead of long transfers.
local function enqueue(parts,target,done,first)
    if #queue>=S.SHARE_QUEUE then return nil end
    local o={parts=parts,next=1,target=target,done=done}
    if first then table.insert(queue,1,o) else queue[#queue+1]=o end
    if not ticker and C_Timer and type(C_Timer.NewTicker)=="function" then
        ticker=C_Timer.NewTicker(S.SHARE_INTERVAL,function() S.PumpShare(1) end)
    end
    if first then S.PumpShare(1) elseif #queue==1 then S.PumpShare(S.SHARE_BURST) end
    return true
end
-- R3-05 (13.12.2026): the name as typed or pasted becomes a whisper target. Accepts a pasted player link
-- (|Hplayer:Name-Realm|h[Name]|h), colour codes, surrounding spaces including no-break spaces, and a realm
-- typed with spaces ("Name-Die Aldor" -> "Name-DieAldor"). Only ASCII whitespace counts as a space: the
-- locale-dependent %s could match bytes inside UTF-8 letters. Returns the name or nil.
function S.shareTarget(raw)
    if type(raw)~="string" then return nil end
    local name=raw:match("|Hplayer:([^:|]+)") or raw
    name=name:gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r",""):gsub("|H.-|h",""):gsub("|h",""):gsub("[%[%]]","")
    name=name:gsub("\194\160"," "):gsub("^[ \t\r\n]+",""):gsub("[ \t\r\n]+$","")
    -- R3-14 (13.12.2026): Forever characters can have a first and a last name; one space inside the
    -- name is kept (runs collapsed), the realm part still loses its spaces
    name=name:gsub("[ \t]+"," ")
    local who,realm=name:match("^([^%-]+)%-(.+)$")
    if who then name=who:gsub(" $","").."-"..realm:gsub(" ","") end
    if name=="" or #name>48 or name:find("[\t\r\n|\1-\31]") or name:find("^ ") or name:find(" %-") then return nil end
    return name
end
-- Returns true or nil, text key.
function S.SendShared(text,target,done)
    if not api() then return nil,"SHARE_NO_API" end
    target=S.shareTarget(target)
    if not target then return nil,"SHARE_NO_TARGET" end
    serial=serial%9999+1
    local parts,why=H.fragment(H.pack(text),string.format("%x%d",math.floor(tonumber(call(GetTime)) or 0)%4096,serial))
    if not parts then return nil,why=="too-large" and "SHARE_TOO_LARGE" or "SHARE_EMPTY" end
    if not enqueue(parts,target,done) then return nil,"SHARE_FAILED" end
    return true
end

-- The player's own chat line -----------------------------------------------------------------------------
-- ChatFrameUtil is the client's current interface; the older global names exist only while the client's setting for
-- outdated add-ons is on. That is why links never reached the chat line or became clickable before (R4-222).
local function chatApi(name,old)
    local util=type(ChatFrameUtil)=="table" and ChatFrameUtil or nil
    local fn=util and util[name]
    if type(fn)=="function" then return fn end
    return type(old)=="function" and old or nil
end
local SLASH={SAY="/s",PARTY="/p",RAID="/raid",GUILD="/g",INSTANCE_CHAT="/i",WHISPER="/w"}
-- Puts text into the chat line. channel nil: the line that is open, whatever it is set to. Never sends.
function S.InsertIntoChat(text,channel,target)
    local active=call(chatApi("GetActiveWindow",ChatEdit_GetActiveWindow))
    if not channel and active and type(active.Insert)=="function" then
        active:Insert(text)
        if active.SetFocus then active:SetFocus() end
        return true
    end
    local open=chatApi("OpenChat",ChatFrame_OpenChat)
    if not open then return false end
    if not channel then return (pcall(open,text)) end
    -- what is already written stays in front of the link
    local typed=active and type(active.GetText)=="function" and active:GetText() or ""
    if type(typed)=="string" and typed~="" and typed:sub(1,1)~="/" then text=typed:gsub(" $","").." "..text end
    local box=call(chatApi("ChooseBoxForSend",ChatEdit_ChooseBoxForSend))
    if box and type(box.SetChatType)=="function" and (not target or type(box.SetTellTarget)=="function") then
        if target then box:SetTellTarget(target) end
        box:SetChatType(channel)
        if not pcall(open,text) then return false end
        if box.UpdateHeader then box:UpdateHeader() end
        return true
    end
    return (pcall(open,SLASH[channel].." "..(target and target.." " or "")..text))
end
-- full name of the targeted player, or nil
function S.aimName()
    if call(UnitIsPlayer,"target")~=true or call(UnitIsUnit,"target","player")==true then return nil end
    local full=type(NameUtil)=="table" and call(NameUtil.GetUnmodifiedUnitFullName,"target")
    if ns.Economy.text(full) and full~="" then return S.shareTarget(full) end
    local name,realm=call(UnitName,"target")
    if not ns.Economy.text(name) then return nil end
    return S.shareTarget(ns.Economy.text(realm) and realm~="" and name.."-"..realm or name)
end
-- where: HERE, SAY, PARTY, RAID, GUILD, AIM or WHISPER (with name). Returns the link text or nil, text key.
function S.ShareTo(where,name)
    local d=S.shareDialog
    local channel,target=where,nil
    if where=="HERE" then channel=nil
    elseif where=="PARTY" or where=="RAID" then
        if call(where=="RAID" and IsInRaid or IsInGroup)~=true then return nil,where=="RAID" and "SHARE_NO_RAID" or "SHARE_NO_GROUP" end
        if LE_PARTY_CATEGORY_INSTANCE and call(IsInGroup,LE_PARTY_CATEGORY_INSTANCE)==true then channel="INSTANCE_CHAT" end
    elseif where=="GUILD" then
        if call(IsInGuild)~=true then return nil,"SHARE_NO_GUILD" end
    elseif where=="AIM" or where=="WHISPER" then
        channel="WHISPER"
        if where=="AIM" then target=S.aimName() else target=S.shareTarget(name) end
        if not target then return nil,where=="AIM" and "SHARE_NO_AIM" or "SHARE_NO_TARGET" end
    end
    if not api() then return nil,"SHARE_NO_API" end
    local tag,why=S.MakeChatOffer(d.text,d.title)
    if not tag then return nil,why end
    if not S.InsertIntoChat(tag,channel,target) then return nil,"SHARE_CHAT_NOBOX" end
    return tag
end

-- The one window for everything that has to do with passing something on. make(part,pretty) returns the text.
local PARTS={item={"all","look"},workspace={"all","parts","colors","layout"}}
local KIND={item={all="component",look="look"},workspace={all="workspace",parts="package",colors="look",layout="look"}}
function S.OpenShare(scope,title,make)
    local Theme=ns.Theme
    local d=S.shareDialog
    if not d then
        d=S.Dialog(T("SHARE_TITLE"),500,340)
        local function line(y,color)
            local f=Theme.CreateText(d,"GameFontHighlightSmall",color)
            f:SetPoint("TOPLEFT",14,y); f:SetPoint("RIGHT",-14,0); f:SetJustifyH("LEFT")
            return f
        end
        d.what=line(-38,"text")
        d.segs={}
        for name,keys in pairs(PARTS) do
            local options={}
            for i,k in ipairs(keys) do options[i]={k,T("SHARE_PART_"..k)} end
            local seg=ns.WorkspaceChrome.seg(d,options,function(id) d:Pick(id) end)
            seg:SetPoint("TOPLEFT",14,-58)
            d.segs[name]=seg
        end
        line(-92,"muted"):SetText(T("SHARE_HOW"))
        function d:Send(where)
            local tag,why=S.ShareTo(where,where=="WHISPER" and self.target:GetText() or nil)
            self.status:SetText(tag and T("SHARE_CHAT_DONE",tag) or T(why))
        end
        d.buttons={}
        for i,where in ipairs({"HERE","SAY","PARTY","RAID","GUILD","AIM"}) do
            local b=Theme.CreateButton(d,T("SHARE_"..where),154,24,where=="HERE" and "primary" or "default",function() d:Send(where) end)
            b:SetPoint("TOPLEFT",14+(i-1)%3*159,-114-math.floor((i-1)/3)*29)
            d.buttons[where]=b
        end
        line(-178,"muted"):SetText(T("SHARE_TARGET"))
        d.target=CreateFrame("EditBox",nil,d,Theme.BACKDROP_TEMPLATE)
        Theme.ApplyBackdrop(d.target,"dark","border")
        d.target:SetPoint("TOPLEFT",14,-195); d.target:SetSize(313,24)
        d.target:SetFontObject("GameFontHighlightSmall")
        d.target:SetTextInsets(8,8,0,0); d.target:SetAutoFocus(false); d.target:SetMaxLetters(48)
        d.target:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
        d.target:SetScript("OnEditFocusGained",function(self) self:HighlightText() end)
        d.target:SetScript("OnEnterPressed",function(self) self:ClearFocus(); d:Send("WHISPER") end)
        d.buttons.WHISPER=Theme.CreateButton(d,T("SHARE_WHISPER"),154,24,"default",function() d:Send("WHISPER") end)
        d.buttons.WHISPER:SetPoint("TOPLEFT",332,-195)
        d.status=line(-228,"accent")
        d.note=Theme.CreateText(d,"GameFontHighlightSmall","muted")
        d.note:SetPoint("BOTTOMLEFT",14,44); d.note:SetPoint("RIGHT",-14,0); d.note:SetJustifyH("LEFT"); d.note:SetText(T("SHARE_NOTE"))
        d.copy=Theme.CreateButton(d,T("SHARE_COPY"),154,24,"default",function()
            local text=d.make(d.part,true)
            if text and ns.UI.CopyWindow and ns.UI.CopyWindow.ShowText then
                S.CloseWindowChildren()
                ns.UI.CopyWindow:ShowText(text,T("SHARE_WHAT",d.title,T("SHARE_KIND_"..KIND[d.scope][d.part])))
            end
        end)
        d.copy:SetPoint("BOTTOMLEFT",14,12)
        function d:Pick(part)
            self.part=part
            self.segs[self.scope]:SetValue(part)
            self.text=self.make(part)
            self.what:SetText(T("SHARE_WHAT",self.title,T("SHARE_KIND_"..KIND[self.scope][part])))
            local problem=not self.text and "SHARE_EMPTY" or not api() and "SHARE_NO_API"
            self.status:SetText(problem and T(problem) or "")
            for _,b in pairs(self.buttons) do b:SetEnabled(self.text~=nil) end
            self.copy:SetEnabled(self.text~=nil)
        end
        S.shareDialog=d
    end
    d.scope,d.title,d.make=scope,title or "?",make
    for name,seg in pairs(d.segs) do seg:SetShown(name==scope) end
    d:Pick("all")
    S.ShowWindowChild(d)
    return d
end

function S.ShareItem(index)
    local Spec,K=ns.WorkspaceSpec,ns.WorkspaceLook
    local item=Spec.items(S.activeWorkspace())[index]
    local def=item and Spec.get(item.ref)
    if not def then return nil end
    local name=item.title or Spec.titleOf(def,nil,lang())
    return S.OpenShare("item",name,function(part,pretty)
        if part=="look" then return Spec.encode(K.item(item,name),pretty) end
        return Spec.encode(Spec.exportItem(def,item,lang()),pretty)
    end)
end
-- The whole workspace (pages, arrangement, notes and the player's own components), or one side of it.
function S.ShareWorkspace(ws)
    local Spec=ns.WorkspaceSpec
    ws=ws or S.activeWorkspace()
    local index=1
    for i,x in ipairs(S.workspaceState().workspaces) do if x==ws then index=i end end
    local name=S.workspaceName(ws,index)
    return S.OpenShare("workspace",name,function(part,pretty)
        if part=="parts" then return (S.WorkspacePackageText(ws,pretty)) end
        if part=="all" then return Spec.encode(ns.WorkspaceLayout.export(ws,name),pretty) end
        local look=ns.WorkspaceLook.workspace(ws,name,part)
        return look and Spec.encode(look,pretty) or nil
    end)
end

-- Only the look (Workspace/Look.lua): copy it between elements, or share it without components ----------
local function refreshAll()
    local view=S.views and S.views.workspace
    if view then view.dirty=true; if S.pages.workspace.refresh then S.pages.workspace.refresh(view) end end
    if S.RefreshHUD then S.RefreshHUD() end
end
function S.LookEntries(card)
    local K=ns.WorkspaceLook
    local item=card.item
    local kept=S.workspaceState().look
    return {
        {T("LOOK_COPY"),function() S.workspaceState().look=K.ofItem(item); S.SetFooter(T("LOOK_COPIED")) end},
        {T("LOOK_PASTE"),function() K.applyToItem(item,S.workspaceState().look); refreshAll() end,type(kept)=="table"},
        {T("LOOK_ALL"),function()
            local look=K.ofItem(item)
            for _,it in ipairs(ns.WorkspaceSpec.items(S.activeWorkspace())) do if it~=item then K.applyToItem(it,look) end end
            refreshAll()
        end},
        {T("LOOK_RESET"),function() item.paint,item.shape,item.contour,item.turn=nil,nil,nil,nil; refreshAll() end},
    }
end
local lookCheck,lookSave=S.CheckImport,S.SaveImport
function S.CheckImport(text)
    text=ns.WorkspaceSpec.importText(text)
    local value=ns.WorkspaceSpec.decode(text)
    if type(value)~="table" or value.omniview~=ns.WorkspaceLook.FORMAT then return lookCheck(text) end
    local look,errs=ns.WorkspaceLook.validate(value)
    if not look then return nil,"• "..S.errorText(errs[1]) end
    local single=look.part=="colors" and #look.elements==1
    return {look=look,single=single,components={}},T("LOOK_FOUND_"..look.part,look.name or "?",#(look.elements or look.pages))
        .."\n"..T(single and "LOOK_ONE" or "LOOK_WILL")
end
function S.SaveImport(result,target)
    if not result.look then return lookSave(result,target) end
    local state=S.workspaceState()
    if result.single then
        state.look=ns.WorkspaceSpec.copy(result.look.elements[1])
        return {true},T("LOOK_COPIED")
    end
    local ws=S.activeWorkspace()
    local copy=ns.WorkspaceSpec.copy(ws)
    local dest=S.addWorkspace(result.look.name or T("LOOK_TITLE"))
    if not dest then return {},T("IMP_SPACE") end
    copy.id,copy.name=dest.id,(dest.name:sub(1,24):gsub("[\192-\255][\128-\191]*$",function(tail) return #dest.name>24 and "" or tail end))
    state.workspaces[#state.workspaces]=copy
    ns.WorkspaceLook.apply(copy,result.look)
    S.selectWorkspace(copy.id)
    S.RefreshTabs()
    refreshAll()
    return {true},T("LOOK_DONE",copy.name)
end

-- Links in chat ------------------------------------------------------------------------------------------
-- What is sent is plain text ("[OmniView: Title]"). Every OmniView turns it into a link in its own chat window only.
-- A click asks the author ("R2|title"); the author answers with parts of the definition, with the number of readers
-- before this one ("W2|n|title") or with "N2|title" when the link is no longer known. Only titles the player put
-- into chat himself are ever answered, once per reader and cooldown.
S.OFFER_SECONDS,S.OFFER_MAX,S.SEEN_MAX=43200,20,20
S.SHARE_PENDING,S.SHARE_COOLDOWN=3,5
S.CHAT_TIMEOUT=15
local offers,offerOrder={},{}
local seen={}
-- R3-15 (13.12.2026): own name without realm, compared case-insensitively and with spaces collapsed;
-- Forever names can have a first and a last name
local function plainName(name)
    if type(name)~="string" then return nil end
    local short=name:match("^([^%-]+)") or name
    short=short:gsub("[ \t]+"," "):gsub("^ ",""):gsub(" $","")
    return short:lower()
end
local function mine(sender)
    local me=plainName(call(UnitName,"player"))
    return me~=nil and me~="" and plainName(sender)==me
end
S.IsOwnName=mine
local function cleanTitle(title)
    local t=tostring(title or "?"):gsub("[%[%]#|\1-\31]",""):gsub("^ +",""):gsub(" +$","")
    if #t>60 then t=t:sub(1,60):gsub("[\192-\255][\128-\191]*$","") end
    return t~="" and t or "?"
end
function S.ChatOfferTag(title) return "[OmniView: "..cleanTitle(title).."]" end
-- Remembers what a link stands for; another text under the same title gets a number.
function S.MakeChatOffer(text,title)
    if type(text)~="string" or text=="" then return nil,"SHARE_EMPTY" end
    if #H.pack(text)>H.MAX_BYTES then return nil,"SHARE_TOO_LARGE" end
    local base,n=cleanTitle(title),1
    title=base
    while offers[title] and offers[title].text~=text do n=n+1; title=base.." ("..n..")" end
    if not offers[title] then offerOrder[#offerOrder+1]=title end
    offers[title]={text=text,untilAt=(tonumber(call(GetTime)) or 0)+S.OFFER_SECONDS,served={}}
    while #offerOrder>S.OFFER_MAX do offers[table.remove(offerOrder,1)]=nil end
    return S.ChatOfferTag(title),title
end
-- Author: answer a click on one of the own links.
function S.OnShareRequest(sender,title)
    local o=offers[title]
    local now=tonumber(call(GetTime)) or 0
    if not o or now>o.untilAt then enqueue({"N2|"..title},sender,nil,true); return nil,"unknown" end
    if o.served[sender] and now-o.served[sender]<S.SHARE_COOLDOWN then return nil,"cooldown" end
    o.served[sender]=now
    local ahead=#queue
    if ahead>0 then enqueue({"W2|"..ahead.."|"..title},sender,nil,true) end
    return S.SendShared(o.text,sender,function(ok,why,code)
        local d=S.shareDialog
        if not ok then o.served[sender]=nil end
        if d and d:IsShown() then
            d.status:SetText(ok and T("SHARE_SENT",title,shortName(sender)) or T(why,why=="SHARE_FAILED" and tostring(code) or shortName(sender)))
        end
        if not ok and ns.Diag then ns.Diag.info("share","link not answered: %s %s",tostring(why),tostring(code)) end
    end)
end

-- Receiving -----------------------------------------------------------------------------------------------
local receiver=H.receiver()
local pending={}
local lastFrom={}
local CHANNELS={WHISPER=true,PARTY=true,RAID=true,GUILD=true,INSTANCE_CHAT=true}
local CHOICES=8
local showNext
-- The window a click on a link opens: first the progress, then "into which workspace?". One click and it is there.
function S.ShowReceive(text,item,result)
    local Theme=ns.Theme
    local d=S.receiveDialog
    if not d then
        d=S.Dialog(T("GET_TITLE"),460,330)
        d.status=Theme.CreateText(d,"GameFontHighlightSmall","text")
        d.status:SetPoint("TOPLEFT",14,-38); d.status:SetPoint("RIGHT",-14,0); d.status:SetJustifyH("LEFT")
        d.where=Theme.CreateText(d,"GameFontNormal","accent")
        d.where:SetPoint("BOTTOMLEFT",14,172)
        d.where:SetText(T("GET_WHERE"))
        d.choices={}
        for i=1,CHOICES do
            local b=Theme.CreateButton(d,"",212,24,"default",function() d:Take(rawget(d.choices[i],"ws")) end)
            b:SetPoint("BOTTOMLEFT",14+(i-1)%2*220,140-math.floor((i-1)/2)*29)
            d.choices[i]=b
        end
        d.more=Theme.CreateButton(d,T("GET_MORE"),212,24,"default",function()
            S.BoardPopup(d.more,S.workspaceChoices(S.visibleWorkspaces(),function(ws) d:Take(ws) end))
        end)
        d.more:SetPoint("BOTTOMLEFT",234,14)
        d.fresh=Theme.CreateButton(d,T("GET_NEW"),212,24,"primary",function()
            local result=rawget(d,"result")
            if not result then return end
            if result.workspace or result.look then return d:Take() end
            local before=S.workspaceState().active
            local ws=S.addWorkspace(d.item.title)
            if not ws then d.status:SetText(T("IMP_SPACE")); return end
            if not d:Take(ws) then S.removeWorkspace(ws.id); S.workspaceState().active=before end
        end)
        d.fresh:SetPoint("BOTTOMLEFT",14,14)
        function d:Take(ws)
            local result=rawget(self,"result")
            if not result then return nil end
            local title=self.item.title
            local ids,message=S.SaveImport(result,ws)
            if #ids==0 then self.status:SetText(message or T("IMP_SPACE")); return nil end
            self.result=nil
            self:Hide()
            S.RefreshTabs()
            S.SetFooter(message or T("GET_DONE",title))
            return true
        end
        if d.HookScript then d:HookScript("OnHide",function() d.result=nil; showNext() end) end
        S.receiveDialog=d
    end
    d.item,d.result=item,result
    d.status:SetText(text)
    local whole=result and (result.workspace or result.look)
    local list=result and not whole and S.visibleWorkspaces() or {}
    d.where:SetShown(#list>0)
    for i,b in ipairs(d.choices) do
        local entry=list[i]
        b.ws=entry and entry.ws
        if entry then b:SetLabel(S.workspaceName(entry.ws,entry.index)) end
        b:SetShown(entry~=nil)
    end
    d.more:SetShown(#list>CHOICES)
    d.fresh:SetShown(result~=nil)
    d.fresh:SetLabel(T(not whole and "GET_NEW" or result.look and "LOOK_APPLY" or "GET_WHOLE"))
    if not d:IsShown() then S.ShowWindowChild(d) end
    return d
end
function showNext()
    local d=S.receiveDialog
    if d and d:IsShown() and rawget(d,"result") then return end
    local item=table.remove(pending,1)
    if not item then return end
    S.Show("workspace")
    local result,preview=S.CheckImport(item.text)
    if not item.title then
        local info=H.inspect(item.text)
        item.title=info and info.title or "?"
    end
    S.ShowReceive(T("GET_FROM",item.title,item.from).."\n"..(preview or ""),item,result)
end
-- R3-15: a definition that is already here (own link) goes the same way as a received one
function S.QueueShared(text,from,title)
    if type(text)~="string" or #pending>=S.SHARE_PENDING then return nil end
    pending[#pending+1]={text=text,from=type(from)=="string" and shortName(from) or "?",title=title}
    showNext()
    return true
end

-- Reader: links seen in chat (newest first), filled by the chat filter --------------------------------------
local OFFER_TAG="%[OmniView: ([^%[%]|%c]+)%]"
local linkSerial,chatLinks=0,false
function S.ChatOffers() return seen end
function S.SeeChatMessage(message,author)
    if not ns.Economy.text(message) or not ns.Economy.text(author) then return false end
    local links={}
    for title in message:gmatch(OFFER_TAG) do
        if #title<=70 then
            local prior
            for i=#seen,1,-1 do
                if seen[i].from==author and seen[i].title==title then prior=table.remove(seen,i); break end
            end
            if not prior then
                linkSerial=linkSerial+1
                prior={title=title,from=author,link=linkSerial}
            end
            table.insert(seen,1,prior)
            while #seen>S.SEEN_MAX do table.remove(seen) end
            links[title]=prior.link
        end
    end
    if next(links) then return true,links end
    return false
end
-- One fetch at a time: what the reader clicked last.
local want
local function watch(w)
    if not (C_Timer and C_Timer.After) then return end
    local mark={}
    w.mark=mark
    C_Timer.After(S.CHAT_TIMEOUT,function()
        if want~=w or w.mark~=mark then return end
        want=nil
        S.ShowReceive(T("GET_NO_ANSWER",shortName(w.from)))
    end)
end
function S.FetchOffer(o)
    if not o then return nil end
    S.Show("workspace")
    if mine(o.from) then
        local own=offers[o.title]
        if not own then S.ShowReceive(T("GET_GONE",shortName(o.from),o.title)); return nil,"unknown" end
        S.QueueShared(own.text,o.from,o.title)
        return o,"local"
    end
    local target=S.shareTarget(o.from)
    if not api() or not target then S.ShowReceive(T("SHARE_NO_API")); return nil,"api" end
    local w={title=o.title,from=o.from}
    want=w
    S.ShowReceive(T("GET_WAIT",o.title,shortName(o.from)))
    watch(w)
    enqueue({"R2|"..o.title},target,function(ok,why,code)
        if ok or want~=w then return end
        want=nil
        S.ShowReceive(T(why,why=="SHARE_FAILED" and tostring(code) or shortName(o.from)))
    end,true)
    return o
end
function S.RequestChatOffer(index) return S.FetchOffer(seen[index]) end
-- Popup beside the import dialog's buttons.
function S.OpenChatOffers(anchor)
    local entries={}
    for _,o in ipairs(seen) do
        entries[#entries+1]={T("CHAT_OFFER_ENTRY",o.title,shortName(o.from)),function() S.FetchOffer(o) end}
    end
    if #entries==0 then
        if S.importDialog then S.importDialog.status:SetText(T("CHAT_OFFERS_NONE")) end
        return nil
    end
    return S.BoardPopup(anchor,entries)
end
local CHAT_EVENTS={"CHAT_MSG_SAY","CHAT_MSG_YELL","CHAT_MSG_PARTY","CHAT_MSG_PARTY_LEADER","CHAT_MSG_RAID","CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_GUILD","CHAT_MSG_OFFICER","CHAT_MSG_WHISPER","CHAT_MSG_WHISPER_INFORM","CHAT_MSG_CHANNEL","CHAT_MSG_INSTANCE_CHAT",
    "CHAT_MSG_INSTANCE_CHAT_LEADER"}
-- The transmitted chat text remains plain text. Only this client's chat window gains a link, in the client's own
-- link kind for add-ons ("addon:"), which answers a click with the "SetItemRef" callback.
function S.ChatOfferFilter(_,event,message,author,...)
    -- an own whisper carries the name of the one who was written to
    local from=event=="CHAT_MSG_WHISPER_INFORM" and call(UnitName,"player") or author
    local found,links=S.SeeChatMessage(message,from)
    if not found then return false end
    if chatLinks then
        local changed=message:gsub(OFFER_TAG,function(title)
            local id=links[title]
            if not id then return nil end
            return "|cff7fb2ff|Haddon:OmniView:"..id.."|h[OmniView: "..title.."]|h|r"
        end)
        return false,changed,author,...
    end
    return false,message.." |cff7fb2ff"..T("CHAT_HINT").."|r",author,...
end
function S.ClickChatLink(link)
    local id=type(link)=="string" and tonumber(link:match("^addon:OmniView:(%d+)"))
    if not id then return nil end
    for _,o in ipairs(seen) do if o.link==id then return S.FetchOffer(o) end end
end
function S.EnableChatOfferLinks()
    if chatLinks then return true end
    local R=EventRegistry
    if type(R)~="table" or type(R.RegisterCallback)~="function" then return false end
    chatLinks=pcall(R.RegisterCallback,R,"SetItemRef",function(_,link) S.ClickChatLink(link) end,H)
    return chatLinks
end
S.EnableChatOfferLinks()
do
    local add=chatApi("AddMessageEventFilter",ChatFrame_AddMessageEventFilter)
    for _,event in ipairs(add and CHAT_EVENTS or {}) do call(add,event,S.ChatOfferFilter) end
end

-- One add-on message. Returns the receiver status for tests and diagnostics.
function S.OnShareMessage(prefix,message,channel,sender)
    if prefix~=H.PREFIX or not CHANNELS[channel] or type(sender)~="string" or mine(sender) then return nil,"ignored" end
    local verb,title=tostring(ns.Economy.text(message) or ""):match("^([RNW]2)|(.+)$")
    local w=want and plainName(sender)==plainName(want.from) and want or nil
    if verb then
        if channel~="WHISPER" then return nil,"ignored" end
        if verb=="R2" then return S.OnShareRequest(sender,title) end
        local place
        if verb=="W2" then place,title=title:match("^(%d+)|(.+)$") end
        if not w or w.title~=title then return nil,"ignored" end
        if verb=="N2" then want=nil; S.ShowReceive(T("GET_GONE",shortName(sender),title))
        else watch(w); S.ShowReceive(T("GET_QUEUE",shortName(sender),tonumber(place))) end
        return verb
    end
    local now=tonumber(call(GetTime)) or 0
    local status,value,total=receiver:accept(sender,message,now)
    if status=="partial" then
        if w then watch(w); S.ShowReceive(T("GET_PART",w.title,shortName(sender),value,total)) end
        return status,value
    end
    local text=status=="done" and H.unpack(value) or nil
    local info=text and H.inspect(text)
    if not info then
        if ns.Diag then ns.Diag.info("share","share fragment rejected: %s",tostring(status or value)) end
        if w then want=nil; S.ShowReceive(T("GET_BROKEN",shortName(sender))) end
        return nil,status=="done" and "invalid" or value
    end
    if not w and lastFrom[sender] and now-lastFrom[sender]<S.SHARE_COOLDOWN then return nil,"cooldown" end
    if #pending>=S.SHARE_PENDING then return nil,"queue" end
    lastFrom[sender]=now
    if w then want=nil end
    S.QueueShared(text,sender,w and w.title)
    return "done",info
end

if type(C_ChatInfo)=="table" and type(C_ChatInfo.RegisterAddonMessagePrefix)=="function" then
    call(C_ChatInfo.RegisterAddonMessagePrefix,H.PREFIX)
end
if type(CreateFrame)=="function" then
    local f=CreateFrame("Frame")
    if f and f.RegisterEvent then
        f:RegisterEvent("CHAT_MSG_ADDON")
        f:SetScript("OnEvent",function(_,_,prefix,message,channel,sender)
            if prefix==H.PREFIX then S.OnShareMessage(prefix,message,channel,sender) end
        end)
    end
end
