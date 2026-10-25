-------------------------------------------------------------------------------
--                   Inspector_UI_Advertiser.lua                             --
-- Raid Advertiser module - Accessible High-Visibility Dashboard Layout:      --
--   * Top Preset & Quick Action Strip (ICC 25N, 25HC, 10, ToC, VoA, Daily)  --
--   * Left Column: Raid Details, Loot Reserves (Pill Toggles), Dispatch     --
--   * Right Column: Dedicated Roles & Spec Roster with official 3.3.5a      --
--     class/spec spell icons, role steppers, category bulk-toggle actions,  --
--     plus Live Announcement Preview with direct override and revert.       --
-- Bound directly to InspectorDB.ad and Inspector_Advertiser.lua.            --
-- WoW 3.3.5a (Interface: 30300). Zero overlapping, ElvUI compatible.       --
-------------------------------------------------------------------------------

local C  = Inspector_UI.C
local UC = Inspector_UI.UC

local moduleRoot = nil
local specBtns   = {}
local presetBtns = {}
local sizeBtns   = {}
local resPillBtns= {}

-- ============================================================
-- CLASS & SPEC DEFINITIONS (CANONICAL WOW 3.3.5A ICONS & COLORS)
-- Clean, non-truncating display names with full tooltips
-- ============================================================
local CLASS_COLORS = {
    DEATHKNIGHT = { r = 0.77, g = 0.12, b = 0.23, hex = "c41f3b" },
    DRUID       = { r = 1.00, g = 0.49, b = 0.04, hex = "ff7d0a" },
    HUNTER      = { r = 0.67, g = 0.83, b = 0.45, hex = "abd473" },
    MAGE        = { r = 0.41, g = 0.80, b = 0.94, hex = "69ccf0" },
    PALADIN     = { r = 0.96, g = 0.55, b = 0.73, hex = "f58cba" },
    PRIEST      = { r = 1.00, g = 1.00, b = 1.00, hex = "ffffff" },
    ROGUE       = { r = 1.00, g = 0.96, b = 0.41, hex = "fff569" },
    SHAMAN      = { r = 0.14, g = 0.35, b = 1.00, hex = "0070de" },
    WARLOCK     = { r = 0.58, g = 0.51, b = 0.79, hex = "9482c9" },
    WARRIOR     = { r = 0.78, g = 0.61, b = 0.43, hex = "c79c6e" },
}

local SPEC_INFO = {
    -- TANKS (4)
    bdk = {
        key = "bdk", short = "BDK", abbr = "BDK", fullName = "Blood Death Knight",
        class = "DEATHKNIGHT", role = "tank", roleName = "Tank",
        icon = "Interface\\Icons\\Spell_Deathknight_BloodPresence",
        col = CLASS_COLORS.DEATHKNIGHT,
    },
    ppala = {
        key = "ppala", short = "Prot Pala", abbr = "Prot Pala", fullName = "Protection Paladin",
        class = "PALADIN", role = "tank", roleName = "Tank",
        icon = "Interface\\Icons\\Spell_Holy_DevotionAura",
        col = CLASS_COLORS.PALADIN,
    },
    pwar = {
        key = "pwar", short = "Prot War", abbr = "Prot War", fullName = "Protection Warrior",
        class = "WARRIOR", role = "tank", roleName = "Tank",
        icon = "Interface\\Icons\\Ability_Warrior_DefensiveStance",
        col = CLASS_COLORS.WARRIOR,
    },
    bear = {
        key = "bear", short = "Bear", abbr = "Bear", fullName = "Feral Bear Druid",
        class = "DRUID", role = "tank", roleName = "Tank",
        icon = "Interface\\Icons\\Ability_Racial_BearForm",
        col = CLASS_COLORS.DRUID,
    },

    -- HEALERS (5)
    hpala = {
        key = "hpala", short = "Hpal", abbr = "Hpal", fullName = "Holy Paladin",
        class = "PALADIN", role = "heal", roleName = "Healer",
        icon = "Interface\\Icons\\Spell_Holy_HolyBolt",
        col = CLASS_COLORS.PALADIN,
    },
    rsham = {
        key = "rsham", short = "Rsham", abbr = "Rsham", fullName = "Restoration Shaman",
        class = "SHAMAN", role = "heal", roleName = "Healer",
        icon = "Interface\\Icons\\Spell_Nature_MagicImmunity",
        col = CLASS_COLORS.SHAMAN,
    },
    disco = {
        key = "disco", short = "Disc", abbr = "Disc", fullName = "Discipline Priest",
        class = "PRIEST", role = "heal", roleName = "Healer",
        icon = "Interface\\Icons\\Spell_Holy_PowerWordShield",
        col = CLASS_COLORS.PRIEST,
    },
    rdudu = {
        key = "rdudu", short = "Rdruid", abbr = "Rdruid", fullName = "Restoration Druid",
        class = "DRUID", role = "heal", roleName = "Healer",
        icon = "Interface\\Icons\\Spell_Nature_HealingTouch",
        col = CLASS_COLORS.DRUID,
    },
    holy = {
        key = "holy", short = "Hpriest", abbr = "Hpriest", fullName = "Holy Priest",
        class = "PRIEST", role = "heal", roleName = "Healer",
        icon = "Interface\\Icons\\Spell_Holy_GuardianSpirit",
        col = CLASS_COLORS.PRIEST,
    },

    -- MELEE DPS (9)
    uhdk = {
        key = "uhdk", short = "Unholy", abbr = "Unholy", fullName = "Unholy Death Knight",
        class = "DEATHKNIGHT", role = "mdps", roleName = "Melee DPS",
        icon = "Interface\\Icons\\Spell_Deathknight_UnholyPresence",
        col = CLASS_COLORS.DEATHKNIGHT,
    },
    ret = {
        key = "ret", short = "Ret", abbr = "Ret", fullName = "Retribution Paladin",
        class = "PALADIN", role = "mdps", roleName = "Melee DPS",
        icon = "Interface\\Icons\\Spell_Holy_AuraOfLight",
        col = CLASS_COLORS.PALADIN,
    },
    fury = {
        key = "fury", short = "Fury", abbr = "Fury", fullName = "Fury Warrior",
        class = "WARRIOR", role = "mdps", roleName = "Melee DPS",
        icon = "Interface\\Icons\\Ability_Warrior_InnerRage",
        col = CLASS_COLORS.WARRIOR,
    },
    combat = {
        key = "combat", short = "Combat", abbr = "Combat", fullName = "Combat Rogue",
        class = "ROGUE", role = "mdps", roleName = "Melee DPS",
        icon = "Interface\\Icons\\Ability_BackStab",
        col = CLASS_COLORS.ROGUE,
    },
    enha = {
        key = "enha", short = "Enh", abbr = "Enh", fullName = "Enhancement Shaman",
        class = "SHAMAN", role = "mdps", roleName = "Melee DPS",
        icon = "Interface\\Icons\\Spell_Nature_LightningShield",
        col = CLASS_COLORS.SHAMAN,
    },
    fdk = {
        key = "fdk", short = "Frost DK", abbr = "Frost DK", fullName = "Frost Death Knight",
        class = "DEATHKNIGHT", role = "mdps", roleName = "Melee DPS",
        icon = "Interface\\Icons\\Spell_Deathknight_FrostPresence",
        col = CLASS_COLORS.DEATHKNIGHT,
    },
    assa = {
        key = "assa", short = "Assa", abbr = "Assa", fullName = "Assassination Rogue",
        class = "ROGUE", role = "mdps", roleName = "Melee DPS",
        icon = "Interface\\Icons\\Ability_Rogue_Eviscerate",
        col = CLASS_COLORS.ROGUE,
    },
    feral = {
        key = "feral", short = "Feral", abbr = "Feral", fullName = "Feral Cat Druid",
        class = "DRUID", role = "mdps", roleName = "Melee DPS",
        icon = "Interface\\Icons\\Ability_Druid_CatForm",
        col = CLASS_COLORS.DRUID,
    },
    arms = {
        key = "arms", short = "Arms", abbr = "Arms", fullName = "Arms Warrior",
        class = "WARRIOR", role = "mdps", roleName = "Melee DPS",
        icon = "Interface\\Icons\\Ability_Warrior_SavageBlow",
        col = CLASS_COLORS.WARRIOR,
    },

    -- RANGED DPS (10)
    fmage = {
        key = "fmage", short = "Fire", abbr = "Fire", fullName = "Fire Mage",
        class = "MAGE", role = "rdps", roleName = "Ranged DPS",
        icon = "Interface\\Icons\\Spell_Fire_FireBolt02",
        col = CLASS_COLORS.MAGE,
    },
    boomy = {
        key = "boomy", short = "Boomie", abbr = "Boomie", fullName = "Balance Druid (Boomkin)",
        class = "DRUID", role = "rdps", roleName = "Ranged DPS",
        icon = "Interface\\Icons\\Spell_Nature_StarFall",
        col = CLASS_COLORS.DRUID,
    },
    demo = {
        key = "demo", short = "Demo", abbr = "Demo", fullName = "Demonology Warlock",
        class = "WARLOCK", role = "rdps", roleName = "Ranged DPS",
        icon = "Interface\\Icons\\Spell_Shadow_Metamorphosis",
        col = CLASS_COLORS.WARLOCK,
    },
    affli = {
        key = "affli", short = "Affli", abbr = "Affli", fullName = "Affliction Warlock",
        class = "WARLOCK", role = "rdps", roleName = "Ranged DPS",
        icon = "Interface\\Icons\\Spell_Shadow_DeathCoil",
        col = CLASS_COLORS.WARLOCK,
    },
    spriest = {
        key = "spriest", short = "Spriest", abbr = "Spriest", fullName = "Shadow Priest",
        class = "PRIEST", role = "rdps", roleName = "Ranged DPS",
        icon = "Interface\\Icons\\Spell_Shadow_ShadowWordPain",
        col = CLASS_COLORS.PRIEST,
    },
    mm = {
        key = "mm", short = "MM", abbr = "MM", fullName = "Marksmanship Hunter",
        class = "HUNTER", role = "rdps", roleName = "Ranged DPS",
        icon = "Interface\\Icons\\Ability_Marksmanship",
        col = CLASS_COLORS.HUNTER,
    },
    ele = {
        key = "ele", short = "Ele", abbr = "Ele", fullName = "Elemental Shaman",
        class = "SHAMAN", role = "rdps", roleName = "Ranged DPS",
        icon = "Interface\\Icons\\Spell_Nature_Lightning",
        col = CLASS_COLORS.SHAMAN,
    },
    destro = {
        key = "destro", short = "Destro", abbr = "Destro", fullName = "Destruction Warlock",
        class = "WARLOCK", role = "rdps", roleName = "Ranged DPS",
        icon = "Interface\\Icons\\Spell_Shadow_RainOfFire",
        col = CLASS_COLORS.WARLOCK,
    },
    arcane = {
        key = "arcane", short = "Arcane", abbr = "Arcane", fullName = "Arcane Mage",
        class = "MAGE", role = "rdps", roleName = "Ranged DPS",
        icon = "Interface\\Icons\\Spell_Holy_MagicalSentry",
        col = CLASS_COLORS.MAGE,
    },
    surv = {
        key = "surv", short = "Surv", abbr = "Surv", fullName = "Survival Hunter",
        class = "HUNTER", role = "rdps", roleName = "Ranged DPS",
        icon = "Interface\\Icons\\Ability_Hunter_SwiftStrike",
        col = CLASS_COLORS.HUNTER,
    },
}

