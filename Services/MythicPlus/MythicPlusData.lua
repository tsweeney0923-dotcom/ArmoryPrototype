local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('MythicPlus.Data', 1, function(_, dependencies)
 return {
  Request = function(_, provider, key)
   if type(issecretvalue) == 'function' and (issecretvalue(provider) or issecretvalue(key)) then
    return nil, 'restricted provider request'
   end
   if type(provider) ~= 'string' or provider == '' then return nil, 'provider required' end
   return dependencies.DataProviders:RequestData(provider, key)
  end,
  GetScore = function(self, provider, characterKey)
   if type(issecretvalue) == 'function' and issecretvalue(characterKey) then return nil, 'restricted character key' end
   if type(characterKey) ~= 'string' or characterKey == '' then return nil, 'character key required' end
   return self:Request(provider, 'score:' .. characterKey)
  end,
  GetBestKey = function(self, provider, characterKey, dungeonID)
   if type(issecretvalue) == 'function' and (issecretvalue(characterKey) or issecretvalue(dungeonID)) then
    return nil, 'restricted best-key request'
   end
   if type(characterKey) ~= 'string' or characterKey == '' or type(dungeonID) ~= 'number'
    or dungeonID < 1 or dungeonID % 1 ~= 0 then return nil, 'character and dungeon required' end
   return self:Request(provider, 'best:' .. characterKey .. ':' .. dungeonID)
  end,
  GetSeason = function(self, provider)
   return self:Request(provider, 'season')
  end,
 }
end, {'DataProviders'})
if not ok then error(err) end
