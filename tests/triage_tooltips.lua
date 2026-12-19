local savedDB = {}
ArmoryPrototypeDB = savedDB
issecretvalue = function(value) return value == 'secret' end

Enum = {
    ItemClass = {Armor = 4, Weapon = 2, Consumable = 0, Questitem = 12},
    TooltipDataType = {Item = 0},
}

C_Item = {
    GetItemInfo = function(id)
        if id == 123456 then return nil end
        if id == 500 or type(id) == 'string' and id:find('500', 1, true) then
            return 'Loose Gear', '|Hitem:500::::::::::|h[Loose Gear]|h|r', 2, 200,
                1, 'Armor', 'Plate', 1, 'INVTYPE_CHEST', 1, 100, 4, 4, 2, 11
        end
        if id == 502 or type(id) == 'string' and id:find('502', 1, true) then
            return 'Soulbound Gear', '|Hitem:502::::::::::|h[Soulbound Gear]|h|r', 2,
                200, 1, 'Armor', 'Plate', 1, 'INVTYPE_CHEST', 1, 100, 4, 4, 1, 11
        end
        if id == 999 then
            return 'Quest Token', '|Hitem:999::::::::::|h[Quest Token]|h|r', 1,
                1, 1, 'Quest', '', 1, '', 1, 0, 12, 0, 4, 11
        end
        return nil
    end,
    GetItemInfoInstant = function(id)
        if id == 123456 then return nil end
        if id == 500 or id == 502 then return id, 'Armor', 'Plate', 'INVTYPE_CHEST', 1, 4, 4 end
        if id == 999 then return id, 'Quest', '', '', 1, 12, 0 end
        return nil
    end,
    IsItemBindToAccountUntilEquip = function() return false end,
    RequestLoadItemDataByID = function() return true end,
}
C_EquipmentSet = {
    GetEquipmentSetIDs = function() return {} end,
    GetEquipmentSetInfo = function() return nil, nil, nil, false, 0, 0, 0, 0, 0 end,
    GetItemLocations = function() return {} end,
}
C_PetJournal = {
    GetPetInfoByItemID = function() return nil end,
    GetNumCollectedInfo = function() return nil end,
}
C_QuestLog = {
    GetAllQuestIDs = function() return {} end,
    GetTitleForQuestID = function() return nil end,
    GetQuestObjectives = function() return {} end,
    IsQuestFlaggedCompleted = function() return false end,
    IsRepeatableQuest = function() return false end,
    IsOnQuest = function() return false end,
}
C_ToyBox = {PlayerHasToy = function() return false end}
C_MountJournal = {GetMountFromItem = function() return nil end}
C_TransmogCollection = {PlayerHasTransmog = function() return false end}

local postCalls = {}
TooltipDataProcessor = {
    AddTooltipPostCall = function(dataType, callback)
        postCalls[dataType] = postCalls[dataType] or {}
        table.insert(postCalls[dataType], callback)
    end,
}
local function processTooltipPostCalls(tooltip, data)
    for _, callback in ipairs(postCalls[Enum.TooltipDataType.Item] or {}) do
        callback(tooltip, data)
    end
