local _, ns = ...
local E, journal = ns.Economy, ns.ReloadedJournal
local int, read, txt = E.int, E.read, E.text
E.type("interaction", {"kind:text","state:text","parent:ref?","map:int?","zone:text?","x:number?","y:number?"})
E.type("receipt", {"kind:text","context:ref?","basis:ref?","item:text?","itemID:int?","quantity:int?",
    "amount:int?","stack:int?","extended:bool?","counterparty:ref?","slot:int?","guild:bool?","quest:int?"})
E.type("item", {"parent:ref","side:text","slot:int","link:text?","itemID:int?","quantity:int?"})
E.type("auction", {"state:text","context:ref?","auctionID:int?","itemID:int?","link:text?","quantity:int?",
    "bid:int?","buyout:int?","unitPrice:int?","depositQuote:int?","duration:int?","status:int?","band:int?","seconds:int?"})
E.type("mail", {"state:text","context:ref","basis:ref?","slot:int?","attachment:int?","counterparty:ref?",
    "amount:int?","cod:int?","postage:int?","returned:bool?","attachments:int?","days:number?","itemsComplete:bool?"})
-- R4-261: a type of its own, because the fields of a type that is already saved must never change
E.type("mailorigin", {"mail:ref","system:bool","notice:text?","itemName:text?"})
E.type("invoice", {"mail:ref","role:text","bid:int?","buyout:int?","deposit:int?","commission:int?","quantity:int?","itemName:text?"})
E.type("trade", {"state:text","context:ref","offer:ref?","outgoing:int?","incoming:int?","ownAccepted:int?",
    "theirAccepted:int?","counterparty:ref?"})

function E.open(kind)
    if E.contexts[kind] then return E.contexts[kind] end
    local map=int(read(C_Map and C_Map.GetBestMapForUnit,"player"))
    local pos=map and E.table(read(C_Map.GetPlayerMapPosition,map,"player"))
    local x,y=read(pos and pos.GetXY,pos)
    local function coordinate(n)
        if (type(issecretvalue)~="function" or not issecretvalue(n)) and type(n)=="number"
            and n>=0 and n<=1 then return n end
    end
    local id = E.emit("interaction",{kind=kind,state="open",map=map,zone=txt(read(GetZoneText)),
        x=coordinate(x),y=coordinate(y)})
    E.contexts[kind] = id
    return id
end

function E.close(kind)
    local ref = E.contexts[kind]
    if ref then E.emit("interaction",{kind=kind,state="close",parent=ref}) end
    E.contexts[kind] = nil
end

-- Cache keys contain only reviewed scalar fields. Length prefixes preserve boundaries.
function E.key(fields, order)
    local values = {}
    for i, name in ipairs(order) do
        local v = fields[name]
        local s = v == nil and "" or type(v) .. tostring(v)
        values[i] = #s .. ":" .. s
    end
    return table.concat(values)
end

function E.link(raw)
    local s = txt(raw)
    if s and (s:find("|Hitem:",1,true) or s:match("^item:%d+")) then return s end
end

function E.own(name)
    name = txt(name)
    if not name or name == "" or not journal.alias then return end
    local mine = journal.alias[journal.actor]
    if not mine or not mine.region or not mine.realm then return end
    local found
    for actor, who in pairs(journal.alias) do
        if who.guid and who.name and who.realm and who.region == mine.region then
            local qualified = who.name .. "-" .. who.realm:gsub("%s","")
            if name == qualified or (name == who.name and mine.realm == who.realm) then
                if found then return end
                found = actor
            end
        end
    end
    return found
end

-- Only observe ordinary calls made by the player. Never replace or invoke an action.
local installed = {}
function E.hook(context, owner, name, callback)
    if installed[name] then return end
    local ok = false
    if type(hooksecurefunc) == "function" and type(owner[name]) == "function" then
        local function observe(...)
            if journal.active and journal.inWorld and (not context or E.contexts[context]) and not journal.loggingOut then
                if not pcall(callback, ...) then E.emit("diagnostic",{source=name,reason="observer-error"}) end
            end
        end
        if owner == _G then ok = pcall(hooksecurefunc,name,observe)
        else ok = pcall(hooksecurefunc,owner,name,observe) end
    end
    installed[name] = true
    if not ok then E.emit("diagnostic",{source=name,reason="hook-unavailable"}) end
end

