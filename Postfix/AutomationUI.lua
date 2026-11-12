local _, ns = ...
local UI = {}
ns.AutomationUI = UI

local panel, close, enabled, sellGrey, sellWorseGear, ruleEnabled, recipient, itemInput, itemNames, status, remove
local ruleScroll, ruleContent, picker, contactScroll, contactContent
local ruleRows, contactRows, groupChecks = {}, {}, {}
local draft, contacts, syncing = nil, {}, false
local embedded = false
local BASE_WIDTH, BASE_HEIGHT = 770, 632
local floatingBackdrop = { bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32,
    edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } }

local function EscapeHandling(standalone)
    UISpecialFrames = UISpecialFrames or {}
    for index = #UISpecialFrames, 1, -1 do
        if UISpecialFrames[index] == "PostfixAutomationPanel" then table.remove(UISpecialFrames, index) end
    end
    if standalone then UISpecialFrames[#UISpecialFrames + 1] = "PostfixAutomationPanel" end
end

local function StartMoving(self) self:StartMoving() end
local function StopMoving(self) self:StopMovingOrSizing() end

local function RestoreStandalone()
    embedded = false
    panel:SetParent(UIParent)
    panel:ClearAllPoints()
    panel:SetPoint("CENTER")
    panel:SetSize(BASE_WIDTH, BASE_HEIGHT)
    panel:SetScale(1)
    panel:SetFrameStrata("DIALOG")
    panel:SetFrameLevel(UIParent:GetFrameLevel() + 10)
    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", StartMoving)
    panel:SetScript("OnDragStop", StopMoving)
    panel:SetBackdrop(floatingBackdrop)
    picker:SetFrameLevel(panel:GetFrameLevel() + 10)
    close:Show()
    EscapeHandling(true)
end

local function Safe(value) return ns.Model.DisplayText(value or "") end

local function Label(parent, text, x, y, width, font)
    local label = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", x, y)
    label:SetWidth(width)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(true)
    label:SetText(text)
    return label
end

local function Button(name, parent, text, x, y, width, callback)
    local button = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
    button:SetPoint("TOPLEFT", x, y)
    button:SetSize(width, 25)
    button:SetText(text)
    button:SetScript("OnClick", callback)
    return button
end

local function Checkbox(name, parent, text, x, y, width, callback)
    local button = CreateFrame("CheckButton", name, parent, "UICheckButtonTemplate")
    button:SetPoint("TOPLEFT", x, y)
    button:SetSize(24, 24)
    button.label = Label(button, text, 25, -5, width, "GameFontHighlightSmall")
    button:SetScript("OnClick", callback)
    return button
end

local function Editbox(name, parent, x, y, width, height, multiline)
    local field = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
    field:SetPoint("TOPLEFT", x, y)
    field:SetSize(width, height)
    field:SetAutoFocus(false)
    field:SetFontObject("GameFontHighlightSmall")
    field:SetMultiLine(multiline == true)
    field:SetMaxLetters(2048)
    field:SetScript("OnEscapePressed", function(self) self:ClearFocus(); picker:Hide() end)
    return field
end

local function Scroll(name, parent, x, y, width, height)
    local scroll = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", x, y)
    scroll:SetSize(width, height)
    local content = CreateFrame("Frame", name .. "Content", scroll)
    content:SetSize(width, height)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local maximum = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maximum, self:GetVerticalScroll() - delta * 54)))
    end)
    return scroll, content
end

