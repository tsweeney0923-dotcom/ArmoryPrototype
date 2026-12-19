local function setup(replace,initialBags,asyncTimers)
 local frames,overrides,keys={},{},{
  OPENALLBAGS={'B','CTRL-X'},
  TOGGLEBACKPACK={'SHIFT-B'},
  TOGGLEBAG1={'F8'},
  TOGGLEREAGENTBAG1={'F9'}
 }
 local combat,bankOpen,nativeOpen,windowOpen=false,false,false,false
 local timers={}
 local closedOverlays,clears=0,0
 local namespace={InventoryData={},InventoryCategories={}}
 ArmoryPrototypeDB={modules={Bags=initialBags},inventoryUI={replaceBlizzardBags=replace}}
 UIParent={}
 SlashCmdList={}
 C_Timer=asyncTimers and {After=function(_,callback) timers[#timers+1]=callback end} or nil
 CreateFrame=function(_,name)
  local frame={name=name,events={},scripts={}}
  function frame:RegisterEvent(event) self.events[event]=true end
  function frame:SetScript(script,handler) self.scripts[script]=handler end
  function frame:RegisterForClicks(...) self.clicks={...} end
  frames[#frames+1]=frame
  return frame
 end
 InCombatLockdown=function() return combat end
 BankFrame={IsShown=function() return bankOpen end}
 C_Bank={ShouldUsePlayerBagsInBank=function() return false end}
 GetBindingKey=function(action) return unpack(keys[action] or {}) end
 ClearOverrideBindings=function()
  assert(not combat, 'override bindings cannot change in combat')
  clears=clears+1
  overrides={}
 end
 SetOverrideBindingClick=function(_,priority,key,button,mouse)
  assert(not combat and priority and button=='ArmoryInventoryBindButton' and mouse=='LeftButton')
  overrides[key]=true
 end
 ToggleAllBags=function() nativeOpen=not nativeOpen end
 ToggleBackpack=function() nativeOpen=not nativeOpen end
 ToggleBag=function() nativeOpen=not nativeOpen end
 OpenAllBags=function() nativeOpen=true end
 CloseAllBags=function() nativeOpen=false end
 hooksecurefunc=function(name,hook)
  local original=_G[name]
  _G[name]=function(...)
   local result=original(...)
   hook(...)
   return result
  end
 end
 local function load(path)
  local chunk=assert(loadfile(path))
  chunk('ArmoryPrototype',namespace)
 end
 load('Core/ModuleManager.lua')
 load('Modules/Bags/BankWindow.lua')
 namespace.BankWindow.HideOverlay=function() closedOverlays=closedOverlays+1 end
 namespace.BankWindow.ShowOverlay=function() end
 load('Modules/Bags/InventoryWindow.lua')
 namespace.InventoryWindow.Toggle=function(self) self.openedByInteraction=nil;windowOpen=not windowOpen end
 namespace.InventoryWindow.Open=function() windowOpen=true end
 namespace.InventoryWindow.Close=function(self) self.openedByInteraction=nil;windowOpen=false end
 namespace.InventoryWindow.IsOpen=function() return windowOpen end
 local function event(name)
  for _,frame in ipairs(frames) do
   if frame.events[name] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame,name) end
  end
 end
 local button
 for _,frame in ipairs(frames) do if frame.name=='ArmoryInventoryBindButton' then button=frame end end
 assert(button and button.scripts.OnClick)
 local result={namespace=namespace,keys=keys,event=event}
 function result:press(key)
  if overrides[key] then button.scripts.OnClick(button,'LeftButton')
  elseif key==keys.TOGGLEBAG1[1] or key==keys.TOGGLEREAGENTBAG1[1] then ToggleBag()
  elseif key==keys.TOGGLEBACKPACK[1] then ToggleBackpack()
  else ToggleAllBags() end
 end
 function result:directClick() button.scripts.OnClick(button,'LeftButton') end
 function result:hasOverride(key) return overrides[key]==true end
 function result:windowOpen() return windowOpen end
 function result:nativeOpen() return nativeOpen end
 function result:closeNative() nativeOpen=false end
 function result:setCombat(value) combat=value end
 function result:setBank(value) bankOpen=value end
 function result:closedOverlays() return closedOverlays end
 function result:clears() return clears end
 function result:flushTimers()
  local pending=timers
  timers={}
  for _,callback in ipairs(pending) do callback() end
 end
 return result
end

local test=setup(nil)
test.event('PLAYER_LOGIN')
assert(test:hasOverride('B') and test:hasOverride('CTRL-X') and test:hasOverride('SHIFT-B'))
test:press('B')
assert(test:windowOpen() and not test:nativeOpen(), 'enabled inventory should open instead of Blizzard bags')
test:press('B')
assert(not test:windowOpen() and not test:nativeOpen(), 'second press should close inventory')
test:press('SHIFT-B')
assert(test:windowOpen() and not test:nativeOpen(), 'backpack binding should open inventory')
test:press('SHIFT-B')
assert(not test:windowOpen() and not test:nativeOpen(), 'backpack binding should close inventory')
test:press('F8')
assert(test:windowOpen() and not test:nativeOpen(), 'individual bag toggle should use the existing post-hook')
test:press('F9')
assert(not test:windowOpen() and not test:nativeOpen(), 'reagent bag toggle should use the existing post-hook')
OpenAllBags()
assert(test:windowOpen() and not test:nativeOpen(), 'merchant-style opening should use Armory inventory')
CloseAllBags()
assert(not test:windowOpen(), 'closing an interaction should close its inventory')

test.keys.OPENALLBAGS={'ALT-I'}
test.event('UPDATE_BINDINGS')
assert(test:hasOverride('ALT-I') and not test:hasOverride('B'), 'custom keys must be reconciled')
test:press('ALT-I')
assert(test:windowOpen())
test:setBank(true)
assert(test.namespace.BankWindow:ShouldSuppressNativeBags(), 'active Armory bank should suppress native bags')
test:press('ALT-I')
assert(not test:windowOpen() and not test:nativeOpen(), 'inventory hotkey should close inventory at the bank')
test:press('ALT-I')
assert(test:windowOpen() and not test:nativeOpen(), 'inventory hotkey should reopen inventory at the bank')
ArmoryPrototypeDB.inventoryUI.autoBankOverlay=false
assert(not test.namespace.BankWindow:ShouldSuppressNativeBags(), 'native bank preference must remain independent')
ArmoryPrototypeDB.inventoryUI.autoBankOverlay=nil
test:setBank(false)

test:setCombat(true)
local clears=test:clears()
test:press('ALT-I')
assert(test:windowOpen() and test:clears()==clears, 'combat must not toggle or change bindings')
assert(test.namespace.ModuleManager:SetEnabled('Bags',false))
assert(test.namespace.ModuleManager:IsEnabled('Bags'), 'module changes must defer in combat')
test.event('UPDATE_BINDINGS')
assert(test:clears()==clears)
test:setCombat(false)
test.event('PLAYER_REGEN_ENABLED')
assert(not test.namespace.ModuleManager:IsEnabled('Bags') and not test:hasOverride('ALT-I'))
assert(not test:windowOpen() and test:closedOverlays()>0, 'disabling Bags must close Armory views')
test:press('ALT-I')
assert(test:nativeOpen(), 'disabled Bags must leave Blizzard behavior available')
test:closeNative()
test:press('F8')
assert(test:nativeOpen() and not test:windowOpen(), 'disabled individual bag toggle must stay native')
test:closeNative()
test:directClick()
assert(not test:windowOpen(), 'a stale click must not reopen disabled inventory')

test.namespace.ModuleManager:ApplyProfilePreferences({Bags=true})
assert(test.namespace.ModuleManager:IsEnabled('Bags') and test:hasOverride('ALT-I'))
test:press('ALT-I')
assert(test:windowOpen() and not test:nativeOpen(), 'enabling via a profile must restore the binding')
test.namespace.ModuleManager:ApplyProfilePreferences({Bags=false})
assert(not test:hasOverride('ALT-I') and not test:windowOpen())

local bankTest=setup(nil)
bankTest.event('PLAYER_LOGIN')
bankTest:setBank(true)
bankTest.event('BANKFRAME_OPENED')
assert(bankTest:windowOpen() and not bankTest:nativeOpen(), 'bank interaction should open Armory inventory')
bankTest:setBank(false)
bankTest.event('BANKFRAME_CLOSED')
assert(not bankTest:windowOpen(), 'bank-owned inventory should close with the bank')
bankTest:press('B')
bankTest:setBank(true)
bankTest.event('BANKFRAME_OPENED')
bankTest:setBank(false)
bankTest.event('BANKFRAME_CLOSED')
assert(bankTest:windowOpen(), 'bank closing must not close a manually opened inventory')
bankTest:press('B')
bankTest:setCombat(true)
bankTest:setBank(true)
bankTest.event('BANKFRAME_OPENED')
assert(not bankTest:windowOpen(), 'bank inventory opening must defer during combat')
bankTest:setCombat(false)
bankTest.event('PLAYER_REGEN_ENABLED')
assert(bankTest:windowOpen(), 'deferred bank inventory opening should run after combat')
bankTest:setCombat(true)
bankTest:setBank(false)
bankTest.event('BANKFRAME_CLOSED')
assert(bankTest:windowOpen(), 'bank inventory closing must defer during combat')
bankTest:setCombat(false)
bankTest.event('PLAYER_REGEN_ENABLED')
assert(not bankTest:windowOpen(), 'deferred bank inventory closing should run after combat')

local reload=setup(nil)
reload.event('PLAYER_LOGIN')
assert(reload:hasOverride('B'), 'login must reinstall transient overrides after reload')
local disabledReload=setup(true,false)
disabledReload.event('PLAYER_LOGIN')
assert(not disabledReload:hasOverride('B'), 'disabled module must not install bindings at login')
disabledReload:setBank(true)
disabledReload.event('BANKFRAME_OPENED')
assert(not disabledReload:windowOpen(), 'disabled Bags must not open inventory at the bank')
disabledReload:press('B')
assert(disabledReload:nativeOpen() and not disabledReload:windowOpen())

for _,legacy in ipairs({false,true}) do
 local legacyTest=setup(legacy)
 legacyTest.event('PLAYER_LOGIN')
 assert(legacyTest:hasOverride('B'), 'legacy preference must not disable inventory replacement')
 legacyTest:press('B')
 assert(legacyTest:windowOpen() and not legacyTest:nativeOpen())
 assert(ArmoryPrototypeDB.inventoryUI.replaceBlizzardBags==legacy, 'legacy data must be preserved')
 legacyTest:setBank(true)
 assert(legacyTest.namespace.BankWindow:ShouldSuppressNativeBags(), 'legacy preference must not affect bank bags')
 legacyTest:setCombat(true)
 assert(not legacyTest.namespace.BankWindow:ShouldSuppressNativeBags(), 'bank suppression must stop in combat')
 legacyTest:setCombat(false)
 legacyTest.namespace.ModuleManager:ApplyProfilePreferences({Bags=false})
 assert(not legacyTest.namespace.BankWindow:ShouldSuppressNativeBags(), 'disabled Bags must not suppress bank bags')
end

local failures=setup(nil)
failures.event('PLAYER_LOGIN')
local originalToggle=failures.namespace.InventoryWindow.Toggle
failures.namespace.InventoryWindow.Toggle=function() error('simulated inventory failure') end
local ok,err=pcall(function() failures:press('B') end)
assert(not ok and tostring(err):find('simulated inventory failure',1,true),
 'toggle errors must propagate')
failures.namespace.InventoryWindow.Toggle=originalToggle
failures:press('B')
assert(failures:windowOpen(), 'a failed toggle must not permanently block later toggles')

local race=setup(nil,nil,true)
race.event('PLAYER_LOGIN')
OpenAllBags()
assert(race:windowOpen() and race:nativeOpen())
race:press('B')
race:press('B')
assert(race:windowOpen())
race:setCombat(true)
ToggleAllBags()
race:setCombat(false)
assert(race:nativeOpen())
race:flushTimers()
assert(race:nativeOpen(), 'a stale interaction callback must not close newly opened native bags')

print('Inventory hotkey tests passed.')
