-- Options: the status, the presets, and the cells that have a pad button.
-- One column of rows, each changed with Left/Right, a click, or the pad. The
-- window owns the pad while it is open, so its rows can be reached without a
-- mouse.
local _, ns = ...
local Options = {}
ns.Options = Options

local W, Theme = Polestar.Widgets, Polestar.Theme
local frame, statusText, scroll, feedback
local rowWidgets = {}
local rows = {}
local selected = 1
local capturing -- the cell waiting for the next pad button, if any

local ROW_HEIGHT = 32
local MAX_ROW_WIDGETS = ns.MAX_SLOTS + 3
local HEADER_HEIGHT = 148
local BOTTOM_PADDING = 18
local PRESET_KEYS = ns.Settings.PRESET_ORDER

local function CyclePreset(direction)
    local db = ns.Settings.Get()
    local index = 1
    for position = 1, #PRESET_KEYS do
        if PRESET_KEYS[position] == db.preset then index = position end
    end
    index = (index - 1 + (direction or 1)) % #PRESET_KEYS + 1
    local ok, message = ns.Settings.UsePreset(PRESET_KEYS[index])
    if not ok then
        ns.Print(message)
        return
    end
    Options.MappingChanged()
end

local function CycleCellButton(slot, direction)
    -- Cycling edits the mapping by hand, so it takes the window out of capture:
    -- the next pad press should not overwrite the button just chosen.
    capturing = nil
    local current = ns.Settings.CellKey(slot)
    local index = 0
    if current then
        local info = ns.Pad.Info(current)
        index = info and info.index or 0
    end
    local count = ns.Pad.Count()
    index = index + (direction or 1)
    if index > count then index = 0 end
    if index < 0 then index = count end
    local key = index == 0 and "none" or ns.Pad.At(index)
    local ok, message = ns.Settings.SetCell(slot, key)
    if not ok then
        feedback = message
        ns.Print(message)
        return
    end
end

local function BuildRows()
    rows = {}

    rows[#rows + 1] = {
        label = "Native action-bar cues",
        value = function() return ns.Settings.Get().nativeSuggestions and "On" or "Off" end,
        step = function()
            local db = ns.Settings.Get()
            db.nativeSuggestions = not db.nativeSuggestions
            ns.Settings.Save("nativeSuggestions")
            ns.UpdateNativeSuggestions()
        end,
    }
    rows[#rows + 1] = {
        label = "Grid paddle bindings",
        value = function() return ns.Settings.Get().paddles and "On" or "Off" end,
        step = function()
            local db = ns.Settings.Get()
            db.paddles = not db.paddles
            ns.Settings.Save("paddles")
            ns.Hint.Update()
            Options.MappingChanged()
        end,
    }
    if not ns.Settings.Get().paddles then return end
    rows[#rows + 1] = {
        label = "Preset",
        value = function()
            local preset = ns.Settings.PRESETS[ns.Settings.Get().preset]
            return preset and preset.label or "custom"
        end,
        step = CyclePreset,
    }

    -- Only cells that hold a pad button, in cell order.
    for slot = 1, ns.MAX_SLOTS do
        do
            rows[#rows + 1] = {
                slot = slot,
                label = function()
                    local name = ns.Bridge.CellLabel(slot)
                    return string.format("Cell %d", slot) .. (name and ("  " .. name) or "  (empty)")
                end,
                value = function()
                    if capturing == slot then return "press a pad button" end
                    local key = ns.Settings.CellKey(slot)
                    if not key then return "none" end
                    return ns.Pad.Glyph(key, ns.Settings.LabelStyle()) or key
                end,
                step = function(direction)
                    CycleCellButton(slot, direction)
                end,
            }
        end
    end

end

