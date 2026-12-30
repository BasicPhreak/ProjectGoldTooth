local ADDON_NAME, ns = ...

local BUTTON_SIZE = 32
local DEFAULT_ANGLE = 225 -- bottom-left-ish of the minimap
local DEFAULT_RADIUS_OFFSET = 10
local DEFAULT_MINIMAP_WIDTH = 140

local function NormalizeAngle(angle)
    angle = tonumber(angle) or DEFAULT_ANGLE
    angle = angle % 360
    if angle < 0 then
        angle = angle + 360
    end
    return angle
end

local function GetDB()
    GoldToothDB = GoldToothDB or {}
    GoldToothDB.minimap = GoldToothDB.minimap or {
        mode = "minimap", -- pinned to minimap or roaming free
        angle = DEFAULT_ANGLE,
        x = nil,
        y = nil,
        show = true,
    }
    if GoldToothDB.minimap.show == nil then
        GoldToothDB.minimap.show = true
    end
    return GoldToothDB.minimap
end

local btn = CreateFrame("Button", "GoldToothMinimapButton", Minimap)
btn:SetSize(BUTTON_SIZE, BUTTON_SIZE)
btn:SetMovable(true)
btn:SetClampedToScreen(true)
btn:RegisterForDrag("LeftButton", "RightButton")
btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

-- Keep it on top so the minimap border doesn't eat it
local function RaiseAboveMinimap()
    btn:SetFrameStrata("HIGH")
    local baseLevel = (Minimap and Minimap.GetFrameLevel and Minimap:GetFrameLevel()) or 1
    btn:SetFrameLevel(math.max(20, baseLevel + 10))
end

RaiseAboveMinimap()

-- Our shiny tooth icon
local icon = btn:CreateTexture(nil, "ARTWORK")
icon:SetAllPoints()
icon:SetTexture("Interface\\AddOns\\GoldTooth\\minimap")
btn.icon = icon

-- Glow on hover
btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight", "ADD")

-- Position helpers
local function UpdateMinimapPosition(angle)
    local mmWidth = (Minimap and Minimap.GetWidth and Minimap:GetWidth()) or 0
    if mmWidth <= 0 then
        mmWidth = DEFAULT_MINIMAP_WIDTH
    end
    local radius = (mmWidth / 2) + DEFAULT_RADIUS_OFFSET
    local normAngle = NormalizeAngle(angle)
    local rad = math.rad(normAngle)
    local x = math.cos(rad) * radius
    local y = math.sin(rad) * radius
    btn:SetParent(Minimap)
    RaiseAboveMinimap()
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function ApplySavedPosition()
    local db = GetDB()
    if db.show == false then
        btn:Hide()
        return
    end
    if db.mode == "free" and db.x and db.y then
        btn:SetParent(UIParent)
        RaiseAboveMinimap()
        btn:ClearAllPoints()
        btn:SetPoint("CENTER", UIParent, "BOTTOMLEFT", db.x, db.y)
    else
        db.mode = "minimap"
        db.angle = NormalizeAngle(db.angle or DEFAULT_ANGLE)
        UpdateMinimapPosition(db.angle)
    end
    btn:Show()
end

-- Lets settings/slash commands hide or show the button
local GT = _G.GoldTooth
if GT then
    function GT:SetMinimapButtonShown(shown)
        local db = GetDB()
        db.show = shown and true or false
        ApplySavedPosition()
    end
end

-- Drag state
local isOrbiting = false
local isFreeDragging = false
local wasDragged = false

btn:SetScript("OnDragStart", function(self, button)
    local db = GetDB()
    wasDragged = true

    if button == "LeftButton" then
        -- Spin around the minimap ring
        isOrbiting = true
        db.mode = "minimap"
        self:SetParent(Minimap)
        RaiseAboveMinimap()
        self:SetScript("OnUpdate", function()
            if not Minimap or not Minimap.GetCenter then return end
            local mx, my = Minimap:GetCenter()
            if not mx or not my then return end
            local cx, cy = GetCursorPosition()
            local scale = (UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale()) or 1
            cx, cy = cx / scale, cy / scale
            local angle = NormalizeAngle(math.deg(math.atan2(cy - my, cx - mx)))
            db.angle = angle
            UpdateMinimapPosition(angle)
        end)
    elseif button == "RightButton" then
        -- Break free and drag wherever
        isFreeDragging = true
        db.mode = "free"
        self:SetParent(UIParent)
        RaiseAboveMinimap()
        self:StartMoving()
    end
end)

btn:SetScript("OnDragStop", function(self)
    local db = GetDB()

    if isOrbiting then
        isOrbiting = false
        self:SetScript("OnUpdate", nil)
        RaiseAboveMinimap()
    end

    if isFreeDragging then
        isFreeDragging = false
        self:StopMovingOrSizing()
        local x, y = self:GetCenter()
        db.x = x
        db.y = y
        self:ClearAllPoints()
        self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
        RaiseAboveMinimap()
    end
end)

-- Clicks toggle windows; drags shouldn't count as clicks
btn:SetScript("OnClick", function(self, button)
    if wasDragged then
        wasDragged = false
        return
    end
    local GTref = _G.GoldTooth
    if not GTref then return end
    if button == "LeftButton" then
        if GTref.ToggleMainFrame then
            GTref:ToggleMainFrame()
        end
    elseif button == "RightButton" then
        if GTref.ToggleStatsFrame then
            GTref:ToggleStatsFrame()
        end
    end
end)

-- Tooltip
btn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Project Gold Tooth", 1, 0.82, 0)
    GameTooltip:AddLine("Left-Click: Toggle Main Window", 1, 1, 1)
    GameTooltip:AddLine("Right-Click: Toggle Statistics Window", 1, 1, 1)
    GameTooltip:AddLine("Left-Drag: Move around minimap", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Right-Drag: Move anywhere on screen", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end)

btn:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

-- Put it back where the user left it on login
local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function()
    ApplySavedPosition()
end)
