local checks = 0
local function check(condition, message)
    checks = checks + 1
    assert(condition, message)
end

local frames, Frame, frameCount = {}, {}, 0
Frame.__index = Frame
local function NewFrame(name, parent)
    local frame = setmetatable({ name = name, parent = parent, children = {}, scripts = {},
        shown = true, checked = false, enabled = true, text = "", height = 24, scroll = 0 }, Frame)
    if name then frames[name] = frame end
    if parent then parent.children[#parent.children + 1] = frame end
    frameCount = frameCount + 1
    return frame
end
function Frame:SetScript(name, callback) self.scripts[name] = callback end
function Frame:Fire(name, ...) if self.scripts[name] then self.scripts[name](self, ...) end end
function Frame:Show() self.shown = true; self:Fire("OnShow") end
function Frame:Hide() local old = self.shown; self.shown = false; if old then self:Fire("OnHide") end end
function Frame:SetShown(value) if value then self:Show() else self:Hide() end end
function Frame:IsShown() return self.shown and (not self.parent or self.parent:IsShown()) end
function Frame:SetSize(width, height) self.width, self.height = width, height end
function Frame:SetWidth(width) self.width = width end
function Frame:SetHeight(height) self.height = height end
function Frame:GetHeight() return self.height end
function Frame:SetText(value) self.text = value; self:Fire("OnTextChanged", false) end
function Frame:GetText() return self.text end
function Frame:SetChecked(value) self.checked = value end
function Frame:GetChecked() return self.checked end
function Frame:SetEnabled(value) self.enabled = value end
function Frame:GetFrameLevel() return self.frameLevel or 4 end
function Frame:SetFrameLevel(value) self.frameLevel = value end
function Frame:GetFrameStrata() return self.strata or "MEDIUM" end
function Frame:SetFrameStrata(value) self.strata = value end
function Frame:SetScale(value) self.scale = value end
function Frame:SetMovable(value) self.movable = value end
function Frame:SetClampedToScreen(value) self.clamped = value end
function Frame:RegisterForDrag(...) self.dragButtons = { ... } end
function Frame:StartMoving() self.moving = true end
function Frame:StopMovingOrSizing() self.moving = false end
function Frame:SetBackdrop(value) self.backdrop = value end
function Frame:ClearAllPoints() self.point = nil end
function Frame:SetParent(parent)
    if self.parent == parent then return end
    if self.parent then
        for index, child in ipairs(self.parent.children) do
            if child == self then table.remove(self.parent.children, index); break end
        end
    end
    self.parent = parent
    if parent then parent.children[#parent.children + 1] = self end
end
function Frame:CreateFontString() return NewFrame(nil, self) end
function Frame:SetScrollChild(child) self.scrollChild = child end
function Frame:SetVerticalScroll(value) self.scroll = value end
function Frame:GetVerticalScroll() return self.scroll end
function Frame:ClearFocus() self.focused = false end
function Frame:SetPoint(...) self.point = { ... } end
for _, method in ipairs({ "SetAutoFocus", "SetFontObject", "SetMultiLine", "SetMaxLetters", "SetJustifyH",
    "SetWordWrap", "EnableMouseWheel", "SetHighlightTexture", "EnableMouse" }) do
    Frame[method] = function() end
end
CreateFrame = function(_, name, parent) return NewFrame(name, parent) end
UIParent = NewFrame("UIParent")
UISpecialFrames = {}
C_Item = { GetItemInfo = function(id) if id == 2589 then return "Leinenstoff" end end }

local ns = {}
assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
assert(loadfile("Postfix/Rules.lua"))("Postfix", ns)
ns.db = ns.Model.NewDatabase()
ns.current = ns.Model.SaveCharacter(ns.db, { name = "Sender Prime", realm = "Forever", realmID = 93, faction = "Horde" })
local alva = ns.Model.SaveCharacter(ns.db, {
    name = "Alva Silberschein", realm = "Forever", realmID = 93, faction = "Horde",
    professions = { { skillLineID = 197, name = "Schneiderei" } },
})
local friendKey = ns.Model.CharacterKey("Borin Sturmfall", "Forever", 93)
ns.Model.SaveSocial(ns.db, ns.current.key, "friends", { { name = "Borin Sturmfall", realm = "Forever", realmID = 93 } })
local settings, nextID, running, cancellations = { enabled = false, sellGrey = false, sellWorseGear = false, rules = {} }, 1, false, 0
local settingsWrites = 0
local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, child in pairs(value) do result[key] = Copy(child) end
    return result
end
ns.Automation = {
    GetSettings = function() return settings end,
    SetEnabled = function(value) settingsWrites = settingsWrites + 1; settings.enabled = value end,
    SetSellGrey = function(value) settingsWrites = settingsWrites + 1; settings.sellGrey = value end,
    SetSellWorseGear = function(value) settingsWrites = settingsWrites + 1; settings.sellWorseGear = value end,
    GetStatus = function() return running and "Versand läuft" or "" end,
    IsRunning = function() return running end,
    Cancel = function() running = false; cancellations = cancellations + 1 end,
    SaveRule = function(rule)
        settingsWrites = settingsWrites + 1
        if not rule.recipientKey then return nil, "Bitte einen Empfänger auswählen." end
        if not next(rule.groups) and not next(rule.items) then return nil, "Bitte Gruppen oder Items auswählen." end
        local saved = Copy(rule)
        if not saved.id then saved.id = nextID; nextID = nextID + 1; settings.rules[#settings.rules + 1] = saved
        else
            for index, existing in ipairs(settings.rules) do if existing.id == saved.id then settings.rules[index] = saved end end
        end
        return saved
    end,
    DeleteRule = function(id)
        settingsWrites = settingsWrites + 1
        for index, rule in ipairs(settings.rules) do if rule.id == id then table.remove(settings.rules, index); return true end end
    end,
}

assert(loadfile("Postfix/AutomationUI.lua"))("Postfix", ns)
local UI = ns.AutomationUI
check(UI.Initialize(), "Settings can initialize away from mailbox")
local panel = frames.PostfixAutomationPanel
check(not panel:IsShown() and panel.parent == UIParent, "Settings are independent of the mail UI and initially hidden")
check(UISpecialFrames[1] == "PostfixAutomationPanel", "Escape closes the settings window")
UI.Initialize()
check(#UISpecialFrames == 1, "Repeated initialization does not duplicate escape handling")
UI.Toggle()
check(panel:IsShown(), "Slash-command toggle opens configuration")
local mailToggle, saleToggle, gearToggle = frames.PostfixAutomationEnabled, frames.PostfixAutomationSellGrey,
    frames.PostfixAutomationSellWorseGear
check(gearToggle and not mailToggle:GetChecked() and not saleToggle:GetChecked() and not gearToggle:GetChecked(),
    "Mail automation and both sale options start opt-in")
check(gearToggle.label:GetText():find("Gegenstandsstufe", 1, true)
    and gearToggle.label:GetText():find("Ausrüstungssets bleiben geschützt", 1, true),
    "Equipment sale explains the comparison and saved-set protection")
mailToggle:SetChecked(true); mailToggle:Fire("OnClick")
check(settings.enabled and not settings.sellGrey, "Mail setting does not enable automatic sales")
saleToggle:SetChecked(true); saleToggle:Fire("OnClick")
check(settings.enabled and settings.sellGrey, "Grey sales have an independent persisted toggle")
mailToggle:SetChecked(false); mailToggle:Fire("OnClick")
check(not settings.enabled and settings.sellGrey, "Grey sales remain enabled when automatic mail is disabled")
gearToggle:SetChecked(true); gearToggle:Fire("OnClick")
check(settings.sellWorseGear and settings.sellGrey and not settings.enabled,
    "Worse equipment sale has an independent persisted toggle")
saleToggle:SetChecked(false); saleToggle:Fire("OnClick")
check(settings.sellWorseGear and not settings.sellGrey, "Worse equipment sale works without grey sales")
settings.sellWorseGear = nil; UI.Refresh()
check(not gearToggle:GetChecked(), "Old settings without the equipment option display it as disabled")
settings.sellWorseGear = true; UI.Refresh()
check(gearToggle:GetChecked(), "Refreshing reflects the saved equipment option")
gearToggle:SetChecked(false); gearToggle:Fire("OnClick")
check(not settings.sellWorseGear, "The equipment sale checkbox also disables the setting")
local disenchant = frames.PostfixAutomationGroup_disenchant
check(disenchant and not disenchant:GetChecked(), "Disenchant equipment is an opt-in automation group")

local recipient, items = frames.PostfixAutomationRecipient, frames.PostfixAutomationItems
frames.PostfixAutomationSave:Fire("OnClick")
check(#settings.rules == 0, "An unselected recipient cannot create a rule")
recipient:SetText("Silberschein"); recipient:Fire("OnTextChanged", true)
check(frames.PostfixAutomationPicker:IsShown() and frames.PostfixAutomationContact1.contact.key == alva.key,
    "Recipient search resolves a surname to the full saved character")
frames.PostfixAutomationContact1:Fire("OnClick")
check(recipient:GetText() == "Alva Silberschein" and not frames.PostfixAutomationPicker:IsShown(),
    "Selecting a recipient retains full Forever names and closes the picker")
frames.PostfixAutomationSave:Fire("OnClick")
check(#settings.rules == 0, "An empty rule cannot be saved")
frames.PostfixAutomationGroup_cloth:SetChecked(true)
items:SetText("2589, 2592; 2589")
frames.PostfixAutomationSave:Fire("OnClick")
check(#settings.rules == 1 and settings.rules[1].recipientKey == alva.key, "Save stores the selected character key")
check(settings.rules[1].groups.cloth and settings.rules[1].items[2589] and settings.rules[1].items[2592],
    "Whole group and individual item IDs can coexist in one rule")
check(settings.rules[1].enabled and frames.PostfixAutomationDelete.enabled, "Saved rules are active and editable")
check(items:GetText() == "2589, 2592", "Saved item IDs are shown once in a stable sorted order")
frames.PostfixAutomationRecipients:Fire("OnClick")
check(recipient:GetText() == alva.name and frames.PostfixAutomationContact2:IsShown(),
    "Opening the complete recipient list preserves the visibly selected saved recipient")
frames.PostfixAutomationRecipients:Fire("OnClick")
check(not frames.PostfixAutomationPicker:IsShown(), "Recipient button also closes its picker")

items:SetText("765")
UI.Refresh()
check(items:GetText() == "765", "Queue and roster refreshes preserve unfinished item edits")
UI.Toggle(); UI.Toggle()
check(items:GetText() == "765", "Closing and reopening settings preserves unfinished edits")
frames.PostfixAutomationRule1:Fire("OnClick")
check(items:GetText() == "2589, 2592" and recipient:GetText() == "Alva Silberschein", "Selecting a saved rule reloads its values")
frames.PostfixAutomationRuleEnabled:SetChecked(false)
items:SetText("|cffffffff|Hitem:2589:0:0:0|h[Leinenstoff]|h|r")
frames.PostfixAutomationSave:Fire("OnClick")
check(#settings.rules == 1 and not settings.rules[1].enabled and settings.rules[1].items[2589] and not settings.rules[1].items[2592],
    "Editing updates a rule in place, supports pasted links and persists per-rule disablement")
items:SetText("2589, not-an-item")
frames.PostfixAutomationSave:Fire("OnClick")
check(settings.rules[1].items[2589] and not settings.rules[1].items[765], "Malformed IDs cannot partially overwrite saved rules")

frames.PostfixAutomationNew:Fire("OnClick")
check(recipient:GetText() == "" and items:GetText() == "" and not frames.PostfixAutomationDelete.enabled,
    "New rule clears the editor without changing an existing rule")
recipient:SetText("Borin"); recipient:Fire("OnTextChanged", true)
frames.PostfixAutomationContact1:Fire("OnClick")
items:SetText("765")
GetCursorInfo = function() return "item", 2589 end
local cleared = false
ClearCursor = function() cleared = true end
items:Fire("OnReceiveDrag")
check(items:GetText() == "765, 2589" and cleared, "Dragging a bag item adds its ID and returns the cursor item")
frames.PostfixAutomationSave:Fire("OnClick")
check(#settings.rules == 2 and settings.rules[2].recipientKey == friendKey and settings.rules[2].items[2589],
    "A friend can receive an individual-items-only rule")
recipient:SetText("Alva"); recipient:Fire("OnTextChanged", true)
frames.PostfixAutomationSave:Fire("OnClick")
check(settings.rules[2].recipientKey == friendKey, "Typing after selecting clears stale recipient identity until a new list choice")
frames.PostfixAutomationRule2:Fire("OnClick")
frames.PostfixAutomationDelete:Fire("OnClick")
check(#settings.rules == 1 and settings.rules[1].recipientKey == alva.key and not frames.PostfixAutomationRule2:IsShown(),
    "Delete removes only the selected rule and updates the bounded rule list")

ns.selected = alva
frames.PostfixAutomationNew:Fire("OnClick")
check(recipient:GetText() == alva.name, "A new rule can inherit the currently selected mailbox recipient")
disenchant:SetChecked(true)
frames.PostfixAutomationSave:Fire("OnClick")
check(#settings.rules == 2 and settings.rules[2].groups.disenchant
    and not next(settings.rules[2].items) and not settings.rules[2].groups.cloth,
    "Disenchant equipment can be saved as a group-only rule")
disenchant:SetChecked(false)
frames.PostfixAutomationRule2:Fire("OnClick")
check(disenchant:GetChecked(), "Selecting a saved disenchant rule restores the group selection")
frames.PostfixAutomationNew:Fire("OnClick")
check(not disenchant:GetChecked(), "New rules do not inherit automatic disenchant selection")
running = true; UI.Refresh()
check(frames.PostfixAutomationStop:IsShown(), "Running automatic mail has a visible stop control")
frames.PostfixAutomationStop:Fire("OnClick")
check(cancellations == 1 and not frames.PostfixAutomationStop:IsShown(), "Stop control cancels the run")
UI.Toggle()
check(not panel:IsShown(), "Configuration toggle closes the window")

-- Embed the existing complete form in a native Settings scroll-content frame.
check(UI.Attach(nil) == nil and panel.parent == UIParent, "missing settings parent cannot detach the form")
frames.PostfixAutomationNew:Fire("OnClick")
recipient:SetText("Borin"); recipient:Fire("OnTextChanged", true)
frames.PostfixAutomationContact1:Fire("OnClick")
items:SetText("765, 2592")
frames.PostfixAutomationRuleEnabled:SetChecked(false)
frames.PostfixAutomationGroup_cloth:SetChecked(true)
local savedCallback = frames.PostfixAutomationSave.scripts.OnClick
local pickerCallback = recipient.scripts.OnTextChanged
local dragCallback = items.scripts.OnReceiveDrag
local savedRecipient, savedItems = recipient:GetText(), items:GetText()
local writesBeforeAttach, controlsBeforeAttach, rulesBeforeAttach = settingsWrites, frameCount, #settings.rules
local nativeCanvas = NewFrame("PostfixNativeSettingsCanvas", UIParent)
local nativeContent = NewFrame("PostfixNativeSettingsScrollContent", nativeCanvas)
nativeContent:SetFrameStrata("HIGH")
UISpecialFrames[#UISpecialFrames + 1] = "OtherAddonDialog"
UISpecialFrames[#UISpecialFrames + 1] = "PostfixAutomationPanel"
local attached = UI.Attach(nativeContent)
check(attached == panel and panel.parent == nativeContent and recipient.parent == panel
    and frames.PostfixAutomationPicker.parent == panel, "Attach reparents the single full editor and preserves its child hierarchy")
check(panel.width == 770 and panel.height == 656 and panel.scale == 1,
    "embedded form exposes the fixed unscaled base size for parent scrolling and scaling")
check(panel.point[1] == "TOPLEFT" and panel.point[2] == nativeContent and panel.point[3] == "TOPLEFT"
    and panel.point[4] == 0 and panel.point[5] == 0, "embedded form starts at the native scroll-content origin")
check(not frames.PostfixAutomationClose:IsShown() and panel.backdrop == nil,
    "embedded form hides its standalone close control and floating backdrop")
check(panel.movable == false and panel.clamped == false and #panel.dragButtons == 0
    and panel.scripts.OnDragStart == nil and panel.scripts.OnDragStop == nil,
    "embedded form disables movement and standalone drag handlers")
check(panel.strata == "HIGH" and panel.frameLevel == nativeContent:GetFrameLevel() + 1,
    "embedded form inherits native settings render hierarchy")
check(#UISpecialFrames == 1 and UISpecialFrames[1] == "OtherAddonDialog",
    "embedding removes all own Escape entries without disturbing other addon dialogs")
check(recipient:GetText() == savedRecipient and items:GetText() == savedItems
    and frames.PostfixAutomationGroup_cloth:GetChecked() and not frames.PostfixAutomationRuleEnabled:GetChecked(),
    "embedding preserves unfinished recipient, item, group, and rule-enabled draft values")
check(frames.PostfixAutomationSave.scripts.OnClick == savedCallback and recipient.scripts.OnTextChanged == pickerCallback
    and items.scripts.OnReceiveDrag == dragCallback, "embedded editor retains the original save, picker, and item-drop callbacks")
check(settingsWrites == writesBeforeAttach and #settings.rules == rulesBeforeAttach, "opening native settings never changes persisted settings or saves a draft")
local controlsAfterAttach = frameCount
panel:SetScale(0.7)
check(UI.Attach(nativeContent) == panel and frameCount == controlsAfterAttach and panel.scale == 1,
    "repeated Attach reuses controls and returns an unscaled form without duplicate creation")
check(controlsAfterAttach == controlsBeforeAttach + 2, "only the native canvas and content were added while attaching")

settings.enabled, settings.sellGrey, settings.sellWorseGear = true, true, false
panel:Hide(); panel:Show()
check(mailToggle:GetChecked() and saleToggle:GetChecked() and not gearToggle:GetChecked(),
    "embedded OnShow refreshes externally saved global toggles")
check(items:GetText() == savedItems and recipient:GetText() == savedRecipient
    and not frames.PostfixAutomationRuleEnabled:GetChecked() and frames.PostfixAutomationGroup_cloth:GetChecked(),
    "OnShow refresh preserves all unfinished rule controls")
check(settingsWrites == writesBeforeAttach, "showing and refreshing embedded settings never invokes persistence callbacks")

-- The existing editor remains fully usable after its hierarchy changes.
recipient:SetText("Silberschein"); recipient:Fire("OnTextChanged", true)
check(frames.PostfixAutomationPicker:IsShown() and frames.PostfixAutomationContact1.contact.key == alva.key,
    "embedded full-name recipient picker still filters and opens")
frames.PostfixAutomationContact1:Fire("OnClick")
cleared = false
items:Fire("OnReceiveDrag")
check(items:GetText() == "765, 2592, 2589" and cleared, "embedded item-drop control still accepts dragged item IDs")
frames.PostfixAutomationSave:Fire("OnClick")
local embeddedRule = settings.rules[#settings.rules]
check(#settings.rules == rulesBeforeAttach + 1 and embeddedRule.recipientKey == alva.key and embeddedRule.items[2589]
    and not embeddedRule.enabled, "embedded save persists the complete edited rule through the original callback")
items:SetText("9999")
local nativeOpens = 0
ns.SettingsUI = { Open = function() nativeOpens = nativeOpens + 1; return true end }
local shownBeforeNativeToggle = panel.shown
UI.Toggle(); UI.Toggle()
check(nativeOpens == 2 and panel.shown == shownBeforeNativeToggle and panel.parent == nativeContent,
    "existing toggle routes to native Options without toggling or detaching the inner form")
panel:Hide()
UI.Toggle()
check(nativeOpens == 3 and panel.shown == false and panel.parent == nativeContent,
    "native Open exclusively owns visibility even when the inner form starts hidden")

ns.SettingsUI.Open = function() return false end
local writesBeforeFallback = settingsWrites
UI.Toggle()
check(panel:IsShown() and panel.parent == UIParent and panel.point[1] == "CENTER" and panel.scale == 1,
    "unavailable native options restore and open the standalone fallback")
check(frames.PostfixAutomationClose:IsShown() and panel.backdrop and panel.movable and panel.clamped
    and panel.dragButtons[1] == "LeftButton" and type(panel.scripts.OnDragStart) == "function",
    "standalone fallback restores close button, decorations, and drag behavior")
check(items:GetText() == "9999" and frames.PostfixAutomationSave.scripts.OnClick == savedCallback
    and settingsWrites == writesBeforeFallback, "fallback preserves unfinished edits and callbacks without saving settings")
check(#UISpecialFrames == 2 and UISpecialFrames[1] == "OtherAddonDialog" and UISpecialFrames[2] == "PostfixAutomationPanel",
    "standalone fallback restores one own Escape entry alongside other dialogs")
UI.Toggle()
check(not panel:IsShown(), "standalone toggle still closes the restored window")
ns.SettingsUI = nil
local controlsBeforeReattach = frameCount
check(UI.Attach(nativeContent) == panel and #UISpecialFrames == 1 and frameCount == controlsBeforeReattach,
    "form can be embedded again without recreating controls or duplicating Escape registration")
local unloaded = {}
assert(loadfile("Postfix/AutomationUI.lua"))("Postfix", unloaded)
check(unloaded.AutomationUI.Attach(nativeContent) == nil and frameCount == controlsBeforeReattach,
    "Attach waits for character settings availability before creating any controls")
print("Automation UI: " .. checks .. " assertions passed")
