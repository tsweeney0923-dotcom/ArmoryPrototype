local _, ns = ...
local S = ns.Shared4
local targets, hookCount, ownerCount = {}, 0, 0

local ok, err = S:RegisterService('Hooks', 1, function()
 local service = {}
 function service:RegisterSecureHook(owner, target, method, callback)
  if owner == nil or type(target) ~= 'table' or type(method) ~= 'string'
   or type(target[method]) ~= 'function' or type(callback) ~= 'function' then
   return false, 'invalid secure hook'
  end
  if type(hooksecurefunc) ~= 'function' then return false, 'secure hook API unavailable' end
  local methods = targets[target] or {}
  local hook = methods[method]
  if hook then
   for _, entry in ipairs(hook.listeners) do
    if entry.owner == owner and entry.callback == callback then return false, 'duplicate secure hook' end
   end
  elseif hookCount >= 256 then return false, 'secure hook limit reached' end
  if ownerCount >= 1024 then return false, 'secure hook listener limit reached' end
  if not hook then
   hook = {listeners = {}}
   local installed, failure = pcall(hooksecurefunc, target, method, function(...)
    local snapshot = {}
    for i, entry in ipairs(hook.listeners) do snapshot[i] = entry end
    for _, entry in ipairs(snapshot) do
     if entry.active then
      local success, reason = pcall(entry.callback, ...)
      if not success then S:ReportError('secure hook ' .. method, reason) end
     end
    end
   end)
   if not installed then return false, S:ErrorText(failure) end
   methods[method], targets[target] = hook, methods
   hookCount = hookCount + 1
  end
  hook.listeners[#hook.listeners + 1] = {owner = owner, callback = callback, active = true}
  ownerCount = ownerCount + 1
  return true
 end
 function service:GetHookStatus(target, method)
  local hook = targets[target] and targets[target][method]
  return {installed = hook ~= nil, listeners = hook and #hook.listeners or 0}
 end
 function service:ReleaseOwner(owner)
  for _, methods in pairs(targets) do
   for _, hook in pairs(methods) do
    for i = #hook.listeners, 1, -1 do
     if hook.listeners[i].owner == owner then
      hook.listeners[i].active = false; table.remove(hook.listeners, i); ownerCount = ownerCount - 1
     end
    end
   end
  end
 end
 function service:Stop()
  for _, methods in pairs(targets) do
   for _, hook in pairs(methods) do
    for _, listener in ipairs(hook.listeners) do listener.active = false end
    hook.listeners = {}
   end
  end
  ownerCount = 0
 end
 return service
end, {})
if not ok then error(err) end
