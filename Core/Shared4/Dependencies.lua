local _, ns = ...
local S = ns.Shared4

local function stopEntry(self, entry)
 entry.state = 'STOPPING'
 if entry.instance and type(entry.instance.Stop) == 'function' then
  local ok, result, reason = pcall(entry.instance.Stop, entry.instance)
  if not ok or result == false then
   entry.state, entry.error = 'FAILED', S:ErrorText(ok and reason or result)
   self:ReportError(entry.name, entry.error)
   return false, entry.error
  end
 end
 entry.instance, entry.error, entry.state = nil, nil, 'STOPPED'
 return true
end

local function startService(self, name)
 if self._starting then return nil, 'reentrant service initialization' end
 self._starting = true
 local created, visiting, retainedFailure = {}, {}, false
 local function start(id)
  local entry = self._services[id]
  if not entry then return nil, 'missing dependency: ' .. S:ErrorText(id) end
  if entry.state == 'ACTIVE' then return entry.instance end
  if entry.state == 'FAILED' and entry.instance then return nil, 'service cleanup required: ' .. id end
  if visiting[id] then return nil, 'circular dependency: ' .. id end
  if entry.state == 'INITIALIZING' or entry.state == 'STOPPING' then
   return nil, 'service transition in progress: ' .. id
  end
  visiting[id] = true
  local resolved = {}
  for _, dependency in ipairs(entry.dependencies) do
   local instance, err = start(dependency)
   if not instance then visiting[id] = nil; return nil, err end
   resolved[dependency] = instance
  end
  entry.state, entry.error = 'INITIALIZING', nil
  local performance, measurement = self._performance, 'service:' .. id
  local measuring = performance and performance:Begin(measurement)
  local ok, instance, reason = pcall(entry.factory, self, resolved)
  if measuring then performance:Finish(measurement) end
  if not ok or type(instance) ~= 'table' then
   entry.state, entry.error = 'FAILED', S:ErrorText(ok and (reason or 'factory must return a table') or instance)
   visiting[id] = nil
   self:ReportError(id, entry.error)
   return nil, entry.error
  end
  entry.instance, entry.state = instance, 'READY'
  if type(instance.Start) == 'function' then
   local started, result, why = pcall(instance.Start, instance)
   if not started or result == false then
    entry.state, entry.error = 'FAILED', S:ErrorText(started and (why or 'start rejected') or result)
    if type(instance.Stop) == 'function' then
     local stopped, cleanupResult, failure = pcall(instance.Stop, instance)
     if not stopped or cleanupResult == false then
      retainedFailure = true
      self._startOrder[#self._startOrder + 1] = id
      self:ReportError(id .. ' cleanup', stopped and (failure or 'cleanup rejected') or cleanupResult)
     end
    end
    if not retainedFailure then entry.instance = nil end
    visiting[id] = nil
    self:ReportError(id, entry.error)
    return nil, entry.error
   end
  end
  entry.state = 'ACTIVE'
  self._startOrder[#self._startOrder + 1] = id
  created[#created + 1] = id
  visiting[id] = nil
  return instance
 end
 local instance, err = start(name)
 if not instance and not retainedFailure then
  for i = #created, 1, -1 do
   local entry = self._services[created[i]]
   local stopped = stopEntry(self, entry)
   if stopped then
    for j = #self._startOrder, 1, -1 do
     if self._startOrder[j] == entry.name then table.remove(self._startOrder, j); break end
    end
   else
    break
   end
  end
 end
 self._starting = nil
 return instance, err
end

function S:StartService(name)
 if not self:HasService(name) then return nil, 'service not registered' end
 local instance, err = startService(self, name)
 if instance then self._services[name].legacy = true end
 return instance, err
end

local function validOwner(owner)
 if type(issecretvalue) == 'function' and issecretvalue(owner) then return false end
 return owner ~= nil and owner == owner
end

local function markDependencies(self, name, marked)
 if marked[name] then return end
 local entry = self._services[name]
 if not entry then return end
 marked[name] = true
 for _, dependency in ipairs(entry.dependencies) do markDependencies(self, dependency, marked) end
end

function S:AcquireService(owner, name, minimumVersion)
 if not validOwner(owner) then return nil, 'invalid service owner' end
 if self._releasing then return nil, 'service release in progress' end
 if not self:HasService(name, minimumVersion) then return nil, 'service missing or incompatible: ' .. self:ErrorText(name) end
 local entry = self._services[name]
 entry.consumers = entry.consumers or {}
 if entry.consumers[owner] == 'RELEASING' then return nil, 'service lease cleanup required' end
 if entry.consumers[owner] then return entry.instance end
 if (self._leaseCount or 0) >= 1024 then return nil, 'service lease limit reached' end
 local instance, err = startService(self, name)
 if not instance then return nil, err end
 entry.consumers[owner] = 'ACTIVE'
 self._leaseCount = (self._leaseCount or 0) + 1
 return instance
end

function S:GetServiceConsumers(name)
 if not self:HasService(name) then return nil, 'service not registered' end
 local entry = self._services[name]
 if not entry then return nil, 'service not registered' end
 local result = {}
 for owner, state in pairs(entry.consumers or {}) do
  result[#result + 1] = {owner = owner, state = state}
 end
 return result
end

function S:ReleaseService(owner, name)
 if not validOwner(owner) then return false, 'invalid service owner' end
 if not self:HasService(name) then return false, 'service not registered' end
 local entry = self._services[name]
 if not entry or not entry.consumers or not entry.consumers[owner] then return false, 'service lease unavailable' end
 if self._releasing or self._starting then return false, 'service transition in progress' end
 self._releasing = true
 entry.consumers[owner] = 'RELEASING'
 local candidates, needed = {}, {}
 markDependencies(self, name, candidates)
 for id, candidate in pairs(self._services) do
  local root = candidate.legacy or (candidate.state == 'FAILED' and candidate.instance and not candidates[id])
  for consumer in pairs(candidate.consumers or {}) do
   if id ~= name or consumer ~= owner then root = true; break end
  end
  if root then markDependencies(self, id, needed) end
 end
 for i = #self._startOrder, 1, -1 do
  local id = self._startOrder[i]
  if candidates[id] and not needed[id] then
   local stopped, reason = stopEntry(self, self._services[id])
   if not stopped then self._releasing = nil; return false, reason end
   table.remove(self._startOrder, i)
  end
 end
 entry.consumers[owner] = nil
 self._leaseCount = self._leaseCount - 1
 self._releasing = nil
 return true
end

function S:ReleaseOwner(owner)
 if not validOwner(owner) then return false, 'invalid service owner' end
 local names = {}
 for name, entry in pairs(self._services) do
  if entry.consumers and entry.consumers[owner] then names[#names + 1] = name end
 end
 table.sort(names)
 for _, name in ipairs(names) do
  local released, reason = self:ReleaseService(owner, name)
  if not released then return false, reason end
 end
 return true
end

function S:StopService(name)
 if self._releasing or self._starting then return false, 'service transition in progress' end
 if not self:HasService(name) then return false, 'service not registered' end
 local entry = self._services[name]
 if entry.consumers and next(entry.consumers) then return false, 'service has active consumers: ' .. name end
 for id, candidate in pairs(self._services) do
  if id ~= name and (candidate.instance or (candidate.consumers and next(candidate.consumers))) then
   for _, dependency in ipairs(candidate.dependencies) do
    if dependency == name then return false, 'service has active dependent: ' .. id end
   end
  end
 end
 for i = #self._startOrder, 1, -1 do
  local id = self._startOrder[i]
  if id == name then
   local ok, err = stopEntry(self, entry)
   if not ok then return false, err end
   entry.legacy = nil
   table.remove(self._startOrder, i)
   break
  end
 end
 return true
end

function S:Shutdown()
 if type(self.DisableAllFeatures) == 'function' then
  local ok, err = self:DisableAllFeatures()
  if not ok then return false, err end
 end
 local owners = {}
 for _, entry in pairs(self._services) do
  for owner in pairs(entry.consumers or {}) do owners[owner] = true end
 end
 for owner in pairs(owners) do
  local ok, err = self:ReleaseOwner(owner)
  if not ok then return false, err end
 end
 while #self._startOrder > 0 do
  local ok, err = self:StopService(self._startOrder[#self._startOrder])
  if not ok then return false, err end
 end
 return true
end
