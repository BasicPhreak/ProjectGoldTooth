-- UI.lua - main window, stats window, and the mailbox tab.

local GT = _G.GoldTooth
if not GT then return end

local HOLD_CLEAR_DURATION = 5.0

local function CreateBackdropFrame(name, parent)
    local f = CreateFrame("Frame", name, parent, "BackdropTemplate")
    if not f.SetBackdrop and BackdropTemplateMixin then
        Mixin(f, BackdropTemplateMixin)
    end
    return f
end

local function CreateWowWindow(name, width, height, titleText, defaultPoint, defaultRelPoint, defaultX, defaultY)
    local template = "BasicFrameTemplateWithInset"
    local f = CreateFrame("Frame", name, UIParent, template)
    f:SetSize(width, height)
    if GT.RestoreWindowPosition then
        GT:RestoreWindowPosition(name, f, defaultPoint or "CENTER", defaultRelPoint or "CENTER", defaultX or 0, defaultY or 0)
    else
        f:SetPoint(defaultPoint or "CENTER", UIParent, defaultRelPoint or "CENTER", defaultX or 0, defaultY or 0)
    end
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if GT.SaveWindowPosition then
            GT:SaveWindowPosition(name, self)
        end
    end)
    f:HookScript("OnHide", function(self)
        if GT.SaveWindowPosition then
            GT:SaveWindowPosition(name, self)
        end
    end)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:HookScript("OnMouseDown", function(self)
        self:Raise()
    end)
    f:HookScript("OnShow", function(self)
        self:Raise()
    end)
    if f.Bg and f.Bg.SetAlpha then
        f.Bg:SetAlpha(1.0)
    end
    f:Hide()

    if f.TitleText then
        f.TitleText:SetText(titleText)
    end
    if UISpecialFrames then
        local exists = false
        for _, existing in ipairs(UISpecialFrames) do
            if existing == name then exists = true; break end
        end
        if not exists then
            table.insert(UISpecialFrames, name)
        end
    end
    return f
end

GT.CreateWowWindow = CreateWowWindow
GT.CreateBackdropFrame = CreateBackdropFrame

function GT:CreateMainFrame()
    if self.MainFrame then return self.MainFrame end

    local f = CreateWowWindow("GoldToothMainFrame", 400, 482, GT.suiteTitle or "Gold Tooth", "CENTER", "CENTER", 180, 20)

    local container = CreateFrame("Frame", nil, f)
    container:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -36)
    container:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -36)
    container:SetHeight(320)
    f.SectionContainer = container

    -- bottom nav buttons
    local statsBtn = CreateFrame("Button", "GoldToothOpenStatsButton", f, "UIPanelButtonTemplate")
    statsBtn:SetSize(116, 26)
    statsBtn:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 14)
    statsBtn:SetText("Statistics")
    statsBtn:SetScript("OnClick", function()
        GT:ToggleStatsFrame()
    end)
    f.StatsButton = statsBtn

    local recordBtn = CreateFrame("Button", "GoldToothOpenRecordButton", f, "UIPanelButtonTemplate")
    recordBtn:SetSize(116, 26)
    recordBtn:SetPoint("LEFT", statsBtn, "RIGHT", 12, 0)
    recordBtn:SetText("Gold Record")
    recordBtn:SetScript("OnClick", function()
        if _G.GoldTooth_ToggleGoldRecord then
            _G.GoldTooth_ToggleGoldRecord()
        else
            GT:ShowError("GoldTooth_GoldRecord sub-addon is not loaded.")
        end
    end)
    f.RecordButton = recordBtn

    local historyBtn = CreateFrame("Button", "GoldToothOpenHistoryButton", f, "UIPanelButtonTemplate")
    historyBtn:SetSize(116, 26)
    historyBtn:SetPoint("LEFT", recordBtn, "RIGHT", 12, 0)
    historyBtn:SetText("History")
    historyBtn:SetScript("OnClick", function()
        if _G.GoldTooth_ToggleHistory then
            _G.GoldTooth_ToggleHistory()
        else
            GT:ShowError("GoldTooth_GoldRecord sub-addon is not loaded.")
        end
    end)
    f.HistoryButton = historyBtn

    -- minimap toggle
    local minimapCheck = CreateFrame("CheckButton", "GoldToothShowMinimapCheck", f, "UICheckButtonTemplate")
    minimapCheck:SetSize(24, 24)
    minimapCheck:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 46)
    local mmText = minimapCheck.Text or _G[minimapCheck:GetName() .. "Text"]
    if mmText then
        mmText:SetText("Show Minimap Button")
    end
    local mdb = (GT.GetDB and GT:GetDB().minimap) or {}
    minimapCheck:SetChecked(mdb.show ~= false)
    minimapCheck:SetScript("OnClick", function(self)
        local show = self:GetChecked() and true or false
        if GT.SetMinimapButtonShown then
            GT:SetMinimapButtonShown(show)
        else
            local db = GT:GetDB()
            db.minimap = db.minimap or {}
            db.minimap.show = show
            if GT.MinimapButton then
                if show then
                    if GT.ApplyMinimapPosition then GT.ApplyMinimapPosition() end
                    GT.MinimapButton:Show()
                else
                    GT.MinimapButton:Hide()
                end
            end
        end
    end)
    f.MinimapCheck = minimapCheck

    -- version stamp
    local buildText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    buildText:SetPoint("RIGHT", f, "BOTTOMRIGHT", -16, 58)
    buildText:SetJustifyH("RIGHT")
    buildText:SetTextColor(0.68, 0.68, 0.68, 1)
    local ver = GT.version or "2.6.5"
    local rDate = GT.releaseDate or "2026-12-30"
    buildText:SetText(string.format("v%s  •  Last Build: %s", ver, rDate))
    f.BuildText = buildText

    self.MainFrame = f
    self:RebuildMainSections()
    return f
