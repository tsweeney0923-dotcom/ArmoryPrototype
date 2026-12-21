-- Armory Prototype Module Manager: staged preferences and reload decisions.
local _,ns=...
ns.ModuleManager=ns.ModuleManager or {}
local M=ns.ModuleManager
M.modules={
 CharacterSheet={name='Character Sheet',description='Character, equipment and statistics interface.',implemented=true,defaultEnabled=true},
 DeveloperTools={name='Developer Tools',description='Resource Monitor, profiler, Bug Catcher and Debug Log.',implemented=true,defaultEnabled=true},
 Minimap={name='Minimap Enhancements',description='Minimap themes, shapes and button drawer.',implemented=true,defaultEnabled=true},
  Whispers={name='Whisper Windows',description='Tabbed and separate whisper windows.',implemented=true,defaultEnabled=true},
  ActionBars={name='Action Bars',description='Experimental custom action bars.',implemented=true,defaultEnabled=true},

 -- Policy: every implemented module is enabled by default for new installations.
 -- Only missing saved values receive defaults (see Initialize); explicit choices are kept.
 UtilityBar={name='Utility Bar',description='Hybrid favorites, items, mounts and toys.',implemented=true,defaultEnabled=true},
 CastBars={name='Cast Bars',description='Custom player cast bar; target and focus use Blizzard cast bars.',implemented=true,defaultEnabled=true},

 UnitFrames={name='Unit Frames',description='Player, target, party and raid frames.',implemented=false,defaultEnabled=false},
 Bags={name='Bags / Inventory',description='Unified inventory, bank, and sorting.',implemented=true,defaultEnabled=true},
 QuestTracker={name='Quest Tracker',description='Blizzard Native is retained; Armory customization is unavailable until safe tracker suppression is verified.',implemented=false,defaultEnabled=false},
 WorldMap={name='World Map',description='World map enhancements.',implemented=false,defaultEnabled=false},
 Tooltips={name='Tooltips',description='Enhanced tooltips.',implemented=false,defaultEnabled=false},
 GearEvaluation={name='Gear Evaluation',description='Equipment comparisons and stat weights.',implemented=false,defaultEnabled=false}
}
function M:Initialize()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 local db=ArmoryPrototypeDB
 db.modules=db.modules or {}
 db.preferences=db.preferences or {}
 if db.preferences.suppressModuleReloadPrompt==nil then db.preferences.suppressModuleReloadPrompt=false end
 for id,mod in pairs(self.modules) do
  if db.modules[id]==nil then db.modules[id]=mod.defaultEnabled end
 end
 if not self.runtimeEnabled then
  self.runtimeEnabled={}
  for id in pairs(self.modules) do self.runtimeEnabled[id]=db.modules[id]==true end
 end
 return db
end
function M:GetModule(id) return self.modules[id] end
function M:GetModules() return self.modules end
function M:IsEnabled(id)
 local m=self.modules[id]
 self:Initialize()
 return m~=nil and m.implemented and self.runtimeEnabled[id]==true
end
function M:IsPreferenceEnabled(id)
 local m=self.modules[id]
 return m~=nil and m.implemented and self:Initialize().modules[id]==true
end
function M:NeedsReload()
 local saved=self:Initialize().modules
 for id,m in pairs(self.modules) do
  if m.implemented and (saved[id]==true)~=(self.runtimeEnabled[id]==true) then return true end
 end
 return false
end
function M:Reconcile()
 local saved=self:Initialize().modules
 if InCombatLockdown and InCombatLockdown() then
  self.pendingReconcile=true
  return false
 end
 self.pendingReconcile=false
 self.runtimeEnabled.ActionBars=saved.ActionBars==true
 self.runtimeEnabled.Bags=saved.Bags==true
 self.runtimeEnabled.CastBars=saved.CastBars==true
 self.runtimeEnabled.UtilityBar=saved.UtilityBar==true
 local castBarsReady=true
 if ns.UtilityBar then
  if ns.UtilityBar.OnModuleChanged then ns.UtilityBar:OnModuleChanged()
  elseif ns.UtilityBar.Refresh then ns.UtilityBar:Refresh() end
 end
 if ns.ActionBars and ns.ActionBars.Refresh then ns.ActionBars:Refresh() end
 if ns.CastBars then
  if ns.CastBars.SyncBlizzardOwnership then
   castBarsReady=ns.CastBars:SyncBlizzardOwnership('module-reconcile')~=false
   if not castBarsReady then
    self.pendingReconcile=true
    print('Armory Cast Bars: Ownership update failed; retry after combat.')
   end
  elseif ns.CastBars.RefreshAll then ns.CastBars:RefreshAll() end
 end
 if ns.BankWindow and ns.BankWindow.HideOverlay and not self:IsEnabled('Bags') then
  ns.BankWindow:HideOverlay()
 end
 if ns.InventoryWindow and ns.InventoryWindow.Close and not self:IsEnabled('Bags') then
  ns.InventoryWindow:Close()
 end
 if ns.InventoryWindow and ns.InventoryWindow.SyncBindings then ns.InventoryWindow:SyncBindings() end
 return castBarsReady
