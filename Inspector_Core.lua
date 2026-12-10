-------------------------------------------------------------------------------
--                          Inspector_Core.lua                               --
-- State machine, event frame, inspect pipeline orchestration, GUID cache,   --
-- and slash commands.                                                       --
-- WoW 3.3.5a compatible (Interface: 30300).                                 --
-------------------------------------------------------------------------------

-- ============================================================
-- STATE MACHINE VARIABLES
-- ============================================================
InspectorState             = "IDLE"   -- "IDLE" | "WAITING" | "READY"
InspectorPendingGUID       = nil      -- GUID stored before NotifyInspect
InspectorPendingUnit       = nil      -- unit token stored before NotifyInspect
InspectorPendingTalentGUID = nil      -- GUID expected for talent callback
InspectorActiveGUID        = nil      -- last successfully inspected GUID
InspectorActiveUnit        = nil      -- last successfully inspected unit token

-- GUID-keyed cache. TTL = 5 minutes.
InspectorCache = {}
local CACHE_TTL = 300

-- ============================================================
-- TIMEOUT FRAME  (OnUpdate-based - C_Timer not available in 3.3.5a)
-- ============================================================
local TIMEOUT_SECONDS = 5
local timeoutElapsed  = 0
local StopTalentRetry
local StopGearWait

local timeoutFrame = CreateFrame("Frame", "InspectorTimeoutFrame")
timeoutFrame:Hide()
timeoutFrame:SetScript("OnUpdate", function(self, elapsed)
    timeoutElapsed = timeoutElapsed + elapsed
    -- If a tooltip addon superseded our request, retry only after the shared
    -- packet cooldown. Keep the original timeout so contention stays bounded.
    local pendingGUID = InspectorPendingGUID
    if timeoutElapsed < TIMEOUT_SECONDS and pendingGUID
        and Inspector_IsSelectedInspectGUID(pendingGUID)
        and Inspector_InspectRequestWasInterrupted(pendingGUID)
        and (GetTime() - (InspectorLastInspectPacketTime or 0)) >= 1.2 then
        local unit = Inspector_ResolveInspectUnit(pendingGUID, InspectorPendingUnit)
        if unit and CanInspect(unit) and CheckInteractDistance(unit, 1) then
            InspectorPendingUnit = unit
            NotifyInspect(unit)
        end
    end
    if timeoutElapsed >= TIMEOUT_SECONDS then
        local unit = Inspector_ResolveInspectUnit(InspectorPendingGUID, InspectorPendingUnit)
        local timedOutName = unit and UnitExists(unit) and UnitName(unit)
        self:Hide()
        timeoutElapsed  = 0
        InspectorState             = "IDLE"
        InspectorPendingGUID       = nil
        InspectorPendingUnit       = nil
        InspectorPendingTalentGUID = nil
        if StopTalentRetry then StopTalentRetry() end
        if StopGearWait then StopGearWait() end
        if timedOutName and Inspector_Applicants_SetStatus then
            Inspector_Applicants_SetStatus(timedOutName, "NEW")
        end
        Inspector_SetStatus("|cffff6600Inspect timed out - target may have moved.|r")
        Inspector_EnableButton(true)
    end
end)

function Inspector_StartTimeout()
    timeoutElapsed = 0
    timeoutFrame:Show()
end

function Inspector_CancelTimeout()
    timeoutFrame:Hide()
    timeoutElapsed = 0
    if StopGearWait then StopGearWait() end
end

local StartTimeout  = Inspector_StartTimeout
local CancelTimeout = Inspector_CancelTimeout

-- ============================================================
-- TALENT PACKET RETRY (for private servers / desync)
-- ============================================================
local talentRetryFrame = CreateFrame("Frame", "InspectorTalentRetryFrame")
talentRetryFrame:Hide()
local talentRetryElapsed = 0
local talentRetryCount = 0
local TALENT_MAX_RETRIES = 6
local TALENT_RETRY_INTERVAL = 0.35

StopTalentRetry = function()
    talentRetryFrame:Hide()
    talentRetryElapsed = 0
    talentRetryCount = 0
end

local function StartTalentRetry()
    talentRetryElapsed = 0
    talentRetryCount = 0
    talentRetryFrame:Show()
end

