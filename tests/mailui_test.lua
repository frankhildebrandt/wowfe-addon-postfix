-- Run from the repository root: lua tests/mailui_test.lua
local checks = 0
local function Check(condition, message)
    checks = checks + 1
    assert(condition, message)
end

local frames, allFrames = {}, {}
local Frame = {}
Frame.__index = Frame

local function NewFrame(name, parent)
    local frame = setmetatable({
        name = name, parent = parent, children = {}, scripts = {}, hooks = {},
        shown = true, width = 100, height = 24, text = "", scroll = 0,
    }, Frame)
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
function Frame:SetText(value)
    self.text = value
    self:RunScript("OnTextChanged", false)
end
function Frame:GetText() return self.text end
function Frame:UserText(value)
    self.text = value
    self:RunScript("OnTextChanged", true)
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
function Frame:IsShown() return self.shown end
function Frame:IsMouseOver() return self.mouseOver or false end
function Frame:SetFocus() self.focused = true end
function Frame:ClearFocus() self.focused = false end
function Frame:SetSize(width, height) self.width, self.height = width, height end
function Frame:SetWidth(width) self.width = width end
function Frame:SetHeight(height) self.height = height end
function Frame:GetWidth() return self.width end
function Frame:GetHeight() return self.height end
function Frame:SetVerticalScroll(value) self.scroll = value end
function Frame:GetVerticalScroll() return self.scroll end
function Frame:SetScrollChild(child) self.scrollChild = child end
function Frame:GetFrameLevel() return 5 end
function Frame:RegisterEvent(name) self.registeredEvent = name end
function Frame:CreateTexture() return NewFrame(nil, self) end
function Frame:CreateFontString() return NewFrame(nil, self) end
function Frame:SetPoint(...) self.point = { ... } end
function Frame:ClearAllPoints() self.point = nil end
function Frame:SetTextColor(...) self.color = { ... } end

for _, name in ipairs({
    "SetHighlightTexture", "SetAllPoints", "SetColorTexture", "SetJustifyH", "SetWordWrap",
    "EnableMouse", "SetFrameStrata", "SetFrameLevel", "SetBackdrop", "SetBackdropColor",
    "SetBackdropBorderColor", "SetAutoFocus", "SetMaxLetters", "SetAltArrowKeyMode",
    "RegisterForClicks", "EnableMouseWheel", "SetMaxLines", "HighlightText", "SetOwner", "AddLine",
}) do
    Frame[name] = function() end
end

function CreateFrame(_, name, parent) return NewFrame(name, parent) end
GameTooltip = NewFrame("GameTooltip")
AutoCompleteBox = NewFrame("AutoCompleteBox")
RAID_CLASS_COLORS = { MAGE = { r = 0.2, g = 0.7, b = 1 } }

local own = { name = "Alchimia", realm = "Everlook", mailName = "Alchimia", key = "own", class = "MAGE" }
local friend = { name = "Freund", realm = "Everlook", mailName = "Freund", key = "friend" }
local guildContacts = {}
for index = 1, 600 do
    guildContacts[index] = {
        name = string.format("Gilde%03d", index), realm = "Everlook",
        mailName = string.format("Gilde%03d", index), key = "guild" .. index,
    }
