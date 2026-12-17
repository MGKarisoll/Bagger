-- Section headers: a pool of FontStrings placed from Layout.Compute's `headers` table.
-- Pure mapping (Sections.Entries) is unit-tested; the frame work is UNVERIFIED IN GAME.
-- See specs/001-combined-bag-categories/data-model.md § CategorySection, contracts/modules.md.
local _, ns = ...

-- Methods use the colon form of contracts/modules.md § ns.Sections; self is unused.
-- luacheck: ignore 212/self

local Sections = {}
ns.Sections = Sections

local EMPTY_KEY = "EMPTY"

-- Pure: maps layout.headers (key -> {x, y}) to an ordered list of
-- { key, textKey, color (nil for EMPTY), x, y }. Order: category order, then EMPTY.
-- `categories` is ns.Categories (needs .list and .byKey); sections without a header are skipped.
function Sections.Entries(headers, categories)
    local entries = {}
    if type(headers) ~= "table" or type(categories) ~= "table" then
        return entries
    end
    for _, cat in ipairs(categories.list or {}) do
        local pos = headers[cat.key]
        if pos then
            entries[#entries + 1] = {
                key = cat.key,
                textKey = cat.labelKey,
                color = cat.color,
                x = pos.x,
                y = pos.y,
            }
        end
    end
    local pos = headers[EMPTY_KEY]
    if pos then
        entries[#entries + 1] = { key = EMPTY_KEY, textKey = EMPTY_KEY, color = nil, x = pos.x, y = pos.y }
    end
    return entries
end

local pool = {}   -- header FontStrings, grown only to the largest number of visible sections
local FONT_CANDIDATES = { "GameFontNormalSmall", "GameFontNormal", "GameFontHighlightSmall" }

local function fontObject()
    for _, name in ipairs(FONT_CANDIDATES) do
        if _G[name] then
            return name
        end
    end
    return nil
end

local function acquire(index, parent)
    local fs = pool[index]
    if not fs then
        fs = parent:CreateFontString(nil, "OVERLAY", fontObject())
        fs:SetJustifyH("LEFT")
        pool[index] = fs
    end
    return fs
end

-- Places one header per visible section; hides the rest. Outside combat only.
function Sections:Apply(layout)
    if InCombatLockdown and InCombatLockdown() then
        return
    end
    local parent = ns.UI and ns.UI.content
    local anchor = _G.BaggerFrame
    if not parent or not anchor or type(layout) ~= "table" then
        return
    end
    local titleHeight = ns.UI.TITLE_HEIGHT or 0
    local entries = Sections.Entries(layout.headers, ns.Categories)
    for i, entry in ipairs(entries) do
        local fs = acquire(i, parent)
        fs:ClearAllPoints()
        -- Same convention as the item buttons: offsets from the window's top-left corner.
        fs:SetPoint("TOPLEFT", anchor, "TOPLEFT", entry.x, -(entry.y + titleHeight))
        fs:SetText(ns.L[entry.textKey] or entry.textKey)
        if entry.color then
            fs:SetTextColor(entry.color.r, entry.color.g, entry.color.b)
        else
            fs:SetTextColor(1, 1, 1)
        end
        fs:Show()
    end
    for i = #entries + 1, #pool do
        pool[i]:Hide()
    end
end
