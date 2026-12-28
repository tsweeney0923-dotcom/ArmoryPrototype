-- ============================================================================
-- ARMORY PROTOTYPE: PROFILE MANAGER (STAGE 2 + AUTO SPEC SWITCHING)
-- Account-wide user-created profiles and per-character/spec assignments.
-- Automatically switches profiles on specialization change when enabled.
-- ============================================================================

local addonName, ns = ...
ns.ProfileManager = ns.ProfileManager or {}
local manager = ns.ProfileManager
manager.schemaVersion = 2

local DEFAULT_SETTINGS = {}
local PROFILE_SETTING_KEYS = {
    theme = true,
    accentMode = true,
    customColor = true,
    factionEmblem = true,
    showMinimap = true,
    showGameMenu = true,
}
local ACCOUNT_SETTINGS_KEYS = {
    settingsPage = true,
    settingsX = true,
    settingsY = true,
    developerMode = true,
    autoGCEnabled = true,
}
local PROFILE_INVENTORY_FIELDS = {
    'profilePositions',
    'profileLayouts',
    'profileCategories',
    'profileGroups',
    'characterBankLayouts',
    'warbandBankLayouts',
}
local lastAppliedProfile = nil
local pendingSpecApply = false
local pendingCharacterProfile = nil
local pendingProfileDelete = nil
local pendingProfileReset = nil
local pendingStartupApply = false

local function DeepCopy(value, seen)
    if ns.ProfileSchema and ns.ProfileSchema.DeepCopy then
        return ns.ProfileSchema:DeepCopy(value)
    end
    if type(value) ~= 'table' then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local copy = {}
    seen[value] = copy
    for key, item in pairs(value) do
        copy[DeepCopy(key, seen)] = DeepCopy(item, seen)
    end
    return copy
end

local function ValidName(name)
    if ns.ProfileSchema and ns.ProfileSchema.ValidName then
        return ns.ProfileSchema:ValidName(name)
    end
    if type(name) ~= 'string' then return nil end
    name = name:match('^%s*(.-)%s*$')
    if name == '' or #name > 64 or name:find('[%c]') then return nil end
    return name
end

local function ProfileNameExists(profiles, name, except)
    local lowered = name:lower()
    for existing in pairs(profiles) do
        if existing ~= except and type(existing) == 'string'
            and existing:lower() == lowered then
            return true
        end
    end
    return false
end

local function ProfileSettings(settings)
    local result = {}
    if type(settings) ~= 'table' then return result end
    for key in pairs(PROFILE_SETTING_KEYS) do
        if settings[key] ~= nil then result[key] = DeepCopy(settings[key]) end
    end
    return result
end

local function SanitizeProfileConfiguration(configuration)
    if ns.ProfileSchema and ns.ProfileSchema.Sanitize then
        return ns.ProfileSchema:Sanitize(configuration)
    end
    local result = DeepCopy(type(configuration) == 'table' and configuration or {})
    result.enhancedQoLPlus = nil
    result.inventoryCache = nil
    result.bankCache = nil
    if type(result.whispers) == 'table' then result.whispers.history = nil end
    if type(result.settings) == 'table' then
        for key in pairs(result.settings) do
            if ACCOUNT_SETTINGS_KEYS[key] or key:match('^qol') then
                result.settings[key] = nil
            end
        end
        result.settings.enhancedQoLPlus = nil
    end
    return result
end

local function DefaultConfiguration()
    local modules, scales = {}, {global = 1, modules = {}}
    if ns.ModuleManager and ns.ModuleManager.modules then
        for id, module in pairs(ns.ModuleManager.modules) do
            if module.implemented then
                modules[id] = module.defaultEnabled == true
            end
        end
    end
    if ns.ScaleManager and ns.ScaleManager.moduleIDs then
        for _, id in ipairs(ns.ScaleManager.moduleIDs) do
            scales.modules[id] = 1
        end
    end
    local actionBars = {}
    if ns.ActionBars and ns.ActionBars.GetDefaultBarLayout then
        actionBars.bars = {}
        for index = 1, ns.ActionBars.BAR_COUNT do
            actionBars.bars[index] = ns.ActionBars:GetDefaultBarLayout(index)
        end
        actionBars.stanceBar = ns.ActionBars:GetDefaultStanceLayout()
    end
    local castBars = {}
    if ns.CastBars and ns.CastBars.GetDefaultVisual then
        for _, unit in ipairs({'player', 'target', 'focus'}) do
            castBars[unit] = ns.CastBars:GetDefaultVisual()
        end
    end
    return {
        settings = {
            theme = 'modernarmory',
            accentMode = 'class',
            customColor = {0.85, 0.67, 0.32},
            factionEmblem = true,
            showMinimap = true,
            showGameMenu = true,
        },
        scales = scales,
        modules = modules,
        statBars = {},
        minimapModule = {
            locked = true,
            drawerEnabled = true,
            drawerAutoCollect = true,
            shape = 'Circle',
        },
        layouts = {},
        layoutGrid = {
            show = false, snap = false, centerlines = true, size = 32, opacity = 0.25,
        },
        actionBars = actionBars,
        castBars = castBars,
        utilityBar = ns.UtilityBar and ns.UtilityBar:GetDefaultConfig() or nil,
        questTracker = {
            preferredEngine = 'blizzard',
        },
        priorityMode = 'recommended',
        orders = {},
        showTrueStats = false,
    }
