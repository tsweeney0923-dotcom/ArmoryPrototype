-- Armory Prototype: quest preview only in edit mode or visible settings.
-- Load after QuestTracker.lua.
local _, ns = ...
local Q = ns.QuestTracker
if Q and Q.SetPreview then
    local original = Q.SetPreview
    function Q:SetPreview(show)
        if show and not (ns.LayoutEditor and ns.LayoutEditor.active) and not (ns.settingsWindow and ns.settingsWindow:IsShown()) then
            return false
        end
        return original(self, show)
    end
end
