local _, ns = ...
local S = ns.Shared4

local ok, err = S:RegisterService('UIOwnership', 1, function(_, dependencies)
 local combat, entries = dependencies.Combat, {}
 local service = {}
 local function secret(value) return type(issecretvalue) == 'function' and issecretvalue(value) end
 function service:Register(id, owner, apply, restore, protected)
  if secret(id) or secret(owner) or secret(apply) or secret(restore) or secret(protected) then
   return false, 'restricted ownership contract'
  end
  if type(id) ~= 'string' or id == '' or owner == nil or owner ~= owner or type(apply) ~= 'function'
   or type(restore) ~= 'function' or type(protected) ~= 'boolean' or entries[id] then
   return false, 'invalid or duplicate ownership contract'
  end
  entries[id] = {owner = owner, apply = apply, restore = restore, protected = protected,
   desired = false, applied = false, pending = false, state = 'NATIVE', generation = 0}
  return true
 end
 local function request(id, owner, desired, retry)
  if secret(id) or secret(owner) or secret(desired) then return false, 'restricted ownership request' end
  local entry = entries[id]
  if not entry or entry.owner ~= owner or type(desired) ~= 'boolean' then return false, 'invalid ownership request' end
  if entry.transitioning then return false, 'ownership transition in progress' end
  if entry.state == 'FAILED' and desired == entry.desired and not retry then return false, 'ownership retry required' end
  if entry.pending and desired == entry.desired then return true, 'deferred' end
  entry.desired = desired
  entry.generation = entry.generation + 1
  local generation = entry.generation
  if entry.applied == desired and not entry.uncertain then
   if entry.pending then combat:CancelPending(entry, id) end
   entry.pending, entry.lastError, entry.state = false, nil, desired and 'ARMORY' or 'NATIVE'
   return true, 'unchanged'
  end
  local transitionOK, transitionError
  local function transition()
   if generation ~= entry.generation then return end
   entry.pending = false
   entry.transitioning = true
   local fn = desired and entry.apply or entry.restore
   local called, result, failure = pcall(fn)
   entry.transitioning = false
   if called and type(issecretvalue) == 'function' and issecretvalue(result) then
    result, failure = false, 'restricted ownership result'
   end
   if not called or result == false then
    transitionError = S:ErrorText(called and (failure or 'ownership transition rejected') or result)
    entry.state, entry.lastError, entry.uncertain = 'FAILED', transitionError, true
    S:ReportError('ownership ' .. id, transitionError)
    transitionOK = false
    return
   end
   entry.applied, entry.uncertain = desired, false
   entry.state, entry.lastError = desired and 'ARMORY' or 'NATIVE', nil
   transitionOK = true
  end
  if entry.protected then
   entry.pending, entry.state = true, 'PENDING'
   local result, reason = combat:RunWhenSafe(entry, id, transition)
   if not result then
    entry.pending, entry.state, entry.lastError = false, 'FAILED', reason
    return false, reason
   end
   if reason == 'executed' and transitionOK == false then return false, transitionError end
   return true, reason
  end
  transition()
  if not transitionOK then return false, transitionError end
  return true, 'executed'
 end
 function service:SetDesired(id, owner, desired) return request(id, owner, desired, false) end
 function service:Retry(id, owner)
  if secret(id) or secret(owner) then return false, 'restricted ownership request' end
  local entry = entries[id]
  if not entry or entry.owner ~= owner then return false, 'ownership not registered' end
  return request(id, owner, entry.desired, true)
 end
 function service:Restore(id, owner) return request(id, owner, false, true) end
 function service:GetStatus(id)
  if secret(id) then return nil, 'restricted ownership id' end
  local entry = entries[id]
  if not entry then return nil, 'ownership not registered' end
  return {owner = entry.owner, desired = entry.desired, applied = entry.applied,
   pending = entry.pending, protected = entry.protected, state = entry.state, lastError = entry.lastError}
 end
 function service:Release(id, owner)
  if secret(id) or secret(owner) then return false, 'restricted ownership request' end
  local entry = entries[id]
  if not entry or entry.owner ~= owner then return false, 'ownership not registered' end
  if entry.applied or entry.pending or entry.state == 'FAILED' then return false, 'restore ownership before release' end
  entries[id] = nil; return true
 end
 function service:Stop()
  for id, entry in pairs(entries) do
   if entry.applied or entry.pending or entry.state == 'FAILED' then return false, 'restore ownership before stopping: ' .. id end
  end
  entries = {}
  return true
 end
 return service
end, {'Combat'})
if not ok then error(err) end
