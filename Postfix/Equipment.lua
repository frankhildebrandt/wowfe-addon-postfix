local _, ns = ...
local E = {}
ns.Equipment = E

local slots = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 },
    INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 },
    INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 },
    INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
}

local function itemLevel(link)
    if not C_Item or type(C_Item.GetDetailedItemLevelInfo) ~= "function" then return nil end
    local ok, level = pcall(C_Item.GetDetailedItemLevelInfo, link)
    if not ok or (type(issecretvalue) == "function" and issecretvalue(level)) then return nil end
    if type(level) == "number" and level > 0 then return level end
end

-- Paired slots must both be occupied and strictly better; unknown data keeps the item.
function E.IsWorse(link, equipLoc, classID)
    local locations = slots[equipLoc]
    if classID ~= 4 or not locations or type(GetInventoryItemLink) ~= "function"
        or not C_Item or type(C_Item.GetDetailedItemLevelInfo) ~= "function" then return false end
    local level = itemLevel(link)
    if not level then return false, true end
    for _, slot in ipairs(locations) do
        local ok, equipped = pcall(GetInventoryItemLink, "player", slot)
        if not ok or (type(issecretvalue) == "function" and issecretvalue(equipped))
            or type(equipped) ~= "string" or equipped == "" then return false end
        local equippedLevel = itemLevel(equipped)
        if not equippedLevel then return false, true end
        if level >= equippedLevel then return false end
    end
    return true, false
end
