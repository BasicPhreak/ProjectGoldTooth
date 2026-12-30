-- GoldTooth/UI.lua
-- Blizzard-style frames, Mailbox tab, and the Stats window.
-- Yes, the All Time clear button makes you hold for 5 seconds. You're welcome.

local GT = _G.GoldTooth
if not GT then return end

local HOLD_CLEAR_DURATION = 5.0

-- Safe BackdropTemplate wrapper so the UI doesn't yell at us.
local function CreateBackdropFrame(name, parent)
    local f = CreateFrame("Frame", name, parent, "BackdropTemplate")
    if not f.SetBackdrop and BackdropTemplateMixin then
        Mixin(f, BackdropTemplateMixin)
    end
    return f
end

local function SaveWindowPosition(f, name)
    if not name or not GT or not GT.GetDB then return end
    local point, _, relPoint, x, y = f:GetPoint()
    if point and relPoint then
        local db = GT:GetDB()
        db.windowPositions = db.windowPositions or {}
        db.windowPositions[name] = { point, "UIParent", relPoint, x, y }
    end
end

local function RestoreWindowPosition(f, name, defaultPoint, defaultRelPoint, defaultX, defaultY)
    if name and GT and GT.GetDB then
        local db = GT:GetDB()
        local p = db.windowPositions and db.windowPositions[name]
        if p and p[1] then
            f:ClearAllPoints()
            f:SetPoint(p[1], UIParent, p[3] or "CENTER", p[4] or 0, p[5] or 0)
            return true
        end
    end
    f:ClearAllPoints()
    f:SetPoint(defaultPoint or "CENTER", UIParent, defaultRelPoint or "CENTER", defaultX or 0, defaultY or 0)
    return false
end

local function CreateWowWindow(name, width, height, titleText, defaultPoint, defaultRelPoint, defaultX, defaultY)
    local template = "BasicFrameTemplateWithInset"
    local f = CreateFrame("Frame", name, UIParent, template)
    f:SetSize(width, height)
    RestoreWindowPosition(f, name, defaultPoint, defaultRelPoint, defaultX, defaultY)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SaveWindowPosition(self, name)
    end)
    f:HookScript("OnShow", function(self)
        RestoreWindowPosition(self, name, defaultPoint, defaultRelPoint, defaultX, defaultY)
    end)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:Hide()

    if f.TitleText then
        f.TitleText:SetText(titleText)
    end
    if UISpecialFrames then
        table.insert(UISpecialFrames, name)
    end
    return f
end

GT.CreateWowWindow = CreateWowWindow
GT.CreateBackdropFrame = CreateBackdropFrame

-- Main window that holds whatever sub-addons you actually left turned on.
function GT:CreateMainFrame()
    if self.MainFrame then return self.MainFrame end

    local f = CreateWowWindow("GoldToothMainFrame", 456, 482, "Gold Tooth", "CENTER", "CENTER", 180, 20)

    local container = CreateFrame("Frame", nil, f)
    container:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -36)
    container:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -36)
    container:SetHeight(320)
    f.SectionContainer = container

    local statsBtn = CreateFrame("Button", "GoldToothOpenStatsButton", f, "UIPanelButtonTemplate")
    statsBtn:SetSize(134, 26)
    statsBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 14)
    statsBtn:SetText("Statistics Window")
    statsBtn:SetScript("OnClick", function()
        GT:ToggleStatsFrame()
    end)
    f.StatsButton = statsBtn

    local recordBtn = CreateFrame("Button", "GoldToothOpenGoldRecordButton", f, "UIPanelButtonTemplate")
    recordBtn:SetSize(96, 26)
    recordBtn:SetPoint("LEFT", statsBtn, "RIGHT", 6, 0)
    recordBtn:SetText("Gold Record")
    recordBtn:SetScript("OnClick", function()
        if type(_G.GoldTooth_ToggleGoldRecord) == "function" then
            _G.GoldTooth_ToggleGoldRecord()
        elseif GT.ShowError then
            GT:ShowError("Gold Record module is not loaded.")
        end
    end)
    f.GoldRecordButton = recordBtn

    local historyBtn = CreateFrame("Button", "GoldToothOpenHistoryButton", f, "UIPanelButtonTemplate")
    historyBtn:SetSize(76, 26)
    historyBtn:SetPoint("LEFT", recordBtn, "RIGHT", 6, 0)
    historyBtn:SetText("History")
    historyBtn:SetScript("OnClick", function()
        if type(_G.GoldTooth_ToggleHistory) == "function" then
            _G.GoldTooth_ToggleHistory()
        elseif SlashCmdList and type(SlashCmdList["GOLDRECORD"]) == "function" then
            SlashCmdList["GOLDRECORD"]("history")
        elseif GT.ShowError then
            GT:ShowError("Gold Record History is not available.")
        end
    end)
    f.HistoryButton = historyBtn

    local slashHint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    slashHint:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 21)
    slashHint:SetText("Slash: /goldtooth")

    self.MainFrame = f
    self:RebuildMainSections()
    return f
