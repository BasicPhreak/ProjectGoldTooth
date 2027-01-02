-- Core.lua - handles DB defaults, stats, window positions, and /goldtooth.
-- Everything else plugs into this.

local ADDON_NAME, ns = ...
local GT = _G.GoldTooth or {}
_G.GoldTooth = GT
GT.version = "2.6.6"
GT.releaseDate = "2027-01-01"
GT.sections = GT.sections or {}
GT.sectionOrder = GT.sectionOrder or {}

local DAY_SEC = 86400
local WEEK_SEC = 86400 * 7
local MONTH_SEC = 86400 * 30

local function EnsureDB()
    GoldToothDB = GoldToothDB or {}
    GoldToothDB.stats = GoldToothDB.stats or {
        events = {}, -- { ts = epoch, kind = "banker"|"tithe", amount = copper }
        allTime = { banker = 0, tithe = 0 },
    }
    GoldToothDB.stats.events = GoldToothDB.stats.events or {}
    GoldToothDB.stats.allTime = GoldToothDB.stats.allTime or { banker = 0, tithe = 0 }
    GoldToothDB.banker = GoldToothDB.banker or {
        firstName = "",
        lastName = "",
        keepGold = 0,
    }
    GoldToothDB.tithe = GoldToothDB.tithe or {
        percent = 10,
        masterPercent = 10,
        lockAll = true,
        pendingCopper = 0,
        sourcePercents = {
            loot = 10,
            vendor = 10,
            ah = 10,
            mail = 10,
            trade = 10,
        },
        trackVendor = true,
        trackAH = true,
        trackLoot = true,
        trackTrade = true,
    }
    GoldToothDB.minimap = GoldToothDB.minimap or {
        mode = "minimap",
        angle = 225,
        x = nil,
        y = nil,
        show = true,
    }
    GoldToothDB.windowPositions = GoldToothDB.windowPositions or {}
    return GoldToothDB
end

function GT:GetDB()
    return EnsureDB()
end

function GT:SaveWindowPosition(frameName, frame)
    if not frameName or not frame or not frame.GetPoint then return end
    local point, _, relPoint, x, y = frame:GetPoint()
    if not point or not relPoint then return end
    local db = EnsureDB()
    db.windowPositions[frameName] = {
        point = point,
        relPoint = relPoint,
        x = x or 0,
        y = y or 0,
    }
end

function GT:PlaceBesideFrame(frame, anchor, padding)
    if not frame or not frame.SetPoint then return false end
    padding = padding or 12
    frame:ClearAllPoints()

    if not anchor or not anchor.IsShown or not anchor:IsShown() then
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        return false
    end

    local screenW = UIParent:GetWidth() or 1024
    local anchorRight = anchor:GetRight() or 0
    local anchorLeft = anchor:GetLeft() or 0
    local frameW = frame:GetWidth() or 360

    if (anchorRight + padding + frameW) <= screenW then
        frame:SetPoint("TOPLEFT", anchor, "TOPRIGHT", padding, 0)
    elseif (anchorLeft - padding - frameW) >= 0 then
        frame:SetPoint("TOPRIGHT", anchor, "TOPLEFT", -padding, 0)
    else
        frame:SetPoint("TOPLEFT", anchor, "TOPLEFT", 24, -24)
    end
    return true
end

function GT:RestoreWindowPosition(frameName, frame, defaultPoint, defaultRelPoint, defaultX, defaultY, anchor)
    if not frameName or not frame or not frame.SetPoint then return false end
    local db = EnsureDB()
    local pos = db.windowPositions[frameName]
    frame:ClearAllPoints()
    if pos and pos.point and pos.relPoint then
        frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x or 0, pos.y or 0)
        return true
    end
    if anchor and self.PlaceBesideFrame then
        return self:PlaceBesideFrame(frame, anchor, 12)
    end
    frame:SetPoint(defaultPoint or "CENTER", UIParent, defaultRelPoint or "CENTER", defaultX or 0, defaultY or 0)
    return false
end

function GT:ResetAllWindowPositions()
    local db = EnsureDB()
    db.windowPositions = {}
    if _G.GoldTooth_GoldRecordDB and _G.GoldTooth_GoldRecordDB.settings then
        _G.GoldTooth_GoldRecordDB.settings.point = { "CENTER", "UIParent", "CENTER", 0, 0 }
        _G.GoldTooth_GoldRecordDB.settings.miniPoint = { "CENTER", "UIParent", "CENTER", 0, -180 }
        _G.GoldTooth_GoldRecordDB.settings.dateSearchPoint = { "CENTER", "UIParent", "CENTER", 260, 0 }
    end
    self:ShowInfo("All window positions reset to defaults.")
