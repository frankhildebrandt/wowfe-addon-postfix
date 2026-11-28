local _, ns = ...
local A = {}
ns.Automation = A

local session, visit, status = nil, false, ""
local prepare, sendNext

local function refresh()
    if ns.AutomationUI then ns.AutomationUI.Refresh() end
    if ns.SuggestionsUI then ns.SuggestionsUI.Refresh() end
end

local function setStatus(message, report)
    status = message
    if report and DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cffefc76aPostfix:|r " .. ns.Model.DisplayText(message))
    end
    refresh()
end

-- Settings belong to the logged-in sender; other characters keep their own rules.
function A.GetSettings()
    if not ns.db or not ns.current then return { enabled = false, sellGrey = false, sellWorseGear = false, rules = {} } end
    local key = ns.current.key
    local settings = ns.db.automations[key]
    if type(settings) ~= "table" then
        settings = { enabled = false, sellGrey = false, sellWorseGear = false, rules = {}, nextID = 1 }
        ns.db.automations[key] = settings
    end
    if type(settings.rules) ~= "table" then settings.rules = {} end
    return settings
end

function A.IsRunning() return session ~= nil end
function A.GetStatus() return status end

function A.Cancel(reason)
    local current = session
    if not current then return end
    session = nil
    local message = reason or "Automation gestoppt."
    if current.sending and ns.AutoSend.IsRunning() then
        ns.AutoSend.Cancel(message)
        if ns.AutoSend.GetStatus then message = ns.AutoSend.GetStatus() end
    end
    setStatus(message, true)
end

function A.SetEnabled(enabled)
    A.GetSettings().enabled = enabled == true
    if not enabled then A.Cancel("Automatischer Versand deaktiviert.") end
    refresh()
end

function A.SetSellGrey(enabled)
    A.GetSettings().sellGrey = enabled == true
    refresh()
end

function A.SetSellWorseGear(enabled)
    A.GetSettings().sellWorseGear = enabled == true
    refresh()
end

