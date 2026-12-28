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
    if p.showJunkValue == nil then p.showJunkValue = true end
    if p.showTransactionSummary == nil then p.showTransactionSummary = true end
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
        local manager = ns.JunkManager
        if not manager or type(manager.GetPreferences) ~= 'function'
            or type(manager.EvaluateSlot) ~= 'function' or type(manager.Revalidate) ~= 'function' then
            print('Armory QoL: junk eligibility unavailable; junk sale skipped.')
            return
        end
        local ready, options, preferenceError = pcall(manager.GetPreferences, manager)
        if not ready or not options or options.unresolvedProtection then
            print('Armory QoL: junk protection unavailable; sale skipped: '
                .. tostring(ready and (preferenceError or 'historical protection cannot be verified') or options))
            return
        end
        if type(C_Container) ~= 'table'
            or type(C_Container.GetContainerNumSlots) ~= 'function'
            or type(C_Container.UseContainerItem) ~= 'function' then
            print('Armory QoL: bag APIs unavailable; junk sale skipped.')
            return
        end
        for bag = 0, 5 do
            local countOK, count = pcall(C_Container.GetContainerNumSlots, bag)
            count = countOK and safeNumber(count) or nil
            if count and count >= 0 and count <= 100 and count % 1 == 0 then
                for slot = 1, count do
                    local selection = prefs().sellGrey
                    local visibility = MerchantFrame:IsShown()
                    if session ~= merchantSession or not atMerchant or InCombatLockdown()
                        or isSecret(visibility) or visibility ~= true
                        or isSecret(selection) or selection ~= true then return end
                    local evaluated, candidate = pcall(manager.EvaluateSlot, manager, bag, slot)
                    if not evaluated then
                        print('Armory QoL: junk eligibility failed; sale stopped: '..tostring(candidate))
                        return
                    end
                    if candidate then
                        local checked, verified = pcall(manager.Revalidate, manager, candidate)
                        if not checked then
                            print('Armory QoL: junk revalidation failed; sale stopped: '..tostring(verified))
                            return
                        end
                        if verified then
                            selection = prefs().sellGrey
                            visibility = MerchantFrame:IsShown()
                            if session ~= merchantSession or not atMerchant or InCombatLockdown()
                                or isSecret(visibility) or visibility ~= true
                                or isSecret(selection) or selection ~= true then return end
                            local sold, saleError = pcall(C_Container.UseContainerItem, bag, slot)
                            if not sold then
                                print('Armory QoL: junk sale failed; sale stopped: '..tostring(saleError))
                                return
                            end
                        end
                    end
                end
            else
                print('Armory QoL: could not read bag '..bag..'; junk sale stopped.')
                return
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
function Q:SetShowJunkValue(enabled)
    prefs().showJunkValue = enabled == true
end
function Q:SetShowTransactionSummary(enabled)
    prefs().showTransactionSummary = enabled == true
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
local function requestJunkInfo(id)
    id = safeNumber(id)
    if not id or id <= 0 or id % 1 ~= 0 or pendingVendorInfo[id] then return end
    pendingVendorInfo[id] = true
    if C_Item and type(C_Item.RequestLoadItemDataByID) == 'function' then
        local ok, err = pcall(C_Item.RequestLoadItemDataByID, id)
        if not ok then
            pendingVendorInfo[id] = nil
            print('Armory QoL: could not request item data for ' .. id .. ': ' .. tostring(err))
        end
    end
end
local function getJunkPrice(item)
    if ns.ItemValue and ns.ItemValue.GetVendorPrice then
        local value = ns.ItemValue:GetVendorPrice(item)
        if value ~= nil then
            local id = safeNumber(item.id or item.itemID)
            if id then pendingVendorInfo[id] = nil end
            return value
        end
    end
    -- Compatibility fallback retained if the shared module is unavailable.
    local id = safeNumber(item.id or item.itemID)
    local link = item.link or item.hyperlink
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
    requestJunkInfo(id)
    return nil
end
local function getJunkQuality(item)
    local link = item.link or item.hyperlink
    local info = not isSecret(link) and type(link) == 'string' and link ~= '' and link or item.id
    if isSecret(info) or info == nil or not C_Item or type(C_Item.GetItemInfo) ~= 'function' then return nil end
    local ok, quality = pcall(function() return select(3, C_Item.GetItemInfo(info)) end)
    if not ok then
        if not vendorLookupErrors[info] then
            vendorLookupErrors[info] = true
            print('Armory QoL: item quality lookup failed: ' .. tostring(quality))
        end
        return nil
    end
    return safeNumber(quality)
