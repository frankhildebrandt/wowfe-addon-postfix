local _, ns = ...
local UI = {}
ns.SettingsUI = UI

local canvas, category, scroll, content, editor
local EDITOR_WIDTH, EDITOR_HEIGHT = 770, 656 -- Initial size until the editor is attached.

-- Scales the editor's own unscaled base size to the available native width.
local function resize()
    if not editor then return end
    local baseWidth, baseHeight = editor:GetWidth(), editor:GetHeight()
    local width = scroll:GetWidth()
    if width <= 0 then width = canvas:GetWidth() - 28 end
    if width <= 0 then width = baseWidth end
    local scale = math.min(1, width / baseWidth)
    editor:SetScale(scale)
    content:SetWidth(width)
    content:SetHeight(baseHeight * scale)
    local range = math.max(0, content:GetHeight() - scroll:GetHeight())
    scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScroll(), range)))
end

local function showEditor()
    if not ns.AutomationUI or not ns.AutomationUI.Attach or not ns.db or not ns.current then return end
    if not scroll then
        scroll = CreateFrame("ScrollFrame", "PostfixSettingsScroll", canvas, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 0, 0)
        scroll:SetPoint("BOTTOMRIGHT", -28, 0)
        content = CreateFrame("Frame", "PostfixSettingsContent", scroll)
        content:SetSize(EDITOR_WIDTH, EDITOR_HEIGHT)
        scroll:SetScrollChild(content)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(self, delta)
            local range = math.max(0, content:GetHeight() - self:GetHeight())
            self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * 54)))
        end)
        scroll:HookScript("OnSizeChanged", resize)
    end
    editor = ns.AutomationUI.Attach(content)
    resize()
end

-- Register a real canvas page in Blizzard's Options > Add-ons category tree.
-- The rules and toggles are the same editor and saved settings as the mail UI.
function UI.Initialize()
    if category then return true end
    if not ns.db or not ns.current or not Settings
        or type(Settings.RegisterCanvasLayoutCategory) ~= "function"
        or type(Settings.RegisterAddOnCategory) ~= "function" then return false end
    if not canvas then
        canvas = CreateFrame("Frame", "PostfixSettingsCanvas", UIParent)
        canvas:Hide()
        canvas:SetScript("OnShow", showEditor)
        canvas.OnRefresh = function(self)
            -- Blizzard refreshes hidden categories too; never open an editor here.
            if self:IsShown() and editor and ns.AutomationUI then ns.AutomationUI.Refresh() end
        end
    end
    category = Settings.RegisterCanvasLayoutCategory(canvas, "Postfix")
    Settings.RegisterAddOnCategory(category)
    return true
end

function UI.Open()
    if not UI.Initialize() or type(Settings.OpenToCategory) ~= "function" then return false end
    Settings.OpenToCategory(category:GetID())
    return true
end
