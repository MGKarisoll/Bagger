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
    return #names > 0 -- an empty list: no confirmed art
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
-- window (one level up or more) is drawn above it. Returns the child, or nil when the art cannot
-- be applied.
local function applyMetalBorder(frame, layoutName)
    local border = decoration(frame)
    border:SetAllPoints(frame)
    border:SetFrameLevel(frame:GetFrameLevel())
    if ns.Compat.ApplyNineSlice(border, layoutName) then
        return border
    end
    border:Hide() -- some pieces may have been drawn before the failure
    return nil
end

local ICON_CROP = 0.08 -- cuts off the grey edge lines of the icon image

-- The game's portrait ring on `medallion`, above the icon. Returns false when the art or the round
-- crop is missing.
local function drawGameRing(medallion)
    local ring = medallion:CreateTexture(nil, "OVERLAY")
    ring:SetAllPoints(medallion)
    if ns.Compat.SetAtlasPart(ring, Theme.RING.atlas, Theme.RING.part) and ns.Compat.MaskRound(ring) then
        return true
    end
    ring:Hide()
    return false
end

-- The bag icon in the corner. Metal tier: round, in the game's ring, or on a gold disc that shows
-- as its rim when the ring art is missing. Plain tier, or no round crop: square with a gold rim.
local function buildMedallion(frame, tier)
    local m = Theme.METRICS[tier].medallion
    local medallion = decoration(frame)
    medallion:SetSize(m.size, m.size)
    medallion:SetPoint("TOPLEFT", frame, "TOPLEFT", m.x, m.y)
    local icon = medallion:CreateTexture(nil, "ARTWORK")
    icon:SetPoint("TOPLEFT", medallion, "TOPLEFT", m.rim, -m.rim)
    icon:SetPoint("BOTTOMRIGHT", medallion, "BOTTOMRIGHT", -m.rim, m.rim)
    local round = false
    if tier == "metal" then
        round = ns.Compat.SetPortrait(icon, Theme.ICON) ~= "square"
    else
        icon:SetTexture(Theme.ICON)
    end
    icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
    if not (round and drawGameRing(medallion)) then
        local disc = medallion:CreateTexture(nil, "BORDER")
        disc:SetAllPoints(medallion)
        setColor(disc, Theme.COLORS.rim)
        if round then
            ns.Compat.MaskRound(disc)
        end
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

    local border
    if Skin.Tier() == "metal" then
        border = applyMetalBorder(frame, portrait and Theme.WINDOW_LAYOUT or Theme.PANEL_LAYOUT)
        if not border then
            sessionTier = "plain"
        end
    end
    local tier = Skin.Tier()
    local metrics = Theme.METRICS[tier]
    local inset = metrics.inset

    -- On the same frame as the border art, so that their draw layers order them.
    local body = (border or frame):CreateTexture(nil, "BACKGROUND")
    body:SetPoint("TOPLEFT", frame, "TOPLEFT", metrics.body.left, -metrics.body.top)
    body:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -metrics.body.right, metrics.body.bottom)
    setColor(body, Theme.COLORS.body)

    local titleBar = decoration(frame)
    titleBar:SetPoint("TOPLEFT", frame, "TOPLEFT", inset.left, -metrics.titleTop)
    titleBar:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -inset.right, -metrics.titleTop)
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

-- Title-bar buttons ------------------------------------------------------------------------------

-- An ordinary (non-secure) square button: dark fill, gold rim, square highlight. No face yet
-- (Skin.SetFace) and no scripts except hiding the tooltip on leave.
function Skin.MakeButton(parent)
    local size = Theme.METRICS[Skin.Tier()].buttonSize
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(size, size)
    local fill = button:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(button)
    setColor(fill, Theme.COLORS.boxFill)
    button.rim = drawRim(button, button, "OVERLAY", Theme.COLORS.rim)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    return button
end

-- face.atlas or face.texture: an icon inside the rim, as the button's normal texture. Art with an
-- empty margin is enlarged with face.outset: how far it reaches beyond the button's edges.
-- face.text: a letter in the title font.
function Skin.SetFace(button, face)
    if face.atlas or face.texture then
        if face.atlas then
            button:SetNormalAtlas(face.atlas)
        else
            button:SetNormalTexture(face.texture)
        end
        local icon = button:GetNormalTexture()
        if icon then
            local inset = face.outset and -face.outset or RIM
            icon:ClearAllPoints()
            icon:SetPoint("TOPLEFT", button, "TOPLEFT", inset, -inset)
            icon:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -inset, inset)
        end
    elseif face.text then
        local label = button:CreateFontString(nil, "ARTWORK", Skin.Font("title"))
        label:SetPoint("CENTER", button, "CENTER", 0, 0)
        label:SetText(face.text)
    end
end

-- The on (or busy) look: highlight locked and the rim in the brighter gold.
function Skin.SetOn(button, on)
    if on then
        button:LockHighlight()
    else
        button:UnlockHighlight()
    end
    for _, line in ipairs(button.rim) do
        setColor(line, on and Theme.COLORS.rimOn or Theme.COLORS.rim)
    end
end

-- Counter box ------------------------------------------------------------------------------------

local BOX_HEIGHT = 18
local BOX_PADDING = 6 -- left and right of the text

-- A small bordered box around one line of text. box.SetText(self, text) also fits the width to
-- the text; the box is not secure, so that is safe in combat.
function Skin.MakeBox(parent)
    local box = decoration(parent)
    box:SetSize(2 * BOX_PADDING, BOX_HEIGHT)
    local fill = box:CreateTexture(nil, "BACKGROUND")
    fill:SetAllPoints(box)
    setColor(fill, Theme.COLORS.boxFill)
    drawRim(box, box, "BORDER", Theme.COLORS.boxRim)
    local label = box:CreateFontString(nil, "OVERLAY", Skin.Font("readout"))
    label:SetPoint("CENTER", box, "CENTER", 0, 0)
    function box:SetText(text)
        label:SetText(text)
        self:SetWidth(label:GetStringWidth() + 2 * BOX_PADDING)
    end
    return box
end
