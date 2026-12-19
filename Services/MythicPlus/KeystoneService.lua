local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('MythicPlus.Keystone', 1, function(_, dependencies)
 local fields = S:NewRecord()
 fields.level = 'number'
 return {
  GetActiveRun = function()
   if type(C_ChallengeMode) ~= 'table' or type(C_ChallengeMode.IsChallengeModeActive) ~= 'function'
    or type(C_ChallengeMode.GetActiveKeystoneInfo) ~= 'function' then return nil, 'active keystone API unavailable' end
   local success, active = pcall(C_ChallengeMode.IsChallengeModeActive)
   if not success then S:ReportError('challenge mode', active); return nil, S:ErrorText(active) end
   if type(issecretvalue) == 'function' and issecretvalue(active) then return nil, 'challenge state restricted' end
   if not active then return nil, 'no active challenge' end
   local resolved, level = pcall(C_ChallengeMode.GetActiveKeystoneInfo)
   if not resolved then S:ReportError('keystone', level); return nil, S:ErrorText(level) end
   if type(issecretvalue) == 'function' and issecretvalue(level) then return nil, 'keystone level restricted' end
   if type(level) ~= 'number' then return nil, 'keystone level unavailable' end
   local input = S:NewRecord()
   input.level = level
   local record, reason = S:ValidateRecord(input, fields)
   if not record then return nil, reason end
   return record, {status = 'LIVE', source = 'C_ChallengeMode.GetActiveKeystoneInfo', classification = 'VALIDATED_RECORD'}
  end,
  RequestCharacter = function(_, provider, characterKey)
   if type(issecretvalue) == 'function' and (issecretvalue(provider) or issecretvalue(characterKey)) then
    return nil, 'restricted character keystone request'
   end
   if type(provider) ~= 'string' or type(characterKey) ~= 'string' or characterKey == '' then
    return nil, 'character keystone provider unavailable'
   end
   return dependencies.DataProviders:RequestData(provider, 'character:' .. characterKey)
  end,
  RequestParty = function(_, provider, memberKey)
   if type(issecretvalue) == 'function' and (issecretvalue(provider) or issecretvalue(memberKey)) then
    return nil, 'restricted party keystone request'
   end
   if type(provider) ~= 'string' or type(memberKey) ~= 'string' or memberKey == '' then
    return nil, 'party keystone provider unavailable'
   end
   return dependencies.DataProviders:RequestData(provider, 'party:' .. memberKey)
  end,
 }
end, {'DataProviders'})
if not ok then error(err) end
