-- Armory bank overlay: keeps Blizzard BankFrame active and adds live/cached browsing.
local _, ns = ...
ns.BankWindow = ns.BankWindow or {}
local BW = ns.BankWindow

local frame, scroll, content, search, statusText, moneyText
local liveTab, selectedType, filter = nil, nil, ''
local liveTabUserSelected = false
local liveTransactionsEnabled = false
local managementPanel, managementButtons = nil, {}
local managementKey = nil
local BANK_ICON_SIZE = 40
local settingsButton, purchaseButton
local pendingSecureRefresh, pendingLayout = false, false
local nativeSuppressed, presentationSuspended, resumeOverlay = false, false, false
local buttons = {}
local headers = {}
local categoryHeaders = {}
local liveMode = true
local getActiveBankState, verifyLiveBankState, scheduleRefresh

local function isSecret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value)
end

local function text(parent, value, size)
    local font = parent:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    font:SetFont(STANDARD_TEXT_FONT, size or 12, 'OUTLINE')
    font:SetText(value or '')
    return font
end

local function accent()
    if ns.GetAccentColor then
        local r, g, b = ns.GetAccentColor()
        if type(r) == 'number' and not isSecret(r) then
            return r, g, b
        end
    end
    return .86, .67, .32
end

local function bagsEnabled()
    local moduleManager = ns.ModuleManager
    return moduleManager and moduleManager.IsEnabled and moduleManager:IsEnabled('Bags')
end

local function inCombat()
    return InCombatLockdown and InCombatLockdown() or false
end

local function getActiveBankPanel()
    if BankFrame and BankFrame.BankPanel then
        return BankFrame.BankPanel
    end
    if _G.BankPanel then
        return _G.BankPanel
    end
    return nil
end

local function isAccountType(bankType)
    return Enum and Enum.BankType and bankType == Enum.BankType.Account
end

-- Retail 12.x lets the Character Bank use player bag containers instead of tabs.
-- Armory only presents tab-based banks, so native presentation is left alone in that mode.
local function usesBankBags()
    if C_Bank and type(C_Bank.ShouldUsePlayerBagsInBank) == 'function' then
        local ok, value = pcall(C_Bank.ShouldUsePlayerBagsInBank)
        return ok and value == true
    end
    return false
end

-- Armory buttons use the secure "click" action so Blizzard's own tab and purchase
-- buttons run in Blizzard's secure path; Armory never calls their methods directly.
local function setClickTarget(button, target)
    if inCombat() then
        return false
    end
    button:SetAttribute('clickbutton', target)
    return target ~= nil
end

local function nativeTypeButton(bankType)
    if not BankFrame or type(BankFrame.GetTabButton) ~= 'function' then
        return nil
    end
    local tabID = isAccountType(bankType) and BankFrame.accountBankTabID
        or BankFrame.characterBankTabID
    if tabID == nil then
        return nil
    end
    local ok, tabButton = pcall(BankFrame.GetTabButton, BankFrame, tabID)
    if ok and type(tabButton) == 'table' and tabButton.IsShown and tabButton:IsShown() then
        return tabButton
    end
    return nil
end

local function nativeTabButton(tabID)
    local panel = getActiveBankPanel()
    local pool = panel and panel.bankTabPool
    if not pool or type(pool.EnumerateActive) ~= 'function' then
        return nil
    end
    for tabButton in pool:EnumerateActive() do
        local data = tabButton.tabData
        if type(data) == 'table' and data.ID == tabID and tabButton:IsShown() then
            return tabButton
        end
    end
    return nil
end

local function nativePurchaseButton()
    local panel = getActiveBankPanel()
    local purchaseTab = panel and panel.PurchaseTab
    if purchaseTab and purchaseTab.IsShown and purchaseTab:IsShown() then
        return purchaseTab
    end
    return nil
end

local function currentBankType()
    if liveMode and BankFrame and BankFrame.IsShown and BankFrame:IsShown()
        and BankFrame.GetActiveBankType then
        local ok, bankType = pcall(BankFrame.GetActiveBankType, BankFrame)
        if ok and bankType ~= nil then
            return bankType
        end
    end
    if selectedType then
        return selectedType
    end
    if BankFrame and BankFrame.GetActiveBankType then
        local ok, bankType = pcall(BankFrame.GetActiveBankType, BankFrame)
        if ok and bankType ~= nil then return bankType end
    end
    return Enum and Enum.BankType and Enum.BankType.Character
end

local function setButtonItem(button, item, containerID, slot)
    button.item = item
    button.containerID = containerID
    button.slot = slot
    button.icon:SetTexture(item and item.icon or 134400)
    button.icon:SetShown(item ~= nil)
    local bankTypeName = currentBankType() ==
        (Enum and Enum.BankType and Enum.BankType.Account)
        and 'Warband' or 'Character'
    local bankLayout = ns.InventoryCategories and ns.InventoryCategories.GetBankLayoutSettings
        and ns.InventoryCategories:GetBankLayoutSettings(bankTypeName)
    local padding = bankLayout and bankLayout.itemPadding or 4
    button.icon:ClearAllPoints()
    button.icon:SetPoint('TOPLEFT', padding, -padding)
    button.icon:SetPoint('BOTTOMRIGHT', -padding, padding)
    if button.count then
        button.count:SetText(item and item.count and item.count > 1 and tostring(item.count) or '')
    end
    if bankLayout and bankLayout.qualityBorders and item
        and item.quality and ITEM_QUALITY_COLORS then
        local color = ITEM_QUALITY_COLORS[item.quality]
        if color then
            button.border:SetBackdropBorderColor(color.r, color.g, color.b, .95)
            return
        end
    end
    button.border:SetBackdropBorderColor(.25, .25, .25, .35)
end

local function makeButton(parent)
    local button = CreateFrame('Button', nil, parent)
    button:SetSize(BANK_ICON_SIZE, BANK_ICON_SIZE)
    local icon = button:CreateTexture(nil, 'ARTWORK')
    icon:SetPoint('TOPLEFT', 2, -2)
    icon:SetPoint('BOTTOMRIGHT', -2, 2)
    button.icon = icon
    local count = text(button, '', 10)
    count:SetPoint('BOTTOMRIGHT', -2, 2)
    button.count = count
    local border = CreateFrame('Frame', nil, button, 'BackdropTemplate')
    border:SetAllPoints()
    border:SetBackdrop({
        edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border',
        edgeSize = 8
    })
    border:SetBackdropBorderColor(.25, .25, .25, .35)
    button.border = border
    button:SetScript('OnLeave', function()
        GameTooltip:Hide()
        ResetCursor()
    end)
    return button
end

local function addItemLocations(button)
    if not ns.ItemLocations or not button.item then return end
    local item=button.item
    ns.ItemLocations:Append(item,false,function()
        if button.item==item and button:IsShown() and button:IsMouseOver() and GameTooltip:IsShown() then
            ns.ItemLocations:Append(item,false)
            GameTooltip:Show()
        end
    end)
end

