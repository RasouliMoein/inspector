-------------------------------------------------------------------------------
--                        Inspector_Applicants.lua                           --
-- Backend applicant queue engine for WoW 3.3.5a (Interface: 30300).         --
-- Captures recruitment whispers, parses class/role/GS/achievements,          --
-- tracks queue states, and provides fast 1-click inspect/invite actions.     --
-------------------------------------------------------------------------------

InspectorApplicantQueue = {}
local MAX_QUEUE_SIZE = 50
local applicantIdSeq = 0

-- Track time of last recruitment broadcast to support "only while advertising"
InspectorLastAdTime = 0

-- ============================================================
-- CLASS & SPEC INFERENCE PATTERNS
-- ============================================================
local SPEC_DEFINITIONS = {
    -- DEATH KNIGHT
    { spec = "Blood (Tank)", class = "DEATHKNIGHT", role = "TANK",
      patterns = { "blood%s*tank", "bdk", "btank", "blood%s*dk", "blood%s*d%s*tank", "tank%s*dk", "dk%s*tank", "b%s*dk", "bloodtank", "blood%s*tanker", "blood" } },
    { spec = "Blood (DPS)",  class = "DEATHKNIGHT", role = "MDPS",
      patterns = { "blood%s*dps", "bdps", "blooddps" } },
    { spec = "Frost (DPS)",  class = "DEATHKNIGHT", role = "MDPS",
      patterns = { "frost%s*dk", "fdk", "f%s*dk", "frost%s*dps", "dw%s*frost", "2h%s*frost", "frostdk", "frost%s*dps%s*dk" } },
    { spec = "Unholy",       class = "DEATHKNIGHT", role = "MDPS",
      patterns = { "unholy%s*dk", "udk", "u%s*dk", "uh%s*dk", "uhdk", "unholy", "unh%s*dk", "unh", "uh%s*dps", "unholydk", "uh" } },

    -- PALADIN
    { spec = "Holy",         class = "PALADIN",     role = "HEALER",
      patterns = { "holy%s*pala", "holy%s*paladin", "holy%s*pally", "holy%s*pal", "hpal", "hpala", "hpally", "hpaladin", "h%s*pal", "h%s*pala", "h%s*pally", "h%s*paladin", "heal%s*pala", "heal%s*paladin", "heal%s*pally", "heal%s*pal", "holypala", "holypaladin", "holypally", "holypal" } },
    { spec = "Protection",   class = "PALADIN",     role = "TANK",
      patterns = { "prot%s*pala", "prot%s*paladin", "prot%s*pally", "prot%s*pal", "ppala", "ppal", "ppally", "ppaladin", "p%s*pal", "p%s*pala", "p%s*pally", "p%s*paladin", "tank%s*pala", "tank%s*paladin", "pala%s*tank", "pally%s*tank", "protpala", "protpaladin", "protpally", "protpal", "prot%s*p" } },
    { spec = "Retribution",  class = "PALADIN",     role = "MDPS",
      patterns = { "rpal", "retpal", "retpala", "retpaladin", "retpally", "rpaladin", "rpala", "rpally", "ret%s*pal", "ret%s*pala", "ret%s*paladin", "ret%s*pally", "r%s*pal", "r%s*pala", "r%s*pally", "r%s*paladin", "retri%s*pala", "retri%s*paladin", "retri%s*pally", "retri%s*pal", "retribution", "retri", "ret", "ret%s*p", "retp", "pala%s*dps", "pally%s*dps", "paladin%s*dps" } },

    -- WARRIOR
    { spec = "Protection",   class = "WARRIOR",     role = "TANK",
      patterns = { "prot%s*warr", "prot%s*warrior", "prot%s*war", "pwarr", "pwar", "p%s*warr", "p%s*war", "pwarrior", "p%s*warrior", "tank%s*warr", "tank%s*warrior", "warr%s*tank", "war%s*tank", "warrior%s*tank", "prot%s*w", "protwarr", "protwarrior", "protwar" } },
    { spec = "Fury",         class = "WARRIOR",     role = "MDPS",
      patterns = { "fwarr", "fwar", "f%s*warr", "f%s*war", "fwarrior", "f%s*warrior", "fury%s*warr", "fury%s*warrior", "fury%s*war", "fury%s*w", "fury", "tg%s*fury", "fury%s*dps", "furydps", "furywarr", "furywarrior", "furywar", "furyw" } },
    { spec = "Arms",         class = "WARRIOR",     role = "MDPS",
      patterns = { "awarr", "awar", "a%s*warr", "a%s*war", "awarrior", "a%s*warrior", "arms%s*warr", "arms%s*warrior", "arms%s*war", "arms%s*w", "armswarr", "armswarrior", "armswar", "armsw", "arms", "ms%s*warr", "ms%s*warrior", "ms%s*war" } },

    -- HUNTER
    { spec = "Marksmanship", class = "HUNTER",      role = "RDPS",
      patterns = { "mm%s*hunt", "mm%s*hunter", "mm%s*huntar", "mmhunt", "mmhunter", "marksman", "marksmanship", "marks", "mm", "mm%s*dps", "mmdps" } },
    { spec = "Survival",     class = "HUNTER",      role = "RDPS",
      patterns = { "surv%s*hunt", "surv%s*hunter", "survival", "surv", "sv%s*hunt", "sv%s*hunter", "survi", "sv", "svhunt", "svhunter", "survhunt", "survhunter", "surv%s*dps", "sv%s*dps" } },
    { spec = "Beast Mastery",class = "HUNTER",      role = "RDPS",
      patterns = { "bm%s*hunt", "bm%s*hunter", "beast%s*mastery", "beastmaster", "beast", "bm", "bmhunt", "bmhunter", "bm%s*dps", "bmdps" } },

    -- ROGUE
    { spec = "Combat",       class = "ROGUE",       role = "MDPS",
      patterns = { "combat%s*rogue", "combat%s*rog", "crog", "crogue", "combat", "combatrogue", "combatrog", "combat%s*dps", "c%s*rog", "c%s*rogue" } },
    { spec = "Assassination",class = "ROGUE",       role = "MDPS",
      patterns = { "mutilate%s*rogue", "mutilate", "muti%s*rogue", "muti", "assas%s*rogue", "assas", "assa%s*rogue", "assa", "assassination", "arogue", "arog", "mutilaterogue", "mutirogue", "assasrogue", "assarogue", "a%s*rog", "a%s*rogue", "sin%s*rogue", "sin%s*rog" } },
    { spec = "Subtlety",     class = "ROGUE",       role = "MDPS",
      patterns = { "sub%s*rogue", "sub%s*rog", "subtlety", "sub", "hemo%s*rogue", "hemo%s*rog", "hemo", "srogue", "srog", "subrogue", "subrog", "s%s*rog", "s%s*rogue" } },

    -- PRIEST
    { spec = "Discipline",   class = "PRIEST",      role = "HEALER",
      patterns = { "disc%s*priest", "disc%s*prist", "disco%s*priest", "disco", "discipline", "dpriest", "dprist", "d%s*priest", "d%s*prist", "disc", "discpriest", "discprist", "discopriest", "disc%s*heal", "disc%s*healer" } },
    { spec = "Holy",         class = "PRIEST",      role = "HEALER",
      patterns = { "holy%s*priest", "holy%s*prist", "hpriest", "hprist", "h%s*priest", "h%s*prist", "holypriest", "holyprist" } },
    { spec = "Shadow",       class = "PRIEST",      role = "RDPS",
      patterns = { "shadow%s*priest", "shadow%s*prist", "spriest", "sprist", "shpriest", "s%s*priest", "s%s*prist", "shadow", "shadowpriest", "shadowprist", "sp%s*priest", "sp%s*prist", "shadow%s*dps", "sp%s*dps" } },

    -- SHAMAN
    { spec = "Restoration",  class = "SHAMAN",      role = "HEALER",
      patterns = { "resto%s*sham", "resto%s*shaman", "resto%s*shamy", "resto%s*shammy", "rsham", "rshaman", "rshamy", "rshammy", "heal%s*sham", "heal%s*shaman", "r%s*sham", "r%s*shaman", "restoration%s*shaman", "restoration%s*sham", "restoration", "restosham", "restoshaman" } },
    { spec = "Elemental",    class = "SHAMAN",      role = "RDPS",
      patterns = { "ele%s*sham", "ele%s*shaman", "ele%s*shamy", "ele%s*shammy", "esham", "eshaman", "eshamy", "eshammy", "e%s*sham", "e%s*shaman", "e%s*shamy", "e%s*shammy", "elemental", "elem", "ele", "elesham", "eleshaman", "ele%s*dps" } },
    { spec = "Enhancement",  class = "SHAMAN",      role = "MDPS",
      patterns = { "enh%s*sham", "enh%s*shaman", "enha%s*sham", "enha%s*shaman", "enh%s*shamy", "enh%s*shammy", "enhancement", "enhance", "enha", "enh", "enhsham", "enhshaman", "enhasham", "enhashaman", "enh%s*dps" } },

    -- MAGE
    { spec = "Fire",         class = "MAGE",        role = "RDPS",
      patterns = { "fire%s*mage", "fmage", "f%s*mage", "ttw%s*fire", "ttw", "fire", "ffb%s*mage", "ffb%s*fire", "ffb", "firemage", "fire%s*dps" } },
    { spec = "Arcane",       class = "MAGE",        role = "RDPS",
      patterns = { "arcane%s*mage", "amage", "a%s*mage", "arcane", "arcanemage", "arcane%s*dps" } },
    { spec = "Frost",        class = "MAGE",        role = "RDPS",
      patterns = { "frost%s*mage", "frostmage" } },

    -- WARLOCK
    { spec = "Affliction",   class = "WARLOCK",     role = "RDPS",
      patterns = { "affli%s*lock", "affli%s*warlock", "aff%s*lock", "aff%s*warlock", "affliction", "affli", "aff", "afflock", "affwarlock", "afflilock", "affliwarlock", "aff%s*wl", "affli%s*wl", "affliction%s*lock", "affliction%s*warlock" } },
    { spec = "Demonology",   class = "WARLOCK",     role = "RDPS",
      patterns = { "demo%s*lock", "demo%s*warlock", "demonology", "demo", "demolock", "demowarlock", "demo%s*wl", "demonology%s*lock", "demonology%s*warlock", "demo%s*dps" } },
    { spec = "Destruction",  class = "WARLOCK",     role = "RDPS",
      patterns = { "destro%s*lock", "destro%s*warlock", "destruction", "destro", "destrolock", "destrowarlock", "destro%s*wl", "destruction%s*lock", "destruction%s*warlock", "destro%s*dps" } },

    -- DRUID
    { spec = "Balance",      class = "DRUID",       role = "RDPS",
      patterns = { "balance%s*druid", "balance%s*drood", "boomie", "boomy", "boomkin", "boomi", "moonkin", "balance", "owl", "laser%s*chicken", "chicken", "bal%s*druid", "bal%s*drood", "baldruid", "baldrood", "bdruid", "bdrood", "b%s*druid", "b%s*drood", "boomiedruid", "boomydruid", "boomkindruid", "balkin" } },
    { spec = "Feral (Bear)", class = "DRUID",       role = "TANK",
      patterns = { "bear%s*tank", "feral%s*tank", "feraltank", "bear%s*druid", "bear%s*drood", "feral%s*bear", "tank%s*druid", "drood%s*tank", "druid%s*tank", "beartank", "bear%s*tanker", "f%s*tank", "ftank", "bear" } },
    { spec = "Feral (Cat)",  class = "DRUID",       role = "MDPS",
      patterns = { "cat%s*dps", "feral%s*dps", "feraldps", "cat%s*druid", "cat%s*drood", "feral%s*cat", "kitty", "cat", "catdps", "kitty%s*dps", "cat%s*dd", "feral%s*dd", "f%s*dps", "fdps" } },
    { spec = "Feral",        class = "DRUID",       role = "MDPS",
      patterns = { "feral%s*druid", "feral%s*drood", "feraldruid", "feraldrood", "fdruid", "fdrood", "f%s*druid", "f%s*drood", "feral" } },
    { spec = "Restoration",  class = "DRUID",       role = "HEALER",
      patterns = { "resto%s*druid", "resto%s*drood", "rdruid", "rdrood", "r%s*druid", "r%s*drood", "tree%s*druid", "tree%s*drood", "tree", "restoration%s*druid", "resto", "restodruid", "restodrood", "treedruid", "treedrood" } },
}

