local ns, now = {}, 10
geterrorhandler = function() return function() end end
GetTime = function() return now end
for _, file in ipairs({'Engine', 'ServiceRegistry', 'Dependencies', 'Cache', 'DataProviders'}) do
 assert(loadfile('Core/Shared4/' .. file .. '.lua'))('ArmoryPrototype', ns)
end
local S = ns.Shared4
local providers = assert(S:GetService('DataProviders'))
local owner, other, calls = {}, {}, 0
local function descriptor(version, value)
 return {schemaVersion = version, source = 'source' .. version, ttl = 5,
  request = function() calls = calls + 1; return value, {status = 'LIVE', timestamp = now} end}
end
assert(not providers:RegisterProvider(0 / 0, 'bad-owner', descriptor(1, 1)))
assert(providers:RegisterProvider(owner, 'p', descriptor(1, false)))
assert(not providers:RegisterProvider(other, 'p', descriptor(1, true)))
assert(not providers:UnregisterProvider(other, 'p'))
local value, meta = providers:RequestData('p', 'key')
assert(value == false and meta.status == 'LIVE' and meta.timestamp == 10)
value, meta = providers:RequestData('p', 'key')
assert(value == false and meta.status == 'CACHED' and meta.source == 'source1' and meta.timestamp == 10 and calls == 1)
now = 15
assert(providers:GetDataStatus('p', 'key') == 'UNAVAILABLE')
value, meta = providers:RequestData('p', 'key')
assert(value == false and meta.status == 'LIVE' and calls == 2)
assert(not providers:ReplaceProvider(owner, 'p', {schemaVersion = 0}))
assert(providers:RequestData('p', 'key') == false and calls == 2)
assert(not providers:ReplaceProvider(other, 'p', descriptor(2, 7)))
assert(providers:ReplaceProvider(owner, 'p', descriptor(2, 7)))
value, meta = providers:RequestData('p', 'key')
assert(value == 7 and meta.status == 'LIVE' and meta.schemaVersion == 2 and meta.source == 'source2')
assert(providers:InvalidateProvider('p'))
assert(providers:RequestData('p', 'key') == 7 and calls == 4)
assert(providers:UnregisterProvider(owner, 'p') and providers:UnregisterProvider(owner, 'p'))
assert(not providers:GetProviderStatus('p').available and not providers:RequestData('p', 'key'))
assert(providers:RegisterProvider(owner, 'p', descriptor(3, 9)))
assert(providers:RequestData('p', 'key') == 9)
assert(providers:RegisterProvider(owner, 'reentrant', {schemaVersion = 1, source = 'old', ttl = 5,
 request = function()
  assert(providers:ReplaceProvider(owner, 'reentrant', descriptor(2, 22)))
  return 1, {status = 'LIVE', timestamp = now}
 end}))
assert(not providers:RequestData('reentrant', 'key'))
value, meta = providers:RequestData('reentrant', 'key')
assert(value == 22 and meta.source == 'source2')
assert(S:Shutdown() and S:Shutdown())
print('Shared4 provider lifecycle tests passed.')
