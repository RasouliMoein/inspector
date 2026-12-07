-- Run the real item and whole-gear audits against independent link/tooltip
-- fixtures: tooltip presentation must not override occupied gem fields.
local fixture
tinsert = table.insert
function CreateFrame(_, name)
    local frame = {}
    function frame:SetOwner() end
    function frame:RegisterEvent() end
    function frame:SetScript() end
    function frame:Hide() end
    function frame:ClearLines() self.lines = {} end
    function frame:NumLines() return #self.lines end
    function frame:SetHyperlink()
        local lines = name == "InspectorBaseTip" and fixture.baseLines or fixture.lines
        self.lines = lines or {}
        for i, value in ipairs(self.lines) do
            local text = value
            _G[name .. "TextLeft" .. i] = {
                GetText = function() return text end,
                GetTextColor = function() return 0, 1, 0 end,
            }
        end
    end
    return frame
end
function GetItemInfo(link)
    if fixture.uncached then return nil end
    return "Item", link, 4, 264, 80, "Armor", "Leather", 1, "INVTYPE_WAIST"
end
local function itemStats(_, stats)
    for key, count in pairs(fixture.stats or {}) do stats[key] = count end
    return stats
end
function UnitClass() return "Rogue", "ROGUE" end
function UnitLevel() return 80 end

dofile("Inspector_Constants.lua")
dofile("Inspector_Audit.lua")

local count = 0
local function test(name, callback)
    fixture = {
        stats = { EMPTY_SOCKET_RED = 1, EMPTY_SOCKET_YELLOW = 1 },
        baseLines = { "Vengeful Noose", "Red Socket", "Yellow Socket", "Socket Bonus: +6 Agility" },
        lines = { "Vengeful Noose", "+120 Agility", "+34 Agility", "+34 Agility", "+34 Agility", "Socket Bonus: +6 Agility" },
    }
    EMPTY_SOCKET_RED, EMPTY_SOCKET_YELLOW, EMPTY_SOCKET_NO_COLOR = nil, nil, nil
    GetItemStats = itemStats
    callback()
    count = count + 1
    print("PASS " .. name)
end
local function belt(g1, g2, g3, g4)
    return string.format("item:50995:0:%d:%d:%d:%d:0:0:80", g1 or 0, g2 or 0, g3 or 0, g4 or 0)
end
local function check(link, slot, sockets, filled, missing, buckle)
    local result = Inspector_AuditGems(link, slot or 6, 80)
    assert(result.totalSockets == sockets, "socket total: " .. result.totalSockets .. " expected " .. sockets)
    assert(result.socketedCount == filled, "filled sockets: " .. result.socketedCount)
    assert(result.missing == missing, "missing gems: " .. result.missing)
    assert(result.missingBuckle == (buckle or false), "incorrect buckle warning")
    return result
end

