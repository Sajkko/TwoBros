-- ============================================================================
-- TwoBros - Addon dla duetu Protection Paladin + Discipline Priest
-- ============================================================================

local ADDON_PREFIX = "TWOBROS_SYNC"

local PartnerName = nil
local MyQuests = {}
local PartnerQuests = {}
local PartnerCooldowns = {}

-- Konfiguracja sledzonych cooldownow (czas w sekundach)
local TrackedSpells = {
    -- Priest
    ["Inner Focus"] = 180,
    ["Power Infusion"] = 180,
    ["Psychic Scream"] = 30,
    -- Paladin
    ["Divine Shield"] = 300,
    ["Divine Protection"] = 300,
    ["Blessing of Protection"] = 300,
    ["Lay on Hands"] = 3600,
    ["Hammer of Justice"] = 60
}

-- ============================================================================
-- 1. KOMUNIKACJA (Oficjalne Addon Messages - zero spamu na czacie)
-- ============================================================================

if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(ADDON_PREFIX)
end

local function SendSyncMessage(msgType, payload)
    local channel = IsInGroup() and "PARTY" or nil
    if not channel then return end

    local fullMsg = msgType .. ":" .. payload
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        C_ChatInfo.SendAddonMessage(ADDON_PREFIX, fullMsg, channel)
    elseif SendAddonMessage then
        SendAddonMessage(ADDON_PREFIX, fullMsg, channel)
    end
end

-- ============================================================================
-- 2. QUEST LOG & QUEST COMPARE
-- ============================================================================

local function GetQuestCount()
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then
        return C_QuestLog.GetNumQuestLogEntries()
    end
    return GetNumQuestLogEntries()
end

local function ScanMyQuests()
    MyQuests = {}
    local numEntries = GetQuestCount()
    local syncStrings = {}

    for i = 1, numEntries do
        local title, isHeader, isComplete
        if C_QuestLog and C_QuestLog.GetInfo then
            local info = C_QuestLog.GetInfo(i)
            if info then
                title = info.title
                isHeader = info.isHeader
                isComplete = C_QuestLog.IsComplete(info.questID)
            end
        else
            local t, _, _, h, _, c = GetQuestLogTitle(i)
            title, isHeader, isComplete = t, h, c
        end

        if not isHeader and title then
            local progressText = ""
            local numObjectives = GetNumQuestLeaderBoards(i) or 0
            for j = 1, numObjectives do
                local text = GetQuestLogLeaderBoard(j, i)
                if text then
                    progressText = progressText .. text .. "; "
                end
            end
            if progressText == "" then
                progressText = isComplete and "Gotowe" or "W trakcie"
            end

            MyQuests[title] = {
                index = i,
                progress = progressText,
                complete = isComplete
            }
            table.insert(syncStrings, title .. "=" .. progressText)
        end
    end

    SendSyncMessage("QSYNC", table.concat(syncStrings, "|"))
    TwoBros_UpdateQuestUI()
end

local function ShareMissingQuests()
    if not IsInGroup() then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff5555[TwoBros]|r Musisz byc w party z kolega, aby udostepnic zadania!")
        return
    end

    local sharedCount = 0
    for title, data in pairs(MyQuests) do
        if not PartnerQuests[title] then
            SelectQuestLogEntry(data.index)
            if GetQuestLogPushable() then
                QuestLogPushQuest()
                sharedCount = sharedCount + 1
            end
        end
    end

    if sharedCount > 0 then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[TwoBros]|r Udostepniono brakujacych zadan: " .. sharedCount)
    else
        DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00[TwoBros]|r Brak nowych zadan do udostepnienia.")
    end
end

-- ============================================================================
-- 3. SMART LOOT ALERT
-- ============================================================================

