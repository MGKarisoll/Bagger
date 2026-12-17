-- Compat.KeyringBag / GetNumSlots for the keyring (FR-021, R14).
local load = require("tests.helpers.load")

describe("Compat keyring", function()
    local Compat
    local function setup(api)
        _G.C_Container = { GetContainerNumSlots = function(bag) return api[bag] end }
        Compat = load.load("Compat.lua", {}).Compat
    end
    after_each(function()
        _G.C_Container, _G.KEYRING_CONTAINER, _G.GetKeyRingSize = nil, nil, nil
    end)

    describe("KeyringBag", function()
        it("returns KEYRING_CONTAINER when it is a number with API slots", function()
            _G.KEYRING_CONTAINER = -1
            setup({ [-1] = 32 })
            assert.equal(-1, Compat.KeyringBag())
            assert.is_true(Compat.HasKeyring)
        end)

        it("is nil when the global is absent", function()
            setup({ [-1] = 32 })
            assert.is_nil(Compat.KeyringBag())
            assert.is_false(Compat.HasKeyring)
        end)

        it("is nil when the global is not a number", function()
            _G.KEYRING_CONTAINER = "-1"
            setup({ [-1] = 32 })
            assert.is_nil(Compat.KeyringBag())
        end)

        it("is nil when the API reports zero or no slots", function()
            _G.KEYRING_CONTAINER = -1
            setup({ [-1] = 0 })
            assert.is_nil(Compat.KeyringBag())
            setup({})
            assert.is_nil(Compat.KeyringBag())
        end)
    end)

    describe("GetNumSlots", function()
        before_each(function() _G.KEYRING_CONTAINER = -1 end)

        it("uses GetKeyRingSize when smaller than the API count", function()
            _G.GetKeyRingSize = function() return 8 end
            setup({ [-1] = 32 })
            assert.equal(8, Compat.GetNumSlots(-1))
        end)

        it("never exceeds the API count", function()
            _G.GetKeyRingSize = function() return 40 end
            setup({ [-1] = 32 })
            assert.equal(32, Compat.GetNumSlots(-1))
        end)

        it("returns the API count when GetKeyRingSize is missing", function()
            setup({ [-1] = 32 })
            assert.equal(32, Compat.GetNumSlots(-1))
        end)

        it("returns the API count when GetKeyRingSize gives 0, nil or a non-number", function()
            setup({ [-1] = 32 })
            for _, v in ipairs({ 0, "8" }) do
                _G.GetKeyRingSize = function() return v end
                assert.equal(32, Compat.GetNumSlots(-1))
            end
            _G.GetKeyRingSize = function() return nil end
            assert.equal(32, Compat.GetNumSlots(-1))
        end)

        it("leaves other bags unaffected", function()
            _G.GetKeyRingSize = function() return 8 end
            setup({ [-1] = 32, [0] = 16, [1] = 20 })
            assert.equal(16, Compat.GetNumSlots(0))
            assert.equal(20, Compat.GetNumSlots(1))
            assert.equal(0, Compat.GetNumSlots(2))
        end)

        it("does not shrink any bag when there is no keyring", function()
            _G.KEYRING_CONTAINER = nil
            _G.GetKeyRingSize = function() return 8 end
            setup({ [-1] = 32 })
            assert.equal(32, Compat.GetNumSlots(-1))
        end)
    end)
end)
