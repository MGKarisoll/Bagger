-- Spec for Logic/Classifier.lua (T027; implementation lands in T029).
-- Source of truth: specs/001-combined-bag-categories/data-model.md § Classification and the class
-- table in § Category, contracts/modules.md § ns.Classifier.
local load = require("tests.helpers.load").load

describe("ns.Classifier", function()
    local ns, classify

    before_each(function()
        ns = load("Logic/Categories.lua", {})
        load("Logic/Classifier.lua", ns)
        classify = ns.Classifier.Classify
    end)

    -- classID -> expected key, from the data-model.md class table (not from the implementation).
    local CLASS_TABLE = {
        [0] = "CONSUMABLE",
        [1] = "MISC",
        [2] = "EQUIPMENT",
        [3] = "MISC",
        [4] = "EQUIPMENT",
        [5] = "MISC",
        [6] = "EQUIPMENT",
        [7] = "CRAFTING",
        [8] = "MISC",
        [9] = "CRAFTING",
        [10] = "MISC",
        [11] = "MISC",
        [12] = "QUEST",
        [13] = "MISC",
        [14] = "MISC",
        [15] = "MISC",
    }

    describe("rule 1: quest items", function()
        it("isQuestItem -> QUEST", function()
            local key, pending = classify({ isQuestItem = true, classID = 0, quality = 1 })
            assert.are.equal("QUEST", key)
            assert.is_false(pending)
        end)

        it("non-nil questID -> QUEST", function()
            local key, pending = classify({ questID = 123, classID = 2, quality = 1 })
            assert.are.equal("QUEST", key)
            assert.is_false(pending)
        end)

        it("classID 12 -> QUEST", function()
            local key, pending = classify({ classID = 12, quality = 1 })
            assert.are.equal("QUEST", key)
            assert.is_false(pending)
        end)

        it("each trigger beats the grey rule (quality 0)", function()
            assert.are.equal("QUEST", (classify({ isQuestItem = true, classID = 2, quality = 0 })))
            assert.are.equal("QUEST", (classify({ questID = 7, classID = 2, quality = 0 })))
            assert.are.equal("QUEST", (classify({ classID = 12, quality = 0 })))
        end)

        it("isQuestItem = false and nil questID do not trigger it", function()
            assert.are.equal("EQUIPMENT", (classify({ isQuestItem = false, classID = 2, quality = 1 })))
        end)
    end)

    describe("rule 2: grey items", function()
        it("grey sword -> JUNK, not pending (FR-010)", function()
            local key, pending = classify({ classID = 2, subclassID = 7, quality = 0 })
            assert.are.equal("JUNK", key)
            assert.is_false(pending)
        end)

        it("grey item with unknown class -> JUNK, pending", function()
            local key, pending = classify({ quality = 0 })
            assert.are.equal("JUNK", key)
            assert.is_true(pending)
        end)

        it("the same item becomes QUEST, not pending, once classID 12 is known", function()
            local key, pending = classify({ quality = 0, classID = 12 })
            assert.are.equal("QUEST", key)
            assert.is_false(pending)
        end)
    end)

    describe("rule 3: unknown class", function()
        it("nil classID with non-zero quality -> MISC, pending", function()
            local key, pending = classify({ quality = 1 })
            assert.are.equal("MISC", key)
            assert.is_true(pending)
        end)
    end)

    describe("rule 4: class table", function()
        for classID = 0, 15 do
            it("classID " .. classID .. " -> " .. CLASS_TABLE[classID], function()
                local key, pending = classify({ classID = classID, subclassID = 0, quality = 1 })
                assert.are.equal(CLASS_TABLE[classID], key)
                assert.is_false(pending)
            end)
        end

        it("a missing subclassID still follows the class", function()
            assert.are.equal("EQUIPMENT", (classify({ classID = 4, quality = 2 })))
        end)
    end)

    describe("rule 5: fallback", function()
        it("unknown classID 99 -> MISC, not pending (FR-012b)", function()
            local key, pending = classify({ classID = 99, subclassID = 0, quality = 1 })
            assert.are.equal("MISC", key)
            assert.is_false(pending)
        end)
    end)

    describe("robustness", function()
        it("never raises on an empty table (MISC, pending)", function()
            local key, pending
            assert.has_no.errors(function()
                key, pending = classify({})
            end)
            assert.are.equal("MISC", key)
            assert.is_true(pending)
        end)

        it("never raises when every field is nil", function()
            local key, pending
            assert.has_no.errors(function()
                key, pending = classify({
                    classID = nil, subclassID = nil, quality = nil, isQuestItem = nil, questID = nil,
                })
            end)
            assert.are.equal("MISC", key)
            assert.is_true(pending)
        end)

        it("never raises on nil input (contract: never errors)", function()
            local key, pending
            assert.has_no.errors(function()
                key, pending = classify(nil)
            end)
            assert.are.equal("MISC", key)
            assert.is_true(pending)
        end)

        it("is deterministic", function()
            local facts = { classID = 7, subclassID = 1, quality = 2 }
            local k1, p1 = classify(facts)
            local k2, p2 = classify(facts)
            assert.are.equal(k1, k2)
            assert.are.equal(p1, p2)
        end)
    end)
end)
