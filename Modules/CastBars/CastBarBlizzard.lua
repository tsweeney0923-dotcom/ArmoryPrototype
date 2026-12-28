-- Armory Prototype: reversible Blizzard PLAYER cast-bar event ownership.
local _,ns=...
ns.CastBars=ns.CastBars or {}
local M=ns.CastBars
local D=ns.CastBarDiagnostics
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
local function report(action,unit,result)
 if D and D.enabled then D:Record('bridge',unit,nil,nil,action,result) end
 return result
end
local warnings={}
local function warn(key,message)
 if not warnings[key] then print(message);warnings[key]=true end
end
local function readAlpha(f)
 if not f or type(f.GetAlpha)~='function' or type(issecretvalue)~='function' then return nil end
 local ok,value=pcall(f.GetAlpha,f)
 if not ok or issecretvalue(value) or type(value)~='number' or value~=value then return nil end
 return value
end
-- Alpha-only native ownership: Blizzard retains its own event subscriptions.
-- No attempt is made to reconstruct unknown event/unit filters.
function bridge:Acquire()
 if inCombat() then return report('acquire','player',false) end
 local f=frame()
 if not f or not f.GetAlpha or not f.SetAlpha then return report('acquire','player',false) end
 if self.owned and self.frame~=f then
  if not self:Release() then return report('acquire','player',false) end
 end
 if not self.owned then
  local alpha=readAlpha(f)
  if alpha==nil then
   warn('snapshot','Armory Cast Bars: Cannot safely snapshot the Blizzard cast bar alpha.')
   return report('acquire','player',false)
  end
  self.alpha=alpha; self.frame=f; self.owned=true
  warnings.snapshot=nil
 end
 local ok=pcall(f.SetAlpha,f,0)
 ok=ok and readAlpha(f)==0
 if not ok then warn('acquire','Armory Cast Bars: Could not verify suppression of the Blizzard player cast bar.')
 else warnings.acquire=nil end
 return report('acquire','player',ok)
end
function bridge:Release()
 if not self.owned then return report('release','player',true) end
 if inCombat() then return report('release','player',false) end
 local f=self.frame
 if not f or not f.SetAlpha then return report('release','player',false) end
 local alpha=self.alpha
 if alpha==nil then return report('release','player',false) end
 local ok=pcall(f.SetAlpha,f,alpha)
 ok=ok and readAlpha(f)==alpha
 if ok then self.owned=false; self.frame=nil; self.alpha=nil end
 if not ok then warn('release','Armory Cast Bars: Could not verify restoration of the Blizzard player cast bar.')
 else warnings.release=nil end
 return report('release','player',ok)
end
function bridge:Maintain()
 if not self.owned or inCombat() then return end
 local f=self.frame
 local alpha=readAlpha(f)
 if alpha and alpha~=0 then self:Acquire() end
end

-- Activate after Blizzard has registered its castbar events.
local watcher=CreateFrame('Frame')
watcher:RegisterEvent('PLAYER_LOGIN')
watcher:RegisterEvent('PLAYER_ENTERING_WORLD')
watcher:RegisterEvent('PLAYER_REGEN_ENABLED')
watcher:SetScript('OnEvent',function(_,event)
 if D and D.enabled then D:BeginEvent(event) end
 if M.SyncBlizzardOwnership then M:SyncBlizzardOwnership('bridge-watcher') end
 if D and D.enabled then D:EndEvent() end
end)
