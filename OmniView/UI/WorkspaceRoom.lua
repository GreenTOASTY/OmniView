local _,ns=...
-- R4-197 (owner 20.12.2026, pictures "Gold per day" and "Damage over time"): no text covers anything or is covered. The
-- charts ask here how much room their texts really need. What does not fit is written shorter (25 340 g instead of
-- 25 340 g 80 s, then 25k g), then in smaller letters, and is left out last; pointing at the bar, row or dot always
-- shows the full value. tests/overlap.lua checks every kind of element in many sizes and both languages.
local R={MIN_FONT=7}
ns.WorkspaceRoom=R
local max,min,floor,abs=math.max,math.min,math.floor,math.abs

function R.width(fs)
    local ask=fs.GetUnboundedStringWidth or fs.GetStringWidth
    local w=ask and ask(fs)
    return type(w)=="number" and w==w and w or 0
end
-- size of the letters of a text
function R.size(fs,usual)
    local size
    if fs.GetFont then local _,s=fs:GetFont(); size=s end
    return type(size)=="number" and size>0 and size or usual or 11
end

-- Amounts in short ------------------------------------------------------------------------------------------
local function brief(v)
    local L=ns.Locale
    local a,sign=abs(v),v<0 and "-" or ""
    for _,step in ipairs({{1e9," Mrd."," bn"},{1e6," Mio."," m"},{1e4,"k","k",1e3}}) do
        if a>=step[1] then
            local n=a/(step[4] or step[1])
            local s=n<100 and string.format("%.1f",floor(n*10)/10):gsub("%.0$","") or L.number(floor(n))
            if L.lang()=="de" and n<100 then s=s:gsub("%.",",") end
            return sign..s..(L.lang()=="de" and step[2] or step[3])
        end
    end
    return nil
end
R.brief=brief
local COIN={{10000,"Gold"},{100,"Silver"},{1,"Copper"}}
local PLAIN={count=true,number=true,xp=true,["xp/h"]=true,["count/h"]=true,["xp/count"]=true,yards=true,["yards/h"]=true}
function R.short(unit,v)
    local S=ns.UI.Standalone
    if type(v)~="number" or v~=v or abs(v)==math.huge then return S.PlainValue(unit,v) end
    local Change=ns.WorkspaceChange
    local style=S.ShownStyle()
    if Change.scale(unit,style) then return S.ScaledValue(unit,v,style,true) end
    if unit=="copper" or unit=="copper/h" or unit=="copper/count" then
        local a=floor(abs(v)+0.5)
        for _,c in ipairs(COIN) do
            if a>=c[1] or c[1]==1 then
                local n=floor(a/c[1])
                return (v<0 and "-" or "")..(brief(n) or ns.Locale.number(n)).."|TInterface\\MoneyFrame\\UI-"..c[2].."Icon:0:0:2:0|t"..(unit=="copper/h" and " /h" or "")
            end
        end
    end
    if unit=="seconds" then
        local a=abs(v)
        for _,c in ipairs({{86400,"d"},{3600,"h"},{60,"min"}}) do
            if a>=c[1] then return (v<0 and "-" or "")..ns.Locale.number(floor(a/c[1])).." "..c[2] end
        end
    end
    local b=(PLAIN[unit] or unit==nil) and brief(v)
    return b and b..(unit and unit:find("/h",1,true) and " /h" or "") or S.PlainValue(unit,v)
end

