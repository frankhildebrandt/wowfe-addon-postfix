local _, ns = ...
local M = {}
ns.Model = M

local function trim(value)
    return type(value) == "string" and value:match("^%s*(.-)%s*$") or ""
end

-- Lua's string.lower only handles ASCII in the WoW client.
local uppercase = {
    ["Ä"] = "ä", ["Ö"] = "ö", ["Ü"] = "ü", ["ẞ"] = "ß",
    ["À"] = "à", ["Á"] = "á", ["Â"] = "â", ["Ã"] = "ã", ["Å"] = "å",
    ["Æ"] = "æ", ["Ç"] = "ç", ["È"] = "è", ["É"] = "é", ["Ê"] = "ê",
    ["Ë"] = "ë", ["Ì"] = "ì", ["Í"] = "í", ["Î"] = "î", ["Ï"] = "ï",
    ["Ñ"] = "ñ", ["Ò"] = "ò", ["Ó"] = "ó", ["Ô"] = "ô", ["Õ"] = "õ",
    ["Ø"] = "ø", ["Ù"] = "ù", ["Ú"] = "ú", ["Û"] = "û", ["Ý"] = "ý",
}

local function lower(value)
    -- Do not let the host's byte-based locale corrupt UTF-8 lead bytes.
    value = trim(value):gsub("[A-Z]", string.lower)
    for capital, small in pairs(uppercase) do
        value = value:gsub(capital, small)
    end
    return value
end

local function realmKey(realm)
    return (lower(realm):gsub("[%s%-]", ""))
end

local function searchKey(value)
    value = lower(value)
    local accents = { ["ä"] = "a", ["ö"] = "o", ["ü"] = "u", ["ß"] = "ss" }
    for accented, plain in pairs(accents) do
        value = value:gsub(accented, plain)
    end
    return value
end

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, child in pairs(value) do result[key] = copy(child) end
    return result
end

local function identity(name, realm)
    -- Full Forever names are opaque. Neither spaces nor hyphens delimit realms.
    return trim(name), trim(realm)
end

local function validRealmID(realmID)
    local id = tonumber(realmID)
    if id and id > 0 and id == math.floor(id) then return id end
end

function M.CharacterKey(name, realm, realmID)
    name, realm = identity(name, realm)
    return tostring(validRealmID(realmID) or realmKey(realm)) .. ":" .. lower(name)
end

function M.DisplayText(value)
    return (tostring(value or ""):gsub("|", "||"))
end

function M.NewDatabase(existing)
    local db = type(existing) == "table" and existing or {}
    if db.version == nil then db.version = 2 end
    if type(db.characters) ~= "table" then db.characters = {} end
    if type(db.socials) ~= "table" then db.socials = {} end
    if type(db.recipeBooks) ~= "table" then db.recipeBooks = {} end
    if type(db.automations) ~= "table" then db.automations = {} end
    if type(db.mailSettings) ~= "table" then db.mailSettings = {} end
    if db.version == 1 then db.hasLegacyIdentities = true end
    return db
end

function M.GetMailSettings(db, character)
    if not db or not character or not character.key then return { preselectMaterials = false } end
    if type(db.mailSettings) ~= "table" then db.mailSettings = {} end
    if type(db.mailSettings[character.key]) ~= "table" then
        db.mailSettings[character.key] = { preselectMaterials = false }
    end
    return db.mailSettings[character.key]
end

