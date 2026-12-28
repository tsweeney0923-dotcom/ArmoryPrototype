-- Armory Inventory Data: account-wide cached snapshots; original implementation.
local _,ns=...
ns.InventoryData=ns.InventoryData or {}
local D=ns.InventoryData
local bankAccessOpen=false
local rebaselineAfterBank=false
local pushHints={}
local queueToken=0
local captureQueued=false
local liveSnapshotAvailable=false
local lastCaptureFailed=false
local function secret(v) return type(issecretvalue)=='function' and issecretvalue(v)==true end
local function safe(v) if secret(v) then return nil end return v end
local function root()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 ArmoryPrototypeDB.inventoryCache=ArmoryPrototypeDB.inventoryCache or {schema=1,characters={},revision=0}
 ArmoryPrototypeDB.inventoryCache.revision=type(ArmoryPrototypeDB.inventoryCache.revision)=='number'
  and ArmoryPrototypeDB.inventoryCache.revision or 0
 return ArmoryPrototypeDB.inventoryCache
end
local function usableCharacterKey(key)
 if secret(key) or type(key)~='string' then return false end
 local name,realm=key:match('^([^%-]+)%-(.+)$')
 return name~=nil and realm~=nil and name~='Unknown' and realm~='Unknown'
end
local function isPositiveInteger(value)
 return type(value)=='number' and not secret(value) and value==value and value%1==0 and value>0
end
local function signature(id,link)
 if ns.InventoryIdentity and ns.InventoryIdentity.Signature then
  return ns.InventoryIdentity:Signature(id,link)
 end
 if secret(link) or not isPositiveInteger(id) or type(link)~='string' or link=='' then return nil end
 return tostring(id)..'\031'..link
end
local function fallbackIdentity(itemSignature,bag,slot,equipment)
 if ns.InventoryIdentity and ns.InventoryIdentity.Fallback then
  return ns.InventoryIdentity:Fallback(itemSignature,bag,slot,equipment)
 end
 if not itemSignature then return nil end
 local location=equipment and 'equipment' or tostring(bag)
 return 'f:'..itemSignature..'\031'..location..':'..tostring(slot)
end
local function itemGUID(bag,slot,equipment)
 if ns.InventoryIdentity and ns.InventoryIdentity.GetGUID then
  return ns.InventoryIdentity:GetGUID(bag,slot,equipment)
 end
 if type(ItemLocation)~='table' or type(C_Item)~='table'
   or type(C_Item.GetItemGUID)~='function' then return nil end
 local ok,location
 if equipment then
  if type(ItemLocation.CreateFromEquipmentSlot)~='function' then return nil end
  ok,location=pcall(ItemLocation.CreateFromEquipmentSlot,ItemLocation,slot)
 else
  if type(ItemLocation.CreateFromBagAndSlot)~='function' then return nil end
  ok,location=pcall(ItemLocation.CreateFromBagAndSlot,ItemLocation,bag,slot)
 end
 if not ok or secret(location) or not location then return nil end
 local success,guid=pcall(C_Item.GetItemGUID,location)
 if not success or secret(guid) or type(guid)~='string' or guid=='' then return nil end
 return guid
end
function D:GetLiveItemIdentity(bag,slot,id,link)
 if ns.InventoryIdentity and ns.InventoryIdentity.GetLive then
  return ns.InventoryIdentity:GetLive(bag,slot,id,link)
 end
 local guid=itemGUID(bag,slot,false)
 local itemSignature=signature(id,link)
 if not itemSignature then return nil,guid end
 return guid and 'g:'..guid or fallbackIdentity(itemSignature,bag,slot,false),guid
