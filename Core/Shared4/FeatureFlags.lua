local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('FeatureFlags', 1, function()
 local flags, count = {}, 0
 return {
  Register = function(_, name, enabled)
   if type(name) ~= 'string' or name == '' or type(enabled) ~= 'boolean' or flags[name] ~= nil then
    return false, 'invalid or duplicate feature flag'
   end
   if count >= 128 then return false, 'feature flag limit reached' end
   flags[name], count = enabled, count + 1; return true
  end,
  IsEnabled = function(_, name)
   if flags[name] == nil then return nil, 'feature flag unavailable' end
   return flags[name]
  end,
  Stop = function() flags, count = {}, 0 end,
 }
end, {})
if not ok then error(err) end
