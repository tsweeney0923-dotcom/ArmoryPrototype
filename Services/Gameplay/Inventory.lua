local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Gameplay.Inventory', 1, function()
 return {
  GetCachedItems = function(_, characterKey)
   local inventory = ns.InventoryData
   if not inventory or type(inventory.GetCharacter) ~= 'function' or type(inventory.GetItems) ~= 'function' then
    return nil, 'inventory data unavailable'
   end
   if type(issecretvalue) == 'function' and issecretvalue(characterKey) then return nil, 'restricted character key' end
   if type(characterKey) ~= 'string' or characterKey == '' then return nil, 'character key required' end
   local character = inventory:GetCharacter(characterKey)
   if type(issecretvalue) == 'function' and issecretvalue(character) then return nil, 'inventory snapshot restricted' end
   if type(character) == 'table' and type(issecretvalue) == 'function' and issecretvalue(character.bags) then
    return nil, 'inventory snapshot restricted'
   end
   if type(character) ~= 'table' or type(character.bags) ~= 'table' then return nil, 'inventory snapshot unavailable' end
   local items = inventory:GetItems(characterKey)
   if type(issecretvalue) == 'function' and issecretvalue(items) then return nil, 'inventory items restricted' end
   if type(items) ~= 'table' then return nil, 'inventory items unavailable' end
   S:MarkOpaque(items)
   return items, {status = 'CACHED', source = 'Armory InventoryData', classification = 'OPAQUE_RETAIL'}
  end,
 }
end, {})
if not ok then error(err) end
