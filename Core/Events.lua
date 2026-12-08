-- Extracted from original working source.
local addonName, ns = ...

-- ============================================================================
-- 8. BLIZZARD HOTKEY HOOK, EVENTS & SLASH COMMANDS
-- ============================================================================
-- Post-hooks ToggleCharacter("PaperDollFrame") so pressing C opens this sheet without tainting Blizzard frames
function ns.InstallCharacterHotkeyHook()
if type(ToggleCharacter) ~= 'function' then
-- Warn only when Blizzard's Character Panel hook is unavailable.
print('|cffffaa00Armory Prototype: Character Panel integration unavailable.|r')
return
end
hooksecurefunc('ToggleCharacter', function(frameName)
if frameName ~= 'PaperDollFrame' or not ns.panel then return end
if CharacterFrame and CharacterFrame:IsShown() and not InCombatLockdown() then
CharacterFrame:Hide()
end
-- Close the character sheet without managing the retired
-- standalone Stat Priority window.
if ns.panel:IsShown() then
    ns.panel:Hide()
else
ns.Refresh()
ns.panel:Show()
end
end)
end
-- Register game events to initialize on login and auto-refresh on gear/spec/stat changes
ns.A:RegisterEvent('PLAYER_LOGIN')
ns.A:RegisterEvent('PLAYER_EQUIPMENT_CHANGED')
ns.A:RegisterEvent('PLAYER_SPECIALIZATION_CHANGED')
ns.A:RegisterEvent('COMBAT_RATING_UPDATE')
ns.A:RegisterEvent('UNIT_STATS')
ns.A:RegisterEvent('UNIT_MAXHEALTH')
ns.A:SetScript('OnEvent', function(_, event)
if event == 'PLAYER_LOGIN' then
-- ============================================================
-- ADDON INITIALIZATION
-- Build core UI components and register integrations.
-- ============================================================

ArmoryPrototypeDB = ArmoryPrototypeDB or {}

ns.InitSettings()
ns.Build()
ns.BuildMinimapButton()

-- Add Armory Settings access to Blizzard's Escape menu.
ns.BuildGameMenuButton()

-- Connect to the player's existing Character keybinding.
ns.InstallCharacterHotkeyHook()

print('|cffd6ae66Armory Prototype|r loaded. Settings: /armorysettings')
  elseif ns.panel and ns.panel:IsShown() then
    ns.Refresh()
  end
end)
-- /armoryresetpos: Resets the saved window coordinates back to default upper-left
SLASH_ARMORYRESETPOS1 = '/armoryresetpos'
SlashCmdList.ARMORYRESETPOS = function()
if ArmoryPrototypeDB then ArmoryPrototypeDB.windowPos = nil end
if ns.panel then
ns.panel:ClearAllPoints()
ns.panel:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', 20, -100)
end
print('|cffd6ae66Armory Prototype|r window position reset to default.')
end
-- /rl: Quick UI reload shortcut
SLASH_ARMORYRELOAD1 = '/rl'
SlashCmdList.ARMORYRELOAD = function()
ReloadUI()
end
-- /armoryperf: Toggles the addon memory/CPU resource monitor
SLASH_ARMORYPERF1 = '/armoryperf'
SlashCmdList.ARMORYPERF = function()
  if not ns.perfPanel then ns.BuildPerfMonitor() end
  if ns.perfPanel:IsShown() then
    ns.perfPanel:Hide()
  else
    ns.perfPanel:Show()
  end
end
