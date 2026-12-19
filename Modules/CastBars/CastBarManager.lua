-- Armory Prototype: Cast Bar Manager (first playable foundation)
local _,ns=...
ns.CastBars=ns.CastBars or {}
local M=ns.CastBars
M.units={'player','target','focus'}
local pendingOwnership=false
local function DefaultVisual()
 return {width=240,height=22,scale=1,texture='smooth',colorMode='theme',shape='rectangle'}
end
function M:GetDefaultVisual()
 return DefaultVisual()
end
local function enabled()
 return not ns.ModuleManager or ns.ModuleManager:IsEnabled('CastBars')
end
local function combat() return InCombatLockdown and InCombatLockdown() end
local function secret(v) return type(issecretvalue)=='function' and issecretvalue(v) end
local function safeNumber(v)
 if secret(v) or type(v)~='number' or v~=v then return nil end
 return v
end
local function cfg()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 ArmoryPrototypeDB.castBars=ArmoryPrototypeDB.castBars or {}
 local c=ArmoryPrototypeDB.castBars
 for _,unit in ipairs(M.units) do
  if type(c[unit])~='table' then c[unit]={} end
  local v=c[unit]
   local defaults=DefaultVisual()
  if v.enabled==nil then v.enabled=true end
   for key,value in pairs(defaults) do if v[key]==nil then v[key]=value end end
 end
 return c
end
function M:GetSettings(unit) return cfg()[unit] end
function M:IsEnabled() return enabled() end
function M:SetOption(unit,key,value)
 local s=self:GetSettings(unit)
 if not s or combat() then return false end
 if key=='enabled' then s.enabled=value==true
 elseif key=='width' then s.width=math.max(100,math.min(500,tonumber(value) or s.width))
 elseif key=='height' then s.height=math.max(8,math.min(50,tonumber(value) or s.height))
 elseif key=='scale' then s.scale=math.max(.5,math.min(1.5,tonumber(value) or s.scale))
 elseif key=='texture' and (value=='smooth' or value=='flat' or value=='gradient') then s.texture=value
 elseif key=='shape' and (value=='rectangle' or value=='rounded') then s.shape=value
 elseif key=='colorMode' and (value=='theme' or value=='class' or value=='custom') then s.colorMode=value
 elseif key=='customColor' and type(value)=='table' then s.customColor={value[1],value[2],value[3]}
 else return false end
 if self.RefreshAppearance then self:RefreshAppearance(unit) end
 return true
end
-- Only usable, ordinary cast values are processed. Restricted values do not
-- become guessed timings or fake progress bars.
function M:ReadCast(unit)
 local name,_,icon,startMs,endMs,_,_,notInterruptible
 local channel=false
 if type(UnitCastingInfo)=='function' then
  name,_,icon,startMs,endMs,_,_,notInterruptible=UnitCastingInfo(unit)
 end
 if secret(name) then return nil,'restricted' end
 if not name and type(UnitChannelInfo)=='function' then
  name,_,icon,startMs,endMs,_,notInterruptible=UnitChannelInfo(unit)
  channel=true
 end
 if secret(name) or secret(icon) or secret(notInterruptible) then return nil,'restricted' end
 if not name then return nil,'idle' end
 startMs,endMs=safeNumber(startMs),safeNumber(endMs)
 if not startMs or not endMs or endMs<=startMs then return nil,'restricted' end
 return {name=name,icon=icon,start=startMs/1000,finish=endMs/1000,
  channel=channel,notInterruptible=notInterruptible}
end
local function blizzardBar(unit)
 if unit=='player' then return _G.PlayerCastingBarFrame end
 if unit=='target' then return _G.TargetFrameSpellBar end
 if unit=='focus' then return _G.FocusFrameSpellBar end
end
local originalAlpha={}
function M:RestoreBlizzard(unit)
 if combat() then pendingOwnership=true return false end
 local bar=blizzardBar(unit)
 if unit=='player' and self.BlizzardBridge and self.BlizzardBridge.Release then
  self.BlizzardBridge:Release()
 end
  if (unit=='target' or unit=='focus') and self.BlizzardBridge and self.BlizzardBridge.SyncSecondary then
   self.BlizzardBridge:SyncSecondary(unit,false)
  end
  if bar and originalAlpha[unit]~=nil then bar:SetAlpha(originalAlpha[unit]);originalAlpha[unit]=nil end
 return true
