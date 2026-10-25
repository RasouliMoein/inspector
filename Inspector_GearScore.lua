-------------------------------------------------------------------------------
--                        Inspector_GearScore.lua                            --
-- Adapter for installed GearScore-compatible addons. Inspector does not      --
-- bundle third-party GearScore formulas or scoring tables.                   --
-------------------------------------------------------------------------------

local floor = math.floor

local function GetScoreColor(score)
    local progress = math.max(0, math.min(1, (tonumber(score) or 0) / 6000))
    return 1 - progress, 0.2 + (0.7 * progress), 0.15, "Gear"
end

function Inspector_GetQuality(itemScore)
    if type(GearScore_GetQuality) == "function" then
        local ok, red, green, blue, description = pcall(GearScore_GetQuality, itemScore)
        if ok and type(red) == "number" and type(green) == "number" and type(blue) == "number" then
            return red, green, blue, description
        end
    end
    return GetScoreColor(itemScore)
end

-- Returns score, itemLevel, R, G, B, equipLoc, enchantMultiplier.
-- A missing score provider is represented as score 0; item level and audit
-- data remain available through the normal item APIs.
function Inspector_GetItemScore(itemLink)
    if not itemLink then return 0, 0, 1, 1, 1, nil, 1 end

    local itemName, _, _, itemLevel, _, _, _, _, itemEquipLoc = GetItemInfo(itemLink)
    if not itemName then return 0, itemLevel or 0, 1, 1, 1, itemEquipLoc, 1 end

    if type(GearScore_GetItemScore) == "function" then
        local ok, score, providerItemLevel, _, red, green, blue, _, providerEquipLoc, enchantMultiplier =
            pcall(GearScore_GetItemScore, itemLink)
        if ok and type(score) == "number" then
            return score, providerItemLevel or itemLevel,
                red or 1, green or 1, blue or 1,
                providerEquipLoc or itemEquipLoc, enchantMultiplier or 1
        end
    end

    return 0, itemLevel or 0, 1, 1, 1, itemEquipLoc, 1
end

-- Returns totalGS, avgIlvl, slotScores, equippedItemCount, scoreAvailable.
function Inspector_CalculateScore(unitToken, previousData)
    local totalGS = 0
    local itemCount = 0
    local levelTotal = 0
    local slotScores = {}
    local previousSlots = previousData and previousData.slotScores

    -- When item metadata loads asynchronously, rebuild from the links captured
    -- at INSPECT_READY. WoW has a shared inspect buffer, so querying inventory
    -- again could read a different player after another addon inspects someone.
    local function GetSlotLink(slotId)
        if previousSlots then
            local previousSlot = previousSlots[slotId]
            return previousSlot and previousSlot.link
        end
        return GetInventoryItemLink(unitToken, slotId)
    end

    for i = 1, 18 do
        if i ~= 4 then -- Shirt does not contribute to the gear summary.
            local link = GetSlotLink(i)
            if link then
                local score, itemLevel, red, green, blue, equipLoc = Inspector_GetItemScore(link)
                slotScores[i] = {
                    score = score,
                    itemLevel = itemLevel,
                    R = red,
                    G = green,
                    B = blue,
                    equipLoc = equipLoc,
                    link = link,
                }
                if itemLevel and itemLevel > 0 then
                    itemCount = itemCount + 1
                    levelTotal = levelTotal + itemLevel
                end
            end
        end
    end

    -- Shirt and tabard are visible in the paperdoll but excluded from the
    -- score and average item-level summary.
    for _, slotId in ipairs({ 4, 19 }) do
        local link = GetSlotLink(slotId)
        if link then
            local _, _, _, itemLevel, _, _, _, _, equipLoc = GetItemInfo(link)
            slotScores[slotId] = {
                score = 0, itemLevel = itemLevel, R = 1, G = 1, B = 1,
                equipLoc = equipLoc, link = link,
            }
        end
    end

    local scoreAvailable = false
    if previousData then
        totalGS = tonumber(previousData.gs) or 0
        scoreAvailable = previousData.scoreAvailable == true
    elseif type(GearScore_GetScore) == "function" then
        local ok, score = pcall(GearScore_GetScore, UnitName(unitToken), unitToken)
        if ok and type(score) == "number" then
            totalGS = floor(score)
            scoreAvailable = true
        end
    end

    local avgIlvl = (itemCount > 0) and (floor((levelTotal / itemCount) * 10) / 10) or 0
    return totalGS, avgIlvl, slotScores, itemCount, scoreAvailable
end
