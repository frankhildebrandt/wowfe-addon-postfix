local ns = {}
assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
assert(loadfile("Postfix/Professions.lua"))("Postfix", ns)
local P, M = ns.Professions, ns.Model
local tests = 0
local function check(condition, message)
    tests = tests + 1
    assert(condition, message)
end

GetServerTime = function() return 123456 end
local firstName, surname = "Twink", "Silberwind"
local function nativeParts() return firstName, surname end
local function nativeFullName()
    if firstName then return firstName .. (surname and surname ~= "" and " " .. surname or "") end
end
UnitNameUnmodified, UnitName, UnitFullName = nativeParts, nativeParts, nativeParts
NameUtil = { GetUnmodifiedUnitFullName = nativeFullName }
GetUnitName = nativeFullName
UnitClass = function() return "Magier", "MAGE" end
UnitFactionGroup = function() return "Alliance" end
GetRealmName = function() return "Die Aldor" end
GetRealmID = function() return 93 end
GetProfessions = function() return nil, nil, nil, nil, 42, nil end
GetProfessionInfo = function(index)
    assert(index == 42, "Only populated profession index is read")
    return "Kochkunst", 133971, 75, 150, nil, nil, 185
end

local character = P.ReadCharacter()
check(character.name == "Twink Silberwind" and character.realm == "Die Aldor", "Read full Forever name and independent realm")
check(character.firstName == "Twink" and character.surname == "Silberwind", "Keep verified name components for old identity migration")
check(character.realmID == 93, "Read native realm ID separately from surname")
check(character.faction == "Alliance" and character.class == "MAGE", "Read faction and class token")
check(character.lastSeen == 123456, "Timestamp uses server clock")
check(#character.professions == 1 and character.professions[1].skillLineID == 185, "Profession list holes preserve secondary skills")
check(character.professions[1].rank == 75 and character.professions[1].maxRank == 150, "Read profession skill ranks")

local db = M.NewDatabase()
character.recipes = { [185] = { reagents = { [2672] = true }, recipeIDs = { [1] = true }, recipeCount = 1 } }
local saved = M.SaveCharacter(db, character)
GetProfessions = nil
local unreadable = P.ReadCharacter()
check(unreadable.professions == nil, "Unavailable profession API is distinct from no professions")
saved = M.SaveCharacter(db, unreadable)
check(saved.recipes[185].reagents[2672] and #saved.professions == 1, "Unreadable professions preserve cached recipe data")
GetProfessions = function() return nil, nil, nil, nil, nil, nil end
saved = M.SaveCharacter(db, P.ReadCharacter())
check(#saved.professions == 0 and next(saved.recipes) == nil, "Forgetting a profession invalidates cached recipes")
firstName, surname = nil, nil
check(P.ReadCharacter() == nil, "No player identity is handled before login")
firstName, surname = "Twink", "Silberwind"

local helperCalls, unitHelperCalls = 0, 0
NameUtil.GetUnmodifiedUnitFullName = function()
    helperCalls = helperCalls + 1
    return nativeFullName()
end
GetUnitName = function()
    unitHelperCalls = unitHelperCalls + 1
    return nativeFullName()
end
check(P.ReadCharacter().name == "Twink Silberwind" and helperCalls == 1 and unitHelperCalls == 0,
    "Prefer native unmodified full-name helper")
NameUtil.GetUnmodifiedUnitFullName = function() return nil end
check(P.ReadCharacter().name == "Twink Silberwind" and unitHelperCalls == 1,
    "GetUnitName supplies complete name when unmodified helper is unavailable")
NameUtil.GetUnmodifiedUnitFullName = function() error("Unready helper") end
check(P.ReadCharacter().name == "Twink Silberwind", "An unavailable full-name helper cannot abort character capture")
NameUtil, GetUnitName = nil, nil
check(P.ReadCharacter().name == "Twink Silberwind", "Join safe native tuple when full-name helpers are absent")
UnitNameUnmodified = nil
check(P.ReadCharacter().name == "Twink Silberwind", "UnitName fallback retains surname")
UnitName = nil
check(P.ReadCharacter().name == "Twink Silberwind", "UnitFullName fallback treats second return as surname")
UnitNameUnmodified, UnitName = nativeParts, nativeParts
surname = "Sturm-Gräber"
character = P.ReadCharacter()
check(character.name == "Twink Sturm-Gräber" and character.surname == "Sturm-Gräber",
    "Hyphenated surname remains part of native full name")
surname = ""
character = P.ReadCharacter()
check(character.name == "Twink" and character.firstName == "Twink" and character.surname == nil,
    "No-surname identity never appends the realm as surname")
firstName, surname = "Twink Silberwind", "Silberwind"
check(P.ReadCharacter().name == "Twink Silberwind", "Already complete first tuple result does not duplicate surname")
surname = nil
character = P.ReadCharacter()
check(character.name == "Twink Silberwind" and character.firstName == "Twink" and character.surname == "Silberwind",
    "Already complete single result yields verified full-name components")
firstName, surname = "Twink", "Silberwind"
NameUtil = { GetUnmodifiedUnitFullName = function() return "|cff00ff00Twink Silberwind|r" end }
GetUnitName = function() return "Twink Silberwind-DieAldor" end
check(P.ReadCharacter().name == "Twink Silberwind", "Corrupted or realm-decorated display helper cannot contaminate saved native name")
Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = "·" } }
check(P.ReadCharacter().name == "Twink·Silberwind", "Tuple fallback uses native surname separator constant")
Constants, NameUtil, GetUnitName = nil, nil, nil
local secret = {}
issecretvalue = function(value) return value == secret end
surname = secret
check(P.ReadCharacter() == nil, "Secret surname is rejected before comparison or concatenation")
firstName, surname = secret, "Silberwind"
check(P.ReadCharacter() == nil, "Secret first name is never saved")
firstName = "Twink"
GetRealmName = function() return secret end
check(P.ReadCharacter().realm == "93", "Secret realm label is omitted while readable native scope ID is preserved")
GetRealmName = function() return "Die Aldor" end
NameUtil = { GetUnmodifiedUnitFullName = function() return secret end }
GetUnitName = nativeFullName
check(P.ReadCharacter().name == "Twink Silberwind", "Secret helper result falls back to readable native identity")
GetRealmID = function() return secret end
check(P.ReadCharacter().realmID == nil, "Secret optional realm ID is omitted")
UnitFactionGroup = function() return secret end
check(P.ReadCharacter() == nil, "Secret faction is not persisted")
UnitFactionGroup = function() return "Alliance" end
UnitClass = function() return "Magier", secret end
check(P.ReadCharacter() == nil, "Secret class token is not persisted")
UnitClass = function() return "Magier", "MAGE" end
issecretvalue, NameUtil, GetUnitName = nil, nil, nil
GetRealmID = function() return 93 end
GetRealmName = function() return "" end
character = P.ReadCharacter()
check(character.realm == "93" and character.realmID == 93,
    "Empty realm label retains authoritative numeric Forever scope")
GetNormalizedRealmName = function() return "DieAldor" end
check(P.ReadCharacter().realm == "DieAldor", "Normalized realm label precedes numeric display fallback")
GetRealmName = nil
check(P.ReadCharacter().realm == "DieAldor", "Normalized realm API works without display realm API")
GetNormalizedRealmName = nil
GetRealmName = function() return "Die Aldor" end
GetRealmID = nil
check(P.ReadCharacter().realmID == nil, "Optional realm-ID API can be absent")
GetRealmName = function() return "" end
check(P.ReadCharacter() == nil, "Missing both realm label and numeric scope cannot create an identity")
-- Forever build 71139 returns an empty realm label and no realm ID at login.
UnitGUID = function(unit) return unit == "player" and "Player-6939-02A4A45B" or nil end
character = P.ReadCharacter()
check(character and character.realmID == 6939 and character.realm == "6939",
    "Player GUID supplies the numeric scope when the realm APIs are empty")
GetRealmID = function() return 0 end
check(P.ReadCharacter().realmID == 6939, "Invalid realm ID falls back to the player GUID")
GetRealmID = function() return "6939" end
check(P.ReadCharacter().realmID == 6939, "Numeric realm ID strings are accepted")
GetRealmID = nil
UnitGUID = function() return "Creature-0-1-2-3-4-5" end
check(P.ReadCharacter() == nil, "Only player GUIDs can supply a realm ID")
UnitGUID = function() return secret end
issecretvalue = function(value) return value == secret end
check(P.ReadCharacter() == nil, "Secret GUIDs are never parsed")
issecretvalue, UnitGUID = nil, nil
GetRealmName = nil
check(P.ReadCharacter() == nil, "Missing realm API cannot substitute surname as realm")
GetRealmName = function() return "Die Aldor" end
firstName = ""
check(P.ReadCharacter() == nil, "Empty unready character name is not saved")
firstName, surname = "Twink", "Silberwind"
GetRealmID = function() return 93 end

local function newCharacter()
    return {
        name = "Twink", realm = "Die Aldor", faction = "Alliance",
        professions = { { skillLineID = 171, name = "Alchemie", rank = 75, maxRank = 150 } },
    }
end

local info, schematics, recipeIDs
local function resetAPI()
    info = {
        [10] = { learned = true, relativeDifficulty = 1 },
        [11] = { learned = false },
        [12] = { learned = true, disabled = true },
        [13] = { learned = true },
    }
    schematics = {
        [10] = { reagentSlotSchematics = {
            { reagents = { { itemID = 2447 }, { itemID = 2448 } } },
            { reagents = { { currencyID = 99 }, { itemID = 0 }, { itemID = -1 } } },
            { slotInfo = { requiredSkillRank = 100 }, reagents = { { itemID = 9999 } } },
            { slotInfo = { requiredSkillRank = 75 }, reagents = { { itemID = 765 } } },
        } },
        [11] = { reagentSlotSchematics = { { reagents = { { itemID = 1111 } } } } },
        [12] = { reagentSlotSchematics = { { reagents = { { itemID = 2222 } } } } },
        [13] = { reagentSlotSchematics = { { reagents = { { itemID = 3355 } } } } },
    }
    recipeIDs = { 10, 11, 12 }
    C_TradeSkillUI = {
        GetBaseProfessionInfo = function() return { professionID = 171 } end,
        IsTradeSkillReady = function() return true end,
        IsDataSourceChanging = function() return false end,
        GetAllRecipeIDs = function() return recipeIDs end,
        GetFilteredRecipeIDs = function() return recipeIDs end,
        GetRecipeInfo = function(id) return info[id] end,
        GetRecipeSchematic = function(id, isRecraft)
            assert(isRecraft == false, "Scan ordinary crafting recipes")
            return schematics[id]
        end,
    }
end

resetAPI()
character = newCharacter()
check(P.Scan(character), "Own loaded profession scans successfully")
local snapshot = character.recipes[171]
check(snapshot.recipeCount == 1 and snapshot.recipeIDs[10], "Only learned enabled recipes count")
check(not snapshot.recipeIDs[11] and not snapshot.recipeIDs[12], "Unlearned and disabled recipes ignored")
check(snapshot.reagents[2447] and snapshot.reagents[2448], "All quality alternatives are materials")
check(snapshot.reagents[765] and not snapshot.reagents[9999], "Reagent slots respect skill requirement")
check(not snapshot.reagents[1111] and not snapshot.reagents[2222], "Unusable recipe reagents excluded")
check(not snapshot.reagents[0] and not snapshot.reagents[-1] and not snapshot.reagents[99], "Currency and invalid item IDs ignored")
check(snapshot.complete and snapshot.scannedAt == 123456, "Full scan carries completeness and timestamp")
check(snapshot.details[10].difficulty == 1, "Native skill-up colour is stored for leveling decisions")
info[10].relativeDifficulty = 7
character = newCharacter()
assert(P.Scan(character))
check(character.recipes[171].details[10].difficulty == nil, "Unknown difficulty values are not stored")
info[10].relativeDifficulty = 1

for _, predicate in ipairs({ "IsTradeSkillLinked", "IsTradeSkillGuild", "IsTradeSkillGuildMember", "IsNPCCrafting" }) do
    resetAPI()
    C_TradeSkillUI[predicate] = function() return true end
    character = newCharacter()
    check(not P.Scan(character) and character.recipes == nil, "Reject foreign source: " .. predicate)
end

resetAPI()
C_TradeSkillUI.IsTradeSkillReady = function() return false end
check(not P.Scan(newCharacter()), "Wait for trade skill data readiness")
resetAPI()
C_TradeSkillUI.IsDataSourceChanging = function() return true end
check(not P.Scan(newCharacter()), "Wait for data source change")
resetAPI()
C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionID = 197 } end
check(not P.Scan(newCharacter()), "Opened profession must match own saved base profession")
resetAPI()
C_TradeSkillUI.GetBaseProfessionInfo = function() return nil end
check(not P.Scan(newCharacter()), "No opened profession is handled")

