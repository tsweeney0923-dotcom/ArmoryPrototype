local frames = {}
local combat = false
local enabled = {ActionBars = true, Bags = true}
local hooks = {}
local namespace = {
    InventoryData = {},
    InventoryCategories = {},
    ModuleManager = {IsEnabled = function(_, id) return enabled[id] end},
}
ArmoryPrototypeDB = {}
UIParent = {}
SlashCmdList = {}
InCombatLockdown = function() return combat end
GetBindingKey = function(action)
    if action == 'OPENALLBAGS' then return 'B' end
end
ClearOverrideBindings = function() end
SetOverrideBindingClick = function() end
hooksecurefunc = function(frame, method, handler)
    if type(frame) == 'table' then hooks[frame] = handler end
end
CreateFrame = function(_, name)
    local frame = {name = name, events = {}, scripts = {}}
    function frame:RegisterEvent(event) self.events[event] = true end
    function frame:SetScript(event, handler) self.scripts[event] = handler end
    function frame:RegisterForClicks() end
    frames[#frames + 1] = frame
    return frame
end

local function loadAddon(path)
    local chunk, err = loadfile(path)
    assert(chunk, err)
    chunk('ArmoryPrototype', namespace)
end
local function eventFrame(event)
    for _, frame in ipairs(frames) do
        if frame.events[event] then return frame end
    end
    error('missing event: ' .. event)
end

local nativeToggles, nativeCloses, armoryToggles = 0, 0, 0
ToggleAllBags = function() nativeToggles = nativeToggles + 1 end
CloseAllBags = function() nativeCloses = nativeCloses + 1 end
loadAddon('Modules/Bags/InventoryWindow.lua')
namespace.InventoryWindow.Toggle = function() armoryToggles = armoryToggles + 1 end
local bagButton
for _, frame in ipairs(frames) do
    if frame.name == 'ArmoryInventoryBindButton' then bagButton = frame end
end
assert(bagButton)
bagButton.scripts.OnClick()
assert(armoryToggles == 1 and nativeCloses == 1 and nativeToggles == 0)
combat = true
bagButton.scripts.OnClick()
assert(armoryToggles == 1 and nativeCloses == 1 and nativeToggles == 1)
combat = false
enabled.Bags = false
bagButton.scripts.OnClick()
assert(armoryToggles == 1 and nativeToggles == 2)

frames = {}
loadAddon('Modules/ActionBars/ActionBars.lua')
local bars = namespace.ActionBars
local event = eventFrame('UPDATE_SHAPESHIFT_FORMS')
local count = 0
GetNumShapeshiftForms = function() return count end
GetShapeshiftFormInfo = function() return 'texture', false, true, 123 end
local spellName = 'Test Form'
C_Spell = {GetSpellName = function() return spellName end}
local stance = {buttons = {}}
function stance:SetSize() assert(not combat) end
function stance:SetScale() assert(not combat) end
function stance:SetShown(shown) assert(not combat); self.shown = shown end
function stance:Hide() self:SetShown(false) end
function stance:IsShown() return self.shown end
for i = 1, bars.MAX_STANCE_BUTTONS do
    local button = {icon = {}, attributes = {}}
    function button:ClearAllPoints() assert(not combat) end
    function button:SetPoint() assert(not combat) end
    function button:SetShown(shown) assert(not combat); self.shown = shown end
    function button:IsShown() return self.shown end
    function button:GetName() return 'Stance' .. i end
    function button:SetAttribute(key, value)
        assert(not combat)
        self.attributes[key] = value
    end
    function button.icon:SetTexture() end
    function button.icon:SetTexCoord() end
    function button.icon:SetVertexColor() end
    function button.icon:Show() end
    function button.icon:Hide() end
    stance.buttons[i] = button
end
bars.stanceFrame = stance
bars:GetStanceConfig().enabled = true
combat = true
count = 1
event.scripts.OnEvent(event, 'UPDATE_SHAPESHIFT_FORMS')
assert(not stance.shown and not stance.buttons[1].attributes.spell)
combat = false
event.scripts.OnEvent(event, 'PLAYER_REGEN_ENABLED')
assert(stance.shown and stance.buttons[1].shown)
assert(stance.buttons[1].attributes.spell == 'Test Form')

combat = true
spellName = 'New Form'
event.scripts.OnEvent(event, 'UPDATE_SHAPESHIFT_FORM')
assert(stance.buttons[1].attributes.spell == 'Test Form')
combat = false
event.scripts.OnEvent(event, 'PLAYER_REGEN_ENABLED')
assert(stance.buttons[1].attributes.spell == 'New Form')

combat = true
enabled.ActionBars = false
assert(bars:Refresh() == false)
assert(stance.shown)
combat = false
event.scripts.OnEvent(event, 'PLAYER_REGEN_ENABLED')
assert(not stance.shown)

enabled.ActionBars = true
local originalCreateFrame = CreateFrame
local visual = setmetatable({}, {__index = function() return function() end end})
local pagingDriver
RegisterStateDriver = function(frame, state, conditions)
    assert(state == 'page')
    pagingDriver = {frame = frame, conditions = conditions}
end
CreateFrame = function(_, name)
    local frame = {name = name, attributes = {}, frameRefs = {}}
    function frame:SetAttribute(key, value) self.attributes[key] = value end
    function frame:SetFrameRef(key, value) self.frameRefs[key] = value end
    function frame:GetFrameRef(key) return self.frameRefs[key] end
    function frame:CreateTexture() return visual end
    function frame:CreateFontString() return visual end
    return setmetatable(frame, {__index = function() return function() end end})
end
bars.RefreshBar = function() end
GetVehicleBarIndex = function() return 10 end
GetOverrideBarIndex = function() return 11 end
GetTempShapeshiftBarIndex = function() return 12 end
local function buildMainBar()
    bars.frames[1] = nil
    bars:GetBarConfig(1).enabled = true
    assert(bars:BuildBar(1))
    assert(pagingDriver and pagingDriver.frame == bars.frames[1])
    return pagingDriver
end
local driver = buildMainBar()
local stateMatches = {
    vehicleui = function(state) return state.vehicle == true end,
    overridebar = function(state) return state.override == true end,
    shapeshift = function(state) return state.shapeshift == true end,
    possessbar = function(state) return state.possess == true end,
}
local function resolvePage(state, conditions)
    for clause in (conditions .. ';'):gmatch('(.-);') do
        local condition, page = clause:match('%[([^%]]+)%]%s*(%d+)')
        if condition then
            local bonus = condition:match('^bonusbar:(%d+)$')
            local bar = condition:match('^bar:(%d+)$')
            local active = stateMatches[condition] and stateMatches[condition](state)
                or bonus and state.bonus == tonumber(bonus)
                or bar and state.bar == tonumber(bar)
            if active then return tonumber(page) end
        else
            return tonumber(clause:match('^%s*(%d+)%s*$'))
        end
    end
end
assert(resolvePage({bar = 3}, driver.conditions) == 3, 'normal paging should follow the selected bar')
assert(resolvePage({}, driver.conditions) == 1, 'normal paging should fall back to page 1')
assert(resolvePage({shapeshift = true}, driver.conditions) == 12,
    'stance paging should use the current temporary form page')
assert(resolvePage({vehicle = true}, driver.conditions) == 10,
    'vehicle paging should use the current vehicle page')
assert(resolvePage({override = true}, driver.conditions) == 11,
    'override paging should use the current override page')
assert(resolvePage({possess = true}, driver.conditions) == 10,
    'possess paging should retain its vehicle page')
assert(resolvePage({vehicle = true, override = true, shapeshift = true}, driver.conditions) == 10,
    'vehicle state should precede override and stance states')
assert(resolvePage({vehicle = true, possess = true}, driver.conditions) == 10,
    'vehicle state should precede possess state')
assert(resolvePage({override = true, shapeshift = true}, driver.conditions) == 11,
    'override state should precede stance state')
assert(resolvePage({bonus = 5}, driver.conditions) == 11,
    'bonus-bar paging should retain its configured page')
local pageHandler = assert(loadstring('return function(self, newstate)\n'
    .. bars.frames[1].attributes['_onstate-page'] .. '\nend'))()
local secureFrame = {buttons = bars.frames[1].buttons}
function secureFrame:GetFrameRef(name)
    return self.buttons[tonumber(name:match('button(%d+)'))]
end
for _, button in ipairs(secureFrame.buttons) do
    button.attributes = {}
    button.SetAttribute = function(self, key, value) self.attributes[key] = value end
end
pageHandler(secureFrame, 14)
for index, button in ipairs(secureFrame.buttons) do
    assert(button.attributes.action == (14 - 1) * 12 + index,
        'secure page handler should update action slots to the selected page')
end
bars.frames[1] = nil
local priorDriver = pagingDriver
enabled.ActionBars = false
assert(not bars:BuildBar(1) and pagingDriver == priorDriver,
    'a disabled module must not register an action-bar page driver')
enabled.ActionBars = true
GetVehicleBarIndex, GetOverrideBarIndex, GetTempShapeshiftBarIndex = nil, nil, nil
driver = buildMainBar()
assert(resolvePage({vehicle = true}, driver.conditions) == 12,
    'missing API fallbacks should preserve the existing vehicle page')
assert(resolvePage({override = true}, driver.conditions) == 14,
    'missing API fallbacks should preserve the existing override page')
assert(resolvePage({shapeshift = true}, driver.conditions) == 13,
    'missing API fallbacks should preserve the existing temporary form page')
local expectedPages = {6, 5, 3, 4, 13, 14, 15}
for barIndex = 2, 8 do
    bars:GetBarConfig(barIndex).enabled = true
    assert(bars:BuildBar(barIndex))
    for buttonIndex = 1, 12 do
        local button = bars.frames[barIndex].buttons[buttonIndex]
        assert(button.attributes.type == 'action')
        assert(button.attributes.action == (expectedPages[barIndex - 1] - 1) * 12 + buttonIndex)
    end
end
CreateFrame = originalCreateFrame

local function nativeBar()
    local bar = {shown = true}
    function bar:IsShown() return self.shown end
    function bar:Hide() self.shown = false end
    function bar:Show() self.shown = true end
    return bar
end
MainActionBar, MultiBarBottomLeft, StanceBar = nativeBar(), nativeBar(), nativeBar()
bars.frames = {}
bars:GetBarConfig(1).enabled = true
bars:GetBarConfig(2).enabled = false
bars.stanceFrame = nil
bars.frames[1] = {
    IsShown = function() return true end,
    buttons = {{IsShown = function() return true end,
        GetAttribute = function(_, key) if key == 'type' then return 'action' end end}},
}
bars:GetRootConfig().hideBlizzardBars = true
bars:ApplyBlizzardBarVisibility()
assert(not MainActionBar.shown and MultiBarBottomLeft.shown and StanceBar.shown)
combat = true
MainActionBar:Show()
hooks[MainActionBar](MainActionBar)
assert(MainActionBar.shown)
combat = false
event.scripts.OnEvent(event, 'PLAYER_REGEN_ENABLED')
assert(not MainActionBar.shown)
bars:GetBarConfig(1).enabled = false
bars:ApplyBlizzardBarVisibility()
assert(MainActionBar.shown and MultiBarBottomLeft.shown and StanceBar.shown)
print('dungeon combat regression tests passed')
