local combat = false
local reloads = 0
local namespace = {}
local eventFrames = {}
local qosPreferences = {combatHUD = true}
ArmoryPrototypeDB = {
    modules = {ActionBars = true, Bags = true, CastBars = true},
    enhancedQoLPlus = qosPreferences,
    preferences = {suppressModuleReloadPrompt = false},
}
InCombatLockdown = function() return combat end
ReloadUI = function() reloads = reloads + 1 end
CreateFrame = function()
    local eventFrame = {}
    function eventFrame:RegisterEvent() end
    function eventFrame:SetScript(_, handler) self.handler = handler end
    eventFrames[#eventFrames + 1] = eventFrame
    return eventFrame
end

local runtimeRefreshes = 0
namespace.ActionBars = {Refresh = function() runtimeRefreshes = runtimeRefreshes + 1 end}
namespace.CastBars = {
    Initialize = function() runtimeRefreshes = runtimeRefreshes + 1 end,
    SyncBlizzardOwnership = function() runtimeRefreshes = runtimeRefreshes + 1 end,
}
namespace.BankWindow = {HideOverlay = function() runtimeRefreshes = runtimeRefreshes + 1 end}
namespace.InventoryWindow = {SyncBindings = function() runtimeRefreshes = runtimeRefreshes + 1 end}
local profileSaves = 0
local profileModules = {}
namespace.ProfileManager = {
    GetActiveProfileName = function() return 'Custom' end,
    SaveCurrentToProfile = function(_, name, confirmed)
        assert(name == 'Custom' and confirmed)
        profileSaves = profileSaves + 1
        for id, enabled in pairs(ArmoryPrototypeDB.modules) do
            profileModules[id] = enabled
        end
    end,
}

local function loadManager()
    namespace.ModuleManager = nil
    assert(loadfile('Core/ModuleManager.lua'))('ArmoryPrototype', namespace)
    return namespace.ModuleManager
end
local manager = loadManager()
assert(manager:IsEnabled('ActionBars') and manager:IsEnabled('Bags'))

manager:BeginChanges()
assert(manager:SetPendingEnabled('ActionBars', false))
assert(manager:SetPendingEnabled('Bags', false))
assert(manager:SetPendingEnabled('CastBars', false))
assert(manager:HasPendingChanges())
assert(manager:IsEnabled('ActionBars') and manager:IsEnabled('Bags'))

combat = true
assert(manager:ApplyPending())
assert(not manager:HasPendingChanges())
assert(ArmoryPrototypeDB.modules.ActionBars == false)
assert(ArmoryPrototypeDB.modules.Bags == false)
assert(ArmoryPrototypeDB.modules.CastBars == false)
assert(manager:IsEnabled('ActionBars') and manager:IsEnabled('Bags')
    and manager:IsEnabled('CastBars'))
assert(runtimeRefreshes == 0, 'saved changes must not change loaded modules before reload')
assert(profileSaves == 1, 'custom profile module settings must remain persisted')
assert(profileModules.ActionBars == false and profileModules.Bags == false)
assert(ArmoryPrototypeDB.enhancedQoLPlus == qosPreferences)
assert(ArmoryPrototypeDB.preferences.suppressModuleReloadPrompt == false)

assert(manager:RequestReload() == false)
assert(reloads == 0 and manager.reloadAfterCombat)
combat = false
local firstRegenEvent = eventFrames[#eventFrames]
assert(firstRegenEvent and firstRegenEvent.handler)
firstRegenEvent.handler(firstRegenEvent, 'PLAYER_REGEN_ENABLED')
assert(reloads == 1 and not manager.reloadAfterCombat)
-- Reload the manager to model the actual post-reload loaded module snapshot.
manager = loadManager()
assert(not manager:IsEnabled('ActionBars') and not manager:IsEnabled('Bags')
    and not manager:IsEnabled('CastBars'))

manager:BeginChanges()
assert(manager:SetPendingEnabled('ActionBars', true))
assert(manager:SetPendingEnabled('Bags', true))
assert(manager:SetPendingEnabled('CastBars', true))
assert(not manager:IsEnabled('ActionBars') and not manager:IsEnabled('Bags'))
assert(manager:ApplyPending())
assert(not manager:IsEnabled('ActionBars') and not manager:IsEnabled('Bags')
    and not manager:IsEnabled('CastBars'))
assert(runtimeRefreshes == 0)
assert(profileSaves == 2)
assert(profileModules.ActionBars == true and profileModules.Bags == true)

assert(manager:RequestReload())
assert(reloads == 2)
manager = loadManager()
assert(manager:IsEnabled('ActionBars') and manager:IsEnabled('Bags')
    and manager:IsEnabled('CastBars'))
assert(ArmoryPrototypeDB.enhancedQoLPlus == qosPreferences)

manager:BeginChanges()
assert(manager:SetPendingEnabled('ActionBars', false))
assert(manager:ApplyPending())
combat = true
assert(manager:RequestReload() == false)
assert(reloads == 2 and manager.reloadAfterCombat)
combat = false
local finalRegenEvent = eventFrames[#eventFrames]
assert(finalRegenEvent and finalRegenEvent.handler)
finalRegenEvent.handler(finalRegenEvent, 'PLAYER_REGEN_ENABLED')
assert(reloads == 3 and not manager.reloadAfterCombat)
manager = loadManager()
assert(not manager:IsEnabled('ActionBars'))
assert(ArmoryPrototypeDB.enhancedQoLPlus == qosPreferences)

print('module reload regression tests passed')
