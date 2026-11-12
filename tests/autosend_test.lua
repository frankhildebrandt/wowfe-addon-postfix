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

local function fixture(size, options)
    options = options or {}
    local h = { now = 0, timers = {}, inventory = {}, attachments = {}, sent = {}, pending = false, submitAttempts = 0 }
    local ns = { mailOpen = options.mailOpen ~= false }
    h.ns = ns
    assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
    ns.current = { name = "Sender Prime", realm = "Ruleset", realmID = 93, faction = "Horde" }
    h.contact = { name = "Alva Silberschein", mailName = "Alva Silberschein", realm = "Ruleset", realmID = 93, faction = "Horde" }
    h.contact.key = ns.Model.CharacterKey(h.contact.name, h.contact.realm, h.contact.realmID)
    ns.selected = h.contact
    ns.db = ns.Model.NewDatabase()
    ns.db.characters[h.contact.key] = h.contact
    h.items = {}
    for slot = 1, size do
        local record = {
            key = "0:" .. slot, bagID = 0, slot = slot, itemID = 2000 + slot,
            link = "item:" .. (2000 + slot) .. ":0:0", name = "Material " .. slot,
            count = 20, quality = 1, guid = "Item-" .. slot, defaultSelected = true,
        }
        h.inventory[record.key], h.items[slot] = copy(record), copy(record)
    end
    ns.Inventory = { ReadSlot = function(contact, bagID, slot)
        assert(contact.key == h.contact.key, "Revalidation uses captured target")
        local item = h.inventory[bagID .. ":" .. slot]
        if item and not item.unmailable then return copy(item), false end
        return nil, false
    end }
    ns.Bags = { Refresh = function() end, Clear = function() end }
    ns.MailUI = { Refresh = function() end, SetStatus = function(text) h.uiStatus = text end }
    DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) h.chatStatus = text end }
    ATTACHMENTS_MAX_SEND = 12
    SendMailFrame = { sendMode = options.reply and "reply" or "send", IsShown = function() return options.sendTab ~= false end }
    MailFrame = { IsShown = function() return ns.mailOpen end }
    SendMailFrameLockSendMail = { IsShown = function() return options.refundLocked == true end }
    local buttonHooks = {}
    SendMailMailButton = {
        Disable = function() h.nativeDisabled = true end,
        Enable = function(self)
            local changed = h.nativeDisabled
            h.nativeDisabled = false
            if changed then
                for _, callback in ipairs(buttonHooks.OnEnable or {}) do callback(self) end
            end
        end,
        IsEnabled = function() return not h.nativeDisabled end,
        HookScript = function(_, script, callback)
            buttonHooks[script] = buttonHooks[script] or {}
            buttonHooks[script][#buttonHooks[script] + 1] = callback
        end,
    }
    local function editbox(value)
        return {
            value = value,
            GetText = function(self) return self.value end,
            SetText = function(self, text)
                self.value = text
                if self == SendMailNameEditBox and ns.AutoSend then ns.AutoSend.RecipientEdited(text, false) end
            end,
            ClearFocus = function() end,
            SetFocus = function() end,
        }
    end
    SendMailNameEditBox = editbox(h.contact.name)
    SendMailSubjectEditBox, SendMailBodyEditBox = editbox(options.subject or "Reviewed materials"), editbox("")
    SendMailFrame_CanSend = function()
        h.nativeCanSendCalls = (h.nativeCanSendCalls or 0) + 1
        if #SendMailNameEditBox:GetText() > 0 and #SendMailSubjectEditBox:GetText() > 0 then
            SendMailMailButton:Enable()
        else
            SendMailMailButton:Disable()
        end
    end
    SendMailMoney = {}
    MoneyInputFrame_GetCopper = function() return options.draftMoney or 0 end
    MoneyInputFrame_ResetMoney = function() options.draftMoney = 0 end
    GetSendMailMoney = function() return options.sendMoney or 0 end
    GetSendMailCOD = function() return options.cod or 0 end
    SetSendMailMoney = function(value) options.sendMoney = value end
    SetSendMailCOD = function(value) options.cod = value end
    GetMoney = function() return options.funds == nil and 100000 or options.funds end
    GetTime = function() return h.now end
    InCombatLockdown = function() return options.combat == true end
    issecretvalue = function() return false end
    C_Mail = { IsCommandPending = function() return h.pending or options.commandPending == true end }
    C_Timer = { After = function(delay, callback)
        h.timers[#h.timers + 1] = { at = h.now + delay, callback = callback }
    end }
    function h.advance(seconds)
        local target, steps = h.now + seconds, 0
        while true do
            local earliest
            for index, timer in ipairs(h.timers) do
                if timer.at <= target and (not earliest or timer.at < h.timers[earliest].at) then earliest = index end
            end
            if not earliest then break end
            local timer = table.remove(h.timers, earliest)
            h.now = timer.at
            timer.callback()
            steps = steps + 1
            assert(steps < 10000, "Timer queue must make progress")
        end
        h.now = target
    end
    if options.cursor then h.cursor = { itemID = 999, link = "item:999", count = 1 } end
    GetCursorInfo = function() if h.cursor then return "item", h.cursor.itemID, h.cursor.link end end
    CursorHasItem = function() return h.cursor ~= nil end
    ClearCursor = function()
        if h.cursor and h.cursor.key then h.inventory[h.cursor.key] = h.cursor end
        h.cursor = nil
    end
    C_Container = {
        SplitContainerItem = function(bagID, slot, count)
            local item = h.inventory[bagID .. ":" .. slot]
            assert(not h.cursor and item and count > 0 and count < item.count)
            h.cursor = copy(item)
            h.cursor.count = count
            item.count = item.count - count
        end,
        PickupContainerItem = function(bagID, slot)
            assert(not h.cursor, "Never overwrite an existing cursor item")
            local key = bagID .. ":" .. slot
            local item = h.inventory[key]
            assert(item, "Only pick up a verified item")
            h.cursor = copy(item)
            h.inventory[key] = nil
        end,
        GetContainerItemInfo = function(bagID, slot)
            local item = h.inventory[bagID .. ":" .. slot]
            if item then return { itemID = item.itemID, stackCount = item.count, hyperlink = item.link, isLocked = false, isBound = false } end
        end,
    }
    ClickSendMailItemButton = function(slot)
        assert(h.cursor and not h.attachments[slot], "Attach only to the chosen empty mail slot")
        local item = h.cursor
        h.cursor = nil
        C_Timer.After(0.01, function()
            if options.dropAttachment then return end
            h.attachments[slot] = item
            ns.AutoSend.OnEvent("MAIL_SEND_INFO_UPDATE")
        end)
    end
    HasSendMailItem = function(slot) return h.attachments[slot] ~= nil end
    GetSendMailItem = function(slot)
        local item = h.attachments[slot]
        if item then return item.name, item.itemID, 134400, item.count, item.quality end
    end
    GetSendMailItemLink = function(slot) return h.attachments[slot] and h.attachments[slot].link end
    GetSendMailPrice = function()
        local count = 0
        for _ in pairs(h.attachments) do count = count + 1 end
        return count * 30
    end
    SendMail = function(name, subject, body)
        h.submitAttempts = h.submitAttempts + 1
        if options.sendBlocked then error("Simulated restricted send") end
        assert(not h.pending, "No second send while server answer is pending")
        h.sent[#h.sent + 1] = { name = name, subject = subject, body = body, attachments = copy(h.attachments), money = GetSendMailMoney() }
        h.pending = true
    end
    if options.existingAttachment then h.attachments[1] = { name = "Unrelated", itemID = 999, count = 1, link = "item:999" } end
    ns.SelectRecipient = function(contact) SendMailNameEditBox:SetText(contact.mailName or contact.name) end
    assert(loadfile("Postfix/AutoSend.lua"))("Postfix", ns)
    h.A = ns.AutoSend
    function h.resetNative()
        options.sendMoney, options.draftMoney = 0, 0
        SendMailNameEditBox:SetText("")
        SendMailSubjectEditBox:SetText("")
        SendMailBodyEditBox:SetText("")
    end
    function h.succeed(resetBefore)
        assert(h.pending, "A server success requires an outstanding send")
        h.pending = false
        h.attachments = {}
        if resetBefore then h.resetNative() end
        h.A.OnEvent("MAIL_SEND_SUCCESS")
        if not resetBefore then h.resetNative() end
    end
    return h
end

local h = fixture(13)
check(h.A.Start(h.contact, h.items), "Start a reviewed thirteen-stack queue")
check(not SendMailMailButton:IsEnabled(), "Native Send button locks as soon as automatic attachment starts")
SendMailMailButton:Enable()
check(not SendMailMailButton:IsEnabled(), "Native draft updates cannot re-enable Send during an active queue")
h.advance(2)
check(#h.sent == 1 and #h.sent[1].attachments == 12, "First mail contains at most twelve verified stacks")
check(h.sent[1].name == "Alva Silberschein" and h.A.IsRunning(), "Full recipient remains captured while waiting for server success")
SendMailMailButton:Enable()
check(not SendMailMailButton:IsEnabled(), "Manual concurrent Send remains locked while a request is in flight")
h.A.OnEvent("MAIL_SUCCESS")
h.A.OnEvent("MAIL_SEND_INFO_UPDATE")
h.advance(1)
check(#h.sent == 1, "Unrelated mail success and attachment updates cannot advance a sent batch")
h.succeed(false)
h.advance(2)
check(#h.sent == 2 and #h.sent[2].attachments == 1, "Server success advances to the remaining single stack")
check(h.sent[2].name == "Alva Silberschein", "Native recipient reset after success cannot change the captured target")
h.succeed(true)
h.advance(1)
check(not h.A.IsRunning() and type(h.A.GetStatus()) == "string", "Final server success finishes with a status message")
check((h.nativeCanSendCalls or 0) > 0, "Final confirmed success restores native draft validation")
SendMailSubjectEditBox:SetText("Manual follow-up")
SendMailFrame_CanSend()
check(SendMailMailButton:IsEnabled(), "Native Send can be enabled for a valid manual draft after successful completion")
h.A.OnEvent("MAIL_SEND_SUCCESS")
h.advance(1)
check(#h.sent == 2, "Duplicate success after completion never resends anything")

h = fixture(1)
local readyAttachmentInfo = GetSendMailItem
assert(h.A.Start(h.contact, h.items))
GetSendMailItem = function() return nil end
h.advance(0.4)
check(h.A.IsRunning() and #h.sent == 0, "An existing attachment with pending metadata is awaited without sending")
GetSendMailItem = readyAttachmentInfo
h.advance(1)
check(#h.sent == 1 and h.A.IsRunning(), "A fully resolved attachment is verified and sent once")
h.succeed(true)
h.advance(1)

h = fixture(13)
assert(h.A.Start(h.contact, h.items))
h.advance(2)
h.pending = false
h.A.OnEvent("MAIL_FAILED")
h.advance(2)
check(not h.A.IsRunning() and #h.sent == 1, "Server failure stops the queue before a second mail")
check(SendMailMailButton:IsEnabled(), "Known server failure releases the native Send lock for manual review")

h = fixture(13)
assert(h.A.Start(h.contact, h.items))
h.advance(120)
check(not h.A.IsRunning() and #h.sent == 1, "Unanswered send timeout stops without retrying an uncertain mail")
SendMailMailButton:Enable()
check(not SendMailMailButton:IsEnabled(), "Timeout keeps native Send locked while delivery is uncertain")
h.pending, h.attachments = false, {}
check(not h.A.Start(h.contact, { h.items[13] }), "An explicit restart cannot bypass an unresolved delivery lock")
h.A.OnEvent("MAIL_SEND_SUCCESS")
h.advance(2)
check(#h.sent == 1, "Late server response cannot restart a timed-out queue")
SendMailMailButton:Enable()
check(SendMailMailButton:IsEnabled(), "Late server acknowledgement releases the native lock without resuming the queue")

h = fixture(13)
assert(h.A.Start(h.contact, h.items))
h.advance(2)
h.A.RecipientEdited("Someone Else", true)
h.succeed(true)
h.advance(2)
check(not h.A.IsRunning() and #h.sent == 1, "Recipient changes prevent all subsequent sends")

h = fixture(2)
assert(h.A.Start(h.contact, h.items))
h.A.Cancel("User stopped before submission")
check(not h.A.IsRunning() and SendMailMailButton:IsEnabled(), "Cancellation before submission immediately restores native Send")
h.advance(2)
check(#h.sent == 0, "A cancelled unsent queue never submits delayed attachments")

h = fixture(13)
assert(h.A.Start(h.contact, h.items))
h.advance(120)
h.ns.mailOpen = false
h.A.OnEvent("MAIL_CLOSED")
h.pending, h.attachments = false, {}
SendMailMailButton:Enable()
check(SendMailMailButton:IsEnabled(), "Closing mail releases an unresolved in-flight native lock")
check(not h.A.Start(h.contact, { h.items[13] }), "Released flight lock still cannot send through a closed mailbox")
h.ns.mailOpen = true
check(h.A.Start(h.contact, { h.items[13] }), "A fresh reviewed queue may start after mail closure resolves the old lock")
h.A.Cancel("Stop test")

h = fixture(13)
assert(h.A.Start(h.contact, h.items))
h.advance(2)
SendMailNameEditBox.value = "Another Recipient"
h.A.RecipientEdited("Another Recipient", true)
h.pending, h.attachments = false, {}
h.A.OnEvent("MAIL_SEND_SUCCESS")
h.advance(2)
check(SendMailNameEditBox:GetText() == "Another Recipient", "A late success never overwrites the user's edited recipient with the old target")
check(#h.sent == 1 and not h.A.IsRunning(), "Editing a submitted recipient stops every subsequent automatic mail")

h = fixture(2)
assert(h.A.Start(h.contact, h.items))
h.inventory["0:2"].itemID = 9999
h.advance(2)
check(not h.A.IsRunning() and #h.sent == 0, "Sorting or changing a queued bag slot aborts before sending")

for label, options in pairs({
    attachments = { existingAttachment = true },
    money = { sendMoney = 1 }, cod = { cod = 1 }, draft = { draftMoney = 1 },
    cursor = { cursor = true }, reply = { reply = true },
    closed = { mailOpen = false }, combat = { combat = true },
    otherTab = { sendTab = false }, busy = { commandPending = true },
}) do
    h = fixture(1, options)
    check(not h.A.Start(h.contact, h.items), "Refuse unsafe initial draft state: " .. label)
    h.advance(2)
    check(#h.sent == 0, "Refused state never sends: " .. label)
end

h = fixture(1, { funds = 0 })
h.A.Start(h.contact, h.items)
h.advance(2)
check(not h.A.IsRunning() and #h.sent == 0, "Insufficient postage stops before sending")

h = fixture(1)
h.inventory["0:1"].count = 19
h.A.Start(h.contact, h.items)
h.advance(2)
check(not h.A.IsRunning() and #h.sent == 0, "Changed stack quantity cannot silently alter the reviewed shipment")

h = fixture(1)
h.inventory["0:1"].guid = "Another-item"
h.A.Start(h.contact, h.items)
h.advance(2)
check(not h.A.IsRunning() and #h.sent == 0, "Changed item GUID aborts even with identical item ID and stack count")

h = fixture(1, { sendBlocked = true })
h.A.Start(h.contact, h.items)
h.advance(120)
check(not h.A.IsRunning() and #h.sent == 0 and h.submitAttempts == 1, "A blocked send is reported once and never retried")

h = fixture(1, { dropAttachment = true })
assert(h.A.Start(h.contact, h.items))
h.advance(120)
check(not h.A.IsRunning() and #h.sent == 0, "Missing attachment confirmation times out without sending an empty mail")

h = fixture(2)
assert(h.A.Start(h.contact, h.items))
h.advance(0.02)
h.attachments[1].count = 19
h.advance(2)
check(not h.A.IsRunning() and #h.sent == 0, "An attachment quantity mismatch stops before submission")

h = fixture(2)
assert(h.A.Start(h.contact, h.items))
h.advance(0.02)
h.attachments[12] = { name = "Unreviewed", itemID = 999, count = 1, link = "item:999" }
h.advance(2)
check(not h.A.IsRunning() and #h.sent == 0, "Unreviewed attachments cannot join the automatic shipment")

h = fixture(1)
assert(h.A.Start(h.contact, h.items))
SetSendMailMoney(10)
h.A.OnEvent("SEND_MAIL_MONEY_CHANGED")
h.advance(2)
check(not h.A.IsRunning() and #h.sent == 0, "Attaching money during a run cancels before submission")

h = fixture(13)
assert(h.A.Start(h.contact, h.items))
h.advance(2)
check(h.A.RecipientEdited("", false), "Native empty reset while waiting for send is recognized")
h.A.RecipientEdited("", true)
h.succeed(false)
h.advance(2)
check(not h.A.IsRunning() and #h.sent == 1, "User clearing the recipient cancels despite native-reset allowance")

-- Exercise the real automation scheduler with the real attachment/send engine.
local function automationFixture()
    local options = { sendTab = false }
    local state = fixture(2, options)
    local ns = state.ns
    assert(loadfile("Postfix/Rules.lua"))("Postfix", ns)
    ns.current = ns.Model.SaveCharacter(ns.db, ns.current)
    state.second = ns.Model.SaveCharacter(ns.db, {
        name = "Borin Eisenhand", realm = "Ruleset", realmID = 93, faction = "Horde",
    })
    ns.Inventory.ReadSlot = function(_, bag, slot, rule)
        local record = state.inventory[bag .. ":" .. slot]
        assert(rule, "Automation forwards its rule on every live item revalidation")
        return record and rule.items[record.itemID] and copy(record) or nil, false
    end
    ns.Inventory.Scan = function(_, rule)
        local records = {}
        for _, record in pairs(state.inventory) do
            if rule.items[record.itemID] then records[#records + 1] = copy(record) end
        end
        return { groups = { { items = records } }, pending = false }
    end
    ns.SelectRecipient = function(contact)
        ns.selected = contact
        SendMailNameEditBox:SetText(contact.mailName or contact.name)
    end
    MailFrameTab_OnClick = function(_, tab) assert(tab == 2); options.sendTab = true end
    assert(loadfile("Postfix/Automation.lua"))("Postfix", ns)
    assert(ns.Automation.SaveRule({ recipientKey = state.contact.key, items = { [2001] = true } }))
    assert(ns.Automation.SaveRule({ recipientKey = state.second.key, items = { [2002] = true } }))
    SendMailNameEditBox:SetText("")
    SendMailSubjectEditBox:SetText("")
    ns.Automation.SetEnabled(true)
    ns.Automation.OnEvent("MAIL_SHOW")
    return state
end

h = automationFixture()
h.advance(1)
check(#h.sent == 1 and h.sent[1].name == h.contact.name and h.ns.Automation.IsRunning(),
    "Real mailbox automation submits the first configured recipient from Inbox")
h.advance(1)
check(#h.sent == 1, "Automation cannot submit the next recipient before a real server success")
h.succeed(true)
h.advance(1)
check(#h.sent == 2 and h.sent[2].name == h.second.name and h.sent[2].attachments[1].itemID == 2002,
    "Real completion callback switches recipient and sends only that rule's items")
h.succeed(false)
h.advance(1)
check(not h.A.IsRunning() and not h.ns.Automation.IsRunning() and h.ns.Automation.GetStatus():find("2 Stapel", 1, true),
    "Confirmed completion of all real sends ends both engines")

h = automationFixture()
h.advance(1)
h.pending = false
h.A.OnEvent("MAIL_FAILED")
h.advance(10)
check(not h.ns.Automation.IsRunning() and #h.sent == 1, "A real mail failure stops every later automation recipient")

h = automationFixture()
h.advance(0.25)
h.ns.Automation.Cancel("Stop integration test")
h.advance(10)
check(not h.A.IsRunning() and #h.sent == 0, "Stopping automation also stops a real engine before it submits the first mail")

h = automationFixture()
h.advance(1)
h.ns.Automation.Cancel("Stop submitted automation")
check(h.ns.Automation.GetStatus():find("kann noch zugestellt werden", 1, true),
    "Automation cancellation preserves the in-flight delivery warning from the send engine")
h.succeed(true)
h.advance(10)
check(#h.sent == 1 and not h.ns.Automation.IsRunning(), "Late success after stopping automation cannot send to another recipient")

-- Keep inventory eligibility real when exercising automatic disenchant shipments.
local function disenchantFixture()
    local state = fixture(3)
    local ns = state.ns
    ns.current = ns.Model.SaveCharacter(ns.db, ns.current)
    state.contact.professions = { { skillLineID = 333, rank = 75, name = "Enchanting" } }
    for _, item in pairs(state.inventory) do item.quality, item.count = 2, 1 end
    state.inventory["0:3"].isBound = true
    C_Container.GetContainerNumSlots = function(bag) return bag == 0 and 3 or 0 end
    C_Container.GetContainerItemInfo = function(bag, slot)
        local item = state.inventory[bag .. ":" .. slot]
        if item then
            return { itemID = item.itemID, stackCount = item.count, hyperlink = item.link,
                isLocked = false, isBound = item.isBound == true }
        end
    end
    C_Container.GetContainerItemQuestInfo = function() return { isQuestItem = false } end
    C_Container.GetContainerItemEquipmentSetInfo = function(bag, slot)
        return state.inventory[bag .. ":" .. slot].inSet == true
    end
    C_Item = { GetItemInfo = function(link)
        return "Disenchantable chest", link, 2, 30, 25, "Armor", "Cloth", 1,
            "INVTYPE_CHEST", 134400, 0, 4, 1, 2, 0
    end }
    ITEM_DISENCHANT_MIN_SKILL = "Disenchant requires %s (%d)"
    C_TooltipInfo = { GetBagItem = function()
        return { lines = { { leftText = "Disenchant requires Enchanting (50)" } } }
    end }
    assert(loadfile("Postfix/Rules.lua"))("Postfix", ns)
    assert(loadfile("Postfix/Inventory.lua"))("Postfix", ns)
    assert(loadfile("Postfix/Automation.lua"))("Postfix", ns)
    assert(ns.Automation.SaveRule({ recipientKey = state.contact.key, groups = { disenchant = true } }))
    SendMailNameEditBox:SetText("")
    SendMailSubjectEditBox:SetText("")
    ns.Automation.SetEnabled(true)
    ns.Automation.OnEvent("MAIL_SHOW")
    return state
end

h = disenchantFixture()
h.advance(1)
check(#h.sent == 1 and h.sent[1].name == h.contact.name and #h.sent[1].attachments == 2
    and h.sent[1].attachments[1].itemID == 2001 and h.sent[1].attachments[2].itemID == 2002,
    "Automatic disenchant group sends verified unbound bind-on-equip gear through the real inventory and send engines")
check(h.inventory["0:3"] and h.inventory["0:3"].itemID == 2003,
    "Soulbound disenchantable gear remains in the bag during automatic mailing")
h.succeed(true)
h.advance(1)
check(not h.A.IsRunning() and not h.ns.Automation.IsRunning(), "Confirmed disenchant shipment completes both engines")

for _, protection in ipairs({ "isBound", "inSet" }) do
    h = disenchantFixture()
    h.advance(0.25)
    check(h.attachments[1] and h.inventory["0:2"], "A disenchant queue waits for its first attachment before taking the next item")
    h.inventory["0:2"][protection] = true
    h.advance(1)
    check(#h.sent == 0 and h.inventory["0:2"] and not h.A.IsRunning() and not h.ns.Automation.IsRunning(),
        "Live disenchant eligibility stops automatic submission after protection changes: " .. protection)
end

-- Recipe packages use exact quantities and attach their payment once.
h = fixture(13)
h.items[1].sourceCount, h.items[1].count = 20, 3
check(h.A.Start(h.contact, h.items, { money = 12345, subject = "Auftrag", body = "Bitte herstellen." }), "Start recipe package with money and partial stack")
h.advance(2)
check(h.inventory["0:1"].count == 17 and h.sent[1].attachments[1].count == 3, "Only required quantity leaves inventory")
check(h.sent[1].money == 12345 and h.sent[1].subject == "Auftrag (1/2)" and h.sent[1].body == "Bitte herstellen.", "First mail carries payment and job text")
h.succeed(true); h.advance(2)
check(h.sent[2].money == 0 and h.sent[2].body == "Bitte herstellen.", "Following mail repeats brief but never payment")
h.succeed(false); h.advance(1)
check(not h.A.IsRunning(), "Paid package completes on confirmed success")
h = fixture(1, { funds = 12345 })
check(h.A.Start(h.contact, h.items, { money = 12345 }), "Payment is validated again once postage is known")
h.advance(1)
check(#h.sent == 0 and not h.A.IsRunning(), "Payment plus postage must fit available funds")
h = fixture(1)
h.items[1].sourceCount, h.items[1].count = 20, 4
h.inventory["0:1"].count = 19
check(not h.A.Start(h.contact, h.items, { money = 1 }), "Changed source stack prevents package start")
h = fixture(1)
check(h.A.Start(h.contact, h.items, { money = 10 }), "Start paid package for mutation check")
SetSendMailCOD(20); h.A.OnEvent("SEND_MAIL_COD_CHANGED")
check(not h.A.IsRunning() and #h.sent == 0, "Unexpected COD cancels paid package")
h = fixture(1)
check(h.A.Start(h.contact, h.items, { money = 10 }), "Start package awaiting confirmation")
h.advance(1); h.advance(21)
check(#h.sent == 1 and not h.A.IsRunning(), "Paid mail is never retried on missing confirmation")

print("Auto-send: " .. assertions .. " assertions passed")
