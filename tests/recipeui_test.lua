-- Standalone frame mocks verify user-driven selection and queue handoff.
local checks = 0
local function check(condition, message)
    checks = checks + 1
    assert(condition, message)
end

local frames, allFrames = {}, {}
local Frame = {}
Frame.__index = Frame
local function NewFrame(name, parent)
    local frame = setmetatable({ name = name, parent = parent, children = {}, scripts = {}, hooks = {},
        shown = true, enabled = true, width = 100, height = 24, text = "", scroll = 0 }, Frame)
    if name then frames[name] = frame end
    if parent then parent.children[#parent.children + 1] = frame end
    allFrames[#allFrames + 1] = frame
    return frame
end
function Frame:SetScript(name, callback) self.scripts[name] = callback end
function Frame:HookScript(name, callback)
    self.hooks[name] = self.hooks[name] or {}
    self.hooks[name][#self.hooks[name] + 1] = callback
end
function Frame:RunScript(name, ...)
    if self.scripts[name] then self.scripts[name](self, ...) end
    for _, callback in ipairs(self.hooks[name] or {}) do callback(self, ...) end
end
function Frame:Show()
    local changed = not self.shown
    self.shown = true
    if changed then self:RunScript("OnShow") end
end
function Frame:Hide()
    local changed = self.shown
    self.shown = false
    if changed then self:RunScript("OnHide") end
end
function Frame:SetShown(value) if value then self:Show() else self:Hide() end end
function Frame:IsShown() return self.shown and (not self.parent or self.parent:IsShown()) end
function Frame:SetEnabled(value) self.enabled = value end
function Frame:IsEnabled() return self.enabled end
function Frame:SetSize(width, height) self.width, self.height = width, height end
function Frame:SetWidth(width) self.width = width end
function Frame:SetHeight(height) self.height = height end
function Frame:GetWidth() return self.width end
function Frame:GetHeight() return self.height end
function Frame:SetText(value) self.text = value end
function Frame:GetText() return self.text end
function Frame:SetChecked(value) self.checked = value end
function Frame:GetChecked() return self.checked end
function Frame:SetPoint(...) self.point = { ... } end
function Frame:SetBackdrop(value) self.backdrop = value end
function Frame:SetBackdropBorderColor(...) self.borderColor = { ... } end
function Frame:SetTextColor(...) self.textColor = { ... } end
function Frame:SetTexture(value) self.texture = value end
function Frame:GetFrameLevel() return 5 end
function Frame:SetVerticalScroll(value) self.scroll = value end
function Frame:GetVerticalScroll() return self.scroll end
function Frame:SetScrollChild(child) self.scrollChild = child end
function Frame:CreateTexture() return NewFrame(nil, self) end
function Frame:CreateFontString() return NewFrame(nil, self) end
function Frame:SetBagItem(bagID, slot) self.bagID, self.slot = bagID, slot; self.lines = {} end
function Frame:AddLine(text) self.lines[#self.lines + 1] = text end
function Frame:SetHyperlink(link) self.hyperlink = link end
for _, method in ipairs({ "SetAllPoints", "SetColorTexture", "SetTexCoord", "SetHighlightTexture",
    "RegisterForClicks", "ClearAllPoints", "SetJustifyH", "SetJustifyV", "SetWordWrap", "SetMaxLines",
    "SetFrameStrata", "SetFrameLevel", "EnableMouse", "SetBackdropColor", "EnableMouseWheel", "SetOwner" }) do
    Frame[method] = function() end
end
function Frame:SetID(value) self.id = value end
function Frame:GetID() return self.id end
function Frame:SetTitle(value) self.title = value end
function Frame:SetPortraitToAsset(value) self.portrait = value end
function CreateFrame(_, name, parent, template)
    local frame = NewFrame(name, parent)
    frame.template = template
    if template == "ButtonFrameTemplate" then
        frame.CloseButton = NewFrame(name .. "CloseButton", frame)
    end
    return frame
end
function PanelTemplates_SetNumTabs(frame, count) frame.numTabs = count end
function PanelTemplates_SetTab(frame, index)
    frame.selectedTab = index
    for id, tab in ipairs(frame.Tabs) do tab:SetEnabled(not tab.isDisabled and id ~= index) end
end
function PanelTemplates_TabResize(tab) tab:SetWidth(110) end
GameTooltip = NewFrame("GameTooltip")
ITEM_QUALITY_COLORS = { [2] = { r = 0.12, g = 1, b = 0 } }
RAID_CLASS_COLORS = { MAGE = { r = 0.2, g = 0.7, b = 1 } }


function Frame:SetAutoFocus() end
function Frame:SetMaxLetters() end
function Frame:ClearFocus() end
function Frame:GetStringHeight() return 180 end
function Frame:SetText(value) self.text = value; self:RunScript("OnTextChanged") end
local ns = { mailOpen = true }
assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
ns.db = ns.Model.NewDatabase()
ns.current = { key = "sender" }
assert(loadfile("Postfix/RecipePackages.lua"))("Postfix", ns)
assert(loadfile("Postfix/Delivery.lua"))("Postfix", ns)
local recipe = { recipeID = 1, name = "Leinenverband", slots = { { quantity = 1, alternatives = { 2589 } } } }
local cooking = { recipeID = 2, name = "Einfaches Lagerfeuer", slots = { { quantity = 1, alternatives = { 4470 } } } }
local contact = { key = "target", name = "Borin Sturmfall", professions = {
    { skillLineID = 129, name = "Erste Hilfe", icon = 135966, rank = 40, maxRank = 75 },
    { skillLineID = 185, name = "Kochkunst", icon = 133971 },
}, recipes = { [129] = { details = { [1] = recipe } }, [185] = { details = { [2] = cooking } } } }
C_Item = { GetItemInfo = function(id) if id == 4470 then return "Einfaches Holz" end end }
C_TradeSkillUI = { GetRecipeLink = function(id)
    return "|cffffd100|Henchant:" .. id .. "|h[Originalrezept]|h|r"
end }
ns.selected = contact
ns.Inventory = { Scan = function() return { groups = { { id = "cloth", label = "Stoffe", items = { { itemID = 2589, name = "Leinenstoff", bagID = 0, slot = 1, count = 20 } } } } } end }
local started, busy
ns.AutoSend = {
    IsRunning = function() return busy end, GetStatus = function() return "Wird versendet" end,
    Start = function(target, items, options) started = { target = target, items = items, options = options }; busy = true; return true end,
    Cancel = function() busy = false end,
}
MailFrame = NewFrame("MailFrame")
MailFrame:SetSize(338, 424)
SendMailFrame = NewFrame("SendMailFrame", MailFrame)
assert(loadfile("Postfix/RecipeUI.lua"))("Postfix", ns)
assert(loadfile("Postfix/MailPanel.lua"))("Postfix", ns)
assert(loadfile("Postfix/RecipientUI.lua"))("Postfix", ns)
assert(loadfile("Postfix/SuggestionsUI.lua"))("Postfix", ns)
ns.SuggestionsUI.Initialize()
check(frames.PostfixSuggestionsPanel:IsShown(), "Mail starts with the normal shipment pouch visible")
local shell = frames.PostfixMailPanel
local autoTab, recipeTab = frames.PostfixMailPanelTab2, frames.PostfixMailPanelTab3
check(shell.selectedTab == 2 and shell.numTabs == 3
    and autoTab.template == "FriendsFrameTabTemplate" and recipeTab.template == "FriendsFrameTabTemplate"
    and autoTab:GetText() == "Autoversand" and recipeTab:GetText() == "Rezeptpaket",
    "Both workflows use the same native bottom-tab template as inbox and send mail")
recipeTab:RunScript("OnClick")
check(shell.selectedTab == 3 and shell.title == "Postfix · Rezeptpaket"
    and frames.PostfixRecipePanel.parent == shell and frames.PostfixSuggestionsPanel.parent == shell,
    "Clicking the recipe tab changes the shared frame's page, title and selected-tab state")
check(not started and shell:GetHeight() == MailFrame:GetHeight() and shell:GetWidth() == MailFrame:GetWidth(),
    "Tab navigation never sends mail and matches the native mail frame dimensions")
for _, size in ipairs({ { 338, 424 }, { 384, 512 } }) do
    MailFrame:SetSize(size[1], size[2])
    ns.SuggestionsUI.Refresh()
    local field, preview = frames.PostfixRecipeCopper, frames.PostfixRecipePreview
    check(field.point[2] + field:GetWidth() < shell:GetWidth() - 10
        and -preview.point[3] + preview:GetHeight() <= shell:GetHeight() - 64
        and preview:GetHeight() >= 60, "Recipe inputs and scrolling preview fit both native and enlarged mail frames")
end
MailFrame:SetSize(338, 424)
ns.SuggestionsUI.Refresh()
check(frames.PostfixRecipePanel:IsShown() and not frames.PostfixRecipeSend:IsEnabled(), "Opening browser requires recipe choice")
check(ns.RecipeUI.IsShown() and not frames.PostfixSuggestionsPanel:IsShown(), "Recipe view replaces the shipment pouch instead of overlapping it")
check(frames.PostfixRecipeProfession1.label:GetText() == "Erste Hilfe 40/75"
    and frames.PostfixRecipeProfession1.icon.texture == 135966
    and frames.PostfixRecipeProfession2.label:GetText() == "Kochkunst"
    and frames.PostfixRecipeProfession2.icon.texture == 133971, "Recipe list groups professions under named headers with their original icons")
ns.SuggestionsUI.Refresh()
check(ns.RecipeUI.IsShown() and not frames.PostfixSuggestionsPanel:IsShown(), "Bag and recipient refresh cannot bring the pouch behind the recipe view")
local choice
for _, frame in ipairs(allFrames) do if frame.entry and frame.entry.recipe == recipe then choice = frame end end
assert(choice):RunScript("OnClick")
check(choice:GetText():find("|Henchant:1", 1, true) and not choice:GetText():find("||H", 1, true), "Recipe rows render native hyperlinks without escaping their markup")
choice:RunScript("OnEnter")
check(GameTooltip.hyperlink == C_TradeSkillUI.GetRecipeLink(1) and GameTooltip:IsShown(), "Mouseover displays the original recipe tooltip via its native hyperlink")
choice:RunScript("OnLeave")
check(not GameTooltip:IsShown(), "Leaving a recipe hides the native tooltip")
check(frames.PostfixRecipeSend:IsEnabled(), "Choosing recipe enables complete package")
local previewText
for _, frame in ipairs(allFrames) do
    if frame:GetText():find("Materialien:", 1, true) then previewText = frame:GetText() end
end
check(previewText and previewText:find("Versand: 1 Brief", 1, true) and previewText:find("Zustellung ca. 1 Std.", 1, true),
    "Recipe preview shows letters and the expected delivery time")
frames.PostfixRecipeCrafts:SetText("3")
frames.PostfixRecipeGold:SetText("2")
frames.PostfixRecipeSilver:SetText("15")
frames.PostfixRecipeNote:SetText("Bitte zurückschicken")
frames.PostfixRecipeSend:RunScript("OnClick")
check(started and started.target == contact and started.items[1].count == 3, "UI hands exact quantity and recipient to sender")
check(started.options.money == 21500 and started.options.body:find("Bitte zurückschicken", 1, true), "UI hands payment and briefing to sender")
check(not frames.PostfixRecipeSend:IsEnabled() and not frames.PostfixRecipeGold:IsEnabled(), "Active sending locks package editing")
local activeSend = started
autoTab:RunScript("OnClick")
check(busy and frames.PostfixAutoSendCancel:IsShown() and not frames.PostfixAutoSendButton:IsEnabled(),
    "Switching to Autoversand preserves the running recipe shipment and offers cancellation")
recipeTab:RunScript("OnClick")
check(busy and started == activeSend and not frames.PostfixRecipeSend:IsEnabled(),
    "Switching back neither restarts nor stops the active shipment")
busy = false; started.options.onComplete(true, "Versendet")
ns.SuggestionsUI.Refresh()
check(not frames.PostfixSuggestionsPanel:IsShown(), "Send status refresh keeps the underlying shipment pouch hidden")
autoTab:RunScript("OnClick")
check(not ns.RecipeUI.IsShown() and frames.PostfixSuggestionsPanel:IsShown() and shell.selectedTab == 2,
    "Autoversand tab restores the pouch inside the same frame")
recipeTab:RunScript("OnClick")
check(ns.RecipeUI.IsShown() and not frames.PostfixSuggestionsPanel:IsShown()
    and frames.PostfixRecipeNote:GetText() == "Bitte zurückschicken", "Reopening preserves the recipe draft and still shows only one view")
ns.RecipeUI.Toggle()
check(frames.PostfixSuggestionsPanel:IsShown(), "Toggling the recipe view off restores the pouch")
ns.RecipeUI.Toggle()
local cookingChoice
for _, frame in ipairs(allFrames) do if frame.entry and frame.entry.recipe == cooking then cookingChoice = frame end end
cookingChoice:RunScript("OnClick")
local missingName
for _, frame in ipairs(allFrames) do
    if frame:GetText():find("Fehlt:", 1, true) and frame:GetText():find("Einfaches Holz", 1, true) then missingName = true end
end
check(missingName, "Missing material preview uses the item name even when that item is absent from inventory")
frames.PostfixRecipeSearch:SetText("koch")
check(frames.PostfixRecipeProfession1.label:GetText() == "Kochkunst"
    and not frames.PostfixRecipeProfession2:IsShown(), "Search keeps only matching profession headers and hides recycled headers")
ns.selected = { key = "other", professions = {} }
ns.SuggestionsUI.Refresh()
check(frames.PostfixRecipeGold:GetText() == "" and frames.PostfixRecipeNote:GetText() == "" and not frames.PostfixRecipeSend:IsEnabled(), "Recipient change clears previous job and payment")
check(not frames.PostfixSuggestionsPanel:IsShown(), "Recipient changes leave only the active recipe view visible")
SendMailFrame:Hide()
check(not frames.PostfixRecipePanel:IsShown(), "Closing mail hides recipe browser")
check(not frames.PostfixSuggestionsPanel:IsShown(), "Mailbox closure never restores a visible pouch")
ns.RecipeUI.Toggle()
check(not ns.RecipeUI.IsShown(), "Recipe browser cannot open outside the send-mail tab")
SendMailFrame:Show()
check(frames.PostfixSuggestionsPanel:IsShown() and not ns.RecipeUI.IsShown(), "Returning to send-mail opens just the normal pouch")
shell.CloseButton:RunScript("OnClick")
ns.SuggestionsUI.Refresh()
check(not shell:IsShown() and not frames.PostfixSuggestionsPanel:IsShown(), "Closing the shared panel stays closed during background refresh")
SendMailFrame:Hide(); SendMailFrame:Show()
check(shell:IsShown() and shell.selectedTab == 2, "Returning to the send-mail tab reopens the shared panel on Autoversand")
recipeTab:RunScript("OnClick")
ns.selected = nil
ns.SuggestionsUI.Refresh()
check(shell.selectedTab == 1 and frames.PostfixRecipientPanel:IsShown()
    and not ns.RecipeUI.IsShown() and shell.Tabs[3].isDisabled,
    "Clearing the address while browsing recipes returns to recipient selection and locks recipe shipping")
ns.selected = contact
ns.SuggestionsUI.Refresh()
check(shell.selectedTab == 2 and frames.PostfixSuggestionsPanel:IsShown() and shell.Tabs[1].isDisabled,
    "Resolving another recipient after clearing the address always advances to Autoversand")
print("Recipe UI: " .. checks .. " checks passed")
