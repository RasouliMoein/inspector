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
function methods:Hide() self.shown = false end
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
UIParent:SetSize(1366, 768)
WorldFrame = UIParent
Minimap = CreateFrame("Frame", "Minimap", UIParent)
Minimap:SetSize(140, 140)
GameTooltip = CreateFrame("GameTooltip", "GameTooltip", UIParent)
UISpecialFrames, SlashCmdList, StaticPopupDialogs = {}, {}, {}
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
function GetChannelName() return 1, "global" end
function GetChannelList() return 1, "global" end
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

for line in io.lines("Inspector.toc") do
    local path = line:match("^%s*(.-)%s*$")
    if path ~= "" and path:sub(1, 1) ~= "#" then dofile((path:gsub("\\", "/"))) end
end
Inspector_InitSavedVars()
Inspector_CreateFrame()
InspectorFrame:Show()
assert(#messages == 0, table.concat(messages, "\n"))
assert(InspectorNavBtn_inspector.label:GetText() == "Inspect")
assert(InspectorModuleInspector:IsShown() and not InspectorBtnRefresh.enabled)
assert(not InspectorBtnReport.enabled and InspectorBtnTarget.enabled and InspectorBtnSelf.enabled)
assert(InspectorAchievementFilter_CRITICAL.selected and InspectorAchievementRow_lk_hc:IsShown())
assert(not InspectorAchievementRow_citadel:IsShown() and not InspectorRefreshAchievements.enabled)

local function click(widget) assert(widget.scripts.OnClick); widget.scripts.OnClick(widget, "LeftButton") end
for _, key in ipairs({ "advertiser", "applicants", "settings", "inspector" }) do
    click(_G["InspectorNavBtn_" .. key])
    assert(_G["InspectorNavBtn_" .. key].accentBar:IsShown())
    assert(#messages == 0, table.concat(messages, "\n"))
end
for id = 1, 4 do
    click(_G["InspectorSubTabBtn_" .. id])
    assert(_G["InspectorSubTabBtn_" .. id].accentBar:IsShown())
end
click(InspectorSubTabBtn_1)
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
assert(InspectorBtnRefresh.enabled and InspectorBtnReport.enabled)
assert(InspectorModuleInspector.cardAchievements and not InspectorModuleInspector.cardPvP)
Inspector_Achievements_Request("target")
assert(InspectorModuleInspector.cardAchievements.valFS:GetText() == "Loading...")
assert(not InspectorRefreshAchievements.enabled and InspectorAchievementRow_lk_hc.status[2]:GetText() == "Loading...")
raidCompletions[4584] = true
InspectorAchievementEvents.scripts.OnEvent(InspectorAchievementEvents, "INSPECT_ACHIEVEMENT_READY", data.guid)
assert(InspectorModuleInspector.cardAchievements.valFS:GetText() == "1/16")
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
click(InspectorAchievementFilter_ICC)
assert(InspectorAchievementRow_citadel:IsShown() and not InspectorAchievementRow_halion:IsShown())
click(InspectorAchievementFilter_ENDGAME)
assert(InspectorAchievementRow_halion:IsShown() and not InspectorAchievementRow_lk:IsShown())
click(InspectorAchievementFilter_OTHER)
assert(InspectorAchievementRow_naxx:IsShown() and not InspectorAchievementRow_lk:IsShown())
click(InspectorAchievementFilter_CRITICAL)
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
Inspector_Shell_SetNavBadge("applicants", 12)
assert(InspectorNavBtn_applicants.badge:GetText() == "12")
Inspector_Shell_ActivateModule("settings")
local oldLocked = InspectorDB.locked
click(InspectorSetCB_locked)
assert(InspectorDB.locked ~= oldLocked and InspectorSetCB_locked:GetChecked() == 1)
Inspector_Shell_ActivateModule("advertiser")
click(InspectorPresetBtn_2)
assert(InspectorPresetBtn_2.selected and not InspectorPresetBtn_1.selected)

local function contained(child, parent)
    local x, y, w, h = bounds(child)
    local px, py, pw, ph = bounds(parent)
    assert(w > 0 and h > 0, "non-positive widget size: " .. tostring(child.name))
    assert(x >= px - .1 and y >= py - .1 and x + w <= px + pw + .1 and y + h <= py + ph + .1,
        "layout overflow: " .. tostring(child.name))
end
contained(InspectorContentArea, InspectorFrame)
for _, name in ipairs({ "InspectorTargetHeaderCard", "InspectorSubTabContainer", "InspectorSubTabBtn_4" }) do contained(_G[name], InspectorModuleInspector) end
for _, name in ipairs({ "InspectorAdPresetStrip", "InspectorAdCardRaid", "InspectorAdCardReserves", "InspectorAdCardChannels", "InspectorAdCardSpecs", "InspectorAdCardPreview" }) do contained(_G[name], InspectorModuleAdvertiser) end
for _, name in ipairs({ "InspectorAppHeaderCard", "InspectorAppListCard" }) do contained(_G[name], InspectorApplicantsModuleRoot) end
contained(InspectorFullTableScroll, InspectorSubTabContainer)
contained(InspectorAchievementScroll, InspectorSubTabContainer)
contained(InspectorRefreshAchievements, InspectorAchievementHeader)
contained(InspectorAchievementRow_lk_hc.status[2], InspectorAchievementRow_lk_hc)
contained(InspectorBtnTarget, InspectorTargetHeaderCard)
contained(InspectorBtnRejectKick, InspectorTargetHeaderCard)
contained(InspectorAppChkSound.text, InspectorAppHeaderCard.parent)
contained(InspectorRow_1.children[#InspectorRow_1.children], InspectorRow_1)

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
    assert(contrast(text, colors.BG_CARD) >= 4.5, "normal card text has insufficient contrast")
end
assert(contrast(colors.TEXT_ON_ACCENT, colors.ACCENT) >= 7, "primary action text has insufficient contrast")
InspectorBtnTarget.scripts.OnMouseDown(InspectorBtnTarget)
InspectorBtnTarget:Disable()
assert(not InspectorBtnTarget.pressed and not InspectorBtnTarget.enabled)
InspectorBtnTarget:Enable()
InspectorBtnTarget.scripts.OnLeave(InspectorBtnTarget)

UIParent:SetSize(1024, 600)
InspectorFrame:Hide(); InspectorFrame:Show()
assert(InspectorFrame:GetWidth() * InspectorFrame.scale <= 1000.1 and InspectorFrame:GetHeight() * InspectorFrame.scale <= 576.1)
assert(#messages == 0, table.concat(messages, "\n"))
print("PASS native UI: all modules and sub-tabs, selected controls, loading states, action availability, layout bounds, and small-screen scaling")
