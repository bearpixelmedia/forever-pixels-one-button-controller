-- The connection itself: override bindings from gamepad buttons to Forever One
-- Button's cells.
--
-- Two paths, and neither is owned by Forever One Button's grid: it clears the
-- overrides on its container every time it re-applies its cells, so these live
-- on this addon's own frame and the two never disturb each other.
--
--   cell   (default) the override lands on our own secure button for that
--          cell. It takes the click, acts on the release edge and forwards one
--          click to Forever One Button's cell, which still does the executing:
--          one press is one forward, whichever edge the client's own
--          action-bar setting would have used.
--   direct the override lands on Forever One Button's cell itself. This is the
--          fallback for a client that cannot build the press button or does not
--          honour its click, and it can be chosen with /fobpad press direct.
--
-- Bindings.mode records the path of the last Apply; Bindings.fallback says why
-- the press button was not used, when it was not.
local _, ns = ...
local Bindings = {}
ns.Bindings = Bindings

Bindings.applied = 0
Bindings.activeSignature = nil
Bindings.pendingClear = false
Bindings.mode = nil
Bindings.fallback = nil
Bindings.pressTest = nil     -- nil: not tested; else "forwards", "silent", "unknown"

local owner = CreateFrame("Frame", "ForeverOneButtonPadBindings", UIParent)
owner:SetSize(1, 1)
owner:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
owner:SetAlpha(0)
owner:Show()

local proxies = {}
local probe

local function ProxyName(slot)
    return "ForeverOneButtonPadPress" .. slot
end

-- A secure button whose whole action is "click that frame", acting on the
-- release edge. Built out of combat only: registering clicks and setting
-- attributes are protected. nil when this client cannot build it, and then the
-- caller falls back to direct.
local function PressButton(frameName, target)
    local created, frame = pcall(CreateFrame, "Button", frameName, owner, "SecureActionButtonTemplate")
    if not created or not frame then
        Bindings.fallback = "this client cannot create the addon's press button"
        return nil
    end
    frame:SetSize(1, 1)
    frame:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, 0)
    frame:SetAlpha(0)
    frame:Show()
    -- A button forwards to one target for its whole life, so this is set once.
    local configured = pcall(function()
        frame:RegisterForClicks("AnyDown", "AnyUp")
        frame:SetAttribute("useOnKeyDown", false)
        frame:SetAttribute("type1", "click")
        frame:SetAttribute("clickbutton", target)
    end)
    if not configured then
        Bindings.fallback = "this client cannot set up the addon's press button"
        return nil
    end
    return frame
end

local function Proxy(slot)
    local proxy = proxies[slot]
    if proxy then return proxy end
    proxy = PressButton(ProxyName(slot), "ForeverOneButtonCell" .. slot)
    if proxy then proxies[slot] = proxy end
    return proxy
end

-- The self-test pair: a throwaway press button and an ordinary button whose
-- OnClick only sets a flag. Built once, out of combat.
local function Probe()
    if probe then return probe end
    local created, target = pcall(CreateFrame, "Button", "ForeverOneButtonPadProbeTarget", owner)
    if not created or not target then return nil end
    target:SetSize(1, 1)
    target:SetPoint("TOPLEFT", owner, "TOPLEFT", 0, 0)
    target:SetAlpha(0)
    target:RegisterForClicks("AnyDown", "AnyUp")
    target:SetScript("OnClick", function(self) self.clicked = true end)
    local button = PressButton("ForeverOneButtonPadProbe", "ForeverOneButtonPadProbeTarget")
    if not button then return nil end
    probe = {button = button, target = target}
    return probe
end

-- The press path is proved, not assumed: the probe forwards one click to our own
-- button, and that button's flag says whether this client honoured the click
-- case at all. One click, out of combat, no cell touched, no cast. Only a click
-- that arrived nowhere downgrades the path; a probe that could not run leaves
-- it alone. `force` runs it again, for /fobpad selftest.
function Bindings.SelfTest(force)
    if force then Bindings.pressTest = nil end
    if Bindings.pressTest then return Bindings.pressTest end
    if ns.InCombat() then return "unknown" end

    local pair = Probe()
    local ran
    if pair then
        pair.target.clicked = false
        ran = pcall(pair.button.Click, pair.button, "LeftButton")
    end
    Bindings.pressTest = not ran and "unknown"
        or (pair.target.clicked and "forwards" or "silent")
    return Bindings.pressTest
end

-- For /fobpad selftest and /fobpad env.
function Bindings.SelfTestLabel()
    local state = Bindings.pressTest
    if state == "forwards" then return "forwards" end
    if state == "silent" then return "did not forward" end
    if state == "unknown" then return "could not run" end
    return "not run"
end

