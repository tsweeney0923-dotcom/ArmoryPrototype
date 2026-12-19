local _, ns = ...
local S = ns.Shared4

local transitions = {
 REGISTERED = {INITIALIZING = true},
 INITIALIZING = {READY = true, FAILED = true},
 READY = {ACTIVE = true, STOPPING = true, FAILED = true},
 ACTIVE = {SUSPENDED = true, STOPPING = true, FAILED = true},
 SUSPENDED = {ACTIVE = true, STOPPING = true, FAILED = true},
 STOPPING = {STOPPED = true, FAILED = true},
 STOPPED = {INITIALIZING = true},
 FAILED = {INITIALIZING = true, STOPPING = true},
}

local ok, err = S:RegisterService('ModuleLifecycle', 1, function()
 local states = {}
 return {
  Register = function(_, id)
   if type(id) ~= 'string' or id == '' or states[id] then return false, 'invalid or duplicate lifecycle' end
   states[id] = 'REGISTERED'; return true
  end,
  Transition = function(_, id, nextState)
   local current = states[id]
   if not current or not transitions[current][nextState] then return false, 'invalid lifecycle transition' end
   states[id] = nextState; return true
  end,
  GetStatus = function(_, id) return states[id] end,
  Stop = function() states = {} end,
 }
end, {})
if not ok then error(err) end