end
local frames = {}
CreateFrame = function()
    local frame = {}
    function frame:RegisterEvent(event)
        self.events = self.events or {}
        self.events[event] = true
    end
    function frame:SetScript(name, callback) self[name] = callback end
    function frame:HookScript(name, callback)
        self[name .. 'Hook'] = callback
    end
    function frame:IsShown() return false end
    frames[#frames + 1] = frame
    return frame
end
local function makeTooltip(name, legacy)
    local tooltip = {name = name, lines = {}, shown = true, refreshCount = 0}
    function tooltip:GetName() return self.name end
    function tooltip:GetOwner() return self.owner end
    function tooltip:AddLine(text) self.lines[#self.lines + 1] = text end
    function tooltip:IsShown() return self.shown end
    function tooltip:Show() self.shown = true end
    function tooltip:Hide()
        self.shown = false
        if self.OnHideHook then self:OnHideHook() end
    end
    function tooltip:HasScript(script)
        return script == 'OnTooltipCleared' or script == 'OnHide'
            or (legacy == true and script == 'OnTooltipSetItem')
    end
    function tooltip:HookScript(script, callback)
        assert(self:HasScript(script) and type(callback) == 'function',
            "Usage: self:HookScript(scriptTypeName, script [, bindingType])")
        assert(not self[script .. 'Hook'], 'tooltip scripts must be hooked only once')
        self[script .. 'Hook'] = callback
    end
    function tooltip:GetItem()
        local data = self.lastData
        return data and data.name, data and data.hyperlink
    end
    function tooltip:GetPrimaryTooltipInfo()
        return self.lastData
    end
    function tooltip:RefreshData()
        self.refreshCount = self.refreshCount + 1
        self.lines = {'Native item content'}
        if self.OnTooltipClearedHook then self:OnTooltipClearedHook() end
        if self.lastData then processTooltipPostCalls(self, self.lastData) end
    end
    return tooltip
end
GameTooltip = makeTooltip('GameTooltip')
ItemRefTooltip = makeTooltip('ItemRefTooltip')
local invalidHookOK, invalidHookError = pcall(function()
    GameTooltip:HookScript('OnTooltipSetItem', function() end)
end)
assert(not invalidHookOK and invalidHookError:find('Usage:', 1, true),
    'Retail tooltip mock must reject the removed item script')
time = function() return 1234 end
GetMoneyString = function(value) return tostring(value) .. ' copper' end
IsShiftKeyDown = function() return false end
EquipmentManager_UnpackLocation = function() return false end

local namespace = {}
local function load(path)
    local chunk = assert(loadfile(path))
    chunk('ArmoryPrototype', namespace)
end
load('Core/Items/ItemClassification.lua')
load('Modules/Bags/Triage.lua')
load('Modules/Bags/Triage/TriageExplanation.lua')
load('Core/UI/ItemTooltipPresenter.lua')
assert(namespace.ItemTooltipPresenter.initialized,
    'Retail presenter initialization must complete without unsupported script hooks')
assert(GameTooltip.OnTooltipClearedHook and GameTooltip.OnHideHook)
assert(ItemRefTooltip.OnTooltipClearedHook and ItemRefTooltip.OnHideHook)
assert(not GameTooltip.OnTooltipSetItemHook and not ItemRefTooltip.OnTooltipSetItemHook)
assert(namespace.ItemTooltipPresenter:Init())
assert(#postCalls[Enum.TooltipDataType.Item] == 1,
    'repeated initialization must not register duplicate data post-calls')
TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
    tooltip:AddLine('Other addon content')
end)

local T = namespace.Triage
assert(T and namespace.TriageExplanation and namespace.ItemTooltipPresenter)
assert(T:GetPreferences().tooltipLocation == 'both')
assert(T:GetPreferences().tooltipDetailedShift == true)
assert(T:GetPreferences().tooltipVendorValue == true)
assert(T:SetPreference('tooltipLocation', 'both'))
assert(T:SetPreference('tooltipLocation', 'invalid') == false)

local explanation = namespace.TriageExplanation
local function displayItem(tooltip, id)
    local link = '|cff1eff00|Hitem:' .. id .. '::::::::::|h[Test item]|h|r'
    if tooltip.OnTooltipClearedHook then tooltip:OnTooltipClearedHook() end
    tooltip.lastData = {id = id, hyperlink = link, name = 'Test item'}
    tooltip.lines = {'Native item content'}
    processTooltipPostCalls(tooltip, tooltip.lastData)
end
local function countLine(tooltip, expected)
    local count = 0
    for _, line in ipairs(tooltip.lines) do
        if line == expected then count = count + 1 end
    end
    return count
end
local function countLineContaining(tooltip, fragment)
    local count = 0
    for _, line in ipairs(tooltip.lines) do
        if line:find(fragment, 1, true) then count = count + 1 end
    end
    return count
end
for _, location in ipairs({'armory', 'blizzard', 'both', 'off'}) do
    T:SetPreference('tooltipLocation', location)
    for _, context in ipairs({'inventory', 'bank', 'blizzard'}) do
        for _, order in ipairs({'post-first', 'armory-first'}) do
            local tooltip = makeTooltip('GameTooltip')
            local owner = {}
            if context ~= 'blizzard' then owner._armoryTriageTooltipOwner = true end
            tooltip.owner = owner
            local item = {id = 500, link = 'item:500', quality = 2}
            owner.item = item
            local data = {id = 500, hyperlink = item.link}
            tooltip.lastData = data
            tooltip.lines = {'Native item content'}
            local function appendArmory()
                if context ~= 'blizzard' then
                    namespace.ItemTooltipPresenter:AppendArmory(tooltip, item)
                end
            end
            if order == 'post-first' then
                processTooltipPostCalls(tooltip, data)
                appendArmory()
            else
                appendArmory()
                processTooltipPostCalls(tooltip, data)
            end
            local expected = (context == 'blizzard' and (location == 'blizzard' or location == 'both'))
                or (context ~= 'blizzard' and (location == 'armory' or location == 'both'))
            assert(countLine(tooltip, 'OBSIDIAN TRIAGE') == (expected and 1 or 0),
                context .. ' / ' .. location .. ' / ' .. order .. ' tooltip location mismatch')
            assert(countLine(tooltip, 'Other addon content') == 1,
                'other tooltip post-calls must be preserved')
            tooltip:RefreshData()
            assert(countLine(tooltip, 'OBSIDIAN TRIAGE') == (expected and 1 or 0),
                context .. ' / ' .. location .. ' / ' .. order .. ' refresh mismatch')
            tooltip:Hide()
            tooltip:Show()
            tooltip.owner = {}
            displayItem(tooltip, 500)
            local blizzardExpected = location == 'blizzard' or location == 'both'
            assert(countLine(tooltip, 'OBSIDIAN TRIAGE') == (blizzardExpected and 1 or 0),
                'reused tooltip must honor its new Blizzard owner')
            namespace.ItemTooltipPresenter:ResetTooltip(tooltip)
        end
    end
end
T:SetPreference('tooltipLocation', 'both')
T:SetProtected({id = 502, quality = 2}, true)
T:SetManual({id = 502, quality = 2}, 'VENDOR CANDIDATES')
local protected = explanation:GetExplanation({id = 502, quality = 2, count = 1})
assert(protected.recommendation == 'Protected / Keep')
assert(protected.protected == true)
assert(protected.manual == 'VENDOR CANDIDATES')

T:SetProtected({id = 502, quality = 2}, false)
T:SetManual({id = 502, quality = 2}, 'KEEP')
local manualKeep = explanation:GetExplanation({id = 502, quality = 2, count = 1})
assert(manualKeep.recommendation == 'Keep')
assert(manualKeep.manual == 'KEEP')
T:SetPreference('tooltipDetailedShift', true)
IsShiftKeyDown = function() return true end
local shiftedKeep = explanation:GetExplanation({id = 502, quality = 2, count = 1})
assert(shiftedKeep.expanded == true)
IsShiftKeyDown = function() return false end

T:SetManual({id = 502, quality = 2}, nil)
T:SetPreference('tooltipVendorValue', true)
T:SetPreference('tooltipDetailedShift', false)
C_ToyBox.PlayerHasToy = function() return nil end
C_TransmogCollection.PlayerHasTransmog = function() return nil end
local missing = explanation:GetExplanation({id = 123456, quality = nil})
assert(missing.recommendation == 'Unknown / Not evaluated')
assert(missing.vendorRequested and missing.vendorPrice == nil)

T:SetPreference('tooltipLocation', 'armory')
local armoryLines = {}
local armoryTooltip = {
    AddLine = function(_, text) armoryLines[#armoryLines + 1] = text end,
    IsShown = function() return true end,
}
assert(namespace.ItemTooltipPresenter:AppendArmory(armoryTooltip, {id = 500, quality = 2}))
assert(armoryLines[2] == 'OBSIDIAN TRIAGE')
assert(namespace.ItemTooltipPresenter:AppendBlizzard(armoryTooltip, {id = 500, quality = 2}) == false)

local armoryRefreshes = 0
namespace.ItemTooltipPresenter:AppendArmory(armoryTooltip, {id = 500, quality = 2}, function()
    armoryRefreshes = armoryRefreshes + 1
    armoryLines = {}
end)
namespace.ItemTooltipPresenter:RefreshActive()
assert(armoryRefreshes == 1, 'Shift/preference refresh must use a context callback')
assert(armoryLines[2] == 'OBSIDIAN TRIAGE',
    'successful context refresh must rebuild the visible explanation')
assert(namespace.ItemTooltipPresenter:AppendArmory(armoryTooltip, {id = 500, quality = 2}) == false,
    'repeated same-item append must not duplicate the refreshed section')
namespace.ItemTooltipPresenter:ResetTooltip(armoryTooltip)
assert(namespace.ItemTooltipPresenter:AppendArmory(armoryTooltip, {id = 500, quality = 2}) == true,
    'ResetTooltip must allow the same item after tooltip clear')
namespace.ItemTooltipPresenter:ResetTooltip(armoryTooltip)
assert(namespace.ItemTooltipPresenter:AppendArmory(armoryTooltip, {id = 502, quality = 2}) == true,
    'a different item on a reused tooltip must receive its explanation')
namespace.ItemTooltipPresenter:ResetTooltip(armoryTooltip)

T:SetPreference('tooltipLocation', 'blizzard')
assert(postCalls[Enum.TooltipDataType.Item])
T:SetPreference('tooltipLocation', 'both')
displayItem(GameTooltip, 500)
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1)
assert(countLine(GameTooltip, 'Native item content') == 1)

T:SetPreference('tooltipVerbosity', 'compact')
IsShiftKeyDown = function() return false end
displayItem(GameTooltip, 500)
local compactContent = table.concat(GameTooltip.lines, '\n')
local detailRefreshes = GameTooltip.refreshCount
T:SetPreference('tooltipVerbosity', 'expanded')
assert(GameTooltip.refreshCount == detailRefreshes + 1,
    'detail preference changes must refresh the visible tooltip')
assert(table.concat(GameTooltip.lines, '\n') ~= compactContent,
    'Expanded must visibly differ even for an item with few reasons')
assert(countLine(GameTooltip, 'Decision source: Automatic') == 1)
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1)
local expandedContent = table.concat(GameTooltip.lines, '\n')
T:SetPreference('tooltipVerbosity', 'compact')
assert(table.concat(GameTooltip.lines, '\n') == compactContent,
    'Compact must restore the selected normal-hover content')

