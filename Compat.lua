-- Compat: the single place where client build differences live (Principle I).
-- Prefers C_Container.* when present, else the legacy globals; every API is looked up at call
-- time and guarded, so a missing function degrades instead of erroring.
-- See specs/001-combined-bag-categories/contracts/modules.md § ns.Compat, research R2-R4, R13.
local _, ns = ...

local Compat = {}
ns.Compat = Compat

local BACKPACK = 0

-- Highest carried-bag ID: NUM_BAG_SLOTS, plus the reagent bag slot(s) on builds that have them
-- (a Mainline-style client puts the fifth carried bag at ID 5). The one shared upper bound for
-- Inventory, the item-button pool and the bag hooks. Nil-safe: both globals are optional.
function Compat.MaxBag()
    local n = type(NUM_BAG_SLOTS) == "number" and NUM_BAG_SLOTS or 4
    if type(NUM_REAGENTBAG_SLOTS) == "number" then
        n = n + NUM_REAGENTBAG_SLOTS
    end
    return n
end

-- True for a reagent bag slot: the carried-bag IDs above NUM_BAG_SLOTS, on builds that have
-- NUM_REAGENTBAG_SLOTS. Such a bag reports bag family 0 on this client (003 research, checklist
-- S4), so it is told by its bag ID.
function Compat.IsReagentBag(bag)
    if type(bag) ~= "number" or type(NUM_REAGENTBAG_SLOTS) ~= "number" then
        return false
    end
    local first = (type(NUM_BAG_SLOTS) == "number" and NUM_BAG_SLOTS or 4) + 1
    return bag >= first and bag <= Compat.MaxBag()
end

local function containerFn(name)
    local c = C_Container
    if type(c) == "table" and type(c[name]) == "function" then
        return c[name]
    end
    return nil
end

local function legacyFn(name)
    local f = _G[name]
    if type(f) == "function" then
        return f
    end
    return nil
end

-- C_Container first, then the legacy global of the same shape.
local function resolve(containerName, legacyName)
    return containerFn(containerName) or legacyFn(legacyName)
end

local function itemIDFromLink(link)
    if type(link) ~= "string" then
        return nil
    end
    local id = link:match("item:(%d+)")
    return id and tonumber(id) or nil
end

-- C_Item.GetItemFamily when it exists (the only form on this client, gate G7), else the global.
local function itemFamilyFn()
    local c = C_Item
    if type(c) == "table" and type(c.GetItemFamily) == "function" then
        return c.GetItemFamily
    end
    return legacyFn("GetItemFamily")
end

-- Diagnostic flags are computed on access so they reflect the client as it is now.
local flags = {
    HasContainerAPI = function()
        return containerFn("GetContainerItemInfo") ~= nil
    end,
    HasInstantInfo = function()
        return legacyFn("GetItemInfoInstant") ~= nil
    end,
    HasQuestInfo = function()
        return resolve("GetContainerItemQuestInfo", "GetContainerItemQuestInfo") ~= nil
    end,
    HasBagFamily = function()
        return resolve("GetContainerNumFreeSlots", "GetContainerNumFreeSlots") ~= nil
    end,
    HasKeyring = function()
        return Compat.KeyringBag() ~= nil
    end,
    -- 003 (contracts/sort.md): the item-moving call, or nil when this client has neither form.
    -- This is the only item-moving call in the addon; ns.Sorter is its only caller, for sorting and
    -- for emptying a bag (008).
    PickupItem = function()
        return resolve("PickupContainerItem", "PickupContainerItem")
    end,
    HasPickup = function()
        return resolve("PickupContainerItem", "PickupContainerItem") ~= nil
    end,
    HasItemFamily = function()
        return itemFamilyFn() ~= nil
    end,
}

setmetatable(Compat, {
    __index = function(_, key)
        local f = flags[key]
        if f then
            return f()
        end
        return nil
    end,
})

-- True when something is on the cursor: CursorHasItem(), else GetCursorInfo() ~= nil (it returns
-- no value at all for an empty cursor, gate G2), else false.
function Compat.CursorBusy()
    local has = legacyFn("CursorHasItem")
    if has then
        return has() and true or false
    end
    local info = legacyFn("GetCursorInfo")
    if info then
        return info() ~= nil
    end
    return false
end

-- Puts a picked-up item back. Called by ns.Sorter only, after a drop the game refused while sorting
-- or emptying a bag (003 R13, 008 R6).
function Compat.ClearCursor()
    local f = legacyFn("ClearCursor")
    if f then
        f()
    end
end

-- 008 (contracts/empty-bag.md § ns.Compat, research R1, R9): the questions behind the emptying click.

local function modifierDown(name)
    local f = legacyFn(name)
    return f ~= nil and f() and true or false
end

-- True when Shift is held and no other modifier is. A missing function counts as "not down".
function Compat.OnlyShiftDown()
    return modifierDown("IsShiftKeyDown")
        and not (modifierDown("IsControlKeyDown") or modifierDown("IsAltKeyDown")
            or modifierDown("IsMetaKeyDown"))
end

