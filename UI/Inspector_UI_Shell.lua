-------------------------------------------------------------------------------
--                       Inspector_UI_Shell.lua                              --
-- Main window, labelled navigation sidebar, title bar, and status footer. --
-- minimap button. Modules self-register via Inspector_Shell_RegisterModule. --
-- WoW 3.3.5a (Interface: 30300).                                           --
-------------------------------------------------------------------------------

local C  = Inspector_UI.C
local UC = Inspector_UI.UC

local SHELL_W  = Inspector_UI.SHELL_W or 920
local SHELL_H  = Inspector_UI.SHELL_H or 580
local TITLE_H  = Inspector_UI.TITLE_H or 26
local NAV_W    = Inspector_UI.NAV_W or 44
local PAD      = Inspector_UI.PADDING or 12
local FOOTER_H = Inspector_UI.FOOTER_H or 28

local registeredModules = {}
local moduleFrames      = {}
local navButtons        = {}
local activeKey         = nil

-- ============================================================
-- MODULE REGISTRATION  (called by each module file at load)
-- ============================================================
function Inspector_Shell_RegisterModule(def)
    -- def: { key, label, icon, onCreate(parent), onShow(), onHide() }
    table.insert(registeredModules, def)
end

-- ============================================================
-- ACTIVATE MODULE
-- ============================================================
local function ActivateModule(key)
    if activeKey == key then return end

    -- Deactivate current
    if activeKey then
        if moduleFrames[activeKey] then moduleFrames[activeKey]:Hide() end
        for _, d in ipairs(registeredModules) do
            if d.key == activeKey and d.onHide then d.onHide() end
        end
    end

    -- Update nav visuals
    for _, nb in ipairs(navButtons) do
        if nb.moduleKey == key then
            nb.icon:SetVertexColor(UC(C.ACCENT))
            nb.accentBar:Show()
            nb.label:SetTextColor(UC(C.TEXT_PRIMARY))
            nb:SetBackdropColor(UC(C.BG_SELECTED))
        else
            nb.icon:SetVertexColor(UC(C.TEXT_SEC))
            nb.accentBar:Hide()
            nb.label:SetTextColor(UC(C.TEXT_SEC))
            nb:SetBackdropColor(UC(C.BG_CARD))
        end
    end

    activeKey = key

    -- Find definition
    local def = nil
    for _, d in ipairs(registeredModules) do
        if d.key == key then def = d; break end
    end
    if not def then return end
    if InspectorFrame and InspectorFrame.pageFS then InspectorFrame.pageFS:SetText(def.label) end

    -- Create frame on first use
    if not moduleFrames[key] then
        if not (InspectorFrame and InspectorFrame.contentArea) then return end
        local ca = InspectorFrame.contentArea
        local ok, mf = pcall(def.onCreate, ca)
        if ok and mf then
            mf:SetAllPoints(ca)
            mf:Hide()
            moduleFrames[key] = mf
        else
            DEFAULT_CHAT_FRAME:AddMessage("|cfff67887[Inspector] Error building module " .. tostring(key) .. ": " .. tostring(mf) .. "|r")
            activeKey = nil
            return
        end
    end

    if moduleFrames[key] then moduleFrames[key]:Show() end
    if def.onShow then def.onShow() end
end

function Inspector_Shell_ActivateModule(key)
    if not InspectorFrame then
        if Inspector_CreateFrame then Inspector_CreateFrame() end
    end
    if InspectorFrame and not InspectorFrame:IsShown() then
        InspectorFrame:Show()
    end
    ActivateModule(key)
end

-- ============================================================
-- LEGACY CATEGORY / TAB COMPATIBILITY
-- (Inspector_Core.lua calls these)
-- ============================================================
function Inspector_SetCategory(cat)
    if     cat == "INSPECT"    then ActivateModule("inspector")
    elseif cat == "ADVERTISER" then ActivateModule("advertiser")
    elseif cat == "APPLICANTS" then ActivateModule("applicants")
    elseif cat == "SETTINGS"   then ActivateModule("settings")
    end
end

