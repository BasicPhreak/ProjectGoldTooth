-- GoldTooth/Core.lua
-- WoW Forever (1.60.1 / Mainline UI engine)
-- The core addon. Holds SavedVariables, stats, settings, and /goldtooth.
-- Try not to break this one or none of the other folders will do anything.

local ADDON_NAME, ns = ...
local GT = _G.GoldTooth or {}
_G.GoldTooth = GT
GT.version = "2.2.8"
GT.sections = GT.sections or {}
GT.sectionOrder = GT.sectionOrder or {}

local DAY_SEC = 86400
local WEEK_SEC = 86400 * 7
local MONTH_SEC = 86400 * 30

local function EnsureDB()
    GoldToothDB = GoldToothDB or {}
    GoldToothDB.stats = GoldToothDB.stats or {
        events = {}, -- timestamp, kind ("banker" or "tithe"), and copper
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
        pendingCopper = 0,
        trackVendor = true,
        trackAH = true,
        trackLoot = true,
        trackTrade = false,
    }
    GoldToothDB.windowPositions = GoldToothDB.windowPositions or {}
    GoldToothDB.minimap = GoldToothDB.minimap or {
        mode = "minimap",
        angle = 225,
        x = nil,
        y = nil,
        show = true,
    }
    return GoldToothDB
end

function GT:GetDB()
    return EnsureDB()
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


local function GetCharKey()
    local name = UnitName and UnitName("player") or "Unknown"
    local realm = GetRealmName and GetRealmName() or "Realm"
    return tostring(name) .. "-" .. tostring(realm)
end

function GT:GetCharKey()
    return GetCharKey()
end

function GT:RecordStat(kind, amount)
    amount = math.floor(tonumber(amount) or 0)
    if amount <= 0 then return end
    local db = EnsureDB()
    table.insert(db.stats.events, {
        ts = time(),
        kind = kind,
        amount = amount,
        char = GetCharKey(),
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


function GT:SetPendingMoneySource(source, amount)
    self._pendingMoneySource = {
        source = source,
        amount = math.floor(tonumber(amount) or 0),
        ts = GetTime and GetTime() or time(),
    }
end

function GT:ConsumePendingMoneySource(delta)
    local p = self._pendingMoneySource
    if not p then return nil end
    local now = GetTime and GetTime() or time()
    if (now - (p.ts or 0)) > 5.0 then
        self._pendingMoneySource = nil
        return nil
    end
    self._pendingMoneySource = nil
    return p.source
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
        local charKey = GetCharKey()
        for _, e in ipairs(db.stats.events) do
            if e.ts and e.ts >= cutoff and (not e.char or e.char == charKey) then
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
        local charKey = GetCharKey()
        for _, e in ipairs(db.stats.events) do
            if e.ts and (e.ts < cutoff or (e.char and e.char ~= charKey)) then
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
    elseif cmd == "record" then
        if _G.GoldTooth_ToggleGoldRecord then
            _G.GoldTooth_ToggleGoldRecord()
        else
            GT:ShowError("GoldTooth_GoldRecord sub-addon is not loaded.")
        end
    elseif cmd == "help" then
        GT:ShowInfo("Commands:")
        print("  /goldtooth - Toggle main window")
        print("  /goldtooth stats - Toggle Statistics window")
        print("  /goldtooth tithe - Open Guild Tithe Deposit popup")
        print("  /goldtooth banker - Trigger Gold to Banker (at Mailbox)")
        print("  /goldtooth record - Toggle Gold Record window")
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
        EnsureDB()
    elseif event == "PLAYER_LOGIN" then
        EnsureDB()
        if GT.InitUI then GT:InitUI() end
        RegisterSettingsPanel()
        GT:ShowInfo("v" .. GT.version .. " loaded. Type /goldtooth for options.")
    end
end)
