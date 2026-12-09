-------------------------------------------------------------------------------
--                        Inspector_UI_Theme.lua                             --
-- Selectable window themes: colour palettes, heading font, and decoration. --
-- A theme is applied once at ADDON_LOADED, before the window is built, by  --
-- copying its palette into the shared Inspector_UI.C colours. Changing it  --
-- reloads the UI. WoW 3.3.5a (Interface: 30300).                           --
-------------------------------------------------------------------------------

local C = Inspector_UI.C
local MEDIA = "Interface\\AddOns\\Inspector\\Media\\"

local function Hex(hex, a)
    return { r = tonumber(hex:sub(2, 3), 16) / 255, g = tonumber(hex:sub(4, 5), 16) / 255,
             b = tonumber(hex:sub(6, 7), 16) / 255, a = a or 1 }
end

-- Default: the colours defined in Inspector_UI_Lib.lua, captured before any theme.
local defaultPalette = {}
for key, col in pairs(C) do defaultPalette[key] = { r = col.r, g = col.g, b = col.b, a = col.a } end

Inspector_UI_Themes = {
    {
        key = "default", label = "Default",
        description = "The original dark interface with gold accents.",
        palette = defaultPalette,
    },
    {
        key = "wotlk", label = "Wrath of the Lich King",
        description = "Ice-blue accents, frozen textures, and a decorative title.",
        -- Icecrown palette from the Mirmidones guild site (void, Frostmourne blue, frost grey).
        palette = {
            BG_DEEP        = Hex("#0A0C11"),
            BG_CARD        = Hex("#101721", .88),
            BG_ROW_ALT     = Hex("#172231", .92),
            BG_INPUT       = Hex("#06090E", .95),
            BG_HOVER       = Hex("#1B2C40"),
            BG_SELECTED    = Hex("#1D3A5A"),
            BORDER_BASE    = Hex("#526B84"),
            BORDER_FOCUS   = Hex("#8CCBFF"),
            ACCENT         = Hex("#61A7E5"),
            PURPLE         = Hex("#8CCBFF"),
            TEXT_PRIMARY   = Hex("#E6EEF5"),
            TEXT_SEC       = Hex("#AEBDC9"),
            TEXT_MUTED     = Hex("#96A5B4"),
            TEXT_ON_ACCENT = Hex("#05080D"),
            POSITIVE       = Hex("#86C92E"),
            WARNING        = Hex("#E8B04A"),
            DANGER         = Hex("#E2595E"),
        },
        headingFont = MEDIA .. "Fonts\\CinzelDecorative-Bold.ttf",
        headingGlow = Hex("#4C99E0", .85),
        uppercaseTabs = true,
        icon = "Interface\\Icons\\Spell_Frost_FrostArmor02",
        frost = {
            tile = MEDIA .. "Textures\\frost_tile",
            edge = MEDIA .. "Textures\\frost_edge",
            tint = Hex("#8CCBFF"),
            glow = Hex("#4C99E0"),
            titleTop = Hex("#050608"),
            titleBottom = Hex("#10243A"),
        },
    },
}

local themesByKey = {}
for _, theme in ipairs(Inspector_UI_Themes) do themesByKey[theme.key] = theme end
local active = themesByKey.default
local headingFontReady

function Inspector_UI_HasTheme(key) return type(key) == "string" and themesByKey[key] ~= nil end
function Inspector_UI_GetTheme(key) if key ~= nil then return themesByKey[key] end return active end

function Inspector_UI_ApplyTheme(key)
    local theme = themesByKey[key] or themesByKey.default
    for name, col in pairs(theme.palette) do
        local target = C[name]
        if target then target.r, target.g, target.b, target.a = col.r, col.g, col.b, col.a end
    end
    active, headingFontReady = theme, nil
    return theme.key
end

-- Check once that the client can render the theme's font. A font file the
-- client cannot load would otherwise leave headings blank.
local function HeadingFontReady()
    if headingFontReady ~= nil then return headingFontReady end
    headingFontReady = false
    if not active.headingFont or not UIParent then return false end
    local ok, width = pcall(function()
        local probe = UIParent:CreateFontString(nil, "OVERLAY")
        probe:SetFont(active.headingFont, 12, "")
        probe:SetText("Frost")
        local measured = probe:GetStringWidth()
        probe:Hide()
        return measured
    end)
    headingFontReady = ok and type(width) == "number" and width > 0
    return headingFontReady
