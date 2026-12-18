local _, ns = ...
ns.BankData = ns.BankData or {}
local BankData = ns.BankData

local bankFrameOpen = false
local captureQueued = false
local captureAllQueued = false
local queuedBankTypes = {}
local lastReportedFailures = {}
local hookedBankFrame
local MAX_CONTAINER_SLOTS = 1000

local function isSecret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value) == true
end

local function isInteger(value)
    return type(value) == 'number' and value == value and value % 1 == 0
end

local function isValidCharacterKey(key)
    if isSecret(key) then
        return false
    end
    if type(key) ~= 'string' or key == ''
        or key:match('^Unknown%-') or key:match('%-Unknown$') then
        return false
    end
    local name, realm = key:match('^([^%-]+)%-(.+)$')
    return name ~= nil and realm ~= nil
end

local function getCache()
    if type(ArmoryPrototypeDB) ~= 'table' then
        ArmoryPrototypeDB = {}
    end

    local cache = ArmoryPrototypeDB.inventoryCache
    if type(cache) ~= 'table' then
        cache = {schema = 1, characters = {}}
        ArmoryPrototypeDB.inventoryCache = cache
    end

    cache.schema = cache.schema or 1
    cache.revision = type(cache.revision) == 'number' and cache.revision or 0
    if type(cache.characters) ~= 'table' then
        cache.characters = {}
    end
    return cache
end

