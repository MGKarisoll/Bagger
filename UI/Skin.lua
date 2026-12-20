-- Draws the look of the Bagger frames from ns.Theme: border, title bar, body and corner icon.
-- Only unnamed, non-secure frames and textures, built once; no events and no timers.
-- See specs/004-inventory-frame-redesign/contracts/ui-skin.md § ns.Skin. UNVERIFIED IN GAME.
local _, ns = ...

local Skin = {}
ns.Skin = Skin

local Theme = ns.Theme

local RIM = 1 -- width of every Bagger-drawn line

-- Tier -------------------------------------------------------------------------------------------

local sessionTier -- decided once; a failed metal build turns it into "plain" for good

local function hasAllAtlases(names)
    for _, name in ipairs(names) do
        if not ns.Compat.HasAtlas(name) then
            return false
        end
    end
    return #names > 0 -- an empty list: the gates have not confirmed the art (T017)
end

function Skin.Tier()
    if not sessionTier then
        sessionTier = Theme.PickTier({
            windowLayout = ns.Compat.HasNineSlice(Theme.WINDOW_LAYOUT),
            panelLayout = ns.Compat.HasNineSlice(Theme.PANEL_LAYOUT),
            atlases = hasAllAtlases(Theme.METAL_ATLASES),
        })
    end
    return sessionTier
end

local function fontExists(name)
    return _G[name] ~= nil
end

-- Font object name for "title", "readout" or "inactive"; nil when the client has no candidate.
function Skin.Font(kind)
    return Theme.PickFont(Theme.FONTS[kind] or {}, fontExists)
end

-- Drawing helpers --------------------------------------------------------------------------------

local function setColor(texture, color)
    texture:SetColorTexture(color.r, color.g, color.b, color.a)
end

-- Four lines along the inner edge of `region`, drawn on `owner`. Returns the textures.
local function drawRim(owner, region, layer, color)
    local lines = {}
    local function line(from, to)
        local t = owner:CreateTexture(nil, layer)
        t:SetPoint(from, region, from, 0, 0)
        t:SetPoint(to, region, to, 0, 0)
        setColor(t, color)
        lines[#lines + 1] = t
        return t
    end
    line("TOPLEFT", "TOPRIGHT"):SetHeight(RIM)
    line("BOTTOMLEFT", "BOTTOMRIGHT"):SetHeight(RIM)
    line("TOPLEFT", "BOTTOMLEFT"):SetWidth(RIM)
    line("TOPRIGHT", "BOTTOMRIGHT"):SetWidth(RIM)
    return lines
end

-- A child frame that takes no mouse input, so dragging the window works through it.
local function decoration(parent)
    local child = CreateFrame("Frame", nil, parent)
    child:EnableMouse(false)
    return child
end

-- Window -----------------------------------------------------------------------------------------

-- The game's frame art on a child at the window's own level, so that everything else in the
-- window (one level up or more) is drawn above it. Returns false when the art cannot be applied.
local function applyMetalBorder(frame, portrait)
    local border = decoration(frame)
    border:SetAllPoints(frame)
    border:SetFrameLevel(frame:GetFrameLevel())
    if ns.Compat.ApplyNineSlice(border, portrait and Theme.WINDOW_LAYOUT or Theme.PANEL_LAYOUT) then
        return true
    end
    border:Hide() -- some pieces may have been drawn before the failure
    return false
end

-- Round in the ring of the portrait layout (metal), or square with a gold rim (plain).
local function buildMedallion(frame, tier)
    local m = Theme.METRICS[tier].medallion
    local medallion = decoration(frame)
    medallion:SetSize(m.size, m.size)
    medallion:SetPoint("TOPLEFT", frame, "TOPLEFT", m.x, m.y)
    local icon = medallion:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(medallion)
    if tier == "metal" then
        ns.Compat.SetPortrait(icon, Theme.ICON)
    else
        icon:SetTexture(Theme.ICON)
        drawRim(medallion, medallion, "OVERLAY", Theme.COLORS.rim)
    end
    return medallion
end

local chromes = {} -- frame -> chrome, for the two frames of the addon

-- Builds border, title bar and body on `frame`, once; a later call returns the same chrome:
-- { tier, titleBar, medallion }. titleBar is a frame above the border: title-bar content is
-- anchored to it and text is created on it. opts.portrait adds the corner icon.
function Skin.ApplyWindow(frame, opts)
    if chromes[frame] then
        return chromes[frame]
    end
    local portrait = opts ~= nil and opts.portrait == true

    if Skin.Tier() == "metal" and not applyMetalBorder(frame, portrait) then
        sessionTier = "plain"
    end
    local tier = Skin.Tier()
    local metrics = Theme.METRICS[tier]
    local inset = metrics.inset

    local body = frame:CreateTexture(nil, "BACKGROUND")
    body:SetAllPoints(frame)
    setColor(body, Theme.COLORS.body)

    local titleBar = decoration(frame)
    titleBar:SetPoint("TOPLEFT", frame, "TOPLEFT", inset.left, metrics.titleHeight - inset.top)
    titleBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset.right, metrics.titleHeight - inset.top)
    titleBar:SetHeight(metrics.titleHeight)

    if tier == "plain" then
        local strip = frame:CreateTexture(nil, "BORDER")
        strip:SetAllPoints(titleBar)
        setColor(strip, Theme.COLORS.titleBar)
        drawRim(frame, frame, "BORDER", Theme.COLORS.border)
    end

    local chrome = {
        tier = tier,
        titleBar = titleBar,
        medallion = portrait and buildMedallion(frame, tier) or nil,
    }
    chromes[frame] = chrome
    return chrome
end
