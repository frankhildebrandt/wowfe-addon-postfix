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
function Frame:SetText(value) self.text = value; self:RunScript("OnTextChanged") end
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
for _, method in ipairs({ "SetAllPoints", "SetColorTexture", "SetTexCoord", "SetHighlightTexture",
    "RegisterForClicks", "ClearAllPoints", "SetJustifyH", "SetJustifyV", "SetWordWrap", "SetMaxLines",
    "SetFrameStrata", "SetFrameLevel", "EnableMouse", "SetBackdropColor", "EnableMouseWheel", "SetOwner" }) do
    Frame[method] = function() end
end
function Frame:RegisterForClicks(...) self.clicks = { ... } end
function Frame:SetAutoFocus() end
function Frame:SetMaxLetters() end
function Frame:ClearFocus() end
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

local cloth = { key = "0:1", bagID = 0, slot = 1, itemID = 2589, link = "item:2589", name = "Leinenstoff",
    icon = 1, count = 20, quality = 1, groupID = "cloth", groupLabel = "Stoffe", reason = "Für Schneiderei",
    defaultSelected = true, guid = "cloth-guid" }
local wool = { key = "0:2", bagID = 0, slot = 2, itemID = 2592, link = "item:2592", name = "Wollstoff",
    icon = 2, count = 8, quality = 1, groupID = "cloth", groupLabel = "Stoffe", reason = "Für Schneiderei",
    defaultSelected = true, guid = "wool-guid" }
local gear = { key = "1:1", bagID = 1, slot = 1, itemID = 10000, link = "item:10000:enchant0", name = "Grüner Stab",
    icon = 3, count = 1, quality = 2, groupID = "disenchant", groupLabel = "Entzaubern", reason = "Entzauberbar",
    defaultSelected = false, guid = "gear-guid" }
local scanResult = { groups = {
    { id = "cloth", label = "Stoffe", items = { cloth, wool } },
    { id = "disenchant", label = "Entzaubern", items = { gear } },
}, totalStacks = 3, totalItems = 29, pending = false }
local scanCalls, starts, cancellations = 0, {}, {}
local running, queueStatus, startAllowed = false, nil, true
local contact = { key = "93:borin sturmfall", name = "Borin Sturmfall", class = "MAGE",
    professions = { { name = "Schneiderei" }, { name = "Verzauberkunst" } } }
