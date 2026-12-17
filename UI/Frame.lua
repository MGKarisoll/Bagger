local _, ns = ...

-- The Bagger window shell: movable, clamped title-bar frame, content area and footer.
-- Show/Hide/Refresh live in T022, hooks in T023, position persistence in T024.
local UI = ns.UI or {}
ns.UI = UI

UI.WIDTH = 520
UI.HEIGHT = 420
UI.TITLE_HEIGHT = 24
UI.FOOTER_HEIGHT = 22
UI.PADDING = 8

local frame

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
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()

    -- Plain backdrop texture: avoids relying on the backdrop API of a given client build.
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(frame)
    bg:SetColorTexture(0.05, 0.05, 0.07, 0.92)

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", UI.PADDING, -6)
    title:SetText(ns.L.TITLE)
    frame.title = title

    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 2, 2)
    frame.closeButton = close

    -- Sections and item buttons are placed here by T022.
    local content = CreateFrame("Frame", nil, frame)
    content:SetPoint("TOPLEFT", frame, "TOPLEFT", UI.PADDING, -UI.TITLE_HEIGHT)
    content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -UI.PADDING, UI.FOOTER_HEIGHT)
    frame.content = content
    UI.content = content

    local footer = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    footer:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", UI.PADDING, 6)
    frame.footer = footer
    UI.footer = footer

    tinsert(UISpecialFrames, "BaggerFrame")

    UI.UpdateFooter()
    return frame
end

-- Free/total over general-purpose slots only (FR-005). Cheap: no frame work beyond SetText.
function UI.UpdateFooter()
    if not UI.footer then
        return
    end
    local free, total = ns.Inventory:FreeAndTotal()
    UI.footer:SetText(ns.L.FREE_SLOTS:format(free, total))
end
