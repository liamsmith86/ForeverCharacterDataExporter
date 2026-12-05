local _, ns = ...

-- Bags and bank. Bags are read live. The client only gives addons the bank
-- while it is open, so each visit records it: the character's bank in
-- ForeverCharacterDataExporterDB.bank (per character), the warband bank, if
-- this client has one, in .warband (shared). /chardata inventory exports
-- the bags and the last recorded visit.

local Call, Num, Plain, Text = ns.Call, ns.Num, ns.Plain, ns.Text

local DEBOUNCE = 0.3 -- bank slots change in bursts

-- First and last container ID of each place. The keyring's items are listed
-- with the bags, but its slots are not counted as bag space.
local BagIndex = Enum.BagIndex
local CONTAINERS = {
    bags = { BagIndex.Keyring, BagIndex.ReagentBag },
    bank = { BagIndex.CharacterBankTab_1, BagIndex.CharacterBankTab_9 },
    warband = { BagIndex.AccountBankTab_1, BagIndex.AccountBankTab_9 },
}

-- Fields of an item string that differ between copies of the same item:
-- (counting from the item ID) the unique ID, the level it was looted at and
-- the looter's specialization.
local PER_COPY = { [8] = true, [9] = true, [10] = true }

-- The link's item string with the per-copy fields blanked, so copies of the
-- same item compare equal.
local function SameItemKey(link)
    local itemString = link:match("item:([%-%d:]+)")
    if not itemString then
        return link
    end
    local fields, i = {}, 0
    for field in (itemString .. ":"):gmatch("([^:]*):") do
        i = i + 1
        fields[i] = PER_COPY[i] and "" or field
    end
    return table.concat(fields, ":")
end

-- The contents of every container in one place: { items = { { link,
-- count } }, used, total } with the same item in several slots counted once.
local function Read(where)
    local items, byKey, used, total = {}, {}, 0, 0
    local first, last = unpack(CONTAINERS[where])
    for id = first, last do
        local slots = Num(Call(C_Container.GetContainerNumSlots, id)) or 0
        local space = id ~= BagIndex.Keyring and 1 or 0
        total = total + slots * space
        for slot = 1, slots do
            local info = Call(C_Container.GetContainerItemInfo, id, slot)
            local link = type(info) == "table" and Text(info.hyperlink)
            if link then
                used = used + space
                local count, key = Num(info.stackCount) or 1, SameItemKey(link)
                if byKey[key] then
                    byKey[key].count = byKey[key].count + count
                else
                    byKey[key] = { link = link, count = count }
                    items[#items + 1] = byKey[key]
                end
            end
        end
    end
    return { items = items, used = used, total = total }
end

------------------------------------------------------------------------
-- Recording the bank while it is open
------------------------------------------------------------------------

local bankOpen, pending = false, false

-- A bank that reads as having no slots has not arrived yet, and leaves the
-- last record alone.
local function RecordBank()
    if not bankOpen then
        return
    end
    local at = Text(Call(date, "%Y-%m-%d %H:%M"))
    local bank = Read("bank")
    local saved = ns.Saved("bank")
    if bank.total > 0 and saved then
        bank.at = at
        local key = ns.CharacterKey()
        local first = not saved[key]
        saved[key] = bank
        if first then
            ns.Print("recorded your bank - /chardata inventory to copy it.")
        end
    end
    local warband = Read("warband")
    if warband.total > 0 and type(ForeverCharacterDataExporterDB) == "table" then
        warband.at = at
        ForeverCharacterDataExporterDB.warband = warband
    end
end

local function BankChanged()
    if not bankOpen or pending then
        return
    end
    pending = true
    C_Timer.After(DEBOUNCE, function()
        pending = false
        RecordBank()
    end)
end

-- The interaction types that open the bank window.
local Interaction = Enum.PlayerInteractionType
local BANKERS = { [Interaction.Banker] = true, [Interaction.CharacterBanker] = true, [Interaction.AccountBanker] = true }

local HANDLERS = {
    PLAYER_INTERACTION_MANAGER_FRAME_SHOW = function(kind)
        if BANKERS[Plain(kind)] then
            bankOpen = true
            BankChanged()
        end
    end,
    PLAYER_INTERACTION_MANAGER_FRAME_HIDE = function(kind)
        if BANKERS[Plain(kind)] then
            RecordBank()
            bankOpen = false
        end
    end,
    PLAYERBANKSLOTS_CHANGED = BankChanged,
    BAG_UPDATE_DELAYED = BankChanged,
}

local events = CreateFrame("Frame")
for event in pairs(HANDLERS) do
    events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event, ...)
    HANDLERS[event](...)
end)

------------------------------------------------------------------------
-- The export
------------------------------------------------------------------------

-- Writes the items grouped by item type, each with its tooltip. Returns
-- how many items are still loading.
local function Items(out, contents)
    local groups, loading = {}, 0
    for _, item in ipairs(contents.items) do
        local name, facts, itemType = ns.DescribeItem(item.link)
        if not name then
            loading = loading + 1
        end
        local group = itemType or "Other"
        groups[group] = groups[group] or {}
        local lines = groups[group]
        lines[#lines + 1] = {
            name = name or ns.LinkName(item.link),
            text = ("- %s%s [%s]"):format(name or ns.LinkName(item.link),
                item.count > 1 and (" x" .. item.count) or "", table.concat(facts, ", ")),
            tooltip = ns.TooltipLines(C_TooltipInfo.GetHyperlink, item.link),
        }
    end
    local names = {}
    for group in pairs(groups) do
        names[#names + 1] = group
    end
    table.sort(names)
    for _, group in ipairs(names) do
        local lines = groups[group]
        table.sort(lines, function(a, b)
            return a.name < b.name
        end)
        out[#out + 1] = "[" .. group .. "]"
        for _, line in ipairs(lines) do
            out[#out + 1] = line.text
            if line.tooltip and #line.tooltip > 0 then
                out[#out + 1] = "    " .. table.concat(line.tooltip, " | ")
            end
        end
    end
    if #names == 0 then
        out[#out + 1] = "(empty)"
    end
    return loading
end

local function Slots(contents)
    return ("%d of %d slots used"):format(contents.used, contents.total)
end

-- A section for a recorded bank: the record, or a note when there is none.
local function Recorded(get, what)
    return function(out)
        local contents = get()
        if type(contents) ~= "table" or type(contents.items) ~= "table" then
            out[#out + 1] = ("(%s not recorded yet - open it once, then Refresh)"):format(what)
            return 0
        end
        out[#out + 1] = ("%s, recorded %s%s"):format(Slots(contents), contents.at or "?",
            bankOpen and " (open now)" or "")
        return Items(out, contents)
    end
end

-- The inventory export: the text, and how many items are still loading.
function ns.ExportInventory()
    RecordBank() -- an open bank is read fresh
    local sections = {
        { "CHARACTER", function(out)
            out[#out + 1] = ns.Who()
            out[#out + 1] = "Gold: " .. ns.Money(Num(Call(GetMoney)))
        end },
        { "BAGS", function(out)
            local bags = Read("bags")
            out[#out + 1] = Slots(bags)
            return Items(out, bags)
        end },
        { "BANK", Recorded(function()
            return (ns.Saved("bank") or {})[ns.CharacterKey()]
        end, "your bank") },
    }
    local db = ForeverCharacterDataExporterDB
    if type(db) == "table" and db.warband then
        sections[#sections + 1] = { "WARBAND BANK (shared between characters)", Recorded(function()
            return db.warband
        end, "the warband bank") }
    end
    return ns.Compose(sections)
end
