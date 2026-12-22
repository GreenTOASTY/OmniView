local _,ns=...
-- R4-199 (owner 20.12.2026): undo and redo for everything a player does to the displays. Workspaces, pages, elements, own
-- components and HUD displays all live in one saved tree (Spec.savedState()). Instead of teaching every single action how
-- to undo itself, the tree is compared with its last known state after each change; what differs is one step. So no way of
-- changing something can be forgotten, now or later. Unchanged branches are shared between the steps, a step costs only
-- what it changed. The steps live in memory until the next /reload; recorded data is not part of the tree.
local S=ns.UI.Standalone
local U={MAX=50,WAIT=0.2,undo={},redo={}}
ns.WorkspaceUndo=U
local function T(key,...) return ns.Locale.get(key,...) end

for lang,list in pairs({
    de={UNDO="Rückgängig",REDO="Wiederholen",UNDO_DONE="Rückgängig gemacht.",REDO_DONE="Wiederhergestellt.",
        TIP_UNDO="Nimmt die letzte Änderung an deinen Anzeigen zurück, bis zu 50 Schritte. Aufgezeichnete Daten bleiben unberührt.",
        TIP_REDO="Stellt die zuletzt zurückgenommene Änderung wieder her."},
    en={UNDO="Undo",REDO="Redo",UNDO_DONE="Undone.",REDO_DONE="Restored.",
        TIP_UNDO="Takes back the last change to your displays, up to 50 steps. Recorded data is never touched.",
        TIP_REDO="Brings back the change you undid last."},
}) do for key,text in pairs(list) do ns.Locale.TEXT[lang][key]=text end end

-- What is looked at or operated, not designed: such a change is no step, and undoing a step leaves it as it is.
local QUIET={
    root={active=true,next=true,nextUid=true,look=true},
    workspace={page=true,range=true,scope=true,scopeActor=true,where=true,select=true,controls=true},
    item={uid=true,canvasState=true,sortBy=true},
    hud={controls=true},
}
-- what lies below a key of a table of this kind
local function below(kind,key)
    if kind=="root" then return key=="workspaces" and "workspaces" or key=="hud" and "huds" or nil end
    if kind=="workspaces" then return "workspace" end
    if kind=="workspace" then return key=="items" and "items" or key=="pages" and "pages" or nil end
    if kind=="pages" then return "page" end
    if kind=="page" then return key=="items" and "items" or nil end
    if kind=="items" then return "item" end
    if kind=="huds" then return "hud" end
    if kind=="hud" then return key=="item" and "item" or nil end
end

-- The state `now` as a tree of its own that shares every unchanged branch with `old`. loud: something designed differs.
local function share(now,old,kind,memo,out)
    if type(now)~="table" then return now end
    if memo[now] then return memo[now] end
    local quiet=QUIET[kind]
    local same,fresh=type(old)=="table",{}
    for key,value in pairs(now) do
        local before
        if type(old)=="table" then before=old[key] end
        local loud=out.loud
        local v=share(value,before,below(kind,key),memo,out)
        fresh[key]=v
        if v~=before then
            same=false
            if quiet and quiet[key] then out.loud=loud elseif type(v)~="table" or type(before)~="table" then out.loud=true end
        end
    end
    if type(old)=="table" then
        for key in pairs(old) do
            if now[key]==nil then
                same=false
                if not (quiet and quiet[key]) then out.loud=true end
            end
        end
    end
    local result=same and old or fresh
    memo[now]=result
    return result
end
local function take(old)
    if S.SyncHUD then S.SyncHUD() end
    local out={loud=false}
    return share(ns.WorkspaceSpec.savedState(),old,"root",{},out),out.loud
end

