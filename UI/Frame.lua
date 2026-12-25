local _, ns = ...

-- Methods use the colon form of contracts/modules.md § ns.UI (ns.UI:Show()); self is unused.
-- luacheck: ignore 212/self

-- The Bagger window shell: movable, clamped title-bar frame, content area and footer.
-- Show/Hide/Refresh: T022, hooks: T023 (below), position persistence: T024. UNVERIFIED IN GAME.
local UI = ns.UI or {}
ns.UI = UI

UI.WIDTH = 520
UI.HEIGHT = 420
-- Free-slot text on the left plus a money display of up to 6-digit gold on the right (FR-015).
-- Applies to the item grid; the window adds the insets of the skin (004, ns.Theme.WindowSize).
UI.MIN_WIDTH = 320

-- A layout asked for in combat or during an emptying (008) waits: it is made at
-- PLAYER_REGEN_ENABLED or when the run ends.
UI.layoutPending = false
UI.lastRefreshMs = nil   -- duration of the last full refresh (SC-002)

local frame
local tier -- the look the window was built with (ns.Skin), "metal" or "plain"

-- The title-bar buttons share one look (ns.Skin.MakeButton, 004) and stand in a row to the left
-- of the close button: legend, groups, sort, right to left.
local function placeLeftOf(button, neighbour)
    button:SetPoint("RIGHT", neighbour, "LEFT", -ns.Theme.METRICS[ns.Skin.Tier()].buttonGap, 0)
end

-- The "?" title-bar button (FR-012): toggles the legend panel; its tooltip is ns.L.LEGEND.
function UI.BuildLegendButton(parent, closeButton)
    local button = ns.Skin.MakeButton(parent)
    ns.Skin.SetFace(button, { text = "?" })
    placeLeftOf(button, closeButton)
    button:SetScript("OnClick", function()
        if ns.Legend and ns.Legend.Toggle then
            ns.Legend:Toggle()
        end
    end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.L.LEGEND)
        GameTooltip:Show()
    end)
    return button
end

local function showGroupsTooltip(button)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetText(ns.L.GROUPS .. ": " .. (UI.GetSeparateGroups() and ns.L.GROUPS_ON or ns.L.GROUPS_OFF))
    GameTooltip:Show()
end

-- The separate-groups toggle (FR-017), left of the "?" button. Skin.SetOn shows the on state.
function UI.BuildGroupsButton(parent, legendButton)
    local button = ns.Skin.MakeButton(parent)
    ns.Skin.SetFace(button, { text = ns.L.GROUPS_BUTTON })
    placeLeftOf(button, legendButton)
    button:SetScript("OnClick", function(self)
        UI:ToggleSeparateGroups()
        showGroupsTooltip(self) -- the pointer is on the button: refresh the state in the tooltip
    end)
    button:SetScript("OnEnter", showGroupsTooltip)
    return button
end

-- The sort button (003, FR-001..FR-003, FR-013), left of the groups button -----------------------
-- Art: the default clean-up atlas when the client has it, else the fallback below. The fallback
-- is fixed here from gate G3 (2026-12-20: the broom icon exists on this client), because a
-- missing texture path cannot be noticed at run time (research R7). The atlas lookup lives in
-- ns.Compat.HasAtlas.
local SORT_ATLAS = "bags-button-autosort-up"
local SORT_ATLAS_OUTSET = 2 -- the atlas has an empty margin around the icon (004 T030, T032)
local SORT_FALLBACK_TEXTURE = "Interface\\Icons\\INV_Pet_Broom"

local function sortActive()
    return ns.Sorter ~= nil and ns.Sorter.IsActive()
end

local function showSortTooltip(button)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    local text = sortActive() and ns.L.SORT_CANCEL or ns.L.SORT
    if ns.Sorter and ns.Sorter.IsEmptying() then
        text = ns.L.EMPTY_CANCEL
    end
    GameTooltip:SetText(text)
    GameTooltip:Show()
end

-- An ordinary (non-secure) icon button. A click starts a sort, or cancels the running sort or
-- emptying (008); nothing else starts a sort (FR-004).
function UI.BuildSortButton(parent, groupsButton)
    local button = ns.Skin.MakeButton(parent)
    placeLeftOf(button, groupsButton)
    if type(button.SetNormalAtlas) == "function" and ns.Compat.HasAtlas(SORT_ATLAS) then
        ns.Skin.SetFace(button, { atlas = SORT_ATLAS, outset = SORT_ATLAS_OUTSET })
    else
        ns.Skin.SetFace(button, { texture = SORT_FALLBACK_TEXTURE })
    end
    button:SetScript("OnClick", function()
        if ns.Sorter then
            ns.Sorter.Start()
        end
    end)
    button:SetScript("OnEnter", showSortTooltip)
    return button
