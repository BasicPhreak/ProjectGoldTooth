-- GuildTithe.lua - tracks what you owe the guild bank and pops up when you open it.

local GT = _G.GoldTooth
if not GT then return end

local INCOME_SOURCES = {
    { key = "loot",   label = "Loot / Quest / Misc" },
    { key = "vendor", label = "Vendor Sales" },
    { key = "ah",     label = "Auction House" },
    { key = "mail",   label = "Mail Received" },
    { key = "trade",  label = "Player Trade" },
}

local function GetTitheDB()
    local db = GT:GetDB()
    db.tithe = db.tithe or {}
    local t = db.tithe
    if t.percent == nil then t.percent = 10 end
    if t.pendingCopper == nil then t.pendingCopper = 0 end
    if t.lockAll == nil then t.lockAll = true end
    if t.masterPercent == nil then t.masterPercent = t.percent or 10 end
    if t.sourcePercents == nil then
        t.sourcePercents = {
            loot   = t.masterPercent,
            vendor = t.masterPercent,
            ah     = t.masterPercent,
            mail   = t.masterPercent,
            trade  = t.masterPercent,
        }
    else
        for _, src in ipairs(INCOME_SOURCES) do
            if t.sourcePercents[src.key] == nil then
                t.sourcePercents[src.key] = t.masterPercent
            end
        end
    end
    -- keep old flags in sync just in case
    t.trackLoot   = (t.sourcePercents.loot or 0) > 0
    t.trackVendor = (t.sourcePercents.vendor or 0) > 0
    t.trackAH     = (t.sourcePercents.ah or 0) > 0
    t.trackTrade  = (t.sourcePercents.trade or 0) > 0
    return t
end

local function ClampPct(val)
    return math.max(0, math.min(100, math.floor((tonumber(val) or 0) + 0.5)))
end

local function GetEffectivePercent(sourceKey)
    local t = GetTitheDB()
    if t.lockAll then
        return math.max(0, math.min(100, tonumber(t.masterPercent) or 0))
    end
    return math.max(0, math.min(100, tonumber(t.sourcePercents[sourceKey]) or 0))
end

local popupFrame = nil
local optionsFrame = nil
local titheBodyRef = nil

function GT:RefreshTitheUI()
    local t = GetTitheDB()
    local pendingStr = GT:FormatCoinString(t.pendingCopper or 0)
    if titheBodyRef and titheBodyRef.PendingLbl then
        titheBodyRef.PendingLbl:SetText("Pending Tithe: " .. pendingStr)
    end
    if titheBodyRef and titheBodyRef.PctBox and not titheBodyRef.PctBox:HasFocus() then
        titheBodyRef.PctBox:SetText(tostring(t.masterPercent or t.percent or 0))
    end
    if popupFrame and popupFrame.text and popupFrame:IsShown() then
        popupFrame.text:SetText("Pending Guild Tithe:\n\n" .. pendingStr)
    end
end

local function CreateSlider(name, parent, width, labelText, onValueChanged)
    local slider = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
    slider:SetWidth(width)
    slider:SetMinMaxValues(0, 100)
    slider:SetValueStep(1)
    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end

    local low = _G[name .. "Low"]
    local high = _G[name .. "High"]
    local txt = _G[name .. "Text"]
    if low then low:SetText("0%") end
    if high then high:SetText("100%") end
    if txt then txt:SetText(labelText) end

    slider:SetScript("OnValueChanged", function(self, value)
        local rounded = math.floor(value + 0.5)
        if onValueChanged then
            onValueChanged(self, rounded)
        end
    end)
    return slider
end

