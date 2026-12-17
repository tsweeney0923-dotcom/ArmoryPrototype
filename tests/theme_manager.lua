local artPackLoaded = false
local saved = {
    theme = 'modernarmory',
    accentMode = 'class',
    customColor = {0.85, 0.67, 0.32},
    factionEmblem = true,
}

C_AddOns = {
    IsAddOnLoaded = function(name)
        return name == 'ArmoryPrototype_ArtPack' and artPackLoaded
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
assert(saved.theme == 'modernarmory')
assert(manager.themes.darkobsidian.name == 'Dark Obsidian')
assert(manager:IsThemeAvailable('darkobsidian'))
assert(manager:GetActiveThemeID() == 'modernarmory')
local darkTokens = manager:GetThemeTokens('darkobsidian')
assert(darkTokens.id == 'darkobsidian')
assert(darkTokens.selected[3] > darkTokens.selected[1])

assert(manager:SetTheme('darkobsidian'))
assert(saved.theme == 'darkobsidian')
assert(manager:GetActiveThemeID() == 'darkobsidian')
assert(manager:GetTextureFor('Minimap', 'darkobsidian') == nil)

assert(manager:SetTheme('stormwind'))
assert(saved.theme == 'stormwind')
assert(not manager:IsThemeAvailable('stormwind'))
assert(manager:GetActiveThemeID() == 'modernarmory')
assert(manager:GetTextureFor('Minimap', 'stormwind') == nil)

manager:BeginPreview()
local pending = manager:GetPending()
pending.theme = 'unknown-theme'
pending.accentMode = 'gold'
assert(not manager:ApplyPending())
assert(saved.theme == 'stormwind')
assert(saved.accentMode == 'class')

manager:BeginPreview()
pending = manager:GetPending()
pending.theme = 'stormwind'
assert(manager:ApplyPending())
assert(saved.theme == 'stormwind')
assert(manager:GetActiveThemeID() == 'modernarmory')

artPackLoaded = true
assert(manager:IsThemeAvailable('stormwind'))
assert(manager:GetActiveThemeID() == 'stormwind')
assert(manager:GetTextureFor('Minimap', 'stormwind') ==
    manager.textureRoot .. 'Minimap\\Circle\\stormwind.png')
assert(manager:GetTextureFor('Minimap', 'darkobsidian') == nil)

assert(manager:SetTheme('Modern Armory'))
assert(saved.theme == 'Modern Armory')
assert(manager:GetActiveThemeID() == 'modernarmory')
print('Theme manager tests passed')
