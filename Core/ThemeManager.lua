-- ============================================================================
-- ARMORY PROTOTYPE: UNIVERSAL THEME MANAGER
--
-- Central theme selection and staged live preview for the entire addon.
-- ============================================================================

local addonName, ns = ...

ns.ThemeManager = {}

local manager = ns.ThemeManager
local pendingState = nil
local LEGACY_ART_PACK = 'ArmoryPrototype_ArtPack'
local legacyArtwork = {}
local registeredProviders = {}

-- ============================================================================
-- THEME REGISTRY
-- ============================================================================

manager.themes = {
    modernarmory = {
        name = 'Modern Armory',
        faction = 'Neutral',
        core = true,
        artwork = true,
        tokens = {
            id = 'modernarmory',
            background = {0.055, 0.062, 0.072, 0.97},
            header = {0.075, 0.082, 0.095, 0.98},
            sidebar = {0.065, 0.072, 0.084, 0.96},
            content = {0.078, 0.086, 0.098, 0.96},
            footer = {0.062, 0.068, 0.078, 0.98},
            card = {0.085, 0.095, 0.11, 0.94},
            divider = {0.28, 0.25, 0.19, 0.85},
            subtleDivider = {0.26, 0.24, 0.19, 0.80},
            border = {0.32, 0.29, 0.23, 0.85},
            borderAccent = {0.86, 0.67, 0.32, 0.95},
            cardBorder = {0.26, 0.24, 0.19, 0.85},
            navSelectedCategory = {0.24, 0.19, 0.10, 0.72},
            navSelectedSub = {0.24, 0.19, 0.10, 0.92},
            navHover = {1, 0.85, 0.45, 0.08},
            navActiveBorder = {0.65, 0.50, 0.24, 0.90},
            windowBorder = {0.56, 0.44, 0.22, 0.95},
            borderDisabled = {0.20, 0.19, 0.17, 0.50},
            accent = {0.86, 0.67, 0.32},
            accentText = {1, 0.92, 0.65},
            button = {0.10, 0.11, 0.13, 0.95},
            primary = {0.28, 0.22, 0.11, 0.96},
            selected = {0.28, 0.22, 0.11, 0.96},
            disabled = {0.08, 0.09, 0.10, 0.70},
            hover = {1, 0.85, 0.45, 0.12},
            text = {0.88, 0.86, 0.80},
            labelText = {0.92, 0.90, 0.84},
            muted = {0.78, 0.77, 0.73},
            disabledText = {0.45, 0.44, 0.42},
        },
    },
    darkobsidian = {
        name = 'Dark Obsidian',
        faction = 'Neutral',
        core = true,
        artwork = false,
        tokens = {
            id = 'darkobsidian',
            background = {0.025, 0.030, 0.040, 0.99},
            header = {0.035, 0.043, 0.058, 0.99},
            sidebar = {0.032, 0.040, 0.055, 0.98},
            content = {0.040, 0.050, 0.066, 0.98},
            footer = {0.030, 0.038, 0.052, 0.99},
            card = {0.052, 0.064, 0.082, 0.98},
            divider = {0.16, 0.19, 0.24, 0.95},
            subtleDivider = {0.13, 0.16, 0.21, 0.90},
            border = {0.20, 0.23, 0.29, 0.95},
            borderAccent = {0.62, 0.47, 0.25, 0.95},
            cardBorder = {0.20, 0.23, 0.29, 0.95},
            navSelectedCategory = {0.075, 0.20, 0.36, 0.90},
            navSelectedSub = {0.075, 0.20, 0.36, 0.98},
            navHover = {0.24, 0.56, 0.95, 0.18},
            navActiveBorder = {0.22, 0.52, 0.86, 0.95},
            windowBorder = {0.20, 0.23, 0.29, 0.95},
            borderDisabled = {0.15, 0.17, 0.21, 0.65},
            accent = {0.78, 0.60, 0.32},
            accentText = {1, 0.88, 0.62},
            button = {0.060, 0.074, 0.096, 0.98},
            primary = {0.22, 0.17, 0.09, 0.98},
            selected = {0.075, 0.20, 0.36, 0.98},
            disabled = {0.050, 0.060, 0.076, 0.78},
            hover = {0.24, 0.56, 0.95, 0.18},
            text = {0.91, 0.93, 0.97},
            labelText = {0.91, 0.93, 0.97},
            muted = {0.70, 0.75, 0.83},
            disabledText = {0.43, 0.48, 0.56},
        },
    },

    -- ALLIANCE CITIES
    stormwind    = { name = 'Stormwind',     faction = 'Alliance', artwork = true, legacyPack = LEGACY_ART_PACK },
    ironforge    = { name = 'Ironforge',     faction = 'Alliance', artwork = true, legacyPack = LEGACY_ART_PACK },
    darnassus    = { name = 'Darnassus',     faction = 'Alliance', artwork = true, legacyPack = LEGACY_ART_PACK },
    gnomeregan   = { name = 'Gnomeregan',    faction = 'Alliance', artwork = true, legacyPack = LEGACY_ART_PACK },
    exodar       = { name = 'Exodar',        faction = 'Alliance', artwork = true, legacyPack = LEGACY_ART_PACK },
    gilneas      = { name = 'Gilneas',       faction = 'Alliance', artwork = true, legacyPack = LEGACY_ART_PACK },

    -- HORDE CITIES
    orgrimmar    = { name = 'Orgrimmar',     faction = 'Horde', artwork = true, legacyPack = LEGACY_ART_PACK },
    darkspear    = { name = 'Darkspear',     faction = 'Horde', artwork = true, legacyPack = LEGACY_ART_PACK },
    thunderbluff = { name = 'Thunder Bluff', faction = 'Horde', artwork = true, legacyPack = LEGACY_ART_PACK },
    undercity    = { name = 'Undercity',     faction = 'Horde', artwork = true, legacyPack = LEGACY_ART_PACK },
    silvermoon   = { name = 'Silvermoon',    faction = 'Horde', artwork = true, legacyPack = LEGACY_ART_PACK },
    bilgewater   = { name = 'Bilgewater',    faction = 'Horde', artwork = true, legacyPack = LEGACY_ART_PACK },
}