end
function M:UpdateBlizzard(unit,reason)
 if combat() then pendingOwnership=true return false end
 local bar=blizzardBar(unit);if not bar then return false end
 local s=self:GetSettings(unit)
 if not enabled() or not s or not s.enabled or reason=='restricted' or reason=='disabled' then
  return self:RestoreBlizzard(unit)
 end
  if unit=='player' and self.BlizzardBridge and self.BlizzardBridge.Acquire then
   return self.BlizzardBridge:Acquire()
  end
  if (unit=='target' or unit=='focus') and self.BlizzardBridge and self.BlizzardBridge.SyncSecondary then
   return self.BlizzardBridge:SyncSecondary(unit,true)
  end
  if originalAlpha[unit]==nil then originalAlpha[unit]=bar:GetAlpha() end
  bar:SetAlpha(0);return true
end
-- Interrupt feedback: retain the previous spell for a brief STOP/INTERRUPTED
-- event-order window. New casts invalidate older hide callbacks.
local function EndSerial(frame)
 frame.castSerial=(frame.castSerial or 0)+1
 return frame.castSerial
end
function M:ShowInterrupted(unit)
 local frame=self.frames and self.frames[unit]
 if not frame then return end
 local previous=frame.cast or frame.lastCast
 if not previous then
  self:EndCast(unit)
  return
 end
 local serial=EndSerial(frame)
 frame.cast=nil
 frame.lastCast=nil
 frame.interrupted=true
 frame.label:SetText('Interrupted')
 frame.bar:SetMinMaxValues(0,1)
 frame.bar:SetValue(1)
 frame.bar:SetStatusBarColor(1,.12,.12)
 frame:Show()
 self:UpdateBlizzard(unit,'idle')
 if C_Timer and C_Timer.After then
  C_Timer.After(.6,function()
   if frame.castSerial~=serial or frame.cast then return end
   frame.interrupted=nil
   frame:Hide()
   if self.RefreshAppearance then self:RefreshAppearance(unit) end
  end)
 end
end
function M:FinishCast(unit)
 local frame=self.frames and self.frames[unit]
 if not frame then return end
 local serial=EndSerial(frame)
 frame.lastCast=frame.cast
 frame.cast=nil
 -- Blizzard can send STOP immediately before INTERRUPTED. Delay only the
 -- normal STOP cleanup, never an actual FAILED/INTERRUPTED notification.
 if C_Timer and C_Timer.After then
  C_Timer.After(.08,function()
   if frame.castSerial~=serial or frame.cast or frame.interrupted then return end
   frame.lastCast=nil
   self:EndCast(unit)
  end)
 else self:EndCast(unit) end
end
function M:EndCast(unit)
 local f=self.frames and self.frames[unit]
 if f then f.cast=nil;f:Hide() end
 self:UpdateBlizzard(unit,'idle')
end
function M:Initialize()
 cfg()
 if not enabled() then
  if combat() then pendingOwnership=true return false end
  if self.SyncBlizzardOwnership then self:SyncBlizzardOwnership() end
  return true
 end
 self.initialized=true
 if self.BuildFrames then self:BuildFrames() end
 if self.SyncBlizzardOwnership then self:SyncBlizzardOwnership() end
 if self.RefreshAll then self:RefreshAll() end
 return true
end
function M:SyncBlizzardOwnership()
 if combat() then pendingOwnership=true return false end
 pendingOwnership=false
 if not enabled() then
  if self.BlizzardBridge and self.BlizzardBridge.Release then self.BlizzardBridge:Release() end
  if self.BlizzardBridge and self.BlizzardBridge.ReleaseSecondary then self.BlizzardBridge:ReleaseSecondary() end
  for _,unit in ipairs(self.units) do
   local bar=blizzardBar(unit)
   if bar and originalAlpha[unit]~=nil then bar:SetAlpha(originalAlpha[unit]);originalAlpha[unit]=nil end
   local frame=self.frames and self.frames[unit]
   if frame then frame.cast=nil;frame.interrupted=nil;frame.lastCast=nil;frame:Hide() end
  end
  return true
 end
 if self.BlizzardBridge and self.BlizzardBridge.Acquire then self.BlizzardBridge:Acquire() end
 if self.RefreshAll then self:RefreshAll() end
 return true
