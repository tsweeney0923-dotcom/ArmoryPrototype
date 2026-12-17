local methods = {}
local widgets = {}
local function newWidget()
    local widget = setmetatable({scripts = {}}, {
        __index = function(_, key)
            if methods[key] then return methods[key] end
            if key:match('^Set') or key:match('^Clear') or key:match('^Enable')
                or key:match('^Disable') or key:match('^Register') or key:match('^Update') then
                return function() end
            end
        end,
    })
    widgets[#widgets + 1] = widget
    return widget
end
function methods:CreateTexture() return newWidget() end
function methods:CreateFontString() return newWidget() end
function methods:SetColorTexture(...) self.color = {...} end
function methods:SetTextColor(...) self.textColor = {...} end
function methods:SetTexture(path) self.texture = path end
function methods:SetText(text) self.text = text end
function methods:SetScript(event, handler) self.scripts[event] = handler end
function methods:HookScript() end
function methods:GetHeight() return 100 end
function methods:GetVerticalScroll() return 0 end
function methods:GetFrameLevel() return 1 end
function methods:IsShown() return self.shown == true end
function methods:Hide() self.shown = false end
function methods:Show() self.shown = true end
function methods:SetShown(shown) self.shown = shown end
function CreateFrame() return newWidget() end
function wipe(t) for key in pairs(t) do t[key] = nil end end

StaticPopupDialogs, SlashCmdList, UISpecialFrames = {}, {}, {}
UIParent = newWidget()
STANDARD_TEXT_FONT = 'font'
UnitFactionGroup = function() return 'Alliance' end
UnitRace = function() return 'Human', 'Human' end
C_AddOns = {IsAddOnLoaded = function(name)
    return name == 'TestTheme' or name == 'TestThemeLate'
end}

local saved = {
    theme = 'modernarmory',
    settingsPage = 'Appearance',
    accentMode = 'gold',
    customColor = {0.8, 0.6, 0.3},
    factionEmblem = true,
    settingsX = 0,
    settingsY = 0,
}
local savedModules = {
    CharacterSheet = true,
    DeveloperTools = true,
    Minimap = true,
    Whispers = true,
    ActionBars = true,
    CastBars = true,
    UnitFrames = false,
    Bags = false,
    QuestTracker = false,
    WorldMap = false,
    Tooltips = false,
    GearEvaluation = false,
}
local moduleDefinitions = {}
for id, enabled in pairs(savedModules) do
    moduleDefinitions[id] = {name = id, description = 'Test module', implemented = id ~= 'QuestTracker'}
end
local moduleDB = {modules = savedModules, preferences = {suppressModuleReloadPrompt = false}}
local modulePending
local function beginModuleChanges()
    modulePending = {}
    for id, enabled in pairs(moduleDB.modules) do modulePending[id] = enabled end
end
local moduleManager = {
    GetModule = function(_, id) return moduleDefinitions[id] end,
    GetModules = function() return moduleDefinitions end,
    Initialize = function() return moduleDB end,
    IsEnabled = function(_, id)
      return moduleDefinitions[id] and moduleDefinitions[id].implemented and moduleDB.modules[id] == true
    end,
    GetPending = function()
      if not modulePending then beginModuleChanges() end
      return modulePending
    end,
    GetPendingEnabled = function(self, id) return self:GetPending()[id] == true end,
    SetPendingEnabled = function(self, id, enabled) self:GetPending()[id] = enabled == true; return true end,
    HasPendingChanges = function(self)
      for id, enabled in pairs(self:GetPending()) do
        if enabled ~= (moduleDB.modules[id] == true) then return true end
      end
      return false
    end,
    GetSuppressReloadPrompt = function() return false end,
}
local ns = {
    InitSettings = function() return saved end,
    GetSetting = function(key) return saved[key] end,
    SetSetting = function(key, value) saved[key] = value return true end,
    ApplyTheme = function() end,
    ApplyBorder = function() end,
    EnableWindowFocus = function() end,
    ModuleManager = moduleManager,
}
assert(loadfile('Core/ThemeManager.lua'))('ArmoryPrototype', ns)
assert(loadfile('UI/SettingsPanel.lua'))('ArmoryPrototype', ns)
assert(ArmoryThemeAPI:RegisterTheme('TestTheme', {
    apiVersion = 1,
    id = 'test.palette',
    name = 'Test Palette',
    palette = {card = {0.2, 0.3, 0.4, 0.9}, text = {0.6, 0.7, 0.8}},
    textures = {['settings.background'] = 'Interface\\AddOns\\TestTheme\\background.png'},
}))
assert(ns.ThemeManager:SetTheme('test.palette'))
assert(ns.OpenSettingsPage('Appearance', 'Themes'))
local window = ns.settingsWindow
assert(window.themeBackground.texture == 'Interface\\AddOns\\TestTheme\\background.png')

assert(ArmoryThemeAPI:RegisterTheme('TestThemeLate', {
    apiVersion = 1,
    id = 'test.late',
    name = 'Test Late Theme',
    palette = {accent = {0.4, 0.6, 0.8}},
}))
ns.ThemeManager:OnAddonLoaded('TestThemeLate')
local themeButton
for _, widget in ipairs(widgets) do
    if widget.label and widget.label.text == 'Theme: Test Palette  v'
        and widget.scripts.OnClick then
        themeButton = widget
        break
    end
end
assert(themeButton, 'Settings theme selector was not rendered')
local menuChoices = {}
MenuUtil = {
    CreateContextMenu = function(_, callback)
        callback(nil, {
            CreateTitle = function() end,
            CreateButton = function(_, label) menuChoices[#menuChoices + 1] = label end,
        })
    end,
}
themeButton.scripts.OnClick(themeButton)
local foundLateTheme = false
for _, label in ipairs(menuChoices) do
    if label == 'Test Late Theme' then foundLateTheme = true end
end
assert(foundLateTheme, 'Settings theme choices did not refresh after addon registration')

assert(ns.OpenSettingsPage('General', 'Modules'))
assert(ns.OpenSettingsPage('Character Sheet', 'Equipment'))
assert(not ns.OpenSettingsPage('Bags', 'Inventory'), 'disabled module categories should be hidden')
moduleDefinitions.CharacterSheet.implemented = false
assert(not ns.OpenSettingsPage('Character Sheet', 'Equipment'), 'unavailable modules should reject navigation')
assert(saved.settingsPage == 'General', 'unavailable module navigation should return to General > Modules')
moduleDefinitions.CharacterSheet.implemented = true
moduleManager:SetPendingEnabled('CharacterSheet', false)
assert(ns.OpenSettingsPage('General', 'Modules'))
local foundLoadedState, foundPendingState = false, false
for _, widget in ipairs(widgets) do
    if widget.text == 'Loaded: ON  |  Saved: ON  |  Pending: ON' then foundLoadedState = true end
    if widget.text == 'Loaded: ON  |  Saved: ON  |  Pending: OFF' then foundPendingState = true end
end
assert(foundLoadedState, 'module page should distinguish currently loaded and saved state')
assert(foundPendingState, 'module page should display staged selections separately')
local card
for texture in pairs(ns.ThemeSurfaces) do
    if texture._themeRole == 'card' then card = texture end
end
assert(card and card.color[1] == 0.2 and card.color[2] == 0.3)

assert(ns.ThemeManager:SetTheme('modernarmory'))
ns.ThemeManager:Refresh()
assert(card.color[1] == card._themeBaseColor[1])
assert(window.themeBackground.texture == nil)

assert(ns.ThemeManager:SetTheme('test.palette'))
ns.ThemeManager:Refresh()
assert(card.color[1] == 0.2 and card.color[2] == 0.3)
assert(window.themeBackground.texture == 'Interface\\AddOns\\TestTheme\\background.png')
print('Settings theme tests passed.')