end

local function CopyInventoryProfileData(sourceName, targetName)
    if sourceName == 'Default' then return end
    local inventoryUI = ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
    if type(inventoryUI) ~= 'table' then return end
    for _, field in ipairs(PROFILE_INVENTORY_FIELDS) do
        local profiles = inventoryUI[field]
        if type(profiles) == 'table' and type(profiles[sourceName]) == 'table' then
            profiles[targetName] = DeepCopy(profiles[sourceName])
        end
    end
end

local function InCombat()
    return type(InCombatLockdown) == 'function' and InCombatLockdown()
end

function manager:Initialize()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    local db = ArmoryPrototypeDB
    db.profileSystem = db.profileSystem or {}
    local system = db.profileSystem
    system.schemaVersion = system.schemaVersion or self.schemaVersion
    if type(system.profiles) ~= 'table' then system.profiles = {} end
    if type(system.characters) ~= 'table' then system.characters = {} end
    if type(system.sharedEditPromptDismissed) ~= 'table' then
        system.sharedEditPromptDismissed = {}
    end

    if type(system.profiles.Default) ~= 'table' then
        system.profiles.Default = {
            name = 'Default',
            protected = true,
            settings = DeepCopy(DEFAULT_SETTINGS)
        }
    else
        system.profiles.Default.name = 'Default'
        system.profiles.Default.protected = true
        if type(system.profiles.Default.settings) ~= 'table' then
            system.profiles.Default.settings = DeepCopy(DEFAULT_SETTINGS)
        end
    end
    return system
end

function manager:GetCharacterKey()
    local guid = UnitGUID('player')
    if guid then return guid end
    return (UnitName('player') or 'Unknown') .. '-' ..
        (GetRealmName() or 'Unknown')
end

function manager:GetProfiles()
    return DeepCopy(self:Initialize().profiles)
end

function manager:GetProfile(name)
    return DeepCopy(self:Initialize().profiles[name])
end

function manager:GetProfileSettings(name)
    local profile = self:Initialize().profiles[name]
    return profile and DeepCopy(profile.settings) or nil
end

function manager:CreateProfile(name, sourceName)
    name = ValidName(name)
    if not name then return false, 'Invalid profile name.' end
    local profiles = self:Initialize().profiles
    if ProfileNameExists(profiles, name) then return false, 'Profile already exists.' end
    sourceName = sourceName or 'Default'
    local source = profiles[sourceName]
    if not source then return false, 'Source profile not found.' end
    if sourceName ~= 'Default' and ns.UtilityBar and ns.UtilityBar.GetProfileConfig then
        ns.UtilityBar:GetProfileConfig(sourceName)
    end
    local settings = sourceName == 'Default'
        and DefaultConfiguration()
        or SanitizeProfileConfiguration(source.settings)
    profiles[name] = {
        name = name,
        protected = false,
        settings = DeepCopy(settings)
    }
    CopyInventoryProfileData(sourceName, name)
    return true, name
end

function manager:DuplicateProfile(sourceName, name)
    return self:CreateProfile(name, sourceName)
end

function manager:UpdateProfileSettings(name, settings)
    if name == 'Default' then
        return false, 'Default is read-only. Create a copy to customize.'
    end
    if type(settings) ~= 'table' then
        return false, 'Settings must be a table.'
    end
    local profile = self:Initialize().profiles[name]
    if not profile then return false, 'Profile not found.' end
    if profile.protected then return false, 'Protected profile.' end
    local updated = DeepCopy(settings)
    local existing = type(profile.settings) == 'table' and profile.settings or {}
    if updated.utilityBar == nil and existing.utilityBar ~= nil then
        updated.utilityBar = DeepCopy(existing.utilityBar)
    end
    if existing.enhancedQoLPlus ~= nil then
        updated.enhancedQoLPlus = DeepCopy(existing.enhancedQoLPlus)
    end
    if type(existing.settings) == 'table'
        and existing.settings.enhancedQoLPlus ~= nil then
        updated.settings = type(updated.settings) == 'table' and updated.settings or {}
        updated.settings.enhancedQoLPlus =
            DeepCopy(existing.settings.enhancedQoLPlus)
    end
    profile.settings = updated
    return true
