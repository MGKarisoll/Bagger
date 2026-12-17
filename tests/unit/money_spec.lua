-- Spec for Logic/Money.lua: plain-text money fallback for the footer (FR-015).
local load = require("tests.helpers.load").load

describe("ns.MoneyText", function()
    local M

    before_each(function()
        M = load("Logic/Money.lua", {}).MoneyText
    end)

    it("splits copper into gold, silver, copper", function()
        assert.same({ 12, 34, 56 }, { M.Split(123456) })
        assert.same({ 0, 0, 0 }, { M.Split(0) })
    end)

    it("treats invalid input as zero", function()
        assert.same({ 0, 0, 0 }, { M.Split(nil) })
        assert.same({ 0, 0, 0 }, { M.Split(-5) })
        assert.same({ 0, 0, 0 }, { M.Split(0 / 0) })
        assert.same({ 0, 0, 0 }, { M.Split("x") })
    end)

    it("shows zero money as 0c", function()
        assert.equals("0c", M.Format(0))
    end)

    it("drops leading zero units", function()
        assert.equals("5c", M.Format(5))
        assert.equals("1s 5c", M.Format(105))
        assert.equals("1g 0s 0c", M.Format(10000))
    end)

    it("keeps six-figure gold whole", function()
        assert.equals("999999g 99s 99c", M.Format(9999999999))
    end)

    it("accepts custom suffixes", function()
        assert.equals("1з 2с 3м", M.Format(10203, { gold = "з", silver = "с", copper = "м" }))
    end)
end)