talentRetryFrame:SetScript("OnUpdate", function(self, elapsed)
    talentRetryElapsed = talentRetryElapsed + elapsed
    if talentRetryElapsed >= TALENT_RETRY_INTERVAL then
        talentRetryElapsed = 0
        talentRetryCount = talentRetryCount + 1

        local guid = InspectorPendingTalentGUID
        if not guid then
            StopTalentRetry()
            return
        end

        local unit = Inspector_ResolveInspectUnit(guid, InspectorPendingUnit or InspectorActiveUnit)
        if unit and Inspector_InspectBufferMatches(guid) then
            local specStr = Inspector_GetTalentSpec(unit)
            if specStr and InspectorCache and InspectorCache[guid] then
                InspectorCache[guid].talentSpec = specStr
                if InspectorActiveGUID == guid and InspectorFrame and InspectorFrame:IsShown() then
                    Inspector_UpdateDisplay(InspectorCache[guid])
                end
                InspectorPendingTalentGUID = nil
                StopTalentRetry()
                return
            end
        end

        if talentRetryCount >= TALENT_MAX_RETRIES then
            InspectorPendingTalentGUID = nil
            StopTalentRetry()
        end
    end
end)

-- Talent readiness does not guarantee that inventory links already contain
-- their enchants and gems. Prefer the inventory notification, with a bounded
-- fallback for clients that omit it. The normal foreground timeout still owns
-- this wait, including protection from cross-player mouseover requests.
local gearWaitFrame = CreateFrame("Frame", "InspectorGearWaitFrame")
gearWaitFrame:Hide()
local inventoryReadyGUID
local gearWaitElapsed = 0
local GEAR_WAIT_SECONDS = 1

StopGearWait = function()
    gearWaitFrame:Hide()
    inventoryReadyGUID = nil
    gearWaitElapsed = 0
end

local function FinishPendingInspect()
    local guid = InspectorPendingGUID
    if InspectorState ~= "WAITING" or not Inspector_InspectBufferMatches(guid) then return end
    local unit = Inspector_ResolveInspectUnit(guid, InspectorPendingUnit)
    if not unit then return end
    CancelTimeout()
    local data = Inspector_ParseGear(unit)
    InspectorPendingGUID = nil
    InspectorPendingUnit = nil
    if data and data.talentSpec then
        InspectorPendingTalentGUID = nil
        StopTalentRetry()
    else
        StartTalentRetry()
    end
end

gearWaitFrame:SetScript("OnUpdate", function(self, elapsed)
    gearWaitElapsed = gearWaitElapsed + elapsed
    if InspectorState ~= "WAITING" or not InspectorPendingGUID then
        StopGearWait()
    elseif gearWaitElapsed >= GEAR_WAIT_SECONDS then
        FinishPendingInspect()
    end
end)

-- ============================================================
-- CACHE HELPERS & PRUNING
-- ============================================================
function Inspector_CacheGet(guid)
    local entry = InspectorCache[guid]
    if not entry then return nil end
    if (GetTime() - entry.timestamp) > CACHE_TTL then
        InspectorCache[guid] = nil
        return nil
    end
    return entry
end

function Inspector_CachePrune()
    local now = GetTime()
    for guid, entry in pairs(InspectorCache) do
        if not entry.timestamp or (now - entry.timestamp) > CACHE_TTL then
            InspectorCache[guid] = nil
        end
    end
end

function Inspector_CacheClear(guid)
    if guid then
        InspectorCache[guid] = nil
    else
        InspectorCache = {}
    end
end

function Inspector_CacheSet(guid, data)
    data.timestamp = GetTime()
    InspectorCache[guid] = data
    Inspector_CachePrune()
end

