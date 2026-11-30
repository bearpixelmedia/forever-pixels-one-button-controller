-- Saved settings. The cell -> pad button mapping is the single source of
-- truth; a preset is only a way to fill it once.
local _, ns = ...
local Settings = {}
ns.Settings = Settings

local VERSION = 2

Settings.PRESET_ORDER = {"dpad4", "face8", "paddles4", "triggers4", "none"}

Settings.PRESETS = {
    dpad4 = {label = "D-pad, 4 cells", cells = {"PADDUP", "PADDRIGHT", "PADDDOWN", "PADDLEFT"}},
    face8 = {label = "Face buttons + D-pad, 8 cells", cells = {"PAD1", "PAD2", "PAD3", "PAD4", "PADDUP", "PADDRIGHT", "PADDDOWN", "PADDLEFT"}},
    paddles4 = {label = "Paddles, 4 cells", cells = {"PADPADDLE1", "PADPADDLE2", "PADPADDLE3", "PADPADDLE4"}},
    triggers4 = {label = "Bumpers and triggers, 4 cells", cells = {"PADLSHOULDER", "PADRSHOULDER", "PADLTRIGGER", "PADRTRIGGER"}},
    none = {label = "No pad buttons", cells = {}},
}

function Settings.Get()
    if not Settings.db then Settings.Load() end
    return Settings.db
end

function Settings.Load()
    Settings.db = Settings.Sanitize({})
    return Settings.db
end

function Settings.FillPreset(db, name)
    local preset = Settings.PRESETS[name]
    if not preset then return false end
    db.cells = {}
    for slot = 1, #preset.cells do
        db.cells[slot] = preset.cells[slot]
    end
    db.preset = name
    return true
end

function Settings.Sanitize(db)
    if db.version ~= VERSION then
        db.nativeSuggestions = true
        db.gridDefaultPending = true
    end
    db.version = VERSION
    db.enabled = db.enabled ~= false
    db.nativeSuggestions = db.nativeSuggestions ~= false
    db.paddles = db.paddles == true
    if db.labels ~= "playstation" then db.labels = "xbox" end
    if db.press ~= "direct" then db.press = "cell" end
    if not Settings.PRESETS[db.preset] then db.preset = "dpad4" end
    if type(db.cells) ~= "table" then db.cells = {} end

    local hintRows = tonumber(db.hintRows) or 4
    if hintRows < 1 then hintRows = 1 end
    if hintRows > 5 then hintRows = 5 end
    db.hintRows = math.floor(hintRows)

    if not db.initialized then
        db.initialized = true
        if next(db.cells) == nil then Settings.FillPreset(db, db.preset) end
    end

    -- Valid slots, real pad buttons, one cell per button.
    local cells, used = {}, {}
    for slot = 1, ns.MAX_SLOTS do
        local key = db.cells[slot]
        if not ns.Pad.IsPadKey(key) then key = db.cells[tostring(slot)] end
        if ns.Pad.IsPadKey(key) and not used[key] then
            cells[slot] = key
            used[key] = true
        end
    end
    db.cells = cells
    return db
end

function Settings.UsePreset(name)
    if ns.InCombat() then return false, "changes to cells and pad buttons are blocked in combat" end
    local db = Settings.Get()
    if not Settings.FillPreset(db, name) then
        return false, "unknown preset: " .. tostring(name)
    end
    Settings.Save("mapping")
    return true
end

function Settings.CellKey(slot)
    local key = Settings.Get().cells[slot]
    if ns.Pad.IsPadKey(key) then return key end
    return nil
end

-- nil, "none" or a pad button ID. A button already used by another cell is
-- refused: two cells cannot share one pad button.
function Settings.SetCell(slot, key)
    slot = tonumber(slot)
    if not slot or slot < 1 or slot > ns.MAX_SLOTS or slot ~= math.floor(slot) then
        return false, "cell must be 1-" .. ns.MAX_SLOTS
    end
    if ns.InCombat() then return false, "changes to cells and pad buttons are blocked in combat" end
    local db = Settings.Get()
    local wanted = string.upper(tostring(key))
    if key == nil or wanted == "NONE" then
        db.cells[slot] = nil
        Settings.Save("mapping")
        return true
    end
    if not ns.Pad.IsPadKey(wanted) then
        return false, tostring(key) .. " is not a gamepad button"
    end
    for other, bound in pairs(db.cells) do
        if other ~= slot and bound == wanted then
            return false, string.format("%s is already on cell %d", wanted, other)
        end
    end
    db.cells[slot] = wanted
    Settings.Save("mapping")
    return true
end

function Settings.Mapping()
    local mapping = {}
    for slot = 1, ns.MAX_SLOTS do
        mapping[slot] = Settings.CellKey(slot)
    end
    return mapping
end

function Settings.LabelStyle()
    return Settings.Get().labels
end

function Settings.CycleLabelStyle()
    local db = Settings.Get()
    if db.labels == "xbox" then
        db.labels = "playstation"
    else
        db.labels = "xbox"
    end
    Settings.Save("labels")
    return db.labels
end

function Settings.SetEnabled(enabled)
    local db = Settings.Get()
    db.enabled = enabled and true or false
    Settings.Save("enabled")
    return db.enabled
end

function Settings.PaddlesEnabled()
    local db = Settings.Get()
    return db.enabled and db.paddles
end

-- "cell": our own press button forwards one click to the cell. "direct": the
-- override goes to the cell itself. "cell" falls back to "direct" on a client
-- that cannot build the press button.
function Settings.PressMode()
    if Settings.Get().press == "direct" then return "direct" end
    return "cell"
end

function Settings.SetPressMode(mode)
    mode = string.lower(tostring(mode or ""))
    if mode ~= "cell" and mode ~= "direct" then
        return false, "usage: /fobpad press cell|direct (current: " .. Settings.PressMode() .. ")"
    end
    if ns.InCombat() then return false, "the press path cannot be changed in combat" end
    Settings.Get().press = mode
    Settings.Save("press")
    return true
end
