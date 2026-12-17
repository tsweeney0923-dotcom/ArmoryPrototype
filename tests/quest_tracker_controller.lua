local namespace = {}
local savedTrackerFrame = {}
local combatLocked = false
local registeredEvents = {}
local eventScript

ObjectiveTrackerFrame = savedTrackerFrame
for _, method in ipairs({'Hide', 'Show', 'SetAlpha', 'SetPoint', 'SetParent', 'ClearAllPoints'}) do
    savedTrackerFrame[method] = function()
        error('The native tracker must not be modified: ' .. method)
    end
end
ArmoryPrototypeDB = {
    questTracker = {
        preferredEngine = 'invalid-value',
        retainedSetting = 'preserve',
    },
}

InCombatLockdown = function()
    return combatLocked
end

CreateFrame = function()
    return {
        RegisterEvent = function(_, event)
            registeredEvents[event] = true
        end,
        SetScript = function(_, script, callback)
            if script == 'OnEvent' then
                eventScript = callback
            end
        end,
    }
end

local chunk, err = loadfile('Core/QuestTrackerController.lua')
assert(chunk, err)
chunk('ArmoryPrototype', namespace)

local controller = namespace.QuestTrackerController
local status = controller:GetStatus()
assert(status.preferredEngine == 'blizzard')
assert(status.effectiveEngine == 'blizzard')
assert(status.engineHealth == 'healthy')
assert(ArmoryPrototypeDB.questTracker.retainedSetting == 'preserve')
assert(registeredEvents.PLAYER_REGEN_ENABLED)

namespace.ProfileManager = {
    GetActiveProfileName = function()
        return 'Default'
    end,
}
assert(controller:RestoreBlizzardDefaults())
local changed = controller:SetPreferredEngine('armory')
assert(changed == false)
assert(ArmoryPrototypeDB.questTracker.preferredEngine == 'blizzard')

namespace.ProfileManager = nil
local activated, blocker = controller:SetPreferredEngine('armory')
assert(activated == false)
assert(blocker:find('safe suppression and restoration', 1, true))
assert(controller.EffectiveEngine == 'blizzard')
assert(ArmoryPrototypeDB.questTracker.failedEngine == 'armory')
local failure = ArmoryPrototypeDB.questTracker.failureReason

controller:Initialize()
assert(ArmoryPrototypeDB.questTracker.failureReason == failure)
assert(controller.EffectiveEngine == 'blizzard')

local retried, retryBlocker = controller:RetryPreferredEngine()
assert(retried == false)
assert(retryBlocker == failure)
assert(controller.EffectiveEngine == 'blizzard')

combatLocked = true
local restored = controller:RestoreBlizzardDefaults()
assert(restored == false)
assert(ArmoryPrototypeDB.questTracker.preferredEngine == 'blizzard')
assert(ArmoryPrototypeDB.questTracker.recoveryPending == true)
assert(controller.EffectiveEngine == 'blizzard')

combatLocked = false
eventScript(nil, 'PLAYER_REGEN_ENABLED')
assert(ArmoryPrototypeDB.questTracker.recoveryPending == nil)
assert(controller.RecoveryPending == false)
assert(controller.EffectiveEngine == 'blizzard')

combatLocked = true
controller:SetPreferredEngine('armory')
assert(ArmoryPrototypeDB.questTracker.recoveryPending == true)
assert(controller.EffectiveEngine == 'blizzard')
combatLocked = false
eventScript(nil, 'PLAYER_REGEN_ENABLED')
assert(ArmoryPrototypeDB.questTracker.failedEngine == 'armory')
assert(controller.EffectiveEngine == 'blizzard')

print('Quest tracker controller tests passed.')