-- Whether a spell or item effect is waiting for a target: true or false, or nil when the client has
-- neither function and so cannot tell (emptying is then unavailable).
function Compat.SpellWaiting()
    local f = legacyFn("SpellIsTargeting") or legacyFn("SpellCanTargetItem")
    if not f then
        return nil
    end
    return f() and true or false
end

-- What the client says about the atlas `name`, or nil. Never errors.
local function atlasInfo(name)
    local t = C_Texture
    if type(t) ~= "table" or type(t.GetAtlasInfo) ~= "function" then
        return nil
    end
    local ok, info = pcall(t.GetAtlasInfo, name)
    return ok and info or nil
end

-- True when the client knows the atlas `name`. Never errors.
function Compat.HasAtlas(name)
    return atlasInfo(name) ~= nil
end

-- Shows a part of an atlas on `texture`: `part` has left, right, top and bottom as fractions (0..1)
-- of the atlas. Returns false, with the texture untouched, when the client lacks the art.
function Compat.SetAtlasPart(texture, name, part)
    local info = atlasInfo(name)
    if type(info) ~= "table" then
        return false
    end
    local file = info.file or info.filename
    local left, right, top, bottom =
        info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord
    if not (file and left and right and top and bottom) then
        return false
    end
    local width, height = right - left, bottom - top
    texture:SetTexture(file)
    texture:SetTexCoord(left + width * part.left, left + width * part.right,
        top + height * part.top, top + height * part.bottom)
    return true
end

-- Frame art (004, contracts/ui-skin.md § ns.Compat): the game's nine-slice helper and the round
-- portrait crop. Their names appear in this file only.

local function applyLayoutFn()
    local util = NineSliceUtil
    if type(util) == "table" and type(util.ApplyLayoutByName) == "function" then
        return util.ApplyLayoutByName
    end
    return nil
end

-- True when the game's frame helper exists and knows the layout `layoutName`. Never errors.
function Compat.HasNineSlice(layoutName)
    if type(layoutName) ~= "string" or not applyLayoutFn() then
        return false
    end
    if type(NineSliceUtil.GetLayout) == "function" then
        local ok, layout = pcall(NineSliceUtil.GetLayout, layoutName)
        return ok and type(layout) == "table"
    end
    return type(NineSliceLayouts) == "table" and type(NineSliceLayouts[layoutName]) == "table"
end

-- Draws the layout's border pieces on `frame`. Returns true on success.
function Compat.ApplyNineSlice(frame, layoutName)
    local apply = applyLayoutFn()
    if not apply then
        return false
    end
    return (pcall(apply, frame, layoutName))
end

-- File ID of the mask the game's own map window uses for its portrait (004 gate G3).
local PORTRAIT_MASK = 130924

