-- GoldToBanker.lua - ships excess gold over to your banker alt.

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
    local current = GetMoney() or 0
    local excess = current - keepCopper - postage

    if excess <= 0 then
        GT:ShowError("Not enough excess gold above your reserve + postage.")
        return
    end

    GT:RecordStat("banker", excess)
    local allTimeStats = (type(GT.GetStats) == "function" and GT:GetStats("allTime")) or {}
    local allTimeSent = allTimeStats.banker or excess

    local excessPlain = GT:FormatCoinString(excess):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local allTimePlain = GT:FormatCoinString(allTimeSent):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local subject = "Gold Tooth [" .. excessPlain .. "]"
    local bodyText = string.format(
        "Did You Know? This character has sent you %s from the start of time. Maybe you owe them?",
        allTimePlain
    )

    SetSendMailMoney(excess)
    SendMail(recipient, subject, bodyText)
    GT:ShowInfo("Sent " .. GT:FormatCoinString(excess) .. " to " .. recipient .. ".")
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
    firstBox:SetScript("OnTextChanged", function(self) b.firstName = self:GetText() end)

    local lastLbl = body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    lastLbl:SetPoint("TOPLEFT", body, "TOPLEFT", 168, -2)
    lastLbl:SetText("Last Name:")

    local lastBox = CreateFrame("EditBox", "GoldToothBankerLastNameBox", body, "InputBoxTemplate")
    lastBox:SetSize(140, 20)
    lastBox:SetPoint("TOPLEFT", lastLbl, "BOTTOMLEFT", 4, -4)
    lastBox:SetAutoFocus(false)
    lastBox:SetText(b.lastName or "")
    lastBox:SetScript("OnTextChanged", function(self) b.lastName = self:GetText() end)

    local keepLbl = body:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    keepLbl:SetPoint("TOPLEFT", firstBox, "BOTTOMLEFT", -4, -10)
    keepLbl:SetText("Keep Reserve (Gold):")

    local keepBox = CreateFrame("EditBox", "GoldToothBankerKeepGoldBox", body, "InputBoxTemplate")
    keepBox:SetSize(90, 20)
    keepBox:SetPoint("LEFT", keepLbl, "RIGHT", 10, 0)
    keepBox:SetAutoFocus(false)
    keepBox:SetNumeric(true)
    keepBox:SetText(tostring(b.keepGold or 0))
    keepBox:SetScript("OnTextChanged", function(self)
        b.keepGold = tonumber(self:GetText()) or 0
    end)

    firstBox:SetScript("OnTabPressed", function() lastBox:SetFocus() end)
    lastBox:SetScript("OnTabPressed", function() keepBox:SetFocus() end)
    keepBox:SetScript("OnTabPressed", function() firstBox:SetFocus() end)

    local sendNow = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
    sendNow:SetSize(120, 22)
    sendNow:SetPoint("LEFT", keepBox, "RIGHT", 12, 0)
    sendNow:SetText("Send Now")
    sendNow:SetScript("OnClick", function() GT:SendGoldToBanker() end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        GT:RegisterSection("banker", {
            title = "Gold to Banker",
            height = 128,
            build = BuildBankerSection,
        })
    end
end)
