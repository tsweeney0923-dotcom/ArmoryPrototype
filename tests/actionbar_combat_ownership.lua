local frames,byName={},{}
local combat,secure,special=false,false,false
local primaryKey,forms='1',0
local registrations={}
local ns={}
ArmoryPrototypeDB={modules={ActionBars=true},actionBars={
 bars={[1]={enabled=true,buttons=12,perRow=12,spacing=4,scale=1}},
 stanceBar={enabled=false},
}}
InCombatLockdown=function() return combat end
GetNumShapeshiftForms=function() return forms end
GetShapeshiftFormInfo=function() return 123,true,true,456 end
C_Spell={GetSpellName=function() return 'Example form' end}
GetBindingKey=function(command)
 if command=='ACTIONBUTTON1' then return primaryKey,'SHIFT-1' end
 return 'KEY-'..command
end
GetActionTexture=function(slot) return 'texture-'..slot end
PickupAction=function() error('initialization must not move player actions') end
PlaceAction=function() error('initialization must not move player actions') end
GameTooltip={
 SetOwner=function(self,owner) self.owner=owner end,
 GetOwner=function(self) return self.owner end,
 SetAction=function(self,slot) self.slot=slot end,
 Show=function(self) self.shown=true end,
 Hide=function(self) self.shown=false end,
 IsShown=function(self) return self.shown end,
}
C_ActionBar={
 GetVehicleBarIndex=function() return 12 end,
 GetOverrideBarIndex=function() return 14 end,
 GetTempShapeshiftBarIndex=function() return 13 end,
}
hooksecurefunc=function() error('action-bar ownership must not install native visibility hooks') end