end
local groups = {
    { id = "own", label = "Eigene Charaktere", contacts = { own } },
    { id = "friends", label = "Freunde", contacts = { friend } },
    { id = "guild", label = "Gilde", contacts = guildContacts },
}
local lastQuery, editCalls, selectCalls, selectedContact = nil, {}, 0, nil
local bagRefreshes = 0
local ns = {
    db = {}, current = { name = "Sender", realm = "Everlook" },
    Bags = { Refresh = function() bagRefreshes = bagRefreshes + 1 end },
    Model = {
        DisplayText = function(text) return tostring(text):gsub("|", "||") end,
        DescribeProfessions = function(contact) return contact == own and "Alchemie 75/150" or "" end,
        HasRecipeData = function(contact) return contact == own end,
        BuildGroups = function(_, _, query) lastQuery = query; return groups end,
    },
    RecipientEdited = function(text) editCalls[#editCalls + 1] = text end,
    SelectRecipient = function(contact)
        selectCalls = selectCalls + 1
        selectedContact = contact
        SendMailNameEditBox:SetText(contact.mailName)
    end,
}

assert(loadfile("Postfix/MailUI.lua"))("Postfix", ns)
local UI = ns.MailUI
Check(UI.Initialize() == false, "initialization waits for Blizzard mail frames")

SendMailFrame = NewFrame("SendMailFrame")
SendMailNameEditBox = NewFrame("SendMailNameEditBox", SendMailFrame)
SendMailSubjectEditBox = NewFrame("SendMailSubjectEditBox", SendMailFrame)
local nativeEdits, nativeEscapes, nativeHides, nativeShows, nativeChars = 0, 0, 0, 0, 0
SendMailNameEditBox:SetScript("OnTextChanged", function() nativeEdits = nativeEdits + 1 end)
SendMailNameEditBox:SetScript("OnEscapePressed", function() nativeEscapes = nativeEscapes + 1 end)
SendMailNameEditBox:SetScript("OnChar", function()
    nativeChars = nativeChars + 1
    AutoCompleteBox.parent = SendMailNameEditBox
    AutoCompleteBox:Show()
end)
SendMailFrame:SetScript("OnHide", function() nativeHides = nativeHides + 1 end)
SendMailFrame:SetScript("OnShow", function() nativeShows = nativeShows + 1 end)
AutoCompleteBox.parent = SendMailNameEditBox
Check(UI.Initialize() == true, "initialization succeeds once mail UI exists")
local frameCount = #allFrames
UI.Initialize()
Check(#allFrames == frameCount, "initialization never duplicates UI frames")
Check(#SendMailNameEditBox.hooks.OnTextChanged == 1, "initialization installs one recipient hook")
Check(#AutoCompleteBox.hooks.OnShow == 1, "initialization installs one scoped autocomplete hook")

local popup = frames.PostfixRecipientDropdown
local arrow = frames.PostfixRecipientButton
local search = frames.PostfixRecipientSearch
local scroll = frames.PostfixRecipientScroll
Check(not popup:IsShown(), "dropdown starts closed")
Check(popup.registeredEvent == "GLOBAL_MOUSE_DOWN", "dropdown listens for outside clicks")

arrow:RunScript("OnClick")
Check(popup:IsShown() and search.focused, "arrow opens and focuses the custom typeahead")
Check(lastQuery == "", "explicit address-book open shows every group")
local contactRows, headerRows = 0, 0
for _, child in ipairs(scroll.scrollChild.children) do
    if child.contact then contactRows = contactRows + 1 else headerRows = headerRows + 1 end
end
Check(contactRows == 602 and headerRows == 3, "all grouped contacts remain accessible beyond visible rows")
Check(scroll.scrollChild:GetHeight() > scroll:GetHeight(), "large guild creates scrollable content")

local bookContact
ns.ChatRecipes = { Show = function(contact) bookContact = contact end }
for _, child in ipairs(scroll.scrollChild.children) do
    if child.contact == friend then child:RunScript("OnClick", "RightButton"); break end
end
Check(bookContact == friend and popup:IsShown() and selectCalls == 0, "right-click shows books without changing recipient")

search:UserText("Alchemie")
Check(lastQuery == "Alchemie", "custom search forwards name and profession query to model")
search:RunScript("OnArrowPressed", "DOWN")
search:RunScript("OnEnterPressed")
Check(selectedContact == friend and SendMailNameEditBox:GetText() == "Freund", "keyboard chooses the active contact")
Check(not popup:IsShown() and SendMailSubjectEditBox.focused, "selection closes popup and focuses subject")
Check(nativeEdits == 1 and editCalls[#editCalls] == "Freund", "selection preserves native edit handler and synchronizes recipient")

SendMailNameEditBox:UserText("Al")
Check(popup:IsShown() and lastQuery == "Al", "typing in the native recipient opens filtered results")
Check(not AutoCompleteBox:IsShown(), "custom results hide the overlapping Blizzard autocomplete")
Check(nativeEdits == 2 and editCalls[#editCalls] == "Al", "native user typing keeps original scripts")
SendMailNameEditBox:RunScript("OnChar", "l")
Check(nativeChars == 1 and not AutoCompleteBox:IsShown(), "native OnChar cannot reopen overlapping results after text change")
AutoCompleteBox.parent = NewFrame("OtherRecipientEditBox")
AutoCompleteBox:Show()
Check(AutoCompleteBox:IsShown(), "autocomplete for other editboxes stays available while Postfix is open")
UI.Refresh()
Check(AutoCompleteBox:IsShown(), "refreshing Postfix never hides another editbox's autocomplete")
AutoCompleteBox:Hide()
UI.Close()
AutoCompleteBox.parent = SendMailNameEditBox
AutoCompleteBox:Show()
Check(AutoCompleteBox:IsShown(), "native recipient autocomplete remains available when Postfix is closed")
SendMailNameEditBox:SetText("Unbekannt")
Check(not popup:IsShown(), "programmatic recipient edits do not unexpectedly open the popup")
Check(editCalls[#editCalls] == "Unbekannt", "programmatic recipient edits invalidate stale highlights through callback")

arrow:RunScript("OnClick")
popup.mouseOver = true
popup:RunScript("OnEvent", "GLOBAL_MOUSE_DOWN")
Check(popup:IsShown(), "clicking inside leaves the address book open")
popup.mouseOver = false
popup:RunScript("OnEvent", "GLOBAL_MOUSE_DOWN")
Check(not popup:IsShown(), "outside click dismisses address book")

arrow:RunScript("OnClick")
scroll:RunScript("OnMouseWheel", -1)
Check(scroll:GetVerticalScroll() == 108, "mousewheel scrolls several rows")
scroll:RunScript("OnMouseWheel", -10000)
Check(scroll:GetVerticalScroll() == scroll.scrollChild:GetHeight() - scroll:GetHeight(), "mousewheel clamps to final row")
scroll:SetVerticalScroll(0)
for _ = 1, 601 do search:RunScript("OnArrowPressed", "DOWN") end
Check(scroll:GetVerticalScroll() > 0, "keyboard selection scrolls into view")
search:RunScript("OnEnterPressed")
Check(selectedContact == guildContacts[600], "last contact of a large guild is keyboard reachable")

groups = {}
arrow:RunScript("OnClick")
local beforeSelect = selectCalls
search:RunScript("OnEnterPressed")
Check(selectCalls == beforeSelect and popup:IsShown(), "Enter on an empty result never selects or sends mail")
search:RunScript("OnEscapePressed")
Check(not popup:IsShown() and SendMailNameEditBox.focused, "custom search Escape returns focus to recipient")

arrow:RunScript("OnClick")
SendMailNameEditBox:RunScript("OnEscapePressed")
Check(nativeEscapes == 1 and not popup:IsShown(), "native recipient Escape remains installed")
arrow:RunScript("OnClick")
SendMailFrame:Hide()
Check(nativeHides == 1 and not popup:IsShown(), "closing mail hides results and preserves native handler")
Check(bagRefreshes == 1, "leaving send tab immediately clears recipient highlights through bag refresh")
SendMailFrame:Show()
Check(nativeShows == 1 and bagRefreshes == 2, "returning to send tab refreshes highlights and preserves native handler")

UI.SetStatus("2 passende Stapel für Alchemie")
arrow:RunScript("OnEnter")
Check(GameTooltip:GetText() == "Postfix · Empfänger", "recipient tooltip remains available after status updates")
print("Mail UI: " .. checks .. " checks passed")
