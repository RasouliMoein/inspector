-- Raid arrangement for the original 3.3.5a client.
-- Native API usage: Blizzard_RaidUI.lua, RaidGroupButton_OnDragStop.
-- Resolve identities against the live roster before every operation; indices
-- are transient. Display server-confirmed membership instead of optimistic moves.
local pending
local TIMEOUT = 5
local events = CreateFrame("Frame", "InspectorRaidEvents")
events:Hide()

local function Status(message)
    if Inspector_SetStatus then Inspector_SetStatus(message) end
end
local function Refresh()
    if Inspector_Raid_UpdateUI then Inspector_Raid_UpdateUI() end
    if Inspector_Inspector_UpdateRaidGroups then Inspector_Inspector_UpdateRaidGroups() end
end
function Inspector_Raid_GetRoster()
    local roster = { members = {}, groups = {}, count = GetNumRaidMembers(), complete = true }
    for group = 1, 8 do roster.groups[group] = {} end
    for i = 1, roster.count do
        local name, rank, group, level, class, classFile, zone, online, dead, role = GetRaidRosterInfo(i)
        if not name or not group or group < 1 or group > 8 then
            roster.complete = false
        else
            local member = { index = i, guid = UnitGUID("raid" .. i), name = name, rank = rank or 0,
                group = group, level = level, class = classFile, className = class, zone = zone,
                online = online == true or online == 1, dead = dead == true or dead == 1, role = role }
            roster.members[#roster.members + 1] = member
            local list = roster.groups[group]
            list[#list + 1] = member
            if #list > 5 then roster.complete = false end
        end
    end
    return roster
end
function Inspector_Raid_FindMember(roster, identity)
    if not identity then return end
    local guid = type(identity) == "table" and identity.guid
    local name = type(identity) == "table" and identity.name or identity
    for _, member in ipairs(roster.members) do
        if (guid and member.guid == guid) or (not guid and member.name == name) then return member end
    end
end
function Inspector_Raid_GetPending() return pending end
function Inspector_Raid_CanManage(roster)
    roster = roster or Inspector_Raid_GetRoster()
    if roster.count == 0 then return false, "Join a raid to arrange groups." end
    if not roster.complete then return false, "Raid roster is updating. Try again shortly." end
    if not (IsRaidLeader() or IsRaidOfficer()) then return false, "Raid leader or assistant permission required." end
    if InCombatLockdown() then return false, "Group changes are paused during combat." end
    if type(SetRaidSubgroup) ~= "function" and type(SwapRaidSubgroup) ~= "function" then
        return false, "Raid group management is unavailable on this client."
    end
    if pending then return false, "Waiting for the server's roster update..." end
    return true
end
local function Reject(message)
    Status(message); Refresh(); return false, message
end
local function Finish(message)
    pending = nil; events:Hide(); Status(message); Refresh()
end
function Inspector_Raid_OnRosterChanged()
    if pending then
        local roster = Inspector_Raid_GetRoster()
        if roster.complete then
            local first = Inspector_Raid_FindMember(roster, pending.first)
            local second = pending.second and Inspector_Raid_FindMember(roster, pending.second)
            if not first or (pending.second and not second) then
                Finish("Raid change cancelled: a selected player left the raid."); return
            end
            if first.group == pending.destination and (not pending.second or second.group == pending.origin) then
                Finish(pending.second and "Raid group swap confirmed." or (first.name .. " is now in group " .. first.group .. ".")); return
            end
        end
    end
    Refresh()
end
local function Submit(api, first, destination, second)
    pending = { first = { guid = first.guid, name = first.name }, origin = first.group,
        destination = destination, started = GetTime(), second = second and { guid = second.guid, name = second.name } }
    -- Set pending before calling the API: forks may deliver roster events inline.
    local ok, result = pcall(api, first.index, second and second.index or destination)
    if not ok or result == false then
        Finish("The client rejected the raid change. Refresh the roster and try again."); return false
    end
    if pending then events:Show(); Status("Raid change requested. Waiting for the server..."); Refresh() end
    return true
end
function Inspector_Raid_MoveMember(identity, destination)
    if type(destination) ~= "number" or destination < 1 or destination > 8 or destination ~= math.floor(destination) then
        return Reject("Raid group must be between 1 and 8.")
    end
    local roster = Inspector_Raid_GetRoster()
    local allowed, reason = Inspector_Raid_CanManage(roster)
    if not allowed then return Reject(reason) end
    local member = Inspector_Raid_FindMember(roster, identity)
    if not member then return Reject("That player is no longer in your raid. Select them again.") end
    if member.group == destination then return Reject(member.name .. " is already in group " .. destination .. ".") end
    if #roster.groups[destination] >= 5 then return Reject("Group " .. destination .. " is full. Use Swap to exchange two players.") end
    if type(SetRaidSubgroup) ~= "function" then return Reject("This client does not support raid group moves.") end
    return Submit(SetRaidSubgroup, member, destination)
end
function Inspector_Raid_SwapMembers(firstIdentity, secondIdentity)
    local roster = Inspector_Raid_GetRoster()
    local allowed, reason = Inspector_Raid_CanManage(roster)
    if not allowed then return Reject(reason) end
    local first = Inspector_Raid_FindMember(roster, firstIdentity)
    local second = Inspector_Raid_FindMember(roster, secondIdentity)
    if not first or not second then return Reject("A selected player left the raid. Select both players again.") end
    if first.index == second.index then return Reject("Choose a different player to swap with.") end
    if first.group == second.group then return Reject("Both players are already in the same group.") end
    if type(SwapRaidSubgroup) ~= "function" then return Reject("This client does not support raid group swaps.") end
    return Submit(SwapRaidSubgroup, first, second.group, second)
end
for _, event in ipairs({ "RAID_ROSTER_UPDATE", "PARTY_MEMBERS_CHANGED", "PARTY_LEADER_CHANGED", "PLAYER_ENTERING_WORLD",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do events:RegisterEvent(event) end
events:SetScript("OnEvent", Inspector_Raid_OnRosterChanged)
events:SetScript("OnUpdate", function()
    if pending and GetTime() - pending.started >= TIMEOUT then
        Finish("Raid change was not confirmed. Check the roster before trying again.")
    end
end)
