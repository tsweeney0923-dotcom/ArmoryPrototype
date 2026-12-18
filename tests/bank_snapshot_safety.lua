local ns = {}
issecretvalue = function(value) return value == 'secret' end
InCombatLockdown = function() return false end
BankFrame = {}
function BankFrame:IsShown() return true end

assert(loadfile('Modules/Bags/Bank/BankSnapshotSafety.lua'))('ArmoryPrototype', ns)
local Safety = ns.BankSnapshotSafety

local allowed = Safety:ValidateLiveTransaction({
  liveMode = true,
  containerID = 10,
  liveTab = 10,
  bankFrame = BankFrame,
  bankType = 1,
  verifyLiveBankState = function() return true end,
})
assert(allowed)

local ok = Safety:ValidateLiveTransaction({
  liveMode = false,
  containerID = 10,
  liveTab = 10,
})
assert(not ok)

ok = Safety:ValidateLiveTransaction({
  liveMode = true,
  containerID = 11,
  liveTab = 10,
})
assert(not ok)

InCombatLockdown = function() return true end
ok = Safety:ValidateLiveTransaction({
  liveMode = true,
  containerID = 10,
  liveTab = 10,
})
assert(not ok)
print('Bank snapshot safety tests passed.')