test("Vengeful Noose with three identical Jewelcrafting gems is 3/3", function()
    local result = check(belt(3733, 3733, 3733), 6, 3, 3, 0)
    assert(result.isFull and result.lowTierGems == 0)
    assert(result.gemText:find("3/3 Gems", 1, true))
end)
test("occupied JC socket with empty tooltip label cannot invent a fourth socket", function()
    table.insert(fixture.lines, 6, "Prismatic Socket")
    assert(check(belt(3733, 3733, 3733), 6, 3, 3, 0).isFull)
end)
test("all JC socket descriptions can lag behind occupied gem fields", function()
    fixture.lines = { "Vengeful Noose", "Yellow Socket", "Red Socket", "Prismatic Socket", "Socket Bonus: +6 Agility" }
    assert(check(belt(3733, 3733, 3733), 6, 3, 3, 0).isFull)
end)
test("extra tooltip prose mentioning Socket is not an empty socket", function()
    fixture.lines[#fixture.lines + 1] = "Socket Bonus requirements not met"
    fixture.lines[#fixture.lines + 1] = "Socketed gems require Jewelcrafting (350)"
    check(belt(3733, 3733, 3733), 6, 3, 3, 0)
end)
test("an empty buckle socket still reports one missing gem", function()
    fixture.lines = { "Vengeful Noose", "+34 Agility", "+34 Agility", "Prismatic Socket", "Socket Bonus: +6 Agility" }
    assert(not check(belt(3733, 3733), 6, 3, 2, 1).isFull)
end)
test("a genuine empty native socket with filled buckle remains missing", function()
    fixture.lines = { "Vengeful Noose", "+34 Agility", "Red Socket", "+34 Agility", "Socket Bonus: +6 Agility" }
    check(belt(3733, 0, 3733), 6, 3, 2, 1)
end)
test("a belt without a buckle reports missing buckle rather than missing gem", function()
    fixture.lines = { "Vengeful Noose", "+34 Agility", "+34 Agility", "Socket Bonus: +6 Agility" }
    check(belt(3733, 3733), 6, 2, 2, 0, true)
end)
test("an entirely empty buckled belt reports all three sockets", function()
    fixture.lines = { "Vengeful Noose", "Red Socket", "Yellow Socket", "Prismatic Socket" }
    check(belt(), 6, 3, 0, 3)
end)
test("localized colored empty socket labels are recognized", function()
    EMPTY_SOCKET_NO_COLOR = "Farbloser Sockel"
    fixture.lines = { "Vengeful Noose", "+34 Agility", "+34 Agility", "  |cff999999Farbloser Sockel|r  " }
    check(belt(3733, 3733), 6, 3, 2, 1)
end)
test("base tooltip fallback recognizes localized natural sockets", function()
    GetItemStats = nil
    EMPTY_SOCKET_RED, EMPTY_SOCKET_YELLOW = "Roter Sockel", "Gelber Sockel"
    fixture.baseLines = { "Vengeful Noose", "Roter Sockel", "Gelber Sockel", "Socket addon information" }
    check(belt(3733, 3733, 3733), 6, 3, 3, 0)
end)
test("native sockets remain known even when occupied tooltip lines are absent", function()
    fixture.lines = { "Item", "Durability 40 / 40" }
    check(belt(3733), 5, 2, 1, 1)
end)
test("non-belt slots do not acquire phantom extra sockets", function()
    fixture.lines = { "Item", "+34 Agility", "+34 Agility", "Red Socket" }
    check(belt(3733, 3733), 5, 2, 2, 0)
end)
test("Blacksmith wrist and hand sockets keep genuine empty socket warnings", function()
    fixture.stats = {}
    fixture.baseLines = { "Item", "Durability 40 / 40" }
    fixture.lines = { "Item", "Prismatic Socket" }
    check(belt(), 9, 1, 0, 1)
    check(belt(), 10, 1, 0, 1)
    fixture.lines = { "Item", "+34 Agility" }
    check(belt(3733), 9, 1, 1, 0)
end)
test("uncached base data preserves actual tooltip socket evidence", function()
    fixture.uncached, fixture.stats, fixture.baseLines = true, {}, {}
    fixture.lines = { "Item", "+34 Agility", "Red Socket", "Blue Socket" }
    check(belt(3733), 5, 3, 1, 2)
end)
test("four occupied gem fields and empty link fields retain their positions", function()
    check(belt(3733, 3733, 3733, 3733), 6, 4, 4, 0)
    fixture.lines = { "Vengeful Noose", "Yellow Socket", "+34 Agility", "+34 Agility" }
    check("item:50995:0::3733:3733:0:0:0:80", 6, 3, 2, 1)
end)
test("whole gear audit does not flag a fully JC-gemmed Vengeful Noose", function()
    table.insert(fixture.lines, 6, "Prismatic Socket")
    local data, enchants, missing, sockets, _, _, missingSlots, lowTier = Inspector_AuditAllGear(
        "target", { [6] = { link = belt(3733, 3733, 3733), equipLoc = "INVTYPE_WAIST" } })
    assert(missing == 0 and #missingSlots == 0 and sockets == 3)
    assert(enchants == 0 and data[6].enchant.enchantText == "Buckled")
    assert(lowTier == 0 and data[6].gems.isFull)
end)

test("gem icons resolve item links rather than interpreting socket enchant IDs as items", function()
    local originalInfo = GetItemInfo
    GetItemGem = function(link, index)
        assert(link == "item:50995:0:3733:3733:0:0:0:0:80")
        return "Actual gem", "item:99001:0:0:0:0:0:0:0"
    end
    GetItemInfo = function(link)
        assert(link:find("item:99001:", 1, true))
        return "Actual gem", link, 4, 80, 80, "Gem", "Red", 1, "", "GemIcon"
    end
    local slots = Inspector_GetSocketDisplay("item:50995:0:3733:3733:0:0:0:0:80", { totalSockets = 3 })
    assert(#slots == 3 and slots[1].enchantID == 3733 and slots[1].link:find("99001", 1, true))
    assert(slots[1].icon == "GemIcon" and slots[2].filled and not slots[3].filled)
    GetItemInfo, GetItemGem = originalInfo, nil
end)
test("socket display preserves empty positions and distinguishes uncached from empty gems", function()
    local slots = Inspector_GetSocketDisplay("item:50995:0::3733:3733:0:0:0:80", { totalSockets = 3 })
    assert(#slots == 3 and not slots[1].filled and slots[2].filled and slots[3].filled)
    assert(slots[2].icon == nil and slots[2].link == nil)
end)

print("All " .. count .. " gem audit scenarios passed")
