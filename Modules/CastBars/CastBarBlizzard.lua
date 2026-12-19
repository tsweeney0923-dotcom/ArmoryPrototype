-- Armory Prototype: reversible Blizzard PLAYER cast-bar event ownership.
-- Intentionally scoped to player. Target/focus retain existing fallback.
local _,ns=...
ns.CastBars=ns.CastBars or {}
local M=ns.CastBars
local bridge={owned=false,registered={},alpha=nil}
M.BlizzardBridge=bridge
local events={
 'UNIT_SPELLCAST_START','UNIT_SPELLCAST_STOP','UNIT_SPELLCAST_FAILED',
 'UNIT_SPELLCAST_INTERRUPTED','UNIT_SPELLCAST_DELAYED',
 'UNIT_SPELLCAST_CHANNEL_START','UNIT_SPELLCAST_CHANNEL_STOP',
 'UNIT_SPELLCAST_CHANNEL_UPDATE','UNIT_SPELLCAST_SUCCEEDED',
 'UNIT_SPELLCAST_EMPOWER_START','UNIT_SPELLCAST_EMPOWER_STOP',
 'UNIT_SPELLCAST_EMPOWER_UPDATE','UNIT_SPELLCAST_INTERRUPTIBLE',
 'UNIT_SPELLCAST_NOT_INTERRUPTIBLE',
}
local function frame() return _G.PlayerCastingBarFrame end
local function inCombat() return InCombatLockdown and InCombatLockdown() end
function bridge:Acquire()
 if self.owned then return true end
 if inCombat() then return false end
 local f=frame()
 if not f or not f.IsEventRegistered or not f.UnregisterEvent then return false end
 local registered={}
 for _,event in ipairs(events) do
  local ok,yes=pcall(f.IsEventRegistered,f,event)
  if ok and yes then registered[#registered+1]=event end
 end
 local alpha=f:GetAlpha()
 local ok=pcall(function()
  for _,event in ipairs(registered) do f:UnregisterEvent(event) end
  f:SetAlpha(0)
 end)
 if not ok then
  for _,event in ipairs(registered) do pcall(f.RegisterUnitEvent,f,event,'player') end
  pcall(f.SetAlpha,f,alpha)
  return false
 end
 self.registered=registered
 self.alpha=alpha
 self.owned=true
 return true
end
function bridge:Release()
 if not self.owned then return true end
 if inCombat() then return false end
 local f=frame()
 if not f then return false end
 local ok=pcall(function()
  for _,event in ipairs(self.registered) do
   -- The original registration may have been unit-filtered. Re-register
   -- for player, which is the only unit handled by this Blizzard frame.
   f:RegisterUnitEvent(event,'player')
  end
  f:SetAlpha(self.alpha or 1)
 end)
 if ok then self.owned=false;self.registered={};self.alpha=nil end
 return ok
end
function bridge:Maintain()
 if not self.owned or inCombat() then return end
 local f=frame()
 if f and f:GetAlpha()~=0 then f:SetAlpha(0) end
end

-- Activate after Blizzard has registered its castbar events.
local watcher=CreateFrame('Frame')
watcher:RegisterEvent('PLAYER_LOGIN')
watcher:RegisterEvent('PLAYER_ENTERING_WORLD')
watcher:RegisterEvent('PLAYER_REGEN_ENABLED')
watcher:SetScript('OnEvent',function()
 local active=not ns.ModuleManager or ns.ModuleManager:IsEnabled('CastBars')
 local settings=M.GetSettings and M:GetSettings('player')
 if active and (not settings or settings.enabled) then
  bridge:Acquire()
  bridge:Maintain()
 else
  bridge:Release()
 end
 if M.SyncBlizzardOwnership then M:SyncBlizzardOwnership() end
end)

-- Target/focus are display-only overrides. Never unregister events from unit frames.
local secondary={target='TargetFrameSpellBar',focus='FocusFrameSpellBar'}
bridge.secondary=bridge.secondary or {}
function bridge:SyncSecondary(unit,shouldHide)
 local name=secondary[unit]
 if not name or inCombat() then return false end
 local f=_G[name]
 if not f then return false end
 local state=self.secondary[unit]
 if shouldHide then
  if not state then
   state={frame=f,alpha=f:GetAlpha(),shown=f:IsShown()}
   self.secondary[unit]=state
  end
  if f:GetAlpha()~=0 then f:SetAlpha(0) end
  if f.Hide then f:Hide() end
 else
  if state then
   if state.frame and state.frame.SetAlpha then state.frame:SetAlpha(state.alpha or 1) end
   if state.frame and state.frame.Show and state.shown then state.frame:Show()
   elseif state.frame and state.frame.Hide then state.frame:Hide() end
   self.secondary[unit]=nil
  end
 end
 return true
end
function bridge:ReleaseSecondary()
 for unit in pairs(secondary) do self:SyncSecondary(unit,false) end
end
