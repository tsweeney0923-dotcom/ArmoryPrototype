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

local function DeepCopy(value, seen)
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
        actionBars = {},
        castBars = {},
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
    if #self:GetProfileUsage(name) > 0 and not confirmed then
        return false, 'Profile is assigned. Confirmation required.'
    end
    for _, character in pairs(system.characters) do
        if character.profile == name then character.profile = 'Default' end
        for specID, assigned in pairs(character.specProfiles or {}) do
            if assigned == name then character.specProfiles[specID] = nil end
        end
    end
      system.sharedEditPromptDismissed[name] = nil
    system.profiles[name] = nil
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
function manager:SaveCurrentToProfile(name, confirmedShared)
    if name == 'Default' then
        return false, 'Default is read-only. Create a copy to customize.'
    end
    local profile = self:Initialize().profiles[name]
    if not profile or profile.protected then return false, 'Profile not editable.' end
    if self:IsSharedProfile(name) and not confirmedShared then
        return false, 'Shared profile: confirm changes or create an independent copy.'
    end
    local configuration = CaptureConfiguration()
    return self:UpdateProfileSettings(name, configuration)
end

local function CopyInto(target, source)
    if type(source) ~= 'table' then return end
    for key, value in pairs(source) do
        target[key] = DeepCopy(value)
    end
end

local function ApplySavedLayouts()
    if not ns.LayoutManager or not ns.LayoutManager.frames then return end
    if InCombat() then return end
    local saved = ArmoryPrototypeDB and ArmoryPrototypeDB.layouts or {}
    if ns.LayoutManager.ApplySavedPositions then
        ns.LayoutManager:ApplySavedPositions(saved)
        return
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

    if name == 'Default' then
        local defaults = DefaultConfiguration()
        if ns.ScaleManager and ns.ScaleManager.ResetAllToDefaults then
            ns.ScaleManager:ResetAllToDefaults()
        end
        if ns.ModuleManager and ns.ModuleManager.ResetDefaults then
            ns.ModuleManager:ResetDefaults()
        end
        db.layouts = defaults.layouts
        db.statBars = defaults.statBars
        db.layoutGrid = defaults.layoutGrid
        db.actionBars = defaults.actionBars
        db.castBars = defaults.castBars
        db.orders = defaults.orders
        db.priorityMode = defaults.priorityMode
        db.showTrueStats = defaults.showTrueStats
        db.windowPos = nil
        db.bankWindowPos = nil
        db.questTracker = type(db.questTracker) == 'table' and db.questTracker or {}
        db.questTracker.preferredEngine = 'blizzard'
        db.questTracker.failedEngine = nil
        db.questTracker.failureReason = nil
        db.questTracker.recoveryPending = nil
        db.questTracker.retryPending = nil
        db.minimapModule = defaults.minimapModule
        if ns.ApplySettingsSnapshot then
            ns.ApplySettingsSnapshot({
                theme = 'modernarmory',
                accentMode = 'class',
                customColor = {0.85, 0.67, 0.32},
                factionEmblem = true,
                showMinimap = true,
                showGameMenu = true,
            })
        end
        if ns.MinimapModule and ns.MinimapModule.ResetPosition then
            ns.MinimapModule:ResetPosition()
        end
    else
        if type(cfg) ~= 'table' then return false, 'Invalid profile settings.' end
        if type(cfg.settings) == 'table' and ns.ApplySettingsSnapshot then
            ns.ApplySettingsSnapshot(ProfileSettings(cfg.settings))
        end
        if ns.ScaleManager and ns.ScaleManager.ResetAllToDefaults then
            ns.ScaleManager:ResetAllToDefaults()
        end
        local function ReplaceTable(key, source)
            if type(db[key]) ~= 'table' then db[key] = {} end
            for existing in pairs(db[key]) do db[key][existing] = nil end
            CopyInto(db[key], source)
        end
        ReplaceTable('scales', cfg.scales)
        ReplaceTable('modules', cfg.modules)
        if ns.ModuleManager and ns.ModuleManager.modules then
            for id, module in pairs(ns.ModuleManager.modules) do
                if module.implemented and db.modules[id] == nil then
                    db.modules[id] = module.defaultEnabled == true
                end
            end
        end
        ReplaceTable('statBars', cfg.statBars)
        ReplaceTable('minimapModule', cfg.minimapModule)
        ReplaceTable('layouts', cfg.layouts)
        ReplaceTable('layoutGrid', cfg.layoutGrid)
        ReplaceTable('actionBars', cfg.actionBars)
        db.questTracker = type(db.questTracker) == 'table' and db.questTracker or {}
        if type(cfg.questTracker) == 'table' then
            CopyInto(db.questTracker, cfg.questTracker)
        else
            db.questTracker.preferredEngine = 'blizzard'
            db.questTracker.failedEngine = nil
            db.questTracker.failureReason = nil
            db.questTracker.recoveryPending = nil
            db.questTracker.retryPending = nil
        end
        if type(cfg.castBars) == "table" then db.castBars = DeepCopy(cfg.castBars) end
        ReplaceTable('orders', cfg.orders)

        if type(cfg.whispers) == 'table' then
            local preservedHistory = db.whispers and db.whispers.history or {}
            db.whispers = DeepCopy(cfg.whispers)
            db.whispers.history = preservedHistory
        end
        if cfg.priorityMode ~= nil then db.priorityMode = cfg.priorityMode end
        if cfg.showTrueStats ~= nil then db.showTrueStats = cfg.showTrueStats == true end
    end

    lastAppliedProfile = name
    ApplySavedLayouts()
    if name == 'Default' and ns.MinimapModule and ns.MinimapModule.ResetPosition then
        ns.MinimapModule:ResetPosition()
    end

    if ns.ScaleManager then
        ns.ScaleManager:DiscardPreview()
        ns.ScaleManager:RefreshFrames(false)
    end
    if ns.ThemeManager then
        ns.ThemeManager:DiscardPreview()
        ns.ThemeManager:Refresh()
    end
    if ns.MinimapModule then ns.MinimapModule:RefreshAppearance() end
    if ns.ButtonDrawer then ns.ButtonDrawer:Refresh() end
    if ns.ActionBars and ns.ActionBars.Refresh then ns.ActionBars:Refresh() end
    if ns.CastBars then
        if ns.CastBars.Initialize then ns.CastBars:Initialize() end
        if ns.CastBars.SyncBlizzardOwnership then ns.CastBars:SyncBlizzardOwnership() end
        if ns.CastBars.RefreshAll then ns.CastBars:RefreshAll() end
    end
    if ns.QuestTrackerController then
        ns.QuestTrackerController:Initialize()
    end
    if ns.WhisperWindow and ns.WhisperWindow.RefreshAll then ns.WhisperWindow:RefreshAll() end
    if ns.UpdateMinimapButtonVisibility then ns.UpdateMinimapButtonVisibility() end
    if ns.panel and ns.panel:IsShown() and ns.Refresh then ns.Refresh() end
    if self:GetActiveProfileName() == name
        and ns.InventoryWindow and ns.InventoryWindow.ApplyLayoutSettings then
        ns.InventoryWindow:ApplyLayoutSettings()
    end
    return true