local CLASS_KEYWORDS = {
    { class = "DEATHKNIGHT", defaultRole = "MDPS", patterns = { "death%s*knight", "dk" } },
    { class = "PALADIN",     defaultRole = nil,    patterns = { "paladin", "pala", "pally" } },
    { class = "WARRIOR",     defaultRole = "MDPS", patterns = { "warrior", "warr", "war" } },
    { class = "HUNTER",      defaultRole = "RDPS", patterns = { "hunter", "hunt", "huntar" } },
    { class = "ROGUE",       defaultRole = "MDPS", patterns = { "rogue", "rog" } },
    { class = "PRIEST",      defaultRole = nil,    patterns = { "priest", "prist" } },
    { class = "SHAMAN",      defaultRole = nil,    patterns = { "shaman", "sham", "shamy", "shammy" } },
    { class = "MAGE",        defaultRole = "RDPS", patterns = { "mage" } },
    { class = "WARLOCK",     defaultRole = "RDPS", patterns = { "warlock", "lock", "wl" } },
    { class = "DRUID",       defaultRole = nil,    patterns = { "druid", "drood" } },
}

-- ============================================================
-- TEXT PARSING HELPERS
-- ============================================================
local function DetectSpecClassRole(text)
    if not text then return nil, nil, nil, nil end
    local lower = string.lower(text)

    local matched = {}
    for _, item in ipairs(SPEC_DEFINITIONS) do
        for _, pat in ipairs(item.patterns) do
            local s, e = string.find(lower, "%f[%a]" .. pat .. "%f[%A]")
            if s then
                table.insert(matched, { item = item, s = s, e = e, len = e - s })
                break
            end
        end
    end

    -- Standalone ambiguous spec keywords: "prot", "holy", "resto"
    local init = 1
    while true do
        local s, e = string.find(lower, "%f[%a]prot%f[%A]", init)
        if not s then break end
        local isWar = string.find(lower, "%f[%a]warrior%f[%A]") or string.find(lower, "%f[%a]warr%f[%A]") or string.find(lower, "%f[%a]war%f[%A]") or string.find(lower, "%f[%a]fury%f[%A]") or string.find(lower, "%f[%a]arms%f[%A]") or string.find(lower, "%f[%a]fwarr%f[%A]") or string.find(lower, "%f[%a]fwar%f[%A]") or string.find(lower, "%f[%a]awarr%f[%A]") or string.find(lower, "%f[%a]awar%f[%A]")
        local item
        if isWar then
            item = { spec = "Protection", class = "WARRIOR", role = "TANK" }
        else
            item = { spec = "Protection", class = "PALADIN", role = "TANK" }
        end
        table.insert(matched, { item = item, s = s, e = e, len = e - s })
        init = e + 1
    end

    init = 1
    while true do
        local s, e = string.find(lower, "%f[%a]holy%f[%A]", init)
        if not s then break end
        local isPriest = string.find(lower, "%f[%a]priest%f[%A]") or string.find(lower, "%f[%a]prist%f[%A]") or string.find(lower, "%f[%a]shadow%f[%A]") or string.find(lower, "%f[%a]spriest%f[%A]") or string.find(lower, "%f[%a]disc%f[%A]") or string.find(lower, "%f[%a]dpriest%f[%A]") or string.find(lower, "%f[%a]disco%f[%A]")
        local item
        if isPriest then
            item = { spec = "Holy", class = "PRIEST", role = "HEALER" }
        else
            item = { spec = "Holy", class = "PALADIN", role = "HEALER" }
        end
        table.insert(matched, { item = item, s = s, e = e, len = e - s })
        init = e + 1
    end

    init = 1
    while true do
        local s, e = string.find(lower, "%f[%a]resto%f[%A]", init)
        if not s then break end
        local isSham = string.find(lower, "%f[%a]shaman%f[%A]") or string.find(lower, "%f[%a]sham%f[%A]") or string.find(lower, "%f[%a]ele%f[%A]") or string.find(lower, "%f[%a]esham%f[%A]") or string.find(lower, "%f[%a]enh%f[%A]") or string.find(lower, "%f[%a]enhsham%f[%A]")
        local item
        if isSham then
            item = { spec = "Restoration", class = "SHAMAN", role = "HEALER" }
        else
            item = { spec = "Restoration", class = "DRUID", role = "HEALER" }
        end
        table.insert(matched, { item = item, s = s, e = e, len = e - s })
        init = e + 1
    end

    -- Sort primarily by position in text, secondarily by pattern length descending
    table.sort(matched, function(a, b)
        if a.s == b.s then
            return a.len > b.len
        end
        return a.s < b.s
    end)

    -- Deduplicate overlapping ranges or redundant specs
    local clean = {}
    for _, m in ipairs(matched) do
        local overlap = false
        for _, ex in ipairs(clean) do
            if (m.s <= ex.e and m.e >= ex.s) or (m.item.spec == ex.item.spec and m.item.class == ex.item.class) then
                overlap = true
                break
            end
        end
        if not overlap then
            table.insert(clean, m)
        end
    end

    local mainSpec = clean[1] and clean[1].item
    local offSpec  = clean[2] and clean[2].item

    -- Check if first spec was preceded by "os" / "off" and second wasn't
    if clean[1] and clean[2] then
        local sub1 = string.sub(lower, math.max(1, clean[1].s - 8), clean[1].s - 1)
        local sub2 = string.sub(lower, math.max(1, clean[2].s - 8), clean[2].s - 1)
        local is1OS = string.find(sub1, "%f[%a]os%f[%A]") or string.find(sub1, "%f[%a]off%f[%A]")
        local is2OS = string.find(sub2, "%f[%a]os%f[%A]") or string.find(sub2, "%f[%a]off%f[%A]")
        if is1OS and not is2OS then
            mainSpec = clean[2].item
            offSpec  = clean[1].item
        end
    end

    local detectedClass = mainSpec and mainSpec.class
    local detectedSpec  = mainSpec and mainSpec.spec
    local detectedRole  = mainSpec and mainSpec.role
    local detectedOS    = offSpec and offSpec.spec

    -- If no spec matched, fall back to class
    if not detectedClass then
        for _, ck in ipairs(CLASS_KEYWORDS) do
            for _, pat in ipairs(ck.patterns) do
                if string.find(lower, "%f[%a]" .. pat .. "%f[%A]") then
                    detectedClass = ck.class
                    if not detectedRole and ck.defaultRole then
                        detectedRole = ck.defaultRole
                    end
                    break
                end
            end
            if detectedClass then break end
        end
    end

    -- Role keywords fallback (e.g. if player just says "tank 5.8k", "6.2k dd inv", "hlr 6.0k")
    if not detectedRole then
        if string.find(lower, "%f[%a]tank%f[%A]") or string.find(lower, "%f[%a]main%s*tank%f[%A]") or string.find(lower, "%f[%a]off%s*tank%f[%A]") or string.find(lower, "%f[%a]maintank%f[%A]") or string.find(lower, "%f[%a]offtank%f[%A]") or string.find(lower, "%f[%a]mt%f[%A]") or string.find(lower, "%f[%a]ot%f[%A]") or string.find(lower, "%f[%a]tnk%f[%A]") or string.find(lower, "%f[%a]tanking%f[%A]") or string.find(lower, "%f[%a]tanker%f[%A]") or string.find(lower, "%f[%a]tanks%f[%A]") then
            detectedRole = "TANK"
        elseif string.find(lower, "%f[%a]healer%f[%A]") or string.find(lower, "%f[%a]heals%f[%A]") or string.find(lower, "%f[%a]heal%f[%A]") or string.find(lower, "%f[%a]healing%f[%A]") or string.find(lower, "%f[%a]hlr%f[%A]") or string.find(lower, "%f[%a]hlrs%f[%A]") or string.find(lower, "%f[%a]healers%f[%A]") then
            detectedRole = "HEALER"
        elseif string.find(lower, "%f[%a]rdps%f[%A]") or string.find(lower, "%f[%a]range%f[%A]") or string.find(lower, "%f[%a]ranged%f[%A]") or string.find(lower, "%f[%a]caster%f[%A]") or string.find(lower, "%f[%a]casters%f[%A]") or string.find(lower, "%f[%a]r%s*dps%f[%A]") or string.find(lower, "%f[%a]rdd%f[%A]") or string.find(lower, "%f[%a]range%s*dd%f[%A]") or string.find(lower, "%f[%a]ranged%s*dd%f[%A]") then
            detectedRole = "RDPS"
        elseif string.find(lower, "%f[%a]mdps%f[%A]") or string.find(lower, "%f[%a]melee%f[%A]") or string.find(lower, "%f[%a]mele%f[%A]") or string.find(lower, "%f[%a]melle%f[%A]") or string.find(lower, "%f[%a]m%s*dps%f[%A]") or string.find(lower, "%f[%a]mdd%f[%A]") or string.find(lower, "%f[%a]melee%s*dd%f[%A]") then
            detectedRole = "MDPS"
        elseif string.find(lower, "%f[%a]dps%f[%A]") or string.find(lower, "%f[%a]damage%f[%A]") or string.find(lower, "%f[%a]dd%f[%A]") or string.find(lower, "%f[%a]dds%f[%A]") or string.find(lower, "%f[%a]damager%f[%A]") or string.find(lower, "%f[%a]damagers%f[%A]") or string.find(lower, "%f[%a]dealer%f[%A]") then
            detectedRole = "DPS"
        end
    end

    return detectedClass, detectedSpec, detectedRole, detectedOS
