local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Components', 1, function()
 local factories, count = {}, 0
 return {
  Register = function(_, id, version, factory)
   if type(id) ~= 'string' or id == '' or factories[id] or type(version) ~= 'number'
    or version < 1 or version % 1 ~= 0 or type(factory) ~= 'function' then return false, 'invalid component' end
   if count >= 128 then return false, 'component limit reached' end
   factories[id], count = {version = version, factory = factory}, count + 1; return true
  end,
  Create = function(_, id, minimumVersion, ...)
   local component = factories[id]
   if not component or type(minimumVersion) ~= 'number' or component.version < minimumVersion then
    return nil, 'component missing or incompatible'
   end
   local success, result, reason = pcall(component.factory, ...)
   if not success then S:ReportError('component ' .. id, result); return nil, S:ErrorText(result) end
   if result == nil then return nil, reason or 'component creation rejected' end
   return result
  end,
  Stop = function() factories, count = {}, 0 end,
 }
end, {})
if not ok then error(err) end
