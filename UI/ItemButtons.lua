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

-- Pure: pool size for the given number of bag slots (backpack included) plus `keyringSlots`
-- (the keyring's real size, 0/nil without one): (numBagSlots + 1) * 36 + keyringSlots.
function ItemButtons.PoolSize(numBagSlots, keyringSlots)
    return (numBagSlots + 1) * SLOTS_PER_BAG + (keyringSlots or 0)
end

-- The keyring's bag ID and current slot count, or nil, 0 when this client has none (FR-021).
local function keyring()
    local bag = ns.Compat.KeyringBag()
    if bag == nil then
        return nil, 0
    end
    return bag, ns.Compat.GetNumSlots(bag)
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
    ItemButtons.SuppressTemplateArt(button)
    ItemButtons.HookShow(button)
    return button
end

-- Out of combat, at PLAYER_LOGIN: create the holders (keyring included) and the full pool. The
-- pool also grows later, out of combat, in Acquire when the keyring (or a bag) reports more slots
-- than there are buttons.
function ItemButtons.Init()
    if InCombatLockdown() then
        return
    end
    for bag = 0, maxBag() do
        holderFor(bag)
    end
    local keyBag, keySlots = keyring()
    if keyBag ~= nil then
        holderFor(keyBag)
    end
    while count < ItemButtons.PoolSize(maxBag(), keySlots) do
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
    local keyBag = keyring()
    if keyBag ~= nil then
        holderFor(keyBag):SetParent(parent)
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

-- A button that is bound to a slot (so `Update` has run on it), for /bagger debug. The pool is
-- created in advance and `Acquire` pops the last one, so BaggerItemButton1 usually stays unbound
-- and has no Bagger frame yet. nil when nothing is bound.
function ItemButtons.SampleButton()
    local keyBag = keyring()
    for bag = 0, maxBag() do
        local _, button = next(bound[bag] or {})
        if button then
            return button
        end
    end
    if keyBag ~= nil then
        local _, button = next(bound[keyBag] or {})
        return button
    end
    return nil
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

-- The slot's look (005, contracts/item-slots.md): client art or the plain version per piece, chosen
-- when the first slot is drawn and kept for the session.
local look

function ItemButtons.Look()
    if not look then
        look = ns.SlotLook.Choose(ns.Compat.HasArt)
    end
    return look
end

-- Anchors the art around the slot (data-model § Art record): `outset` on all sides, shifted x, y.
local function place(tex, button, record)
    local outset, x, y = record.outset or 0, record.x or 0, record.y or 0
    if tex.ClearAllPoints then
        tex:ClearAllPoints()
    end
    tex:SetPoint("TOPLEFT", button, "TOPLEFT", x - outset, y + outset)
    tex:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", x + outset, y - outset)
end

-- Applies the piece's art record to `tex`. Returns false when the piece is not art; art that fails
-- to apply is dropped for the session, so every slot follows at its next update.
local function applyPiece(tex, button, piece)
    local record = look[piece]
    if type(record) ~= "table" then
        return false
    end
    place(tex, button, record)
    if ns.Compat.SetArt(tex, record) then
        return true
    end
    ns.SlotLook.Drop(look, piece, ns.Compat.HasArt)
    return false
end

-- Slot background owned by Bagger, on BACKGROUND: created once per button and always shown (icons
-- draw above it), so empty slots stay visible even when the template's art is absent. Redrawn only
-- when the look changed. UNVERIFIED IN GAME.
local function backgroundOf(button)
    local bg = button.baggerBg
    if not bg then
        if not button.CreateTexture then
            return nil
        end
        bg = button:CreateTexture(nil, "BACKGROUND")
        button.baggerBg = bg
    end
    local art = ItemButtons.Look().background
    if button.baggerBgArt ~= art then
        if not applyPiece(bg, button, "background") then
            place(bg, button, {})
            solid(bg, 0.05, 0.05, 0.07, 0.9)
        end
        button.baggerBgArt = look.background
        bg:Show()
    end
    return bg
end

-- The plain slot border: four 1 px edge textures on BORDER (above the background, below Bagger's
-- icon on ARTWORK 7), fixed neutral colour. Created only when the look's border is plain, so a slot
-- never shows them beside border art (Layering: background < border < icon < brackets
-- (OVERLAY 5) < specialty overlay (OVERLAY 6) < count (OVERLAY 7)). UNVERIFIED IN GAME.
local FRAME_COLOR = { 0.35, 0.40, 0.50, 1 }
local FRAME_THICKNESS = 1 -- px
ItemButtons.FRAME_COLOR = FRAME_COLOR
local FRAME_EDGES = {
    { "TOPLEFT", "TOPRIGHT", true }, -- top
    { "BOTTOMLEFT", "BOTTOMRIGHT", true }, -- bottom
    { "TOPLEFT", "BOTTOMLEFT", false }, -- left
    { "TOPRIGHT", "BOTTOMRIGHT", false }, -- right
}

-- Four lines along the slot's edge on `layer`, `thickness` units wide; the caller colours them.
local function edgeLines(button, thickness, layer, sublevel)
    local edges = {}
    for i, def in ipairs(FRAME_EDGES) do
        local edge = button:CreateTexture(nil, layer, nil, sublevel)
        edge:SetPoint(def[1], button, def[1], 0, 0)
        edge:SetPoint(def[2], button, def[2], 0, 0)
        if def[3] then
            edge:SetHeight(thickness)
        else
            edge:SetWidth(thickness)
        end
        edges[i] = edge
    end
    return edges
end

local function linesOf(button)
    local edges = button.baggerFrame
    if not edges and button.CreateTexture then
        edges = edgeLines(button, FRAME_THICKNESS, "BORDER")
        for _, edge in ipairs(edges) do
            solid(edge, FRAME_COLOR[1], FRAME_COLOR[2], FRAME_COLOR[3], FRAME_COLOR[4])
            edge:Show()
        end
        -- IsShown makes button.baggerFrame:IsShown() usable in the /run diagnostic.
        edges.IsShown = function(self)
            return self[1] ~= nil and self[1]:IsShown()
        end
        button.baggerFrame = edges
    end
    return edges
end

-- The slot border from the look: one art texture, nothing when the background art has it drawn in,
-- or the plain lines. Call after backgroundOf, whose failing art can change the border.
local function borderOf(button)
    if not button.CreateTexture then
        return
    end
    local art = ItemButtons.Look().border
    if button.baggerBorderArt == art then
        return
    end
    local tex = button.baggerBorder
    if type(art) == "table" then
        if not tex then
            tex = button:CreateTexture(nil, "BORDER")
            button.baggerBorder = tex
        end
        if applyPiece(tex, button, "border") then
            tex:Show()
            button.baggerBorderArt = art
            return
        end
    end
    if tex then
        tex:Hide()
    end
    if look.border == ns.SlotLook.PLAIN then
        linesOf(button)
    end
    button.baggerBorderArt = look.border
end

-- Quality mark of our own (005, research R5): above the icon, below the brackets (5), the dimming
-- (6) and the count (7). Art is one tinted texture, plain is four lines that fill the gap between
-- slot edge and icon. Created the first time a slot needs it. UNVERIFIED IN GAME.
local MARK_SUBLEVEL = 4
local MARK_THICKNESS = 2 -- px
local colorSources -- the client's quality colour tables, fetched once per session

local function hideMark(button)
    if button.baggerMark then
        button.baggerMark:Hide()
    end
    local lines = button.baggerMarkLines
    if lines then -- no default table: nothing is allocated per refresh
        for _, line in ipairs(lines) do
            line:Hide()
        end
    end
end

-- The art mark in the colour, or false when the quality piece is plain (or its art just failed).
local function artMark(button, r, g, b)
    local art = ItemButtons.Look().quality
    if type(art) ~= "table" then
        return false
    end
    local tex = button.baggerMark
    if not tex then
        tex = button:CreateTexture(nil, "OVERLAY", nil, MARK_SUBLEVEL)
        button.baggerMark = tex
    end
    if button.baggerMarkArt ~= art then
        if not applyPiece(tex, button, "quality") then
            tex:Hide()
            return false
        end
        button.baggerMarkArt = art
    end
    tex:SetVertexColor(r, g, b)
    tex:Show()
    return true
end

local function setQuality(button, quality)
    colorSources = colorSources or ns.Compat.QualityColorSources()
    local r, g, b = ns.SlotLook.QualityColor(quality, colorSources)
    if not r or not button.CreateTexture then
        hideMark(button)
        return
    end
    -- Art is never dropped back to, so a slot that has lines has no art mark left to hide.
    if artMark(button, r, g, b) then
        return
    end
    if button.baggerMark then
        button.baggerMark:Hide()
    end
    local lines = button.baggerMarkLines
    if not lines then
        lines = edgeLines(button, MARK_THICKNESS, "OVERLAY", MARK_SUBLEVEL)
        button.baggerMarkLines = lines
    end
    for _, line in ipairs(lines) do
        solid(line, r, g, b, 1)
        line:Show()
    end
end

-- The template's own frame art is suppressed so it never adds an inconsistent second frame. The
-- culprit is not known (normal texture and/or decorative glow fields), so every candidate is
-- cleared, each inside pcall, with every piece optional. Textures only: safe in combat. The
-- standard mouse-over `Highlight` and `Cooldown` are left alone.
local DECORATIVE_FIELDS = {
    "NewItemTexture", "flash", "BattlepayItemTexture", "JunkIcon", "UpgradeIcon", "BagIndicator",
    "ExtendedSlot", "IconBorder",
    -- Fields gate G2a found on this client's template.
    "EmptyBagIcon", "IconQuestTexture", "AugmentBorderAnimTexture",
}

local function hideTexture(tex)
    if type(tex) ~= "table" then
        return
    end
    if tex.SetAlpha then
        tex:SetAlpha(0)
    end
    if tex.Hide then
        tex:Hide()
    end
end

local function clearNormal(button)
    local nt = button.GetNormalTexture and button:GetNormalTexture()
    if nt then
        if nt.SetTexture then
            nt:SetTexture(nil)
        end
        hideTexture(nt)
    end
    if button.SetNormalTexture then
        button:SetNormalTexture(nil)
    end
end

function ItemButtons.SuppressTemplateArt(button)
    pcall(clearNormal, button)
    for _, key in ipairs(DECORATIVE_FIELDS) do
        pcall(hideTexture, button[key])
    end
end

-- Re-applies the suppression whenever the button is shown (the template may set its art again
-- when it updates). HookScript adds to, never replaces, the template's handler. Once per button.
function ItemButtons.HookShow(button)
    if button.baggerShowHooked or type(button.HookScript) ~= "function" then
        return
    end
    if pcall(button.HookScript, button, "OnShow", ItemButtons.SuppressTemplateArt) then
        button.baggerShowHooked = true
    end
end

-- One line for /bagger debug and quickstart §3: the normal texture (path/atlas, or none) and
-- whether Bagger's plain lines are shown, so a persisting blue frame can be traced to its source.
function ItemButtons.DiagnosticLine(button)
    if not button then
        return "slot frame: no bound button yet"
    end
    local nt = button.GetNormalTexture and button:GetNormalTexture()
    local src = "none"
    if nt then
        local ok, v = pcall(function()
            return (nt.GetTexture and nt:GetTexture()) or (nt.GetAtlas and nt:GetAtlas())
        end)
        if ok and v then
            src = tostring(v)
        end
    end
    local f = button.baggerFrame
    return "slot frame: normal texture " .. src .. ", Bagger lines shown " .. tostring(f and f:IsShown() or false)
        .. ((button.GetName and button:GetName()) and (" (" .. button:GetName() .. ")") or "")
end

local function overlayOf(button)
    local overlay = button.baggerOverlay
    if not overlay and button.CreateTexture then
        overlay = button:CreateTexture(nil, "OVERLAY", nil, 6)
        overlay:SetAllPoints(button)
        solid(overlay, 0, 0, 0, 0.55)
        overlay:Hide()
        button.baggerOverlay = overlay
    end
    return overlay
end

-- Category brackets: right-angle L marks at the slot's top-right and bottom-left corners, each made
-- of two thin textures (arms), 4 per button, created lazily once and reused. OVERLAY sub-level 5:
-- above Bagger's icon (ARTWORK 7), the empty-slot art and the template's frame art, below the count
-- FontString (OVERLAY 7). Plain textures, so they may change in combat.
local BRACKET_THICKNESS = 2 -- px
local BRACKET_LENGTH = BRACKET_THICKNESS * 3 -- px, each arm (length = 3x thickness)
local BRACKET_SUBLEVEL = 5
ItemButtons.BRACKET_THICKNESS = BRACKET_THICKNESS
ItemButtons.BRACKET_LENGTH = BRACKET_LENGTH

-- { anchor corner, horizontal-arm?, x/y sign unused } per arm: anchored on the slot's outer corner.
local BRACKET_ARMS = {
    { "TOPRIGHT", true }, -- top edge, ending at the top-right corner
    { "TOPRIGHT", false }, -- right edge, running down from the top-right corner
    { "BOTTOMLEFT", true }, -- bottom edge, starting at the bottom-left corner
    { "BOTTOMLEFT", false }, -- left edge, running up from the bottom-left corner
}

local function bracketsOf(button)
    local arms = button.baggerBrackets
    if not arms and button.CreateTexture then
        arms = {}
        for i, def in ipairs(BRACKET_ARMS) do
            local arm = button:CreateTexture(nil, "OVERLAY", nil, BRACKET_SUBLEVEL)
            arm:SetPoint(def[1], button, def[1], 0, 0)
            if def[2] then
                arm:SetWidth(BRACKET_LENGTH)
                arm:SetHeight(BRACKET_THICKNESS)
            else
                arm:SetWidth(BRACKET_THICKNESS)
                arm:SetHeight(BRACKET_LENGTH)
            end
            arm:Hide()
            arms[i] = arm
        end
        button.baggerBrackets = arms
    end
    return arms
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

local function setBrackets(button, facts, category)
    local r, g, b
    if facts ~= nil then
        r, g, b = categoryColor(category)
    end
    if not r and not button.baggerBrackets then
        return
    end
    local arms = bracketsOf(button)
    if not arms then
        return
    end
    for _, arm in ipairs(arms) do
        if r then
            solid(arm, r, g, b, 1)
            arm:Show()
        else
            arm:Hide()
        end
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

-- Bag glow (007, research R4, R5): one additive wash over the icon area of every slot of the
-- hovered bag, OVERLAY above the dimming (6). Created the first time a slot must show it. Only
-- this texture is touched, never the button itself, so it may change in combat. UNVERIFIED IN GAME.
local function setGlow(button, shown)
    local glow = button.baggerGlow
    if not shown then
        if glow then
            glow:Hide()
        end
        return
    end
    if not glow then
        if not button.CreateTexture then
            return
        end
        local style = ns.BagHover.GLOW
        glow = button:CreateTexture(nil, "OVERLAY", nil, style.sublevel)
        glow:SetPoint("TOPLEFT", button, "TOPLEFT", style.inset, -style.inset)
        glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -style.inset, style.inset)
        solid(glow, style.r, style.g, style.b, style.a)
        if glow.SetBlendMode then
            glow:SetBlendMode(style.blend)
        end
        button.baggerGlow = glow
    end
    glow:Show()
