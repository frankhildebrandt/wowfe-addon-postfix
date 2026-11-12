local _, ns = ...
local A = {}
ns.AutoSend = A

local run, serial, status, flightLock = nil, 0, "", nil
local hookedButtons = {}
local ATTACH_TIMEOUT, SEND_TIMEOUT = 6, 20
local advance

local function clock() return GetTime() end
local function limit() return ATTACHMENTS_MAX_SEND or 12 end
local function shown() return ns.mailOpen and SendMailFrame and SendMailFrame:IsShown() end
local function notify()
    if ns.SuggestionsUI then ns.SuggestionsUI.Refresh() end
end
local function setStatus(message)
    status = message
    notify()
end
local function moneyPresent()
    return (GetSendMailMoney() or 0) ~= 0 or (GetSendMailCOD() or 0) ~= 0
        or (SendMailCODButton and SendMailCODButton:GetChecked())
        or (SendMailMoney and MoneyInputFrame_GetCopper and MoneyInputFrame_GetCopper(SendMailMoney) ~= 0)
end
local function anyAttachment()
    for index = 1, limit() do if HasSendMailItem(index) then return true end end
    return false
end
local function moneyChanged(r)
    if r.editingMoney then return false end
    local expected = r.mailMoney or 0
    local amount = GetSendMailMoney() or 0
    -- The native frame may clear its draft before our success handler runs.
    if r.state == "await_success" and amount == 0 then expected = 0 end
    return amount ~= expected or (GetSendMailCOD() or 0) ~= 0
        or (SendMailCODButton and SendMailCODButton:GetChecked())
        or (SendMailMoney and MoneyInputFrame_GetCopper and MoneyInputFrame_GetCopper(SendMailMoney) ~= 0)
end
local function commandPending()
    return C_Mail and C_Mail.IsCommandPending and C_Mail.IsCommandPending()
end
local function itemLink(link)
    return type(link) == "string" and (link:match("|H(item:.-)|h") or link) or nil
end
local function sameItem(left, right)
    return left and right and left.itemID == right.itemID and left.count == right.count
        and itemLink(left.link) == itemLink(right.link)
        and (not left.guid or not right.guid or left.guid == right.guid)
end
local function sourceMatches(expected, live)
    if not live then return false end
    local source = {}
    for key, value in pairs(expected) do source[key] = value end
    source.count = expected.sourceCount or expected.count
    return sameItem(source, live)
end
local function recipientMatches(r, text)
    return ns.Model.CharacterKey(text or "", r.contact.realm, r.contact.realmID) == r.contact.key
end
local function recipientText() return SendMailNameEditBox:GetText() or "" end
local function restoreRecipient(r)
    r.editing = true
    SendMailNameEditBox:SetText(r.contact.mailName or r.contact.name)
    r.editing = false
end

local function lockNativeButton()
    local button = SendMailMailButton
    if not button then return end
    if not hookedButtons[button] and button.HookScript then
        hookedButtons[button] = true
        -- Native draft edits can enable this button again while a queue runs.
        button:HookScript("OnEnable", function(self)
            if run or flightLock then self:Disable() end
        end)
    end
    button:Disable()
end

local function unlockNativeButton()
    if run or flightLock then return end
    if SendMailFrame_CanSend then SendMailFrame_CanSend()
    elseif SendMailMailButton and SendMailMailButton.Enable then SendMailMailButton:Enable() end
end

function A.IsRunning() return run ~= nil end
function A.GetStatus() return status end

function A.Cancel(reason)
    local r = run
    if not r then return end
    run = nil
    serial = serial + 1
    -- Clear only an item this engine just picked up; never touch a user cursor.
    if r.ownsCursor then ClearCursor() end
    local message = reason or "Versand gestoppt."
    if r.submitted then
        flightLock = r
        message = message .. " Der gestartete Brief kann noch zugestellt werden."
    end
    if r.sentMails > 0 then
        message = message .. " Bereits bestätigt: " .. r.sentStacks .. " Stapel in " .. r.sentMails .. " Briefen."
    end
    unlockNativeButton()
    setStatus(message)
    if r.onComplete then r.onComplete(false, message) end
end

-- Blizzard clears the address during MAIL_SEND_SUCCESS. A user edit, including
-- deleting the address, cancels the remaining queue instead of being restored.
function A.RecipientEdited(text, userInput)
    local r = run
    if not r or r.editing then return false end
    if text == "" and not userInput and (r.state == "await_success" or r.state == "settle") then return true end
    if not recipientMatches(r, text) then A.Cancel("Empfänger geändert; Versand gestoppt.") end
    return false
