local _, ns = ...
local I = {}
ns.Inventory = I

local function readable(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return false end
    return type(value) ~= "table" or type(issecrettable) ~= "function" or not issecrettable(value)
end

local function call(api, ...)
    if type(api) ~= "function" then return nil end
    local success, value = pcall(api, ...)
    if success and readable(value) then return value end
end

local function lastBag()
    if type(NUM_TOTAL_EQUIPPED_BAG_SLOTS) == "number" then return NUM_TOTAL_EQUIPPED_BAG_SLOTS end
    local last = type(NUM_BAG_SLOTS) == "number" and NUM_BAG_SLOTS or 4
    local reagent = Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag
    if type(reagent) == "number" then last = math.max(last, reagent) end
    return last
end

local function plain(value)
    if not readable(value) or type(value) ~= "string" then return nil end
    return (value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*(.-)%s*$"))
end

-- Build a pattern from the client's localized printf format, including %2$d / %1$s.
local function formatPattern(format)
    format = plain(format)
    if not format or format == "" then return nil end
    local pattern, captures, position, implicit = "^", {}, 1, 0
    while position <= #format do
        local rest = format:sub(position)
        local token, index, kind = rest:match("^(%%(%d+)%$([sd]))")
        if not token then
            token, kind = rest:match("^(%%([sd]))")
            if token then implicit = implicit + 1; index = implicit end
        end
        if token then
            captures[#captures + 1] = { index = tonumber(index), kind = kind }
            pattern = pattern .. (kind == "d" and "(%d+)" or "(.-)")
            position = position + #token
        elseif rest:sub(1, 2) == "%%" then
            pattern, position = pattern .. "%%", position + 2
        else
            local character = format:sub(position, position)
            pattern = pattern .. (character:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1"))
            position = position + 1
        end
    end
    return pattern .. "$", captures
end

-- Read native tooltip evidence shared by mailing and equipment sales.
function I.ReadTooltip(bagID, slot)
    if not C_TooltipInfo or type(C_TooltipInfo.GetBagItem) ~= "function" then return {}, false end
    local data = call(C_TooltipInfo.GetBagItem, bagID, slot)
    if type(data) ~= "table" then return nil, true end
    if not readable(data.lines) or type(data.lines) ~= "table" then return nil, true end
    local result, pattern, captures = {}, formatPattern(ITEM_DISENCHANT_MIN_SKILL)
    for _, line in ipairs(data.lines) do
        if not readable(line) or type(line) ~= "table" then return nil, false end
        for _, field in ipairs({ "leftText", "rightText" }) do
            if not readable(line[field]) then return nil, false end
            local value = plain(line[field])
            if value and value ~= "" then
                for _, global in ipairs({ "ITEM_CONJURED", "ITEM_SOULBOUND", "ITEM_BIND_QUEST",
                    "ITEM_ACCOUNTBOUND", "ITEM_BNETACCOUNTBOUND", "ITEM_BIND_TO_ACCOUNT" }) do
                    if plain(_G[global]) == value then result.cannotMail = true end
                end
                if plain(ITEM_DISENCHANT_NOT_DISENCHANTABLE) == value then result.cannotDisenchant = true end
                if plain(ITEM_DISENCHANT_ANY_SKILL) == value then result.disenchantSkill = 1 end
                if pattern then
                    local values = { value:match(pattern) }
                    for index, capture in ipairs(captures) do
                        if capture.kind == "d" and values[index] then result.disenchantSkill = tonumber(values[index]) end
                    end
                end
            end
        end
    end
    if result.cannotDisenchant then result.disenchantSkill = nil end
    return result, false
end

local function senderEnchants()
    for _, profession in ipairs(ns.current and ns.current.professions or {}) do
        if tonumber(profession.skillLineID) == 333 and (tonumber(profession.rank) or 0) > 0 then return true end
    end
    return false
end

-- The client shows disenchant lines only to characters with Enchanting. Without
-- it, a missing line is unknown (nil); with it, a missing line means "no".
local function disenchantEvidence(tooltip)
    if tooltip.disenchantSkill then return true end
    if tooltip.cannotDisenchant or senderEnchants() then return false end
    return nil
end

local function request(itemID, requested)
    if not requested[itemID] and C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
        requested[itemID] = true
        pcall(C_Item.RequestLoadItemDataByID, itemID)
    end
end

local function readSlot(contact, bagID, slot, requested, rule)
    if not contact or not C_Container or not C_Item or not ns.Rules
        or type(C_Container.GetContainerItemInfo) ~= "function" or type(C_Item.GetItemInfo) ~= "function" then return nil, false end
    if type(InCombatLockdown) == "function" and InCombatLockdown() then return nil, false end
    if type(bagID) ~= "number" or bagID < 0 or bagID > lastBag() or bagID % 1 ~= 0
        or type(slot) ~= "number" or slot < 1 or slot % 1 ~= 0 then return nil, false end
    local slots = call(C_Container.GetContainerNumSlots, bagID)
    if type(slots) ~= "number" or slot > slots then return nil, false end
    local info = call(C_Container.GetContainerItemInfo, bagID, slot)
    if type(info) ~= "table" then return nil, false end
    for _, field in ipairs({ "itemID", "hyperlink", "isBound", "isLocked", "stackCount", "iconFileID" }) do
        if not readable(info[field]) then return nil, false end
    end
    if type(info.itemID) ~= "number" or info.itemID <= 0 or info.isBound ~= false or info.isLocked ~= false
        or type(info.stackCount) ~= "number" or info.stackCount < 1 then return nil, false end
    local quest = call(C_Container.GetContainerItemQuestInfo, bagID, slot)
    if quest and (type(quest) ~= "table" or not readable(quest.isQuestItem) or quest.isQuestItem) then return nil, false end
    if type(info.hyperlink) ~= "string" or info.hyperlink == "" then
        request(info.itemID, requested)
        return nil, true
    end
    local success, name, _, quality, itemLevel, requiredLevel, _, _, _, equipLoc, icon,
        _, classID, subClassID, bindType, expacID = pcall(C_Item.GetItemInfo, info.hyperlink)
    for _, value in pairs({ name, quality, itemLevel, requiredLevel, equipLoc, icon, classID, subClassID, bindType, expacID }) do
        if not readable(value) then return nil, false end
    end
    if not success or type(name) ~= "string" or name == "" or type(classID) ~= "number"
        or type(subClassID) ~= "number" or type(bindType) ~= "number" then
        request(info.itemID, requested)
        return nil, true
    end
    -- Bind-on-pickup, quest, account-bound and unknown binding modes are excluded.
    if bindType ~= 0 and bindType ~= 2 and bindType ~= 3 then return nil, false end
    if classID == 12 or classID == 13 or classID == 18 then return nil, false end
    for _, api in ipairs({ "IsItemBindToAccount", "IsItemBindToAccountUntilEquip" }) do
        if type(C_Item[api]) == "function" and call(C_Item[api], info.hyperlink) ~= false then return nil, false end
    end
    local gear = classID == 2 or classID == 4
    if type(C_Container.GetContainerItemEquipmentSetInfo) == "function" then
        if call(C_Container.GetContainerItemEquipmentSetInfo, bagID, slot) ~= false then return nil, false end
    elseif gear then
        return nil, false -- Cannot establish that this equipment is outside all saved sets.
    end
    local tooltip, pending = I.ReadTooltip(bagID, slot)
    if not tooltip or tooltip.cannotMail then return nil, pending end
    -- Native tooltip evidence supplies both eligibility and the required skill.
    -- A salvage ID list alone cannot establish an offline recipient's required skill.
    local item = {
        itemID = info.itemID, name = name, link = info.hyperlink, quality = quality,
        itemLevel = itemLevel, requiredLevel = requiredLevel, classID = classID,
        subClassID = subClassID, equipLoc = equipLoc, bindType = bindType, expacID = expacID,
        canDisenchant = disenchantEvidence(tooltip), disenchantSkill = tooltip.disenchantSkill,
    }
    local classification = ns.Rules.Classify(contact, item, rule)
    if not classification then return nil, false end
    local guid
    if ItemLocation and type(ItemLocation.CreateFromBagAndSlot) == "function" and type(C_Item.GetItemGUID) == "function" then
        local location = call(ItemLocation.CreateFromBagAndSlot, ItemLocation, bagID, slot)
        if location then guid = call(C_Item.GetItemGUID, location) end
    end
    return {
        key = bagID .. ":" .. slot, bagID = bagID, slot = slot, itemID = info.itemID,
        link = info.hyperlink, name = name, icon = info.iconFileID or icon, count = info.stackCount,
        quality = quality, groupID = classification.id, groupLabel = classification.label,
        reason = classification.reason, defaultSelected = classification.defaultSelected, guid = guid,
        target = classification.target,
    }, false
end

function I.ReadSlot(contact, bagID, slot, rule)
    return readSlot(contact, bagID, slot, {}, rule)
end

function I.Scan(contact, rule)
    local snapshot = { groups = {}, totalStacks = 0, totalItems = 0, pending = false }
    if not contact or not C_Container or not ns.Rules then return snapshot end
    local grouped, requested = {}, {}
    for bagID = 0, lastBag() do
        local slots = call(C_Container.GetContainerNumSlots, bagID)
        if type(slots) == "number" then
            for slot = 1, slots do
                local item, pending = readSlot(contact, bagID, slot, requested, rule)
                snapshot.pending = snapshot.pending or pending
                if item then
                    local group = grouped[item.groupID]
                    if not group then
                        group = { id = item.groupID, label = item.groupLabel, items = {} }
                        grouped[item.groupID] = group
                    end
                    group.items[#group.items + 1] = item
                    snapshot.totalStacks = snapshot.totalStacks + 1
                    snapshot.totalItems = snapshot.totalItems + item.count
                end
            end
        end
    end
    for _, id in ipairs(ns.Rules.GroupOrder) do
        if grouped[id] then snapshot.groups[#snapshot.groups + 1] = grouped[id] end
    end
    if grouped.explicit then snapshot.groups[#snapshot.groups + 1] = grouped.explicit end
    return snapshot
end
