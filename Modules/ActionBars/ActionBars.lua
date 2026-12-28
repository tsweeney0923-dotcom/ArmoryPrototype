-- Armory Prototype: secure action bars 1-8 and stance bar.
-- Keeps Bar 1 paging, Blizzard binding labels, and custom bar configuration.
local _,ns=...
ns.ActionBars=ns.ActionBars or {}
local A=ns.ActionBars
A.BAR_COUNT=8
A.MAX_STANCE_BUTTONS=10
A.BAR_NAMES={ [1]='Bar 1 (Main)',[2]='Bar 2',[3]='Bar 3',[4]='Bar 4',
 [5]='Bar 5',[6]='Bar 6',[7]='Bar 7',[8]='Bar 8' }
A.frames=A.frames or {}
local BINDING_PREFIXES={'ACTIONBUTTON','MULTIACTIONBAR1BUTTON','MULTIACTIONBAR2BUTTON',
 'MULTIACTIONBAR3BUTTON','MULTIACTIONBAR4BUTTON','MULTIACTIONBAR5BUTTON',
 'MULTIACTIONBAR6BUTTON','MULTIACTIONBAR7BUTTON'}
local BLIZZARD_BARS={
 {name='MainActionBar',index=1},
 {name='MultiBarBottomLeft',index=2,page=6},{name='MultiBarBottomRight',index=3,page=5},
 {name='MultiBarRight',index=4,page=3},{name='MultiBarLeft',index=5,page=4},
 {name='MultiBar5',index=6,page=13},{name='MultiBar6',index=7,page=14},
 {name='MultiBar7',index=8,page=15},
 {name='StanceBar',stance=true},
}
local BLIZZARD_BAR_POSITIONS={'MainActionBar','MultiBarBottomLeft','MultiBarBottomRight',
 'MultiBarRight','MultiBarLeft','MultiBar5','MultiBar6','MultiBar7'}
local nativeParents={}
local nativeOwner
local bindingOwner
local ownershipWarning=false
local mismatchWarnings={}
local pendingBlizzUpdate=false
local pendingBarRefresh=false
local NATIVE_VISIBILITY='[petbattle][vehicleui][overridebar][possessbar] show; hide'
local CUSTOM_VISIBILITY='[petbattle][vehicleui][overridebar][possessbar] hide; show'
local BINDING_MODE='[petbattle][vehicleui][overridebar][possessbar] native; custom'
local BINDING_SNIPPET=[[
 self:ClearBindings()
 if self:GetAttribute('state-armorymode') ~= 'custom' then return end
 local count = self:GetAttribute('armory-count') or 0
 for i = 1, count do
  local key = self:GetAttribute('armory-key-'..i)
  local button = self:GetAttribute('armory-button-'..i)
  local click = self:GetAttribute('armory-click-'..i) or 'LeftButton'
  if key and button then self:SetBindingClick(false, key, button, click) end
 end
]]
-- Mouse clicks use release timing; binding clicks retain the player's key-down setting.
local ACTION_CLICK_SNIPPET=[[
 if button == 'ArmoryKeybind' then
  self:SetAttribute('useOnKeyDown',nil)
  return 'LeftButton'
 end
 self:SetAttribute('useOnKeyDown',false)
]]
local dragSafetyWarning=false
local function combat() return type(InCombatLockdown)~='function' or InCombatLockdown() end
local function moduleEnabled() return not ns.ModuleManager or ns.ModuleManager:IsEnabled('ActionBars') end
local function DefaultBarConfig() return {enabled=false,buttons=12,perRow=12,spacing=4,scale=1} end
local function DefaultStanceConfig() return {enabled=false,perRow=10,spacing=4,scale=1} end
function A:GetDefaultBarLayout(index)
 local c=DefaultBarConfig()
 c.enabled=index==1
 return c
end
function A:GetDefaultStanceLayout()
 local c=DefaultStanceConfig()
 c.enabled=nil
 return c
end
local function BlizzardBarCenter(index)
 local frame=_G[BLIZZARD_BAR_POSITIONS[index]]
 if not frame or type(frame.GetCenter)~='function' or type(frame.GetEffectiveScale)~='function' then return nil end
 local x,y=frame:GetCenter()
 local ux,uy=UIParent:GetCenter()
 local scale=frame:GetEffectiveScale()
 local parentScale=UIParent:GetEffectiveScale()
 if type(issecretvalue)=='function' and
  (issecretvalue(x) or issecretvalue(y) or issecretvalue(ux) or issecretvalue(uy)
   or issecretvalue(scale) or issecretvalue(parentScale)) then return nil end
 if type(x)~='number' or type(y)~='number' or type(ux)~='number' or type(uy)~='number'
  or type(scale)~='number' or type(parentScale)~='number' or scale<=0 or parentScale<=0 then return nil end
 return (x*scale-ux*parentScale)/parentScale,(y*scale-uy*parentScale)/parentScale
end
function A:GetRootConfig()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 ArmoryPrototypeDB.actionBars=ArmoryPrototypeDB.actionBars or {}
 local root=ArmoryPrototypeDB.actionBars
 if root.hideBlizzardBars==nil then root.hideBlizzardBars=false end
 if root.userDisabledBlizzHide==nil then root.userDisabledBlizzHide=false end
 return root
