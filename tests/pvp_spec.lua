-- PvP classification uses original item links and never treats resilience gems
-- on PvE equipment as proof that the underlying item is a PvP item.
dofile("Inspector_Constants.lua")
local items, activeLines
function CreateFrame(_, name)
    local f = {}
    function f:SetOwner() end
    function f:ClearLines() activeLines = {} end
    function f:SetHyperlink(link)
        local parsed = Inspector_ParseItemLink(link)
        activeLines = items[parsed.itemId].tooltip or {}
        for i, line in ipairs(activeLines) do
            local entry = line
            _G[name .. "TextLeft" .. i] = {
                GetText = function() return entry.text end,
                GetTextColor = function() if entry.active then return 0, 1, 0 end; return .5, .5, .5 end,
            }
        end
    end
    function f:NumLines() return #activeLines end
    return f
end
function GetItemInfo(link)
    local item = items[Inspector_ParseItemLink(link).itemId]
    return item and item.name
end
function GetItemStats(link, stats)
    local p = Inspector_ParseItemLink(link)
    local item = items[p.itemId]
    stats.ITEM_MOD_RESILIENCE_RATING_SHORT = (item.base or 0) + (p.gem1 > 0 and 20 or 0) + (p.enchantId > 0 and 15 or 0)
end
local count = 0
local function test(name, fn)
    items, activeLines = {}, {}
    dofile("Inspector_PvP.lua")
    fn(); count = count + 1; print("PASS " .. name)
end
local function scan(link) return Inspector_ScanPvP("target", { [1] = { link = link } }) end
test("inherent resilience classifies PvP equipment and preserves gem/enchant totals", function()
    items[100] = { name = "PvP helm", base = 100 }
    local slots, total, pvp, equipped, base, extra = scan("item:100:1:1:0:0:0:0:0")
    assert(slots[1].isPvP and pvp == 1 and equipped == 1)
    assert(total == 135 and base == 100 and extra == 35)
end)
test("resilience gems and enchants on PvE equipment do not flag the item as PvP", function()
    items[101] = { name = "Raid helm" }
    local slots, total, pvp = scan("item:101:1:1:0:0:0:0:0")
    assert(not slots[1].isPvP and pvp == 0 and total == 35)
    assert(slots[1].hasResilGems)
end)
test("lowercase equip-effect resilience is recognized by the tooltip fallback", function()
    items[102] = { name = "Equip-effect trinket", tooltip = { { text = "Equip: Improves your resilience rating by 84." } } }
    local slots, total, pvp = scan("item:102:0:0:0:0:0:0:0")
    assert(slots[1].isPvP and pvp == 1 and total == 84)
end)
test("inactive set bonuses and requirement text do not invent resilience", function()
    items[103] = { name = "Raid helm", tooltip = {
        { text = "(2) Set: Increases resilience rating by 50." }, { text = "Requires 20 Resilience" },
    } }
    local slots, total, pvp = scan("item:103:0:0:0:0:0:0:0")
    assert(not slots[1].isPvP and total == 0 and pvp == 0)
end)
test("known PvP prefixes remain a fallback when resilience APIs return no value", function()
    items[104] = { name = "Wrathful Gladiator's Helm" }
    local slots, _, pvp = scan("item:104:0:0:0:0:0:0:0")
    assert(slots[1].isPvP and pvp == 1)
end)
test("uncached items remain unknown until the core re-audits their captured links", function()
    items[105] = {}
    local slots, _, pvp, equipped = scan("item:105:0:0:0:0:0:0:0")
    assert(not slots[1].isPvP and pvp == 0 and equipped == 1)
    items[105] = { name = "PvP helm", base = 100 }
    slots, _, pvp = scan("item:105:0:0:0:0:0:0:0")
    assert(slots[1].isPvP and pvp == 1)
end)
print(string.format("%d PvP classification scenarios passed (%s)", count, _VERSION))
