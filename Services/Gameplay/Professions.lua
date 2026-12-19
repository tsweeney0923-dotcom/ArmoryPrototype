local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Gameplay.Professions', 1, function()
 return {
  GetSkillLines = function()
   if type(C_TradeSkillUI) ~= 'table' or type(C_TradeSkillUI.GetAllProfessionTradeSkillLines) ~= 'function' then
    return nil, 'profession API unavailable'
   end
   local success, ids = pcall(C_TradeSkillUI.GetAllProfessionTradeSkillLines)
   if not success then S:ReportError('profession lookup', ids); return nil, S:ErrorText(ids) end
   if type(issecretvalue) == 'function' and issecretvalue(ids) then return nil, 'profession data restricted' end
   if type(ids) ~= 'table' then return nil, 'profession data unavailable' end
   S:MarkOpaque(ids)
   return ids, {status = 'LIVE', source = 'C_TradeSkillUI.GetAllProfessionTradeSkillLines', classification = 'OPAQUE_RETAIL'}
  end,
 }
end, {})
if not ok then error(err) end
