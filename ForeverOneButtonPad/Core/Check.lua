-- /fobpad check: one command that answers "do the pad bindings actually work".
--
-- It reports the applied mapping, then listens for a real pad press and the
-- cast that press should cause. Delivery (the client handing the button to
-- addons), the press button that forwards the click, and the cell that runs it
-- are different links, so the report names which one broke. The same window
-- counts presses against casts, so a button that fires more than once per
-- press reports itself instead of being guessed at.
--
-- /fobpad status prints only the report: no listening, no waiting.
local _, ns = ...
local Check = {}
ns.Check = Check

local WATCH_SECONDS = 12

local listener
local token = 0
local watching = false
local pressedKey
local pressedSlot
local presses = {} -- [pad button] = presses seen in this window
local fires = {}   -- [pad button] = casts from that button's cell

local function Stop()
    watching = false
    token = token + 1
    if listener then listener:Hide() end
end

local function Bump(tally, key)
    tally[key] = (tally[key] or 0) + 1
    return tally[key]
end

local function SlotForKey(key)
    for slot = 1, ns.MAX_SLOTS do
        if ns.Settings.CellKey(slot) == key then return slot end
    end
    return nil
end

local function OnPress(button)
    if not watching then return end
    pressedKey = button
    pressedSlot = SlotForKey(button)
    -- One line per button: a client that repeats the press must not fill chat.
    if Bump(presses, button) > 1 then return end
    if pressedSlot then
        ns.Print(string.format("pad delivered: %s (%s) -> cell %d",
            button, ns.Pad.Name(button) or "?", pressedSlot))
    else
        ns.Print(string.format("pad delivered: %s (%s), not mapped to a cell",
            button, ns.Pad.Name(button) or "?"))
    end
end

local function OnCast(spellID)
    if not watching or not pressedSlot then return end
    local kind, id = ns.Bridge.CellAction(pressedSlot)
    local name = ns.SpellName(spellID)
    local matches = kind == "spell" and (spellID == id or (name and name == ns.SpellName(id)))
    if not matches and kind ~= "item" then return end

    if Bump(fires, pressedKey) > 1 then return end
    ns.Print(string.format("bindings fire: %s pressed cell %d, and %s was cast",
        pressedKey, pressedSlot, name or tostring(spellID)))
    if kind == "item" then
        ns.Print("cell " .. pressedSlot .. " holds an item, so this only shows a cast followed; confirm the item itself was used")
    end
end

local function EnsureListener()
    if listener then return true end
    local frame = CreateFrame("Frame", "ForeverOneButtonPadCheck", UIParent)
    if type(frame.EnableGamePadButton) ~= "function" then return false end
    frame:SetSize(1, 1)
    frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    frame:EnableGamePadButton(true)
    frame:SetScript("OnGamePadButtonDown", function(_, button) OnPress(button) end)
    frame:SetScript("OnEvent", function(_, _, unit, _, spellID)
        if unit ~= "player" or ns.IsSecretValue(spellID) then return end
        local id = tonumber(spellID)
        if id then OnCast(id) end
    end)
    frame:RegisterEvent("UNIT_SPELLCAST_START")
    frame:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
    frame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    listener = frame
    return true
end

