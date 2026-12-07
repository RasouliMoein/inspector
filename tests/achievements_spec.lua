-- Exercise the actual achievement coordinator and its shared-buffer hooks.
local unpackValues = unpack or table.unpack
local now, units, selected, responses, requests, clears, reads, displays, metadataMissing
local localDone, pendingResult, originalSet, originalClear
local A, B, P = "Player-A", "Player-B", "Player-P"

function CreateFrame(_, name)
    local frame = { scripts = {}, shown = false }
    function frame:RegisterEvent() end
    function frame:SetOwner() end
    function frame:SetScript(event, callback) self.scripts[event] = callback end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame:IsShown() return self.shown end
    if name then _G[name] = frame end
    return frame
end
function GetTime() return now end
function UnitGUID(unit) return units[unit] end
function UnitIsUnit(left, right) return units[left] and units[left] == units[right] end
function Inspector_IsMouseoverUnit(unit) return type(unit) == "string" and unit:sub(1, 9) == "mouseover" end
function Inspector_IsSelectedInspectGUID(guid) return guid ~= nil and guid == selected end
function Inspector_ResolveInspectUnit(guid, preferred)
    if preferred and not Inspector_IsMouseoverUnit(preferred) and units[preferred] == guid then return preferred end
    for _, unit in ipairs({ "player", "target", "focus", "party1" }) do if units[unit] == guid then return unit end end
