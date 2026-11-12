local _, ns = ...
local UI = {}
ns.SuggestionsUI = UI

local WIDTH, COLUMNS, ITEM_SIZE, GAP = 340, 6, 42, 7
local panel, title, target, professions, scroll, content, emptyText, totals, status, send, cancel
local preselect
local itemButtons, groupButtons = {}, {}
local visibleItems, visibleGroups, choices = {}, {}, {}
local recipientKey, lastMessage, lastScan = nil, nil, nil
local refreshing = false

local function Safe(value)
    if ns.Model and ns.Model.DisplayText then return ns.Model.DisplayText(value or "") end
    return (tostring(value or ""):gsub("|", "||"))
end

local function IsRunning()
    return (ns.Automation and ns.Automation.IsRunning())
        or (ns.AutoSend and ns.AutoSend.IsRunning and ns.AutoSend.IsRunning()) or false
end

local function ContactKey(contact)
    if not contact then return nil end
    return contact.key or (tostring(contact.realmID or contact.realm or "") .. ":" .. tostring(contact.name or ""))
end

local function Fingerprint(item)
    -- A checked piece of gear must never silently transfer to a replacement slot.
    return table.concat({ tostring(item.key or (item.bagID .. ":" .. item.slot)),
        tostring(item.itemID or ""), tostring(item.guid or ""), tostring(item.link or ""),
        tostring(item.count or 1) }, "\031")
end

