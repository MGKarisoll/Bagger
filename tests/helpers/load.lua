-- Test helper: loads a Bagger/*.lua file outside the game.
-- The game calls every addon file with (addonName, ns) as varargs; this does the same.
local M = {}

--- Load `Bagger/<relPath>` and run it against `ns` (a fresh table if omitted).
-- @return the ns table the file populated
function M.load(relPath, ns)
    ns = ns or {}
    local chunk, err = loadfile("Bagger/" .. relPath)
    if not chunk then
        error(err, 2)
    end
    chunk("Bagger", ns)
    return ns
end

return M