local function ReadContacts(query)
    local result = {}
    for _, group in ipairs(ns.Model.BuildGroups(ns.db, ns.current, query or "")) do
        for _, contact in ipairs(group.contacts) do
            result[#result + 1] = { contact = contact, label = group.label }
        end
    end
    return result
end

local function Contact(key)
    for _, entry in ipairs(contacts) do if entry.contact.key == key then return entry.contact end end
end

local function ItemIDs(text)
    local ids = {}
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:gsub("|Hitem:(%d+)[^|]*|h.-|h", "%1")
    text = text:gsub("item:(%d+)[^%s,;]*", "%1")
    for token in text:gmatch("[^%s,;]+") do
        local id = token:match("^%d+$") and tonumber(token)
        if not id or id < 1 or id > 2147483647 then
            return nil, "Bitte gültige Item-IDs oder Gegenstandslinks eintragen."
        end
        ids[id] = true
    end
    return ids
end

local function RefreshItemNames()
    local ids, errorMessage = ItemIDs(itemInput:GetText() or "")
    if not ids then itemNames:SetText(errorMessage); return end
    local sorted, names = {}, {}
    for id in pairs(ids) do sorted[#sorted + 1] = id end
    table.sort(sorted)
    for index, id in ipairs(sorted) do
        if index > 4 then names[#names + 1] = "…"; break end
        local name = C_Item and C_Item.GetItemInfo and C_Item.GetItemInfo(id)
        names[#names + 1] = Safe(name or ("Item " .. id))
    end
    itemNames:SetText(table.concat(names, " · "))
end

local function ShowContacts(query)
    local filtered = ReadContacts(query or recipient:GetText())
    for index, entry in ipairs(filtered) do
        local row = contactRows[index]
        if not row then
            row = CreateFrame("Button", "PostfixAutomationContact" .. index, contactContent)
            row:SetSize(436, 34)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row.label = Label(row, "", 6, -3, 424, "GameFontHighlightSmall")
            row.detail = Label(row, "", 6, -18, 424, "GameFontDisableSmall")
            row.label:SetWordWrap(false)
            row.detail:SetWordWrap(false)
            row:SetScript("OnClick", function(self)
                draft.recipientKey = self.contact.key
                syncing = true
                recipient:SetText(self.contact.name)
                syncing = false
                recipient:ClearFocus()
                picker:Hide()
            end)
            contactRows[index] = row
        end
        row.contact = entry.contact
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 34)
        row.label:SetText(Safe(entry.contact.name))
        row.detail:SetText(Safe(entry.label .. " · " .. ns.Model.DescribeProfessions(entry.contact)))
        row:Show()
    end
    for index = #filtered + 1, #contactRows do contactRows[index]:Hide() end
    contactContent:SetHeight(math.max(34, #filtered * 34))
    contactScroll:SetVerticalScroll(0)
    picker.empty:SetShown(#filtered == 0)
    picker:Show()
end

local function LoadRule(rule)
    draft = { id = rule and rule.id, recipientKey = rule and rule.recipientKey }
    ruleEnabled:SetChecked(not rule or rule.enabled ~= false)
    local contact = Contact(draft.recipientKey)
    if not rule and ns.selected and Contact(ns.selected.key) then
        draft.recipientKey, contact = ns.selected.key, ns.selected
    end
    syncing = true
    recipient:SetText(contact and contact.name or "")
    local ids = {}
    for id, selected in pairs(rule and rule.items or {}) do if selected then ids[#ids + 1] = tonumber(id) end end
    table.sort(ids)
    for index, id in ipairs(ids) do ids[index] = tostring(id) end
    itemInput:SetText(table.concat(ids, ", "))
    syncing = false
    for id, checkbox in pairs(groupChecks) do checkbox:SetChecked(rule and rule.groups[id] == true or false) end
    remove:SetEnabled(draft.id ~= nil)
    picker:Hide()
    status:SetText(rule and not contact and "Empfänger nicht mehr verfügbar. Bitte neu wählen." or "")
    RefreshItemNames()
    UI.Refresh()
end

local function Save()
    local ids, errorMessage = ItemIDs(itemInput:GetText() or "")
    if not ids then status:SetText(errorMessage); return end
    local groups = {}
    for id, checkbox in pairs(groupChecks) do if checkbox:GetChecked() then groups[id] = true end end
    local saved, message = ns.Automation.SaveRule({ id = draft.id, enabled = ruleEnabled:GetChecked() == true,
        recipientKey = draft.recipientKey, groups = groups, items = ids })
    if not saved then status:SetText(Safe(message or "Regel konnte nicht gespeichert werden.")); return end
    LoadRule(saved)
    UI.Refresh()
    status:SetText("Regel gespeichert. Sie gilt beim nächsten Öffnen des Briefkastens.")
end

-- Refreshes saved settings and status without overwriting an unfinished rule.
function UI.Refresh()
    if not panel or not panel:IsShown() then return end
    local settings = ns.Automation.GetSettings()
    enabled:SetChecked(settings.enabled == true)
    sellGrey:SetChecked(settings.sellGrey == true)
    sellWorseGear:SetChecked(settings.sellWorseGear == true)
    contacts = ReadContacts()
    for index, rule in ipairs(settings.rules) do
        local row = ruleRows[index]
        if not row then
            row = CreateFrame("Button", "PostfixAutomationRule" .. index, ruleContent)
            row:SetSize(196, 40)
            row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            row.label = Label(row, "", 4, -4, 188, "GameFontHighlightSmall")
            row.detail = Label(row, "", 4, -21, 188, "GameFontDisableSmall")
            row.label:SetWordWrap(false)
            row.detail:SetWordWrap(false)
            row:SetScript("OnClick", function(self) LoadRule(self.rule) end)
            ruleRows[index] = row
        end
        local contact = Contact(rule.recipientKey)
        row.rule = rule
        row:SetPoint("TOPLEFT", 0, -(index - 1) * 40)
        row.label:SetText(index .. ". " .. Safe(contact and contact.name or "Empfänger fehlt"))
        row.detail:SetText((draft and draft.id == rule.id and "Ausgewählt · " or "")
            .. (rule.enabled == false and "Deaktiviert" or "Aktiv"))
        row:Show()
    end
    for index = #settings.rules + 1, #ruleRows do ruleRows[index]:Hide() end
    ruleContent:SetHeight(math.max(40, #settings.rules * 40))
    panel.empty:SetShown(#settings.rules == 0)
    panel.queueStatus:SetText(Safe(ns.Automation.GetStatus()))
    panel.stop:SetShown(ns.Automation.IsRunning())
end

-- Creates an independent settings window available away from a mailbox.
function UI.Initialize()
    if panel then return true end
    if not ns.db or not ns.current or not ns.Automation then return false end
    panel = CreateFrame("Frame", "PostfixAutomationPanel", UIParent, "BackdropTemplate")
    panel:SetSize(BASE_WIDTH, BASE_HEIGHT)
    panel:SetPoint("CENTER")
    panel:SetFrameStrata("DIALOG")
    panel:EnableMouse(true)
    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", StartMoving)
    panel:SetScript("OnDragStop", StopMoving)
    panel:SetBackdrop(floatingBackdrop)
    panel:Hide()
    EscapeHandling(true)
    Label(panel, "Postfix · Automationen", 20, -20, 660, "GameFontNormalLarge")
    close = Button("PostfixAutomationClose", panel, "Schließen", 653, -17, 97, function() panel:Hide() end)
    Label(panel, "Einstellungen für " .. Safe(ns.current.name), 22, -45, 705)
    enabled = Checkbox("PostfixAutomationEnabled", panel, "Beim Öffnen des Briefkastens automatisch senden", 20, -65, 620,
        function(self) ns.Automation.SetEnabled(self:GetChecked() == true); UI.Refresh() end)
    sellGrey = Checkbox("PostfixAutomationSellGrey", panel, "Graue Gegenstände beim Händler automatisch verkaufen", 20, -91, 620,
        function(self) ns.Automation.SetSellGrey(self:GetChecked() == true); UI.Refresh() end)
    sellWorseGear = Checkbox("PostfixAutomationSellWorseGear", panel,
        "Schlechtere, nicht entzauberbare Ausrüstung beim Händler automatisch verkaufen\n"
            .. "Nur niedrigere Gegenstandsstufe; Ausrüstungssets bleiben geschützt.", 20, -117, 700,
        function(self) ns.Automation.SetSellWorseGear(self:GetChecked() == true); UI.Refresh() end)
    Label(panel, "Regeln werden der Reihe nach geprüft. Bei Überschneidungen gewinnt die erste Regel.", 22, -172, 715)
    Label(panel, "Versandregeln", 22, -201, 204, "GameFontNormal")
    Button("PostfixAutomationNew", panel, "Neue Regel", 22, -225, 194, function() LoadRule(nil) end)
    ruleScroll, ruleContent = Scroll("PostfixAutomationRules", panel, 22, -259, 194, 279)
    panel.empty = Label(ruleContent, "Noch keine Regeln.\n„Neue Regel“ anlegen.", 4, -12, 180)
    ruleEnabled = Checkbox("PostfixAutomationRuleEnabled", panel, "Regel aktiv", 254, -199, 180)
    Label(panel, "Empfänger suchen und in der Liste auswählen", 257, -231, 480)
    recipient = Editbox("PostfixAutomationRecipient", panel, 262, -251, 447, 24)
    Button("PostfixAutomationRecipients", panel, "…", 713, -251, 30, function()
        if picker:IsShown() then picker:Hide() else ShowContacts("") end
    end)
    Label(panel, "Ganze Gruppen", 257, -289, 480, "GameFontNormalSmall")
    local index = 0
    for _, id in ipairs(ns.Rules.GroupOrder) do
        if id ~= "disenchant" then
            index = index + 1
            groupChecks[id] = Checkbox("PostfixAutomationGroup_" .. id, panel, ns.Rules.GroupLabels[id],
                254 + ((index - 1) % 2) * 244, -311 - math.floor((index - 1) / 2) * 24, 215)
        end
    end
    Label(panel, "Einzelne Items: IDs durch Leerzeichen/Komma trennen oder Item hierher ziehen.", 257, -462, 481)
    itemInput = Editbox("PostfixAutomationItems", panel, 262, -496, 476, 25)
    itemInput:SetScript("OnTextChanged", RefreshItemNames)
    itemInput:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    itemInput:SetScript("OnReceiveDrag", function(self)
        if type(GetCursorInfo) ~= "function" then return end
        local kind, id = GetCursorInfo()
        if kind ~= "item" or type(id) ~= "number" then return end
        local text = self:GetText() or ""
        self:SetText(text .. (text ~= "" and ", " or "") .. tostring(id))
        ClearCursor()
    end)
    itemNames = Label(panel, "", 257, -528, 481, "GameFontDisableSmall")
    itemNames:SetWordWrap(false)
    itemNames:SetHeight(16)
    Label(panel, "Item-Regeln versenden alle passenden Stapel dieser ID, auch Ausrüstung.", 257, -550, 481, "GameFontDisableSmall")
    status = Label(panel, "", 22, -596, 724)
    Button("PostfixAutomationSave", panel, "Regel speichern", 257, -570, 151, Save)
    remove = Button("PostfixAutomationDelete", panel, "Regel löschen", 418, -570, 127, function()
        if draft.id then ns.Automation.DeleteRule(draft.id); LoadRule(nil); UI.Refresh(); status:SetText("Regel gelöscht.") end
    end)
    panel.stop = Button("PostfixAutomationStop", panel, "Versand stoppen", 574, -570, 169, function()
        ns.Automation.Cancel("Automatischer Versand abgebrochen."); UI.Refresh()
    end)
    panel.queueStatus = Label(panel, "", 22, -554, 198, "GameFontDisableSmall")
    panel.queueStatus:SetHeight(36)
    picker = CreateFrame("Frame", "PostfixAutomationPicker", panel, "BackdropTemplate")
    picker:SetPoint("TOPLEFT", recipient, "BOTTOMLEFT", -6, -3)
    picker:SetSize(489, 184)
    picker:SetFrameLevel(panel:GetFrameLevel() + 10)
    picker:EnableMouse(true)
    picker:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
    contactScroll, contactContent = Scroll("PostfixAutomationContacts", picker, 8, -8, 450, 166)
    picker.empty = Label(contactContent, "Keine passenden Empfänger gespeichert.", 6, -8, 424)
    picker:Hide()
    recipient:SetScript("OnTextChanged", function(_, userInput)
        if not syncing and userInput then draft.recipientKey = nil; ShowContacts() end
    end)
    recipient:SetScript("OnEditFocusGained", function() if not syncing then ShowContacts() end end)
    panel:SetScript("OnHide", function() picker:Hide(); recipient:ClearFocus(); itemInput:ClearFocus() end)
    panel:SetScript("OnShow", function() UI.Refresh() end)
    contacts = ReadContacts()
    LoadRule(nil)
    return true
end

-- Reuses the complete editor and its unfinished draft inside native Settings.
-- The owner controls scaling and vertical scrolling of this unscaled base form.
function UI.Attach(parent)
    if not parent or not UI.Initialize() then return nil end
    embedded = true
    panel:StopMovingOrSizing()
    panel:SetParent(parent)
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    panel:SetSize(BASE_WIDTH, BASE_HEIGHT)
    panel:SetScale(1)
    if parent.GetFrameStrata then panel:SetFrameStrata(parent:GetFrameStrata()) end
    panel:SetFrameLevel(parent:GetFrameLevel() + 1)
    panel:SetMovable(false)
    panel:SetClampedToScreen(false)
    panel:RegisterForDrag()
    panel:SetScript("OnDragStart", nil)
    panel:SetScript("OnDragStop", nil)
    panel:SetBackdrop(nil)
    picker:SetFrameLevel(panel:GetFrameLevel() + 10)
    close:Hide()
    EscapeHandling(false)
    panel:Show()
    UI.Refresh()
    return panel
end

function UI.Toggle()
    if ns.SettingsUI and ns.SettingsUI.Open and ns.SettingsUI.Open() then return end
    if not UI.Initialize() then return end
    if embedded then
        RestoreStandalone()
        panel:Show()
        UI.Refresh()
        return
    end
    if panel:IsShown() then panel:Hide() else panel:Show(); UI.Refresh() end
end
