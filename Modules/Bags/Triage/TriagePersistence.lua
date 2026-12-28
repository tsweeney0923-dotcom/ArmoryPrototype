-- Triage SavedVariables and item-key persistence boundary.
local _, ns = ...

ns.TriagePersistence = ns.TriagePersistence or {}
local Persistence = ns.TriagePersistence

local function secret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value) == true
end

function Persistence:EnsureDB()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    ArmoryPrototypeDB.triage = ArmoryPrototypeDB.triage or {}
    local cfg = ArmoryPrototypeDB.triage
    cfg.schema = cfg.schema or 2
    cfg.manual = cfg.manual or {}
    cfg.protected = cfg.protected or {}
    cfg.notes = cfg.notes or {}
    cfg.preferences = cfg.preferences or {}
    cfg.decisions = cfg.decisions or {}
    cfg.questCache = cfg.questCache or {schema = 1, associations = {}, verified = {}, zones = {}}
    cfg.questCache.associations = cfg.questCache.associations or {}
    cfg.questCache.verified = cfg.questCache.verified or {}
    cfg.questCache.zones = cfg.questCache.zones or {}
    cfg.professionCache = cfg.professionCache or {schema = 1, characters = {}}
    cfg.professionCache.characters = cfg.professionCache.characters or {}
    cfg.professionCache.itemIndex = cfg.professionCache.itemIndex or {}
    cfg.collectionCache = cfg.collectionCache or {schema = 1, items = {}}
    cfg.collectionCache.items = cfg.collectionCache.items or {}
    cfg.economyCache = cfg.economyCache or {schema = 1, estimates = {}}
    cfg.economyCache.estimates = cfg.economyCache.estimates or {}
    cfg.reservations = cfg.reservations or {}
    cfg.accountCountCache = cfg.accountCountCache or {signature = nil, items = {}}
    cfg.accountCountCache.items = cfg.accountCountCache.items or {}
    cfg.equipmentSetCache = cfg.equipmentSetCache or {signature = nil, setIDs = {}, complete = false}
    cfg.equipmentSetCache.setIDs = cfg.equipmentSetCache.setIDs or {}
    return cfg
end

function Persistence:GetItemKey(item)
    if not item then return nil end
    if type(item.identity) == 'string' and not secret(item.identity) then return item.identity end
    if type(item.guid) == 'string' and not secret(item.guid) then return 'guid:' .. item.guid end
    if type(item.link) == 'string' and not secret(item.link) then return 'link:' .. item.link end
    if type(item.id) == 'number' and not secret(item.id) then return 'id:' .. tostring(item.id) end
    return nil
end
