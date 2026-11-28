local ns = {}
assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
local M = ns.Model
local tests = 0
local function check(condition, message)
    tests = tests + 1
    assert(condition, message)
end
local player = { name = "Sender", realm = "Die Aldor", faction = "Alliance" }
local db = M.NewDatabase()
check(db.version == 2, "Fresh database uses corrected identity schema")
local sender = { key = "93:sender" }
check(M.GetMailSettings(db, sender).preselectMaterials == false, "Mail preselection defaults to off")
M.GetMailSettings(db, sender).preselectMaterials = true
db = M.NewDatabase(db)
check(M.GetMailSettings(db, sender).preselectMaterials == true, "Mail preferences survive database reload")
check(M.GetMailSettings(db, { key = "93:other" }).preselectMaterials == false,
    "Mail preferences belong to each sender")
M.GetMailSettings(db, sender).preselectMaterials = false
check(M.GetMailSettings(M.NewDatabase(db), sender).preselectMaterials == false,
    "Explicitly disabled mail preselection survives reload")
local alchemy = { skillLineID = 171, name = "Alchemie", rank = 75, maxRank = 150 }
local tailoring = { skillLineID = 197, name = "Schneiderei", rank = 120, maxRank = 150 }
local own = M.SaveCharacter(db, {
    name = "Äpfel", realm = "Die Aldor", faction = "Alliance", professions = {alchemy, tailoring},
    recipes = {
        [171] = { reagents = { [2447] = true }, recipeCount = 2 },
        [197] = { reagents = { [2592] = true }, recipeCount = 1 },
    },
})
check(M.CharacterKey("ÄPFEL", "Die-Aldor") == own.key, "German uppercase and normalized realm")
check(M.CharacterKey("Apfel", "Die Aldor") ~= own.key, "Accented names retain separate identities")
check(#M.MatchItem(own, 2447) == 1 and M.MatchItem(own, 2447)[1] == "Alchemie", "Known reagent")
check(#M.MatchItem(own, 999999) == 0, "Unknown reagent")
check(M.HasRecipeData(own), "Scanned professions detected")
check(M.DescribeProfessions(own) == "Alchemie 75/150 · Schneiderei 120/150", "Profession text")
check(M.DisplayText("|cffffffffFoo|r") == "||cffffffffFoo||r", "Escape untrusted WoW markup")
alchemy.rank = 80
check(own.professions[1].rank == 75, "Saved records do not alias live scan tables")
local saved = M.SaveCharacter(db, {
    name = "Äpfel", realm = "Die Aldor", faction = "Alliance", professions = {alchemy},
})
check(#M.MatchItem(saved, 2447) == 1, "Preserve active profession recipes on login")
check(saved.recipes[197] == nil and #M.MatchItem(saved, 2592) == 0, "Purge unlearned professions")
saved = M.SaveCharacter(db, {
    name = "Äpfel", realm = "Die Aldor", faction = "Alliance", professions = {alchemy},
    recipes = { [171] = { reagents = {}, recipeCount = 0 } },
})
check(M.HasRecipeData(saved) and #M.MatchItem(saved, 2447) == 0, "Empty scan replaces stale materials")
saved = M.SaveCharacter(db, {
    name = "Äpfel", realm = "Die Aldor", faction = "Alliance", professions = {alchemy},
    recipes = { ["171"] = { reagents = { ["2447"] = true }, recipeCount = 1 } },
})
check(#M.MatchItem(saved, "2447") == 1, "Serialized numeric keys supported")
local unchanged = M.SaveCharacter(db, {
    name = "Äpfel", realm = "Die Aldor", faction = "Alliance",
})
check(#unchanged.professions == 1 and #M.MatchItem(unchanged, 2447) == 1, "Unavailable profession API does not erase snapshots")
M.SaveCharacter(db, player)
M.SaveCharacter(db, { name = "Elsewhere", realm = "Other", faction = "Alliance" })
M.SaveCharacter(db, { name = "Enemy", realm = "Die Aldor", faction = "Horde" })
M.SaveCharacter(db, { name = "Unscanned", realm = "Die Aldor", faction = "Alliance", professions = {tailoring} })
local ownerKey = M.CharacterKey(player.name, player.realm)
M.SaveSocial(db, ownerKey, "friends", {
    { name = "Äpfel" }, { name = "Friend" }, { name = "Friend", realm = "Die-Aldor" },
    { name = "Far", realm = "Other" }, { name = "EnemyFriend", faction = "Horde" }, { name = "Sender" },
})
M.SaveSocial(db, ownerKey, "guild", { { name = "Friend" }, { name = "Guildie" }, { name = "Äpfel" } })
local groups = M.BuildGroups(db, player, "")
check(#groups == 3, "All nonempty groups")
check(groups[1].id == "own" and groups[2].id == "friends" and groups[3].id == "guild", "Group priority")
check(#groups[1].contacts == 2, "Exclude self, other realm and faction")
check(#groups[2].contacts == 1 and groups[2].contacts[1].name == "Friend", "Friends deduplicate and respect scope")
check(#groups[3].contacts == 1 and groups[3].contacts[1].name == "Guildie", "Cross-group deduplication")
check(groups[1].contacts[1].name == "Äpfel", "Alphabetical sorting")
check(groups[1].contacts[1].mailName == "Äpfel", "Same-realm mail recipient")
check(M.FindContact(db, player, "  ÄPFEL  ").key == saved.key, "Exact case-insensitive full recipient")
check(M.FindContact(db, player, "Äpf") == nil, "Partial names are never selected implicitly")
check(M.FindContact(db, player, "Äpfel-Other") == nil, "Other realm cannot resolve locally")
groups = M.BuildGroups(db, player, "ALCHEMIE")
check(#groups == 1 and groups[1].contacts[1].name == "Äpfel", "Search profession names")
groups = M.BuildGroups(db, player, "APF")
check(#groups == 1 and groups[1].contacts[1].name == "Äpfel", "Accent-insensitive typeahead")
check(#M.BuildGroups(db, player, "[no match]") == 0, "Search is literal and hides empty groups")
check(not M.HasRecipeData(M.FindContact(db, player, "Unscanned")), "Unknown recipe data remains distinct")
M.SaveSocial(db, ownerKey, "guild", {})
check(#M.BuildGroups(db, player, "Guildie") == 0, "Roster replacement removes former guild members")
local restored = M.NewDatabase(db)
check(restored == db and restored.characters[saved.key] ~= nil, "Saved variables persist")

local forever = M.NewDatabase()
local alva = M.SaveCharacter(forever, {
    name = "Alva Silberschein", firstName = "Alva", surname = "Silberschein",
    realm = "Ruleset", realmID = 93, faction = "Horde", professions = { alchemy },
})
local borin = M.SaveCharacter(forever, {
    name = "Borin Sturmfall", firstName = "Borin", surname = "Sturmfall",
    realm = "Other display label", realmID = 93, faction = "Horde", professions = { tailoring },
})
M.SaveCharacter(forever, { name = "Alva Sonnenfels", realm = "Ruleset", realmID = 93, faction = "Horde" })
M.SaveCharacter(forever, { name = "Elsewhere Character", realm = "Ruleset", realmID = 94, faction = "Horde" })
check(alva.identityVersion == 2 and alva.key == "93:alva silberschein", "Full name and stable numeric realm identify own character")
check(M.CharacterKey("Borin Sturmfall", "Arbitrary label", 93) == borin.key, "Numeric scope takes precedence over display realm name")
check(M.CharacterKey("Nelia-Sonnenfels", "Ruleset", 93) == "93:nelia-sonnenfels", "A hyphenated surname stays part of the character name")
check(M.CharacterKey("Nelia-Ruleset", "Ruleset", 93) == "93:nelia-ruleset", "Names stay literal even when their surname matches the realm label")
check(M.CharacterKey("Nelia-Sonnenfels", "Ruleset", 93) ~= M.CharacterKey("Nelia", "Sonnenfels", 93), "Hyphenated full names never collapse into first names")
groups = M.BuildGroups(forever, alva, "")
check(#groups == 1 and #groups[1].contacts == 2, "Twinks with different surnames share the authoritative realm scope")
check(M.FindContact(forever, alva, "Borin Sturmfall").mailName == "Borin Sturmfall", "Mail recipient retains first and surname")
check(M.FindContact(forever, alva, "Alva Sonnenfels") ~= nil, "Same first names with different surnames remain separate")
check(M.FindContact(forever, alva, "Borin") == nil, "First name alone cannot select another full character")
check(M.FindContact(forever, alva, "Elsewhere Character") == nil, "Numeric realm IDs prevent namesake scope collisions")
groups = M.BuildGroups(forever, alva, "STURMFALL")
check(#groups == 1 and groups[1].contacts[1].key == borin.key, "Typeahead searches German surnames")
M.SaveSocial(forever, alva.key, "friends", { { name = "Borin Sturmfall" }, { name = "Offline Freund" } })
M.SaveSocial(forever, alva.key, "guild", { { name = "Offline Freund" }, { name = "Gilden Freund" } })
check(forever.socials[alva.key].friends[1].realmID == 93 and forever.socials[alva.key].friends[1].realm == alva.realm,
    "Unscoped social contacts inherit the actual owner's realm fields")
groups = M.BuildGroups(forever, alva, "")
check(#groups == 3 and #groups[2].contacts == 1 and #groups[3].contacts == 1, "Full-name contacts deduplicate with own characters under numeric scope")
for index = 1, 7 do M.RecordRecentRecipient(forever, alva, "Empfänger " .. index) end
local recent = M.GetRecentRecipients(forever, alva)
check(#recent == 5 and recent[1].name == "Empfänger 7" and recent[5].name == "Empfänger 3", "History retains only five newest distinct recipients")
M.RecordRecentRecipient(forever, alva, "EMPFÄNGER 5")
recent = M.GetRecentRecipients(forever, alva)
check(#recent == 5 and recent[1].name == "EMPFÄNGER 5" and recent[2].name == "Empfänger 7", "Repeated recipient moves to the front without duplicates")
check(M.FindContact(forever, alva, "Empfänger 5").mailName == "EMPFÄNGER 5", "Unknown history recipient resolves as a selectable full address")
check(#M.GetRecentRecipients(forever, borin) == 0, "History belongs to each sender")
recent[1].name = "Changed copy"
check(M.GetRecentRecipients(forever, alva)[1].name == "EMPFÄNGER 5", "Returned history does not mutate persisted records")
check(#M.GetRecentRecipients(M.NewDatabase(forever), alva) == 5, "History survives database initialization")
M.RecordRecentRecipient(forever, alva, alva.name)
M.RecordRecentRecipient(forever, alva, "|Hfake|h")
check(M.GetRecentRecipients(forever, alva)[1].name == "EMPFÄNGER 5", "Self and invalid names cannot replace recent recipients")
forever.characters[borin.key].professions = { { skillLineID = 197, name = "Schneiderei", rank = 40, maxRank = 75 } }
M.RecordRecentRecipient(forever, alva, "borin sturmfall")
recent = M.GetRecentRecipients(forever, alva)
check(recent[1].name == "Borin Sturmfall" and recent[1].professions[1].name == "Schneiderei" and recent[1].own,
    "Known recent recipients show their stored professions and own-character flag")
local stored = M.GetMailSettings(forever, alva).recentRecipients[1]
check(stored.professions == nil and stored.recipes == nil, "History persists only the address, never contact snapshots")
check(M.BuildGroups(forever, alva, "")[2].contacts[1].own == nil, "Friends are not marked as own characters")
print("Model: " .. tests .. " assertions passed")
