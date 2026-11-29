local ADDON, ns = ...

ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")) or "?"

------------------------------------------------------------------------
-- Reading from the client
--
-- The Forever client can hand addons "secret" values, and APIs differ
-- from other clients. Every read goes through Call (a missing or failing
-- API gives nil) and Plain (a secret value gives nil), so one unreadable
-- stat leaves a gap in the export instead of breaking it.
------------------------------------------------------------------------

local issecretvalue = _G.issecretvalue

function ns.Plain(value)
    if issecretvalue and issecretvalue(value) then
        return nil
    end
    return value
end

local function Unwrap(ok, ...)
    if not ok then
        return nil
    end
    local n = select("#", ...)
    local out = { ... }
    for i = 1, n do
        out[i] = ns.Plain(out[i])
    end
    return unpack(out, 1, n)
end

-- fn(...) with every result made plain; nil if fn is missing or errors.
function ns.Call(fn, ...)
    if type(fn) ~= "function" then
        return nil
    end
    return Unwrap(pcall(fn, ...))
end

function ns.Num(value)
    return tonumber(ns.Plain(value))
end

-- A non-empty plain string, or nil.
function ns.Text(value)
    value = ns.Plain(value)
    return type(value) == "string" and value ~= "" and value or nil
end

-- Removes colour, link, texture and grammar escape codes; collapses spaces.
function ns.StripCodes(text)
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn.-:", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
        :gsub("|H.-|h(.-)|h", "%1"):gsub("|4[^:]*:([^;]*);", "%1")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " "))
end

-- 12 -> "12", 5.4321 -> "5.43"
function ns.Fmt(value)
    value = tonumber(value)
    if not value then
        return "?"
    end
    if value == math.floor(value) then
        return ("%d"):format(value)
    end
    return (("%.2f"):format(value):gsub("0+$", ""):gsub("%.$", ""))
end

-- "Name-Realm", the key for data saved per character.
function ns.CharacterKey()
    local realm = ns.Text(ns.Call(GetNormalizedRealmName)) or ns.Text(ns.Call(GetRealmName)) or "?"
    return (ns.Text(ns.Call(UnitName, "player")) or "?") .. "-" .. realm
end

-- ForeverCharacterDataExporterDB[field] as a table (created if missing), or
-- nil before the saved data has loaded.
function ns.Saved(field)
    local db = ForeverCharacterDataExporterDB
    if type(db) ~= "table" then
        return nil
    end
    if type(db[field]) ~= "table" then
        db[field] = {}
    end
    return db[field]
end

function ns.Print(text)
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffCharacter Data Exporter|r: " .. tostring(text))
end

------------------------------------------------------------------------
-- Startup and slash command
------------------------------------------------------------------------

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function()
    if type(ForeverCharacterDataExporterDB) ~= "table" then
        ForeverCharacterDataExporterDB = {}
    end
end)

local MODES = {
    [""] = "gear", gear = "gear", recipes = "recipes", recipe = "recipes",
    inventory = "inventory", inv = "inventory", bags = "inventory", bank = "inventory",
}

SLASH_FOREVERCHARACTERDATAEXPORTER1 = "/chardata"
SlashCmdList.FOREVERCHARACTERDATAEXPORTER = function(msg)
    local mode = MODES[(msg or ""):lower():match("^%s*(.-)%s*$")]
    if not mode then
        ns.Print("/chardata - gear, stats, talents and skills. /chardata recipes - your known profession recipes. /chardata inventory - your bags and bank.")
        return
    end
    local ok, err = pcall(ns.Window.Open, ns.Window, mode)
    if not ok then
        ns.Print("|cffff4040error|r " .. tostring(err))
    end
end
