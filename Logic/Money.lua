-- Plain-text money formatting: fallback for the footer money display (FR-015) when the game's
-- SmallMoneyFrameTemplate / MoneyFrame_Update are missing. Pure: no WoW API calls.
local _, ns = ...

local MoneyText = {}
ns.MoneyText = MoneyText

local COPPER_PER_SILVER = 100
local COPPER_PER_GOLD = 10000

-- Splits an integer copper amount into gold, silver, copper. Anything not a finite number >= 0
-- counts as 0.
function MoneyText.Split(copper)
    if type(copper) ~= "number" or copper ~= copper or copper < 0 or copper == math.huge then
        copper = 0
    end
    copper = math.floor(copper)
    local gold = math.floor(copper / COPPER_PER_GOLD)
    local silver = math.floor((copper % COPPER_PER_GOLD) / COPPER_PER_SILVER)
    return gold, silver, copper % COPPER_PER_SILVER
end

-- "12g 3s 4c": leading zero units are dropped, but zero money is "0c" (never empty).
-- `suffixes` optionally overrides { gold = "g", silver = "s", copper = "c" }.
function MoneyText.Format(copper, suffixes)
    local g, s, c = MoneyText.Split(copper)
    local sfx = suffixes or {}
    local gs, ss, cs = sfx.gold or "g", sfx.silver or "s", sfx.copper or "c"
    if g > 0 then
        return ("%d%s %d%s %d%s"):format(g, gs, s, ss, c, cs)
    elseif s > 0 then
        return ("%d%s %d%s"):format(s, ss, c, cs)
    end
    return ("%d%s"):format(c, cs)
end
