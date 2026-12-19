local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Gameplay.Keybindings', 1, function()
 local fields = S:NewRecord()
 fields.first, fields.second = 'string', 'string'
 return {
  Get = function(_, command)
   if type(issecretvalue) == 'function' and issecretvalue(command) then return nil, 'binding command restricted' end
   if type(command) ~= 'string' or command == '' or not command:match('^[%w_]+$') then
    return nil, 'invalid binding command'
   end
   if type(GetBindingKey) ~= 'function' then return nil, 'binding API unavailable' end
   local first, second = GetBindingKey(command)
   if type(issecretvalue) == 'function' and (issecretvalue(first) or issecretvalue(second)) then
    return nil, 'binding data restricted'
   end
   local input = S:NewRecord()
   input.first, input.second = first, second
   local record, reason = S:ValidateRecord(input, fields)
   if not record then return nil, reason end
   return record, {status = 'LIVE', source = 'GetBindingKey', classification = 'VALIDATED_RECORD'}
  end,
 }
end, {})
if not ok then error(err) end