end
local events=CreateFrame('Frame')
for _,event in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED',
 'PLAYER_TARGET_CHANGED','PLAYER_FOCUS_CHANGED','UNIT_SPELLCAST_START',
 'UNIT_SPELLCAST_STOP','UNIT_SPELLCAST_DELAYED','UNIT_SPELLCAST_FAILED',
 'UNIT_SPELLCAST_INTERRUPTED','UNIT_SPELLCAST_CHANNEL_START',
 'UNIT_SPELLCAST_CHANNEL_STOP','UNIT_SPELLCAST_CHANNEL_UPDATE',
 'UNIT_SPELLCAST_EMPOWER_START','UNIT_SPELLCAST_EMPOWER_STOP',
 'UNIT_SPELLCAST_EMPOWER_UPDATE','UNIT_SPELLCAST_INTERRUPTIBLE',
 'UNIT_SPELLCAST_NOT_INTERRUPTIBLE'}) do
 events:RegisterEvent(event)
end
events:SetScript('OnEvent',function(_,event,unit)
 if event=='PLAYER_LOGIN' or event=='PLAYER_ENTERING_WORLD' then M:Initialize() end
 if event=='PLAYER_REGEN_ENABLED' then
  if pendingOwnership then M:SyncBlizzardOwnership() end
  if not enabled() then
   for _,u in ipairs(M.units) do M:RestoreBlizzard(u) end
  end
 end
 if enabled() and M.RefreshAll then
  if event=='UNIT_SPELLCAST_STOP' or event=='UNIT_SPELLCAST_FAILED' or event=='UNIT_SPELLCAST_INTERRUPTED' or event=='UNIT_SPELLCAST_CHANNEL_STOP' then
   if unit=='player' or unit=='target' or unit=='focus' then
    if event=='UNIT_SPELLCAST_FAILED' or event=='UNIT_SPELLCAST_INTERRUPTED' then
      M:ShowInterrupted(unit)
    elseif event=='UNIT_SPELLCAST_STOP' then
      M:FinishCast(unit)
    else
      M:EndCast(unit)
    end
   end
  elseif unit==nil or unit=='player' or unit=='target' or unit=='focus' then M:RefreshAll() end
 end
end)

-- Cast Bar appearance transaction. Snapshot is private to the Settings session.
local function CopyCastConfig(v)
 local out={}
 if type(v)=='table' then
  for k,x in pairs(v) do
   if type(x)=='table' then
    local t={};for j,y in pairs(x) do t[j]=y end;out[k]=t
   else out[k]=x end
  end
 end
 return out
end
function M:BeginAppearancePreview()
 if self.appearanceOriginal then return end
 self.appearanceOriginal={}
 for _,unit in ipairs(self.units) do
  self.appearanceOriginal[unit]=CopyCastConfig(self:GetSettings(unit))
 end
end
function M:HasAppearanceChanges()
 if not self.appearanceOriginal then return false end
 for _,unit in ipairs(self.units) do
  local original=self.appearanceOriginal[unit]
  local current=self:GetSettings(unit)
  for key,value in pairs(current) do
   if type(value)~='table' and original[key]~=value then return true end
  end
 end
 return false
end
function M:DiscardAppearancePreview()
 if not self.appearanceOriginal then return end
 local db=ArmoryPrototypeDB.castBars
 for unit,original in pairs(self.appearanceOriginal) do
  db[unit]=CopyCastConfig(original)
  if self.RefreshAppearance then self:RefreshAppearance(unit) end
 end
 self.appearanceOriginal=nil
end
function M:ApplyAppearancePreview()
 if not self.appearanceOriginal then return false end
 self.appearanceOriginal=nil
 return true
end
function M:ResetAppearanceUnit(unit)
 if not self:GetSettings(unit) then return end
 local db=ArmoryPrototypeDB.castBars
 db[unit]={enabled=true,width=240,height=22,scale=1,
  texture='smooth',colorMode='theme',shape='rectangle'}
 if self.RefreshAppearance then self:RefreshAppearance(unit) end
end
