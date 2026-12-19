local _, ns = ...
local S = ns.Shared4

local ok, err = S:RegisterService('Async', 1, function(_, dependencies)
 local scheduler = dependencies.Scheduler
 local batches, nextID, count = {}, 0, 0
 local service = {}
 function service:RunBatch(owner, items, batchSize, callback)
  if owner == nil or type(items) ~= 'table' or type(batchSize) ~= 'number'
   or batchSize < 1 or batchSize > 1000 or batchSize % 1 ~= 0 or type(callback) ~= 'function' then
   return nil, 'invalid batch'
  end
  if count >= 128 then return nil, 'batch limit reached' end
  nextID = nextID + 1
  local id, batch = nextID, {owner = owner, items = items, index = 1, status = 'PENDING'}
  batches[id], count = batch, count + 1
  local function step()
   batch.task = nil
   if batch.status ~= 'PENDING' then return end
   local limit = math.min(#items, batch.index + batchSize - 1)
   while batch.index <= limit do
    local success, failure = pcall(callback, items[batch.index], batch.index)
    if not success then batch.status, batch.error = 'FAILED', S:ErrorText(failure); S:ReportError('batch', failure); return end
    batch.index = batch.index + 1
    if batch.status ~= 'PENDING' then return end
   end
   if batch.index > #items then batch.status = 'COMPLETE'; return end
   local task, failure = scheduler:Schedule(batch, 0, step)
   if not task then batch.status, batch.error = 'FAILED', failure; S:ReportError('batch', failure); return end
   batch.task = task
  end
  local task, failure = scheduler:Schedule(batch, 0, step)
  if not task then batches[id], count = nil, count - 1; return nil, failure end
  batch.task = task
  return id
 end
 function service:CancelBatch(id)
  local batch = batches[id]
  if not batch then return false, 'batch not found' end
  if batch.task then scheduler:Cancel(batch.task) end
  batch.status, batch.task, batch.items = 'CANCELLED', nil, nil
  return true
 end
 function service:GetBatchStatus(id)
  local batch = batches[id]
  if not batch then return nil, 'batch not found' end
  return {state = batch.status, nextIndex = batch.index, error = batch.error}
 end
 function service:ReleaseBatch(id)
  local batch = batches[id]
  if not batch then return false, 'batch not found' end
  if batch.status == 'PENDING' then return false, 'batch still pending' end
  batches[id], count = nil, count - 1
  return true
 end
 function service:Stop()
  for id in pairs(batches) do self:CancelBatch(id) end
  batches, count = {}, 0
 end
 return service
end, {'Scheduler'})
if not ok then error(err) end
