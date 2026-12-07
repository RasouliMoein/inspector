-------------------------------------------------------------------------------
--                         Inspector_Audit.lua                               --
-- Enchants & Gems inspection, talent spec detection, and PvP stats.          --
-- WoW 3.3.5a compatible (Interface: 30300).                                 --
-------------------------------------------------------------------------------

local SOCKET_STAT_KEYS = {
    "EMPTY_SOCKET_RED",
    "EMPTY_SOCKET_YELLOW",
    "EMPTY_SOCKET_BLUE",
    "EMPTY_SOCKET_META",
    "EMPTY_SOCKET_PRISMATIC",
    "EMPTY_SOCKET_NO_COLOR",
}

local SOCKET_LABELS = {
    EMPTY_SOCKET_RED = "Red Socket",
    EMPTY_SOCKET_YELLOW = "Yellow Socket",
    EMPTY_SOCKET_BLUE = "Blue Socket",
    EMPTY_SOCKET_META = "Meta Socket",
    EMPTY_SOCKET_PRISMATIC = "Prismatic Socket",
    EMPTY_SOCKET_NO_COLOR = "Prismatic Socket",
}

-- Only an actual empty socket label counts. Socket bonuses, profession
-- requirements, and text added by other addons are not additional sockets.
local function EmptySocketType(text)
    text = (text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:match("^%s*(.-)%s*$")
    for _, key in ipairs(SOCKET_STAT_KEYS) do
        if text == (_G[key] or SOCKET_LABELS[key]) then return key end
    end
end

-- Hidden tooltip for extra enchant and socket scanning
local auditTip = CreateFrame("GameTooltip", "InspectorAuditTip", UIParent, "GameTooltipTemplate")
auditTip:SetOwner(WorldFrame, "ANCHOR_NONE")

local baseTip = CreateFrame("GameTooltip", "InspectorBaseTip", UIParent, "GameTooltipTemplate")
baseTip:SetOwner(WorldFrame, "ANCHOR_NONE")

-- ============================================================
-- AUDIT ENCHANT FOR ONE ITEM
-- Returns: isEnchantable, hasEnchant, missing, enchantText, enchantId
-- ============================================================
function Inspector_AuditEnchant(itemLink, slotId, equipLoc, playerClass, playerLevel)
    if not itemLink then
        return { isEnchantable = false, hasEnchant = false, missing = false, enchantText = "---", enchantId = 0 }
    end

    local isEnchantable = equipLoc and Inspector_EnchantableItemTypes[equipLoc] or false

    local isRangedWeapon = (equipLoc == "INVTYPE_RANGED" or equipLoc == "INVTYPE_RANGEDRIGHT")
    if isRangedWeapon then
        -- In WotLK 3.3.5a: Only Hunters enchant ranged weapons (Bows, Guns, Crossbows with Scopes).
        -- Warriors and Rogues equip them purely as stat sticks.
        isEnchantable = (playerClass == "HUNTER")
    end

    local parsed = Inspector_ParseItemLink(itemLink)
    local enchantId = parsed and parsed.enchantId or 0

    local hasEnchant = (enchantId > 0)
    local missing = (isEnchantable and not hasEnchant)

    local enchantText = ""
    if hasEnchant then
        enchantText = "Enchanted"
        auditTip:ClearLines()
        auditTip:SetHyperlink(itemLink)
        local numLines = auditTip:NumLines()

        local function cleanString(s)
            if not s then return "" end
            s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            if strtrim then return strtrim(s) end
            if string.trim then return string.trim(s) end
            return s:gsub("^%s*(.-)%s*$", "%1")
        end

        local localizedPrefix = nil
        if ENCHANTED_TOOLTIP_LINE then
            localizedPrefix = string.gsub(ENCHANTED_TOOLTIP_LINE, "%%s", "")
            localizedPrefix = cleanString(localizedPrefix)
        end

        local foundEnchant = nil

        -- Pass 1: Look for explicit "Enchanted: ..." / "Enchant: ..." prefix
        -- This is the most accurate check for standard permanent enchants.
        for i = 1, numLines do
            local left = _G["InspectorAuditTipTextLeft" .. i]
            if left then
                local text = left:GetText() or ""
                local r, g, b = left:GetTextColor()
                if r and g and b and r < 0.25 and g > 0.75 and b < 0.25 then
                    local clean = cleanString(text)
                    if clean ~= "" then
                        local isEnchantLine = false
                        if localizedPrefix and localizedPrefix ~= "" and string.sub(clean, 1, string.len(localizedPrefix)) == localizedPrefix then
                            clean = string.sub(clean, string.len(localizedPrefix) + 1)
                            isEnchantLine = true
                        elseif string.find(clean, "^[Ee]nchanted:%s*") then
                            clean = clean:gsub("^[Ee]nchanted:%s*", "")
                            isEnchantLine = true
                        elseif string.find(clean, "^[Ee]nchant:%s*") then
                            clean = clean:gsub("^[Ee]nchant:%s*", "")
                            isEnchantLine = true
                        end

                        if isEnchantLine then
                            clean = cleanString(clean)
                            if clean ~= "" then
                                foundEnchant = clean
                                break
                            end
                        end
                    end
                end
            end
        end

        -- Pass 2: Fallback for enchants without "Enchanted:" prefix
        -- (e.g. Death Knight Runeforging, Tailoring Embroideries, Engineering Tinkers)
        if not foundEnchant then
            for i = 3, numLines do
                local left = _G["InspectorAuditTipTextLeft" .. i]
                if left then
                    local text = left:GetText() or ""
                    local r, g, b = left:GetTextColor()
                    if r and g and b and r < 0.25 and g > 0.75 and b < 0.25 then
                        local clean = cleanString(text)
                        local isExcluded = (
                            clean == "" or
                            clean == "Heroic" or
                            clean == (ITEM_HEROIC or "Heroic") or
                            string.find(clean, "^[Hh]eroic") or
                            string.find(clean, "^%d+%s+[Aa]rmor") or            -- e.g. "4100 Armor", "2710 Armor"
                            string.find(clean, "^%d+%s+[Bb]lock") or            -- e.g. "450 Block"
                            string.find(clean, "^%d+%s*-%s*%d+%s+[Dd]amage") or -- e.g. "500 - 800 Damage"
                            string.find(clean, "^[Ss]peed%s+%d") or             -- e.g. "Speed 3.60"
                            string.find(clean, "^[Dd]urability") or             -- e.g. "Durability 165 / 165"
                            string.find(clean, "^[Rr]equires") or               -- e.g. "Requires Level 80"
                            string.find(clean, "^[Cc]lasses:") or
                            string.find(clean, "^[Rr]aces:") or
                            string.find(clean, "^[Ii]tem%s+[Ll]evel") or
                            string.find(clean, "^<.*>$") or                     -- e.g. "<Made by Player>"
                            string.find(clean, "^Binds") or                     -- e.g. "Binds when picked up"
                            string.find(clean, "^Unique") or                    -- e.g. "Unique-Equipped"
                            string.find(clean, "Socket") or                     -- "Red Socket", "Socket Bonus:"
                            string.find(clean, "^Set:") or
                            string.find(clean, "^Equip:") or
                            string.find(clean, "^Use:") or
                            string.find(clean, "^Chance on")
                        )

                        -- Check localized ARMOR string (e.g. Russian "4100 Броня", German "4100 Rüstung")
                        if not isExcluded and ARMOR and ARMOR ~= "" then
                            if string.find(clean, "^%d+%s+" .. ARMOR) then
                                isExcluded = true
                            end
                        end

                        if not isExcluded then
                            clean = clean:gsub("^[Ee]nchanted:%s*", ""):gsub("^[Ee]nchant:%s*", "")
                            clean = cleanString(clean)
                            if clean ~= "" then
                                foundEnchant = clean
                                break
                            end
                        end
                    end
                end
            end
        end

        if foundEnchant and foundEnchant ~= "" then
            enchantText = foundEnchant
        end
    elseif isEnchantable then
        if isRangedWeapon then
            enchantText = "Missing Scope"
        elseif playerClass == "DEATHKNIGHT" and (equipLoc == "INVTYPE_2HWEAPON" or equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONMAINHAND" or equipLoc == "INVTYPE_WEAPONOFFHAND") then
            enchantText = "Missing Runeforge"
        else
            enchantText = "Missing Enchant"
        end
    else
        enchantText = "N/A"
    end

    return {
        isEnchantable = isEnchantable,
        hasEnchant    = hasEnchant,
        missing       = missing,
        enchantText   = enchantText,
        enchantId     = enchantId,
    }
end

-- ============================================================
-- GET BASE ITEM SOCKET COUNT
-- Returns the natural number of sockets the item template has
-- before any player modifications (such as Eternal Belt Buckle).
-- ============================================================
local function GetBaseItemSockets(itemLink)
    if not itemLink then return 0, false end

    local parsed = Inspector_ParseItemLink(itemLink)
    local itemId = parsed and parsed.itemId
    if not itemId or itemId == 0 then return 0, false end

    local baseLink = string.format("item:%d:0:0:0:0:0:%d", itemId, parsed.suffix or 0)

    -- Method 1: GetItemStats on clean baseLink
    local baseSockets = 0
    if GetItemStats then
        local stats = {}
        GetItemStats(baseLink, stats)
        for _, k in ipairs(SOCKET_STAT_KEYS) do
            if stats[k] and stats[k] > 0 then
                baseSockets = baseSockets + stats[k]
            end
        end
    end

    -- Method 2: Tooltip scanning on clean baseLink as fallback
    if baseSockets == 0 then
        baseTip:ClearLines()
        baseTip:SetHyperlink(baseLink)
        for i = 1, baseTip:NumLines() do
            local left = _G["InspectorBaseTipTextLeft" .. i]
            if left then
                local text = left:GetText() or ""
                if EmptySocketType(text) then
                    baseSockets = baseSockets + 1
                end
            end
        end
    end

    -- A cached item with no socket labels is a known zero-socket template.
    -- Uncached templates must not constrain the tooltip fallback.
    return baseSockets, baseSockets > 0 or (GetItemInfo and GetItemInfo(baseLink) ~= nil) or false
end

-- ============================================================
-- HELPER: IS LOW TIER GEM
-- Evaluates tooltip text of a socketed gem to determine if it is
-- Uncommon (Green) WotLK tier or Burning Crusade / Classic tier.
-- Top-tier (Epic Cardinal Ruby/Ametrine/Dreadstone/King's Amber/
-- Majestic Zircon/Eye of Zul, Dragon's Eye, Nightmare Tear) and
-- standard WotLK Rare gems (+16 stat, +24 sta, +8/+8) are NOT low tier.
-- ============================================================
local function Inspector_IsLowTierGemText(rawText)
    if not rawText or rawText == "" then return false end

    -- Strip color codes and extraneous whitespace
    local text = string.gsub(rawText, "|c%x%x%x%x%x%x%x%x", "")
    text = string.gsub(text, "|r", "")
    text = string.gsub(text, "^%s*(.-)%s*$", "%1")

    -- 1. All Stats (e.g. "+10 to All Stats", "+10 All Stats", "+10 all stats")
    -- Epic: +10 (Nightmare Tear)
    -- Rare: +6 (Enchanted Pearl)
    -- Uncommon: +4 (Enchanted Tear) -> Low Tier
    local allStatVal = string.match(text, "%+(%d+)%s+[tToO%s]*[aA]ll%s+[sS]tat")
    if allStatVal then
        local val = tonumber(allStatVal) or 0
        return val <= 4
    end

    -- 2. Hybrid Gem with two stats separated by " and "
    -- e.g. "+10 Hit Rating and +10 Expertise Rating"
    -- e.g. "+12 Spell Power and +10 Haste Rating"
    -- e.g. "+10 Agility and +15 Stamina"
    -- e.g. "+20 Attack Power and +10 Critical Strike Rating"
    -- Low tier (Uncommon): +6/+6 (or +7 SP, +9 Sta, +12 AP, +3 Mp5)
    -- Low tier (TBC): +4/+4 to +5/+5
    -- Rare tier: +8/+8 (or +9 SP, +12 Sta, +16 AP, +4 Mp5)
    -- Epic tier: +10/+10 (or +12 SP, +15 Sta, +20 AP, +5 Mp5)
    local part1, part2 = string.match(text, "^(.-)%s+and%s+(.+)$")
    if part1 and part2 and not string.find(part2, "%%") and not string.find(part2, "Chance") then
        local function checkSubStatLow(s)
            local val = tonumber(string.match(s, "%+(%d+)"))
            if not val then return false end
            local sLower = string.lower(s)
            if string.find(sLower, "spell power") or string.find(sLower, "healing") then
                return val <= 7
            elseif string.find(sLower, "attack power") then
                return val <= 12
            elseif string.find(sLower, "stamina") then
                return val <= 9
            elseif string.find(sLower, "mana") then
                return val <= 3
            else
                return val <= 6
            end
        end

        return checkSubStatLow(part1) and checkSubStatLow(part2)
    end

    -- 3. Meta Gem
    -- WotLK Meta Gems have >= 21 stat or >= 25 SP or >= 32 Stamina
    -- TBC Meta Gems have <= 14 stat or <= 14 SP or <= 18 Stamina
    if string.find(text, "%%") or string.find(text, "Chance to") or string.find(text, "Spell Reflect") or string.find(text, "Increased Critical") then
        local val = tonumber(string.match(text, "%+(%d+)"))
        if val then
            local textLower = string.lower(text)
            if string.find(textLower, "stamina") then
                return val <= 18
            else
                return val <= 14
            end
        end
        return false
    end

    -- 4. Single Stat Gem
    -- e.g. "+20 Strength", "+34 Agility", "+30 Stamina", "+23 Spell Power", "+40 Attack Power"
    -- Uncommon WotLK (Green):
    --   Single stat: <= 12 (Str, Agi, Int, Spi, Crit, Hit, Haste, ArP, Exp, Def, Dodge, Parry, Resil)
    --   Spell Penetration: <= 15
    --   Stamina: <= 18
    --   Spell Power: <= 14
    --   Attack Power: <= 24
    --   Mp5: <= 6
    local val = tonumber(string.match(text, "%+(%d+)"))
    if not val then return false end

    local textLower = string.lower(text)
    if string.find(textLower, "stamina") then
        return val <= 18
    elseif string.find(textLower, "spell power") then
        return val <= 14
    elseif string.find(textLower, "attack power") then
        return val <= 24
    elseif string.find(textLower, "mana") then
        return val <= 6
    elseif string.find(textLower, "spell penetration") then
        return val <= 15
    else
        return val <= 12
    end
end

-- ============================================================
-- AUDIT GEMS & SOCKETS FOR ONE ITEM
-- Returns: totalSockets, socketedCount, missing, isFull, gemText, gems, missingBuckle, metaInactive, lowTierGems
-- ============================================================
function Inspector_GetSocketDisplay(itemLink, gemAudit)
    local parsed = Inspector_ParseItemLink(itemLink)
    local result = {}
    if not parsed then return result end
    local capacity = gemAudit and gemAudit.totalSockets or 0
    local fields = { parsed.gem1, parsed.gem2, parsed.gem3, parsed.gem4 }
    for i, id in ipairs(fields) do if id > 0 then capacity = math.max(capacity, i) end end
    for i = 1, math.min(4, capacity) do
        local display = { index = i, enchantID = fields[i], filled = fields[i] > 0 }
        -- Gem fields contain enchantment IDs. GetItemGem returns the real item.
        if display.filled and type(GetItemGem) == "function" then
            local ok, name, link = pcall(GetItemGem, itemLink, i)
            if ok and link then
                display.link, display.name = link, name
                local cachedName, _, quality, _, _, _, _, _, _, icon = GetItemInfo(link)
                display.name, display.quality, display.icon = cachedName or name, quality, icon
            end
        end
        result[i] = display
    end
    return result
end

function Inspector_AuditGems(itemLink, slotId, playerLevel)
    if not itemLink then
        return { totalSockets = 0, socketedCount = 0, missing = 0, isFull = true, gemText = "---", missingBuckle = false, metaInactive = false }
    end

    local parsed = Inspector_ParseItemLink(itemLink)
    local gems = parsed and { parsed.gem1, parsed.gem2, parsed.gem3, parsed.gem4 } or { 0, 0, 0, 0 }

    local socketedCount = 0
    for _, gid in ipairs(gems) do
        if gid and gid > 0 then
            socketedCount = socketedCount + 1
        end
    end

    local emptySockets = 0
    local emptyPrismatic = 0
    local metaInactive = false

    auditTip:ClearLines()
    auditTip:SetHyperlink(itemLink)
    for i = 1, auditTip:NumLines() do
        local left = _G["InspectorAuditTipTextLeft" .. i]
        if left then
            local text = left:GetText() or ""
            local socketType = EmptySocketType(text)
            if socketType then
                if socketType == "EMPTY_SOCKET_PRISMATIC" or socketType == "EMPTY_SOCKET_NO_COLOR" then
                    emptyPrismatic = emptyPrismatic + 1
                end
                emptySockets = emptySockets + 1
            end

            -- Meta gem requirement check (Slot 1 = Head)
            if slotId == 1 and (parsed and parsed.gem1 > 0) then
                if string.find(text, "^Requires ") or string.find(text, "Requires .* gems") then
                    local r, g, b = left:GetTextColor()
                    -- In 3.3.5a, unmet meta requirement is colored red (r > 0.75, g < 0.35, b < 0.35)
                    if r and g and b and r > 0.75 and g < 0.35 and b < 0.35 then
                        metaInactive = true
                    end
                end
            end
        end
    end

    -- Gem enchant IDs in the inspected link are authoritative occupancy,
    -- including repeated Jewelcrafting gems. A tooltip can still display an
    -- empty label for an occupied socket (for example while gem data loads).
    -- Bound its count by the clean template plus the one extra socket allowed
    -- by a belt buckle or Blacksmithing, instead of inventing a fourth socket.
    local baseSockets, baseKnown = GetBaseItemSockets(itemLink)
    local totalSockets = emptySockets + socketedCount
    if baseKnown then
        local capacity = baseSockets
        if (slotId == 6 or slotId == 9 or slotId == 10) and totalSockets > baseSockets then
            capacity = capacity + 1
        end
        totalSockets = math.max(socketedCount, capacity)
    end

    -- Extract socketed gem line texts from auditTip
    local gemLines = {}
    if socketedCount > 0 then
        -- Method 1: Check textures attached to socket lines
        for k = 1, 10 do
            local tex = _G["InspectorAuditTipTexture" .. k]
            if tex and tex:IsShown() then
                local t = tex:GetTexture()
                local _, relTo = tex:GetPoint()
                if relTo and relTo.GetText then
                    local lineText = relTo:GetText()
                    if lineText and lineText ~= "" then
                        if not string.find(lineText, "Socket") and (not t or not string.find(t, "EmptySocket")) then
                            table.insert(gemLines, lineText)
                        end
                    end
                end
            end
        end

        -- Method 2: Backward line scanning fallback
        if #gemLines < socketedCount then
            gemLines = {}
            local numLines = auditTip:NumLines()
            local socketBonusIdx = nil
            local equipIdx = nil
            for i = 1, numLines do
                local left = _G["InspectorAuditTipTextLeft" .. i]
                if left then
                    local text = left:GetText() or ""
                    if string.find(text, "Socket Bonus:") then
                        socketBonusIdx = i
                        break
                    elseif not equipIdx and (string.find(text, "^Equip:") or string.find(text, "^Use:") or string.find(text, "^Durability") or string.find(text, "^Requires Level")) then
                        equipIdx = i
                    end
                end
            end

            local endIdx = socketBonusIdx or equipIdx or (numLines + 1)
            local found = 0
            for i = endIdx - 1, 1, -1 do
                local left = _G["InspectorAuditTipTextLeft" .. i]
                if left then
                    local text = left:GetText() or ""
                    if EmptySocketType(text) then
                        found = found + 1
                    elseif string.find(text, "^%+") then
                        local val = tonumber(string.match(text, "^%+(%d+)"))
                        if val and val <= 68 then
                            table.insert(gemLines, text)
                            found = found + 1
                        end
                    else
                        if found >= totalSockets then
                            break
                        end
                    end
                    if found >= totalSockets then
                        break
                    end
                end
            end
        end
    end

    -- Eternal Belt Buckle Audit for Waist (Slot 6)
    -- In WotLK, all level 80 / endgame belts (item level >= 130) should have an Eternal Belt Buckle (+1 Prismatic Socket)
    local missingBuckle = false
    local parentIlvl = 0
    if itemLink then
        local _, _, _, ilvl = GetItemInfo(itemLink)
        parentIlvl = ilvl or 0
    end

    if slotId == 6 and itemLink then
        local lvl = playerLevel or 80
        if (lvl >= 80) or (lvl >= 70 and parentIlvl >= 130) then
            local hasBuckle = (totalSockets > baseSockets) or (emptyPrismatic > 0)
            if not hasBuckle then
                missingBuckle = true
            end
        end
    end

    -- Low-tier gem detection on endgame gear (item level >= 200)
    -- Detects Uncommon (Green) gems or Burning Crusade gems
    local lowTierGems = 0
    if parentIlvl >= 200 and socketedCount > 0 then
        for _, lineText in ipairs(gemLines) do
            if Inspector_IsLowTierGemText(lineText) then
                lowTierGems = lowTierGems + 1
            end
        end
    end

    local missing = math.max(0, totalSockets - socketedCount)
    local isFull = (missing == 0 and not metaInactive and not missingBuckle)

    local gemText = ""
    if metaInactive then
        gemText = "|cfff4c05f[Inactive Meta]|r"
    elseif totalSockets == 0 then
        gemText = "|cff666666No Sockets|r"
    elseif missing > 0 then
        gemText = string.format("|cfff4c05f[%d Empty Socket%s]|r", missing, (missing > 1 and "s" or ""))
    elseif lowTierGems > 0 then
        gemText = string.format("|cfff4c05f[%d Low Tier]|r", lowTierGems)
    else
        gemText = string.format("|cff70d09e%d/%d Gems|r", socketedCount, totalSockets)
    end

    return {
        totalSockets  = totalSockets,
        socketedCount = socketedCount,
        missing       = missing,
        isFull        = isFull,
        gemText       = gemText,
        gems          = gems,
        missingBuckle = missingBuckle,
        metaInactive  = metaInactive,
        lowTierGems   = lowTierGems,
    }
end

-- ============================================================
-- AUDIT ALL GEAR ON A UNIT
-- Returns: auditData, missingEnchants, missingGems, totalSockets,
--          totalEnchantable, missingEnchantSlots, missingGemSlots,
--          lowTierGems, lowTierGemSlots
-- ============================================================
function Inspector_AuditAllGear(unitToken, slotScores, playerClassOverride, playerLevelOverride)
    local auditData            = {}
    local missingEnchants      = 0
    local missingGems          = 0
    local totalSockets         = 0
    local totalEnchantable     = 0
    local missingEnchantSlots  = {}
    local missingGemSlots      = {}
    local lowTierGems          = 0
    local lowTierGemSlots      = {}

    local _, playerClass = UnitClass(unitToken)
    playerClass = playerClassOverride or playerClass
    local playerLevel = playerLevelOverride or UnitLevel(unitToken)

    local slotNames = {}
    for _, group in ipairs({Inspector_SlotLayout.left, Inspector_SlotLayout.right, Inspector_SlotLayout.bottom}) do
        for _, sd in ipairs(group) do slotNames[sd.id] = sd.name end
    end

    for _, slotId in ipairs(Inspector_GSSlotIds) do
        local slotInfo = slotScores and slotScores[slotId]
        local link     = slotInfo and slotInfo.link
        local equipLoc = slotInfo and slotInfo.equipLoc
        local sName    = slotNames[slotId] or ("Slot " .. slotId)

        if link then
            local enchantAudit = Inspector_AuditEnchant(link, slotId, equipLoc, playerClass, playerLevel)
            local gemAudit     = Inspector_AuditGems(link, slotId, playerLevel)

            if enchantAudit.isEnchantable then
                totalEnchantable = totalEnchantable + 1
                if enchantAudit.missing then
                    missingEnchants = missingEnchants + 1
                    tinsert(missingEnchantSlots, sName)
                end
            end

            -- Waist Belt Buckle audit: if missing, flag as missing enchant/modification
            if slotId == 6 and link then
                local _, _, _, ilvl = GetItemInfo(link)
                local lvl = playerLevel or 80
                if (lvl >= 80) or (lvl >= 70 and ilvl and ilvl >= 130) then
                    totalEnchantable = totalEnchantable + 1
                    enchantAudit.isEnchantable = true
                    if gemAudit.missingBuckle then
                        missingEnchants = missingEnchants + 1
                        tinsert(missingEnchantSlots, "Waist (Belt Buckle)")
                        enchantAudit.enchantText = "Missing Buckle"
                        enchantAudit.missing = true
                        enchantAudit.hasEnchant = false
                    else
                        if enchantAudit.hasEnchant and enchantAudit.enchantText ~= "N/A" and enchantAudit.enchantText ~= "" then
                            enchantAudit.enchantText = enchantAudit.enchantText .. " + Buckled"
                        else
                            enchantAudit.enchantText = "Buckled"
                        end
                        enchantAudit.hasEnchant = true
                        enchantAudit.missing = false
                    end
                else
                    enchantAudit.enchantText = "N/A"
                    enchantAudit.hasEnchant = false
                    enchantAudit.missing = false
                    enchantAudit.isEnchantable = false
                end
            end

            totalSockets = totalSockets + gemAudit.totalSockets
            if gemAudit.missing > 0 then
                missingGems = missingGems + gemAudit.missing
                tinsert(missingGemSlots, string.format("%s (%d)", sName, gemAudit.missing))
            end

            if gemAudit.lowTierGems and gemAudit.lowTierGems > 0 then
                lowTierGems = lowTierGems + gemAudit.lowTierGems
                tinsert(lowTierGemSlots, string.format("%s (%d)", sName, gemAudit.lowTierGems))
            end

            if gemAudit.metaInactive then
                missingGems = missingGems + 1
                tinsert(missingGemSlots, "Head (Inactive Meta)")
            end

            auditData[slotId] = {
                enchant  = enchantAudit,
                gems     = gemAudit,
                slotName = sName,
            }
        else
            auditData[slotId] = {
                enchant  = { isEnchantable = false, hasEnchant = false, missing = false, enchantText = "---" },
                gems     = { totalSockets = 0, socketedCount = 0, missing = 0, isFull = true, gemText = "---", missingBuckle = false, metaInactive = false, lowTierGems = 0 },
                slotName = sName,
            }
        end
    end

    return auditData, missingEnchants, missingGems, totalSockets, totalEnchantable, missingEnchantSlots, missingGemSlots, lowTierGems, lowTierGemSlots
end

-- ============================================================
-- GET TALENT SPEC FOR INSPECTED UNIT
-- Uses GetActiveTalentGroup and inspect flags properly for 3.3.5a.
-- Returns: formatted spec string (e.g. "Unholy (17/0/54)")
-- ============================================================
function Inspector_GetTalentSpec(unitToken)
    local isInspect = (unitToken ~= "player" and not UnitIsUnit(unitToken, "player"))
    if isInspect and not Inspector_InspectBufferMatches(UnitGUID(unitToken)) then
        return nil, nil, 0
    end

    local activeGroup = 1
    if GetActiveTalentGroup then
        activeGroup = GetActiveTalentGroup(isInspect) or 1
    end

    local bestName = nil
    local bestPoints = -1
    local treePoints = { 0, 0, 0 }
    local totalPoints = 0

    for i = 1, 3 do
        local name, _, points = GetTalentTabInfo(i, isInspect, false, activeGroup)
        points = tonumber(points) or 0
        treePoints[i] = points
        totalPoints = totalPoints + points
        if points > bestPoints then
            bestPoints = points
            bestName = name
        end
    end

    if totalPoints > 0 and bestName then
        return string.format("%s (%d/%d/%d)", bestName, treePoints[1], treePoints[2], treePoints[3]), bestName, totalPoints
    end

    -- If talents haven't been received yet from the server
    return nil, nil, 0
end

-------------------------------------------------------------------------------
-- Character raid achievements, using the original 3.3.5 comparison API.
-- Metadata/local completion: GetAchievementInfo. Remote completion and dates:
-- GetAchievementComparisonInfo, only after an owned achievement-ready event.
-- API reference: Blizzard_AchievementUI.lua, AchievementFrameComparison_*.
-- Achievement IDs: https://www.azerothcore.org/wiki/achievement (3.3.5a DBC).
-------------------------------------------------------------------------------

-- Each milestone has separate 10/25-player achievement IDs. Critical entries
-- come first; normal kills, heroic kills, and full clears remain distinct.
Inspector_RaidMilestones = {
    { key = "lk_hc", raid = "ICC", label = "Heroic Lich King", detail = "Bane of the Fallen King / The Light of Dawn", critical = true, ids = { 4583, 4584 } },
    { key = "lk", raid = "ICC", label = "The Lich King", detail = "The Frozen Throne", critical = true, ids = { 4530, 4597 } },
    { key = "icc_hc", raid = "ICC", label = "Icecrown Citadel - heroic full clear", detail = "Heroic: Fall of the Lich King", critical = true, ids = { 4636, 4637 } },
    { key = "icc", raid = "ICC", label = "Icecrown Citadel - full clear", detail = "Fall of the Lich King", critical = true, ids = { 4532, 4608 } },
    { key = "halion_hc", raid = "RS", label = "Heroic Halion", detail = "Ruby Sanctum / Heroic: The Twilight Destroyer", critical = true, ids = { 4818, 4816 } },
    { key = "halion", raid = "RS", label = "Halion", detail = "Ruby Sanctum / The Twilight Destroyer", critical = true, ids = { 4817, 4815 } },
    { key = "togc", raid = "TOGC", label = "Trial of the Grand Crusader - full clear", detail = "Call of the Grand Crusade", critical = true, ids = { 3918, 3812 } },
    { key = "insanity", raid = "TOGC", label = "A Tribute to Insanity", detail = "Trial of the Grand Crusader / 50 attempts remaining", critical = true, ids = { 3810, 3819 } },
    { key = "citadel", raid = "ICC", label = "Storming the Citadel", detail = "Icecrown Citadel / first four bosses", ids = { 4531, 4604 } },
    { key = "plague", raid = "ICC", label = "The Plagueworks", detail = "Icecrown Citadel / normal wing clear", ids = { 4528, 4605 } },
    { key = "crimson", raid = "ICC", label = "The Crimson Hall", detail = "Icecrown Citadel / normal wing clear", ids = { 4529, 4606 } },
    { key = "frostwing", raid = "ICC", label = "The Frostwing Halls", detail = "Icecrown Citadel / normal wing clear", ids = { 4527, 4607 } },
    { key = "citadel_hc", raid = "ICC", label = "Heroic: Storming the Citadel", detail = "Icecrown Citadel / heroic wing clear", ids = { 4628, 4632 } },
    { key = "plague_hc", raid = "ICC", label = "Heroic: The Plagueworks", detail = "Icecrown Citadel / heroic wing clear", ids = { 4629, 4633 } },
    { key = "crimson_hc", raid = "ICC", label = "Heroic: The Crimson Hall", detail = "Icecrown Citadel / heroic wing clear", ids = { 4630, 4634 } },
    { key = "frostwing_hc", raid = "ICC", label = "Heroic: The Frostwing Halls", detail = "Icecrown Citadel / heroic wing clear", ids = { 4631, 4635 } },
    { key = "toc", raid = "TOC", label = "Trial of the Crusader - full clear", detail = "Call of the Crusade / normal", ids = { 3917, 3916 } },
    { key = "ulduar", raid = "OTHER", label = "Ulduar - full clear", detail = "The Secrets of Ulduar", ids = { 2894, 2895 } },
    { key = "algalon", raid = "OTHER", label = "Algalon the Observer", detail = "Ulduar / Observed", ids = { 3036, 3037 } },
    { key = "yogg0", raid = "OTHER", label = "Yogg-Saron - no keepers", detail = "Ulduar / Alone in the Darkness", ids = { 3159, 3164 } },
    { key = "naxx", raid = "OTHER", label = "Naxxramas - full clear", detail = "The Fall of Naxxramas", ids = { 576, 577 } },
}

-- Statistic IDs from Achievement.dbc (3.3.5a): https://www.azerothcore.org/wiki/achievement
Inspector_RaidStatistics = {}
local function RaidStat(key, raid, label, normal10, normal25, heroic10, heroic25, critical)
    local unit = label:find("completions", 1, true) and "clears" or (label:find("rescues", 1, true) and "rescues" or (label:find("victories", 1, true) and "wins" or "kills"))
    local normalLabel = raid == "TOC" and ("ToC / " .. (key == "toc_clears" and "Full clears" or label)) or (label .. (heroic10 and " (N)" or ""))
    table.insert(Inspector_RaidStatistics, { key = key, raid = raid, label = normalLabel, unit = unit, ids = { normal10, normal25 }, critical = critical })
    if heroic10 then
        local heroicRaid = raid == "TOC" and "TOGC" or raid
        local heroicLabel = raid == "TOC" and ("ToGC / " .. (key == "toc_clears" and "Full clears" or label)) or (label .. " (HC)")
        table.insert(Inspector_RaidStatistics, { key = key == "toc_clears" and "togc_clears" or (key .. "_hc"), raid = heroicRaid,
            label = heroicLabel, unit = unit, ids = { heroic10, heroic25 }, critical = critical })
    end
end
RaidStat("marrowgar", "ICC", "Lord Marrowgar", 4639, 4641, 4640, 4642)
RaidStat("deathwhisper", "ICC", "Lady Deathwhisper", 4643, 4655, 4654, 4656)
RaidStat("gunship", "ICC", "Gunship victories", 4644, 4660, 4659, 4661)
RaidStat("saurfang", "ICC", "Deathbringer Saurfang", 4645, 4663, 4662, 4664)
RaidStat("festergut", "ICC", "Festergut", 4646, 4666, 4665, 4667)
RaidStat("rotface", "ICC", "Rotface", 4647, 4669, 4668, 4670)
RaidStat("council", "ICC", "Blood Prince Council", 4648, 4672, 4671, 4673)
RaidStat("dreamwalker", "ICC", "Valithria rescues", 4649, 4675, 4674, 4676)
RaidStat("putricide", "ICC", "Professor Putricide", 4650, 4678, 4677, 4679)
RaidStat("bloodqueen", "ICC", "Blood Queen Lana'thel", 4651, 4681, 4680, 4682)
RaidStat("sindragosa", "ICC", "Sindragosa", 4652, 4683, 4684, 4685)
RaidStat("lichking", "ICC", "Lich King", 4653, 4687, 4686, 4688, true)
RaidStat("halion", "RS", "Halion", 4821, 4820, 4822, 4823, true)
RaidStat("beasts", "TOC", "Northrend Beasts", 4028, 4031, 4030, 4029)
RaidStat("jaraxxus", "TOC", "Lord Jaraxxus", 4032, 4034, 4033, 4035)
RaidStat("champions", "TOC", "Faction Champions", 4036, 4038, 4037, 4039)
RaidStat("valkyr", "TOC", "Val'kyr Twins", 4040, 4042, 4041, 4043)
RaidStat("toc_clears", "TOC", "ToC completions", 4044, 4046, 4045, 4047, true)
RaidStat("kelthuzad", "OTHER", "Kel'Thuzad", 1377, 1390)
RaidStat("malygos", "OTHER", "Malygos", 1391, 1394)
RaidStat("sartharion", "OTHER", "Sartharion", 1392, 1393)
RaidStat("algalon", "OTHER", "Algalon", 2867, 2881)
RaidStat("yogg", "OTHER", "Yogg-Saron", 2869, 2883)

local cache = {}
local pending
local lastComparisonGUID
local lastComparisonTime
local lastComparisonPending = false
local lastRequestOwned = false
local issuing = false
local unsafeUntaggedUntil = 0
local CACHE_TTL, REQUEST_TIMEOUT = 300, 6
local frame = CreateFrame("Frame", "InspectorAchievementEvents")
frame:RegisterEvent("INSPECT_ACHIEVEMENT_READY")
frame:RegisterEvent("ACHIEVEMENT_EARNED")
frame:Hide()

local function Publish(snapshot)
    cache[snapshot.guid] = snapshot
    local gear = InspectorCache and InspectorCache[snapshot.guid]
    if gear then gear.achievements = snapshot end
    if Inspector_IsSelectedInspectGUID and Inspector_IsSelectedInspectGUID(snapshot.guid)
        and Inspector_Inspector_UpdateAchievements then
        Inspector_Inspector_UpdateAchievements(snapshot)
    end
    return snapshot
end

local function NewSnapshot(guid, state, message)
    local snapshot = { guid = guid, state = state, message = message, timestamp = GetTime(),
        items = {}, statistics = {}, criticalDone = 0, criticalTotal = 0, criticalKnown = 0 }
    for _, milestone in ipairs(Inspector_RaidMilestones) do
        if milestone.critical then snapshot.criticalTotal = snapshot.criticalTotal + #milestone.ids end
    end
    return snapshot
end

local function ReleaseComparison(guid)
    -- Never clear a comparison another addon or Blizzard has taken over.
    if guid and lastRequestOwned and lastComparisonGUID == guid
        and type(ClearAchievementComparisonUnit) == "function" then
        ClearAchievementComparisonUnit()
    end
end

local function StopPending(message)
    local request = pending
    pending = nil
    frame:Hide()
    if request then
        unsafeUntaggedUntil = math.max(unsafeUntaggedUntil, request.started + REQUEST_TIMEOUT)
        Publish(NewSnapshot(request.guid, "unavailable", message))
    end
    return request
end

function Inspector_Achievements_Get(guid)
    local snapshot = guid and cache[guid]
    if snapshot and GetTime() - snapshot.timestamp <= CACHE_TTL then return snapshot end
    if guid then cache[guid] = nil end
end

function Inspector_Achievements_Invalidate(guid)
    if pending and pending.guid == guid then
        local request = StopPending("Achievement request cancelled. Refresh to try again.")
        ReleaseComparison(request.guid)
    end
    if guid then cache[guid] = nil end
end

function Inspector_Achievements_OnSelection(guid)
    if pending and pending.guid ~= guid then
        local request = StopPending("Another player was selected. Refresh to check achievements.")
        ReleaseComparison(request.guid)
    end
end

-- Full statistics tree, as shown by Blizzard's comparison Statistics tab
-- (AchievementFrameComparisonStats_*). Read only inside an owned comparison.
local function ReadStatisticValue(api, id)
    if type(api) ~= "function" then return nil end
    local ok, raw, skip = pcall(api, id)
    if not ok or raw == nil then return nil end
    raw = tostring(raw)
    if raw == "" then return nil end
    return raw, skip
end

local function CaptureAllStatistics(isSelf)
    if type(GetStatisticsCategoryList) ~= "function" or type(GetCategoryNumAchievements) ~= "function"
        or type(GetCategoryInfo) ~= "function" then return nil end
    local ok, list = pcall(GetStatisticsCategoryList)
    if not ok or type(list) ~= "table" then return nil end
    local remoteAPI = isSelf and GetStatistic or GetComparisonStatistic
    local categories, byId, total = {}, {}, 0
    for _, categoryId in ipairs(list) do
        local okInfo, name, parent = pcall(GetCategoryInfo, categoryId)
        if okInfo and name and name ~= "" then
            local category = { id = categoryId, name = name, parent = parent, stats = {}, children = {} }
            local okCount, count = pcall(GetCategoryNumAchievements, categoryId)
            for i = 1, (okCount and tonumber(count) or 0) do
                local okStat, id, statName = pcall(GetAchievementInfo, categoryId, i)
                if okStat and id and statName and statName ~= "" then
                    local value = ReadStatisticValue(remoteAPI, id)
                    local mine, skip = ReadStatisticValue(GetStatistic, id)
                    -- Blizzard hides "skip" rows; keep them only when the target has a value.
                    if not skip or (value and value ~= "--" and value ~= "0") then
                        table.insert(category.stats, { id = id, name = statName, value = value, mine = mine })
                        total = total + 1
                    end
                end
            end
            table.insert(categories, category); byId[categoryId] = category
        end
    end
    local tops = {}
    for _, category in ipairs(categories) do
        local parent = category.parent and byId[category.parent]
        if parent and parent ~= category then table.insert(parent.children, category)
        else table.insert(tops, category) end
    end
    if total == 0 then return nil end
    return { categories = tops, total = total }
end

local function Capture(guid, isSelf)
    local snapshot = NewSnapshot(guid, "ready")
    local known = 0
    for _, milestone in ipairs(Inspector_RaidMilestones) do
        for _, id in ipairs(milestone.ids) do
            local item = { id = id, known = false }
            if type(GetAchievementInfo) == "function" then
                local ok, foundID, name, _, localDone, month, day, year, description, _, icon = pcall(GetAchievementInfo, id)
                if ok and foundID == id and name and name ~= "" then
                    item.name, item.description, item.icon = name, description, icon
                    local completed = localDone
                    if not isSelf then
                        ok, completed, month, day, year = pcall(GetAchievementComparisonInfo, id)
                    end
                    if ok then
                        item.known, item.completed = true, completed == true or completed == 1
                        if item.completed then item.month, item.day, item.year = month, day, year end
                        known = known + 1
                    end
                end
            end
            snapshot.items[id] = item
            if milestone.critical and item.known then
                snapshot.criticalKnown = snapshot.criticalKnown + 1
                if item.completed then snapshot.criticalDone = snapshot.criticalDone + 1 end
            end
        end
    end
    -- Read statistics only inside the same owned comparison as achievements.
    for _, stat in ipairs(Inspector_RaidStatistics) do
        for _, id in ipairs(stat.ids) do
            local item = { id = id, known = false }
            local api
            if isSelf then api = GetStatistic else api = GetComparisonStatistic end
            if type(api) == "function" then
                local ok, found, name = pcall(GetAchievementInfo, id)
                if ok and found == id and name and name ~= "" then
                    item.name = name
                    local success, raw = pcall(api, id)
                    local value
                    if success and type(raw) == "string" then value = tonumber((raw:gsub("[,%s]", "")))
                    elseif success and type(raw) == "number" then value = raw end
                    if value and value >= 0 and value < math.huge and value == math.floor(value) then item.known, item.value = true, tostring(value) end
                end
            end
            snapshot.statistics[id] = item
        end
    end
    snapshot.allStatistics = CaptureAllStatistics(isSelf)
    if known == 0 then
        snapshot.state = "unavailable"
        snapshot.message = "Raid achievement data is unavailable on this client."
    end
    return Publish(snapshot)
end

-- Refresh may recover the same character through Blizzard's inspect token or
-- a deliberate mouseover. These tokens never select a new character: their
-- GUID must match the player already pinned in Inspector.
function Inspector_ResolveAchievementUnit(guid, preferredUnit, allowMouseover)
    if not guid or not Inspector_IsSelectedInspectGUID(guid) then return nil end
    local unit = Inspector_ResolveInspectUnit(guid, preferredUnit)
    if unit then return unit end
    local inspectUnit = InspectFrame and InspectFrame.unit
    if inspectUnit and not Inspector_IsMouseoverUnit(inspectUnit)
        and UnitGUID(inspectUnit) == guid then return inspectUnit end
    if allowMouseover and UnitGUID("mouseover") == guid then return "mouseover" end
    return nil
end

function Inspector_Achievements_Request(unit, forceRefresh)
    local guid = unit and UnitGUID(unit)
    if not guid or not Inspector_IsSelectedInspectGUID(guid)
        or (Inspector_IsMouseoverUnit(unit) and not forceRefresh) then return nil end
    if pending and pending.guid == guid then return cache[guid] end
    local previous = Inspector_Achievements_Get(guid)
    if not forceRefresh and previous then return Publish(previous) end
    Inspector_Achievements_OnSelection(guid)
    for key, snapshot in pairs(cache) do
        if GetTime() - snapshot.timestamp > CACHE_TTL then cache[key] = nil end
    end
    if type(GetAchievementInfo) ~= "function" then
        return Publish(NewSnapshot(guid, "unavailable", "This client does not expose achievement information."))
    end
    if UnitIsUnit(unit, "player") then return Capture(guid, true) end
    if type(SetAchievementComparisonUnit) ~= "function" or type(GetAchievementComparisonInfo) ~= "function" then
        return Publish(NewSnapshot(guid, "unavailable", "Achievement comparison is not supported on this client."))
    end
    if AchievementFrame and AchievementFrame:IsShown() and AchievementFrameComparison and AchievementFrameComparison:IsShown() then
        return Publish(NewSnapshot(guid, "unavailable", "Close Blizzard's achievement comparison, then refresh achievements here."))
    end
    local foreignInFlight = lastComparisonPending and lastComparisonGUID ~= guid and lastComparisonTime
        and GetTime() - lastComparisonTime < REQUEST_TIMEOUT
    pending = { guid = guid, unit = unit, started = GetTime(), ambiguous = GetTime() < unsafeUntaggedUntil or foreignInFlight }
    local snapshot = Publish(NewSnapshot(guid, "loading", "Waiting for this character's raid achievements..."))
    lastComparisonGUID, lastComparisonTime, lastComparisonPending = guid, GetTime(), true
    lastRequestOwned, issuing = true, true
    local ok, result = pcall(SetAchievementComparisonUnit, unit)
    issuing = false
    if not ok or result == false then
        -- A rejected call may have left somebody else's comparison untouched.
        lastRequestOwned = false
        StopPending("The achievement request failed. Move closer and refresh achievements.")
        return cache[guid]
    end
    if not pending then return cache[guid] end
    frame:Show()
    return snapshot
end

-- Comparison data is shared by the entire client, separately from talents.
if type(SetAchievementComparisonUnit) == "function" then
    hooksecurefunc("SetAchievementComparisonUnit", function(unit)
        lastComparisonGUID = unit and UnitGUID(unit)
        lastComparisonTime, lastComparisonPending = GetTime(), true
        lastRequestOwned = issuing
        if pending and lastComparisonGUID ~= pending.guid then
            StopPending("Another achievement comparison interrupted this check. Refresh to try again.")
        end
    end)
end
if type(ClearAchievementComparisonUnit) == "function" then
    hooksecurefunc("ClearAchievementComparisonUnit", function()
        if lastComparisonPending and lastComparisonTime then
            unsafeUntaggedUntil = math.max(unsafeUntaggedUntil, lastComparisonTime + REQUEST_TIMEOUT)
        end
        lastComparisonGUID, lastRequestOwned = nil, false
        lastComparisonPending = false
        if pending then StopPending("The achievement comparison was cleared. Refresh to try again.") end
    end)
end

frame:SetScript("OnUpdate", function()
    if not pending then frame:Hide(); return end
    if not Inspector_IsSelectedInspectGUID(pending.guid) then
        Inspector_Achievements_OnSelection(nil)
    elseif GetTime() - pending.started >= REQUEST_TIMEOUT then
        local request = StopPending("Achievement request timed out. Refresh to try again; gear results are still available.")
        ReleaseComparison(request.guid)
    end
end)

frame:SetScript("OnEvent", function(_, event, eventGUID)
    if event == "ACHIEVEMENT_EARNED" then
        local guid = UnitGUID("player")
        if not guid then return end
        cache[guid] = nil
        if Inspector_IsSelectedInspectGUID(guid) then Inspector_Achievements_Request("player", true) end
        return
    end
    if eventGUID ~= nil and eventGUID == lastComparisonGUID then lastComparisonPending = false end
    local request = pending
    if not request or not Inspector_IsSelectedInspectGUID(request.guid) then return end
    if lastComparisonGUID ~= request.guid then return end
    if eventGUID ~= nil and eventGUID ~= request.guid then return end
    -- The comparison reply belongs to the GUID captured when it was requested;
    -- reading that buffer needs no live unit token. Changing/clearing target
    -- does not change its owner. Interference and ambiguous replies are still
    -- rejected above, before any remote completion data is read.
    if eventGUID == nil and request.ambiguous then return end
    pending = nil
    lastComparisonPending = false
    frame:Hide()
    Capture(request.guid, false)
    ReleaseComparison(request.guid)
end)
