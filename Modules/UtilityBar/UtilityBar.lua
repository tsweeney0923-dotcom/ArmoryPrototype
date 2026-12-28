-- Armory Hybrid Utility Bar. Retail-only development implementation.
-- Protected action configuration occurs only outside combat. No programmatic item use.
local _,ns=...
local U={};ns.UtilityBar=U
local updateCollectionEvents,mountCache,toyCache
local classification=assert(ns.UtilityClassification,'Utility Bar classification must load first.')
local MAX=24
local categoryDefaults={
 {'healing','Healing'},{'mana','Mana'},{'food','Food'},{'drinks','Drinks'},{'feasts','Feasts'},
 {'buffs','Buffs'},{'hearthstones','Hearthstones'},{'mounts','Mounts'},
 {'toys','Toys'},{'quest','Quest Items'},{'custom','Custom'},
}
local categoryNames={}
for _,entry in ipairs(categoryDefaults) do categoryNames[entry[1]]=entry[2] end
local categoryIcons={
 healing='Interface\\Icons\\INV_Potion_54',mana='Interface\\Icons\\INV_Potion_76',
 food='Interface\\Icons\\INV_Misc_Food_15',drinks='Interface\\Icons\\INV_Drink_05',
 feasts='Interface\\Icons\\INV_Misc_Food_63',buffs='Interface\\Icons\\INV_Alchemy_Elixir_05',
 hearthstones='Interface\\Icons\\INV_Misc_Rune_01',mounts='Interface\\Icons\\Ability_Mount_RidingHorse',
 toys='Interface\\Icons\\INV_Misc_Toy_02',quest='Interface\\Icons\\INV_Misc_Note_01',
 custom='Interface\\Icons\\INV_Misc_Bag_08',
}
local services,warnings={},{}
local collectionDebug
function U:SetCollectionDebugging(value)
 if type(value)~='boolean' then return false,'Expected a boolean.' end
 if value then
  collectionDebug={mountScanCount=0,toyScanCount=0,mountCacheHits=0,toyCacheHits=0,
   mountRefreshCount=0,toyRefreshCount=0}
 else collectionDebug=nil end
 return true
end
function U:GetCollectionDebugCounters()
 if not collectionDebug then return nil,'Collection debugging is disabled.' end
 local result={}
 for name,value in pairs(collectionDebug) do result[name]=value end
 return result
end
local function warn(key,message)
 if not warnings[key] then print('Armory Utility Bar: '..message);warnings[key]=true end
end
local function service(name)
 if not ns.Shared4 then return nil end
 if services[name] then return services[name] end
 local s,err=ns.Shared4:AcquireService(U,name,1)
 if not s then warn('service:'..name,'Shared4 '..name..' unavailable: '..tostring(err));return nil end
 services[name]=s
 return s
end
local function combatState()
 if ns.Shared4 then
  local combat=service('Combat')
  if not combat then return nil,'Shared4 Combat unavailable' end
  return combat:IsLockedDown()
 end
 if type(InCombatLockdown)~='function' then return nil,'combat API unavailable' end
 local state=InCombatLockdown()
 if type(issecretvalue)=='function' and issecretvalue(state) then return nil,'combat state restricted' end
 if type(state)~='boolean' then return nil,'combat state unavailable' end
 return state
end
local function locked() return combatState()~=false end
local function validID(n) return not (type(issecretvalue)=='function' and issecretvalue(n)) and type(n)=='number' and n==math.floor(n) and n>0 and n<1000000000 end
local function key(kind,id) return kind..':'..id end
local function validKind(kind) return kind=='item' or kind=='toy' or kind=='mount' or kind=='spell' end
local function enabled() return not ns.ModuleManager or ns.ModuleManager:IsEnabled('UtilityBar') end
local function profile()
 if ns.Shared4 then
  local profiles=service('Profiles')
  if not profiles then error('Armory Utility Bar: Shared4 Profiles unavailable.') end
  local name,err=profiles:GetActive()
  if type(name)=='string' and #name>0 then return name end
  error('Armory Utility Bar: active profile unavailable: '..tostring(err))
 end
 local pm=ns.ProfileManager
 if pm and pm.GetActiveProfileName then
  local name=pm:GetActiveProfileName()
  if type(name)=='string' and #name>0 then return name end
  error('Armory Utility Bar: active profile is unavailable.')
 end
 return 'Default'
end
function U:GetDefaultConfig()
 return {auto=true,items=true,mounts=true,toys=true,entries={},favorites={},excluded={},drawerOpen=false}
end
function U:GetProfileConfig(name)
 local pm=ns.ProfileManager
 if not pm or type(pm.Initialize)~='function' then error('Armory Utility Bar: profile manager unavailable.') end
 local system=pm:Initialize()
 local p=system.profiles and system.profiles[name]
 if not p or type(p.settings)~='table' then error('Armory Utility Bar: profile settings unavailable for '..tostring(name)) end
 local c=p.settings.utilityBar
 if c==nil then
  local legacy=ArmoryPrototypeDB and ArmoryPrototypeDB.utilityBarProfiles
  if type(legacy)=='table' and type(legacy[name])=='table' then
   if not ns.ProfileSchema or type(ns.ProfileSchema.DeepCopy)~='function' then
    error('Armory Utility Bar: profile schema unavailable for legacy migration.')
   end
   c=ns.ProfileSchema:DeepCopy(legacy[name])
  else c=self:GetDefaultConfig() end
  p.settings.utilityBar=c
 elseif type(c)~='table' then error('Armory Utility Bar: invalid saved profile configuration.') end
 for _,field in ipairs({'entries','favorites','excluded','order','placement','categories','categoryOrder','customCategories','classificationOverrides'}) do
  if c[field]==nil then c[field]={}
  elseif type(c[field])~='table' then error('Armory Utility Bar: invalid saved '..field..'.') end
 end
 return c
end
function U:GetConfig() return self:GetProfileConfig(profile()) end
function U:SetOption(name,value)
 if name~='auto' and name~='items' and name~='mounts' and name~='toys' then return false end
 if toyCache and (name=='auto' or name=='toys') and self:GetConfig()[name]~=(value==true) then
  toyCache:Invalidate('discovery setting changed')
 end
 if mountCache and (name=='auto' or name=='mounts') and self:GetConfig()[name]~=(value==true) then
  mountCache:Invalidate('discovery setting changed')
 end
 self:GetConfig()[name]=value==true;self:CancelDiscovery()
 if updateCollectionEvents then updateCollectionEvents() end
 self:Discover();self:Refresh();return true
