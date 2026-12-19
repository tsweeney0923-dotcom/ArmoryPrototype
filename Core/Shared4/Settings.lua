local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Settings', 1, function()
 local contracts = {}
 return {
  Register = function(_, id, key)
   if type(id) ~= 'string' or id == '' or type(key) ~= 'string' or key == '' or contracts[id] then
    return false, 'invalid or duplicate setting contract'
   end
   contracts[id] = key; return true
  end,
  Get = function(_, id)
   if not contracts[id] then return nil, 'setting contract unavailable' end
   if type(ns.GetSetting) ~= 'function' then return nil, 'settings authority unavailable' end
   return ns.GetSetting(contracts[id])
  end,
  Set = function(_, id, value)
   if not contracts[id] then return false, 'setting contract unavailable' end
   if type(ns.SetSetting) ~= 'function' then return false, 'settings authority unavailable' end
   if not ns.SetSetting(contracts[id], value) then return false, 'setting not accepted by settings authority' end
   return true
  end,
  Stop = function() contracts = {} end,
 }
end, {})
if not ok then error(err) end
