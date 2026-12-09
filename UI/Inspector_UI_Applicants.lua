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

local selected, filters = nil, {}
local W = Inspector_UI.CONTENT_W
local function Text(parent, text, x, y, width, color)
    local fs = Inspector_UI_MakeText(parent, nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y); fs:SetWidth(width)
    fs:SetJustifyH("LEFT"); fs:SetWordWrap(false); fs:SetTextColor(UC(color or C.TEXT_SEC)); fs:SetText(text)
    return fs
end
local function Btn(parent, name, text, x, y, width, callback)
    return Inspector_UI_MakeButton(parent, { name = name, text = text, x = x, y = y, w = width, h = 26, onClick = callback })
end
function Inspector_Applicants_RefreshUI()
    if not moduleRoot or not moduleRoot:IsShown() then return end
    local f, queue, list = moduleRoot, InspectorApplicantQueue or {}, {}
    local counts = { ALL = #queue, NEW = 0, INVITED = 0 }
    for _, app in ipairs(queue) do
        if app.status == "NEW" then counts.NEW = counts.NEW + 1 end
        if app.status == "INVITED" or app.status == "JOINED" then counts.INVITED = counts.INVITED + 1 end
        if filterMode == "ALL" or (filterMode == "NEW" and app.status == "NEW")
            or (filterMode == "INVITED" and (app.status == "INVITED" or app.status == "JOINED")) then table.insert(list, app) end
    end
    for key, btn in pairs(filters) do btn:SetSelected(filterMode == key); btn:SetText(btn.caption .. " (" .. counts[key] .. ")") end
    local found
    for _, app in ipairs(list) do if app.id == selected then found = app end end
    if not found then found = list[1]; selected = found and found.id end
    for _, row in pairs(rows) do row:Hide() end
    local rowH = Inspector_UI_IsComfortable() and 44 or 38
    for i, app in ipairs(list) do
        local row = rows[i]
        if not row then
            row = CreateFrame("Button", "InspectorAppRow_" .. i, f.content)
            row:SetSize(W - 24, rowH)
            row.classIcon = row:CreateTexture(nil, "ARTWORK"); row.classIcon:SetSize(18, 18)
            row.classIcon:SetPoint("TOPLEFT", row, "TOPLEFT", 8, -3)
            row.nameFS = Text(row, "", 32, -4, 136, C.TEXT_PRIMARY)
            row.tagsFS = Text(row, "", 174, -4, W - 206)
            row.statusFS = Text(row, "", 8, -21, W - 48, C.TEXT_MUTED)
            row:SetScript("OnClick", function(self) selected = self.app.id; Inspector_Applicants_RefreshUI() end)
            rows[i] = row
        end
        row.app = app; row:ClearAllPoints(); row:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -(i - 1) * (rowH + 2))
        row.nameFS:SetText(app.name or "Unknown")
        Inspector_UI_SetClassIcon(row.classIcon, app.class)
        local color = Inspector_UI_GetClassColor(app.class)
        row.nameFS:SetTextColor(UC(color or C.TEXT_PRIMARY))
        row.tagsFS:SetText((app.spec or app.class or "Unknown class") .. (app.claimedGS and (" / ~" .. app.claimedGS .. " GS") or ""))
        row.statusFS:SetText((app.status or "NEW") .. " / " .. (app.role or "Unknown role") .. " / claims from whisper")
        Inspector_UI.ApplyBackdrop(row, app.id == selected and C.BG_SELECTED or C.BG_CARD, app.id == selected and C.PURPLE or C.BG_DEEP)
        row:Show()
    end
    f.content:SetHeight(math.max(1, #list * (rowH + 2)))
    f.scrollFrame:SetVerticalScroll(math.min(f.scrollFrame:GetVerticalScroll(), f.scrollFrame:GetVerticalScrollRange()))
    if #list == 0 then f.emptyFrame:Show() else f.emptyFrame:Hide() end
    f.detail:SetText(found and (found.name .. " / " .. (found.status or "NEW")) or "Select an applicant")
    f.message:SetText(found and SafeDisplayMessage(found.rawMsg) or "Whispers appear here while recruitment listening is active.")
    for _, btn in ipairs(f.actions) do if found then btn:Enable() else btn:Disable() end end
    f.selectedApplicant = found
    f.listen:SetText(InspectorDB.queue.enabled ~= false and "Pause listening" or "Resume listening")
    f.countFS:SetText(#queue .. " applicants")
end
function Inspector_Applicants_Build(parent)
    local f = CreateFrame("Frame", "InspectorApplicantsModuleRoot", parent); f:SetAllPoints(parent); moduleRoot = f
    local header = Inspector_UI_MakeCard(f, { name = "InspectorAppHeaderCard", x = 0, y = 0, w = W, h = 40 })
    f.countFS = Text(header, "Applicants", 8, -13, 160, C.ACCENT)
    Inspector_UI_StyleHeading(f.countFS, 12)
    f.listen = Btn(header, "InspectorAppBtnToggle", "Pause listening", 220, -7, 170, function()
        InspectorDB.queue.enabled = InspectorDB.queue.enabled == false; Inspector_Applicants_RefreshUI()
    end)
    local clear = Btn(header, "InspectorAppBtnClear", "Clear queue", 398, -7, 104, function()
        if #(InspectorApplicantQueue or {}) > 0 then StaticPopup_Show("INSPECTOR_CONFIRM_CLEAR_QUEUE", #InspectorApplicantQueue) end
    end)
    clear:SetVariant("danger")
    clear:SetTooltip("Remove all applicants from this queue.")
    for i, def in ipairs({ { "ALL", "All", "InspectorAppFilterAll" }, { "NEW", "Pending", "InspectorAppFilterNew" }, { "INVITED", "Invited", "InspectorAppFilterInvited" } }) do
        local key = def[1]
        filters[key] = Btn(f, def[3], def[2], (i - 1) * 172, -48, 166, function() filterMode = key; f.scrollFrame:SetVerticalScroll(0); Inspector_Applicants_RefreshUI() end)
        filters[key].caption = Inspector_UI_TabText(def[2]); Inspector_UI_StyleHeading(filters[key].label, 11)
    end
    local listH = Inspector_UI.CONTENT_H - 254
    local card = Inspector_UI_MakeCard(f, { name = "InspectorAppListCard", x = 0, y = -82, w = W, h = listH })
    f.scrollFrame, f.content = Inspector_UI_MakeScrollFrame(card, { name = "InspectorAppScrollFrame", x = 0, y = 0, w = W, h = listH, contentH = 1 })
    f.emptyFrame = CreateFrame("Frame", nil, card); f.emptyFrame:SetAllPoints(card)
    Text(f.emptyFrame, "No applicants in this filter.", 100, -100, 310)
    f.detail = Text(f, "Select an applicant", 0, -(Inspector_UI.CONTENT_H - 160), W, C.ACCENT)
    local messageArea = CreateFrame("Frame", nil, f)
    messageArea:SetSize(W, 76); messageArea:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(Inspector_UI.CONTENT_H - 138)); messageArea:EnableMouse(true)
    f.message = Text(messageArea, "", 0, 0, W); f.message:SetWordWrap(true); f.message:SetHeight(76)
    messageArea:SetScript("OnEnter", function(self)
        local app = f.selectedApplicant; if not app then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:ClearLines(); GameTooltip:AddLine(app.name)
        GameTooltip:AddLine(SafeDisplayMessage(app.rawMsg), .9, .9, .9, true)
        if app.achievement then GameTooltip:AddLine(SafeDisplayMessage(app.achievement), 1, .8, .4, true) end
        GameTooltip:Show()
    end)
    messageArea:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.actions = {}
    for i, def in ipairs({ { "Inspect", Inspector_Applicants_Inspect }, { "Invite", Inspector_Applicants_Invite, "primary" },
        { "Whisper", Inspector_Applicants_Whisper }, { "Mark declined", Inspector_Applicants_Decline }, { "Remove", Inspector_Applicants_Remove, "danger" } }) do
        local action = def[2]
        f.actions[i] = Btn(f, "InspectorApplicantAction_" .. i, def[1], (i - 1) * 103, -(Inspector_UI.CONTENT_H - 52), 98, function()
            if f.selectedApplicant then action(f.selectedApplicant.name) end
        end)
        if def[3] then f.actions[i]:SetVariant(def[3]) end
    end
    f.actions[4]:SetTooltip("Mark this applicant as declined in the queue.")
    f.actions[5]:SetTooltip("Remove this applicant from the queue.")
    Text(f, "Listening preferences are in Settings > Recruitment.", 0, -(Inspector_UI.CONTENT_H - 16), W, C.TEXT_SEC)
    Inspector_Applicants_RefreshUI(); return f
end
StaticPopupDialogs["INSPECTOR_CONFIRM_CLEAR_QUEUE"] = {
    text = "Clear all %d applicants from the queue?",
    button1 = "Clear queue", button2 = CANCEL or "Cancel",
    OnAccept = function() selected = nil; Inspector_Applicants_Clear() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
Inspector_Shell_RegisterModule({ key = "applicants", label = "Applicant queue", icon = "Interface\\Icons\\INV_Misc_GroupLooking",
    onCreate = Inspector_Applicants_Build, onShow = Inspector_Applicants_RefreshUI })
