-------------------------------------------------------------------------------
--                         Inspector_Advertiser.lua                          --
-- Automated & Manual Raid/Group Recruitment Advertiser for WoW 3.3.5a.      --
-- Supports /yell for city hubs, dynamic channel resolution for /global,     --
-- B+O+P reserve notices, live group counts, anti-spam timer, and presets.   --
-------------------------------------------------------------------------------



-- ============================================================
-- CHAT SEND QUEUE
-- Keep each submitted line within the legacy chat byte limit and pace
-- multi-channel or multi-part broadcasts to avoid bursts.
-- ============================================================
local CHAT_MESSAGE_LIMIT = 230
local CHAT_SEND_INTERVAL = 1.25
local MAX_QUEUED_CHAT_LINES = 24
local chatSendQueue = {}
local chatSendElapsed = CHAT_SEND_INTERVAL
local chatSendFrame = CreateFrame("Frame", "InspectorChatSendFrame")
chatSendFrame:Hide()

local function SplitChatMessage(text)
    local parts = {}
    local chunk = ""
    for word in text:gmatch("%S+") do
        if #word > CHAT_MESSAGE_LIMIT then
            return nil, "Message contains a word longer than the chat limit"
        end
        if chunk == "" then
            chunk = word
        elseif #chunk + #word + 1 <= CHAT_MESSAGE_LIMIT then
            chunk = chunk .. " " .. word
        else
            table.insert(parts, chunk)
            chunk = word
        end
    end
    if chunk ~= "" then table.insert(parts, chunk) end
    return parts
end

chatSendFrame:SetScript("OnUpdate", function(self, elapsed)
    chatSendElapsed = chatSendElapsed + elapsed
    if chatSendElapsed < CHAT_SEND_INTERVAL then return end
    chatSendElapsed = 0

    local queued = table.remove(chatSendQueue, 1)
    if queued then
        local ok, err = pcall(SendChatMessage, queued.message, queued.chatType, nil, queued.target)
        if not ok then
            local chat = DEFAULT_CHAT_FRAME or ChatFrame1
            if chat then
                chat:AddMessage("|cffff3322[Inspector]|r Chat submission failed: " .. tostring(err))
            end
        end
    end

    if #chatSendQueue == 0 then self:Hide() end
end)

function Inspector_SafeSendChatMessage(msg, chatType, target)
    if type(msg) ~= "string" or msg == "" then return false, "Empty message" end

    -- Remove UI markup before submitting, then normalize whitespace. Preserve
    -- ordinary punctuation, including hyphens, exactly as written.
    local clean = msg:gsub("|[cC]%x%x%x%x%x%x%x%x", "")
        :gsub("|[rR]", "")
        :gsub("|H.-|h(.-)|h", "%1")
        :gsub("|", "")
        :gsub("%s+", " ")
        :match("^%s*(.-)%s*$")
    if clean == "" then return false, "Empty message" end

    local parts, splitError = SplitChatMessage(clean)
    if not parts then return false, splitError end
    if #chatSendQueue + #parts > MAX_QUEUED_CHAT_LINES then
        return false, "Chat queue is full; wait for pending messages to send"
    end

    if #chatSendQueue == 0 then chatSendElapsed = CHAT_SEND_INTERVAL end
    for _, part in ipairs(parts) do
        table.insert(chatSendQueue, { message = part, chatType = chatType, target = target })
    end
    chatSendFrame:Show()
    return true, "Queued for submission"
end

