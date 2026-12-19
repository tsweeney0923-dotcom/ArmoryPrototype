local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Diagnostics', 1, function()
 local enabled, entries, sequence = false, {}, 0
 return {
  SetEnabled = function(_, value)
   if type(value) ~= 'boolean' then return false, 'invalid diagnostic state' end
   enabled = value; return true
  end,
  Log = function(_, level, message)
   if not enabled then return false, 'diagnostics disabled' end
   if type(issecretvalue) == 'function' and (issecretvalue(level) or issecretvalue(message)) then return false, 'restricted diagnostic value' end
   if type(level) ~= 'string' or type(message) ~= 'string' or #message > 1024 then return false, 'invalid diagnostic message' end
   sequence = sequence + 1
   if #entries == 300 then table.remove(entries, 1) end
   entries[#entries + 1] = {sequence = sequence, level = level, message = message}
   return true
  end,
  GetEntries = function()
   local copy = {}
   for i, entry in ipairs(entries) do copy[i] = {sequence = entry.sequence, level = entry.level, message = entry.message} end
   return copy
  end,
  Stop = function() enabled, entries, sequence = false, {}, 0 end,
 }
end, {})
if not ok then error(err) end