end
local function itemBinding(bag,slot,equipment)
 if ns.InventoryIdentity and ns.InventoryIdentity.GetBinding then
  return ns.InventoryIdentity:GetBinding(bag,slot,equipment)
 end
 if type(ItemLocation)~='table' or type(C_Item)~='table' then return nil,nil end
 local ok,location
 if equipment then
  if type(ItemLocation.CreateFromEquipmentSlot)~='function' then return nil,nil end
  ok,location=pcall(ItemLocation.CreateFromEquipmentSlot,ItemLocation,slot)
 else
  if type(ItemLocation.CreateFromBagAndSlot)~='function' then return nil,nil end
  ok,location=pcall(ItemLocation.CreateFromBagAndSlot,ItemLocation,bag,slot)
 end
 if not ok or secret(location) or not location then return nil,nil end
 local bound,warbound
 if type(C_Item.IsBound)=='function' then
  local success,value=pcall(C_Item.IsBound,location)
  if success and type(value)=='boolean' and not secret(value) then bound=value end
 end
 if type(C_Item.IsBoundToAccountUntilEquip)=='function' then
  local success,value=pcall(C_Item.IsBoundToAccountUntilEquip,location)
  if success and type(value)=='boolean' and not secret(value) then warbound=value end
 end
 return bound,warbound
end
local equipmentSetErrorReported=false
local equipmentVisualErrors={}
local function equipmentVisual(name,fn,slot)
 if type(fn)~='function' then return nil end
 local ok,value=pcall(fn,'player',slot)
 if not ok then
  if not equipmentVisualErrors[name] then
   equipmentVisualErrors[name]=true
   print('Armory: Could not read equipped item '..name..': '..tostring(value))
  end
  return nil
 end
 return safe(value)
end
local function equipmentSetMembership(bag,slot)
 if type(C_Container.GetContainerItemEquipmentSetInfo)~='function' then return nil end
 local ok,value,names=pcall(C_Container.GetContainerItemEquipmentSetInfo,bag,slot)
 if not ok then
  if not equipmentSetErrorReported then
   equipmentSetErrorReported=true
   print('Armory: Could not read equipment-set membership: '..tostring(value))
  end
  return nil
 end
 if not secret(value) and type(value)=='boolean' then
  if value and not secret(names) and type(names)=='string' and names~='' then
   return value,names
  end
  return value
 end
 return nil
end
local questInfoErrorReported=false
local function questItemStatus(bag,slot)
 if type(C_Container.GetContainerItemQuestInfo)~='function' then return nil end
 local ok,info=pcall(C_Container.GetContainerItemQuestInfo,bag,slot)
 if not ok then
  if not questInfoErrorReported then
   questInfoErrorReported=true
   print('Armory: Could not read item quest information: '..tostring(info))
  end
  return nil
 end
 if secret(info) or type(info)~='table'
  or secret(info.isQuestItem) or secret(info.questID) or secret(info.isActive) then return nil end
 if info.isQuestItem==true or info.questID~=nil or info.isActive==true then return true end
 if info.isQuestItem==false and info.isActive==false then return false end
 return nil
end
local upgradeErrorReported=false
local function canUpgradeItem(bag,slot)
 if type(ItemLocation)~='table' or type(ItemLocation.CreateFromBagAndSlot)~='function'
  or type(C_ItemUpgrade)~='table' or type(C_ItemUpgrade.CanUpgradeItem)~='function' then return nil end
 local ok,location=pcall(ItemLocation.CreateFromBagAndSlot,ItemLocation,bag,slot)
 if not ok or secret(location) or not location then return nil end
 local success,value=pcall(C_ItemUpgrade.CanUpgradeItem,location)
 if not success then
  if not upgradeErrorReported then
   upgradeErrorReported=true
   print('Armory: Could not read item upgrade eligibility: '..tostring(value))
  end
  return nil
 end
 if not secret(value) and type(value)=='boolean' then return value end
 return nil
end
local function addTotal(totals,itemSignature,count)
 if not itemSignature or not isPositiveInteger(count) then return false end
 totals[itemSignature]=(totals[itemSignature] or 0)+count
 return true
end
local function copyMap(source)
 local result={}
 if secret(source) or type(source)~='table' then return result end
 for key,value in pairs(source or {}) do
  if not secret(key) and not secret(value) then
   if type(value)=='table' then
    local ok,itemSignature,count,link,id,bag,slot,order,guid,identity=pcall(function()
     return value.signature,value.count,value.link,value.id,value.bag,value.slot,value.order,
      value.guid,value.identity
    end)
    if ok then
     result[key]={signature=safe(itemSignature),count=safe(count),link=safe(link),id=safe(id),
      bag=safe(bag),slot=safe(slot),order=safe(order),guid=safe(guid),identity=safe(identity)}
    end
   else result[key]=value end
  end
 end
 return result
