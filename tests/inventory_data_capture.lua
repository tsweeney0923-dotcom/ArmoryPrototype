local namespace = {}
local callbacks = {}
local frames = {}
local slotCountReads = 0
local failCapture = false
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
assert(data:Capture())
local original = data:GetCharacter(data:GetKey())
assert(original and original.bags[0].slots[1].count == 2)

local eventFrame = frames[1]
assert(eventFrame and eventFrame.OnEvent)
local before = slotCountReads
eventFrame.OnEvent(eventFrame, 'BAG_UPDATE_DELAYED')
local queuedCapture = callbacks[#callbacks]
assert(queuedCapture)
assert(data:IsCapturePending())
assert(data:Capture())
assert(not data:IsCapturePending())
local afterDirectCapture = slotCountReads
assert(afterDirectCapture == before + 6)
queuedCapture()
assert(slotCountReads == afterDirectCapture, 'direct capture should cancel the pending duplicate')

failCapture = true
local captured = data:Capture()
assert(captured == false)
local retained = data:GetCharacter(data:GetKey())
assert(retained == original, 'failed capture must preserve the last valid snapshot')
assert(data:GetItems(data:GetKey())[1].count == 2)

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
