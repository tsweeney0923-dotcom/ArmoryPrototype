local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Migrations', 1, function()
 local migrations = {}
 return {
  Register = function(_, id, version, migrate)
   if type(id) ~= 'string' or id == '' or type(version) ~= 'number' or version < 1
    or version % 1 ~= 0 or type(migrate) ~= 'function' then return false, 'invalid migration' end
   migrations[id] = migrations[id] or {}
   if migrations[id][version] then return false, 'duplicate migration' end
   migrations[id][version] = migrate; return true
  end,
  Apply = function(_, id, version, data)
   local migrate = migrations[id] and migrations[id][version]
   if not migrate then return nil, 'migration unavailable' end
   local success, result, reason = pcall(migrate, data)
   if not success then S:ReportError('migration ' .. id, result); return nil, S:ErrorText(result) end
   if result == nil then return nil, reason or 'migration rejected' end
   return result
  end,
  Stop = function() migrations = {} end,
 }
end, {})
if not ok then error(err) end