-- ============================================================
-- INIT SAVED VARIABLES  (called on ADDON_LOADED)
-- ============================================================
function Inspector_InitSavedVars()
    if type(InspectorDB) ~= "table" then InspectorDB = {} end
    local function Finite(value) return type(value) == "number" and value == value and math.abs(value) < math.huge end
    if type(InspectorDB.ad) == "table" and type(InspectorDB.ad.reserves) ~= "table" and InspectorDB.ad.reserveType then
        local key = ({ ["B+O+P"] = "bop", BoE = "boe", Primo = "primo", Saronites = "primo", SFS = "sfs", Shards = "sfs" })[InspectorDB.ad.reserveType]
        if key then InspectorDB.ad.reserves = { [key] = true } end
    end
    local savedSchemaVersion = tonumber(InspectorDB.schemaVersion) or 0
    if not Finite(savedSchemaVersion) then savedSchemaVersion = 0 end
    local selectionMaps = { selectedSpecs = true, selectedClasses = true, roleCounts = true, reserves = true }
    local function MergeDefaults(src, dst)
        for k, v in pairs(src) do
            if type(v) == "table" then
                if type(dst[k]) ~= "table" then
                    dst[k] = {}
                    MergeDefaults(v, dst[k])
                elseif not selectionMaps[k] then
                    MergeDefaults(v, dst[k])
                end
            elseif dst[k] == nil or type(dst[k]) ~= type(v) then
                dst[k] = v
            end
        end
    end
    MergeDefaults(Inspector_DefaultDB, InspectorDB)

    -- Version 1 limits applicant capture to recent recruitment by default.
    -- Existing values can still be changed from Settings > Recruitment.
    if savedSchemaVersion < 1 then
        InspectorDB.queue.onlyWhenAd = true
    end
    InspectorDB.schemaVersion = math.max(savedSchemaVersion, 1)

    -- SavedVariables may come from older builds or edited profiles.
    local ad = InspectorDB.ad
    ad.interval = Finite(ad.interval) and math.max(30, math.min(3600, math.floor(ad.interval))) or 60
    if ad.maxSize ~= 5 and ad.maxSize ~= 10 and ad.maxSize ~= 25 and ad.maxSize ~= 40 then ad.maxSize = 25 end
    for _, key in ipairs({ "tank", "heal", "mdps", "rdps" }) do
        if ad.roleCounts[key] ~= nil then
            local count = tonumber(ad.roleCounts[key])
            ad.roleCounts[key] = Finite(count) and math.max(0, math.min(40, math.floor(count))) or 0
        end
    end
    for _, map in ipairs({ ad.selectedSpecs, ad.selectedClasses, ad.reserves }) do
        for key, value in pairs(map) do map[key] = (value == true or value == 1) and true or nil end
    end
    for key in pairs(ad.selectedSpecs) do
        local spec = Inspector_RecruitSpecs and Inspector_RecruitSpecs[key]
        if spec and ad.selectedClasses[spec.class] then ad.selectedSpecs[key] = nil end
    end
    if ad.roleNote ~= nil and type(ad.roleNote) ~= "string" then ad.roleNote = nil end
    if ad.roleSpecs ~= nil and type(ad.roleSpecs) ~= "table" then ad.roleSpecs = nil end
    if Inspector_EnsureRecruitNeeds then Inspector_EnsureRecruitNeeds(ad) end
    if Inspector_EnsureRecruitChannels then Inspector_EnsureRecruitChannels(ad) end
    if not Finite(InspectorDB.x) or not Finite(InspectorDB.y) then InspectorDB.x, InspectorDB.y = nil, nil end
    if not Finite(InspectorDB.minimapAngle) then InspectorDB.minimapAngle = 215 end
    InspectorDB.minimapAngle = InspectorDB.minimapAngle % 360
    if Inspector_UI_HasTheme and not Inspector_UI_HasTheme(InspectorDB.theme) then InspectorDB.theme = "default" end
    if InspectorDB.uiDensity ~= "compact" and InspectorDB.uiDensity ~= "comfortable" then InspectorDB.uiDensity = "compact" end

end

function Inspector_InjectInspectButton()
    local parent = InspectPaperDollFrame or InspectFrame
    if not parent then return end

    if not InspectorInspectFrameButton then
        local btn = Inspector_UI_MakeButton(parent, {
            name = "InspectorInspectFrameButton", text = "Inspector", variant = "primary",
            w = 76, h = 24, tooltip = { "Inspector", "Open the gear audit for this player." },
        })

        btn:SetScript("OnClick", function()
            PlaySound("igMainMenuOption")
            if not InspectorFrame and Inspector_CreateFrame then
                Inspector_CreateFrame()
            end
            if InspectorFrame then
                InspectorFrame:Show()
                Inspector_SelectTab(1)
                local unit = InspectFrame and InspectFrame.unit
                if not (unit and UnitExists(unit) and UnitIsPlayer(unit)) then
                    unit = (UnitExists("target") and UnitIsPlayer("target")) and "target" or nil
                end
                if unit then
                    Inspector_TryInspect(unit)
                end
            end
        end)
    end

    if InspectorInspectFrameButton then
        InspectorInspectFrameButton:SetParent(parent)
        InspectorInspectFrameButton:SetSize(76, 24)
        InspectorInspectFrameButton:ClearAllPoints()
        if InspectWristSlot then
            InspectorInspectFrameButton:SetPoint("TOPLEFT", InspectWristSlot, "BOTTOMLEFT", 1, -6)
        else
            InspectorInspectFrameButton:SetPoint("TOPLEFT", parent, "TOPLEFT", 22, -406)
        end
        InspectorInspectFrameButton:Show()
    end
