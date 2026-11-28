local ns = {}
assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
assert(loadfile("Postfix/Leveling.lua"))("Postfix", ns)
assert(loadfile("Postfix/Rules.lua"))("Postfix", ns)
assert(loadfile("Postfix/Inventory.lua"))("Postfix", ns)
local I, tests = ns.Inventory, 0
local function check(condition, message) tests = tests + 1; assert(condition, message) end
local target = {
    professions = { { skillLineID = 197, name = "Schneiderei", rank = 75 },
        { skillLineID = 333, name = "Verzauberungskunst", rank = 50 } }, recipes = {},
}
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
local combat = false
InCombatLockdown = function() return combat end
ITEM_CONJURED = "Herbeigezauberter Gegenstand"
ITEM_SOULBOUND, ITEM_BIND_QUEST = "Seelengebunden", "Questgegenstand"
ITEM_ACCOUNTBOUND = "Accountgebunden"
ITEM_DISENCHANT_MIN_SKILL = "Entzaubern erfordert %s (%d)"
ITEM_DISENCHANT_ANY_SKILL = "Entzauberbar"
ITEM_DISENCHANT_NOT_DISENCHANTABLE = "Kann nicht entzaubert werden"
local slots, items, tooltips, requested, sets = {}, {}, {}, {}, {}
local function put(bag, slot, id, subclass, changes)
    slots[bag] = slots[bag] or {}
    local info = { itemID = id, hyperlink = "item:" .. id .. ":123", isBound = false,
        isLocked = false, stackCount = 20, iconFileID = id }
    for key, value in pairs(changes or {}) do info[key] = value end
    slots[bag][slot] = info
    items[id] = { name = "Gegenstand " .. id, quality = 1, itemLevel = 10, requiredLevel = 0,
        equipLoc = "", classID = 7, subClassID = subclass, bindType = 0, expacID = 0 }
    tooltips[id] = { lines = { { leftText = items[id].name } } }
    return info, items[id]