local SPEC_GROUPS = {
    { key = "tank", label = "TANKS", color = { r = 0.95, g = 0.35, b = 0.35 }, specs = { "bdk", "ppala", "pwar", "bear" } },
    { key = "heal", label = "HEALERS", color = { r = 0.20, g = 0.85, b = 0.45 }, specs = { "hpala", "rsham", "disco", "rdudu", "holy" } },
    { key = "mdps", label = "MELEE DPS", color = { r = 1.00, g = 0.65, b = 0.15 }, specs = { "uhdk", "ret", "fury", "combat", "enha", "fdk", "assa", "feral", "arms" } },
    { key = "rdps", label = "RANGED DPS", color = { r = 0.00, g = 0.80, b = 0.95 }, specs = { "fmage", "boomy", "demo", "affli", "spriest", "mm", "ele", "destro", "arcane", "surv" } },
}

-- ============================================================
-- ROLES STRING BUILDER HELPER
-- Formats active selections using standard Warmane abbreviations
-- ============================================================
local function BuildRolesFromDB(ad)
    if not ad then return "LF All" end
    local rc = ad.roleCounts or {}
    local specs = ad.selectedSpecs or {}

    local function GetActiveSpecs(catSpecs)
        local list = {}
        for _, s in ipairs(catSpecs) do
            if specs[s] then
                local def = SPEC_INFO[s]
                local label = (def and (def.abbr or def.short)) or s
                table.insert(list, label)
            end
        end
        return list
    end

    local activeTanks = GetActiveSpecs(SPEC_GROUPS[1].specs)
    local activeHeals = GetActiveSpecs(SPEC_GROUPS[2].specs)
    local activeMDPS  = GetActiveSpecs(SPEC_GROUPS[3].specs)
    local activeRDPS  = GetActiveSpecs(SPEC_GROUPS[4].specs)

    local tCount = tonumber(rc.tank) or 0
    local hCount = tonumber(rc.heal) or 0
    local mCount = tonumber(rc.mdps) or 0
    local rCount = tonumber(rc.rdps) or 0

    local parts = {}

    -- Tanks
    if tCount > 0 then
        local label = (tCount == 1) and "Tank" or "Tanks"
        if #activeTanks > 0 then
            table.insert(parts, string.format("%d %s (%s)", tCount, label, table.concat(activeTanks, "/")))
        else
            table.insert(parts, string.format("%d %s", tCount, label))
        end
    elseif #activeTanks > 0 then
        table.insert(parts, table.concat(activeTanks, "/"))
    end

    -- Heals
    if hCount > 0 then
        local label = (hCount == 1) and "Heal" or "Heals"
        if #activeHeals > 0 then
            table.insert(parts, string.format("%d %s (%s)", hCount, label, table.concat(activeHeals, "/")))
        else
            table.insert(parts, string.format("%d %s", hCount, label))
        end
    elseif #activeHeals > 0 then
        table.insert(parts, table.concat(activeHeals, "/"))
    end

    -- Melee DPS
    if mCount > 0 then
        if #activeMDPS > 0 then
            table.insert(parts, string.format("%d MDPS (%s)", mCount, table.concat(activeMDPS, "/")))
        else
            table.insert(parts, string.format("%d MDPS", mCount))
        end
    elseif #activeMDPS > 0 then
        table.insert(parts, table.concat(activeMDPS, "/"))
    end

    -- Ranged DPS
    if rCount > 0 then
        if #activeRDPS > 0 then
            table.insert(parts, string.format("%d RDPS (%s)", rCount, table.concat(activeRDPS, "/")))
        else
            table.insert(parts, string.format("%d RDPS", rCount))
        end
    elseif #activeRDPS > 0 then
        table.insert(parts, table.concat(activeRDPS, "/"))
    end

    if #parts > 0 then
        return "LF " .. table.concat(parts, ", ")
    else
        return "LF All"
    end