-- Returns all reachable contacts by key and the own characters in list order.
local function recipients()
    local contacts, own = {}, {}
    for _, group in ipairs(ns.Model.BuildGroups(ns.db, ns.current)) do
        for _, contact in ipairs(group.contacts) do
            contacts[contact.key] = contact
            if group.id == "own" then own[#own + 1] = contact end
        end
    end
    return contacts, own
end

-- A per-run view of a saved rule; leveling needs the own characters as
-- redirect candidates without persisting them in the rule.
local function scanContext(rule, own)
    return { id = rule.id, enabled = rule.enabled, recipientKey = rule.recipientKey,
        groups = rule.groups, items = rule.items, candidates = own }
end

-- Splits one rule's claimed items into jobs per final recipient, in first-seen order.
local function addJobs(jobs, contact, context, items)
    local byKey = {}
    for _, item in ipairs(items) do
        local recipient = item.target or contact
        local job = byKey[recipient.key]
        if not job then
            job = { contact = recipient, rule = context, items = {} }
            byKey[recipient.key] = job
            jobs[#jobs + 1] = job
        end
        job.items[#job.items + 1] = item
    end
end

local function integer(value)
    return type(value) == "number" and value > 0 and value <= 2147483647 and value == math.floor(value)
end

-- Copy and validate selections so later UI edits cannot alter a saved rule.
function A.SaveRule(rule)
    if type(rule) ~= "table" or not recipients()[rule.recipientKey] then
        return nil, "Bitte einen verfügbaren Empfänger auswählen."
    end
    local saved = { enabled = rule.enabled ~= false, recipientKey = rule.recipientKey, groups = {}, items = {} }
    local count = 0
    for id, selected in pairs(rule.groups or {}) do
        if selected then
            if not ns.Rules.GroupLabels[id] then return nil, "Ungültige Itemgruppe." end
            saved.groups[id], count = true, count + 1
        end
    end
    for id, selected in pairs(rule.items or {}) do
        if selected then
            id = tonumber(id)
            if not integer(id) then return nil, "Bitte gültige Item-IDs angeben." end
            saved.items[id], count = true, count + 1
        end
    end
    if count == 0 then return nil, "Bitte mindestens eine Gruppe oder ein Item auswählen." end
    local settings, index = A.GetSettings(), nil
    local nextID = integer(settings.nextID) and settings.nextID or 1
    for position, existing in ipairs(settings.rules) do
        if existing.id == rule.id then index = position end
        if integer(existing.id) then nextID = math.max(nextID, existing.id + 1) end
    end
    if rule.id and not index then return nil, "Diese Regel ist nicht mehr vorhanden." end
    A.Cancel("Regeln geändert; laufende Automation gestoppt.")
    saved.id = index and rule.id or nextID
    settings.nextID = index and nextID or nextID + 1
    settings.rules[index or (#settings.rules + 1)] = saved
    refresh()
    return saved
end

function A.DeleteRule(id)
    local rules = A.GetSettings().rules
    for index, rule in ipairs(rules) do
        if rule.id == id then
            A.Cancel("Regel gelöscht; laufende Automation gestoppt.")
            table.remove(rules, index)
            refresh()
            return true
        end
    end
    return false
end

local function textPresent(editbox)
    return editbox and (editbox:GetText() or "") ~= ""
end

local function draftPresent()
    for _, editbox in ipairs({ SendMailNameEditBox, SendMailSubjectEditBox, SendMailBodyEditBox }) do
        if textPresent(editbox) then return true end
    end
    for index = 1, ATTACHMENTS_MAX_SEND or 12 do
        if HasSendMailItem(index) then return true end
    end
    return (GetSendMailMoney() or 0) ~= 0 or (GetSendMailCOD() or 0) ~= 0
        or (SendMailCODButton and SendMailCODButton:GetChecked())
        or (SendMailMoney and MoneyInputFrame_GetCopper and MoneyInputFrame_GetCopper(SendMailMoney) ~= 0)
end

local function guard(current)
    if session ~= current then return false end
    if not ns.mailOpen or not A.GetSettings().enabled or InCombatLockdown() then
        A.Cancel("Briefkasten geschlossen, Automation deaktiviert oder im Kampf; Versand gestoppt.")
        return false
    end
    return true
end

local function later(current, callback)
    C_Timer.After(0.2, function()
        if session == current then
            local ok, message = pcall(callback, current)
            if not ok then A.Cancel("Fehler beim automatischen Versand: " .. tostring(message)) end
        end
    end)
end

sendNext = function(current)
    if not guard(current) then return end
    local job = current.jobs[current.index]
    if not job then
        session = nil
        setStatus(current.stacks .. " Stapel automatisch versendet (" .. #current.jobs .. " Sendungen).", true)
        return
    end
    if not SendMailFrame:IsShown() then A.Cancel("Versandreiter verlassen; Automation gestoppt."); return end
    -- Every later target is reached only after the previous server-confirmed send.
    ns.SelectRecipient(job.contact)
    SendMailSubjectEditBox:SetText("Postfix: Automatischer Versand")
    current.sending = true
    setStatus("Sendung " .. current.index .. "/" .. #current.jobs .. " an " .. job.contact.name .. " …")
    local success, message = ns.AutoSend.Start(job.contact, job.items, {
        rule = job.rule,
        onComplete = function(completed, result)
            if session ~= current then return end
            current.sending = false
            if not completed then A.Cancel(result); return end
            current.stacks = current.stacks + #job.items
            current.index = current.index + 1
            sendNext(current)
        end,
    })
    if not success and session == current then A.Cancel(message) end
end

prepare = function(current)
    if not guard(current) then return end
    if not MailFrame or not MailFrame:IsShown() or (C_Mail and C_Mail.IsCommandPending and C_Mail.IsCommandPending()) then
        if GetTime() >= current.deadline then A.Cancel("Postfenster ist noch nicht bereit; Automation gestoppt.")
        else later(current, prepare) end
        return
    end
    if GetCursorInfo() or draftPresent() or ns.AutoSend.IsRunning() then
        A.Cancel("Vorhandener Briefentwurf, belegter Mauszeiger oder laufender Versand; Automation übersprungen.")
        return
    end
    local contacts, own = recipients()
    local jobs, claimed, pending, activeRules = {}, {}, false, 0
    for _, rule in ipairs(A.GetSettings().rules) do
        if rule.enabled then
            activeRules = activeRules + 1
            local contact = contacts[rule.recipientKey]
            if not contact then A.Cancel("Ein Regelempfänger ist nicht verfügbar; bitte die Regeln prüfen."); return end
            local context = scanContext(rule, own)
            local scan, items = ns.Inventory.Scan(contact, context), {}
            pending = pending or scan.pending
            for _, group in ipairs(scan.groups) do
                for _, item in ipairs(group.items) do
                    local key = item.bagID .. ":" .. item.slot
                    if not claimed[key] then
                        claimed[key] = true
                        items[#items + 1] = item
                    end
                end
            end
            addJobs(jobs, contact, context, items)
        end
    end
    if pending then
        if GetTime() >= current.deadline then A.Cancel("Itemdaten noch nicht verfügbar; bitte den Briefkasten erneut öffnen.")
        else later(current, prepare) end
        return
    end
    if #jobs == 0 then
        session = nil
        setStatus(activeRules == 0 and "Keine aktiven Versandregeln für diesen Absender."
            or ("Keine versendbaren Items für " .. activeRules .. " aktive Versandregeln gefunden."), true)
        return
    end
    -- Native mailbox opening selects Inbox first; switch only after it has settled.
    if not SendMailFrame:IsShown() then
        if type(MailFrameTab_OnClick) ~= "function" then A.Cancel("Versandreiter konnte nicht geöffnet werden."); return end
        MailFrameTab_OnClick(nil, 2)
    end
    current.jobs, current.index, current.stacks = jobs, 1, 0
    sendNext(current)
end

-- A mailbox visit triggers at most one run, even if bags or item data change later.
function A.OnEvent(event)
    if event == "MAIL_CLOSED" then
        visit = false
        A.Cancel("Briefkasten geschlossen; Automation gestoppt.")
    elseif event == "PLAYER_REGEN_DISABLED" then
        A.Cancel("Im Kampf; Automation gestoppt.")
    elseif event == "MAIL_SHOW" and not visit then
        visit = true
        if not A.GetSettings().enabled then return end
        if not ns.AutoSend or not ns.Inventory or not C_Timer or not GetTime then return end
        session = { deadline = GetTime() + 5 }
        setStatus("Versandregeln für " .. ns.current.name .. " werden geprüft …", true)
        later(session, prepare)
    end
end
