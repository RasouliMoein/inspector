-- Tier membership and recruitment formatting work without a UI or cached item names.
dofile("Inspector_Constants.lua")
dofile("Inspector_Tier.lua")
local function gear(entries)
    local scores = {}
    for slot, id in pairs(entries) do scores[slot] = { link = "item:" .. id .. ":0:0:0:0:0:0:0" } end
    return scores
end
local mixed = Inspector_CountTierPieces(gear({ [1] = 50276, [3] = 51155, [5] = 51283, [10] = 51159, [7] = 47750 }), "MAGE")
assert(mixed[10].count == 4 and mixed[9].count == 1)
assert(Inspector_FormatTierSummary(mixed) == "T9 1 / T10 4 (4pc)")
local hybrid = Inspector_CountTierPieces(gear({ [1] = 51137, [5] = 51300, [3] = 50819, [7] = 51146 }), "DRUID")
assert(hybrid[10].count == 4 and hybrid[10].sets[887] == 2 and hybrid[10].sets[888] == 2)
assert(Inspector_FormatTierSummary(hybrid) == "T9 0 / T10 4 (2+2pc)")
local separate = Inspector_CountTierPieces(gear({ [1] = 47748, [3] = 47757, [5] = 51156, [10] = 51280 }), "MAGE")
assert(Inspector_FormatTierSummary(separate) == "T9 2 (2pc) / T10 2 (2pc)")
assert(Inspector_CountTierPieces(gear({ [1] = 51158 }), "WARRIOR")[10].count == 0)
assert(Inspector_CountTierPieces(gear({ [1] = 50423 }), "MAGE")[10].count == 0)
assert(Inspector_CountTierPieces(gear({ [16] = 51158 }), "MAGE")[10].count == 0)
assert(Inspector_CountTierPieces(gear({ [1] = 47764 }), "MAGE")[9].count == 1)
assert(Inspector_GetTierDetails(hybrid):find("Restoration: 2/5", 1, true))
assert(Inspector_GetTierDetails(hybrid, 9) == "No Tier 9 set pieces equipped.")
assert(not Inspector_GetTierDetails(hybrid):find("4pc", 1, true))
local total, classes = 0, {}
for itemID, setID in pairs(Inspector_TierItems) do
    assert(type(itemID) == "number" and Inspector_TierSets[setID])
    total = total + 1; classes[Inspector_TierSets[setID].class] = true
end
assert(total == 1140, "tier data lost an upgrade rank or faction")
for _, class in ipairs({ "MAGE", "HUNTER", "WARLOCK", "DRUID", "PALADIN", "PRIEST", "WARRIOR", "DEATHKNIGHT", "SHAMAN", "ROGUE" }) do assert(classes[class]) end
print("PASS tier sets: 1,140 item IDs, all classes and ranks, mixed bonuses, wrong-class and off-tier exclusion")

local function noop() end
function CreateFrame() return { SetScript = noop, Hide = noop, Show = noop } end
function GetNumPartyMembers() return 0 end
function GetNumRaidMembers() return 0 end
function GetTime() return 100 end
dofile("Inspector_Advertiser.lua")
InspectorDB = { ad = { raidName = "ICC 25", roleCounts = {}, selectedSpecs = {}, selectedClasses = {}, reserves = {} } }
Inspector_RecruitSelectClass("MAGE", true)
Inspector_RecruitSelectClass("HUNTER", true)
local text = Inspector_FormatAdvertiserMessage()
assert(text:find("Hunter/Mage (any spec)", 1, true))
assert(not text:find("Fire", 1, true))
Inspector_RecruitSelectSpec("fmage", true)
assert(not InspectorDB.ad.selectedClasses.MAGE and InspectorDB.ad.selectedClasses.HUNTER)
text = Inspector_BuildRolesString()
assert(text:find("Fire", 1, true) and text:find("Hunter (any spec)", 1, true))
Inspector_RecruitSelectClass("MAGE", true)
assert(not InspectorDB.ad.selectedSpecs.fmage)
InspectorDB.ad.roleCounts.heal = 1
Inspector_RecruitSelectClass("PALADIN", true)
text = Inspector_BuildRolesString()
assert(text:find("1 Heal", 1, true) and text:find("Paladin", 1, true) and not text:find("Hpal", 1, true))
InspectorDB.ad.useCustomText, InspectorDB.ad.customMessage = true, "My own raid announcement"
assert(Inspector_FormatAdvertiserMessage() == "My own raid announcement")
Inspector_ApplyAdPreset(2)
assert(not next(InspectorDB.ad.selectedClasses) and InspectorDB.ad.selectedSpecs.demo)
assert(Inspector_BuildRolesString():find("Demo", 1, true))
print("PASS recruitment: class-only, narrowed specs, hybrid classes, preset reset, and custom messages without opening UI")

-- Raid and difficulty controls use explicit names and never cross trial identities.
Inspector_SetRecruitRaid("TOC", 25)
assert(InspectorDB.ad.raidName == "ToC 25 Normal")
Inspector_SetRecruitRaid("TOGC", 10)
assert(InspectorDB.ad.raidName == "ToGC 10 Heroic")
local raidKey, raidMode = Inspector_GetRecruitRaidSelection()
assert(raidKey == "TOGC" and raidMode == "HEROIC")
InspectorDB.ad.raidKey, InspectorDB.ad.raidName = nil, "ToC 25 Heroic"
assert(Inspector_GetRecruitRaidSelection() == "TOGC")
InspectorDB.ad.raidName, InspectorDB.ad.raidKey = "Our custom run", "CUSTOM"
Inspector_SetRecruitRaid("CUSTOM", 40, "NORMAL")
assert(InspectorDB.ad.raidName == "Our custom run" and InspectorDB.ad.maxSize == 40)
Inspector_SetRecruitRaid("DUNGEON", 25)
assert(InspectorDB.ad.maxSize == 5)
print("PASS explicit raid selection: ToC normal, ToGC heroic, custom names, and dungeon size")
