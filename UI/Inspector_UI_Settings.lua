-------------------------------------------------------------------------------
--                     Inspector_UI_Settings.lua                             --
-- Settings & Commands module. All settings write directly to InspectorDB.  --
-- WoW 3.3.5a (Interface: 30300).                                           --
-------------------------------------------------------------------------------

local C  = Inspector_UI.C
local UC = Inspector_UI.UC

-- ============================================================
-- BUILD MODULE FRAME
-- ============================================================
function Inspector_Settings_Build(parent)
    local W   = (parent:GetWidth() and parent:GetWidth() > 0) and parent:GetWidth() or (Inspector_UI.CONTENT_W or 675)
    local PAD = 16

    local root = CreateFrame("Frame", "InspectorModuleSettings", parent)
    root:SetAllPoints(parent)

    local header = Inspector_UI_MakeCard(root, { x = 10, y = -8, w = 855, h = 62 })
    Inspector_UI_MakeSectionHeader(header, { x = 14, y = -13, label = "Make Inspector yours" })
    local description = Inspector_UI_MakeText(header, nil, "OVERLAY", "GameFontHighlightSmall")
    description:SetPoint("TOPLEFT", header, "TOPLEFT", 16, -37)
    description:SetTextColor(UC(C.TEXT_SEC))
    description:SetText("Display preferences, window controls, and report options. Changes save automatically.")

    local sf, content = Inspector_UI_MakeScrollFrame(root, {
        name = "InspectorSettingsSF",
        x = 0, y = -82, x2 = -20, y2 = 0, contentH = 600,
    })

    local y = -PAD

    -- --- General & Display ------------------------------------
    Inspector_UI_MakeSectionHeader(content, { x = PAD, y = y, label = "General & Display" })
    y = y - 22
    Inspector_UI_MakeDivider(content, { x = PAD, y = y, rightPad = PAD })
    y = y - 10

    local genCBs = {
        {
            label = "Auto-open Inspector window on /inspect target",
            dbKey = "autoOpen",
            onChanged = function(_, v)
                Inspector_SetStatus(v and "Auto-open on inspect enabled." or "Auto-open on inspect disabled.")
            end,
        },
        {
            label = "Show item level numbers on equipment slot icons",
            dbKey = "showIlvl",
            onChanged = function(_, v)
                if Inspector_GetCurrentData and Inspector_UpdateDisplay then
                    local data = Inspector_GetCurrentData()
                    if data then Inspector_UpdateDisplay(data) end
                end
                Inspector_SetStatus(v and "Item levels enabled on equipment slots." or "Item levels hidden on equipment slots.")
            end,
        },
        {
            label = "Show red PvP glow borders on PvP equipment slots",
            dbKey = "showPvPGlow",
            onChanged = function(_, v)
                if Inspector_GetCurrentData and Inspector_UpdateDisplay then
                    local data = Inspector_GetCurrentData()
                    if data then Inspector_UpdateDisplay(data) end
                end
                Inspector_SetStatus(v and "PvP slot glow borders enabled." or "PvP slot glow borders disabled.")
            end,
        },
        {
            label = "Lock Inspector window position (disable dragging)",
            dbKey = "locked",
            onChanged = function(_, v)
                Inspector_SetStatus(v and "Window position locked (cannot drag)." or "Window position unlocked (can drag).")
            end,
        },
        {
            label = "Show Minimap button",
            dbKey = "showMinimap",
            onChanged = function(_, v)
                if Inspector_ToggleMinimapButton then
                    Inspector_ToggleMinimapButton(v)
                end
                Inspector_SetStatus(v and "Minimap button shown." or "Minimap button hidden.")
            end,
        },
    }
    for _, cd in ipairs(genCBs) do
        local cb = Inspector_UI_MakeCheckBox(content, {
            name       = "InspectorSetCB_"..cd.dbKey,
            label      = cd.label,
            x          = PAD, y = y,
            dbTable    = InspectorDB, dbKey = cd.dbKey,
            labelWidth = 420,
            onChanged  = cd.onChanged,
        })
        y = y - 28
    end

    y = y - 10

    local resetPosBtn = Inspector_UI_MakeButton(content, {
        name = "InspectorSetResetPos", text = "Reset Window Position",
        x = PAD, y = y, w = 180, h = 22,
        tooltip = { "Reset Window Position", "Moves the Inspector window back to screen center." },
        onClick = function(self)
            if InspectorFrame then
                InspectorFrame:SetUserPlaced(false)
                InspectorFrame:ClearAllPoints()
                InspectorFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
                if InspectorDB then
                    InspectorDB.x = nil
                    InspectorDB.y = nil
                end
            end
            if Inspector_SetStatus then
                Inspector_SetStatus("|cff70d09eWindow position reset to screen center.|r")
            end
            local chat = DEFAULT_CHAT_FRAME or ChatFrame1
            if chat then
                chat:AddMessage("|cfff4d35e[Inspector]|r Window position reset to center.")
            end
            self:SetText("|cff70d09ePosition Reset!|r")
            local t = 0
            self:SetScript("OnUpdate", function(btn, elapsed)
                t = t + elapsed
                if t >= 1.5 then
                    btn:SetScript("OnUpdate", nil)
                    btn:SetText("Reset Window Position")
                end
            end)
        end,
    })

    local resetMMBtn = Inspector_UI_MakeButton(content, {
        name = "InspectorSetResetMM", text = "Reset Minimap Button",
        x = PAD + 188, y = y, w = 160, h = 22,
        tooltip = { "Reset Minimap Button", "Returns the minimap button to its default position." },
        onClick = function(self)
            if InspectorDB then
                InspectorDB.minimapAngle = 215
                InspectorDB.showMinimap  = true
            end
            if not minimapButton and Inspector_CreateMinimapButton then
                Inspector_CreateMinimapButton()
            end
            if Inspector_UpdateMinimapPosition then
                Inspector_UpdateMinimapPosition()
            end
            if Inspector_ToggleMinimapButton then
                Inspector_ToggleMinimapButton(true)
            end
            local cb = _G["InspectorSetCB_showMinimap"]
            if cb then cb:SetChecked(1) end
            if Inspector_SetStatus then
                Inspector_SetStatus("|cff70d09eMinimap button reset to default angle (215 deg).|r")
            end
            local chat = DEFAULT_CHAT_FRAME or ChatFrame1
            if chat then
                chat:AddMessage("|cfff4d35e[Inspector]|r Minimap button reset to default position.")
            end
            self:SetText("|cff70d09eMinimap Reset!|r")
            local t = 0
            self:SetScript("OnUpdate", function(btn, elapsed)
                t = t + elapsed
                if t >= 1.5 then
                    btn:SetScript("OnUpdate", nil)
                    btn:SetText("Reset Minimap Button")
                end
            end)
        end,
    })

    y = y - 32

    -- --- Report Message Options -------------------------------
    Inspector_UI_MakeSectionHeader(content, { x = PAD, y = y, label = "Report Message Options" })
    y = y - 22
    Inspector_UI_MakeDivider(content, { x = PAD, y = y, rightPad = PAD })
    y = y - 10

    local repCBs = {
        { label = "Include GearScore",          dbKey = "reportGS",       col = 1 },
        { label = "Include Missing Enchants",    dbKey = "reportEnchants", col = 2 },
        { label = "Include Average Item Level",  dbKey = "reportIlvl",     col = 1 },
        { label = "Include Empty Sockets & Gems",dbKey = "reportGems",     col = 2 },
        { label = "Include Talent Spec",         dbKey = "reportSpec",     col = 1 },
        { label = "Include Specific Slot Names", dbKey = "reportDetails",  col = 2 },
        { label = "Include PvP Pieces Count",    dbKey = "reportPvP",      col = 1 },
        { label = "Include Raid Group Number",   dbKey = "reportGroup",    col = 2 },
    }
    local colW3 = math.floor((W - PAD * 2 - 20) / 2)
    local rowY1 = y
    local col1rows, col2rows = 0, 0
    for _, cd in ipairs(repCBs) do
        local xOff = cd.col == 1 and PAD or PAD + colW3
        local rowY = cd.col == 1 and (rowY1 - col1rows * 24) or (rowY1 - col2rows * 24)
        Inspector_UI_MakeCheckBox(content, {
            name       = "InspectorRepSet_"..cd.dbKey,
            label      = cd.label,
            x          = xOff, y = rowY,
            dbTable    = InspectorDB, dbKey = cd.dbKey,
            labelWidth = math.min(260, colW3 - 32),
            onChanged  = function()
                if Inspector_SetStatus then
                    Inspector_SetStatus("Report settings updated.")
                end
            end,
        })
        if cd.col == 1 then col1rows = col1rows + 1 else col2rows = col2rows + 1 end
    end
    y = rowY1 - math.max(col1rows, col2rows) * 24 - 16

    -- --- Slash Commands Reference -----------------------------
    Inspector_UI_MakeSectionHeader(content, { x = PAD, y = y, label = "Slash Commands" })
    y = y - 22
    Inspector_UI_MakeDivider(content, { x = PAD, y = y, rightPad = PAD })
    y = y - 10

    local slashCard = Inspector_UI_MakeCard(content, { x = PAD, y = y, w = W - PAD * 2 - 20, h = 120 })
    local slashCmds = {
        "/ins                - Open Inspector window",
        "/ins ad             - Open Raid Advertiser",
        "/ins broadcast      - Broadcast immediately (all configured channels)",
        "/ins details        - Open Details & Audit tab",
        "/ins achievements   - Open Raid Achievements tab",
        "/ins config         - Open Settings",
        "/ins move <1-8>     - Move inspected player to Raid Group N",
        "/ins minimap        - Toggle minimap button",
        "/ins target         - Inspect current target",
    }
    for idx, cmd in ipairs(slashCmds) do
        local fs = Inspector_UI_MakeText(slashCard, nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", slashCard, "TOPLEFT", 10, -(idx - 1) * 12 - 8)
        fs:SetWidth(W - PAD * 2 - 40); fs:SetJustifyH("LEFT")
        local cmdPart, descPart = cmd:match("^(/[^-]+)(- .+)$")
        if cmdPart and descPart then
            fs:SetText(Inspector_UI_AccentStr(cmdPart) .. Inspector_UI_MutedStr(descPart))
        else
            fs:SetText(cmd); fs:SetTextColor(UC(C.TEXT_SEC))
        end
    end
    y = y - 130

    -- --- About ------------------------------------------------
    Inspector_UI_MakeSectionHeader(content, { x = PAD, y = y, label = "About" })
    y = y - 22
    Inspector_UI_MakeDivider(content, { x = PAD, y = y, rightPad = PAD })
    y = y - 10

    local aboutCard = Inspector_UI_MakeCard(content, { x = PAD, y = y, w = W - PAD * 2 - 20, h = 56 })
    local aboutFS = Inspector_UI_MakeText(aboutCard, nil, "OVERLAY", "GameFontNormal")
    aboutFS:SetPoint("TOPLEFT", aboutCard, "TOPLEFT", 10, -10)
    aboutFS:SetText(Inspector_UI_AccentStr("Inspector Suite") .. " " ..
        Inspector_UI_MutedStr(Inspector_Version or "v1.0") .. " " ..
        Inspector_UI_SecStr("- WoW 3.3.5a / Interface: 30300"))

    local aboutFS2 = Inspector_UI_MakeText(aboutCard, nil, "OVERLAY", "GameFontNormalSmall")
    aboutFS2:SetPoint("TOPLEFT", aboutFS, "BOTTOMLEFT", 0, -8)
    aboutFS2:SetTextColor(UC(C.TEXT_MUTED))
    aboutFS2:SetText("Raid master toolkit: Player Inspector, Gear Audit, Raid Achievements, Raid Advertiser, Group Management.")

    -- Update content height
    content:SetHeight(math.abs(y) + 80)

    return root
end

-- ============================================================
-- MODULE REGISTRATION
-- ============================================================
Inspector_Shell_RegisterModule({
    key      = "settings",
    label    = "Settings",
    icon     = "Interface\\Icons\\INV_Misc_Gear_01",
    onCreate = function(parent) return Inspector_Settings_Build(parent) end,
    onShow   = function()
        -- Sync all checkboxes from DB on show
        for _, k in ipairs({"autoOpen","showIlvl","showPvPGlow","locked","showMinimap",
                             "reportGS","reportIlvl","reportSpec","reportPvP",
                             "reportEnchants","reportGems","reportDetails","reportGroup"}) do
            local cb = _G["InspectorSetCB_"..k] or _G["InspectorRepSet_"..k]
            if cb then cb:SetChecked(InspectorDB[k] == true and 1 or nil) end
        end
    end,
    onHide   = function() end,
})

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
        dbTable    = InspectorDB, dbKey = "autoOpen",
        labelWidth = 360,
    })

    local minimapCB = Inspector_UI_MakeCheckBox(panel, {
        name       = "InspectorBlizzOpt_showMinimap",
        label      = "Show Minimap button",
        x          = 16, y = -138,
        dbTable    = InspectorDB, dbKey = "showMinimap",
        labelWidth = 360,
        onChanged  = function(_, v)
            if Inspector_ToggleMinimapButton then Inspector_ToggleMinimapButton(v) end
        end,
    })

    panel.refresh = function()
        if InspectorDB then
            if autoOpenCB then autoOpenCB:SetChecked(InspectorDB.autoOpen == true and 1 or nil) end
            if minimapCB then minimapCB:SetChecked(InspectorDB.showMinimap ~= false and 1 or nil) end
        end
    end

    InterfaceOptions_AddCategory(panel)
end

if InterfaceOptions_AddCategory then
    Inspector_RegisterBlizzardInterfaceOptions()
end
