local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Cache', 1, function()
 local data, count, hits, misses, writes = {}, 0, 0, 0, 0
 local service = {}
 local function clock()
  if type(GetTime) ~= 'function' then return nil, 'clock unavailable' end
  local value = GetTime()
  if type(issecretvalue) == 'function' and issecretvalue(value) then return nil, 'clock restricted' end
  if type(value) ~= 'number' then return nil, 'clock unavailable' end
  return value
 end
 local function valid(namespace, key)
  if type(issecretvalue) == 'function' and (issecretvalue(namespace) or issecretvalue(key)) then return false end
  return type(namespace) == 'string' and namespace ~= '' and type(key) == 'string' and key ~= ''
 end
 function service:Set(namespace, key, value, ttl)
  if type(issecretvalue) == 'function' and issecretvalue(value) then return false, 'restricted value' end
  if not valid(namespace, key) or value == nil then return false, 'invalid cache entry' end
  local classification = S:ClassifyData(value)
  if classification == 'VALIDATED_RECORD' then
   local copy, reason = S:CopyValidatedRecord(value)
   if not copy then return false, reason end
   value = copy
  elseif classification ~= 'SAFE_SCALAR' then
   return false, 'opaque or unsupported cache value'
  end
  local expires
  if type(issecretvalue) == 'function' and issecretvalue(ttl) then return false, 'restricted TTL' end
  if ttl ~= nil then
   if type(ttl) ~= 'number' or ttl < 0 or ttl ~= ttl or ttl == math.huge then return false, 'invalid TTL' end
   local now, reason = clock()
   if not now then return false, reason end
   expires = now + ttl
  end
  local entries = data[namespace] or {}
  if not entries[key] and count >= 1024 then return false, 'cache limit reached' end
  if not entries[key] then count = count + 1 end
  entries[key] = {value = value, expires = expires}; data[namespace] = entries
  writes = writes + 1
  return true
 end
 function service:Get(namespace, key)
  if not valid(namespace, key) then return nil, 'invalid cache key' end
  local entry = data[namespace] and data[namespace][key]
  if not entry then misses = misses + 1; return nil, 'cache miss' end
  if entry.expires then
   local now, reason = clock()
   if not now then return nil, reason end
   if now >= entry.expires then self:Invalidate(namespace, key); misses = misses + 1; return nil, 'cache expired' end
  end
  hits = hits + 1
  if S:ClassifyData(entry.value) == 'VALIDATED_RECORD' then return S:CopyValidatedRecord(entry.value) end
  return entry.value
 end
 function service:Invalidate(namespace, key)
  if not valid(namespace, key) then return false, 'invalid cache key' end
  local entries = data[namespace]
  if not entries or not entries[key] then return false, 'cache entry unavailable' end
  entries[key], count = nil, count - 1
  if not next(entries) then data[namespace] = nil end
  return true
 end
 function service:InvalidateNamespace(namespace)
  if type(issecretvalue) == 'function' and issecretvalue(namespace) then return false, 'restricted namespace' end
  if type(namespace) ~= 'string' or namespace == '' then return false, 'invalid cache namespace' end
  local entries = data[namespace]
  if entries then for key in pairs(entries) do self:Invalidate(namespace, key) end end
  return true
 end
 function service:ClearExpired()
  local now, reason = clock()
  if not now then return false, reason end
  for namespace, entries in pairs(data) do
   for key, entry in pairs(entries) do
    if entry.expires and now >= entry.expires then self:Invalidate(namespace, key) end
   end
  end
  return true
 end
 function service:Count() return count end
 function service:GetStatistics() return {entries = count, hits = hits, misses = misses, writes = writes} end
 function service:Stop() data, count, hits, misses, writes = {}, 0, 0, 0, 0 end
 return service
end, {})
if not ok then error(err) end