end

function GT:RebuildMainSections()
    if not self.MainFrame or not self.MainFrame.SectionContainer then return end
    local container = self.MainFrame.SectionContainer
    local yOffset = 0

    local allTimeStats = (type(self.GetStats) == "function" and self:GetStats("allTime")) or {}
    local bankerAllTime = allTimeStats.banker or 0
    local titheAllTime = allTimeStats.tithe or 0

    for _, key in ipairs(self.sectionOrder) do
        local info = self.sections[key]
        if info then
            local isBanker = (key == "banker") or (type(info.title) == "string" and info.title:find("Banker") ~= nil)
            local isTithe = (key == "tithe") or (type(info.title) == "string" and info.title:find("Tithe") ~= nil)
            if not info.frame then
                local section = CreateBackdropFrame("GoldToothSection_" .. key, container)
                section:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -yOffset)
                section:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, -yOffset)
                section:SetHeight(info.height or 120)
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
                body:SetPoint("BOTTOMRIGHT", section, "BOTTOMRIGHT", -10, (isBanker or isTithe) and 26 or 8)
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
                if isTithe then
                    local titheTotal = section:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    titheTotal:SetPoint("BOTTOMLEFT", section, "BOTTOMLEFT", 10, 8)
                    titheTotal:SetText("Total Tithe Deposited: " .. self:FormatCoinString(titheAllTime))
                    section.TitheTotalText = titheTotal
                end
            else
                info.frame:ClearAllPoints()
                info.frame:SetPoint("TOPLEFT", container, "TOPLEFT", 0, -yOffset)
                info.frame:SetPoint("TOPRIGHT", container, "TOPRIGHT", 0, -yOffset)
                info.frame:Show()

                if info.frame.BankerTotalText then
                    info.frame.BankerTotalText:SetText("Total Sent to Banker: " .. self:FormatCoinString(bankerAllTime))
                end
                if info.frame.TitheTotalText then
                    info.frame.TitheTotalText:SetText("Total Tithe Deposited: " .. self:FormatCoinString(titheAllTime))
                end
            end
            yOffset = yOffset + (info.height or 120) + 10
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

    local desiredHeight = math.max(265, yOffset + 124)
    self.MainFrame:SetHeight(desiredHeight)
    container:SetHeight(math.max(120, yOffset))

    if self.RefreshTitheUI then
        self:RefreshTitheUI()
    end
end

function GT:ToggleMainFrame()
    local f = self:CreateMainFrame()
    if f:IsShown() then
        f:Hide()
    else
        self:RestoreWindowPosition("GoldToothMainFrame", f, "CENTER", "CENTER", 180, 20)
        self:RebuildMainSections()
        if f.MinimapCheck and GT.GetDB then
            local mdb = GT:GetDB().minimap or {}
            f.MinimapCheck:SetChecked(mdb.show ~= false)
        end
        f:Show()
    end