end

local function DetectClaimedGS(text)
    if not text then return nil end
    local lower = string.lower(text)
    -- Normalize European comma decimals: "5,6" -> "5.6", "5,8k" -> "5.8k"
    lower = string.gsub(lower, "(%d),(%d)", "%1.%2")

    -- Ignore patch version like "3.3.5" or "3.3.5a" by replacing it with space
    lower = string.gsub(lower, "%d+%.%d+%.%d+%a?", " ")

    -- Pattern 1: Explicit "gs 5.6", "gs: 5.6", "gs 5600", "gs: 5600", "gs 6k"
    local pfxGS = string.match(lower, "gs%s*[:=]?%s*(%d+%.?%d*)%s*k?")
    if pfxGS then
        local n = tonumber(pfxGS)
        if n then
            if n >= 2.0 and n <= 7.5 then return math.floor(n * 1000) end
            if n >= 2000 and n <= 7500 then return math.floor(n) end
        end
    end

    -- Pattern 2: Suffix "5.6gs", "5.6k gs", "5600gs", "6k gs"
    local sfxGS = string.match(lower, "(%d+%.?%d*)%s*k?%s*gs")
    if sfxGS then
        local n = tonumber(sfxGS)
        if n then
            if n >= 2.0 and n <= 7.5 then return math.floor(n * 1000) end
            if n >= 2000 and n <= 7500 then return math.floor(n) end
        end
    end

    -- Pattern 3: With 'k' suffix e.g. "5.6k", "6k", "6.2k"
    local kGS = string.match(lower, "(%d+%.?%d*)%s*k%f[%A]")
    if kGS then
        local n = tonumber(kGS)
        if n and n >= 2.0 and n <= 7.5 then
            return math.floor(n * 1000)
        end
    end

    -- Pattern 3b: Shorthand like "6k3", "5k8", "6k350" (digit + 'k' + digit(s))
    local leadK, trailK = string.match(lower, "%f[%d]([2-7])%s*k%s*(%d%d?%d?)%f[%D]")
    if leadK and trailK then
        local lNum = tonumber(leadK)
        local tNum = tonumber(trailK)
        if lNum and tNum then
            if #trailK == 1 then
                return lNum * 1000 + tNum * 100
            elseif #trailK == 2 then
                return lNum * 1000 + tNum * 10
            elseif #trailK == 3 then
                return lNum * 1000 + tNum
            end
        end
    end

    -- Pattern 4: Standalone 4-digit number e.g. "5600", "5850", "6200"
    for rawNum in string.gmatch(lower, "%f[%d](%d%d%d%d)%f[%D]") do
        local n = tonumber(rawNum)
        if n and n >= 2000 and n <= 7500 then
            return n
        end
    end

    -- Pattern 5: Standalone decimal number e.g. "5.6", "4.5", "6.15", "6.0"
    for rawDec in string.gmatch(lower, "%f[%d](%d+%.%d+)%f[%D]") do
        local n = tonumber(rawDec)
        if n and n >= 2.5 and n <= 7.5 then
            return math.floor(n * 1000)
        end
    end

    return nil
