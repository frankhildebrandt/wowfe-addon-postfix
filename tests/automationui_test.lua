local checks = 0
local function check(condition, message)
    checks = checks + 1
    assert(condition, message)
end

local frames, Frame = {}, {}
Frame.__index = Frame
local function NewFrame(name, parent)
    local frame = setmetatable({ name = name, parent = parent, children = {}, scripts = {},
        shown = true, checked = false, enabled = true, text = "", height = 24, scroll = 0 }, Frame)
    if name then frames[name] = frame end
    if parent then parent.children[#parent.children + 1] = frame end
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
function Frame:GetFrameLevel() return 4 end
function Frame:CreateFontString() return NewFrame(nil, self) end
function Frame:SetScrollChild(child) self.scrollChild = child end
function Frame:SetVerticalScroll(value) self.scroll = value end
function Frame:GetVerticalScroll() return self.scroll end
function Frame:ClearFocus() self.focused = false end
function Frame:SetPoint(...) self.point = { ... } end
for _, method in ipairs({ "SetAutoFocus", "SetFontObject", "SetMultiLine", "SetMaxLetters", "SetJustifyH",
    "SetWordWrap", "EnableMouseWheel", "SetHighlightTexture", "SetFrameStrata", "EnableMouse", "SetMovable",
    "SetClampedToScreen", "RegisterForDrag", "StartMoving", "StopMovingOrSizing", "SetBackdrop", "SetFrameLevel" }) do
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
local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, child in pairs(value) do result[key] = Copy(child) end
    return result
end
ns.Automation = {
    GetSettings = function() return settings end,
    SetEnabled = function(value) settings.enabled = value end,
    SetSellGrey = function(value) settings.sellGrey = value end,
    SetSellWorseGear = function(value) settings.sellWorseGear = value end,
    GetStatus = function() return running and "Versand läuft" or "" end,
    IsRunning = function() return running end,
    Cancel = function() running = false; cancellations = cancellations + 1 end,
    SaveRule = function(rule)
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
print("Automation UI: " .. checks .. " assertions passed")
