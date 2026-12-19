local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Context', 1, function()
 return {
  GetSnapshot = function()
   local result = {}
   if type(GetZoneText) == 'function' then
    local value = GetZoneText()
    if (type(issecretvalue) ~= 'function' or not issecretvalue(value)) and type(value) == 'string' then
     result.zone = value
    end
   end
   if type(IsInInstance) == 'function' then
    local inInstance, instanceType = IsInInstance()
    if (type(issecretvalue) ~= 'function' or not issecretvalue(inInstance)) and type(inInstance) == 'boolean' then
     result.inInstance = inInstance
    end
    if (type(issecretvalue) ~= 'function' or not issecretvalue(instanceType)) and type(instanceType) == 'string' then
     result.instanceType = instanceType
    end
   end
   if type(IsEncounterInProgress) == 'function' then
    local value = IsEncounterInProgress()
    if (type(issecretvalue) ~= 'function' or not issecretvalue(value)) and type(value) == 'boolean' then
     result.inEncounter = value
    end
   end
   if type(IsInGroup) == 'function' then
    local value = IsInGroup()
    if type(issecretvalue) ~= 'function' or not issecretvalue(value) then result.inGroup = not not value end
   end
   if type(IsInRaid) == 'function' then
    local value = IsInRaid()
    if type(issecretvalue) ~= 'function' or not issecretvalue(value) then result.inRaid = not not value end
   end
   if type(GetSpecialization) == 'function' then
    local value = GetSpecialization()
    if type(issecretvalue) ~= 'function' or not issecretvalue(value) then result.specialization = value end
   end
   return result
  end,
  Matches = function(self, predicate)
   if type(predicate) ~= 'function' then return nil, 'context predicate required' end
   local success, result = pcall(predicate, self:GetSnapshot())
   if not success then S:ReportError('context predicate', result); return nil, S:ErrorText(result) end
   if type(issecretvalue) == 'function' and issecretvalue(result) then return nil, 'restricted context result' end
   if type(result) ~= 'boolean' then return nil, 'context predicate must return a boolean' end
   return result
  end,
 }
end, {})
if not ok then error(err) end
