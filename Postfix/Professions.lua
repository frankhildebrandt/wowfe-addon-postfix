local _, ns = ...
local P = {}
ns.Professions = P

local function now()
    return GetServerTime and GetServerTime() or time()
end

local function public(value)
    return type(issecretvalue) ~= "function" or not issecretvalue(value)
end

local function text(value)
    if not public(value) or type(value) ~= "string" or value:find("[|%c]") then return nil end
    value = value:match("^%s*(.-)%s*$")
    return value ~= "" and value or nil
end

local function call(api, ...)
    if type(api) ~= "function" then return nil end
    local success, value = pcall(api, ...)
    if success then return value end
end

local function positiveID(value)
    if not public(value) then return nil end
    local id = tonumber(value)
    if id and id > 0 and id == math.floor(id) then return id end
end

-- Returns the numeric realm scope. Newer Forever builds may leave GetRealmID
-- empty at login, but the player GUID ("Player-<realmID>-<hex>") still has it.
local function readRealmID()
    local id = positiveID(call(GetRealmID))
    if id then return id end
    local guid = call(UnitGUID, "player")
    if not public(guid) or type(guid) ~= "string" then return nil end
    return positiveID(guid:match("^Player%-(%d+)%-"))
end

local function readIdentity()
    local constants = Constants and Constants.CharacterNameSeparatorConsts
    local separator = constants and constants.CHARACTERNAME_SURNAME_SEPARATOR
    if not public(separator) or type(separator) ~= "string" or separator == "" then separator = " " end
    local firstName, surname
    for _, apiName in ipairs({ "UnitNameUnmodified", "UnitName", "UnitFullName" }) do
        local api = _G[apiName]
        if type(api) == "function" then
            local success, first, last = pcall(api, "player")
            if success then
                if not public(first) or not public(last) then return nil end
                firstName = text(first)
                if firstName then
                    surname = text(last)
                    if last ~= nil and last ~= "" and not surname then return nil end
                    break
                end
            end
        end
    end
    if not firstName then return nil end
    -- Some native configurations already include the surname in the first result.
    if surname and firstName:sub(-#separator - #surname) == separator .. surname then
        firstName = text(firstName:sub(1, -#separator - #surname - 1))
        if not firstName then return nil end
    elseif not surname then
        local boundary = firstName:find(separator, 1, true)
        if boundary then
            surname = text(firstName:sub(boundary + #separator))
            firstName = text(firstName:sub(1, boundary - 1))
            if not firstName then return nil end
        end
    end
    local expected = firstName .. (surname and separator .. surname or "")
    local name
    local helper = NameUtil and NameUtil.GetUnmodifiedUnitFullName
    for _, api in ipairs({ helper or false, GetUnitName or false }) do
        local candidate = text(call(api, "player"))
        -- A display helper must not introduce a missing surname, realm or markup.
        if candidate == expected then name = candidate; break end
    end
    name = name or expected
    local realmID = readRealmID()
    local realm = text(call(GetRealmName)) or text(call(GetNormalizedRealmName))
        or (realmID and tostring(realmID))
    if not realm then return nil end
    return name, realm, firstName, surname, realmID
end

function P.ReadCharacter()
    -- Forever's second unit-name result is a surname, never the realm.
    local name, realm, firstName, surname, realmID = readIdentity()
    if not name then return nil end
    local _, class = UnitClass("player")
    local faction = UnitFactionGroup("player")
    if not public(class) or not public(faction) then return nil end
    local character = {
        name = name, realm = realm, firstName = firstName, surname = surname, realmID = realmID,
        faction = faction, class = class, lastSeen = now(),
    }
    -- Profession indices have holes, e.g. a character with only Cooking.
    if GetProfessions and GetProfessionInfo then
        character.professions = {}
        local indices = { GetProfessions() }
        for i = 1, 6 do
            if indices[i] then
                local professionName, icon, rank, maxRank, _, _, skillLineID = GetProfessionInfo(indices[i])
                if professionName and skillLineID then
                    character.professions[#character.professions + 1] = {
                        name = professionName, icon = icon, rank = rank,
                        maxRank = maxRank, skillLineID = skillLineID,
                    }
                end
            end
        end
    end
    return character
end

local function isForeignSource(api)
    for _, predicate in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsTradeSkillGuildMember", "IsNPCCrafting" }) do
        if api[predicate] and api[predicate]() then return true end
    end
    return false
end

local function mergeReagents(target, source)
    for itemID, present in pairs(source or {}) do
        if present then target[itemID] = true end
    end
end

-- Native skill-up colour at scan time: 0 orange, 1 yellow, 2 green, 3 grey.
local function difficulty(info)
    local value = info.relativeDifficulty
    if public(value) and type(value) == "number" and value >= 0 and value <= 3 and value % 1 == 0 then return value end
end

-- Store the complete bill of materials separately from broad profession hints.
local function recipeDetails(id, info, schematic, profession)
    local recipe = { recipeID = id, name = info.name or schematic.name or ("Rezept " .. id), slots = {},
        difficulty = difficulty(info) }
    if C_TradeSkillUI.GetRecipeLink then
        local ok, link = pcall(C_TradeSkillUI.GetRecipeLink, id)
        if ok and type(link) == "string" then recipe.link = link end
    end
    local basic = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 0
    for _, slot in ipairs(schematic.reagentSlotSchematics) do
        if slot.reagentType == nil or slot.reagentType == basic then
            local quantity = slot.quantityRequired
            local alternatives = {}
            for _, reagent in ipairs(slot.reagents or {}) do
                if type(reagent.itemID) == "number" and reagent.itemID > 0 then
                    alternatives[#alternatives + 1] = reagent.itemID
                end
            end
            if type(quantity) ~= "number" or quantity <= 0 or quantity % 1 ~= 0 or #alternatives == 0
                or (slot.slotInfo and (slot.slotInfo.requiredSkillRank or 0) > (profession.rank or 0)) then
                recipe.unavailable = "Pflichtzutaten oder Mengen sind nicht vollständig lesbar."
            else
                recipe.slots[#recipe.slots + 1] = { quantity = quantity, alternatives = alternatives }
            end
        end
    end
    if #recipe.slots == 0 then recipe.unavailable = "Keine versendbaren Pflichtzutaten gespeichert." end
    return recipe
end

-- Only reads the current profession. Never changes the player's recipe filters.
-- Incomplete/filter-limited scans merge instead of destroying a previous scan.
function P.Scan(character)
    local api = C_TradeSkillUI
    if not character or not api or not api.GetBaseProfessionInfo or not api.GetRecipeSchematic then
        return false, "Berufsschnittstelle nicht verfügbar."
    end
    if (api.IsTradeSkillReady and not api.IsTradeSkillReady())
        or (api.IsDataSourceChanging and api.IsDataSourceChanging()) or isForeignSource(api) then
        return false, "Kein eigener, vollständig geladener Beruf geöffnet."
    end
    local base = api.GetBaseProfessionInfo()
    local profession
    for _, candidate in ipairs(character.professions or {}) do
        if base and candidate.skillLineID == base.professionID then profession = candidate; break end
    end
    if not profession then return false, "Bitte ein eigenes Berufsfenster öffnen."
    end
    local allRecipes = type(api.GetAllRecipeIDs) == "function"
    local getRecipes = allRecipes and api.GetAllRecipeIDs or api.GetFilteredRecipeIDs
    if not getRecipes then return false, "Rezeptliste nicht verfügbar."
    end
    local recipeIDs = getRecipes()
    if type(recipeIDs) ~= "table" or #recipeIDs == 0 then
        return false, "Rezeptliste noch leer; Berufsfenster geöffnet lassen."
    end

    local reagents, learnedIDs, details, complete, count = {}, {}, {}, allRecipes, 0
    for _, recipeID in ipairs(recipeIDs) do
        local info = api.GetRecipeInfo(recipeID)
        if not info then
            complete = false
        elseif info.learned and not info.disabled then
            local schematic = api.GetRecipeSchematic(recipeID, false)
            if not schematic or type(schematic.reagentSlotSchematics) ~= "table" then
                complete = false
            else
                learnedIDs[recipeID] = true
                details[recipeID] = recipeDetails(recipeID, info, schematic, profession)
                count = count + 1
                for _, slot in ipairs(schematic.reagentSlotSchematics) do
                    local requiredRank = slot.slotInfo and slot.slotInfo.requiredSkillRank or 0
                    if requiredRank <= (profession.rank or 0) then
                        for _, reagent in ipairs(slot.reagents or {}) do
                            if reagent.itemID and reagent.itemID > 0 then reagents[reagent.itemID] = true end
                        end
                    end
                end
            end
        end
    end
    if count == 0 then return false, "Noch keine gelernten Rezepte lesbar."
    end

    character.recipes = character.recipes or {}
    local previous = character.recipes[profession.skillLineID]
    if not complete and previous then
        for id, recipe in pairs(previous.details or {}) do
            if not details[id] then details[id] = recipe end
        end
        mergeReagents(reagents, previous.reagents)
        mergeReagents(learnedIDs, previous.recipeIDs)
        count = 0
        for _ in pairs(learnedIDs) do count = count + 1 end
    end
    character.recipes[profession.skillLineID] = {
        reagents = reagents, recipeIDs = learnedIDs, recipeCount = count, details = details,
        scannedAt = now(), complete = complete,
    }
    return true, profession.name .. ": " .. count .. " Rezepte gespeichert."
end
