-------------------------------------------------------------------------------
--                          Inspector_PvP.lua                                --
-- PvP gear detection using three priority tiers:                           --
--   1. Resilience stat via GetItemStats  (locale-independent, primary)     --
--   2. Tooltip resilience text scan      (equip-effect resilience, gems)   --
--   3. Item name prefix matching         (English clients only, tertiary)  --
-- Uncached items are re-audited by the selected-player inspect pipeline.            --
-------------------------------------------------------------------------------

-- Hidden scanning tooltip - used for Priority 2 resilience scan.
-- ClearLines() is always called before use to prevent line bleed.
local scanTip = CreateFrame("GameTooltip", "InspectorScanTip", UIParent, "GameTooltipTemplate")
scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")

-- ============================================================
-- PRIORITY 1: Resilience via GetItemStats
-- ============================================================
local function CheckResilienceStats(itemLink)
    local stats = {}
    if GetItemStats then
        GetItemStats(itemLink, stats)
        return stats["ITEM_MOD_RESILIENCE_RATING_SHORT"] or 0
    end
    return 0
end

-- ============================================================
-- PRIORITY 2: Tooltip text scan for "Resilience"
-- Catches equip-effect resilience on trinkets and socket bonuses.
-- ============================================================
local function ScanTooltipForResilience(itemLink)
    scanTip:ClearLines()
    scanTip:SetHyperlink(itemLink)
    local totalVal = 0
    for i = 1, scanTip:NumLines() do
        local leftLine = _G["InspectorScanTipTextLeft" .. i]
        if leftLine then
            local text = leftLine:GetText() or ""
            local lower = string.lower(text)
            if string.find(lower, "resilience", 1, true) and not string.find(lower, "requires ", 1, true) then
                -- Inactive set bonus check (e.g. "(2) Set: Improves resilience..." when only 1 piece is worn)
                local isSetBonus = string.find(lower, "set:", 1, true)
                local isInactive = false
                if isSetBonus then
                    local r, g, b = leftLine:GetTextColor()
                    if not (r and g and b and r < 0.25 and g > 0.75 and b < 0.25) then
                        isInactive = true
                    end
                end

                if not isInactive then
                    -- Match number before "Resilience" (e.g. "+50 AP and 20 Resilience")
                    local value = string.match(lower, "(%d+)%s*resilience")
                    -- Match number after "Resilience" (e.g. "Improves your resilience rating by 123")
                    if not value then
                        value = string.match(lower, "resilience.-(%d+)")
                    end

                    if value then
                        local numeric = tonumber(value)
                        if numeric then totalVal = totalVal + numeric end
                    else
                        totalVal = totalVal + 1
                    end
                end
            end
        end
    end
    return totalVal
end

-- ============================================================
-- PRIORITY 3: Item name prefix matching (English only)
-- ============================================================
local function CheckPvPNamePrefix(itemLink)
    local itemName = GetItemInfo(itemLink)
    if not itemName then return false end
    for _, pat in ipairs(Inspector_PvPPrefixes) do
        if string.find(itemName, pat) then return true end
    end
    return false
end