end
local function validTracking(record)
 local tracking=record.newItemTracking
 if not secret(tracking) and type(tracking)=='table' then
  local ok,schema,pending,nextOrder=pcall(function()
   return tracking.schema,tracking.pendingOrder,tracking.nextOrder
  end)
  if ok and not secret(pending) and type(pending)=='table' then
   local needsBaseline=safe(schema)~=2
   tracking.schema=2
   if not isPositiveInteger(safe(nextOrder)) then tracking.nextOrder=0 end
   if needsBaseline then
    local previousItems=safe(tracking.previousItems)
    if type(previousItems)=='table' then
     for _,entry in ipairs(pending) do
      if not secret(entry) and type(entry)=='table' then
       local entryOK,identity,guid,itemSignature,count=pcall(function()
        return entry.identity,entry.guid,entry.signature,entry.count
       end)
       local countSecret=secret(count)
       identity,guid,itemSignature,count=safe(identity),safe(guid),safe(itemSignature),safe(count)
       if entryOK and not countSecret and count==nil then
        local previousKey=type(identity)=='string' and identity
         or (type(guid)=='string' and 'g:'..guid)
        local previous=previousKey and previousItems[previousKey]
        if not secret(previous) and type(previous)=='table' then
         local previousSignature,previousCount=safe(previous.signature),safe(previous.count)
         if previousSignature==itemSignature and isPositiveInteger(previousCount) then
          entry.count=previousCount
         end
        end
       end
      end
     end
    end
    tracking.baselineComplete=false
    tracking.previousTotals=nil
    tracking.previousItems=nil
    tracking.bankMode=nil
   end
   return tracking
  end
 end
 tracking={schema=2,baselineComplete=false,pendingOrder={},nextOrder=0}
 record.newItemTracking=tracking
 return tracking
end
local function invalidateTracking(record)
 local tracking=record and record.newItemTracking
 if secret(tracking) or type(tracking)~='table' then return end
 pcall(function() tracking.baselineComplete=false end)
