-- OmniView - (c) 2026 GreenTOASTY - MIT License
-- QA-128 (owner 17.12.2026): things that just happened, as conditions for displays: a player defeated, valuable
-- loot, a boss, a level, a quest, the own death. Kept in memory only; the client reports each one itself, nothing
-- is polled. Workspace/Conditions.lua reads them ({"event":...,"seconds":...}), UI/WorkspaceWhen.lua sets them.
local _,ns=...
local Tr={MAX_SECONDS=600,KEEP=40,last={},loot={}}
ns.WorkspaceTriggers=Tr
Tr.EVENTS={"target","player-kill","loot","boss-kill","level-up","quest-done","death"}
Tr.KNOWN={}
for _,id in ipairs(Tr.EVENTS) do Tr.KNOWN[id]=true end

-- values the client keeps secret count as unknown
local function open(v)
    if type(issecretvalue)=="function" and issecretvalue(v) then return nil end
    return v
end
local function call(fn,...)
    if type(fn)~="function" then return nil end
    local out={pcall(fn,...)}
    if not out[1] then return nil end
    for i=2,12 do out[i]=open(out[i]) end
    return unpack(out,2,12)
end
function Tr.now() return call(GetTime) or 0 end

function Tr.fire(event,info)
    info=info or {}
    info.at=Tr.now()
    if event=="loot" then
        Tr.loot[#Tr.loot+1]=info
        if #Tr.loot>Tr.KEEP then table.remove(Tr.loot,1) end
        if not Tr.best or (info.value or 0)>=(Tr.best.value or 0) then Tr.best=info end
        if not Tr.rarest or (info.quality or 0)>=(Tr.rarest.quality or 0) then Tr.rarest=info end
    else Tr.last[event]=info end
    local S=ns.UI and ns.UI.Standalone
    if S and S.WakeHUD then S.WakeHUD() end
    return info
end
-- The newest event of a kind; loot only from this value (copper) and this rarity (0 poor … 5 legendary, R4-295) on.
-- A permanent condition also finds the best and the rarest find.
function Tr.latest(event,over,quality)
    if event~="loot" then return Tr.last[event] end
    local function fits(e) return e and (e.value or 0)>=(over or 0) and (quality==nil or (e.quality or -1)>=quality) end
    for i=#Tr.loot,1,-1 do
        if fits(Tr.loot[i]) then return Tr.loot[i] end
    end
    return fits(Tr.best) and Tr.best or fits(Tr.rarest) and Tr.rarest or nil
end
-- c.seconds: how long it counts; without it for the rest of the session
-- QA-146: "target" holds while a player is targeted; the seconds count from losing them
function Tr.active(c)
    if c.event=="target" and Tr.targeting then return true end
    local e=Tr.latest(c.event,c.over,c.quality)
    if not e then return false end
    if c.event=="target" and c.seconds==nil then return false end
    return c.seconds==nil or Tr.now()-e.at<c.seconds
end

-- What a looted item is worth: the price OmniView uses everywhere, otherwise the merchant price.
function Tr.worth(link,quantity)
    local id=tonumber((link:match("item:(%d+)")))
    if not id then return nil end
    local s=ns.WorkspaceProvider and ns.WorkspaceProvider.state
    local p=s and s.prices and s.prices[id]
    local each=p and tonumber(p.price)
    if not each then
        local info=(C_Item and C_Item.GetItemInfo) or GetItemInfo
        each=select(11,call(info,link))
    end
    return type(each)=="number" and each*(quantity or 1) or nil
end

-- The rarity of a looted item: the client's answer, otherwise the colour of its link.
local LINK_QUALITY={["9d9d9d"]=0,ffffff=1,["1eff00"]=2,["0070dd"]=3,a335ee=4,ff8000=5}
function Tr.rarity(link)
    local info=(C_Item and C_Item.GetItemInfo) or GetItemInfo
    local quality=select(3,call(info,link))
    if type(quality)=="number" then return quality end
    return tonumber(link:match("|cnIQ(%d)")) or LINK_QUALITY[(link:match("|c%x%x(%x%x%x%x%x%x)") or ""):lower()]
end

-- A system line "A has defeated B" names the winner first; the format comes from the client, so any language works.
local function winner(message)
    for _,name in ipairs({"DUEL_WINNER_KNOCKOUT","DUEL_WINNER_RETREAT"}) do
        local format=open(_G[name])
        if type(format)=="string" then
            local order={}
            local p=format:gsub("%%(%d)%$s",function(n) order[#order+1]=tonumber(n); return "\1" end)
                :gsub("%%s",function() order[#order+1]=#order+1; return "\1" end)
            p=p:gsub("([%(%)%.%+%-%*%?%[%]%^%$%%])","%%%1"):gsub("\1","(.+)")
            local got={message:match("^"..p.."$")}
            if got[1] then
                local names={}
                for i,v in ipairs(got) do names[order[i] or i]=v end
                return names[1],names[2]
            end
        end
    end
end
local lootFormats
local function looted(message)
    if not lootFormats then
        lootFormats={}
        for _,name in ipairs({"LOOT_ITEM_SELF_MULTIPLE","LOOT_ITEM_PUSHED_SELF_MULTIPLE","LOOT_ITEM_SELF","LOOT_ITEM_PUSHED_SELF"}) do
            local format=open(_G[name])
            if type(format)=="string" then
                lootFormats[#lootFormats+1]="^"..format:gsub("([%(%)%.%+%-%*%?%[%]%^%$])","%%%1"):gsub("%%s","(.+)"):gsub("%%d","(%%d+)").."$"
            end
        end
    end
    for _,p in ipairs(lootFormats) do
        local link,quantity=message:match(p)
        if link then return link,tonumber(quantity) or 1 end
    end
end

-- Who was defeated. The body is kept, so the figure stays when the corpse is out of sight.
local function defeated(guid,name)
    local info={guid=guid,name=name}
    if guid then
        local _,class,_,race,sex,known=call(GetPlayerInfoByGUID,guid)
        info.class,info.race,info.sex,info.name=class,race,sex,known or name
    end
    return info
end
Tr.defeated=defeated

local on={}
on.PARTY_KILL=function(attacker,target)
    attacker,target=open(attacker),open(target)
    if type(target)~="string" or not target:find("^Player%-") then return end
    if attacker~=call(UnitGUID,"player") and attacker~=call(UnitGUID,"pet") then return end
    Tr.fire("player-kill",defeated(target))
end
on.CHAT_MSG_SYSTEM=function(message)
    message=open(message)
    if type(message)~="string" then return end
    local first,second=winner(message)
    if not first or not ns.WorkspaceProvider.isMe(open(call(UnitName,"player")),first) then return end
    local target=call(UnitName,"target")
    local guid=target and ns.WorkspaceProvider.isMe(open(target),second) and call(UnitGUID,"target") or nil
    Tr.fire("player-kill",defeated(guid,second))
end
on.CHAT_MSG_LOOT=function(message)
    message=open(message)
    if type(message)~="string" then return end
    local link,quantity=looted(message)
    if not link then return end
    local value=Tr.worth(link,quantity)
    if value then return Tr.fire("loot",{link=link,quantity=quantity,value=value,quality=Tr.rarity(link)}) end
    -- the client did not know the item yet: ask once more a moment later
    if C_Timer and C_Timer.After then
        C_Timer.After(1,function() Tr.fire("loot",{link=link,quantity=quantity,value=Tr.worth(link,quantity) or 0,quality=Tr.rarity(link)}) end)
    end
end
on.ENCOUNTER_END=function(_,name,_,_,success)
    if open(success)==1 then Tr.fire("boss-kill",{name=open(name)}) end
end
on.PLAYER_LEVEL_UP=function(level) Tr.fire("level-up",{level=open(level)}) end
on.QUEST_TURNED_IN=function(quest) Tr.fire("quest-done",{quest=open(quest)}) end
on.PLAYER_DEAD=function() Tr.fire("death") end
on.PLAYER_TARGET_CHANGED=function()
    local player=call(UnitExists,"target")==true and call(UnitIsPlayer,"target")==true
        and call(UnitGUID,"target")~=call(UnitGUID,"player")
    if player then
        Tr.targeting=true
        Tr.fire("target",{guid=call(UnitGUID,"target"),name=call(UnitName,"target")})
    elseif Tr.targeting then
        -- lost: the time of losing starts the seconds
        Tr.targeting=false
        local e=Tr.last.target or {}
        Tr.fire("target",{guid=e.guid,name=e.name,lost=true})
    end
end
Tr.on=on
if CreateFrame then
    local frame=CreateFrame("Frame")
    for event in pairs(on) do pcall(frame.RegisterEvent,frame,event) end
    frame:SetScript("OnEvent",function(_,event,...) if on[event] then on[event](...) end end)
end
