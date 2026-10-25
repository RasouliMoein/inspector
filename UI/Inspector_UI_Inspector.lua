-------------------------------------------------------------------------------
--                    Inspector_UI_Inspector.lua                              --
-- Player Inspector module - Horizontal Widescreen Dashboard Layout:          --
--   Tab 1: Full Equipment & Audit Table (Read everything horizontally)       --
--   Tab 2: Visual Paperdoll View (3D character model + spacious slots)       --
--   Tab 3: Character raid achievements and critical raid milestones.        --
--   Tab 4: Report & Whisper Dispatcher (Custom report generator + send)      --
-- Designed for zero overlapping, clear typography, and ElvUI compatibility.  --
-- WoW 3.3.5a (Interface: 30300).                                           --
-------------------------------------------------------------------------------

local C  = Inspector_UI.C
local UC = Inspector_UI.UC

local currentData    = nil
local currentSubTab  = 1
local tableRows      = {}
local paperdollSlots = {}
local moduleRoot     = nil
local subTabs        = {}
local subTabBtns     = {}

function Inspector_GetCurrentData()
    return currentData
end

-- ============================================================
-- HELPERS
-- ============================================================
local function SafeSend(msg, chatType, target)
    if not msg or msg == "" then return false, "empty" end
    return pcall(SendChatMessage, msg, chatType, nil, target)
end

local function GsColor(gs)
    if gs >= 6200 then return C.ACCENT
    elseif gs >= 5400 then return C.POSITIVE
    elseif gs >= 4500 then return C.WARNING
    else return C.DANGER end
end

-- ============================================================
-- RAID GROUP HELPERS
-- ============================================================
function Inspector_GetRaidGroupInfo(targetName)
    if not targetName or targetName == "" then return nil, nil, nil, nil end
    local numRaid = GetNumRaidMembers()
    if numRaid > 0 then
        local tIdx, tSub = nil, nil
        local gc = {0,0,0,0,0,0,0,0}
        for i = 1, numRaid do
            local name, _, sub = GetRaidRosterInfo(i)
            if sub and sub >= 1 and sub <= 8 then gc[sub] = gc[sub] + 1 end
            if name == targetName then tIdx = i; tSub = sub end
        end
        if tIdx then return "Raid", tSub, tIdx, gc
        else return "NotInRaid", nil, nil, gc end
    end
    local numParty = GetNumPartyMembers()
    if numParty > 0 then
        if targetName == UnitName("player") then return "Party", 1, nil, nil end
        for i = 1, numParty do
            if UnitName("party"..i) == targetName then return "Party", 1, nil, nil end
        end
    end
    return "Solo", nil, nil, nil
end

function Inspector_MovePlayerToRaidGroup(newGroup)
    if type(newGroup) ~= "number" or newGroup < 1 or newGroup > 8 or newGroup ~= math.floor(newGroup) then
        Inspector_SetStatus(Inspector_UI_DangerStr("Raid group must be between 1 and 8.")); return
    end
    if not currentData or not currentData.playerName then
        Inspector_SetStatus(Inspector_UI_DangerStr("No player inspected.")); return
    end
    local name = currentData.playerName
    local gType, curSub, raidIdx = Inspector_GetRaidGroupInfo(name)
    if gType ~= "Raid" or not raidIdx then
        DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Inspector]|r "..name.." is not in your raid."); return
    end
    if not (IsRaidLeader() or IsRaidOfficer()) then
        DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Inspector]|r Requires Raid Leader or Assistant."); return
    end
    if InCombatLockdown() then
        DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Inspector]|r Cannot move during combat."); return
    end
    if curSub == newGroup then
        DEFAULT_CHAT_FRAME:AddMessage(string.format(
            "|cfff4d35e[Inspector]|r %s is already in Group %d.", name, newGroup)); return
    end
    SetRaidSubgroup(raidIdx, newGroup)
    DEFAULT_CHAT_FRAME:AddMessage(string.format(
        "|cfff4d35e[Inspector]|r Moved |cfff4d35e%s|r: Group %d -> Group %d.",
        name, curSub or 0, newGroup))
    if currentData then Inspector_UpdateDisplay(currentData) end
end

-- ============================================================
-- REPORT / REJECT SYSTEM
-- ============================================================
function Inspector_GetReportString(data, opts)
    if not data or not data.playerName then return "" end
    local o = opts or InspectorDB or {}
    local parts = { data.playerName }
    if o.reportGroup then
        local gt, sub = Inspector_GetRaidGroupInfo(data.playerName)
        if gt == "Raid" and sub then table.insert(parts, "Raid Group: "..sub) end
    end
    if o.reportGS ~= false and data.gs and data.gs > 0 then
        table.insert(parts, "GS: "..data.gs) end
    if o.reportIlvl ~= false and data.avgIlvl and data.avgIlvl > 0 then
        table.insert(parts, string.format("iLvl: %.1f", data.avgIlvl)) end
    if o.reportSpec ~= false and data.talentSpec and data.talentSpec ~= "" then
        table.insert(parts, "Spec: "..data.talentSpec) end
    if o.reportEnchants ~= false then
        local me = data.missingEnchants or 0
        if me > 0 then
            if o.reportDetails ~= false and data.missingEnchantSlots and #data.missingEnchantSlots > 0 then
                table.insert(parts, string.format("Missing Ench: %d (%s)", me, table.concat(data.missingEnchantSlots, ", ")))
            else table.insert(parts, "Missing Ench: "..me) end
        else table.insert(parts, "Enchants: OK") end
    end
    if o.reportGems ~= false then
        local mg = data.missingGems or 0
        if mg > 0 then
            if o.reportDetails ~= false and data.missingGemSlots and #data.missingGemSlots > 0 then
                table.insert(parts, string.format("Empty Sockets: %d (%s)", mg, table.concat(data.missingGemSlots, ", ")))
            else table.insert(parts, "Empty Sockets: "..mg) end
        else table.insert(parts, "Gems: OK") end
    end
    if o.reportPvP ~= false and (data.pvpCount or 0) > 0 then
        table.insert(parts, string.format("PvP: %d item%s", data.pvpCount, data.pvpCount == 1 and "" or "s")) end
    return table.concat(parts, " - ")
end

function Inspector_GetRejectString(data)
    if not data or not data.playerName then return "" end
    local o = InspectorDB or {}
    local issues = {}
    local pv = data.pvpCount or 0
    if o.reportPvP ~= false and pv > 0 then
        table.insert(issues, string.format("%d PvP item%s equipped (%d Resil)", pv, pv == 1 and "" or "s", data.totalResil or 0))
    end
    local me = data.missingEnchants or 0
    if o.reportEnchants ~= false and me > 0 then
        if o.reportDetails ~= false and data.missingEnchantSlots and #data.missingEnchantSlots > 0 then
            table.insert(issues, string.format("Missing Enchants (%d): %s", me, table.concat(data.missingEnchantSlots, ", ")))
        else table.insert(issues, "Missing "..me.." Enchants") end
    end
    local mg = data.missingGems or 0
    if o.reportGems ~= false and mg > 0 then
        if o.reportDetails ~= false and data.missingGemSlots and #data.missingGemSlots > 0 then
            table.insert(issues, string.format("Empty Sockets (%d): %s", mg, table.concat(data.missingGemSlots, ", ")))
        else table.insert(issues, mg.." Empty Sockets") end
    end
    local issueStr = #issues > 0 and (" Reason: "..table.concat(issues, "; ")..".") or " GearScore requirements not met."
    local gsStr = (o.reportGS ~= false and data.gs and data.gs > 0) and " (GS: "..data.gs..")" or ""
    return "Declined for group"..gsStr.."."..issueStr
end

function Inspector_SendReport(channel, customText)
    if not currentData or not currentData.playerName then
        DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Inspector]|r No inspection data to report."); return
    end
    local text = customText or Inspector_GetReportString(currentData)
    if not text or text == "" then return end
    local name = currentData.playerName
    local dest = channel or "WHISPER"
    if dest == "WHISPER" then
        if name == UnitName("player") then
            DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Report Preview]:|r "..text); return
        end
        local ok, err = SafeSend(text, "WHISPER", name)
        if ok then DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Inspector]|r Whispered to |cfff4d35e"..name.."|r.")
        else DEFAULT_CHAT_FRAME:AddMessage("|cfff67887[Inspector] Whisper failed: "..tostring(err).."|r") end
    elseif dest == "GROUP" or dest == "PARTY" or dest == "RAID" then
        local chan = GetNumRaidMembers() > 0 and "RAID" or (GetNumPartyMembers() > 0 and "PARTY" or "SAY")
        local ok, err = SafeSend(text, chan)
        if ok then DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Inspector]|r Posted to |cfff4d35e"..chan.."|r.")
        else DEFAULT_CHAT_FRAME:AddMessage("|cfff67887[Inspector] Post failed: "..tostring(err).."|r") end
    else
        local ok, err = SafeSend(text, dest)
        if not ok then DEFAULT_CHAT_FRAME:AddMessage("|cfff67887[Inspector] Send failed: "..tostring(err).."|r") end
    end
end

function Inspector_RejectPlayer(kickFromGroup, inspectedData)
    local data = inspectedData or currentData
    if not data or not data.playerName then
        Inspector_SetStatus(Inspector_UI_DangerStr("No player inspected.")); return
    end
    local name = data.playerName

    if kickFromGroup then
        if name == UnitName("player") then
            DEFAULT_CHAT_FRAME:AddMessage("|cffff3322[Inspector]|r You cannot remove yourself with this action.")
            return
        end
        local groupType = Inspector_GetRaidGroupInfo(name)
        local canRemove = (groupType == "Raid" and (IsRaidLeader() or IsRaidOfficer()))
            or (groupType == "Party" and IsPartyLeader and IsPartyLeader())
        if not canRemove then
            DEFAULT_CHAT_FRAME:AddMessage("|cffff3322[Inspector]|r You need group leader or assistant permission, and the player must be in your group.")
            return
        end
        if InCombatLockdown() then
            DEFAULT_CHAT_FRAME:AddMessage("|cffff3322[Inspector]|r Cannot remove a player during combat.")
            return
        end
    end

    local msg = Inspector_GetRejectString(data)
    if name ~= UnitName("player") then
        local ok, err = SafeSend(msg, "WHISPER", name)
        if ok then DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Inspector]|r Whispered rejection to |cfff4d35e"..name.."|r.")
        else DEFAULT_CHAT_FRAME:AddMessage("|cfff67887[Inspector] Whisper failed: "..tostring(err).."|r") end
    end
    if kickFromGroup then
        UninviteUnit(name)
        local gc = (GetNumRaidMembers() > 0 and "RAID") or (GetNumPartyMembers() > 0 and "PARTY") or nil
        if gc then
            local gsPart = (InspectorDB and InspectorDB.reportGS ~= false and data.gs and data.gs > 0)
                and " (GS: "..data.gs..")" or ""
            SafeSend("Declined & removed "..name.." from group"..gsPart..".", gc)
        end
        DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Inspector]|r Declined and uninvited |cfff4d35e"..name.."|r.")
    end
