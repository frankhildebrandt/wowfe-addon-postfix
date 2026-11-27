-- Core must say so in chat when the client hides the player's identity,
-- instead of silently leaving every Postfix feature uninitialized.
local ns = {}
assert(loadfile("Postfix/Model.lua"))("Postfix", ns)
assert(loadfile("Postfix/Professions.lua"))("Postfix", ns)
local tests = 0
local function check(condition, message)
    tests = tests + 1
    assert(condition, message)
end

local handler
CreateFrame = function()
    return { RegisterEvent = function() end, SetScript = function(_, _, callback) handler = callback end }
end
C_Timer = { After = function() end }
SlashCmdList = {}
local messages = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, message) messages[#messages + 1] = message end }
local initialized = 0
ns.Bags = { Initialize = function() end, Refresh = function() end }
ns.MailUI = { Initialize = function() initialized = initialized + 1 end, Refresh = function() end, SetStatus = function() end }
InCombatLockdown = function() return false end
GetServerTime = function() return 1 end
IsInGuild = function() return false end
IsLoggedIn = function() return true end
UnitClass = function() return "Magier", "MAGE" end
UnitFactionGroup = function() return "Horde" end
GetRealmName = function() return "" end
local name
UnitFullName = function() return name end

PostfixDB = nil
assert(loadfile("Postfix/Core.lua"))("Postfix", ns)
local function fire(event, ...) handler(nil, event, ...) end

fire("ADDON_LOADED", "Postfix")
fire("PLAYER_LOGIN")
check(#messages == 0, "Early identity reads stay silent while the client is still loading")
fire("PLAYER_ENTERING_WORLD")
check(#messages == 1 and messages[1]:find("Charakter", 1, true), "Unreadable identity after entering the world is reported")
fire("PLAYER_ENTERING_WORLD")
check(#messages == 1, "The warning is shown only once per session")
check(initialized == 0 and ns.current == nil, "Postfix stays inactive without a verified identity")

name = "Tan Grollhuf"
GetRealmName = function() return "Nachtwacht" end
fire("PLAYER_ENTERING_WORLD")
check(initialized == 1 and ns.current and ns.current.name == "Tan Grollhuf", "A later readable identity still initializes")
check(#messages == 1, "Successful initialization adds no warning")

print("Core identity: " .. tests .. " assertions passed")