-- One pending scan per open interaction. A changed list supersedes incomplete work.
function E.scan(kind, count, visit, done)
    local ctx = E.contexts[kind]
    E.scans = E.scans or {}
    local ticket = {}
    E.scans[kind] = ticket
    if not ctx or not count then return end
    local index = 1
    local function step()
        if E.scans[kind] ~= ticket or E.contexts[kind] ~= ctx or not journal.active or not journal.inWorld then return end
        local last = math.min(count,index+3)
        while index <= last do
            visit(index)
            index = index + 1
        end
        if index <= count and C_Timer and type(C_Timer.After) == "function" then
            C_Timer.After(0, function()
                if not pcall(step) then E.emit("diagnostic",{source=kind,reason="scan-error"}) end
            end)
        elseif index <= count then
            E.emit("diagnostic",{source=kind,reason="timer-unavailable"})
        elseif done then done() end
    end
    step()
end

E.on("PLAYER_LEAVING_WORLD", function()
    for _, kind in ipairs({"merchant","auction","mail","trade","loot","trainer","taxi"}) do E.close(kind) end
end)
local coins={}
local function lootOpened()
    if E.contexts.loot then return end
    local ctx=E.open("loot")
    coins={}
    local count=int(read(GetNumLootItems))
    local coin=int(Enum and Enum.LootSlotType and Enum.LootSlotType.Money) or int(LOOT_SLOT_MONEY)
    if not coin or not count or count>128 then return end
    for slot=1,count do
        if int(read(GetLootSlotType,slot))==coin then
            coins[slot]=E.emit("receipt",{kind="loot-coin-visible",slot=slot,context=ctx})
        end
    end
end
-- Fast looting can empty the window before LOOT_OPENED; the context opens at the first signal.
E.on("LOOT_READY",lootOpened)
E.on("LOOT_OPENED",lootOpened)
E.on("LOOT_SLOT_CLEARED",function(index)
    local slot=int(index)
    if slot and coins[slot] and E.contexts.loot then
        E.emit("receipt",{kind="loot-coin-cleared",slot=slot,context=E.contexts.loot,basis=coins[slot]})
        coins[slot]=nil
    end
end)
E.on("LOOT_CLOSED",function() E.close("loot") end)
-- Own money loot from the client's system message. Fast looting takes coins before the loot
-- window opens, so this line is often the only receipt. Self formats only (own loot, own share).
local moneyFormats
local function copperOf(text)
    local total,found=0,false
    for _,spec in ipairs({{"GOLD_AMOUNT",10000},{"SILVER_AMOUNT",100},{"COPPER_AMOUNT",1}}) do
        local f=_G[spec[1]]
        if type(f)=="string" and not E.restricted(f) then
            local p=f:gsub("([%(%)%.%+%-%*%?%[%]%^%$])","%%%1"):gsub("%%d","(%%d+)")
            local n=text:match(p)
            if n then total,found=total+tonumber(n)*spec[2],true end
        end
    end
    return found and total or nil