end

StaticPopupDialogs["INSPECTOR_CONFIRM_REJECT_KICK"] = {
    text = "|cfff4d35e[Inspector]|r Reject and uninvite |cfff4d35e%s|r?\n\n|cffff7755%s|r",
    button1 = "Reject & Kick", button2 = "Cancel",
    OnAccept = function(self) Inspector_RejectPlayer(true, self.data) end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}

-- ============================================================
-- BUTTON ENABLE/DISABLE
-- ============================================================
function Inspector_Inspector_EnableButton(enabled)
    if not moduleRoot then return end
    for _, key in ipairs({ "btnTarget", "btnSelf", "btnRefresh", "btnReport", "btnReject", "btnRejectKick" }) do
        local btn = moduleRoot[key]
        if btn then
            local available = enabled and (key == "btnTarget" or key == "btnSelf" or currentData ~= nil)
            if currentData and currentData.isPartial and (key == "btnReport" or key == "btnReject" or key == "btnRejectKick") then
                available = false
            end
            if available then btn:Enable(); btn:SetAlpha(1)
            else btn:Disable(); btn:SetAlpha(0.65) end
        end
    end
    local achievements = subTabs[3]
    if achievements and achievements.refresh then
        local snapshot = currentData and currentData.achievements
        if enabled and currentData and Inspector_IsSelectedInspectGUID(currentData.guid)
            and not (snapshot and snapshot.state == "loading") then
            achievements.refresh:Enable()
        else achievements.refresh:Disable() end
    end
end

-- ============================================================
-- SUB-TAB SWITCHER
-- ============================================================
local function SelectSubTab(id)
    currentSubTab = id
    for i, tf in ipairs(subTabs) do
        if tf then
            if i == id then tf:Show() else tf:Hide() end
        end
    end
    for i, btn in ipairs(subTabBtns) do
        if i == id then
            btn.accentBar:Show()
            btn.label:SetTextColor(UC(C.TEXT_PRIMARY))
            btn:SetBackdropColor(UC(C.BG_SELECTED))
            Inspector_UI_SetBorder(btn, UC(C.PURPLE))
        else
            btn.accentBar:Hide()
            btn.label:SetTextColor(UC(C.TEXT_MUTED))
            btn:SetBackdropColor(UC(C.BG_CARD))
            Inspector_UI_SetBorder(btn, UC(C.BORDER_BASE))
        end
    end
    if id == 4 and subTabs[4] and subTabs[4].previewBox and currentData then
        if subTabs[4].previewBox.SetScrollText then
            subTabs[4].previewBox:SetScrollText(Inspector_GetReportString(currentData))
        else
            subTabs[4].previewBox:SetText(Inspector_GetReportString(currentData))
            subTabs[4].previewBox:SetCursorPosition(0)
        end
    end
end

function SelectInspectorSubTab(id)
    SelectSubTab(id)
end

function Inspector_OpenReportDialog()
    if not currentData or not currentData.playerName then
        Inspector_SetStatus(Inspector_UI_DangerStr("No player inspected.")); return
    end
    SelectSubTab(4)
    if subTabs[4] and subTabs[4].previewBox then
        if subTabs[4].previewBox.SetScrollText then
            subTabs[4].previewBox:SetScrollText(Inspector_GetReportString(currentData))
        else
            subTabs[4].previewBox:SetText(Inspector_GetReportString(currentData))
            subTabs[4].previewBox:SetCursorPosition(0)
        end
    end
end

-- ============================================================
-- BUILD TAB 1: FULL EQUIPMENT & AUDIT TABLE (Wide Horizontal)
-- ============================================================
local function BuildTableTab(parent)
    local t1 = CreateFrame("Frame", "InspectorTab_Table", parent)
    t1:SetAllPoints(parent)

    -- Top Alert & Audit Summary Banner (h = 28)
    local alertBox = Inspector_UI_MakeCard(t1, { x = 0, y = 0, w = 855, h = 40, accentLeft = true })
    alertBox.accentLine:Show()

    local alertTitle = Inspector_UI_MakeText(alertBox, nil, "OVERLAY", "GameFontHighlightSmall")
    alertTitle:SetPoint("TOPLEFT", alertBox, "TOPLEFT", 12, -7)
    alertTitle:SetWidth(831); alertTitle:SetJustifyH("LEFT"); alertTitle:SetWordWrap(false)
    alertTitle:SetText(Inspector_UI_PurpleStr("Your next inspection starts here"))
    t1.alertTitle = alertTitle

    local alertSub = Inspector_UI_MakeText(alertBox, nil, "OVERLAY", "GameFontNormalSmall")
    alertSub:SetPoint("BOTTOMLEFT", alertBox, "BOTTOMLEFT", 12, 7)
    alertSub:SetWidth(831); alertSub:SetJustifyH("LEFT"); alertSub:SetWordWrap(false)
    alertSub:SetTextColor(UC(C.TEXT_SEC))
    alertSub:SetText("Select a player, then click Inspect Target. Gems and enchants update automatically.")
    t1.alertSub = alertSub
    t1.alertBox = alertBox

    -- Table Column Headers (y = -34, h = 18)
    local colHdrY = -50
    local cols = {
        { label = "SLOT",          w = 72,  x = 10 },
        { label = "EQUIPPED ITEM", w = 220, x = 84 },
        { label = "ILVL",          w = 42,  x = 312 },
        { label = "GS",            w = 42,  x = 358 },
        { label = "ENCHANTMENT",   w = 190, x = 408 },
        { label = "GEMS & SOCKETS",w = 140, x = 608 },
        { label = "STATUS",        w = 64,  x = 756 },
    }
    for _, col in ipairs(cols) do
        local fs = Inspector_UI_MakeText(t1, nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", t1, "TOPLEFT", col.x, colHdrY)
        fs:SetWidth(col.w); fs:SetJustifyH("LEFT")
        fs:SetTextColor(UC(C.TEXT_MUTED))
        fs:SetText(col.label)
    end
    Inspector_UI_MakeDivider(t1, { x = 0, y = colHdrY - 14, rightPad = 0 })

    -- Scrollable table content (17 slots)
    local sf, content = Inspector_UI_MakeScrollFrame(t1, {
        name = "InspectorFullTableScroll",
        x = 0, y = colHdrY - 20, w = 855, h = 320, contentH = 17 * 27 + 8,
    })
    t1.scrollFrame = sf

    for idx, slotId in ipairs(Inspector_GSSlotIds) do
        local rowY = -(idx - 1) * 27
        local rFrame = CreateFrame("Button", "InspectorRow_"..slotId, content)
        rFrame:SetHeight(26)
        rFrame:SetPoint("TOPLEFT", content, "TOPLEFT", 0, rowY)
        rFrame:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, rowY)

        local rowBG = rFrame:CreateTexture(nil, "BACKGROUND")
        rowBG:SetAllPoints()
        rowBG:SetTexture(UC(idx % 2 == 0 and C.BG_ROW_ALT or C.BG_DEEP))
        rowBG:SetAlpha(0.65)

        local hl = rFrame:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetTexture(C.PURPLE.r, C.PURPLE.g, C.PURPLE.b, 0.12)

        local row = { frame = rFrame, bg = rowBG }

        -- Slot Name
        local slotFS = Inspector_UI_MakeText(rFrame, nil, "OVERLAY", "GameFontNormalSmall")
        slotFS:SetPoint("LEFT", rFrame, "LEFT", cols[1].x, 0)
        slotFS:SetWidth(cols[1].w); slotFS:SetJustifyH("LEFT")
        slotFS:SetTextColor(UC(C.TEXT_SEC))
        row.slotFS = slotFS

        -- Item Icon
        local itemBtn = CreateFrame("Button", nil, rFrame)
        itemBtn:SetSize(18, 18)
        itemBtn:SetPoint("LEFT", rFrame, "LEFT", cols[2].x, 0)
        local itemIcon = itemBtn:CreateTexture(nil, "ARTWORK")
        itemIcon:SetAllPoints()
        itemIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.itemIcon = itemIcon
        row.itemBtn  = itemBtn

        -- Item Name
        local itemFS = Inspector_UI_MakeText(rFrame, nil, "OVERLAY", "GameFontHighlightSmall")
        itemFS:SetPoint("LEFT", itemBtn, "RIGHT", 5, 0)
        itemFS:SetWidth(cols[2].w - 24)
        itemFS:SetJustifyH("LEFT"); itemFS:SetWordWrap(false)
        itemFS:SetTextColor(UC(C.TEXT_MUTED))
        row.itemFS = itemFS

        local function ShowRowTooltip(self)
            if self.link then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink(self.link)
            end
        end
        local function HideRowTooltip() GameTooltip:Hide() end
        local function OnRowClick(self)
            if self.link and IsShiftKeyDown() and ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then
                ChatEdit_InsertLink(self.link)
            end
        end

        rFrame:SetScript("OnEnter", function() ShowRowTooltip(itemBtn) end)
        rFrame:SetScript("OnLeave", HideRowTooltip)
        rFrame:SetScript("OnClick", function() OnRowClick(itemBtn) end)
        itemBtn:SetScript("OnEnter", ShowRowTooltip)
        itemBtn:SetScript("OnLeave", HideRowTooltip)
        itemBtn:SetScript("OnClick", OnRowClick)

        -- iLvl
        local ilvlFS = Inspector_UI_MakeText(rFrame, nil, "OVERLAY", "GameFontHighlightSmall")
        ilvlFS:SetPoint("LEFT", rFrame, "LEFT", cols[3].x, 0)
        ilvlFS:SetWidth(cols[3].w); ilvlFS:SetJustifyH("LEFT")
        ilvlFS:SetTextColor(UC(C.TEXT_PRIMARY))
        row.ilvlFS = ilvlFS

        -- GS
        local gsFS = Inspector_UI_MakeText(rFrame, nil, "OVERLAY", "GameFontHighlightSmall")
        gsFS:SetPoint("LEFT", rFrame, "LEFT", cols[4].x, 0)
        gsFS:SetWidth(cols[4].w); gsFS:SetJustifyH("LEFT")
        gsFS:SetTextColor(UC(C.TEXT_SEC))
        row.gsFS = gsFS

        -- Enchant
        local enchFS = Inspector_UI_MakeText(rFrame, nil, "OVERLAY", "GameFontHighlightSmall")
        enchFS:SetPoint("LEFT", rFrame, "LEFT", cols[5].x, 0)
        enchFS:SetWidth(cols[5].w); enchFS:SetJustifyH("LEFT"); enchFS:SetWordWrap(false)
        enchFS:SetTextColor(UC(C.TEXT_SEC))
        row.enchFS = enchFS

        -- Gems
        local gemFS = Inspector_UI_MakeText(rFrame, nil, "OVERLAY", "GameFontHighlightSmall")
        gemFS:SetPoint("LEFT", rFrame, "LEFT", cols[6].x, 0)
        gemFS:SetWidth(cols[6].w); gemFS:SetJustifyH("LEFT"); gemFS:SetWordWrap(false)
        gemFS:SetTextColor(UC(C.TEXT_SEC))
        row.gemFS = gemFS

        -- Status
        local statusFS = Inspector_UI_MakeText(rFrame, nil, "OVERLAY", "GameFontNormalSmall")
        statusFS:SetPoint("LEFT", rFrame, "LEFT", cols[7].x, 0)
        statusFS:SetWidth(cols[7].w); statusFS:SetJustifyH("LEFT")
        statusFS:SetTextColor(UC(C.TEXT_MUTED))
        row.statusFS = statusFS

        tableRows[slotId] = row
    end

    return t1
