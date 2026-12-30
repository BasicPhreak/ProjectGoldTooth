-- GoldTooth_GuildTithe/GuildTithe.lua
-- Adds the "Guild Tithe" section and pops up the deposit prompt at the Guild Bank.
-- Pay your taxes, hero.

local GT = _G.GoldTooth
if not GT then return end

local function GetTitheDB()
    local db = GT:GetDB()
    db.tithe = db.tithe or {
        percent = 10,
        pendingCopper = 0,
        trackVendor = true,
        trackAH = true,
        trackLoot = true,
        trackTrade = false,
    }
    return db.tithe
end

local popupFrame = nil
function GT:OpenGuildTithePopup()
    local t = GetTitheDB()
    if not popupFrame then
        popupFrame = GT.CreateWowWindow("GoldToothGuildTithePopup", 340, 155, "Guild Tithe Deposit")
        popupFrame.text = popupFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        popupFrame.text:SetPoint("TOP", popupFrame, "TOP", 0, -40)
        popupFrame.text:SetWidth(300)
        popupFrame.text:SetJustifyH("CENTER")

        local submitBtn = CreateFrame("Button", nil, popupFrame, "UIPanelButtonTemplate")
        submitBtn:SetSize(92, 24)
        submitBtn:SetPoint("BOTTOMLEFT", popupFrame, "BOTTOMLEFT", 18, 16)
        submitBtn:SetText("Submit")
        submitBtn:SetScript("OnClick", function()
            local amt = math.floor(tonumber(t.pendingCopper) or 0)
            if amt > 0 and DepositGuildBankMoney then
                if GT.SetPendingMoneySource then
                    GT:SetPendingMoneySource("Guild Tithe", -amt)
                end
                DepositGuildBankMoney(amt)
                GT:RecordStat("tithe", amt)
                t.pendingCopper = 0
                if GT.RefreshTitheUI then GT:RefreshTitheUI() end
                GT:ShowInfo("Deposited " .. GT:FormatCoinString(amt) .. " guild tithe.")
            end
            popupFrame:Hide()
        end)

        local optsBtn = CreateFrame("Button", nil, popupFrame, "UIPanelButtonTemplate")
        optsBtn:SetSize(92, 24)
        optsBtn:SetPoint("LEFT", submitBtn, "RIGHT", 14, 0)
        optsBtn:SetText("Options")
        optsBtn:SetScript("OnClick", function()
            popupFrame:Hide()
            if GT.ToggleMainFrame then GT:ToggleMainFrame() end
        end)

        local cancelBtn = CreateFrame("Button", nil, popupFrame, "UIPanelButtonTemplate")
        cancelBtn:SetSize(92, 24)
        cancelBtn:SetPoint("LEFT", optsBtn, "RIGHT", 14, 0)
        cancelBtn:SetText("Cancel")
        cancelBtn:SetScript("OnClick", function() popupFrame:Hide() end)
    end

    popupFrame.text:SetText("Pending Guild Tithe:\n\n" .. GT:FormatCoinString(t.pendingCopper or 0))
    popupFrame:Show()
end

