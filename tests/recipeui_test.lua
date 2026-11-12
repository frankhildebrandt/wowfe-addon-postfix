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
for _, method in ipairs({ "SetAllPoints", "SetColorTexture", "SetTexCoord", "SetHighlightTexture",
    "RegisterForClicks", "ClearAllPoints", "SetJustifyH", "SetJustifyV", "SetWordWrap", "SetMaxLines",
    "SetFrameStrata", "SetFrameLevel", "EnableMouse", "SetBackdropColor", "EnableMouseWheel", "SetOwner" }) do
    Frame[method] = function() end
end
function CreateFrame(_, name, parent) return NewFrame(name, parent) end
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
assert(loadfile("Postfix/RecipePackages.lua"))("Postfix", ns)
local recipe = { recipeID = 1, name = "Leinenverband", slots = { { quantity = 1, alternatives = { 2589 } } } }
local contact = { key = "target", professions = { { skillLineID = 129, name = "Erste Hilfe" } }, recipes = { [129] = { details = { [1] = recipe } } } }
ns.selected = contact
ns.Inventory = { Scan = function() return { groups = { { items = { { itemID = 2589, name = "Leinenstoff", bagID = 0, slot = 1, count = 20 } } } } } end }
local started, busy
ns.AutoSend = {
    IsRunning = function() return busy end, GetStatus = function() return "Wird versendet" end,
    Start = function(target, items, options) started = { target = target, items = items, options = options }; busy = true; return true end,
    Cancel = function() busy = false end,
}
MailFrame = NewFrame("MailFrame")
SendMailFrame = NewFrame("SendMailFrame", MailFrame)
assert(loadfile("Postfix/RecipeUI.lua"))("Postfix", ns)
ns.RecipeUI.Toggle()
check(frames.PostfixRecipePanel:IsShown() and not frames.PostfixRecipeSend:IsEnabled(), "Opening browser requires recipe choice")
local choice
for _, frame in ipairs(allFrames) do if frame.entry and frame.entry.recipe == recipe then choice = frame end end
assert(choice):RunScript("OnClick")
check(frames.PostfixRecipeSend:IsEnabled(), "Choosing recipe enables complete package")
frames.PostfixRecipeCrafts:SetText("3")
frames.PostfixRecipeGold:SetText("2")
frames.PostfixRecipeSilver:SetText("15")
frames.PostfixRecipeNote:SetText("Bitte zurückschicken")
frames.PostfixRecipeSend:RunScript("OnClick")
check(started and started.target == contact and started.items[1].count == 3, "UI hands exact quantity and recipient to sender")
check(started.options.money == 21500 and started.options.body:find("Bitte zurückschicken", 1, true), "UI hands payment and briefing to sender")
check(not frames.PostfixRecipeSend:IsEnabled() and not frames.PostfixRecipeGold:IsEnabled(), "Active sending locks package editing")
busy = false; started.options.onComplete(true, "Versendet")
ns.selected = { key = "other", professions = {} }
ns.RecipeUI.Refresh()
check(frames.PostfixRecipeGold:GetText() == "" and frames.PostfixRecipeNote:GetText() == "" and not frames.PostfixRecipeSend:IsEnabled(), "Recipient change clears previous job and payment")
SendMailFrame:Hide()
check(not frames.PostfixRecipePanel:IsShown(), "Closing mail hides recipe browser")
print("Recipe UI: " .. checks .. " checks passed")
