-- Display the FOB queue on matching Blizzard gamepad action slots.
local _, ns = ...
local cues = {}
local visible = {}
local updateCount = 0
local sides = {"Left", "Right"}
local anchors = {"TopCenteredAnchor", "LeftCenteredAnchor", "RightCenteredAnchor", "BottomCenteredAnchor"}
local outlineTexture = "Interface\\AddOns\\" .. ns.addon .. "\\Media\\native-outline"
local W, Theme = Polestar.Widgets, Polestar.Theme

local function GetCue(button)
    if cues[button] then return cues[button] end
    if ns.InCombat() then return nil end

    local cue = CreateFrame("Frame", nil, UIParent)
    cue:SetFrameStrata("HIGH")
    cue:SetPoint("TOPLEFT", button, "TOPLEFT")
    cue:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT")
    cue.glow = cue:CreateTexture(nil, "OVERLAY", nil, -1)
    cue.glow:SetPoint("TOPLEFT", cue, "TOPLEFT", -2, 2)
    cue.glow:SetPoint("BOTTOMRIGHT", cue, "BOTTOMRIGHT", 2, -2)
    cue.glow:SetTexture(outlineTexture)
    cue.glow:SetBlendMode("ADD")
    cue.outline = cue:CreateTexture(nil, "OVERLAY")
    cue.outline:SetAllPoints(cue)
    cue.outline:SetTexture(outlineTexture)
    cue.label = W.Text(cue, "heading", "accent")
    cue.label:SetPoint("BOTTOM", cue, "TOP", 0, 2)
    Theme.SetShadow(cue.label, true)
    cue:Hide()
    cues[button] = cue
    return cue
end

local function Action(slot)
    local kind, id = ns.SafeCall(GetActionInfo, slot)
    if ns.IsSecretValue(kind) or ns.IsSecretValue(id) then return end
    if (kind == "spell" or kind == "item") and type(id) == "number" then
        return kind .. ":" .. id
    end
end

local function DrawButton(button, entry, side)
    local cue = GetCue(button)
    if not entry or not cue then return false end
    local color = ns.SuggestionColor(entry)
    -- Face buttons use the circle. The D-pad uses the rounded square.
    local offset = side == "Left" and 0.5 or 0
    cue.glow:SetTexCoord(offset, offset + 0.5, 0, 1)
    cue.outline:SetTexCoord(offset, offset + 0.5, 0, 1)
    W.Color(cue.glow, color, Theme.ReduceMotion() and 0 or 0.70)
    W.Color(cue.outline, color)
    cue.label:SetText(entry.mark or tostring(entry.position))
    W.Color(cue.label, color)
    cue:SetAlpha(entry.ready and 1 or 0.65)
    if not visible[button] then cue:Show() end
    cue.lastUpdate = updateCount
    visible[button] = cue
    return true
end

local function Draw()
    local db = ns.Settings.Get()
    if not db.enabled or not db.nativeSuggestions then return 0, 0 end
    local root = _G.GamepadMainActionBarFrame
    if not root or not root:IsVisible() then return 0, 0 end

    local suggestions = {}
    for _, entry in ipairs(ns.Bridge.Suggestions(db.hintRows)) do
        local kind, id = ns.Bridge.CellAction(entry.slot)
        if kind and id then
            local key = kind .. ":" .. id
            if not suggestions[key] then suggestions[key] = entry end
        end
    end

    local buttons, matches = 0, 0
    local function Visit(button, side)
        local slot = ns.SafeCall(button.GetAttribute, button, "action")
        if slot == nil then slot = button.action end
        if ns.IsSecretValue(slot) or type(slot) ~= "number" or slot < 1 then return end
        buttons = buttons + 1
        if DrawButton(button, suggestions[Action(slot)], side) then matches = matches + 1 end
    end
    for _, anchorKey in ipairs(anchors) do
        local anchor = root.PageUnit and root.PageUnit[anchorKey]
        local bar = anchor and anchor.Bar
        if bar and bar:IsVisible() then
            for _, side in ipairs(sides) do
                local group = bar[side]
                for index = 1, 4 do
                    local button = group and group["ActionButton" .. index]
                    if button and button:IsVisible() then
                        Visit(button, side)
                    end
                end
            end
        end
    end
    -- Some layouts expose the buttons as children without PageUnit fields.
    if buttons == 0 then
        local function VisitChildren(frame)
            if not frame:IsVisible() then return end
            Visit(frame)
            if frame.GetChildren then
                for _, child in ipairs({frame:GetChildren()}) do VisitChildren(child) end
            end
        end
        VisitChildren(root)
    end
    return buttons, matches
end

local function Update()
    updateCount = updateCount + 1
    local buttons, matches = Draw()
    for button, cue in pairs(visible) do
        if cue.lastUpdate ~= updateCount then
            cue:Hide()
            visible[button] = nil
        end
    end
    return buttons, matches
end

ns.UpdateNativeSuggestions = Update
