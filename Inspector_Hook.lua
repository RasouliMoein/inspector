-------------------------------------------------------------------------------
--                          Inspector_Hook.lua                               --
-- Intentional inspect hooks: catches /inspect, InspectUnit, and user inspects.--
-- Strictly IGNORES background mouseover/tooltip queries.                    --
-- Does NOT touch or write on Blizzard's normal Inspect UI.                  --
-- WoW 3.3.5a compatible (Interface: 30300).                                 --
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
-- Explicit inspect selection and ownership of the shared inspect response.
-- Background requests never select the displayed player.
-------------------------------------------------------------------------------

local selectedGUID
local selectedUnit
local lastRequestGUID
local lastRequestTime
local readyGUID
local ambiguousUntaggedResponse = false

function Inspector_IsMouseoverUnit(unit)
    return type(unit) == "string" and string.sub(unit, 1, 9) == "mouseover"
end

function Inspector_IsSelectedInspectGUID(guid)
    return guid ~= nil and guid == selectedGUID
end

function Inspector_LockInspectUnit(unit, supersededRequest)
    local guid = unit and UnitGUID(unit)
    if not guid or Inspector_IsMouseoverUnit(unit) then return false end
    selectedGUID = guid
    selectedUnit = unit
    if Inspector_Achievements_OnSelection then Inspector_Achievements_OnSelection(guid) end
    readyGUID = nil
    ambiguousUntaggedResponse = supersededRequest == true
    return true
end

-- Unit tokens such as "target" can change identity while a reply is in flight.
-- Resolve only tokens that still identify the selected GUID; never use mouseover.
function Inspector_ResolveInspectUnit(guid, preferredUnit)
    if not guid then return nil end
    local function Matches(unit)
        return unit and not Inspector_IsMouseoverUnit(unit)
            and UnitExists(unit) and UnitGUID(unit) == guid
    end
    if Matches(preferredUnit) then return preferredUnit end
    if Matches(selectedUnit) then return selectedUnit end
    for _, unit in ipairs({ "player", "target", "focus" }) do
        if Matches(unit) then return unit end
    end
    for i = 1, GetNumRaidMembers() do
        local unit = "raid" .. i
        if Matches(unit) then return unit end
    end
    for i = 1, GetNumPartyMembers() do
        local unit = "party" .. i
        if Matches(unit) then return unit end
    end
    return nil
end

function Inspector_CanAdoptInspectRequest(unit)
    return lastRequestGUID ~= nil and UnitGUID(unit) == lastRequestGUID
        and lastRequestTime ~= nil and (GetTime() - lastRequestTime) <= 0.1
end

function Inspector_InspectRequestWasInterrupted(guid)
    return guid ~= nil and lastRequestGUID ~= guid
end

function Inspector_AcceptInspectReady(eventGUID, expectedGUID)
    -- Even a rejected event may have replaced the client's talent buffer.
    readyGUID = nil
    if not Inspector_IsSelectedInspectGUID(expectedGUID) then return false end
    -- Some 3.3.5 clients emit INSPECT_TALENT_READY without a GUID. In that
    -- case the latest NotifyInspect request must still belong to our player.
    if lastRequestGUID ~= expectedGUID then return false end
    if eventGUID ~= nil and eventGUID ~= expectedGUID then return false end
    if eventGUID == nil and ambiguousUntaggedResponse then return false end
    readyGUID = expectedGUID
    return true
end

function Inspector_InspectBufferMatches(guid)
    return Inspector_IsSelectedInspectGUID(guid)
        and readyGUID == guid and lastRequestGUID == guid
end

-- A post-hook cannot prevent the server's shared buffer from being overwritten.
-- Suppress only cross-player mouseover requests during our bounded foreground wait.
-- Forward every other call, with its arguments and return values unchanged.
-- ClearInspectPlayer is never blocked, and mouseovers resume as soon as the
-- request succeeds, is cancelled, or times out (no window-lifetime API lock).
local originalNotifyInspect = NotifyInspect
function NotifyInspect(unit, ...)
    local guid = unit and UnitGUID(unit)
    local foregroundWait = selectedGUID and InspectorState == "WAITING"
        and InspectorPendingGUID == selectedGUID
    if foregroundWait and Inspector_IsMouseoverUnit(unit) and guid ~= selectedGUID then
        return
    end
    if foregroundWait and guid ~= selectedGUID then
        -- Other explicit requests are allowed. If replies have no GUID, their
        -- ownership is ambiguous for this session; fail closed until a fresh
        -- explicit inspection rather than guessing whose talents/gear arrived.
        ambiguousUntaggedResponse = true
    end
    lastRequestGUID = unit and UnitGUID(unit) or nil
    lastRequestTime = GetTime()
    readyGUID = nil
    InspectorLastInspectPacketTime = lastRequestTime
    return originalNotifyInspect(unit, ...)
end

if type(ClearInspectPlayer) == "function" then
    hooksecurefunc("ClearInspectPlayer", function()
        lastRequestGUID = nil
        readyGUID = nil
    end)
end

-- ============================================================
-- USER INSPECT INITIATED HOOK
-- Catches /inspect, target frame right-click Inspect, and macros.
-- NEVER triggers on "mouseover".
-- ============================================================
function Inspector_OnInspectInitiated(unit)
    if not unit or Inspector_IsMouseoverUnit(unit) or not UnitExists(unit) or not UnitIsPlayer(unit) then
        return
    end
    if InspectorDB and InspectorDB.autoOpen then
        if InspectorFrame then InspectorFrame:Show() end
    end

    -- Use the same selection and request pipeline as Inspector's own buttons.
    -- InspectUnit normally just sent NotifyInspect; adopt that request instead
    -- of sending a duplicate packet or maintaining a second state machine.
    Inspector_TryInspect(unit, false, true)
end

-- ============================================================
-- GLOBAL HOOK ON USER INSPECT ACTION
-- InspectUnit is ONLY called when the player intentionally inspects
-- (via /inspect or right-click unit menu -> Inspect).
-- ============================================================
local function OnBlizzardInspectUnit(unit)
    if unit and not Inspector_IsMouseoverUnit(unit) then
        Inspector_OnInspectInitiated(unit)
    end
end

local inspectHookInstalled = false
local function InstallInspectHook()
    if inspectHookInstalled or type(InspectUnit) ~= "function" then return end
    hooksecurefunc("InspectUnit", OnBlizzardInspectUnit)
    inspectHookInstalled = true
end

-- InspectUnit may be provided by Blizzard_InspectUI and loaded on demand.
-- Retry when that addon loads instead of failing addon startup on clients
-- where the function is not available yet.
local inspectHookEvents = CreateFrame("Frame", "InspectorInspectHookEvents")
inspectHookEvents:RegisterEvent("ADDON_LOADED")
inspectHookEvents:SetScript("OnEvent", function(_, _, addonName)
    if addonName == "Blizzard_InspectUI" then
        InstallInspectHook()
    end
end)

InstallInspectHook()

-- The session coordinator handles the shared buffer and foreground priority.
-- This module only connects explicit Blizzard inspect actions to that pipeline.
