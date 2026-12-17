local _, ns = ...
ns.Triage = ns.Triage or {}
local T = ns.Triage

local CATEGORIES = {'KEEP', 'AUCTION CANDIDATES', 'VENDOR CANDIDATES', 'POSSIBLE DISENCHANT', 'REVIEW'}
T.categories = CATEGORIES

local function db()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    ArmoryPrototypeDB.triage = ArmoryPrototypeDB.triage or {manual = {}, protected = {}}
    ArmoryPrototypeDB.triage.manual = ArmoryPrototypeDB.triage.manual or {}
    ArmoryPrototypeDB.triage.protected = ArmoryPrototypeDB.triage.protected or {}
    return ArmoryPrototypeDB.triage
end

local function secret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value)
end

local function itemKey(item)
    if not item then
        return nil
    end
    if type(item.identity) == 'string' and not secret(item.identity) then
        return item.identity
    end
    if type(item.guid) == 'string' and not secret(item.guid) then
        return 'guid:' .. item.guid
    end
    if type(item.link) == 'string' and not secret(item.link) then
        return 'link:' .. item.link
    end
    if type(item.id) == 'number' and not secret(item.id) then
        return 'id:' .. tostring(item.id)
    end
    return nil
end

local function isProtectedKey(key)
    local cfg = db()
    return key ~= nil and cfg.protected[key] == true
end

local function isQuestItem(item)
    if item and item.questItem == true then return true end
    if not item or secret(item.id) or type(item.id) ~= 'number' then return false end
    local getItemInfo = C_Item and C_Item.GetItemInfo
    if type(getItemInfo) ~= 'function' then return false end
    local ok, _, _, _, _, _, className = pcall(getItemInfo, item.id)
    return ok and not secret(className) and className == 'Quest'
end

local function isAuctionEligible(item)
    if not item or isQuestItem(item) then return false end
    if item.bindStatus == 'BOUND' or item.bindStatus == 'WARBOUND'
        or item.warbound == true then
        return false
    end
    if item.bindStatus ~= nil and item.bindStatus ~= '' then
        -- Any recognized restrictive binding is safe but may not be auctionable.
        return false
    end
    if type(item.link) == 'string' and C_Item
        and type(C_Item.IsItemBindToAccountUntilEquip) == 'function' then
        local ok, warbound = pcall(C_Item.IsItemBindToAccountUntilEquip, item.link)
        if not ok or secret(warbound) or type(warbound) ~= 'boolean' then
            return false
        end
        if warbound then return false end
    elseif item.offline == true then
        return false
    elseif item.bindStatus == nil then
        return false
    end
    return false
end

function T:IsProtected(item)
    return isProtectedKey(itemKey(item))
end

function T:SetProtected(item, protected)
    local key = itemKey(item)
    if not key then
        return false
    end
    db().protected[key] = protected == true or nil
    return true
end

function T:GetManual(item)
    local key = itemKey(item)
    local value = key and db().manual[key]
    if value == 'KEEP' or value == 'AUCTION CANDIDATES'
        or value == 'VENDOR CANDIDATES' or value == 'POSSIBLE DISENCHANT'
        or value == 'REVIEW' then
        return value
    end
    return nil
end

function T:SetManual(item, category)
    local key = itemKey(item)
    if not key then
        return false
    end
    if category == nil then
        db().manual[key] = nil
        return true
    end
    if category == 'AUCTION CANDIDATES' and not isAuctionEligible(item) then
        db().manual[key] = 'REVIEW'
        return false
    end
    for _, valid in ipairs(CATEGORIES) do
        if category == valid then
            db().manual[key] = category
            return true
        end
    end
    db().manual[key] = nil
    return true
end

function T:GetEquipmentSetItemIDs()
    local setIDs = {}
    if not C_EquipmentSet or type(C_EquipmentSet.GetEquipmentSetIDs) ~= 'function'
        or type(C_EquipmentSet.GetEquipmentSetInfo) ~= 'function'
        or type(GetInventoryItemID) ~= 'function' then
        return setIDs
    end
    local ok, ids = pcall(C_EquipmentSet.GetEquipmentSetIDs)
    if not ok or secret(ids) or type(ids) ~= 'table' then
        return setIDs
    end
    for _, setID in ipairs(ids) do
        if not secret(setID) and type(setID) == 'number' then
            local setOK, _, _, _, isEquipped = pcall(C_EquipmentSet.GetEquipmentSetInfo, setID)
            if setOK and isEquipped == true then
                for slot = 1, 19 do
                    local itemOK, itemID = pcall(GetInventoryItemID, 'player', slot)
                    if itemOK and not secret(itemID) and type(itemID) == 'number' then
                        setIDs[itemID] = true
                    end
                end
            end
        end
    end
    return setIDs
end

function T:IsEquipmentSetItem(item)
    if not item or secret(item.id) or type(item.id) ~= 'number' then
        return false
    end
    local setItemIDs = self:GetEquipmentSetItemIDs()
    return setItemIDs[item.id] == true
end

local function isEquipment(item)
       if not item or secret(item.id) or type(item.id) ~= 'number' then return false end
       if C_Item and type(C_Item.GetItemInfoInstant) == 'function' then
           local ok, _, _, _, _, classID = pcall(C_Item.GetItemInfoInstant, item.id)
           if ok and type(classID) == 'number' then
               return classID == Enum.ItemClass.Armor or classID == Enum.ItemClass.Weapon
           end
       end
       local getItemInfo = C_Item and C_Item.GetItemInfo
       if type(getItemInfo) == 'function' then
           local ok, _, _, _, _, _, className = pcall(getItemInfo, item.id)
           return ok and (className == 'Armor' or className == 'Weapon')
       end
       return false
end

local function isPossibleDisenchant(item)
       if not item or item.enchanting ~= true then return false end
       if isQuestItem(item) or item.bindStatus == 'WARBOUND' or item.warbound == true then return false end
       if not isEquipment(item) then return false end
       local quality = type(item.quality) == 'number' and item.quality or nil
       return quality ~= nil and quality >= 2 and quality <= 4
end
function T:IsPossibleDisenchant(item)
       return isPossibleDisenchant(item)
end

function T:Classify(item)
    if self:IsProtected(item) or self:IsEquipmentSetItem(item) then
        return 'KEEP'
    end
    local manual = self:GetManual(item)
    if manual then
        if manual == 'AUCTION CANDIDATES' and not isAuctionEligible(item) then
            return 'REVIEW'
        end
        if manual == 'POSSIBLE DISENCHANT' and not isPossibleDisenchant(item) then
            return 'REVIEW'
        end
        return manual
    end
    if not item or secret(item.id) or type(item.id) ~= 'number' then
        return 'REVIEW'
    end
    local quality = type(item.quality) == 'number' and item.quality or nil
    if quality == 0 then
        return 'VENDOR CANDIDATES'
    end
    if isPossibleDisenchant(item) then
        return 'POSSIBLE DISENCHANT'
    end
    if isAuctionEligible(item) and quality and quality >= 3 then
        return 'AUCTION CANDIDATES'
    end
    if quality and quality >= 1 then
        return 'KEEP'
    end
    return 'REVIEW'
end

function T:Group(items)
    local groups = {}
    for _, category in ipairs(CATEGORIES) do
        groups[category] = {}
    end
    for _, item in ipairs(items or {}) do
        local category = self:Classify(item)
        groups[category] = groups[category] or {}
        groups[category][#groups[category]+1] = item
    end
    return groups
end
