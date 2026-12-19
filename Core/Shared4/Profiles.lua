local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Profiles', 1, function()
 return {
  GetActive = function()
   local manager = ns.ProfileManager
   if not manager or type(manager.GetActiveProfileName) ~= 'function' then return nil, 'profile manager unavailable' end
   return manager:GetActiveProfileName()
  end,
  GetSnapshot = function(_, name)
   local manager = ns.ProfileManager
   if not manager or type(manager.GetProfileSettings) ~= 'function' then return nil, 'profile manager unavailable' end
   return manager:GetProfileSettings(name)
  end,
  Apply = function(_, name)
   local manager = ns.ProfileManager
   if not manager or type(manager.SelectAndApplyCharacterProfile) ~= 'function' then
    return false, 'profile manager unavailable'
   end
   return manager:SelectAndApplyCharacterProfile(name)
  end,
 }
end, {})
if not ok then error(err) end
