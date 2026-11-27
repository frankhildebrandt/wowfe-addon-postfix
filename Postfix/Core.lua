local addonName, ns = ...
local events = CreateFrame("Frame")
local initialized, professionOpen = false, false
local pending = {}
local sendHooked, recentPending = false, nil

local function hookRecentRecipients()
    if sendHooked or type(SendMail) ~= "function" or type(hooksecurefunc) ~= "function" then return end
    hooksecurefunc("SendMail", function(recipient)
        recentPending = nil
        if ns.Automation and ns.Automation.IsRunning and ns.Automation.IsRunning() then return end
        if type(issecretvalue) == "function" and issecretvalue(recipient) then return end
        if type(recipient) == "string" and recipient ~= "" then recentPending = recipient end
    end)
    sendHooked = true
end

local function say(message)
    DEFAULT_CHAT_FRAME:AddMessage("|cffefc76aPostfix:|r " .. message)
end

local function later(key, callback)
    if pending[key] then return end
    pending[key] = true
    C_Timer.After(0.2, function()
        pending[key] = nil
        if initialized then callback() end
    end)
end

local function updateStatus()
    local contact = ns.selected
    local message = "Empfänger wählen · Twinks zuerst, dann Freunde und Gilde."
    if contact then
        if ns.Model.HasRecipeData(contact) then
            local missing = 0
            for _, profession in ipairs(contact.professions or {}) do
                if not (contact.recipes and contact.recipes[profession.skillLineID]) then missing = missing + 1 end
            end
            message = contact.name .. ": passende Berufsgegenstände werden in der Versandtasche angezeigt."
            if missing > 0 then message = message .. " Weitere Berufe noch nicht eingelesen." end
        elseif ns.db.characters[contact.key] then
            message = contact.name .. ": Berufsgruppen verfügbar; für genaue Rezeptzutaten die Berufsfenster öffnen."
        else
            message = contact.name .. ": keine Rezeptdaten bekannt."
        end
    end
    ns.MailUI.SetStatus(message)
end

function ns.RecipientEdited(text, userInput)
    if not initialized then return end
    if ns.AutoSend and ns.AutoSend.RecipientEdited(text, userInput) then return end
    ns.selected = ns.mailOpen and ns.Model.FindContact(ns.db, ns.current, text) or nil
    updateStatus()
    ns.Bags.Refresh()
    if ns.SuggestionsUI then ns.SuggestionsUI.Refresh() end
end

function ns.SelectRecipient(contact)
    if not SendMailNameEditBox then return end
    SendMailNameEditBox:SetText(contact.mailName or contact.name)
    -- Also works if an EditBox implementation does not fire OnTextChanged.
    ns.RecipientEdited(SendMailNameEditBox:GetText())
end

local function refreshSelection()
    ns.RecipientEdited(SendMailNameEditBox and SendMailNameEditBox:GetText() or "")
    ns.MailUI.Refresh()
end

local function captureCharacter()
    local character = ns.Professions.ReadCharacter()
    if character then
        ns.Model.MigrateCharacter(ns.db, character)
        ns.current = ns.Model.SaveCharacter(ns.db, character)
    end
end

local function splitName(fullName)
    if not fullName or fullName == "" then return nil end
    -- Forever character names include surnames, which may contain hyphens.
    -- Social APIs supply the complete name; the realm comes from our scope.
    return fullName, ns.current.realm
end

local bnetRosterReady = false
local friendsEmptyAllowed, bnetEmptyAllowed = false, false

local function readableFriendValue(value)
    if type(issecretvalue) == "function" and issecretvalue(value) then return false end
    return type(value) ~= "table" or type(issecrettable) ~= "function" or not issecrettable(value)
end

local function readFriendAPI(api, ...)
    if type(api) ~= "function" then return nil end
    local success, result = pcall(api, ...)
    if success and readableFriendValue(result) then return result end
end

