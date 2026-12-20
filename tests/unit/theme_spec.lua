-- Logic/Theme.lua (004, contracts/ui-skin.md § ns.Theme): constants, the tier decision and the
-- window geometry of both tiers.
local load = require("tests.helpers.load").load

local TIERS = { "metal", "plain" }

-- WCAG relative luminance and contrast ratio of two opaque colours (r, g, b in 0..1).
local function luminance(r, g, b)
    local function linear(c)
        return c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4
    end
    return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
end

local function contrast(a, b)
    local hi, lo = math.max(a, b), math.min(a, b)
    return (hi + 0.05) / (lo + 0.05)
end

describe("Theme", function()
    local Theme, Categories

    before_each(function()
        local ns = load("Logic/Categories.lua")
        load("Logic/Theme.lua", ns)
        Theme, Categories = ns.Theme, ns.Categories
    end)

    describe("PickTier", function()
        it("is metal only with all three capabilities", function()
            assert.equal("metal", Theme.PickTier({ windowLayout = true, panelLayout = true, atlases = true }))
        end)

        it("is plain when any one is false or missing", function()
            for _, key in ipairs({ "windowLayout", "panelLayout", "atlases" }) do
                local caps = { windowLayout = true, panelLayout = true, atlases = true }
                caps[key] = false
                assert.equal("plain", Theme.PickTier(caps), key .. " = false")
                caps[key] = nil
                assert.equal("plain", Theme.PickTier(caps), key .. " = nil")
            end
        end)

        it("is plain for nil and for a non-table", function()
            assert.equal("plain", Theme.PickTier(nil))
            assert.equal("plain", Theme.PickTier("metal"))
            assert.equal("plain", Theme.PickTier(true))
            assert.equal("plain", Theme.PickTier(3))
        end)
    end)

    describe("COLORS", function()
        it("has four numbers in 0..1 for every colour", function()
            for _, name in ipairs({ "body", "titleBar", "border", "rim", "rimOn", "boxFill", "boxRim" }) do
                assert.is_table(Theme.COLORS[name], name)
            end
            for name, color in pairs(Theme.COLORS) do
                for _, channel in ipairs({ "r", "g", "b", "a" }) do
                    local v = color[channel]
                    assert.is_number(v, name .. "." .. channel)
                    assert.is_true(v >= 0 and v <= 1, name .. "." .. channel)
                end
            end
        end)

        it("has a see-through body and a title bar darker than it", function()
            local body, bar = Theme.COLORS.body, Theme.COLORS.titleBar
            assert.is_true(body.a < 1)
            assert.is_true(luminance(bar.r, bar.g, bar.b) < luminance(body.r, body.g, body.b))
        end)

        it("has a brighter rim for the on state", function()
            local off, on = Theme.COLORS.rim, Theme.COLORS.rimOn
            assert.is_true(luminance(on.r, on.g, on.b) > luminance(off.r, off.g, off.b))
        end)

        -- FR-013, SC-006. The body colour before 004 gave 3.1 for JUNK, the darkest category.
        it("keeps every category colour readable on the body", function()
            local body = Theme.COLORS.body
            local bodyLum = luminance(body.r, body.g, body.b)
            for _, cat in ipairs(Categories.list) do
                local ratio = contrast(luminance(cat.color.r, cat.color.g, cat.color.b), bodyLum)
                assert.is_true(ratio >= 3.0, ("%s: %.2f"):format(cat.key, ratio))
            end
        end)
    end)

    describe("METRICS", function()
        it("has every metric for both tiers", function()
            for _, tier in ipairs(TIERS) do
                local m = Theme.METRICS[tier]
                assert.is_table(m, tier)
                for _, group in ipairs({ "inset", "overhang" }) do
                    for _, side in ipairs({ "left", "right", "top", "bottom" }) do
                        assert.is_number(m[group][side], tier .. "." .. group .. "." .. side)
                    end
                end
                for _, key in ipairs({ "titleHeight", "footerHeight", "buttonSize", "buttonGap", "margin" }) do
                    assert.is_number(m[key], tier .. "." .. key)
                end
                for _, part in ipairs({ "close", "medallion" }) do
                    for _, key in ipairs({ "x", "y", "size" }) do
                        assert.is_number(m[part][key], tier .. "." .. part .. "." .. key)
                    end
                end
            end
        end)

        it("fits the title bar and the footer inside the insets", function()
            for _, tier in ipairs(TIERS) do
                local m = Theme.METRICS[tier]
                assert.is_true(m.titleHeight <= m.inset.top, tier)
                assert.is_true(m.footerHeight <= m.inset.bottom, tier)
                assert.is_true(m.buttonSize <= m.titleHeight, tier)
            end
        end)
    end)

    describe("names", function()
        it("has candidate fonts for every kind of text", function()
            for _, kind in ipairs({ "title", "readout", "inactive" }) do
                local list = Theme.FONTS[kind]
                assert.is_table(list, kind)
                assert.is_true(#list > 0, kind)
                for _, name in ipairs(list) do
                    assert.is_string(name)
                end
            end
        end)

        it("has the icon, the two layout names and a list of atlas names", function()
            assert.is_string(Theme.ICON)
            assert.is_string(Theme.WINDOW_LAYOUT)
            assert.is_string(Theme.PANEL_LAYOUT)
            assert.is_table(Theme.METAL_ATLASES) -- may be empty (gate G1 not run or failed)
            for key, name in pairs(Theme.METAL_ATLASES) do
                assert.is_number(key)
                assert.is_string(name)
            end
        end)
    end)

    describe("PickFont", function()
        local function existing(...)
            local known = {}
            for _, name in ipairs({ ... }) do
                known[name] = true
            end
            return function(name) return known[name] end
        end

        it("returns the first candidate that exists", function()
            assert.equal("A", Theme.PickFont({ "A", "B", "C" }, existing("A", "B", "C")))
            assert.equal("B", Theme.PickFont({ "A", "B", "C" }, existing("C", "B")))
        end)

        it("returns nil when none exists", function()
            assert.is_nil(Theme.PickFont({ "A", "B" }, existing()))
            assert.is_nil(Theme.PickFont({}, existing("A")))
        end)
    end)
end)
