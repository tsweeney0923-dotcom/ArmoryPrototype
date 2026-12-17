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

local function runRepairCase(mode, moneyFunction, repairFunction, guildFunction, withdrawFunction, bankMoneyFunction, canRepair)
  local messages = {}
  print = function(message) messages[#messages + 1] = message end
  InCombatLockdown = function() return false end
  CanMerchantRepair = function() return true end
  GetRepairAllCost = function() return 500, canRepair ~= false end
  GetMoney = moneyFunction
  CanGuildBankRepair = guildFunction
  GetGuildBankWithdrawMoney = withdrawFunction
  GetGuildBankMoney = bankMoneyFunction
  RepairAllItems = repairFunction
  local namespace, eventFrames = loadModule('Core/EnhancedQoL.lua', {})
  namespace.EnhancedQoL:SetRepairMode(mode)
  eventFrames[1].OnEvent(eventFrames[1], 'MERCHANT_SHOW')
  return messages
end

local repairs = {}
local missingMoneyMessages = runRepairCase('personal', nil,
  function(useGuild) repairs[#repairs + 1] = useGuild end)
assert(#repairs == 0 and #missingMoneyMessages == 1,
  'personal repair must be skipped and reported when money cannot be checked')

local messages = runRepairCase('personal', function() error('money API failure') end,
  function(useGuild) repairs[#repairs + 1] = useGuild end)
assert(#repairs == 0 and #messages == 1, 'failed money lookup must not authorize repair')

runRepairCase('personal', function() return 499 end,
  function(useGuild) repairs[#repairs + 1] = useGuild end)
assert(#repairs == 0, 'insufficient funds must not authorize repair')

local unavailableRepairMessages = runRepairCase('personal', function() return 500 end,
  function(...) repairs[#repairs + 1] = ... end, nil, nil, nil, false)
assert(#repairs == 0 and #unavailableRepairMessages == 0,
  'repair must be skipped when GetRepairAllCost reports no repair available')

runRepairCase('personal', function() return 500 end,
  function(...)
    repairs[#repairs + 1] = select('#', ...) == 0 and 'personal' or select(1, ...)
  end)
assert(#repairs == 1 and repairs[1] == 'personal', 'personal repair should match the Blizzard UI call')

local insufficientGuildMessages = runRepairCase('guild', nil,
  function(...) repairs[#repairs + 1] = select(1, ...) end,
  function() return true end, function() return 600 end, function() return 400 end)
assert(#repairs == 1 and #insufficientGuildMessages == 1,
  'guild repair must not use player funds to cover a guild shortfall')

local guildMessages = runRepairCase('guild', nil,
  function(useGuild) repairs[#repairs + 1] = useGuild end,
  function() return true end, function() return 600 end, function() return 1000 end)
assert(#repairs == 2 and repairs[2] == true and #guildMessages == 0,
  'sufficient guild funds should request guild repair')

runRepairCase('guild', nil,
  function(useGuild) repairs[#repairs + 1] = useGuild end,
  function() return true end, function() return -1 end, function() return 500 end)
assert(#repairs == 3 and repairs[3] == true, 'unlimited withdrawal uses available guild balance')

messages = runRepairCase('personal', function() return 500 end,
  function() error('repair API failure') end)
assert(#messages == 1 and messages[1]:find('personal repair failed', 1, true),
  'repair failures should be surfaced')

print = originalPrint
print('Enhanced QoL tests passed')
