-- BagKinds: what sort of specialty bag a bag is, told from numbers only.
-- Pure logic: no WoW API calls. See specs/006-separate-specialty-bags/contracts/specialty-blocks.md
-- § ns.BagKinds, data-model.md § BagKind and research R1, R2.
local _, ns = ...

local BagKinds = {}
ns.BagKinds = BagKinds

-- Item-family bit -> kind, checked in this order. The initial table of research R2; the client
-- gates fix the final rows. REAGENT and GENERIC have no bit. 256 is the keyring's family.
BagKinds.LIST = {
    { kind = "QUIVER", bit = 1 },
    { kind = "AMMO", bit = 2 },
    { kind = "SOUL", bit = 4 },
    { kind = "LEATHERWORKING", bit = 8 },
    { kind = "INSCRIPTION", bit = 16 },
    { kind = "HERB", bit = 32 },
    { kind = "ENCHANTING", bit = 64 },
    { kind = "ENGINEERING", bit = 128 },
    { kind = "GEM", bit = 512 },
    { kind = "MINING", bit = 1024 },
    { kind = "FISHING", bit = 32768 },
    { kind = "COOKING", bit = 65536 },
}

local known = { REAGENT = true, GENERIC = true }
for _, row in ipairs(BagKinds.LIST) do
    known[row.kind] = true
end

-- The reagent bag reports family 0 on this client, so it is told apart by the caller. The bit
-- test is plain arithmetic: Lua 5.1 has no bit operators and Logic/ may not use the client's.
function BagKinds.KindOf(family, reagentBag)
    if reagentBag == true then
        return "REAGENT"
    end
    if type(family) == "number" and family > 0 then
        for _, row in ipairs(BagKinds.LIST) do
            if math.floor(family / row.bit) % 2 == 1 then
                return row.kind
            end
        end
    end
    return "GENERIC"
end

function BagKinds.LabelKey(kind)
    if kind ~= nil and known[kind] then
        return "BAG_KIND_" .. kind
    end
    return "BAG_KIND_GENERIC"
end