end

-- Stacks enabled sub-addon sections neatly so nothing overlaps.
function GT:RebuildMainSections()
    if not self.MainFrame or not self.MainFrame.SectionContainer then return end
    local container = self.MainFrame.SectionContainer
    local yOffset = 0

    local allTimeStats = (type(self.GetStats) == "function" and self:GetStats("allTime")) or {}
    local bankerAllTime = allTimeStats.banker or 0

    for _, key in ipairs(self.sectionOrder) do
        local info = self.sections[key]
        if info then
            local isBanker = (key == "banker") or (type(info.title) == "string" and info.title:find("Banker") ~= nil)
            if not info.frame then
                local section = CreateBackdropFrame("GoldToothSection_" .. key, container)
                section:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -yOffset)
                section:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, -yOffset)
                section:SetHeight(info.height)
                if section.SetBackdrop then
                    section:SetBackdrop({
                        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                        tile = true, tileSize = 16, edgeSize = 14,
                        insets = { left = 3, right = 3, top = 3, bottom = 3 },
                    })
                    section:SetBackdropColor(0.06, 0.05, 0.04, 0.72)
                    section:SetBackdropBorderColor(0.62, 0.49, 0.25, 0.9)
                end

                local header = section:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                header:SetPoint("TOPLEFT", section, "TOPLEFT", 10, -8)
                header:SetText(info.title)
                section.Header = header

                local body = CreateFrame("Frame", nil, section)
                body:SetPoint("TOPLEFT", section, "TOPLEFT", 10, -28)
                body:SetPoint("BOTTOMRIGHT", section, "BOTTOMRIGHT", -10, isBanker and 26 or 8)
                section.Body = body

                if type(info.build) == "function" then
                    info.build(body, section)
                end
                info.frame = section

                if isBanker then
                    local bankerTotal = section:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    bankerTotal:SetPoint("BOTTOMLEFT", section, "BOTTOMLEFT", 10, 8)
                    bankerTotal:SetText("Total Sent to Banker: " .. self:FormatCoinString(bankerAllTime))
                    section.BankerTotalText = bankerTotal
                end
            else
                info.frame:ClearAllPoints()
                info.frame:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -yOffset)
                info.frame:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, -yOffset)
                info.frame:Show()

                if info.frame.BankerTotalText then
                    info.frame.BankerTotalText:SetText("Total Sent to Banker: " .. self:FormatCoinString(bankerAllTime))
                end
            end
            yOffset = yOffset + info.height + 10
        end
    end

    if #self.sectionOrder == 0 and not container.EmptyText then
        local empty = container:CreateFontString(nil, "OVERLAY", "GameFontDisable")
        empty:SetPoint("CENTER", container, "CENTER", 0, 20)
        empty:SetWidth(330)
        empty:SetJustifyH("CENTER")
        empty:SetText("No sub-addons enabled.\nEnable Gold to Banker or Guild Tithe in the AddOns menu.")
        container.EmptyText = empty
    elseif container.EmptyText then
        container.EmptyText:SetShown(#self.sectionOrder == 0)
    end

    local desiredHeight = math.max(240, yOffset + 99)
    self.MainFrame:SetHeight(desiredHeight)
    container:SetHeight(math.max(120, yOffset))
end

function GT:ToggleMainFrame()
    local f = self:CreateMainFrame()
    if f:IsShown() then
        f:Hide()
    else
        self:RebuildMainSections()
        f:Show()
    end
end

-- Statistics window: Day, Week, Month, and All Time.
function GT:CreateStatsFrame()
    if self.StatsFrame then return self.StatsFrame end

    local f = CreateWowWindow("GoldToothStatsFrame", 460, 410, "Gold Tooth — Statistics", "CENTER", "CENTER", 0, 0)
    f.Cards = {}

    local defs = {
        { key = "lastDay",   title = "Last Day (24h)",       col = 0, row = 0, hold = false },
        { key = "lastWeek",  title = "Last Week (7d)",       col = 1, row = 0, hold = false },
        { key = "lastMonth", title = "Last Month (30d)",     col = 0, row = 1, hold = false },
        { key = "allTime",   title = "All Time (Permanent)", col = 1, row = 1, hold = true  },
    }

    local cardW, cardH = 208, 160
    local padX, padY = 14, 14

    for _, d in ipairs(defs) do
        local card = CreateBackdropFrame(nil, f)
        card:SetSize(cardW, cardH)
        card:SetPoint(
            "TOPLEFT",
            f,
            "TOPLEFT",
            16 + d.col * (cardW + padX),
            -38 - d.row * (cardH + padY)
        )
        if card.SetBackdrop then
            card:SetBackdrop({
                bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 16, edgeSize = 14,
                insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            card:SetBackdropColor(0.08, 0.06, 0.04, 0.85)
            if d.hold then
                card:SetBackdropBorderColor(0.85, 0.68, 0.25, 1.0)
            else
                card:SetBackdropBorderColor(0.55, 0.44, 0.24, 0.9)
            end
        end

        local title = card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -10)
        title:SetText(d.title)

        local lblBanker = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lblBanker:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -34)
        lblBanker:SetText("Gold to Banker:")

        local valBanker = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        valBanker:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -34)

        local lblTithe = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        lblTithe:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -56)
        lblTithe:SetText("Guild Tithe:")

        local valTithe = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        valTithe:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -56)

        local divider = card:CreateTexture(nil, "ARTWORK")
        divider:SetHeight(1)
        divider:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -78)
        divider:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -78)
        divider:SetColorTexture(0.78, 0.63, 0.24, 0.35)

        local lblTotal = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        lblTotal:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -86)
        lblTotal:SetText("Total Used:")

        local valTotal = card:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        valTotal:SetPoint("TOPRIGHT", card, "TOPRIGHT", -10, -86)

        card.valBanker = valBanker
        card.valTithe  = valTithe
        card.valTotal  = valTotal

        if d.hold then
            local holdBtn = CreateFrame("Button", "GoldToothClearAllTimeButton", card, "UIPanelButtonTemplate")
            holdBtn:SetSize(cardW - 22, 26)
            holdBtn:SetPoint("BOTTOM", card, "BOTTOM", 0, 12)
            holdBtn:SetText("Hold 5s to Clear All Time")

            local fill = holdBtn:CreateTexture(nil, "OVERLAY")
            fill:SetPoint("TOPLEFT", holdBtn, "TOPLEFT", 2, -2)
            fill:SetPoint("BOTTOMLEFT", holdBtn, "BOTTOMLEFT", 2, 2)
            fill:SetWidth(0.01)
            fill:SetColorTexture(1.0, 0.65, 0.1, 0.55)
            fill:Hide()

            local holding = false
            local elapsedHold = 0

            local function ResetHold()
                holding = false
                elapsedHold = 0
                fill:SetWidth(0.01)
                fill:Hide()
                holdBtn:SetText("Hold 5s to Clear All Time")
            end

            holdBtn:SetScript("OnMouseDown", function(_, button)
                if button ~= "LeftButton" then return end
                holding = true
                elapsedHold = 0
                fill:Show()
            end)

            holdBtn:SetScript("OnMouseUp", function()
                if holding then
                    ResetHold()
                    GT:ShowError("Released early — All Time statistics were NOT cleared.")
                end
            end)

            holdBtn:SetScript("OnLeave", function()
                if holding then
                    ResetHold()
                end
            end)

            holdBtn:SetScript("OnHide", ResetHold)

            holdBtn:SetScript("OnUpdate", function(_, elapsed)
                if not holding then return end
                elapsedHold = elapsedHold + elapsed
                local pct = math.min(1, elapsedHold / HOLD_CLEAR_DURATION)
                local maxW = math.max(1, holdBtn:GetWidth() - 4)
                fill:SetWidth(maxW * pct)
                local remaining = math.max(0, HOLD_CLEAR_DURATION - elapsedHold)
                holdBtn:SetText(string.format("Hold... %.1fs", remaining))

                if elapsedHold >= HOLD_CLEAR_DURATION then
                    ResetHold()
                    GT:ClearStats("allTime")
                end
            end)
        else
            local clearBtn = CreateFrame("Button", nil, card, "UIPanelButtonTemplate")
            clearBtn:SetSize(cardW - 22, 24)
            clearBtn:SetPoint("BOTTOM", card, "BOTTOM", 0, 12)
            clearBtn:SetText("Clear " .. d.title:match("^(.-)%s*%("))
            clearBtn:SetScript("OnClick", function()
                GT:ClearStats(d.key)
            end)
        end

        f.Cards[d.key] = card
    end

    f:SetScript("OnShow", function()
        GT:RefreshStatsUI()
    end)

    self.StatsFrame = f
    return f
