local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('MythicPlus.Notifications', 1, function()
 local sent, count = {}, 0
 return {
  Notify = function(_, key, message, callback)
   if type(key) ~= 'string' or key == '' or type(message) ~= 'string' or type(callback) ~= 'function' then
    return false, 'invalid notification'
   end
   if sent[key] then return false, 'duplicate notification' end
   if count >= 256 then return false, 'notification limit reached' end
   local success, result, reason = pcall(callback, message)
   if not success or result == false then
    local failure = S:ErrorText(success and (reason or 'notification rejected') or result)
    S:ReportError('notification', failure); return false, failure
   end
   sent[key], count = true, count + 1
   return true
  end,
  Reset = function() sent, count = {}, 0 end,
  Stop = function() sent, count = {}, 0 end,
 }
end, {})
if not ok then error(err) end
