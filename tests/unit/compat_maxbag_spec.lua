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