end

local function ExtractFirstAchievement(text)
    if not text then return nil end
    local link = string.match(text, "(|c%x+|Hachievement:%d+:.-|h%[.-%]|h|r)")
    if not link then
        link = string.match(text, "(|Hachievement:%d+:.-|h%[.-%]|h)")
    end
    return link
end

-- ============================================================
-- FILTER VERIFICATION
-- ============================================================
local function IsRecruitmentWhisper(msg)
    if not msg or msg == "" then return false end

    local qConf = InspectorDB and InspectorDB.queue
    if qConf and qConf.captureAllWhispers then
        return true
    end

    -- If user defined custom keywords, check them
    if qConf and qConf.filterKeywords and qConf.filterKeywords ~= "" then
        local lower = string.lower(msg)
        for kw in string.gmatch(qConf.filterKeywords, "[^,;]+") do
            local cleanKW = string.lower(kw:match("^%s*(.-)%s*$") or kw)
            if cleanKW ~= "" and string.find(lower, cleanKW, 1, true) then
                return true
            end
        end
        return false
    end

    -- By default: Capture all incoming whispers while queue is enabled so no applicant is missed
    return true
end

-- ============================================================
-- QUEUE DATA OPERATIONS
-- ============================================================
function Inspector_Applicants_GetPendingCount()
    local c = 0
    for _, app in ipairs(InspectorApplicantQueue) do
        if app.status == "NEW" then c = c + 1 end
    end
    return c
