local load = require("tests.helpers.load")

-- Minimal widget stubs (the game is not available here).
local function texture(name)
    local t = { name = name, shown = true }
    function t.GetObjectType() return "Texture" end
    function t.GetName() return name end
    function t.SetTexture(self, v) self.tex = v end
    function t.SetDesaturated(self, v) self.desat = v end
    function t.SetVertexColor(self, r, g, b, a) self.color = { r, g, b, a } end
    function t.SetWidth(self, w) self.width = w end
    function t.SetHeight(self, h) self.height = h end
    function t.GetTexture(self) return self.tex end
    function t.SetAtlas(self, n) self.atlas = n end
    function t.SetAllPoints() end
    function t.SetPoint(self, ...)
        self.points = { ... }
        self.anchors = self.anchors or {}
        self.anchors[#self.anchors + 1] = self.points
    end
    function t.ClearAllPoints(self) self.anchors = nil end
    function t.SetTexCoord(self, ...) self.coords = { ... } end
    function t.SetColorTexture(self, r, g, b, a) self.color = { r, g, b, a } end
    function t.SetBlendMode(self, mode) self.blend = mode end
    function t.Show(self) self.shown = true end
    function t.Hide(self) self.shown = false end
    function t.IsShown(self) return self.shown end
    return t
end

local function fontString(name)
    local f = { name = name, shown = true }
    function f.GetObjectType() return "FontString" end
    function f.GetName() return name end
    function f.SetText(self, v) self.text = v end
    function f.SetPoint(self, ...) self.points = { ... } end
    function f.SetDrawLayer() end
    function f.Show(self) self.shown = true end
    function f.Hide(self) self.shown = false end
    return f
end

local function button(opts)
    opts = opts or {}
    local b = { count = 1, regions = {} } -- `count` is a plain number field, as on the real template
    function b.GetName() return "BaggerItemButtonX" end
    function b.GetRegions(self) return unpack(self.regions) end
    function b.CreateTexture(self, _, layer, ...)
        local t = texture(nil)
        self.allTex = self.allTex or {}
        self.allTex[#self.allTex + 1] = t
        t.layerName = layer
        t.sublevel = select(2, ...)
        if layer == "ARTWORK" then
            self.createdTex = t
        elseif layer == "OVERLAY" then
            self.overlayCount = (self.overlayCount or 0) + 1
            t.layer = { layer, ... }
            self.lastOverlay = t
        end
        return t
    end
    function b.CreateFontString(self)
        self.created = fontString(nil)
        return self.created
    end
    if opts.count then b.Count = fontString("BaggerItemButtonXCount") end
    if opts.icon then b.icon = texture("BaggerItemButtonXIconTexture") end
    return b
end

-- A fresh addon table with the real slot look and Compat (their game names are absent unless a
-- test sets them, so every piece is plain by default); `compat` overrides single Compat members.
local function newNs(compat)
    local ns = load.load("Compat.lua", {})
    load.load("Logic/SlotLook.lua", ns)
    load.load("Logic/BagHover.lua", ns)
    -- The shipped border and quality art (gate results) is tested in slotlook_spec; here a case
    -- that wants art sets its own list, and the others get the plain pieces.
    ns.SlotLook.CANDIDATES.border = {}
    ns.SlotLook.CANDIDATES.quality = {}
    load.load("UI/ItemButtons.lua", ns)
    ns.Compat.MaxBag = function() return 4 end
    ns.Compat.GetCooldown = function() return 0, 0, 0 end
    for k, v in pairs(compat or {}) do
        ns.Compat[k] = v
    end
    return ns
end

describe("ItemButtons", function()
    local ItemButtons
    before_each(function()
        ItemButtons = newNs().ItemButtons
    end)

    it("sizes the pool as (NUM_BAG_SLOTS + 1) x 36", function()
        assert.equals(180, ItemButtons.PoolSize(4))
        assert.equals(36, ItemButtons.PoolSize(0))
    end)

    local rec = { bag = 0, slot = 1, facts = { texture = "tex", count = 5, quality = 3, locked = true } }

    it("does not raise when the button has no children", function()
        local b = button()
        assert.has_no.errors(function() ItemButtons.Update(b, rec) end)
        assert.equals(5, b.created.text) -- count string created on demand
    end)

    it("sets text on an existing Count string and the icon texture", function()
        local b = button({ count = true, icon = true })
        ItemButtons.Update(b, rec)
        assert.equals(5, b.Count.text)
        assert.is_true(b.Count.shown)
        assert.equals("tex", b.icon.tex)
        assert.is_true(b.icon.desat)
        assert.is_nil(b.created)
    end)

    it("finds the Count string through GetRegions by name suffix", function()
        local b = button()
        local fs = fontString("BaggerItemButtonXCount")
        b.regions = { fs }
        ItemButtons.Update(b, rec)
        assert.equals(5, fs.text)
        assert.is_nil(b.created)
    end)

    it("hides the count for a single item and clears an empty slot", function()
        local b = button({ count = true, icon = true })
        ItemButtons.Update(b, { bag = 0, slot = 1, facts = { texture = "t", count = 1 } })
        assert.is_false(b.Count.shown)
        ItemButtons.Update(b, { bag = 0, slot = 1 })
        assert.is_false(b.icon.shown)
    end)

    it("draws its own trimmed icon even when the template has none", function()
        local b = button()
        ItemButtons.Update(b, rec)
        assert.equals("tex", b.createdTex.tex)
        assert.is_true(b.createdTex.shown)
        assert.is_true(b.createdTex.desat)
        assert.same({ 0.07, 0.93, 0.07, 0.93 }, b.createdTex.coords)
    end)

    it("anchors its own count string to the button itself", function()
        local b = button()
        ItemButtons.Update(b, rec)
        assert.equals(b, b.created.points[2])
        assert.equals("BOTTOMRIGHT", b.created.points[1])
    end)

    it("hides the icon and count for an empty slot", function()
        local b = button()
        ItemButtons.Update(b, rec)
        ItemButtons.Update(b, { bag = 0, slot = 1, facts = nil })
        assert.is_false(b.createdTex.shown)
        assert.is_false(b.created.shown)
    end)

    it("Clear wipes icon and count (used on Release)", function()
        local b = button()
        ItemButtons.Update(b, rec)
        ItemButtons.Clear(b)
        assert.is_false(b.createdTex.shown)
        assert.equals("", b.created.text)
        assert.is_false(b.created.shown)
    end)

    describe("own slot background", function()
        local DARK = { 0.05, 0.05, 0.07, 0.9 }

        local function layer(b, name)
            local out = {}
            for _, t in ipairs(b.allTex or {}) do
                if t.layerName == name then out[#out + 1] = t end
            end
            return out
        end
        local function background(b)
            local list = layer(b, "BACKGROUND")
            assert.equals(1, #list)
            return list[1]
        end
        local function atlases(...)
            local known = {}
            for _, n in ipairs({ ... }) do known[n] = true end
            _G.C_Texture = { GetAtlasInfo = function(n) return known[n] and {} or nil end }
        end
        -- A button whose textures refuse atlases.
        local function refusingButton()
            local b = button()
            local orig = b.CreateTexture
            function b.CreateTexture(self, ...)
                local t = orig(self, ...)
                function t.SetAtlas() error("no such art") end
                return t
            end
            return b
        end

        after_each(function() _G.C_Texture = nil end)

        it("is created once per button on BACKGROUND and stays shown for empty and occupied slots", function()
            atlases("bags-item-slot64")
            local b = button()
            ItemButtons.Update(b, { bag = 0, slot = 1 })
            local bg = background(b)
            ItemButtons.Update(b, rec)
            ItemButtons.Update(b, { bag = 0, slot = 1, specialty = true })
            ItemButtons.Clear(b)
            assert.equals(bg, background(b))
            assert.is_true(bg.shown)
        end)

        it("shows the client's art, filling the slot", function()
            atlases("bags-item-slot64")
            local b = button()
            ItemButtons.Update(b, { bag = 0, slot = 1 })
            local bg = background(b)
            assert.equals("bags-item-slot64", bg.atlas)
            assert.is_nil(bg.color)
            assert.same({ { "TOPLEFT", b, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0 } },
                bg.anchors)
        end)

        it("places the art by the record's outset and shift", function()
            local ns = newNs()
            ns.SlotLook.CANDIDATES.background = { { kind = "atlas", name = "a", outset = 3, x = 1, y = -2 } }
            atlases("a")
            local b = button()
            ns.ItemButtons.Update(b, { bag = 0, slot = 1 })
            assert.same({ { "TOPLEFT", b, "TOPLEFT", -2, 1 }, { "BOTTOMRIGHT", b, "BOTTOMRIGHT", 4, -5 } },
                background(b).anchors)
        end)

        it("is a plain dark square without the art", function()
            local b = button()
            ItemButtons.Update(b, { bag = 0, slot = 1 })
            assert.same(DARK, background(b).color)
            assert.is_nil(background(b).atlas)
            assert.equals("plain", ItemButtons.Look().background)
        end)

        it("drops failing art for the session, also on slots drawn earlier", function()
            atlases("bags-item-slot64")
            local first = button()
            ItemButtons.Update(first, { bag = 0, slot = 1 })
            local second = refusingButton()
            assert.has_no.errors(function() ItemButtons.Update(second, { bag = 0, slot = 2 }) end)
            assert.same(DARK, background(second).color)
            assert.equals("plain", ItemButtons.Look().background)
            ItemButtons.Update(first, { bag = 0, slot = 1 })
            assert.same(DARK, background(first).color)
        end)

        it("chooses the look once for all buttons", function()
            local asked = 0
            local ns = newNs({ HasArt = function()
                asked = asked + 1
                return true
            end })
            local look = ns.ItemButtons.Look()
            local n = asked
            ns.ItemButtons.Update(button(), { bag = 0, slot = 1 })
            ns.ItemButtons.Update(button(), { bag = 0, slot = 2 })
            assert.equals(look, ns.ItemButtons.Look())
            assert.equals(n, asked)
        end)

        it("keeps the specialty dimming overlay on top for empty slots", function()
            local b = button()
            ItemButtons.Update(b, { bag = 0, slot = 1, specialty = true })
            assert.is_true(b.lastOverlay.shown)
            assert.equals("OVERLAY", b.lastOverlay.layerName)
        end)
    end)

    describe("what the slot look must not change (005)", function()
        local BUTTON_CALLS = { "SetSize", "SetWidth", "SetHeight", "SetScale", "SetPoint", "ClearAllPoints",
            "SetAllPoints", "SetParent", "Show", "Hide", "SetShown" }

        -- A button that records layout calls on itself and the draw layer of its own count string.
        local function watched()
            local b = button()
            b.layoutCalls = {}
            for _, name in ipairs(BUTTON_CALLS) do
                b[name] = function() b.layoutCalls[#b.layoutCalls + 1] = name end
            end
            local create = b.CreateFontString
            function b.CreateFontString(self)
                local fs = create(self)
                function fs.SetDrawLayer(f, ...) f.layer = { ... } end
                return fs
            end
            return b
        end

        after_each(function() _G.C_Texture = nil end)

        for _, case in ipairs({ { "plain pieces", false }, { "art pieces", true } }) do
            it("keeps icon, brackets, dimming, count and the button with " .. case[1], function()
                local ns = newNs()
                if case[2] then
                    ns.SlotLook.CANDIDATES.border = { { kind = "atlas", name = "edge", outset = 2 } }
                    _G.C_Texture = { GetAtlasInfo = function() return {} end }
                end
                ns.Categories = { byKey = { MISC = { color = { r = 0, g = 0, b = 1 } } } }
                local IB = ns.ItemButtons
                local b = watched()
                IB.Update(b, { bag = 0, slot = 1, category = "MISC", facts = { texture = "t", count = 2 } })
                IB.Update(b, { bag = 0, slot = 1, specialty = true })
                IB.Clear(b)

                assert.same({ "ARTWORK", 7 }, { b.createdTex.layerName, b.createdTex.sublevel })
                assert.same({ { "TOPLEFT", b, "TOPLEFT", 2, -2 }, { "BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2 } },
                    b.createdTex.anchors)
                for _, arm in ipairs(b.baggerBrackets) do
                    assert.same({ "OVERLAY", nil, 5 }, arm.layer)
                end
                assert.same({ "OVERLAY", nil, 6 }, b.baggerOverlay.layer)
                assert.same({ "OVERLAY", 7 }, b.created.layer)
                assert.same({}, b.layoutCalls)
            end)
        end
    end)

    describe("quality mark (005)", function()
        local GREEN, BLUE = { r = 0.1, g = 1, b = 0 }, { r = 0, g = 0.4, b = 0.9 }

        before_each(function()
            _G.ITEM_QUALITY_COLORS = { [0] = GREEN, [1] = GREEN, [2] = GREEN, [3] = BLUE }
        end)
        after_each(function() _G.ITEM_QUALITY_COLORS, _G.C_Texture = nil, nil end)

        local function item(quality)
            return { bag = 0, slot = 1, facts = { texture = "t", count = 1, quality = quality } }
        end
        -- The mark's textures: everything at OVERLAY sub-level 4.
        local function marks(b)
            local out = {}
            for _, t in ipairs(b.allTex or {}) do
                if t.layerName == "OVERLAY" and t.sublevel == 4 then out[#out + 1] = t end
            end
            return out
        end
        local function shownCount(b)
            local n = 0
            for _, t in ipairs(marks(b)) do
                if t.shown then n = n + 1 end
            end
            return n
        end
        local function withArt(extra)
            local ns = newNs()
            local art = { kind = "atlas", name = "glow" }
            for k, v in pairs(extra or {}) do art[k] = v end
            ns.SlotLook.CANDIDATES.quality = { art }
            local known = { glow = {}, ["bags-item-slot64"] = {} }
            _G.C_Texture = { GetAtlasInfo = function(n) return known[n] end }
            return ns.ItemButtons
        end

        it("draws four 2-unit lines in the quality colour along the edge when plain", function()
            local b = button()
            ItemButtons.Update(b, item(2))
            local lines = marks(b)
            assert.equals(4, #lines)
            for _, t in ipairs(lines) do
                assert.is_true(t.width == 2 or t.height == 2)
                assert.same({ 0.1, 1, 0, 1 }, t.color)
                assert.is_true(t.shown)
                for _, anchor in ipairs(t.anchors) do
                    assert.same({ 0, 0 }, { anchor[4], anchor[5] })
                end
            end
        end)

        it("is created only for a slot that needs it, then recoloured and reused", function()
            local b = button()
            ItemButtons.Update(b, item(0))
            assert.equals(0, #marks(b))
            ItemButtons.Update(b, item(2))
            ItemButtons.Update(b, item(3))
            assert.equals(4, #marks(b))
            for _, t in ipairs(marks(b)) do
                assert.same({ 0, 0.4, 0.9, 1 }, t.color)
            end
        end)

        it("is hidden for poor, unknown, uncoloured, empty and cleared slots", function()
            for _, make in ipairs({ { "atlas art", withArt() }, { "plain", newNs().ItemButtons } }) do
                local IB, b = make[2], button()
                local others = { item(0), item(nil), item(9), { bag = 0, slot = 1 } }
                for _, other in ipairs(others) do
                    IB.Update(b, item(2))
                    assert.is_true(shownCount(b) > 0, make[1])
                    IB.Update(b, other)
                    assert.equals(0, shownCount(b), make[1])
                end
                IB.Update(b, item(3))
                IB.Clear(b)
                assert.equals(0, shownCount(b), make[1])
            end
        end)

        it("marks a common item, as the client's bags do", function()
            local b = button()
            ItemButtons.Update(b, item(1))
            assert.equals(4, shownCount(b))
        end)

        it("uses the client's art as one texture, placed and tinted", function()
            local IB = withArt({ outset = 1 })
            local b = button()
            IB.Update(b, item(3))
            local list = marks(b)
            assert.equals(1, #list)
            assert.equals("glow", list[1].atlas)
            assert.same({ 0, 0.4, 0.9 }, list[1].color)
            assert.same({ { "TOPLEFT", b, "TOPLEFT", -1, 1 }, { "BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, -1 } },
                list[1].anchors)
            IB.Update(b, item(2))
            assert.equals(1, #marks(b))
            assert.same({ 0.1, 1, 0 }, list[1].color)
        end)

        it("drops failing art alone and draws the lines instead", function()
            local IB = withArt()
            local first = button()
            IB.Update(first, item(2))
            local second = button()
            local orig = second.CreateTexture
            function second.CreateTexture(self, ...)
                local t = orig(self, ...)
                if t.layerName == "OVERLAY" and t.sublevel == 4 then
                    function t.SetAtlas() error("no such art") end
                end
                return t
            end
            IB.Update(second, item(2))
            assert.equals("plain", IB.Look().quality)
            assert.equals("bags-item-slot64", IB.Look().background.name)
            assert.equals(4, shownCount(second))
            IB.Update(first, item(2))
            assert.equals(4, shownCount(first))
        end)

        it("asks for the colour tables once per session", function()
            local asked = 0
            local ns = newNs({ QualityColorSources = function()
                asked = asked + 1
                return { _G.ITEM_QUALITY_COLORS }
            end })
            ns.ItemButtons.Update(button(), item(2))
            ns.ItemButtons.Update(button(), item(3))
            assert.equals(1, asked)
        end)

        it("hides a template IconBorder", function()
            local b = button()
            b.IconBorder = texture("IconBorder")
            ItemButtons.Update(b, item(3))
            assert.is_false(b.IconBorder.shown)
            assert.is_nil(b.IconBorder.color)
        end)

        it("leaves a slot with all pieces plain with background, lines and the right colour (SC-006)", function()
            local b = button()
            ItemButtons.Update(b, item(3))
            for _, piece in ipairs({ "background", "border", "quality" }) do
                assert.equals("plain", ItemButtons.Look()[piece])
            end
            assert.same({ 0.05, 0.05, 0.07, 0.9 }, b.baggerBg.color)
            assert.is_true(b.baggerFrame:IsShown())
            assert.equals(4, shownCount(b))
            assert.same({ 0, 0.4, 0.9, 1 }, marks(b)[1].color)
        end)
    end)

    describe("bag glow (007)", function()
        local IB, ns, layoutCalls
        -- A pool button that records every layout call made on it.
        local function poolButton(parent)
            local b = button()
            b.parent = parent
            for _, name in ipairs({ "Show", "Hide", "SetShown", "SetPoint", "ClearAllPoints", "SetAllPoints" }) do
                b[name] = function() layoutCalls[#layoutCalls + 1] = name end
            end
            function b.SetParent(self, p)
                self.parent = p
                layoutCalls[#layoutCalls + 1] = "SetParent"
            end
            function b.GetParent(self) return self.parent end
            function b.SetID(self, id)
                self.id = id
                layoutCalls[#layoutCalls + 1] = "SetID"
            end
            return b
        end
        local function holder()
            local f = {}
            function f.SetID() end
            function f.SetSize() end
            function f.SetParent() end
            return f
        end

        before_each(function()
            layoutCalls = {}
            _G.UIParent = {}
            _G.InCombatLockdown = function() return false end
            _G.CreateFrame = function(kind, _, parent)
                if kind == "Button" then
                    return poolButton(parent)
                end
                return holder()
            end
            ns = newNs()
            IB = ns.ItemButtons
        end)
        after_each(function()
            _G.UIParent, _G.InCombatLockdown, _G.CreateFrame = nil, nil, nil
        end)

        -- Bound buttons of `bag`; odd slots are filled, even slots empty.
        local function bind(bag, size)
            local out = {}
            for slot = 1, size do
                local b = IB.Acquire(bag, slot)
                local facts = slot % 2 == 1 and { texture = "t", count = 1 } or nil
                IB.Update(b, { bag = bag, slot = slot, facts = facts })
                out[slot] = b
            end
            return out
        end
        local function glowing(b)
            return b.baggerGlow ~= nil and b.baggerGlow.shown
        end
        local function assertGlow(list, expected)
            for _, b in ipairs(list) do
                assert.equals(expected, glowing(b))
            end
        end
        local function glowTextures(b)
            local n = 0
            for _, t in ipairs(b.allTex or {}) do
                if t.layerName == "OVERLAY" and t.sublevel == 7 then n = n + 1 end
            end
            return n
        end

        it("shows the glow on every bound button of the hovered bag only, then moves it", function()
            local one, two, three = bind(1, 4), bind(2, 4), bind(3, 4)
            IB.SetGlowBag(1)
            assert.equals(1, IB.glowBag)
            assertGlow(one, true)
            assertGlow(two, false)
            assertGlow(three, false)
            IB.SetGlowBag(2)
            assert.equals(2, IB.glowBag)
            assertGlow(one, false)
            assertGlow(two, true)
            assertGlow(three, false)
            IB.SetGlowBag(nil)
            assert.is_nil(IB.glowBag)
            assertGlow(two, false)
        end)

        it("does nothing when the bag is unchanged", function()
            local list = bind(1, 2)
            IB.SetGlowBag(1)
            list[1].baggerGlow:Hide()
            IB.SetGlowBag(1)
            assert.is_false(glowing(list[1]))
        end)

        it("shows nothing for a bag with no bound button", function()
            local list = bind(1, 2)
            assert.has_no.errors(function() IB.SetGlowBag(4) end)
            assertGlow(list, false)
            assert.equals(4, IB.glowBag)
        end)

        it("follows Update: on for rec.bag == glowBag, off otherwise", function()
            local b = button()
            IB.SetGlowBag(2)
            IB.Update(b, { bag = 2, slot = 1 })
            assert.is_true(glowing(b))
            IB.Update(b, { bag = 3, slot = 1 })
            assert.is_false(glowing(b))
            IB.Update(b, { bag = 2, slot = 1, facts = { texture = "t", count = 1 } })
            assert.is_true(glowing(b))
        end)

        it("is on exactly the hovered bag's slots after a redraw with released and new slots", function()
            local one, two = bind(1, 3), bind(2, 3)
            IB.SetGlowBag(1)
            local released = one[3]
            IB.Release(1, 3)
            assert.is_false(glowing(released))
            local added = bind(2, 4)
            assertGlow(added, false)
            assertGlow(bind(1, 2), true)
            assert.equals(two[1], added[1])
        end)

        it("is hidden by Clear", function()
            local b = button()
            IB.SetGlowBag(0)
            IB.Update(b, { bag = 0, slot = 1 })
            IB.Clear(b)
            assert.is_false(glowing(b))
        end)

        it("is not created before it is first needed", function()
            local list = bind(1, 2)
            IB.SetGlowBag(2)
            IB.Clear(list[2])
            IB.SetGlowBag(nil)
            for _, b in ipairs(list) do
                assert.is_nil(b.baggerGlow)
                assert.equals(0, glowTextures(b))
            end
        end)

        it("is created once per button, on OVERLAY 7, inset and styled by GLOW", function()
            local GLOW = ns.BagHover.GLOW
            local b = bind(1, 1)[1]
            IB.SetGlowBag(1)
            IB.SetGlowBag(nil)
            IB.SetGlowBag(1)
            IB.Update(b, { bag = 1, slot = 1 })
            assert.equals(1, glowTextures(b))
            local glow = b.baggerGlow
            assert.same({ "OVERLAY", 7 }, { glow.layerName, glow.sublevel })
            assert.same({ { "TOPLEFT", b, "TOPLEFT", GLOW.inset, -GLOW.inset },
                { "BOTTOMRIGHT", b, "BOTTOMRIGHT", -GLOW.inset, GLOW.inset } }, glow.anchors)
            assert.same({ GLOW.r, GLOW.g, GLOW.b, GLOW.a }, glow.color)
            assert.equals(GLOW.blend, glow.blend)
        end)

        it("works with a texture that has no SetBlendMode", function()
            local b = button()
            local orig = b.CreateTexture
            function b.CreateTexture(self, ...)
                local t = orig(self, ...)
                t.SetBlendMode = nil
                return t
            end
            IB.SetGlowBag(0)
            assert.has_no.errors(function() IB.Update(b, { bag = 0, slot = 1 }) end)
            assert.is_true(glowing(b))
        end)

        it("leaves quality mark, brackets, count, icon and dimming as they were", function()
            ns.Categories = { byKey = { MISC = { color = { r = 0, g = 0, b = 1 } } } }
            _G.ITEM_QUALITY_COLORS = { [3] = { r = 0, g = 0.4, b = 0.9 } }
            finally(function() _G.ITEM_QUALITY_COLORS = nil end)
            local filled = { bag = 1, slot = 1, category = "MISC",
                facts = { texture = "t", count = 3, quality = 3 } }
            local empty = { bag = 1, slot = 2, specialty = true }
            local function state(b)
                local out = {}
                for _, t in ipairs(b.allTex) do
                    if t ~= b.baggerGlow then
                        out[#out + 1] = { t.layerName, t.sublevel or false, t.shown, t.tex or false, t.color or false }
                    end
                end
                return out, b.created.text, b.created.shown
            end
            for _, r in ipairs({ filled, empty }) do
                local b = button()
                IB.SetGlowBag(nil)
                IB.Update(b, r)
                local before = { state(b) }
                IB.SetGlowBag(1)
                IB.Update(b, r)
                assert.is_true(glowing(b))
                assert.same(before, { state(b) })
            end
        end)

        it("washes reagent bag and keyring slots, above the dimming of empty ones", function()
            local other = bind(1, 2)
            for _, bag in ipairs({ 5, -1 }) do
                local empty = { bag = bag, slot = 1, specialty = true }
                local b = IB.Acquire(bag, 1)
                IB.Update(b, empty)
                local dim = b.baggerOverlay
                local color = dim.color
                assert.is_true(dim.shown)

                IB.SetGlowBag(bag)
                assert.is_true(glowing(b))
                assertGlow(other, false)
                assert.is_true(b.baggerGlow.sublevel > dim.sublevel)
                assert.equals(dim.layerName, b.baggerGlow.layerName)
                IB.Update(b, empty)
                assert.is_true(glowing(b))
                assert.is_true(dim.shown)

                IB.SetGlowBag(nil)
                assert.is_false(glowing(b))
                assert.is_true(dim.shown)
                assert.equals(color, dim.color)
            end
        end)

        it("tells two specialty bags of the same kind apart", function()
            local function specialtyBag(bag)
                local out = {}
                for slot = 1, 3 do
                    out[slot] = IB.Acquire(bag, slot)
                    IB.Update(out[slot], { bag = bag, slot = slot, specialty = true, bagKind = "SOUL" })
                end
                return out
            end
            local four, five = specialtyBag(4), specialtyBag(5)
            IB.SetGlowBag(4)
            assertGlow(four, true)
            assertGlow(five, false)
            IB.SetGlowBag(5)
            assertGlow(four, false)
            assertGlow(five, true)
        end)

        it("glows a pinned item of the hovered bag in the pinned section", function()
            load.load("Logic/Layout.lua", ns)
            local function hearthstone(bag)
                return { bag = bag, slot = 1, category = "MISC", specialty = bag == 5,
                    facts = { itemID = ns.Layout.PINNED_ITEMS[1], texture = "t", count = 1 } }
            end
            local section = ns.Layout.Group({ hearthstone(1), hearthstone(5) })[1]
            assert.equals("PINNED", section.key)
            IB.SetGlowBag(5)
            local buttons = {}
            for i, r in ipairs(section.slots) do
                buttons[i] = IB.Acquire(r.bag, r.slot)
                IB.Update(buttons[i], r)
            end
            assert.is_false(glowing(buttons[1]))
            assert.is_true(glowing(buttons[2]))
        end)

        it("never calls a layout method on the button itself", function()
            local list = bind(1, 2)
            layoutCalls = {}
            IB.SetGlowBag(1)
            IB.Update(list[1], { bag = 1, slot = 1 })
            IB.Clear(list[2])
            IB.SetGlowBag(nil)
            assert.same({}, layoutCalls)
        end)

        it("skips a button without CreateTexture", function()
            local b = IB.Acquire(1, 1)
            b.CreateTexture = nil
            assert.has_no.errors(function()
                IB.SetGlowBag(1)
                IB.Update(b, { bag = 1, slot = 1 })
                IB.Clear(b)
                IB.SetGlowBag(nil)
            end)
            assert.is_nil(b.baggerGlow)
        end)
    end)

    describe("keyring (FR-019)", function()
        local frames, combat, keySize
        local function frame(parent)
            local f = { parent = parent, children = {} }
            function f.SetID(self, id) self.id = id end
            function f.GetID(self) return self.id end
            function f.SetSize() end
            function f.SetParent(self, p) self.parent = p end
            function f.GetParent(self) return self.parent end
            function f.Hide() end
            function f.ClearAllPoints() end
            return f
        end
        local function setup(keyBag)
            return newNs({
                KeyringBag = function() return keyBag end,
                GetNumSlots = function(bag) return bag == keyBag and keySize or 0 end,
            }).ItemButtons
        end
        before_each(function()
            frames, combat, keySize = {}, false, 8
            _G.UIParent = {}
            _G.InCombatLockdown = function() return combat end
            _G.CreateFrame = function(_, _, parent)
                local f = frame(parent)
                frames[#frames + 1] = f
                return f
            end
        end)
        after_each(function()
            _G.UIParent, _G.InCombatLockdown, _G.CreateFrame = nil, nil, nil
        end)

        local function holderWithId(id)
            for _, f in ipairs(frames) do
                if f.id == id and f.parent == _G.UIParent then return f end
            end
        end

        it("adds the keyring size to the pool size", function()
            assert.equals(188, setup(-1).PoolSize(4, 8))
            assert.equals(180, setup(-1).PoolSize(4))
        end)

        it("creates a holder with SetID(KeyringBag()) and a pool that includes the keyring", function()
            local IB = setup(-1)
            IB.Init()
            assert.is_not_nil(holderWithId(-1))
            local holders = 0
            for _, f in ipairs(frames) do
                if f.id ~= nil then holders = holders + 1 end
            end
            assert.equals(5 + 1, holders) -- bags 0..4 and the keyring
            assert.equals(#frames - 6, IB.PoolSize(4, 8)) -- buttons only
        end)

        it("creates no keyring holder and no extra buttons without a keyring", function()
            local IB = setup(nil)
            IB.Init()
            assert.is_nil(holderWithId(-1))
            assert.equals(5 + 180, #frames)
        end)

        it("parents the keyring holder with the others", function()
            local IB = setup(-1)
            IB.Init()
            local parent = {}
            assert.is_true(IB.SetHolderParent(parent))
            local keyHolder
            for _, f in ipairs(frames) do
                if f.id == -1 then keyHolder = f end
            end
            assert.equals(parent, keyHolder.parent)
        end)

        it("acquires a keyring slot bound to the keyring holder and releases it", function()
            local IB = setup(-1)
            IB.Init()
            local holder
            for _, f in ipairs(frames) do
                if f.id == -1 then holder = f end
            end
            local before = #frames
            local b = IB.Acquire(-1, 3)
            assert.equals(holder, b:GetParent())
            assert.equals(3, b:GetID())
            assert.equals(b, IB.Acquire(-1, 3))
            assert.equals(before, #frames) -- taken from the pool, nothing created
            IB.Release(-1, 3)
            assert.equals(b, IB.Acquire(-1, 4)) -- the released button is back in the pool
        end)

        it("SampleButton returns a bound button, never an unbound pool button", function()
            local IB = setup(-1)
            IB.Init()
            assert.is_nil(IB.SampleButton())
            local b = IB.Acquire(0, 1)
            assert.equals(b, IB.SampleButton())
            IB.Release(0, 1)
            assert.is_nil(IB.SampleButton())
        end)

        it("grows the pool out of combat when the keyring grows, and not in combat", function()
            local IB = setup(-1)
            IB.Init()
            for slot = 1, 8 do assert.is_not_nil(IB.Acquire(-1, slot)) end
            local before = #frames
            -- the other bags' buttons are still free, so exhaust the pool first
            for bag = 0, 4 do
                for slot = 1, 36 do IB.Acquire(bag, slot) end
            end
            assert.equals(before, #frames)
            keySize = 12
            assert.is_not_nil(IB.Acquire(-1, 9)) -- out of combat: creates a button
            assert.equals(before + 1, #frames)
            combat = true
            assert.is_nil(IB.Acquire(-1, 10)) -- in combat: no button for a new slot
            assert.equals(before + 1, #frames)
        end)

        describe("dimming", function()
            local function buttonFor()
                return button()
            end
            it("dims an empty keyring slot", function()
                local IB = setup(-1)
                local b = buttonFor()
                IB.Update(b, { bag = -1, slot = 1, specialty = true })
                assert.is_true(b.lastOverlay.shown)
            end)
            it("does not dim an occupied keyring slot", function()
                local IB = setup(-1)
                local b = buttonFor()
                IB.Update(b, { bag = -1, slot = 1, specialty = true })
                IB.Update(b, { bag = -1, slot = 1, specialty = true, facts = { texture = "key", count = 1 } })
                assert.is_false(b.lastOverlay.shown)
            end)
        end)
    end)

    describe("category brackets", function()
        -- arms: OVERLAY textures with the bracket thickness and length (other overlays excluded);
        -- the constants are read from the module, and the length must be 3x the thickness.
        local K = load.load("UI/ItemButtons.lua", {}).ItemButtons
        local TH, LEN = K.BRACKET_THICKNESS, K.BRACKET_LENGTH
        local function bracketArms(b)
            local out = {}
            for _, t in ipairs(b.arms) do
                local w, h = t.width, t.height
                if (w == TH and h == LEN) or (w == LEN and h == TH) then out[#out + 1] = t end
            end
            return out
        end
        local function bracketButton()
            local b = button()
            b.arms = {}
            local orig = b.CreateTexture
            function b.CreateTexture(self, ...)
                local t = orig(self, ...)
                self.arms[#self.arms + 1] = t
                return t
            end
            return b
        end
        local function recFor(cat, facts)
            if facts == nil then return { bag = 0, slot = 1, category = cat } end
            return { bag = 0, slot = 1, category = cat, facts = facts }
        end
        local item = { texture = "t", count = 1 }

        local function setup(cats)
            local ns = newNs()
            ns.Categories = cats
            return ns.ItemButtons
        end
        local cats = { byKey = {
            QUEST = { color = { r = 1, g = 0.5, b = 0.25 } },
            MISC = { color = { r = 0, g = 0, b = 1 } },
        } }

        local RED = { 1, 0.5, 0.25, 1 }

        it("falls back to SetTexture(r,g,b,a) without SetColorTexture", function()
            local IB = setup(cats)
            local b = bracketButton()
            local orig = b.CreateTexture
            function b.CreateTexture(self, ...)
                local t = orig(self, ...)
                t.SetColorTexture = nil
                function t.SetTexture(s, ...) s.solid = { ... } end
                return t
            end
            IB.Update(b, recFor("QUEST", item))
            for _, arm in ipairs(bracketArms(b)) do
                assert.same(RED, arm.solid)
            end
        end)

        it("creates four arms at OVERLAY sub-level 5 on the right corners and reuses them", function()
            local IB = setup(cats)
            local b = bracketButton()
            IB.Update(b, recFor("QUEST", item))
            local arms = bracketArms(b)
            assert.equals(TH * 3, LEN)
            assert.equals(4, #arms)
            local corners = {}
            for _, a in ipairs(arms) do
                assert.same({ "OVERLAY", nil, 5 }, { a.layer[1], a.layer[2], a.layer[3] })
                corners[a.points[1]] = (corners[a.points[1]] or 0) + 1
            end
            assert.same({ TOPRIGHT = 2, BOTTOMLEFT = 2 }, corners)
            local n = #b.arms
            IB.Update(b, recFor("MISC", item))
            assert.equals(n, #b.arms)
        end)

        it("colours every arm per category, opaque, and recolours on change", function()
            local IB = setup(cats)
            local b = bracketButton()
            IB.Update(b, recFor("QUEST", item))
            for _, a in ipairs(bracketArms(b)) do
                assert.same(RED, a.color)
                assert.is_true(a.shown)
            end
            IB.Update(b, recFor("MISC", item))
            for _, a in ipairs(bracketArms(b)) do
                assert.same({ 0, 0, 1, 1 }, a.color)
            end
        end)

        it("hides for empty slots, nil or unknown category, and on Clear", function()
            local IB = setup(cats)
            local b = bracketButton()
            local function allHidden()
                for _, a in ipairs(bracketArms(b)) do
                    assert.is_false(a.shown)
                end
            end
            IB.Update(b, recFor("QUEST", item))
            IB.Update(b, recFor("QUEST", nil))
            allHidden()
            IB.Update(b, recFor("QUEST", item))
            IB.Update(b, recFor(nil, item))
            allHidden()
            IB.Update(b, recFor("QUEST", item))
            IB.Update(b, recFor("NOPE", item))
            allHidden()
            IB.Update(b, recFor("QUEST", item))
            IB.Clear(b)
            allHidden()
        end)

        it("does not raise without ns.Categories or with a malformed colour", function()
            local b = bracketButton()
            assert.has_no.errors(function() setup(nil).Update(b, recFor("QUEST", item)) end)
            local bad = { byKey = { QUEST = { color = { r = 1 } } } }
            assert.has_no.errors(function() setup(bad).Update(b, recFor("QUEST", item)) end)
            assert.equals(0, #bracketArms(b))
        end)
    end)
    describe("own slot frame and template art suppression", function()
        local function framed(b)
            local n = 0
            for _, t in ipairs(b.allTex or {}) do
                if t.layerName == "BORDER" then n = n + 1 end
            end
            return n
        end
        local function withTemplateArt(b)
            local nt = texture("nt")
            nt.tex = "Interface\\Buttons\\UI-Quickslot2"
            b.nt = nt
            function b.GetNormalTexture(self) return self.nt end
            function b.SetNormalTexture(self, v)
                self.setNormal = (v == nil) and "nil" or v
                if v == nil then self.nt = nil end
            end
            function nt.SetAlpha(self, a) self.alpha = a end
            return nt
        end

        local function atlases(...)
            local known = {}
            for _, n in ipairs({ ... }) do known[n] = true end
            _G.C_Texture = { GetAtlasInfo = function(n) return known[n] and {} or nil end }
        end
        -- A module whose candidates are the given atlases (the client has all of them).
        local function withLook(background, border)
            local ns = newNs()
            ns.SlotLook.CANDIDATES.background = { background }
            ns.SlotLook.CANDIDATES.border = { border }
            atlases(background and background.name, border and border.name)
            return ns.ItemButtons
        end
        local function borders(b)
            local out = {}
            for _, t in ipairs(b.allTex or {}) do
                if t.layerName == "BORDER" then out[#out + 1] = t end
            end
            return out
        end
        local recs = {
            { bag = 0, slot = 1 },
            rec,
            { bag = 0, slot = 1, specialty = true },
            { bag = -1, slot = 1, specialty = true },
        }

        after_each(function() _G.C_Texture = nil end)

        it("draws plain lines once per button, on empty, filled, specialty and keyring slots", function()
            local b = button()
            for _, r in ipairs(recs) do
                ItemButtons.Update(b, r)
                assert.equals(4, framed(b))
                assert.is_true(b.baggerFrame:IsShown())
                assert.same(ItemButtons.FRAME_COLOR, b.baggerFrame[1].color)
            end
            ItemButtons.Clear(b)
            assert.equals(4, framed(b))
            assert.is_true(b.baggerFrame:IsShown())
        end)

        it("draws the border art as one texture and no lines", function()
            local IB = withLook({ kind = "atlas", name = "bg" },
                { kind = "atlas", name = "edge", outset = 2, y = -1 })
            local b = button()
            for _, r in ipairs(recs) do
                IB.Update(b, r)
                assert.equals(1, framed(b))
            end
            local edge = borders(b)[1]
            assert.equals("edge", edge.atlas)
            assert.is_true(edge.shown)
            assert.same({ { "TOPLEFT", b, "TOPLEFT", -2, 1 }, { "BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -3 } },
                edge.anchors)
            assert.is_nil(b.baggerFrame)
        end)

        it("draws nothing when the border is part of the background art", function()
            local IB = withLook({ kind = "atlas", name = "bg", bordered = true }, { kind = "atlas", name = "edge" })
            local b = button()
            IB.Update(b, rec)
            assert.equals(0, framed(b))
            assert.is_nil(b.baggerFrame)
        end)

        it("drops failing border art alone, also on slots drawn earlier", function()
            local IB = withLook({ kind = "atlas", name = "bg" }, { kind = "atlas", name = "edge" })
            local first = button()
            IB.Update(first, rec)
            local second = button()
            local orig = second.CreateTexture
            function second.CreateTexture(self, _, layerName, ...)
                local t = orig(self, _, layerName, ...)
                if layerName == "BORDER" then
                    function t.SetAtlas() error("no such art") end
                end
                return t
            end
            IB.Update(second, rec)
            assert.equals("plain", IB.Look().border)
            assert.equals("bg", IB.Look().background.name)
            assert.is_true(second.baggerFrame:IsShown())
            IB.Update(first, rec)
            assert.is_false(borders(first)[1].shown)
            assert.is_true(first.baggerFrame:IsShown())
        end)

        it("chooses the border again when a bordered background fails", function()
            local IB = withLook({ kind = "atlas", name = "bg", bordered = true }, { kind = "atlas", name = "edge" })
            local b = button()
            local orig = b.CreateTexture
            function b.CreateTexture(self, _, layerName, ...)
                local t = orig(self, _, layerName, ...)
                if layerName == "BACKGROUND" then
                    function t.SetAtlas() error("no such art") end
                end
                return t
            end
            IB.Update(b, rec)
            assert.equals("plain", IB.Look().background)
            assert.equals("edge", borders(b)[1].atlas)
            assert.is_nil(b.baggerFrame)
        end)

        it("clears the normal texture on create-time suppression and on every Update", function()
            local b = button()
            local nt = withTemplateArt(b)
            ItemButtons.SuppressTemplateArt(b)
            assert.is_nil(nt.tex)
            assert.is_false(nt.shown)
            assert.equals("nil", b.setNormal)
            nt.tex, nt.shown, b.nt, b.setNormal = "x", true, nt, nil
            ItemButtons.Update(b, rec)
            assert.is_nil(nt.tex)
            assert.is_false(nt.shown)
            assert.equals("nil", b.setNormal)
        end)

        it("hides the known decorative textures but leaves Highlight and Cooldown alone", function()
            local b = button()
            for _, k in ipairs({ "NewItemTexture", "flash", "JunkIcon", "Highlight", "Cooldown" }) do
                b[k] = texture(k)
                b[k].SetAlpha = function(self, a) self.alpha = a end
            end
            ItemButtons.Update(b, rec)
            for _, k in ipairs({ "NewItemTexture", "flash", "JunkIcon" }) do
                assert.is_false(b[k].shown)
                assert.equals(0, b[k].alpha)
            end
            assert.is_true(b.Highlight.shown)
            assert.is_true(b.Cooldown.shown)
        end)

        it("hides the template art that gate G2a found on this client", function()
            local b = button()
            local found = { "EmptyBagIcon", "IconQuestTexture", "AugmentBorderAnimTexture" }
            for _, k in ipairs(found) do
                b[k] = texture(k)
                b[k].SetAlpha = function(self, a) self.alpha = a end
            end
            ItemButtons.Update(b, rec)
            for _, k in ipairs(found) do
                assert.is_false(b[k].shown)
                assert.equals(0, b[k].alpha)
            end
        end)

        it("never raises when pieces are missing or throw", function()
            local b = button()
            assert.has_no.errors(function() ItemButtons.Update(b, rec) end)
            b.GetNormalTexture = function() error("boom") end
            b.NewItemTexture = {}
            b.flash = "not a texture"
            assert.has_no.errors(function() ItemButtons.Update(b, rec) end)
            assert.has_no.errors(function() ItemButtons.HookShow(b) end)
        end)

        it("hooks OnShow once when HookScript exists", function()
            local b = button()
            local calls = 0
            function b.HookScript(_, ev, fn)
                calls = calls + 1
                assert.equals("OnShow", ev)
                assert.equals(ItemButtons.SuppressTemplateArt, fn)
            end
            ItemButtons.HookShow(b)
            ItemButtons.HookShow(b)
            assert.equals(1, calls)
        end)

        it("keeps the specialty overlay above the frame and brackets", function()
            local b = button()
            ItemButtons.Update(b, { bag = 0, slot = 1, specialty = true })
            assert.same({ "OVERLAY", nil, 6 }, b.lastOverlay.layer)
            assert.is_true(b.lastOverlay.shown)
            assert.is_true(b.baggerFrame:IsShown())
        end)

        it("reports a diagnostic line", function()
            local b = button()
            ItemButtons.Update(b, rec)
            assert.matches("normal texture none", ItemButtons.DiagnosticLine(b))
            assert.matches("Bagger lines shown true", ItemButtons.DiagnosticLine(b))
            withTemplateArt(b)
            assert.matches("UI%-Quickslot2", ItemButtons.DiagnosticLine(b))
            assert.matches("no bound button", ItemButtons.DiagnosticLine(nil))
        end)

        it("reports no Bagger lines with border art", function()
            local IB = withLook({ kind = "atlas", name = "bg" }, { kind = "atlas", name = "edge" })
            local b = button()
            IB.Update(b, rec)
            assert.matches("Bagger lines shown false", IB.DiagnosticLine(b))
        end)
    end)
end)
