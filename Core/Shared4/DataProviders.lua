local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('DataProviders', 1, function(_, dependencies)
 local providers, statuses, providerCount, statusCount, cache = {}, {}, 0, 0, dependencies.Cache
 local legacyOwner = {}
 local validStatus = {LIVE = true, CACHED = true, ESTIMATED = true, UNAVAILABLE = true}
 local service = {}
 local function secret(value) return type(issecretvalue) == 'function' and issecretvalue(value) end
 local function descriptorFor(owner, id, descriptor)
  if secret(owner) or secret(id) or secret(descriptor) then return nil, 'restricted provider descriptor' end
  if owner == nil or owner ~= owner or type(id) ~= 'string' or id == '' or type(descriptor) ~= 'table' then
   return nil, 'invalid provider descriptor'
  end
  if secret(descriptor.schemaVersion) or secret(descriptor.source) or secret(descriptor.request)
   or secret(descriptor.ttl) or secret(descriptor.refreshPolicy) then return nil, 'restricted provider descriptor' end
  if type(descriptor.schemaVersion) ~= 'number' or descriptor.schemaVersion < 1
   or descriptor.schemaVersion % 1 ~= 0 or type(descriptor.source) ~= 'string'
   or descriptor.source == '' or type(descriptor.request) ~= 'function' then return nil, 'invalid provider descriptor' end
  if descriptor.ttl ~= nil and (type(descriptor.ttl) ~= 'number' or descriptor.ttl < 0
   or descriptor.ttl ~= descriptor.ttl or descriptor.ttl == math.huge) then return nil, 'invalid provider TTL' end
  return {owner = owner, schemaVersion = descriptor.schemaVersion, source = descriptor.source,
   request = descriptor.request, ttl = descriptor.ttl, refreshPolicy = descriptor.refreshPolicy}
 end
 local function invalidate(id)
  local ok, reason = cache:InvalidateNamespace('provider:' .. id)
  if not ok then return false, reason end
  for _ in pairs(statuses[id] or {}) do statusCount = statusCount - 1 end
  statuses[id] = {}
  return true
 end
 function service:RegisterProvider(owner, id, descriptor)
  if secret(owner) or secret(id) or secret(descriptor) then return false, 'restricted provider descriptor' end
  if descriptor == nil and type(id) == 'table' then descriptor, id, owner = id, owner, legacyOwner end
  local provider, reason = descriptorFor(owner, id, descriptor)
  if not provider then return false, reason end
  if providers[id] then return false, 'duplicate provider' end
  if providerCount >= 128 then return false, 'provider limit reached' end
  providers[id], statuses[id], providerCount = provider, {}, providerCount + 1
  return true
 end
 function service:UnregisterProvider(owner, id)
  if secret(owner) or secret(id) then return false, 'restricted provider request' end
  if id == nil then id, owner = owner, legacyOwner end
  if owner == nil or type(id) ~= 'string' or id == '' then return false, 'invalid provider request' end
  local provider = providers[id]
  if not provider then return true end
  if provider.owner ~= owner then return false, 'provider owner mismatch' end
  local cleared, reason = invalidate(id)
  if not cleared then return false, reason end
  providers[id], statuses[id], providerCount = nil, nil, providerCount - 1
  return true
 end
 function service:ReplaceProvider(owner, id, descriptor)
  local replacement, reason = descriptorFor(owner, id, descriptor)
  if not replacement then return false, reason end
  local old = providers[id]
  if not old then return false, 'provider unavailable' end
  if old.owner ~= owner then return false, 'provider owner mismatch' end
  local cleared, failure = invalidate(id)
  if not cleared then return false, failure end
  providers[id] = replacement
  return true
 end
 function service:InvalidateProvider(id)
  if secret(id) or type(id) ~= 'string' or id == '' then return false, 'invalid provider id' end
  if not providers[id] then return false, 'provider unavailable' end
  return invalidate(id)
 end
 function service:GetProviderStatus(id)
  if secret(id) or type(id) ~= 'string' or id == '' then return nil, 'invalid provider id' end
  local provider = providers[id]
  if not provider then return {available = false, status = 'UNAVAILABLE'} end
  local result = {available = true, legacy = provider.owner == legacyOwner,
   schemaVersion = provider.schemaVersion, source = provider.source}
  if not result.legacy then result.owner = provider.owner end
  return result
 end
 function service:GetProvider(id)
  if secret(id) then return nil, 'restricted provider id' end
  local provider = providers[id]
  if not provider then return nil, 'provider unavailable' end
  return {schemaVersion = provider.schemaVersion, source = provider.source,
   refreshPolicy = provider.refreshPolicy, ttl = provider.ttl}
 end
 function service:RequestData(id, key)
  if secret(id) or secret(key) then return nil, 'restricted provider request' end
  local provider = providers[id]
  if not provider or type(key) ~= 'string' or key == '' then return nil, 'provider or key unavailable' end
  if not statuses[id][key] then
   if statusCount >= 1024 then return nil, 'provider status limit reached' end
   statuses[id][key], statusCount = {status = 'UNAVAILABLE'}, statusCount + 1
  end
  local state = statuses[id][key]
  local cached = cache:Get('provider:' .. id, key)
  if cached ~= nil then
   state.status = 'CACHED'
   return cached, {status = 'CACHED', source = provider.source, timestamp = state.timestamp,
    originalStatus = state.originalStatus, schemaVersion = provider.schemaVersion, classification = S:ClassifyData(cached)}
  end
  local success, value, metadata = pcall(provider.request, key)
  if providers[id] ~= provider or not statuses[id] or statuses[id][key] ~= state then
   return nil, 'provider changed during request'
  end
  if not success then
   S:ReportError('provider ' .. id, value); state.status = 'UNAVAILABLE'; return nil, S:ErrorText(value)
  end
  if secret(value) or secret(metadata) or (type(metadata) == 'table'
   and (secret(metadata.status) or secret(metadata.timestamp) or secret(metadata.reason))) then
   state.status = 'UNAVAILABLE'; return nil, 'provider returned restricted data'
  end
  if type(metadata) ~= 'table' or not validStatus[metadata.status] then
   state.status = 'UNAVAILABLE'; return nil, 'provider returned invalid provenance'
  end
  if metadata.timestamp ~= nil and S:ClassifyData(metadata.timestamp) ~= 'SAFE_SCALAR' then
   state.status = 'UNAVAILABLE'; return nil, 'provider timestamp unavailable'
  end
  if metadata.status == 'UNAVAILABLE' then state.status = 'UNAVAILABLE'; return nil, 'provider data unavailable' end
  local classification = S:ClassifyData(value)
  if classification == 'UNAVAILABLE' then state.status = 'UNAVAILABLE'; return nil, 'provider returned no safe data' end
  if classification == 'OPAQUE_RETAIL' then
   S:MarkOpaque(value)
  elseif classification == 'VALIDATED_RECORD' then
   local copy, reason = S:CopyValidatedRecord(value)
   if not copy then state.status = 'UNAVAILABLE'; return nil, reason end
   value = copy
  end
  state.status, state.timestamp, state.originalStatus = metadata.status, metadata.timestamp, metadata.status
  if provider.ttl ~= nil and classification ~= 'OPAQUE_RETAIL' then
   local stored, reason = cache:Set('provider:' .. id, key, value, provider.ttl)
   if not stored then S:ReportError('provider cache ' .. id, reason) end
   state.cached = stored
  else
   state.cached = false
  end
  return value, {status = metadata.status, source = provider.source, timestamp = metadata.timestamp,
   schemaVersion = provider.schemaVersion, classification = classification}
 end
 function service:GetDataStatus(id, key)
  if secret(id) or secret(key) then return nil, 'restricted provider request' end
  if not providers[id] then return nil, 'provider unavailable' end
  local state = statuses[id][key]
  if state and state.cached and cache:Get('provider:' .. id, key) == nil then
   state.status, state.cached = 'UNAVAILABLE', false
  end
  return state and state.status or 'UNAVAILABLE'
 end
 function service:Stop()
  for id in pairs(providers) do
   local cleared, reason = invalidate(id)
   if not cleared then return false, reason end
  end
  providers, statuses, providerCount, statusCount = {}, {}, 0, 0
  return true
 end
 return service
end, {'Cache'})
if not ok then error(err) end
