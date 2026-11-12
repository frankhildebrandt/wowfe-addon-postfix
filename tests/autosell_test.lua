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
    local h = { now = 0, money = 1000, timers = {}, items = {}, attempts = {}, sold = {}, messages = {}, requested = {} }
    local settings = { enabled = false, sellGrey = options.enabled ~= false }
    local ns = { Automation = { GetSettings = function() return settings end } }
    h.settings, h.options = settings, options
    function h.item(bagID, slot, changes)
        local item = {
            itemID = 1000 + bagID * 10 + slot, stackCount = 3, quality = 0,
            hyperlink = "item:" .. (1000 + bagID * 10 + slot), isLocked = false,
            hasNoValue = false, isQuestItem = false, price = 12, name = "Grey item", inSet = false,
        }
        for key, value in pairs(changes or {}) do item[key] = value end
        h.items[bagID .. ":" .. slot] = item
        return item
    end
    h.item(0, 1)
    MerchantFrame = { selectedTab = 1, IsShown = function() return not options.closed end }
    InCombatLockdown = function() return options.combat == true end
    InRepairMode = function() return options.repair == true end
    GetCursorInfo = function() return options.cursor and "item" end
    GetTime = function() return h.now end
    GetMoney = function() return h.money end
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
    end
    C_Item = {
        GetItemInfo = function(link)
            local item = byLink(link)
            if not item or item.pending then return nil end
            return item.name, item.hyperlink, item.quality, 1, 0, "Junk", "Junk", 20, "", 1, item.price
        end,
        RequestLoadItemDataByID = function(itemID) h.requested[itemID] = (h.requested[itemID] or 0) + 1 end,
    }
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
check(h.messages[1]:find("5 graue Gegenstände verkauft", 1, true), "Summary counts confirmed sold items")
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
check(h.messages[1]:find("0 graue Gegenstände verkauft", 1, true), "An unconfirmed attempt is not counted as a sale")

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

print("Auto-sell: " .. assertions .. " assertions passed")