end

function GT:RefreshStatsUI()
    if not self.StatsFrame or not self.StatsFrame.Cards then return end
    for key, card in pairs(self.StatsFrame.Cards) do
        local s = self:GetStats(key)
        card.valBanker:SetText(self:FormatCoinString(s.banker))
        card.valTithe:SetText(self:FormatCoinString(s.tithe))
        card.valTotal:SetText(self:FormatCoinString(s.total))
    end

    local allTimeStats = (type(self.GetStats) == "function" and self:GetStats("allTime")) or {}
    local bankerAllTime = allTimeStats.banker or 0

    if self.sections then
        for _, info in pairs(self.sections) do
            if info and info.frame and info.frame.BankerTotalText then
                info.frame.BankerTotalText:SetText("Total Sent to Banker: " .. self:FormatCoinString(bankerAllTime))
            end
        end
    end
end

function GT:ToggleStatsFrame()
    local f = self:CreateStatsFrame()
    if f:IsShown() then
        f:Hide()
    else
        self:RefreshStatsUI()
        f:Show()
    end
end

-- Sticks a "Gold Tooth" tab on the bottom of the Mailbox.
function GT:AttachMailboxTab()
    if not MailFrame or self.MailTab then return end

    local tabIndex = (MailFrame.numTabs or 2) + 1
    local tabTemplate = DoesTemplateExist and DoesTemplateExist("PanelTabButtonTemplate")
        and "PanelTabButtonTemplate"
        or "CharacterFrameTabButtonTemplate"

    local tab = CreateFrame("Button", "GoldToothMailFrameTab", MailFrame, tabTemplate)
    tab:SetID(tabIndex)
    tab:SetText("Gold Tooth")

    -- Tucked onto the bottom-right of the mailbox tabs
    local prevTab = _G["MailFrameTab" .. (tabIndex - 1)] or _G.MailFrameTab2
    if prevTab then
        tab:SetPoint("BOTTOMRIGHT", MailFrame, "BOTTOMRIGHT", -8, -30)
    else
        tab:SetPoint("TOPLEFT", MailFrame, "BOTTOMLEFT", 10, 2)
    end

    if PanelTemplates_TabResize then
        PanelTemplates_TabResize(tab, 0)
    end
    if PanelTemplates_SetNumTabs and MailFrame.numTabs then
        -- Don't touch MailFrame.numTabs unless you enjoy Blizzard taint errors
    end

    tab:SetScript("OnClick", function()
        GT:ToggleMainFrame()
    end)

    if not self._mailTabHooked then
        self._mailTabHooked = true
        if hooksecurefunc and type(MailFrameTab_OnClick) == "function" then
            hooksecurefunc("MailFrameTab_OnClick", function()
                if GT.MainFrame and GT.MainFrame:IsShown() then
                    GT.MainFrame:Hide()
                end
            end)
        end
        if MailFrame.HookScript then
            MailFrame:HookScript("OnHide", function()
                if GT.MainFrame and GT.MainFrame:IsShown() then
                    GT.MainFrame:Hide()
                end
            end)
        end
    end

    self.MailTab = tab
end

function GT:InitUI()
    self:CreateMainFrame()
    self:CreateStatsFrame()

    if MailFrame then
        self:AttachMailboxTab()
    end

    local mailHook = CreateFrame("Frame")
    mailHook:RegisterEvent("MAIL_SHOW")
    mailHook:SetScript("OnEvent", function()
        GT:AttachMailboxTab()
    end)
end