end
function U:Add(kind,id)
 if not validKind(kind) or not validID(id) then return false,'Invalid entry.' end
 local c=self:GetConfig();local k=key(kind,id)
 for _,entry in ipairs(c.entries) do
  if type(entry)=='table' and entry.kind==kind and entry.id==id then return true end
 end
 if #c.entries>=MAX then return false,'Manual entry limit reached.' end
 c.entries[#c.entries+1]={kind=kind,id=id};c.excluded[k]=nil
 self:Refresh();return true
end
function U:Remove(kind,id)
 if not validKind(kind) or not validID(id) then return false,'Invalid entry.' end
 local c=self:GetConfig();local k=key(kind,id)
 local removed=false
 for i=#c.entries,1,-1 do
  local entry=c.entries[i]
  if type(entry)=='table' and entry.kind==kind and entry.id==id then table.remove(c.entries,i);removed=true end
 end
 if not removed then return false,'Entry is not manual; exclude it to hide discovery.' end
 c.favorites[k]=nil;c.excluded[k]=nil;c.order[k]=nil;c.placement[k]=nil
 self:Refresh();return true
end
function U:Favorite(kind,id,value)
 if not validKind(kind) or not validID(id) then return false,'Invalid entry.' end
 local c=self:GetConfig();c.favorites[key(kind,id)]=value and true or nil;self:Refresh();return true
end
function U:Exclude(kind,id,value)
 if not validKind(kind) or not validID(id) then return false,'Invalid entry.' end
 local c=self:GetConfig();c.excluded[key(kind,id)]=value and true or nil;self:Refresh();return true
end
function U:ClearExclusions() self:GetConfig().excluded={};self:Refresh();return true end
local discovered,requestedMetadata,bagInventory,relevantItems={},{},{},{}
mountCache={initialized=false,dirty=true,entries={},generation=0,revision=0}
toyCache={initialized=false,dirty=true,entries={},generation=0,revision=0,completeness='partial'}
U.MountCache,U.ToyCache=mountCache,toyCache
local collectionCache={items={},mounts=mountCache.entries,toys=toyCache.entries}
local collectionDetails={mount={},toy={}}
local verifiedOwnership={}
local pending,work,scheduled,generation,working={},nil,nil,0,false
local discoveryProfile,discoveryConfig
local root,events
local scheduleStep,queue,cancelCollectionRefresh
local readingMount=false
local function add(list,seen,kind,id,spell)
 if not validID(id) then return end
 local k=key(kind,id)
 if not seen[k] then seen[k]=true;list[#list+1]={kind=kind,id=id,spell=spell} end
end
local function mountInfo(id,skipCache)
 if not C_MountJournal or type(C_MountJournal.GetMountInfoByID)~='function' then return nil end
 readingMount=true
 local ok,name,spell,icon,active,usable,source,favorite,factionSpecific,faction,hidden,collected=pcall(C_MountJournal.GetMountInfoByID,id)
 readingMount=false
 if not ok then warn('mounts','Could not verify one or more mounts.');return nil end
 if type(issecretvalue)=='function' and (issecretvalue(name) or issecretvalue(spell) or issecretvalue(icon) or issecretvalue(active)
  or issecretvalue(usable) or issecretvalue(favorite) or issecretvalue(hidden) or issecretvalue(collected)) then return nil end
 if type(name)~='string' or name=='' then return nil end
 local info={name=name,spellID=spell,icon=icon,active=active,usable=usable,favorite=favorite,hidden=hidden,collected=collected}
 if not skipCache then collectionDetails.mount[id]=info end
 return info
end
function mountCache:Initialize()
 if self.initialized then return end
 self.initialized=true
 local saved=type(ArmoryPrototypeDB)=='table' and ArmoryPrototypeDB.utilityBarCollectionCache
 if type(saved)=='table' and saved.schemaVersion==1 and type(saved.mountEntries)=='table' then
  self.provisional=saved.mountEntries
 end
end
function mountCache:Invalidate(reason)
 self:Initialize()
 self.dirty=true
 self.revision=self.revision+1
 self.reason=reason
end
function mountCache:Refresh()
 self:Initialize()
 if not self.dirty then
  if collectionDebug then collectionDebug.mountCacheHits=collectionDebug.mountCacheHits+1 end
  return true
 end
 return queue({'mounts'})
end
function mountCache:GetEntries()
 self:Initialize()
 if not self.dirty and collectionDebug then collectionDebug.mountCacheHits=collectionDebug.mountCacheHits+1 end
 return self.entries
end
function mountCache:GetGeneration() return self.generation end
local function commitMounts(entries,details,revision)
 if collectionDebug then collectionDebug.mountRefreshCount=collectionDebug.mountRefreshCount+1 end
 local changed=false
 for id,info in pairs(details) do
  local old=mountCache.entries[id]
  if not old or old.name~=info.name or old.icon~=info.icon
   or old.spell~=info.spellID or old.favorite~=info.favorite or old.collected~=info.collected
   or old.hidden~=info.hidden then changed=true;break end
 end
 if not changed then
  for id in pairs(mountCache.entries) do
   if not entries[id] then changed=true;break end
  end
 end
 mountCache.entries=entries
 collectionCache.mounts=entries
 collectionDetails.mount=details
 local favoriteCount=0
 for _,entry in pairs(entries) do
  if entry.favorite==true then favoriteCount=favoriteCount+1 end
 end
 mountCache.favoriteCount=favoriteCount
 if changed then mountCache.generation=mountCache.generation+1 end
 mountCache.dirty=mountCache.revision~=revision
 if not mountCache.dirty then
  local db=ArmoryPrototypeDB
  if type(db)=='table' then
   local saved=db.utilityBarCollectionCache
   if saved==nil then
    saved={schemaVersion=1,mountEntries={},toyEntries={}}
    db.utilityBarCollectionCache=saved
   end
   if type(saved)=='table' and saved.schemaVersion==1
    and type(saved.mountEntries)=='table' and type(saved.toyEntries)=='table' then
    local snapshot={}
    for id,info in pairs(details) do
     snapshot[#snapshot+1]={mountID=id,spellID=info.spellID,name=info.name,icon=info.icon,
      isFavorite=info.favorite,isCollected=true}
    end
    table.sort(snapshot,function(a,b) return a.mountID<b.mountID end)
    saved.mountEntries=snapshot
    mountCache.provisional=nil
   else
    warn('collection-cache','Collection metadata cache is invalid; it was not overwritten.')
   end
  end
 end
end
local function mountEligible(info)
 if not info or info.collected~=true then return false end
 local options=U:GetConfig().categories.mounts
 if type(options)=='table' and options.source=='all' then return true end
 return info.favorite==true
end
local function mountUsable(info)
 return mountEligible(info) and info.hidden==false and info.usable==true
end
local function characterKey()
 local pm=ns.ProfileManager
 if not pm or type(pm.GetCharacterKey)~='function' then
  warn('recent-character','Cannot remember a mount: character identity unavailable.');return nil
 end
 local character=pm:GetCharacterKey()
 if (type(issecretvalue)=='function' and issecretvalue(character)) or type(character)~='string' or character=='' then
  warn('recent-character','Cannot remember a mount: character identity unavailable.');return nil
 end
 warnings['recent-character']=nil
 return character
end
local function recentMount()
 local character=characterKey()
 if not character then return nil end
 local recent=ArmoryPrototypeDB and ArmoryPrototypeDB.utilityBarRecentMounts
 if recent==nil then return nil end
 if type(recent)~='table' or (recent[character]~=nil and type(recent[character])~='table') then
  warn('recent-storage','Cannot read the last used mount: saved data is invalid.');return nil
 end
 local id=recent[character] and recent[character][profile()]
 return validID(id) and id or nil
end
local pendingRecentMount
local function confirmRecentMount()
 local pendingMount=pendingRecentMount
 if not pendingMount then return end
 local now=type(GetTime)=='function' and GetTime()
 if (type(issecretvalue)=='function' and issecretvalue(now)) or type(now)~='number'
  or now>pendingMount.expires or profile()~=pendingMount.profile
  or characterKey()~=pendingMount.character then pendingRecentMount=nil;return end
 local settings=U:GetConfig().categories.mounts
 if type(settings)~='table' or settings.keepLastUsed~=true then pendingRecentMount=nil;return end
 local info=mountInfo(pendingMount.id)
 if not info or info.active~=true then return end
 local db=ArmoryPrototypeDB
 if type(db)~='table' then
  pendingRecentMount=nil;warn('recent-storage','Cannot save the last used mount: saved data is unavailable.');return
 end
 if db.utilityBarRecentMounts==nil then db.utilityBarRecentMounts={} end
 local recent=db.utilityBarRecentMounts
 if type(recent)~='table' or (recent[pendingMount.character]~=nil and type(recent[pendingMount.character])~='table') then
  pendingRecentMount=nil;warn('recent-storage','Cannot save the last used mount: saved data is invalid.');return
 end
 recent[pendingMount.character]=recent[pendingMount.character] or {}
 recent[pendingMount.character][pendingMount.profile]=pendingMount.id
 pendingRecentMount=nil;warnings['recent-storage']=nil
 U:Refresh()
end
local function summonMount(button)
 local entry=button.entry
 if not entry or entry.kind~='mount' or not entry.usable then return end
 local inCombat,reason=combatState()
 if inCombat~=false then
  warn('mount-combat',inCombat and 'Mount use is unavailable during combat.'
   or 'Cannot safely use a mount: '..tostring(reason));return
 end
 local info=mountInfo(entry.id)
 if not mountUsable(info) then warn('mount-action','This mount is no longer available.');return end
 if not C_MountJournal or type(C_MountJournal.SummonByID)~='function' then
  warn('mount-action','Mount Journal summon is unavailable.');return
 end
 pendingRecentMount=nil
 local settings=U:GetConfig().categories.mounts
 if button.isDrawer and button.categoryID=='mounts' and settings and settings.keepLastUsed==true then
  local character=characterKey()
  local now=type(GetTime)=='function' and GetTime()
  if character and not (type(issecretvalue)=='function' and issecretvalue(now)) and type(now)=='number' then
   pendingRecentMount={id=entry.id,character=character,profile=profile(),expires=now+30}
  else warn('recent-time','Cannot remember a mount: timing information unavailable.') end
 end
 local ok,reason=pcall(C_MountJournal.SummonByID,entry.id)
 if not ok then
  pendingRecentMount=nil;warn('mount-action','Mount Journal summon failed: '..tostring(reason));return
 end
 warnings['mount-action']=nil
 if info.active~=true then confirmRecentMount() end
end
local function toyInfo(id,skipCache)
 if not C_ToyBox or type(C_ToyBox.GetToyInfo)~='function' then
  warn('toy-info','Toy favorite information unavailable.');return nil
 end
 local ok,itemID,name,icon,favorite=pcall(C_ToyBox.GetToyInfo,id)
 if not ok then warn('toy-info','Could not verify one or more toys.');return nil end
 if type(issecretvalue)=='function' and (issecretvalue(itemID) or issecretvalue(name)
  or issecretvalue(icon) or issecretvalue(favorite)) then return nil end
 if itemID~=id or type(name)~='string' or name=='' or type(favorite)~='boolean' then return nil end
 local info={name=name,icon=icon,favorite=favorite}
 if not skipCache then collectionDetails.toy[id]=info end
 return info
end
local function toyOwned(id)
 if type(PlayerHasToy)~='function' then warn('toy-ownership','Toy ownership unavailable.');return nil end
 local ok,owned=pcall(PlayerHasToy,id)
 if not ok or (type(issecretvalue)=='function' and issecretvalue(owned)) or type(owned)~='boolean' then
  warn('toy-ownership','Could not verify one or more toys.');return nil
 end
 return owned
end
local function toyAllowed(info)
 if not info then return false end
 local options=U:GetConfig().categories.toys
 return (type(options)=='table' and options.source=='all') or info.favorite==true
end
local function toyEligible(id)
 if toyOwned(id)~=true then return false end
 local info=toyInfo(id)
 return toyAllowed(info)
end
function toyCache:Initialize()
 if self.initialized then return end
 self.initialized=true
 local saved=type(ArmoryPrototypeDB)=='table' and ArmoryPrototypeDB.utilityBarCollectionCache
 if type(saved)=='table' and saved.schemaVersion==1 and type(saved.toyEntries)=='table' then
  self.provisional=saved.toyEntries
 end
end
function toyCache:Invalidate(reason)
 self:Initialize()
 self.dirty=true
 self.revision=self.revision+1
 self.reason=reason
end
function toyCache:Refresh()
 self:Initialize()
 if not self.dirty then
  if collectionDebug then collectionDebug.toyCacheHits=collectionDebug.toyCacheHits+1 end
  return true
 end
 return queue({'toys'})
end
function toyCache:GetEntries()
 self:Initialize()
 if not self.dirty and collectionDebug then collectionDebug.toyCacheHits=collectionDebug.toyCacheHits+1 end
 return self.entries
end
function toyCache:GetGeneration() return self.generation end
local function commitToys(entries,details,revision,incomplete)
 if collectionDebug then collectionDebug.toyRefreshCount=collectionDebug.toyRefreshCount+1 end
 local changed=false
 for id,entry in pairs(entries) do
  local old=toyCache.entries[id]
  if not old or old.name~=entry.name or old.icon~=entry.icon or old.favorite~=entry.favorite then
   changed=true;break
  end
 end
 if not changed then
  for id in pairs(toyCache.entries) do
   if not entries[id] then changed=true;break end
  end
 end
 toyCache.entries=entries
 collectionCache.toys=entries
 collectionDetails.toy=details
 if changed then toyCache.generation=toyCache.generation+1 end
 toyCache.dirty=toyCache.revision~=revision
 toyCache.completeness='partial'
 if not incomplete then warnings['toy-incomplete']=nil end
 if not toyCache.dirty and not incomplete then
  local db=ArmoryPrototypeDB
  if type(db)=='table' then
   local saved=db.utilityBarCollectionCache
   if saved==nil then
    saved={schemaVersion=1,mountEntries={},toyEntries={}}
    db.utilityBarCollectionCache=saved
   end
   if type(saved)=='table' and saved.schemaVersion==1
    and type(saved.mountEntries)=='table' and type(saved.toyEntries)=='table' then
    if saved.toySnapshotComplete~=true then
     local snapshot={}
     for id,entry in pairs(entries) do
      snapshot[#snapshot+1]={itemID=id,name=entry.name,icon=entry.icon,
       isFavorite=entry.favorite,isOwned=true}
     end
     table.sort(snapshot,function(a,b) return a.itemID<b.itemID end)
     saved.toyEntries=snapshot
     saved.toySnapshotComplete=false
    end
    toyCache.provisional=nil
   else
    warn('collection-cache','Collection metadata cache is invalid; it was not overwritten.')
   end
  end
 end
end
local function inspectToy(w,id)
 local owned=toyOwned(id)
 if owned==nil then
  w.toyIncomplete=true
  warn('toy-incomplete','Some toy metadata could not be verified; previous entries were kept.')
  return
 end
 if not owned then w.toys[id]=nil;w.toyDetails[id]=nil;return end
 local info=toyInfo(id,true)
 if not info then
  w.toyIncomplete=true
  warn('toy-incomplete','Some toy metadata could not be verified; previous entries were kept.')
  return
 end
 w.toys[id]={kind='toy',id=id,name=info.name,icon=info.icon,favorite=info.favorite,isOwned=true}
 w.toyDetails[id]=info
end
local function rebuildDiscovered()
 local list,seen={},{}
 local config=U:GetConfig()
 for _,group in ipairs({'items','mounts','toys'}) do
  for _,entry in pairs(collectionCache[group]) do
   if (group~='mounts' or (config.auto and config.mounts and mountEligible(collectionDetails.mount[entry.id])))
    and (group~='toys' or (config.auto and config.toys and toyAllowed(collectionDetails.toy[entry.id]))) then
    add(list,seen,entry.kind,entry.id,entry.spell)
   end
  end
 end
 discovered=list
end
function U:CancelDiscovery()
 generation=generation+1
 if cancelCollectionRefresh then cancelCollectionRefresh() end
 if scheduled then
  if scheduled.scheduler then scheduled.scheduler:Cancel(scheduled.id)
  elseif scheduled.timer and scheduled.timer.Cancel then scheduled.timer:Cancel() end
 end
 scheduled=nil;pending={};work=nil
end
local function syncProfile()
 local name=profile()
 local config=U:GetProfileConfig(name)
 local changed=discoveryProfile~=name or discoveryConfig~=config
 if changed then
  U:CancelDiscovery()
  discoveryProfile,discoveryConfig=name,config
  collectionCache={items={},mounts=mountCache.entries,toys=toyCache.entries}
  bagInventory={};discovered={};relevantItems={};verifiedOwnership={}
 end
 return config,changed
end
local function inspectItem(id,config,target,location)
 local spellAPI=C_Item and C_Item.GetItemSpell or GetItemSpell
 local ok,_,spell
 if type(spellAPI)=='function' then ok,_,spell=pcall(spellAPI,id) end
 if ok and validID(spell) then
  classification:Classify(id,spell,location and location.bag,location and location.slot,not locked())
  target[id]={kind='item',id=id};return
 end
 target[id]=nil
 if requestedMetadata[id] or not C_Item or type(C_Item.IsItemDataCachedByID)~='function' then return end
 local checked,cached=pcall(C_Item.IsItemDataCachedByID,id)
 if not checked then warn('metadata-check','Could not check item metadata for one or more items.');return end
 if type(issecretvalue)=='function' and issecretvalue(cached) then return end
 if cached==false and config.auto and config.items then
  local items=ns.Shared4 and service('Gameplay.Items') or ns.ItemAPI
  if items and type(items.RequestMetadata)=='function' then
   requestedMetadata[id]=true
   local requested,reason=items:RequestMetadata(id)
   if not requested then warn('metadata:'..id,'Could not request item metadata for '..id..': '..tostring(reason)) end
  end
 end
end
local function beginWork(config)
 local flags=pending;pending={}
 local w={config=config,flags=flags,phase='bags',bag=0,slot=1,inventory={},items={},mounts={},mountDetails={},toys={},index=1}
 if not flags.bags then w.phase='mounts' end
 return w
end
local function step()
 scheduled=nil
 if not enabled() then U:CancelDiscovery();return end
 local oldGeneration=generation
 local config=syncProfile()
 if oldGeneration~=generation then U:Discover();return end
 work=work or beginWork(config)
 local w=work
 working=true
 local succeeded,failure=pcall(function()
 for _=1,32 do
  if generation~=oldGeneration or not enabled() then break end
  if w.phase=='bags' then
   local lastBag=Enum and Enum.BagIndex and Enum.BagIndex.ReagentBag or 4
   if type(lastBag)~='number' or lastBag<0 or lastBag>10 then lastBag=4 end
   if w.bag>lastBag then
    bagInventory=w.inventory;classification:PruneDeferred(bagInventory)
    collectionCache.items=w.items;w.phase='mounts'
   elseif not C_Container or type(C_Container.GetContainerNumSlots)~='function'
    or type(C_Container.GetContainerItemID)~='function' then
    warn('bags','Bag APIs unavailable; items will not be activated.')
    w.bag=lastBag+1
   elseif not w.count then
    local ok,count=pcall(C_Container.GetContainerNumSlots,w.bag)
    if not ok or type(count)~='number' or (type(issecretvalue)=='function' and issecretvalue(count))
     or count<0 or count~=math.floor(count) then
     warn('bags','Could not inspect every bag; unavailable items will not be activated.')
     count=0
    end
    if count>60 then warn('bag-cap','Bag scan exceeded 60 slots; some items may be unavailable.') end
    w.count=math.min(count,60)
   elseif w.slot>w.count then
    w.bag=w.bag+1;w.slot=1;w.count=nil
   else
    local slot=w.slot
    local ok,id=pcall(C_Container.GetContainerItemID,w.bag,slot)
    w.slot=w.slot+1
    if not ok then warn('bag-slots','Could not inspect every bag slot; some items may be unavailable.')
    elseif validID(id) then
     if not w.inventory[id] then
      local location={bag=w.bag,slot=slot}
      w.inventory[id]=location
      if (config.auto and config.items) or relevantItems[id] then inspectItem(id,config,w.items,location) end
     end
    end
   end
  elseif w.phase=='mounts' then
   local options=config.categories.mounts
   if not w.flags.mounts or not config.auto or not config.mounts
    or (type(options)=='table' and options.enabled==false) or not mountCache.dirty then
    w.phase='toys';w.index=1
   elseif not w.mountIDs then
    local ok,ids=false,nil
    if C_MountJournal and type(C_MountJournal.GetMountIDs)=='function' then
     if collectionDebug then collectionDebug.mountScanCount=collectionDebug.mountScanCount+1 end
     ok,ids=pcall(C_MountJournal.GetMountIDs)
    end
    if not ok or type(ids)~='table' or (type(issecretvalue)=='function' and issecretvalue(ids)) then
     warn('mount-list','Mount collection unavailable.');w.phase='toys';w.index=1
    else
     w.mountIDs=ids
     w.mountRevision=mountCache.revision
    end
   elseif w.index>#w.mountIDs then
    if w.mountIncomplete then
     warn('mount-incomplete','Mount collection metadata is incomplete; the previous snapshot was kept.')
    else
     warnings['mount-incomplete']=nil
     commitMounts(w.mounts,w.mountDetails,w.mountRevision)
     if mountCache.dirty then pending.mounts=true end
    end
    w.phase='toys';w.index=1
   else
    local id=w.mountIDs[w.index];w.index=w.index+1
    if validID(id) then
     local info=mountInfo(id,true)
     if not info or type(info.collected)~='boolean'
      or type(info.favorite)~='boolean' or type(info.hidden)~='boolean' then
      w.mountIncomplete=true
     elseif info.collected==true then
      w.mounts[id]={kind='mount',id=id,spell=info.spellID,name=info.name,icon=info.icon,
       favorite=info.favorite,collected=true,hidden=info.hidden}
      w.mountDetails[id]=info
     end
    else w.mountIncomplete=true end
   end
  elseif w.phase=='toys' then
   local options=config.categories.toys
   if not w.flags.toys or not config.auto or not config.toys
    or (type(options)=='table' and options.enabled==false) or not toyCache.dirty then
    w.phase='items'
   elseif not w.toyCount then
    toyCache:Initialize()
    local ok,count=false,nil
    if C_ToyBox and type(C_ToyBox.GetNumFilteredToys)=='function'
     and type(C_ToyBox.GetToyFromIndex)=='function' then
     if collectionDebug then collectionDebug.toyScanCount=collectionDebug.toyScanCount+1 end
     ok,count=pcall(C_ToyBox.GetNumFilteredToys)
    end
    if not ok or type(count)~='number' or (type(issecretvalue)=='function' and issecretvalue(count))
     or count<0 or count~=math.floor(count) then
     warn('toys','Toy collection unavailable; the previous snapshot was kept.')
     w.phase='items'
    else
     w.toyCount=count
     w.toyRevision=toyCache.revision
     w.toyPending={}
     w.toyDetails={}
     w.toyPreparing=true
     w.toyProvisionalIndex=1
    end
   elseif w.toyPreparing then
    local id,entry=next(toyCache.entries,w.toyExistingCursor)
    if id then
     w.toyExistingCursor=id
     w.toys[id]=entry
     w.toyDetails[id]=collectionDetails.toy[id]
     w.toyPending[id]=true
    else
     local provisional=toyCache.provisional or {}
     local saved=provisional[w.toyProvisionalIndex]
     if saved then
      w.toyProvisionalIndex=w.toyProvisionalIndex+1
      if type(saved)=='table' and validID(saved.itemID) then w.toyPending[saved.itemID]=true end
     else w.toyPreparing=false end
    end
   elseif w.index>w.toyCount then
    local id=next(w.toyPending)
    if id then
     w.toyPending[id]=nil
     inspectToy(w,id)
    else
     commitToys(w.toys,w.toyDetails,w.toyRevision,w.toyIncomplete)
     if toyCache.dirty then pending.toys=true end
     w.phase='items'
    end
   else
    local ok,id=pcall(C_ToyBox.GetToyFromIndex,w.index);w.index=w.index+1
    if ok and validID(id) then w.toyPending[id]=nil;inspectToy(w,id)
    else
     w.toyIncomplete=true
     warn('toy-incomplete','Some toy metadata could not be verified; previous entries were kept.')
    end
   end
  else
   local id=w.flags.itemIDs and next(w.flags.itemIDs)
   if id then
    w.flags.itemIDs[id]=nil
    w.processingID=id
    if bagInventory[id] and ((config.auto and config.items) or relevantItems[id]) then
     inspectItem(id,config,collectionCache.items,bagInventory[id])
    end
    w.processingID=nil
   else
    local saved=w.flags.verifyIDs and next(w.flags.verifyIDs)
    if saved then
     local entry=w.flags.verifyIDs[saved];w.flags.verifyIDs[saved]=nil
     if entry.kind=='mount' then
      local info=mountInfo(entry.id)
      verifiedOwnership[saved]=mountEligible(info) and {usable=mountUsable(info)==true} or false
     else
      verifiedOwnership[saved]=toyEligible(entry.id)
     end
    else
     work=nil
     rebuildDiscovered()
     break
    end
   end
  end
 end
 end)
 working=false
 if not succeeded then work=nil;pending={};error(failure) end
 if generation~=oldGeneration then
  if next(pending) then scheduleStep() end
  return
 end
 if work or next(pending) then scheduleStep()
 else U:Refresh() end
end
scheduleStep=function()
 if scheduled or working then return true end
 if not enabled() then return false,'Utility Bar disabled' end
 local token={};scheduled=token
 local version=generation
 local function run()
  if scheduled==token and generation==version then step() end
 end
 if ns.Shared4 then
  local scheduler=service('Scheduler')
  if scheduler then
   local id,reason=scheduler:Schedule(U,0,run)
   if id then token.scheduler=scheduler;token.id=id;return true end
   warn('scheduler','Discovery could not be scheduled: '..tostring(reason))
  end
 elseif C_Timer and type(C_Timer.NewTimer)=='function' then
  token.timer=C_Timer.NewTimer(0,run);return true
 else warn('scheduler','Discovery scheduler unavailable.') end
 scheduled=nil
 return false,'Discovery scheduler unavailable'
end
queue=function(flags,id)
 if not enabled() then return false end
 local _,changed=syncProfile()
 if changed and updateCollectionEvents then updateCollectionEvents() end
 if changed then pending.bags=true;pending.mounts=true;pending.toys=true end
 for _,flag in ipairs(flags) do pending[flag]=true end
 if id then pending.itemIDs=pending.itemIDs or {};pending.itemIDs[id]=true end
 return scheduleStep()
end
local collectionToken,collectionPending
cancelCollectionRefresh=function()
 if collectionToken then
  if collectionToken.scheduler then collectionToken.scheduler:Cancel(collectionToken.id)
  elseif collectionToken.timer and collectionToken.timer.Cancel then collectionToken.timer:Cancel() end
 end
 collectionToken=nil
 collectionPending=nil
end
local function collectionActive(group)
 if not enabled() then return false end
 local config=U:GetConfig()
 local options=config.categories[group]
 return config.auto==true and config[group]==true
  and (type(options)~='table' or options.enabled~=false)
end
local function deferCollectionRefresh(group,reason)
 if not collectionActive(group) then return false end
 if group=='mounts' then mountCache:Invalidate(reason) else toyCache:Invalidate(reason) end
 collectionPending=collectionPending or {}
 collectionPending[group]=true
 if collectionToken then return true end
 local token,version={},generation
 collectionToken=token
 local function run()
  if collectionToken~=token or generation~=version then return end
  collectionToken=nil
  local pendingCollections=collectionPending
  collectionPending=nil
  local flags={}
  for _,id in ipairs({'mounts','toys'}) do
   if pendingCollections[id] and collectionActive(id) then flags[#flags+1]=id end
  end
  if #flags>0 then queue(flags) end
 end
 if ns.Shared4 then
  local scheduler=service('Scheduler')
  if scheduler then
   local id,reason=scheduler:Schedule(U,0.25,run)
   if id then token.scheduler=scheduler;token.id=id;return true end
   warn('collection-scheduler','Collection refresh could not be scheduled: '..tostring(reason))
  end
 elseif C_Timer and type(C_Timer.NewTimer)=='function' then
  token.timer=C_Timer.NewTimer(0.25,run)
  return true
 else
  warn('collection-scheduler','Collection refresh scheduler unavailable.')
 end
 collectionToken=nil
 return false
end
function U:Discover()
 mountCache:Invalidate('manual discovery')
 return queue({'bags','mounts','toys'})
end
function U:OnProfileChanged()
 pendingRecentMount=nil
 self:CancelDiscovery();discoveryProfile=nil;discoveryConfig=nil
 if enabled() then queue({'bags','mounts','toys'});self:Refresh() end
end
function U:Initialize()
 self:OnProfileChanged()
end
function U:OnModuleChanged()
 if not enabled() then
  toyCache:Invalidate('module disabled')
  self:CancelDiscovery();discoveryProfile=nil;discoveryConfig=nil
  if root then self:Refresh() end
 elseif self.moduleActive~=true then self:Discover();self:Refresh() end
 self.moduleActive=enabled()
 if updateCollectionEvents then updateCollectionEvents() end
end
local function allEntries(c,includeExcluded)
 local list,seen={},{}
 for _,entry in ipairs(c.entries) do
  if type(entry)=='table' and validKind(entry.kind) then
   add(list,seen,entry.kind,entry.id)
  end
 end
 for _,entry in ipairs(discovered) do add(list,seen,entry.kind,entry.id,entry.spell) end
 for _,field in ipairs({'favorites','excluded','order','placement','classificationOverrides'}) do
  for saved,value in pairs(c[field]) do
   if value and type(saved)=='string' then
    local kind,id=saved:match('^(%a+):(%d+)$')
    id=tonumber(id)
    if validKind(kind) then add(list,seen,kind,id) end
   end
  end
 end
 for _,category in pairs(c.categories) do
  if type(category)=='table' then
   for _,saved in ipairs({category.preferred or '',category.preferredIcon or ''}) do
    if type(saved)=='string' then
     local kind,id=saved:match('^(%a+):(%d+)$')
     if validKind(kind) then add(list,seen,kind,tonumber(id)) end
    end
   end
   if type(category.assigned)=='table' then
    for saved,value in pairs(category.assigned) do
     if value and type(saved)=='string' then
      local kind,id=saved:match('^(%a+):(%d+)$');id=tonumber(id)
      if validKind(kind) then add(list,seen,kind,id) end
     end
    end
   end
  end
 end
 local filtered={}
 for _,entry in ipairs(list) do
  local k=key(entry.kind,entry.id)
  if includeExcluded or not c.excluded[k] then
   entry.favorite=c.favorites[k]==true;entry.excluded=c.excluded[k]==true;entry.placement=c.placement[k] or 'auto'
   filtered[#filtered+1]=entry
  end
 end
 table.sort(filtered,function(a,b)
  local ar,br=c.order[key(a.kind,a.id)],c.order[key(b.kind,b.id)]
  if type(ar)~='number' then ar=math.huge end
  if type(br)~='number' then br=math.huge end
  if ar~=br then return ar<br end
  local af=c.favorites[key(a.kind,a.id)] and 1 or 0
  local bf=c.favorites[key(b.kind,b.id)] and 1 or 0
  if af~=bf then return af>bf end
  return key(a.kind,a.id)<key(b.kind,b.id)
 end)
 return filtered
end
function U:GetEntries(includeExcluded) return allEntries(self:GetConfig(),includeExcluded==true) end
local function categoryConfig(c,id)
 local category=c.categories[id]
 if category==nil then category={};c.categories[id]=category end
 if type(category)~='table' then error('Armory Utility Bar: invalid category '..tostring(id)) end
 if category.assigned==nil then category.assigned={} end
 if type(category.assigned)~='table' then error('Armory Utility Bar: invalid category assignments.') end
 if category.excluded==nil then category.excluded={} end
 if type(category.excluded)~='table' then error('Armory Utility Bar: invalid category exclusions.') end
 return category
end
function U:GetCategories()
 local c=self:GetConfig();local result,seen={},{}
 local function insert(id)
  local name=categoryNames[id] or c.customCategories[id]
  if type(name)=='string' and not seen[id] then
   seen[id]=true
   local settings=categoryConfig(c,id)
   result[#result+1]={id=id,name=name,settings=settings}
  end
 end
 for _,id in ipairs(c.categoryOrder) do if type(id)=='string' then insert(id) end end
 for _,definition in ipairs(categoryDefaults) do insert(definition[1]) end
 local extra={}
 for id,name in pairs(c.customCategories) do
  if type(id)=='string' and type(name)=='string' and not seen[id] then extra[#extra+1]=id end
 end
 table.sort(extra)
 for _,id in ipairs(extra) do insert(id) end
 return result
end
local function saveCategoryOrder(c,categories)
 local unknown={}
 for _,id in ipairs(c.categoryOrder) do
  if type(id)~='string' or (not categoryNames[id] and not c.customCategories[id]) then
   unknown[#unknown+1]=id
  end
 end
 for i=#c.categoryOrder,1,-1 do c.categoryOrder[i]=nil end
 for _,category in ipairs(categories) do c.categoryOrder[#c.categoryOrder+1]=category.id end
 for _,id in ipairs(unknown) do c.categoryOrder[#c.categoryOrder+1]=id end
end
function U:MoveCategory(id,direction)
 if direction~=-1 and direction~=1 then return false,'Invalid direction.' end
 local categories=self:GetCategories();local index
 for i,category in ipairs(categories) do if category.id==id then index=i;break end end
 if not index or not categories[index+direction] then return false,'Cannot move category further.' end
 categories[index],categories[index+direction]=categories[index+direction],categories[index]
 saveCategoryOrder(self:GetConfig(),categories)
 self:Refresh();return true
end
function U:MoveCategoryBefore(id,before)
 local categories=self:GetCategories();local index,target
 for i,category in ipairs(categories) do
  if category.id==id then index=i end
  if category.id==before then target=i end
 end
 if not index or (before~=nil and not target) then return false,'Unknown category.' end
 if id==before then return true end
 local moving=table.remove(categories,index)
 if target and target>index then target=target-1 end
 table.insert(categories,target or (#categories+1),moving)
 saveCategoryOrder(self:GetConfig(),categories)
 self:Refresh();return true
end
function U:CreateCategory(name)
 if type(name)~='string' or not name:match('%S') or #name>48 then return false,'Enter a name of 1-48 characters.' end
 local c=self:GetConfig()
 local categories=self:GetCategories()
 if #categories>=MAX then return false,'Category limit reached.' end
 local n=1
 local reserved={}
 for _,id in ipairs(c.categoryOrder) do if type(id)=='string' then reserved[id]=true end end
 while c.customCategories['custom:'..n] or c.categories['custom:'..n] or reserved['custom:'..n] do n=n+1 end
 local id='custom:'..n
 c.customCategories[id]=name
 categories[#categories+1]={id=id}
 saveCategoryOrder(c,categories)
 categoryConfig(c,id);self:Refresh()
 return true,id
end
function U:SetCategoryOption(id,option,value)
 local found=false
 for _,category in ipairs(self:GetCategories()) do if category.id==id then found=true;break end end
 if not found then return false,'Unknown category.' end
 if option=='enabled' or option=='popup' or option=='showEmpty' or option=='automatic' or option=='strongestFirst'
  or (option=='keepLastUsed' and id=='mounts') then
  if type(value)~='boolean' then return false,'Expected a boolean.' end
 elseif option=='direction' then
  if value~='UP' and value~='DOWN' and value~='LEFT' and value~='RIGHT' then return false,'Invalid direction.' end
 elseif option=='preferred' or option=='preferredIcon' then
  if value~=nil and (type(value)~='string' or not value:match('^%a+:%d+$')) then return false,'Invalid preferred action.' end
 elseif option=='source' and (id=='mounts' or id=='toys') then
  if value~='favorites' and value~='all' then return false,'Invalid collection source.' end
 elseif option=='clickBehavior' then
  if value~='drawer' and value~='quick' then return false,'Invalid click behavior.' end
 else return false,'Unknown category option.' end
 local settings=categoryConfig(self:GetConfig(),id)
 if (option=='preferred' or option=='preferredIcon') and value then
  local kind,digits=value:match('^(%a+):(%d+)$')
  if not validKind(kind) or not validID(tonumber(digits)) then
   return false,'Invalid preferred entry.'
  end
  local member=false
  for _,entry in ipairs(self:GetCategoryEntries(id)) do
   if key(entry.kind,entry.id)==value then member=true;break end
  end
  if not member then return false,'Preferred entry is not eligible for this category.' end
 end
 settings[option]=value
 if id=='mounts' and option=='enabled' and not value then
  mountCache:Invalidate('category disabled')
 elseif id=='toys' and option=='enabled' and not value then
  toyCache:Invalidate('category disabled')
 end
 if option=='enabled' and (id=='mounts' or id=='toys') and updateCollectionEvents then
  updateCollectionEvents()
 end
 if option=='source' then
  for saved in pairs(verifiedOwnership) do
   if saved:sub(1,id=='mounts' and 6 or 4)==(id=='mounts' and 'mount:' or 'toy:') then
    verifiedOwnership[saved]=nil
   end
  end
  rebuildDiscovered()
 end
 if id=='mounts' and option=='enabled' and value and mountCache.dirty and enabled() then
  queue({'mounts'})
 elseif id=='toys' and option=='enabled' and value and toyCache.dirty and enabled() then
  queue({'toys'})
 end
 self:Refresh();return true
end
function U:SetCategoryEntry(id,kind,itemID,value)
 if not validKind(kind) or not validID(itemID) then return false,'Invalid entry.' end
 local found=false
 for _,category in ipairs(self:GetCategories()) do if category.id==id then found=true;break end end
 if not found then return false,'Unknown category.' end
 local c=self:GetConfig();local saved=key(kind,itemID)
 categoryConfig(c,id).assigned[saved]=value and true or nil
 if value then c.classificationOverrides[saved]=nil end
 self:Refresh();return true
end
function U:SetClassificationOverride(id,kind,itemID)
 if not validKind(kind) or not validID(itemID) then return false,'Invalid entry.' end
 if id~=nil then
  local found=false
  for _,category in ipairs(self:GetCategories()) do if category.id==id then found=true;break end end
  if not found then return false,'Unknown category.' end
 end
 self:GetConfig().classificationOverrides[key(kind,itemID)]=id or false
 self:Refresh();return true
end
function U:SetCategoryExclusion(id,kind,itemID,value)
 if not validKind(kind) or not validID(itemID) then return false,'Invalid entry.' end
 local found=false
 for _,category in ipairs(self:GetCategories()) do if category.id==id then found=true;break end end
 if not found then return false,'Unknown category.' end
 categoryConfig(self:GetConfig(),id).excluded[key(kind,itemID)]=value and true or nil
 self:Refresh();return true
end
function U:SetDisplayOption(option,value)
 local c=self:GetConfig()
 if option=='showEmpty' then
  if type(value)~='boolean' then return false,'Expected a boolean.' end
 elseif option=='buttonSize' or option=='spacing' or option=='perRow' then
  local limits={buttonSize={20,64},spacing={0,20},perRow={1,12}}
  local range=limits[option]
  if type(value)~='number' or value~=math.floor(value) or value<range[1] or value>range[2] then
   return false,'Value outside supported range.'
  end
 else return false,'Unknown display option.' end
 c[option]=value;self:Refresh();return true
end
local automaticUsable
local function entryStatus(entry)
 if entry.kind=='item' then local present=bagInventory[entry.id]~=nil;return present,present end
 if entry.kind=='spell' then
  if not C_SpellBook or type(C_SpellBook.IsSpellKnown)~='function' then
   warn('spell-known','Spell ownership is unavailable.');return false,false
  end
  local ok,known=pcall(C_SpellBook.IsSpellKnown,entry.id)
  if not ok then warn('spell-known','Could not verify a spell.');return false,false end
  if (type(issecretvalue)=='function' and issecretvalue(known)) or known~=true then return false,false end
  if not C_Spell or type(C_Spell.IsSpellUsable)~='function' then
   warn('spell-usable','Spell usability is unavailable.');return true,false
  end
  local success,usable=pcall(C_Spell.IsSpellUsable,entry.id)
  if not success then warn('spell-usable','Could not verify spell usability.');return true,false end
  if type(issecretvalue)=='function' and issecretvalue(usable) then return true,false end
  return true,usable==true
 end
 if entry.kind=='toy' then
  if collectionCache.toys[entry.id] then
   local allowed=toyAllowed(collectionDetails.toy[entry.id])
   return allowed,allowed
  end
 else
  local cached=collectionCache.mounts[entry.id]
  if cached then
   local info=collectionDetails.mount[entry.id]
   return mountEligible(info)==true,mountUsable(info)==true
  end
 end
 local saved=key(entry.kind,entry.id)
 local verified=verifiedOwnership[saved]
 if verified~=nil then
  if type(verified)=='table' then return true,verified.usable==true end
  return verified==true,verified==true
 end
 if enabled() then
  pending.verifyIDs=pending.verifyIDs or {}
  pending.verifyIDs[saved]={kind=entry.kind,id=entry.id}
  scheduleStep()
 end
 return false,false
end
local function assignmentIndex(c)
 local assigned={}
 for id,settings in pairs(c.categories) do
  if type(settings)=='table' and type(settings.assigned)=='table' then
   for saved,value in pairs(settings.assigned) do
    if value then
     assigned[saved]=assigned[saved] or {}
     assigned[saved][id]=true
    end
   end
  end
 end
 return assigned
end
local function categoryAccepts(c,entry,id,itemCategory)
 if id=='custom' or c.customCategories[id] then return true end
 if id=='mounts' then return entry.kind=='mount' end
 if id=='toys' then return entry.kind=='toy' and itemCategory~='HEARTHSTONE' end
 if id=='hearthstones' then
  return (entry.kind=='item' or entry.kind=='toy') and itemCategory=='HEARTHSTONE'
 end
 return categoryNames[id]~=nil and entry.kind=='item'
end
local function belongs(c,assigned,entry,id)
 local saved=key(entry.kind,entry.id)
 local override=c.classificationOverrides[saved]
 local itemCategory
 if entry.kind=='item' or entry.kind=='toy' then itemCategory=classification:Get(entry.id) end
 if not categoryAccepts(c,entry,id,itemCategory) then return false end
 if type(override)=='string' and not categoryAccepts(c,entry,override,itemCategory) then override=nil end
 if id=='custom' or c.customCategories[id] then
  return override==id or (override~=false and type(override)~='string' and assigned[saved] and assigned[saved][id]==true) or false
 end
 if type(override)=='string' then return override==id end
 if override~=false and assigned[saved] then
  local builtIn=false
  for categoryID in pairs(assigned[saved]) do
   if categoryNames[categoryID] and categoryID~='custom'
    and categoryAccepts(c,entry,categoryID,itemCategory) then
    builtIn=true;break
   end
  end
  if builtIn then return assigned[saved][id]==true end
 end
 if entry.kind=='mount' then return id=='mounts' end
 if entry.kind=='toy' then
  return (itemCategory=='HEARTHSTONE' and id=='hearthstones')
   or (itemCategory~='HEARTHSTONE' and id=='toys')
 end
 return entry.kind=='item' and classification:Includes(itemCategory,id) or false
end
function U:GetCategoryEntries(id,entries,assigned,includeExcluded)
 local c=self:GetConfig();local settings=categoryConfig(c,id)
 assigned=assigned or assignmentIndex(c)
 local result={}
 for _,entry in ipairs(entries or allEntries(c)) do
  local entryKey=key(entry.kind,entry.id)
  if not c.excluded[entryKey] and (includeExcluded or not settings.excluded[entryKey])
   and belongs(c,assigned,entry,id) then
   local eligible,usable=entryStatus(entry)
   if eligible then
    entry.available=usable
    entry.usable=automaticUsable(entry)
    local cache=entry.kind=='item' and collectionCache.items
     or entry.kind=='mount' and collectionCache.mounts
     or entry.kind=='toy' and collectionCache.toys
    entry.discovered=cache and cache[entry.id]~=nil or false
    result[#result+1]=entry
   end
  end
 end
 return result
end
function U:GetCategoryChoices(id,includeExcluded)
 return self:GetCategoryEntries(id,nil,nil,includeExcluded==true)
end
function U:GetEntryName(entry)
 if entry.kind=='mount' then local info=collectionDetails.mount[entry.id] or mountInfo(entry.id);return info and info.name or 'Unknown mount' end
 if entry.kind=='toy' then local info=collectionDetails.toy[entry.id] or toyInfo(entry.id);return info and info.name or 'Unknown toy' end
 if entry.kind=='spell' then
  if C_Spell and type(C_Spell.GetSpellInfo)=='function' then
   local ok,info=pcall(C_Spell.GetSpellInfo,entry.id)
   if not ok then warn('spell-info','Could not inspect spell metadata.')
   elseif not (type(issecretvalue)=='function' and issecretvalue(info)) and type(info)=='table'
    and not (type(issecretvalue)=='function' and issecretvalue(info.name))
    and type(info.name)=='string' then return info.name end
  end
  return 'Unknown spell'
 end
 if C_Item and type(C_Item.GetItemInfo)=='function' then
  local ok,name=pcall(C_Item.GetItemInfo,entry.id)
  if ok and not (type(issecretvalue)=='function' and issecretvalue(name)) and type(name)=='string' and name~='' then return name end
 end
 return 'Unknown item'
end
function U:GetCategoryIcon(id,entry)
 if entry then
  local icon
  if entry.kind=='mount' then local info=collectionDetails.mount[entry.id] or mountInfo(entry.id);icon=info and info.icon
  elseif entry.kind=='toy' then local info=collectionDetails.toy[entry.id] or toyInfo(entry.id);icon=info and info.icon
  elseif entry.kind=='spell' and C_Spell and type(C_Spell.GetSpellTexture)=='function' then
   local ok,value=pcall(C_Spell.GetSpellTexture,entry.id);if ok then icon=value end
  elseif C_Item and type(C_Item.GetItemIconByID)=='function' then
   local ok,value=pcall(C_Item.GetItemIconByID,entry.id);if ok then icon=value end
  end
  if type(issecretvalue)=='function' and issecretvalue(icon) then icon=nil end
  if type(icon)~='number' and type(icon)~='string' then icon=nil end
  if icon and icon~=134400 and icon~='Interface\\Icons\\INV_Misc_QuestionMark' then return icon end
 end
 return categoryIcons[id] or categoryIcons.custom
end
function U:Move(kind,id,direction)
 if not validID(id) or not validKind(kind)
  or (direction~=-1 and direction~=1) then return false,'Invalid entry or direction.' end
 local entries=self:GetEntries(true)
 local index
 for i,entry in ipairs(entries) do if entry.kind==kind and entry.id==id then index=i;break end end
 if not index or not entries[index+direction] then return false,'Cannot move entry further.' end
 entries[index],entries[index+direction]=entries[index+direction],entries[index]
 local order=self:GetConfig().order
 for i,entry in ipairs(entries) do order[key(entry.kind,entry.id)]=i end
 self:Refresh();return true
end
function U:SetPlacement(kind,id,placement)
 if not validID(id) or not validKind(kind)
  or (placement~='primary' and placement~='drawer' and placement~='auto') then
  return false,'Invalid entry or placement.'
 end
 local entries=self:GetEntries(true)
 local found,primary=false,0
 for _,entry in ipairs(entries) do
  if entry.kind==kind and entry.id==id then found=true
  elseif entry.placement=='primary' then primary=primary+1 end
 end
 if not found then return false,'Entry not found.' end
 if placement=='primary' and primary>=6 then return false,'Primary bar is full.' end
 self:GetConfig().placement[key(kind,id)]=placement~='auto' and placement or nil
 self:Refresh();return true
end
local buttons,popupButtons={},{}
local popupCategory,popupPage=nil,1
local popupNext
local POPUP_PAGE_SIZE=12
local function newAction(name,parent)
 local button=CreateFrame('Button',name,parent,'SecureActionButtonTemplate')
 button:RegisterForClicks('AnyUp')
 button:SetAttribute('useOnKeyDown',false)
 local icon=button:CreateTexture(nil,'ARTWORK');icon:SetAllPoints();button.icon=icon
 button:SetScript('OnEnter',function(self)
  if GameTooltip then
   GameTooltip:SetOwner(self,'ANCHOR_RIGHT')
   if self.entry and (self.entry.kind=='item' or self.entry.kind=='toy') then GameTooltip:SetItemByID(self.entry.id)
   else GameTooltip:SetText(self.entry and U:GetEntryName(self.entry) or self.categoryName or 'Utility category') end
   if self.categoryEmptyReason and GameTooltip.AddLine then GameTooltip:AddLine(self.categoryEmptyReason) end
   if self.categoryWarning and GameTooltip.AddLine then GameTooltip:AddLine(self.categoryWarning) end
   if ((self.entry and not self.entry.usable) or self.categoryUnavailable) and GameTooltip.AddLine then GameTooltip:AddLine('Unavailable') end
   GameTooltip:Show()
  end
 end)
 button:SetScript('OnLeave',function() if GameTooltip then GameTooltip:Hide() end end)
 button:HookScript('OnClick',function(self,mouseButton)
  if mouseButton=='RightButton' then summonMount(self) end
 end)
 button:Hide()
 return button
end
local function configureAction(button,entry)
 button:SetAttribute('type',nil);button:SetAttribute('item',nil)
 button:SetAttribute('spell',nil);button:SetAttribute('toy',nil)
 button:SetAttribute('macro',nil);button:SetAttribute('macrotext',nil)
 button:SetAttribute('type1',nil);button:SetAttribute('item1',nil)
 button:SetAttribute('spell1',nil);button:SetAttribute('toy1',nil)
 button:SetAttribute('macro1',nil);button:SetAttribute('macrotext1',nil)
 button:SetAttribute('type2',nil);button:SetAttribute('item2',nil)
 button:SetAttribute('spell2',nil);button:SetAttribute('toy2',nil)
 button:SetAttribute('macro2',nil);button:SetAttribute('macrotext2',nil)
 local suffix='2'
 button.entry=entry
 local icon
 if entry then
  if entry.kind=='mount' then
   local info=mountInfo(entry.id)
   if info and validID(info.spellID) and C_Spell and type(C_Spell.GetSpellTexture)=='function' then
    local ok,value=pcall(C_Spell.GetSpellTexture,info.spellID);if ok then icon=value end
   end
  elseif entry.kind=='toy' then
   if entry.usable and (collectionCache.toys[entry.id] or toyEligible(entry.id)) then
    button:SetAttribute('type'..suffix,'toy');button:SetAttribute('toy'..suffix,entry.id)
   end
  elseif entry.kind=='spell' then
   if entry.usable then button:SetAttribute('type'..suffix,'spell');button:SetAttribute('spell'..suffix,entry.id) end
  elseif entry.usable then
   button:SetAttribute('type'..suffix,'item');button:SetAttribute('item'..suffix,'item:'..entry.id)
  end
  if not icon and (entry.kind=='item' or entry.kind=='toy') and C_Item and type(C_Item.GetItemIconByID)=='function' then
   local ok,value=pcall(C_Item.GetItemIconByID,entry.id);if ok then icon=value end
  end
  if not icon then icon=U:GetCategoryIcon(button.categoryID or 'custom',entry) end
 end
 if type(issecretvalue)=='function' and issecretvalue(icon) then icon=nil end
 button.icon:SetTexture(icon or 134400)
end
local function categoryButton(index)
 if buttons[index] then return buttons[index] end
 local button=newAction('ArmoryUtilityCategory'..index,root)
 button:HookScript('OnClick',function(self,mouseButton)
  if not self.drawerEnabled or mouseButton~='LeftButton' then return end
  if locked() then warn('popup-combat','Popup changes are unavailable during combat.');return end
  if popupCategory==self.categoryID then popupCategory=nil else popupCategory=self.categoryID end
  popupPage=1;U:Refresh()
 end)
 buttons[index]=button
 return button
end
local function createUI()
 if root or type(CreateFrame)~='function' or not UIParent then return end
 root=CreateFrame('Frame','ArmoryUtilityBarFrame',UIParent)
 root:SetSize(260,42);root:SetPoint('CENTER',UIParent,'CENTER',0,-190)
 if ns.LayoutManager and ns.LayoutManager.Register then
  ns.LayoutManager:Register('UtilityBar',root,{'CENTER','UIParent','CENTER',0,-190})
 end
 popupNext=CreateFrame('Button',nil,root,'UIPanelButtonTemplate')
 popupNext:SetSize(30,18);popupNext:SetText('>')
 popupNext:SetScript('OnClick',function()
  if locked() then warn('popup-combat','Popup changes are unavailable during combat.');return end
  popupPage=popupPage+1;U:Refresh()
 end)
 popupNext:Hide()
end
automaticUsable=function(entry)
 if not entry.available then return false end
 if entry.kind~='item' then return true end
 if not C_Item or type(C_Item.IsUsableItem)~='function' then
  warn('usability','Item usability is unavailable; automatic item selection is disabled.')
  return false
 end
 if not collectionCache.items[entry.id] then return false end
 local ok,usable=pcall(C_Item.IsUsableItem,entry.id)
 if not ok then warn('usability','Could not verify item usability.');return false end
 if (type(issecretvalue)=='function' and issecretvalue(usable)) or usable~=true then return false end
 if type(C_Item.GetItemInfo)=='function' and type(UnitLevel)=='function' then
  local good,_,_,_,_,minimum=pcall(C_Item.GetItemInfo,entry.id)
  local levelOK,level=pcall(UnitLevel,'player')
  if not good or not levelOK then warn('item-level','Could not verify an item level requirement.');return false end
  if type(issecretvalue)=='function' and (issecretvalue(minimum) or issecretvalue(level)) then return false end
  if type(minimum)=='number' and type(level)=='number' and minimum>level then return false end
 end
 return true
end
local function sortedMembers(members,options,c,categoryID)
 local ranks={}
 for _,entry in ipairs(members) do
  local saved=key(entry.kind,entry.id)
  local priority=0
  if entry.kind=='item' or entry.kind=='toy' then local _;_,priority=classification:Get(entry.id) end
  ranks[entry]={usable=entry.usable,preferred=saved==options.preferred,
   manual=type(c.order[saved])=='number' and c.order[saved] or math.huge,priority=priority or 0}
 end
 table.sort(members,function(a,b)
  local x,y=ranks[a],ranks[b]
  if x.usable~=y.usable then return x.usable end
  if x.preferred~=y.preferred then return x.preferred end
  if x.manual~=y.manual then return x.manual<y.manual end
  if options.strongestFirst~=false and x.priority~=y.priority then return x.priority>y.priority end
  return key(a.kind,a.id)<key(b.kind,b.id)
 end)
 local selected=members[1]
 local canSelect=selected and ranks[selected].usable
  and (options.automatic~=false or ranks[selected].preferred)
 if categoryID=='mounts' or categoryID=='toys' then
  table.sort(members,function(a,b)
   local first=collectionDetails[a.kind] and collectionDetails[a.kind][a.id]
   local second=collectionDetails[b.kind] and collectionDetails[b.kind][b.id]
   local af,bf=first~=nil and first.favorite==true,second~=nil and second.favorite==true
   if af~=bf then return af end
   local an,bn=first and first.name or '',second and second.name or ''
   local al,bl=an:lower(),bn:lower()
   if al~=bl then return al<bl end
   if an~=bn then return an<bn end
   return a.id<b.id
  end)
 end
 return canSelect and selected or nil
end
function U:GetCategoryState(id,entries,assigned)
 local c=self:GetConfig();local options=categoryConfig(c,id)
 local members=self:GetCategoryEntries(id,entries,assigned)
 local selected=sortedMembers(members,options,c,id)
 if id=='mounts' and options.keepLastUsed==true then
  local last=recentMount()
  for _,entry in ipairs(members) do
   if entry.kind=='mount' and entry.id==last and entry.usable then selected=entry;break end
  end
 end
 local icon,discoveredCount,usableCount=nil,0,0
 for _,entry in ipairs(members) do
  if entry.discovered then discoveredCount=discoveredCount+1 end
  if entry.usable then usableCount=usableCount+1 end
  if key(entry.kind,entry.id)==options.preferredIcon then icon=entry end
 end
 return {entries=members,action=selected,icon=selected or icon,discoveredCount=discoveredCount,
  eligibleCount=#members,usableCount=usableCount}
end
function U:Refresh()
 if type(CreateFrame)~='function' or not UIParent then return false,'UI unavailable' end
 local inCombat,reason=combatState()
 if inCombat==nil then
  self.pending=true
  warn('combat','Cannot safely update buttons: '..tostring(reason))
  return false,reason
 end
 warnings.combat=nil
 if inCombat then
  self.pending=true
  local combat=ns.Shared4 and service('Combat')
  if combat and not self.queued then
   self.queued=true
   local result
   local ok,status=combat:RunWhenSafe(self,'refresh',function()
    self.queued=false;result=self:Refresh()
   end)
   if not ok then
    self.queued=false;warn('queue','Could not defer button update: '..tostring(status))
   elseif status=='executed' then return result
   else warnings.queue=nil end
  end
  return false,'deferred'
 end
 if self.queued then
  local combat=service('Combat')
  if combat then combat:CancelPending(self,'refresh') end
  self.queued=false
 end
 if not enabled() and not root then self.pending=false;return true end
 createUI();if not root then return false end
 self.pending=false
 if not enabled() then
  popupCategory=nil;popupPage=1
  root:Hide();return true
 end
 local c=self:GetConfig()
 local size=type(c.buttonSize)=='number' and math.max(20,math.min(64,c.buttonSize)) or 30
 local spacing=type(c.spacing)=='number' and math.max(0,math.min(20,c.spacing)) or 6
 local entries=allEntries(c)
 local assigned=assignmentIndex(c)
 relevantItems={}
 for _,entry in ipairs(entries) do
  if entry.kind=='item' or entry.kind=='toy' then relevantItems[entry.id]=true end
 end
 local visible,opened=0,false
 for _,b in ipairs(buttons) do b:Hide() end
 for _,b in ipairs(popupButtons) do b:Hide() end
 popupNext:Hide()
 for _,category in ipairs(self:GetCategories()) do
  local options=category.settings
  local state=self:GetCategoryState(category.id,entries,assigned)
  local members,selected=state.entries,state.action
  local emptyFavorites=category.id=='mounts' and c.auto and c.mounts
   and options.source~='all' and mountCache.initialized and not mountCache.dirty
   and mountCache.favoriteCount==0 and state.eligibleCount==0
  if options.enabled~=false and (state.eligibleCount>0 or options.showEmpty==true or c.showEmpty==true or emptyFavorites) then
   visible=visible+1
   local button=categoryButton(visible)
   button.categoryID=category.id;button.categoryName=category.name
   button.categoryEmptyReason=emptyFavorites and 'No favorite mounts.' or nil
   button.categoryWarning=category.id=='toys' and toyCache.completeness=='partial'
    and 'Toy Box filters may hide toys; this list is partial.' or nil
   button.categoryUnavailable=not selected and state.eligibleCount>0
   button.drawerEnabled=options.popup~=false
   button:SetSize(size,size);button:ClearAllPoints()
   button:SetPoint('TOPLEFT',root,'TOPLEFT',(visible-1)*(size+spacing),0)
   configureAction(button,selected)
   button.entry=selected
   button.icon:SetTexture(self:GetCategoryIcon(category.id,state.icon))
   button:Show()
   local alternatives=members
   if options.popup~=false and #alternatives>0 then
    if popupCategory==category.id then
     opened=true
     local pages=math.ceil(#alternatives/POPUP_PAGE_SIZE)
     if popupPage>pages then popupPage=1 end
     local direction=options.direction or 'UP'
     local dx,dy=0,size+spacing
     if direction=='DOWN' then dy=-dy elseif direction=='LEFT' then dx=-dy;dy=0 elseif direction=='RIGHT' then dx=dy;dy=0 end
     local count=math.min(POPUP_PAGE_SIZE,#alternatives-(popupPage-1)*POPUP_PAGE_SIZE)
     for i=1,count do
      local popup=popupButtons[i]
      if not popup then popup=newAction('ArmoryUtilityPopup'..i,root);popupButtons[i]=popup end
      popup.isDrawer=true;popup.categoryID=category.id
      popup:SetSize(size,size);popup:ClearAllPoints();popup:SetPoint('CENTER',button,'CENTER',dx*i,dy*i)
      configureAction(popup,alternatives[(popupPage-1)*POPUP_PAGE_SIZE+i]);popup:Show()
     end
     if pages>1 then
      popupNext:ClearAllPoints();popupNext:SetPoint('CENTER',button,'CENTER',dx*(count+1),dy*(count+1));popupNext:Show()
     end
    end
   end
  end
 end
 if not opened then popupCategory=nil;popupPage=1 end
 root:SetSize(math.max(1,visible*(size+spacing)-spacing),math.max(1,size))
 root:Show();return true
end
-- Discovery never configures secure attributes during combat.
if type(CreateFrame)=='function' then
 events=CreateFrame('Frame')
 local collectionEvents={
  mounts={'COMPANION_UPDATE','COMPANION_LEARNED','COMPANION_UNLEARNED','NEW_MOUNT_ADDED','MOUNT_JOURNAL_USABILITY_CHANGED'},
  toys={'NEW_TOY_ADDED','TOYS_UPDATED'},
 }
 updateCollectionEvents=function()
  for group,names in pairs(collectionEvents) do
   local active=collectionActive(group)
   for _,name in ipairs(names) do
    if active then events:RegisterEvent(name) else events:UnregisterEvent(name) end
   end
  end
 end
 for _,name in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','PLAYER_REGEN_ENABLED','PLAYER_MOUNT_DISPLAY_CHANGED','BAG_UPDATE_DELAYED','PLAYER_LEVEL_CHANGED','PLAYER_SPECIALIZATION_CHANGED','SPELLS_CHANGED','ITEM_DATA_LOAD_RESULT','GET_ITEM_INFO_RECEIVED'}) do
  events:RegisterEvent(name)
 end
  events:SetScript('OnEvent',function(_,event,itemID,success)
   if event=='PLAYER_REGEN_ENABLED' then
    if enabled() and classification:HasDeferred() then queue({'bags'}) end
    if U.pending and not U.queued then U:Refresh() end
    return
   end
   if not enabled() then return end
   if event=='PLAYER_MOUNT_DISPLAY_CHANGED' then confirmRecentMount();return end
   if event=='COMPANION_UPDATE' then
    if itemID==nil or itemID=='MOUNT' then confirmRecentMount() end
    return
   end
  if event=='ITEM_DATA_LOAD_RESULT' or event=='GET_ITEM_INFO_RECEIVED' then
   if (type(issecretvalue)=='function' and issecretvalue(success)) or success~=true then return end
    if not validID(itemID) or not (bagInventory[itemID] or relevantItems[itemID] or (work and work.inventory[itemID])) then return end
    if work and work.phase=='items' and work.processingID==itemID then return end
    classification:Invalidate(itemID)
    queue({},itemID)
   elseif event=='BAG_UPDATE_DELAYED' then queue({'bags'})
   elseif event=='COMPANION_LEARNED' or event=='COMPANION_UNLEARNED' or event=='NEW_MOUNT_ADDED'
    or event=='MOUNT_JOURNAL_USABILITY_CHANGED' or event=='PLAYER_LEVEL_CHANGED' then
    if readingMount and event=='MOUNT_JOURNAL_USABILITY_CHANGED' then return end
    confirmRecentMount()
    for saved in pairs(verifiedOwnership) do if saved:match('^mount:') then verifiedOwnership[saved]=nil end end
    deferCollectionRefresh('mounts',event)
   elseif event=='NEW_TOY_ADDED' or event=='TOYS_UPDATED' then
    for saved in pairs(verifiedOwnership) do if saved:match('^toy:') then verifiedOwnership[saved]=nil end end
    deferCollectionRefresh('toys',event)
   elseif event=='SPELLS_CHANGED' then U:Refresh()
   elseif event=='PLAYER_SPECIALIZATION_CHANGED' then U:OnProfileChanged()
   elseif event=='PLAYER_ENTERING_WORLD' then queue({'bags','mounts'})
   else U:Discover()
  end
 end)
 if type(hooksecurefunc)=='function' then
  for _,entry in ipairs({{C_MountJournal,'SetIsFavorite','mounts','mount:'},{C_ToyBox,'SetIsFavorite','toys','toy:'}}) do
   if entry[1] and type(entry[1][entry[2]])=='function' then
    hooksecurefunc(entry[1],entry[2],function()
     if not enabled() then return end
     for saved in pairs(verifiedOwnership) do if saved:sub(1,#entry[4])==entry[4] then verifiedOwnership[saved]=nil end end
     deferCollectionRefresh(entry[3],'favorite')
    end)
   end
  end
 end
end

-- Discoverable through Shared4; legacy module enablement remains ModuleManager-owned.
if ns.Shared4 and ns.Shared4.RegisterService then
 local ok,err=ns.Shared4:RegisterService('UtilityBar',1,function() return U end)
 if not ok then error(err) end
end