-- ============================================================
-- PRESET RECRUITMENT TEMPLATES
-- Includes B+O+P (BoE, Orbs, Patterns) reserves
-- ============================================================
Inspector_AdPresets = {
    {
        name           = "ICC 25 Normal",
        raidName       = "ICC 25 Normal",
        maxSize        = 25,
        minGS          = "5.5k+",
        roles          = "LF 1 Tank (BDK/Prot Pala), 2 Heals (Hpal/Rsham/Disc), 4 RDPS (Fire/Boomie)",
        reserveType    = "B+O+P",
        reserves       = { bop = true },
        customRes      = "",
        expReq         = "",
        requireDiscord = true,
        roleCounts     = { tank = 1, heal = 2, mdps = 0, rdps = 4 },
        selectedSpecs  = { bdk = true, ppala = true, hpala = true, rsham = true, disco = true, fmage = true, boomy = true },
    },
    {
        name           = "ICC 25 Heroic",
        raidName       = "ICC 25 Heroic",
        maxSize        = 25,
        minGS          = "5.8k+",
        roles          = "LF 2 Heals (Hpal/Rsham), 3 RDPS (Demo/Boomie/Affli)",
        reserveType    = "SFS",
        reserves       = { boe = true, sfs = true },
        customRes      = "",
        expReq         = "",
        requireDiscord = true,
        roleCounts     = { tank = 0, heal = 2, mdps = 0, rdps = 3 },
        selectedSpecs  = { hpala = true, rsham = true, demo = true, boomy = true, affli = true },
    },
    {
        name           = "ICC 10 Fast",
        raidName       = "ICC 10 Fast",
        maxSize        = 10,
        minGS          = "5.2k+",
        roles          = "LF 1 Tank (BDK/Prot War), 1 Heal (Hpal/Rsham), 2 RDPS (Fire/Spriest)",
        reserveType    = "None",
        reserves       = { boe = false, sfs = false, primo = false, bop = false },
        customRes      = "",
        expReq         = "",
        requireDiscord = false,
        roleCounts     = { tank = 1, heal = 1, mdps = 0, rdps = 2 },
        selectedSpecs  = { bdk = true, pwar = true, hpala = true, rsham = true, fmage = true, spriest = true },
    },
    {
        name           = "ToC / TOGC 25",
        raidName       = "ToC 25 Man",
        maxSize        = 25,
        minGS          = "5.0k+",
        roles          = "LF 1 Tank (Prot Pala/BDK), 2 Heals (Hpal/Rsham), 3 DPS",
        reserveType    = "None",
        reserves       = { boe = false, primo = false, sfs = false, bop = false },
        customRes      = "",
        expReq         = "",
        requireDiscord = false,
        roleCounts     = { tank = 1, heal = 2, mdps = 1, rdps = 2 },
        selectedSpecs  = { ppala = true, bdk = true, hpala = true, rsham = true },
    },
    {
        name           = "VoA 25 Spec Run",
        raidName       = "VoA 25",
        maxSize        = 25,
        minGS          = "5.0k+",
        roles          = "LF All (Spec Run - 1 per spec)",
        reserveType    = "None",
        reserves       = { boe = false, sfs = false, primo = false, bop = false },
        customRes      = "",
        expReq         = "",
        requireDiscord = false,
        roleCounts     = { tank = 0, heal = 0, mdps = 0, rdps = 0 },
        selectedSpecs  = {},
    },
    {
        name           = "Daily HC Dungeon",
        raidName       = "Daily Heroic",
        maxSize        = 5,
        minGS          = "4.0k+",
        roles          = "LF 1 Tank, 1 Heal",
        reserveType    = "None",
        reserves       = { boe = false, sfs = false, primo = false, bop = false },
        customRes      = "",
        expReq         = "",
        requireDiscord = false,
        roleCounts     = { tank = 1, heal = 1, mdps = 0, rdps = 0 },
        selectedSpecs  = {},
    },
}

-- ============================================================
-- CHANNEL RESOLUTION HELPER
-- Resolves channel numbers from names like "global", "world", "trade"
-- ============================================================
function Inspector_ResolveChannel(channelQuery)
    if not channelQuery or channelQuery == "" then return nil, nil end

    -- Check if directly given a channel number (e.g. 4 for LFG)
    local num = tonumber(channelQuery)
    if num and num > 0 and num <= 20 then
        local id, name = GetChannelName(num)
        if id and id > 0 then
            return id, name
        end
    end

    -- Look up by channel name directly
    local id, name = GetChannelName(channelQuery)
    if id and id > 0 then
        return id, name
    end

    -- Search through player's joined channels list
    local list = { GetChannelList() }
    for i = 1, #list, 3 do
        local cId   = list[i]
        local cName = list[i + 1]
        if cName and string.lower(cName) == string.lower(channelQuery) then
            return cId, cName
        end
    end

    return nil, nil
