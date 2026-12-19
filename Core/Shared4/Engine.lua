local _, ns = ...

ns.Shared4 = {
 API_VERSION = 4,
}

local S = ns.Shared4
local dataClasses = setmetatable({}, {__mode = 'k'})

local function hasMetatable(value)
 local meta = getmetatable(value)
 if type(issecretvalue) == 'function' and issecretvalue(meta) then return true end
 return meta ~= nil
end

function S:ClassifyData(value)
 if type(issecretvalue) == 'function' and issecretvalue(value) then return 'UNAVAILABLE' end
 local kind = type(value)
 if kind == 'boolean' or kind == 'number' or kind == 'string' then return 'SAFE_SCALAR' end
 if kind == 'table' then
  local record = dataClasses[value]
  return record and record.classification or 'OPAQUE_RETAIL'
 end
 return 'UNAVAILABLE'
end

function S:MarkOpaque(value)
 if type(issecretvalue) == 'function' and issecretvalue(value) then return nil, 'restricted data' end
 if type(value) ~= 'table' then return nil, 'opaque data must be a table' end
 dataClasses[value] = {classification = 'OPAQUE_RETAIL'}
 return value
end

function S:IsMarkedOpaque(value)
 if type(issecretvalue) == 'function' and issecretvalue(value) then return true end
 if type(value) ~= 'table' then return false end
 local entry = dataClasses[value]
 return entry ~= nil and entry.classification == 'OPAQUE_RETAIL'
end

function S:NewRecord()
 local record = {}
 dataClasses[record] = {classification = 'VALIDATED_RECORD'}
 return record
end

function S:ValidateRecord(record, fields)
 if type(issecretvalue) == 'function' and (issecretvalue(record) or issecretvalue(fields)) then
  return nil, 'restricted record'
 end
 if self:ClassifyData(record) ~= 'VALIDATED_RECORD' or hasMetatable(record)
  or self:ClassifyData(fields) ~= 'VALIDATED_RECORD' or hasMetatable(fields) then return nil, 'invalid record' end
 local result, schema, count = {}, {}, 0
 for key, kind in pairs(fields) do
  if type(issecretvalue) == 'function' and (issecretvalue(key) or issecretvalue(kind)) then return nil, 'restricted schema' end
  if type(key) ~= 'string' or key == '' or (kind ~= 'string' and kind ~= 'number'
   and kind ~= 'boolean' and kind ~= 'record') then
   return nil, 'invalid record schema'
  end
  count = count + 1
  if count > 64 then return nil, 'record schema limit reached' end
  local value = rawget(record, key)
  if type(issecretvalue) == 'function' and issecretvalue(value) then return nil, 'restricted record field' end
  if value ~= nil and kind == 'record' then
   local copy, reason = self:CopyValidatedRecord(value)
   if not copy then return nil, reason end
   value = copy
  elseif value ~= nil and type(value) ~= kind then
   return nil, 'invalid record field: ' .. key
  end
  result[key], schema[key] = value, kind
 end
 dataClasses[result] = {classification = 'VALIDATED_RECORD', fields = schema}
 return result
end

function S:CopyValidatedRecord(value)
 if self:ClassifyData(value) ~= 'VALIDATED_RECORD' then return nil, 'validated record required' end
 local seen, count = {}, 0
 local function copy(item, depth)
  if type(issecretvalue) == 'function' and issecretvalue(item) then error('restricted record value') end
  local kind = type(item)
  if kind == 'boolean' or kind == 'number' or kind == 'string' then return item end
  if kind ~= 'table' or self:ClassifyData(item) ~= 'VALIDATED_RECORD'
   or hasMetatable(item) or seen[item] or depth > 8 then error('unclassified record value') end
  seen[item] = true
  local result = self:NewRecord()
  for key, child in pairs(item) do
   if type(issecretvalue) == 'function' and issecretvalue(key) then error('restricted record key') end
   if type(key) ~= 'string' and type(key) ~= 'number' then error('invalid record key') end
   count = count + 1
   if count > 512 then error('record size limit exceeded') end
   result[key] = copy(child, depth + 1)
  end
  seen[item] = nil
  return result
 end
 local ok, result = pcall(copy, value, 0)
 if not ok then return nil, self:ErrorText(result) end
 return result
end

function S:ErrorText(value)
 if type(issecretvalue) == 'function' and issecretvalue(value) then return '<restricted>' end
 return tostring(value)
end

function S:ReportError(context, message)
 local text = 'Armory Shared4 [' .. self:ErrorText(context) .. ']: ' .. self:ErrorText(message)
 if type(geterrorhandler) == 'function' then
  local handler = geterrorhandler()
  if type(handler) == 'function' then handler(text); return end
 end
 print(text)
end

function S:GetCapability(name)
 local entry = self._services and self._services[name]
 if not entry then return {available = false, reason = 'not registered'} end
 return {available = entry.state == 'ACTIVE', state = entry.state, version = entry.version,
  reason = entry.error}
end
