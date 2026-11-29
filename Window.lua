local _, ns = ...

-- The copy window. Built from plain frames and textures (no Blizzard
-- templates), so it does not depend on which templates this client ships.

local Window = {}
ns.Window = Window

local WIDTH, HEIGHT = 720, 560
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local RETRY, MAX_TRIES = 0.5, 10 -- items not yet loaded are read again

-- In the order of their tab buttons.
local MODES = {
    {
        key = "gear",
        tab = "Gear",
        title = "Character export",
        hint = "Everything below is selected: press Ctrl+C, then paste it into an AI chat. Add the Inventory export for your bags and bank too.",
        export = function()
            return ns.Export()
        end,
    },
    {
        key = "recipes",
        tab = "Recipes",
        title = "Recipe export",
        hint = "Your known recipes, recorded each time you open a profession window. Press Ctrl+C and paste it into an AI chat along with the gear export to ask which suit your gear.",
        export = function()
            return ns.ExportRecipes()
        end,
    },
    {
        key = "inventory",
        tab = "Inventory",
        title = "Inventory export",
        hint = "Your bags, and your bank as recorded the last time you opened it. Press Ctrl+C and paste it into an AI chat to ask what to keep, use or sell.",
        export = function()
            return ns.ExportInventory()
        end,
    },
}
for _, spec in ipairs(MODES) do
    MODES[spec.key] = spec
end

local function Fill(frame, r, g, b, a)
    local texture = frame:CreateTexture(nil, "BACKGROUND")
    texture:SetAllPoints()
    texture:SetColorTexture(r, g, b, a or 1)
    return texture
end

local function Label(parent, size, r, g, b)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFont(FONT, size, "")
    label:SetTextColor(r, g, b)
    label:SetJustifyH("LEFT")
    return label
end

local function Button(parent, width, text, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 24)
    button.fill = Fill(button, 0.18, 0.22, 0.3)
    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetAllPoints()
    highlight:SetColorTexture(1, 1, 1, 0.12)
    local label = Label(button, 12, 0.95, 0.95, 0.95)
    label:SetPoint("CENTER")
    label:SetText(text)
    button.label = label
    button:SetScript("OnClick", onClick)
    return button
end

function Window:Build()
    local frame = CreateFrame("Frame", "ForeverCharacterDataExporterFrame", UIParent)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    Fill(frame, 0.06, 0.06, 0.08, 0.97)
    tinsert(UISpecialFrames, "ForeverCharacterDataExporterFrame") -- Escape closes it
    self.frame = frame

    self.title = Label(frame, 15, 0.4, 0.8, 1)
    self.title:SetPoint("TOPLEFT", 16, -14)

    local close = Button(frame, 24, "x", function()
        frame:Hide()
    end)
    close:SetPoint("TOPRIGHT", -10, -10)

    self.hint = Label(frame, 11, 0.7, 0.7, 0.72)
    self.hint:SetPoint("TOPLEFT", 16, -40)
    self.hint:SetWidth(WIDTH - 32)
    self.hint:SetWordWrap(true)

    local holder = CreateFrame("Frame", nil, frame)
    holder:SetPoint("TOPLEFT", 16, -64)
    holder:SetPoint("BOTTOMRIGHT", -16, 48)
    Fill(holder, 0.03, 0.03, 0.04)

    local scroll = CreateFrame("ScrollFrame", nil, holder)
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -6, 6)

    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetMaxLetters(0)
    box:SetFont(FONT, 12, "")
    box:SetTextColor(0.9, 0.9, 0.9)
    box:SetWidth(WIDTH - 32 - 12)
    box:SetScript("OnEscapePressed", function()
        frame:Hide()
    end)
    box:SetScript("OnEditFocusGained", function(self)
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
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = ns.Num(self:GetVerticalScrollRange()) or 0
        local at = (ns.Num(self:GetVerticalScroll()) or 0) - delta * 60
        self:SetVerticalScroll(math.max(0, math.min(range, at)))
    end)
    holder:EnableMouse(true)
    holder:SetScript("OnMouseDown", function()
        box:SetFocus()
    end)
    self.box = box

    local selectAll = Button(frame, 90, "Select all", function()
        box:SetFocus()
        box:HighlightText()
    end)
    selectAll:SetPoint("BOTTOMLEFT", 16, 14)
    local refresh = Button(frame, 90, "Refresh", function()
        Window:Refresh()
    end)
    refresh:SetPoint("LEFT", selectAll, "RIGHT", 8, 0)
    local previous = refresh
    self.tabs = {}
    for i, spec in ipairs(MODES) do
        local tab = Button(frame, 80, spec.tab, function()
            Window:Open(spec.key)
        end)
        tab:SetPoint("LEFT", previous, "RIGHT", i == 1 and 16 or 4, 0)
        self.tabs[spec.key] = tab
        previous = tab
    end

    self.status = Label(frame, 11, 0.6, 0.6, 0.63)
    self.status:SetPoint("LEFT", previous, "RIGHT", 12, 0)
    self.status:SetPoint("RIGHT", frame, "RIGHT", -16, 0)

    frame:SetScript("OnShow", function()
        Window:Refresh()
    end)
    frame:Hide()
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
    local text, loading = MODES[self.mode].export()
    self.text = text
    if type(ForeverCharacterDataExporterDB) == "table" then
        ForeverCharacterDataExporterDB.last = text -- on disk after /reload or logout, for when copying from the window fails
    end
    self.box:SetText(text)
    self.box:SetFocus()
    self.box:HighlightText()

    local status = ("%d lines, %d characters."):format(select(2, text:gsub("\n", "")) + 1, #text)
    if loading > 0 then
        status = status .. (" %d item%s still loading..."):format(loading, loading == 1 and "" or "s")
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

-- mode: "gear", "recipes" or "inventory".
function Window:Open(mode)
    if not self.frame then
        self:Build()
    end
    self.mode = MODES[mode] and mode or "gear"
    local spec = MODES[self.mode]
    self.title:SetText(spec.title)
    self.hint:SetText(spec.hint)
    for key, tab in pairs(self.tabs) do
        local active = key == self.mode
        tab.fill:SetColorTexture(active and 0.25 or 0.18, active and 0.45 or 0.22, active and 0.65 or 0.3)
    end
    if self.frame:IsShown() then
        self:Refresh()
    else
        self.frame:Show()
    end
end
