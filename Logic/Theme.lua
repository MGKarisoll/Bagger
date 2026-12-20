-- The look of the Bagger frames: colours, fonts, names and sizes per tier, and the decision
-- which tier is used. UI/Skin.lua draws it.
-- Pure logic: no WoW API calls. See specs/004-inventory-frame-redesign/contracts/ui-skin.md
-- § ns.Theme and data-model.md § Theme, § Metrics.
local _, ns = ...

local Theme = {}
ns.Theme = Theme

Theme.COLORS = {
    body = { r = 0.04, g = 0.04, b = 0.05, a = 0.92 },
    titleBar = { r = 0.02, g = 0.02, b = 0.025, a = 0.95 }, -- plain tier only
    border = { r = 0.45, g = 0.45, b = 0.48, a = 1 },       -- plain tier only
    rim = { r = 0.70, g = 0.54, b = 0.18, a = 1 },
    rimOn = { r = 1.00, g = 0.86, b = 0.38, a = 1 },
    boxFill = { r = 0.01, g = 0.01, b = 0.01, a = 0.90 },
    boxRim = { r = 0.40, g = 0.40, b = 0.42, a = 1 },
}

-- Client font objects, best first (research R8).
Theme.FONTS = {
    title = { "GameFontNormal", "GameFontNormalSmall", "GameFontHighlight" },
    readout = { "GameFontHighlightSmall", "GameFontHighlight", "GameFontNormalSmall" },
    inactive = { "GameFontDisableSmall", "GameFontDisable", "GameFontHighlightSmall" },
}

Theme.ICON = "Interface\\Icons\\INV_Misc_Bag_08"

-- Candidate layout names of the game's frame art (research R1), unconfirmed until gate G1.
Theme.WINDOW_LAYOUT = "PortraitFrameTemplate"
Theme.PANEL_LAYOUT = "ButtonFrameTemplateNoPortrait"

-- Atlas names the metal tier needs. Empty until the results of gates G1 and G2 are entered
-- (T017); an empty list keeps the addon on the plain tier.
Theme.METAL_ATLASES = {}

-- Sizes in UI units (data-model.md § Metrics). Offsets: x to the right, y up, as in SetPoint.
local function plainMetrics()
    return {
        -- 1 px line all around, plus the title bar and the footer.
        inset = { left = 1, right = 1, top = 25, bottom = 25 },
        -- Border art outside the window; the corner icon is not counted here.
        overhang = { left = 0, right = 0, top = 0, bottom = 0 },
        titleHeight = 24,
        footerHeight = 24,
        buttonSize = 20,
        buttonGap = 2,
        close = { x = -1, y = -1, size = 24 },     -- from the window's top-right corner
        medallion = { x = -6, y = 6, size = 32 },  -- from the window's top-left corner
        margin = 8,
    }
end

Theme.METRICS = {
    plain = plainMetrics(),
    metal = plainMetrics(), -- placeholders until gates G2 and G3 are entered (T017)
}

-- "metal" when the client has all of the frame art, else "plain" (research R2).
function Theme.PickTier(caps)
    if type(caps) == "table" and caps.windowLayout == true and caps.panelLayout == true
        and caps.atlases == true then
        return "metal"
    end
    return "plain"
end

-- First name of `candidates` for which exists(name) is truthy, else nil.
function Theme.PickFont(candidates, exists)
    for _, name in ipairs(candidates) do
        if exists(name) then
            return name
        end
    end
    return nil
end