local function CheckItemForPartner(itemLink)
    if not itemLink then return end
    local _, _, itemString = string.find(itemLink, "|H(item:[^|]+)|h")
    if not itemString then return end

    local _, _, itemQuality, _, _, _, itemSubType = GetItemInfo(itemString)
    if not itemQuality or itemQuality < 2 then return end

    TwoBrosScanTooltip:ClearLines()
    TwoBrosScanTooltip:SetHyperlink(itemString)

    local fullText = ""
    for i = 2, TwoBrosScanTooltip:NumLines() do
        local line = _G["TwoBrosScanTooltipTextLeft" .. i]
        if line and line:GetText() then
            fullText = fullText .. " " .. line:GetText()
        end
    end

    local _, myClass = UnitClass("player")
    local isMatch = false
    local reason = ""

    if myClass == "PALADIN" then
        if itemSubType == "Cloth" or itemSubType == "Wands" or string.find(fullText, "Intellect") or string.find(fullText, "Spirit") or string.find(fullText, "Healing") then
            isMatch = true
            reason = "Dobre dla Priesta!"
        end
    elseif myClass == "PRIEST" then
        if itemSubType == "Mail" or itemSubType == "Plate" or itemSubType == "Shields" or string.find(fullText, "Strength") or string.find(fullText, "Defense") then
            isMatch = true
            reason = "Dobre dla Paladyna!"
        end
    end

    if isMatch then
        TwoBros_ShowLootAlert(itemLink, reason)
    end
end

-- ============================================================================
-- 4. INTERFEJS GRAFICZNY (BackdropTemplate + self)
-- ============================================================================

local backdropTemplate = BackdropTemplateMixin and "BackdropTemplate" or nil

local QuestFrame = CreateFrame("Frame", "TwoBrosQuestFrame", UIParent, backdropTemplate)
QuestFrame:SetWidth(520)
QuestFrame:SetHeight(360)
QuestFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
if QuestFrame.SetBackdrop then
    QuestFrame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 }
    })
end
QuestFrame:SetMovable(true)
QuestFrame:EnableMouse(true)
QuestFrame:RegisterForDrag("LeftButton")
QuestFrame:SetScript("OnDragStart", function(self) self:StartMoving() end)
QuestFrame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
QuestFrame:Hide()

local TitleText = QuestFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
TitleText:SetPoint("TOP", QuestFrame, "TOP", 0, -16)
TitleText:SetText("TwoBros - Porownanie Quest Loga")

local CloseBtn = CreateFrame("Button", nil, QuestFrame, "UIPanelCloseButton")
CloseBtn:SetPoint("TOPRIGHT", QuestFrame, "TOPRIGHT", -6, -6)

local ShareBtn = CreateFrame("Button", nil, QuestFrame, "UIPanelButtonTemplate")
ShareBtn:SetWidth(160)
ShareBtn:SetHeight(24)
ShareBtn:SetPoint("BOTTOMLEFT", QuestFrame, "BOTTOMLEFT", 18, 16)
ShareBtn:SetText("Udostepnij brakujace")
ShareBtn:SetScript("OnClick", ShareMissingQuests)

local SyncBtn = CreateFrame("Button", nil, QuestFrame, "UIPanelButtonTemplate")
SyncBtn:SetWidth(140)
SyncBtn:SetHeight(24)
SyncBtn:SetPoint("BOTTOMRIGHT", QuestFrame, "BOTTOMRIGHT", -18, 16)
SyncBtn:SetText("Odswiez teraz")
SyncBtn:SetScript("OnClick", ScanMyQuests)

local QuestListText = QuestFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
QuestListText:SetPoint("TOPLEFT", QuestFrame, "TOPLEFT", 20, -45)
QuestListText:SetWidth(480)
QuestListText:SetJustifyH("LEFT")
QuestListText:SetJustifyV("TOP")

function TwoBros_UpdateQuestUI()
    local output = ""
    local allTitles = {}
    for t in pairs(MyQuests) do allTitles[t] = true end
    for t in pairs(PartnerQuests) do allTitles[t] = true end

    for title in pairs(allTitles) do
        local mine = MyQuests[title]
        local his = PartnerQuests[title]

        if mine and his then
            output = output .. "|cff00ff00[WSPOLNY] " .. title .. "|r\n"
            output = output .. "   Ty: " .. mine.progress .. " | Kolega: " .. his .. "\n\n"
        elseif mine and not his then
            output = output .. "|cffff5555[TYLKO TY] " .. title .. "|r\n"
            output = output .. "   Postep: " .. mine.progress .. "\n\n"
        elseif not mine and his then
            output = output .. "|cffffaa00[TYLKO KOLEGA] " .. title .. "|r\n"
            output = output .. "   Postep kolegi: " .. his .. "\n\n"
        end
    end

    if output == "" then
        output = "Brak zadan lub oczekiwanie na synchronizacje z kolega (musicie byc w party)..."
    end
    QuestListText:SetText(output)