end

local function UpdateNavBadge()
    local c = Inspector_Applicants_GetPendingCount()
    if Inspector_Shell_SetNavBadge then
        Inspector_Shell_SetNavBadge("applicants", c)
    end
end

function Inspector_Applicants_Add(sender, rawMsg)
    if not sender or sender == "" then return end

    local qConf = InspectorDB and InspectorDB.queue
    if qConf and qConf.enabled == false then return end

    -- Only while advertising check
    if qConf and qConf.onlyWhenAd then
        local lastAdTime = InspectorLastAdTime or 0
        local isRecent = lastAdTime > 0 and (GetTime() - lastAdTime) < 600
        local isAdActive = (Inspector_IsAdvertising and Inspector_IsAdvertising()) or (InspectorAdActive == true)
        if not (isAdActive or isRecent) then return end
    end

    -- Must pass recruitment content filter
    if not IsRecruitmentWhisper(rawMsg) then return end

    -- Check if sender is already in queue
    local existingIndex = nil
    for idx, app in ipairs(InspectorApplicantQueue) do
        if app.name == sender then
            existingIndex = idx
            break
        end
    end

    applicantIdSeq = applicantIdSeq + 1
    local now = GetTime()
    local detectedClass, detectedSpec, detectedRole, detectedOS = DetectSpecClassRole(rawMsg)
    local claimedGS     = DetectClaimedGS(rawMsg)
    local achLink       = ExtractFirstAchievement(rawMsg)

    if existingIndex then
        -- Update existing applicant and bump to top
        local app = table.remove(InspectorApplicantQueue, existingIndex)
        app.rawMsg      = rawMsg
        app.time        = now
        app.repeatCount = (app.repeatCount or 1) + 1
        if detectedClass then app.class = detectedClass end
        if detectedSpec  then app.spec = detectedSpec end
        if detectedOS    then app.offSpec = detectedOS end
        if detectedRole  then app.role = detectedRole end
        if claimedGS     then app.claimedGS = claimedGS end
        if achLink       then app.achievement = achLink end
        if app.status == "DECLINED" then app.status = "NEW" end

        table.insert(InspectorApplicantQueue, 1, app)
    else
        -- Create new applicant record
        local app = {
            id          = applicantIdSeq,
            name        = sender,
            rawMsg      = rawMsg,
            time        = now,
            class       = detectedClass,
            spec        = detectedSpec,
            offSpec     = detectedOS,
            role        = detectedRole,
            claimedGS   = claimedGS,
            achievement = achLink,
            status      = "NEW",
            repeatCount = 1,
        }

        table.insert(InspectorApplicantQueue, 1, app)

        -- Sound notification on new applicant
        if qConf and qConf.soundAlert ~= false then
            pcall(PlaySound, "TellMessage")
        end
    end

    -- Cap queue size
    while #InspectorApplicantQueue > MAX_QUEUE_SIZE do
        table.remove(InspectorApplicantQueue)
    end

    UpdateNavBadge()

    if Inspector_Applicants_RefreshUI then
        Inspector_Applicants_RefreshUI()
    end
