local ns = {}
issecretvalue = function(value) return value == 'secret' end
InCombatLockdown = function() return false end
BankFrame = {}
function BankFrame:IsShown() return true end

assert(loadfile('Modules/Bags/Bank/BankSnapshotSafety.lua'))('ArmoryPrototype', ns)
local Safety = ns.BankSnapshotSafety

local allowed = Safety:ValidateLiveTransaction({
  liveMode = true,
  liveTransactionsEnabled = true,
  containerID = 10,
  slot = 3,
  liveTab = 10,
  bankFrame = BankFrame,
  bankType = 1,
  verifyLiveBankState = function() return true end,
})
assert(allowed)

local ok = Safety:ValidateLiveTransaction({
  liveMode = false,
  liveTransactionsEnabled = true,
  containerID = 10,
  slot = 3,
  liveTab = 10,
})
assert(not ok)

ok = Safety:ValidateLiveTransaction({
  liveMode = true,
  liveTransactionsEnabled = true,
  containerID = 11,
  slot = 3,
  liveTab = 10,
})
assert(not ok)

InCombatLockdown = function() return true end
ok = Safety:ValidateLiveTransaction({
  liveMode = true,
  liveTransactionsEnabled = true,
  containerID = 10,
  slot = 3,
  liveTab = 10,
})
assert(not ok)

InCombatLockdown = function() return false end
ok = Safety:ValidateLiveTransaction({
  liveMode = true,
  liveTransactionsEnabled = false,
  containerID = 10,
  slot = 3,
  liveTab = 10,
})
assert(not ok)

ok = Safety:ValidateLiveTransaction({
  liveMode = true,
  liveTransactionsEnabled = true,
  containerID = 10,
  slot = 3,
  liveTab = 10,
  verifyLiveBankState = function() return false end,
})
assert(not ok)
print('Bank snapshot safety tests passed.')
