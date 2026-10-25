-- Load the real TOC without preloading any addon helpers. This also exercises
-- the cached file list from before the standalone session file was introduced.
local required = {
    "Inspector_IsMouseoverUnit", "Inspector_IsSelectedInspectGUID",
    "Inspector_LockInspectUnit", "Inspector_ResolveInspectUnit",
    "Inspector_CanAdoptInspectRequest", "Inspector_InspectRequestWasInterrupted",
    "Inspector_AcceptInspectReady", "Inspector_InspectBufferMatches",
    "Inspector_Achievements_Request", "Inspector_ResolveAchievementUnit",
}
local function AssertHelpers()
    for _, name in ipairs(required) do
        assert(type(_G[name]) == "function", name .. " missing during startup")
    end
end
local unpackValues = unpack or table.unpack
local packets = 0
function CreateFrame(_, name)
    local frame = { scripts = {} }
    function frame:SetScript(event, callback) self.scripts[event] = callback end
    function frame:RegisterEvent() end
    function frame:SetOwner() end
    function frame:Show() self.shown = true end
    function frame:Hide() self.shown = false end
    function frame:IsShown() return self.shown end
    if name then _G[name] = frame end
    return frame
end
function hooksecurefunc(name, callback)
    if name == "InspectUnit" then AssertHelpers() end
    local original = _G[name]
    _G[name] = function(...)
        local values = { original(...) }
        callback(...)
        return unpackValues(values)
    end
end
function NotifyInspect() packets = packets + 1 end
function ClearInspectPlayer() end
function InspectUnit(unit) NotifyInspect(unit) end
function GetTime() return 10 end
function UnitExists(unit) return unit == "target" or unit == "player" end
function UnitGUID(unit) return UnitExists(unit) and "GUID-" .. unit or nil end
function UnitName(unit) return UnitExists(unit) and unit or nil end
function UnitIsPlayer(unit) return UnitExists(unit) end
function UnitIsUnit(left, right) return left == right end
function UnitClass() return "Mage", "MAGE" end
function UnitLevel() return 80 end
function UnitFactionGroup() return "Alliance" end
function GetGuildInfo() return nil end
function GetNumRaidMembers() return 0 end
function GetNumPartyMembers() return 0 end
function CanInspect() return true end
function CheckInteractDistance() return true end
function InCombatLockdown() return false end
function GetInventoryItemLink() return nil end
function GetActiveTalentGroup() return 1 end
function GetTalentTabInfo(index) return "Tree", nil, index == 1 and 71 or 0 end
function wipe(value) for key in pairs(value) do value[key] = nil end end
SlashCmdList = {}
StaticPopupDialogs = {}
InspectorDB = {}

local loaded = 0
for line in io.lines("Inspector.toc") do
    local path = line:match("^%s*(.-)%s*$")
    if path ~= "" and path:sub(1, 1) ~= "#" then
        assert(path ~= "Inspector_InspectSession.lua", "startup still depends on a newly added TOC file")
        assert(path ~= "Inspector_Achievements.lua", "achievement startup still depends on a newly added TOC file")
        dofile((path:gsub("\\", "/")))
        loaded = loaded + 1
    end
end
AssertHelpers()
local achievementRequest = Inspector_Achievements_Request
dofile("Inspector_Achievements.lua")
assert(Inspector_Achievements_Request == achievementRequest, "cached achievement placeholder replaced the initialized coordinator")
assert(type(Inspector_TryInspect) == "function")
-- Test the right-click Inspect path from the reported stack trace. Avoid
-- constructing UI widgets: this test checks startup and callback availability.
local displayed
function Inspector_SetStatus() end
function Inspector_EnableButton() end
function Inspector_UpdateDisplay(data) displayed = data end
InspectUnit("target")
assert(packets == 1 and InspectorPendingGUID == "GUID-target")
InspectorEventFrame.scripts.OnEvent(InspectorEventFrame, "UNIT_INVENTORY_CHANGED", "target")
InspectorEventFrame.scripts.OnEvent(InspectorEventFrame, "INSPECT_READY", "GUID-target")
assert(displayed and displayed.guid == "GUID-target" and InspectorState == "READY")
print(string.format("PASS TOC startup: %d files; helpers ready before hook installation; right-click Inspect completes", loaded))