local function CreateRowWidget(index)
    local row = W.Button(scroll.Child, "", function(_, button)
        if button == "RightButton" then
            Options.Activate(index, -1)
        else
            Options.Click(index)
        end
    end)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row:SetHeight(ROW_HEIGHT - 3)
    row.psHeight = ROW_HEIGHT - 3
    row:SetPoint("TOPLEFT", scroll.Child, "TOPLEFT", 2, -(index - 1) * ROW_HEIGHT)
    row:SetPoint("TOPRIGHT", scroll.Child, "TOPRIGHT", -W.ScrollBarRoom(scroll), -(index - 1) * ROW_HEIGHT)
    row.Label:ClearAllPoints()
    row.Label:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    row.Label:SetJustifyH("RIGHT")
    row.label = W.Text(row, "label", "text")
    row.label:SetPoint("LEFT", row, "LEFT", 8, 0)
    row.label:SetPoint("RIGHT", row.Label, "LEFT", -10, 0)
    row.label:SetJustifyH("LEFT")
    row.label:SetWordWrap(false)
    row.focus = row:CreateTexture(nil, "OVERLAY")
    row.focus:SetPoint("TOPLEFT", 2, -2)
    row.focus:SetPoint("BOTTOMLEFT", 2, 2)
    row.focus:SetWidth(3)
    row.focus:SetColorTexture(1, 1, 1, 1)
    W.Color(row.focus, "accent")
    row:SetScript("OnEnter", function(self)
        W.Tip(self, self.label:GetText(), { self.Label:GetText() }, "ANCHOR_RIGHT")
    end)
    row:SetScript("OnLeave", function(self) W.TipHide(self) end)
    row:Hide()
    return row
end

function Options.RefreshStatus()
    if not statusText then return end
    local environment = ns.Bridge.Environment()
    local db = ns.Settings.Get()
    local lines = {
        "Forever One Button: " .. (environment.fob
            and ("found, v" .. tostring(ns.Bridge.Version() or "?"))
            or "not found"),
        "Native gamepad: " .. (environment.nativePad and "enabled" or "off"),
        "Native cues: " .. (db.enabled and db.nativeSuggestions and "on" or "off")
            .. "  |  Grid paddles: " .. (ns.Settings.PaddlesEnabled() and "on" or "off"),
        capturing and ("Press a pad button for cell " .. capturing .. ". Escape cancels capture.")
            or (feedback or "Up/Down or Tab selects a row. Left/Right changes it. Enter captures or activates."),
    }
    statusText:SetText(table.concat(lines, "\n"))
end

function Options.Refresh()
    if not frame or not frame:IsShown() then return end
    if #rows == 0 then return end
    if selected > #rows then selected = #rows end
    if selected < 1 then selected = 1 end

    for index = 1, #rowWidgets do
        local widget = rowWidgets[index]
        local descriptor = rows[index]
        if descriptor then
            local label = descriptor.label
            if type(label) == "function" then
                local ok, text = pcall(label)
                label = ok and text or ""
            end
            widget.label:SetText(label)
            widget.Label:SetText(descriptor.value())
            widget.focus:SetShown(index == selected)
            W.Color(widget.Label, index == selected and "accent" or "buttonText")
            widget:Show()
        else
            widget:Hide()
        end
    end
    Options.RefreshStatus()
end

