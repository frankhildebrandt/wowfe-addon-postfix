local _, ns = ...
local B = {}
ns.Bags = B

local highlights = {}
local hooked = {}
local pending = false

local function inCombat()
    return type(InCombatLockdown) == "function" and InCombatLockdown()
end

local function active()
    return ns.mailOpen and ns.selected and SendMailFrame and SendMailFrame:IsShown()
end

local function safe(value)
    return type(issecretvalue) ~= "function" or not issecretvalue(value)
end

local function hide(record)
    for _, texture in ipairs(record.textures) do texture:Hide() end
    record.itemID, record.bagID, record.slot, record.recipient = nil, nil, nil, nil
end

function B.Clear()
    for _, record in pairs(highlights) do hide(record) end
end

local function matchesAt(bagID, slot)
    if ns.Inventory then
        local record = ns.Inventory.ReadSlot(ns.selected, bagID, slot)
        if record then return record.itemID, { record.reason or record.groupLabel } end
        return nil
    end
    local info = C_Container.GetContainerItemInfo(bagID, slot)
    if not info or not safe(info.itemID) or not safe(info.isBound) or not info.itemID or info.isBound then
        return nil
    end
    if type(C_Container.GetContainerItemQuestInfo) == "function" then
        local quest = C_Container.GetContainerItemQuestInfo(bagID, slot)
        if quest and (not safe(quest.isQuestItem) or quest.isQuestItem) then return nil end
    end
    if C_Item and type(C_Item.GetItemInfo) == "function" then
        local bindType = select(14, C_Item.GetItemInfo(info.itemID))
        if not safe(bindType) or bindType == 4 then return nil end
    end
    local matches = ns.Model.MatchItem(ns.selected, info.itemID)
    if #matches > 0 then return info.itemID, matches end
end

local function deferRefresh()
    if pending then return end
    if C_Timer and type(C_Timer.After) == "function" then
        pending = true
        C_Timer.After(0, function()
            pending = false
            B.Refresh()
        end)
    else
        B.Refresh()
    end
end

local function hookMethod(object, method)
    if not object or type(object[method]) ~= "function" or type(hooksecurefunc) ~= "function" then return end
    if not hooked[object] then hooked[object] = {} end
    if hooked[object][method] then return end
    hooked[object][method] = true
    hooksecurefunc(object, method, deferRefresh)
end

local function hookGlobal(name)
    if type(_G[name]) ~= "function" or hooked[name] or type(hooksecurefunc) ~= "function" then return end
    hooked[name] = true
    hooksecurefunc(name, deferRefresh)
end

function B.Initialize()
    if inCombat() then return end
    hookMethod(ContainerFrameMixin, "UpdateItems")
    hookMethod(ContainerFrameItemButtonMixin, "Initialize")
    hookGlobal("ContainerFrame_GenerateFrame")
    hookGlobal("ContainerFrame_UpdateAll")
    if type(ContainerFrameUtil_EnumerateBagFrames) == "function" then
        for _, frame in ContainerFrameUtil_EnumerateBagFrames() do
            -- Existing frames already have their own copies of mixin methods.
            hookMethod(frame, "UpdateItems")
            if not hooked[frame] then hooked[frame] = {} end
            if type(frame.HookScript) == "function" and not hooked[frame].show then
                hooked[frame].show = true
                frame:HookScript("OnShow", deferRefresh)
            end
        end
    end
end

local function tooltip(button)
    local record = highlights[button]
    if not record or not record.itemID or not active() or inCombat() then return end
    if record.recipient ~= ns.selected then return end
    if not GameTooltip or not GameTooltip:IsShown() or GameTooltip:GetOwner() ~= button then return end
    if type(button.GetBagID) == "function" and button:GetBagID() ~= record.bagID then return end
    if type(button.GetID) == "function" and button:GetID() ~= record.slot then return end
    local itemID, matches = matchesAt(record.bagID, record.slot)
    if itemID ~= record.itemID then return end
    local display = ns.Model.DisplayText
    GameTooltip:AddLine("Postfix: " .. display(ns.selected.name), 0.18, 0.92, 0.8)
    GameTooltip:AddLine("Passend: " .. display(table.concat(matches, ", ")), 1, 0.82, 0.2, true)
    GameTooltip:Show()
end

local function createHighlight(button)
    local record = highlights[button]
    if record then return record end
    record = { textures = {} }
    highlights[button] = record
    local function edge(first, second, vertical)
        local texture = button:CreateTexture(nil, "OVERLAY", nil, 7)
        texture:SetColorTexture(1, 0.82, 0.2, 1)
        texture:SetPoint(first, button, first, 0, 0)
        texture:SetPoint(second, button, second, 0, 0)
        if vertical then texture:SetWidth(2) else texture:SetHeight(2) end
        record.textures[#record.textures + 1] = texture
    end
    edge("TOPLEFT", "TOPRIGHT", false)
    edge("BOTTOMLEFT", "BOTTOMRIGHT", false)
    edge("TOPLEFT", "BOTTOMLEFT", true)
    edge("TOPRIGHT", "BOTTOMRIGHT", true)
    local marker = button:CreateTexture(nil, "OVERLAY", nil, 7)
    marker:SetColorTexture(0.18, 0.92, 0.8, 1)
    marker:SetPoint("TOPRIGHT", button, "TOPRIGHT", -3, -3)
    marker:SetSize(5, 5)
    record.textures[#record.textures + 1] = marker
    button:HookScript("OnEnter", tooltip)
    button:HookScript("OnHide", function() hide(record) end)
    hookMethod(button, "Initialize")
    hide(record)
    return record
end

local function lastBag()
    if type(NUM_TOTAL_EQUIPPED_BAG_SLOTS) == "number" then return NUM_TOTAL_EQUIPPED_BAG_SLOTS end
    local last = type(NUM_BAG_SLOTS) == "number" and NUM_BAG_SLOTS or 4
    local reagent = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
    if type(reagent) == "number" then last = math.max(last, reagent) end
    return last
end

function B.Refresh()
    B.Clear()
    if not active() or inCombat() then return 0 end
    if not C_Container or type(C_Container.GetContainerItemInfo) ~= "function"
        or type(C_Container.GetContainerNumSlots) ~= "function"
        or type(ContainerFrameUtil_GetItemButtonAndContainer) ~= "function" then return 0 end
    B.Initialize()
    local count = 0
    for bagID = 0, lastBag() do
        for slot = 1, C_Container.GetContainerNumSlots(bagID) do
            local itemID = matchesAt(bagID, slot)
            if itemID then
                local button = ContainerFrameUtil_GetItemButtonAndContainer(bagID, slot)
                if button and button:IsShown() then
                    local record = createHighlight(button)
                    record.itemID, record.bagID, record.slot = itemID, bagID, slot
                    record.recipient = ns.selected
                    for _, texture in ipairs(record.textures) do texture:Show() end
                    count = count + 1
                end
            end
        end
    end
    return count
end
