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
    return NUM_BAG_SLOTS or 4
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
    button:Hide()
    free[#free + 1] = button
end

local function overlayOf(button)
    local overlay = button.baggerOverlay
    if not overlay then
        overlay = button:CreateTexture(nil, "OVERLAY")
        overlay:SetAllPoints(button)
        if overlay.SetColorTexture then
            overlay:SetColorTexture(0, 0, 0, 0.55)
        else
            overlay:SetTexture(0, 0, 0, 0.55)
        end
        overlay:Hide()
        button.baggerOverlay = overlay
    end
    return overlay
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

-- The count FontString, created when the template has none (OVERLAY, bottom right).
local function countOf(button)
    local fs = button.baggerCount
    if not fs then
        fs = findChild(button, "FontString", { "Count", "countString" }, "Count")
        if not fs and button.CreateFontString then
            fs = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
            fs:SetPoint("BOTTOMRIGHT", -5, 2)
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

local function setIcon(button, texture, desaturated)
    local icon = iconOf(button)
    if not icon then
        return
    end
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
    setIcon(button, facts and facts.texture or nil, facts and facts.locked)
    setCount(button, facts and facts.count or 0)
    setQuality(button, facts and facts.quality or nil)
    setCooldown(button, rec.bag, rec.slot)
    local overlay = overlayOf(button)
    if facts == nil and rec.specialty == true then
        overlay:Show()
    else
        overlay:Hide()
    end
end