local detailModifierFrame
for _, frame in ipairs(frames) do
    if frame.events and frame.events.MODIFIER_STATE_CHANGED then
        detailModifierFrame = frame
        break
    end
end
assert(detailModifierFrame)
T:SetPreference('tooltipDetailedShift', true)
IsShiftKeyDown = function() return true end
detailModifierFrame:OnEvent('MODIFIER_STATE_CHANGED')
assert(table.concat(GameTooltip.lines, '\n') == expandedContent,
    'pressing Shift must temporarily expand Compact content')
IsShiftKeyDown = function() return false end
detailModifierFrame:OnEvent('MODIFIER_STATE_CHANGED')
assert(table.concat(GameTooltip.lines, '\n') == compactContent,
    'releasing Shift must restore Compact content')
T:SetPreference('tooltipDetailedShift', false)
IsShiftKeyDown = function() return true end
detailModifierFrame:OnEvent('MODIFIER_STATE_CHANGED')
assert(table.concat(GameTooltip.lines, '\n') == compactContent,
    'disabled Shift details must retain Compact content')
T:SetPreference('tooltipVerbosity', 'expanded')
IsShiftKeyDown = function() return false end
detailModifierFrame:OnEvent('MODIFIER_STATE_CHANGED')
assert(table.concat(GameTooltip.lines, '\n') == expandedContent,
    'Expanded must remain expanded without Shift')