end
local function scanBags()
    local data = ns.InventoryData
    if not data or type(data.GetBagSnapshot) ~= 'function' then return nil end
    local ok, snapshot, stale = pcall(data.GetBagSnapshot, data)
    if not ok or isSecret(snapshot) or type(snapshot) ~= 'table' then return nil end
    local used, total, junkStacks, junkCount, junkValue = 0, 0, 0, 0, 0
    local protectedStacks, protectedCount, unresolvedStacks = 0, 0, 0
    local unknown, countIncomplete, protectionIncomplete = false, false, false
    local poor = Enum and Enum.ItemQuality and safeNumber(Enum.ItemQuality.Poor)
    for bag = 0, 5 do
        local entry = snapshot[bag]
        if isSecret(entry) or type(entry) ~= 'table' or isSecret(entry.slots)
            or type(entry.slots) ~= 'table' then return nil end
        local count = safeNumber(entry.size)
        if count and count >= 0 and count <= 100 and count % 1 == 0 then
            total = total + count
            for slot = 1, count do
                local item = entry.slots[slot]
                if isSecret(item) or (item ~= nil and type(item) ~= 'table') then return nil end
                if item then
                    used = used + 1
                    local quality = safeNumber(item.quality)
                    if quality == nil then quality = getJunkQuality(item) end
                    if isSecret(item.hasNoValue) or (item.hasNoValue ~= true and item.hasNoValue ~= false) then
                        unknown = true
                        countIncomplete = true
                        unresolvedStacks = unresolvedStacks + 1
                    elseif item.hasNoValue ~= true then
                        if quality == nil or poor == nil then
                            unknown = true
                            countIncomplete = true
                            unresolvedStacks = unresolvedStacks + 1
                            requestJunkInfo(item.id or item.itemID)
                        elseif quality ~= poor then
                            local id = safeNumber(item.id or item.itemID)
                            if id then pendingVendorInfo[id] = nil end
                        elseif quality == poor then
                            local quantity = safeNumber(item.count)
                            if quantity and quantity > 0 and quantity <= 100000 and quantity % 1 == 0 then
                                local price = getJunkPrice(item)
                                if price and price > 0 then
                                    junkStacks = junkStacks + 1
                                    junkCount = junkCount + quantity
                                    junkValue = junkValue + price * quantity
                                    local manager = ns.JunkManager
                                    local checked, protected
                                    if manager and type(manager.IsProtected) == 'function' then
                                        checked, protected = pcall(manager.IsProtected, manager, item.id, item.guid)
                                    end
                                    if checked and not isSecret(protected) and protected == true then
                                        protectedStacks = protectedStacks + 1
                                        protectedCount = protectedCount + quantity
                                    elseif not checked or isSecret(protected) or protected ~= false then
                                        protectionIncomplete = true
                                        unresolvedStacks = unresolvedStacks + 1
                                    end
                                elseif price == nil then
                                    unknown = true
                                    countIncomplete = true
                                    unresolvedStacks = unresolvedStacks + 1
                                end
                            else
                                return nil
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
    return {used = used, total = total, junkStacks = junkStacks, junkCount = junkCount, junkValue = junkValue,
        protectedStacks = protectedStacks, protectedCount = protectedCount, unresolvedStacks = unresolvedStacks,
        unknown = unknown, countIncomplete = countIncomplete, protectionIncomplete = protectionIncomplete},
        isSecret(stale) or stale ~= false
end
local function money(copper)
    copper = safeNumber(copper)
    if not copper or copper < 0 then return nil end
    local gold = math.floor(copper / 10000)
    local silver = math.floor(copper / 100) % 100
    local bronze = math.floor(copper) % 100
    return ('%dg %ds %dc'):format(gold, silver, bronze)
end
local lastBagSummary, bagSummaryStale
function Q:GetBagSummary()
    if not lastBagSummary then
        local summary, stale = scanBags()
        if summary then summary.stale = stale or nil; lastBagSummary = summary end
    end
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
    local bags, stale = scanBags()
    if bags then
        bags.stale = stale or nil
        lastBagSummary, bagSummaryStale = bags, stale
    else
        if not bagSummaryStale then
            print(lastBagSummary and 'Armory QoL: inventory scan failed; retaining the last available summary.'
                or 'Armory QoL: inventory scan failed; summary unavailable.')
        end
        bagSummaryStale = true
        bags = lastBagSummary
        if bags then bags.stale = true end
    end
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
            local junk = 'Junk: ' .. count
            if prefs().showJunkValue == true then
                junk = junk .. ' | Vendor value: ' .. value
                    .. (bags.unknown and ' (incomplete)' or '') .. ' (estimate)'
            end
            junk = junk .. ' | Junk stacks: ' .. tostring(bags.junkStacks)
                .. (bags.countIncomplete and '+' or '')
            if bags.protectedStacks > 0 then
                junk = junk .. ' | Protected: ' .. tostring(bags.protectedStacks)
                    .. ' stacks / ' .. tostring(bags.protectedCount) .. ' items'
                    .. (bags.protectionIncomplete and ' (incomplete)' or '')
            elseif bags.protectionIncomplete then
                junk = junk .. ' | Protection: unknown'
            end
            if bags.unresolvedStacks > 0 then
                junk = junk .. ' | Unresolved: ' .. tostring(bags.unresolvedStacks) .. ' stacks'
            end
            parts[#parts + 1] = junk
        elseif bags.unknown and bags.used > 0 then
            local junk = prefs().showJunkValue == true
                and 'Junk: unknown | Vendor value: unknown (incomplete)' or 'Junk: unknown'
            if bags.unresolvedStacks > 0 then
                junk = junk .. ' | Unresolved: ' .. tostring(bags.unresolvedStacks) .. ' stacks'
            end
            parts[#parts + 1] = junk
        elseif enabled('qolInventoryCapacity') then
            local junk = 'Junk: 0'
            if prefs().showJunkValue == true then
                junk = junk .. ' | Vendor value: ' .. self:FormatCoinValue(0) .. ' (estimate)'
            end
            parts[#parts + 1] = junk .. ' | Junk stacks: 0'
        end
    end
    local repair = repairEstimate()
    if repair then parts[#parts + 1] = repair end
    if bags and bagSummaryStale then parts[#parts + 1] = 'Inventory summary is stale' end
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
        if atMerchant and merchantAccounting and prefs().showTransactionSummary == true then
            local repair = merchantAccounting.personalRepair
            if repair then
                print('Armory: Repairs: ' .. money(repair) .. ' reconciled personal spending.')
            end
        end
        atMerchant = false
        merchantSession = merchantSession + 1
        junkSaleScheduled = false
        merchantAccounting = nil
    end
    if not panel then build() end
    Q:Refresh()
end)