end

-- ============================================================
-- BUILD TAB 2: VISUAL PAPERDOLL (3D Model + Spacious Slots)
-- ============================================================
local function BuildPaperdollTab(parent)
    local t2 = CreateFrame("Frame", "InspectorTab_Paperdoll", parent)
    t2:SetAllPoints(parent)
    t2:Hide()

    local COL_W = 250
    local ROW_H = 38
    local ICON  = 32

    local function MakeSlotButton(sd, parentCard, x, y)
        local btn = CreateFrame("Button", "InspectorPDSlot_"..sd.id, parentCard)
        btn:SetSize(COL_W, ROW_H)
        btn:SetPoint("TOPLEFT", parentCard, "TOPLEFT", x, y)
        btn:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            tile = true, tileSize = 8, edgeSize = 1,
            insets = { left = 0, right = 0, top = 0, bottom = 0 }
        })
        btn:SetBackdropColor(UC(C.BG_DEEP))
        btn:SetBackdropBorderColor(UC(C.BORDER_BASE))
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetSize(ICON, ICON)
        icon:SetPoint("LEFT", btn, "LEFT", 3, 0)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        btn.icon = icon

        local ilvlFS = Inspector_UI_MakeText(btn, nil, "OVERLAY", "GameFontHighlightSmall")
        ilvlFS:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1)
        ilvlFS:SetTextColor(UC(C.ACCENT))
        btn.ilvlFS = ilvlFS

        local pvpFS = Inspector_UI_MakeText(btn, nil, "OVERLAY", "GameFontNormalSmall")
        pvpFS:SetPoint("TOPLEFT", icon, "TOPLEFT", 1, -1)
        pvpFS:SetTextColor(1, 0.2, 0.2, 1)
        pvpFS:SetText("P")
        pvpFS:Hide()
        btn.pvpFS = pvpFS

        local nameLabel = Inspector_UI_MakeText(btn, nil, "OVERLAY", "GameFontHighlightSmall")
        nameLabel:SetPoint("TOPLEFT", icon, "TOPRIGHT", 6, -2)
        nameLabel:SetWidth(COL_W - ICON - 14)
        nameLabel:SetJustifyH("LEFT"); nameLabel:SetWordWrap(false)
        nameLabel:SetTextColor(UC(C.TEXT_MUTED))
        nameLabel:SetText(sd.name)
        btn.nameLabel = nameLabel

        local subLabel = Inspector_UI_MakeText(btn, nil, "OVERLAY", "GameFontNormalSmall")
        subLabel:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 6, 2)
        subLabel:SetWidth(COL_W - ICON - 14)
        subLabel:SetJustifyH("LEFT"); subLabel:SetWordWrap(false)
        subLabel:SetTextColor(UC(C.TEXT_SEC))
        btn.subLabel = subLabel

        btn:SetScript("OnEnter", function(self)
            Inspector_UI_SetBorder(self, UC(C.ACCENT_DIM))
            if self.itemLink then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink(self.itemLink)
            end
        end)
        btn:SetScript("OnLeave", function(self)
            if self.curBorderColor then
                Inspector_UI_SetBorder(self, unpack(self.curBorderColor))
            else
                Inspector_UI_SetBorder(self, UC(C.BORDER_BASE))
            end
            GameTooltip:Hide()
        end)
        btn:SetScript("OnClick", function(self, button)
            if self.itemLink and IsShiftKeyDown() and button == "LeftButton" then
                if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then
                    ChatEdit_InsertLink(self.itemLink)
                end
            end
        end)

        return btn
    end

    -- Left Column (8 slots: Head to Wrist)
    for row, sd in ipairs(Inspector_SlotLayout.left) do
        local y = -((row - 1) * (ROW_H + 4))
        paperdollSlots[sd.id] = MakeSlotButton(sd, t2, 0, y)
    end

    -- Right Column (8 slots: Hands to Trinket 2)
    for row, sd in ipairs(Inspector_SlotLayout.right) do
        local y = -((row - 1) * (ROW_H + 4))
        paperdollSlots[sd.id] = MakeSlotButton(sd, t2, 605, y)
    end

    -- Center Area: 3D Character Model Frame
    local modelCard = Inspector_UI_MakeCard(t2, {
        name = "InspectorPaperdollModelCard",
        x = 260, y = 0, w = 335, h = 286,
    })
    local model3D = CreateFrame("DressUpModel", "Inspector3DPlayerModel", modelCard)
    model3D:SetAllPoints(modelCard)
    model3D:EnableMouse(true)
    model3D:SetRotation(0)
    model3D:SetScript("OnMouseDown", function(self, btn)
        if btn == "LeftButton" then
            self.isRotating = true
            self.prevX = GetCursorPosition()
        end
    end)
    model3D:SetScript("OnMouseUp", function(self, btn)
        if btn == "LeftButton" then self.isRotating = false end
    end)
    model3D:SetScript("OnUpdate", function(self)
        if self.isRotating then
            local curX = GetCursorPosition()
            local diff = (curX - (self.prevX or curX)) * 0.015
            self:SetFacing(self:GetFacing() + diff)
            self.prevX = curX
        end
    end)
    t2.model3D = model3D

    -- Weapons Row (Centered under 3D Model: Main Hand, Off Hand, Ranged)
    local WPN_W = 108
    local wpnY  = -294
    for idx, sd in ipairs(Inspector_SlotLayout.bottom) do
        local x = 260 + (idx - 1) * (WPN_W + 6)
        local btn = CreateFrame("Button", "InspectorPDSlot_"..sd.id, t2)
        btn:SetSize(WPN_W, ROW_H)
        btn:SetPoint("TOPLEFT", t2, "TOPLEFT", x, wpnY)
        btn:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            tile = true, tileSize = 8, edgeSize = 1,
            insets = { left = 0, right = 0, top = 0, bottom = 0 }
        })
        btn:SetBackdropColor(UC(C.BG_DEEP))
        btn:SetBackdropBorderColor(UC(C.BORDER_BASE))
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetSize(ICON, ICON)
        icon:SetPoint("LEFT", btn, "LEFT", 3, 0)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        btn.icon = icon

        local ilvlFS = Inspector_UI_MakeText(btn, nil, "OVERLAY", "GameFontHighlightSmall")
        ilvlFS:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -1, 1)
        ilvlFS:SetTextColor(UC(C.ACCENT))
        btn.ilvlFS = ilvlFS

        local pvpFS = Inspector_UI_MakeText(btn, nil, "OVERLAY", "GameFontNormalSmall")
        pvpFS:SetPoint("TOPLEFT", icon, "TOPLEFT", 1, -1)
        pvpFS:SetTextColor(1, 0.2, 0.2, 1)
        pvpFS:SetText("P")
        pvpFS:Hide()
        btn.pvpFS = pvpFS

        local nameLabel = Inspector_UI_MakeText(btn, nil, "OVERLAY", "GameFontHighlightSmall")
        nameLabel:SetPoint("TOPLEFT", icon, "TOPRIGHT", 5, -2)
        nameLabel:SetWidth(WPN_W - ICON - 10)
        nameLabel:SetJustifyH("LEFT"); nameLabel:SetWordWrap(false)
        nameLabel:SetTextColor(UC(C.TEXT_MUTED))
        nameLabel:SetText(sd.name)
        btn.nameLabel = nameLabel

        local subLabel = Inspector_UI_MakeText(btn, nil, "OVERLAY", "GameFontNormalSmall")
        subLabel:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 5, 2)
        subLabel:SetWidth(WPN_W - ICON - 10)
        subLabel:SetJustifyH("LEFT"); subLabel:SetWordWrap(false)
        subLabel:SetTextColor(UC(C.TEXT_SEC))
        btn.subLabel = subLabel

        btn:SetScript("OnEnter", function(self)
            Inspector_UI_SetBorder(self, UC(C.ACCENT_DIM))
            if self.itemLink then
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetHyperlink(self.itemLink)
            end
        end)
        btn:SetScript("OnLeave", function(self)
            if self.curBorderColor then
                Inspector_UI_SetBorder(self, unpack(self.curBorderColor))
            else
                Inspector_UI_SetBorder(self, UC(C.BORDER_BASE))
            end
            GameTooltip:Hide()
        end)
        btn:SetScript("OnClick", function(self, button)
            if self.itemLink and IsShiftKeyDown() and button == "LeftButton" then
                if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then
                    ChatEdit_InsertLink(self.itemLink)
                end
            end
        end)

        paperdollSlots[sd.id] = btn
    end

    return t2
end

-- ============================================================
-- BUILD TAB 3: RAID ACHIEVEMENTS
-- ============================================================
local achievementFilter = "CRITICAL"
local achievementRows = {}

local function AchievementDate(item)
    if not item or not item.completed or not item.month or not item.day or not item.year then return "" end
    local month, day, year = tonumber(item.month), tonumber(item.day), tonumber(item.year)
    if not month or not day or not year or month < 1 or month > 12 or day < 1 or day > 31 then return "" end
    year = year < 100 and year + 2000 or year
    return string.format("%04d-%02d-%02d", year, month, day)
end

local function AchievementStatus(snapshot, item)
    if not snapshot then return "Not checked", C.TEXT_MUTED end
    if snapshot.state == "loading" then return "Loading...", C.PURPLE end
    if snapshot.state ~= "ready" or not item or not item.known then return "Unavailable", C.WARNING end
    if item.completed then return "Earned", C.POSITIVE end
    return "Not earned", C.TEXT_MUTED
