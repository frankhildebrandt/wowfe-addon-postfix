local ns = {}
SendMail = function() end
local sendHooks = 0
hooksecurefunc = function(name, callback)
    assert(name == "SendMail")
    sendHooks = sendHooks + 1
    local original = _G[name]
    _G[name] = function(...) original(...); callback(...) end
end
assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
assert(loadfile("Postfix/Professions.lua"))("Postfix", ns)
assert(loadfile("Postfix/ChatRecipes.lua"))("Postfix", ns)
local M = ns.Model
local tests = 0
local function check(condition, message)
    tests = tests + 1
    assert(condition, message)
end

local callbacks, registrationAttempts, registered, handler = {}, {}, {}, nil
local bags = { initialized = 0, refreshed = 0, cleared = 0, active = false }
local ui = { initialized = 0, refreshed = 0, closed = 0 }
ns.Bags = {
    Initialize = function() bags.initialized = bags.initialized + 1 end,
    Refresh = function()
        bags.refreshed = bags.refreshed + 1
        bags.active = ns.mailOpen and ns.selected ~= nil and SendMailFrame:IsShown() or false
    end,
    Clear = function() bags.cleared = bags.cleared + 1; bags.active = false end,
}
ns.MailUI = {
    Initialize = function() ui.initialized = ui.initialized + 1 end,
    Refresh = function() ui.refreshed = ui.refreshed + 1 end,
    Close = function() ui.closed = ui.closed + 1 end,
    SetStatus = function(message) ui.status = message end,
}
CreateFrame = function(kind)
    assert(kind == "Frame", "Core only creates its event frame")
    return {
        RegisterEvent = function(_, event)
            registrationAttempts[event] = true
            if event == "ITEM_LOCK_CHANGED" then error("Unknown event in simulated Forever build") end
            registered[event] = true
        end,
        SetScript = function(_, script, callback)
            assert(script == "OnEvent")
            handler = callback
        end,
    }
