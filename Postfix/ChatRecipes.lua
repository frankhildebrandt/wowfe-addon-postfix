local _, ns = ...
local R = {}
ns.ChatRecipes = R

-- CHANNEL includes every joined public/custom channel, independent of chat tabs.
R.events = {
    "CHAT_MSG_CHANNEL", "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER",
    "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
    "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING",
    "CHAT_MSG_GUILD", "CHAT_MSG_OFFICER", "CHAT_MSG_INSTANCE_CHAT",
    "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_COMMUNITIES_CHANNEL",
    "CHAT_MSG_EMOTE", "CHAT_MSG_TEXT_EMOTE", "CHAT_MSG_TRADESKILLS",
    "CHAT_MSG_BATTLEGROUND", "CHAT_MSG_BATTLEGROUND_LEADER",
}
local monitored = {}
for _, event in ipairs(R.events) do monitored[event] = true end

local function publicString(value)
    return not (issecretvalue and issecretvalue(value)) and type(value) == "string"
end

local function cleanName(value)
    if not publicString(value) or value:find("[|%c]") then return nil end
    value = value:match("^%s*(.-)%s*$")
    return value ~= "" and value or nil
end

local function guidKey(value)
    if not publicString(value) then return nil end
    if value:match("^Player%-%d+%-%x+$") then return value:lower() end
    value = value:gsub("^0[xX]", "")
    if #value == 16 and value:match("^%x+$") then return value:lower() end
end

-- Store the native link, never pretend that a link is a scanned recipe list.
function R.Parse(message)
    local books = {}
    if not publicString(message) then return books end
    for start, payload, label in message:gmatch("()|H(trade:[^|]+)|h%[([^|%c]+)%]|h") do
        local guid, spell, skill = payload:match("^trade:([^:]+):(%d+):(%d+)$")
        local rank, maxRank
        if not guidKey(guid) then
            spell, rank, maxRank, guid = payload:match("^trade:(%d+):(%d+):(%d+):([^:]+):[%w+/=:]+$")
            skill = nil
        end
        local escaped = #(message:sub(1, start - 1):match("|*$")) % 2 == 1
        if not escaped and guidKey(guid) and tonumber(spell) and tonumber(spell) > 0 then
            books[#books + 1] = {
                guid = guid, spellID = tonumber(spell), skillLineID = tonumber(skill),
                rank = tonumber(rank), maxRank = tonumber(maxRank), name = label,
                link = "|cffffd000|H" .. payload .. "|h[" .. label .. "]|h|r",
            }
        end
    end
    return books
end

function R.OnEvent(event, message, sender, ...)
    if not monitored[event] or not ns.db or not ns.current then return false end
    -- In the normal chat payload GUID is argument 12 (argument 10 here).
    local senderGUID = select(10, ...)
    if event == "CHAT_MSG_WHISPER_INFORM" then
        sender = ns.current.name
        senderGUID = UnitGUID and UnitGUID("player")
    end
    sender = cleanName(sender)
    if not sender or not guidKey(senderGUID) then return false end
    local changed = false
    for _, book in ipairs(R.Parse(message)) do
        -- A forwarded book must never become a profession of the forwarding player.
        if guidKey(book.guid) == guidKey(senderGUID) then
            local realmID = (ns.current.realmID and tonumber(senderGUID:match("^Player%-(%d+)%-"))) or ns.current.realmID
            local realm = ns.current.realm
            if realmID and ns.current.realmID and realmID ~= ns.current.realmID then realm = tostring(realmID) end
            local key = ns.Model.CharacterKey(sender, realm, realmID)
            local contact = ns.db.recipeBooks[key] or {
                key = key, name = sender, realm = realm, realmID = realmID,
                books = {},
            }
            -- Incoming chat can cross faction boundaries; do not infer a faction.
            local id = tostring(book.skillLineID or ("spell:" .. book.spellID))
            book.seenAt = GetServerTime and GetServerTime() or time()
            contact.books[id] = book
            ns.db.recipeBooks[key] = contact
            changed = true
        end
    end
    return changed
end

function R.Show(contact)
    local books = {}
    for _, book in pairs(contact and contact.books or {}) do books[#books + 1] = book end
    table.sort(books, function(a, b) return a.name < b.name end)
    for _, book in ipairs(books) do
        -- Re-validate persisted links before emitting active chat markup.
        local parsed = R.Parse(book.link)
        if #parsed == 1 then
            DEFAULT_CHAT_FRAME:AddMessage("|cffefc76aPostfix:|r " .. ns.Model.DisplayText(contact.name) .. " · " .. parsed[1].link)
        end
    end
    return #books
end