-- ============================================================
-- CLASSIFY ONE ITEM LINK
-- Distinguishes inherent PvP gear from items with gemmed/enchanted resilience.
-- Returns: isPvP (bool), totalResil (number), baseResil (number), gemResil (number), enchantResil (number)
-- ============================================================
local function ClassifyItem(link, slotId)
    if not link then return false, 0, 0, 0, 0 end

    local itemId = tonumber(string.match(link, "item:(%d+)"))
    if not itemId or itemId == 0 then return false, 0, 0, 0, 0 end

    local parsed = Inspector_ParseItemLink and Inspector_ParseItemLink(link)
    local suffix = parsed and parsed.suffix or 0
    local enchantId = parsed and parsed.enchantId or 0

    -- Construct clean base link (stripping gems and enchant)
    local baseLink = string.format("item:%d:0:0:0:0:0:%d", itemId, suffix)

    -- Check inherent resilience of the base item itself
    local baseResil = CheckResilienceStats(baseLink)
    if baseResil == 0 then
        baseResil = ScanTooltipForResilience(baseLink)
    end

    -- Check PvP name prefixes (Gladiator, Wrathful, Relentless, Titan-forged, Medallion, etc.)
    local isNamedPvP = CheckPvPNamePrefix(baseLink) or CheckPvPNamePrefix(link)

    -- An item is genuinely a PvP item IF the base item has resilience OR has a PvP name prefix
    local isPvP = (baseResil > 0) or isNamedPvP

    -- Equipped item total resilience (including socketed gems and enchant)
    local totalResil = CheckResilienceStats(link)
    if totalResil == 0 then
        totalResil = ScanTooltipForResilience(link)
    end
    if totalResil < baseResil then
        totalResil = baseResil
    end

    -- Resilience from enchant
    local enchantResil = 0
    if enchantId > 0 then
        local enchantOnlyLink = string.format("item:%d:%d:0:0:0:0:%d", itemId, enchantId, suffix)
        local enchTotal = CheckResilienceStats(enchantOnlyLink)
        if enchTotal == 0 then
            enchTotal = ScanTooltipForResilience(enchantOnlyLink)
        end
        if enchTotal > baseResil then
            enchantResil = enchTotal - baseResil
        end
    end

    -- Resilience from gems
    local extraResil = math.max(0, totalResil - baseResil)
    local gemResil = math.max(0, extraResil - enchantResil)

    return isPvP, totalResil, baseResil, gemResil, enchantResil
end

-- ============================================================
-- MAIN PVP SCANNER
-- Called after inspect data is ready.
--
-- Parameters:
--   unitToken  unit to scan (e.g. "target", "player")
--   slotScores result table from Inspector_CalculateScore
--
-- Returns:
--   pvpData        [slotId] = { isPvP, resilience, baseResil, gemResil, enchantResil, hasResilGems }
--   totalResil     sum of all resilience (base + gems + enchants) across all equipped items
--   pvpCount       number of genuine PvP items (excludes PvE items that just have resil gems)
--   equippedCount  number of equipped GS-contributing items
--   totalBaseResil resilience from base PvP items
--   totalGemResil  resilience from gems and enchants
-- ============================================================
function Inspector_ScanPvP(unitToken, slotScores)
    local pvpData        = {}
    local totalResil     = 0
    local totalBaseResil = 0
    local totalGemResil  = 0
    local pvpCount       = 0
    local equippedCount  = 0

    for _, slotId in ipairs(Inspector_GSSlotIds) do
        local slotInfo = slotScores and slotScores[slotId]
        local link     = slotInfo and slotInfo.link

        if link then
            equippedCount = equippedCount + 1

            -- Unknown metadata stays partial until the core re-audits captured links.
            local itemName = GetItemInfo(link)
            if not itemName then
                pvpData[slotId] = {
                    isPvP        = false,
                    resilience   = 0,
                    baseResil    = 0,
                    gemResil     = 0,
                    enchantResil = 0,
                    hasResilGems = false,
                }
            else
                local isPvP, slotResil, baseResil, gemResil, enchantResil = ClassifyItem(link, slotId)
                pvpData[slotId] = {
                    isPvP        = isPvP,
                    resilience   = slotResil,
                    baseResil    = baseResil,
                    gemResil     = gemResil,
                    enchantResil = enchantResil,
                    hasResilGems = (gemResil > 0),
                }

                if isPvP then
                    pvpCount = pvpCount + 1
                end

                totalResil     = totalResil + slotResil
                totalBaseResil = totalBaseResil + baseResil
                totalGemResil  = totalGemResil + gemResil + enchantResil
            end
        else
            pvpData[slotId] = {
                isPvP        = false,
                resilience   = 0,
                baseResil    = 0,
                gemResil     = 0,
                enchantResil = 0,
                hasResilGems = false,
            }
        end
    end

    return pvpData, totalResil, pvpCount, equippedCount, totalBaseResil, totalGemResil
end