end

local function schedule(r, delay)
    if run ~= r or r.scheduled then return end
    r.scheduled = true
    C_Timer.After(delay or 0.1, function()
        r.scheduled = false
        if run == r then advance(r) end
    end)
end

local function guard(r)
    if not shown() then return "Postfenster geschlossen; Versand gestoppt." end
    if InCombatLockdown() then return "Im Kampf; Versand gestoppt." end
    if not ns.selected or ns.selected.key ~= r.contact.key then return "Empfänger geändert; Versand gestoppt." end
    if moneyChanged(r) then return "Geld oder Nachnahme im Brief verändert; Versand gestoppt." end
    if r.state ~= "await_success" and r.state ~= "settle" and not recipientMatches(r, recipientText()) then
        return "Empfänger geändert; Versand gestoppt."
    end
    if GetCursorInfo() and not r.ownsCursor then return "Der Mauszeiger hält einen Gegenstand; Versand gestoppt." end
end

local function attachmentMatches(index, record)
    if not HasSendMailItem(index) then return false end
    local _, id, _, count = GetSendMailItem(index)
    return id == record.itemID and count == record.count
        and itemLink(GetSendMailItemLink(index)) == itemLink(record.link)
end

local function attachmentDataReady(index)
    if not HasSendMailItem(index) then return false end
    local _, id, _, count = GetSendMailItem(index)
    return type(id) == "number" and type(count) == "number" and type(GetSendMailItemLink(index)) == "string"
end

local function validateBatch(r)
    for index = 1, limit() do
        local expected = r.batch[index]
        if expected then
            if not attachmentMatches(index, expected) then return false end
        elseif HasSendMailItem(index) then return false end
    end
    return true
end