-- Values on the bars ------------------------------------------------------------------------------------------
-- list: {fs, x=middle of the bar, top=height of the bar, w=width, value, full=text}; from, to: the plot sideways.
-- The highest bars come first; a value that would touch another value or a neighbouring bar is left out.
function R.tags(list,from,to,unit,base)
    local order={}
    for i,t in ipairs(list) do order[i]=t end
    table.sort(order,function(a,b) if a.top~=b.top then return a.top>b.top end return a.x<b.x end)
    local function place(short)
        local used,missing={},0
        for _,t in ipairs(order) do
            t.fs:SetText(short and R.short(unit,t.value) or t.full)
            local w=R.width(t.fs)
            local left=max(from,min(to-w,t.x-w/2))
            local high=R.size(t.fs,11)
            local ok=left+w<=to+0.5
            for _,o in ipairs(used) do if left<o[2]+3 and left+w>o[1]-3 and t.top<o[4]+1 and t.top+high>o[3]-1 then ok=false end end
            for _,b in ipairs(list) do
                if ok and b~=t and b.top>t.top+1 and left<b.x+b.w/2+1 and left+w>b.x-b.w/2-1 then ok=false end
            end
            t.at=ok and left+w/2-t.x or nil
            if ok then used[#used+1]={left,left+w,t.top,t.top+high} else missing=missing+1 end
        end
        return missing
    end
    if place(false)>0 then place(true) end
    for _,t in ipairs(list) do
        t.fs:ClearAllPoints()
        if t.at then t.fs:SetPoint("BOTTOM",t.bar,"TOP",t.at,1) else t.fs:SetText("") end
    end
    for _,t in ipairs(base or {}) do t:SetText("") end
end

-- First, middle and last text below a chart -----------------------------------------------------------------------
function R.axis(card)
    local axis=rawget(card.box,"axis")
    local parts=rawget(card,"resolvedParts")
    if not (axis and parts and parts.axis) then return end
    local w=parts.axis.w
    local function free(id,fs)
        local e=parts[id]
        if e and (e.own or e.hide) then return nil end
        return (fs:GetText() or "")~="" and fs or nil
    end
    local a,m,b=free("axisFirst",card.first),free("axisTop",card.top),free("axisLast",card.last)
    local function seat(fs,point,x,width,align)
        fs:SetWordWrap(false); fs:ClearAllPoints(); fs:SetPoint(point,axis,point,x,0)
        fs:SetWidth(width and max(1,width) or 0); fs:SetJustifyH(align)
    end
    local aw,bw=a and R.width(a) or 0,b and R.width(b) or 0
    local gap=8
    local room=w-(a and b and gap or 0)
    if aw+bw>room then
        -- both ends get their share; the shorter one keeps all its letters
        local half=room/2
        if aw<half then bw=room-aw elseif bw<half then aw=room-bw else aw,bw=half,half end
    end
    if a then seat(a,"BOTTOMLEFT",0,aw+1,"LEFT") end
    if b then seat(b,"BOTTOMRIGHT",0,bw+1,"RIGHT") end
    if m then
        local from,to=a and aw+gap or 0,w-(b and bw+gap or 0)
        local mw=R.width(m)
        if to-from<min(mw,28) then m:Hide(); m.noRoom=true
        else
            local width=min(mw,to-from)
            local x=max(from,min(to-width,(w-width)/2))
            seat(m,"BOTTOMLEFT",x,width+1,"CENTER")
            if rawget(m,"noRoom") then m.noRoom=nil; m:Show() end
        end
    end
end

-- Two columns "name | value" in a room of w: widths of both, and whether the value has to be short ------------------
-- fill(short) writes the values and returns the width of the widest; shrink(size) sets their letters.
function R.pair(w,fill,gap,least)
    local need=fill(false)
    local short=false
    if need>w*0.6 then short=true; need=fill(true) end
    local value=min(w,need+1)
    local name=w-value-gap
    if name<(least or 18) then name=0 end
    return name,value,short
end
-- letters smaller until the text fits (never below MIN_FONT)
function R.shrink(fs,w,font)
    local need=R.width(fs)
    if need<=w or need<=0 or not fs.SetFont then return end
    local size=R.size(fs,12)
    fs:SetFont(font or ns.WorkspaceChrome.FONT_TEXT,max(R.MIN_FONT,floor(size*w/need)),"")
    fs.partSized=true
end

-- Writing on a map: list of {text, x, y=middle} by importance; what would cover an earlier one turns invisible --------
function R.clear(list)
    local used={}
    for _,e in ipairs(list) do
        local fs=e[1]
        local w,h=R.width(fs),R.size(fs,11)
        local x0,x1,y0,y1=e[2]-w/2,e[2]+w/2,e[3]-h/2,e[3]+h/2
        local ok=true
        for _,o in ipairs(used) do if x0<o[2]+2 and x1>o[1]-2 and y0<o[4] and y1>o[3] then ok=false; break end end
        if ok then used[#used+1]={x0,x1,y0,y1} end
        if fs.SetAlpha then fs:SetAlpha(ok and 1 or 0) end
    end
end