local function configureLiveButton(button)
    button:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
    button:RegisterForDrag('LeftButton')
    button:SetScript('OnEnter', function(self)
        if not self.containerID or not self.slot then
            return
        end
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
        if liveMode and self.containerID ~= liveTab then
            -- Tabs other than the selected one are shown from the cache; read-only.
            if self.item and self.item.link and GameTooltip.SetHyperlink then
                GameTooltip:SetHyperlink(self.item.link)
            elseif self.item and self.item.name then
                GameTooltip:SetText(self.item.name)
            end
            GameTooltip:AddLine('Select this tab to use this item', 1, .7, .3)
            addItemLocations(self)
            GameTooltip:Show()
            return
        end
        if C_Container and C_Container.GetContainerItemLink then
            local link = C_Container.GetContainerItemLink(self.containerID, self.slot)
            if link and GameTooltip.SetHyperlink then
                GameTooltip:SetHyperlink(link)
            elseif C_Container.GetContainerItemInfo then
                local info = C_Container.GetContainerItemInfo(self.containerID, self.slot)
                if info and info.itemName then
                    GameTooltip:SetText(info.itemName)
                end
            end
        end
        addItemLocations(self)
        if ns.ItemTooltipPresenter and self.item then
            local refresh = function()
                if not self.item then return end
                GameTooltip:Hide()
                GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
                if self.item.link and GameTooltip.SetHyperlink then
                    GameTooltip:SetHyperlink(self.item.link)
                end
                addItemLocations(self)
                ns.ItemTooltipPresenter:AppendArmory(GameTooltip, self.item, refresh)
                GameTooltip:Show()
            end
            ns.ItemTooltipPresenter:AppendArmory(GameTooltip, self.item, refresh)
        end
        GameTooltip:Show()
    end)
    button:SetScript('OnClick', function(self, mouseButton)
        local allowed = false
        if ns.BankSnapshotSafety and ns.BankSnapshotSafety.ValidateLiveTransaction then
            allowed = ns.BankSnapshotSafety:ValidateLiveTransaction({
                liveMode = liveMode,
                liveTransactionsEnabled = liveTransactionsEnabled,
                containerID = self.containerID,
                slot = self.slot,
                liveTab = liveTab,
                bankFrame = BankFrame,
                bankType = currentBankType(),
                verifyLiveBankState = verifyLiveBankState,
            })
        else
            allowed = liveTransactionsEnabled and not inCombat()
                and self.containerID == liveTab
                and self.containerID and self.slot and C_Container
                and verifyLiveBankState
                and verifyLiveBankState(currentBankType(), liveTab)
        end
        if not allowed or not self.containerID or not self.slot or not C_Container then
            return
        end
        if IsModifiedClick and IsModifiedClick() then
            if HandleModifiedItemClick then
                HandleModifiedItemClick(C_Container.GetContainerItemLink(self.containerID, self.slot))
            end
        elseif mouseButton == 'LeftButton' and C_Container.PickupContainerItem then
            C_Container.PickupContainerItem(self.containerID, self.slot)
        elseif mouseButton == 'RightButton' and C_Container.UseContainerItem then
            C_Container.UseContainerItem(self.containerID, self.slot, nil, currentBankType())
        end
    end)
    button:SetScript('OnDragStart', function(self)
        local allowed = false
        if ns.BankSnapshotSafety and ns.BankSnapshotSafety.ValidateLiveTransaction then
            allowed = ns.BankSnapshotSafety:ValidateLiveTransaction({
                liveMode = liveMode,
                liveTransactionsEnabled = liveTransactionsEnabled,
                containerID = self.containerID,
                slot = self.slot,
                liveTab = liveTab,
                bankFrame = BankFrame,
                bankType = currentBankType(),
                verifyLiveBankState = verifyLiveBankState,
            })
        else
            allowed = liveTransactionsEnabled and not inCombat() and self.containerID == liveTab
                and verifyLiveBankState and verifyLiveBankState(currentBankType(), liveTab)
                and self.containerID and self.slot
        end
        if allowed and C_Container and C_Container.PickupContainerItem then
            C_Container.PickupContainerItem(self.containerID, self.slot)
        end
    end)
    button:SetScript('OnReceiveDrag', function(self)
        local allowed = false
        if ns.BankSnapshotSafety and ns.BankSnapshotSafety.ValidateLiveTransaction then
            allowed = ns.BankSnapshotSafety:ValidateLiveTransaction({
                liveMode = liveMode,
                liveTransactionsEnabled = liveTransactionsEnabled,
                containerID = self.containerID,
                slot = self.slot,
                liveTab = liveTab,
                bankFrame = BankFrame,
                bankType = currentBankType(),
                verifyLiveBankState = verifyLiveBankState,
            })
        else
            allowed = liveTransactionsEnabled and not inCombat() and self.containerID == liveTab
                and verifyLiveBankState and verifyLiveBankState(currentBankType(), liveTab)
                and self.containerID and self.slot
        end
        if allowed and C_Container and C_Container.PickupContainerItem then
            C_Container.PickupContainerItem(self.containerID, self.slot)
        end
    end)
end

local function configureCachedButton(button)
    button:SetScript('OnEnter', function(self)
        if not self.item then
            return
        end
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
        if self.item.link and GameTooltip.SetHyperlink then
            GameTooltip:SetHyperlink(self.item.link)
        else
            GameTooltip:SetText(self.item.name or 'Cached bank item')
        end
        GameTooltip:AddLine('Cached bank item - may be outdated', 1, .7, .3)
        addItemLocations(self)
        if ns.ItemTooltipPresenter and self.item then
            local refresh = function()
                if not self.item then return end
                GameTooltip:Hide()
                GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
                if self.item.link and GameTooltip.SetHyperlink then
                    GameTooltip:SetHyperlink(self.item.link)
                else
                    GameTooltip:SetText(self.item.name or 'Cached bank item')
                end
                GameTooltip:AddLine('Cached bank item - may be outdated', 1, .7, .3)
                addItemLocations(self)
                ns.ItemTooltipPresenter:AppendArmory(GameTooltip, self.item, refresh)
                GameTooltip:Show()
            end
            ns.ItemTooltipPresenter:AppendArmory(GameTooltip, self.item, refresh)
        end
        GameTooltip:Show()
    end)
    button:SetScript('OnClick', nil)
    button:SetScript('OnDragStart', nil)
    button:SetScript('OnReceiveDrag', nil)
end

local function hideUnusedButtons(startIndex)
    for index = startIndex, #buttons do
        buttons[index]:Hide()
    end
end

local function getSnapshot()
    if not ns.BankData or not ns.BankData.GetSnapshot then
        return nil
    end
    local bankType = currentBankType()
    return ns.BankData:GetSnapshot(bankType)
end

local function liveTabIDs(bankType)
    if not C_Bank or type(C_Bank.FetchPurchasedBankTabIDs) ~= 'function' then
        return {}
    end
    local ok, tabIDs = pcall(C_Bank.FetchPurchasedBankTabIDs, bankType)
    if not ok or isSecret(tabIDs) or type(tabIDs) ~= 'table' then
        return {}
    end
    return tabIDs
end

local MANAGEMENT_BUTTONS_PER_ROW = 6

