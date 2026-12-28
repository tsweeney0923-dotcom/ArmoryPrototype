local combat=false
InCombatLockdown=function() return combat end
ArmoryPrototypeDB={modules={ActionBars=true,Bags=true,CastBars=false,CharacterSheet=true}}
local frames={}
CreateFrame=function()
 local frame={events={}}
 function frame:RegisterEvent(event) self.events[event]=true end
 function frame:SetScript(name,callback) self[name]=callback end
 frames[#frames+1]=frame
 return frame
end
local calls={action=0,cast=0,bindings=0,close=0,bank=0}
local ns={
 ActionBars={Refresh=function() calls.action=calls.action+1 end},
 CastBars={SyncBlizzardOwnership=function() calls.cast=calls.cast+1 end},
 InventoryWindow={
  SyncBindings=function() calls.bindings=calls.bindings+1 end,
  Close=function() calls.close=calls.close+1 end,
 },
 BankWindow={HideOverlay=function() calls.bank=calls.bank+1 end},
 ProfileManager={GetActiveProfileName=function() return 'Working' end,
  SaveModulePreferences=function() return true end},
}
loadfile('Core/ModuleManager.lua')('ArmoryPrototype',ns)
local m=ns.ModuleManager
m:Initialize()
assert(m:IsEnabled('ActionBars') and m:IsEnabled('Bags') and not m:IsEnabled('CastBars'))
m:Reconcile()
m:Reconcile()
assert(m:IsEnabled('ActionBars') and m:IsEnabled('Bags') and not m:IsEnabled('CastBars'))
assert(#frames==1 and frames[1].events.PLAYER_REGEN_ENABLED,'reconciliation must not register additional event frames')

m:ApplyProfilePreferences({ActionBars=false,Bags=false,CastBars=true})
assert(not m:IsEnabled('ActionBars') and not m:IsEnabled('Bags') and m:IsEnabled('CastBars'))
assert(calls.close>0 and calls.bank>0,'disabled inventory must release its visible windows')
local previous=calls.action
combat=true
m:ApplyProfilePreferences({ActionBars=true,Bags=true,CastBars=false})
m:ApplyProfilePreferences({ActionBars=false,Bags=true,CastBars=true})
assert(m.pendingReconcile and calls.action==previous and not m:IsEnabled('Bags'),
 'combat requests must be deferred and preserve runtime ownership')
combat=false
frames[1].OnEvent(frames[1],'PLAYER_REGEN_ENABLED')
assert(not m.pendingReconcile and not m:IsEnabled('ActionBars') and m:IsEnabled('Bags') and m:IsEnabled('CastBars'),
 'combat exit must apply only the latest preferences')

m:BeginChanges()
assert(m:SetPendingEnabled('CastBars',false))
assert(m:HasPendingChanges() and m:IsEnabled('CastBars'))
assert(m:ApplyPending())
assert(not m:IsEnabled('CastBars') and not m:HasPendingChanges())
m:ResetDefaults()
assert(m:IsEnabled('ActionBars') and m:IsEnabled('Bags') and m:IsEnabled('CastBars'))
assert(not m:NeedsReload(),'live-module defaults must reconcile')

local originalSync=ns.CastBars.SyncBlizzardOwnership
ns.CastBars.SyncBlizzardOwnership=function() return false end
assert(not m:Reconcile() and m.pendingReconcile,
 'failed cast bar ownership must be reported and remain pending')
ns.CastBars.SyncBlizzardOwnership=originalSync
frames[1].OnEvent(frames[1],'PLAYER_REGEN_ENABLED')
assert(not m.pendingReconcile,'a successful retry must clear pending reconciliation')

local reloaded={}
loadfile('Core/ModuleManager.lua')('ArmoryPrototype',reloaded)
reloaded.ModuleManager:Initialize()
assert(reloaded.ModuleManager:IsEnabled('ActionBars') and reloaded.ModuleManager:IsEnabled('CastBars'),
 'reload initialization must derive runtime state from saved preferences')
print('Module lifecycle stability tests passed.')