end

-- ============================================================
-- PARSE GEAR  (called after INSPECT_READY or self-inspect)
-- Reads all gear slots, calculates GearScore + PvP + Audit, updates UI.
-- ============================================================
function Inspector_ParseGear(unitToken, previousData, refreshInventory)
    if not unitToken or Inspector_IsMouseoverUnit(unitToken) or not UnitExists(unitToken) then return end
    local selectedGUID = UnitGUID(unitToken)
    if not Inspector_IsSelectedInspectGUID(selectedGUID) then return end
    if previousData then
        if previousData.guid ~= selectedGUID then return end
    end
    if (not previousData or refreshInventory) and not UnitIsUnit(unitToken, "player")
        and not Inspector_InspectBufferMatches(selectedGUID) then
        return
    end

    -- 1. GearScore calculation
    local totalGS, avgIlvl, slotScores, itemCount, scoreAvailable =
        Inspector_CalculateScore(unitToken, not refreshInventory and previousData or nil)

    -- Item metadata can arrive after INSPECT_READY. Track missing item IDs so
    -- the whole score and audit can be recalculated when the cache fills.
    local pendingItemIds = {}
    local pendingItemCount = 0
    for _, slotId in ipairs(Inspector_GSSlotIds) do
        local slot = slotScores and slotScores[slotId]
        if slot and slot.link and not GetItemInfo(slot.link) then
            local parsed = Inspector_ParseItemLink(slot.link)
            local itemId = parsed and parsed.itemId
            if itemId and itemId > 0 and not pendingItemIds[itemId] then
                pendingItemIds[itemId] = true
                pendingItemCount = pendingItemCount + 1
            end
        end
    end

    -- 2. PvP scan
    local pvpData, totalResil, pvpCount, equippedCount, totalBaseResil, totalGemResil =
        Inspector_ScanPvP(unitToken, slotScores)

    local pvpItems = {}
    if pvpData and slotScores then
        for _, slotId in ipairs(Inspector_GSSlotIds) do
            local p = pvpData[slotId]
            local s = slotScores[slotId]
            if p and p.isPvP and s and s.link then
                table.insert(pvpItems, { link = s.link, resil = p.resilience or 0, slotId = slotId })
            end
        end
    end

    -- 3. Audit enchants & gems
    local auditData, missingEnchants, missingGems, totalSockets, totalEnchantable, missingEnchantSlots, missingGemSlots, lowTierGems, lowTierGemSlots =
        Inspector_AuditAllGear(unitToken, slotScores,
            previousData and previousData.playerClass,
            previousData and previousData.playerLevel)


    -- 5. Collect player metadata
    local playerName        = previousData and previousData.playerName or UnitName(unitToken)
    local _, livePlayerClass = UnitClass(unitToken)
    local playerClass       = previousData and previousData.playerClass or livePlayerClass
    local playerLevel       = previousData and previousData.playerLevel or UnitLevel(unitToken)
    local faction           = previousData and previousData.faction or UnitFactionGroup(unitToken)
    local guid              = UnitGUID(unitToken)
    local guildName         = previousData and previousData.guildName or GetGuildInfo(unitToken)
    local talentSpec        = previousData and previousData.talentSpec or Inspector_GetTalentSpec(unitToken)

    InspectorActiveGUID = guid
    InspectorActiveUnit = unitToken

    -- 6. Build complete result data
    local data = {
        gs                  = totalGS,
        scoreAvailable      = scoreAvailable,
        avgIlvl             = avgIlvl,
        itemCount           = itemCount,
        slotScores          = slotScores,
        tierSets            = Inspector_CountTierPieces and Inspector_CountTierPieces(slotScores, playerClass),
        pvpData             = pvpData,
        totalResil          = totalResil,
        totalBaseResil      = totalBaseResil,
        totalGemResil       = totalGemResil,
        pvpCount            = pvpCount,
        equippedCount       = equippedCount,
        pvpItems            = pvpItems,
        auditData           = auditData,
        missingEnchants     = missingEnchants,
        missingGems         = missingGems,
        totalSockets        = totalSockets,
        totalEnchantable    = totalEnchantable,
        missingEnchantSlots = missingEnchantSlots,
        missingGemSlots     = missingGemSlots,
        lowTierGems         = lowTierGems,
        lowTierGemSlots     = lowTierGemSlots,
        playerName          = playerName,
        playerClass         = playerClass,
        playerLevel         = playerLevel,
        faction             = faction,
        guildName           = guildName,
        talentSpec          = talentSpec,
        unitToken           = unitToken,
        guid                = guid,
        pendingItemIds      = pendingItemIds,
        pendingItemCount    = pendingItemCount,
        isPartial           = pendingItemCount > 0,
    }


    -- 7. Cache and display
    if guid then Inspector_CacheSet(guid, data) end
    if Inspector_Achievements_Request then
        data.achievements = Inspector_Achievements_Request(unitToken)
    end
    InspectorState = "READY"

    Inspector_UpdateDisplay(data)
    if data.isPartial then
        Inspector_SetStatus(string.format("|cffffff00Partial data: waiting for %d item detail%s.|r",
            pendingItemCount, pendingItemCount == 1 and "" or "s"))
        if Inspector_Applicants_SetStatus then
            Inspector_Applicants_SetStatus(playerName, "INSPECTING")
        end
    else
        Inspector_SetStatus("|cff70d09eDone.|r")
        if Inspector_Applicants_SetStatus then
            Inspector_Applicants_SetStatus(playerName, "INSPECTED")
        end
    end
    Inspector_EnableButton(true)
    return data
