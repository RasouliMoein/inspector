-------------------------------------------------------------------------------
--                        Inspector_UI_Lib.lua                               --
-- Shared widget factories, design constants, and ElvUI skin dispatcher.    --
-- All UI modules use these helpers exclusively. WoW 3.3.5a (30300).       --
-------------------------------------------------------------------------------

Inspector_UI = Inspector_UI or {}

-- ============================================================
-- DESIGN CONSTANTS
-- ============================================================
local C = {
    BG_DEEP      = { r = 0.082, g = 0.082, b = 0.094, a = 1.00 },
    BG_CARD      = { r = 0.125, g = 0.125, b = 0.141, a = 1.00 },
    BG_ROW_ALT   = { r = 0.161, g = 0.157, b = 0.180, a = 1.00 },
    BG_INPUT     = { r = 0.094, g = 0.094, b = 0.110, a = 1.00 },
    BG_HOVER     = { r = 0.204, g = 0.188, b = 0.247, a = 1.00 },
    BG_SELECTED  = { r = 0.216, g = 0.165, b = 0.310, a = 1.00 },
    BORDER_BASE  = { r = 0.459, g = 0.443, b = 0.506, a = 1.00 },
    BORDER_FOCUS = { r = 0.686, g = 0.529, b = 1.000, a = 1.00 },
    ACCENT       = { r = 0.957, g = 0.827, b = 0.369, a = 1.00 },
    PURPLE       = { r = 0.686, g = 0.529, b = 1.000, a = 1.00 },
    TEXT_PRIMARY = { r = 0.949, g = 0.941, b = 0.965, a = 1.00 },
    TEXT_SEC     = { r = 0.733, g = 0.714, b = 0.773, a = 1.00 },
    TEXT_MUTED   = { r = 0.631, g = 0.612, b = 0.682, a = 1.00 },
    TEXT_ON_ACCENT = { r = 0.106, g = 0.094, b = 0.071, a = 1.00 },
    POSITIVE     = { r = 0.439, g = 0.816, b = 0.620, a = 1.00 },
    WARNING      = { r = 0.957, g = 0.753, b = 0.373, a = 1.00 },
    DANGER       = { r = 0.965, g = 0.471, b = 0.529, a = 1.00 },
}
Inspector_UI.C = C

local function UC(col) return col.r, col.g, col.b, col.a end
Inspector_UI.UC = UC
local classCoords = {
    WARRIOR = { 0, .25, 0, .25 }, MAGE = { .25, .5, 0, .25 }, ROGUE = { .5, .75, 0, .25 }, DRUID = { .75, 1, 0, .25 },
    HUNTER = { 0, .25, .25, .5 }, SHAMAN = { .25, .5, .25, .5 }, PRIEST = { .5, .75, .25, .5 }, WARLOCK = { .75, 1, .25, .5 },
    PALADIN = { 0, .25, .5, .75 }, DEATHKNIGHT = { .25, .5, .5, .75 },
}
function Inspector_UI_SetClassIcon(texture, class)
    local coords = classCoords[class]
    texture:SetTexture(coords and "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes" or "Interface\\Icons\\INV_Misc_QuestionMark")
    if coords then texture:SetTexCoord(unpack(coords)) else texture:SetTexCoord(0, 1, 0, 1) end
end
local readableClassColors = {}
-- Density is fixed for the lifetime of the built window. Settings applies it
-- after a reload so lazy-built pages cannot mix old and new dimensions.
local comfortable = false
function Inspector_UI_IsComfortable() return comfortable end
function Inspector_UI_FontSize(size) return size + (comfortable and 1 or 0) end
function Inspector_UI_ApplyDensity()
    comfortable = InspectorDB and InspectorDB.uiDensity == "comfortable" or false
    Inspector_UI.SHELL_H = comfortable and 740 or 620
    -- On smaller screens, spend less height on scrollable content rather than
    -- scaling the entire Comfortable window down and losing its larger text.
    local availableH = UIParent and UIParent:GetHeight()
    if comfortable and availableH and availableH > 0 then
        Inspector_UI.SHELL_H = math.max(620, math.min(740, availableH - 24))
    end
    Inspector_UI.CONTENT_H = Inspector_UI.SHELL_H - 116