local ns = {
    db = {},
    current = { key = "93:sender" },
    mailOpen = false,
    Model = {
        DisplayText = function(value) return tostring(value):gsub("|", "||") end,
        DescribeProfessions = function(value) return value == contact and "Schneiderei · Verzauberkunst" or "" end,
    },
    Inventory = {},
    AutoSend = {
        IsRunning = function() return running end,
        GetStatus = function() return queueStatus end,
        Start = function(value, items)
            starts[#starts + 1] = { contact = value, items = items }
            if not startAllowed then return false, "Bitte zuerst den bestehenden Entwurf leeren." end
            running, queueStatus = true, "Brief 1 von 2 wird versendet …"
            return true, "Versand gestartet"
        end,
        Cancel = function(reason)
            cancellations[#cancellations + 1] = reason
            running, queueStatus = false, reason
        end,
    },
}
local modelNS = {}
assert(loadfile("Postfix/Model.lua"))("Postfix", modelNS)
ns.Model.GetMailSettings = modelNS.Model.GetMailSettings
ns.Inventory.Scan = function(value) assert(value == ns.selected); scanCalls = scanCalls + 1; return scanResult end
assert(loadfile("Postfix/Delivery.lua"))("Postfix", ns)
assert(loadfile("Postfix/MailPanel.lua"))("Postfix", ns)
assert(loadfile("Postfix/RecipientUI.lua"))("Postfix", ns)
assert(loadfile("Postfix/SuggestionsUI.lua"))("Postfix", ns)
local UI = ns.SuggestionsUI
check(UI.Initialize() == false, "wait for the native send-mail frame")
MailFrame = NewFrame("MailFrame")
MailFrame:SetSize(384, 512)
SendMailFrame = NewFrame("SendMailFrame", MailFrame)
local nativeShows, nativeHides = 0, 0
SendMailFrame:SetScript("OnShow", function() nativeShows = nativeShows + 1 end)
SendMailFrame:SetScript("OnHide", function() nativeHides = nativeHides + 1 end)
check(UI.Initialize() == true, "attach the suggestions panel lazily")
local panel = frames.PostfixSuggestionsPanel
local scroll = frames.PostfixSuggestionsScroll
local send = frames.PostfixAutoSendButton
local cancel = frames.PostfixAutoSendCancel
local preselect = frames.PostfixPreselectMaterials
local countBefore = #allFrames
UI.Initialize()
check(#allFrames == countBefore and #SendMailFrame.hooks.OnShow == 1 and #SendMailFrame.hooks.OnHide == 2,
    "initialization creates no duplicate frames or native hooks")
local shell = frames.PostfixMailPanel
check(panel.parent == shell and shell.parent == SendMailFrame and shell.point[2] == MailFrame and shell.point[3] == "TOPRIGHT",
    "panel is anchored outside the complete mail frame rather than over mail controls")
check(shell.template == "ButtonFrameTemplate" and shell.portrait == "Interface\\MailFrame\\Mail-Icon",
    "Shared panel uses the mail window's original frame and portrait")
check(not panel:IsShown() and scanCalls == 0, "closed mailbox never scans inventory or shows panel")

ns.mailOpen = true
UI.Refresh()
local recipientPanel = frames.PostfixRecipientPanel
check(recipientPanel:IsShown() and not panel:IsShown() and scanCalls == 0
    and shell.selectedTab == 1 and shell.Tabs[2].isDisabled and shell.Tabs[3].isDisabled,
    "Without a recipient the recipient page is active and both shipping tabs are disabled")
ns.MailPanel.SelectTab(2); ns.MailPanel.SelectTab(3)
check(shell.selectedTab == 1 and recipientPanel:IsShown(), "Disabled shipping tabs cannot be selected even programmatically")
ns.selected = contact
UI.Refresh()
check(shell.selectedTab == 2 and shell.Tabs[1].isDisabled and not shell.Tabs[1]:IsEnabled()
    and not shell.Tabs[3].isDisabled and not recipientPanel:IsShown(),
    "Selecting a recipient automatically opens Autoversand and disables the recipient tab")
ns.MailPanel.SelectTab(1)
check(shell.selectedTab == 2 and panel:IsShown(), "The recipient tab stays inactive while a recipient is selected")
local item1, item2, item3 = frames.PostfixSuggestionItem1, frames.PostfixSuggestionItem2, frames.PostfixSuggestionItem3
local group1, group2 = frames.PostfixSuggestionGroup1, frames.PostfixSuggestionGroup2
check(scanCalls == 1 and item1:IsShown() and item2:IsShown() and item3:IsShown(), "selected target shows every useful physical stack")
check(not item1.check:IsShown() and not item2.check:IsShown() and not item3.check:IsShown()
    and not send:IsEnabled() and not preselect:GetChecked(), "new senders start with an empty selection")
group1:RunScript("OnClick")
check(item1.check:IsShown() and item2.check:IsShown() and not item3.check:IsShown(),
    "manual material group selection remains available without preselection")
preselect:SetChecked(true)
preselect:RunScript("OnClick")
check(ns.db.mailSettings[ns.current.key].preselectMaterials == true, "preselection preference is saved for the sender")
check(item1.check:IsShown() and item2.check:IsShown() and not item3.check:IsShown(), "materials start selected and disenchant gear starts unchecked")
check(send:GetText() == "Auto senden (2)" and send:IsEnabled() and not cancel:IsShown(), "send button displays selected stack count")
local deliveryLine
for _, frame in ipairs(allFrames) do
    if type(frame.text) == "string" and frame.text:find("Zustellung", 1, true) then deliveryLine = frame end
end
check(deliveryLine and deliveryLine.text:find("^1 Brief · Versand ca%. %d+ Sek%. · Zustellung ") ~= nil,
    "Shipment bag shows letters, send duration and expected delivery for the selection")
check(item1.count:GetText() == "20" and item3.count:GetText() == "", "grid displays stack counts without redundant single-item labels")
check(group1:IsEnabled() and not group2:IsEnabled() and group2.action:GetText() == "Einzeln",
    "material categories support bulk selection while gear requires individual choice")
check(#starts == 0, "refreshing suggestions never initiates mail")

item1:RunScript("OnClick")
check(not item1.check:IsShown() and send:GetText() == "Auto senden (1)", "clicking an icon only toggles its checkbox")
UI.Refresh()
check(not item1.check:IsShown() and send:GetText() == "Auto senden (1)", "same recipient and same physical stack preserve deselection")
group1:RunScript("OnClick")
check(item1.check:IsShown() and item2.check:IsShown(), "category heading selects all material stacks")
group1:RunScript("OnClick")
check(not item1.check:IsShown() and not item2.check:IsShown() and not send:IsEnabled(), "category heading clears all material stacks")
group2:RunScript("OnClick")
check(not item3.check:IsShown(), "bulk action can never opt gear into automatic sending")
item3:RunScript("OnClick")
check(item3.check:IsShown() and send:GetText() == "Auto senden (1)" and #starts == 0, "gear requires a deliberate individual click and still does not send")
UI.Refresh()
check(item3.check:IsShown(), "same full physical gear fingerprint preserves explicit opt-in")
gear.guid = "replacement-gear-guid"
UI.Refresh()
check(not item3.check:IsShown(), "replacing an item in the same bag slot clears old explicit gear opt-in")
item3:RunScript("OnClick")
gear.link = "item:10000:enchant1"
UI.Refresh()
check(not item3.check:IsShown(), "changing gear identity or modifications does not inherit old selection")

ns.selected = { key = contact.key, name = contact.name, class = contact.class, professions = contact.professions }
UI.Refresh()
check(not item1.check:IsShown() and not item2.check:IsShown(), "equivalent refreshed contact objects retain the same recipient choices")
ns.selected = { key = "93:alva silberschein", name = "Alva Silberschein", professions = contact.professions }
UI.Refresh()
check(item1.check:IsShown() and item2.check:IsShown() and not item3.check:IsShown(), "changing recipient resets material defaults and gear opt-ins")
item1:RunScript("OnEnter")
check(GameTooltip.bagID == 0 and GameTooltip.slot == 1 and GameTooltip.lines[1] == "Postfix: Alva Silberschein",
    "tooltip uses the live bag slot and full target identity")
check(GameTooltip.lines[2] == "Für Schneiderei", "tooltip explains why the target can use an item")
item1:RunScript("OnLeave")
check(not GameTooltip:IsShown(), "leaving an item closes its tooltip")

item2:RunScript("OnClick")
item3:RunScript("OnClick")
send:RunScript("OnClick")
check(#starts == 1 and starts[1].contact == ns.selected and #starts[1].items == 2,
    "only the explicit send button hands the selected target and checked stacks to AutoSend")
check(starts[1].items[1] == cloth and starts[1].items[2] == gear, "unchecked material never enters the send queue")
check(running and cancel:IsShown() and not send:IsEnabled(), "running queue replaces send availability with abort")
check(not item1:IsEnabled() and not item3:IsEnabled() and not group1:IsEnabled(), "queue locks item and category choices")
check(not preselect:IsEnabled(), "running queue locks the preselection setting")
preselect:SetChecked(false)
preselect:RunScript("OnClick")
check(ns.db.mailSettings[ns.current.key].preselectMaterials == true and item3.check:IsShown(),
    "programmatic setting clicks cannot change a running queue")
item2:RunScript("OnClick")
group1:RunScript("OnClick")
send:RunScript("OnClick")
check(not item2.check:IsShown() and #starts == 1, "programmatic repeated clicks cannot mutate or restart a running queue")
cancel:RunScript("OnClick")
check(not running and #cancellations == 1 and send:IsEnabled() and not cancel:IsShown(), "abort cancels the queue and restores choices")

startAllowed = false
send:RunScript("OnClick")
check(#starts == 2 and not running and item3.check:IsShown(), "refused send preserves deliberate selection without starting work")
local function ContainsText(frame, text)
    if type(frame.text) == "string" and frame.text:find(text, 1, true) then return true end
    for _, child in ipairs(frame.children) do if ContainsText(child, text) then return true end end
    return false
end
check(ContainsText(panel, "Bitte zuerst den bestehenden Entwurf leeren."), "start refusal reason is visible beside the send controls")
startAllowed = true
local startsBeforeChangedTarget = #starts
ns.selected = contact
send:RunScript("OnClick")
check(#starts == startsBeforeChangedTarget and not item3.check:IsShown(),
    "recipient changed before refresh must rebuild choices instead of sending old target selection")

local many = {}
for index = 1, 50 do
    many[index] = { key = "2:" .. index, bagID = 2, slot = index, itemID = 2589, link = "item:2589",
        name = "Leinenstoff", count = 20, groupID = "cloth", defaultSelected = true }
end
scanResult = { groups = { { id = "cloth", label = "Stoffe", items = many } }, totalStacks = 50, totalItems = 1000 }
UI.Refresh()
check(frames.PostfixSuggestionItem50:IsShown() and scroll.scrollChild:GetHeight() > scroll:GetHeight(),
    "large inventories remain available in the scrollable icon grid")
check(frames.PostfixSuggestionItem7.point[5] < frames.PostfixSuggestionItem1.point[5], "six-column grid wraps icons to subsequent rows")
scroll:RunScript("OnMouseWheel", -10000)
check(scroll:GetVerticalScroll() == scroll.scrollChild:GetHeight() - scroll:GetHeight(), "scroll clamps to the final inventory row")
scroll:RunScript("OnMouseWheel", 10000)
check(scroll:GetVerticalScroll() == 0, "scroll clamps to the first inventory row")
scanResult = { groups = {}, totalStacks = 0, totalItems = 0, pending = true }
UI.Refresh()
check(not frames.PostfixSuggestionItem1:IsShown() and not frames.PostfixSuggestionItem50:IsShown() and not group1:IsShown(),
    "shrinking scans hide pooled stale item and category frames")
check(not send:IsEnabled() and ContainsText(panel, "Gegenstandsdaten werden geladen"), "pending item data has an explicit empty state and no send action")
scanResult.pending = false
ns.selected = { key = "93:unknown", name = "Unbekannt Vollname" }
UI.Refresh()
check(ContainsText(panel, "noch keine Berufe bekannt"), "unscanned targets explain their missing profession data")
ns.selected = nil
UI.Refresh()
check(ContainsText(recipientPanel, "Wähle zuerst einen vollständigen Empfänger")
    and recipientPanel:IsShown() and shell.selectedTab == 1 and not shell.Tabs[1].isDisabled
    and shell.Tabs[2].isDisabled and shell.Tabs[3].isDisabled,
    "Clearing the recipient returns to recipient selection and disables shipping tabs")

ns.selected = contact
scanResult = { groups = { { id = "cloth", label = "Stoffe", items = { cloth } } }, totalStacks = 1, totalItems = 20 }
UI.Refresh()
send:RunScript("OnClick")
check(running, "queue can be started again after new inventory selection")
SendMailFrame:Hide()
check(nativeHides == 1 and not panel:IsShown() and not running and #cancellations == 2,
    "switching to inbox closes the suggestions panel and cancels active sending while preserving native hooks")
SendMailFrame:Show()
check(nativeShows == 1 and panel:IsShown(), "returning to send tab automatically shows fresh suggestions")
check(preselect:GetChecked(), "preselection preference survives reopening the mail dialog")
preselect:SetChecked(false)
preselect:RunScript("OnClick")
check(not item1.check:IsShown() and not send:IsEnabled()
    and ns.db.mailSettings[ns.current.key].preselectMaterials == false,
    "disabling preselection immediately clears the current selection and saves false")
ns.selected = { key = "93:other", name = "Other" }
UI.Refresh()
check(not item1.check:IsShown(), "recipient changes respect disabled preselection")
cloth.count = 19
UI.Refresh()
check(not item1.check:IsShown(), "changed stacks remain unchecked with preselection disabled")
local cancelledBefore = #cancellations
UI.Hide()
check(not panel:IsShown() and #cancellations == cancelledBefore, "public Hide leaves queue cancellation to the parent lifecycle")
ns.mailOpen = false
UI.Refresh()
check(not panel:IsShown(), "closed mailbox never reopens the suggestions panel")

local recent = {}
for index = 1, 5 do recent[index] = { key = "recent" .. index, name = "Recent Fullname " .. index } end
ns.Model.GetRecentRecipients = function() return recent end
local selectedRecent
ns.SelectRecipient = function(value) selectedRecent = value; ns.selected = value; UI.Refresh() end
ns.mailOpen, ns.selected = true, nil
UI.Refresh()
check(frames.PostfixRecentRecipient1:IsShown() and frames.PostfixRecentRecipient5:IsShown()
    and frames.PostfixRecentRecipient1.label:GetText() == "Recent Fullname 1", "Recipient tab displays the five newest manual recipients in order")
local startsBeforeRecent = #starts
frames.PostfixRecentRecipient3:RunScript("OnClick")
check(selectedRecent == recent[3] and #starts == startsBeforeRecent
    and shell.selectedTab == 2 and shell.Tabs[1].isDisabled,
    "Recent recipient click selects the full contact and advances to Autoversand without sending mail")
check(not frames.PostfixRecentRecipient1:IsShown(), "Selecting a recipient removes history rows from the item view")
ns.selected = nil
recent = { recent[1] }
UI.Refresh()
check(frames.PostfixRecentRecipient1:IsShown() and not frames.PostfixRecentRecipient2:IsShown(), "Shrinking history hides old pooled rows")
recent = {}
UI.Refresh()
check(not frames.PostfixRecentRecipient1:IsShown() and ContainsText(recipientPanel, "Wähle zuerst"), "No recorded mail keeps the original empty-state hint")
local friend = { key = "friend", name = "Freund Silberwind", professions = {} }
ns.Model.BuildGroups = function(_, _, query)
    if query == "silber" then return { { id = "friends", label = "Freunde", contacts = { friend } } } end
    return {
        { id = "own", label = "Eigene Charaktere", contacts = { contact } },
        { id = "friends", label = "Freunde", contacts = { friend } },
    }
end
UI.Refresh()
check(ContainsText(recipientPanel, "Eigene Charaktere") and ContainsText(recipientPanel, "Freunde")
    and frames.PostfixRecipientChoice1.contact == contact and frames.PostfixRecipientChoice2.contact == friend,
    "Recipient page renders the same grouped address book as the native An dropdown")
local recipientSearch = frames.PostfixRecipientTabSearch
recipientSearch:SetText("silber")
check(frames.PostfixRecipientChoice1.contact == friend and not frames.PostfixRecipientChoice2:IsShown(),
    "Recipient search filters grouped contacts and hides old pooled rows")
recipientSearch:RunScript("OnEnterPressed")
check(ns.selected == friend and shell.selectedTab == 2 and #starts == startsBeforeRecent,
    "Keyboard selection advances to Autoversand without sending mail")

local shownBooks = {}
ns.ChatRecipes = { Show = function(value) shownBooks[#shownBooks + 1] = value; return 1 end }
ns.selected = nil
recipientSearch:SetText("")
local bookRow = frames.PostfixRecipientChoice2
local registered = {}
for _, button in ipairs(bookRow.clicks or {}) do registered[button] = true end
check(registered.LeftButtonUp and registered.RightButtonUp, "Recipient rows accept right clicks")
bookRow:RunScript("OnClick", "RightButton")
check(#shownBooks == 1 and shownBooks[1] == friend and ns.selected == nil,
    "Right click prints the stored recipe books without selecting the recipient")
bookRow:RunScript("OnClick", "LeftButton")
check(ns.selected == friend and #shownBooks == 1, "Left click still selects the recipient")
ns.ChatRecipes = nil
print("Suggestions UI: " .. checks .. " checks passed")
