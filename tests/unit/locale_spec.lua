-- Spec for the emptying texts (008, contracts/empty-bag.md § Locale): every EMPTY_ key exists in
-- enUS and ruRU, and there is one per stop reason (data-model.md § Run).
local load = require("tests.helpers.load").load

-- Every stop reason of a run but CANCELLED, which prints nothing.
local REASONS = { "COMBAT", "COMBAT_STARTED", "CURSOR", "SPELL", "PLAYER", "CHANGED", "WINDOW",
    "INTERACTION", "NOT_READY", "TIMEOUT", "STUCK", "UNAVAILABLE" }

local function emptyKeys(L)
    local keys = {}
    for key in pairs(L) do -- the strings themselves; the fallback metatable adds none
        if key:sub(1, 6) == "EMPTY_" then
            keys[#keys + 1] = key
        end
    end
    table.sort(keys)
    return keys
end

describe("Locale, emptying", function()
    local expected, texts, savedGetLocale

    before_each(function()
        savedGetLocale = _G.GetLocale
        expected = { "EMPTY_CANCEL", "EMPTY_LEFT" }
        for _, reason in ipairs(REASONS) do
            expected[#expected + 1] = "EMPTY_STOP_" .. reason
        end
        table.sort(expected)
        _G.GetLocale = function() return "ruRU" end
        -- ruRU.lua only overrides entries: loaded onto an empty table it shows what it defines.
        texts = {
            enUS = load("Locale/enUS.lua").L,
            ruRU = load("Locale/ruRU.lua", { L = {} }).L,
        }
    end)

    after_each(function()
        _G.GetLocale = savedGetLocale
    end)

    for _, locale in ipairs({ "enUS", "ruRU" }) do
        it(locale .. " has CANCEL, LEFT and one text per stop reason, and no other EMPTY_ key", function()
            assert.same(expected, emptyKeys(texts[locale]))
        end)

        it(locale .. " puts the number into EMPTY_LEFT", function()
            assert.is_truthy(texts[locale].EMPTY_LEFT:format(7):find("7", 1, true))
        end)
    end
end)
