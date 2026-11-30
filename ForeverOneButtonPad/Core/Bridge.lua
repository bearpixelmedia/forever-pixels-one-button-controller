-- The connection to Forever One Button, read-only.
--
-- Forever One Button creates one named secure button per cell
-- (ForeverOneButtonCell1..20), parents them to ForeverOneButtonGrid and keeps a
-- queue strip (ForeverOneButtonQueueStrip). On every queue change it stores the
-- position of each suggestion on the cell frame itself: queuePosition,
-- queueReady, burst, and positionText ("1", "!", "D"). Nothing here writes to
-- those frames, and nothing is needed from the addon's private namespace.
local _, ns = ...
local Bridge = {}
ns.Bridge = Bridge

local function CellGlobal(slot)
    return _G["ForeverOneButtonCell" .. slot]
end

function Bridge.Cell(slot)
    if type(slot) ~= "number" then return nil end
    return CellGlobal(slot)
end

function Bridge.Grid()
    return _G.ForeverOneButtonGrid
end

function Bridge.Strip()
    return _G.ForeverOneButtonQueueStrip
end

-- The reminder row Forever One Button anchors below its strip.
function Bridge.ReminderRow()
    return _G.ForeverOneButtonReminders
end

function Bridge.Loaded()
    if _G.ForeverOneButtonGrid == nil then return false end
    return CellGlobal(1) ~= nil
end

function Bridge.Version()
    return ns.AddOnVersion("ForeverOneButton")
end

function Bridge.SetGridShown(shown)
    if ns.InCombat() then return false, "grid changes wait until you leave combat" end
    local grid = Bridge.Grid()
    local command = SlashCmdList and SlashCmdList.FOREVERONEBUTTON
    if not grid or type(command) ~= "function" then
        return false, "Forever One Button's grid command is unavailable"
    end
    if grid:IsShown() ~= shown then command(shown and "show" or "hide") end
    return grid:IsShown() == shown, "Forever One Button's grid did not change"
end

function Bridge.ApplyGridDefault()
    local db = ns.Settings.Get()
    if db.gridDefaultPending and Bridge.SetGridShown(false) then
        ns.ClearGridDefault()
    end
end

-- The action a cell executes right now, from its secure attributes. nil when
-- the cell is empty or its attributes are not readable (secret, or a reload in
-- combat before Forever One Button applied them).
function Bridge.CellAction(slot)
    local button = Bridge.Cell(slot)
    if not button or type(button.GetAttribute) ~= "function" then return nil end
    local read, kind = pcall(button.GetAttribute, button, "type1")
    if not read or ns.IsSecretValue(kind) or (kind ~= "spell" and kind ~= "item") then return nil end
    local ok, raw = pcall(button.GetAttribute, button, kind)
    if not ok or ns.IsSecretValue(raw) or raw == nil then return nil end
    local id
    if type(raw) == "number" then
        id = raw
    elseif type(raw) == "string" then
        id = tonumber(string.match(raw, "(%d+)%s*$"))
    end
    if not id or id <= 0 then return nil end
    return kind, id
end

function Bridge.CellLabel(slot)
    local kind, id = Bridge.CellAction(slot)
    if kind == "spell" then return ns.SpellName(id) or ("spell " .. id) end
    if kind == "item" then return "item " .. id end
    return nil
end

local function CellMark(button)
    if not button.positionText or type(button.positionText.GetText) ~= "function" then return nil end
    local ok, text = pcall(button.positionText.GetText, button.positionText)
    if ok and not ns.IsSecretValue(text) and type(text) == "string" and text ~= "" then return text end
    return nil
end

-- The rows to show on the pad hint, in queue order: up to `limit` queue
-- positions, then the interrupt ("!") and defensive ("D") cells.
function Bridge.Suggestions(limit)
    limit = tonumber(limit) or 4
    if not Bridge.Loaded() then return {} end

    local entries = {}
    for slot = 1, ns.MAX_SLOTS do
        local button = Bridge.Cell(slot)
        if button then
            local mark = CellMark(button)
            local position = button.queuePosition
            if mark == "!" or mark == "D" then
                entries[#entries + 1] = {slot = slot, mark = mark, ready = true}
            elseif not ns.IsSecretValue(position) and type(position) == "number" and position >= 1 and position <= limit then
                local ready, burst = button.queueReady, button.burst
                entries[#entries + 1] = {
                    slot = slot,
                    position = position,
                    ready = not ns.IsSecretValue(ready) and ready ~= false,
                    burst = not ns.IsSecretValue(burst) and burst == true,
                    mark = mark,
                }
            end
        end
    end

    table.sort(entries, function(a, b)
        local pa = a.position or 99
        local pb = b.position or 99
        if pa ~= pb then return pa < pb end
        return a.slot < b.slot
    end)

    return entries
end

-- The cell whose keyboard key in Forever One Button's own settings is
-- `key`, if the player set one. Both addons would then hold an override for
-- the same button on different frames, which has no defined winner: the pad
-- connection steps aside and reports it instead.
function Bridge.ForeverKeySlot(key)
    local db = _G.ForeverOneButtonDB
    if type(db) ~= "table" or type(db.keys) ~= "table" then return nil end
    for slot = 1, ns.MAX_SLOTS do
        if db.keys[slot] == key then return slot end
    end
    return nil
end

-- What the pad overrides should be: mapped cells that hold an action.
function Bridge.BindingSignature()
    local parts = {}
    for slot = 1, ns.MAX_SLOTS do
        local key = ns.Settings.CellKey(slot)
        if key and not Bridge.ForeverKeySlot(key) then
            local kind = Bridge.CellAction(slot)
            parts[#parts + 1] = string.format("%d=%s:%s", slot, key, tostring(kind))
        end
    end
    return table.concat(parts, ";")
end

function Bridge.Environment()
    local environment = {
        fob = Bridge.Loaded(),
        nativePad = false,
    }
    local isEnabled = C_GamePad and C_GamePad.IsEnabled
    if type(isEnabled) == "function" then
        if ns.SafeCall(isEnabled) == true then environment.nativePad = true end
    end
    if not environment.nativePad then
        local value = ns.SafeCall(GetCVar, "GamePadEnable")
        if tostring(value) == "1" then environment.nativePad = true end
    end
    return environment
end
