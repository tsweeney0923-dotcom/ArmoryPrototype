local ns = {}
assert(loadfile('Modules/Bags/Categories/CategoryPacking.lua'))('ArmoryPrototype', ns)

local blocks = {
  {width = 120, height = 30},
  {width = 180, height = 50},
  {width = 90, height = 40},
}
local placed, height = ns.CategoryPacking:Pack(blocks, 300, 10, 8)
assert(#placed == 3)
assert(placed[1].x == 0 and placed[1].y == 0)
assert(placed[2].x == 130 and placed[2].y == 0)
assert(placed[3].x == 0)
assert(height >= 78)

placed, height = ns.CategoryPacking:Pack(blocks, 100, 10, 8)
assert(#placed == 3)
assert(height > 128)
print('Category packing tests passed.')
