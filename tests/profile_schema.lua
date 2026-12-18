local ns = {}
assert(loadfile('Core/Profiles/ProfileSchema.lua'))('ArmoryPrototype', ns)
local Schema = ns.ProfileSchema

assert(Schema:ValidName('  Custom Profile  ') == 'Custom Profile')
assert(Schema:ValidName('') == nil)
assert(Schema:ValidName(string.rep('x', 65)) == nil)

local source = {
  settings = {
    theme = 'modernarmory',
    settingsPage = 'Inventory',
    enhancedQoLPlus = true,
    qolSellGrey = true,
  },
  inventoryCache = {},
  bankCache = {},
  whispers = {history = {'item'}},
  retained = {value = 1},
}
local copy = Schema:DeepCopy(source)
copy.retained.value = 2
assert(source.retained.value == 1)

local sanitized = Schema:Sanitize(source)
assert(sanitized.inventoryCache == nil)
assert(sanitized.bankCache == nil)
assert(sanitized.enhancedQoLPlus == nil)
assert(sanitized.whispers.history == nil)
assert(sanitized.settings.settingsPage == nil)
assert(sanitized.settings.qolSellGrey == nil)
assert(sanitized.settings.theme == 'modernarmory')
assert(sanitized.retained.value == 1)

print('Profile schema tests passed.')
