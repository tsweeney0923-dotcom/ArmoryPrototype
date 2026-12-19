local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('UI.Buttons', 1, function(_, dependencies)
 return {
  Create = function(_, parent, text, width, height, primary, callback)
   local locked, reason = dependencies.Combat:IsLockedDown()
   if locked ~= false then return nil, reason or 'combat lockdown' end
   if not ns.SettingsControls or type(ns.SettingsControls.CreateAction) ~= 'function' then
    return nil, 'Armory button unavailable'
   end
   if not parent or (callback ~= nil and type(callback) ~= 'function') then return nil, 'invalid button' end
   return ns.SettingsControls.CreateAction(parent, text, width, height, primary, callback)
  end,
 }
end, {'Combat'})
if not ok then error(err) end
