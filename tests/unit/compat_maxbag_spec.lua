-- Compat.MaxBag: shared carried-bag upper bound (NUM_BAG_SLOTS + optional reagent slots).
local load = require("tests.helpers.load")

describe("Compat.MaxBag", function()
    local function maxbag()
        return load.load("Compat.lua", {}).Compat.MaxBag()
    end
    after_each(function() _G.NUM_BAG_SLOTS, _G.NUM_REAGENTBAG_SLOTS = nil, nil end)

    it("defaults to 4 when the globals are missing", function()
        assert.equal(4, maxbag())
    end)

    it("is NUM_BAG_SLOTS when there is no reagent slot", function()
        _G.NUM_BAG_SLOTS = 4
        assert.equal(4, maxbag())
    end)

    it("adds reagent bag slots (bag 5)", function()
        _G.NUM_BAG_SLOTS, _G.NUM_REAGENTBAG_SLOTS = 4, 1
        assert.equal(5, maxbag())
    end)
end)

-- T038: the reagent bag slots are the carried-bag IDs above NUM_BAG_SLOTS.
describe("Compat.IsReagentBag", function()
    local function compat()
        return load.load("Compat.lua", {}).Compat
    end
    after_each(function() _G.NUM_BAG_SLOTS, _G.NUM_REAGENTBAG_SLOTS = nil, nil end)

    it("is false for every bag on a client without reagent bag slots", function()
        local c = compat()
        for bag = -2, 6 do
            assert.is_false(c.IsReagentBag(bag))
        end
        _G.NUM_BAG_SLOTS = 4
        c = compat()
        assert.is_false(c.IsReagentBag(5))
    end)

    it("is true for the bag IDs above NUM_BAG_SLOTS up to MaxBag", function()
        _G.NUM_BAG_SLOTS, _G.NUM_REAGENTBAG_SLOTS = 4, 1
        local c = compat()
        for bag = -2, 4 do
            assert.is_false(c.IsReagentBag(bag))
        end
        assert.is_true(c.IsReagentBag(5))
        assert.is_false(c.IsReagentBag(6))
    end)

    it("is false with zero reagent slots and for a value that is not a number", function()
        _G.NUM_BAG_SLOTS, _G.NUM_REAGENTBAG_SLOTS = 4, 0
        local c = compat()
        assert.is_false(c.IsReagentBag(5))
        assert.is_false(c.IsReagentBag(nil))
        assert.is_false(c.IsReagentBag("5"))
    end)
end)
