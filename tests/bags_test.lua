local ns = {}
assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
local tests = 0
local function check(condition, message)
    tests = tests + 1
    assert(condition, message)
end
local function texture()
    return {
        SetColorTexture = function() end,
        SetPoint = function() end,
        SetWidth = function() end,
        SetHeight = function() end,
        SetSize = function() end,
        Show = function(self) self.shown = true end,
        Hide = function(self) self.shown = false end,
    }
end
local function button(bag, slot)
    local result = { bag = bag, slot = slot, textures = {}, scripts = {}, shown = true }
    function result:CreateTexture()
        local created = texture()
        self.textures[#self.textures + 1] = created
        return created
    end
    function result:HookScript(event, callback)
        if not self.scripts[event] then self.scripts[event] = {} end
        table.insert(self.scripts[event], callback)
    end
    function result:Run(event)
        for _, callback in ipairs(self.scripts[event] or {}) do callback(self) end
    end
    function result:IsShown() return self.shown end
    function result:GetBagID() return self.bag end
    function result:GetID() return self.slot end
    function result:Initialize(bagID, slotID) self.bag, self.slot = bagID, slotID end
    return result
end
local function highlighted(target)
    return target.textures[1] and target.textures[1].shown or false
end
local combat = false
InCombatLockdown = function() return combat end
local queued = {}
C_Timer = { After = function(_, callback) queued[#queued + 1] = callback end }
local function flush()
    local callbacks = queued
    queued = {}
    for _, callback in ipairs(callbacks) do callback() end
end
hooksecurefunc = function(object, method, callback)
    if type(object) == "string" then callback, method, object = method, object, _G end
    local original = object[method]
    object[method] = function(...)
        original(...)
        callback(...)
    end
end
local frame = { scripts = {} }
function frame:UpdateItems() end
function frame:HookScript(event, callback) self.scripts[event] = callback end
ContainerFrameMixin = { UpdateItems = function() end }
ContainerFrameItemButtonMixin = { Initialize = function() end }
ContainerFrameUtil_EnumerateBagFrames = function() return ipairs({ frame }) end
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
Enum = { BagIndex = { ReagentBag = 5 } }
local contents = {
    [0] = {
        { itemID = 2447 }, { itemID = 2447, isBound = true }, { itemID = 2592 },
        { itemID = 999 }, { itemID = 2447, quest = true }, { itemID = 1200 },
    },
    [5] = { { itemID = 2447 } },
}
local buttons = { [0] = {}, [5] = {} }
for bagID, items in pairs(contents) do
    for slot = 1, #items do buttons[bagID][slot] = button(bagID, slot) end
end
local visitedBags = {}
C_Container = {
    GetContainerNumSlots = function(bagID)
        visitedBags[bagID] = true
        return #(contents[bagID] or {})
    end,
    GetContainerItemInfo = function(bagID, slot) return contents[bagID] and contents[bagID][slot] end,
    GetContainerItemQuestInfo = function(bagID, slot)
        local info = contents[bagID] and contents[bagID][slot]
        return { isQuestItem = info and info.quest or false }
    end,
}
C_Item = { GetItemInfo = function(itemID)
    return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, itemID == 1200 and 4 or 0
end }
ContainerFrameUtil_GetItemButtonAndContainer = function(bagID, slot)
    return buttons[bagID] and buttons[bagID][slot], frame
end
local sendVisible = true
SendMailFrame = { IsShown = function() return sendVisible end }
GameTooltip = {
    shown = true, lines = {},
    IsShown = function(self) return self.shown end,
    GetOwner = function(self) return self.owner end,
    AddLine = function(self, line) self.lines[#self.lines + 1] = line end,
    Show = function(self) self.shown = true end,
}
local alchemist = {
    name = "Kräuterfee", professions = { { skillLineID = 171, name = "Alchemie" } },
    recipes = { [171] = { reagents = { [2447] = true, [1200] = true } } },
}
local tailor = {
    name = "Schneider", professions = { { skillLineID = 197, name = "Schneiderei" } },
    recipes = { [197] = { reagents = { [2592] = true } } },
}
ns.selected, ns.mailOpen = alchemist, true
assert(loadfile("Postfix/Bags.lua"))("Postfix", ns)
local B = ns.Bags
check(B.Refresh() == 2, "Highlight matching backpack and reagent-bag items")
check(visitedBags[0] and visitedBags[4] and visitedBags[5], "Scan every carried bag including reagent bag")
check(highlighted(buttons[0][1]) and highlighted(buttons[5][1]), "Correct combined-bag slot buttons")
check(not highlighted(buttons[0][2]), "Bound items excluded")
check(not highlighted(buttons[0][3]) and not highlighted(buttons[0][4]), "Other profession and unrelated items excluded")
check(not highlighted(buttons[0][5]) and not highlighted(buttons[0][6]), "Quest flag and quest bind type excluded")
check(#buttons[0][1].textures == 5, "Own border and marker leave native item visuals unchanged")
GameTooltip.owner = buttons[0][1]
buttons[0][1]:Run("OnEnter")
check(#GameTooltip.lines == 2 and GameTooltip.lines[2]:find("Alchemie", 1, true), "Tooltip explains matching profession")
GameTooltip.owner = buttons[0][4]
buttons[0][1]:Run("OnEnter")
check(#GameTooltip.lines == 2, "No addition to another item's tooltip")
ns.selected = tailor
check(B.Refresh() == 1 and highlighted(buttons[0][3]), "Changing recipient recalculates matches")
check(not highlighted(buttons[0][1]) and not highlighted(buttons[5][1]), "Previous recipient's materials are cleared")
ns.mailOpen = false
check(B.Refresh() == 0 and not highlighted(buttons[0][3]), "Mailbox close removes every overlay")
ns.mailOpen, sendVisible = true, false
check(B.Refresh() == 0, "Inbox tab does not highlight")
sendVisible, ns.selected = true, alchemist
B.Refresh()
local reused = buttons[0][1]
contents[0][1] = { itemID = 999 }
frame:UpdateItems()
frame:UpdateItems()
check(#queued == 1, "Bag redraws coalesce to one deferred refresh")
flush()
check(not highlighted(reused), "Recycled or sorted button loses stale highlight")
buttons[0][4] = reused
reused:Initialize(0, 4)
contents[0][4] = { itemID = 2447 }
flush()
check(highlighted(reused), "Reused button highlights new matching slot")
GameTooltip.owner = reused
GameTooltip.lines = {}
reused:Run("OnEnter")
check(#GameTooltip.lines == 2, "Tooltip uses the recycled button's current slot")
reused:Run("OnHide")
check(not highlighted(reused), "Hiding a button immediately removes its overlay")
combat = true
check(B.Refresh() == 0 and not highlighted(buttons[5][1]), "Combat clears overlays without creating UI")
combat = false
NUM_TOTAL_EQUIPPED_BAG_SLOTS = nil
ns.selected = alchemist
visitedBags = {}
B.Refresh()
check(visitedBags[5], "Enum reagent-bag fallback works without total bag constant")
B.Clear()
check(not highlighted(reused) and not highlighted(buttons[5][1]), "Explicit clear hides all pooled overlays")
ns.selected = nil
check(B.Refresh() == 0, "No recipient means no highlights")
ns.selected = alchemist
C_Container.GetContainerItemQuestInfo = nil
C_Item = nil
check(B.Refresh() > 0, "Optional item APIs are feature-guarded")
ContainerFrameUtil_GetItemButtonAndContainer = nil
check(B.Refresh() == 0 and not highlighted(reused), "Unavailable bag-frame API fails closed")
print("Bags: " .. tests .. " assertions passed")