local function ensureManagementButton(index)
    if managementButtons[index] then
        return managementButtons[index]
    end
    local column = (index - 1) % MANAGEMENT_BUTTONS_PER_ROW
    local row = math.floor((index - 1) / MANAGEMENT_BUTTONS_PER_ROW)
    local button = CreateFrame('Button', nil, managementPanel, 'SecureActionButtonTemplate')
    button:SetAttribute('type', 'click')
    button:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
    button:SetSize(42, 42)
    button:SetPoint('TOPLEFT', managementPanel, 'TOPLEFT', 12+column*53, -8-row*58)
    local icon = button:CreateTexture(nil, 'ARTWORK')
    icon:SetAllPoints()
    button.icon = icon
    local label = text(button, tostring(index), 10)
    label:SetPoint('TOPRIGHT', button, 'BOTTOM', -2, -3)
    label:SetTextColor(1, .8, .1)
    button.label = label
    button:SetScript('OnEnter', function(self)
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
        GameTooltip:SetText(self.tooltipName or 'Storage tab')
        if self.capacity then
            GameTooltip:AddLine(tostring(self.capacity) .. ' slots')
        end
        if not liveMode then
            GameTooltip:AddLine('READ ONLY cached tab', 1, .7, .3)
        else
            GameTooltip:AddLine('Left-click: select tab', .8, .8, .8)
            GameTooltip:AddLine('Right-click: edit tab (Blizzard editor)', .8, .8, .8)
        end
        GameTooltip:Show()
    end)
    button:SetScript('OnLeave', function()
        GameTooltip:Hide()
    end)
    button:SetScript('PreClick', function(self)
        -- Out-of-combat only; the secure handler then clicks Blizzard's native tab button.
        setClickTarget(self, liveMode and self.tabID and nativeTabButton(self.tabID) or nil)
    end)
    button:SetScript('PostClick', function(self, mouseButton)
        if not self.tabID then
            return
        end
        if mouseButton == 'RightButton' then
            -- Right-click opens Blizzard's own tab editor. If the secure delegate did not
            -- open it, request it through the editor's native OpenTabSettingsRequested event.
            local panel = getActiveBankPanel()
            local menu = panel and panel.TabSettingsMenu
            local activeType = getActiveBankState()
            if liveMode and not inCombat() and menu and not menu:IsShown()
                and activeType ~= nil and activeType == currentBankType()
                and type(menu.TriggerEvent) == 'function'
                and BankPanelTabSettingsMenuMixin and BankPanelTabSettingsMenuMixin.Event then
                menu:TriggerEvent(BankPanelTabSettingsMenuMixin.Event.OpenTabSettingsRequested, self.tabID)
            end
            return
        end
        liveTab = self.tabID
        liveTabUserSelected = true
        BW:Refresh()
    end)
    managementButtons[index] = button
    return button
end

local function buildManagementPanel()
    if managementPanel or not frame then
        return
    end
    managementPanel = CreateFrame('Frame', nil, frame, 'BackdropTemplate')
    managementPanel:SetSize(331, 78)
    managementPanel:SetPoint('TOP', frame, 'BOTTOM', 0, -3)
    managementPanel:SetFrameStrata('DIALOG')
    managementPanel:EnableMouse(true)
    managementPanel:SetBackdrop({
        bgFile = 'Interface\\Buttons\\WHITE8X8',
        edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border',
        edgeSize = 14
    })
    managementPanel:SetBackdropColor(.045, .05, .07, .97)
    managementPanel:SetBackdropBorderColor(accent())
    managementPanel:Hide()
end

