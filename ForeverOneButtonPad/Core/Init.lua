-- Forever One Button - Pad: a gamepad connection for Forever One Button.
--
-- The addon adds nothing to how Forever One Button decides or executes: it
-- binds gamepad buttons to the cells Forever One Button already creates, with
-- override bindings owned by its own frame, and reads the suggestion state
-- that Forever One Button publishes on those cells.
local addon, ns = ...
ns.addon = addon
ns.title = "Forever Pixels: One Button Pad"

-- Forever One Button shows up to 30 cells. A pad has 18 buttons, so 18 is the
-- most that can ever be mapped: the ceiling follows the grid, not the buttons.
ns.MAX_SLOTS = 30


local CHAT = DEFAULT_CHAT_FRAME

function ns.Print(message)
    if CHAT and CHAT.AddMessage then
        CHAT:AddMessage("|c" .. Polestar.Theme.Hex("accent") .. ns.title .. "|r " .. tostring(message))
    end
end

function ns.InCombat()
    if type(InCombatLockdown) ~= "function" then return false end
    return InCombatLockdown() and true or false
end

-- Forever hands addons secret values in combat. A secret is never compared,
-- printed or used as a key: everything that reads a client value goes through
-- these two helpers first.
function ns.IsSecretValue(value)
    if type(issecretvalue) ~= "function" then return false end
    local ok, secret = pcall(issecretvalue, value)
    return ok and secret and true or false
end

function ns.SafeCall(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then return nil end
    if ns.IsSecretValue(a) then return nil end
    return a, b, c
end

function ns.SpellName(spellID)
    if type(spellID) ~= "number" then return nil end
    local getter = C_Spell and C_Spell.GetSpellName
    local name = ns.SafeCall(getter, spellID)
    if type(name) == "string" and name ~= "" then return name end
    return nil
end

function ns.AddOnVersion(addon)
    local read
    if C_AddOns and type(C_AddOns.GetAddOnMetadata) == "function" then
        read = function(name, field) return C_AddOns.GetAddOnMetadata(name, field) end
    elseif type(GetAddOnMetadata) == "function" then
        read = GetAddOnMetadata
    end
    if not read then return nil end
    local version = ns.SafeCall(read, addon, "Version")
    if type(version) == "string" then return version end
    return nil
end

-- One OnUpdate drives the periodic jobs. A job that throws is reported once
-- instead of writing to the error log every frame.
local tasks = {}

function ns.Every(interval, handler)
    tasks[#tasks + 1] = {interval = interval, elapsed = 0, handler = handler}
end

local driver = CreateFrame("Frame", "ForeverOneButtonPadDriver", UIParent)
driver:SetScript("OnUpdate", function(_, elapsed)
    for index = 1, #tasks do
        local task = tasks[index]
        task.elapsed = task.elapsed + (elapsed or 0)
        if task.elapsed >= task.interval then
            task.elapsed = 0
            if not pcall(task.handler) and not task.reported then
                task.reported = true
                ns.Print("a periodic job failed; run /fobpad check")
            end
        end
    end
end)