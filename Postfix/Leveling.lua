local _, ns = ...
local L = {}
ns.Leveling = L

local FIRST_AID, COOKING = 129, 185
local TRIVIAL = 3

-- Primary professions outrank Cooking, which outranks First Aid.
function L.Tier(skillLineID)
    if skillLineID == FIRST_AID then return 3 end
    if skillLineID == COOKING then return 2 end
    return 1
end

-- A lower tier wins; within a tier the higher skill finishes its profession first.
local function better(left, right)
    local leftTier, rightTier = L.Tier(left.skillLineID), L.Tier(right.skillLineID)
    if leftTier ~= rightTier then return leftTier < rightTier end
    return (left.rank or 0) > (right.rank or 0)
end

local function snapshot(contact, skillLineID)
    local recipes = contact.recipes
    return recipes and (recipes[skillLineID] or recipes[tostring(skillLineID)])
end

local function usesItem(recipe, itemID)
    for _, slot in ipairs(recipe.slots or {}) do
        for _, alternative in ipairs(slot.alternatives or {}) do
            if alternative == itemID then return true end
        end
    end
    return false
end

-- True when a learned recipe using the item was not grey at the last scan.
-- Recipes without a stored difficulty prove nothing and never count.
local function levelsWith(contact, profession, itemID)
    local data = snapshot(contact, profession.skillLineID)
    for _, recipe in pairs(data and data.details or {}) do
        if type(recipe.difficulty) == "number" and recipe.difficulty < TRIVIAL and usesItem(recipe, itemID) then
            return true
        end
    end
    return false
end

-- Returns the most important profession of the contact that still gains
-- skill from the item, or nil. Capped professions (rank == maxRank) never count.
function L.Need(contact, itemID)
    if type(contact) ~= "table" or type(itemID) ~= "number" then return nil end
    local best
    for _, profession in ipairs(contact.professions or {}) do
        local rank, maxRank = tonumber(profession.rank), tonumber(profession.maxRank)
        if rank and maxRank and rank > 0 and rank < maxRank and levelsWith(contact, profession, itemID)
            and (not best or better(profession, best)) then
            best = profession
        end
    end
    return best
end

-- Keeps the preferred recipient while it still levels with the item. Otherwise
-- the candidate with the most important need wins; ties fall back to the key.
function L.FindTarget(preferred, itemID, candidates)
    local need = L.Need(preferred, itemID)
    if need then return preferred, need end
    local target
    for _, contact in ipairs(candidates or {}) do
        local candidateNeed = L.Need(contact, itemID)
        if candidateNeed and (not need or better(candidateNeed, need)
            or (not better(need, candidateNeed) and tostring(contact.key) < tostring(target.key))) then
            target, need = contact, candidateNeed
        end
    end
    return target, need
end