end

-- Functional headings use the same readable font in both themes. Reserve the
-- decorative font and glow for the window title.
function Inspector_UI_StyleHeading(fs, size, decorative)
    if not fs then return fs end
    local themed = decorative and HeadingFontReady()
    fs:SetFont(themed and active.headingFont or "Fonts\\ARIALN.TTF", Inspector_UI_FontSize(size or 12), "")
    fs:SetShadowOffset(0, 0)
    local glow = active.headingGlow
    if themed and glow and fs.SetShadowColor then
        fs:SetShadowColor(glow.r, glow.g, glow.b, glow.a)
        fs:SetShadowOffset(1, -1)
    end
    return fs
end

-- Use sentence case for functional labels in both themes.
function Inspector_UI_TabText(text)
    return text
end

-- Style a tab-like button's caption.
function Inspector_UI_StyleTab(button, text, size)
    if not button then return button end
    button:SetText(Inspector_UI_TabText(text))
    Inspector_UI_StyleHeading(button.label, math.max(11, size or 11))
    return button
end

local function Gradient(texture, bottom, top)
    texture:SetTexture("Interface\\Buttons\\WHITE8X8")
    if texture.SetGradientAlpha then
        texture:SetGradientAlpha("VERTICAL", bottom.r, bottom.g, bottom.b, bottom.a, top.r, top.g, top.b, top.a)
    else
        texture:SetVertexColor(top.r, top.g, top.b, top.a)
    end
end

-- Frost decoration for the main window. parts: titleBar, titleBG, titleSep,
-- icon, footerHeight. Missing texture files simply draw nothing.
function Inspector_UI_DecorateWindow(f, parts)
    local frost = active.frost
    if parts.icon and active.icon then
        parts.icon:SetTexture(active.icon)
        parts.icon:SetVertexColor(1, 1, 1)
    end
    if not frost then return end
    local w, h = f:GetWidth(), f:GetHeight()
    local tint, glow = frost.tint, frost.glow

    -- Seamless ice crystals behind everything; texture coordinates past 1 repeat.
    local crystals = f:CreateTexture(nil, "BACKGROUND")
    crystals:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
    crystals:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    crystals:SetTexture(frost.tile)
    crystals:SetTexCoord(0, w / 256, 0, h / 256)
    crystals:SetVertexColor(tint.r, tint.g, tint.b, .16)

    -- Frozen rim under the title bar and, mirrored, above the footer.
    local top = f:CreateTexture(nil, "BORDER")
    top:SetPoint("TOPLEFT", parts.titleBar, "BOTTOMLEFT", 1, 0)
    top:SetPoint("TOPRIGHT", parts.titleBar, "BOTTOMRIGHT", -1, 0)
    top:SetHeight(84)
    top:SetTexture(frost.edge)
    top:SetVertexColor(tint.r, tint.g, tint.b, .5)
    local bottom = f:CreateTexture(nil, "BORDER")
    bottom:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, parts.footerHeight or 0)
    bottom:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, parts.footerHeight or 0)
    bottom:SetHeight(56)
    bottom:SetTexture(frost.edge)
    bottom:SetTexCoord(0, 1, 1, 0)
    bottom:SetVertexColor(tint.r, tint.g, tint.b, .3)

    -- Title bar: dark steel fading into a Frostmourne-blue glow line.
    if parts.titleBG then Gradient(parts.titleBG, frost.titleBottom, frost.titleTop) end
    if parts.titleSep then parts.titleSep:SetTexture(glow.r, glow.g, glow.b, .9) end
    local shine = parts.titleBar:CreateTexture(nil, "ARTWORK")
    shine:SetPoint("BOTTOMLEFT", parts.titleBar, "BOTTOMLEFT", 0, 1)
    shine:SetPoint("BOTTOMRIGHT", parts.titleBar, "BOTTOMRIGHT", 0, 1)
    shine:SetHeight(12)
    Gradient(shine, { r = glow.r, g = glow.g, b = glow.b, a = .28 }, { r = glow.r, g = glow.g, b = glow.b, a = 0 })
end