end

-- Busy look while a sort or an emptying (008) runs: the on look of Skin.SetOn and the icon
-- desaturated. The button stays enabled, because a click during a run cancels it. Called by
-- ns.Sorter after every state change.
function UI.UpdateSortButton()
    local button = frame and frame.sortButton
    if not button then
        return
    end
    local active = sortActive()
    ns.Skin.SetOn(button, active)
    local icon = button:GetNormalTexture()
    if icon and icon.SetDesaturated then
        icon:SetDesaturated(active)
    end
    -- The pointer is on the button: show the tooltip of the new state.
    if GameTooltip.IsOwned and GameTooltip:IsOwned(button) then
        showSortTooltip(button)
    end
end

-- Creates BaggerFrame once; later calls return the same frame. Hidden by default.
function UI.BuildFrame()
    if frame then
        return frame
    end

    frame = CreateFrame("Frame", "BaggerFrame", UIParent)
    frame:SetSize(UI.WIDTH, UI.HEIGHT)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetFrameStrata("MEDIUM")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        UI.SavePosition()
    end)
    frame:Hide()
    -- FR-016: the money display is current whenever the window opens.
    frame:HookScript("OnShow", function()
        if UI.UpdateMoney then
            UI:UpdateMoney()
        end
    end)

    -- Border, title bar, body and corner icon (004).
    local chrome = ns.Skin.ApplyWindow(frame, { portrait = true })
    tier = chrome.tier
    local metrics = ns.Theme.METRICS[tier]
    local inset = metrics.inset

    -- The art outside the window rectangle (corner icon, border) stays on screen too (FR-015).
    if type(frame.SetClampRectInsets) == "function" then
        frame:SetClampRectInsets(ns.Theme.ClampInsets(tier))
    end

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetSize(metrics.close.size, metrics.close.size)
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", metrics.close.x, metrics.close.y)
    frame.closeButton = close

    frame.legendButton = UI.BuildLegendButton(frame, close)
    frame.groupsButton = UI.BuildGroupsButton(frame, frame.legendButton)
    UI.UpdateGroupsButton()
    frame.sortButton = UI.BuildSortButton(frame, frame.groupsButton)
    UI.UpdateSortButton()

    -- One line between the corner icon and the sort button; the client shortens it when it does
    -- not fit (research R9).
    local title = chrome.titleBar:CreateFontString(nil, "OVERLAY", ns.Skin.Font("title"))
    local iconRight = metrics.medallion.x + metrics.medallion.size - inset.left
    title:SetPoint("LEFT", chrome.titleBar, "LEFT", iconRight + metrics.margin, 0)
    title:SetPoint("RIGHT", frame.sortButton, "LEFT", -metrics.margin, 0)
    title:SetJustifyH("LEFT")
    title:SetWordWrap(false)
    title:SetText(ns.L.TITLE)
    frame.title = title

    -- Item buttons are placed here by T022.
    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", frame, "TOPLEFT", inset.left, -inset.top)
    content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset.right, inset.bottom)
    frame.content = content
    UI.content = content

    -- Free-slot counter, centred in the footer's height; the money display (UI/Money.lua) is on
    -- the same line. On the content frame, which is above the border art.
    local footer = content:CreateFontString(nil, "OVERLAY", ns.Skin.Font("readout"))
    footer:SetPoint("LEFT", frame, "BOTTOMLEFT", inset.left + metrics.margin,
        inset.bottom - metrics.footerHeight / 2)
    frame.footer = footer
    UI.footer = footer

    tinsert(UISpecialFrames, "BaggerFrame")

    -- Only for work deferred out of combat (show/hide safety net, pending re-layout).
    local regen = CreateFrame("Frame")
    regen:RegisterEvent("PLAYER_REGEN_ENABLED")
    regen:SetScript("OnEvent", function()
        UI.OnRegenEnabled()
    end)

    UI.UpdateFooter()
    return frame
end

