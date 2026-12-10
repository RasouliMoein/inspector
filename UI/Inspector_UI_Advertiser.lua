-- Two columns keep raid setup and all options visible without form scrolling.
local C, UC, W = Inspector_UI.C, Inspector_UI.UC, 880
local CW, GAP = 432, 16
local root, updating, detailClass = nil, false, nil
local inputs, checks, classes, specs, reserves = {}, {}, {}, {}, {}
local classNames = {}
for _, def in ipairs(Inspector_RecruitClasses) do classNames[def[1]] = def[2] end

local function Text(parent, text, x, y, width, color)
    local fs = Inspector_UI_MakeText(parent, nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y); fs:SetWidth(width)
    fs:SetJustifyH("LEFT"); fs:SetWordWrap(false); fs:SetTextColor(UC(color or C.TEXT_SEC)); fs:SetText(text)
    if color == C.ACCENT then Inspector_UI_StyleHeading(fs, 12) end
    return fs
end
local function Btn(parent, name, text, x, y, width, callback, variant)
    return Inspector_UI_MakeButton(parent, { name = name, text = text, x = x, y = y, w = width, h = 26, onClick = callback, variant = variant })
end
local function ClassIcon(button, class)
    local icon = button:CreateTexture(nil, "ARTWORK"); icon:SetSize(14, 14)
    icon:SetPoint("LEFT", button, "LEFT", 5, 0); Inspector_UI_SetClassIcon(icon, class)
    button.label:SetPoint("LEFT", button, "LEFT", 24, 0)
end
local function Place(frame, parent, y)
    frame:ClearAllPoints(); frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y)
end
local function Section(parent, name, height)
    local frame = CreateFrame("Frame", name, parent); frame:SetSize(CW, height)
    return frame
end
local function Changed()
    InspectorDB.ad.roles = Inspector_BuildRolesString()
    if root then root.copying = false end
    Inspector_Advertiser_UpdateUI()
end
local function Input(parent, key, label, x, y, width, number)
    if label then Text(parent, label, x, y, width) end
    local eb = Inspector_UI_MakeEditBox(parent, { name = "InspectorAdInput_" .. key, x = x, y = label and y - 18 or y, w = width, h = 26,
        onChanged = function(self, user)
            if updating or not user then return end
            local value = self:GetText()
            if number then value = math.max(30, math.min(3600, math.floor(tonumber(value) or 60))) end
            InspectorDB.ad[key] = value
            Changed()
        end })
    if number then eb:SetScript("OnEditFocusLost", function(self) self:SetText(tostring(InspectorDB.ad[key])); Inspector_UI_SetBorder(self, UC(C.BORDER_BASE)) end) end
    inputs[key] = eb; return eb
end
local function Check(parent, key, label, x, y)
    checks[key] = Inspector_UI_MakeCheckBox(parent, { name = "InspectorAdCheck_" .. key, label = label, x = x, y = y,
        dbTable = InspectorDB.ad, dbKey = key, onChanged = Changed })
    return checks[key]
end

