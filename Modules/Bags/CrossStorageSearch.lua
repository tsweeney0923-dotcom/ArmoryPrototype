local _, ns = ...
ns.CrossStorageSearch = ns.CrossStorageSearch or {}
local S = ns.CrossStorageSearch

local frame, search, scroll, content
local filter = ''
local rows = {}
local searchGeneration = 0

local function text(parent, value, size)
    local font = parent:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    font:SetFont(STANDARD_TEXT_FONT, size or 11, 'OUTLINE')
    font:SetText(value or '')
    return font
end

local function isSecret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value)
end

function S:Collect(checkpoint, query)
    local results = {}
    local searchTerm = query == nil and filter or query
    local categories = ns.InventoryCategories
    local matches = categories and categories.CompileSearch and categories:CompileSearch(searchTerm)
        or function(item)
            local name = type(item.name) == 'string' and item.name or ''
            return searchTerm == '' or string.find(string.lower(name), searchTerm, 1, true) ~= nil
        end
    if ns.InventoryData and ns.InventoryData.GetCharacters then
        for characterKey in pairs(ns.InventoryData:GetCharacters()) do
            for _, item in ipairs(ns.InventoryData:GetItems(characterKey)) do
                local name = type(item.name) == 'string' and item.name or ''
                if matches(item) then
                    results[#results+1] = {
                        icon = item.icon,
                        name = name,
                        quantity = item.count,
                        character = characterKey,
                        location = 'Inventory',
                        cached = true,
                        editable = characterKey == ns.InventoryData:GetKey(),
                        id = item.id,
                        identity = item.identity,
                        guid = item.guid,
                        link = item.link,
                        quality = item.quality
                    }
                end
                if checkpoint then checkpoint() end
            end
            if checkpoint then checkpoint() end
        end
    end
    if ns.BankData and ns.BankData.SearchAll then
        for _, result in ipairs(ns.BankData:SearchAll(searchTerm, checkpoint)) do
            results[#results+1] = {
                icon = result.item and result.item.icon,
                name = result.item and result.item.name or '',
                quantity = result.item and result.item.count,
                character = result.character,
                location = result.bankType == 'Account'
                    and ('Warband | ' .. (result.tabName or 'Unknown tab'))
                    or ('Character Bank | ' .. (result.tabName or 'Unknown tab')),
                cached = true,
                id = result.item and result.item.id,
                identity = nil,
                guid = nil,
                link = result.item and result.item.link,
                quality = result.item and result.item.quality
            }
            if checkpoint then checkpoint() end
        end
    end
    table.sort(results, function(a, b)
        local ak = tostring(a.name) .. tostring(a.character) .. tostring(a.location)
        local bk = tostring(b.name) .. tostring(b.character) .. tostring(b.location)
        return ak < bk
    end)
    return results
end

function S:CancelSearch()
    searchGeneration = searchGeneration + 1
end

function S:RunIncremental(query, consume, schedule)
    self:CancelSearch()
    local generation = searchGeneration
    local data = ns.InventoryData
    local bank = ns.BankData
    local inventoryRevision = data and data.GetRevision and data:GetRevision()
    local bankRevision = bank and bank.GetRevision and bank:GetRevision()
    local worker = coroutine.create(function()
        local function checkpoint() coroutine.yield() end
        local results = self:Collect(checkpoint, query)
        consume(results, checkpoint)
    end)
    local function step()
        if generation ~= searchGeneration then return end
        if (data and data.GetRevision and data:GetRevision() ~= inventoryRevision)
            or (bank and bank.GetRevision and bank:GetRevision() ~= bankRevision) then
            self:RunIncremental(query, consume, schedule)
            return
        end
        repeat
            for _ = 1, 40 do
                local ok, message = coroutine.resume(worker)
                if not ok then error(message) end
                if coroutine.status(worker) == 'dead' then return end
            end
            if schedule then schedule(step); return end
        until generation ~= searchGeneration
    end
    step()
end

