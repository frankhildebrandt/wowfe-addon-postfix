local _, ns = ...

local UI = {}
ns.MailUI = UI

local ROW_HEIGHT = 36
local HEADER_HEIGHT = 24
local SCROLL_HEIGHT = 232
local recipient, popup, search, scroll, content, arrow, footer
local rows, entries, selectable = {}, {}, {}
local activeIndex, syncingSearch = 1, false
local hookedAutocomplete

local function Safe(text)
    return ns.Model.DisplayText(text or "")
end

local function HideNativeAutocomplete()
    if AutoCompleteBox and popup and popup:IsShown()
        and AutoCompleteBox.parent == recipient and AutoCompleteBox:IsShown() then
        AutoCompleteBox:Hide()
    end
end

local function HookNativeAutocomplete()
    if AutoCompleteBox and hookedAutocomplete ~= AutoCompleteBox then
        hookedAutocomplete = AutoCompleteBox
        -- Blizzard can reopen this from OnChar after our OnTextChanged hook.
        AutoCompleteBox:HookScript("OnShow", HideNativeAutocomplete)
    end
end

local function RefreshBags()
    if ns.Bags and ns.Bags.Refresh then ns.Bags.Refresh() end
end

local function Close()
    if popup then
        popup:Hide()
        search:ClearFocus()
    end
end

local function StatusText()
    if UI.status and UI.status ~= "" then
        return UI.status
    end
    return "Twinks einmal einloggen und ihre Berufsfenster öffnen, um Materialien zu erkennen."
end

local function Choose(contact)
    Close()
    if ns.SelectRecipient then
        ns.SelectRecipient(contact)
    end
    recipient:ClearFocus()
    if SendMailSubjectEditBox then
        SendMailSubjectEditBox:SetFocus()
    end
end

