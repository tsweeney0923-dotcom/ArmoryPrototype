local enabledAddons = {
    Armory_Theme_Palette = true,
    Armory_Theme_Artwork = true,
    Armory_Theme_Combined = true,
    Armory_Theme_Unloaded = false,
}
local saved = {
    theme = 'modernarmory',
    accentMode = 'class',
    customColor = {0.85, 0.67, 0.32},
    factionEmblem = true,
}
local originalPrint = print
local printedErrors = {}

print = function(message)
    printedErrors[#printedErrors + 1] = message
end
C_AddOns = {
    IsAddOnLoaded = function(name)
        return enabledAddons[name] == true
    end,
}
UnitFactionGroup = function() return 'Alliance' end
UnitRace = function() return 'Human', 'Human' end

local ns = {
    GetSetting = function(key) return saved[key] end,
    SetSetting = function(key, value)
        saved[key] = value
        return true
    end,
    ApplyTheme = function() end,
}
assert(loadfile('Core/ThemeManager.lua'))('ArmoryPrototype', ns)

local manager = ns.ThemeManager
local api = ArmoryThemeAPI
assert(type(manager.OnAddonLoaded) == 'function')
assert(api.API_VERSION == 1)
assert(saved.theme == 'modernarmory')
assert(manager.themes.darkobsidian.name == 'Dark Obsidian')
assert(manager:GetActiveThemeID() == 'modernarmory')
assert(manager.raceThemes.Human == 'stormwind')
assert(manager.raceThemes.Orc == 'orgrimmar')
assert(manager:GetThemeTokens('darkobsidian').id == 'darkobsidian')

local appliedTexture, appliedPalette, refreshes, choiceRefreshes = nil, nil, 0, 0
ns.settingsWindow = {
    themeBackground = {SetTexture = function(_, path) appliedTexture = path end},
    ApplyThemePalette = function(_, tokens) appliedPalette = tokens end,
    RefreshThemeChoices = function() choiceRefreshes = choiceRefreshes + 1 end,
}
ns.MinimapModule = {
    GetShape = function() return 'Circle' end,
    RefreshAppearance = function() refreshes = refreshes + 1 end,
}
local eventHandler
ns.A = {
    RegisterEvent = function() end,
    SetScript = function(_, script, handler)
        if script == 'OnEvent' then eventHandler = handler end
    end,
}
ns.InitSettings = function() return saved end
ns.Build = function() end
ns.BuildMinimapButton = function() end
ns.BuildGameMenuButton = function() end
SlashCmdList = {}
loadfile('Core/Events.lua')('ArmoryPrototype', ns)
eventHandler(ns.A, 'ADDON_LOADED', 'ArmoryPrototype_ArtPack')
assert(refreshes == 0 and choiceRefreshes == 0)
eventHandler(ns.A, 'PLAYER_LOGIN')
assert(refreshes == 0 and choiceRefreshes == 0)
enabledAddons.ArmoryPrototype_ArtPack = true
eventHandler(ns.A, 'ADDON_LOADED', 'ArmoryPrototype_ArtPack')
assert(refreshes == 1 and choiceRefreshes == 1)
assert(appliedTexture == manager.textureRoot .. 'Cities\\modernarmory\\SettingsPanel.png')
assert(appliedPalette == manager:GetThemeTokens())

local paletteDescriptor = {
    apiVersion = 1,
    id = 'tests.palette.one',
    name = 'Palette Only',
    palette = {accent = {0.12, 0.34, 0.56}, card = {0.2, 0.3, 0.4, 0.9}},
}
local paletteOK, paletteID = api:RegisterTheme('Armory_Theme_Palette', paletteDescriptor)
assert(paletteOK and paletteID == 'tests.palette.one')
paletteDescriptor.palette.accent[1] = 1
local refreshesBeforePalette = refreshes
local choicesBeforePalette = choiceRefreshes
eventHandler(ns.A, 'ADDON_LOADED', 'Armory_Theme_Palette')
assert(refreshes == refreshesBeforePalette + 1 and choiceRefreshes == choicesBeforePalette + 1)
local paletteTokens = manager:GetThemeTokens(paletteID)
assert(paletteTokens.accent[1] == 0.12)
assert(paletteTokens.card[1] == 0.2)
assert(paletteTokens.background[1] == manager.themes.modernarmory.tokens.background[1])
assert(manager:IsThemeAvailable(paletteID))

local artworkOK, artworkID = api:RegisterTheme('Armory_Theme_Artwork', {
    apiVersion = 1,
    id = 'tests.artwork.only',
    name = 'Artwork Only',
    textures = {
        ['inventory.slot.normal'] =
            'Interface\\AddOns\\Armory_Theme_Artwork\\Textures\\slot.png',
    },
})
assert(artworkOK and artworkID == 'tests.artwork.only')
assert(manager:GetTextureForRole('inventory.slot.normal', artworkID)
    == 'Interface\\AddOns\\Armory_Theme_Artwork\\Textures\\slot.png')
assert(manager:GetThemeTokens(artworkID).text[1]
    == manager.themes.modernarmory.tokens.text[1])
assert(manager:IsThemeAvailable(artworkID))

local combinedOK, combinedID = api:RegisterTheme('Armory_Theme_Combined', {
    apiVersion = 1,
    id = 'tests.combined',
    name = 'Combined Theme',
    palette = {accent = {0.8, 0.6, 0.2}},
    textures = {
        ['settings.background'] =
            'Interface\\AddOns\\Armory_Theme_Combined\\Textures\\settings.blp',
    },
})
assert(combinedOK and combinedID == 'tests.combined')
assert(manager:GetThemeTokens(combinedID).accent[1] == 0.8)
assert(manager:GetTextureForRole('settings.background', combinedID)
    == 'Interface\\AddOns\\Armory_Theme_Combined\\Textures\\settings.blp')
assert(manager:GetTextureFor('Settings', combinedID)
    == 'Interface\\AddOns\\Armory_Theme_Combined\\Textures\\settings.blp')

local duplicateOK, duplicateError = api:RegisterTheme('Armory_Theme_Artwork', {
    apiVersion = 1,
    id = 'tests.artwork.only',
    name = 'Duplicate',
    palette = {accent = {1, 0, 0}},
})
assert(not duplicateOK and duplicateError:match('already registered'))
assert(manager.themes['tests.artwork.only'].name == 'Artwork Only')
local reservedOK = api:RegisterTheme('Armory_Theme_Artwork', {
    apiVersion = 1,
    id = 'modernarmory',
    name = 'Replacement',
    palette = {accent = {1, 0, 0}},
})
assert(not reservedOK and manager.themes.modernarmory.name == 'Modern Armory')

local unloadedOK, unloadedID = api:RegisterTheme('Armory_Theme_Unloaded', {
    apiVersion = 1,
    id = 'tests.unloaded',
    name = 'Not Loaded Yet',
    palette = {accent = {0.4, 0.4, 0.4}},
})
assert(unloadedOK and not manager:IsThemeAvailable(unloadedID))
enabledAddons.Armory_Theme_Unloaded = true
assert(manager:IsThemeAvailable(unloadedID))

local invalidDescriptors = {
    {apiVersion = 2, id = 'tests.bad.version', name = 'Bad Version',
        palette = {accent = {1, 1, 1}}},
    {apiVersion = 1, id = 'not-namespaced', name = 'Bad ID',
        palette = {accent = {1, 1, 1}}},
    {apiVersion = 1, id = 'tests.2bad', name = 'Bad Segment',
        palette = {accent = {1, 1, 1}}},
    {apiVersion = 1, id = 'Tests.uppercase', name = 'Bad Case',
        palette = {accent = {1, 1, 1}}},
    {apiVersion = 1, id = 'tests.empty', name = 'Empty'},
    {apiVersion = 1, id = 'tests.bad.color', name = 'Bad Color',
        palette = {accent = {1, 2, 1}}},
    {apiVersion = 1, id = 'tests.bad.role', name = 'Bad Role',
        textures = {['../bad'] = 'Interface\\AddOns\\Bad\\bad.png'}},
    {apiVersion = 1, id = 'tests.bad.path', name = 'Bad Path',
        textures = {['panel.background'] = 'Interface\\AddOns\\Bad\\missing.txt'}},
}
for index, descriptor in ipairs(invalidDescriptors) do
    local ok = api:RegisterTheme('Armory_Theme_Invalid', descriptor)
    assert(not ok, 'invalid descriptor ' .. index .. ' was accepted')
end
assert(not api:RegisterTheme('Bad Provider!', {
    apiVersion = 1,
    id = 'tests.bad.provider',
    name = 'Bad Provider',
    palette = {accent = {1, 1, 1}},
}))
assert(not api:RegisterTheme('Armory_Theme_Invalid', setmetatable({
    apiVersion = 1,
    id = 'tests.bad.metatable',
    name = 'Metatable',
    palette = {accent = {1, 1, 1}},
}, {__index = function() error('descriptor metamethod executed') end})))
assert(#printedErrors >= #invalidDescriptors + 2)

local options = manager:GetThemeOptions()
local listed = {}
for _, option in ipairs(options) do
    listed[option.id] = true
end
assert(listed.modernarmory and listed.darkobsidian and listed.stormwind)
assert(listed['tests.palette.one'] and listed['tests.artwork.only'] and listed['tests.combined'])

assert(manager:SetTheme(paletteID))
assert(saved.theme == paletteID)
enabledAddons.Armory_Theme_Palette = false
assert(manager:GetActiveThemeID() == 'modernarmory')
assert(saved.theme == paletteID)
options = manager:GetThemeOptions(saved.theme)
local preservedUnavailable = false
for _, option in ipairs(options) do
    if option.id == paletteID then
        preservedUnavailable = not option.available
    end
end
assert(preservedUnavailable)

manager:BeginPreview()
manager:GetPending().accentMode = 'gold'
assert(manager:ApplyPending())
assert(saved.theme == paletteID)
assert(saved.accentMode == 'gold')
enabledAddons.Armory_Theme_Palette = true
assert(manager:GetActiveThemeID() == paletteID)

saved.theme = 'tests.uninstalled.theme'
assert(manager:GetActiveThemeID() == 'modernarmory')
options = manager:GetThemeOptions(saved.theme)
assert(options[#options].id == saved.theme and not options[#options].available)
manager:BeginPreview()
manager:GetPending().accentMode = 'class'
assert(manager:ApplyPending())
assert(saved.theme == 'tests.uninstalled.theme')

enabledAddons.ArmoryPrototype_ArtPack = false
assert(manager:SetTheme('stormwind'))
assert(not manager:IsThemeAvailable('stormwind'))
assert(manager:GetTextureFor('Minimap', 'stormwind') == nil)
enabledAddons.ArmoryPrototype_ArtPack = true
assert(manager:IsThemeAvailable('stormwind'))
local cityIDs = {'modernarmory', 'stormwind', 'ironforge', 'darnassus', 'gnomeregan',
    'exodar', 'gilneas', 'orgrimmar', 'darkspear', 'thunderbluff', 'undercity',
    'silvermoon', 'bilgewater'}
for _, id in ipairs(cityIDs) do
    assert(manager:GetTextureFor('Settings', id)
        == manager.textureRoot .. 'Cities\\' .. id .. '\\SettingsPanel.png')
end
assert(manager:GetTextureFor('Settings', 'darkobsidian')
    == manager.textureRoot .. 'DarkObsidian\\SettingsPanel.png')
assert(manager:GetTextureFor('Settings', 'autorace')
    == manager.textureRoot .. 'Cities\\stormwind\\SettingsPanel.png')

local originalCity = manager.themes.stormwind
local legacyDescriptor = {
    apiVersion = 1,
    id = 'stormwind',
    textures = {
        ['settings.background'] =
            'Interface\\AddOns\\ArmoryPrototype_ArtPack\\Textures\\Themes\\Cities\\stormwind\\SettingsPanel.png',
    },
}
assert(not api:RegisterLegacyArtwork('Armory_Theme_Artwork', legacyDescriptor))
assert(not api:RegisterLegacyArtwork('ArmoryPrototype_ArtPack', {
    apiVersion = 1, id = 'stormwind', name = 'Replacement', textures = legacyDescriptor.textures,
}))
assert(not api:RegisterLegacyArtwork('ArmoryPrototype_ArtPack', {
    apiVersion = 1, id = 'stormwind',
    textures = {['settings.background'] = 'Interface\\AddOns\\Other\\SettingsPanel.png'},
}))
assert(not api:RegisterLegacyArtwork('ArmoryPrototype_ArtPack', {
    apiVersion = 1, id = 'darkobsidian',
    textures = {['settings.background'] = 'Interface\\AddOns\\ArmoryPrototype_ArtPack\\..\\Other\\SettingsPanel.png'},
}))
assert(not api:RegisterLegacyArtwork('ArmoryPrototype_ArtPack', {
    apiVersion = 1, id = 'darkobsidian',
    textures = {['settings.background'] = 'Interface/AddOns/ArmoryPrototype_ArtPack/./SettingsPanel.png'},
}))
local darkPath = 'Interface\\AddOns\\ArmoryPrototype_ArtPack\\Textures\\Themes\\DarkObsidian\\SettingsPanel.png'
assert(api:RegisterLegacyArtwork('ArmoryPrototype_ArtPack', {
    apiVersion = 1, id = 'darkobsidian', textures = {['settings.background'] = darkPath},
}))
assert(manager:GetTextureFor('Settings', 'darkobsidian') == darkPath)
assert(manager:GetTextureFor('Minimap', 'darkobsidian') ==
    manager.textureRoot .. 'Minimap\\Circle\\modernarmory.png')
assert(manager:GetTextureForRole('inventory.slot.normal', 'darkobsidian') == nil)
assert(api:RegisterLegacyArtwork('ArmoryPrototype_ArtPack', legacyDescriptor))
assert(not api:RegisterLegacyArtwork('ArmoryPrototype_ArtPack', legacyDescriptor))
assert(manager.themes.stormwind == originalCity and originalCity.name == 'Stormwind')
assert(manager:GetTextureFor('Settings', 'stormwind') == legacyDescriptor.textures['settings.background'])
assert(saved.theme == 'stormwind')
local refreshesBeforeArtPack = refreshes
local choicesBeforeArtPack = choiceRefreshes
eventHandler(ns.A, 'ADDON_LOADED', 'ArmoryPrototype_ArtPack')
assert(refreshes == refreshesBeforeArtPack + 1
    and choiceRefreshes == choicesBeforeArtPack + 1
    and appliedTexture == legacyDescriptor.textures['settings.background'])
assert(appliedPalette == manager:GetThemeTokens())
assert(manager:GetTextureFor('Minimap', 'stormwind') ==
    manager.textureRoot .. 'Minimap\\Circle\\stormwind.png')
assert(manager:GetTextureFor('Minimap', 'darkobsidian') ==
    manager.textureRoot .. 'Minimap\\Circle\\modernarmory.png')
assert(manager:GetTextureFor('Minimap', 'tests.artwork.only') ==
    manager.textureRoot .. 'Minimap\\Circle\\modernarmory.png')
enabledAddons.ArmoryPrototype_ArtPack = false
manager:Refresh()
assert(appliedTexture == nil and saved.theme == 'stormwind')
assert(manager:GetTextureFor('Minimap', 'stormwind') == nil)
assert(manager:GetTextureForRole('minimap.border.circle', 'tests.artwork.only') == nil)

UnitClass = function() return 'Unknown', 'UNKNOWN' end
assert(loadfile('UI/Theme.lua'))('ArmoryPrototype', ns)
assert(manager:SetTheme(combinedID))
ns.ApplyTheme()
assert(appliedTexture == 'Interface\\AddOns\\Armory_Theme_Combined\\Textures\\settings.blp')
assert(manager:SetTheme(paletteID))
manager:Refresh()
assert(appliedTexture == nil and appliedPalette.card[1] == 0.2)

assert(manager:SetTheme('Modern Armory'))
assert(saved.theme == 'Modern Armory')
assert(manager:GetActiveThemeID() == 'modernarmory')
assert(not manager:SetTheme('unknown-theme'))
local inventoryRefreshes=0
ns.InventoryWindow={RefreshAppearance=function() inventoryRefreshes=inventoryRefreshes+1 end}
manager:Refresh()
assert(inventoryRefreshes==1, 'theme refresh must update the inventory appearance')

print = originalPrint
print('Theme manager tests passed')