end

-- ============================================================
-- GET CURRENT GROUP SIZES
-- Returns: currentMembers, groupCap (10 or 25)
-- ============================================================
function Inspector_GetGroupCounts()
    local adCap = (InspectorDB and InspectorDB.ad and InspectorDB.ad.maxSize) or 25
    local numRaid = GetNumRaidMembers()
    if numRaid > 0 then
        return numRaid, adCap, "Raid"
    end

    local numParty = GetNumPartyMembers()
    if numParty > 0 then
        local cap = (adCap > 5) and adCap or 5
        return numParty + 1, cap, "Party"
    end

    return 1, adCap, "Solo"
end

-- ============================================================
-- FORMAT RESERVE TEXT
-- Handles B+O+P (BoE, Orbs, Patterns) explicitly
-- ============================================================
function Inspector_GetReserveText()
    local ad = InspectorDB and InspectorDB.ad
    if not ad then return "" end

    local res = ad.reserves
    local items = {}

    -- Backwards compatibility with old single-string reserveType
    if not res and ad.reserveType then
        res = {}
        if ad.reserveType == "B+O+P" then res.bop = true
        elseif ad.reserveType == "BoE" then res.boe = true
        elseif ad.reserveType == "Primo" or ad.reserveType == "Saronites" then res.primo = true
        elseif ad.reserveType == "SFS" or ad.reserveType == "Shards" then res.sfs = true
        end
        ad.reserves = res
    end

    if res then
        if res.bop then table.insert(items, "B+O+P") end
        if res.boe then table.insert(items, "BoE") end
        if res.sfs then table.insert(items, "SFS") end
        if res.primo then table.insert(items, "Primo") end
    end

    local custom = ad.customRes and ad.customRes:match("^%s*(.-)%s*$")
    if custom and custom ~= "" then
        table.insert(items, custom)
    end

    if #items > 0 then
        return string.format("(%s Ress)", table.concat(items, " + "))
    end
    return ""
end

-- ============================================================
-- FORMAT ADVERTISER MESSAGE
-- Evaluates dynamic tags: {raid}, {gs}, {roles}, {count}, {cur},
-- {max}, {res}, {achiev}, {discord}
-- ============================================================
function Inspector_FormatAdvertiserMessage()
    local ad = InspectorDB and InspectorDB.ad
    if not ad then return "" end

    -- Custom overridden message takes priority if user edited preview directly
    if ad.useCustomText and ad.customMessage and ad.customMessage ~= "" then
        return ad.customMessage
    end

    local cur, max = Inspector_GetGroupCounts()
    local raidName = ad.raidName or "ICC 25"
    local minGS    = ad.minGS or "5.5k+"
    local roles    = ad.roles or "LF All"
    local expReq   = ad.expReq or ""
    local resText  = Inspector_GetReserveText()

    local parts = {}
    table.insert(parts, string.format("[%s]", raidName))

    if ad.includeRoster ~= false then
        table.insert(parts, string.format("(%d/%d)", cur, max))
    end

    if roles ~= "" then
        table.insert(parts, roles)
    end

    if minGS and minGS ~= "" then
        local trimmed = minGS:match("^%s*(.-)%s*$")
        if trimmed and trimmed ~= "" then
            if trimmed:lower():find("^min%s*") then
                table.insert(parts, trimmed)
            else
                table.insert(parts, "Min " .. trimmed)
            end
        end
    end

    if expReq ~= "" then
        table.insert(parts, expReq)
    end

    if resText ~= "" then
        table.insert(parts, resText)
    end

    if ad.requireDiscord then
        table.insert(parts, "Discord Required")
    end

    table.insert(parts, "/w me spec+GS")

    return table.concat(parts, " - ")
end