end
local function Luminance(color)
    local function Linear(value) return value <= .04045 and value / 12.92 or ((value + .055) / 1.055) ^ 2.4 end
    return .2126 * Linear(color.r) + .7152 * Linear(color.g) + .0722 * Linear(color.b)
end
function Inspector_UI_GetClassColor(class)
    if not class or not Inspector_ClassColors[class] then return C.TEXT_PRIMARY end
    if readableClassColors[class] then return readableClassColors[class] end
    local source = Inspector_ClassColors[class]
    local background = math.max(Luminance(C.BG_CARD), Luminance(C.BG_HOVER), Luminance(C.BG_SELECTED))
    for step = 0, 10 do
        local blend = step / 10
        local color = { r = source.r + (1 - source.r) * blend, g = source.g + (1 - source.g) * blend, b = source.b + (1 - source.b) * blend }
        if (Luminance(color) + .05) / (background + .05) >= 4.5 then readableClassColors[class] = color; return color end
    end
    return C.TEXT_PRIMARY
end

-- Use the client's built-in sans-serif font; no font addon is required.
function Inspector_UI_MakeText(parent, name, layer, template)
    local fs = parent:CreateFontString(name, layer, template)
    local fontSize = template and string.find(template, "Large") and 18
        or (template and string.find(template, "Small") and 11 or 13)
    fs:SetFont("Fonts\\ARIALN.TTF", Inspector_UI_FontSize(fontSize), "")
    fs:SetShadowOffset(0, 0)
    return fs
end

-- ============================================================
-- ELVUI SKIN DISPATCHER
-- ============================================================
function Inspector_UI_Skin(widget, widgetType)
    -- Inspector owns its surfaces so external skins cannot replace the theme.
    if widget.inspectorStyled then return end
    if widgetType == "scrollbar" then
        widget:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
        widget:SetBackdropColor(UC(C.BG_INPUT))
        local thumb = widget.GetThumbTexture and widget:GetThumbTexture()
        if thumb then
            thumb:SetTexture("Interface\\Buttons\\WHITE8X8")
            thumb:SetVertexColor(UC(C.PURPLE))
        end
        local name = widget.GetName and widget:GetName()
        if name then
            for _, suffix in ipairs({ "ScrollUpButton", "ScrollDownButton" }) do
                local arrow = _G[name .. suffix]
                if arrow then
                    local texture = arrow:GetNormalTexture()
                    if texture then texture:SetVertexColor(UC(C.TEXT_SEC)) end
                    texture = arrow:GetPushedTexture()
                    if texture then texture:SetVertexColor(UC(C.PURPLE)) end
                end
            end
        end
        return
    end
    if not ElvUI then return end
    local ok, E = pcall(function() return unpack(ElvUI) end)
    if not ok or not E then return end
    local S = E:GetModule("Skins")
    if not S then return end
    if     widgetType == "button"      then pcall(function() S:HandleButton(widget) end)
    elseif widgetType == "editbox"     then pcall(function() S:HandleEditBox(widget) end)
    elseif widgetType == "checkbox"    then -- custom skinned, preserve the check indicator
    elseif widgetType == "scrollbar"   then pcall(function() S:HandleScrollBar(widget) end)
    elseif widgetType == "closebutton" then pcall(function() S:HandleCloseButton(widget) end)
    elseif widgetType == "panel"       then pcall(function() widget:StripTextures(false); widget:CreateBackdrop("Transparent") end)
    end
end

-- ============================================================
-- INTERNAL HELPERS
-- ============================================================
local SOLID_TEX = "Interface\\Buttons\\WHITE8X8"
local openDropdown
local function CloseDropdown(except)
    if openDropdown and openDropdown ~= except then openDropdown:CloseMenu() end
end

local function ApplyCardBackdrop(frame, bgCol, borderCol)
    local bg = bgCol or C.BG_CARD
    local bd = borderCol or C.BORDER_BASE
    frame:SetBackdrop({ bgFile = SOLID_TEX, edgeFile = SOLID_TEX,
        tile = true, tileSize = 8, edgeSize = 1,
        insets = { left = 0, right = 0, top = 0, bottom = 0 } })
    frame:SetBackdropColor(UC(bg))
    frame:SetBackdropBorderColor(UC(bd))
    frame.inspectorStyled = true
