local _, ns = ...
local P = {}
ns.RecipePackages = P
local requestedNames = {}

function P.RecipeLink(recipe)
    if type(recipe.link) == "string" and recipe.link:find("|H", 1, true) then return recipe.link end
    if C_TradeSkillUI and C_TradeSkillUI.GetRecipeLink then
        local ok, link = pcall(C_TradeSkillUI.GetRecipeLink, recipe.recipeID)
        if ok and type(link) == "string" and link:find("|H", 1, true) then return link end
    end
    -- Recipe IDs are crafting spell IDs; old snapshots can use the native
    -- enchant hyperlink until the recipient's next profession scan.
    return "|cffffd100|Henchant:" .. recipe.recipeID .. "|h["
        .. tostring(recipe.name):gsub("|", "||") .. "]|h|r"
end

local function itemName(id, inventoryNames)
    if inventoryNames[id] then return inventoryNames[id] end
    if C_Item and C_Item.GetItemInfo then
        local ok, name = pcall(C_Item.GetItemInfo, id)
        if ok and type(name) == "string" and name ~= "" then return name end
    end
    if not requestedNames[id] and C_Item and C_Item.RequestLoadItemDataByID then
        requestedNames[id] = true
        pcall(C_Item.RequestLoadItemDataByID, id)
    end
    return "Gegenstandsname wird geladen …"
end

