local _, ns = ...
local UI = {}
ns.RecipeUI = UI
local previewScrollChild
local panel, title, search, scroll, content, previewScroll, preview, crafts, gold, silver, copper, note, send, status
local buttons, selected, key, message = {}, nil, nil, nil
local headers = {}
local listHeight, previewHeight = 90, 60
local refreshing = false
local function safe(value) return ns.Model.DisplayText(value or "") end
-- Native trade skill colours: orange, yellow, green, grey; unknown stays hidden.
local DIFFICULTY_COLORS = {
    [0] = { 1, 0.5, 0.25 }, [1] = { 1, 1, 0 }, [2] = { 0.25, 0.75, 0.25 }, [3] = { 0.5, 0.5, 0.5 },
}
local function professionTitle(entry)
    if entry.rank and entry.maxRank then return entry.profession .. " " .. entry.rank .. "/" .. entry.maxRank end
    return entry.profession
end
local function paintDifficulty(button, recipe)
    local color = DIFFICULTY_COLORS[recipe.difficulty]
    button.difficulty:SetShown(color ~= nil)
    if color then button.difficulty:SetColorTexture(color[1], color[2], color[3], 0.9) end
end
local function running()
    return ns.AutoSend.IsRunning() or (ns.Automation and ns.Automation.IsRunning())
end
local function field(name, parent, x, y, width, value, label)
    local box = CreateFrame("EditBox", name, parent, "InputBoxTemplate")
    box:SetSize(width, 22); box:SetPoint("TOPLEFT", x, y)
    box:SetAutoFocus(false); box:SetMaxLetters(200); box:SetText(value or "")
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnTextChanged", function() message = nil; UI.Refresh() end)
    if label then
        local text = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        text:SetPoint("BOTTOMLEFT", box, "TOPLEFT", -3, 3); text:SetText(label)
    end
    return box
end
local function makeScroll(name, parent, y, height)
    local frame = CreateFrame("ScrollFrame", name, parent, "UIPanelScrollFrameTemplate")
    frame:SetPoint("TOPLEFT", 16, y); frame:SetPoint("TOPRIGHT", -34, y); frame:SetHeight(height)
    local child = CreateFrame("Frame", nil, frame); child:SetSize(310, height); frame:SetScrollChild(child)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(math.max(0, child:GetHeight() - self:GetHeight()), self:GetVerticalScroll() - delta * 40)))
    end)
    return frame, child
end
local function layout()
    local height = ns.MailPanel.GetHeight()
    local width = ns.MailPanel.GetWidth()
    local usable = width - 40
    listHeight = math.max(90, math.floor((height - 244) / 2))
    scroll:SetHeight(listHeight)
    local y = -(105 + listHeight + 28)
    local offsets, widths = { 0, 0.31, 0.62, 0.82 }, { 0.22, 0.25, 0.14, 0.14 }
    for index, box in ipairs({ crafts, gold, silver, copper }) do
        box:ClearAllPoints(); box:SetPoint("TOPLEFT", 20 + usable * offsets[index], y)
        box:SetWidth(usable * widths[index])
    end
    search:SetWidth(usable); note:SetWidth(usable)
    content:SetWidth(width - 54); preview:SetWidth(width - 54); status:SetWidth(width - 32)
    note:ClearAllPoints(); note:SetPoint("TOPLEFT", 20, y - 43)
    local previewY = y - 77
    previewHeight = height + previewY - 64
    previewScroll:ClearAllPoints()
    previewScroll:SetPoint("TOPLEFT", 16, previewY); previewScroll:SetPoint("TOPRIGHT", -34, previewY)
    previewScroll:SetHeight(previewHeight)
end
function UI.IsShown()
    return panel and panel:IsShown() or false
end