end
function A:GetBarConfig(index)
 index=math.max(1,math.min(self.BAR_COUNT,tonumber(index) or 1))
 local root=self:GetRootConfig()
 if type(root.bars)~='table' then
  root.bars={}
  if root.enabled~=nil or root.buttons~=nil or root.perRow~=nil then
   root.bars[1]={enabled=root.enabled==true,buttons=tonumber(root.buttons) or 12,
    perRow=tonumber(root.perRow) or 12,spacing=tonumber(root.spacing) or 4,scale=tonumber(root.scale) or 1}
   root.enabled,root.buttons,root.perRow,root.spacing,root.scale=nil,nil,nil,nil,nil
  end
 end
 if type(root.bars[index])~='table' then root.bars[index]=DefaultBarConfig() end
 return root.bars[index]
end
function A:GetStanceConfig()
 local root=self:GetRootConfig()
 if type(root.stanceBar)~='table' then root.stanceBar=DefaultStanceConfig() end
 return root.stanceBar
end
local function usableBar(self,index)
 local cfg=self:GetBarConfig(index)
 local frame=self.frames[index]
 if not cfg.enabled or not frame or not frame.buttons or not frame._armoryVisibilityRegistered then return false end
 for i=1,12 do
  local button=frame.buttons[i]
  if not button or not button:IsShown() or not button.GetAttribute then return false end
  local kind=button:GetAttribute('type')
  if type(issecretvalue)=='function' and issecretvalue(kind) then return false end
  if kind~='action' then return false end
 end
 return true
end
local function usableStance(self)
 local frame=self.stanceFrame
 if not self:GetStanceConfig().enabled or not frame or not frame._armoryVisibilityRegistered then return false end
 local found=false
 for _,button in ipairs(frame.buttons or {}) do
  if button:IsShown() then
   local kind,spell=button:GetAttribute('type'),button:GetAttribute('spell')
   if type(issecretvalue)=='function' and (issecretvalue(kind) or issecretvalue(spell)) then return false end
   if kind~='spell' or type(spell)~='string' or spell=='' then return false end
   found=true
  end
 end
 return found
end
local function mappedSlot(self,index,buttonIndex)
 local entry,frame=BLIZZARD_BARS[index],self.frames[index]
 if not entry or not frame or not frame.buttons then return nil end
 local page=entry.page
 if not page then
  if not frame._armoryPagingRegistered or not frame.GetAttribute then return nil end
  page=frame:GetAttribute('state-page')
  if type(issecretvalue)=='function' and issecretvalue(page) then return nil end
  if type(page)~='number' or page<1 or page%1~=0 then return nil end
 end
 return (page-1)*12+buttonIndex
end
local function buttonMatchesSlot(self,index,buttonIndex)
 local frame=self.frames[index]
 local button=frame and frame.buttons and frame.buttons[buttonIndex]
 local expected=mappedSlot(self,index,buttonIndex)
 if not button or not button.GetAttribute or not expected then return false end
 local slot,kind=button:GetAttribute('action'),button:GetAttribute('type')
 if type(issecretvalue)=='function' and (issecretvalue(slot) or issecretvalue(kind)) then return false end
 return kind=='action' and type(slot)=='number' and slot==expected
end
local function replacesNative(self,entry)
 if not entry.index or not usableBar(self,entry.index) then return false end
 for i=1,12 do
  if not buttonMatchesSlot(self,entry.index,i) then return false end
 end
 return true
end
function A:HasUsableReplacement()
 if not moduleEnabled() then return false end
 for i=1,self.BAR_COUNT do
  if usableBar(self,i) then return true end
 end
 return false
end
function A:ShouldHideBlizzardBars()
 if not moduleEnabled() then return false end
 return self:HasUsableReplacement() or usableStance(self)
end
function A:ApplyBlizzardBarVisibility()
 if combat() then pendingBlizzUpdate=true return false end
 if self:ShouldHideBlizzardBars() and not nativeOwner then
  if type(RegisterStateDriver)~='function' or type(SecureHandlerExecute)~='function'
   or not bindingOwner then
   if not ownershipWarning then
    print('Armory Action Bars: secure ownership is unavailable; Blizzard bars were retained.')
    ownershipWarning=true
   end
   return false
  end
  nativeOwner=CreateFrame('Frame','ArmoryPrototypeNativeActionBarOwner',UIParent,'SecureHandlerStateTemplate')
  nativeOwner:SetAllPoints(UIParent)
  nativeOwner:Hide()
  RegisterStateDriver(nativeOwner,'visibility',NATIVE_VISIBILITY)
  ownershipWarning=false
 end
 for _,entry in ipairs(BLIZZARD_BARS) do
  local bar=_G[entry.name]
  if bar then
   local replacement=entry.index and usableBar(self,entry.index)
   local custom=entry.index and self.frames[entry.index]
   local partial=moduleEnabled() and custom and self:GetBarConfig(entry.index).enabled
    and custom._armoryVisibilityRegistered and not replacement
   local mismatch=entry.index and moduleEnabled() and replacement and not replacesNative(self,entry)
   if (partial or mismatch) and not mismatchWarnings[entry.name] then
    local reason=partial and 'Armory does not expose all 12 buttons' or 'its slot mapping cannot be verified'
    print('Armory Action Bars: '..entry.name..' retained; '..reason..'.')
    mismatchWarnings[entry.name]=true
   elseif not partial and not mismatch then
    mismatchWarnings[entry.name]=nil
   end
   local replace=moduleEnabled() and (entry.stance
    and usableStance(self)
    or replacesNative(self,entry))
   local original=nativeParents[bar]
   if replace and nativeOwner then
    local parent=bar:GetParent()
    if parent~=nativeOwner then
     if not parent then error('Armory Action Bars: native bar parent unavailable: '..entry.name) end
     nativeParents[bar]=parent
     bar:SetParent(nativeOwner)
    end
   elseif original then
    if bar:GetParent()==nativeOwner then bar:SetParent(original) end
    nativeParents[bar]=nil
   end
  end
 end
 for bar,original in pairs(nativeParents) do
  local current=bar:GetName()
  local retained=false
  for _,entry in ipairs(BLIZZARD_BARS) do
   if entry.name==current and _G[entry.name]==bar then retained=true;break end
  end
  if not retained then
   if bar:GetParent()==nativeOwner then bar:SetParent(original) end
   nativeParents[bar]=nil
  end
 end
 return true
