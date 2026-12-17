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
  function frame:SetShown() end
  function frame:CreateFontString()
    return {
      SetPoint = function() end,
      SetFont = function() end,
      SetTextColor = function() end,
      SetText = function() end,
    }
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
print('Enhanced QoL tests passed')