end
Inspector_UI.ApplyBackdrop = ApplyCardBackdrop

function Inspector_UI_SetBorder(widget, r, g, b, a)
    if not widget then return end
    if widget.SetBackdropBorderColor then
        widget:SetBackdropBorderColor(r, g, b, a)
    end
    if widget.backdrop and widget.backdrop.SetBackdropBorderColor then
        widget.backdrop:SetBackdropBorderColor(r, g, b, a)
    end
end

-- ============================================================
-- CARD PANEL
-- ============================================================
function Inspector_UI_MakeCard(parent, opts)
    opts = opts or {}
    local frameType = opts.frameType or "Frame"
    local frame = CreateFrame(frameType, opts.name, parent)
    if opts.w then frame:SetWidth(opts.w) end
    if opts.h then frame:SetHeight(opts.h) end
    if opts.x and opts.y then
        frame:SetPoint("TOPLEFT", parent, "TOPLEFT", opts.x, opts.y)
    end
    ApplyCardBackdrop(frame, opts.bgColor, opts.borderColor)
    if opts.skinPanel then
        Inspector_UI_Skin(frame, "panel")
    end
    if opts.title then
        local fs = Inspector_UI_MakeText(frame, nil, "OVERLAY", "GameFontNormalSmall")
        fs:SetPoint("TOPLEFT", frame, "TOPLEFT", 10, -7)
        fs:SetTextColor(UC(C.TEXT_SEC))
        fs:SetText(string.upper(opts.title))
        frame.titleFS = fs
    end
    return frame
end

-- ============================================================
-- BUTTON
-- ============================================================
function Inspector_UI_MakeButton(parent, opts)
    opts = opts or {}
    local btn = CreateFrame("Button", opts.name, parent)
    btn:ClearAllPoints()
    if opts.w then btn:SetWidth(opts.w) end
    btn:SetHeight(opts.h or 26)
    if opts.x and opts.y then btn:SetPoint("TOPLEFT", parent, "TOPLEFT", opts.x, opts.y) end
    ApplyCardBackdrop(btn)
    local label = Inspector_UI_MakeText(btn, nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", btn, "LEFT", 6, 0)
    label:SetPoint("RIGHT", btn, "RIGHT", -6, 0)
    label:SetJustifyH("CENTER")
    label:SetWordWrap(false)
    btn:SetFontString(label)
    btn.label = label
    btn.fs = label
    btn.variant = opts.variant or "secondary"
    local selectionBar = btn:CreateTexture(nil, "OVERLAY")
    selectionBar:SetPoint("BOTTOMLEFT", btn, "BOTTOMLEFT", 1, 0)
    selectionBar:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 0)
    selectionBar:SetHeight(2); selectionBar:SetTexture(UC(C.PURPLE)); selectionBar:Hide()
    btn.selectionBar = selectionBar
    btn:SetText(opts.text or "")

    local function Paint(self)
        local bg, bd, fg = C.BG_ROW_ALT, C.BORDER_BASE, C.TEXT_PRIMARY
        if self.variant == "primary" then
            bg, bd, fg = C.ACCENT, C.ACCENT, C.TEXT_ON_ACCENT
        elseif self.variant == "danger" then
            bg, bd, fg = C.BG_CARD, C.DANGER, C.DANGER
        elseif self.selected then
            bg, bd, fg = C.BG_SELECTED, C.PURPLE, C.TEXT_PRIMARY
        end
        if self.hovered then
            bd = self.variant == "primary" and C.TEXT_PRIMARY or C.PURPLE
            if self.variant ~= "primary" then bg = C.BG_HOVER end
        end
        if self.pressed then bg, fg = C.BG_SELECTED, C.TEXT_PRIMARY end
        if self.labelColor then fg = self.labelColor end
        if self:IsEnabled() == 0 or self:IsEnabled() == false then
            bg, bd, fg = C.BG_INPUT, self.selected and C.PURPLE or C.BORDER_BASE, C.TEXT_MUTED
        end
        if self.selected then selectionBar:Show() else selectionBar:Hide() end
        self:SetBackdropColor(UC(bg))
        self:SetBackdropBorderColor(UC(bd))
        self.label:SetTextColor(UC(fg))
    end
    function btn:SetSelected(selected) self.selected = selected == true; Paint(self) end
    function btn:SetVariant(variant) self.variant = variant; Paint(self) end
    function btn:SetLabelColor(color) self.labelColor = color; Paint(self) end
    function btn:SetTooltip(tooltip) self.tooltip = tooltip end
    btn.tooltip = opts.tooltip
    local enable, disable = btn.Enable, btn.Disable
    function btn:Enable() enable(self); Paint(self) end
    function btn:Disable() disable(self); self.pressed = false; Paint(self) end
    btn:SetScript("OnMouseDown", function(self) self.pressed = true; Paint(self) end)
    btn:SetScript("OnMouseUp", function(self) self.pressed = false; Paint(self) end)
    Paint(btn)
    if opts.onClick then
        btn:SetScript("OnClick", function(self, button, down)
            CloseDropdown(self)
            PlaySound("igMainMenuOption")
            opts.onClick(self, button, down)
        end)
    end
    btn:SetScript("OnEnter", function(self)
        self.hovered = true
        Paint(self)
        local tooltip = self.tooltip
        if tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            if type(tooltip) == "table" then
                GameTooltip:AddLine(tooltip[1] or "", 1, 0.82, 0)
                for i = 2, #tooltip do GameTooltip:AddLine(tooltip[i], 0.9, 0.9, 0.9, true) end
            else
                GameTooltip:AddLine(tostring(tooltip), 0.9, 0.9, 0.9, true)
            end
            GameTooltip:Show()
        end
    end)
    btn:SetScript("OnLeave", function(self)
        self.hovered, self.pressed = false, false
        Paint(self)
        GameTooltip:Hide()
    end)
    Inspector_UI_Skin(btn, "button")
    return btn
