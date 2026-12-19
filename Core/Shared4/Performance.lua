local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Performance', 1, function()
 local enabled, started, measurements, budgets = false, {}, {}, {}
 local service
 local function clock()
  if type(debugprofilestop) ~= 'function' then return nil, 'performance clock unavailable' end
  local value = debugprofilestop()
  if type(issecretvalue) == 'function' and issecretvalue(value) then return nil, 'performance clock restricted' end
  if type(value) ~= 'number' then return nil, 'performance clock unavailable' end
  return value
 end
 service = {
  SetEnabled = function(_, value)
   if type(value) ~= 'boolean' then return false, 'invalid performance state' end
   enabled = value
   S._performance = value and service or nil
   if not value then started = {} end
   return true
  end,
  IsEnabled = function() return enabled end,
  SetBudget = function(_, name, milliseconds)
   if type(issecretvalue) == 'function' and (issecretvalue(name) or issecretvalue(milliseconds)) then
    return false, 'restricted performance budget'
   end
   if type(name) ~= 'string' or name == '' or type(milliseconds) ~= 'number'
    or milliseconds < 0 or milliseconds ~= milliseconds or milliseconds == math.huge then
    return false, 'invalid performance budget'
   end
   local count = 0; for _ in pairs(budgets) do count = count + 1 end
   if not budgets[name] and count >= 128 then return false, 'budget limit reached' end
   budgets[name] = milliseconds; return true
  end,
  Begin = function(_, name)
   if not enabled then return false, 'performance measurement disabled' end
   if type(name) ~= 'string' or name == '' or started[name] then return false, 'invalid or active measurement' end
   local count = 0; for _ in pairs(started) do count = count + 1 end
   if count >= 128 then return false, 'measurement limit reached' end
   local now, reason = clock()
   if not now then return false, reason end
   started[name] = now; return true
  end,
  Finish = function(_, name)
   local start = started[name]
   if not enabled or not start then return nil, 'measurement unavailable' end
   started[name] = nil
   local now, reason = clock()
   if not now then return nil, reason end
   local elapsed = now - start
   if not measurements[name] then
    local count = 0; for _ in pairs(measurements) do count = count + 1 end
    if count >= 128 then return nil, 'measurement limit reached' end
    measurements[name] = {count = 0, total = 0, overBudget = 0}
   end
   local entry = measurements[name]; entry.count, entry.total = entry.count + 1, entry.total + elapsed
   if budgets[name] and elapsed > budgets[name] then entry.overBudget = entry.overBudget + 1 end
   return elapsed
  end,
  Get = function(_, name)
   local entry = measurements[name]
   if not entry then return nil, 'measurement unavailable' end
   return {count = entry.count, total = entry.total, overBudget = entry.overBudget, budget = budgets[name]}
  end,
  Stop = function() enabled, started, measurements, budgets, S._performance = false, {}, {}, {}, nil end,
 }
 return service
end, {})
if not ok then error(err) end
