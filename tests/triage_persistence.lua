local ns = {}
issecretvalue = function(value) return value == 'secret' end
ArmoryPrototypeDB = {}

assert(loadfile('Modules/Bags/Triage/TriagePersistence.lua'))('ArmoryPrototype', ns)
local Persistence = ns.TriagePersistence
local db = Persistence:EnsureDB()

assert(db.schema == 2)
assert(db.manual and db.protected and db.notes)
assert(db.questCache.associations and db.professionCache.characters)
assert(db.collectionCache.items and db.economyCache.estimates)

assert(Persistence:GetItemKey({identity = 'g:test'}) == 'g:test')
assert(Persistence:GetItemKey({guid = 'GUID'}) == 'guid:GUID')
assert(Persistence:GetItemKey({link = 'item:123'}) == 'link:item:123')
assert(Persistence:GetItemKey({id = 123}) == 'id:123')
assert(Persistence:GetItemKey({id = 'secret'}) == nil)

assert(loadfile('Modules/Bags/Triage.lua'))('ArmoryPrototype', ns)
db.preferences.retained = 'unknown preference'
db.notes['id:123'] = 'Keep this note'
assert(ns.Triage:SetPreference('tooltipVerbosity', 'expanded'))
assert(ns.Triage:SetPreference('tooltipDetailedShift', false))
assert(ns.Triage:SetPreference('tooltipLocation', 'armory'))
assert(ns.Triage:SetPreference('tooltipVendorValue', false))
local reloaded = {}
assert(loadfile('Modules/Bags/Triage/TriagePersistence.lua'))('ArmoryPrototype', reloaded)
assert(loadfile('Modules/Bags/Triage.lua'))('ArmoryPrototype', reloaded)
local preferences = reloaded.Triage:GetPreferences()
assert(preferences == db.preferences and preferences.tooltipVerbosity == 'expanded')
assert(not preferences.tooltipDetailedShift and not preferences.tooltipVendorValue)
assert(preferences.tooltipLocation == 'armory')
assert(preferences.retained == 'unknown preference' and db.notes['id:123'] == 'Keep this note',
    'preference reload must preserve unknown fields and personal notes')
assert(reloaded.Triage:SetPreference('tooltipVerbosity', 'compact'))
assert(db.preferences.tooltipVerbosity == 'compact')

print('Triage persistence tests passed.')
