local checks = 0
local function check(condition, message) checks = checks + 1; assert(condition, message) end
local function near(actual, expected) return math.abs(actual - expected) < 0.000001 end

local function fixture()
    local ns, h = {}, { frames = {}, categories = 0, addons = 0, opens = {}, attachments = 0, refreshes = 0 }
    local function frame(kind, name, parent)
        local self = { kind = kind, name = name, parent = parent, scripts = {}, hooks = {}, shown = true, points = {}, vertical = 0 }
        function self:SetScript(event, callback) self.scripts[event] = callback end
        function self:HookScript(event, callback)
            self.hooks[event] = self.hooks[event] or {}; self.hooks[event][#self.hooks[event] + 1] = callback
        end
        function self:Fire(event, ...)
            if self.scripts[event] then self.scripts[event](self, ...) end
            for _, callback in ipairs(self.hooks[event] or {}) do callback(self, ...) end
        end
        function self:Show() local changed = not self.shown; self.shown = true; if changed then self:Fire("OnShow") end end
        function self:Hide() local changed = self.shown; self.shown = false; if changed then self:Fire("OnHide") end end
        function self:IsShown() return self.shown end
        function self:SetPoint(...) self.points[#self.points + 1] = { ... } end
        function self:SetSize(width, height) self.width, self.height = width, height end
        function self:SetWidth(width) self.width = width end
        function self:SetHeight(height) self.height = height end
        function self:GetWidth() return self.width or (self.parent and self.parent:GetWidth() - 28) or 600 end
        function self:GetHeight() return self.height or (self.parent and self.parent:GetHeight()) or 400 end
        function self:SetScale(scale) self.scale = scale end
        function self:SetScrollChild(child) self.child = child end
        function self:EnableMouseWheel(enabled) self.mouseWheel = enabled end
        function self:SetVerticalScroll(value) self.vertical = value end
        function self:GetVerticalScroll() return self.vertical end
        return self
    end
    UIParent = frame("Frame", "UIParent"); UIParent:SetSize(1280, 800)
    CreateFrame = function(kind, name, parent)
        assert(not h.frames[name], "Each native settings frame must be created only once")
        local object = frame(kind, name, parent); h.frames[name] = object; h.frameCount = (h.frameCount or 0) + 1
        if name == "PostfixSettingsCanvas" then object:SetSize(600, 400) end
        return object
    end
    C_AddOns = { LoadAddOn = function() error("Settings integration must not load another addon") end }
    h.api = {
        RegisterCanvasLayoutCategory = function(canvas, label)
            h.categories = h.categories + 1; h.canvas, h.label = canvas, label
            h.category = { GetID = function() return 28731 end }
            return h.category
        end,
        RegisterAddOnCategory = function(category) h.addons = h.addons + 1; h.addonCategory = category end,
        OpenToCategory = function(id) h.opens[#h.opens + 1] = id end,
    }
    Settings = nil
    ns.AutomationUI = {
        Attach = function(parent)
            h.attachments = h.attachments + 1
            if not h.editor then h.editor = frame("Frame", "FakeAutomationEditor", parent); h.editor:SetSize(770, 632) end
            h.editor.parent = parent; h.editor:Show()
            return h.editor
        end,
        Refresh = function() h.refreshes = h.refreshes + 1 end,
    }
    assert(loadfile("Postfix/SettingsUI.lua"))("Postfix", ns)
    h.ns, h.UI = ns, ns.SettingsUI
    return h
end

local h = fixture()
check(not h.UI.Initialize() and not h.UI.Open(), "Missing settings and character data defer registration and opening")
check((h.frameCount or 0) == 0, "Deferred registration creates no frames")
h.ns.db, h.ns.current = {}, { name = "Sender Prime" }
check(not h.UI.Initialize() and not h.UI.Open(), "Ready character data still defers safely when the native Settings API is unavailable")
h.ns.db, h.ns.current = nil, nil
Settings = h.api
check(not h.UI.Initialize(), "Settings API alone cannot register before saved data exists")
h.ns.db = {}
check(not h.UI.Initialize(), "Registration waits for current character")
h.ns.current = { name = "Sender Prime" }
Settings.RegisterAddOnCategory = nil
check(not h.UI.Initialize(), "Missing native addon-category API defers registration")
Settings.RegisterAddOnCategory = function(category) h.addons = h.addons + 1; h.addonCategory = category end
local registerCanvas = Settings.RegisterCanvasLayoutCategory
Settings.RegisterCanvasLayoutCategory = nil
check(not h.UI.Open(), "Missing native canvas-category API makes Open fail gracefully")
Settings.RegisterCanvasLayoutCategory = registerCanvas
check(h.UI.Initialize(), "Ready native settings APIs register the addon page")
check(h.categories == 1 and h.addons == 1 and h.addonCategory == h.category, "Canvas category registers once as an addon category")
check(h.label == "Postfix", "Native Add-ons tree uses the Postfix label")
check(h.canvas.parent == UIParent and not h.canvas:IsShown(), "Native canvas is registered independently and starts hidden")
check(h.attachments == 0 and h.frames.PostfixSettingsScroll == nil, "Category registration does not construct or attach the rule editor")
check(h.UI.Initialize() and h.categories == 1 and h.addons == 1, "Repeated initialization never duplicates native categories")
check(h.UI.Open() and h.opens[1] == 28731, "Open passes category GetID to native OpenToCategory")
check(h.attachments == 0, "Opening delegates visibility to the native settings page")
Settings.OpenToCategory = nil
check(not h.UI.Open(), "Missing native open API returns false after registration")
Settings.OpenToCategory = function(id) h.opens[#h.opens + 1] = id end
h.canvas.OnRefresh(h.canvas)
check(h.attachments == 0 and h.refreshes == 0 and h.frameCount == 1, "Refreshing a hidden native category never opens or changes its editor")

local automation = h.ns.AutomationUI
h.ns.AutomationUI = nil
h.canvas:Show()
check(h.attachments == 0 and h.frameCount == 1, "Native page can appear before the editor module is available")
h.canvas:Hide(); h.ns.AutomationUI = automation; h.canvas:Show()
local scroll, content = h.frames.PostfixSettingsScroll, h.frames.PostfixSettingsContent
check(scroll and content and h.attachments == 1 and h.editor.parent == content, "Native OnShow lazily creates a scroll canvas and embeds the full editor")
check(h.frameCount == 3 and scroll.child == content and scroll.mouseWheel, "One scroll frame owns one mouse-wheel-enabled content frame")
check(h.canvas:IsShown(), "Embedding the editor keeps the native category page visible")
check(near(h.editor.scale, 572 / 770) and near(content:GetHeight(), 632 * 572 / 770), "Editor scales its entire 770 by 632 form to the available native width")
h.editor.unsavedDraft = "keep this unfinished rule"
h.canvas.OnRefresh(h.canvas)
check(h.refreshes == 1 and h.attachments == 1 and h.editor.unsavedDraft == "keep this unfinished rule", "Visible native refresh updates status without reattaching or replacing a draft")
h.canvas:Hide(); h.canvas.OnRefresh(h.canvas)
check(h.refreshes == 1 and h.attachments == 1 and h.editor.unsavedDraft == "keep this unfinished rule", "Hidden native refresh leaves existing editor controls untouched")
h.canvas:Show()
check(h.frameCount == 3 and h.attachments == 2 and h.categories == 1, "Repeated native openings reuse frames, editor and category")

scroll.width, scroll.height, scroll.vertical = 770, 300, 1000
scroll:Fire("OnSizeChanged", 770, 300)
check(h.editor.scale == 1 and content:GetWidth() == 770 and content:GetHeight() == 632, "Roomy native layout keeps the complete editor at its base size")
check(scroll:GetVerticalScroll() == 332, "Resize clamps an oversized scroll position to the content range")
scroll:SetVerticalScroll(-10); scroll:Fire("OnSizeChanged", 770, 300)
check(scroll:GetVerticalScroll() == 0, "Resize clamps negative scroll positions")
scroll:Fire("OnMouseWheel", -100)
check(scroll:GetVerticalScroll() == 332, "Mouse wheel cannot scroll below the editor")
scroll:Fire("OnMouseWheel", 100)
check(scroll:GetVerticalScroll() == 0, "Mouse wheel cannot scroll above the editor")
scroll.width, scroll.height, scroll.vertical = 385, 200, 300
scroll:Fire("OnSizeChanged", 385, 200)
check(h.editor.scale == 0.5 and content:GetHeight() == 316 and scroll:GetVerticalScroll() == 116, "Narrow resizing scales the full form and adjusts the remaining scroll range")
scroll.width, scroll.height = 1000, 800; scroll:Fire("OnSizeChanged", 1000, 800)
check(h.editor.scale == 1 and scroll:GetVerticalScroll() == 0, "Wide tall settings pages do not magnify the editor or retain stale scrolling")
scroll.width, h.canvas.width = 0, 500; scroll:Fire("OnSizeChanged", 0, 800)
check(near(h.editor.scale, 472 / 770), "Unmeasured scroll width falls back to native canvas width minus scrollbar space")
h.canvas.width = 0; scroll:Fire("OnSizeChanged", 0, 800)
check(h.editor.scale == 1 and content:GetWidth() == 770, "Unmeasured native layout uses a safe full-width base form")
check(h.UI.Open() and #h.opens == 2 and h.opens[2] == 28731 and h.categories == 1, "Later native navigation reuses the registered category ID")

print("Settings: " .. checks .. " assertions passed")