local PALETTE_KEYS = {}
for key in pairs(manager.themes.modernarmory.tokens) do
    if key ~= 'id' then
        PALETTE_KEYS[key] = true
    end
end

local function IsFiniteNumber(value)
    return type(value) == 'number' and value == value
        and value ~= math.huge and value ~= -math.huge
end

local function IsValidThemeID(id)
    if type(id) ~= 'string' or #id > 96 or id:sub(1, 1) == '.' or id:sub(-1) == '.'
        or id:find('%.%.') then
        return false
    end
    local parts = 0
    for part in id:gmatch('[^.]+') do
        if not part:match('^[a-z][a-z0-9_-]*$') then return false end
        parts = parts + 1
    end
    return parts >= 2
end

local function CopyPalette(palette)
    if palette == nil then return {} end
    if type(palette) ~= 'table' or getmetatable(palette) ~= nil then
        return nil, 'palette must be a plain table.'
    end

    local copy = {}
    for key, color in pairs(palette) do
        if not PALETTE_KEYS[key] then
            return nil, 'palette contains an unsupported token.'
        end
        if type(color) ~= 'table' or getmetatable(color) ~= nil then
            return nil, ('palette token "%s" must be an RGB or RGBA array.'):format(key)
        end
        for index = 1, 3 do
            if not IsFiniteNumber(color[index]) or color[index] < 0 or color[index] > 1 then
                return nil, ('palette token "%s" must contain RGB values between 0 and 1.'):format(key)
            end
        end
        if color[4] ~= nil
            and (not IsFiniteNumber(color[4]) or color[4] < 0 or color[4] > 1) then
            return nil, ('palette token "%s" alpha must be between 0 and 1.'):format(key)
        end
        for index in pairs(color) do
            if type(index) ~= 'number' or index < 1 or index > 4 or index % 1 ~= 0 then
                return nil, ('palette token "%s" must be an RGB or RGBA array.'):format(key)
            end
        end
        copy[key] = {color[1], color[2], color[3], color[4]}
    end
    return copy
end

