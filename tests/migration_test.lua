local ns = {}
assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
local M = ns.Model
local tests = 0
local function check(condition, message)
    tests = tests + 1
    assert(condition, message)
end
local alchemy = { skillLineID = 171, name = "Alchemie", rank = 75, maxRank = 150 }
local tailoring = { skillLineID = 197, name = "Schneiderei", rank = 100, maxRank = 150 }
local legacyAlvaKey = "silberschein:alva"
local legacyBorinKey = "sturmfall:borin"
local legacyAlva = {
    name = "Alva", realm = "Silberschein", key = legacyAlvaKey, faction = "Horde",
    professions = { alchemy, tailoring },
    recipes = {
        [171] = { reagents = { [2447] = true }, recipeIDs = { [10] = true }, recipeCount = 1, scannedAt = 100 },
        [197] = { reagents = { [2592] = true }, recipeIDs = { [20] = true }, recipeCount = 1, scannedAt = 100 },
    },
}
local legacyBorin = {
    name = "Borin", realm = "Sturmfall", key = legacyBorinKey, faction = "Horde",
    professions = { tailoring },
    recipes = { [197] = { reagents = { [2589] = true }, recipeIDs = { [30] = true }, recipeCount = 1, scannedAt = 50 } },
}
local db = M.NewDatabase({
    version = 1,
    characters = { [legacyAlvaKey] = legacyAlva, [legacyBorinKey] = legacyBorin },
    socials = {
        [legacyAlvaKey] = {
            friends = { { name = "Ein Freund", realm = "Silberschein", gameFriend = true } },
            guild = { { name = "Borin Sturmfall", realm = "Silberschein", faction = "Horde" } },
        },
    },
})
local alva = {
    name = "Alva Silberschein", firstName = "Alva", surname = "Silberschein",
    realm = "Ruleset", realmID = 93, faction = "Horde", class = "MAGE", lastSeen = 200,
    professions = { alchemy, tailoring },
}
local borin = {
    name = "Borin Sturmfall", firstName = "Borin", surname = "Sturmfall",
    realm = "Ruleset", realmID = 93, faction = "Horde", professions = { tailoring },
}
check(db.version == 1 and db.hasLegacyIdentities, "Existing v1 schema is detected and preserved for verified migration")
check(#M.BuildGroups(db, alva, "") == 0, "Corrupt unresolved first-name/surname records are not mail recipients")
check(not M.MigrateCharacter(db, { name = "Alva Silberschein", realm = "Ruleset", realmID = 93 }), "A full display name alone cannot authorize legacy migration")
check(not M.MigrateCharacter(db, { name = "Wrong Name", firstName = "Alva", surname = "Silberschein", realmID = 93 }), "Inconsistent authoritative identity is rejected")
check(not M.MigrateCharacter(db, { name = "Alva Silberschein", firstName = "Alva", surname = "Silberschein" }), "Missing verified realm scope is rejected")
check(M.MigrateCharacter(db, alva), "Verified current character migrates from the actual v1 bug shape")
local alvaKey = M.CharacterKey(alva.name, alva.realm, alva.realmID)
local saved = M.SaveCharacter(db, alva)
check(saved.name == "Alva Silberschein" and saved.realmID == 93 and saved.identityVersion == 2, "Migrated current identity is canonical")
check(#M.MatchItem(saved, 2447) == 1 and #M.MatchItem(saved, 2592) == 1, "Migration preserves every active profession's recipe materials")
check(saved.recipes[171].recipeIDs[10] and saved.recipes[171].scannedAt == 100, "Migration preserves recipe metadata")
check(db.characters[legacyAlvaKey] == nil and db.socials[legacyAlvaKey] == nil, "Corrupt active owner keys are removed")
check(db.legacyCharacters[legacyAlvaKey].name == "Alva" and db.legacyCharacters[legacyAlvaKey].recipes[171].reagents[2447], "Original v1 character is backed up")
check(db.legacySocials[legacyAlvaKey].guild[1].realm == "Silberschein", "Original social snapshot is backed up before repair")
local friends = db.socials[alvaKey].friends
local guild = db.socials[alvaKey].guild
check(friends[1].name == "Ein Freund" and friends[1].realm == "Ruleset" and friends[1].realmID == 93, "Social owner migration repairs corrupted fallback realm without editing full names")
check(guild[1].name == "Borin Sturmfall" and guild[1].realmID == 93, "Guild full names survive social migration")
check(db.characters[legacyBorinKey] == legacyBorin and db.version == 1, "Unverified other characters remain untouched until login")
check(not M.MigrateCharacter(db, alva), "Character migration is idempotent")
saved.recipes[171].reagents[2447] = nil
check(db.legacyCharacters[legacyAlvaKey].recipes[171].reagents[2447], "Backup recipe tables do not alias active records")
check(M.MigrateCharacter(db, borin), "Second character migrates after authoritative login")
local savedBorin = M.SaveCharacter(db, borin)
check(#M.MatchItem(savedBorin, 2589) == 1, "Second character retains its own distinct materials")
check(db.version == 2 and not db.hasLegacyIdentities, "Identity upgrade completes once every legacy character is resolved")
local groups = M.BuildGroups(db, savedBorin, "")
check(#groups == 1 and groups[1].contacts[1].key == alvaKey, "Different surnames no longer hide verified Twinks")
check(M.FindContact(db, savedBorin, "Alva Silberschein").mailName == "Alva Silberschein", "Migrated character is addressed with complete name")

local collision = M.NewDatabase({ version = 1, characters = { [legacyAlvaKey] = legacyAlva } })
local correct = M.SaveCharacter(collision, {
    name = alva.name, realm = alva.realm, realmID = alva.realmID, faction = "Horde", professions = { alchemy, tailoring },
    recipes = { [171] = { reagents = { [765] = true }, recipeIDs = { [99] = true }, recipeCount = 1, scannedAt = 300 } },
})
M.SaveSocial(collision, correct.key, "friends", { { name = "Aktueller Freund" }, { name = "Ein Freund" } })
collision.socials[legacyAlvaKey] = { friends = { { name = "Ein Freund", realm = "Silberschein" }, { name = "Alter Freund", realm = "Silberschein" } } }
check(M.MigrateCharacter(collision, alva), "Migration can merge with an existing canonical record")
correct = collision.characters[alvaKey]
check(correct.recipes[171].reagents[765] and not correct.recipes[171].reagents[2447], "Newer correct recipe snapshot wins without stale reagent union")
check(correct.recipes[197].reagents[2592], "Missing profession snapshot is recovered from legacy data")
check(#collision.socials[alvaKey].friends == 3, "Canonical and migrated social snapshots merge with deduplication")

local forgotten = M.NewDatabase({ version = 1, characters = { [legacyAlvaKey] = legacyAlva } })
local changed = {
    name = alva.name, firstName = alva.firstName, surname = alva.surname,
    realm = alva.realm, realmID = alva.realmID, faction = "Horde", professions = { alchemy },
}
check(M.MigrateCharacter(forgotten, changed), "Verified identity migrates even after profession changes")
check(forgotten.characters[alvaKey].recipes[197] == nil and forgotten.legacyCharacters[legacyAlvaKey].recipes[197], "Forgotten professions stay in backup and cannot re-enter active matching")

print("Migration: " .. tests .. " assertions passed")