resetAPI()
character = newCharacter()
assert(P.Scan(character))
local previous = character.recipes[171]
recipeIDs = {}
check(not P.Scan(character) and character.recipes[171] == previous, "Empty recipe result preserves previous snapshot")
recipeIDs = { 999 }
check(not P.Scan(character) and character.recipes[171] == previous, "No readable recipe preserves previous snapshot")
recipeIDs = { 13, 999 }
check(P.Scan(character), "Partly readable recipe list can add known materials")
snapshot = character.recipes[171]
check(not snapshot.complete and snapshot.reagents[2447] and snapshot.reagents[3355], "Partial scan merges old and newly read materials")
check(snapshot.recipeIDs[10] and snapshot.recipeIDs[13] and snapshot.recipeCount == 2, "Partial scan merges recipe IDs without double-counting")

resetAPI()
character = newCharacter()
assert(P.Scan(character))
previous = character.recipes[171]
recipeIDs = { 10 }
schematics[10] = nil
check(not P.Scan(character) and character.recipes[171] == previous, "Missing schematic preserves previous snapshot")
recipeIDs = { 10, 13 }
check(P.Scan(character) and not character.recipes[171].complete, "One missing schematic marks scan incomplete")
check(character.recipes[171].reagents[2447] and character.recipes[171].reagents[3355], "Missing schematic cannot erase previously scanned materials")

