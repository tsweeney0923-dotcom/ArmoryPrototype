local _, ns = ...

local controller = {}
ns.QuestTrackerController = controller

local CUSTOM_ENGINE_BLOCKER =
    'Armory Custom is disabled: safe suppression and restoration of the Blizzard Edit Mode-owned tracker are not verified.'

local function inCombat()
    return type(InCombatLockdown) == 'function' and InCombatLockdown()
end

local function savedSettings()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    if type(ArmoryPrototypeDB.questTracker) ~= 'table' then
        ArmoryPrototypeDB.questTracker = {}
    end

    local settings = ArmoryPrototypeDB.questTracker
    if settings.preferredEngine ~= 'blizzard' and settings.preferredEngine ~= 'armory' then
        settings.preferredEngine = 'blizzard'
    end
    if type(settings.recoveryPending) ~= 'boolean' then
        settings.recoveryPending = nil
    end
    if type(settings.retryPending) ~= 'boolean' then
        settings.retryPending = nil
    end
    if settings.failedEngine ~= 'armory' then
        settings.failedEngine = nil
        settings.failureReason = nil
    elseif type(settings.failureReason) ~= 'string' then
        settings.failureReason = CUSTOM_ENGINE_BLOCKER
    end
    return settings
end

function controller:GetStatus()
    self:Initialize()
    return {
        preferredEngine = self.PreferredEngine,
        effectiveEngine = self.EffectiveEngine,
        engineHealth = self.EngineHealth,
        recoveryPending = self.RecoveryPending,
        failureReason = self.FailureReason,
    }
end

function controller:ApplyPreferredEngine(forceRetry)
    local settings = savedSettings()
    self.PreferredEngine = settings.preferredEngine
    self.EffectiveEngine = self.EffectiveEngine or 'blizzard'

    if inCombat() then
        settings.recoveryPending = true
        self.RecoveryPending = true
        return false, 'Tracker engine changes are deferred until combat ends.'
    end

    settings.recoveryPending = nil
    self.RecoveryPending = false
    self.EffectiveEngine = 'blizzard'

    if settings.preferredEngine == 'armory' then
        if settings.failedEngine == 'armory' and not forceRetry then
            self.EngineHealth = 'blocked'
            self.FailureReason = settings.failureReason
            return false, settings.failureReason
        end

        settings.failedEngine = 'armory'
        settings.failureReason = CUSTOM_ENGINE_BLOCKER
        settings.retryPending = nil
        self.EngineHealth = 'blocked'
        self.FailureReason = CUSTOM_ENGINE_BLOCKER
        return false, CUSTOM_ENGINE_BLOCKER
    end

    settings.failedEngine = nil
    settings.failureReason = nil
    settings.retryPending = nil
    self.FailureReason = nil
    self.EngineHealth = ObjectiveTrackerFrame ~= nil and 'healthy' or 'initializing'
    return true
end

function controller:Initialize()
    local settings = savedSettings()
    self.PreferredEngine = settings.preferredEngine
    self.EffectiveEngine = self.EffectiveEngine or 'blizzard'
    self.RecoveryPending = settings.recoveryPending == true

    if settings.recoveryPending then
        if not inCombat() then
            return self:ApplyPreferredEngine(settings.retryPending == true)
        end
        self.EffectiveEngine = 'blizzard'
        if settings.preferredEngine == 'armory' then
            self.EngineHealth = 'blocked'
            self.FailureReason = settings.failureReason or CUSTOM_ENGINE_BLOCKER
        else
            self.EngineHealth = ObjectiveTrackerFrame ~= nil and 'healthy' or 'initializing'
        end
        return false
    end

    return self:ApplyPreferredEngine(false)
end

function controller:SetPreferredEngine(engine)
    if engine ~= 'blizzard' and engine ~= 'armory' then
        return false, 'Unknown quest tracker engine.'
    end

    local settings = savedSettings()
    if engine ~= settings.preferredEngine
        and ns.ProfileManager
        and ns.ProfileManager.GetActiveProfileName
        and ns.ProfileManager:GetActiveProfileName() == 'Default' then
        return false, 'Default is read-only. Duplicate it to customize.'
    end

    settings.preferredEngine = engine
    self.PreferredEngine = engine
    if engine == 'blizzard' then
        settings.failedEngine = nil
        settings.failureReason = nil
        settings.retryPending = nil
    end
    return self:ApplyPreferredEngine(false)
end

function controller:RetryPreferredEngine()
    local settings = savedSettings()
    if settings.preferredEngine ~= 'armory' then
        return false, 'Armory Custom is not the preferred engine.'
    end
    if ns.ProfileManager
        and ns.ProfileManager.GetActiveProfileName
        and ns.ProfileManager:GetActiveProfileName() == 'Default' then
        return false, 'Default is read-only. Duplicate it to customize.'
    end

    if inCombat() then
        settings.recoveryPending = true
        settings.retryPending = true
        self.RecoveryPending = true
        return false, 'Retry is deferred until combat ends.'
    end

    settings.failedEngine = nil
    settings.failureReason = nil
    settings.retryPending = nil
    return self:ApplyPreferredEngine(true)
end

function controller:RestoreBlizzardDefaults()
    local settings = savedSettings()
    if ns.ProfileManager
        and ns.ProfileManager.GetActiveProfileName
        and ns.ProfileManager:GetActiveProfileName() == 'Default' then
        if settings.preferredEngine == 'blizzard'
            and settings.failedEngine == nil
            and settings.recoveryPending ~= true then
            return true
        end
        return false, 'Default is read-only. Duplicate it to customize.'
    end

    settings.preferredEngine = 'blizzard'
    settings.failedEngine = nil
    settings.failureReason = nil
    settings.retryPending = nil
    self.PreferredEngine = 'blizzard'
    return self:ApplyPreferredEngine(false)
end

local events = type(CreateFrame) == 'function' and CreateFrame('Frame')
if events then
    events:RegisterEvent('PLAYER_LOGIN')
    events:RegisterEvent('PLAYER_ENTERING_WORLD')
    events:RegisterEvent('PLAYER_REGEN_ENABLED')
    events:SetScript('OnEvent', function(_, event)
        if event == 'PLAYER_REGEN_ENABLED' then
            local settings = savedSettings()
            if settings.recoveryPending then
                controller:ApplyPreferredEngine(settings.retryPending == true)
            end
        else
            controller:Initialize()
        end
    end)
end