local function refreshManagementPanel()
    if not managementPanel then
        return
    end
    -- Secure tab buttons cannot be shown or hidden in combat; retry on PLAYER_REGEN_ENABLED.
    if inCombat() then
        pendingSecureRefresh = true
        return
    end
    for _, button in ipairs(managementButtons) do
        button:Hide()
        button.tabID = nil
    end
    local snapshot = getSnapshot()
    local tabIDs = liveMode and liveTabIDs(currentBankType()) or {}
    if not liveMode and snapshot and snapshot.tabIDs then
        tabIDs = snapshot.tabIDs
    end
    local rows = math.max(1, math.ceil(#tabIDs / MANAGEMENT_BUTTONS_PER_ROW))
    managementPanel:SetHeight(20 + rows * 58)
    for index, tabID in ipairs(tabIDs) do
        local button = ensureManagementButton(index)
        local tab = snapshot and snapshot.tabs and snapshot.tabs[tabID]
        button.tabID = tabID
        button.tooltipName = tab and tab.name or ('Storage tab ' .. tostring(tabID))
        button.capacity = tab and tab.size
        if tab and tab.icon then
            button.icon:SetTexture(tab.icon)
        else
            button.icon:SetTexture('Interface\\Icons\\INV_Misc_Bag_08')
        end
        button.label:SetText(tab and tab.name and tostring(index) or tostring(index))
        if tabID == liveTab then
            button:SetAlpha(1)
        else
            button:SetAlpha(.65)
        end
        button:Show()
    end
end

local function toggleManagementPanel()
    buildManagementPanel()
    if not managementPanel then
        return
    end
    if managementPanel:IsShown() then
        managementPanel:Hide()
    else
        refreshManagementPanel()
        managementPanel:Show()
    end
end

-- Read-only observation of Blizzard's bank state; nothing here changes native state.
getActiveBankState = function()
    local activeType, activeTab
    local panel = getActiveBankPanel()
    if not panel or not panel.IsShown or not panel:IsShown() then
        return nil, nil
    end
    if panel.GetActiveBankType then
        local ok, value = pcall(panel.GetActiveBankType, panel)
        if ok and not isSecret(value) then
            activeType = value
        end
    end
    if panel.GetSelectedTabID then
        local ok, value = pcall(panel.GetSelectedTabID, panel)
        if ok and not isSecret(value) then
            activeTab = value
        end
    end
    return activeType, activeTab
end

verifyLiveBankState = function(bankType, tabID)
    if inCombat() or liveMode ~= true or not BankFrame or not BankFrame.IsShown
        or not BankFrame:IsShown() then
        return false
    end
    if bankType == nil or tabID == nil then
        return false
    end
    local activeType, activeTab = getActiveBankState()
    return activeType ~= nil and activeType == bankType
        and activeTab ~= nil and activeTab == tabID
end

local function resetNativeState()
    liveTab = nil
    liveTabUserSelected = false
    selectedType = nil
    liveTransactionsEnabled = false
end

local function replacementPreferred()
    local cfg = ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
    return not (type(cfg) == 'table' and cfg.autoBankOverlay == false)
end

local function replacementActive()
    return bagsEnabled() and replacementPreferred() and not usesBankBags()
end
function BW:ShouldSuppressNativeBags()
    if presentationSuspended or not replacementActive()
        or (InCombatLockdown and InCombatLockdown())
        or not BankFrame or not BankFrame.IsShown then
        return false
    end
    return BankFrame:IsShown()
end

-- Blizzard's BankFrame stays shown and fully functional; while Armory presents the bank it
-- is only made transparent. No Hide, reparent, anchor or script change touches the frame.
-- A mouse-catching Armory frame anchored TO the native bank keeps clicks from reaching
-- its invisible controls; Blizzard's frame itself is never modified.
local nativeBlocker
local function setNativeBlocker(show)
    if show then
        if not nativeBlocker then
            if inCombat() or not BankFrame then
                return
            end
            -- Child of BankFrame so it disappears with the native frame when the bank closes.
            nativeBlocker = CreateFrame('Frame', nil, BankFrame)
            nativeBlocker:SetFrameStrata('HIGH')
            nativeBlocker:SetFrameLevel(100)
            nativeBlocker:SetAllPoints(BankFrame)
            nativeBlocker:EnableMouse(true)
        end
        nativeBlocker:Show()
    elseif nativeBlocker then
        nativeBlocker:Hide()
    end
end

local function suppressNative()
    if presentationSuspended or not replacementActive() then
        return
    end
    if BankFrame and BankFrame.IsShown and BankFrame:IsShown() and BankFrame.SetAlpha then
        BankFrame:SetAlpha(0)
        nativeSuppressed = true
        setNativeBlocker(true)
    end
end

local function restoreNative()
    if nativeSuppressed and BankFrame and BankFrame.SetAlpha then
        BankFrame:SetAlpha(1)
    end
    nativeSuppressed = false
    setNativeBlocker(false)
end

local function nextPurchaseData(bankType)
    if not C_Bank or type(C_Bank.FetchNextPurchasableBankTabData) ~= 'function' then
        return nil
    end
    local ok, data = pcall(C_Bank.FetchNextPurchasableBankTabData, bankType)
    if ok and type(data) == 'table' and not isSecret(data) then
        return data
    end
    return nil
end

local function canPurchaseTab(bankType)
    if not C_Bank or type(C_Bank.CanPurchaseBankTab) ~= 'function' then
        return false
    end
    local ok, can = pcall(C_Bank.CanPurchaseBankTab, bankType)
    return ok and can == true
end

local function updatePurchaseButton()
    if not purchaseButton then
        return
    end
    if inCombat() then
        pendingSecureRefresh = true
        return
    end
    local show = liveMode and BankFrame and BankFrame.IsShown and BankFrame:IsShown()
        and not usesBankBags() and canPurchaseTab(currentBankType())
    purchaseButton:SetShown(show and true or false)
end

function BW:Refresh()
    if not frame or not frame:IsShown() then
        return
    end
    if inCombat() then
        pendingSecureRefresh = true
        return
    end
    if not C_Container or not C_Container.GetContainerNumSlots then
        liveMode = false
    end

    local bankType = currentBankType()
    if moneyText then
        if not isAccountType(bankType) then
            moneyText:SetText('')
        else
            local moneyAvailable = liveMode and BankFrame and BankFrame.IsShown
                and BankFrame:IsShown() and C_Bank
                and type(C_Bank.DoesBankTypeSupportMoneyTransfer) == 'function'
                and type(C_Bank.FetchDepositedMoney) == 'function'
            local supported = false
            if moneyAvailable then
                local ok, value = pcall(C_Bank.DoesBankTypeSupportMoneyTransfer, bankType)
                supported = ok and not isSecret(value) and value == true
            end
            local amount
            if supported then
                local ok, value = pcall(C_Bank.FetchDepositedMoney, bankType)
                if ok and not isSecret(value) and type(value) == 'number' then
                    amount = value
                end
            end
            if amount ~= nil and type(GetMoneyString) == 'function' then
                moneyText:SetText('Warband funds: ' .. GetMoneyString(amount))
            else
                moneyText:SetText('Warband funds: Unavailable')
            end
        end
    end
    local snapshot = getSnapshot()
    local bankLayout = ns.InventoryCategories and ns.InventoryCategories.GetBankLayoutSettings
        and ns.InventoryCategories:GetBankLayoutSettings(
            bankType == (Enum and Enum.BankType and Enum.BankType.Account)
                and 'Warband' or 'Character')
    local cacheViewDisabled = not liveMode
        and bankLayout and bankLayout.cacheView == 'liveOnly'
    local tabIDs = liveMode and liveTabIDs(bankType) or {}
    if cacheViewDisabled then
        tabIDs = {}
    end
    if not liveMode and snapshot and snapshot.tabIDs then
        tabIDs = snapshot.tabIDs
    end
    if liveMode and #tabIDs > 0 then
        local _, nativeTab = getActiveBankState()
        local function isListed(id)
            for _, listed in ipairs(tabIDs) do
                if listed == id then
                    return true
                end
            end
            return false
        end
        -- Follow Blizzard's selected tab unless the user picked a tab in Armory.
        if not liveTabUserSelected then
            liveTab = (nativeTab ~= nil and isListed(nativeTab)) and nativeTab or tabIDs[1]
        elseif not liveTab or not isListed(liveTab) then
            liveTab = tabIDs[1]
            liveTabUserSelected = false
        end
        liveTransactionsEnabled = verifyLiveBankState(bankType, liveTab)
    else
        liveTransactionsEnabled = false
        if not liveMode and #tabIDs > 0 then
            -- Cached browsing uses the same selected-tab variable as live mode.
            local listed = false
            for _, id in ipairs(tabIDs) do
                if id == liveTab then
                    listed = true
                end
            end
            if not listed then
                liveTab = tabIDs[1]
            end
        end
    end
    -- Every purchased tab is shown together; physical tabs are only for storage management.
    local shownTabs = {}
    for _, id in ipairs(tabIDs) do
        shownTabs[#shownTabs + 1] = id
    end
    if statusText then
        if liveMode then
            statusText:SetText('')
        else
            local timestamp = snapshot and snapshot.capturedAt
            local timestampText
            if type(timestamp) == 'number' and type(date) == 'function' then
                timestampText = date('%Y-%m-%d %H:%M', timestamp)
            end
            if cacheViewDisabled then
                statusText:SetText('READ ONLY | CACHE VIEW DISABLED')
            else
                statusText:SetText('READ ONLY | CACHED'
                    .. (timestampText and (' | ' .. timestampText) or ''))
            end
        end
    end

    local noItems
    local function renderContent(available)
    content:SetWidth(available)
    for _, header in ipairs(headers) do
        header:Hide()
    end
    for _, header in ipairs(categoryHeaders) do
        header:Hide()
    end
    local y, buttonIndex, headerIndex, categoryHeaderIndex = 0, 1, 1, 1
    local layouts = ns.InventoryCategories
    local spacing = bankLayout and bankLayout.horizontalSpacing or 4
    local step = BANK_ICON_SIZE + spacing
    local verticalSpacing = bankLayout and bankLayout.verticalSpacing or 8
    -- Columns follow the window width so resizing repacks the grid.
    local columns = math.max(1, math.floor((available + spacing) / step))

    local function placeItems(list, top)
        for index, item in ipairs(list) do
            local button = buttons[buttonIndex]
            if not button then
                button = makeButton(content)
                buttons[buttonIndex] = button
            end
            -- Scripts follow the current live/cached mode, not the mode at creation time.
            if button.configuredLive ~= liveMode then
                if liveMode then
                    configureLiveButton(button)
                else
                    configureCachedButton(button)
                end
                button.configuredLive = liveMode
            end
            button:ClearAllPoints()
            button:SetPoint('TOPLEFT', content, 'TOPLEFT',
                ((index - 1) % columns) * step,
                -(top + math.floor((index - 1) / columns) * step))
            setButtonItem(button, item, item.tabID, item.slotIndex)
            button:SetSize(BANK_ICON_SIZE, BANK_ICON_SIZE)
            button:Show()
            buttonIndex = buttonIndex + 1
        end
        return #list > 0 and (math.ceil(#list / columns) * step + verticalSpacing) or 0
    end

    local function liveItem(tabID, slot)
        local ok, itemInfo = pcall(C_Container.GetContainerItemInfo, tabID, slot)
        if ok and type(itemInfo) == 'table' and not isSecret(itemInfo) then
            return {
                id = itemInfo.itemID,
                name = itemInfo.itemName,
                link = itemInfo.hyperlink,
                icon = itemInfo.iconFileID,
                count = itemInfo.stackCount,
                quality = itemInfo.quality
            }
        end
        return nil
    end

    local categories = ns.InventoryCategories
    local matches = categories and categories.CompileSearch and categories:CompileSearch(filter)
        or function(item)
            local name = type(item.name) == 'string' and item.name or ''
            return filter == '' or string.find(string.lower(name), filter, 1, true) ~= nil
        end
    local function collectTab(tabID)
        local tab = snapshot and snapshot.tabs and snapshot.tabs[tabID]
        local slotCount = tab and tab.size or 0
        if liveMode and C_Container.GetContainerNumSlots then
            local ok, count = pcall(C_Container.GetContainerNumSlots, tabID)
            if ok and type(count) == 'number' and not isSecret(count) then
                slotCount = count
            end
        end
        local items = {}
        local liveCount = 0
        if liveMode and C_Container.GetContainerItemInfo then
            for slot = 1, slotCount do
                local item = liveItem(tabID, slot)
                if item then
                    items[slot] = item
                    liveCount = liveCount + 1
                end
            end
        end
        -- Cached data fills a tab only when live reads returned nothing for a tab that
        -- is not the one Blizzard currently has selected.
        if (not liveMode or (liveCount == 0 and tabID ~= liveTab)) and tab and tab.slots then
            for slot = 1, math.max(slotCount, tab.size or 0) do
                if tab.slots[slot] and (not liveMode or liveCount == 0) then
                    local copy = {}
                    for field, value in pairs(tab.slots[slot]) do
                        copy[field] = value
                    end
                    items[slot] = copy
                end
            end
        end
        local list = {}
        for slot = 1, slotCount do
            local item = items[slot]
            if item and matches(item) then
                item.tabID, item.slotIndex = tabID, slot
                list[#list + 1] = item
            end
        end
        return list, tab, slotCount
    end

    local function categoryHeader()
        local header = categoryHeaders[categoryHeaderIndex]
        if not header then
            header = CreateFrame('Button', nil, content)
            header:RegisterForClicks('LeftButtonUp')
            header.label = text(header, '', 13)
            header.label:SetPoint('LEFT', 0, 0)
            header:SetScript('OnClick', function(self)
                if self.categoryName and ns.InventoryCategories then
                    ns.InventoryCategories:SetCollapsed(self.categoryName,
                        not ns.InventoryCategories:IsCollapsed(self.categoryName))
                    BW:Refresh()
                end
            end)
            categoryHeaders[categoryHeaderIndex] = header
        end
        categoryHeaderIndex = categoryHeaderIndex + 1
        return header
    end

    -- Shared category configuration: when the profile is in Categories mode the bank
    -- groups the selected tab by the same categories used by Inventory.
    local useCategories = layouts and layouts.GetViewMode and layouts:GetViewMode() == 'category'
        and layouts.Group and layouts.GetOrder
    if useCategories then
        local all = {}
        for _, tabID in ipairs(shownTabs) do
            for _, item in ipairs((collectTab(tabID))) do
                all[#all + 1] = item
            end
        end
        local groups = layouts:Group(all)
        for _, name in ipairs(layouts:GetOrder()) do
            local list = groups[name]
            if list and #list > 0 then
                local header = categoryHeader()
                local collapsed = layouts:IsCollapsed(name)
                header.categoryName = name
                header:SetSize(math.max(1, available), 22)
                header:ClearAllPoints()
                header:SetPoint('TOPLEFT', content, 'TOPLEFT', 0, -y)
                header.label:SetText((collapsed and '+ ' or '') .. name .. '  (' .. #list .. ')')
                header.label:SetTextColor(accent())
                header:Show()
                y = y + 24
                if not collapsed then
                    local grouping = layouts.GetGroupBy and layouts.GroupKey and layouts:GetGroupBy(name)
                    if grouping and grouping ~= 'None' then
                        local subgroups, keys = {}, {}
                        for _, item in ipairs(list) do
                            local key = layouts:GroupKey(item, name) or 'Unknown'
                            if not subgroups[key] then
                                subgroups[key] = {}
                                keys[#keys + 1] = key
                            end
                            subgroups[key][#subgroups[key] + 1] = item
                        end
                        table.sort(keys)
                        for _, key in ipairs(keys) do
                            local sub = headers[headerIndex]
                            if not sub then
                                sub = text(content, '', 12)
                                headers[headerIndex] = sub
                            end
                            headerIndex = headerIndex + 1
                            sub:ClearAllPoints()
                            sub:SetPoint('TOPLEFT', content, 'TOPLEFT', 8, -y)
                            sub:SetText(key .. '  (' .. #subgroups[key] .. ')')
                            sub:SetTextColor(.78, .78, .82)
                            sub:Show()
                            y = y + 22
                            y = y + placeItems(subgroups[key], y)
                        end
                    else
                        y = y + placeItems(list, y)
                    end
                end
            end
        end
    else
        for _, tabID in ipairs(shownTabs) do
            local list, tab = collectTab(tabID)
            local tabName = tab and tab.name or ('Bank Tab ' .. tostring(tabID))
            local header = headers[headerIndex]
            if not header then
                header = text(content, '', 13)
                headers[headerIndex] = header
            end
            headerIndex = headerIndex + 1
            header:ClearAllPoints()
            header:SetPoint('TOPLEFT', content, 'TOPLEFT', 0, -y)
            header:SetText(tabName)
            header:SetTextColor(accent())
            header:Show()
            y = y + 24
            y = y + placeItems(list, y)
        end
    end

    noItems = buttonIndex == 1
    hideUnusedButtons(buttonIndex)
    return math.max(100, y + 20)
    end
    ns.PanelTemplate:LayoutScrollArea(scroll, content, 18, 18, 34, renderContent)
    if noItems and statusText then
        statusText:SetText(liveMode and 'No matching items'
            or (statusText:GetText() or 'READ ONLY') .. ' | No matching items')
    end
    updatePurchaseButton()
    if managementPanel and managementPanel:IsShown() then
        refreshManagementPanel()
    end
end

function BW:PositionKey()
    return isAccountType(currentBankType()) and 'warbandBank' or 'characterBank'
end

function BW:ClampToScreen()
    if not frame or inCombat() then return end
    if ns.InventoryCategories and ns.InventoryCategories.ClampToScreen then
        ns.InventoryCategories:ClampToScreen(frame)
    end
end

function BW:ResetPosition()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    ArmoryPrototypeDB.bankWindowPos = nil
    if ns.InventoryCategories and ns.InventoryCategories.ClearWindowPosition then
        ns.InventoryCategories:ClearWindowPosition('characterBank')
        ns.InventoryCategories:ClearWindowPosition('warbandBank')
    end
    if frame and inCombat() then
        pendingLayout = true
    elseif frame then
        frame:ClearAllPoints()
        local width = UIParent:GetWidth() or 1024
        frame:SetPoint('CENTER', UIParent, 'CENTER', -(width*.30), 0)
        BW:ClampToScreen()
    end
end

function BW:Build()
    if frame then
        return
    end
    frame = CreateFrame('Frame', 'ArmoryBankOverlay', UIParent, 'BackdropTemplate')
    local bankTypeName = isAccountType(currentBankType()) and 'Warband' or 'Character'
    local initialLayout = ns.InventoryCategories:GetBankLayoutSettings(bankTypeName)
    frame:SetSize(initialLayout.windowWidth, initialLayout.windowHeight)
    frame:SetResizable(true)
    ns.InventoryCategories:TrackWindowResizeBounds(frame, function()
        if scroll and content and frame:IsShown() then BW:Refresh() end
    end)
    local function positionDefault()
        local width = UIParent:GetWidth() or 1024
        frame:ClearAllPoints()
        frame:SetPoint('CENTER', UIParent, 'CENTER', -(width * .30), 0)
    end
    positionDefault()
    -- Legacy global position is only a fallback; profile positions take precedence.
    local saved = ArmoryPrototypeDB and ArmoryPrototypeDB.bankWindowPos
    if type(saved) == 'table'
        and type(saved.left) == 'number' and type(saved.top) == 'number' then
        frame:ClearAllPoints()
        frame:SetPoint('TOPLEFT', UIParent, 'BOTTOMLEFT', saved.left, saved.top)
    end
    if ns.InventoryCategories and ns.InventoryCategories.GetWindowPosition then
        ns.InventoryCategories:ApplyWindowPosition(BW:PositionKey(), frame)
    end
    BW:ClampToScreen()
    frame:SetFrameStrata('DIALOG')
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:RegisterForDrag('LeftButton')
    frame:SetScript('OnDragStart', function(self)
        if not InCombatLockdown or not InCombatLockdown() then
            self:StartMoving()
        end
    end)
    frame:SetScript('OnDragStop', function(self)
        self:StopMovingOrSizing()
        BW:ClampToScreen()
        local layouts = ns.InventoryCategories
        if layouts and layouts.CaptureWindowPosition then
            local saved, message = layouts:CaptureWindowPosition(BW:PositionKey(), self)
            if not saved and message and message ~= BW.lastPositionMessage then
                BW.lastPositionMessage = message
                print('Armory: Window position is kept for this session only. ' .. tostring(message))
            end
        end
    end)
    frame:SetBackdrop({
        bgFile = 'Interface\\Buttons\\WHITE8X8',
        edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border',
        edgeSize = 16,
        insets = {left = 5, right = 5, top = 5, bottom = 5}
    })
    frame:SetBackdropColor(.045, .05, .07, .97)
    frame:SetBackdropBorderColor(accent())

    local title = text(frame, 'ARMORY BANK', 16)
    title:SetPoint('TOPLEFT', 18, -16)
    title:SetTextColor(accent())

    moneyText = text(frame, '', 10)
    moneyText:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', -42, -17)
    moneyText:SetTextColor(.82, .84, .88)

    statusText = text(frame, 'CACHED BANK', 10)
    statusText:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', -42, -34)
    statusText:SetTextColor(.72, .74, .78)

    local close = CreateFrame('Button', nil, frame, 'UIPanelCloseButton')
    close:SetPoint('TOPRIGHT', -2, -2)
    close:SetScript('OnClick', function()
        -- Same path as Escape: close the native banker interaction so Blizzard's bank
        -- is never left visible after Armory's window is dismissed.
        if liveMode and BankFrame and BankFrame.IsShown and BankFrame:IsShown()
            and type(HideUIPanel) == 'function' then
            HideUIPanel(BankFrame)
        end
        if frame:IsShown() then
            frame:Hide()
        end
    end)

    local bagButton = CreateFrame('Button', nil, frame)
    bagButton:SetSize(22, 22)
    bagButton:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', 17, 10)
    local bagIcon = bagButton:CreateTexture(nil, 'ARTWORK')
    bagIcon:SetAllPoints()
    bagIcon:SetTexture('Interface\\Icons\\INV_Misc_Bag_08')
    bagButton:SetScript('OnEnter', function()
        GameTooltip:SetOwner(bagButton, 'ANCHOR_RIGHT')
        GameTooltip:SetText(isAccountType(currentBankType()) and 'Warband Bank Tabs' or 'Character Bank Tabs')
        GameTooltip:Show()
    end)
    bagButton:SetScript('OnLeave', function()
        GameTooltip:Hide()
    end)
    bagButton:SetScript('OnClick', toggleManagementPanel)

    settingsButton = CreateFrame('Button', nil, frame)
    settingsButton:SetSize(20, 20)
    settingsButton:SetPoint('LEFT', bagButton, 'RIGHT', 7, 0)
    local gearIcon = settingsButton:CreateTexture(nil, 'ARTWORK')
    gearIcon:SetAllPoints()
    gearIcon:SetTexture('Interface\\Buttons\\UI-OptionsButton')
    gearIcon:SetVertexColor(.78, .65, .38)
    settingsButton:SetScript('OnEnter', function()
        gearIcon:SetVertexColor(1, .83, .42)
        GameTooltip:SetOwner(settingsButton, 'ANCHOR_RIGHT')
        GameTooltip:SetText('Bank Settings')
        GameTooltip:Show()
    end)
    settingsButton:SetScript('OnLeave', function()
        gearIcon:SetVertexColor(.78, .65, .38)
        GameTooltip:Hide()
    end)
    settingsButton:SetScript('OnClick', function()
        if not ns.OpenSettingsPage then
            return
        end
        local subpage = currentBankType() == (Enum and Enum.BankType and Enum.BankType.Account)
            and 'Warband Bank' or 'Character Bank'
        ns.OpenSettingsPage('Bags', subpage)
    end)

    local characterTab = CreateFrame('Button', nil, frame, 'UIPanelButtonTemplate,SecureActionButtonTemplate')
    characterTab:SetAttribute('type', 'click')
    characterTab:SetSize(150, 24)
    characterTab:SetPoint('TOPLEFT', 18, -48)
    characterTab:SetText('Character Bank')
    characterTab:SetScript('PreClick', function(self)
        setClickTarget(self, liveMode and nativeTypeButton(Enum.BankType.Character) or nil)
    end)
    characterTab:SetScript('PostClick', function()
        selectedType = Enum and Enum.BankType and Enum.BankType.Character
        liveTab = nil
        liveTabUserSelected = false
        liveTransactionsEnabled = false
        BW:Refresh()
        if scheduleRefresh then scheduleRefresh() end
    end)

    local warbandTab = CreateFrame('Button', nil, frame, 'UIPanelButtonTemplate,SecureActionButtonTemplate')
    warbandTab:SetAttribute('type', 'click')
    warbandTab:SetSize(150, 24)
    warbandTab:SetPoint('LEFT', characterTab, 'RIGHT', 8, 0)
    warbandTab:SetText('Warband Bank')
    warbandTab:SetScript('PreClick', function(self)
        setClickTarget(self, liveMode and nativeTypeButton(Enum.BankType.Account) or nil)
    end)
    warbandTab:SetScript('PostClick', function()
        selectedType = Enum and Enum.BankType and Enum.BankType.Account
        liveTab = nil
        liveTabUserSelected = false
        liveTransactionsEnabled = false
        BW:Refresh()
        if scheduleRefresh then scheduleRefresh() end
    end)

    -- Purchase "+" clicks Blizzard's own purchase button, which shows the native
    -- confirmation with the live cost. Armory never purchases anything itself.
    purchaseButton = CreateFrame('Button', nil, frame, 'UIPanelButtonTemplate,SecureActionButtonTemplate')
    purchaseButton:SetAttribute('type', 'click')
    purchaseButton:SetSize(26, 24)
    purchaseButton:SetPoint('LEFT', warbandTab, 'RIGHT', 8, 0)
    purchaseButton:SetText('+')
    purchaseButton:Hide()
    purchaseButton:SetScript('OnEnter', function(self)
        local bankType = currentBankType()
        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
        GameTooltip:SetText(isAccountType(bankType) and 'Purchase Warband Bank Tab'
            or 'Purchase Character Bank Tab')
        local data = nextPurchaseData(bankType)
        local cost = data and data.tabCost
        if type(cost) == 'number' and not isSecret(cost) and type(GetMoneyString) == 'function' then
            GameTooltip:AddLine('Cost: ' .. GetMoneyString(cost), 1, 1, 1)
        end
        GameTooltip:AddLine('Opens Blizzard\'s purchase confirmation.', .8, .8, .8)
        GameTooltip:AddLine('Nothing is purchased until you confirm.', .8, .8, .8)
        GameTooltip:Show()
    end)
    purchaseButton:SetScript('OnLeave', function()
        GameTooltip:Hide()
    end)
    purchaseButton:SetScript('PreClick', function(self)
        local activeType = getActiveBankState()
        local target = activeType ~= nil and activeType == currentBankType()
            and nativePurchaseButton() or nil
        setClickTarget(self, target)
    end)
    purchaseButton:SetScript('PostClick', function()
        -- If the secure delegate did not raise Blizzard's confirmation, request the same
        -- native confirmation directly. Nothing is purchased until the player accepts it.
        if inCombat() or not liveMode then
            return
        end
        if type(StaticPopup_Visible) == 'function' and StaticPopup_Visible('CONFIRM_BUY_BANK_TAB') then
            return
        end
        local bankType = currentBankType()
        if bankType ~= nil and canPurchaseTab(bankType) and type(StaticPopup_Show) == 'function'
            and StaticPopupDialogs and StaticPopupDialogs.CONFIRM_BUY_BANK_TAB then
            StaticPopup_Show('CONFIRM_BUY_BANK_TAB', nil, nil, {bankType = bankType})
        end
    end)

    search = CreateFrame('EditBox', nil, frame, 'InputBoxTemplate')
    search:SetSize(180, 24)
    search:SetPoint('TOPLEFT', frame, 'TOPLEFT', 18, -82)
    search:SetAutoFocus(false)
    search:SetTextInsets(5, 18, 0, 0)
    search:SetScript('OnEnter', function(self)
        if ns.InventoryCategories and ns.InventoryCategories.ShowSearchHelp then ns.InventoryCategories:ShowSearchHelp(self) end
    end)
    search:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)
    local clear = CreateFrame('Button', nil, search)
    clear:SetSize(16, 16)
    clear:SetPoint('RIGHT', search, 'RIGHT', -3, 0)
    clear:SetFrameLevel(search:GetFrameLevel()+2)
    local clearLabel = clear:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
    clearLabel:SetPoint('CENTER')
    clearLabel:SetText('X')
    clearLabel:SetTextColor(.95, .65, .35)
    clear:SetScript('OnClick', function()
        search:SetText('')
        search:ClearFocus()
    end)
    clear:Hide()
    local searchUpdateSerial = 0
    search:SetScript('OnTextChanged', function(self)
        local value = self:GetText() or ''
        filter = string.lower(value)
        if value ~= '' then
            clear:Show()
        else
            clear:Hide()
        end
        searchUpdateSerial = searchUpdateSerial + 1
        local serial = searchUpdateSerial
        local function update()
            if serial == searchUpdateSerial then BW:Refresh() end
        end
        if C_Timer and type(C_Timer.After) == 'function' then C_Timer.After(.15, update) else update() end
    end)
    search:SetScript('OnEscapePressed', function(self)
        self:ClearFocus()
    end)

    scroll = CreateFrame('ScrollFrame', nil, frame, 'UIPanelScrollFrameTemplate')
    scroll:SetPoint('TOPLEFT', 18, -116)
    scroll:SetPoint('BOTTOMRIGHT', -34, 18)
    content = CreateFrame('Frame', nil, scroll)
    content:SetSize(468, 100)
    scroll:SetScrollChild(content)

    local resize = CreateFrame('Button', nil, frame)
    resize:SetSize(19, 19)
    resize:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -3, 3)
    resize:SetFrameLevel(frame:GetFrameLevel() + 10)
    local grip = resize:CreateTexture(nil, 'OVERLAY')
    grip:SetAllPoints()
    grip:SetTexture('Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up')
    local function syncContentWidth()
        local width = scroll:GetWidth()
        if type(width) == 'number' and width > 1 then
            content:SetWidth(width)
        end
    end
    resize:SetScript('OnMouseDown', function(self, button)
        if button ~= 'LeftButton' or inCombat() then
            return
        end
        self.resizing = true
        self.elapsed = 0
        frame:StartSizing('BOTTOMRIGHT')
    end)
    resize:SetScript('OnUpdate', function(self, elapsed)
        if not self.resizing then
            return
        end
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed < .10 then
            return
        end
        self.elapsed = 0
        syncContentWidth()
        BW:Refresh()
    end)
    resize:SetScript('OnMouseUp', function(self)
        if not self.resizing then
            return
        end
        self.resizing = false
        frame:StopMovingOrSizing()
        syncContentWidth()
        BW:ClampToScreen()
        -- Dimensions persist only on release, to the active editable profile.
        local bankTypeName = currentBankType() == (Enum and Enum.BankType and Enum.BankType.Account)
            and 'Warband' or 'Character'
        local layouts = ns.InventoryCategories
        if layouts and layouts.SetBankLayoutOption then
            local widthSaved, widthMessage = layouts:SetBankLayoutOption(bankTypeName, 'windowWidth', math.floor(frame:GetWidth() + .5))
            local heightSaved, heightMessage = layouts:SetBankLayoutOption(bankTypeName, 'windowHeight', math.floor(frame:GetHeight() + .5))
            if not widthSaved or not heightSaved then
                print('Armory: ' .. tostring(widthMessage or heightMessage))
            end
        end
        BW:Refresh()
    end)
    frame:HookScript('OnSizeChanged', function()
        if not resize.resizing then
            syncContentWidth()
        end
    end)    frame:SetScript('OnHide', function()
        if managementPanel then
            managementPanel:Hide()
        end
        if not presentationSuspended then
            restoreNative()
        end
    end)
    frame:SetScript('OnShow', function()
        if liveMode then
            suppressNative()
        end
        BW:Refresh()
    end)
    frame:Hide()
end

function BW:ApplyLayoutSettings()
    local bankTypeName = currentBankType() ==
        (Enum and Enum.BankType and Enum.BankType.Account)
        and 'Warband' or 'Character'
    local layout = ns.InventoryCategories and ns.InventoryCategories.GetBankLayoutSettings
        and ns.InventoryCategories:GetBankLayoutSettings(bankTypeName)
    if not layout then
        return
    end
    BANK_ICON_SIZE = layout.itemSize or 40
    if frame and inCombat() then
        pendingLayout = true
    elseif frame then
        ns.InventoryCategories:RefreshWindowResizeBounds(frame)
        local minWidth, minHeight, maxWidth, maxHeight =
            ns.InventoryCategories:GetWindowResizeBounds(frame)
        frame:SetSize(
            math.max(minWidth, math.min(maxWidth, layout.windowWidth)),
            math.max(minHeight, math.min(maxHeight, layout.windowHeight)))
        ns.InventoryCategories:ApplyWindowPosition(BW:PositionKey(), frame)
        BW:ClampToScreen()
        BW:Refresh()
    end
end

function BW:Toggle()
    if not bagsEnabled() then
        print('Armory: Bags module is disabled; Blizzard bank remains active.')
        return
    end
    BW:Build()
    if frame:IsShown() then
        frame:Hide()
    else
        resetNativeState()
        liveMode = BankFrame and BankFrame.IsShown and BankFrame:IsShown() or false
        BW:Refresh()
        frame:Show()
    end
end

local refreshToken = 0
scheduleRefresh = function()
    refreshToken = refreshToken + 1
    local token = refreshToken
    local function step(attempt)
        if token ~= refreshToken or not frame or not frame:IsShown() then
            return
        end
        BW:Refresh()
        -- Blizzard initializes its bank panel over several frames; retry briefly while unverified.
        if liveMode and not liveTransactionsEnabled and attempt < 6
            and BankFrame and BankFrame.IsShown and BankFrame:IsShown()
            and C_Timer and C_Timer.After then
            C_Timer.After(0.25, function() step(attempt + 1) end)
        end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0, function() step(1) end)
    else
        step(1)
    end
end

function BW:ShowOverlay()
    if not bagsEnabled() then
        return
    end
    BW:Build()
    if not (frame:IsShown() and liveMode) then
        resetNativeState()
        liveMode = true
        frame:Show()
    end
    suppressNative()
    scheduleRefresh()
end

function BW:HideOverlay()
    if frame then
        frame:Hide()
    end
    presentationSuspended = false
    resumeOverlay = false
    restoreNative()
end

-- Turns Armory bank presentation on or off; Blizzard's bank is restored when off.
function BW:SetReplacement(enabled)
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    ArmoryPrototypeDB.inventoryUI = ArmoryPrototypeDB.inventoryUI or {mode = 'category', scale = 1}
    ArmoryPrototypeDB.inventoryUI.autoBankOverlay = enabled == true
    if enabled then
        if BankFrame and BankFrame.IsShown and BankFrame:IsShown() and bagsEnabled() then
            BW:ShowOverlay()
        end
    else
        BW:HideOverlay()
    end
end

local function onNativeBankShown()
    if replacementActive() then
        BW:ShowOverlay()
    elseif frame and frame:IsShown() and liveMode then
        scheduleRefresh()
    end
end

local function onNativeBankHidden()
    local wasLive = liveMode
    resetNativeState()
    if wasLive then
        BW:HideOverlay()
    else
        presentationSuspended = false
        resumeOverlay = false
        restoreNative()
    end
end

-- Blizzard's tab editor is a child of the bank panel, so the native bank is shown while
-- it is open and Armory's presentation returns when the editor closes.
local function onEditorShown()
    if not nativeSuppressed and not (frame and frame:IsShown() and liveMode) then
        return
    end
    presentationSuspended = true
    restoreNative()
    if frame and frame:IsShown() then
        resumeOverlay = true
        frame:Hide()
    end
end

local function onEditorHidden()
    if not presentationSuspended then
        return
    end
    presentationSuspended = false
    local resume = resumeOverlay
    resumeOverlay = false
    if resume and frame and BankFrame and BankFrame.IsShown and BankFrame:IsShown()
        and replacementActive() then
        liveMode = true
        frame:Show()
        scheduleRefresh()
    end
end

-- Post-hooks only observe Blizzard's bank; they never change its type or tab.
local hooked = {}
local function installNativeHooks()
    if not BankFrame then
        return
    end
    if not hooked.frame and BankFrame.HookScript then
        hooked.frame = true
        BankFrame:HookScript('OnShow', onNativeBankShown)
        BankFrame:HookScript('OnHide', onNativeBankHidden)
    end
    local panel = getActiveBankPanel()
    if panel and not hooked.panel and hooksecurefunc then
        hooked.panel = true
        local function onPanelChanged()
            if frame and frame:IsShown() and liveMode then
                scheduleRefresh()
            end
        end
        if type(panel.SelectTab) == 'function' then
            hooksecurefunc(panel, 'SelectTab', onPanelChanged)
        end
        if type(panel.SetBankType) == 'function' then
            hooksecurefunc(panel, 'SetBankType', onPanelChanged)
        end
    end
    local menu = panel and panel.TabSettingsMenu
    if menu and not hooked.menu and menu.HookScript then
        hooked.menu = true
        menu:HookScript('OnShow', onEditorShown)
        menu:HookScript('OnHide', onEditorHidden)
    end
end

local event = CreateFrame('Frame')
event:RegisterEvent('PLAYER_LOGIN')
event:RegisterEvent('BANKFRAME_OPENED')
event:RegisterEvent('BANKFRAME_CLOSED')
event:RegisterEvent('BANK_TABS_CHANGED')
event:RegisterEvent('PLAYERBANKSLOTS_CHANGED')
event:RegisterEvent('PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED')
event:RegisterEvent('ACCOUNT_MONEY')
event:RegisterEvent('BAG_UPDATE_DELAYED')
event:RegisterEvent('PLAYER_REGEN_ENABLED')
event:RegisterEvent('GET_ITEM_INFO_RECEIVED')
event:RegisterEvent('ITEM_DATA_LOAD_RESULT')
local searchMetadataRefreshScheduled = false
event:SetScript('OnEvent', function(_, eventName)
    if eventName == 'GET_ITEM_INFO_RECEIVED' or eventName == 'ITEM_DATA_LOAD_RESULT' then
        if filter ~= '' and frame and frame:IsShown() and not searchMetadataRefreshScheduled then
            searchMetadataRefreshScheduled = true
            local function refreshSearch()
                searchMetadataRefreshScheduled = false
                if frame and frame:IsShown() then BW:Refresh() end
            end
            if C_Timer and type(C_Timer.After) == 'function' then C_Timer.After(.15, refreshSearch) else refreshSearch() end
        end
    elseif eventName == 'PLAYER_LOGIN' then
        installNativeHooks()
    elseif eventName == 'BANKFRAME_OPENED' then
        installNativeHooks()
        onNativeBankShown()
    elseif eventName == 'BANKFRAME_CLOSED' then
        onNativeBankHidden()
    elseif eventName == 'PLAYER_REGEN_ENABLED' then
        if pendingLayout then
            pendingLayout = false
            BW:ApplyLayoutSettings()
        end
        if pendingSecureRefresh then
            pendingSecureRefresh = false
            if frame and frame:IsShown() then
                BW:Refresh()
            end
        end
    elseif frame and frame:IsShown() then
        BW:Refresh()
    end
end)
installNativeHooks()

SLASH_ARMORYBANK1 = '/armorybank'
SlashCmdList.ARMORYBANK = function(msg)
    msg = (msg or ''):lower():match('^%s*(.-)%s*$')
    if msg == 'auto' or msg == 'armory' then
        BW:SetReplacement(true)
        print('Armory bank presentation: ON (Blizzard bank remains active underneath)')
        return
    elseif msg == 'blizzard' then
        BW:SetReplacement(false)
        print('Armory bank presentation: OFF (Blizzard bank only)')
        return
    end
    BW:Toggle()
end

SLASH_ARMORYBANKSEARCH1 = '/armorybanksearch'
SlashCmdList.ARMORYBANKSEARCH = function(msg)
    if not ns.BankData or not ns.BankData.SearchAll then
        print('Armory: Bank cache is unavailable.')
        return
    end
    local term = (msg or ''):match('^%s*(.-)%s*$')
    local results = ns.BankData:SearchAll(term)
    print('Armory Bank Search: ' .. #results .. ' cached match(es)' .. (term ~= '' and (' for "' .. term .. '"') or ''))
    for index = 1, math.min(10, #results) do
        local result = results[index]
        print(('  %d. %s | %s | %s'):format(index, result.character,
            result.tabName or 'Unknown tab', result.item.name or 'Unknown item'))
    end
    if #results > 10 then
        print('  ... ' .. (#results - 10) .. ' more')
    end
end

SLASH_ARMORYTRIAGE1 = '/armorytriage'
SlashCmdList.ARMORYTRIAGE = function()
    if not ns.BankData or not ns.BankData.GetTriageCandidates then
        print('Armory: Bank triage is unavailable.')
        return
    end
    local candidates = ns.BankData:GetTriageCandidates()
    print('Armory Triage: ' .. #candidates .. ' cached poor-quality candidate(s); no items will be moved or sold.')
    for index = 1, math.min(10, #candidates) do
        local candidate = candidates[index]
        print(('  %d. %s | %s | %s'):format(index, candidate.character,
            candidate.tabName or 'Unknown tab', candidate.item.name or 'Unknown item'))
    end
end

SLASH_ARMORYBANKPOSITION1 = '/armorybankposition'
SlashCmdList.ARMORYBANKPOSITION = function(msg)
    msg = (msg or ''):lower():match('^%s*(.-)%s*$')
    if msg == 'reset' then
        BW:ResetPosition()
        print('Armory: Bank window position reset.')
    else
        BW:ClampToScreen()
        print('Armory: use /armorybankposition reset to restore the safe default.')
    end
end
