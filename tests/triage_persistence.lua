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

print('Triage persistence tests passed.')
