local namespace = {}
local frames = {}
local itemData = {
    [100] = {
        name = 'Stormblade', itemType = 'Weapon', itemSubType = 'Sword',
        quality = 4, itemLevel = 80, equipSlot = 'INVTYPE_WEAPON',
        classID = 2, subclassID = 7, bindType = 1, expansionID = 11,
        isCraftingReagent = false,
    },
    [101] = {
        name = 'Healing Potion', itemType = 'Consumable', itemSubType = 'Potion',
        quality = 1, itemLevel = 1, equipSlot = '', classID = 0, subclassID = 1,
        bindType = 0, expansionID = 10, isCraftingReagent = false,
    },
    [102] = {
        name = 'Wild Herb', itemType = 'Trade Goods', itemSubType = 'Herb',
        quality = 2, itemLevel = 1, equipSlot = '', classID = 7, subclassID = 9,
        bindType = 0, expansionID = 11, isCraftingReagent = true,
    },
    [103] = {
        name = 'Adapter Ore', itemType = 'Trade Goods', itemSubType = 'Ore',
        quality = 3, itemLevel = 1, equipSlot = '', classID = 7, subclassID = 7,
        bindType = 0, expansionID = 11, isCraftingReagent = true,
    },
}

issecretvalue = function(value) return value == 'secret' end
Enum = {ItemClass = {Consumable = 0, Weapon = 2, Armor = 4}}
local function itemID(reference)
    if type(reference) == 'number' then return reference end
    if type(reference) == 'string' then
        return tonumber(reference:match('item:(%d+)'))
    end
end
C_Item = {
    GetItemInfoInstant = function(reference)
        local id = itemID(reference)
        local data = itemData[id]
        if not data then return id end
        return id, data.itemType, data.itemSubType, data.equipSlot, 1,
            data.classID, data.subclassID
    end,
    GetItemInfo = function(reference)
        local id = itemID(reference)
        local data = itemData[id]
        if not data then return nil end
        local itemLevel = data.itemLevel
        if type(reference) == 'string' and reference:find(':2|h', 1, true) then
            itemLevel = itemLevel + 2
        end
        return data.name, type(reference) == 'string' and reference or ('item:' .. id),
            data.quality, itemLevel, 1, data.itemType, data.itemSubType, 20,
            data.equipSlot, 1, 25, data.classID, data.subclassID, data.bindType,
            data.expansionID, nil, data.isCraftingReagent
    end,
    RequestLoadItemDataByID = function(id)
        frames.requests = (frames.requests or 0) + 1
        frames.lastRequest = id
    end,
}
CreateFrame = function()
    local frame = {}
    function frame:RegisterEvent(event) self.events = self.events or {}; self.events[event] = true end
    function frame:SetScript(name, callback) self[name] = callback end
    frames[#frames + 1] = frame
    return frame
end

local chunk = assert(loadfile('Core/Items/ItemClassification.lua'))
chunk('ArmoryPrototype', namespace)
local classification = namespace.ItemClassification

local weapon = assert(classification:GetItemFacts(100))
assert(weapon.itemID == 100 and weapon.itemName == 'Stormblade')
assert(weapon.quality == 4 and weapon.itemLevel == 80)
assert(weapon.classID == 2 and weapon.isEquipment == true and weapon.isConsumable == false)
assert(weapon.expansionID == 11 and weapon.bindType == 1)
assert(weapon.metadataComplete == true)

local potion = assert(classification:GetItemFacts(101))
assert(potion.isConsumable == true and potion.isEquipment == false)
local herb = assert(classification:GetItemFacts(102))
assert(herb.isCraftingReagent == true and herb.classID == 7)

local adapterCalls = 0
namespace.ItemAPI = {
    GetItemInfoInstant = function(_, id)
        adapterCalls = adapterCalls + 1
        return {classID = 7, subclassID = 7}
    end,
    GetItemInfo = function(_, id)
        adapterCalls = adapterCalls + 1
        local data = itemData[id]
        return {
            name = data.name, link = 'item:' .. id, quality = data.quality,
            itemLevel = data.itemLevel, className = data.itemType,
            subclassName = data.itemSubType, equipLoc = data.equipSlot,
            classID = data.classID, subclassID = data.subclassID,
            bindType = data.bindType, expansionID = data.expansionID,
        }
    end,
}
local adapterFacts = assert(classification:GetItemFacts(103))
assert(adapterCalls == 2 and adapterFacts.itemName == 'Adapter Ore')
assert(adapterFacts.isCraftingReagent == true,
    'the Retail adapter must supplement its omitted crafting-reagent field')
namespace.ItemAPI = nil

local firstLink = '|cffa335ee|Hitem:100:0:1|h[Stormblade]|h|r'
local secondLink = '|cffa335ee|Hitem:100:0:2|h[Stormblade]|h|r'
local firstInstance = assert(classification:GetItemFacts(firstLink))
local secondInstance = assert(classification:GetItemFacts(secondLink))
assert(firstInstance.itemLink == firstLink and firstInstance.itemLevel == 80)
assert(secondInstance.itemLink == secondLink and secondInstance.itemLevel == 82)

weapon.itemName = 'Changed by consumer'
assert(classification:GetItemFacts(100).itemName == 'Stormblade',
    'returned facts must not mutate the cached record')

local missing = assert(classification:GetItemFacts(999))
assert(missing.itemID == 999 and missing.metadataComplete == false)
assert(missing.itemName == nil and missing.quality == nil)
assert(frames.requests == 1 and frames.lastRequest == 999)
assert(classification:GetItemFacts(999).metadataComplete == false)
local missingLink = '|Hitem:999::::::::|h[Unknown]|h'
local linkedMissing = assert(classification:GetItemFacts(missingLink))
assert(linkedMissing.itemID == 999 and linkedMissing.itemLink == missingLink)
assert(frames.requests == 1, 'cached partial metadata must not cause repeated requests')

itemData[999] = {
    name = 'Loaded Item', itemType = 'Armor', itemSubType = 'Plate',
    quality = 3, itemLevel = 70, equipSlot = 'INVTYPE_CHEST',
    classID = 4, subclassID = 4, bindType = 1, expansionID = 11,
    isCraftingReagent = false,
}
frames[1].OnEvent(frames[1], 'GET_ITEM_INFO_RECEIVED', 999, true)
local loaded = assert(classification:GetItemFacts(999))
assert(loaded.metadataComplete and loaded.itemName == 'Loaded Item')
assert(loaded.isEquipment == true and loaded.quality == 3)

local invalid, reason = classification:GetItemFacts('not-an-item')
assert(invalid == nil and reason == 'invalid-item-reference')
assert(classification:GetItemFacts({}) == nil)
assert(classification:GetItemFacts({link = 'not-an-item'}) == nil)
assert(classification:Refresh(100) == true)
assert(frames.lastRequest == 100)

print('Item classification tests passed')
