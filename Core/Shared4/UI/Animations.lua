local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('UI.Animations', 1, function(_, dependencies)
 return {
  Play = function(_, group)
   local locked, reason = dependencies.Combat:IsLockedDown()
   if locked ~= false then return false, reason or 'combat lockdown' end
   if not group or type(group.Play) ~= 'function' then return false, 'animation unavailable' end
   group:Play(); return true
  end,
  StopAnimation = function(_, group)
   local locked, reason = dependencies.Combat:IsLockedDown()
   if locked ~= false then return false, reason or 'combat lockdown' end
   if not group or type(group.Stop) ~= 'function' then return false, 'animation unavailable' end
   group:Stop(); return true
  end,
 }
end, {'Combat'})
if not ok then error(err) end
