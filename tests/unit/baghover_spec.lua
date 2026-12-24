-- Spec for Logic/BagHover.lua (007 T002).
-- Source of truth: specs/007-bag-hover-highlight/contracts/bag-hover.md § ns.BagHover,
-- data-model.md § HoverSource, HoverTracker, GlowStyle and research R1, R3, R5.
local load = require("tests.helpers.load").load

describe("ns.BagHover", function()
    local ns, H

    before_each(function()
        ns = load("Logic/BagHover.lua", {})
        H = ns.BagHover
    end)

    -- Research R1, confirmed by gates G1/G1b: bar order.
    local function carried()
        return {
            { name = "MainMenuBarBackpackButton", bag = 0 },
            { name = "CharacterBag0Slot", bag = 1 },
            { name = "CharacterBag1Slot", bag = 2 },
            { name = "CharacterBag2Slot", bag = 3 },
            { name = "CharacterBag3Slot", bag = 4 },
        }
    end

    local function withKeyring(list)
        list[#list + 1] = { name = "KeyRingButton", bag = H.KEYRING }
        return list
    end

    describe("KEYRING", function()
        it("is a marker no bag ID or name can equal", function()
            assert.is_not_nil(H.KEYRING)
            assert.are_not.equal("number", type(H.KEYRING))
            assert.are_not.equal("string", type(H.KEYRING))
        end)
    end)

    describe("Sources", function()
        it("lists backpack, bag slots, reagent bag slot and keyring in bar order", function()
            local expected = carried()
            expected[#expected + 1] = { name = "CharacterReagentBag0Slot", bag = 5 }
            assert.are.same(withKeyring(expected), H.Sources(4, 1))
        end)

        it("gives the keyring source the KEYRING marker itself", function()
            local sources = H.Sources(4, 1)
            assert.are.equal(H.KEYRING, sources[#sources].bag)
        end)

        it("has no reagent source for nil, 0 or a non-number reagent slot count", function()
            assert.are.same(withKeyring(carried()), H.Sources(4, nil))
            assert.are.same(withKeyring(carried()), H.Sources(4, 0))
            assert.are.same(withKeyring(carried()), H.Sources(4, "1"))
        end)

        it("treats a non-number numBagSlots as 4", function()
            assert.are.same(H.Sources(4, 1), H.Sources(nil, 1))
            assert.are.same(H.Sources(4, 1), H.Sources("2", 1))
            assert.are.same(H.Sources(4, nil), H.Sources({}, nil))
        end)

        it("numbers the reagent slots after the bag slots", function()
            assert.are.same(withKeyring({
                { name = "MainMenuBarBackpackButton", bag = 0 },
                { name = "CharacterBag0Slot", bag = 1 },
                { name = "CharacterBag1Slot", bag = 2 },
                { name = "CharacterReagentBag0Slot", bag = 3 },
                { name = "CharacterReagentBag1Slot", bag = 4 },
            }), H.Sources(2, 2))
        end)
    end)

    describe("BagOf", function()
        local sources

        before_each(function()
            sources = H.Sources(4, 1)
        end)

        it("gives the number of a carried-bag source, whatever the keyring bag", function()
            for i = 1, 6 do
                assert.are.equal(i - 1, H.BagOf(sources[i], -1))
                assert.are.equal(i - 1, H.BagOf(sources[i], nil))
            end
        end)

        it("gives keyringBag for the keyring source, nil without one", function()
            local keyring = sources[#sources]
            assert.are.equal(-1, H.BagOf(keyring, -1))
            assert.is_nil(H.BagOf(keyring, nil))
            assert.is_nil(H.BagOf(keyring, "-1"))
        end)

        it("gives nil for nil and malformed sources", function()
            assert.is_nil(H.BagOf(nil, -1))
            assert.is_nil(H.BagOf("MainMenuBarBackpackButton", -1))
            assert.is_nil(H.BagOf(0, -1))
            assert.is_nil(H.BagOf({}, -1))
            assert.is_nil(H.BagOf({ name = "CharacterBag0Slot" }, -1))
            assert.is_nil(H.BagOf({ name = "CharacterBag0Slot", bag = "1" }, -1))
            assert.is_nil(H.BagOf({ name = "CharacterBag0Slot", bag = {} }, -1))
        end)
    end)

    describe("CanEmpty", function()
        it("is true for the bag slots and the reagent bag slot (bags 1 to 5) only", function()
            for _, source in ipairs(H.Sources(4, 1)) do
                local carriedBag = type(source.bag) == "number" and source.bag >= 1 and source.bag <= 5
                assert.are.equal(carriedBag, H.CanEmpty(source), source.name)
            end
            for bag = 1, 5 do
                assert.are.equal(true, H.CanEmpty({ name = "x", bag = bag }))
            end
        end)

        it("is false for the backpack and the keyring", function()
            local sources = H.Sources(4, 1)
            assert.are.equal(false, H.CanEmpty(sources[1]))
            assert.are.equal(false, H.CanEmpty(sources[#sources]))
        end)

        it("is false for nil and malformed sources, without error", function()
            assert.are.equal(false, H.CanEmpty(nil))
            assert.are.equal(false, H.CanEmpty("CharacterBag0Slot"))
            assert.are.equal(false, H.CanEmpty(1))
            assert.are.equal(false, H.CanEmpty(true))
            assert.are.equal(false, H.CanEmpty({}))
            assert.are.equal(false, H.CanEmpty({ name = "CharacterBag0Slot" }))
            assert.are.equal(false, H.CanEmpty({ bag = "1" }))
            assert.are.equal(false, H.CanEmpty({ bag = {} }))
            assert.are.equal(false, H.CanEmpty({ bag = -1 }))
        end)
    end)

    describe("NewTracker", function()
        local tracker, a, b, keyring

        before_each(function()
            local sources = H.Sources(4, 1)
            a, b, keyring = sources[1], sources[3], sources[#sources]
            tracker = H.NewTracker()
        end)

        local function assertNothing()
            assert.is_nil(tracker.source)
            assert.is_nil(tracker:GlowBag(-1))
        end

        it("starts closed with nothing to glow", function()
            assert.is_false(tracker.shown)
            assertNothing()
        end)

        it("ignores Enter while closed", function()
            tracker:Enter(a)
            assert.is_false(tracker.shown)
            assertNothing()
        end)

        it("glows the entered bag once open", function()
            tracker:Open(nil)
            assert.is_true(tracker.shown)
            assertNothing()
            tracker:Enter(a)
            assert.are.equal(a, tracker.source)
            assert.are.equal(0, tracker:GlowBag(-1))
        end)

        it("replaces the hovered source, ignores a late leave and clears on its own", function()
            tracker:Open(nil)
            tracker:Enter(a)
            tracker:Enter(b)
            assert.are.equal(2, tracker:GlowBag(-1))
            tracker:Leave(a)
            assert.are.equal(2, tracker:GlowBag(-1))
            tracker:Leave(b)
            assertNothing()
        end)

        it("glows the source under the mouse at once on Open", function()
            tracker:Open(a)
            assert.are.equal(0, tracker:GlowBag(-1))
        end)

        it("clears on Close and ignores a following Enter", function()
            tracker:Open(a)
            tracker:Close()
            assert.is_false(tracker.shown)
            assertNothing()
            tracker:Enter(b)
            assertNothing()
        end)

        it("does not keep the old source over a reopen", function()
            tracker:Open(a)
            tracker:Close()
            tracker:Open(nil)
            assertNothing()
        end)

        it("leaves nothing hovered after a Leave while closed", function()
            tracker:Leave(a)
            tracker:Leave(nil)
            assert.is_false(tracker.shown)
            assertNothing()
        end)

        it("resolves the keyring source at query time", function()
            tracker:Open(nil)
            tracker:Enter(keyring)
            assert.is_nil(tracker:GlowBag(nil))
            assert.are.equal(-1, tracker:GlowBag(-1))
        end)

        it("ignores malformed sources without error", function()
            tracker:Open("CharacterBag0Slot")
            assertNothing()
            tracker:Enter(a)
            tracker:Enter(nil)
            tracker:Enter(3)
            tracker:Leave(nil)
            tracker:Leave("x")
            assert.are.equal(a, tracker.source)
        end)

        it("keeps trackers independent", function()
            local other = H.NewTracker()
            tracker:Open(a)
            assert.is_false(other.shown)
            assert.is_nil(other:GlowBag(-1))
        end)
    end)

    describe("GLOW", function()
        it("is the GlowStyle of the data model", function()
            assert.are.same({ r = 0.45, g = 0.45, b = 1.0, a = 0.5, blend = "ADD", inset = 2, sublevel = 7 }, H.GLOW)
        end)

        it("differs in colour from every category", function()
            load("Logic/Categories.lua", ns)
            assert.is_true(#ns.Categories.list > 0)
            for _, def in ipairs(ns.Categories.list) do
                local c = def.color
                assert.is_false(c.r == H.GLOW.r and c.g == H.GLOW.g and c.b == H.GLOW.b, def.key)
            end
        end)
    end)
end)