end

-- Taktyczny HUD Cooldownow
local HudFrame = CreateFrame("Frame", "TwoBrosHudFrame", UIParent, backdropTemplate)
HudFrame:SetWidth(210)
HudFrame:SetHeight(110)
HudFrame:SetPoint("CENTER", UIParent, "CENTER", -250, 100)
if HudFrame.SetBackdrop then
    HudFrame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 }
    })
    HudFrame:SetBackdropColor(0, 0, 0, 0.75)
end
HudFrame:SetMovable(true)
HudFrame:EnableMouse(true)
HudFrame:RegisterForDrag("LeftButton")
HudFrame:SetScript("OnDragStart", function(self) self:StartMoving() end)
HudFrame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

local HudTitle = HudFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
HudTitle:SetPoint("TOPLEFT", HudFrame, "TOPLEFT", 8, -8)
HudTitle:SetText("TwoBros - Taktyczny HUD")

local HudBody = HudFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
HudBody:SetPoint("TOPLEFT", HudFrame, "TOPLEFT", 8, -24)
HudBody:SetWidth(194)
HudBody:SetJustifyH("LEFT")
HudBody:SetText("Oczekiwanie na spelle...")

-- Okienko Smart Loot Alert
local LootFrame = CreateFrame("Frame", "TwoBrosLootFrame", UIParent, backdropTemplate)
LootFrame:SetWidth(280)
LootFrame:SetHeight(75)
LootFrame:SetPoint("TOP", UIParent, "TOP", 0, -120)
if LootFrame.SetBackdrop then
    LootFrame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 6, right = 6, top = 6, bottom = 6 }
    })
end
LootFrame:Hide()

local LootText = LootFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
LootText:SetPoint("TOP", LootFrame, "TOP", 0, -10)

local TradeBtn = CreateFrame("Button", nil, LootFrame, "UIPanelButtonTemplate")
TradeBtn:SetWidth(110)
TradeBtn:SetHeight(22)
TradeBtn:SetPoint("BOTTOMLEFT", LootFrame, "BOTTOMLEFT", 15, 10)
TradeBtn:SetText("Handluj (Trade)")
TradeBtn:SetScript("OnClick", function()
    if PartnerName and CheckInteractDistance(PartnerName, 2) then
        InitiateTrade(PartnerName)
    else
        DEFAULT_CHAT_FRAME:AddMessage("|cffff5555[TwoBros]|r Podejdz blizej do kolegi, aby otworzyc handel!")
    end
    LootFrame:Hide()
end)

local DismissLootBtn = CreateFrame("Button", nil, LootFrame, "UIPanelButtonTemplate")
DismissLootBtn:SetWidth(80)
DismissLootBtn:SetHeight(22)
DismissLootBtn:SetPoint("BOTTOMRIGHT", LootFrame, "BOTTOMRIGHT", -15, 10)
DismissLootBtn:SetText("Zamknij")
DismissLootBtn:SetScript("OnClick", function() LootFrame:Hide() end)

function TwoBros_ShowLootAlert(itemLink, reason)
    LootText:SetText(reason .. "\n" .. itemLink)
    LootFrame:Show()
end
-- ============================================================================
-- 5. OBSLUGA ZDARZEN (Zgodna z ograniczeniami API 11.x / Classic Era)
-- ============================================================================

local EventFrame = CreateFrame("Frame")
EventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
EventFrame:RegisterEvent("QUEST_LOG_UPDATE")
EventFrame:RegisterEvent("GROUP_ROSTER_UPDATE")
EventFrame:RegisterEvent("CHAT_MSG_ADDON")
EventFrame:RegisterEvent("CHAT_MSG_LOOT")
EventFrame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
EventFrame:RegisterEvent("UNIT_AURA")

EventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "PLAYER_ENTERING_WORLD" then
        ScanMyQuests()
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[TwoBros]|r Zaladowano! Wpisz |cffffcc00/tb|r aby otworzyc Quest Log.")

    elseif event == "QUEST_LOG_UPDATE" or event == "GROUP_ROSTER_UPDATE" then
        ScanMyQuests()

    elseif event == "CHAT_MSG_LOOT" then
        local text = ...
        if text and string.find(text, "You receive loot:") then
            local _, _, itemLink = string.find(text, "(|c%x+|Hitem:.-|h%[.-%]|h|r)")
            CheckItemForPartner(itemLink)
        end

    elseif event == "CHAT_MSG_ADDON" then
        local prefix, message, channel, sender = ...
        local shortSender = Ambiguate and Ambiguate(sender, "short") or sender
        if prefix == ADDON_PREFIX and shortSender ~= UnitName("player") then
            PartnerName = shortSender
            local _, _, msgType, payload = string.find(message, "^(%u+):(.*)")
            if msgType == "QSYNC" then
                PartnerQuests = {}
                for entry in string.gmatch(payload, "([^|]+)") do
                    local _, _, qTitle, qProg = string.find(entry, "(.-)=(.*)")
                    if qTitle and qProg then
                        PartnerQuests[qTitle] = qProg
                    end
                end
                TwoBros_UpdateQuestUI()
            end
        end

    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local unitTarget, _, spellID = ...
        if unitTarget == "party1" and spellID then
            local spellName = GetSpellInfo and GetSpellInfo(spellID) or (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID))
            if spellName and TrackedSpells[spellName] then
                PartnerCooldowns[spellName] = GetTime() + TrackedSpells[spellName]
            end
        end

    elseif event == "UNIT_AURA" then
        local unitTarget = ...
        if unitTarget == "player" then
            local foundWeakened = false
            for i = 1, 40 do
                local name, _, _, _, _, expirationTime
                if C_UnitAuras and C_UnitAuras.GetDebuffDataByIndex then
                    local aura = C_UnitAuras.GetDebuffDataByIndex("player", i)
                    if not aura then break end
                    name, expirationTime = aura.name, aura.expirationTime
                elseif UnitDebuff then
                    name, _, _, _, _, expirationTime = UnitDebuff("player", i)
                end
                if not name then break end
                if name == "Weakened Soul" and expirationTime then
                    PartnerCooldowns["Weakened Soul (Tarcza)"] = expirationTime
                    foundWeakened = true
                    break
                end
            end
            if not foundWeakened then
                PartnerCooldowns["Weakened Soul (Tarcza)"] = nil
            end
        end
    end
end)

local lastUpdate = 0
HudFrame:SetScript("OnUpdate", function(self, elapsed)
    lastUpdate = lastUpdate + elapsed
    if lastUpdate < 0.5 then return end
    lastUpdate = 0

    local now = GetTime()
    local hudLines = ""
    for spell, endTime in pairs(PartnerCooldowns) do
        local rem = math.floor(endTime - now)
        if rem > 0 then
            hudLines = hudLines .. "|cffff5555" .. spell .. ":|r " .. rem .. "s\n"
        else
            PartnerCooldowns[spell] = nil
        end
    end

    if hudLines == "" then
        hudLines = "|cff00ff00Wszystkie sledzone spelle gotowe!|r"
    end
    HudBody:SetText(hudLines)
end)

SLASH_TWOBROS1 = "/tb"
SLASH_TWOBROS2 = "/twobros"
SlashCmdList["TWOBROS"] = function(msg)
    if msg == "hud" then
        if HudFrame:IsShown() then HudFrame:Hide() else HudFrame:Show() end
    else
        if QuestFrame:IsShown() then
            QuestFrame:Hide()
        else
            ScanMyQuests()
            QuestFrame:Show()
        end
    end
end