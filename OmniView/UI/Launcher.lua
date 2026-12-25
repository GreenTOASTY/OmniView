local _,ns=...
-- R4-27: ways to open OmniView: the chat commands /omniview and /ov and a button at the minimap edge.
-- The button can be dragged around the minimap; its angle (degrees) and visibility are kept per
-- character in OmniViewDBChar.minimapButtonAngle and .minimapIconVisible.
local Launcher={DEFAULT_ANGLE=225}
ns.UI=ns.UI or {}
ns.UI.Launcher=Launcher

local function T(key,...) return ns.Locale.get(key,...) end
local function say(text)
    if text and DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff5fc7d1OmniView:|r "..tostring(text)) end
end
local function charDB()
    OmniViewDBChar=type(OmniViewDBChar)=="table" and OmniViewDBChar or {}
    return OmniViewDBChar
end

function Launcher.Open()
    local S=ns.UI.Standalone
    if S then S.Toggle() end
end

-- position on the minimap edge for an angle; square minimaps put the button on the square's edge
function Launcher.Offset(angle,radius,square)
    local a=math.rad(tonumber(angle) or Launcher.DEFAULT_ANGLE)
    local x,y=math.cos(a),math.sin(a)
    if square then
        local m=math.max(math.abs(x),math.abs(y))
        x,y=x/m,y/m
    end
    return x*radius,y*radius
end

local function squareMinimap()
    local ok,shape=pcall(GetMinimapShape or function() return "ROUND" end)
    return ok and shape=="SQUARE"
end

function Launcher.Place(angle)
    local b=Launcher.button
    if not (b and Minimap) then return end
    local radius=(Minimap:GetWidth() or 140)/2+8
    local x,y=Launcher.Offset(angle,radius,squareMinimap())
    b:ClearAllPoints()
    b:SetPoint("CENTER",Minimap,"CENTER",x,y)
end

local function cursorAngle()
    local mx,my=Minimap:GetCenter()
    local cx,cy=GetCursorPosition()
    local scale=Minimap:GetEffectiveScale() or 1
    return math.deg(math.atan2(cy/scale-my,cx/scale-mx))%360
end

function Launcher.Build()
    if Launcher.button or not Minimap then return Launcher.button end
    local b=CreateFrame("Button","OmniViewMinimapButton",Minimap)
    b:SetSize(31,31); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp"); b:RegisterForDrag("LeftButton")
    local icon=b:CreateTexture(nil,"BACKGROUND")
    icon:SetSize(20,20); icon:SetPoint("CENTER",0,1)
    icon:SetTexture(ns.Theme.MEDIA.."MinimapIcon")
    local ring=b:CreateTexture(nil,"OVERLAY")
    ring:SetSize(53,53); ring:SetPoint("TOPLEFT")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    b:SetScript("OnClick",function() Launcher.Open() end)
    b:SetScript("OnDragStart",function(self)
        self:SetScript("OnUpdate",function() Launcher.Place(cursorAngle()) end)
    end)
    b:SetScript("OnDragStop",function(self)
        self:SetScript("OnUpdate",nil)
        charDB().minimapButtonAngle=cursorAngle()
        Launcher.Place(charDB().minimapButtonAngle)
    end)
    b:SetScript("OnEnter",function(self)
        ns.Theme.AnchorTooltip(self)
        GameTooltip:SetText("OmniView")
        GameTooltip:AddLine(T("LAUNCH_TIP"),1,1,1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    Launcher.button=b
    return b
end

function Launcher.SetShown(shown)
    charDB().minimapIconVisible=shown~=false
    local b=Launcher.Build()
    if b then b:SetShown(shown~=false) end
end

function Launcher.Login()
    local db=charDB()
    local b=Launcher.Build()
    if not b then return end
    Launcher.Place(db.minimapButtonAngle or Launcher.DEFAULT_ANGLE)
    b:SetShown(db.minimapIconVisible~=false)
end

-- /omniview [help|report <text>|journal|pack on|pack off|combatlog <on|off|...>|button]
function Launcher.Command(message)
    local raw=tostring(message or ""):match("^%s*(.-)%s*$")
    local verb,rest=raw:lower():match("^(%S*)%s*(.-)$")
    if verb=="" then Launcher.Open()
    elseif verb=="help" then
        local S=ns.UI.Standalone
        if S then S.Show("help") end
    elseif verb=="report" and ns.Diag then
        say(ns.Diag.queuedText(ns.Diag.queueReport(raw:match("^%S+%s*(.-)$"))))
    elseif verb=="journal" and ns.ReloadedJournal then say(ns.ReloadedJournal:Summary())
    elseif verb=="pack" and (rest=="on" or rest=="off") and ns.JournalPacking then say(ns.JournalPacking.command(rest=="on"))
    elseif verb=="combatlog" and ns.CombatLogConsent then ns.CombatLogConsent.command(rest)
    elseif verb=="button" then Launcher.SetShown(charDB().minimapIconVisible==false)
    else say(T("LAUNCH_USAGE")) end
end

SLASH_OMNIVIEW1="/omniview"
SLASH_OMNIVIEW2="/ov"
-- Only add the own entry, never assign the client's table itself: every macro line like /tm reads that name, and once
-- an add-on has written it the client blocks SetRaidTarget() and blames the add-on (reports of 21. and 25.12.2026).
if type(SlashCmdList)=="table" then SlashCmdList.OMNIVIEW=Launcher.Command end
