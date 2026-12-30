local ADDON_NAME, ns = ...
local moduleName = "GoldRecord"

-- SavedVariables (account-wide table, filtered to whoever you're logged in on)
GoldTooth_GoldRecordDB = GoldTooth_GoldRecordDB or {
    entries = {}, -- { ts = epoch, amount = copper (+/-), source = string, char = "Name-Realm" }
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
    GoldTooth_GoldRecordDB.settings.selectedPeriod = GoldTooth_GoldRecordDB.settings.selectedPeriod or "day"
    GoldTooth_GoldRecordDB.settings.showMiniFrame = GoldTooth_GoldRecordDB.settings.showMiniFrame and true or false
    GoldTooth_GoldRecordDB.settings.miniPoint = GoldTooth_GoldRecordDB.settings.miniPoint or { "CENTER", "UIParent", "CENTER", 0, -180 }
    GoldTooth_GoldRecordDB.settings.dateSearchPoint = GoldTooth_GoldRecordDB.settings.dateSearchPoint or { "CENTER", "UIParent", "CENTER", 260, 0 }
    return GoldTooth_GoldRecordDB
end

local function SafeTrim(str)
    if type(str) ~= "string" then return "" end
    return str:match("^%s*(.-)%s*$") or ""
end

local function GetPlayerKey()
    local name = UnitName and UnitName("player") or "Unknown"
    local realm = GetRealmName and GetRealmName() or "Realm"
    return tostring(name) .. "-" .. tostring(realm)
end
local playerKey = GetPlayerKey()

-- Turns raw copper into something a human can actually read
local function FormatMoney(copper)
    local isNeg = copper < 0
    local absCopper = math.abs(copper)
    local g = math.floor(absCopper / 10000)
    local s = math.floor((absCopper % 10000) / 100)
    local c = absCopper % 100
    local str = string.format("%dg %02ds %02dc", g, s, c)
    if isNeg then
        return "|cffff5555-" .. str .. "|r"
    elseif copper > 0 then
        return "|cff55ff55+" .. str .. "|r"
    else
        return "|cffffffff" .. str .. "|r"
    end
end

local function FormatMoneyPlain(copper)
    local absCopper = math.abs(copper)
    local g = math.floor(absCopper / 10000)
    local s = math.floor((absCopper % 10000) / 100)
    local c = absCopper % 100
    return string.format("%dg %02ds %02dc", g, s, c)
end

local function FormatMoneyColored(copper, showSign)
    local absCopper = math.abs(copper)
    local g = math.floor(absCopper / 10000)
    local s = math.floor((absCopper % 10000) / 100)
    local c = absCopper % 100
    local prefix = ""
    if showSign then
        if copper > 0 then
            prefix = "|cff55ff55+|r"
        elseif copper < 0 then
            prefix = "|cffff5555-|r"
        end
    end
    return string.format("%s%d|cffffd100G|r %02d|cffc7c7cfS|r %02d|cffeda55fC|r", prefix, g, s, c)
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
        if info.key == selectedKey then
            return info
        end
    end
    return periods[2] or periods[1]
end

-- ============================================================
-- Best-guess tagging for where your gold actually went
-- ============================================================
local activeContext = "Other"

local function SetContext(ctx)
    activeContext = ctx
end

local lastMoney = 0
local reportFrame = nil
local miniFrame = nil
local dateSearchFrame = nil
local CreateMiniFrame

local function RecordDelta(delta, sourceOverride)
    if delta == 0 then return end
    local db = GetDB()

    -- If Core already claimed this gold movement, use its label
    local GT = _G.GoldTooth
    local tagged = nil
    if not sourceOverride and GT and type(GT.ConsumePendingMoneySource) == "function" then
        tagged = GT:ConsumePendingMoneySource(delta)
    end

    local source = sourceOverride or tagged or activeContext

    -- Give generic events slightly more useful names
    if source == "Merchant" then
        source = delta > 0 and "Vendor Sell" or "Vendor Buy"
    elseif source == "Mail" then
        source = delta > 0 and "Mail / AH Received" or "Mail Sent / Postage"
    elseif source == "Trade" then
        source = delta > 0 and "Trade Received" or "Trade Given"
    elseif source == "GuildBank" then
        source = delta > 0 and "Guild Bank Withdraw" or "Guild Bank Deposit"
    elseif source == "Other" then
        source = delta > 0 and "Loot / Quest / Misc" or "Misc Expense"
    end

    table.insert(db.entries, {
        ts = time(),
        amount = delta,
        source = source,
        char = playerKey,
    })

    if reportFrame and reportFrame:IsShown() then
        reportFrame:Refresh()
    end
    if miniFrame and miniFrame:IsShown() then
        miniFrame:Refresh()
    end
    if dateSearchFrame and dateSearchFrame:IsShown() then
        dateSearchFrame:Refresh()
    end
end

-- ============================================================
-- Event tracking frame
-- ============================================================
local tracker = CreateFrame("Frame")
tracker:RegisterEvent("PLAYER_LOGIN")
tracker:RegisterEvent("PLAYER_ENTERING_WORLD")
tracker:RegisterEvent("PLAYER_MONEY")

-- Context window events
tracker:RegisterEvent("MERCHANT_SHOW")
tracker:RegisterEvent("MERCHANT_CLOSED")
tracker:RegisterEvent("MAIL_SHOW")
tracker:RegisterEvent("MAIL_CLOSED")
tracker:RegisterEvent("TRADE_SHOW")
tracker:RegisterEvent("TRADE_CLOSED")
tracker:RegisterEvent("AUCTION_HOUSE_SHOW")
tracker:RegisterEvent("AUCTION_HOUSE_CLOSED")
tracker:RegisterEvent("GUILDBANKFRAME_OPENED")
tracker:RegisterEvent("GUILDBANKFRAME_CLOSED")
tracker:RegisterEvent("TRAINER_SHOW")
tracker:RegisterEvent("TRAINER_CLOSED")
tracker:RegisterEvent("TAXIMAP_OPENED")
tracker:RegisterEvent("TAXIMAP_CLOSED")
tracker:RegisterEvent("QUEST_TURNED_IN")

tracker:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        playerKey = GetPlayerKey()
        lastMoney = (GetMoney and GetMoney()) or 0
        if GetDB().settings.showMiniFrame then
            local mf = CreateMiniFrame()
            mf:Refresh()
            mf:Show()
        end
        return
    elseif event == "PLAYER_ENTERING_WORLD" then
        lastMoney = (GetMoney and GetMoney()) or 0
        return
    elseif event == "PLAYER_MONEY" then
        local current = (GetMoney and GetMoney()) or 0
        local delta = current - lastMoney
        lastMoney = current
        if delta ~= 0 then
            RecordDelta(delta)
        end
        return
    end

    -- Keep tabs on which window is open when gold changes hands
    if event == "MERCHANT_SHOW" then SetContext("Merchant")
    elseif event == "MERCHANT_CLOSED" then SetContext("Other")
    elseif event == "MAIL_SHOW" then SetContext("Mail")
    elseif event == "MAIL_CLOSED" then SetContext("Other")
    elseif event == "TRADE_SHOW" then SetContext("Trade")
    elseif event == "TRADE_CLOSED" then SetContext("Other")
    elseif event == "AUCTION_HOUSE_SHOW" then SetContext("Auction House")
    elseif event == "AUCTION_HOUSE_CLOSED" then SetContext("Other")
    elseif event == "GUILDBANKFRAME_OPENED" then SetContext("GuildBank")
    elseif event == "GUILDBANKFRAME_CLOSED" then SetContext("Other")
    elseif event == "TRAINER_SHOW" then SetContext("Trainer")
    elseif event == "TRAINER_CLOSED" then SetContext("Other")
    elseif event == "TAXIMAP_OPENED" then SetContext("Flight Path")
    elseif event == "TAXIMAP_CLOSED" then SetContext("Other")
    elseif event == "QUEST_TURNED_IN" then
        SetContext("Quest")
        if C_Timer and C_Timer.After then
            C_Timer.After(1.5, function()
                if activeContext == "Quest" then SetContext("Other") end
            end)
        end
    end
end)

-- ============================================================
-- Crunching the numbers (1h, 24h, 7d, 30d, All Time)
-- ============================================================
local function ComputeSummary(windowSeconds)
    local db = GetDB()
    local now = time()
    local cutoff = windowSeconds and (now - windowSeconds) or 0
    local income, expense = 0, 0
    local bySource = {}

    for _, e in ipairs(db.entries) do
        if e.char == playerKey and e.ts >= cutoff then
            if e.amount > 0 then
                income = income + e.amount
            else
                expense = expense + math.abs(e.amount)
            end
            bySource[e.source] = (bySource[e.source] or 0) + e.amount
        end
    end

    return income, expense, income - expense, bySource
end

local function ParseDateInput(str, isEndOfDay)
    str = SafeTrim(str)
    local yStr, mStr, dStr = str:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
    if not yStr then
        return nil, "Invalid format. Use YYYY-MM-DD."
    end
    local y, m, d = tonumber(yStr), tonumber(mStr), tonumber(dStr)
    if not y or y < 1970 or y > 2100 then
        return nil, "Year must be between 1970 and 2100."
    end
    if not m or m < 1 or m > 12 then
        return nil, "Month must be between 01 and 12."
    end
    if not d or d < 1 or d > 31 then
        return nil, "Day must be between 01 and 31."
    end
    local maxDays = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
    if (y % 4 == 0 and y % 100 ~= 0) or (y % 400 == 0) then
        maxDays[2] = 29
    end
    if d > maxDays[m] then
        return nil, "Invalid calendar date for that month."
    end
    local ts = time({
        year = y,
        month = m,
        day = d,
        hour = isEndOfDay and 23 or 0,
        min = isEndOfDay and 59 or 0,
        sec = isEndOfDay and 59 or 0,
    })
    if not ts then
        return nil, "Invalid calendar date."
    end
    return ts
end

local function ComputeSummaryRange(startTs, endTs)
    local db = GetDB()
    local income, expense, count = 0, 0, 0
    local bySource = {}

    for _, e in ipairs(db.entries) do
        if e.char == playerKey and e.ts >= startTs and e.ts <= endTs then
            count = count + 1
            if e.amount > 0 then
                income = income + e.amount
            else
                expense = expense + math.abs(e.amount)
            end
            bySource[e.source] = (bySource[e.source] or 0) + e.amount
        end
    end

    return income, expense, income - expense, bySource, count
end

-- ============================================================
-- Report UI Frame
-- ============================================================
CreateMiniFrame = function()
    if miniFrame then return miniFrame end

    local mf = CreateFrame("Frame", "GoldToothGoldRecordMiniFrame", UIParent, "BackdropTemplate")
    mf:SetSize(230, 72)
    mf:SetFrameStrata("MEDIUM")
    mf:SetMovable(true)
    mf:EnableMouse(true)
    mf:RegisterForDrag("LeftButton")
    mf:SetClampedToScreen(true)

    mf:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    mf:SetBackdropColor(0.05, 0.05, 0.05, 0.85)
    mf:SetBackdropBorderColor(0.8, 0.65, 0.1, 0.8)

    local db = GetDB()
    local p = db.settings.miniPoint
    mf:SetPoint(p[1] or "CENTER", UIParent, p[3] or "CENTER", p[4] or 0, p[5] or -180)

    mf:SetScript("OnDragStart", mf.StartMoving)
    mf:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        GetDB().settings.miniPoint = { point, "UIParent", relPoint, x, y }
    end)

    mf:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Gold Record Mini Display", 1, 0.82, 0)
        GameTooltip:AddLine("Left-Drag: Move window", 1, 1, 1)
        GameTooltip:Show()
    end)

    mf:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    local titleText = mf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    titleText:SetPoint("TOPLEFT", mf, "TOPLEFT", 10, -8)
    titleText:SetText("|cffffd100Gold Record - Last 24 Hours|r")
    mf.titleText = titleText

    local netText = mf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    netText:SetPoint("TOPLEFT", mf, "TOPLEFT", 10, -26)
    mf.netText = netText

    local ioText = mf:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ioText:SetPoint("TOPLEFT", mf, "TOPLEFT", 10, -44)
    mf.ioText = ioText

    function mf:Refresh()
        local selectedInfo = GetSelectedPeriodInfo()
        local inc, exp, net = ComputeSummary(selectedInfo.seconds)
        self.titleText:SetText("|cffffd100Gold Record - " .. selectedInfo.label .. "|r")
        self.netText:SetText("Net: " .. FormatMoneyColored(net, true))
        self.ioText:SetText(string.format("|cff55ff55In:|r %s   |cffff5555Out:|r %s", FormatMoneyColored(inc, false), FormatMoneyColored(exp, false)))
    end

    mf:Hide()
    miniFrame = mf
    return mf
