local _, ns = ...

-- Auctionator's disenchant breakdown on Forever. With Auctionator's
-- "disenchant value" tooltip option on, holding Shift should list what an
-- item disenchants into, but Auctionator counts Forever as retail and skips
-- that list there, even though it loads the data for it. This adds the
-- list under Auctionator's Disenchant line, one line per material:
-- Auctionator's data has one entry per amount ("37.5% 1 Dream Dust",
-- "37.5% 2 Dream Dust"), shown here as "75% 1-2 Dream Dust". It stays off
-- when Auctionator is missing, and if Auctionator stops treating Forever
-- as retail (likely how they would fix it), so the list never shows twice.

local A = _G.Auctionator
local C = A and A.Constants
if not (A and C and A.Tooltip and A.Tooltip.ShowTipWithPricingDBKey and A.Enchant and A.Enchant.DisenchantStatus and A.Config
        and C.IsRetail and C.DisenchantingProbability and C.DisenchantingProbabilityKeys) then
    return
end

local GetDetailedItemLevelInfo = C_Item.GetDetailedItemLevelInfo or _G.GetDetailedItemLevelInfo

-- The data row for this item: { low ilvl, high ilvl, then repeating
-- chance %, amount, material item ID }.
local function Row(classID, quality, itemLevel)
    local keys = C.DisenchantingProbabilityKeys
    for _, row in ipairs((C.DisenchantingProbability[classID] or {})[quality] or {}) do
        if itemLevel >= row[keys.LOW] and itemLevel <= row[keys.HIGH] then
            return row
        end
    end
end

-- One { chance, low, high, itemID } per material, in the data's order.
local function Materials(row)
    local list, byItem = {}, {}
    for i = C.DisenchantingProbabilityKeys.PROBABILITIES, #row - 2, 3 do
        local chance, amount, itemID = row[i], row[i + 1], row[i + 2]
        if chance > 0 then
            local material = byItem[itemID]
            if material then
                material.chance = material.chance + chance
                material.low, material.high = math.min(material.low, amount), math.max(material.high, amount)
            else
                material = { chance = chance, low = amount, high = amount, itemID = itemID }
                byItem[itemID] = material
                list[#list + 1] = material
            end
        end
    end
    return list
end

local function Line(material)
    local name = C_Item.GetItemInfo(material.itemID) or (C.DisenchantingItemName or {})[material.itemID] or "?"
    local amount = material.low == material.high and material.low or (material.low .. "-" .. material.high)
    return ("  %s %s %s"):format(WHITE_FONT_COLOR:WrapTextInColorCode(ns.Fmt(material.chance) .. "%"), amount, name)
end

local function AddBreakdown(tooltip, _, itemLink)
    if not (IsShiftKeyDown() and itemLink and A.Config.Get(A.Config.Options.ENCHANT_TOOLTIPS)) then
        return
    end
    local itemInfo = { C_Item.GetItemInfo(itemLink) }
    if #itemInfo == 0 or not A.Enchant.DisenchantStatus(itemInfo).isDisenchantable then
        return
    end
    local row = Row(itemInfo[12], itemInfo[3], GetDetailedItemLevelInfo(itemLink) or itemInfo[4])
    for _, material in ipairs(row and Materials(row) or {}) do
        tooltip:AddLine(Line(material))
    end
end

hooksecurefunc(A.Tooltip, "ShowTipWithPricingDBKey", function(...)
    local ok, err = pcall(AddBreakdown, ...)
    if not ok then
        ns.Print("disenchant breakdown failed: " .. tostring(err))
    end
end)