local function CopyTextures(textures)
    if textures == nil then return {} end
    if type(textures) ~= 'table' or getmetatable(textures) ~= nil then
        return nil, 'textures must be a plain role-to-path table.'
    end

    local copy = {}
    for role, path in pairs(textures) do
        if type(role) ~= 'string' or not role:match('^[a-z][a-z0-9%.%-_]*$')
            or role:match('%.%.') or role:sub(-1) == '.' then
            return nil, 'texture roles must be stable lowercase identifiers.'
        end
        if type(path) ~= 'string' or path == '' or #path > 512 or path:find('%c') then
            return nil, ('texture role "%s" must have a valid addon texture path.'):format(role)
        end
        local isAddonPath = path:match('^Interface\\AddOns\\[%w_%-]+\\')
            or path:match('^Interface/AddOns/[%w_%-]+/')
        local normalizedPath = path:gsub('\\', '/')
        if normalizedPath:find('/%./') or normalizedPath:find('/%.%./') then
            return nil, ('texture role "%s" cannot contain traversal segments.'):format(role)
        end
        local extension = path:lower()
        local supportedFormat = extension:match('%.blp$') or extension:match('%.png$')
            or extension:match('%.tga$') or extension:match('%.jpg$')
            or extension:match('%.jpeg$')
        if not isAddonPath or not supportedFormat then
            return nil, ('texture role "%s" must reference an addon-local BLP, PNG, TGA, or JPEG file.'):format(role)
        end
        copy[role] = path
    end
    return copy
end

local function MergePaletteTokens(themeID, palette)
    local tokens = {}
    for key, value in pairs(manager.themes.modernarmory.tokens) do
        tokens[key] = type(value) == 'table' and {unpack(value)} or value
    end
    for key, value in pairs(palette) do
        tokens[key] = {unpack(value)}
    end
    tokens.id = themeID
    return tokens
end

function manager:RegisterTheme(providerAddon, descriptor)
    local function reject(reason)
        local provider = type(providerAddon) == 'string' and providerAddon or '<invalid>'
        print(('Armory Theme API v1 rejected registration from %s: %s'):format(provider, reason))
        return false, reason
    end

    if type(providerAddon) ~= 'string' or #providerAddon > 128
        or not providerAddon:match('^[%w_%-]+$') then
        return reject('provider addon name is invalid.')
    end
    if type(descriptor) ~= 'table' or getmetatable(descriptor) ~= nil then
        return reject('descriptor must be a plain table.')
    end
    if descriptor.apiVersion ~= 1 then
        return reject('descriptor apiVersion must be 1.')
    end
    if not IsValidThemeID(descriptor.id) then
        return reject('theme id must be a stable, namespaced identifier.')
    end
    if type(descriptor.name) ~= 'string' or descriptor.name == ''
        or #descriptor.name > 80 or descriptor.name:find('%c') then
        return reject('theme name must be a non-empty display string of at most 80 characters.')
    end
    if self.themes[descriptor.id] then
        return reject(('theme id "%s" is already registered.'):format(descriptor.id))
    end

    local palette, paletteError = CopyPalette(descriptor.palette)
    if not palette then return reject(paletteError) end
    local textures, textureError = CopyTextures(descriptor.textures)
    if not textures then return reject(textureError) end
    if next(palette) == nil and next(textures) == nil then
        return reject('theme must provide at least one palette token or texture role.')
    end

    local theme = {
        id = descriptor.id,
        name = descriptor.name,
        core = false,
        artwork = next(textures) ~= nil,
        providerAddon = providerAddon,
        palette = palette,
        tokens = MergePaletteTokens(descriptor.id, palette),
        textures = textures,
    }
    if descriptor.faction ~= nil then
        if type(descriptor.faction) ~= 'string' or descriptor.faction == ''
            or #descriptor.faction > 40
            or descriptor.faction:find('%c') then
            return reject('faction must be a display string of at most 40 characters.')
        end
        theme.faction = descriptor.faction
    end

    self.themes[theme.id] = theme
    registeredProviders[providerAddon] = true
    return true, theme.id
end

