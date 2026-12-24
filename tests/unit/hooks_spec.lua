-- Spec for Logic/Hooks.lua (T023): action mapping, tick coalescing, openedByGame.
local load = require("tests.helpers.load").load

describe("ns.Hooks.ActionFor", function()
    local H
    before_each(function()
        H = load("Logic/Hooks.lua", {}).Hooks
    end)

    it("maps each function to one action", function()
        for _, n in ipairs({ "ToggleBackpack", "ToggleAllBags" }) do
            assert.equal("toggle", H.ActionFor(n, nil, true, 4))
        end
        assert.equal("toggle", H.ActionFor("ToggleBag", 2, true, 4))
        assert.equal("show", H.ActionFor("OpenBackpack", nil, true, 4))
        assert.equal("show", H.ActionFor("OpenBag", 4, true, 4))
        assert.equal("show", H.ActionFor("OpenAllBags", nil, true, 4))
        assert.equal("hide", H.ActionFor("CloseBackpack", nil, true, 4))
        assert.equal("hide", H.ActionFor("CloseBag", 0, true, 4))
        assert.equal("hide", H.ActionFor("CloseAllBags", nil, true, 4))
    end)

    it("accepts the keyring bag as a bag ID trigger, only when it exists", function()
        assert.equal("toggle", H.ActionFor("ToggleBag", -1, true, 4, -1))
        assert.equal("show", H.ActionFor("OpenBag", -1, true, 4, -1))
        assert.equal("hide", H.ActionFor("CloseBag", -1, true, 4, -1))
        assert.is_nil(H.ActionFor("ToggleBag", -1, true, 4, nil))
        assert.is_nil(H.ActionFor("OpenBag", -2, true, 4, -1))
        assert.is_nil(H.ActionFor("OpenBag", 5, true, 4, -1))
    end)

    it("treats ToggleKeyRing as a toggle only when the keyring exists", function()
        assert.equal("toggle", H.ActionFor("ToggleKeyRing", nil, true, 4, -1))
        assert.is_nil(H.ActionFor("ToggleKeyRing", nil, true, 4, nil))
    end)

    it("lists ToggleKeyRing among the hook targets", function()
        local found = false
        for _, n in ipairs(H.HOOK_NAMES) do
            found = found or n == "ToggleKeyRing"
        end
        assert.is_true(found)
    end)

    it("ignores bank bag IDs and bad IDs", function()
        assert.is_nil(H.ActionFor("ToggleBag", 5, true, 4))
        assert.is_nil(H.ActionFor("OpenBag", 11, true, 4))
        assert.is_nil(H.ActionFor("CloseBag", -1, true, 4))
        assert.is_nil(H.ActionFor("CloseBag", nil, true, 4))
        assert.is_nil(H.ActionFor("Nope", 0, true, 4))
    end)

    it("toggles on OpenAllBags() without ToggleAllBags unless forceOpen", function()
        assert.equal("toggle", H.ActionFor("OpenAllBags", nil, false, 4))
        assert.equal("show", H.ActionFor("OpenAllBags", true, false, 4))
        assert.equal("show", H.ActionFor("OpenAllBags", nil, true, 4))
    end)
end)

describe("ns.Hooks decider", function()
    local D
    before_each(function()
        D = load("Logic/Hooks.lua", {}).Hooks.NewDecider()
    end)

    it("toggle from hidden shows and is not game-opened", function()
        assert.is_true(D:Apply("toggle", 1, false))
        assert.is_false(D.openedByGame)
    end)

    it("show from hidden shows and is game-opened", function()
        assert.is_true(D:Apply("show", 1, false))
        assert.is_true(D.openedByGame)
    end)

    it("Close hides only a game-opened window", function()
        D:Apply("show", 1, false)
        assert.is_false(D:Apply("hide", 2, true))
        assert.is_false(D.openedByGame)

        D:Apply("toggle", 3, false)
        assert.is_true(D:Apply("hide", 4, true))
    end)

    it("a player-opened window survives a vendor visit", function()
        D:Manual(true, false)
        assert.is_true(D:Apply("show", 1, true)) -- vendor opens bags
        assert.is_false(D.openedByGame)
        assert.is_true(D:Apply("hide", 2, true)) -- vendor closes: stays
    end)

    it("coalesces nested hooks in one tick: outermost toggle decides", function()
        -- ToggleAllBags -> OpenAllBags -> OpenBackpack: innermost first, shown flips in between
        assert.is_true(D:Apply("show", 5, false))
        assert.is_true(D:Apply("show", 5, true))
        assert.is_true(D:Apply("toggle", 5, true))
        assert.is_false(D.openedByGame)
    end)

    it("one key press never toggles twice", function()
        D:Manual(true, false)
        -- shown at tick start; inner hide-ish hooks cannot flip it back
        local t = D:Apply("toggle", 9, true)
        local t2 = D:Apply("toggle", 9, not t)
        assert.is_false(t)
        assert.is_false(t2)
    end)

    it("hide clears the flag; Manual hide too", function()
        D:Apply("show", 1, false)
        D:Manual(false, true)
        assert.is_false(D.openedByGame)
        assert.is_false(D:Apply("hide", 2, false))
    end)
end)