end

-- ============================================================
-- EDIT BOX
-- ============================================================
function Inspector_UI_MakeEditBox(parent, opts)
    opts = opts or {}
    local eb = CreateFrame("EditBox", opts.name, parent)
    eb:ClearAllPoints()
    if opts.w then eb:SetWidth(opts.w) end
    eb:SetHeight(opts.h or 20)
    if opts.x and opts.y then eb:SetPoint("TOPLEFT", parent, "TOPLEFT", opts.x, opts.y) end
    eb:SetAutoFocus(false)
    eb:SetFontObject(opts.font or "GameFontHighlightSmall")
    if not opts.font then eb:SetFont("Fonts\\ARIALN.TTF", Inspector_UI_FontSize(12), "") end
    eb:SetTextColor(UC(C.TEXT_PRIMARY))
    eb:SetTextInsets(6, 6, 2, 2)
    if opts.multiLine then eb:SetMultiLine(true) end
    ApplyCardBackdrop(eb, C.BG_INPUT, C.BORDER_BASE)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEnterPressed",  function(self)
        if opts.onEnter then opts.onEnter(self) else self:ClearFocus() end
    end)
    eb:SetScript("OnEditFocusGained", function(self) CloseDropdown(); self:SetBackdropBorderColor(UC(C.BORDER_FOCUS)) end)
    eb:SetScript("OnEditFocusLost",   function(self) self:SetBackdropBorderColor(UC(C.BORDER_BASE)) end)
    if opts.onChanged then eb:SetScript("OnTextChanged", opts.onChanged) end
    if not opts.multiLine then
        Inspector_UI_Skin(eb, "editbox")
    end
    return eb
end

