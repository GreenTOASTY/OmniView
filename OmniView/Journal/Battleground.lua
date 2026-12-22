local _,ns=...
-- P5.35 (L6) Battleground result and final scoreboard, read once when the client reports a winner.
-- Only what the client already shows on its own scoreboard; the score is never requested from the
-- server by OmniView (no RequestBattlefieldScoreData). Names of other players stay local (PRIVACY.md).
local E,J=ns.Economy,ns.ReloadedJournal
local int,text,read=E.int,E.text,E.read
local B={LIMIT=80}
ns.BattlegroundJournal=B

assert(J:RegisterType("pvp.match@1","omniview.pvp",{"instance:text?","map:int?","winner:int?","seconds:int?",
    "own:int?","names:texts","factions:ints","classes:texts","killingBlows:ints","honorableKills:ints","deaths:ints",
    "honor:ints","damage:ints","healing:ints"}))
local function emit(f)
    if J.active and J.inWorld and not J.loggingOut then return J:Emit("pvp.match@1",f,int(read(time))) end
end
local done
local function n(v) return int(v) or 0 end
function B.score()
    if type(GetBattlefieldWinner)~="function" or type(GetBattlefieldScore)~="function" then return end
    local winner=int(read(GetBattlefieldWinner))
    if winner==nil then return end
    local name,_,_,_,_,_,_,map=read(GetInstanceInfo)
    local key=tostring(text(name)).."|"..tostring(int(map)).."|"..winner
    if done==key then return end
    local me=text((read(UnitName,"player")))
    local f={instance=text(name),map=int(map),winner=winner,names={},factions={},classes={},killingBlows={},
        honorableKills={},deaths={},honor={},damage={},healing={}}
    local run=int(read(GetBattlefieldInstanceRunTime))
    f.seconds=run and math.floor(run/1000) or nil
    for i=1,math.min(n(read(GetNumBattlefieldScores)),B.LIMIT) do
        local who,kb,hk,deaths,honor,faction,_,_,_,class,damage,healing=read(GetBattlefieldScore,i)
        who=text(who)
        if who then
            local k=#f.names+1
            f.names[k]=who; f.factions[k]=n(faction); f.classes[k]=text(class) or ""; f.killingBlows[k]=n(kb)
            f.honorableKills[k]=n(hk); f.deaths[k]=n(deaths); f.honor[k]=n(honor); f.damage[k]=n(damage); f.healing[k]=n(healing)
            if who==me or (me and who:match("^([^%-%s]+)")==me) then f.own=k end
        end
    end
    if #f.names>0 and emit(f) then done=key end
end
E.on("UPDATE_BATTLEFIELD_SCORE",B.score)
E.on("PLAYER_ENTERING_WORLD",function() done=nil end)

-- enhanced.60 (ANFORDERUNGSKATALOG A18, K003): objective states shown at the top of the screen in
-- battlegrounds and world PvP zones (flags, bases, resources, towers). Read from the widgets the client
-- already displays (C_UIWidgetManager, older clients GetWorldStateUIInfo); recorded only on change.
-- Nothing is requested from the server.
assert(J:RegisterType("pvp.objective@1","omniview.pvp",{"widget:int","kind:int?","text:text?","value:int?","max:int?",
    "left:int?","right:int?","instance:text?","map:int?"}))
B.WIDGET_GETTERS={[0]="GetIconAndTextWidgetVisualizationInfo",[1]="GetCaptureBarWidgetVisualizationInfo",
    [2]="GetStatusBarWidgetVisualizationInfo",[3]="GetDoubleStatusBarWidgetVisualizationInfo",
    [8]="GetTextWithStateWidgetVisualizationInfo",[14]="GetDoubleStateIconRowVisualizationInfo"}
B.MAX_WIDGETS=24
local seen={}
local function strip(s)
    s=text(s)
    if not s then return nil end
    s=s:gsub("|T.-|t",""):gsub("|c%x%x%x%x%x%x%x%x",""):gsub("|r","")
    s=s:gsub("^%s+",""):gsub("%s+$","")
    return s~="" and s:sub(1,200) or nil
end
local function record(id,kind,info)
    if type(info)~="table" then return end
    if info.shownState==0 then return end
    local f={widget=id,kind=kind,text=strip(info.text or info.tooltip),value=int(info.barValue),max=int(info.barMax),
        left=int(info.leftBarValue),right=int(info.rightBarValue)}
    if not (f.text or f.value or f.left or f.right) then return end
    local key=tostring(f.text).."|"..tostring(f.value).."|"..tostring(f.max).."|"..tostring(f.left).."|"..tostring(f.right)
    if seen[id]==key then return end
    seen[id]=key
    local name,_,_,_,_,_,_,map=read(GetInstanceInfo)
    f.instance=text(name); f.map=int(map)
    if J.active and J.inWorld and not J.loggingOut then J:Emit("pvp.objective@1",f,int(read(time))) end
end
function B.widget(id,kind)
    if not id then return end
    local W=C_UIWidgetManager
    local getter=W and B.WIDGET_GETTERS[kind] and W[B.WIDGET_GETTERS[kind]]
    if type(getter)~="function" then return end
    record(id,kind,(read(getter,id)))
end
function B.objectives()
    local W=C_UIWidgetManager
    if W and type(W.GetTopCenterWidgetSetID)=="function" and type(W.GetAllWidgetsBySetID)=="function" then
        local set=int(read(W.GetTopCenterWidgetSetID))
        local list=set and read(W.GetAllWidgetsBySetID,set)
        if type(list)=="table" then
            for i=1,math.min(#list,B.MAX_WIDGETS) do
                local w=list[i]
                if type(w)=="table" then B.widget(int(w.widgetID),int(w.widgetType)) end
            end
        end
        return
    end
    -- older clients: world state texts
    if type(GetNumWorldStateUI)=="function" and type(GetWorldStateUIInfo)=="function" then
        for i=1,math.min(n(read(GetNumWorldStateUI)),B.MAX_WIDGETS) do
            local _,state,hidden,label=read(GetWorldStateUIInfo,i)
            if not hidden then record(1000+i,nil,{text=label,barValue=state}) end
        end
    end
end
E.on("UPDATE_UI_WIDGET",function(info)
    local W=C_UIWidgetManager
    if type(info)~="table" or not W or type(W.GetTopCenterWidgetSetID)~="function" then return end
    if int(info.widgetSetID)~=int(read(W.GetTopCenterWidgetSetID)) then return end
    B.widget(int(info.widgetID),int(info.widgetType))
end)
E.on("UPDATE_ALL_UI_WIDGETS",B.objectives)
E.on("UPDATE_WORLD_STATES",B.objectives)
E.on("PLAYER_ENTERING_WORLD",function() for k in pairs(seen) do seen[k]=nil end; B.objectives() end)
