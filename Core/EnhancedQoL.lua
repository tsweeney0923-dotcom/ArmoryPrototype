-- Armory Enhanced QoL: merchant automation and status, not a ModuleManager module.
local _, ns = ...
ns.EnhancedQoL = ns.EnhancedQoL or {}
local Q = ns.EnhancedQoL
local panel, label
local atMerchant = false
local merchantSession, junkSaleScheduled = 0, false
local merchantAccounting
-- Merchant automation preferences are opt-in and stored alongside existing QoL settings.
local function prefs()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    ArmoryPrototypeDB.enhancedQoL = ArmoryPrototypeDB.enhancedQoL or {}
    local p = ArmoryPrototypeDB.enhancedQoL
    if p.sellGrey == nil then p.sellGrey = false end
    if p.repairMode ~= 'personal' and p.repairMode ~= 'guild' then p.repairMode = 'off' end
    return p
end
local function isSecret(v)
    return type(issecretvalue) == 'function' and issecretvalue(v)
end
local function safeNumber(v)
    if isSecret(v) then return nil end
    if type(v) == 'number' and v == v and v ~= math.huge and v ~= -math.huge then return v end
end
local function scheduleJunkSale()
    local selected = prefs().sellGrey
    if junkSaleScheduled or isSecret(selected) or selected ~= true then return end
    junkSaleScheduled = true
    if not C_Timer or type(C_Timer.After) ~= 'function' then
        print('Armory QoL: junk selling timer unavailable; sale skipped.')
        return
    end
    local session = merchantSession
    C_Timer.After(0, function()
        if session ~= merchantSession or not atMerchant then return end
        local current = prefs().sellGrey
        if isSecret(current) or current ~= true then return end
        if type(InCombatLockdown) ~= 'function' then
            print('Armory QoL: combat state unavailable; junk sale skipped.')
            return
        end
        if InCombatLockdown() then return end
        if not MerchantFrame or type(MerchantFrame.IsShown) ~= 'function' then
            print('Armory QoL: merchant state unavailable; junk sale skipped.')
            return
        end
        local shown = MerchantFrame:IsShown()
        if isSecret(shown) or type(shown) ~= 'boolean' then
            print('Armory QoL: merchant visibility unavailable; junk sale skipped.')
            return
        end
        if not shown then return end
        if not ns.Triage or type(ns.Triage.CanAutoVendor) ~= 'function'
            or type(C_Container) ~= 'table'
            or type(C_Container.GetContainerNumSlots) ~= 'function'
            or type(C_Container.GetContainerItemInfo) ~= 'function'
            or type(C_Container.UseContainerItem) ~= 'function'
            or type(C_Container.GetContainerItemLink) ~= 'function' then
            print('Armory QoL: bag APIs unavailable; junk sale skipped.')
            return
        end
        for bag = 0, 5 do
            local countOK, count = pcall(C_Container.GetContainerNumSlots, bag)
            count = countOK and safeNumber(count) or nil
            if count then
                for slot = 1, count do
                    local itemOK, item = pcall(C_Container.GetContainerItemInfo, bag, slot)
                    if itemOK and type(item) == 'table' then
                        local itemID = safeNumber(item.itemID)
                        local quality = safeNumber(item.quality)
                        local linkOK, link = pcall(C_Container.GetContainerItemLink, bag, slot)
                        local candidate = {
                            id = itemID,
                            quality = quality,
                            count = safeNumber(item.stackCount),
                            isLocked = item.isLocked,
                            hasNoValue = item.hasNoValue,
                            hyperlink = linkOK and link or nil,
                            bag = bag,
                            slot = slot,
                        }
                        if ns.Triage:CanAutoVendor(candidate) then
                            pcall(C_Container.UseContainerItem, bag, slot)
                        end
                    end
                end
            end
        end
    end)