end
function A:SetHideBlizzardBars(hide)
 if not hide then
  return self:ApplyBlizzardBarVisibility()
 end
 if combat() then return false,'Cannot change Blizzard bar visibility in combat.' end
 if not self:HasUsableReplacement() then
  self:ApplyBlizzardBarVisibility()
  return false,'Enable a functional Armory action bar before hiding Blizzard bars.'
 end
 return self:ApplyBlizzardBarVisibility()
end
local function FormatHotkey(key)
 if type(key)~='string' or key=='' then return '' end
 key=key:upper()
 for a,b in pairs({['SHIFT%-']='S-',['CTRL%-']='C-',['ALT%-']='A-',
  MOUSEWHEELUP='MWU',MOUSEWHEELDOWN='MWD',NUMPAD='N',PAGEUP='PU',PAGEDOWN='PD',
  SPACEBAR='Spc',BACKSPACE='BS',DELETE='Del',INSERT='Ins',HOME='Hm',['END']='End'}) do
  key=key:gsub(a,b)
 end
 return key:gsub('BUTTON(%d+)','M%1')
end
local function UpdateButtonHotkey(b)
 if not b or not b.hotkey then return end
 local cmd=b.isStance and ('SHAPESHIFTBUTTON'..tostring(b.buttonIndex or 1))
  or ((BINDING_PREFIXES[b.barIndex or 1] or 'ACTIONBUTTON')..tostring(b.buttonIndex or 1))
 local key=type(GetBindingKey)=='function' and GetBindingKey(cmd) or nil
 b.hotkey:SetText(FormatHotkey(key))
end
local function ActiveSlot(b)
 local attr=b and b.GetAttribute and b:GetAttribute('action')
 if (type(issecretvalue)=='function' and issecretvalue(attr))
  or type(attr)~='number' or attr<1 or attr%1~=0 then
  if b and not b._armoryInvalidSlot then
   print('Armory Action Bars: Cannot determine the active action slot.')
   b._armoryInvalidSlot=true
  end
  return nil
 end
 b._armoryInvalidSlot=nil
 return attr
end
local function DragActionSlot(button)
 local slot=button:GetAttribute('action')
 if (type(issecretvalue)=='function' and issecretvalue(slot))
  or type(slot)~='number' or slot<=0 or slot%1~=0 then
  print('Armory Action Bars: Cannot determine the active action slot.')
  return nil
 end
 return slot
end
 local UpdateButtonVisual
local function StartActionDrag(button)
 if combat() then return end
 if not Settings or type(Settings.GetValue)~='function' then
  print('Armory Action Bars: Action bar lock setting is unavailable.')
  return
 end
 local locked=Settings.GetValue('lockActionBars')
 if (type(issecretvalue)=='function' and issecretvalue(locked)) or type(locked)~='boolean' then
  print('Armory Action Bars: Cannot determine whether action bars are locked.')
  return
 end
 if locked then
  if type(IsModifiedClick)~='function' then
   print('Armory Action Bars: Action pickup modifier is unavailable.')
   return
  end
  if not IsModifiedClick('PICKUPACTION') then return end
 end
 local slot=DragActionSlot(button)
 if not slot then return end
 if type(PickupAction)~='function' then
  print('Armory Action Bars: Action pickup is unavailable.')
  return
 end
 local copy=type(IsAnyIconSelectorPopupFrameShown)=='function' and IsAnyIconSelectorPopupFrameShown() or false
 PickupAction(slot,copy)
 UpdateButtonVisual(button)
 if C_Timer and C_Timer.After then
  C_Timer.After(0,function()
   if A and A.UpdateAllButtons then A:UpdateAllButtons() end
  end)
 elseif A and A.UpdateAllButtons then
  A:UpdateAllButtons()
 end
