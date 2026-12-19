local ns, combat, drivers, calls, cleanupFails, registerFails, createFails = {}, false, {}, 0, false, false, false
local unsupported, lastCreated = false, nil
local errors = {}
local restricted = setmetatable({}, {__tostring = function() error('secret serialized') end})
issecretvalue = function(value) return rawequal(value, restricted) end
geterrorhandler = function() return function(message) errors[#errors + 1] = message end end
InCombatLockdown = function() return combat and 1 or nil end
CreateFrame = function(kind, _, _, template)
 assert(kind == 'Button' and template)
 if createFails then error('creation failed') end
 local frame = {attributes = {}, mutations = 0, failures = {}}
 function frame:IsProtected() return not unsupported end
 function frame:SetAttribute(key, value)
  self.mutations = self.mutations + 1
  self.attributes[key] = value
  if self.failures[self.mutations] then error(self.failures[self.mutations]) end
 end
 function frame:Click() error('automatic click') end
 lastCreated = frame
 return frame
end
CastSpellByID = function() error('automatic cast') end
RegisterStateDriver = function(button, state)
 calls = calls + 1; drivers[button] = state
 if registerFails then error('registration failed') end
end
UnregisterStateDriver = function(button, state)
 if cleanupFails then error('driver cleanup failed') end
 assert(drivers[button] == state); drivers[button] = nil
end
for _, file in ipairs({'Engine', 'ServiceRegistry', 'Dependencies', 'Combat', 'SecureActions'}) do
 assert(loadfile('Core/Shared4/' .. file .. '.lua'))('ArmoryPrototype', ns)
end
for _, file in ipairs({'Gameplay/Cooldowns', 'MythicPlus/DungeonRegistry', 'MythicPlus/TeleportService'}) do
 assert(loadfile('Services/' .. file .. '.lua'))('ArmoryPrototype', ns)
end
local S = ns.Shared4
local secure = assert(S:GetService('SecureActions'))
local owner, other = {}, {}
local spec = {actionType = 'action', template = 'SecureActionButtonTemplate,SecureHandlerStateTemplate',
 operations = {initialize = true, driver = true}}
createFails = true
for _ = 1, 128 do assert(not secure:CreateSecureButton(owner, {}, spec)) end
createFails = false
assert(not secure:CreateSecureButton(0 / 0, {}, spec))
local fake = {IsProtected = function() return true end, SetAttribute = function() error('unsafe frame') end}
assert(not secure:RegisterSecureButton(owner, fake, spec))
assert(not secure:InitializeButton(owner, fake, 'action', 1))
unsupported = true
assert(not secure:CreateSecureButton(owner, {}, spec))
unsupported = false
assert(not secure:RegisterSecureButton(owner, lastCreated, spec))
assert(not secure:CreateSecureButton(owner, {}, {actionType = 'action', template = 'UnsafeTemplate',
 operations = {initialize = true}}))
local button = assert(secure:CreateSecureButton(owner, {}, spec))
local firstFailure = assert(secure:CreateSecureButton(owner, {}, spec))
assert(secure:RegisterSecureButton(owner, firstFailure, spec))
firstFailure.failures[1] = restricted
assert(not secure:InitializeButton(owner, firstFailure, 'action', 2))
assert(secure:GetSecureButtonStatus(firstFailure).failed and not secure:GetSecureButtonStatus(firstFailure).restored)
assert(errors[#errors]:find('<restricted>', 1, true))
assert(secure:InitializeButton(owner, firstFailure, 'action', 2))
firstFailure.failures[firstFailure.mutations + 2] = 'cleanup failed'
assert(not secure:ReleaseSecureButton(owner, firstFailure))
assert(secure:GetSecureButtonStatus(firstFailure).failed and secure:GetSecureButtonStatus(firstFailure).registered)
assert(secure:ReleaseSecureButton(owner, firstFailure))
assert(not secure:RegisterSecureButton(other, button, spec))
assert(secure:RegisterSecureButton(owner, button, spec))
assert(secure:GetSecureButtonStatus(button).state == 'REGISTERED')
assert(not secure:RegisterSecureButton(owner, button, spec))
assert(not secure:InitializeButton(other, button, 'action', 1))
assert(not secure:InitializeButton(owner, button, 'spell', 1))
assert(secure:InitializeButton(owner, button, 'action', 13))
assert(button.attributes.action == 13 and button.attributes.type == 'action')
assert(secure:GetSecureButtonStatus(button).configured)
button.failures[button.mutations + 1] = 'first mutation failed'
assert(not secure:InitializeButton(owner, button, 'action', 14))
local status = secure:GetSecureButtonStatus(button)
assert(status.failed and not status.configured and status.restored and status.error)
assert(button.attributes.action == 13 and button.attributes.type == 'action')
button.failures[button.mutations + 2] = 'second mutation failed'
assert(not secure:InitializeButton(owner, button, 'action', 15))
status = secure:GetSecureButtonStatus(button)
assert(status.failed and status.restored and not status.configured)
assert(button.attributes.action == 13 and button.attributes.type == 'action')
button.failures[button.mutations + 2] = 'second mutation failed'
button.failures[button.mutations + 3] = 'rollback failed'
assert(not secure:InitializeButton(owner, button, 'action', 16))
status = secure:GetSecureButtonStatus(button)
assert(status.failed and not status.restored and not status.configured)
combat = true
local before = button.mutations
assert(not secure:InitializeButton(owner, button, 'action', 17) and button.mutations == before)
combat = false
assert(secure:InitializeButton(owner, button, 'action', 17))
assert(secure:GetSecureButtonStatus(button).configured and button.attributes.action == 17)
registerFails = true
assert(not secure:RegisterDriver(owner, button, 'page', '[combat] 2; 1'))
assert(secure:GetSecureButtonStatus(button).driverUncertain
 and secure:GetSecureButtonStatus(button).failed and not secure:GetSecureButtonStatus(button).configured)
before = button.mutations
assert(not secure:InitializeButton(owner, button, 'action', 18) and button.mutations == before)
assert(not secure:RegisterDriver(owner, button, 'page', '[combat] 2; 1'))
registerFails = false
assert(secure:UnregisterDriver(owner, button, 'page'))
assert(not secure:GetSecureButtonStatus(button).driverUncertain and secure:GetSecureButtonStatus(button).configured)
assert(secure:RegisterDriver(owner, button, 'page', '[combat] 2; 1'))
assert(not secure:RegisterDriver(owner, button, 'page', '[combat] 2; 1') and calls == 2)
assert(not secure:UnregisterDriver(other, button, 'page'))
combat = true
assert(not secure:InitializeButton(owner, button, 'action', 14))
assert(not secure:UnregisterDriver(owner, button, 'page'))
assert(not secure:ReleaseSecureButton(owner, button))
assert(not S:StopService('SecureActions') and drivers[button] == 'page')
combat = false
cleanupFails = true
assert(not secure:ReleaseSecureButton(owner, button))
assert(secure:GetSecureButtonStatus(button).registered and secure:GetSecureButtonStatus(button).driverUncertain
 and drivers[button] == 'page')
cleanupFails = false
assert(secure:ReleaseSecureButton(owner, button) and not drivers[button])
assert(button.attributes.type == nil and not secure:GetSecureButtonStatus(button).registered)
assert(S:StopService('SecureActions'))
secure = assert(S:GetService('SecureActions'))

local spellSpec = {actionType = 'spell', template = 'SecureActionButtonTemplate', operations = {initialize = true}}
local spellButton = assert(secure:CreateSecureButton(owner, {}, spellSpec))
assert(secure:RegisterSecureButton(owner, spellButton, spellSpec))
assert(not secure:InitializeSpellButton(owner, spellButton, 0))
assert(not secure:RegisterDriver(owner, spellButton, 'page', '1'))
local registry = assert(S:GetService('MythicPlus.DungeonRegistry'))
assert(registry:Register(7, {name = 'Dungeon', teleportSpell = 44}))
local teleport = assert(S:GetService('MythicPlus.Teleport'))
local function known() return true, {status = 'LIVE', source = 'mock'} end
assert(not teleport:ConfigureButton(fake, 7, known, owner))
assert(not teleport:ConfigureButton(spellButton, 7, known, other))
assert(not teleport:ConfigureButton(spellButton, 7, function() return true, {status = 'CACHED', source = 'mock'} end, owner))
spellButton.failures[spellButton.mutations + 2] = 'teleport configuration failed'
assert(not teleport:ConfigureButton(spellButton, 7, known, owner))
assert(secure:GetSecureButtonStatus(spellButton).failed and not secure:GetSecureButtonStatus(spellButton).configured)
assert(teleport:ConfigureButton(spellButton, 7, known, owner))
assert(spellButton.attributes.type == 'spell' and spellButton.attributes.spell == 44)
assert(S:Shutdown())
print('Shared4 secure action eligibility tests passed.')
