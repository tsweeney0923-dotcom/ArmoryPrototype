-- Shared, decision-neutral item metadata and classification facts.
local _, ns = ...

ns.ItemClassification = ns.ItemClassification or {}
local Classification = ns.ItemClassification

local MAX_CACHE_ENTRIES = 2048
local MAX_PENDING_REQUESTS = 2048

Classification.cache = Classification.cache or {}
Classification.cacheSize = Classification.cacheSize or 0
Classification.pending = Classification.pending or {}
Classification.pendingCount = Classification.pendingCount or 0

local function secret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value) == true
end

local function safeNumber(value)
    if secret(value) or type(value) ~= 'number' or value ~= value
        or value == math.huge or value == -math.huge then
        return nil
    end
    return value
end

local function safeString(value)
    if secret(value) or type(value) ~= 'string' or value == '' then return nil end
    return value
end

local function safeBoolean(value)
    if secret(value) or type(value) ~= 'boolean' then return nil end
    return value
end

local function validItemID(value)
    local itemID = safeNumber(value)
    if itemID and itemID > 0 and itemID % 1 == 0 then return itemID end
    return nil
end

local toyLookupErrorReported = false
local function isToy(itemID)
    if not C_ToyBox or type(C_ToyBox.GetToyInfo) ~= 'function' then return nil end
    local ok, toyID = pcall(C_ToyBox.GetToyInfo, itemID)
    if not ok then
        if not toyLookupErrorReported then
            toyLookupErrorReported = true
            print('Armory: Could not read toy information: ' .. tostring(toyID))
        end
        return nil
    end
    if validItemID(toyID) == itemID then return true end
    return nil
end

local function validItemLink(value)
    local link = safeString(value)
    if link and (link:match('^item:') or link:find('|Hitem:', 1, true)) then
        return link
    end
    return nil
end

local function itemIDFromLink(itemLink)
    if not itemLink then return nil end
    local digits = itemLink:match('^item:(%d+)') or itemLink:match('|Hitem:(%d+)')
    return digits and validItemID(tonumber(digits)) or nil
end

local function readReference(reference)
    local itemID, itemLink
    if type(reference) == 'table' then
        itemID = validItemID(reference.id) or validItemID(reference.itemID)
        itemLink = validItemLink(reference.link) or validItemLink(reference.itemLink)
            or validItemLink(reference.hyperlink)
        itemID = itemID or itemIDFromLink(itemLink)
    elseif type(reference) == 'number' then
        itemID = validItemID(reference)
    elseif type(reference) == 'string' and not secret(reference)
        and (reference:match('^item:') or reference:find('|Hitem:', 1, true)) then
        itemLink = reference
        itemID = itemIDFromLink(itemLink)
    else
        return nil
    end

    if not itemID and not itemLink then return nil end
    return itemID, itemLink
end

local function getLookupKey(itemID, itemLink)
    if itemLink then return itemLink end
    return itemID
end

local function cacheKey(itemID, itemLink)
    if itemLink then return 'link:' .. itemLink end
    return itemID and ('id:' .. tostring(itemID)) or nil
end

local function readInstant(lookup)
    local itemAPI = ns.ItemAPI
    if itemAPI and type(itemAPI.GetItemInfoInstant) == 'function' then
        local ok, info = pcall(itemAPI.GetItemInfoInstant, itemAPI, lookup)
        if ok and type(info) == 'table' then
            return {
                itemID = validItemID(info.itemID) or validItemID(lookup),
                itemType = safeString(info.itemType),
                itemSubType = safeString(info.itemSubType),
                equipSlot = safeString(info.equipSlot),
                classID = safeNumber(info.classID),
                subclassID = safeNumber(info.subclassID),
            }
        end
    end
    local api = C_Item
    local fn = api and api.GetItemInfoInstant or GetItemInfoInstant
    if type(fn) ~= 'function' then return nil end
    local ok, resolvedID, itemType, itemSubType, equipSlot, _, classID, subclassID =
        pcall(fn, lookup)
    if not ok then return nil end
    return {
        itemID = validItemID(resolvedID),
        itemType = safeString(itemType),
        itemSubType = safeString(itemSubType),
        equipSlot = safeString(equipSlot),
        classID = safeNumber(classID),
        subclassID = safeNumber(subclassID),
    }
