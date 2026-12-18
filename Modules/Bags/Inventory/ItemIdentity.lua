-- Secret-safe inventory item identities and binding metadata.
local _, ns = ...

ns.InventoryIdentity = ns.InventoryIdentity or {}
local Identity = ns.InventoryIdentity

local function secret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value) == true
end

function Identity:IsPositiveInteger(value)
    return type(value) == 'number' and not secret(value)
        and value == value and value % 1 == 0 and value > 0
end

function Identity:Signature(id, link)
    if secret(link) or not self:IsPositiveInteger(id)
        or type(link) ~= 'string' or link == '' then
        return nil
    end
    return tostring(id) .. '\031' .. link
end

function Identity:Fallback(itemSignature, bag, slot, equipment)
    if not itemSignature then return nil end
    local location = equipment and 'equipment' or tostring(bag)
    return 'f:' .. itemSignature .. '\031' .. location .. ':' .. tostring(slot)
end

function Identity:GetGUID(bag, slot, equipment)
    if type(ItemLocation) ~= 'table' or type(C_Item) ~= 'table'
        or type(C_Item.GetItemGUID) ~= 'function' then
        return nil
    end
    local ok, location
    if equipment then
        if type(ItemLocation.CreateFromEquipmentSlot) ~= 'function' then return nil end
        ok, location = pcall(ItemLocation.CreateFromEquipmentSlot, ItemLocation, slot)
    else
        if type(ItemLocation.CreateFromBagAndSlot) ~= 'function' then return nil end
        ok, location = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
    end
    if not ok or secret(location) or not location then return nil end
    local success, guid = pcall(C_Item.GetItemGUID, location)
    if not success or secret(guid) or type(guid) ~= 'string' or guid == '' then
        return nil
    end
    return guid
end

function Identity:GetLive(bag, slot, id, link)
    local guid = self:GetGUID(bag, slot, false)
    local itemSignature = self:Signature(id, link)
    if not itemSignature then return nil, guid end
    local identity = guid and 'g:' .. guid
        or self:Fallback(itemSignature, bag, slot, false)
    return identity, guid
end

function Identity:GetBinding(bag, slot, equipment)
    if type(ItemLocation) ~= 'table' or type(C_Item) ~= 'table' then
        return nil, nil
    end
    local ok, location
    if equipment then
        if type(ItemLocation.CreateFromEquipmentSlot) ~= 'function' then return nil, nil end
        ok, location = pcall(ItemLocation.CreateFromEquipmentSlot, ItemLocation, slot)
    else
        if type(ItemLocation.CreateFromBagAndSlot) ~= 'function' then return nil, nil end
        ok, location = pcall(ItemLocation.CreateFromBagAndSlot, ItemLocation, bag, slot)
    end
    if not ok or secret(location) or not location then return nil, nil end
    local bound, warbound
    if type(C_Item.IsBound) == 'function' then
        local success, value = pcall(C_Item.IsBound, location)
        if success and type(value) == 'boolean' and not secret(value) then bound = value end
    end
    if type(C_Item.IsBoundToAccountUntilEquip) == 'function' then
        local success, value = pcall(C_Item.IsBoundToAccountUntilEquip, location)
        if success and type(value) == 'boolean' and not secret(value) then warbound = value end
    end
    return bound, warbound
end
