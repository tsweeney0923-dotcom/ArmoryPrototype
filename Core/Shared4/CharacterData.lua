local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('CharacterData', 1, function(_, dependencies)
 return {
  GetCurrent = function()
   if type(UnitGUID) ~= 'function' then return nil, 'character identity unavailable' end
   local guid = UnitGUID('player')
   if type(issecretvalue) == 'function' and issecretvalue(guid) then return nil, 'character identity restricted' end
   if type(guid) ~= 'string' or guid == '' then return nil, 'character identity unavailable' end
   return {guid = guid, status = 'LIVE', source = 'UnitGUID'}
  end,
  RequestCached = function(_, provider, key)
   if type(issecretvalue) == 'function' and (issecretvalue(provider) or issecretvalue(key)) then
    return nil, 'restricted character data request'
   end
   if type(provider) ~= 'string' or provider == '' then return nil, 'provider required' end
   return dependencies.DataProviders:RequestData(provider, key)
  end,
 }
end, {'DataProviders'})
if not ok then error(err) end