-- Free/total over general-purpose slots only (FR-005); specialty and keyring slots are excluded.
-- Cheap and safe in combat: only the text changes.
function UI.UpdateFooter()
    if not UI.footer then
        return
    end
    local free, total = ns.Inventory:FreeAndTotal()
    UI.footer:SetText(ns.L.FREE_SLOTS:format(free, total))
end

-- Show / Hide / Toggle (research R6 § Window in combat) ---------------------------------------
-- The window frame is not protected in the in-game gate, so this is a safety net: if it ever is,
-- the change waits for PLAYER_REGEN_ENABLED instead of erroring. Show does no layout work:
-- Refresh keeps the layout current even while hidden.

local pendingVisible -- nil, true (show) or false (hide) while deferred

local function inCombat()
    return InCombatLockdown and InCombatLockdown() or false
end

local function setVisible(visible)
    local f = UI.BuildFrame()
    if f:IsProtected() and inCombat() then
        pendingVisible = visible
        return
    end
    pendingVisible = nil
    if visible then
        f:Show()
    else
        f:Hide()
    end
end

local decider = ns.Hooks.NewDecider()

local function isShown()
    return frame ~= nil and frame:IsShown()
end

-- Player-driven paths (/bagger, Toggle): the window is never "opened by the game" (FR-002a).
function UI:Show()
    decider:Manual(true, isShown())
    setVisible(true)
end

function UI:Hide()
    decider:Manual(false, isShown())
    setVisible(false)
end

function UI:Toggle()
    local visible = pendingVisible
    if visible == nil then
        visible = isShown()
    end
    decider:Manual(not visible, isShown())
    setVisible(not visible)
end

-- Keeps the window as it is while the game handles the current click (008 FR-005): the bag calls
-- of this tick neither open nor close it. The default bag frames are still hidden (onHook).
function UI.HoldWindow()
    decider:Hold(GetTime())
end

-- Bag-opening hooks (research R5, contracts/ui-window.md § Hook behaviour) ---------------------
-- UNVERIFIED IN GAME (quickstart rows 2, 3, 22, 23).

UI.missingHooks = {}

-- Escape and the close button hide the frame directly: that clears the flag too.
-- A running sort or emptying stops with the window (003, FR-011; 008), and an emptied bag's
-- slots lose their last place (008 FR-026): ns.Sorter does both.
local function onFrameHide()
    decider.openedByGame = false
    if ns.Sorter and ns.Sorter.WindowClosed then
        ns.Sorter.WindowClosed()
    end
end

-- Hides a default container frame that carries a carried-inventory bag (0..Compat.MaxBag()).
-- MaxBag = NUM_BAG_SLOTS + reagent slots.
-- Also hides the default keyring window (bag ID Compat.KeyringBag(), FR-020). Never touches bank
-- bags, or a protected frame in combat (Hooks.ShouldHideDefault).
local hidingDefault = false

local function hideIfDefaultBag(f)
    if hidingDefault then
        return
    end
    if ns.Hooks.ShouldHideDefault(f, ns.Compat.MaxBag(), inCombat(), ns.Compat.KeyringBag()) then
        hidingDefault = true
        f:Hide()
        hidingDefault = false
    end
end

local function closeDefaultContainers()
    for i = 1, NUM_CONTAINER_FRAMES do
        local f = _G["ContainerFrame" .. i]
        if f then
            hideIfDefaultBag(f)
        end
    end
end

-- The default frames may be shown after our post-hook ran (or by other code, e.g. the bag bar),
-- so also watch each frame's OnShow. Frames created lazily are picked up on later hook calls.
local watched = {}

local function watchDefaultContainers()
    for i = 1, NUM_CONTAINER_FRAMES do
        local f = _G["ContainerFrame" .. i]
        if f and not watched[f] and type(f.HookScript) == "function" then
            watched[f] = true
            f:HookScript("OnShow", function(self)
                -- Bag ID may be assigned just after Show: re-check on the next frame too.
                hideIfDefaultBag(self)
                if C_Timer and C_Timer.After then
                    C_Timer.After(0, function()
                        hideIfDefaultBag(self)
                    end)
                end
            end)
        end
    end
end

local function onHook(name, arg)
    local action = ns.Hooks.ActionFor(name, arg, UI.hasToggleAllBags, ns.Compat.MaxBag(), ns.Compat.KeyringBag())
    if action then
        local target = decider:Apply(action, GetTime(), isShown())
        if target ~= isShown() then
            setVisible(target)
        end
        watchDefaultContainers()
        closeDefaultContainers()
    end
