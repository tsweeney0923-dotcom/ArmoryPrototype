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
  if case[3] then assert(#messages == 1, case[1] .. ' must be reported') end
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
  assert(#calls == 1 and #messages == 1 and messages[1]:find(mode .. ' repair failed', 1, true),
    mode .. ' repair errors must be reported without retry')
end

print = originalPrint

local ns = {GetSetting = function() return false end}
frames = {}
CreateFrame = makeFrame
ArmoryPrototypeDB = {}
assert(loadfile('Modules/Bags/InventoryData.lua'))('ArmoryPrototype', ns)
assert(loadfile('Modules/Bags/Triage.lua'))('ArmoryPrototype', ns)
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
local protectedIdentity = ns.InventoryData:GetLiveItemIdentity(0, 2, 124, 'item:124')
ns.Triage:SetProtected({identity = protectedIdentity}, true)
ns.Triage.CanAutoVendor = function() error('HUD must not query auto-vendor eligibility') end
local qol, qolFrames = loadModule('Core/EnhancedQoL.lua', ns, ArmoryPrototypeDB)
local scheduled = {}
C_Timer = {After = function(_, callback) scheduled[#scheduled + 1] = callback end}
qolFrames[1].OnEvent(qolFrames[1], 'PLAYER_LOGIN')
local status = qolFrames[2].font
assert(status.value:find('Junk: 7 | Vendor value: 0g 49s 56c (incomplete)', 1, true),
  'status must include protected junk, multiply stacks, and exclude non-junk items')
local sharedSummary=qol.EnhancedQoL:GetBagSummary()
assert(sharedSummary.junkValue==4956 and sharedSummary.unknown,
  'shared inventory summary must include protected items and report missing prices')
assert(qol.EnhancedQoL:FormatCoinValue(sharedSummary.junkValue)=='0g 49s 56c')
assert(requests[126] == 1, 'missing vendor metadata must be requested')
prices[126] = 125
qolFrames[1].OnEvent(qolFrames[1], 'ITEM_DATA_LOAD_RESULT', 126, true)
assert(#scheduled == 1, 'loaded vendor data must schedule a status refresh')
scheduled[1]()
assert(status.value:find('Junk: 7 | Vendor value: 0g 50s 81c', 1, true)
  and not status.value:find('incomplete', 1, true),
  'metadata refresh must add the newly loaded price')
assert(qol.EnhancedQoL:GetBagSummary().junkValue==5081
  and not qol.EnhancedQoL:GetBagSummary().unknown, 'shared summary must update when metadata loads')
slots[1].stackCount = 1
qolFrames[1].OnEvent(qolFrames[1], 'BAG_UPDATE_DELAYED')
assert(status.value:find('Junk: 6 | Vendor value: 0g 33s 53c', 1, true),
  'bag updates must recalculate stack counts and copper totals')
prices[123] = 12000
qolFrames[1].OnEvent(qolFrames[1], 'BAG_UPDATE_DELAYED')
assert(status.value:find('Junk: 6 | Vendor value: 1g 36s 25c', 1, true),
  'copper totals must carry correctly across silver and gold')

slots[1].quality, slots[2].quality, slots[3].quality, slots[5].quality = 1, 1, 1, 1
prices[126] = nil
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: 1 | Vendor value: unknown (incomplete)', 1, true),
  'an unavailable price must not appear as zero')
prices[126] = 0
qolFrames[1].OnEvent(qolFrames[1], 'GET_ITEM_INFO_RECEIVED', 126, true)
assert(#scheduled == 2, 'GET_ITEM_INFO_RECEIVED must schedule a status refresh')
scheduled[2]()
assert(status.value:find('Junk: 1 | Vendor value: 0g 0s 0c', 1, true)
  and not status.value:find('incomplete', 1, true),
  'a known zero price must remain distinguishable from unavailable metadata')
slots[4].hasNoValue = true
qol.EnhancedQoL:Refresh()
assert(status.value == '', 'items marked as having no vendor value must be excluded')
slots[4].hasNoValue = false
slots[4].quality = nil
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: unknown | Vendor value: unknown (incomplete)', 1, true),
  'an item with missing quality must not be silently treated as non-junk')
slots[4].quality = 0

local cached = {id = 126, count = 1, quality = 0, bag = 0, slot = 4,
  link = 'item:126', identity = 'g:slot-0-4', offline = true}
local cachedValue, cachedIncomplete = ns.Triage:GetSellableJunkValue({cached})
assert(cachedValue == 0 and cachedIncomplete, 'cached items must not enter the live sellable estimate')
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
assert(status.value:find('Junk: 1 | Vendor value: unknown (incomplete)', 1, true),
  'an unavailable live item hyperlink must not produce a zero price')
slots[4].hyperlink = 'item:126'
qolFrames[1].OnEvent(qolFrames[1], 'BAG_UPDATE_DELAYED')

ns.Triage:SetProtected({identity = 'g:slot-0-4'}, true)
assert(status.value:find('Junk: 1 | Vendor value: 0g 1s 25c', 1, true),
  'protecting an item must not remove its monetary value')
ns.Triage:SetProtected({identity = 'g:slot-0-4'}, false)
C_Item.GetItemGUID = function() return nil end
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: 1 | Vendor value: 0g 1s 25c', 1, true),
  'vendor value must not require item identity or cached data')

InCombatLockdown = function() return true end
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: 1 | Vendor value: 0g 1s 25c', 1, true),
  'combat must not suppress a read-only vendor value')

ns.Triage = nil
C_CurrencyInfo.GetCoinText = nil
C_CurrencyInfo.GetCoinTextureString = function(amount) return 'coin-texture:' .. amount end
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: 1 | Vendor value: coin-texture:125', 1, true),
  'the HUD must work without Triage and support the Retail texture formatter')
C_CurrencyInfo = nil
GetCoinText = function(amount) return 'legacy:' .. amount end
qol.EnhancedQoL:Refresh()
assert(status.value:find('Junk: 1 | Vendor value: legacy:125', 1, true),
  'the HUD must preserve the existing global formatter fallback')

print('Enhanced QoL tests passed')
