-- ItemButtons: pooled ContainerFrameItemButtonTemplate buttons, one holder frame per carried bag.
-- See specs/001-combined-bag-categories/research.md R6 (pool, holder/ID convention) and R13
-- (specialty dimming), contracts/ui-window.md § Item button. UNVERIFIED IN GAME: needs the
-- quickstart checklist. Bagger never acts on items itself: clicks, drags and tooltips are the
-- template's (Principle III).
local _, ns = ...

local ItemButtons = {}
ns.ItemButtons = ItemButtons

local SLOTS_PER_BAG = 36
local TEMPLATE = "ContainerFrameItemButtonTemplate"

local holders = {} -- [bag] = frame whose GetID() is the bag (the template reads the parent's ID)
local free = {} -- buttons not bound to a (bag, slot)
local bound = {} -- [bag][slot] = button
local count = 0 -- buttons created so far

local function maxBag()
    return ns.Compat.MaxBag()
end

-- Pure: pool size for the given number of bag slots (backpack included).
function ItemButtons.PoolSize(numBagSlots)
    return (numBagSlots + 1) * SLOTS_PER_BAG
end

local function holderFor(bag)
    local holder = holders[bag]
    if not holder then
        holder = CreateFrame("Frame", nil, UIParent)
        holder:SetID(bag)
        holder:SetSize(1, 1)
        holders[bag] = holder
    end
    return holder
end

-- New button, parented to the holder of `bag`. Out of combat only (callers check).
local function createButton(bag)
    count = count + 1
    -- Named because older Classic helpers (SetItemButtonTexture, ...) find their children as
    -- _G[name .. "IconTexture"]; the name is required by the game, not a Bagger global.
    local button = CreateFrame("Button", "BaggerItemButton" .. count, holderFor(bag), TEMPLATE)
    button:Hide()
    return button
end

-- Out of combat, at PLAYER_LOGIN: create the holders and the full pool.
function ItemButtons.Init()
    if InCombatLockdown() then
        return
    end
    for bag = 0, maxBag() do
        holderFor(bag)
    end
    while count < ItemButtons.PoolSize(maxBag()) do
        free[#free + 1] = createButton(0)
    end
end

-- Parent every holder to `parent` (the window's content frame) so the window hides its buttons.
-- Out of combat only.
function ItemButtons.SetHolderParent(parent)
    if InCombatLockdown() then
        return false
    end
    for bag = 0, maxBag() do
        holderFor(bag):SetParent(parent)
    end
    return true
end

-- Binds a pooled button to (bag, slot) and returns it. Out of combat only: returns nil in
-- combat unless the slot is already bound (the pool can only grow out of combat).
function ItemButtons.Acquire(bag, slot)
    local list = bound[bag]
    if not list then
        list = {}
        bound[bag] = list
    end
    local button = list[slot]
    if button then
        return button
    end
    if InCombatLockdown() then
        return nil
    end
    button = table.remove(free) or createButton(bag)
    local holder = holderFor(bag)
    if button:GetParent() ~= holder then
        button:SetParent(holder)
    end
    button:SetID(slot)
    list[slot] = button
    return button
end

-- Returns the button of (bag, slot) to the pool (slot gone after a bag change). Out of combat.
function ItemButtons.Release(bag, slot)
    local list = bound[bag]
    local button = list and list[slot]
    if not button or InCombatLockdown() then
        return
    end
    list[slot] = nil
    ItemButtons.Clear(button)
    button:Hide()
    button:ClearAllPoints()
    free[#free + 1] = button
end

-- Fills a texture with a solid colour: SetColorTexture where it exists, else the older
-- SetTexture(r, g, b, a) form. A texture with neither draws nothing, so SetVertexColor alone is not
-- enough.
local function solid(tex, r, g, b, a)
    if tex.SetColorTexture then
        tex:SetColorTexture(r, g, b, a)
    else
        tex:SetTexture(r, g, b, a)
    end
end

-- Slot background owned by Bagger: the client's own empty-slot art on BACKGROUND, filling the
-- button, created lazily once per button and always shown (empty and occupied slots; icons draw
-- above it), so empty slots stay visible even when the template's frame art is absent. The art is
-- the first working candidate below; ItemButtons.emptySlotArt names the one chosen ("solid" = the
-- plain dark square fallback), printed by /bagger debug. UNVERIFIED IN GAME.
local ART_CANDIDATES = {
    { kind = "atlas", name = "bags-item-slot64" },
    { kind = "file", name = "Interface\\Buttons\\UI-EmptySlot-Disabled" },
    { kind = "file", name = "Interface\\Buttons\\UI-Slot-Background" },
    { kind = "file", name = "Interface\\PaperDoll\\UI-Backpack-EmptySlot" },
    { kind = "file", name = "Interface\\Buttons\\UI-EmptySlot" },
}
ItemButtons.ArtCandidates = ART_CANDIDATES

local function tryCandidate(tex, c)
    if c.kind == "atlas" then
        local api = _G.C_Texture
        if not (tex.SetAtlas and api and api.GetAtlasInfo and api.GetAtlasInfo(c.name)) then
            return false
        end
        return pcall(tex.SetAtlas, tex, c.name) and true or false
    end
    if not pcall(tex.SetTexture, tex, c.name) then
        return false
    end
    return tex.GetTexture ~= nil and tex:GetTexture() ~= nil
end

-- Applies the empty-slot art to `tex`; picks (and remembers) the first candidate that works.
local function applyArt(tex)
    local chosen = ItemButtons.emptySlotArt
    if chosen == nil then
        for _, c in ipairs(ART_CANDIDATES) do
            if tryCandidate(tex, c) then
                ItemButtons.emptySlotArt = c.name
                return
            end
        end
        ItemButtons.emptySlotArt = "solid"
        chosen = "solid"
    end
    if chosen == "solid" then
        solid(tex, 0.05, 0.05, 0.07, 0.9)
        return
    end
    for _, c in ipairs(ART_CANDIDATES) do
        if c.name == chosen then
            tryCandidate(tex, c)
            return
        end
    end
end

local function backgroundOf(button)
    local bg = button.baggerBg
    if not bg and button.CreateTexture then
        bg = button:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints(button)
        applyArt(bg)
        bg:Show()
        button.baggerBg = bg
    end
    return bg
end

local function overlayOf(button)
    local overlay = button.baggerOverlay
    if not overlay then
        overlay = button:CreateTexture(nil, "OVERLAY")
        overlay:SetAllPoints(button)
        solid(overlay, 0, 0, 0, 0.55)
        overlay:Hide()
        button.baggerOverlay = overlay
    end
    return overlay
end

-- Category stripe: 3 px texture on the button's left edge, created lazily once per button and
-- reused. OVERLAY sub-level 1: above Bagger's icon (ARTWORK 7) and the template's frame art, below
-- the count FontString (OVERLAY 7). A plain texture, so it may change in combat.
local STRIPE_WIDTH = 3

local function stripeOf(button)
    local stripe = button.baggerStripe
    if not stripe and button.CreateTexture then
        stripe = button:CreateTexture(nil, "OVERLAY", nil, 1)
        stripe:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
        stripe:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 0, 0)
        stripe:SetWidth(STRIPE_WIDTH)
        stripe:Hide()
        button.baggerStripe = stripe
    end
    return stripe
end

-- r, g, b of the category's colour, or nil when the category/colour is missing or malformed.
local function categoryColor(category)
    local cats = ns.Categories
    local def = category and type(cats) == "table" and type(cats.byKey) == "table" and cats.byKey[category]
    local c = type(def) == "table" and def.color
    if type(c) == "table" and type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number" then
        return c.r, c.g, c.b
    end
    return nil
end

local function setStripe(button, facts, category)
    local r, g, b
    if facts ~= nil then
        r, g, b = categoryColor(category)
    end
    if not r and not button.baggerStripe then
        return
    end
    local stripe = stripeOf(button)
    if not stripe then
        return
    end
    if r then
        solid(stripe, r, g, b, 1)
        stripe:Show()
    else
        stripe:Hide()
    end
end

-- Child lookup that never raises. The Mainline-style template on WoW Forever does not expose every
-- child the Classic helpers (SetItemButtonCount, ...) look up by name, so Bagger resolves children
-- itself and skips what is missing. Cached per button in button.baggerChildren.
local function endsWith(str, suffix)
    return str ~= nil and str:sub(-#suffix) == suffix
end

local function isType(obj, objectType)
    return type(obj) == "table" and obj.GetObjectType ~= nil and obj:GetObjectType() == objectType
end

local function findChild(button, objectType, fields, suffix)
    for _, key in ipairs(fields) do
        if isType(button[key], objectType) then
            return button[key]
        end
    end
    local name = button.GetName and button:GetName()
    if name and isType(_G[name .. suffix], objectType) then
        return _G[name .. suffix]
    end
    if button.GetRegions then
        for _, region in ipairs({ button:GetRegions() }) do
            if isType(region, objectType) and endsWith(region.GetName and region:GetName(), suffix) then
                return region
            end
        end
    end
    return nil
end

local function iconOf(button)
    return findChild(button, "Texture", { "icon", "Icon", "IconTexture" }, "IconTexture")
end

-- Bagger's own icon texture. The Mainline-style template on WoW Forever exposes no usable
-- `icon`/`Icon` texture (seen in game: item slots rendered with no icon), so Bagger always draws
-- its own above the template art: ARTWORK sub-level 7, filling the button, trimmed texcoords.
local function ownIconOf(button)
    local tex = button.baggerIcon
    if not tex and button.CreateTexture then
        tex = button:CreateTexture(nil, "ARTWORK", nil, 7)
        tex:SetPoint("TOPLEFT", button, "TOPLEFT", 2, -2)
        tex:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -2, 2)
        if tex.SetTexCoord then
            tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        end
        tex:Hide()
        button.baggerIcon = tex
    end
    return tex
end

-- The count FontString: the template's when it has one, else Bagger's own, parented to and
-- anchored on the button itself (OVERLAY, bottom right).
local function countOf(button)
    local fs = button.baggerCount
    if not fs then
        fs = findChild(button, "FontString", { "Count", "countString" }, "Count")
        if not fs and button.CreateFontString then
            local ok, made = pcall(button.CreateFontString, button, nil, "OVERLAY", "NumberFontNormal")
            if not ok or not made then
                made = button:CreateFontString(nil, "OVERLAY")
                if made.SetFontObject and _G.NumberFontNormal then
                    made:SetFontObject(_G.NumberFontNormal)
                end
            end
            fs = made
            fs:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -5, 2)
            if fs.SetDrawLayer then
                fs:SetDrawLayer("OVERLAY", 7)
            end
        end
        button.baggerCount = fs
    end
    return fs
end

local function setCount(button, n)
    local fs = countOf(button)
    if not fs then
        return
    end
    if n and n > 1 then
        fs:SetText(n)
        fs:Show()
    else
        fs:SetText("")
        fs:Hide()
    end
end

local function applyIcon(icon, texture, desaturated)
    icon:SetTexture(texture)
    if icon.SetDesaturated then
        icon:SetDesaturated(desaturated and true or false)
    end
    if texture then
        icon:Show()
    else
        icon:Hide()
    end
end

local function setIcon(button, texture, desaturated)
    local own = ownIconOf(button)
    if own then
        applyIcon(own, texture, desaturated)
    end
    local icon = iconOf(button)
    if icon and icon ~= own then
        applyIcon(icon, texture, desaturated)
    end
end

local function setQuality(button, quality)
    local border = button.IconBorder
    if not isType(border, "Texture") then
        return
    end
    local colors = _G.ITEM_QUALITY_COLORS
    local color = quality and quality > 1 and colors and colors[quality]
    if color then
        border:SetVertexColor(color.r, color.g, color.b)
        border:Show()
    else
        border:Hide()
    end
end

-- Empties the visible state of a button (icon, count, quality border, dimming): used on Release so
-- a pooled button never shows a stale item.
function ItemButtons.Clear(button)
    setIcon(button, nil, false)
    setCount(button, 0)
    setQuality(button, nil)
    if button.baggerOverlay then
        button.baggerOverlay:Hide()
    end
    setStripe(button, nil, nil)
end

local function setCooldown(button, bag, slot)
    local start, duration, enable = ns.Compat.GetCooldown(bag, slot)
    local frame = button.Cooldown or button.cooldown
    if not frame and button.GetName and button:GetName() then
        frame = _G[button:GetName() .. "Cooldown"]
    end
    if not frame then
        return
    end
    -- A cooldown frame is cosmetic: a client-side quirk must not break the refresh.
    if CooldownFrame_Set then
        pcall(CooldownFrame_Set, frame, start, duration, enable)
    elseif frame.SetCooldown then
        pcall(frame.SetCooldown, frame, start, duration)
    end
end

-- Icon, count, quality border, lock desaturation, cooldown and specialty dimming, set directly on
-- the resolved children (no Blizzard helper that assumes named children). Textures only, so it is
-- safe in combat.
function ItemButtons.Update(button, rec)
    local facts = rec.facts
    backgroundOf(button)
    setIcon(button, facts and facts.texture or nil, facts and facts.locked)
    setCount(button, facts and facts.count or 0)
    setQuality(button, facts and facts.quality or nil)
    setCooldown(button, rec.bag, rec.slot)
    setStripe(button, facts, rec.category)
    local overlay = overlayOf(button)
    if facts == nil and rec.specialty == true then
        overlay:Show()
    else
        overlay:Hide()
    end
end