end

local function BuildAchievementsTab(parent)
    local tab = CreateFrame("Frame", "InspectorTab_Achievements", parent)
    tab:SetAllPoints(parent)
    tab:Hide()
    local header = Inspector_UI_MakeCard(tab, { name = "InspectorAchievementHeader", x = 0, y = 0, w = 855, h = 58 })
    tab.titleFS = Inspector_UI_MakeText(header, nil, "OVERLAY", "GameFontNormal")
    tab.titleFS:SetPoint("TOPLEFT", header, "TOPLEFT", 12, -9)
    tab.titleFS:SetTextColor(UC(C.ACCENT))
    tab.titleFS:SetText("Critical raid experience")
    tab.stateFS = Inspector_UI_MakeText(header, nil, "OVERLAY", "GameFontHighlightSmall")
    tab.stateFS:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 12, 10)
    tab.stateFS:SetWidth(648)
    tab.stateFS:SetJustifyH("LEFT")
    tab.stateFS:SetWordWrap(false)
    tab.stateFS:SetTextColor(UC(C.TEXT_SEC))
    tab.stateFS:SetText("Inspect a player to check their raid achievements.")
    tab.refresh = Inspector_UI_MakeButton(header, {
        name = "InspectorRefreshAchievements", text = "Refresh achievements", variant = "primary", w = 164, h = 28,
        tooltip = { "Refresh raid achievements", "Checks the inspected character again, without refreshing their gear." },
        onClick = function()
            if type(Inspector_Achievements_Request) ~= "function" then
                tab.stateFS:SetText("Achievement support has not loaded. Use /reload to load the updated addon.")
                tab.stateFS:SetTextColor(UC(C.WARNING))
                return
            end
            if not currentData or not Inspector_IsSelectedInspectGUID(currentData.guid) then
                tab.stateFS:SetText("Inspect the player first, then refresh their achievements.")
                tab.stateFS:SetTextColor(UC(C.WARNING))
                return
            end
            local resolve = Inspector_ResolveAchievementUnit or Inspector_ResolveInspectUnit
            local unit = resolve(currentData.guid, currentData.unitToken, true)
            if not unit then
                tab.stateFS:SetText("Target " .. (currentData.playerName or "the inspected player") .. " or mouse over them, then refresh achievements.")
                tab.stateFS:SetTextColor(UC(C.WARNING))
                return
            end
            Inspector_Achievements_Request(unit, true)
        end,
    })
    tab.refresh:SetPoint("TOPRIGHT", header, "TOPRIGHT", -12, -9)
    tab.refresh:Disable()

    tab.filters = {}
    local x = 0
    for _, def in ipairs({ { "CRITICAL", "Critical", 92 }, { "ICC", "ICC", 72 },
        { "ENDGAME", "RS / ToC", 94 }, { "OTHER", "Other raids", 98 }, { "ALL", "All", 64 } }) do
        local key = def[1]
        local button = Inspector_UI_MakeButton(tab, { name = "InspectorAchievementFilter_" .. key,
            text = def[2], x = x, y = -68, w = def[3], h = 26,
            onClick = function()
                achievementFilter = key
                tab.scroll:SetVerticalScroll(0)
                Inspector_Inspector_UpdateAchievements(currentData and currentData.achievements)
            end,
        })
        button:SetSelected(key == achievementFilter)
        tab.filters[key] = button
        x = x + def[3] + 8
    end
    for _, col in ipairs({ { "RAID / MILESTONE", 12, 400 }, { "10 PLAYER", 470, 150 }, { "25 PLAYER", 650, 160 } }) do
        local label = Inspector_UI_MakeText(tab, nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("TOPLEFT", tab, "TOPLEFT", col[2], -106)
        label:SetWidth(col[3]); label:SetJustifyH("LEFT")
        label:SetTextColor(UC(C.TEXT_SEC)); label:SetText(col[1])
    end
    Inspector_UI_MakeDivider(tab, { x = 0, y = -121, rightPad = 0 })
    local scroll, content = Inspector_UI_MakeScrollFrame(tab, {
        name = "InspectorAchievementScroll", x = 0, y = -126, w = 855,
        h = parent:GetHeight() - 126, contentH = 420,
    })
    tab.scroll, tab.content = scroll, content

    for index, milestone in ipairs(Inspector_RaidMilestones or {}) do
        local row = CreateFrame("Button", "InspectorAchievementRow_" .. milestone.key, content)
        row:SetHeight(40)
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(index - 1) * 42)
        row:SetPoint("TOPRIGHT", content, "TOPRIGHT", -4, -(index - 1) * 42)
        Inspector_UI.ApplyBackdrop(row, index % 2 == 0 and C.BG_ROW_ALT or C.BG_CARD, C.BG_DEEP)
        row.milestone = milestone
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(24, 24)
        row.icon:SetPoint("LEFT", row, "LEFT", 12, 0)
        row.icon:SetTexCoord(.08, .92, .08, .92)
        local name = Inspector_UI_MakeText(row, nil, "OVERLAY", "GameFontHighlightSmall")
        name:SetPoint("TOPLEFT", row, "TOPLEFT", 46, -6)
        name:SetWidth(400); name:SetJustifyH("LEFT"); name:SetWordWrap(false)
        name:SetText(milestone.label); name:SetTextColor(UC(C.TEXT_PRIMARY))
        local detail = Inspector_UI_MakeText(row, nil, "OVERLAY", "GameFontNormalSmall")
        detail:SetPoint("TOPLEFT", row, "TOPLEFT", 46, -23)
        detail:SetWidth(400); detail:SetJustifyH("LEFT"); detail:SetWordWrap(false)
        detail:SetText((milestone.critical and "Critical / " or "") .. milestone.detail)
        detail:SetTextColor(UC(milestone.critical and C.PURPLE or C.TEXT_SEC))
        row.status, row.dates = {}, {}
        for mode, offset in ipairs({ 470, 650 }) do
            local status = Inspector_UI_MakeText(row, nil, "OVERLAY", "GameFontHighlightSmall")
            status:SetPoint("TOPLEFT", row, "TOPLEFT", offset, -6)
            status:SetWidth(150); status:SetJustifyH("LEFT"); status:SetWordWrap(false)
            row.status[mode] = status
            local date = Inspector_UI_MakeText(row, nil, "OVERLAY", "GameFontNormalSmall")
            date:SetPoint("TOPLEFT", row, "TOPLEFT", offset, -23)
            date:SetTextColor(UC(C.TEXT_SEC))
            row.dates[mode] = date
        end
        row:SetScript("OnEnter", function(self)
            Inspector_UI_SetBorder(self, UC(C.PURPLE))
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:ClearLines()
            GameTooltip:AddLine(self.milestone.label, UC(C.ACCENT))
            for mode, id in ipairs(self.milestone.ids) do
                local item = self.snapshot and self.snapshot.items[id]
                local status, color = AchievementStatus(self.snapshot, item)
                GameTooltip:AddLine((mode == 1 and "10 player: " or "25 player: ") .. status, UC(color))
                if item and item.name then GameTooltip:AddLine(item.name .. " (ID " .. id .. ")", UC(C.TEXT_PRIMARY)) end
                if item and item.description then
                    GameTooltip:AddLine(item.description, C.TEXT_SEC.r, C.TEXT_SEC.g, C.TEXT_SEC.b, true)
                end
                local date = AchievementDate(item)
                if date ~= "" then GameTooltip:AddLine("Completed: " .. date, UC(C.TEXT_SEC)) end
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function(self)
            Inspector_UI_SetBorder(self, UC(C.BG_DEEP)); GameTooltip:Hide()
        end)
        achievementRows[#achievementRows + 1] = row
    end
    return tab
end

function Inspector_Inspector_UpdateAchievements(snapshot)
    if not moduleRoot then return end
    if snapshot and (not currentData or snapshot.guid ~= currentData.guid) then return end
    snapshot = snapshot or (currentData and currentData.achievements)
    if currentData then currentData.achievements = snapshot end
    local tab = subTabs[3]
    if not tab then return end
    for key, button in pairs(tab.filters) do button:SetSelected(key == achievementFilter) end
    if not currentData or not Inspector_IsSelectedInspectGUID(currentData.guid)
        or (snapshot and snapshot.state == "loading") then tab.refresh:Disable()
    else tab.refresh:Enable() end
    local card = moduleRoot.cardAchievements
    if snapshot and snapshot.state == "ready" then
        local ratio = string.format("%d/%d", snapshot.criticalDone, snapshot.criticalTotal)
        tab.titleFS:SetText("Critical raid experience: " .. ratio .. " milestones earned")
        tab.stateFS:SetText("Character: " .. (currentData.playerName or "Unknown") .. " / Completion dates: YYYY-MM-DD"
            .. (snapshot.criticalKnown < snapshot.criticalTotal and " / Some results unavailable" or ""))
        card:SetCardValue(ratio, snapshot.criticalDone > 0, C.ACCENT, "Critical raid milestones earned")
    else
        tab.titleFS:SetText("Critical raid experience")
        tab.stateFS:SetText(snapshot and snapshot.message or "Inspect a player to check their raid achievements.")
        card:SetCardValue(not currentData and "Not checked" or (snapshot and snapshot.state == "loading" and "Loading..." or "Unavailable"), false,
            C.PURPLE, "ICC, Ruby Sanctum, and ToGC")
    end
    tab.stateFS:SetTextColor(UC(snapshot and snapshot.state == "unavailable" and C.WARNING or C.TEXT_SEC))
    local visible = 0
    for _, row in ipairs(achievementRows) do
        local milestone = row.milestone
        local show = achievementFilter == "ALL" or (achievementFilter == "CRITICAL" and milestone.critical)
            or milestone.raid == achievementFilter or (achievementFilter == "ENDGAME" and (milestone.raid == "RS" or milestone.raid == "TOC"))
        if show then
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", tab.content, "TOPLEFT", 0, -visible * 42)
            row:SetPoint("TOPRIGHT", tab.content, "TOPRIGHT", -4, -visible * 42)
            visible = visible + 1
            row.snapshot = snapshot
            local iconItem = snapshot and snapshot.items[milestone.ids[1]]
            row.icon:SetTexture(iconItem and iconItem.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            for mode, id in ipairs(milestone.ids) do
                local item = snapshot and snapshot.items[id]
                local text, color = AchievementStatus(snapshot, item)
                row.status[mode]:SetText(text); row.status[mode]:SetTextColor(UC(color))
                row.dates[mode]:SetText(AchievementDate(item))
            end
            row:Show()
        else row:Hide() end
    end
    tab.content:SetHeight(math.max(1, visible * 42))
end

-- ============================================================
-- BUILD TAB 4: REPORT & WHISPERS DISPATCHER
-- ============================================================

local function BuildReportTab(parent)
    local t4 = CreateFrame("Frame", "InspectorTab_Report", parent)
    t4:SetAllPoints(parent)
    t4:Hide()

    -- Left Card: Checkboxes & Quick Presets (w = 370)
    local lCard = Inspector_UI_MakeCard(t4, { x = 0, y = 0, w = 370, h = 370, accentLeft = true })
    lCard.accentLine:Show()

    local lTitle = Inspector_UI_MakeText(lCard, nil, "OVERLAY", "GameFontNormal")
    lTitle:SetPoint("TOPLEFT", lCard, "TOPLEFT", 12, -10)
    lTitle:SetText("Report Content Options")
    lTitle:SetTextColor(UC(C.ACCENT))

    local cbDefs = {
        { label = "GearScore",          dbKey = "reportGS",       x = 12,  y = -40 },
        { label = "Average Item Level", dbKey = "reportIlvl",     x = 12,  y = -64 },
        { label = "Talent Spec",        dbKey = "reportSpec",     x = 12,  y = -88 },
        { label = "PvP Pieces Count",   dbKey = "reportPvP",      x = 12,  y = -112 },
        { label = "Missing Enchants",   dbKey = "reportEnchants", x = 190, y = -40 },
        { label = "Empty Sockets",      dbKey = "reportGems",     x = 190, y = -64 },
        { label = "Slot Names Details", dbKey = "reportDetails",  x = 190, y = -88 },
        { label = "Raid Group Number",  dbKey = "reportGroup",    x = 190, y = -112 },
    }
    t4.repCBs = {}
    for _, cd in ipairs(cbDefs) do
        local cb = Inspector_UI_MakeCheckBox(lCard, {
            name       = "InspectorRepCB_"..cd.dbKey,
            label      = cd.label,
            x          = cd.x, y = cd.y,
            labelWidth = 160,
            dbTable    = InspectorDB, dbKey = cd.dbKey,
            onChanged  = function()
                if t4.previewBox and currentData then
                    if t4.previewBox.SetScrollText then
                        t4.previewBox:SetScrollText(Inspector_GetReportString(currentData))
                    else
                        t4.previewBox:SetText(Inspector_GetReportString(currentData))
                        t4.previewBox:SetCursorPosition(0)
                    end
                end
            end,
        })
        t4.repCBs[cd.dbKey] = cb
    end

    Inspector_UI_MakeDivider(lCard, { x = 12, y = -146, rightPad = 12, label = "Quick Presets" })

    local p1 = Inspector_UI_MakeButton(lCard, {
        name = "InspectorRepPre1", text = "Standard Report",
        x = 12, y = -170, w = 166, h = 24,
        onClick = function()
            InspectorDB.reportGS = true; InspectorDB.reportIlvl = true
            InspectorDB.reportSpec = true; InspectorDB.reportEnchants = true
            InspectorDB.reportGems = true; InspectorDB.reportPvP = true
            InspectorDB.reportDetails = false; InspectorDB.reportGroup = false
            for k, cb in pairs(t4.repCBs) do if cb.SetChecked then cb:SetChecked(InspectorDB[k]) end end
            if t4.previewBox and currentData then
                if t4.previewBox.SetScrollText then
                    t4.previewBox:SetScrollText(Inspector_GetReportString(currentData))
                else
                    t4.previewBox:SetText(Inspector_GetReportString(currentData))
                    t4.previewBox:SetCursorPosition(0)
                end
            end
        end,
    })

    local p2 = Inspector_UI_MakeButton(lCard, {
        name = "InspectorRepPre2", text = "Full Audit Dump",
        x = 190, y = -170, w = 166, h = 24,
        onClick = function()
            InspectorDB.reportGS = true; InspectorDB.reportIlvl = true
            InspectorDB.reportSpec = true; InspectorDB.reportEnchants = true
            InspectorDB.reportGems = true; InspectorDB.reportPvP = true
            InspectorDB.reportDetails = true; InspectorDB.reportGroup = true
            for k, cb in pairs(t4.repCBs) do if cb.SetChecked then cb:SetChecked(InspectorDB[k]) end end
            if t4.previewBox and currentData then
                if t4.previewBox.SetScrollText then
                    t4.previewBox:SetScrollText(Inspector_GetReportString(currentData))
                else
                    t4.previewBox:SetText(Inspector_GetReportString(currentData))
                    t4.previewBox:SetCursorPosition(0)
                end
            end
        end,
    })

    local p3 = Inspector_UI_MakeButton(lCard, {
        name = "InspectorRepPre3", text = "Declined / Rejection Notice",
        x = 12, y = -202, w = 344, h = 24,
        onClick = function()
            if t4.previewBox and currentData then
                if t4.previewBox.SetScrollText then
                    t4.previewBox:SetScrollText(Inspector_GetRejectString(currentData))
                else
                    t4.previewBox:SetText(Inspector_GetRejectString(currentData))
                    t4.previewBox:SetCursorPosition(0)
                end
            end
        end,
    })

    -- Right Card: Live Outgoing Message & Broadcast Buttons (w = 475)
    local rCard = Inspector_UI_MakeCard(t4, { x = 380, y = 0, w = 475, h = 370, accentLeft = true })
    rCard.accentLine:Show()

    local rTitle = Inspector_UI_MakeText(rCard, nil, "OVERLAY", "GameFontNormal")
    rTitle:SetPoint("TOPLEFT", rCard, "TOPLEFT", 12, -10)
    rTitle:SetText("Outgoing Message (Live Preview & Editable)")
    rTitle:SetTextColor(UC(C.ACCENT))

    local prevContainer, prevBox = Inspector_UI_MakeScrollEditBox(rCard, {
        name = "InspectorReportMsgBox",
        x = 12, y = -36, w = 451, h = 280,
    })
    t4.previewBox       = prevBox
    t4.previewContainer = prevContainer

    -- Action send buttons at bottom of right card
    local sendY = -326
    local bWhisper = Inspector_UI_MakeButton(rCard, {
        name = "InspectorSend_Whisper", text = "Whisper Player",
        x = 12, y = sendY, w = 115, h = 26,
        onClick = function()
            local t = prevBox:GetText()
            if t and t ~= "" then Inspector_SendReport("WHISPER", t) end
        end,
    })
    local bParty = Inspector_UI_MakeButton(rCard, {
        name = "InspectorSend_Party", text = "Post to Party",
        x = 135, y = sendY, w = 100, h = 26,
        onClick = function()
            local t = prevBox:GetText()
            if t and t ~= "" then Inspector_SendReport("PARTY", t) end
        end,
    })
    local bRaid = Inspector_UI_MakeButton(rCard, {
        name = "InspectorSend_Raid", text = "Post to Raid",
        x = 242, y = sendY, w = 100, h = 26,
        onClick = function()
            local t = prevBox:GetText()
            if t and t ~= "" then Inspector_SendReport("RAID", t) end
        end,
    })
    local bSay = Inspector_UI_MakeButton(rCard, {
        name = "InspectorSend_Say", text = "Say",
        x = 349, y = sendY, w = 55, h = 26,
        onClick = function()
            local t = prevBox:GetText()
            if t and t ~= "" then Inspector_SendReport("SAY", t) end
        end,
    })
    local bCopy = Inspector_UI_MakeButton(rCard, {
        name = "InspectorSend_Copy", text = "Copy",
        x = 410, y = sendY, w = 52, h = 26,
        onClick = function()
            prevBox:SetFocus()
            prevBox:HighlightText()
        end,
    })

    t4:SetScript("OnShow", function()
        if t4.previewBox and currentData then
            if t4.previewBox.SetScrollText then
                t4.previewBox:SetScrollText(Inspector_GetReportString(currentData))
            else
                t4.previewBox:SetText(Inspector_GetReportString(currentData))
                t4.previewBox:SetCursorPosition(0)
            end
        end
    end)

    return t4
end

-- ============================================================
-- BUILD MAIN MODULE FRAME
-- ============================================================
function Inspector_Inspector_Build(parent)
    local W = (parent:GetWidth() and parent:GetWidth() > 0) and parent:GetWidth() or (Inspector_UI.CONTENT_W or 875)
    local H = (parent:GetHeight() and parent:GetHeight() > 0) and parent:GetHeight() or (Inspector_UI.CONTENT_H or 554)

    local root = CreateFrame("Frame", "InspectorModuleInspector", parent)
    root:SetAllPoints(parent)
    moduleRoot = root

    -- ========================================================
    -- 1. TOP TARGET HEADER CARD (w = 855, h = 58, x = 10, y = -8)
    -- ========================================================
    local targetCard = Inspector_UI_MakeCard(root, {
        name = "InspectorTargetHeaderCard",
        x = 10, y = -8, w = 855, h = 76, accentLeft = false,
    })
    root.targetCard = targetCard

    -- Line 1 (Left): Name + Guild + Level/Race/Class
    local nameFS = Inspector_UI_MakeText(targetCard, nil, "OVERLAY", "GameFontNormalLarge")
    nameFS:SetPoint("TOPLEFT", targetCard, "TOPLEFT", 14, -10)
    nameFS:SetWidth(180); nameFS:SetJustifyH("LEFT"); nameFS:SetWordWrap(false)
    nameFS:SetTextColor(UC(C.TEXT_PRIMARY)); nameFS:SetText("Player inspection")
    root.nameFS = nameFS

    local guildFS = Inspector_UI_MakeText(targetCard, nil, "OVERLAY", "GameFontHighlightSmall")
    guildFS:SetPoint("LEFT", nameFS, "RIGHT", 8, 0)
    guildFS:SetWidth(300); guildFS:SetJustifyH("LEFT"); guildFS:SetWordWrap(false)
    guildFS:SetTextColor(UC(C.PURPLE))
    root.guildFS = guildFS

    local infoFS = Inspector_UI_MakeText(targetCard, nil, "OVERLAY", "GameFontNormalSmall")
    infoFS:SetPoint("TOPLEFT", targetCard, "TOPLEFT", 14, -34)
    infoFS:SetWidth(290); infoFS:SetJustifyH("LEFT"); infoFS:SetWordWrap(false)
    infoFS:SetTextColor(UC(C.TEXT_SEC))
    infoFS:SetText("Gear, gems, enchants, and talents in one place.")
    root.infoFS = infoFS

    -- Line 2 (Left): Spec + Group Badge + Move 1..8
    local specFS = Inspector_UI_MakeText(targetCard, nil, "OVERLAY", "GameFontHighlightSmall")
    specFS:SetPoint("TOPLEFT", targetCard, "TOPLEFT", 14, -55)
    specFS:SetWidth(290); specFS:SetJustifyH("LEFT"); specFS:SetWordWrap(false)
    specFS:SetTextColor(UC(C.TEXT_MUTED)); specFS:SetText("Choose a target or inspect yourself.")
    root.specFS = specFS

    local groupBadgeFS = Inspector_UI_MakeText(targetCard, nil, "OVERLAY", "GameFontHighlightSmall")
    groupBadgeFS:SetPoint("TOPLEFT", targetCard, "TOPLEFT", 320, -34)
    groupBadgeFS:SetWidth(175); groupBadgeFS:SetJustifyH("LEFT"); groupBadgeFS:SetWordWrap(false)
    groupBadgeFS:SetText("[Not in Group]")
    root.groupBadgeFS = groupBadgeFS

    local moveLbl = Inspector_UI_MakeText(targetCard, nil, "OVERLAY", "GameFontNormalSmall")
    moveLbl:SetPoint("TOPLEFT", targetCard, "TOPLEFT", 320, -55)
    moveLbl:SetTextColor(UC(C.TEXT_MUTED)); moveLbl:SetText("Move:")

    local groupBtns = {}; root.groupBtns = groupBtns
    for i = 1, 8 do
        local gb = Inspector_UI_MakeButton(targetCard, {
            name = "InspectorGrpBtn"..i, text = tostring(i),
            w = 20, h = 20,
            onClick = function() Inspector_MovePlayerToRaidGroup(i) end,
            tooltip = { "Move to Raid Group "..i, "Requires Raid Leader or Assistant." },
        })
        gb:ClearAllPoints()
        gb:SetPoint("LEFT", moveLbl, "RIGHT", 4 + (i - 1) * 22, 0)
        groupBtns[i] = gb
    end

    -- Line 1 & Line 2 (Right): Clean Action Buttons with exact non-overlapping anchors
    -- Row 1: Target Actions
    local btnSelf = Inspector_UI_MakeButton(targetCard, {
        name = "InspectorBtnSelf", text = "Inspect Self",
        w = 88, h = 26,
        onClick = function() Inspector_TryInspect("player") end,
    })
    btnSelf:ClearAllPoints()
    btnSelf:SetPoint("TOPRIGHT", targetCard, "TOPRIGHT", -12, -6)
    root.btnSelf = btnSelf

    local btnRefresh = Inspector_UI_MakeButton(targetCard, {
        name = "InspectorBtnRefresh", text = "Refresh",
        w = 68, h = 26,
        tooltip = { "Force Refresh", "Bypasses the 5-minute cache and queries fresh inspect data from the server." },
        onClick = function()
            local unit = currentData and Inspector_ResolveInspectUnit(currentData.guid, currentData.unitToken)
            if not unit then
                Inspector_SetStatus(Inspector_UI_WarningStr("The inspected player is no longer available. Select a player and click Inspect Target."))
                return
            end
            Inspector_TryInspect(unit, true)
        end,
    })
    btnRefresh:ClearAllPoints()
    btnRefresh:SetPoint("RIGHT", btnSelf, "LEFT", -6, 0)
    root.btnRefresh = btnRefresh

    local btnTarget = Inspector_UI_MakeButton(targetCard, {
        name = "InspectorBtnTarget", text = "Inspect Target", variant = "primary",
        w = 112, h = 26,
        tooltip = { "Inspect Target", "Click: Inspect target player.", "Shift-Click: Force refresh (bypass cache)." },
        onClick = function()
            if UnitExists("target") then
                local force = IsShiftKeyDown()
                Inspector_TryInspect("target", force)
            else
                Inspector_SetStatus(Inspector_UI_DangerStr("No target selected."))
            end
        end,
    })
    btnTarget:ClearAllPoints()
    btnTarget:SetPoint("TOPRIGHT", targetCard, "TOPRIGHT", -12, -10)
    btnRefresh:ClearAllPoints()
    btnRefresh:SetPoint("RIGHT", btnTarget, "LEFT", -6, 0)
    btnSelf:ClearAllPoints()
    btnSelf:SetPoint("RIGHT", btnRefresh, "LEFT", -6, 0)
    root.btnTarget = btnTarget

    -- Row 2: Moderation Actions
    local btnRK = Inspector_UI_MakeButton(targetCard, {
        name = "InspectorBtnRejectKick", text = "Reject & Kick", variant = "danger",
        w = 100, h = 26,
        tooltip = { "Reject & Kick", "Whispers rejection reasons AND uninvites player.", "Shift-Click: skip confirmation." },
        onClick = function()
            if not currentData or not currentData.playerName then
                Inspector_SetStatus(Inspector_UI_DangerStr("No player inspected.")); return
            end
            if IsShiftKeyDown() then Inspector_RejectPlayer(true, currentData)
            else StaticPopup_Show("INSPECTOR_CONFIRM_REJECT_KICK", currentData.playerName, Inspector_GetRejectString(currentData), currentData) end
        end,
    })
    btnRK:ClearAllPoints()
    btnRK:SetPoint("TOPRIGHT", targetCard, "TOPRIGHT", -12, -42)
    root.btnRejectKick = btnRK

    local btnReject = Inspector_UI_MakeButton(targetCard, {
        name = "InspectorBtnReject", text = "Reject",
        w = 65, h = 26,
        tooltip = { "Reject Player", "Whispers detailed rejection reasons. Does NOT kick." },
        onClick = function() Inspector_RejectPlayer(false) end,
    })
    btnReject:ClearAllPoints()
    btnReject:SetPoint("RIGHT", btnRK, "LEFT", -5, 0)
    root.btnReject = btnReject

    local btnReport = Inspector_UI_MakeButton(targetCard, {
        name = "InspectorBtnReport", text = "Report",
        w = 70, h = 26,
        tooltip = {
            "Report Gear",
            "|cffffffffLeft-Click:|r Open Report Tab.",
            "|cffffffffShift-Click:|r Instant whisper to target.",
            "|cffffffffRight-Click:|r Send to Party/Raid.",
        },
    })
    btnReport:ClearAllPoints()
    btnReport:SetPoint("RIGHT", btnReject, "LEFT", -5, 0)
    btnReport:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btnReport:SetScript("OnClick", function(self, button)
        if button == "RightButton" then Inspector_SendReport("GROUP")
        elseif IsShiftKeyDown() then Inspector_SendReport("WHISPER")
        else Inspector_OpenReportDialog() end
    end)
    root.btnReport = btnReport

    -- ========================================================
    -- 2. METRIC KPI CARDS STRIP (w = 207 each, h = 56, y = -70)
    -- ========================================================
    local cardW = 207
    local cardH = 72

    root.cardGS = Inspector_UI_MakeMetricCard(root, {
        x = 10, y = -94, w = cardW, h = cardH, label = "GearScore",
        subLabel = "Compatible score provider",
        tooltip = { "GearScore provider status.", "Install GearScoreLite or a compatible GearScore addon for a score." },
        onClick = function() SelectSubTab(1) end,
    })
    root.cardIlvl = Inspector_UI_MakeMetricCard(root, {
        x = 10 + cardW + 9, y = -94, w = cardW, h = cardH, label = "Avg Item Level",
        subLabel = "Equipped items average",
        tooltip = { "Average item level across all equipped slots." },
        onClick = function() SelectSubTab(1) end,
    })
    root.cardAchievements = Inspector_UI_MakeMetricCard(root, {
        x = 10 + (cardW + 9) * 2, y = -94, w = cardW, h = cardH, label = "Raid experience",
        subLabel = "Critical raid achievements",
        tooltip = { "Character raid achievements, checked from the server.", "ICC, Ruby Sanctum, and ToGC milestones come first." },
        onClick = function() SelectSubTab(3) end,
    })
    root.cardAudit = Inspector_UI_MakeMetricCard(root, {
        x = 10 + (cardW + 9) * 3, y = -94, w = cardW, h = cardH, label = "Audit Checklist",
        subLabel = "Enchants & empty sockets",
        tooltip = { "Missing enchants, empty gem sockets, belt buckles.", "Click to view full checklist." },
        onClick = function() SelectSubTab(1) end,
    })

    -- ========================================================
    -- 3. SUB-TAB SWITCHER BAR (w = 855, h = 26, y = -132)
    -- ========================================================
    local tabDefs = {
        { name = "Equipment & audit", w = 225 },
        { name = "Character",         w = 210 },
        { name = "Raid achievements", w = 200 },
        { name = "Report & whisper",  w = 204 },
    }
    local curX = 10
    for i, td in ipairs(tabDefs) do
        local btn = CreateFrame("Button", "InspectorSubTabBtn_"..i, root)
        btn:SetSize(td.w, 30)
        btn:SetPoint("TOPLEFT", root, "TOPLEFT", curX, -176)
        btn:SetBackdrop({
            bgFile   = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Buttons\\WHITE8X8",
            tile = true, tileSize = 8, edgeSize = 1,
            insets = { left = 0, right = 0, top = 0, bottom = 0 }
        })
        btn:SetBackdropBorderColor(UC(C.BORDER_BASE))
        btn.tabId = i

        local accentBar = btn:CreateTexture(nil, "OVERLAY")
        accentBar:SetTexture(UC(C.PURPLE))
        accentBar:SetSize(td.w, 2)
        accentBar:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 0, 0)
        accentBar:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 0, 0)
        accentBar:Hide()
        btn.accentBar = accentBar

        local lbl = Inspector_UI_MakeText(btn, nil, "OVERLAY", "GameFontHighlightSmall")
        lbl:SetPoint("CENTER", btn, "CENTER", 0, 0)
        lbl:SetText(td.name)
        lbl:SetTextColor(UC(C.TEXT_MUTED))
        btn.label = lbl

        btn:SetScript("OnClick", function(self) SelectSubTab(self.tabId) end)
        btn:SetScript("OnEnter", function(self)
            if currentSubTab ~= self.tabId then self.label:SetTextColor(UC(C.TEXT_SEC)) end
        end)
        btn:SetScript("OnLeave", function(self)
            if currentSubTab ~= self.tabId then self.label:SetTextColor(UC(C.TEXT_MUTED)) end
        end)

        subTabBtns[i] = btn
        curX = curX + td.w + 5
    end

    -- ========================================================
    -- 4. SUB-TAB CONTENT CONTAINER (w = 855, h = 380, y = -164)
    -- ========================================================
    local tabContainer = CreateFrame("Frame", "InspectorSubTabContainer", root)
    tabContainer:SetPoint("TOPLEFT", root, "TOPLEFT", 10, -218)
    tabContainer:SetSize(855, H - 228)

    subTabs[1] = BuildTableTab(tabContainer)
    subTabs[2] = BuildPaperdollTab(tabContainer)
    subTabs[3] = BuildAchievementsTab(tabContainer)
    subTabs[4] = BuildReportTab(tabContainer)

    Inspector_Inspector_UpdateAchievements()
    SelectSubTab(1)
    Inspector_Inspector_EnableButton(true)
    for _, button in ipairs(groupBtns) do button:Disable() end
    return root
