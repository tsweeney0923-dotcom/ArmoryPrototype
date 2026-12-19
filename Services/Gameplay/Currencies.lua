local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Gameplay.Currencies', 1, function()
 return {
  GetInfo = function(_, id)
   if type(issecretvalue) == 'function' and issecretvalue(id) then return nil, 'restricted currency id' end
   if type(id) ~= 'number' or id < 1 or id % 1 ~= 0 or type(C_CurrencyInfo) ~= 'table'
    or type(C_CurrencyInfo.GetCurrencyInfo) ~= 'function' then return nil, 'currency API unavailable' end
   local success, info = pcall(C_CurrencyInfo.GetCurrencyInfo, id)
   if not success then S:ReportError('currency lookup', info); return nil, S:ErrorText(info) end
   if type(issecretvalue) == 'function' and issecretvalue(info) then return nil, 'currency data restricted' end
   if type(info) ~= 'table' then return nil, 'currency data unavailable' end
   S:MarkOpaque(info)
   return info, {status = 'LIVE', source = 'C_CurrencyInfo.GetCurrencyInfo', classification = 'OPAQUE_RETAIL'}
  end,
 }
end, {})
if not ok then error(err) end