local function SelectedItems()
    local selected, count = {}, 0
    for _, item in ipairs(visibleItems) do
        if choices[Fingerprint(item)] then
            selected[#selected + 1] = item
            count = count + (item.count or 1)
        end
    end
    return selected, count
end

local function QueueStatus()
    if not ns.AutoSend or not ns.AutoSend.GetStatus then return nil end
    local value = ns.AutoSend.GetStatus()
    if type(value) == "table" then value = value.message or value.status end
    return type(value) == "string" and value ~= "" and value or nil
end

local function RefreshSelection()
    local running = IsRunning()
    preselect:SetChecked(ns.Model.GetMailSettings(ns.db, ns.current).preselectMaterials == true)
    preselect:SetEnabled(not running and ns.db ~= nil and ns.current ~= nil)
    local selected, itemCount = SelectedItems()
    for _, button in ipairs(itemButtons) do
        if button.item then
            local checked = choices[Fingerprint(button.item)] == true
            button.check:SetShown(checked)
            button.dim:SetShown(not checked)
            if checked then
                button:SetBackdropBorderColor(1, 0.82, 0.25, 1)
            else
                local quality = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[button.item.quality]
                button:SetBackdropBorderColor(quality and quality.r or 0.5,
                    quality and quality.g or 0.5, quality and quality.b or 0.5, 0.75)
            end
            button:SetEnabled(not running)
        end
    end
    for _, button in ipairs(groupButtons) do
        if button.group then
            local checked = 0
            for _, item in ipairs(button.group.items) do
                if choices[Fingerprint(item)] then checked = checked + 1 end
            end
            button.label:SetText(Safe(button.group.label) .. " (" .. checked .. "/" .. #button.group.items .. ")")
            button.check:SetShown(button.bulk and checked == #button.group.items and checked > 0)
            button.action:SetText(button.bulk and (checked == #button.group.items and "Keine" or "Alle") or "Einzeln")
            button:SetEnabled(button.bulk and not running)
        end
    end
    totals:SetText(#selected .. " Stapel · " .. itemCount .. " Gegenstände ausgewählt")
    send:SetText("Auto senden (" .. #selected .. ")")
    send:SetEnabled(ns.selected ~= nil and #selected > 0 and not running)
    cancel:SetShown(running)
    local message = (not running and lastMessage) or QueueStatus()
    if not message then
        if running then
            message = "Versand läuft …"
        elseif lastScan and lastScan.pending then
            message = "Weitere Gegenstandsdaten werden geladen …"
        elseif #visibleItems > 0 then
            message = "Auswahl prüfen, dann Auto senden."
        else
            message = ""
        end
    end
    status:SetText(Safe(message))
end

local function MakeItemButton(index)
    local button = CreateFrame("Button", "PostfixSuggestionItem" .. index, content, "BackdropTemplate")
    button:SetSize(ITEM_SIZE, ITEM_SIZE)
    button:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 9,
        insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    button:SetBackdropColor(0.08, 0.055, 0.025, 1)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 3, -3)
    button.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    button.dim = button:CreateTexture(nil, "OVERLAY")
    button.dim:SetPoint("TOPLEFT", 3, -3)
    button.dim:SetPoint("BOTTOMRIGHT", -3, 3)
    button.dim:SetColorTexture(0, 0, 0, 0.55)
    button.checkBox = button:CreateTexture(nil, "OVERLAY", nil, 1)
    button.checkBox:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
    button.checkBox:SetSize(20, 20)
    button.checkBox:SetPoint("TOPLEFT", -2, 2)
    button.check = button:CreateTexture(nil, "OVERLAY", nil, 2)
    button.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    button.check:SetAllPoints(button.checkBox)
    button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    button.count:SetPoint("BOTTOMRIGHT", -4, 4)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnClick", function(self)
        if not self.item or IsRunning() then return end
        local fingerprint = Fingerprint(self.item)
        choices[fingerprint] = not choices[fingerprint]
        lastMessage = nil
        RefreshSelection()
    end)
    button:SetScript("OnEnter", function(self)
        if not self.item then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GameTooltip.SetBagItem then
            GameTooltip:SetBagItem(self.item.bagID, self.item.slot)
        else
            GameTooltip:SetText(Safe(self.item.name))
        end
        if ns.selected then GameTooltip:AddLine("Postfix: " .. Safe(ns.selected.name), 1, 0.82, 0.3, true) end
        if self.item.reason then GameTooltip:AddLine(Safe(self.item.reason), 0.8, 0.9, 0.75, true) end
        GameTooltip:AddLine(choices[Fingerprint(self.item)] and "Ausgewählt · Klick zum Abwählen." or "Nicht ausgewählt · Klick zum Auswählen.",
            0.85, 0.85, 0.85, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    itemButtons[index] = button
    return button
end

local function MakeGroupButton(index)
    local button = CreateFrame("Button", "PostfixSuggestionGroup" .. index, content)
    button:SetHeight(25)
    button.checkBox = button:CreateTexture(nil, "OVERLAY")
    button.checkBox:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
    button.checkBox:SetSize(20, 20)
    button.checkBox:SetPoint("LEFT", 0, 0)
    button.check = button:CreateTexture(nil, "OVERLAY", nil, 1)
    button.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    button.check:SetAllPoints(button.checkBox)
    button.label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    button.label:SetPoint("LEFT", 22, 0)
    button.label:SetPoint("RIGHT", -42, 0)
    button.label:SetJustifyH("LEFT")
    button.label:SetWordWrap(false)
    button.action = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    button.action:SetPoint("RIGHT", -3, 0)
    button.action:SetTextColor(0.72, 0.66, 0.5)
    button:RegisterForClicks("LeftButtonUp")
    button:SetScript("OnClick", function(self)
        if not self.group or not self.bulk or IsRunning() then return end
        local allSelected = true
        for _, item in ipairs(self.group.items) do
            if not choices[Fingerprint(item)] then allSelected = false; break end
        end
        for _, item in ipairs(self.group.items) do choices[Fingerprint(item)] = not allSelected end
        lastMessage = nil
        RefreshSelection()
    end)
    groupButtons[index] = button
    return button
end

local function SizePanel()
    local anchor = MailFrame or SendMailFrame
    local anchorHeight = anchor.GetHeight and anchor:GetHeight() or 0
    local height = anchorHeight > 100 and math.max(390, math.min(520, anchorHeight - 12)) or 424
    panel:SetHeight(height)
    scroll:SetHeight(height - 244)
end

-- Lazily attaches a separate bag-style panel outside the native mail window.
function UI.Initialize()
    if panel then return true end
    if not SendMailFrame then return false end
    local anchor = MailFrame or SendMailFrame
    panel = CreateFrame("Frame", "PostfixSuggestionsPanel", SendMailFrame, "BackdropTemplate")
    panel:SetSize(WIDTH, 424)
    panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 8, -6)
    panel:SetFrameStrata("HIGH")
    panel:SetFrameLevel(SendMailFrame:GetFrameLevel() + 2)
    panel:EnableMouse(true)
    panel:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32,
        edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 } })
    panel:SetBackdropColor(0.28, 0.22, 0.12, 0.98)
    panel:SetBackdropBorderColor(0.82, 0.69, 0.4, 1)
    panel:Hide()

    title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", 17, -16)
    title:SetText("Postfix · Versandtasche")
    target = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    target:SetPoint("TOPLEFT", 17, -41)
    target:SetPoint("TOPRIGHT", -17, -41)
    target:SetJustifyH("LEFT")
    target:SetWordWrap(false)
    professions = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    professions:SetPoint("TOPLEFT", 17, -62)
    professions:SetPoint("TOPRIGHT", -17, -62)
    professions:SetJustifyH("LEFT")
    professions:SetWordWrap(false)
    professions:SetTextColor(0.79, 0.73, 0.59)
    local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", 17, -82)
    hint:SetPoint("TOPRIGHT", -17, -82)
    hint:SetJustifyH("LEFT")
    hint:SetText("Häkchen wählen Stapel zum Versenden aus.\nAusrüstung einzeln auswählen.")

    preselect = CreateFrame("CheckButton", "PostfixPreselectMaterials", panel, "UICheckButtonTemplate")
    preselect:SetPoint("TOPLEFT", 12, -106)
    preselect:SetSize(24, 24)
    local preselectLabel = preselect:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    preselectLabel:SetPoint("LEFT", preselect, "RIGHT", 2, 0)
    preselectLabel:SetText("Materialien vorauswählen")
    preselect:SetScript("OnClick", function(self)
        if IsRunning() or not ns.db or not ns.current then return end
        ns.Model.GetMailSettings(ns.db, ns.current).preselectMaterials = self:GetChecked() == true
        choices, lastMessage = {}, nil
        UI.Refresh()
    end)

    scroll = CreateFrame("ScrollFrame", "PostfixSuggestionsScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 15, -137)
    scroll:SetPoint("TOPRIGHT", -33, -137)
    scroll:SetHeight(206)
    content = CreateFrame("Frame", "PostfixSuggestionsContent", scroll)
    content:SetSize(292, 206)
    scroll:SetScrollChild(content)
    scroll:HookScript("OnSizeChanged", function(_, width) content:SetWidth(width) end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * (ITEM_SIZE + GAP))))
    end)
    emptyText = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    emptyText:SetPoint("TOPLEFT", 8, -20)
    emptyText:SetPoint("TOPRIGHT", -8, -20)
    emptyText:SetJustifyH("LEFT")
    emptyText:SetWordWrap(true)
    emptyText:SetTextColor(0.82, 0.78, 0.65)

    totals = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    totals:SetPoint("BOTTOMLEFT", 17, 85)
    totals:SetPoint("BOTTOMRIGHT", -17, 85)
    totals:SetJustifyH("LEFT")
    status = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 17, 47)
    status:SetPoint("BOTTOMRIGHT", -17, 47)
    status:SetHeight(30)
    status:SetJustifyH("LEFT")
    status:SetJustifyV("TOP")
    status:SetWordWrap(true)
    status:SetMaxLines(2)
    local statusHover = CreateFrame("Frame", nil, panel)
    statusHover:SetAllPoints(status)
    statusHover:EnableMouse(true)
    statusHover:SetScript("OnEnter", function(self)
        if status:GetText() and status:GetText() ~= "" then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(status:GetText(), 0.9, 0.9, 0.9, 1, true)
            GameTooltip:Show()
        end
    end)
    statusHover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local recipes = CreateFrame("Button", "PostfixRecipeButton", panel, "UIPanelButtonTemplate")
    recipes:SetPoint("TOPLEFT", 17, -79)
    recipes:SetSize(135, 24)
    recipes:SetText("Rezeptpaket …")
    recipes:SetScript("OnClick", function() if ns.RecipeUI then ns.RecipeUI.Toggle() end end)
    hint:Hide()
    local configure = CreateFrame("Button", "PostfixAutomationButton", panel, "UIPanelButtonTemplate")
    configure:SetPoint("TOPRIGHT", -14, -10)
    configure:SetSize(104, 22)
    configure:SetText("Automationen")
    configure:SetScript("OnClick", function()
        if ns.AutomationUI then ns.AutomationUI.Toggle() end
    end)
    send = CreateFrame("Button", "PostfixAutoSendButton", panel, "UIPanelButtonTemplate")
    send:SetPoint("BOTTOMLEFT", 15, 15)
    send:SetSize(207, 26)
    send:SetScript("OnClick", function()
        if IsRunning() or not ns.selected or not ns.AutoSend or not ns.AutoSend.Start then return end
        if ContactKey(ns.selected) ~= recipientKey then UI.Refresh(); return end
        local items = SelectedItems()
        if #items == 0 then return end
        local success, message = ns.AutoSend.Start(ns.selected, items)
        lastMessage = not success and (message or "Versand konnte nicht gestartet werden.") or nil
        UI.Refresh()
    end)
    cancel = CreateFrame("Button", "PostfixAutoSendCancel", panel, "UIPanelButtonTemplate")
    cancel:SetPoint("BOTTOMRIGHT", -15, 15)
    cancel:SetSize(94, 26)
    cancel:SetText("Abbrechen")
    cancel:SetScript("OnClick", function()
        if ns.Automation and ns.Automation.IsRunning() then
            ns.Automation.Cancel("Automation abgebrochen.")
            lastMessage = nil
            UI.Refresh()
        elseif IsRunning() and ns.AutoSend.Cancel then
            ns.AutoSend.Cancel("Versand abgebrochen.")
            lastMessage = nil
            UI.Refresh()
        end
    end)
    SendMailFrame:HookScript("OnHide", function()
        if IsRunning() and ns.AutoSend.Cancel then ns.AutoSend.Cancel("Postfenster geschlossen.") end
        UI.Hide()
    end)
    SendMailFrame:HookScript("OnShow", function() UI.Refresh() end)
    SizePanel()
    if ns.mailOpen and SendMailFrame:IsShown() then UI.Refresh() end
    return true
end

-- Parent calls this after recipient, bag, item-data, and queue state changes.
function UI.Refresh()
    if ns.RecipeUI then ns.RecipeUI.Refresh() end
    if not panel then UI.Initialize(); return end
    if refreshing then return end
    if not ns.mailOpen or not SendMailFrame:IsShown() then UI.Hide(); return end
    refreshing = true
    SizePanel()
    panel:Show()
    local key = ContactKey(ns.selected)
    if key ~= recipientKey then
        choices, lastMessage, recipientKey = {}, nil, key
        scroll:SetVerticalScroll(0)
    end
    target:SetText(ns.selected and ("An: " .. Safe(ns.selected.name)) or "Empfänger auswählen")
    local description = ns.selected and ns.Model and ns.Model.DescribeProfessions and ns.Model.DescribeProfessions(ns.selected) or ""
    professions:SetText(Safe(description ~= "" and description or "Berufe noch nicht bekannt"))
    local color = ns.selected and RAID_CLASS_COLORS and RAID_CLASS_COLORS[ns.selected.class]
    target:SetTextColor(color and color.r or 1, color and color.g or 0.87, color and color.b or 0.58)
    lastScan = ns.selected and ns.Inventory and ns.Inventory.Scan and ns.Inventory.Scan(ns.selected) or nil
    visibleItems, visibleGroups = {}, {}
    local kept, itemIndex, groupIndex, y = {}, 0, 0, 0
    for _, group in ipairs(lastScan and lastScan.groups or {}) do
        if #group.items > 0 then
            groupIndex = groupIndex + 1
            visibleGroups[#visibleGroups + 1] = group
            local heading = groupButtons[groupIndex] or MakeGroupButton(groupIndex)
            heading.group, heading.bulk = group, true
            for _, item in ipairs(group.items) do
                if item.defaultSelected ~= true then heading.bulk = false; break end
            end
            heading:ClearAllPoints()
            heading:SetPoint("TOPLEFT", content, "TOPLEFT", 1, -y)
            heading:SetPoint("TOPRIGHT", content, "TOPRIGHT", -1, -y)
            heading.checkBox:SetShown(heading.bulk)
            heading:Show()
            y = y + 27
            for index, item in ipairs(group.items) do
                itemIndex = itemIndex + 1
                local fingerprint = Fingerprint(item)
                if choices[fingerprint] == nil then
                    choices[fingerprint] = item.defaultSelected == true
                        and ns.Model.GetMailSettings(ns.db, ns.current).preselectMaterials == true
                end
                kept[fingerprint] = choices[fingerprint]
                visibleItems[#visibleItems + 1] = item
                local button = itemButtons[itemIndex] or MakeItemButton(itemIndex)
                button.item = item
                button:ClearAllPoints()
                button:SetPoint("TOPLEFT", content, "TOPLEFT", 1 + ((index - 1) % COLUMNS) * (ITEM_SIZE + GAP),
                    -y - math.floor((index - 1) / COLUMNS) * (ITEM_SIZE + GAP))
                button.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                button.count:SetText((item.count or 1) > 1 and tostring(item.count) or "")
                button:Show()
            end
            y = y + math.ceil(#group.items / COLUMNS) * (ITEM_SIZE + GAP) + 7
        end
    end
    choices = kept
    for index = itemIndex + 1, #itemButtons do itemButtons[index].item = nil; itemButtons[index]:Hide() end
    for index = groupIndex + 1, #groupButtons do groupButtons[index].group = nil; groupButtons[index]:Hide() end
    emptyText:SetShown(itemIndex == 0)
    if not ns.selected then
        emptyText:SetText("Wähle zuerst einen vollständigen Empfänger im Feld „An“ aus.")
    elseif lastScan and lastScan.pending then
        emptyText:SetText("Gegenstandsdaten werden geladen …")
    elseif not ns.selected.professions or #ns.selected.professions == 0 then
        emptyText:SetText("Für diesen Empfänger sind noch keine Berufe bekannt.\nLogge deinen Twink ein, um seine Berufe zu erfassen.")
    else
        emptyText:SetText("Keine passenden, versendbaren Gegenstände im Inventar.")
    end
    content:SetHeight(math.max(y, scroll:GetHeight()))
    local range = math.max(0, content:GetHeight() - scroll:GetHeight())
    scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(), range))
    RefreshSelection()
    refreshing = false
end

-- Hiding alone never starts/stops a queue; Core owns mailbox lifecycle cancellation.
function UI.Hide()
    if panel then panel:Hide() end
end
