local load = require("tests.helpers.load")

describe("ItemButtons", function()
    it("sizes the pool as (NUM_BAG_SLOTS + 1) x 36", function()
        local ns = load.load("UI/ItemButtons.lua", {})
        assert.equals(180, ns.ItemButtons.PoolSize(4))
        assert.equals(36, ns.ItemButtons.PoolSize(0))
    end)
end)
