local ns, frame, combat = {}, nil, false
geterrorhandler = function() return function() end end
InCombatLockdown = function() return combat and 1 or nil end
CreateFrame = function()
 frame = {}
 function frame:RegisterEvent() end
 function frame:UnregisterEvent() end
 function frame:SetScript(_, callback) self.callback = callback end
 return frame
end
for _, file in ipairs({'Engine', 'ServiceRegistry', 'Dependencies', 'Combat', 'UIOwnership'}) do
 assert(loadfile('Core/Shared4/' .. file .. '.lua'))('ArmoryPrototype', ns)
end
local S = ns.Shared4
local ownership = assert(S:GetService('UIOwnership'))
local applyOK, restoreOK, applied, restored = true, true, 0, 0
assert(not ownership:Register('invalid', 0 / 0, function() end, function() end, false))
assert(ownership:Register('bar', 'owner', function()
 applied = applied + 1
 if not applyOK then return false, 'apply failed' end
end, function()
 restored = restored + 1
 if not restoreOK then return false, 'restore failed' end
end, true))
assert(ownership:SetDesired('bar', 'owner', true))
assert(ownership:GetStatus('bar').state == 'ARMORY' and ownership:GetStatus('bar').applied)
assert(not ownership:Release('bar', 'owner') and not S:StopService('UIOwnership'))
assert(ownership:Restore('bar', 'owner') and ownership:GetStatus('bar').state == 'NATIVE')
combat = true
assert(ownership:SetDesired('bar', 'owner', true))
assert(ownership:GetStatus('bar').state == 'PENDING' and not ownership:GetStatus('bar').applied)
assert(not ownership:Release('bar', 'owner'))
assert(ownership:SetDesired('bar', 'owner', false))
assert(ownership:GetStatus('bar').state == 'NATIVE')
combat = false
frame.callback()
assert(applied == 1, 'cancelled acquisition ran')
combat = true
applyOK = false
assert(ownership:SetDesired('bar', 'owner', true))
frame.callback()
assert(ownership:GetStatus('bar').state == 'PENDING')
combat = false
frame.callback()
local state = ownership:GetStatus('bar')
assert(state.state == 'FAILED' and state.lastError == 'apply failed' and not state.applied)
assert(not ownership:Release('bar', 'owner') and not S:StopService('UIOwnership'))
assert(not ownership:SetDesired('bar', 'owner', true))
applyOK = true
assert(ownership:Retry('bar', 'owner') and ownership:GetStatus('bar').applied)
combat = true
assert(ownership:Restore('bar', 'owner'))
assert(ownership:GetStatus('bar').state == 'PENDING' and ownership:GetStatus('bar').applied)
restoreOK = false
combat = false
frame.callback()
state = ownership:GetStatus('bar')
assert(state.state == 'FAILED' and state.applied and state.lastError == 'restore failed')
restoreOK = true
assert(ownership:Retry('bar', 'owner') and ownership:GetStatus('bar').state == 'NATIVE')
assert(ownership:Retry('bar', 'owner') and ownership:Release('bar', 'owner'))
assert(S:Shutdown())
print('Shared4 UI ownership recovery tests passed.')