function GT:OpenTitheOptionsWindow()
    local t = GetTitheDB()
    if not optionsFrame then
        optionsFrame = GT.CreateWowWindow("GoldToothTitheOptionsFrame", 370, 462, "Deposit Tithe Options", "CENTER", "CENTER", 0, 0)
        optionsFrame:SetFrameStrata("DIALOG")
        optionsFrame:SetToplevel(true)
        optionsFrame:SetFrameLevel(math.max(100, (optionsFrame:GetFrameLevel() or 0) + 50))
        optionsFrame:HookScript("OnMouseDown", function(self) self:Raise() end)
        optionsFrame:HookScript("OnShow", function(self)
            self:SetFrameStrata("DIALOG")
            self:SetFrameLevel(math.max(100, (GT.MainFrame and GT.MainFrame:GetFrameLevel() or 0) + 50))
            self:Raise()
        end)
        optionsFrame.sourceSliders = {}

        local desc = optionsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        desc:SetPoint("TOPLEFT", optionsFrame, "TOPLEFT", 18, -32)
        desc:SetPoint("TOPRIGHT", optionsFrame, "TOPRIGHT", -18, -32)
        desc:SetJustifyH("LEFT")
        desc:SetText("Set what percentage of each income type is queued for Guild Tithe deposit (0% - 100%).")

        -- master slider box
        local masterPanel = GT.CreateBackdropFrame("GoldToothTitheMasterPanel", optionsFrame)
        masterPanel:EnableMouse(true)
        masterPanel:SetScript("OnMouseDown", function() optionsFrame:Raise() end)
        masterPanel:SetPoint("TOPLEFT", optionsFrame, "TOPLEFT", 16, -62)
        masterPanel:SetPoint("TOPRIGHT", optionsFrame, "TOPRIGHT", -16, -62)
        masterPanel:SetHeight(82)
        if masterPanel.SetBackdrop then
            masterPanel:SetBackdrop({
                bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 16, edgeSize = 14,
                insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            masterPanel:SetBackdropColor(0.10, 0.08, 0.05, 1.0)
            masterPanel:SetBackdropBorderColor(0.85, 0.68, 0.25, 0.95)
        end

        local lockChk = CreateFrame("CheckButton", "GoldToothTitheLockAllCheck", masterPanel, "UICheckButtonTemplate")
        lockChk:SetSize(24, 24)
        lockChk:SetPoint("TOPLEFT", masterPanel, "TOPLEFT", 8, -8)
        local lockText = lockChk.Text or _G[lockChk:GetName() .. "Text"]
        if lockText then
            lockText:SetText("Lock All Sliders to Master")
        end

        local masterValLbl = masterPanel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        masterValLbl:SetPoint("TOP", masterPanel, "TOP", 0, -61)

        local masterSlider
        local function UpdateSliderStates()
            local dbT = GetTitheDB()
            local locked = dbT.lockAll and true or false
            local mVal = ClampPct(dbT.masterPercent)

            lockChk:SetChecked(locked)
            masterValLbl:SetText(string.format("%d%%", mVal))
            if masterSlider:GetValue() ~= mVal then
                masterSlider:SetValue(mVal)
            end

            for _, entry in ipairs(optionsFrame.sourceSliders) do
                local sVal = locked and mVal or ClampPct(dbT.sourcePercents[entry.key])
                if entry.slider:GetValue() ~= sVal then
                    entry.slider:SetValue(sVal)
                end
                entry.valText:SetText(string.format("%d%%", sVal))
                if locked then
                    entry.slider:Disable()
                    entry.slider:SetAlpha(0.55)
                    entry.valText:SetTextColor(0.65, 0.65, 0.65, 1)
                else
                    entry.slider:Enable()
                    entry.slider:SetAlpha(1.0)
                    entry.valText:SetTextColor(1, 0.82, 0, 1)
                end
            end
        end

        masterSlider = CreateSlider("GoldToothTitheMasterSlider", masterPanel, 300, "Master Tithe %", function(_, rounded)
            local dbT = GetTitheDB()
            dbT.masterPercent = rounded
            dbT.percent = rounded
            masterValLbl:SetText(string.format("%d%%", rounded))
            if dbT.lockAll then
                for _, src in ipairs(INCOME_SOURCES) do
                    dbT.sourcePercents[src.key] = rounded
                end
                for _, entry in ipairs(optionsFrame.sourceSliders) do
                    if entry.slider:GetValue() ~= rounded then
                        entry.slider:SetValue(rounded)
                    end
                    entry.valText:SetText(string.format("%d%%", rounded))
                end
            end
            GT:RefreshTitheUI()
        end)
        masterSlider:SetPoint("TOP", masterPanel, "TOP", 0, -44)

        lockChk:SetScript("OnClick", function(self)
            local dbT = GetTitheDB()
            dbT.lockAll = self:GetChecked() and true or false
            if dbT.lockAll then
                local mVal = ClampPct(dbT.masterPercent)
                for _, src in ipairs(INCOME_SOURCES) do
                    dbT.sourcePercents[src.key] = mVal
                end
            end
            UpdateSliderStates()
            GT:RefreshTitheUI()
        end)

        -- per-source sliders
        local y = -166
        for i, src in ipairs(INCOME_SOURCES) do
            local rowLbl = optionsFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            rowLbl:SetPoint("TOPLEFT", optionsFrame, "TOPLEFT", 20, y)
            rowLbl:SetText(src.label)

            local valText = optionsFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            valText:SetPoint("TOP", optionsFrame, "TOP", 0, y - 32)
            valText:SetText("10%")

            local sName = "GoldToothTitheSourceSlider_" .. src.key
            local s = CreateSlider(sName, optionsFrame, 326, "", function(_, rounded)
                local dbT = GetTitheDB()
                if not dbT.lockAll then
                    dbT.sourcePercents[src.key] = rounded
                    dbT.trackLoot   = (dbT.sourcePercents.loot or 0) > 0
                    dbT.trackVendor = (dbT.sourcePercents.vendor or 0) > 0
                    dbT.trackAH     = (dbT.sourcePercents.ah or 0) > 0
                    dbT.trackTrade  = (dbT.sourcePercents.trade or 0) > 0
                    valText:SetText(string.format("%d%%", rounded))
                    GT:RefreshTitheUI()
                end
            end)
            s:SetPoint("TOPLEFT", optionsFrame, "TOPLEFT", 22, y - 16)

            table.insert(optionsFrame.sourceSliders, { key = src.key, slider = s, valText = valText })
            y = y - 49
        end

        local closeBtn = CreateFrame("Button", nil, optionsFrame, "UIPanelButtonTemplate")
        closeBtn:SetSize(100, 24)
        closeBtn:SetPoint("BOTTOMRIGHT", optionsFrame, "BOTTOMRIGHT", -16, 14)
        closeBtn:SetText("Done")
        closeBtn:SetScript("OnClick", function() optionsFrame:Hide() end)

        optionsFrame.UpdateSliderStates = UpdateSliderStates
    end

    GT:RestoreWindowPosition("GoldToothTitheOptionsFrame", optionsFrame, "CENTER", "CENTER", 0, 0, GT.MainFrame)
    optionsFrame.UpdateSliderStates()
    optionsFrame:SetFrameStrata("DIALOG")
    optionsFrame:SetFrameLevel(math.max(100, (GT.MainFrame and GT.MainFrame:GetFrameLevel() or 0) + 50))
    optionsFrame:Show()
    optionsFrame:Raise()
end

function GT:ToggleTitheOptionsWindow()
    if optionsFrame and optionsFrame:IsShown() then
        optionsFrame:Hide()
    else
        GT:OpenTitheOptionsWindow()
    end
end

function GT:OpenGuildTithePopup()
    local t = GetTitheDB()
    if not popupFrame then
        popupFrame = GT.CreateWowWindow("GoldToothGuildTithePopup", 340, 155, "Guild Tithe Deposit", "CENTER", "CENTER", 0, 0)
        popupFrame:SetFrameStrata("DIALOG")
        popupFrame:SetToplevel(true)
        popupFrame:SetFrameLevel(math.max(120, (popupFrame:GetFrameLevel() or 0) + 60))
        popupFrame:HookScript("OnMouseDown", function(self) self:Raise() end)
        popupFrame:HookScript("OnShow", function(self)
            self:SetFrameStrata("DIALOG")
            self:SetFrameLevel(math.max(120, (GT.MainFrame and GT.MainFrame:GetFrameLevel() or 0) + 60))
            self:Raise()
        end)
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
                DepositGuildBankMoney(amt)
                GT:RecordStat("tithe", amt)
                t.pendingCopper = 0
                GT:RefreshTitheUI()
                GT:ShowInfo("Deposited " .. GT:FormatCoinString(amt) .. " guild tithe.")
            end
            popupFrame:Hide()
        end)

        local optsBtn = CreateFrame("Button", nil, popupFrame, "UIPanelButtonTemplate")
        optsBtn:SetSize(92, 24)
        optsBtn:SetPoint("LEFT", submitBtn, "RIGHT", 14, 0)
        optsBtn:SetText("Options")
        optsBtn:SetScript("OnClick", function()
            GT:ToggleTitheOptionsWindow()
        end)

        local cancelBtn = CreateFrame("Button", nil, popupFrame, "UIPanelButtonTemplate")
        cancelBtn:SetSize(92, 24)
        cancelBtn:SetPoint("LEFT", optsBtn, "RIGHT", 14, 0)
        cancelBtn:SetText("Cancel")
        cancelBtn:SetScript("OnClick", function() popupFrame:Hide() end)
    end

    GT:RestoreWindowPosition("GoldToothGuildTithePopup", popupFrame, "CENTER", "CENTER", 0, 0)
    popupFrame.text:SetText("Pending Guild Tithe:\n\n" .. GT:FormatCoinString(t.pendingCopper or 0))
    popupFrame:SetFrameStrata("DIALOG")
    popupFrame:SetFrameLevel(math.max(120, (GT.MainFrame and GT.MainFrame:GetFrameLevel() or 0) + 60))
    popupFrame:Show()
    popupFrame:Raise()
end

local function BuildTitheSection(body)
    local t = GetTitheDB()
    titheBodyRef = body

    local pctLbl = body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pctLbl:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -4)
    pctLbl:SetText("Master Tithe (%):")

    local pctBox = CreateFrame("EditBox", "GoldToothTithePercentBox", body, "InputBoxTemplate")
    pctBox:SetSize(56, 20)
    pctBox:SetPoint("LEFT", pctLbl, "RIGHT", 10, 0)
    pctBox:SetAutoFocus(false)
    pctBox:SetNumeric(true)
    pctBox:SetText(tostring(t.masterPercent or t.percent or 10))
    pctBox:SetScript("OnTextChanged", function(self)
        local v = math.max(0, math.min(100, tonumber(self:GetText()) or 0))
        t.percent = v
        t.masterPercent = v
        if t.lockAll then
            for _, src in ipairs(INCOME_SOURCES) do
                t.sourcePercents[src.key] = v
            end
        end
        if optionsFrame and optionsFrame:IsShown() and optionsFrame.UpdateSliderStates then
            optionsFrame.UpdateSliderStates()
        end
    end)
    body.PctBox = pctBox

    local optsBtn = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
    optsBtn:SetSize(90, 22)
    optsBtn:SetPoint("LEFT", pctBox, "RIGHT", 12, 0)
    optsBtn:SetText("Options")
    optsBtn:SetScript("OnClick", function() GT:ToggleTitheOptionsWindow() end)

    local pendingLbl = body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    pendingLbl:SetPoint("TOPLEFT", pctLbl, "BOTTOMLEFT", 0, -14)
    pendingLbl:SetText("Pending Tithe: " .. GT:FormatCoinString(t.pendingCopper or 0))
    body.PendingLbl = pendingLbl

    local openPopupBtn = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
    openPopupBtn:SetSize(130, 22)
    openPopupBtn:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 2)
    openPopupBtn:SetText("Deposit Tithe")
    openPopupBtn:SetScript("OnClick", function() GT:OpenGuildTithePopup() end)
