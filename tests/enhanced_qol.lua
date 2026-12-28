local originalPrint = print
local frames = {}
local function makeFrame()
  local frame = {}
  function frame:RegisterEvent() end
  function frame:SetScript(name, callback) self[name] = callback end
  function frame:SetSize() end
  function frame:SetPoint() end
  function frame:SetFrameStrata() end
  function frame:SetBackdrop() end
  function frame:SetBackdropColor() end
  function frame:Hide() end
  function frame:SetShown(value) self.shown = value end
  function frame:CreateFontString()
    local font = {
      SetPoint = function() end,
      SetFont = function() end,
      SetTextColor = function() end,
      SetText = function(self, value) self.value = value end,
    }
    self.font = font
    return font
  end
  frames[#frames + 1] = frame
  return frame
end

local function loadModule(path, namespace, savedDB)
  frames = {}
  CreateFrame = makeFrame
  UIParent = {}
  C_Timer = nil
  ArmoryPrototypeDB = savedDB or {}
  local chunk = assert(loadfile(path))
  chunk('ArmoryPrototype', namespace)
  return namespace, frames
end

local savedSpells = {789}
local savedPlus = {combatHUD = true, lowSpace = 10, trackedSpells = savedSpells, newItemHighlight = false, retained = 'keep'}
local savedMerchant = {sellGrey = true, repairMode = 'guild', retained = 'also keep'}
local plus, plusFrames = loadModule('Core/EnhancedQoLPlus.lua', {}, {
  enhancedQoLPlus = savedPlus,
  enhancedQoL = savedMerchant,
})
local options = plus.EnhancedQoLPlus:GetOptions()
assert(options.combatHUD == true and options.lowSpace == 10 and options.recentLoot == true)
assert(options.trackedSpells == savedSpells and options.newItemHighlight == false)
assert(options.historyLimit == 30 and options.retained == 'keep')
assert(ArmoryPrototypeDB.enhancedQoLPlus == savedPlus and ArmoryPrototypeDB.enhancedQoL == savedMerchant)
assert(plus.EnhancedQoLPlus:SetOption('lowSpace', 15))
assert(savedPlus.lowSpace == 15 and savedMerchant.sellGrey == true)
assert(not plus.EnhancedQoLPlus:SetOption('lowSpace', -1))
assert(not plus.EnhancedQoLPlus:SetOption('lowSpace', 1.5))
assert(not plus.EnhancedQoLPlus:SetOption('interruptSpellID', 100000000))
assert(not plus.EnhancedQoLPlus:SetOption('historyLimit', 0))
assert(not plus.EnhancedQoLPlus:SetOption('historyLimit', 101))
assert(not plus.EnhancedQoLPlus:SetOption('hudX', math.huge))
assert(not plus.EnhancedQoLPlus:SetOption('layoutPreset', 'Unknown'))
assert(plus.EnhancedQoLPlus:SetOption('layoutPreset', 'Dungeon'))
assert(not plus.EnhancedQoLPlus:SetOption('trackedSpells', {}))
assert(plus.EnhancedQoLPlus:SetIDs('trackedSpells', '123,123 456'))
assert(#plus.EnhancedQoLPlus:GetOptions().trackedSpells == 2)

local lootEvent = plusFrames[1].OnEvent
issecretvalue = function(value) return value == 'secret' end
for i = 1, 35 do lootEvent(plusFrames[1], 'CHAT_MSG_LOOT', 'loot ' .. i) end
lootEvent(plusFrames[1], 'CHAT_MSG_LOOT', nil)
lootEvent(plusFrames[1], 'CHAT_MSG_LOOT', {})
lootEvent(plusFrames[1], 'CHAT_MSG_LOOT', 'secret')
local history = plus.EnhancedQoLPlus:GetRecentLoot()
assert(#history == 30 and history[1] == 'loot 35')
history[1] = 'changed'
table.remove(history)
local nextHistory = plus.EnhancedQoLPlus:GetRecentLoot()
assert(#nextHistory == 30 and nextHistory[1] == 'loot 35')

local function runRepairCase(overrides)
  local messages, calls = {}, {}
  print = function(message) messages[#messages + 1] = message end
  InCombatLockdown = function() return false end
  CanMerchantRepair = function() return true end
  GetRepairAllCost = function() return 500, true end
  GetMoney = function() return 500 end
  CanGuildBankRepair = function() return true end
  GetGuildBankWithdrawMoney = function() return 500 end
  GetGuildBankMoney = function() return 500 end
  RepairAllItems = function(...)
    local count = select('#', ...)
    local guild
    if count > 0 then guild = select(1, ...) end
    calls[#calls + 1] = {count = count, guild = guild}
    if overrides.repairError then error('repair API failure') end
  end
  if overrides.setup then overrides.setup() end
  local namespace, eventFrames = loadModule('Core/EnhancedQoL.lua', {})
  namespace.EnhancedQoL:SetRepairMode(overrides.mode or 'personal')
  eventFrames[1].OnEvent(eventFrames[1], 'MERCHANT_SHOW')
  return calls, messages
end

local calls, messages = runRepairCase({})
assert(#calls == 1 and calls[1].count == 0, 'personal repair must use no arguments')

local blockedCases = {
  {'false permission', function() GetRepairAllCost = function() return 500, false end end},
  {'nil permission', function() GetRepairAllCost = function() return 500, nil end end},
  {'nil cost', function() GetRepairAllCost = function() return nil, true end end},
  {'zero cost', function() GetRepairAllCost = function() return 0, true end end},
  {'NaN cost', function() GetRepairAllCost = function() return 0/0, true end end},
  {'merchant unavailable', function() CanMerchantRepair = function() return false end end},
  {'merchant API missing', function() CanMerchantRepair = nil end},
  {'missing personal funds', function() GetMoney = nil end, true},
  {'failed personal funds', function() GetMoney = function() error('money API failure') end end, true},
  {'insufficient personal funds', function() GetMoney = function() return 499 end end},
  {'combat', function() InCombatLockdown = function() return true end end},
}
for _, case in ipairs(blockedCases) do
  calls, messages = runRepairCase({setup = case[2]})
  assert(#calls == 0, case[1] .. ' must not authorize repair')
  if case[3] then
    assert(table.concat(messages, '\n'):find('personal', 1, true), case[1] .. ' must be reported')
  end
end

local guildBlockedCases = {
  {'guild permission unavailable', function() CanGuildBankRepair = function() return false end end},
  {'guild permission API missing', function() CanGuildBankRepair = nil end},
  {'insufficient withdrawal allowance', function() GetGuildBankWithdrawMoney = function() return 499 end end},
  {'insufficient bank balance', function() GetGuildBankMoney = function() return 499 end end},
  {'missing withdrawal information', function() GetGuildBankWithdrawMoney = nil end},
  {'invalid bank balance', function() GetGuildBankMoney = function() return nil end end},
  {'failed guild balance lookup', function() GetGuildBankMoney = function() error('bank failure') end end},
}
for _, case in ipairs(guildBlockedCases) do
  calls = runRepairCase({mode = 'guild', setup = case[2]})
  assert(#calls == 0, case[1] .. ' must not spend guild or personal funds')
end

calls = runRepairCase({mode = 'guild'})
assert(#calls == 1 and calls[1].count == 1 and calls[1].guild == true,
  'guild repair must make exactly one call with true')
calls = runRepairCase({mode = 'guild', setup = function()
  GetGuildBankWithdrawMoney = function() return -1 end
end})
assert(#calls == 1 and calls[1].count == 1 and calls[1].guild == true,
  'unlimited withdrawal must use the available guild balance')

for _, mode in ipairs({'personal', 'guild'}) do
  calls, messages = runRepairCase({mode = mode, repairError = true})
  assert(#calls == 1 and table.concat(messages, '\n'):find(mode .. ' repair failed', 1, true),
    mode .. ' repair errors must be reported without retry')
end

print = originalPrint

local function merchantCase(preference)
  local state = {visible = true, combat = false, sales = 0, repairs = 0, pending = {}, messages = {}}
  local historical = {protected = {['id:123'] = true}, reservations = {['123'] = 7},
    manual = {['id:123'] = 'KEEP'}, unknown = {retained = true}}
  local savedDB = {enhancedQoL = {sellGrey = preference, repairMode = 'personal', retained = 'keep'},
    triage = historical, profiles = {Archive = {triage = historical}}}
  print = function(message) state.messages[#state.messages + 1] = message end
  InCombatLockdown = function() return state.combat end
  MerchantFrame = {IsShown = function() return state.visible end}
  CanMerchantRepair = function() return true end
  GetRepairAllCost = function() return 500, true end
  GetMoney = function() return 500 end
  RepairAllItems = function() state.repairs = state.repairs + 1 end
  C_Container = {
    GetContainerNumSlots = function() return 1 end,
    GetContainerItemInfo = function()
      return {itemID=123, stackCount=1, quality=0, isLocked=false, hasNoValue=false}
    end,
    GetContainerItemLink = function() return 'item:123' end,
    UseContainerItem = function() state.sales = state.sales + 1 end,
  }
  local namespace = {InventoryData={GetBagSnapshot=function()
    local bags={}
    for bag=0,5 do bags[bag]={size=bag==0 and 1 or 0,slots={}} end
    return bags,false
  end},JunkManager={
    GetPreferences=function() return {} end,
    EvaluateSlot=function(_,bag,slot) return {bag=bag,slot=slot} end,
    Revalidate=function(_,candidate) return candidate end,
  }}
  namespace, eventFrames = loadModule('Core/EnhancedQoL.lua', namespace, savedDB)
  C_Timer = {After = function(seconds, callback)
    assert(seconds == 0, 'selling must wait only until the next timer update')
    state.pending[#state.pending + 1] = callback
  end}
  state.q = namespace.EnhancedQoL
  state.fire = function(event) eventFrames[1].OnEvent(eventFrames[1], event) end
  state.flush = function()
    local pending = state.pending
    state.pending = {}
    for _, callback in ipairs(pending) do callback() end
  end
  state.assertHistory = function()
    assert(savedDB.triage == historical and savedDB.profiles.Archive.triage == historical
      and historical.protected['id:123'] and historical.reservations['123'] == 7
      and historical.manual['id:123'] == 'KEEP' and historical.unknown.retained
      and savedDB.enhancedQoL.retained == 'keep',
      'native automation must not rewrite historical or unknown SavedVariables')
  end
  return state
end

local merchant = merchantCase(true)
merchant.fire('MERCHANT_SHOW')
merchant.fire('MERCHANT_SHOW')
assert(#merchant.pending == 1 and merchant.sales == 0,
  'ON must schedule exactly one deferred native request per merchant session')
merchant.flush()
assert(merchant.sales == 6, 'ON must sell only verified items once per merchant session')
merchant.fire('MERCHANT_SHOW')
assert(#merchant.pending == 0, 'a completed session must not queue another sale')
merchant.flush()
assert(merchant.sales == 6, 'repeated merchant events must not repeat verified sales')
merchant.assertHistory()
merchant.fire('MERCHANT_CLOSED')
merchant.fire('MERCHANT_SHOW')
merchant.flush()
assert(merchant.sales == 12, 'reopening must create a fresh merchant session')

for _, preference in ipairs({false, 'true', 1, 'secret'}) do
  merchant = merchantCase(preference)
  merchant.fire('MERCHANT_SHOW')
  assert(#merchant.pending == 0, 'OFF/invalid preferences must not queue any selling work')
  merchant.flush()
  assert(merchant.sales == 0 and #merchant.pending == 0 and merchant.repairs == 1,
    'only explicit true may schedule selling; Auto Repair remains independent')
  merchant.assertHistory()
end
merchant = merchantCase(nil)
assert(merchant.q:GetMerchantPreferences().sellGrey == false, 'missing preference defaults OFF')
merchant.fire('MERCHANT_SHOW')
assert(#merchant.pending == 0 and merchant.sales == 0 and merchant.repairs == 1)

merchant = merchantCase(true)
merchant.fire('MERCHANT_SHOW')
merchant.fire('MERCHANT_CLOSED')
merchant.flush()
assert(merchant.sales == 0, 'closing must invalidate pending execution')
merchant = merchantCase(true)
merchant.fire('MERCHANT_SHOW')
local stale = merchant.pending[1]
merchant.fire('MERCHANT_CLOSED')
merchant.fire('MERCHANT_SHOW')
stale()
assert(merchant.sales == 0, 'an old callback must not act in a reopened merchant session')
merchant.pending[2]()
assert(merchant.sales == 6)

for _, case in ipairs({
  {function(state) state.visible = false end},
  {function(state) state.visible = 'secret' end, 'merchant visibility unavailable'},
  {function(state) state.visible = nil end, 'merchant visibility unavailable'},
  {function(state) state.combat = true end},
  {function() MerchantFrame = nil end, 'merchant state unavailable'},
  {function() InCombatLockdown = nil end, 'combat state unavailable'},
  {function() C_Container = nil end, 'bag APIs unavailable'},
  {function() C_Container.UseContainerItem = nil end, 'bag APIs unavailable'},
}) do
  merchant = merchantCase(true)
  merchant.fire('MERCHANT_SHOW')
  case[1](merchant)
  merchant.flush()
  assert(merchant.sales == 0, 'invalid runtime state/API must prevent selling')
  assert(merchant.repairs == 1, 'queued selling failure must not prevent Auto Repair')
  if case[2] then
    assert(#merchant.messages == 1 and merchant.messages[1]:find(case[2], 1, true),
      'unavailable APIs/state must be reported explicitly')
  end
end
merchant = merchantCase(true)
merchant.combat = true
merchant.fire('MERCHANT_SHOW')
merchant.flush()
merchant.combat = false
merchant.fire('PLAYER_REGEN_ENABLED')
assert(merchant.sales == 0 and merchant.repairs == 0 and #merchant.pending == 0,
  'combat must block both actions and must not trigger a later unsolicited sale')
merchant = merchantCase(true)
C_Timer = nil
merchant.fire('MERCHANT_SHOW')
assert(merchant.sales == 0 and merchant.repairs == 1 and #merchant.messages == 1,
  'missing timer must be reported without blocking repair')

merchant = merchantCase(true)
merchant.fire('MERCHANT_SHOW')
merchant.q:SetSellGrey(false)
merchant.flush()
assert(merchant.sales == 0, 'execution must re-read the effective preference')
merchant = merchantCase(true)
merchant.fire('MERCHANT_SHOW')
ArmoryPrototypeDB.enhancedQoL = {sellGrey = false, repairMode = 'off'}
merchant.flush()
assert(merchant.sales == 0, 'a replacement preference store must not use a captured old value')

local sellingSourceFile = assert(io.open('Core/EnhancedQoL.lua', 'r'))
local sellingSource = sellingSourceFile:read('*a')
sellingSourceFile:close()
local sellingFunction = assert(sellingSource:match('local function scheduleJunkSale%(%)(.-)local function autoRepair'))
assert(sellingFunction:find('ns.JunkManager', 1, true)
  and sellingFunction:find('Revalidate', 1, true)
  and sellingFunction:find('C_Container.UseContainerItem', 1, true)
  and not sellingFunction:find('SellAllJunkItems', 1, true),
  'automatic selling must revalidate through the independent junk manager')
print = originalPrint
C_MerchantFrame, MerchantFrame, C_Container = nil, nil, nil

local ns = {GetSetting = function() return false end}
frames = {}
CreateFrame = makeFrame
ArmoryPrototypeDB = {}
assert(loadfile('Modules/Bags/InventoryData.lua'))('ArmoryPrototype', ns)
ns.InventoryData.GetKey = function() return 'Current-Realm' end
ns.InventoryData.GetItems = function() return {} end

ItemLocation = {CreateFromBagAndSlot = function(_, bag, slot) return {bag = bag, slot = slot} end}
local slots = {
  {itemID = 123, stackCount = 2, quality = 0, isLocked = true, hasNoValue = false, hyperlink = 'item:123'},
  {itemID = 124, stackCount = 3, quality = 0, isLocked = false, hasNoValue = false, hyperlink = 'item:124'},
  {itemID = 125, stackCount = 1, quality = 0, isLocked = false, hasNoValue = false, hyperlink = 'item:125'},
  {itemID = 126, stackCount = 1, quality = 0, isLocked = false, hasNoValue = false, hyperlink = 'item:126'},
  {itemID = 127, stackCount = 1, quality = 1, isLocked = false, hasNoValue = false, hyperlink = 'item:127'},
}
ns.InventoryData.GetBagSnapshot = function()
  local bags={}
  for bag=0,5 do bags[bag]={size=bag==0 and 6 or 0,slots={}} end
  for index,item in pairs(slots) do
    bags[0].slots[index]={id=item.itemID,count=item.stackCount,quality=item.quality,
      hasNoValue=item.hasNoValue,link=item.hyperlink}
  end
  return bags,false
end
local prices = {[123] = 1728, [124] = 500, [125] = 0, [127] = 3456}
local requests = {}
GetItemInfo = nil
Enum = {ItemQuality = {Poor = 0}}
GetCoinText, GetCoinTextureString = nil, nil
C_CurrencyInfo = {
  GetCoinText = function(amount)
    return ('%dg %ds %dc'):format(math.floor(amount / 10000), math.floor(amount / 100) % 100, amount % 100)
  end,
}
C_Item = {
  GetItemGUID = function(location) return 'slot-' .. location.bag .. '-' .. location.slot end,
  GetItemInfo = function(info)
    assert(type(info) == 'string', 'HUD must look up prices by the live item hyperlink')
    local id = tonumber(info:match('item:(%d+)'))
    if prices[id] == nil then return nil end
    return 'Item', nil, id == 127 and 1 or 0, nil, nil, 'Miscellaneous', nil, nil, nil, 987654, prices[id]
  end,
  RequestLoadItemDataByID = function(id) requests[id] = (requests[id] or 0) + 1 end,
}
C_Container = {
  GetContainerNumSlots = function(bag) return bag == 0 and 6 or 0 end,
  GetContainerItemInfo = function(bag, slot) return bag == 0 and slots[slot] or nil end,
}
InCombatLockdown = function() return false end
ns.JunkManager = {
  IsProtected = function(_,id)
    if id==123 then return true end
    if id==126 then return nil,'protection unavailable' end
    return false
  end
}
local qol, qolFrames = loadModule('Core/EnhancedQoL.lua', ns, ArmoryPrototypeDB)
local sold = 0
C_Container.UseContainerItem = function() sold = sold + 1 end
qol.EnhancedQoL:SetSellGrey(true)
qolFrames[1].OnEvent(qolFrames[1], 'MERCHANT_SHOW')
assert(sold == 0 and ArmoryPrototypeDB.enhancedQoL.sellGrey == true,
  'unavailable scheduling must not fall back to manual selling or erase the preference')
qolFrames[1].OnEvent(qolFrames[1], 'MERCHANT_CLOSED')
local scheduled = {}
C_Timer = {After = function(_, callback) scheduled[#scheduled + 1] = callback end}
qolFrames[1].OnEvent(qolFrames[1], 'PLAYER_LOGIN')
local status = qolFrames[2].font
assert(status.value:find('Junk: 5+ | Vendor value: 0g 49s 56c (incomplete)', 1, true),
  'status must mark unresolved eligibility and exclude valueless items')
local sharedSummary=qol.EnhancedQoL:GetBagSummary()
assert(sharedSummary.junkValue==4956 and sharedSummary.unknown,
  'shared inventory summary must include protected items and report missing prices')
assert(sharedSummary.junkStacks==2 and sharedSummary.junkCount==5
  and status.value:find('Junk stacks: 2+',1,true),
  'stack count and item quantity must be reported separately')
assert(sharedSummary.protectedStacks==1 and sharedSummary.protectedCount==2
  and sharedSummary.unresolvedStacks==1
  and status.value:find('Protected: 1 stacks / 2 items',1,true)
  and status.value:find('Unresolved: 1 stacks',1,true),
  'protected and unresolved stacks must be distinguished')
assert(qol.EnhancedQoL:FormatCoinValue(sharedSummary.junkValue)=='0g 49s 56c')
assert(requests[126] == 1, 'missing vendor metadata must be requested')
prices[126] = 125
qolFrames[1].OnEvent(qolFrames[1], 'ITEM_DATA_LOAD_RESULT', 126, true)
assert(#scheduled == 1, 'loaded vendor data must schedule a status refresh')
scheduled[1]()
assert(status.value:find('Junk: 6 | Vendor value: 0g 50s 81c', 1, true)
  and not status.value:find('0g 50s 81c (incomplete)', 1, true),
  'metadata refresh must add the newly loaded price')
assert(qol.EnhancedQoL:GetBagSummary().junkValue==5081
  and not qol.EnhancedQoL:GetBagSummary().unknown, 'shared summary must update when metadata loads')
assert(qol.EnhancedQoL:GetBagSummary().protectionIncomplete
  and qol.EnhancedQoL:GetBagSummary().unresolvedStacks==1,
  'unknown protection must remain explicitly unresolved after pricing succeeds')
local validSummary = qol.EnhancedQoL:GetBagSummary()
local getSnapshot = ns.InventoryData.GetBagSnapshot
ns.InventoryData.GetBagSnapshot = function() return nil end
qolFrames[1].OnEvent(qolFrames[1], 'BAG_UPDATE_DELAYED')
assert(qol.EnhancedQoL:GetBagSummary() == validSummary,
  'a failed scan must preserve the previous inventory summary')
assert(validSummary.stale, 'consumers must be able to identify a stale summary')
assert(status.value:find('Inventory summary is stale', 1, true),
  'the retained summary must be identified as stale')
ns.InventoryData.GetBagSnapshot = getSnapshot
qolFrames[1].OnEvent(qolFrames[1], 'BAG_UPDATE_DELAYED')
assert(not qol.EnhancedQoL:GetBagSummary().stale)
assert(not status.value:find('Inventory summary is stale', 1, true),
  'a successful scan must clear the stale indication')
slots[1].stackCount = 1
qolFrames[1].OnEvent(qolFrames[1], 'BAG_UPDATE_DELAYED')
assert(status.value:find('Junk: 5 | Vendor value: 0g 33s 53c', 1, true),
  'bag updates must recalculate stack counts and copper totals')
prices[123] = 12000
qolFrames[1].OnEvent(qolFrames[1], 'BAG_UPDATE_DELAYED')
assert(status.value:find('Junk: 5 | Vendor value: 1g 36s 25c', 1, true),
  'copper totals must carry correctly across silver and gold')

slots[1].quality, slots[2].quality, slots[3].quality, slots[5].quality = 1, 1, 1, 1
prices[126] = nil
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: unknown | Vendor value: unknown (incomplete)', 1, true),
  'an unavailable price must not appear as zero')
prices[126] = 0
qolFrames[1].OnEvent(qolFrames[1], 'GET_ITEM_INFO_RECEIVED', 126, true)
assert(#scheduled == 2, 'GET_ITEM_INFO_RECEIVED must schedule a status refresh')
scheduled[2]()
assert(status.value == '' and qol.EnhancedQoL:GetBagSummary().junkCount==0
  and not qol.EnhancedQoL:GetBagSummary().unknown,
  'a known zero price must be excluded and distinguishable from unavailable metadata')
ns.GetSetting=function(key) return key=='qolInventoryCapacity' end
qol.EnhancedQoL:Refresh()
assert(status.value:find('Bags: 5/6 (1 free)',1,true)
  and status.value:find('Junk: 0 | Vendor value: 0g 0s 0c (estimate) | Junk stacks: 0',1,true),
  'enabled inventory status must display zero junk and capacity')
ns.GetSetting=function() return false end
slots[4].hasNoValue = true
qol.EnhancedQoL:Refresh()
assert(status.value == '', 'items marked as having no vendor value must be excluded')
slots[4].hasNoValue = false
slots[4].quality = nil
prices[126] = nil
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: unknown | Vendor value: unknown (incomplete)', 1, true),
  'an item with missing quality must not be silently treated as non-junk')
prices[126] = 125
qolFrames[1].OnEvent(qolFrames[1], 'ITEM_DATA_LOAD_RESULT', 126, true)
assert(#scheduled == 3)
scheduled[3]()
assert(status.value:find('Junk: 1 | Vendor value: 0g 1s 25c',1,true),
  'loaded item quality must update the status without changing the saved snapshot')
local getItemInfo = C_Item.GetItemInfo
C_Item.GetItemInfo = function(link)
  if link == 'item:126' then return 'Item', nil, nil, nil, nil, nil, nil, nil, nil, nil, 125 end
  return getItemInfo(link)
end
qol.ItemValue = { GetVendorPrice = function(_, item) return prices[item.id] end }
local priorRequests = requests[126] or 0
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: unknown', 1, true) and requests[126] == priorRequests + 1,
  'missing quality must request item data even when a cached vendor value exists')
C_Item.GetItemInfo = getItemInfo
qolFrames[1].OnEvent(qolFrames[1], 'ITEM_DATA_LOAD_RESULT', 126, true)
assert(#scheduled == 4)
scheduled[4]()
assert(status.value:find('Junk: 1 | Vendor value: 0g 1s 25c', 1, true))
qol.ItemValue = nil
slots[4].quality = 0

ns.InventoryData.GetItems = function() error('HUD must not read cached inventory') end
prices[126] = 125
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: 1 | Vendor value: 0g 1s 25c', 1, true),
  'another character cached item must not replace the live item')

slots[4].stackCount = 22
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: 22 | Vendor value: 0g 27s 50c', 1, true),
  'Retail namespaced formatting must display the actual value for a 22-item stack')
slots[4].stackCount = 1

slots[4].hyperlink = nil
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: unknown | Vendor value: unknown (incomplete)', 1, true),
  'an unavailable live item hyperlink must not produce a zero price')
slots[4].hyperlink = 'item:126'
qolFrames[1].OnEvent(qolFrames[1], 'BAG_UPDATE_DELAYED')

C_Item.GetItemGUID = function() return nil end
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: 1 | Vendor value: 0g 1s 25c', 1, true),
  'vendor value must not require item identity or cached data')

InCombatLockdown = function() return true end
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: 1 | Vendor value: 0g 1s 25c', 1, true),
  'combat must not suppress a read-only vendor value')

C_CurrencyInfo.GetCoinText = nil
C_CurrencyInfo.GetCoinTextureString = function(amount) return 'coin-texture:' .. amount end
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: 1 | Vendor value: coin-texture:125', 1, true),
  'the HUD must support the Retail texture formatter')
C_CurrencyInfo = nil
GetCoinText = function(amount) return 'legacy:' .. amount end
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: 1 | Vendor value: legacy:125', 1, true),
  'the HUD must preserve the existing global formatter fallback')

print('Enhanced QoL tests passed')
