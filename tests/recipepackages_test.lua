local ns, n = {}, 0
local function check(value, message) n = n + 1; assert(value, message) end
assert(loadfile("Postfix/RecipePackages.lua"))("Postfix", ns)
local P = ns.RecipePackages
local recipe = { recipeID = 42, name = "Heiltrank", slots = {
    { quantity = 2, alternatives = { 1, 2 } }, { quantity = 1, alternatives = { 1 } },
} }
local contact = { professions = { { skillLineID = 171, name = "Alchemie" } }, recipes = { [171] = { details = { [42] = recipe } } } }
local items = {
    { bagID = 0, slot = 1, itemID = 1, name = "Kraut A", count = 2 },
    { bagID = 0, slot = 2, itemID = 2, name = "Kraut B", count = 20 },
}
local pending = false
ns.Inventory = { Scan = function(_, rule)
    check(rule.items[1] and rule.items[2] and not rule.items[3], "Scan only explicit recipe ingredients")
    return { groups = { { items = items } }, pending = pending }
end }
contact.professions[1].rank, contact.professions[1].maxRank = 40, 75
local grey = { recipeID = 43, name = "Antidot", difficulty = 3, slots = recipe.slots }
local orange = { recipeID = 44, name = "Zaubertrank", difficulty = 0, slots = recipe.slots }
contact.recipes[171].details[43], contact.recipes[171].details[44] = grey, orange
local sorted = P.List(contact, "")
check(sorted[1].recipe == orange and sorted[2].recipe == recipe and sorted[3].recipe == grey,
    "Skill-up recipes come first, unknown difficulty next, grey recipes last")
check(sorted[1].rank == 40 and sorted[1].maxRank == 75, "Entries carry the profession rank for the list header")
contact.recipes[171].details[43], contact.recipes[171].details[44] = nil, nil
local entry = P.List(contact, "alchemie")[1]
check(entry.recipe == recipe and #P.List(contact, "heil") == 1, "Browse professions and recipes")
check(#P.List(contact, "schmied") == 0 and #P.List(nil) == 0, "Missing data and empty search results")
local plan = assert(P.Plan(contact, entry, 2, 12345, "Bitte zurückschicken."))
check(plan.complete and #plan.items == 2, "Overlapping alternatives can be reassigned to fulfill recipe")
check(plan.items[1].count == 2 and plan.items[2].count == 4 and plan.items[2].sourceCount == 20, "Exact amounts for multiple crafts")
check(items[2].count == 20, "Planning does not mutate inventory")
check(plan.body:find("Heiltrank", 1, true) and plan.body:find("Bitte zurückschicken.", 1, true) and plan.body:find("1 Gold 23 Silber 45 Kupfer", 1, true), "Job, note and money in generated mail")
items[1].count = 1
plan = P.Plan(contact, entry, 2, 0)
check(not plan.complete and table.concat(plan.lines, " "):find("Fehlt:", 1, true), "Insufficient specific alternative shows shortage")
items[1].count = 2; pending = true
check(not P.Plan(contact, entry, 2, 0).complete, "Pending item data prevents incomplete mailing")
check(not P.Plan(contact, entry, 0, 0) and not P.Plan(contact, entry, 1.5, 0), "Reject invalid craft counts")
recipe.unavailable = "Unbekannt"
check(not P.Plan(contact, entry, 1, 0), "Incomplete schematics cannot be sent")
check(P.Money("1", "23", "45") == 12345 and P.Money("", "", "") == 0, "Optional amount uses copper precision")
check(not P.Money("-1", "", "") and not P.Money("1.5", "", "") and not P.Money("", "100", ""), "Reject negative fractional and overflowing amounts")
recipe.unavailable = nil
pending = false
items = {}
local loaded, requests = false, 0
C_Item = {
    GetItemInfo = function(id) if loaded then return id == 1 and "Friedensblume" or "Silberblatt" end end,
    RequestLoadItemDataByID = function() requests = requests + 1 end,
}
plan = P.Plan(contact, entry, 1, 0)
check(table.concat(plan.lines, " "):find("Gegenstandsname wird geladen", 1, true)
    and not table.concat(plan.lines, " "):find("Item 1", 1, true), "Uncached missing ingredients show a loading label rather than numeric item placeholders")
local requested = requests
P.Plan(contact, entry, 1, 0)
check(requested > 0 and requests == requested, "Missing item names are requested asynchronously once per ID")
loaded = true
plan = P.Plan(contact, entry, 1, 0)
check(table.concat(plan.lines, " "):find("Friedensblume", 1, true)
    and table.concat(plan.lines, " "):find("Silberblatt", 1, true), "Resolved names replace loading placeholders for every alternative")
check(P.RecipeLink(recipe):find("|Henchant:42", 1, true), "Old recipe snapshots receive a native crafting link from their existing recipe ID")
print("Recipe packages: " .. n .. " assertions passed")
