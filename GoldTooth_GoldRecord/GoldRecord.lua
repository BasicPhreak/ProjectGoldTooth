-- GoldRecord.lua - tracks gold in and out for this character.
local ADDON_NAME, ns = ...

GoldTooth_GoldRecordDB = GoldTooth_GoldRecordDB or {
    entries = {},
    settings = {
        point = { "CENTER", "UIParent", "CENTER", 0, 0 },
        selectedPeriod = "day",
        showMiniFrame = false,
        miniPoint = { "CENTER", "UIParent", "CENTER", 0, -180 },
        dateSearchPoint = { "CENTER", "UIParent", "CENTER", 260, 0 },
    },
}

local function GetDB()
    GoldTooth_GoldRecordDB = GoldTooth_GoldRecordDB or {}
    GoldTooth_GoldRecordDB.entries = GoldTooth_GoldRecordDB.entries or {}
    GoldTooth_GoldRecordDB.settings = GoldTooth_GoldRecordDB.settings or {
        point = { "CENTER", "UIParent", "CENTER", 0, 0 },
        selectedPeriod = "day",
        showMiniFrame = false,
        miniPoint = { "CENTER", "UIParent", "CENTER", 0, -180 },
        dateSearchPoint = { "CENTER", "UIParent", "CENTER", 260, 0 },
    }
    return GoldTooth_GoldRecordDB
end

local function GetPlayerKey()
    local name = UnitName("player") or "Unknown"
    local realm = GetRealmName() or "Realm"
    return tostring(name) .. "-" .. tostring(realm)
end

local playerKey = GetPlayerKey()

local function FormatMoney(copper)
    local isNeg = copper < 0
    local absCopper = math.abs(copper)
    local g = math.floor(absCopper / 10000)
    local s = math.floor((absCopper % 10000) / 100)
    local c = absCopper % 100
    local str = string.format("%dg %02ds %02dc", g, s, c)
    if isNeg then return "|cffff5555-" .. str .. "|r"
    elseif copper > 0 then return "|cff55ff55+" .. str .. "|r"
    else return "|cffffffff" .. str .. "|r" end
end

local function FormatMoneyPlain(copper)
    local absCopper = math.abs(copper)
    return string.format("%dg %02ds %02dc", math.floor(absCopper / 10000), math.floor((absCopper % 10000) / 100), absCopper % 100)
end

local function FormatMoneyColored(copper, showSign)
    local absCopper = math.abs(copper)
    local prefix = ""
    if showSign then
        if copper > 0 then prefix = "|cff55ff55+|r"
        elseif copper < 0 then prefix = "|cffff5555-|r" end
    end
    return string.format("%s%d|cffffd100G|r %02d|cffc7c7cfS|r %02d|cffeda55fC|r", prefix, math.floor(absCopper / 10000), math.floor((absCopper % 10000) / 100), absCopper % 100)
end

local periods = {
    { key = "hour",  shortLabel = "Last Hour",  label = "Last Hour",     seconds = 3600 },
    { key = "day",   shortLabel = "Last 24h",   label = "Last 24 Hours", seconds = 86400 },
    { key = "week",  shortLabel = "Last 7d",    label = "Last 7 Days",   seconds = 86400 * 7 },
    { key = "month", shortLabel = "Last Month", label = "Last Month",    seconds = 86400 * 30 },
    { key = "all",   shortLabel = "All Time",   label = "All Time",      seconds = nil },
}

local function GetSelectedPeriodInfo()
    local selectedKey = GetDB().settings.selectedPeriod or "day"
    for _, info in ipairs(periods) do
        if info.key == selectedKey then return info end
    end
    return periods[2]
end

local activeContext = "Other"
local lastMoney = nil
local reportFrame, miniFrame, dateSearchFrame
local CreateMiniFrame, CreateHistoryFrame

