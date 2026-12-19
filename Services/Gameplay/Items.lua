local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Gameplay.Items', 1, function()
 return {
  GetInfo = function(_, key)
   if type(issecretvalue) == 'function' and issecretvalue(key) then return nil, 'restricted item key' end
   if not ns.ItemAPI or type(ns.ItemAPI.GetItemInfo) ~= 'function' then return nil, 'item API unavailable' end
   local info = ns.ItemAPI:GetItemInfo(key)
   if type(issecretvalue) == 'function' and issecretvalue(info) then return nil, 'item metadata restricted' end
   if type(info) ~= 'table' then return nil, 'item metadata unavailable' end
   S:MarkOpaque(info)
   return info, {status = 'LIVE', source = 'Armory ItemAPI', classification = 'OPAQUE_RETAIL'}
  end,
  RequestMetadata = function(_, id)
   if type(issecretvalue) == 'function' and issecretvalue(id) then return false, 'restricted item id' end
   if not ns.ItemAPI or type(ns.ItemAPI.RequestMetadata) ~= 'function' then return false, 'item API unavailable' end
   if not ns.ItemAPI:RequestMetadata(id) then return false, 'item metadata request unavailable' end
   return true
  end,
 }
end, {})
if not ok then error(err) end
