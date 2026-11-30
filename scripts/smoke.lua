-- Run from the repository root with Lua: lua scripts/smoke.lua
local function noop() end
local messages = {}
local methods = {
    SetTexCoord = function(self, left, right) self.texLeft, self.texRight = left, right end,
    SetScale = function(self, scale) self.scale = scale end,
    SetScript = function(self, key, callback) self.scripts[key] = callback end,
    Show = function(self) self.shown = true end,
    Hide = function(self)
        local wasShown = self.shown
        self.shown = false
        if wasShown and self.scripts.OnHide then self.scripts.OnHide(self) end
    end,
    IsShown = function(self) return self.shown end,
    IsVisible = function(self) return self.shown end,
    SetAttribute = function(self, key, value) self.attributes[key] = value end,
    GetAttribute = function(self, key) return self.attributes[key] end,
    GetName = function(self) return self.name end,
    GetPoint = function() return "CENTER" end,
    GetWidth = function() return 800 end,
    GetHeight = function() return 600 end,
    GetVerticalScroll = function() return 0 end,
    SetText = function(self, value) self.text = value end,
    GetText = function(self) return self.text end,
    SetShown = function(self, value) self.shown = value end,
    Raise = noop,
}

function CreateFrame(_, name)
    local frame = setmetatable({name = name, shown = true, scripts = {}, attributes = {}}, {
        __index = function(_, key)
            return methods[key] or (key:match("^Set") or key:match("^Register") or key:match("^Enable")
                or key == "ClearAllPoints" or key == "HookScript") and noop or nil
        end,
    })
    if name then _G[name] = frame end
    return frame
end

