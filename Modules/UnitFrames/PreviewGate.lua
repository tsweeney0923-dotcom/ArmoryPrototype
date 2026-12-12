-- Armory Prototype: unit previews are editing aids, not gameplay replacements.
-- Load after UnitFrames.lua.
local _, ns = ...
local U = ns.UnitFrames
if U and U.ShowPreviews then
    local original = U.ShowPreviews
    function U:ShowPreviews(show)
        if show and not (ns.LayoutEditor and ns.LayoutEditor.active) and not (ns.settingsWindow and ns.settingsWindow:IsShown()) then
            return false
        end
        return original(self, show)
    end
end
