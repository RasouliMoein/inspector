-------------------------------------------------------------------------------
--                        Inspector_Constants.lua                            --
-- Shared slot layout, audit metadata, class colors, and PvP prefixes.      --
-------------------------------------------------------------------------------

Inspector_Version = "1.3.0"


-- ============================================================
-- SLOT LAYOUT - matches Blizzard character panel order exactly
-- noGS = true means display only, does not contribute to GearScore
-- ============================================================
Inspector_SlotLayout = {
    left = {
        { id = 1,  name = "Head",      apiName = "HeadSlot"          },
        { id = 2,  name = "Neck",      apiName = "NeckSlot"          },
        { id = 3,  name = "Shoulders", apiName = "ShoulderSlot"      },
        { id = 15, name = "Back",      apiName = "BackSlot"          },
        { id = 5,  name = "Chest",     apiName = "ChestSlot"         },
        { id = 4,  name = "Shirt",     apiName = "ShirtSlot",    noGS = true },
        { id = 19, name = "Tabard",    apiName = "TabardSlot",   noGS = true },
        { id = 9,  name = "Wrist",     apiName = "WristSlot"         },
    },
    right = {
        { id = 10, name = "Hands",     apiName = "HandsSlot"         },
        { id = 6,  name = "Waist",     apiName = "WaistSlot"         },
        { id = 7,  name = "Legs",      apiName = "LegsSlot"          },
        { id = 8,  name = "Feet",      apiName = "FeetSlot"          },
        { id = 11, name = "Ring 1",    apiName = "Finger0Slot"       },
        { id = 12, name = "Ring 2",    apiName = "Finger1Slot"       },
        { id = 13, name = "Trinket 1", apiName = "Trinket0Slot"      },
        { id = 14, name = "Trinket 2", apiName = "Trinket1Slot"      },
    },
    bottom = {
        { id = 16, name = "Main Hand", apiName = "MainHandSlot"      },
        { id = 17, name = "Off Hand",  apiName = "SecondaryHandSlot" },
        { id = 18, name = "Ranged",    apiName = "RangedSlot"        },
    },
}

-- Slot IDs that contribute to GearScore (excludes Shirt=4, Tabard=19)
Inspector_GSSlotIds = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }


-- Enchant eligibility used by the audit UI. GearScore calculation is
-- delegated to a separately installed compatible addon.
Inspector_EnchantableItemTypes = {
    ["INVTYPE_HEAD"] = true,
    ["INVTYPE_SHOULDER"] = true,
    ["INVTYPE_CHEST"] = true,
    ["INVTYPE_ROBE"] = true,
    ["INVTYPE_LEGS"] = true,
    ["INVTYPE_FEET"] = true,
    ["INVTYPE_WRIST"] = true,
    ["INVTYPE_HAND"] = true,
    ["INVTYPE_CLOAK"] = true,
    ["INVTYPE_2HWEAPON"] = true,
    ["INVTYPE_WEAPONMAINHAND"] = true,
    ["INVTYPE_WEAPONOFFHAND"] = true,
    ["INVTYPE_WEAPON"] = true,
    ["INVTYPE_SHIELD"] = true,
    ["INVTYPE_RANGED"] = true,
}

-- Class colors for player name display
Inspector_ClassColors = {
    ["WARRIOR"]     = { r = 0.78, g = 0.61, b = 0.43 },
    ["PALADIN"]     = { r = 0.96, g = 0.55, b = 0.73 },
    ["HUNTER"]      = { r = 0.67, g = 0.83, b = 0.45 },
    ["ROGUE"]       = { r = 1.00, g = 0.96, b = 0.41 },
    ["PRIEST"]      = { r = 1.00, g = 1.00, b = 1.00 },
    ["DEATHKNIGHT"] = { r = 0.77, g = 0.12, b = 0.23 },
    ["SHAMAN"]      = { r = 0.14, g = 0.35, b = 1.00 },
    ["MAGE"]        = { r = 0.41, g = 0.80, b = 0.94 },
    ["WARLOCK"]     = { r = 0.58, g = 0.51, b = 0.79 },
    ["DRUID"]       = { r = 1.00, g = 0.49, b = 0.04 },
}

