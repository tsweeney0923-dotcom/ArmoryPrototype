local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Gameplay.Cooldowns', 1, function()
 return {
  GetSpell = function(_, id)
   if type(issecretvalue) == 'function' and issecretvalue(id) then return nil, 'restricted spell id' end
   if type(id) ~= 'number' or id < 1 or id % 1 ~= 0
    or type(C_Spell) ~= 'table' or type(C_Spell.GetSpellCooldown) ~= 'function' then
    return nil, 'spell cooldown unavailable'
   end
   local success, result = pcall(C_Spell.GetSpellCooldown, id)
   if not success then S:ReportError('spell cooldown', result); return nil, S:ErrorText(result) end
   if type(issecretvalue) == 'function' and issecretvalue(result) then return nil, 'spell cooldown restricted' end
   if type(result) ~= 'table' then return nil, 'spell cooldown unavailable' end
   S:MarkOpaque(result)
   return result, {status = 'LIVE', source = 'C_Spell.GetSpellCooldown', classification = 'OPAQUE_RETAIL'}
  end,
 }
end, {})
if not ok then error(err) end
