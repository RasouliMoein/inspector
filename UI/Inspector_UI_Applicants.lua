-------------------------------------------------------------------------------
--                       Inspector_UI_Applicants.lua                         --
-- UI Module: Applicant Whisper Queue for WoW 3.3.5a (Interface: 30300).     --
-- Displays incoming recruitment whispers with 1-click Inspect, Invite,      --
-- Whisper, and Dismiss actions in seamless sync with the Inspector theme.   --
-------------------------------------------------------------------------------

local C  = Inspector_UI.C
local UC = Inspector_UI.UC

local moduleRoot = nil
local filterMode = "ALL" -- "ALL", "NEW", "INVITED"
local rows = {}

local function SafeDisplayMessage(message)
    if type(message) ~= "string" then return "" end
    return message:gsub("|[cC]%x%x%x%x%x%x%x%x", "")
        :gsub("|[rR]", "")
        :gsub("|H.-|h(.-)|h", "%1")
        :gsub("|[tT].-|[tT]", "")
        :gsub("|[aA].-|[aA]", "")
        :gsub("|", "")
end

-- ============================================================
-- TIME FORMATTER HELPER
-- ============================================================
local function FormatElapsed(t)
    if not t then return "" end
    local diff = math.max(0, math.floor(GetTime() - t))
    if diff < 60 then
        return string.format("%ds ago", diff)
    elseif diff < 3600 then
        return string.format("%dm ago", math.floor(diff / 60))
    else
        return string.format("%dh ago", math.floor(diff / 3600))
    end
end

-- ============================================================
-- CLASS ICON COORDINATES
-- ============================================================
local CLASS_COORDS = {
    ["WARRIOR"]     = { 0.00, 0.25, 0.00, 0.25 },
    ["MAGE"]        = { 0.25, 0.50, 0.00, 0.25 },
    ["ROGUE"]       = { 0.50, 0.75, 0.00, 0.25 },
    ["DRUID"]       = { 0.75, 1.00, 0.00, 0.25 },
    ["HUNTER"]      = { 0.00, 0.25, 0.25, 0.50 },
    ["SHAMAN"]      = { 0.25, 0.50, 0.25, 0.50 },
    ["PRIEST"]      = { 0.50, 0.75, 0.25, 0.50 },
    ["WARLOCK"]     = { 0.75, 1.00, 0.25, 0.50 },
    ["PALADIN"]     = { 0.00, 0.25, 0.50, 0.75 },
    ["DEATHKNIGHT"] = { 0.25, 0.50, 0.50, 0.75 },
}