end
function Inspector_Inspector_UpdateAchievements(snapshot)
    assert(snapshot.guid == selected, "achievement UI was given a foreign player")
    displays[#displays + 1] = snapshot
end
function hooksecurefunc(name, callback)
    local original = _G[name]
    _G[name] = function(...)
        local values = { original(...) }
        callback(...)
        return unpackValues(values)
    end
end
local function getInfo(id)
    if metadataMissing[id] then return nil end
    return id, "Achievement " .. id, 10, localDone[id], 1, 2, 10,
        "Complete the raid objective.", 0, "Interface\\Icons\\Achievement_Boss_TheLichKing"
end
local function getComparison(id)
    reads = reads + 1
    local item = responses[id]
    return item and item.completed or false, item and item.month, item and item.day, item and item.year
end
local function emit(guid) InspectorAchievementEvents.scripts.OnEvent(InspectorAchievementEvents, "INSPECT_ACHIEVEMENT_READY", guid) end
local function selectUnit(unit)
    selected = UnitGUID(unit)
    Inspector_Achievements_OnSelection(selected)
    InspectorActiveGUID = selected
end
local function advance(seconds)
    now = now + seconds
    if InspectorAchievementEvents.shown then InspectorAchievementEvents.scripts.OnUpdate(InspectorAchievementEvents, seconds) end
end
local function fresh()
    now, units, selected = 10, { target = A, mouseover = B, player = P }, A
    responses, requests, clears, reads, displays, metadataMissing, localDone = {}, {}, 0, 0, {}, {}, {}
    pendingResult = true
    originalSet = function(unit) requests[#requests + 1] = UnitGUID(unit); return pendingResult end
    originalClear = function() clears = clears + 1; responses = {} end
    SetAchievementComparisonUnit, ClearAchievementComparisonUnit = originalSet, originalClear
    GetStatistic, GetComparisonStatistic = nil, nil
    GetAchievementInfo, GetAchievementComparisonInfo = getInfo, getComparison
    AchievementFrame, AchievementFrameComparison = nil, nil
    InspectFrame = nil
    InspectorCache = { [A] = { guid = A, gs = 5800 }, [B] = { guid = B } }
    InspectorActiveGUID, InspectorState = A, "READY"
    dofile("Inspector_Audit.lua")
end
local count = 0
local function test(name, callback)
    fresh(); callback(); count = count + 1; print("PASS " .. name)
end

test("remote completion is read only after readiness and never comes from the local player", function()
    localDone[4584] = true
    local snapshot = Inspector_Achievements_Request("target")
    assert(snapshot.state == "loading" and reads == 0 and snapshot.items[4584] == nil)
    responses[4583] = { completed = true, month = 10, day = 20, year = 26 }
    emit(A)
    snapshot = Inspector_Achievements_Get(A)
    assert(snapshot.state == "ready" and snapshot.items[4583].completed)
    assert(snapshot.items[4583].year == 26 and not snapshot.items[4584].completed)
    assert(snapshot.criticalDone == 1 and snapshot.criticalTotal == 16 and snapshot.criticalKnown == 16)
    assert(InspectorCache[A].achievements == snapshot and InspectorCache[A].gs == 5800)
    assert(clears == 1 and not InspectorAchievementEvents.shown)
end)

test("legacy GUID-less achievement readiness works for an uncontested request", function()
    Inspector_Achievements_Request("target")
    responses[4597] = { completed = true }
    emit(nil)
    assert(Inspector_Achievements_Get(A).items[4597].completed)
end)

test("a character with no completed raid achievements is distinct from missing data", function()
    Inspector_Achievements_Request("target")
    emit(A)
    local snapshot = Inspector_Achievements_Get(A)
    assert(snapshot.state == "ready" and snapshot.criticalDone == 0)
    assert(snapshot.items[4583].known and not snapshot.items[4583].completed)
end)

test("unrelated achievement-ready events never read a foreign buffer", function()
    Inspector_Achievements_Request("target")
    responses[4584] = { completed = true }
    emit(B)
    assert(reads == 0 and Inspector_Achievements_Get(A).state == "loading")
    responses = {}
    emit(A)
    assert(not Inspector_Achievements_Get(A).items[4584].completed)
end)

test("switching players rejects delayed replies, including ambiguous GUID-less replies", function()
    Inspector_Achievements_Request("target")
    units.target = B
    selectUnit("target")
    Inspector_Achievements_Request("target")
    responses[4583] = { completed = true }
    emit(A); emit(nil)
    assert(reads == 0 and Inspector_Achievements_Get(B).state == "loading")
    responses = { [4816] = { completed = true } }
    emit(B)
    local snapshot = Inspector_Achievements_Get(B)
    assert(snapshot.items[4816].completed and not snapshot.items[4583].completed)
end)

test("foreign comparisons cancel our wait without being cleared or replacing gear", function()
    Inspector_Achievements_Request("target")
    SetAchievementComparisonUnit("mouseover")
    assert(Inspector_Achievements_Get(A).state == "unavailable" and clears == 0)
    responses[4584] = { completed = true }
    emit(B); emit(nil)
    assert(reads == 0 and InspectorCache[A].gs == 5800)
end)

test("a foreign request already in flight cannot supply an untagged reply to a new request", function()
    SetAchievementComparisonUnit("mouseover")
    Inspector_Achievements_Request("target")
    responses[4584] = { completed = true }
    emit(nil)
    assert(reads == 0 and Inspector_Achievements_Get(A).state == "loading")
    emit(A)
    assert(Inspector_Achievements_Get(A).state == "ready")
end)

test("clearing a shared comparison cancels the pending read", function()
    Inspector_Achievements_Request("target")
    ClearAchievementComparisonUnit()
    emit(A)
    assert(Inspector_Achievements_Get(A).state == "unavailable" and reads == 0)
end)

test("achievement timeouts leave gear available and support a fresh retry", function()
    Inspector_Achievements_Request("target")
    advance(6.1)
    assert(Inspector_Achievements_Get(A).state == "unavailable")
    assert(InspectorState == "READY" and InspectorCache[A].gs == 5800)
    Inspector_Achievements_Request("target", true)
    responses[4584] = { completed = true }
    emit(nil)
    assert(Inspector_Achievements_Get(A).items[4584].completed and #requests == 2)
end)

test("self inspection uses local completion and needs no comparison API", function()
    selected, InspectorActiveGUID = P, P
    SetAchievementComparisonUnit, GetAchievementComparisonInfo = nil, nil
    localDone[4584] = true
    local snapshot = Inspector_Achievements_Request("player")
    assert(snapshot.state == "ready" and snapshot.items[4584].completed)
    assert(#requests == 0 and reads == 0 and clears == 0)
end)

test("missing comparison APIs are unavailable rather than an empty achievement record", function()
    GetAchievementComparisonInfo = nil
    local snapshot = Inspector_Achievements_Request("target")
    assert(snapshot.state == "unavailable" and snapshot.items[4583] == nil and #requests == 0)
end)

test("unknown achievement IDs remain unknown and do not count as verified missing", function()
    metadataMissing[4583] = true
    Inspector_Achievements_Request("target")
    emit(A)
    local snapshot = Inspector_Achievements_Get(A)
    assert(snapshot.state == "ready" and not snapshot.items[4583].known and snapshot.criticalKnown == 15)
end)

test("pending and cached achievement requests do not send duplicate packets", function()
    local pendingSnapshot = Inspector_Achievements_Request("target")
    assert(Inspector_Achievements_Request("target") == pendingSnapshot and #requests == 1)
    emit(A)
    local snapshot = Inspector_Achievements_Get(A)
    assert(Inspector_Achievements_Request("target") == snapshot and #requests == 1)
    advance(301)
    assert(Inspector_Achievements_Request("target").state == "loading" and #requests == 2)
end)

test("failed comparison requests never clear a pre-existing comparison", function()
    pendingResult = false
    local snapshot = Inspector_Achievements_Request("target")
    assert(snapshot.state == "unavailable" and clears == 0 and not InspectorAchievementEvents.shown)
end)

test("Blizzard's open comparison is preserved", function()
    AchievementFrame = { IsShown = function() return true end }
    AchievementFrameComparison = AchievementFrame
    local snapshot = Inspector_Achievements_Request("target")
    assert(snapshot.state == "unavailable" and #requests == 0 and clears == 0)
end)

test("target-token changes retain the selected character through a stable token", function()
    Inspector_Achievements_Request("target")
    units.focus, units.target = A, B
    responses[4583] = { completed = true }
    emit(nil)
    assert(Inspector_Achievements_Get(A).items[4583].completed)
end)

test("clearing target while an owned legacy reply is in flight does not lose the achievements", function()
    Inspector_Achievements_Request("target")
    units.target = nil
    responses[4584] = { completed = true }
    emit(nil)
    local snapshot = Inspector_Achievements_Get(A)
    assert(snapshot.state == "ready" and snapshot.items[4584].completed)
    assert(InspectorCache[A].achievements == snapshot)
end)

test("an explicit refresh can recover the selected player from a matching mouseover", function()
    units.target, units.mouseover = nil, A
    assert(Inspector_ResolveAchievementUnit(A, "target", true) == "mouseover")
    assert(Inspector_Achievements_Request("mouseover") == nil and #requests == 0)
    assert(Inspector_Achievements_Request("mouseover", true).state == "loading")
    units.mouseover = B
    responses[4583] = { completed = true }
    emit(nil)
    assert(Inspector_Achievements_Get(A).items[4583].completed and #requests == 1)
end)

test("a different mouseover cannot be used to refresh the selected player's achievements", function()
    units.target = nil
    assert(Inspector_ResolveAchievementUnit(A, "target", true) == nil)
    assert(Inspector_Achievements_Request("mouseover", true) == nil and #requests == 0)
end)

test("Blizzard's inspect token is recovered only when its GUID matches the pinned player", function()
    units.target, units.inspected = nil, A
    InspectFrame = { unit = "inspected" }
    assert(Inspector_ResolveAchievementUnit(A, "target", false) == "inspected")
    units.inspected = B
    assert(Inspector_ResolveAchievementUnit(A, "target", true) == nil)
end)

test("earning an achievement updates a selected self snapshot", function()
    selectUnit("player")
    Inspector_Achievements_Request("player")
    localDone[4584] = true
    InspectorAchievementEvents.scripts.OnEvent(InspectorAchievementEvents, "ACHIEVEMENT_EARNED", 4584)
    assert(Inspector_Achievements_Get(P).items[4584].completed)
end)

test("boss statistics wait for owned readiness and remain separate from milestone totals", function()
    local statReads = 0
    GetStatistic = function() error("remote capture read local statistics") end
    GetComparisonStatistic = function(id)
        statReads = statReads + 1
        return id == 4688 and "1,234" or (id == 4820 and "0" or "--")
    end
    local snapshot = Inspector_Achievements_Request("target")
    assert(statReads == 0 and not next(snapshot.statistics))
    emit(B); assert(statReads == 0)
    emit(A); snapshot = Inspector_Achievements_Get(A)
    assert(snapshot.statistics[4688].value == "1234")
    assert(snapshot.statistics[4820].known and snapshot.statistics[4820].value == "0")
    assert(not snapshot.statistics[4653].known and snapshot.criticalDone == 0)
end)
test("self statistics never fall back to another character when the local API is missing", function()
    selectUnit("player")
    GetComparisonStatistic = function() error("self capture read comparison statistics") end
    local snapshot = Inspector_Achievements_Request("player")
    assert(not snapshot.statistics[4688].known)
    GetStatistic = function() return "17" end
    snapshot = Inspector_Achievements_Request("player", true)
    assert(snapshot.statistics[4688].value == "17")
end)
test("unavailable, negative, fractional, and failed statistic values do not become zero", function()
    GetComparisonStatistic = function(id)
        if id == 4688 then return "-1" end
        if id == 4820 then return "2.5" end
        if id == 4653 then error("server statistic unsupported") end
        return "--"
    end
    Inspector_Achievements_Request("target"); emit(A)
    local stats = Inspector_Achievements_Get(A).statistics
    assert(not stats[4688].known and not stats[4820].known and not stats[4653].known)
end)
test("interrupted achievement comparisons never read another player's statistics", function()
    local statReads = 0
    GetComparisonStatistic = function() statReads = statReads + 1; return "42" end
    Inspector_Achievements_Request("target")
    SetAchievementComparisonUnit("mouseover"); emit(A)
    assert(statReads == 0 and Inspector_Achievements_Get(A).state == "unavailable")
end)

test("ToC and ToGC keep distinct achievements, counts, raid keys, and player sizes", function()
    GetComparisonStatistic = function(id)
        return ({ [4044] = "7", [4046] = "11", [4045] = "2", [4047] = "3" })[id] or "--"
    end
    responses[3917] = { completed = true }
    Inspector_Achievements_Request("target"); emit(A)
    local snapshot = Inspector_Achievements_Get(A)
    assert(snapshot.items[3917].completed and not snapshot.items[3918].completed)
    assert(snapshot.statistics[4044].value == "7" and snapshot.statistics[4045].value == "2")
    assert(snapshot.statistics[4046].value == "11" and snapshot.statistics[4047].value == "3")
    for _, milestone in ipairs(Inspector_RaidMilestones) do
        if milestone.key == "togc" or milestone.key == "insanity" then assert(milestone.raid == "TOGC") end
        if milestone.key == "toc" then assert(milestone.raid == "TOC") end
    end
    for _, stat in ipairs(Inspector_RaidStatistics) do
        if stat.key == "toc_clears" then assert(stat.raid == "TOC" and stat.ids[1] == 4044 and stat.ids[2] == 4046) end
        if stat.key == "togc_clears" then assert(stat.raid == "TOGC" and stat.ids[1] == 4045 and stat.ids[2] == 4047) end
    end
end)

print(string.format("%d achievement regression scenarios passed (%s)", count, _VERSION))