end

local function readFullInfo(lookup)
    local itemAPI = ns.ItemAPI
    if itemAPI and type(itemAPI.GetItemInfo) == 'function' then
        local ok, info = pcall(itemAPI.GetItemInfo, itemAPI, lookup)
        if ok and type(info) == 'table' then
            local facts = {
                itemName = safeString(info.name),
                itemLink = safeString(info.link),
                quality = safeNumber(info.quality),
                itemLevel = safeNumber(info.itemLevel),
                itemType = safeString(info.className),
                itemSubType = safeString(info.subclassName),
                equipSlot = safeString(info.equipLoc),
                classID = safeNumber(info.classID),
                subclassID = safeNumber(info.subclassID),
                bindType = safeNumber(info.bindType),
                expansionID = safeNumber(info.expansionID),
                isCraftingReagent = safeBoolean(info.isCraftingReagent),
            }
            if facts.isCraftingReagent == nil then
                local api = C_Item
                local fn = api and api.GetItemInfo or GetItemInfo
                if type(fn) == 'function' then
                    local values = {pcall(fn, lookup)}
                    if values[1] then facts.isCraftingReagent = safeBoolean(values[18]) end
                end
            end
            return facts
        end
    end

    local api = C_Item
    local fn = api and api.GetItemInfo or GetItemInfo
    if type(fn) ~= 'function' then return nil end
    local values = {pcall(fn, lookup)}
    if not values[1] then return nil end
    return {
        itemName = safeString(values[2]),
        itemLink = safeString(values[3]),
        quality = safeNumber(values[4]),
        itemLevel = safeNumber(values[5]),
        itemType = safeString(values[7]) or safeString(values[8]),
        itemSubType = safeString(values[8]),
        equipSlot = safeString(values[10]),
        classID = safeNumber(values[13]),
        subclassID = safeNumber(values[14]),
        bindType = safeNumber(values[15]),
        expansionID = safeNumber(values[16]),
        isCraftingReagent = safeBoolean(values[18]),
    }
end

local function requestMetadata(itemID)
    if not itemID or Classification.pending[itemID]
        or Classification.pendingCount >= MAX_PENDING_REQUESTS then
        return
    end
    local api = C_Item
    if not api or type(api.RequestLoadItemDataByID) ~= 'function' then return end
    local ok = pcall(api.RequestLoadItemDataByID, itemID)
    if ok then
        Classification.pending[itemID] = true
        Classification.pendingCount = Classification.pendingCount + 1
    end
end

local function copyFacts(facts)
    local copy = {}
    for key, value in pairs(facts) do copy[key] = value end
    return copy
end

local function clearCache()
    Classification.cache = {}
    Classification.cacheSize = 0
end

local function clearPending(itemID)
    if itemID and Classification.pending[itemID] then
        Classification.pending[itemID] = nil
        Classification.pendingCount = math.max(0, Classification.pendingCount - 1)
    end
end

local function resolveItemID(itemID, itemLink)
    if itemID or not itemLink then return itemID end
    local instant = readInstant(itemLink)
    return instant and instant.itemID or nil
end

function Classification:Invalidate(reference)
    if reference == nil then
        clearCache()
        return true
    end
    local itemID, itemLink = readReference(reference)
    if not itemID and not itemLink then return false end
    if itemID and not itemLink then
        for key, facts in pairs(self.cache) do
            if facts.itemID == itemID then
                self.cache[key] = nil
                self.cacheSize = math.max(0, self.cacheSize - 1)
            end
        end
    else
        local key = cacheKey(itemID, itemLink)
        if key and self.cache[key] then
            self.cache[key] = nil
            self.cacheSize = math.max(0, self.cacheSize - 1)
        end
    end
    local resolvedID = resolveItemID(itemID, itemLink)
    clearPending(resolvedID)
    return true, resolvedID
end