local function BuildTitheSection(body)
    local t = GetTitheDB()

    local pctLbl = body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pctLbl:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -4)
    pctLbl:SetText("Tithe Percentage (%):")

    local pctBox = CreateFrame("EditBox", "GoldToothTithePercentBox", body, "InputBoxTemplate")
    pctBox:SetSize(56, 20)
    pctBox:SetPoint("LEFT", pctLbl, "RIGHT", 10, 0)
    pctBox:SetAutoFocus(false)
    pctBox:SetNumeric(true)
    pctBox:SetText(tostring(t.percent or 10))
    local function CommitPercent(self, normalizeText)
        local txt = self:GetText() or ""
        if txt == "" and not normalizeText then return end
        local v = math.max(0, math.min(100, math.floor(tonumber(txt) or 0)))
        t.percent = v
        if normalizeText then
            self:SetText(tostring(v))
        end
    end
    pctBox:SetScript("OnTextChanged", function(self) CommitPercent(self, false) end)
    pctBox:SetScript("OnEnterPressed", function(self) CommitPercent(self, true); self:ClearFocus() end)
    pctBox:SetScript("OnEditFocusLost", function(self) CommitPercent(self, true) end)
    body:SetScript("OnHide", function() CommitPercent(pctBox, true) end)

    local pendingLbl = body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pendingLbl:SetPoint("TOPLEFT", pctLbl, "BOTTOMLEFT", 0, -14)
    pendingLbl:SetText("Pending Tithe: " .. GT:FormatCoinString(t.pendingCopper or 0))
    body.PendingLbl = pendingLbl
    GT.TithePendingLabel = pendingLbl
    function GT:RefreshTitheUI()
        if self.TithePendingLabel then
            self.TithePendingLabel:SetText("Pending Tithe: " .. self:FormatCoinString((GetTitheDB().pendingCopper) or 0))
        end
    end

    local tradeChk = CreateFrame("CheckButton", nil, body, "UICheckButtonTemplate")
    tradeChk:SetPoint("TOPLEFT", pendingLbl, "BOTTOMLEFT", -4, -8)
    tradeChk:SetChecked(t.trackTrade and true or false)
    local tradeLbl = tradeChk:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tradeLbl:SetPoint("LEFT", tradeChk, "RIGHT", 2, 0)
    tradeLbl:SetText("Include Trade Income")
    tradeChk:SetScript("OnClick", function(self)
        t.trackTrade = self:GetChecked() and true or false
    end)

    local openPopupBtn = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
    openPopupBtn:SetSize(130, 22)
    openPopupBtn:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 2)
    openPopupBtn:SetText("Deposit Tithe")
    openPopupBtn:SetScript("OnClick", function() GT:OpenGuildTithePopup() end)
end

local lastMoney = 0
local inVendor, inAH, inTrade = false, false, false

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_MONEY")
f:RegisterEvent("MERCHANT_SHOW")
f:RegisterEvent("MERCHANT_CLOSED")
f:RegisterEvent("AUCTION_HOUSE_SHOW")
f:RegisterEvent("AUCTION_HOUSE_CLOSED")
f:RegisterEvent("TRADE_SHOW")
f:RegisterEvent("TRADE_CLOSED")
f:RegisterEvent("GUILDBANKFRAME_OPENED")

f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        lastMoney = GetMoney()
        GT:RegisterSection("tithe", {
            title = "Guild Tithe",
            height = 112,
            build = BuildTitheSection,
        })
    elseif event == "PLAYER_ENTERING_WORLD" then
        lastMoney = (GetMoney and GetMoney()) or 0
    elseif event == "MERCHANT_SHOW" then inVendor = true
    elseif event == "MERCHANT_CLOSED" then inVendor = false
    elseif event == "AUCTION_HOUSE_SHOW" then inAH = true
    elseif event == "AUCTION_HOUSE_CLOSED" then inAH = false
    elseif event == "TRADE_SHOW" then inTrade = true
    elseif event == "TRADE_CLOSED" then inTrade = false
    elseif event == "GUILDBANKFRAME_OPENED" then
        local t = GetTitheDB()
        if (t.pendingCopper or 0) > 0 then
            GT:OpenGuildTithePopup()
        end
    elseif event == "PLAYER_MONEY" then
        local current = GetMoney()
        local delta = current - lastMoney
        lastMoney = current
        if delta > 0 then
            local t = GetTitheDB()
            local eligible = (inVendor and t.trackVendor) or (inAH and t.trackAH) or (inTrade and t.trackTrade) or (not inVendor and not inAH and not inTrade and t.trackLoot)
            if eligible and (t.percent or 0) > 0 then
                t.pendingCopper = (t.pendingCopper or 0) + math.floor(delta * (t.percent / 100))
                if GT.RefreshTitheUI then GT:RefreshTitheUI() end
            end
        end
    end
end)