end

-- ============================================================
-- DB HELPER
-- ============================================================
local function GetAdDB()
    if not InspectorDB then InspectorDB = {} end
    if not InspectorDB.ad then
        InspectorDB.ad = {
            presetIndex    = 1,
            raidName       = "ICC 25 Normal",
            maxSize        = 25,
            minGS          = "5.5k+",
            roles          = "LF 1 Tank (BDK/Prot Pala), 2 Heals (Hpal/Rsham/Disc), 4 RDPS (Fire/Boomie)",
            reserveType    = "B+O+P",
            reserves       = { boe = false, sfs = false, primo = false, bop = true },
            customRes      = "",
            expReq         = "",
            requireDiscord = true,
            useCustomText  = false,
            customMessage  = "",
            sendYell       = true,
            sendGlobal     = true,
            globalChannel  = "global",
            sendTrade      = false,
            interval       = 60,
            autoStopOnFull = true,
            includeRoster  = true,
            roleCounts     = { tank = 1, heal = 2, mdps = 0, rdps = 4 },
            selectedSpecs  = { bdk = true, ppala = true, hpala = true, rsham = true, disco = true, fmage = true, boomy = true },
        }
    end
    if not InspectorDB.ad.reserves then
        InspectorDB.ad.reserves = { boe = false, sfs = false, primo = false, bop = true }
    end
    if not InspectorDB.ad.roleCounts then
        InspectorDB.ad.roleCounts = { tank = 0, heal = 0, mdps = 0, rdps = 0 }
    end
    if not InspectorDB.ad.selectedSpecs then
        InspectorDB.ad.selectedSpecs = {}
    end

    -- Auto-upgrade stale/unformatted roles string if it uses legacy raw spec keys
    if InspectorDB.ad.roles and (
        InspectorDB.ad.roles:find("%(bdk/") or
        InspectorDB.ad.roles:find("/disco") or
        InspectorDB.ad.roles:find("/rdudu") or
        InspectorDB.ad.roles:find("/fmage") or
        InspectorDB.ad.roles:find("/boomy") or
        InspectorDB.ad.roles:find("/spriest") or
        InspectorDB.ad.roles:find("/uhdk") or
        InspectorDB.ad.roles:find("/fdk")
    ) then
        InspectorDB.ad.roles = BuildRolesFromDB(InspectorDB.ad)
    end

    return InspectorDB.ad
end

-- ============================================================
-- ROLES STRING BUILDER (GLOBAL EXPORT)
-- ============================================================
function Inspector_BuildRolesString()
    local ad = GetAdDB()
    return BuildRolesFromDB(ad)
end