end

function manager:RenameProfile(oldName, newName)
    if oldName == 'Default' then return false, 'Default cannot be renamed.' end
    newName = ValidName(newName)
    if not newName then return false, 'Invalid profile name.' end
    local system = self:Initialize()
    local profiles = system.profiles
    if not profiles[oldName] then return false, 'Profile not found.' end
    if ProfileNameExists(profiles, newName, oldName) then return false, 'Profile already exists.' end
    local profile = profiles[oldName]
    if profile.protected then return false, 'Protected profile.' end
    if ns.UtilityBar and ns.UtilityBar.GetProfileConfig then ns.UtilityBar:GetProfileConfig(oldName) end
    local dismissed = system.sharedEditPromptDismissed
    dismissed[newName] = dismissed[oldName]
    dismissed[oldName] = nil
    profiles[oldName] = nil
    profiles[newName] = profile
    profile.name = newName
    if lastAppliedProfile == oldName then
        lastAppliedProfile = newName
    end
    for _, character in pairs(system.characters) do
        if character.profile == oldName then character.profile = newName end
        for specID, assigned in pairs(character.specProfiles or {}) do
            if assigned == oldName then character.specProfiles[specID] = newName end
        end
    end
    if ns.InventoryCategories and ns.InventoryCategories.RenameProfileLayout then
        ns.InventoryCategories:RenameProfileLayout(oldName, newName)
    end
    if ns.InventoryWindow and ns.InventoryWindow.ApplyLayoutSettings then
        ns.InventoryWindow:ApplyLayoutSettings()
    end
    return true
end

function manager:GetCharacterData()
    local system = self:Initialize()
    local key = self:GetCharacterKey()
    if type(system.characters[key]) ~= 'table' then
        system.characters[key] = {
            profile = 'Default',
            specProfilesEnabled = false,
            specProfiles = {}
        }
    end
    local character = system.characters[key]
    if type(character.specProfiles) ~= 'table' then character.specProfiles = {} end
    if not system.profiles[character.profile] then character.profile = 'Default' end
    return character
end

function manager:SetCharacterProfile(name)
    if not self:Initialize().profiles[name] then return false end
    self:GetCharacterData().profile = name
    if ns.InventoryWindow and ns.InventoryWindow.ApplyLayoutSettings then
        ns.InventoryWindow:ApplyLayoutSettings()
    end
    return true
end

function manager:SetSpecProfilesEnabled(enabled)
    self:GetCharacterData().specProfilesEnabled = enabled == true
    self:SyncSpecializationProfile(true)
    if ns.InventoryWindow and ns.InventoryWindow.ApplyLayoutSettings then
        ns.InventoryWindow:ApplyLayoutSettings()
    end
end

function manager:AssignSpecProfile(specID, name)
    if type(specID) ~= 'number' then return false end
    if name ~= nil and not self:Initialize().profiles[name] then
        return false
    end
    self:GetCharacterData().specProfiles[specID] = name
    if self:GetCharacterData().specProfilesEnabled then
        self:SyncSpecializationProfile(true)
        if ns.InventoryWindow and ns.InventoryWindow.ApplyLayoutSettings then
            ns.InventoryWindow:ApplyLayoutSettings()
        end
    end
    return true
end

function manager:GetActiveProfileName()
    local character = self:GetCharacterData()
    local profiles = self:Initialize().profiles
    if character.specProfilesEnabled then
        local specIndex = GetSpecialization and GetSpecialization()
        if specIndex then
            local specID = GetSpecializationInfo(specIndex)
            local assigned = specID and character.specProfiles[specID]
            if assigned and profiles[assigned] then return assigned end
        end
    end
    if profiles[character.profile] then return character.profile end
    return 'Default'
end

