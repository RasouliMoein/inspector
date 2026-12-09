-- Compact player inspection: equipment, character, raid experience, and reports.
-- WoW 3.3.5a (Interface 30300).

local C  = Inspector_UI.C
local UC = Inspector_UI.UC

local currentData    = nil
local currentSubTab  = 1
local tableRows      = {}
local paperdollSlots = {}
local moduleRoot     = nil
local subTabs        = {}
local subTabBtns     = {}
local UpdateStatistics

function Inspector_GetCurrentData()
    return currentData
end

-- ============================================================
-- HELPERS
-- ============================================================
local function SafeSend(msg, chatType, target)
    if not msg or msg == "" then return false, "empty" end
    return Inspector_SafeSendChatMessage(msg, chatType, target)
end

local slotNames = {}
for _, slots in pairs(Inspector_SlotLayout) do for _, slot in ipairs(slots) do slotNames[slot.id] = slot.name end end
local function ExtraGemIssues(data)
    local issues = {}
    for _, id in ipairs(Inspector_GSSlotIds) do
        local audit = data.auditData and data.auditData[id]
        local gems = audit and audit.gems
        if gems then
            if gems.metaInactive then table.insert(issues, "Inactive meta (" .. slotNames[id] .. ")") end
            if gems.missingBuckle then table.insert(issues, "Missing belt buckle") end
        end
    end
    if (data.lowTierGems or 0) > 0 then table.insert(issues, data.lowTierGems .. " low-tier gems") end
    return issues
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
    if not currentData or not currentData.playerName then
        Inspector_SetStatus("Inspect a player first, or select a member in the Raid tab."); return false
    end
    if not Inspector_Raid_MoveMember then
        Inspector_SetStatus("Restart the game client to load raid management."); return false
    end
    return Inspector_Raid_MoveMember({ guid = currentData.guid, name = currentData.playerName }, newGroup)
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
        elseif #ExtraGemIssues(data) == 0 then table.insert(parts, "Gems: OK") end
        for _, issue in ipairs(ExtraGemIssues(data)) do table.insert(parts, issue) end
    end
    if o.reportPvP ~= false and (data.pvpCount or 0) > 0 then
        table.insert(parts, string.format("PvP: %d item%s", data.pvpCount, data.pvpCount == 1 and "" or "s")) end
    if o.reportTier ~= false and data.tierSets and Inspector_FormatTierSummary then
        table.insert(parts, Inspector_FormatTierSummary(data.tierSets))
    end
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
    if o.reportGems ~= false then
        for _, issue in ipairs(ExtraGemIssues(data)) do table.insert(issues, issue) end
    end
    local issueStr = #issues > 0 and (" Reason: "..table.concat(issues, "; ")..".") or " Not selected for this group."
    local gsStr = (o.reportGS ~= false and data.gs and data.gs > 0) and " (GS: "..data.gs..")" or ""
    return "Declined for group"..gsStr.."."..issueStr
end

function Inspector_SendReport(channel, customText)
    if not currentData or not currentData.playerName then
        DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Inspector]|r No inspection data to report."); return
    end
    if currentData.isPartial then Inspector_SetStatus("Wait for equipment details before sending a report."); return end
    local text = customText or Inspector_GetReportString(currentData)
    if not text or text == "" then return end
    local name = currentData.playerName
    local dest = channel or "WHISPER"
    if dest == "WHISPER" then
        if name == UnitName("player") then
            DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Report Preview]:|r "..text); return
        end
        local ok, err = SafeSend(text, "WHISPER", name)
        if ok then DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Inspector]|r Queued whisper to |cfff4d35e"..name.."|r.")
        else DEFAULT_CHAT_FRAME:AddMessage("|cfff67887[Inspector] Whisper failed: "..tostring(err).."|r") end
    elseif dest == "GROUP" or dest == "PARTY" or dest == "RAID" then
        local chan = GetNumRaidMembers() > 0 and "RAID" or (GetNumPartyMembers() > 0 and "PARTY")
        if not chan then Inspector_SetStatus("Join a party or raid before posting a group report."); return false end
        local ok, err = SafeSend(text, chan)
        if ok then DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Inspector]|r Queued report to |cfff4d35e"..chan.."|r.")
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
    if data.isPartial then Inspector_SetStatus("Wait for equipment details before rejecting a player."); return end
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
        if ok then DEFAULT_CHAT_FRAME:AddMessage("|cfff4d35e[Inspector]|r Queued rejection whisper to |cfff4d35e"..name.."|r.")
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
    for _, btn in ipairs(moduleRoot.sendButtons or {}) do
        if enabled and currentData and not currentData.isPartial then btn:Enable() else btn:Disable() end
    end
    for _, tab in ipairs({ 3, 5 }) do
        local page = subTabs[tab]
        if page and page.refresh then
            local snapshot = currentData and currentData.achievements
            if enabled and currentData and Inspector_IsSelectedInspectGUID(currentData.guid)
                and not (snapshot and snapshot.state == "loading") then
                page.refresh:Enable()
            else page.refresh:Disable() end
        end
    end
end

local function RefreshReport()
    local report = subTabs[4]
    if not report or not currentData then return end
    for key, cb in pairs(report.repCBs or {}) do cb:SetChecked(InspectorDB[key] == true) end
    if not report.customDraft or report.draftGUID ~= currentData.guid then
        report.customDraft, report.draftGUID = false, currentData.guid
        report.previewBox:SetScrollText(Inspector_GetReportString(currentData))
    end
end
local function UpdateCharacterModel()
    local page = subTabs[2]
    if not page or not currentData or currentSubTab ~= 2 then return end
    local unit = Inspector_ResolveInspectUnit(currentData.guid, currentData.unitToken)
    local model = page.model3D
    pcall(function()
        local facing = model.guid == currentData.guid and model.GetFacing and model:GetFacing() or 0
        model:ClearModel(); if unit then model:SetUnit(unit) end
        model:SetFacing(facing); model.guid = currentData.guid
    end)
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
        btn:SetSelected(i == id)
        if i == id then
            btn.accentBar:Show()
            btn.label:SetTextColor(UC(C.TEXT_PRIMARY))
            btn:SetBackdropColor(UC(C.BG_SELECTED))
            Inspector_UI_SetBorder(btn, UC(C.PURPLE))
        else
            btn.accentBar:Hide()
            btn.label:SetTextColor(UC(C.TEXT_SEC))
            btn:SetBackdropColor(UC(C.BG_CARD))
            Inspector_UI_SetBorder(btn, UC(C.BORDER_BASE))
        end
    end
    if id == 4 then RefreshReport() end
    if id == 2 then UpdateCharacterModel() end
    if id == 5 and UpdateStatistics then UpdateStatistics() end
