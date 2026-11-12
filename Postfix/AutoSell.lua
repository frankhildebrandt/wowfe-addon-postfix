local _, ns = ...
local A = {}
ns.AutoSell = A

local run, merchantOpen = nil, false
local advance
local TIMEOUT = 4

local function readable(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return false end
    return type(value) ~= "table" or type(issecrettable) ~= "function" or not issecrettable(value)
end

local function call(api, ...)
    if type(api) ~= "function" then return nil end
    local ok, value = pcall(api, ...)
    if ok and readable(value) then return value end
end

local function enabled()
    local settings = ns.Automation and ns.Automation.GetSettings()
    return settings and (settings.sellGrey == true or settings.sellWorseGear == true)
end

local function allowed()
    return merchantOpen and enabled() and MerchantFrame and MerchantFrame:IsShown()
        and MerchantFrame.selectedTab == 1 and not InCombatLockdown()
        and not GetCursorInfo() and not call(InRepairMode)
end

local function lastBag()
    if type(NUM_TOTAL_EQUIPPED_BAG_SLOTS) == "number" then return NUM_TOTAL_EQUIPPED_BAG_SLOTS end
    local last = type(NUM_BAG_SLOTS) == "number" and NUM_BAG_SLOTS or 4
    local reagent = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
    return type(reagent) == "number" and math.max(last, reagent) or last
end

local function identity(bagID, slot)
    local info = call(C_Container.GetContainerItemInfo, bagID, slot)
    if type(info) ~= "table" then return nil end
    for _, field in ipairs({ "itemID", "stackCount", "isLocked", "hyperlink", "quality", "hasNoValue" }) do
        if not readable(info[field]) then return nil end
    end
    if type(info.itemID) ~= "number" or type(info.stackCount) ~= "number" or info.stackCount < 1
        or info.isLocked ~= false or type(info.hyperlink) ~= "string" or info.hyperlink == "" then return nil end
    return {
        bagID = bagID, slot = slot, itemID = info.itemID, count = info.stackCount,
        link = info.hyperlink, quality = info.quality, hasNoValue = info.hasNoValue,
    }
end

local function sameItem(a, b)
    return a and b and a.itemID == b.itemID and a.count == b.count and a.link == b.link
end

-- Recheck protection, native disenchant evidence and equipped levels before selling.
local function salePrice(item)
    local settings = ns.Automation.GetSettings()
    if item.hasNoValue then return nil, false end
    local quest = call(C_Container.GetContainerItemQuestInfo, item.bagID, item.slot)
    if type(quest) ~= "table" or not readable(quest.isQuestItem) or not readable(quest.questID)
        or quest.isQuestItem ~= false or quest.questID then return nil, false end
    if call(C_Container.GetContainerItemEquipmentSetInfo, item.bagID, item.slot) ~= false then return nil, false end
    local ok, name, _, quality, _, _, _, _, _, equipLoc, _, price, classID = pcall(C_Item.GetItemInfo, item.link)
    if not ok or not readable(name) or not readable(quality) or not readable(price) then return nil, false end
    if name == nil or quality == nil or price == nil then return nil, true end
    if type(price) ~= "number" or price <= 0 or (item.quality ~= nil and item.quality ~= quality) then return nil, false end
    if quality == 0 and settings.sellGrey == true then return price, false end
    if settings.sellWorseGear ~= true or not ns.Equipment or not ns.Inventory
        or not readable(classID) or not readable(equipLoc)
        or classID ~= 4 or type(equipLoc) ~= "string" then return nil, false end
    local tooltip, pending = ns.Inventory.ReadTooltip(item.bagID, item.slot)
    if not tooltip or tooltip.cannotDisenchant ~= true then return nil, pending end
    local worse
    worse, pending = ns.Equipment.IsWorse(item.link, equipLoc, classID)
    if worse then return price, false end
    return nil, pending
end

local function stop(reason)
    local r = run
    run = nil
    if not r then return end
    if r.sold > 0 or reason then
        local message = r.sold .. " Gegenstände verkauft (" .. r.stacks .. " Stapel)."
        if reason then message = message .. " " .. reason end
        if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cffefc76aPostfix:|r " .. message) end
    end
end

local function schedule(r)
    if run ~= r or r.scheduled then return end
    r.scheduled = true
    C_Timer.After(0.15, function()
        r.scheduled = false
        if run == r then advance(r) end
    end)
end

advance = function(r)
    if run ~= r then return end
    if not allowed() then stop(); return end
    local expected = r.items[r.index]
    if not expected then stop(); return end
    if r.waiting then
        local info = call(C_Container.GetContainerItemInfo, expected.bagID, expected.slot)
        if info == nil and GetMoney() >= r.moneyBefore + r.price * expected.count then
            r.sold, r.stacks = r.sold + expected.count, r.stacks + 1
            r.index, r.waiting, r.deadline = r.index + 1, false, GetTime() + TIMEOUT
        elseif GetTime() >= r.deadline then
            stop("Verkauf nicht bestätigt; keine weiteren Verkaufsversuche.")
            return
        end
        schedule(r)
        return
    end
    local live = identity(expected.bagID, expected.slot)
    if not sameItem(expected, live) then stop("Tascheninhalt verändert; Verkauf gestoppt."); return end
    local price, pending = salePrice(live)
    if pending and GetTime() < r.deadline then
        if not r.requested[live.itemID] then
            r.requested[live.itemID] = true
            call(C_Item.RequestLoadItemDataByID, live.itemID)
        end
        schedule(r)
        return
    end
    if not price then
        r.index, r.deadline = r.index + 1, GetTime() + TIMEOUT
        schedule(r)
        return
    end
    r.waiting, r.price, r.moneyBefore, r.deadline = true, price, GetMoney(), GetTime() + TIMEOUT
    local ok = pcall(C_Container.UseContainerItem, live.bagID, live.slot)
    if not ok then stop("Blizzard hat den Verkauf blockiert."); return end
    schedule(r)
end

local function start()
    if run or not enabled() or not C_Container or not C_Item or not C_Timer
        or type(C_Timer.After) ~= "function" or type(GetTime) ~= "function"
        or type(GetMoney) ~= "function" or type(GetCursorInfo) ~= "function"
        or type(InCombatLockdown) ~= "function" or type(C_Item.GetItemInfo) ~= "function"
        or type(C_Container.UseContainerItem) ~= "function" then return end
    local r = { items = {}, requested = {}, index = 1, sold = 0, stacks = 0, deadline = GetTime() + TIMEOUT }
    local settings = ns.Automation.GetSettings()
    for bagID = 0, lastBag() do
        local slots = call(C_Container.GetContainerNumSlots, bagID)
        if type(slots) == "number" then
            for slot = 1, slots do
                local item = identity(bagID, slot)
                if item and (settings.sellWorseGear == true or item.quality == nil or item.quality == 0) then
                    r.items[#r.items + 1] = item
                end
            end
        end
    end
    if #r.items > 0 then run = r; schedule(r) end
end

function A.IsRunning() return run ~= nil end

function A.OnEvent(event)
    if event == "MERCHANT_SHOW" then
        if merchantOpen then return end
        merchantOpen = true
        start()
    elseif event == "MERCHANT_CLOSED" then
        merchantOpen = false
        stop()
    elseif event == "PLAYER_REGEN_DISABLED" or event == "UI_ERROR_MESSAGE"
        or event == "MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL" then
        stop(event == "UI_ERROR_MESSAGE" and "Blizzard meldet einen Fehler; Verkauf gestoppt." or nil)
    end
end