local function RefreshChannelPicker()
    local options = Inspector_GetRecruitChannels()
    local width, y, joined, column = root.channelContent:GetWidth(), 0, false, 0
    for i, option in ipairs(options) do
        if option.section == "Joined channels" and not joined then
            y = math.ceil(column / 2) * 30 + 12
            root.joinedHeading:ClearAllPoints(); root.joinedHeading:SetPoint("TOPLEFT", root.channelContent, "TOPLEFT", 0, -y)
            y = y + 24; joined = true
        end
        local row = root.channelRows[i]
        if not row then
            row = CreateFrame("Frame", "InspectorRecruitChannelRow_" .. i, root.channelContent)
            row.check = Inspector_UI_MakeCheckBox(row, { name = "InspectorRecruitChannelCheck_" .. i, x = 0, y = 0,
                onChanged = function(self, selected)
                    InspectorDB.ad.chatDestinations[self.option.key] = selected and true or nil; Changed()
                end })
            row.status = Text(row, "", 0, -3, 136)
            row.check:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.option.label)
                if self.option.reason then GameTooltip:AddLine(self.option.reason, 1, .8, .4, true) end
                GameTooltip:Show()
            end)
            row.check:SetScript("OnLeave", function() GameTooltip:Hide() end)
            root.channelRows[i] = row
        end
        row:Show(); row:ClearAllPoints()
        local rowWidth
        if option.section == "Chat" then
            rowWidth = math.floor(width / 2) - 8
            row:SetPoint("TOPLEFT", root.channelContent, "TOPLEFT", (column % 2) * math.floor(width / 2), -math.floor(column / 2) * 30)
            column = column + 1; row.status:Hide()
        else
            rowWidth = width; row:SetPoint("TOPLEFT", root.channelContent, "TOPLEFT", 0, -y); y = y + 30
            row.status:ClearAllPoints(); row.status:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, -3)
            row.status:SetJustifyH("RIGHT"); row.status:SetText(option.available and "Joined" or option.reason); row.status:Show()
            row.status:SetTextColor(UC(option.available and C.TEXT_SEC or C.WARNING))
        end
        row:SetSize(rowWidth, 24)
        row.check.option = option
        local labelWidth = rowWidth - 24 - (option.section == "Joined channels" and 142 or 0)
        row.check:SetLabel(option.label, labelWidth); row.check.text:SetWidth(labelWidth); row.check.text:SetWordWrap(false)
        row.check.text:SetTextColor(UC(option.available and C.TEXT_PRIMARY or C.TEXT_MUTED))
        row.check:SetChecked(option.selected)
    end
    for i = #options + 1, #root.channelRows do root.channelRows[i]:Hide() end
    if not joined then
        y = math.ceil(column / 2) * 30 + 12
        root.joinedHeading:ClearAllPoints(); root.joinedHeading:SetPoint("TOPLEFT", root.channelContent, "TOPLEFT", 0, -y)
        root.emptyChannels:ClearAllPoints(); root.emptyChannels:SetPoint("TOPLEFT", root.channelContent, "TOPLEFT", 0, -y - 24)
        root.emptyChannels:Show(); y = y + 48
    else root.emptyChannels:Hide() end
    root.channelContent:SetHeight(y + 6)
    root.channelScroll:SetVerticalScroll(math.min(root.channelScroll:GetVerticalScroll(), root.channelScroll:GetVerticalScrollRange()))
    root.channelScroll:UpdateScrollChildRect()
end

local function Reflow()
    local ad, content = InspectorDB.ad, root.content
    local custom = Inspector_GetRecruitRaidSelection(ad) == "CUSTOM"
    if custom then root.customName:Show() else root.customName:Hide(); inputs.raidName:ClearFocus() end
    root.raidSection:SetHeight(custom and 134 or 80)
    local y = root.raidSection:GetHeight() + 10
    Place(root.needsHeader, content, y); y = y + 36
    local mode = Inspector_GetRecruitNeedsMode(ad)
    root.classSection:Hide(); root.allSection:Hide()
    root.classSection:SetHeight(detailClass and 134 or 88)
    if detailClass then root.classEditor:Show(); root.classHint:Hide()
    else root.classEditor:Hide(); root.classHint:Show() end
    if mode == "classes" then
        Place(root.classSection, content, y); root.classSection:Show(); y = y + root.classSection:GetHeight()
    elseif mode == "all" then
        Place(root.allSection, content, y); root.allSection:Show(); y = y + 30
    end
end