T:SetPreference('tooltipVerbosity', 'compact')

T:SetPreference('tooltipLocation', 'off')
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 0,
    'Off must remove displayed Triage text after successful RefreshData')
assert(countLine(GameTooltip, 'Native item content') == 1,
    'RefreshData must retain the tooltip native content')
assert(countLine(GameTooltip, 'Other addon content') == 1,
    'RefreshData must rerun other tooltip post-call content')
T:SetPreference('tooltipLocation', 'both')
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1,
    'changing Off back to Both must restore the allowed explanation')
T:SetPreference('tooltipLocation', 'off')
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 0)
T:SetPreference('tooltipLocation', 'armory')
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 0,
    'the Armory location must suppress Blizzard-owned tooltip explanations')
T:SetPreference('tooltipLocation', 'blizzard')
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1,
    'the Blizzard location must refresh without duplicate headings')
T:SetPreference('tooltipLocation', 'both')
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1,
    'Both must not duplicate the explanation during a refresh')

local refreshBefore = GameTooltip.refreshCount
T:SetPreference('tooltipDetailedShift', false)
assert(GameTooltip.refreshCount == refreshBefore + 1)
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1)
refreshBefore = GameTooltip.refreshCount
T:SetPreference('tooltipVendorValue', false)
assert(GameTooltip.refreshCount == refreshBefore + 1)
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1)
for _, line in ipairs(GameTooltip.lines) do
    assert(not line:find('Known vendor value:', 1, true),
        'vendor preference OFF must remove stale displayed vendor lines')