end

local function setBagGlow(bag, shown)
    for _, button in pairs(bound[bag] or {}) do
        setGlow(button, shown)
    end
end

-- Moves the glow to the slots of `bag` (nil: no glow). `Update` keeps it on redrawn slots.
function ItemButtons.SetGlowBag(bag)
    local old = ItemButtons.glowBag
    if bag == old then
        return
    end
    setBagGlow(old, false)
    setBagGlow(bag, true)
    ItemButtons.glowBag = bag
end

-- Empties the visible state of a button (icon, count, quality mark, dimming, bag glow): used on
-- Release so a pooled button never shows a stale item.
function ItemButtons.Clear(button)
    setIcon(button, nil, false)
    setCount(button, 0)
    setQuality(button, nil)
    if button.baggerOverlay then
        button.baggerOverlay:Hide()
    end
    setBrackets(button, nil, nil)
    setGlow(button, false)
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

-- Icon, count, quality mark, lock desaturation, cooldown, specialty dimming and bag glow, set
-- directly on the resolved children (no Blizzard helper that assumes named children). Textures
-- only, so it is safe in combat.
function ItemButtons.Update(button, rec)
    local facts = rec.facts
    ItemButtons.SuppressTemplateArt(button)
    backgroundOf(button)
    borderOf(button)
    setIcon(button, facts and facts.texture or nil, facts and facts.locked)
    setCount(button, facts and facts.count or 0)
    setQuality(button, facts and facts.quality or nil)
    setCooldown(button, rec.bag, rec.slot)
    setBrackets(button, facts, rec.category)
    local overlay = overlayOf(button)
    if overlay then
        if facts == nil and rec.specialty == true then
            overlay:Show()
        else
            overlay:Hide()
        end
    end
    setGlow(button, ItemButtons.glowBag ~= nil and rec.bag == ItemButtons.glowBag)
end
