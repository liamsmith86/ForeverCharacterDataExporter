local _, ns = ...

-- Known profession recipes. The client only lists recipes while that
-- profession's window is open, so each time you open one (your own, not a
-- link or a guild view) the learned recipes are recorded per character in
-- ForeverCharacterDataExporterDB.recipes, and /chardata recipes exports what was recorded.

local Call, Num, Plain, Text, StripCodes = ns.Call, ns.Num, ns.Plain, ns.Text, ns.StripCodes

local DEBOUNCE, RETRY, MAX_TRIES = 0.2, 1, 5 -- descriptions not yet loaded are read again

local function CharacterKey()
    local realm = Text(Call(GetNormalizedRealmName)) or Text(Call(GetRealmName)) or "?"
    return (Text(Call(UnitName, "player")) or "?") .. "-" .. realm
end

local function Store()
    if type(ForeverCharacterDataExporterDB) ~= "table" then
        return nil
    end
    ForeverCharacterDataExporterDB.recipes = type(ForeverCharacterDataExporterDB.recipes) == "table" and ForeverCharacterDataExporterDB.recipes or {}
    local key = CharacterKey()
    ForeverCharacterDataExporterDB.recipes[key] = ForeverCharacterDataExporterDB.recipes[key] or {}
    return ForeverCharacterDataExporterDB.recipes[key]
end

-- C_TradeSkillUI when your own profession window is open and loaded.
local function OpenProfession()
    local ui = C_TradeSkillUI
    if not (ui and Call(ui.IsTradeSkillReady)) then
        return nil
    end
    if Call(ui.IsTradeSkillLinked) or Call(ui.IsTradeSkillGuild) or Call(ui.IsNPCCrafting) then
        return nil
    end
    return ui
end

-- Name and skill of the open profession. The child (tier) info carries the
-- skill on clients that split professions by expansion.
local function Profession(ui)
    local base = Call(ui.GetBaseProfessionInfo)
    local child = Call(ui.GetChildProfessionInfo)
    base = type(base) == "table" and base or {}
    child = type(child) == "table" and child or {}
    local name = Text(base.professionName) or Text(child.professionName)
    local levels = (Num(child.maxSkillLevel) or 0) > 0 and child or base
    return name, Num(levels.skillLevel), Num(levels.maxSkillLevel)
end

-- Records the open profession's learned recipes; returns how many are
-- missing a description, or nil if no profession could be read.
local function Capture()
    local ui = OpenProfession()
    if not ui then
        return nil
    end
    local name, rank, maxRank = Profession(ui)
    local store = name and Store()
    if not store then
        return nil
    end

    local categories, list, missing = {}, {}, 0
    local function Category(id)
        id = Plain(id)
        if id and categories[id] == nil then
            local info = Call(ui.GetCategoryInfo, id)
            categories[id] = type(info) == "table" and Text(info.name) or false
        end
        return id and categories[id] or "Other"
    end
    for _, recipeID in ipairs(Call(ui.GetAllRecipeIDs) or {}) do
        local info = Call(ui.GetRecipeInfo, recipeID)
        local recipe = type(info) == "table" and Text(info.name)
        if recipe and Plain(info.learned) and not Plain(info.isRecraft) and not Plain(info.isSalvageRecipe) then
            local description = Text(Call(ui.GetRecipeDescription, recipeID, {}, nil))
                or Text(Call(C_Spell and C_Spell.GetSpellDescription, recipeID))
            if not description then
                missing = missing + 1
            end
            list[#list + 1] = {
                category = Category(info.categoryID),
                name = recipe,
                description = description and StripCodes(description) or nil,
            }
        end
    end
    if #list == 0 then
        return nil -- the list has not filled in yet; a later update will
    end

    local before = store[name]
    store[name] = { rank = rank, maxRank = maxRank, at = Text(Call(date, "%Y-%m-%d %H:%M")), recipes = list }
    if not before or #before.recipes ~= #list then
        ns.Print(("recorded %d %s recipes - /chardata recipes to copy them."):format(#list, name))
    end
    return missing
end

------------------------------------------------------------------------
-- Recording as profession windows open and update
------------------------------------------------------------------------

local tries, pending = 0, false

local function Schedule(delay)
    if pending then
        return
    end
    pending = true
    C_Timer.After(delay, function()
        pending = false
        local missing = Capture()
        if missing and missing > 0 and tries < MAX_TRIES then
            tries = tries + 1
            Schedule(RETRY)
        end
    end)
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
    "TRADE_SKILL_CLOSE" }) do
    pcall(events.RegisterEvent, events, event) -- an event this client lacks is skipped
end
events:SetScript("OnEvent", function(_, event)
    if event == "TRADE_SKILL_CLOSE" then
        tries = 0
    else
        Schedule(DEBOUNCE)
    end
end)

------------------------------------------------------------------------
-- The export
------------------------------------------------------------------------

local function Known(out)
    Capture() -- an open profession window is read fresh
    local store = Store() or {}
    local names = {}
    for name in pairs(store) do
        names[#names + 1] = name
    end
    if #names == 0 then
        out[#out + 1] = "(nothing recorded yet - open a profession window once, then Refresh. It is remembered after that.)"
        return
    end
    table.sort(names)
    for _, name in ipairs(names) do
        local profession = store[name]
        out[#out + 1] = ""
        out[#out + 1] = ("%s%s - %d recipes known (recorded %s)"):format(name,
            profession.rank and profession.maxRank and (" %d/%d"):format(profession.rank, profession.maxRank) or "",
            #profession.recipes, profession.at or "?")
        local recipes = profession.recipes
        table.sort(recipes, function(a, b)
            if a.category ~= b.category then
                return a.category < b.category
            end
            return a.name < b.name
        end)
        local category
        for _, recipe in ipairs(recipes) do
            if recipe.category ~= category then
                category = recipe.category
                out[#out + 1] = "[" .. category .. "]"
            end
            local description = recipe.description ~= recipe.name and recipe.description
            out[#out + 1] = "- " .. recipe.name .. (description and (": " .. description) or "")
        end
    end
end

-- The recipe export: the text, and 0 things still loading.
function ns.ExportRecipes()
    local text = ns.Compose({
        { "CHARACTER", function(out)
            out[#out + 1] = ns.Who()
        end },
        { "KNOWN RECIPES", Known },
    })
    return text, 0
end