local function shortText(value, limit)
    local result, count = {}, 0
    for character in value:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        count = count + 1
        if count > limit then return table.concat(result) .. "…" end
        result[#result + 1] = character
    end
    return table.concat(result)
end

-- Skill-up recipes first (orange, yellow, green), then unknown, then grey.
local function difficultyOrder(recipe)
    local value = recipe.difficulty
    if type(value) ~= "number" then return 3 end
    return value == 3 and 4 or value
end

-- Lists stored recipes of the contact, grouped by profession and sorted by
-- skill-up value, then label. Entries carry the profession rank for headers.
function P.List(contact, query)
    local result = {}
    query = (query or ""):lower()
    for _, profession in ipairs(contact and contact.professions or {}) do
        local snapshot = contact.recipes and (contact.recipes[profession.skillLineID] or contact.recipes[tostring(profession.skillLineID)])
        for _, recipe in pairs(snapshot and snapshot.details or {}) do
            local label = (profession.name or "Beruf") .. " · " .. recipe.name
            if label:lower():find(query, 1, true) then
                result[#result + 1] = { recipe = recipe, label = label, profession = profession.name or "Beruf",
                    professionID = profession.skillLineID,
                    professionIcon = profession.icon or "Interface\\Icons\\INV_Misc_Book_09",
                    rank = profession.rank, maxRank = profession.maxRank,
                    link = P.RecipeLink(recipe) }
            end
        end
    end
    table.sort(result, function(a, b)
        if a.profession ~= b.profession then return a.profession < b.profession end
        if a.professionID ~= b.professionID then return (a.professionID or 0) < (b.professionID or 0) end
        local left, right = difficultyOrder(a.recipe), difficultyOrder(b.recipe)
        if left ~= right then return left < right end
        if a.label == b.label then return a.recipe.recipeID < b.recipe.recipeID end
        return a.label < b.label
    end)
    return result
end

function P.Money(gold, silver, copper)
    local values = {}
    for i, value in ipairs({ gold or "", silver or "", copper or "" }) do
        if value == "" then value = "0" end
        if not tostring(value):match("^%d+$") then return nil end
        values[i] = tonumber(value)
    end
    if values[1] > 999999 or values[2] > 99 or values[3] > 99 then return nil end
    return values[1] * 10000 + values[2] * 100 + values[3]
end

function P.FormatMoney(value)
    return math.floor(value / 10000) .. " Gold " .. math.floor(value / 100) % 100 .. " Silber " .. value % 100 .. " Kupfer"
end

-- A residual flow network prevents overlapping alternative slots from consuming
-- the same inventory twice, and can reassign a flexible slot to a different item.
function P.Plan(contact, entry, crafts, money, note)
    if not entry or not entry.recipe then return nil, "Bitte ein Rezept auswählen." end
    local recipe = entry.recipe
    if recipe.unavailable then return nil, recipe.unavailable end
    crafts = tonumber(crafts)
    if not crafts or crafts < 1 or crafts > 999 or crafts % 1 ~= 0 then return nil, "Herstellungen: ganze Zahl von 1 bis 999 eingeben." end
    if type(money) ~= "number" or money < 0 or money % 1 ~= 0 then return nil, "Bitte einen gültigen Geldbetrag eingeben." end
    local rule = { items = {} }
    for _, slot in ipairs(recipe.slots) do
        for _, id in ipairs(slot.alternatives) do rule.items[id] = true end
    end
    local scan = ns.Inventory.Scan(contact, rule)
    local inventory, available, names = {}, {}, {}
    for _, group in ipairs(scan.groups) do
        for _, item in ipairs(group.items) do
            inventory[#inventory + 1] = item
            available[item.itemID] = (available[item.itemID] or 0) + item.count
            names[item.itemID] = item.name
        end
    end
    local graph = {}
    local function edge(a, b, capacity)
        graph[a], graph[b] = graph[a] or {}, graph[b] or {}
        local forward, reverse = { to = b, capacity = capacity }, { to = a, capacity = 0 }
        forward.reverse, reverse.reverse = reverse, forward
        table.insert(graph[a], forward); table.insert(graph[b], reverse)
        return forward
    end
    local supplies, demands, required = {}, {}, 0
    for id, count in pairs(available) do supplies[id] = edge("source", "item" .. id, count) end
    for index, slot in ipairs(recipe.slots) do
        local quantity = slot.quantity * crafts
        required = required + quantity
        demands[index] = edge("slot" .. index, "sink", quantity)
        for _, id in ipairs(slot.alternatives) do edge("item" .. id, "slot" .. index, quantity) end
    end
    local flow = 0
    while true do
        local queue, previous, index = { "source" }, { source = true }, 1
        while queue[index] and not previous.sink do
            local node = queue[index]; index = index + 1
            for _, link in ipairs(graph[node] or {}) do
                if link.capacity > 0 and not previous[link.to] then
                    previous[link.to] = { node = node, link = link }; queue[#queue + 1] = link.to
                end
            end
        end
        if not previous.sink then break end
        local node, amount = "sink", math.huge
        while node ~= "source" do amount = math.min(amount, previous[node].link.capacity); node = previous[node].node end
        node = "sink"
        while node ~= "source" do
            local link = previous[node].link
            link.capacity = link.capacity - amount; link.reverse.capacity = link.reverse.capacity + amount
            node = previous[node].node
        end
        flow = flow + amount
    end
    local plan = { items = {}, rule = rule, money = money, complete = flow == required and not scan.pending, lines = {} }
    local needed = {}
    for id, supply in pairs(supplies) do needed[id] = supply.reverse.capacity end
    for _, item in ipairs(inventory) do
        local count = math.min(needed[item.itemID] or 0, item.count)
        if count > 0 then
            local record = {}
            for k, v in pairs(item) do record[k] = v end
            record.sourceCount, record.count = item.count, count
            plan.items[#plan.items + 1] = record
            needed[item.itemID] = needed[item.itemID] - count
            plan.lines[#plan.lines + 1] = count .. "x " .. item.name
        end
    end
    for index, demand in ipairs(demands) do
        if demand.capacity > 0 then
            local alternatives = {}
            for _, id in ipairs(recipe.slots[index].alternatives) do alternatives[#alternatives + 1] = itemName(id, names) end
            plan.lines[#plan.lines + 1] = "Fehlt: " .. demand.capacity .. "x " .. table.concat(alternatives, " / ")
        end
    end
    if scan.pending then plan.lines[#plan.lines + 1] = "Gegenstandsdaten werden noch geladen." end
    plan.subject = "Auftrag: " .. crafts .. "x " .. shortText(recipe.name, 36)
    plan.body = "Bitte " .. crafts .. "x das Rezept „" .. shortText(recipe.name, 80) .. "“ herstellen."
        .. "\nDie beiliegenden Materialien sind für diesen Auftrag."
        .. "\nGeld für den Auftrag: " .. P.FormatMoney(money) .. "."
        .. (money > 0 and " Bei mehreren Briefen liegt es einmalig im ersten Brief bei." or "")
        .. ((note or "") ~= "" and ("\n\n" .. shortText(note, 200)) or "")
    return plan
end