end

function manager:SelectAndApplyCharacterProfile(name)
    if not self:Initialize().profiles[name] then return false, 'Profile not found.' end
    local ok, message = self:ApplyProfile(name)
    if not ok then return false, message end
    self:SetCharacterProfile(name)
    return true
end

-- Automatically applies the active specialization's assigned profile
function manager:SyncSpecializationProfile(announce)
    local character = self:GetCharacterData()
    if not character.specProfilesEnabled then return false end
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

local specEvents = CreateFrame('Frame')
specEvents:RegisterEvent('PLAYER_ENTERING_WORLD')
specEvents:RegisterEvent('PLAYER_SPECIALIZATION_CHANGED')
specEvents:RegisterEvent('PLAYER_REGEN_ENABLED')
specEvents:SetScript('OnEvent', function(_, event, unit)
    if event == 'PLAYER_ENTERING_WORLD' then
        manager:Initialize()
        if manager:GetCharacterData().specProfilesEnabled then
            manager:SyncSpecializationProfile(false)
        else
            lastAppliedProfile = manager:GetActiveProfileName()
        end
    elseif event == 'PLAYER_SPECIALIZATION_CHANGED' then
        if unit == nil or unit == 'player' then
            manager:SyncSpecializationProfile(true)
        end
    elseif event == 'PLAYER_REGEN_ENABLED' and pendingSpecApply then
        pendingSpecApply = false
        manager:SyncSpecializationProfile(true)
    end
end)
