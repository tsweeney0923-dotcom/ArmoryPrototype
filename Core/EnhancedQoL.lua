-- Armory Enhanced QoL: presentation-only conveniences, not a ModuleManager module.
local _, ns = ...
ns.EnhancedQoL = ns.EnhancedQoL or {}
local Q = ns.EnhancedQoL
local panel, label
local atMerchant = false
local function safeNumber(v)
    if type(issecretvalue) == 'function' and issecretvalue(v) then return nil end
    if type(v) == 'number' and v == v and v ~= math.huge and v ~= -math.huge then return v end
end
local function enabled(key)
    return ns.GetSetting and ns.GetSetting(key) == true
end
local function durability()
    if not enabled('qolDurabilityWarning') or type(GetInventoryItemDurability) ~= 'function' then return nil end
    local lowest
    for slot = 1, 19 do
        local ok, current, maximum = pcall(GetInventoryItemDurability, slot)
        current, maximum = safeNumber(current), safeNumber(maximum)
        if ok and current and maximum and maximum > 0 then
            local pct = 100 * current / maximum
            if not lowest or pct < lowest then lowest = pct end
        end
    end
    local threshold = safeNumber(ns.GetSetting('qolWarningThreshold')) or 30
    if lowest and lowest <= threshold then
        local critical = lowest <= 10 and '|cffff5555' or '|cffffd166'
        return critical .. ('Durability: %d%%|r'):format(math.floor(lowest + 0.5))
    end
end
local function scanBags()
    if type(C_Container) ~= 'table' or type(C_Container.GetContainerNumSlots) ~= 'function'
        or type(C_Container.GetContainerItemInfo) ~= 'function' then return nil end
    local used, total, junkCount, junkValue, unknown = 0, 0, 0, 0, false
    for bag = 0, 5 do
        local ok, count = pcall(C_Container.GetContainerNumSlots, bag)
        count = ok and safeNumber(count) or nil
        if count and count >= 0 and count <= 100 then
            total = total + count
            for slot = 1, count do
                local good, item = pcall(C_Container.GetContainerItemInfo, bag, slot)
                if not good or (type(issecretvalue) == 'function' and issecretvalue(item)) then return nil end
                if item then
                    used = used + 1
                    local quality = safeNumber(item.quality)
                    local id = safeNumber(item.itemID)
                    local quantity = safeNumber(item.stackCount) or 1
                    if quality == 0 and id and quantity > 0 and quantity <= 100000 then
                        junkCount = junkCount + quantity
                        if type(GetItemInfo) == 'function' then
                            local infoOK, _, _, _, _, _, _, _, _, _, _, price = pcall(GetItemInfo, id)
                            price = infoOK and safeNumber(price) or nil
                            if price and price >= 0 then junkValue = junkValue + price * quantity
                            else unknown = true end
                        else unknown = true end
                    end
                end
            end
        end
    end
    if total == 0 then return nil end
    return {used = used, total = total, junkCount = junkCount, junkValue = junkValue, unknown = unknown}
end
local function money(copper)
    copper = safeNumber(copper)
    if not copper or copper < 0 then return nil end
    local gold = math.floor(copper / 10000)
    local silver = math.floor(copper / 100) % 100
    local bronze = math.floor(copper) % 100
    return ('%dg %ds %dc'):format(gold, silver, bronze)
end
local function repairEstimate()
    if not atMerchant or type(GetRepairAllCost) ~= 'function' then return nil end
    local ok, cost, canRepair = pcall(GetRepairAllCost)
    cost = ok and safeNumber(cost) or nil
    if not cost or cost <= 0 or canRepair == false then return nil end
    return 'Repair: ' .. money(cost)
end
function Q:Refresh()
    if not panel then return end
    local parts = {}
    local d = durability()
    if d then parts[#parts + 1] = d end
    local bags = scanBags()
    if bags then
        if enabled('qolInventoryCapacity') then
            parts[#parts + 1] = ('Bags: %d/%d (%d free)'):format(bags.used, bags.total, bags.total - bags.used)
        end
        if bags.junkCount > 0 then
            local suffix = bags.unknown and '+' or ''
            parts[#parts + 1] = ('Junk: %d (%s%s est.)'):format(bags.junkCount, money(bags.junkValue), suffix)
        end
    end
    local repair = repairEstimate()
    if repair then parts[#parts + 1] = repair end
    label:SetText(table.concat(parts, '  |  '))
    panel:SetShown(#parts > 0)
end
local function build()
    if panel then return end
    panel = CreateFrame('Frame', 'ArmoryEnhancedQoLStatus', UIParent, 'BackdropTemplate')
    panel:SetSize(560, 28)
    panel:SetPoint('TOP', UIParent, 'TOP', 0, -100)
    panel:SetFrameStrata('LOW')
    panel:SetBackdrop({bgFile = 'Interface\\Buttons\\WHITE8X8', edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border', edgeSize = 12})
    panel:SetBackdropColor(.045, .05, .07, .85)
    label = panel:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    label:SetPoint('CENTER', panel, 'CENTER', 0, 0)
    label:SetFont(STANDARD_TEXT_FONT, 11, 'OUTLINE')
    label:SetTextColor(.94, .78, .47)
    panel:Hide()
    if ns.LayoutManager then ns.LayoutManager:Register('EnhancedQoLStatus', panel) end
end
local events = CreateFrame('Frame')
for _, event in ipairs({'PLAYER_LOGIN', 'PLAYER_ENTERING_WORLD', 'UPDATE_INVENTORY_DURABILITY',
    'BAG_UPDATE_DELAYED', 'PLAYER_EQUIPMENT_CHANGED', 'MERCHANT_SHOW', 'MERCHANT_CLOSED'}) do
    events:RegisterEvent(event)
end
events:SetScript('OnEvent', function(_, event)
    if event == 'MERCHANT_SHOW' then atMerchant = true
    elseif event == 'MERCHANT_CLOSED' then atMerchant = false end
    if not panel then build() end
    Q:Refresh()
end)
