-- Compact settings with fixed category pages.
local C, UC = Inspector_UI.C, Inspector_UI.UC
local pages, tabs, checkboxes = {}, {}, {}
local W = Inspector_UI.CONTENT_W
local function Text(parent, text, y, color)
    local fs = Inspector_UI_MakeText(parent, nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, y); fs:SetWidth(W - 16)
    fs:SetJustifyH("LEFT"); fs:SetWordWrap(false); fs:SetTextColor(UC(color or C.TEXT_SEC)); fs:SetText(text)
    if color == C.ACCENT then Inspector_UI_StyleHeading(fs, 13) end
    return fs
end
local function ShowPage(id)
    for i, page in ipairs(pages) do if i == id then page:Show() else page:Hide() end; tabs[i]:SetSelected(i == id) end
end
local function Check(parent, key, label, y, db, callback, name)
    local cb = Inspector_UI_MakeCheckBox(parent, { name = name or ("InspectorSetCB_" .. key), label = label,
        x = 8, y = y, dbTable = db or InspectorDB, dbKey = key, labelWidth = W - 44, onChanged = callback })
    table.insert(checkboxes, { cb = cb, db = db or InspectorDB, key = key })
end
function Inspector_Settings_Build(parent)
    local root = CreateFrame("Frame", "InspectorModuleSettings", parent); root:SetAllPoints(parent)
    for i, label in ipairs({ "Display", "Reports", "Recruitment" }) do
        local id = i
        tabs[i] = Inspector_UI_MakeButton(root, { name = "InspectorSettingsTab_" .. i, text = label,
            x = (i - 1) * 172, y = 0, w = 166, h = 26, onClick = function() ShowPage(id) end })
        Inspector_UI_StyleTab(tabs[i], label, 11)
        pages[i] = CreateFrame("Frame", nil, root); pages[i]:SetSize(W, Inspector_UI.CONTENT_H - 36)
        pages[i]:SetPoint("TOPLEFT", root, "TOPLEFT", 0, -36)
    end
    Text(pages[1], "Window and inspection", -4, C.ACCENT)
    Check(pages[1], "autoOpen", "Open Inspector automatically when inspecting", -34)
    Check(pages[1], "locked", "Lock window position", -66)
    Check(pages[1], "showIlvl", "Show item levels on character equipment", -98, nil, function()
        if Inspector_GetCurrentData() then Inspector_UpdateDisplay(Inspector_GetCurrentData()) end
    end)
    Check(pages[1], "showPvPGlow", "Highlight PvP equipment", -130, nil, function()
        if Inspector_GetCurrentData() then Inspector_UpdateDisplay(Inspector_GetCurrentData()) end
    end)
    Check(pages[1], "showMinimap", "Show minimap button", -162, nil, function(_, value) Inspector_ToggleMinimapButton(value) end)
    Inspector_UI_MakeButton(pages[1], { name = "InspectorSetResetPos", text = "Center window", x = 8, y = -210, w = 190, h = 26,
        onClick = function()
            InspectorFrame:SetUserPlaced(false); InspectorFrame:ClearAllPoints(); InspectorFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
            InspectorDB.x, InspectorDB.y = nil, nil
        end })
    Inspector_UI_MakeButton(pages[1], { text = "Reset minimap position", x = 210, y = -210, w = 220, h = 26,
        onClick = function() InspectorDB.minimapAngle = 215; Inspector_UpdateMinimapPosition() end })
    Text(pages[1], "Drag the title bar to move. Escape closes Inspector.", -258)

    -- Themes recolour widgets as they are built, so switching reloads the UI.
    Text(pages[1], "Appearance", -296, C.ACCENT)
    local applied = Inspector_UI_GetTheme().key
    local themeOptions = {}
    for _, theme in ipairs(Inspector_UI_Themes) do themeOptions[#themeOptions + 1] = { value = theme.key, label = theme.label } end
    local themeNote = Text(pages[1], "", -360)
    local function Describe(key)
        local theme = Inspector_UI_GetTheme(key)
        themeNote:SetText(theme and theme.description or "")
    end
    local themePick
    themePick = Inspector_UI_MakeDropdown(pages[1], { name = "InspectorSetTheme", x = 8, y = -322, w = 250,
        options = themeOptions, value = applied, onChanged = function(key)
            Describe(key)
            if key == applied then return end
            local theme = Inspector_UI_GetTheme(key)
            local popup = StaticPopup_Show("INSPECTOR_CONFIRM_THEME", theme and theme.label or key)
            if popup then popup.data = key else themePick:SetValue(applied); Describe(applied) end
        end })
    Text(pages[1], "Changing the theme reloads the interface.", -382, C.TEXT_MUTED)
    Describe(applied)
    pages[1].themePick, pages[1].describeTheme = themePick, Describe
    Text(pages[1], "UI density", -422):SetWidth(120)
    local appliedDensity = Inspector_UI_IsComfortable() and "comfortable" or "compact"
    local densityPick
    densityPick = Inspector_UI_MakeDropdown(pages[1], { name = "InspectorSetDensity", x = 140, y = -414, w = 250,
        value = appliedDensity, options = { { value = "compact", label = "Compact" }, { value = "comfortable", label = "Comfortable (larger text)" } },
        onChanged = function(key)
            if key == appliedDensity then return end
            local label = key == "comfortable" and "Comfortable" or "Compact"
            local popup = StaticPopup_Show("INSPECTOR_CONFIRM_DENSITY", label)
            if popup then popup.data = key else densityPick:SetValue(appliedDensity) end
        end })
    pages[1].densityPick = densityPick
    Text(pages[2], "Include in inspection reports", -4, C.ACCENT)
    for i, def in ipairs({ { "reportGS", "GearScore" }, { "reportIlvl", "Average item level" }, { "reportSpec", "Talent specialization" },
        { "reportEnchants", "Enchant audit" }, { "reportGems", "Socket audit" }, { "reportPvP", "PvP equipment" },
        { "reportDetails", "Affected slot names" }, { "reportGroup", "Raid group" }, { "reportTier", "Tier 9 / Tier 10 set pieces" } }) do
        Check(pages[2], def[1], def[2], -34 - (i - 1) * 30)
    end
    Text(pages[3], "Applicant capture", -4, C.ACCENT)
    Check(pages[3], "enabled", "Listen for recruitment whispers", -34, InspectorDB.queue, nil, "InspectorQueueEnabled")
    Check(pages[3], "onlyWhenAd", "Only capture around recent recruitment ads", -66, InspectorDB.queue, nil, "InspectorAppChkOnlyAd")
    Check(pages[3], "soundAlert", "Play a sound for new applicants", -98, InspectorDB.queue, nil, "InspectorAppChkSound")
    Text(pages[3], "Keyword filter (comma separated; empty accepts all)", -146)
    local eb = Inspector_UI_MakeEditBox(pages[3], { x = 8, y = -166, w = W - 16, h = 26,
        onChanged = function(self, user) if user then InspectorDB.queue.filterKeywords = self:GetText() end end })
    eb:SetText(InspectorDB.queue.filterKeywords or "")
    Text(pages[3], "The queue keeps up to 50 applicants until /reload or exit.", -218)
    Text(pages[3], "Class, role, and GS from whispers are unverified claims.", -242)
    Text(pages[3], "Channels, requirements and timers: Recruit > Options.", -278)
    root:SetScript("OnShow", function()
        for _, entry in ipairs(checkboxes) do entry.cb:SetChecked(entry.db[entry.key] == true) end
        eb:SetText(InspectorDB.queue.filterKeywords or "")
        pages[1].themePick:SetValue(Inspector_UI_GetTheme().key); pages[1].describeTheme(Inspector_UI_GetTheme().key)
        densityPick:SetValue(appliedDensity)
    end)
    ShowPage(1); return root
end
StaticPopupDialogs["INSPECTOR_CONFIRM_DENSITY"] = {
    text = "Use %s density?\nThis reloads the interface to apply text and row sizes.",
    button1 = ACCEPT or "Accept", button2 = CANCEL or "Cancel",
    OnAccept = function(self) InspectorDB.uiDensity = self.data; ReloadUI() end,
    OnCancel = function()
        if pages[1] and pages[1].densityPick then
            pages[1].densityPick:SetValue(Inspector_UI_IsComfortable() and "comfortable" or "compact")
        end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
StaticPopupDialogs["INSPECTOR_CONFIRM_THEME"] = {
    text = "Switch Inspector to the %s theme?\nThis reloads the interface.",
    button1 = ACCEPT or "Accept", button2 = CANCEL or "Cancel",
    OnAccept = function(self)
        InspectorDB.theme = self.data
        ReloadUI()
    end,
    OnCancel = function()
        -- Keep showing the theme that is actually applied.
        local page = pages[1]
        if page and page.themePick then
            local applied = Inspector_UI_GetTheme().key
            page.themePick:SetValue(applied); page.describeTheme(applied)
        end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
Inspector_Shell_RegisterModule({ key = "settings", label = "Settings", icon = "Interface\\Icons\\INV_Misc_Gear_01", onCreate = Inspector_Settings_Build })

-- ============================================================
-- BLIZZARD INTERFACE OPTIONS REGISTRATION
-- Adds Inspector to Game Menu -> Interface -> AddOns
-- ============================================================
local function Inspector_RegisterBlizzardInterfaceOptions()
    if InspectorBlizzardOptionsPanel then return end
    local panel = CreateFrame("Frame", "InspectorBlizzardOptionsPanel", UIParent)
    panel.name = "Inspector"

    local title = Inspector_UI_MakeText(panel, nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)
    title:SetText("Inspector Suite " .. (Inspector_Version or "v1.0"))

    local subText = Inspector_UI_MakeText(panel, nil, "ARTWORK", "GameFontHighlightSmall")
    subText:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    subText:SetText("Raid Master Toolkit: GearScore, Audit, Raid Achievements, and Raid Advertiser.")

    local openBtn = CreateFrame("Button", "InspectorBlizzOptMainBtn", panel, "UIPanelButtonTemplate")
    openBtn:SetSize(150, 24)
    openBtn:SetPoint("TOPLEFT", subText, "BOTTOMLEFT", 0, -18)
    openBtn:SetText("Open Inspector")
    openBtn:SetScript("OnClick", function()
        if InterfaceOptionsFrame then InterfaceOptionsFrame:Hide() end
        if GameMenuFrame then GameMenuFrame:Hide() end
        if InspectorFrame then
            InspectorFrame:Show()
            Inspector_SelectTab(1)
        elseif Inspector_CreateFrame then
            Inspector_CreateFrame()
            if InspectorFrame then
                InspectorFrame:Show()
                Inspector_SelectTab(1)
            end
        end
    end)
    Inspector_UI_Skin(openBtn, "button")

    local openAdBtn = CreateFrame("Button", "InspectorBlizzOptAdBtn", panel, "UIPanelButtonTemplate")
    openAdBtn:SetSize(150, 24)
    openAdBtn:SetPoint("LEFT", openBtn, "RIGHT", 10, 0)
    openAdBtn:SetText("Raid Advertiser")
    openAdBtn:SetScript("OnClick", function()
        if InterfaceOptionsFrame then InterfaceOptionsFrame:Hide() end
        if GameMenuFrame then GameMenuFrame:Hide() end
        if InspectorFrame then
            InspectorFrame:Show()
            Inspector_SelectTab(4)
        elseif Inspector_CreateFrame then
            Inspector_CreateFrame()
            if InspectorFrame then
                InspectorFrame:Show()
                Inspector_SelectTab(4)
            end
        end
    end)
    Inspector_UI_Skin(openAdBtn, "button")

    local openCfgBtn = CreateFrame("Button", "InspectorBlizzOptCfgBtn", panel, "UIPanelButtonTemplate")
    openCfgBtn:SetSize(150, 24)
    openCfgBtn:SetPoint("LEFT", openAdBtn, "RIGHT", 10, 0)
    openCfgBtn:SetText("Settings")
    openCfgBtn:SetScript("OnClick", function()
        if InterfaceOptionsFrame then InterfaceOptionsFrame:Hide() end
        if GameMenuFrame then GameMenuFrame:Hide() end
        if InspectorFrame then
            InspectorFrame:Show()
            Inspector_SelectTab(5)
        elseif Inspector_CreateFrame then
            Inspector_CreateFrame()
            if InspectorFrame then
                InspectorFrame:Show()
                Inspector_SelectTab(5)
            end
        end
    end)
    Inspector_UI_Skin(openCfgBtn, "button")

    local autoOpenCB = Inspector_UI_MakeCheckBox(panel, {
        name       = "InspectorBlizzOpt_autoOpen",
        label      = "Auto-open Inspector window on /inspect target",
        x          = 16, y = -110,
        onChanged = function(_, value) if InspectorDB then InspectorDB.autoOpen = value end end,
        labelWidth = 360,
    })

    local minimapCB = Inspector_UI_MakeCheckBox(panel, {
        name       = "InspectorBlizzOpt_showMinimap",
        label      = "Show Minimap button",
        x          = 16, y = -138,

        labelWidth = 360,
        onChanged  = function(_, v)
            if InspectorDB then InspectorDB.showMinimap = v end
            if Inspector_ToggleMinimapButton then Inspector_ToggleMinimapButton(v) end
        end,
    })

    panel.refresh = function()
        if InspectorDB then
            if autoOpenCB then autoOpenCB:SetChecked(InspectorDB.autoOpen == true and 1 or nil) end
            if minimapCB then minimapCB:SetChecked(InspectorDB.showMinimap ~= false and 1 or nil) end
        end
    end

    panel:SetScript("OnShow", function() panel.refresh() end)
    InterfaceOptions_AddCategory(panel)
end

if InterfaceOptions_AddCategory then
    Inspector_RegisterBlizzardInterfaceOptions()
end