function Inspector_Advertiser_Build(parent)
    local ad = InspectorDB.ad
    Inspector_EnsureRecruitNeeds(ad)
    Inspector_EnsureRecruitChannels(ad)
    root = CreateFrame("Frame", "InspectorModuleAdvertiser", parent); root:SetAllPoints(parent)
    local extraH = Inspector_UI.CONTENT_H - 504
    root.setup = CreateFrame("Frame", "InspectorRecruitSetup", root)
    root.setup:SetSize(W, 324); Place(root.setup, root, 0)
    root.content = Section(root.setup, "InspectorRecruitSetupContent", root.setup:GetHeight()); Place(root.content, root.setup, 0)
    root.options = Section(root.setup, "InspectorRecruitOptions", root.setup:GetHeight())
    root.options:SetPoint("TOPLEFT", root.setup, "TOPLEFT", CW + GAP, 0)
    local content = root.content
    root.raidSection = Section(content, "InspectorRecruitRaidSection", 80); Place(root.raidSection, content, 0)
    local raidSection = root.raidSection
    Text(raidSection, "Raid", 0, -7, 150, C.ACCENT)
    local templateOptions = {}
    for i, preset in ipairs(Inspector_AdPresets) do templateOptions[#templateOptions + 1] = { value = i, label = preset.name } end
    root.presets = Inspector_UI_MakeDropdown(raidSection, { name = "InspectorRecruitPreset", menuParent = root, x = 168, y = 0, w = CW - 168,
        text = "Load template...", options = templateOptions, onChanged = function(index)
            for _, eb in pairs(inputs) do eb:ClearFocus() end
            root.pvEB:ClearFocus(); root.copying = false; Inspector_ApplyAdPreset(index)
        end })
    root.presets:SetTooltip("Templates replace raid details, requirements and recruitment needs. Your custom message draft is kept.")
    local raidOptions = {}
    for _, raid in ipairs(Inspector_RecruitRaids) do raidOptions[#raidOptions + 1] = { value = raid.key, label = raid.label } end
    Text(raidSection, "Raid", 0, -32, 218)
    Text(raidSection, "Size", 228, -32, 92)
    Text(raidSection, "Difficulty", 330, -32, CW - 330)
    root.raidPick = Inspector_UI_MakeDropdown(raidSection, { name = "InspectorRecruitRaid", menuParent = root, x = 0, y = -50, w = 218,
        options = raidOptions, onChanged = function(key) Inspector_SetRecruitRaid(key); Changed() end })
    root.sizePick = Inspector_UI_MakeDropdown(raidSection, { name = "InspectorRecruitSize", menuParent = root, x = 228, y = -50, w = 92,
        options = {}, onChanged = function(size)
            local key, mode = Inspector_GetRecruitRaidSelection(ad); Inspector_SetRecruitRaid(key, size, mode); Changed()
        end })
    root.modePick = Inspector_UI_MakeDropdown(raidSection, { name = "InspectorRecruitMode", menuParent = root, x = 330, y = -50, w = CW - 330,
        options = {}, onChanged = function(mode)
            local key = Inspector_GetRecruitRaidSelection(ad)
            if key == "TOC" or key == "TOGC" then key = mode == "HEROIC" and "TOGC" or "TOC" end
            Inspector_SetRecruitRaid(key, nil, mode); Changed()
        end })
    root.customName = Section(raidSection, "InspectorRecruitCustomName", 46); Place(root.customName, raidSection, 86)
    Input(root.customName, "raidName", "Custom raid name", 0, 0, CW)
    root.requirements = root.options
    Text(root.options, "Options", 0, -7, 150, C.ACCENT)
    Input(root.options, "minGS", "Minimum GearScore", 0, -34, 132)
    Input(root.options, "expReq", "Experience / achievement details", 146, -34, CW - 146)
    Check(root.options, "requireAchievement", "Achievement required", 0, -92)
    Check(root.options, "requireDiscord", "Discord required", 238, -92)
    checks.requireAchievement:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Ask applicants to link their raid achievement."); GameTooltip:Show()
    end)
    checks.requireAchievement:SetScript("OnLeave", function() GameTooltip:Hide() end)

    root.needsHeader = Section(content, "InspectorRecruitNeedsHeader", 28)
    Text(root.needsHeader, "Players needed", 0, -7, 154, C.ACCENT)
    root.clearNeeds = Btn(root.needsHeader, "InspectorRecruitClearNeeds", "Clear", 164, 0, 64, function()
        ad.selectedClasses, ad.selectedSpecs = {}, {}
        ad.roleNote = nil; detailClass = nil; Changed()
    end)
    root.clearNeeds:SetTooltip("Clear the selections in the current recruitment mode.")
    root.needsMode = Inspector_UI_MakeDropdown(root.needsHeader, { name = "InspectorRecruitNeedsMode", menuParent = root, x = 240, y = 0, w = CW - 240,
        options = { { value = "all", label = "Any role" }, { value = "classes", label = "Class or spec" } },
        onChanged = function(mode) ad.needsMode = mode; Changed() end })
    root.allSection = Section(content, "InspectorRecruitAllRoles", 30)
    Text(root.allSection, "Recruiting all classes and roles.", 0, -6, CW)

    root.classSection = Section(content, "InspectorRecruitClassNeeds", 88)
    for i, def in ipairs(Inspector_RecruitClasses) do
        local class, label = def[1], def[2]
        local button = Btn(root.classSection, "InspectorClass_" .. class, class == "DEATHKNIGHT" and "DK" or label,
            ((i - 1) % 5) * 88, -math.floor((i - 1) / 5) * 34, 80, function()
                detailClass = detailClass ~= class and class or nil
                Inspector_Advertiser_UpdateUI()
            end)
        button:SetTooltip("Click to choose " .. label .. " specializations.")
        ClassIcon(button, class)
        classes[class] = button
    end
    root.classHint = Text(root.classSection, "Click a class to choose its specs.", 0, -74, CW)
    root.classEditor = Section(root.classSection, "InspectorRecruitClassEditor", 64); Place(root.classEditor, root.classSection, 70)
    root.classTitle = Text(root.classEditor, "", 0, -7, CW - 128, C.TEXT_PRIMARY)
    root.clearClass = Btn(root.classEditor, "InspectorRecruitClearClass", "Clear class", CW - 112, 0, 112, function()
        if not detailClass then return end
        ad.selectedClasses[detailClass] = nil
        for key, spec in pairs(Inspector_RecruitSpecs) do if spec.class == detailClass then ad.selectedSpecs[key] = nil end end
        Changed()
    end)
    root.clearClass:SetTooltip("Remove this class and its specializations from recruitment.")
    root.anySpec = Btn(root.classEditor, "InspectorRecruitAnySpec", "Any spec", 0, -34, 80, function()
        if detailClass then Inspector_RecruitSelectClass(detailClass, not ad.selectedClasses[detailClass]); Changed() end
    end)
    for key, spec in pairs(Inspector_RecruitSpecs) do
        local specKey = key
        specs[key] = Btn(root.classEditor, "InspectorSpec_" .. key, spec.short, 88, -34, 80, function()
            Inspector_RecruitSelectSpec(specKey, not ad.selectedSpecs[specKey]); Changed()
        end)
        specs[key]:SetLabelColor(Inspector_UI_GetClassColor(spec.class))
        specs[key]:SetTooltip(spec.fullName or spec.short)
    end

    local more = root.options
    Text(more, "Loot reserves", 0, -126, CW, C.TEXT_PRIMARY)
    for i, def in ipairs({ { "bop", "BoE/Orbs/Plans" }, { "boe", "BoE" }, { "sfs", "Shards" }, { "primo", "Primo" } }) do
        local key = def[1]
        reserves[key] = Btn(more, "InspectorAdReserve_" .. key, def[2], (i - 1) * 110, -146, 102, function()
            ad.reserves[key] = not ad.reserves[key]; Changed()
        end)
    end
    Input(more, "customRes", "Other reserves (optional)", 0, -184, 208)
    Input(more, "roleNote", "Run note (optional)", 224, -184, 208)
    Check(more, "includeRoster", "Include roster count", 0, -242)
    Check(more, "autoStopOnFull", "Stop when group is full", 238, -242)
    Text(more, "Repeat every", 0, -279, 152)
    Input(more, "interval", nil, 164, -272, 92, true)
    Text(more, "seconds", 268, -279, 120)

    local preview = Inspector_UI_MakeCard(root, { name = "InspectorAdCardPreview", x = 0, y = -334, w = W, h = 114 + extraH })
    Text(preview, "Message", 10, -11, 86, C.ACCENT)
    root.messageMode = Inspector_UI_MakeDropdown(preview, { name = "InspectorAdMessageMode", x = 98, y = -5, w = 126,
        options = { { value = "generated", label = "Generated" }, { value = "custom", label = "Custom" } }, onChanged = function(mode)
            if mode == "custom" and (ad.customMessage or "") == "" then ad.customMessage = Inspector_FormatAdvertiserMessage() end
            ad.useCustomText = mode == "custom"; root.copying = false; root.pvEB:ClearFocus(); Inspector_Advertiser_UpdateUI()
        end })
    root.lengthFS = Text(preview, "", W - 264, -12, 168)
    root.copyButton = Btn(preview, "InspectorAdCopy", "Copy text", W - 90, -5, 80, function()
        root.copying = true
        updating = true
        root.pvEB:SetScrollText(Inspector_CleanChatMessage(Inspector_FormatAdvertiserMessage()))
        updating = false
        root.pvEB:SetFocus(); root.pvEB:HighlightText()
        root.messageHint:SetText("Press Ctrl+C to copy. Esc to return.")
    end)
    root.copyButton:SetTooltip("Select the outgoing message, then press Ctrl+C to copy it.")
    local _, eb = Inspector_UI_MakeScrollEditBox(preview, { name = "InspectorAdLivePreviewEB", x = 8, y = -37, w = W - 16, h = 50 + extraH,
        onChanged = function(self, user)
            if not user or updating then return end
            if not ad.useCustomText then
                -- Generated text stays stable when selected for copying.
                updating = true; self:SetScrollText(Inspector_CleanChatMessage(Inspector_FormatAdvertiserMessage())); updating = false
                root.messageHint:SetText("Choose Custom to edit your announcement.")
                return
            end
            ad.customMessage = self:GetText(); root.copying = false; Inspector_Advertiser_UpdateUI()
        end })
    root.pvEB = eb
    root.messageHint = Text(preview, "", 10, -95 - extraH, W - 20)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus(); root.copying = false; Inspector_Advertiser_UpdateUI() end)

    root.channelButton = Btn(root.options, "InspectorRecruitChannels", "Choose channels...", 184, 0, CW - 184, function()
        if root.channelPanel:IsShown() then root.channelPanel:Hide()
        else RefreshChannelPicker(); root.channelPanel:Show() end
    end)
    root.channelButton.label:SetJustifyH("LEFT")
    root.channelDismiss = CreateFrame("Button", nil, root); root.channelDismiss:SetAllPoints(root)
    root.channelDismiss:SetFrameStrata("DIALOG"); root.channelDismiss:SetFrameLevel(root:GetFrameLevel() + 39)
    root.channelDismiss:SetScript("OnClick", function() root.channelPanel:Hide() end); root.channelDismiss:Hide()
    root.channelPanel = Inspector_UI_MakeCard(root, { name = "InspectorRecruitChannelPanel", w = CW, h = 300 })
    root.channelPanel:SetPoint("TOPRIGHT", root.channelButton, "BOTTOMRIGHT", 0, -6)
    root.channelPanel:SetFrameStrata("DIALOG"); root.channelPanel:SetFrameLevel(root:GetFrameLevel() + 40)
    root.channelPanel:EnableMouse(true)
    Text(root.channelPanel, "Channels", 12, -13, CW - 112, C.ACCENT)
    Btn(root.channelPanel, "InspectorRecruitChannelsDone", "Done", CW - 80, -7, 68, function() root.channelPanel:Hide() end)
    Text(root.channelPanel, "Select where this announcement should go.", 12, -43, CW - 24)
    root.channelScroll, root.channelContent = Inspector_UI_MakeScrollFrame(root.channelPanel, { name = "InspectorRecruitChannelList",
        x = 12, y = -70, w = CW - 24, h = 218, contentH = 220 })
    root.channelContent:SetPoint("TOPLEFT", root.channelScroll, "TOPLEFT", 0, 0)
    root.channelRows = {}
    root.joinedHeading = Text(root.channelContent, "Joined channels", 0, 0, root.channelContent:GetWidth(), C.ACCENT)
    root.emptyChannels = Text(root.channelContent, "Join a channel in chat to add it here.", 0, 0, root.channelContent:GetWidth())
    root.channelPanel:SetScript("OnShow", function() root.channelDismiss:Show() end)
    root.channelPanel:SetScript("OnHide", function() root.channelDismiss:Hide() end)
    root.channelPanel:Hide()
    tinsert(UISpecialFrames, "InspectorRecruitChannelPanel")
    root.channelFS = Text(root.options, "", 0, -308, CW)
    root.sendButton = Btn(root, "InspectorAdSendNow", "Send once", 0, -(Inspector_UI.CONTENT_H - 30), 136, function()
        Inspector_BroadcastNow(); Inspector_Advertiser_UpdateUI()
    end, "primary")
    root.autoBtn = Btn(root, "InspectorAdAuto", "Start automatic", 144, -(Inspector_UI.CONTENT_H - 30), 158, function()
        if Inspector_IsAdvertising() then Inspector_StopAdTimer() else Inspector_StartAdTimer() end
        Inspector_Advertiser_UpdateUI()
    end)
    root.countdownFS = Text(root, "", 316, -(Inspector_UI.CONTENT_H - 23), W - 316, C.ACCENT)
    -- Tab follows the visible fields; the setup itself never scrolls.
    local function TabField(self)
        local fields = {}
        if Inspector_GetRecruitRaidSelection(ad) == "CUSTOM" then fields[#fields + 1] = inputs.raidName end
        fields[#fields + 1] = inputs.minGS
        for _, key in ipairs({ "expReq", "customRes", "roleNote", "interval" }) do fields[#fields + 1] = inputs[key] end
        if ad.useCustomText then fields[#fields + 1] = root.pvEB end
        for i, field in ipairs(fields) do
            if field == self then
                local direction = IsShiftKeyDown() and -1 or 1
                local nextField = fields[(i - 1 + direction) % #fields + 1]
                self:ClearFocus()
                nextField:SetFocus(); nextField:HighlightText(); return
            end
        end
        self:ClearFocus()
    end
    for _, field in pairs(inputs) do field:SetScript("OnTabPressed", TabField) end
    root.pvEB:SetScript("OnTabPressed", TabField)
    root:SetScript("OnHide", function()
        root.copying = false; root.pvEB:ClearFocus()
        root.channelPanel:Hide()
        for _, field in pairs(inputs) do field:ClearFocus() end
        for _, picker in ipairs({ root.presets, root.raidPick, root.sizePick, root.modePick, root.needsMode, root.messageMode }) do picker:CloseMenu() end
    end)
    for _, event in ipairs({ "CHANNEL_UI_UPDATE", "PLAYER_GUILD_UPDATE", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "PARTY_MEMBERS_CHANGED", "RAID_ROSTER_UPDATE" }) do root:RegisterEvent(event) end
    root:SetScript("OnEvent", function() if root:IsShown() then Inspector_Advertiser_UpdateUI() end end)
    Inspector_Advertiser_UpdateUI(); return root
end

local function MessageState()
    local valid, reason, clean, size, limit = Inspector_ValidateRecruitMessage(Inspector_FormatAdvertiserMessage())
    if valid and not InspectorDB.ad.useCustomText and Inspector_BuildRolesString() == "" then
        valid, reason = false, "Choose players to recruit, or select Any role."
    end
    return valid, reason, clean, size, limit
end
function Inspector_Advertiser_UpdatePreview()
    if not root or root.copying or (root.pvEB:HasFocus() and InspectorDB.ad.useCustomText) then return end
    local text = InspectorDB.ad.useCustomText and Inspector_FormatAdvertiserMessage() or Inspector_CleanChatMessage(Inspector_FormatAdvertiserMessage())
    if root.pvEB:GetText() ~= text then
        updating = true; root.pvEB:SetScrollText(text); updating = false
    end
end
function Inspector_Advertiser_UpdateCountdown()
    if not root then return end
    local valid = MessageState()
    local running = Inspector_IsAdvertising()
    local text = "Automatic: off"
    if running then
        local destinations = Inspector_GetRecruitDestinations()
        text = not valid and "Paused: fix message" or (#destinations == 0 and "Paused: no channel" or (InCombatLockdown() and "Paused: combat" or ("Next in " .. math.ceil(Inspector_GetAdCountdown()) .. "s")))
    end
    root.countdownFS:SetText(text)
    -- Roster changes also affect the outgoing text and its byte count.
    if not updating then Inspector_Advertiser_UpdateUI() end
end
function Inspector_Advertiser_UpdateUI()
    if not root or updating then return end
    local ad = InspectorDB.ad; updating = true
    for key, eb in pairs(inputs) do if not eb:HasFocus() then eb:SetText(tostring(ad[key] or "")) end end
    for key, cb in pairs(checks) do cb:SetChecked(ad[key] == true) end
    for key, button in pairs(reserves) do button:SetSelected(ad.reserves[key] == true) end
    local raid, mode = Inspector_GetRecruitRaidSelection(ad)
    root.raidPick:SetValue(raid)
    local sizes = raid == "CUSTOM" and { 5, 10, 25, 40 } or (raid == "DUNGEON" and { 5 } or { 10, 25 })
    local sizeOptions = {}; for _, size in ipairs(sizes) do sizeOptions[#sizeOptions + 1] = { value = size, label = size .. " players" } end
    root.sizePick:SetOptions(sizeOptions); root.sizePick:SetValue(ad.maxSize)
    local modes = { { value = "NORMAL", label = "Normal" }, { value = "HEROIC", label = "Heroic" } }
    if raid == "DUNGEON" then modes = { modes[2] } elseif raid == "VOA" or raid == "ULDUAR" or raid == "NAXX" then modes = { modes[1] } end
    if raid == "CUSTOM" then modes = { { value = mode, label = "As named" } } end
    root.modePick:SetOptions(modes); root.modePick:SetValue(mode)
    if #modes == 1 then root.modePick:Disable() else root.modePick:Enable() end
    root.presets.value = nil; root.presets:SetText("Load template...")
    root.needsMode:SetValue(Inspector_GetRecruitNeedsMode(ad))
    if ad.needsMode == "all" then root.clearNeeds:Hide() else root.clearNeeds:Show() end
    for class, button in pairs(classes) do
        local narrow = false
        for key, spec in pairs(Inspector_RecruitSpecs) do if spec.class == class and ad.selectedSpecs[key] then narrow = true end end
        button:SetSelected(ad.selectedClasses[class] == true or narrow); button:SetLabelColor(Inspector_UI_GetClassColor(class))
    end
    local count = 0
    for _, group in ipairs(Inspector_RecruitGroups) do for _, key in ipairs(group.specs) do
        local spec, button = Inspector_RecruitSpecs[key], specs[key]
        if spec.class == detailClass then
            button:ClearAllPoints(); button:SetPoint("TOPLEFT", root.classEditor, "TOPLEFT", 88 + count * 88, -34)
            button:SetSelected(ad.selectedSpecs[key] == true); button:Show(); count = count + 1
        else button:Hide() end
    end end
    root.classTitle:SetText(detailClass and (classNames[detailClass] .. " specs") or "")
    root.anySpec:SetSelected(ad.selectedClasses[detailClass] == true)
    local hasClassSelection = ad.selectedClasses[detailClass] == true
    for key, spec in pairs(Inspector_RecruitSpecs) do if spec.class == detailClass and ad.selectedSpecs[key] then hasClassSelection = true end end
    if hasClassSelection then root.clearClass:Enable() else root.clearClass:Disable() end
    Reflow()
    root.messageMode:SetValue(ad.useCustomText and "custom" or "generated")
    local valid, reason, clean, size, limit = MessageState()
    root.lengthFS:SetText(string.format("%d / %d bytes", size, limit))
    root.lengthFS:SetTextColor(UC(valid and C.TEXT_SEC or C.DANGER))
    root.messageHint:SetText(reason or (root.copying and "Press Ctrl+C to copy. Esc to return." or (ad.useCustomText and "Custom text. Setup changes apply to Generated only." or "One message per channel. Choose Custom to edit.")))
    root.messageHint:SetTextColor(UC(valid and C.TEXT_SEC or C.DANGER))
    if clean ~= "" then root.copyButton:Enable() else root.copyButton:Disable() end
    local destinations, missing = Inspector_GetRecruitDestinations(ad)
    local labels = {}
    for _, channel in ipairs(destinations) do labels[#labels + 1] = channel.label end
    for _, channel in ipairs(missing) do labels[#labels + 1] = channel.label end
    local summary = table.concat(labels, ", ")
    root.channelButton:SetText(#labels == 0 and "Choose channels..." or ("Channels: " .. (#summary > 21 and (#labels .. " selected") or summary)))
    root.channelButton:SetTooltip(#labels > 0 and summary or "Select chat destinations and joined channels.")
    local channelText = #destinations > 0 and (#destinations .. " channel" .. (#destinations == 1 and " ready" or "s ready")) or "No channels ready."
    if #missing > 0 then channelText = channelText .. " / " .. #missing .. " unavailable (open Channels)" end
    root.channelFS:SetText(channelText)
    root.channelFS:SetTextColor(UC(#missing > 0 and C.WARNING or C.TEXT_SEC))
    if root.channelPanel:IsShown() then RefreshChannelPicker() end
    local running = Inspector_IsAdvertising()
    root.autoBtn:SetText(running and "Stop automatic" or "Start automatic"); root.autoBtn:SetVariant(running and "danger" or "secondary")
    if valid and #destinations > 0 then root.sendButton:Enable() else root.sendButton:Disable() end
    if running or (valid and #destinations > 0 and not InCombatLockdown()) then root.autoBtn:Enable() else root.autoBtn:Disable() end
    Inspector_Advertiser_UpdateCountdown()
    updating = false; Inspector_Advertiser_UpdatePreview()
end
Inspector_UpdateAdvertiserUI, Inspector_UpdateAdvertiserCountdown = Inspector_Advertiser_UpdateUI, Inspector_Advertiser_UpdateCountdown
Inspector_Shell_RegisterModule({ key = "advertiser", label = "Recruitment", width = W + 20, onCreate = Inspector_Advertiser_Build, onShow = Inspector_Advertiser_UpdateUI })