-- Native edit-box Tab traversal; Shift-Tab moves backwards without taking
-- keyboard input away from the game when the fields are not focused.
function Inspector_UI_LinkEditBoxes(fields)
    for index, field in ipairs(fields) do
        local position = index
        field:SetScript("OnTabPressed", function(self)
            self:ClearFocus()
            local direction = IsShiftKeyDown() and -1 or 1
            local nextField = fields[(position - 1 + direction) % #fields + 1]
            nextField:SetFocus(); nextField:HighlightText()
        end)
    end
end

function Inspector_UI_MakeScrollEditBox(parent, opts)
    opts = opts or {}
    local w = opts.w or 400
    local h = opts.h or 150
    local name = opts.name

    local container = CreateFrame("Frame", name and (name .. "Container") or nil, parent)
    container:SetSize(w, h)
    if opts.x and opts.y then
        container:SetPoint("TOPLEFT", parent, "TOPLEFT", opts.x, opts.y)
    end
    ApplyCardBackdrop(container, C.BG_INPUT, C.BORDER_BASE)

    local sfName = name and (name .. "Scroll") or nil
    local sf = CreateFrame("ScrollFrame", sfName, container, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", container, "TOPLEFT", 6, -6)
    sf:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", -26, 6)
    sf:SetFrameLevel(container:GetFrameLevel() + 1)

    local eb = CreateFrame("EditBox", name, sf)
    eb:SetMultiLine(true)
    eb:SetAutoFocus(false)
    eb:EnableMouse(true)
    eb:SetFontObject(opts.font or "GameFontHighlightSmall")
    if not opts.font then eb:SetFont("Fonts\\ARIALN.TTF", Inspector_UI_FontSize(12), "") end
    eb:SetTextColor(UC(C.TEXT_PRIMARY))
    eb:SetWidth(w - 34)
    eb:SetHeight(h - 12)
    eb:SetFrameLevel(sf:GetFrameLevel() + 2)
    eb:SetTextInsets(2, 2, 2, 2)
    eb.isSettingText = false
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    eb:SetScript("OnEditFocusGained", function(self)
        CloseDropdown()
        container:SetBackdropBorderColor(UC(C.BORDER_FOCUS))
    end)
    eb:SetScript("OnEditFocusLost", function(self)
        container:SetBackdropBorderColor(UC(C.BORDER_BASE))
    end)
    eb:SetScript("OnTextChanged", function(self, isUserInput, ...)
        sf:UpdateScrollChildRect()
        if not self.isSettingText and opts.onChanged then
            opts.onChanged(self, isUserInput, ...)
        end
    end)

    if ScrollingEdit_OnCursorChanged then
        eb:SetScript("OnCursorChanged", ScrollingEdit_OnCursorChanged)
    end
    if ScrollingEdit_OnUpdate then
        sf:SetScript("OnUpdate", function(self, elapsed)
            ScrollingEdit_OnUpdate(self, elapsed, eb)
        end)
    end

    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, delta)
        local cur = self:GetVerticalScroll()
        local maxScroll = self:GetVerticalScrollRange()
        local step = 20
        if delta > 0 then
            self:SetVerticalScroll(math.max(0, cur - step))
        else
            self:SetVerticalScroll(math.min(maxScroll, cur + step))
        end
    end)

    sf:SetScrollChild(eb)

    local scrollBar = sfName and _G[sfName .. "ScrollBar"]
    if scrollBar then
        Inspector_UI_Skin(scrollBar, "scrollbar")
    end

    function eb:SetScrollText(txt)
        self.isSettingText = true
        self:SetText(txt or "")
        self:SetCursorPosition(0)
        sf:SetVerticalScroll(0)
        sf:UpdateScrollChildRect()
        self.isSettingText = false
    end

    container:SetScript("OnShow", function()
        eb:SetCursorPosition(0)
        sf:SetVerticalScroll(0)
        sf:UpdateScrollChildRect()
    end)

    container.editBox     = eb
    container.scrollFrame = sf
    eb.container          = container
    eb.scrollFrame        = sf

    function container:SetText(txt)
        eb:SetScrollText(txt)
    end
    function container:GetText()
        return eb:GetText()
    end

    return container, eb
end