end

local lastMoney = nil
local inVendor, inAH, inTrade, inMail = false, false, false, false

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("PLAYER_MONEY")
f:RegisterEvent("MERCHANT_SHOW")
f:RegisterEvent("MERCHANT_CLOSED")
f:RegisterEvent("AUCTION_HOUSE_SHOW")
f:RegisterEvent("AUCTION_HOUSE_CLOSED")
f:RegisterEvent("TRADE_SHOW")
f:RegisterEvent("TRADE_CLOSED")
f:RegisterEvent("MAIL_SHOW")
f:RegisterEvent("MAIL_CLOSED")
f:RegisterEvent("GUILDBANKFRAME_OPENED")
if Enum and Enum.PlayerInteractionType then
    f:RegisterEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW")
end

local lastBankOpen = 0
local guildBankHooked = false
local function HandleGuildBankOpened()
    local now = GetTime and GetTime() or 0
    if now - lastBankOpen < 0.5 then return end
    lastBankOpen = now
    local t = GetTitheDB()
    if (t.pendingCopper or 0) > 0 then
        GT:OpenGuildTithePopup()
    end
end

local function TryHookGuildBankFrame()
    if guildBankHooked then return end
    if _G.GuildBankFrame and _G.GuildBankFrame.HookScript then
        _G.GuildBankFrame:HookScript("OnShow", HandleGuildBankOpened)
        guildBankHooked = true
    end