end

function GT:FormatCoinString(copper)
    copper = math.floor(tonumber(copper) or 0)
    local isNeg = copper < 0
    local absC = math.abs(copper)
    local g = math.floor(absC / 10000)
    local s = math.floor((absC % 10000) / 100)
    local c = absC % 100
    local str = string.format("%d|cffffd100g|r %02d|cffc7c7cfs|r %02d|cffeda55fc|r", g, s, c)
    if isNeg then
        return "|cffff5555-|r" .. str
    end
    return str
end

function GT:ShowError(msg)
    if UIErrorsFrame and UIErrorsFrame.AddMessage then
        UIErrorsFrame:AddMessage(tostring(msg), 1.0, 0.25, 0.25, 1.0)
    end
    print("|cffffd100Gold Tooth:|r |cffff5555" .. tostring(msg) .. "|r")
end

function GT:ShowInfo(msg)
    print("|cffffd100Gold Tooth:|r " .. tostring(msg))
end

function GT:RecordStat(kind, amount)
    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 then return end
    local db = EnsureDB()
    table.insert(db.stats.events, {
        ts = time(),
        kind = kind,
        amount = amount,
    })
    if kind == "banker" then
        db.stats.allTime.banker = (db.stats.allTime.banker or 0) + amount
    elseif kind == "tithe" then
        db.stats.allTime.tithe = (db.stats.allTime.tithe or 0) + amount
    end
    if self.RefreshStatsUI then
        self:RefreshStatsUI()
    end
end

function GT:GetStats(periodKey)
    local db = EnsureDB()
    local banker, tithe = 0, 0

    if periodKey == "allTime" then
        banker = db.stats.allTime.banker or 0
        tithe = db.stats.allTime.tithe or 0
    else
        local now = time()
        local window = DAY_SEC
        if periodKey == "lastWeek" then
            window = WEEK_SEC
        elseif periodKey == "lastMonth" then
            window = MONTH_SEC
        end
        local cutoff = now - window
        for _, e in ipairs(db.stats.events) do
            local ts = (GT.Events and GT.Events.GetTimestamp and GT.Events.GetTimestamp(e)) or e.ts or e.t or 0
            if ts > 0 and ts >= cutoff then
                if e.kind == "banker" then
                    banker = banker + (e.amount or 0)
                elseif e.kind == "tithe" then
                    tithe = tithe + (e.amount or 0)
                end
            end
        end
    end

    return {
        banker = banker,
        tithe = tithe,
        total = banker + tithe,
    }
end

function GT:ClearStats(periodKey)
    local db = EnsureDB()
    if periodKey == "allTime" then
        db.stats.events = {}
        db.stats.allTime.banker = 0
        db.stats.allTime.tithe = 0
        self:ShowInfo("All Time statistics cleared.")
    else
        local now = time()
        local window = DAY_SEC
        if periodKey == "lastWeek" then
            window = WEEK_SEC
        elseif periodKey == "lastMonth" then
            window = MONTH_SEC
        end
        local cutoff = now - window
        local kept = {}
        for _, e in ipairs(db.stats.events) do
            local ts = (GT.Events and GT.Events.GetTimestamp and GT.Events.GetTimestamp(e)) or e.ts or e.t or 0
            if ts > 0 and ts < cutoff then
                table.insert(kept, e)
            end
        end
        db.stats.events = kept
        self:ShowInfo("Cleared " .. tostring(periodKey) .. " statistics.")
    end
    if self.RefreshStatsUI then
        self:RefreshStatsUI()
    end
end

function GT:RegisterSection(key, info)
    if not key or not info then return end
    if not self.sections[key] then
        table.insert(self.sectionOrder, key)
    end
    self.sections[key] = info
    if self.MainFrame then
        self:RebuildMainSections()
    end
end

local function RegisterSettingsPanel()
    if not Settings or not Settings.RegisterCanvasLayoutCategory then return end
    local panel = CreateFrame("Frame", "GoldToothSettingsPanel")
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("Gold Tooth v" .. GT.version)

    local desc = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    desc:SetWidth(520)
    desc:SetJustifyH("LEFT")
    desc:SetText("Manage your modular gold suite: Gold to Banker, Guild Tithe, and Gold Record.")

    local openBtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    openBtn:SetSize(180, 26)
    openBtn:SetPoint("TOPLEFT", desc, "BOTTOMLEFT", 0, -16)
    openBtn:SetText("Open Gold Tooth Window")
    openBtn:SetScript("OnClick", function()
        if GT.ToggleMainFrame then GT:ToggleMainFrame() end
    end)

    local category = Settings.RegisterCanvasLayoutCategory(panel, "Gold Tooth")
    Settings.RegisterAddOnCategory(category)
