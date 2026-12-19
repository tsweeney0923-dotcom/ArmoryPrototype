local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Themes', 1, function()
 return {
  GetTokens = function(_, selection)
   if not ns.ThemeManager or type(ns.ThemeManager.GetThemeTokens) ~= 'function' then return nil, 'theme manager unavailable' end
   return ns.ThemeManager:GetThemeTokens(selection)
  end,
  GetTexture = function(_, role, selection)
   if not ns.ThemeManager or type(ns.ThemeManager.GetTextureForRole) ~= 'function' then return nil, 'theme manager unavailable' end
   return ns.ThemeManager:GetTextureForRole(role, selection)
  end,
  GetActive = function()
   if not ns.ThemeManager or type(ns.ThemeManager.GetActiveThemeID) ~= 'function' then return nil, 'theme manager unavailable' end
   return ns.ThemeManager:GetActiveThemeID()
  end,
 }
end, {})
if not ok then error(err) end
