local assertions = 0
local function check(condition, message)
    assertions = assertions + 1
    assert(condition, message)
end

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, child in pairs(value) do result[key] = copy(child) end
    return result
end

local function fixture(options)
    options = options or {}
    local h = { now = 0, money = 1000, timers = {}, items = {}, equipped = {}, attempts = {}, sold = {}, messages = {}, requested = {} }
    local settings = { enabled = false, sellGrey = options.enabled ~= false, sellWorseGear = options.gear == true }
    local ns = { Automation = { GetSettings = function() return settings end } }
    h.settings, h.options = settings, options
    function h.item(bagID, slot, changes)
        local item = {
            itemID = 1000 + bagID * 10 + slot, stackCount = 3, quality = 0,
            hyperlink = "item:" .. (1000 + bagID * 10 + slot), isLocked = false,
            hasNoValue = false, isQuestItem = false, price = 12, name = "Grey item", inSet = false,
            itemLevel = 10, equipLoc = "", classID = 15, subClassID = 0,
        }
        for key, value in pairs(changes or {}) do item[key] = value end
        h.items[bagID .. ":" .. slot] = item
        return item
    end
    function h.gear(slot, changes)
        local values = { quality = 2, stackCount = 1, classID = 4, subClassID = 1,
            equipLoc = "INVTYPE_CHEST", isBound = true, cannotDisenchant = true }
        for key, value in pairs(changes or {}) do values[key] = value end
        return h.item(0, slot, values)
    end
    function h.equip(slot, changes)
        local item = { itemID = 2000 + slot, hyperlink = "item:" .. (2000 + slot) .. ":equipped",
            name = "Equipped item", itemLevel = 20, classID = 4, subClassID = 1, equipLoc = "INVTYPE_CHEST" }
        for key, value in pairs(changes or {}) do item[key] = value end
        h.equipped[slot] = item
        return item
    end
    h.item(0, 1)
    MerchantFrame = { selectedTab = 1, IsShown = function() return not options.closed end }
    InCombatLockdown = function() return options.combat == true end
    InRepairMode = function() return options.repair == true end
    GetCursorInfo = function() return options.cursor and "item" end
    GetTime = function() return h.now end
    GetMoney = function() return h.money end
    GetInventoryItemLink = function(unit, slot)
        assert(unit == "player", "Equipment comparison uses the current character")
        return h.equipped[slot] and h.equipped[slot].hyperlink
    end
    ITEM_DISENCHANT_NOT_DISENCHANTABLE = "Kann nicht entzaubert werden"
    ITEM_DISENCHANT_ANY_SKILL = "Entzauberbar"
    ITEM_DISENCHANT_MIN_SKILL = "Entzaubern erfordert %s (%d)"
    NUM_TOTAL_EQUIPPED_BAG_SLOTS, NUM_BAG_SLOTS = 5, 4
    issecretvalue = function(value) return type(value) == "table" and value.secret == true end
    issecrettable = function(value) return value.secret == true end
    DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) h.messages[#h.messages + 1] = text end }
    C_Timer = { After = function(delay, callback)
        h.timers[#h.timers + 1] = { at = h.now + delay, callback = callback }
    end }
    function h.advance(seconds)
        local target, steps = h.now + seconds, 0
        while true do
            local first
            for index, timer in ipairs(h.timers) do
                if timer.at <= target and (not first or timer.at < h.timers[first].at) then first = index end
            end
            if not first then break end
            local timer = table.remove(h.timers, first)
            h.now = timer.at
            timer.callback()
            steps = steps + 1
            assert(steps < 10000, "Vendor queue makes bounded progress")
        end
        h.now = target
    end
    local function byLink(link)
        for _, item in pairs(h.items) do
            if item.hyperlink == link then return item end
        end
        for _, item in pairs(h.equipped) do
            if item.hyperlink == link then return item end
        end
    end
    C_Item = {
        GetItemInfo = function(link)
            local item = byLink(link)
            if not item or item.pending then return nil end
            return item.name, item.hyperlink, item.quality, item.itemLevel, 0, "Class", "Subclass", 20,
                item.equipLoc, 1, item.price, item.classID, item.subClassID
        end,
        GetDetailedItemLevelInfo = function(link)
            local item = byLink(link)
            if item and item.levelUnavailable then return nil end
            return item and not item.pending and (item.actualLevel or item.itemLevel) or nil
        end,
        RequestLoadItemDataByID = function(itemID) h.requested[itemID] = (h.requested[itemID] or 0) + 1 end,
    }
    C_TooltipInfo = { GetBagItem = function(bagID, slot)
        local item = h.items[bagID .. ":" .. slot]
        if not item or item.tooltipPending then return nil end
        return { lines = item.lines or { { leftText = item.name },
            { leftText = item.cannotDisenchant and ITEM_DISENCHANT_NOT_DISENCHANTABLE or nil } } }
    end }
    C_Container = {
        GetContainerNumSlots = function(bagID)
            assert(bagID >= 0 and bagID <= 5, "Only equipped bags and backpack are inspected")
            return 12
        end,
        GetContainerItemInfo = function(bagID, slot)
            return copy(h.items[bagID .. ":" .. slot])
        end,
        GetContainerItemQuestInfo = function(bagID, slot)
            local item = h.items[bagID .. ":" .. slot]
            return item and { isQuestItem = item.isQuestItem, questID = item.questID }
        end,
        GetContainerItemEquipmentSetInfo = function(bagID, slot)
            local item = h.items[bagID .. ":" .. slot]
            return item and item.inSet
        end,
        UseContainerItem = function(bagID, slot)
            local key = bagID .. ":" .. slot
            h.attempts[#h.attempts + 1] = key
            if options.blocked then error("Blocked by client") end
            if options.unconfirmed then return end
            assert(not options.closed and not options.combat and not options.repair and not options.cursor,
                "Sales require a normal merchant interaction")
            local expected = copy(h.items[key])
            C_Timer.After(0.05, function()
                h.sold[#h.sold + 1] = expected
                h.items[key] = nil
                h.money = h.money + expected.price * expected.stackCount
            end)
        end,
    }
    assert(loadfile("Postfix/Inventory.lua"))("Postfix", ns)
    assert(loadfile("Postfix/Equipment.lua"))("Postfix", ns)
    assert(loadfile("Postfix/AutoSell.lua"))("Postfix", ns)
    h.A = ns.AutoSell
    function h.open() h.A.OnEvent("MERCHANT_SHOW") end
    return h
end

local h = fixture()
h.item(0, 2, { quality = 1 })
h.item(0, 3, { quality = 2 })
h.item(0, 4, { isQuestItem = true })
h.item(0, 5, { price = 0 })
h.item(0, 6, { isLocked = true })
h.item(0, 7, { hasNoValue = true })
h.item(0, 8, { questID = 55 })
h.item(0, 9, { inSet = true })
h.item(5, 1, { stackCount = 2 })
h.open()
h.advance(3)
check(#h.sold == 2 and #h.attempts == 2, "Only unlocked, sellable, nonquest grey stacks are sold")
check(h.attempts[1] == "0:1" and h.attempts[2] == "5:1", "Reagent bag is included in sequential sales")
check(not h.A.IsRunning(), "Vendor queue ends after its original snapshot")
check(h.messages[1]:find("5 Gegenstände verkauft", 1, true), "Summary counts confirmed sold items")
h.open()
h.advance(3)
check(#h.sold == 2, "Duplicate merchant-show event cannot rerun a finished visit")

for label, options in pairs({
    disabled = { enabled = false }, closed = { closed = true }, combat = { combat = true },
    cursor = { cursor = true }, repair = { repair = true },
}) do
    h = fixture(options)
    h.open()
    h.advance(6)
    check(#h.attempts == 0, "Refuse unsafe or disabled initial state: " .. label)
end

h = fixture()
MerchantFrame.selectedTab = 2
h.open()
h.advance(6)
check(#h.attempts == 0, "Buyback tab never starts sales")

h = fixture({ blocked = true })
h.item(0, 2)
h.open()
h.advance(20)
check(#h.attempts == 1 and not h.A.IsRunning(), "Restricted sale stops once without retry or advancing")

h = fixture({ unconfirmed = true })
h.item(0, 2)
h.open()
h.advance(20)
check(#h.attempts == 1 and not h.A.IsRunning(), "Unconfirmed sale times out without retrying or selling another item")
check(h.messages[1]:find("0 Gegenstände verkauft", 1, true), "An unconfirmed attempt is not counted as a sale")

h = fixture()
h.item(0, 2)
h.open()
h.advance(0.2)
h.items["0:2"].quality = 2
h.advance(3)
check(#h.attempts == 1, "Revalidate item quality immediately before every sale")

h = fixture()
h.item(0, 2)
h.open()
h.advance(0.2)
h.items["0:2"].itemID, h.items["0:2"].hyperlink = 9999, "item:9999"
h.advance(3)
check(#h.attempts == 1 and not h.A.IsRunning(), "Replacing a queued slot stops before selling the replacement")

h = fixture()
h.open()
h.items["0:1"].stackCount = 2
h.advance(3)
check(#h.attempts == 0, "Stack quantities are revalidated")

for _, event in ipairs({ "MERCHANT_CLOSED", "PLAYER_REGEN_DISABLED", "UI_ERROR_MESSAGE", "MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL" }) do
    h = fixture()
    h.item(0, 2)
    h.open()
    h.advance(0.2)
    h.A.OnEvent(event)
    h.advance(3)
    check(#h.attempts == 1 and not h.A.IsRunning(), "Interrupt stops every remaining sale: " .. event)
end

h = fixture()
h.item(0, 2)
h.open()
h.advance(0.2)
h.settings.sellGrey = false
h.advance(3)
check(#h.attempts == 1, "Disabling the setting stops an active vendor queue")

h = fixture()
h.item(0, 1, { pending = true })
h.open()
h.advance(0.3)
check(#h.attempts == 0 and h.requested[1001] == 1, "Uncached grey item data is requested before sale")
h.items["0:1"].pending = false
h.advance(3)
check(#h.sold == 1, "Loaded item data allows the same visit to finish")

h = fixture()
h.item(0, 1, { pending = true })
h.item(0, 2)
h.open()
h.advance(12)
check(#h.sold == 1 and h.attempts[1] == "0:2" and not h.A.IsRunning(), "Missing item data is skipped after a bounded wait")

h = fixture()
h.item(0, 1, { quality = { secret = true } })
h.open()
h.advance(3)
check(#h.attempts == 0, "Secret item data is never compared or sold")

h = fixture()
C_Container.GetContainerItemQuestInfo = nil
h.open()
h.advance(3)
check(#h.attempts == 0, "Unavailable quest evidence fails closed")

h = fixture()
h.open()
h.advance(2)
h.A.OnEvent("MERCHANT_CLOSED")
h.item(0, 1)
h.open()
h.advance(2)
check(#h.sold == 2, "A later merchant visit scans the current bags afresh")

h = fixture({ enabled = false, gear = true })
h.items = {}
h.gear(1)
h.equip(5)
h.open()
h.advance(3)
check(#h.sold == 1 and h.attempts[1] == "0:1", "Opt-in sells lower-level, non-disenchantable bound equipment independently of grey sales")

for _, example in ipairs({
    { "INVTYPE_HEAD", { 1 } }, { "INVTYPE_NECK", { 2 } }, { "INVTYPE_SHOULDER", { 3 } },
    { "INVTYPE_CHEST", { 5 } }, { "INVTYPE_ROBE", { 5 }, "INVTYPE_CHEST" },
    { "INVTYPE_WAIST", { 6 } }, { "INVTYPE_LEGS", { 7 } }, { "INVTYPE_FEET", { 8 } },
    { "INVTYPE_WRIST", { 9 } }, { "INVTYPE_HAND", { 10 } }, { "INVTYPE_CLOAK", { 15 } },
    { "INVTYPE_FINGER", { 11, 12 } }, { "INVTYPE_TRINKET", { 13, 14 } },
}) do
    h = fixture({ enabled = false, gear = true })
    h.items = {}
    h.gear(1, { equipLoc = example[1] })
    for _, slot in ipairs(example[2]) do h.equip(slot, { equipLoc = example[3] or example[1] }) end
    h.open()
    h.advance(3)
    check(#h.sold == 1, "Compare lower-level wearable equipment with its native slots: " .. example[1])
end

for label, changes in pairs({
    equal = { itemLevel = 20 }, upgrade = { itemLevel = 30 }, set = { inSet = true },
    disenchantable = { cannotDisenchant = false, lines = { { leftText = "Entzauberbar" } } },
    skillRequired = { cannotDisenchant = false, lines = { { leftText = "Entzaubern erfordert Verzauberungskunst (300)" } } },
    unknownDisenchantability = { cannotDisenchant = false },
    locked = { isLocked = true }, quest = { isQuestItem = true }, worthless = { price = 0 },
    bag = { equipLoc = "INVTYPE_BAG" }, shirt = { equipLoc = "INVTYPE_BODY" },
    material = { classID = 7 }, weapon = { classID = 2, equipLoc = "INVTYPE_WEAPON" },
    instanceUpgrade = { actualLevel = 25 }, unknownLevel = { levelUnavailable = true },
    secretLevel = { actualLevel = { secret = true } }, secretClass = { classID = { secret = true } },
    secretSlot = { equipLoc = { secret = true } }, unknownSet = { inSet = { secret = true } },
}) do
    h = fixture({ enabled = false, gear = true })
    h.items = {}
    h.gear(1, changes)
    h.equip(5)
    h.open()
    h.advance(10)
    check(#h.attempts == 0 and not h.A.IsRunning(), "Keep protected or unverified wearable equipment: " .. label)
end

for label, change in pairs({
    empty = function() h.equipped[5] = nil end,
    instanceDowngrade = function() h.equipped[5].actualLevel = 5 end,
    unknownLevel = function() h.equipped[5].levelUnavailable = true end,
    secretLink = function() h.equipped[5].hyperlink = { secret = true } end,
    missingLinkAPI = function() GetInventoryItemLink = nil end,
    failedLinkAPI = function() GetInventoryItemLink = function() error("Unavailable") end end,
    missingLevelAPI = function() C_Item.GetDetailedItemLevelInfo = nil end,
    failedLevelAPI = function() C_Item.GetDetailedItemLevelInfo = function() error("Unavailable") end end,
    missingSetAPI = function() C_Container.GetContainerItemEquipmentSetInfo = nil end,
    failedSetAPI = function() C_Container.GetContainerItemEquipmentSetInfo = function() error("Unavailable") end end,
    missingTooltipAPI = function() C_TooltipInfo = nil end,
    missingTooltip = function() h.items["0:1"].tooltipPending = true end,
    secretTooltip = function() h.items["0:1"].lines = { { leftText = { secret = true } } } end,
    greyOnly = function() h.settings.sellGrey, h.settings.sellWorseGear = true, false end,
}) do
    h = fixture({ enabled = false, gear = true })
    h.items = {}
    h.gear(1)
    h.equip(5)
    change()
    h.open()
    h.advance(10)
    check(#h.attempts == 0 and not h.A.IsRunning(), "No equipment sale without confirmed evidence: " .. label)
end

for _, equipLoc in ipairs({ "INVTYPE_FINGER", "INVTYPE_TRINKET" }) do
    for _, secondLevel in ipairs({ 0, 5, 10 }) do
        h = fixture({ enabled = false, gear = true })
        h.items = {}
        h.gear(1, { equipLoc = equipLoc })
        local first = equipLoc == "INVTYPE_FINGER" and 11 or 13
        h.equip(first, { equipLoc = equipLoc })
        if secondLevel > 0 then h.equip(first + 1, { equipLoc = equipLoc, itemLevel = secondLevel }) end
        h.open()
        h.advance(3)
        check(#h.attempts == 0, "Both paired slots must be occupied and strictly better: " .. equipLoc .. " / " .. secondLevel)
    end
end

for label, change in pairs({
    savedSet = function() h.items["0:2"].inSet = true end,
    disenchantable = function() h.items["0:2"].cannotDisenchant = false end,
    equippedDowngrade = function() h.equipped[5].itemLevel = 5 end,
    disabled = function() h.settings.sellWorseGear = false end,
}) do
    h = fixture({ enabled = false, gear = true })
    h.items = {}
    h.gear(1)
    h.gear(2)
    h.equip(5)
    h.open()
    h.advance(0.2)
    change()
    h.advance(3)
    check(#h.attempts == 1 and not h.A.IsRunning(), "Revalidate equipment protection before every sale: " .. label)
end

h = fixture({ enabled = false, gear = true })
h.items = {}
h.gear(1, { pending = true })
h.equip(5)
h.open()
h.advance(0.3)
check(#h.attempts == 0 and h.requested[1001] == 1, "Uncached equipment metadata is loaded before comparison")
h.items["0:1"].pending = false
h.advance(3)
check(#h.sold == 1, "Loaded equipment metadata completes the original merchant visit")

h = fixture({ enabled = false, gear = true })
h.items = {}
h.gear(1, { tooltipPending = true })
h.equip(5)
h.open()
h.advance(0.3)
check(#h.attempts == 0, "Wait for native disenchant evidence before selling equipment")
h.items["0:1"].tooltipPending = false
h.advance(3)
check(#h.sold == 1, "Loaded native tooltip allows a verified equipment sale")

h = fixture({ gear = true })
h.gear(2)
h.equip(5)
h.open()
h.advance(3)
check(#h.sold == 2 and h.messages[1]:find("4 Gegenstände verkauft", 1, true), "Grey stacks and worse equipment share one confirmed sale summary")

print("Auto-sell: " .. assertions .. " assertions passed")
