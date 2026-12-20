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
            for _, name in ipairs({ "body", "titleBar", "border", "rim", "boxFill", "boxRim" }) do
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
                for _, group in ipairs({ "inset", "overhang", "body" }) do
                    for _, side in ipairs({ "left", "right", "top", "bottom" }) do
                        assert.is_number(m[group][side], tier .. "." .. group .. "." .. side)
                    end
                end
                for _, key in ipairs({ "titleTop", "titleHeight", "footerHeight", "buttonSize",
                    "buttonGap", "margin" }) do
                    assert.is_number(m[key], tier .. "." .. key)
                end
                for _, part in ipairs({ "close", "medallion" }) do
                    for _, key in ipairs({ "x", "y", "size" }) do
                        assert.is_number(m[part][key], tier .. "." .. part .. "." .. key)
                    end
                end
                assert.is_number(m.medallion.rim, tier .. ".medallion.rim")
            end
        end)

        it("fits the title bar and the footer inside the insets", function()
            for _, tier in ipairs(TIERS) do
                local m = Theme.METRICS[tier]
                assert.is_true(m.titleTop + m.titleHeight <= m.inset.top, tier)
                assert.is_true(m.footerHeight <= m.inset.bottom, tier)
            end
        end)

        it("has title-bar buttons of 16 that fit inside the title bar (T032)", function()
            for _, tier in ipairs(TIERS) do
                local m = Theme.METRICS[tier]
                assert.equal(16, m.buttonSize, tier)
                assert.is_true(m.buttonSize <= m.titleHeight, tier)
            end
        end)

        it("has a close button of 28 at the top-right corner (T034)", function()
            assert.same({ x = 0, y = 3, size = 28 }, Theme.METRICS.metal.close)
            assert.same({ x = 0, y = 1, size = 28 }, Theme.METRICS.plain.close)
        end)

        -- The other buttons are anchored to the close button's side, so they share its centre.
        it("centres the row of buttons on the title bar", function()
            for _, tier in ipairs(TIERS) do
                local m = Theme.METRICS[tier]
                assert.equal(m.titleTop + m.titleHeight / 2, m.close.size / 2 - m.close.y, tier)
            end
        end)

        it("keeps the close button above the first row of slots and on screen", function()
            local GRID_PADDING = 8 -- Layout.DEFAULTS.padding
            for _, tier in ipairs(TIERS) do
                local m = Theme.METRICS[tier]
                local _, right, top = Theme.ClampInsets(tier)
                assert.is_true(m.close.size - m.close.y <= m.inset.top + GRID_PADDING, tier)
                assert.is_true(m.close.x <= right and m.close.y <= top, tier)
            end
        end)

        -- SC-003: the corner icon hangs below the title bar, but not into the first item slot.
        it("keeps the corner icon above the first row of slots", function()
            local GRID_PADDING = 8 -- Layout.DEFAULTS.padding
            for _, tier in ipairs(TIERS) do
                local m = Theme.METRICS[tier]
                assert.is_true(m.medallion.size - m.medallion.y <= m.inset.top + GRID_PADDING, tier)
            end
        end)

        it("has a ring of 50 centred at (16, -12) around an icon of 44 in the metal tier (T031)", function()
            local icon = Theme.METRICS.metal.medallion
            assert.equal(50, icon.size)
            assert.equal(44, icon.size - 2 * icon.rim)
            assert.same({ 16, -12 }, { icon.x + icon.size / 2, icon.y - icon.size / 2 })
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
            assert.is_table(Theme.METAL_ATLASES) -- an empty list keeps the plain tier
            for key, name in pairs(Theme.METAL_ATLASES) do
                assert.is_number(key)
                assert.is_string(name)
            end
        end)
    end)

    it("names the art of the ring and the part of it to show", function()
        assert.is_string(Theme.RING.atlas)
        local part = Theme.RING.part
        assert.is_true(0 <= part.left and part.left < part.right and part.right <= 1)
        assert.is_true(0 <= part.top and part.top < part.bottom and part.bottom <= 1)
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

    -- Geometry (data-model.md § Metrics "Derived") ------------------------------------------------

    local MIN_WIDTH = 320 -- UI.MIN_WIDTH

    describe("WindowSize", function()
        it("is the grid size plus the insets", function()
            for _, tier in ipairs(TIERS) do
                local inset = Theme.METRICS[tier].inset
                local w, h = Theme.WindowSize(500, 300, tier, MIN_WIDTH)
                assert.equal(500 + inset.left + inset.right, w, tier)
                assert.equal(300 + inset.top + inset.bottom, h, tier)
            end
        end)

        it("applies minWidth to the grid width", function()
            for _, tier in ipairs(TIERS) do
                local inset = Theme.METRICS[tier].inset
                local w = Theme.WindowSize(100, 50, tier, MIN_WIDTH)
                assert.equal(MIN_WIDTH + inset.left + inset.right, w, tier)
            end
        end)

        it("treats an unknown tier as plain", function()
            local w, h = Theme.WindowSize(500, 300, "plain", MIN_WIDTH)
            assert.same({ w, h }, { Theme.WindowSize(500, 300, "velvet", MIN_WIDTH) })
            assert.same({ w, h }, { Theme.WindowSize(500, 300, nil, MIN_WIDTH) })
        end)
    end)

    describe("GridOrigin", function()
        it("is the top-left inset", function()
            for _, tier in ipairs(TIERS) do
                local inset = Theme.METRICS[tier].inset
                assert.same({ inset.left, inset.top }, { Theme.GridOrigin(tier) }, tier)
            end
        end)

        it("treats an unknown tier as plain", function()
            assert.same({ Theme.GridOrigin("plain") }, { Theme.GridOrigin("velvet") })
        end)
    end)

    -- SetClampRectInsets(left, right, top, bottom): negative left and bottom, positive right and
    -- top make the clamped rectangle larger than the frame.
    describe("ClampInsets", function()
        it("covers the overhang and the part of the corner icon outside the window", function()
            for _, tier in ipairs(TIERS) do
                local m = Theme.METRICS[tier]
                local left, right, top, bottom = Theme.ClampInsets(tier)
                assert.is_true(left <= -m.overhang.left and left <= m.medallion.x, tier .. " left")
                assert.is_true(top >= m.overhang.top and top >= m.medallion.y, tier .. " top")
                assert.equal(m.overhang.right, right, tier .. " right")
                assert.equal(-m.overhang.bottom, bottom, tier .. " bottom")
                assert.is_true(left <= 0 and top >= 0, tier .. " never smaller than the window")
            end
        end)

        it("takes the larger of the overhang and the icon", function()
            local m = Theme.METRICS.plain
            m.overhang = { left = 12, right = 3, top = 2, bottom = 4 }
            m.medallion = { x = -5, y = 7, size = 32 }
            assert.same({ -12, 3, 7, -4 }, { Theme.ClampInsets("plain") })
        end)

        it("ignores an icon that lies inside the window", function()
            local m = Theme.METRICS.plain
            m.overhang = { left = 0, right = 0, top = 0, bottom = 0 }
            m.medallion = { x = 4, y = -4, size = 32 }
            local left, right, top, bottom = Theme.ClampInsets("plain")
            assert.is_true(left == 0 and right == 0 and top == 0 and bottom == 0)
        end)
    end)

    describe("TitleWidth", function()
        -- SC-003: icon, title, three buttons and close button never overlap.
        it("is positive at the minimum window width and at the largest grid", function()
            for _, tier in ipairs(TIERS) do
                assert.is_true(Theme.TitleWidth(MIN_WIDTH, tier) > 0, tier .. " narrow")
                local largest = Theme.WindowSize(1000, 620, tier, MIN_WIDTH)
                assert.is_true(Theme.TitleWidth(largest, tier) > 0, tier .. " wide")
            end
        end)

        it("is what the icon, the buttons, the gaps and the margins leave", function()
            local m = Theme.METRICS.plain
            m.medallion = { x = -6, y = 6, size = 32 }  -- right edge at 26
            m.close = { x = -1, y = -1, size = 24 }     -- left edge at 25 from the right
            m.buttonSize, m.buttonGap, m.margin = 20, 2, 8
            -- 400 - 26 - 25 - 3 * (20 + 2) - 2 * 8
            assert.equal(267, Theme.TitleWidth(400, "plain"))
        end)
    end)

    describe("footer", function()
        -- Estimates, not measured: no document gives pixel widths for these two texts (001 only
        -- estimated the minimum width of 320). Checklist row V17 confirms them in game.
        local COUNTER_BOX_WIDTH = 64 -- "999/999" in the readout font plus the box's padding
        local MONEY_WIDTH = 140      -- "999999g 99s 99c" with the three coin icons

        it("fits the widest counter box and six-figure money at the minimum width", function()
            for _, tier in ipairs(TIERS) do
                local m = Theme.METRICS[tier]
                -- a margin at each end and one between the two
                local needed = COUNTER_BOX_WIDTH + MONEY_WIDTH + 3 * m.margin
                assert.is_true(needed <= MIN_WIDTH - m.inset.left - m.inset.right, tier)
            end
        end)
    end)
end)
