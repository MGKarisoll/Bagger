-- Spec for the steady window (008, contracts/empty-bag.md § ns.Hooks decider and ns.UI, research
-- R11 to R13): the real Inventory.lua, Sorter.lua and UI/Frame.lua on a stub client. Item buttons
-- are a stub that keeps one button per bag and slot; the last block uses the real
-- UI/ItemButtons.lua.
local load = require("tests.helpers.load").load

local GLOBALS = {
    "InCombatLockdown", "C_Timer", "CreateFrame", "UIParent", "UISpecialFrames", "tinsert",
    "NUM_CONTAINER_FRAMES", "GameTooltip", "hooksecurefunc", "GetTime", "GetRealmName", "UnitName",
    "debugprofilestop", "CooldownFrame_Set", "BaggerFrame", "BaggerDB",
}

describe("steady window", function()
    local saved = {}
    local ns, UI, Sorter
    local bags, keyring, cooldowns, combat, cursorBusy, held, pending
    local eventFrames, said, layouts, moved, violations, created

    local function nothing() end

    -- BaggerFrame, as the stub's CreateFrame set it.
    local function window()
        return _G.BaggerFrame
    end

    -- A widget that remembers what the cases read; every other method does nothing.
    local function widget(name)
        local w = { name = name, shown = true, scale = 1, hooks = {}, scripts = {}, events = {} }
        for _, method in ipairs({ "SetSize", "SetWidth", "SetHeight", "SetFrameStrata", "SetToplevel",
            "SetClampedToScreen", "SetMovable", "EnableMouse", "RegisterForDrag", "SetClampRectInsets",
            "SetJustifyH", "SetWordWrap", "SetDrawLayer", "SetAllPoints", "SetTexCoord", "SetBlendMode",
            "SetVertexColor", "SetColorTexture", "SetAtlas", "StartMoving", "StopMovingOrSizing" }) do
            w[method] = nothing
        end
        function w.GetName() return name end
        function w.SetID(self, id) self.id = id end
        function w.GetID(self) return self.id end
        function w.SetParent(self, parent) self.parent = parent end
        function w.GetParent(self) return self.parent end
        function w.SetScale(self, v) self.scale = v end
        function w.GetScale(self) return self.scale end
        function w.GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
        function w.IsProtected() return false end
        function w.IsShown(self) return self.shown end
        function w.ClearAllPoints(self) self.x, self.y = nil, nil end
        function w.SetPoint(self, _, _, _, x, y) self.x, self.y = x, y end
        function w.SetScript(self, script, fn) self.scripts[script] = fn end
        function w.HookScript(self, script, fn)
            self.hooks[script] = self.hooks[script] or {}
            table.insert(self.hooks[script], fn)
        end
        local function run(self, script)
            for _, fn in ipairs(self.hooks[script] or {}) do fn(self) end
        end
        function w.Show(self)
            if not self.shown then
                self.shown = true
                run(self, "OnShow")
            end
        end
        function w.Hide(self)
            if self.shown then
                self.shown = false
                run(self, "OnHide")
            end
        end
        function w.RegisterEvent(self, event)
            if not next(self.events) then
                eventFrames[#eventFrames + 1] = self
            end
            self.events[event] = true
        end
        function w.SetText(self, text) self.text = text end
        function w.SetTexture(self, v) self.tex = v end
        function w.SetDesaturated(self, v) self.desat = v end
        function w.CreateTexture() return widget() end
        function w.CreateFontString() return widget() end
        return w
    end

    -- An item button: counts every change of place or visibility, and any made in combat.
    local function buttonWidget(name)
        local b = widget(name)
        for _, method in ipairs({ "ClearAllPoints", "SetPoint", "Show", "Hide" }) do
            local real = b[method]
            b[method] = function(...)
                moved = moved + 1
                if combat then violations = violations + 1 end
                return real(...)
            end
        end
        return b
    end

    local function stubItemButtons()
        local bound = {}
        return {
            SetHolderParent = function() return true end,
            Acquire = function(bag, slot)
                local key = bag .. ":" .. slot
                if not bound[key] and not combat then
                    created = created + 1
                    bound[key] = buttonWidget(key)
                    bound[key].shown = false
                end
                return bound[key]
            end,
            Release = function(bag, slot)
                local key = bag .. ":" .. slot
                if bound[key] then
                    bound[key]:Hide()
                    bound[key] = nil
                end
            end,
            Update = function(button, rec)
                assert(button.name == rec.bag .. ":" .. rec.slot, "a button was given another slot")
                local f = rec.facts
                button.content = f and (f.itemID .. "x" .. f.count) or "-"
                button.locked = f ~= nil and f.locked == true
            end,
            all = bound,
        }
    end

    local function item(itemID, count, maxStack, o)
        local facts = { itemID = itemID, count = count or 1, maxStack = maxStack or 1, quality = 1,
            classID = 15, subclassID = 0, texture = "tex" .. itemID, locked = false }
        for k, v in pairs(o or {}) do facts[k] = v end
        return facts
    end

    -- The game's side --------------------------------------------------------------------------

    local function fire(event, ...)
        for _, f in ipairs(eventFrames) do
            if f.events[event] then
                f.scripts.OnEvent(f, event, ...)
            end
        end
    end

    local function factsAt(bag, slot)
        local b = bag == keyring.id and keyring or bags[bag]
        return b and b[slot]
    end

    local function flush(...)
        for _, bag in ipairs({ ... }) do
            fire("BAG_UPDATE", bag)
        end
        fire("BAG_UPDATE_DELAYED")
    end

    local function pickup(bag, slot)
        local facts = factsAt(bag, slot)
        if facts then facts.locked = true end
        if held then
            pending = { held[1], held[2], bag, slot }
            held = nil
        else
            held = { bag, slot }
        end
        fire("ITEM_LOCK_CHANGED", bag, slot)
    end

    -- The server has moved the items of the pair in flight; they stay locked.
    local function arrive()
        local fromBag, fromSlot, toBag, toSlot = unpack(pending)
        pending = nil
        local from, to = bags[fromBag][fromSlot], bags[toBag][toSlot]
        if to and to.itemID == from.itemID and to.count < to.maxStack then
            local n = math.min(from.count, to.maxStack - to.count)
            to.count, from.count = to.count + n, from.count - n
            if from.count == 0 then bags[fromBag][fromSlot] = nil end
        else
            bags[fromBag][fromSlot], bags[toBag][toSlot] = to, from
        end
        flush(fromBag, toBag)
        return { { fromBag, fromSlot }, { toBag, toSlot } }
    end

    local function unlock(pair)
        for _, p in ipairs(pair) do
            local facts = factsAt(p[1], p[2])
            if facts then facts.locked = false end
        end
        flush(pair[1][1], pair[2][1])
        for _, p in ipairs(pair) do
            fire("ITEM_LOCK_CHANGED", p[1], p[2])
        end
    end

    local function settle()
        unlock(arrive())
    end

    local function finishRun()
        for _ = 1, 20 do
            if not pending then break end
            settle()
        end
        assert.is_false(Sorter.IsActive())
    end

    -- What the window shows ----------------------------------------------------------------------

    -- The shown buttons as "bag:slot" in reading order.
    local function order()
        local list = {}
        for key, b in pairs(ns.ItemButtons.all) do
            if b.shown then list[#list + 1] = { key = key, x = b.x, y = -b.y } end
        end
        table.sort(list, function(a, b)
            if a.y ~= b.y then return a.y < b.y end
            return a.x < b.x
        end)
        local out = {}
        for i, e in ipairs(list) do out[i] = e.key end
        return table.concat(out, " ")
    end

    local function places()
        local out = {}
        for key, b in pairs(ns.ItemButtons.all) do
            out[key] = { button = b, x = b.x, y = b.y, shown = b.shown }
        end
        return out
    end

    local function contents()
        local out = {}
        for key, b in pairs(ns.ItemButtons.all) do out[key] = b.content end
        return out
    end

    -- What the buttons must show for the client's bags, for the given placed slots.
    local function actual(keys)
        local out = {}
        for key in pairs(keys) do
            local bag, slot = key:match("^(-?%d+):(%d+)$")
            local f = factsAt(tonumber(bag), tonumber(slot))
            out[key] = f and (f.itemID .. "x" .. f.count) or "-"
        end
        return out
    end

    local function assertFooter(free, total)
        assert.equal(ns.L.FREE_SLOTS:format(free, total), window().footer.text)
    end

    -- Set up ---------------------------------------------------------------------------------------

    local function setup(options)
        options = options or {}
        ns = {}
        for _, file in ipairs({ "Locale/enUS.lua", "Logic/Categories.lua", "Logic/Classifier.lua",
            "Logic/BagKinds.lua", "Logic/Layout.lua", "Logic/Theme.lua", "Logic/SlotLook.lua",
            "Logic/Sort.lua", "Logic/Empty.lua", "Logic/DB.lua", "Logic/Hooks.lua" }) do
            load(file, ns)
        end
        ns.Core = { Say = function(msg) said[#said + 1] = msg end }
        ns.Compat = {
            MaxBag = function() return 4 end,
            KeyringBag = function() return keyring.id end,
            GetNumSlots = function(bag)
                if bag == keyring.id then return keyring.size end
                return bags[bag] and bags[bag].size or 0
            end,
            GetSlotFacts = function(bag, slot)
                local f = factsAt(bag, slot)
                if not f then return nil end
                local copy = {}
                for k, v in pairs(f) do copy[k] = v end
                return copy
            end,
            GetBagFamily = function() return 0 end,
            CursorBusy = function() return cursorBusy end,
            ClearCursor = nothing,
            PickupItem = pickup,
            SpellWaiting = function() return false end,
            GetCooldown = function(bag, slot)
                local d = factsAt(bag, slot) and cooldowns[bag .. ":" .. slot] or 0
                return d, d, d > 0 and 1 or 0
            end,
            HasArt = function() return false end,
            HasAtlas = function() return false end,
            QualityColorSources = function() return {} end,
        }
        ns.Skin = {
            Tier = function() return "plain" end,
            Font = function() return "Font" end,
            SetFace = nothing,
            SetOn = function(button, on) button.on = on and true or false end,
            MakeButton = function()
                local b = widget()
                local icon = widget()
                b.GetNormalTexture = function() return icon end
                return b
            end,
            ApplyWindow = function() return { tier = "plain", titleBar = widget() } end,
        }
        load("Inventory.lua", ns)
        Sorter = load("Sorter.lua", ns).Sorter
        if options.realButtons then
            load("UI/ItemButtons.lua", ns)
        else
            ns.ItemButtons = stubItemButtons()
        end
        UI = load("UI/Frame.lua", ns).UI
        local compute = ns.Layout.Compute
        ns.Layout.Compute = function(...)
            layouts = layouts + 1
            if combat then violations = violations + 1 end
            return compute(...)
        end
    end

    -- Login, in Core's order; `inventoryFirst` swaps the two PLAYER_REGEN_ENABLED handlers.
    local function login(inventoryFirst)
        if inventoryFirst then ns.Inventory.RegisterEvents() end
        if ns.ItemButtons.Init then ns.ItemButtons.Init() end
        UI.BuildFrame()
        ns.Inventory.ScanAll()
        UI:Refresh()
        UI.InstallHooks()
        ns.Inventory.RegisterEvents()
        Sorter.RegisterEvents()
        UI:Show()
        layouts, moved, created = 0, 0, 0
    end

    local function startCombat()
        fire("PLAYER_REGEN_DISABLED") -- the lockdown is not on yet at this event
        combat = true
    end

    local function endCombat()
        combat = false
        fire("PLAYER_REGEN_ENABLED")
    end

    before_each(function()
        for _, g in ipairs(GLOBALS) do
            saved[g] = _G[g]
            _G[g] = nil
        end
        combat, cursorBusy, held, pending = false, false, nil, nil
        eventFrames, said, layouts, moved, violations, created = {}, {}, 0, 0, 0, 0
        cooldowns, keyring = {}, { size = 0 }
        -- 11 slots, 7 free. Emptying bag 1: a top-up onto 2:1, then 1:2 into 2:2.
        bags = {
            [0] = { size = 4, item(10) },
            [1] = { size = 3, item(20, 2, 5), item(30) },
            [2] = { size = 4, item(20, 1, 5) },
        }
        _G.InCombatLockdown = function() return combat end
        _G.C_Timer = { After = nothing }
        _G.UIParent = widget("UIParent")
        _G.UISpecialFrames = {}
        _G.tinsert = table.insert
        _G.NUM_CONTAINER_FRAMES = 0
        _G.GameTooltip = {}
        _G.hooksecurefunc = nothing
        _G.GetTime = function() return 1 end
        _G.GetRealmName = function() return "Realm" end
        _G.UnitName = function() return "Name" end
        _G.BaggerDB = {}
        _G.CreateFrame = function(kind, name, parent, template)
            if template == "ContainerFrameItemButtonTemplate" then
                created = created + 1
                local b = buttonWidget(name)
                b.parent = parent
                local cooldown = widget()
                cooldown.SetCooldown = function(self, start, duration) self.start, self.duration = start, duration end
                b.Cooldown = cooldown
                return b
            end
            local f = widget(name)
            f.kind, f.parent = kind, parent
            if name == "BaggerFrame" then _G.BaggerFrame = f end
            return f
        end
    end)

    after_each(function()
        for _, g in ipairs(GLOBALS) do
            _G[g] = saved[g]
        end
    end)

    local FLAT_USUAL = "0:1 2:1 2:2 0:2 0:3 0:4 1:1 1:2 1:3 2:3 2:4"
    local FLAT_LAST = "0:1 2:1 2:2 0:2 0:3 0:4 2:3 2:4 1:1 1:2 1:3"

    local function separateGroups(on)
        if on then
            UI:SetSeparateGroups(true)
        end
    end

    -- In separate mode the first empty slot starts a row, under the first item.
    local function assertMode(separate)
        local all = ns.ItemButtons.all
        assert.equal(separate, all["0:2"].x == all["0:1"].x)
    end

    for _, separate in ipairs({ false, true }) do
        describe(separate and "with separate groups" or "in one grid", function()
            before_each(function()
                setup()
                login()
                separateGroups(separate)
                layouts, moved = 0, 0
            end)

            it("(a) lays nothing out during a run while each button follows its own slot", function()
                local before = places()
                Sorter.Empty(1)
                assert.is_true(ns.ItemButtons.all["1:1"].locked)
                assert.is_true(ns.ItemButtons.all["2:1"].locked)
                settle() -- the top-up has landed, the second move is out
                assert.is_true(Sorter.IsActive())
                assert.equal(0, layouts)
                assert.equal(0, moved)
                assert.equal(0, created)
                assert.same(before, places())
                assert.same(actual(before), contents())
                assert.equal("-", contents()["1:1"])
                assert.equal("20x3", contents()["2:1"])
                assert.is_false(ns.ItemButtons.all["2:1"].locked)
                assertFooter(8, 11)
                arrive()
                assert.is_true(Sorter.IsActive())
                assert.equal("30x1", contents()["2:2"])
                assert.equal("-", contents()["1:2"])
                assert.equal(0, layouts)
                assert.same(before, places())
            end)

            it("(c) lays out once when the run finishes, the emptied bag's slots last", function()
                Sorter.Empty(1)
                finishRun()
                assert.equal(1, layouts)
                assert.equal(FLAT_LAST, order())
                assert.same(actual(places()), contents())
                assert.is_false(UI.layoutPending)
                assert.same({}, said)
                assertMode(separate)
            end)

            it("(c) keeps the emptied bag's slots last when a stop finds the bag empty", function()
                Sorter.Empty(1)
                settle()
                arrive() -- the last move has landed but is still locked
                assert.equal(0, layouts)
                fire("MERCHANT_SHOW")
                assert.equal(1, layouts)
                assert.equal(FLAT_LAST, order())
                assertMode(separate)
            end)

            it("(c) lays out once after a cancel or a stop, in the usual order with items left", function()
                for _, stop in ipairs({ Sorter.Start, function() fire("MERCHANT_SHOW") end }) do
                    bags[1], bags[2] = { size = 3, item(20, 2, 5), item(30) }, { size = 4, item(20, 1, 5) }
                    flush(1, 2)
                    held, pending, layouts = nil, nil, 0
                    Sorter.Empty(1)
                    settle()
                    stop()
                    assert.is_false(Sorter.IsActive())
                    assert.equal(1, layouts)
                    assert.equal("0:1 1:2 2:1 0:2 0:3 0:4 1:1 1:3 2:2 2:3 2:4", order())
                    assert.same(actual(places()), contents())
                end
            end)
        end)
    end

    describe("in one grid, further cases", function()
        before_each(function()
            setup()
        end)

        it("(b) holds the layout for a lock event, late item data and the groups button", function()
            bags[0][2] = item(40, 1, 1, { classID = false })
            login()
            local before = places()
            Sorter.Empty(1)

            -- A lock event whose slot is in another category now asks for a layout.
            bags[0][1].classID = 0
            fire("ITEM_LOCK_CHANGED", 0, 1)
            assert.equal("CONSUMABLE", ns.Inventory.slots[0][1].category)

            bags[0][2].classID = 0 -- now known: a consumable, another section
            fire("GET_ITEM_INFO_RECEIVED", 40)
            assert.equal("CONSUMABLE", ns.Inventory.slots[0][2].category)

            UI:ToggleSeparateGroups()
            assert.is_true(window().groupsButton.on)

            assert.is_true(Sorter.IsActive())
            assert.equal(0, layouts)
            assert.equal(0, moved)
            assert.same(before, places())

            finishRun()
            assert.equal(1, layouts)
            assert.equal("0:1 0:2", order():match("^%S+ %S+")) -- both consumables lead
            -- Separate groups: the first empty slot starts a row of its own.
            assert.equal(ns.ItemButtons.all["0:1"].x, ns.ItemButtons.all["0:3"].x)
        end)

        it("(c) lays nothing out after a click that starts nothing", function()
            bags[3] = { size = 2 }
            login()
            Sorter.Empty(3) -- an empty bag
            Sorter.Empty(4) -- no bag
            cursorBusy = true
            Sorter.Empty(1) -- refused
            cursorBusy = false
            bags[2][1].count = 5 -- no stack left to top up
            for _, bag in ipairs({ 0, 2, 3 }) do
                for slot = 1, bags[bag].size do
                    bags[bag][slot] = bags[bag][slot] or item(90 + bag * 10 + slot)
                end
            end
            flush(0, 2, 3)
            layouts, moved = 0, 0
            Sorter.Empty(1) -- nothing has a place
            assert.is_false(Sorter.IsActive())
            assert.equal(0, layouts)
            assert.equal(0, moved)
        end)

        local function emptied()
            login()
            Sorter.Empty(1)
            finishRun()
            assert.equal(FLAT_LAST, order())
            layouts, moved = 0, 0
        end

        it("(d) has the usual order again after closing and reopening", function()
            emptied()
            window():Hide()
            assert.equal(1, layouts)
            UI:Show()
            assert.equal(1, layouts)
            assert.equal(FLAT_USUAL, order())
        end)

        it("(d) has the usual order again once an item was in the bag", function()
            emptied()
            bags[1][2] = item(50)
            flush(1)
            assert.equal("0:1 1:2 2:1 2:2 0:2 0:3 0:4 1:1 1:3 2:3 2:4", order())
            bags[1][2] = nil
            flush(1)
            assert.equal(FLAT_USUAL, order())
        end)

        it("(d) has the usual order again for a bag of another size", function()
            emptied()
            bags[1] = { size = 5 }
            flush(1)
            assert.equal(1, layouts)
            assert.equal("0:1 2:1 2:2 0:2 0:3 0:4 1:1 1:2 1:3 1:4 1:5 2:3 2:4", order())
        end)

        it("(d) has the usual order again for a bag taken off and put back", function()
            emptied()
            bags[1] = nil
            flush(1)
            assert.equal("0:1 2:1 2:2 0:2 0:3 0:4 2:3 2:4", order())
            bags[1] = { size = 3 }
            flush(1)
            assert.equal(FLAT_USUAL, order())
        end)

        it("(e) skips keyring slots added during a run and places them at its end", function()
            keyring = { id = -2, size = 0 }
            login()
            Sorter.Empty(1)
            keyring.size = 2
            flush(-2)
            assert.is_true(Sorter.IsActive())
            assert.equal(0, layouts)
            assert.is_nil(ns.ItemButtons.all["-2:1"])
            finishRun()
            assert.equal(1, layouts)
            assert.equal(FLAT_LAST .. " -2:1 -2:2", order())
        end)

        it("(e) lays out the new slots when a bag put on stops the run", function()
            login()
            Sorter.Empty(1)
            local pair = arrive()
            bags[3] = { size = 2 }
            flush(3)
            unlock(pair)
            assert.is_false(Sorter.IsActive())
            assert.equal(1, layouts)
            assert.same({ ns.L.EMPTY_STOP_CHANGED }, said)
            assert.is_true(ns.ItemButtons.all["3:2"].shown)
        end)

        it("(e) removes the old slots when a bag taken off stops the run", function()
            login()
            Sorter.Empty(1)
            arrive()
            bags[2] = nil
            flush(2)
            assert.is_false(Sorter.IsActive())
            assert.equal(1, layouts)
            assert.is_nil(ns.ItemButtons.all["2:1"])
            assert.same(actual(places()), contents())
        end)

        for _, inventoryFirst in ipairs({ false, true }) do
            local which = inventoryFirst and "Inventory's" or "the window's"

            it("(f) lays out once after combat, " .. which .. " handler first", function()
                login(inventoryFirst)
                Sorter.Empty(1)
                settle()
                startCombat()
                assert.is_false(Sorter.IsActive())
                -- The stop came before the lockdown, so its layout was made at once.
                assert.equal(1, layouts)
                local before = places()
                layouts, moved, violations = 0, 0, 0
                settle() -- the last move settles under lockdown
                assert.same(before, places())
                assert.same(actual(before), contents())
                assertFooter(8, 11)
                assert.equal(0, layouts)
                assert.equal(0, moved)
                assert.is_true(ns.Inventory.layoutPending)
                assert.is_false(UI.layoutPending) -- the window was not asked again
                endCombat()
                assert.equal(1, layouts)
                assert.equal(0, violations)
                assert.is_false(ns.Inventory.layoutPending)
                assert.is_false(UI.layoutPending)
            end)

            it("(f) holds a run that ends under lockdown, " .. which .. " handler first", function()
                login(inventoryFirst)
                local before = places()
                Sorter.Empty(1)
                settle()
                combat = true
                fire("PLAYER_REGEN_DISABLED")
                assert.is_false(Sorter.IsActive())
                settle()
                assert.is_true(ns.Inventory.layoutPending)
                assert.is_true(UI.layoutPending)
                assert.equal(0, layouts)
                assert.equal(0, moved)
                assert.same(before, places())
                assert.same(actual(before), contents())
                assertFooter(8, 11)
                endCombat()
                assert.equal(1, layouts)
                assert.equal(0, violations)
                assert.equal(FLAT_USUAL, order()) -- the bag still held an item at the end
            end)
        end

        it("(g) closing during a run lays out once, hidden, and sets no order", function()
            login()
            Sorter.Empty(1)
            settle()
            arrive()
            window():Hide()
            assert.is_false(Sorter.IsActive())
            assert.equal(1, layouts)
            assert.same({ ns.L.EMPTY_STOP_WINDOW }, said)
            assert.equal(FLAT_USUAL, order())
            assert.is_false(window().shown)
        end)

        it("(g) closing with no run and no order lays nothing out", function()
            login()
            UI:Hide()
            assert.equal(0, layouts)
            assert.equal(0, moved)
        end)

        it("(g) closing in combat waits, also when reopened before it ends", function()
            emptied()
            startCombat()
            UI:Hide()
            UI:Show()
            assert.equal(0, layouts)
            assert.equal(0, moved)
            assert.equal(FLAT_LAST, order())
            endCombat()
            assert.equal(1, layouts)
            assert.equal(FLAT_USUAL, order())
            assert.equal(0, violations)
        end)

        it("(g) closing during a run under lockdown waits too", function()
            login()
            Sorter.Empty(1)
            combat = true
            window():Hide()
            assert.is_false(Sorter.IsActive())
            assert.equal(0, layouts)
            assert.equal(0, moved)
            endCombat()
            assert.equal(1, layouts)
        end)

        it("(h) ends the order for an item that enters and leaves in combat", function()
            emptied()
            startCombat()
            bags[1][1] = item(50)
            flush(1)
            bags[1][1] = nil
            flush(1)
            assert.equal(0, layouts)
            endCombat()
            assert.equal(1, layouts)
            assert.equal(FLAT_USUAL, order())
        end)

        it("(i) still lays a sort out at every flush", function()
            bags[0] = { size = 4, item(10, 1, 1, { quality = 0 }), item(11), item(12, 1, 1, { classID = 12 }) }
            login()
            Sorter.Start()
            local flushes = 0
            while pending do
                local before = layouts
                arrive()
                flushes = flushes + 1
                assert.equal(before + 1, layouts)
                assert.same(actual(places()), contents())
                for _, b in pairs(bags) do
                    for slot = 1, b.size do
                        if b[slot] then b[slot].locked = false end
                    end
                end
                flush(0, 1, 2)
            end
            assert.is_true(flushes > 0)
            assert.is_false(Sorter.IsActive())
        end)

        it("(j) a flush in combat without an emptying updates every slot and the free-slot count in place",
            function()
                login()
                local before = places()
                startCombat()
                bags[0][1], bags[0][2], bags[1][1] = nil, item(60), item(20, 1, 5)
                flush(0, 1)
                assert.same(before, places())
                assert.same(actual(before), contents())
                assertFooter(7, 11)
                bags[0][3] = item(61)
                flush(0)
                assert.equal("61x1", contents()["0:3"])
                assertFooter(6, 11)
                assert.equal(0, layouts)
                assert.equal(0, moved)
                assert.equal(0, created)
                endCombat()
                assert.equal(1, layouts)
                assert.equal(0, violations)
            end)

        it("RefreshContents is harmless before the frame is built and before the first layout", function()
            ns.Inventory.ScanAll()
            assert.has_no.errors(function() UI:RefreshContents() end)
            combat = true
            UI.BuildFrame()
            UI:Refresh()
            assert.has_no.errors(function() UI:RefreshContents() end)
            assert.equal(0, created)
            assert.equal(0, layouts)
        end)
    end)

    describe("(k) a bag changed in combat, with the real item buttons", function()
        local buttons

        -- The button bound to each placed slot (Acquire returns a bound one also in combat).
        local function bound()
            local out = {}
            for key in pairs(buttons) do
                local bag, slot = key:match("^(%d+):(%d+)$")
                out[key] = ns.ItemButtons.Acquire(tonumber(bag), tonumber(slot))
            end
            return out
        end

        local function look(b)
            local icon, count = b.baggerIcon, b.baggerCount
            return {
                icon = icon.shown and icon.tex or nil,
                count = count.shown and count.text or nil,
                cooldown = b.Cooldown.duration ~= 0 and b.Cooldown.duration or nil,
            }
        end

        local function assertShows()
            for key, b in pairs(bound()) do
                local bag, slot = key:match("^(%d+):(%d+)$")
                local f = factsAt(tonumber(bag), tonumber(slot))
                assert.same({
                    icon = f and f.texture,
                    count = f and f.count > 1 and f.count or nil,
                    cooldown = f and cooldowns[key],
                }, look(b), key)
            end
        end

        local function positions()
            local out = {}
            for key, b in pairs(bound()) do out[key] = { button = b, x = b.x, y = b.y, shown = b.shown } end
            return out
        end

        before_each(function()
            setup({ realButtons = true })
            bags[1] = { size = 3, item(20), item(30, 3, 5), item(31) }
            cooldowns["1:3"] = 30
            login()
            buttons = {}
            for bag, b in pairs(bags) do
                for slot = 1, b.size do buttons[bag .. ":" .. slot] = true end
            end
        end)

        for _, case in ipairs({ { "none", 0 }, { "a smaller one", 2 }, { "an equal one", 3 },
            { "a larger one", 5 } }) do
            it("shows what is there after the bag is taken off and " .. case[1] .. " is put on", function()
                assertShows()
                local before = positions()
                startCombat()

                bags[1], cooldowns["1:3"] = nil, nil
                flush(1)
                assertShows()
                assert.same({}, look(before["1:3"].button))

                local size = case[2]
                if size > 0 then
                    bags[1] = { size = size, item(70, 4, 5) }
                    flush(1)
                    assertShows()
                    bags[1][1].locked = true
                    fire("ITEM_LOCK_CHANGED", 1, 1)
                    assert.is_true(before["1:1"].button.baggerIcon.desat)
                    bags[1][1].locked = false
                    fire("ITEM_LOCK_CHANGED", 1, 1)
                    assert.is_false(before["1:1"].button.baggerIcon.desat)
                end
                if size > 3 then
                    bags[1][5] = item(71)
                    flush(1)
                end
                assert.same(before, positions())
                assert.equal(0, created)
                assert.equal(0, moved)
                assert.equal(0, layouts)

                endCombat()
                assert.equal(1, layouts)
                assert.equal(0, violations)
                buttons = {}
                for bag, b in pairs(bags) do
                    for slot = 1, b.size do buttons[bag .. ":" .. slot] = true end
                end
                assertShows()
                for key, b in pairs(bound()) do assert.is_true(b.shown, key) end
                for slot = size + 1, 3 do
                    assert.is_false(before["1:" .. slot].button.shown) -- the old slot is gone
                end
            end)
        end
    end)
end)
