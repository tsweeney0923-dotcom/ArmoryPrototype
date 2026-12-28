-- Triage-facing valuation only; it never makes sell decisions.
local _, ns = ...

ns.TriageValuation = ns.TriageValuation or {}
local Valuation = ns.TriageValuation

local function secret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value) == true
end

function Valuation:GetVendorPrice(item)
    if ns.ItemValue and ns.ItemValue.GetVendorPrice then
        return ns.ItemValue:GetVendorPrice(item)
    end
    if ns.ItemAPI and ns.ItemAPI.GetVendorPrice then
        return ns.ItemAPI:GetVendorPrice(item)
    end
    return nil
end

function Valuation:GetStackValue(item)
    if ns.ItemValue and ns.ItemValue.GetStackValue then
        return ns.ItemValue:GetStackValue(item)
    end
    local unit = self:GetVendorPrice(item)
    if unit == nil or type(item) ~= 'table' then return nil end
    local count = item.count
    if secret(count) or type(count) ~= 'number' or count < 1 then count = 1 end
    return unit * math.floor(count)
end

function Valuation:GetAuctionEstimate(item)
    if not item then return nil end
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if type(api) ~= 'table' then return nil end
    local getPrice = api.GetAuctionPriceByItemLink or api.GetAuctionPriceByItemID
    if type(getPrice) ~= 'function' then return nil end
    local ok, price
    if api.GetAuctionPriceByItemLink and type(item.link) == 'string' then
        ok, price = pcall(getPrice, 'ArmoryPrototype', item.link)
    elseif type(item.id) == 'number' and not secret(item.id) then
        ok, price = pcall(getPrice, 'ArmoryPrototype', item.id)
    end
    if not ok or secret(price) or type(price) ~= 'number' or price <= 0 then return nil end
    return {price = price, source = 'Auctionator',
        updated = type(time) == 'function' and time() or nil}
end
