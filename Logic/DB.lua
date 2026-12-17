-- SavedVariables helpers: migration, character key, position validation.
-- Pure logic: no WoW API calls. See specs/001-combined-bag-categories/contracts/saved-variables.md.
local _, ns = ...

local DB = {}
ns.DB = DB

local VERSION = 2

local POINTS = {
    TOPLEFT = true,
    TOP = true,
    TOPRIGHT = true,
    LEFT = true,
    CENTER = true,
    RIGHT = true,
    BOTTOMLEFT = true,
    BOTTOM = true,
    BOTTOMRIGHT = true,
}

DB.DEFAULT_POSITION = { point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", x = -60, y = 120 }

-- Returns db brought up to the current schema; unknown keys are kept.
function DB.Migrate(db)
    if type(db) ~= "table" then
        db = {}
    end
    db.version = VERSION
    if type(db.chars) ~= "table" then
        db.chars = {}
    end
    -- v1 -> v2: characters gain `separateGroups` (absent = off). Only a malformed value is dropped.
    for _, entry in pairs(db.chars) do
        if type(entry) == "table" and type(entry.separateGroups) ~= "boolean" then
            entry.separateGroups = nil
        end
    end
    return db
end

function DB.CharKey(realm, name)
    return tostring(realm) .. "-" .. tostring(name)
end

local function finite(n)
    -- NaN fails n == n; infinities fail the range check.
    return type(n) == "number" and n == n and n > -math.huge and n < math.huge
end

function DB.ValidPosition(pos)
    if type(pos) ~= "table" then
        return false
    end
    return POINTS[pos.point] == true
        and POINTS[pos.relativePoint] == true
        and finite(pos.x)
        and finite(pos.y)
end

-- Returns a fresh {point, relativePoint, x, y} from the saved position, or from DEFAULT_POSITION
-- when it is missing or invalid. Never returns the saved table itself.
function DB.ResolvePosition(saved)
    local src = DB.ValidPosition(saved) and saved or DB.DEFAULT_POSITION
    return { point = src.point, relativePoint = src.relativePoint, x = src.x, y = src.y }
end

-- True only when the character entry stores separateGroups == true (FR-017, default off).
function DB.ResolveSeparateGroups(entry)
    return type(entry) == "table" and entry.separateGroups == true
end
