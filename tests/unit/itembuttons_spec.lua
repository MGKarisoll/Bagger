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
    function t.SetPoint(self, ...) self.points = { ... } end
    function t.SetTexCoord(self, ...) self.coords = { ... } end
    function t.SetColorTexture(self, r, g, b, a) self.color = { r, g, b, a } end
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

    describe("own slot background", function()
        local function layerCount(b, name)
            local n = 0
            for _, t in ipairs(b.allTex or {}) do
                if t.layerName == name then n = n + 1 end
            end
            return n
        end
        local function find(b, name)
            for _, t in ipairs(b.allTex) do
                if t.layerName == name then return t end
            end
        end

        after_each(function() _G.C_Texture = nil end)

        it("is created once per button on BACKGROUND and stays shown for empty and occupied slots", function()
            local b = button()
            ItemButtons.Update(b, { bag = 0, slot = 1 })
            assert.equals(1, layerCount(b, "BACKGROUND"))
            local bg = find(b, "BACKGROUND")
            assert.equals("Interface\\Buttons\\UI-EmptySlot-Disabled", bg.tex)
            ItemButtons.Update(b, rec)
            ItemButtons.Update(b, { bag = 0, slot = 1, specialty = true })
            ItemButtons.Clear(b)
            assert.equals(1, layerCount(b, "BACKGROUND"))
            assert.is_true(bg.shown)
        end)

        it("prefers the atlas when it exists and records the choice", function()
            _G.C_Texture = { GetAtlasInfo = function(n) return n == "bags-item-slot64" and {} or nil end }
            local b = button()
            ItemButtons.Update(b, { bag = 0, slot = 1 })
            assert.equals("bags-item-slot64", find(b, "BACKGROUND").atlas)
            assert.equals("bags-item-slot64", ItemButtons.emptySlotArt)
            local b2 = button()
            ItemButtons.Update(b2, { bag = 0, slot = 2 })
            assert.equals("bags-item-slot64", find(b2, "BACKGROUND").atlas)
        end)

        it("skips candidates whose texture does not resolve", function()
            local b = button()
            local orig = b.CreateTexture
            function b.CreateTexture(self, ...)
                local t = orig(self, ...)
                function t.SetTexture(s, v)
                    if v and v:find("UI%-Slot%-Background") then s.tex = v end
                end
                return t
            end
            ItemButtons.Update(b, { bag = 0, slot = 1 })
            assert.equals("Interface\\Buttons\\UI-Slot-Background", ItemButtons.emptySlotArt)
        end)

        it("falls back to a plain dark square when no candidate works", function()
            local b = button()
            local orig = b.CreateTexture
            function b.CreateTexture(self, ...)
                local t = orig(self, ...)
                function t.SetTexture() end
                function t.GetTexture() return nil end
                return t
            end
            ItemButtons.Update(b, { bag = 0, slot = 1 })
            assert.equals("solid", ItemButtons.emptySlotArt)
            assert.same({ 0.05, 0.05, 0.07, 0.9 }, find(b, "BACKGROUND").color)
        end)

        it("keeps the specialty dimming overlay on top for empty slots", function()
            local b = button()
            ItemButtons.Update(b, { bag = 0, slot = 1, specialty = true })
            assert.is_true(b.lastOverlay.shown)
            assert.equals("OVERLAY", b.lastOverlay.layerName)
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
            local ns = load.load("UI/ItemButtons.lua", {})
            ns.Compat = {
                MaxBag = function() return 4 end,
                KeyringBag = function() return keyBag end,
                GetNumSlots = function(bag) return bag == keyBag and keySize or 0 end,
                GetCooldown = function() return 0, 0, 0 end,
            }
            return ns.ItemButtons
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
            local ns = load.load("UI/ItemButtons.lua", {})
            ns.Compat = { MaxBag = function() return 4 end, GetCooldown = function() return 0, 0, 0 end }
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

        it("creates the frame once per button and keeps it shown for empty and occupied slots", function()
            local b = button()
            ItemButtons.Update(b, { bag = 0, slot = 1 })
            assert.equals(4, framed(b))
            ItemButtons.Update(b, rec)
            ItemButtons.Update(b, { bag = 0, slot = 1, specialty = true })
            ItemButtons.Clear(b)
            assert.equals(4, framed(b))
            assert.is_true(b.baggerFrame:IsShown())
            assert.same(ItemButtons.FRAME_COLOR, b.baggerFrame[1].color)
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
            assert.matches("frame shown true", ItemButtons.DiagnosticLine(b))
            withTemplateArt(b)
            assert.matches("UI%-Quickslot2", ItemButtons.DiagnosticLine(b))
            assert.matches("no bound button", ItemButtons.DiagnosticLine(nil))
        end)
    end)
end)