-- ============================================================
-- UI REFRESH FUNCTION
-- ============================================================
function Inspector_Applicants_RefreshUI()
    if not (moduleRoot and moduleRoot:IsShown()) then return end

    local qConf = InspectorDB and InspectorDB.queue
    local isListening = (qConf and qConf.enabled ~= false)

    -- Update Header Controls
    if moduleRoot.statusBadgeFS then
        if isListening then
            moduleRoot.statusBadgeFS:SetText(Inspector_UI_PositiveStr("[Listening]"))
        else
            moduleRoot.statusBadgeFS:SetText(Inspector_UI_MutedStr("[Paused]"))
        end
    end

    if moduleRoot.btnToggleListen then
        moduleRoot.btnToggleListen:SetText(isListening and "Pause Listening" or "Resume Listening")
    end

    -- Filter applicants
    local rawQueue = InspectorApplicantQueue or {}
    local filtered = {}
    local pendingCount = 0
    local invitedCount = 0

    for _, app in ipairs(rawQueue) do
        if app.status == "NEW" then pendingCount = pendingCount + 1 end
        if app.status == "INVITED" or app.status == "JOINED" then invitedCount = invitedCount + 1 end

        local keep = true
        if filterMode == "NEW" and app.status ~= "NEW" then keep = false end
        if filterMode == "INVITED" and (app.status ~= "INVITED" and app.status ~= "JOINED") then keep = false end

        if keep then
            table.insert(filtered, app)
        end
    end

    -- Update counts in Header
    if moduleRoot.countFS then
        moduleRoot.countFS:SetText(string.format("%d applicants  /  %s  /  %s", #rawQueue,
            Inspector_UI_AccentStr(pendingCount .. " pending"), Inspector_UI_PurpleStr(invitedCount .. " invited")))
    end
    if moduleRoot.btnClearAll then
        if #rawQueue > 0 then moduleRoot.btnClearAll:Enable() else moduleRoot.btnClearAll:Disable() end
    end

    -- Update Filter Tab buttons
    if moduleRoot.btnFilterAll then
        moduleRoot.btnFilterAll:SetText(string.format("All (%d)", #rawQueue))
        moduleRoot.btnFilterAll:SetSelected(filterMode == "ALL")
    end
    if moduleRoot.btnFilterNew then
        moduleRoot.btnFilterNew:SetText(string.format("Pending (%d)", pendingCount))
        moduleRoot.btnFilterNew:SetSelected(filterMode == "NEW")
    end
    if moduleRoot.btnFilterInvited then
        moduleRoot.btnFilterInvited:SetText(string.format("Invited (%d)", invitedCount))
        moduleRoot.btnFilterInvited:SetSelected(filterMode == "INVITED")
    end

    -- Empty state vs Populated list
    if #filtered == 0 then
        if moduleRoot.emptyFrame then moduleRoot.emptyFrame:Show() end
        if moduleRoot.scrollFrame then moduleRoot.scrollFrame:Hide() end
        if moduleRoot.emptyTitle then
            moduleRoot.emptyTitle:SetText(#rawQueue > 0 and "No applicants in this view" or "Your next raid starts with a whisper")
            moduleRoot.emptyDesc:SetText(#rawQueue > 0
                and "Try All to see the rest of your queue, or wait for an applicant who matches this filter."
                or "Recruitment whispers appear here with role detection and quick controls to inspect, invite, and reply.")
        end
    else
        if moduleRoot.emptyFrame then moduleRoot.emptyFrame:Hide() end
        if moduleRoot.scrollFrame then moduleRoot.scrollFrame:Show() end
    end

    local ROW_H = 64
    local content = moduleRoot.content
    if not content then return end

    local totalH = #filtered * (ROW_H + 4)
    content:SetHeight(math.max(totalH + 20, 360))

    -- Render Rows
    for idx = 1, math.max(#filtered, #rows) do
        local app = filtered[idx]
        local row = rows[idx]

        if app then
            if not row then
                row = CreateFrame("Frame", "InspectorAppRow_" .. idx, content)
                row:SetHeight(ROW_H)

                row.bg = row:CreateTexture(nil, "BACKGROUND")
                row.bg:SetAllPoints()

                -- Class Icon Frame
                local icon = row:CreateTexture(nil, "ARTWORK")
                icon:SetSize(28, 28)
                icon:SetPoint("LEFT", row, "LEFT", 10, 0)
                row.classIcon = icon

                -- Top Line: Player Name
                local nameFS = Inspector_UI_MakeText(row, nil, "OVERLAY", "GameFontHighlight")
                nameFS:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 2)
                nameFS:SetJustifyH("LEFT")
                nameFS:SetWidth(120)
                nameFS:SetWordWrap(false)
                row.nameFS = nameFS

                -- Top Line: Tags / Specs / Role
                local tagsFS = Inspector_UI_MakeText(row, nil, "OVERLAY", "GameFontNormalSmall")
                tagsFS:SetPoint("LEFT", nameFS, "RIGHT", 8, 0)
                tagsFS:SetJustifyH("LEFT")
                tagsFS:SetWidth(200)
                tagsFS:SetWordWrap(false)
                row.tagsFS = tagsFS

                -- Top Line: Time
                local timeFS = Inspector_UI_MakeText(row, nil, "OVERLAY", "GameFontNormalSmall")
                timeFS:SetPoint("LEFT", tagsFS, "RIGHT", 8, 0)
                timeFS:SetTextColor(UC(C.TEXT_MUTED))
                timeFS:SetWidth(60)
                timeFS:SetWordWrap(false)
                row.timeFS = timeFS

                -- Action Buttons (Right to Left)
                local btnDismiss = Inspector_UI_MakeButton(row, {
                    name = "InspectorAppBtnDismiss_" .. idx, text = "Hide",
                    w = 40, h = 26,
                    tooltip = { "Dismiss", "Removes this applicant from the queue." },
                })
                btnDismiss:SetPoint("RIGHT", row, "RIGHT", -10, 0)
                row.btnDismiss = btnDismiss

                local btnWhisper = Inspector_UI_MakeButton(row, {
                    name = "InspectorAppBtnWhisper_" .. idx, text = "Whisper",
                    w = 62, h = 26,
                    tooltip = { "Whisper Applicant", "Opens chat to reply to this applicant." },
                })
                btnWhisper:SetPoint("RIGHT", btnDismiss, "LEFT", -4, 0)
                row.btnWhisper = btnWhisper

                local btnInvite = Inspector_UI_MakeButton(row, {
                    name = "InspectorAppBtnInvite_" .. idx, text = "Invite", variant = "primary",
                    w = 56, h = 26,
                    tooltip = { "Invite Applicant", "Sends party/raid invitation." },
                })
                btnInvite:SetPoint("RIGHT", btnWhisper, "LEFT", -4, 0)
                row.btnInvite = btnInvite

                local btnInspect = Inspector_UI_MakeButton(row, {
                    name = "InspectorAppBtnInspect_" .. idx, text = "Inspect",
                    w = 62, h = 26,
                    tooltip = { "Inspect Applicant", "Attempts to target and inspect gear.", "Opens Player Inspector tab." },
                })
                btnInspect:SetPoint("RIGHT", btnInvite, "LEFT", -4, 0)
                row.btnInspect = btnInspect

                -- Status Pill / Badge (Vertically Centered With Action Buttons)
                local statusFS = Inspector_UI_MakeText(row, nil, "OVERLAY", "GameFontNormalSmall")
                statusFS:SetPoint("RIGHT", btnInspect, "LEFT", -12, 0)
                statusFS:SetJustifyH("RIGHT")
                row.statusFS = statusFS

                -- Bottom Line: Whisper Message
                local msgFS = Inspector_UI_MakeText(row, nil, "OVERLAY", "GameFontHighlightSmall")
                msgFS:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 10, 4)
                msgFS:SetPoint("RIGHT", statusFS, "LEFT", -10, 0)
                msgFS:SetJustifyH("LEFT")
                msgFS:SetWordWrap(false)
                msgFS:SetTextColor(UC(C.TEXT_SEC))
                row.msgFS = msgFS

                rows[idx] = row
            end

            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(idx - 1) * (ROW_H + 4))
            row:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, -(idx - 1) * (ROW_H + 4))
            row:Show()

            -- Styling background
            if idx % 2 == 0 then
                row.bg:SetTexture(C.BG_ROW_ALT.r, C.BG_ROW_ALT.g, C.BG_ROW_ALT.b, 0.45)
            else
                row.bg:SetTexture(C.BG_DEEP.r, C.BG_DEEP.g, C.BG_DEEP.b, 0.35)
            end

            -- Class icon & Class Color
            local cColor = app.class and Inspector_ClassColors and Inspector_ClassColors[app.class]
            if not cColor then cColor = { r = 0.9, g = 0.9, b = 0.9 } end

            if app.class and CLASS_COORDS[app.class] then
                row.classIcon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
                row.classIcon:SetTexCoord(unpack(CLASS_COORDS[app.class]))
                row.classIcon:Show()
            else
                row.classIcon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
                row.classIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end

            -- Name
            row.nameFS:SetText(app.name or "Unknown")
            row.nameFS:SetTextColor(cColor.r, cColor.g, cColor.b, 1.0)

            -- Tags (Spec, OffSpec, Role, Claimed GS, Achievement, Repeat Count)
            local tagParts = {}
            if app.spec then
                table.insert(tagParts, string.format("|cff00e5ff[%s]|r", app.spec))
            end
            if app.offSpec then
                table.insert(tagParts, string.format("|cff94a3b8(OS: %s)|r", app.offSpec))
            end
            if app.role then
                table.insert(tagParts, string.format("|cff9690a3[|r%s|cff9690a3]|r", Inspector_UI_AccentStr(app.role)))
            end
            if app.claimedGS then
                table.insert(tagParts, string.format("|cfff4c05f~%d GS|r", app.claimedGS))
            end
            if app.achievement then
                local achTitle = string.match(app.achievement, "%[(.-)%]") or "Achievement"
                table.insert(tagParts, string.format("|cfff4d35e[%s]|r", achTitle))
            end
            if app.repeatCount and app.repeatCount > 1 then
                table.insert(tagParts, string.format("|cff888888(%dx)|r", app.repeatCount))
            end
            row.tagsFS:SetText(table.concat(tagParts, " "))

            -- Time
            row.timeFS:SetText(FormatElapsed(app.time))

            -- Message text
            row.msgFS:SetText(SafeDisplayMessage(app.rawMsg))

            -- Tooltip with full whisper and linked achievement on row hover
            row:EnableMouse(true)
            row:SetScript("OnEnter", function(self)
                if app.achievement or (app.rawMsg and app.rawMsg ~= "") then
                    GameTooltip:SetOwner(self, "ANCHOR_TOP")
                    GameTooltip:ClearLines()
                    if app.achievement then
                        GameTooltip:SetHyperlink(app.achievement)
                        GameTooltip:AddLine(" ")
                        GameTooltip:AddLine("|cff888888Whisper: |r" .. SafeDisplayMessage(app.rawMsg), 0.9, 0.9, 0.9, true)
                    else
                        GameTooltip:AddLine(app.name or "Applicant", 1, 0.82, 0)
                        GameTooltip:AddLine(SafeDisplayMessage(app.rawMsg), 1, 1, 1, true)
                    end
                    GameTooltip:Show()
                end
            end)
            row:SetScript("OnLeave", function() GameTooltip:Hide() end)

            -- Status Badge
            if app.status == "JOINED" then
                row.statusFS:SetText("|cff70d09e[JOINED]|r")
            elseif app.status == "INVITED" then
                row.statusFS:SetText(Inspector_UI_PositiveStr("[INVITED]"))
            elseif app.status == "INSPECTED" then
                row.statusFS:SetText(Inspector_UI_WarningStr("[INSPECTED]"))
            elseif app.status == "INSPECTING" then
                row.statusFS:SetText(Inspector_UI_AccentStr("[INSPECTING]"))
            elseif app.status == "DECLINED" then
                row.statusFS:SetText(Inspector_UI_MutedStr("[DECLINED]"))
            else
                row.statusFS:SetText(Inspector_UI_AccentStr("[NEW]"))
            end

            -- Click Scripts
            row.btnInspect:SetScript("OnClick", function()
                Inspector_Applicants_Inspect(app.name)
            end)

            row.btnInvite:SetScript("OnClick", function()
                Inspector_Applicants_Invite(app.name)
            end)

            row.btnWhisper:SetScript("OnClick", function()
                Inspector_Applicants_Whisper(app.name)
            end)

            row.btnDismiss:SetScript("OnClick", function()
                Inspector_Applicants_Remove(app.id)
            end)

        elseif row then
            row:Hide()
        end
    end
