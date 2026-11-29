-- ============================================================================
-- TwoBros - Duo Addon (Protection Paladin + Discipline Priest)
-- ============================================================================

local ADDON_PREFIX = "TWOBROS_SYNC"
local BACKDROP = BackdropTemplateMixin and "BackdropTemplate" or nil
local MANA_TYPE = (Enum and Enum.PowerType and Enum.PowerType.Mana) or 0

-- ============================================================================
-- 1. LOCALIZATION (Default: EN, switchable to PL, pure ASCII)
-- ============================================================================

local Locales = {
    en = {
        QUEST_COMPLETE = "Complete", QUEST_IN_PROGRESS = "In progress",
        NOT_IN_PARTY = "You must be in a party with your buddy to share quests!",
        NO_PUSHABLE = "Missing quests: %d, but the game does not allow sharing them (non-shareable).",
        NO_NEW_QUESTS = "No new quests to share.",
        NO_PARTNER_QUESTS = "No quest list received from your buddy yet - trying to share all pushable quests and requesting sync.",
        SHARED_QUEST = "Shared: |cffffcc00%s|r%s",
        MORE_TO_SHARE = " (more to share: %d - click again)",
        SKIPPED_NON_PUSHABLE = " (skipped non-shareable: %d)",
        SHARE_API_FAILED = "Failed to call quest share API for: %s",
        GOOD_FOR_PRIEST = "Good for Priest!", GOOD_FOR_PALADIN = "Good for Paladin!",
        QUEST_FRAME_TITLE = "TwoBros - Quests",
        BTN_SHARE_MISSING = "Share missing", BTN_REFRESH = "Refresh", BTN_LANG = "Lang: EN",
        COL_QUEST = "Quest", COL_YOU = "You", COL_PARTNER = "Buddy",
        LABEL_YOU = "You", LABEL_PARTNER = "Buddy",
        NO_QUESTS_MSG = "No quests or waiting for sync with your buddy (must be in a party)...",
        HUD_LOADING = "Loading...", SPELL_READY = "READY",
        SHIELD_WS = "Shield (Weakened Soul)",
        BUFFS_TITLE = "Buffs", NO_BLESSING = "No Blessing", SLEEPING_BAG = "Sleeping Bag",
        OPT_BUFFS = "Buffs", OPT_MANA = "Mana", OPT_ON = "ON", OPT_OFF = "OFF",
        BTN_TRADE = "Trade", TRADE_TOO_FAR = "Move closer to your buddy to open trade!", BTN_CLOSE = "Close",
        LOADED_MSG = "Loaded! Type |cffffcc00/tb|r for Quests, |cffffcc00/tb hud|r for HUD, or |cffffcc00/tb lang en|pl|r.",
        LANG_CHANGED = "Language set to English.", LANG_USAGE = "Usage: /tb lang en | /tb lang pl",
        DEBUG_NONE = "none", DEBUG_NO_SYNC = "no messages from buddy",
        DEBUG_AGO = "%ds ago", DEBUG_LAST_SYNC = "Last partner sync",
        NO_LEARNED_SPELLS = "No tracked spells learned yet",
        PARTY_MANA_TITLE = "Party Mana Left", MANA_SECRET = "hidden in combat",
    },
    pl = {
        QUEST_COMPLETE = "Gotowe", QUEST_IN_PROGRESS = "W trakcie",
        NOT_IN_PARTY = "Musisz byc w party z kolega, aby udostepnic zadania!",
        NO_PUSHABLE = "Brakujacych zadan: %d, ale gra nie pozwala ich udostepnic (niepushowalne).",
        NO_NEW_QUESTS = "Brak nowych zadan do udostepnienia.",
        NO_PARTNER_QUESTS = "Brak jeszcze listy questow od kolegi - probuje udostepnic wszystkie mozliwe zadania i wysylam prosbe o sync.",
        SHARED_QUEST = "Udostepniono: |cffffcc00%s|r%s",
        MORE_TO_SHARE = " (kolejne do udostepnienia: %d - kliknij ponownie)",
        SKIPPED_NON_PUSHABLE = " (pominieto nieudostepnialnych: %d)",
        SHARE_API_FAILED = "Nie udalo sie wywolac API udostepniania dla: %s",
        GOOD_FOR_PRIEST = "Dobre dla Priesta!", GOOD_FOR_PALADIN = "Dobre dla Paladyna!",
        QUEST_FRAME_TITLE = "TwoBros - Questy",
        BTN_SHARE_MISSING = "Udostepnij brakujace", BTN_REFRESH = "Odswiez", BTN_LANG = "Jezyk: PL",
        COL_QUEST = "Quest", COL_YOU = "Ja", COL_PARTNER = "Kolega",
        LABEL_YOU = "Ja", LABEL_PARTNER = "Kolega",
        NO_QUESTS_MSG = "Brak zadan lub oczekiwanie na sync z kolega (musicie byc w party)...",
        HUD_LOADING = "Ladowanie...", SPELL_READY = "GOTOWE",
        SHIELD_WS = "Tarcza (Weakened Soul)",
        BUFFS_TITLE = "Buffy", NO_BLESSING = "Brak Blessa", SLEEPING_BAG = "Spiwor",
        OPT_BUFFS = "Buffy", OPT_MANA = "Mana", OPT_ON = "WL", OPT_OFF = "WYL",
        BTN_TRADE = "Handluj (Trade)", TRADE_TOO_FAR = "Podejdz blizej do kolegi, aby otworzyc handel!", BTN_CLOSE = "Zamknij",
        LOADED_MSG = "Zaladowano! Wpisz |cffffcc00/tb|r dla Questow, |cffffcc00/tb hud|r dla HUDa lub |cffffcc00/tb lang en|pl|r.",
        LANG_CHANGED = "Jezyk ustawiony na Polski.", LANG_USAGE = "Uzycie: /tb lang en | /tb lang pl",
        DEBUG_NONE = "brak", DEBUG_NO_SYNC = "brak wiadomosci od kolegi",
        DEBUG_AGO = "%ds temu", DEBUG_LAST_SYNC = "Ostatni sync od partnera",
        NO_LEARNED_SPELLS = "Brak nauczonych spelli",
        PARTY_MANA_TITLE = "Pozostala mana druzyny", MANA_SECRET = "ukryte w combacie",
    },
}

local CurrentLang, ShowBuffs, ShowMana = "en", true, true
local function L(key) return (Locales[CurrentLang] and Locales[CurrentLang][key]) or Locales.en[key] or key end
local function Lf(key, ...) return string.format(L(key), ...) end

-- ============================================================================
-- 2. STATE & CONFIG
-- ============================================================================

local PartnerName, IncomingPartnerQuests = nil, nil
local MyQuests, PartnerQuests = {}, {}
local MyCooldowns, PartnerCooldowns = {}, {}
local MyKnownSpells, PartnerKnownSpells = {}, {}
local HasScannedSpellbook, HasPartnerKnownSync = false, false
local MyHealSpellInfo, PartnerHealSpells = nil, {}
local PctCastCurves, Pct100Curve, LastManaMode = {}, nil, "none"
local WeakenedSoulEnd, LastShieldTarget, LastBuffTarget = nil, nil, nil
local PartyBuffCache, SleepingBagEnds = {}, {}
local LastBroadcastAt, LastCastAt = {}, {}
local LastBagSyncAt, LastBagSyncMin = 0, -1
local LastPartnerMsgType, LastPartnerMsgTime, ShareCycleIndex = nil, nil, 0

local TrackedSpellOrder = {
    PRIEST = {
        { name = "Inner Focus", cd = 180, minLevel = 20 },
        { name = "Power Infusion", cd = 180, minLevel = 40 },
        { name = "Psychic Scream", cd = 30, minLevel = 14 },
    },
    PALADIN = {
        { name = "Divine Shield", cd = 300, minLevel = 34 },
        { name = "Divine Protection", cd = 300, minLevel = 6 },
        { name = "Blessing of Protection", cd = 300, minLevel = 10 },
        { name = "Lay on Hands", cd = 3600, minLevel = 10 },
        { name = "Hammer of Justice", cd = 60, minLevel = 8 },
    },
}

local TrackedSpells, SpellClassMap = {}, {}
for cls, list in pairs(TrackedSpellOrder) do
    for _, sp in ipairs(list) do
        TrackedSpells[sp.name] = sp.cd
        SpellClassMap[sp.name] = cls
    end
end

local TrackedPartyBuffs = {
    ["Blessing of Kings"]          = { tag = "BoK",    slot = "BLESSING", dur = 300,  isGroup = false },
    ["Greater Blessing of Kings"]  = { tag = "BoK",    slot = "BLESSING", dur = 900,  isGroup = true  },
    ["Blessing of Wisdom"]         = { tag = "BoW",    slot = "BLESSING", dur = 300,  isGroup = false },
    ["Greater Blessing of Wisdom"] = { tag = "BoW",    slot = "BLESSING", dur = 900,  isGroup = true  },
    ["Blessing of Might"]          = { tag = "BoM",    slot = "BLESSING", dur = 300,  isGroup = false },
    ["Greater Blessing of Might"]  = { tag = "BoM",    slot = "BLESSING", dur = 900,  isGroup = true  },
    ["Power Word: Fortitude"]      = { tag = "Fort",   slot = "FORT",     dur = 1800, isGroup = false },
    ["Prayer of Fortitude"]        = { tag = "Fort",   slot = "FORT",     dur = 3600, isGroup = true  },
    ["Divine Spirit"]              = { tag = "Spirit", slot = "SPIRIT",   dur = 1800, isGroup = false },
    ["Prayer of Spirit"]           = { tag = "Spirit", slot = "SPIRIT",   dur = 3600, isGroup = true  },
}

local BuffTriggeredCDs = {
    ["Inner Focus"] = true, ["Power Infusion"] = true,
    ["Divine Shield"] = true, ["Divine Protection"] = true, ["Blessing of Protection"] = true,
}

