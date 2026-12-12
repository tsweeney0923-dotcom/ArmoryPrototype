-- Armory Prototype: live informational unit frames, safe alongside Blizzard frames.
local _,ns=...
ns.UnitFramesLive=ns.UnitFramesLive or {}
local U=ns.UnitFramesLive
local units={'player','target','focus','pet'}
local function db()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 ArmoryPrototypeDB.unitFramesLive=ArmoryPrototypeDB.unitFramesLive or {enabled=true,width=220,height=44,scale=1}
 return ArmoryPrototypeDB.unitFramesLive
end
local function enabled()
 return db().enabled and (not ns.ModuleManager or ns.ModuleManager:IsEnabled('UnitFrames'))
end
function U:Build()
 if self.frames then return end
 self.frames={}
 for i,unit in ipairs(units) do
  local f=CreateFrame('Frame','ArmoryLiveUnit'..unit,UIParent)
  f:SetSize(db().width,db().height)
  f:SetPoint('CENTER',UIParent,'CENTER',-320,220-i*58)
  f:SetScale(db().scale)
  local bg=f:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.055,.065,.08,.92)
  local bar=CreateFrame('StatusBar',nil,f)
  bar:SetPoint('TOPLEFT',f,'TOPLEFT',3,-3);bar:SetPoint('BOTTOMRIGHT',f,'BOTTOMRIGHT',-3,3)
  bar:SetStatusBarTexture('Interface\\TargetingFrame\\UI-StatusBar')
  bar:SetMinMaxValues(0,1);bar:SetValue(1);bar:SetStatusBarColor(.22,.58,.38)
  local name=f:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');name:SetPoint('LEFT',f,'LEFT',9,0)
  local hp=f:CreateFontString(nil,'OVERLAY','GameFontNormalSmall');hp:SetPoint('RIGHT',f,'RIGHT',-8,0)
  f.bar=bar;f.name=name;f.hp=hp;f.unit=unit
  f:Hide();self.frames[unit]=f
  if ns.LayoutManager then ns.LayoutManager:Register('UnitFrame'..unit,f) end
 end
end
function U:Update()
 self:Build()
 for _,unit in ipairs(units) do
  local f=self.frames[unit]
  local exists=UnitExists(unit)
  f:SetShown(enabled() and exists and not (InCombatLockdown and InCombatLockdown()))
  if exists then
   local name=UnitName(unit)
   if type(issecretvalue)=='function' and issecretvalue(name) then name=unit end
   f.name:SetText(tostring(name or unit))
   local cur,max=UnitHealth(unit),UnitHealthMax(unit)
   local safe=type(cur)=='number' and type(max)=='number'
   if type(issecretvalue)=='function' then safe=safe and not issecretvalue(cur) and not issecretvalue(max) end
   if safe then safe=max>0 end
   if safe then f.bar:SetMinMaxValues(0,max);f.bar:SetValue(cur);f.hp:SetText(math.floor(cur/max*100)..'%')
   else f.bar:SetMinMaxValues(0,1);f.bar:SetValue(1);f.hp:SetText('') end
  end
 end
end
function U:SetOption(key,value)
 local s=db();if key=='enabled' then s.enabled=value==true
 elseif key=='width' then s.width=math.max(120,math.min(400,tonumber(value) or s.width))
 elseif key=='height' then s.height=math.max(24,math.min(80,tonumber(value) or s.height))
 elseif key=='scale' then s.scale=math.max(.5,math.min(1.5,tonumber(value) or s.scale))
 else return false end
 self:Build()
 for _,f in pairs(self.frames) do f:SetSize(s.width,s.height);f:SetScale(s.scale) end
 self:Update();return true
end
function U:GetSettings() return db() end
local events=CreateFrame('Frame')
for _,e in ipairs({'PLAYER_ENTERING_WORLD','PLAYER_TARGET_CHANGED','PLAYER_FOCUS_CHANGED','UNIT_HEALTH','UNIT_MAXHEALTH','UNIT_NAME_UPDATE','PLAYER_REGEN_ENABLED','PLAYER_REGEN_DISABLED'}) do events:RegisterEvent(e) end
events:SetScript('OnEvent',function() U:Update() end)
