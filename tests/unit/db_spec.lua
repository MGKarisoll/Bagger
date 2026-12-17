-- Spec for Bagger/Logic/DB.lua (T008; implementation lands in T012).
-- Source of truth: specs/001-combined-bag-categories/data-model.md § WindowSettings and
-- contracts/saved-variables.md § Rules.
local load = require("tests.helpers.load").load

describe("ns.DB", function()
    local ns, DB

    before_each(function()
        ns = load("Logic/DB.lua", {})
        DB = ns.DB
    end)

    local function pos(overrides)
        local p = { point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", x = -60, y = 120 }
        for k, v in pairs(overrides or {}) do
            p[k] = v
        end
        return p
    end

    describe("Migrate", function()
        it("turns nil into a fresh v1 table with an empty chars table", function()
            local db = DB.Migrate(nil)
            assert.is_table(db)
            assert.equals(1, db.version)
            assert.is_table(db.chars)
            assert.is_nil(next(db.chars))
        end)

        it("creates chars when a versioned table lacks it", function()
            local db = DB.Migrate({ version = 1 })
            assert.equals(1, db.version)
            assert.is_table(db.chars)
        end)

        it("brings a table without a version up to v1", function()
            local db = DB.Migrate({})
            assert.equals(1, db.version)
            assert.is_table(db.chars)
        end)

        it("keeps unknown keys and existing character data on a v1 table", function()
            local position = pos({ x = 10, y = 20 })
            local input = {
                version = 1,
                chars = { ["Realm-Name"] = { position = position, extra = "keep" } },
                futureSetting = { a = 1 },
            }
            local db = DB.Migrate(input)
            assert.equals(1, db.version)
            assert.same({ a = 1 }, db.futureSetting)
            assert.equals("keep", db.chars["Realm-Name"].extra)
            assert.same(position, db.chars["Realm-Name"].position)
        end)

        it("keeps unknown keys when migrating an older table", function()
            local db = DB.Migrate({ legacy = true })
            assert.is_true(db.legacy)
            assert.equals(1, db.version)
        end)

        it("is idempotent", function()
            local once = DB.Migrate({ version = 1, chars = { ["R-N"] = {} }, other = 5 })
            local twice = DB.Migrate(once)
            assert.same(once, twice)
        end)
    end)

    describe("CharKey", function()
        it("joins realm and name with a dash", function()
            assert.equals("Realm-Name", DB.CharKey("Realm", "Name"))
        end)

        it("passes through non-ASCII (ruRU) realm and character names", function()
            assert.equals("Разделенные-Игрок", DB.CharKey("Разделенные", "Игрок"))
        end)
    end)

    describe("DEFAULT_POSITION", function()
        it("is BOTTOMRIGHT, BOTTOMRIGHT, -60, 120", function()
            assert.same(
                { point = "BOTTOMRIGHT", relativePoint = "BOTTOMRIGHT", x = -60, y = 120 },
                DB.DEFAULT_POSITION
            )
        end)

        it("is itself a valid position", function()
            assert.is_true(DB.ValidPosition(DB.DEFAULT_POSITION))
        end)
    end)

    describe("ValidPosition", function()
        local POINTS = {
            "TOPLEFT",
            "TOP",
            "TOPRIGHT",
            "LEFT",
            "CENTER",
            "RIGHT",
            "BOTTOMLEFT",
            "BOTTOM",
            "BOTTOMRIGHT",
        }

        it("accepts every documented anchor point for point and relativePoint", function()
            for _, p in ipairs(POINTS) do
                assert.is_true(DB.ValidPosition(pos({ point = p })), p)
                assert.is_true(DB.ValidPosition(pos({ relativePoint = p })), p)
            end
        end)

        it("accepts zero, negative and fractional coordinates", function()
            assert.is_true(DB.ValidPosition(pos({ x = 0, y = 0 })))
            assert.is_true(DB.ValidPosition(pos({ x = -1234.5, y = 0.25 })))
        end)

        it("rejects nil and non-table values", function()
            assert.is_false(DB.ValidPosition(nil))
            assert.is_false(DB.ValidPosition("BOTTOMRIGHT"))
            assert.is_false(DB.ValidPosition(42))
            assert.is_false(DB.ValidPosition(true))
        end)

        it("rejects non-number x or y", function()
            assert.is_false(DB.ValidPosition(pos({ x = "10" })))
            assert.is_false(DB.ValidPosition(pos({ y = "10" })))
            assert.is_false(DB.ValidPosition(pos({ x = true })))
            assert.is_false(DB.ValidPosition(pos({ y = {} })))
            assert.is_false(DB.ValidPosition(pos({ x = false })))
        end)

        it("rejects missing x or y", function()
            local noX = pos()
            noX.x = nil
            local noY = pos()
            noY.y = nil
            assert.is_false(DB.ValidPosition(noX))
            assert.is_false(DB.ValidPosition(noY))
        end)

        it("rejects NaN x or y", function()
            local nan = 0 / 0
            assert.is_false(DB.ValidPosition(pos({ x = nan })))
            assert.is_false(DB.ValidPosition(pos({ y = nan })))
        end)

        it("rejects infinite x or y", function()
            assert.is_false(DB.ValidPosition(pos({ x = math.huge })))
            assert.is_false(DB.ValidPosition(pos({ x = -math.huge })))
            assert.is_false(DB.ValidPosition(pos({ y = math.huge })))
            assert.is_false(DB.ValidPosition(pos({ y = -math.huge })))
        end)

        it("rejects an unknown or malformed anchor point", function()
            assert.is_false(DB.ValidPosition(pos({ point = "MIDDLE" })))
            assert.is_false(DB.ValidPosition(pos({ relativePoint = "MIDDLE" })))
            assert.is_false(DB.ValidPosition(pos({ point = "bottomright" })))
            assert.is_false(DB.ValidPosition(pos({ point = "" })))
            assert.is_false(DB.ValidPosition(pos({ point = 5 })))
            assert.is_false(DB.ValidPosition(pos({ relativePoint = false })))
        end)

        it("rejects missing anchor points", function()
            local noPoint = pos()
            noPoint.point = nil
            local noRel = pos()
            noRel.relativePoint = nil
            assert.is_false(DB.ValidPosition(noPoint))
            assert.is_false(DB.ValidPosition(noRel))
        end)

        it("never raises on bad input", function()
            for _, bad in ipairs({ {}, { point = {} }, { x = {} }, "x", 0 }) do
                assert.has_no.errors(function()
                    DB.ValidPosition(bad)
                end)
            end
        end)
    end)

    describe("ResolvePosition", function()
        it("returns a copy of a valid saved position", function()
            local saved = pos({ point = "TOPLEFT", relativePoint = "TOPLEFT", x = 10, y = -20 })
            local r = DB.ResolvePosition(saved)
            assert.same(saved, r)
            assert.is_not.equals(saved, r)
        end)

        it("falls back to the default for nil or invalid input", function()
            for _, bad in ipairs({ "x", {}, pos({ point = "NOPE" }), pos({ x = 0 / 0 }) }) do
                assert.same(DB.DEFAULT_POSITION, DB.ResolvePosition(bad))
            end
            assert.same(DB.DEFAULT_POSITION, DB.ResolvePosition(nil))
        end)

        it("does not hand out the default table itself", function()
            assert.is_not.equals(DB.DEFAULT_POSITION, DB.ResolvePosition(nil))
        end)
    end)
end)
