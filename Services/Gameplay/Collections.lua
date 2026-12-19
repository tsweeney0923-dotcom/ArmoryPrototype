local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Gameplay.Collections', 1, function(_, dependencies)
 return {
  GetMount = function(_, id) return dependencies['Gameplay.Mounts']:GetInfo(id) end,
  HasAnyToy = function() return dependencies['Gameplay.Toys']:HasAny() end,
 }
end, {'Gameplay.Mounts', 'Gameplay.Toys'})
if not ok then error(err) end
