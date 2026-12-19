local _, ns = ...
local S = ns.Shared4

local ok, err = S:RegisterService('Callbacks', 1, function()
 local topics, count = {}, 0
 local service = {}
 function service:Register(owner, topic, callback)
  if owner == nil or type(topic) ~= 'string' or topic == '' or type(callback) ~= 'function' then
   return false, 'invalid callback subscription'
  end
  local list = topics[topic] or {}
  for _, entry in ipairs(list) do
   if entry.owner == owner and entry.callback == callback then return false, 'duplicate callback' end
  end
  if count >= 1024 then return false, 'callback limit reached' end
  list[#list + 1] = {owner = owner, callback = callback, active = true}
  topics[topic], count = list, count + 1
  return true
 end
 function service:Unregister(owner, topic, callback)
  local list = topics[topic]
  if not list then return false, 'callback not found' end
  for i, entry in ipairs(list) do
   if entry.owner == owner and entry.callback == callback then
    entry.active = false
    table.remove(list, i); count = count - 1
    if #list == 0 then topics[topic] = nil end
    return true
   end
  end
  return false, 'callback not found'
 end
 function service:UnregisterOwner(owner)
  for topic, list in pairs(topics) do
   for i = #list, 1, -1 do
    if list[i].owner == owner then
     list[i].active = false; table.remove(list, i); count = count - 1
    end
   end
   if #list == 0 then topics[topic] = nil end
  end
 end
 function service:Publish(topic, ...)
  local snapshot = {}
  for i, entry in ipairs(topics[topic] or {}) do snapshot[i] = entry end
  for _, entry in ipairs(snapshot) do
   if entry.active then
    local success, failure = pcall(entry.callback, ...)
    if not success then S:ReportError('callback ' .. topic, failure) end
   end
  end
 end
 function service:Count(topic) return #(topics[topic] or {}) end
 function service:Stop()
  for _, list in pairs(topics) do
   for _, entry in ipairs(list) do entry.active = false end
  end
  topics, count = {}, 0
 end
 return service
end, {})
if not ok then error(err) end
