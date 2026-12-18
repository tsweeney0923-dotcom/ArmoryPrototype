local ns = {}
issecretvalue = function(value) return value == 'secret' end

C_Item = {
  GetItemInfo = function(key)
    if key == 'junk-link' then
      return 'Junk', 'junk-link', 0, 1, 0, 'Miscellaneous', nil, 20, nil, nil, 250
    end
    if key == 123 then
      return 'Item', nil, 1, 1, 0, 'Miscellaneous', nil, 20, nil, nil, 500
    end
    return nil
  end,
  RequestLoadItemDataByID = function(id)
    return true
  end,
}
GetItemInfo = nil

assert(loadfile('Core/Compatibility/ItemAPI.lua'))('ArmoryPrototype', ns)
assert(loadfile('Core/Values/ItemValue.lua'))('ArmoryPrototype', ns)

assert(ns.ItemAPI:GetVendorPrice({link = 'junk-link'}) == 250)
assert(ns.ItemAPI:GetVendorPrice({id = 123}) == 500)
assert(ns.ItemValue:GetVendorPrice({id = 123, count = 5}) == 500)
assert(ns.ItemValue:GetStackValue({id = 123, count = 5}) == 2500)
assert(ns.ItemValue:GetStackValue({id = 999, count = 5}) == nil)

ns.ItemValue:ClearCache()
local total, incomplete = ns.ItemValue:GetSellableJunkValue({
  {id = 123, count = 2, quality = 0},
  {id = 999, count = 3, quality = 0},
})
assert(total == 1000)
assert(incomplete == true)

print('Shared item value tests passed.')
