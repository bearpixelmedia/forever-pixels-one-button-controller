-- The gamepad button IDs the client accepts in bindings. They are the names
-- the native gamepad UI uses, so a button means the same thing here and in the
-- client's own gamepad settings.
--
-- PAD5 and PAD6 exist in the client, but their physical buttons differ between
-- pads, so they are left out of the cycle.
local _, ns = ...
local Pad = {}
ns.Pad = Pad

local BUTTONS = {
    {"PAD1",         "A",  "Cr", "A / Cross"},
    {"PAD2",         "B",  "Ci", "B / Circle"},
    {"PAD3",         "X",  "Sq", "X / Square"},
    {"PAD4",         "Y",  "Tr", "Y / Triangle"},
    {"PADDUP",       "\226\134\145", "\226\134\145", "D-pad up"},
    {"PADDRIGHT",    "\226\134\146", "\226\134\146", "D-pad right"},
    {"PADDDOWN",     "\226\134\147", "\226\134\147", "D-pad down"},
    {"PADDLEFT",     "\226\134\144", "\226\134\144", "D-pad left"},
    {"PADLSHOULDER", "LB", "L1", "Left bumper"},
    {"PADRSHOULDER", "RB", "R1", "Right bumper"},
    {"PADLTRIGGER",  "LT", "L2", "Left trigger"},
    {"PADRTRIGGER",  "RT", "R2", "Right trigger"},
    {"PADLSTICK",    "LS", "L3", "Left stick button"},
    {"PADRSTICK",    "RS", "R3", "Right stick button"},
    {"PADPADDLE1",   "P1", "P1", "Paddle 1"},
    {"PADPADDLE2",   "P2", "P2", "Paddle 2"},
    {"PADPADDLE3",   "P3", "P3", "Paddle 3"},
    {"PADPADDLE4",   "P4", "P4", "Paddle 4"},
}

Pad.BUTTONS = {}
Pad.INDEX = {}

for index = 1, #BUTTONS do
    local row = BUTTONS[index]
    local entry = {key = row[1], xbox = row[2], ps = row[3], name = row[4], index = index}
    Pad.BUTTONS[index] = entry
    Pad.INDEX[row[1]] = index
end

function Pad.Info(key)
    local index = Pad.INDEX[key]
    if not index then return nil end
    return Pad.BUTTONS[index]
end

function Pad.IsPadKey(key)
    if type(key) ~= "string" then return false end
    return Pad.INDEX[key] ~= nil
end

function Pad.Count()
    return #Pad.BUTTONS
end

-- Button at a 1-based position, wrapping around. Position 0 is "no button",
-- which the callers handle themselves.
function Pad.At(position)
    local count = #Pad.BUTTONS
    if count == 0 then return nil end
    position = (position - 1) % count + 1
    return Pad.BUTTONS[position].key
end

function Pad.Glyph(key, style)
    local info = Pad.Info(key)
    if not info then return nil end
    if style == "playstation" then return info.ps end
    return info.xbox
end

function Pad.Name(key)
    local info = Pad.Info(key)
    if not info then return nil end
    return info.name
end