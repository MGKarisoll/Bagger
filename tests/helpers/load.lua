-- Test helper: loads an addon *.lua file outside the game.
-- The game calls every addon file with (addonName, ns) as varargs; this does the same.
local M = {}

--- Load `<relPath>` (relative to the repo root = addon folder), run it against `ns`.
-- `ns` is a fresh table if omitted.
-- @return the ns table the file populated
function M.load(relPath, ns)
    ns = ns or {}
    local chunk, err = loadfile(relPath)
    if not chunk then
        error(err, 2)
    end
    chunk("Bagger", ns)
    return ns
end

return M