end
C_Timer = { After = function(delay, callback)
    check(delay == 0.2, "Core updates are debounced")
    callbacks[#callbacks + 1] = callback
end }
local function fire(event, argument, ...)
    handler(nil, event, argument, ...)
end
local function flush()
    local queued = callbacks
    callbacks = {}
    for _, callback in ipairs(queued) do callback() end
end

local combat, inGuild, hasProfession, linked, ready = false, true, false, false, true
local loggedIn = false
local recipeReads, characterReads, friendsRequested, guildRequested = 0, 0, 0, 0
local friends, guild = {}, {}
local messages = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, message) messages[#messages + 1] = message end }
SlashCmdList = {}
InCombatLockdown = function() return combat end
IsLoggedIn = function() return loggedIn end
GetServerTime = function() return 9001 end
UnitFullName = function() characterReads = characterReads + 1; return "Sender", "" end
UnitClass = function() return "Magier", "MAGE" end
UnitFactionGroup = function() return "Alliance" end
GetRealmName = function() return "Die Aldor" end
GetBuildInfo = function() return "1.60.1", "70790", "Nov 2026", 16001 end
GetProfessions = function() if hasProfession then return 7 end end
GetProfessionInfo = function(index)
    assert(index == 7)
    return "Alchemie", 136240, 75, 150, nil, nil, 171
end
SendMailNameEditBox = {
    text = "",
    SetText = function(self, value) self.text = value end,
    GetText = function(self) return self.text end,
}
SendMailFrame = { IsShown = function() return true end }
IsInGuild = function() return inGuild end
C_FriendList = {
    GetNumFriends = function() return #friends end,
    GetFriendInfoByIndex = function(index) return friends[index] end,
    ShowFriends = function() friendsRequested = friendsRequested + 1 end,
}
C_GuildInfo = { GuildRoster = function() guildRequested = guildRequested + 1 end }
GetNumGuildMembers = function() return #guild end
GetGuildRosterInfo = function(index)
    local entry = guild[index]
    return entry.name, "Member", 1, 20, "Magier", "Stormwind", "", "", entry.online, nil, entry.class
end
C_TradeSkillUI = {
    IsTradeSkillReady = function() return ready end,
    IsTradeSkillLinked = function() return linked end,
    GetBaseProfessionInfo = function() return { professionID = 171 } end,
    GetAllRecipeIDs = function() recipeReads = recipeReads + 1; return { 10 } end,
    GetRecipeInfo = function() return { learned = true } end,
    GetRecipeSchematic = function()
        return { reagentSlotSchematics = { { reagents = { { itemID = 2447 } } } } }
    end,
}

PostfixDB = M.NewDatabase()
local originalDB = PostfixDB
local alchemy = { skillLineID = 171, name = "Alchemie", rank = 75, maxRank = 150 }
M.SaveCharacter(PostfixDB, {
    name = "Twink", realm = "Die Aldor", faction = "Alliance", professions = { alchemy },
    recipes = { [171] = { reagents = { [2447] = true }, recipeIDs = { [10] = true }, recipeCount = 1 } },
})
local senderKey = M.CharacterKey("Sender", "Die Aldor")
M.SaveCharacter(PostfixDB, {
    name = "Sender", realm = "Die Aldor", faction = "Alliance", professions = { alchemy },
    recipes = { [171] = { reagents = { [765] = true }, recipeIDs = { [9] = true }, recipeCount = 1 } },
})
M.SaveSocial(PostfixDB, senderKey, "friends", { { name = "CachedFriend", realm = "Die Aldor" } })
assert(loadfile("Postfix/Core.lua"))("Postfix", ns)
check(handler ~= nil and registered.ADDON_LOADED and registered.MAIL_SHOW, "Event handler and lifecycle events installed")
check(registrationAttempts.ITEM_LOCK_CHANGED and not registered.ITEM_LOCK_CHANGED, "Unknown events are safely ignored")
check(registered.PLAYER_REGEN_ENABLED, "Unknown event does not abort later registrations")
check(SLASH_POSTFIX1 == "/postfix" and type(SlashCmdList.POSTFIX) == "function", "Slash command registered")
ns.RecipientEdited("Twink")
check(ns.selected == nil and bags.refreshed == 0, "Recipient edits before initialization are ignored")
fire("ADDON_LOADED", "AnotherAddon")
check(ns.db == nil, "Ignore other addons before own SavedVariables are ready")
fire("ADDON_LOADED", "Postfix")
check(ns.db == originalDB and PostfixDB == ns.db, "Initialize existing account SavedVariables in place")
check(ns.current == nil and characterReads == 0, "Wait for PLAYER_LOGIN before reading character skills")
check(ns.db.characters[senderKey].recipes[171].reagents[765], "Unready pre-login professions cannot purge saved recipes")
check(bags.initialized == 0 and ui.initialized == 0 and friendsRequested == 0, "Defer character UI and social setup until login")
fire("ADDON_LOADED", "Postfix")
check(ns.current == nil and ns.db.characters[senderKey].recipes[171].reagents[765], "Repeated pre-login addon events preserve cached character data")
loggedIn, hasProfession = true, true
fire("PLAYER_LOGIN")
check(ns.current.key == senderKey and ns.db.characters[senderKey] == ns.current, "Current character is saved and referenced")
check(ns.db.characters[M.CharacterKey("Twink", "Die Aldor")] ~= nil, "Existing alt survives initialization")
check(ns.current.professions[1].skillLineID == 171, "Login records current profession")
check(ns.current.recipes[171].reagents[765], "Ready login preserves previous learned recipe snapshot")
check(ns.mailOpen == false and bags.initialized > 0 and ui.initialized > 0, "Initialize bag and mail modules with mail closed")
check(friendsRequested > 0 and guildRequested > 0, "Request both social rosters")
check(ns.db.socials[senderKey].friends[1].name == "CachedFriend", "Empty initial friend cache does not erase persisted roster")
local current = ns.current
fire("ADDON_LOADED", "Postfix")
check(ns.current == current, "Repeated addon load is idempotent for saved character")
local capturesBeforeLogin = characterReads
fire("PLAYER_ENTERING_WORLD")
check(#callbacks == 1, "Login and world entry share one pending character refresh")
flush()
check(#callbacks == 0 and ns.current.lastSeen == 9001 and characterReads == capturesBeforeLogin + 1, "Pending character capture finishes exactly once")

friends = {
    { name = "Friend", connected = true },
    { name = "OfflineFriend", connected = false },
}
fire("FRIENDLIST_UPDATE")
fire("FRIENDLIST_UPDATE")
check(#callbacks == 1, "Friend roster changes debounce together")
check(ns.db.socials[senderKey].friends[1].name == "CachedFriend", "Friend replacement waits for deferred capture")
flush()
check(#ns.db.socials[senderKey].friends == 2, "Save online and offline friends")
check(M.FindContact(ns.db, ns.current, "OfflineFriend") ~= nil, "Offline friend remains a mail recipient")
guild = {
    { name = "Guildie", class = "DRUID", online = false },
    { name = "Friend", class = "WARRIOR", online = true },
}
fire("GUILD_ROSTER_UPDATE")
flush()
check(#ns.db.socials[senderKey].guild == 2, "Save guild roster including offline members")
local guildie = M.FindContact(ns.db, ns.current, "Guildie")
check(guildie and guildie.class == "DRUID", "Offline guild member retains class token")
local groupList = M.BuildGroups(ns.db, ns.current, "")
check(#groupList == 3 and #groupList[3].contacts == 1, "Real model applies own/friend/guild priority after roster capture")
local oldFriends = ns.db.socials[senderKey].friends
friends = { { name = "Friend" }, {} }
fire("FRIENDLIST_UPDATE")
flush()
check(#ns.db.socials[senderKey].friends == #oldFriends and M.FindContact(ns.db, ns.current, "OfflineFriend"), "Partial friend data cannot discard a complete snapshot")
friends = { { name = "Friend" }, { name = "OfflineFriend" } }
local oldGuild = ns.db.socials[senderKey].guild
guild = { { name = "Guildie", class = "DRUID" }, {} }
fire("GUILD_ROSTER_UPDATE")
flush()
check(ns.db.socials[senderKey].guild == oldGuild, "Partial guild data cannot replace a complete snapshot")

fire("MAIL_SHOW")
check(ns.mailOpen and ui.refreshed > 0, "Opening mailbox activates and refreshes mail UI")
SendMailNameEditBox:SetText("Friend")
ns.RecipientEdited("Friend")
check(ns.selected and ns.selected.name == "Friend", "Exact typed name selects known recipient")
check(ui.status:find("keine Rezeptdaten bekannt", 1, true), "Social recipient reports unavailable recipe data")
ns.RecipientEdited("Frie")
check(ns.selected == nil and not bags.active, "Partial edit invalidates selected recipient and highlights")
ns.SelectRecipient(M.FindContact(ns.db, ns.current, "Twink"))
check(SendMailNameEditBox:GetText() == "Twink" and ns.selected.name == "Twink", "Dropdown selection writes recipient even without editbox events")
check(bags.active and ui.status:find("Twink", 1, true), "Selected scanned alt activates highlight refresh and recipient status")
fire("BAG_UPDATE_DELAYED")
fire("BAG_UPDATE_DELAYED")
fire("FRIENDLIST_UPDATE")
check(#callbacks == 2, "Bag and friend work use independent debounced jobs")
fire("MAIL_CLOSED")
check(not ns.mailOpen and ns.selected == nil and not bags.active, "Mailbox close clears selection and highlights immediately")
check(ui.closed > 0 and bags.cleared > 0, "Mailbox close closes dropdown and clears bag overlays")
flush()
check(not ns.mailOpen and not bags.active, "Stale deferred callbacks never reactivate highlights after closing mail")
check(ns.selected == nil, "Stale deferred roster work cannot restore a closed mailbox selection")
fire("MAIL_SHOW")
check(ns.selected and ns.selected.name == "Twink" and bags.active, "Reopening mail resolves retained exact recipient")
fire("MAIL_CLOSED")
flush()

fire("TRADE_SKILL_SHOW")
fire("TRADE_SKILL_LIST_UPDATE")
fire("TRADE_SKILL_DATA_SOURCE_CHANGED")
check(#callbacks == 1, "Trade skill event burst schedules one recipe scan")
fire("TRADE_SKILL_CLOSE")
flush()
check(recipeReads == 0 and ns.current.recipes[171].reagents[765] and not ns.current.recipes[171].reagents[2447], "Closing profession cancels pending read and preserves previous recipes")
fire("TRADE_SKILL_SHOW")
flush()
check(recipeReads == 1 and ns.current.recipes[171].reagents[2447], "Opening own profession scans real reagent data")
check(ns.db.characters[senderKey].recipes[171].reagents[2447], "Scanned profession persists in account SavedVariables")
local scan = ns.current.recipes[171]
linked = true
fire("TRADE_SKILL_DETAILS_UPDATE")
flush()
check(recipeReads == 1 and ns.current.recipes[171].scannedAt == scan.scannedAt, "Linked trade skill source is rejected by real scanner")
linked, ready = false, false
fire("TRADE_SKILL_LIST_UPDATE")
flush()
check(recipeReads == 1, "Unready trade data does not read recipes")
ready = true
fire("TRADE_SKILL_CLOSE")
hasProfession = false
fire("SKILL_LINES_CHANGED")
flush()
check(#ns.current.professions == 0 and next(ns.current.recipes) == nil, "Forgotten profession purges saved recipe materials through lifecycle event")

SlashCmdList.POSTFIX(" status ")
check(messages[#messages - 1]:find("Interface 16001", 1, true), "Status command reports current Forever interface")
check(messages[#messages - 1]:find("2 Charaktere", 1, true), "Status command counts current character and saved alt")
check(messages[#messages]:find("Sender", 1, true), "Status command describes current character")
hasProfession = true
SlashCmdList.POSTFIX("scan")
check(recipeReads == 2 and ns.current.recipes[171].reagents[2447], "Explicit scan command captures current professions and recipes")
check(messages[#messages]:find("Rezepte gespeichert", 1, true), "Explicit scan reports success")
linked = true
SlashCmdList.POSTFIX("scan")
check(recipeReads == 2 and messages[#messages]:find("Kein eigener", 1, true), "Explicit scan reports rejected linked source")
linked = false
local beforeHelp = #messages
SlashCmdList.POSTFIX("")
check(#messages == beforeHelp + 4 and messages[#messages - 2]:find("/postfix status", 1, true), "Default slash command provides setup and usage")
check(messages[#messages]:find("/postfix automation", 1, true), "Help includes automation settings")
local automationEvents, saleEvents, settingsOpened = {}, {}, 0
ns.Automation = { OnEvent = function(event)
    automationEvents[#automationEvents + 1] = { event = event, mailOpen = ns.mailOpen }
end }
ns.AutoSell = { OnEvent = function(event) saleEvents[#saleEvents + 1] = event end }
ns.AutomationUI = { Toggle = function() settingsOpened = settingsOpened + 1 end }
SlashCmdList.POSTFIX("automation")
SlashCmdList.POSTFIX("config")
check(settingsOpened == 2, "Settings can be opened outside the mailbox")
local nativeOpened, nativeRegistrationRetries = 0, 0
ns.SettingsUI = {
    Initialize = function() nativeRegistrationRetries = nativeRegistrationRetries + 1 end,
    Open = function() nativeOpened = nativeOpened + 1; return true end,
}
SlashCmdList.POSTFIX("settings")
check(nativeOpened == 1 and settingsOpened == 2, "Settings command opens native options instead of toggling the editor")
fire("ADDON_LOADED", "Blizzard_Settings_Shared")
check(nativeRegistrationRetries == 1, "Late loading Settings APIs retries native category registration")
ns.SettingsUI.Open = function() return false end
SlashCmdList.POSTFIX("options")
check(settingsOpened == 3, "Missing native Settings retains the existing standalone fallback")
ns.SettingsUI = nil
fire("MAIL_SHOW")
check(automationEvents[#automationEvents].event == "MAIL_SHOW" and automationEvents[#automationEvents].mailOpen,
    "Mailbox automation runs after the mailbox is initialized")
fire("MAIL_CLOSED")
check(automationEvents[#automationEvents].event == "MAIL_CLOSED" and not automationEvents[#automationEvents].mailOpen,
    "Mailbox close reaches automation after selection cleanup")
fire("MERCHANT_SHOW")
check(saleEvents[#saleEvents] == "MERCHANT_SHOW" and registered.MERCHANT_SHOW and registered.MERCHANT_CLOSED,
    "Merchant events are registered and forwarded to the seller")

local clubReady, clubReads = false, 0
local members = { 11, 12 }
local memberInfo = {
    [11] = { name = "ModernGuildie", isOnline = true },
    [12] = { name = "OfflineGuildie", isOnline = false },
}
C_Club = {
    GetGuildClubId = function() return 123 end,
    AreMembersReady = function(id) assert(id == 123); return clubReady end,
    GetClubMembers = function(id)
        assert(id == 123)
        clubReads = clubReads + 1
        return members
    end,
    GetMemberInfo = function(id, memberID)
        assert(id == 123 and type(memberID) == "number", "Secret member IDs must never be looked up")
        return memberInfo[memberID]
    end,
}
check(registered.CLUB_MEMBERS_UPDATED and registered.CLUB_MEMBER_UPDATED and registered.INITIAL_CLUBS_LOADED,
    "Modern guild roster lifecycle events are registered")
local legacyGuild = ns.db.socials[senderKey].guild
fire("INITIAL_CLUBS_LOADED")
flush()
check(clubReads == 0 and ns.db.socials[senderKey].guild == legacyGuild, "Unready club roster preserves legacy snapshot without reading members")
clubReady = true
fire("CLUB_MEMBERS_UPDATED", 123)
flush()
check(clubReads == 1 and #ns.db.socials[senderKey].guild == 2, "Modern club roster replaces saved guild snapshot")
check(M.FindContact(ns.db, ns.current, "OfflineGuildie") ~= nil, "Modern club roster includes offline guild characters")
check(M.FindContact(ns.db, ns.current, "Guildie") == nil, "Complete modern roster removes departed legacy members")
local modernGuild = ns.db.socials[senderKey].guild
memberInfo[12] = {}
fire("CLUB_MEMBER_UPDATED", 123)
flush()
check(ns.db.socials[senderKey].guild == modernGuild, "Partly loaded member names preserve complete club snapshot")
memberInfo[12] = nil
fire("CLUB_MEMBER_ADDED", 123)
flush()
check(ns.db.socials[senderKey].guild == modernGuild, "Missing modern member info preserves complete club snapshot")
local secretName, secretMember, secretInfo, secretMembers = {}, {}, {}, {}
issecretvalue = function(value) return value == secretName or value == secretMember end
issecrettable = function(value) return value == secretInfo or value == secretMembers end
memberInfo[12] = { name = secretName }
fire("CLUB_MEMBER_UPDATED", 123)
flush()
check(ns.db.socials[senderKey].guild == modernGuild, "Secret modern member names are never inspected or persisted")
memberInfo[12] = secretInfo
fire("CLUB_MEMBER_UPDATED", 123)
flush()
check(ns.db.socials[senderKey].guild == modernGuild, "Secret modern member info table is rejected")
members = { secretMember }
fire("CLUB_MEMBERS_UPDATED", 123)
flush()
check(ns.db.socials[senderKey].guild == modernGuild, "Secret modern member IDs are never used for lookup")
members = secretMembers
fire("CLUB_MEMBERS_UPDATED", 123)
flush()
check(ns.db.socials[senderKey].guild == modernGuild, "Secret modern roster table is rejected")
members = {}
fire("CLUB_MEMBERS_UPDATED", 123)
flush()
check(ns.db.socials[senderKey].guild == modernGuild, "Transient empty club roster preserves complete snapshot")
members, memberInfo[11] = { 11 }, { name = "OnlyGuildie", isOnline = false }
fire("CLUB_MEMBER_REMOVED", 123)
flush()
check(#ns.db.socials[senderKey].guild == 1 and M.FindContact(ns.db, ns.current, "OnlyGuildie") ~= nil,
    "Complete modern club roster can replace members after removal")
check(M.FindContact(ns.db, ns.current, "OfflineGuildie") == nil, "Removed modern members no longer appear as recipients")
C_Club, issecretvalue, issecrettable = nil, nil, nil

inGuild = false
fire("PLAYER_GUILD_UPDATE")
flush()
check(#ns.db.socials[senderKey].guild == 0, "Leaving guild clears former guild contacts")
friends = {}
fire("FRIENDLIST_UPDATE")
flush()
check(#ns.db.socials[senderKey].friends == 0, "Confirmed empty friend update removes former friends")
fire("MAIL_SHOW")
ns.SelectRecipient(M.FindContact(ns.db, ns.current, "Twink"))
combat = true
fire("PLAYER_REGEN_DISABLED")
check(not bags.active, "Entering combat clears highlights")
local requested = friendsRequested
fire("PLAYER_REGEN_ENABLED")
check(friendsRequested == requested, "Roster requests stay guarded while combat lockdown remains active")
combat = false
fire("PLAYER_REGEN_ENABLED")
check(friendsRequested > requested and bags.active, "Leaving combat requests fresh roster and refreshes selected recipient")

local book = "|Htrade:Player-10-ABCD:2259:171|h[Alchemie]|h"
check(registered.CHAT_MSG_CHANNEL and registered.CHAT_MSG_GUILD and registered.CHAT_MSG_WHISPER,
    "Chat listeners registered at addon load")
fire("CHAT_MSG_CHANNEL", book, "Chat Crafter", "", "", "", "", 0, 1, "Handel", 0, 2, "Player-10-ABCD")
check(ns.db.recipeBooks[M.CharacterKey("Chat Crafter", ns.current.realm)], "Chat payload reaches global storage")
flush()
SlashCmdList.POSTFIX("REZEPTE Chat Crafter")
check(messages[#messages]:find("|Htrade:", 1, true), "Recipe slash command emits clickable saved link")
SlashCmdList.POSTFIX("rezepte NoSuchCrafter")
check(messages[#messages]:find("Keine passenden", 1, true), "Empty recipe search reports no results")

check(sendHooks == 1, "Mail submission history hook is installed only once")
SendMail("Manual Fullname", "Subject", "")
check(#M.GetRecentRecipients(ns.db, ns.current) == 0, "Submission alone never records a recipient")
SendMailNameEditBox:SetText("")
fire("MAIL_SEND_SUCCESS")
check(M.GetRecentRecipients(ns.db, ns.current)[1].name == "Manual Fullname", "Server success records actual submitted address even after native address reset")
SendMail("Failed Recipient", "Subject", "")
fire("MAIL_FAILED")
fire("MAIL_SEND_SUCCESS")
check(#M.GetRecentRecipients(ns.db, ns.current) == 1, "Failed or unrelated confirmations never create recent recipients")
ns.Automation.IsRunning = function() return true end
SendMail("Automated Recipient", "Subject", "")
ns.Automation.IsRunning = function() return false end
fire("MAIL_SEND_SUCCESS")
check(#M.GetRecentRecipients(ns.db, ns.current) == 1, "Automatic rule recipients are excluded using submission-time state")
SendMail("Clicked Auto Send", "Subject", "")
fire("MAIL_SEND_SUCCESS")
check(M.GetRecentRecipients(ns.db, ns.current)[1].name == "Clicked Auto Send", "Explicit manual stack sends are eligible when no automation runs")
print("Core: " .. tests .. " assertions passed")
