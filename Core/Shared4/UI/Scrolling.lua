local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('UI.Scrolling', 1, function(_, dependencies)
 return {
  Layout = function(_, scroll, content, bottom, fullInset, scrollbarInset, render)
   local locked, reason = dependencies.Combat:IsLockedDown()
   if locked ~= false then return nil, reason or 'combat lockdown' end
   if not ns.PanelTemplate or type(ns.PanelTemplate.LayoutScrollArea) ~= 'function' then
    return nil, 'Armory scroll layout unavailable'
   end
   if not scroll or not content or type(render) ~= 'function' then return nil, 'invalid scroll layout' end
   return ns.PanelTemplate:LayoutScrollArea(scroll, content, bottom, fullInset, scrollbarInset, render)
  end,
 }
end, {'Combat'})
if not ok then error(err) end
