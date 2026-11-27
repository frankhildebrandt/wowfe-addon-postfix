local _, ns = ...
local UI = {}
ns.MailPanel = UI

local frame
local pages = {}
local selected, dismissed = 1, false
local labels = { "Empfänger", "Autoversand", "Rezeptpaket" }
local function view(index)
    if index == 1 then return ns.RecipientUI end
    return index == 2 and ns.SuggestionsUI or ns.RecipeUI
end

local function updateTabs()
    local hasRecipient = ns.selected ~= nil
    if not hasRecipient then selected = 1
    elseif selected == 1 then selected = 2 end
    for index, tab in ipairs(frame.Tabs) do
        tab.isDisabled = (index == 1 and hasRecipient) or (index > 1 and not hasRecipient)
    end
    PanelTemplates_SetTab(frame, selected)
end

function UI.Initialize()
    if frame then return true end
    if not SendMailFrame then return false end
    frame = CreateFrame("Frame", "PostfixMailPanel", SendMailFrame, "ButtonFrameTemplate")
    frame:SetSize(338, 424)
    frame:SetPoint("TOPLEFT", MailFrame or SendMailFrame, "TOPRIGHT", 12, 0)
    frame:SetFrameStrata("HIGH")
    frame:SetFrameLevel(SendMailFrame:GetFrameLevel() + 2)
    frame:EnableMouse(true)
    frame:SetPortraitToAsset("Interface\\MailFrame\\Mail-Icon")
    frame:SetTitle("Postfix · Empfänger")
    frame:Hide()
    frame.CloseButton:SetScript("OnClick", function()
        dismissed = true
        UI.Hide()
    end)
    frame.Tabs = {}
    for index, label in ipairs(labels) do
        local tab = CreateFrame("Button", "PostfixMailPanelTab" .. index, frame, "FriendsFrameTabTemplate")
        tab:SetID(index)
        tab:SetText(label)
        frame.Tabs[index] = tab
        PanelTemplates_TabResize(tab, 0)
        tab:SetScript("OnClick", function(self)
            UI.SelectTab(self:GetID())
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        end)
    end
    PanelTemplates_SetNumTabs(frame, #labels)
    -- Match MailFrame's tab anchors after SetNumTabs has applied its defaults.
    frame.Tabs[1]:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 14, -30)
    for index = 2, #labels do
        frame.Tabs[index]:ClearAllPoints()
        frame.Tabs[index]:SetPoint("LEFT", frame.Tabs[index - 1], "RIGHT", -8, 0)
    end
    updateTabs()
    SendMailFrame:HookScript("OnHide", function()
        UI.Hide()
        selected, dismissed = 1, false
        updateTabs()
    end)
    SendMailFrame:HookScript("OnShow", function()
        dismissed = false
        if ns.SuggestionsUI then ns.SuggestionsUI.Refresh() end
    end)
    return true
end

function UI.CreatePage(name, index)
    if not UI.Initialize() then return nil end
    local page = CreateFrame("Frame", name, frame)
    page:SetAllPoints(frame)
    page:Hide()
    pages[index] = page
    return page
end

function UI.GetSelectedTab() return selected end
function UI.GetWidth() return frame and frame:GetWidth() or 338 end
function UI.GetHeight() return frame and frame:GetHeight() or 424 end

function UI.Refresh()
    if not UI.Initialize() then return false end
    if not ns.mailOpen or not SendMailFrame:IsShown() then UI.Hide(); return false end
    updateTabs()
    if dismissed then return false end
    local anchor = MailFrame or SendMailFrame
    local height = anchor:GetHeight()
    frame:SetWidth(math.max(338, anchor:GetWidth()))
    frame:SetHeight(math.max(424, height))
    if not pages[selected] then
        local pageUI = view(selected)
        if pageUI then pageUI.Initialize() end
    end
    frame:SetTitle("Postfix · " .. labels[selected])
    for index, page in pairs(pages) do page:SetShown(index == selected) end
    frame:Show()
    return true
end

function UI.SelectTab(index)
    if not labels[index] then return end
    if (index == 1 and ns.selected) or (index > 1 and not ns.selected) then return end
    if not ns.mailOpen or not SendMailFrame or not SendMailFrame:IsShown() then return end
    if not UI.Initialize() then return end
    selected, dismissed = index, false
    if UI.Refresh() then
        local pageUI = view(selected)
        if pageUI then pageUI.Refresh() end
    end
end

function UI.Hide()
    for _, page in pairs(pages) do page:Hide() end
    if frame then frame:Hide() end
    if GameTooltip then GameTooltip:Hide() end
end