end
local function updateTracking(record,owned,ownedOrder,totals,hints,forceBaseline,acquiredAt)
 local tracking=validTracking(record)
 local baselineComplete=safe(tracking.baselineComplete)
 local baselineNeeded=forceBaseline==true or baselineComplete~=true
  or secret(tracking.previousTotals) or type(tracking.previousTotals)~='table'
  or secret(tracking.previousItems) or type(tracking.previousItems)~='table'
 if not baselineNeeded then
  for itemSignature,count in pairs(tracking.previousTotals) do
   if secret(itemSignature) or type(itemSignature)~='string' or not isPositiveInteger(count) then
    baselineNeeded=true;break
   end
  end
 end
 if not baselineNeeded then
  for guid,item in pairs(tracking.previousItems) do
   if secret(guid) or type(guid)~='string' or secret(item) or type(item)~='table' then
    baselineNeeded=true;break
   end
   local ok,itemSignature,count=pcall(function() return item.signature,item.count end)
   if not ok or secret(itemSignature) or type(itemSignature)~='string' or not isPositiveInteger(count) then
    baselineNeeded=true;break
   end
  end
 end
 if baselineNeeded then
  tracking.baselineComplete=true
  tracking.previousTotals=copyMap(totals)
  tracking.previousItems=copyMap(owned)
  return true
 end

 local gains={}
 for itemSignature,count in pairs(totals) do
  local previous=tracking.previousTotals[itemSignature] or 0
  if count>previous then gains[itemSignature]=count-previous end
 end
 local candidates={}
 local allocated={}
 for _,item in ipairs(ownedOrder) do
  local remaining=(gains[item.signature] or 0)-(allocated[item.signature] or 0)
  if remaining>0 then
   local previous=tracking.previousItems[item.identity]
   local quantity
   if previous then
    local previousSignature=safe(previous.signature)
    local previousCount=safe(previous.count)
    if previousSignature==item.signature and isPositiveInteger(previousCount) and item.count>previousCount then
     quantity=math.min(remaining,item.count-previousCount)
    end
   else
    quantity=math.min(remaining,item.count)
   end
   if quantity and quantity>0 then
    candidates[#candidates+1]={item=item,count=quantity}
    allocated[item.signature]=(allocated[item.signature] or 0)+quantity
   end
  end
 end

 local orderedCandidates,usedCandidates={},{}
 for hintIndex,hint in ipairs(hints or {}) do
  if not secret(hint) and type(hint)=='table' then
   local hintBag,hintIcon=safe(hint.bag),safe(hint.icon)
   if type(hintBag)=='number' and type(hintIcon)=='number' then
    for candidateIndex,candidate in ipairs(candidates) do
     local item=candidate.item
     if not usedCandidates[candidateIndex] and item.bag==hintBag and item.icon==hintIcon then
      orderedCandidates[#orderedCandidates+1]=candidate
      usedCandidates[candidateIndex]=true
      break
     end
    end
   end
  end
 end
 for candidateIndex,candidate in ipairs(candidates) do
  if not usedCandidates[candidateIndex] then
   orderedCandidates[#orderedCandidates+1]=candidate
  end
 end
 for _,candidate in ipairs(orderedCandidates) do
  local item=candidate.item
  local nextOrder=safe(tracking.nextOrder)
  if type(nextOrder)~='number' or secret(nextOrder) or nextOrder<0 or nextOrder%1~=0 then nextOrder=0 end
  tracking.nextOrder=nextOrder+1
  tracking.pendingOrder[#tracking.pendingOrder+1]={
   guid=item.guid,identity=item.identity,signature=item.signature,count=candidate.count,
   id=item.id,order=tracking.nextOrder,acquiredAt=acquiredAt
  }
 end
 tracking.previousTotals=copyMap(totals)
 tracking.previousItems=copyMap(owned)
 return true
end
function D:GetKey()
 local name,realm
 if type(UnitFullName)=='function' then
  local ok
  ok,name,realm=pcall(UnitFullName,'player')
  if not ok then name,realm=nil,nil end
 end
 local realmOK,playerRealm=pcall(GetRealmName)
 name=safe(name) or 'Unknown';realm=safe(realm) or (realmOK and safe(playerRealm)) or 'Unknown'
 return tostring(name)..'-'..tostring(realm)
end
function D:GetCharacters() return root().characters end
function D:GetRevision()
 local cache=root()
 return type(cache.revision)=='number' and cache.revision or 0
end
function D:GetCharacter(key)
 if secret(key) or type(key)~='string' then return nil end
 return root().characters[key]
end
function D:GetCurrent() return self:GetCharacter(self:GetKey()) end
function D:IsCapturePending() return captureQueued end
function D:GetBagSnapshot()
 local current=self:GetCurrent()
 if not current or type(current.bags)~='table' then return nil end
 return current.bags, captureQueued or not liveSnapshotAvailable or lastCaptureFailed
end
function D:IsRecentTrackingEnabled()
 local cfg=ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
 return type(cfg)~='table' or cfg.recentTrackingEnabled~=false
end
function D:SetRecentTrackingEnabled(enabled)
 if type(enabled)~='boolean' then return false,'Invalid tracking setting.' end
 if self:IsRecentTrackingEnabled()==enabled then return true end
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 if type(ArmoryPrototypeDB.inventoryUI)~='table' then ArmoryPrototypeDB.inventoryUI={} end
 ArmoryPrototypeDB.inventoryUI.recentTrackingEnabled=enabled
 rebaselineAfterBank=true
 pushHints={}
 return true
end
function D:Capture()
 queueToken=queueToken+1
 captureQueued=false
 if InCombatLockdown and InCombatLockdown() then return false,'combat' end
 local key=self:GetKey()
 local characters=root().characters
 local old=characters[key] or {}
 local trackingKeyValid=usableCharacterKey(key)
 if not C_Container then
  invalidateTracking(old)
  return false,'container-api-unavailable'
 end
 local snapshot={}
 for field,value in pairs(old) do snapshot[field]=value end
 snapshot.name=safe(UnitName('player'));snapshot.realm=safe(GetRealmName())
 snapshot.class=select(2,UnitClass('player'));snapshot.updated=time();snapshot.bags={};snapshot.equipped={}
 snapshot.professions={}
 if type(old.professions)=='table' then
  for field,value in pairs(old.professions) do snapshot.professions[field]=value end
 end
 snapshot.professions.enchanting=false;snapshot.professions.primary={};snapshot.professions.complete=nil
 if type(GetProfessions)=='function' and type(GetProfessionInfo)=='function' then
  local prof1,prof2=GetProfessions()
  local professionIndex=0
  for _,profIndex in ipairs({prof1,prof2}) do
   if type(profIndex)=='number' then
    local ok,name,icon,skillLevel,maxSkillLevel,numAbilities,spellOffset,skillLine,displayModifier,expansionName=pcall(GetProfessionInfo,profIndex)
    if ok and type(name)=='string' and not secret(name) then
     professionIndex=professionIndex+1
     snapshot.professions.primary[professionIndex]={name=safe(name),icon=safe(icon),
      skillLevel=safe(skillLevel),maxSkillLevel=safe(maxSkillLevel),
      skillLine=safe(skillLine),expansionName=safe(expansionName)}
     if name=='Enchanting' or name==PROFESSION_ENCHANTING then
      snapshot.professions.enchanting=true
     end
    end
   end
  end
  snapshot.professions.complete=professionIndex>0
 end
 if not snapshot.professions.complete
  and type(old.professions)=='table' and type(old.professions.primary)=='table' then
  snapshot.professions.primary=old.professions.primary
 end
 local owned,ownedOrder,totals={},{},{}
 local trackingComplete=true
 for bag=0,5 do
  local ok,n=pcall(C_Container.GetContainerNumSlots,bag)
  if not ok or secret(n) or type(n)~='number' or n<0 or n%1~=0 or n>100 then
   invalidateTracking(old)
   return false,'incomplete-bag-slot-count'
  end
  local slots={}
  for slot=1,n do
   local success,item=pcall(C_Container.GetContainerItemInfo,bag,slot)
   if not success or secret(item) then
    invalidateTracking(old)
    return false,'incomplete-bag-item-read'
   end
   if item~=nil then
    if type(item)~='table' then
     invalidateTracking(old)
     return false,'invalid-bag-item-record'
    end
    local fieldsOK,id,count,icon,name,link,quality,hasNoValue,containerBound=pcall(function()
     return item.itemID,item.stackCount,item.iconFileID,item.itemName,item.hyperlink,item.quality,item.hasNoValue,item.isBound
    end)
    if not fieldsOK then
     invalidateTracking(old)
     return false,'incomplete-bag-item-read'
    end
    id,count=safe(id),safe(count)
    if not isPositiveInteger(id) or not isPositiveInteger(count) then
     invalidateTracking(old)
     return false,'incomplete-item-quantity'
    end
    icon,name,link,quality,hasNoValue=safe(icon),safe(name),safe(link),safe(quality),safe(hasNoValue)
    if not link and type(C_Container.GetContainerItemLink)=='function' then
     local linkOK,containerLink=pcall(C_Container.GetContainerItemLink,bag,slot)
     if linkOK then link=safe(containerLink) end
    end
    local identity,guid=self:GetLiveItemIdentity(bag,slot,id,link)
    local bound,warbound=itemBinding(bag,slot,false)
    if bound==nil and not secret(containerBound) and type(containerBound)=='boolean' then bound=containerBound end
    local inEquipmentSet,equipmentSetNames=equipmentSetMembership(bag,slot)
    local canUpgrade=canUpgradeItem(bag,slot)
    local questItem=questItemStatus(bag,slot)
    local itemSignature=signature(id,link)
    slots[slot]={id=id,count=count,icon=icon,name=name,link=link,quality=quality,hasNoValue=hasNoValue,guid=guid,
     signature=itemSignature,identity=identity,bindStatus=bound and 'BOUND' or (warbound and 'WARBOUND' or nil),
     isBound=bound,warbound=warbound,inEquipmentSet=inEquipmentSet,equipmentSetNames=equipmentSetNames,
     canUpgrade=canUpgrade,questItem=questItem}
    if not itemSignature then
     trackingComplete=false
    else
     addTotal(totals,itemSignature,count)
     local captured={identity=identity,guid=guid,signature=itemSignature,count=count,link=link,id=id,
       bag=bag,slot=slot,icon=icon,order=bag*100+slot}
     owned[identity]=captured
     ownedOrder[#ownedOrder+1]=captured
    end
   end
  end
  snapshot.bags[bag]={size=n,slots=slots}
 end
 if type(GetInventoryItemID)~='function' or type(GetInventoryItemLink)~='function' then
  trackingComplete=false
 else
  for slot=1,19 do
   local ok,id=pcall(GetInventoryItemID,'player',slot)
   if not ok or secret(id) then trackingComplete=false;break end
   if id~=nil then
    local validID=safe(id)
    local linkOK,link=pcall(GetInventoryItemLink,'player',slot)
    if not isPositiveInteger(validID) or not linkOK or secret(link) or type(link)~='string' or link=='' then
     trackingComplete=false
    else
     local guid=itemGUID(nil,slot,true)
     local bound,warbound=itemBinding(nil,slot,true)
     local itemSignature=signature(validID,link)
     if not itemSignature then
      trackingComplete=false
     else
      local identity=guid and 'g:'..guid or fallbackIdentity(itemSignature,nil,slot,true)
      addTotal(totals,itemSignature,1)
      local captured={identity=identity,guid=guid,signature=itemSignature,count=1,link=link,id=validID,
       order=1000+slot,bindStatus=bound and 'BOUND' or (warbound and 'WARBOUND' or nil),
       warbound=warbound}
      local icon=equipmentVisual('icon',GetInventoryItemTexture,slot)
      local quality=equipmentVisual('quality',GetInventoryItemQuality,slot)
      snapshot.equipped[slot]={id=validID,link=link,icon=icon,quality=quality,guid=guid,
       identity=identity,signature=itemSignature,isBound=bound,warbound=warbound}
      owned[identity]=captured
      ownedOrder[#ownedOrder+1]=captured
     end
    end
   end
  end
 end
 if not trackingComplete then
  invalidateTracking(old)
  return false,'incomplete-inventory-scan'
 end
 if trackingKeyValid and not bankAccessOpen and self:IsRecentTrackingEnabled() then
  local updated=updateTracking(old,owned,ownedOrder,totals,pushHints,rebaselineAfterBank,snapshot.updated)
  if updated then
   pushHints={}
   rebaselineAfterBank=false
  else invalidateTracking(old) end
 elseif not self:IsRecentTrackingEnabled() then
  rebaselineAfterBank=true
  pushHints={}
 end
 snapshot.newItemTracking=old.newItemTracking
 if type(GetMoney)=='function' then
  local ok,m=pcall(GetMoney)
  if ok and type(m)=='number' and not secret(m) then snapshot.money=m end
 end
 characters[key]=snapshot
 local cache=root()
 cache.revision=(type(cache.revision)=='number' and cache.revision or 0)+1
 return true
end
local captureSnapshot=D.Capture
function D:Capture()
 local ok,reason=captureSnapshot(self)
 if ok then liveSnapshotAvailable=true end
 lastCaptureFailed=not ok
 if ns.EnhancedQoL and ns.EnhancedQoL.Refresh then ns.EnhancedQoL:Refresh() end
 return ok,reason
end
function D:GetItems(key)
 if secret(key) then return {} end
 local c=self:GetCharacter(key or self:GetKey());local items={}
 if not c or not c.bags then return items end
 for bag,entry in pairs(c.bags) do
  for slot,item in pairs(entry.slots or {}) do
   local itemSignature=safe(item.signature)
   if type(itemSignature)~='string' then itemSignature=signature(safe(item.id),safe(item.link)) end
   local guid=not secret(item.guid) and item.guid or nil
   local identity=not secret(item.identity) and item.identity or nil
   if not identity and itemSignature then
    identity=guid and 'g:'..guid or fallbackIdentity(itemSignature,bag,slot,false)
   end
   items[#items+1]={bag=bag,slot=slot,id=item.id,count=item.count,icon=item.icon,
    name=item.name,link=item.link,quality=item.quality,guid=guid,
    signature=itemSignature,identity=identity,
    bindStatus=item.bindStatus,isBound=safe(item.isBound),warbound=item.warbound,
    inEquipmentSet=safe(item.inEquipmentSet),equipmentSetNames=safe(item.equipmentSetNames),
    canUpgrade=safe(item.canUpgrade),questItem=safe(item.questItem),
    enchanting=c.professions and c.professions.enchanting==true,
    offline=key and key~=self:GetKey()}
  end
 end
 table.sort(items,function(a,b) if a.bag~=b.bag then return a.bag<b.bag end return a.slot<b.slot end)
 return items
end
function D:GetEquippedItems(key)
 if secret(key) then return {} end
 local character=self:GetCharacter(key or self:GetKey())
 local equipment=character and character.equipped
 if secret(equipment) or type(equipment)~='table' then return {} end
 local items={}
 for slot,item in pairs(equipment) do
  if isPositiveInteger(slot) and slot<=19 and not secret(item) and type(item)=='table'
   and isPositiveInteger(safe(item.id)) then
   local facts=ns.ItemClassification and ns.ItemClassification:GetItemFacts(item)
   items[#items+1]={id=item.id,link=safe(item.link),icon=safe(item.icon),
    quality=safe(item.quality) or (facts and safe(facts.quality)),
    name=facts and safe(facts.itemName),count=1,equipped=true,equipmentSlot=slot,
    guid=safe(item.guid),identity=safe(item.identity),
    signature=safe(item.signature),isBound=safe(item.isBound),warbound=safe(item.warbound),
    offline=key and key~=self:GetKey()}
  end
 end
 table.sort(items,function(a,b) return a.equipmentSlot<b.equipmentSlot end)
 return items
end
function D:GetNewItems(key,maxAge)
 if secret(key) then return {} end
 key=key or self:GetKey()
 if not usableCharacterKey(key) or key~=self:GetKey() then return {} end
 local character=self:GetCharacter(key)
 local tracking=character and character.newItemTracking
 if secret(tracking) or type(tracking)~='table' then return {} end
 local ok,pendingOrder=pcall(function() return tracking.pendingOrder end)
 if not ok or secret(pendingOrder) or type(pendingOrder)~='table' then return {} end
 local items=self:GetItems(key)
 local byGUID={}
 for _,item in ipairs(items) do
  if not secret(item.guid) and type(item.guid)=='string' then byGUID[item.guid]=item end
 end
 local result,seenIdentity,assignedCounts={},{},{}
 local now=type(maxAge)=='number' and maxAge>0 and type(time)=='function' and time() or nil
 local nextExpiry
 local function addPendingItem(item,quantity)
  if not item or secret(item.identity) or type(item.identity)~='string' then return 0 end
  local itemCount=safe(item.count)
  if not isPositiveInteger(itemCount) then return 0 end
  local assigned=assignedCounts[item.identity] or 0
  local available=math.max(0,itemCount-assigned)
  if available==0 then return 0 end
  local added=math.min(quantity,available)
  if added<=0 then return 0 end
  if not seenIdentity[item.identity] then
   result[#result+1]=item
   seenIdentity[item.identity]=true
  end
  assignedCounts[item.identity]=assigned+added
  return added
 end
 local function assignBySignature(itemSignature,quantity)
  if type(itemSignature)~='string' or not isPositiveInteger(quantity) then return end
  local remaining=quantity
  for _,item in ipairs(items) do
   if remaining>0 and safe(item.signature)==itemSignature then
    remaining=remaining-addPendingItem(item,remaining)
   end
  end
 end
 for _,entry in ipairs(pendingOrder) do
  if not secret(entry) and type(entry)=='table' then
   local entryOK,guid,itemSignature,entryCount,acquiredAt=pcall(function()
    return entry.guid,entry.signature,entry.count,entry.acquiredAt
   end)
   local countWasSecret=secret(entryCount)
   guid,itemSignature,entryCount=safe(guid),safe(itemSignature),safe(entryCount)
   acquiredAt=safe(acquiredAt)
   local expiry=now and type(acquiredAt)=='number' and acquiredAt+maxAge or nil
   local recent=not now or (expiry and acquiredAt<=now and now<expiry)
   if recent and expiry and (not nextExpiry or expiry<nextExpiry) then nextExpiry=expiry end
   if entryOK and recent and not countWasSecret and type(itemSignature)=='string' then
    local item=type(guid)=='string' and byGUID[guid] or nil
    local quantity
    if entryCount==nil then
     local itemCount=item and safe(item.count)
     quantity=isPositiveInteger(itemCount) and itemCount or 1
    elseif isPositiveInteger(entryCount) then
     quantity=entryCount
    end
    if quantity then
     local assigned=item and addPendingItem(item,quantity) or 0
     if assigned<quantity then assignBySignature(itemSignature,quantity-assigned) end
    end
   end
  end
 end
 return result,nextExpiry
end
function D:AcknowledgeNewItems(key)
 if secret(key) then return false end
 key=key or self:GetKey()
 if not usableCharacterKey(key) or key~=self:GetKey() then return false end
 local character=self:GetCharacter(key)
 local tracking=character and character.newItemTracking
 if secret(tracking) or type(tracking)~='table' then return false end
 local ok,pendingOrder=pcall(function() return tracking.pendingOrder end)
 if not ok or secret(pendingOrder) or type(pendingOrder)~='table' then return false end
 tracking.pendingOrder={}
 return true
end
function D:SearchAll(term)
 term=string.lower(term or '');local results={}
 local categories=ns.InventoryCategories
 local matches=categories and categories.CompileSearch and categories:CompileSearch(term)
  or function(item) return term=='' or string.find(string.lower(item.name or ''),term,1,true)~=nil end
 for key in pairs(self:GetCharacters()) do
  for _,item in ipairs(self:GetItems(key)) do
   if matches(item) then
    results[#results+1]={character=key,item=item}
   end
  end
 end
 return results
end
local event=CreateFrame('Frame')
for _,e in ipairs({'PLAYER_ENTERING_WORLD','BAG_UPDATE_DELAYED','PLAYER_REGEN_ENABLED',
 'PLAYER_EQUIPMENT_CHANGED','EQUIPMENT_SETS_CHANGED','QUEST_LOG_UPDATE','ITEM_PUSH','BANKFRAME_OPENED','BANKFRAME_CLOSED'}) do
 event:RegisterEvent(e)
end
local function queue(delay)
 queueToken=queueToken+1
 local token=queueToken
 captureQueued=true
 if ns.EnhancedQoL and ns.EnhancedQoL.Refresh then ns.EnhancedQoL:Refresh() end
 if not C_Timer or type(C_Timer.After)~='function' then
  print('Armory: Inventory scan timer unavailable; attempting an immediate scan.')
  D:Capture()
  return
 end
 C_Timer.After(delay or .5,function()
  if token~=queueToken then return end
  captureQueued=false
  D:Capture()
 end)
end
event:SetScript('OnEvent',function(_,eventName,...)
 if eventName=='PLAYER_ENTERING_WORLD' then
  local isInitialLogin,isReloadingUI=...
  if isInitialLogin==true or isReloadingUI==true then
   rebaselineAfterBank=true
   pushHints={}
  end
 elseif eventName=='BANKFRAME_OPENED' then
  bankAccessOpen=true
  -- Bag deltas cannot separate withdrawals from acquisitions during a bank session.
  rebaselineAfterBank=true
  pushHints={}
 elseif eventName=='BANKFRAME_CLOSED' then
  bankAccessOpen=false
  rebaselineAfterBank=true
  pushHints={}
 elseif eventName=='ITEM_PUSH' then
  local bagSlot,iconFileID=...
  if not secret(bagSlot) and type(bagSlot)=='number' and bagSlot%1==0
    and not secret(iconFileID) and type(iconFileID)=='number' then
   pushHints[#pushHints+1]={bag=bagSlot,icon=iconFileID}
  end
 end
 queue(eventName=='BANKFRAME_CLOSED' and .8 or .5)
end)
