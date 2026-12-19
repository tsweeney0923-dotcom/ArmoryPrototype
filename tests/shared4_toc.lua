local ns, loaded, references = {}, {}, 0
local unexpected = function() error('Shared4 must not start resources while its TOC entries load') end
CreateFrame, C_Timer = unexpected, {NewTimer = unexpected, NewTicker = unexpected}
for line in io.lines('ArmoryPrototype.toc') do
 local path = line:match('^%s*(Core\\Shared4\\[^%s]+%.lua)')
  or line:match('^%s*(Services\\Gameplay\\[^%s]+%.lua)')
  or line:match('^%s*(Services\\MythicPlus\\[^%s]+%.lua)')
 if path then
  assert(not loaded[path], 'duplicate Shared4 TOC entry: ' .. path)
  loaded[path], references = true, references + 1
  assert(loadfile(path))('ArmoryPrototype', ns)
 end
end
assert(references == 61, 'unexpected Shared4 TOC inventory')
assert(ns.Shared4 and ns.Shared4:HasService('Gameplay.Collections'))
assert(ns.Shared4:HasService('MythicPlus.Teleport'))
for name in pairs(ns.Shared4._services) do
 assert(ns.Shared4:GetServiceStatus(name).state == 'REGISTERED', name .. ' initialized during TOC loading')
end
print('Shared4 TOC loading and dormancy tests passed.')