end
local function ReceiveActionDrag(button)
 if combat() then return end
 if type(GetCursorInfo)~='function' or type(PlaceAction)~='function' then
  print('Armory Action Bars: Action placement is unavailable.')
  return
 end
 local kind,_,_,spellID=GetCursorInfo()
 if type(issecretvalue)=='function' and issecretvalue(kind) then
  print('Armory Action Bars: Cannot identify the cursor action.')
  return
 end
 if not kind then return end
 local slot=DragActionSlot(button)
 if not slot then return end
 if kind=='spell' then
  if (type(issecretvalue)=='function' and issecretvalue(spellID)) or type(spellID)~='number'
   or spellID<=0 or spellID%1~=0
   or not C_ActionBar or type(C_ActionBar.SpellMatchesActionSpellTypeRestriction)~='function' then
   print('Armory Action Bars: Cannot verify the spell for this action slot.')
   return
  end
  local allowed=C_ActionBar.SpellMatchesActionSpellTypeRestriction(spellID,slot)
  if type(issecretvalue)=='function' and issecretvalue(allowed) then
   print('Armory Action Bars: Cannot verify the spell for this action slot.')
   return
  end
  if not allowed then return end
 end
 PlaceAction(slot)
 UpdateButtonVisual(button)
 if C_Timer and C_Timer.After then
  C_Timer.After(0,function()
   if A and A.UpdateAllButtons then A:UpdateAllButtons() end
  end)
 elseif A and A.UpdateAllButtons then
  A:UpdateAllButtons()
 end
end
UpdateButtonVisual=function(b)
 if not b then return end
 local slot=ActiveSlot(b)
 UpdateButtonHotkey(b)
 if not slot then
  b.icon:SetTexture(nil);b.icon:Hide()
  if b.cooldown then b.cooldown:Clear() end
  if b.count then b.count:SetText('') end
  return
 end
 local tex=type(GetActionTexture)=='function' and GetActionTexture(slot) or nil
 if tex then
  b.icon:SetTexture(tex);b.icon:SetTexCoord(.07,.93,.07,.93);b.icon:Show()
 else b.icon:SetTexture(nil);b.icon:Hide() end
 if type(GetActionCooldown)=='function' and b.cooldown then
  local start,duration,enabled=GetActionCooldown(slot)
  -- Midnight: cooldown values may be secret. Never compare secret durations.
  local restricted=type(issecretvalue)=='function' and
   (issecretvalue(start) or issecretvalue(duration) or issecretvalue(enabled))
  if restricted then
   -- Pass opaque numbers to Blizzard's native widget without inspecting them.
   local ok=pcall(b.cooldown.SetCooldown,b.cooldown,start,duration)
   if not ok then pcall(b.cooldown.Clear,b.cooldown) end
  elseif type(start)=='number' and type(duration)=='number' and duration>0 and enabled==1 then
   b.cooldown:SetCooldown(start,duration)
  else b.cooldown:Clear() end
 end
 if type(GetActionCount)=='function' and b.count then
  local count=GetActionCount(slot)
  if type(issecretvalue)=='function' and issecretvalue(count) then
   b.count:SetText('')
  else
   b.count:SetText(type(count)=='number' and count>1 and tostring(count) or '')
  end
 end
 if type(IsUsableAction)=='function' and b.icon:IsShown() then
  local usable,noMana=IsUsableAction(slot)
  if type(issecretvalue)=='function' and (issecretvalue(usable) or issecretvalue(noMana)) then
   b.icon:SetVertexColor(1,1,1)
  elseif usable then b.icon:SetVertexColor(1,1,1)
  elseif noMana then b.icon:SetVertexColor(.45,.55,1)
  else b.icon:SetVertexColor(.45,.45,.45) end
 end
end
local function AddPushedTexture(b,icon)
 local pushed=b:CreateTexture(nil,'ARTWORK',nil,2)
 pushed:SetAllPoints(icon)
 pushed:SetColorTexture(.15,.15,.15,.45)
 b:SetPushedTexture(pushed)
end
-- Independent visual feedback: does not alter secure action attributes.
local function InstallPressFeedback(button)
 if button.armoryPressInstalled then return end
 button.armoryPressInstalled=true
 local flash=button:CreateTexture(nil,'OVERLAY',nil,3)
 flash:SetPoint('TOPLEFT',button,'TOPLEFT',2,-2)
 flash:SetPoint('BOTTOMRIGHT',button,'BOTTOMRIGHT',-2,2)
 flash:SetColorTexture(1,.82,.34,.40)
 flash:Hide()
 button.armoryPressFlash=flash
 local serial=0
 local function pulse()
  serial=serial+1
  local current=serial
  flash:Show()
  if C_Timer and C_Timer.After then
   C_Timer.After(.13,function()
    if current==serial then flash:Hide() end
   end)
  else flash:Hide() end
 end
 -- A mouse down and a routed secure key click both produce feedback.
 button:HookScript('OnMouseDown',function() pulse() end)
 button:HookScript('PreClick',function(_,mouse,down)
  if mouse=='Keybind' or mouse=='ArmoryKeybind' or mouse=='LeftButton' or mouse=='RightButton' then
   if not down then pulse() end
  end
 end)