-- ============================================================
-- CHECKBOX
-- ============================================================
-- CHECKBOX
-- ============================================================
function Inspector_UI_MakeCheckBox(parent, opts)
    opts = opts or {}
    local size = opts.size or 18
    local cb = CreateFrame("CheckButton", opts.name, parent)
    cb:SetSize(size, size)
    if opts.x and opts.y then cb:SetPoint("TOPLEFT", parent, "TOPLEFT", opts.x, opts.y) end

    -- Custom box styling (always visible, dark theme with crisp border)
    cb:SetBackdrop({
        bgFile   = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Buttons\\WHITE8X8",
        tile = true, tileSize = 8, edgeSize = 1,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
    })
    cb:SetBackdropColor(UC(C.BG_INPUT))
    cb:SetBackdropBorderColor(UC(C.BORDER_BASE))

    -- Custom Check Indicator texture
    local check = cb:CreateTexture(opts.name and (opts.name .. "Check") or nil, "OVERLAY")
    check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    check:SetPoint("CENTER", cb, "CENTER", 1, 0)
    check:SetSize(size + 6, size + 6)
    check:SetVertexColor(UC(C.ACCENT))
    check:Hide()
    cb.check = check

    -- Highlight on hover
    local hl = cb:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(cb)
    hl:SetTexture(C.PURPLE.r, C.PURPLE.g, C.PURPLE.b, 0.15)
    hl:SetBlendMode("ADD")

    -- Label text
    local textObj = opts.name and _G[opts.name .. "Text"]
    if not textObj then
        textObj = Inspector_UI_MakeText(cb, opts.name and (opts.name .. "Text") or nil, "ARTWORK", "GameFontNormalSmall")
    else
        textObj:ClearAllPoints()
    end
    textObj:SetPoint("LEFT", cb, "RIGHT", 6, 0)
    textObj:SetFont("Fonts\\ARIALN.TTF", Inspector_UI_FontSize(11), "")
    textObj:SetText(opts.label or "")
    textObj:SetTextColor(UC(C.TEXT_PRIMARY))
    cb.text = textObj

    -- Expand hit rectangle so clicking the label text also toggles the checkbox
    -- Dynamically measure label string width to avoid hit rectangle overlap with adjacent columns/checkboxes
    local labelWidth = opts.labelWidth
    if not labelWidth then
        local strW = textObj and textObj:GetStringWidth()
        if strW and strW > 0 then
            labelWidth = math.ceil(strW) + 8
        elseif opts.label and opts.label ~= "" then
            labelWidth = 80
        else
            labelWidth = 0
        end
    end
    cb:SetHitRectInsets(0, -labelWidth, 0, 0)

    function cb:SetLabel(newLabel, customWidth)
        if self.text then
            self.text:SetText(newLabel or "")
            local w = customWidth
            if not w then
                local sw = self.text:GetStringWidth()
                w = (sw and sw > 0) and (math.ceil(sw) + 8) or 0
            end
            self:SetHitRectInsets(0, -w, 0, 0)
        end
    end

    -- SetChecked method
    cb.checked = false
    function cb:SetChecked(val)
        local isChecked = (val == true or val == 1)
        self.checked = isChecked
        if isChecked then
            self.check:Show()
            self:SetBackdropColor(UC(C.BG_SELECTED))
            self:SetBackdropBorderColor(UC(C.PURPLE))
        else
            self.check:Hide()
            self:SetBackdropColor(UC(C.BG_INPUT))
            self:SetBackdropBorderColor(UC(C.BORDER_BASE))
        end
    end

    function cb:GetChecked()
        return self.checked and 1 or nil
    end

    -- Initial value from dbTable
    if opts.dbTable and opts.dbKey ~= nil then
        local val = opts.dbTable[opts.dbKey]
        cb:SetChecked(val == true or (val ~= false and val ~= nil and val ~= 0))
    else
        cb:SetChecked(opts.checked or false)
    end

    -- OnClick handler
    cb:SetScript("OnClick", function(self)
        CloseDropdown()
        local newState = not self.checked
        self:SetChecked(newState)
        if newState then
            PlaySound("igMainMenuOptionCheckBoxOn")
        else
            PlaySound("igMainMenuOptionCheckBoxOff")
        end
        if opts.dbTable and opts.dbKey then
            opts.dbTable[opts.dbKey] = newState
        end
        if opts.onChanged then
            opts.onChanged(self, newState)
        end
    end)

    cb:SetScript("OnEnter", function(self)
        self:SetBackdropBorderColor(UC(C.PURPLE))
        if opts.tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:ClearLines()
            if type(opts.tooltip) == "table" then
                GameTooltip:AddLine(opts.tooltip[1] or "", 1, 0.82, 0)
                for i = 2, #opts.tooltip do GameTooltip:AddLine(opts.tooltip[i], 0.9, 0.9, 0.9) end
            else
                GameTooltip:AddLine(tostring(opts.tooltip), 0.9, 0.9, 0.9)
            end
            GameTooltip:Show()
        end
    end)

    cb:SetScript("OnLeave", function(self)
        if self.checked then
            self:SetBackdropBorderColor(UC(C.PURPLE))
        else
            self:SetBackdropBorderColor(UC(C.BORDER_BASE))
        end
        GameTooltip:Hide()
    end)

    return cb
