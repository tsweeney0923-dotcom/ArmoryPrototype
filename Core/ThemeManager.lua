-- ============================================================================
-- ARMORY PROTOTYPE: UNIVERSAL THEME MANAGER
--
-- Central theme selection and staged live preview for the entire addon.
-- ============================================================================

local addonName, ns = ...

ns.ThemeManager = {}

local manager = ns.ThemeManager
local pendingState = nil

-- ============================================================================
-- THEME REGISTRY
-- ============================================================================

manager.themes = {
    modernarmory = { name = 'Modern Armory', faction = 'Neutral' },

    -- ALLIANCE CITIES
    stormwind    = { name = 'Stormwind',     faction = 'Alliance' },
    ironforge    = { name = 'Ironforge',     faction = 'Alliance' },
    darnassus    = { name = 'Darnassus',     faction = 'Alliance' },
    gnomeregan   = { name = 'Gnomeregan',    faction = 'Alliance' },
    exodar       = { name = 'Exodar',        faction = 'Alliance' },
    gilneas      = { name = 'Gilneas',       faction = 'Alliance' },

    -- HORDE CITIES
    orgrimmar    = { name = 'Orgrimmar',     faction = 'Horde' },
    darkspear    = { name = 'Darkspear',     faction = 'Horde' },
    thunderbluff = { name = 'Thunder Bluff', faction = 'Horde' },
    undercity    = { name = 'Undercity',     faction = 'Horde' },
    silvermoon   = { name = 'Silvermoon',    faction = 'Horde' },
    bilgewater   = { name = 'Bilgewater',    faction = 'Horde' },
}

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
-- The artwork addon is optional. Its presence unlocks decorative themes.
function manager:HasArtPack()
    return type(C_AddOns) == 'table' and type(C_AddOns.IsAddOnLoaded) == 'function'
        and C_AddOns.IsAddOnLoaded('ArmoryPrototype_ArtPack') == true
end
function manager:IsThemeAvailable(id)
    return id == 'modernarmory' or (self:HasArtPack() and self.themes[id] ~= nil)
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
    return self:ResolveThemeID(ns.GetSetting('theme'))
end

function manager:GetActiveTheme()
    return self.themes[self:GetActiveThemeID()]
end

function manager:GetTextureFor(component, themeSelection)
    -- Preserve saved selections, but never return a path to absent artwork.
    if not self:HasArtPack() then return nil end
    local themeID = self:ResolveThemeID(themeSelection or ns.GetSetting('theme'))
    if component == 'Settings' then
        -- The optional pack has no Settings backgrounds; do not guess an asset path.
        return nil
    end
    if component == 'Minimap' then
        local shape = ns.MinimapModule and ns.MinimapModule:GetShape() or 'Circle'
        if shape ~= 'Circle' and shape ~= 'Square' then return nil end
        if not self.themes[themeID] then return nil end
        return self.textureRoot .. 'Minimap\\' .. shape .. '\\' .. themeID .. '.png'
    end
    return nil
end

function manager:GetTexture(component)
    return self:GetTextureFor(component, ns.GetSetting('theme'))
end

function manager:GetThemes()
    return self.themes
end

function manager:SetTheme(themeID)
    if themeID ~= 'autofaction'
        and themeID ~= 'autorace'
        and not self:IsThemeAvailable(themeID) then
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
    self:SetTheme(pendingState.theme)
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
    if ns.MinimapModule then
        ns.MinimapModule:RefreshAppearance()
    end
end