end
C_Container = {
    GetContainerNumSlots = function(bag) return #(slots[bag] or {}) end,
    GetContainerItemInfo = function(bag, slot) return slots[bag] and slots[bag][slot] end,
    GetContainerItemQuestInfo = function(bag, slot)
        local info = slots[bag][slot]
        return { isQuestItem = info.quest or false }
    end,
    GetContainerItemEquipmentSetInfo = function(bag, slot) return sets[bag .. ":" .. slot] or false, "Set" end,
}
local queriedLinks = {}
C_Item = {
    GetItemInfo = function(link)
        queriedLinks[link] = true
        local id = tonumber(link:match("item:(%d+)"))
        local item = items[id]
        if not item then return nil end
        return item.name, link, item.quality, item.itemLevel, item.requiredLevel,
            "Localized class", "Localized subclass", 20, item.equipLoc, id, 0,
            item.classID, item.subClassID, item.bindType, item.expacID
    end,
    RequestLoadItemDataByID = function(id) requested[id] = (requested[id] or 0) + 1 end,
    IsItemBindToAccount = function() return false end,
    IsItemBindToAccountUntilEquip = function() return false end,
    GetItemGUID = function(location) return "Item-GUID-" .. location.bag .. "-" .. location.slot end,
}
ItemLocation = { CreateFromBagAndSlot = function(_, bag, slot) return { bag = bag, slot = slot } end }
C_TooltipInfo = { GetBagItem = function(bag, slot) return tooltips[slots[bag][slot].itemID] end }
local original1 = put(0, 1, 2589, 5)
put(0, 2, 2592, 5, { isBound = true })
put(0, 3, 4306, 5, { isLocked = true })
put(0, 4, 4338, 5, { quest = true })
put(0, 5, 14047, 5)
sets["0:5"] = true
put(5, 1, 2996, 5, { stackCount = 4 })
local snapshot = I.Scan(target)
check(snapshot.totalStacks == 2 and snapshot.totalItems == 24, "Scan counts only sendable relevant physical stacks and quantities")
check(#snapshot.groups == 1 and snapshot.groups[1].id == "cloth", "Relevant material family is grouped")
check(snapshot.groups[1].items[2].bagID == 5, "Reagent bag is included")
local record = snapshot.groups[1].items[1]
check(record.key == "0:1" and record.itemID == 2589 and record.count == 20 and record.defaultSelected,
    "Record exposes stable physical slot identity and default selection")
check(record.guid == "Item-GUID-0-1" and record.link == original1.hyperlink, "Preserve exact instance link and GUID")
check(queriedLinks[original1.hyperlink], "GetItemInfo receives instance hyperlink")
check(slots[0][1] == original1 and original1.stackCount == 20, "Scanning never mutates source slot data")
local gearInfo, gear = put(0, 6, 1001, 1, { stackCount = 1 })
gear.classID, gear.quality, gear.itemLevel, gear.equipLoc = 4, 2, 30, "INVTYPE_CHEST"
tooltips[1001].lines[2] = { leftText = "|cffff0000Entzaubern erfordert Verzauberungskunst (50)|r" }
record = I.ReadSlot(target, 0, 6)
check(record and record.groupID == "disenchant" and record.defaultSelected == false,
    "Native localized disenchant requirement permits capable recipient but never preselects gear")
target.professions[2].rank = 49
check(I.ReadSlot(target, 0, 6) == nil, "Disenchant skill requirement is checked against recipient")
target.professions[2].rank = 50
tooltips[1001].lines[2].leftText = ITEM_DISENCHANT_ANY_SKILL
check(I.ReadSlot(target, 0, 6) ~= nil, "Native any-skill disenchant line is authoritative")
tooltips[1001].lines[3] = { leftText = ITEM_DISENCHANT_NOT_DISENCHANTABLE }
check(I.ReadSlot(target, 0, 6) == nil, "Native cannot-disenchant line overrides positive evidence")
tooltips[1001].lines[3] = nil
tooltips[1001].lines[2] = nil
local unverified = I.ReadSlot(target, 0, 6)
check(unverified and unverified.groupID == "disenchant" and unverified.reason:find("ungeprüft", 1, true),
    "Sender without Enchanting cannot see disenchant lines, so green gear is offered unverified")
ns.current = { professions = { { skillLineID = 333, rank = 1 } } }
check(I.ReadSlot(target, 0, 6) == nil, "A sender with Enchanting sees no line: the item is not disenchantable")
ns.current = nil
ITEM_DISENCHANT_MIN_SKILL = "Benötigt %2$d %1$s zum Entzaubern"
tooltips[1001].lines[2] = { leftText = "Benötigt 50 Verzauberungskunst zum Entzaubern" }
check(I.ReadSlot(target, 0, 6) ~= nil, "Localized positional printf placeholders are parsed correctly")
tooltips[2589].lines[2] = { leftText = ITEM_CONJURED }
check(I.ReadSlot(target, 0, 1) == nil, "Native conjured marker blocks mail")
tooltips[2589].lines[2] = { leftText = ITEM_ACCOUNTBOUND }
check(I.ReadSlot(target, 0, 1) == nil, "Native account-bound marker blocks mail")
tooltips[2589].lines[2] = nil
items[2589].bindType = 7
check(I.ReadSlot(target, 0, 1) == nil, "Account binding mode is excluded")
items[2589].bindType = 1
check(I.ReadSlot(target, 0, 1) == nil, "Bind-on-pickup excluded even before bound flag updates")
items[2589].bindType = 0
C_Item.IsItemBindToAccountUntilEquip = function() return true end
check(I.ReadSlot(target, 0, 1) == nil, "Account-bound-until-equip API is checked")
C_Item.IsItemBindToAccountUntilEquip = function() return false end
local oldItem = items[2589]
items[2589] = nil
local missing, pending = I.ReadSlot(target, 0, 1)
check(missing == nil and pending and requested[2589] == 1, "Uncached metadata requests asynchronous load and remains unavailable")
snapshot = I.Scan(target)
check(snapshot.pending and snapshot.totalStacks == 2, "Scan reports pending metadata while showing other ready slots")
items[2589] = oldItem
check(I.ReadSlot(target, 0, 1) ~= nil, "Loaded item becomes eligible on revalidation")
local oldTooltip = tooltips[2589]
tooltips[2589] = nil
missing, pending = I.ReadSlot(target, 0, 1)
check(missing == nil and pending, "Unready native tooltip is not silently treated as unrestricted")
tooltips[2589] = oldTooltip
target.recipes[197] = { reagents = { [2589] = true } }
snapshot = I.Scan(target)
check(#snapshot.groups == 2 and snapshot.groups[1].id == "cloth" and snapshot.groups[2].id == "disenchant",
    "Known and unknown recipe cloth stay together in theme group; disenchant group remains last")
check(snapshot.groups[1].items[1].reason:find("gelernt", 1, true), "Known recipe evidence remains visible inside material theme")
check(snapshot.totalStacks == 3, "Each physical slot appears once across categories")
sets["0:6"] = true
check(I.ReadSlot(target, 0, 6) == nil, "Equipment-set piece is excluded")
sets["0:6"] = nil
local equipmentInfo = C_Container.GetContainerItemEquipmentSetInfo
C_Container.GetContainerItemEquipmentSetInfo = nil
check(I.ReadSlot(target, 0, 6) == nil and I.ReadSlot(target, 0, 1) ~= nil,
    "Missing equipment-set API conservatively excludes gear but still allows raw materials")
C_Container.GetContainerItemEquipmentSetInfo = equipmentInfo
gearInfo.isLocked = true
check(I.ReadSlot(target, 0, 6) == nil, "Revalidation catches item locked after initial scan")
gearInfo.isLocked = false
combat = true
check(I.Scan(target).totalStacks == 0, "No inventory processing during combat")
combat = false
check(I.ReadSlot(target, -1, 1) == nil and I.ReadSlot(target, 6, 1) == nil and I.ReadSlot(target, 0, 99) == nil,
    "Bank bags, noncarried bags and invalid slots cannot be queued")
local secret = {}
issecretvalue = function(value) return value == secret end
original1.hyperlink = secret
check(I.ReadSlot(target, 0, 1) == nil, "Secret item instance link is never inspected or stored")
original1.hyperlink = "item:2589:123"
tooltips[2589].lines[1].leftText = secret
check(I.ReadSlot(target, 0, 1) == nil, "Secret tooltip content is not parsed")
tooltips[2589].lines[1].leftText = "Linen"
issecretvalue = nil
NUM_TOTAL_EQUIPPED_BAG_SLOTS = nil
Enum = { BagIndex = { ReagentBag = 5 } }
check(I.Scan(target).totalStacks == 3, "Reagent bag fallback constant works")
check(I.Scan(nil).totalStacks == 0, "No recipient produces empty snapshot")
local manualTarget = { professions = {}, recipes = {} }
local rule = { groups = {}, items = { [2589] = true } }
record = I.ReadSlot(manualTarget, 0, 1, rule)
check(record and record.groupID == "explicit", "Explicit item rules find items without recipient profession data")
check(I.ReadSlot(manualTarget, 0, 1) == nil, "Rule-specific eligibility does not leak into normal suggestions")
check(I.Scan(manualTarget, rule).totalStacks == 1, "Rule scan includes explicit items outside the normal group order")
original1.isBound = true
check(I.ReadSlot(manualTarget, 0, 1, rule) == nil, "Explicit automation rules cannot bypass soulbound checks")
original1.isBound = false
rule.items = { [1001] = true }
sets["0:6"] = true
check(I.ReadSlot(manualTarget, 0, 6, rule) == nil, "Explicit gear rule cannot bypass equipment-set exclusions")
sets["0:6"] = nil
gear.bindType = 2
local disenchantRule = { groups = { disenchant = true }, items = {} }
snapshot = I.Scan(target, disenchantRule)
check(snapshot.totalStacks == 1 and snapshot.groups[1].id == "disenchant"
    and snapshot.groups[1].items[1].itemID == 1001,
    "Automatic disenchant scan includes unbound bind-on-equip gear and excludes unselected materials")
check(I.ReadSlot(target, 0, 6) and not I.ReadSlot(target, 0, 6).defaultSelected,
    "Opting into an automatic disenchant group does not preselect gear in the manual shipment bag")
gearInfo.isBound = true
check(I.ReadSlot(target, 0, 6, disenchantRule) == nil, "Automatic disenchant group cannot mail soulbound equipment")
gearInfo.isBound = false
tooltips[1001].lines[3] = { leftText = ITEM_SOULBOUND }
check(I.ReadSlot(target, 0, 6, disenchantRule) == nil, "Native soulbound tooltip also blocks automatic disenchant mail")
tooltips[1001].lines[3] = nil
sets["0:6"] = true
check(I.ReadSlot(target, 0, 6, disenchantRule) == nil, "Automatic disenchant group preserves saved equipment sets")
sets["0:6"] = nil
target.professions[2].rank = 49
check(I.Scan(target, disenchantRule).totalStacks == 0, "Automatic disenchant scan excludes gear above recipient skill")
target.professions[2].rank = 50
tooltips[1001].lines[3] = { leftText = ITEM_DISENCHANT_NOT_DISENCHANTABLE }
check(I.ReadSlot(target, 0, 6, disenchantRule) == nil, "Native non-disenchantability overrides automation group selection")
tooltips[1001].lines[3] = nil
local medic = { key = "medic", name = "Medic", professions = { { skillLineID = 129, name = "Erste Hilfe", rank = 30, maxRank = 75 } },
    recipes = { [129] = { details = { [1] = { difficulty = 0, slots = { { quantity = 1, alternatives = { 2589 } } } } } } } }
local levelRecord = I.ReadSlot(manualTarget, 0, 1, { groups = { leveling = true }, items = {}, candidates = { medic } })
check(levelRecord and levelRecord.groupID == "leveling" and levelRecord.target == medic,
    "Leveling records carry the redirect target for the automation")
print("Inventory: " .. tests .. " assertions passed")
