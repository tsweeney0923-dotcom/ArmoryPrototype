local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Gameplay.Mounts', 1, function()
 local fields = S:NewRecord()
 fields.id, fields.name, fields.spellID, fields.icon, fields.usable, fields.collected =
  'number', 'string', 'number', 'number', 'boolean', 'boolean'
 return {
  GetInfo = function(_, id)
   if type(issecretvalue) == 'function' and issecretvalue(id) then return nil, 'restricted mount id' end
   if type(id) ~= 'number' or id < 1 or id % 1 ~= 0 or type(C_MountJournal) ~= 'table'
    or type(C_MountJournal.GetMountInfoByID) ~= 'function' then return nil, 'mount lookup unavailable' end
   local success, name, spell, icon, active, usable, source, favorite, factionSpecific, faction, hidden, collected =
    pcall(C_MountJournal.GetMountInfoByID, id)
   if not success then S:ReportError('mount lookup', name); return nil, S:ErrorText(name) end
   if type(issecretvalue) == 'function' and (issecretvalue(name) or issecretvalue(spell)
    or issecretvalue(icon) or issecretvalue(usable) or issecretvalue(collected)) then return nil, 'mount data restricted' end
   if type(name) ~= 'string' then return nil, 'mount data unavailable' end
   local input = S:NewRecord()
   input.id, input.name, input.spellID, input.icon, input.usable, input.collected =
    id, name, spell, icon, usable, collected
   local record, reason = S:ValidateRecord(input, fields)
   if not record then return nil, reason end
   return record, {status = 'LIVE', source = 'C_MountJournal.GetMountInfoByID', classification = 'VALIDATED_RECORD'}
  end,
 }
end, {})
if not ok then error(err) end