local function getBankTypes()
    local bankTypes = Enum and Enum.BankType
    if type(bankTypes) ~= 'table' then
        return {}
    end

    local result = {}
    if bankTypes.Character ~= nil and not isSecret(bankTypes.Character) then
        result[#result + 1] = {id = bankTypes.Character, name = 'Character'}
    end
    if bankTypes.Account ~= nil and not isSecret(bankTypes.Account) then
        result[#result + 1] = {id = bankTypes.Account, name = 'Account'}
    end
    return result
end

local function getBankTypeName(bankType)
    if isSecret(bankType) then
        return nil
    end
    if type(bankType) ~= 'number' then
        return nil
    end

    for _, entry in ipairs(getBankTypes()) do
        if bankType == entry.id then
            return entry.name
        end
    end
    return nil
end

local function getCharacterKey()
    local inventoryData = ns.InventoryData
    if inventoryData and type(inventoryData.GetKey) == 'function' then
        local ok, key = pcall(inventoryData.GetKey, inventoryData)
        if ok and isValidCharacterKey(key) then
            return key
        end
    end

    if type(UnitFullName) ~= 'function' or type(GetRealmName) ~= 'function' then
        return nil
    end

    local name, realm = UnitFullName('player')
    if isSecret(name) or isSecret(realm) then
        return nil
    end
    if type(name) ~= 'string' or name == '' then
        return nil
    end
    if type(realm) ~= 'string' or realm == '' then
        realm = GetRealmName()
    end
    if isSecret(realm) or type(realm) ~= 'string' or realm == '' then
        return nil
    end
    local key = name .. '-' .. realm
    return isValidCharacterKey(key) and key or nil
end

local function getDenseArrayCount(values, listName)
    if isSecret(values) or type(values) ~= 'table' then
        return nil, 'tab-' .. listName .. '-list-unavailable'
    end

    local count, highestIndex = 0, 0
    for index, value in pairs(values) do
        if isSecret(index) or not isInteger(index) or index < 1 then
            return nil, 'invalid-tab-' .. listName .. '-index'
        end
        if isSecret(value) then
            return nil, 'restricted-tab-' .. listName .. '-entry'
        end
        count = count + 1
        highestIndex = math.max(highestIndex, index)
    end

    if count ~= highestIndex then
        return nil, 'sparse-tab-' .. listName .. '-list'
    end
    return count
end

local function fetchPurchasedTabCount(bankType)
    local bankAPI = C_Bank
    if type(bankAPI) ~= 'table' then
        return nil, 'bank-api-unavailable'
    end

    local fetchCount = bankAPI.FetchNumPurchasedBankTabs
    if fetchCount == nil then
        return nil
    end
    if type(fetchCount) ~= 'function' then
        return nil, 'tab-count-api-unavailable'
    end

    local ok, count = pcall(fetchCount, bankType)
    if not ok then
        return nil, 'tab-count-request-failed'
    end
    if isSecret(count) or not isInteger(count) or count < 0 then
        return nil, 'invalid-or-restricted-tab-count'
    end
    return count
end

local function fetchTabIDs(bankType)
    local bankAPI = C_Bank
    if type(bankAPI) ~= 'table' then
        return nil, 'bank-api-unavailable'
    end

    local fetchIDs = bankAPI.FetchPurchasedBankTabIDs
    if type(fetchIDs) == 'function' then
        local ok, tabIDs = pcall(fetchIDs, bankType)
        if not ok then
            return nil, 'tab-list-request-failed'
        end
        if isSecret(tabIDs) then
            return nil, 'restricted-tab-list'
        end
        if type(tabIDs) ~= 'table' then
            return nil, 'tab-list-unavailable'
        end
        return tabIDs
    end

    local fetchData = bankAPI.FetchPurchasedBankTabData
    if type(fetchData) ~= 'function' then
        return nil, 'tab-list-api-unavailable'
    end

    local ok, tabData = pcall(fetchData, bankType)
    if not ok then
        return nil, 'tab-list-request-failed'
    end
    if isSecret(tabData) then
        return nil, 'restricted-tab-list'
    end
    if type(tabData) ~= 'table' then
        return nil, 'tab-list-unavailable'
    end

    local tabCount, arrayReason = getDenseArrayCount(tabData, 'data')
    if tabCount == nil then
        return nil, arrayReason
    end

    local tabIDs = {}
    for index = 1, tabCount do
        local tab = tabData[index]
        if isSecret(tab) or type(tab) ~= 'table' then
            return nil, 'restricted-tab-data'
        end
        local id = tab.ID
        if isSecret(id) then
            return nil, 'restricted-tab-id'
        end
        if id == nil then
            return nil, 'tab-id-unavailable'
        end
        tabIDs[#tabIDs + 1] = id
    end
    return tabIDs
end

local function fetchTabData(bankType)
   local bankAPI = C_Bank
   if type(bankAPI) ~= 'table' or type(bankAPI.FetchPurchasedBankTabData) ~= 'function' then
       return nil
   end
   local ok, tabData = pcall(bankAPI.FetchPurchasedBankTabData, bankType)
   if not ok or isSecret(tabData) or type(tabData) ~= 'table' then
       return nil
   end
   local result = {}
   for index, tab in pairs(tabData) do
       if not isSecret(index) and isInteger(index) and not isSecret(tab)
           and type(tab) == 'table' then
           local id = tab.ID
           if not isSecret(id) and isInteger(id) then
               result[id] = {
                   name = not isSecret(tab.name) and tab.name or nil,
                   icon = not isSecret(tab.icon) and tab.icon or nil,
                   depositFlags = not isSecret(tab.depositFlags) and tab.depositFlags or nil
               }
           end
       end
   end
   return result
end

local function validateTabIDs(rawTabIDs, expectedCount)
    local tabCount, arrayReason = getDenseArrayCount(rawTabIDs, 'id')
    if tabCount == nil then
        return nil, arrayReason
    end

    local tabIDs, seen = {}, {}
    for index = 1, tabCount do
        local id = rawTabIDs[index]
        if isSecret(id) or not isInteger(id) then
            return nil, 'invalid-or-restricted-tab-id'
        end
        if seen[id] then
            return nil, 'duplicate-tab-id'
        end
        seen[id] = true
        tabIDs[index] = id
    end

    if expectedCount ~= nil and tabCount ~= expectedCount then
        return nil, 'purchased-tab-count-mismatch'
    end
    return tabIDs, tabCount
end

local function getItemMetadata(itemID)
    local itemAPI = C_Item
    local getItemInfo = itemAPI and itemAPI.GetItemInfo
    if type(getItemInfo) ~= 'function' and type(GetItemInfo) == 'function' then
        getItemInfo = GetItemInfo
    end
    if type(getItemInfo) ~= 'function' then
        return nil, 'item-info-api-unavailable'
    end

    local ok, name, link, quality, _, _, _, _, _, icon = pcall(getItemInfo, itemID)
    if not ok then
        return nil, 'item-info-request-failed'
    end
    return {name = name, link = link, quality = quality, icon = icon}
end

local function makeItemRecord(itemInfo, containerID, slot)
    if isSecret(itemInfo) or type(itemInfo) ~= 'table' then
        return nil, 'restricted-item-info'
    end

    local itemID = itemInfo.itemID
    local name = itemInfo.itemName
    local link = itemInfo.hyperlink
    local icon = itemInfo.iconFileID
    local count = itemInfo.stackCount
    local quality = itemInfo.quality

    if isSecret(itemID) or isSecret(name) or isSecret(link) or isSecret(icon)
        or isSecret(count) or isSecret(quality) then
        return nil, 'restricted-item-field'
    end
    if not isInteger(itemID) or itemID <= 0 then
        return nil, 'invalid-item-id'
    end
    if count == nil then
        return nil, 'stack-quantity-unavailable'
    end
    if not isInteger(count) or count <= 0 then
        return nil, 'invalid-stack-quantity'
    end

    if name == nil or link == nil or icon == nil or quality == nil then
        local metadata, reason = getItemMetadata(itemID)
        if not metadata then
            return nil, reason
        end
        if name == nil then name = metadata.name end
        if link == nil then link = metadata.link end
        if icon == nil then icon = metadata.icon end
        if quality == nil then quality = metadata.quality end
    end

    if isSecret(name) or isSecret(link) or isSecret(icon) or isSecret(quality) then
        return nil, 'restricted-item-metadata'
    end
    if type(name) ~= 'string' or name == '' then
        return nil, 'item-name-unavailable'
    end
    if type(link) ~= 'string' or link == '' then
        return nil, 'item-link-unavailable'
    end
    if type(icon) ~= 'number' or not isInteger(icon) then
        return nil, 'item-icon-unavailable'
    end
    if type(quality) ~= 'number' or not isInteger(quality) then
        return nil, 'item-quality-unavailable'
    end

    local bindStatus
    local warbound
    if type(C_Item) == 'table' and type(C_Item.IsItemBindToAccountUntilEquip) == 'function'
        and type(link) == 'string' then
        local ok, value = pcall(C_Item.IsItemBindToAccountUntilEquip, link)
        if ok and type(value) == 'boolean' and not isSecret(value) then
            warbound = value
            if value then bindStatus = 'WARBOUND' end
        end
    end
    local questItem
    local getItemInfo = C_Item and C_Item.GetItemInfo
    if type(getItemInfo) == 'function' then
        local ok, _, _, _, _, _, className = pcall(getItemInfo, itemID)
        if ok and not isSecret(className) and className == 'Quest' then
            questItem = true
        end
    end
    return {
        id = itemID,
        link = link,
        name = name,
        icon = icon,
        count = count,
        quality = quality,
        bindStatus = bindStatus,
        warbound = warbound,
        questItem = questItem,
        containerID = containerID,
        bankTabID = containerID,
        slot = slot
    }
end

local function buildSnapshot(bankType, bankTypeName)
    local containerAPI = C_Container
    if type(containerAPI) ~= 'table'
        or type(containerAPI.GetContainerNumSlots) ~= 'function'
        or type(containerAPI.GetContainerItemInfo) ~= 'function' then
        return nil, 'container-api-unavailable'
    end

    local expectedTabCount, countReason = fetchPurchasedTabCount(bankType)
    if countReason then
        return nil, countReason
    end

    local rawTabIDs, tabReason = fetchTabIDs(bankType)
    if not rawTabIDs then
        return nil, tabReason
    end
    local tabIDs, tabCountOrReason = validateTabIDs(rawTabIDs, expectedTabCount)
    if not tabIDs then
        return nil, tabCountOrReason
    end
    local tabCount = tabCountOrReason
    local tabData = fetchTabData(bankType) or {}

    local tabs, totalSlots = {}, 0
    for _, containerID in ipairs(tabIDs) do
        local ok, slotCount = pcall(containerAPI.GetContainerNumSlots, containerID)
        if not ok then
            return nil, 'slot-count-request-failed'
        end
        if isSecret(slotCount) or not isInteger(slotCount)
            or slotCount < 0 or slotCount > MAX_CONTAINER_SLOTS then
            return nil, 'invalid-or-restricted-slot-count'
        end

        totalSlots = totalSlots + slotCount
        local metadata = tabData[containerID] or {}
        local tab = {
            containerID = containerID,
            name = type(metadata.name) == 'string' and metadata.name or ('Bank Tab ' .. tostring(containerID)),
            icon = type(metadata.icon) == 'number' and metadata.icon or nil,
            depositFlags = metadata.depositFlags,
            size = slotCount,
            slots = {}
        }
        for slot = 1, slotCount do
            local itemOK, itemInfo = pcall(
                containerAPI.GetContainerItemInfo,
                containerID,
                slot
            )
            if not itemOK then
                return nil, 'slot-item-request-failed'
            end
            if isSecret(itemInfo) then
                return nil, 'restricted-slot-item-info'
            end
            if itemInfo ~= nil then
                local item, itemReason = makeItemRecord(itemInfo, containerID, slot)
                if not item then
                    return nil, itemReason
                end
                tab.slots[slot] = item
            end
        end
        tabs[containerID] = tab
    end

    if tabCount > 0 and totalSlots == 0 then
        return nil, 'no-bank-slots'
    end
    if type(time) ~= 'function' then
        return nil, 'timestamp-api-unavailable'
    end
    local capturedAt = time()
    if isSecret(capturedAt) or not isInteger(capturedAt) then
        return nil, 'timestamp-unavailable'
    end

    local snapshot = {
        bankType = bankTypeName,
        capturedAt = capturedAt,
        purchasedTabCount = tabCount,
        tabIDs = tabIDs,
        tabs = tabs
    }
    if bankTypeName == 'Account' and BankFrame and type(BankFrame.GetActiveBankType) == 'function'
        and type(C_Bank) == 'table' and type(C_Bank.DoesBankTypeSupportMoneyTransfer) == 'function'
        and type(C_Bank.FetchDepositedMoney) == 'function' then
        local activeOK, activeType = pcall(BankFrame.GetActiveBankType, BankFrame)
        if activeOK and not isSecret(activeType) and activeType == bankType then
            local supportedOK, supported = pcall(C_Bank.DoesBankTypeSupportMoneyTransfer, bankType)
            if supportedOK and not isSecret(supported) and supported == true then
                local moneyOK, money = pcall(C_Bank.FetchDepositedMoney, bankType)
                if moneyOK and not isSecret(money) and isInteger(money) and money >= 0 then
                    snapshot.money = money
                    snapshot.moneyCapturedAt = capturedAt
                end
            end
        end
    end
    return snapshot
end

function BankData:IsAccessible(bankType)
    local bankTypeName = getBankTypeName(bankType)
    if not bankTypeName then
        return false, 'unsupported-bank-type'
    end
    if not bankFrameOpen then
        return false, 'bank-closed'
    end
    if type(InCombatLockdown) == 'function' and InCombatLockdown() then
        return false, 'combat'
    end

    local bankAPI = C_Bank
    if type(bankAPI) ~= 'table' or type(bankAPI.CanViewBank) ~= 'function' then
        return false, 'bank-access-api-unavailable'
    end
    local ok, canView = pcall(bankAPI.CanViewBank, bankType)
    if not ok or isSecret(canView) or type(canView) ~= 'boolean' then
        return false, 'bank-access-unavailable'
    end
    if not canView then
        return false, 'bank-inaccessible'
    end
    return true
end

local function hasPopulatedBankSnapshot(snapshot)
    if isSecret(snapshot) then
        return true
    end
    if type(snapshot) ~= 'table' then
        return false
    end

    local purchasedTabCount = snapshot.purchasedTabCount
    if isSecret(purchasedTabCount) then
        return true
    end
    if type(purchasedTabCount) == 'number' and purchasedTabCount > 0 then
        return true
    end

    local tabIDs = snapshot.tabIDs
    if isSecret(tabIDs) then
        return true
    end
    if type(tabIDs) == 'table' then
        for tabID in pairs(tabIDs) do
            if isSecret(tabID) then
                return true
            end
            return true
        end
    elseif tabIDs ~= nil then
        return true
    end

    local tabs = snapshot.tabs
    if isSecret(tabs) then
        return true
    end
    if type(tabs) == 'table' then
        for tabID in pairs(tabs) do
            if isSecret(tabID) then
                return true
            end
            return true
        end
    elseif tabs ~= nil then
        return true
    end
    return false
end

function BankData:Capture(bankType)
    local bankTypeName = getBankTypeName(bankType)
    if not bankTypeName then
        return false, 'unsupported-bank-type'
    end

    local accessible, accessReason = self:IsAccessible(bankType)
    if not accessible then
        return false, accessReason
    end

    local snapshot, snapshotReason = buildSnapshot(bankType, bankTypeName)
    if not snapshot then
        return false, snapshotReason
    end

    local cache = getCache()
    local key
    local character
    local previousSnapshot
    if bankTypeName == 'Character' then
        key = getCharacterKey()
        if not isValidCharacterKey(key) then
            return false, 'character-key-unavailable'
        end
        local characters = cache.characters
        if isSecret(characters) or type(characters) ~= 'table' then
            return false, 'character-cache-unavailable'
        end
        character = characters[key]
        if isSecret(character) then
            return false, 'restricted-character-cache'
        end
        if type(character) == 'table' then
            previousSnapshot = character.bank
        end
    else
        previousSnapshot = cache.warbandBank
    end

    if bankTypeName == 'Account' and snapshot.money == nil
        and not isSecret(previousSnapshot) and type(previousSnapshot) == 'table' then
        local money = previousSnapshot.money
        local capturedAt = previousSnapshot.moneyCapturedAt
        if not isSecret(money) and isInteger(money) and money >= 0 then
            snapshot.money = money
            if not isSecret(capturedAt) and isInteger(capturedAt) then
                snapshot.moneyCapturedAt = capturedAt
            end
        end
    end

    if snapshot.purchasedTabCount == 0
        and hasPopulatedBankSnapshot(previousSnapshot) then
        return false, 'zero-tab-result-preserves-existing-snapshot'
    end

    if bankTypeName == 'Character' then
        if type(character) ~= 'table' then
            character = {}
            cache.characters[key] = character
        end
        character.bank = snapshot
        character.bankUpdated = snapshot.capturedAt
    else
        cache.warbandBank = snapshot
    end
    cache.revision = cache.revision + 1

    lastReportedFailures[bankTypeName] = nil
    return true, snapshot
end

function BankData:GetCharacterSnapshot(key)
    if isSecret(key) then
        return nil
    end
    if key == nil then
        key = getCharacterKey()
    end
    if not isValidCharacterKey(key) then
        return nil
    end
    local characters = getCache().characters
    if isSecret(characters) or type(characters) ~= 'table' then
        return nil
    end
    local character = characters[key]
    if isSecret(character) or type(character) ~= 'table' then
        return nil
    end
    local snapshot = character.bank
    return not isSecret(snapshot) and snapshot or nil
end

function BankData:GetWarbandSnapshot()
    return getCache().warbandBank
end

function BankData:GetRevision()
    local cache = getCache()
    return type(cache.revision) == 'number' and cache.revision or 0
end

function BankData:GetSnapshot(bankType, characterKey)
    local bankTypeName = getBankTypeName(bankType)
    if bankTypeName == 'Character' then
        return self:GetCharacterSnapshot(characterKey)
    end
    if bankTypeName == 'Account' then
        return self:GetWarbandSnapshot()
    end
    return nil
end

function BankData:GetTriageCandidates()
    local candidates = {}
    local cache = getCache()
    local snapshots = {}
    if type(cache.characters) == 'table' then
        for characterKey, character in pairs(cache.characters) do
            if type(character) == 'table' and type(character.bank) == 'table' then
                snapshots[#snapshots + 1] = {
                    character = characterKey,
                    snapshot = character.bank
                }
            end
        end
    end
    if type(cache.warbandBank) == 'table' then
        snapshots[#snapshots + 1] = {
            character = 'Warband',
            snapshot = cache.warbandBank
        }
    end
    for _, source in ipairs(snapshots) do
        for containerID, tab in pairs(source.snapshot.tabs or {}) do
            for slot, item in pairs(tab.slots or {}) do
                if type(item.quality) == 'number' and item.quality == 0 then
                    candidates[#candidates + 1] = {
                        character = source.character,
                        tabName = tab.name,
                        tabID = containerID,
                        slot = slot,
                        item = item,
                        reason = 'Poor-quality cached item'
                    }
                end
            end
        end
    end
    table.sort(candidates, function(a, b)
        return tostring(a.character) .. tostring(a.tabName) .. tostring(a.slot)
            < tostring(b.character) .. tostring(b.tabName) .. tostring(b.slot)
    end)
    return candidates
end

function BankData:SearchAll(term, checkpoint)
    term = string.lower(term or '')
    local categories = ns.InventoryCategories
    local matches = categories and categories.CompileSearch and categories:CompileSearch(term)
        or function(item)
            local name = type(item.name) == 'string' and item.name or ''
            return term == '' or string.find(string.lower(name), term, 1, true) ~= nil
        end
    local results = {}
    local cache = getCache()
    local characters = cache.characters
    if type(characters) == 'table' then
        for characterKey, character in pairs(characters) do
            local snapshot = type(character) == 'table' and character.bank or nil
            if type(snapshot) == 'table' then
                for containerID, tab in pairs(snapshot.tabs or {}) do
                    for slot, item in pairs(tab.slots or {}) do
                        if matches(item) then
                            results[#results + 1] = {
                                character = characterKey,
                                bankType = 'Character',
                                tabName = tab.name,
                                tabID = containerID,
                                slot = slot,
                                item = item
                            }
                        end
                        if checkpoint then checkpoint() end
                    end
                end
            end
        end
    end
    local warband = cache.warbandBank
    if type(warband) == 'table' then
        for containerID, tab in pairs(warband.tabs or {}) do
            for slot, item in pairs(tab.slots or {}) do
                if matches(item) then
                    results[#results + 1] = {
                        character = 'Warband',
                        bankType = 'Account',
                        tabName = tab.name,
                        tabID = containerID,
                        slot = slot,
                        item = item
                    }
                end
                if checkpoint then checkpoint() end
            end
        end
    end
    table.sort(results, function(a, b)
        local ak = tostring(a.character) .. tostring(a.tabName) .. tostring(a.slot)
        local bk = tostring(b.character) .. tostring(b.tabName) .. tostring(b.slot)
        return ak < bk
    end)
    return results
end

local function readCachedSnapshot(bankTypeName)
    local database = ArmoryPrototypeDB
    if isSecret(database) or type(database) ~= 'table' then
        return nil
    end

    local cache = database.inventoryCache
    if isSecret(cache) or type(cache) ~= 'table' then
        return nil
    end

    local snapshot
    if bankTypeName == 'Character' then
        local key = getCharacterKey()
        if not isValidCharacterKey(key) then
            return nil, 'character-key-unavailable'
        end

        local characters = cache.characters
        if isSecret(characters) or type(characters) ~= 'table' then
            return nil
        end
        local character = characters[key]
        if isSecret(character) then
            return nil, 'restricted-character-cache'
        end
        if type(character) ~= 'table' then
            return nil
        end
        snapshot = character.bank
    else
        snapshot = cache.warbandBank
    end

    if isSecret(snapshot) then
        return nil, 'restricted-snapshot'
    end
    if snapshot == nil then
        return nil
    end
    if type(snapshot) ~= 'table' then
        return nil, 'invalid-snapshot'
    end
    return snapshot
end

local function countSnapshotSlots(snapshot)
    if isSecret(snapshot) or type(snapshot) ~= 'table' then
        return nil, nil
    end

    local purchasedTabCount = snapshot.purchasedTabCount
    if isSecret(purchasedTabCount) or not isInteger(purchasedTabCount)
        or purchasedTabCount < 0 then
        return nil, nil
    end

    local tabs = snapshot.tabs
    if isSecret(tabs) or type(tabs) ~= 'table' then
        return nil, nil
    end

    local tabCount, occupiedCount, emptyCount = 0, 0, 0
    for containerID, tab in pairs(tabs) do
        if isSecret(containerID) or isSecret(tab) then
            return nil, nil
        end
        if not isInteger(containerID) or type(tab) ~= 'table' then
            return nil, nil
        end

        local size = tab.size
        if isSecret(size) or not isInteger(size) or size < 0 then
            return nil, nil
        end
        local slots = tab.slots
        if isSecret(slots) or type(slots) ~= 'table' then
            return nil, nil
        end

        local occupiedInTab = 0
        for slot, item in pairs(slots) do
            if isSecret(slot) or isSecret(item) then
                return nil, nil
            end
            if not isInteger(slot) or slot < 1 or slot > size
                or type(item) ~= 'table' then
                return nil, nil
            end
            occupiedInTab = occupiedInTab + 1
        end

        if occupiedInTab > size then
            return nil, nil
        end
        tabCount = tabCount + 1
        occupiedCount = occupiedCount + occupiedInTab
        emptyCount = emptyCount + size - occupiedInTab
    end

    if tabCount ~= purchasedTabCount then
        return nil, nil
    end
    return occupiedCount, emptyCount
end

local function formatSnapshotTimestamp(snapshot)
    local timestamp = snapshot.capturedAt
    if isSecret(timestamp) or not isInteger(timestamp) then
        return 'Unavailable'
    end
    if type(date) == 'function' then
        local ok, formatted = pcall(date, '%Y-%m-%d %H:%M:%S', timestamp)
        if ok and not isSecret(formatted) and type(formatted) == 'string'
            and formatted ~= '' then
            return formatted
        end
    end
    return tostring(timestamp)
end

local function formatCount(value)
    if isSecret(value) or not isInteger(value) or value < 0 then
        return 'Unavailable'
    end
    return tostring(value)
end

local function formatLastFailure(bankTypeName)
    local reason = lastReportedFailures[bankTypeName]
    if isSecret(reason) then
        return 'Unavailable (restricted)'
    end
    if type(reason) == 'string' and reason ~= '' then
        return reason
    end
    return 'None recorded'
end

local function printBankCacheStatus(label, bankTypeName)
    local snapshot, snapshotReason = readCachedSnapshot(bankTypeName)
    local failureText = formatLastFailure(bankTypeName)
    if not snapshot then
        local state = snapshotReason or 'No cached snapshot'
        print('Armory Bank Debug - ' .. label .. ': ' .. state
            .. '; last capture failure: ' .. failureText)
        return
    end

    local purchasedTabCount = formatCount(snapshot.purchasedTabCount)
    local occupiedCount, emptyCount = countSnapshotSlots(snapshot)
    local occupiedText = formatCount(occupiedCount)
    local emptyText = formatCount(emptyCount)
    print('Armory Bank Debug - ' .. label
        .. ': snapshot ' .. formatSnapshotTimestamp(snapshot)
        .. '; purchased tabs ' .. purchasedTabCount
        .. '; occupied slots ' .. occupiedText
        .. '; empty slots ' .. emptyText
        .. '; last capture failure: ' .. failureText)
end

local function reportCaptureFailure(bankType, reason)
    if reason == 'bank-closed' or reason == 'bank-inaccessible' or reason == 'combat' then
        return
    end

    local bankTypeName = getBankTypeName(bankType) or 'Unknown'
    if lastReportedFailures[bankTypeName] == reason then
        return
    end
    lastReportedFailures[bankTypeName] = reason

    local log = ns.DebugLog
    if log and type(log.Warning) == 'function' then
        log:Warning('BankData', bankTypeName .. ' snapshot was not updated: ' .. tostring(reason))
    end
end

local function captureAccessibleBanks(bankTypes)
    for _, entry in ipairs(bankTypes) do
        local ok, result = BankData:Capture(entry.id)
        if not ok then
            reportCaptureFailure(entry.id, result)
        end
    end
end

local function queueCapture(bankType)
    if isSecret(bankType) then
        return
    elseif bankType == nil then
        captureAllQueued = true
    elseif not getBankTypeName(bankType) then
        reportCaptureFailure(bankType, 'unsupported-bank-type')
        return
    else
        queuedBankTypes[bankType] = true
    end

    if captureQueued then
        return
    end
    captureQueued = true

    local function runCapture()
        captureQueued = false
        local captureAll = captureAllQueued
        local requestedTypes = queuedBankTypes
        captureAllQueued = false
        queuedBankTypes = {}

        if not bankFrameOpen then
            return
        end
        if captureAll then
            captureAccessibleBanks(getBankTypes())
            return
        end

        for requestedType in pairs(requestedTypes) do
            if not isSecret(requestedType) and getBankTypeName(requestedType) then
                captureAccessibleBanks({{id = requestedType}})
            elseif not isSecret(requestedType) then
                reportCaptureFailure(requestedType, 'unsupported-bank-type')
            end
        end
    end

    local timer = C_Timer
    if timer and type(timer.After) == 'function' then
        timer.After(0.4, runCapture)
    else
        runCapture()
    end
end

local eventFrame = CreateFrame('Frame')
for _, eventName in ipairs({
    'BANKFRAME_OPENED',
    'BANKFRAME_CLOSED',
    'BANK_TABS_CHANGED',
    'PLAYERBANKSLOTS_CHANGED',
    'PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED',
    'ACCOUNT_MONEY',
    'BAG_UPDATE',
    'BAG_UPDATE_DELAYED',
    'GET_ITEM_INFO_RECEIVED',
    'PLAYER_REGEN_ENABLED'
}) do
    eventFrame:RegisterEvent(eventName)
end

eventFrame:SetScript('OnEvent', function(_, eventName, eventBankType)
    if eventName == 'BANKFRAME_OPENED' then
        bankFrameOpen = true
        if BankFrame and hookedBankFrame ~= BankFrame and type(BankFrame.SetTab) == 'function'
            and type(hooksecurefunc) == 'function' then
            hooksecurefunc(BankFrame, 'SetTab', function() queueCapture() end)
            hookedBankFrame = BankFrame
        end
        queueCapture()
    elseif eventName == 'BANKFRAME_CLOSED' then
        bankFrameOpen = false
    elseif eventName == 'BANK_TABS_CHANGED' then
        queueCapture(eventBankType)
    elseif eventName == 'PLAYERBANKSLOTS_CHANGED' then
        local bankTypes = Enum and Enum.BankType
        queueCapture(bankTypes and bankTypes.Character)
    elseif eventName == 'PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED' then
        local bankTypes = Enum and Enum.BankType
        queueCapture(bankTypes and bankTypes.Account)
    elseif eventName == 'ACCOUNT_MONEY' then
        local bankTypes = Enum and Enum.BankType
        queueCapture(bankTypes and bankTypes.Account)
    elseif bankFrameOpen then
        queueCapture()
    end
end)

SLASH_ARMORYBANKDEBUG1 = '/armorybankdebug'
SlashCmdList.ARMORYBANKDEBUG = function()
    printBankCacheStatus('Character Bank (current character)', 'Character')
    printBankCacheStatus('Warband Bank (account-wide)', 'Account')
end
