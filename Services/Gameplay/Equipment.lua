local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Gameplay.Equipment', 1, function()
 return {
  GetEnchant = function(_, slot)
   if type(issecretvalue) == 'function' and issecretvalue(slot) then return nil, 'restricted equipment slot' end
   if type(slot) ~= 'number' or slot < 1 or slot % 1 ~= 0 or type(ns.GetSlotEnchant) ~= 'function' then
    return nil, 'equipment enchant data unavailable'
   end
   local enchant = ns.GetSlotEnchant(slot)
   if type(issecretvalue) == 'function' and issecretvalue(enchant) then return nil, 'equipment enchant data restricted' end
   if type(enchant) ~= 'string' then return nil, 'equipment enchant data unavailable' end
   return enchant, {status = 'LIVE', source = 'Armory equipment scanner', classification = 'SAFE_SCALAR'}
  end,
 }
end, {})
if not ok then error(err) end
