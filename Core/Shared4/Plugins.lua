local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Plugins', 1, function()
 local plugins, count = {}, 0
 return {
  Register = function(_, id, version, minimumAPI, activate, deactivate)
   if type(id) ~= 'string' or id == '' or plugins[id] or type(version) ~= 'number' or version < 1
    or version % 1 ~= 0 or type(minimumAPI) ~= 'number' or minimumAPI < 1
    or minimumAPI % 1 ~= 0 or minimumAPI > S.API_VERSION
    or type(activate) ~= 'function' or type(deactivate) ~= 'function' then return false, 'invalid or incompatible plugin' end
   if count >= 64 then return false, 'plugin limit reached' end
   plugins[id], count = {version = version, activate = activate, deactivate = deactivate, active = false}, count + 1
   return true
  end,
  Enable = function(self, id)
   local plugin = plugins[id]
   if not plugin then return false, 'plugin unavailable' end
   if plugin.active then return true end
   if plugin.needsCleanup then return false, 'plugin cleanup required before enabling' end
   local success, result, reason = pcall(plugin.activate, S)
   if not success or result == false then
    local failure = S:ErrorText(success and (reason or 'plugin rejected') or result)
    S:ReportError('plugin ' .. id, failure)
    plugin.needsCleanup = true
    local cleaned, cleanupError = self:Disable(id)
    if not cleaned then return false, failure .. '; cleanup failed: ' .. cleanupError end
    return false, failure
   end
   plugin.active, plugin.needsCleanup = true, true; return true
  end,
  Disable = function(_, id)
   local plugin = plugins[id]
   if not plugin then return false, 'plugin unavailable' end
   if not plugin.needsCleanup then return true end
   local success, result, reason = pcall(plugin.deactivate)
   if not success or result == false then
    local failure = S:ErrorText(success and (reason or 'plugin rejected') or result)
    S:ReportError('plugin ' .. id, failure); return false, failure
   end
   plugin.active, plugin.needsCleanup = false, false; return true
  end,
  Stop = function(self)
   local ids = {}
   for id, plugin in pairs(plugins) do if plugin.needsCleanup then ids[#ids + 1] = id end end
   table.sort(ids)
   for i = #ids, 1, -1 do
    local stopped, reason = self:Disable(ids[i])
    if not stopped then return false, reason end
   end
   plugins, count = {}, 0; return true
  end,
 }
end, {})
if not ok then error(err) end
