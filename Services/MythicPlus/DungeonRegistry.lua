local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('MythicPlus.DungeonRegistry', 1, function()
 local entries, count = {}, 0
 return {
  Register = function(_, id, descriptor)
   if type(issecretvalue) == 'function' and (issecretvalue(id) or issecretvalue(descriptor)
    or (type(descriptor) == 'table' and (issecretvalue(descriptor.name)
     or issecretvalue(descriptor.teleportSpell) or issecretvalue(descriptor.season)
     or issecretvalue(descriptor.abbreviation)))) then return false, 'restricted dungeon descriptor' end
   if type(id) ~= 'number' or id < 1 or id % 1 ~= 0 or entries[id] or type(descriptor) ~= 'table'
    or type(descriptor.name) ~= 'string' or descriptor.name == '' then return false, 'invalid dungeon descriptor' end
   if count >= 256 then return false, 'dungeon registry limit reached' end
   if descriptor.teleportSpell ~= nil and (type(descriptor.teleportSpell) ~= 'number'
    or descriptor.teleportSpell < 1 or descriptor.teleportSpell % 1 ~= 0) then return false, 'invalid teleport spell' end
   if descriptor.abbreviation ~= nil and type(descriptor.abbreviation) ~= 'string' then return false, 'invalid abbreviation' end
   if descriptor.season ~= nil and type(descriptor.season) ~= 'number' then return false, 'invalid season' end
   entries[id] = {name = descriptor.name, abbreviation = descriptor.abbreviation,
    teleportSpell = descriptor.teleportSpell, season = descriptor.season}
   count = count + 1; return true
  end,
  Get = function(_, id)
   if type(issecretvalue) == 'function' and issecretvalue(id) then return nil, 'restricted dungeon id' end
   if type(id) ~= 'number' then return nil, 'invalid dungeon id' end
   local entry = entries[id]
   if not entry then return nil, 'dungeon unavailable' end
   return {id = id, name = entry.name, abbreviation = entry.abbreviation,
    teleportSpell = entry.teleportSpell, season = entry.season}
  end,
  Stop = function() entries, count = {}, 0 end,
 }
end, {})
if not ok then error(err) end
