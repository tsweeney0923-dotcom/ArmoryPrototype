-- Independent, fail-closed eligibility checks for player-bag vendor items.
local _, ns = ...
ns.JunkManager = ns.JunkManager or {}
local M = ns.JunkManager

local function secret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value) == true
end

local function integer(value, minimum, maximum)
    return not secret(value) and type(value) == 'number' and value == value
        and value % 1 == 0 and value >= minimum and value <= maximum
end

local function itemIDFromKey(key)
    if secret(key) or type(key) ~= 'string' then return nil end
    local digits = key:match('^id:(%d+)$') or key:match('^(%d+)$')
        or key:match('^link:item:(%d+)') or key:match('^link:.*|Hitem:(%d+)')
        or key:match('^f:(%d+)\031')
    local id = digits and tonumber(digits)
    return integer(id, 1, 1000000000) and id or nil
end

function M:GetPreferences()
    if secret(ArmoryPrototypeDB) or type(ArmoryPrototypeDB) ~= 'table' then return nil, 'SavedVariables unavailable' end
    local prefs = ArmoryPrototypeDB.junkManager
    if secret(prefs) then return nil, 'Junk preferences are invalid' end
    if prefs == nil then
        prefs = {protected = {}, manual = {}, legacyProtectedGUIDs = {}, allowManual = false}
        local old = ArmoryPrototypeDB.triage
        if old ~= nil then
            if secret(old) or type(old) ~= 'table' then return nil, 'Historical protection data is invalid' end
            for _, field in ipairs({'protected', 'manual', 'reservations'}) do
                local values = old[field]
                if secret(values) or (values ~= nil and type(values) ~= 'table') then
                    return nil, 'Historical protection data is invalid'
                end
                for key, value in pairs(values or {}) do
                    if secret(key) or secret(value) then
                        return nil, 'Historical protection data is restricted'
                    end
                    if field == 'manual' and value == 'VENDOR CANDIDATES' then
                        local id = itemIDFromKey(key)
                        if id then prefs.manual[id] = true else prefs.unresolvedManual = true end
                    end
                    local preserve = field == 'protected' and value == true
                        or field == 'manual' and value ~= nil and value ~= 'VENDOR CANDIDATES'
                        or field == 'reservations' and value ~= nil
                    if preserve then
                        local id = itemIDFromKey(key)
                        local guid = type(key)=='string' and (key:match('^g:(.+)$') or key:match('^guid:(.+)$'))
                        if id then prefs.protected[id] = true
                        elseif guid then prefs.legacyProtectedGUIDs[guid] = true
                        else prefs.unresolvedProtection = true end
                    end
                end
            end
        end
        ArmoryPrototypeDB.junkManager = prefs
    end
    if type(prefs) == 'table' and prefs.legacyProtectedGUIDs == nil then prefs.legacyProtectedGUIDs = {} end
    if type(prefs) ~= 'table' or secret(prefs.protected) or type(prefs.protected) ~= 'table'
        or secret(prefs.manual) or type(prefs.manual) ~= 'table'
        or secret(prefs.legacyProtectedGUIDs) or type(prefs.legacyProtectedGUIDs) ~= 'table'
        or secret(prefs.allowManual) or type(prefs.allowManual) ~= 'boolean'
        or secret(prefs.unresolvedProtection)
        or secret(prefs.unresolvedManual)
        or (prefs.unresolvedManual ~= nil and prefs.unresolvedManual ~= true)
        or (prefs.unresolvedProtection ~= nil and prefs.unresolvedProtection ~= true) then
        return nil, 'Junk preferences are invalid'
    end
    return prefs
end

function M:IsProtected(id, guid)
    if not integer(id, 1, 1000000000) then return nil, 'Invalid item identity' end
    local prefs, err = self:GetPreferences()
    if not prefs then return nil, err end
    if prefs.unresolvedProtection then return nil, 'Historical protection cannot be verified' end
    if secret(prefs.protected[id]) or (prefs.protected[id] ~= nil and prefs.protected[id] ~= true)
        or prefs.protected[tostring(id)] ~= nil then return nil, 'Item protection is invalid' end
    if prefs.protected[id] then return true end
    if next(prefs.legacyProtectedGUIDs) then
        if secret(guid) or type(guid) ~= 'string' or guid == '' then
            return nil, 'Item-instance protection cannot be verified'
        end
        local protected = prefs.legacyProtectedGUIDs[guid]
        if secret(protected) or (protected ~= nil and protected ~= true) then
            return nil, 'Item protection is invalid'
        end
        return protected == true
    end
    return false
end

function M:SetProtected(id, value, guid)
    if not integer(id, 1, 1000000000) or type(value) ~= 'boolean' then
        return false, 'Invalid item protection'
    end
    if guid ~= nil and (secret(guid) or type(guid) ~= 'string' or guid == '') then
        return false, 'Invalid item instance'
    end
    local prefs, err = self:GetPreferences()
    if not prefs then return false, err end
    prefs.protected[id] = value or nil
    if not value and guid then prefs.legacyProtectedGUIDs[guid] = nil end
    return true
end

function M:SetManualJunk(id, value)
    if not integer(id, 1, 1000000000) or type(value) ~= 'boolean' then
        return false, 'Invalid junk designation'
    end
    local prefs, err = self:GetPreferences()
    if not prefs then return false, err end
    prefs.manual[id] = value or nil
    return true
end

