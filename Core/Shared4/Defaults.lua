local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Defaults', 1, function()
 local defaults = {}
 return {
  Register = function(_, id, value)
   if type(id) ~= 'string' or id == '' or value == nil or defaults[id] ~= nil then
    return false, 'invalid or duplicate default'
   end
   if type(value) == 'table' or type(value) == 'function' then return false, 'only scalar defaults are supported' end
   defaults[id] = value; return true
  end,
  Resolve = function(_, id, value)
   if value ~= nil then return value end
   if defaults[id] == nil then return nil, 'default unavailable' end
   return defaults[id]
  end,
  Stop = function() defaults = {} end,
 }
end, {})
if not ok then error(err) end
