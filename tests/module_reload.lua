local eventFrame
local combat = false
local reloads = 0
local namespace = {}
ArmoryPrototypeDB = {modules = {ActionBars = true}}
InCombatLockdown = function() return combat end
ReloadUI = function() reloads = reloads + 1 end
CreateFrame = function()
    eventFrame = {}
    function eventFrame:RegisterEvent() end
    function eventFrame:SetScript(_, handler) self.handler = handler end
    return eventFrame
end
local chunk = assert(loadfile('Core/ModuleManager.lua'))
chunk('ArmoryPrototype', namespace)
local manager = namespace.ModuleManager

manager:BeginChanges()
assert(manager:SetPendingEnabled('ActionBars', false))
assert(manager:ApplyPending())
assert(not manager:IsEnabled('ActionBars'))
manager:BeginChanges()
assert(manager:SetPendingEnabled('ActionBars', true))
assert(manager:ApplyPending())
assert(manager:IsEnabled('ActionBars'))

combat = true
assert(manager:RequestReload() == false)
assert(reloads == 0 and manager.reloadAfterCombat)
combat = false
eventFrame.handler(eventFrame, 'PLAYER_REGEN_ENABLED')
assert(reloads == 1 and not manager.reloadAfterCombat)
eventFrame.handler(eventFrame, 'PLAYER_REGEN_ENABLED')
assert(reloads == 1)
print('module reload regression tests passed')
