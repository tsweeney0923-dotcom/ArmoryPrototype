local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Invalidation', 1, function(_, dependencies)
 local cache = dependencies.Cache
 return {
  Invalidate = function(_, namespace, key) return cache:Invalidate(namespace, key) end,
  InvalidateNamespace = function(_, namespace) return cache:InvalidateNamespace(namespace) end,
 }
end, {'Cache'})
if not ok then error(err) end
