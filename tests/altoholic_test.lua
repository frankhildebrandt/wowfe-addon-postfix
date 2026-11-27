local count = 0
local function check(value, message) count = count + 1; assert(value, message) end
local ns = {}
for _, module in ipairs({ "Model", "Altoholic", "Rules", "RecipePackages", "Automation" }) do
    assert(loadfile("Postfix/" .. module .. ".lua"))("Postfix", ns)
end
ns.db = ns.Model.NewDatabase()
ns.current = ns.Model.SaveCharacter(ns.db, { name = "Tan Grollhuf", realm = "Nachtwacht", realmID = 6939, faction = "Horde" })
local A, M = ns.Altoholic, ns.Model
check(#A.GetContacts(ns.current) == 0, "Missing optional DataStore never breaks Postfix")
local now, reads, accountRequested, realmRequested = 1, 0
GetTime = function() return now end
local names = { "Tan Grollhuf", "Morgrim Sturmgräber", "Fremd Allianz", "Leerer Twink" }
local tailor = { Name = "Schneiderei", entries = { 10, 11 } }
local cooking = { Name = "Kochkunst", entries = {} }
local records = {
    ["Morgrim Sturmgräber"] = { [1] = tailor, [3] = cooking },
    ["Leerer Twink"] = {},
}
local function nameFromKey(key) return key:match("^Default%.Nachtwacht%.(.+)$") end
DataStore = {
    ThisAccount = "Default",
    GetCharacters = function(_, realm, account)
        reads, accountRequested, realmRequested = reads + 1, account, realm
        local result = {}
        for _, name in ipairs(names) do result[name] = "Default.Nachtwacht." .. name end
        result["Fremd Realm"] = "Default.Fremd.Fremd Realm"
        result["Fremd Account"] = "Other.Nachtwacht.Fremd Account"
        result["Teilname"] = "Default.Nachtwacht.Teilname"
        return result
    end,
    GetCharacterName = function(_, key) local name = nameFromKey(key); return name ~= "Teilname" and name or nil end,
    GetCharacterClass = function() return "Magier", "MAGE", 8 end,
    GetCharacterFaction = function(_, key) return nameFromKey(key) == "Fremd Allianz" and "Alliance" or "Horde" end,
    GetProfessions = function(_, key) return records[nameFromKey(key)] end,
    GetProfessionSpellID = function(_, name) return name == "Schneiderei" and 3908 or 2550 end,
    GetProfessionRankByIndex = function(_, _, index) return index == 1 and 150 or 30, 225 end,
    IterateRecipes = function(_, profession, main, sub, callback)
        assert(main == 0 and sub == 0)
        for _, value in ipairs(profession.entries) do callback(value) end
    end,
    GetRecipeInfo = function(_, value) return 1, value == 10 and 2963 or 999, value == 10 end,
}
C_Spell = { GetSpellTexture = function() return 136249 end,
    GetSpellInfo = function() return { name = "Leinenrobe" } end }
local contacts = A.GetContacts(ns.current)
check(#contacts == 4 and accountRequested == "Default" and realmRequested == "Nachtwacht",
    "Public API is queried for this account and realm; foreign and incomplete keys are excluded")
check(A.GetContacts(ns.current) == contacts and reads == 1, "Repeated bag and UI queries reuse a bounded cache")
now = 4
A.GetContacts(ns.current)
check(reads == 2, "Cache expires so later DataStore scans become visible")
A.Invalidate(); A.GetContacts(ns.current)
check(reads == 3, "Character and profession events can invalidate the cache immediately")
local groups = M.BuildGroups(ns.db, ns.current, "schneider")
check(#groups == 1 and groups[1].id == "own" and #groups[1].contacts == 1,
    "Altoholic professions participate in typeahead and appear among own characters")
local contact = groups[1].contacts[1]
check(contact.name == "Morgrim Sturmgräber" and contact.mailName == contact.name
    and contact.key == "6939:morgrim sturmgräber" and contact.class == "MAGE",
    "Forever full names and the current numeric realm scope are preserved")
check(contact.professions[1].skillLineID == 185 and contact.professions[2].skillLineID == 197
    and contact.professions[2].rank == 150 and contact.professions[2].maxRank == 225,
    "Localized DataStore professions map to Postfix skill IDs, ranks and icons")
check(#M.BuildGroups(ns.db, ns.current, "allianz") == 0
    and #M.BuildGroups(ns.db, ns.current, "tan") == 0, "Other factions and the current sender remain excluded")
check(ns.Rules.Classify(contact, { itemID = 2589, classID = 7, subClassID = 5 }).id == "cloth",
    "Imported tailoring enables the same cloth suggestions and bag highlights as native scans")
check(contact.recipes[197].recipeIDs[2963] and not contact.recipes[197].recipeIDs[999],
    "Only DataStore recipes marked learned are exposed")
local entries = ns.RecipePackages.List(contact)
check(#entries == 1 and entries[1].recipe.name == "Leinenrobe"
    and not ns.RecipePackages.Plan(contact, entries[1], 1, 0),
    "Known recipe links are available, but missing ingredient quantities cannot create mail packages")
check(ns.Automation.SaveRule({ recipientKey = contact.key, groups = { cloth = true } }),
    "Automation rules can select DataStore-only recipients")
check(ns.db.characters[contact.key] == nil and tailor.skillLineID == nil and tailor.entries[1] == 10,
    "Reading DataStore neither alters its database nor creates permanent duplicate Postfix characters")
local nativeRecipe = { recipeID = 2963, name = "Nativer Scan", slots = {} }
ns.Model.SaveCharacter(ns.db, { name = contact.name, realm = contact.realm, realmID = 6939, faction = "Horde",
    professions = { { name = "Schneiderei", skillLineID = 197, rank = 160 } },
    recipes = { [197] = { complete = true, details = { [2963] = nativeRecipe } } } })
contact = M.FindContact(ns.db, ns.current, "Morgrim Sturmgräber")
check(#M.BuildGroups(ns.db, ns.current)[1].contacts == 2 and #contact.professions == 1
    and contact.professions[1].rank == 160 and contact.recipes[197].details[2963].name == "Nativer Scan",
    "Native Postfix scans win, prevent duplicate contacts, and do not resurrect an old DataStore profession")
local saved = ns.db.characters[contact.key]
saved.recipes = {}
contact = M.FindContact(ns.db, ns.current, contact.name)
check(contact.recipes[197].recipeIDs[2963] and next(saved.recipes) == nil,
    "DataStore fills missing recipe knowledge without mutating existing Postfix data")
DataStore.GetProfessions = function() error("module not ready") end
A.Invalidate()
check(#M.BuildGroups(ns.db, ns.current) > 0, "A not-yet-ready craft module does not hide characters or break recipient lists")
DataStore = nil
check(#M.BuildGroups(ns.db, ns.current)[1].contacts == 1,
    "Disabling DataStore removes external-only contacts while preserving native Postfix records")
print("Altoholic: " .. count .. " assertions passed")
