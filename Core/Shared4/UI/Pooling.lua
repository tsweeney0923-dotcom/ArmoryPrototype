local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('UI.Pooling', 1, function()
 local pools = {}
 return {
  Create = function(_, id, factory, reset, limit)
   if type(id) ~= 'string' or id == '' or pools[id] or type(factory) ~= 'function'
    or type(reset) ~= 'function' or type(limit) ~= 'number' or limit < 1 or limit > 256 or limit % 1 ~= 0 then
    return false, 'invalid or duplicate pool'
   end
   pools[id] = {factory = factory, reset = reset, limit = limit, free = {}, inUse = {}, count = 0}
   return true
  end,
  Acquire = function(_, id)
   local pool = pools[id]
   if not pool then return nil, 'pool unavailable' end
   local object = table.remove(pool.free)
   if not object then
    if pool.count >= pool.limit then return nil, 'pool limit reached' end
    local success, result = pcall(pool.factory)
    if not success or result == nil then return nil, S:ErrorText(success and 'factory returned no object' or result) end
    if pool.inUse[result] then return nil, 'pool factory returned an active object' end
    object = result; pool.count = pool.count + 1
   end
   pool.inUse[object] = true
   return object
  end,
  Release = function(_, id, object)
   local pool = pools[id]
   if not pool or not pool.inUse[object] then return false, 'object not in pool' end
   local success, result, reason = pcall(pool.reset, object)
   if not success or result == false then return false, S:ErrorText(success and (reason or 'reset failed') or result) end
   pool.inUse[object] = nil; pool.free[#pool.free + 1] = object
   return true
  end,
  Stop = function()
   for id, pool in pairs(pools) do
    if next(pool.inUse) then return false, 'pool has active objects: ' .. id end
   end
   pools = {}; return true
  end,
 }
end, {})
if not ok then error(err) end
