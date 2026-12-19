local _, ns = ...
local S = ns.Shared4

local ok, err = S:RegisterService('Scheduler', 1, function()
 local tasks, nextID, count = {}, 0, 0
 local service = {}
 local function schedule(owner, delay, callback, repeating)
  if owner == nil or type(delay) ~= 'number' or delay ~= delay or delay < 0
   or delay == math.huge or (repeating and delay == 0) or type(callback) ~= 'function' then
   return nil, 'invalid scheduled task'
  end
  if count >= 256 then return nil, 'scheduled task limit reached' end
  local create = C_Timer and (repeating and C_Timer.NewTicker or C_Timer.NewTimer)
  if type(create) ~= 'function' then return nil, 'timer API unavailable' end
  nextID = nextID + 1
  local id = nextID
  local task = {owner = owner}
  tasks[id], count = task, count + 1
  local created, timer = pcall(create, delay, function()
   if not tasks[id] then return end
   if not repeating then tasks[id], count = nil, count - 1 end
   local performance = S._performance
   local measuring = performance and performance:Begin('scheduler:callback')
   local success, failure = pcall(callback)
   if measuring then performance:Finish('scheduler:callback') end
   if not success then
    S:ReportError('scheduled task', failure)
    if repeating then service:Cancel(id) end
   end
  end)
  if not created or not timer then
   tasks[id], count = nil, count - 1
   return nil, S:ErrorText(created and 'timer creation failed' or timer)
  end
  task.timer = timer
  return id
 end
 function service:Schedule(owner, delay, callback) return schedule(owner, delay, callback, false) end
 function service:ScheduleRepeating(owner, interval, callback) return schedule(owner, interval, callback, true) end
 function service:Cancel(id)
  local task = tasks[id]
  if not task then return false, 'task not found' end
  tasks[id], count = nil, count - 1
  if task.timer and type(task.timer.Cancel) == 'function' then task.timer:Cancel() end
  return true
 end
 function service:CancelOwner(owner)
  for id, task in pairs(tasks) do if task.owner == owner then self:Cancel(id) end end
 end
 function service:GetPendingTaskCount() return count end
 function service:Stop()
  for id in pairs(tasks) do self:Cancel(id) end
 end
 return service
end, {})
if not ok then error(err) end