function manager:RegisterLegacyArtwork(providerAddon, descriptor)
    local function reject(reason)
        print(('Armory Theme API v1 rejected legacy artwork: %s'):format(reason))
        return false, reason
    end
    if providerAddon ~= LEGACY_ART_PACK then
        return reject('provider is not authorized for legacy artwork.')
    end
    if type(descriptor) ~= 'table' or getmetatable(descriptor) ~= nil
        or descriptor.apiVersion ~= 1 then
        return reject('descriptor must be a plain API v1 table.')
    end
    for key in pairs(descriptor) do
        if key ~= 'apiVersion' and key ~= 'id' and key ~= 'textures' then
            return reject('legacy artwork cannot replace theme metadata or palette.')
        end
    end
    local id = descriptor.id
    local theme = type(id) == 'string' and self.themes[id]
    if not theme or (theme.legacyPack ~= LEGACY_ART_PACK
        and id ~= 'modernarmory' and id ~= 'darkobsidian') then
        return reject('theme id is not a supported legacy theme.')
    end
    local textures, err = CopyTextures(descriptor.textures)
    if not textures then return reject(err) end
    if not next(textures) then return reject('at least one texture role is required.') end
    local existing = legacyArtwork[id]
    for role, path in pairs(textures) do
        if not path:match('^Interface\\AddOns\\ArmoryPrototype_ArtPack\\')
            and not path:match('^Interface/AddOns/ArmoryPrototype_ArtPack/') then
            return reject('legacy artwork must belong to the authorized provider.')
        end
        if existing and existing[role] then
            return reject(('artwork for "%s" is already registered.'):format(role))
        end
    end
    if not existing then
        existing = {}
        legacyArtwork[id] = existing
    end
    for role, path in pairs(textures) do existing[role] = path end
    registeredProviders[providerAddon] = true
    return true, id
end

local publicAPI = {
    API_VERSION = 1,
}

function publicAPI:RegisterTheme(providerAddon, descriptor)
    return manager:RegisterTheme(providerAddon, descriptor)
end

function publicAPI:RegisterLegacyArtwork(providerAddon, descriptor)
    return manager:RegisterLegacyArtwork(providerAddon, descriptor)
end

_G.ArmoryThemeAPI = publicAPI

-- ============================================================================
-- RACE TO CITY MAPPING
-- ============================================================================

manager.raceThemes = {
    Human    = 'stormwind',
    Dwarf    = 'ironforge',
    NightElf = 'darnassus',
    Gnome    = 'gnomeregan',
    Draenei  = 'exodar',
    Worgen   = 'gilneas',

    Orc      = 'orgrimmar',
    Troll    = 'darkspear',
    Tauren   = 'thunderbluff',
    Scourge  = 'undercity',
    BloodElf = 'silvermoon',
    Goblin   = 'bilgewater',
}

manager.textureRoot = 'Interface\\AddOns\\ArmoryPrototype_ArtPack\\Textures\\Themes\\'
-- Kept only to resolve the existing city/minimap files during migration.
function manager:HasArtPack()
    return type(C_AddOns) == 'table' and type(C_AddOns.IsAddOnLoaded) == 'function'
        and C_AddOns.IsAddOnLoaded(LEGACY_ART_PACK) == true
end
function manager:IsThemeAvailable(id)
    local theme = self.themes[id]
    if not theme then return false end
    if theme.core == true then return true end
    if theme.legacyPack == LEGACY_ART_PACK then return self:HasArtPack() end
    if theme.providerAddon then
        return type(C_AddOns) == 'table' and type(C_AddOns.IsAddOnLoaded) == 'function'
            and C_AddOns.IsAddOnLoaded(theme.providerAddon) == true
    end
    return false
end


-- ============================================================================
-- THEME RESOLUTION HELPERS
-- ============================================================================

function manager:GetFactionTheme()
    local faction = UnitFactionGroup('player')
    if faction == 'Alliance' then return 'stormwind' end
    if faction == 'Horde' then return 'orgrimmar' end
    return 'modernarmory'
end

function manager:GetRaceTheme()
    local _, raceFile = UnitRace('player')
    if raceFile then
        local themeID = self.raceThemes[raceFile]
        if themeID and self.themes[themeID] then
            return themeID
        end
    end
    return self:GetFactionTheme()
end

function manager:ResolveThemeID(selection)
    if selection == 'autofaction' then
        return self:GetFactionTheme()
    end
    if selection == 'autorace' then
        return self:GetRaceTheme()
    end
    if selection == 'Modern Armory' then
        return 'modernarmory'
    end
    if selection and self.themes[selection] then
        return selection
    end
    return 'modernarmory'