-- Persisted history entries stay minimal: name, realm, realmID and key.
local function storedRecentRecipients(db, character)
    local result = {}
    for _, entry in ipairs(M.GetMailSettings(db, character).recentRecipients or {}) do
        if type(entry) == "table" and trim(entry.name) ~= "" then
            local contact = { name = entry.name, realm = entry.realm, realmID = entry.realmID }
            contact.key = M.CharacterKey(contact.name, contact.realm, contact.realmID)
            result[#result + 1] = contact
            if #result == 5 then break end
        end
    end
    return result
end

local function knownContacts(db, character)
    local result = {}
    for _, group in ipairs(M.BuildGroups(db, character, "")) do
        for _, contact in ipairs(group.contacts) do result[contact.key] = result[contact.key] or contact end
    end
    return result
end

-- Returns copies of the five newest recipients, enriched with the current
-- contact data (professions, class, books) whenever the recipient is known.
function M.GetRecentRecipients(db, character)
    local stored = storedRecentRecipients(db, character)
    if #stored == 0 then return stored end
    local known, result = knownContacts(db, character), {}
    for _, entry in ipairs(stored) do
        local contact = copy(known[entry.key] or entry)
        contact.mailName = contact.mailName or contact.name
        result[#result + 1] = contact
    end
    return result
end

function M.RecordRecentRecipient(db, character, name)
    name = trim(name)
    if not db or not character or name == "" or name:find("[|%z\1-\31\127]") then return end
    local key = M.CharacterKey(name, character.realm, character.realmID)
    if key == character.key then return end
    local recent = { { name = name, realm = character.realm, realmID = character.realmID, key = key } }
    for _, entry in ipairs(storedRecentRecipients(db, character)) do
        if entry.key ~= key and #recent < 5 then recent[#recent + 1] = entry end
    end
    M.GetMailSettings(db, character).recentRecipients = recent
end

function M.SaveCharacter(db, character)
    if type(character) ~= "table" or trim(character.name) == "" then return nil end
    local name, realm = identity(character.name, character.realm)
    local key = M.CharacterKey(name, realm, character.realmID)
    local previous = db.characters[key] or {}
    local saved = copy(character)
    saved.name, saved.realm, saved.key = name, realm, key
    saved.realmID = validRealmID(saved.realmID)
    saved.identityVersion = 2
    if saved.professions == nil then saved.professions = copy(previous.professions or {}) end
    saved.recipes = {}
    for _, profession in ipairs(saved.professions) do
        local id = profession.skillLineID
        if id then
            local incoming = character.recipes and (character.recipes[id] or character.recipes[tostring(id)])
            local old = previous.recipes and (previous.recipes[id] or previous.recipes[tostring(id)])
            if incoming or old then saved.recipes[id] = copy(incoming or old) end
        end
    end
    db.characters[key] = saved
    return saved
end

function M.SaveSocial(db, ownerKey, kind, contacts)
    assert(kind == "friends" or kind == "guild", "Unknown contact group")
    local social = db.socials[ownerKey]
    if type(social) ~= "table" then social = {}; db.socials[ownerKey] = social end
    local saved, seen = {}, {}
    local owner = db.characters[ownerKey] or {}
    local ownerRealm = owner.realm or ownerKey:match("^(.-):") or ""
    local ownerRealmID = validRealmID(owner.realmID)
    for _, contact in ipairs(contacts or {}) do
        if type(contact) == "table" and trim(contact.name) ~= "" then
            local entry = copy(contact)
            entry.name, entry.realm = identity(entry.name, entry.realm or ownerRealm)
            entry.realmID = validRealmID(entry.realmID)
            if not entry.realmID and realmKey(entry.realm) == realmKey(ownerRealm) then
                entry.realmID = ownerRealmID
            end
            local key = M.CharacterKey(entry.name, entry.realm, entry.realmID)
            if not seen[key] then
                entry.key = key
                saved[#saved + 1] = entry
                seen[key] = true
            end
        end
    end
    social[kind] = saved
    return saved
end

-- A v1 record has lost its true realm: UnitFullName's surname was stored there.
-- Migrate only the character whose complete identity has now been verified by
-- the client. Call before SaveCharacter so its recipe snapshots remain usable.
function M.MigrateCharacter(db, current)
    if not (db.version == 1 or db.hasLegacyIdentities) or type(current) ~= "table" then return false end
    local first, surname = trim(current.firstName), trim(current.surname)
    if first == "" or surname == "" then return false end
    local fullName = lower(current.name)
    if fullName ~= lower(first .. " " .. surname) and fullName ~= lower(first .. "-" .. surname) then
        return false
    end
    if not validRealmID(current.realmID) and trim(current.realm) == "" then return false end
    local oldKey = M.CharacterKey(first, surname)
    local newKey = M.CharacterKey(current.name, current.realm, current.realmID)
    local legacy = db.characters[oldKey]
    if oldKey == newKey or not legacy or legacy.identityVersion == 2
        or lower(legacy.name) ~= lower(first) or realmKey(legacy.realm) ~= realmKey(surname) then
        return false
    end

    db.legacyCharacters = db.legacyCharacters or {}
    db.legacySocials = db.legacySocials or {}
    if not db.legacyCharacters[oldKey] then db.legacyCharacters[oldKey] = copy(legacy) end
    if db.socials[oldKey] and not db.legacySocials[oldKey] then
        db.legacySocials[oldKey] = copy(db.socials[oldKey])
    end
    local existing = db.characters[newKey]
    local migrated = copy(existing or legacy)
    for _, field in ipairs({ "name", "firstName", "surname", "realm", "realmID", "faction", "class", "lastSeen" }) do
        if current[field] ~= nil then migrated[field] = current[field] end
    end
    if current.professions ~= nil then migrated.professions = copy(current.professions) end
    migrated.recipes = {}
    for _, profession in ipairs(migrated.professions or {}) do
        local id = profession.skillLineID
        if id then
            local old = legacy.recipes and (legacy.recipes[id] or legacy.recipes[tostring(id)])
            local newer = existing and existing.recipes and (existing.recipes[id] or existing.recipes[tostring(id)])
            local snapshot = newer or old
            if newer and old and type(old.scannedAt) == "number" and type(newer.scannedAt) == "number"
                and old.scannedAt > newer.scannedAt then snapshot = old end
            if snapshot then migrated.recipes[id] = copy(snapshot) end
        end
    end
    db.characters[newKey] = M.SaveCharacter(db, migrated)

    local oldSocial, newSocial = db.socials[oldKey] or {}, db.socials[newKey] or {}
    for _, kind in ipairs({ "friends", "guild" }) do
        local contacts = copy(newSocial[kind] or {})
        for _, contact in ipairs(oldSocial[kind] or {}) do
            local entry = copy(contact)
            -- v1 fell back to the owner's surname for local roster contacts.
            if not entry.realm or realmKey(entry.realm) == realmKey(legacy.realm) then
                entry.realm, entry.realmID = current.realm, current.realmID
            end
            contacts[#contacts + 1] = entry
        end
        M.SaveSocial(db, newKey, kind, contacts)
    end
    db.characters[oldKey], db.socials[oldKey] = nil, nil
    db.hasLegacyIdentities = false
    for _, record in pairs(db.characters) do
        if record.identityVersion ~= 2 then db.hasLegacyIdentities = true; break end
    end
    if not db.hasLegacyIdentities then db.version = 2 end
    return true
end

-- The book catalogue is account-wide, including records outside the mail realm.
function M.FindRecipeBooks(db, query)
    local result = {}
    query = searchKey(query)
    for _, contact in pairs(db.recipeBooks or {}) do
        local searchable = searchKey(contact.name .. " " .. M.DescribeProfessions(contact))
        if query == "" or searchable:find(query, 1, true) then result[#result + 1] = contact end
    end
    table.sort(result, function(a, b) return a.key < b.key end)
    return result
end

function M.GetBooks(contact)
    local books = {}
    for _, book in pairs(contact.books or {}) do books[#books + 1] = book end
    table.sort(books, function(a, b) return a.name < b.name end)
    return books
end

function M.DescribeProfessions(contact)
    local descriptions = {}
    for _, profession in ipairs(contact.professions or {}) do
        local description = profession.name or tostring(profession.skillLineID or "Beruf")
        if profession.rank and profession.maxRank then
            description = description .. " " .. profession.rank .. "/" .. profession.maxRank
        end
        descriptions[#descriptions + 1] = description
    end
    for _, book in ipairs(M.GetBooks(contact)) do
        descriptions[#descriptions + 1] = book.name .. " (Rezeptbuch)"
    end
    return table.concat(descriptions, " · ")
end

function M.BuildGroups(db, currentCharacter, query)
    local currentKey = M.CharacterKey(currentCharacter.name, currentCharacter.realm, currentCharacter.realmID)
    local currentRealm = realmKey(currentCharacter.realm)
    local currentRealmID = validRealmID(currentCharacter.realmID)
    local social = db.socials[currentKey] or {}
    local groups = {
        { id = "own", label = "Eigene Charaktere", contacts = {} },
        { id = "friends", label = "Freunde", contacts = {} },
        { id = "guild", label = "Gilde", contacts = {} },
        { id = "chat", label = "Rezeptbücher aus dem Chat", contacts = {} },
    }
    local seen = { [currentKey] = true }
    local external = {}
    for _, character in ipairs(ns.Altoholic and ns.Altoholic.GetContacts(currentCharacter) or {}) do
        external[M.CharacterKey(character.name, character.realm, character.realmID)] = character
    end
    query = searchKey(query)
    local function add(group, character)
        local name, realm = identity(character.name, character.realm or currentCharacter.realm)
        local characterRealmID = validRealmID(character.realmID)
        if characterRealmID and currentRealmID then
            if characterRealmID ~= currentRealmID then return end
        elseif realmKey(realm) ~= currentRealm then return end
        if character.faction and character.faction ~= currentCharacter.faction then return end
        local key = M.CharacterKey(name, realm, characterRealmID or currentRealmID)
        if seen[key] then return end
        seen[key] = true
        local contact = copy(character)
        contact.name, contact.realm, contact.key = name, realm, key
        contact.realmID = characterRealmID or currentRealmID
        local remembered = (db.recipeBooks or {})[key]
        if remembered then contact.books = copy(remembered.books) end
        contact.mailName = name
        contact.own = group.id == "own" or nil
        local searchable = searchKey(name .. " " .. M.DescribeProfessions(contact))
        if query == "" or searchable:find(query, 1, true) then
            group.contacts[#group.contacts + 1] = contact
        end
    end
    for _, character in pairs(db.characters) do
        if not (db.version == 1 or db.hasLegacyIdentities) or character.identityVersion == 2 then
            local extra = external[M.CharacterKey(character.name, character.realm, character.realmID)]
            local merged = copy(character)
            if extra then
                merged.class, merged.faction = merged.class or extra.class, merged.faction or extra.faction
                if not merged.professions or #merged.professions == 0 then merged.professions = copy(extra.professions) end
                merged.recipes = merged.recipes or {}
                for _, profession in ipairs(merged.professions) do
                    local id = profession.skillLineID
                    if id and not (merged.recipes[id] or merged.recipes[tostring(id)]) then merged.recipes[id] = copy(extra.recipes[id]) end
                end
            end
            add(groups[1], merged)
        end
    end
    for _, character in pairs(external) do add(groups[1], character) end
    for _, character in ipairs(social.friends or {}) do add(groups[2], character) end
    for _, character in ipairs(social.guild or {}) do add(groups[3], character) end

    for _, character in pairs(db.recipeBooks or {}) do add(groups[4], character) end

    local result = {}
    for _, group in ipairs(groups) do
        table.sort(group.contacts, function(left, right)
            local a, b = searchKey(left.name), searchKey(right.name)
            if a == b then return left.key < right.key end
            return a < b
        end)
        if #group.contacts > 0 then result[#result + 1] = group end
    end
    return result
end

function M.FindContact(db, currentCharacter, typedName)
    local name, realm = identity(typedName, currentCharacter.realm)
    if name == "" then return nil end
    local key = M.CharacterKey(name, realm, currentCharacter.realmID)
    for _, group in ipairs(M.BuildGroups(db, currentCharacter, "")) do
        for _, contact in ipairs(group.contacts) do
            if contact.key == key then return contact end
        end
    end
    for _, contact in ipairs(M.GetRecentRecipients(db, currentCharacter)) do
        if contact.key == key then return contact end
    end
    return nil
end

function M.HasRecipeData(contact)
    if not contact then return false end
    for _, profession in ipairs(contact.professions or {}) do
        local id = profession.skillLineID
        if id and contact.recipes and (contact.recipes[id] or contact.recipes[tostring(id)]) then
            return true
        end
    end
    return false
end

function M.MatchItem(contact, itemID)
    local matches = {}
    if not contact or not tonumber(itemID) then return matches end
    itemID = tonumber(itemID)
    for _, profession in ipairs(contact.professions or {}) do
        local id = profession.skillLineID
        local snapshot = contact.recipes and (contact.recipes[id] or contact.recipes[tostring(id)])
        local reagents = snapshot and snapshot.reagents
        if reagents and (reagents[itemID] or reagents[tostring(itemID)]) then
            matches[#matches + 1] = profession.name or tostring(id)
        end
    end
    return matches
end
