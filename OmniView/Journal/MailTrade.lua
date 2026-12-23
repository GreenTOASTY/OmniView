local _, ns = ...
local E = ns.Economy
local int, read, txt = E.int, E.read, E.text

local function attachments(side, count, slotInfo)
    local result, keys, complete = {}, {}, true
    for slot=1,count do
        local link, itemID, quantity, observed = slotInfo(slot)
        if observed~=true then complete=false end
        link, itemID, quantity = E.link(link), int(itemID), int(quantity)
        if link or itemID or (quantity and quantity > 0) then
            local role=side
            if (side=="offered" or side=="requested") and slot==7 then role=side.."-nontraded" end
            local item = {side=role,slot=slot,link=link,itemID=itemID,quantity=quantity}
            result[#result+1] = item
            keys[#keys+1] = E.key(item,{"slot","link","itemID","quantity"})
        end
    end
    return result, table.concat(keys,"/"), complete
end

local function mailSlot(info, linkAPI, ...)
    if type(info)~="function" or type(linkAPI)~="function" then return end
    local ok,name,id,_,qty=pcall(info,...)
    local linked,link=pcall(linkAPI,...)
    if not ok or not linked then return end
    if E.restricted(name) or E.restricted(id) or E.restricted(qty) or E.restricted(link) then
        return nil,int(id),int(qty),false
    end
    local empty=name==nil and id==nil and link==nil and (qty==nil or qty==0)
    return link,id,qty,empty or (E.link(link)~=nil and int(qty)~=nil and qty>0)
end

local function writeItems(parent, items)
    if not parent then return end
    for _, item in ipairs(items) do
        item.parent = parent
        E.emit("item",item)
    end
end

local box, available, draft, pending, ambiguous = {}, {}, nil, nil, false
local inboxRequest, inboxAmbiguous
local function readDraft()
    local ctx = E.contexts.mail
    if not ctx then return end
    local items, signature, complete = attachments("send",12,function(slot)
        return mailSlot(GetSendMailItem,GetSendMailItemLink,slot)
    end)
    local fields = {state="draft",context=ctx,itemsComplete=complete,amount=int(read(GetSendMailMoney)),
        cod=int(read(GetSendMailCOD)),postage=int(read(GetSendMailPrice))}
    local key = E.key(fields,{"amount","cod","postage","itemsComplete"}) .. "/" .. signature
    if draft and key == draft.key then return end
    local seq = E.emit("mail",fields)
    writeItems(seq,items)
    draft = {seq=seq,key=key,fields=fields,items=items}
end

-- R4-261: mail of the auction house has no sender to answer. What it reports stands in its subject, whose wording the game
-- gives as a text of its own ("Outbid on %s"). Subjects of other players are never read.
local NOTICES={sold="AUCTION_SOLD_MAIL_SUBJECT",outbid="AUCTION_OUTBID_MAIL_SUBJECT",won="AUCTION_WON_MAIL_SUBJECT",
    expired="AUCTION_EXPIRED_MAIL_SUBJECT",cancelled="AUCTION_REMOVED_MAIL_SUBJECT",invoice="AUCTION_INVOICE_MAIL_SUBJECT"}
local function notice(subject)
    if not subject then return end
    for name,key in pairs(NOTICES) do
        local words=rawget(_G,key)
        if type(words)=="string" and words:find("%s",1,true) then
            local pattern="^"..words:gsub("[%^%$%(%)%.%[%]%*%+%-%?]","%%%0"):gsub("%%s","(.+)",1).."$"
            local ok,item=pcall(string.match,subject,pattern)
            if ok and item then return name,(item:gsub(" ?%(%d+%)$","")) end
        end
    end
end
E.mailNotice=notice

local function scanInbox()
    local ctx = E.contexts.mail
    if not ctx then return end
    local count, total = read(GetInboxNumItems)
    count,total = int(count),int(total)
    available = {}
    if not count then E.emit("diagnostic",{source="inbox",reason="count-unavailable"}); return end
    local complete = total ~= nil and total == count
    E.scan("mail",count,function(index)
        local _, _, sender, subject, money, cod, days, hasItem, _, returned, _, canReply = read(GetInboxHeaderInfo,index)
        if int(money)==nil and int(cod)==nil and E.bool(returned)==nil then complete=false; return end
        local role, itemName, _, bid, buyout, deposit, cut, _, _, _, quantity = read(GetInboxInvoiceInfo,index)
        role = txt(role)
        local invoice
        if role=="seller" or role=="seller_temp" or role=="buyer" then
            invoice={role=role,bid=int(bid),buyout=int(buyout),deposit=int(deposit),commission=int(cut),
                quantity=int(quantity),itemName=txt(itemName)}
        end
        local items, signature, full = attachments("inbox",12,function(slot)
            return mailSlot(GetInboxItem,GetInboxItemLink,index,slot)
        end)
        local fields = {state="visible",context=ctx,slot=index,amount=int(money),cod=int(cod),
            counterparty=E.own(sender),attachments=int(hasItem),returned=E.bool(returned),
            itemsComplete=full and (not int(hasItem) or int(hasItem)==#items)}
        local reply,origin=E.bool(canReply),nil
        if reply~=nil then
            origin={system=not reply}
            if not reply then origin.notice,origin.itemName=notice(txt(subject)) end
            if not origin.notice and (int(money) or 0)==0 then origin=nil end
        end
        -- Remaining lifetime continuously decreases and is recorded with each material revision.
        if (type(issecretvalue) ~= "function" or not issecretvalue(days))
            and type(days)=="number" and days>=0 and days<=365 then fields.days=days end
        local key = E.key(fields,{"amount","cod","counterparty","attachments","returned","itemsComplete"}) .. "/" .. signature
        if invoice then key=key.."/"..E.key(invoice,{"role","bid","buyout","deposit","commission","quantity","itemName"}) end
        local old = box[index]
        if not old or old.key ~= key then
            local seq = E.emit("mail",fields)
            if not seq then return end
            writeItems(seq,items)
            if invoice then invoice.mail=seq; E.emit("invoice",invoice) end
            if origin then origin.mail=seq; E.emit("mailorigin",origin) end
            box[index] = {key=key,seq=seq}
        end
        available[index]=box[index].seq
    end,function()
        if not complete then return end
        for slot, old in pairs(box) do
            if slot > count then
                E.emit("mail",{state="slot-empty",context=ctx,slot=slot,basis=old.seq})
                box[slot]=nil
            end
        end
    end)
end

E.on("MAIL_SHOW",function()
    E.open("mail")
    box,available,draft,pending,ambiguous={},{},nil,nil,false
    inboxRequest,inboxAmbiguous=nil,false
    E.hook("mail",_G,"SendMail",function(recipient)
        local seq = E.emit("mail",{state="send-request",context=E.contexts.mail,basis=draft and draft.seq,
            counterparty=E.own(recipient)})
        if pending then ambiguous=true end
        pending={seq=seq,draft=draft,peer=E.own(recipient)}
    end)
    for name,state in pairs({TakeInboxMoney="take-money-request",TakeInboxItem="take-item-request",
            AutoLootMailItem="take-all-request",ReturnInboxItem="return-request"}) do
        local action = state
        E.hook("mail",_G,name,function(index,attachment)
            local slot=int(index)
            if inboxRequest then inboxAmbiguous=true end
            inboxRequest=E.emit("mail",{state=action,context=E.contexts.mail,slot=slot,
                attachment=int(attachment),basis=slot and available[slot]})
        end)
    end
    readDraft()
    scanInbox()
end)
E.on("MAIL_INBOX_UPDATE",scanInbox)
for _, signal in ipairs({"MAIL_SEND_INFO_UPDATE","SEND_MAIL_COD_CHANGED","SEND_MAIL_MONEY_CHANGED"}) do
    E.on(signal,readDraft)
end
E.on("MAIL_SEND_SUCCESS",function()
    if not E.contexts.mail then return end
    local request=not ambiguous and pending or nil
    local seq=E.emit("mail",{state="sent",context=E.contexts.mail,basis=request and request.seq})
    pending,draft,ambiguous=nil,nil,false
end)
E.on("MAIL_FAILED",function()
    if not E.contexts.mail then return end
    -- The API does not identify which outstanding mail operation failed.
    E.emit("mail",{state="operation-failed",context=E.contexts.mail})
    pending,ambiguous,inboxRequest,inboxAmbiguous=nil,false,nil,false
end)
E.on("MAIL_SUCCESS",function()
    if E.contexts.mail then E.emit("mail",{state="operation-success",context=E.contexts.mail,
        basis=not pending and not inboxAmbiguous and inboxRequest or nil}) end
    inboxRequest,inboxAmbiguous=nil,false
end)
-- R4-269: the Forever client does not send MAIL_CLOSED. Without the second signal the mailbox counted as open until the
-- next loading screen, and whatever was paid meanwhile looked like mail.
local function closed() E.close("mail"); box,available,draft,pending={},{},nil,nil end
E.on("MAIL_CLOSED",closed)
E.on("PLAYER_INTERACTION_MANAGER_FRAME_HIDE",function(kind)
    local types=Enum and Enum.PlayerInteractionType
    if E.int(kind)==(types and types.MailInfo or 17) and E.contexts.mail then closed() end
end)

local trade, closedTrade
local function offer(playerAccepted,targetAccepted)
    if not trade or not E.contexts.trade then return end
    local own, ownKey = attachments("offered",7,function(slot)
        local _,_,n=read(GetTradePlayerItemInfo,slot)
        return read(GetTradePlayerItemLink,slot),nil,n
    end)
    local theirs, theirKey = attachments("requested",7,function(slot)
        local _,_,n=read(GetTradeTargetItemInfo,slot)
        return read(GetTradeTargetItemLink,slot),nil,n
    end)
    local fields={context=trade.context,state="offer",outgoing=int(read(GetPlayerTradeMoney)),
        incoming=int(read(GetTargetTradeMoney)),ownAccepted=int(playerAccepted),
        theirAccepted=int(targetAccepted),counterparty=trade.peer}
    local key = E.key(fields,{"outgoing","incoming","ownAccepted","theirAccepted"}).."/"..ownKey.."/"..theirKey
    if trade.key==key then return end
    local seq=E.emit("trade",fields)
    if seq then
        trade.key,trade.offer=key,seq
        writeItems(seq,own)
        writeItems(seq,theirs)
    end
end
E.on("TRADE_SHOW",function()
    local ctx=E.open("trade")
    local name,realm=read(UnitFullName,"NPC")
    name,realm=txt(name),txt(realm)
    trade={context=ctx,peer=E.own(name and (realm and realm~="" and name.."-"..realm or name))}
    closedTrade=nil
    offer()
end)
for _, signal in ipairs({"PLAYER_TRADE_MONEY","TRADE_MONEY_CHANGED","TRADE_PLAYER_ITEM_CHANGED","TRADE_TARGET_ITEM_CHANGED"}) do
    E.on(signal,function() offer() end)
end
E.on("TRADE_ACCEPT_UPDATE",offer)
E.on("TRADE_CLOSED",function()
    if trade then
        E.emit("trade",{context=trade.context,state="closed",offer=trade.offer})
        trade.closedAt=int(read(time))
        closedTrade,trade=trade,nil
    end
    E.close("trade")
end)
local function result(state, obj)
    if not obj or obj.result then return end
    obj.result=E.emit("trade",{context=obj.context,state=state,offer=obj.offer,counterparty=obj.peer})
end
E.on("TRADE_REQUEST_CANCEL",function()
    if trade then E.emit("trade",{context=trade.context,state="request-cancelled",offer=trade.offer}) end
end)
E.on("UI_INFO_MESSAGE",function(code)
    code=int(code)
    if not code then return end
    local obj=trade
    if not obj and closedTrade and closedTrade.closedAt then
        local at=int(read(time))
        if at and at>=closedTrade.closedAt and at-closedTrade.closedAt<=2 then obj=closedTrade end
    end
    local codes=Enum and Enum.GameError or {}
    local messageKey=txt(read(GetGameMessageInfo,code))
    if messageKey=="ERR_TRADE_COMPLETE" or code==(int(codes.TradeComplete) or int(codes.ErrTradeComplete) or int(LE_GAME_ERR_TRADE_COMPLETE)) then
        result("completed",obj)
    elseif messageKey=="ERR_TRADE_CANCELLED" or code==(int(codes.TradeCancelled) or int(codes.ErrTradeCancelled) or int(LE_GAME_ERR_TRADE_CANCELLED)) then
        result("cancelled",obj)
    end
end)
E.on("PLAYER_LEAVING_WORLD",function() trade,closedTrade=nil,nil; box,available,draft,pending={},{},nil,nil end)