local function SetActive(index, reveal)
    activeIndex = math.max(1, math.min(index, #selectable))
    for _, row in ipairs(rows) do
        if row.selection then
            row.selection:SetShown(row.choiceIndex == activeIndex)
        end
    end
    local entry = selectable[activeIndex]
    if reveal and entry then
        local top = scroll:GetVerticalScroll()
        local bottom = top + scroll:GetHeight()
        if entry.y < top then
            scroll:SetVerticalScroll(entry.y)
        elseif entry.y + ROW_HEIGHT > bottom then
            scroll:SetVerticalScroll(entry.y + ROW_HEIGHT - scroll:GetHeight())
        end
    end
end

local function ClassColor(contact)
    local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[contact.class]
    if color then
        return color.r, color.g, color.b
    end
    return 0.95, 0.95, 0.95
end

local function MakeRow(index)
    local row = CreateFrame("Button", nil, content)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")

    row.selection = row:CreateTexture(nil, "BACKGROUND")
    row.selection:SetAllPoints()
    row.selection:SetColorTexture(0.28, 0.49, 0.63, 0.35)
    row.selection:Hide()

    row.nameText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.nameText:SetPoint("TOPLEFT", 8, -4)
    row.nameText:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -4)
    row.nameText:SetJustifyH("LEFT")
    row.nameText:SetWordWrap(false)

    row.detailText = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.detailText:SetPoint("TOPLEFT", 8, -20)
    row.detailText:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -20)
    row.detailText:SetJustifyH("LEFT")
    row.detailText:SetWordWrap(false)
    row.detailText:SetTextColor(0.65, 0.69, 0.72)

    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button)
        if self.contact and button == "RightButton" and ns.ChatRecipes then
            ns.ChatRecipes.Show(self.contact)
            return
        end
        if self.contact then
            Choose(self.contact)
        end
    end)
    row:SetScript("OnEnter", function(self)
        if not self.contact then return end
        SetActive(self.choiceIndex, false)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(Safe(self.contact.name))
        GameTooltip:AddLine(Safe(ns.Model.DescribeProfessions(self.contact)), 0.85, 0.85, 0.85, true)
        if next(self.contact.books or {}) then
            GameTooltip:AddLine("Rechtsklick: gespeicherte Rezeptbücher im Chat anzeigen und anklicken.", 0.4, 0.9, 0.8, true)
        end
        if not ns.Model.HasRecipeData(self.contact) then
            local message = "Für diesen Empfänger sind keine Berufsrezepte bekannt."
            if self.groupID == "own" then
                message = "Keine Rezeptdaten gespeichert. Auf diesem Twink die Berufsfenster öffnen."
            end
            GameTooltip:AddLine(message, 1, 0.8, 0.35, true)
        end
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[index] = row
    return row
end

local function Rebuild(resetScroll)
    if not popup or not ns.db or not ns.current then return end
    local previous = selectable[activeIndex]
    local previousKey = previous and previous.contact.key
    entries, selectable = {}, {}
    local y = 0
    for _, group in ipairs(ns.Model.BuildGroups(ns.db, ns.current, search:GetText() or "")) do
        entries[#entries + 1] = { header = group.label, y = y }
        y = y + HEADER_HEIGHT
        for _, contact in ipairs(group.contacts) do
            local entry = { contact = contact, groupID = group.id, y = y, choiceIndex = #selectable + 1 }
            entries[#entries + 1] = entry
            selectable[#selectable + 1] = entry
            y = y + ROW_HEIGHT
        end
    end

    if #entries == 0 then
        local message = search:GetText() ~= "" and "Keine passenden Empfänger." or "Noch keine Empfänger gespeichert."
        entries[1] = { header = message, y = 0, empty = true }
        y = HEADER_HEIGHT
    end

    activeIndex = 1
    for index, entry in ipairs(entries) do
        local row = rows[index] or MakeRow(index)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -entry.y)
        row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -entry.y)
        row:SetHeight(entry.contact and ROW_HEIGHT or HEADER_HEIGHT)
        row.contact, row.choiceIndex = entry.contact, entry.choiceIndex
        row.groupID = entry.groupID
        if entry.contact then
            row:EnableMouse(true)
            local contact = entry.contact
            local label = contact.name
            if contact.realm and ns.current.realm and contact.realm ~= ns.current.realm then
                label = label .. "-" .. contact.realm
            end
            row.nameText:SetText(Safe(label))
            row.nameText:SetTextColor(ClassColor(contact))
            local description = ns.Model.DescribeProfessions(contact)
            if not description or description == "" then description = "Berufe nicht bekannt" end
            row.detailText:SetText(Safe(description))
            row.detailText:Show()
            if not resetScroll and contact.key == previousKey then
                activeIndex = entry.choiceIndex
            end
        else
            row:EnableMouse(false)
            row.nameText:SetText(Safe(entry.header))
            row.nameText:SetTextColor(1, 0.82, 0.36)
            row.detailText:Hide()
        end
        row:Show()
    end
    for index = #entries + 1, #rows do
        rows[index].contact, rows[index].choiceIndex = nil, nil
        rows[index]:Hide()
    end
    content:SetHeight(math.max(y, SCROLL_HEIGHT))
    footer:SetText(Safe(StatusText()))
    if resetScroll then scroll:SetVerticalScroll(0) end
    SetActive(activeIndex, false)
end

local function Open(query, focusSearch)
    syncingSearch = true
    search:SetText(query or "")
    syncingSearch = false
    popup:Show()
    HideNativeAutocomplete()
    Rebuild(true)
    if focusSearch then
        search:SetFocus()
        search:HighlightText()
    end
end

-- Safe to call after every MAIL_SHOW or ADDON_LOADED: hooks are installed once.
function UI.Initialize()
    if popup then
        HookNativeAutocomplete()
        return true
    end
    recipient = SendMailNameEditBox
    if not recipient or not SendMailFrame then return false end

    arrow = CreateFrame("Button", "PostfixRecipientButton", SendMailFrame, "UIPanelButtonTemplate")
    arrow:SetSize(22, 22)
    arrow:SetPoint("LEFT", recipient, "RIGHT", 3, 0)
    arrow:SetText("v")
    arrow:SetScript("OnClick", function()
        if popup:IsShown() then
            Close()
        else
            -- An explicitly opened address book starts with every group visible.
            Open("", true)
        end
    end)
    arrow:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Postfix · Empfänger")
        GameTooltip:AddLine("Eigene Charaktere, Freunde und Gilde durchsuchen. Suche auch nach Berufen.", 0.85, 0.85, 0.85, true)
        GameTooltip:AddLine(Safe(StatusText()), 1, 0.82, 0.36, true)
        GameTooltip:Show()
    end)
    arrow:SetScript("OnLeave", function() GameTooltip:Hide() end)

    popup = CreateFrame("Frame", "PostfixRecipientDropdown", SendMailFrame, "BackdropTemplate")
    popup:SetSize(350, 326)
    popup:SetPoint("TOPLEFT", recipient, "BOTTOMLEFT", 0, -4)
    popup:SetFrameStrata("DIALOG")
    popup:SetFrameLevel(SendMailFrame:GetFrameLevel() + 20)
    popup:EnableMouse(true)
    popup:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    popup:SetBackdropColor(0.055, 0.065, 0.075, 0.98)
    popup:SetBackdropBorderColor(0.55, 0.58, 0.62)
    popup:Hide()

    search = CreateFrame("EditBox", "PostfixRecipientSearch", popup, "InputBoxTemplate")
    search:SetSize(306, 24)
    search:SetPoint("TOPLEFT", 16, -12)
    search:SetAutoFocus(false)
    search:SetMaxLetters(80)
    search:SetAltArrowKeyMode(false)
    search:SetScript("OnTextChanged", function()
        if not syncingSearch then Rebuild(true) end
    end)
    search:SetScript("OnArrowPressed", function(_, key)
        if key == "UP" then
            SetActive(activeIndex - 1, true)
        elseif key == "DOWN" then
            SetActive(activeIndex + 1, true)
        end
    end)
    search:SetScript("OnEnterPressed", function()
        local entry = selectable[activeIndex]
        if entry then Choose(entry.contact) end
    end)
    search:SetScript("OnTabPressed", function()
        local entry = selectable[activeIndex]
        if entry then Choose(entry.contact) end
    end)
    search:SetScript("OnEscapePressed", function()
        Close()
        recipient:SetFocus()
    end)

    local hint = popup:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", 12, -41)
    hint:SetText("Name oder Beruf · Pfeiltasten + Enter")

    scroll = CreateFrame("ScrollFrame", "PostfixRecipientScroll", popup, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -60)
    scroll:SetPoint("TOPRIGHT", -30, -60)
    scroll:SetHeight(SCROLL_HEIGHT)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(310, SCROLL_HEIGHT)
    scroll:SetScrollChild(content)
    scroll:HookScript("OnSizeChanged", function(self, width)
        content:SetWidth(width)
    end)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = math.max(0, content:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * ROW_HEIGHT * 3)))
    end)

    footer = popup:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    footer:SetPoint("TOPLEFT", 12, -297)
    footer:SetPoint("TOPRIGHT", popup, "TOPRIGHT", -12, -297)
    footer:SetJustifyH("LEFT")
    footer:SetWordWrap(true)
    footer:SetMaxLines(2)

    -- Native send-mail scripts stay installed; only the address-book UI is added.
    recipient:HookScript("OnTextChanged", function(self, userInput)
        if ns.RecipientEdited then ns.RecipientEdited(self:GetText() or "", userInput) end
        if userInput and SendMailFrame:IsShown() then
            Open(self:GetText() or "", false)
        elseif popup:IsShown() then
            HideNativeAutocomplete()
        end
    end)
    recipient:HookScript("OnEscapePressed", Close)
    SendMailFrame:HookScript("OnHide", function()
        Close()
        RefreshBags()
    end)
    SendMailFrame:HookScript("OnShow", RefreshBags)
    HookNativeAutocomplete()

    popup:SetScript("OnEvent", function()
        if popup:IsShown() and not popup:IsMouseOver() and not arrow:IsMouseOver() and not recipient:IsMouseOver() then
            Close()
        end
    end)
    pcall(popup.RegisterEvent, popup, "GLOBAL_MOUSE_DOWN")
    return true
end

-- Refreshes an open result list after character/social data changes.
function UI.Refresh()
    if popup and popup:IsShown() then Rebuild(false) end
end

-- Status is visible in the dropdown footer and the recipient button tooltip.
function UI.SetStatus(text)
    UI.status = text
    if footer then footer:SetText(Safe(StatusText())) end
end

function UI.Close()
    Close()
end