function manager:GetProfileUsage(name)
    local usage = {}
    for key, character in pairs(self:Initialize().characters) do
        if character.profile == name then
            usage[#usage + 1] = {character = key, specialization = nil}
        end
        for specID, assigned in pairs(character.specProfiles or {}) do
            if assigned == name then
                usage[#usage + 1] = {character = key, specialization = specID}
            end
        end
    end
    return usage
end

function manager:IsSharedProfile(name)
    return #self:GetProfileUsage(name) > 1
end

function manager:DeleteProfile(name, confirmed)
    if name == 'Default' then return false, 'Default cannot be deleted.' end
    local system = self:Initialize()
    local profile = system.profiles[name]
    if not profile then return false, 'Profile not found.' end
    if profile.protected then return false, 'Protected profile.' end
    if InCombat() then
        pendingProfileDelete = name
        return false, 'Profile deletion queued until combat ends.'
    end
    local active = self:GetActiveProfileName() == name or lastAppliedProfile == name
    for _, character in pairs(system.characters) do
        if character.profile == name then character.profile = 'Default' end
        for specID, assigned in pairs(character.specProfiles or {}) do
            if assigned == name then character.specProfiles[specID] = 'Default' end
        end
    end
    local inventory = ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
    if type(inventory) == 'table' then
        for _, field in ipairs(PROFILE_INVENTORY_FIELDS) do
            if type(inventory[field]) == 'table' then inventory[field][name] = nil end
        end
    end
    system.sharedEditPromptDismissed[name] = nil
    system.profiles[name] = nil
    if pendingCharacterProfile == name then pendingCharacterProfile = nil end
    if pendingProfileReset == name then pendingProfileReset = nil end
    if active then
        local ok, message = self:ApplyProfile(self:GetActiveProfileName())
        if not ok then return false, message end
    end
    return true
end

-- ============================================================================
-- FULL CONFIGURATION SNAPSHOTS & APPLICATION
-- ============================================================================
local function CaptureWhisperPrefs(whispersDB)
    if type(whispersDB) ~= 'table' then return {} end
    local prefs = DeepCopy(whispersDB)
    prefs.history = nil
    return prefs
end

local function CaptureConfiguration()
    local db = ArmoryPrototypeDB or {}
    local settings = ns.GetSettingsSnapshot and ns.GetSettingsSnapshot() or {}
    return {
        settings = ProfileSettings(settings),
        scales = DeepCopy(db.scales or {}),
        modules = DeepCopy(db.modules or {}),
        statBars = DeepCopy(db.statBars or {}),
        minimapModule = DeepCopy(db.minimapModule or {}),
        layouts = DeepCopy(db.layouts or {}),
        layoutGrid = DeepCopy(db.layoutGrid or {}),
        actionBars = DeepCopy(db.actionBars or {}),
        castBars = DeepCopy(db.castBars or {}),
        utilityBar = ns.UtilityBar and DeepCopy(ns.UtilityBar:GetConfig()) or nil,
        questTracker = DeepCopy(db.questTracker or {}),
        whispers = CaptureWhisperPrefs(db.whispers),
        priorityMode = db.priorityMode or 'recommended',
        orders = DeepCopy(db.orders or {}),
        showTrueStats = db.showTrueStats == true,
    }
end

function manager:CaptureCurrentConfiguration()
    return CaptureConfiguration()
end

function manager:IsSharedEditPromptDismissed(name)
    return self:Initialize().sharedEditPromptDismissed[name] == true
end
function manager:SetSharedEditPromptDismissed(name, dismissed)
    if name == 'Default' or not self:Initialize().profiles[name] then return false end
    self:Initialize().sharedEditPromptDismissed[name] = dismissed == true or nil
    return true
end

local function CopyLayoutFields(target, source, keys)
    if type(source) ~= 'table' then return end
    for _, key in ipairs(keys) do
        target[key] = DeepCopy(source[key])
    end
end

local function CaptureLayoutConfiguration(existing)
    local result = DeepCopy(type(existing) == 'table' and existing or {})
    local db = ArmoryPrototypeDB or {}
    result.modules = DeepCopy(db.modules or {})
    result.scales = DeepCopy(db.scales or {})
    result.layouts = DeepCopy(db.layouts or {})
    result.layoutGrid = DeepCopy(db.layoutGrid or {})
    if type(db.minimapModule) == 'table' then
        if type(result.minimapModule) ~= 'table' then result.minimapModule = {} end
        CopyLayoutFields(result.minimapModule, db.minimapModule, {'x', 'y', 'customPosition', 'shape', 'followTheme'})
    end
    if type(db.actionBars) == 'table' then
        if type(result.actionBars) ~= 'table' then result.actionBars = {} end
        local source = db.actionBars
        local target = result.actionBars
        if type(source.bars) == 'table' then
            if type(target.bars) ~= 'table' then target.bars = {} end
            for index, bar in pairs(source.bars) do
                if type(bar) == 'table' then
                    if type(target.bars[index]) ~= 'table' then target.bars[index] = {} end
                    CopyLayoutFields(target.bars[index], bar, {'enabled', 'buttons', 'perRow', 'spacing', 'scale'})
                end
            end
        elseif type(target.bars) == 'table' then
            if type(target.bars[1]) ~= 'table' then target.bars[1] = {} end
            CopyLayoutFields(target.bars[1], source, {'enabled', 'buttons', 'perRow', 'spacing', 'scale'})
        else
            CopyLayoutFields(target, source, {'enabled', 'buttons', 'perRow', 'spacing', 'scale'})
        end
        if type(source.stanceBar) == 'table' then
            if type(target.stanceBar) ~= 'table' then target.stanceBar = {} end
            CopyLayoutFields(target.stanceBar, source.stanceBar, {'enabled', 'perRow', 'spacing', 'scale'})
        end
    end
    if type(db.castBars) == 'table' then
        if type(result.castBars) ~= 'table' then result.castBars = {} end
        for _, unit in ipairs({'player', 'target', 'focus'}) do
            if type(db.castBars[unit]) == 'table' then
                if type(result.castBars[unit]) ~= 'table' then result.castBars[unit] = {} end
                CopyLayoutFields(result.castBars[unit], db.castBars[unit],
                    {'width', 'height', 'scale', 'texture', 'colorMode', 'shape', 'customColor'})
            end
        end
    end
    return result
end

function manager:SaveCurrentToProfile(name)
    if name == 'Default' then
        return false, 'Default is read-only. Create a copy to customize.'
    end

    local profile = self:Initialize().profiles[name]
    if not profile or profile.protected then return false, 'Profile not editable.' end
    local configuration = CaptureLayoutConfiguration(profile.settings)
    return self:UpdateProfileSettings(name, configuration)
end

function manager:SaveModulePreferences(name, preferences)
    if name == 'Default' then return false, 'Default is read-only.' end
    local profile = self:Initialize().profiles[name]
    if not profile or profile.protected then return false, 'Profile not editable.' end
    if type(preferences) ~= 'table' then return false, 'Invalid module preferences.' end
    if type(profile.settings) ~= 'table' then return false, 'Invalid profile settings.' end
    local saved = profile.settings.modules
    if saved ~= nil and type(saved) ~= 'table' then return false, 'Invalid saved module preferences.' end
    if not saved then saved = {}; profile.settings.modules = saved end
    if ns.ModuleManager then
        for id, module in pairs(ns.ModuleManager.modules) do
            if module.implemented and type(preferences[id]) == 'boolean' then saved[id] = preferences[id] end
        end
    end
    return true
end

local function CopyInto(target, source)
    if type(source) ~= 'table' then return end
    for key, value in pairs(source) do
        target[key] = DeepCopy(value)
    end
end

local function ApplySavedLayouts()
    if not ns.LayoutManager or not ns.LayoutManager.frames then return end
    local saved = ArmoryPrototypeDB and ArmoryPrototypeDB.layouts or {}
    if ns.LayoutManager.ApplySavedPositions then
        ns.LayoutManager:ApplySavedPositions(saved)
        return
    end
end

local function ApplyActionBarLayout(saved)
    if type(saved) ~= 'table' or not ns.ActionBars then return end
    local bars = ns.ActionBars
    local function applyOptions(target, source, keys)
        if type(target) ~= 'table' or type(source) ~= 'table' then return end
        for _, key in ipairs(keys) do
            if source[key] ~= nil then target[key] = DeepCopy(source[key]) end
        end
    end
    local barKeys = {'enabled', 'buttons', 'perRow', 'spacing', 'scale'}
    if type(saved.bars) == 'table' then
        for index = 1, bars.BAR_COUNT do
            if type(saved.bars[index]) == 'table' then
                applyOptions(bars:GetBarConfig(index), saved.bars[index], barKeys)
            end
        end
    elseif saved.buttons ~= nil or saved.perRow ~= nil
        or saved.spacing ~= nil or saved.scale ~= nil then
        applyOptions(bars:GetBarConfig(1), saved, barKeys)
    end
    if type(saved.stanceBar) == 'table' then
        applyOptions(bars:GetStanceConfig(), saved.stanceBar, {'enabled', 'perRow', 'spacing', 'scale'})
    end
end

local function ApplyCastBarLayout(saved)
    if type(saved) ~= 'table' then return end
    local db = ArmoryPrototypeDB
    if type(db.castBars) ~= 'table' then db.castBars = {} end
    for _, unit in ipairs({'player', 'target', 'focus'}) do
        if type(saved[unit]) == 'table' then
            if type(db.castBars[unit]) ~= 'table' then db.castBars[unit] = {} end
            for _, key in ipairs({'width', 'height', 'scale', 'texture', 'colorMode', 'shape', 'customColor'}) do
                if saved[unit][key] ~= nil then
                    db.castBars[unit][key] = DeepCopy(saved[unit][key])
                end
            end
        end
    end
end

function manager:ApplyProfile(name)
    if InCombat() then
        pendingSpecApply = true
        return false, 'Cannot apply profile during combat.'
    end
    local profile = self:Initialize().profiles[name]
    if not profile then return false, 'Profile not found.' end
    local cfg = profile.settings
    local db = ArmoryPrototypeDB or {}
    ArmoryPrototypeDB = db

    local defaults = name == 'Default' and DefaultConfiguration() or nil
    if name == 'Default' then
        if ns.ScaleManager and ns.ScaleManager.ResetAllToDefaults then
            ns.ScaleManager:ResetAllToDefaults()
        end
        db.layouts = {}
        db.windowPos = nil
        db.bankWindowPos = nil
        if type(db.minimapModule) == 'table' then
            db.minimapModule.x, db.minimapModule.y, db.minimapModule.customPosition = nil, nil, false
            db.minimapModule.shape, db.minimapModule.followTheme = 'Circle', nil
        end
        if ns.MinimapModule and ns.MinimapModule.ResetPosition then
            ns.MinimapModule:ResetPosition()
        end
        ApplyActionBarLayout(defaults.actionBars)
        ApplyCastBarLayout(defaults.castBars)
    else
        if type(cfg) ~= 'table' then return false, 'Invalid profile settings.' end
        if ns.ScaleManager and ns.ScaleManager.ResetAllToDefaults then
            ns.ScaleManager:ResetAllToDefaults()
        end
        local function ReplaceTable(key, source)
            if type(db[key]) ~= 'table' then db[key] = {} end
            for existing in pairs(db[key]) do db[key][existing] = nil end
            CopyInto(db[key], source)
        end
        ReplaceTable('scales', cfg.scales)
        if type(cfg.minimapModule) == 'table' then
            if type(db.minimapModule) ~= 'table' then db.minimapModule = {} end
            CopyLayoutFields(db.minimapModule, cfg.minimapModule, {'x', 'y', 'customPosition'})
            if cfg.minimapModule.shape == 'Circle' or cfg.minimapModule.shape == 'Square' then
                db.minimapModule.shape = cfg.minimapModule.shape
            end
            if type(cfg.minimapModule.followTheme) == 'boolean' then
                db.minimapModule.followTheme = cfg.minimapModule.followTheme
            end
        end
        if type(cfg.layouts) == 'table' then ReplaceTable('layouts', cfg.layouts) end
        ReplaceTable('layoutGrid', cfg.layoutGrid)
        ApplyActionBarLayout(cfg.actionBars)
        ApplyCastBarLayout(cfg.castBars)
    end

    if ns.ModuleManager and ns.ModuleManager.ApplyProfilePreferences then
        local modules = defaults and defaults.modules or cfg.modules
        if not defaults and (modules == nil or type(modules) == 'table') then
            if not modules then modules = {}; cfg.modules = modules end
            local current = ns.ModuleManager:Initialize().modules
            for id, module in pairs(ns.ModuleManager.modules) do
                if module.implemented and modules[id] == nil then
                    modules[id] = current[id] == true
                end
            end
        elseif not defaults and type(modules) ~= 'table' then
            print(('Armory Profiles: Invalid module preferences for "%s"; current preferences were retained.'):format(name))
            modules = nil
        end
        ns.ModuleManager:ApplyProfilePreferences(modules)
    end
    lastAppliedProfile = name
    ApplySavedLayouts()
    if ns.MinimapModule and ns.MinimapModule.RefreshProfile then ns.MinimapModule:RefreshProfile() end
    if ns.ScaleManager then
        ns.ScaleManager:DiscardPreview()
        ns.ScaleManager:RefreshFrames(false)
    end
    if ns.ActionBars and ns.ActionBars.Refresh then ns.ActionBars:Refresh() end
    if ns.CastBars then
        if ns.CastBars.Initialize then ns.CastBars:Initialize() end
        if ns.CastBars.SyncBlizzardOwnership then ns.CastBars:SyncBlizzardOwnership('profile-apply') end
        if ns.CastBars.RefreshAll then ns.CastBars:RefreshAll() end
    end
    if self:GetActiveProfileName() == name and ns.UtilityBar then
        if ns.UtilityBar.OnProfileChanged then ns.UtilityBar:OnProfileChanged()
        else
            ns.UtilityBar:Discover()
            ns.UtilityBar:Refresh()
        end
    end
    if self:GetActiveProfileName() == name
        and ns.InventoryWindow and ns.InventoryWindow.ApplyLayoutSettings then
        ns.InventoryWindow:ApplyLayoutSettings()
    end
    if ns.ModuleManager and ns.ModuleManager.NeedsReload and ns.ModuleManager:NeedsReload() then
        print('Armory Profiles: Some module preferences require a manual UI reload to take effect.')
    end
    return true
end

function manager:SelectAndApplyCharacterProfile(name)
    if not self:Initialize().profiles[name] then return false, 'Profile not found.' end
    if InCombat() then
        pendingCharacterProfile = name
        return false, 'Profile change queued until combat ends.'
    end
    local character = self:GetCharacterData()
    local oldName = character.profile
    self:SetCharacterProfile(name)
    local activeName = self:GetActiveProfileName()
    if activeName ~= name then
        return true, 'Character assignment saved; the specialization profile remains active.'
    end
    local ok, message = self:ApplyProfile(activeName)
    if not ok then
        self:SetCharacterProfile(oldName)
        return false, message
    end
    return true
end

function manager:SelectAndApplyProfile(name)
    if not self:Initialize().profiles[name] then return false, 'Profile not found.' end
    local character = self:GetCharacterData()
    local specIndex = character.specProfilesEnabled and GetSpecialization and GetSpecialization()
    local specID = specIndex and GetSpecializationInfo(specIndex)
    if not specID then return self:SelectAndApplyCharacterProfile(name) end
    if InCombat() then
        pendingSpecApply = true
        character.specProfiles[specID] = name
        return false, 'Specialization profile change queued until combat ends.'
    end
    local previous = character.specProfiles[specID]
    character.specProfiles[specID] = name
    local ok, message = self:ApplyProfile(name)
    if not ok then
        character.specProfiles[specID] = previous
        return false, message
    end
    return true
end

function manager:ResetProfile(name, confirmed)
    if name == 'Default' then return false, 'Default is read-only.' end
    local profile = self:Initialize().profiles[name]
    if not profile or profile.protected then return false, 'Profile not editable.' end
    if not confirmed then return false, 'Reset Profile requires confirmation.' end
    if InCombat() then
        pendingProfileReset = name
        return false, 'Profile reset queued until combat ends.'
    end
    if type(profile.settings) ~= 'table' then return false, 'Invalid profile settings.' end
    local defaults = DefaultConfiguration()
    local cfg = profile.settings
    if type(cfg.modules) ~= 'table' then cfg.modules = {} end
    for id, value in pairs(defaults.modules) do cfg.modules[id] = value end
    if type(cfg.scales) ~= 'table' then cfg.scales = {} end
    cfg.scales.global = defaults.scales.global
    if type(cfg.scales.modules) ~= 'table' then cfg.scales.modules = {} end
    for id, value in pairs(defaults.scales.modules) do cfg.scales.modules[id] = value end
    cfg.layouts = {}
    if type(cfg.layoutGrid) ~= 'table' then cfg.layoutGrid = {} end
    for key, value in pairs(defaults.layoutGrid) do cfg.layoutGrid[key] = value end
    if type(cfg.actionBars) ~= 'table' then cfg.actionBars = {} end
    if type(defaults.actionBars.bars) == 'table' then
        if type(cfg.actionBars.bars) ~= 'table' then cfg.actionBars.bars = {} end
        for index, bar in pairs(defaults.actionBars.bars) do
            if type(cfg.actionBars.bars[index]) ~= 'table' then cfg.actionBars.bars[index] = {} end
            if index == 1 and cfg.actionBars.bars[index].enabled == nil
                and type(cfg.actionBars.enabled) == 'boolean' then
                cfg.actionBars.bars[index].enabled = cfg.actionBars.enabled
            end
            for key, value in pairs(bar) do cfg.actionBars.bars[index][key] = value end
        end
    end
    if type(defaults.actionBars.stanceBar) == 'table' then
        if type(cfg.actionBars.stanceBar) ~= 'table' then cfg.actionBars.stanceBar = {} end
        for key, value in pairs(defaults.actionBars.stanceBar) do cfg.actionBars.stanceBar[key] = value end
    end
    if type(cfg.castBars) ~= 'table' then cfg.castBars = {} end
    for unit, settings in pairs(defaults.castBars) do
        if type(cfg.castBars[unit]) ~= 'table' then cfg.castBars[unit] = {} end
        for key, value in pairs(settings) do cfg.castBars[unit][key] = value end
        cfg.castBars[unit].customColor = nil
    end
    local inventory = ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
    if type(inventory) == 'table' then
        for _, field in ipairs({'profilePositions', 'profileLayouts', 'characterBankLayouts', 'warbandBankLayouts'}) do
            if type(inventory[field]) == 'table' then inventory[field][name] = nil end
        end
    end
    if ns.UtilityBar and ns.UtilityBar.GetDefaultConfig then
        cfg.utilityBar = ns.UtilityBar:GetDefaultConfig()
    end
    if self:GetActiveProfileName() == name then return self:ApplyProfile(name) end
    return true
end

-- Automatically applies the active specialization's assigned profile
function manager:SyncSpecializationProfile(announce)
    if InCombat() then
        pendingSpecApply = true
        return false
    end
    local target = self:GetActiveProfileName()
    if not target or target == lastAppliedProfile then return false end
    local ok = self:ApplyProfile(target)
    if ok and announce then
        print(('Armory Profiles: Switched to "%s" for current specialization.'):format(target))
    end
    return ok
end

local function PreserveLegacyDefaultLayout(system)
    local layouts = ArmoryPrototypeDB.layouts
    if type(layouts) ~= 'table' or not next(layouts) then return true end
    if system.legacyDefaultLayoutBackups == nil then
        system.legacyDefaultLayoutBackups = {}
    end
    if type(system.legacyDefaultLayoutBackups) ~= 'table' then
        print('Armory Profiles: Could not back up the legacy Default layout; the saved layout was retained.')
        return false
    end
    local backups = system.legacyDefaultLayoutBackups
    local index = 1
    while backups[index] ~= nil do index = index + 1 end
    backups[index] = DeepCopy(layouts)
    ArmoryPrototypeDB.layouts = {}
    return true
end

local specEvents = CreateFrame('Frame')
specEvents:RegisterEvent('PLAYER_LOGIN')
specEvents:RegisterEvent('PLAYER_ENTERING_WORLD')
specEvents:RegisterEvent('PLAYER_SPECIALIZATION_CHANGED')
specEvents:RegisterEvent('PLAYER_REGEN_ENABLED')
specEvents:SetScript('OnEvent', function(_, event, unit)
    if event == 'PLAYER_LOGIN' or event == 'PLAYER_ENTERING_WORLD' then
        local system = manager:Initialize()
        if not lastAppliedProfile and manager:GetActiveProfileName() == 'Default'
            and not PreserveLegacyDefaultLayout(system) then
            if ns.LayoutManager and ns.LayoutManager.ApplySavedPositions then
                ns.LayoutManager:ApplySavedPositions({})
            end
            lastAppliedProfile = 'Default'
            return
        end
        if not lastAppliedProfile then
            local name = manager:GetActiveProfileName()
            local profile = system.profiles[name]
            local cfg = profile and profile.settings
            if InCombat() then
                pendingStartupApply = true
                if name == 'Default' and ns.LayoutManager and ns.LayoutManager.ApplySavedPositions then
                    ns.LayoutManager:ApplySavedPositions({})
                elseif type(cfg) == 'table' and type(cfg.layouts) == 'table' then
                    ArmoryPrototypeDB.layouts = DeepCopy(cfg.layouts)
                    ApplySavedLayouts()
                end
            else
                local ok, message = manager:ApplyProfile(name)
                if not ok then
                    print(('Armory Profiles: Could not apply "%s": %s'):format(name, message or 'Unknown error.'))
                end
            end
        elseif event == 'PLAYER_ENTERING_WORLD' and manager:GetCharacterData().specProfilesEnabled then
            manager:SyncSpecializationProfile(false)
        end
    elseif event == 'PLAYER_SPECIALIZATION_CHANGED' then
        if unit == nil or unit == 'player' then
            manager:SyncSpecializationProfile(true)
        end
    elseif event == 'PLAYER_REGEN_ENABLED' then
        if pendingStartupApply then
            pendingStartupApply = false
            local name = manager:GetActiveProfileName()
            local ok, message = manager:ApplyProfile(name)
            if not ok then
                print(('Armory Profiles: Could not apply "%s": %s'):format(name, message or 'Unknown error.'))
            end
        end
        if pendingCharacterProfile then
            local name = pendingCharacterProfile
            pendingCharacterProfile = nil
            local ok, message = manager:SelectAndApplyCharacterProfile(name)
            if not ok then
                print(('Armory Profiles: Could not apply "%s": %s'):format(name, message or 'Unknown error.'))
            end
        end
        if pendingSpecApply then
            pendingSpecApply = false
            manager:SyncSpecializationProfile(true)
        end
        if pendingProfileDelete then
            local name = pendingProfileDelete
            pendingProfileDelete = nil
            local ok, message = manager:DeleteProfile(name)
            if not ok then print(('Armory Profiles: Could not delete "%s": %s'):format(name, message or 'Unknown error.')) end
        end
        if pendingProfileReset then
            local name = pendingProfileReset
            pendingProfileReset = nil
            local ok, message = manager:ResetProfile(name, true)
            if not ok then print(('Armory Profiles: Could not reset "%s": %s'):format(name, message or 'Unknown error.')) end
        end
    end
end)
