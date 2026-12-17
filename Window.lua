local _, ns = ...

-- The copy window, built from the game's own panel templates: a portrait
-- frame with red buttons and tabs under it, like the character panel.

local Window = {}
ns.Window = Window

local NAME = "ForeverCharacterDataExporterFrame"
local RETRY, MAX_TRIES = 0.5, 10 -- items and spells not yet loaded are read again

-- Addons can't use CopyToClipboard.
local COPY_HINT = ("Press %s to copy."):format(ns.Call(IsMacClient) and "Cmd+C" or "Ctrl+C")

-- In the order of their tabs. export returns the text and how many of
-- noun are still loading.
local MODES = {
    {
        key = "character",
        tab = "Character",
        title = "Character export",
        hint = "Character, talents, stats, gear and skills.",
        export = ns.ExportCharacter,
        noun = "item",
    },
    {
        key = "spells",
        tab = "Spells",
        title = "Spell export",
        hint = "Learned spells.",
        export = ns.ExportSpells,
        noun = "spell",
    },
    {
        key = "recipes",
        tab = "Recipes",
        title = "Recipe export",
        hint = "Known recipes.",
        export = ns.ExportRecipes,
        noun = "recipe",
    },
    {
        key = "inventory",
        tab = "Inventory",
        title = "Inventory export",
        hint = "Bags and last recorded bank snapshot.",
        export = ns.ExportInventory,
        noun = "item",
    },
}
for i, spec in ipairs(MODES) do
    spec.id = i
    MODES[spec.key] = spec
end

local function Button(parent, text, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(110, 22)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

function Window:Build()
    local frame = CreateFrame("Frame", NAME, UIParent, "ButtonFrameTemplate")
    frame:Hide()
    frame:SetSize(720, 560)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    tinsert(UISpecialFrames, NAME) -- Escape closes it
    self.frame = frame

    self.hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    self.hint:SetPoint("TOPLEFT", 64, -36)
    self.hint:SetPoint("TOPRIGHT", -16, -36)
    self.hint:SetJustifyH("LEFT")

    local inset = frame.Inset
    local scroll = CreateFrame("ScrollFrame", nil, inset, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -26, 8)

    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetMaxLetters(0)
    box:SetFontObject(GameFontHighlight)
    scroll:HookScript("OnSizeChanged", function(_, width)
        box:SetWidth(width)
    end)
    box:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    box:SetScript("OnEditFocusGained", function(self)
        self:HighlightText()
    end)
    box:SetScript("OnMouseUp", function(self)
        self:HighlightText()
    end)
    -- read only: whatever is typed is put back
    box:SetScript("OnTextChanged", function(self, typed)
        if typed then
            self:SetText(Window.text or "")
            self:HighlightText()
        end
    end)
    -- keep the cursor in view when moving through the text with the keyboard
    box:SetScript("OnCursorChanged", function(_, _, y, _, h)
        y, h = -(ns.Num(y) or 0), ns.Num(h) or 0
        local top, height = ns.Num(scroll:GetVerticalScroll()) or 0, ns.Num(scroll:GetHeight()) or 0
        if y < top then
            scroll:SetVerticalScroll(y)
        elseif height > 0 and y + h > top + height then
            scroll:SetVerticalScroll(y + h - height)
        end
    end)
    scroll:SetScrollChild(box)
    inset:EnableMouse(true)
    inset:SetScript("OnMouseDown", function()
        box:SetFocus()
    end)
    self.box = box

    local selectAll = Button(frame, "Select all", function()
        box:SetFocus()
        box:HighlightText()
    end)
    selectAll:SetPoint("BOTTOMLEFT", 4, 4)
    local refresh = Button(frame, "Refresh", function()
        Window:Refresh()
    end)
    refresh:SetPoint("LEFT", selectAll, "RIGHT", 1, 0)

    self.status = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    self.status:SetPoint("TOPLEFT", refresh, "TOPRIGHT", 12, 0)
    self.status:SetPoint("BOTTOMRIGHT", -14, 4)
    self.status:SetJustifyH("RIGHT")

    for _, spec in ipairs(MODES) do
        local tab = CreateFrame("Button", nil, frame, "PanelTabButtonTemplate")
        tab:SetID(spec.id)
        tab:SetText(spec.tab)
        tab:SetScript("OnClick", function()
            PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
            Window:Open(spec.key)
        end)
    end
    frame.Tabs[1]:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 11, 2)
    PanelTemplates_SetNumTabs(frame, #MODES)

    frame:SetScript("OnShow", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_OPEN)
        frame:SetPortraitToUnit("player")
        Window:Refresh()
    end)
    frame:SetScript("OnHide", function()
        PlaySound(SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
    end)
end

local tries, retryPending = 0, false

-- Writes the export again, repeating shortly while items are still
-- loading. retry: this is one of those repeats.
function Window:Refresh(retry)
    if not (self.frame and self.frame:IsShown()) then
        return
    end
    if not retry then
        tries = 0
    end
    local spec = MODES[self.mode]
    local text, loading = spec.export()
    local changed = text ~= self.text
    if changed then
        self.text = text
        if type(ForeverCharacterDataExporterDB) == "table" then
            ForeverCharacterDataExporterDB.last = text -- on disk after /reload or logout, for when copying from the window fails
        end
        self.box:SetText(text)
    end
    -- a repeat leaves the focus where it is
    if not retry then
        self.box:SetFocus()
    end
    if (changed or not retry) and self.box:HasFocus() then
        self.box:HighlightText()
    end

    local status = ("%d lines, %d characters."):format(select(2, text:gsub("\n", "")) + 1, ns.Call(strlenutf8, text) or #text)
    if loading > 0 then
        status = status .. (" %s still loading..."):format(ns.Count(loading, spec.noun))
        if not retryPending and tries < MAX_TRIES then
            tries, retryPending = tries + 1, true
            C_Timer.After(RETRY, function()
                retryPending = false
                Window:Refresh(true)
            end)
        end
    end
    self.status:SetText(status)
end

-- mode: "character", "spells", "recipes" or "inventory".
function Window:Open(mode)
    if not self.frame then
        self:Build()
    end
    self.mode = MODES[mode] and mode or "character"
    local spec = MODES[self.mode]
    self.frame:SetTitle(spec.title)
    self.hint:SetText(spec.hint .. " " .. COPY_HINT)
    PanelTemplates_SetTab(self.frame, spec.id)
    if self.frame:IsShown() then
        self:Refresh()
    else
        self.frame:Show()
    end
end
