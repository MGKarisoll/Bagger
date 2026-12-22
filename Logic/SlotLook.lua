-- SlotLook: which art each piece of an item slot uses, and the colour of the quality mark
-- (005, contracts/item-slots.md § ns.SlotLook, research R1, R6). Pure: no game API.
local _, ns = ...

local SlotLook = {}
ns.SlotLook = SlotLook

SlotLook.PLAIN = "plain" -- the piece is drawn without client art
SlotLook.SHARED = "shared" -- the border is part of the background art
-- Common: the client's own bags mark common items too, in grey, and poor items not at all
-- (gates G2b, G4c; the user's decision of 2026-12-22).
SlotLook.MIN_QUALITY = 1

-- Art per piece, best first (data-model.md § Art record). A file path is listed only with the
-- in-game gate that showed it named beside it (research § Gate results).
SlotLook.CANDIDATES = {
    background = {
        -- G2b: the client's own empty slot, at the slot's size; no border drawn in (G3).
        { kind = "atlas", name = "bags-item-slot64" },
    },
    border = {
        -- G1b: the file exists. G2b: the client's slots draw it at 64 on a slot of 37, so it
        -- extends 13.5 beyond each edge. G3: one unit down; the rims of neighbours do not touch.
        { kind = "file", name = "Interface\\Buttons\\UI-Quickslot2", outset = 13.5, y = -1, reach = 1 },
    },
    quality = {
        -- G1b: the file exists. G2b: the client's slots draw it at the slot's size, tinted.
        { kind = "file", name = "Interface\\Common\\WhiteIconFrame" },
    },
}

local function firstExisting(records, exists)
    for _, record in ipairs(records) do
        if exists(record) then
            return record
        end
    end
    return SlotLook.PLAIN
end

local function chooseBorder(look, exists)
    local background = look.background
    if type(background) == "table" and background.bordered then
        return SlotLook.SHARED
    end
    return firstExisting(SlotLook.CANDIDATES.border, exists)
end

-- The look of the session: one art record, PLAIN or (border only) SHARED per piece.
function SlotLook.Choose(exists)
    local look = { background = firstExisting(SlotLook.CANDIDATES.background, exists) }
    look.border = chooseBorder(look, exists)
    look.quality = firstExisting(SlotLook.CANDIDATES.quality, exists)
    return look
end

-- The art of `piece` failed: it is plain from now on. A border that was part of a dropped
-- background chooses again.
function SlotLook.Drop(look, piece, exists)
    look[piece] = SlotLook.PLAIN
    if piece == "background" and look.border == SlotLook.SHARED then
        look.border = chooseBorder(look, exists)
    end
    return look
end

-- r, g, b of the first source that has a colour for `quality`, or nothing.
function SlotLook.QualityColor(quality, sources)
    if type(quality) ~= "number" or quality < SlotLook.MIN_QUALITY or type(sources) ~= "table" then
        return nil
    end
    for _, source in ipairs(sources) do
        local c = type(source) == "table" and source[quality]
        if type(c) == "table" and type(c.r) == "number" and type(c.g) == "number" and type(c.b) == "number" then
            return c.r, c.g, c.b
        end
    end
    return nil
end

-- The piece's wording in /bagger debug.
function SlotLook.Describe(look, piece)
    local art = type(look) == "table" and look[piece]
    if art == SlotLook.SHARED then
        local background = look.background
        return "client art (part of " .. tostring(type(background) == "table" and background.name) .. ")"
    end
    if type(art) == "table" then
        return "client art (" .. tostring(art.name) .. ")"
    end
    return SlotLook.PLAIN
end