end
local function MakeButtonVisuals(b,size,stance)
 b:SetSize(size,size)
 local bg=b:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints()
 bg:SetColorTexture(.06,.07,.09,.92)
 if ns.ApplyBorder then ns.ApplyBorder(b,.45,.36,.20,.9) end
 local icon=b:CreateTexture(nil,'ARTWORK');icon:SetPoint('TOPLEFT',2,-2)
 icon:SetPoint('BOTTOMRIGHT',-2,2);b.icon=icon
 local cd=CreateFrame('Cooldown',nil,b,'CooldownFrameTemplate')
 cd:SetAllPoints(icon);b.cooldown=cd
 -- ============================================================
 -- ARMORY ACTION BARS: NATIVE COOLDOWN COUNTDOWN
 --
 -- Uses Blizzard's cooldown widget for numeric countdowns.
 -- No manual calculations involving Midnight secret values.
 -- ============================================================
 if cd.SetHideCountdownNumbers then
  cd:SetHideCountdownNumbers(false)
 end

 if cd.SetCountdownFont then
  cd:SetCountdownFont("GameFontNormalLarge")
 end
 if not stance then
  local count=b:CreateFontString(nil,'OVERLAY','NumberFontNormal')
  count:SetPoint('BOTTOMRIGHT',-2,2);b.count=count
 end
 local hotkey=b:CreateFontString(nil,'OVERLAY','NumberFontNormalSmallGray')
 hotkey:SetPoint('TOPRIGHT',-2,-2);hotkey:SetJustifyH('RIGHT')
 hotkey:SetTextColor(.92,.9,.84,.95);b.hotkey=hotkey
 local hl=b:CreateTexture(nil,'HIGHLIGHT');hl:SetAllPoints(icon)
 hl:SetColorTexture(1,.85,.45,.2)
 AddPushedTexture(b,icon)
end
-- ============================================================
-- Blizzard keybinding bridge; special states securely return bindings to Blizzard.
-- ============================================================
local pendingBindingRefresh = false
local function setCustomVisibility(frame,enabled)
 if enabled then
  if not frame._armoryVisibilityRegistered then
   if type(RegisterStateDriver)~='function' or type(UnregisterStateDriver)~='function' then
    print('Armory Action Bars: secure visibility support is unavailable.')
    return false
   end
   RegisterStateDriver(frame,'visibility',CUSTOM_VISIBILITY)
   frame._armoryVisibilityRegistered=true
  end
 elseif frame._armoryVisibilityRegistered then
  UnregisterStateDriver(frame,'visibility')
  frame._armoryVisibilityRegistered=nil
  frame:Hide()
 else
  frame:Hide()
 end
 return true
end

function A:RefreshKeybindingBridge()
 if combat() then
  pendingBindingRefresh = true
  return false
 end
 if type(RegisterStateDriver) ~= 'function' or type(SecureHandlerExecute) ~= 'function' then
  if not ownershipWarning then
   print('Armory Action Bars: secure keybinding support is unavailable; Blizzard bars were retained.')
   ownershipWarning=true
  end
  return false
 end
 pendingBindingRefresh = false
 if not bindingOwner then
  bindingOwner=CreateFrame('Frame','ArmoryPrototypeBindingOwner',UIParent,'SecureHandlerStateTemplate')
  bindingOwner:SetAttribute('_onstate-armorymode',BINDING_SNIPPET)
  bindingOwner:SetAttribute('armory-count',0)
  RegisterStateDriver(bindingOwner,'armorymode',BINDING_MODE)
 end
 local assigned = {}
 local count = 0
 local function Bind(command, button)
  if not button or not button:IsShown() or not button:GetName() then return end
  if type(GetBindingKey) ~= 'function' then return end
  local key1, key2 = GetBindingKey(command)
  for _, key in pairs({primary=key1, secondary=key2}) do
   if not (type(issecretvalue) == 'function' and issecretvalue(key)) and
      type(key) == 'string' and key ~= '' and
      not assigned[key] then
    count=count+1
    bindingOwner:SetAttribute('armory-key-'..count,key)
    bindingOwner:SetAttribute('armory-button-'..count,button:GetName())
    bindingOwner:SetAttribute('armory-click-'..count,button.isStance and 'LeftButton' or 'ArmoryKeybind')
    assigned[key] = true
   end
  end
 end
 for barIndex = 1, moduleEnabled() and self.BAR_COUNT or 0 do
  local frame = self.frames[barIndex]
  if frame and self:GetBarConfig(barIndex).enabled then
   local prefix = BINDING_PREFIXES[barIndex]
   if prefix then
    for i, button in ipairs(frame.buttons or {}) do
     if buttonMatchesSlot(self,barIndex,i) then Bind(prefix .. i, button) end
    end
   end
  end
 end
 local stance = self.stanceFrame
 if moduleEnabled() and stance and self:GetStanceConfig().enabled then
  for i, button in ipairs(stance.buttons or {}) do
   Bind('SHAPESHIFTBUTTON' .. i, button)
  end
 end
 bindingOwner:SetAttribute('armory-count',count)
 SecureHandlerExecute(bindingOwner,BINDING_SNIPPET)
 return true
end

function A:UpdateAllButtons()
 for i=1,self.BAR_COUNT do
  local f=self.frames[i]
  if f and f:IsShown() and f.buttons then
   for _,b in ipairs(f.buttons) do if b:IsShown() then UpdateButtonVisual(b) end end
  end
 end
 self:UpdateStanceButtons()
