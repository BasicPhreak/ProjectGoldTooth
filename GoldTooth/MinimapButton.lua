-- MinimapButton.lua - left-drag hugs the ring, right-drag drops it anywhere, click toggles the window.

local GT = _G.GoldTooth
if not GT then return end

local ICON_PATH = "Interface\\AddOns\\GoldTooth\\Media\\minimap.tga"
local PADDING = 10

local function GetMinimapDB()
    local db = GT:GetDB()
    db.minimap = db.minimap or {
        mode = "minimap",
        angle = 225,
        x = nil,
        y = nil,
        show = true,
    }
    return db.minimap
end

local btn = CreateFrame("Button", "GoldToothMinimapButton", Minimap)
btn:SetSize(32, 32)
btn:SetFrameStrata("HIGH")
btn:SetFrameLevel(100)
btn:SetMovable(true)
btn:EnableMouse(true)
btn:RegisterForDrag("LeftButton", "RightButton")
btn:RegisterForClicks("LeftButtonUp")
btn:SetClampedToScreen(true)

local bg = btn:CreateTexture(nil, "BACKGROUND")
bg:SetSize(22, 22)
bg:SetPoint("CENTER", 0, 0)
bg:SetColorTexture(0.05, 0.05, 0.05, 0.75)

local icon = btn:CreateTexture(nil, "ARTWORK")
icon:SetSize(22, 22)
icon:SetPoint("CENTER", 0, 0)
icon:SetTexture(ICON_PATH)
icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

local border = btn:CreateTexture(nil, "OVERLAY")
border:SetSize(54, 54)
border:SetPoint("TOPLEFT", -1, 1)
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

local function ApplyPosition()
    local m = GetMinimapDB()
    btn:ClearAllPoints()
    if m.mode == "free" and m.x and m.y then
        btn:SetParent(UIParent)
        btn:SetFrameStrata("HIGH")
        btn:SetFrameLevel(100)
        btn:SetPoint("CENTER", UIParent, "BOTTOMLEFT", m.x, m.y)
    else
        btn:SetParent(Minimap)
        btn:SetFrameStrata("HIGH")
        btn:SetFrameLevel(math.max(100, (Minimap:GetFrameLevel() or 0) + 10))
        local rad = math.rad(m.angle or 225)
        local radius = (Minimap:GetWidth() / 2) + PADDING
        local x = math.cos(rad) * radius
        local y = math.sin(rad) * radius
        btn:SetPoint("CENTER", Minimap, "CENTER", x, y)
    end
end

local dragMode = nil
local wasDragged = false
btn:SetScript("OnDragStart", function(self, button)
    wasDragged = true
    if button == "LeftButton" then
        dragMode = "minimap"
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            cx, cy = cx / scale, cy / scale
            local angle = math.deg(math.atan2(cy - my, cx - mx))
            local m = GetMinimapDB()
            m.mode = "minimap"
            m.angle = angle
            ApplyPosition()
        end)
    elseif button == "RightButton" then
        wasDragged = true
        dragMode = "free"
        self:SetParent(UIParent)
        self:StartMoving()
    end
end)

btn:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
    if dragMode == "free" then
        self:StopMovingOrSizing()
        local cx, cy = self:GetCenter()
        local m = GetMinimapDB()
        m.mode = "free"
        m.x = cx
        m.y = cy
    end
    dragMode = nil
    ApplyPosition()
end)

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    local m = GetMinimapDB()
    if m.show == false then
        btn:Hide()
    else
        ApplyPosition()
        btn:Show()
    end
end)

btn:SetScript("OnClick", function(self, button)
    if wasDragged then
        wasDragged = false
        return
    end
    if button == "LeftButton" and GT.ToggleMainFrame then
        GT:ToggleMainFrame()
    end
end)

btn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Gold Tooth", 1, 0.82, 0)
    GameTooltip:AddLine("Left-click: Open/close window", 1, 1, 1)
    GameTooltip:AddLine("Left-drag: Move around the ring", 0.85, 0.85, 0.85)
    GameTooltip:AddLine("Right-drag: Move around the screen", 0.85, 0.85, 0.85)
    GameTooltip:Show()
end)

btn:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

function GT:SetMinimapButtonShown(show)
    local m = GetMinimapDB()
    m.show = show and true or false
    if m.show then
        ApplyPosition()
        btn:Show()
    else
        btn:Hide()
    end
end

GT.MinimapButton = btn
GT.ApplyMinimapPosition = ApplyPosition