-- PvP item name prefixes for tertiary detection (English clients only)
-- Use Lua pattern syntax (dash must be escaped with % in Lua patterns)
Inspector_PvPPrefixes = {
    "^Savage ",
    "^Hateful ",
    "^Deadly ",
    "^Furious ",
    "^Relentless ",
    "^Wrathful ",
    "Gladiator",
    "^Titan%-forged",
    "^Battlemaster",
    "^Medallion of the",
    "^Platinum Disks",
    "^Flow of Knowledge",
    "^Anvil of Titans",
    "^Mark of the Tremor",
}

-- Default SavedVariables structure
Inspector_DefaultDB = {
    schemaVersion   = 1,
    x              = nil,     -- nil = center on first open
    y              = nil,
    locked         = false,
    autoOpen       = false,   -- auto-open Inspector window on /inspect or inspecting a player
    showIlvl       = true,    -- show item levels on slots
    showPvPGlow    = true,    -- show red PvP glow/borders on slots
    showMinimap    = true,    -- show circular Minimap button
    minimapAngle   = 215,     -- angle around Minimap in degrees
    theme          = "default", -- window theme key (Inspector_UI_Themes); applied on load
    uiDensity      = "compact", -- comfortable adds larger text and roomier rows; applied on load
    -- Report message options (customizable in settings & report dialog)
    reportGS       = true,    -- include GearScore
    reportIlvl     = true,    -- include Average Item Level
    reportSpec     = true,    -- include Talent Spec
    reportEnchants = true,    -- include Missing Enchants
    reportGems     = true,    -- include Empty Sockets & Gems
    reportPvP      = true,    -- include PvP piece count
    reportTier     = true,
    reportGroup    = false,   -- include Raid Group
    reportDetails  = true,    -- include slot names (Head, Feet) vs count only
    -- Advertiser & Recruitment configuration
    ad = {
        presetIndex    = 0,
        raidName       = "ICC 25 Normal",
        maxSize        = 25,
        minGS          = "5.5k+",
        roles          = "LF All",
        reserveType    = "",       -- legacy single-reserve field
        reserves       = { boe = false, sfs = false, primo = false, bop = false },
        customRes      = "",
        expReq         = "",
        requireDiscord = true,
        requireAchievement = false,
        useCustomText  = false,
        customMessage  = "",
        sendYell       = true,
        sendGlobal     = true,
        globalChannel  = "global",  -- or "world", "LookingForGroup"
        sendTrade      = false,
        interval       = 60,        -- seconds (min 30)
        autoStopOnFull = true,
        includeRoster  = true,
        roleCounts     = { tank = 0, heal = 0, mdps = 0, rdps = 0 },
        selectedClasses = {},
        selectedSpecs  = {},
    },
    -- Applicant Queue configuration
    queue = {
        enabled        = true,     -- capture whisper applicants
        onlyWhenAd     = true,     -- capture only around recent recruitment broadcasts
        soundAlert     = true,     -- play sound on new applicant
        filterKeywords = "",       -- comma-separated keywords (or empty for all whispers)
    },
}

-- ============================================================
-- ITEM LINK PARSER
-- Extracts itemId, enchantId, gems 1-4, suffix, unique, level
-- Available to all modules (Inspector_Constants loads first).
-- Preserves empty fields so each gem remains in its correct socket position.
-- ============================================================
function Inspector_ParseItemLink(itemLink)
    if not itemLink then return nil end
    local itemString = string.match(itemLink, "item:[-?%d:]+")
    if not itemString then return nil end

    -- Keep empty fields. Links such as item:123:0:0:456:0:0:0:0:80
    -- use zero/empty gem positions to identify which socket each gem occupies.
    local fields = {}
    local payload = string.match(itemString, "^item:(.*)$")
    if not payload then return nil end
    for field in string.gmatch(payload .. ":", "(.-):") do
        fields[#fields + 1] = field
    end

    return {
        itemId    = tonumber(fields[1]) or 0,
        enchantId = tonumber(fields[2]) or 0,
        gem1      = tonumber(fields[3]) or 0,
        gem2      = tonumber(fields[4]) or 0,
        gem3      = tonumber(fields[5]) or 0,
        gem4      = tonumber(fields[6]) or 0,
        suffix    = tonumber(fields[7]) or 0,
        unique    = tonumber(fields[8]) or 0,
        level     = tonumber(fields[9]) or 0,
    }
end
