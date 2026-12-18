-- Armory Retail item metadata compatibility boundary.
local _, ns = ...

ns.ItemAPI = ns.ItemAPI or {}
local API = ns.ItemAPI

local function secret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value) == true
end

local function safeNumber(value)
    if secret(value) or type(value) ~= 'number' or value ~= value then return nil end
    if value == math.huge or value == -math.huge then return nil end
    return value
end

local function getItemInfo(key)
    local fn = C_Item and C_Item.GetItemInfo or GetItemInfo
    if type(fn) ~= 'function' then return nil end
    local ok, name, link, quality, ilvl, _, className, subclassName,
            _, equipLoc, _, sellPrice, classID, subclassID, bindType,
            expansionID = pcall(fn, key)
    if not ok then return nil end
    if secret(name) then name = nil end
    if secret(link) then link = nil end
    if secret(className) then className = nil end
    if secret(subclassName) then subclassName = nil end
    if secret(equipLoc) then equipLoc = nil end
    return {
        name = type(name) == 'string' and name or nil,
        link = type(link) == 'string' and link or nil,
        quality = safeNumber(quality),
        itemLevel = safeNumber(ilvl),
        className = type(className) == 'string' and className or nil,
        subclassName = type(subclassName) == 'string' and subclassName or nil,
        equipLoc = type(equipLoc) == 'string' and equipLoc or nil,
        sellPrice = safeNumber(sellPrice),
        classID = safeNumber(classID),
        subclassID = safeNumber(subclassID),
        bindType = safeNumber(bindType),
        expansionID = safeNumber(expansionID),
    }
end

function API:GetItemInfo(key)
    if key == nil or secret(key) then return nil end
    return getItemInfo(key)
end

function API:GetItemInfoInstant(id)
    if secret(id) or type(id) ~= 'number' then return nil end
    local fn = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if type(fn) ~= 'function' then return nil end
    local ok, _, _, _, _, _, classID, subclassID =
        pcall(fn, id)
    if not ok then return nil end
    if secret(classID) or secret(subclassID) then return nil end
    return {
        classID = type(classID) == 'number' and classID or nil,
        subclassID = type(subclassID) == 'number' and subclassID or nil,
    }
end

function API:GetVendorPrice(itemOrKey)
    local key = itemOrKey
    if type(itemOrKey) == 'table' then
        key = itemOrKey.link or itemOrKey.hyperlink or itemOrKey.id or itemOrKey.itemID
    end
    if key == nil or secret(key) then return nil end
    local info = getItemInfo(key)
    return info and info.sellPrice or nil
end

function API:RequestMetadata(id)
    if secret(id) or type(id) ~= 'number' or id <= 0 or id % 1 ~= 0 then
        return false
    end
    if C_Item and type(C_Item.RequestLoadItemDataByID) == 'function' then
        local ok = pcall(C_Item.RequestLoadItemDataByID, id)
        return ok
    end
    return false
end
