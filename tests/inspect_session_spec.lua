-- Regression coverage for target selection and the shared remote inspect buffer.
-- Runs the actual session, core, hook, score adapter, and talent reader with
-- fake WoW APIs. No game client or GearScoreLite installation is required.

local unpackValues = unpack or table.unpack
tinsert = table.insert
local frames, units, displays, packets, itemInfo = {}, {}, {}, {}, {}
local realAuditAllGear
local now, buffer, talentReads = 10, nil, 0
local A = { guid = "Player-A", name = "TargetA", class = "MAGE", link = "item:101:0:0:0:0:0:0:0:80", score = 5100, talents = 71 }
local B = { guid = "Player-B", name = "OtherB", class = "WARRIOR", link = "item:202:0:0:0:0:0:0:0:80", score = 6200, talents = 60 }
local P = { guid = "Player-P", name = "Self", class = "PRIEST", link = A.link, score = 4800, talents = 70 }

function CreateFrame(_, name)
    local frame = { scripts = {}, shown = false }
    function frame:SetScript(event, callback) self.scripts[event] = callback end
    function frame:RegisterEvent() end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame:IsShown() return self.shown end
    function frame:SetOwner() end
    function frame:ClearLines() self.lines = 0 end
    function frame:NumLines() return self.lines or 0 end
    function frame:SetHyperlink(link)
        -- A head item with two sockets; filled sockets replace empty lines.
        local parsed = Inspector_ParseItemLink(link)
        local texts = { "Item", "Binds when picked up" }
        if parsed.enchantId > 0 then texts[#texts + 1] = "Enchanted: +30 Spell Power" end
        texts[#texts + 1] = parsed.gem1 > 0 and "+23 Spell Power" or "Meta Socket"
        texts[#texts + 1] = parsed.gem2 > 0 and "+20 Intellect" or "Blue Socket"
        texts[#texts + 1] = "Socket Bonus: +7 Spell Power"
        self.lines = #texts
        for i, value in ipairs(texts) do
            local text = value
            _G[name .. "TextLeft" .. i] = {
                GetText = function() return text end,
                GetTextColor = function() return 0, 1, 0 end,
            }
        end
    end
    frames[#frames + 1] = frame
    if name then _G[name] = frame end
    return frame
end
function GetTime() return now end
function UnitExists(unit) return units[unit] ~= nil end
function UnitGUID(unit) return units[unit] and units[unit].guid end
function UnitName(unit) return units[unit] and units[unit].name end
function UnitClass(unit) return "Class", units[unit] and units[unit].class end
function UnitIsPlayer(unit) return UnitExists(unit) end
function UnitIsUnit(left, right) return UnitGUID(left) ~= nil and UnitGUID(left) == UnitGUID(right) end
function UnitLevel() return 80 end
function UnitFactionGroup() return "Alliance" end
function GetGuildInfo() return "Guild" end
function GetNumPartyMembers() return units.party1 and 1 or 0 end
function GetNumRaidMembers() return units.raid1 and 1 or 0 end
function CanInspect(unit) return UnitExists(unit) end
function CheckInteractDistance(unit) return UnitExists(unit) end
function InCombatLockdown() return false end
function IsAddOnLoaded() return false end
function GetInventoryItemLink(unit, slot)
    local source = UnitIsUnit(unit, "player") and P or buffer
    return slot == 1 and source and source.link or nil
end
function GetItemInfo(link)
    if not itemInfo[link] then return nil end
    return "Item", link, 4, 264, 80, "Armor", "Cloth", 1, "INVTYPE_HEAD"
end
function GetActiveTalentGroup() return 1 end
function GetTalentTabInfo(index, inspect)
    talentReads = talentReads + 1
    local source = inspect and buffer or P
    return source and source.name .. "Spec", nil, index == 1 and source and source.talents or 0
end
function GearScore_GetItemScore() return 300, 264, 1, 1, 1, 1, 0, "INVTYPE_HEAD", 1 end
function GearScore_GetScore(_, unit) return (UnitIsUnit(unit, "player") and P or buffer).score end
function NotifyInspect(unit) packets[#packets + 1] = UnitGUID(unit) end
function ClearInspectPlayer() buffer = nil end
InspectFrame = { unit = "target", IsShown = function() return true end }
function InspectUnit(unit) InspectFrame.unit = unit; NotifyInspect(unit) end
function hooksecurefunc(name, callback)
    local original = _G[name]
    _G[name] = function(...)
        local result = { original(...) }
        callback(...)
        return unpackValues(result)
    end
end
function wipe(value) for key in pairs(value) do value[key] = nil end end
function Inspector_SetStatus(value) InspectorTestStatus = value end
function Inspector_EnableButton(value) InspectorTestButtonEnabled = value end
function Inspector_Applicants_SetStatus() end
function Inspector_UpdateDisplay(data)
    assert(Inspector_IsSelectedInspectGUID(data.guid), "attempted to display an unselected player")
    displays[#displays + 1] = data
end
function Inspector_GetCurrentData() return displays[#displays] end
InspectorFrame = CreateFrame("Frame")
InspectorFrame:Show()
InspectorDB = { autoOpen = true }
SlashCmdList = {}

dofile("Inspector_Constants.lua")
dofile("Inspector_Hook.lua")
dofile("Inspector_GearScore.lua")
dofile("Inspector_Audit.lua")
realAuditAllGear = Inspector_AuditAllGear
-- These detailed item classifiers are unrelated to response selection.
local function noAudit() return {}, 0, 0, 0, 0, {}, {}, 0, {} end
Inspector_AuditAllGear = noAudit
function Inspector_ScanPvP() return {}, 0, 0, 1, 0, 0 end
dofile("Inspector_Core.lua")

local function emit(event, ...)
    InspectorEventFrame.scripts.OnEvent(InspectorEventFrame, event, ...)
end
local function ready(player, guid, event)
    buffer = player
    -- Normal replies include inventory readiness. Individual regressions below
    -- emit talent readiness alone to exercise delayed or omitted inventory.
    for _, unit in ipairs({ "target", "focus", "mouseover" }) do
        if units[unit] == player then
            emit("UNIT_INVENTORY_CHANGED", unit)
            break
        end
    end
    emit(event or "INSPECT_READY", guid)
end
local function advance(seconds)
    now = now + seconds
    for _, frame in ipairs(frames) do
        if frame.shown and frame.scripts.OnUpdate then frame.scripts.OnUpdate(frame, seconds) end
    end
end
local function fresh()
    now = now + 10
    units = { player = P, target = A, mouseover = B }
    displays, packets = {}, {}
    A.link = "item:101:0:0:0:0:0:0:0:80"
    itemInfo = { [A.link] = true, [B.link] = true }
    buffer, talentReads = nil, 0
    A.talents = 71
    Inspector_AuditAllGear = noAudit
    InspectorCache = {}
    InspectorState = "IDLE"
    InspectorPendingGUID, InspectorPendingUnit, InspectorPendingTalentGUID = nil, nil, nil
    InspectorActiveGUID, InspectorActiveUnit = nil, nil
    InspectorLastInspectPacketTime = nil
    Inspector_CancelTimeout()
    InspectorTalentRetryFrame:Hide()
    InspectFrame.unit = "target"
end
local count = 0
local function test(name, callback)
    fresh()
    callback()
    count = count + 1
    print("PASS " .. name)
end
local function inspectA()
    assert(Inspector_TryInspect("target", true))
    ready(A, A.guid)
    assert(displays[#displays].guid == A.guid)
end

test("target score requires no mouseover", function()
    units.mouseover = nil
    inspectA()
    assert(displays[1].gs == A.score and displays[1].slotScores[1].link == A.link)
end)

test("completed gear and talents survive mouseover replies, including GUID-less replies", function()
    inspectA()
    local snapshot, updates = displays[#displays], #displays
    for i = 1, 20 do
        NotifyInspect("mouseover")
        ready(B, i % 2 == 0 and B.guid or nil, "INSPECT_TALENT_READY")
    end
    assert(#displays == updates and displays[#displays] == snapshot)
    assert(snapshot.gs == A.score and snapshot.talentSpec:find(A.name, 1, true))
    assert(InspectorCache[B.guid] == nil)
end)

test("interrupted request ignores foreign replies and retries within the cooldown", function()
    assert(Inspector_TryInspect("target", true))
    units.focus = B
    NotifyInspect("focus")
    ready(B, nil, "INSPECT_TALENT_READY")
    ready(B, B.guid)
    assert(#displays == 0 and InspectorState == "WAITING")
    advance(0.5)
    assert(#packets == 2)
    advance(0.8)
    assert(#packets == 3 and packets[3] == A.guid)
    ready(A, A.guid)
    assert(displays[#displays].guid == A.guid and displays[#displays].gs == A.score)
end)

test("legacy GUID-less target replies are protected from GearScoreLite mouseover requests", function()
    assert(Inspector_TryInspect("target", true))
    for _ = 1, 20 do NotifyInspect("mouseover") end
    assert(#packets == 1 and packets[1] == A.guid)
    ready(A, nil, "INSPECT_TALENT_READY")
    assert(displays[#displays].guid == A.guid and displays[#displays].gs == A.score)
    NotifyInspect("mouseover")
    assert(#packets == 2 and packets[2] == B.guid)
    ready(B, nil, "INSPECT_TALENT_READY")
    assert(displays[#displays].guid == A.guid and displays[#displays].gs == A.score)
end)

test("a delayed ambiguous GUID-less reply is never relabeled after a retry", function()
    assert(Inspector_TryInspect("target", true))
    units.focus = B
    NotifyInspect("focus")
    advance(1.3)
    assert(packets[#packets] == A.guid)
    ready(B, nil, "INSPECT_TALENT_READY")
    assert(#displays == 0 and InspectorCache[A.guid] == nil)
    ready(A, A.guid)
    assert(displays[#displays].guid == A.guid and displays[#displays].gs == A.score)
end)

test("response follows GUID when the target token changes", function()
    assert(Inspector_TryInspect("target", true))
    units.focus, units.target = A, B
    ready(A, A.guid)
    assert(displays[#displays].guid == A.guid and displays[#displays].unitToken == "focus")
end)

test("a changed target is a new explicit request even if both use the target token", function()
    assert(Inspector_TryInspect("target", true))
    units.target = B
    advance(1.3)
    assert(Inspector_TryInspect("target"))
    ready(A, A.guid)
    assert(#displays == 0 and InspectorPendingGUID == B.guid)
    ready(B, B.guid)
    assert(displays[#displays].guid == B.guid and displays[#displays].gs == B.score)
end)

test("superseded requests cannot supply GUID-less results to the new selection", function()
    assert(Inspector_TryInspect("target", true))
    units.target = B
    advance(1.3)
    assert(Inspector_TryInspect("target"))
    ready(A, nil, "INSPECT_TALENT_READY")
    assert(#displays == 0 and InspectorCache[B.guid] == nil)
    ready(B, B.guid)
    assert(displays[#displays].guid == B.guid)
end)

test("a disappearing player cannot relabel another player's inventory", function()
    assert(Inspector_TryInspect("target", true))
    units.target = B
    ready(B, A.guid)
    assert(#displays == 0 and InspectorCache[A.guid] == nil)
    advance(5.1)
    assert(InspectorState == "IDLE" and InspectorTestButtonEnabled)
end)

test("background requests invalidate live talent retries", function()
    A.talents = 0
    assert(Inspector_TryInspect("target", true))
    ready(A, A.guid)
    local reads = talentReads
    NotifyInspect("mouseover")
    buffer = B
    advance(0.4)
    assert(talentReads == reads and InspectorCache[A.guid].talentSpec == nil)
    assert(Inspector_GetTalentSpec("target") == nil)
end)

test("late item metadata uses captured target links despite a foreign inspect buffer", function()
    itemInfo[A.link] = nil
    assert(Inspector_TryInspect("target", true))
    ready(A, A.guid)
    assert(InspectorCache[A.guid].isPartial)
    NotifyInspect("mouseover")
    ready(B, nil, "INSPECT_TALENT_READY")
    itemInfo[A.link] = true
    emit("GET_ITEM_INFO_RECEIVED", 101)
    local data = displays[#displays]
    assert(data.guid == A.guid and data.slotScores[1].link == A.link and data.gs == A.score)
    assert(not data.isPartial and data.talentSpec:find(A.name, 1, true))
end)

test("Blizzard inspect adopts its request without a duplicate packet", function()
    InspectUnit("target")
    assert(#packets == 1 and InspectorPendingGUID == A.guid)
    ready(A, A.guid)
    assert(displays[#displays].guid == A.guid)
    units.target = B
    InspectUnit("target")
    assert(#packets == 2 and InspectorPendingGUID == B.guid)
    ready(A, A.guid)
    assert(displays[#displays].guid == A.guid)
    ready(B, B.guid)
    assert(displays[#displays].guid == B.guid)
end)

test("mouseovers and mouseover-derived tokens never choose a player", function()
    inspectA()
    units.mouseovertarget = B
    assert(not Inspector_TryInspect("mouseover"))
    assert(not Inspector_TryInspect("mouseovertarget"))
    InspectUnit("mouseover")
    ready(B, B.guid)
    assert(displays[#displays].guid == A.guid)
end)

test("clearing the shared buffer cannot supply talents to the target", function()
    assert(Inspector_TryInspect("target", true))
    ClearInspectPlayer()
    ready(B, nil, "INSPECT_TALENT_READY")
    assert(#displays == 0)
    advance(1.3)
    assert(packets[#packets] == A.guid)
    ready(A, A.guid)
    assert(displays[#displays].guid == A.guid)
end)

test("pending mouseover guard is bounded and releases after timeout", function()
    inspectA()
    local snapshot = displays[#displays]
    advance(1.3)
    assert(Inspector_TryInspect("target", true))
    local requests = #packets
    for _ = 1, 18 do
        NotifyInspect("mouseover")
        advance(0.25)
    end
    assert(#packets == requests)
    advance(0.6)
    assert(InspectorState == "IDLE" and InspectorTestButtonEnabled)
    NotifyInspect("mouseover")
    ready(B, nil, "INSPECT_TALENT_READY")
    assert(displays[#displays] == snapshot and #packets == requests + 1)
end)

test("unit resolution never falls back to a different character, even with the same name", function()
    inspectA()
    local oldName = B.name
    B.name = A.name
    units.target = B
    assert(Inspector_ResolveInspectUnit(A.guid, "target") == nil)
    units.party1 = A
    assert(Inspector_ResolveInspectUnit(A.guid, "target") == "party1")
    B.name = oldName
end)

test("a cached target remains selected after a background inspect", function()
    inspectA()
    NotifyInspect("mouseover")
    buffer = B
    assert(Inspector_TryInspect("target"))
    ready(B, nil, "INSPECT_TALENT_READY")
    assert(displays[#displays].guid == A.guid and displays[#displays].gs == A.score)
end)

test("talents arriving first do not cache ungemmed and unenchanted placeholder links", function()
    Inspector_AuditAllGear = realAuditAllGear
    assert(Inspector_TryInspect("target", true))
    buffer = A
    emit("INSPECT_TALENT_READY")
    assert(#displays == 0 and InspectorState == "WAITING")
    for _ = 1, 10 do NotifyInspect("mouseover") end
    assert(#packets == 1, "foreground inventory wait lost its mouseover protection")
    A.link = "item:101:3820:3627:3563:0:0:0:0:80"
    itemInfo[A.link] = true
    emit("UNIT_INVENTORY_CHANGED", "target")
    local data = displays[#displays]
    assert(data and InspectorState == "READY" and data.slotScores[1].link == A.link)
    assert(data.missingEnchants == 0 and data.missingGems == 0 and data.totalSockets == 2)
    assert(data.auditData[1].enchant.enchantId == 3820)
    assert(data.auditData[1].gems.socketedCount == 2)
    NotifyInspect("mouseover")
    assert(#packets == 2, "mouseover protection outlived inventory readiness")
end)

test("inventory readiness before talent readiness still completes immediately", function()
    assert(Inspector_TryInspect("target", true))
    emit("UNIT_INVENTORY_CHANGED", "target")
    assert(#displays == 0)
    buffer = A
    emit("INSPECT_TALENT_READY")
    assert(displays[#displays].guid == A.guid and InspectorState == "READY")
end)

test("clients without inventory notifications automatically retry after a short wait", function()
    Inspector_AuditAllGear = realAuditAllGear
    assert(Inspector_TryInspect("target", true))
    buffer = A
    emit("INSPECT_READY", A.guid)
    advance(0.4)
    assert(#displays == 0)
    A.link = "item:101:3820:3627:3563:0:0:0:0:80"
    itemInfo[A.link] = true
    advance(0.7)
    local data = displays[#displays]
    assert(data and data.auditData[1].enchant.hasEnchant)
    assert(data.missingGems == 0 and data.auditData[1].gems.socketedCount == 2)
    assert(InspectorState == "READY" and not InspectorGearWaitFrame:IsShown())
end)

test("late inventory notifications correct completed audits without manual refresh", function()
    Inspector_AuditAllGear = realAuditAllGear
    inspectA()
    assert(displays[#displays].missingEnchants == 1 and displays[#displays].missingGems == 2)
    A.link = "item:101:3820:3627:3563:0:0:0:0:80"
    itemInfo[A.link] = true
    emit("UNIT_INVENTORY_CHANGED", "target")
    local data = displays[#displays]
    assert(data.missingEnchants == 0 and data.missingGems == 0)
    assert(data.talentSpec:find(A.name, 1, true) and InspectorCache[A.guid] == data)
    assert(#packets == 1, "inventory updates should not send another inspect packet")
end)

test("duplicate inspect-ready events preserve ownership for late inventory updates", function()
    Inspector_AuditAllGear = realAuditAllGear
    inspectA()
    local updates = #displays
    emit("INSPECT_TALENT_READY")
    emit("INSPECT_READY", A.guid)
    assert(#displays == updates and Inspector_InspectBufferMatches(A.guid))
    A.link = "item:101:3820:3627:3563:0:0:0:0:80"
    itemInfo[A.link] = true
    emit("UNIT_INVENTORY_CHANGED", "target")
    assert(displays[#displays].missingEnchants == 0 and displays[#displays].missingGems == 0)
end)

test("foreign inventory updates cannot replace a completed audit", function()
    inspectA()
    local snapshot, updates = displays[#displays], #displays
    NotifyInspect("mouseover")
    buffer = B
    emit("UNIT_INVENTORY_CHANGED", "mouseover")
    emit("UNIT_INVENTORY_CHANGED", "target")
    assert(#displays == updates and displays[#displays] == snapshot)
end)

test("late metadata re-audits the captured gemmed link after another player's inspection", function()
    Inspector_AuditAllGear = realAuditAllGear
    A.link = "item:101:3820:3627:3563:0:0:0:0:80"
    assert(Inspector_TryInspect("target", true))
    ready(A, A.guid)
    assert(InspectorCache[A.guid].isPartial)
    NotifyInspect("mouseover")
    ready(B, B.guid)
    itemInfo[A.link] = true
    emit("GET_ITEM_INFO_RECEIVED", 101)
    local data = displays[#displays]
    assert(data.guid == A.guid and not data.isPartial and data.slotScores[1].link == A.link)
    assert(data.totalEnchantable == 1 and data.auditData[1].enchant.hasEnchant)
    assert(data.missingEnchants == 0 and data.missingGems == 0 and data.totalSockets == 2)
end)

test("selecting someone else cancels the previous inventory wait", function()
    assert(Inspector_TryInspect("target", true))
    buffer = A
    emit("INSPECT_READY", A.guid)
    assert(InspectorGearWaitFrame:IsShown())
    units.target = B
    InspectUnit("target")
    assert(InspectorPendingGUID == B.guid and not InspectorGearWaitFrame:IsShown())
    ready(B, B.guid)
    advance(1.1)
    assert(displays[#displays].guid == B.guid and InspectorState == "READY")
    assert(InspectorCache[A.guid] == nil)
end)

test("inventory retries follow the original GUID when the target changes", function()
    assert(Inspector_TryInspect("target", true))
    buffer = A
    emit("INSPECT_READY", A.guid)
    units.focus, units.target = A, B
    emit("UNIT_INVENTORY_CHANGED", "target")
    assert(#displays == 0)
    emit("UNIT_INVENTORY_CHANGED", "focus")
    assert(displays[#displays].guid == A.guid and displays[#displays].unitToken == "focus")
end)

test("a lost inventory buffer times out instead of copying another player's gems", function()
    assert(Inspector_TryInspect("target", true))
    buffer = A
    emit("INSPECT_READY", A.guid)
    units.focus = B
    NotifyInspect("focus")
    buffer = B
    emit("UNIT_INVENTORY_CHANGED", "target")
    advance(1.1)
    assert(#displays == 0)
    advance(4)
    assert(InspectorState == "IDLE" and InspectorTestButtonEnabled)
    assert(not InspectorGearWaitFrame:IsShown())
end)

test("gear inspection requests raid achievements once and preserves them through metadata retries", function()
    local achievementRequests = 0
    function GetAchievementInfo(id) return id, "Raid " .. id, 10, false, nil, nil, nil, "Raid objective", 0, "Icon" end
    function SetAchievementComparisonUnit() achievementRequests = achievementRequests + 1; return true end
    function GetAchievementComparisonInfo(id) return id == 4584, 10, 20, 26 end
    function ClearAchievementComparisonUnit() end
    dofile("Inspector_Audit.lua")
    Inspector_AuditAllGear = noAudit
    inspectA()
    assert(achievementRequests == 1 and InspectorCache[A.guid].achievements.state == "loading")
    InspectorAchievementEvents.scripts.OnEvent(InspectorAchievementEvents, "INSPECT_ACHIEVEMENT_READY", A.guid)
    local snapshot = InspectorCache[A.guid].achievements
    assert(snapshot.state == "ready" and snapshot.items[4584].completed)
    Inspector_ParseGear("target", InspectorCache[A.guid])
    assert(achievementRequests == 1 and InspectorCache[A.guid].achievements == snapshot)
    advance(1.3)
    assert(Inspector_TryInspect("target", true))
    ready(A, A.guid)
    assert(achievementRequests == 2 and InspectorCache[A.guid].achievements.state == "loading")
end)

print(string.format("%d inspect regression scenarios passed (%s)", count, _VERSION))
