-- Construct the real native UI in Lua 5.1 with a small WoW widget shim.
-- Checks module creation, navigation, action states, and layout containment.
local widgets, messages = {}, {}
local methods = {}
local function noop() end
function methods:GetName() return self.name end
for name in string.gmatch([[EnableMouse EnableMouseWheel RegisterForClicks RegisterForDrag
    RegisterEvent SetFrameStrata SetClampedToScreen SetMovable SetUserPlaced
    SetAutoFocus SetMultiLine SetTextInsets SetJustifyH SetWordWrap SetHitRectInsets
    SetTexCoord SetBlendMode SetOwner SetCursorPosition HighlightText UpdateScrollChildRect SetShadowOffset
    StartMoving StopMovingOrSizing ClearModel SetUnit SetRotation SetHyperlink ClearLines
    LockHighlight UnlockHighlight]], "%S+") do methods[name] = noop end

local function make(kind, name, parent)
    local widget = setmetatable({ kind = kind, name = name, parent = parent,
        points = {}, scripts = {}, children = {}, shown = true, enabled = true,
        alpha = 1, fontSize = 11 }, { __index = methods })
    if parent then parent.children[#parent.children + 1] = widget end
    widgets[#widgets + 1] = widget
    if name then _G[name] = widget end
    return widget
end
function methods:SetScript(event, callback) self.scripts[event] = callback end
function methods:GetScript(event) return self.scripts[event] end
function methods:Show()
    local changed = not self.shown
    self.shown = true
    if changed and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function methods:Hide()
    local changed = self.shown
    self.shown = false
    if changed and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function methods:IsShown() return self.shown end
function methods:IsEnabled() return self.enabled and 1 or 0 end
function methods:Enable() self.enabled = true end
function methods:Disable() self.enabled = false end
function methods:SetAlpha(alpha) self.alpha = alpha end
function methods:SetScale(scale) self.scale = scale end
function methods:GetEffectiveScale() return self.scale or 1 end
function methods:SetFrameLevel(level) self.level = level end
function methods:GetFrameLevel() return self.level or 1 end
function methods:SetSize(width, height) self.width, self.height = width, height end
function methods:SetWidth(width) self.width = width end
function methods:SetHeight(height) self.height = height end
function methods:SetParent(parent) self.parent = parent end
function methods:ClearAllPoints() self.points = {} end
function methods:SetPoint(point, relative, relativePoint, x, y)
    if type(relative) == "number" then x, y, relative, relativePoint = relative, relativePoint, self.parent, point end
    if type(relative) == "string" then relative = _G[relative] end
    relative, relativePoint = relative or self.parent, relativePoint or point
    for i, anchor in ipairs(self.points) do
        if anchor[1] == point then table.remove(self.points, i); break end
    end
    self.points[#self.points + 1] = { point, relative, relativePoint, x or 0, y or 0 }
end
function methods:SetAllPoints(relative)
    self:ClearAllPoints()
    self:SetPoint("TOPLEFT", relative or self.parent, "TOPLEFT", 0, 0)
    self:SetPoint("BOTTOMRIGHT", relative or self.parent, "BOTTOMRIGHT", 0, 0)
end
function methods:SetBackdrop(value) self.backdropInfo = value end
function methods:SetBackdropColor(...) self.bg = { ... } end
function methods:SetBackdropBorderColor(...) self.border = { ... } end
function methods:SetTexture(...) self.texture = { ... } end
function methods:SetVertexColor(...) self.vertexColor = { ... } end
function methods:SetTextColor(...) self.textColor = { ... } end
function methods:SetFontObject(font)
    self.fontSize = tostring(font):find("Large") and 16 or (tostring(font):find("Small") and 10 or 12)
end
function methods:SetFont(_, size) self.fontSize = size end
function methods:CreateFontString(name, _, font)
    local text = make("FontString", name, self)
    text:SetFontObject(font)
    return text
end
function methods:CreateTexture(name) return make("Texture", name, self) end
function methods:SetFontString(font) self.fontString = font end
function methods:SetText(text)
    self.text = tostring(text or "")
    if self.fontString then self.fontString:SetText(text) end
    if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self, false) end
end
function methods:GetText() return self.text or "" end
function methods:GetStringWidth()
    local text = self:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return #text * self.fontSize * 0.52
end
function methods:SetScrollChild(child) self.scrollChild = child end
function methods:SetVerticalScroll(value) self.scroll = value end
function methods:GetVerticalScroll() return self.scroll or 0 end
function methods:GetVerticalScrollRange() return math.max(0, (self.scrollChild and self.scrollChild:GetHeight() or 0) - self:GetHeight()) end
function methods:GetThumbTexture() return self.thumb end
function methods:HasFocus() return self.focused end
function methods:SetFocus() self.focused = true end
function methods:HighlightText() self.highlighted = true end
function methods:ClearFocus() self.focused = false end
function methods:SetFacing(value) self.facing = value end
function methods:GetFacing() return self.facing or 0 end
function methods:AddLine() end

local factors = { TOPLEFT = { 0, 1 }, TOP = { .5, 1 }, TOPRIGHT = { 1, 1 },
    LEFT = { 0, .5 }, CENTER = { .5, .5 }, RIGHT = { 1, .5 },
    BOTTOMLEFT = { 0, 0 }, BOTTOM = { .5, 0 }, BOTTOMRIGHT = { 1, 0 } }
local function bounds(widget, stack)
    if not widget then return 0, 0, 0, 0 end
    stack = stack or {}
    assert(not stack[widget], "cyclic anchors: " .. tostring(widget.name))
    stack[widget] = true
    local width = widget.width or (widget.kind == "FontString" and widget:GetStringWidth() or 0)
    local height = widget.height or (widget.kind == "FontString" and widget.fontSize + 2 or 0)
    local anchors = {}
    for _, point in ipairs(widget.points) do
        local rx, ry, rw, rh = bounds(point[2], stack)
        local own, rel = factors[point[1]], factors[point[3]]
        anchors[#anchors + 1] = { own[1], own[2], rx + rel[1] * rw + point[4], ry + rel[2] * rh + point[5] }
    end
    local first = anchors[1]
    for i = 2, #anchors do
        if anchors[i][1] ~= first[1] then width = (anchors[i][3] - first[3]) / (anchors[i][1] - first[1]) end
        if anchors[i][2] ~= first[2] then height = (anchors[i][4] - first[4]) / (anchors[i][2] - first[2]) end
    end
    stack[widget] = nil
    return first and first[3] - first[1] * width or 0, first and first[4] - first[2] * height or 0, width, height
end
function methods:GetWidth() local _, _, width = bounds(self); return width end
function methods:GetHeight() local _, _, _, height = bounds(self); return height end
function methods:GetLeft() return bounds(self) end
function methods:GetBottom() local _, y = bounds(self); return y end
function methods:GetCenter() local x, y, w, h = bounds(self); return x + w / 2, y + h / 2 end

function CreateFrame(kind, name, parent, template)
    local widget = make(kind, name, parent)
    if template == "UIPanelScrollFrameTemplate" and name then
        local bar = make("Slider", name .. "ScrollBar", widget)
        bar.thumb = make("Texture", nil, bar)
    end
    return widget
end
UIParent = CreateFrame("Frame", "UIParent")
local initialScreenH = INSPECTOR_TEST_HEIGHT or 768
UIParent:SetSize(1366, initialScreenH)
WorldFrame = UIParent
Minimap = CreateFrame("Frame", "Minimap", UIParent)
Minimap:SetSize(140, 140)
GameTooltip = CreateFrame("GameTooltip", "GameTooltip", UIParent)
UISpecialFrames, SlashCmdList, StaticPopupDialogs = {}, {}, {}
local lastPopup, reloadCalls
reloadCalls = 0
function StaticPopup_Show(which, arg1, arg2, data)
    lastPopup = { which = which, arg1 = arg1, arg2 = arg2, data = data }
    return lastPopup
end
function ReloadUI() reloadCalls = reloadCalls + 1 end
DEFAULT_CHAT_FRAME = { AddMessage = function(_, text) messages[#messages + 1] = text end }
tinsert, wipe = table.insert, function(t) for k in pairs(t) do t[k] = nil end end
PlaySound, NotifyInspect, ClearInspectPlayer = noop, noop, noop
function hooksecurefunc(name, callback)
    local original = _G[name]
    if type(original) ~= "function" then return end
    _G[name] = function(...)
        local values = { original(...) }
        callback(...)
        return unpack(values)
    end
end
function GetTime() return 20 end
function GetNumPartyMembers() return 0 end
function GetNumRaidMembers() return 0 end
local testChannels = { 1, "global" }
function GetChannelName(query)
    local i = 1
    while i <= #testChannels do
        local id, name, disabled = testChannels[i], testChannels[i + 1], testChannels[i + 2]
        if query == id or tostring(query):lower() == name:lower() then return id, name end
        i = i + (type(disabled) == "boolean" and 3 or 2)
    end
    return 0
end
function GetChannelList() return unpack(testChannels) end
function UnitName() return "Samplemage" end
function UnitGUID(unit) return unit == "target" and "Player-A" or "Player-P" end
function UnitExists() return true end
function UnitIsPlayer() return true end
function UnitIsUnit(a, b) return a == b end
function IsRaidLeader() return false end
function IsRaidOfficer() return false end
function IsPartyLeader() return false end
function InCombatLockdown() return false end
function IsShiftKeyDown() return false end
function GetInventorySlotInfo() return 1, "Interface\\Icons\\INV_Misc_QuestionMark" end
function GetItemInfo(link) return "Sanctified Bloodmage Hood", link, 4, 264, 80, "Armor", "Cloth", 1, "INVTYPE_HEAD", "Interface\\Icons\\INV_Helmet_167" end
function GetItemQualityColor() return .69, .53, 1 end
local raidCompletions = {}
local comparisonRequests = 0
function GetAchievementInfo(id)
    return id, "Raid achievement " .. id, 10, true, 1, 2, 10,
        "Complete this raid milestone.", 0, "Interface\\Icons\\Achievement_Boss_TheLichKing"
end
function SetAchievementComparisonUnit() comparisonRequests = comparisonRequests + 1; return true end
function ClearAchievementComparisonUnit() end
function GetAchievementComparisonInfo(id)
    return raidCompletions[id] or false, 10, 20, 26
end

-- Interface options are registered before ADDON_LOADED initializes the DB.
function InterfaceOptions_AddCategory(panel) assert(panel.name == "Inspector") end

for line in io.lines("Inspector.toc") do
    local path = line:match("^%s*(.-)%s*$")
    if path ~= "" and path:sub(1, 1) ~= "#" then dofile((path:gsub("\\", "/"))) end
end
local testDensity, testTheme = INSPECTOR_TEST_DENSITY or "compact", INSPECTOR_TEST_THEME or "default"
InspectorDB = { uiDensity = testDensity, theme = testTheme }
Inspector_InitSavedVars()
Inspector_UI_ApplyTheme(InspectorDB.theme)
Inspector_CreateFrame()
InspectorFrame:Show()
assert(#messages == 0, table.concat(messages, "\n"))
assert(InspectorNavBtn_inspector.label:GetText() == "Inspect")
assert(InspectorModuleInspector:IsShown() and not InspectorBtnRefresh.enabled)
assert(not InspectorBtnReport.enabled and InspectorBtnTarget.enabled and InspectorBtnSelf.enabled)
assert(InspectorExperienceRaid.value == "CRITICAL" and InspectorAchievementRow_lk_hc:IsShown())
assert(not InspectorAchievementRow_citadel:IsShown() and not InspectorRefreshAchievements.enabled)

local function click(widget) assert(widget.scripts.OnClick); widget.scripts.OnClick(widget, "LeftButton") end
local function selectOption(control, value)
    click(control)
    assert(control.menu:IsShown())
    for _, item in ipairs(control.items) do if item.option and item.option.value == value then click(item); return end end
    error("dropdown value is unavailable: " .. tostring(value))
end

InspectorBlizzardOptionsPanel.refresh()
local oldAutoOpen = InspectorDB.autoOpen
click(InspectorBlizzOpt_autoOpen)
assert(InspectorDB.autoOpen ~= oldAutoOpen, "Blizzard options checkbox did not save its value")
click(InspectorBlizzOpt_autoOpen)
local oldMinimap = InspectorDB.showMinimap
click(InspectorBlizzOpt_showMinimap)
assert(InspectorDB.showMinimap ~= oldMinimap and not InspectorMinimapBtn:IsShown())
click(InspectorBlizzOpt_showMinimap)

for _, key in ipairs({ "advertiser", "applicants", "raid", "settings", "inspector" }) do
    click(_G["InspectorNavBtn_" .. key])
    assert(_G["InspectorNavBtn_" .. key].accentBar:IsShown())
    assert(#messages == 0, table.concat(messages, "\n"))
end
for id = 1, 4 do
    click(_G["InspectorSubTabBtn_" .. id])
    assert(_G["InspectorSubTabBtn_" .. id].accentBar:IsShown())
end
click(InspectorSubTabBtn_1)
InspectorSubTabBtn_1.scripts.OnEnter(InspectorSubTabBtn_1)
InspectorSubTabBtn_1.scripts.OnLeave(InspectorSubTabBtn_1)
assert(InspectorSubTabBtn_1.selected and InspectorSubTabBtn_1.selectionBar:IsShown(), "hover erased the active inspection tab")
assert(InspectorSubTabBtn_1.bg[1] == Inspector_UI.C.BG_SELECTED.r)
local data = { guid = "Player-A", unitToken = "target", playerName = "Samplemage", playerClass = "MAGE",
    playerLevel = 80, guildName = "Midnight Assembly", faction = "Alliance", talentSpec = "Fire (18/53/0)",
    gs = 5820, scoreAvailable = true, avgIlvl = 264, equippedCount = 17, pvpCount = 0, totalResil = 0,
    missingEnchants = 0, missingGems = 0, totalSockets = 2, totalEnchantable = 1,
    slotScores = { [1] = { link = "item:51158:3820:3627:3563:0:0:0:0:80", score = 400, itemLevel = 264 } },
    auditData = { [1] = { enchant = { hasEnchant = true, enchantText = "+30 Spell Power" },
        gems = { missing = 0, totalSockets = 2, gemText = "2/2 Gems" } } }, pvpData = {} }
Inspector_LockInspectUnit("target")
InspectorCache[data.guid] = data
Inspector_UpdateDisplay(data)
Inspector_EnableButton(true)
click(InspectorRow_1)
assert(InspectorTab_Table.detailText:GetText():find("+30 Spell Power", 1, true), "selected gear details were hidden in a tooltip")
data.missingEnchants, data.missingGems = 2, 3
Inspector_UpdateDisplay(data)
assert(InspectorModuleInspector.cardAudit.valFS:GetText() == "Missing: 2 enchants / 3 sockets")
assert(InspectorModuleInspector.cardAudit.valFS:GetStringWidth() <= InspectorModuleInspector.cardAudit.valFS:GetWidth(), "audit summary is clipped")
data.missingEnchants, data.missingGems = 0, 0
Inspector_UpdateDisplay(data)
assert(InspectorBtnRefresh.enabled and InspectorBtnReport.enabled)
assert(InspectorTierCard_9 and InspectorTierCard_10)
Inspector_Achievements_Request("target")
assert(InspectorTab_Achievements.titleFS:GetText():find("Loading...", 1, true))
assert(not InspectorRefreshAchievements.enabled and InspectorAchievementRow_lk_hc.status[2]:GetText() == "Loading...")
raidCompletions[4584] = true
InspectorAchievementEvents.scripts.OnEvent(InspectorAchievementEvents, "INSPECT_ACHIEVEMENT_READY", data.guid)
assert(InspectorTab_Achievements.titleFS:GetText():find("1/16", 1, true))
assert(InspectorAchievementRow_lk_hc.status[2]:GetText() == "Earned")
assert(InspectorAchievementRow_lk_hc.dates[2]:GetText() == "2026-10-20")
assert(InspectorAchievementRow_lk_hc.status[1]:GetText() == "Not earned")
assert(InspectorRefreshAchievements.enabled)
local requestAchievements = Inspector_Achievements_Request
Inspector_Achievements_Request = nil
click(InspectorRefreshAchievements)
assert(InspectorTab_Achievements.stateFS:GetText():find("support has not loaded", 1, true), "missing code was reported as a missing player")
Inspector_Achievements_Request = requestAchievements

local originalUnitGUID, originalUnitExists = UnitGUID, UnitExists
local liveUnits = { player = "Player-P", mouseover = data.guid }
UnitGUID = function(unit) return liveUnits[unit] end
UnitExists = function(unit) return liveUnits[unit] ~= nil end
click(InspectorRefreshAchievements)
assert(data.achievements.state == "loading" and comparisonRequests == 2)
liveUnits.mouseover = "Player-B"
InspectorAchievementEvents.scripts.OnEvent(InspectorAchievementEvents, "INSPECT_ACHIEVEMENT_READY")
assert(data.achievements.state == "ready" and InspectorAchievementRow_lk_hc.status[2]:GetText() == "Earned")
click(InspectorRefreshAchievements)
assert(comparisonRequests == 2 and InspectorTab_Achievements.stateFS:GetText():find("Target Samplemage", 1, true))
assert(not InspectorTab_Achievements.stateFS:GetText():find("no longer available", 1, true))
liveUnits.inspected = data.guid
InspectFrame = { unit = "inspected" }
click(InspectorRefreshAchievements)
assert(data.achievements.state == "loading" and comparisonRequests == 3)
InspectorAchievementEvents.scripts.OnEvent(InspectorAchievementEvents, "INSPECT_ACHIEVEMENT_READY", data.guid)
assert(data.achievements.state == "ready")
InspectFrame = nil
UnitGUID, UnitExists = originalUnitGUID, originalUnitExists

Inspector_LockInspectUnit("player")
Inspector_EnableButton(false)
Inspector_Inspector_UpdateAchievements(data.achievements)
assert(not InspectorRefreshAchievements.enabled, "old player's achievement refresh remained enabled after selection changed")
Inspector_LockInspectUnit("target")
Inspector_EnableButton(true)
selectOption(InspectorExperienceRaid, "ICC")
assert(InspectorAchievementRow_citadel:IsShown() and not InspectorAchievementRow_halion:IsShown())
selectOption(InspectorExperienceRaid, "RS")
assert(InspectorAchievementRow_halion:IsShown() and not InspectorAchievementRow_lk:IsShown())
selectOption(InspectorExperienceRaid, "OTHER")
assert(InspectorAchievementRow_naxx:IsShown() and not InspectorAchievementRow_lk:IsShown())
selectOption(InspectorExperienceRaid, "CRITICAL")
Inspector_Shell_ActivateModule("advertiser")
Inspector_UpdateDisplay(data)
Inspector_Inspector_UpdateAchievements(data.achievements)
assert(InspectorModuleAdvertiser:IsShown() and not InspectorModuleInspector:IsShown(), "late updates stole navigation")
Inspector_Shell_ActivateModule("inspector")
data.isPartial = true
Inspector_UpdateDisplay(data)
Inspector_EnableButton(true)
assert(not InspectorBtnReport.enabled and not InspectorBtnReject.enabled, "partial audit enabled reporting or rejection")
assert(InspectorModuleInspector.cardAudit.valFS:GetText() == "Loading...")
assert(InspectorRow_1.status:GetText() == "..." and InspectorTab_Table.detailText:GetText():find("loading", 1, true), "partial equipment was presented as a completed audit")
data.isPartial = false
Inspector_UpdateDisplay(data)
Inspector_EnableButton(true)

click(InspectorAppFilterNew)
Inspector_Shell_ActivateModule("applicants")
assert(InspectorAppFilterNew.selected and not InspectorAppFilterAll.selected)
InspectorApplicantQueue = { { id = 1, name = "Longplayername", class = "MAGE", spec = "Fire", role = "RDPS",
    rawMsg = "5.8k fire mage, ready for ICC. |cffff0000hello|r", claimedGS = 5800, time = 15, status = "NEW" } }
Inspector_Applicants_RefreshUI()
assert(InspectorAppRow_1:IsShown() and not InspectorApplicantsModuleRoot.emptyFrame:IsShown())
click(InspectorAppBtnClear)
assert(lastPopup.which == "INSPECTOR_CONFIRM_CLEAR_QUEUE" and #InspectorApplicantQueue == 1, "queue cleared before confirmation")
assert(InspectorApplicantAction_2.variant == "primary" and InspectorApplicantAction_5.variant == "danger")
StaticPopupDialogs[lastPopup.which].OnAccept(lastPopup)
assert(#InspectorApplicantQueue == 0 and not InspectorApplicantAction_2.enabled)
Inspector_Shell_SetNavBadge("applicants", 12)
assert(InspectorNavBtn_applicants.badge:GetText() == "12")
Inspector_Shell_ActivateModule("settings")
local oldLocked = InspectorDB.locked
click(InspectorSetCB_locked)
assert(InspectorDB.locked ~= oldLocked and InspectorSetCB_locked:GetChecked() == 1)
local alternateDensity = testDensity == "compact" and "comfortable" or "compact"
selectOption(InspectorSetDensity, alternateDensity)
assert(InspectorDB.uiDensity == testDensity and lastPopup.which == "INSPECTOR_CONFIRM_DENSITY")
local densityMenu = InspectorSetDensity.menu
StaticPopupDialogs[lastPopup.which].OnCancel(lastPopup)
assert(InspectorSetDensity.value == testDensity)
selectOption(InspectorSetDensity, alternateDensity)
StaticPopupDialogs[lastPopup.which].OnAccept(lastPopup)
assert(InspectorDB.uiDensity == alternateDensity and reloadCalls == 1)
assert(Inspector_UI_IsComfortable() == (testDensity == "comfortable"), "density changed under already-built pages")
InspectorDB.uiDensity = testDensity
Inspector_Shell_ActivateModule("advertiser")
selectOption(InspectorRecruitPreset, 2)
assert(InspectorDB.ad.presetIndex == 2)

local function contained(child, parent)
    local x, y, w, h = bounds(child)
    local px, py, pw, ph = bounds(parent)
    assert(w > 0 and h > 0, "non-positive widget size: " .. tostring(child.name))
    assert(x >= px - .1 and y >= py - .1 and x + w <= px + pw + .1 and y + h <= py + ph + .1,
        "layout overflow: " .. tostring(child.name))
end
contained(InspectorContentArea, InspectorFrame)
local expectedHeight = testDensity == "comfortable" and math.max(620, math.min(740, initialScreenH - 24)) or 620
assert(InspectorFrame:GetWidth() == 900 and InspectorFrame:GetHeight() == expectedHeight)
assert(InspectorContentArea:GetWidth() == 880)
assert(InspectorRecruitSetup.kind == "Frame" and not InspectorRecruitMore and not InspectorRecruitMoreOptions)
contained(InspectorRecruitOptions, InspectorRecruitSetup)
contained(InspectorRecruitSetupContent, InspectorRecruitSetup)
assert(InspectorRecruitOptions:GetLeft() >= InspectorRecruitSetupContent:GetLeft() + InspectorRecruitSetupContent:GetWidth() + 16)
for _, key in ipairs({ "minGS", "expReq", "customRes", "roleNote", "interval" }) do
    local field = _G["InspectorAdInput_" .. key]
    assert(field.parent == InspectorRecruitOptions)
    contained(field, InspectorRecruitOptions)
end
for _, key in ipairs({ "requireAchievement", "requireDiscord", "includeRoster", "autoStopOnFull" }) do
    local check = _G["InspectorAdCheck_" .. key]
    assert(check.parent == InspectorRecruitOptions)
    contained(check, InspectorRecruitOptions); contained(check.text, InspectorRecruitOptions)
end
contained(InspectorRecruitChannels, InspectorRecruitOptions)
for _, key in ipairs({ "bop", "boe", "sfs", "primo" }) do contained(_G["InspectorAdReserve_" .. key], InspectorRecruitOptions) end
contained(InspectorGearScroll, InspectorTab_Table)
contained(InspectorGearDetails, InspectorTab_Table)
contained(densityMenu, InspectorFrame)
for _, name in ipairs({ "InspectorTargetHeaderCard", "InspectorSubTabContainer", "InspectorSubTabBtn_4" }) do contained(_G[name], InspectorModuleInspector) end
for _, name in ipairs({ "InspectorRecruitSetup", "InspectorAdCardPreview", "InspectorAdAuto", "InspectorAdSendNow" }) do contained(_G[name], InspectorModuleAdvertiser) end
for _, name in ipairs({ "InspectorAppHeaderCard", "InspectorAppListCard" }) do contained(_G[name], InspectorApplicantsModuleRoot) end
contained(InspectorAchievementScroll, InspectorSubTabContainer)
contained(InspectorRefreshAchievements, InspectorTab_Achievements)
contained(InspectorAchievementRow_lk_hc.status[2], InspectorAchievementRow_lk_hc)
contained(InspectorBtnTarget, InspectorTargetHeaderCard)
contained(InspectorBtnRejectKick, InspectorTab_Report)
contained(InspectorAppChkSound.text, InspectorModuleSettings)
for _, id in ipairs(Inspector_GSSlotIds) do contained(_G["InspectorRow_" .. id], InspectorGearScrollContent) end
assert(InspectorGearScroll:GetVerticalScrollRange() > 0, "last gear rows cannot be reached by scrolling")
assert(InspectorRow_1:GetHeight() >= (testDensity == "comfortable" and 25 or 19))
for i = 1, 5 do contained(_G["InspectorApplicantAction_" .. i], InspectorApplicantsModuleRoot) end
for _, def in ipairs(Inspector_RecruitClasses) do contained(_G["InspectorClass_" .. def[1]], InspectorRecruitClassNeeds) end
selectOption(InspectorRecruitNeedsMode, "classes")
assert(not InspectorRecruitSpecClass and not InspectorRecruitClassEditor:IsShown())
local beforeClassBrowse = Inspector_FormatAdvertiserMessage()
click(InspectorClass_MAGE)
assert(InspectorRecruitClassEditor:IsShown() and InspectorModuleAdvertiser.classTitle:GetText() == "Mage specs")
assert(Inspector_FormatAdvertiserMessage() == beforeClassBrowse, "opening class specs changed recruitment needs")
click(InspectorRecruitAnySpec)
assert(InspectorDB.ad.selectedClasses.MAGE and not InspectorDB.ad.selectedSpecs.fmage)
assert(Inspector_FormatAdvertiserMessage():find("Mage", 1, true))
click(InspectorSpec_fmage)
assert(not InspectorDB.ad.selectedClasses.MAGE and InspectorDB.ad.selectedSpecs.fmage)
assert(Inspector_FormatAdvertiserMessage():find("fmage", 1, true))
local savedAnnouncement = Inspector_FormatAdvertiserMessage()
click(InspectorClass_WARRIOR)
assert(Inspector_FormatAdvertiserMessage() == savedAnnouncement, "browsing specializations changed recruitment needs")
assert(InspectorModuleAdvertiser.classTitle:GetText() == "Warrior specs" and InspectorSpec_fury:IsShown() and not InspectorSpec_fmage:IsShown())
click(InspectorClass_MAGE)
assert(InspectorSpec_fmage.selected, "opening the class lost its selected spec")
click(InspectorClass_MAGE)
assert(not InspectorRecruitClassEditor:IsShown() and Inspector_FormatAdvertiserMessage() == savedAnnouncement)
click(InspectorClass_MAGE)
contained(InspectorRecruitClassEditor, InspectorRecruitClassNeeds)
contained(InspectorRecruitClearClass, InspectorRecruitClassEditor)
InspectorAdInput_expReq:SetFocus()
InspectorAdInput_expReq.scripts.OnTabPressed(InspectorAdInput_expReq)
assert(InspectorAdInput_customRes:HasFocus() and not InspectorAdInput_expReq:HasFocus())
local originalShift = IsShiftKeyDown
IsShiftKeyDown = function() return true end
InspectorAdInput_customRes.scripts.OnTabPressed(InspectorAdInput_customRes)
assert(InspectorAdInput_expReq:HasFocus() and not InspectorAdInput_customRes:HasFocus())
InspectorAdInput_expReq:ClearFocus(); IsShiftKeyDown = originalShift
assert(InspectorRecruitOptions:IsShown())
assert(InspectorAdCardPreview:IsShown() and InspectorAdSendNow:IsShown())
assert(InspectorRecruitRaid.menu.parent == InspectorModuleAdvertiser)
InspectorRecruitRaid:OpenMenu()
InspectorRecruitRaid:CloseMenu()
-- Dispatch controls must preserve manual text and never pass widget objects as messages.
InspectorDB.ad.useCustomText, InspectorDB.ad.customMessage = true, "My manual announcement"
click(InspectorRecruitChannels)
click(InspectorRecruitChannelCheck_1)
click(InspectorRecruitChannelsDone)
assert(InspectorDB.ad.useCustomText and InspectorDB.ad.customMessage == "My manual announcement")
local originalBroadcast, broadcastCalls = Inspector_BroadcastNow, 0
Inspector_BroadcastNow = function(custom) assert(custom == nil); broadcastCalls = broadcastCalls + 1 end
click(InspectorAdSendNow)
assert(broadcastCalls == 1)
Inspector_BroadcastNow = originalBroadcast

-- Copy selects the exact outgoing payload and preserves the custom draft.
local adRoot, ad = InspectorModuleAdvertiser, InspectorDB.ad
local draft = "  My |cffff0000manual|r\nannouncement  "
ad.customMessage = draft; Inspector_Advertiser_UpdateUI()
click(InspectorAdCopy)
assert(InspectorAdLivePreviewEB:HasFocus() and InspectorAdLivePreviewEB.highlighted)
assert(InspectorAdLivePreviewEB:GetText() == "My manual announcement")
assert(ad.customMessage == draft and ad.useCustomText)
assert(adRoot.messageHint:GetText():find("Ctrl+C", 1, true))
InspectorAdLivePreviewEB.scripts.OnEscapePressed(InspectorAdLivePreviewEB)
assert(InspectorAdLivePreviewEB:GetText() == draft)
click(InspectorAdCopy)
InspectorModuleAdvertiser.scripts.OnHide(InspectorModuleAdvertiser)
assert(not InspectorAdLivePreviewEB:HasFocus() and not adRoot.copying)
InspectorAdInput_minGS:SetText("6k+")
InspectorAdInput_minGS.scripts.OnTextChanged(InspectorAdInput_minGS, true)
selectOption(InspectorRecruitPreset, 2)
assert(ad.customMessage == draft and ad.useCustomText, "setup changes discarded custom text")
selectOption(InspectorAdMessageMode, "generated")
selectOption(InspectorRecruitNeedsMode, "all")
click(InspectorAdCheck_requireAchievement)
assert(ad.requireAchievement and Inspector_FormatAdvertiserMessage():find("Achievement required", 1, true))
assert(Inspector_FormatAdvertiserMessage():find("spec+GS+achi", 1, true))
local generated = Inspector_CleanChatMessage(Inspector_FormatAdvertiserMessage())
assert(InspectorAdLivePreviewEB:GetText() == generated)
InspectorAdLivePreviewEB:SetText("Accidental edit")
InspectorAdLivePreviewEB.scripts.OnTextChanged(InspectorAdLivePreviewEB, true)
assert(not ad.useCustomText and InspectorAdLivePreviewEB:GetText() == generated)
click(InspectorAdCopy)
assert(InspectorAdLivePreviewEB:GetText() == generated and not ad.useCustomText and ad.customMessage == draft)
InspectorAdLivePreviewEB.scripts.OnEscapePressed(InspectorAdLivePreviewEB)

-- Only Any role and Class or spec remain, with explicit empty-selection handling.
assert(#InspectorRecruitNeedsMode.options == 2)
assert(InspectorRecruitNeedsMode.options[1].value == "all" and InspectorRecruitNeedsMode.options[2].value == "classes")
assert(not InspectorRolePlus_heal and not InspectorRecruitRefine_heal)
selectOption(InspectorRecruitNeedsMode, "classes")
click(InspectorRecruitClearNeeds)
assert(not InspectorAdSendNow.enabled and Inspector_BuildRolesString() == "")
click(InspectorClass_HUNTER); click(InspectorSpec_bm)
click(InspectorClass_MAGE); click(InspectorSpec_fmage)
click(InspectorClass_PRIEST); click(InspectorSpec_spriest)
assert(InspectorSpec_bm:GetText() == "BM" and InspectorSpec_fmage:GetText() == "fmage" and InspectorSpec_spriest:GetText() == "sp")
assert(Inspector_BuildRolesString() == "LF fmage/sp/BM")
click(InspectorRecruitClearClass)
assert(not ad.selectedSpecs.spriest and ad.selectedSpecs.fmage and ad.selectedSpecs.bm)
click(InspectorRecruitAnySpec)
assert(ad.selectedClasses.PRIEST and not ad.selectedSpecs.spriest)
click(InspectorRecruitAnySpec)
assert(not ad.selectedClasses.PRIEST and ad.selectedSpecs.fmage and ad.selectedSpecs.bm)
for _, def in ipairs(Inspector_RecruitClasses) do
    local icon = _G["InspectorClass_" .. def[1]]
    click(icon)
    for key, spec in pairs(Inspector_RecruitSpecs) do
        if spec.class == def[1] then
            assert(_G["InspectorSpec_" .. key]:IsShown())
            contained(_G["InspectorSpec_" .. key], InspectorRecruitClassEditor)
        end
    end
end
selectOption(InspectorRecruitNeedsMode, "all")
assert(Inspector_BuildRolesString() == "LF All" and InspectorAdSendNow.enabled)

-- Channel selection discovers all joined channels and keeps names across renumbering.
testChannels = { 1, "General", 2, "Trade", 5, "world", 9, "LookingForGroup", 12, "RaidRecruiting" }
ad.chatDestinations = { YELL = true, ["CHANNEL:world"] = true }
Inspector_Advertiser_UpdateUI(); click(InspectorRecruitChannels)
assert(InspectorRecruitChannelPanel:IsShown() and adRoot.channelDismiss:IsShown())
contained(InspectorRecruitChannelPanel, InspectorModuleAdvertiser)
contained(InspectorRecruitChannelList, InspectorRecruitChannelPanel)
local function channelCheck(key)
    for _, row in ipairs(adRoot.channelRows) do if row.check.option.key == key then return row.check end end
    error("missing channel in picker: " .. key)
end
for _, key in ipairs({ "SAY", "YELL", "PARTY", "RAID", "GUILD", "OFFICER", "RAID_WARNING", "BATTLEGROUND",
    "CHANNEL:general", "CHANNEL:trade", "CHANNEL:world", "CHANNEL:lookingforgroup", "CHANNEL:raidrecruiting" }) do
    assert(channelCheck(key)); contained(channelCheck(key), channelCheck(key).parent)
end
click(channelCheck("CHANNEL:general")); click(channelCheck("GUILD"))
assert(ad.chatDestinations["CHANNEL:general"] and ad.chatDestinations.GUILD)
assert(channelCheck("GUILD"):GetChecked() and not channelCheck("GUILD").option.available)
testChannels = { 4, "General", false, 2, "Trade", true, 7, "world", false, 9, "LookingForGroup", false }
adRoot.scripts.OnEvent(adRoot, "CHANNEL_UI_UPDATE")
assert(channelCheck("CHANNEL:world").option.target == 7 and channelCheck("CHANNEL:world"):GetChecked())
assert(channelCheck("CHANNEL:trade").option.available == false)
assert(ad.chatDestinations["CHANNEL:world"] and adRoot.channelFS:GetText():find("unavailable", 1, true))
click(InspectorRecruitChannelsDone)
assert(not InspectorRecruitChannelPanel:IsShown() and not adRoot.channelDismiss:IsShown())
click(InspectorRecruitChannels); adRoot.channelDismiss.scripts.OnClick(adRoot.channelDismiss)
assert(not InspectorRecruitChannelPanel:IsShown())
testChannels = { 1, "global" }; ad.chatDestinations = { YELL = true }; Inspector_Advertiser_UpdateUI()
contained(InspectorAdInput_roleNote, InspectorRecruitOptions)
contained(InspectorAdCheck_requireAchievement, InspectorRecruitOptions)
contained(InspectorAdCopy, InspectorAdCardPreview)
Inspector_Advertiser_UpdateUI()
contained(InspectorAdCardPreview, InspectorModuleAdvertiser)
contained(InspectorAdSendNow, InspectorModuleAdvertiser)

-- Both send actions use the same cleaned, UTF-8 byte budget as dispatch.
selectOption(InspectorAdMessageMode, "custom")
local letter = string.char(216, 179)
ad.customMessage = string.rep(letter, 116); Inspector_Advertiser_UpdateUI()
assert(not InspectorAdSendNow.enabled and not InspectorAdAuto.enabled)
assert(adRoot.lengthFS:GetText() == "232 / 230 bytes")
assert(adRoot.messageHint:GetText():find("2 bytes", 1, true))
ad.customMessage = "|cffff0000" .. string.rep(letter, 115) .. "|r"; Inspector_Advertiser_UpdateUI()
assert(InspectorAdSendNow.enabled and InspectorAdAuto.enabled)
assert(adRoot.lengthFS:GetText() == "230 / 230 bytes")
ad.customMessage = ""; Inspector_Advertiser_UpdateUI()
assert(not InspectorAdSendNow.enabled and not InspectorAdCopy.enabled)
ad.customMessage = draft
selectOption(InspectorAdMessageMode, "generated")
click(InspectorAdCheck_requireAchievement)
-- Mode changes select the same character's separate 10/25 record.
data.achievements.statistics = { [4687] = { known = true, value = "12" }, [4653] = { known = true, value = "3" } }
Inspector_Inspector_UpdateAchievements(data.achievements)
assert(InspectorStatisticRow_lichking.value:GetText() == "12 kills")
click(InspectorExperienceSize)
assert(InspectorStatisticRow_lichking.value:GetText() == "3 kills")
click(InspectorExperienceSize)
assert(InspectorTierCard_10.countFS:GetText():find("1/5", 1, true))
for _, stat in ipairs(Inspector_RaidStatistics) do
    local row = _G["InspectorStatisticRow_" .. stat.key]
    contained(row.value, row)
end

-- Raid manager: render 40 members in eight groups and follow server updates.
local originalRaidCount, originalRoster = GetNumRaidMembers, GetRaidRosterInfo
local originalLeader, originalOfficer, originalCombat, originalGuid = IsRaidLeader, IsRaidOfficer, InCombatLockdown, UnitGUID
local raid, raidCalls = {}, {}
for i = 1, 40 do raid[i] = { name = "Member" .. i, guid = "Raid-" .. i, group = math.ceil(i / 5) } end
GetNumRaidMembers = function() return #raid end
GetRaidRosterInfo = function(i)
    local m = raid[i]
    return m.name, i == 1 and 2 or 0, m.group, 80, "Mage", "MAGE", "Icecrown Citadel", i ~= 40
end
UnitGUID = function(unit)
    local index = unit:match("^raid(%d+)$")
    if index then return raid[tonumber(index)] and raid[tonumber(index)].guid end
    return originalGuid(unit)
end
IsRaidLeader = function() return true end
SetRaidSubgroup = function(i, group) raidCalls[#raidCalls + 1] = { "move", i, group } end
SwapRaidSubgroup = function(i, j) raidCalls[#raidCalls + 1] = { "swap", i, j } end
SlashCmdList.INSPECTOR("raid")
assert(InspectorModuleRaid:IsShown() and Inspector_GetCurrentData() == data)
for i = 1, 8 do
    local card = _G["InspectorRaidGroup_" .. i]
    contained(card, InspectorModuleRaid.content or InspectorModuleRaid)
    assert(_G["InspectorRaidGroupHeader_" .. i]:GetText() == "Group " .. i .. "   5/5")
    for slot = 1, 5 do contained(_G["InspectorRaidMember_" .. i .. "_" .. slot], card) end
end
if testDensity == "comfortable" then
    contained(InspectorRaidScroll, InspectorModuleRaid)
    assert(InspectorRaidScroll:GetVerticalScrollRange() > 0 and InspectorRaidMember_1_1:GetHeight() >= 24)
end
for _, key in ipairs({ "inspector", "advertiser", "applicants", "raid", "settings" }) do contained(_G["InspectorNavBtn_" .. key], InspectorNavRail) end
contained(InspectorRaidSwap, InspectorModuleRaid)
assert(InspectorRaidMember_8_5:GetText():find("[off]", 1, true))
click(InspectorRaidMember_1_1)
assert(InspectorRaidMember_1_1.selected and not InspectorRaidGroupHeader_2.enabled)
click(InspectorRaidSwap); assert(InspectorRaidSwap.selected)
click(InspectorRaidMember_2_1)
assert(#raidCalls == 1 and raidCalls[1][1] == "swap" and Inspector_Raid_GetPending())
assert(InspectorRaidMember_1_1:GetText():find("Member1", 1, true), "UI moved a member before server confirmation")
raid[1].group, raid[6].group = 2, 1
InspectorRaidEvents.scripts.OnEvent(InspectorRaidEvents, "RAID_ROSTER_UPDATE")
assert(not Inspector_Raid_GetPending() and InspectorRaidMember_2_1:GetText():find("Member1", 1, true))
-- A departure frees a slot; both the header and empty-slot move paths work.
table.remove(raid, 11)
InspectorRaidEvents.scripts.OnEvent(InspectorRaidEvents, "RAID_ROSTER_UPDATE")
assert(InspectorRaidGroupHeader_3.enabled)
click(InspectorRaidGroupHeader_3)
assert(raidCalls[2][1] == "move" and raidCalls[2][3] == 3 and Inspector_Raid_GetPending())
raid[1].group = 3
InspectorRaidEvents.scripts.OnEvent(InspectorRaidEvents, "RAID_ROSTER_UPDATE")
assert(InspectorRaidMember_2_5.enabled)
click(InspectorRaidMember_2_5)
assert(raidCalls[3][1] == "move" and raidCalls[3][3] == 2)
raid[1].group = 2
InspectorRaidEvents.scripts.OnEvent(InspectorRaidEvents, "RAID_ROSTER_UPDATE")
IsRaidLeader = function() return false end
InspectorRaidEvents.scripts.OnEvent(InspectorRaidEvents, "PARTY_LEADER_CHANGED")
assert(not InspectorRaidSwap.enabled)
IsRaidOfficer = function() return true end
InCombatLockdown = function() return true end
InspectorRaidEvents.scripts.OnEvent(InspectorRaidEvents, "PLAYER_REGEN_DISABLED")
assert(not InspectorRaidSwap.enabled and InspectorModuleRaid.stateFS:GetText():find("combat", 1, true))
InCombatLockdown = function() return false end
InspectorRaidEvents.scripts.OnEvent(InspectorRaidEvents, "PLAYER_REGEN_ENABLED")
assert(InspectorRaidSwap.enabled)
-- Leaving cancels selection; rejoining never keeps a stale roster index.
raid = {}
InspectorRaidEvents.scripts.OnEvent(InspectorRaidEvents, "RAID_ROSTER_UPDATE")
assert(not InspectorRaidSwap.enabled and not InspectorRaidClear.enabled)
GetNumRaidMembers, GetRaidRosterInfo, IsRaidLeader, IsRaidOfficer, InCombatLockdown, UnitGUID = originalRaidCount, originalRoster, originalLeader, originalOfficer, originalCombat, originalGuid
Inspector_Shell_ActivateModule("inspector")

-- Reports keep user edits for the same player and reset cleanly on request.
SlashCmdList.INSPECTOR("details")
assert(InspectorTab_Table:IsShown() and not InspectorTab_Paperdoll:IsShown(), "audit shortcut opened the character model")
Inspector_Shell_ActivateModule("advertiser")
SlashCmdList.INSPECTOR("report")
assert(InspectorModuleInspector:IsShown() and InspectorTab_Report:IsShown())
InspectorReportPreview:SetText("My custom assessment")
InspectorReportPreview.scripts.OnTextChanged(InspectorReportPreview, true)
Inspector_UpdateDisplay(data)
assert(InspectorReportPreview:GetText() == "My custom assessment", "background update discarded a report draft")
click(InspectorReportReset)
assert(InspectorReportPreview:GetText() ~= "My custom assessment")
local originalGroupCount = GetNumRaidMembers
GetNumRaidMembers = function() return 0 end
Inspector_SendReport("GROUP")
assert(InspectorFrame.statusFS:GetText():find("Join a party or raid", 1, true), "solo group report fell back to public chat")
GetNumRaidMembers = originalGroupCount
-- Extra socket issues must never be reported as a clean gem audit.
local originalAudit, originalLowTier = data.auditData, data.lowTierGems
data.auditData = { [1] = { gems = { metaInactive = true } }, [6] = { gems = { missingBuckle = true } } }
data.lowTierGems = 2
local report = Inspector_GetReportString(data)
assert(report:find("Inactive meta", 1, true) and report:find("Missing belt buckle", 1, true))
assert(report:find("2 low-tier gems", 1, true) and not report:find("Gems: OK", 1, true))
assert(not Inspector_GetRejectString(data):find("GearScore requirements not met", 1, true))
data.auditData, data.lowTierGems = originalAudit, originalLowTier
-- The key raid record fits its viewport, with kills merged into achievement rows.
click(InspectorSubTabBtn_3)
selectOption(InspectorExperienceRaid, "CRITICAL")
if initialScreenH >= 768 then assert(InspectorAchievementScroll:GetVerticalScrollRange() == 0) end
assert(not InspectorStatisticRow_lichking:IsShown() and InspectorAchievementRow_lk.kills:GetText() == "12 kills")
-- Moving through tabs and refreshing metadata preserves model rotation.
click(InspectorSubTabBtn_2)
InspectorCharacterModel:SetFacing(1.25)
Inspector_UpdateDisplay(data)
assert(InspectorCharacterModel:GetFacing() == 1.25)
click(InspectorSubTabBtn_1)

-- Every enhancement has its own hit target and uses actual gem item links.
local originalItemInfo = GetItemInfo
local iconsReady = true
GetItemGem = function(link, index)
    assert(link == data.slotScores[1].link, "gem display read a live or foreign item")
    if index == 1 then return "Sample red gem", "item:90001:0:0:0:0:0:0:0" end
    if index == 2 then return "Sample blue gem", "item:90002:0:0:0:0:0:0:0" end
end
GetItemInfo = function(link)
    if link:find("item:90001", 1, true) or link:find("item:90002", 1, true) then
        if not iconsReady then return nil end
        return "Sample gem", link, 4, 80, 80, "Gem", "Red", 1, "", "Interface\\Icons\\INV_Misc_Gem_Ruby_02"
    end
    assert(not link:find("item:3627:", 1, true), "gem enchantment ID was treated as an item ID")
    return originalItemInfo(link)
end
Inspector_UpdateDisplay(data)
assert(InspectorGem_1_1:IsShown() and InspectorGem_1_2:IsShown() and not InspectorGem_1_3:IsShown())
assert(InspectorGem_1_1.gemLink:find("90001", 1, true))
assert(InspectorEnchant_1.description == "+30 Spell Power")
for _, id in ipairs(Inspector_GSSlotIds) do
    contained(_G["InspectorEnchant_" .. id], _G["InspectorRow_" .. id])
    for gem = 1, 4 do contained(_G["InspectorGem_" .. id .. "_" .. gem], _G["InspectorRow_" .. id]) end
end
local originalHyperlink, originalAddLine = GameTooltip.SetHyperlink, GameTooltip.AddLine
local tooltipLines, tooltipLink = {}, nil
GameTooltip.SetHyperlink = function(_, link) tooltipLink = link end
GameTooltip.AddLine = function(_, text) tooltipLines[#tooltipLines + 1] = text end
InspectorGem_1_1.scripts.OnEnter(InspectorGem_1_1)
assert(tooltipLink == InspectorGem_1_1.gemLink)
InspectorEnchant_1.scripts.OnEnter(InspectorEnchant_1)
assert(tooltipLines[#tooltipLines] == "+30 Spell Power")
GameTooltip.SetHyperlink, GameTooltip.AddLine = originalHyperlink, originalAddLine
iconsReady = false
Inspector_UpdateDisplay(data)
assert(InspectorGem_1_1.icon.texture[1]:find("QuestionMark", 1, true))
iconsReady = true
InspectorGearIconEvents.scripts.OnEvent(InspectorGearIconEvents, "GET_ITEM_INFO_RECEIVED", 90001, true)
InspectorGearIconEvents.scripts.OnUpdate(InspectorGearIconEvents, .2)
assert(InspectorGem_1_1.icon.texture[1]:find("Ruby_02", 1, true), "gem metadata did not refresh the icon")
GetItemInfo, GetItemGem = originalItemInfo, nil
-- Tier status is always visible in dedicated cards, including active thresholds.
contained(InspectorTierCard_9, InspectorModuleInspector); contained(InspectorTierCard_10, InspectorModuleInspector)
contained(InspectorTierCard_10.countFS, InspectorTierCard_10)
assert(InspectorTierCard_10.countFS:GetText():find("1/5", 1, true))
-- Trial difficulties never leak into each other's filtered records.
selectOption(InspectorExperienceRaid, "TOC")
assert(InspectorAchievementRow_toc:IsShown() and not InspectorAchievementRow_togc:IsShown())
assert(InspectorStatisticRow_beasts:IsShown() and not InspectorStatisticRow_beasts_hc:IsShown())
selectOption(InspectorExperienceRaid, "TOGC")
assert(InspectorAchievementRow_togc:IsShown() and not InspectorAchievementRow_toc:IsShown())
assert(InspectorStatisticRow_beasts_hc:IsShown() and not InspectorStatisticRow_beasts:IsShown())
assert(InspectorStatisticRow_beasts_hc.label:GetText():find("ToGC", 1, true))
selectOption(InspectorExperienceRaid, "CRITICAL")
-- Routine recruitment controls share one page; choosing Heroic converts ToC to ToGC.
Inspector_Shell_ActivateModule("advertiser")
selectOption(InspectorRecruitRaid, "TOC")
assert(InspectorDB.ad.raidName == "ToC 25 Normal")
selectOption(InspectorRecruitMode, "HEROIC")
assert(InspectorDB.ad.raidName == "ToGC 25 Heroic" and InspectorRecruitRaid.value == "TOGC")
selectOption(InspectorRecruitSize, 10)
assert(InspectorDB.ad.raidName == "ToGC 10 Heroic")
selectOption(InspectorRecruitMode, "NORMAL")
assert(InspectorDB.ad.raidName == "ToC 10 Normal")
contained(InspectorRecruitRaid.menu, InspectorFrame)
contained(InspectorRecruitSize.menu, InspectorFrame)
contained(InspectorRecruitPreset.menu, InspectorFrame)
selectOption(InspectorRecruitNeedsMode, "classes")
click(InspectorClass_MAGE)
contained(InspectorRecruitAnySpec, InspectorRecruitClassEditor)
contained(InspectorSpec_fmage, InspectorRecruitClassEditor)
click(InspectorRecruitAnySpec)
assert(InspectorDB.ad.selectedClasses.MAGE and not InspectorDB.ad.selectedSpecs.fmage)
click(InspectorSpec_fmage)
assert(not InspectorDB.ad.selectedClasses.MAGE and InspectorDB.ad.selectedSpecs.fmage)
selectOption(InspectorRecruitRaid, "CUSTOM")
InspectorAdInput_raidName:SetText("My custom event")
InspectorAdInput_raidName.scripts.OnTextChanged(InspectorAdInput_raidName, true)
assert(InspectorDB.ad.raidName == "My custom event" and InspectorRecruitRaid.value == "CUSTOM")
assert(not InspectorRecruitMode.enabled and InspectorRecruitMode:GetText() == "As named")
contained(InspectorRecruitRaidSection, InspectorRecruitSetupContent)
contained(InspectorRecruitClassNeeds, InspectorRecruitSetupContent)
contained(InspectorRecruitClassEditor, InspectorRecruitClassNeeds)
InspectorAdInput_raidName:SetFocus()
InspectorAdInput_raidName.scripts.OnTabPressed(InspectorAdInput_raidName)
assert(InspectorAdInput_minGS:HasFocus() and not InspectorAdInput_raidName:HasFocus())
IsShiftKeyDown = function() return true end
InspectorAdInput_minGS.scripts.OnTabPressed(InspectorAdInput_minGS)
assert(InspectorAdInput_raidName:HasFocus() and not InspectorAdInput_minGS:HasFocus())
InspectorAdInput_raidName:ClearFocus(); IsShiftKeyDown = originalShift
Inspector_Shell_ActivateModule("inspector")
assert(InspectorFrame:GetWidth() == 530 and InspectorContentArea:GetWidth() == 510, "recruitment width leaked into other tabs")

-- Readable normal text and main actions are part of the theme contract.
local function luminance(color)
    local function linear(value) return value <= .04045 and value / 12.92 or ((value + .055) / 1.055) ^ 2.4 end
    return .2126 * linear(color.r) + .7152 * linear(color.g) + .0722 * linear(color.b)
end
local function contrast(a, b)
    local x, y = luminance(a), luminance(b)
    return (math.max(x, y) + .05) / (math.min(x, y) + .05)
end
local colors = Inspector_UI.C
for _, text in ipairs({ colors.TEXT_PRIMARY, colors.TEXT_SEC, colors.TEXT_MUTED }) do
    for _, background in ipairs({ colors.BG_CARD, colors.BG_SELECTED, colors.BG_HOVER }) do
        assert(contrast(text, background) >= 4.5, "card text has insufficient contrast")
    end
end
for class in pairs(Inspector_ClassColors) do
    for _, background in ipairs({ colors.BG_CARD, colors.BG_SELECTED, colors.BG_HOVER }) do
        assert(contrast(Inspector_UI_GetClassColor(class), background) >= 4.5, "class label is hard to read: " .. class)
    end
end
assert(contrast(colors.TEXT_ON_ACCENT, colors.ACCENT) >= 7, "primary action text has insufficient contrast")
assert(contrast(colors.BORDER_BASE, colors.BG_INPUT) >= 3, "input outline is difficult to see")
assert(InspectorSubTabBtn_1.label.fontSize >= (testDensity == "comfortable" and 12 or 11))
InspectorBtnTarget.scripts.OnMouseDown(InspectorBtnTarget)
InspectorBtnTarget:Disable()
assert(not InspectorBtnTarget.pressed and not InspectorBtnTarget.enabled)
InspectorBtnTarget:Enable()
InspectorBtnTarget.scripts.OnLeave(InspectorBtnTarget)

UIParent:SetSize(1024, 600)
InspectorFrame:Hide(); InspectorFrame:Show()
assert(InspectorFrame:GetWidth() * InspectorFrame.scale <= 1000.1 and InspectorFrame:GetHeight() * InspectorFrame.scale <= 576.1)
local savedSpecs, savedRoles, savedReserves = InspectorDB.ad.selectedSpecs, InspectorDB.ad.roleCounts, InspectorDB.ad.reserves
InspectorDB.ad.selectedSpecs, InspectorDB.ad.roleCounts, InspectorDB.ad.reserves = {}, {}, {}
Inspector_InitSavedVars()
assert(not next(InspectorDB.ad.selectedSpecs) and not next(InspectorDB.ad.roleCounts) and not next(InspectorDB.ad.reserves), "reload restored choices the user cleared")
InspectorDB.ad.selectedSpecs, InspectorDB.ad.roleCounts, InspectorDB.ad.reserves = savedSpecs, savedRoles, savedReserves
-- Edited or older profiles are normalized before controls and timers use them.
local savedDB = InspectorDB
InspectorDB = { schemaVersion = 1, minimapAngle = 0/0, x = math.huge, y = 10, uiDensity = "invalid",
    ad = { interval = math.huge, maxSize = "bad", reserveType = "Primo", selectedSpecs = {}, selectedClasses = {},
        roleCounts = { tank = -2, heal = "3", rdps = math.huge } }, queue = "bad" }
Inspector_InitSavedVars()
assert(InspectorDB.ad.interval == 60 and InspectorDB.ad.maxSize == 25)
assert(InspectorDB.ad.roleCounts.tank == 0 and InspectorDB.ad.roleCounts.heal == 3 and InspectorDB.ad.roleCounts.rdps == 0)
assert(InspectorDB.ad.reserves.primo and not InspectorDB.ad.reserves.bop)
assert(InspectorDB.ad.selectedSpecs.hpala and InspectorDB.ad.needsMode == "classes" and type(InspectorDB.queue) == "table")
assert(InspectorDB.minimapAngle == 215 and InspectorDB.x == nil and InspectorDB.y == nil)
assert(InspectorDB.uiDensity == "compact")
InspectorDB = savedDB
assert(#messages == 0, table.concat(messages, "\n"))
print("PASS native UI (" .. testDensity .. ", " .. testTheme .. ", height " .. initialScreenH .. "): navigation, readable details, recruitment, confirmations, layout bounds, and small-screen scaling")