resetAPI()
character = newCharacter()
assert(P.Scan(character))
C_TradeSkillUI.GetAllRecipeIDs = nil
recipeIDs = { 13 }
check(P.Scan(character), "Filtered recipe API supports clients without GetAllRecipeIDs")
snapshot = character.recipes[171]
check(not snapshot.complete and snapshot.reagents[2447] and snapshot.reagents[3355], "Filtered scan preserves materials hidden by filters")
check(snapshot.recipeCount == 2, "Filtered scan counts union of learned recipe IDs")
assert(P.Scan(character))
check(character.recipes[171].recipeCount == 2, "Repeated filtered scans never inflate recipe count")
C_TradeSkillUI.GetAllRecipeIDs = function() return recipeIDs end
check(P.Scan(character), "Full rescan after filter is available")
snapshot = character.recipes[171]
check(snapshot.complete and not snapshot.reagents[2447] and snapshot.reagents[3355], "Complete rescan drops obsolete materials")
check(snapshot.recipeCount == 1 and snapshot.recipeIDs[13] and not snapshot.recipeIDs[10], "Complete rescan drops obsolete recipe IDs")

resetAPI()
C_TradeSkillUI.GetRecipeSchematic = nil
check(not P.Scan(newCharacter()), "Missing modern profession API is reported")
C_TradeSkillUI = nil
check(not P.Scan(newCharacter()), "No profession API is reported")
check(not P.Scan(nil), "No current character is handled")