-- Every mapped cell, with whether it can be bound: an empty cell is left
-- alone so its pad button stays available, and a button Forever One Button
-- itself uses on another cell is left to Forever One Button.
function Bindings.Plan()
    local plan = {}
    if not ns.Bridge.Loaded() then return plan end
    for slot = 1, ns.MAX_SLOTS do
        local key = ns.Settings.CellKey(slot)
        if key then
            local kind, id = ns.Bridge.CellAction(slot)
            local reserved = ns.Bridge.ForeverKeySlot(key)
            plan[#plan + 1] = {
                slot = slot,
                key = key,
                kind = kind,
                id = id,
                reserved = reserved,
                bound = kind ~= nil and reserved == nil,
            }
        end
    end
    return plan
end

local function Desired()
    local desired = {}
    if not ns.Settings.PaddlesEnabled() then return desired end
    local plan = Bindings.Plan()
    for index = 1, #plan do
        local row = plan[index]
        if row.bound then desired[row.slot] = row.key end
    end
    return desired
end

-- "cell" when the self-test forwarded and every mapped button has a press
-- button, "direct" when the player asked for it or the client cannot do it.
local function PressPath()
    if ns.Settings.PressMode() == "direct" then
        Bindings.fallback = nil
        return "direct"
    end
    if Bindings.SelfTest() == "silent" then
        Bindings.fallback = "the press button did not forward a test click"
        return "direct"
    end
    Bindings.fallback = nil
    for slot = 1, ns.MAX_SLOTS do
        if ns.Settings.CellKey(slot) and not Proxy(slot) then return "direct" end
    end
    return "cell"
end

-- The client refuses override changes in combat, so a clear asked for then
-- cannot happen yet. Remember the request and leave the applied state alone:
-- reporting a clear that never happened is worse than waiting until combat
-- ends, when the next Apply clears for real.
function Bindings.Clear()
    if ns.InCombat() then
        Bindings.pendingClear = true
        return false, "bindings cannot be cleared in combat"
    end
    if type(ClearOverrideBindings) ~= "function" then
        return false, "this client does not expose override bindings"
    end
    -- Only report a clear that happened: the state below stays as it was when
    -- the client refuses.
    if not pcall(ClearOverrideBindings, owner) then
        return false, "the client refused to clear the overrides"
    end
    Bindings.pendingClear = false
    Bindings.applied = 0
    Bindings.activeSignature = nil
    return true
end

function Bindings.Apply(force)
    if ns.Options and ns.Options.IsOpen() then
        return false, "bindings are paused while options are open"
    end
    if not ns.Settings.PaddlesEnabled() then
        if not force and not Bindings.pendingClear and Bindings.applied == 0 then return true, 0 end
        local cleared, message = Bindings.Clear()
        if not cleared then return false, message end
        return true, 0
    end
    if ns.InCombat() then
        return false, "bindings cannot be applied in combat"
    end

    -- The path comes first: it is part of the signature, and deciding it is
    -- cheap once the self-test has run, so the 0.5 second poll stays cheap and
    -- only builds the mapping when the signature says something changed.
    local path = PressPath()
    local signature = ns.Bridge.BindingSignature() .. "|" .. path
    if not force and signature == Bindings.activeSignature then
        return true, Bindings.applied
    end
    if type(ClearOverrideBindings) ~= "function" or type(SetOverrideBindingClick) ~= "function" then
        return false, "this client does not expose override bindings"
    end

    local desired = Desired()
    local cleared, message = Bindings.Clear()
    if not cleared then return false, message end
    local applied = 0
    local failed = 0
    for slot = 1, ns.MAX_SLOTS do
        local key = desired[slot]
        if key then
            local name
            if path == "cell" then
                name = ProxyName(slot)
            else
                local cell = ns.Bridge.Cell(slot)
                if cell then name = ns.SafeCall(cell.GetName, cell) end
            end
            if type(name) == "string" and name ~= ""
                and pcall(SetOverrideBindingClick, owner, false, key, name, "LeftButton") then
                applied = applied + 1
            else
                failed = failed + 1
            end
        end
    end
    Bindings.mode = path
    Bindings.applied = applied
    if failed > 0 then
        return false, string.format("%d of %d pad bindings applied; retry pending", applied, applied + failed)
    end
    Bindings.activeSignature = signature
    Bindings.pendingClear = false
    return true, applied
end

-- Pad buttons that already do something else on this client: a binding in the
-- client's own table, or Forever One Button's own key on a cell.
function Bindings.Conflicts()
    local rows = {}
    for slot = 1, ns.MAX_SLOTS do
        local key = ns.Settings.CellKey(slot)
        if key then
            local action = ns.SafeCall(GetBindingAction, key)
            if type(action) ~= "string" or action == "" then action = nil end
            local foreverSlot = ns.Bridge.ForeverKeySlot(key)
            if action or foreverSlot then
                rows[#rows + 1] = {
                    key = key,
                    action = action,
                    foreverSlot = foreverSlot,
                }
            end
        end
    end
    return rows
end
