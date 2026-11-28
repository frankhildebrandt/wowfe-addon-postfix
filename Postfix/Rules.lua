local _, ns = ...
local R = {}
ns.Rules = R

R.GroupOrder = {
    "cloth", "leather", "herbs", "ore", "enchanting", "cooking",
    "firstaid", "engineering", "jewelcrafting", "inscription", "recipes", "leveling", "disenchant",
}
local labels = {
    recipes = "Bekannte Rezepte", cloth = "Stoffe", leather = "Leder & Bälge",
    herbs = "Kräuter", ore = "Erze, Barren & Steine", enchanting = "Verzauberungsmaterial",
    cooking = "Kochzutaten", firstaid = "Erste Hilfe", engineering = "Ingenieursmaterial",
    jewelcrafting = "Juweliersmaterial", inscription = "Inschriftenmaterial", leveling = "Zum Leveln benötigt",
    disenchant = "Entzaubern",
}
R.GroupLabels = labels

-- Original unprocessed cloth IDs; bolts are not First Aid materials.
local firstAidCloth = { [2589] = true, [2592] = true, [4306] = true, [4338] = true, [14047] = true }

local function profession(contact, skillLineID)
    for _, skill in ipairs(contact.professions or {}) do
        if tonumber(skill.skillLineID) == skillLineID and skill.rank ~= 0 then return skill end
    end
end

local function result(id, reason, selected)
    return { id = id, label = labels[id], reason = reason, defaultSelected = selected ~= false }
end

local function family(contact, ids, id, description, rule)
    if rule then
        if rule.groups and rule.groups[id] then return result(id, "Automationsregel: " .. description .. ".") end
        return nil
    end
    for _, skillLineID in ipairs(ids) do
        local skill = profession(contact, skillLineID)
        if skill then
            return result(id, description .. " für " .. (skill.name or "den gespeicherten Beruf")
                .. ". Berufsgruppe; konkrete Rezepte und Fertigkeit bitte prüfen.")
        end
    end
end

local gearSlots = {
    INVTYPE_HEAD = true, INVTYPE_NECK = true, INVTYPE_SHOULDER = true, INVTYPE_CHEST = true,
    INVTYPE_WAIST = true, INVTYPE_LEGS = true, INVTYPE_FEET = true, INVTYPE_WRIST = true,
    INVTYPE_HAND = true, INVTYPE_FINGER = true, INVTYPE_TRINKET = true, INVTYPE_WEAPON = true,
    INVTYPE_SHIELD = true, INVTYPE_RANGED = true, INVTYPE_CLOAK = true, INVTYPE_2HWEAPON = true,
    INVTYPE_ROBE = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true,
    INVTYPE_HOLDABLE = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true,
}

-- Leveling rules redirect each material to the own character that still gains
-- skill from it; the rule recipient keeps it while it needs it itself.
local function leveling(contact, item, rule)
    if not rule or not (rule.groups and rule.groups.leveling) or not ns.Leveling then return nil end
    local target, need = ns.Leveling.FindTarget(contact, item.itemID, rule.candidates)
    if not target then return nil end
    local classified = result("leveling", "Leveln: " .. (target.name or "Empfänger") .. " erhält noch Fertigkeit in "
        .. (need.name or "einem Beruf") .. " (" .. need.rank .. "/" .. need.maxRank .. ").")
    classified.target = target
    return classified
end

local function excludedGear(item)
    if item.classID == 2 and item.subClassID == 20 then return true end -- Fishing pole.
    return item.classID == 4 and (item.subClassID == 5 or (item.subClassID or 0) >= 7)
end

-- canDisenchant: true with a native skill, false when the native tooltip denies it,
-- nil when the sender cannot see disenchant lines (no Enchanting); then the
-- recipient skill is not checked.
local function disenchant(contact, item, rule)
    if item.canDisenchant == false or not gearSlots[item.equipLoc] or excludedGear(item)
        or type(item.quality) ~= "number" or item.quality < 2 or item.quality > 4
        or type(item.itemLevel) ~= "number" or item.itemLevel <= 0 then return nil end
    local enchanting = profession(contact, 333)
    if not enchanting or type(enchanting.rank) ~= "number" or enchanting.rank < 1 then return nil end
    local suffix = rule and ". Automationsregel: Entzaubern." or ". Ausrüstung bitte einzeln auswählen."
    if item.canDisenchant == nil then
        return result("disenchant", "Entzauberbar laut Qualität; der Absender sieht ohne Verzauberkunst keinen "
            .. "Entzauberhinweis, Fertigkeit ungeprüft (gespeichert: " .. enchanting.rank .. ")" .. suffix, false)
    end
    if type(item.disenchantSkill) ~= "number" or item.disenchantSkill < 1 or enchanting.rank < item.disenchantSkill then
        return nil
    end
    return result("disenchant", "Nativer Gegenstandshinweis: Verzauberungskunst " .. item.disenchantSkill
        .. " benötigt; gespeichert: " .. enchanting.rank .. suffix, false)
end

function R.Classify(contact, item, rule)
    if type(contact) ~= "table" or type(item) ~= "table" or type(item.itemID) ~= "number" then return nil end
    if rule and rule.items and rule.items[item.itemID] then
        return { id = "explicit", label = "Einzelne Items", reason = "Explizit in der Automationsregel ausgewählt.", defaultSelected = false }
    end
    local gear = item.classID == 2 or item.classID == 4
    local matches = ns.Model.MatchItem(contact, item.itemID)

    -- Numeric item classes/subclasses come from the client's ItemClass/ItemSubClass tables.
    local classified
    if item.classID == 7 then
        local subclass = item.subClassID
        if subclass == 5 or firstAidCloth[item.itemID] then
            classified = family(contact, { 197 }, "cloth", "Stoffmaterial", rule)
            if not classified and firstAidCloth[item.itemID] then
                classified = family(contact, { 129 }, "firstaid", "Unverarbeiteter Stoff", rule)
            end
        elseif subclass == 6 then
            classified = family(contact, { 165 }, "leather", "Leder oder Balg", rule)
        elseif subclass == 9 then
            classified = family(contact, { 171, 773 }, "herbs", "Kraut", rule)
        elseif subclass == 7 then
            classified = family(contact, { 186, 164, 202, 755 }, "ore", "Metall oder Stein", rule)
        elseif subclass == 12 then
            classified = family(contact, { 333 }, "enchanting", "Verzauberungsmaterial", rule)
        elseif subclass == 8 then
            classified = family(contact, { 185 }, "cooking", "Kochzutat", rule)
        elseif subclass == 1 then
            classified = family(contact, { 202 }, "engineering", "Bauteil", rule)
        elseif subclass == 4 then
            classified = family(contact, { 755 }, "jewelcrafting", "Juweliersmaterial", rule)
        elseif subclass == 16 then
            classified = family(contact, { 773 }, "inscription", "Inschriftenmaterial", rule)
        end
    end
    if classified then
        if #matches > 0 then
            classified.reason = classified.reason .. " Auch Zutat eines eingelesenen, gelernten Rezepts: "
                .. table.concat(matches, ", ") .. "."
        end
        return classified
    end
    if not gear then
        local redirected = leveling(contact, item, rule)
        if redirected then return redirected end
    end
    if #matches > 0 and (not rule or (not gear and rule.groups and rule.groups.recipes)) then
        return result("recipes", "Zutat für ein eingelesenes, gelerntes Rezept: " .. table.concat(matches, ", ") .. ".", not gear)
    end

    if rule and not (rule.groups and rule.groups.disenchant) then return nil end
    if gear then return disenchant(contact, item, rule) end
    return nil
end
