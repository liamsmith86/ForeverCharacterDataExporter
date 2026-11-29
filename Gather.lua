local _, ns = ...

-- Builds the export text: one section per topic. Each section is read on
-- its own, so a failure in one is written into the text and the rest
-- still comes out.

local Call, Num, Fmt, Plain, Text, StripCodes = ns.Call, ns.Num, ns.Fmt, ns.Plain, ns.Text, ns.StripCodes

local GetItemInfo = C_Item and C_Item.GetItemInfo or _G.GetItemInfo
local GetDetailedItemLevelInfo = C_Item and C_Item.GetDetailedItemLevelInfo or _G.GetDetailedItemLevelInfo
local IsEquippableItem = C_Item and C_Item.IsEquippableItem or _G.IsEquippableItem

------------------------------------------------------------------------
-- Character
------------------------------------------------------------------------

function ns.Money(copper)
    copper = tonumber(copper) or 0
    return ("%dg %ds %dc"):format(math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100)
end

-- "Capybara - level 51 Windshaper Skyborne Rogue (Horde)"
function ns.Who()
    local name = Text(Call(UnitName, "player")) or "?"
    local level = Num(Call(UnitLevel, "player")) or "?"
    local race = Text(Call(UnitRace, "player")) or ""
    local class = Text(Call(UnitClass, "player")) or "?"
    local faction = Text(Call(UnitFactionGroup, "player"))
    return ("%s - level %s %s %s%s"):format(name, level, race, class, faction and (" (" .. faction .. ")") or "")
end

