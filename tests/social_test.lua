local ns = {}
assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
local M, tests = ns.Model, 0
local function check(condition, message)
    tests = tests + 1
    assert(condition, message)
end
local callbacks, handler, registered = {}, nil, {}
CreateFrame = function()
    return {
        RegisterEvent = function(_, event) registered[event] = true end,
        SetScript = function(_, _, callback) handler = callback end,
    }
end
C_Timer = { After = function(_, callback) callbacks[#callbacks + 1] = callback end }
local function fire(event, argument) handler(nil, event, argument) end
local function flush()
    local queued = callbacks
    callbacks = {}
    for _, callback in ipairs(queued) do callback() end
end
local combat, lockdown, connected, enabled = false, false, false, true
InCombatLockdown = function() return combat end
C_ChatInfo = { InChatMessagingLockdown = function() return lockdown end }
BNConnected = function() return connected end
WOW_PROJECT_ID, BNET_CLIENT_WOW = 1, "WoW"
GetRealmID = function() return 5001 end
local current = { name = "Sender", realm = "Die Aldor", faction = "Alliance", professions = {} }
ns.Professions = { ReadCharacter = function() return current end }
ns.Bags = { Initialize = function() end, Refresh = function() end, Clear = function() end }
ns.MailUI = { Initialize = function() end, Refresh = function() end, Close = function() end, SetStatus = function() end }
IsInGuild = function() return false end
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
SlashCmdList = {}
SendMailNameEditBox = { GetText = function() return "" end }
SendMailFrame = { IsShown = function() return false end }
local legacy, accounts, games, blocked, reportedCount = {}, {}, {}, {}, nil
C_FriendList = {
    GetNumFriends = function() return #legacy end,
    GetFriendInfoByIndex = function(index) return legacy[index] end,
    ShowFriends = function() end,
}
BNGetNumFriends = function() return reportedCount or #accounts end
BNIsBlocked = function(id) return blocked[id] or false end
local accountReads = 0
C_BattleNet = {
    IsBattleNetFriendsListEnabled = function() return enabled end,
    IsBattleNetFriendsListSupported = function() return true end,
    GetFriendAccountInfo = function(index) accountReads = accountReads + 1; return accounts[index] end,
    GetFriendNumGameAccounts = function(index) return #(games[index] or {}) end,
    GetFriendGameAccountInfo = function(friendIndex, gameIndex) return games[friendIndex][gameIndex] end,
}
local function game(name, changes)
    local info = {
        clientProgram = "WoW", isOnline = true, isAppearOffline = false,
        wowProjectID = 1, characterName = name, realmName = "DieAldor", realmID = 5001,
        factionName = "Alliance", isInCurrentRegion = true, classFilename = "MAGE",
    }
    for key, value in pairs(changes or {}) do info[key] = value end
    return info
end
local function account(id, info)
    return { bnetAccountID = id, isFriend = true, gameAccountInfo = info,
        accountName = "Private Real Name", battleTag = "PrivateTag#1234", note = "Private note" }
end
local ownerKey = M.CharacterKey(current.name, current.realm)
PostfixDB = M.NewDatabase()
M.SaveSocial(PostfixDB, ownerKey, "friends", {
    { name = "CachedLegacy", realm = "Die Aldor" },
    { name = "OfflineKnown", realm = "Die Aldor", faction = "Alliance", bnetAccountID = 20 },
    { name = "RemovedAccount", realm = "Die Aldor", faction = "Alliance", bnetAccountID = 99 },
})
local function contacts() return ns.db.socials[ownerKey].friends end
local function find(name)
    for _, contact in ipairs(contacts()) do if contact.name == name then return contact end end
end
assert(loadfile("Postfix/Core.lua"))("Postfix", ns)
fire("ADDON_LOADED", "Postfix")
fire("PLAYER_LOGIN")
flush()
check(#contacts() == 3 and find("OfflineKnown"), "Uninitialized disconnected Battle.net roster keeps saved friends")
check(registered.BN_FRIEND_LIST_SIZE_CHANGED and registered.BN_FRIEND_INFO_CHANGED
    and registered.BN_CONNECTED and registered.BN_DISCONNECTED and registered.BN_BLOCK_LIST_UPDATED,
    "Battle.net roster, connection and block events are registered")
connected = true
fire("BN_CONNECTED")
flush()
check(find("OfflineKnown") and find("RemovedAccount"), "Initial connected but empty roster is not authoritative")
legacy = { { name = "LegacyFriend" } }
accounts = { account(10, game("MainFriend")), account(20, { isOnline = false }) }
games = { {
    game("SecondFriend"),
    game("WrongProject", { wowProjectID = 2 }),
    game("RetailNamesake", { realmID = 42 }),
    game("OtherRealm", { realmName = "Other" }),
    game("Enemy", { factionName = "Horde" }),
    game("OtherRegion", { isInCurrentRegion = false }),
    game("AppearsOffline", { isAppearOffline = true }),
    game("NotOnline", { isOnline = false }),
    game("OtherGame", { clientProgram = "D3" }),
    game("MissingRealmID", { realmID = 0 }),
} }
fire("BN_FRIEND_ACCOUNT_ONLINE", 10)
flush()
check(find("MainFriend") and find("SecondFriend"), "Learn primary and additional online WoW characters")
check(find("MainFriend").bnetAccountID == 10 and find("MainFriend").class == "MAGE", "Remember account ID and public character class")
check(find("OfflineKnown") and find("RemovedAccount"), "Keep seen offline characters until an authoritative complete account list")
check(find("LegacyFriend") and not find("CachedLegacy"), "Legacy and Battle.net friends are combined")
for _, name in ipairs({ "WrongProject", "RetailNamesake", "OtherRealm", "Enemy", "OtherRegion",
    "AppearsOffline", "NotOnline", "OtherGame", "MissingRealmID" }) do
    check(not find(name), "Reject incompatible or unavailable Battle.net character: " .. name)
end
for _, contact in ipairs(contacts()) do
    check(contact.accountName == nil and contact.battleTag == nil and contact.note == nil,
        "Account names, BattleTags and notes are never stored")
end
fire("BN_FRIEND_INFO_CHANGED", 1)
flush()
check(not find("RemovedAccount") and find("OfflineKnown"), "Authoritative roster removes former Battle.net accounts and retains current offline friends")
accounts[1].gameAccountInfo, games = { isOnline = false }, {}
fire("BN_FRIEND_ACCOUNT_OFFLINE", 10)
flush()
check(find("MainFriend") and find("SecondFriend"), "Known characters remain selectable after account logs off")
accounts = { accounts[1] }
fire("BN_FRIEND_LIST_SIZE_CHANGED", 20)
flush()
check(not find("OfflineKnown") and find("MainFriend"), "Removing an account removes its remembered offline characters")
connected, accounts = false, {}
fire("BN_DISCONNECTED")
fire("BN_FRIEND_LIST_SIZE_CHANGED")
flush()
check(find("MainFriend") and find("SecondFriend"), "Disconnect and an empty notification do not erase offline cache")
connected = true
fire("BN_CONNECTED")
flush()
check(find("MainFriend"), "Reconnect does not treat a loading empty list as complete")
fire("BN_FRIEND_INFO_CHANGED")
flush()
check(#contacts() == 1 and find("LegacyFriend"), "Confirmed empty Battle.net roster clears Battle.net contacts and keeps legacy friend")
accounts = { account(10, game("SharedFriend")) }
legacy = { { name = "SharedFriend" } }
fire("FRIENDLIST_UPDATE")
fire("BN_FRIEND_INFO_CHANGED")
flush()
check(#contacts() == 1 and find("SharedFriend").gameFriend and find("SharedFriend").bnetAccountID == 10,
    "A character shared by legacy and Battle.net has one contact with both sources")
accounts[1].gameAccountInfo = { isOnline = false }
legacy = {}
fire("FRIENDLIST_UPDATE")
flush()
check(find("SharedFriend") and not find("SharedFriend").gameFriend, "Removing legacy friendship retains known Battle.net friend")
local beforePartial = contacts()
reportedCount = 2
fire("BN_FRIEND_INFO_CHANGED")
flush()
check(find("SharedFriend") and contacts() == beforePartial, "Partially loaded account list preserves the complete snapshot")
reportedCount = nil
legacy = { { name = "SharedFriend" } }
fire("FRIENDLIST_UPDATE")
flush()
accounts = {}
fire("BN_FRIEND_LIST_SIZE_CHANGED")
flush()
check(#contacts() == 1 and find("SharedFriend").gameFriend and not find("SharedFriend").bnetAccountID,
    "Removing Battle.net friendship retains independently known legacy friend")
accounts = { account(30, game("BlockedFriend")) }
fire("BN_FRIEND_INFO_CHANGED")
flush()
check(find("BlockedFriend"), "Newly observed Battle.net character is added")
blocked[30] = true
fire("BN_BLOCK_LIST_UPDATED")
flush()
check(not find("BlockedFriend") and find("SharedFriend"), "Blocked Battle.net accounts are excluded without affecting other friends")
blocked[30] = nil
fire("BN_BLOCK_LIST_UPDATED")
flush()
check(find("BlockedFriend"), "Unblocked online account can be observed again")
enabled = false
accounts = {}
fire("BN_FRIEND_LIST_SIZE_CHANGED")
flush()
check(find("BlockedFriend"), "Disabled Battle.net friends API does not erase cached characters")
enabled = true
accounts = { account(30, game("BlockedFriend")) }
local oldBNet, oldLegacy = C_BattleNet, C_FriendList
C_BattleNet = nil
legacy = { { name = "LegacyOnly" } }
fire("FRIENDLIST_UPDATE")
flush()
check(find("LegacyOnly") and find("BlockedFriend"), "Missing Battle.net API preserves cached friends while legacy roster updates")
C_BattleNet, C_FriendList = oldBNet, nil
fire("BN_FRIEND_INFO_CHANGED")
flush()
check(find("LegacyOnly") and find("BlockedFriend"), "Battle.net capture also works when legacy friend API is absent")
C_FriendList = oldLegacy
local beforeLock, reads = contacts(), accountReads
lockdown = true
fire("BN_FRIEND_INFO_CHANGED")
flush()
check(contacts() == beforeLock and accountReads == reads, "Chat messaging lockdown prevents reading and replacing friend data")
lockdown, combat = false, true
fire("BN_FRIEND_INFO_CHANGED")
flush()
check(contacts() == beforeLock and accountReads == reads, "Combat prevents restricted friend-data reads")
combat = false
local secret, secretTable = {}, {}
issecretvalue = function(value) return value == secret end
issecrettable = function(value) return value == secretTable end
legacy = {}
accounts = { account(secret, game("SecretID")) }
fire("BN_FRIEND_INFO_CHANGED")
flush()
check(contacts() == beforeLock and not find("SecretID"), "Secret account IDs never enter the cache or replace complete account list")
accounts = { secretTable }
fire("BN_FRIEND_INFO_CHANGED")
flush()
check(contacts() == beforeLock, "Secret account tables are rejected before field access")
accounts = { account(30, game("SecretCharacter", { characterName = secret })) }
fire("BN_FRIEND_INFO_CHANGED")
flush()
check(find("BlockedFriend") and not find("SecretCharacter"), "Secret character names are ignored while known offline identity remains")
issecretvalue, issecrettable = nil, nil
accounts = { account(30, game("SingleAccount")) }
C_BattleNet.GetFriendNumGameAccounts = nil
C_BattleNet.GetFriendGameAccountInfo = nil
fire("BN_FRIEND_INFO_CHANGED")
flush()
check(find("SingleAccount"), "Primary game-account fallback works without multiple-account APIs")
legacy, accounts = {}, {}
fire("MAIL_SHOW")
fire("FRIENDLIST_UPDATE")
fire("BN_FRIEND_LIST_SIZE_CHANGED")
check(#callbacks == 1, "Mail refresh and both roster events share one deferred capture")
flush()
check(#contacts() == 0, "Coalescing preserves authoritative empty permissions from both roster events")
print("Social: " .. tests .. " assertions passed")
