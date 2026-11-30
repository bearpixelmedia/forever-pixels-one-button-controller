-- /fobpad
local _, ns = ...
if _G.FOBPad then return end

local function Split(message)
    local words = {}
    for word in string.gmatch(message or "", "%S+") do
        words[#words + 1] = word
    end
    return words
end

local function Preset(word)
    if not word then
        local parts = {}
        for index = 1, #ns.Settings.PRESET_ORDER do
            local name = ns.Settings.PRESET_ORDER[index]
            parts[#parts + 1] = name .. " (" .. ns.Settings.PRESETS[name].label .. ")"
        end
        ns.Print("presets: " .. table.concat(parts, ", "))
        return
    end
    local ok, message = ns.Settings.UsePreset(string.lower(word))
    if not ok then
        ns.Print(message)
        return
    end
    ns.Bindings.Apply(true)
    ns.Hint.Update()
    ns.Options.MappingChanged()
    ns.Print("preset applied: " .. word)
end

local function Bind(words)
    local slot = tonumber(words[2])
    if not slot then
        ns.Print("usage: /fobpad bind <cell 1-" .. ns.MAX_SLOTS .. "> <button|none>")
        return
    end
    local key = words[3] or "none"
    local ok, message = ns.Settings.SetCell(slot, key)
    if not ok then
        ns.Print(message)
        return
    end
    ns.Bindings.Apply(true)
    ns.Options.MappingChanged()
    ns.Print(string.format("cell %d: %s", slot, ns.Settings.CellKey(slot) or "no pad button"))
end

-- A clear or apply can be refused in combat: say so instead of reporting a
-- change that did not happen.
local function ClearOverrides()
    local cleared, message = ns.Bindings.Clear()
    if cleared then
        ns.Print("pad overrides cleared until the next apply or reload")
    else
        ns.Print("pad overrides not cleared: " .. tostring(message) .. " - they go when combat ends")
    end
end

local function SetConnection(enabled)
    ns.Settings.SetEnabled(enabled)
    ns.Hint.Update()
    ns.UpdateNativeSuggestions()
    ns.Print("connection " .. (enabled and "on" or "off"))
    if enabled then
        local ok, message = ns.Bindings.Apply(true)
        if not ok then ns.Print("bindings not applied: " .. tostring(message)) end
    else
        ClearOverrides()
    end
end

local function Help()
    ns.Print("/fobpad - options (also /fobp)")
    ns.Print("/fobpad check - do the pad bindings work: applied mapping, pad delivery, cast")
    ns.Print("/fobpad status - the same report, without the 12 second watch")
    ns.Print("/fobpad env - what the client exposes: pad events, overrides, frames, keys")
    ns.Print("/fobpad doctor - env, status and a forced self-test in one pass, then one verdict line")
    ns.Print("/fobpad press cell|direct - our own press button forwards the click, or bind the cell directly")
    ns.Print("/fobpad selftest - forward a test click to our own button and report the verdict")
    ns.Print("/fobpad preset [name] - list or apply a preset")
    ns.Print("/fobpad bind <cell> <button> - for example /fobpad bind 3 PAD1 (none to clear)")
    ns.Print("/fobpad labels xbox|playstation - button glyphs on the hint strip")
    ns.Print("/fobpad native on|off - show queue cues on native gamepad action bars")
    ns.Print("/fobpad paddles on|off - enable optional bindings to the separate grid")
    ns.Print("/fobpad grid show|hide - show or hide the Forever One Button grid")
    ns.Print("/fobpad on | off - the whole connection on or off")
    ns.Print("/fobpad apply | clear - apply or drop the pad overrides")
end

SLASH_FOREVERONEBUTTONPAD1 = "/fobpad"
SLASH_FOREVERONEBUTTONPAD2 = "/fobp"

SlashCmdList.FOREVERONEBUTTONPAD = function(message)
    local words = Split(message)
    local command = string.lower(words[1] or "")

    if command == "" or command == "options" then
        ns.Options.Toggle()
    elseif command == "check" then
        ns.Check.Run()
    elseif command == "status" then
        ns.Check.Report()
    elseif command == "env" then
        ns.Check.Env()
    elseif command == "doctor" then
        ns.Check.Doctor()
    elseif command == "press" then
        local ok, message = ns.Settings.SetPressMode(words[2])
        if not ok then
            ns.Print(message)
            return
        end
        local applied, count = ns.Bindings.Apply(true)
        if not applied then ns.Print("bindings not applied: " .. tostring(count)) end
        ns.Print("press path: " .. tostring(ns.Bindings.mode or "?")
            .. (ns.Bindings.fallback and (" (" .. tostring(ns.Bindings.fallback) .. ")") or ""))
    elseif command == "selftest" then
        if ns.InCombat() then
            ns.Print("run /fobpad selftest out of combat: the probe clicks a secure button")
            return
        end
        ns.Bindings.SelfTest(true)
        ns.Print("self-test: " .. ns.Bindings.SelfTestLabel())
        local applied, count = ns.Bindings.Apply(true)
        if not applied then ns.Print("bindings not applied: " .. tostring(count)) end
        ns.Print("press path: " .. tostring(ns.Bindings.mode or "?")
            .. (ns.Bindings.fallback and (" (" .. tostring(ns.Bindings.fallback) .. ")") or ""))
    elseif command == "preset" then
        Preset(words[2])
    elseif command == "bind" then
        Bind(words)
    elseif command == "labels" then
        local style = string.lower(words[2] or "")
        if style == "xbox" or style == "playstation" then
            ns.Settings.Get().labels = style
            ns.Settings.Save("labels")
            ns.Hint.Update()
            ns.Print("button labels: " .. style)
        else
            ns.Print("usage: /fobpad labels xbox|playstation (current: " .. ns.Settings.LabelStyle() .. ")")
        end
    elseif command == "native" then
        local value = string.lower(words[2] or "")
        local db = ns.Settings.Get()
        if value == "on" or value == "off" then
            db.nativeSuggestions = value == "on"
            ns.Settings.Save("nativeSuggestions")
            ns.UpdateNativeSuggestions()
        end
        ns.Print("native cues: " .. (db.nativeSuggestions and "on" or "off") .. " (/fobpad native on|off)")
        ns.Options.Refresh()
    elseif command == "paddles" then
        local value = string.lower(words[2] or "")
        local db = ns.Settings.Get()
        if value == "on" or value == "off" then
            db.paddles = value == "on"
            ns.Settings.Save("paddles")
            local ok, result = ns.Bindings.Apply(true)
            if not ok then ns.Print(tostring(result)) end
            ns.Hint.Update()
            ns.Options.MappingChanged()
        end
        ns.Print("grid paddle bindings: " .. (db.paddles and "on" or "off"))
    elseif command == "grid" then
        local value = string.lower(words[2] or "")
        if value ~= "show" and value ~= "hide" then
            ns.Print("usage: /fobpad grid show|hide")
            return
        end
        local ok, message = ns.Bridge.SetGridShown(value == "show")
        if ok then ns.ClearGridDefault() end
        ns.Print(ok and ("grid " .. (value == "show" and "shown" or "hidden")) or message)
    elseif command == "on" then
        SetConnection(true)
    elseif command == "off" then
        SetConnection(false)
    elseif command == "apply" then
        local ok, applied = ns.Bindings.Apply(true)
        ns.Print(ok and string.format("%d pad button(s) -> cells", applied or 0) or tostring(applied))
    elseif command == "clear" then
        ClearOverrides()
    else
        Help()
    end
end
