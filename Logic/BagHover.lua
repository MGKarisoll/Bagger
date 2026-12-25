-- BagHover: which bag bar button shows which bag, and which bag glows now.
-- Pure logic: no WoW API calls. See specs/007-bag-hover-highlight/contracts/bag-hover.md
-- § ns.BagHover, data-model.md § HoverSource, HoverTracker, GlowStyle and research R1, R3, R5.
local _, ns = ...

local BagHover = {}
ns.BagHover = BagHover

-- HoverSource.bag of the keyring button: its bag ID is asked for at hover time.
BagHover.KEYRING = {}

-- One look for every bag (research R5).
BagHover.GLOW = { r = 0.45, g = 0.45, b = 1.0, a = 0.5, blend = "ADD", inset = 2, sublevel = 7 }

-- The bag bar buttons in bar order, by the game's frame names (gates G1, G1b). Bag IDs are
-- computed from the slot counts, never read from a button or a localized string.
function BagHover.Sources(numBagSlots, numReagentSlots)
    local bags = type(numBagSlots) == "number" and numBagSlots or 4
    local reagents = type(numReagentSlots) == "number" and numReagentSlots or 0
    local sources = { { name = "MainMenuBarBackpackButton", bag = 0 } }
    for i = 1, bags do
        sources[#sources + 1] = { name = "CharacterBag" .. (i - 1) .. "Slot", bag = i }
    end
    for j = 1, reagents do
        sources[#sources + 1] = { name = "CharacterReagentBag" .. (j - 1) .. "Slot", bag = bags + j }
    end
    sources[#sources + 1] = { name = "KeyRingButton", bag = BagHover.KEYRING }
    return sources
end

function BagHover.BagOf(source, keyringBag)
    if type(source) ~= "table" then
        return nil
    end
    local bag = source.bag
    if bag == BagHover.KEYRING then
        bag = keyringBag
    end
    if type(bag) == "number" then
        return bag
    end
    return nil
end

-- Whether a Shift+right-click on this button empties its bag (008, data-model.md § Clicked bag and
-- destinations): the bag slots and the reagent bag slot, not the backpack or the keyring.
function BagHover.CanEmpty(source)
    return type(source) == "table" and type(source.bag) == "number" and source.bag >= 1
end

-- The single hover state. `source` is nil whenever `shown` is false.
local Tracker = {}
Tracker.__index = Tracker

-- The window opened; `source` is the one already under the mouse, or nil.
function Tracker:Open(source)
    self.shown = true
    self.source = type(source) == "table" and source or nil
end

function Tracker:Close()
    self.shown = false
    self.source = nil
end

function Tracker:Enter(source)
    if self.shown and type(source) == "table" then
        self.source = source
    end
end

-- A late leave of a previously hovered button changes nothing.
function Tracker:Leave(source)
    if self.source == source then
        self.source = nil
    end
end

function Tracker:GlowBag(keyringBag)
    if not self.shown then
        return nil
    end
    return BagHover.BagOf(self.source, keyringBag)
end

function BagHover.NewTracker()
    return setmetatable({ shown = false }, Tracker)
end
