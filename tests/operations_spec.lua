-- Recruitment chat, timers, and applicants without UI or live network access.
local now, raid, party, raidLeader, partyLeader, combat, submitted, notices, joinedChannels, channelList, invites
local guildMember, instanceType
local function noop() end
function CreateFrame(_, name)
    local f = { scripts = {}, shown = false }
    function f:SetScript(event, callback) self.scripts[event] = callback end
    function f:RegisterEvent() end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:IsShown() return self.shown end
    if name then _G[name] = f end
    return f
end
function GetTime() return now end
function GetNumRaidMembers() return #raid end
function GetNumPartyMembers() return #party end
function IsRaidLeader() return raidLeader end
function IsRaidOfficer() return false end
function IsPartyLeader() return partyLeader end
function InCombatLockdown() return combat end
function IsInGuild() return guildMember end
function IsInInstance() return instanceType ~= "none", instanceType end
function UnitName(unit)
    if unit == "player" then return "Leader" end
    local prefix, index = unit:match("^(%a+)(%d+)$")
    local member = prefix == "raid" and raid[tonumber(index)] or (prefix == "party" and party[tonumber(index)])
    if member then return member.name, member.realm end
end
function GetChannelName(query) return joinedChannels[query] or 0, tostring(query) end
function GetChannelList() return unpack(channelList) end
function SendChatMessage(message, kind, _, target) submitted[#submitted + 1] = { message, kind, target } end
function InviteUnit(name) invites[#invites + 1] = name end
Inspector_SetStatus = function(message) notices[#notices + 1] = message end
PlaySound, ChatFrame_OpenChat = noop, noop
date, tinsert = os.date, table.insert
function wipe(t) for key in pairs(t) do t[key] = nil end end
local function copy(t)
    local result = {}; for key, value in pairs(t) do result[key] = type(value) == "table" and copy(value) or value end; return result
end
local function fresh()
    now, raid, party, raidLeader, partyLeader, combat = 100, {}, {}, true, true, false
    submitted, notices, joinedChannels, channelList, invites = {}, {}, {}, {}, {}
    guildMember, instanceType = false, "none"
    DEFAULT_CHAT_FRAME = { AddMessage = function(_, message) notices[#notices + 1] = message end }
    dofile("Inspector_Constants.lua")
    InspectorDB = copy(Inspector_DefaultDB)
    InspectorDB.ad.sendYell, InspectorDB.ad.sendGlobal, InspectorDB.ad.sendTrade = true, false, false
    InspectorDB.queue.onlyWhenAd, InspectorDB.queue.soundAlert = false, false
    dofile("Inspector_Advertiser.lua"); dofile("Inspector_Applicants.lua")
end
local function drain()
    local ticks = 0
    while InspectorChatSendFrame:IsShown() do
        ticks = ticks + 1; assert(ticks < 100)
        InspectorChatSendFrame.scripts.OnUpdate(InspectorChatSendFrame, 1.25)
    end
end
local function rosterEvent() InspectorApplicantEventFrame.scripts.OnEvent(nil, "RAID_ROSTER_UPDATE") end
local count = 0
local function test(name, fn) fresh(); fn(); count = count + 1; print("PASS " .. name) end
test("long chat messages are split, cleaned, and paced without losing their destination", function()
    assert(Inspector_SafeSendChatMessage("|cffff0000Hello|r " .. string.rep("raid-ready ", 75), "WHISPER", "Mage-Realm"))
    assert(#submitted == 0)
    InspectorChatSendFrame.scripts.OnUpdate(InspectorChatSendFrame, 0)
    assert(#submitted == 1)
    InspectorChatSendFrame.scripts.OnUpdate(InspectorChatSendFrame, .2)
    assert(#submitted == 1)
    drain(); assert(#submitted > 1)
    for _, line in ipairs(submitted) do
        assert(#line[1] <= 230 and not line[1]:find("|", 1, true))
        assert(line[2] == "WHISPER" and line[3] == "Mage-Realm")
    end
end)
test("chat limit and queue capacity reject whole messages", function()
    assert(not Inspector_SafeSendChatMessage(string.rep("x", 231), "YELL"))
    for i = 1, 24 do assert(Inspector_SafeSendChatMessage("line " .. i, "YELL")) end
    assert(not Inspector_SafeSendChatMessage("overflow", "YELL"))
    drain(); assert(#submitted == 24)
end)

test("recruitment validates the cleaned payload at the exact byte boundary", function()
    local text = string.rep("x", 230)
    local ok, reason, clean, size, limit = Inspector_ValidateRecruitMessage("  |cffff0000" .. text .. "|r  ")
    assert(ok and not reason and clean == text and size == 230 and limit == 230)
    assert(Inspector_BroadcastNow("  |cffff0000" .. text .. "|r  ")); drain()
    assert(#submitted == 1 and submitted[1][1] == text)
    assert(not Inspector_BroadcastNow(text .. "x")); drain()
    assert(#submitted == 1, "oversized recruitment was split or partially queued")
    assert(not Inspector_ValidateRecruitMessage(" \n |r "))
end)

test("multibyte recruitment uses bytes and never cuts a character", function()
    local letter = string.char(216, 179) -- Persian sin, two bytes in UTF-8.
    assert(Inspector_BroadcastNow(string.rep(letter, 115))); drain()
    assert(#submitted == 1 and #submitted[1][1] == 230)
    local ok, reason, clean, size = Inspector_ValidateRecruitMessage(string.rep(letter, 116))
    assert(not ok and size == 232 and reason:find("2 bytes", 1, true))
    assert(not Inspector_BroadcastNow(clean)); drain(); assert(#submitted == 1)
end)

test("automatic recruitment rejects long drafts and pauses invalid edits", function()
    local ad = InspectorDB.ad
    ad.useCustomText, ad.customMessage = true, string.rep("x", 231)
    Inspector_StartAdTimer(); assert(not Inspector_IsAdvertising()); drain(); assert(#submitted == 0)
    ad.customMessage = "Valid recruitment"
    Inspector_StartAdTimer(); assert(Inspector_IsAdvertising())
    assert(Inspector_SafeSendChatMessage("Equipment report", "WHISPER", "Mage"))
    ad.customMessage = string.rep("x", 231)
    InspectorAdTimerFrame.scripts.OnUpdate(InspectorAdTimerFrame, 60)
    drain(); assert(#submitted == 1 and submitted[1][1] == "Equipment report")
    assert(Inspector_IsAdvertising() and Inspector_GetAdCountdown() == 60)
    ad.customMessage = "Fixed recruitment"
    InspectorAdTimerFrame.scripts.OnUpdate(InspectorAdTimerFrame, 60); drain()
    assert(#submitted == 2 and submitted[2][1] == "Fixed recruitment")
end)

test("roster growth revalidates automatic messages and full groups still stop invalid drafts", function()
    local ad = InspectorDB.ad
    ad.raidName, ad.minGS, ad.requireDiscord = "Raid", "", false
    local base = Inspector_FormatAdvertiserMessage()
    ad.expReq = string.rep("x", 230 - #base - 3)
    assert(#Inspector_FormatAdvertiserMessage() == 230)
    Inspector_StartAdTimer(); drain(); assert(#submitted == 1)
    for i = 1, 10 do raid[i] = { name = "Member" .. i } end
    assert(#Inspector_FormatAdvertiserMessage() == 231)
    InspectorAdTimerFrame.scripts.OnUpdate(InspectorAdTimerFrame, 60); drain()
    assert(#submitted == 1 and Inspector_IsAdvertising())
    ad.maxSize = 10
    InspectorAdTimerFrame.scripts.OnUpdate(InspectorAdTimerFrame, 1)
    assert(not Inspector_IsAdvertising())
end)

test("empty recruitment selections require an explicit any-role choice", function()
    local ad = InspectorDB.ad
    ad.needsMode, ad.roleCounts, ad.roleSpecs = "roles", {}, {}
    assert(not Inspector_BroadcastNow()); drain(); assert(#submitted == 0)
    ad.needsMode = "classes"
    assert(not Inspector_BroadcastNow()); drain(); assert(#submitted == 0)
    ad.needsMode = "all"
    assert(Inspector_BroadcastNow()); drain(); assert(#submitted == 1)
    ad.useCustomText, ad.customMessage = true, ""
    assert(not Inspector_BroadcastNow(), "empty custom text fell back to generated recruitment")
end)
test("stopping automatic recruitment cancels queued ads and preserves queued reports", function()
    Inspector_StartAdTimer(); assert(Inspector_IsAdvertising())
    assert(Inspector_SafeSendChatMessage("Equipment report", "WHISPER", "Mage"))
    Inspector_StopAdTimer(); assert(not Inspector_IsAdvertising())
    drain(); assert(#submitted == 1 and submitted[1][1] == "Equipment report")
end)
test("automatic recruitment does not start when the group is already full", function()
    InspectorDB.ad.maxSize = 5
    for i = 1, 4 do party[i] = { name = "Member" .. i } end
    Inspector_StartAdTimer(); drain()
    assert(not Inspector_IsAdvertising() and #submitted == 0)
end)
test("automatic recruitment pauses in combat and stops on a full roster", function()
    Inspector_StartAdTimer(); drain(); submitted = {}
    combat = true; InspectorAdTimerFrame.scripts.OnUpdate(InspectorAdTimerFrame, 90); drain()
    assert(#submitted == 0 and Inspector_GetAdCountdown() == 60)
    combat = false; InspectorDB.ad.maxSize = 5
    for i = 1, 5 do raid[i] = { name = "Member" .. i } end
    InspectorAdTimerFrame.scripts.OnUpdate(InspectorAdTimerFrame, 1)
    assert(not Inspector_IsAdvertising())
end)
test("channel lookup supports legacy pairs and fork flags", function()
    channelList = { 1, "General", 5, "world", 9, "Trade" }
    assert(Inspector_ResolveChannel("WORLD") == 5)
    channelList = { 1, "General", false, 5, "world", false, 9, "Trade", false }
    assert(Inspector_ResolveChannel("trade") == 9)
end)

test("channel selection migrates once and intentionally cleared choices stay empty", function()
    local ad = InspectorDB.ad
    ad.sendYell, ad.sendTrade, ad.sendGlobal, ad.globalChannel = true, true, true, "world"
    local selected = Inspector_EnsureRecruitChannels(ad)
    assert(selected.YELL and selected["CHANNEL:trade"] and selected["CHANNEL:world"])
    ad.chatDestinations = {}
    Inspector_EnsureRecruitChannels(ad)
    assert(not next(ad.chatDestinations), "legacy toggles restored cleared channels")
    ad.chatDestinations = { SAY = 1, ["CHANNEL:WoRlD"] = true, INVALID = true }
    Inspector_EnsureRecruitChannels(ad)
    assert(ad.chatDestinations.SAY and ad.chatDestinations["CHANNEL:world"] and not ad.chatDestinations.INVALID)
end)

test("all joined channel formats are listed and unavailable channels are skipped", function()
    channelList = { 1, "General", false, 2, "Trade", true, 5, "world", false, 9, "LookingForGroup", false }
    InspectorDB.ad.chatDestinations = { ["CHANNEL:general"] = true, ["CHANNEL:trade"] = true, ["CHANNEL:world"] = true,
        ["CHANNEL:lookingforgroup"] = true, ["CHANNEL:missing"] = true }
    local options = Inspector_GetRecruitChannels()
    assert(#options == 13 and options[9].name == "General" and options[10].available == false)
    assert(Inspector_BroadcastNow("Recruitment")); drain()
    assert(#submitted == 3 and submitted[1][3] == 1 and submitted[2][3] == 5 and submitted[3][3] == 9)
    for _, line in ipairs(submitted) do assert(line[2] == "CHANNEL") end
end)

test("standard chat destinations respect group, guild, battleground and raid-warning availability", function()
    InspectorDB.ad.chatDestinations = { SAY = true, YELL = true, PARTY = true, RAID = true, GUILD = true, OFFICER = true,
        RAID_WARNING = true, BATTLEGROUND = true }
    local ready, missing = Inspector_GetRecruitDestinations()
    assert(#ready == 2 and #missing == 6)
    guildMember, instanceType = true, "pvp"
    raid[1] = { name = "Member" }
    ready, missing = Inspector_GetRecruitDestinations()
    assert(#ready == 8 and #missing == 0)
    raidLeader = false
    ready, missing = Inspector_GetRecruitDestinations()
    assert(#ready == 7 and missing[1].key == "RAID_WARNING")
    raidLeader = true
    assert(Inspector_BroadcastNow("Recruitment")); drain()
    assert(#submitted == 8 and submitted[1][2] == "SAY" and submitted[8][2] == "BATTLEGROUND")
end)

test("queued named channels follow renumbering and never post to a replacement channel", function()
    channelList = { 5, "world", 9, "CustomRecruiting" }
    InspectorDB.ad.chatDestinations = { ["CHANNEL:world"] = true, ["CHANNEL:customrecruiting"] = true }
    assert(Inspector_BroadcastNow("Recruitment"))
    channelList = { 5, "General", 7, "world" }
    drain()
    assert(#submitted == 1 and submitted[1][3] == 7)
    assert(InspectorDB.ad.chatDestinations["CHANNEL:customrecruiting"], "leaving a channel erased the saved selection")
end)

test("multiple selections resolving to one channel enqueue only one copy", function()
    channelList = { 5, "world" }; joinedChannels.GlobalAlias = 5; joinedChannels.globalalias = 5
    InspectorDB.ad.chatDestinations = { ["CHANNEL:world"] = true, ["CHANNEL:globalalias"] = true }
    assert(Inspector_BroadcastNow("Recruitment")); drain(); assert(#submitted == 1)
end)

test("deselecting a channel also cancels its pending recruitment copy", function()
    channelList = { 5, "world" }
    InspectorDB.ad.chatDestinations = { YELL = true, ["CHANNEL:world"] = true }
    assert(Inspector_BroadcastNow("Recruitment"))
    InspectorDB.ad.chatDestinations["CHANNEL:world"] = nil
    drain(); assert(#submitted == 1 and submitted[1][2] == "YELL")
end)

test("automatic recruitment pauses when all selected channels disappear and resumes on rejoin", function()
    channelList = { 5, "world" }; InspectorDB.ad.chatDestinations = { ["CHANNEL:world"] = true }
    Inspector_StartAdTimer(); drain(); assert(#submitted == 1)
    channelList = {}
    InspectorAdTimerFrame.scripts.OnUpdate(InspectorAdTimerFrame, 60); drain()
    assert(Inspector_IsAdvertising() and #submitted == 1 and Inspector_GetAdCountdown() == 60)
    channelList = { 7, "world" }
    InspectorAdTimerFrame.scripts.OnUpdate(InspectorAdTimerFrame, 60); drain()
    assert(#submitted == 2 and submitted[2][3] == 7)
end)

test("a multi-channel broadcast rejects queue overflow without a partial batch", function()
    InspectorDB.ad.chatDestinations = { SAY = true, YELL = true }
    for i = 1, 23 do assert(Inspector_SafeSendChatMessage("Report", "WHISPER", "Mage")) end
    assert(not Inspector_BroadcastNow("Recruitment")); drain()
    assert(#submitted == 23)
end)
test("a missing configured channel never silently posts in a different channel", function()
    InspectorDB.ad.sendYell, InspectorDB.ad.sendGlobal = false, true
    InspectorDB.ad.globalChannel = "RecruitmentOnly"
    joinedChannels.world = 5
    assert(not Inspector_BroadcastNow()); drain()
    assert(#submitted == 0 and InspectorDB.ad.globalChannel == "RecruitmentOnly")
end)
test("applicant events preserve distinct realm-qualified senders and stable queue IDs", function()
    local event = InspectorApplicantEventFrame.scripts.OnEvent
    event(nil, "CHAT_MSG_WHISPER", "fire mage 5.8k", "Mage-One")
    local first = InspectorApplicantQueue[1]
    event(nil, "CHAT_MSG_WHISPER", "hunter 5.9k", "Mage-Two")
    event(nil, "CHAT_MSG_WHISPER", "fire mage 5.9k", "Mage-One")
    assert(#InspectorApplicantQueue == 2 and InspectorApplicantQueue[1] == first)
    assert(first.name == "Mage-One" and first.repeatCount == 2 and first.claimedGS == 5900)
end)
test("applicant capture respects listening, recent ads, keyword filters, and queue capacity", function()
    InspectorDB.queue.onlyWhenAd = true
    Inspector_Applicants_Add("Mage", "fire mage 5.8k"); assert(#InspectorApplicantQueue == 0)
    InspectorLastAdTime = now - 10
    Inspector_Applicants_Add("Mage", "fire mage 5.8k"); assert(#InspectorApplicantQueue == 1)
    InspectorDB.queue.enabled = false
    Inspector_Applicants_Add("Hunter", "hunter 6k"); assert(#InspectorApplicantQueue == 1)
    InspectorDB.queue.enabled, InspectorDB.queue.onlyWhenAd, InspectorDB.queue.filterKeywords = true, false, "ICC"
    Inspector_Applicants_Add("Hunter", "hunter 6k"); assert(#InspectorApplicantQueue == 1)
    Inspector_Applicants_Add("Hunter", "hunter 6k for icc"); assert(#InspectorApplicantQueue == 2)
    InspectorDB.queue.filterKeywords = ""
    for i = 1, 60 do Inspector_Applicants_Add("Player" .. i, "mage") end
    assert(#InspectorApplicantQueue == 50)
end)
test("applicant joins and departures follow exact roster membership at any queue status", function()
    Inspector_Applicants_Add("Ana-One", "mage")
    local app = InspectorApplicantQueue[1]; app.status = "INSPECTED"
    party[1] = { name = "Banana", realm = "One" }; rosterEvent()
    assert(app.status == "INSPECTED")
    party[1] = { name = "Ana", realm = "One" }; rosterEvent(); assert(app.status == "JOINED")
    party = {}; rosterEvent(); assert(app.status == "LEFT")
end)
test("party invite permissions and full parties are checked before requesting invites", function()
    party[1] = { name = "Existing" }; partyLeader = false
    assert(not Inspector_Applicants_Invite("Mage") and #invites == 0)
    partyLeader = true
    assert(Inspector_Applicants_Invite("Mage") and invites[1] == "Mage")
    for i = 2, 4 do party[i] = { name = "Member" .. i } end
    assert(not Inspector_Applicants_Invite("Hunter") and #invites == 1)
end)
test("same-realm chat suffixes match local roster names without merging other realms", function()
    GetRealmName = function() return "My Realm" end
    Inspector_Applicants_Add("Mage-MyRealm", "mage")
    Inspector_Applicants_Add("Mage-OtherRealm", "mage")
    party[1] = { name = "Mage" }; rosterEvent()
    assert(InspectorApplicantQueue[1].status == "NEW" and InspectorApplicantQueue[2].status == "JOINED")
    GetRealmName = nil
end)
test("rejected invites never change an applicant's queue status", function()
    Inspector_Applicants_Add("Mage", "mage")
    InviteUnit = function() return false end
    assert(not Inspector_Applicants_Invite("Mage") and InspectorApplicantQueue[1].status == "NEW")
    InviteUnit = function() error("permission changed") end
    assert(not Inspector_Applicants_Invite("Mage") and InspectorApplicantQueue[1].status == "NEW")
end)
print(string.format("%d chat, timer, and applicant scenarios passed (%s)", count, _VERSION))