end

function manager:GetActiveThemeID()
    local selected = self:ResolveThemeID(ns.GetSetting('theme'))
    if self:IsThemeAvailable(selected) then
        return selected
    end
    return 'modernarmory'
end

function manager:GetActiveTheme()
    return self.themes[self:GetActiveThemeID()]
end

function manager:GetThemeTokens(themeSelection)
    local themeID = themeSelection and self:ResolveThemeID(themeSelection) or self:GetActiveThemeID()
    if not self:IsThemeAvailable(themeID) then
        themeID = 'modernarmory'
    end
    local theme = self.themes[themeID]
    return (theme and theme.tokens) or self.themes.modernarmory.tokens
end

function manager:GetTextureForRole(role, themeSelection)
    if type(role) ~= 'string' then return nil end
    local themeID = self:ResolveThemeID(themeSelection or ns.GetSetting('theme'))
    local theme = self.themes[themeID]
    if not theme or not self:IsThemeAvailable(themeID) then
        if themeID ~= 'modernarmory' then
            return self:GetTextureForRole(role, 'modernarmory')
        end
        return nil
    end

    local path = theme.textures and theme.textures[role]
    if path then return path end

    if self:HasArtPack() then
        local registered = legacyArtwork[themeID]
        if registered and registered[role] then return registered[role] end
        if role == 'settings.background' then
            if themeID == 'darkobsidian' then
                return self.textureRoot .. 'DarkObsidian\\SettingsPanel.png'
            end
            if theme.legacyPack == LEGACY_ART_PACK or themeID == 'modernarmory' then
                return self.textureRoot .. 'Cities\\' .. themeID .. '\\SettingsPanel.png'
            end
        end
    end

    if theme.legacyPack == LEGACY_ART_PACK and self:HasArtPack()
        and (role == 'minimap.border.circle' or role == 'minimap.border.square') then
        local shape = role:match('%.(circle)$') and 'Circle' or 'Square'
        return self.textureRoot .. 'Minimap\\' .. shape .. '\\' .. themeID .. '.png'
    end

    if themeID ~= 'modernarmory' then
        return self:GetTextureForRole(role, 'modernarmory')
    end
    if self:HasArtPack()
        and (role == 'minimap.border.circle' or role == 'minimap.border.square') then
        local shape = role:match('%.(circle)$') and 'Circle' or 'Square'
        return self.textureRoot .. 'Minimap\\' .. shape .. '\\modernarmory.png'
    end
    return nil
end

function manager:GetTextureFor(component, themeSelection)
    local themeID = self:ResolveThemeID(themeSelection or ns.GetSetting('theme'))
    if component == 'Settings' then
        return self:GetTextureForRole('settings.background', themeID)
    end
    if component == 'Minimap' then
        local shape = ns.MinimapModule and ns.MinimapModule:GetShape() or 'Circle'
        if shape ~= 'Circle' and shape ~= 'Square' then return nil end
        local role = shape == 'Circle' and 'minimap.border.circle' or 'minimap.border.square'
        return self:GetTextureForRole(role, themeID)
    end
    return nil
end

function manager:GetTexture(component)
    return self:GetTextureFor(component, ns.GetSetting('theme'))
end

function manager:GetThemes()
    return self.themes
end

