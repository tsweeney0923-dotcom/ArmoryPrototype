local ui = assert(loadfile('tests/helpers/ui_mock.lua'))()()
local retired = {
    'Modules/Bags/Triage.lua',
    'Modules/Bags/Triage/TriagePersistence.lua',
    'Modules/Bags/Triage/TriageValuation.lua',
    'Modules/Bags/Triage/TriageExplanation.lua',
    'Core/UI/ItemTooltipPresenter.lua',
}
for _, path in ipairs(retired) do
    assert(not io.open(path, 'r'), 'retired Triage source must not remain: ' .. path)
end
local toc = assert(io.open('ArmoryPrototype.toc', 'r'))
for line in toc:lines() do
    if line:match('%.lua$') and not line:match('^##') then
        local path = line:gsub('\\', '/')
        local source = assert(io.open(path, 'r'))
        local text = source:read('*a')
        source:close()
        assert(not text:find('ns%.Triage') and not text:find('ns%.ItemTooltipPresenter')
            and not text:find('Obsidian Triage', 1, true),
            'active module must not retain Triage consumers: ' .. path)
    end
end
toc:close()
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
assert(not ns.Triage and not ns.ItemTooltipPresenter)
print('Triage retirement and historical-data preservation tests passed.')
