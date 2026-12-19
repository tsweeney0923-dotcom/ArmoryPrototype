local ns, frames, timers, errors = {}, {}, {}, {}
geterrorhandler = function() return function(message) errors[#errors + 1] = message end end
local combat = false
InCombatLockdown = function() return combat and 1 or nil end
CreateFrame = function(_, _, _, template)
 local frame = {events = {}, scripts = {}}
 function frame:RegisterEvent(event) self.events[event] = true end
 function frame:UnregisterEvent(event) self.events[event] = nil end
 function frame:SetScript(name, callback) self.scripts[name] = callback end
 if template then
  frame.attributes = {}
  function frame:IsProtected() return true end
  function frame:SetAttribute(key, value) self.attributes[key] = value end
 end
 frames[#frames + 1] = frame
 return frame
end
C_Timer = {}
local function newTimer(_, callback)
 local timer = {callback = callback, cancelled = false}
 function timer:Cancel() self.cancelled = true end
 timers[#timers + 1] = timer
 return timer
end
C_Timer.NewTimer, C_Timer.NewTicker = newTimer, newTimer
hooksecurefunc = function(target, method, callback)
 local original = target[method]
 target[method] = function(...)
  local result = original(...)
  callback(...)
  return result
 end
end
local function load(path)
 assert(loadfile(path))('ArmoryPrototype', ns)
end
for _, name in ipairs({'Engine', 'ServiceRegistry', 'Dependencies', 'FeatureRegistry',
 'ModuleLifecycle', 'Callbacks', 'Events', 'Hooks', 'Scheduler', 'Async', 'Combat',
 'SecureActions', 'UIOwnership', 'Profiles', 'Settings', 'Defaults', 'Migrations',
 'Cache', 'Invalidation', 'DataProviders', 'State', 'Serialization', 'Layout', 'Themes', 'Media',
 'Components', 'Plugins', 'Compatibility', 'FeatureFlags', 'Diagnostics', 'Performance', 'Context',
 'CharacterData', 'UI/Widgets', 'UI/Buttons', 'UI/Panels', 'UI/Scrolling', 'UI/Pooling',
 'UI/Tooltips', 'UI/Layouts', 'UI/Tabs', 'UI/Animations', 'UI/Components'}) do
 load('Core/Shared4/' .. name .. '.lua')
end
for _, name in ipairs({'Gameplay/Items', 'Gameplay/Inventory', 'Gameplay/Equipment',
 'Gameplay/Spells', 'Gameplay/Cooldowns', 'Gameplay/Mounts', 'Gameplay/Toys',
 'Gameplay/Currencies', 'Gameplay/Professions', 'Gameplay/Collections',
 'Gameplay/ActionMapping', 'Gameplay/Keybindings', 'MythicPlus/MythicPlusData',
 'MythicPlus/DungeonRegistry', 'MythicPlus/KeystoneService', 'MythicPlus/GroupFinderService',
 'MythicPlus/TeleportService', 'MythicPlus/NotificationService'}) do
 load('Services/' .. name .. '.lua')
end
local S = ns.Shared4
assert(#frames == 0 and #timers == 0, 'registered services must be dormant')
assert(S.API_VERSION == 4 and S:HasService('Events', 1) and not S:HasService('Events', 2))
assert(not S:RegisterService('Events', 1, function() return {} end))
assert(not S:RegisterService('bad name', 1, function() return {} end))
local started, stopped = {}, {}
assert(S:RegisterService('TestDependency', 1, function()
 started[#started + 1] = 'dependency'
 return {Stop = function() stopped[#stopped + 1] = 'dependency' end}
end))
assert(S:RegisterService('TestConsumer', 1, function(_, deps)
 assert(deps.TestDependency)
 started[#started + 1] = 'consumer'
 return {Stop = function() stopped[#stopped + 1] = 'consumer' end}
end, {'TestDependency'}))
local instance = assert(S:GetService('TestConsumer', 1))
assert(S:GetService('TestConsumer') == instance and table.concat(started, ',') == 'dependency,consumer')
assert(not S:StopService('TestDependency'))
assert(S:StopService('TestConsumer') and S:StopService('TestDependency'))
assert(table.concat(stopped, ',') == 'consumer,dependency')
assert(S:RegisterService('CycleA', 1, function() return {} end, {'CycleB'}))
assert(S:RegisterService('CycleB', 1, function() return {} end, {'CycleA'}))
local cycle, why = S:GetService('CycleA')
assert(not cycle and why:find('circular'))
assert(S:RegisterService('Broken', 1, function() error('factory failure') end, {'TestDependency'}))
assert(not S:GetService('Broken') and S:GetServiceStatus('Broken').state == 'FAILED')
assert(S:GetServiceStatus('TestDependency').state == 'STOPPED')

local lifecycle = assert(S:GetService('ModuleLifecycle'))
assert(lifecycle:Register('example') and lifecycle:Transition('example', 'INITIALIZING'))
assert(not lifecycle:Transition('example', 'ACTIVE'))
assert(lifecycle:Transition('example', 'READY') and lifecycle:Transition('example', 'ACTIVE'))

local callbacks = assert(S:GetService('Callbacks'))
local calls = {}
local second = function() calls[#calls + 1] = 'second' end
local first = function()
 calls[#calls + 1] = 'first'
 assert(callbacks:Unregister('b', 'topic', second))
end
assert(callbacks:Register('a', 'topic', first) and callbacks:Register('b', 'topic', second))
assert(not callbacks:Register('a', 'topic', first))
callbacks:Publish('topic')
assert(table.concat(calls, ',') == 'first')
callbacks:UnregisterOwner('a')
assert(callbacks:Count('topic') == 0)

local events = assert(S:GetService('Events'))
local eventCount = 0
local eventFn = function(value) eventCount = eventCount + value end
assert(events:Subscribe('owner', 'PLAYER_LOGIN', eventFn))
assert(#frames == 1 and frames[1].events.PLAYER_LOGIN)
frames[1].scripts.OnEvent(frames[1], 'PLAYER_LOGIN', 2)
assert(eventCount == 2)
assert(events:Subscribe('owner', 'internal:refresh', eventFn))
assert(events:EmitInternal('internal:refresh', 3) and eventCount == 5)
assert(not events:EmitInternal('PLAYER_LOGIN'))
events:UnsubscribeOwner('owner')
assert(events:GetSubscriptionCount('PLAYER_LOGIN') == 0 and not frames[1].events.PLAYER_LOGIN)

local hooks = assert(S:GetService('Hooks'))
local target, hookCalls = {Run = function() return 7 end}, 0
local hook = function() hookCalls = hookCalls + 1 end
assert(hooks:RegisterSecureHook('x', target, 'Run', hook))
assert(not hooks:RegisterSecureHook('x', target, 'Run', hook))
assert(target.Run() == 7 and hookCalls == 1)
hooks:ReleaseOwner('x')
target.Run()
assert(hookCalls == 1 and hooks:GetHookStatus(target, 'Run').installed)
assert(S:StopService('Hooks'))
hooks = assert(S:GetService('Hooks'))
assert(hooks:RegisterSecureHook('x', target, 'Run', hook))
target.Run()
assert(hookCalls == 2 and hooks:GetHookStatus(target, 'Run').listeners == 1)

local scheduler = assert(S:GetService('Scheduler'))
local called = 0
local task = assert(scheduler:Schedule('one', 1, function() called = called + 1 end))
assert(scheduler:Cancel(task) and scheduler:GetPendingTaskCount() == 0)
timers[#timers].callback()
assert(called == 0)
local async = assert(S:GetService('Async'))
local batch = assert(async:RunBatch('one', {1, 2, 3}, 2, function(value) called = called + value end))
timers[#timers].callback()
assert(called == 3 and async:GetBatchStatus(batch).state == 'PENDING')
timers[#timers].callback()
assert(called == 6 and async:GetBatchStatus(batch).state == 'COMPLETE')
assert(async:ReleaseBatch(batch))

local combatService = assert(S:GetService('Combat'))
combat = true
assert(combatService:IsLockedDown())
local value = 0
assert(combatService:RunWhenSafe('a', 'key', function() value = 1 end))
assert(combatService:RunWhenSafe('a', 'key', function() value = 2 end))
assert(combatService:GetPendingCount() == 1 and value == 0)
combat = false
frames[#frames].scripts.OnEvent()
assert(value == 2 and combatService:GetPendingCount() == 0)
local ownership = assert(S:GetService('UIOwnership'))
local applied = false
assert(ownership:Register('frame', 'module', function() applied = true end,
 function() applied = false end, true))
combat = true
assert(ownership:SetDesired('frame', 'module', true))
assert(ownership:GetStatus('frame').pending and not applied)
combat = false
frames[#frames].scripts.OnEvent()
assert(applied and ownership:GetStatus('frame').applied)
assert(ownership:SetDesired('frame', 'module', false) and not applied)
assert(ownership:Release('frame', 'module'))

local now = 10
GetTime = function() return now end
local cache = assert(S:GetService('Cache'))
assert(cache:Set('test', 'key', 4, 5))
assert(cache:Get('test', 'key') == 4)
now = 15
assert(not cache:Get('test', 'key'))
local providers = assert(S:GetService('DataProviders'))
assert(providers:RegisterProvider('sample', {schemaVersion = 1, source = 'mock', ttl = 10,
 request = function() return 12, {status = 'LIVE', timestamp = now} end}))
local data, metadata = providers:RequestData('sample', 'key')
assert(data == 12 and metadata.status == 'LIVE' and metadata.source == 'mock')
data, metadata = providers:RequestData('sample', 'key')
assert(data == 12 and metadata.status == 'CACHED')
local state = assert(S:GetService('State'))
local function schema(values)
 local fields = S:NewRecord()
 for key, value in pairs(values) do fields[key] = value end
 return fields
end
local function stateValue(value)
 local input = S:NewRecord()
 input.value = value
 local nested = assert(S:ValidateRecord(input, schema({value = 'number'})))
 input = S:NewRecord()
 input.nested = nested
 return assert(S:ValidateRecord(input, schema({nested = 'record'})))
end
assert(state:CreateStore('example', stateValue(1), 'owner'))
local seen
assert(state:SubscribeState('watcher', 'example', function(value)
 seen = value.nested.value
 value.nested.value = 99
end))
assert(not state:UpdateState('example', stateValue(2), 'other'))
assert(state:UpdateState('example', stateValue(2), 'owner'))
assert(seen == 2 and state:GetState('example').nested.value == 2)
local serial = assert(S:GetService('Serialization'))
local serialInput = S:NewRecord()
serialInput.name, serialInput.count, serialInput.enabled = 'text', 4, false
local encoded = assert(serial:Export(assert(S:ValidateRecord(serialInput,
 schema({name = 'string', count = 'number', enabled = 'boolean'})))))
local decoded = assert(serial:Import(encoded))
assert(decoded.name == 'text' and decoded.count == 4 and decoded.enabled == false)
assert(serial:Export(decoded) == encoded)
assert(not serial:Import('t1:s3:key'))
assert(not serial:Import(encoded .. 'x'))
local pooling = assert(S:GetService('UI.Pooling'))
local created = 0
assert(pooling:Create('widgets', function() created = created + 1; return {} end, function() end, 2))
local widget = assert(pooling:Acquire('widgets'))
assert(pooling:Release('widgets', widget) and pooling:Acquire('widgets') == widget and created == 1)
assert(pooling:Release('widgets', widget))
local mapping = assert(S:GetService('Gameplay.ActionMapping'))
for i, page in ipairs({1, 6, 5, 3, 4, 13, 14, 15}) do
 assert(mapping:GetSlot(i, 12, 1) == page * 12)
end
assert(not mapping:GetSlot(1, 1))
assert(mapping:ValidateButton({GetAttribute = function(_, key)
 return key == 'type' and 'action' or 61
end}, 61))
GetBindingKey = function(command) assert(command == 'ACTIONBUTTON1'); return '1', 'SHIFT-1' end
local keybindings = assert(S:GetService('Gameplay.Keybindings'))
assert(keybindings:Get('ACTIONBUTTON1').second == 'SHIFT-1')
assert(not keybindings:Get('invalid command'))
local registry = assert(S:GetService('MythicPlus.DungeonRegistry'))
assert(registry:Register(123, {name = 'Example', teleportSpell = 456, season = 1}))
assert(registry:Get(123).teleportSpell == 456 and not registry:Get(999))
local notifications = assert(S:GetService('MythicPlus.Notifications'))
local sent = 0
assert(notifications:Notify('event', 'test', function() sent = sent + 1 end))
assert(not notifications:Notify('event', 'test', function() sent = sent + 1 end) and sent == 1)
local diagnostics = assert(S:GetService('Diagnostics'))
assert(not diagnostics:Log('INFO', 'disabled'))
assert(diagnostics:SetEnabled(true))
for i = 1, 301 do assert(diagnostics:Log('INFO', tostring(i))) end
local history = diagnostics:GetEntries()
assert(#history == 300 and history[1].message == '2')
ns.ModuleManager = {IsEnabled = function(_, id) return id == 'Allowed' end}
local active = false
assert(S:RegisterFeature('feature', {module = 'Allowed', services = {'Cache'},
 enable = function() active = true end, disable = function() active = false end}))
assert(S:EnableFeature('feature') and active)
assert(S:DisableFeature('feature') and not active)

local cleanupAttempts, canClean = 0, false
assert(S:RegisterFeature('failed-feature', {module = 'Allowed', services = {},
 enable = function() return false, 'failed after allocation' end,
 disable = function() cleanupAttempts = cleanupAttempts + 1; return canClean, 'cleanup deferred' end}))
assert(not S:EnableFeature('failed-feature') and cleanupAttempts == 1)
assert(not S:EnableFeature('failed-feature'))
canClean = true
assert(S:DisableFeature('failed-feature') and cleanupAttempts == 2)

local startupCleanup = false
assert(S:RegisterService('PartialStartup', 1, function()
 return {Start = function() return false, 'startup failed' end,
  Stop = function() if not startupCleanup then return false, 'cleanup deferred' end return true end}
end, {'TestDependency'}))
assert(not S:GetService('PartialStartup'))
assert(S:GetServiceStatus('PartialStartup').state == 'FAILED')
assert(S:GetServiceStatus('TestDependency').state == 'ACTIVE')
assert(not S:GetService('PartialStartup'))
startupCleanup = true
assert(S:StopService('PartialStartup'))
assert(S:StopService('TestDependency'))

local settings = assert(S:GetService('Settings'))
local settingValue
ns.GetSetting = function(key) assert(key == 'existing'); return settingValue end
ns.SetSetting = function(key, v) assert(key == 'existing'); settingValue = v; return true end
assert(settings:Register('contract', 'existing') and settings:Set('contract', 7) and settings:Get('contract') == 7)
ns.ProfileManager = {
 GetActiveProfileName = function() return 'Profile' end,
 GetProfileSettings = function(_, name) return {name = name} end,
 SelectAndApplyCharacterProfile = function(_, name) return name == 'Profile' end,
}
local profiles = assert(S:GetService('Profiles'))
assert(profiles:GetActive() == 'Profile' and profiles:GetSnapshot('Profile').name == 'Profile')
assert(profiles:Apply('Profile'))
local plugins = assert(S:GetService('Plugins'))
local pluginActive = false
assert(not plugins:Register('future', 1, 5, function() end, function() end))
assert(plugins:Register('example', 1, 4, function() pluginActive = true end, function() pluginActive = false end))
assert(plugins:Enable('example') and pluginActive)
assert(plugins:Disable('example') and not pluginActive)
local pluginClean = false
assert(plugins:Register('broken-plugin', 1, 4, function() return false, 'failed' end,
 function() return pluginClean, 'cleanup deferred' end))
assert(not plugins:Enable('broken-plugin'))
assert(not plugins:Enable('broken-plugin'))
pluginClean = true
assert(plugins:Disable('broken-plugin'))

local secure = assert(S:GetService('SecureActions'))
local registered = {}
RegisterStateDriver = function(frame, state) registered[frame] = state end
UnregisterStateDriver = function(frame, state) assert(registered[frame] == state); registered[frame] = nil end
local actionDescriptor = {actionType = 'action', template = 'SecureActionButtonTemplate,SecureHandlerStateTemplate',
 operations = {initialize = true, driver = true}}
local button = assert(secure:CreateSecureButton('owner', {}, actionDescriptor))
assert(secure:RegisterSecureButton('owner', button, actionDescriptor))
assert(not secure:InitializeButton('owner', {SetAttribute = function() error('unsafe') end}, 'action', 1))
assert(secure:InitializeButton('owner', button, 'action', 13) and button.attributes.action == 13)
assert(secure:RegisterDriver('owner', button, 'page', '[combat] 2; 1'))
assert(not secure:RegisterDriver('owner', button, 'page', '[combat] 2; 1'))
combat = true
assert(not secure:InitializeSpellButton('owner', button, 456))
assert(not secure:UnregisterDriver('owner', button, 'page'))
assert(not S:StopService('SecureActions') and registered[button] == 'page')
combat = false
assert(S:StopService('SecureActions') and not registered[button])

local secret = {}
issecretvalue = function(value) return rawequal(value, secret) end
assert(not serial:Export({nested = secret}) and not serial:Import(secret))
assert(not providers:RequestData('sample', secret))
assert(not state:GetState(secret) and not state:UpdateState('example', {}, secret))
assert(not cache:Set('test', 'secret-ttl', 1, secret) and not cache:Get(secret, 'key'))
assert(not mapping:GetSlot(secret, 1, 1))
assert(S:ErrorText(secret) == '<restricted>')

C_Spell = {DoesSpellExist = function(id) return id == 456 end,
 GetSpellCooldown = function() return {startTime = 0, duration = 0} end}
C_MountJournal = {GetMountInfoByID = function() return 'Mount', 456, 123, false, true, nil, nil, nil, nil, nil, true end}
C_ToyBoxInfo = {HasAnyToy = function() return false end}
C_CurrencyInfo = {GetCurrencyInfo = function() return {quantity = 10} end}
C_TradeSkillUI = {GetAllProfessionTradeSkillLines = function() return {123} end}
assert(assert(S:GetService('Gameplay.Spells')):Exists(456))
local collections = assert(S:GetService('Gameplay.Collections'))
assert(collections:GetMount(1).collected and collections:HasAnyToy() == false)
assert(assert(S:GetService('Gameplay.Currencies')):GetInfo(1).quantity == 10)
assert(assert(S:GetService('Gameplay.Professions')):GetSkillLines()[1] == 123)
local teleports = assert(S:GetService('MythicPlus.Teleport'))
secure = assert(S:GetService('SecureActions'))
local spellDescriptor = {actionType = 'spell', template = 'SecureActionButtonTemplate',
 operations = {initialize = true}}
button = assert(secure:CreateSecureButton('owner', {}, spellDescriptor))
assert(secure:RegisterSecureButton('owner', button, spellDescriptor))
local function known() return true, {status = 'LIVE', source = 'mock'} end
assert(teleports:GetDescriptor(123, known).spellID == 456)
combat = true
assert(not teleports:ConfigureButton(button, 123, known, 'owner'))
combat = false
assert(teleports:ConfigureButton(button, 123, known, 'owner') and button.attributes.type == 'spell' and button.attributes.spell == 456)
assert(not teleports:ConfigureButton(button, 123, function() return true, {status = 'ESTIMATED', source = 'mock'} end, 'owner'))
assert(teleports:GetCooldown(456).duration == 0)
local mythic = assert(S:GetService('MythicPlus.Data'))
assert(not mythic:GetScore('missing', 'character'))
local mscore, mmeta = mythic:GetScore('sample', 'character')
assert(mscore == 12 and mmeta.status == 'LIVE')
assert(assert(S:GetService('MythicPlus.GroupFinder')):GetSelected('sample') == 12)

local callsMade = 0
ns.SettingsControls = {CreateFactory = function()
 return {CreateToggle = function() callsMade = callsMade + 1; return 'toggle' end,
  Reset = function() callsMade = callsMade + 10 end}
end}
local widgets = assert(S:GetService('UI.Widgets'))
local factory = assert(widgets:CreateFactory({}))
combat = true
assert(not factory.CreateToggle() and callsMade == 0)
combat = false
assert(factory.CreateToggle() == 'toggle' and callsMade == 1)
factory.Reset()
assert(callsMade == 11)

local ticks = 0
debugprofilestop = function() ticks = ticks + 2; return ticks end
local performance = assert(S:GetService('Performance'))
assert(not performance:Begin('manual'))
assert(performance:SetBudget('manual', 1) and performance:SetEnabled(true))
assert(performance:Begin('manual') and performance:Finish('manual') == 2)
assert(performance:Get('manual').overBudget == 1)
assert(events:Subscribe('performance', 'PLAYER_LOGIN', eventFn))
frames[1].scripts.OnEvent(frames[1], 'PLAYER_LOGIN', 1)
assert(performance:Get('event:PLAYER_LOGIN').count == 1)
assert(scheduler:Schedule('performance', 1, function() end))
timers[#timers].callback()
assert(performance:Get('scheduler:callback').count == 1)
assert(S:GetService('Context') and performance:Get('service:Context').count == 1)
assert(performance:SetEnabled(false))
local stats = cache:GetStatistics()
assert(stats.hits >= 1 and stats.misses >= 1 and stats.writes >= 1)
IsInInstance = function() return true, 'party' end
GetZoneText = function() return 'Test Dungeon' end
local context = assert(S:GetService('Context')):GetSnapshot()
assert(context.inInstance and context.instanceType == 'party' and context.zone == 'Test Dungeon')
assert(S:RegisterFeature('context-feature', {module = 'Allowed', services = {},
 condition = function(snapshot) return snapshot.instanceType == 'raid' end,
 enable = function() error('must not enable in party') end, disable = function() end}))
assert(not S:EnableFeature('context-feature'))
for name in pairs(S._services) do
 if not name:match('^Test') and not name:match('^Cycle') and name ~= 'Broken' and name ~= 'PartialStartup' then
  assert(S:GetService(name), 'could not start ' .. name)
 end
end
assert(S:Shutdown())
print('Shared4 core infrastructure tests passed.')
