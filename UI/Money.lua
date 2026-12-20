-- Footer money display (FR-015): a SmallMoneyFrameTemplate frame at the right end of the
-- BaggerFrame footer, refreshed through ns.UI:UpdateMoney (research R9). The wiring to
-- PLAYER_MONEY and OnShow is T038. Falls back to plain text when the template is missing.
-- UNVERIFIED IN GAME beyond: MoneyFrame_Update exists and the template can be created.
local _, ns = ...

-- Methods use the colon form of contracts/modules.md § ns.UI; self is unused.
-- luacheck: ignore 212/self

local UI = ns.UI or {}
ns.UI = UI

local Money = {}
ns.Money = Money

local moneyFrame -- SmallMoneyFrameTemplate frame, or nil when the fallback is used
local fallback   -- FontString used when the template is unavailable

local function copper()
    if type(GetMoney) == "function" then
        return GetMoney() or 0
    end
    return 0
end

-- Bottom right inside the border, centred in the footer's height like the free-slot counter (004).
local function place(region, parent)
    local metrics = ns.Theme.METRICS[ns.Skin.Tier()]
    region:ClearAllPoints()
    region:SetPoint("RIGHT", parent, "BOTTOMRIGHT", -(metrics.inset.right + metrics.margin),
        metrics.inset.bottom - metrics.footerHeight / 2)
end

-- Creates the display once; later calls are no-ops. Safe to call before BaggerFrame exists
-- (nothing happens until it does).
function Money.Init()
    if moneyFrame or fallback then
        return
    end
    local parent = _G.BaggerFrame
    if not parent then
        return
    end

    -- The global name is required by the template (it names its Gold/Silver/Copper children).
    local ok, created = pcall(CreateFrame, "Frame", "BaggerMoneyFrame", parent, "SmallMoneyFrameTemplate")
    if ok and created and type(MoneyFrame_Update) == "function" then
        moneyFrame = created
        place(moneyFrame, parent)
        if type(MoneyFrame_SetType) == "function" then
            pcall(MoneyFrame_SetType, moneyFrame, "PLAYER")
        end
    else
        -- On the content frame, which is above the border art.
        fallback = (UI.content or parent):CreateFontString(nil, "OVERLAY", ns.Skin.Font("readout"))
        place(fallback, parent)
    end
    UI:UpdateMoney()
end

-- Shows the current player money. Nil-safe: does nothing before Init.
function UI:UpdateMoney()
    if moneyFrame then
        MoneyFrame_Update(moneyFrame, copper())
    elseif fallback then
        local amount = copper()
        if type(GetCoinTextureString) == "function" then
            fallback:SetText(GetCoinTextureString(amount))
        else
            fallback:SetText(ns.MoneyText.Format(amount))
        end
    end
end
