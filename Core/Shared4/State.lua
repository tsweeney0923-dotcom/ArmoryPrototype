local _, ns = ...
local S = ns.Shared4

local function secret(value)
 return type(issecretvalue) == 'function' and issecretvalue(value)
end

local function copy(value, seen, depth, budget)
 if type(issecretvalue) == 'function' and issecretvalue(value) then error('restricted state value') end
 if S:IsMarkedOpaque(value) then error('opaque state value') end
 local kind = type(value)
 if kind == 'string' or kind == 'boolean' or kind == 'number' then return value end
 if kind ~= 'table' or S:ClassifyData(value) ~= 'VALIDATED_RECORD' then error('invalid or unclassified state value') end
 local meta = getmetatable(value)
 if secret(meta) or meta ~= nil or seen[value] or depth > 8 then error('invalid or unclassified state value') end
 seen[value] = true
 local result = S:NewRecord()
 for key, item in pairs(value) do
  budget.count = budget.count + 1
  if budget.count > 512 then error('state size limit exceeded') end
  if type(issecretvalue) == 'function' and issecretvalue(key) then error('restricted state key') end
  if type(key) ~= 'string' and type(key) ~= 'number' then error('invalid state key') end
  result[key] = copy(item, seen, depth + 1, budget)
 end
 seen[value] = nil
 return result
end
local function snapshot(value)
 local ok, result = pcall(copy, value, {}, 0, {count = 0})
 if not ok then return nil, S:ErrorText(result) end
 return result
end

local ok, err = S:RegisterService('State', 1, function(_, dependencies)
 local stores, subscriptions, count = {}, {}, 0
 local callbacks = dependencies.Callbacks
 local service = {}
 function service:CreateStore(name, initialState, owner)
  if secret(name) or secret(initialState) or secret(owner) then return false, 'restricted state input' end
  if type(name) ~= 'string' or name == '' or owner == nil or stores[name] then return false, 'invalid or duplicate store' end
  if type(initialState) ~= 'table' then return false, 'initial state must be a table' end
  if count >= 64 then return false, 'state store limit reached' end
  local value, reason = snapshot(initialState)
  if not value then return false, reason end
  stores[name] = {owner = owner, value = value}; count = count + 1
  return true
 end
 function service:GetState(name)
  if secret(name) then return nil, 'restricted state name' end
  local store = stores[name]
  if not store then return nil, 'state store unavailable' end
  return snapshot(store.value)
 end
 function service:UpdateState(name, changes, owner)
  if secret(name) or secret(changes) or secret(owner) then return false, 'restricted state input' end
  local store = stores[name]
  if not store or store.owner ~= owner or type(changes) ~= 'table' then return false, 'invalid state update' end
  if store.notifying then return false, 'reentrant state update' end
  local changesCopy, reason = snapshot(changes)
  if not changesCopy then return false, reason end
  local merged = assert(snapshot(store.value))
  for key, value in pairs(changesCopy) do merged[key] = value end
  local result, failure = snapshot(merged)
  if not result then return false, failure end
  store.value = result
  store.notifying = true
  callbacks:Publish('state:' .. name, result)
  store.notifying = false
  return true
 end
 function service:SubscribeState(owner, name, callback)
  if secret(owner) or secret(name) or secret(callback) then return false, 'restricted state subscription' end
  if owner == nil or not stores[name] or type(callback) ~= 'function' then return false, 'invalid state subscription' end
  for _, entry in ipairs(subscriptions) do
   if entry.owner == owner and entry.name == name and entry.callback == callback then return false, 'duplicate state subscription' end
  end
  local wrapper = function(value) callback(assert(snapshot(value))) end
  local added, reason = callbacks:Register(owner, 'state:' .. name, wrapper)
  if not added then return false, reason end
  subscriptions[#subscriptions + 1] = {owner = owner, name = name, callback = callback, wrapper = wrapper}
  return true
 end
 function service:UnsubscribeState(owner, name)
  if secret(owner) or secret(name) then return false, 'restricted state subscription' end
  for i = #subscriptions, 1, -1 do
   local entry = subscriptions[i]
   if entry.owner == owner and entry.name == name then
    callbacks:Unregister(owner, 'state:' .. name, entry.wrapper)
    table.remove(subscriptions, i)
   end
  end
 end
 function service:Stop()
  for i = #subscriptions, 1, -1 do
   local entry = subscriptions[i]
   callbacks:Unregister(entry.owner, 'state:' .. entry.name, entry.wrapper)
  end
  stores, subscriptions, count = {}, {}, 0
 end
 return service
end, {'Callbacks'})
if not ok then error(err) end
