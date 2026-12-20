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

-- The game's portrait ring: the part of this corner atlas that holds it, measured on the test frame
-- of gate G2 (research, T031). Cropped round it leaves no piece of the border.
Theme.RING = {
    atlas = "UI-Frame-PortraitMetal-CornerTopLeft",
    part = { left = 0.084, right = 0.716, top = 0.077, bottom = 0.706 },
}

-- Layout names of the game's frame art (gates G1, G2). The window uses the layout without a
-- portrait too: its ring cannot be made smaller, so UI/Skin.lua draws the ring by itself.
Theme.WINDOW_LAYOUT = "ButtonFrameTemplateNoPortrait"
Theme.PANEL_LAYOUT = "ButtonFrameTemplateNoPortrait"

-- Atlas names the metal tier needs, as gate G1 printed them. The top-left corner of this layout
-- was not printed and is not listed. An empty list would keep the addon on the plain tier.
Theme.METAL_ATLASES = {
    "UI-Frame-Metal-CornerTopRight",
    "UI-Frame-Metal-CornerBottomLeft",
    "UI-Frame-Metal-CornerBottomRight",
    "_UI-Frame-Metal-EdgeTop",
    "_UI-Frame-Metal-EdgeBottom",
    "!UI-Frame-Metal-EdgeLeft",
    "!UI-Frame-Metal-EdgeRight",
}

-- Sizes in UI units (data-model.md § Metrics). Offsets: x to the right, y up, as in SetPoint.
Theme.METRICS = {
    plain = {
        -- 1 px line all around, plus the title bar and the footer.
        inset = { left = 1, right = 1, top = 25, bottom = 25 },
        -- Border art outside the window; the corner icon is not counted here.
        overhang = { left = 0, right = 0, top = 0, bottom = 0 },
        -- Distance of the dark body from the window's edges.
        body = { left = 0, right = 0, top = 0, bottom = 0 },
        titleTop = 1, -- from the window's top edge down to the title bar
        titleHeight = 24,
        footerHeight = 24,
        buttonSize = 22,
        buttonGap = 2,
        close = { x = -1, y = -1, size = 24 },              -- from the window's top-right corner
        medallion = { x = -6, y = 6, size = 32, rim = 1 },  -- from the window's top-left corner
        margin = 8,
    },
    -- Measured on the test frame of gate G2, to about 1 unit (research "Gate results").
    metal = {
        -- The border art ends 10 / 6 / 26 / 6 units inside the window. Added to that: 4 at the top,
        -- so that the ring stays clear of the first item slot, and the footer below.
        inset = { left = 10, right = 6, top = 30, bottom = 30 },
        -- Visible art only; the pieces also have transparent margins.
        overhang = { left = 0, right = 1, top = 5, bottom = 2 },
        -- The left border starts 4 units inside the window.
        body = { left = 4, right = 0, top = 0, bottom = 0 },
        titleTop = 2,
        titleHeight = 18,
        footerHeight = 24,
        buttonSize = 22, -- covers the lines around the strip, as the close button does
        buttonGap = 2,
        close = { x = 0, y = 1, size = 24 },
        medallion = { x = -9, y = 13, size = 50, rim = 3 },
        margin = 8,
    },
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

-- Geometry (data-model.md § Metrics "Derived"). An unknown tier is treated as plain.

local function metrics(tier)
    return Theme.METRICS[tier] or Theme.METRICS.plain
end

-- Window width and height around a grid of gridW x gridH; minWidth applies to the grid.
function Theme.WindowSize(gridW, gridH, tier, minWidth)
    local inset = metrics(tier).inset
    return math.max(gridW, minWidth or 0) + inset.left + inset.right,
        gridH + inset.top + inset.bottom
end

-- The grid's top-left corner inside the window: x to the right, y down.
function Theme.GridOrigin(tier)
    local inset = metrics(tier).inset
    return inset.left, inset.top
end

-- left, right, top, bottom for SetClampRectInsets, so that the border art and the corner icon
-- stay on screen: negative left and bottom, positive right and top enlarge the rectangle.
function Theme.ClampInsets(tier)
    local m = metrics(tier)
    local over, icon = m.overhang, m.medallion
    return math.min(-over.left, icon.x), over.right, math.max(over.top, icon.y), -over.bottom
end

-- Width left for the title text between the corner icon and the three title-bar buttons.
function Theme.TitleWidth(windowW, tier)
    local m = metrics(tier)
    local iconRight = m.medallion.x + m.medallion.size
    local closeLeft = m.close.size - m.close.x -- distance from the window's right edge
    return windowW - iconRight - closeLeft - 3 * (m.buttonSize + m.buttonGap) - 2 * m.margin
end