local function progress(r)
    setStatus("Brief " .. (r.sentMails + 1) .. "/" .. r.totalMails .. " · " .. #r.batch .. " Stapel angehängt")
end

advance = function(r)
    if run ~= r then return end
    local errorMessage = guard(r)
    if errorMessage then A.Cancel(errorMessage); return end
    if r.state == "await_success" then
        if clock() >= r.deadline then
            A.Cancel("Keine Sendebestätigung erhalten. Bitte den Versandstatus prüfen; es wird nicht erneut gesendet.")
        else schedule(r, 0.2) end
        return
    end
    if r.state == "settle" then
        if anyAttachment() or commandPending() then
            if clock() >= r.deadline then A.Cancel("Postfenster noch beschäftigt; weitere Briefe gestoppt.")
            else schedule(r, 0.2) end
            return
        end
        restoreRecipient(r)
        if r.nextIndex > #r.items then
            run = nil
            unlockNativeButton()
            local message = r.sentStacks .. " Stapel in " .. r.sentMails .. " Briefen an " .. r.contact.name .. " versendet."
            setStatus(message)
            if r.onComplete then r.onComplete(true, message) end
            return
        end
        r.state, r.batch, r.deadline = "attach", {}, clock() + ATTACH_TIMEOUT
    end
    if r.state == "verify" then
        if attachmentMatches(r.waiting.index, r.waiting.record) then
            r.batch[#r.batch + 1] = r.waiting.record
            r.nextIndex = r.nextIndex + 1
            r.waiting, r.state, r.deadline = nil, "attach", clock() + ATTACH_TIMEOUT
            progress(r)
        elseif attachmentDataReady(r.waiting.index) then
            A.Cancel("Ein Anhang wurde verändert; Versand gestoppt."); return
        elseif clock() >= r.deadline then
            A.Cancel("Gegenstand konnte nicht angehängt werden; Versand gestoppt."); return
        else schedule(r); return end
    end
    if commandPending() then
        if clock() >= r.deadline then A.Cancel("Postdienst beschäftigt; Versand gestoppt.") else schedule(r) end
        return
    end
    if #r.batch == limit() or r.nextIndex > #r.items then
        if #r.batch == 0 or not validateBatch(r) then A.Cancel("Anhänge verändert; Versand gestoppt."); return end
        local price = GetSendMailPrice()
        if type(price) ~= "number" or price < 0 or GetMoney() < price + (r.sentMails == 0 and r.money or 0) then
            A.Cancel("Nicht genug Geld für Betrag und Porto; Versand gestoppt."); return
        end
        if r.sentMails == 0 and r.money > 0 then
            r.mailMoney, r.editingMoney = r.money, true
            local ok = pcall(SetSendMailMoney, r.money)
            r.editingMoney = false
            if not ok or moneyChanged(r) or GetSendMailMoney() ~= r.money then
                A.Cancel("Geld konnte nicht beigefügt werden; Versand gestoppt."); return
            end
        end
        if run ~= r then return end
        local subject = r.subject ~= "" and r.subject or "Postfix: Berufsmaterialien"
        if r.totalMails > 1 then subject = subject .. " (" .. (r.sentMails + 1) .. "/" .. r.totalMails .. ")" end
        SendMailSubjectEditBox:SetText(subject)
        if SendMailBodyEditBox then SendMailBodyEditBox:SetText(r.body) end
        if run ~= r then return end
        r.state, r.deadline = "await_success", clock() + SEND_TIMEOUT
        r.submitted = true
        setStatus("Brief " .. (r.sentMails + 1) .. "/" .. r.totalMails .. " wird versendet …")
        -- A send is submitted once. Only MAIL_SEND_SUCCESS can advance it.
        local ok = pcall(SendMail, r.contact.mailName or r.contact.name, subject, r.body)
        if not ok then
            r.submitted = false
            A.Cancel("Blizzard hat den Versand blockiert. Anhänge bitte manuell prüfen.")
        else schedule(r, 0.2) end
        return
    end
    local expected = r.items[r.nextIndex]
    local live = ns.Inventory.ReadSlot(r.contact, expected.bagID, expected.slot, r.rule)
    if not sourceMatches(expected, live) then
        A.Cancel("Tascheninhalt oder Eignung verändert; bitte die Auswahl neu prüfen."); return
    end
    -- Validate every earlier attachment before adding another one.
    if not validateBatch(r) then A.Cancel("Anhänge verändert; Versand gestoppt."); return end
    r.state, r.deadline = "verify", clock() + ATTACH_TIMEOUT
    r.waiting = { index = #r.batch + 1, record = expected }
    r.ownsCursor = true
    local ok = pcall(function()
        if expected.sourceCount and expected.count < expected.sourceCount then
            C_Container.SplitContainerItem(expected.bagID, expected.slot, expected.count)
        else C_Container.PickupContainerItem(expected.bagID, expected.slot) end
        local kind, id = GetCursorInfo()
        if kind ~= "item" or id ~= expected.itemID then error("Unexpected cursor item") end
        ClickSendMailItemButton(r.waiting.index)
    end)
    if GetCursorInfo() then
        ClearCursor()
        ok = false
    end
    r.ownsCursor = false
    if not ok then
        A.Cancel("Gegenstand konnte nicht angehängt werden; Versand gestoppt."); return
    end
    schedule(r)
end

function A.Start(contact, items, options)
    options = options or {}
    if run then return false, "Ein Versand läuft bereits." end
    if flightLock then return false, "Der vorige Versand ist noch ungeklärt. Bitte das Postfenster erneut öffnen." end
    for _, name in ipairs({ "GetTime", "GetCursorInfo", "ClearCursor", "HasSendMailItem", "GetSendMailItem",
        "GetSendMailItemLink", "GetSendMailMoney", "GetSendMailCOD", "GetSendMailPrice", "GetMoney",
        "ClickSendMailItemButton", "SendMail" }) do
        if type(_G[name]) ~= "function" then return false, "Versandschnittstelle fehlt: " .. name end
    end
    if not C_Container or not C_Container.PickupContainerItem or not ns.Inventory then return false, "Taschenschnittstelle fehlt." end
    if not shown() then return false, "Bitte „Post senden“ am Briefkasten öffnen." end
    if InCombatLockdown() then return false, "Im Kampf ist Auto-Senden nicht verfügbar." end
    if not contact or not contact.key or not ns.selected or ns.selected.key ~= contact.key then return false, "Bitte einen Empfänger auswählen." end
    if not recipientMatches({ contact = contact }, recipientText()) then return false, "Empfänger und Auswahl stimmen nicht überein." end
    if GetCursorInfo() then return false, "Bitte zuerst den Gegenstand am Mauszeiger ablegen." end
    if anyAttachment() then return false, "Der Brief enthält bereits Anhänge. Bitte zuerst senden oder entfernen." end
    if moneyPresent() then return false, "Bitte Geld und Nachnahme aus dem Brief entfernen." end
    if SendMailFrame.sendMode == "reply" then return false, "Für Auto-Senden bitte einen neuen Brief öffnen." end
    if commandPending() then return false, "Der Postdienst ist noch beschäftigt." end
    if type(items) ~= "table" or #items == 0 then return false, "Bitte Gegenstände auswählen." end
    local money = options.money or 0
    if type(money) ~= "number" or money < 0 or money > 9999999999 or money % 1 ~= 0 then return false, "Ungültiger Geldbetrag." end
    if money > 0 and type(SetSendMailMoney) ~= "function" then return false, "Geldversand nicht verfügbar." end
    local queue, seen = {}, {}
    for _, record in ipairs(items) do
        local key = tostring(record.bagID) .. ":" .. tostring(record.slot)
        if seen[key] then return false, "Ein Gegenstand ist doppelt ausgewählt." end
        local live = ns.Inventory.ReadSlot(contact, record.bagID, record.slot, options.rule)
        if not sourceMatches(record, live) then return false, "Tascheninhalt verändert; bitte die Auswahl neu prüfen." end
        if type(record.count) ~= "number" or record.count < 1 or record.count % 1 ~= 0 or record.count > live.count then
            return false, "Ungültige Materialmenge."
        end
        if record.count < live.count and type(C_Container.SplitContainerItem) ~= "function" then return false, "Stapelteilung nicht verfügbar." end
        local snapshot = {}
        for field, value in pairs(live) do snapshot[field] = value end
        snapshot.sourceCount, snapshot.count = live.count, record.count
        queue[#queue + 1], seen[key] = snapshot, true
    end
    if GetMoney() < money then return false, "Nicht genug Geld für Auftrag und Porto." end
    serial = serial + 1
    run = {
        id = serial, contact = contact, items = queue, nextIndex = 1, batch = {},
        sentMails = 0, sentStacks = 0, totalMails = math.ceil(#queue / limit()),
        state = "attach", deadline = clock() + ATTACH_TIMEOUT,
        subject = options.subject or SendMailSubjectEditBox:GetText() or "",
        body = options.body or (SendMailBodyEditBox and SendMailBodyEditBox:GetText() or ""),
        money = money, mailMoney = 0,
        rule = options.rule, onComplete = options.onComplete,
    }
    lockNativeButton()
    progress(run)
    advance(run)
    return run ~= nil, status
end

function A.OnEvent(event, ...)
    if flightLock and (event == "MAIL_SEND_SUCCESS" or event == "MAIL_FAILED" or event == "MAIL_CLOSED") then
        flightLock = nil
        unlockNativeButton()
    end
    local r = run
    if not r then return end
    if event == "MAIL_SEND_SUCCESS" and r.state == "await_success" then
        r.submitted, r.mailMoney = false, 0
        r.sentMails, r.sentStacks = r.sentMails + 1, r.sentStacks + #r.batch
        r.state, r.deadline = "settle", clock() + ATTACH_TIMEOUT
        schedule(r, 0.2)
    elseif event == "MAIL_FAILED" or event == "MAIL_LOCK_SEND_ITEMS" then
        if event == "MAIL_FAILED" then r.submitted = false end
        A.Cancel(event == "MAIL_FAILED" and "Blizzard meldet einen Postfehler; Versand gestoppt."
            or "Blizzard verlangt eine Gegenstandsbestätigung; bitte den Brief manuell prüfen.")
    elseif event == "MAIL_CLOSED" or event == "PLAYER_REGEN_DISABLED" then
        if event == "MAIL_CLOSED" then r.submitted = false end
        A.Cancel(event == "MAIL_CLOSED" and "Postfenster geschlossen; Versand gestoppt." or "Im Kampf; Versand gestoppt.")
    elseif event == "SEND_MAIL_MONEY_CHANGED" or event == "SEND_MAIL_COD_CHANGED" then
        if moneyChanged(r) then A.Cancel("Geld oder Nachnahme geändert; Versand gestoppt.") end
    elseif event == "MAIL_SEND_INFO_UPDATE" or event == "BAG_UPDATE_DELAYED" then
        schedule(r)
    elseif event == "UI_ERROR_MESSAGE" then
        A.Cancel("Blizzard meldet einen Fehler; bitte den Brief prüfen.")
    end
end
