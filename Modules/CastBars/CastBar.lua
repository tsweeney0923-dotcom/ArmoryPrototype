-- Armory Prototype: visual player cast bar.
local _,ns=...
local M=ns.CastBars
if not M then return end
local D=ns.CastBarDiagnostics
M.frames=M.frames or {}
local textures={
 smooth='Interface\\TargetingFrame\\UI-StatusBar',
 flat='Interface\\Buttons\\WHITE8X8',
 gradient='Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar',
}
local function accent()
 if ns.GetAccentColor then return ns.GetAccentColor() end
 return .86,.67,.32
end
function M:RefreshAppearance(unit)
 local f=self.frames[unit];if not f then return end
 local s=self:GetSettings(unit)
 f:SetSize(s.width,s.height)
 f:SetScale(s.scale)
 f.bar:SetStatusBarTexture(textures[s.texture] or textures.smooth)
 local r,g,b=accent()
 if s.colorMode=='class' and RAID_CLASS_COLORS then
  local _,class=UnitClass('player');local c=RAID_CLASS_COLORS[class]
  if c then r,g,b=c.r,c.g,c.b end
 elseif s.colorMode=='custom' then
  local c=s.customColor or {.4,.7,1};r,g,b=c[1],c[2],c[3]
 end
 f.bar:SetStatusBarColor(r,g,b)
 -- Rounded shape is a visual styling option only until a vetted rounded
 -- mask is bundled. Keep the progress bar rectangular and reliable.
end
function M:BuildFrames()
 if self.built then return end
 self.built=true
 for index,unit in ipairs({'player'}) do
  local f=CreateFrame('Frame','ArmoryPrototypeCastBar'..index,UIParent)
  f:SetPoint('CENTER',UIParent,'CENTER',0,-120-(index-1)*48)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  local bg=f:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints()
  bg:SetColorTexture(.04,.05,.07,.88)
  local bar=CreateFrame('StatusBar',nil,f)
  bar:SetAllPoints();bar:SetMinMaxValues(0,1);bar:SetValue(0)
  f.bar=bar
  local text=f:CreateFontString(nil,'OVERLAY','GameFontNormalSmall')
  text:SetPoint('CENTER');f.label=text
  local icon=f:CreateTexture(nil,'OVERLAY')
  icon:SetSize(22,22);icon:SetPoint('RIGHT',f,'LEFT',-5,0);f.icon=icon
  self.frames[unit]=f
  self:RefreshAppearance(unit)
  f:Hide()
  if ns.LayoutManager then ns.LayoutManager:Register('CastBar'..unit,f) end
 end
end
function M:RefreshUnit(unit)
 if unit=='target' or unit=='focus' then
  if D and D.enabled then D:Record('refresh',unit,'native','native') end
  return
 end
 local f=self.frames[unit];if not f then
  if D and D.enabled then D:Record('refresh',unit,nil,'no-frame') end
  return
 end
 local cfg=self:GetSettings(unit)
 if not self:IsEnabled() or not cfg.enabled then
  f.cast=nil;f:Hide()
  local restored=self:UpdateBlizzard(unit,'disabled')
  if D and D.enabled then D:Record('refresh',unit,nil,'disabled') end
  return restored
 end
 local cast,reason=self:ReadCast(unit)
 if not cast then
  local classification=reason
  if D and D.enabled and reason=='idle' and (type(UnitCastingInfo)~='function' or type(UnitChannelInfo)~='function') then classification='unavailable' end
  if f.interrupted and reason=='idle' then
   if D and D.enabled then D:Record('refresh',unit,classification,'interrupted-feedback') end
   return
  end
  if f.lastCast and reason=='idle' then
   if D and D.enabled then D:Record('refresh',unit,classification,'stop-pending') end
   return
  end
  f.cast=nil
  local unavailable=reason=='restricted' or reason=='unavailable'
  local updated=self:UpdateBlizzard(unit,unavailable and 'restricted' or 'idle')
  local lastSafe=unavailable and not updated and InCombatLockdown and InCombatLockdown()
   and self.BlizzardBridge and self.BlizzardBridge.owned and f:IsShown()
  if lastSafe then
   f.castSerial=(f.castSerial or 0)+1;f.lastCast=nil;f.interrupted=nil
  else f:Hide() end
  if D and D.enabled then D:Record('refresh',unit,classification,lastSafe and 'last-safe' or classification) end
  return updated
 end
 -- ============================================================
-- RESTORE NORMAL CAST APPEARANCE
--
-- Every new cast restores its configured appearance before
-- displaying progress. This prevents interruption colors
-- from carrying over to subsequent spells.
-- ============================================================

f.castSerial = (f.castSerial or 0) + 1
f.interrupted = nil
f.lastCast = nil

-- Restore configured texture and color after interruption.
self:RefreshAppearance(unit)

f.cast = cast
 f.label:SetText(cast.name)
 if cast.icon then f.icon:SetTexture(cast.icon);f.icon:Show() else f.icon:Hide() end
 f.bar:SetMinMaxValues(0,cast.finish-cast.start)
 f:Show()
 local owned=self:UpdateBlizzard(unit,'custom')
 if owned==false and not (InCombatLockdown and InCombatLockdown()) then f:Hide() end
 if D and D.enabled then D:Record('refresh',unit,'custom') end
 return owned
end
function M:RefreshAll()
 if not self.built then return end
 local playerResult
 for _,unit in ipairs(self.units) do
  local result=self:RefreshUnit(unit)
  if unit=='player' then playerResult=result end
 end
 return playerResult
end
local timer=CreateFrame('Frame')
timer:SetScript('OnUpdate',function(_,elapsed)
 if not M:IsEnabled() then return end
 for _,unit in ipairs(M.units) do
  local f=M.frames[unit]
  if f and f:IsShown() and f.cast then
   local now=GetTime()
   local c=f.cast
   local progress=math.max(0,math.min(c.finish-c.start,now-c.start))
   if c.channel then progress=(c.finish-c.start)-progress end
   f.bar:SetValue(progress)
   if now>=c.finish+.1 then M:EndCast(unit) end
  end
 end
end)