end
E.on("CHAT_MSG_MONEY",function(message)
    message=txt(message)
    if not message then return end
    if not moneyFormats then
        moneyFormats={}
        for _,spec in ipairs({{"YOU_LOOT_MONEY","loot-money-message"},{"LOOT_MONEY_SPLIT","loot-money-share"},
                {"YOU_LOOT_MONEY_GUILD","loot-money-message"},{"LOOT_MONEY_SPLIT_GUILD","loot-money-share"}}) do
            local f=_G[spec[1]]
            if type(f)=="string" and not E.restricted(f) then
                local p=f:gsub("([%(%)%.%+%-%*%?%[%]%^%$])","%%%1"):gsub("%%s","(.+)"):gsub("%%d","(%%d+)")
                moneyFormats[#moneyFormats+1]={pattern="^"..p.."$",kind=spec[2]}
            end
        end
    end
    for _,m in ipairs(moneyFormats) do
        local money=message:match(m.pattern)
        if money then
            local amount=copperOf(money)
            if amount then E.emit("receipt",{kind=m.kind,amount=int(amount),context=E.contexts.loot}) end
            return
        end
    end
end)
E.on("QUEST_TURNED_IN",function(id, _, money)
    E.emit("receipt",{kind="quest-reward",quest=int(id),amount=int(money)})
end)

-- R4-269: money that leaves through no window above. Only the call the player made is noted, with the price the client
-- shows for it; without them such an expense had no cause at all.
local wipeCost
E.on("CONFIRM_TALENT_WIPE",function(cost) wipeCost=int(cost) end)
E.on("OMNIVIEW_SESSION_STARTED",function()
    local stable,bank=C_StableInfo,C_Bank
    for _,spec in ipairs({
        {"service-talents",_G,"ConfirmTalentWipe",function() return wipeCost end},
        {"service-bankslot",_G,"PurchaseSlot",function() return read(GetBankSlotCost,read(GetNumBankSlots)) end},
        {"service-bankslot",bank,"PurchaseBankTab",function(kind)
            local tab=E.table(read(bank.FetchNextPurchasableBankTabData,kind))
            return tab and tab.tabCost
        end},
        {"service-stable",stable,"BuyStableSlot",function() return read(stable.GetNextStableSlotCost) end},
        {"service-charter",_G,"BuyGuildCharter",function() return read(GetGuildCharterCost) end},
        {"service-guildtab",_G,"BuyGuildBankTab",function() return read(GetGuildBankTabCost) end},
        {"guildbank-deposit",_G,"DepositGuildBankMoney",function(amount) return amount end},
        {"guildbank-withdraw",_G,"WithdrawGuildBankMoney",function(amount) return amount end},
    }) do
        local kind,owner,name,price=spec[1],spec[2],spec[3],spec[4]
        if type(owner)=="table" and type(owner[name])=="function" then
            E.hook(nil,owner,name,function(...)
                local amount=int(price(...))
                if amount and amount>0 then E.emit("receipt",{kind=kind,amount=amount}) end
            end)
        end
    end
end)

local buybacks, repairQuote
local function readBuybacks(initial)
    local ctx = E.contexts.merchant
    if not ctx then return end
    repairQuote = int(read(GetRepairAllCost))
    local n = int(read(GetNumBuybackItems))
    if not n or n > 12 then return end
    local current = {}
    for slot=1,n do
        local _, _, price, quantity = read(GetBuybackItemInfo,slot)
        local link = E.link(read(GetBuybackItemLink,slot))
        if not link or not int(price) or not int(quantity) then
            buybacks = nil
            return
        end
        local entry = {item=link,amount=price,quantity=quantity,slot=slot}
        local key = E.key(entry,{"item","amount","quantity"})
        entry.key = key
        current[slot] = entry
    end
    local lookup = {}
    for _, entry in ipairs(buybacks or {}) do lookup[entry.key] = (lookup[entry.key] or 0)+1 end
    for _, entry in ipairs(current) do
        if (lookup[entry.key] or 0) > 0 then lookup[entry.key] = lookup[entry.key]-1
        elseif buybacks and not initial then
            E.emit("receipt",{kind="vendor-buyback-added",context=ctx,item=entry.item,
                amount=entry.amount,quantity=entry.quantity,slot=entry.slot})
        end
    end
    buybacks = current
end

E.on("MERCHANT_SHOW",function()
    E.open("merchant")
    readBuybacks(true)
    E.hook("merchant",_G,"BuyMerchantItem",function(index, quantity)
        local slot = int(index)
        if not slot then return end
        if (not issecretvalue or not issecretvalue(quantity)) and quantity==nil then quantity=1 end
        local info = E.table(read(C_MerchantFrame and C_MerchantFrame.GetItemInfo,slot)) or {}
        E.emit("receipt",{kind="vendor-purchase-request",context=E.contexts.merchant,slot=slot,
            quantity=int(quantity),item=E.link(read(GetMerchantItemLink,slot)),amount=int(info.price),
            stack=int(info.stackCount),extended=E.bool(info.hasExtendedCost)})
    end)
    E.hook("merchant",_G,"BuybackItem",function(index)
        local item = buybacks and buybacks[int(index)]
        E.emit("receipt",{kind="vendor-buyback-request",context=E.contexts.merchant,slot=int(index),
            amount=item and item.amount,item=item and item.item,quantity=item and item.quantity})
    end)
    E.hook("merchant",_G,"RepairAllItems",function(guild)
        E.emit("receipt",{kind="repair-request",amount=repairQuote,guild=E.bool(guild),context=E.contexts.merchant})
    end)
end)
E.on("MERCHANT_UPDATE",function() readBuybacks(false) end)
E.on("MERCHANT_CLOSED",function() E.close("merchant"); buybacks,repairQuote=nil,nil end)

local owned = {}
local signature = {"auctionID","status","link","itemID","quantity","bid","buyout","band"}
local function scanOwned()
    local api = C_AuctionHouse
    if not api or not E.contexts.auction then return end
    local seen, valid = {}, true
    E.scan("auction", int(read(api.GetNumOwnedAuctions)), function(i)
        local row = E.table(read(api.GetOwnedAuctionInfo,i))
        local id = row and int(row.auctionID)
        if not id or id==0 then valid=false; return end
        seen[id] = true
        local item = E.table(row.itemKey)
        local fields = {state="owned",context=E.contexts.auction,auctionID=id,link=E.link(row.itemLink),
            itemID=item and int(item.itemID),quantity=int(row.quantity),status=int(row.status),
            bid=int(row.bidAmount),buyout=int(row.buyoutAmount),band=int(row.timeLeft),seconds=int(row.timeLeftSeconds)}
        local key = E.key(fields,signature)
        if owned[id] ~= key and E.emit("auction",fields) then owned[id]=key end
    end,function()
        if not valid or E.bool(read(api.HasFullOwnedAuctionResults)) ~= true then return end
        for id in pairs(owned) do
            if not seen[id] then
                E.emit("auction",{state="absent-from-complete-list",auctionID=id,context=E.contexts.auction})
                owned[id]=nil
            end
        end
    end)
end
E.on("AUCTION_HOUSE_SHOW",function()
    E.open("auction")
    owned = {}
    local api = C_AuctionHouse
    if api then
        for _, name in ipairs({"PostItem","PostCommodity"}) do
            local commodity = name == "PostCommodity"
            E.hook("auction",api,name,function(location, duration, quantity, bid, buyout)
                location = E.table(location)
                duration,quantity = int(duration),int(quantity)
                if not location or not duration or not quantity then return end
                local id = int(read(C_Item and C_Item.GetItemID,location))
                local cost
                if commodity and id then cost=int(read(api.CalculateCommodityDeposit,id,duration,quantity))
                elseif not commodity then cost=int(read(api.CalculateItemDeposit,location,duration,quantity)) end
                E.emit("auction",{state="post-request",context=E.contexts.auction,itemID=id,
                    link=E.link(read(C_Item and C_Item.GetItemLink,location)),duration=duration,quantity=quantity,
                    bid=not commodity and int(bid) or nil,buyout=int(buyout),unitPrice=commodity and int(bid) or nil,
                    depositQuote=cost})
            end)
        end
        E.hook("auction",api,"PlaceBid",function(id, amount)
            E.emit("auction",{state="bid-request",auctionID=int(id),bid=int(amount),context=E.contexts.auction})
        end)
        -- P5.35 (L3) Commodity purchases: the player's own start and confirmation, the quote comes as an event.
        for name, state in pairs({StartCommoditiesPurchase="commodity-purchase-start",
                ConfirmCommoditiesPurchase="commodity-purchase-request"}) do
            local lifecycle = state
            E.hook("auction",api,name,function(id, quantity)
                E.emit("auction",{state=lifecycle,itemID=int(id),quantity=int(quantity),context=E.contexts.auction})
            end)
        end
    end
    -- Older auction window: the player's own bid or buyout on a listed row.
    if type(PlaceAuctionBid) == "function" then
        E.hook("auction",_G,"PlaceAuctionBid",function(list, index, bid)
            local link = E.link(read(GetAuctionItemLink,list,index))
            local _,_,count = read(GetAuctionItemInfo,list,index)
            E.emit("auction",{state="bid-request",bid=int(bid),link=link,quantity=int(count),
                itemID=link and int(tonumber(link:match("item:(%d+)"))) or nil,context=E.contexts.auction})
        end)
    end
    scanOwned()
end)
E.on("OWNED_AUCTIONS_UPDATED",scanOwned)
E.on("AUCTION_HOUSE_CLOSED",function() E.close("auction"); owned={} end)
E.on("COMMODITY_PRICE_UPDATED",function(unit, total)
    if E.contexts.auction then
        E.emit("auction",{state="commodity-quote",unitPrice=int(unit),buyout=int(total),context=E.contexts.auction})
    end
end)
for signal, state in pairs({AUCTION_HOUSE_AUCTION_CREATED="created",AUCTION_CANCELED="cancelled",
    AUCTION_HOUSE_AUCTIONS_EXPIRED="expired",AUCTION_HOUSE_PURCHASE_COMPLETED="purchased",
    AUCTION_HOUSE_NEW_BID_RECEIVED="new-bid"}) do
    local lifecycle = state
    E.on(signal,function(id)
        local external=int(id)
        E.emit("auction",{state=lifecycle,auctionID=external and external>0 and external or nil,context=E.contexts.auction})
    end)
end

-- Displayed service prices remain quotes until independently reconciled.
for _, spec in ipairs({
    {"TRAINER_SHOW","TRAINER_CLOSED","trainer","BuyTrainerService","GetTrainerServiceCost"},
    {"TAXIMAP_OPENED","TAXIMAP_CLOSED","taxi","TakeTaxiNode","TaxiNodeCost"},
}) do
    local open,close,kind,action,price=spec[1],spec[2],spec[3],spec[4],spec[5]
    E.on(open,function()
        E.open(kind)
        E.hook(kind,_G,action,function(index)
            local slot=int(index)
            if slot then E.emit("receipt",{kind=kind.."-request",slot=slot,
                context=E.contexts[kind],amount=int(read(_G[price],slot))}) end
        end)
    end)
    E.on(close,function() E.close(kind) end)
end