-- The window is only as tall as its rows: a preset line plus the cells that
-- are actually mapped.
local function Resize()
    if not frame then return end
    local scale = W.ScaleSetting("ui.menuScale") * W.SETTINGS_SCALE_BASE
    local width = math.min(550, UIParent:GetWidth() / scale - 24)
    local height = math.min(HEADER_HEIGHT + math.max(#rows, 2) * ROW_HEIGHT + BOTTOM_PADDING,
        UIParent:GetHeight() / scale - 24)
    frame:SetScale(scale)
    frame:SetSize(width, height)
    scroll.Child:SetWidth(scroll:GetWidth())
    W.SetScrollContent(scroll, #rows * ROW_HEIGHT, height - HEADER_HEIGHT - BOTTOM_PADDING)
end

function Options.Rebuild()
    if not frame then return end
    BuildRows()
    Resize()
    Options.Refresh()
end

-- The mapping changed under the window: a preset rewrites every cell, a bind
-- or a capture can give a cell a button it did not have. The armed cell may be
-- gone, so drop it and rebuild the rows. (Cycling one cell's button is the
-- exception: that row stays, so `none` stays reachable by cycling on.)
function Options.MappingChanged()
    capturing = nil
    Options.Rebuild()
end

-- Capture: click a cell row, press a pad button, and that cell takes the
-- button. The window already listens for pad buttons (the same
-- Frame:EnableGamePadButton mechanism /fobpad check uses), so capture only takes
-- priority over its navigation for the next press. The setting is saved and the
-- row redrawn; the overrides still wait for the window to close.
local function BindCaptured(key)
    local slot = capturing
    capturing = nil
    if not slot then return end
    -- The same refusals as /fobpad bind: combat, and a button another cell holds.
    local ok, message = ns.Settings.SetCell(slot, key)
    if not ok then
        ns.Print(message)
    else
        ns.Print(string.format("cell %d: %s (%s)", slot, key, ns.Pad.Name(key) or "?"))
    end
    feedback = ok and ("Assigned " .. key .. " to cell " .. slot .. ".") or message
    Options.MappingChanged()
end

-- Arm a cell: the next pad button the client reports goes to it. A row can
-- only be clicked while the window is up, so there is always a frame to listen
-- on; what may be missing is the listener itself.
local function Arm(slot)
    if ns.InCombat() then
        ns.Print("a pad button cannot be captured in combat")
        return
    end
    if type(frame.EnableGamePadButton) ~= "function" then
        feedback = "Button capture is unavailable on this client."
        ns.Print(feedback)
        ns.Print("use /fobpad bind " .. tostring(slot) .. " <button> instead")
        return
    end
    if capturing == slot then
        capturing = nil
        ns.Print("capture cancelled")
        return
    end
    capturing = slot
end

-- A left-click arms a cell row; everything else is the same step the arrows
-- take, so the error handling lives there once.
function Options.Click(index)
    local descriptor = rows[index]
    if not descriptor then return end
    if descriptor.slot then
        selected = index
        Arm(descriptor.slot)
        Options.Refresh()
        return
    end
    Options.Activate(index, 1)
end

function Options.Activate(index, direction)
    local descriptor = rows[index]
    if not descriptor then return end
    selected = index
    if type(descriptor.step) == "function" then
        local ok, message = pcall(descriptor.step, direction or 1)
        if not ok then
            ns.Print("error: " .. tostring(message))
        end
    end
    Options.Refresh()
end

local function Move(direction)
    if #rows == 0 then return end
    selected = selected + direction
    if selected < 1 then selected = #rows end
    if selected > #rows then selected = 1 end
    local top = (selected - 1) * ROW_HEIGHT
    local offset = scroll:GetVerticalScroll()
    if top < offset then W.ScrollTo(scroll, top)
    elseif top + ROW_HEIGHT > offset + scroll:GetHeight() then
        W.ScrollTo(scroll, top + ROW_HEIGHT - scroll:GetHeight())
    end
    Options.Refresh()
end

local function Build()
    frame = CreateFrame("Frame", "ForeverOneButtonPadFrame", UIParent)
    frame:Hide()
    frame:SetSize(550, 240)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    frame:SetFrameStrata("DIALOG")
    Theme.Skin(frame, "window")
    table.insert(UISpecialFrames, "ForeverOneButtonPadFrame")

    local logo = frame:CreateTexture(nil, "ARTWORK")
    logo:SetSize(24, 24)
    logo:SetPoint("TOPLEFT", 14, -12)
    ForeverPixels.PaintLogo(W, logo, "accent")
    local title = W.Text(frame, "title", "title")
    title:SetPoint("LEFT", logo, "RIGHT", 8, 0)
    title:SetText(ns.title)
    frame.Close = W.IconButton(frame, "close", 28, "Close", function() frame:Hide() end, 14)
    frame.Close:SetPoint("TOPRIGHT", -12, -10)
    W.FrameClose(frame, frame.Close)

    statusText = W.Text(frame, "body", "textDim")
    statusText:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -43)
    statusText:SetPoint("BOTTOMRIGHT", frame, "TOPRIGHT", -16, -HEADER_HEIGHT + 6)
    statusText:SetJustifyH("LEFT")
    statusText:SetJustifyV("TOP")

    scroll = W.Scroll(frame)
    scroll:SetPoint("TOPLEFT", 14, -HEADER_HEIGHT)
    scroll:SetPoint("BOTTOMRIGHT", -14, BOTTOM_PADDING)
    Theme.OnChanged(function()
        if frame:IsShown() then Resize() end
    end, true)
    Polestar.On("SETTING_CHANGED", function(path)
        if frame:IsShown() and (path == "ui.menuScale" or path == "ui" or path == "") then Resize() end
    end)

    for index = 1, MAX_ROW_WIDGETS do
        rowWidgets[index] = CreateRowWidget(index)
    end

    frame:SetScript("OnHide", function()
        capturing, feedback = nil, nil
        frame:EnableKeyboard(false)
        if type(frame.EnableGamePadButton) == "function" then
            frame:EnableGamePadButton(false)
        end
        ns.Bindings.Apply(true)
    end)

    frame:SetScript("OnKeyDown", function(self, key)
        local handled = key == "UP" or key == "DOWN" or key == "TAB" or key == "LEFT"
            or key == "RIGHT" or key == "ENTER" or key == "ESCAPE"
        if not ns.InCombat() then self:SetPropagateKeyboardInput(not handled) end
        if key == "UP" or (key == "TAB" and IsShiftKeyDown()) then Move(-1)
        elseif key == "DOWN" or key == "TAB" then Move(1)
        elseif key == "LEFT" then Options.Activate(selected, -1)
        elseif key == "RIGHT" then Options.Activate(selected, 1)
        elseif key == "ENTER" then Options.Click(selected)
        elseif key == "ESCAPE" then
            if capturing then capturing = nil; Options.Refresh() else self:Hide() end
        end
    end)

    -- Pad navigation. Only active while the window is open: the window also
    -- clears the cell bindings while it is shown, so a pad press here never
    -- casts anything.
    if type(frame.EnableGamePadButton) == "function" then
        frame:EnableGamePadButton(true)
        frame:SetScript("OnGamePadButtonDown", function(_, button)
            -- An armed cell takes the next press instead of navigating.
            if capturing then
                BindCaptured(button)
                return
            end
            if button == "PADDUP" then
                Move(-1)
            elseif button == "PADDDOWN" then
                Move(1)
            elseif button == "PADDLEFT" then
                Options.Activate(selected, -1)
            elseif button == "PADDRIGHT" or button == "PAD1" then
                Options.Activate(selected, 1)
            elseif button == "PAD2" or button == "PADBACK" then
                frame:Hide()
            end
        end)
    end
end

function Options.IsOpen()
    return frame ~= nil and frame:IsShown()
end

function Options.Edit()
    if ns.InCombat() then
        ns.Print("options cannot open in combat")
        return
    end
    if not frame then Build() end
    if frame:IsShown() then
        Options.Rebuild()
        return
    end
    -- The pad belongs to the window while it is open.
    local cleared, message = ns.Bindings.Clear()
    if not cleared then
        ns.Print("options could not pause pad bindings: " .. tostring(message))
        return
    end
    Options.Rebuild()
    frame:Show()
    frame:Raise()
    frame:EnableKeyboard(true)
    if type(frame.EnableGamePadButton) == "function" then
        frame:EnableGamePadButton(true)
    end
    Options.Refresh()
end

function Options.Hide()
    if not frame or not frame:IsShown() then return end
    frame:Hide()
end

function Options.Show()
    ForeverPixels.Open()
    local options = Polestar.UI.Options
    if not ns.InCombat() and options and options.frame and options.frame:IsShown() then
        options.Select("foreverpixels", ns.title)
    end
end

function Options.Toggle()
    if Options.IsOpen() then Options.Hide()
    elseif not ForeverPixels.ClosePolestar() then Options.Show() end
end
