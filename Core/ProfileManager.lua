-- ============================================================================
-- ARMORY PROTOTYPE: PROFILE MANAGER (FOUNDATION)
-- Account-wide user-created profiles and per-character/spec assignments.
-- Only Default is created automatically. Default is read-only and protected.
-- Stage 1 stores data and assignments; it does not apply UI layouts yet.
-- ============================================================================

local addonName, ns = ...
ns.ProfileManager = ns.ProfileManager or {}
local manager = ns.ProfileManager
manager.schemaVersion = 1

-- The built-in recovery baseline. Do not write to this table at runtime.
-- Actual module defaults will be expanded as those systems are integrated.
local DEFAULT_SETTINGS = {}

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

function manager:Initialize()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    local db = ArmoryPrototypeDB
    db.profileSystem = db.profileSystem or {}
    local system = db.profileSystem
    system.schemaVersion = system.schemaVersion or self.schemaVersion
    system.profiles = system.profiles or {}
    system.characters = system.characters or {}

    -- ============================================================
-- DEFAULT PROFILE INITIALIZATION
--
-- Create the protected Default profile only when missing.
-- Avoid unnecessary allocations during repeated initialization.
--
-- Default remains read-only through Profile Manager APIs.
-- ============================================================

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

-- Read APIs return copies, preventing callers from modifying saved profiles.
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
        name = name, protected = false,
        settings = DeepCopy(source.settings)
    }
    return true, name
end

-- Only user-created profiles may be edited. Replace their settings atomically.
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
    profiles[oldName] = nil
    profiles[newName] = profile
    profile.name = newName
    for _, character in pairs(system.characters) do
        if character.profile == oldName then character.profile = newName end
        for specID, assigned in pairs(character.specProfiles or {}) do
            if assigned == oldName then character.specProfiles[specID] = newName end
        end
    end
    return true
end

function manager:GetCharacterData()
    local system = self:Initialize()
    local key = self:GetCharacterKey()
    if not system.characters[key] then
        system.characters[key] = {
            profile = 'Default', specProfilesEnabled = false,
            specProfiles = {}
        }
    end
    return system.characters[key]
end

function manager:SetCharacterProfile(name)
    if not self:Initialize().profiles[name] then return false end
    self:GetCharacterData().profile = name
    return true
end

function manager:SetSpecProfilesEnabled(enabled)
    self:GetCharacterData().specProfilesEnabled = enabled == true
end

-- nil means 'Use Character Profile'.
function manager:AssignSpecProfile(specID, name)
    if type(specID) ~= 'number' then return false end
    if name ~= nil and not self:Initialize().profiles[name] then
        return false
    end
    self:GetCharacterData().specProfiles[specID] = name
    return true
end

function manager:GetActiveProfileName()
    local character = self:GetCharacterData()
    local profiles = self:Initialize().profiles
    if character.specProfilesEnabled then
        local specIndex = GetSpecialization()
        if specIndex then
            local specID = GetSpecializationInfo(specIndex)
            local assigned = character.specProfiles[specID]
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
    system.profiles[name] = nil
    return true
end