end

function Inspector_Applicants_Remove(idOrName)
    for idx, app in ipairs(InspectorApplicantQueue) do
        if app.id == idOrName or app.name == idOrName then
            table.remove(InspectorApplicantQueue, idx)
            UpdateNavBadge()
            if Inspector_Applicants_RefreshUI then Inspector_Applicants_RefreshUI() end
            return true
        end
    end
    return false
end

function Inspector_Applicants_Clear()
    wipe(InspectorApplicantQueue)
    UpdateNavBadge()
    if Inspector_Applicants_RefreshUI then Inspector_Applicants_RefreshUI() end
end

function Inspector_Applicants_SetStatus(name, status)
    for _, app in ipairs(InspectorApplicantQueue) do
        if app.name == name then
            app.status = status
            UpdateNavBadge()
            if Inspector_Applicants_RefreshUI then Inspector_Applicants_RefreshUI() end
            return
        end
    end
end

-- ============================================================
-- APPLICANT ACTIONS (Invite, Inspect, Whisper, Decline)
-- ============================================================
local function TryApplicantInspect(name, unit)
    if not Inspector_TryInspect(unit, false) then return false end

    local status = "INSPECTING"
    if InspectorState == "READY" and InspectorActiveGUID and UnitGUID(unit) == InspectorActiveGUID then
        status = "INSPECTED"
    end
    Inspector_Applicants_SetStatus(name, status)
    return true
