-- Armory Prototype: optional secure action-bar prototype.
-- Does not replace or hide Blizzard bars; starts disabled until explicitly enabled.
local _,ns=...
ns.ActionBars=ns.ActionBars or {}
local A=ns.ActionBars
local function cfg()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 ArmoryPrototypeDB.actionBars=ArmoryPrototypeDB.actionBars or {enabled=false,buttons=12,perRow=12,spacing=4,scale=1}
 return ArmoryPrototypeDB.actionBars
end
local function combat() return InCombatLockdown and InCombatLockdown() end
local function moduleEnabled()
 return not ns.ModuleManager or ns.ModuleManager:IsEnabled('ActionBars')
end
function A:Initialize()
 if not moduleEnabled() or not cfg().enabled then return false end
 if self.frame then return end
 if combat() then return end
 local f=CreateFrame('Frame','ArmoryPrototypeActionBar1',UIParent,'SecureHandlerStateTemplate')
 f:SetPoint('BOTTOM',UIParent,'BOTTOM',0,170)
 f.buttons={}
 for i=1,12 do
  local b=CreateFrame('CheckButton','ArmoryPrototypeActionButton'..i,f,'SecureActionButtonTemplate')
  b:SetAttribute('type','action');b:SetAttribute('action',i)
  b:SetSize(36,36)
  f.buttons[i]=b
 end
 self.frame=f
 self:Refresh()
 if ns.LayoutManager then ns.LayoutManager:Register('ActionBar1',f) end
end
function A:Refresh()
 if not moduleEnabled() then
  if self.frame and not combat() then self.frame:Hide() end
  return false
 end
 if not self.frame or combat() then return false end
 local s=cfg();local count=math.max(1,math.min(12,tonumber(s.buttons) or 12))
 local per=math.max(1,math.min(count,tonumber(s.perRow) or 12))
 local gap=math.max(0,math.min(20,tonumber(s.spacing) or 4))
 local rows=math.ceil(count/per)
 self.frame:SetSize(per*(36+gap)-gap,rows*(36+gap)-gap)
 self.frame:SetScale(math.max(.5,math.min(1.5,tonumber(s.scale) or 1)))
 for i,b in ipairs(self.frame.buttons) do
  b:ClearAllPoints()
  b:SetPoint('TOPLEFT',self.frame,'TOPLEFT',((i-1)%per)*(36+gap),-math.floor((i-1)/per)*(36+gap))
  b:SetShown(i<=count)
 end
 self.frame:SetShown(s.enabled==true)
 return true
end
function A:SetOption(key,value)
 if not moduleEnabled() then return false,'Enable Action Bars in Modules and reload first.' end
 if combat() then return false,'Unavailable in combat.' end
 local s=cfg()
 if key=='enabled' then s.enabled=value==true
 elseif key=='buttons' or key=='perRow' or key=='spacing' or key=='scale' then
  if type(value)~='number' then return false end
  s[key]=value
 else return false end
 self:Initialize();self:Refresh();return true
end
local events=CreateFrame('Frame')
events:RegisterEvent('PLAYER_LOGIN')
events:SetScript('OnEvent',function()
 if moduleEnabled() and cfg().enabled then A:Initialize() end
end)
