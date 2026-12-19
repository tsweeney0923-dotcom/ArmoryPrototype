local _, ns = ...
local S = ns.Shared4
local features = {}

function S:RegisterFeature(id, descriptor)
 if type(id) ~= 'string' or not id:match('^[%w_.-]+$') or #id > 96 then
  return false, 'invalid feature id'
 end
 if features[id] then return false, 'feature already registered' end
 if type(descriptor) ~= 'table' or type(descriptor.module) ~= 'string'
  or type(descriptor.enable) ~= 'function' or type(descriptor.disable) ~= 'function'
  or type(descriptor.services) ~= 'table'
  or (descriptor.condition ~= nil and type(descriptor.condition) ~= 'function') then
  return false, 'invalid feature descriptor'
 end
 local services = {}
 for i, name in ipairs(descriptor.services) do
  if type(name) ~= 'string' then return false, 'invalid required service' end
  services[i] = name
 end
 features[id] = {module = descriptor.module, enable = descriptor.enable,
  disable = descriptor.disable, services = services, condition = descriptor.condition, state = 'REGISTERED'}
 return true
end

function S:EnableFeature(id)
 local feature = features[id]
 if not feature then return false, 'feature not registered' end
 if feature.state == 'ACTIVE' then return true end
 if feature.needsCleanup or feature.needsLeaseCleanup then return false, 'feature cleanup required before enabling' end
 if not ns.ModuleManager or not ns.ModuleManager:IsEnabled(feature.module) then
  return false, 'authoritative module is unavailable or disabled'
 end
 if feature.condition then
  local context, err = self:AcquireService(feature, 'Context')
  if not context then return false, err end
  feature.needsLeaseCleanup = true
  local matches, reason = context:Matches(feature.condition)
  if not matches then
   local released, failure = self:ReleaseOwner(feature)
   if released then feature.needsLeaseCleanup = false else
    feature.state, feature.error = 'FAILED', failure
    return false, failure
   end
   return false, reason or 'feature context does not match'
  end
 end
 local dependencies = {}
 for _, name in ipairs(feature.services) do
  local service, err = self:AcquireService(feature, name)
  if not service then
   local released, failure = self:ReleaseOwner(feature)
   if released then feature.needsLeaseCleanup = false else
    feature.needsLeaseCleanup, feature.state, feature.error = true, 'FAILED', failure
    return false, failure
   end
   feature.state, feature.error = 'FAILED', err
   return false, err
  end
  feature.needsLeaseCleanup = true
  dependencies[name] = service
 end
 feature.state = 'INITIALIZING'
 local ok, result, err = pcall(feature.enable, dependencies)
 if not ok or result == false then
  feature.state, feature.error = 'FAILED', S:ErrorText(ok and (err or 'enable rejected') or result)
  self:ReportError(id, feature.error)
  local enableError = feature.error
  feature.needsCleanup = true
  local cleaned, cleanupError = self:DisableFeature(id)
  if not cleaned then return false, enableError .. '; cleanup failed: ' .. cleanupError end
  feature.state, feature.error = 'FAILED', enableError
  return false, enableError
 end
 feature.needsCleanup = true
 feature.state, feature.error = 'ACTIVE', nil
 return true
end

function S:DisableFeature(id)
 local feature = features[id]
 if not feature then return false, 'feature not registered' end
 if not feature.needsCleanup and not feature.needsLeaseCleanup then return true end
 if feature.needsCleanup then
  local ok, result, err = pcall(feature.disable)
  if not ok or result == false then
   feature.state, feature.error = 'FAILED', S:ErrorText(ok and (err or 'disable rejected') or result)
   self:ReportError(id, feature.error)
   return false, feature.error
  end
  feature.needsCleanup = false
 end
 if feature.needsLeaseCleanup then
  local released, reason = self:ReleaseOwner(feature)
  if not released then feature.state, feature.error = 'FAILED', reason; return false, reason end
  feature.needsLeaseCleanup = false
 end
 feature.state = 'STOPPED'
 return true
end

function S:GetFeatureStatus(id)
 local feature = features[id]
 if not feature then return nil, 'feature not registered' end
 return {state = feature.state, error = feature.error, module = feature.module}
end

function S:DisableAllFeatures()
 local names = {}
 for id, feature in pairs(features) do
  if feature.needsCleanup or feature.needsLeaseCleanup then names[#names + 1] = id end
 end
 table.sort(names)
 for i = #names, 1, -1 do
  local ok, err = self:DisableFeature(names[i])
  if not ok then return false, err end
 end
 return true
end
