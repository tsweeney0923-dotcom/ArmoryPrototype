local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('UI.Components', 1, function(_, dependencies)
 return {
  Register = function(_, ...) return dependencies.Components:Register(...) end,
  Create = function(_, ...) return dependencies.Components:Create(...) end,
 }
end, {'Components'})
if not ok then error(err) end
