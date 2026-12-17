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
 CastBars={name='Cast Bars',description='Custom player, target and focus cast bars.',implemented=true,defaultEnabled=true},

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
 return db
end
function M:GetModule(id) return self.modules[id] end
function M:GetModules() return self.modules end
function M:IsEnabled(id)
 local m=self.modules[id]
 return m~=nil and m.implemented and self:Initialize().modules[id]==true
end
function M:SetEnabled(id,value)
 local m=self.modules[id]
 if not m or not m.implemented then return false end
 self:Initialize().modules[id]=value==true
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
function M:ApplyPending()
 if not self:HasPendingChanges() then self.pending=nil return false end
 local saved=self:Initialize().modules
 for id,m in pairs(self.modules) do
  if m.implemented then saved[id]=self.pending[id]==true end
 end
 self.pending=nil
 if ns.CastBars and ns.CastBars.Initialize then ns.CastBars:Initialize() end
 if ns.CastBars and ns.CastBars.SyncBlizzardOwnership then ns.CastBars:SyncBlizzardOwnership() end
 if ns.ActionBars and ns.ActionBars.Refresh then
  ns.ActionBars:Refresh()
 end
 if ns.BankWindow and ns.BankWindow.HideOverlay and not self:IsEnabled('Bags') then
  ns.BankWindow:HideOverlay()
 end
 if ns.InventoryWindow and ns.InventoryWindow.SyncBindings then ns.InventoryWindow:SyncBindings() end
 if ns.ProfileManager and ns.ProfileManager.GetActiveProfileName then
  local activeName = ns.ProfileManager:GetActiveProfileName()
  if activeName and activeName ~= 'Default' then
   ns.ProfileManager:SaveCurrentToProfile(activeName, true)
  end
 end
 return true
end
function M:ResetDefaults()
 local saved=self:Initialize().modules
 for id,m in pairs(self.modules) do
  saved[id]=m.implemented and m.defaultEnabled==true or false
 end
 self.pending=nil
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
 if M.reloadAfterCombat then M.reloadAfterCombat=false;M:RequestReload() end
end)