-- ============================================================
-- SPEC BUTTON FACTORY
-- ============================================================
local function CreateSpecTile(parent, specDef, x, y, w, h)
    local spKey = specDef.key
    local btn = CreateFrame("Button", "InspectorSpecTile_" .. spKey, parent)
    btn:SetSize(w, h)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    btn:EnableMouse(true)
    btn:RegisterForClicks("AnyUp")

    btn:SetBackdrop({
        bgFile   = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = true, tileSize = 8, edgeSize = 1,
        insets = { left = 0, right = 0, top = 0, bottom = 0 },
    })

    -- Spec Spell Icon
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(18, 18)
    icon:SetPoint("LEFT", btn, "LEFT", 2, 0)
    icon:SetTexture(specDef.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icon = icon

    -- Spec Name
    local fs = Inspector_UI_MakeText(btn, nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", icon, "RIGHT", 3, 0)
    fs:SetPoint("RIGHT", btn, "RIGHT", -2, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(specDef.short)
    btn.fs = fs

    btn.specKey = spKey
    btn.specDef = specDef

    -- Hover Tooltip
    btn:SetScript("OnEnter", function(self)
        local ad = GetAdDB()
        local isSel = ad.selectedSpecs and ad.selectedSpecs[self.specKey]
        if isSel then
            self:SetBackdropBorderColor(UC(C.PURPLE))
        else
            self:SetBackdropBorderColor(UC(C.ACCENT_DIM))
        end

        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(self.specDef.fullName, self.specDef.col.r, self.specDef.col.g, self.specDef.col.b)
        GameTooltip:AddLine("Role: " .. self.specDef.roleName .. "  |  Abbr: |cffffffff" .. (self.specDef.abbr or self.specDef.short) .. "|r", 0.85, 0.85, 0.85)

        if isSel then
            GameTooltip:AddLine("Status: |cff70d09eRecruiting (Selected)|r", 1, 1, 1)
        else
            GameTooltip:AddLine("Status: |cff9690a3Not Selected|r", 1, 1, 1)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click to toggle this spec in the announcement.", UC(C.PURPLE))
        GameTooltip:Show()
    end)

    btn:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        local ad = GetAdDB()
        local isSel = ad.selectedSpecs and ad.selectedSpecs[self.specKey]
        if isSel then
            self:SetBackdropBorderColor(UC(C.PURPLE))
        else
            self:SetBackdropBorderColor(UC(C.BORDER_BASE))
        end
    end)

    btn:SetScript("OnClick", function(self)
        local ad = GetAdDB()
        ad.selectedSpecs[self.specKey] = not ad.selectedSpecs[self.specKey]
        ad.roles = Inspector_BuildRolesString()
        ad.useCustomText = false
        Inspector_Advertiser_UpdateUI()
    end)

    specBtns[spKey] = btn
    return btn
end

-- ============================================================
-- MAIN MODULE BUILDER
-- ============================================================
function Inspector_Advertiser_Build(parent)
    local W = Inspector_UI.CONTENT_W or 875
    local H = Inspector_UI.CONTENT_H or 554

    local root = CreateFrame("Frame", "InspectorModuleAdvertiser", parent)
    root:SetSize(W, H)
    root:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    moduleRoot = root

    -- ========================================================
    -- 1. TOP PRESET & QUICK-ACTION STRIP (y = -8, h = 28)
    -- ========================================================
    local pstCard = Inspector_UI_MakeCard(root, {
        name = "InspectorAdPresetStrip",
        x = 10, y = -8, w = W - 20, h = 36,
        bgColor = C.BG_CARD,
    })

    local pstLbl = Inspector_UI_MakeText(pstCard, nil, "OVERLAY", "GameFontNormalSmall")
    pstLbl:SetPoint("LEFT", pstCard, "LEFT", 10, 0)
    pstLbl:SetTextColor(UC(C.TEXT_SEC))
    pstLbl:SetText("PRESETS:")

    local presets = {
        { label = "ICC 25N",  idx = 1 },
        { label = "ICC 25HC", idx = 2 },
        { label = "ICC 10",   idx = 3 },
        { label = "ToC 25",   idx = 4 },
        { label = "VoA 25",   idx = 5 },
        { label = "Daily HC", idx = 6 },
    }

    local pX = 72
    local pW = 82
    for _, pdef in ipairs(presets) do
        local pb = Inspector_UI_MakeButton(pstCard, {
            name    = "InspectorPresetBtn_" .. pdef.idx,
            text    = pdef.label,
            x       = pX, y = -5, w = pW, h = 26,
            onClick = function()
                if Inspector_ApplyAdPreset then Inspector_ApplyAdPreset(pdef.idx) end
                Inspector_Advertiser_UpdateUI()
            end,
            tooltip = { pdef.label, "Load pre-configured recruitment template." },
        })
        presetBtns[pdef.idx] = pb
        pX = pX + pW + 5
    end

    -- Quick Strip Actions (LF All & Clear Specs)
    local lfAllBtn = Inspector_UI_MakeButton(pstCard, {
        name    = "InspectorAdQuickLFAll",
        text    = "LF All",
        x       = W - 20 - 160, y = -5, w = 74, h = 26,
        tooltip = { "Looking For All", "Sets role requirement to 'LF All' without spec limits." },
        onClick = function()
            local ad = GetAdDB()
            ad.roles = "LF All"
            ad.useCustomText = false
            Inspector_Advertiser_UpdateUI()
        end,
    })

    local rstBtn = Inspector_UI_MakeButton(pstCard, {
        name    = "InspectorAdQuickReset",
        text    = "Clear Specs",
        x       = W - 20 - 82, y = -5, w = 78, h = 26,
        tooltip = { "Clear Specs & Counts", "Resets all spec selections and role counts to zero." },
        onClick = function()
            local ad = GetAdDB()
            ad.roleCounts = { tank = 0, heal = 0, mdps = 0, rdps = 0 }
            ad.selectedSpecs = {}
            ad.roles = "LF All"
            ad.useCustomText = false
            Inspector_Advertiser_UpdateUI()
        end,
    })

    -- ========================================================
    -- COLUMN LAYOUT
    -- Left col: 356px, Right col: 488px (Total width 855px)
    -- ========================================================
    local COL_Y = -52
    local LEFT_W = 356
    local RIGHT_W = 488

    -- ========================================================
    -- LEFT COLUMN 1: RAID & RUN DETAILS (h = 154)
    -- ========================================================
    local cardRaid = Inspector_UI_MakeCard(root, {
        name = "InspectorAdCardRaid",
        x = 10, y = COL_Y, w = LEFT_W, h = 154,
        accentLeft = true,
    })
    cardRaid.accentLine:Show()
    Inspector_UI_MakeSectionHeader(root, { x = 18, y = COL_Y - 8, label = "Raid & Run Details" })

    -- Raid Name
    local rnLbl = Inspector_UI_MakeText(cardRaid, nil, "OVERLAY", "GameFontNormalSmall")
    rnLbl:SetPoint("TOPLEFT", cardRaid, "TOPLEFT", 12, -26)
    rnLbl:SetTextColor(UC(C.TEXT_SEC)); rnLbl:SetText("Raid Name:")

    local rnEB = Inspector_UI_MakeEditBox(cardRaid, {
        name = "InspectorAdRaidName",
        x = 12, y = -42, w = LEFT_W - 24, h = 20,
        onChanged = function(self)
            local ad = GetAdDB()
            ad.raidName = self:GetText()
            ad.useCustomText = false
            ad.customMessage = ""
            Inspector_Advertiser_UpdatePreview(true)
        end,
    })
    root.rnEB = rnEB

    -- Min GS
    local gsLbl = Inspector_UI_MakeText(cardRaid, nil, "OVERLAY", "GameFontNormalSmall")
    gsLbl:SetPoint("TOPLEFT", cardRaid, "TOPLEFT", 12, -68)
    gsLbl:SetTextColor(UC(C.TEXT_SEC)); gsLbl:SetText("Min GS:")

    local minGSEB = Inspector_UI_MakeEditBox(cardRaid, {
        name = "InspectorAdMinGS",
        x = 12, y = -84, w = 95, h = 20,
        onChanged = function(self)
            local ad = GetAdDB()
            ad.minGS = self:GetText()
            ad.useCustomText = false
            ad.customMessage = ""
            Inspector_Advertiser_UpdatePreview(true)
        end,
    })
    root.minGSEB = minGSEB

    -- Max Size (25, 10, 5)
    local szLbl = Inspector_UI_MakeText(cardRaid, nil, "OVERLAY", "GameFontNormalSmall")
    szLbl:SetPoint("TOPLEFT", cardRaid, "TOPLEFT", 136, -68)
    szLbl:SetTextColor(UC(C.TEXT_SEC)); szLbl:SetText("Group Max Size:")

    for idx, sz in ipairs({ 25, 10, 5 }) do
        local sb = CreateFrame("Button", "InspectorAdSize_" .. sz, cardRaid)
        sb:SetSize(40, 20)
        sb:SetPoint("TOPLEFT", cardRaid, "TOPLEFT", 136 + (idx - 1) * 44, -84)
        sb:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            tile = true, tileSize = 8, edgeSize = 1,
            insets = { left = 0, right = 0, top = 0, bottom = 0 },
        })
        local sbfs = Inspector_UI_MakeText(sb, nil, "OVERLAY", "GameFontNormalSmall")
        sbfs:SetPoint("CENTER", sb, "CENTER", 0, 0)
        sbfs:SetText(tostring(sz))
        sb.fs = sbfs
        sb.sizeNum = sz

        sb:SetScript("OnClick", function()
            local ad = GetAdDB()
            ad.maxSize = sz
            Inspector_Advertiser_UpdateSizeBtns(sz)
            Inspector_Advertiser_UpdatePreview(true)
        end)
        sizeBtns[sz] = sb
    end

    -- Tactics & Achiev Note
    local expLbl = Inspector_UI_MakeText(cardRaid, nil, "OVERLAY", "GameFontNormalSmall")
    expLbl:SetPoint("TOPLEFT", cardRaid, "TOPLEFT", 12, -110)
    expLbl:SetTextColor(UC(C.TEXT_SEC)); expLbl:SetText("Tactics / Requirements Note:")

    local expEB = Inspector_UI_MakeEditBox(cardRaid, {
        name = "InspectorAdExpReq",
        x = 12, y = -126, w = LEFT_W - 24, h = 20,
        onChanged = function(self)
            local ad = GetAdDB()
            ad.expReq = self:GetText()
            ad.useCustomText = false
            ad.customMessage = ""
            Inspector_Advertiser_UpdatePreview(true)
        end,
    })
    root.expEB = expEB

    -- ========================================================
    -- LEFT COLUMN 2: LOOT RESERVES & DISCORD (h = 138)
    -- ========================================================
    local cardRes = Inspector_UI_MakeCard(root, {
        name = "InspectorAdCardReserves",
        x = 10, y = COL_Y - 154 - 8, w = LEFT_W, h = 138,
        accentLeft = true,
    })
    cardRes.accentLine:Show()
    Inspector_UI_MakeSectionHeader(root, { x = 18, y = COL_Y - 154 - 16, label = "Loot Reserves & Discord" })

    -- Reserve Pills (B+O+P, BoE, SFS, Primo)
    local resPills = {
        { key = "bop",   label = "B+O+P", tip = "BoE, Orbs, Patterns reserved" },
        { key = "boe",   label = "BoE",   tip = "Bind-on-Equip drops reserved" },
        { key = "sfs",   label = "SFS",   tip = "Shadowfrost Shards reserved" },
        { key = "primo", label = "Primo", tip = "Primordial Saronites reserved" },
    }

    local pillW = math.floor((LEFT_W - 24 - 3 * 6) / 4)
    for rIdx, rp in ipairs(resPills) do
        local pillBtn = CreateFrame("Button", "InspectorAdPill_" .. rp.key, cardRes)
        pillBtn:SetSize(pillW, 22)
        pillBtn:SetPoint("TOPLEFT", cardRes, "TOPLEFT", 12 + (rIdx - 1) * (pillW + 6), -26)
        pillBtn:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            tile = true, tileSize = 8, edgeSize = 1,
            insets = { left = 0, right = 0, top = 0, bottom = 0 },
        })

        local fs = Inspector_UI_MakeText(pillBtn, nil, "OVERLAY", "GameFontHighlightSmall")
        fs:SetPoint("CENTER", pillBtn, "CENTER", 0, 0)
        fs:SetText(rp.label)
        pillBtn.fs = fs
        pillBtn.key = rp.key

        pillBtn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(rp.label .. " Reserve", 1, 0.82, 0)
            GameTooltip:AddLine(rp.tip, 0.85, 0.85, 0.85)
            GameTooltip:AddLine("Click to toggle in announcement.", 0.7, 0.9, 1.0)
            GameTooltip:Show()
        end)
        pillBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

        pillBtn:SetScript("OnClick", function(self)
            local ad = GetAdDB()
            ad.reserves[self.key] = not ad.reserves[self.key]
            ad.useCustomText = false
            Inspector_Advertiser_UpdateUI()
        end)

        resPillBtns[rp.key] = pillBtn
    end

    -- Custom Reserve & Clear
    local custLbl = Inspector_UI_MakeText(cardRes, nil, "OVERLAY", "GameFontNormalSmall")
    custLbl:SetPoint("TOPLEFT", cardRes, "TOPLEFT", 12, -56)
    custLbl:SetTextColor(UC(C.TEXT_SEC)); custLbl:SetText("Custom:")

    local custEB = Inspector_UI_MakeEditBox(cardRes, {
        name = "InspectorAdCustomRes",
        x = 64, y = -54, w = LEFT_W - 24 - 124, h = 20,
        onChanged = function(self)
            local ad = GetAdDB()
            ad.customRes = self:GetText()
            ad.useCustomText = false
            Inspector_Advertiser_UpdatePreview()
        end,
    })
    root.custEB = custEB

    local clrResBtn = Inspector_UI_MakeButton(cardRes, {
        name    = "InspectorAdClearRes",
        text    = "Clear All",
        x       = LEFT_W - 12 - 58, y = -54, w = 58, h = 20,
        tooltip = { "Clear Reserves", "Disables all loot reserves." },
        onClick = function()
            local ad = GetAdDB()
            ad.reserves = { boe = false, sfs = false, primo = false, bop = false }
            ad.customRes = ""
            if root.custEB then root.custEB:SetText("") end
            ad.useCustomText = false
            Inspector_Advertiser_UpdateUI()
        end,
    })

    -- Discord Required Checkbox
    local discCB = Inspector_UI_MakeCheckBox(cardRes, {
        name    = "InspectorAdDiscordCB",
        label   = "Discord Required",
        x       = 12, y = -80,
        onChanged = function(_, checked)
            local ad = GetAdDB()
            ad.requireDiscord = checked
            ad.useCustomText = false
            Inspector_Advertiser_UpdatePreview()
        end,
    })
    root.discCB = discCB

    -- Active Reserves Summary Line
    local actResFS = Inspector_UI_MakeText(cardRes, nil, "OVERLAY", "GameFontHighlightSmall")
    actResFS:SetPoint("TOPLEFT", cardRes, "TOPLEFT", 12, -108)
    actResFS:SetWidth(LEFT_W - 24); actResFS:SetJustifyH("LEFT")
    actResFS:SetTextColor(UC(C.ACCENT))
    actResFS:SetText("Active Reserves: None")
    root.actResFS = actResFS

    -- ========================================================
    -- LEFT COLUMN 3: CHANNELS & DISPATCH (h = 202)
    -- ========================================================
    local cardChan = Inspector_UI_MakeCard(root, {
        name = "InspectorAdCardChannels",
        x = 10, y = COL_Y - 154 - 8 - 138 - 8, w = LEFT_W, h = 248,
        accentLeft = true,
    })
    cardChan.accentLine:Show()
    Inspector_UI_MakeSectionHeader(root, { x = 18, y = COL_Y - 154 - 8 - 138 - 16, label = "Channels & Dispatch" })

    -- Row 1: Channels Checkboxes (/yell, /trade, /global)
    local ad = GetAdDB()
    local yellCB = Inspector_UI_MakeCheckBox(cardChan, {
        name       = "InspectorAdChan_Yell",
        label      = "/yell",
        x          = 12, y = -24,
        labelWidth = 46,
        dbTable    = ad, dbKey = "sendYell",
        onChanged  = function(_, checked)
            local a = GetAdDB()
            a.sendYell = checked
            Inspector_Advertiser_UpdatePreview()
        end,
    })

    local tradeCB = Inspector_UI_MakeCheckBox(cardChan, {
        name       = "InspectorAdChan_Trade",
        label      = "/trade",
        x          = 92, y = -24,
        labelWidth = 52,
        dbTable    = ad, dbKey = "sendTrade",
        onChanged  = function(_, checked)
            local a = GetAdDB()
            a.sendTrade = checked
            Inspector_Advertiser_UpdatePreview()
        end,
    })

    local globalCB = Inspector_UI_MakeCheckBox(cardChan, {
        name       = "InspectorAdChan_Global",
        label      = "/global",
        x          = 176, y = -24,
        labelWidth = 58,
        dbTable    = ad, dbKey = "sendGlobal",
        onChanged  = function(_, checked)
            local a = GetAdDB()
            a.sendGlobal = checked
            Inspector_Advertiser_UpdatePreview()
        end,
    })
    root.chanCBs = { sendYell = yellCB, sendTrade = tradeCB, sendGlobal = globalCB }

    -- Row 2: Live Roster Count Checkbox
    local lrCB = Inspector_UI_MakeCheckBox(cardChan, {
        name = "InspectorAdLiveRosterCB",
        label = "Include Live Roster Count (e.g. 18/25)",
        x = 12, y = -56,
        onChanged = function(_, checked)
            local ad = GetAdDB()
            ad.includeRoster = checked
            ad.useCustomText = false
            Inspector_Advertiser_UpdatePreview()
        end,
    })
    root.lrCB = lrCB

    -- Row 3: Auto-Stop on Full Checkbox
    local asCB = Inspector_UI_MakeCheckBox(cardChan, {
        name = "InspectorAdAutoStopCB",
        label = "Auto-Stop Advertising When Group Is Full",
        x = 12, y = -84,
        onChanged = function(_, checked)
            local ad = GetAdDB()
            ad.autoStopOnFull = checked
        end,
    })
    root.asCB = asCB

    -- Row 4: Interval Stepper & Countdown
    local intLbl = Inspector_UI_MakeText(cardChan, nil, "OVERLAY", "GameFontNormalSmall")
    intLbl:SetPoint("TOPLEFT", cardChan, "TOPLEFT", 12, -116)
    intLbl:SetTextColor(UC(C.TEXT_SEC)); intLbl:SetText("Interval:")

    local intEB = Inspector_UI_MakeEditBox(cardChan, {
        name = "InspectorAdIntervalEB",
        x = 64, y = -114, w = 42, h = 20,
        onChanged = function(self)
            local ad = GetAdDB()
            ad.interval = math.max(30, tonumber(self:GetText()) or 60)
        end,
    })
    root.intEB = intEB

    local intSuffix = Inspector_UI_MakeText(cardChan, nil, "OVERLAY", "GameFontHighlightSmall")
    intSuffix:SetPoint("LEFT", intEB, "RIGHT", 6, 0)
    intSuffix:SetTextColor(UC(C.TEXT_MUTED)); intSuffix:SetText("sec (min 30s)")

    local countdownFS = Inspector_UI_MakeText(cardChan, nil, "OVERLAY", "GameFontNormalSmall")
    countdownFS:SetPoint("TOPRIGHT", cardChan, "TOPRIGHT", -12, -116)
    countdownFS:SetTextColor(UC(C.ACCENT)); countdownFS:SetText("")
    root.countdownFS = countdownFS

    -- Divider before action buttons
    Inspector_UI_MakeDivider(cardChan, { x = 12, y = -144, rightPad = 12 })

    -- Row 6: Dispatch Buttons (Broadcast Now & Start Auto)
    local btnW = math.floor((LEFT_W - 24 - 8) / 2)

    local bcastBtn = Inspector_UI_MakeButton(cardChan, {
        name    = "InspectorAdBroadcastNowBtn",
        variant = "primary",
        text    = "Broadcast Now",
        x       = 12, y = -158, w = btnW, h = 28,
        tooltip = { "Broadcast Now", "Immediately sends announcement to all active channels." },
        onClick = function()
            if Inspector_BroadcastNow then
                Inspector_BroadcastNow()
                Inspector_Advertiser_UpdatePreview()
            end
        end,
    })
    root.bcastBtn = bcastBtn

    local autoBtn = Inspector_UI_MakeButton(cardChan, {
        name    = "InspectorAdStartAutoBtn",
        text    = "Start Auto",
        x       = 12 + btnW + 8, y = -158, w = btnW, h = 28,
        tooltip = { "Auto Broadcast Loop", "Periodically broadcasts announcement at specified interval." },
        onClick = function()
            local running = Inspector_IsAdvertising and Inspector_IsAdvertising()
            if running then
                if Inspector_StopAdTimer then Inspector_StopAdTimer() end
            else
                if Inspector_StartAdTimer then Inspector_StartAdTimer() end
            end
            Inspector_Advertiser_UpdateUI()
        end,
    })
    root.autoBtn = autoBtn

    local dispatchHint = Inspector_UI_MakeText(cardChan, nil, "OVERLAY", "GameFontHighlightSmall")
    dispatchHint:SetPoint("TOPLEFT", cardChan, "TOPLEFT", 12, -204)
    dispatchHint:SetWidth(LEFT_W - 24)
    dispatchHint:SetJustifyH("LEFT")
    dispatchHint:SetTextColor(UC(C.TEXT_SEC))
    dispatchHint:SetText("Only selected channels receive your announcement. Use Start Auto for timed recruitment messages.")

    -- ========================================================
    -- RIGHT COLUMN A: ROLES & SPEC ROSTER (h = 356)
    -- Self-contained role boxes: labels are INSIDE the box!
    -- ========================================================
    local cardSpecs = Inspector_UI_MakeCard(root, {
        name = "InspectorAdCardSpecs",
        x = 10 + LEFT_W + 10, y = COL_Y, w = RIGHT_W, h = 356,
        accentLeft = true,
    })
    cardSpecs.accentLine:Show()
    Inspector_UI_MakeSectionHeader(root, { x = 10 + LEFT_W + 18, y = COL_Y - 8, label = "Roles & Spec Roster" })

    -- Role Steppers Bar (Tank, Heal, MDPS, RDPS)
    -- Placed cleanly at y = -28. Inside each box: role title at top, [-][cnt][+] below.
    local roleBoxW = math.floor((RIGHT_W - 24 - 3 * 8) / 4)
    local roleSpinners = {}

    for idx, grp in ipairs(SPEC_GROUPS) do
        local rBoxX = 12 + (idx - 1) * (roleBoxW + 8)
        local rBox = CreateFrame("Frame", "InspectorAdRoleBox_" .. grp.key, cardSpecs)
        rBox:SetSize(roleBoxW, 34)
        rBox:SetPoint("TOPLEFT", cardSpecs, "TOPLEFT", rBoxX, -28)
        rBox:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            tile = true, tileSize = 8, edgeSize = 1,
            insets = { left = 0, right = 0, top = 0, bottom = 0 },
        })
        rBox:SetBackdropColor(UC(C.BG_INPUT))
        rBox:SetBackdropBorderColor(UC(C.BORDER_BASE))

        -- Role Title (INSIDE the box at top, zero interference with card header)
        local rLbl = Inspector_UI_MakeText(rBox, nil, "OVERLAY", "GameFontHighlightSmall")
        rLbl:SetPoint("TOP", rBox, "TOP", 0, -3)
        rLbl:SetTextColor(grp.color.r, grp.color.g, grp.color.b, 1)
        rLbl:SetText(grp.label)

        -- Minus button
        local mBtn = Inspector_UI_MakeButton(rBox, {
            name = "InspectorAdRole_" .. grp.key .. "_Minus",
            text = "-", x = 4, y = -14, w = 18, h = 16,
            onClick = function()
                local ad = GetAdDB()
                ad.roleCounts[grp.key] = math.max(0, (ad.roleCounts[grp.key] or 0) - 1)
                ad.roles = Inspector_BuildRolesString()
                ad.useCustomText = false
                Inspector_Advertiser_UpdateUI()
            end,
        })

        -- Centered Count
        local cntFS = Inspector_UI_MakeText(rBox, nil, "OVERLAY", "GameFontNormal")
        cntFS:SetPoint("CENTER", rBox, "CENTER", 0, -5)
        cntFS:SetTextColor(grp.color.r, grp.color.g, grp.color.b, 1)
        cntFS:SetText("0")
        roleSpinners[grp.key] = cntFS

        -- Plus button
        local pBtn = Inspector_UI_MakeButton(rBox, {
            name = "InspectorAdRole_" .. grp.key .. "_Plus",
            text = "+", x = roleBoxW - 22, y = -14, w = 18, h = 16,
            onClick = function()
                local ad = GetAdDB()
                ad.roleCounts[grp.key] = (ad.roleCounts[grp.key] or 0) + 1
                ad.roles = Inspector_BuildRolesString()
                ad.useCustomText = false
                Inspector_Advertiser_UpdateUI()
            end,
        })
    end
    root.roleSpinners = roleSpinners

    -- Divider below role counters
    Inspector_UI_MakeDivider(cardSpecs, { x = 12, y = -66, rightPad = 12 })

    -- Spec Categories with Icons & Quick Bulk Toggles
    -- 5 tiles per row @ 90px width with 4px gap = 466px. Fits inside 488px card cleanly!
    local curY = 72
    local tileW = 90
    local tileH = 26
    local tileGap = 4

    for _, grp in ipairs(SPEC_GROUPS) do
        -- Category Header + (+ All / - None)
        local catFS = Inspector_UI_MakeText(cardSpecs, nil, "OVERLAY", "GameFontHighlightSmall")
        catFS:SetPoint("TOPLEFT", cardSpecs, "TOPLEFT", 12, -curY)
        catFS:SetTextColor(grp.color.r, grp.color.g, grp.color.b, 1)
        catFS:SetText(string.format("%s (%d)", grp.label, #grp.specs))

        local allBtn = Inspector_UI_MakeButton(cardSpecs, {
            name = "InspectorAdGrpAll_" .. grp.key,
            text = "+ All",
            x = 125, y = -curY + 2, w = 42, h = 16,
            tooltip = { "Select All " .. grp.label, "Marks all " .. grp.label .. " specs as desired." },
            onClick = function()
                local ad = GetAdDB()
                for _, sk in ipairs(grp.specs) do
                    ad.selectedSpecs[sk] = true
                end
                ad.roles = Inspector_BuildRolesString()
                ad.useCustomText = false
                Inspector_Advertiser_UpdateUI()
            end,
        })

        local noneBtn = Inspector_UI_MakeButton(cardSpecs, {
            name = "InspectorAdGrpNone_" .. grp.key,
            text = "- None",
            x = 171, y = -curY + 2, w = 46, h = 16,
            tooltip = { "Clear " .. grp.label, "Unchecks all " .. grp.label .. " specs." },
            onClick = function()
                local ad = GetAdDB()
                for _, sk in ipairs(grp.specs) do
                    ad.selectedSpecs[sk] = nil
                end
                ad.roles = Inspector_BuildRolesString()
                ad.useCustomText = false
                Inspector_Advertiser_UpdateUI()
            end,
        })

        curY = curY + 18

        -- Badges layout (5 per row)
        local rowCount = 0
        local colCount = 0

        for _, spKey in ipairs(grp.specs) do
            local sDef = SPEC_INFO[spKey]
            if sDef then
                local bX = 12 + colCount * (tileW + tileGap)
                local bY = -(curY + rowCount * (tileH + tileGap))
                CreateSpecTile(cardSpecs, sDef, bX, bY, tileW, tileH)

                colCount = colCount + 1
                if colCount >= 5 then
                    colCount = 0
                    rowCount = rowCount + 1
                end
            end
        end

        local totalRows = (colCount > 0) and (rowCount + 1) or rowCount
        curY = curY + totalRows * (tileH + tileGap) + 4
    end

    -- ========================================================
    -- RIGHT COLUMN B: LIVE PREVIEW & DIRECT OVERRIDE (h = 146)
    -- ========================================================
    local cardPrev = Inspector_UI_MakeCard(root, {
        name = "InspectorAdCardPreview",
        x = 10 + LEFT_W + 10, y = COL_Y - 356 - 8, w = RIGHT_W, h = 192,
        accentLeft = true,
    })
    cardPrev.accentLine:Show()
    Inspector_UI_MakeSectionHeader(root, { x = 10 + LEFT_W + 18, y = COL_Y - 356 - 16, label = "Live Announcement Preview" })

    -- Revert / Reset to Auto button on top-right of preview card
    local revBtn = Inspector_UI_MakeButton(cardPrev, {
        name = "InspectorAdRevertBtn",
        text = "Reset to Auto",
        x = RIGHT_W - 12 - 96, y = -6, w = 96, h = 18,
        tooltip = { "Reset to Auto", "Discards custom manual text and re-links to generated roles and specs." },
        onClick = function()
            local ad = GetAdDB()
            ad.useCustomText = false
            ad.customMessage = ""
            if pvEB then pvEB:ClearFocus() end
            Inspector_Advertiser_UpdateUI()
        end,
    })

    -- Large Multiline Preview Box
    local pvContainer, pvEB = Inspector_UI_MakeScrollEditBox(cardPrev, {
        name = "InspectorAdLivePreviewEB",
        x = 12, y = -28, w = RIGHT_W - 24, h = 112,
        onChanged = function(self, isUserInput)
            if self.isSettingText then return end
            local txt = self:GetText()
            local ad = GetAdDB()
            if isUserInput and self:HasFocus() then
                ad.useCustomText = true
                ad.customMessage = txt
            end
        end,
    })
    root.pvContainer = pvContainer
    root.pvEB        = pvEB

    -- Bottom status line (Pure ASCII: no unsupported UTF-8 bullets)
    local pvStatus = Inspector_UI_MakeText(cardPrev, nil, "OVERLAY", "GameFontNormalSmall")
    pvStatus:SetPoint("TOPLEFT", cardPrev, "TOPLEFT", 12, -160)
    pvStatus:SetWidth(RIGHT_W - 24 - 210); pvStatus:SetJustifyH("LEFT")
    pvStatus:SetTextColor(UC(C.TEXT_MUTED))
    pvStatus:SetText("Status: [Idle]  |  Group: 1/25 (Solo)")
    root.pvStatus = pvStatus

    -- Copy & Jump-to-Inspector buttons
    local copyBtn = Inspector_UI_MakeButton(cardPrev, {
        name    = "InspectorAdCopyBtn",
        text    = "Copy Text",
        x       = RIGHT_W - 12 - 200, y = -156, w = 96, h = 26,
        tooltip = { "Copy Text", "Selects the preview text. Press Ctrl+C to copy to clipboard." },
        onClick = function()
            if pvEB:GetText() and pvEB:GetText() ~= "" then
                pvEB:SetFocus()
                pvEB:HighlightText()
            end
        end,
    })

    local toInsBtn = Inspector_UI_MakeButton(cardPrev, {
        name    = "InspectorAdToInspectorBtn",
        text    = "Open Inspector",
        x       = RIGHT_W - 12 - 96, y = -156, w = 96, h = 26,
        tooltip = { "Open Inspector", "Switches to Player Inspector view." },
        onClick = function()
            if Inspector_Shell_ActivateModule then
                Inspector_Shell_ActivateModule("inspector")
            end
        end,
    })

    -- OnShow Hook
    root:SetScript("OnShow", function()
        Inspector_Advertiser_UpdateUI()
    end)

    Inspector_Advertiser_UpdateUI()
    return root
end

-- ============================================================
-- UPDATE SIZE BUTTONS HIGHLIGHT
-- Robust backdrop & border coloring compatible with ElvUI and default
-- ============================================================
function Inspector_Advertiser_UpdateSizeBtns(activeSize)
    local activeNum = tonumber(activeSize) or 25
    for sz, btn in pairs(sizeBtns) do
        local szNum = tonumber(sz)
        if szNum == activeNum then
            btn:SetBackdropColor(UC(C.BG_SELECTED))
            btn:SetBackdropBorderColor(UC(C.PURPLE))
            if btn.fs then btn.fs:SetTextColor(UC(C.TEXT_PRIMARY)) end
        else
            btn:SetBackdropColor(UC(C.BG_INPUT))
            btn:SetBackdropBorderColor(UC(C.BORDER_BASE))
            if btn.fs then btn.fs:SetTextColor(UC(C.TEXT_SEC)) end
        end
    end
end

-- ============================================================
-- MAIN UI SYNCHRONIZATION
-- ============================================================
function Inspector_Advertiser_UpdateUI()
    if not moduleRoot then return end
    local f  = moduleRoot
    local ad = GetAdDB()

    -- 1. Sync Text Inputs (only if not currently typing)
    if f.rnEB and not f.rnEB:HasFocus() then f.rnEB:SetText(ad.raidName or "") end
    if f.minGSEB and not f.minGSEB:HasFocus() then f.minGSEB:SetText(ad.minGS or "") end
    if f.expEB and not f.expEB:HasFocus() then f.expEB:SetText(ad.expReq or "") end
    if f.custEB and not f.custEB:HasFocus() then f.custEB:SetText(ad.customRes or "") end
    if f.intEB and not f.intEB:HasFocus() then f.intEB:SetText(tostring(ad.interval or 60)) end

    -- 2. Sync Checkboxes
    if f.discCB then f.discCB:SetChecked(ad.requireDiscord == true) end
    if f.lrCB then f.lrCB:SetChecked(ad.includeRoster ~= false) end
    if f.asCB then f.asCB:SetChecked(ad.autoStopOnFull ~= false) end
    if f.chanCBs then
        if f.chanCBs.sendYell then f.chanCBs.sendYell:SetChecked(ad.sendYell == true) end
        if f.chanCBs.sendTrade then f.chanCBs.sendTrade:SetChecked(ad.sendTrade == true) end
        if f.chanCBs.sendGlobal then f.chanCBs.sendGlobal:SetChecked(ad.sendGlobal == true) end
    end

    -- 3. Sync Size Buttons
    Inspector_Advertiser_UpdateSizeBtns(ad.maxSize or 25)

    -- 4. Sync Preset Buttons Highlight
    for idx, pb in pairs(presetBtns) do
        pb:SetSelected(ad.presetIndex == idx)
    end

    -- 5. Sync Role Stepper Counters
    if f.roleSpinners then
        local rc = ad.roleCounts or {}
        for roleKey, cntFS in pairs(f.roleSpinners) do
            local count = tonumber(rc[roleKey]) or 0
            if count > 0 then
                cntFS:SetText(tostring(count))
            else
                cntFS:SetText(Inspector_UI_MutedStr("0"))
            end
        end
    end

    -- 6. Purple selections retain the familiar class icons and class colors.
    local specs = ad.selectedSpecs or {}
    for spKey, sBtn in pairs(specBtns) do
        local isSel = specs[spKey]
        if isSel then
            sBtn:SetBackdropColor(UC(C.BG_SELECTED))
            sBtn:SetBackdropBorderColor(UC(C.PURPLE))
            if sBtn.icon then sBtn.icon:SetVertexColor(1, 1, 1, 1) end
            if sBtn.fs and sBtn.specDef then
                sBtn.fs:SetTextColor(sBtn.specDef.col.r, sBtn.specDef.col.g, sBtn.specDef.col.b, 1)
            end
        else
            sBtn:SetBackdropColor(UC(C.BG_INPUT))
            sBtn:SetBackdropBorderColor(UC(C.BORDER_BASE))
            if sBtn.icon then sBtn.icon:SetVertexColor(0.75, 0.75, 0.75, 0.85) end
            if sBtn.fs and sBtn.specDef then
                sBtn.fs:SetTextColor(UC(C.TEXT_SEC))
            end
        end
    end

    -- 7. Sync Reserve Pills Visuals
    local res = ad.reserves or {}
    for rKey, pill in pairs(resPillBtns) do
        if res[rKey] then
            pill:SetBackdropColor(UC(C.BG_SELECTED))
            pill:SetBackdropBorderColor(UC(C.PURPLE))
            if pill.fs then pill.fs:SetTextColor(UC(C.TEXT_PRIMARY)) end
        else
            pill:SetBackdropColor(UC(C.BG_INPUT))
            pill:SetBackdropBorderColor(UC(C.BORDER_BASE))
            if pill.fs then pill.fs:SetTextColor(UC(C.TEXT_SEC)) end
        end
    end

    -- 8. Active Reserves Summary String
    if f.actResFS then
        local parts = {}
        if res.bop   then table.insert(parts, "B+O+P") end
        if res.boe   then table.insert(parts, "BoE") end
        if res.sfs   then table.insert(parts, "SFS") end
        if res.primo then table.insert(parts, "Primo") end
        if ad.customRes and ad.customRes ~= "" then table.insert(parts, ad.customRes) end

        if #parts > 0 then
            f.actResFS:SetText(Inspector_UI_AccentStr("Active Reserves: ") .. table.concat(parts, " + "))
        else
            f.actResFS:SetText(Inspector_UI_MutedStr("Active Reserves: None"))
        end
    end

    -- 9. Auto-Broadcast Button State
    local running = Inspector_IsAdvertising and Inspector_IsAdvertising()
    if f.autoBtn then
        if running then
            f.autoBtn:SetText("Stop Auto")
            f.autoBtn:SetVariant("danger")
        else
            f.autoBtn:SetText("Start Auto")
            f.autoBtn:SetVariant("secondary")
        end
    end

    -- 10. Status and Roster Text (Pure ASCII: no unsupported UTF-8 bullets)
    if f.pvStatus then
        local cur, max, groupType = 1, ad.maxSize or 25, "Solo"
        if Inspector_GetGroupCounts then cur, max, groupType = Inspector_GetGroupCounts() end
        local stText = running and ("|cff70d09e[Broadcasting]|r") or ("|cff9690a3[Idle]|r")
        f.pvStatus:SetText(string.format("Status: %s  |  Roster: |cfff2f0f6%d|r/%d (%s)", stText, cur, max, groupType))
    end

    -- 11. Update Preview & Countdown
    Inspector_Advertiser_UpdatePreview(true)
    Inspector_Advertiser_UpdateCountdown()
end

-- ============================================================
-- UPDATE LIVE PREVIEW STRING
-- ============================================================
function Inspector_Advertiser_UpdatePreview(force)
    if not moduleRoot or not moduleRoot.pvEB then return end
    local ad = GetAdDB()
    local msg = ""

    if not force and ad.useCustomText and ad.customMessage and ad.customMessage ~= "" then
        msg = ad.customMessage
    elseif Inspector_FormatAdvertiserMessage then
        msg = Inspector_FormatAdvertiserMessage()
    end

    if force or not ad.useCustomText or not moduleRoot.pvEB:HasFocus() then
        if moduleRoot.pvEB.SetScrollText then
            moduleRoot.pvEB:SetScrollText(msg or "")
        else
            moduleRoot.pvEB.isSettingText = true
            moduleRoot.pvEB:SetText(msg or "")
            moduleRoot.pvEB:SetCursorPosition(0)
            moduleRoot.pvEB.isSettingText = false
        end
    end
end

-- ============================================================
-- UPDATE COUNTDOWN DISPLAY
-- ============================================================
function Inspector_Advertiser_UpdateCountdown()
    if not moduleRoot or not moduleRoot.countdownFS then return end
    local running = Inspector_IsAdvertising and Inspector_IsAdvertising()

    if running and Inspector_GetAdCountdown then
        local rem = Inspector_GetAdCountdown()
        if rem and rem > 0 then
            moduleRoot.countdownFS:SetText(string.format("Next in: %s", Inspector_UI_AccentStr(string.format("%ds", math.ceil(rem)))))
            return
        end
    end

    moduleRoot.countdownFS:SetText("")
end

-- ============================================================
-- GLOBAL COMPATIBILITY ALIASES
-- ============================================================
Inspector_UpdateAdvertiserUI        = Inspector_Advertiser_UpdateUI
Inspector_UpdateAdvertiserPreview   = Inspector_Advertiser_UpdatePreview
Inspector_UpdateAdvertiserCountdown = Inspector_Advertiser_UpdateCountdown
Inspector_BuildAdMessage            = Inspector_FormatAdvertiserMessage
Inspector_IsAdTimerRunning          = Inspector_IsAdvertising

-- ============================================================
-- MODULE REGISTRATION IN SHELL
-- ============================================================
Inspector_Shell_RegisterModule({
    key      = "advertiser",
    label    = "Raid Advertiser",
    icon     = "Interface\\Icons\\Ability_Warrior_BattleShout",
    onCreate = function(parent) return Inspector_Advertiser_Build(parent) end,
    onShow   = function() Inspector_Advertiser_UpdateUI() end,
    onHide   = function() end,
})