end

-- ============================================================
-- TRY INSPECT  - main entry point for inspect buttons
-- ============================================================
function Inspector_TryInspect(unitToken, forceRefresh, adoptBlizzardRequest)
    if not unitToken or Inspector_IsMouseoverUnit(unitToken) then return false end
    if not UnitExists(unitToken) or not UnitIsPlayer(unitToken) then
        Inspector_SetStatus("|cffff0000No valid player target.|r")
        return false
    end
    local requestedGUID = UnitGUID(unitToken)
    if not requestedGUID then return false end
    local supersededRequest = InspectorState == "WAITING" and InspectorPendingGUID
        and InspectorPendingGUID ~= requestedGUID

    -- If already waiting for the SAME unit, wait for response unless forceRefresh
    if InspectorState == "WAITING" then
        if not forceRefresh and requestedGUID == InspectorPendingGUID then
            Inspector_SetStatus("|cffffff00Already inspecting, please wait...|r")
            return true
        else
            local pendingUnit = Inspector_ResolveInspectUnit(InspectorPendingGUID, InspectorPendingUnit)
            local pendingName = pendingUnit and UnitExists(pendingUnit) and UnitName(pendingUnit)
            if pendingName and Inspector_Applicants_SetStatus then
                Inspector_Applicants_SetStatus(pendingName, "NEW")
            end
            CancelTimeout()
            StopTalentRetry()
            InspectorState = "IDLE"
            InspectorPendingGUID = nil
            InspectorPendingUnit = nil
            InspectorPendingTalentGUID = nil
            Inspector_EnableButton(true)
        end
    end

    -- Self-inspect: no NotifyInspect needed, all data immediately available
    if unitToken == "player" or UnitIsUnit(unitToken, "player") then
        InspectorPendingTalentGUID = nil
        StopTalentRetry()
        StopGearWait()
        Inspector_LockInspectUnit("player")
        if forceRefresh and Inspector_Achievements_Invalidate then Inspector_Achievements_Invalidate(requestedGUID) end
        InspectorState = "WAITING"
        Inspector_SetStatus("|cffffff00Inspecting self...|r")
        Inspector_EnableButton(false)
        Inspector_ParseGear("player")
        return true
    end

    -- Combat advisory
    if InCombatLockdown() then
        Inspector_SetStatus("|cffffff00In combat - inspect may be delayed.|r")
    end

    -- Range check (~28 yards)
    if not CheckInteractDistance(unitToken, 1) then
        Inspector_SetStatus("|cffff0000Out of range (~28 yards required).|r")
        return false
    end

    -- Permission check
    if not CanInspect(unitToken) then
        Inspector_SetStatus("|cffff0000Cannot inspect this target.|r")
        return false
    end

    -- Check cache before sending a network packet unless forceRefresh is requested
    local guid = UnitGUID(unitToken)
    local hasPartialCache = false
    if guid and not forceRefresh then
        local cached = Inspector_CacheGet(guid)
        if cached then
            if not cached.isPartial then
                InspectorPendingTalentGUID = nil
                StopTalentRetry()
                StopGearWait()
                Inspector_LockInspectUnit(unitToken)
                InspectorState = "READY"
                InspectorActiveGUID = guid
                InspectorActiveUnit = unitToken
                cached.unitToken = unitToken
                if Inspector_Achievements_Request then cached.achievements = Inspector_Achievements_Request(unitToken) end
                Inspector_UpdateDisplay(cached)
                Inspector_SetStatus("|cff888888[Cached]|r |cff70d09eDone.|r")
                Inspector_EnableButton(true)
                if Inspector_Applicants_SetStatus then
                    Inspector_Applicants_SetStatus(cached.playerName or UnitName(unitToken), "INSPECTED")
                end
                return true
            end
            hasPartialCache = true
        end
    end

    -- Global inspect network rate-limit check (minimum 1.2s between CMSG_INSPECT packets)
    local now = GetTime()
    local adoptedRequest = adoptBlizzardRequest and Inspector_CanAdoptInspectRequest(unitToken)
    local elapsedSinceLast = now - (InspectorLastInspectPacketTime or 0)
    if not adoptedRequest and InspectorLastInspectPacketTime and elapsedSinceLast < 1.2 then
        Inspector_SetStatus(string.format("|cffffff00Inspect cooldown (%.1fs remaining)...|r", 1.2 - elapsedSinceLast))
        return false
    end
    if guid and (forceRefresh or hasPartialCache) then Inspector_CacheClear(guid) end
    if guid and forceRefresh and Inspector_Achievements_Invalidate then Inspector_Achievements_Invalidate(guid) end
    StopTalentRetry()
    StopGearWait()
    Inspector_LockInspectUnit(unitToken, supersededRequest)

    -- All checks passed - fire inspect request
    InspectorPendingGUID       = guid
    InspectorPendingUnit       = unitToken
    InspectorPendingTalentGUID = guid
    InspectorState             = "WAITING"

    Inspector_SetStatus("|cffffff00Inspecting " .. (UnitName(unitToken) or "target") .. "...|r")
    Inspector_EnableButton(false)

    if not adoptedRequest then NotifyInspect(unitToken) end
    StartTimeout()
    return true
