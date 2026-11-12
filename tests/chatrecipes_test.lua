local ns = {}
assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
assert(loadfile("Postfix/ChatRecipes.lua"))("Postfix", ns)
local M, R, tests = ns.Model, ns.ChatRecipes, 0
local function check(value, message) tests = tests + 1; assert(value, message) end
local clock = 100
GetServerTime = function() return clock end
ns.db = M.NewDatabase({ characters = {}, socials = {} })
ns.current = M.SaveCharacter(ns.db, { name = "Mein Twink", realm = "Forever", realmID = 10, faction = "Alliance" })
local guid = "Player-10-0000ABCD"
local alchemy = "|cffffd000|Htrade:" .. guid .. ":2259:171|h[Alchemie]|h|r"
local cooking = "|Htrade:" .. guid .. ":2550:185|h[Kochen]|h"
local function fire(event, message, name, senderGUID)
    return R.OnEvent(event, message, name or "Anna Von-Test", "", "", "", "", 0, 0, "", 0, 1, senderGUID or guid)
end
check(fire("CHAT_MSG_CHANNEL", "Biete " .. alchemy .. " und " .. cooking), "All links in a message are captured")
local key = M.CharacterKey("Anna Von-Test", "Forever", 10)
local contact = ns.db.recipeBooks[key]
check(contact.books["171"].link == alchemy and contact.books["185"], "Books belong to full sender name and profession")
check(contact.books["171"].seenAt == 100, "Observation is timestamped")
clock = 200
fire("CHAT_MSG_GUILD", alchemy)
check(#M.GetBooks(contact) == 2 and contact.books["171"].seenAt == 200, "Repeated posts refresh rather than duplicate")
for _, event in ipairs(R.events) do
    if event ~= "CHAT_MSG_WHISPER_INFORM" then check(fire(event, alchemy), "Monitored channel: " .. event) end
end
check(not fire("CHAT_MSG_ADDON", alchemy), "Addon traffic ignored")
check(not fire("CHAT_MSG_WHISPER", alchemy, "Forwarder", "Player-10-FFFFFFFF"), "Forwarded books never attributed to poster")
check(not ns.db.recipeBooks[M.CharacterKey("Forwarder", "Forever", 10)], "Forwarded link creates no false contact")
check(not fire("CHAT_MSG_SAY", alchemy, "Bad|Name"), "Unsafe character name rejected")
check(not fire("CHAT_MSG_SAY", alchemy, "Unknown", ""), "Missing sender identity rejected")
local secret = {}
issecretvalue = function(value) return value == secret end
check(not fire("CHAT_MSG_SAY", secret), "Secret chat payload is never inspected")
check(not fire("CHAT_MSG_SAY", alchemy, secret), "Secret sender is never inspected")
check(not fire("CHAT_MSG_SAY", alchemy, nil, secret), "Secret GUID is never inspected")
issecretvalue = nil
check(#R.Parse("|Hitem:123|h[Alchemie]|h") == 0, "Ordinary item links ignored")
check(#R.Parse("|Htrade:nope:1:171|h[Test]|h") == 0, "Malformed GUID ignored")
check(#R.Parse("|Htrade:" .. guid .. ":0:171|h[Test]|h") == 0, "Invalid spell rejected")
check(#R.Parse((alchemy:gsub("|", "||"))) == 0, "Escaped literal link ignored")
check(#R.Parse("|Htrade:" .. guid .. ":2259:171|h[Bad|r]|h") == 0, "Markup cannot enter link labels")
local legacyGUID = "010000000000D4C3"
local legacy = "|Htrade:2259:75:150:" .. legacyGUID .. ":2/7//D|h[Alchemie]|h"
check(fire("CHAT_MSG_PARTY", legacy, "Old Crafter", "0x" .. legacyGUID), "Legacy recipe links with skill ranks supported")
local old = ns.db.recipeBooks[M.CharacterKey("Old Crafter", "Forever", 10)]
check(old.books["spell:2259"].rank == 75, "Legacy ranks retained")
UnitGUID = function() return guid end
check(fire("CHAT_MSG_WHISPER_INFORM", alchemy, "Whisper recipient", "Player-10-EEEEEEEE"), "Outgoing whisper uses player identity")
check(ns.db.recipeBooks[ns.current.key] and not ns.db.recipeBooks[M.CharacterKey("Whisper recipient", "Forever", 10)], "Outgoing book belongs to player")
ns.current = M.SaveCharacter(ns.db, { name = "Anderer Twink", realm = "Forever", realmID = 10, faction = "Alliance" })
check(M.FindContact(ns.db, ns.current, "Anna Von-Test").books["171"], "Another alt sees shared books without own social roster")
check(not M.HasRecipeData(M.FindContact(ns.db, ns.current, "Anna Von-Test")), "A saved link does not fabricate learned recipe ingredients")
check(#M.BuildGroups(ns.db, ns.current, "Kochen") == 1, "Chat books searchable by profession")
M.SaveSocial(ns.db, ns.current.key, "friends", { { name = "Anna Von-Test" } })
local groups = M.BuildGroups(ns.db, ns.current, "Anna")
check(#groups == 1 and groups[1].id == "friends" and groups[1].contacts[1].books["185"], "Friend keeps group and receives global books")
M.SaveSocial(ns.db, ns.current.key, "friends", {})
check(M.FindContact(ns.db, ns.current, "Anna Von-Test").books["185"], "Roster removal preserves books")
ns.db = M.NewDatabase(ns.db)
check(ns.db.recipeBooks[key].books["171"], "Reload initialization preserves global catalogue")
fire("CHAT_MSG_COMMUNITIES_CHANNEL", "|Htrade:Player-20-ABCD:2259:171|h[Alchemie]|h", "Other Realm", "Player-20-ABCD")
check(ns.db.recipeBooks[M.CharacterKey("Other Realm", "20", 20)], "Cross-realm GUID does not become local identity")
check(not M.FindContact(ns.db, ns.current, "Other Realm"), "Cross-realm book is not a local mail contact")
check(#M.FindRecipeBooks(ns.db, "Other Realm") == 1, "Global catalogue available across realms")
local printed = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, message) printed[#printed + 1] = message end }
check(R.Show(contact) == 2 and #printed == 2 and printed[1]:find("|Htrade:", 1, true), "Saved books displayed as clickable native links")
print("ChatRecipes: " .. tests .. " assertions passed")