function Classification:Refresh(reference)
    local itemID, itemLink = readReference(reference)
    if not itemID and not itemLink then return false end
    local _, resolvedID = self:Invalidate(reference)
    itemID = resolvedID or itemID
    requestMetadata(itemID)
    return true
end

function Classification:GetItemFacts(reference, forceRefresh)
    local itemID, itemLink = readReference(reference)
    if not itemID and not itemLink then return nil, 'invalid-item-reference' end

    local key = cacheKey(itemID, itemLink)
    if forceRefresh then self:Invalidate(reference) end
    if key and not forceRefresh and self.cache[key] then
        local cached = copyFacts(self.cache[key])
        if cached.itemName == nil and type(reference) == 'table' then
            cached.itemName = safeString(reference.name)
        end
        if cached.quality == nil and type(reference) == 'table' then
            cached.quality = safeNumber(reference.quality)
        end
        return cached
    end

    local lookup = getLookupKey(itemID, itemLink)
    local instant = readInstant(lookup) or {}
    itemID = itemID or validItemID(instant.itemID)
    if not itemID then return nil, 'item-id-unavailable' end
    key = cacheKey(itemID, itemLink)

    local full = readFullInfo(lookup) or {}
    local classID = full.classID or instant.classID
    local subclassID = full.subclassID or instant.subclassID
    local className = full.itemType or instant.itemType
    local subclassName = full.itemSubType or instant.itemSubType
    local equipSlot = full.equipSlot or instant.equipSlot
    local itemClass = Enum and Enum.ItemClass or {}
    local weaponClass = type(itemClass.Weapon) == 'number' and itemClass.Weapon or 2
    local armorClass = type(itemClass.Armor) == 'number' and itemClass.Armor or 4
    local consumableClass = type(itemClass.Consumable) == 'number' and itemClass.Consumable or 0
    local isConsumable, isEquipment
    if type(classID) == 'number' then
        isConsumable = classID == consumableClass
        isEquipment = classID == weaponClass or classID == armorClass
    end
    local facts = {
        itemID = itemID,
        itemLink = itemLink or full.itemLink,
        itemName = full.itemName,
        quality = full.quality,
        itemLevel = full.itemLevel,
        classID = classID,
        subclassID = subclassID,
        itemType = className,
        itemSubType = subclassName,
        equipSlot = equipSlot,
        bindType = full.bindType,
        expansionID = full.expansionID,
        isCraftingReagent = full.isCraftingReagent,
        isToy = isToy(itemID),
        isConsumable = isConsumable,
        isEquipment = isEquipment,
        metadataComplete = type(full.itemName) == 'string'
            and type(full.quality) == 'number' and type(classID) == 'number',
    }
    if facts.itemName == nil and type(reference) == 'table' then
        facts.itemName = safeString(reference.name)
    end
    if facts.quality == nil and type(reference) == 'table' then
        facts.quality = safeNumber(reference.quality)
    end

    if not facts.metadataComplete then requestMetadata(itemID) end
    if key and (facts.metadataComplete or type(classID) == 'number') then
        local cachedFacts = copyFacts(facts)
        cachedFacts.itemName = full.itemName
        cachedFacts.quality = full.quality
        if self.cacheSize >= MAX_CACHE_ENTRIES then clearCache() end
        self.cache[key] = cachedFacts
        self.cacheSize = self.cacheSize + 1
    end
    return copyFacts(facts)
end

local metadataEvents = type(CreateFrame) == 'function' and CreateFrame('Frame')
if metadataEvents and type(metadataEvents.RegisterEvent) == 'function'
    and type(metadataEvents.SetScript) == 'function' then
    metadataEvents:RegisterEvent('GET_ITEM_INFO_RECEIVED')
    metadataEvents:RegisterEvent('ITEM_DATA_LOAD_RESULT')
    metadataEvents:SetScript('OnEvent', function(_, _, itemID)
        itemID = safeNumber(itemID)
        if itemID then
            for key, facts in pairs(Classification.cache) do
                if facts.itemID == itemID then
                    Classification.cache[key] = nil
                    Classification.cacheSize = math.max(0, Classification.cacheSize - 1)
                end
            end
            clearPending(itemID)
        end
    end)
end