local function RecordDelta(delta)
    if delta == 0 then return end
    local source = activeContext
    if source == "Merchant" then source = delta > 0 and "Vendor Sell" or "Vendor Buy"
    elseif source == "Mail" then source = delta > 0 and "Mail / AH Received" or "Mail Sent / Postage"
    elseif source == "Trade" then source = delta > 0 and "Trade Received" or "Trade Given"
    elseif source == "GuildBank" then source = delta > 0 and "Guild Bank Withdraw" or "Guild Bank Deposit"
    elseif source == "Other" then source = delta > 0 and "Loot / Quest / Misc" or "Misc Expense" end

    table.insert(GetDB().entries, { ts = time(), amount = delta, source = source, char = playerKey })
    if reportFrame and reportFrame:IsShown() then reportFrame:Refresh() end
    if miniFrame and miniFrame:IsShown() then miniFrame:Refresh() end
    if dateSearchFrame and dateSearchFrame:IsShown() then dateSearchFrame:Refresh() end
end

local tracker = CreateFrame("Frame")
for _, ev in ipairs({
    "PLAYER_LOGIN", "PLAYER_MONEY",
    "MERCHANT_SHOW", "MERCHANT_CLOSED",
    "MAIL_SHOW", "MAIL_CLOSED",
    "TRADE_SHOW", "TRADE_CLOSED",
    "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
    "GUILDBANKFRAME_OPENED", "GUILDBANKFRAME_CLOSED",
    "TRAINER_SHOW", "TRAINER_CLOSED",
    "TAXIMAP_OPENED", "TAXIMAP_CLOSED",
    "QUEST_TURNED_IN"
}) do tracker:RegisterEvent(ev) end

tracker:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        playerKey = GetPlayerKey()
        lastMoney = GetMoney() or 0
        if GetDB().settings.showMiniFrame then
            local mf = CreateMiniFrame()
            mf:Refresh()
            mf:Show()
        end
        return
    elseif event == "PLAYER_MONEY" then
        local current = GetMoney() or 0
        if lastMoney == nil then
            lastMoney = current
            return
        end
        local delta = current - lastMoney
        lastMoney = current
        if delta ~= 0 then RecordDelta(delta) end
        return
    end
    if event == "MERCHANT_SHOW" then activeContext = "Merchant"
    elseif event == "MERCHANT_CLOSED" then activeContext = "Other"
    elseif event == "MAIL_SHOW" then activeContext = "Mail"
    elseif event == "MAIL_CLOSED" then activeContext = "Other"
    elseif event == "TRADE_SHOW" then activeContext = "Trade"
    elseif event == "TRADE_CLOSED" then activeContext = "Other"
    elseif event == "AUCTION_HOUSE_SHOW" then activeContext = "Auction House"
    elseif event == "AUCTION_HOUSE_CLOSED" then activeContext = "Other"
    elseif event == "GUILDBANKFRAME_OPENED" then activeContext = "GuildBank"
    elseif event == "GUILDBANKFRAME_CLOSED" then activeContext = "Other"
    elseif event == "TRAINER_SHOW" then activeContext = "Trainer"
    elseif event == "TRAINER_CLOSED" then activeContext = "Other"
    elseif event == "TAXIMAP_OPENED" then activeContext = "Flight Path"
    elseif event == "TAXIMAP_CLOSED" then activeContext = "Other"
    elseif event == "QUEST_TURNED_IN" then
        activeContext = "Quest"
        if C_Timer and C_Timer.After then
            C_Timer.After(1.5, function() if activeContext == "Quest" then activeContext = "Other" end end)
        end
    end
end)

local function ComputeSummary(windowSeconds)
    local cutoff = windowSeconds and (time() - windowSeconds) or 0
    local income, expense = 0, 0
    local bySource = {}
    for _, e in ipairs(GetDB().entries) do
        if e.char == playerKey and e.ts >= cutoff then
            if e.amount > 0 then income = income + e.amount
            else expense = expense + math.abs(e.amount) end
            bySource[e.source] = (bySource[e.source] or 0) + e.amount
        end
    end
    return income, expense, income - expense, bySource
end

local function GetDaysInMonth(y, m)
    local maxDays = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
    if (y % 4 == 0 and y % 100 ~= 0) or (y % 400 == 0) then maxDays[2] = 29 end
    return maxDays[m] or 31
end

