-- Legend panel (FR-012): category colour swatches plus the dimmed specialty-slot swatch.
-- Pure row list (Legend.Rows) is unit-tested; the frame work is UNVERIFIED IN GAME.
-- See specs/001-combined-bag-categories/contracts/ui-window.md § Legend, research R8/R13.
local _, ns = ...

-- Methods use the colon form of contracts/modules.md; self is unused.
-- luacheck: ignore 212/self

local Legend = {}
ns.Legend = Legend

local SPECIALTY_KEY = "SPECIALTY_SLOT"
local ROW_HEIGHT = 18
local SWATCH = 12
local PAD = 8
local TITLE_HEIGHT = 18
local WIDTH = 190

-- Pure: ordered rows { key, labelKey, color } for ns.Categories.list (display order).
-- `categories` is ns.Categories; the specialty row is added by the frame code.
-- With `hasKeyring` a text-only KEYRING row (no color) is appended last (002 FR-012).
function Legend.Rows(categories, hasKeyring)
    local rows = {}
    if type(categories) ~= "table" then
        return rows
    end
    for _, cat in ipairs(categories.list or {}) do
        rows[#rows + 1] = {
            key = cat.key,
            labelKey = cat.labelKey,
            color = { r = cat.color.r, g = cat.color.g, b = cat.color.b },
        }
    end
    if hasKeyring then
        rows[#rows + 1] = { key = "KEYRING", labelKey = "KEYRING_SECTION" }
    end
    return rows
end

local FONT_CANDIDATES = { "GameFontNormalSmall", "GameFontNormal", "GameFontHighlightSmall" }

local function fontObject()
    for _, name in ipairs(FONT_CANDIDATES) do
        if _G[name] then
            return name
        end
    end
    return nil
end

local function setColor(texture, r, g, b, a)
    if texture.SetColorTexture then
        texture:SetColorTexture(r, g, b, a)
    else
        texture:SetTexture(r, g, b, a)
    end
end

local panel          -- built once, lazily, on the first Toggle
local keyringLabel   -- text-only row, shown only while a keyring exists
local rowCount       -- rows without the keyring row

local function addRow(index, text)
    local y = -(PAD + TITLE_HEIGHT + (index - 1) * ROW_HEIGHT)
    local slot = panel:CreateTexture(nil, "ARTWORK")
    slot:SetSize(SWATCH, SWATCH)
    slot:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y - 2)
    local label = panel:CreateFontString(nil, "OVERLAY", fontObject())
    label:SetJustifyH("LEFT")
    label:SetPoint("LEFT", slot, "RIGHT", 6, 0)
    label:SetText(text)
    return slot
end

-- Text only, aligned with the other labels; no swatch.
local function addTextRow(index, text)
    local y = -(PAD + TITLE_HEIGHT + (index - 1) * ROW_HEIGHT)
    local label = panel:CreateFontString(nil, "OVERLAY", fontObject())
    label:SetJustifyH("LEFT")
    label:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + SWATCH + 6, y - 2)
    label:SetText(text)
    return label
end

-- Re-evaluated on every Toggle: the keyring row follows ns.Compat.KeyringBag() ~= nil.
local function refreshKeyring()
    local has = ns.Compat.KeyringBag() ~= nil
    if has then
        keyringLabel:Show()
    else
        keyringLabel:Hide()
    end
    panel:SetHeight(PAD * 2 + TITLE_HEIGHT + (rowCount + (has and 1 or 0)) * ROW_HEIGHT)
end

local function build(anchor)
    panel = CreateFrame("Frame", nil, UIParent)
    panel:SetSize(WIDTH, 1)
    panel:SetFrameStrata(anchor:GetFrameStrata() or "MEDIUM")
    panel:SetClampedToScreen(true)   -- stays on screen even when the window sits at an edge
    local bg = panel:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(panel)
    setColor(bg, 0.05, 0.05, 0.08, 0.92)

    local title = panel:CreateFontString(nil, "OVERLAY", fontObject())
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -PAD)
    title:SetText(ns.L.LEGEND or "LEGEND")

    local rows = Legend.Rows(ns.Categories)
    for i, row in ipairs(rows) do
        local swatch = addRow(i, ns.L[row.labelKey] or row.labelKey)
        setColor(swatch, row.color.r, row.color.g, row.color.b, 1)
    end

    -- Specialty row: dark slot-like background with the 55% black overlay of ItemButtons on top.
    local n = #rows + 1
    local slot = addRow(n, ns.L[SPECIALTY_KEY] or SPECIALTY_KEY)
    setColor(slot, 0.2, 0.2, 0.2, 1)
    local dim = panel:CreateTexture(nil, "OVERLAY")
    dim:SetAllPoints(slot)
    setColor(dim, 0, 0, 0, 0.55)

    rowCount = n
    keyringLabel = addTextRow(n + 1, ns.L.KEYRING_SECTION or "Keyring")
    refreshKeyring()
    panel:Hide()

    if anchor.HookScript then
        anchor:HookScript("OnHide", function()
            panel:Hide()
        end)
    end
end

-- Plain (non-secure) frame: never anchors to or moves BaggerFrame's own points.
local function place(anchor)
    panel:ClearAllPoints()
    local right = anchor.GetRight and anchor:GetRight()
    local screen = UIParent and UIParent.GetRight and UIParent:GetRight()
    if right and screen and right + WIDTH + 4 > screen then
        panel:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -4, 0)   -- no room on the right: go left
    else
        panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 4, 0)
    end
end

function Legend:Toggle()
    local anchor = _G.BaggerFrame
    if not anchor then
        return
    end
    if not panel then
        build(anchor)
    end
    if panel:IsShown() then
        panel:Hide()
    else
        refreshKeyring()
        place(anchor)
        panel:Show()
    end
end