local function addRoundMask(texture)
    local mask = texture:GetParent():CreateMaskTexture()
    mask:SetAllPoints(texture)
    mask:SetTexture(PORTRAIT_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    texture:AddMaskTexture(mask)
end

-- Crops `texture` to a circle. Returns false when the client cannot mask textures.
function Compat.MaskRound(texture)
    return (pcall(addRoundMask, texture))
end

-- Shows the image `path` round on `texture` with the first method the client has. Returns
-- "portrait", "mask" or "square" (no round crop: the plain image).
function Compat.SetPortrait(texture, path)
    local setPortrait = legacyFn("SetPortraitToTexture")
    if setPortrait and pcall(setPortrait, texture, path) then
        return "portrait"
    end
    texture:SetTexture(path)
    if Compat.MaskRound(texture) then
        return "mask"
    end
    return "square"
end

-- Item slot art (005, contracts/item-slots.md § ns.Compat, research R2, R6). An art record is
-- { kind = "atlas" | "file", name = string }.

local function isArt(record)
    return type(record) == "table" and (record.kind == "atlas" or record.kind == "file")
        and type(record.name) == "string"
end

-- Whether the client has the art. A file is looked up by GetFileIDFromPath; a client without that
-- function cannot tell, so the answer is yes and only files an in-game gate has shown are listed.
function Compat.HasArt(record)
    if not isArt(record) then
        return false
    end
    if record.kind == "atlas" then
        return Compat.HasAtlas(record.name)
    end
    local lookUp = legacyFn("GetFileIDFromPath")
    if not lookUp then
        return true
    end
    local ok, id = pcall(lookUp, record.name)
    return ok and type(id) == "number" and id > 0
end

local function applyArt(texture, record)
    if record.kind == "atlas" then
        texture:SetAtlas(record.name)
    else
        texture:SetTexture(record.name)
    end
end

-- Sets the art on `texture`. Returns false when the record is malformed or the client refuses.
function Compat.SetArt(texture, record)
    if not isArt(record) then
        return false
    end
    return (pcall(applyArt, texture, record))
end

-- The client's quality colour tables that exist, best first. The tables themselves, not copies.
function Compat.QualityColorSources()
    local out = {}
    if type(BAG_ITEM_QUALITY_COLORS) == "table" then
        out[#out + 1] = BAG_ITEM_QUALITY_COLORS
    end
    if type(ITEM_QUALITY_COLORS) == "table" then
        out[#out + 1] = ITEM_QUALITY_COLORS
    end
    return out
end

-- Slot count as the container API reports it (for the keyring that is its maximum, 32).
local function apiNumSlots(bag)
    local f = resolve("GetContainerNumSlots", "GetContainerNumSlots")
    if not f then
        return 0
    end
    return f(bag) or 0
end

-- The keyring's bag ID, or nil when this client has none (FR-021, R14): the numeric global
-- KEYRING_CONTAINER when the API reports slots for it. No literal fallback (R14).
function Compat.KeyringBag()
    local id = KEYRING_CONTAINER
    if type(id) == "number" and apiNumSlots(id) > 0 then
        return id
    end
    return nil
end

-- For the keyring the API says 32 (its maximum); GetKeyRingSize() is the real, growing size.
function Compat.GetNumSlots(bag)
    local count = apiNumSlots(bag)
    if bag ~= nil and bag == Compat.KeyringBag() and type(GetKeyRingSize) == "function" then
        local size = GetKeyRingSize()
        if type(size) == "number" and size > 0 then
            return size < count and size or count
        end
    end
    return count
end

-- Returns texture, count, locked, quality, link, itemID (any may be nil); texture nil = empty.
local function readItemInfo(bag, slot)
    local f = resolve("GetContainerItemInfo", "GetContainerItemInfo")
    if not f then
        return nil
    end
    local a, b, c, d, _, _, g, _, _, j = f(bag, slot)
    if type(a) == "table" then
        -- C_Container: a table of named fields.
        return a.iconFileID, a.stackCount, a.isLocked, a.quality, a.hyperlink, a.itemID
    end
    -- Legacy: texture, count, locked, quality, readable, lootable, link, filtered, noValue, itemID.
    return a, b, c, d, g, j
end

-- Quest flags; isQuestItem=false and questID=nil when the client has no quest-info API.
local function readQuestInfo(bag, slot)
    local f = resolve("GetContainerItemQuestInfo", "GetContainerItemQuestInfo")
    if not f then
        return false, nil
    end
    local a, b = f(bag, slot)
    if type(a) == "table" then
        return a.isQuestItem and true or false, a.questID
    end
    return a and true or false, b
end

-- One GetItemInfo call per occupied slot: quality (3rd return), maxStack (8th), classID and
-- subclassID (12th, 13th), the crafting-reagent flag (17th; `true` only counts). The instant
-- (client DB) lookup, where it exists, is preferred for the class IDs. Every value is nil (the
-- flag false) while the item is not loaded (the slot is then "pending", FR-011).
local function readItemData(itemID, link)
    local quality, maxStack, classID, subclassID, reagent
    local info = legacyFn("GetItemInfo")
    if info then
        local _
        _, _, quality, _, _, _, _, maxStack, _, _, _, classID, subclassID, _, _, _, reagent =
            info(link or itemID)
    end
    local instant = legacyFn("GetItemInfoInstant")
    if instant then
        local _, _, _, _, _, c, sc = instant(itemID or link)
        if c ~= nil then
            classID, subclassID = c, sc
        end
    end
    return classID, subclassID, maxStack, quality, reagent == true
end

-- The item's bag-family bit mask, or nil when the client cannot tell (yet).
local function readItemFamily(itemID, link)
    local f = itemFamilyFn()
    if not f then
        return nil
    end
    local family = f(itemID or link)
    if type(family) == "number" then
        return family
    end
    return nil
end

function Compat.GetSlotFacts(bag, slot)
    local texture, count, locked, quality, link, itemID = readItemInfo(bag, slot)
    if texture == nil and link == nil and itemID == nil then
        return nil
    end
    if link == nil then
        local linkFn = resolve("GetContainerItemLink", "GetContainerItemLink")
        link = linkFn and linkFn(bag, slot) or nil
    end
    itemID = itemID or itemIDFromLink(link)
    if itemID == nil and link == nil then
        return nil
    end
    local classID, subclassID, maxStack, infoQuality, isReagent = readItemData(itemID, link)
    -- The container API's quality wins when it is a number >= 0 (research R5).
    if type(quality) ~= "number" or quality < 0 then
        quality = infoQuality
    end
    local isQuestItem, questID = readQuestInfo(bag, slot)
    return {
        itemID = itemID,
        link = link,
        texture = texture,
        count = count or 1,
        quality = quality,
        locked = locked and true or false,
        classID = classID,
        subclassID = subclassID,
        isQuestItem = isQuestItem,
        questID = questID,
        maxStack = maxStack,
        itemFamily = readItemFamily(itemID, link),
        isReagent = isReagent,
    }
end

function Compat.GetCooldown(bag, slot)
    local f = resolve("GetContainerItemCooldown", "GetContainerItemCooldown")
    if not f then
        return 0, 0, 0
    end
    local start, duration, enable = f(bag, slot)
    return start or 0, duration or 0, enable or 0
end

function Compat.GetBagFamily(bag)
    if bag == BACKPACK then
        return 0
    end
    local f = resolve("GetContainerNumFreeSlots", "GetContainerNumFreeSlots")
    if not f then
        return 0
    end
    local _, family = f(bag)
    return family or 0
end
