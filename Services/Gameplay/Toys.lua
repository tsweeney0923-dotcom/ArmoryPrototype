local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Gameplay.Toys', 1, function()
 return {
  HasAny = function()
   if type(C_ToyBoxInfo) ~= 'table' or type(C_ToyBoxInfo.HasAnyToy) ~= 'function' then return nil, 'toy API unavailable' end
   local success, result = pcall(C_ToyBoxInfo.HasAnyToy)
   if not success then S:ReportError('toy lookup', result); return nil, S:ErrorText(result) end
   if type(issecretvalue) == 'function' and issecretvalue(result) then return nil, 'toy data restricted' end
   if type(result) ~= 'boolean' then return nil, 'toy data unavailable' end
   return result, {status = 'LIVE', source = 'C_ToyBoxInfo.HasAnyToy', classification = 'SAFE_SCALAR'}
  end,
 }
end, {})
if not ok then error(err) end
