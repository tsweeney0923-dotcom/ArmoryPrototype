local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('MythicPlus.Teleport', 1, function(_, dependencies)
 local fields = S:NewRecord()
 fields.spellID, fields.known = 'number', 'boolean'
 return {
  GetDescriptor = function(_, dungeonID, knownProvider)
   if type(issecretvalue) == 'function' and issecretvalue(knownProvider) then return nil, 'restricted availability provider' end
   local dungeon, reason = dependencies['MythicPlus.DungeonRegistry']:Get(dungeonID)
   if not dungeon then return nil, reason end
   if not dungeon.teleportSpell then return nil, 'teleport association unavailable' end
   if type(knownProvider) ~= 'function' then return nil, 'spell availability provider unavailable' end
   local success, known, metadata = pcall(knownProvider, dungeon.teleportSpell)
   if not success then S:ReportError('teleport availability', known); return nil, S:ErrorText(known) end
   if type(issecretvalue) == 'function' and (issecretvalue(known) or issecretvalue(metadata)) then
    return nil, 'teleport availability restricted'
   end
   if type(known) ~= 'boolean' then return nil, 'teleport availability unavailable' end
   if type(metadata) == 'table' and type(issecretvalue) == 'function'
    and (issecretvalue(metadata.source) or issecretvalue(metadata.status) or issecretvalue(metadata.timestamp)) then
    return nil, 'teleport provenance restricted'
   end
   if type(metadata) ~= 'table' or type(metadata.source) ~= 'string'
    or (metadata.status ~= 'LIVE' and metadata.status ~= 'CACHED' and metadata.status ~= 'ESTIMATED') then
    return nil, 'teleport provenance unavailable'
   end
   if metadata.timestamp ~= nil and S:ClassifyData(metadata.timestamp) ~= 'SAFE_SCALAR' then
    return nil, 'teleport timestamp unavailable'
   end
   local input = S:NewRecord()
   input.spellID, input.known = dungeon.teleportSpell, known
   local record, failure = S:ValidateRecord(input, fields)
   if not record then return nil, failure end
   return record, {status = metadata.status, source = metadata.source, timestamp = metadata.timestamp,
    classification = 'VALIDATED_RECORD'}
  end,
  ConfigureButton = function(self, button, dungeonID, knownProvider, owner)
   local descriptor, metadata = self:GetDescriptor(dungeonID, knownProvider)
   if not descriptor then return false, metadata end
   if metadata.status ~= 'LIVE' then return false, 'live teleport availability required' end
   if not descriptor.known then return false, 'teleport not known' end
   local configured, reason = dependencies.SecureActions:InitializeSpellButton(owner, button, descriptor.spellID)
   if not configured then return false, reason end
   local status = dependencies.SecureActions:GetSecureButtonStatus(button)
   if not status or not status.configured then return false, 'secure teleport button not ready' end
   return true
  end,
  GetCooldown = function(_, spellID)
   return dependencies['Gameplay.Cooldowns']:GetSpell(spellID)
  end,
 }
end, {'MythicPlus.DungeonRegistry', 'SecureActions', 'Gameplay.Cooldowns'})
if not ok then error(err) end
