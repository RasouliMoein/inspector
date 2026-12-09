-- All eight groups (40 members) in the same compact window, without scrolling.
local C, UC = Inspector_UI.C, Inspector_UI.UC
local W = Inspector_UI.CONTENT_W
local root, selected, swapMode
local groups = {}
local function Text(parent, text, x, y, width, color)
    local fs = Inspector_UI_MakeText(parent, nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y); fs:SetWidth(width)
    fs:SetJustifyH("LEFT"); fs:SetWordWrap(false); fs:SetTextColor(UC(color or C.TEXT_SEC)); fs:SetText(text)
    return fs
end
local function SelectMember(member)
    if swapMode and selected then
        if Inspector_Raid_SwapMembers(selected, member) then swapMode = false end
    else
        selected = { guid = member.guid, name = member.name }
    end
    Inspector_Raid_UpdateUI()
end
local function MoveTo(group)
    if selected and not swapMode then Inspector_Raid_MoveMember(selected, group) end
end
function Inspector_Raid_UpdateUI()
    if not root or not root:IsShown() then return end
    local roster = Inspector_Raid_GetRoster()
    local member = Inspector_Raid_FindMember(roster, selected)
    if not member and roster.complete then selected, swapMode = nil, false end
    local allowed, reason = Inspector_Raid_CanManage(roster)
    local canMove = allowed and type(SetRaidSubgroup) == "function"
    local canSwap = allowed and type(SwapRaidSubgroup) == "function"
    if not allowed then swapMode = false end
    root.stateFS:SetText(allowed and (roster.count .. "/40 members / group management ready") or reason)
    root.stateFS:SetTextColor(UC(allowed and C.TEXT_SEC or C.WARNING))
    root.selectedFS:SetText(member and ((swapMode and "Swap: " or "Selected: ") .. member.name .. " / G" .. member.group) or "Select a raid member")
    root.swapButton:SetText(swapMode and "Cancel swap" or "Swap...")
    root.swapButton:SetSelected(swapMode == true)
    if member and canSwap then root.swapButton:Enable() else root.swapButton:Disable() end
    if selected then root.clearButton:Enable() else root.clearButton:Disable() end
    root.hintFS:SetText(swapMode and "Choose a player in another group to complete the swap."
        or "Select a player, then a group header or empty slot. Swap works in full groups.")
    for group, card in ipairs(groups) do
        local list = roster.groups[group]
        card.header:SetText(string.format("Group %d   %d/5", group, #list))
        local destination = member and canMove and not swapMode and member.group ~= group and #list < 5
        if destination then card.header:Enable() else card.header:Disable() end
        card.header:SetSelected(member ~= nil and member.group == group)
        for i, button in ipairs(card.members) do
            local entry = list[i]; button.member = entry
            if entry then
                local prefix = entry.rank == 2 and "L " or (entry.rank == 1 and "A " or "")
                button:SetText(prefix .. entry.name .. (not entry.online and " [off]" or ""))
                Inspector_UI_SetClassIcon(button.classIcon, entry.class); button.classIcon:Show()
                button:SetSelected(member ~= nil and member.index == entry.index)
                button:Enable()
                local color = Inspector_UI_GetClassColor(entry.class)
                button:SetLabelColor(entry.online and color or C.TEXT_MUTED)
            else
                button:SetText("Empty slot"); button:SetSelected(false); button:SetLabelColor(C.TEXT_MUTED); button.classIcon:Hide()
                if destination then button:Enable() else button:Disable() end
            end
        end
    end
end
function Inspector_Raid_Build(parent)
    root = CreateFrame("Frame", "InspectorModuleRaid", parent); root:SetAllPoints(parent)
    root.stateFS = Text(root, "Join a raid to arrange groups.", 0, -4, W - 90)
    Inspector_UI_MakeButton(root, { name = "InspectorRaidRefresh", text = "Refresh", x = W - 82, y = 0, w = 82, h = 22,
        onClick = function() Inspector_Raid_OnRosterChanged() end })
    local cardW = (W - 8) / 2
    local grid, startY, cardH, cardStep, headerH, memberH, memberStep, memberY = root, -28, 102, 106, 18, 15, 16, -21
    if Inspector_UI_IsComfortable() then
        root.scroll, root.content = Inspector_UI_MakeScrollFrame(root, { name = "InspectorRaidScroll", x = 0, y = -28,
            w = W, h = Inspector_UI.CONTENT_H - 88, contentH = 4 * 162 - 8 })
        grid, startY, cardW = root.content, 0, (W - 32) / 2
        cardH, cardStep, headerH, memberH, memberStep, memberY = 154, 162, 22, 24, 25, -27
    end
    for group = 1, 8 do
        local destination = group
        local card = Inspector_UI_MakeCard(grid, { name = "InspectorRaidGroup_" .. group,
            x = ((group - 1) % 2) * (cardW + 8), y = startY - math.floor((group - 1) / 2) * cardStep, w = cardW, h = cardH })
        card.header = Inspector_UI_MakeButton(card, { name = "InspectorRaidGroupHeader_" .. group, text = "Group " .. group,
            x = 4, y = -2, w = cardW - 8, h = headerH, onClick = function() MoveTo(destination) end })
        card.members = {}
        for slot = 1, 5 do
            local button = Inspector_UI_MakeButton(card, { name = "InspectorRaidMember_" .. group .. "_" .. slot,
                text = "Empty slot", x = 4, y = memberY - (slot - 1) * memberStep, w = cardW - 8, h = memberH,
                onClick = function(self)
                    if self.member then SelectMember(self.member) else MoveTo(destination) end
                end })
            button.label:SetJustifyH("LEFT")
            button.label:SetPoint("LEFT", button, "LEFT", 21, 0)
            button.classIcon = button:CreateTexture(nil, "ARTWORK"); button.classIcon:SetSize(12, 12)
            button.classIcon:SetPoint("LEFT", button, "LEFT", 5, 0)
            local onEnter, onLeave = button:GetScript("OnEnter"), button:GetScript("OnLeave")
            button:SetScript("OnEnter", function(self)
                onEnter(self)
                if not self.member then return end
                local m = self.member
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:ClearLines(); GameTooltip:AddLine(m.name)
                GameTooltip:AddLine((m.className or m.class or "Unknown class") .. " / group " .. m.group)
                GameTooltip:AddLine(m.rank == 2 and "Raid leader" or (m.rank == 1 and "Raid assistant" or "Raid member"))
                GameTooltip:AddLine(m.online and (m.dead and "Dead" or "Online") or "Offline")
                if m.role and m.role ~= "" then GameTooltip:AddLine(m.role) end
                if m.zone and m.zone ~= "" then GameTooltip:AddLine(m.zone) end
                GameTooltip:Show()
            end)
            button:SetScript("OnLeave", onLeave)
            card.members[slot] = button
        end
        groups[group] = card
    end
    root.selectedFS = Text(root, "Select a raid member", 0, -(Inspector_UI.CONTENT_H - 40), 320, C.ACCENT)
    root.swapButton = Inspector_UI_MakeButton(root, { name = "InspectorRaidSwap", text = "Swap...", x = 328, y = -(Inspector_UI.CONTENT_H - 46), w = 96, h = 24,
        onClick = function() swapMode = not swapMode; Inspector_Raid_UpdateUI() end })
    root.clearButton = Inspector_UI_MakeButton(root, { name = "InspectorRaidClear", text = "Clear", x = 432, y = -(Inspector_UI.CONTENT_H - 46), w = 78, h = 24,
        onClick = function() selected, swapMode = nil, false; Inspector_Raid_UpdateUI() end })
    root.hintFS = Text(root, "", 0, -(Inspector_UI.CONTENT_H - 16), W, C.TEXT_SEC)
    root:SetScript("OnHide", function() swapMode = false end)
    Inspector_Raid_UpdateUI(); return root
end
Inspector_Shell_RegisterModule({ key = "raid", label = "Raid groups", icon = "Interface\\Icons\\INV_Misc_GroupLooking",
    onCreate = Inspector_Raid_Build, onShow = Inspector_Raid_UpdateUI })
