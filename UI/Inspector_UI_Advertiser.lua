-- Recruitment: routine choices on Compose; channels and reserves in Options.
local C, UC, W = Inspector_UI.C, Inspector_UI.UC, Inspector_UI.CONTENT_W
local root, updating, detailClass, activePage = nil, false, "MAGE", 1
local pages, tabs, inputs, checks, classes, specs, roleLabels, reserves = {}, {}, {}, {}, {}, {}, {}, {}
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
local function Changed()
    InspectorDB.ad.useCustomText = false
    InspectorDB.ad.roles = Inspector_BuildRolesString()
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
            if key == "raidName" then InspectorDB.ad.raidKey = "CUSTOM" end
            if key ~= "interval" and key ~= "globalChannel" then InspectorDB.ad.useCustomText = false end
            Inspector_Advertiser_UpdateUI()
        end })
    if number then eb:SetScript("OnEditFocusLost", function(self) self:SetText(tostring(InspectorDB.ad[key])); Inspector_UI_SetBorder(self, UC(C.BORDER_BASE)) end) end
    inputs[key] = eb; return eb
end
local function Check(parent, key, label, x, y)
    checks[key] = Inspector_UI_MakeCheckBox(parent, { name = "InspectorAdCheck_" .. key, label = label, x = x, y = y,
        dbTable = InspectorDB.ad, dbKey = key, onChanged = function()
            if key == "requireDiscord" or key == "includeRoster" then Changed() else Inspector_Advertiser_UpdateUI() end
        end })
end
local function SelectPage(id)
    activePage = id
    for i, page in ipairs(pages) do if i == id then page:Show() else page:Hide() end; tabs[i]:SetSelected(i == id) end