local refreshRows
local function renderRows(results, checkpoint)
    for _, row in ipairs(rows) do
        row:Hide()
        checkpoint()
    end
    local y = 0
    for index, result in ipairs(results) do
        local row = rows[index]
        if not row then
            row = CreateFrame('Button', nil, content)
            row:SetSize(520, 42)
            row.icon = row:CreateTexture(nil, 'ARTWORK')
            row.icon:SetPoint('LEFT', 4, 0)
            row.icon:SetSize(36, 36)
            row.nameText = text(row, '', 12)
            row.nameText:SetPoint('TOPLEFT', 48, -5)
            row.locationText = text(row, '', 10)
            row.locationText:SetPoint('BOTTOMLEFT', 48, 5)
            row.locationText:SetTextColor(.75, .75, .70)
            row.quantityText = text(row, '', 11)
            row.quantityText:SetPoint('RIGHT', -8, 0)
            row:SetScript('OnEnter', function(self)
                GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
                GameTooltip:SetText(self.result.name or '')
                GameTooltip:AddLine(self.result.location or '')
                GameTooltip:AddLine(self.result.character or '')
                GameTooltip:AddLine(
                    self.result.cached and 'CACHED SNAPSHOT' or 'CURRENT CHARACTER SNAPSHOT',
                    1, .7, .3
                )
                GameTooltip:Show()
            end)
            row:SetScript('OnLeave', function()
                GameTooltip:Hide()
            end)
            row:SetScript('OnClick', function(self)
                if not self.result.editable then
                    print('Armory: Cached items are read-only.')
                    return
                end
                if not ns.Triage or not ns.Triage.categories
                    or not MenuUtil or not MenuUtil.CreateContextMenu then
                    return
                end
                local item = self.result
                MenuUtil.CreateContextMenu(self, function(_, root)
                    root:CreateTitle('Obsidian Triage')
                    for _, category in ipairs(ns.Triage.categories) do
                        root:CreateButton(category, function()
                            ns.Triage:SetManual(item, category)
                            refreshRows()
                        end)
                    end
                    root:CreateDivider()
                    local protected = ns.Triage:IsProtected(item)
                    root:CreateButton(protected and 'Remove Protection' or 'Protect Item', function()
                        ns.Triage:SetProtected(item, not protected)
                        refreshRows()
                    end)
                    root:CreateButton('Clear Manual Class', function()
                        ns.Triage:SetManual(item, nil)
                        refreshRows()
                    end)
                    root:CreateDivider()
                    local note = ns.Triage:GetNote(item)
                    root:CreateButton(note and 'Edit Personal Note' or 'Add Personal Note', function()
                        ns.Triage:EditNote(item)
                    end)
                    if note then
                        root:CreateButton('Remove Personal Note', function()
                            ns.Triage:SetNote(item, nil)
                            refreshRows()
                        end)
                    end
                    local reservation = ns.Triage:GetCraftingReservation(item)
                    root:CreateDivider()
                    root:CreateButton(reservation and ('Clear Crafting Reservation ('..reservation..')') or 'Reserve 1 for Crafting', function()
                        if reservation then ns.Triage:SetCraftingReservation(item, nil)
                        else ns.Triage:SetCraftingReservation(item, 1) end
                        refreshRows()
                    end)
                end)
            end)
            rows[index] = row
        end
        row.result = result
        row:ClearAllPoints()
        row:SetPoint('TOPLEFT', content, 'TOPLEFT', 0, -y)
        row.icon:SetTexture(result.icon or 134400)
        row.nameText:SetText(result.name)
        row.locationText:SetText(result.location .. ' | ' .. result.character)
        row.quantityText:SetText(type(result.quantity) == 'number' and tostring(result.quantity) or '')
        row:Show()
        y = y + 44
        checkpoint()
    end
    content:SetHeight(math.max(100, y))
end

refreshRows = function()
    if not content then return end
    local schedule
    if C_Timer and type(C_Timer.After) == 'function' then
        schedule = function(callback) C_Timer.After(0, callback) end
    end
    S:RunIncremental(filter, renderRows, schedule)
end

