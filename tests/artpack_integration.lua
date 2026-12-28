-- Run only with a trusted, explicitly supplied ArtPack registration source.
local root = assert(os.getenv('ARMORY_ARTPACK_ROOT'), 'set ARMORY_ARTPACK_ROOT')
local ui = assert(loadfile('tests/helpers/ui_mock.lua'))()()
local loaded = false
ArmoryPrototypeDB = {settings = {theme = 'darkobsidian', settingsX = 27,
    settingsY = -19, historical = 'kept'}}
local ns = {
    ApplyBorder = function() end,
    MinimapModule = {GetShape = function() return 'Circle' end},
}
C_AddOns = {IsAddOnLoaded = function(name)
    return name == 'ArmoryPrototype_ArtPack' and loaded
end}
assert(loadfile('Core/Settings.lua'))('ArmoryPrototype', ns)
assert(loadfile('Core/ThemeManager.lua'))('ArmoryPrototype', ns)
assert(loadfile('Core/UI/SettingsControls.lua'))('ArmoryPrototype', ns)
assert(loadfile('UI/Theme.lua'))('ArmoryPrototype', ns)
local manager = ns.ThemeManager
assert(manager:GetTextureFor('Settings', 'darkobsidian') == nil)
assert(manager:GetActiveThemeID() == 'darkobsidian')

local originalPrint = print
print = function(message) error('ArtPack registration failed: ' .. tostring(message)) end
assert(loadfile(root .. '\\ThemeRegistration.lua'))('ArmoryPrototype_ArtPack')
print = originalPrint
-- The provider is not considered loaded until its registration file has run.
assert(manager:GetTextureFor('Settings', 'darkobsidian') == nil)
loaded = true
local prefix = 'Interface\\AddOns\\ArmoryPrototype_ArtPack\\Textures\\Themes\\'
assert(manager:GetTextureFor('Settings', 'darkobsidian') == prefix .. 'DarkObsidian/SettingsPanel.png')
assert(manager:GetTextureFor('Minimap', 'darkobsidian') == prefix .. 'Minimap/Circle/modernarmory.png')
assert(manager:GetTextureFor('Settings', 'stormwind') == prefix .. 'Cities/stormwind/SettingsPanel.png')
assert(manager:GetTextureFor('Minimap', 'stormwind') == prefix .. 'Minimap/Circle/stormwind.png')
ns.MinimapModule.GetShape = function() return 'Square' end
assert(manager:GetTextureFor('Minimap', 'darkobsidian') == prefix .. 'Minimap/Square/modernarmory.png')
assert(manager:GetTextureFor('Minimap', 'stormwind') == prefix .. 'Minimap/Square/stormwind.png')

local displayed
ns.settingsWindow = {themeBackground = {SetTexture = function(_, path) displayed = path end}}
ns.MinimapModule.RefreshAppearance = function() end
manager:OnAddonLoaded('ArmoryPrototype_ArtPack')
assert(displayed == prefix .. 'DarkObsidian/SettingsPanel.png')
local owner = CreateFrame('Frame', nil, UIParent)
owner:SetPoint('CENTER', 27, -19)
local factory = ns.SettingsControls.CreateFactory(owner)
local toggle = factory.CreateToggle('Shared theme control', true, 0, 0, 220, function() end)
local widgetCount = #ui.widgets
assert(manager:SetTheme('modernarmory'))
assert(displayed == prefix .. 'Cities/modernarmory/SettingsPanel.png'
    and toggle.label.textColor[1] == manager:GetThemeTokens().text[1])
assert(manager:SetTheme('darkobsidian'))
assert(displayed == prefix .. 'DarkObsidian/SettingsPanel.png'
    and toggle.label.textColor[1] == manager:GetThemeTokens().text[1]
    and #ui.widgets == widgetCount and toggle.checked)
assert(owner.points.CENTER[4] == 27 and owner.points.CENTER[5] == -19
    and ns.GetSetting('settingsX') == 27 and ns.GetSetting('settingsY') == -19)
local reloaded = {}
assert(loadfile('Core/Settings.lua'))('ArmoryPrototype', reloaded)
assert(reloaded.GetSetting('theme') == 'darkobsidian'
    and ArmoryPrototypeDB.settings.historical == 'kept')
loaded = false
manager:Refresh()
assert(displayed == nil and ns.GetSetting('theme') == 'darkobsidian')
assert(manager:GetThemeTokens().id == 'darkobsidian')
print('Real ArtPack/core theme integration tests passed')