local SleepingBagNames = {
    ["Well-Rested"] = true, ["Well Rested"] = true,
    ["Cozy Sleeping Bag"] = true, ["Sleeping Bag"] = true,
}

local ClassHealPriority = {
    PRIEST  = { "Flash Heal", "Heal", "Lesser Heal" },
    PALADIN = { "Flash of Light", "Holy Light" },
    SHAMAN  = { "Lesser Healing Wave", "Healing Wave" },
    DRUID   = { "Regrowth", "Healing Touch" },
}

local ClassHealFallback = {
    PRIEST  = { {56,"Flash Heal",380},{50,"Flash Heal",315},{44,"Flash Heal",265},{38,"Flash Heal",215},{32,"Flash Heal",185},{26,"Flash Heal",155},{20,"Flash Heal",125},{16,"Heal",155},{10,"Lesser Heal",75},{4,"Lesser Heal",45},{1,"Lesser Heal",30} },
    PALADIN = { {58,"Flash of Light",140},{50,"Flash of Light",115},{42,"Flash of Light",90},{34,"Flash of Light",70},{26,"Flash of Light",50},{20,"Flash of Light",35},{14,"Holy Light",110},{6,"Holy Light",60},{1,"Holy Light",35} },
    SHAMAN  = { {60,"Lesser Healing Wave",380},{52,"Lesser Healing Wave",305},{44,"Lesser Healing Wave",235},{36,"Lesser Healing Wave",185},{28,"Lesser Healing Wave",145},{20,"Lesser Healing Wave",105},{1,"Healing Wave",25} },
    DRUID   = { {54,"Regrowth",740},{48,"Regrowth",615},{42,"Regrowth",510},{36,"Regrowth",420},{30,"Regrowth",350},{24,"Regrowth",280},{18,"Regrowth",205},{12,"Regrowth",120},{1,"Healing Touch",25} },
}

-- ============================================================================
-- 3. SHARED HELPERS (Secret-Value & Classic/Retail safe)
-- ============================================================================

local function IsSecret(v) return issecretvalue and issecretvalue(v) or false end
local function InParty() return (IsInGroup and IsInGroup()) or (GetNumPartyMembers and GetNumPartyMembers() > 0) or false end

local function GetSyncChannel()
    if not InParty() then return nil end
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    return "PARTY"
end

local function ShortName(name)
    if not name or IsSecret(name) then return nil end
    local ok, res = pcall(function() return Ambiguate and Ambiguate(name, "short") or (string.match(name, "^([^%-]+)") or name) end)
    return (ok and not IsSecret(res)) and res or nil
end

local function GetGroupUnits(includeSelf, partyOnly)
    local units = includeSelf and { "player" } or {}
    if not InParty() then return units end
    if not partyOnly and IsInRaid and IsInRaid() then
        for i = 1, 40 do
            local u = "raid" .. i
            if UnitExists(u) and not UnitIsUnit(u, "player") then table.insert(units, u) end
        end
    else
        for i = 1, 4 do
            local u = "party" .. i
            if UnitExists(u) then table.insert(units, u) end
        end
    end
    return units
end

local function GetPartnerUnit()
    local units = GetGroupUnits(false)
    if #units == 0 then return nil end
    local _, myClass = UnitClass("player")
    local pref = (myClass == "PALADIN" and "PRIEST") or (myClass == "PRIEST" and "PALADIN") or nil

    if PartnerName then
        for _, u in ipairs(units) do
            if ShortName(UnitName(u)) == PartnerName then return u end
        end
    end
    if pref then
        for _, u in ipairs(units) do
            if select(2, UnitClass(u)) == pref then return u end
        end
    end
    for _, u in ipairs(units) do
        local _, cls = UnitClass(u)
        if cls and TrackedSpellOrder[cls] then return u end
    end
    return units[1]
end

local function GetSpellNameByID(spellID)
    if not spellID or IsSecret(spellID) then return nil end
    local ok, name = pcall(function()
        if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellID) end
        return GetSpellInfo and (GetSpellInfo(spellID)) or nil
    end)
    return (ok and name and not IsSecret(name)) and name or nil
end

-- Unified aura iterator (handles C_UnitAuras + legacy UnitBuff/UnitDebuff + Secret Values)
-- Returns: sawSecret
local function ForEachUnitAura(unit, isDebuff, callback)
    if not unit or not UnitExists(unit) then return false end
    local sawSecret = false
    pcall(function()
        for i = 1, 40 do
            local name, exp, sid
            if C_UnitAuras then
                local fn = isDebuff and C_UnitAuras.GetDebuffDataByIndex or C_UnitAuras.GetBuffDataByIndex
                local aura = fn and fn(unit, i)
                if not aura then break end
                name, exp, sid = aura.name, aura.expirationTime, aura.spellId
            else
                local fn = isDebuff and UnitDebuff or UnitBuff
                if not fn then break end
                local n, _, _, _, _, e, _, _, _, id = fn(unit, i)
                name, exp, sid = n, e, id
            end
            if name == nil and sid == nil then break end
            if IsSecret(name) and IsSecret(sid) then
                sawSecret = true
            elseif callback(name, exp, sid) then
                break
            end
        end
    end)
    return sawSecret
end

local function FormatCooldown(sec)
    if sec >= 60 then return string.format("%dm %02ds", math.floor(sec / 60), math.floor(sec % 60)) end
    return string.format("%ds", math.ceil(sec))
end

local function FormatBuffTime(sec)
    return (sec >= 60) and string.format("%dm", math.ceil(sec / 60)) or "<1m"
end

-- Returns: remainingSeconds (or nil), isSecret
local function GetOwnSpellRemainingCD(spellName)
    local ok, rem, secret = pcall(function()
        local startTime, duration
        if C_Spell and C_Spell.GetSpellCooldown then
            local info = C_Spell.GetSpellCooldown(spellName)
            if info then startTime, duration = info.startTime, info.duration end
        elseif GetSpellCooldown then
            startTime, duration = GetSpellCooldown(spellName)
        end
        if IsSecret(startTime) or IsSecret(duration) then return nil, true end
        if startTime and duration and startTime > 0 and duration > 1.5 then
            local left = (startTime + duration) - GetTime()
            return (left > 0 and left or 0), false
        end
        return 0, false
    end)
    return ok and rem or nil, (not ok) or secret
end

local function GetSpellManaCost(spellName, spellID)
    local ok, cost = pcall(function()
        local fn = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost
        if not fn then return nil end
        for _, key in ipairs({ spellID, spellName }) do
            if key then
                local tbl = fn(key)
                if type(tbl) == "table" then
                    for _, e in ipairs(tbl) do
                        local c = e and (e.cost or e.minCost)
                        if c and not IsSecret(c) and c > 0 and (e.type == 0 or e.name == "MANA") then return c end
                    end
                end
            end
        end
    end)
    return (ok and type(cost) == "number" and cost > 0) and cost or nil
end