end
function M:ApplyProfilePreferences(preferences)
 local saved=self:Initialize().modules
 for id,m in pairs(self.modules) do
  if m.implemented and type(preferences)=='table' and type(preferences[id])=='boolean' then
   saved[id]=preferences[id]
  end
 end
 self.pending=nil
 self:Reconcile()
 return self:NeedsReload()
end
function M:SetEnabled(id,value)
 local m=self.modules[id]
 if not m or not m.implemented then return false end
 self:Initialize().modules[id]=value==true
 self:Reconcile()
 return true
end
function M:BeginChanges()
 local db=self:Initialize()
 self.pending={}
 for id in pairs(self.modules) do self.pending[id]=db.modules[id]==true end
 return self.pending
end
function M:GetPending()
 return self.pending or self:BeginChanges()
end
function M:GetPendingEnabled(id)
 if not self.modules[id] then return false end
 return self:GetPending()[id]==true
end
function M:SetPendingEnabled(id,value)
 local m=self.modules[id]
 if not m or not m.implemented then return false end
 self:GetPending()[id]=value==true
 return true
end
function M:HasPendingChanges()
 if not self.pending then return false end
 local saved=self:Initialize().modules
 for id in pairs(self.modules) do
  if self.pending[id]~=(saved[id]==true) then return true end
 end
 return false
end
function M:ResetPendingDefaults()
 local p=self:GetPending()
 for id,m in pairs(self.modules) do p[id]=m.defaultEnabled end
end
function M:DiscardPending() self.pending=nil end
function M:ApplyPending(confirmedShared)
 if not self:HasPendingChanges() then self.pending=nil return false end
 local pm=ns.ProfileManager
 local name=pm and pm.GetActiveProfileName and pm:GetActiveProfileName()
 if name=='Default' then return false,'Default is read-only. Duplicate it to change module preferences.' end
 if name and pm.IsSharedProfile and pm:IsSharedProfile(name) and not confirmedShared then
  return false,'Shared profile: confirm changes or create an independent copy.'
 end
 if name and pm.SaveModulePreferences then
  local ok,message=pm:SaveModulePreferences(name,self.pending,confirmedShared)
  if not ok then return false,message end
 end
 local saved=self:Initialize().modules
 for id,m in pairs(self.modules) do
  if m.implemented then saved[id]=self.pending[id]==true end
 end
 self.pending=nil
 self:Reconcile()
 return true
end
function M:ResetDefaults()
 local saved=self:Initialize().modules
 for id,m in pairs(self.modules) do
  saved[id]=m.implemented and m.defaultEnabled==true or false
 end
 self.pending=nil
 self:Reconcile()
end
function M:GetSuppressReloadPrompt()
 return self:Initialize().preferences.suppressModuleReloadPrompt==true
end
function M:SetSuppressReloadPrompt(value)
 self:Initialize().preferences.suppressModuleReloadPrompt=value==true
end
function M:RequestReload()
 if InCombatLockdown and InCombatLockdown() then
  self.reloadAfterCombat=true
  print('Armory: module changes saved. UI will reload when combat ends.')
  return false
 end
 if type(C_UI) == 'table' and type(C_UI.Reload) == 'function' then
  C_UI.Reload()
 elseif type(ReloadUI) == 'function' then
  ReloadUI()
 end
 return true
end
local events=CreateFrame('Frame')
events:RegisterEvent('PLAYER_REGEN_ENABLED')
events:SetScript('OnEvent',function()
 if M.pendingReconcile then M:Reconcile() end
 if M.reloadAfterCombat then M.reloadAfterCombat=false;M:RequestReload() end
end)
