local _, ns = ...
local A = {}
ns.Altoholic = A

-- DataStore is the read-only data provider bundled with Altoholic Forever.
-- Its public API translates character keys and decodes packed profession data.
local skillLines = {
    [2259] = 171, [3100] = 164, [7411] = 333, [4036] = 202,
    [2108] = 165, [3908] = 197, [8613] = 393, [2575] = 186,
    [2366] = 182, [2656] = 186, [2550] = 185, [7732] = 356,
    [3273] = 129, [45357] = 773, [25229] = 755,
}
local cache, cacheKey, cacheAPI, expires
local function call(object, method, ...)
    if type(object) ~= "table" or type(object[method]) ~= "function" then return end
    local ok, a, b, c, d = pcall(object[method], object, ...)
    if ok then return a, b, c, d end
end
local function text(value)
    return type(value) == "string" and value ~= "" and not value:find("[|%c]") and value or nil
end
local function positive(value)
    return type(value) == "number" and value > 0 and value == math.floor(value)
end

local function recipe(id)
    local info
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, result = pcall(C_Spell.GetSpellInfo, id)
        if ok and type(result) == "table" then info = result end
    end
    -- Forever's DataStore records learned spell IDs, but no bill of materials.
    -- Native metadata can be loaded independently; never infer quantities.
    local result = { recipeID = id, name = info and info.name or ("Rezept " .. id), slots = {},
        unavailable = "Zutaten noch nicht verfügbar. Auf dem Empfänger das Berufsfenster mit Postfix öffnen." }
    return result
end

local function professions(ds, key)
    local list, snapshots = {}, {}
    local saved = call(ds, "GetProfessions", key)
    if type(saved) ~= "table" then return list, snapshots end
    local seen = {}
    for index, profession in pairs(saved) do
        local name = type(profession) == "table" and text(profession.Name)
        local spell = name and call(ds, "GetProfessionSpellID", name)
        local id = skillLines[spell]
        if id and not seen[id] then
            seen[id] = true
            local rank, maxRank = call(ds, "GetProfessionRankByIndex", key, index)
            local icon
            if C_Spell and C_Spell.GetSpellTexture then
                local ok, texture = pcall(C_Spell.GetSpellTexture, spell)
                if ok then icon = texture end
            end
            list[#list + 1] = { name = name, skillLineID = id, icon = icon,
                rank = type(rank) == "number" and rank or nil,
                maxRank = type(maxRank) == "number" and maxRank or nil }
            local snapshot = { recipeIDs = {}, details = {}, reagents = {}, recipeCount = 0, complete = false, source = "Altoholic" }
            call(ds, "IterateRecipes", profession, 0, 0, function(encoded)
                local _, recipeID, learned = call(ds, "GetRecipeInfo", encoded)
                if learned == true and positive(recipeID) and not snapshot.recipeIDs[recipeID] then
                    snapshot.recipeIDs[recipeID] = true
                    snapshot.details[recipeID] = recipe(recipeID)
                    snapshot.recipeCount = snapshot.recipeCount + 1
                end
            end)
            if snapshot.recipeCount > 0 then snapshots[id] = snapshot end
        end
    end
    table.sort(list, function(a, b) return a.skillLineID < b.skillLineID end)
    return list, snapshots
end

function A.Invalidate() cache = nil end

function A.GetContacts(current)
    local ds = DataStore
    if type(ds) ~= "table" or not current or not text(current.realm) then return {} end
    local now = GetTime and GetTime() or 0
    local scope = ns.Model.CharacterKey(current.name, current.realm, current.realmID) .. ":" .. current.realm
    if cache and cacheAPI == ds and cacheKey == scope and now < expires then return cache end
    local result = {}
    local account = text(ds.ThisAccount) or "Default"
    local characters = call(ds, "GetCharacters", current.realm, account)
    if type(characters) == "table" then
        local prefix = account .. "." .. current.realm .. "."
        for name, key in pairs(characters) do
            if text(name) and type(key) == "string" and key == prefix .. name then
                local fullName = text(call(ds, "GetCharacterName", key))
                -- Preserve Forever surnames; never guess from a partial name.
                if fullName == name then
                    local _, class = call(ds, "GetCharacterClass", key)
                    local faction = text(call(ds, "GetCharacterFaction", key))
                    local skills, recipes = professions(ds, key)
                    result[#result + 1] = { name = fullName, realm = current.realm, realmID = current.realmID,
                        class = text(class), faction = faction, professions = skills, recipes = recipes,
                        source = "Altoholic", identityVersion = 2 }
                end
            end
        end
    end
    cache, cacheKey, cacheAPI, expires = result, scope, ds, now + 2
    return result
end
