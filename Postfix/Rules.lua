local _, ns = ...
local R = {}
ns.Rules = R

R.GroupOrder = {
    "cloth", "leather", "herbs", "ore", "enchanting", "cooking",
    "firstaid", "engineering", "jewelcrafting", "inscription", "recipes", "disenchant",
}
local labels = {
    recipes = "Bekannte Rezepte", cloth = "Stoffe", leather = "Leder & Bälge",
    herbs = "Kräuter", ore = "Erze, Barren & Steine", enchanting = "Verzauberungsmaterial",
    cooking = "Kochzutaten", firstaid = "Erste Hilfe", engineering = "Ingenieursmaterial",
    jewelcrafting = "Juweliersmaterial", inscription = "Inschriftenmaterial", disenchant = "Entzaubern",
}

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

local function family(contact, ids, id, description)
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
    INVTYPE_HOLDABLE = true, INVTYPE_RANGEDRIGHT = true,
}

function R.Classify(contact, item)
    if type(contact) ~= "table" or type(item) ~= "table" or type(item.itemID) ~= "number" then return nil end
    local gear = item.classID == 2 or item.classID == 4
    local matches = ns.Model.MatchItem(contact, item.itemID)

    -- Numeric item classes/subclasses come from the client's ItemClass/ItemSubClass tables.
    local classified
    if item.classID == 7 then
        local subclass = item.subClassID
        if subclass == 5 or firstAidCloth[item.itemID] then
            classified = family(contact, { 197 }, "cloth", "Stoffmaterial")
            if not classified and firstAidCloth[item.itemID] then
                classified = family(contact, { 129 }, "firstaid", "Unverarbeiteter Stoff")
            end
        elseif subclass == 6 then
            classified = family(contact, { 165 }, "leather", "Leder oder Balg")
        elseif subclass == 9 then
            classified = family(contact, { 171, 773 }, "herbs", "Kraut")
        elseif subclass == 7 then
            classified = family(contact, { 186, 164, 202, 755 }, "ore", "Metall oder Stein")
        elseif subclass == 12 then
            classified = family(contact, { 333 }, "enchanting", "Verzauberungsmaterial")
        elseif subclass == 8 then
            classified = family(contact, { 185 }, "cooking", "Kochzutat")
        elseif subclass == 1 then
            classified = family(contact, { 202 }, "engineering", "Bauteil")
        elseif subclass == 4 then
            classified = family(contact, { 755 }, "jewelcrafting", "Juweliersmaterial")
        elseif subclass == 16 then
            classified = family(contact, { 773 }, "inscription", "Inschriftenmaterial")
        end
    end
    if classified then
        if #matches > 0 then
            classified.reason = classified.reason .. " Auch Zutat eines eingelesenen, gelernten Rezepts: "
                .. table.concat(matches, ", ") .. "."
        end
        return classified
    end
    if #matches > 0 then
        return result("recipes", "Zutat für ein eingelesenes, gelerntes Rezept: " .. table.concat(matches, ", ") .. ".", not gear)
    end

    if gear and item.canDisenchant == true and gearSlots[item.equipLoc]
        and type(item.quality) == "number" and item.quality >= 2 and item.quality <= 4
        and type(item.itemLevel) == "number" and item.itemLevel > 0
        and type(item.disenchantSkill) == "number" and item.disenchantSkill >= 1 then
        if item.classID == 2 and item.subClassID == 20 then return nil end -- Fishing pole.
        if item.classID == 4 and (item.subClassID == 5 or (item.subClassID or 0) >= 7) then return nil end
        local enchanting = profession(contact, 333)
        if enchanting and type(enchanting.rank) == "number" and enchanting.rank >= item.disenchantSkill then
            return result("disenchant", "Nativer Gegenstandshinweis: Verzauberungskunst " .. item.disenchantSkill
                .. " benötigt; gespeichert: " .. enchanting.rank .. ". Ausrüstung bitte einzeln auswählen.", false)
        end
    end
    return nil
end
