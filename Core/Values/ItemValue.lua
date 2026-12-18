-- Shared item valuation; no Triage decisions or item transactions.
local _, ns = ...

ns.ItemValue = ns.ItemValue or {}
local V = ns.ItemValue

V.cache = V.cache or {}
V.pending = V.pending or {}

local function secret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value) == true
end

local function safeNumber(value)
    if secret(value) or type(value) ~= 'number' or value ~= value then return nil end
    if value == math.huge or value == -math.huge or value < 0 then return nil end
    return value
end

local function itemID(item)
    if type(item) ~= 'table' then return nil end
    local id = item.id or item.itemID
    return secret(id) and nil or safeNumber(id)
end

local function itemKey(item)
    if type(item) ~= 'table' then return nil end
    local link = item.link or item.hyperlink
    if not secret(link) and type(link) == 'string' and link ~= '' then return link end
    local id = itemID(item)
    return id and tostring(id) or nil
end

function V:Invalidate(itemOrKey)
    local key = type(itemOrKey) == 'table' and itemKey(itemOrKey) or itemOrKey
    if key == nil or secret(key) then return end
    self.cache[tostring(key)] = nil
    local id = type(itemOrKey) == 'table' and itemID(itemOrKey) or nil
    if id then self.pending[id] = nil end
end

function V:ClearCache()
    self.cache = {}
    self.pending = {}
end

function V:GetVendorPrice(item)
    local id = itemID(item)
    local key = itemKey(item)
    if key and self.cache[key] ~= nil then
        return self.cache[key]
    end
    local price
    if ns.ItemAPI and ns.ItemAPI.GetVendorPrice then
        price = ns.ItemAPI:GetVendorPrice(item)
    else
        local lookup = item and (item.link or item.hyperlink) or id
        local fn = C_Item and C_Item.GetItemInfo or GetItemInfo
        if lookup ~= nil and type(fn) == 'function' then
            local ok, _, _, _, _, _, _, _, _, _, sellPrice = pcall(fn, lookup)
            if ok then price = safeNumber(sellPrice) end
        end
    end
    price = safeNumber(price)
    if key and price ~= nil then self.cache[key] = price end
    if price == nil and id and not self.pending[id]
        and ns.ItemAPI and ns.ItemAPI.RequestMetadata then
        self.pending[id] = true
        ns.ItemAPI:RequestMetadata(id)
    end
    return price
end

function V:GetVendorUnitPrice(item)
    return self:GetVendorPrice(item)
end

function V:GetStackValue(item)
    local unit = self:GetVendorPrice(item)
    if unit == nil then return nil end
    local count = type(item) == 'table' and safeNumber(item.count) or 1
    if count == nil then count = 1 end
    count = math.max(1, math.floor(count))
    return unit * count
end

function V:FormatCoin(value)
    if type(GetMoneyString) == 'function' and safeNumber(value) ~= nil then
        return GetMoneyString(value)
    end
    value = safeNumber(value) or 0
    return ('%dg %ds %dc'):format(
        math.floor(value / 10000),
        math.floor((value % 10000) / 100),
        value % 100)
end

function V:GetSellableJunkValue(items)
    local total, incomplete = 0, false
    for _, item in ipairs(items or {}) do
        if type(item) == 'table' and not secret(item.quality)
            and item.quality == 0 then
            local unit = self:GetVendorPrice(item)
            local count = safeNumber(item.count) or 1
            if unit == nil then
                incomplete = true
            else
                total = total + unit * math.max(1, math.floor(count))
            end
        elseif type(item) == 'table' then
            incomplete = true
        end
    end
    return total, incomplete
end