local legacyTabMap = {
    [1] = "inspector",
    [2] = "inspector",
    [3] = "inspector",
    [4] = "advertiser",
    [5] = "settings",
    [6] = "applicants",
    ["inspector"]  = "inspector",
    ["advertiser"] = "advertiser",
    ["applicants"] = "applicants",
    ["settings"]   = "settings",
}
function Inspector_SelectTab(tabId)
    ActivateModule(legacyTabMap[tabId] or "inspector")
    if SelectInspectorSubTab then
        if tabId == 1 then SelectInspectorSubTab(1)
        elseif tabId == 2 then SelectInspectorSubTab(2)
        elseif tabId == 3 then SelectInspectorSubTab(3)
        end
    end
end

-- ============================================================
-- BADGE HELPER
-- ============================================================
function Inspector_Shell_SetNavBadge(key, count)
    for _, nb in ipairs(navButtons) do
        if nb.moduleKey == key and nb.badge then
            local n = tonumber(count) or 0
            if n > 0 then
                nb.badge:SetText(n > 99 and "99+" or tostring(n))
                nb.badge:Show()
            else
                nb.badge:Hide()
            end
            break
        end
    end
end

-- ============================================================
-- BUILD NAV RAIL BUTTONS
-- Called inside Inspector_CreateFrame after frame is ready.
-- ============================================================
local function BuildNavRail(f)
    local rail    = f.navRail
    local iconSz  = 20
    local btnH    = 44
    local startY  = -42

    local caption = Inspector_UI_MakeText(rail, nil, "OVERLAY", "GameFontNormalSmall")
    caption:SetPoint("TOPLEFT", rail, "TOPLEFT", 16, -17)
    caption:SetTextColor(UC(C.TEXT_MUTED))
    caption:SetText("WORKSPACE")

    for idx, def in ipairs(registeredModules) do
        local btnFrame = CreateFrame("Button", "InspectorNavBtn_"..def.key, rail)
        btnFrame:SetSize(NAV_W - 16, btnH)
        btnFrame:SetPoint("TOPLEFT", rail, "TOPLEFT", 8, startY - (idx - 1) * (btnH + 6))
        Inspector_UI.ApplyBackdrop(btnFrame, C.BG_CARD, C.BG_CARD)
        btnFrame.moduleKey = def.key

        -- Icon
        local icon = btnFrame:CreateTexture(nil, "ARTWORK")
        icon:SetSize(iconSz, iconSz)
        icon:SetPoint("LEFT", btnFrame, "LEFT", 12, 0)
        icon:SetTexture(def.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        icon:SetVertexColor(UC(C.TEXT_MUTED))
        btnFrame.icon = icon

        local label = Inspector_UI_MakeText(btnFrame, nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", icon, "RIGHT", 9, 0)
        label:SetWidth(NAV_W - 66)
        label:SetJustifyH("LEFT")
        label:SetWordWrap(false)
        local shortLabels = { inspector = "Inspect", advertiser = "Recruitment", applicants = "Applicants", settings = "Settings" }
        label:SetText(shortLabels[def.key] or def.label)
        label:SetTextColor(UC(C.TEXT_SEC))
        btnFrame.label = label

        -- 2px left accent bar (shown when active)
        local accentBar = rail:CreateTexture(nil, "OVERLAY")
        accentBar:SetTexture(UC(C.ACCENT))
        accentBar:SetSize(3, btnH - 14)
        accentBar:SetPoint("LEFT", btnFrame, "LEFT", 0, 0)
        accentBar:Hide()
        btnFrame.accentBar = accentBar

        -- Highlight texture
        local hl = btnFrame:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture(C.PURPLE.r, C.PURPLE.g, C.PURPLE.b, 0.10)

        -- Notification count badge (e.g. for applicant queue)
        local badge = Inspector_UI_MakeText(btnFrame, nil, "OVERLAY", "GameFontHighlightSmall")
        badge:SetPoint("TOPRIGHT", btnFrame, "TOPRIGHT", -4, -3)
        badge:SetTextColor(UC(C.ACCENT))
        badge:Hide()
        btnFrame.badge = badge

        btnFrame:SetScript("OnEnter", function(self)
            if self.moduleKey ~= activeKey then
                self.icon:SetVertexColor(UC(C.PURPLE))
                self.label:SetTextColor(UC(C.TEXT_PRIMARY))
            end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(def.label, UC(C.TEXT_PRIMARY))
            GameTooltip:Show()
        end)
        btnFrame:SetScript("OnLeave", function(self)
            if self.moduleKey ~= activeKey then
                self.icon:SetVertexColor(UC(C.TEXT_SEC))
                self.label:SetTextColor(UC(C.TEXT_SEC))
            end
            GameTooltip:Hide()
        end)
        btnFrame:SetScript("OnClick", function(self)
            ActivateModule(self.moduleKey)
        end)

        table.insert(navButtons, btnFrame)
    end

    local hint = Inspector_UI_MakeText(rail, nil, "OVERLAY", "GameFontNormalSmall")
    hint:SetPoint("BOTTOMLEFT", rail, "BOTTOMLEFT", 16, 18)
    hint:SetWidth(NAV_W - 28)
    hint:SetJustifyH("LEFT")
    hint:SetTextColor(UC(C.TEXT_MUTED))
    hint:SetText("WOTLK 3.3.5a\n\n/ins to toggle")
end

-- ============================================================
-- CREATE MAIN FRAME
-- ============================================================
function Inspector_CreateFrame()
    if InspectorFrame then return end

    local f = CreateFrame("Frame", "InspectorFrame", UIParent)
    f:SetSize(SHELL_W, SHELL_H)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetUserPlaced(false)
    f:EnableMouse(true)
    tinsert(UISpecialFrames, "InspectorFrame")

    if InspectorDB.x and InspectorDB.y then
        f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", InspectorDB.x, InspectorDB.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end

    -- Main backdrop
    f:SetBackdrop({
        bgFile   = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = true, tileSize = 8, edgeSize = 1,
        insets = { left = 0, right = 0, top = 0, bottom = 0 },
    })
    f:SetBackdropColor(UC(C.BG_DEEP))
    f:SetBackdropBorderColor(UC(C.BORDER_BASE))
    f.inspectorStyled = true
    Inspector_UI_Skin(f, "panel")

    f:SetScript("OnShow", function(self)
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        if width and height and width > 0 and height > 0 then
            self:SetScale(math.min(1, (width - 24) / SHELL_W, (height - 24) / SHELL_H))
        end
        PlaySound("igCharacterInfoOpen")
    end)
    f:SetScript("OnHide", function() PlaySound("igCharacterInfoClose") end)

    -- --- Title Bar --------------------------------------------
    local titleBar = CreateFrame("Frame", nil, f)
    titleBar:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    titleBar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
    titleBar:SetHeight(TITLE_H)
    titleBar:EnableMouse(true)

    local titleBG = titleBar:CreateTexture(nil, "BACKGROUND")
    titleBG:SetAllPoints()
    titleBG:SetTexture(UC(C.BG_CARD))

    local titleSep = titleBar:CreateTexture(nil, "ARTWORK")
    titleSep:SetTexture(UC(C.BORDER_BASE))
    titleSep:SetHeight(1)
    titleSep:SetPoint("BOTTOMLEFT",  titleBar, "BOTTOMLEFT",  0, 0)
    titleSep:SetPoint("BOTTOMRIGHT", titleBar, "BOTTOMRIGHT", 0, 0)

    local suiteIcon = titleBar:CreateTexture(nil, "ARTWORK")
    suiteIcon:SetSize(24, 24)
    suiteIcon:SetPoint("LEFT", titleBar, "LEFT", 16, 0)
    suiteIcon:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_02")
    suiteIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    suiteIcon:SetVertexColor(UC(C.ACCENT))

    local titleFS = Inspector_UI_MakeText(titleBar, nil, "OVERLAY", "GameFontNormal")
    titleFS:SetPoint("LEFT", suiteIcon, "RIGHT", 10, 0)
    titleFS:SetText(Inspector_UI_AccentStr("INSPECTOR"))
    f.titleFS = titleFS

    local pageFS = Inspector_UI_MakeText(titleBar, nil, "OVERLAY", "GameFontHighlight")
    pageFS:SetPoint("LEFT", titleBar, "LEFT", NAV_W + PAD + 10, 0)
    pageFS:SetTextColor(UC(C.TEXT_PRIMARY))
    f.pageFS = pageFS

    local versionFS = Inspector_UI_MakeText(titleBar, nil, "OVERLAY", "GameFontNormalSmall")
    versionFS:SetPoint("RIGHT", titleBar, "RIGHT", -76, 0)
    versionFS:SetTextColor(UC(C.PURPLE))
    versionFS:SetText("SUITE / " .. (Inspector_Version or "1.1.1"))

    local footer = CreateFrame("Frame", nil, f)
    footer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", NAV_W + 1, 0)
    footer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    footer:SetHeight(FOOTER_H)
    Inspector_UI.ApplyBackdrop(footer, C.BG_CARD, C.BG_CARD)
    local statusFS = Inspector_UI_MakeText(footer, nil, "OVERLAY", "GameFontNormalSmall")
    statusFS:SetPoint("LEFT", footer, "LEFT", PAD + 10, 0)
    statusFS:SetPoint("RIGHT", footer, "RIGHT", -PAD, 0)
    statusFS:SetJustifyH("LEFT")
    statusFS:SetWordWrap(false)
    statusFS:SetTextColor(UC(C.TEXT_MUTED))
    statusFS:SetText("Ready. Select a player to start an inspection.")
    f.statusFS = statusFS

    titleBar:SetScript("OnMouseDown", function(self, btn)
        if btn == "LeftButton" and not InspectorDB.locked then f:StartMoving() end
    end)
    titleBar:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        InspectorDB.x = f:GetLeft()
        InspectorDB.y = f:GetBottom()
    end)

    -- Close button
    local closeBtn = Inspector_UI_MakeButton(f, { name = "InspectorCloseButton", text = "Close", w = 48, h = 28,
        tooltip = "Close Inspector (Escape)", onClick = function() f:Hide() end })
    closeBtn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -10)
    closeBtn:SetFrameLevel(f:GetFrameLevel() + 30)
    closeBtn:SetHitRectInsets(0, 0, 0, 0)
    closeBtn:EnableMouse(true)
    closeBtn:RegisterForClicks("LeftButtonUp")
    closeBtn:SetScript("OnClick", function() f:Hide() end)
    f.closeBtn = closeBtn
    Inspector_UI_Skin(closeBtn, "closebutton")

    -- --- Nav Rail ----------------------------------------------
    local navRail = CreateFrame("Frame", "InspectorNavRail", f)
    navRail:SetPoint("TOPLEFT",    f, "TOPLEFT",    0, -TITLE_H)
    navRail:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
    navRail:SetWidth(NAV_W)

    local navBG = navRail:CreateTexture(nil, "BACKGROUND")
    navBG:SetAllPoints()
    navBG:SetTexture(UC(C.BG_CARD))

    local navSep = navRail:CreateTexture(nil, "ARTWORK")
    navSep:SetTexture(UC(C.BORDER_BASE))
    navSep:SetWidth(1)
    navSep:SetPoint("TOPRIGHT",    navRail, "TOPRIGHT",    0, 0)
    navSep:SetPoint("BOTTOMRIGHT", navRail, "BOTTOMRIGHT", 0, 0)

    f.navRail = navRail

    -- --- Content Area -----------------------------------------
    local CONTENT_W = SHELL_W - NAV_W - 1 - PAD * 2
    local CONTENT_H = SHELL_H - TITLE_H - FOOTER_H - PAD * 2
    local contentArea = CreateFrame("Frame", "InspectorContentArea", f)
    contentArea:SetSize(CONTENT_W, CONTENT_H)
    contentArea:SetPoint("TOPLEFT",     f, "TOPLEFT",     NAV_W + 1 + PAD, -TITLE_H - PAD)
    contentArea:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, FOOTER_H + PAD)
    f.contentArea = contentArea

    InspectorFrame = f

    -- --- Build nav rail buttons from all registered modules ---
    BuildNavRail(f)

    -- Activate first registered module
    if #registeredModules > 0 then
        ActivateModule(registeredModules[1].key)
    end

    Inspector_CreateMinimapButton()

    f:Hide()