-- ============================================================
-- BROADCAST DISPATCHER
-- Sends formatted message to selected channels (YELL, GLOBAL, TRADE)
-- ============================================================
function Inspector_BroadcastNow(customText)
    local ad = InspectorDB and InspectorDB.ad
    if not ad then return false, "No settings" end

    local text = customText or Inspector_FormatAdvertiserMessage()
    if not text or text == "" then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff3322[Inspector]|r Recruitment message is empty.")
        return false, "Empty message"
    end

    local sentChannels = {}
    local anySuccess   = false

    -- 1. City / Hub /yell
    if ad.sendYell then
        local ok, err = Inspector_SafeSendChatMessage(text, "YELL")
        if ok then
            table.insert(sentChannels, "|cffff3333YELL|r")
            anySuccess = true
        else
            DEFAULT_CHAT_FRAME:AddMessage("|cffff3322[Inspector] Failed to Yell: " .. tostring(err) .. "|r")
        end
    end

    -- 2. Global Channel (e.g. "global", "world", "LookingForGroup")
    if ad.sendGlobal then
        local gName = ad.globalChannel or "global"
        local chanId, resolvedName = Inspector_ResolveChannel(gName)
        if not chanId then
            -- Automatic fallback detection across standard WotLK server channels
            for _, fallbackName in ipairs({ "global", "world", "LookingForGroup", "lfg" }) do
                chanId, resolvedName = Inspector_ResolveChannel(fallbackName)
                if chanId then
                    ad.globalChannel = fallbackName
                    break
                end
            end
        end

        if chanId then
            local ok, err = Inspector_SafeSendChatMessage(text, "CHANNEL", chanId)
            if ok then
                table.insert(sentChannels, string.format("|cfff4d35e[%d. %s]|r", chanId, resolvedName or gName))
                anySuccess = true
            else
                DEFAULT_CHAT_FRAME:AddMessage(string.format("|cffff3322[Inspector] Failed to send to %s: %s|r", resolvedName or gName, tostring(err)))
            end
        else
            DEFAULT_CHAT_FRAME:AddMessage("|cffff8800[Inspector] Could not find global/world channel. Ensure you have joined /global, /world, or /join LookingForGroup.|r")
        end
    end

    -- 3. Trade Channel (in cities)
    if ad.sendTrade then
        local tId, tName = Inspector_ResolveChannel("Trade")
        if tId then
            local ok, err = Inspector_SafeSendChatMessage(text, "CHANNEL", tId)
            if ok then
                table.insert(sentChannels, string.format("|cff70d09e[%d. Trade]|r", tId))
                anySuccess = true
            end
        end
    end

    if anySuccess then
        InspectorLastAdTime = GetTime()
        DEFAULT_CHAT_FRAME:AddMessage(string.format("|cfff4d35e[Inspector]|r Queued recruitment for: %s", table.concat(sentChannels, ", ")))
        return true
    else
        DEFAULT_CHAT_FRAME:AddMessage("|cffff3322[Inspector]|r No channels were active to broadcast. Check Yell or Global channel settings.")
        return false, "No active channels"
    end
end

-- ============================================================
-- ADVERTISER TIMER FRAME (OnUpdate)
-- Controls recurring broadcast intervals, combat safety, and full group stop
-- ============================================================
local adTimerFrame   = CreateFrame("Frame", "InspectorAdTimerFrame", UIParent)
adTimerFrame:Hide()

local elapsedSinceAd = 0
local elapsedSinceAdUI = 0
local isAdvertising  = false

function Inspector_IsAdvertising()
    return isAdvertising
end

function Inspector_GetAdCountdown()
    local interval = (InspectorDB and InspectorDB.ad and InspectorDB.ad.interval) or 60
    if interval < 30 then interval = 30 end
    local remaining = math.max(0, interval - elapsedSinceAd)
    return remaining, interval
end