end

local function ApplicantUnitNames(unit)
    local name, realm = UnitName(unit)
    if not name then return end
    if name:find("-", 1, true) then return name end
    local localRealm = GetRealmName and GetRealmName()
    if localRealm then localRealm = localRealm:gsub("%s+", "") end
    if realm and realm ~= "" then realm = realm:gsub("%s+", "") else realm = localRealm end
    local full = realm and (name .. "-" .. realm) or name
    return full, (not realm or realm == localRealm) and name or nil
end
local function UnitMatchesApplicant(unit, name)
    local full, short = ApplicantUnitNames(unit)
    return name == full or name == short
end

function Inspector_Applicants_Invite(name)
    if not name or name == "" then return false end
    if (GetNumRaidMembers() > 0 and not (IsRaidLeader() or IsRaidOfficer()))
        or (GetNumPartyMembers() > 0 and GetNumRaidMembers() == 0 and not IsPartyLeader()) then
        Inspector_SetStatus("You need group leader or raid assistant permission to invite."); return false
    end
    if GetNumRaidMembers() >= 40 then Inspector_SetStatus("The raid is full."); return false end
    if GetNumRaidMembers() == 0 and GetNumPartyMembers() >= 4 then
        Inspector_SetStatus("The party is full. Convert it to a raid before inviting more players."); return false
    end
    if UnitMatchesApplicant("player", name) then return false end
    local ok, result = pcall(InviteUnit, name)
    if not ok or result == false then Inspector_SetStatus("The client did not accept the invite request."); return false end
    Inspector_Applicants_SetStatus(name, "INVITED")
    Inspector_SetStatus("Invite requested for " .. name .. ".")
    return true