end
function Inspector_Advertiser_Build(parent)
    local ad = InspectorDB.ad
    root = CreateFrame("Frame", "InspectorModuleAdvertiser", parent); root:SetAllPoints(parent)
    for i, label in ipairs({ "Compose announcement", "Options & templates" }) do
        local id = i
        tabs[i] = Btn(root, "InspectorRecruitTab_" .. i, label, (i - 1) * 259, 0, 251, function() SelectPage(id) end)
        Inspector_UI_StyleTab(tabs[i], label, 11)
        pages[i] = CreateFrame("Frame", "InspectorRecruitPage_" .. i, root)
        pages[i]:SetSize(W, 326); pages[i]:SetPoint("TOPLEFT", root, "TOPLEFT", 0, -36)
    end
    local compose, options = pages[1], pages[2]
    Text(compose, "Raid / type a name or use the arrow", 0, 0, 248)
    local raidOptions = {}
    for _, raid in ipairs(Inspector_RecruitRaids) do raidOptions[#raidOptions + 1] = { value = raid.key, label = raid.label } end
    root.raidPick = Inspector_UI_MakeDropdown(compose, { name = "InspectorRecruitRaid", x = 0, y = -18, w = 248,
        options = raidOptions, onChanged = function(key) inputs.raidName:ClearFocus(); Inspector_SetRecruitRaid(key); Inspector_Advertiser_UpdateUI() end })
    root.raidPick.label:Hide()
    inputs.raidName = Input(compose, "raidName", nil, 0, -18, 218)
    inputs.raidName:SetFrameLevel(root.raidPick:GetFrameLevel() + 2)
    Text(compose, "Size", 258, 0, 108)
    root.sizePick = Inspector_UI_MakeDropdown(compose, { name = "InspectorRecruitSize", x = 258, y = -18, w = 108,
        options = { { value = 5, label = "5 players" }, { value = 10, label = "10 players" }, { value = 25, label = "25 players" }, { value = 40, label = "40 players" } },
        onChanged = function(size)
            inputs.raidName:ClearFocus()
            local key, mode = Inspector_GetRecruitRaidSelection(ad)
            Inspector_SetRecruitRaid(key, size, mode); Inspector_Advertiser_UpdateUI()
        end })
    Text(compose, "Difficulty", 376, 0, 134)
    root.modePick = Inspector_UI_MakeDropdown(compose, { name = "InspectorRecruitMode", x = 376, y = -18, w = 134,
        options = { { value = "NORMAL", label = "Normal" }, { value = "HEROIC", label = "Heroic" } },
        onChanged = function(mode)
            inputs.raidName:ClearFocus()
            local key = Inspector_GetRecruitRaidSelection(ad)
            if key == "TOC" or key == "TOGC" then key = mode == "HEROIC" and "TOGC" or "TOC" end
            Inspector_SetRecruitRaid(key, nil, mode); Inspector_Advertiser_UpdateUI()
        end })
    Input(compose, "minGS", "Minimum GearScore", 0, -54, 248)
    Input(compose, "expReq", "Experience requirement (optional)", 258, -54, 252)
    for i, group in ipairs(Inspector_RecruitGroups) do
        local key, x = group.key, (i - 1) * 129
        Text(compose, ({ tank = "Tanks", heal = "Healers", mdps = "Melee DPS", rdps = "Ranged DPS" })[key], x, -110, 123, C.TEXT_PRIMARY)
        Btn(compose, "InspectorRoleMinus_" .. key, "-", x, -130, 30, function() ad.roleCounts[key] = math.max(0, (tonumber(ad.roleCounts[key]) or 0) - 1); Changed() end)
        roleLabels[key] = Text(compose, "0", x + 47, -136, 30, C.ACCENT)
        Btn(compose, "InspectorRolePlus_" .. key, "+", x + 87, -130, 30, function() ad.roleCounts[key] = math.min(40, (tonumber(ad.roleCounts[key]) or 0) + 1); Changed() end)
    end
    Text(compose, "Wanted classes / select for any specialization", 0, -176, 410, C.ACCENT)
    Btn(compose, "InspectorRecruitClearNeeds", "Clear needs", 414, -168, 96, function()
        ad.selectedClasses, ad.selectedSpecs, ad.roleCounts, ad.roleNote = {}, {}, {}, nil; Changed()
    end)
    for i, def in ipairs(Inspector_RecruitClasses) do
        local class, label = def[1], def[2]
        classes[class] = Btn(compose, "InspectorClass_" .. class, class == "DEATHKNIGHT" and "D. Knight" or label,
            ((i - 1) % 5) * 103, -200 - math.floor((i - 1) / 5) * 34, 98, function()
                Inspector_RecruitSelectClass(class, not ad.selectedClasses[class]); Inspector_Advertiser_UpdateUI()
            end)
        classes[class]:SetTooltip("Toggle recruitment for any specialization of this class. Use Specializations below to refine your needs.")
        local icon = classes[class]:CreateTexture(nil, "ARTWORK"); icon:SetSize(16, 16)
        icon:SetPoint("LEFT", classes[class], "LEFT", 5, 0); Inspector_UI_SetClassIcon(icon, class)
        classes[class].label:SetPoint("LEFT", classes[class], "LEFT", 25, 0)
    end
    root.detailFS = Text(compose, "Specializations:", 0, -274, 100, C.TEXT_PRIMARY)
    local classOptions = {}
    for _, def in ipairs(Inspector_RecruitClasses) do classOptions[#classOptions + 1] = { value = def[1], label = def[2] } end
    root.specClassPick = Inspector_UI_MakeDropdown(compose, { name = "InspectorRecruitSpecClass", x = 103, y = -266, w = 201, h = 24,
        value = detailClass, options = classOptions, onChanged = function(class) detailClass = class; Inspector_Advertiser_UpdateUI() end })
    root.anySpec = Btn(compose, "InspectorRecruitAnySpec", "Any spec", 0, -296, 98, function()
        Inspector_RecruitSelectClass(detailClass, true); Inspector_Advertiser_UpdateUI()
    end)
    for _, group in ipairs(Inspector_RecruitGroups) do for _, key in ipairs(group.specs) do
        local specKey, spec = key, Inspector_RecruitSpecs[key]
        specs[key] = Btn(compose, "InspectorSpec_" .. key, spec.short, 103, -296, 98, function()
            Inspector_RecruitSelectSpec(specKey, not ad.selectedSpecs[specKey]); Inspector_Advertiser_UpdateUI()
        end)
    end end
    Text(options, "Load a template (replaces raid and needs)", 0, 0, W)
    local templateOptions = {}
    for i, preset in ipairs(Inspector_AdPresets) do templateOptions[#templateOptions + 1] = { value = i, label = preset.name } end
    root.presets = Inspector_UI_MakeDropdown(options, { name = "InspectorRecruitPreset", x = 0, y = -18, w = W, text = "Load a raid template...",
        options = templateOptions, onChanged = function(index)
            for _, eb in pairs(inputs) do eb:ClearFocus() end; root.pvEB:ClearFocus(); Inspector_ApplyAdPreset(index)
        end })
    Text(options, "Send to", 0, -60, W, C.ACCENT)
    Check(options, "sendYell", "Yell", 0, -84); Check(options, "sendTrade", "Trade", 172, -84); Check(options, "sendGlobal", "Global channel", 344, -84)
    Input(options, "globalChannel", "Global channel name", 0, -112, 310)
    Input(options, "interval", "Interval (30-3600 seconds)", 320, -112, 190, true)
    Text(options, "Loot reserves", 0, -164, W, C.ACCENT)
    for i, def in ipairs({ { "bop", "BoE/Orbs/Plans" }, { "boe", "BoE" }, { "sfs", "Shards" }, { "primo", "Primo" } }) do
        local key = def[1]
        reserves[key] = Btn(options, "InspectorAdReserve_" .. key, def[2], (i - 1) * 129, -184, 123, function()
            ad.reserves[key] = not ad.reserves[key]; Changed()
        end)
    end
    Input(options, "customRes", "Other reserves (optional)", 0, -220, W)
    Check(options, "requireDiscord", "Discord required", 0, -274)
    Check(options, "includeRoster", "Include roster count", 258, -274)
    Check(options, "autoStopOnFull", "Stop automatically when the group is full", 0, -306)
    local extraH = Inspector_UI.CONTENT_H - 504
    local preview = Inspector_UI_MakeCard(root, { name = "InspectorAdCardPreview", x = 0, y = -370, w = W, h = 90 + extraH })
    root.pvStatus = Text(preview, "Announcement", 8, -6, W - 132, C.ACCENT)
    Btn(preview, "InspectorAdRevertBtn", "Use generated", W - 120, -2, 112, function()
        ad.useCustomText, ad.customMessage = false, ""; root.pvEB:ClearFocus(); Inspector_Advertiser_UpdateUI()
    end)
    local _, eb = Inspector_UI_MakeScrollEditBox(preview, { name = "InspectorAdLivePreviewEB", x = 6, y = -31, w = W - 12, h = 53 + extraH,
        onChanged = function(self, user) if user and not updating then ad.useCustomText = true; ad.customMessage = self:GetText(); Inspector_Advertiser_UpdateUI() end end })
    root.pvEB = eb
    Inspector_UI_LinkEditBoxes({ inputs.raidName, inputs.minGS, inputs.expReq, eb })
    Inspector_UI_LinkEditBoxes({ inputs.globalChannel, inputs.interval, inputs.customRes })
    root.sendButton = Btn(root, "InspectorAdSendNow", "Send once", 0, -470 - extraH, 150, function() Inspector_BroadcastNow() end, "primary")
    root.autoBtn = Btn(root, "InspectorAdAuto", "Start automatic", 158, -470 - extraH, 160, function()
        if Inspector_IsAdvertising() then Inspector_StopAdTimer() else Inspector_StartAdTimer() end
        Inspector_Advertiser_UpdateUI()
    end)
    root.countdownFS = Text(root, "", 330, -477 - extraH, W - 330, C.ACCENT)
    SelectPage(activePage); Inspector_Advertiser_UpdateUI(); return root
end
function Inspector_Advertiser_UpdatePreview()
    if not root or (root.pvEB:HasFocus() and InspectorDB.ad.useCustomText) then return end
    updating = true; root.pvEB:SetScrollText(Inspector_FormatAdvertiserMessage()); updating = false
end
function Inspector_Advertiser_UpdateCountdown()
    if not root then return end
    local ad = InspectorDB.ad
    root.countdownFS:SetText(Inspector_IsAdvertising() and (InCombatLockdown() and "Paused: combat" or ("Next in " .. math.ceil(Inspector_GetAdCountdown()) .. "s"))
        or ((ad.sendYell or ad.sendTrade or ad.sendGlobal) and "Automatic: off" or "Choose a channel"))
end
function Inspector_Advertiser_UpdateUI()
    if not root then return end
    local ad = InspectorDB.ad; updating = true
    for key, eb in pairs(inputs) do if not eb:HasFocus() then eb:SetText(tostring(ad[key] or "")) end end
    for key, cb in pairs(checks) do cb:SetChecked(ad[key] == true) end
    for key, button in pairs(reserves) do button:SetSelected(ad.reserves[key] == true) end
    for key, fs in pairs(roleLabels) do fs:SetText(tostring(ad.roleCounts[key] or 0)) end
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
    root.presets.value = nil; root.presets:SetText("Load a raid template...")
    for class, button in pairs(classes) do
        local narrow = false
        for key, spec in pairs(Inspector_RecruitSpecs) do if spec.class == class and ad.selectedSpecs[key] then narrow = true end end
        button:SetSelected(ad.selectedClasses[class] == true or narrow); button:SetLabelColor(Inspector_UI_GetClassColor(class))
    end
    local count = 0
    for _, group in ipairs(Inspector_RecruitGroups) do for _, key in ipairs(group.specs) do
        local spec, button = Inspector_RecruitSpecs[key], specs[key]
        if spec.class == detailClass then
            button:ClearAllPoints(); button:SetPoint("TOPLEFT", pages[1], "TOPLEFT", 103 + count * 103, -296)
            button:SetSelected(ad.selectedSpecs[key] == true); button:Show(); count = count + 1
        else button:Hide() end
    end end
    root.specClassPick:SetValue(detailClass)
    root.anySpec:SetSelected(ad.selectedClasses[detailClass] == true)
    local running = Inspector_IsAdvertising()
    root.autoBtn:SetText(running and "Stop automatic" or "Start automatic"); root.autoBtn:SetVariant(running and "danger" or "secondary")
    local hasChannels = ad.sendYell or ad.sendTrade or ad.sendGlobal
    if hasChannels then root.sendButton:Enable() else root.sendButton:Disable() end
    if running or (hasChannels and not InCombatLockdown()) then root.autoBtn:Enable() else root.autoBtn:Disable() end
    local cur, max = Inspector_GetGroupCounts()
    root.pvStatus:SetText(string.format("%s / %d/%d players", ad.useCustomText and "Custom announcement" or "Generated announcement", cur, max))
    updating = false; Inspector_Advertiser_UpdatePreview(); Inspector_Advertiser_UpdateCountdown()
end
Inspector_UpdateAdvertiserUI, Inspector_UpdateAdvertiserCountdown = Inspector_Advertiser_UpdateUI, Inspector_Advertiser_UpdateCountdown
Inspector_Shell_RegisterModule({ key = "advertiser", label = "Recruitment", onCreate = Inspector_Advertiser_Build, onShow = Inspector_Advertiser_UpdateUI })
