-- Legend panel (FR-012): category colour swatches plus the dimmed specialty-slot swatch, then a
-- text-only line per specialty-bag block (006 FR-009) and for the keyring.
-- Pure row list (Legend.Rows) is unit-tested; the frame work is UNVERIFIED IN GAME.
-- See specs/001-combined-bag-categories/contracts/ui-window.md § Legend, research R8/R13.
local _, ns = ...

-- Methods use the colon form of contracts/modules.md; self is unused.
-- luacheck: ignore 212/self

local Legend = {}
ns.Legend = Legend

Legend.bagKinds = {} -- kinds of the specialty-bag blocks, in block order (SetBagKinds)

local SPECIALTY_KEY = "SPECIALTY_SLOT"
local ROW_HEIGHT = 18
local SWATCH = 12
local LABEL_GAP = 6
local MIN_WIDTH = 190 -- without the side insets of the skin
local GAP = 4     -- between the borders of the window and the panel

-- Pure: ordered rows { key, labelKey, color } for ns.Categories.list (display order).
-- `categories` is ns.Categories; the specialty row is added by the frame code.
-- Each kind in the optional list `bagKinds` adds a text-only SPECIALTY_BAG row (006 FR-009).
-- With `hasKeyring` a text-only KEYRING row (no color) is appended last (002 FR-012).
function Legend.Rows(categories, hasKeyring, bagKinds)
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
    for _, kind in ipairs(bagKinds or {}) do
        rows[#rows + 1] = { key = "SPECIALTY_BAG", labelKey = ns.BagKinds.LabelKey(kind) }
    end
    if hasKeyring then
        rows[#rows + 1] = { key = "KEYRING", labelKey = "KEYRING_SECTION" }
    end
    return rows
end

-- Pure: the panel width, without the skin's side insets, that holds every row: a margin, the
-- swatch column, the widest of `labelWidths` and a margin, but never less than MIN_WIDTH.
function Legend.Width(labelWidths, margin)
    local widest = 0
    for _, width in ipairs(labelWidths) do
        widest = math.max(widest, width)
    end
    return math.max(MIN_WIDTH, math.ceil(2 * margin + SWATCH + LABEL_GAP + widest))
end

local function setColor(texture, r, g, b, a)
    if texture.SetColorTexture then
        texture:SetColorTexture(r, g, b, a)
    else
        texture:SetTexture(r, g, b, a)
    end
end

local panel          -- built once, lazily, on the first Toggle
local content        -- holds swatches and labels, above the chrome
local metrics        -- ns.Theme.METRICS of the look the panel was built with
local keyringLabel   -- text-only row, shown only while a keyring exists
local rowCount       -- fixed rows: categories and the specialty-slot swatch
local bagLabels = {} -- pooled text-only rows, one per specialty-bag block
local fixedLabels = {} -- labels of the fixed rows

-- Top-left corner of row `index` inside the panel, below the title bar.
local function rowOrigin(index)
    local inset = metrics.inset
    return inset.left + metrics.margin, -(inset.top + metrics.margin + (index - 1) * ROW_HEIGHT) - 2
end

local function addLabel(text)
    local label = content:CreateFontString(nil, "OVERLAY", ns.Skin.Font("readout"))
    label:SetJustifyH("LEFT")
    label:SetText(text)
    return label
end

local function addRow(index, text)
    local x, y = rowOrigin(index)
    local slot = content:CreateTexture(nil, "ARTWORK")
    slot:SetSize(SWATCH, SWATCH)
    slot:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
    local label = addLabel(text)
    label:SetPoint("LEFT", slot, "RIGHT", LABEL_GAP, 0)
    fixedLabels[#fixedLabels + 1] = label
    return slot
end

-- Text only, aligned with the other labels; no swatch.
local function addTextRow(index, text)
    local x, y = rowOrigin(index)
    local label = addLabel(text)
    label:SetPoint("TOPLEFT", panel, "TOPLEFT", x + SWATCH + LABEL_GAP, y)
    return label
end

-- Fits the panel to the widest label shown: text width depends on the locale and the client font.
local function fitWidth(hasKeyring)
    local widths = {}
    for _, label in ipairs(fixedLabels) do
        widths[#widths + 1] = label:GetStringWidth()
    end
    for i = 1, #Legend.bagKinds do
        widths[#widths + 1] = bagLabels[i]:GetStringWidth()
    end
    if hasKeyring then
        widths[#widths + 1] = keyringLabel:GetStringWidth()
    end
    local inset = metrics.inset
    panel:SetWidth(inset.left + Legend.Width(widths, metrics.margin) + inset.right)
end

-- Re-evaluated on every Toggle: the keyring row follows ns.Compat.KeyringBag() ~= nil and sits
-- below the bag-kind rows.
local function refreshKeyring()
    local has = ns.Compat.KeyringBag() ~= nil
    local above = rowCount + #Legend.bagKinds
    local x, y = rowOrigin(above + 1)
    keyringLabel:ClearAllPoints()
    keyringLabel:SetPoint("TOPLEFT", panel, "TOPLEFT", x + SWATCH + LABEL_GAP, y)
    if has then
        keyringLabel:Show()
    else
        keyringLabel:Hide()
    end
    -- The panel has no footer: below the rows only the border's part of the bottom inset.
    local inset = metrics.inset
    panel:SetHeight(inset.top + 2 * metrics.margin + (above + (has and 1 or 0)) * ROW_HEIGHT
        + inset.bottom - metrics.footerHeight)
    fitWidth(has)
end

-- Font strings are created on first need, reused afterwards and hidden when unused.
local function refreshBagKinds()
    local kinds = Legend.bagKinds
    for i, kind in ipairs(kinds) do
        local labelKey = ns.BagKinds.LabelKey(kind)
        local text = ns.L[labelKey] or labelKey
        local label = bagLabels[i]
        if label then
            label:SetText(text)
            label:Show()
        else
            bagLabels[i] = addTextRow(rowCount + i, text)
        end
    end
    for i = #kinds + 1, #bagLabels do
        bagLabels[i]:Hide()
    end
    refreshKeyring()
end

local function build(anchor)
    panel = CreateFrame("Frame", nil, UIParent)
    panel:SetFrameStrata(anchor:GetFrameStrata() or "MEDIUM")
    panel:SetClampedToScreen(true)   -- stays on screen even when the window sits at an edge

    local chrome = ns.Skin.ApplyWindow(panel, { portrait = false })
    metrics = ns.Theme.METRICS[chrome.tier]

    local title = chrome.titleBar:CreateFontString(nil, "OVERLAY", ns.Skin.Font("title"))
    title:SetPoint("LEFT", chrome.titleBar, "LEFT", metrics.margin, 0)
    title:SetText(ns.L.LEGEND or "LEGEND")

    content = CreateFrame("Frame", nil, panel)
    content:SetAllPoints(panel)

    local rows = Legend.Rows(ns.Categories)
    for i, row in ipairs(rows) do
        local swatch = addRow(i, ns.L[row.labelKey] or row.labelKey)
        setColor(swatch, row.color.r, row.color.g, row.color.b, 1)
    end

    -- Specialty row: dark slot-like background with the 55% black overlay of ItemButtons on top.
    local n = #rows + 1
    local slot = addRow(n, ns.L[SPECIALTY_KEY] or SPECIALTY_KEY)
    setColor(slot, 0.2, 0.2, 0.2, 1)
    local dim = content:CreateTexture(nil, "OVERLAY")
    dim:SetAllPoints(slot)
    setColor(dim, 0, 0, 0, 0.55)

    rowCount = n
    keyringLabel = addTextRow(n + 1, ns.L.KEYRING_SECTION or "Keyring")
    refreshBagKinds()
    panel:Hide()

    if anchor.HookScript then
        anchor:HookScript("OnHide", function()
            panel:Hide()
        end)
    end
end

-- The specialty-bag blocks of the last layout pass. Plain frame and text only, so safe in combat.
function Legend:SetBagKinds(kinds)
    local copy = {}
    for i, kind in ipairs(kinds or {}) do
        copy[i] = kind
    end
    Legend.bagKinds = copy
    if panel then
        refreshBagKinds()
    end
end

-- Plain (non-secure) frame: never anchors to or moves BaggerFrame's own points. The gap is
-- widened by what the two frames draw outside their rectangles, on the left also by the window's
-- corner icon, so the borders never overlap.
local function place(anchor)
    panel:ClearAllPoints()
    local over = metrics.overhang
    local windowLeft, windowRight = ns.Theme.ClampInsets(ns.Skin.Tier())
    local gapRight = GAP + windowRight + over.left
    local gapLeft = GAP - windowLeft + over.right
    local right = anchor.GetRight and anchor:GetRight()
    local screen = UIParent and UIParent.GetRight and UIParent:GetRight()
    if right and screen and right + gapRight + panel:GetWidth() + over.right > screen then
        panel:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -gapLeft, 0)   -- no room on the right: go left
    else
        panel:SetPoint("TOPLEFT", anchor, "TOPRIGHT", gapRight, 0)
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
