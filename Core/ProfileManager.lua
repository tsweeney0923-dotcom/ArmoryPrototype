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
    if name == '' or #name > 64 then return nil end
    return name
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
    system.profiles = system.profiles or {}
    system.characters = system.characters or {}
      system.sharedEditPromptDismissed = system.sharedEditPromptDismissed or {}

    if not system.profiles.Default then
        system.profiles.Default = {
            name = 'Default',
            protected = true,
            settings = DeepCopy(DEFAULT_SETTINGS)
        }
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
    if profiles[name] then return false, 'Profile already exists.' end
    local source = profiles[sourceName or 'Default']
    if not source then return false, 'Source profile not found.' end
    profiles[name] = {
        name = name,
        protected = false,
        settings = DeepCopy(source.settings)
    }
    return true, name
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
    profile.settings = DeepCopy(settings)
    return true
end

function manager:RenameProfile(oldName, newName)
    if oldName == 'Default' then return false, 'Default cannot be renamed.' end
    newName = ValidName(newName)
    if not newName then return false, 'Invalid profile name.' end
    local system = self:Initialize()
    local profiles = system.profiles
    if not profiles[oldName] then return false, 'Profile not found.' end
    if profiles[newName] then return false, 'Profile already exists.' end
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
    if not system.characters[key] then
        system.characters[key] = {
            profile = 'Default',
            specProfilesEnabled = false,
            specProfiles = {}
        }
    end
    return system.characters[key]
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
    return {
        settings = ns.GetSettingsSnapshot and ns.GetSettingsSnapshot() or {},
        scales = DeepCopy(db.scales or {}),
        modules = DeepCopy(db.modules or {}),
        statBars = DeepCopy(db.statBars or {}),
        minimapModule = DeepCopy(db.minimapModule or {}),
        layouts = DeepCopy(db.layouts or {}),
        layoutGrid = DeepCopy(db.layoutGrid or {}),
        actionBars = DeepCopy(db.actionBars or {}),
        castBars = DeepCopy(db.castBars or {}),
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
    local existingSettings = profile.settings
    if type(existingSettings) == 'table'
        and type(existingSettings.enhancedQoLPlus) == 'table' then
        configuration.enhancedQoLPlus = DeepCopy(existingSettings.enhancedQoLPlus)
    end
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
    for id, f in pairs(ns.LayoutManager.frames) do
        if f then
            local pos = saved[id]
            f:ClearAllPoints()
            if pos and pos[4] and pos[5] then
                f:SetPoint('CENTER', UIParent, 'CENTER', pos[4], pos[5])
            else
                f:SetPoint('CENTER', UIParent, 'CENTER', 0, 0)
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

    if name == 'Default' then
        if ns.ScaleManager and ns.ScaleManager.ResetAllToDefaults then
            ns.ScaleManager:ResetAllToDefaults()
        end
        if ns.ModuleManager and ns.ModuleManager.ResetDefaults then
            ns.ModuleManager:ResetDefaults()
        end
        db.layouts = {}
        db.statBars = nil
        db.priorityMode = 'recommended'
        db.showTrueStats = false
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
    else
        if type(cfg) ~= 'table' then return false, 'Invalid profile settings.' end
        if type(cfg.settings) == 'table' and ns.ApplySettingsSnapshot then
            ns.ApplySettingsSnapshot(cfg.settings)
        end
        db.scales = db.scales or {}
        db.modules = db.modules or {}
        db.statBars = db.statBars or {}
        db.minimapModule = db.minimapModule or {}
        db.layouts = {}
        db.layoutGrid = db.layoutGrid or {}
        db.actionBars = db.actionBars or {}
        db.castBars = db.castBars or {}
        db.orders = db.orders or {}

        CopyInto(db.scales, cfg.scales)
        CopyInto(db.modules, cfg.modules)
        CopyInto(db.statBars, cfg.statBars)
        CopyInto(db.minimapModule, cfg.minimapModule)
        CopyInto(db.layouts, cfg.layouts)
        CopyInto(db.layoutGrid, cfg.layoutGrid)
        CopyInto(db.actionBars, cfg.actionBars)
        if type(cfg.castBars) == "table" then db.castBars = DeepCopy(cfg.castBars) end
        CopyInto(db.orders, cfg.orders)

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
