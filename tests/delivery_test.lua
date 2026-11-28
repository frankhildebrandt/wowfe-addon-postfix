local ns = {}
assert(loadfile("Postfix/Delivery.lua"))("Postfix", ns)
local D, tests = ns.Delivery, 0
local function check(condition, message) tests = tests + 1; assert(condition, message) end

local db = { characters = { ["93:alva"] = { key = "93:alva" } } }
local alt, friend = { key = "93:alva", name = "Alva" }, { key = "93:fremd", name = "Fremd" }

check(D.IsOwnCharacter(db, alt) and not D.IsOwnCharacter(db, friend), "Stored characters belong to the account")
check(D.IsOwnCharacter(nil, { key = "x", own = true }), "DataStore alts are marked as own contacts")
check(not D.IsOwnCharacter(db, nil), "Missing contact is not own")

local estimate = D.Estimate(db, alt, 13)
check(estimate.mails == 2 and estimate.deliverySeconds == 0 and estimate.own, "Own alts get instant delivery")
check(estimate.sendSeconds == math.ceil(13 * 0.3 + 2 * 1.5), "Send time counts attachments and letters")
check(D.Estimate(db, friend, 1).deliverySeconds == 3600, "Item mail to other accounts takes one hour")
check(D.Estimate(db, friend, 0).deliverySeconds == 0, "Letters without items arrive instantly")

check(D.Describe(db, alt, 13) == "2 Briefe · Versand ca. 7 Sek. · Zustellung sofort (eigener Account)",
    "Own alt summary: " .. D.Describe(db, alt, 13))
check(D.Describe(db, friend, 12) == "1 Brief · Versand ca. 6 Sek. · Zustellung ca. 1 Std.",
    "Foreign summary: " .. D.Describe(db, friend, 12))
check(D.Describe(db, friend, 0) == "" and D.Describe(db, nil, 3) == "", "Nothing selected: no summary")
check(D.Describe(db, friend, 400):find("Versand ca. 3 Min.", 1, true), "Long queues are shown in minutes")

print("Delivery: " .. tests .. " assertions passed")
