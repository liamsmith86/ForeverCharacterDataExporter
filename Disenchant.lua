local _, ns = ...

-- Auctionator's disenchant breakdown on Forever. With Auctionator's
-- "disenchant value" tooltip option on, holding Shift should list what an
-- item disenchants into, but Auctionator counts Forever as retail and skips
-- that list there, even though it loads the data for it. This adds the
-- list under Auctionator's Disenchant line. It stays off when Auctionator
-- is missing, and if Auctionator stops treating Forever as retail (likely
-- how they would fix it), so the list never shows twice.

local A = _G.Auctionator
if not (A and A.Tooltip and A.Tooltip.ShowTipWithPricingDBKey and A.Enchant and A.Enchant.GetDisenchantBreakdown
        and A.Constants and A.Constants.IsRetail and A.Config) then
    return
end

local function AddBreakdown(tooltip, _, itemLink)
    if not (IsShiftKeyDown() and itemLink and A.Config.Get(A.Config.Options.ENCHANT_TOOLTIPS)) then
        return
    end
    local itemInfo = { C_Item.GetItemInfo(itemLink) }
    if #itemInfo == 0 or not A.Enchant.DisenchantStatus(itemInfo).isDisenchantable then
        return
    end
    for _, line in ipairs(A.Enchant.GetDisenchantBreakdown(itemLink, itemInfo)) do
        tooltip:AddLine(line)
    end
end

hooksecurefunc(A.Tooltip, "ShowTipWithPricingDBKey", function(...)
    local ok, err = pcall(AddBreakdown, ...)
    if not ok then
        ns.Print("disenchant breakdown failed: " .. tostring(err))
    end
end)