function UI.Refresh()
    if not panel or not panel:IsShown() or refreshing then return end
    refreshing = true
    if not ns.mailOpen or not SendMailFrame:IsShown() then panel:Hide(); refreshing = false; return end
    layout()
    local contact = ns.selected
    if key ~= (contact and contact.key) then
        key, selected, message = contact and contact.key, nil, nil
        gold:SetText(""); silver:SetText(""); copper:SetText(""); note:SetText(""); crafts:SetText("1")
        search:SetText("")
    end
    title:SetText(safe(contact and ("An: " .. (contact.name or "Empfänger")) or "Empfänger auswählen"))
    local entries = ns.RecipePackages.List(contact, search:GetText())
    local found, previousProfession, headerCount, y = nil, nil, 0, 0
    for index, entry in ipairs(entries) do
        local professionKey = entry.professionID or entry.profession
        if professionKey ~= previousProfession then
            previousProfession = professionKey
            headerCount = headerCount + 1
            local header = headers[headerCount]
            if not header then
                header = CreateFrame("Frame", "PostfixRecipeProfession" .. headerCount, content)
                header:SetSize(310, 24)
                header.icon = header:CreateTexture(nil, "ARTWORK")
                header.icon:SetSize(20, 20); header.icon:SetPoint("LEFT", 2, 0)
                header.label = header:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                header.label:SetPoint("LEFT", 28, 0); header.label:SetPoint("RIGHT", -4, 0)
                header.label:SetJustifyH("LEFT"); header.label:SetWordWrap(false)
                headers[headerCount] = header
            end
            header:ClearAllPoints(); header:SetPoint("TOPLEFT", 0, -y)
            header:SetWidth(content:GetWidth())
            header.icon:SetTexture(entry.professionIcon)
            header.label:SetText(safe(professionTitle(entry))); header:Show()
            y = y + 28
        end
        local button = buttons[index]
        if not button then
            button = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
            button:SetSize(310, 24)
            button:SetScript("OnClick", function(self)
                if running() then return end
                selected, message = self.entry, nil; UI.Refresh()
            end)
            button.difficulty = button:CreateTexture(nil, "OVERLAY")
            button.difficulty:SetSize(4, 16); button.difficulty:SetPoint("LEFT", 5, 0)
            buttons[index] = button
        end
        paintDifficulty(button, entry.recipe)
        if selected and entry.recipe == selected.recipe then found = entry end
        button.entry = entry
        button:SetWidth(content:GetWidth())
        button:ClearAllPoints(); button:SetPoint("TOPLEFT", 0, -y)
        y = y + 26
        button:SetText((selected and entry.recipe == selected.recipe and "> " or "") .. entry.link)
        button:SetEnabled(not running()); button:Show()
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local ok = GameTooltip.SetHyperlink and pcall(GameTooltip.SetHyperlink, GameTooltip, self.entry.link)
            if not ok and GameTooltip.SetSpellByID then ok = pcall(GameTooltip.SetSpellByID, GameTooltip, self.entry.recipe.recipeID) end
            if not ok then GameTooltip:SetText(safe(self.entry.recipe.name)) end
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    selected = found
    for index = #entries + 1, #buttons do buttons[index]:Hide() end
    for index = headerCount + 1, #headers do headers[index]:Hide() end
    content:SetHeight(math.max(listHeight, y))
    scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(), math.max(0, content:GetHeight() - listHeight)))
    local money = ns.RecipePackages.Money(gold:GetText(), silver:GetText(), copper:GetText())
    local plan, reason
    if money then plan, reason = ns.RecipePackages.Plan(contact, selected, crafts:GetText(), money, note:GetText())
    else reason = "Geld: ganze Zahlen; Silber und Kupfer jeweils 0–99." end
    local text = plan and (plan.body .. "\n\nMaterialien:\n" .. table.concat(plan.lines, "\n")) or reason
    local delivery = plan and ns.Delivery and ns.Delivery.Describe(ns.db, contact, #plan.items) or ""
    if delivery ~= "" then text = text .. "\n\nVersand: " .. delivery end
    if #entries == 0 then
        text = "Keine gespeicherten Rezepte gefunden. Auf dem Empfänger die Berufsfenster erneut öffnen. Suche ggf. leeren."
    end
    preview:SetText(safe(text))
    previewScroll.child:SetHeight(math.max(previewHeight, preview:GetStringHeight() + 12))
    previewScroll:SetVerticalScroll(math.min(previewScroll:GetVerticalScroll(), math.max(0, previewScroll.child:GetHeight() - previewHeight)))
    send:SetEnabled(plan and plan.complete and #plan.items > 0 and not running())
    status:SetText(safe(message or (running() and ns.AutoSend.GetStatus()) or (plan and not plan.complete and "Materialien fehlen; Paket noch nicht versandbereit.") or ""))
    for _, box in ipairs({ search, crafts, gold, silver, copper, note }) do box:SetEnabled(not running()) end
    refreshing = false
end
function UI.Initialize()
    if panel then return true end
    if not SendMailFrame then return false end
    panel = ns.MailPanel.CreatePage("PostfixRecipePanel", 3)
    title = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    title:SetPoint("TOPLEFT", 74, -34); title:SetPoint("TOPRIGHT", -17, -34)
    title:SetJustifyH("LEFT"); title:SetWordWrap(false)
    search = field("PostfixRecipeSearch", panel, 20, -78, 340, "", "Beruf oder Rezept suchen")
    scroll, content = makeScroll("PostfixRecipeScroll", panel, -105, listHeight)
    crafts = field("PostfixRecipeCrafts", panel, 20, -250, 70, "1", "Herstellungen")
    gold = field("PostfixRecipeGold", panel, 117, -250, 85, "", "Gold")
    silver = field("PostfixRecipeSilver", panel, 220, -250, 50, "", "Silber")
    copper = field("PostfixRecipeCopper", panel, 290, -250, 50, "", "Kupfer")
    note = field("PostfixRecipeNote", panel, 20, -300, 325, "", "Zusätzlicher Auftrag / Hinweis")
    previewScroll, previewScrollChild = makeScroll("PostfixRecipePreview", panel, -300, previewHeight)
    previewScroll.child = previewScrollChild
    preview = previewScrollChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    preview:SetPoint("TOPLEFT", 0, -2); preview:SetWidth(310); preview:SetJustifyH("LEFT"); preview:SetWordWrap(true)
    status = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("BOTTOMLEFT", 16, 32); status:SetWidth(350); status:SetHeight(22); status:SetJustifyH("LEFT"); status:SetWordWrap(true)
    send = CreateFrame("Button", "PostfixRecipeSend", panel, "UIPanelButtonTemplate")
    send:SetSize(230, 22); send:SetPoint("BOTTOMLEFT", 10, 4); send:SetText("Rezeptpaket senden")
    send:SetScript("OnClick", function()
        if running() then return end
        local money = ns.RecipePackages.Money(gold:GetText(), silver:GetText(), copper:GetText())
        local plan, reason = ns.RecipePackages.Plan(ns.selected, selected, crafts:GetText(), money, note:GetText())
        if not plan or not plan.complete then message = reason or "Materialien fehlen."; UI.Refresh(); return end
        local ok, result = ns.AutoSend.Start(ns.selected, plan.items, {
            rule = plan.rule, money = plan.money, subject = plan.subject, body = plan.body,
            onComplete = function(_, result) message = result; UI.Refresh() end,
        })
        if not ok then message = result end
        UI.Refresh()
    end)
    local cancel = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    cancel:SetSize(94, 22); cancel:SetPoint("BOTTOMRIGHT", -10, 4); cancel:SetText("Abbrechen")
    cancel:SetScript("OnClick", function() ns.AutoSend.Cancel("Rezeptversand abgebrochen."); UI.Refresh() end)
    panel:SetScript("OnHide", function()
        for _, box in ipairs({ search, crafts, gold, silver, copper, note }) do box:ClearFocus() end
    end)
    return true
end

function UI.Toggle()
    ns.MailPanel.SelectTab(UI.IsShown() and 2 or 3)
end