local function captureFriends(allowEmpty, allowEmptyBNet)
    if InCombatLockdown() then return end
    if C_ChatInfo and readFriendAPI(C_ChatInfo.InChatMessagingLockdown) then return end
    local previous = ns.db.socials[ns.current.key]
    previous = previous and previous.friends or {}
    local contacts, byName = {}, {}
    local function remember(contact, gameFriend)
        local key = ns.Model.CharacterKey(contact.name, contact.realm)
        local saved = byName[key]
        if not saved then
            saved = {
                name = contact.name, realm = contact.realm, realmID = contact.realmID, class = contact.class,
                faction = contact.faction, bnetAccountID = not gameFriend and contact.bnetAccountID or nil,
            }
            byName[key] = saved
            contacts[#contacts + 1] = saved
        end
        saved.gameFriend = saved.gameFriend or gameFriend or nil
        if not gameFriend then saved.bnetAccountID = contact.bnetAccountID or saved.bnetAccountID end
    end

    local legacy, legacyComplete = {}, false
    if C_FriendList then
        local count = readFriendAPI(C_FriendList.GetNumFriends)
        if type(count) == "number" and count >= 0 and (count > 0 or allowEmpty) then
            legacyComplete = true
            for index = 1, count do
                local friend = readFriendAPI(C_FriendList.GetFriendInfoByIndex, index)
                local fullName = friend and friend.name
                if not readableFriendValue(fullName) or type(fullName) ~= "string" or fullName == "" then
                    legacyComplete = false
                    break
                end
                local name, realm = splitName(fullName)
                legacy[#legacy + 1] = { name = name, realm = realm }
            end
        end
    end
    if legacyComplete then
        for _, contact in ipairs(legacy) do remember(contact, true) end
    else
        for _, contact in ipairs(previous) do
            if not contact.bnetAccountID or contact.gameFriend then remember(contact, true) end
        end
    end

    local accounts, accountIDs, bnetComplete = {}, {}, false
    local connected = readFriendAPI(BNConnected)
    if connected == nil then connected = readFriendAPI(BNFeaturesEnabledAndConnected) end
    local bnet = C_BattleNet
    if bnet and connected == true and type(bnet.GetFriendAccountInfo) == "function"
        and readFriendAPI(bnet.IsBattleNetFriendsListEnabled) ~= false
        and readFriendAPI(bnet.IsBattleNetFriendsListSupported) ~= false then
        local count = readFriendAPI(BNGetNumFriends)
        if type(count) == "number" and count >= 0 and (count > 0 or allowEmptyBNet) then
            bnetComplete = true
            for index = 1, count do
                local account = readFriendAPI(bnet.GetFriendAccountInfo, index)
                local id, isFriend = account and account.bnetAccountID, account and account.isFriend
                if not readableFriendValue(id) or type(id) ~= "number"
                    or not readableFriendValue(isFriend) or isFriend ~= true then
                    bnetComplete = false
                    break
                end
                accountIDs[id] = true
                accounts[#accounts + 1] = { index = index, id = id, game = account.gameAccountInfo }
            end
            if bnetComplete and allowEmptyBNet then bnetRosterReady = true end
        end
    end
    local function blocked(id)
        return readFriendAPI(BNIsBlocked, id) == true
    end
    local blockedRemoved = false
    for _, contact in ipairs(previous) do
        local id = contact.bnetAccountID
        if id then
            if blocked(id) then
                blockedRemoved = true
            elseif not bnetComplete or not bnetRosterReady or accountIDs[id] then
                remember(contact)
            end
        end
    end
    if bnetComplete then
        local realmID = readFriendAPI(GetRealmID)
        local function rememberGame(game, accountID)
            if not readableFriendValue(game) or type(game) ~= "table" then return end
            for _, field in ipairs({ "clientProgram", "isOnline", "isAppearOffline", "wowProjectID",
                "characterName", "realmName", "realmID", "factionName", "isInCurrentRegion", "classFilename" }) do
                if not readableFriendValue(game[field]) then return end
            end
            -- Forever and Retail share WOW_PROJECT_ID. Realm IDs additionally separate their realms.
            if game.clientProgram ~= (BNET_CLIENT_WOW or "WoW") or game.isOnline ~= true
                or game.isAppearOffline or game.wowProjectID ~= WOW_PROJECT_ID or not WOW_PROJECT_ID
                or type(realmID) ~= "number" or realmID <= 0 or game.realmID ~= realmID
                or game.isInCurrentRegion ~= true or game.factionName ~= ns.current.faction
                or type(game.characterName) ~= "string" or game.characterName == ""
                or type(game.realmName) ~= "string" or game.realmName == "" then return end
            if ns.current.realm ~= tostring(realmID)
                and ns.Model.CharacterKey("_", game.realmName) ~= ns.Model.CharacterKey("_", ns.current.realm) then return end
            remember({
                name = game.characterName, realm = game.realmName, realmID = game.realmID, faction = game.factionName,
                class = game.classFilename, bnetAccountID = accountID,
            })
        end
        for _, account in ipairs(accounts) do
            if not blocked(account.id) then
                rememberGame(account.game, account.id)
                local count = readFriendAPI(bnet.GetFriendNumGameAccounts, account.index)
                if type(count) == "number" then
                    for index = 1, count do
                        rememberGame(readFriendAPI(bnet.GetFriendGameAccountInfo, account.index, index), account.id)
                    end
                end
            end
        end
    end
    if not legacyComplete and not bnetComplete and not blockedRemoved then return end
    ns.Model.SaveSocial(ns.db, ns.current.key, "friends", contacts)
    refreshSelection()
end

local function queueFriends(allowEmpty, allowEmptyBNet)
    friendsEmptyAllowed = friendsEmptyAllowed or allowEmpty or false
    bnetEmptyAllowed = bnetEmptyAllowed or allowEmptyBNet or false
    later("friends", function()
        local legacyReady, bnetReady = friendsEmptyAllowed, bnetEmptyAllowed
        friendsEmptyAllowed, bnetEmptyAllowed = false, false
        captureFriends(legacyReady, bnetReady)
    end)
end

local function captureGuild()
    if InCombatLockdown() then return end
    if not IsInGuild() then
        ns.Model.SaveSocial(ns.db, ns.current.key, "guild", {})
        refreshSelection()
        return
    end
    local contacts = {}
    local club = C_Club
    local clubID = club and club.GetGuildClubId and club.GetGuildClubId()
    if clubID and club.GetClubMembers and club.GetMemberInfo then
        -- The modern roster includes offline members without changing UI filters.
        if club.AreMembersReady and not club.AreMembersReady(clubID) then return end
        local members = club.GetClubMembers(clubID)
        if not members or (issecrettable and issecrettable(members)) or #members == 0 then return end
        for _, memberID in ipairs(members) do
            if issecretvalue and issecretvalue(memberID) then return end
            local info = club.GetMemberInfo(clubID, memberID)
            if not info or (issecrettable and issecrettable(info))
                or (issecretvalue and issecretvalue(info.name)) then return end
            local name, realm = splitName(info.name)
            if not name then return end
            contacts[#contacts + 1] = { name = name, realm = realm, faction = ns.current.faction }
        end
    else
        local total = GetNumGuildMembers()
        if not total or total == 0 then return end
        for index = 1, total do
            local fullName, _, _, _, _, _, _, _, _, _, class = GetGuildRosterInfo(index)
            local name, realm = splitName(fullName)
            if not name then return end
            contacts[#contacts + 1] = {
                name = name, realm = realm, class = class, faction = ns.current.faction,
            }
        end
    end
    ns.Model.SaveSocial(ns.db, ns.current.key, "guild", contacts)
    refreshSelection()
end

local function requestSocial()
    if InCombatLockdown() then return end
    if C_FriendList and C_FriendList.ShowFriends then C_FriendList.ShowFriends() end
    if IsInGuild() and C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
    if C_BattleNet and type(BNGetNumFriends) == "function" then queueFriends(false, false) end
end

local function scanProfession(report)
    captureCharacter()
    local success, message = ns.Professions.Scan(ns.current)
    if success then refreshSelection() end
    if report then say(message) end
end

local identityWarned = false

-- Tells the player once that Postfix stays inactive; otherwise it fails silently.
local function warnUnreadableIdentity()
    if identityWarned then return end
    identityWarned = true
    say("Charakter konnte nicht eindeutig gelesen werden (Name, Realm, Klasse oder Fraktion). Postfix bleibt inaktiv; bitte /reload versuchen.")
end

-- Starts every feature once a verified character identity is available.
-- Pass report = true at the last login event, when a missing identity is final.
local function initialize(report)
    if initialized then return end
    PostfixDB = ns.Model.NewDatabase(PostfixDB)
    ns.db = PostfixDB
    captureCharacter()
    if not ns.current then
        if report then warnUnreadableIdentity() end
        return
    end
    initialized = true
    hookRecentRecipients()
    ns.mailOpen = false
    ns.Bags.Initialize()
    ns.MailUI.Initialize()
    if ns.SuggestionsUI then ns.SuggestionsUI.Initialize() end
    if ns.SettingsUI then ns.SettingsUI.Initialize() end
    updateStatus()
    captureFriends(false)
    requestSocial()
end

SLASH_POSTFIX1 = "/postfix"
SlashCmdList.POSTFIX = function(input)
    if not initialized then initialize() end
    if not initialized then return end
    local verb, recipeQuery = (input or ""):match("^%s*(%S+)%s*(.-)%s*$")
    if verb and verb:lower() == "rezepte" and ns.ChatRecipes then
        local count = 0
        for _, contact in ipairs(ns.Model.FindRecipeBooks(ns.db, recipeQuery)) do
            count = count + ns.ChatRecipes.Show(contact)
        end
        if count == 0 then say("Keine passenden Rezeptbücher gespeichert.") end
        return
    end
    local command = (input or ""):match("^%s*(.-)%s*$"):lower()
    if command == "scan" then
        scanProfession(true)
    elseif command == "status" then
        local own, scanned = 0, 0
        for _, character in pairs(ns.db.characters) do
            own = own + 1
            for _ in pairs(character.recipes or {}) do scanned = scanned + 1 end
        end
        local version, build, _, interface = GetBuildInfo()
        say(own .. " Charaktere, " .. scanned .. " Berufsaufzeichnungen. Client " .. version .. " (" .. build .. "), Interface " .. interface .. ".")
        say("Aktuell: " .. ns.Model.DisplayText(ns.current.name .. " · " .. ns.Model.DescribeProfessions(ns.current)))
        if ns.Altoholic then
            say(type(DataStore) == "table" and ("Altoholic/DataStore: " .. #ns.Altoholic.GetContacts(ns.current)
                .. " Charakterdatensätze auf diesem Realm.") or "Altoholic/DataStore ist nicht geladen.")
        end
        if ns.Automation then
            local settings, active = ns.Automation.GetSettings(), 0
            for _, rule in ipairs(settings.rules) do if rule.enabled then active = active + 1 end end
            say("Autoversand: " .. (settings.enabled and "eingeschaltet" or "ausgeschaltet")
                .. " · " .. active .. "/" .. #settings.rules .. " Regeln aktiv.")
            local status = ns.Automation.GetStatus()
            say(status ~= "" and status or "Automation wurde in dieser Sitzung noch nicht gestartet.")
        end
    elseif command == "automation" or command == "automationen" or command == "config" then
        if ns.AutomationUI then ns.AutomationUI.Toggle() end
    elseif command == "settings" or command == "options" or command == "optionen" then
        if not (ns.SettingsUI and ns.SettingsUI.Open()) and ns.AutomationUI then ns.AutomationUI.Toggle() end
    else
        say("Am Briefkasten im Reiter „Post senden“ den Pfeil neben „An“ öffnen; nach Name oder Beruf suchen.")
        say("Jeden Twink einmal einloggen und die Berufsfenster öffnen. /postfix scan liest erneut ein; /postfix status zeigt gespeicherte Daten.")
        say("/postfix rezepte [Name oder Beruf] zeigt gespeicherte Rezeptbücher als anklickbare Links.")
        say("Optionen → Add-ons → Postfix: /postfix settings oder /postfix automation öffnet Versandregeln und Händlerverkauf.")
    end
end

events:SetScript("OnEvent", function(_, event, arg1, ...)
    if event == "MAIL_SEND_SUCCESS" and initialized and recentPending then
        ns.Model.RecordRecentRecipient(ns.db, ns.current, recentPending)
        recentPending = nil
        if ns.SuggestionsUI then ns.SuggestionsUI.Refresh() end
    elseif event == "MAIL_FAILED" then recentPending = nil end
    if ns.AutoSend then ns.AutoSend.OnEvent(event, arg1, ...) end
    if event == "ADDON_LOADED" then
        if ns.Altoholic then ns.Altoholic.Invalidate() end
        if arg1 == addonName then
            PostfixDB = ns.Model.NewDatabase(PostfixDB)
            ns.db = PostfixDB
            -- Character skills are not guaranteed until PLAYER_LOGIN. Reading an
            -- empty early skill list would erase stored profession snapshots.
            if IsLoggedIn and IsLoggedIn() then initialize() end
        end
        if initialized then ns.MailUI.Initialize(); ns.Bags.Initialize() end
        if initialized and ns.SuggestionsUI then ns.SuggestionsUI.Initialize() end
        if initialized and ns.SettingsUI then ns.SettingsUI.Initialize() end
        if initialized then hookRecentRecipients() end
        if initialized and type(arg1) == "string" and arg1:match("^DataStore") then later("datastore", refreshSelection) end
        return
    end
    if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then initialize(event == "PLAYER_ENTERING_WORLD") end
    if not initialized then return end
    if ns.Altoholic and (event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD"
        or event == "SKILL_LINES_CHANGED" or event == "GET_ITEM_INFO_RECEIVED" or event:match("^TRADE_SKILL")) then
        ns.Altoholic.Invalidate()
    end
    if ns.ChatRecipes and ns.ChatRecipes.OnEvent(event, arg1, ...) then
        later("chatRecipes", refreshSelection)
    end
    if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
        later("character", function() captureCharacter(); refreshSelection() end)
        requestSocial()
    elseif event == "SKILL_LINES_CHANGED" then
        later("character", function()
            captureCharacter()
            if professionOpen then scanProfession(false) end
            refreshSelection()
        end)
    elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_DATA_SOURCE_CHANGED"
        or event == "TRADE_SKILL_LIST_UPDATE" or event == "TRADE_SKILL_DETAILS_UPDATE" then
        professionOpen = true
        later("recipes", function() if professionOpen then scanProfession(false) end end)
    elseif event == "TRADE_SKILL_CLOSE" then
        professionOpen = false
    elseif event == "MAIL_SHOW" then
        hookRecentRecipients()
        ns.mailOpen = true
        ns.MailUI.Initialize()
        ns.Bags.Initialize()
        if ns.SuggestionsUI then ns.SuggestionsUI.Initialize() end
        requestSocial()
        refreshSelection()
    elseif event == "MAIL_CLOSED" then
        ns.mailOpen, ns.selected = false, nil
        ns.MailUI.Close()
        ns.Bags.Clear()
        if ns.SuggestionsUI then ns.SuggestionsUI.Hide() end
        updateStatus()
    elseif event == "FRIENDLIST_UPDATE" then
        queueFriends(true, false)
    elseif event == "BN_FRIEND_LIST_SIZE_CHANGED" or event == "BN_FRIEND_INFO_CHANGED" then
        queueFriends(false, true)
    elseif event == "BN_CONNECTED" then
        bnetRosterReady = false
        queueFriends(false, false)
    elseif event == "BN_DISCONNECTED" then
        bnetRosterReady = false
    elseif event == "BN_FRIEND_ACCOUNT_ONLINE" or event == "BN_FRIEND_ACCOUNT_OFFLINE"
        or event == "BN_BLOCK_LIST_UPDATED" then
        queueFriends(false, false)
    elseif event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_GUILD_UPDATE"
        or event == "CLUB_MEMBERS_UPDATED" or event == "CLUB_MEMBER_ADDED"
        or event == "CLUB_MEMBER_REMOVED" or event == "CLUB_MEMBER_UPDATED" or event == "INITIAL_CLUBS_LOADED" then
        later("guild", captureGuild)
        if event == "PLAYER_GUILD_UPDATE" then requestSocial() end
    elseif event == "PLAYER_REGEN_DISABLED" then
        ns.Bags.Clear()
        ns.MailUI.Close()
        if ns.SuggestionsUI then ns.SuggestionsUI.Hide() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        requestSocial()
        refreshSelection()
    elseif event == "BAG_UPDATE_DELAYED" or event == "ITEM_LOCK_CHANGED" then
        later("bags", function()
            ns.Bags.Refresh()
            if ns.SuggestionsUI then ns.SuggestionsUI.Refresh() end
        end)
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        later("items", function()
            ns.Bags.Refresh()
            if ns.SuggestionsUI then ns.SuggestionsUI.Refresh() end
        end)
    end
    if ns.Automation then ns.Automation.OnEvent(event) end
    if ns.AutoSell then ns.AutoSell.OnEvent(event, arg1, ...) end
end)

for _, event in ipairs({
    "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "SKILL_LINES_CHANGED",
    "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
    "TRADE_SKILL_DETAILS_UPDATE", "TRADE_SKILL_CLOSE", "MAIL_SHOW", "MAIL_CLOSED",
    "FRIENDLIST_UPDATE", "GUILD_ROSTER_UPDATE", "PLAYER_GUILD_UPDATE",
    "BN_CONNECTED", "BN_DISCONNECTED", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_LIST_SIZE_CHANGED",
    "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE", "BN_BLOCK_LIST_UPDATED",
    "CLUB_MEMBERS_UPDATED", "CLUB_MEMBER_ADDED", "CLUB_MEMBER_REMOVED", "CLUB_MEMBER_UPDATED", "INITIAL_CLUBS_LOADED",
    "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "MAIL_SEND_INFO_UPDATE", "MAIL_SEND_SUCCESS", "MAIL_FAILED", "MAIL_LOCK_SEND_ITEMS", "MAIL_UNLOCK_SEND_ITEMS",
    "SEND_MAIL_MONEY_CHANGED", "SEND_MAIL_COD_CHANGED", "UI_ERROR_MESSAGE", "GET_ITEM_INFO_RECEIVED",
    "MERCHANT_SHOW", "MERCHANT_CLOSED", "MERCHANT_CONFIRM_TRADE_TIMER_REMOVAL",
}) do
    -- Forever can drop events between builds; do not abort addon loading for one.
    pcall(events.RegisterEvent, events, event)
end

if ns.ChatRecipes then
    for _, event in ipairs(ns.ChatRecipes.events) do
        pcall(events.RegisterEvent, events, event)
    end
end
