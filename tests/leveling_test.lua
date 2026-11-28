local ns = {}
assert(loadfile("Postfix/Leveling.lua"))("Postfix", ns)
local L, tests = ns.Leveling, 0
local function check(condition, message) tests = tests + 1; assert(condition, message) end

local LINEN = 2589
local function character(key, professions)
    local result = { key = key, name = key, professions = {}, recipes = {} }
    for _, entry in ipairs(professions) do
        local id, rank, maxRank, difficulty = entry[1], entry[2], entry[3], entry[4]
        result.professions[#result.professions + 1] = { skillLineID = id, name = "Beruf " .. id, rank = rank, maxRank = maxRank }
        result.recipes[id] = { details = { [id * 10] = {
            recipeID = id * 10, difficulty = difficulty,
            slots = { { quantity = 1, alternatives = { 1, LINEN } } },
        } } }
    end
    return result
end

check(L.Tier(197) == 1 and L.Tier(185) == 2 and L.Tier(129) == 3, "Primary professions outrank Cooking and First Aid")

local tailor = character("tailor", { { 197, 40, 75, 0 } })
check(L.Need(tailor, LINEN).skillLineID == 197, "Orange recipe using the item still gives skill")
tailor.recipes[197].details[1970].difficulty = 2
check(L.Need(tailor, LINEN), "Green recipes still give skill")
tailor.recipes[197].details[1970].difficulty = 3
check(L.Need(tailor, LINEN) == nil, "Grey recipes no longer need the material")
tailor.recipes[197].details[1970].difficulty = nil
check(L.Need(tailor, LINEN) == nil, "Unknown difficulty from old scans proves nothing")
tailor.recipes[197].details[1970].difficulty = 1
check(L.Need(tailor, 9999) == nil, "Items outside the recipe are not needed")
tailor.professions[1].rank = 75
check(L.Need(tailor, LINEN) == nil, "A capped profession waits for the trainer, not for materials")
tailor.professions[1].rank = 40
check(L.Need(nil, LINEN) == nil and L.Need(tailor, nil) == nil, "Missing input is handled")

local medic = character("medic", { { 129, 50, 150, 0 } })
local both = character("both", { { 129, 10, 75, 0 }, { 197, 20, 75, 1 } })
check(L.Need(both, LINEN).skillLineID == 197, "Within one character the primary profession is reported")

local target, need = L.FindTarget(medic, LINEN, { tailor, both })
check(target == medic and need.skillLineID == 129, "The rule recipient keeps materials while it still levels")
medic.recipes[129].details[1290].difficulty = 3
target = L.FindTarget(medic, LINEN, { medic, both, tailor })
check(target == tailor, "Without need the highest primary skill wins (40 over 20)")
tailor.recipes[197].details[1970].difficulty = 3
both.recipes[197].details[1970].difficulty = 3
target, need = L.FindTarget(medic, LINEN, { tailor, both })
check(target == both and need.skillLineID == 129, "Cooking and First Aid follow when no primary profession needs it")
local cook = character("cook", { { 185, 5, 75, 0 } })
target = L.FindTarget(medic, LINEN, { both, cook })
check(target == cook, "Cooking outranks First Aid")
local twin = character("a-twin", { { 185, 5, 75, 0 } })
target = L.FindTarget(medic, LINEN, { cook, twin })
check(target == twin, "Equal needs pick a deterministic contact")
check(L.FindTarget(medic, 9999, { cook, twin }) == nil, "Nobody needs the item: no target")

print("Leveling: " .. tests .. " assertions passed")
