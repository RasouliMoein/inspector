-- Real raid management against a mutable server roster and native API shims.
local units, now, leader, officer, combat, calls, status
function CreateFrame(_, name)
    local f = { scripts = {}, events = {}, shown = false }
    function f:RegisterEvent(event) self.events[event] = true end
    function f:SetScript(event, callback) self.scripts[event] = callback end
    function f:Show() self.shown = true end
    function f:Hide() self.shown = false end
    function f:IsShown() return self.shown end
    _G[name] = f; return f
end
function GetNumRaidMembers() return #units end
function GetRaidRosterInfo(i)
    local m = units[i]
    return m.name, m.rank or 0, m.group, 80, "Mage", "MAGE", "Icecrown Citadel", m.online ~= false, false, m.role
end
function UnitGUID(unit) local i = tonumber(unit:match("^raid(%d+)$")); return i and units[i] and units[i].guid end
function GetTime() return now end
function IsRaidLeader() return leader end
function IsRaidOfficer() return officer end
function InCombatLockdown() return combat end
function Inspector_SetStatus(message) status = message end
local function emit() InspectorRaidEvents.scripts.OnEvent(InspectorRaidEvents, "RAID_ROSTER_UPDATE") end
local function fresh(size)
    units, now, leader, officer, combat, calls, status = {}, 10, true, false, false, {}, nil
    for i = 1, (size or 10) do units[i] = { name = "Player" .. i, guid = "GUID-" .. i, group = math.ceil(i / 5) } end
    SetRaidSubgroup = function(i, group) calls[#calls + 1] = { "move", i, group } end
    SwapRaidSubgroup = function(i, j) calls[#calls + 1] = { "swap", i, j } end
    dofile("Inspector_Raid.lua")
end
local count = 0
local function test(name, fn) fresh(); fn(); count = count + 1; print("PASS " .. name) end
test("raid snapshot includes eight groups and all 40 members", function()
    fresh(40); units[1].rank, units[1].role, units[40].online = 2, "MAINTANK", false
    local roster = Inspector_Raid_GetRoster()
    assert(roster.complete and roster.count == 40 and #roster.members == 40)
    for i = 1, 8 do assert(#roster.groups[i] == 5) end
    assert(roster.members[1].rank == 2 and roster.members[1].role == "MAINTANK")
    assert(not roster.members[40].online)
end)
test("moves are requested once and displayed only after server confirmation", function()
    assert(Inspector_Raid_MoveMember({ guid = "GUID-1", name = "Player1" }, 3))
    assert(#calls == 1 and calls[1][1] == "move" and calls[1][2] == 1 and calls[1][3] == 3)
    assert(units[1].group == 1 and Inspector_Raid_GetPending())
    emit(); assert(Inspector_Raid_GetPending())
    units[1].group = 3; emit()
    assert(not Inspector_Raid_GetPending() and status:find("now in group 3", 1, true))
end)
test("move resolves the selected GUID after raid index reordering", function()
    local selected = { guid = "GUID-1", name = "Player1" }
    units[1], units[7] = units[7], units[1]
    assert(Inspector_Raid_MoveMember(selected, 3))
    assert(calls[1][2] == 7)
end)
test("a matching name cannot substitute for a departed player's GUID", function()
    units[1].guid = "DIFFERENT-GUID"
    assert(not Inspector_Raid_MoveMember({ guid = "GUID-1", name = "Player1" }, 3))
    assert(#calls == 0)
end)
test("full groups require a swap and no-op moves are rejected", function()
    assert(not Inspector_Raid_MoveMember("Player1", 2))
    assert(status:find("full", 1, true))
    assert(not Inspector_Raid_MoveMember("Player1", 1))
    assert(not Inspector_Raid_MoveMember("Player1", 0))
    assert(not Inspector_Raid_MoveMember("Player1", 9))
    assert(not Inspector_Raid_MoveMember("Player1", 2.5))
    assert(#calls == 0)
end)
test("two full groups swap through the native API and confirm both memberships", function()
    assert(Inspector_Raid_SwapMembers({ guid = "GUID-1" }, { guid = "GUID-6" }))
    assert(#calls == 1 and calls[1][1] == "swap" and calls[1][2] == 1 and calls[1][3] == 6)
    units[1].group = 2; emit(); assert(Inspector_Raid_GetPending())
    units[6].group = 1; emit(); assert(not Inspector_Raid_GetPending())
end)
test("same-player, same-group, and missing-player swaps never mutate the roster", function()
    assert(not Inspector_Raid_SwapMembers("Player1", "Player1"))
    assert(not Inspector_Raid_SwapMembers("Player1", "Player2"))
    assert(not Inspector_Raid_SwapMembers("Player1", "Departed"))
    assert(#calls == 0)
end)
test("leader and assistant permissions are checked again on every operation", function()
    leader = false
    assert(not Inspector_Raid_MoveMember("Player1", 3))
    assert(not Inspector_Raid_SwapMembers("Player1", "Player6"))
    assert(#calls == 0)
    officer = true
    assert(Inspector_Raid_MoveMember("Player1", 3) and #calls == 1)
end)
test("combat and solo mode prevent move and swap API calls", function()
    combat = true
    assert(not Inspector_Raid_MoveMember("Player1", 3))
    assert(not Inspector_Raid_SwapMembers("Player1", "Player6"))
    combat = false; units = {}
    assert(not Inspector_Raid_MoveMember("Player1", 3))
    assert(#calls == 0)
end)
test("pending changes block duplicate requests and expire without retrying", function()
    assert(Inspector_Raid_MoveMember("Player1", 3))
    assert(not Inspector_Raid_MoveMember("Player2", 4))
    assert(not Inspector_Raid_SwapMembers("Player2", "Player6"))
    now = now + 5; InspectorRaidEvents.scripts.OnUpdate()
    assert(not Inspector_Raid_GetPending() and #calls == 1 and status:find("not confirmed", 1, true))
end)
test("departures cancel outstanding moves", function()
    assert(Inspector_Raid_MoveMember({ guid = "GUID-1" }, 3))
    table.remove(units, 1); emit()
    assert(not Inspector_Raid_GetPending() and status:find("left the raid", 1, true))
end)
test("an incomplete roster cannot be used for group capacities or identities", function()
    units[6].name = nil
    assert(not Inspector_Raid_GetRoster().complete)
    assert(not Inspector_Raid_MoveMember("Player1", 2))
    assert(#calls == 0)
end)
test("missing APIs and rejected requests leave no phantom pending operation", function()
    SetRaidSubgroup = nil
    assert(not Inspector_Raid_MoveMember("Player1", 3))
    SwapRaidSubgroup = nil
    assert(not Inspector_Raid_CanManage())
    SetRaidSubgroup = function() error("server denied") end
    assert(not Inspector_Raid_MoveMember("Player1", 3) and not Inspector_Raid_GetPending())
    SetRaidSubgroup = function() return false end
    assert(not Inspector_Raid_MoveMember("Player1", 3) and not Inspector_Raid_GetPending())
end)
test("synchronous fork roster events complete without leaving a stale timer", function()
    SetRaidSubgroup = function(i, group) units[i].group = group; emit() end
    assert(Inspector_Raid_MoveMember("Player1", 3))
    assert(not Inspector_Raid_GetPending() and not InspectorRaidEvents:IsShown())
end)
test("offline members without a unit GUID retain their full roster name", function()
    units[1].name, units[1].guid, units[1].online = "Player-Realm", nil, false
    assert(not Inspector_Raid_MoveMember("Player", 3))
    assert(Inspector_Raid_MoveMember({ name = "Player-Realm" }, 3))
    assert(calls[1][2] == 1)
end)
print(string.format("%d raid management scenarios passed (%s)", count, _VERSION))