function manager:GetThemeOptions(selectedTheme)
    local options = {
        {name = 'Modern Armory', id = 'modernarmory', available = true},
        {name = 'Dark Obsidian', id = 'darkobsidian', available = true},
        {name = 'Auto Faction', id = 'autofaction', available = true},
        {name = 'Auto Race', id = 'autorace', available = true},
    }
    local legacyIDs = {
        'stormwind', 'ironforge', 'darnassus', 'gnomeregan', 'exodar', 'gilneas',
        'orgrimmar', 'darkspear', 'thunderbluff', 'undercity', 'silvermoon', 'bilgewater',
    }
    local included = {}
    for _, option in ipairs(options) do
        included[option.id] = true
    end
    for _, id in ipairs(legacyIDs) do
        local theme = self.themes[id]
        options[#options + 1] = {
            name = theme.name,
            id = id,
            available = self:IsThemeAvailable(id),
        }
        included[id] = true
    end

    local external = {}
    for id, theme in pairs(self.themes) do
        if theme.providerAddon then
            external[#external + 1] = {name = theme.name, id = id, available = self:IsThemeAvailable(id)}
            included[id] = true
        end
    end
    table.sort(external, function(a, b)
        if a.name == b.name then return a.id < b.id end
        return a.name:lower() < b.name:lower()
    end)
    for _, option in ipairs(external) do
        options[#options + 1] = option
    end

    if type(selectedTheme) == 'string' and selectedTheme ~= ''
        and not included[selectedTheme] and selectedTheme ~= 'Modern Armory' then
        options[#options + 1] = {
            name = ('Unavailable theme (%s)'):format(selectedTheme),
            id = selectedTheme,
            available = false,
        }
    end
    return options
end

function manager:SetTheme(themeID)
    if themeID ~= 'autofaction'
        and themeID ~= 'autorace'
        and themeID ~= 'Modern Armory'
        and self.themes[themeID] == nil then
        return false
    end
    ns.SetSetting('theme', themeID)
    return true
end

-- ============================================================================
-- STAGED PREVIEW LIFECYCLE (SettingsPanel Appearance / Themes)
-- ============================================================================

local function SnapshotSaved()
    local savedColor = ns.GetSetting('customColor') or {0.86, 0.67, 0.32}
    return {
        theme         = ns.GetSetting('theme') or 'modernarmory',
        accentMode    = ns.GetSetting('accentMode') or 'gold',
        customColor   = {savedColor[1], savedColor[2], savedColor[3]},
        factionEmblem = ns.GetSetting('factionEmblem') ~= false,
    }
end

function manager:BeginPreview()
    pendingState = SnapshotSaved()
    return pendingState
end

function manager:GetPending()
    if not pendingState then
        pendingState = SnapshotSaved()
    end
    return pendingState
end

function manager:HasPendingChanges()
    if not pendingState then return false end
    local saved = SnapshotSaved()
    if pendingState.theme ~= saved.theme then return true end
    if pendingState.accentMode ~= saved.accentMode then return true end
    if pendingState.factionEmblem ~= saved.factionEmblem then return true end
    local pc, sc = pendingState.customColor, saved.customColor
    if math.abs((pc[1] or 0) - (sc[1] or 0)) > 0.001
        or math.abs((pc[2] or 0) - (sc[2] or 0)) > 0.001
        or math.abs((pc[3] or 0) - (sc[3] or 0)) > 0.001 then
        return true
    end
    return false
end

function manager:ApplyPending()
    if not pendingState then return false end
    local savedTheme = ns.GetSetting('theme')
    if not self:SetTheme(pendingState.theme) and pendingState.theme ~= savedTheme then
        return false
    end
    ns.SetSetting('accentMode', pendingState.accentMode)
    ns.SetSetting('customColor', {
        pendingState.customColor[1],
        pendingState.customColor[2],
        pendingState.customColor[3],
    })
    ns.SetSetting('factionEmblem', pendingState.factionEmblem)
    pendingState = SnapshotSaved()
    self:Refresh()
    return true
end

function manager:ResetPreview()
    pendingState = SnapshotSaved()
    return pendingState
end

function manager:DiscardPreview()
    pendingState = nil
end

function manager:Refresh()
    if ns.settingsWindow and ns.settingsWindow.themeBackground then
        ns.settingsWindow.themeBackground:SetTexture(self:GetTexture('Settings'))
    end

    if ns.ApplyTheme then
        ns.ApplyTheme()
    end
    if ns.settingsWindow and ns.settingsWindow.ApplyThemePalette then
        ns.settingsWindow:ApplyThemePalette(self:GetThemeTokens())
    end
    if ns.MinimapModule then
        ns.MinimapModule:RefreshAppearance()
    end
    if ns.InventoryWindow and type(ns.InventoryWindow.RefreshAppearance) == 'function' then
        ns.InventoryWindow:RefreshAppearance()
    end
end

function manager:OnAddonLoaded(loadedAddon)
    if loadedAddon == LEGACY_ART_PACK or registeredProviders[loadedAddon] then
        self:Refresh()
        if ns.settingsWindow and ns.settingsWindow.RefreshThemeChoices then
            ns.settingsWindow:RefreshThemeChoices()
        end
    end
end