end

function Inspector_Applicants_Decline(name)
    if not name or name == "" then return end
    Inspector_Applicants_SetStatus(name, "DECLINED")
end

function Inspector_Applicants_Whisper(name, templateText)
    if not name or name == "" then return end
    if templateText and templateText ~= "" then
        local ok, reason = Inspector_SafeSendChatMessage(templateText, "WHISPER", name)
        if not ok then Inspector_SetStatus(reason) end
        return ok
    else
        ChatFrame_OpenChat("/w " .. name .. " ")
    end
end

function Inspector_Applicants_Inspect(name)
    if not name or name == "" then return end

    if not InspectorFrame then
        if Inspector_CreateFrame then Inspector_CreateFrame() end
    end
    if InspectorFrame and not InspectorFrame:IsShown() then
        InspectorFrame:Show()
    end

    -- 1. Check if applicant is player self
    if UnitMatchesApplicant("player", name) then
        Inspector_Shell_ActivateModule("inspector")
        TryApplicantInspect(name, "player")
        return
    end

    -- 2. Check if target is already currently selected
    if UnitExists("target") and UnitMatchesApplicant("target", name) then
        Inspector_Shell_ActivateModule("inspector")
        TryApplicantInspect(name, "target")
        return
    end

    -- 3. Check an explicitly matching focus. Mouseovers never choose a player.
    if UnitExists("focus") and UnitMatchesApplicant("focus", name) then
        Inspector_Shell_ActivateModule("inspector")
        TryApplicantInspect(name, "focus")
        return
    end

    -- 4. Check if applicant is already in party/raid
    local numRaid = GetNumRaidMembers()
    for i = 1, numRaid do
        local u = "raid" .. i
        if UnitMatchesApplicant(u, name) then
            Inspector_Shell_ActivateModule("inspector")
            TryApplicantInspect(name, u)
            return
        end
    end

    local numParty = GetNumPartyMembers()
    for i = 1, numParty do
        local u = "party" .. i
        if UnitMatchesApplicant(u, name) then
            Inspector_Shell_ActivateModule("inspector")
            TryApplicantInspect(name, u)
            return
        end
    end

    -- 5. Out of group and not targeted: attempt TargetByName and TargetUnit if out of combat
    if not InCombatLockdown() then
        if TargetByName then
            pcall(TargetByName, name, true)
        end
        if not (UnitExists("target") and UnitMatchesApplicant("target", name)) and TargetUnit then
            pcall(TargetUnit, name)
        end
    end

    if UnitExists("target") and UnitMatchesApplicant("target", name) then
        Inspector_Shell_ActivateModule("inspector")
        TryApplicantInspect(name, "target")
    else
        DEFAULT_CHAT_FRAME:AddMessage(string.format("|cfff4d35e[Inspector]|r Target |cffffffff%s|r while nearby (~28y) to inspect gear.", name))
    end
end

-- ============================================================
-- EVENT LISTENER FOR WHISPERS & GROUP ROSTER
-- ============================================================
local appEventFrame = CreateFrame("Frame", "InspectorApplicantEventFrame")
appEventFrame:RegisterEvent("CHAT_MSG_WHISPER")
appEventFrame:RegisterEvent("PARTY_MEMBERS_CHANGED")
appEventFrame:RegisterEvent("RAID_ROSTER_UPDATE")

appEventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "CHAT_MSG_WHISPER" then
        local msg, sender = ...
        if sender and msg then
            Inspector_Applicants_Add(sender, msg)
        end

    elseif event == "PARTY_MEMBERS_CHANGED" or event == "RAID_ROSTER_UPDATE" then
        local updated = false
        local members = {}
        local count = GetNumRaidMembers()
        local prefix = count > 0 and "raid" or "party"
        if count == 0 then count = GetNumPartyMembers() end
        for i = 1, count do
            local full, short = ApplicantUnitNames(prefix .. i)
            if full then members[full] = true end
            if short then members[short] = true end
        end
        for _, app in ipairs(InspectorApplicantQueue) do
            if members[app.name] and app.status ~= "JOINED" then
                app.status = "JOINED"; updated = true
            elseif not members[app.name] and app.status == "JOINED" then
                app.status = "LEFT"; updated = true
            end
        end
        if updated then
            UpdateNavBadge()
            if Inspector_Applicants_RefreshUI then Inspector_Applicants_RefreshUI() end
        end
    end
end)