end

-- ============================================================
-- EVENT FRAME
-- ============================================================
local eventFrame = CreateFrame("Frame", "InspectorEventFrame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("INSPECT_READY")
eventFrame:RegisterEvent("INSPECT_TALENT_READY")
eventFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
eventFrame:RegisterEvent("UNIT_INVENTORY_CHANGED")
eventFrame:RegisterEvent("RAID_ROSTER_UPDATE")
eventFrame:RegisterEvent("PARTY_MEMBERS_CHANGED")

eventFrame:SetScript("OnEvent", function(self, event, ...)
    -- -- Addon loaded ----------------------------------------
    if event == "ADDON_LOADED" then
        local addonName = ...
        if addonName == "Inspector" then
            Inspector_InitSavedVars()
            -- Colours are read while widgets are built, so apply the theme first.
            if Inspector_UI_ApplyTheme then Inspector_UI_ApplyTheme(InspectorDB.theme) end
            if Inspector_CreateFrame then
                Inspector_CreateFrame()
            else
                DEFAULT_CHAT_FRAME:AddMessage("|cfff67887[Inspector] UI failed to load. Try /reload.|r")
            end
            if IsAddOnLoaded("Blizzard_InspectUI") then
                Inspector_InjectInspectButton()
            end
        elseif addonName == "Blizzard_InspectUI" then
            Inspector_InjectInspectButton()
        end


    -- -- Inspect data or talent data ready -------------------
    elseif event == "INSPECT_READY" or event == "INSPECT_TALENT_READY" then
        local guid = ...
        local pendingGuid = InspectorPendingGUID or InspectorPendingTalentGUID
        -- Events from tooltip addons must never choose a player or refresh a
        -- completed snapshot. Only an explicit pending request may read data.
        local unit = Inspector_ResolveInspectUnit(pendingGuid, InspectorPendingUnit or InspectorActiveUnit)
        -- Some clients fire both ready events. Validate duplicate replies too,
        -- so an owned duplicate does not invalidate a later inventory update.
        local expectedGuid = pendingGuid or (InspectorState == "READY" and InspectorActiveGUID)
        local accepted = Inspector_AcceptInspectReady(guid, expectedGuid)

        if pendingGuid and unit and accepted then
            local unitGUID = UnitGUID(unit)
            if InspectorState == "WAITING" and InspectorPendingGUID == unitGUID then
                if inventoryReadyGUID == unitGUID then
                    FinishPendingInspect()
                elseif not gearWaitFrame:IsShown() then
                    gearWaitElapsed = 0
                    gearWaitFrame:Show()
                    Inspector_SetStatus("|cffffff00Waiting for gems and enchants...|r")
                end
            end

            -- Read talents only while the accepted buffer belongs to our GUID.
            if event == "INSPECT_TALENT_READY" or InspectorPendingTalentGUID then
                local specStr = Inspector_GetTalentSpec(unit)
                if specStr and unitGUID and InspectorCache and InspectorCache[unitGUID] then
                    InspectorCache[unitGUID].talentSpec = specStr
                    if InspectorActiveGUID == unitGUID and InspectorFrame and InspectorFrame:IsShown() then
                        Inspector_UpdateDisplay(InspectorCache[unitGUID])
                    end
                    InspectorPendingTalentGUID = nil
                    StopTalentRetry()
                else
                    StartTalentRetry()
                end
            end
        end

    -- Inventory can arrive before or after the talent packet. Only read live
    -- equipment while the selected player's request still owns the buffer.
    -- Metadata-only retries below continue to use captured links instead.
    elseif event == "UNIT_INVENTORY_CHANGED" then
        local eventUnit = ...
        if eventUnit and not Inspector_IsMouseoverUnit(eventUnit) then
            local guid = UnitGUID(eventUnit)
            if guid and Inspector_IsSelectedInspectGUID(guid)
                and not Inspector_InspectRequestWasInterrupted(guid) then
                if InspectorState == "WAITING" and InspectorPendingGUID == guid then
                    inventoryReadyGUID = guid
                    FinishPendingInspect()
                elseif InspectorState == "READY" and InspectorActiveGUID == guid
                    and Inspector_InspectBufferMatches(guid) then
                    local cached = InspectorCache[guid]
                    if cached then Inspector_ParseGear(eventUnit, cached, true) end
                end
            end
        end

    -- -- Raid roster / group updated -------------------------
    elseif event == "RAID_ROSTER_UPDATE" or event == "PARTY_MEMBERS_CHANGED" then
        if Inspector_Inspector_UpdateRaidGroups then Inspector_Inspector_UpdateRaidGroups() end
        if Inspector_Advertiser_UpdateUI then Inspector_Advertiser_UpdateUI() end

    -- -- Item info received: retry pending items -------------
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        local itemId = ...
        if itemId then
            local cached = InspectorActiveGUID and InspectorCache[InspectorActiveGUID]
            local unit = Inspector_ResolveInspectUnit(InspectorActiveGUID, InspectorActiveUnit)
            if InspectorState ~= "WAITING" and cached and cached.isPartial
                and Inspector_IsSelectedInspectGUID(cached.guid)
                and cached.pendingItemIds and cached.pendingItemIds[itemId]
                and unit and UnitExists(unit) and UnitGUID(unit) == InspectorActiveGUID then
                Inspector_ParseGear(unit, cached)
            end
        end
    end
end)

-- ============================================================
-- SLASH COMMANDS:  /inspector, /ins
-- Subcommands:
--   /ins             -> toggle main window
--   /ins config      -> open settings tab
--   /ins details     -> open details & audit tab
--   /ins achievements -> open raid achievements tab
--   /ins target      -> inspect current target
--   /ins raid        -> open the raid group manager
--   /ins move <1-8>  -> move inspected player to raid group
-- ============================================================
local function HandleSlashCmd(msg)
    if not InspectorFrame then return end

    msg = msg and string.lower((msg:gsub("^%s*(.-)%s*$", "%1"))) or ""

    local moveCmd, moveGroup = msg:match("^(move)%s+(%d+)$")
    if moveCmd and moveGroup then
        local gNum = tonumber(moveGroup)
        if gNum and gNum >= 1 and gNum <= 8 then
            Inspector_MovePlayerToRaidGroup(gNum)
            return
        end
    end

    if msg == "config" or msg == "settings" or msg == "menu" or msg == "opt" then
        InspectorFrame:Show()
        Inspector_SelectTab(5)
    elseif msg == "ad" or msg == "recruit" or msg == "advertiser" or msg == "lfm" then
        InspectorFrame:Show()
        Inspector_SelectTab(4)
    elseif msg == "queue" or msg == "applicants" or msg == "apps" or msg == "app" then
        InspectorFrame:Show()
        if Inspector_Shell_ActivateModule then Inspector_Shell_ActivateModule("applicants") end
    elseif msg == "raid" or msg == "groups" or msg == "roster" then
        Inspector_Shell_ActivateModule("raid")
    elseif msg == "broadcast" or msg == "ad now" then
        Inspector_BroadcastNow()
    elseif msg == "ad start" then
        Inspector_StartAdTimer()
    elseif msg == "ad stop" then
        Inspector_StopAdTimer()
    elseif msg == "details" or msg == "audit" or msg == "gems" or msg == "enchants" then
        InspectorFrame:Show()
        Inspector_SelectTab(2)
    elseif msg == "achievements" or msg == "achievement" or msg == "ach" or msg == "raids" or msg == "pvp" then
        InspectorFrame:Show()
        Inspector_SelectTab(3)
    elseif msg == "report" or msg == "reportdlg" or msg == "reportdialog" then
        Inspector_OpenReportDialog()
    elseif msg == "report whisper" or msg == "reportw" then
        Inspector_SendReport("WHISPER")
    elseif msg == "reportgroup" or msg == "reportparty" or msg == "reportraid" or msg == "report party" or msg == "report raid" then
        Inspector_SendReport("GROUP")
    elseif msg == "reject" then
        Inspector_RejectPlayer(false)
    elseif msg == "rejectkick" or msg == "kick" then
        Inspector_RejectPlayer(true)
    elseif msg == "target" then
        InspectorFrame:Show()
        Inspector_SelectTab(1)
        Inspector_TryInspect("target")
    elseif msg == "minimap" or msg == "map" then
        InspectorDB.showMinimap = not InspectorDB.showMinimap
        if Inspector_ToggleMinimapButton then
            Inspector_ToggleMinimapButton(InspectorDB.showMinimap)
        end
    elseif msg == "help" then
        local chat = DEFAULT_CHAT_FRAME or ChatFrame1
        if chat then
            chat:AddMessage("|cfff4d35e[Inspector Suite]|r Commands:")
            chat:AddMessage("  |cffffffff/ins|r - Toggle main window")
            chat:AddMessage("  |cffffffff/ins target|r - Inspect current target")
            chat:AddMessage("  |cffffffff/ins details|r - Open Gear & Gem Audit tab")
            chat:AddMessage("  |cffffffff/ins achievements|r - Open Raid Achievements tab")
            chat:AddMessage("  |cffffffff/ins ad|r - Open Raid Advertiser tab")
            chat:AddMessage("  |cffffffff/ins raid|r - Open raid group manager")
            chat:AddMessage("  |cffffffff/ins config|r - Open Settings tab")
            chat:AddMessage("  |cffffffff/ins minimap|r - Toggle minimap button")
            chat:AddMessage("  |cffffffff/ins move <1-8>|r - Move player to raid group")
        end
    else
        if InspectorFrame:IsShown() then
            InspectorFrame:Hide()
        else
            InspectorFrame:Show()
            Inspector_SelectTab(1)
            if UnitExists("target") and UnitIsPlayer("target") then
                Inspector_TryInspect("target")
            end
        end
    end
end

SlashCmdList["INSPECTOR"] = HandleSlashCmd
SLASH_INSPECTOR1 = "/inspector"
SLASH_INSPECTOR2 = "/ins"
