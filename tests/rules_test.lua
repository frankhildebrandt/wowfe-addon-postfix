local ns = {}
assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
assert(loadfile("Postfix/Leveling.lua"))("Postfix", ns)
assert(loadfile("Postfix/Rules.lua"))("Postfix", ns)
local R, tests = ns.Rules, 0
local function check(condition, message) tests = tests + 1; assert(condition, message) end
local function contact(...)
    local result = { professions = {}, recipes = {} }
    for _, id in ipairs({ ... }) do
        result.professions[#result.professions + 1] = { skillLineID = id, rank = 75, name = "Beruf " .. id }
    end
    return result
end
local function material(subclass, itemID)
    return { itemID = itemID or 1000, classID = 7, subClassID = subclass, quality = 1 }
end
local function classify(target, item) local result = R.Classify(target, item); return result and result.id end
check(classify(contact(197), material(5)) == "cloth", "Tailor sees cloth without recipe cache")
check(classify(contact(165), material(6)) == "leather", "Leatherworker sees leather")
check(classify(contact(171), material(9)) == "herbs", "Alchemist sees herbs")
check(classify(contact(773), material(9)) == "herbs", "Inscription profession sees herbs")
for _, id in ipairs({ 186, 164, 202, 755 }) do
    check(classify(contact(id), material(7)) == "ore", "Metal and stone profession: " .. id)
end
check(classify(contact(333), material(12)) == "enchanting", "Enchanter sees enchanting materials")
check(classify(contact(185), material(8)) == "cooking", "Cook sees ingredient subclass")
check(classify(contact(129), material(5, 2589)) == "firstaid", "First Aid sees unprocessed linen cloth")
check(classify(contact(129), material(5, 2996)) == nil, "First Aid does not see bolts of linen")
check(classify(contact(197, 129), material(5, 2589)) == "cloth", "One material receives one deterministic profession group")
check(classify(contact(202), material(1)) == "engineering", "Engineer sees parts")
check(classify(contact(755), material(4)) == "jewelcrafting", "Jeweler sees jewelcrafting materials")
check(classify(contact(773), material(16)) == "inscription", "Scribe sees inscription materials")
check(classify(contact(197), material(6)) == nil, "Unrelated profession material is excluded")
check(classify(contact(197), { itemID = 1000, classID = 4, subClassID = 1 }) == nil,
    "Cloth equipment is not raw tailoring cloth")
check(classify(contact(185), { itemID = 1000, classID = 0, subClassID = 5 }) == nil,
    "All food is not assumed to be a cooking ingredient")
local target = contact(197)
target.recipes[197] = { reagents = { [1000] = true } }
local known = R.Classify(target, material(5))
check(known.id == "cloth" and known.defaultSelected and known.reason:find("gelernt", 1, true),
    "Known recipe materials keep their thematic group and also explain recipe evidence")
check(R.Classify(target, material(0)).id == "recipes", "Unmapped known ingredient receives recipe fallback group")
check(R.Classify(contact(197), material(5)).defaultSelected, "Raw materials are selected by default")
local enchanting = contact(333)
local gear = {
    itemID = 1001, classID = 4, subClassID = 1, equipLoc = "INVTYPE_CHEST",
    quality = 2, itemLevel = 30, requiredLevel = 25, canDisenchant = true, disenchantSkill = 50,
}
local de = R.Classify(enchanting, gear)
check(de.id == "disenchant" and de.defaultSelected == false, "Verified disenchantable gear always requires explicit selection")
check(de.reason:find("50", 1, true) and de.reason:find("75", 1, true), "Disenchant reason shows required and target skill")
enchanting.professions[1].rank = 49
check(R.Classify(enchanting, gear) == nil, "Low-skill enchanter cannot receive over-skill disenchant gear")
enchanting.professions[1].rank = 50
check(classify(enchanting, gear) == "disenchant", "Exact required skill qualifies")
enchanting.professions[1].rank = nil
check(R.Classify(enchanting, gear) == nil, "Unknown recipient skill cannot verify disenchant capability")
enchanting.professions[1].rank = 75
gear.disenchantSkill = nil
check(R.Classify(enchanting, gear) == nil, "Eligibility without required skill is insufficient")
gear.disenchantSkill, gear.canDisenchant = nil, nil
enchanting.professions[1].rank = 1
local unverified = R.Classify(enchanting, gear)
check(unverified and unverified.id == "disenchant" and unverified.reason:find("ungeprüft", 1, true),
    "Without native evidence (sender lacks Enchanting) green gear goes to any enchanter, skill unchecked")
check(R.Classify(contact(197), gear) == nil, "Unverified gear still needs an enchanter as recipient")
gear.canDisenchant = false
check(R.Classify(enchanting, gear) == nil, "Native non-disenchantability always wins")
enchanting.professions[1].rank = 75
gear.disenchantSkill, gear.canDisenchant, gear.quality = 1, true, 1
check(R.Classify(enchanting, gear) == nil, "White gear excluded")
gear.quality, gear.equipLoc = 2, "INVTYPE_BODY"
check(R.Classify(enchanting, gear) == nil, "Shirts excluded")
gear.equipLoc = "INVTYPE_TABARD"
check(R.Classify(enchanting, gear) == nil, "Tabards excluded")
gear.equipLoc, gear.subClassID = "INVTYPE_CHEST", 5
check(R.Classify(enchanting, gear) == nil, "Cosmetic armor excluded")
gear.subClassID, gear.classID, gear.equipLoc = 20, 2, "INVTYPE_2HWEAPON"
check(R.Classify(enchanting, gear) == nil, "Fishing poles excluded")
gear.classID, gear.subClassID = 4, 1
gear.itemLevel = 0
check(R.Classify(enchanting, gear) == nil, "Missing equipment item level excluded")
gear.itemLevel = 30
check(R.Classify(contact(197), gear) == nil, "Nonenchanter never receives disenchant gear")
target.recipes[197].reagents[1001] = true
check(R.Classify(target, gear).defaultSelected == false, "Equipment used by a known recipe is still never preselected")
check(R.Classify(nil, material(5)) == nil and R.Classify(target, nil) == nil, "Missing target or item handled")
local rule = { groups = { herbs = true }, items = {} }
check(R.Classify(contact(197), material(9), rule).id == "herbs", "Explicit group rule works without recipient profession")
check(R.Classify(contact(197), material(5), rule) == nil, "Automation only includes selected groups")
rule.groups = { recipes = true }
check(R.Classify(target, material(5), rule).id == "recipes", "Known recipe rule matches even an item in a different material family")
check(R.Classify(target, gear, rule) == nil, "Bulk recipe rules never automatically include equipment")
rule.groups, rule.items = {}, { [1001] = true }
check(R.Classify(contact(197), gear, rule).id == "explicit", "Specific item ID can explicitly opt equipment into automation")
rule.groups, rule.items = { disenchant = true }, {}
local automatic = R.Classify(enchanting, gear, rule)
check(automatic and automatic.id == "disenchant", "Selected disenchant group includes verified equipment in automation")
check(not automatic.reason:find("einzeln auswählen", 1, true), "Automatic disenchant rule does not ask for manual item selection")
enchanting.professions[1].rank = 0
check(R.Classify(enchanting, gear, rule) == nil, "Automatic disenchant group still requires a capable enchanter")
enchanting.professions[1].rank = 75
gear.disenchantSkill = 76
check(R.Classify(enchanting, gear, rule) == nil, "Automatic disenchant group respects required recipient skill")
gear.disenchantSkill, gear.canDisenchant = 1, false
check(R.Classify(enchanting, gear, rule) == nil, "Automatic disenchant group still requires native eligibility")
gear.canDisenchant = true
rule.groups = { enchanting = true }
check(R.Classify(enchanting, gear, rule) == nil, "Enchanting materials alone do not opt equipment into automation")
gear.equipLoc, gear.classID, gear.subClassID, gear.canDisenchant, gear.disenchantSkill = "INVTYPE_THROWN", 2, 16, true, 1
check(R.Classify(enchanting, gear, { groups = { disenchant = true } }), "Thrown weapons are disenchantable")

local function leveler(key, id, rank, difficulty)
    local result = contact(id)
    result.key, result.name = key, key
    result.professions[1].rank, result.professions[1].maxRank = rank, 75
    result.recipes[id] = { details = { [1] = { difficulty = difficulty, slots = { { quantity = 1, alternatives = { 1000 } } } } } }
    return result
end
local ruleTarget, tailorAlt = leveler("medic", 129, 75, 0), leveler("tailor", 197, 30, 1)
local levelRule = { groups = { leveling = true }, items = {}, candidates = { tailorAlt } }
local redirected = R.Classify(ruleTarget, material(0), levelRule)
check(redirected and redirected.id == "leveling" and redirected.target == tailorAlt,
    "Leveling group redirects materials from a capped recipient to the alt that still levels")
check(redirected.reason:find("tailor", 1, true) and redirected.reason:find("30/75", 1, true), "Leveling reason names target and skill")
ruleTarget.professions[1].rank = 10
check(R.Classify(ruleTarget, material(0), levelRule).target == ruleTarget, "The rule recipient keeps what it still needs")
check(R.Classify(ruleTarget, material(0)) == nil or R.Classify(ruleTarget, material(0)).id ~= "leveling",
    "Leveling only applies to automation rules")
tailorAlt.recipes[197].details[1].difficulty, ruleTarget.recipes[129].details[1].difficulty = 3, 3
check(R.Classify(ruleTarget, material(0), levelRule) == nil, "Nobody levels with it: the item stays")
levelRule.groups.cloth = true
check(R.Classify(ruleTarget, material(5), levelRule).id == "cloth", "Explicit material groups keep precedence")
print("Rules: " .. tests .. " assertions passed")
