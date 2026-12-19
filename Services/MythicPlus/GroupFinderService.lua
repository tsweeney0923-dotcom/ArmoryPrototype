local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('MythicPlus.GroupFinder', 1, function(_, dependencies)
 return {
  RequestContext = function(_, provider, key)
   if type(issecretvalue) == 'function' and (issecretvalue(provider) or issecretvalue(key)) then
    return nil, 'restricted group context request'
   end
   if type(provider) ~= 'string' or provider == '' then return nil, 'group context provider required' end
   return dependencies.DataProviders:RequestData(provider, key)
  end,
  GetSelected = function(self, provider) return self:RequestContext(provider, 'selected') end,
  GetListing = function(self, provider) return self:RequestContext(provider, 'listing') end,
  GetParty = function(self, provider) return self:RequestContext(provider, 'party') end,
 }
end, {'DataProviders'})
if not ok then error(err) end