end

Inspector_UI_MakeCheck = Inspector_UI_MakeCheckBox
Inspector_UI.MakeCheck = Inspector_UI_MakeCheckBox
Inspector_UI.MakeCheckBox = Inspector_UI_MakeCheckBox

-- ============================================================
-- SCROLL FRAME
-- ============================================================
Inspector_UI.SHELL_W   = 530
Inspector_UI.SHELL_H   = 620
Inspector_UI.TITLE_H   = 36
Inspector_UI.NAV_W     = 0
Inspector_UI.PADDING   = 10
Inspector_UI.FOOTER_H  = 24
Inspector_UI.CONTENT_W = 510
Inspector_UI.CONTENT_H = 504

function Inspector_UI_MakeScrollFrame(parent, opts)
    opts = opts or {}
    local sf = CreateFrame("ScrollFrame", opts.name, parent, "UIPanelScrollFrameTemplate")
    local rightPad = opts.rightPad or 24
    if opts.x and opts.y then
        sf:SetPoint("TOPLEFT", parent, "TOPLEFT", opts.x, opts.y)
    end
    if opts.x2 and opts.y2 then
        sf:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", opts.x2 - rightPad, opts.y2)
    elseif opts.w and opts.h then
        sf:SetSize(opts.w - rightPad, opts.h)
    end

    local scrollBar = opts.name and _G[opts.name .. "ScrollBar"]
    if scrollBar then
        scrollBar:ClearAllPoints()
        scrollBar:SetPoint("TOPLEFT", sf, "TOPRIGHT", 4, -16)
        scrollBar:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", 4, 16)
        scrollBar:SetWidth(16)
        Inspector_UI_Skin(scrollBar, "scrollbar")
    end

    local content = CreateFrame("Frame", (opts.name and opts.name .. "Content") or nil, sf)
    local curW = opts.w or (parent:GetWidth() and parent:GetWidth() > 0 and parent:GetWidth()) or (Inspector_UI and Inspector_UI.CONTENT_W) or 875
    local contentW = curW - rightPad - (opts.x or 0) + (opts.x2 or 0)
    if contentW <= 0 then contentW = curW - rightPad end
    content:SetWidth(contentW)
    content:SetHeight(opts.contentH or 400)
    sf:SetScrollChild(content)

    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, delta)
        local cur = self:GetVerticalScroll()
        local maxScroll = self:GetVerticalScrollRange()
        local step = 32
        if delta > 0 then
            self:SetVerticalScroll(math.max(0, cur - step))
        else
            self:SetVerticalScroll(math.min(maxScroll, cur + step))
        end
    end)

    return sf, content
end

-- ============================================================
-- COLOR STRING HELPERS
-- ============================================================
local function FmtColor(col, text)
    return string.format("|cff%02x%02x%02x%s|r",
        math.floor(col.r * 255), math.floor(col.g * 255), math.floor(col.b * 255), tostring(text))
end

function Inspector_UI_AccentStr(text)   return FmtColor(C.ACCENT, text) end
function Inspector_UI_DangerStr(text)   return FmtColor(C.DANGER, text) end
function Inspector_UI_MutedStr(text)    return FmtColor(C.TEXT_MUTED, text) end