methods.CreateFontString = function() return CreateFrame("Frame") end
methods.CreateTexture = methods.CreateFontString
UIParent = CreateFrame("Frame")
SlashCmdList, UISpecialFrames = {}, {}
DEFAULT_CHAT_FRAME = {AddMessage = function(_, message) messages[#messages + 1] = message end}

local overrides, failWrite, failClear = {}, false, false
function ClearOverrideBindings()
    assert(not failClear, "mock clear failure")
    overrides = {}
end
function SetOverrideBindingClick(_, _, key, target)
    assert(not failWrite, "mock binding failure")
    overrides[key] = target
end
function GetActionInfo(slot)
    if slot == 1 then return "spell", 100 end
    if slot == 2 then return "item", 200 end
end

local suite, coreEvents
local corePath = os.getenv("FOREVER_PIXELS_CORE")
assert(corePath, "Set FOREVER_PIXELS_CORE to the suite's ForeverPixels/Core.lua")
local originalCreate = CreateFrame
function CreateFrame(...)
    local frame = originalCreate(...)
    coreEvents = frame
    return frame
end
suite = {}
function UnitGUID() return "Player-Smoke" end
local combat = false
function InCombatLockdown() return combat end
assert(loadfile(corePath))("ForeverPixels", suite)
coreEvents.UnregisterEvent = noop
coreEvents.scripts.OnEvent(coreEvents, "ADDON_LOADED", "ForeverPixels")
local coreObserver = coreEvents
coreObserver.UnregisterEvent = noop
CreateFrame = originalCreate

Polestar = {
    Get = function() return 1 end, On = noop,
    RegisterOptions = function(spec) assert(spec.tab == "Forever Pixels: One Button Pad"); return true end,
    Theme = { Skin = noop, Hex = function() return "ffffffff" end, OnChanged = noop,
        SetShadow = noop, ReduceMotion = function() return false end },
    Widgets = {
        Text = function() return CreateFrame("Frame") end, Color = noop, FrameClose = function(_, close) assert(close.SetShown) end,
        IconButton = function() return CreateFrame("Button") end,
        ScaleSetting = function() return 1 end, SETTINGS_SCALE_BASE = 1,
        Button = function(_, _, click)
            local button = CreateFrame("Button")
            button.Label = CreateFrame("Frame")
            button:SetScript("OnClick", click)
            return button
        end,
        Scroll = function() local scroll = CreateFrame("ScrollFrame"); scroll.Child = CreateFrame("Frame"); return scroll end,
        ScrollBarRoom = function() return 12 end, SetScrollContent = noop, ScrollTo = noop,
    },
}
suite.PaintLogo = noop
local ns = {}
local root = "ForeverOneButtonPad/"
local manifest = table.concat(arg, "\n")
if manifest == "" then
    local toc = assert(io.open(root .. "ForeverPixels_OneButtonPad.toc"))
    manifest = toc:read("*a")
    toc:close()
end
for line in manifest:gmatch("[^\r\n]+") do
    local path = line:match("^([^#]+%.lua)%s*$")
    if path then assert(loadfile(root .. path:gsub("\\", "/")))("ForeverPixels_OneButtonPad", ns) end
end

local function cell(slot, kind, id, position, mark)
    local frame = CreateFrame("Button", "ForeverOneButtonCell" .. slot)
    frame:SetAttribute("type1", kind)
    frame:SetAttribute(kind, id)
    frame.queuePosition = position
    frame.positionText = {GetText = function() return mark end}
    return frame
end

local grid = CreateFrame("Frame", "ForeverOneButtonGrid")
grid.GetWidth = function() return 200 end
SlashCmdList.FOREVERONEBUTTON = function(command)
    if command == "show" then grid:Show() else grid:Hide() end
end
cell(1, "spell", 100, 1, "")
cell(2, "item", "item:200", 5, "5")
cell(30, "spell", 101, nil, "!")
ForeverOneButtonPadDB = {
    initialized = true, press = "direct",
    cells = {["1"] = "PADDUP", [2] = "PADDUP", ["30"] = "PAD1", [31] = "PAD2"},
}

local events = ForeverOneButtonPadEvents
events.scripts.OnEvent(events, "ADDON_LOADED", "ForeverPixels_OneButtonPad")
events.scripts.OnEvent(events, "PLAYER_LOGIN")
assert(ns.Settings.CellKey(1) == "PADDUP" and not ns.Settings.CellKey(2))
assert(ns.Settings.CellKey(30) == "PAD1" and not ns.Settings.CellKey(31))
assert(not grid:IsShown() and not next(overrides))
assert(ns.Settings.Get().nativeSuggestions and not ns.Settings.Get().paddles)
local command = SlashCmdList.FOREVERONEBUTTONPAD
command("grid show")
assert(grid:IsShown())
events.scripts.OnEvent(events, "PLAYER_ENTERING_WORLD")
assert(grid:IsShown())
command("grid hide")
command("paddles on")
assert(overrides.PADDUP and overrides.PAD1)
local entries = ns.Bridge.Suggestions(1)
assert(#entries == 2 and entries[1].position == 1 and entries[2].mark == "!")

ns.Options.Edit()
assert(ns.Options.IsOpen() and not next(overrides))
local driver = ForeverOneButtonPadDriver
driver.scripts.OnUpdate(driver, 0.5)
assert(not FOBPad.Apply() and not next(overrides))
ns.Options.Hide()
assert(overrides.PADDUP and overrides.PAD1)

failClear = true
assert(not FOBPad.Apply() and overrides.PADDUP)
failClear = false
failWrite = true
assert(not FOBPad.Apply() and ns.Bindings.activeSignature == nil)
failWrite = false
driver.scripts.OnUpdate(driver, 0.5)
assert(overrides.PADDUP and overrides.PAD1)

local button = CreateFrame("Button")
button:SetAttribute("action", 1)
local bar = CreateFrame("Frame")
bar.Left = {ActionButton1 = button}
GamepadMainActionBarFrame = CreateFrame("Frame")
GamepadMainActionBarFrame.PageUnit = {TopCenteredAnchor = {Bar = bar}}

local cue
local originalCreateFrame = CreateFrame
function CreateFrame(kind, name, parent, ...)
    local frame = originalCreateFrame(kind, name, parent, ...)
    if parent == UIParent and not name then cue = frame end
    return frame
end
command("paddles off")
assert(not next(overrides))
ns.UpdateNativeSuggestions()
assert(cue and cue:IsShown())
assert(cue.outline.texLeft == 0.5 and cue.outline.texRight == 1)
assert(cue.glow.texLeft == 0.5 and cue.glow.texRight == 1)
bar.Right, bar.Left = bar.Left, nil
ns.UpdateNativeSuggestions()
assert(cue.outline.texLeft == 0 and cue.outline.texRight == 0.5)
assert(cue.glow.texLeft == 0 and cue.glow.texRight == 0.5)
button:SetAttribute("action", 2)
ns.UpdateNativeSuggestions()
assert(not cue:IsShown())
ForeverOneButtonCell2.queuePosition = 2
ns.UpdateNativeSuggestions()
assert(cue:IsShown())
command("off")
assert(not cue:IsShown())
command("on")
assert(cue:IsShown())
command("native off")
assert(not cue:IsShown())
command("bind 30 NoNe")
assert(not ns.Settings.CellKey(30))
assert(ForeverPixelsOneButtonPadMigration.imported)
assert(suite.modules.ForeverPixels_OneButtonPad)
assert(ForeverPixelsDB.shared.ForeverPixels_OneButtonPad.nativeSuggestions == false)
local accountMapping = ns.Profile:Get("controller")
suite.SetPersonal(true)
assert(ns.Profile:Get("nativeSuggestions") and ns.Settings.CellKey(1) == "PADDUP")
command("bind 30 PAD1")
assert(ns.Settings.CellKey(30) == "PAD1")
combat = true
ns.Options.Edit()
assert(not ns.Options.IsOpen())
assert(not ns.Settings.SetCell(30, "none"))
assert(not ns.Bridge.SetGridShown(true))
assert(not ns.Bindings.Apply(true))
combat = false
local saved = ForeverPixelsDB
coreObserver.scripts.OnEvent(coreObserver, "ADDON_LOADED", "ForeverPixels")
assert(ForeverPixelsDB == saved and suite.ProfileMode() == "Character")
assert(ns.Profile:Get("controller") ~= accountMapping)
ns.Profile:Reset()
assert(not ns.Settings.CellKey(30))
suite.SetPersonal(false)
assert(ns.Profile:Get("controller") == accountMapping)
assert(not ns.Profile:Get("nativeSuggestions"))
assert(#suite.errors == 0, table.concat(suite.errors, "\n"))

for _, message in ipairs(messages) do
    assert(not message:find("periodic job failed", 1, true), message)
end
print("smoke: TOC load, mappings, bindings, queue and native cues passed")