end
local function autoRepair()
    if merchantAccounting and merchantAccounting.repairAttempted then return end
    local mode = prefs().repairMode
    if mode == 'off' or not atMerchant then return end
    if type(InCombatLockdown) ~= 'function' then
        print('Armory QoL: combat state unavailable; repair skipped.')
        return
    end
    if InCombatLockdown() then return end
    if type(CanMerchantRepair) ~= 'function' then return end
    local merchantOK, canRepairHere = pcall(CanMerchantRepair)
    if not merchantOK or isSecret(canRepairHere) or not canRepairHere then return end
    if type(GetRepairAllCost) ~= 'function' or type(RepairAllItems) ~= 'function' then return end
    local ok, cost, canRepair = pcall(GetRepairAllCost)
    if not ok or isSecret(cost) or isSecret(canRepair) or type(cost) ~= 'number'
        or cost ~= cost or cost == math.huge or cost == -math.huge or cost <= 0 or canRepair ~= true then return end
    if mode == 'guild' then
        if type(CanGuildBankRepair) ~= 'function' then return end
        local allowed, yes = pcall(CanGuildBankRepair)
        if not allowed or isSecret(yes) or not yes then
            print('Armory QoL: guild repairs unavailable; no personal funds spent.')
            return
        end
        if type(GetGuildBankWithdrawMoney) ~= 'function' or type(GetGuildBankMoney) ~= 'function' then
            print('Armory QoL: guild repair funds unavailable; no personal funds spent.')
            return
        end
        local withdrawOK, withdrawalLimit = pcall(GetGuildBankWithdrawMoney)
        local balanceOK, bankBalance = pcall(GetGuildBankMoney)
        withdrawalLimit, bankBalance = safeNumber(withdrawalLimit), safeNumber(bankBalance)
        if not withdrawOK or not balanceOK or not withdrawalLimit or not bankBalance or bankBalance < 0 then
            print('Armory QoL: could not verify guild repair funds; no personal funds spent.')
            return
        end
        local guildFunds = withdrawalLimit == -1 and bankBalance
            or withdrawalLimit >= 0 and math.min(withdrawalLimit, bankBalance)
        if not guildFunds or guildFunds < cost then
            print('Armory QoL: guild repair funds are insufficient; no personal funds spent.')
            return
        end
        if merchantAccounting then merchantAccounting.repairAttempted = true end
        local repaired, err = pcall(RepairAllItems, true)
        if not repaired then print('Armory QoL: guild repair failed: ' .. tostring(err)) end
        return
    end
    if type(GetMoney) ~= 'function' then
        print('Armory QoL: money API unavailable; personal repair skipped.')
        return
    end
    local moneyOK, funds = pcall(GetMoney)
    if not moneyOK or isSecret(funds) or type(funds) ~= 'number' or funds ~= funds
        or funds == math.huge or funds == -math.huge then
        print('Armory QoL: could not verify personal funds; repair skipped.')
        return
    end
    if funds < cost then
        return
    end
    if merchantAccounting then merchantAccounting.repairAttempted = true end
    local repaired, err = pcall(RepairAllItems)
    if not repaired then
        print('Armory QoL: personal repair failed: ' .. tostring(err))
        return
    end
    local costOK, remainingCost = pcall(GetRepairAllCost)
    local fundsOK, remainingFunds = pcall(GetMoney)
    remainingCost = costOK and safeNumber(remainingCost) or nil
    remainingFunds = fundsOK and safeNumber(remainingFunds) or nil
    if merchantAccounting and remainingCost == 0 and remainingFunds == funds - cost then
        merchantAccounting.personalRepair = cost
    end
end
function Q:GetMerchantPreferences()
    return prefs()
end
function Q:SetSellGrey(enabled)
    prefs().sellGrey = enabled == true
