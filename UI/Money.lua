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

local INSET = 8 -- from the right edge of BaggerFrame
local BOTTOM = 6 -- same baseline as the free-slot text

local moneyFrame -- SmallMoneyFrameTemplate frame, or nil when the fallback is used
local fallback   -- FontString used when the template is unavailable

local function copper()
    if type(GetMoney) == "function" then
        return GetMoney() or 0
    end
    return 0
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
        moneyFrame:ClearAllPoints()
        moneyFrame:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -INSET, BOTTOM)
        if type(MoneyFrame_SetType) == "function" then
            pcall(MoneyFrame_SetType, moneyFrame, "PLAYER")
        end
    else
        fallback = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fallback:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -INSET, BOTTOM)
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