end

-- ============================================================
-- RESOLVE MODEL UNIT TOKEN
-- Ensures 3D paperdoll model finds the right character token
-- even when inspected via party/raid frames or if target was dropped.
-- ============================================================
local function ResolveModelUnit(data)
    if not data then return nil end
    return Inspector_ResolveInspectUnit(data.guid, data.unitToken)
end

-- ============================================================
-- FULL DISPLAY UPDATE (called by Inspector_Core)
-- ============================================================
function Inspector_UpdateDisplay(data)
    if not (InspectorFrame and moduleRoot) then return end
    if not data or not Inspector_IsSelectedInspectGUID(data.guid) then return end
    local newPlayer = not currentData or currentData.guid ~= data.guid
    currentData = data

    -- Only activate the tab if the frame is actually shown
    if newPlayer and InspectorFrame:IsShown() then
        Inspector_Shell_ActivateModule("inspector")
    end

    local f = moduleRoot

    -- 1. Target Header Card Info
    local cc = Inspector_ClassColors and Inspector_ClassColors[data.playerClass] or { r = 0.8, g = 0.8, b = 0.8 }
    f.nameFS:SetText(string.format("|cff%02x%02x%02x%s|r", cc.r * 255, cc.g * 255, cc.b * 255, data.playerName or "Unknown"))

    local gType, curSub = Inspector_GetRaidGroupInfo(data.playerName)
    local canMove = (gType == "Raid" and (IsRaidLeader() or IsRaidOfficer()) and not InCombatLockdown())
    if gType == "Raid" and curSub then
        f.groupBadgeFS:SetText(Inspector_UI_PositiveStr(string.format("[Raid: Group %d]", curSub)))
    elseif gType == "Party" then
        f.groupBadgeFS:SetText(Inspector_UI_WarningStr("[Party Member]"))
    elseif gType == "NotInRaid" then
        f.groupBadgeFS:SetText(Inspector_UI_MutedStr("[Not in Raid]"))
    else
        f.groupBadgeFS:SetText(Inspector_UI_MutedStr("[Not in Group]"))
    end

    if f.groupBtns then
        for i = 1, 8 do
            local gb = f.groupBtns[i]
            if gb then
                if curSub == i then
                    gb:SetText(tostring(i))
                    gb:SetSelected(true); gb:Enable(); gb:SetAlpha(1.0)
                else
                    gb:SetText(tostring(i)); gb:SetSelected(false)
                    if canMove then gb:Enable(); gb:SetAlpha(1.0)
                    else gb:Disable(); gb:SetAlpha(0.35) end
                end
            end
        end
    end

    f.infoFS:SetText(string.format("Level %s %s%s",
        tostring(data.playerLevel or "?"), tostring(data.playerClass or ""),
        (data.faction and data.faction ~= "") and (" | " .. data.faction) or ""))
    f.guildFS:SetText(data.guildName and data.guildName ~= "" and "<" .. data.guildName .. ">" or "")

    if data.talentSpec and data.talentSpec ~= "" then
        f.specFS:SetText("Spec: " .. Inspector_UI_PurpleStr(data.talentSpec))
    else
        local lvl = tonumber(data.playerLevel) or 0
        f.specFS:SetText("Spec: " .. (lvl > 0 and lvl < 10
            and Inspector_UI_MutedStr("None (< Lv10)")
            or Inspector_UI_MutedStr("Retrieving...")))
    end

    -- 2. Metric Cards
    local gs = data.gs or 0
    if data.scoreAvailable then
        local qc = GsColor(gs)
        local gsTier = gs >= 6200 and "Top Tier Heroic" or (gs >= 5400 and "ICC Normal Tier" or (gs >= 4500 and "ToC / Dungeon Tier" or "Entry / Undergeared"))
        f.cardGS:SetCardValue(string.format("|cff%02x%02x%02x%d|r", qc.r * 255, qc.g * 255, qc.b * 255, gs), gs > 0, qc, gsTier)
    else
        f.cardGS:SetCardValue(Inspector_UI_MutedStr("Unavailable"), false, nil, "Install a compatible GearScore addon")
    end

    local avgIlvl = data.avgIlvl or 0
    local ilvlSub = avgIlvl >= 264 and "Heroic Item Level" or (avgIlvl >= 245 and "Raid Item Level" or (avgIlvl > 0 and "Standard Item Level" or "No gear equipped"))
    f.cardIlvl:SetCardValue(string.format("|cfff2f0f6%.1f|r", avgIlvl), avgIlvl > 0, nil, ilvlSub)

    local ec = data.equippedCount or 0
    local pv = data.pvpCount or 0
    local re = data.totalResil or 0

    local me = data.missingEnchants or 0
    local mg = data.missingGems or 0
    if data.isPartial then
        f.cardAudit:SetCardValue("Loading...", false, C.PURPLE, "Waiting for item details")
    elseif me == 0 and mg == 0 then
        f.cardAudit:SetCardValue(Inspector_UI_PositiveStr("Clean"), true, C.POSITIVE, "All enchants & gems full")
    else
        f.cardAudit:SetCardValue(Inspector_UI_WarningStr(string.format("%d Ench / %d Gem", me, mg)), true, C.WARNING,
            string.format("%d missing ench, %d empty", me, mg))
    end

    -- 3. Populate Tab 1: Full Table & Tab 2: Paperdoll
    local allSlots = {}
    for _, sd in ipairs(Inspector_SlotLayout.left)   do table.insert(allSlots, sd) end
    for _, sd in ipairs(Inspector_SlotLayout.right)  do table.insert(allSlots, sd) end
    for _, sd in ipairs(Inspector_SlotLayout.bottom) do table.insert(allSlots, sd) end
    local auditData = data.auditData or {}

    -- Update Tab 1 Banner
    local t1 = subTabs[1]
    if t1 then
        if data.isPartial then
            t1.alertTitle:SetText(Inspector_UI_PurpleStr("Loading equipment details"))
            t1.alertSub:SetText("The audit will update automatically when item data is available.")
            Inspector_UI_SetBorder(t1.alertBox, UC(C.PURPLE))
        elseif pv > 0 then
            -- CRITICAL: PvP gear is the highest-severity issue for PvE raids (RED)
            local pvpTitle = string.format("PvP Alert: %d PvP Item%s (%d Resilience) Equipped!", pv, pv == 1 and "" or "s", re)
            if me > 0 or mg > 0 then
                local aParts = {}
                if me > 0 then table.insert(aParts, string.format("%d Missing Ench", me)) end
                if mg > 0 then table.insert(aParts, string.format("%d Empty Socket%s", mg, mg == 1 and "" or "s")) end
                t1.alertTitle:SetText(Inspector_UI_DangerStr(pvpTitle) .. "  |  " .. Inspector_UI_WarningStr("Audit: " .. table.concat(aParts, ", ")))
            else
                t1.alertTitle:SetText(Inspector_UI_DangerStr(pvpTitle))
            end
            t1.alertSub:SetText(string.format("PvP: %d/%d  |  Ench: %d/%d  |  Sockets: %d/%d",
                pv, ec,
                (data.totalEnchantable or 0) - me, data.totalEnchantable or 0,
                (data.totalSockets or 0) - mg, data.totalSockets or 0))
            Inspector_UI_SetBorder(t1.alertBox, UC(C.DANGER))
        elseif me > 0 or mg > 0 then
            -- WARNING: Missing enchants or sockets on PvE gear (YELLOW)
            local parts = {}
            if me > 0 then
                local enchStr = data.missingEnchantSlots and #data.missingEnchantSlots > 0
                    and table.concat(data.missingEnchantSlots, ", ") or ""
                table.insert(parts, string.format("%d Missing Ench (%s)", me, enchStr))
            end
            if mg > 0 then
                local gemStr = data.missingGemSlots and #data.missingGemSlots > 0
                    and table.concat(data.missingGemSlots, ", ") or ""
                table.insert(parts, string.format("%d Empty Sockets (%s)", mg, gemStr))
            end
            t1.alertTitle:SetText(Inspector_UI_WarningStr("Audit Warning: " .. table.concat(parts, "  |  ")))
            t1.alertSub:SetText(string.format("Enchants: %d/%d  |  Sockets: %d/%d",
                (data.totalEnchantable or 0) - me, data.totalEnchantable or 0,
                (data.totalSockets or 0) - mg, data.totalSockets or 0))
            Inspector_UI_SetBorder(t1.alertBox, UC(C.WARNING))
        else
            -- CLEAN: Pure PvE gear fully enchanted and socketed (GREEN)
            t1.alertTitle:SetText(Inspector_UI_PositiveStr("Clean PvE Gear: Fully Enchanted & Gemmed (0 PvP Items)"))
            t1.alertSub:SetText(string.format("Enchants: %d/%d  |  Sockets: %d/%d",
                data.totalEnchantable or 0, data.totalEnchantable or 0,
                data.totalSockets or 0, data.totalSockets or 0))
            Inspector_UI_SetBorder(t1.alertBox, UC(C.POSITIVE))
        end

        -- Populate Table Rows
        for _, slotId in ipairs(Inspector_GSSlotIds) do
            local row = tableRows[slotId]
            if row then
                local si = data.slotScores and data.slotScores[slotId]
                local pi = data.pvpData and data.pvpData[slotId]
                local au = auditData[slotId]
                local lk = si and si.link

                local sn = ""
                for _, sd in ipairs(allSlots) do if sd.id == slotId then sn = sd.name; break end end
                row.slotFS:SetText(string.upper(sn))

                if lk then
                    local n, _, q, _, _, _, _, _, _, tex = GetItemInfo(lk)
                    local r, g, b = GetItemQualityColor(q or 1)
                    row.itemIcon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
                    row.itemFS:SetText(n or lk)
                    row.itemFS:SetTextColor(r, g, b, 1)
                    row.itemBtn.link = lk

                    local il = si.itemLevel or 0
                    row.ilvlFS:SetText(il > 0 and tostring(il) or "---")

                    local sc = si.score or 0
                    local sqc = GsColor(sc * 14)
                    row.gsFS:SetText(sc > 0 and string.format("|cff%02x%02x%02x%d|r", sqc.r*255, sqc.g*255, sqc.b*255, sc) or "---")

                    local ea = au and au.enchant
                    if ea and ea.missing then
                        local misTxt = ea.enchantText or "Missing Enchant"
                        if misTxt == "---" or misTxt == "" then misTxt = "Missing Enchant" end
                        row.enchFS:SetText(Inspector_UI_WarningStr(misTxt))
                    elseif ea and ea.hasEnchant then
                        local txt = ea.enchantText or "Enchanted"
                        if txt == "Heroic" or string.find(txt, "^Heroic") or txt == "" or txt == "---" then
                            txt = "Enchanted"
                        end
                        row.enchFS:SetText(Inspector_UI_PositiveStr(txt))
                    elseif not ea or not ea.isEnchantable then
                        row.enchFS:SetText(Inspector_UI_MutedStr("N/A"))
                    else
                        row.enchFS:SetText(Inspector_UI_MutedStr("--"))
                    end

                    local ga = au and au.gems
                    if ga and ga.missing and ga.missing > 0 then
                        row.gemFS:SetText(Inspector_UI_WarningStr(string.format("%d Empty Socket%s", ga.missing, ga.missing == 1 and "" or "s")))
                    elseif ga and ga.metaInactive then
                        row.gemFS:SetText(Inspector_UI_WarningStr("Meta Inactive"))
                    elseif ga and ga.lowTierGems and ga.lowTierGems > 0 then
                        row.gemFS:SetText(Inspector_UI_WarningStr(string.format("%d Low Tier", ga.lowTierGems)))
                    elseif ga and ga.gemText then
                        row.gemFS:SetText(ga.gemText)
                    elseif ga and ga.total and ga.total > 0 then
                        row.gemFS:SetText(Inspector_UI_PositiveStr(string.format("%d/%d Gems", ga.total, ga.total)))
                    else
                        row.gemFS:SetText(Inspector_UI_MutedStr("No Sockets"))
                    end

                    local hasAuditIssue = (ea and ea.missing) or (ga and (ga.missing > 0 or ga.metaInactive or ga.missingBuckle or (ga.lowTierGems and ga.lowTierGems > 0)))
                    local isPvP = pi and pi.isPvP
                    if isPvP then
                        -- PvP item (RED)
                        local statusTxt = "PvP"
                        row.statusFS:SetText(Inspector_UI_DangerStr(statusTxt))
                        row.bg:SetTexture(C.DANGER.r, C.DANGER.g, C.DANGER.b, 0.08)
                    elseif hasAuditIssue then
                        -- Missing enchant/sockets/buckle is an audit warning (YELLOW)
                        row.statusFS:SetText(Inspector_UI_WarningStr("Audit"))
                        row.bg:SetTexture(C.WARNING.r, C.WARNING.g, C.WARNING.b, 0.06)
                    else
                        -- Clean item (GREEN)
                        row.statusFS:SetText(Inspector_UI_PositiveStr("OK"))
                        row.bg:SetTexture(C.BG_DEEP.r, C.BG_DEEP.g, C.BG_DEEP.b, 0.40)
                    end
                    if not n then
                        row.enchFS:SetText(Inspector_UI_MutedStr("Loading..."))
                        row.gemFS:SetText(Inspector_UI_MutedStr("Loading..."))
                        row.statusFS:SetText(Inspector_UI_PurpleStr("Loading"))
                        row.bg:SetTexture(UC(C.BG_CARD))
                    end
                else
                    row.itemIcon:SetTexture(nil)
                    row.itemFS:SetText(Inspector_UI_MutedStr("Empty"))
                    row.itemBtn.link = nil
                    row.ilvlFS:SetText("---")
                    row.gsFS:SetText("---")
                    row.enchFS:SetText(Inspector_UI_MutedStr("--"))
                    row.gemFS:SetText(Inspector_UI_MutedStr("--"))
                    row.statusFS:SetText(Inspector_UI_MutedStr("Empty"))
                    row.bg:SetTexture(C.BG_DEEP.r, C.BG_DEEP.g, C.BG_DEEP.b, 0.30)
                end
            end
        end
    end

    -- Update Tab 2 Paperdoll Slots & 3D Model
    local t2 = subTabs[2]
    if t2 and t2.model3D then
        local unit = ResolveModelUnit(data)
        pcall(function()
            t2.model3D:ClearModel()
            if unit then t2.model3D:SetUnit(unit) end
            t2.model3D:SetFacing(0)
        end)
    end

    for _, sd in ipairs(allSlots) do
        local sid = sd.id
        local btn = paperdollSlots[sid]
        if btn then
            local si = data.slotScores and data.slotScores[sid]
            local pi = data.pvpData and data.pvpData[sid]
            local au = auditData[sid]
            local lk = si and si.link
            btn.itemLink = lk

            if lk then
                local tex = select(10, GetItemInfo(lk))
                btn.icon:SetTexture(tex or "Interface\\Icons\\INV_Misc_QuestionMark")
                btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            else
                local _, et = GetInventorySlotInfo(sd.apiName)
                btn.icon:SetTexture(et or "Interface\\PaperDoll\\UI-PaperDoll-Slot-Bag0")
                btn.icon:SetTexCoord(0, 1, 0, 1)
            end

            local ilvl = si and si.itemLevel
            if ilvl and ilvl > 0 and not sd.noGS and (InspectorDB and InspectorDB.showIlvl ~= false) then
                btn.ilvlFS:SetText(ilvl)
            else
                btn.ilvlFS:SetText("")
            end

            local isPvP = pi and pi.isPvP and not sd.noGS
            if isPvP and (InspectorDB and InspectorDB.showPvPGlow ~= false) then
                btn.pvpFS:Show()
                btn.curBorderColor = { UC(C.DANGER) }
                Inspector_UI_SetBorder(btn, UC(C.DANGER))
            else
                btn.pvpFS:Hide()
                if lk then
                    local _, _, q = GetItemInfo(lk)
                    if q and q > 1 then
                        local qr, qg, qb = GetItemQualityColor(q)
                        btn.curBorderColor = { qr, qg, qb, 0.85 }
                        Inspector_UI_SetBorder(btn, qr, qg, qb, 0.85)
                    else
                        btn.curBorderColor = { UC(C.BORDER_BASE) }
                        Inspector_UI_SetBorder(btn, UC(C.BORDER_BASE))
                    end
                else
                    btn.curBorderColor = { UC(C.BORDER_BASE) }
                    Inspector_UI_SetBorder(btn, UC(C.BORDER_BASE))
                end
            end

            if btn.nameLabel then
                if lk then
                    local n, _, q = GetItemInfo(lk)
                    local r, g, b = GetItemQualityColor(q or 1)
                    btn.nameLabel:SetText(n or sd.name)
                    btn.nameLabel:SetTextColor(r, g, b, 1)
                else
                    btn.nameLabel:SetText(sd.name)
                    btn.nameLabel:SetTextColor(UC(C.TEXT_MUTED))
                end
            end

            if btn.subLabel then
                if lk then
                    local ea = au and au.enchant
                    local ga = au and au.gems
                    local issue = nil
                    if ea and ea.missing then issue = "[No Ench]"
                    elseif ga and ga.missingBuckle then issue = "[No Buckle]"
                    elseif ga and ga.metaInactive  then issue = "[Inactive Meta]"
                    elseif ga and ga.missing and ga.missing > 0 then issue = string.format("[%d Empty]", ga.missing)
                    elseif ga and ga.lowTierGems and ga.lowTierGems > 0 then issue = string.format("[%d Low Tier]", ga.lowTierGems)
                    end

                    if isPvP then
                        if issue then
                            btn.subLabel:SetText(Inspector_UI_DangerStr("[PvP] ") .. Inspector_UI_WarningStr(issue))
                        else
                            btn.subLabel:SetText(Inspector_UI_DangerStr("[PvP]"))
                        end
                    elseif issue then
                        btn.subLabel:SetText(Inspector_UI_WarningStr(issue))
                    elseif ilvl and ilvl > 0 and not sd.noGS then
                        btn.subLabel:SetText(string.format("iLvl %d  |cff9690a3(GS %d)|r", ilvl, si.score or 0))
                    else
                        btn.subLabel:SetText(Inspector_UI_MutedStr("Equipped"))
                    end
                else
                    btn.subLabel:SetText(Inspector_UI_MutedStr("Empty"))
                end
            end
        end
    end

    -- 4. Raid achievements are updated independently of gear and talents.
    Inspector_Inspector_UpdateAchievements(data.achievements)

    -- 5. Update Tab 4: Report preview
    local t4 = subTabs[4]
    if t4 and t4.previewBox then
        if t4.previewBox.SetScrollText then
            t4.previewBox:SetScrollText(Inspector_GetReportString(data))
        else
            t4.previewBox:SetText(Inspector_GetReportString(data))
            t4.previewBox:SetCursorPosition(0)
        end
    end
