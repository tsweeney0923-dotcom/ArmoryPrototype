local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Layout', 1, function(_, dependencies)
 return {
  Register = function(_, id, frame, defaultPosition)
   local locked, reason = dependencies.Combat:IsLockedDown()
   if locked ~= false then return false, reason or 'combat lockdown' end
   if not ns.LayoutManager or type(ns.LayoutManager.Register) ~= 'function' then return false, 'layout manager unavailable' end
   return ns.LayoutManager:Register(id, frame, defaultPosition)
  end,
  GetGridSettings = function()
   if not ns.LayoutManager or type(ns.LayoutManager.GetGridSettings) ~= 'function' then return nil, 'layout manager unavailable' end
   return ns.LayoutManager:GetGridSettings()
  end,
 }
end, {'Combat'})
if not ok then error(err) end