resetAPI()
character = newCharacter()
info[10].name = "Heiltrank"
C_TradeSkillUI.GetRecipeLink = function(id) return "|cffffd100|Henchant:" .. id .. "|h[Heiltrank]|h|r" end
schematics[10] = { reagentSlotSchematics = {
    { reagentType = 0, quantityRequired = 2, reagents = { { itemID = 2447 }, { itemID = 2448 } } },
    { reagentType = 1, quantityRequired = 1, reagents = { { itemID = 999 } } },
} }
assert(P.Scan(character))
local detail = character.recipes[171].details[10]
check(detail.name == "Heiltrank" and detail.slots[1].quantity == 2, "Recipe name and exact amounts persist")
check(detail.link == C_TradeSkillUI.GetRecipeLink(10), "Original recipe hyperlink persists for use on other characters")
check(#detail.slots == 1 and #detail.slots[1].alternatives == 2 and not detail.unavailable, "Optional reagents excluded, alternatives preserved")
C_TradeSkillUI.GetAllRecipeIDs = nil
recipeIDs = { 13 }
assert(P.Scan(character))
check(character.recipes[171].details[10].name == "Heiltrank", "Partial scan preserves previous detailed recipes")
C_TradeSkillUI.GetAllRecipeIDs = function() return recipeIDs end
assert(P.Scan(character))
check(not character.recipes[171].details[10], "Complete scan removes obsolete detailed recipes")
check(character.recipes[171].details[13].unavailable, "Unknown quantities cannot be packed")

print("Professions: " .. tests .. " assertions passed")
