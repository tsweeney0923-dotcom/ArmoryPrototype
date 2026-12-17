local namespace = {}
local callbacks = {}
local frames = {}
local slotCountReads = 0
local failCapture = false
local combat = false
local now = 100

ArmoryPrototypeDB = {}
C_Timer = {
 After = function(_, callback)
  callbacks[#callbacks + 1] = callback
 end
}
C_Container = {
 GetContainerNumSlots = function(bag)
  slotCountReads = slotCountReads + 1
  if failCapture then error('container unavailable') end
  return bag == 0 and 1 or 0
 end,
 GetContainerItemInfo = function(bag, slot)
  if bag == 0 and slot == 1 then
   return {
    itemID = 123,
    stackCount = 2,
    iconFileID = 456,
    itemName = 'Test item',
    hyperlink = 'item:123',
    quality = 2
   }
  end
 end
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

local chunk, err = loadfile('Modules/Bags/InventoryData.lua')
assert(chunk, err)
chunk('ArmoryPrototype', namespace)
local data = namespace.InventoryData
assert(data:IsCapturePending() == false)
assert(data:Capture())
assert(data:GetCharacter(data:GetKey()).bags[0].slots[1].count == 2)

local eventFrame = frames[1]
assert(eventFrame and eventFrame.OnEvent)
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
eventFrame.OnEvent(eventFrame, 'BAG_UPDATE_DELAYED')
queuedCapture = callbacks[#callbacks]
assert(data:IsCapturePending() == true)
local captured = data:Capture()
assert(captured == false)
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

local windowFile = assert(io.open('Modules/Bags/InventoryWindow.lua', 'r'))
local windowSource = windowFile:read('*a')
windowFile:close()
assert(windowSource:find(
 'local liveSnapshot=current and lastCaptureSucceeded and not capturePending', 1, true
))
assert(windowSource:find('local pool=liveSnapshot and liveSlots or cachedSlots', 1, true))
assert(windowSource:find('makeSlot(liveSnapshot,item)', 1, true))
assert(windowSource:find('STALE SNAPSHOT', 1, true))
assert(windowSource:find("events:RegisterEvent('ITEM_PUSH')", 1, true))

print('Inventory data capture tests passed.')