function Inspector_StartAdTimer()
    local ad = InspectorDB and InspectorDB.ad
    if not ad then return end

    if InCombatLockdown() then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff8800[Inspector]|r Cannot start advertiser while in combat.")
        return
    end

    -- Initial broadcast immediately on start
    local ok = Inspector_BroadcastNow()
    if not ok then return end

    isAdvertising  = true
    elapsedSinceAd = 0
    elapsedSinceAdUI = 0
    adTimerFrame:Show()

    if Inspector_UpdateAdvertiserUI then
        Inspector_UpdateAdvertiserUI()
    end
end

function Inspector_StopAdTimer()
    isAdvertising  = false
    elapsedSinceAd = 0
    elapsedSinceAdUI = 0
    adTimerFrame:Hide()

    if Inspector_UpdateAdvertiserUI then
        Inspector_UpdateAdvertiserUI()
    end
end

adTimerFrame:SetScript("OnUpdate", function(self, elapsed)
    if not isAdvertising then
        self:Hide()
        return
    end

    -- Pause ticking while in combat
    if InCombatLockdown() then
        return
    end

    local ad = InspectorDB and InspectorDB.ad
    local interval = (ad and ad.interval) or 60
    if interval < 30 then interval = 30 end

    elapsedSinceAd = elapsedSinceAd + elapsed
    elapsedSinceAdUI = elapsedSinceAdUI + elapsed

    -- The timer display and full-group check only need one-second resolution.
    if elapsedSinceAdUI >= 1 then
        elapsedSinceAdUI = elapsedSinceAdUI % 1
        if ad and ad.autoStopOnFull then
            local cur, max = Inspector_GetGroupCounts()
            if cur >= max and max > 1 then
                Inspector_StopAdTimer()
                DEFAULT_CHAT_FRAME:AddMessage(string.format("|cfff4d35e[Inspector]|r Group is full (%d/%d)! Auto-stopped advertising.", cur, max))
                return
            end
        end
        if Inspector_UpdateAdvertiserCountdown then
            Inspector_UpdateAdvertiserCountdown()
        end
    end

    if elapsedSinceAd >= interval then
        elapsedSinceAd = 0
        Inspector_BroadcastNow()
    end
end)

-- ============================================================
-- PRESET APPLIER
-- ============================================================
function Inspector_ApplyAdPreset(index)
    local presets = Inspector_AdPresets or {}
    local p = presets[index]
    if not p or not InspectorDB or not InspectorDB.ad then return end

    local ad = InspectorDB.ad
    ad.presetIndex    = index
    ad.raidName       = p.raidName
    ad.maxSize        = p.maxSize
    ad.minGS          = p.minGS
    ad.roles          = p.roles
    ad.reserveType    = p.reserveType
    ad.customRes      = p.customRes
    ad.expReq         = p.expReq
    ad.requireDiscord = (p.requireDiscord == true)
    ad.useCustomText  = false
    ad.customMessage  = ""

    -- Sync role counts and selected specs
    ad.roleCounts = { tank = 0, heal = 0, mdps = 0, rdps = 0 }
    if p.roleCounts then
        for rk, cnt in pairs(p.roleCounts) do
            ad.roleCounts[rk] = cnt
        end
    end

    ad.selectedSpecs = {}
    if p.selectedSpecs then
        for sk, val in pairs(p.selectedSpecs) do
            ad.selectedSpecs[sk] = val
        end
    end

    -- Sync multi-select reserves
    ad.reserves = { boe = false, sfs = false, primo = false, bop = false }
    if p.reserves then
        for rk, val in pairs(p.reserves) do
            ad.reserves[rk] = val
        end
    elseif p.reserveType then
        if p.reserveType == "B+O+P" then ad.reserves.bop = true
        elseif p.reserveType == "BoE" then ad.reserves.boe = true
        elseif p.reserveType == "Primo" or p.reserveType == "Saronites" then ad.reserves.primo = true
        elseif p.reserveType == "SFS" or p.reserveType == "Shards" then ad.reserves.sfs = true
        end
    end

    if Inspector_UpdateAdvertiserUI then
        Inspector_UpdateAdvertiserUI()
    end
end
