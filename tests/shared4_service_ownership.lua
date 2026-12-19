local ns = {}
geterrorhandler = function() return function() end end
for _, file in ipairs({'Engine', 'ServiceRegistry', 'Dependencies', 'FeatureRegistry'}) do
 assert(loadfile('Core/Shared4/' .. file .. '.lua'))('ArmoryPrototype', ns)
end
local S, calls = ns.Shared4, {}
local function service(name, dependencies, stop)
 assert(S:RegisterService(name, 1, function()
  calls[#calls + 1] = 'start:' .. name
  return {Stop = function()
   calls[#calls + 1] = 'stop:' .. name
   if stop then return stop() end
  end}
 end, dependencies))
end
service('Dependency')
service('Consumer', {'Dependency'})
local a, b = {}, {}
local first = assert(S:AcquireService(a, 'Consumer', 1))
assert(S:AcquireService(a, 'Consumer') == first)
assert(S:AcquireService(b, 'Consumer') == first)
assert(#S:GetServiceConsumers('Consumer') == 2 and #calls == 2)
assert(not S:StopService('Dependency'))
assert(S:ReleaseService(a, 'Consumer') and #calls == 2)
assert(S:GetServiceStatus('Consumer').state == 'ACTIVE')
assert(not S:ReleaseService(a, 'Consumer'))
assert(S:ReleaseService(b, 'Consumer'))
assert(table.concat(calls, ',') == 'start:Dependency,start:Consumer,stop:Consumer,stop:Dependency')
assert(S:GetServiceStatus('Dependency').state == 'STOPPED')
assert(S:AcquireService(a, 'Consumer') and S:ReleaseOwner(a) and S:ReleaseOwner(a))
assert(not S:AcquireService(a, 'Consumer', 2))
assert(#S:GetServiceConsumers('Consumer') == 0)
assert(S:RegisterService('Fail', 1, function() error('init') end))
assert(not S:AcquireService(a, 'Fail') and #S:GetServiceConsumers('Fail') == 0)
service('NeedsFail', {'Fail'})
assert(not S:AcquireService(a, 'NeedsFail') and #S:GetServiceConsumers('NeedsFail') == 0)
service('CycleOne', {'CycleTwo'})
service('CycleTwo', {'CycleOne'})
assert(not S:AcquireService(a, 'CycleOne'))

local ready = false
service('Difficult', {}, function() if not ready then return false, 'not ready' end return true end)
assert(S:AcquireService(a, 'Difficult'))
assert(not S:ReleaseService(a, 'Difficult'))
assert(S:GetServiceConsumers('Difficult')[1].state == 'RELEASING')
assert(not S:AcquireService(a, 'Difficult'))
ready = true
assert(S:ReleaseService(a, 'Difficult') and #S:GetServiceConsumers('Difficult') == 0)

ready = false
service('DifficultDependency', {}, function() if not ready then return false, 'not ready' end return true end)
service('DifficultConsumer', {'DifficultDependency'})
assert(S:AcquireService(a, 'DifficultConsumer'))
assert(not S:ReleaseService(a, 'DifficultConsumer'))
assert(S:GetServiceStatus('DifficultConsumer').state == 'STOPPED')
assert(S:GetServiceConsumers('DifficultConsumer')[1].state == 'RELEASING')
assert(not S:StopService('DifficultDependency'))
ready = true
assert(S:ReleaseService(a, 'DifficultConsumer'))
assert(S:GetServiceStatus('DifficultDependency').state == 'STOPPED')

ready = false
service('OrphanDependency')
assert(S:RegisterService('FailedStartup', 1, function()
 return {Start = function() return false, 'start failed' end,
  Stop = function() if not ready then return false, 'cleanup deferred' end return true end}
end, {'OrphanDependency'}))
assert(not S:AcquireService(a, 'FailedStartup'))
assert(S:AcquireService(b, 'OrphanDependency'))
assert(S:ReleaseService(b, 'OrphanDependency'))
assert(S:GetServiceStatus('OrphanDependency').state == 'ACTIVE')
ready = true
assert(S:StopService('FailedStartup') and S:StopService('OrphanDependency'))

ns.ModuleManager = {IsEnabled = function() return true end}
local enabled, disabled = 0, 0
assert(S:RegisterFeature('feature', {module = 'Example', services = {'Consumer'},
 enable = function() enabled = enabled + 1; return true end,
 disable = function() disabled = disabled + 1; return true end}))
assert(S:EnableFeature('feature') and #S:GetServiceConsumers('Consumer') == 1)
assert(S:DisableFeature('feature') and #S:GetServiceConsumers('Consumer') == 0)
assert(enabled == 1 and disabled == 1)
assert(S:RegisterFeature('broken', {module = 'Example', services = {'Consumer'},
 enable = function() return false, 'rejected' end,
 disable = function() disabled = disabled + 1; return true end}))
assert(not S:EnableFeature('broken') and #S:GetServiceConsumers('Consumer') == 0)
ready = false
service('FeatureCleanup', {}, function() if not ready then return false, 'cleanup deferred' end return true end)
assert(S:RegisterFeature('failed-cleanup', {module = 'Example', services = {'FeatureCleanup'},
 enable = function() return false, 'activation failed' end, disable = function() return true end}))
assert(not S:EnableFeature('failed-cleanup'))
assert(S:GetFeatureStatus('failed-cleanup').state == 'FAILED')
assert(S:GetServiceConsumers('FeatureCleanup')[1].state == 'RELEASING')
ready = true
assert(S:DisableFeature('failed-cleanup') and #S:GetServiceConsumers('FeatureCleanup') == 0)
assert(S:Shutdown() and S:Shutdown())
print('Shared4 service ownership tests passed.')
