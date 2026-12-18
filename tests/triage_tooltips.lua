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
        postCalls[dataType] = callback
    end,
}
local frames = {}
CreateFrame = function()
    local frame = {}
    function frame:RegisterEvent() end
    function frame:SetScript(name, callback) self[name] = callback end
    function frame:HookScript(name, callback)
        self[name .. 'Hook'] = callback
    end
    function frame:IsShown() return false end
    frames[#frames + 1] = frame
    return frame
end
GameTooltip = {
    lines = {},
    GetName = function() return 'GameTooltip' end,
    AddLine = function(self, text) self.lines[#self.lines + 1] = text end,
    SetHyperlink = function() end,
}
ItemRefTooltip = {
    lines = {},
    GetName = function() return 'ItemRefTooltip' end,
    AddLine = function(self, text) self.lines[#self.lines + 1] = text end,
    SetHyperlink = function() end,
}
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

local T = namespace.Triage
assert(T and namespace.TriageExplanation and namespace.ItemTooltipPresenter)
assert(T:GetPreferences().tooltipLocation == 'both')
assert(T:GetPreferences().tooltipDetailedShift == true)
assert(T:GetPreferences().tooltipVendorValue == true)
assert(T:SetPreference('tooltipLocation', 'both'))
assert(T:SetPreference('tooltipLocation', 'invalid') == false)

local explanation = namespace.TriageExplanation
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
end)
namespace.ItemTooltipPresenter:RefreshActive()
assert(armoryRefreshes == 1, 'Shift/preference refresh must use a context callback')
assert(namespace.ItemTooltipPresenter:AppendArmory(armoryTooltip, {id = 500, quality = 2}) == true,
    'the same item must append once after its refreshed context lifecycle is reset')
namespace.ItemTooltipPresenter:ResetTooltip(armoryTooltip)
assert(namespace.ItemTooltipPresenter:AppendArmory(armoryTooltip, {id = 500, quality = 2}) == true,
    'ResetTooltip must allow the same item after tooltip clear')
namespace.ItemTooltipPresenter:ResetTooltip(armoryTooltip)
assert(namespace.ItemTooltipPresenter:AppendArmory(armoryTooltip, {id = 502, quality = 2}) == true,
    'a different item on a reused tooltip must receive its explanation')

T:SetPreference('tooltipLocation', 'blizzard')
GameTooltip.lines = {}
assert(postCalls[Enum.TooltipDataType.Item])
postCalls[Enum.TooltipDataType.Item](GameTooltip, {
    id = 500,
    hyperlink = '|cff1eff00|Hitem:500::::::::::|h[Loose Gear]|h|r',
})
postCalls[Enum.TooltipDataType.Item](GameTooltip, {
    id = 500,
    hyperlink = '|cff1eff00|Hitem:500::::::::::|h[Loose Gear]|h|r',
})
local headingCount = 0
for _, line in ipairs(GameTooltip.lines) do
    if line == 'OBSIDIAN TRIAGE' then headingCount = headingCount + 1 end
end
assert(headingCount == 1, 'duplicate Blizzard tooltip sections must be prevented')

T:SetPreference('tooltipLocation', 'both')
GameTooltip.lines = {}
GameTooltip._armoryTriageSignature = nil
GameTooltip._armoryTriageArmorySignature = nil
postCalls[Enum.TooltipDataType.Item](GameTooltip, {
    id = 500,
    hyperlink = '|cff1eff00|Hitem:500::::::::::|h[Loose Gear]|h|r',
})
assert(namespace.ItemTooltipPresenter:AppendArmory(GameTooltip, {id = 500, link = '|cff1eff00|Hitem:500::::::::::|h[Loose Gear]|h|r'}) == false)
headingCount = 0
for _, line in ipairs(GameTooltip.lines) do
    if line == 'OBSIDIAN TRIAGE' then headingCount = headingCount + 1 end
end
assert(headingCount == 1, 'Both mode must prevent Armory/Blizzard duplicate sections')

T:SetPreference('tooltipLocation', 'off')
ItemRefTooltip.lines = {}
postCalls[Enum.TooltipDataType.Item](ItemRefTooltip, {
    id = 999,
    hyperlink = '|Hitem:999::::::::::|h[Quest Token]|h|r',
})
assert(#ItemRefTooltip.lines == 0, 'Off location must suppress chat/ref tooltip explanations')

T:SetPreference('enabled', false)
T:SetPreference('tooltipLocation', 'both')
local disabled = explanation:GetExplanation({id = 500, quality = 2})
assert(disabled.disabled == true)
assert(disabled.recommendation == 'Unknown / Not evaluated')

print('Triage tooltip tests passed')