end

f:SetScript("OnEvent", function(_, event, arg1)
    if event == "PLAYER_LOGIN" then
        lastMoney = GetMoney() or 0
        GT:RegisterSection("tithe", {
            title = "Guild Tithe",
            height = 118,
            build = BuildTitheSection,
        })
        TryHookGuildBankFrame()
    elseif event == "MERCHANT_SHOW" then inVendor = true
    elseif event == "MERCHANT_CLOSED" then inVendor = false
    elseif event == "AUCTION_HOUSE_SHOW" then inAH = true
    elseif event == "AUCTION_HOUSE_CLOSED" then inAH = false
    elseif event == "TRADE_SHOW" then inTrade = true
    elseif event == "TRADE_CLOSED" then inTrade = false
    elseif event == "MAIL_SHOW" then inMail = true
    elseif event == "MAIL_CLOSED" then inMail = false
    elseif event == "GUILDBANKFRAME_OPENED" then
        TryHookGuildBankFrame()
        HandleGuildBankOpened()
    elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then
        if Enum and Enum.PlayerInteractionType and arg1 == Enum.PlayerInteractionType.GuildBanker then
            TryHookGuildBankFrame()
            HandleGuildBankOpened()
        end
    elseif event == "PLAYER_MONEY" then
        local current = GetMoney() or 0
        if lastMoney == nil then
            lastMoney = current
            return
        end
        local delta = current - lastMoney
        lastMoney = current
        if delta > 0 then
            local srcKey = "loot"
            if inVendor then srcKey = "vendor"
            elseif inAH then srcKey = "ah"
            elseif inMail then srcKey = "mail"
            elseif inTrade then srcKey = "trade" end

            local pct = GetEffectivePercent(srcKey)
            if pct > 0 then
                local add = math.floor(delta * (pct / 100))
                if add > 0 then
                    local t = GetTitheDB()
                    t.pendingCopper = (t.pendingCopper or 0) + add
                    GT:RefreshTitheUI()
                end
            end
        end
    end
end)
