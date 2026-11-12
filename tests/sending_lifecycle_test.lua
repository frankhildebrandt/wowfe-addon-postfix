local checks = 0
local function check(value, message) checks = checks + 1; assert(value, message) end
local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}; for key, child in pairs(value) do result[key] = copy(child) end; return result
end

local function fixture()
    local ns = {}
    local h = { ns = ns, now = 0, timers = {}, slots = {}, attachments = {}, sent = {}, uiRefreshes = 0, uiHides = 0 }
    assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
    local M = ns.Model
    local player = { name = "Sender Prime", firstName = "Sender", surname = "Prime", realm = "Ruleset", realmID = 93, faction = "Horde", professions = {} }
    PostfixDB = M.NewDatabase()
    h.target = M.SaveCharacter(PostfixDB, { name = "Alva Silberschein", realm = "Ruleset", realmID = 93, faction = "Horde", professions = {} })
    ns.Professions = { ReadCharacter = function() return copy(player) end, Scan = function() return false, "No profession opened" end }
    ns.Bags = { Initialize = function() end, Refresh = function() end, Clear = function() end }
    ns.MailUI = { Initialize = function() end, Close = function() end, SetStatus = function() end, Refresh = function() end }
    ns.SuggestionsUI = {
        Initialize = function() end,
        Hide = function() h.uiHides = h.uiHides + 1 end,
        Refresh = function()
            assert(not h.refreshing, "Suggestions redraw must not re-enter itself")
            h.refreshing = true; h.uiRefreshes = h.uiRefreshes + 1
            if ns.AutoSend then ns.AutoSend.GetStatus() end
            h.refreshing = false
        end,
    }
    C_Timer = { After = function(delay, callback) h.timers[#h.timers + 1] = { at = h.now + delay, callback = callback } end }
    function h.advance(delta)
        local target, count = h.now + delta, 0
        while true do
            local nextTimer
            for index, timer in ipairs(h.timers) do
                if timer.at <= target and (not nextTimer or timer.at < h.timers[nextTimer].at) then nextTimer = index end
            end
            if not nextTimer then break end
            local timer = table.remove(h.timers, nextTimer); h.now = timer.at; timer.callback()
            count = count + 1; assert(count < 10000, "Deferred lifecycle work must make progress")
        end
        h.now = target
    end
    CreateFrame = function() return {
        RegisterEvent = function() end,
        SetScript = function(_, script, callback) if script == "OnEvent" then h.handler = callback end end,
    } end
    function h.fire(event, ...) h.handler(nil, event, ...) end
    GetTime = function() return h.now end
    IsLoggedIn = function() return true end
    InCombatLockdown = function() return false end
    IsInGuild = function() return false end
    SlashCmdList, DEFAULT_CHAT_FRAME = {}, { AddMessage = function() end }
    C_FriendList, C_BattleNet, C_Club, C_GuildInfo = nil, nil, nil, nil
    local function editbox(text, recipient)
        return { value = text, GetText = function(self) return self.value end,
            SetText = function(self, value) self.value = value; if recipient and ns.RecipientEdited then ns.RecipientEdited(value, false) end end,
            SetFocus = function() end, ClearFocus = function() end }
    end
    SendMailNameEditBox, SendMailSubjectEditBox, SendMailBodyEditBox = editbox("", true), editbox("Reviewed shipment"), editbox("")
    SendMailFrame = { sendMode = "send", IsShown = function() return not h.tabHidden end }
    local onEnable
    SendMailMailButton = {
        Disable = function() h.disabled = true end,
        Enable = function(self) h.disabled = false; if onEnable then onEnable(self) end end,
        HookScript = function(_, script, callback) if script == "OnEnable" then onEnable = callback end end,
    }
    SendMailFrame_CanSend = function() SendMailMailButton:Enable() end
    SendMailMoney, SendMailCODButton = nil, nil
    GetSendMailMoney, GetSendMailCOD = function() return h.money or 0 end, function() return 0 end
    GetMoney, GetSendMailPrice = function() return 100000 end, function() return 360 end
    ATTACHMENTS_MAX_SEND = 12
    GetCursorInfo = function() if h.cursor then return "item", h.cursor.itemID, h.cursor.link end end
    ClearCursor = function() h.cursor = nil end
    C_Mail = { IsCommandPending = function() return h.pending == true end }
    h.items = {}
    for slot = 1, 13 do
        local record = { key = "0:" .. slot, bagID = 0, slot = slot, itemID = 1000 + slot, count = 20, link = "item:" .. (1000 + slot), guid = "Item-" .. slot }
        h.items[slot], h.slots[slot] = copy(record), copy(record)
    end
    ns.Inventory = { ReadSlot = function(_, _, slot) return copy(h.slots[slot]), false end }
    C_Container = { PickupContainerItem = function(_, slot) h.cursor = h.slots[slot]; h.slots[slot] = nil end }
    ClickSendMailItemButton = function(index)
        local item = h.cursor; h.cursor = nil
        C_Timer.After(0.01, function() h.attachments[index] = item; h.fire("MAIL_SEND_INFO_UPDATE"); h.fire("BAG_UPDATE_DELAYED") end)
    end
    HasSendMailItem = function(index) return h.attachments[index] ~= nil end
    GetSendMailItem = function(index) local item = h.attachments[index]; if item then return "Material", item.itemID, 134400, item.count, 1 end end
    GetSendMailItemLink = function(index) return h.attachments[index] and h.attachments[index].link end
    SendMail = function(name)
        assert(not h.pending, "Only one submitted mail may await confirmation")
        h.sent[#h.sent + 1] = { name = name, count = #h.attachments }; h.pending = true
    end
    assert(loadfile("Postfix/AutoSend.lua"))("Postfix", ns)
    assert(loadfile("Postfix/Core.lua"))("Postfix", ns)
    h.fire("ADDON_LOADED", "Postfix"); h.fire("PLAYER_LOGIN"); h.advance(0.3); h.fire("MAIL_SHOW")
    ns.SelectRecipient(M.FindContact(ns.db, ns.current, h.target.name))
    function h.success(resetBefore)
        h.pending, h.attachments = false, {}
        if resetBefore then SendMailNameEditBox:SetText("") end
        check(ns.selected and ns.selected.key == h.target.key, "Core preserves target through native pre-success recipient reset")
        h.fire("MAIL_SEND_SUCCESS")
        if not resetBefore then SendMailNameEditBox:SetText("") end
        check(ns.selected and ns.selected.key == h.target.key, "Core preserves target through native post-success recipient reset")
    end
    return h
end

for _, resetBefore in ipairs({ true, false }) do
    local h = fixture()
    check(h.ns.AutoSend.Start(h.ns.selected, h.items), "Core selection starts a real thirteen-stack engine queue")
    h.advance(2)
    check(#h.sent == 1 and h.sent[1].count == 12, "Forwarded attachment and bag events submit exactly twelve stacks")
    local originalSelection = h.ns.selected
    h.fire("PLAYER_ENTERING_WORLD"); h.advance(0.3)
    check(h.ns.selected ~= originalSelection and h.ns.selected.key == originalSelection.key, "Selection refresh recreates contact table without changing identity")
    check(h.ns.AutoSend.IsRunning(), "A recreated equivalent selection does not cancel the captured shipment")
    h.fire("SEND_MAIL_MONEY_CHANGED"); h.fire("MAIL_SEND_INFO_UPDATE"); h.fire("BAG_UPDATE_DELAYED"); h.advance(0.3)
    check(#h.sent == 1, "Forwarded unrelated money, attachment and bag updates never acknowledge a send")
    h.success(resetBefore); h.advance(2)
    check(#h.sent == 2 and h.sent[2].count == 1, "Forwarded success safely submits the final single stack")
    check(h.sent[1].name == "Alva Silberschein" and h.sent[2].name == h.sent[1].name, "Both real engine submissions retain the same full First Surname recipient")
    h.success(not resetBefore); h.advance(1)
    check(not h.ns.AutoSend.IsRunning() and h.uiRefreshes > 0, "Completed engine redraws suggestions without recursive lifecycle updates")
end

local h = fixture()
assert(h.ns.AutoSend.Start(h.ns.selected, h.items)); h.advance(2)
SendMailNameEditBox.value = "Another Recipient"
h.ns.RecipientEdited("Another Recipient", true)
check(h.ns.selected == nil and not h.ns.AutoSend.IsRunning(), "A user recipient edit cancels the queue and clears exact Core selection")
h.pending, h.attachments = false, {}; h.fire("MAIL_SEND_SUCCESS"); h.advance(2)
check(#h.sent == 1 and SendMailNameEditBox:GetText() == "Another Recipient", "Late forwarded acknowledgement preserves user input and never resumes shipment")

h = fixture()
assert(h.ns.AutoSend.Start(h.ns.selected, h.items)); h.money = 1; h.fire("SEND_MAIL_MONEY_CHANGED"); h.advance(2)
check(not h.ns.AutoSend.IsRunning() and #h.sent == 0, "Core forwards added draft money to cancellation before any submission")

h = fixture()
assert(h.ns.AutoSend.Start(h.ns.selected, h.items)); h.tabHidden = true; h.advance(1)
check(not h.ns.AutoSend.IsRunning() and #h.sent == 0, "Hiding the send tab cancels through the engine's shown-state guard")

h = fixture()
assert(h.ns.AutoSend.Start(h.ns.selected, h.items)); h.fire("MAIL_CLOSED"); h.advance(2)
check(not h.ns.AutoSend.IsRunning() and #h.sent == 0 and not h.ns.mailOpen and h.ns.selected == nil,
    "Mailbox closure cancels pending attachment work and clears Core selection")
check(h.uiHides > 0, "Mailbox closure hides the suggestions surface")

print("Sending lifecycle: " .. checks .. " assertions passed")