end

function SelectInspectorSubTab(id)
    SelectSubTab(id)
end

function Inspector_OpenReportDialog()
    if not currentData or not currentData.playerName then
        Inspector_SetStatus(Inspector_UI_DangerStr("No player inspected.")); return
    end
    Inspector_Shell_ActivateModule("inspector")
    SelectSubTab(4)

end

-- Compact native layout: every normal gear slot fits without scrolling.
local W = Inspector_UI.CONTENT_W
local achievementFilter, experienceMode = "CRITICAL", 2
local achievementRows, statisticRows = {}, {}
local function Text(parent, text, x, y, width, color)
    local fs = Inspector_UI_MakeText(parent, nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    fs:SetWidth(width); fs:SetJustifyH("LEFT"); fs:SetWordWrap(false)
    fs:SetTextColor(UC(color or C.TEXT_PRIMARY)); fs:SetText(text or "")
    return fs
end
local function Button(parent, name, text, x, y, width, callback, variant)
    return Inspector_UI_MakeButton(parent, { name = name, text = text, x = x, y = y,
        w = width, h = 24, onClick = callback, variant = variant })
end
local function Page(parent, name)
    local f = CreateFrame("Frame", name, parent); f:SetAllPoints(parent); f:Hide(); return f
end
local function ItemTooltip(self)
    if not self.link then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(self.link)
    if self.detail then GameTooltip:AddLine(self.detail, 1, .8, .4, true) end
    GameTooltip:Show()
end
local gemMetadataPending, unresolvedGems = {}, false
local selectedGearSlot
local function UpdateGearDetails()
    local page = subTabs[1]
    if not page or not page.detailTitle then return end
    local selectedRow = selectedGearSlot and tableRows[selectedGearSlot]
    for id, row in pairs(tableRows) do
        row:SetBackdropColor(UC(id == selectedGearSlot and C.BG_SELECTED or row.normalBG))
        Inspector_UI_SetBorder(row, UC(id == selectedGearSlot and C.PURPLE or C.BG_DEEP))
        row.status:SetTextColor(UC(id == selectedGearSlot and C.TEXT_PRIMARY or row.statusColor or C.TEXT_MUTED))
    end
    page.detailTitle:SetText(selectedRow and ((slotNames[selectedGearSlot] or "Equipment") .. " / " .. selectedRow.item:GetText()) or "Select equipment for audit details")
    local details = selectedRow and (selectedRow.detail or "Inspect a player to check this slot.")
        or "Click a gear row to read its issues. Hover gem and enchant icons for item details."
    -- Audit strings also feed chat reports and contain their own colour codes;
    -- let the selected-detail panel use the current theme's readable text.
    page.detailText:SetText((details:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")))
end
local function EnhancementTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:ClearLines()
    if self.gemLink then GameTooltip:SetHyperlink(self.gemLink)
    else GameTooltip:AddLine(self.title or "Equipment enhancement", 1, .83, .37) end
    if self.description and self.description ~= "" then GameTooltip:AddLine(self.description, .9, .9, .9, true) end
    GameTooltip:Show()
end
local function EnhancementIcon(parent, name, x)
    local button = CreateFrame("Button", name, parent)
    button:SetSize(18, 18); button:SetPoint("LEFT", parent, "LEFT", x, 0)
    Inspector_UI.ApplyBackdrop(button)
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(16, 16); button.icon:SetPoint("CENTER", button, "CENTER", 0, 0)
    button:SetScript("OnEnter", EnhancementTooltip); button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end
local function UpdateGearEnhancements(data)
    gemMetadataPending, unresolvedGems = {}, false
    for id, row in pairs(tableRows) do
        local score = data.slotScores and data.slotScores[id]
        local link = score and score.link
        local audit = data.auditData and data.auditData[id]
        local enchant, gems = audit and audit.enchant, audit and audit.gems
        local enchantText = enchant and enchant.enchantText or "--"
        local relevant = enchant and enchant.isEnchantable ~= false
        local applied = relevant and (enchant.hasEnchant or (id == 6 and gems and not gems.missingBuckle))
        local missing = enchant and enchant.missing
        row.enchant.title = id == 6 and "Belt buckle" or "Enchantment"
        row.enchant.description = enchantText
        if applied and (enchantText == "Enchanted" or enchantText == "---" or enchantText == "") then
            local parsed = Inspector_ParseItemLink(link)
            if parsed then enchantText = "Enchant #" .. parsed.enchantId; row.enchant.description = enchantText .. " / effect text unavailable" end
        end
        row.enchant.gemLink = nil
        row.enchant.icon:SetTexture(not link and nil or (missing and "Interface\\Buttons\\UI-GroupLoot-Pass-Up" or (relevant and "Interface\\Icons\\Trade_Engraving" or nil)))
        Inspector_UI_SetBorder(row.enchant, UC(missing and C.DANGER or (applied and C.POSITIVE or C.BORDER_BASE)))
        row.enchantText:SetText(not link and "--" or enchantText)
        row.enchantText:SetTextColor(UC(missing and C.WARNING or (applied and C.POSITIVE or C.TEXT_MUTED)))
        if data.isPartial and link and not enchant then row.enchantText:SetText("Loading...") end
        local sockets = link and Inspector_GetSocketDisplay(link, gems) or {}
        for i, button in ipairs(row.gemButtons) do
            local gem = sockets[i]
            if gem then
                button:Show(); button.gemLink = gem.link
                button.title = gem.filled and (gem.name or "Gem details loading") or "Empty socket"
                button.description = gem.filled and (gem.icon and "" or "Waiting for gem item data. The socket is occupied.") or "This socket has no gem."
                if gem.filled and type(GetItemGem) ~= "function" then button.description = "Gem item details are unavailable on this client. The socket is occupied." end
                if gems and gems.metaInactive then button.description = button.description .. "\nThis item's meta gem is inactive." end
                button.icon:SetTexture(gem.filled and (gem.icon or "Interface\\Icons\\INV_Misc_QuestionMark") or "Interface\\Buttons\\UI-GroupLoot-Pass-Up")
                local color = not gem.filled and C.DANGER or (gem.icon and C.POSITIVE or C.PURPLE)
                if gem.quality and gem.quality < 3 and gems and (gems.lowTierGems or 0) > 0 then color = C.WARNING end
                Inspector_UI_SetBorder(button, UC(color))
                if gem.link and not gem.icon then
                    local parsed = Inspector_ParseItemLink(gem.link)
                    if parsed then gemMetadataPending[parsed.itemId] = true end
                elseif gem.filled and not gem.link and type(GetItemGem) == "function" then unresolvedGems = true end
            else button.gemLink = nil; button:Hide() end
        end
    end
end
local gemEvents = CreateFrame("Frame", "InspectorGearIconEvents")
gemEvents:RegisterEvent("GET_ITEM_INFO_RECEIVED"); gemEvents:Hide()
local iconElapsed = 0
gemEvents:SetScript("OnEvent", function(_, _, itemID, success)
    if success ~= false and currentData and (unresolvedGems or gemMetadataPending[itemID]) then iconElapsed = 0; gemEvents:Show() end
end)
gemEvents:SetScript("OnUpdate", function(self, elapsed)
    iconElapsed = iconElapsed + elapsed
    if iconElapsed >= .1 then self:Hide(); if currentData and moduleRoot then UpdateGearEnhancements(currentData) end end
end)
local function BuildGear(parent)
    local f = Page(parent, "InspectorTab_Table")
    Text(f, "EQUIPMENT", 24, -2, 188, C.TEXT_SEC)
    Text(f, "iLvl", 220, -2, 30, C.TEXT_SEC)
    Text(f, "ENCHANT", 256, -2, 116, C.TEXT_SEC)
    Text(f, "GEMS", 380, -2, 76, C.TEXT_SEC)
    local rowH = Inspector_UI_IsComfortable() and 26 or 20
    f.scroll, f.content = Inspector_UI_MakeScrollFrame(f, { name = "InspectorGearScroll", x = 0, y = -22,
        w = W, h = parent:GetHeight() - 96, contentH = #Inspector_GSSlotIds * rowH })
    local detail = Inspector_UI_MakeCard(f, { name = "InspectorGearDetails", x = 0, y = -(parent:GetHeight() - 64), w = W, h = 64 })
    f.detailTitle = Text(detail, "Select equipment for audit details", 8, -5, W - 16, C.ACCENT)
    f.detailText = Text(detail, "Click a gear row to read its issues. Hover gem and enchant icons for item details.", 8, -22, W - 16, C.TEXT_SEC)
    f.detailText:SetWordWrap(true); f.detailText:SetHeight(38)
    local shortSlots = { [3] = "Shldr", [13] = "Trk 1", [14] = "Trk 2", [16] = "Main", [17] = "Off" }
    for i, id in ipairs(Inspector_GSSlotIds) do
        local slotID = id
        local row = CreateFrame("Button", "InspectorRow_" .. id, f.content)
        row:SetSize(W - 24, rowH - 1); row:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -(i - 1) * rowH)
        row.normalBG = i % 2 == 0 and C.BG_CARD or C.BG_DEEP
        Inspector_UI.ApplyBackdrop(row, row.normalBG, C.BG_DEEP)
        row.icon = row:CreateTexture(nil, "ARTWORK"); row.icon:SetSize(18, 18)
        row.icon:SetPoint("LEFT", row, "LEFT", 2, 0)
        row.slot = Text(row, shortSlots[id] or slotNames[id], 24, -3, 42, C.TEXT_MUTED)
        row.item = Text(row, "Empty", 68, -3, 148)
        row.ilvl = Text(row, "--", 220, -3, 30, C.TEXT_SEC)
        row.enchant = EnhancementIcon(row, "InspectorEnchant_" .. id, 256)
        row.enchantText = Text(row, "--", 278, -3, 98)
        row.gemButtons = {}
        for gem = 1, 4 do row.gemButtons[gem] = EnhancementIcon(row, "InspectorGem_" .. id .. "_" .. gem, 380 + (gem - 1) * 19); row.gemButtons[gem]:Hide() end
        row.status = Text(row, "", 459, -3, 27)
        row:SetScript("OnClick", function() selectedGearSlot = slotID; UpdateGearDetails() end)
        row:SetScript("OnEnter", ItemTooltip); row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        tableRows[id] = row
    end
    return f
end
local function BuildCharacter(parent)
    local f = Page(parent, "InspectorTab_Paperdoll")
    local model = CreateFrame("PlayerModel", "InspectorCharacterModel", f)
    model:SetSize(220, 310); model:SetPoint("TOP", f, "TOP", 0, -4)
    model:EnableMouse(true)
    model:SetScript("OnMouseWheel", function(self, delta) self:SetFacing((self:GetFacing() or 0) + delta * .3) end)
    model:EnableMouseWheel(true); f.model3D = model
    for side, slots in pairs(Inspector_SlotLayout) do
        for i, sd in ipairs(slots) do
            local slot = sd
            local btn = CreateFrame("Button", "InspectorPaperSlot_" .. slot.id, f)
            btn:SetSize(38, 34)
            if side == "bottom" then btn:SetPoint("TOPLEFT", f, "TOPLEFT", 183 + (i - 1) * 48, -316)
            else btn:SetPoint("TOPLEFT", f, "TOPLEFT", side == "left" and 50 or W - 88, -(i - 1) * 39) end
            Inspector_UI.ApplyBackdrop(btn)
            btn.icon = btn:CreateTexture(nil, "ARTWORK"); btn.icon:SetAllPoints(btn)
            btn.ilvl = Text(btn, "", 0, -22, 38, C.ACCENT)
            btn:SetScript("OnEnter", ItemTooltip); btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
            paperdollSlots[slot.id] = btn
        end
    end
    Text(f, "Mouse wheel: rotate. Hover equipment for details.", 40, -348, W - 80, C.TEXT_MUTED)
    return f
end
local function AchievementDate(item)
    if not item or not item.completed or not item.year or not item.month or not item.day then return "" end
    local year = tonumber(item.year) or 0
    return string.format("%04d-%02d-%02d", year < 100 and year + 2000 or year, item.month, item.day)
end
local function Status(snapshot, item)
    if not snapshot then return "Not checked", C.TEXT_MUTED end
    if snapshot.state == "loading" then return "Loading...", C.PURPLE end
    if snapshot.state ~= "ready" or not item or not item.known then return "Unavailable", C.WARNING end
    return item.completed and "Earned" or "Not earned", item.completed and C.POSITIVE or C.TEXT_MUTED
end
local function RefreshAchievementData(f)
    if type(Inspector_Achievements_Request) ~= "function" then
        f.stateFS:SetText("Achievement support has not loaded. Use /reload."); return
    end
    if not currentData then return end
    local unit = Inspector_ResolveAchievementUnit(currentData.guid, currentData.unitToken, true)
    if not unit then f.stateFS:SetText("Target " .. currentData.playerName .. " to refresh."); return end
    Inspector_Achievements_Request(unit, true)
end
local function RefreshExperience() RefreshAchievementData(subTabs[3]) end
local milestoneStats = { lk = "lichking", lk_hc = "lichking_hc", halion = "halion", halion_hc = "halion_hc", toc = "toc_clears", togc = "togc_clears" }
local shortMilestones = { lk = "Lich King (N)", lk_hc = "Lich King (HC)", icc = "ICC full clear (N)", icc_hc = "ICC full clear (HC)",
    halion = "Halion (N)", halion_hc = "Halion (HC)", toc = "ToC full clear (N)", togc = "ToGC full clear (HC)" }
local statDefinitions = {}
for _, stat in ipairs(Inspector_RaidStatistics or {}) do statDefinitions[stat.key] = stat end
local function StatisticValue(snapshot, definition)
    if not definition then return "" end
    if not snapshot then return "Not checked" end
    if snapshot.state == "loading" then return "Loading..." end
    local item = snapshot.statistics and snapshot.statistics[definition.ids[experienceMode]]
    return item and item.known and (item.value .. " " .. definition.unit) or "Unavailable"
end
local function BuildExperience(parent)
    local f = Page(parent, "InspectorTab_Achievements")
    f.titleFS = Text(f, "Raid experience", 4, -4, W - 110, C.ACCENT)
    Inspector_UI_StyleHeading(f.titleFS, 13)
    f.refresh = Button(f, "InspectorRefreshAchievements", "Refresh", W - 86, 0, 86, RefreshExperience)
    f.stateFS = Text(f, "Inspect a player to check their raid record.", 4, -28, W - 8, C.TEXT_SEC)
    f.filter = Inspector_UI_MakeDropdown(f, { name = "InspectorExperienceRaid", x = 0, y = -48, w = W - 124,
        value = achievementFilter, options = {
            { value = "CRITICAL", label = "Key raid experience" }, { value = "ICC", label = "Icecrown Citadel" },
            { value = "RS", label = "Ruby Sanctum" }, { value = "TOC", label = "ToC - normal only" },
            { value = "TOGC", label = "ToGC - heroic only" }, { value = "OTHER", label = "Older raids" }, { value = "ALL", label = "All raids" },
        }, onChanged = function(value) achievementFilter = value; f.scroll:SetVerticalScroll(0); Inspector_Inspector_UpdateAchievements() end })
    f.modeButton = Button(f, "InspectorExperienceSize", "25 player", W - 112, -48, 112, function()
        experienceMode = experienceMode == 1 and 2 or 1
        f.modeButton:SetText(experienceMode == 1 and "10 player" or "25 player")
        Inspector_Inspector_UpdateAchievements()
    end)
    Text(f, "BOSS / MILESTONE", 4, -80, 260, C.TEXT_MUTED)
    Text(f, "STATUS / RECORD", 236, -80, 150, C.TEXT_MUTED)
    Text(f, "EARNED DATE", 395, -80, 110, C.TEXT_MUTED)
    f.scroll, f.content = Inspector_UI_MakeScrollFrame(f, { name = "InspectorAchievementScroll",
        x = 0, y = -100, w = W, h = parent:GetHeight() - 100, contentH = 1 })
    local function NewRow(name, label)
        local row = CreateFrame("Button", name, f.content); row:SetSize(W - 26, Inspector_UI_IsComfortable() and 27 or 22)
        Inspector_UI.ApplyBackdrop(row, C.BG_CARD, C.BG_DEEP)
        row.label = Text(row, label, 4, -4, 228)
        row.value = Text(row, "Not checked", 270, -4, 115)
        row.date = Text(row, "", 395, -4, 89, C.TEXT_SEC)
        return row
    end
    for _, milestone in ipairs(Inspector_RaidMilestones) do
        local m = milestone
        local row = NewRow("InspectorAchievementRow_" .. m.key, shortMilestones[m.key] or m.label)
        row.milestone = m; row.status, row.dates = {}, {}
        -- Both sizes remain available to reports/tooltips; display one at a time.
        for mode = 1, 2 do
            row.status[mode] = Text(row, "Not checked", 236, -4, 75)
            row.dates[mode] = Text(row, "", 395, -4, 89, C.TEXT_SEC)
        end
        row.value:Hide(); row.date:Hide()
        row.kills = Text(row, "", 314, -4, 77, C.TEXT_SEC)
        row:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:ClearLines()
            GameTooltip:AddLine(m.label); GameTooltip:AddLine(m.detail, .8, .8, .8, true)
            for mode, id in ipairs(m.ids) do
                local item = self.snapshot and self.snapshot.items[id]
                local status = Status(self.snapshot, item)
                GameTooltip:AddLine((mode == 1 and "10: " or "25: ") .. status .. " " .. AchievementDate(item))
            end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        table.insert(achievementRows, row)
    end
    for _, stat in ipairs(Inspector_RaidStatistics or {}) do
        local row = NewRow("InspectorStatisticRow_" .. stat.key, stat.label)
        row.statistic = stat
        row:SetScript("OnEnter", function(self)
            local item = self.snapshot and self.snapshot.statistics and self.snapshot.statistics[stat.ids[experienceMode]]
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:ClearLines()
            GameTooltip:AddLine(item and item.name or stat.label)
            GameTooltip:AddLine("Recorded kills. Difficulty follows the statistic's own label.", .8, .8, .8, true)
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave", function() GameTooltip:Hide() end)
        table.insert(statisticRows, row)
    end
    return f
end
function Inspector_Inspector_UpdateAchievements(snapshot)
    if not moduleRoot then return end
    if snapshot and (not currentData or snapshot.guid ~= currentData.guid) then return end
    snapshot = snapshot or (currentData and currentData.achievements)
    if currentData then currentData.achievements = snapshot end
    local f = subTabs[3]; if not f then return end
    f.filter:SetValue(achievementFilter)
    if currentData and Inspector_IsSelectedInspectGUID(currentData.guid) and not (snapshot and snapshot.state == "loading") then f.refresh:Enable() else f.refresh:Disable() end
    if snapshot and snapshot.state == "ready" then
        local ratio = string.format("%d/%d", snapshot.criticalDone, snapshot.criticalTotal)
        f.titleFS:SetText("Raid experience / " .. ratio .. " milestones")
        f.stateFS:SetText("Recorded boss kills and milestones / dates: YYYY-MM-DD")
    else
        local state = not currentData and "Not checked" or (snapshot and snapshot.state == "loading" and "Loading..." or "Unavailable")
        f.titleFS:SetText("Raid experience / " .. state)
        f.stateFS:SetText(snapshot and snapshot.message or "Inspect a player to check their raid record.")
    end
    local visible = 0
    local rowH = Inspector_UI_IsComfortable() and 28 or 23
    local function Matches(raid, critical)
        return achievementFilter == "ALL" or (achievementFilter == "CRITICAL" and critical)
            or achievementFilter == raid
    end
    local function Place(row, show)
        if show then
            row:ClearAllPoints(); row:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -visible * rowH)
            row.snapshot = snapshot; visible = visible + 1; row:Show()
        else row:Hide() end
    end
    local consumed = {}
    for _, row in ipairs(achievementRows) do
        local m = row.milestone
        if Matches(m.raid, m.critical) and milestoneStats[m.key] then consumed[milestoneStats[m.key]] = true end
    end
    for _, row in ipairs(statisticRows) do
        local s = row.statistic
        Place(row, Matches(s.raid, s.critical) and not consumed[s.key])
        row.value:SetText(StatisticValue(snapshot, s))
    end
    for _, row in ipairs(achievementRows) do
        local m = row.milestone; Place(row, Matches(m.raid, m.critical))
        row.kills:SetText(StatisticValue(snapshot, statDefinitions[milestoneStats[m.key]]))
        for mode, id in ipairs(m.ids) do
            local item = snapshot and snapshot.items[id]
            local value, color = Status(snapshot, item)
            row.status[mode]:SetText(value); row.status[mode]:SetTextColor(UC(color))
            row.dates[mode]:SetText(AchievementDate(item))
            if mode == experienceMode then row.status[mode]:Show(); row.dates[mode]:Show()
            else row.status[mode]:Hide(); row.dates[mode]:Hide() end
        end
    end
    f.content:SetHeight(math.max(1, visible * rowH))
    UpdateStatistics()
end

-- ============================================================
-- STATISTICS: every statistic from the achievement comparison, as in
-- Blizzard's comparison Statistics tab. Captured with Experience data.
-- ============================================================
local statsCategory, statsSearch = nil, ""
local statRowPool = {}
local STAT_ROW_H = 21
local function StatTooltip(self)
    if not self.entry then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:ClearLines()
    GameTooltip:AddLine(self.entry.name, 1, .83, .37, true)
    if self.categoryName then GameTooltip:AddLine(self.categoryName, .7, .7, .7, true) end
    GameTooltip:AddDoubleLine((currentData and currentData.playerName or "Target") .. ":", self.entry.value or "--", .9, .9, .9, 1, 1, 1)
    GameTooltip:AddDoubleLine("You:", self.entry.mine or "--", .9, .9, .9, 1, 1, 1)
    GameTooltip:Show()
end
local function StatRow(f, index)
    local row = statRowPool[index]
    if row then return row end
    row = CreateFrame("Button", "InspectorStatRow_" .. index, f.content); row:SetSize(W - 26, STAT_ROW_H - 1)
    Inspector_UI.ApplyBackdrop(row, C.BG_CARD, C.BG_DEEP)
    row.label = Text(row, "", 4, -4, 290)
    row.value = Text(row, "", 298, -4, 96); row.value:SetJustifyH("RIGHT")
    row.mine = Text(row, "", 398, -4, 82, C.TEXT_SEC); row.mine:SetJustifyH("RIGHT")
    row:SetScript("OnEnter", StatTooltip); row:SetScript("OnLeave", function() GameTooltip:Hide() end)
    statRowPool[index] = row
    return row
end
UpdateStatistics = function()
    local f = subTabs[5]; if not f then return end
    local snapshot = currentData and currentData.achievements
    if currentData and Inspector_IsSelectedInspectGUID(currentData.guid) and not (snapshot and snapshot.state == "loading") then
        f.refresh:Enable() else f.refresh:Disable() end
    f.themHeader:SetText(string.upper(currentData and currentData.playerName or "Target"))
    local data = snapshot and snapshot.allStatistics
    if data and f.optionsFor ~= data then
        f.optionsFor = data
        local options, valid = {}, false
        for _, category in ipairs(data.categories) do
            options[#options + 1] = { value = category.id, label = category.name }
            if category.id == statsCategory then valid = true end
        end
        if not valid then statsCategory = options[1] and options[1].value end
        f.filter:SetOptions(options)
    end
    f.filter:SetValue(statsCategory)
    if data then
        f.titleFS:SetText("Statistics / " .. data.total .. " recorded")
        f.stateFS:SetText(statsSearch ~= "" and ("Searching all categories for \"" .. statsSearch .. "\".")
            or "Values from the achievement comparison. Hover a row for details.")
    elseif not currentData then
        f.titleFS:SetText("Statistics"); f.stateFS:SetText("Inspect a player to load their statistics.")
    elseif snapshot and snapshot.state == "loading" then
        f.titleFS:SetText("Statistics / Loading..."); f.stateFS:SetText(snapshot.message or "Waiting for the comparison...")
    else
        f.titleFS:SetText("Statistics / Unavailable")
        f.stateFS:SetText(snapshot and snapshot.state ~= "ready" and snapshot.message
            or "Statistics are unavailable on this client. Refresh to try again.")
    end

    local count = 0
    local function Add(entry, categoryName)
        count = count + 1
        local row = StatRow(f, count)
        row:ClearAllPoints(); row:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -(count - 1) * STAT_ROW_H)
        if type(entry) == "string" then
            row.entry, row.categoryName = nil, nil
            row.label:SetText(entry); row.label:SetTextColor(UC(C.ACCENT))
            row.value:SetText(""); row.mine:SetText("")
            row:SetBackdropColor(UC(C.BG_SELECTED))
        else
            row.entry, row.categoryName = entry, categoryName
            row.label:SetText(entry.name); row.label:SetTextColor(UC(C.TEXT_PRIMARY))
            row.value:SetText(entry.value or "--"); row.mine:SetText(entry.mine or "--")
            row:SetBackdropColor(UC(count % 2 == 0 and C.BG_CARD or C.BG_DEEP))
        end
        row:Show()
    end
    if data then
        local needle = statsSearch ~= "" and string.lower(statsSearch) or nil
        local function Walk(category, path, showHeader)
            local matched = {}
            for _, stat in ipairs(category.stats) do
                if not needle or string.find(string.lower(stat.name), needle, 1, true) then matched[#matched + 1] = stat end
            end
            if showHeader and #matched > 0 then Add(path) end
            for _, stat in ipairs(matched) do Add(stat, path) end
            for _, child in ipairs(category.children) do Walk(child, path .. " / " .. child.name, true) end
        end
        for _, category in ipairs(data.categories) do
            if needle then Walk(category, category.name, true)
            elseif category.id == statsCategory then Walk(category, category.name, false) end
        end
    end
    for i = count + 1, #statRowPool do statRowPool[i]:Hide() end
    f.emptyFS:SetText(data and count == 0 and "No statistics match this search." or "")
    f.content:SetHeight(math.max(1, count * STAT_ROW_H))
end
local function BuildStatistics(parent)
    STAT_ROW_H = Inspector_UI_IsComfortable() and 27 or 21
    local f = Page(parent, "InspectorTab_Statistics")
    f.titleFS = Text(f, "Statistics", 4, -4, W - 110, C.ACCENT)
    Inspector_UI_StyleHeading(f.titleFS, 13)
    f.refresh = Button(f, "InspectorRefreshStatistics", "Refresh", W - 86, 0, 86, function() RefreshAchievementData(f) end)
    f.stateFS = Text(f, "Inspect a player to load their statistics.", 4, -28, W - 8, C.TEXT_SEC)
    f.filter = Inspector_UI_MakeDropdown(f, { name = "InspectorStatisticsCategory", x = 0, y = -48, w = 250, options = {},
        text = "Category", onChanged = function(value)
            statsCategory = value; f.scroll:SetVerticalScroll(0)
            if statsSearch ~= "" then f.search:SetText("") else UpdateStatistics() end
        end })
    f.search = Inspector_UI_MakeEditBox(f, { name = "InspectorStatisticsSearch", x = 258, y = -49, w = W - 258, h = 24,
        onChanged = function(self)
            local text = (self:GetText() or ""):match("^%s*(.-)%s*$")
            if self:GetText() == "" then f.searchHint:Show() else f.searchHint:Hide() end
            if text == statsSearch then return end
            statsSearch = text; f.scroll:SetVerticalScroll(0); UpdateStatistics()
        end })
    f.searchHint = Text(f.search, "Search all statistics...", 7, -6, W - 274, C.TEXT_MUTED)
    Text(f, "STATISTIC", 4, -80, 260, C.TEXT_MUTED)
    f.themHeader = Text(f, "TARGET", 298, -80, 96, C.TEXT_MUTED); f.themHeader:SetJustifyH("RIGHT")
    local you = Text(f, "YOU", 398, -80, 82, C.TEXT_MUTED); you:SetJustifyH("RIGHT")
    f.scroll, f.content = Inspector_UI_MakeScrollFrame(f, { name = "InspectorStatisticsScroll",
        x = 0, y = -100, w = W, h = parent:GetHeight() - 100, contentH = 1 })
    f.emptyFS = Text(f, "", 4, -106, W - 8, C.TEXT_MUTED)
    return f
end
local function BuildReport(parent)
    local f = Page(parent, "InspectorTab_Report")
    f.repCBs = {}
    Inspector_UI_StyleHeading(Text(f, "Report contents", 4, -4, 240, C.ACCENT), 13)
    for i, def in ipairs({ { "reportGS", "GearScore" }, { "reportIlvl", "Item level" }, { "reportSpec", "Spec" },
        { "reportPvP", "PvP pieces" }, { "reportEnchants", "Enchants" }, { "reportGems", "Sockets" },
        { "reportDetails", "Slot names" }, { "reportGroup", "Raid group" }, { "reportTier", "Tier sets" } }) do
        local key = def[1]
        f.repCBs[key] = Inspector_UI_MakeCheckBox(f, { name = "InspectorRepCB_" .. key, label = def[2],
            x = 4 + ((i - 1) % 3) * 166, y = -26 - math.floor((i - 1) / 3) * 25,
            dbTable = InspectorDB, dbKey = key, labelWidth = 140,
            onChanged = function() f.customDraft = false; RefreshReport() end })
    end
    local _, eb = Inspector_UI_MakeScrollEditBox(f, { name = "InspectorReportPreview", x = 0, y = -108, w = W, h = 126,
        onChanged = function(_, user)
            if user and currentData then f.customDraft, f.draftGUID = true, currentData.guid end
        end })
    f.previewBox = eb
    moduleRoot.sendButtons = {
        Button(f, "InspectorReportWhisper", "Whisper report", 0, -244, 154, function() Inspector_SendReport("WHISPER", eb:GetText()) end),
        Button(f, "InspectorReportGroup", "Post to group", 162, -244, 154, function() Inspector_SendReport("GROUP", eb:GetText()) end),
    }
    Button(f, "InspectorReportCopy", "Copy text", 324, -244, 88, function() eb:SetFocus(); eb:HighlightText() end)
    Button(f, "InspectorReportReset", "Reset report", 420, -244, 90, function() f.customDraft = false; RefreshReport() end)
    moduleRoot.btnReject = Button(f, "InspectorBtnReject", "Whisper rejection", 0, -280, 164, function() Inspector_RejectPlayer(false) end)
    moduleRoot.btnRejectKick = Button(f, "InspectorBtnRejectKick", "Reject & remove...", 172, -280, 164, function()
        if currentData then StaticPopup_Show("INSPECTOR_CONFIRM_REJECT_KICK", currentData.playerName, Inspector_GetRejectString(currentData), currentData) end
    end, "danger")
    Text(f, "Raid group", 4, -322, 85, C.TEXT_SEC)
    moduleRoot.groupBtns = {}
    for i = 1, 8 do
        local group = i
        moduleRoot.groupBtns[i] = Button(f, "InspectorGrpBtn" .. i, tostring(i), 90 + (i - 1) * 36, -316, 30,
            function() Inspector_MovePlayerToRaidGroup(group) end)
    end
    return f
end
function Inspector_Inspector_Build(parent)
    local root = CreateFrame("Frame", "InspectorModuleInspector", parent); root:SetAllPoints(parent); moduleRoot = root
    local header = Inspector_UI_MakeCard(root, { name = "InspectorTargetHeaderCard", x = 0, y = 0, w = W, h = 72 })
    root.classIcon = header:CreateTexture(nil, "ARTWORK"); root.classIcon:SetSize(18, 18)
    root.classIcon:SetPoint("TOPLEFT", header, "TOPLEFT", 8, -5)
    Inspector_UI_SetClassIcon(root.classIcon)
    root.nameFS = Text(header, "Select a player", 32, -7, 206, C.ACCENT)
    Inspector_UI_StyleHeading(root.nameFS, 13)
    root.infoFS = Text(header, "Gear, tier sets, and raid history", 8, -25, 230, C.TEXT_SEC)
    root.btnTarget = Button(header, "InspectorBtnTarget", "Inspect target", 8, -42, 112, function() Inspector_TryInspect("target", IsShiftKeyDown()) end, "primary")
    root.btnSelf = Button(header, "InspectorBtnSelf", "Self", 126, -42, 56, function() Inspector_TryInspect("player") end)
    root.btnRefresh = Button(header, "InspectorBtnRefresh", "Refresh", 188, -42, 76, function()
        local unit = currentData and Inspector_ResolveInspectUnit(currentData.guid, currentData.unitToken)
        if unit then Inspector_TryInspect(unit, true) else Inspector_SetStatus("Target the inspected player to refresh.") end
    end)
    root.btnReport = Button(header, "InspectorBtnReport", "Report", 270, -42, 72, Inspector_OpenReportDialog)
    for _, def in ipairs({ { "cardGS", 244, -7, 130 }, { "cardIlvl", 382, -7, 120 }, { "cardAudit", 244, -25, 258 } }) do
        local card = { valFS = Text(header, "--", def[2], def[3], def[4], C.TEXT_PRIMARY) }
        function card:SetCardValue(value) self.valFS:SetText(tostring(value or "--")) end
        root[def[1]] = card
    end
    root.tierCards = {}
    for index, tier in ipairs({ 9, 10 }) do
        local card = Inspector_UI_MakeCard(root, { name = "InspectorTierCard_" .. tier,
            x = (index - 1) * 259, y = -78, w = 251, h = 30, frameType = "Button" })
        Text(card, "TIER " .. tier, 8, -3, 48, C.ACCENT)
        card.countFS = Text(card, "Not checked", 60, -3, 183, C.TEXT_PRIMARY)
        card.bonusFS = Text(card, "Inspect a player to check set bonuses", 8, -16, 235, C.TEXT_MUTED)
        card:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:ClearLines(); GameTooltip:AddLine("Equipped Tier " .. tier)
            GameTooltip:AddLine(Inspector_GetTierDetails and Inspector_GetTierDetails(currentData and currentData.tierSets, tier)
                or "Restart the game client to load tier data.", .9, .9, .9, true)
            GameTooltip:Show()
        end)
        card:SetScript("OnLeave", function() GameTooltip:Hide() end)
        root.tierCards[tier] = card
    end
    -- Display order differs from ids so existing tab ids (Report = 4) stay stable.
    for position, def in ipairs({ { 1, "Gear" }, { 2, "Character" }, { 3, "Experience" }, { 5, "Statistics" }, { 4, "Report" } }) do
        local id = def[1]
        local btn = Button(root, "InspectorSubTabBtn_" .. id, def[2], (position - 1) * 103, -112, 97, function() SelectSubTab(id) end)
        Inspector_UI_StyleTab(btn, def[2], 10)
        btn.accentBar = btn:CreateTexture(nil, "OVERLAY"); btn.accentBar:SetTexture(UC(C.PURPLE))
        btn.accentBar:SetSize(95, 2); btn.accentBar:SetPoint("BOTTOM", btn, "BOTTOM", 0, 0)
        subTabBtns[id] = btn
    end
    local body = CreateFrame("Frame", "InspectorSubTabContainer", root)
    body:SetPoint("TOPLEFT", root, "TOPLEFT", 0, -142); body:SetSize(W, Inspector_UI.CONTENT_H - 142)
    subTabs[1], subTabs[2], subTabs[3], subTabs[4] = BuildGear(body), BuildCharacter(body), BuildExperience(body), BuildReport(body)
    subTabs[5] = BuildStatistics(body)
    Inspector_Inspector_EnableButton(true); SelectSubTab(1); Inspector_Inspector_UpdateAchievements()
    return root
end
function Inspector_Inspector_UpdateRaidGroups()
    if not moduleRoot or not currentData then return end
    local gt, group, _, counts = Inspector_GetRaidGroupInfo(currentData.playerName)
    local canManage = Inspector_Raid_CanManage and Inspector_Raid_CanManage()
    for i, btn in ipairs(moduleRoot.groupBtns) do
        btn:SetSelected(group == i)
        if gt == "Raid" and canManage and type(SetRaidSubgroup) == "function" and group ~= i and counts and counts[i] < 5 then btn:Enable() else btn:Disable() end
    end
end
function Inspector_UpdateDisplay(data)
    if not data then return end
    currentData = data
    if not moduleRoot then return end
    local f = moduleRoot
    f.nameFS:SetText(data.playerName or "Unknown")
    Inspector_UI_SetClassIcon(f.classIcon, data.playerClass)
    f.infoFS:SetText(string.format("%s %s / %s", tostring(data.playerLevel or "?"), data.playerClass or "", data.talentSpec or "Spec loading..."))
    data.tierSets = data.tierSets or (Inspector_CountTierPieces and Inspector_CountTierPieces(data.slotScores, data.playerClass))
    for _, tier in ipairs({ 9, 10 }) do
        local card, sets = f.tierCards[tier], data.tierSets and data.tierSets[tier]
        if sets then
            local bonuses, labels = {}, {}
            for id, count in pairs(sets.sets) do
                local def = Inspector_TierSets[id]
                labels[#labels + 1] = (def and def.label or "Set") .. ": " .. count
                if count >= 4 then bonuses[#bonuses + 1] = "2pc + 4pc" elseif count >= 2 then bonuses[#bonuses + 1] = "2pc" end
            end
            table.sort(labels)
            card.countFS:SetText(sets.count .. "/5 equipped" .. (#bonuses > 0 and (" / " .. table.concat(bonuses, ", ")) or ""))
            card.bonusFS:SetText(#labels > 0 and table.concat(labels, " / ") or "No pieces equipped")
            card.countFS:SetTextColor(UC(#bonuses > 0 and C.POSITIVE or C.TEXT_PRIMARY))
            Inspector_UI_SetBorder(card, UC(#bonuses > 0 and C.POSITIVE or C.BORDER_BASE))
        else card.countFS:SetText("Not checked"); card.bonusFS:SetText("Tier data unavailable") end
    end
    f.cardGS:SetCardValue(data.scoreAvailable and ("GS " .. tostring(data.gs or 0)) or "GS unavailable")
    f.cardIlvl:SetCardValue(string.format("iLvl %.1f", data.avgIlvl or 0))
    local missingEnchants, missingGems = data.missingEnchants or 0, data.missingGems or 0
    f.cardAudit:SetCardValue(data.isPartial and "Loading..." or ((missingEnchants + missingGems == 0)
        and (#ExtraGemIssues(data) > 0 and "Gems need attention" or "Enchants / sockets OK")
        or string.format("Missing: %d enchants / %d sockets", missingEnchants, missingGems)))
    for _, id in ipairs(Inspector_GSSlotIds) do
        local row, score = tableRows[id], data.slotScores and data.slotScores[id]
        local link = score and score.link
        local audit = data.auditData and data.auditData[id]
        local ench, gem = audit and audit.enchant, audit and audit.gems
        local pvp = data.pvpData and data.pvpData[id]
        row.link = link
        local name, _, quality, _, _, _, _, _, _, texture
        if link then name, _, quality, _, _, _, _, _, _, texture = GetItemInfo(link) end
        row.item:SetText(link and (name or "Loading...") or "Empty")
        row.item:SetTextColor(GetItemQualityColor(quality or 1))
        row.icon:SetTexture(texture); row.ilvl:SetText(score and score.itemLevel or "--")
        local issues = {}
        if pvp and pvp.isPvP then table.insert(issues, "PvP") end
        if ench and ench.missing then table.insert(issues, "Missing enchant") end
        if gem then
            if (gem.missing or 0) > 0 then table.insert(issues, gem.missing .. " empty sockets") end
            if gem.metaInactive then table.insert(issues, "Inactive meta") end
            if gem.missingBuckle then table.insert(issues, "Missing belt buckle") end
            if (gem.lowTierGems or 0) > 0 then table.insert(issues, "Low-tier gems") end
        end
        local pending = link and (not name or data.isPartial)
        row.status:SetText(link and (pending and "..." or (pvp and pvp.isPvP and "PvP" or (#issues > 0 and "!" or "OK"))) or "--")
        row.statusColor = not link and C.TEXT_MUTED or (pending and C.PURPLE or (pvp and pvp.isPvP and C.DANGER or (#issues > 0 and C.WARNING or C.POSITIVE)))
        row.detail = (not link and "Empty equipment slot" or (data.isPartial and "Audit still loading" or (#issues > 0 and table.concat(issues, ", ") or "No audit issues")))
            .. (ench and ench.enchantText and ("\n" .. ench.enchantText) or "") .. (gem and gem.gemText and (" / " .. gem.gemText) or "")
    end
    UpdateGearDetails()
    UpdateGearEnhancements(data)
    for id, btn in pairs(paperdollSlots) do
        local score = data.slotScores and data.slotScores[id]; btn.link = score and score.link
        btn.icon:SetTexture(btn.link and select(10, GetItemInfo(btn.link)) or "Interface\\Icons\\INV_Misc_QuestionMark")
        btn.ilvl:SetText(InspectorDB.showIlvl ~= false and score and score.itemLevel or "")
        local pvp = data.pvpData and data.pvpData[id]
        Inspector_UI_SetBorder(btn, UC(pvp and pvp.isPvP and InspectorDB.showPvPGlow ~= false and C.DANGER or C.BORDER_BASE))
    end
    UpdateCharacterModel()
    Inspector_Inspector_UpdateRaidGroups()
    Inspector_Inspector_UpdateAchievements(data.achievements)
    RefreshReport()
    Inspector_Inspector_EnableButton(InspectorState ~= "WAITING")
end
Inspector_Shell_RegisterModule({ key = "inspector", label = "Player inspection", icon = "Interface\\Icons\\INV_Misc_Spyglass_02",
    onCreate = Inspector_Inspector_Build, onShow = function() if currentData then Inspector_UpdateDisplay(currentData) end end })
