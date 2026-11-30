-- The pad hint: which gamepad button holds the suggestion Forever One Button
-- is showing.
--
-- Forever One Button already draws the icons and the numbers on the grid; the
-- one thing a pad player cannot see there is a controller button. This strip
-- sits under its reminder row and repeats the same positions with the pad
-- glyph of the cell that holds each one. Regions only, so it is combat safe.
local _, ns = ...
local Hint = {}
ns.Hint = Hint

local MAX_ROWS = 6
local ROW_SIZE = 34
local STEP = 38
local HEIGHT = 44

local W, Theme = Polestar.Widgets, Polestar.Theme

local frame
local rowWidgets = {}

-- The frame the strip currently follows: nil until the first Anchor, SCREEN
-- when there is nothing to follow.
local SCREEN = {}
local watched = {}
local anchoredTo

local function CreateRow(index)
    local row = CreateFrame("Frame", nil, frame)
    row:SetSize(ROW_SIZE, ROW_SIZE)
    row:SetPoint("TOPLEFT", frame, "TOPLEFT", 4 + (index - 1) * STEP, -4)
    Theme.Skin(row, "panel")
    row.glyph = W.Text(row, "label", "text")
    row.glyph:SetPoint("TOP", row, "TOP", 0, -2)
    row.label = W.Text(row, "small", "accent")
    row.label:SetPoint("BOTTOM", row, "BOTTOM", 0, 1)
    row:Hide()
    return row
end

local function Follow()
    if frame then Hint.Anchor(true) end
end

-- Forever One Button can build these frames after this addon starts and can
-- move them later, so the ones seen are watched: a row that appears or changes
-- size pulls the strip at once instead of at the next redraw.
local function Watch(target)
    if not target or watched[target] then return end
    watched[target] = true
    target:HookScript("OnShow", Follow)
    target:HookScript("OnSizeChanged", Follow)
end

-- Point the strip at Forever One Button's reminder row, or at the queue strip
-- when that row does not exist. It runs with every redraw, so a row that is
-- created late, shown, resized or renamed is followed without hooking a name:
-- the target is re-read and compared, and the points are only reset when it
-- changed (or when a watched frame asks for a fresh point).
function Hint.Anchor(force)
    if not frame then return end
    local reminders = ns.Bridge.ReminderRow()
    local strip = ns.Bridge.Strip()
    Watch(reminders)
    Watch(strip)

    local target = reminders or strip
    local want = target or SCREEN
    if want == anchoredTo and not force then return end
    anchoredTo = want

    frame:ClearAllPoints()
    if not target then
        frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 30, 140)
        return
    end
    -- Forever One Button puts its reminder row 4px under the queue strip; the
    -- pad strip sits 4px under that row, the same gap.
    frame:SetPoint("TOPLEFT", target, "BOTTOMLEFT", 0, -4)
end

function Hint.Init()
    if frame then
        Hint.Anchor()
        return
    end
    frame = CreateFrame("Frame", "ForeverOneButtonPadHint", UIParent)
    frame:SetSize(4 + STEP, HEIGHT)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:EnableMouse(false)

    Theme.Skin(frame, "panel")
    local function scale()
        frame:SetScale(tonumber(Polestar.Get("ui.scale")) or 1)
    end
    scale()
    Polestar.On("SETTING_CHANGED", function(path)
        if path == nil or path == "" or path == "ui.scale" then scale() end
    end)

    for index = 1, MAX_ROWS do
        rowWidgets[index] = CreateRow(index)
    end
    frame:Hide()
    Hint.Anchor()
end

local function ColorFor(entry)
    if entry.mark == "!" then return "danger" end
    if entry.mark == "D" then return "warning" end
    if entry.position == 1 then return "accent" end
    if entry.burst then return "manual" end
    return "skipped"
end

local function DrawEntry(row, entry, style)
    local padKey = ns.Settings.CellKey(entry.slot)
    row.glyph:SetText(padKey and (ns.Pad.Glyph(padKey, style) or padKey) or "--")
    row.label:SetText(entry.mark or tostring(entry.position))
    W.Color(row.glyph, entry.ready and padKey and "text" or "textDim")
    W.Color(row.label, entry.ready and ColorFor(entry) or "textDim")
end

ns.SuggestionColor = ColorFor

-- Redrawn on every tick: a few SetText and SetColorTexture calls on regions,
-- cheaper than tracking what changed.
function Hint.Update()
    if not frame then return end
    Hint.Anchor()
    local db = ns.Settings.Get()
    local strip = ns.Bridge.Strip()
    if not ns.Settings.PaddlesEnabled() or not ns.Bridge.Loaded() or (strip and not strip:IsVisible()) then
        frame:Hide()
        return
    end

    local entries = ns.Bridge.Suggestions(db.hintRows)
    if #entries == 0 then
        frame:Hide()
        return
    end

    for index = 1, MAX_ROWS do
        local row = rowWidgets[index]
        local entry = entries[index]
        if entry then
            DrawEntry(row, entry, db.labels)
            row:Show()
        else
            row:Hide()
        end
    end

    local count = #entries
    if count > MAX_ROWS then count = MAX_ROWS end
    frame:SetSize(8 + count * STEP, HEIGHT)
    frame:Show()
end
