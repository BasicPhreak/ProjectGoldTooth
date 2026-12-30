-- GoldTooth_GoldToBanker/GoldToBanker.lua
-- Adds the "Gold to Banker" section and drops a button on the Send Mail window.
-- Now you have no excuse for leaving gold sitting on an alt.

local GT = _G.GoldTooth
if not GT then return end

local function GetBankerDB()
    local db = GT:GetDB()
    db.banker = db.banker or { firstName = "", lastName = "", keepGold = 0 }
    return db.banker
end

local function GetRecipientName()
    local b = GetBankerDB()
    local first = (b.firstName or ""):match("^%s*(.-)%s*$") or ""
    local last = (b.lastName or ""):match("^%s*(.-)%s*$") or ""
    if first == "" then return "" end
    if last ~= "" then
        return first .. " " .. last
    end
    return first
end

function GT:SendGoldToBanker()
    if not MailFrame or not MailFrame:IsShown() then
        GT:ShowError("Open a Mailbox first to send gold to your banker.")
        return
    end
    local recipient = GetRecipientName()
    if recipient == "" then
        GT:ShowError("Set your Banker character's First Name in Gold Tooth settings.")
        if GT.ToggleMainFrame then GT:ToggleMainFrame() end
        return
    end

    local b = GetBankerDB()
    local keepCopper = math.floor((tonumber(b.keepGold) or 0) * 10000)
    local postage = (GetSendMailPrice and GetSendMailPrice()) or 30
    local current = GetMoney()
    local excess = current - keepCopper - postage

    if excess <= 0 then
        GT:ShowError("Not enough excess gold above your reserve + postage.")
        return
    end

    local subject = "Gold Tooth [" .. GT:FormatCoinString(excess):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") .. "]"
    if GT.SetPendingMoneySource then
        GT:SetPendingMoneySource("Gold to Banker", -(excess + postage))
    end
    local ok, err = pcall(function()
        SetSendMailMoney(excess)
        SendMail(recipient, subject, "Automated excess gold transfer via Project Gold Tooth.")
    end)
    if not ok then
        if GT.ConsumePendingMoneySource then GT:ConsumePendingMoneySource(0) end
        GT:ShowError("Failed to send mail: " .. tostring(err))
        return
    end
    GT:RecordStat("banker", excess)
    GT:ShowInfo("Sent " .. GT:FormatCoinString(excess) .. " to " .. recipient .. ".")
end

local sendBtn = nil
local function AttachSendMailButton()
    if not SendMailFrame or sendBtn then return end
    sendBtn = CreateFrame("Button", "GoldToothSendToBankerButton", SendMailFrame, "UIPanelButtonTemplate")
    sendBtn:SetSize(130, 22)
    sendBtn:SetPoint("BOTTOMRIGHT", SendMailFrame, "BOTTOMRIGHT", -12, 12)
    sendBtn:SetText("Gold to Banker")
    sendBtn:SetScript("OnClick", function() GT:SendGoldToBanker() end)
end

local function BuildBankerSection(body)
    local b = GetBankerDB()

    local firstLbl = body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    firstLbl:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -2)
    firstLbl:SetText("First Name:")

    local firstBox = CreateFrame("EditBox", "GoldToothBankerFirstNameBox", body, "InputBoxTemplate")
    firstBox:SetSize(140, 20)
    firstBox:SetPoint("TOPLEFT", firstLbl, "BOTTOMLEFT", 4, -4)
    firstBox:SetAutoFocus(false)
    firstBox:SetText(b.firstName or "")
    local function CommitFirstName(self)
        b.firstName = (self:GetText() or ""):match("^%s*(.-)%s*$") or ""
    end
    firstBox:SetScript("OnTextChanged", CommitFirstName)
    firstBox:SetScript("OnEnterPressed", function(self) CommitFirstName(self); self:ClearFocus() end)
    firstBox:SetScript("OnEditFocusLost", CommitFirstName)

    local lastLbl = body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lastLbl:SetPoint("TOPLEFT", body, "TOPLEFT", 168, -2)
    lastLbl:SetText("Last Name:")

    local lastBox = CreateFrame("EditBox", "GoldToothBankerLastNameBox", body, "InputBoxTemplate")
    lastBox:SetSize(140, 20)
    lastBox:SetPoint("TOPLEFT", lastLbl, "BOTTOMLEFT", 4, -4)
    lastBox:SetAutoFocus(false)
    lastBox:SetText(b.lastName or "")
    local function CommitLastName(self)
        b.lastName = (self:GetText() or ""):match("^%s*(.-)%s*$") or ""
    end
    lastBox:SetScript("OnTextChanged", CommitLastName)
    lastBox:SetScript("OnEnterPressed", function(self) CommitLastName(self); self:ClearFocus() end)
    lastBox:SetScript("OnEditFocusLost", CommitLastName)

    firstBox:SetScript("OnTabPressed", function() lastBox:SetFocus() end)
    lastBox:SetScript("OnTabPressed", function() firstBox:SetFocus() end)

    local keepLbl = body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    keepLbl:SetPoint("TOPLEFT", firstBox, "BOTTOMLEFT", -4, -10)
    keepLbl:SetText("Keep Reserve (Gold):")

    local keepBox = CreateFrame("EditBox", "GoldToothBankerKeepGoldBox", body, "InputBoxTemplate")
    keepBox:SetSize(90, 20)
    keepBox:SetPoint("LEFT", keepLbl, "RIGHT", 10, 0)
    keepBox:SetAutoFocus(false)
    keepBox:SetNumeric(true)
    keepBox:SetText(tostring(math.max(0, tonumber(b.keepGold) or 0)))
    local function CommitKeepGold(self)
        local txt = self:GetText() or ""
        if txt == "" then return end
        local val = math.max(0, math.floor(tonumber(txt) or 0))
        b.keepGold = val
    end
    keepBox:SetScript("OnTextChanged", CommitKeepGold)
    keepBox:SetScript("OnEnterPressed", function(self)
        local val = math.max(0, math.floor(tonumber(self:GetText()) or 0))
        b.keepGold = val
        self:SetText(tostring(val))
        self:ClearFocus()
    end)
    keepBox:SetScript("OnEditFocusLost", function(self)
        local val = math.max(0, math.floor(tonumber(self:GetText()) or 0))
        b.keepGold = val
        self:SetText(tostring(val))
    end)

    body:SetScript("OnHide", function()
        CommitFirstName(firstBox)
        CommitLastName(lastBox)
        local val = math.max(0, math.floor(tonumber(keepBox:GetText()) or 0))
        b.keepGold = val
    end)

    local sendNow = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
    sendNow:SetSize(120, 22)
    sendNow:SetPoint("LEFT", keepBox, "RIGHT", 12, 0)
    sendNow:SetText("Send Now")
    sendNow:SetScript("OnClick", function() GT:SendGoldToBanker() end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("MAIL_SHOW")
f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        GT:RegisterSection("banker", {
            title = "Gold to Banker",
            height = 128,
            build = BuildBankerSection,
        })
        if SendMailFrame then AttachSendMailButton() end
    elseif event == "MAIL_SHOW" then
        AttachSendMailButton()
    end
end)