end

function GT:HandleStagingCommand(rest)
    local st = GT.Staging or (GoldTooth and GoldTooth.Staging)
    if not st then
        GT:ShowError("GoldTooth.Staging module is not loaded.")
        return
    end
    local sub = (rest or ""):match("^%s*(%S*)%s*$"):lower()
    if sub == "" or sub == "status" then
        local buckets = (GoldToothDB and GoldToothDB.staging and GoldToothDB.staging.buckets) or {}
        print(string.format(
            "GoldTooth Staging: %s | snapshots=%d | heartbeat=%d",
            st.IsEnabled() and "ON" or "OFF",
            #(buckets.snapshots or {}),
            #(buckets.heartbeat or {})
        ))
    elseif sub == "on" then
        st.SetEnabled(true)
        print("GoldTooth Staging: ON")
    elseif sub == "off" then
        st.SetEnabled(false)
        print("GoldTooth Staging: OFF")
    elseif sub == "snap" then
        print("GoldTooth Staging snapshot:", tostring(st.ProbeSnapshot()))
    elseif sub == "hb" then
        print("GoldTooth Staging heartbeat:", tostring(st.ProbeHeartbeat()))
    elseif sub == "clear" then
        st.ClearBucket()
        print("GoldTooth Staging: buckets cleared.")
    else
        print("Usage: /goldtooth staging [status|on|off|snap|hb|clear]")
    end
end

SLASH_GOLDTOOTH1 = "/goldtooth"
SlashCmdList["GOLDTOOTH"] = function(msg)
    local cmd = (msg or ""):match("^%s*(.-)%s*$"):lower()
    if cmd == "stats" then
        if GT.ToggleStatsFrame then GT:ToggleStatsFrame() end
    elseif cmd == "tithe" then
        if GT.OpenGuildTithePopup then
            GT:OpenGuildTithePopup()
        else
            GT:ShowError("GoldTooth_GuildTithe sub-addon is not loaded.")
        end
    elseif cmd == "banker" then
        if GT.SendGoldToBanker then
            GT:SendGoldToBanker()
        else
            GT:ShowError("GoldTooth_GoldToBanker sub-addon is not loaded.")
        end
    elseif cmd == "record" or cmd == "goldrecord" then
        if _G.GoldTooth_ToggleGoldRecord then
            _G.GoldTooth_ToggleGoldRecord()
        else
            GT:ShowError("GoldTooth_GoldRecord sub-addon is not loaded.")
        end
    elseif cmd == "history" then
        if _G.GoldTooth_ToggleHistory then
            _G.GoldTooth_ToggleHistory()
        else
            GT:ShowError("GoldTooth_GoldRecord sub-addon is not loaded.")
        end
    elseif cmd == "resetpos" then
        GT:ResetAllWindowPositions()
    elseif cmd == "staging" or cmd:match("^staging%s+") then
        local rest = cmd:match("^staging%s*(.-)%s*$") or ""
        GT:HandleStagingCommand(rest)
    elseif cmd == "help" then
        GT:ShowInfo("Commands:")
        print("  /goldtooth - Toggle main window")
        print("  /goldtooth stats - Toggle Statistics window")
        print("  /goldtooth tithe - Open Guild Tithe Deposit popup")
        print("  /goldtooth banker - Trigger Gold to Banker (at Mailbox)")
        print("  /goldtooth record - Toggle Gold Record window")
        print("  /goldtooth history - Toggle Gold Record History search window")
        print("  /goldtooth resetpos - Reset all saved window positions")
        print("  /goldtooth staging [status|on|off|snap|hb|clear] - Staging controls")
        print("  /goldtooth help - Show this help list")
    else
        if GT.ToggleMainFrame then GT:ToggleMainFrame() end
    end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        local db = EnsureDB()
        if GT.Events and GT.Events.MigrateTimestamps then
            GT.Events.MigrateTimestamps(db, false)
        end
    elseif event == "PLAYER_LOGIN" then
        EnsureDB()
        if GT.InitUI then GT:InitUI() end
        RegisterSettingsPanel()
        GT:ShowInfo("v" .. GT.version .. " loaded. Type /goldtooth for options.")
    end
end)