describe("ns.Hooks default container frames", function()
    local H
    before_each(function()
        H = load("Logic/Hooks.lua", {}).Hooks
    end)

    local function frame(opts)
        local f = { shown = opts.shown ~= false, prot = opts.protected }
        function f.IsShown() return f.shown end
        function f.IsProtected() return f.prot end
        if opts.getBagID then function f.GetBagID() return opts.getBagID end end
        if opts.getID then function f.GetID() return opts.getID end end
        f.bagID = opts.bagID
        return f
    end

    it("resolves the bag ID in order GetBagID, bagID, GetID", function()
        assert.equal(2, H.BagIdOf(frame({ getBagID = 2, bagID = 3, getID = 4 })))
        assert.equal(3, H.BagIdOf(frame({ bagID = 3, getID = 4 })))
        assert.equal(4, H.BagIdOf(frame({ getID = 4 })))
        assert.equal(4, H.BagIdOf(frame({ getBagID = nil, getID = 4 })))
        assert.is_nil(H.BagIdOf(frame({})))
        assert.is_nil(H.BagIdOf(nil))
    end)

    it("hides shown frames of bags 0..numBagSlots with any accessor", function()
        assert.is_true(H.ShouldHideDefault(frame({ getBagID = 1 }), 4, false))
        assert.is_true(H.ShouldHideDefault(frame({ bagID = 0 }), 4, false))
        assert.is_true(H.ShouldHideDefault(frame({ getID = 4 }), 4, false))
    end)

    it("leaves keyring, bank bags, hidden and unknown frames alone", function()
        assert.is_false(H.ShouldHideDefault(frame({ getBagID = -2 }), 4, false))
        assert.is_false(H.ShouldHideDefault(frame({ getBagID = 5 }), 4, false))
        assert.is_false(H.ShouldHideDefault(frame({ getBagID = 1, shown = false }), 4, false))
        assert.is_false(H.ShouldHideDefault(frame({}), 4, false))
    end)

    it("hides the shown default keyring frame, when a keyring bag exists", function()
        assert.is_true(H.ShouldHideDefault(frame({ getBagID = -1 }), 4, false, -1))
        assert.is_true(H.ShouldHideDefault(frame({ getID = -1 }), 4, false, -1))
        assert.is_true(H.ShouldHideDefault(frame({ bagID = -1 }), 4, false, -1))
        assert.is_false(H.ShouldHideDefault(frame({ getBagID = -1, shown = false }), 4, false, -1))
        assert.is_false(H.ShouldHideDefault(frame({ getBagID = -1 }), 4, false, nil))
        assert.is_false(H.ShouldHideDefault(frame({ getBagID = -1, protected = true }), 4, true, -1))
        assert.is_false(H.ShouldHideDefault(frame({ getBagID = 5 }), 4, false, -1))
    end)

    it("skips protected frames in combat only", function()
        local f = frame({ getBagID = 1, protected = true })
        assert.is_false(H.ShouldHideDefault(f, 4, true))
        assert.is_true(H.ShouldHideDefault(f, 4, false))
        assert.is_true(H.ShouldHideDefault(frame({ getBagID = 1 }), 4, true))
    end)
end)

describe("ns.Hooks decider window hold (008)", function()
    local H, D
    before_each(function()
        H = load("Logic/Hooks.lua", {}).Hooks
        D = H.NewDecider()
    end)

    -- The game's calls after PreClick on a Shift+right-click on a bag button, all in one tick,
    -- as measured in gate G1 (008 research § Gate results).
    local CLICK = {
        { "ToggleBag", 0 }, { "ToggleBackpack" }, { "OpenBackpack" },
        { "OpenBag", 1 }, { "OpenBag", 2 }, { "OpenBag", 3 }, { "OpenBag", 4 }, { "OpenBag", 5 },
        { "ToggleAllBags" },
    }

    -- Plays the calls as onHook does; returns the window's visibility after each of them.
    local function replay(now, shown)
        local seen = {}
        for i, call in ipairs(CLICK) do
            shown = D:Apply(H.ActionFor(call[1], call[2], true, 5), now, shown)
            seen[i] = shown
        end
        return seen
    end

    local ALL_SHOWN = { true, true, true, true, true, true, true, true, true }

    it("without a hold the click's calls close, open and close the window", function()
        D:Manual(true, false)
        assert.same({ false, false, true, true, true, true, true, true, false }, replay(10, true))
    end)

    it("keeps a shown window shown through all of the click's calls", function()
        D:Manual(true, false)
        D:Hold(10)
        assert.same(ALL_SHOWN, replay(10, true))
        assert.is_false(D.openedByGame)
    end)

    it("behaves as usual again on the next tick", function()
        D:Hold(10)
        replay(10, true)
        assert.is_false(D:Apply("toggle", 11, true))
        assert.is_true(D:Apply("show", 12, false))
        assert.is_true(D.openedByGame)
    end)

    it("keeps a hidden window hidden for its tick only", function()
        D:Hold(10)
        assert.is_false(D:Apply("show", 10, false))
        assert.is_false(D:Apply("toggle", 10, false))
        assert.is_false(D.openedByGame)
        assert.is_true(D:Apply("toggle", 11, false))
    end)

    it("leaves openedByGame as it was, so a vendor's close still hides the window", function()
        assert.is_true(D:Apply("show", 1, false))
        D:Hold(2)
        assert.same(ALL_SHOWN, replay(2, true))
        assert.is_true(D.openedByGame)
        assert.is_false(D:Apply("hide", 3, true))
    end)

    it("does not group a held call with the calls after the hold", function()
        D:Apply("show", 1, false)
        D:Hold(2)
        D:Apply("toggle", 2, true)
        assert.is_false(D:Apply("toggle", 3, true))
        assert.is_false(D.openedByGame)
    end)
end)
