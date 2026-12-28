local namespace = {}
local callbacks = {}
local frames = {}
local slotCountReads = 0
local failCapture = false
local combat = false
local now = 100
local stackCount = 2
local itemBag = 0
local splitBag, splitCount
local missingLink = false
local inEquipmentSet = true
local equipmentSetNames = 'Tank, Damage'
local upgradeEligible = true
local isQuestItem = true

local historical = {notes={example='keep'}, professionCache={itemIndex={old=true}}, unknown={keep=true}}
ArmoryPrototypeDB = {}
local recipeScans = 0
C_TradeSkillUI = {
 GetAllRecipeIDs=function() recipeScans=recipeScans+1;return {} end,
 GetRecipeInfo=function() end,
}
C_Timer = {
 After = function(_, callback)
  callbacks[#callbacks + 1] = callback
 end
}
ItemLocation={CreateFromBagAndSlot=function(_,bag,slot) return {bag=bag,slot=slot} end}
C_ItemUpgrade={CanUpgradeItem=function() return upgradeEligible end}
C_Container = {
 GetContainerNumSlots = function(bag)
  slotCountReads = slotCountReads + 1
  if failCapture then error('container unavailable') end
  return (bag == 0 or bag == 1) and 1 or 0
 end,
 GetContainerItemInfo = function(bag, slot)
  if slot == 1 and (bag == itemBag or bag == splitBag) then
   return {
    itemID = 123,
    stackCount = bag == splitBag and splitCount or stackCount,
    iconFileID = 456,
    itemName = 'Test item',
    hyperlink = not missingLink and 'item:123' or nil,
    quality = 2,
    isBound = false
   }
  end
 end,
 GetContainerItemEquipmentSetInfo = function() return inEquipmentSet,equipmentSetNames end,
 GetContainerItemQuestInfo = function() return {isQuestItem=isQuestItem,isActive=false} end
}
UnitFullName = function() return 'Tester', 'Realm' end
UnitName = function() return 'Tester' end
GetRealmName = function() return 'Realm' end
UnitClass = function() return 'Warrior', 'WARRIOR' end
GetInventoryItemID = function() return nil end
GetInventoryItemLink = function() return nil end
GetMoney = function() return 0 end
InCombatLockdown = function() return combat end
time = function()
 now = now + 1
 return now
end
CreateFrame = function()
 local frame = {
  RegisterEvent = function() end,
  SetScript = function(self, scriptName, callback)
   self[scriptName] = callback
  end
 }
 frames[#frames + 1] = frame
 return frame
end

local identityChunk = assert(loadfile('Modules/Bags/Inventory/ItemIdentity.lua'))
identityChunk('ArmoryPrototype', namespace)
local chunk, err = loadfile('Modules/Bags/InventoryData.lua')
assert(chunk, err)
chunk('ArmoryPrototype', namespace)
local data = namespace.InventoryData
assert(data:IsCapturePending() == false)
local statusRefreshes = 0
namespace.EnhancedQoL = {Refresh = function() statusRefreshes = statusRefreshes + 1 end}
assert(data:Capture())
assert(ArmoryPrototypeDB.triage == nil, 'captures must not create retired saved data')
assert(recipeScans == 0, 'retired recipe scanning must not run')
ArmoryPrototypeDB.triage = historical
assert(statusRefreshes == 1, 'a successful live capture must refresh the junk status')
assert(data:GetCharacter(data:GetKey()).bags[0].slots[1].count == 2)
assert(data:GetItems(data:GetKey())[1].inEquipmentSet==true,
 'equipment-set membership must be included in the live snapshot')
assert(data:GetItems(data:GetKey())[1].equipmentSetNames=='Tank, Damage',
 'the API-provided equipment-set label must be included in the snapshot')
assert(data:GetItems(data:GetKey())[1].isBound==false,
 'the container binding state must be preserved when location APIs are unavailable')
assert(data:GetItems(data:GetKey())[1].canUpgrade==true,
 'verified upgrade eligibility must be included in the live snapshot')
assert(data:GetItems(data:GetKey())[1].questItem==true,
 'quest item status must be included in the live snapshot')
local firstSnapshot = data:GetCharacter(data:GetKey())
local recipes = {{recipeID=7}}
firstSnapshot.professions.knownRecipes = recipes
firstSnapshot.professions.unknown = 'keep'
firstSnapshot.unknown = 'keep'

local eventFrame = frames[1]
assert(eventFrame and eventFrame.OnEvent)
inEquipmentSet=false
upgradeEligible=false
isQuestItem=false
eventFrame.OnEvent(eventFrame, 'EQUIPMENT_SETS_CHANGED')
callbacks[#callbacks]()
assert(data:GetItems(data:GetKey())[1].inEquipmentSet==false,
 'equipment-set changes must update the inventory snapshot')
assert(data:GetItems(data:GetKey())[1].equipmentSetNames==nil,
 'stale names must not be retained when an item leaves its sets')
assert(data:GetItems(data:GetKey())[1].canUpgrade==false)
assert(data:GetItems(data:GetKey())[1].questItem==false)
inEquipmentSet=true
equipmentSetNames=nil
eventFrame.OnEvent(eventFrame, 'EQUIPMENT_SETS_CHANGED')
callbacks[#callbacks]()
assert(data:GetItems(data:GetKey())[1].inEquipmentSet==true
 and data:GetItems(data:GetKey())[1].equipmentSetNames==nil,
 'missing set names must not invalidate verified membership')
inEquipmentSet=false
eventFrame.OnEvent(eventFrame, 'BAG_UPDATE_DELAYED')
local firstQueuedCapture = callbacks[#callbacks]
assert(data:IsCapturePending() == true)
eventFrame.OnEvent(eventFrame, 'BAG_UPDATE_DELAYED')
local secondQueuedCapture = callbacks[#callbacks]
assert(data:IsCapturePending() == true)
local before = slotCountReads
firstQueuedCapture()
assert(data:IsCapturePending() == true, 'superseded timer must not clear the latest pending scan')
assert(slotCountReads == before)
secondQueuedCapture()
assert(ArmoryPrototypeDB.triage == historical and historical.professionCache.itemIndex.old
 and historical.notes.example == 'keep' and historical.unknown.keep,
 'captures must leave historical data untouched')
local nextSnapshot = data:GetCharacter(data:GetKey())
assert(nextSnapshot.professions.knownRecipes == recipes and nextSnapshot.professions.unknown == 'keep'
 and nextSnapshot.unknown == 'keep', 'captures must preserve historical and unknown snapshot fields')
assert(data:IsCapturePending() == false)
assert(slotCountReads == before + 6, 'latest queued scan should run exactly once')

eventFrame.OnEvent(eventFrame, 'BAG_UPDATE_DELAYED')
local queuedCapture = callbacks[#callbacks]
assert(queuedCapture)
assert(data:IsCapturePending() == true)
before = slotCountReads
assert(data:Capture())
assert(data:IsCapturePending() == false)
local afterDirectCapture = slotCountReads
assert(afterDirectCapture == before + 6)
queuedCapture()
assert(slotCountReads == afterDirectCapture, 'direct capture should cancel the pending duplicate')

local original = data:GetCharacter(data:GetKey())
failCapture = true
local refreshBeforeFailure = statusRefreshes
eventFrame.OnEvent(eventFrame, 'BAG_UPDATE_DELAYED')
queuedCapture = callbacks[#callbacks]
assert(data:IsCapturePending() == true)
local _,pendingStale = data:GetBagSnapshot()
assert(pendingStale,'a queued capture must mark the shared snapshot stale')
local captured = data:Capture()
assert(captured == false)
assert(statusRefreshes == refreshBeforeFailure + 2, 'queue and failure must refresh the stale status')
local _,failedStale = data:GetBagSnapshot()
assert(failedStale,'a failed capture must keep the previous snapshot marked stale')
assert(data:IsCapturePending() == false)
afterDirectCapture = slotCountReads
queuedCapture()
assert(slotCountReads == afterDirectCapture, 'failed capture must cancel the pending scan')
local retained = data:GetCharacter(data:GetKey())
assert(retained == original, 'failed capture must preserve the last valid snapshot')
assert(data:GetItems(data:GetKey())[1].count == 2)

eventFrame.OnEvent(eventFrame, 'BAG_UPDATE_DELAYED')
queuedCapture = callbacks[#callbacks]
queuedCapture()
assert(data:IsCapturePending() == false, 'failed queued scan must clear pending state')
assert(data:GetCharacter(data:GetKey()) == original)

failCapture = false
eventFrame.OnEvent(eventFrame, 'BAG_UPDATE_DELAYED')
queuedCapture = callbacks[#callbacks]
combat = true
local ok, reason = data:Capture()
assert(ok == false and reason == 'combat')
assert(data:IsCapturePending() == false)
before = slotCountReads
combat = false
queuedCapture()
assert(slotCountReads == before, 'combat-blocked capture must cancel the pending scan')

stackCount = 10
eventFrame.OnEvent(eventFrame, 'PLAYER_ENTERING_WORLD', true, false)
callbacks[#callbacks]()
assert(#data:GetNewItems(data:GetKey()) == 0, 'login changes must establish a baseline')
stackCount = 11
eventFrame.OnEvent(eventFrame, 'BAG_UPDATE_DELAYED')
callbacks[#callbacks]()
local tracking = data:GetCharacter(data:GetKey()).newItemTracking
assert(#tracking.pendingOrder == 1, 'a live stack increase should be tracked')
stackCount = 12
eventFrame.OnEvent(eventFrame, 'PLAYER_ENTERING_WORLD', false, true)
callbacks[#callbacks]()
tracking = data:GetCharacter(data:GetKey()).newItemTracking
assert(#tracking.pendingOrder == 1, 'reload must preserve existing history without inventing acquisitions')
stackCount = 13
eventFrame.OnEvent(eventFrame, 'PLAYER_ENTERING_WORLD', false, false)
callbacks[#callbacks]()
tracking = data:GetCharacter(data:GetKey()).newItemTracking
assert(#tracking.pendingOrder == 2, 'ordinary zone changes must not suppress live acquisitions')
itemBag = 1
eventFrame.OnEvent(eventFrame, 'BAG_UPDATE_DELAYED')
callbacks[#callbacks]()
tracking = data:GetCharacter(data:GetKey()).newItemTracking
assert(#tracking.pendingOrder == 2, 'moving a stack between bags must not create loot')
stackCount = 9
eventFrame.OnEvent(eventFrame, 'BAG_UPDATE_DELAYED')
callbacks[#callbacks]()
tracking = data:GetCharacter(data:GetKey()).newItemTracking
assert(#tracking.pendingOrder == 2, 'decreasing a stack must not create loot')

splitBag, splitCount, stackCount = 0, 3, 6
assert(data:Capture())
tracking = data:GetCharacter(data:GetKey()).newItemTracking
assert(#tracking.pendingOrder == 2, 'splitting a stack must not create loot')
splitBag, splitCount, stackCount = nil, nil, 9
assert(data:Capture())
assert(#data:GetCharacter(data:GetKey()).newItemTracking.pendingOrder == 2,
 'merging stacks must not create loot')

tracking.pendingOrder[1].acquiredAt = nil
now = 10000
assert(#data:GetNewItems(data:GetKey(), 60) == 0, 'old or untimed history must not get timed indicators')
assert(#data:GetNewItems(data:GetKey()) == 1, 'expiration must not delete existing history')
stackCount = 10
assert(data:Capture())
tracking = data:GetCharacter(data:GetKey()).newItemTracking
local acquiredAt = tracking.pendingOrder[#tracking.pendingOrder].acquiredAt
assert(type(acquiredAt) == 'number', 'new acquisitions must have a timestamp')
local recent, expiry = data:GetNewItems(data:GetKey(), 60)
assert(#recent == 1 and expiry == acquiredAt + 60, 'new items must be visible until expiry')
now = expiry
assert(#data:GetNewItems(data:GetKey(), 60) == 0, 'indicators must expire at the configured duration')
assert(#data:GetNewItems(data:GetKey()) == 1, 'expiry must not erase the New Items category history')
assert(data:SetRecentTrackingEnabled(false))
local beforeDisabled = #tracking.pendingOrder
stackCount = 11
assert(data:Capture())
assert(#data:GetCharacter(data:GetKey()).newItemTracking.pendingOrder == beforeDisabled,
 'disabled tracking must not record new acquisitions')
assert(data:SetRecentTrackingEnabled(true))
stackCount = 12
assert(data:Capture())
tracking = data:GetCharacter(data:GetKey()).newItemTracking
assert(#tracking.pendingOrder == beforeDisabled, 'reenabling tracking must rebaseline')
stackCount = 13
assert(data:Capture())
assert(#data:GetCharacter(data:GetKey()).newItemTracking.pendingOrder == beforeDisabled + 1,
 'tracking must resume after rebaseline')
local countBeforeMissing = #data:GetCharacter(data:GetKey()).newItemTracking.pendingOrder
missingLink, stackCount = true, 14
assert(not data:Capture(), 'an incomplete item link must not update tracking')
missingLink = false
assert(data:Capture())
assert(#data:GetCharacter(data:GetKey()).newItemTracking.pendingOrder == countBeforeMissing,
 'recovering missing metadata must rebaseline rather than invent acquisitions')

GetInventoryItemID=function(_,slot) if slot==1 then return 987 end end
GetInventoryItemLink=function(_,slot) if slot==1 then return 'item:987' end end
GetInventoryItemTexture=function(_,slot) if slot==1 then return 765 end end
GetInventoryItemQuality=function(_,slot) if slot==1 then return 3 end end
assert(data:Capture())
local equipped=data:GetEquippedItems(data:GetKey())
assert(#equipped==1 and equipped[1].equipped and equipped[1].equipmentSlot==1
 and equipped[1].id==987 and equipped[1].link=='item:987' and equipped[1].icon==765
 and equipped[1].quality==3 and equipped[1].bag==nil and equipped[1].slot==nil,
 'equipped gear must be recorded separately from live bag slots')
assert(#data:GetItems(data:GetKey())==1,'equipped gear must not enter the bag snapshot')
ArmoryPrototypeDB.inventoryCache.characters['Other-Realm']={
 bags={},equipped={[1]={id=987,link='item:987',icon=765,quality=3}}
}
local cachedEquipment=data:GetEquippedItems('Other-Realm')
assert(#cachedEquipment==1 and cachedEquipment[1].offline and cachedEquipment[1].equipmentSlot==1,
 'other characters must expose read-only cached equipment')
GetInventoryItemLink=function() return nil end
assert(not data:Capture() and data:GetEquippedItems(data:GetKey())[1].id==987,
 'unverified equipment links must not replace the previous snapshot')
GetInventoryItemLink=function(_,slot) if slot==1 then return 'item:987' end end
failCapture=true
assert(not data:Capture())
assert(data:GetEquippedItems(data:GetKey())[1].id==987,
 'a failed capture must retain the previous equipped snapshot')
failCapture=false
GetInventoryItemID=function() return nil end
assert(data:Capture() and #data:GetEquippedItems(data:GetKey())==0,
 'removing equipment must clear the captured slot')

print('Inventory data capture tests passed.')
