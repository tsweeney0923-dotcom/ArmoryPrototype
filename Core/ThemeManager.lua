-- ============================================================================
-- ARMORY PROTOTYPE: UNIVERSAL THEME MANAGER
--
-- Central theme selection for the entire addon.
--
-- Supports:
--   Modern Armory (Default)
--   Manual City Themes
--   Automatic Faction Themes
--   Automatic Race Themes
--
-- Theme selection is independent of class-color accents.
--
-- Future modules:
--   Character Sheet, Action Bars, Unit Frames, Bags,
--   Quest Tracker, Map, Minimap, and Developer Tools.
-- ============================================================================

local addonName, ns = ...

ns.ThemeManager = {}

local manager = ns.ThemeManager

-- ============================================================================
-- THEME REGISTRY
-- ============================================================================

manager.themes = {

    modernarmory = {
        name = 'Modern Armory',
        faction = 'Neutral'
    },

    -- ALLIANCE CITIES

    stormwind = {
        name = 'Stormwind',
        faction = 'Alliance'
    },

    ironforge = {
        name = 'Ironforge',
        faction = 'Alliance'
    },

    darnassus = {
        name = 'Darnassus',
        faction = 'Alliance'
    },

    gnomeregan = {
        name = 'Gnomeregan',
        faction = 'Alliance'
    },

    exodar = {
        name = 'Exodar',
        faction = 'Alliance'
    },

    gilneas = {
        name = 'Gilneas',
        faction = 'Alliance'
    },

    -- HORDE CITIES

    orgrimmar = {
        name = 'Orgrimmar',
        faction = 'Horde'
    },

    darkspear = {
        name = 'Darkspear',
        faction = 'Horde'
    },

    thunderbluff = {
        name = 'Thunder Bluff',
        faction = 'Horde'
    },

    undercity = {
        name = 'Undercity',
        faction = 'Horde'
    },

    silvermoon = {
        name = 'Silvermoon',
        faction = 'Horde'
    },

    bilgewater = {
        name = 'Bilgewater',
        faction = 'Horde'
    }

}

-- ============================================================================
-- RACE TO CITY MAPPING
--
-- Uses the nonlocalized race identifier from UnitRace().
-- Races without a dedicated theme use their faction theme.
-- ============================================================================

manager.raceThemes = {

    Human = 'stormwind',
    Dwarf = 'ironforge',
    NightElf = 'darnassus',
    Gnome = 'gnomeregan',
    Draenei = 'exodar',
    Worgen = 'gilneas',

    Orc = 'orgrimmar',
    Troll = 'darkspear',
    Tauren = 'thunderbluff',
    Scourge = 'undercity',
    BloodElf = 'silvermoon',
    Goblin = 'bilgewater'

}

-- ============================================================================
-- THEME TEXTURE DIRECTORY
-- ============================================================================

manager.textureRoot =
    'Interface\\AddOns\\ArmoryPrototype\\Textures\\Themes\\'

-- ============================================================================
-- GET FACTION DEFAULT
--
-- Alliance defaults to Stormwind.
-- Horde defaults to Orgrimmar.
-- Neutral defaults to Modern Armory.
-- ============================================================================

function manager:GetFactionTheme()

    local faction = UnitFactionGroup('player')

    if faction == 'Alliance' then
        return 'stormwind'
    end

    if faction == 'Horde' then
        return 'orgrimmar'
    end

    return 'modernarmory'

end

-- ============================================================================
-- GET RACE DEFAULT
--
-- Detects the character's race and selects its city theme.
-- Falls back to the faction default.
-- ============================================================================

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

-- ============================================================================
-- GET ACTIVE THEME
--
-- Theme selection modes:
--
-- modernarmory = Default
-- autofaction   = Automatically select by faction
-- autorace      = Automatically select by race
-- city ID       = Manually selected city
-- ============================================================================

function manager:GetActiveThemeID()

    local selected = ns.GetSetting('theme')

    if selected == 'autofaction' then
        return self:GetFactionTheme()
    end

    if selected == 'autorace' then
        return self:GetRaceTheme()
    end

    -- Compatibility with our existing saved theme name.
    if selected == 'Modern Armory' then
        return 'modernarmory'
    end

    if selected and self.themes[selected] then
        return selected
    end

    -- Safe fallback for unknown or missing preferences.
    return 'modernarmory'

