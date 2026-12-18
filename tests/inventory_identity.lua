local ns = {}
issecretvalue = function(value) return value == 'secret' end

assert(loadfile('Modules/Bags/Inventory/ItemIdentity.lua'))('ArmoryPrototype', ns)
local Identity = ns.InventoryIdentity

assert(Identity:IsPositiveInteger(123))
assert(not Identity:IsPositiveInteger(0))
assert(not Identity:IsPositiveInteger(-1))
assert(not Identity:IsPositiveInteger('secret'))
assert(Identity:Signature(123, 'item:123') == '123\031item:123')
assert(Identity:Signature(123, '') == nil)
assert(Identity:Fallback('123\031item:123', 0, 7, false)
  == 'f:123\031item:123\0310:7')
assert(Identity:GetLive(0, 7, 123, 'item:123')
  == 'f:123\031item:123\0310:7')

print('Inventory identity tests passed.')