end

-- Installs the post-hooks once; called from Core.lua's login step list (T025).
function UI.InstallHooks()
    if UI.hooksInstalled then
        return
    end
    UI.hooksInstalled = true
    UI.missingHooks = {}
    UI.hasToggleAllBags = type(_G.ToggleAllBags) == "function"
    UI.BuildFrame():HookScript("OnHide", onFrameHide)
    watchDefaultContainers()
    for _, name in ipairs(ns.Hooks.HOOK_NAMES) do
        if type(_G[name]) == "function" then
            hooksecurefunc(name, function(arg)
                onHook(name, arg)
            end)
        else
            UI.missingHooks[#UI.missingHooks + 1] = name
        end
    end
end

-- Position (FR-007, research R10) -----------------------------------------------------------
-- Stored as returned by GetPoint() in the frame's own scaled units, per character. Re-applied
-- after every scale change so the anchor does not drift.

local pendingPosition = false -- SetPoint was refused in combat; redone at PLAYER_REGEN_ENABLED

local function charEntry(create)
    if type(BaggerDB) ~= "table" then
        return nil
    end
    if type(BaggerDB.chars) ~= "table" then
        if not create then
            return nil
        end
        BaggerDB.chars = {}
    end
    local key = ns.DB.CharKey(GetRealmName(), UnitName("player"))
    local entry = BaggerDB.chars[key]
    if type(entry) ~= "table" and create then
        entry = {}
        BaggerDB.chars[key] = entry
    end
    return entry
end

-- Stores the current anchor (OnDragStop). relativeTo is always UIParent, so it is not kept.
function UI.SavePosition()
    if not frame then
        return
    end
    local point, _, relativePoint, x, y = frame:GetPoint()
    local pos = { point = point, relativePoint = relativePoint, x = x, y = y }
    if not ns.DB.ValidPosition(pos) then
        return
    end
    local entry = charEntry(true)
    if entry then
        entry.position = pos
    end
end

-- Applies the saved position, or the default when none is saved or it is invalid. Call after the
-- layout scale is set (Core's PLAYER_LOGIN step list, T025).
function UI.RestorePosition()
    local f = UI.BuildFrame()
    if f:IsProtected() and inCombat() then
        pendingPosition = true
        return
    end
    pendingPosition = false
    local entry = charEntry(false)
    local pos = ns.DB.ResolvePosition(entry and entry.position)
    f:ClearAllPoints()
    f:SetPoint(pos.point, UIParent, pos.relativePoint, pos.x, pos.y)
end

-- Separate groups (FR-017, contracts/saved-variables.md): per character, default off ----------

function UI.GetSeparateGroups()
    return ns.DB.ResolveSeparateGroups(charEntry(false))
end

function UI.UpdateGroupsButton()
    local button = frame and frame.groupsButton
    if not button then
        return
    end
    ns.Skin.SetOn(button, UI.GetSeparateGroups())
end

-- Stores the choice, updates the button at once and re-lays out (Refresh defers that in combat and
-- during an emptying).
function UI:SetSeparateGroups(on)
    local entry = charEntry(true)
    if entry then
        entry.separateGroups = on and true or false
    end
    UI.UpdateGroupsButton()
    UI:Refresh()
end

function UI:ToggleSeparateGroups()
    UI:SetSeparateGroups(not UI.GetSeparateGroups())
end

-- Refresh ---------------------------------------------------------------------------------------

local placed = {}      -- placed[bag][slot] = generation in which the slot last got a button
local generation = 0
local holdersParented = false

local function updateButtons(slots)
    local ItemButtons = ns.ItemButtons
    for _, rec in ipairs(slots) do
        local button = rec.button
        if button then
            ItemButtons.Update(button, rec)
        end
    end
end

-- Cosmetic refresh of the given slot records (icon, count, lock, cooldown, dimming). Safe in combat.
function UI:RefreshButtons(slots)
    if slots then
        updateButtons(slots)
    end
end

local goneSlot = {} -- the record of a placed slot that is gone: only bag and slot, reused

-- 008: redraws every slot the last layout placed, on the button already bound to it, and the
-- free-slot count. Goes by the placed slots, not by the records: a scan drops the records of a bag
-- that is gone or smaller (that slot then looks empty) and makes new ones without a button.
-- Nothing is created, moved, shown or hidden, so it is safe in combat.
function UI:RefreshContents()
    local ItemButtons = ns.ItemButtons
    for bagId, bag in pairs(placed) do
        local list = ns.Inventory.slots[bagId]
        for slot in pairs(bag) do
            local button = ItemButtons.Acquire(bagId, slot) -- bound by the layout: never a new one
            local rec = list and list[slot]
            if rec then
                rec.button = button
            else
                goneSlot.bag, goneSlot.slot = bagId, slot
                rec = goneSlot
            end
            ItemButtons.Update(button, rec)
        end
    end
    UI.UpdateFooter()
end

local function isEmptying()
    return ns.Sorter ~= nil and ns.Sorter.IsEmptying ~= nil and ns.Sorter.IsEmptying()
end

-- Full re-layout of every slot (carried bags, then the keyring; pinned Hearthstone first via
-- Layout.Group, an emptied bag's free slots last among the empty ones, 008), out of combat and
-- outside an emptying only. Positions come from ns.Layout (top-left
-- offsets, growing right and down), moved to the grid origin of the skin; `dirty` is unused until
-- T030 re-classifies per bag.
local function layoutAll()
    local ItemButtons = ns.ItemButtons
    local f = UI.BuildFrame()
    if not holdersParented then
        holdersParented = ItemButtons.SetHolderParent(UI.content)
    end

    local lastBag = ns.Sorter and ns.Sorter.LastBag and ns.Sorter.LastBag()
    local sections = ns.Layout.Group(ns.Inventory:OrderedSlots(), lastBag)
    local layout = ns.Layout.Compute(sections, { separateGroups = UI.GetSeparateGroups() })
    local originX, originY = ns.Theme.GridOrigin(tier)

    generation = generation + 1
    local index = 0
    for _, section in ipairs(sections) do
        if section.visible ~= false then
            for _, rec in ipairs(section.slots) do
                index = index + 1
                local pos = layout.positions[index]
                local button = ItemButtons.Acquire(rec.bag, rec.slot)
                if button and pos then
                    button:ClearAllPoints()
                    button:SetPoint("TOPLEFT", f, "TOPLEFT", originX + pos.x, -(originY + pos.y))
                    button:Show()
                    rec.button = button
                    ItemButtons.Update(button, rec)
                    local bag = placed[rec.bag]
                    if not bag then
                        bag = {}
                        placed[rec.bag] = bag
                    end
                    bag[rec.slot] = generation
                end
            end
        end
    end

    -- Slots beyond the current capacity (bag removed or shrunk): return their buttons (US1-5).
    for bagId, bag in pairs(placed) do
        for slot, gen in pairs(bag) do
            if gen ~= generation then
                bag[slot] = nil
                ItemButtons.Release(bagId, slot)
                local list = ns.Inventory.slots[bagId]
                local rec = list and list[slot]
                if rec then
                    rec.button = nil
                end
            end
        end
    end

    -- The legend names the specialty-bag blocks just placed, so both change together (006 FR-014).
    if ns.Legend and ns.Legend.SetBagKinds then
        ns.Legend:SetBagKinds(ns.Layout.BlockKinds(sections))
    end

    f:SetSize(ns.Theme.WindowSize(layout.width, layout.height, tier, UI.MIN_WIDTH))
    local scale = layout.scale
    if f:GetScale() ~= scale then
        f:SetScale(scale)
        UI.RestorePosition()
    end
end

function UI:Refresh(_dirty)
    if not frame then
        return -- not built yet (Core builds it at login, T025)
    end
    -- No slot changes its place in combat or while a bag is being emptied (008 FR-024).
    if inCombat() or isEmptying() then
        UI.layoutPending = true
        UI:RefreshContents()
        return
    end
    local started = debugprofilestop and debugprofilestop() or nil
    layoutAll()
    UI.layoutPending = false
    ns.Inventory.OnLaidOut() -- this layout answers Inventory's held request too
    UI.UpdateFooter()
    if started then
        UI.lastRefreshMs = debugprofilestop() - started
    end
end

-- Runs at PLAYER_REGEN_ENABLED: apply a deferred show/hide, then a pending re-layout.
function UI.OnRegenEnabled()
    if pendingVisible ~= nil then
        setVisible(pendingVisible)
    end
    if pendingPosition then
        UI.RestorePosition()
    end
    if UI.layoutPending then
        UI:Refresh({})
    end
end