local function Character(out)
    out[#out + 1] = ns.Who()

    local xp, xpMax = Num(Call(UnitXP, "player")), Num(Call(UnitXPMax, "player"))
    if xp and xpMax and xpMax > 0 then
        local rested = Num(Call(GetXPExhaustion))
        out[#out + 1] = ("XP: %d / %d (%.0f%%)%s"):format(xp, xpMax, xp / xpMax * 100,
            rested and rested > 0 and (", rested " .. rested) or "")
    end
    local guild = Text(Call(GetGuildInfo, "player"))
    if guild then
        out[#out + 1] = "Guild: " .. guild
    end
    out[#out + 1] = "Gold: " .. ns.Money(Num(Call(GetMoney)))
    local zone, sub = Text(Call(GetRealZoneText)), Text(Call(GetSubZoneText))
    if zone then
        out[#out + 1] = "Zone: " .. zone .. (sub and sub ~= zone and (" - " .. sub) or "")
    end
end

------------------------------------------------------------------------
-- Talents
--
-- Forever gives each class one trait tree whose node groups are the three
-- classic talent trees, each with its own points-spent counter.
------------------------------------------------------------------------

local function TalentName(traits, configID, node)
    local entryID = type(node.activeEntry) == "table" and node.activeEntry.entryID
        or (type(node.entryIDs) == "table" and node.entryIDs[1])
    local entry = entryID and Call(traits.GetEntryInfo, configID, entryID)
    local definition = type(entry) == "table" and entry.definitionID and Call(traits.GetDefinitionInfo, entry.definitionID)
    if type(definition) ~= "table" then
        return nil
    end
    local name = Text(definition.overrideName)
    if not name and definition.spellID then
        name = Text(Call(C_Spell and C_Spell.GetSpellName, definition.spellID))
            or Text(Call(GetSpellInfo, definition.spellID))
    end
    return name
end

local function Talents(out)
    local traits, classTalents = C_Traits, C_ClassTalents
    local configID = classTalents and Call(classTalents.GetActiveConfigID)
    local config = configID and traits and Call(traits.GetConfigInfo, configID)
    local treeID = type(config) == "table" and type(config.treeIDs) == "table" and Plain(config.treeIDs[1])
    if not treeID then
        out[#out + 1] = "(talents not readable yet - open the talent window once, then Refresh)"
        return
    end

    local groups, byGroup, order = {}, {}, {}
    for i, display in ipairs(Call(traits.GetGroupDisplayInfoByTreeID, treeID) or {}) do
        local id = Plain(display.groupID)
        groups[id] = { name = Text(display.displayName) or ("Tree " .. i), spent = 0, talents = {} }
        order[#order + 1] = id
    end
    if #order > 0 then
        for _, info in ipairs(Call(traits.GetGroupCurrencyInfo, configID, order) or {}) do
            local currency = type(info.currencyInfos) == "table" and info.currencyInfos[1]
            local group = groups[Plain(info.traitNodeGroupID)]
            if group and currency then
                group.spent = Num(currency.spent) or 0
            end
        end
    end

    local other = { name = "Other", talents = {} }
    for _, nodeID in ipairs(Call(traits.GetTreeNodes, treeID) or {}) do
        local node = Call(traits.GetNodeInfo, configID, nodeID)
        local rank = type(node) == "table" and Num(node.ranksPurchased) or 0
        if rank > 0 then
            local group = other
            for _, groupID in ipairs(type(node.groupIDs) == "table" and node.groupIDs or {}) do
                group = groups[Plain(groupID)] or group
            end
            group.talents[#group.talents + 1] = {
                text = ("%s %d/%d"):format(TalentName(traits, configID, node) or ("node " .. nodeID), rank,
                    Num(node.maxRanks) or rank),
                y = Num(node.posY) or 0,
                x = Num(node.posX) or 0,
            }
        end
    end

    local function Write(group, header)
        if #group.talents == 0 and not header then
            return
        end
        table.sort(group.talents, function(a, b)
            if a.y ~= b.y then
                return a.y < b.y
            end
            return a.x < b.x
        end)
        local names = {}
        for i, talent in ipairs(group.talents) do
            names[i] = talent.text
        end
        out[#out + 1] = ("%s%s: %s"):format(group.name, header or "",
            #names > 0 and table.concat(names, ", ") or "(none)")
    end

    local split = {}
    for _, id in ipairs(order) do
        split[#split + 1] = ("%s %d"):format(groups[id].name, groups[id].spent)
    end
    if #split > 0 then
        out[#out + 1] = "Points per tree: " .. table.concat(split, " / ")
    end
    for _, currency in ipairs(Call(traits.GetTreeCurrencyInfo, configID, treeID, false) or {}) do
        local unspent = Num(currency.quantity)
        if unspent and unspent > 0 then
            out[#out + 1] = ("Unspent talent points: %d"):format(unspent)
        end
    end
    for _, id in ipairs(order) do
        Write(groups[id], (" (%d points)"):format(groups[id].spent))
    end
    Write(other)
end

------------------------------------------------------------------------
-- Character sheet stats
------------------------------------------------------------------------

local PRIMARY = { "Strength", "Agility", "Stamina", "Intellect", "Spirit" }
local SCHOOLS = { [2] = "Holy", [3] = "Fire", [4] = "Nature", [5] = "Frost", [6] = "Shadow", [7] = "Arcane" }
local RESISTANCES = { [2] = "Fire", [3] = "Nature", [4] = "Frost", [5] = "Shadow", [6] = "Arcane" }

local function NonZero(value)
    return value ~= 0 and value or nil
end

local function Pct(value)
    return value and (Fmt(value) .. "%") or nil
end

-- "Label: a, b, c" from the parts that could be read.
local function Line(out, label, parts)
    local kept = {}
    for _, part in ipairs(parts) do
        if part[2] ~= nil then
            kept[#kept + 1] = part[1] .. " " .. tostring(part[2])
        end
    end
    if #kept > 0 then
        out[#out + 1] = label .. ": " .. table.concat(kept, ", ")
    end
end

local function Stats(out)
    local parts = {}
    for i, name in ipairs(PRIMARY) do
        local _, total = Call(UnitStat, "player", i)
        parts[#parts + 1] = { name, Num(total) }
    end
    Line(out, "Attributes", parts)

    local powerType = Text(select(2, Call(UnitPowerType, "player")))
    local _, armor = Call(UnitArmor, "player")
    Line(out, "Survival", {
        { "Health", Num(Call(UnitHealthMax, "player")) },
        { powerType and (powerType:sub(1, 1) .. powerType:sub(2):lower()) or "Power", Num(Call(UnitPowerMax, "player")) },
        { "Armor", Num(armor) },
    })

    local apBase, apPos, apNeg = Call(UnitAttackPower, "player")
    local minMH, maxMH, minOH, maxOH = Call(UnitDamage, "player")
    local speedMH, speedOH = Call(UnitAttackSpeed, "player")
    local skillMH, modMH, skillOH, modOH = Call(UnitAttackBothHands, "player")
    local function Damage(lo, hi, speed)
        lo, hi, speed = Num(lo), Num(hi), Num(speed)
        if not (lo and hi and speed and speed > 0) then
            return nil
        end
        return ("%d-%d @ %.2fs (%.1f dps)"):format(lo, hi, speed, (lo + hi) / 2 / speed)
    end
    local function Skill(base, mod)
        base = Num(base)
        return base and base > 0 and (base + (Num(mod) or 0)) or nil
    end
    Line(out, "Melee", {
        { "Attack power", apBase and (Num(apBase) + (Num(apPos) or 0) + (Num(apNeg) or 0)) },
        { "Crit", Pct(Num(Call(GetCritChance))) },
        { "Hit from gear/talents", Pct(Num(Call(GetHitModifier))) },
        { "Haste", Pct(Num(Call(GetMeleeHaste)) or Num(Call(GetHaste))) },
        { "Expertise", Num(Call(GetExpertise)) },
        { "Main hand", Damage(minMH, maxMH, speedMH) },
        { "Off hand", Damage(minOH, maxOH, speedOH) },
        { "Main-hand weapon skill", Skill(skillMH, modMH) },
        { "Off-hand weapon skill", Num(speedOH) and Skill(skillOH, modOH) or nil },
    })

    local speed, rMin, rMax = Call(UnitRangedDamage, "player")
    local rapBase, rapPos, rapNeg = Call(UnitRangedAttackPower, "player")
    if Num(speed) and Num(speed) > 0 then
        Line(out, "Ranged", {
            { "Attack power", rapBase and (Num(rapBase) + (Num(rapPos) or 0) + (Num(rapNeg) or 0)) },
            { "Crit", Pct(Num(Call(GetRangedCritChance))) },
            { "Damage", Damage(rMin, rMax, speed) },
        })
    end

    local spellParts, bestCrit = {}, nil
    for school, name in pairs(SCHOOLS) do
        local crit = Num(Call(GetSpellCritChance, school))
        if crit and (not bestCrit or crit > bestCrit) then
            bestCrit = crit
        end
    end
    -- Classic spell power is per school; list one figure when they all match.
    local powers, same, first = {}, true, nil
    for school = 2, 7 do
        local power = Num(Call(GetSpellBonusDamage, school))
        powers[school] = power
        first = first or power
        same = same and power == first
    end
    if first and same and first ~= 0 then
        spellParts[#spellParts + 1] = { "Spell damage", first }
    else
        for school = 2, 7 do
            if powers[school] and powers[school] ~= 0 then
                spellParts[#spellParts + 1] = { SCHOOLS[school] .. " damage", powers[school] }
            end
        end
    end
    local regenBase, regenCasting = Call(GetManaRegen)
    spellParts[#spellParts + 1] = { "Healing", Num(Call(GetSpellBonusHealing)) }
    spellParts[#spellParts + 1] = { "Spell crit", Pct(bestCrit) }
    spellParts[#spellParts + 1] = { "Spell hit from gear/talents", Pct(Num(Call(GetSpellHitModifier))) }
    if Num(Call(UnitPowerMax, "player", 0)) and Num(Call(UnitPowerMax, "player", 0)) > 0 then
        spellParts[#spellParts + 1] = { "Mana regen (mp5) out of / while casting", Num(regenBase)
            and ("%s / %s"):format(Fmt(Num(regenBase) * 5), Fmt((Num(regenCasting) or 0) * 5)) }
    end
    Line(out, "Spell", spellParts)

    local defBase, defMod = Call(UnitDefense, "player")
    Line(out, "Defense", {
        { "Defense", Num(defBase) and (Num(defBase) + (Num(defMod) or 0)) },
        { "Dodge", Pct(Num(Call(GetDodgeChance))) },
        { "Parry", Pct(Num(Call(GetParryChance))) },
        { "Block", Pct(NonZero(Num(Call(GetBlockChance)))) },
    })

    local res = {}
    for index, name in pairs(RESISTANCES) do
        local _, total = Call(UnitResistance, "player", index)
        res[index] = { name, Num(total) }
    end
    Line(out, "Resistances", { res[2], res[3], res[4], res[5], res[6] })
end

------------------------------------------------------------------------
-- Equipped gear
------------------------------------------------------------------------

local SLOTS = {
    { 1, "Head" }, { 2, "Neck" }, { 3, "Shoulder" }, { 15, "Back" }, { 5, "Chest" }, { 9, "Wrist" }, { 10, "Hands" },
    { 6, "Waist" }, { 7, "Legs" }, { 8, "Feet" }, { 11, "Finger 1" }, { 12, "Finger 2" }, { 13, "Trinket 1" },
    { 14, "Trinket 2" }, { 16, "Main hand" }, { 17, "Off hand" }, { 18, "Ranged / relic" }, { 0, "Ammo" },
}

local QUALITY = { [0] = "Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Artifact", "Heirloom" }

-- Tooltip lines that say nothing about the item's worth.
local NOISE = { "^soulbound$", "^binds when", "^binds to", "^durability", "^sell price", "^item level", "^unique$",
    "^<.*>$", "^shift", "^right click", "^account bound", "^you haven't collected" }

local function IsNoise(text)
    local lower = text:lower()
    for _, pattern in ipairs(NOISE) do
        if lower:find(pattern) then
            return true
        end
    end
    return false
end

-- An item's tooltip lines after its name, or nil if not loaded yet.
-- source names the tooltip call without its Get/Set prefix: ("InventoryItem",
-- "player", slot) for a worn item, ("Hyperlink", link) for any item link.
local SCANNER = "ForeverCharacterDataExporterScanTooltip"
local scanner
function ns.TooltipLines(source, ...)
    local raw = {}
    local Get = C_TooltipInfo and C_TooltipInfo["Get" .. source]
    if Get then
        local data = Call(Get, ...)
        local lines = type(data) == "table" and Plain(data.lines)
        if type(lines) ~= "table" then
            return nil
        end
        for i = 2, #lines do
            raw[#raw + 1] = { Text(lines[i].leftText), Text(lines[i].rightText) }
        end
    else
        scanner = scanner or CreateFrame("GameTooltip", SCANNER, nil, "GameTooltipTemplate")
        scanner:SetOwner(WorldFrame, "ANCHOR_NONE")
        scanner:ClearLines()
        scanner["Set" .. source](scanner, ...)
        for i = 2, scanner:NumLines() do
            local left, right = _G[SCANNER .. "TextLeft" .. i], _G[SCANNER .. "TextRight" .. i]
            raw[#raw + 1] = { Text(left and left:GetText()), Text(right and right:IsShown() and right:GetText()) }
        end
    end
    local out = {}
    local skipNext = false
    for _, pair in ipairs(raw) do
        local left, right = pair[1] and StripCodes(pair[1]) or "", pair[2] and StripCodes(pair[2]) or ""
        local text = right ~= "" and (left ~= "" and (left .. " / " .. right) or right) or left
        if text:find("^Transmogrified to") then
            skipNext = true -- the next line is the appearance's name
        elseif skipNext then
            skipNext = false
        elseif text ~= "" and not IsNoise(text) then
            out[#out + 1] = text
        end
    end
    return out
end

-- An item link's name (nil while the item is loading), its facts as
-- { "ilvl 45", "Rare", "item 1234", "enchant 5" } (item level for
-- equippable items only), and its item type such as "Armor".
function ns.DescribeItem(link)
    local name, _, quality, itemLevel, _, itemType = Call(GetItemInfo, link)
    itemLevel = Call(IsEquippableItem, link) and (Num(Call(GetDetailedItemLevelInfo, link)) or Num(itemLevel)) or nil
    local facts = {}
    local function Add(fact)
        if fact then
            facts[#facts + 1] = fact
        end
    end
    Add(itemLevel and itemLevel > 0 and ("ilvl " .. itemLevel))
    Add(QUALITY[Num(quality) or -1])
    local itemID, enchantID = link:match("item:(%d+):(%d*)")
    Add(itemID and ("item " .. itemID))
    Add(enchantID and enchantID ~= "" and enchantID ~= "0" and ("enchant " .. enchantID))
    return Text(name), facts, Text(itemType)
end

-- The name shown in a link, for an item that has not loaded yet.
function ns.LinkName(link)
    return link:match("|h%[(.-)%]|h") or "?"
end

-- Returns the number of worn items whose data has not loaded yet.
local function Gear(out)
    local loading = 0
    for _, worn in ipairs(SLOTS) do
        local slot, slotName = worn[1], worn[2]
        local link = Text(Call(GetInventoryItemLink, "player", slot))
        if not link then
            if slot ~= 0 then
                out[#out + 1] = slotName .. ": (empty)"
            end
        else
            local name, facts = ns.DescribeItem(link)
            if slot == 0 then
                local count = Num(Call(GetInventoryItemCount, "player", slot))
                facts[#facts + 1] = count and (count .. " in bags") or nil
            end
            out[#out + 1] = ("%s: %s [%s]"):format(slotName, name or ns.LinkName(link), table.concat(facts, ", "))
            local tooltip = ns.TooltipLines("InventoryItem", "player", slot)
            if not name then
                out[#out + 1] = "    (stats still loading - press Refresh)"
                loading = loading + 1
            elseif tooltip and #tooltip > 0 then
                out[#out + 1] = "    " .. table.concat(tooltip, " | ")
            end
        end
    end
    return loading
end

------------------------------------------------------------------------
-- Skills: professions, weapon skills
------------------------------------------------------------------------

local SKIP_HEADERS = { Languages = true, ["Armor Proficiencies"] = true, ["Class Skills"] = true }

local function Skills(out)
    local SkillInfo = C_SkillInfo and C_SkillInfo.GetSkillLineInfo or _G.GetSkillLineInfo
    local NumSkills = C_SkillInfo and C_SkillInfo.GetNumSkillLines or _G.GetNumSkillLines
    local count = Num(Call(NumSkills))
    if count and count > 0 then
        Call(_G.ExpandSkillHeader, 0) -- collapsed headers hide their skills
        count = Num(Call(NumSkills)) or count
        local header, list, seen = nil, {}, {}
        local function Flush()
            if header and #list > 0 and not SKIP_HEADERS[header] then
                out[#out + 1] = header .. ": " .. table.concat(list, ", ")
            end
            list = {}
        end
        for i = 1, count do
            local name, isHeader, _, rank, _, _, maxRank = Call(SkillInfo, i)
            if type(name) == "table" then
                name, isHeader, rank, maxRank = name.name, name.isHeader, name.rank, name.maxRank
            end
            name, rank, maxRank = Text(name), Num(rank), Num(maxRank)
            if isHeader then
                Flush()
                header = name
            elseif name and not seen[name] then -- Forever lists professions twice
                seen[name] = true
                list[#list + 1] = maxRank and maxRank > 1 and ("%s %d/%d"):format(name, rank or 0, maxRank) or name
            end
        end
        Flush()
        return
    end
    -- Clients with the newer profession API.
    local list = {}
    for _, index in pairs({ Call(GetProfessions) }) do
        local name, _, rank, maxRank = Call(GetProfessionInfo, index)
        if Text(name) then
            list[#list + 1] = ("%s %s/%s"):format(name, Fmt(rank), Fmt(maxRank))
        end
    end
    out[#out + 1] = #list > 0 and ("Professions: " .. table.concat(list, ", ")) or "(skills not readable)"
end

------------------------------------------------------------------------
-- The whole export
------------------------------------------------------------------------

local SECTIONS = {
    { "CHARACTER", Character },
    { "TALENTS", Talents },
    { "STATS (character sheet, with current buffs)", Stats },
    { "EQUIPPED GEAR", Gear },
    { "SKILLS", Skills },
}

-- Writes a header line, then each { title, fn } section; fn(out) adds lines
-- and may return a count of things still loading. Returns the text and the
-- total still loading.
function ns.Compose(sections)
    local out = {}
    local build, _, _, interface = Call(GetBuildInfo)
    out[#out + 1] = ("--- Forever Character Data Exporter v%s, %s, client %s (interface %s) ---"):format(ns.version,
        Text(Call(date, "%Y-%m-%d %H:%M")) or "?", Text(build) or "?", Fmt(interface))
    local loading = 0
    for _, section in ipairs(sections) do
        out[#out + 1] = ""
        out[#out + 1] = "== " .. section[1] .. " =="
        local ok, result = pcall(section[2], out)
        if not ok then
            out[#out + 1] = "(could not read this section: " .. tostring(result) .. ")"
        elseif type(result) == "number" then
            loading = loading + result
        end
    end
    return table.concat(out, "\n"), loading
end

-- The gear export: the text and how many worn items are still loading.
function ns.Export()
    return ns.Compose(SECTIONS)
end