function M:SetAllowManual(value)
    if type(value) ~= 'boolean' then return false, 'Invalid manual selling option' end
    local prefs, err = self:GetPreferences()
    if not prefs then return false, err end
    prefs.allowManual = value
    return true
end

function M:ResetPreferences()
    local prefs, err = self:GetPreferences()
    if not prefs then return false, err end
    prefs.protected, prefs.manual, prefs.legacyProtectedGUIDs, prefs.allowManual = {}, {}, {}, false
    prefs.unresolvedManual = nil
    return true
end

function M:EvaluateSlot(bag, slot)
    if not integer(bag, 0, 5) or not integer(slot, 1, 100) then
        return nil, 'Invalid player bag slot'
    end
    local prefs, err = self:GetPreferences()
    if not prefs then return nil, err end
    if prefs.unresolvedProtection then return nil, 'Historical protection cannot be verified' end
    local containers, items = C_Container, C_Item
    if type(containers) ~= 'table' or type(containers.GetContainerItemInfo) ~= 'function'
        or type(containers.GetContainerItemLink) ~= 'function'
        or type(containers.GetContainerItemQuestInfo) ~= 'function'
        or type(containers.GetContainerItemEquipmentSetInfo) ~= 'function'
        or type(items) ~= 'table' or type(items.GetItemInfo) ~= 'function' then
        return nil, 'Required item APIs are unavailable'
    end
    local ok, info = pcall(containers.GetContainerItemInfo, bag, slot)
    if not ok or secret(info) then return nil, 'Item information unavailable' end
    if info == nil then return nil, 'Empty slot' end
    if type(info) ~= 'table' then return nil, 'Item information invalid' end
    local id, count, quality = info.itemID, info.stackCount, info.quality
    if not integer(id, 1, 1000000000) or not integer(count, 1, 100000)
        or not integer(quality, 0, 10) or secret(info.isLocked) or info.isLocked ~= false
        or secret(info.hasNoValue) or info.hasNoValue ~= false then
        return nil, 'Item eligibility is unverified'
    end
    local guid
    if next(prefs.legacyProtectedGUIDs) then
        if not ns.InventoryIdentity or type(ns.InventoryIdentity.GetGUID) ~= 'function' then
            return nil, 'Item-instance protection cannot be verified'
        end
        local success
        success, guid = pcall(ns.InventoryIdentity.GetGUID, ns.InventoryIdentity, bag, slot, false)
        if not success then return nil, 'Item-instance protection lookup failed' end
    end
    local protected, protectionError = self:IsProtected(id, guid)
    if protected == nil then return nil, protectionError end
    if protected then return nil, 'Protected item' end
    if secret(prefs.manual[id]) or (prefs.manual[id] ~= nil and prefs.manual[id] ~= true)
        or prefs.manual[tostring(id)] ~= nil then
        return nil, 'Manual designation is invalid'
    end
    if quality ~= 0 and not (prefs.allowManual and prefs.manual[id] == true) then
        return nil, 'Not designated junk'
    end
    local linkOK, link = pcall(containers.GetContainerItemLink, bag, slot)
    if not linkOK or secret(link) or type(link) ~= 'string' then
        return nil, 'Item identity unavailable'
    end
    local linkedID = link:match('^item:(%d+)') or link:match('|Hitem:(%d+)')
    if tonumber(linkedID) ~= id then return nil, 'Item identity mismatch' end
    local questOK, quest = pcall(containers.GetContainerItemQuestInfo, bag, slot)
    if not questOK or secret(quest) or type(quest) ~= 'table'
        or secret(quest.isQuestItem) or secret(quest.questID) or secret(quest.isActive) then
        return nil, 'Quest information unavailable'
    end
    if (quest.isQuestItem ~= nil and quest.isQuestItem ~= false)
        or quest.questID ~= nil or (quest.isActive ~= nil and quest.isActive ~= false) then
        return nil, 'Quest item'
    end
    local setOK, inSet = pcall(containers.GetContainerItemEquipmentSetInfo, bag, slot)
    if not setOK or secret(inSet) or type(inSet) ~= 'boolean' then
        return nil, 'Equipment-set membership unavailable'
    end
    if inSet then return nil, 'Equipment-set item' end
    local values = {pcall(items.GetItemInfo, link)}
    if not values[1] then return nil, 'Item metadata lookup failed' end
    local price, class = values[12], values[13]
    if not integer(price, 1, 1000000000000) or not integer(class, 0, 1000) then
        if type(items.RequestLoadItemDataByID) == 'function' then
            local requested, requestError = pcall(items.RequestLoadItemDataByID, id)
            if not requested then return nil, 'Item data request failed: '..tostring(requestError) end
        end
        return nil, 'Vendor eligibility unresolved'
    end
    local questClass = Enum and Enum.ItemClass and Enum.ItemClass.Questitem
    if questClass == nil then questClass = 12 end
    if not integer(questClass, 0, 1000) then return nil, 'Quest classification unavailable' end
    if class == questClass then return nil, 'Quest item' end
    return {bag = bag, slot = slot, id = id, count = count, quality = quality, link = link, price = price}
end

function M:Revalidate(candidate)
    if type(candidate) ~= 'table' then return nil, 'Invalid candidate' end
    local current, err = self:EvaluateSlot(candidate.bag, candidate.slot)
    if not current then return nil, err end
    if current.id ~= candidate.id or current.link ~= candidate.link
        or current.count ~= candidate.count or current.quality ~= candidate.quality
        or current.price ~= candidate.price then
        return nil, 'Item changed before sale'
    end
    return current
end