-- number and kind of lines per piece: ticks belong to these lines
local function lines(root,item)
    local entry=type(root.library)=="table" and root.library[item.ref]
    local def=type(entry)=="table" and entry.def
    local out={}
    for i,p in ipairs(type(def)=="table" and type(def.canvas)=="table" and def.canvas.items or {}) do
        out[i]=tostring(p.type)..":"..(type(p.rows)=="table" and #p.rows or 0)
    end
    return table.concat(out," ")
end
-- Writes the kept state back into the living tables. A workspace, element or display keeps its table, so open
-- windows and frames go on belonging to it.
local function restore(root,target)
    local before=U.now
    local done={}
    local function copy(v)
        if type(v)~="table" then return v end
        local out={}
        for key,x in pairs(v) do out[key]=copy(x) end
        return out
    end
    local function name(kind,v)
        if type(v)~="table" then return nil end
        if kind=="workspaces" then return v.id end
        if kind=="items" then return v.uid end
        if kind=="huds" then return type(v.link)=="table" and v.link.uid or nil end
    end
    local function write(live,want,kind)
        if done[want] then return done[want] end
        if not kind then return copy(want) end
        live=type(live)=="table" and live or nil
        local out=live or {}
        done[want]=out
        local quiet=QUIET[kind] or {}
        local keep={}
        if live then for key in pairs(quiet) do keep[key]=live[key] end end
        if kind=="item" and live and lines(before,live)~=lines(target,want) then keep.canvasState=copy(want.canvasState) end
        local known={}
        for _,v in ipairs(out) do local id=name(kind,v); if id then known[id]=v end end
        local fresh={}
        for key,v in pairs(want) do
            if not (live and quiet[key]) then
                local sub=below(kind,key)
                if sub and type(v)=="table" then
                    local id=name(kind,v)
                    fresh[key]=write(id and known[id] or not id and out[key] or nil,v,sub)
                else fresh[key]=copy(v) end
            end
        end
        for key in pairs(out) do out[key]=nil end
        for key,v in pairs(fresh) do out[key]=v end
        for key,v in pairs(keep) do out[key]=v end
        return out
    end
    write(root,target,"root")
end

local function painted()
    local view=S.views and S.views.workspace
    if view and rawget(view,"undoButton") then
        for _,e in ipairs({{view.undoButton,U.undo},{view.redoButton,U.redo}}) do
            e[1]:SetEnabled(#e[2]>0)
            e[1].glyph:SetColor(#e[2]>0 and "text" or "disabled")
        end
    end
end
function U.clear() U.undo,U.redo,U.now={},{},nil; painted() end
-- Looks for a change since the last look. Returns true when it became a step.
function U.check()
    U.due=nil
    if not U.now then U.now=take(nil); painted(); return false end
    local now,loud=take(U.now)
    local moved=U.moved
    U.moved=nil
    if now==U.now then return false end
    if loud and not moved then
        U.undo[#U.undo+1]=U.now
        if #U.undo>U.MAX then table.remove(U.undo,1) end
        U.redo={}
    end
    U.now=now
    painted()
    return loud and not moved
end
local function held() return type(IsMouseButtonDown)=="function" and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")) end
-- something may have changed: looked at shortly after, and never while a mouse button is held (one drag = one step)
function U.touch() if U.now then U.due=U.WAIT end end
function U.tick(dt)
    if not U.due or held() then return end
    U.due=U.due-(dt or 0)
    if U.due<=0 then U.check() end
end

local function redraw(target)
    local view=S.views and S.views.workspace
    local state=ns.WorkspaceSpec.savedState()
    -- show the place that changed
    for _,ws in ipairs(target.workspaces or {}) do
        local same=false
        for _,old in ipairs(U.now.workspaces or {}) do if old==ws then same=true end end
        if not same then
            for _,v in ipairs(S.visibleWorkspaces()) do
                if v.ws.id==ws.id then
                    local here
                    for _,old in ipairs(U.now.workspaces or {}) do if old.id==ws.id then here=old end end
                    state.active=ws.id
                    for i,page in ipairs(here and type(ws.pages)=="table" and ws.pages or {}) do
                        if (type(here.pages)=="table" and here.pages[i] or nil)~=page and #here.pages==#ws.pages then v.ws.page=i; break end
                    end
                end
            end
            break
        end
    end
    local w=S.activeWorkspace()
    local count=type(w.pages)=="table" and #w.pages or 1
    if type(w.page)=="number" and w.page>count then w.page=nil end
    local shown=view and rawget(view,"partCard")
    local item=shown and rawget(shown,"item")
    if view then view.partCard=nil end
    if S.ClosePopup then S.ClosePopup() end
    S.RefreshTabs()
    if S.RefreshBoard then S.RefreshBoard() end
    -- the element that was open stays open
    if item then
        for _,card in ipairs(view.cards) do if rawget(card,"item")==item then S.EditParts(card); break end end
    end
    if S.RefreshHUD then S.RefreshHUD() end
    if S.RefreshLibrary then S.RefreshLibrary() end
end
local function step(from,to,word)
    U.check()
    local target=table.remove(from)
    if not target then painted(); return false end
    to[#to+1]=U.now
    local kept=U.now
    restore(ns.WorkspaceSpec.savedState(),target)
    redraw(target)
    U.now=kept
    U.now=take(target)
    U.due=nil
    painted()
    if S.SetFooter then S.SetFooter(T(word)) end
    return true
end
function U.back() U.check(); return step(U.undo,U.redo,"UNDO_DONE") end
function U.forward() U.check(); return step(U.redo,U.undo,"REDO_DONE") end

-- The two buttons stand in the toolbar while the workspace is edited.
function U.buttons(view,bar)
    local Theme=ns.Theme
    local function button(kind,run,word)
        local b=Theme.CreateButton(bar,"",28,22,"default",run)
        b.glyph=ns.WorkspaceChrome.glyph(b,kind,16)
        b.glyph:SetPoint("CENTER")
        Theme.SetTip(b,function() return T(word).."\n"..T("TIP_"..word) end)
        return b
    end
    view.undoButton=button("undo",U.back,"UNDO")
    view.redoButton=button("redo",U.forward,"REDO")
    view.redoButton:SetPoint("RIGHT",view.pageButton,"LEFT",-10,0)
    view.undoButton:SetPoint("RIGHT",view.redoButton,"LEFT",-4,0)
    view.undoButton:Hide(); view.redoButton:Hide()
    view.undoTicker=CreateFrame("Frame",nil,view)
    view.undoTicker:SetScript("OnUpdate",function(_,dt) U.tick(dt) end)
    painted()
end
function U.show(view,on)
    if not rawget(view,"undoButton") then return end
    view.undoButton:SetShown(on); view.redoButton:SetShown(on)
    if on then
        if not U.now then U.check() else U.touch() end
        painted()
    end
end
-- changing the page or the workspace only looks at another place; first visits also complete its arrangement
for _,key in ipairs({"SelectPage","selectWorkspace"}) do
    local go=S[key]
    if go then
        S[key]=function(...)
            if U.now and U.due then U.check() end
            if U.now then U.moved=true end
            local a,b=go(...)
            U.touch()
            return a,b
        end
    end
end
for _,key in ipairs({"RefreshBoard","RefreshHUD"}) do
    local go=S[key]
    if go then S[key]=function(...) U.touch(); return go(...) end end
end
