local _, ns = ...
local FP, Settings = ForeverPixels, ns.Settings

local options = {
    { key = "enabled", kind = "toggle", label = "Enable controller connection", default = true },
    { key = "nativeSuggestions", kind = "toggle", label = "Show native gamepad action-bar cues", default = true },
    { key = "paddles", kind = "toggle", label = "Enable grid paddle bindings", default = false },
    { key = "controller", kind = "text", label = "Advanced controller configuration", maxBytes = 120,
        default = "xbox cell 4 dpad4 0,0,0,0,1,2,3,4,0,0,0,0,0,0,0,0,0,0" },
}

local function encode(cells)
    local slots = {}
    for slot, button in pairs(cells) do slots[button] = slot end
    local values = {}
    for index, button in ipairs(ns.Pad.BUTTONS) do
        values[index] = tostring(slots[button.key] or 0)
    end
    return table.concat(values, ",")
end

local function decode(mapping)
    local cells, index = {}, 0
    for value in (mapping .. ","):gmatch("([^,]*),") do
        index = index + 1
        local slot, button = tonumber(value), ns.Pad.BUTTONS[index]
        if button and slot and slot % 1 == 0 and slot >= 1 and slot <= ns.MAX_SLOTS and not cells[slot] then
            cells[slot] = button.key
        end
    end
    return cells
end

local writing
local function encodeController(db)
    return table.concat({ db.labels, db.press, db.hintRows, db.preset, encode(db.cells) }, " ")
end

function Settings.Save(key)
    if not ns.Profile then return end
    local value = Settings.Get()[key]
    if type(value) ~= "boolean" then
        key, value = "controller", encodeController(Settings.Get())
    end
    writing = true
    ns.Profile:Set(key, value)
    writing = false
end

function ns.ClearGridDefault()
    Settings.Get().gridDefaultPending = nil
    ForeverPixelsOneButtonPadMigration.gridDefaultPending = false
end

local function refresh(values)
    if writing then return end
    local state = ForeverPixelsOneButtonPadMigration
    if FP.ProfileMode() == "Account" and not state.imported and type(ForeverOneButtonPadDB) == "table" then
        local legacy = {}
        for key, value in pairs(ForeverOneButtonPadDB) do legacy[key] = value end
        Settings.Sanitize(legacy)
        writing = true
        for _, option in ipairs(options) do
            if values:Get(option.key) == option.default then
                local value = option.key == "controller" and encodeController(legacy) or legacy[option.key]
                values:Set(option.key, value)
            end
        end
        writing = false
        state.imported = true
        state.gridDefaultPending = legacy.gridDefaultPending == true
    end

    local db = { version = 2, initialized = true, gridDefaultPending = state.gridDefaultPending }
    for _, option in ipairs(options) do db[option.key] = values:Get(option.key) end
    local labels, press, hintRows, preset, mapping = db.controller:match("^(%S+) (%S+) (%d) (%S+) ([%d,]+)$")
    if not mapping then
        local default = options[#options].default
        labels, press, hintRows, preset, mapping = default:match("^(%S+) (%S+) (%d) (%S+) ([%d,]+)$")
        ns.Print("Invalid controller configuration. Using the default until a valid configuration is saved.")
    end
    db.labels, db.press, db.hintRows, db.preset = labels, press, hintRows, preset
    db.cells = decode(mapping)
    Settings.db = Settings.Sanitize(db)
    ns.Options.MappingChanged()
    ns.Hint.Update()
    if ns.runtimeStarted then
        ns.UpdateNativeSuggestions()
        ns.Bindings.Apply(true)
    end
end

local function describe()
    if not ns.Bridge.Loaded() then return "Forever One Button is unavailable." end
    local db = Settings.Get()
    if not db.enabled then return "Controller connection is off." end
    return (db.nativeSuggestions and "Native cues on" or "Native cues off") .. ". "
        .. (db.paddles and "Grid paddles on." or "Grid paddles off.")
end

local function choice(value, text) return { value = value, text = text } end

local function preference(key, label, choices, default)
    return { kind = "dropdown", label = label, choices = choices, disabled = ns.InCombat,
        get = function() return Settings.Get()[key] end,
        set = function(value)
            if ns.InCombat() then return end
            Settings.Get()[key] = value or default
            Settings.Save(key)
            refresh(ns.Profile)
        end }
end

function ns.RegisterProfiles()
    if type(ForeverPixelsOneButtonPadMigration) ~= "table" then
        ForeverPixelsOneButtonPadMigration = { gridDefaultPending = true }
    end
    local state = ForeverPixelsOneButtonPadMigration
    if not state.profileFormat then
        state.profileFormat = 1
        state.imported = nil
    end
    ns.Profile = FP.RegisterModule({
        id = ns.addon, title = ns.title, version = ns.AddOnVersion(ns.addon) or "development",
        apiVersion = 1, options = options, describe = describe, onChange = refresh,
    })
    if not ns.Profile then return false end

    local ok, reason = Polestar.RegisterOptions({
        page = "Forever Pixels", key = "foreverpixels", icon = FP.logoMask, group = "setup", order = 70,
        tab = ns.title, section = "Controller setup",
        controls = {
            preference("labels", "Controller labels",
                { choice("xbox", "Xbox"), choice("playstation", "PlayStation") }, "xbox"),
            preference("press", "Binding press path",
                { choice("cell", "Forward through the Pad button"), choice("direct", "Bind the grid cell directly") }, "cell"),
            { kind = "slider", label = "Maximum queue entries", min = 1, max = 5, step = 1, release = true,
                get = function() return Settings.Get().hintRows end,
                set = function(value)
                    Settings.Get().hintRows = value or 4
                    Settings.Save("hintRows")
                    refresh(ns.Profile)
                end },
            { kind = "button", label = "Controller presets, cell assignments and button capture",
                button = "Edit bindings", onClick = ns.Options.Edit, disabled = ns.InCombat,
                help = "The editor pauses this addon's overrides while you navigate or capture buttons." },
            { kind = "button", label = "Check controller delivery and active bindings", button = "Run check",
                onClick = ns.Check.Run, disabled = ns.InCombat },
        },
    })
    if not ok then FP.Report(ns.addon, "controller controls", reason) end
    return true
end