end
T:SetPreference('tooltipVendorValue', true)
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1)
assert(countLineContaining(GameTooltip, 'Known vendor value:') == 1,
    'vendor preference ON must restore the informational value line')
T:SetPreference('enabled', false)
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 0,
    'disabling Triage must remove displayed Triage text')
T:SetPreference('enabled', true)
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1,
    're-enabling Triage must restore the allowed explanation')

local linkedTestItem = {
    id = 500,
    link = '|cff1eff00|Hitem:500::::::::::|h[Test item]|h|r',
    quality = 2,
}
T:SetProtected(linkedTestItem, true)
T:SetNote(linkedTestItem, 'Keep for another character')
T:SetCraftingReservation(linkedTestItem, 2)
T:SetPreference('tooltipDetailedShift', false)
IsShiftKeyDown = function() return false end
displayItem(GameTooltip, 500)
local compactLineCount = #GameTooltip.lines
IsShiftKeyDown = function() return true end
T:SetPreference('tooltipDetailedShift', true)
local expandedLineCount = #GameTooltip.lines
assert(expandedLineCount > compactLineCount,
    'Shift-enabled details must add visible explanation lines')
IsShiftKeyDown = function() return false end
local modifierFrame
for _, frame in ipairs(frames) do
    if frame.events and frame.events.MODIFIER_STATE_CHANGED and frame.OnEvent then
        modifierFrame = frame
        break
    end
end
assert(modifierFrame, 'presenter must register its modifier refresh event')
modifierFrame:OnEvent('MODIFIER_STATE_CHANGED')
assert(#GameTooltip.lines == compactLineCount,
    'releasing Shift must restore compact visible explanation lines')
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1,
    'Shift refresh must not duplicate the explanation heading')
T:SetProtected(linkedTestItem, false)
T:SetNote(linkedTestItem, nil)
T:SetCraftingReservation(linkedTestItem, nil)

local comparison = makeTooltip('ShoppingTooltip1')
T:SetPreference('tooltipLocation', 'both')
displayItem(comparison, 500)
assert(countLine(comparison, 'OBSIDIAN TRIAGE') == 0,
    'comparison tooltips must remain excluded')

local armoryView = makeTooltip('ArmoryInventoryTooltip')
T:SetPreference('tooltipLocation', 'both')
displayItem(armoryView, 500)
namespace.ItemTooltipPresenter:AppendArmory(armoryView, {
    id = 500, link = armoryView.lastData.hyperlink, quality = 2,
})
assert(countLine(armoryView, 'OBSIDIAN TRIAGE') == 1)
T:SetPreference('tooltipLocation', 'armory')
assert(countLine(armoryView, 'OBSIDIAN TRIAGE') == 1,
    'Armory preference must retain its own tooltip context')
T:SetPreference('tooltipLocation', 'blizzard')
assert(countLine(armoryView, 'OBSIDIAN TRIAGE') == 0,
    'Blizzard-only preference must remove Armory-context explanations')
T:SetPreference('tooltipLocation', 'both')
assert(countLine(armoryView, 'OBSIDIAN TRIAGE') == 1,
    'Both preference must restore the Armory-context explanation exactly once')

T:SetPreference('tooltipLocation', 'both')
T:SetPreference('tooltipLocation', 'both')
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1,
    'repeated refresh requests must not duplicate headings')

displayItem(GameTooltip, 502)
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1,
    'a reused tooltip must replace its previous item explanation')
GameTooltip.OnTooltipClearedHook(GameTooltip)
displayItem(GameTooltip, 500)
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1,
    'same item must be explained after tooltip clear')