-- The window is over: one summary line, then only the buttons that did
-- something worth naming.
local function Finish()
    if not watching then return end
    local keys = {}
    for key in pairs(presses) do keys[#keys + 1] = key end
    for key in pairs(fires) do
        if not presses[key] then keys[#keys + 1] = key end
    end
    table.sort(keys)

    -- A button that never cast is either a press that did not reach the cell
    -- or a cell with nothing usable; on the cell path the first is likely
    -- enough to name the fix.
    local silent = ns.Bindings.mode == "cell"
            and "the press button did not reach the cell, which this client may not honour - /fobpad press direct binds the cell itself."
        or "the override did not fire, or that cell had nothing usable at that moment."
    local proved = 0
    local notes = {}
    for index = 1, #keys do
        local key = keys[index]
        local events, casts = presses[key] or 0, fires[key] or 0
        local name = ns.Pad.Name(key) or "?"
        if casts > 0 then proved = proved + 1 end
        if events > 0 and casts == 0 then
            notes[#notes + 1] = string.format("%s (%s) reached the addon but its cell never fired: %s", key, name, silent)
        end
        if casts > events and events > 0 then
            notes[#notes + 1] = string.format("%s (%s): %d pad press(es), %d fire(s) - the client repeated it while held.", key, name, events, casts)
        end
    end
    Stop()
    if #keys == 0 then
        ns.Print("no pad button reached the addon.")
        ns.Print("Nothing was pressed, or the client is not delivering pad buttons to addons: check GamePadEnable, and that the gamepad UI is not consuming the button.")
        return
    end
    ns.Print(string.format("check: %d of %d pressed button(s) fired their cell.", proved, #keys))
    for index = 1, #notes do
        ns.Print(notes[index])
    end
end

function Check.Watch()
    if not EnsureListener() then
        ns.Print("this client cannot report pad buttons to addons, so delivery cannot be verified here; the bindings above are applied.")
        return
    end
    Stop()
    watching = true
    pressedKey, pressedSlot = nil, nil
    presses, fires = {}, {}
    token = token + 1
    local mine = token
    listener:Show()
    ns.Print("press each mapped pad button once: " .. WATCH_SECONDS .. " seconds.")
    if C_Timer and C_Timer.After then
        C_Timer.After(WATCH_SECONDS, function()
            if mine == token then Finish() end
        end)
    end
end

local function DescribeConflict(row)
    local notes = {}
    if row.action then notes[#notes + 1] = "client binding " .. row.action end
    if row.foreverSlot then notes[#notes + 1] = "Forever One Button's own key on cell " .. row.foreverSlot end
    return string.format("%s is also used by %s", row.key, table.concat(notes, ", "))
end

local function PrintConflicts()
    local conflicts = ns.Bindings.Conflicts()
    for index = 1, #conflicts do
        ns.Print(DescribeConflict(conflicts[index]))
    end
end

-- The static half: found, mapping, applied overrides, conflicting buttons.
-- Returns true when the mapping is applied and worth watching.
function Check.Report()
    local environment = ns.Bridge.Environment()
    if not environment.fob then
        ns.Print("Forever One Button: not found - nothing to connect to on this client")
        return false
    end
    if ns.InCombat() then
        ns.Print("run /fobpad check out of combat: bindings cannot be applied in combat")
        return false
    end
    ns.Options.Hide()

    local db = ns.Settings.Get()
    if not db.enabled then
        ns.Print("the pad connection is off: /fobpad on, then run this again")
        return false
    end
    if not ns.Settings.PaddlesEnabled() then
        ns.Print("grid paddles are off; use /fobpad doctor for native cues or /fobpad paddles on for the grid press check")
        return false
    end

    local plan = ns.Bindings.Plan()
    if #plan == 0 then
        ns.Print("no cell has a pad button yet: /fobpad preset dpad4, or /fobpad bind 1 PAD1")
        return false
    end

    -- Apply now and report what actually happened, not what is saved.
    local ok, applied = ns.Bindings.Apply(true)
    if not ok then
        ns.Print("bindings could not be applied: " .. tostring(applied))
        return false
    end

    local mapped = {}
    local notes = {}
    local bound = 0
    for index = 1, #plan do
        local row = plan[index]
        if row.bound then
            bound = bound + 1
            mapped[#mapped + 1] = string.format("c%d=%s(%s)", row.slot, row.key,
                ns.Bridge.CellLabel(row.slot) or row.kind)
        else
            mapped[#mapped + 1] = string.format("c%d=%s", row.slot, row.key)
            if row.reserved then
                notes[#notes + 1] = string.format("c%d=%s is left to Forever One Button's own key on cell %d",
                    row.slot, row.key, row.reserved)
            else
                notes[#notes + 1] = string.format("c%d=%s: the cell is empty, so it is not bound", row.slot, row.key)
            end
        end
    end

    ns.Print(string.format("Forever One Button: found, v%s. Native gamepad: %s. Press path: %s.",
        tostring(ns.Bridge.Version() or "?"), environment.nativePad and "enabled" or "off",
        tostring(ns.Bindings.mode or "?")))
    ns.Print("mapped: " .. table.concat(mapped, " "))
    ns.Print(string.format("bindings applied: %d of %d bound cell(s).", applied or 0, bound))
    for index = 1, #notes do
        ns.Print(notes[index])
    end
    PrintConflicts()

    -- Nothing bound means there is no button to press: the notes above say why.
    return bound > 0
end

local function YesNo(value)
    return value and "yes" or "no"
end

local function HintTarget()
    local hint = _G.ForeverOneButtonPadHint
    if not hint then return "not created" end
    local _, relativeTo = hint:GetPoint(1)
    if not relativeTo then return "the screen" end
    if type(relativeTo.GetName) ~= "function" then return "an unnamed frame" end
    return relativeTo:GetName() or "an unnamed frame"
end

-- /fobpad env: what this client actually exposes. Read-only: it applies no
-- binding, moves no frame and changes no setting, so it is safe to run at any
-- time, including combat, and it is the quickest way to see which of the
-- addon's assumptions this client breaks.
function Check.Env()
    local environment = ns.Bridge.Environment()
    ns.Print(string.format("addon %s, Forever One Button %s (%s)",
        tostring(ns.AddOnVersion("ForeverOneButtonPad") or "?"),
        tostring(ns.Bridge.Version() or "?"),
        environment.fob and "loaded" or "not found"))
    ns.Print("native gamepad: " .. (environment.nativePad and "enabled" or "off"))
    ns.Print("pad button events: Frame:EnableGamePadButton " ..
        YesNo(type(UIParent.EnableGamePadButton) == "function"))
    ns.Print(string.format("override bindings: SetOverrideBindingClick %s, ClearOverrideBindings %s",
        YesNo(type(SetOverrideBindingClick) == "function"),
        YesNo(type(ClearOverrideBindings) == "function")))
    ns.Print(string.format("frames: reminders %s, queue strip %s, hint anchored to %s",
        YesNo(ns.Bridge.ReminderRow() ~= nil),
        YesNo(ns.Bridge.Strip() ~= nil),
        HintTarget()))

    -- The conflicts below already name every mapped key that something else
    -- uses, so the client's binding for each key is not listed again here.
    local mapped = {}
    for slot = 1, ns.MAX_SLOTS do
        local key = ns.Settings.CellKey(slot)
        if key then mapped[#mapped + 1] = string.format("c%d=%s", slot, key) end
    end
    ns.Print(#mapped == 0 and "mapped keys: none" or "mapped keys: " .. table.concat(mapped, " "))
    PrintConflicts()
    -- The same hint as a silent button in the check: on the cell path, a press
    -- that never fires is usually the press button not being honoured.
    local detail = ""
    if ns.Bindings.fallback then
        detail = " (" .. tostring(ns.Bindings.fallback) .. ")"
    elseif ns.Bindings.mode == "cell" then
        detail = " (self-test: " .. ns.Bindings.SelfTestLabel() .. ")"
    end
    local hint = ns.Bindings.mode == "cell" and (ns.Bindings.applied or 0) > 0
        and " (a press that never fires: /fobpad press direct)"
        or ""
    ns.Print(string.format("press path: %s%s%s, bindings applied: %d, pending clear: %s",
        tostring(ns.Bindings.mode or "not applied yet"),
        detail,
        hint,
        ns.Bindings.applied or 0,
        YesNo(ns.Bindings.pendingClear)))
end

-- /fobpad check: the report above, then the watch for one real press.
function Check.Run()
    if not Check.Report() then return end
    Check.Watch()
end

-- /fobpad doctor: env, the report and a forced self-test in one pass, then one
-- verdict line. Nothing here detects anything new, and nothing here is a second
-- apply: the probe runs first so the report applies the path it just proved.
function Check.Doctor()
    if not ns.Settings.PaddlesEnabled() then
        local environment = ns.Bridge.Environment()
        local buttons, matches = ns.UpdateNativeSuggestions()
        ns.Print(string.format("native cues: %s, %d visible action buttons, %d highlighted; grid paddle bindings off",
            ns.Settings.Get().enabled and ns.Settings.Get().nativeSuggestions and "on" or "off", buttons, matches))
        ns.Print("Forever One Button: " .. (environment.fob and ("loaded, v" .. tostring(ns.Bridge.Version() or "?")) or "not found"))
        return
    end
    if ns.InCombat() then
        ns.Print("doctor: run this out of combat - the self-test clicks a secure button")
        return
    end
    ns.Bindings.SelfTest(true)
    Check.Env()
    if not Check.Report() then
        ns.Print("doctor: not ready - the lines above name the reason.")
        return
    end

    -- A successful report has always applied a path, so mode is never nil here.
    local buttons = ns.Bindings.applied or 0
    if ns.Bindings.mode == "cell" then
        local probe = "forwards"
        if ns.Bindings.pressTest ~= "forwards" then
            probe = "unproved (self-test: " .. ns.Bindings.SelfTestLabel()
                .. "), so /fobpad check is the one to run"
        end
        ns.Print(string.format("doctor: ready - %d pad button(s) on the cell path, press path %s.", buttons, probe))
    else
        ns.Print(string.format("doctor: ready - %d pad button(s) bound directly to the cells.", buttons))
    end
end
