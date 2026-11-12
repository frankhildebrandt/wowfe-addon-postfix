-- Regression: Forever's second UnitName result is a surname, not a realm.
-- Run real Model/Professions/Core across distinct logins sharing SavedVariables.
local checks = 0
local function check(condition, message)
    checks = checks + 1
    assert(condition, message)
end

local alchemy = { skillLineID = 171, name = "Alchemie", rank = 75, maxRank = 150 }
local tailoring = { skillLineID = 197, name = "Schneiderei", rank = 90, maxRank = 150 }
local sharedDB = {
    version = 1,
    characters = {
        ["silberschein:alva"] = {
            key = "silberschein:alva", name = "Alva", realm = "Silberschein",
            faction = "Alliance", class = "MAGE", professions = { alchemy },
            recipes = { [171] = {
                reagents = { [2447] = true, [765] = true },
                recipeIDs = { [2330] = true, [2329] = true },
                recipeCount = 2, scannedAt = 6400, complete = true,
            } },
        },
        ["sturmfall:borin"] = {
            key = "sturmfall:borin", name = "Borin", realm = "Sturmfall",
            faction = "Alliance", class = "PRIEST", professions = { tailoring },
            recipes = { [197] = {
                reagents = { [2996] = true }, recipeIDs = { [2963] = true },
                recipeCount = 1, scannedAt = 6500, complete = false,
            } },
        },
    },
    socials = {
        ["silberschein:alva"] = {
            friends = { { name = "Kara Funkenflug", realm = "Silberschein", gameFriend = true } },
            guild = { { name = "Borin Sturmfall", realm = "Silberschein" } },
        },
        ["sturmfall:borin"] = {
            friends = { { name = "Lio Morgenrot", realm = "Sturmfall", gameFriend = true } },
            guild = { { name = "Alva Silberschein", realm = "Sturmfall" } },
        },
    },
}

local guildNames = { "Alva Silberschein", "Borin Sturmfall", "Gildenfreund Silberhand" }