function S:Build()
    if frame then
        return
    end
    frame = CreateFrame('Frame', 'ArmoryCrossStorageSearch', UIParent, 'BackdropTemplate')
    frame:SetSize(620, 520)
    frame:SetPoint('CENTER', UIParent, 'CENTER', 260, 0)
    frame:SetFrameStrata('DIALOG')
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag('LeftButton')
    frame:SetScript('OnDragStart', function(self)
        if not InCombatLockdown or not InCombatLockdown() then
            self:StartMoving()
        end
    end)
    frame:SetScript('OnDragStop', function(self)
        self:StopMovingOrSizing()
    end)
    frame:SetBackdrop({
        bgFile = 'Interface\\Buttons\\WHITE8X8',
        edgeFile = 'Interface\\Tooltips\\UI-Tooltip-Border',
        edgeSize = 16
    })
    frame:SetBackdropColor(.045, .05, .07, .97)
    local r, g, b = .86, .67, .32
    if ns.GetAccentColor then
        r, g, b = ns.GetAccentColor()
    end
    frame:SetBackdropBorderColor(r, g, b, 1)
    local title = text(frame, 'CROSS-STORAGE SEARCH', 16)
    title:SetPoint('TOPLEFT', 18, -16)
    title:SetTextColor(r, g, b)
    local close = CreateFrame('Button', nil, frame, 'UIPanelCloseButton')
    close:SetPoint('TOPRIGHT', -4, -4)
    search = CreateFrame('EditBox', nil, frame, 'InputBoxTemplate')
    search:SetSize(300, 24)
    search:SetPoint('TOPLEFT', 18, -48)
    search:SetAutoFocus(false)
    search:SetTextInsets(5, 20, 0, 0)
    search:SetScript('OnEnter', function(self)
        if ns.InventoryCategories and ns.InventoryCategories.ShowSearchHelp then ns.InventoryCategories:ShowSearchHelp(self) end
    end)
    search:SetScript('OnLeave', function() if GameTooltip then GameTooltip:Hide() end end)
    local clear = CreateFrame('Button', nil, search)
    clear:SetSize(16, 16)
    clear:SetPoint('RIGHT', -3, 0)
    clear:SetText('X')
    clear:Hide()
    clear:SetScript('OnClick', function()
        search:SetText('')
        search:ClearFocus()
    end)
    local searchUpdateSerial = 0
    search:SetScript('OnTextChanged', function(self)
        filter = string.lower(self:GetText() or '')
        S:CancelSearch()
        if filter == '' then clear:Hide() else clear:Show() end
        searchUpdateSerial = searchUpdateSerial + 1
        local serial = searchUpdateSerial
        local function update()
            if serial == searchUpdateSerial then refreshRows() end
        end
        if C_Timer and type(C_Timer.After) == 'function' then C_Timer.After(.15, update) else update() end
    end)
    search:SetScript('OnEscapePressed', function(self)
        self:ClearFocus()
        if frame then frame:Hide() end
    end)
    scroll = CreateFrame('ScrollFrame', nil, frame, 'UIPanelScrollFrameTemplate')
    scroll:SetPoint('TOPLEFT', 18, -82)
    scroll:SetPoint('BOTTOMRIGHT', -34, 18)
    content = CreateFrame('Frame', nil, scroll)
    content:SetSize(560, 100)
    scroll:SetScrollChild(content)
    frame:SetScript('OnShow', refreshRows)
    frame:SetScript('OnHide', function() S:CancelSearch() end)
    if UISpecialFrames then table.insert(UISpecialFrames, frame:GetName()) end
    frame:Hide()
end

local metadataEvents = CreateFrame('Frame')
metadataEvents:RegisterEvent('GET_ITEM_INFO_RECEIVED')
metadataEvents:RegisterEvent('ITEM_DATA_LOAD_RESULT')
for _, eventName in ipairs({
    'BAG_UPDATE_DELAYED', 'BANKFRAME_OPENED', 'BANK_TABS_CHANGED',
    'PLAYERBANKSLOTS_CHANGED', 'PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED'
}) do
    metadataEvents:RegisterEvent(eventName)
end
local refreshSerial = 0
local sourceRefreshPending = false
metadataEvents:SetScript('OnEvent', function(_, eventName)
    if not frame or not frame:IsShown() then return end
    local metadata = eventName == 'GET_ITEM_INFO_RECEIVED' or eventName == 'ITEM_DATA_LOAD_RESULT'
    if metadata and filter == '' and not sourceRefreshPending then return end
    if not metadata then
        S:CancelSearch()
        sourceRefreshPending = true
    end
    refreshSerial = refreshSerial + 1
    local serial = refreshSerial
    local function update()
        if serial ~= refreshSerial then return end
        sourceRefreshPending = false
        if frame and frame:IsShown() then refreshRows() end
    end
    if C_Timer and type(C_Timer.After) == 'function' then
        C_Timer.After(sourceRefreshPending and .7 or .15, update)
    else update() end
end)

function S:Toggle()
    S:Build()
    if frame:IsShown() then
        frame:Hide()
    else
        frame:Show()
    end
end

SLASH_ARMORYSTORAGESEARCH1 = '/armorysearch'
SlashCmdList.ARMORYSTORAGESEARCH = function()
    S:Toggle()
end
