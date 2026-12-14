-- A small right-click menu of our own (a title plus buttons), used instead
-- of dropdown templates, which differ between clients. One menu is shared:
-- opening it again moves it and replaces its buttons.
local _, ns = ...

local Menu = {}
ns.Menu = Menu

local ROW = 18
local WIDTH = 140

local BACKDROP = {
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
}

local menu
local buttons = {}

local function Create()
    menu = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    menu:SetWidth(WIDTH)
    menu:SetBackdrop(BACKDROP)
    menu:SetBackdropColor(0, 0, 0, 0.95)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu:Hide()

    menu.title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    menu.title:SetPoint("TOPLEFT", 12, -8)
    menu.title:SetPoint("RIGHT", -8, 0)
    menu.title:SetJustifyH("LEFT")
    menu.title:SetWordWrap(false)

    -- Close when clicking anywhere else, where the client has the event.
    local valid = C_EventUtils and C_EventUtils.IsEventValid
    if valid and valid("GLOBAL_MOUSE_DOWN") then
        menu:RegisterEvent("GLOBAL_MOUSE_DOWN")
        menu:SetScript("OnEvent", function(self)
            if self:IsShown() and not self:IsMouseOver() then
                self:Hide()
            end
        end)
    end
end

local function GetButton(i)
    local button = buttons[i]
    if not button then
        button = CreateFrame("Button", nil, menu)
        button:SetSize(WIDTH - 12, ROW)
        button:SetPoint("TOPLEFT", 6, -6 - i * ROW)
        button.text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        button.text:SetPoint("LEFT", 6, 0)
        button:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        button:SetScript("OnClick", function(self)
            menu:Hide()
            self.onClick()
        end)
        buttons[i] = button
    end
    return button
end

-- entries: { { text = "Edit", onClick = function() end }, ... }
function Menu.Show(anchor, title, entries)
    if not menu then
        Create()
    end
    GameTooltip:Hide()
    menu.title:SetText(title)
    for i, entry in ipairs(entries) do
        local button = GetButton(i)
        button.text:SetText(entry.text)
        button.onClick = entry.onClick
        button:Show()
    end
    for i = #entries + 1, #buttons do
        buttons[i]:Hide()
    end
    menu:SetHeight(12 + ROW * (#entries + 1))
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 16, 2)
    menu:Show()
end

function Menu.Hide()
    if menu then
        menu:Hide()
    end
end