local function session(firstName, surname, realmLabel, profession, isReload)
    local ns = {}
    local state = {
        loggedIn = isReload or false, skillsReady = isReload or false,
        callbacks = {}, registered = {}, bagRefreshes = 0, bagInitializations = 0,
        uiInitializations = 0, activeHighlights = false, messages = {},
    }
    -- Each addon login gets fresh module locals/globals; only the DB survives.
    local env = setmetatable({}, { __index = _G })
    env._G = env
    env.PostfixDB = sharedDB
    env.Constants = { CharacterNameSeparatorConsts = { CHARACTERNAME_SURNAME_SEPARATOR = " " } }
    env.UnitNameUnmodified = function(unit) assert(unit == "player"); return firstName, surname end
    env.UnitName = env.UnitNameUnmodified
    env.UnitFullName = env.UnitNameUnmodified
    env.GetUnitName = function(unit) assert(unit == "player"); return firstName .. " " .. surname end
    env.NameUtil = { GetUnmodifiedUnitFullName = env.GetUnitName }
    env.GetRealmName = function() return realmLabel end
    env.GetRealmID = function() return 93 end
    env.GetServerTime = function() return 9000 end
    env.UnitClass = function() return "Magier", "MAGE" end
    env.UnitFactionGroup = function() return "Alliance" end
    env.IsLoggedIn = function() return state.loggedIn end
    env.InCombatLockdown = function() return false end
    env.GetBuildInfo = function() return "1.60.1", "70790", "Nov 2026", 16001 end
    env.GetProfessions = function() if state.skillsReady then return 7 end end
    env.GetProfessionInfo = function(index)
        assert(index == 7)
        return profession.name, 136240, profession.rank, profession.maxRank, nil, nil, profession.skillLineID
    end
    env.DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) state.messages[#state.messages + 1] = text end }
    env.SlashCmdList = {}
    env.C_Timer = { After = function(_, callback) state.callbacks[#state.callbacks + 1] = callback end }
    env.C_FriendList = {
        GetNumFriends = function() return 0 end,
        GetFriendInfoByIndex = function() error("No loaded friends in this session") end,
        ShowFriends = function() end,
    }
    env.BNConnected = function() return false end
    env.IsInGuild = function() return true end
    env.C_GuildInfo = { GuildRoster = function() end }
    env.C_Club = {
        GetGuildClubId = function() return 501 end,
        AreMembersReady = function() return true end,
        GetClubMembers = function() return { 1, 2, 3 } end,
        GetMemberInfo = function(_, id) return { name = guildNames[id] } end,
    }
    env.SendMailFrame = { IsShown = function() return true end }
    env.SendMailNameEditBox = {
        text = "",
        GetText = function(self) return self.text end,
        SetText = function(self, value) self.text = value end,
    }
    ns.Bags = {
        Initialize = function() state.bagInitializations = state.bagInitializations + 1 end,
        Refresh = function()
            state.bagRefreshes = state.bagRefreshes + 1
            state.activeHighlights = ns.mailOpen and ns.selected ~= nil or false
        end,
        Clear = function() state.activeHighlights = false end,
    }
    ns.MailUI = {
        Initialize = function() state.uiInitializations = state.uiInitializations + 1 end,
        Refresh = function() end,
        Close = function() end,
        SetStatus = function(text) state.status = text end,
    }
    env.CreateFrame = function(kind)
        assert(kind == "Frame", "Only the Core event frame is needed")
        return {
            RegisterEvent = function(_, event) state.registered[event] = true end,
            SetScript = function(_, kind, callback)
                assert(kind == "OnEvent")
                state.handler = callback
            end,
        }
    end
    for _, path in ipairs({ "Postfix/Model.lua", "Postfix/Professions.lua", "Postfix/Core.lua" }) do
        local chunk = assert(loadfile(path))
        setfenv(chunk, env)
        chunk("Postfix", ns)
    end
    local result = { ns = ns, state = state, env = env }
    function result.fire(event, arg) state.handler(nil, event, arg) end
    function result.flush()
        local rounds = 0
        while #state.callbacks > 0 do
            rounds = rounds + 1
            assert(rounds < 10, "Deferred callbacks must settle")
            local callbacks = state.callbacks
            state.callbacks = {}
            for _, callback in ipairs(callbacks) do callback() end
        end
    end
    function result.login()
        state.loggedIn, state.skillsReady = true, true
        result.fire("PLAYER_LOGIN")
        result.fire("PLAYER_ENTERING_WORLD")
        result.flush()
    end
    return result
end

local function namedContacts(groups, name)
    local count, groupID, found = 0, nil, nil
    for _, group in ipairs(groups) do
        for _, contact in ipairs(group.contacts) do
            if contact.name == name then count, groupID, found = count + 1, group.id, contact end
        end
    end
    return count, groupID, found
end

local function verifyAlchemy(snapshot)
    check(snapshot and snapshot.reagents[2447] and snapshot.reagents[765], "migration preserves all Alva reagent IDs")
    check(snapshot.recipeIDs[2330] and snapshot.recipeIDs[2329] and snapshot.recipeCount == 2,
        "migration preserves Alva recipe IDs and count")
    check(snapshot.scannedAt == 6400 and snapshot.complete == true, "migration preserves scan timestamp and completeness")
end

local alva = session("Alva", "Silberschein", "Regelwerk 93", alchemy, false)
alva.fire("ADDON_LOADED", "Postfix")
check(alva.ns.db == sharedDB and alva.ns.current == nil, "first addon load opens SavedVariables without premature identity capture")
check(sharedDB.characters["silberschein:alva"].recipes[171].recipeCount == 2,
    "pre-login empty professions cannot erase a legacy recipe snapshot")
alva.login()
local M, currentAlva = alva.ns.Model, alva.ns.current
check(currentAlva.name == "Alva Silberschein" and currentAlva.firstName == "Alva" and currentAlva.surname == "Silberschein",
    "login stores the complete Forever name and its two components")
check(currentAlva.realm == "Regelwerk 93" and currentAlva.realmID == 93, "realm scope comes from realm APIs, never surname")
check(currentAlva.identityVersion == 2, "verified current character receives the new identity marker")
check(currentAlva.key == M.CharacterKey("Alva Silberschein", "Unrelated localized label", 93),
    "authoritative realm ID keeps identity stable when realm labels drift")
verifyAlchemy(currentAlva.recipes[171])
check(sharedDB.characters["sturmfall:borin"] and sharedDB.characters["sturmfall:borin"].name == "Borin",
    "Alva login leaves unverified Borin legacy identity untouched")
local cachedAlva = sharedDB.socials[currentAlva.key]
check(cachedAlva and cachedAlva.friends[1] and cachedAlva.friends[1].name == "Kara Funkenflug",
    "migration retains cached social contacts under the verified owner")
check(M.FindContact(sharedDB, currentAlva, "Kara Funkenflug") ~= nil,
    "migrated cached friends remain resolvable in the corrected realm scope")
alva.fire("CLUB_MEMBERS_UPDATED", 501)
alva.flush()
local alvaGroups = M.BuildGroups(sharedDB, currentAlva, "")
check(namedContacts(alvaGroups, "Alva Silberschein") == 0, "full sender name is excluded from guild duplicates")
local borinCount, borinGroup = namedContacts(alvaGroups, "Borin Sturmfall")
check(borinCount == 1 and borinGroup == "guild", "unverified alt can appear from guild without guessed own-character migration")
alva.fire("MAIL_SHOW")
alva.ns.RecipientEdited("Borin")
check(alva.ns.selected == nil and not alva.state.activeHighlights, "a partial first name never selects a surname-bearing recipient")
local guildBorin = M.FindContact(sharedDB, currentAlva, "Borin Sturmfall")
alva.ns.SelectRecipient(guildBorin)
check(alva.env.SendMailNameEditBox:GetText() == "Borin Sturmfall" and alva.ns.selected.name == "Borin Sturmfall",
    "selecting a guild contact writes the complete recipient including surname")
alva.fire("MAIL_CLOSED")

local borin = session("Borin", "Sturmfall", "Ruleset 93", tailoring, false)
borin.fire("ADDON_LOADED", "Postfix")
borin.login()
local currentBorin = borin.ns.current
M = borin.ns.Model
check(borin.ns.db == sharedDB and currentBorin.name == "Borin Sturmfall" and currentBorin.realmID == 93,
    "second distinct login reuses the database with a verified full identity")
check(currentBorin.identityVersion == 2 and currentBorin.key ~= currentAlva.key,
    "same realm ID and distinct complete names produce separate verified identities")
local sewing = currentBorin.recipes[197]
check(sewing and sewing.reagents[2996] and sewing.recipeIDs[2963] and sewing.recipeCount == 1,
    "Borin own login preserves his legacy profession recipe data")
check(sewing.scannedAt == 6500 and sewing.complete == false, "migration preserves incomplete-scan metadata without converting false to true")
check(M.FindContact(sharedDB, currentBorin, "Lio Morgenrot") ~= nil, "Borin cached friends migrate independently from Alva")
borin.fire("CLUB_MEMBERS_UPDATED", 501)
borin.flush()
local borinGroups = M.BuildGroups(sharedDB, currentBorin, "")
local alvaCount, alvaGroup, recognizedAlva = namedContacts(borinGroups, "Alva Silberschein")
check(alvaCount == 1 and alvaGroup == "own", "second character recognizes the first despite different realm display names")
check(namedContacts(borinGroups, "Borin Sturmfall") == 0, "current second character is excluded from all recipient groups")
verifyAlchemy(recognizedAlva.recipes[171])
borin.fire("MAIL_SHOW")
borin.ns.SelectRecipient(recognizedAlva)
check(borin.env.SendMailNameEditBox:GetText() == "Alva Silberschein" and borin.ns.selected.key == currentAlva.key,
    "own-alt selection resolves the exact complete recipient through Core")
check(M.MatchItem(borin.ns.selected, 2447)[1] == "Alchemie", "selected migrated alt exposes preserved reagent matching")
borin.ns.RecipientEdited("Alva")
check(borin.ns.selected == nil and not borin.state.activeHighlights, "shortening a full selection to first name clears matching immediately")
borin.fire("MAIL_CLOSED")

local reloaded = session("Alva", "Silberschein", "Forever Regelwerk 93", alchemy, true)
reloaded.fire("ADDON_LOADED", "Postfix")
local reloadedAlva = reloaded.ns.current
check(reloadedAlva and reloadedAlva.key == currentAlva.key and reloadedAlva.realmID == 93,
    "UI reload initializes immediately for an already logged-in player without creating a new identity")
check(reloaded.state.uiInitializations > 0 and reloaded.state.bagInitializations > 0,
    "reload initializes both mail and bag modules")
verifyAlchemy(reloadedAlva.recipes[171])
reloaded.fire("PLAYER_LOGIN")
reloaded.fire("PLAYER_ENTERING_WORLD")
reloaded.fire("CLUB_MEMBERS_UPDATED", 501)
reloaded.flush()
local restoredGroups = reloaded.ns.Model.BuildGroups(sharedDB, reloaded.ns.current, "")
local restoredCount, restoredGroup, restoredBorin = namedContacts(restoredGroups, "Borin Sturmfall")
check(restoredCount == 1 and restoredGroup == "own", "returning first character now recognizes the migrated second alt")
check(namedContacts(restoredGroups, "Alva Silberschein") == 0, "reloaded sender stays excluded even with guild and historical records")
check(restoredBorin.recipes[197].scannedAt == 6500 and restoredBorin.recipes[197].reagents[2996],
    "cross-session recognition retains the second alt's professions and recipe metadata")
reloaded.fire("MAIL_SHOW")
reloaded.ns.SelectRecipient(restoredBorin)
check(reloaded.ns.selected.name == "Borin Sturmfall" and reloaded.env.SendMailNameEditBox:GetText() == "Borin Sturmfall",
    "full-name recipient selection still works after a real module reload")
check(reloaded.ns.Model.FindContact(sharedDB, reloaded.ns.current, "Borin") == nil,
    "reload never reintroduces implicit first-name recipient selection")

print("Identity lifecycle: " .. checks .. " checks passed")
