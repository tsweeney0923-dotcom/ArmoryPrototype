local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Compatibility', 1, function()
 return {
  HasFunction = function(_, namespace, name)
   if type(namespace) ~= 'table' or type(name) ~= 'string' then return false end
   return type(namespace[name]) == 'function'
  end,
  HasGlobalFunction = function(_, name)
   if type(name) ~= 'string' then return false end
   return type(_G[name]) == 'function'
  end,
 }
end, {})
if not ok then error(err) end
