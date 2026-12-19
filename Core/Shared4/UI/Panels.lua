local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('UI.Panels', 1, function(_, dependencies)
 return {
  ApplyBackdrop = function(_, frame)
   local locked, reason = dependencies.Combat:IsLockedDown()
   if locked ~= false then return false, reason or 'combat lockdown' end
   if not frame or type(ns.Backdrop) ~= 'function' then return false, 'Armory panel backdrop unavailable' end
   ns.Backdrop(frame)
   return true
  end,
 }
end, {'Combat'})
if not ok then error(err) end