end

-- ============================================================
-- STATUS TEXT (called by Inspector_Core)
-- ============================================================
function Inspector_SetStatus(msg)
    if InspectorFrame and InspectorFrame.statusFS then
        InspectorFrame.statusFS:SetText(msg or "")
    end
end

-- ============================================================
-- BUTTON ENABLE/DISABLE (called by Inspector_Core)
-- ============================================================
function Inspector_EnableButton(enabled)
    if Inspector_Inspector_EnableButton then Inspector_Inspector_EnableButton(enabled) end
end

-- ============================================================
-- MINIMAP BUTTON
-- ============================================================
local minimapButton = nil

function Inspector_UpdateMinimapPosition()
    if not minimapButton then return end
    local angle  = math.rad(InspectorDB and InspectorDB.minimapAngle or 215)
    local radius = 80
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER",
        math.cos(angle) * radius, math.sin(angle) * radius)
end

function Inspector_ToggleMinimapButton(show)
    if not minimapButton then
        if show then Inspector_CreateMinimapButton() end
        return
    end
    if show then minimapButton:Show() else minimapButton:Hide() end
end

function Inspector_CreateMinimapButton()
    if minimapButton then return minimapButton end

    local btn = CreateFrame("Button", "InspectorMinimapBtn", Minimap)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:SetSize(31, 31)
    btn:EnableMouse(true)
    btn:SetMovable(true)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")

    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
    icon:SetTexture("Interface\\Icons\\INV_Misc_Spyglass_02")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetVertexColor(UC(C.ACCENT))
    btn.icon = icon

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", btn, "TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetVertexColor(UC(C.PURPLE))

    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetSize(24, 24)
    hl:SetPoint("CENTER", btn, "CENTER", 0, 0)
    hl:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    hl:SetBlendMode("ADD")

    local function OnDragUpdate()
        local mx, my   = Minimap:GetCenter()
        local cx, cy   = GetCursorPosition()
        local scale    = Minimap:GetEffectiveScale()
        cx, cy = cx / scale, cy / scale
        local deg = math.deg(math.atan2(cy - my, cx - mx))
        if deg < 0 then deg = deg + 360 end
        if InspectorDB then InspectorDB.minimapAngle = deg end
        Inspector_UpdateMinimapPosition()
    end

    btn:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", OnDragUpdate) end)
    btn:SetScript("OnDragStop",  function(self) self:SetScript("OnUpdate", nil) end)

    btn:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            if not InspectorFrame then Inspector_CreateFrame() end
            if InspectorFrame then InspectorFrame:Show(); ActivateModule("advertiser") end
        elseif IsShiftKeyDown() then
            local unit = (UnitExists("target") and UnitIsPlayer("target")) and "target" or "player"
            if not InspectorFrame then Inspector_CreateFrame() end
            if InspectorFrame then
                InspectorFrame:Show()
                Inspector_SelectTab(1)
            end
            if Inspector_TryInspect then Inspector_TryInspect(unit) end
        else
            if not InspectorFrame then Inspector_CreateFrame() end
            if InspectorFrame then
                if InspectorFrame:IsShown() then InspectorFrame:Hide()
                else InspectorFrame:Show() end
            end
        end
    end)

    btn:SetScript("OnEnter", function()
        GameTooltip:SetOwner(btn, "ANCHOR_LEFT")
        GameTooltip:ClearLines()
        GameTooltip:AddLine(Inspector_UI_AccentStr("[Inspector Suite]") .. " " .. Inspector_UI_MutedStr(Inspector_Version or "v1.0"))
        GameTooltip:AddLine("Raid Master Toolkit", UC(C.TEXT_SEC))
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("|cffffffffLeft-Click:|r Toggle window",          0.9, 0.9, 0.9)
        GameTooltip:AddLine("|cffffffffShift-Click:|r Inspect current target", 0.9, 0.9, 0.9)
        GameTooltip:AddLine("|cffffffffRight-Click:|r Open Raid Advertiser",   0.9, 0.9, 0.9)
        GameTooltip:AddLine(Inspector_UI_MutedStr("Drag to move icon."),        0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    minimapButton = btn
    Inspector_UpdateMinimapPosition()
    if InspectorDB and InspectorDB.showMinimap == false then btn:Hide() else btn:Show() end
    return btn
end
