local ui = assert(loadfile('tests/helpers/ui_mock.lua'))()()
local supported = {
    'Modules/Bags/Triage.lua',
    'Modules/Bags/Triage/TriagePersistence.lua',
    'Modules/Bags/Triage/TriageValuation.lua',
    'Modules/Bags/Triage/TriageExplanation.lua',
    'Core/UI/ItemTooltipPresenter.lua',
}
for _, path in ipairs(supported) do
    assert(io.open(path, 'r'), 'Triage source must remain supported: ' .. path)
end
local toc = assert(io.open('ArmoryPrototype.toc', 'r'))
local tocText = toc:read('*a')
toc:close()
assert(tocText:find('Modules\\Bags\\Triage.lua', 1, true),
    'TOC must retain Triage')
assert(tocText:find('Modules\\Bags\\Triage\\TriagePersistence.lua', 1, true),
    'TOC must retain Triage persistence')
local history = {manual = {['id:123'] = 'KEEP'}, protected = {['id:123'] = true},
    notes = {['id:123'] = 'Preserved'}, preferences = {tooltipVerbosity = 'expanded'},
    unknown = {retained = true}}
local profileHistory = {unknown = 'retained'}
local layout = {viewMode = 'triage', unknown = 'retained'}
ArmoryPrototypeDB = {triage = history, profiles = {Archive = {triage = profileHistory}},
    inventoryUI = {mode = 'triage', profileLayouts = {Archive = layout}}}
local ns = {}
assert(loadfile('Core/Settings.lua'))('ArmoryPrototype', ns)
ns.InitSettings()
ns.ApplySettingsSnapshot({theme = 'modernarmory'})
ns.ProfileManager = {GetActiveProfileName = function() return 'Archive' end}
assert(loadfile('Modules/Bags/InventoryCategories.lua'))('ArmoryPrototype', ns)
assert(loadfile('Modules/Bags/CategoryEngine.lua'))('ArmoryPrototype', ns)
assert(ns.InventoryCategories:GetViewMode() == 'category',
    'retired view selections must fall back to Categories without a destructive migration')
assert(ArmoryPrototypeDB.triage == history and history.manual['id:123'] == 'KEEP'
    and history.protected['id:123'] and history.notes['id:123'] == 'Preserved'
    and history.preferences.tooltipVerbosity == 'expanded' and history.unknown.retained)
assert(ArmoryPrototypeDB.profiles.Archive.triage == profileHistory
    and layout.viewMode == 'triage' and layout.unknown == 'retained')
assert(loadfile('Modules/Bags/Triage/TriagePersistence.lua'))('ArmoryPrototype', ns)
assert(loadfile('Modules/Bags/Triage.lua'))('ArmoryPrototype', ns)
assert(ns.Triage and ns.Triage.CanAutoVendor)
assert(ns.Triage:CanAutoVendor({id=456,quality=0,isLocked=false,hasNoValue=false})
    == true, 'verified unprotected grey item remains vendor eligible')
assert(ns.Triage:CanAutoVendor({id=123,quality=0,isLocked=true,hasNoValue=false})
    == false, 'locked item must not be vendor eligible')
assert(ns.Triage:CanAutoVendor({id=123,quality=nil,isLocked=false,hasNoValue=false})
    == false, 'unknown quality must not be vendor eligible')
print('Triage support and historical-data preservation tests passed.')
