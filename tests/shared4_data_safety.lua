local ns, errors = {}, {}
local restricted = setmetatable({}, {__tostring = function() error('secret serialized') end})
issecretvalue = function(value) return rawequal(value, restricted) end
geterrorhandler = function() return function(message) errors[#errors + 1] = message end end
for _, file in ipairs({'Engine', 'ServiceRegistry', 'Dependencies', 'Callbacks', 'State',
 'Serialization', 'Cache', 'DataProviders'}) do
 assert(loadfile('Core/Shared4/' .. file .. '.lua'))('ArmoryPrototype', ns)
end
assert(loadfile('Services/Gameplay/Currencies.lua'))('ArmoryPrototype', ns)
assert(loadfile('Services/Gameplay/Items.lua'))('ArmoryPrototype', ns)
local S = ns.Shared4
local function schema(values)
 local fields = S:NewRecord()
 for key, value in pairs(values) do fields[key] = value end
 return fields
end
assert(S:ClassifyData(3) == 'SAFE_SCALAR' and S:ClassifyData(restricted) == 'UNAVAILABLE')
local opaque = {nested = restricted}
assert(S:MarkOpaque(opaque) and S:ClassifyData(opaque) == 'OPAQUE_RETAIL')
local cache = assert(S:GetService('Cache'))
assert(not cache:Set('data', 'opaque', opaque))
assert(not cache:Set('data', 'unknown', {value = 1}))
local serial = assert(S:GetService('Serialization'))
assert(not serial:Export(opaque) and not serial:Export({nested = opaque}))
local state = assert(S:GetService('State'))
assert(not state:CreateStore('opaque', {nested = opaque}, 'owner'))
local unknown = {nested = restricted}
assert(not serial:Export(unknown) and not state:CreateStore('unknown', unknown, 'owner'))
local input = S:NewRecord()
input.value = restricted
local valueSchema = schema({value = 'number'})
assert(not S:ValidateRecord(input, valueSchema))
assert(not S:ValidateRecord({value = 4}, valueSchema))
assert(not S:ValidateRecord(unknown, schema({nested = 'number'})))
assert(not S:ValidateRecord(input, {value = 'number'}))
input.value, input.extra = 4, restricted
local record = assert(S:ValidateRecord(input, valueSchema))
assert(record.value == 4 and record.extra == nil and S:ClassifyData(record) == 'VALIDATED_RECORD')
assert(cache:Set('data', 'record', record))
record.value = restricted
assert(cache:Get('data', 'record').value == 4)
local copied = cache:Get('data', 'record')
copied.value = 8
assert(cache:Get('data', 'record').value == 4)
copied.value = unknown
assert(not cache:Set('data', 'mutated', copied) and not serial:Export(copied))
local currency = assert(S:GetService('Gameplay.Currencies'))
assert(not currency:GetInfo(1))
C_CurrencyInfo = {GetCurrencyInfo = function() return nil end}
assert(not currency:GetInfo(1))
C_CurrencyInfo = {GetCurrencyInfo = function() return opaque end}
local result, metadata = currency:GetInfo(1)
assert(result == opaque and metadata.classification == 'OPAQUE_RETAIL')
local items = assert(S:GetService('Gameplay.Items'))
assert(not items:GetInfo(1))
ns.ItemAPI = {GetItemInfo = function() return nil end}
assert(not items:GetInfo(1))
local wrapperResult = setmetatable({}, {__index = function() error('opaque field accessed') end,
 __pairs = function() error('opaque table iterated') end})
ns.ItemAPI.GetItemInfo = function() return wrapperResult end
local wrapped, wrappedMetadata = items:GetInfo(1)
assert(wrapped == wrapperResult and wrappedMetadata.source == 'Armory ItemAPI'
 and wrappedMetadata.classification == 'OPAQUE_RETAIL')
assert(not cache:Set('data', 'wrapped', wrapped) and not serial:Export(wrapped))
assert(not state:CreateStore('wrapped', wrapped, 'owner'))
ns.ItemAPI.GetItemInfo = function() return restricted end
assert(not items:GetInfo(1))
local wrapperNS = {}
assert(loadfile('Core/Compatibility/ItemAPI.lua'))('ArmoryPrototype', wrapperNS)
C_Item = {GetItemInfo = function() return restricted, 'item:1', restricted, nil end}
local filtered = wrapperNS.ItemAPI:GetItemInfo(1)
assert(filtered.name == nil and filtered.link == 'item:1' and filtered.quality == nil
 and filtered.itemLevel == nil)
ns.ItemAPI = wrapperNS.ItemAPI
local filteredResult, filteredMeta = items:GetInfo(1)
assert(S:ClassifyData(filteredResult) == 'OPAQUE_RETAIL' and filteredMeta.source == 'Armory ItemAPI')
C_Item.GetItemInfo = function() error('item lookup failed') end
assert(not items:GetInfo(1))
input = S:NewRecord()
input.present = 3
local sparse = assert(S:ValidateRecord(input, schema({present = 'number', missing = 'string'})))
assert(sparse.present == 3 and sparse.missing == nil)
local locked = S:NewRecord()
setmetatable(locked, {__metatable = restricted})
assert(not S:ValidateRecord(locked, valueSchema) and not S:CopyValidatedRecord(locked))
assert(not cache:Set('data', 'locked', locked) and not serial:Export(locked))
assert(not state:CreateStore('locked', locked, 'owner'))
local providers = assert(S:GetService('DataProviders'))
local calls = 0
assert(providers:RegisterProvider('owner', 'opaque', {schemaVersion = 1, source = 'mock', ttl = 10,
 request = function() calls = calls + 1; return opaque, {status = 'LIVE', timestamp = 42} end}))
local value, provenance = providers:RequestData('opaque', 'one')
assert(value == opaque and provenance.classification == 'OPAQUE_RETAIL' and provenance.timestamp == 42)
assert(providers:RequestData('opaque', 'one') == opaque and calls == 2)
GetTime = function() return 100 end
assert(providers:RegisterProvider('owner', 'record', {schemaVersion = 1, source = 'mock record', ttl = 10,
 request = function() return sparse, {status = 'LIVE', timestamp = 42} end}))
local live, liveMeta = providers:RequestData('record', 'one')
local cached, cachedMeta = providers:RequestData('record', 'one')
assert(live.present == 3 and cached.present == 3 and liveMeta.status == 'LIVE'
 and cachedMeta.status == 'CACHED' and cachedMeta.source == 'mock record' and cachedMeta.timestamp == 42)
assert(providers:RegisterProvider('owner', 'error', {schemaVersion = 1, source = 'mock',
 request = function() error(restricted) end}))
assert(not providers:RequestData('error', 'one'))
assert(errors[#errors]:find('<restricted>', 1, true))
assert(S:Shutdown())
print('Shared4 data safety tests passed.')