end

function GT:CreateStatsFrame()
    if self.StatsFrame then return self.StatsFrame end

    local f = CreateWowWindow("GoldToothStatsFrame", 460, 410, "Gold Tooth - Statistics", "CENTER", "CENTER", 0, 0)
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
        card:SetPoint("TOPLEFT", f, "TOPLEFT", 16 + d.col * (cardW + padX), -38 - d.row * (cardH + padY))
        if card.SetBackdrop then
            card:SetBackdrop({
                bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 16, edgeSize = 14,
                insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            card:SetBackdropColor(0.08, 0.06, 0.04, 1.0)
            card:SetBackdropBorderColor(d.hold and 0.85 or 0.55, d.hold and 0.68 or 0.44, 0.25, d.hold and 1.0 or 0.9)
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

            local holding, elapsedHold = false, 0
            local function ResetHold()
                holding, elapsedHold = false, 0
                fill:SetWidth(0.01); fill:Hide()
                holdBtn:SetText("Hold 5s to Clear All Time")
            end

            holdBtn:SetScript("OnMouseDown", function(_, button)
                if button ~= "LeftButton" then return end
                holding = true; elapsedHold = 0; fill:Show()
            end)
            holdBtn:SetScript("OnMouseUp", function()
                if holding then
                    ResetHold()
                    GT:ShowError("Released early - All Time statistics were NOT cleared.")
                end
            end)
            holdBtn:SetScript("OnLeave", function() if holding then ResetHold() end end)
            holdBtn:SetScript("OnHide", ResetHold)
            holdBtn:SetScript("OnUpdate", function(_, elapsed)
                if not holding then return end
                elapsedHold = elapsedHold + elapsed
                local pct = math.min(1, elapsedHold / HOLD_CLEAR_DURATION)
                fill:SetWidth(math.max(1, holdBtn:GetWidth() - 4) * pct)
                holdBtn:SetText(string.format("Hold... %.1fs", math.max(0, HOLD_CLEAR_DURATION - elapsedHold)))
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
            clearBtn:SetScript("OnClick", function() GT:ClearStats(d.key) end)
        end

        f.Cards[d.key] = card
    end

    f:SetScript("OnShow", function() GT:RefreshStatsUI() end)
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
            if info and info.frame and info.frame.TitheTotalText then
                info.frame.TitheTotalText:SetText("Total Tithe Deposited: " .. self:FormatCoinString(allTimeStats.tithe or 0))
            end
        end
    end
end

function GT:ToggleStatsFrame()
    local f = self:CreateStatsFrame()
    if f:IsShown() then
        f:Hide()
    else
        self:RestoreWindowPosition("GoldToothStatsFrame", f, "CENTER", "CENTER", 0, 0, self.MainFrame)
        self:RefreshStatsUI()
        f:Show()
    end
end

function GT:AttachMailboxTab()
    if not MailFrame or self.MailTab then return end
    local tabIndex = (MailFrame.numTabs or 2) + 1
    local tabTemplate = DoesTemplateExist and DoesTemplateExist("PanelTabButtonTemplate")
        and "PanelTabButtonTemplate"
        or "CharacterFrameTabButtonTemplate"
    local tab = CreateFrame("Button", "GoldToothMailFrameTab", MailFrame, tabTemplate)
    tab:SetID(tabIndex)
    tab:SetText("Gold Tooth")

    local prevTab = _G["MailFrameTab" .. (tabIndex - 1)] or _G.MailFrameTab2
    if prevTab then
        tab:SetPoint("BOTTOMRIGHT", MailFrame, "BOTTOMRIGHT", -8, -30)
    else
        tab:SetPoint("TOPLEFT", MailFrame, "BOTTOMLEFT", 10, 2)
    end
    PanelTemplates_TabResize(tab, 0)
    tab:SetScript("OnClick", function() GT:ToggleMainFrame() end)
    self.MailTab = tab
end

function GT:InitUI()
    self:CreateMainFrame()
    self:CreateStatsFrame()
    if MailFrame then self:AttachMailboxTab() end
    local mailHook = CreateFrame("Frame")
    mailHook:RegisterEvent("MAIL_SHOW")
    mailHook:SetScript("OnEvent", function() GT:AttachMailboxTab() end)
end
