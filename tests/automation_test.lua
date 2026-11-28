local assertions = 0
local function check(condition, message)
    assertions = assertions + 1
    assert(condition, message)
end

local function fixture(options)
    options = options or {}
    local h = { now = 0, timers = {}, starts = {}, selections = {}, messages = {}, scans = 0, cancels = 0 }
    local ns = { mailOpen = true }
    h.ns = ns
    assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
    assert(loadfile("Postfix/Rules.lua"))("Postfix", ns)
    ns.db = ns.Model.NewDatabase(options.db)
    ns.current = ns.Model.SaveCharacter(ns.db, { name = "Sender Prime", realm = "Forever", realmID = 93, faction = "Alliance" })
    h.first = ns.Model.SaveCharacter(ns.db, { name = "Alva Goldschein", realm = "Forever", realmID = 93, faction = "Alliance" })
    h.second = ns.Model.SaveCharacter(ns.db, { name = "Borin Eisenhand", realm = "Forever", realmID = 93, faction = "Alliance" })
    local function editbox(value)
        return {
            value = value or "",
            GetText = function(self) return self.value end,
            SetText = function(self, text) self.value = text end,
        }
    end
    SendMailNameEditBox = editbox(options.name)
    SendMailSubjectEditBox = editbox(options.subject)
    SendMailBodyEditBox = editbox(options.body)
    SendMailCODButton = { GetChecked = function() return options.codChecked == true end }
    SendMailMoney = {}
    MoneyInputFrame_GetCopper = function() return options.draftMoney or 0 end
    GetSendMailMoney = function() return options.money or 0 end
    GetSendMailCOD = function() return options.cod or 0 end
    HasSendMailItem = function(index) return options.attachment == index end
    ATTACHMENTS_MAX_SEND = 12
    local sendTab = options.sendTab == true
    MailFrame = { IsShown = function() return options.frameShown ~= false end }
    SendMailFrame = { IsShown = function() return sendTab end }
    MailFrameTab_OnClick = function(_, index)
        check(index == 2, "Only switch to the native send-mail tab")
        h.tabClicks = (h.tabClicks or 0) + 1
        sendTab = true
    end
    GetTime = function() return h.now end
    InCombatLockdown = function() return options.combat == true end
    GetCursorInfo = function() if options.cursor then return "item", 123 end end
    C_Mail = { IsCommandPending = function() return options.commandPending == true end }
    C_Timer = { After = function(delay, callback)
        h.timers[#h.timers + 1] = { at = h.now + delay, callback = callback }
    end }
    DEFAULT_CHAT_FRAME = { AddMessage = function(_, message) h.messages[#h.messages + 1] = message end }
    ns.AutomationUI = { Refresh = function() h.refreshes = (h.refreshes or 0) + 1 end }
    ns.SelectRecipient = function(contact)
        ns.selected = contact
        h.selections[#h.selections + 1] = contact.key
        SendMailNameEditBox:SetText(contact.name)
    end
    h.inventory = {}
    ns.Inventory = { Scan = function(contact, rule)
        h.scans = h.scans + 1
        if h.scan then return h.scan(contact, rule) end
        return { groups = { { items = h.inventory[rule.id] or {} } }, pending = false }
    end }
    h.manualRunning = options.manualRunning == true
    ns.AutoSend = {
        IsRunning = function() return h.running or h.manualRunning end,
        Start = function(contact, items, settings)
            h.starts[#h.starts + 1] = { contact = contact, items = items, settings = settings }
            if options.startFailure then return false, "Start rejected" end
            check(not h.running, "Never start another target while its predecessor is still running")
            h.running, h.completion = true, settings.onComplete
            return true
        end,
        Cancel = function(reason)
            h.cancels = h.cancels + 1
            h.running = false
            local callback = h.completion
            h.completion = nil
            if callback then callback(false, reason) end
        end,
    }
    assert(loadfile("Postfix/Automation.lua"))("Postfix", ns)
    h.A = ns.Automation
    function h.advance(seconds)
        local target, steps = h.now + seconds, 0
        while true do
            local nextIndex
            for index, timer in ipairs(h.timers) do
                if timer.at <= target and (not nextIndex or timer.at < h.timers[nextIndex].at) then nextIndex = index end
            end
            if not nextIndex then break end
            local timer = table.remove(h.timers, nextIndex)
            h.now = timer.at
            timer.callback()
            steps = steps + 1
            assert(steps < 1000, "Timers must terminate")
        end
        h.now = target
    end
    function h.rule(contact, changes)
        local rule = { recipientKey = (contact or h.first).key, groups = { cloth = true }, items = {} }
        for key, value in pairs(changes or {}) do rule[key] = value end
        return assert(h.A.SaveRule(rule))
    end
    function h.item(slot, id)
        return { key = "0:" .. slot, bagID = 0, slot = slot, itemID = id or 2589, count = 20 }
    end
    function h.open()
        ns.mailOpen = true
        h.A.OnEvent("MAIL_SHOW")
    end
    function h.close()
        ns.mailOpen = false
        h.A.OnEvent("MAIL_CLOSED")
    end
    function h.complete(success)
        check(h.running, "Completion requires an active send")
        h.running = false
        local callback = h.completion
        h.completion = nil
        SendMailSubjectEditBox:SetText("")
        SendMailBodyEditBox:SetText("")
        callback(success ~= false, success == false and "Send failed" or "Sent")
    end
    return h
end

local h = fixture()
check(not h.A.GetSettings().enabled and not h.A.GetSettings().sellGrey
    and h.A.GetSettings().sellWorseGear == false and #h.A.GetSettings().rules == 0,
    "Mail automation and both sale options default to disabled with no rules")
h.open()
h.advance(10)
check(#h.starts == 0 and not h.A.IsRunning(), "Disabled automation never sends on mailbox opening")
h.A.SetSellGrey(true)
check(h.A.GetSettings().sellGrey and not h.A.GetSettings().enabled, "Grey-item sale is independent of mail automation")
h.A.SetSellWorseGear(true)
check(h.A.GetSettings().sellWorseGear and h.A.GetSettings().sellGrey and not h.A.GetSettings().enabled,
    "Worse equipment sale can be enabled independently of mail automation")
h.A.SetSellGrey(false)
check(h.A.GetSettings().sellWorseGear and not h.A.GetSettings().sellGrey,
    "Worse equipment sale remains enabled without grey-item sale")
h.A.SetSellGrey(true)
h.A.SetEnabled(true)
check(h.A.GetSettings().sellGrey and h.A.GetSettings().enabled, "Both settings can independently stay enabled")
local originalKey = h.ns.current.key
local settings = h.A.GetSettings()
h.ns.current = h.first
check(h.A.GetSettings() ~= settings and not h.A.GetSettings().enabled and not h.A.GetSettings().sellGrey
    and not h.A.GetSettings().sellWorseGear,
    "Another sender receives separate disabled settings")
h.ns.current = h.ns.db.characters[originalKey]
check(h.A.GetSettings() == settings and settings.sellGrey and settings.sellWorseGear and settings.enabled,
    "Switching back restores sender settings")
local reloadedSettings = fixture({ db = h.ns.db }).A.GetSettings()
check(reloadedSettings.sellWorseGear and reloadedSettings.sellGrey,
    "Reloading the saved database preserves both sale options")
settings.sellWorseGear = nil
check(not h.A.GetSettings().sellWorseGear, "Existing settings without the new option remain opt-in")
h.A.SetSellWorseGear(true)
h.A.SetSellWorseGear(false)
check(not h.A.GetSettings().sellWorseGear and h.A.GetSettings().sellGrey,
    "Disabling worse equipment sale preserves grey-item sale")

h = fixture()
local input = { recipientKey = h.first.key, groups = { cloth = true }, items = { [2589] = true } }
local saved = assert(h.A.SaveRule(input))
input.groups.cloth, input.items[2589] = nil, nil
check(saved.enabled and saved.groups.cloth and saved.items[2589], "Saving copies selected groups and item IDs")
local second = h.rule(h.second)
check(saved.id ~= second.id and #h.A.GetSettings().rules == 2, "New rules receive distinct persistent IDs")
local edited = assert(h.A.SaveRule({ id = saved.id, recipientKey = h.second.key, enabled = false, items = { [765] = true } }))
check(edited.id == saved.id and not edited.enabled and edited.items[765] and #h.A.GetSettings().rules == 2,
    "Editing preserves rule order and identity while replacing its selections")
check(h.A.GetSettings().rules[1] == edited, "Rule priority remains its saved list position")
check(h.A.DeleteRule(saved.id) and #h.A.GetSettings().rules == 1 and not h.A.DeleteRule(saved.id),
    "Deleting removes only the specified rule and reports missing IDs")
local third = h.rule()
check(third.id > second.id, "Deleted IDs are never reused for a new rule")
local reload = fixture({ db = h.ns.db })
check(#reload.A.GetSettings().rules == 2 and reload.A.GetSettings().rules[1].id == second.id,
    "Existing database reload keeps sender rules and their ordering")
local disenchantRule = assert(h.A.SaveRule({ recipientKey = h.first.key, groups = { disenchant = true } }))
check(disenchantRule.groups.disenchant and not next(disenchantRule.items),
    "Disenchant equipment can be selected as a whole automation group without individual item IDs")
local disenchantReload = fixture({ db = h.ns.db }).A.GetSettings()
check(disenchantReload.rules[3].groups.disenchant, "Reload preserves the opt-in disenchant group")
for label, invalid in pairs({
    recipient = { recipientKey = "missing", groups = { cloth = true } },
    self = { recipientKey = h.ns.current.key, groups = { cloth = true } },
    empty = { recipientKey = h.first.key },
    group = { recipientKey = h.first.key, groups = { missing = true } },
    negativeID = { recipientKey = h.first.key, items = { [-1] = true } },
    fractionalID = { recipientKey = h.first.key, items = { [1.5] = true } },
    stale = { id = 1000, recipientKey = h.first.key, groups = { cloth = true } },
}) do
    local rejected, message = h.A.SaveRule(invalid)
    check(not rejected and type(message) == "string", "Reject invalid rule: " .. label)
end

h = fixture()
local firstRule, secondRule = h.rule(), h.rule(h.second)
h.inventory[firstRule.id] = { h.item(1), h.item(2) }
h.inventory[secondRule.id] = { h.item(2), h.item(3, 765) }
h.A.SetEnabled(true)
h.open()
check(h.A.IsRunning() and #h.starts == 0, "Mailbox run waits for the native mailbox opening to settle")
h.advance(0.3)
check(#h.starts == 1 and h.tabClicks == 1 and h.starts[1].contact.key == h.first.key,
    "Opening Inbox automatically switches to Send and starts the first target")
check(#h.starts[1].items == 2 and h.starts[1].settings.rule.id == firstRule.id,
    "First target carries its original rule for per-item revalidation")
h.advance(20)
check(#h.starts == 1, "Later recipients wait for confirmed completion rather than elapsed time")
h.complete()
check(#h.starts == 2 and h.starts[2].contact.key == h.second.key and #h.starts[2].items == 1
    and h.starts[2].items[1].slot == 3, "First matching rule claims each physical slot once across recipients")
h.complete()
check(not h.A.IsRunning() and h.A.GetStatus():find("3 Stapel", 1, true), "All confirmed jobs finish with the total sent stack count")
h.open()
h.A.OnEvent("BAG_UPDATE_DELAYED")
h.A.OnEvent("GET_ITEM_INFO_RECEIVED")
h.advance(10)
check(#h.starts == 2, "Repeated mailbox, bag and item events cannot send twice in one visit")
h.close()
SendMailNameEditBox:SetText("")
h.open()
h.advance(0.3)
check(#h.starts == 3, "A fresh mailbox visit can run the saved rules again")
h.A.Cancel()

h = fixture()
firstRule = h.rule()
h.A.SetEnabled(true)
local pending = true
h.scan = function() return { pending = pending, groups = { { items = { h.item(1) } } } } end
h.open()
h.advance(1)
check(h.A.IsRunning() and #h.starts == 0 and h.scans > 1, "Pending metadata is retried before committing any mail")
pending = false
h.advance(0.3)
check(#h.starts == 1, "Loaded metadata lets the original visit proceed once")
h.A.Cancel()

h = fixture()
h.rule()
h.A.SetEnabled(true)
h.scan = function() return { pending = true, groups = {} } end
h.open()
h.advance(10)
check(not h.A.IsRunning() and #h.starts == 0 and h.A.GetStatus():find("Itemdaten", 1, true),
    "Unloaded metadata stops after a bounded wait without sending partial jobs")

for label, options in pairs({
    address = { name = "Manual Recipient" }, subject = { subject = "My letter" }, body = { body = "Private message" },
    attachment = { attachment = 12 }, money = { money = 1 }, cod = { cod = 1 },
    checkedCOD = { codChecked = true }, draftMoney = { draftMoney = 1 }, cursor = { cursor = true },
    existingQueue = { manualRunning = true },
}) do
    h = fixture(options)
    firstRule = h.rule()
    h.inventory[firstRule.id] = { h.item(1) }
    h.A.SetEnabled(true)
    h.open()
    h.advance(1)
    check(not h.A.IsRunning() and #h.starts == 0 and #h.selections == 0 and not h.tabClicks,
        "Preserve initial user draft or occupied state: " .. label)
    check(SendMailNameEditBox:GetText() == (options.name or "")
        and SendMailSubjectEditBox:GetText() == (options.subject or "")
        and SendMailBodyEditBox:GetText() == (options.body or ""), "Preserve draft text: " .. label)
end

for _, action in ipairs({ "close", "combat", "disable", "edit", "delete" }) do
    h = fixture()
    firstRule, secondRule = h.rule(), h.rule(h.second)
    h.inventory[firstRule.id], h.inventory[secondRule.id] = { h.item(1) }, { h.item(2) }
    h.A.SetEnabled(true)
    h.open()
    h.advance(0.3)
    local oldCompletion = h.completion
    if action == "close" then h.close()
    elseif action == "combat" then h.A.OnEvent("PLAYER_REGEN_DISABLED")
    elseif action == "disable" then h.A.SetEnabled(false)
    elseif action == "edit" then h.A.SaveRule(firstRule)
    elseif action == "delete" then h.A.DeleteRule(firstRule.id) end
    check(not h.A.IsRunning() and h.cancels == 1, "Cancel active engine on " .. action)
    oldCompletion(true, "Late success")
    h.advance(10)
    check(#h.starts == 1, "Late completion cannot resume a cancelled run after " .. action)
end

h = fixture()
firstRule = h.rule()
h.inventory[firstRule.id] = { h.item(1) }
h.A.SetEnabled(true)
h.open()
h.close()
h.advance(1)
check(#h.starts == 0 and not h.A.IsRunning(), "Closing before deferred preparation cancels its callback")

h = fixture({ combat = true })
firstRule = h.rule()
h.inventory[firstRule.id] = { h.item(1) }
h.A.SetEnabled(true)
h.open()
h.advance(1)
check(#h.starts == 0 and not h.A.IsRunning(), "Combat prevents an initial automatic send")

h = fixture()
firstRule = h.rule()
h.inventory[firstRule.id] = { h.item(1) }
h.A.SetEnabled(true)
h.ns.db.characters[h.first.key] = nil
h.open()
h.advance(1)
check(#h.starts == 0 and not h.A.IsRunning() and h.A.GetStatus():find("nicht verfügbar", 1, true),
    "A disappeared recipient stops the whole plan instead of choosing a fallback")

for _, startFailure in ipairs({ false, true }) do
    h = fixture({ startFailure = startFailure })
    firstRule, secondRule = h.rule(), h.rule(h.second)
    h.inventory[firstRule.id], h.inventory[secondRule.id] = { h.item(1) }, { h.item(2) }
    h.A.SetEnabled(true)
    h.open()
    h.advance(0.3)
    if not startFailure then h.complete(false) end
    h.advance(10)
    check(#h.starts == 1 and not h.A.IsRunning(), "Failed queue start or failed send prevents later recipients")
end

for _, state in ipairs({ "empty", "unmatched", "disabled" }) do
    h = fixture()
    if state ~= "empty" then
        firstRule = h.rule(nil, { enabled = state ~= "disabled" })
        if state == "disabled" then h.inventory[firstRule.id] = { h.item(1) } end
    end
    h.A.SetEnabled(true)
    h.open()
    h.advance(1)
    check(#h.starts == 0 and not h.A.IsRunning() and not h.tabClicks,
        "No unnecessary tab changes or sends for " .. state .. " rules")
    check(#h.messages >= 2 and h.messages[1]:find("werden geprüft", 1, true)
        and h.messages[#h.messages]:find(state == "unmatched" and "Keine versendbaren Items" or "Keine aktiven Versandregeln", 1, true),
        "Start and non-sending outcome are visible in chat for " .. state .. " rules")
end

h = fixture()
h.rule(); h.A.SetEnabled(true)
h.scan = function() error("unreadable inventory") end
h.open(); h.advance(1)
check(not h.A.IsRunning() and #h.starts == 0 and h.messages[#h.messages]:find("unreadable inventory", 1, true),
    "A runtime failure reports its cause and clears the automation session without sending")

h = fixture()
local levelRule = h.rule(h.first, { groups = { leveling = true } })
h.A.SetEnabled(true)
local seenContext
h.scan = function(_, context)
    seenContext = context
    local redirected = h.item(1)
    redirected.target = h.ns.Model.FindContact(h.ns.db, h.ns.current, h.second.name)
    return { pending = false, groups = { { items = { redirected, h.item(2), h.item(3) } } } }
end
h.open()
h.advance(0.3)
local candidateKeys = {}
for _, candidate in ipairs(seenContext.candidates or {}) do candidateKeys[candidate.key] = true end
check(candidateKeys[h.first.key] and candidateKeys[h.second.key] and not candidateKeys[h.ns.current.key],
    "Leveling scans receive the own alts (without the sender) as redirect candidates")
check(seenContext.id == levelRule.id and h.A.GetSettings().rules[1].candidates == nil,
    "Candidates live in a run context and are never saved into the rule")
check(#h.starts == 1 and h.starts[1].contact.key == h.second.key and #h.starts[1].items == 1,
    "Redirected leveling items are mailed to the alt that still needs them")
h.complete()
check(#h.starts == 2 and h.starts[2].contact.key == h.first.key and #h.starts[2].items == 2,
    "The rest of the rule still goes to the rule recipient after the redirect is confirmed")
h.complete()
check(h.A.GetStatus():find("2 Sendungen", 1, true), "Final status counts shipments per recipient")
print("Automation: " .. assertions .. " assertions passed")
