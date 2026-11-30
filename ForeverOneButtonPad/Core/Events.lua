-- Lifecycle: load settings, start once Forever One Button and the client are
-- ready, keep the overrides in step with the cells, and stay out of combat.
local _, ns = ...

if _G.FOBPad then
    ForeverPixels.Report(ns.addon, "startup", "Replace the original Pad files with the migration addon, then reload.")
    return
end

local events = CreateFrame("Frame", "ForeverOneButtonPadEvents", UIParent)
local started = false

local function Start()
    if started or not ns.Profile then return end
    started = true
    ns.runtimeStarted = true

    -- The client may not answer for the TOC before PLAYER_LOGIN on every
    -- build, so ask once more if ADDON_LOADED came back empty.
    if not _G.FOBPad.version then
        _G.FOBPad.version = ns.AddOnVersion(ns.addon)
    end

    ns.Hint.Init()
    ns.Bindings.Apply(true)
    ns.Bridge.ApplyGridDefault()

    -- The hint follows Forever One Button at 10 Hz, well under its own 20 Hz
    -- queue loop.
    ns.Every(0.1, function()
        ns.Hint.Update()
    end)
    ns.Every(0.1, ns.UpdateNativeSuggestions)

    -- Forever One Button assigns cells on its own events; a changed binding
    -- signature is applied once, out of combat.
    ns.Every(0.5, function()
        if ns.InCombat() then return end
        ns.Bindings.Apply(false)
    end)
end

events:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        local name = ...
        if name == ns.addon then
            if not ns.RegisterProfiles() then return end
            _G.FOBPad.version = ns.AddOnVersion(ns.addon)
        elseif name == "ForeverOneButton" and started then
            ns.Hint.Anchor()
            ns.Bindings.Apply(true)
            ns.Bridge.ApplyGridDefault()
        end
    elseif event == "PLAYER_LOGIN" then
        Start()
    elseif event == "PLAYER_REGEN_ENABLED" then
        ns.Bridge.ApplyGridDefault()
        ns.Bindings.Apply(true)
        ns.Hint.Update()
    elseif event == "PLAYER_REGEN_DISABLED" then
        ns.Options.Hide()
    elseif event == "GAME_PAD_CONNECTED" or event == "GAME_PAD_DISCONNECTED" or event == "GAME_PAD_CONFIGS_CHANGED" then
        ns.Options.Refresh()
    else
        if event == "PLAYER_ENTERING_WORLD" then ns.Bridge.ApplyGridDefault() end
        ns.Bindings.Apply(false)
    end
end)

events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("SPELLS_CHANGED")
events:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
events:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
pcall(events.RegisterEvent, events, "GAME_PAD_CONNECTED")
pcall(events.RegisterEvent, events, "GAME_PAD_DISCONNECTED")
pcall(events.RegisterEvent, events, "GAME_PAD_CONFIGS_CHANGED")

-- Small read-mostly API for other addons and macros. It never changes a cell:
-- it exposes the pad mapping and what the grid is suggesting.
--
-- The version is read from the TOC in this file, not written here: the .toc is
-- the one place a release bumps, and `scripts/verify-version.ps1` proves the two
-- cannot drift apart again.
_G.FOBPad = {
    version = nil,
    Apply = function() return ns.Bindings.Apply(true) end,
    Clear = function() ns.Bindings.Clear() end,
    GetMapping = function() return ns.Settings.Mapping() end,
    GetSuggestions = function(limit) return ns.Bridge.Suggestions(limit) end,
    IsForeverOneButtonLoaded = function() return ns.Bridge.Loaded() end,
    ShowOptions = function() ns.Options.Show() end,
}
