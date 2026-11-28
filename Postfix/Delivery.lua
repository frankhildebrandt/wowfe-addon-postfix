local _, ns = ...
local D = {}
ns.Delivery = D

local MAIL_LIMIT = 12
-- Approximate timer pacing of AutoSend: one attachment step and one confirmed letter.
local ATTACH_SECONDS, MAIL_SECONDS = 0.3, 1.5
local ITEM_MAIL_DELAY = 3600

-- Characters of the same WoW account receive mail instantly.
function D.IsOwnCharacter(db, contact)
    if type(contact) ~= "table" then return false end
    if contact.own == true then return true end
    return type(db) == "table" and type(db.characters) == "table" and db.characters[contact.key] ~= nil
end

-- Returns letters, local send duration and server delivery delay in seconds.
-- Letters with items or COD to other accounts take one hour; text and gold are instant.
function D.Estimate(db, contact, stacks)
    stacks = math.max(0, math.floor(tonumber(stacks) or 0))
    local mails = math.max(1, math.ceil(stacks / MAIL_LIMIT))
    local own = D.IsOwnCharacter(db, contact)
    return {
        mails = mails, own = own,
        sendSeconds = math.ceil(stacks * ATTACH_SECONDS + mails * MAIL_SECONDS),
        deliverySeconds = (own or stacks == 0) and 0 or ITEM_MAIL_DELAY,
    }
end

local function duration(seconds)
    if seconds < 60 then return "ca. " .. seconds .. " Sek." end
    if seconds < 3600 then return "ca. " .. math.ceil(seconds / 60) .. " Min." end
    return "ca. " .. math.floor(seconds / 3600 + 0.5) .. " Std."
end

-- One status line for the mail panels, e.g. "2 Briefe · Versand ca. 9 Sek. · Zustellung sofort".
function D.Describe(db, contact, stacks)
    if not contact or (tonumber(stacks) or 0) < 1 then return "" end
    local estimate = D.Estimate(db, contact, stacks)
    local delivery = estimate.deliverySeconds == 0 and "sofort" or duration(estimate.deliverySeconds)
    return estimate.mails .. (estimate.mails == 1 and " Brief" or " Briefe")
        .. " · Versand " .. duration(estimate.sendSeconds)
        .. " · Zustellung " .. delivery .. (estimate.own and " (eigener Account)" or "")
end