local function ComputeSummaryRange(startTs, endTs)
    local income, expense, count = 0, 0, 0
    local bySource = {}
    for _, e in ipairs(GetDB().entries) do
        if e.char == playerKey and e.ts >= startTs and e.ts <= endTs then
            count = count + 1
            if e.amount > 0 then income = income + e.amount
            else expense = expense + math.abs(e.amount) end
            bySource[e.source] = (bySource[e.source] or 0) + e.amount
        end
    end
    return income, expense, income - expense, bySource, count
end

CreateMiniFrame = function()
    if miniFrame then return miniFrame end
    local mf = CreateFrame("Frame", "GoldToothGoldRecordMiniFrame", UIParent, "BackdropTemplate")
    if not mf.SetBackdrop and BackdropTemplateMixin then
        Mixin(mf, BackdropTemplateMixin)
    end
    mf:SetSize(230, 72)
    mf:SetFrameStrata("HIGH")
    mf:SetMovable(true); mf:EnableMouse(true); mf:RegisterForDrag("LeftButton"); mf:SetClampedToScreen(true)
    mf:SetBackdrop({ bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    mf:SetBackdropColor(0.05, 0.05, 0.05, 1.0)
    mf:SetBackdropBorderColor(0.8, 0.65, 0.1, 0.8)
    local p = GetDB().settings.miniPoint
    mf:SetPoint(p[1] or "CENTER", UIParent, p[3] or "CENTER", p[4] or 0, p[5] or -180)
    local wasMiniDragged = false
    mf:SetScript("OnDragStart", function(self)
        wasMiniDragged = true
        self:StartMoving()
    end)
    mf:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local pt, _, rp, x, y = self:GetPoint()
        GetDB().settings.miniPoint = { pt, "UIParent", rp, x, y }
    end)
    mf:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" then
            if wasMiniDragged then
                wasMiniDragged = false
                return
            end
            if _G.GoldTooth_ToggleGoldRecord then
                _G.GoldTooth_ToggleGoldRecord()
            end
        end
    end)
    mf:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Gold Record", 1, 0.82, 0)
        GameTooltip:AddLine("Left-click: Open/close menu", 1, 1, 1)
        GameTooltip:AddLine("Left-drag: Move window", 0.85, 0.85, 0.85)
        GameTooltip:Show()
    end)
    mf:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    mf.titleText = mf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    mf.titleText:SetPoint("TOPLEFT", mf, "TOPLEFT", 10, -8)
    mf.netText = mf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    mf.netText:SetPoint("TOPLEFT", mf, "TOPLEFT", 10, -26)
    mf.ioText = mf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    mf.ioText:SetPoint("TOPLEFT", mf, "TOPLEFT", 10, -44)
    function mf:Refresh()
        local sel = GetSelectedPeriodInfo()
        local inc, exp, net = ComputeSummary(sel.seconds)
        self.titleText:SetText("|cffffd100Gold Record - " .. sel.label .. "|r")
        self.netText:SetText("Net: " .. FormatMoneyColored(net, true))
        self.ioText:SetText(string.format("|cff55ff55In:|r %s   |cffff5555Out:|r %s", FormatMoneyColored(inc, false), FormatMoneyColored(exp, false)))
    end
    mf:Hide(); miniFrame = mf
    return mf
end

