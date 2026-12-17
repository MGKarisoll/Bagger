-- Classifies an item's facts into a category key. Pure logic: no WoW API calls.
-- See specs/001-combined-bag-categories/data-model.md § Classification.
local _, ns = ...

local Classifier = {}
ns.Classifier = Classifier

local QUEST_CLASS = 12

-- Classify(facts) -> categoryKey, isPending. First matching rule wins; never raises.
function Classifier.Classify(facts)
    if type(facts) ~= "table" then
        facts = {}
    end
    local classID = facts.classID
    if type(classID) ~= "number" then
        classID = nil
    end
    local subclassID = facts.subclassID
    if type(subclassID) ~= "number" then
        subclassID = nil
    end
    local pending = classID == nil

    if facts.isQuestItem == true or facts.questID ~= nil or classID == QUEST_CLASS then
        return "QUEST", pending
    end
    if facts.quality == 0 then
        return "JUNK", pending
    end
    if classID == nil then
        return "MISC", pending
    end
    return ns.Categories.Lookup(classID, subclassID) or "MISC", pending
end