end
function Q:SetRepairMode(mode)
    if mode ~= 'personal' and mode ~= 'guild' then mode = 'off' end
    prefs().repairMode = mode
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
local pendingVendorInfo = {}
local vendorLookupErrors = {}
local function getJunkPrice(item)
    if ns.ItemValue and ns.ItemValue.GetVendorPrice then
        local value = ns.ItemValue:GetVendorPrice(item)
        if value ~= nil then return value end
    end
    -- Compatibility fallback retained if the shared module is unavailable.
    local id = safeNumber(item.itemID)
    local link = item.hyperlink
    if not isSecret(link) and type(link) == 'string' and link ~= ''
        and C_Item and type(C_Item.GetItemInfo) == 'function' then
        local ok, itemName, _, _, _, _, _, _, _, _, _, price = pcall(C_Item.GetItemInfo, link)
        if not ok and not vendorLookupErrors[link] then
            vendorLookupErrors[link] = true
            print('Armory QoL: vendor price lookup failed: ' .. tostring(itemName))
        elseif ok then
            vendorLookupErrors[link] = nil
        end
        price = ok and safeNumber(price) or nil
        if price and price >= 0 then
            if id then pendingVendorInfo[id] = nil end
            return price
        end
    end
    if id and id > 0 and id % 1 == 0 and not pendingVendorInfo[id]
        and C_Item and type(C_Item.RequestLoadItemDataByID) == 'function' then
        pendingVendorInfo[id] = true
        local ok, err = pcall(C_Item.RequestLoadItemDataByID, id)
        if not ok then
            print('Armory QoL: could not request item data for ' .. id .. ': ' .. tostring(err))
        end
    end
    return nil
end
local function scanBags()
    if type(C_Container) ~= 'table' or type(C_Container.GetContainerNumSlots) ~= 'function'
        or type(C_Container.GetContainerItemInfo) ~= 'function' then return nil end
    local used, total, junkCount, junkValue = 0, 0, 0, 0
    local unknown, countIncomplete = false, false
    local poor = Enum and Enum.ItemQuality and safeNumber(Enum.ItemQuality.Poor)
    for bag = 0, 5 do
        local ok, count = pcall(C_Container.GetContainerNumSlots, bag)
        count = ok and safeNumber(count) or nil
        if count and count >= 0 and count <= 100 and count % 1 == 0 then
            total = total + count
            for slot = 1, count do
                local good, item = pcall(C_Container.GetContainerItemInfo, bag, slot)
                if not good or (type(issecretvalue) == 'function' and issecretvalue(item)) then return nil end
                if item then
                    used = used + 1
                    local quality = safeNumber(item.quality)
                    if isSecret(item.hasNoValue) then
                        unknown = true
                        countIncomplete = true
                    elseif item.hasNoValue ~= true then
                        if quality == nil or poor == nil then
                            unknown = true
                            countIncomplete = true
                            getJunkPrice(item)
                        elseif quality == poor then
                            local quantity = safeNumber(item.stackCount)
                            if quantity and quantity > 0 and quantity <= 100000 and quantity % 1 == 0 then
                                junkCount = junkCount + quantity
                                local price = getJunkPrice(item)
                                if price ~= nil then
                                    junkValue = junkValue + price * quantity
                                else
                                    unknown = true
                                end
                            else
                                unknown = true
                                countIncomplete = true
                            end
                        end
                    end
                end
            end
        else
            unknown = true
            countIncomplete = true
        end
    end
    if total == 0 then return nil end
    return {used = used, total = total, junkCount = junkCount, junkValue = junkValue,
        unknown = unknown, countIncomplete = countIncomplete}
end
local function money(copper)
    copper = safeNumber(copper)
    if not copper or copper < 0 then return nil end
    local gold = math.floor(copper / 10000)
    local silver = math.floor(copper / 100) % 100
    local bronze = math.floor(copper) % 100
    return ('%dg %ds %dc'):format(gold, silver, bronze)
end
local lastBagSummary
function Q:GetBagSummary()
    if not lastBagSummary then lastBagSummary = scanBags() end
    return lastBagSummary