end

-- ============================================================================
-- GET ACTIVE THEME INFORMATION
-- ============================================================================

function manager:GetActiveTheme()

    local themeID = self:GetActiveThemeID()

    return self.themes[themeID]

end

-- ============================================================================
-- GET THEME TEXTURE
--
-- Each UI component requests its own theme artwork.
--
-- Example:
--   manager:GetTexture('Settings')
--
-- Future:
--   manager:GetTexture('Character')
--   manager:GetTexture('ActionBars')
--   manager:GetTexture('Bags')
-- ============================================================================

function manager:GetTexture(component)

    local themeID = self:GetActiveThemeID()

    -- Currently only Settings artwork exists.
    if component == 'Settings' then

        return self.textureRoot ..
            'Settings\\' ..
            themeID ..
            '.png'

    end

    -- Other component textures will be added later.
    return nil

end

-- ============================================================================
-- GET AVAILABLE THEMES
--
-- Returns the theme registry for Settings menus.
-- ============================================================================

function manager:GetThemes()

    return self.themes

end

-- ============================================================================
-- SET SELECTED THEME
--
-- Validates the selection before saving.
-- Does not modify class-color accent preferences.
-- ============================================================================

function manager:SetTheme(themeID)

    if themeID ~= 'autofaction'
        and themeID ~= 'autorace'
        and not self.themes[themeID] then

        return false

    end

    ns.SetSetting('theme', themeID)

    return true

end

-- ============================================================================
-- REFRESH THEME
--
-- Future UI modules will register theme update callbacks.
-- For now, preserve the existing theme application logic.
-- ============================================================================

function manager:Refresh()

    if ns.ApplyTheme then
        ns.ApplyTheme()
    end

end
-- ============================================================
-- PENDING APPEARANCE: changes remain in memory until Apply.
-- ============================================================
local function CopyColor(color)
    color = color or {0.85, 0.67, 0.32}
    return {color[1], color[2], color[3]}
end
function manager:BeginPreview()
    self.pending = {
        theme = ns.GetSetting('theme') or 'modernarmory',
        accentMode = ns.GetSetting('accentMode') or 'class',
        customColor = CopyColor(ns.GetSetting('customColor')),
        factionEmblem = ns.GetSetting('factionEmblem') ~= false
    }
    return self.pending
end
function manager:GetPending()
    return self.pending or self:BeginPreview()
end
function manager:DiscardPreview()
    self.pending = nil
end
function manager:ResetPreview()
    return self:BeginPreview()
end
function manager:HasPendingChanges()
    if not self.pending then return false end
    local p = self.pending
    local c = ns.GetSetting('customColor') or {0.85, 0.67, 0.32}
    return p.theme ~= ns.GetSetting('theme')
        or p.accentMode ~= ns.GetSetting('accentMode')
        or p.factionEmblem ~= (ns.GetSetting('factionEmblem') ~= false)
        or p.customColor[1] ~= c[1] or p.customColor[2] ~= c[2]
        or p.customColor[3] ~= c[3]
end
function manager:ResolveThemeID(selected)
    if selected == 'autofaction' then return self:GetFactionTheme() end
    if selected == 'autorace' then return self:GetRaceTheme() end
    if selected == 'Modern Armory' then return 'modernarmory' end
    if self.themes[selected] then return selected end
    return 'modernarmory'
end
function manager:GetTextureFor(component, selected)
    if component ~= 'Settings' then return nil end
    local id = self:ResolveThemeID(selected)
    return self.textureRoot .. 'Settings\\' .. id .. '.png'
end
function manager:ApplyPending()
    if not self.pending then return false end
    local p = self.pending
    if p.theme ~= 'autofaction' and p.theme ~= 'autorace'
        and p.theme ~= 'Modern Armory' and not self.themes[p.theme] then
        return false
    end
    -- Write settings as a batch, then refresh the UI once.
    local cfg = ns.InitSettings()
    cfg.theme = p.theme
    cfg.accentMode = p.accentMode
    cfg.customColor = CopyColor(p.customColor)
    cfg.factionEmblem = p.factionEmblem
    self.pending = nil
    self:Refresh()
    return true
end