end

local function CreateDateSearchFrame()
    if dateSearchFrame then return dateSearchFrame end

    local df = CreateFrame("Frame", "GoldToothGoldRecordDateSearchFrame", UIParent, "BasicFrameTemplateWithInset")
    df:SetSize(410, 385)
    df:SetFrameStrata("DIALOG")
    df:SetMovable(true)
    df:EnableMouse(true)
    df:RegisterForDrag("LeftButton")
    df:SetClampedToScreen(true)

    local db = GetDB()
    local p = db.settings.dateSearchPoint
    df:SetPoint(p[1] or "CENTER", UIParent, p[3] or "CENTER", p[4] or 260, p[5] or 0)

    df:SetScript("OnDragStart", df.StartMoving)
    df:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        GetDB().settings.dateSearchPoint = { point, "UIParent", relPoint, x, y }
    end)

    df.TitleText:SetText("GoldTooth - History")

    local nowTbl = date("*t")
    local defaultYear = math.min(2027, math.max(2026, nowTbl.year or 2027))
    local defaultMonth = nowTbl.month or 12
    local defaultDay = nowTbl.day or 29
    if defaultYear == 2026 and (defaultMonth < 12 or (defaultMonth == 12 and defaultDay < 29)) then
        defaultMonth, defaultDay = 12, 29
    end

    local function GetDaysInMonth(year, month)
        local maxDays = { 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 }
        if (year % 4 == 0 and year % 100 ~= 0) or (year % 400 == 0) then
            maxDays[2] = 29
        end
        return maxDays[month] or 31
    end

    local function ClampDaySelection(sel, dayDD)
        local maxD = GetDaysInMonth(sel.year, sel.month)
        if sel.day > maxD then
            sel.day = maxD
            UIDropDownMenu_SetText(dayDD, string.format("%02d", sel.day))
        end
    end

    local startSel = { year = defaultYear, month = defaultMonth, day = defaultDay }
    local endSel = { year = defaultYear, month = defaultMonth, day = defaultDay }

    local monthColLbl = df:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    monthColLbl:SetPoint("TOPLEFT", df, "TOPLEFT", 96, -30)
    monthColLbl:SetText("|cffffd100Month|r")

    local dateColLbl = df:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dateColLbl:SetPoint("TOPLEFT", df, "TOPLEFT", 176, -30)
    dateColLbl:SetText("|cffffd100Date|r")

    local yearColLbl = df:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    yearColLbl:SetPoint("TOPLEFT", df, "TOPLEFT", 244, -30)
    yearColLbl:SetText("|cffffd100Year|r")

    local startLbl = df:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    startLbl:SetPoint("TOPLEFT", df, "TOPLEFT", 18, -52)
    startLbl:SetText("Start Date:")

    local startDayDD
    local startMonthDD = CreateFrame("Frame", "GoldToothStartMonthDD", df, "UIDropDownMenuTemplate")
    startMonthDD:SetPoint("TOPLEFT", df, "TOPLEFT", 76, -44)
    UIDropDownMenu_SetWidth(startMonthDD, 72)
    UIDropDownMenu_SetText(startMonthDD, string.format("%02d", startSel.month))
    UIDropDownMenu_Initialize(startMonthDD, function(_, level)
        for m = 1, 12 do
            local info = UIDropDownMenu_CreateInfo()
            info.text = string.format("%02d", m)
            info.checked = (startSel.month == m)
            info.func = function()
                startSel.month = m
                UIDropDownMenu_SetText(startMonthDD, string.format("%02d", m))
                ClampDaySelection(startSel, startDayDD)
                df:Refresh()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    startDayDD = CreateFrame("Frame", "GoldToothStartDayDD", df, "UIDropDownMenuTemplate")
    startDayDD:SetPoint("LEFT", startMonthDD, "RIGHT", -16, 0)
    UIDropDownMenu_SetWidth(startDayDD, 46)
    UIDropDownMenu_SetText(startDayDD, string.format("%02d", startSel.day))
    UIDropDownMenu_Initialize(startDayDD, function(_, level)
        for d = 1, GetDaysInMonth(startSel.year, startSel.month) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = string.format("%02d", d)
            info.checked = (startSel.day == d)
            info.func = function()
                startSel.day = d
                UIDropDownMenu_SetText(startDayDD, string.format("%02d", d))
                df:Refresh()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    local startYearDD = CreateFrame("Frame", "GoldToothStartYearDD", df, "UIDropDownMenuTemplate")
    startYearDD:SetPoint("LEFT", startDayDD, "RIGHT", -16, 0)
    UIDropDownMenu_SetWidth(startYearDD, 60)
    UIDropDownMenu_SetText(startYearDD, tostring(startSel.year))
    UIDropDownMenu_Initialize(startYearDD, function(_, level)
        for y = 2027, 2026, -1 do
            local info = UIDropDownMenu_CreateInfo()
            info.text = tostring(y)
            info.checked = (startSel.year == y)
            info.func = function()
                startSel.year = y
                UIDropDownMenu_SetText(startYearDD, tostring(y))
                ClampDaySelection(startSel, startDayDD)
                df:Refresh()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    local endLbl = df:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    endLbl:SetPoint("TOPLEFT", df, "TOPLEFT", 18, -84)
    endLbl:SetText("End Date:")

    local endDayDD
    local endMonthDD = CreateFrame("Frame", "GoldToothEndMonthDD", df, "UIDropDownMenuTemplate")
    endMonthDD:SetPoint("TOPLEFT", df, "TOPLEFT", 76, -76)
    UIDropDownMenu_SetWidth(endMonthDD, 72)
    UIDropDownMenu_SetText(endMonthDD, string.format("%02d", endSel.month))
    UIDropDownMenu_Initialize(endMonthDD, function(_, level)
        for m = 1, 12 do
            local info = UIDropDownMenu_CreateInfo()
            info.text = string.format("%02d", m)
            info.checked = (endSel.month == m)
            info.func = function()
                endSel.month = m
                UIDropDownMenu_SetText(endMonthDD, string.format("%02d", m))
                ClampDaySelection(endSel, endDayDD)
                df:Refresh()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    endDayDD = CreateFrame("Frame", "GoldToothEndDayDD", df, "UIDropDownMenuTemplate")
    endDayDD:SetPoint("LEFT", endMonthDD, "RIGHT", -16, 0)
    UIDropDownMenu_SetWidth(endDayDD, 46)
    UIDropDownMenu_SetText(endDayDD, string.format("%02d", endSel.day))
    UIDropDownMenu_Initialize(endDayDD, function(_, level)
        for d = 1, GetDaysInMonth(endSel.year, endSel.month) do
            local info = UIDropDownMenu_CreateInfo()
            info.text = string.format("%02d", d)
            info.checked = (endSel.day == d)
            info.func = function()
                endSel.day = d
                UIDropDownMenu_SetText(endDayDD, string.format("%02d", d))
                df:Refresh()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    local endYearDD = CreateFrame("Frame", "GoldToothEndYearDD", df, "UIDropDownMenuTemplate")
    endYearDD:SetPoint("LEFT", endDayDD, "RIGHT", -16, 0)
    UIDropDownMenu_SetWidth(endYearDD, 60)
    UIDropDownMenu_SetText(endYearDD, tostring(endSel.year))
    UIDropDownMenu_Initialize(endYearDD, function(_, level)
        for y = 2027, 2026, -1 do
            local info = UIDropDownMenu_CreateInfo()
            info.text = tostring(y)
            info.checked = (endSel.year == y)
            info.func = function()
                endSel.year = y
                UIDropDownMenu_SetText(endYearDD, tostring(y))
                ClampDaySelection(endSel, endDayDD)
                df:Refresh()
            end
            UIDropDownMenu_AddButton(info, level)
        end
    end)

    local searchBtn = CreateFrame("Button", nil, df, "UIPanelButtonTemplate")
    searchBtn:SetSize(74, 22)
    searchBtn:SetPoint("TOPLEFT", df, "TOPLEFT", 18, -114)
    searchBtn:SetText("Search")

    local todayBtn = CreateFrame("Button", nil, df, "UIPanelButtonTemplate")
    todayBtn:SetSize(64, 22)
    todayBtn:SetPoint("LEFT", searchBtn, "RIGHT", 6, 0)
    todayBtn:SetText("Today")

    local panel = CreateFrame("Frame", nil, df, "InsetFrameTemplate")
    panel:SetPoint("TOPLEFT", df, "TOPLEFT", 16, -144)
    panel:SetPoint("BOTTOMRIGHT", df, "BOTTOMRIGHT", -16, 14)

    local resHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    resHeader:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -8)
    resHeader:SetWidth(358)
    resHeader:SetJustifyH("LEFT")

    local resSummary = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resSummary:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -26)
    resSummary:SetWidth(358)
    resSummary:SetJustifyH("LEFT")

    local resText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    resText:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -56)
    resText:SetWidth(358)
    resText:SetJustifyH("LEFT")
    resText:SetJustifyV("TOP")

    function df:Refresh()
        local sStr = string.format("%04d-%02d-%02d", startSel.year, startSel.month, startSel.day)
        local eStr = string.format("%04d-%02d-%02d", endSel.year, endSel.month, endSel.day)
        local startTs, startErr = ParseDateInput(sStr, false)
        if not startTs then
            resHeader:SetText("|cffff5555Start Date Error: " .. startErr .. "|r")
            resSummary:SetText("")
            resText:SetText("")
            return
        end

        local endTs, endErr = ParseDateInput(eStr, true)
        if not endTs then
            resHeader:SetText("|cffff5555End Date Error: " .. endErr .. "|r")
            resSummary:SetText("")
            resText:SetText("")
            return
        end

        if startTs > endTs then
            resHeader:SetText("|cffff5555Start Date cannot be after End Date.|r")
            resSummary:SetText("")
            resText:SetText("")
            return
        end

        local minTs = ParseDateInput("2026-12-29", false)
        if minTs and (startTs < minTs or endTs < minTs) then
            resHeader:SetText("|cffff5555Date cannot be earlier than 12/29/2026.|r")
            resSummary:SetText("")
            resText:SetText("")
            return
        end

        local inc, exp, net, bySource, count = ComputeSummaryRange(startTs, endTs)
        resHeader:SetText(string.format("Range: %s to %s", sStr, eStr))
        resSummary:SetText(string.format(
            "Income: |cff55ff55+%s|r   Expenses: |cffff5555-%s|r\nNet: %s   (%d transactions)",
            FormatMoneyPlain(inc),
            FormatMoneyPlain(exp),
            FormatMoney(net),
            count
        ))

        local sorted = {}
        for src, amt in pairs(bySource) do
            table.insert(sorted, { src = src, amt = amt })
        end
        table.sort(sorted, function(a, b) return math.abs(a.amt) > math.abs(b.amt) end)

        if #sorted == 0 then
            resText:SetText("|cff888888No transactions recorded for this date range.|r")
        else
            local lines = {}
            for i = 1, math.min(#sorted, 8) do
                local item = sorted[i]
                table.insert(lines, string.format("%s: %s", item.src, FormatMoney(item.amt)))
            end
            resText:SetText(table.concat(lines, "\n"))
        end
    end

    searchBtn:SetScript("OnClick", function()
        df:Refresh()
    end)

    todayBtn:SetScript("OnClick", function()
        local t = date("*t")
        local y = math.min(2027, math.max(2026, t.year or 2027))
        local m = t.month or 12
        local d = t.day or 29
        if y == 2026 and (m < 12 or (m == 12 and d < 29)) then
            m, d = 12, 29
        end
        startSel.year, startSel.month, startSel.day = y, m, d
        endSel.year, endSel.month, endSel.day = y, m, d
        UIDropDownMenu_SetText(startMonthDD, string.format("%02d", m))
        UIDropDownMenu_SetText(startDayDD, string.format("%02d", d))
        UIDropDownMenu_SetText(startYearDD, tostring(y))
        UIDropDownMenu_SetText(endMonthDD, string.format("%02d", m))
        UIDropDownMenu_SetText(endDayDD, string.format("%02d", d))
        UIDropDownMenu_SetText(endYearDD, tostring(y))
        df:Refresh()
    end)

    df:Hide()
    dateSearchFrame = df
    return df
end

local function ToggleDateSearch()
    local df = CreateDateSearchFrame()
    if df:IsShown() then
        df:Hide()
    else
        df:Refresh()
        df:Show()
    end
end

local function CreateReportFrame()
    if reportFrame then return reportFrame end

    local f = CreateFrame("Frame", "GoldToothGoldRecordFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(460, 445)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)

    local db = GetDB()
    local p = db.settings.point
    f:SetPoint(p[1] or "CENTER", UIParent, p[3] or "CENTER", p[4] or 0, p[5] or 0)

    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        GetDB().settings.point = { point, "UIParent", relPoint, x, y }
    end)

    f.TitleText:SetText("Gold Tooth - Gold Record")

    -- Mini window toggle
    local miniBtn = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    miniBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -30)
    miniBtn:SetChecked(db.settings.showMiniFrame)
    local miniLabel = miniBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    miniLabel:SetPoint("LEFT", miniBtn, "RIGHT", 2, 0)
    miniLabel:SetText("Show Mini Window")
    miniBtn:SetScript("OnClick", function(self)
        local enabled = self:GetChecked() and true or false
        GetDB().settings.showMiniFrame = enabled
        local mf = CreateMiniFrame()
        if enabled then
            mf:Refresh()
            mf:Show()
        else
            mf:Hide()
        end
    end)

    -- Clear Log button (Shift + 5s hold so nobody wipes it by accident)
    local clearBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    clearBtn:SetSize(90, 22)
    clearBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -34)
    clearBtn:SetText("Clear Log")
    local holdStart = nil
    local HOLD_DURATION = 5.0
    local clearedThisHold = false
    local function CancelClearHold()
        holdStart = nil
        clearedThisHold = false
        clearBtn:SetText("Clear Log")
        clearBtn:SetScript("OnUpdate", nil)
    end

    clearBtn:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" and IsShiftKeyDown() then
            holdStart = GetTime()
            clearedThisHold = false
            self:SetScript("OnUpdate", function(btn)
                if not holdStart then
                    btn:SetScript("OnUpdate", nil)
                    return
                end
                if not IsShiftKeyDown() or not IsMouseButtonDown("LeftButton") then
                    CancelClearHold()
                    return
                end
                local elapsed = GetTime() - holdStart
                local remaining = math.max(0, HOLD_DURATION - elapsed)
                btn:SetText(string.format("Hold %.1fs", remaining))
                if elapsed >= HOLD_DURATION and not clearedThisHold then
                    clearedThisHold = true
                    GetDB().entries = {}
                    f:Refresh()
                    print("|cffffd100GoldTooth Gold Record:|r Transaction log cleared.")
                    CancelClearHold()
                end
            end)
        elseif button == "LeftButton" then
            print("|cffffd100GoldTooth Gold Record:|r Hold Shift + Left Mouse Button for 5 seconds to clear the log.")
        end
    end)

    clearBtn:SetScript("OnMouseUp", function()
        CancelClearHold()
    end)

    clearBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Clear Gold Record Log", 1, 0.82, 0)
        GameTooltip:AddLine("Hold Shift + Left Mouse Button for 5 seconds to permanently clear all recorded transactions.", 1, 1, 1, true)
        GameTooltip:Show()
    end)

    clearBtn:SetScript("OnLeave", function()
        CancelClearHold()
        GameTooltip:Hide()
    end)

    -- History window toggle button
    local dateSearchBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    dateSearchBtn:SetSize(88, 22)
    dateSearchBtn:SetPoint("TOPRIGHT", clearBtn, "TOPLEFT", -6, 0)
    dateSearchBtn:SetText("History")
    dateSearchBtn:SetScript("OnClick", function()
        ToggleDateSearch()
    end)
    dateSearchBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Open History Window", 1, 0.82, 0)
        GameTooltip:AddLine("Search your gold income and expenses by date range.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    dateSearchBtn:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    -- Period summary table
    local headerY = -66
    local hPeriod = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hPeriod:SetPoint("TOPLEFT", f, "TOPLEFT", 20, headerY)
    hPeriod:SetText("|cffffd100Period|r")

    local hInc = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hInc:SetPoint("TOPLEFT", f, "TOPLEFT", 125, headerY)
    hInc:SetText("|cffffd100Income|r")

    local hExp = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hExp:SetPoint("TOPLEFT", f, "TOPLEFT", 235, headerY)
    hExp:SetText("|cffffd100Expenses|r")

    local hNet = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hNet:SetPoint("TOPLEFT", f, "TOPLEFT", 345, headerY)
    hNet:SetText("|cffffd100Net|r")

    f.rows = {}
    for i, info in ipairs(periods) do
        local y = headerY - 18 - ((i - 1) * 22)
        local lbl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("TOPLEFT", f, "TOPLEFT", 20, y)
        lbl:SetText(info.label)

        local inc = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        inc:SetPoint("TOPLEFT", f, "TOPLEFT", 125, y)

        local exp = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        exp:SetPoint("TOPLEFT", f, "TOPLEFT", 235, y)

        local net = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        net:SetPoint("TOPLEFT", f, "TOPLEFT", 345, y)

        f.rows[i] = { info = info, inc = inc, exp = exp, net = net }
    end

    -- Divider + breakdown for whatever timeframe is selected
    local div = f:CreateTexture(nil, "ARTWORK")
    div:SetColorTexture(1, 0.82, 0, 0.35)
    div:SetSize(426, 1)
    div:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -200)

    -- Selectable period filter buttons
    f.periodButtons = {}
    local btnWidth = 82
    local btnGap = 4
    for i, info in ipairs(periods) do
        local btn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        btn:SetSize(btnWidth, 22)
        btn:SetPoint("TOPLEFT", f, "TOPLEFT", 16 + ((i - 1) * (btnWidth + btnGap)), -208)
        btn:SetText(info.shortLabel)
        btn:SetScript("OnClick", function()
            GetDB().settings.selectedPeriod = info.key
            f:Refresh()
        end)
        f.periodButtons[i] = { btn = btn, info = info }
    end

    -- Bottom display panel for selected tracking window
    local panel = CreateFrame("Frame", nil, f, "InsetFrameTemplate")
    panel:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -236)
    panel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -16, 14)

    local bdHeader = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    bdHeader:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -8)
    bdHeader:SetText("Selected Period: Last 24 Hours")
    f.bdHeader = bdHeader

    local bdSummary = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bdSummary:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -26)
    bdSummary:SetWidth(408)
    bdSummary:SetJustifyH("LEFT")
    f.bdSummary = bdSummary

    local bdText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    bdText:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -46)
    bdText:SetWidth(408)
    bdText:SetJustifyH("LEFT")
    bdText:SetJustifyV("TOP")
    f.bdText = bdText

    function f:Refresh()
        for _, row in ipairs(self.rows) do
            local inc, exp, net = ComputeSummary(row.info.seconds)
            row.inc:SetText("|cff55ff55+" .. FormatMoneyPlain(inc) .. "|r")
            row.exp:SetText("|cffff5555-" .. FormatMoneyPlain(exp) .. "|r")
            row.net:SetText(FormatMoney(net))
        end

        local selectedKey = GetDB().settings.selectedPeriod or "day"
        local selectedInfo = periods[2] or periods[1]
        for _, entry in ipairs(self.periodButtons) do
            if entry.info.key == selectedKey then
                selectedInfo = entry.info
                entry.btn:Disable()
            else
                entry.btn:Enable()
            end
        end

        local selInc, selExp, selNet, bySource = ComputeSummary(selectedInfo.seconds)
        self.bdHeader:SetText("Selected Period: " .. selectedInfo.label)
        self.bdSummary:SetText(string.format(
            "Income: |cff55ff55+%s|r   Expenses: |cffff5555-%s|r   Net: %s",
            FormatMoneyPlain(selInc),
            FormatMoneyPlain(selExp),
            FormatMoney(selNet)
        ))
        local sorted = {}
        for src, amt in pairs(bySource) do
            table.insert(sorted, { src = src, amt = amt })
        end
        table.sort(sorted, function(a, b) return math.abs(a.amt) > math.abs(b.amt) end)

        if #sorted == 0 then
            self.bdText:SetText("|cff888888No transactions recorded for this period.|r")
        else
            local lines = {}
            for i = 1, math.min(#sorted, 8) do
                local item = sorted[i]
                table.insert(lines, string.format("%s: %s", item.src, FormatMoney(item.amt)))
            end
            self.bdText:SetText(table.concat(lines, "\n"))
        end

        if miniFrame and miniFrame:IsShown() then
            miniFrame:Refresh()
        end
        if dateSearchFrame and dateSearchFrame:IsShown() then
            dateSearchFrame:Refresh()
        end
    end

    f:Hide()
    reportFrame = f
    return f
end

local function ToggleReport()
    local f = CreateReportFrame()
    if f:IsShown() then
        f:Hide()
    else
        f:Refresh()
        f:Show()
    end
end

-- Let the main addon open these windows too
ns.ToggleGoldRecord = ToggleReport
_G.GoldTooth_ToggleGoldRecord = ToggleReport
_G.GoldTooth_ToggleHistory = ToggleDateSearch

-- Slash commands
SLASH_GOLDRECORD1 = "/goldrecord"
SLASH_GOLDRECORD2 = "/gr"
SlashCmdList["GOLDRECORD"] = function(msg)
    msg = SafeTrim((msg or ""):lower())
    if msg == "reset" or msg == "clear" then
        GetDB().entries = {}
        if reportFrame and reportFrame:IsShown() then
            reportFrame:Refresh()
        end
        if miniFrame and miniFrame:IsShown() then
            miniFrame:Refresh()
        end
        if dateSearchFrame and dateSearchFrame:IsShown() then
            dateSearchFrame:Refresh()
        end
        print("|cffffd100GoldTooth Gold Record:|r Transaction log cleared.")
    elseif msg == "date" or msg == "history" then
        ToggleDateSearch()
    else
        ToggleReport()
    end
end
