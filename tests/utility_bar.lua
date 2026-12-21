local currentCharacter='CharacterOne'
local function profileManager(active)
 return {
  GetActiveProfileName=active,
  GetCharacterKey=function() return currentCharacter end,
  Initialize=function()
   ArmoryPrototypeDB=ArmoryPrototypeDB or {}
   ArmoryPrototypeDB.profileSystem=ArmoryPrototypeDB.profileSystem or {profiles={}}
   local system=ArmoryPrototypeDB.profileSystem
   local name=active()
   system.profiles[name]=system.profiles[name] or {settings={}}
   return system
  end,
 }
end
local function loadUtility(namespace)
 for _,path in ipairs({'Modules/UtilityBar/ClassificationData.lua','Modules/UtilityBar/Classification.lua',
  'Modules/UtilityBar/UtilityBar.lua'}) do
  assert(loadfile(path))('ArmoryPrototype',namespace)
 end
end
ArmoryPrototypeDB={}
local ns={ModuleManager={IsEnabled=function() return true end},ProfileManager=profileManager(function() return 'Test' end)}
loadUtility(ns)
local u=ns.UtilityBar
assert(u and u:GetConfig().auto==true)
assert(u:Add('item',12345))
assert(u:Add('item',12345))
assert(#u:GetConfig().entries==1)
assert(not u:Add('item',-1))
assert(u:Add('toy',456))
assert(#u:GetConfig().entries==2)
u:Favorite('item',12345,true)
assert(u:GetConfig().favorites['item:12345'])
u:Exclude('toy',456,true)
assert(u:GetConfig().excluded['toy:456'])
u:ClearExclusions()
assert(not u:GetConfig().excluded['toy:456'])
u:Remove('item',12345)
assert(#u:GetConfig().entries==1)
assert(u:SetOption('auto',false))
assert(u:GetConfig().auto==false)
assert(not u:SetOption('nonsense',true))
for i=1,30 do assert(u:Favorite('toy',600+i,true)) end
assert(#u:GetEntries(true)>=30, 'saved discovery selections must not be truncated to the button cap')
print('Utility Bar state tests PASS')

local combat, moduleEnabled, activeProfile = false, true, 'One'
local now=100
GetTime=function() return now end
local named, created = {}, {}
UIParent={}
InCombatLockdown=function() return combat end
local timers={}
C_Timer={NewTimer=function(delay,callback)
 local timer={callback=callback,delay=delay}
 function timer:Cancel() self.cancelled=true end
 timers[#timers+1]=timer
 return timer
end}
local function drain()
 local count=0
 while #timers>0 do
  local timer=table.remove(timers,1)
  if not timer.cancelled then timer.callback() end
  count=count+1
  assert(count<10000,'discovery did not terminate')
 end
end
local function makeFrame(kind,name,parent,template)
 local f={kind=kind,name=name,parent=parent,template=template,scripts={},events={},attributes={},shown=true}
 if name then named[name]=f end
 if parent then parent.children=parent.children or {};table.insert(parent.children,f) end
 if template=='SecureActionButtonTemplate' then f.protected=true;parent.protected=true end
 local function mutate(self)
  assert(not (combat and self.protected),'protected mutation during combat')
 end
 function f:RegisterEvent(event) self.events[event]=true end
 function f:UnregisterEvent(event) self.events[event]=nil end
 function f:SetScript(event,fn) self.scripts[event]=fn end
 function f:HookScript(event,fn)
  local previous=self.scripts[event]
  self.scripts[event]=function(...) if previous then previous(...) end;fn(...) end
 end
 function f:SetSize() mutate(self) end
 function f:SetHeight() mutate(self) end
 function f:SetPoint(...) mutate(self);self.point={...} end
 function f:ClearAllPoints() mutate(self) end
 function f:SetMovable() end
 function f:EnableMouse() end
 function f:RegisterForDrag() end
 function f:StartMoving() mutate(self);self.moving=true end
 function f:StopMovingOrSizing() mutate(self);self.moving=false end
 function f:RegisterForClicks() end
 function f:SetAllPoints() end
 function f:SetText(text) self.text=text end
 function f:SetTexture(texture) self.texture=texture end
 function f:SetAttribute(name,value) mutate(self);self.attributes[name]=value end
 function f:GetAttribute(name) return self.attributes[name] end
 function f:Show() mutate(self);self.shown=true end
 function f:Hide() mutate(self);self.shown=false end
 function f:CreateTexture() return makeFrame('Texture',nil,self) end
 created[#created+1]=f
 return f
end
CreateFrame=makeFrame
Enum={BagIndex={ReagentBag=5}}
local item101Present=true
C_Container={
 GetContainerNumSlots=function(bag) return (bag==0 or bag==5) and 1 or 0 end,
 GetContainerItemID=function(bag)
  if bag==0 then return item101Present and 101 or nil end
  return 102
 end,
}
C_Item={GetItemSpell=function() return 'Use',1000 end,GetItemIconByID=function(id) return id end,
 IsUsableItem=function() return true end}
local summoned={}
C_MountJournal={
 GetMountIDs=function() return {301,302} end,
 GetMountInfoByID=function(id) return 'Mount '..id,900+id,88,false,true,1,true,false,nil,false,id==301 end,
 SummonByID=function(id) summoned[#summoned+1]=id end,
}
C_Spell={GetSpellTexture=function(id) return id end}
local toysVisible=true
C_ToyBox={GetNumFilteredToys=function() return toysVisible and 2 or 0 end,GetToyFromIndex=function(i) return 200+i end,
 GetToyInfo=function(id) return id,'Toy '..id,99,true end}
PlayerHasToy=function(id) return id==201 end
ArmoryPrototypeDB={}
local layoutDefault
local live={
 ModuleManager={IsEnabled=function() return moduleEnabled end},
 ProfileManager=profileManager(function() return activeProfile end),
 LayoutManager={Register=function(_,id,_,position)
  assert(id=='UtilityBar');layoutDefault=position;return true
 end},
}
loadUtility(live)
local bar=live.UtilityBar
assert(bar:Discover());drain()
assert(bar:SetCategoryEntry('custom','item',101,true))
assert(bar:SetCategoryEntry('custom','item',102,true))
for _,id in ipairs({'custom','mounts','toys'}) do assert(bar:SetCategoryOption(id,'clickBehavior','quick')) end
assert(#bar:GetEntries()==4,'items, reagent bag, owned mount and owned toy should be discovered')
assert(bar:Refresh())
assert(layoutDefault[1]=='CENTER' and layoutDefault[2]=='UIParent' and layoutDefault[5]==-190)
local root=named.ArmoryUtilityBarFrame
local function category(id)
 for i=1,24 do
  local button=named['ArmoryUtilityCategory'..i]
  if button and button.shown and button.categoryID==id then return button end
 end
end
local function clickCategory(id)
 local button=assert(category(id))
 button.scripts.OnClick(button,'LeftButton')
end
local function action(kind,id)
 for i=1,24 do
  local button=named['ArmoryUtilityCategory'..i]
  if button and button.shown and button.entry and button.entry.kind==kind and button.entry.id==id then return button end
 end
 for i=1,12 do
  local button=named['ArmoryUtilityPopup'..i]
  if button and button.shown and button.entry and button.entry.kind==kind and button.entry.id==id then return button end
 end
end
assert(action('item',101):GetAttribute('type2')=='item' and not action('item',101):GetAttribute('type1'))
assert(action('item',101):GetAttribute('useOnKeyDown')==false)
assert(not action('item',102),'individual items must not all occupy primary buttons')
clickCategory('custom')
assert(action('item',102):GetAttribute('item2')=='item:102'
 and not action('item',102):GetAttribute('type1'))
assert(not action('mount',301):GetAttribute('type2'))
category('mounts').scripts.OnClick(category('mounts'),'RightButton')
assert(summoned[#summoned]==301,'mount category right-click must use the Mount Journal ID')
assert(action('toy',201):GetAttribute('type2')=='toy')
assert(action('toy',201):GetAttribute('toy2')==201)
assert(not action('mount',302) and not action('toy',202))

assert(bar:SetPlacement('toy',201,'drawer'))
toysVisible=false
bar:Discover();drain()
assert(action('toy',201) and action('toy',201).shown and bar:GetConfig().placement['toy:201']=='drawer',
 'a configured owned toy must survive changes to Blizzard Toy Box filters')
toysVisible=true
bar:Discover();drain()
assert(bar:Move('item',102,-1))
assert(bar:GetEntries()[1].id==102,'manual ordering should persist')
assert(bar:Favorite('item',102,true))
assert(bar:Exclude('item',101,true) and not action('item',101))
assert(bar:ClearExclusions())
assert(bar:SetCategoryOption('custom','preferred','item:101') and action('item',101))
item101Present=false
bar:Discover();drain()
local removedItem=action('item',101)
assert(not removedItem or not removedItem:GetAttribute('type2'),
 'items removed from bags must lose their secure action out of combat')
item101Present=true
bar:Discover();drain()
assert(action('item',101):GetAttribute('type2')=='item')
assert(bar:Add('toy',202))
local unownedToy=action('toy',202)
assert(not unownedToy or not unownedToy:GetAttribute('type2'),'unowned toys must not activate')
assert(bar:Add('mount',302))
local unownedMount=action('mount',302)
assert(not unownedMount or not unownedMount:GetAttribute('type2'),'unowned mounts must not activate')

assert(not root.scripts.OnDragStart and not root.scripts.OnDragStop,
 'positioning must use LayoutManager rather than direct dragging')
combat=true
local previous=action('item',101)
assert(bar:Add('item',777) and bar.pending)
assert(not action('item',777) and previous.shown)
local oldPopup=action('item',102)
clickCategory('custom')
assert(action('item',102)==oldPopup,'popup must not mutate protected frames during combat')
moduleEnabled=false
assert(not bar:Refresh() and root.shown)
combat=false
local eventFrame
for _,f in ipairs(created) do if f.events.PLAYER_REGEN_ENABLED then eventFrame=f;break end end
assert(eventFrame)
eventFrame.scripts.OnEvent(eventFrame,'PLAYER_REGEN_ENABLED')
assert(not root.shown, 'disabling must hide the complete protected bar')
moduleEnabled=true
assert(bar:Refresh() and root.shown)
local missing=action('item',777)
assert(not missing or not missing:GetAttribute('type2'),
 'a configured item absent from bags must not have an active secure action')
activeProfile='Two'
bar:Discover();drain()
assert(#bar:GetConfig().entries==0 and not action('item',777))
activeProfile='One'
bar:Discover();drain()
assert(#bar:GetConfig().entries==3)
missing=action('item',777)
assert(not missing or not missing:GetAttribute('type2'))
local metadataReady,requests=false,0
C_Item.GetItemSpell=function(id)
 if id~=102 or metadataReady then return 'Use',1000 end
end
C_Item.IsItemDataCachedByID=function(id) return id~=102 or metadataReady end
live.ItemAPI={RequestMetadata=function(_,id) assert(id==102);requests=requests+1;return true end}
bar:Discover();bar:Discover();drain()
assert(requests==1,'uncached item metadata should be requested only once')
metadataReady=true
eventFrame.scripts.OnEvent(eventFrame,'ITEM_DATA_LOAD_RESULT',102,true)
drain()
local discovered102=false
for _,entry in ipairs(bar:GetEntries()) do if entry.kind=='item' and entry.id==102 then discovered102=true end end
assert(discovered102,'successful metadata loading should refresh discovery')
named,created={},{}
local reloaded={
 ModuleManager={IsEnabled=function() return true end},
 ProfileManager=profileManager(function() return activeProfile end),
 LayoutManager={Register=function() return true end},
}
loadUtility(reloaded)
reloaded.UtilityBar:Discover()
drain()
assert(reloaded.UtilityBar:Refresh())
local saved=reloaded.UtilityBar:GetConfig()
assert(saved.favorites['item:102'] and #saved.entries==3 and saved.placement['toy:201']=='drawer'
 and saved.order['item:102'], 'reload must preserve per-profile entries, favorites, placement and ordering')
print('Utility Bar secure configuration and lifecycle tests PASS')

named,created={},{}
local shared={
 ModuleManager={IsEnabled=function() return true end},
 ProfileManager=profileManager(function() return activeProfile end),
 LayoutManager={Register=function() return true end},
 ItemAPI=live.ItemAPI,
}
local function loadShared(path)
 assert(loadfile(path))('ArmoryPrototype',shared)
end
for _,path in ipairs({
 'Core/Shared4/Engine.lua','Core/Shared4/ServiceRegistry.lua','Core/Shared4/Dependencies.lua',
 'Core/Shared4/Combat.lua','Core/Shared4/Profiles.lua','Core/Shared4/Scheduler.lua','Services/Gameplay/Mounts.lua',
 'Services/Gameplay/Items.lua','Modules/UtilityBar/ClassificationData.lua',
 'Modules/UtilityBar/Classification.lua','Modules/UtilityBar/UtilityBar.lua',
}) do loadShared(path) end
local sharedBar=shared.UtilityBar
sharedBar:Discover()
drain()
assert(sharedBar:Refresh() and action('mount',301).entry.id==301,
 'mount actions must remain available alongside Shared4 services')
local previousSummons=#summoned
category('mounts').scripts.OnClick(category('mounts'),'RightButton')
assert(#summoned==previousSummons+1 and summoned[#summoned]==301)
local sharedCombat=assert(shared.Shared4:AcquireService(sharedBar,'Combat',1))
combat=true
local prior=action('item',101)
assert(sharedBar:Exclude('item',101,true) and sharedBar.pending and sharedBar.queued)
assert(sharedBar:Favorite('item',102,true) and sharedCombat:GetPendingCount()==1,
 'combat refreshes must coalesce into the Shared4 deferred queue')
assert(prior.shown and prior:GetAttribute('type2')=='item',
 'secure attributes must remain unchanged during combat')
local deferred=created[#created]
assert(deferred.events.PLAYER_REGEN_ENABLED and deferred.scripts.OnEvent)
combat=false
deferred.scripts.OnEvent(deferred,'PLAYER_REGEN_ENABLED')
assert(sharedCombat:GetPendingCount()==0 and not sharedBar.pending and not action('item',101),
 'the Shared4 queue must apply the latest configuration after combat')
print('Utility Bar Shared4 integration tests PASS')

local scans={bags=0,mounts=0,toys=0}
local oldSlots,oldMounts,oldToys=C_Container.GetContainerNumSlots,C_MountJournal.GetMountIDs,C_ToyBox.GetNumFilteredToys
C_Container.GetContainerNumSlots=function(...) scans.bags=scans.bags+1;return oldSlots(...) end
C_MountJournal.GetMountIDs=function(...) scans.mounts=scans.mounts+1;return oldMounts(...) end
C_ToyBox.GetNumFilteredToys=function(...) scans.toys=scans.toys+1;return oldToys(...) end
local refreshes=0
local refresh=bar.Refresh
bar.Refresh=function(self,...) refreshes=refreshes+1;return refresh(self,...) end
moduleEnabled=false
bar:OnModuleChanged()
refreshes=0
for id=10001,10100 do eventFrame.scripts.OnEvent(eventFrame,'ITEM_DATA_LOAD_RESULT',id,true) end
drain()
assert(scans.bags==0 and scans.mounts==0 and scans.toys==0 and refreshes==0,
 'disabled item events must perform no discovery or refresh')
moduleEnabled=true
bar:OnModuleChanged();drain()
scans={bags=0,mounts=0,toys=0};refreshes=0
for id=10001,10100 do eventFrame.scripts.OnEvent(eventFrame,'GET_ITEM_INFO_RECEIVED',id,true) end
drain()
assert(scans.bags==0 and scans.mounts==0 and scans.toys==0 and refreshes==0,
 'unrelated item events must not rescan collections')
for _=1,100 do eventFrame.scripts.OnEvent(eventFrame,'ITEM_DATA_LOAD_RESULT',102,true) end
drain()
assert(scans.bags==0 and scans.mounts==0 and scans.toys==0 and refreshes==1,
 'relevant item events must coalesce into one item-only refresh')

local ready,depth,maxDepth=false,0,0
C_Container.GetContainerItemID=function(bag) if bag==0 then return 103 elseif bag==5 then return 102 end end
C_Item.GetItemSpell=function(id)
 if id==103 and ready then eventFrame.scripts.OnEvent(eventFrame,'ITEM_DATA_LOAD_RESULT',id,true) end
 if id~=103 or ready then return 'Use',1000 end
end
C_Item.IsItemDataCachedByID=function(id) return id~=103 or ready end
live.ItemAPI.RequestMetadata=function(_,id)
 assert(id==103)
 depth=depth+1;maxDepth=math.max(maxDepth,depth)
 ready=true
 eventFrame.scripts.OnEvent(eventFrame,'ITEM_DATA_LOAD_RESULT',id,true)
 depth=depth-1
 return true
end
refreshes=0
bar:Discover();drain()
assert(maxDepth==1 and refreshes==1,'inline completion must not recursively discover or refresh')
local found103=false
for _,entry in ipairs(bar:GetEntries()) do if entry.kind=='item' and entry.id==103 then found103=true end end
assert(found103,'inline metadata completion must update the discovered item')

local oldInfo=C_MountJournal.GetMountInfoByID
local mountIDs={}
for i=1,100 do mountIDs[i]=1000+i end
C_MountJournal.GetMountIDs=function() return mountIDs end
C_MountJournal.GetMountInfoByID=function(id) return 'Mount',id+10000,88,false,true,1,true,false,nil,false,true end
bar:Discover()
local first=table.remove(timers,1);assert(first and not first.cancelled);first.callback()
activeProfile='Three'
mountIDs={3001}
bar:OnProfileChanged();drain()
local seenNew,seenOld=false,false
for _,entry in ipairs(bar:GetEntries()) do
 if entry.kind=='mount' and entry.id==3001 then seenNew=true end
 if entry.kind=='mount' and entry.id==1001 then seenOld=true end
end
assert(seenNew and not seenOld,'profile change must discard stale collection work')
mountIDs={}
for i=1,100 do mountIDs[i]=2000+i end
bar:Discover()
first=table.remove(timers,1);assert(first and not first.cancelled);first.callback()
local replacement={auto=true,items=true,mounts=true,toys=true,entries={},favorites={},excluded={}}
live.ProfileManager:Initialize().profiles.Three.settings.utilityBar=replacement
mountIDs={3002}
drain()
local replacementSeen,staleSeen=false,false
for _,entry in ipairs(bar:GetEntries()) do
 if entry.kind=='mount' and entry.id==3002 then replacementSeen=true end
 if entry.kind=='mount' and entry.id==2001 then staleSeen=true end
end
assert(bar:GetConfig()==replacement and replacementSeen and not staleSeen,
 'configuration replacement must discard stale work and restart discovery')
local mountLookups,toyLookups=0,0
mountIDs={}
for i=1,2050 do mountIDs[i]=i+1000 end
C_MountJournal.GetMountInfoByID=function(id)
 mountLookups=mountLookups+1
 return 'Mount',id+10000,88,false,true,1,true,false,nil,false,true
end
local oldToyIndex,oldHasToy=C_ToyBox.GetToyFromIndex,PlayerHasToy
C_ToyBox.GetNumFilteredToys=function() return 2000 end
C_ToyBox.GetToyFromIndex=function(i) toyLookups=toyLookups+1;return i+4000 end
PlayerHasToy=function() return true end
bar.ToyCache:Invalidate('test collection update')
bar:Discover()
local steps=0
while #timers>0 do
 local timer=table.remove(timers,1)
 local oldMount,oldToy=mountLookups,toyLookups
 if not timer.cancelled then timer.callback() end
 assert(mountLookups-oldMount<=33 and toyLookups-oldToy<=32,'collection processing must be bounded per callback')
 steps=steps+1;assert(steps<1000,'large discovery must terminate')
end
assert(mountLookups>=2050 and toyLookups==2000 and steps>1,'large collections must be processed incrementally')
assert(bar.MountCache:GetEntries()[3050], 'mount discovery must not truncate large collections')
local ownershipLookups=0
PlayerHasToy=function() ownershipLookups=ownershipLookups+1;return true end
C_ToyBox.GetNumFilteredToys=function() return 0 end
for i=1,2000 do bar:GetConfig().favorites['toy:'..(8000+i)]=true end
bar:Discover();steps=0
while #timers>0 do
 local timer=table.remove(timers,1)
 local previous=ownershipLookups
 if not timer.cancelled then timer.callback() end
 assert(ownershipLookups-previous<=45,'saved ownership checks must be bounded per callback')
 steps=steps+1;assert(steps<1000,'saved ownership verification must terminate')
end
assert(ownershipLookups>=2000 and steps>1,'filtered saved toys must be verified incrementally')
C_ToyBox.GetToyFromIndex,PlayerHasToy=oldToyIndex,oldHasToy
C_MountJournal.GetMountInfoByID=oldInfo
print('Utility Bar bounded discovery performance tests PASS')

named,created,timers={},{},{}
activeProfile='One'
ArmoryPrototypeDB={}
C_Container.GetContainerItemID=function(bag) if bag==0 then return 101 elseif bag==5 then return 102 end end
C_Item.GetItemSpell=function() return 'Use',1000 end
C_MountJournal.GetMountIDs=function() return {301,302} end
C_MountJournal.GetMountInfoByID=oldInfo
C_ToyBox.GetNumFilteredToys=function() return 2 end
local categoryNS={
 ModuleManager={IsEnabled=function() return true end},
 ProfileManager=profileManager(function() return activeProfile end),
 LayoutManager={Register=function() return true end},
}
loadUtility(categoryNS)
local smart=categoryNS.UtilityBar
smart:Discover();drain()
assert(smart:SetCategoryEntry('custom','item',101,true))
assert(smart:SetCategoryEntry('custom','item',102,true))
root=named.ArmoryUtilityBarFrame
assert(category('custom') and category('mounts') and category('toys'))
local visible=0
for i=1,24 do local b=named['ArmoryUtilityCategory'..i];if b and b.shown then visible=visible+1 end end
assert(visible==3,'discovered actions must be grouped into category buttons')
Enum.ItemClass={Consumable=0,Questitem=12}
Enum.ItemConsumableSubclass={Bandage=7,Elixir=2,Flasksphials=3}
C_Item.GetItemInfoInstant=function(id)
 return id,'Consumable','Bandage','',0,0,id==101 and 7 or 1
end
categoryNS.UtilityClassification:Invalidate(101)
smart:Discover();drain()
assert(category('healing') and category('healing').entry.id==101,
 'verified bandage subclass should populate the healing category')
C_Item.GetItemInfoInstant=nil
categoryNS.UtilityClassification:Invalidate(101)
smart:Discover();drain()
assert(smart:SetCategoryOption('mounts','enabled',false) and not category('mounts'))
assert(smart:SetCategoryOption('mounts','enabled',true) and category('mounts'))
local before=smart:GetCategories()
assert(smart:MoveCategory('mana',-1))
assert(smart:GetCategories()[1].id=='mana' and before[1].id=='healing','category ordering must persist')
assert(smart:MoveCategoryBefore('healing','mana'))
local reordered=smart:GetCategories()
assert(reordered[1].id=='healing' and reordered[2].id=='mana' and reordered[3].id=='food',
 'drag reorder must preserve other categories')
assert(smart:MoveCategoryBefore('mana','healing'))
assert(smart:SetCategoryEntry('healing','item',101,true))
assert(smart:SetCategoryEntry('healing','item',102,true))
assert(smart:SetCategoryOption('healing','preferred','item:102'))
assert(category('healing').entry.id==102,'preferred action must be primary')
assert(smart:SetCategoryOption('healing','preferredIcon','item:101'))
assert(category('healing').icon.texture==102 and category('healing').entry.id==102
 and smart:GetConfig().categories.healing.preferred=='item:102',
 'the visible icon must match the preferred secure action')
combat=true
assert(smart:SetCategoryOption('healing','preferredIcon','item:102') and smart.pending)
assert(category('healing').icon.texture==102,'icon updates must defer in combat')
combat=false
assert(smart:Refresh() and category('healing').icon.texture==102)
assert(smart:SetCategoryOption('healing','preferredIcon','item:101'))
assert(smart:SetCategoryEntry('mounts','toy',201,true))
local mountChoices=smart:GetCategoryChoices('mounts')
assert(#mountChoices==1 and mountChoices[1].kind=='mount' and mountChoices[1].id==301,
 'mount category choices must exclude unrelated assigned toys')
assert(not smart:SetCategoryOption('mounts','preferredIcon','toy:201'),
 'an unrelated entry cannot become the preferred icon')
assert(smart:SetCategoryEntry('mounts','toy',201,false))
assert(smart:SetCategoryOption('healing','direction','RIGHT'))
clickCategory('healing')
assert(named.ArmoryUtilityPopup1.entry.id==102 and named.ArmoryUtilityPopup1.point[4]>0,
 'popup must contain alternatives in the configured direction')
assert(smart:SetCategoryOption('healing','popup',false))
assert(not named.ArmoryUtilityPopup1.shown)
assert(smart:SetCategoryExclusion('healing','item',101,true))
assert(#smart:GetCategoryEntries('healing')==1,'category exclusion must remove only that membership')
local eligibleHealing=smart:GetCategoryChoices('healing')
local editableHealing=smart:GetCategoryChoices('healing',true)
assert(#eligibleHealing==1 and #editableHealing==2,
 'excluded entries must remain available to the exclusion toggle but not preference choices')
local ok,customID=smart:CreateCategory('Travel')
assert(ok and smart:SetCategoryEntry(customID,'toy',201,true))
assert(category(customID) and category(customID).entry.id==201,'custom category must contain its assigned action')
local customChoices=smart:GetCategoryChoices(customID)
assert(#customChoices==1 and customChoices[1].kind=='toy' and customChoices[1].id==201)
assert(smart:SetDisplayOption('buttonSize',44) and smart:SetDisplayOption('perRow',3))
assert(not smart:SetDisplayOption('buttonSize',100),'invalid display values must be rejected')
activeProfile='Two';smart:OnProfileChanged();drain()
assert(not smart:GetConfig().customCategories[customID], 'custom categories must be profile-specific')
activeProfile='One';smart:OnProfileChanged();drain()
assert(smart:GetConfig().customCategories[customID]=='Travel' and category(customID),
 'custom categories and assignments must survive profile switches')
named,created={},{}
local reloadNS={
 ModuleManager={IsEnabled=function() return true end},
 ProfileManager=profileManager(function() return activeProfile end),
 LayoutManager={Register=function() return true end},
}
loadUtility(reloadNS)
reloadNS.UtilityBar:Discover();drain()
local restored=reloadNS.UtilityBar:GetConfig()
assert(restored.customCategories[customID]=='Travel' and restored.categories.healing.preferred=='item:102'
 and restored.categories.healing.preferredIcon=='item:101'
 and restored.categories.healing.direction=='RIGHT' and restored.categoryOrder[1]=='mana'
 and restored.buttonSize==44,'reload must restore category, popup, order and appearance settings')

local legacy={auto=true,items=true,mounts=true,toys=true,entries={{kind='toy',id=999}},
 favorites={['toy:999']=true},excluded={},placement={['toy:999']='drawer'}}
ArmoryPrototypeDB={utilityBarProfiles={Legacy=legacy}}
local migration={
 ProfileManager=profileManager(function() return 'Legacy' end),
 ProfileSchema={DeepCopy=function(_,value)
  local function copy(t) local r={};for k,v in pairs(t) do r[k]=type(v)=='table' and copy(v) or v end;return r end
  return copy(value)
 end},
}
CreateFrame=nil
loadUtility(migration)
local migrated=migration.UtilityBar:GetConfig()
assert(migrated~=legacy and migrated.entries[1].id==999 and migrated.favorites['toy:999']
 and migrated.placement['toy:999']=='drawer' and legacy.categories==nil,
 'legacy migration must preserve unavailable entries and leave the historical data unchanged')
assert(migration.UtilityBar:GetConfig()==migrated,'migration must be repeatable')
print('Utility Bar category, popup, profile and migration tests PASS')

named,created,timers={},{},{}
CreateFrame=makeFrame
combat=false
activeProfile='HybridA'
ArmoryPrototypeDB={}
local hybridEnabled=true
local bagItems={241304,241305,241300,242303,999001}
local usability,requirements={},{}
local bagScans,tooltipReads=0,0
C_Container={
 GetContainerNumSlots=function(bag) bagScans=bagScans+1;return bag==0 and #bagItems or 0 end,
 GetContainerItemID=function(bag,slot) return bag==0 and bagItems[slot] or nil end,
}
C_Item={
 GetItemSpell=function() return 'Use',1000 end,
 GetItemIconByID=function(id) return id end,
 GetItemInfoInstant=function(id) return id,'Consumable','Potion','',0,0,1 end,
 GetItemInfo=function(id) return 'Item','link',1,1,requirements[id] or 1 end,
 IsUsableItem=function(id) return usability[id]~=false end,
}
UnitLevel=function() return 90 end
Enum.TooltipDataLineType={ItemSpellTriggerOnUse=44}
ITEM_SPELL_TRIGGER_ONUSE='Use:'
C_Spell={GetSpellDescription=function(id)
 if id==1236648 then return 'Localized mana restoration.' end
 return 'Other description '..id
end}
C_TooltipInfo={GetBagItem=function()
 tooltipReads=tooltipReads+1
 return {lines={{type=44,leftText='Use: Localized mana restoration.'}}}
end}
C_MountJournal.GetMountIDs=function() return {} end
C_ToyBox.GetNumFilteredToys=function() return 0 end
PlayerHasToy=function(id) return id==140192 end
local hybridNS={
 ModuleManager={IsEnabled=function() return hybridEnabled end},
 ProfileManager=profileManager(function() return activeProfile end),
 LayoutManager={Register=function() return true end},
}
loadUtility(hybridNS)
local hybrid=hybridNS.UtilityBar
hybrid:Discover();drain()
assert(hybrid:SetCategoryOption('healing','clickBehavior','quick'))
assert(hybrid:SetCategoryOption('hearthstones','clickBehavior','quick'))
root=named.ArmoryUtilityBarFrame
local hybridEvents
for _,f in ipairs(created) do if f.events.BAG_UPDATE_DELAYED then hybridEvents=f;break end end
assert(hybridEvents and category('healing').entry.id==241304,
 'automatic selection must use curated priority, not bag order')
assert(category('mana') and category('food') and category('drinks'))
assert(not category('food'):GetAttribute('type') and not category('food'):GetAttribute('type1')
 and category('food'):GetAttribute('type2')=='item',
 'the default category must use its action only on right-click')
clickCategory('food')
assert(named.ArmoryUtilityPopup1.shown and named.ArmoryUtilityPopup1.point[2]==category('food'))
clickCategory('food')
assert(not named.ArmoryUtilityPopup1.shown,'second category click closes the drawer')
clickCategory('food');clickCategory('mana')
assert(named.ArmoryUtilityPopup1.shown and named.ArmoryUtilityPopup1.point[2]==category('mana'),
 'opening another category must replace the open drawer')
clickCategory('mana')
for _,child in ipairs(root.children) do assert(child.text~='+','there must be no separate expansion buttons') end
assert(hybrid:GetCategoryIcon('healing')~='Interface\\Icons\\INV_Misc_QuestionMark')
assert(hybrid:GetCategoryIcon('healing',{kind='item',id=241304})==241304)
local itemIcon=C_Item.GetItemIconByID
C_Item.GetItemIconByID=function() return 134400 end
assert(hybrid:GetCategoryIcon('healing',{kind='item',id=241304})==hybrid:GetCategoryIcon('healing'),
 'placeholder item metadata must fall back to a recognizable category icon')
C_Item.GetItemIconByID=itemIcon
local data=hybridNS.UtilityClassificationData
local originalPriority=data.items[241305].priority
data.items[241305].priority=99;data.version=data.version+1;hybrid:Refresh()
assert(category('healing').entry.id==241305)
assert(hybrid:SetCategoryOption('healing','strongestFirst',false))
assert(category('healing').entry.id==241304,'disabling strongest-first must use deterministic fallback')
assert(hybrid:SetCategoryOption('healing','strongestFirst',true))
data.items[241305].priority=originalPriority;data.version=data.version+1;hybrid:Discover();drain()
category('healing').scripts.OnClick(category('healing'),'LeftButton')
assert(named.ArmoryUtilityPopup1.shown,'left clicking must open the drawer even for legacy quick use')
category('healing').scripts.OnClick(category('healing'),'RightButton')
assert(named.ArmoryUtilityPopup1.entry.id==241304 and named.ArmoryUtilityPopup2.entry.id==241305,
 'right clicking must not close the drawer, which sorts the stronger potion first')
category('healing').scripts.OnClick(category('healing'),'LeftButton')
assert(hybrid:Move('item',241305,-1))
assert(category('healing').entry.id==241305,'manual order must override curated ranking')
hybrid:GetConfig().order={};hybrid:Refresh()
assert(category('healing'):GetAttribute('type2')=='item'
 and category('healing'):GetAttribute('item2')=='item:241304')
local verifiedUsability=C_Item.IsUsableItem
C_Item.IsUsableItem=nil
hybrid:Refresh()
assert(not category('healing').entry and not category('healing'):GetAttribute('type2'),
 'automatic selection must fail closed if item usability is unavailable')
C_Item.IsUsableItem=verifiedUsability
hybrid:Refresh()
local initialTooltips=tooltipReads
bagScans=0
for _=1,100 do hybridEvents.scripts.OnEvent(hybridEvents,'BAG_UPDATE_DELAYED') end
drain()
assert(bagScans==6 and tooltipReads==initialTooltips,
 '100 bag events must coalesce into one scan without re-parsing unchanged items')
bagScans=0
for _=1,100 do hybridEvents.scripts.OnEvent(hybridEvents,'ITEM_DATA_LOAD_RESULT',999001,true) end
drain()
assert(bagScans==0 and tooltipReads==initialTooltips+1,
 'relevant metadata events must coalesce into one targeted cache invalidation')

usability[241304]=false
hybrid:Refresh()
assert(category('healing').entry.id==241305,'known unusable items must not be selected automatically')
usability[241304]=true
requirements[241304]=91
hybrid:Refresh()
assert(category('healing').entry.id==241305,'items above the player level must not be selected')
requirements[241304]=1
assert(hybrid:SetCategoryOption('healing','preferred','item:241305'))
assert(category('healing').entry.id==241305,'a usable explicit preference must win')
category('healing').scripts.OnClick(category('healing'),'LeftButton')
assert(named.ArmoryUtilityPopup1.entry.id==241305,'preferred action must lead the drawer')
category('healing').scripts.OnClick(category('healing'),'LeftButton')
usability[241305]=false
hybrid:Refresh()
assert(category('healing').entry.id==241304,'an unusable preference must not win automatically')
assert(hybrid:SetCategoryOption('healing','automatic',false))
assert(not category('healing').entry,'manual priority must not activate an unusable player selection')
assert(hybrid:SetCategoryOption('healing','preferred',nil))
assert(not category('healing').entry and not category('healing'):GetAttribute('type2'),
 'manual priority without a preference must not choose an action')
assert(hybrid:SetCategoryOption('healing','automatic',true))
usability[241305]=true

local function hasMember(id,itemID)
 for _,entry in ipairs(hybrid:GetCategoryEntries(id)) do
  if entry.kind=='item' and entry.id==itemID then return true end
 end
 return false
end
assert(hasMember('food',242303) and hasMember('drinks',242303))
assert(hybrid:SetCategoryOption('food','preferred','item:242303'))
assert(hasMember('food',242303) and hasMember('drinks',242303),
 'preferring an automatically classified combo food must not remove its other membership')
assert(hybrid:SetCategoryOption('food','preferred',nil))
assert(hybrid:SetClassificationOverride('mana','item',242303))
assert(hasMember('mana',242303) and not hasMember('food',242303) and not hasMember('drinks',242303))
assert(hybrid:SetCategoryEntry('healing','item',242303,true))
assert(hybrid:SetCategoryEntry('custom','item',242303,true))
assert(hasMember('healing',242303) and hasMember('custom',242303) and not hasMember('food',242303),
 'explicit multi-category assignments must override automatic classification')
assert(hybrid:SetClassificationOverride(nil,'item',242303))
assert(hybrid:GetConfig().classificationOverrides['item:242303']==false)
assert(hasMember('food',242303) and hasMember('drinks',242303)
 and not hasMember('healing',242303) and not hasMember('custom',242303))
assert(hybrid:GetConfig().categories.healing.assigned['item:242303'],
 'restoring automatic membership must retain historical assignments')
assert(hybrid:SetCategoryExclusion('food','item',242303,true))
assert(not hasMember('food',242303) and hasMember('drinks',242303))
assert(hybrid:Exclude('item',242303,true) and not hasMember('drinks',242303))
assert(hybrid:Exclude('item',242303,false))
assert(hybrid:Add('toy',140192));drain()
local hearth=category('hearthstones')
assert(hearth and hearth.entry.id==140192 and hearth:GetAttribute('type2')=='toy'
 and hearth:GetAttribute('toy2')==140192,'hearthstone toys must retain secure toy activation')

assert(hybrid:SetClassificationOverride('mana','item',242303))
activeProfile='HybridB';hybrid:OnProfileChanged();drain()
assert(not hybrid:GetConfig().classificationOverrides['item:242303'] and hasMember('food',242303),
 'classification overrides must be profile-specific')
activeProfile='HybridA';hybrid:OnProfileChanged();drain()
assert(hybrid:GetConfig().classificationOverrides['item:242303']=='mana' and hasMember('mana',242303),
 'classification overrides must survive profile switches')

combat=true
local lockedAction=category('healing')
local before=lockedAction:GetAttribute('item2')
usability[241304]=false
bagItems[5]=999002
hybridEvents.scripts.OnEvent(hybridEvents,'BAG_UPDATE_DELAYED')
local beforeCombatTooltips=tooltipReads
drain()
assert(lockedAction:GetAttribute('item2')==before and tooltipReads==beforeCombatTooltips
 and hybridNS.UtilityClassification:HasDeferred(),
 'combat discovery must retain secure attributes and defer tooltip parsing')
combat=false
hybridEvents.scripts.OnEvent(hybridEvents,'PLAYER_REGEN_ENABLED')
drain()
assert(category('healing'):GetAttribute('item2')=='item:241305' and tooltipReads==beforeCombatTooltips+1
 and not hybridNS.UtilityClassification:HasDeferred(),
 'leaving combat must apply the usable selection and deferred classification')

assert(hybrid:Add('item',241305))
assert(hybrid:SetOption('auto',false));drain()
assert(category('healing') and category('healing'):GetAttribute('item2')=='item:241305',
 'saved manual items must remain eligible for quick use with discovery disabled')

hybridEnabled=false
hybrid:OnModuleChanged()
bagScans,tooltipReads=0,0
for _=1,100 do hybridEvents.scripts.OnEvent(hybridEvents,'BAG_UPDATE_DELAYED') end
drain()
assert(bagScans==0 and tooltipReads==0,'disabled Utility Bar must not classify or scan')
print('Utility hybrid priority, override, performance, profile and secure tests PASS')

named,created,timers={},{},{}
ArmoryPrototypeDB={};activeProfile='Favorites';combat=false
local mountFavorite,mountUsable,toyFavorite=true,true,true
C_MountJournal.GetMountIDs=function() return {301,302,303,304} end
C_MountJournal.GetMountInfoByID=function(id)
 return 'Localized mount '..id,900+id,88,false,id~=303 and mountUsable,1,
  id~=302 and mountFavorite,false,nil,id==304,true
end
C_ToyBox.GetNumFilteredToys=function() return 2 end
C_ToyBox.GetToyFromIndex=function(i) return 200+i end
C_ToyBox.GetToyInfo=function(id) return id,'Localized toy '..id,99,id==201 and toyFavorite end
PlayerHasToy=function(id) return id==201 end
local favoritesNS={ModuleManager={IsEnabled=function() return true end},
 ProfileManager=profileManager(function() return activeProfile end),LayoutManager={Register=function() return true end}}
loadUtility(favoritesNS)
local favorites=favoritesNS.UtilityBar
favorites:Discover();drain()
assert(favorites:GetEntryName({kind='mount',id=301})=='Localized mount 301')
assert(favorites:GetEntryName({kind='toy',id=201})=='Localized toy 201')
local mountInfoReads=0
local mountInfoAPI=C_MountJournal.GetMountInfoByID
C_MountJournal.GetMountInfoByID=function(...) mountInfoReads=mountInfoReads+1;return mountInfoAPI(...) end
for _=1,100 do
 assert(favorites:GetEntryName({kind='mount',id=301})=='Localized mount 301')
 assert(favorites:GetCategoryIcon('mounts',{kind='mount',id=301})==88)
end
assert(mountInfoReads==0,'Settings labels and icons must reuse discovered collection metadata')
C_MountJournal.GetMountInfoByID=mountInfoAPI
local found={}
for _,entry in ipairs(favorites:GetEntries()) do found[entry.kind..':'..entry.id]=true end
assert(found['mount:301'] and found['toy:201'] and not found['mount:302']
 and found['mount:303'] and found['mount:304'] and not found['toy:202'])
local hiddenFavorite
for _,entry in ipairs(favorites:GetCategoryEntries('mounts')) do
 if entry.id==304 then hiddenFavorite=entry end
end
assert(hiddenFavorite and not hiddenFavorite.usable,
 'a collected favorite hidden on this character must remain listed but unusable')
local mountScans=0
local getMountIDs=C_MountJournal.GetMountIDs
C_MountJournal.GetMountIDs=function() mountScans=mountScans+1;return getMountIDs() end
local favoritesEvents
for _,f in ipairs(created) do if f.events.TOYS_UPDATED then favoritesEvents=f;break end end
assert(favoritesEvents)
assert(not favorites:GetCollectionDebugCounters(),
 'collection performance counters must be disabled by default')
assert(favorites:SetCollectionDebugging(true))
favorites.ToyCache:Invalidate('test collection update')
favorites:Discover();drain()
assert(favorites.MountCache:Refresh())
local counters=assert(favorites:GetCollectionDebugCounters())
assert(counters.mountScanCount==1 and counters.toyScanCount==1
 and counters.mountRefreshCount==1 and counters.toyRefreshCount==1 and counters.mountCacheHits==1,
 'debug counters must report scans, completed refreshes and clean cache hits')
assert(favorites:SetCollectionDebugging(false))
local savedCollection=ArmoryPrototypeDB.utilityBarCollectionCache
assert(savedCollection.schemaVersion==1 and #savedCollection.mountEntries==4
 and savedCollection.mountEntries[1].usable==nil,
 'only serializable mount metadata should be persisted')
local mountGeneration=favorites.MountCache:GetGeneration()
favorites:Discover();drain()
assert(favorites.MountCache:GetGeneration()==mountGeneration,
 'an unchanged mount snapshot must not increment its generation')
mountScans=0
local getToyCount=C_ToyBox.GetNumFilteredToys
local unrelatedToyScans=0
C_ToyBox.GetNumFilteredToys=function(...)
 unrelatedToyScans=unrelatedToyScans+1
 return getToyCount(...)
end
for _=1,10 do favoritesEvents.scripts.OnEvent(favoritesEvents,'BAG_UPDATE_DELAYED') end
favoritesEvents.scripts.OnEvent(favoritesEvents,'PLAYER_ENTERING_WORLD')
drain()
assert(favorites:MoveCategory('mana',-1))
clickCategory('mounts')
clickCategory('mounts')
drain()
assert(mountScans==0 and unrelatedToyScans==0,
 'bag events, entering the world, category reordering and popup access must not rescan collections')
C_ToyBox.GetNumFilteredToys=getToyCount
assert(favorites:SetCategoryOption('mounts','source','all'))
local allMounts={}
for _,entry in ipairs(favorites:GetCategoryEntries('mounts')) do allMounts[entry.id]=entry end
assert(allMounts[301] and allMounts[302] and allMounts[303] and allMounts[304]
 and not allMounts[304].usable,'All Collected must include nonfavorites and unavailable collected mounts')
local sortedMounts=favorites:GetCategoryState('mounts').entries
assert(sortedMounts[1].id==301 and sortedMounts[2].id==303
 and sortedMounts[3].id==304 and sortedMounts[4].id==302,
 'mount drawers must sort favorites before nonfavorites and then by name')
assert(not favorites:SetCategoryOption('mounts','source','invalid') and mountScans==0,
 'changing mount source must reuse the current collection snapshot')
activeProfile='FavoritesOther'
favorites:OnProfileChanged();drain()
assert(favorites:GetConfig().categories.mounts.source==nil,
 'mount source must default independently in another profile')
activeProfile='Favorites'
favorites:OnProfileChanged();drain()
assert(favorites:GetConfig().categories.mounts.source=='all' and mountScans==0,
 'profile changes must restore mount source and reuse a clean session snapshot')
assert(favorites:SetCategoryOption('mounts','source','favorites'))
assert(favorites:SetCategoryOption('mounts','enabled',false))
assert(not favoritesEvents.events.NEW_MOUNT_ADDED
 and not favoritesEvents.events.MOUNT_JOURNAL_USABILITY_CHANGED,
 'disabled mount categories must not register mount collection events')
favorites:Discover();drain()
assert(mountScans==0,'disabled mount categories must not scan the mount journal')
assert(favorites:SetCategoryOption('mounts','enabled',true));drain()
assert(mountScans==1,'re-enabling a dirty mount category must refresh it once')
mountScans=0
for _=1,10 do
 favoritesEvents.scripts.OnEvent(favoritesEvents,'COMPANION_UPDATE','CRITTER')
 favoritesEvents.scripts.OnEvent(favoritesEvents,'COMPANION_UPDATE','MOUNT')
end
drain()
assert(mountScans==0,'nearby companion updates must not rescan the mount collection')
for _=1,10 do favoritesEvents.scripts.OnEvent(favoritesEvents,'NEW_MOUNT_ADDED') end
assert(#timers==1 and timers[1].delay==0.25,
 'mount invalidations must share a 250ms debounce timer')
drain()
assert(mountScans==1 and favorites.MountCache:GetGeneration()==mountGeneration,
 'repeated invalidations must produce one refresh without changing an identical generation')
local previousMountInfo=C_MountJournal.GetMountInfoByID
local scanDepth,maxScanDepth,injected=0,0,false
C_MountJournal.GetMountInfoByID=function(...)
 scanDepth=scanDepth+1
 maxScanDepth=math.max(maxScanDepth,scanDepth)
 if not injected then
  injected=true
  for _=1,10 do favoritesEvents.scripts.OnEvent(favoritesEvents,'NEW_MOUNT_ADDED') end
 end
 local values={previousMountInfo(...)}
 scanDepth=scanDepth-1
 return unpack(values,1,11)
end
mountScans=0
favorites.MountCache:Invalidate('test')
assert(favorites.MountCache:Refresh());drain()
assert(mountScans==2 and maxScanDepth==1,
 'invalidations during a scan must trigger one subsequent nonrecursive scan')
C_MountJournal.GetMountInfoByID=previousMountInfo
local toyScans=0
local getFilteredToys=C_ToyBox.GetNumFilteredToys
C_ToyBox.GetNumFilteredToys=function() toyScans=toyScans+1;return getFilteredToys() end
assert(favorites:SetCategoryOption('toys','enabled',false))
assert(not favoritesEvents.events.TOYS_UPDATED)
favorites:Discover();drain()
assert(toyScans==0,'disabled toy categories must not scan the Toy Box')
assert(favorites:SetCategoryOption('toys','enabled',true));drain()
C_ToyBox.GetNumFilteredToys=getFilteredToys
C_MountJournal.GetMountIDs=getMountIDs
assert(favorites:Favorite('mount',301,true) and favorites:Favorite('toy',201,true))
mountFavorite=false;toyFavorite=false
favorites.ToyCache:Invalidate('favorite changed')
favorites:Discover();drain()
local state=favorites:GetConfig()
assert(state.favorites['mount:301'] and state.favorites['toy:201'])
assert(#favorites:GetCategoryEntries('mounts')==0 and #favorites:GetCategoryEntries('toys')==0)
mountFavorite=true;toyFavorite=true;mountUsable=false
favorites.ToyCache:Invalidate('favorite changed')
favorites:Discover();drain()
for _,entry in ipairs(favorites:GetCategoryEntries('mounts')) do assert(not entry.available) end
C_ToyBox.GetNumFilteredToys=function() return 0 end
toyFavorite=false
favoritesEvents.scripts.OnEvent(favoritesEvents,'TOYS_UPDATED');drain()
assert(#favorites:GetCategoryEntries('toys')==0 and state.favorites['toy:201'])
toyFavorite=true
favoritesEvents.scripts.OnEvent(favoritesEvents,'TOYS_UPDATED');drain()
assert(favorites:GetCategoryEntries('toys')[1].available,
 'favorite updates must reverify saved toys even when Toy Box filters hide them')
print('Utility favorites, eligibility and localized names PASS')

named,created,timers={},{},{}
ArmoryPrototypeDB={unrelated={sentinel='unchanged'}};activeProfile='Integrity';combat=false
local mountUsability={[140192]=true,[302]=true}
local mountSpellUnavailable=false
local mountActive
C_Container.GetContainerNumSlots=function(bag) return bag==0 and 1 or 0 end
C_Container.GetContainerItemID=function(bag) if bag==0 then return 140192 end end
C_Item.GetItemSpell=function() return 'Use',8690 end
C_Item.GetItemIconByID=function() return 93 end
C_Item.IsUsableItem=function() return true end
C_MountJournal.GetMountIDs=function() return {140192,302} end
C_MountJournal.GetMountInfoByID=function(id)
 local spell=id==140192 and 333001 or 333002
 if id==302 and mountSpellUnavailable then spell=nil end
 return 'Mount '..id,spell,id==140192 and 91 or 92,
  mountActive==id,mountUsability[id],1,true,false,nil,false,true
end
C_ToyBox.GetNumFilteredToys=function() return 2 end
C_ToyBox.GetToyFromIndex=function(i) return i==1 and 140192 or 201 end
C_ToyBox.GetToyInfo=function(id) return id,'Toy '..id,id==140192 and 94 or 95,true end
PlayerHasToy=function(id) return id==140192 or id==201 end
C_SpellBook={IsSpellKnown=function(id) return id==140192 end}
C_Spell={
 GetSpellInfo=function(id) return {name='Spell '..id} end,
 GetSpellTexture=function() return 96 end,
 IsSpellUsable=function() return true end,
}
local integrityNS={ModuleManager={IsEnabled=function() return true end},
 ProfileManager=profileManager(function() return activeProfile end),LayoutManager={Register=function() return true end}}
loadUtility(integrityNS)
local integrity=integrityNS.UtilityBar
integrity:Discover();drain()
assert(integrity:Add('spell',140192))
assert(integrity:SetCategoryEntry('custom','spell',140192,true))
assert(integrity:SetCategoryEntry('custom','toy',140192,true))
assert(integrity:SetCategoryEntry('mounts','toy',201,true))
assert(integrity:SetCategoryOption('mounts','clickBehavior','quick'))
local function identities(entries)
 local result={}
 for _,entry in ipairs(entries) do result[entry.kind..':'..entry.id]=entry end
 return result
end
local mounts=identities(integrity:GetCategoryEntries('mounts'))
local hearthstones=identities(integrity:GetCategoryEntries('hearthstones'))
local toys=identities(integrity:GetCategoryEntries('toys'))
local custom=identities(integrity:GetCategoryEntries('custom'))
assert(mounts['mount:140192'] and mounts['mount:302'] and not mounts['toy:201'])
assert(hearthstones['item:140192'] and hearthstones['toy:140192'] and not toys['toy:140192']
 and toys['toy:201'] and custom['toy:140192'] and custom['spell:140192'],
 'typed identities and Hearthstone/custom memberships must stay independent')
assert(integrity:GetEntryName(custom['spell:140192'])=='Spell 140192'
 and integrity:GetCategoryIcon('custom',custom['spell:140192'])==96)
assert(integrity:SetCategoryOption('custom','clickBehavior','quick'))
assert(integrity:SetCategoryOption('custom','preferred','spell:140192'))
assert(category('custom'):GetAttribute('spell2')==140192)
assert(integrity:SetCategoryOption('mounts','preferred','mount:140192'))
assert(integrity:SetCategoryOption('mounts','preferredIcon','mount:302'))
assert(category('mounts').entry.id==140192 and not category('mounts'):GetAttribute('type2')
 and category('mounts').icon.texture==91,
 'mount category icon must match the right-click action, not an independent preferred icon')
for index=1,24 do
 local button=named['ArmoryUtilityCategory'..index]
 if button and button.shown and button.entry then
  assert(not button:GetAttribute('type') and not button:GetAttribute('type1'),
   'left-click must not activate any category action')
  if button.entry.kind~='mount' then
   assert(button:GetAttribute('type2')==button.entry.kind,
    'every non-mount category must configure its action for right-click')
  end
  local id=button.categoryID
  clickCategory(id)
  local popup=named.ArmoryUtilityPopup1
  assert(popup.shown and popup.point[2]==button and not popup:GetAttribute('type')
   and not popup:GetAttribute('type1'),'left-click must open each category drawer')
  if popup.entry.kind~='mount' then
   assert(popup:GetAttribute('type2')==popup.entry.kind,
    'every non-mount drawer action must be configured for right-click')
  end
  button.scripts.OnClick(button,'RightButton')
  assert(popup.shown and popup.point[2]==button,'right-click must not toggle the drawer')
  clickCategory(id)
  assert(not popup.shown,'second left-click must close the drawer')
 end
end
clickCategory('mounts')
local firstMount=named.ArmoryUtilityPopup1
assert(firstMount.entry.id==140192 and not firstMount:GetAttribute('type2'),
 'mount drawer entries must use the Mount Journal rather than a secure macro')
local oldSummons=#summoned
firstMount.scripts.OnClick(firstMount,'LeftButton')
assert(#summoned==oldSummons,'left-clicking a mount entry must not summon')
firstMount.scripts.OnClick(firstMount,'RightButton')
assert(#summoned==oldSummons+1 and summoned[#summoned]==140192,
 'the selected mount drawer entry must summon its own mount ID')
clickCategory('toys')
assert(named.ArmoryUtilityPopup1.entry.kind=='toy' and named.ArmoryUtilityPopup1:GetAttribute('type2')=='toy'
 and not named.ArmoryUtilityPopup1:GetAttribute('type1'),
 'reused drawer buttons must use only right-click secure attributes')
clickCategory('toys')
assert(not integrity:SetCategoryOption('mounts','preferred','toy:201')
 and not integrity:SetCategoryOption('mounts','preferredIcon','toy:201'))
local settings=integrity:GetConfig().categories.mounts
assert(settings.preferred=='mount:140192' and settings.preferredIcon=='mount:302')
local integrityEvents
for _,f in ipairs(created) do if f.events.MOUNT_JOURNAL_USABILITY_CHANGED then integrityEvents=f;break end end
mountUsability[140192]=false
mountSpellUnavailable=true
integrityEvents.scripts.OnEvent(integrityEvents,'MOUNT_JOURNAL_USABILITY_CHANGED');drain()
assert(settings.preferred=='mount:140192' and category('mounts').entry.id==302,
 'a usable mount must not require spell metadata for its mount-ID action')
local state=integrity:GetCategoryState('mounts')
assert(state.discoveredCount==2 and state.eligibleCount==2 and state.usableCount==1
 and identities(state.entries)['mount:140192'].usable==false)
clickCategory('mounts')
local unavailable
for i=1,2 do
 local button=named['ArmoryUtilityPopup'..i]
 if button.entry.id==140192 then unavailable=button end
end
assert(unavailable and not unavailable:GetAttribute('type2'),
 'an unusable eligible mount remains in the drawer without a secure action')
clickCategory('mounts')
settings.preferredIcon='toy:201'
mountUsability[302]=false
integrityEvents.scripts.OnEvent(integrityEvents,'MOUNT_JOURNAL_USABILITY_CHANGED');drain()
assert(category('mounts') and not category('mounts').entry
 and not category('mounts'):GetAttribute('type2')
 and category('mounts').icon.texture==integrity:GetCategoryIcon('mounts')
 and settings.preferredIcon=='toy:201' and settings.preferred=='mount:140192',
 'an invalid saved icon must fall back while an unavailable populated category stays visible')
assert(integrity:SetCategoryOption('mounts','enabled',false) and not category('mounts'))
assert(integrity:SetCategoryOption('mounts','enabled',true) and category('mounts'))
assert(not category('mana'))
assert(integrity:SetCategoryOption('mana','showEmpty',true) and category('mana'))
assert(integrity:SetCategoryOption('mana','showEmpty',false) and not category('mana'))
mountUsability[140192]=true
integrityEvents.scripts.OnEvent(integrityEvents,'MOUNT_JOURNAL_USABILITY_CHANGED');drain()
assert(category('mounts').entry.id==140192)
combat=true
local combatSummons=#summoned
category('mounts').scripts.OnClick(category('mounts'),'RightButton')
assert(#summoned==combatSummons,'mount use must fail closed in combat')
mountUsability[140192]=false
integrityEvents.scripts.OnEvent(integrityEvents,'MOUNT_JOURNAL_USABILITY_CHANGED');drain()
assert(category('mounts').entry.id==140192 and integrity.pending)
combat=false
integrityEvents.scripts.OnEvent(integrityEvents,'PLAYER_REGEN_ENABLED');drain()
assert(not category('mounts').entry and settings.preferred=='mount:140192')
activeProfile='IntegrityOther';integrity:OnProfileChanged();drain()
activeProfile='Integrity';integrity:OnProfileChanged();drain()
assert(integrity:GetConfig().categories.mounts.preferred=='mount:140192'
 and integrity:GetConfig().categories.mounts.preferredIcon=='toy:201'
 and identities(integrity:GetCategoryEntries('custom'))['spell:140192']
 and ArmoryPrototypeDB.unrelated.sentinel=='unchanged')
named,created={},{}
local integrityReload={ModuleManager={IsEnabled=function() return true end},
 ProfileManager=profileManager(function() return activeProfile end),LayoutManager={Register=function() return true end}}
loadUtility(integrityReload)
integrityReload.UtilityBar:Discover();drain()
assert(integrityReload.UtilityBar:GetConfig().categories.mounts.preferred=='mount:140192'
 and integrityReload.UtilityBar:GetConfig().categories.mounts.preferredIcon=='toy:201'
 and identities(integrityReload.UtilityBar:GetCategoryEntries('custom'))['spell:140192']
 and ArmoryPrototypeDB.unrelated.sentinel=='unchanged',
 'reload must preserve typed custom entries and unavailable preferences')
local recent=integrityReload.UtilityBar
local recentEvents
for _,f in ipairs(created) do if f.events.PLAYER_MOUNT_DISPLAY_CHANGED then recentEvents=f;break end end
assert(recentEvents and recent:SetCategoryOption('mounts','keepLastUsed',true))
mountUsability[140192],mountUsability[302]=true,true
recentEvents.scripts.OnEvent(recentEvents,'MOUNT_JOURNAL_USABILITY_CHANGED');drain()
assert(category('mounts').entry.id==140192)
clickCategory('mounts')
local secondMount
for i=1,2 do
 local button=named['ArmoryUtilityPopup'..i]
 if button.entry.id==302 then secondMount=button end
end
assert(secondMount)
local beforeRecent=#summoned
local summonByID=C_MountJournal.SummonByID
C_MountJournal.SummonByID=function() error('summon unavailable') end
secondMount.scripts.OnClick(secondMount,'RightButton')
assert(not ArmoryPrototypeDB.utilityBarRecentMounts,'a rejected summon must not be remembered')
C_MountJournal.SummonByID=summonByID
secondMount.scripts.OnClick(secondMount,'RightButton')
assert(#summoned==beforeRecent+1 and summoned[#summoned]==302)
recentEvents.scripts.OnEvent(recentEvents,'PLAYER_MOUNT_DISPLAY_CHANGED')
assert(not ArmoryPrototypeDB.utilityBarRecentMounts,
 'an attempted or failed summon must not become the last used mount')
mountActive=302
recentEvents.scripts.OnEvent(recentEvents,'PLAYER_MOUNT_DISPLAY_CHANGED')
assert(ArmoryPrototypeDB.utilityBarRecentMounts.CharacterOne.Integrity==302
 and category('mounts').entry.id==302 and category('mounts').icon.texture==92
 and recent:GetConfig().categories.mounts.preferred=='mount:140192',
 'a confirmed drawer mount must become the action and icon without overwriting preferences')
mountUsability[302]=false
recentEvents.scripts.OnEvent(recentEvents,'MOUNT_JOURNAL_USABILITY_CHANGED');drain()
assert(category('mounts').entry.id==140192 and ArmoryPrototypeDB.utilityBarRecentMounts.CharacterOne.Integrity==302,
 'temporarily unavailable recent mounts must fall back without deleting the saved mount')
mountUsability[302]=true
recentEvents.scripts.OnEvent(recentEvents,'MOUNT_JOURNAL_USABILITY_CHANGED');drain()
assert(category('mounts').entry.id==302,'the remembered mount must return when usable again')
currentCharacter='CharacterTwo';recent:Refresh()
assert(category('mounts').entry.id==140192,'last used mount must be character-specific')
currentCharacter='CharacterOne';recent:Refresh()
assert(category('mounts').entry.id==302)
activeProfile='IntegrityOther';recent:OnProfileChanged();drain()
assert(recent:SetCategoryOption('mounts','keepLastUsed',true))
assert(recent:SetCategoryOption('mounts','preferred','mount:140192'))
assert(category('mounts').entry.id==140192,'last used mount must be profile-specific')
activeProfile='Integrity';recent:OnProfileChanged();drain()
assert(category('mounts').entry.id==302,'last used mount must survive profile switches')
named,created={},{}
local recentReload={ModuleManager={IsEnabled=function() return true end},
 ProfileManager=profileManager(function() return activeProfile end),LayoutManager={Register=function() return true end}}
loadUtility(recentReload)
recentReload.UtilityBar:Discover();drain()
assert(recentReload.UtilityBar:GetConfig().categories.mounts.keepLastUsed==true
 and category('mounts').entry.id==302 and category('mounts').icon.texture==92,
 'last used mount and its setting must survive a reload')
local reloadEvents
for _,f in ipairs(created) do if f.events.PLAYER_MOUNT_DISPLAY_CHANGED then reloadEvents=f;break end end
clickCategory('mounts')
local otherMount
for i=1,2 do
 local button=named['ArmoryUtilityPopup'..i]
 if button.entry.id==140192 then otherMount=button end
end
mountActive=nil
otherMount.scripts.OnClick(otherMount,'RightButton')
now=131;mountActive=140192
reloadEvents.scripts.OnEvent(reloadEvents,'PLAYER_MOUNT_DISPLAY_CHANGED')
assert(ArmoryPrototypeDB.utilityBarRecentMounts.CharacterOne.Integrity==302,
 'an expired attempt must not record a later unrelated mount')
now=132;mountActive=nil
otherMount.scripts.OnClick(otherMount,'RightButton')
combat=true;mountActive=140192
reloadEvents.scripts.OnEvent(reloadEvents,'PLAYER_MOUNT_DISPLAY_CHANGED')
assert(ArmoryPrototypeDB.utilityBarRecentMounts.CharacterOne.Integrity==140192
 and category('mounts').entry.id==302 and recentReload.UtilityBar.pending,
 'confirmed mount updates must defer protected button changes during combat')
combat=false
reloadEvents.scripts.OnEvent(reloadEvents,'PLAYER_REGEN_ENABLED')
assert(category('mounts').entry.id==140192 and category('mounts').icon.texture==91,
 'the remembered mount must update the action and icon after combat')
print('Utility canonical membership, typed actions and mount availability PASS')

named,created,timers={},{},{}
ArmoryPrototypeDB={};activeProfile='FavoriteEvents';combat=false
local existingHook=hooksecurefunc
hooksecurefunc=function(object,method,callback)
 local original=object[method]
 object[method]=function(...)
  local result={original(...)}
  callback(...)
  return unpack(result)
 end
end
local favoriteChanged,noFavorites=false,false
C_MountJournal.GetMountIDs=function() return {301,302} end
C_MountJournal.GetMountInfoByID=function(id)
 return 'Mount '..id,id+900,88,false,true,1,not noFavorites and (id==301 or favoriteChanged),false,nil,false,true
end
C_MountJournal.SetIsFavorite=function() favoriteChanged=true end
C_ToyBox.GetNumFilteredToys=function() return 0 end
C_Container.GetContainerNumSlots=function() return 0 end
local favoriteEventNS={ModuleManager={IsEnabled=function() return true end},
 ProfileManager=profileManager(function() return activeProfile end),LayoutManager={Register=function() return true end}}
loadUtility(favoriteEventNS)
local favoriteEventBar=favoriteEventNS.UtilityBar
favoriteEventBar:Discover();drain()
local previousGeneration=favoriteEventBar.MountCache:GetGeneration()
C_MountJournal.SetIsFavorite(2,true)
assert(#timers==1 and timers[1].delay==0.25)
drain()
local favoriteEntries={}
for _,entry in ipairs(favoriteEventBar:GetCategoryEntries('mounts')) do favoriteEntries[entry.id]=true end
assert(favoriteEntries[301] and favoriteEntries[302]
 and favoriteEventBar.MountCache:GetGeneration()==previousGeneration+1,
 'mount favorite changes must invalidate the snapshot and advance its generation')
local validMountInfo=C_MountJournal.GetMountInfoByID
local stableGeneration=favoriteEventBar.MountCache:GetGeneration()
C_MountJournal.GetMountInfoByID=function(id)
 if id==302 then return nil end
 return validMountInfo(id)
end
favoriteEventBar.MountCache:Invalidate('incomplete test')
assert(favoriteEventBar.MountCache:Refresh());drain()
assert(favoriteEventBar.MountCache.dirty
 and favoriteEventBar.MountCache:GetEntries()[302]
 and favoriteEventBar.MountCache:GetGeneration()==stableGeneration,
 'incomplete mount metadata must retain the last complete snapshot')
C_MountJournal.GetMountInfoByID=validMountInfo
assert(favoriteEventBar.MountCache:Refresh());drain()
assert(not favoriteEventBar.MountCache.dirty,
 'a later successful scan must clear the dirty state')
assert(favoriteEventBar:Exclude('mount',301,true))
assert(favoriteEventBar:Exclude('mount',302,true))
assert(not category('mounts'), 'excluded favorites must not be reported as an empty collection')
assert(favoriteEventBar:Exclude('mount',301,false))
assert(favoriteEventBar:Exclude('mount',302,false))
local emptyMountScans=0
C_MountJournal.GetMountIDs=function() emptyMountScans=emptyMountScans+1;return {301,302} end
noFavorites=true
favoriteEventBar.MountCache:Invalidate('no favorites')
assert(favoriteEventBar.MountCache:Refresh());drain()
assert(category('mounts') and not category('mounts').entry
 and category('mounts').categoryEmptyReason=='No favorite mounts.'
 and #favoriteEventBar:GetCategoryEntries('mounts')==0,
 'an empty favorites source must display an empty mount category')
for _=1,10 do favoriteEventBar:Refresh() end
assert(emptyMountScans==1,'an empty favorite category must not repeatedly rescan')
hooksecurefunc=existingHook
print('Utility mount favorite event tests PASS')

named,created,timers={},{},{}
activeProfile='ToyCache';combat=false
local completeToys={{itemID=204,name='Previously verified',icon=99,isFavorite=true,isOwned=true},
 {itemID=205,name='No longer owned',icon=99,isFavorite=true,isOwned=true}}
ArmoryPrototypeDB={utilityBarCollectionCache={schemaVersion=1,mountEntries={},toyEntries=completeToys,
 toySnapshotComplete=true}}
local exposedToys={201,202,203}
local ownedToys={[201]=true,[202]=true,[204]=true}
local favoriteToys={[201]=true,[202]=false,[203]=true,[204]=true}
local toyScans,filterMutations,failedToy=0,0,nil
C_ToyBox={
 GetNumFilteredToys=function() toyScans=toyScans+1;return #exposedToys end,
 GetToyFromIndex=function(i) return exposedToys[i] end,
 GetToyInfo=function(id)
  if id==failedToy then return nil end
  return id,'Toy '..id,99,favoriteToys[id]==true
 end,
 SetIsFavorite=function(id,value) favoriteToys[id]=value end,
 SetFilterString=function() filterMutations=filterMutations+1 end,
 SetCollectedShown=function() filterMutations=filterMutations+1 end,
 SetUncollectedShown=function() filterMutations=filterMutations+1 end,
 SetSourceTypeFilter=function() filterMutations=filterMutations+1 end,
}
PlayerHasToy=function(id) return ownedToys[id]==true end
hooksecurefunc=function(object,method,callback)
 local original=object[method]
 object[method]=function(...) local result={original(...)};callback(...);return unpack(result) end
end
local toyNS={ModuleManager={IsEnabled=function() return true end},
 ProfileManager=profileManager(function() return activeProfile end),LayoutManager={Register=function() return true end}}
loadUtility(toyNS)
local toyBar=toyNS.UtilityBar
toyBar:Discover();drain()
local toyEvents
for _,f in ipairs(created) do if f.events.TOYS_UPDATED then toyEvents=f;break end end
assert(toyEvents and toyBar.ToyCache.completeness=='partial')
assert(toyBar.ToyCache:GetEntries()[201] and toyBar.ToyCache:GetEntries()[202]
 and toyBar.ToyCache:GetEntries()[204] and not toyBar.ToyCache:GetEntries()[203]
 and not toyBar.ToyCache:GetEntries()[205], 'only verified owned toys may enter the cache')
local toyEntries=identities(toyBar:GetCategoryEntries('toys'))
assert(toyEntries['toy:201'] and toyEntries['toy:204'] and not toyEntries['toy:202'],
 'the default source must contain only known favorite toys')
assert(ArmoryPrototypeDB.utilityBarCollectionCache.toyEntries==completeToys
 and ArmoryPrototypeDB.utilityBarCollectionCache.toySnapshotComplete==true,
 'a partial scan must not replace a previously verified complete snapshot')
assert(category('toys').categoryWarning:find('partial',1,true))
assert(toyBar:SetCategoryOption('toys','clickBehavior','quick'))
assert(action('toy',201):GetAttribute('type2')=='toy' and action('toy',201):GetAttribute('toy2')==201
 and not action('toy',201):GetAttribute('type1'), 'toy buttons must retain right-click secure actions')
local scansBeforeSource=toyScans
assert(toyBar:SetCategoryOption('toys','source','all'))
toyEntries=identities(toyBar:GetCategoryEntries('toys'))
assert(toyEntries['toy:201'] and toyEntries['toy:202'] and toyEntries['toy:204']
 and not toyEntries['toy:203'] and toyScans==scansBeforeSource,
 'All Collected must use the known owned snapshot without rescanning')
assert(toyBar:SetCategoryOption('toys','source','favorites'))
for _=1,3 do toyEvents.scripts.OnEvent(toyEvents,'BAG_UPDATE_DELAYED') end
drain()
assert(toyScans==scansBeforeSource, 'ordinary bag events must never rescan toys')
exposedToys={}
toyEvents.scripts.OnEvent(toyEvents,'TOYS_UPDATED')
toyEvents.scripts.OnEvent(toyEvents,'NEW_TOY_ADDED')
C_ToyBox.SetIsFavorite(202,true)
assert(#timers==1 and timers[1].delay==0.25, 'toy updates and favorite changes must be debounced')
drain()
toyEntries=identities(toyBar:GetCategoryEntries('toys'))
assert(toyScans==scansBeforeSource+1 and toyEntries['toy:201'] and toyEntries['toy:202']
 and toyEntries['toy:204'] and action('toy',201):GetAttribute('toy2')==201,
 'an empty partial list must preserve known toys and their secure actions')
for _=1,5 do toyBar:Refresh() end
assert(toyScans==scansBeforeSource+1, 'partial or empty snapshots must not cause retry scans')
failedToy=201
toyEvents.scripts.OnEvent(toyEvents,'TOYS_UPDATED');drain()
assert(toyBar.ToyCache:GetEntries()[201] and action('toy',201):GetAttribute('toy2')==201,
 'transient toy metadata failure must preserve a previously verified action')
failedToy=nil
ownedToys[204]=false
combat=true
toyEvents.scripts.OnEvent(toyEvents,'TOYS_UPDATED');drain()
assert(toyBar.pending and action('toy',201):GetAttribute('toy2')==201,
 'toy refreshes must not mutate protected buttons during combat')
combat=false
toyEvents.scripts.OnEvent(toyEvents,'PLAYER_REGEN_ENABLED');drain()
assert(not toyBar.ToyCache:GetEntries()[204] and action('toy',201):GetAttribute('toy2')==201,
 'verified ownership loss must take effect after combat without breaking other actions')
assert(filterMutations==0, 'toy discovery must not mutate Toy Box search or filters')

named,created,timers={},{},{}
local savedPartial={{itemID=201,name='Known toy',icon=99,isFavorite=true,isOwned=true}}
ArmoryPrototypeDB={utilityBarCollectionCache={schemaVersion=1,mountEntries={},toyEntries=savedPartial,
 toySnapshotComplete=false}}
failedToy=201
local partialNS={ModuleManager={IsEnabled=function() return true end},
 ProfileManager=profileManager(function() return activeProfile end),LayoutManager={Register=function() return true end}}
loadUtility(partialNS)
partialNS.UtilityBar:Discover();drain()
assert(not partialNS.UtilityBar.ToyCache:GetEntries()[201]
 and ArmoryPrototypeDB.utilityBarCollectionCache.toyEntries==savedPartial,
 'unverified saved metadata must not become an action or be erased by transient failures')
failedToy=nil
local partialEvents
for _,f in ipairs(created) do if f.events.TOYS_UPDATED then partialEvents=f;break end end
partialEvents.scripts.OnEvent(partialEvents,'TOYS_UPDATED');drain()
assert(partialNS.UtilityBar.ToyCache:GetEntries()[201] and action('toy',201):GetAttribute('toy2')==201,
 'a relevant later event must revalidate retained provisional toys')
assert(filterMutations==0)
hooksecurefunc=existingHook
print('Utility partial toy cache, events and secure action tests PASS')
