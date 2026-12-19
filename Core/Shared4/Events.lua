local _, ns = ...
local S = ns.Shared4

local ok, err = S:RegisterService('Events', 1, function(_, dependencies)
 local callbacks = dependencies.Callbacks
 local frame, subscriptions = nil, {}
 local service = {}
 local function internal(event) return event:sub(1, 9) == 'internal:' end
 function service:Subscribe(owner, event, callback)
  if type(event) ~= 'string' or event == '' then return false, 'invalid event' end
  if not internal(event) and not event:match('^[A-Z][A-Z0-9_]*$') then return false, 'invalid WoW event' end
  local topic = 'event:' .. event
  local added, reason = callbacks:Register(owner, topic, callback)
  if not added then return false, reason end
  if not internal(event) and callbacks:Count(topic) == 1 then
   if type(CreateFrame) ~= 'function' then
    callbacks:Unregister(owner, topic, callback); return false, 'WoW event API unavailable'
   end
   if not frame then
    frame = CreateFrame('Frame')
    frame:SetScript('OnEvent', function(_, name, ...)
     local performance, measurement = S._performance, 'event:' .. name
     local measuring = performance and performance:Begin(measurement)
     callbacks:Publish(measurement, ...)
     if measuring then performance:Finish(measurement) end
    end)
   end
   local registered, failure = pcall(frame.RegisterEvent, frame, event)
   if not registered then
    callbacks:Unregister(owner, topic, callback); return false, S:ErrorText(failure)
   end
  end
  subscriptions[#subscriptions + 1] = {owner = owner, event = event, callback = callback}
  return true
 end
 function service:Unsubscribe(owner, event, callback)
  if type(event) ~= 'string' or event == '' then return false, 'invalid event' end
  local removed, reason = callbacks:Unregister(owner, 'event:' .. event, callback)
  if not removed then return false, reason end
  for i = #subscriptions, 1, -1 do
   local entry = subscriptions[i]
   if entry.owner == owner and entry.event == event and entry.callback == callback then
    table.remove(subscriptions, i); break
   end
  end
  if frame and not internal(event) and callbacks:Count('event:' .. event) == 0 then
   frame:UnregisterEvent(event)
  end
  return true
 end
 function service:UnsubscribeOwner(owner)
  for i = #subscriptions, 1, -1 do
   local entry = subscriptions[i]
   if entry.owner == owner then self:Unsubscribe(owner, entry.event, entry.callback) end
  end
 end
 function service:EmitInternal(event, ...)
  if type(event) ~= 'string' or not internal(event) then return false, 'internal: prefix required' end
  callbacks:Publish('event:' .. event, ...)
  return true
 end
 function service:GetSubscriptionCount(event) return callbacks:Count('event:' .. event) end
 function service:Stop()
  for i = #subscriptions, 1, -1 do
   local entry = subscriptions[i]
   self:Unsubscribe(entry.owner, entry.event, entry.callback)
  end
  if frame then frame:SetScript('OnEvent', nil); frame = nil end
 end
 return service
end, {'Callbacks'})
if not ok then error(err) end