local function EstimateHealSpell(cls, level)
    local tbl = cls and ClassHealFallback[cls]
    if not tbl then return nil end
    local lvl = (type(level) == "number" and level > 0) and level or 20
    for _, e in ipairs(tbl) do
        if lvl >= e[1] then return { name = e[2], cost = e[3] } end
    end
    local last = tbl[#tbl]
    return { name = last[2], cost = last[3] }
end

local function ScanMyKnownSpells()
    local scanned, foundAny = {}, false
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
        pcall(function()
            local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
            local futureType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell
            for i = 1, C_SpellBook.GetNumSpellBookSkillLines() or 0 do
                local line = C_SpellBook.GetSpellBookSkillLineInfo(i)
                if line and line.itemIndexOffset and line.numSpellBookItems then
                    for slot = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
                        local okI, info = pcall(C_SpellBook.GetSpellBookItemInfo, slot, bank)
                        local okN, name = pcall(C_SpellBook.GetSpellBookItemName, slot, bank)
                        if okN and name and not IsSecret(name) and name ~= "" and not (okI and info and futureType and info.itemType == futureType) then
                            scanned[name] = (okI and info and info.spellID) or true
                            foundAny = true
                        end
                    end
                end
            end
        end)
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
        pcall(function()
            local bt = BOOKTYPE_SPELL or "spell"
            for tab = 1, GetNumSpellTabs() or 0 do
                local _, _, off, num = GetSpellTabInfo(tab)
                for slot = (off or 0) + 1, (off or 0) + (num or 0) do
                    local sType, sid = GetSpellBookItemInfo and GetSpellBookItemInfo(slot, bt)
                    if sType ~= "FUTURESPELL" then
                        local name = GetSpellBookItemName(slot, bt)
                        if name and name ~= "" then scanned[name] = sid or true; foundAny = true end
                    end
                end
            end
        end)
    end
    if foundAny then MyKnownSpells, HasScannedSpellbook = scanned, true end

    local _, myClass = UnitClass("player")
    local heal = nil
    for _, hName in ipairs((myClass and ClassHealPriority[myClass]) or {}) do
        local kv = MyKnownSpells[hName]
        if kv then
            local c = GetSpellManaCost(hName, type(kv) == "number" and kv or nil)
            if c then heal = { name = hName, cost = c }; break end
        end
    end
    MyHealSpellInfo = heal or (myClass and EstimateHealSpell(myClass, UnitLevel("player")))
end

local function IsOwnSpellKnown(spellName)
    if not HasScannedSpellbook then ScanMyKnownSpells() end
    return (not HasScannedSpellbook) or (MyKnownSpells[spellName] ~= nil)
end

local function IsPartnerSpellKnown(spell, partnerUnit)
    if PartnerCooldowns[spell.name] and (PartnerCooldowns[spell.name] - GetTime()) > 0.5 then return true end
    if HasPartnerKnownSync then return PartnerKnownSpells[spell.name] == true end
    if partnerUnit and UnitExists(partnerUnit) then
        local lvl = UnitLevel(partnerUnit)
        if lvl and not IsSecret(lvl) and lvl > 0 and spell.minLevel then return lvl >= spell.minLevel end
    end
    return true
end

local function GetUnitManaRaw(unit)
    if not unit or not UnitExists(unit) then return nil, nil, false, false, false end
    local okT, pType = pcall(UnitPowerType, unit)
    local _, cls = UnitClass(unit)
    if okT and not IsSecret(pType) and pType ~= MANA_TYPE and cls ~= "DRUID" then return nil, nil, false, false, false end
    local okC, c = pcall(UnitPower, unit, MANA_TYPE)
    local okM, m = pcall(UnitPowerMax, unit, MANA_TYPE)
    if not okC or not okM or c == nil or m == nil then return nil, nil, false, false, false end
    local secC, secM = IsSecret(c), IsSecret(m)
    if not secM and type(m) == "number" and m <= 0 then return nil, nil, false, false, false end
    return c, m, secC, secM, true
end

local function GetPctCastCurve(maxMana, cost)
    if not maxMana or maxMana <= 0 or not cost or cost <= 0 or not (C_CurveUtil and C_CurveUtil.CreateCurve) then return nil end
    local key = maxMana .. ":" .. cost
    if PctCastCurves[key] ~= nil then return PctCastCurves[key] or nil end
    local ok, curve = pcall(function()
        local c = C_CurveUtil.CreateCurve()
        if c.SetType and Enum and Enum.LuaCurveType then c:SetType(Enum.LuaCurveType.Step) end
        for n = 0, math.min(200, math.floor(maxMana / cost)) do c:AddPoint((n * cost) / maxMana, n) end
        return c
    end)
    PctCastCurves[key] = (ok and curve) or false
    return PctCastCurves[key] or nil
end

local function GetPct100Curve()
    if Pct100Curve ~= nil then return Pct100Curve or nil end
    if CurveConstants and CurveConstants.ScaleTo100 then Pct100Curve = CurveConstants.ScaleTo100; return Pct100Curve end
    if not (C_CurveUtil and C_CurveUtil.CreateCurve) then Pct100Curve = false; return nil end
    local ok, curve = pcall(function()
        local c = C_CurveUtil.CreateCurve()
        if c.SetType and Enum and Enum.LuaCurveType then c:SetType(Enum.LuaCurveType.Linear) end
        c:AddPoint(0, 0); c:AddPoint(1, 100)
        return c
    end)
    Pct100Curve = (ok and curve) or false
    return Pct100Curve or nil
end

-- ============================================================================
-- 4. SYNC & COMMUNICATION
-- ============================================================================

if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(ADDON_PREFIX)
elseif RegisterAddonMessagePrefix then
    RegisterAddonMessagePrefix(ADDON_PREFIX)
end

local function SendSyncMessage(msgType, payload)
    local ch = GetSyncChannel()
    if not ch then return end
    local msg = string.sub(msgType .. ":" .. (payload or ""), 1, 255)
    pcall(function()
        if C_ChatInfo and C_ChatInfo.SendAddonMessage then C_ChatInfo.SendAddonMessage(ADDON_PREFIX, msg, ch)
        elseif SendAddonMessage then SendAddonMessage(ADDON_PREFIX, msg, ch) end
    end)
end

local function SendMyActiveCooldowns()
    if not GetSyncChannel() then return end
    local _, myClass = UnitClass("player")
    local list = myClass and TrackedSpellOrder[myClass]
    if not list then return end
    local now, parts = GetTime(), {}
    for _, sp in ipairs(list) do
        local rem, apiRem, sec = 0, GetOwnSpellRemainingCD(sp.name)
        if not sec and apiRem and apiRem > 0.5 then rem = apiRem; MyCooldowns[sp.name] = now + apiRem
        elseif MyCooldowns[sp.name] then rem = MyCooldowns[sp.name] - now end
        if rem > 0.5 then table.insert(parts, sp.name .. "=" .. math.ceil(rem)) end
    end
    SendSyncMessage("CDSYNC", table.concat(parts, "|"))
end

local function SendKnownAndHealInfo()
    if not GetSyncChannel() then return end
    if not HasScannedSpellbook then ScanMyKnownSpells() end
    local _, myClass = UnitClass("player")
    local list = myClass and TrackedSpellOrder[myClass]
    if list then
        local known = {}
        for _, sp in ipairs(list) do if MyKnownSpells[sp.name] then table.insert(known, sp.name) end end
        SendSyncMessage("KNOWN", table.concat(known, "|"))
    end
    if MyHealSpellInfo and MyHealSpellInfo.name and MyHealSpellInfo.cost and MyHealSpellInfo.cost > 0 then
        local _, myMaxM, _, secM = GetUnitManaRaw("player")
        local maxPart = (not secM and type(myMaxM) == "number" and myMaxM > 0) and ("|" .. math.floor(myMaxM + 0.5)) or ""
        SendSyncMessage("HEAL", MyHealSpellInfo.name .. "=" .. math.floor(MyHealSpellInfo.cost + 0.5) .. maxPart)
    end
end

local function SendQuestSync(entries)
    if not GetSyncChannel() then return end
    SendSyncMessage("QSTART", tostring(#entries))
    local chunk, maxLen = "", 220
    for _, entry in ipairs(entries) do
        local s = (#entry > maxLen) and string.sub(entry, 1, maxLen) or entry
        if chunk == "" then chunk = s
        elseif (#chunk + 1 + #s) <= maxLen then chunk = chunk .. "|" .. s
        else SendSyncMessage("QCHUNK", chunk); chunk = s end
    end
    if chunk ~= "" then SendSyncMessage("QCHUNK", chunk) end
    SendSyncMessage("QEND", "1")
end

-- ============================================================================
-- 5. AURA SCANNING (Party Buffs, Sleeping Bag, Weakened Soul, Partner CDs)
-- ============================================================================

local function ScanUnitBuffs(unit)
    if not unit or not UnitExists(unit) then return {}, nil end
    local uName = ShortName(UnitName(unit)) or unit
    PartyBuffCache[uName] = PartyBuffCache[uName] or {}
    local cache, now = PartyBuffCache[uName], GetTime()
    local seenSlots, foundBag = {}, false
    local pUnit = GetPartnerUnit()
    local partnerClass = pUnit and select(2, UnitClass(pUnit)) or nil

    local sawSecret = ForEachUnitAura(unit, false, function(name, exp, sid)
        local nSec, idSec = IsSecret(name), IsSecret(sid)
        -- 1. Paladin Blessings & Priest Fort/Spirit
        local bInfo = (not nSec) and TrackedPartyBuffs[name] or nil
        if bInfo then
            seenSlots[bInfo.slot] = true
            local endT = (exp and not IsSecret(exp) and exp > now) and exp
                or (cache[bInfo.slot] and cache[bInfo.slot].tag == bInfo.tag and cache[bInfo.slot].endTime and cache[bInfo.slot].endTime > now and cache[bInfo.slot].endTime)
                or (now + bInfo.dur)
            cache[bInfo.slot] = { tag = bInfo.tag, endTime = endT, castAt = (cache[bInfo.slot] and cache[bInfo.slot].castAt) or 0 }
        end
        -- 2. Sleeping Bag (Well-Rested, 429959 / 429960)
        if (not nSec and SleepingBagNames[name]) or (not idSec and (sid == 429959 or sid == 429960)) then
            foundBag = true
            if exp and not IsSecret(exp) and exp > now then SleepingBagEnds[uName] = exp
            elseif not SleepingBagEnds[uName] or (SleepingBagEnds[uName] - now) <= 0.5 then SleepingBagEnds[uName] = now + 7200 end
        end
        -- 3. Buff-triggered partner CDs (OOC fallback)
        if not nSec and BuffTriggeredCDs[name] and TrackedSpells[name] and ((not partnerClass) or (SpellClassMap[name] == partnerClass)) then
            if not PartnerCooldowns[name] or (PartnerCooldowns[name] - now) <= 0.5 then
                PartnerCooldowns[name] = now + TrackedSpells[name]
            end
        end
    end)

    if not sawSecret then
        for slot, e in pairs(cache) do
            if not seenSlots[slot] and (not e.castAt or (now - e.castAt) > 2.0) then cache[slot] = nil end
        end
        if not foundBag then SleepingBagEnds[uName] = nil end
    end
    for slot, e in pairs(cache) do
        if not e.endTime or (e.endTime - now) <= 0.5 then cache[slot] = nil end
    end
    if SleepingBagEnds[uName] and (SleepingBagEnds[uName] - now) <= 0.5 then SleepingBagEnds[uName] = nil end
    return cache, SleepingBagEnds[uName]
end

local function SendMySleepingBag(force)
    if not GetSyncChannel() then return end
    local now = GetTime()
    local _, bagEnd = ScanUnitBuffs("player")
    local remSec = (bagEnd and (bagEnd - now) > 0.5) and math.floor(bagEnd - now) or 0
    local remMin = math.ceil(remSec / 60)
    if not force and ((remMin == LastBagSyncMin and (now - LastBagSyncAt) < 30) or (now - LastBagSyncAt) < 5) then return end
    LastBagSyncAt, LastBagSyncMin = now, remMin
    SendSyncMessage("BAG", tostring(remSec))
end

local function CheckWeakenedSoul(unit)
    if not unit or not UnitExists(unit) then return end
    local _, myClass = UnitClass("player")
    local targetUnit = (myClass == "PRIEST" and GetPartnerUnit()) or "player"
    if unit ~= targetUnit then return end

    local now, prevEnd, found = GetTime(), WeakenedSoulEnd, false
    if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
        local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, "Weakened Soul", "HARMFUL")
        if ok and aura then
            found = true
            local exp = aura.expirationTime
            if exp and not IsSecret(exp) and exp > now then WeakenedSoulEnd = exp
            elseif not WeakenedSoulEnd or (WeakenedSoulEnd - now) <= 0.5 then WeakenedSoulEnd = now + 15 end
        end
    end

    local sawSecret = false
    if not found then
        sawSecret = ForEachUnitAura(unit, true, function(name, exp, sid)
            if (not IsSecret(name) and name == "Weakened Soul") or (not IsSecret(sid) and sid == 6788) then
                found = true
                if exp and not IsSecret(exp) and exp > now then WeakenedSoulEnd = exp
                elseif not WeakenedSoulEnd or (WeakenedSoulEnd - now) <= 0.5 then WeakenedSoulEnd = now + 15 end
                return true
            end
        end)
    end
    if not found and sawSecret then
        ForEachUnitAura(unit, false, function(name)
            if not IsSecret(name) and name == "Power Word: Shield" then
                if not WeakenedSoulEnd or (WeakenedSoulEnd - now) <= 0.5 then WeakenedSoulEnd = now + 15 end
                found = true; return true
            end
        end)
    end
    if not found and not sawSecret and (not WeakenedSoulEnd or (WeakenedSoulEnd - now) < 13.5) then
        WeakenedSoulEnd = nil
    end
    if WeakenedSoulEnd ~= prevEnd and TwoBros_UpdateHud then TwoBros_UpdateHud() end
end

-- ============================================================================
-- 6. QUEST LOG & SHARE
-- ============================================================================

local function GetQuestProgressText(logIndex, questID, isComplete)
    local parts = {}
    if GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
        for j = 1, GetNumQuestLeaderBoards(logIndex) or 0 do
            local txt = GetQuestLogLeaderBoard(j, logIndex)
            if txt and txt ~= "" then table.insert(parts, txt) end
        end
    elseif C_QuestLog and C_QuestLog.GetQuestObjectives and questID then
        for _, obj in ipairs(C_QuestLog.GetQuestObjectives(questID) or {}) do
            if obj.text and obj.text ~= "" then table.insert(parts, obj.text) end
        end
    end
    return (#parts > 0) and table.concat(parts, "; ") or (isComplete and L("QUEST_COMPLETE") or L("QUEST_IN_PROGRESS"))
end

local function ScanMyQuests(shouldSync)
    if shouldSync == nil then shouldSync = true end
    MyQuests = {}
    local num = (C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries())
        or (GetNumQuestLogEntries and GetNumQuestLogEntries()) or 0
    local syncStrings = {}

    for i = 1, num do
        local title, isHeader, isComplete, questID
        if C_QuestLog and C_QuestLog.GetInfo then
            local info = C_QuestLog.GetInfo(i)
            if info then
                title, isHeader, questID = info.title, info.isHeader, info.questID
                isComplete = questID and C_QuestLog.IsComplete and C_QuestLog.IsComplete(questID) or false
            end
        elseif GetQuestLogTitle then
            local t, _, _, h, _, c, _, qID = GetQuestLogTitle(i)
            title, isHeader, isComplete, questID = t, h, c, qID
        end

        if not isHeader and title and title ~= "" then
            local prog = GetQuestProgressText(i, questID, isComplete)
            local cTitle, cProg = string.gsub(title, "[|=]", " "), string.gsub(prog, "[|=]", " ")
            MyQuests[cTitle] = { index = i, questID = questID, title = title, progress = prog, complete = isComplete }
            table.insert(syncStrings, cTitle .. "=" .. cProg)
        end
    end

    if shouldSync then SendQuestSync(syncStrings) end
    if TwoBros_UpdateQuestUI then TwoBros_UpdateQuestUI() end
end

local function IsQuestPushable(q)
    if not q then return false end
    if SelectQuestLogEntry and GetQuestLogPushable and q.index then
        local prev = GetQuestLogSelection and GetQuestLogSelection() or nil
        SelectQuestLogEntry(q.index)
        local ok = GetQuestLogPushable()
        if prev and prev > 0 then SelectQuestLogEntry(prev) end
        if ok then return true end
    end
    if C_QuestLog and C_QuestLog.IsPushableQuest and q.questID then
        return C_QuestLog.IsPushableQuest(q.questID) and true or false
    end
    return false
end

local function PushSingleQuest(q)
    if not q then return false end
    if SelectQuestLogEntry and QuestLogPushQuest and q.index then
        local prev = GetQuestLogSelection and GetQuestLogSelection() or nil
        SelectQuestLogEntry(q.index); QuestLogPushQuest()
        if prev and prev > 0 then SelectQuestLogEntry(prev) end
        return true
    end
    if C_QuestLog and C_QuestLog.SetSelectedQuest and q.questID then
        local prev = C_QuestLog.GetSelectedQuest and C_QuestLog.GetSelectedQuest() or nil
        C_QuestLog.SetSelectedQuest(q.questID)
        if QuestUtil and QuestUtil.ShareQuest then QuestUtil.ShareQuest(q.questID)
        elseif QuestLogPushQuest then QuestLogPushQuest(q.index) end
        if prev and prev > 0 then C_QuestLog.SetSelectedQuest(prev) end
        return true
    end
    return false
end

local function ShareMissingQuests()
    if not InParty() then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff5555[TwoBros]|r " .. L("NOT_IN_PARTY"))
        return
    end
    ScanMyQuests(false)
    local hasPartner = (next(PartnerQuests) ~= nil)
    local toShare, skipped = {}, 0
    for title, data in pairs(MyQuests) do
        if not PartnerQuests[title] then
            if IsQuestPushable(data) then table.insert(toShare, { key = title, data = data })
            else skipped = skipped + 1 end
        end
    end
    table.sort(toShare, function(a, b) return a.key < b.key end)

    if #toShare == 0 then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00[TwoBros]|r " .. (skipped > 0 and Lf("NO_PUSHABLE", skipped) or L("NO_NEW_QUESTS")))
        if not hasPartner then SendSyncMessage("QREQ", "1") end
        return
    end
    if not hasPartner then
        DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00[TwoBros]|r " .. L("NO_PARTNER_QUESTS"))
        SendSyncMessage("QREQ", "1")
    end

    ShareCycleIndex = (ShareCycleIndex % #toShare) + 1
    local chosen = toShare[ShareCycleIndex]
    if PushSingleQuest(chosen.data) then
        local extra = (#toShare > 1 and Lf("MORE_TO_SHARE", #toShare - 1)) or (skipped > 0 and Lf("SKIPPED_NON_PUSHABLE", skipped)) or ""
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[TwoBros]|r " .. Lf("SHARED_QUEST", chosen.data.title or chosen.key, extra))
    else
        DEFAULT_CHAT_FRAME:AddMessage("|cffff5555[TwoBros]|r " .. Lf("SHARE_API_FAILED", chosen.data.title or chosen.key))
    end
end

-- ============================================================================
-- 7. SMART LOOT ALERT
-- ============================================================================

local function CheckItemForPartner(itemLink)
    if not itemLink then return end
    local itemString = string.match(itemLink, "|H(item:[^|]+)|h")
    if not itemString then return end
    local _, _, quality, _, _, _, subType = GetItemInfo(itemString)
    if not quality or quality < 2 then return end

    TwoBrosScanTooltip:ClearLines()
    TwoBrosScanTooltip:SetHyperlink(itemString)
    local txt = ""
    for i = 2, TwoBrosScanTooltip:NumLines() do
        local line = _G["TwoBrosScanTooltipTextLeft" .. i]
        if line and line:GetText() then txt = txt .. " " .. line:GetText() end
    end

    local _, myClass = UnitClass("player")
    if myClass == "PALADIN" and (subType == "Cloth" or subType == "Wands" or string.find(txt, "Intellect") or string.find(txt, "Spirit") or string.find(txt, "Healing")) then
        TwoBros_ShowLootAlert(itemLink, L("GOOD_FOR_PRIEST"))
    elseif myClass == "PRIEST" and (subType == "Mail" or subType == "Plate" or subType == "Shields" or string.find(txt, "Strength") or string.find(txt, "Defense")) then
        TwoBros_ShowLootAlert(itemLink, L("GOOD_FOR_PALADIN"))
    end
end

-- ============================================================================
-- 8. UI: QUEST COMPARE TABLE (/tb)
-- ============================================================================

local function MakeMovable(f)
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
end

local QuestFrame = CreateFrame("Frame", "TwoBrosQuestFrame", UIParent, BACKDROP)
QuestFrame:SetSize(580, 380)
QuestFrame:SetPoint("CENTER")
if QuestFrame.SetBackdrop then
    QuestFrame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16, insets = { left = 5, right = 5, top = 5, bottom = 5 },
    })
    QuestFrame:SetBackdropColor(0.05, 0.05, 0.07, 0.92)
    QuestFrame:SetBackdropBorderColor(0.35, 0.35, 0.4, 0.9)
end
MakeMovable(QuestFrame)
QuestFrame:SetScript("OnShow", function() if TwoBros_UpdateQuestUI then TwoBros_UpdateQuestUI() end end)
QuestFrame:Hide()
if UISpecialFrames then table.insert(UISpecialFrames, "TwoBrosQuestFrame") end

local TitleText = QuestFrame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
TitleText:SetPoint("TOPLEFT", 14, -12); TitleText:SetText(L("QUEST_FRAME_TITLE"))

local BuffsCheck = CreateFrame("CheckButton", "TwoBrosBuffsCheck", QuestFrame, "UICheckButtonTemplate")
BuffsCheck:SetSize(22, 22); BuffsCheck:SetPoint("TOPRIGHT", -170, -6); BuffsCheck:SetChecked(ShowBuffs)
local BuffsCheckLabel = QuestFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
BuffsCheckLabel:SetPoint("LEFT", BuffsCheck, "RIGHT", 2, 0); BuffsCheckLabel:SetText(L("OPT_BUFFS"))

local ManaCheck = CreateFrame("CheckButton", "TwoBrosManaCheck", QuestFrame, "UICheckButtonTemplate")
ManaCheck:SetSize(22, 22); ManaCheck:SetPoint("TOPRIGHT", -94, -6); ManaCheck:SetChecked(ShowMana)
local ManaCheckLabel = QuestFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
ManaCheckLabel:SetPoint("LEFT", ManaCheck, "RIGHT", 2, 0); ManaCheckLabel:SetText(L("OPT_MANA"))

local CloseBtn = CreateFrame("Button", nil, QuestFrame, "UIPanelCloseButton")
CloseBtn:SetPoint("TOPRIGHT", -2, -2)

local function MakeColHeader(x, w, text)
    local fs = QuestFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("TOPLEFT", x, -34); fs:SetWidth(w); fs:SetJustifyH("LEFT"); fs:SetText(text)
    return fs
end
local HeaderQuestText = MakeColHeader(16, 240, L("COL_QUEST"))
local HeaderYouText = MakeColHeader(264, 132, L("COL_YOU"))
local HeaderPartnerText = MakeColHeader(404, 132, L("COL_PARTNER"))

local HeaderDivider = QuestFrame:CreateTexture(nil, "ARTWORK")
HeaderDivider:SetColorTexture(1, 1, 1, 0.18); HeaderDivider:SetHeight(1)
HeaderDivider:SetPoint("TOPLEFT", 12, -50); HeaderDivider:SetPoint("TOPRIGHT", -12, -50)

local QuestScrollFrame = CreateFrame("ScrollFrame", "TwoBrosQuestScrollFrame", QuestFrame, "UIPanelScrollFrameTemplate")
QuestScrollFrame:SetPoint("TOPLEFT", 12, -54); QuestScrollFrame:SetPoint("BOTTOMRIGHT", -32, 46)
QuestScrollFrame:EnableMouseWheel(true)
QuestScrollFrame:SetScript("OnMouseWheel", function(self, delta)
    local nextS = math.max(0, math.min(self:GetVerticalScrollRange(), self:GetVerticalScroll() - delta * 32))
    self:SetVerticalScroll(nextS)
end)

local QuestScrollChild = CreateFrame("Frame", nil, QuestScrollFrame)
QuestScrollChild:SetSize(532, 270)
QuestScrollFrame:SetScrollChild(QuestScrollChild)

local QuestEmptyText = QuestScrollChild:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
QuestEmptyText:SetPoint("TOPLEFT", 6, -8); QuestEmptyText:SetWidth(516); QuestEmptyText:SetJustifyH("LEFT"); QuestEmptyText:Hide()

local QuestTableRows = {}
local function GetQuestTableRow(idx)
    if QuestTableRows[idx] then return QuestTableRows[idx] end
    local row = CreateFrame("Frame", nil, QuestScrollChild)
    row:SetWidth(530)
    row.bg = row:CreateTexture(nil, "BACKGROUND"); row.bg:SetAllPoints(row)
    local function col(x, w)
        local fs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("TOPLEFT", x, -4); fs:SetWidth(w); fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")
        return fs
    end
    row.colQuest, row.colYou, row.colPartner = col(4, 240), col(252, 132), col(392, 132)
    QuestTableRows[idx] = row
    return row
end

local function FormatCellProgress(text)
    if not text or text == "" then return "|cff666666-|r" end
    local cleaned = string.gsub(text, "%s*;%s*", "\n")
    if cleaned == L("QUEST_COMPLETE") or cleaned == "Complete" or cleaned == "Gotowe" then return "|cff44ff44" .. cleaned .. "|r" end
    return cleaned
end

local ShareBtn = CreateFrame("Button", nil, QuestFrame, "UIPanelButtonTemplate")
ShareBtn:SetSize(160, 24); ShareBtn:SetPoint("BOTTOMLEFT", 14, 12); ShareBtn:SetText(L("BTN_SHARE_MISSING"))
ShareBtn:SetScript("OnClick", ShareMissingQuests)

local LangBtn = CreateFrame("Button", nil, QuestFrame, "UIPanelButtonTemplate")
LangBtn:SetSize(96, 24); LangBtn:SetPoint("BOTTOM", 0, 12); LangBtn:SetText(L("BTN_LANG"))

local SyncBtn = CreateFrame("Button", nil, QuestFrame, "UIPanelButtonTemplate")
SyncBtn:SetSize(120, 24); SyncBtn:SetPoint("BOTTOMRIGHT", -14, 12); SyncBtn:SetText(L("BTN_REFRESH"))
SyncBtn:SetScript("OnClick", function() ScanMyQuests(true); SendSyncMessage("QREQ", "1") end)

function TwoBros_UpdateQuestUI()
    local pUnit = GetPartnerUnit()
    HeaderQuestText:SetText(L("COL_QUEST"))
    HeaderYouText:SetText(L("COL_YOU"))
    HeaderPartnerText:SetText((pUnit and ShortName(UnitName(pUnit))) or PartnerName or L("COL_PARTNER"))

    local shared, onlyMine, onlyHis, all = {}, {}, {}, {}
    for t in pairs(MyQuests) do all[t] = true end
    for t in pairs(PartnerQuests) do all[t] = true end
    for t in pairs(all) do
        if MyQuests[t] and PartnerQuests[t] then table.insert(shared, t)
        elseif MyQuests[t] then table.insert(onlyMine, t)
        else table.insert(onlyHis, t) end
    end
    table.sort(shared); table.sort(onlyMine); table.sort(onlyHis)

    local ordered = {}
    for _, t in ipairs(shared)   do table.insert(ordered, { t = t, c = "|cff44ff44", m = MyQuests[t].progress, h = PartnerQuests[t] }) end
    for _, t in ipairs(onlyMine) do table.insert(ordered, { t = t, c = "|cffff6666", m = MyQuests[t].progress, h = nil }) end
    for _, t in ipairs(onlyHis)  do table.insert(ordered, { t = t, c = "|cffffbb44", m = nil, h = PartnerQuests[t] }) end

    if #ordered == 0 then
        for _, r in ipairs(QuestTableRows) do r:Hide() end
        QuestEmptyText:SetText("|cffaaaaaa" .. L("NO_QUESTS_MSG") .. "|r"); QuestEmptyText:Show()
        QuestScrollChild:SetHeight(QuestScrollFrame:GetHeight() or 270)
        QuestScrollFrame:UpdateScrollChildRect()
        return
    end
    QuestEmptyText:Hide()

    local y = 0
    for idx, e in ipairs(ordered) do
        local row = GetQuestTableRow(idx)
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", QuestScrollChild, "TOPLEFT", 0, -y)
        row.bg:SetColorTexture(1, 1, 1, (idx % 2 == 0) and 0.05 or 0)
        row.colQuest:SetText(e.c .. e.t .. "|r")
        row.colYou:SetText(FormatCellProgress(e.m))
        row.colPartner:SetText(FormatCellProgress(e.h))
        local rowH = math.max(20, math.max(row.colQuest:GetStringHeight() or 12, row.colYou:GetStringHeight() or 12, row.colPartner:GetStringHeight() or 12) + 8)
        row:SetHeight(rowH); row:Show()
        y = y + rowH
    end
    for idx = #ordered + 1, #QuestTableRows do QuestTableRows[idx]:Hide() end
    QuestScrollChild:SetHeight(math.max(QuestScrollFrame:GetHeight() or 270, y + 8))
    QuestScrollFrame:UpdateScrollChildRect()
end

-- ============================================================================
-- 9. UI: TACTICAL HUD (No title, auto compact size, Secret-Value safe)
-- ============================================================================

local HudFrame = CreateFrame("Frame", "TwoBrosHudFrame", UIParent, BACKDROP)
HudFrame:SetSize(220, 140)
HudFrame:SetPoint("CENTER", UIParent, "CENTER", -250, 100)
if HudFrame.SetBackdrop then
    HudFrame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16, insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    HudFrame:SetBackdropColor(0, 0, 0, 0.78)
end
MakeMovable(HudFrame)

local HudBody = HudFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
HudBody:SetPoint("TOPLEFT", 10, -10); HudBody:SetWidth(200); HudBody:SetJustifyH("LEFT"); HudBody:SetJustifyV("TOP"); HudBody:SetText(L("HUD_LOADING"))

local HudMeasureFS = HudFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
HudMeasureFS:SetWidth(0); HudMeasureFS:SetWordWrap(false); HudMeasureFS:Hide()

local function MeasureLineWidth(str)
    if not str or str == "" then return 0 end
    local plain = string.gsub(string.gsub(str, "|c%x%x%x%x%x%x%x%x", ""), "|r", "")
    HudMeasureFS:SetWidth(0); HudMeasureFS:SetText(plain)
    local ok, w = pcall(HudMeasureFS.GetStringWidth, HudMeasureFS)
    return (ok and type(w) == "number" and not IsSecret(w)) and w or 0
end

local HudManaHeader = HudFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
HudManaHeader:SetPoint("TOPLEFT", HudBody, "BOTTOMLEFT", 0, -8)
HudManaHeader:SetSize(200, 14); HudManaHeader:SetJustifyH("LEFT"); HudManaHeader:SetWordWrap(false); HudManaHeader:Hide()

local HudManaRows = {}
for i = 1, 5 do
    local row = HudFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row:SetPoint("TOPLEFT", i == 1 and HudManaHeader or HudManaRows[i - 1], "BOTTOMLEFT", 0, -3)
    row:SetSize(200, 14); row:SetJustifyH("LEFT"); row:SetWordWrap(false); row:Hide()
    HudManaRows[i] = row
end

local function AppendSpellLines(lines, classKey, cdTable, isOwn, now, partnerUnit)
    local shown = 0
    for _, sp in ipairs(TrackedSpellOrder[classKey] or {}) do
        if (isOwn and IsOwnSpellKnown(sp.name)) or ((not isOwn) and ((not partnerUnit) or IsPartnerSpellKnown(sp, partnerUnit))) then
            shown = shown + 1
            local rem = 0
            if isOwn then
                local apiRem, sec = GetOwnSpellRemainingCD(sp.name)
                if not sec and apiRem ~= nil then
                    if apiRem > 0.5 then
                        local wasReady = (not cdTable[sp.name]) or ((cdTable[sp.name] - now) <= 0.5)
                        rem = apiRem; cdTable[sp.name] = now + apiRem
                        if wasReady and (now - (LastBroadcastAt[sp.name] or 0)) > 2.0 then
                            LastBroadcastAt[sp.name] = now
                            SendSyncMessage("CD", sp.name .. "=" .. math.ceil(apiRem))
                        end
                    elseif LastCastAt[sp.name] and (now - LastCastAt[sp.name]) < 1.5 and cdTable[sp.name] then
                        rem = cdTable[sp.name] - now
                    else
                        cdTable[sp.name] = nil
                    end
                elseif cdTable[sp.name] then
                    rem = cdTable[sp.name] - now
                end
            elseif cdTable[sp.name] then
                rem = cdTable[sp.name] - now
            end

            if rem > 0.5 then
                table.insert(lines, "  |cffff5555" .. sp.name .. ":|r " .. FormatCooldown(rem))
            else
                if cdTable[sp.name] and (cdTable[sp.name] - now) <= 0.5 then cdTable[sp.name] = nil end
                table.insert(lines, "  |cff00ff00" .. sp.name .. ":|r " .. L("SPELL_READY"))
            end
        end
    end
    if shown == 0 then table.insert(lines, "  |cff888888" .. L("NO_LEARNED_SPELLS") .. "|r") end
end

local function AppendPartyBuffLines(lines, now)
    local units = GetGroupUnits(true, true)
    local hasPal, hasPri, priSpirit = false, false, false
    for _, u in ipairs(units) do
        local _, cls = UnitClass(u)
        if cls == "PALADIN" then hasPal = true
        elseif cls == "PRIEST" then
            hasPri = true
            local lvl = UnitLevel(u)
            if lvl and not IsSecret(lvl) and lvl >= 30 then priSpirit = true end
        end
    end

    local buffLines, bagEntries = {}, {}
    for _, u in ipairs(units) do
        local isSelf = (u == "player")
        local uName = ShortName(UnitName(u)) or (isSelf and L("LABEL_YOU") or u)
        local disp = isSelf and L("LABEL_YOU") or uName
        local cache, bagEnd = ScanUnitBuffs(u)
        if isSelf then SendMySleepingBag(false) end

        local parts = {}
        local b = cache.BLESSING
        if b and b.endTime and (b.endTime - now) > 0.5 then
            local rem = b.endTime - now
            table.insert(parts, ((rem > 60) and "|cff00ff00" or "|cffffcc00") .. b.tag .. " " .. FormatBuffTime(rem) .. "|r")
        elseif hasPal then table.insert(parts, "|cffff5555" .. L("NO_BLESSING") .. "|r") end

        local f = cache.FORT
        if f and f.endTime and (f.endTime - now) > 0.5 then
            local rem = f.endTime - now
            table.insert(parts, ((rem > 60) and "|cff00ff00" or "|cffffcc00") .. "Fort " .. FormatBuffTime(rem) .. "|r")
        elseif hasPri then table.insert(parts, "|cffff5555Fort -|r") end

        local s = cache.SPIRIT
        if s and s.endTime and (s.endTime - now) > 0.5 then
            local rem = s.endTime - now
            table.insert(parts, ((rem > 60) and "|cff00ff00" or "|cffffcc00") .. "Spirit " .. FormatBuffTime(rem) .. "|r")
        elseif priSpirit then table.insert(parts, "|cffff5555Spirit -|r") end

        if #parts > 0 then table.insert(buffLines, "  " .. disp .. ": " .. table.concat(parts, " | ")) end

        local bagStr = "|cffff5555-|r"
        if bagEnd and (bagEnd - now) > 0.5 then
            local rem = bagEnd - now
            local col = (rem > 1800 and "|cff00ff00") or (rem > 300 and "|cffffcc00") or "|cffff5555"
            bagStr = col .. FormatBuffTime(rem) .. "|r"
        end
        table.insert(bagEntries, { name = disp, val = bagStr })
    end

    if #bagEntries == 1 then
        table.insert(buffLines, "  " .. L("SLEEPING_BAG") .. ": " .. bagEntries[1].val)
    elseif #bagEntries == 2 then
        table.insert(buffLines, "  " .. L("SLEEPING_BAG") .. ": " .. bagEntries[1].name .. " " .. bagEntries[1].val .. " | " .. bagEntries[2].name .. " " .. bagEntries[2].val)
    elseif #bagEntries > 2 then
        table.insert(buffLines, "  |cffffd100" .. L("SLEEPING_BAG") .. ":|r")
        for i = 1, #bagEntries, 2 do
            local a, b = bagEntries[i], bagEntries[i + 1]
            table.insert(buffLines, "    " .. a.name .. " " .. a.val .. (b and (" | " .. b.name .. " " .. b.val) or ""))
        end
    end

    if #buffLines > 0 then
        table.insert(lines, ""); table.insert(lines, "|cff66ccff" .. L("BUFFS_TITLE") .. ":|r")
        for _, bl in ipairs(buffLines) do table.insert(lines, bl) end
    end
end

local function UpdatePartyManaWidgets()
    if not ShowMana then
        HudManaHeader:Hide()
        for _, r in ipairs(HudManaRows) do r:Hide() end
        return 0, 0
    end

    local rowIdx, maxW = 0, 0
    for _, u in ipairs(GetGroupUnits(true, true)) do
        if rowIdx >= #HudManaRows then break end
        local isSelf = (u == "player")
        local uName = ShortName(UnitName(u)) or (isSelf and L("LABEL_YOU") or u)
        local disp = isSelf and L("LABEL_YOU") or uName
        local _, cls = UnitClass(u)
        local curM, maxM, secC, secM, hasMana = GetUnitManaRaw(u)
        if isSelf and not HasScannedSpellbook then ScanMyKnownSpells() end
        local heal = isSelf and (MyHealSpellInfo or EstimateHealSpell(cls, UnitLevel("player")))
            or ((uName and PartnerHealSpells[uName]) or EstimateHealSpell(cls, UnitLevel(u)))

        if hasMana and heal and heal.cost and heal.cost > 0 then
            rowIdx = rowIdx + 1
            local rowFS, done = HudManaRows[rowIdx], false

            if not secC and not secM and type(curM) == "number" and type(maxM) == "number" and maxM > 0 then
                local casts = math.floor(curM / heal.cost)
                local col = (casts >= 5 and "|cff00ff00") or (casts >= 2 and "|cffffcc00") or "|cffff5555"
                rowFS:SetText("  " .. disp .. ": " .. col .. casts .. "x " .. heal.name .. "|r")
                LastManaMode, done = "plain", true
            end
            if not done then
                local knownMax = (not secM and type(maxM) == "number" and maxM > 0) and maxM or heal.maxMana
                local curve = knownMax and UnitPowerPercent and GetPctCastCurve(knownMax, heal.cost)
                if curve then
                    local okP, secCasts = pcall(UnitPowerPercent, u, MANA_TYPE, false, curve)
                    if okP and secCasts ~= nil and pcall(rowFS.SetFormattedText, rowFS, "  %s: |cff00ff00%.0fx %s|r", disp, secCasts, heal.name) then
                        LastManaMode, done = "pctCurve", true
                    end
                end
            end
            if not done and UnitPowerPercent then
                local p100 = GetPct100Curve()
                local okP, secPct = p100 and pcall(UnitPowerPercent, u, MANA_TYPE, false, p100)
                if okP and secPct ~= nil and pcall(rowFS.SetFormattedText, rowFS, "  %s: |cff66ccff%.0f%%|r (%s)", disp, secPct, heal.name) then
                    LastManaMode, done = "secretPct", true
                end
            end
            if not done then rowFS:SetText("  " .. disp .. ": |cff888888" .. L("MANA_SECRET") .. "|r"); LastManaMode = "fallback" end

            local estW = MeasureLineWidth("  " .. disp .. ": 99x " .. heal.name)
            if estW > maxW then maxW = estW end
            rowFS:Show()
        end
    end

    for i = rowIdx + 1, #HudManaRows do HudManaRows[i]:Hide() end
    if rowIdx > 0 then
        HudManaHeader:SetText("|cff66ccff" .. L("PARTY_MANA_TITLE") .. ":|r"); HudManaHeader:Show()
        maxW = math.max(maxW, MeasureLineWidth(L("PARTY_MANA_TITLE") .. ":"))
    else
        HudManaHeader:Hide()
    end
    return rowIdx, maxW
end

function TwoBros_UpdateHud()
    local now, lines, shownAny = GetTime(), {}, false
    local _, myClass = UnitClass("player")
    local pUnit = GetPartnerUnit()
    local pClass = pUnit and select(2, UnitClass(pUnit)) or nil
    local pDisp = (pUnit and ShortName(UnitName(pUnit))) or PartnerName or L("LABEL_PARTNER")

    if pUnit and pClass and TrackedSpellOrder[pClass] then
        table.insert(lines, "|cffffd100" .. pDisp .. " (" .. pClass .. "):|r")
        AppendSpellLines(lines, pClass, PartnerCooldowns, false, now, pUnit)
        shownAny = true
    end
    if myClass and TrackedSpellOrder[myClass] then
        if #lines > 0 then table.insert(lines, "") end
        table.insert(lines, "|cff66ccff" .. L("LABEL_YOU") .. " (" .. myClass .. "):|r")
        AppendSpellLines(lines, myClass, MyCooldowns, true, now, nil)
        shownAny = true
    end
    if not shownAny then
        table.insert(lines, "|cffffd100Priest:|r"); AppendSpellLines(lines, "PRIEST", PartnerCooldowns, false, now, nil)
        table.insert(lines, ""); table.insert(lines, "|cffffd100Paladin:|r"); AppendSpellLines(lines, "PALADIN", PartnerCooldowns, false, now, nil)
    end

    table.insert(lines, "")
    if WeakenedSoulEnd and (WeakenedSoulEnd - now) > 0.5 then
        table.insert(lines, "|cffff8800" .. L("SHIELD_WS") .. ":|r " .. FormatCooldown(WeakenedSoulEnd - now))
    else
        WeakenedSoulEnd = nil
        table.insert(lines, "|cff00ff00" .. L("SHIELD_WS") .. ":|r " .. L("SPELL_READY"))
    end

    if ShowBuffs then AppendPartyBuffLines(lines, now) end

    local bodyW = 0
    for _, ln in ipairs(lines) do bodyW = math.max(bodyW, MeasureLineWidth(ln)) end
    local manaRows, manaW = UpdatePartyManaWidgets()

    local hudW = math.max(150, math.min(320, math.ceil(math.max(bodyW, manaW)) + 20))
    local cw = hudW - 18
    HudFrame:SetWidth(hudW); HudBody:SetWidth(cw); HudBody:SetText(table.concat(lines, "\n"))
    HudManaHeader:SetWidth(cw)
    for _, r in ipairs(HudManaRows) do r:SetWidth(cw) end

    local okH, rawH = pcall(HudBody.GetStringHeight, HudBody)
    local bodyH = math.max((okH and type(rawH) == "number" and not IsSecret(rawH)) and rawH or 0, #lines * 12)
    local extraH = (manaRows > 0) and (8 + 14 + manaRows * 17) or 0
    HudFrame:SetHeight(math.max(46, math.ceil(10 + bodyH + extraH + 12)))
end

-- ============================================================================
-- 10. UI: SMART LOOT ALERT & SETTINGS
-- ============================================================================

local LootFrame = CreateFrame("Frame", "TwoBrosLootFrame", UIParent, BACKDROP)
LootFrame:SetSize(280, 75); LootFrame:SetPoint("TOP", 0, -120)
if LootFrame.SetBackdrop then
    LootFrame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background", edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 16, edgeSize = 16, insets = { left = 6, right = 6, top = 6, bottom = 6 },
    })
end
LootFrame:Hide()

local LootText = LootFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
LootText:SetPoint("TOP", 0, -10)

local TradeBtn = CreateFrame("Button", nil, LootFrame, "UIPanelButtonTemplate")
TradeBtn:SetSize(110, 22); TradeBtn:SetPoint("BOTTOMLEFT", 15, 10); TradeBtn:SetText(L("BTN_TRADE"))
TradeBtn:SetScript("OnClick", function()
    local tgt = PartnerName or (GetPartnerUnit() and ShortName(UnitName(GetPartnerUnit())))
    if tgt and CheckInteractDistance(tgt, 2) then InitiateTrade(tgt)
    else DEFAULT_CHAT_FRAME:AddMessage("|cffff5555[TwoBros]|r " .. L("TRADE_TOO_FAR")) end
    LootFrame:Hide()
end)

local DismissLootBtn = CreateFrame("Button", nil, LootFrame, "UIPanelButtonTemplate")
DismissLootBtn:SetSize(80, 22); DismissLootBtn:SetPoint("BOTTOMRIGHT", -15, 10); DismissLootBtn:SetText(L("BTN_CLOSE"))
DismissLootBtn:SetScript("OnClick", function() LootFrame:Hide() end)

function TwoBros_ShowLootAlert(itemLink, reason)
    LootText:SetText(reason .. "\n" .. itemLink); LootFrame:Show()
end

local function ApplySettings()
    TitleText:SetText(L("QUEST_FRAME_TITLE"))
    BuffsCheckLabel:SetText(L("OPT_BUFFS")); ManaCheckLabel:SetText(L("OPT_MANA"))
    BuffsCheck:SetChecked(ShowBuffs); ManaCheck:SetChecked(ShowMana)
    ShareBtn:SetText(L("BTN_SHARE_MISSING")); LangBtn:SetText(L("BTN_LANG")); SyncBtn:SetText(L("BTN_REFRESH"))
    TradeBtn:SetText(L("BTN_TRADE")); DismissLootBtn:SetText(L("BTN_CLOSE"))
    ScanMyQuests(false); TwoBros_UpdateHud()
end

local function SetHudOption(key, enabled, announce)
    if type(TwoBrosDB) ~= "table" then TwoBrosDB = {} end
    local val = enabled and true or false
    if key == "buffs" then ShowBuffs, TwoBrosDB.showBuffs = val, val; BuffsCheck:SetChecked(val)
    elseif key == "mana" then ShowMana, TwoBrosDB.showMana = val, val; ManaCheck:SetChecked(val) end
    if announce then
        local lbl = (key == "buffs") and L("OPT_BUFFS") or L("OPT_MANA")
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[TwoBros]|r " .. lbl .. ": " .. (val and L("OPT_ON") or L("OPT_OFF")))
    end
    TwoBros_UpdateHud()
end

local function SetLanguage(lang, announce)
    if lang ~= "en" and lang ~= "pl" then DEFAULT_CHAT_FRAME:AddMessage("|cffffcc00[TwoBros]|r " .. L("LANG_USAGE")); return end
    CurrentLang = lang
    if type(TwoBrosDB) ~= "table" then TwoBrosDB = {} end
    TwoBrosDB.lang = lang
    ApplySettings()
    if announce then DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[TwoBros]|r " .. L("LANG_CHANGED")) end
end

BuffsCheck:SetScript("OnClick", function(self) SetHudOption("buffs", self:GetChecked(), false) end)
ManaCheck:SetScript("OnClick", function(self) SetHudOption("mana", self:GetChecked(), false) end)
LangBtn:SetScript("OnClick", function() SetLanguage(CurrentLang == "en" and "pl" or "en", true) end)

-- ============================================================================
-- 11. EVENTS & SLASH COMMANDS
-- ============================================================================

local function RecordSpellCast(isOwn, spellName)
    if not spellName or IsSecret(spellName) then return end
    local ok, dur = pcall(function() return TrackedSpells[spellName] end)
    if not ok or not dur then return end
    local now = GetTime()
    if isOwn then
        MyCooldowns[spellName], LastCastAt[spellName] = now + dur, now
        if (now - (LastBroadcastAt[spellName] or 0)) > 1.0 then
            LastBroadcastAt[spellName] = now
            SendSyncMessage("CD", spellName .. "=" .. dur)
        end
    else
        PartnerCooldowns[spellName] = now + dur
    end
    TwoBros_UpdateHud()
end

local function ApplyBuffToUnits(targetKey, tag, slot, dur)
    local now = GetTime()
    if targetKey == "*" then
        for _, u in ipairs(GetGroupUnits(true)) do
            local uName = ShortName(UnitName(u)) or u
            PartyBuffCache[uName] = PartyBuffCache[uName] or {}
            PartyBuffCache[uName][slot] = { tag = tag, endTime = now + dur, castAt = now }
        end
    elseif targetKey then
        PartyBuffCache[targetKey] = PartyBuffCache[targetKey] or {}
        PartyBuffCache[targetKey][slot] = { tag = tag, endTime = now + dur, castAt = now }
    end
end

local EventFrame = CreateFrame("Frame")
for _, ev in ipairs({
    "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED",
    "PLAYER_LEVEL_UP", "QUEST_LOG_UPDATE", "GROUP_ROSTER_UPDATE", "CHAT_MSG_ADDON",
    "CHAT_MSG_LOOT", "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_AURA",
}) do EventFrame:RegisterEvent(ev) end
pcall(function() EventFrame:RegisterEvent("UNIT_POWER_UPDATE") end)

EventFrame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if (...) == "TwoBros" then
            if type(TwoBrosDB) ~= "table" then TwoBrosDB = {} end
            if TwoBrosDB.lang ~= "en" and TwoBrosDB.lang ~= "pl" then TwoBrosDB.lang = "en" end
            if TwoBrosDB.showBuffs == nil then TwoBrosDB.showBuffs = true end
            if TwoBrosDB.showMana == nil then TwoBrosDB.showMana = true end
            CurrentLang, ShowBuffs, ShowMana = TwoBrosDB.lang, TwoBrosDB.showBuffs and true or false, TwoBrosDB.showMana and true or false
            ApplySettings()
        end

    elseif event == "PLAYER_ENTERING_WORLD" then
        if type(TwoBrosDB) == "table" then
            if TwoBrosDB.lang == "en" or TwoBrosDB.lang == "pl" then CurrentLang = TwoBrosDB.lang end
            if TwoBrosDB.showBuffs ~= nil then ShowBuffs = TwoBrosDB.showBuffs and true or false end
            if TwoBrosDB.showMana ~= nil then ShowMana = TwoBrosDB.showMana and true or false end
            ApplySettings()
        end
        ScanMyKnownSpells(); ScanMyQuests(true); CheckWeakenedSoul("player"); TwoBros_UpdateHud()
        SendMyActiveCooldowns(); SendKnownAndHealInfo(); SendMySleepingBag(true); SendSyncMessage("CDREQ", "1")
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[TwoBros]|r " .. L("LOADED_MSG"))

    elseif event == "SPELLS_CHANGED" or event == "PLAYER_LEVEL_UP" or event == "PLAYER_REGEN_ENABLED" then
        ScanMyKnownSpells(); TwoBros_UpdateHud()
        if event == "PLAYER_REGEN_ENABLED" then SendMyActiveCooldowns() end
        SendKnownAndHealInfo()

    elseif event == "UNIT_POWER_UPDATE" then
        local u, tok = ...
        if u and not IsSecret(u) and (not tok or IsSecret(tok) or tok == "MANA") and (u == "player" or string.match(u, "^party%d$")) then
            TwoBros_UpdateHud()
        end

    elseif event == "QUEST_LOG_UPDATE" then
        ScanMyQuests(true)

    elseif event == "GROUP_ROSTER_UPDATE" then
        if not InParty() then
            PartnerQuests, PartnerCooldowns, PartnerKnownSpells, PartnerHealSpells = {}, {}, {}, {}
            HasPartnerKnownSync, PartnerName = false, nil
        else
            ScanMyKnownSpells(); ScanMyQuests(true); SendMyActiveCooldowns(); SendKnownAndHealInfo()
            SendMySleepingBag(true); SendSyncMessage("QREQ", "1"); SendSyncMessage("CDREQ", "1")
        end
        TwoBros_UpdateHud()

    elseif event == "CHAT_MSG_LOOT" then
        local text = ...
        if text and not IsSecret(text) and string.find(text, "You receive loot:") then
            CheckItemForPartner(string.match(text, "(|c%x+|Hitem:.-|h%[.-%]|h|r)"))
        end

    elseif event == "CHAT_MSG_ADDON" then
        local prefix, message, _, sender = ...
        if IsSecret(prefix) or IsSecret(message) or IsSecret(sender) then return end
        local shortSender = ShortName(sender)
        if prefix ~= ADDON_PREFIX or not shortSender or shortSender == ShortName(UnitName("player")) then return end
        PartnerName = shortSender
        local msgType, payload = string.match(message, "^(%u+):(.*)")
        if not msgType then return end
        LastPartnerMsgType, LastPartnerMsgTime = msgType, GetTime()

        if msgType == "QSTART" then IncomingPartnerQuests = {}
        elseif msgType == "QCHUNK" then
            IncomingPartnerQuests = IncomingPartnerQuests or {}
            for entry in string.gmatch(payload, "([^|]+)") do
                local t, p = string.match(entry, "(.-)=(.*)")
                if t and p then IncomingPartnerQuests[t] = p end
            end
        elseif msgType == "QEND" and IncomingPartnerQuests then
            PartnerQuests, IncomingPartnerQuests = IncomingPartnerQuests, nil
            TwoBros_UpdateQuestUI()
        elseif msgType == "QREQ" then ScanMyQuests(true)
        elseif msgType == "CDREQ" then
            SendMyActiveCooldowns(); SendKnownAndHealInfo(); SendMySleepingBag(true)
        elseif msgType == "BAG" then
            local rem = tonumber(payload) or 0
            SleepingBagEnds[shortSender] = (rem > 0) and (GetTime() + rem) or nil
            TwoBros_UpdateHud()
        elseif msgType == "KNOWN" then
            PartnerKnownSpells, HasPartnerKnownSync = {}, true
            for sp in string.gmatch(payload, "([^|]+)") do if sp ~= "" then PartnerKnownSpells[sp] = true end end
            TwoBros_UpdateHud()
        elseif msgType == "HEAL" then
            local hName, costStr, maxStr = string.match(payload, "^(.-)=(%d+)|?(%d*)$")
            local cost, maxM = tonumber(costStr), tonumber(maxStr)
            if hName and cost and cost > 0 then
                PartnerHealSpells[shortSender] = { name = hName, cost = cost, maxMana = (maxM and maxM > 0) and maxM or nil }
                TwoBros_UpdateHud()
            end
        elseif msgType == "CD" then
            local sp, dStr = string.match(payload, "(.-)=(%d+)")
            local dur = tonumber(dStr)
            if sp and dur and dur > 0 then PartnerCooldowns[sp] = GetTime() + dur; TwoBros_UpdateHud() end
        elseif msgType == "CDSYNC" then
            PartnerCooldowns = {}
            local now = GetTime()
            for entry in string.gmatch(payload, "([^|]+)") do
                local sp, rStr = string.match(entry, "(.-)=(%d+)")
                local rem = tonumber(rStr)
                if sp and rem and rem > 0 then PartnerCooldowns[sp] = now + rem end
            end
            TwoBros_UpdateHud()
        elseif msgType == "WS" then
            local dur = tonumber(payload) or 15
            if dur > 0 then WeakenedSoulEnd = GetTime() + dur; TwoBros_UpdateHud() end
        elseif msgType == "BUFF" then
            local tgt, tag, slot, dStr = string.match(payload, "^([^|]+)|([^|]+)|([^|]+)|(%d+)$")
            local dur = tonumber(dStr)
            if tgt and tag and slot and dur and dur > 0 then ApplyBuffToUnits(tgt, tag, slot, dur); TwoBros_UpdateHud() end
        end

    elseif event == "UNIT_SPELLCAST_SENT" then
        local u, tgtName, _, sid = ...
        if u == "player" and sid and not IsSecret(sid) then
            local sp = GetSpellNameByID(sid)
            local resolved = (tgtName and not IsSecret(tgtName)) and ShortName(tgtName) or nil
            if sp == "Power Word: Shield" then LastShieldTarget = resolved
            elseif sp and TrackedPartyBuffs[sp] then LastBuffTarget = resolved end
        end

    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local u, _, sid = ...
        if not u or IsSecret(u) or not sid or IsSecret(sid) then return end
        local sp = GetSpellNameByID(sid)
        if u == "player" then
            if sp == "Power Word: Shield" then
                local myShort, pUnit = ShortName(UnitName("player")), GetPartnerUnit()
                local pShort = (pUnit and ShortName(UnitName(pUnit))) or PartnerName
                if pShort and (LastShieldTarget == pShort or (not LastShieldTarget and UnitExists("target") and UnitIsUnit("target", pUnit))) then
                    WeakenedSoulEnd = GetTime() + 15; SendSyncMessage("WS", "15"); TwoBros_UpdateHud()
                elseif not pShort or LastShieldTarget == myShort then
                    WeakenedSoulEnd = GetTime() + 15; TwoBros_UpdateHud()
                end
                LastShieldTarget = nil
            elseif sp and TrackedPartyBuffs[sp] then
                local b = TrackedPartyBuffs[sp]
                local tgt = b.isGroup and "*" or LastBuffTarget or (UnitExists("target") and UnitIsFriend("player", "target") and ShortName(UnitName("target"))) or ShortName(UnitName("player"))
                if tgt then
                    ApplyBuffToUnits(tgt, b.tag, b.slot, b.dur)
                    SendSyncMessage("BUFF", tgt .. "|" .. b.tag .. "|" .. b.slot .. "|" .. b.dur)
                end
                LastBuffTarget = nil; TwoBros_UpdateHud()
            end
            RecordSpellCast(true, sp)
        elseif string.match(u, "^party%d$") or string.match(u, "^raid%d+$") then
            RecordSpellCast(false, sp)
        end

    elseif event == "UNIT_AURA" then
        local u = ...
        if u and not IsSecret(u) and (u == "player" or string.match(u, "^party%d$") or string.match(u, "^raid%d+$")) then
            CheckWeakenedSoul(u)
            ScanUnitBuffs(u)
        end
    end
end)

local hudElapsed = 0
HudFrame:SetScript("OnUpdate", function(_, elapsed)
    hudElapsed = hudElapsed + elapsed
    if hudElapsed < 0.5 then return end
    hudElapsed = 0
    TwoBros_UpdateHud()
end)

SLASH_TWOBROS1, SLASH_TWOBROS2 = "/tb", "/twobros"
SlashCmdList["TWOBROS"] = function(msg)
    local cmd, arg = string.match(string.lower(string.match(msg or "", "^%s*(.-)%s*$") or ""), "^(%S+)%s*(.*)$")
    cmd, arg = cmd or "", arg or ""
    if cmd == "hud" then
        if HudFrame:IsShown() then HudFrame:Hide() else TwoBros_UpdateHud(); HudFrame:Show() end
    elseif cmd == "buffs" or cmd == "buffy" then SetHudOption("buffs", not ShowBuffs, true)
    elseif cmd == "mana" then SetHudOption("mana", not ShowMana, true)
    elseif cmd == "lang" or cmd == "language" then SetLanguage(arg == "" and (CurrentLang == "en" and "pl" or "en") or arg, true)
    elseif cmd == "debug" then
        local ver, _, _, toc = GetBuildInfo()
        local _, myClass = UnitClass("player")
        local pUnit = GetPartnerUnit()
        local pClass = pUnit and select(2, UnitClass(pUnit)) or L("DEBUG_NONE")
        local pName = pUnit and ShortName(UnitName(pUnit)) or (PartnerName or L("DEBUG_NONE"))
        local syncInfo = LastPartnerMsgType and (LastPartnerMsgType .. " (" .. Lf("DEBUG_AGO", math.floor(GetTime() - LastPartnerMsgTime)) .. ")") or L("DEBUG_NO_SYNC")
        local wsRem = WeakenedSoulEnd and math.max(0, math.ceil(WeakenedSoulEnd - GetTime())) or 0
        local _, _, pSecC, pSecM = GetUnitManaRaw("player")
        local _, _, bSecC, bSecM = GetUnitManaRaw(pUnit)
        local myHealStr = MyHealSpellInfo and (MyHealSpellInfo.name .. "=" .. MyHealSpellInfo.cost) or "nil"
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[TwoBros Debug]|r Build=" .. tostring(ver) .. " (" .. tostring(toc) .. "), Combat=" .. tostring(InCombatLockdown and InCombatLockdown()) .. ", SecretAPI=" .. tostring(issecretvalue ~= nil) .. ", Lang=" .. CurrentLang)
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[TwoBros Debug]|r " .. L("LABEL_YOU") .. "=" .. tostring(myClass) .. ", PartnerUnit=" .. tostring(pUnit) .. ", Partner=" .. tostring(pName) .. " (" .. tostring(pClass) .. ")")
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[TwoBros Debug]|r " .. L("DEBUG_LAST_SYNC") .. ": " .. syncInfo .. ", WeakenedSoul=" .. wsRem .. "s")
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ff00[TwoBros Debug]|r Mana mode=" .. LastManaMode .. ", player(secC=" .. tostring(pSecC) .. ",secM=" .. tostring(pSecM) .. "), partner(secC=" .. tostring(bSecC) .. ",secM=" .. tostring(bSecM) .. "), heal=" .. myHealStr)
    else
        if QuestFrame:IsShown() then QuestFrame:Hide()
        else
            ScanMyQuests(true); SendMyActiveCooldowns(); SendKnownAndHealInfo()
            SendMySleepingBag(true); SendSyncMessage("QREQ", "1"); SendSyncMessage("CDREQ", "1")
            QuestFrame:Show()
        end
    end
end
