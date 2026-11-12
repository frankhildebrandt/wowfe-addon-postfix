local _, ns = ...
local UI = {}
ns.RecipeUI = UI
local previewScrollChild
local panel, title, search, scroll, content, previewScroll, preview, crafts, gold, silver, copper, note, send, status
local buttons, selected, key, message = {}, nil, nil, nil
local refreshing = false
local function safe(value) return ns.Model.DisplayText(value or "") end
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
        self:SetVerticalScroll(math.max(0, math.min(math.max(0, child:GetHeight() - height), self:GetVerticalScroll() - delta * 40)))
    end)
    return frame, child
end
function UI.Refresh()
    if not panel or not panel:IsShown() or refreshing then return end
    refreshing = true
    if not ns.mailOpen or not SendMailFrame:IsShown() then panel:Hide(); refreshing = false; return end
    local contact = ns.selected
    if key ~= (contact and contact.key) then
        key, selected, message = contact and contact.key, nil, nil
        gold:SetText(""); silver:SetText(""); copper:SetText(""); note:SetText(""); crafts:SetText("1")
        search:SetText("")
    end
    title:SetText(safe(contact and ("Rezeptpaket: " .. (contact.name or "Empfänger")) or "Postfix · Rezeptpaket"))
    local entries = ns.RecipePackages.List(contact, search:GetText())
    local found
    for index, entry in ipairs(entries) do
        local button = buttons[index]
        if not button then
            button = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
            button:SetSize(310, 24); button:SetPoint("TOPLEFT", 0, -(index - 1) * 26)
            button:SetScript("OnClick", function(self)
                if running() then return end
                selected, message = self.entry, nil; UI.Refresh()
            end)
            buttons[index] = button
        end
        if selected and entry.recipe == selected.recipe then found = entry end
        button.entry = entry
        button:SetText(safe((selected and entry.recipe == selected.recipe and "> " or "") .. entry.label))
        button:SetEnabled(not running()); button:Show()
        button:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(safe(self.entry.label)); GameTooltip:Show()
        end)
        button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    selected = found
    for index = #entries + 1, #buttons do buttons[index]:Hide() end
    content:SetHeight(math.max(130, #entries * 26))
    scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(), math.max(0, content:GetHeight() - 130)))
    local money = ns.RecipePackages.Money(gold:GetText(), silver:GetText(), copper:GetText())
    local plan, reason
    if money then plan, reason = ns.RecipePackages.Plan(contact, selected, crafts:GetText(), money, note:GetText())
    else reason = "Geld: ganze Zahlen; Silber und Kupfer jeweils 0–99." end
    local text = plan and (plan.body .. "\n\nMaterialien:\n" .. table.concat(plan.lines, "\n")) or reason
    if #entries == 0 then
        text = "Keine gespeicherten Rezepte gefunden. Auf dem Empfänger die Berufsfenster erneut öffnen. Suche ggf. leeren."
    end
    preview:SetText(safe(text))
    previewScroll.child:SetHeight(math.max(140, preview:GetStringHeight() + 12))
    previewScroll:SetVerticalScroll(math.min(previewScroll:GetVerticalScroll(), math.max(0, previewScroll.child:GetHeight() - 140)))
    send:SetEnabled(plan and plan.complete and #plan.items > 0 and not running())
    status:SetText(safe(message or (running() and ns.AutoSend.GetStatus()) or (plan and not plan.complete and "Materialien fehlen; Paket noch nicht versandbereit.") or ""))
    for _, box in ipairs({ search, crafts, gold, silver, copper, note }) do box:SetEnabled(not running()) end
    refreshing = false
end
function UI.Toggle()
    if panel and panel:IsShown() then panel:Hide(); return end
    if not panel then
        if not SendMailFrame then return end
        panel = CreateFrame("Frame", "PostfixRecipePanel", SendMailFrame, "BackdropTemplate")
        panel:SetSize(370, 570); panel:SetPoint("TOPLEFT", MailFrame or SendMailFrame, "TOPRIGHT", 8, -6)
        panel:SetFrameStrata("DIALOG"); panel:EnableMouse(true)
        panel:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border", tile = true, tileSize = 32, edgeSize = 24 })
        title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", 16, -16); title:SetWidth(300); title:SetWordWrap(false); title:SetText("Postfix · Rezeptpaket")
        local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
        close:SetPoint("TOPRIGHT", -4, -4); close:SetScript("OnClick", function() panel:Hide() end)
        -- Hide until every control exists; setting initial text can fire scripts.
        panel:Hide()
        search = field("PostfixRecipeSearch", panel, 20, -60, 325, "", "Beruf oder Rezept suchen")
        scroll, content = makeScroll("PostfixRecipeScroll", panel, -90, 130)
        crafts = field("PostfixRecipeCrafts", panel, 20, -250, 70, "1", "Herstellungen")
        gold = field("PostfixRecipeGold", panel, 117, -250, 85, "", "Gold")
        silver = field("PostfixRecipeSilver", panel, 220, -250, 50, "", "Silber")
        copper = field("PostfixRecipeCopper", panel, 290, -250, 50, "", "Kupfer")
        note = field("PostfixRecipeNote", panel, 20, -300, 325, "", "Zusätzlicher Auftrag / Hinweis")
        previewScroll, previewScrollChild = makeScroll("PostfixRecipePreview", panel, -334, 140)
        previewScroll.child = previewScrollChild
        preview = previewScrollChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        preview:SetPoint("TOPLEFT", 0, -2); preview:SetWidth(310); preview:SetJustifyH("LEFT"); preview:SetWordWrap(true)
        status = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        status:SetPoint("TOPLEFT", 16, -482); status:SetWidth(335); status:SetHeight(36); status:SetJustifyH("LEFT"); status:SetWordWrap(true)
        send = CreateFrame("Button", "PostfixRecipeSend", panel, "UIPanelButtonTemplate")
        send:SetSize(230, 26); send:SetPoint("BOTTOMLEFT", 16, 16); send:SetText("Rezeptpaket senden")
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
        cancel:SetSize(94, 26); cancel:SetPoint("BOTTOMRIGHT", -16, 16); cancel:SetText("Abbrechen")
        cancel:SetScript("OnClick", function() ns.AutoSend.Cancel("Rezeptversand abgebrochen."); UI.Refresh() end)
        SendMailFrame:HookScript("OnHide", function() panel:Hide() end)
    end
    panel:Show(); UI.Refresh()
end
