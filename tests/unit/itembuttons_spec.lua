local load = require("tests.helpers.load")

-- Minimal widget stubs (the game is not available here).
local function texture(name)
    local t = { name = name, shown = true }
    function t.GetObjectType() return "Texture" end
    function t.GetName() return name end
    function t.SetTexture(self, v) self.tex = v end
    function t.SetDesaturated(self, v) self.desat = v end
    function t.SetVertexColor() end
    function t.SetAllPoints() end
    function t.SetPoint(self, ...) self.points = { ... } end
    function t.SetTexCoord(self, ...) self.coords = { ... } end
    function t.SetColorTexture() end
    function t.Show(self) self.shown = true end
    function t.Hide(self) self.shown = false end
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
    function b.CreateTexture(self, _, layer)
        local t = texture(nil)
        if layer == "ARTWORK" then
            self.createdTex = t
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

describe("ItemButtons", function()
    local ItemButtons
    before_each(function()
        local ns = load.load("UI/ItemButtons.lua", {})
        ns.Compat = { MaxBag = function() return 4 end, GetCooldown = function() return 0, 0, 0 end }
        ItemButtons = ns.ItemButtons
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
end)
