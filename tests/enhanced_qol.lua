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

local function loadModule(path, namespace)
  frames = {}
  CreateFrame = makeFrame
  UIParent = {}
  C_Timer = nil
  ArmoryPrototypeDB = {}
  local chunk = assert(loadfile(path))
  chunk('ArmoryPrototype', namespace)
  return namespace, frames
end

local plus, plusFrames = loadModule('Core/EnhancedQoLPlus.lua', {})
local options = plus.EnhancedQoLPlus:GetOptions()
assert(options.combatHUD == false and options.recentLoot == true)
assert(plus.EnhancedQoLPlus:SetOption('lowSpace', 15))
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
for i = 1, 35 do lootEvent(plusFrames[1], 'CHAT_MSG_LOOT', 'loot ' .. i) end
local history = plus.EnhancedQoLPlus:GetRecentLoot()
assert(#history == 30 and history[1] == 'loot 35')
history[1] = 'changed'
table.remove(history)
local nextHistory = plus.EnhancedQoLPlus:GetRecentLoot()
assert(#nextHistory == 30 and nextHistory[1] == 'loot 35')

local function runRepairCase(mode, moneyFunction, repairFunction, guildFunction)
  local messages = {}
  print = function(message) messages[#messages + 1] = message end
  InCombatLockdown = function() return false end
  CanMerchantRepair = function() return true end
  GetRepairAllCost = function() return 500, true end
  GetMoney = moneyFunction
  CanGuildBankRepair = guildFunction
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

runRepairCase('personal', function() return 500 end,
  function(useGuild) repairs[#repairs + 1] = useGuild end)
assert(#repairs == 1 and repairs[1] == false, 'personal repair should use personal funds')

runRepairCase('guild', nil,
  function(useGuild) repairs[#repairs + 1] = useGuild end,
  function() return true end)
assert(#repairs == 2 and repairs[2] == true, 'guild repair should request guild funds')

messages = runRepairCase('personal', function() return 500 end,
  function() error('repair API failure') end)
assert(#messages == 1 and messages[1]:find('personal repair failed', 1, true),
  'repair failures should be surfaced')

print = originalPrint
print('Enhanced QoL tests passed')