end
function A:UpdateStanceButtons()
 local f=self.stanceFrame
 if not f or not f.buttons then return end
 local num=type(GetNumShapeshiftForms)=='function' and GetNumShapeshiftForms() or 0
 for i=1,self.MAX_STANCE_BUTTONS do
  local b=f.buttons[i]
  if i<=num and type(GetShapeshiftFormInfo)=='function' then
   local tex,active,castable,spellID=GetShapeshiftFormInfo(i)
   UpdateButtonHotkey(b)
   if tex then
    b.icon:SetTexture(tex);b.icon:SetTexCoord(.07,.93,.07,.93)
    local c=castable and 1 or .45;b.icon:SetVertexColor(c,c,c);b.icon:Show()
   else b.icon:Hide() end
   if not combat() and spellID then
    local name=(C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID))
     or (type(GetSpellInfo)=='function' and GetSpellInfo(spellID))
    if name then b:SetAttribute('type','spell');b:SetAttribute('spell',name) end
   end
   if type(GetShapeshiftFormCooldown)=='function' and b.cooldown then
    local start,duration,enabled=GetShapeshiftFormCooldown(i)
      -- Midnight: cooldown values may be secret. Never compare secret durations.
      local restricted=type(issecretvalue)=='function' and
       (issecretvalue(start) or issecretvalue(duration) or issecretvalue(enabled))
      if restricted then
       -- Pass opaque numbers to Blizzard's native widget without inspecting them.
       local ok=pcall(b.cooldown.SetCooldown,b.cooldown,start,duration)
       if not ok then pcall(b.cooldown.Clear,b.cooldown) end
      elseif type(start)=='number' and type(duration)=='number' and duration>0 and enabled==1 then
       b.cooldown:SetCooldown(start,duration)
      else b.cooldown:Clear() end
   end
   if ns.ApplyBorder then
    if active then ns.ApplyBorder(b,.96,.8,.35,1)
    else ns.ApplyBorder(b,.45,.36,.2,.9) end
   end
  end
 end
end
function A:BuildStanceBar()
 local s=self:GetStanceConfig()
 if not moduleEnabled() or not s.enabled or combat() then return false end
 if self.stanceFrame then return true end
 local f=CreateFrame('Frame','ArmoryPrototypeStanceBar',UIParent)
 f:SetPoint('BOTTOM',UIParent,'BOTTOM',0,192)
 f:SetFrameStrata('MEDIUM');f:SetMovable(true);f:SetClampedToScreen(true);f.buttons={}
 for i=1,self.MAX_STANCE_BUTTONS do
  local b=CreateFrame('CheckButton','ArmoryPrototypeStanceButton'..i,f,'SecureActionButtonTemplate')
  b.isStance=true;b.buttonIndex=i
  b:SetAttribute('type','macro');b:SetAttribute('macrotext','/click StanceButton'..i)
  b:RegisterForClicks('AnyUp','AnyDown')
  MakeButtonVisuals(b,32,true)
  InstallPressFeedback(b)
  b:SetScript('OnEnter',function(selfBtn)
   if GameTooltip and GameTooltip.SetShapeshift then
    GameTooltip:SetOwner(selfBtn,'ANCHOR_RIGHT')
    GameTooltip:SetShapeshift(selfBtn.buttonIndex);GameTooltip:Show()
   end
  end)
  b:SetScript('OnLeave',function()if GameTooltip then GameTooltip:Hide() end end)
  f.buttons[i]=b
 end
 self.stanceFrame=f;self:RefreshStanceBar()
 if ns.LayoutManager then ns.LayoutManager:Register('StanceBar',f) end
 return true
end
function A:RefreshStanceBar()
 local f=self.stanceFrame
 if not moduleEnabled() then
  if f and not combat() then setCustomVisibility(f,false) end
  self:ApplyBlizzardBarVisibility()
  return false
 end
 if combat() then pendingBarRefresh=true;return false end
 if not f then return false end
 local s=self:GetStanceConfig()
 local num=type(GetNumShapeshiftForms)=='function' and GetNumShapeshiftForms() or 0
 local count=math.max(1,num)
 local per=math.max(1,math.min(count,tonumber(s.perRow) or 10))
 local gap=math.max(0,math.min(20,tonumber(s.spacing) or 4))
 local rows=math.ceil(count/per)
 f:SetSize(per*(32+gap)-gap,rows*(32+gap)-gap)
 f:SetScale(math.max(.5,math.min(1.5,tonumber(s.scale) or 1)))
 for i,b in ipairs(f.buttons) do
  b:ClearAllPoints()
  b:SetPoint('TOPLEFT',f,'TOPLEFT',((i-1)%per)*(32+gap),-math.floor((i-1)/per)*(32+gap))
  b:SetShown(i<=num)
 end
 self:UpdateStanceButtons()
 setCustomVisibility(f,s.enabled==true and num>0)
 self:RefreshKeybindingBridge()
 self:ApplyBlizzardBarVisibility()
 if ns.LayoutEditor and ns.LayoutEditor.active then ns.LayoutEditor:Refresh() end
 return true
end
function A:SetStanceOption(key,value)
 if not moduleEnabled() then return false,'Enable Action Bars in Modules and reload first.' end
 local s=self:GetStanceConfig()
 if key=='enabled' then s.enabled=value==true
 elseif key=='perRow' or key=='spacing' or key=='scale' then
  if type(value)~='number' then return false end
  s[key]=value
 else return false end
 if combat() then pendingBarRefresh=true;return true,'Queued until combat ends.' end
 if s.enabled then self:BuildStanceBar() end
 self:RefreshStanceBar();return true
end
function A:ResetStanceBar()
 local s=self:GetStanceConfig()
 for k,v in pairs(DefaultStanceConfig()) do s[k]=v end
 if combat() then pendingBarRefresh=true;return true,'Queued until combat ends.' end
 self:RefreshStanceBar();return true