local methods={}
local function frame(parent,name,template)
 local f=setmetatable({parent=parent,name=name,template=template,shown=true,
  attributes={},scripts={},events={},drivers={},refs={},bindings={},scale=1}, {__index=methods})
 frames[#frames+1]=f
 if name then byName[name]=f end
 return f
end
function methods:RegisterEvent(event) self.events[event]=true end
function methods:SetScript(name,callback) self.scripts[name]=callback end
function methods:HookScript() end
function methods:GetName() return self.name end
function methods:GetParent() return self.parent end
function methods:SetParent(parent)
 assert(not combat or secure,'insecure protected reparent during combat')
 self.parent=parent
end
function methods:SetSize() assert(not combat or secure) end
function methods:SetScale(value) assert(not combat or secure);self.scale=value end
function methods:GetEffectiveScale() return self.scale end
function methods:GetCenter() return 0,0 end
function methods:ClearAllPoints() assert(not combat or secure) end
function methods:SetPoint() assert(not combat or secure) end
function methods:SetShown(value) assert(not combat or secure or self.isRegion);self.shown=value end
function methods:Show() self:SetShown(true) end
function methods:Hide() self:SetShown(false) end
function methods:IsShown() return self.shown end
function methods:IsVisible()
 return self.shown and (not self.parent or not self.parent.IsVisible or self.parent:IsVisible())
end
function methods:SetAttribute(key,value)
 assert(not combat or secure,'insecure protected attribute change during combat')
 self.attributes[key]=value
 if self.scripts.OnAttributeChanged then self.scripts.OnAttributeChanged(self,key,value) end
end
function methods:GetAttribute(key) return self.attributes[key] end
function methods:SetFrameRef(key,value) self.refs[key]=value end
function methods:GetFrameRef(key) return self.refs[key] end
function methods:ClearBindings()
 assert(not combat or secure,'insecure binding clear during combat')
 self.bindings={};self.bindingClicks={}
end
function methods:SetBindingClick(_,key,name,click)
 assert(not combat or secure,'insecure binding change during combat')
 self.bindings[key]=name;self.bindingClicks[key]=click
end
function methods:RegisterForClicks() end
function methods:RegisterForDrag() end
function methods:SetFrameStrata() end
function methods:SetMovable() end
function methods:SetClampedToScreen() end
function methods:SetAllPoints() end
function methods:SetColorTexture() end
function methods:SetTexture(value) self.texture=value end
function methods:SetTexCoord() end
function methods:SetVertexColor() end
function methods:SetText() end
function methods:SetTextColor() end
function methods:SetJustifyH() end
function methods:SetPushedTexture() end
function methods:SetHideCountdownNumbers() end
function methods:SetCountdownFont() end
function methods:Clear() end
function methods:CreateTexture() local r=frame(self);r.isRegion=true;return r end
function methods:CreateFontString() local r=frame(self);r.isRegion=true;return r end
UIParent=frame(nil,'UIParent')
CreateFrame=function(_,name,parent,template) return frame(parent,name,template) end
MainActionBar=frame(UIParent,'MainActionBar')
MultiBarBottomLeft=frame(UIParent,'MultiBarBottomLeft')
MultiBarBottomRight=frame(UIParent,'MultiBarBottomRight')
MultiBarRight=frame(UIParent,'MultiBarRight')
MultiBarLeft=frame(UIParent,'MultiBarLeft')
MultiBar5=frame(UIParent,'MultiBar5')
MultiBar6=frame(UIParent,'MultiBar6')
MultiBar7=frame(UIParent,'MultiBar7')
StanceBar=frame(UIParent,'StanceBar')

local function runSnippet(f,body,state)
 local fn=assert(loadstring('return function(self,newstate)\n'..body..'\nend'))()
 local wasSecure=secure
 secure=true
 local ok,err=pcall(fn,f,state)
 secure=wasSecure
 assert(ok,err)
end
local function applyState(f,state)
 if state=='visibility' then
  local isNative=f.name=='ArmoryPrototypeNativeActionBarOwner'
  local wasSecure=secure
  secure=true
  f:SetShown(isNative and special or not isNative and not special)
  secure=wasSecure
 elseif state=='armorymode' then
  local mode=special and 'native' or 'custom'
  local wasSecure=secure
  secure=true
  f:SetAttribute('state-armorymode',mode)
  secure=wasSecure
  runSnippet(f,f:GetAttribute('_onstate-armorymode'),mode)
 end
end
RegisterStateDriver=function(f,state,condition)
 assert(not combat,'driver registered in combat')
 assert(not f.drivers[state],'duplicate state driver registration')
 f.drivers[state]=condition
 registrations[state]=(registrations[state] or 0)+1
 if state=='page' then f:SetAttribute('state-page',1) else applyState(f,state) end
end
UnregisterStateDriver=function(f,state)
 assert(not combat,'driver unregistered in combat')
 f.drivers[state]=nil
end
SecureHandlerExecute=function(f,body)
 assert(not combat,'insecure secure-handler execution in combat')
 runSnippet(f,body)
end
SecureHandlerWrapScript=function(button,script,header,body)
 assert(not combat and script=='OnClick' and header.template=='SecureHandlerStateTemplate')
 button.clickWrapper=body
end
local function changeSpecial(value)
 special=value
 for _,f in ipairs(frames) do
  for state in pairs(f.drivers) do if state~='page' then applyState(f,state) end end
 end
end
local function event(name)
 for _,f in ipairs(frames) do
  if f.events[name] and f.scripts.OnEvent then f.scripts.OnEvent(f,name) end
 end
end
assert(loadfile('Core/ModuleManager.lua'))('ArmoryPrototype',ns)
assert(loadfile('Modules/ActionBars/ActionBars.lua'))('ArmoryPrototype',ns)
local bars,modules=ns.ActionBars,ns.ModuleManager
bars:Initialize()
local nativeOwner=byName.ArmoryPrototypeNativeActionBarOwner
local bindingOwner=byName.ArmoryPrototypeBindingOwner
local custom=bars.frames[1]
assert(nativeOwner and bindingOwner and custom and custom:IsVisible())
assert(not MainActionBar:IsVisible() and MainActionBar:GetParent()==nativeOwner)
assert(MultiBarBottomLeft:IsVisible(),'an unowned native bar must remain available')
assert(bindingOwner.bindings['1']=='ArmoryPrototypeBar1Button1'
 and bindingOwner.bindings['SHIFT-1']=='ArmoryPrototypeBar1Button1')
assert(bindingOwner.bindingClicks['1']=='ArmoryKeybind'
 and bindingOwner.bindingClicks['SHIFT-1']=='ArmoryKeybind',
 'ordinary and modified action keybinds must use the secure keybind click route')
assert(custom.buttons[1].template=='SecureActionButtonTemplate'
 and custom.buttons[1]:GetAttribute('type')=='action'
 and custom.buttons[1]:GetAttribute('action')==1)
assert(custom.drivers.page:find('[vehicleui] 12',1,true)
 and custom.drivers.page:find('[overridebar] 14',1,true)
 and custom.drivers.page:find('[possessbar] 12',1,true))
assert(custom.drivers.page:find('[bar:2] 2',1,true)<custom.drivers.page:find('[bonusbar:1] 7',1,true))
for _,condition in ipairs({'petbattle','vehicleui','overridebar','possessbar'}) do
 assert(nativeOwner.drivers.visibility:find('['..condition..']',1,true)
  and custom.drivers.visibility:find('['..condition..']',1,true)
  and bindingOwner.drivers.armorymode:find('['..condition..']',1,true))
end
local page=custom:GetAttribute('_onstate-page')
local function changePage(value)
 local wasSecure=secure
 secure=true
 custom:SetAttribute('state-page',tonumber(value))
 secure=wasSecure
 runSnippet(custom,page,value)
end
changePage('3')
assert(custom.buttons[1]:GetAttribute('action')==25 and custom.buttons[12]:GetAttribute('action')==36)
assert(custom.buttons[1].icon.texture=='texture-25')
custom.buttons[1].scripts.OnEnter(custom.buttons[1])
assert(GameTooltip.slot==25)
changePage('1')

local initialVisibility=registrations.visibility
bars:Initialize()
bars:Refresh()
assert(registrations.visibility==initialVisibility and registrations.page==1,
 'reconciliation must not register duplicate visibility or paging drivers')
forms=1
assert(bars:SetStanceOption('enabled',true))
assert(bars.stanceFrame.buttons[1]:GetAttribute('type')=='spell' and not StanceBar:IsVisible())
assert(bindingOwner.bindingClicks['KEY-SHAPESHIFTBUTTON1']=='LeftButton',
 'stance bindings must keep their existing click route')
combat=true
local secureClick=assert(loadstring('return function(self,button,down)\n'
 ..custom.buttons[1].clickWrapper..'\nend'))()
secure=true
assert(secureClick(custom.buttons[1],'LeftButton',true)==nil
 and custom.buttons[1]:GetAttribute('useOnKeyDown')==false)
assert(secureClick(custom.buttons[1],'ArmoryKeybind',true)=='LeftButton'
 and custom.buttons[1]:GetAttribute('useOnKeyDown')==nil)
secure=false
secure=true
MainActionBar:Show()
secure=false
assert(not MainActionBar:IsVisible(),'native Show must not escape the hidden parent in combat')
event('ACTIONBAR_SLOT_CHANGED')
event('ACTIONBAR_PAGE_CHANGED')
event('UPDATE_SHAPESHIFT_FORM')
changePage('4')
assert(custom.buttons[1]:GetAttribute('action')==37,'secure paging must work in combat')
assert(custom.buttons[1].icon.texture=='texture-37')
assert(GameTooltip.slot==37,'an open tooltip must follow secure paging')
changePage('1')
assert(bars:SetOption(1,'buttons',8))
assert(custom.buttons[12]:IsShown(),'combat configuration must be deferred')
primaryKey='2'
event('UPDATE_BINDINGS')
assert(bindingOwner.bindings['1'] and not bindingOwner.bindings['2'],
 'binding updates must be deferred during combat')
assert(modules:SetEnabled('ActionBars',false))
assert(modules:IsEnabled('ActionBars'),'module ownership changes must be deferred')
assert(modules:SetEnabled('ActionBars',true))
for _,condition in ipairs({'petbattle','vehicleui','overridebar','possessbar'}) do
 changeSpecial(true)
 assert(not custom:IsVisible() and MainActionBar:IsVisible() and StanceBar:IsVisible(),
  condition..' fallback must expose native bars and hide custom bars')
 assert(not next(bindingOwner.bindings),'native special states must reclaim normal bindings')
 changeSpecial(false)
 assert(custom:IsVisible() and not MainActionBar:IsVisible() and not StanceBar:IsVisible())
 assert(bindingOwner.bindings['1']=='ArmoryPrototypeBar1Button1')
end
combat=false
event('PLAYER_REGEN_ENABLED')
assert(modules:IsEnabled('ActionBars') and not custom.buttons[12]:IsShown())
assert(bindingOwner.bindings['2']=='ArmoryPrototypeBar1Button1' and not bindingOwner.bindings['1'])
primaryKey='1'
event('UPDATE_BINDINGS')
assert(MainActionBar:IsVisible(),'partial replacement must retain native access to the other buttons')
assert(bars:SetOption(1,'buttons',12))
assert(not MainActionBar:IsVisible(),'a complete replacement must reacquire native ownership')

modules:ApplyProfilePreferences({ActionBars=false})
assert(not custom:IsVisible() and MainActionBar:GetParent()==UIParent and MainActionBar:IsVisible())
assert(not next(bindingOwner.bindings),'disabling must restore native keybindings')
changeSpecial(true)
changeSpecial(false)
assert(not custom:IsVisible(),'disabled custom bars must not reappear after a secure state transition')
modules:ApplyProfilePreferences({ActionBars=true})
assert(custom:IsVisible() and not MainActionBar:IsVisible())
assert(bindingOwner.bindings['1']=='ArmoryPrototypeBar1Button1')
assert(custom.buttons[1]:GetAttribute('action')==1,'profile transitions must preserve action slots')

local nativeBars={MainActionBar,MultiBarBottomLeft,MultiBarBottomRight,MultiBarRight,
 MultiBarLeft,MultiBar5,MultiBar6,MultiBar7}
local pages={1,6,5,3,4,13,14,15}
local prefixes={'ACTIONBUTTON','MULTIACTIONBAR1BUTTON','MULTIACTIONBAR2BUTTON',
 'MULTIACTIONBAR3BUTTON','MULTIACTIONBAR4BUTTON','MULTIACTIONBAR5BUTTON',
 'MULTIACTIONBAR6BUTTON','MULTIACTIONBAR7BUTTON'}
for index=1,8 do
 if index>1 then assert(bars:SetOption(index,'enabled',true)) end
 local bar=bars.frames[index]
 assert(nativeBars[index]:GetParent()==nativeOwner and not nativeBars[index]:IsVisible())
 for i=1,12 do
  local button=bar.buttons[i]
  assert(button.clickWrapper,'every action button must install the secure mouse-timing wrapper')
  local slot=(pages[index]-1)*12+i
  assert(button:GetAttribute('type')=='action' and button:GetAttribute('action')==slot)
  assert(button.icon.texture=='texture-'..slot)
  button.scripts.OnEnter(button)
  assert(GameTooltip.owner==button and GameTooltip.slot==slot and GameTooltip.shown)
  local key=index==1 and i==1 and '1' or 'KEY-'..prefixes[index]..i
  assert(bindingOwner.bindings[key]==button:GetName())
 end
end

combat=true
for index=1,8 do
 secure=true
 nativeBars[index]:Show()
 secure=false
 assert(not nativeBars[index]:IsVisible(),'native bar must remain hidden in combat')
end
changeSpecial(true)
for index=1,8 do
 assert(nativeBars[index]:IsVisible() and not bars.frames[index]:IsVisible())
end
assert(not next(bindingOwner.bindings))
changeSpecial(false)
for index=1,8 do
 assert(not nativeBars[index]:IsVisible() and bars.frames[index]:IsVisible())
end
combat=false
event('PLAYER_REGEN_ENABLED')

assert(bars:SetOption(3,'buttons',8))
assert(MultiBarBottomRight:IsVisible() and not bindingOwner.bindings['KEY-MULTIACTIONBAR2BUTTON9'])
assert(bindingOwner.bindings['KEY-MULTIACTIONBAR2BUTTON8']=='ArmoryPrototypeBar3Button8')
assert(bars:SetOption(3,'buttons',12))
assert(not MultiBarBottomRight:IsVisible()
 and bindingOwner.bindings['KEY-MULTIACTIONBAR2BUTTON9']=='ArmoryPrototypeBar3Button9')

local mismatched=bars.frames[4].buttons[7]
mismatched:SetAttribute('action',999)
bars:RefreshBar(4)
assert(MultiBarRight:GetParent()==UIParent and MultiBarRight:IsVisible(),
 'a mismatched native bar must remain available')
assert(not bindingOwner.bindings['KEY-MULTIACTIONBAR3BUTTON7'],
 'a mismatched button must not receive the native binding')
assert(bindingOwner.bindings['KEY-MULTIACTIONBAR3BUTTON6']=='ArmoryPrototypeBar4Button6')
mismatched:SetAttribute('action',31)
bars:RefreshBar(4)
assert(MultiBarRight:GetParent()==nativeOwner and not MultiBarRight:IsVisible())
assert(bindingOwner.bindings['KEY-MULTIACTIONBAR3BUTTON7']=='ArmoryPrototypeBar4Button7')
mismatched:SetAttribute('type','spell')
bars:RefreshBar(4)
assert(MultiBarRight:IsVisible() and not bindingOwner.bindings['KEY-MULTIACTIONBAR3BUTTON7'])
mismatched:SetAttribute('type','action')
bars:RefreshBar(4)
assert(not MultiBarRight:IsVisible())

custom.buttons[1]:SetAttribute('action',13)
bars:RefreshBar(1)
assert(MainActionBar:IsVisible() and not bindingOwner.bindings['1'],
 'the first button must agree with the secure page, not infer a new page')
custom.buttons[1]:SetAttribute('action',1)
bars:RefreshBar(1)
assert(not MainActionBar:IsVisible() and bindingOwner.bindings['1'])
custom.buttons[2].scripts.OnEnter(custom.buttons[2])
assert(GameTooltip.slot==2 and GameTooltip.shown)
custom.buttons[2]:SetAttribute('action',nil)
assert(not GameTooltip.shown,'an invalid secure slot must close its tooltip')
bars:RefreshBar(1)
assert(MainActionBar:GetParent()==UIParent and MainActionBar:IsVisible())
assert(not bindingOwner.bindings['KEY-ACTIONBUTTON2'] and not custom.buttons[2].icon:IsShown())
GameTooltip.slot=nil
custom.buttons[2].scripts.OnEnter(custom.buttons[2])
assert(GameTooltip.slot==nil,'an invalid secure slot must not display a different tooltip')
custom.buttons[2]:SetAttribute('action',2)
bars:RefreshBar(1)
assert(MainActionBar:GetParent()==nativeOwner and not MainActionBar:IsVisible())
modules:ApplyProfilePreferences({ActionBars=false})
for index=1,8 do
 assert(nativeBars[index]:GetParent()==UIParent and nativeBars[index]:IsVisible())
 assert(not bars.frames[index]:IsVisible())
end
assert(not next(bindingOwner.bindings))
local reloaded={}
assert(loadfile('Core/ModuleManager.lua'))('ArmoryPrototype',reloaded)
assert(loadfile('Modules/ActionBars/ActionBars.lua'))('ArmoryPrototype',reloaded)
assert(not reloaded.ActionBars:Initialize())
assert(MainActionBar:GetParent()==UIParent and MainActionBar:IsVisible(),
 'disabled reload must leave native bars active')
assert(reloaded.ModuleManager:SetEnabled('ActionBars',true))
assert(reloaded.ActionBars.frames[1] and not MainActionBar:IsVisible(),
 'enabling after a disabled reload must establish ownership')
for index=1,8 do
 assert(reloaded.ActionBars.frames[index].buttons[12]:GetAttribute('action')==pages[index]*12)
 assert(nativeBars[index]:GetParent():GetName()=='ArmoryPrototypeNativeActionBarOwner')
end
print('Action-bar secure ownership tests passed (mocked).')
