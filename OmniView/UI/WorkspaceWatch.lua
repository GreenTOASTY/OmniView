local _,ns=...
-- R4-230d (owner 21.12.2026: warnings also when the element is neither on the workspace nor on the HUD). A rule with
-- "always":true is looked at every two seconds in every workspace of the character, whether its element is on the
-- screen or not. When it starts: its sound, its actions ("do") and, while the element is out of sight, a short
-- message at the top of the screen. Reads only what conditions may read; never does anything in the game.
local S=ns.UI.Standalone
local Watch={EVERY=2,MAX=40,SHOW=6,known={}}
ns.WorkspaceWatch=Watch
local Cn=ns.WorkspaceConditions

local function set(sig)
    local out={}
    for i in tostring(sig or ""):gmatch("%d+") do out[tonumber(i)]=true end
    return out
end
-- Which rules start now? One memory per component for the card, its display on the HUD and the watcher, so a rule
-- that several of them see starts only once. An edited component starts anew. before: what the caller itself knew (rules without "always").
function Watch.started(def,before,sig)
    local now,old=set(sig),set(before)
    local key=def.id or def
    local source=ns.WorkspaceSpec.get(def.id) or false
    local memory=Watch.known[key]
    local first=not memory or memory.source~=source
    if first then memory={source=source}; Watch.known[key]=memory end
    local out={}
    for i,rule in ipairs(def.rules or {}) do
        if rule.always then
            if now[i] and not memory[i] and not first then out[#out+1]=rule end
            memory[i]=now[i]
        elseif now[i] and not old[i] and before~=nil then out[#out+1]=rule end
    end
    return out
end
function Watch.run(rules,owner,def,ctx)
    for _,rule in ipairs(rules) do
        if rule.style.sound then Cn.play(rule.style.sound) end
        if rule["do"] and ns.WorkspaceControls then
            ns.WorkspaceControls.act(owner,{actions=rule["do"]},def,nil,{range=ctx.range,scope=ctx.scope})
        end
    end
end

local function onScreen(item)
    local view=S.views and S.views.workspace
    for _,card in ipairs(view and view.cards or {}) do
        if card.item==item and card:IsVisible() then return true end
    end
    for entry,card in pairs(S.hudRoot and S.hudRoot.cards or {}) do
        if (entry.item==item or entry.link and S.hudLink(entry)==item) and card:IsVisible() then return true end
    end
    return false
end
-- The message: the text of the warning and the title of its element; several stand below each other.
function Watch.notice(def,rule,item)
    if not UIParent then return end
    local f=Watch.frame
    if not f then
        f=CreateFrame("Frame",nil,UIParent)
        f:SetFrameStrata("HIGH")
        f:SetPoint("TOP",UIParent,"TOP",0,-140)
        f:SetSize(420,24)
        f.lines,f.left={},{}
        f:SetScript("OnUpdate",function(self,dt)
            local any=false
            for i,left in pairs(self.left) do
                left=left-(dt or 0)
                self.left[i]=left>0 and left or nil
                local fs=self.lines[i]
                if left>0 then any=true; fs:SetAlpha(math.min(1,left)) else fs:Hide() end
            end
            if not any then self:Hide() end
        end)
        Watch.frame=f
    end
    local at=1
    while f.left[at] and at<5 do at=at+1 end
    local fs=f.lines[at]
    if not fs then
        fs=ns.WorkspaceChrome.text(f,"value","text")
        fs:SetPoint("TOP",f,"TOP",0,-(at-1)*24)
        f.lines[at]=fs
    end
    local colour=rule.style.border or rule.style.text or "#ffd24a"
    fs:SetTextColor(ns.WorkspaceTheme.rgb(colour))
    local title=ns.WorkspaceSpec.titleOf(def,item,ns.Locale.lang()) or ""
    fs:SetText(rule.style.caption and rule.style.caption~="" and rule.style.caption.."  ·  "..title or title)
    fs:SetAlpha(1); fs:Show()
    f.left[at]=Watch.SHOW
    f:Show()
end
-- Every element with such a rule in the workspaces of this character: {item, workspace, def}
function Watch.list()
    local out={}
    for _,v in ipairs(S.visibleWorkspaces()) do
        for _,b in ipairs(S.blocksOf(v.ws)) do
            local item=b.item
            local def=type(item)=="table" and item.ref and ns.WorkspaceSpec.get(item.ref)
            for _,rule in ipairs(def and def.rules or {}) do
                if rule.always then out[#out+1]={item,v.ws,def}; break end
            end
            if #out>=Watch.MAX then return out end
        end
    end
    return out
end
function Watch.look()
    local P=ns.WorkspaceProvider
    if not (P and P.state and P.state.ready) then return end
    for _,e in ipairs(Watch.list()) do
        local item,ws,def=e[1],e[2],e[3]
        if not onScreen(item) then
            def=ns.WorkspaceControls.resolve(def,ws)
            local ctx={workspace=ws,def=def,defs=def.defs}
            local needs=false
            for _,rule in ipairs(def.rules) do needs=needs or rule.always and Cn.needsSelf(rule.when) end
            local r=S.ruleContext(item,ws,def,needs)
            ctx.self,ctx.range,ctx.scope=r.self,r.range,r.scope
            local hits={}
            for i,rule in ipairs(def.rules) do if rule.always and Cn.eval(rule.when,ctx) then hits[#hits+1]=i end end
            local rules=Watch.started(def,nil,table.concat(hits,","))
            Watch.run(rules,ws,def,ctx)
            for _,rule in ipairs(rules) do Watch.notice(def,rule,item) end
        end
    end
end
if CreateFrame then
    local frame,acc=CreateFrame("Frame"),0
    frame:SetScript("OnUpdate",function(_,dt)
        acc=acc+(dt or 0)
        if acc<Watch.EVERY then return end
        acc=0
        Watch.look()
    end)
end