end
local function Bar1PageConditions()
 local function page(name,legacy,fallback)
  local api=type(C_ActionBar)=='table' and C_ActionBar[name] or nil
  local get=type(api)=='function' and api or legacy
  local value=type(get)=='function' and get() or fallback
  if type(issecretvalue)=='function' and issecretvalue(value) then return fallback end
  if type(value)~='number' or value<1 or value%1~=0 then return fallback end
  return value
 end
 local vehicle=page('GetVehicleBarIndex',GetVehicleBarIndex,12)
 local override=page('GetOverrideBarIndex',GetOverrideBarIndex,14)
 local temp=page('GetTempShapeshiftBarIndex',GetTempShapeshiftBarIndex,13)
 return ('[overridebar] %d; [vehicleui] %d; [possessbar] %d; [shapeshift] %d; [bar:2] 2; [bar:3] 3; [bar:4] 4; [bar:5] 5; [bar:6] 6; [bonusbar:5] 11; [bonusbar:4] 10; [bonusbar:3] 9; [bonusbar:2] 8; [bonusbar:1] 7; 1')
  :format(override,vehicle,vehicle,temp)
end
function A:BuildBar(index)
 index=math.max(1,math.min(self.BAR_COUNT,tonumber(index) or 1))
 local s=self:GetBarConfig(index)
 if not moduleEnabled() or not s.enabled or combat() then return false end
 if self.frames[index] then return true end
 if type(SecureHandlerWrapScript)~='function' then
  if not dragSafetyWarning then
   print('Armory Action Bars: secure mouse handling unavailable; Blizzard bars were retained.')
   dragSafetyWarning=true
  end
  return false
 end
 dragSafetyWarning=false
 local defaultX,defaultY=BlizzardBarCenter(index)
 local f=CreateFrame('Frame','ArmoryPrototypeActionBar'..index,UIParent,'SecureHandlerStateTemplate')
 f:SetPoint('BOTTOM',UIParent,'BOTTOM',0,140+(index-1)*46)
 f:SetFrameStrata('MEDIUM');f:SetMovable(true);f:SetClampedToScreen(true)
 f.barIndex=index;f.buttons={}
 local offset=((BLIZZARD_BARS[index].page or 1)-1)*12
 for i=1,12 do
  local slot=offset+i
  local b=CreateFrame('CheckButton','ArmoryPrototypeBar'..index..'Button'..i,f,'SecureActionButtonTemplate')
  b.barIndex=index;b.buttonIndex=i;b.slotID=slot
  b:SetAttribute('type','action');b:SetAttribute('action',slot)
  b:RegisterForClicks('AnyUp','AnyDown')
  b:RegisterForDrag('LeftButton','RightButton')
  SecureHandlerWrapScript(b,'OnClick',f,ACTION_CLICK_SNIPPET)
  b:SetScript('OnDragStart',StartActionDrag)
  b:SetScript('OnReceiveDrag',ReceiveActionDrag)
  MakeButtonVisuals(b,36,false)
  InstallPressFeedback(b)
  if index==1 then f:SetFrameRef('button'..i,b) end
  b:SetScript('OnAttributeChanged',function(selfBtn,name)
   if name=='action' then
    UpdateButtonVisual(selfBtn)
    if GameTooltip and GameTooltip.GetOwner and GameTooltip.IsShown and GameTooltip.SetAction
     and GameTooltip:GetOwner()==selfBtn and GameTooltip:IsShown() then
     local slot=ActiveSlot(selfBtn)
     if slot then GameTooltip:SetAction(slot) else GameTooltip:Hide() end
    end
   end
  end)
  b:SetScript('OnEnter',function(selfBtn)
   if GameTooltip and GameTooltip.SetAction then
    local slot=ActiveSlot(selfBtn)
    if not slot then return end
    GameTooltip:SetOwner(selfBtn,'ANCHOR_RIGHT')
    GameTooltip:SetAction(slot);GameTooltip:Show()
   end
  end)
  b:SetScript('OnLeave',function()if GameTooltip then GameTooltip:Hide() end end)
  f.buttons[i]=b
 end
 if index==1 and type(RegisterStateDriver)=='function' then
  f:SetAttribute('_onstate-page',[[
   local page=tonumber(newstate) or 1
   for i=1,12 do
    local btn=self:GetFrameRef('button'..i)
    if btn then btn:SetAttribute('action',((page-1)*12)+i) end
   end
  ]])
  RegisterStateDriver(f,'page',Bar1PageConditions())
  f._armoryPagingRegistered=true
 end
 self.frames[index]=f
 if index==1 then self.frame=f end
 self:RefreshBar(index)
 if defaultX then
  local scale=f:GetEffectiveScale()/UIParent:GetEffectiveScale()
  f:ClearAllPoints()
  f:SetPoint('CENTER',UIParent,'CENTER',defaultX/scale,defaultY/scale)
 else
  print(('Armory Action Bars: Blizzard position for Bar %d is unavailable; using the existing Armory default.'):format(index))
 end
 if ns.LayoutManager then ns.LayoutManager:Register('ActionBar'..index,f) end
 return true
