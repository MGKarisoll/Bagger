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

-- classID, subclassID from the instant (client DB) lookup, else the cached GetItemInfo; nil, nil
-- when neither is available yet (the slot is then "pending", FR-011).
local function readClass(itemID, link)
    local instant = legacyFn("GetItemInfoInstant")
    if instant then
        local _, _, _, _, _, classID, subclassID = instant(itemID or link)
        if classID ~= nil then
            return classID, subclassID
        end
    end
    local info = legacyFn("GetItemInfo")
    if info then
        local r = { info(link or itemID) }
        if r[12] ~= nil then
            return r[12], r[13]
        end
    end
    return nil, nil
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
    local classID, subclassID = readClass(itemID, link)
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
