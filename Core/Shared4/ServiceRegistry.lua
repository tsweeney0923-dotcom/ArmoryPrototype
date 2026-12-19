local _, ns = ...
local S = ns.Shared4
S._services = {}
S._startOrder = {}

local function validName(name)
 if type(issecretvalue) == 'function' and issecretvalue(name) then return false end
 return type(name) == 'string' and #name > 0 and #name <= 96
  and name:match('^[%w_.-]+$') ~= nil
end

function S:RegisterService(name, version, factory, dependencies)
 if not validName(name) then return false, 'invalid service name' end
 if self._services[name] then return false, 'service already registered: ' .. name end
 if type(issecretvalue) == 'function' and issecretvalue(version) then return false, 'restricted service version' end
 if type(version) ~= 'number' or version < 1 or version % 1 ~= 0 then
  return false, 'invalid service version'
 end
 if type(factory) ~= 'function' then return false, 'factory must be a function' end
 if dependencies ~= nil and type(dependencies) ~= 'table' then
  return false, 'dependencies must be an array'
 end
 local list, seen = {}, {}
 for key, dependency in pairs(dependencies or {}) do
  if type(key) ~= 'number' or key < 1 or key % 1 ~= 0 or key > #(dependencies or {})
   or not validName(dependency) or seen[dependency] then
   return false, 'invalid or duplicate dependency'
  end
  seen[dependency] = true
  list[#list + 1] = dependency
 end
 table.sort(list)
 self._services[name] = {name = name, version = version, factory = factory,
  dependencies = list, state = 'REGISTERED'}
 return true
end

function S:HasService(name, minimumVersion)
 if not validName(name) or (type(issecretvalue) == 'function' and issecretvalue(minimumVersion)) then return false end
 local entry = self._services[name]
 if minimumVersion ~= nil and (type(minimumVersion) ~= 'number'
  or minimumVersion < 1 or minimumVersion % 1 ~= 0) then return false end
 return entry ~= nil and entry.version >= (minimumVersion or 1)
end

function S:GetService(name, minimumVersion)
 if not self:HasService(name, minimumVersion) then
  return nil, 'service missing or incompatible: ' .. S:ErrorText(name)
 end
 return self:StartService(name)
end

function S:GetServiceStatus(name)
 if not validName(name) then return nil, 'invalid service name' end
 local entry = self._services[name]
 if not entry then return nil, 'service not registered' end
 return {name = name, version = entry.version, state = entry.state, error = entry.error}
end
