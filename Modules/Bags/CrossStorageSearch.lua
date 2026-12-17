local _, ns = ...
ns.CrossStorageSearch = ns.CrossStorageSearch or {}
local S = ns.CrossStorageSearch

local frame, search, scroll, content
local filter = ''
local rows = {}

local function text(parent, value, size)
    local font = parent:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
    font:SetFont(STANDARD_TEXT_FONT, size or 11, 'OUTLINE')
    font:SetText(value or '')
    return font
end

local function isSecret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value)
end

function S:Collect()
    local results = {}
    if ns.InventoryData and ns.InventoryData.GetCharacters then
        for characterKey in pairs(ns.InventoryData:GetCharacters()) do
            for _, item in ipairs(ns.InventoryData:GetItems(characterKey)) do
                local name = type(item.name) == 'string' and item.name or ''
                if filter == '' or string.find(string.lower(name), filter, 1, true) then
                    results[#results+1] = {
                        icon = item.icon,
                        name = name,
                        quantity = item.count,
                        character = characterKey,
                        location = 'Inventory',
                        cached = characterKey ~= ns.InventoryData:GetKey(),
                        id = item.id,
                        identity = item.identity,
                        guid = item.guid,
                        link = item.link,
                        quality = item.quality
                    }
                end
            end
        end
    end
    if ns.BankData and ns.BankData.SearchAll then
        for _, result in ipairs(ns.BankData:SearchAll(filter)) do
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
        end
    end
    table.sort(results, function(a, b)
        local ak = tostring(a.name) .. tostring(a.character) .. tostring(a.location)
        local bk = tostring(b.name) .. tostring(b.character) .. tostring(b.location)
        return ak < bk
    end)
    return results
end

local function refreshRows()
    if not content then
        return
    end
    for _, row in ipairs(rows) do
        row:Hide()
    end
    local results = S:Collect()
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
                if self.result.cached then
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
    end
    content:SetHeight(math.max(100, y))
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
    local clear = CreateFrame('Button', nil, search)
    clear:SetSize(16, 16)
    clear:SetPoint('RIGHT', -3, 0)
    clear:SetText('X')
    clear:Hide()
    clear:SetScript('OnClick', function()
        search:SetText('')
        search:ClearFocus()
    end)
    search:SetScript('OnTextChanged', function(self)
        filter = string.lower(self:GetText() or '')
        if filter == '' then clear:Hide() else clear:Show() end
        refreshRows()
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
    if UISpecialFrames then table.insert(UISpecialFrames, frame:GetName()) end
    frame:Hide()
end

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