CreateHistoryFrame = function()
    if dateSearchFrame then return dateSearchFrame end
    local f = CreateFrame("Frame", "GoldToothGoldRecordHistoryFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(440, 340); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
    f:SetToplevel(true)
    if f.Bg and f.Bg.SetAlpha then f.Bg:SetAlpha(1.0) end
    if GT and GT.RestoreWindowPosition then
        GT:RestoreWindowPosition("GoldToothGoldRecordHistoryFrame", f, "CENTER", "CENTER", 260, 0, GT.MainFrame)
    else
        local p = GetDB().settings.dateSearchPoint or { "CENTER", "UIParent", "CENTER", 260, 0 }
        f:SetPoint(p[1] or "CENTER", UIParent, p[3] or "CENTER", p[4] or 260, p[5] or 0)
    end
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local pt, _, rp, x, y = self:GetPoint()
        GetDB().settings.dateSearchPoint = { pt, "UIParent", rp, x, y }
        if GT and GT.SaveWindowPosition then GT:SaveWindowPosition("GoldToothGoldRecordHistoryFrame", self) end
    end)
    f:HookScript("OnHide", function(self)
        local pt, _, rp, x, y = self:GetPoint()
        GetDB().settings.dateSearchPoint = { pt, "UIParent", rp, x, y }
        if GT and GT.SaveWindowPosition then GT:SaveWindowPosition("GoldToothGoldRecordHistoryFrame", self) end
    end)
    f:HookScript("OnMouseDown", function(self) self:Raise() end)
    f:HookScript("OnShow", function(self)
        if GT and GT.RestoreWindowPosition then
            GT:RestoreWindowPosition("GoldToothGoldRecordHistoryFrame", self, "CENTER", "CENTER", 260, 0, GT.MainFrame)
        end
        self:Raise()
    end)
    f.TitleText:SetText("Gold Tooth - History Search")

    if UISpecialFrames then
        local exists = false
        for _, existing in ipairs(UISpecialFrames) do
            if existing == "GoldToothGoldRecordHistoryFrame" then exists = true; break end
        end
        if not exists then
            table.insert(UISpecialFrames, "GoldToothGoldRecordHistoryFrame")
        end
    end

    local selYear, selMonth, selDay = 2026, 12, 29

    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -34)
    hint:SetText("Select Date (2026-12-29 through 2027-12-31, active character only):")

    local lblM = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lblM:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -58); lblM:SetText("Month")
    local lblD = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lblD:SetPoint("TOPLEFT", f, "TOPLEFT", 118, -58); lblD:SetText("Date")
    local lblY = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lblY:SetPoint("TOPLEFT", f, "TOPLEFT", 220, -58); lblY:SetText("Year")

    local monthDD = CreateFrame("Frame", "GoldToothHistoryMonthDropDown", f, "UIDropDownMenuTemplate")
    monthDD:SetPoint("TOPLEFT", lblM, "BOTTOMLEFT", -16, -2)
    UIDropDownMenu_SetWidth(monthDD, 68)

    local dayDD = CreateFrame("Frame", "GoldToothHistoryDayDropDown", f, "UIDropDownMenuTemplate")
    dayDD:SetPoint("TOPLEFT", lblD, "BOTTOMLEFT", -16, -2)
    UIDropDownMenu_SetWidth(dayDD, 68)

    local yearDD = CreateFrame("Frame", "GoldToothHistoryYearDropDown", f, "UIDropDownMenuTemplate")
    yearDD:SetPoint("TOPLEFT", lblY, "BOTTOMLEFT", -16, -2)
    UIDropDownMenu_SetWidth(yearDD, 74)

    local function ClampDate()
        if selYear < 2026 then selYear = 2026 elseif selYear > 2027 then selYear = 2027 end
        if selMonth < 1 then selMonth = 1 elseif selMonth > 12 then selMonth = 12 end
        local maxD = GetDaysInMonth(selYear, selMonth)
        if selDay < 1 then selDay = 1 elseif selDay > maxD then selDay = maxD end
        if selYear == 2026 and (selMonth < 12 or (selMonth == 12 and selDay < 29)) then
            selMonth = 12
            selDay = 29
        end
    end

    local function UpdateDropdownLabels()
        UIDropDownMenu_SetText(monthDD, string.format("%02d", selMonth))
        UIDropDownMenu_SetText(dayDD, string.format("%02d", selDay))
        UIDropDownMenu_SetText(yearDD, tostring(selYear))
    end

    UIDropDownMenu_Initialize(monthDD, function(_, level)
        for m = 1, 12 do
            local info = UIDropDownMenu_CreateInfo()
            info.text = string.format("%02d", m)
            info.value = m
            info.checked = (m == selMonth)
            info.func = function(self)
                selMonth = self.value
                ClampDate()
                UpdateDropdownLabels()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    UIDropDownMenu_Initialize(dayDD, function(_, level)
        local maxD = GetDaysInMonth(selYear, selMonth)
        for d = 1, maxD do
            local info = UIDropDownMenu_CreateInfo()
            info.text = string.format("%02d", d)
            info.value = d
            info.checked = (d == selDay)
            info.func = function(self)
                selDay = self.value
                ClampDate()
                UpdateDropdownLabels()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    UIDropDownMenu_Initialize(yearDD, function(_, level)
        for _, y in ipairs({ 2026, 2027 }) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = tostring(y)
            info.value = y
            info.checked = (y == selYear)
            info.func = function(self)
                selYear = self.value
                ClampDate()
                UpdateDropdownLabels()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    UpdateDropdownLabels()

    local searchBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    searchBtn:SetSize(92, 22); searchBtn:SetPoint("LEFT", yearDD, "RIGHT", -6, 2); searchBtn:SetText("Search")

    local panel = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
    panel:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -110); panel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 14)

    f.summaryText = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.summaryText:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -10); f.summaryText:SetWidth(388); f.summaryText:SetJustifyH("LEFT")

    f.detailText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.detailText:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -44); f.detailText:SetWidth(388); f.detailText:SetJustifyH("LEFT"); f.detailText:SetJustifyV("TOP")

    function f:Refresh()
        ClampDate()
        UpdateDropdownLabels()

        local startTs = time({ year = selYear, month = selMonth, day = selDay, hour = 0, min = 0, sec = 0 })
        local endTs = time({ year = selYear, month = selMonth, day = selDay, hour = 23, min = 59, sec = 59 })
        local inc, exp, net, bySrc, count = ComputeSummaryRange(startTs, endTs)

        self.summaryText:SetText(string.format(
            "|cffffd100%04d-%02d-%02d|r (%d entries)\nIn: |cff55ff55+%s|r   Out: |cffff5555-%s|r   Net: %s",
            selYear, selMonth, selDay, count, FormatMoneyPlain(inc), FormatMoneyPlain(exp), FormatMoney(net)
        ))

        local sorted = {}
        for src, amt in pairs(bySrc) do table.insert(sorted, { src = src, amt = amt }) end
        table.sort(sorted, function(a, b) return math.abs(a.amt) > math.abs(b.amt) end)
        if #sorted == 0 then
            self.detailText:SetText("|cff888888No transactions recorded for this date.|r")
        else
            local lines = {}
            for i = 1, math.min(#sorted, 10) do
                table.insert(lines, sorted[i].src .. ": " .. FormatMoney(sorted[i].amt))
            end
            self.detailText:SetText(table.concat(lines, "\n"))
        end
    end

    searchBtn:SetScript("OnClick", function() f:Refresh() end)
    f:Hide()
    dateSearchFrame = f
    return f
end

local function CreateReportFrame()
    if reportFrame then return reportFrame end
    local f = CreateFrame("Frame", "GoldToothGoldRecordFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(460, 445); f:SetFrameStrata("DIALOG"); f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
    f:SetToplevel(true)
    if f.Bg and f.Bg.SetAlpha then f.Bg:SetAlpha(1.0) end
    if GT and GT.RestoreWindowPosition then
        GT:RestoreWindowPosition("GoldToothGoldRecordFrame", f, "CENTER", "CENTER", 0, 0, GT.MainFrame)
    else
        local p = GetDB().settings.point
        f:SetPoint(p[1] or "CENTER", UIParent, p[3] or "CENTER", p[4] or 0, p[5] or 0)
    end
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local pt, _, rp, x, y = self:GetPoint()
        GetDB().settings.point = { pt, "UIParent", rp, x, y }
        if GT and GT.SaveWindowPosition then GT:SaveWindowPosition("GoldToothGoldRecordFrame", self) end
    end)
    f:HookScript("OnHide", function(self)
        self:StopMovingOrSizing()
        local pt, _, rp, x, y = self:GetPoint()
        GetDB().settings.point = { pt, "UIParent", rp, x, y }
        if GT and GT.SaveWindowPosition then GT:SaveWindowPosition("GoldToothGoldRecordFrame", self) end
    end)
    f:HookScript("OnMouseDown", function(self) self:Raise() end)
    f:HookScript("OnShow", function(self)
        if GT and GT.RestoreWindowPosition then
            GT:RestoreWindowPosition("GoldToothGoldRecordFrame", self, "CENTER", "CENTER", 0, 0, GT.MainFrame)
        end
        self:Raise()
    end)
    f.TitleText:SetText("Gold Tooth - Gold Record")

    if UISpecialFrames then
        local exists = false
        for _, name in ipairs(UISpecialFrames) do
            if name == "GoldToothGoldRecordFrame" then exists = true; break end
        end
        if not exists then
            table.insert(UISpecialFrames, "GoldToothGoldRecordFrame")
        end
    end

    -- make sure the X button still closes cleanly after combat
    local closeBtn = f.CloseButton or _G["GoldToothGoldRecordFrameCloseButton"]
    if closeBtn then
        closeBtn:SetFrameLevel((f:GetFrameLevel() or 1) + 10)
        closeBtn:SetScript("OnClick", function()
            f:StopMovingOrSizing()
            f:Hide()
        end)
    end

    -- stop dragging if combat starts
    f:RegisterEvent("PLAYER_REGEN_DISABLED")
    f:SetScript("OnEvent", function(self, event)
        if event == "PLAYER_REGEN_DISABLED" then
            self:StopMovingOrSizing()
        end
    end)

    local miniBtn = CreateFrame("CheckButton", "GoldToothGoldRecordShowMiniCheck", f, "UICheckButtonTemplate")
    miniBtn:SetSize(24, 24)
    miniBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -30)
    miniBtn:SetFrameLevel((f:GetFrameLevel() or 1) + 10)
    miniBtn:SetChecked(GetDB().settings.showMiniFrame and true or false)
    local miniLabel = miniBtn.Text or _G[miniBtn:GetName() .. "Text"] or miniBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    miniLabel:ClearAllPoints()
    miniLabel:SetPoint("LEFT", miniBtn, "RIGHT", 4, 0)
    miniLabel:SetText("Show Mini Window")
    miniBtn:SetScript("OnClick", function(self)
        local en = self:GetChecked() and true or false
        GetDB().settings.showMiniFrame = en
        local mf = CreateMiniFrame()
        if en then mf:Refresh(); mf:Show() else mf:Hide() end
    end)

    local histBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    histBtn:SetSize(84, 22); histBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -112, -34); histBtn:SetText("History")
    histBtn:SetScript("OnClick", function()
        if _G.GoldTooth_ToggleHistory then _G.GoldTooth_ToggleHistory() end
    end)

    local clearBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    clearBtn:SetSize(90, 22); clearBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -34); clearBtn:SetText("Clear Log")
    local holdStart, clearedThisHold = nil, false
    local function CancelClearHold() holdStart, clearedThisHold = nil, false; clearBtn:SetText("Clear Log"); clearBtn:SetScript("OnUpdate", nil) end
    clearBtn:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" and IsShiftKeyDown() then
            holdStart = GetTime(); clearedThisHold = false
            self:SetScript("OnUpdate", function(btn)
                if not holdStart or not IsShiftKeyDown() or not IsMouseButtonDown("LeftButton") then CancelClearHold(); return end
                local elapsed = GetTime() - holdStart
                btn:SetText(string.format("Hold %.1fs", math.max(0, 5.0 - elapsed)))
                if elapsed >= 5.0 and not clearedThisHold then
                    clearedThisHold = true; GetDB().entries = {}; f:Refresh()
                    print("|cffffd100GoldTooth Gold Record:|r Transaction log cleared."); CancelClearHold()
                end
            end)
        elseif button == "LeftButton" then
            print("|cffffd100GoldTooth Gold Record:|r Hold Shift + Left Mouse Button for 5 seconds to clear the log.")
        end
    end)
    clearBtn:SetScript("OnMouseUp", CancelClearHold)
    clearBtn:SetScript("OnLeave", CancelClearHold)

    f.rows = {}
    local headerY = -66
    local cols = { {20, "Period"}, {125, "Income"}, {235, "Expenses"}, {345, "Net"} }
    for _, c in ipairs(cols) do
        local h = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h:SetPoint("TOPLEFT", f, "TOPLEFT", c[1], headerY); h:SetText("|cffffd100" .. c[2] .. "|r")
    end
    for i, info in ipairs(periods) do
        local y = headerY - 18 - ((i - 1) * 22)
        local lbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); lbl:SetPoint("TOPLEFT", f, "TOPLEFT", 20, y); lbl:SetText(info.label)
        local inc = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); inc:SetPoint("TOPLEFT", f, "TOPLEFT", 125, y)
        local exp = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); exp:SetPoint("TOPLEFT", f, "TOPLEFT", 235, y)
        local net = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); net:SetPoint("TOPLEFT", f, "TOPLEFT", 345, y)
        f.rows[i] = { info = info, inc = inc, exp = exp, net = net }
    end

    f.periodButtons = {}
    for i, info in ipairs(periods) do
        local btn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        btn:SetSize(82, 22); btn:SetPoint("TOPLEFT", f, "TOPLEFT", 16 + ((i - 1) * 86), -208); btn:SetText(info.shortLabel)
        btn:SetScript("OnClick", function() GetDB().settings.selectedPeriod = info.key; f:Refresh() end)
        f.periodButtons[i] = { btn = btn, info = info }
    end

    local panel = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
    panel:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -236); panel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 14)
    f.bdHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal"); f.bdHeader:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -8)
    f.bdSummary = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.bdSummary:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -26); f.bdSummary:SetWidth(408); f.bdSummary:SetJustifyH("LEFT")
    f.bdText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.bdText:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -46); f.bdText:SetWidth(408); f.bdText:SetJustifyH("LEFT"); f.bdText:SetJustifyV("TOP")

    function f:Refresh()
        for _, row in ipairs(self.rows) do
            local inc, exp, net = ComputeSummary(row.info.seconds)
            row.inc:SetText("|cff55ff55+" .. FormatMoneyPlain(inc) .. "|r")
            row.exp:SetText("|cffff5555-" .. FormatMoneyPlain(exp) .. "|r")
            row.net:SetText(FormatMoney(net))
        end
        local sel = GetSelectedPeriodInfo()
        for _, e in ipairs(self.periodButtons) do
            if e.info.key == sel.key then e.btn:Disable() else e.btn:Enable() end
        end
        local sInc, sExp, sNet, bySrc = ComputeSummary(sel.seconds)
        self.bdHeader:SetText("Selected Period: " .. sel.label)
        self.bdSummary:SetText(string.format("Income: |cff55ff55+%s|r   Expenses: |cffff5555-%s|r   Net: %s", FormatMoneyPlain(sInc), FormatMoneyPlain(sExp), FormatMoney(sNet)))
        local sorted = {}
        for src, amt in pairs(bySrc) do table.insert(sorted, { src = src, amt = amt }) end
        table.sort(sorted, function(a, b) return math.abs(a.amt) > math.abs(b.amt) end)
        if #sorted == 0 then self.bdText:SetText("|cff888888No transactions recorded for this period.|r")
        else
            local lines = {}
            for i = 1, math.min(#sorted, 8) do table.insert(lines, sorted[i].src .. ": " .. FormatMoney(sorted[i].amt)) end
            self.bdText:SetText(table.concat(lines, "\n"))
        end
        if miniFrame and miniFrame:IsShown() then miniFrame:Refresh() end
    end

    f:Hide(); reportFrame = f
    return f
end

local function ToggleReport()
    local f = CreateReportFrame()
    if f:IsShown() then f:Hide() else f:Refresh(); f:Show() end
end

local function ToggleHistory()
    local f = CreateHistoryFrame()
    if f:IsShown() then f:Hide() else f:Refresh(); f:Show() end
end

ns.ToggleGoldRecord = ToggleReport
ns.ToggleHistory = ToggleHistory
_G.GoldTooth_ToggleGoldRecord = ToggleReport
_G.GoldTooth_ToggleHistory = ToggleHistory
