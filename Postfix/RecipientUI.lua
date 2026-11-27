local _, ns = ...
local UI = {}
ns.RecipientUI = UI

local panel, search, scroll, content, emptyText
local rows, headings, choices = {}, {}, {}
local active = 1
local function safe(value) return ns.Model.DisplayText(value or "") end
local function running()
    return (ns.AutoSend and ns.AutoSend.IsRunning()) or (ns.Automation and ns.Automation.IsRunning())
end

local function choose(contact)
    if ns.selected or running() or not ns.SelectRecipient then return end
    if ns.MailUI then ns.MailUI.Close() end
    ns.SelectRecipient(contact)
    if SendMailSubjectEditBox then SendMailSubjectEditBox:SetFocus() end
end

-- Right click prints the stored chat recipe books; left click selects.
local function onRowClick(contact, button)
    if button == "RightButton" then
        if contact and ns.ChatRecipes then ns.ChatRecipes.Show(contact) end
        return
    end
    choose(contact)
end

local function highlight(index, reveal)
    active = math.max(1, math.min(index, #choices))
    for i, row in ipairs(choices) do row.selection:SetShown(i == active) end
    local row = choices[active]
    if reveal and row then
        local top = scroll:GetVerticalScroll()
        if row.y < top then scroll:SetVerticalScroll(row.y)
        elseif row.y + 36 > top + scroll:GetHeight() then scroll:SetVerticalScroll(row.y + 36 - scroll:GetHeight()) end
    end
end

local function makeRow(name)
    local row = CreateFrame("Button", name, content)
    row:SetHeight(36)
    row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
    row.selection = row:CreateTexture(nil, "BACKGROUND")
    row.selection:SetAllPoints(); row.selection:SetColorTexture(0.28, 0.49, 0.63, 0.35)
    row.label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.label:SetPoint("TOPLEFT", 6, -3); row.label:SetPoint("TOPRIGHT", -6, -3)
    row.label:SetJustifyH("LEFT"); row.label:SetWordWrap(false)
    row.detail = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.detail:SetPoint("TOPLEFT", 6, -20); row.detail:SetPoint("TOPRIGHT", -6, -20)
    row.detail:SetJustifyH("LEFT"); row.detail:SetWordWrap(false)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetScript("OnClick", function(self, button) onRowClick(self.contact, button) end)
    return row
end

function UI.Initialize()
    if panel then return true end
    if not SendMailFrame then return false end
    panel = ns.MailPanel.CreatePage("PostfixRecipientPanel", 1)
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 74, -34); title:SetText("Empfänger auswählen")
    local label = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    label:SetPoint("TOPLEFT", 17, -64); label:SetText("Name oder Beruf suchen")
    search = CreateFrame("EditBox", "PostfixRecipientTabSearch", panel, "InputBoxTemplate")
    search:SetPoint("TOPLEFT", 20, -78); search:SetSize(298, 22)
    search:SetAutoFocus(false); search:SetMaxLetters(80); search:SetText("")
    search:SetScript("OnTextChanged", function() active = 1; UI.Refresh(); scroll:SetVerticalScroll(0) end)
    search:SetScript("OnArrowPressed", function(_, key)
        if key == "UP" then highlight(active - 1, true)
        elseif key == "DOWN" then highlight(active + 1, true) end
    end)
    search:SetScript("OnEnterPressed", function() if choices[active] then choose(choices[active].contact) end end)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    scroll = CreateFrame("ScrollFrame", "PostfixRecipientTabScroll", panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 15, -110); scroll:SetPoint("TOPRIGHT", -33, -110)
    content = CreateFrame("Frame", nil, scroll); content:SetSize(290, 269); scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(content:GetHeight() - self:GetHeight(), self:GetVerticalScroll() - delta * 72)))
    end)
    emptyText = content:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    emptyText:SetPoint("TOPLEFT", 6, -8); emptyText:SetJustifyH("LEFT"); emptyText:SetWordWrap(true)
    local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("BOTTOMLEFT", 14, 8); hint:SetPoint("BOTTOMRIGHT", -14, 8)
    hint:SetJustifyH("LEFT"); hint:SetText("Klick wählt · Rechtsklick zeigt Rezeptbücher · Pfeiltasten + Enter")
    panel:SetScript("OnHide", function() search:ClearFocus() end)
    return true
end

function UI.Refresh()
    if not panel or not panel:IsShown() or ns.selected then return end
    search:SetWidth(ns.MailPanel.GetWidth() - 40)
    scroll:SetHeight(ns.MailPanel.GetHeight() - 155)
    content:SetWidth(ns.MailPanel.GetWidth() - 50)
    emptyText:SetWidth(content:GetWidth() - 12)
    local query = search:GetText() or ""
    local groups, recent = {}, {}
    for _, contact in ipairs(ns.Model.GetRecentRecipients and ns.Model.GetRecentRecipients(ns.db, ns.current) or {}) do
        local description = ns.Model.DescribeProfessions(contact) or ""
        if (contact.name .. " " .. description):lower():find(query:lower(), 1, true) then recent[#recent + 1] = contact end
    end
    if #recent > 0 then groups[#groups + 1] = { id = "recent", label = "Zuletzt manuell versendet", contacts = recent } end
    for _, group in ipairs(ns.Model.BuildGroups and ns.Model.BuildGroups(ns.db, ns.current, query) or {}) do groups[#groups + 1] = group end
    choices = {}
    local used, y = {}, 0
    for index, group in ipairs(groups) do
        local heading = headings[index]
        if not heading then
            heading = content:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            heading:SetJustifyH("LEFT"); headings[index] = heading
        end
        heading:ClearAllPoints(); heading:SetPoint("TOPLEFT", 6, -y - 4)
        heading:SetText(safe(group.label)); heading:Show(); y = y + 24
        for contactIndex, contact in ipairs(group.contacts) do
            local name = group.id == "recent" and ("PostfixRecentRecipient" .. contactIndex)
                or ("PostfixRecipientChoice" .. (#choices + 1))
            local row = rows[name] or makeRow(name)
            rows[name], used[name] = row, true
            row.contact, row.y = contact, y
            row:ClearAllPoints(); row:SetPoint("TOPLEFT", 0, -y); row:SetPoint("TOPRIGHT", 0, -y)
            row.label:SetText(safe(contact.name))
            local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[contact.class]
            row.label:SetTextColor(color and color.r or 1, color and color.g or 1, color and color.b or 1)
            local description = ns.Model.DescribeProfessions(contact)
            row.detail:SetText(safe(description ~= "" and description or "Berufe nicht bekannt"))
            row:SetEnabled(not running()); row:Show()
            choices[#choices + 1] = row; y = y + 36
        end
    end
    for name, row in pairs(rows) do if not used[name] then row:Hide() end end
    for index = #groups + 1, #headings do headings[index]:Hide() end
    emptyText:SetShown(#choices == 0)
    emptyText:SetText(query ~= "" and "Keine passenden Empfänger." or "Wähle zuerst einen vollständigen Empfänger im Feld „An“ aus.\nNoch keine Empfänger gespeichert.")
    content:SetHeight(math.max(y, scroll:GetHeight()))
    scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(), content:GetHeight() - scroll:GetHeight()))
    highlight(active, false)
end