end
function Q:FormatCoinValue(value)
    if C_CurrencyInfo and type(C_CurrencyInfo.GetCoinText) == 'function' then
        return C_CurrencyInfo.GetCoinText(value)
    elseif C_CurrencyInfo and type(C_CurrencyInfo.GetCoinTextureString) == 'function' then
        return C_CurrencyInfo.GetCoinTextureString(value)
    elseif type(GetCoinText) == 'function' then
        return GetCoinText(value)
    elseif type(GetCoinTextureString) == 'function' then
        return GetCoinTextureString(value)
    end
    return 'unavailable'
end
local function repairEstimate()
    if not atMerchant or type(GetRepairAllCost) ~= 'function' then return nil end
    local ok, cost, canRepair = pcall(GetRepairAllCost)
    cost = ok and safeNumber(cost) or nil
    if not cost or cost <= 0 or isSecret(canRepair) or canRepair ~= true then return nil end
    return 'Repair: ' .. money(cost)
end
function Q:Refresh()
    if not panel then return end
    local parts = {}
    local d = durability()
    if d then parts[#parts + 1] = d end
    local bags = scanBags()
    lastBagSummary = bags
    if bags then
        if enabled('qolInventoryCapacity') then
            parts[#parts + 1] = ('Bags: %d/%d (%d free)'):format(bags.used, bags.total, bags.total - bags.used)
        end
        if bags.junkCount > 0 then
            local value
            if bags.unknown then
                value = bags.junkValue == 0 and 'unknown' or nil
            end
            if not value then
                value = self:FormatCoinValue(bags.junkValue)
            end
            local count = tostring(bags.junkCount) .. (bags.countIncomplete and '+' or '')
            parts[#parts + 1] = 'Junk: ' .. count .. ' | Vendor value: ' .. value
                .. (bags.unknown and ' (incomplete)' or '') .. ' (estimate)'
        elseif bags.unknown and bags.used > 0 then
            parts[#parts + 1] = 'Junk: unknown | Vendor value: unknown (incomplete)'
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
    'BAG_UPDATE_DELAYED', 'PLAYER_EQUIPMENT_CHANGED', 'MERCHANT_SHOW', 'MERCHANT_CLOSED',
    'GET_ITEM_INFO_RECEIVED', 'ITEM_DATA_LOAD_RESULT', 'PLAYER_REGEN_ENABLED'}) do
    events:RegisterEvent(event)
end
local vendorRefreshScheduled = false
events:SetScript('OnEvent', function(_, event, itemID)
    if event == 'GET_ITEM_INFO_RECEIVED' or event == 'ITEM_DATA_LOAD_RESULT' then
        if type(itemID) == 'number' and not isSecret(itemID) and pendingVendorInfo[itemID]
            and not vendorRefreshScheduled then
            if not C_Timer or type(C_Timer.After) ~= 'function' then
                print('Armory QoL: item data refresh is unavailable.')
                return
            end
            vendorRefreshScheduled = true
            C_Timer.After(0, function()
                vendorRefreshScheduled = false
                Q:Refresh()
            end)
        end
        return
    end
    if event == 'MERCHANT_SHOW' then
        if not atMerchant then
            merchantSession = merchantSession + 1
            junkSaleScheduled = false
            merchantAccounting = {repairAttempted = false}
            atMerchant = true
        end
        autoRepair()
        scheduleJunkSale()
    elseif event == 'MERCHANT_CLOSED' then
        if atMerchant and merchantAccounting then
            print('Armory: Junk sold: unavailable (sales not reliably attributable).')
            local repair = merchantAccounting.personalRepair
            if repair then
                print('Armory: Repairs: ' .. money(repair) .. ' reconciled personal spending (session may be incomplete).')
            else
                print('Armory: Repairs: unavailable (spending not confirmed).')
            end
            print('Armory: Net earned: unavailable (session amounts incomplete).')
        end
        atMerchant = false
        merchantSession = merchantSession + 1
        junkSaleScheduled = false
        merchantAccounting = nil
    end
    if not panel then build() end
    Q:Refresh()
end)