GameTooltip:Hide()
GameTooltip:Show()
displayItem(GameTooltip, 500)
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1,
    'same item must be explained after tooltip hide')

local unsupported = makeTooltip('UnsupportedTooltip')
unsupported.lines = {'Native content', 'OBSIDIAN TRIAGE', 'Stale explanation'}
assert(namespace.ItemTooltipPresenter:AppendArmory(unsupported, {id = 500, quality = 2}) == true)
unsupported.lines = {'Native content', 'OBSIDIAN TRIAGE', 'Stale explanation'}
unsupported.RefreshData = nil
T:SetPreference('tooltipLocation', 'off')
assert(#unsupported.lines == 3 and unsupported.lines[2] == 'OBSIDIAN TRIAGE',
    'unrefreshable contexts must retain content rather than unsafe reconstruction')
assert(namespace.ItemTooltipPresenter:AppendArmory(unsupported, {id = 502, quality = 2}) == false,
    'unrefreshable contexts must block additions until clear/hide')
namespace.ItemTooltipPresenter:ResetTooltip(unsupported)

local noPrimaryInfo = makeTooltip('NoPrimaryInfoTooltip')
noPrimaryInfo.lines = {'Native content', 'OBSIDIAN TRIAGE'}
noPrimaryInfo.lastData = nil
T:SetPreference('tooltipLocation', 'both')
assert(namespace.ItemTooltipPresenter:AppendArmory(noPrimaryInfo, {id = 500, quality = 2}) == true)
noPrimaryInfo.lines = {'Native content', 'OBSIDIAN TRIAGE'}
T:SetPreference('tooltipVerbosity', 'compact')
assert(noPrimaryInfo.refreshCount == 0,
    'RefreshData without primary tooltip info must not be treated as a successful refresh')
assert(#noPrimaryInfo.lines == 2,
    'missing primary info must preserve current lines rather than reconstructing context')
namespace.ItemTooltipPresenter:ResetTooltip(noPrimaryInfo)

