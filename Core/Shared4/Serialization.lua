local _, ns = ...
local S = ns.Shared4

local ok, err = S:RegisterService('Serialization', 1, function()
 local service = {}
 function service:Export(value)
  local nodes, seen = 0, {}
  local function encode(item, depth)
   nodes = nodes + 1
   if nodes > 1024 or depth > 8 then error('serialization limit exceeded') end
   if type(issecretvalue) == 'function' and issecretvalue(item) then error('restricted value') end
   if S:IsMarkedOpaque(item) then error('opaque data cannot be serialized') end
   local kind = type(item)
   if kind == 'boolean' then return item and 'b1;' or 'b0;' end
   if kind == 'number' then
    if item ~= item or item == math.huge or item == -math.huge then error('invalid number') end
    return 'd' .. string.format('%.17g', item) .. ';'
   end
   if kind == 'string' then return 's' .. #item .. ':' .. item end
   if kind ~= 'table' or S:ClassifyData(item) ~= 'VALIDATED_RECORD' then error('invalid or unclassified table') end
   local meta = getmetatable(item)
   if (type(issecretvalue) == 'function' and issecretvalue(meta)) or meta ~= nil
    or seen[item] then error('invalid or unclassified table') end
   seen[item] = true
   local keys = {}
   for key in pairs(item) do
    if type(issecretvalue) == 'function' and issecretvalue(key) then error('restricted key') end
    if type(key) ~= 'string' and type(key) ~= 'number' then error('invalid table key') end
    keys[#keys + 1] = key
   end
   table.sort(keys, function(a, b)
    if type(a) ~= type(b) then return type(a) < type(b) end
    return a < b
   end)
   local parts = {'t' .. #keys .. ':'}
   for _, key in ipairs(keys) do
    parts[#parts + 1] = encode(key, depth + 1)
    parts[#parts + 1] = encode(item[key], depth + 1)
   end
   seen[item] = nil
   return table.concat(parts)
  end
  local success, result = pcall(encode, value, 0)
  if not success then return nil, S:ErrorText(result) end
  if #result > 32768 then return nil, 'serialized data too large' end
  return result
 end
 function service:Import(text)
  if type(issecretvalue) == 'function' and issecretvalue(text) then return nil, 'restricted serialized input' end
  if type(text) ~= 'string' or #text > 32768 then return nil, 'invalid serialized input' end
  local position, nodes = 1, 0
  local function numberTo(delimiter)
   local ending = text:find(delimiter, position, true)
   if not ending or ending - position > 32 then error('invalid numeric field') end
   local raw = text:sub(position, ending - 1)
   position = ending + 1
   local number = tonumber(raw)
   if not number or number ~= number or number == math.huge or number == -math.huge then error('invalid number') end
   return number
  end
  local function decode(depth)
   nodes = nodes + 1
   if nodes > 1024 or depth > 8 or position > #text then error('invalid or oversized input') end
   local kind = text:sub(position, position); position = position + 1
   if kind == 'b' then
    local raw = text:sub(position, position + 1); position = position + 2
    if raw == '1;' then return true elseif raw == '0;' then return false end
    error('invalid boolean')
   end
   if kind == 'd' then return numberTo(';') end
   if kind == 's' then
    local length = numberTo(':')
    if length < 0 or length % 1 ~= 0 or length > #text - position + 1 then error('invalid string length') end
    local value = text:sub(position, position + length - 1); position = position + length
    return value
   end
   if kind == 't' then
    local count = numberTo(':')
    if count < 0 or count % 1 ~= 0 or count > 512 then error('invalid table size') end
    local value = S:NewRecord()
    for _ = 1, count do
     local key = decode(depth + 1)
     if (type(key) ~= 'string' and type(key) ~= 'number') or value[key] ~= nil then error('invalid table key') end
     value[key] = decode(depth + 1)
    end
    return value
   end
   error('invalid type')
  end
  local success, result = pcall(decode, 0)
  if not success then return nil, S:ErrorText(result) end
  if position ~= #text + 1 then return nil, 'trailing serialized input' end
  return result
 end
 return service
end, {})
if not ok then error(err) end