end
function A:RefreshBar(index)
 index=math.max(1,math.min(self.BAR_COUNT,tonumber(index) or 1))
 local f=self.frames[index]
 if not moduleEnabled() then
  if f and not combat() then setCustomVisibility(f,false) end
  self:ApplyBlizzardBarVisibility()
  return false
 end
 if combat() then pendingBarRefresh=true;return false end
 if not f then return false end
 local s=self:GetBarConfig(index)
 local count=math.max(1,math.min(12,tonumber(s.buttons) or 12))
 local per=math.max(1,math.min(count,tonumber(s.perRow) or 12))
 local gap=math.max(0,math.min(20,tonumber(s.spacing) or 4))
 local rows=math.ceil(count/per)
 f:SetSize(per*(36+gap)-gap,rows*(36+gap)-gap)
 f:SetScale(math.max(.5,math.min(1.5,tonumber(s.scale) or 1)))
 for i,b in ipairs(f.buttons) do
  b:ClearAllPoints()
  b:SetPoint('TOPLEFT',f,'TOPLEFT',((i-1)%per)*(36+gap),-math.floor((i-1)/per)*(36+gap))
  b:SetShown(i<=count)
  if i<=count then UpdateButtonVisual(b) end
 end
 setCustomVisibility(f,s.enabled==true)
 self:RefreshKeybindingBridge()
 self:ApplyBlizzardBarVisibility()
 if ns.LayoutEditor and ns.LayoutEditor.active then ns.LayoutEditor:Refresh() end
 return true
end
function A:Initialize()
 if combat() then pendingBarRefresh=true;return false end
 if not moduleEnabled() then self:ApplyBlizzardBarVisibility();return false end
 local ready=true
 for i=1,self.BAR_COUNT do
  if self:GetBarConfig(i).enabled and not self:BuildBar(i) then ready=false end
 end
 if self:GetStanceConfig().enabled then self:BuildStanceBar() end
 self:ApplyBlizzardBarVisibility()
 self:RefreshKeybindingBridge()
 return ready
end
function A:Refresh()
 if combat() then pendingBarRefresh=true;return false end
 local ready=true
 for i=1,self.BAR_COUNT do
  if self:GetBarConfig(i).enabled and not self.frames[i] then
   if not self:BuildBar(i) then ready=false end
  else self:RefreshBar(i) end
 end
 if self:GetStanceConfig().enabled and not self.stanceFrame then self:BuildStanceBar()
 else self:RefreshStanceBar() end
 self:ApplyBlizzardBarVisibility()
 self:RefreshKeybindingBridge()
 return ready
end
function A:SetOption(index,key,value)
 if not moduleEnabled() then return false,'Enable Action Bars in Modules and reload first.' end
 if type(index)=='string' then value=key;key=index;index=1 end
 index=math.max(1,math.min(self.BAR_COUNT,tonumber(index) or 1))
 local s=self:GetBarConfig(index)
 if key=='enabled' then
  s.enabled=value==true
 elseif key=='buttons' or key=='perRow' or key=='spacing' or key=='scale' then
  if type(value)~='number' then return false end
  s[key]=value
 else return false end
 if combat() then pendingBarRefresh=true;return true,'Queued until combat ends.' end
 if s.enabled and not self:BuildBar(index) then
  self:ApplyBlizzardBarVisibility()
  return false,'Secure action-bar mouse handling is unavailable.'
 end
 self:RefreshBar(index)
 return true
end
function A:ResetBar(index)
 index=math.max(1,math.min(self.BAR_COUNT,tonumber(index) or 1))
 local s=self:GetBarConfig(index)
 for k,v in pairs(DefaultBarConfig()) do s[k]=v end
 if combat() then pendingBarRefresh=true;return true,'Queued until combat ends.' end
 self:RefreshBar(index);return true
end
local events=CreateFrame('Frame')
for _,name in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED',
 'UPDATE_BINDINGS','ACTIONBAR_SLOT_CHANGED','ACTIONBAR_UPDATE_STATE',
 'ACTIONBAR_UPDATE_COOLDOWN','ACTIONBAR_UPDATE_USABLE','ACTIONBAR_PAGE_CHANGED',
 'UPDATE_BONUS_ACTIONBAR','UPDATE_SHAPESHIFT_FORM','UPDATE_SHAPESHIFT_FORMS',
 'UPDATE_SHAPESHIFT_USABLE','UPDATE_SHAPESHIFT_COOLDOWN',
 'UPDATE_OVERRIDE_ACTIONBAR','UPDATE_VEHICLE_ACTIONBAR',
 'EDIT_MODE_LAYOUTS_UPDATED'}) do events:RegisterEvent(name) end
events:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_LOGIN' or event=='PLAYER_ENTERING_WORLD' then
  A:Initialize();A:UpdateAllButtons()
 elseif event=='PLAYER_REGEN_ENABLED' then
  if pendingBarRefresh then
   pendingBarRefresh=false;A:Refresh()
  end
  if pendingBlizzUpdate then
   pendingBlizzUpdate=false;A:ApplyBlizzardBarVisibility()
  end
  if pendingBindingRefresh then A:RefreshKeybindingBridge() end
 elseif event=='UPDATE_BINDINGS' then
  A:RefreshKeybindingBridge()
  A:UpdateAllButtons()
 elseif event=='UPDATE_SHAPESHIFT_FORMS' then A:RefreshStanceBar()
 elseif event=='UPDATE_SHAPESHIFT_FORM' or event=='UPDATE_SHAPESHIFT_USABLE'
  or event=='UPDATE_SHAPESHIFT_COOLDOWN' then
  A:UpdateStanceButtons();A:UpdateAllButtons()
 elseif event=='EDIT_MODE_LAYOUTS_UPDATED' then
  A:ApplyBlizzardBarVisibility()
  A:UpdateAllButtons()
 else A:UpdateAllButtons() end
end)