end

-- ============================================================
-- UPDATE SLOT PVP STATUS VISUALLY (called by Inspector_PvPRetryItem)
-- ============================================================
function Inspector_UI_UpdateSlotPvP(slotId, isPvP, resil)
    local btn = paperdollSlots and paperdollSlots[slotId]
    if btn and btn.pvpFS then
        if isPvP and (InspectorDB and InspectorDB.showPvPGlow ~= false) then
            btn.pvpFS:Show()
            btn.curBorderColor = { UC(C.DANGER) }
            Inspector_UI_SetBorder(btn, UC(C.DANGER))
            if btn.subLabel then btn.subLabel:SetText(Inspector_UI_DangerStr("[PvP]")) end
        else
            btn.pvpFS:Hide()
            if btn.itemLink then
                local _, _, q = GetItemInfo(btn.itemLink)
                if q and q > 1 then
                    local qr, qg, qb = GetItemQualityColor(q)
                    btn.curBorderColor = { qr, qg, qb, 0.85 }
                    Inspector_UI_SetBorder(btn, qr, qg, qb, 0.85)
                else
                    btn.curBorderColor = { UC(C.BORDER_BASE) }
                    Inspector_UI_SetBorder(btn, UC(C.BORDER_BASE))
                end
            else
                btn.curBorderColor = { 0.15, 0.18, 0.24, 0.60 }
                Inspector_UI_SetBorder(btn, 0.15, 0.18, 0.24, 0.60)
            end
        end
    end
end

-- ============================================================
-- REGISTER WITH SHELL
-- ============================================================
Inspector_Shell_RegisterModule({
    key      = "inspector",
    label    = "Player Inspector",
    icon     = "Interface\\Icons\\INV_Misc_Spyglass_02",
    onCreate = function(parent) return Inspector_Inspector_Build(parent) end,
    onShow   = function()
        if currentData then Inspector_UpdateDisplay(currentData) end
    end,
    onHide   = function() end,
})
