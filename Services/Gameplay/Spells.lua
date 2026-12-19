local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Gameplay.Spells', 1, function()
 return {
  Exists = function(_, id)
   if type(issecretvalue) == 'function' and issecretvalue(id) then return nil, 'restricted spell id' end
   if type(id) ~= 'number' or id < 1 or id % 1 ~= 0 or type(C_Spell) ~= 'table'
    or type(C_Spell.DoesSpellExist) ~= 'function' then return nil, 'spell lookup unavailable' end
   local success, exists = pcall(C_Spell.DoesSpellExist, id)
   if not success then S:ReportError('spell lookup', exists); return nil, S:ErrorText(exists) end
   if type(issecretvalue) == 'function' and issecretvalue(exists) then return nil, 'spell lookup restricted' end
   if type(exists) ~= 'boolean' then return nil, 'spell lookup unavailable' end
   return exists, {status = 'LIVE', source = 'C_Spell.DoesSpellExist', classification = 'SAFE_SCALAR'}
  end,
 }
end, {})
if not ok then error(err) end