-- Native dropdowns shared by raid filters and recruitment. Menus are local to
-- the addon window, close on another control, and never require a scroll panel.
function Inspector_UI_MakeDropdown(parent, opts)
    local control
    control = Inspector_UI_MakeButton(parent, { name = opts.name, x = opts.x, y = opts.y, w = opts.w,
        h = opts.h or 26, text = opts.text or "Choose...", onClick = function()
            if openDropdown == control then control:CloseMenu() else control:OpenMenu() end
        end })
    control.label:SetJustifyH("LEFT")
    control.label:SetPoint("RIGHT", control, "RIGHT", -22, 0)
    local arrow = Inspector_UI_MakeText(control, nil, "OVERLAY", "GameFontNormalSmall")
    arrow:SetPoint("RIGHT", control, "RIGHT", -7, 0); arrow:SetText("v"); arrow:SetTextColor(UC(C.TEXT_SEC))
    -- Menus belonging to scrolled forms can escape the scroll viewport.
    local menu = CreateFrame("Frame", opts.name and (opts.name .. "Menu"), opts.menuParent or control)
    menu:SetWidth(opts.menuWidth or opts.w)
    menu:SetPoint("TOPLEFT", control, "BOTTOMLEFT", 0, -3)
    menu:SetFrameStrata("FULLSCREEN_DIALOG"); menu:SetFrameLevel(control:GetFrameLevel() + 40)
    Inspector_UI.ApplyBackdrop(menu, C.BG_CARD, C.PURPLE); menu:Hide()
    control.menu, control.items = menu, {}
    function control:CloseMenu() menu:Hide(); if openDropdown == self then openDropdown = nil end end
    function control:SetValue(value)
        self.value = value
        for i, option in ipairs(self.options or {}) do
            self.items[i]:SetSelected(option.value == value)
            if option.value == value then self:SetText(option.label) end
        end
    end
    function control:SetOptions(options)
        self.options = options
        for _, item in ipairs(self.items) do item:Hide() end
        menu:SetHeight(#options * 24 + 8)
        for i, option in ipairs(options) do
            if not self.items[i] then
                self.items[i] = Inspector_UI_MakeButton(menu, { name = opts.name and (opts.name .. "Option_" .. i),
                    x = 4, y = -4 - (i - 1) * 24, w = menu:GetWidth() - 8, h = 23,
                    onClick = function(self)
                        local chosen = self.option
                        control:CloseMenu(); control:SetValue(chosen.value)
                        if opts.onChanged then opts.onChanged(chosen.value) end
                    end })
                self.items[i].label:SetJustifyH("LEFT")
            end
            local item = self.items[i]; item.option = option; item:SetText(option.label); item:Show()
        end
        self:SetValue(self.value)
    end
    function control:OpenMenu()
        CloseDropdown(self); openDropdown = self
        menu:ClearAllPoints()
        local bottom = InspectorFrame and InspectorFrame:GetBottom()
        if bottom and self:GetBottom() - menu:GetHeight() - 3 < bottom + Inspector_UI.FOOTER_H then
            menu:SetPoint("BOTTOMLEFT", self, "TOPLEFT", 0, 3)
        else
            menu:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, -3)
        end
        menu:Show()
    end
    control:SetScript("OnHide", function() control:CloseMenu() end)
    control:SetOptions(opts.options or {}); control:SetValue(opts.value)
    return control
end

-- ============================================================
-- THEME FALLBACKS
-- UI/Inspector_UI_Theme.lua replaces these. The client reads an addon's file
-- list only at startup, so after an update a /reload can run without that
-- file; the window then keeps the default look instead of failing to build.
-- ============================================================
local fallbackTheme = { key = "default", label = "Default",
    description = "Restart the game client to load the other themes." }
Inspector_UI_Themes = Inspector_UI_Themes or { fallbackTheme }
function Inspector_UI_GetTheme(key)
    if key == nil or key == "default" then return fallbackTheme end
end
function Inspector_UI_StyleHeading(fs) return fs end
function Inspector_UI_TabText(text) return text end
function Inspector_UI_StyleTab(button) return button end
function Inspector_UI_DecorateWindow() end