local throwing = makeTooltip('ThrowingTooltip')
throwing.lines = {'Native content', 'OBSIDIAN TRIAGE'}
throwing.RefreshData = function() error('refresh failed') end
throwing.lastData = {id = 500, hyperlink = 'item:500'}
T:SetPreference('tooltipLocation', 'both')
assert(namespace.ItemTooltipPresenter:AppendArmory(throwing, {id = 500, quality = 2}) == true)
throwing.lines = {'Native content', 'OBSIDIAN TRIAGE'}
T:SetPreference('tooltipLocation', 'off')
assert(#throwing.lines == 2, 'failed refresh must preserve existing tooltip content')
assert(namespace.ItemTooltipPresenter:AppendArmory(throwing, {id = 502, quality = 2}) == false,
    'failed refresh must block stale/duplicate additions')
namespace.ItemTooltipPresenter:ResetTooltip(throwing)

local throwingCallback = makeTooltip('ThrowingCallbackTooltip')
T:SetPreference('tooltipLocation', 'both')
assert(namespace.ItemTooltipPresenter:AppendArmory(
    throwingCallback, {id = 500, quality = 2}, function()
        error('refresh callback failed')
    end))
throwingCallback.lines = {'Native content', 'OBSIDIAN TRIAGE'}
T:SetPreference('tooltipDetailedShift', true)
assert(#throwingCallback.lines == 2,
    'throwing callback must leave current content untouched')
assert(namespace.ItemTooltipPresenter:AppendArmory(
    throwingCallback, {id = 502, quality = 2}) == false,
    'throwing callback must block unsafe follow-up appends')
namespace.ItemTooltipPresenter:ResetTooltip(throwingCallback)

local recursiveRefresh = makeTooltip('RecursiveRefreshTooltip')
local recursiveRefreshes = 0
T:SetPreference('tooltipVerbosity', 'compact')
T:SetPreference('tooltipLocation', 'armory')
assert(namespace.ItemTooltipPresenter:AppendArmory(
    recursiveRefresh, {id = 500, quality = 2}, function()
        recursiveRefreshes = recursiveRefreshes + 1
        if recursiveRefreshes == 1 then
            T:SetPreference('tooltipVerbosity', 'expanded')
        end
        recursiveRefresh.lines = {'Native content'}
    end))
recursiveRefresh.lines = {'Native content', 'OBSIDIAN TRIAGE'}
T:SetPreference('tooltipLocation', 'both')
assert(recursiveRefreshes == 1,
    'a preference change during refresh must not recursively refresh the tooltip: '
        .. tostring(recursiveRefreshes))
T:SetPreference('tooltipVerbosity', 'compact')
namespace.ItemTooltipPresenter:ResetTooltip(recursiveRefresh)

local hidden = makeTooltip('HiddenTooltip')
hidden.shown = false
displayItem(hidden, 500)
local hiddenRefreshes = hidden.refreshCount
T:SetPreference('tooltipLocation', 'both')
assert(hidden.refreshCount == hiddenRefreshes, 'hidden tooltips must not be reconstructed')

local chatTooltip = makeTooltip('ItemRefTooltip')
T:SetPreference('tooltipLocation', 'off')
displayItem(chatTooltip, 999)
assert(countLine(chatTooltip, 'OBSIDIAN TRIAGE') == 0,
    'Off location must suppress chat/ref tooltip explanations')

T:SetPreference('tooltipLocation', 'both')
local modernProcessor, originalGameTooltip, originalItemRefTooltip =
    TooltipDataProcessor, GameTooltip, ItemRefTooltip
local function initializePresenter()
    local ns = {Triage = T, TriageExplanation = explanation}
    assert(loadfile('Core/UI/ItemTooltipPresenter.lua'))('ArmoryPrototype', ns)
    return ns.ItemTooltipPresenter
end
GameTooltip = makeTooltip('LegacyCapableTooltip', true)
ItemRefTooltip = nil
initializePresenter()
assert(not GameTooltip.OnTooltipSetItemHook,
    'data post-calls must take precedence even on legacy-capable frames')

TooltipDataProcessor = nil
GameTooltip = makeTooltip('LegacyTooltip', true)
local legacyPresenter = initializePresenter()
assert(GameTooltip.OnTooltipSetItemHook,
    'legacy item hook must remain available when supported and no processor exists')
GameTooltip.lastData = {hyperlink = 'item:500'}
GameTooltip:OnTooltipSetItemHook()
GameTooltip:OnTooltipSetItemHook()
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1,
    'legacy item hooks must preserve duplicate-section prevention')
legacyPresenter.blockedTooltips[GameTooltip] = true
GameTooltip:OnTooltipClearedHook()
assert(not legacyPresenter.activeTooltips[GameTooltip]
    and not legacyPresenter.blockedTooltips[GameTooltip]
    and not GameTooltip._armoryTriageSignature,
    'tooltip clear must remove active, blocked and duplicate state')
GameTooltip.lines = {}
GameTooltip:OnTooltipSetItemHook()
assert(countLine(GameTooltip, 'OBSIDIAN TRIAGE') == 1)
GameTooltip:Hide()
assert(not legacyPresenter.activeTooltips[GameTooltip]
    and not GameTooltip._armoryTriageSignature,
    'tooltip hide must clean up legacy state')

GameTooltip = makeTooltip('NoItemScriptTooltip')
initializePresenter()
assert(GameTooltip.OnTooltipClearedHook and GameTooltip.OnHideHook
    and not GameTooltip.OnTooltipSetItemHook,
    'missing processor must not authorize an unsupported item script')
GameTooltip = makeTooltip('NoScriptQueryTooltip')
GameTooltip.HasScript = nil
GameTooltip.HookScript = function(self, script, callback)
    assert(script == 'OnTooltipCleared' or script == 'OnHide')
    self[script .. 'Hook'] = callback
end
initializePresenter()
assert(not GameTooltip.OnTooltipSetItemHook,
    'legacy item hooks require an explicit script capability check')
TooltipDataProcessor, GameTooltip, ItemRefTooltip =
    modernProcessor, originalGameTooltip, originalItemRefTooltip

T:SetPreference('tooltipLocation', 'both')
T:SetPreference('enabled', false)
local disabled = explanation:GetExplanation({id = 500, quality = 2})
assert(disabled.disabled == true)
assert(disabled.recommendation == 'Unknown / Not evaluated')

print('Triage tooltip tests passed')