end

-- ============================================================
-- BUILD APPLICANTS UI MODULE
-- ============================================================
function Inspector_Applicants_Build(parent)
    if moduleRoot then return moduleRoot end

    local root = CreateFrame("Frame", "InspectorApplicantsModuleRoot", parent)
    root:SetAllPoints(parent)
    moduleRoot = root

    -- ========================================================
    -- TOP HEADER CARD (Queue Controls & Status)
    -- ========================================================
    local headerCard = Inspector_UI_MakeCard(root, {
        name = "InspectorAppHeaderCard",
        x = 10, y = -8, w = 855, h = 70,
        skinPanel = true,
    })

    Inspector_UI_MakeSectionHeader(headerCard, {
        label = "Applicant queue",
        x = 12, y = -13,
    })

    -- Row 1: Action Buttons & Status (Right)
    local btnClearAll = Inspector_UI_MakeButton(headerCard, {
        name = "InspectorAppBtnClear", text = "Clear All",
        w = 75, h = 26,
        tooltip = { "Clear Queue", "Removes all applicants from the current list." },
        onClick = function()
            Inspector_Applicants_Clear()
        end,
    })
    btnClearAll:SetPoint("TOPRIGHT", headerCard, "TOPRIGHT", -12, -8)
    root.btnClearAll = btnClearAll

    local btnToggleListen = Inspector_UI_MakeButton(headerCard, {
        name = "InspectorAppBtnToggle", text = "Pause Listening",
        w = 118, h = 26,
        tooltip = { "Toggle Whisper Capture", "Enables or pauses listening for incoming recruitment whispers." },
        onClick = function()
            if not InspectorDB.queue then InspectorDB.queue = {} end
            InspectorDB.queue.enabled = not (InspectorDB.queue.enabled ~= false)
            Inspector_Applicants_RefreshUI()
        end,
    })
    btnToggleListen:SetPoint("RIGHT", btnClearAll, "LEFT", -6, 0)
    root.btnToggleListen = btnToggleListen

    local statusBadgeFS = Inspector_UI_MakeText(headerCard, nil, "OVERLAY", "GameFontHighlightSmall")
    statusBadgeFS:SetPoint("RIGHT", btnToggleListen, "LEFT", -12, 0)
    root.statusBadgeFS = statusBadgeFS

    -- Row 2: Subtitle (Left) & Counts (Right)
    local subFS = Inspector_UI_MakeText(headerCard, nil, "OVERLAY", "GameFontHighlightSmall")
    subFS:SetPoint("TOPLEFT", headerCard, "TOPLEFT", 14, -46)
    subFS:SetTextColor(UC(C.TEXT_SEC))
    subFS:SetWidth(470)
    subFS:SetWordWrap(false)
    subFS:SetJustifyH("LEFT")
    subFS:SetText("Capture is limited to recent recruitment broadcasts by default.")

    local countFS = Inspector_UI_MakeText(headerCard, nil, "OVERLAY", "GameFontHighlightSmall")
    countFS:SetPoint("BOTTOMRIGHT", headerCard, "BOTTOMRIGHT", -14, 10)
    countFS:SetJustifyH("RIGHT")
    countFS:SetTextColor(UC(C.TEXT_MUTED))
    root.countFS = countFS

    -- ========================================================
    -- FILTER TABS ROW
    -- ========================================================
    local filterBar = CreateFrame("Frame", nil, root)
    filterBar:SetPoint("TOPLEFT", headerCard, "BOTTOMLEFT", 0, -6)
    filterBar:SetPoint("TOPRIGHT", headerCard, "BOTTOMRIGHT", 0, -6)
    filterBar:SetHeight(36)

    local btnFilterAll = Inspector_UI_MakeButton(filterBar, {
        name = "InspectorAppFilterAll", text = "All (0)",
        w = 75, h = 22,
        onClick = function() filterMode = "ALL"; Inspector_Applicants_RefreshUI() end,
    })
    btnFilterAll:SetPoint("LEFT", filterBar, "LEFT", 10, 0)
    root.btnFilterAll = btnFilterAll

    local btnFilterNew = Inspector_UI_MakeButton(filterBar, {
        name = "InspectorAppFilterNew", text = "Pending (0)",
        w = 95, h = 22,
        onClick = function() filterMode = "NEW"; Inspector_Applicants_RefreshUI() end,
    })
    btnFilterNew:SetPoint("LEFT", btnFilterAll, "RIGHT", 6, 0)
    root.btnFilterNew = btnFilterNew

    local btnFilterInvited = Inspector_UI_MakeButton(filterBar, {
        name = "InspectorAppFilterInvited", text = "Invited (0)",
        w = 90, h = 22,
        onClick = function() filterMode = "INVITED"; Inspector_Applicants_RefreshUI() end,
    })
    btnFilterInvited:SetPoint("LEFT", btnFilterNew, "RIGHT", 6, 0)
    root.btnFilterInvited = btnFilterInvited

    -- Checkboxes on right side of Filter Bar (Anchored from LEFT to guarantee visibility)
    local chkOnlyAd = Inspector_UI_MakeCheckBox(filterBar, {
        name = "InspectorAppChkOnlyAd", label = "Only Around Recent Ads",
        checked = (InspectorDB and InspectorDB.queue and InspectorDB.queue.onlyWhenAd == true),
        onChanged = function(self, val)
            if not InspectorDB.queue then InspectorDB.queue = {} end
            InspectorDB.queue.onlyWhenAd = val
        end,
    })
    chkOnlyAd:SetPoint("LEFT", filterBar, "LEFT", 510, 0)

    local chkSound = Inspector_UI_MakeCheckBox(filterBar, {
        name = "InspectorAppChkSound", label = "Sound Alert",
        checked = (InspectorDB and InspectorDB.queue and InspectorDB.queue.soundAlert ~= false),
        onChanged = function(self, val)
            if not InspectorDB.queue then InspectorDB.queue = {} end
            InspectorDB.queue.soundAlert = val
        end,
    })
    chkSound:SetPoint("LEFT", chkOnlyAd, "RIGHT", 185, 0)

    -- ========================================================
    -- MAIN QUEUE CONTAINER CARD
    -- ========================================================
    local listCard = Inspector_UI_MakeCard(root, {
        name = "InspectorAppListCard",
        x = 10, y = -124, w = 855, h = Inspector_UI.CONTENT_H - 134,
        skinPanel = true,
    })

    -- Empty State (shown when list is empty)
    local emptyFrame = CreateFrame("Frame", nil, listCard)
    emptyFrame:SetAllPoints(listCard)

    local emptyIcon = emptyFrame:CreateTexture(nil, "ARTWORK")
    emptyIcon:SetSize(48, 48)
    emptyIcon:SetPoint("CENTER", emptyFrame, "CENTER", 0, 38)
    emptyIcon:SetTexture("Interface\\Icons\\INV_Misc_GroupNeedMore")
    emptyIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    emptyIcon:SetVertexColor(UC(C.PURPLE))

    local emptyTitle = Inspector_UI_MakeText(emptyFrame, nil, "OVERLAY", "GameFontHighlightLarge")
    emptyTitle:SetPoint("TOP", emptyIcon, "BOTTOM", 0, -12)
    emptyTitle:SetTextColor(UC(C.TEXT_SEC))
    emptyTitle:SetText("Your next raid starts with a whisper")
    root.emptyTitle = emptyTitle

    local emptyDesc = Inspector_UI_MakeText(emptyFrame, nil, "OVERLAY", "GameFontNormalSmall")
    emptyDesc:SetPoint("TOP", emptyTitle, "BOTTOM", 0, -6)
    emptyDesc:SetWidth(460)
    emptyDesc:SetTextColor(UC(C.TEXT_MUTED))
    emptyDesc:SetText("When players whisper you to join (e.g. '6.1k boomie inv'), they will appear here automatically with role detection and 1-click Inspect, Invite, and Whisper controls.")
    root.emptyDesc = emptyDesc

    local emptyHint = Inspector_UI_MakeText(emptyFrame, nil, "OVERLAY", "GameFontHighlightSmall")
    emptyHint:SetPoint("TOP", emptyDesc, "BOTTOM", 0, -10)
    emptyHint:SetTextColor(UC(C.ACCENT))
    emptyHint:SetText("Tip: Run the Raid Advertiser or advertise in /global to start receiving applicants.")
    root.emptyFrame = emptyFrame

    -- Scrollable List
    local sf, content = Inspector_UI_MakeScrollFrame(listCard, {
        name = "InspectorAppScrollFrame",
        x = 6, y = -6, x2 = -6, y2 = 6,
        w = 843, contentH = 430,
    })
    root.scrollFrame = sf
    root.content     = content

    root:SetScript("OnShow", function()
        Inspector_Applicants_RefreshUI()
    end)

    return root
end

-- ============================================================
-- REGISTER WITH SHELL
-- ============================================================
Inspector_Shell_RegisterModule({
    key      = "applicants",
    label    = "Applicant Queue",
    icon     = "Interface\\Icons\\INV_Misc_GroupNeedMore",
    onCreate = function(parent) return Inspector_Applicants_Build(parent) end,
    onShow   = function()
        if Inspector_Applicants_RefreshUI then Inspector_Applicants_RefreshUI() end
    end,
    onHide   = function() end,
})
