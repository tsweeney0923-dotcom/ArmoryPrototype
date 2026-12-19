local methods = {}
local widgets = {}
local function newWidget(parent, kind)
    local widget = setmetatable({scripts = {}, parent = parent, kind = kind, shown = true}, {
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
function methods:CreateTexture() return newWidget(self, 'region') end
function methods:CreateFontString() return newWidget(self, 'region') end
function methods:SetColorTexture(...) self.color = {...} end
function methods:SetTextColor(...) self.textColor = {...} end
function methods:SetTexture(path) self.texture = path end
function methods:SetText(text) self.text = text end
function methods:SetScript(event, handler) self.scripts[event] = handler end
function methods:HookScript(event, callback)
    self.hooks = self.hooks or {}
    self.hooks[event] = self.hooks[event] or {}
    table.insert(self.hooks[event], callback)
end
local function fire(widget, event, ...)
    if widget.scripts[event] then widget.scripts[event](widget, ...) end
    for _, callback in ipairs(widget.hooks and widget.hooks[event] or {}) do
        callback(widget, ...)
    end
end
function methods:SetSize(width, height)
    self.width, self.height = width, height
    fire(self, 'OnSizeChanged', width, height)
end
function methods:SetWidth(width) self.width = width end
function methods:SetHeight(height) self.height = height end
function methods:SetPoint(point, relative, relativePoint, x, y)
    if type(relative) == 'number' then
        x, y, relative, relativePoint = relative, relativePoint, self.parent, point
    end
    self.points = self.points or {}
    self.points[point] = {point, relative or self.parent, relativePoint or point, x or 0, y or 0}
end
function methods:ClearAllPoints() self.points = {} end
function methods:GetNumPoints()
    local count = 0
    for _ in pairs(self.points or {}) do count = count + 1 end
    return count
end
function methods:GetPoint(index)
    local count = 0
    for _, point in pairs(self.points or {}) do
        count = count + 1
        if count == (index or 1) then return unpack(point) end
    end
end
function methods:GetWidth()
    if self.points and self.points.TOPLEFT and self.points.BOTTOMRIGHT then
        return self.parent:GetWidth() + self.points.BOTTOMRIGHT[4] - self.points.TOPLEFT[4]
    end
    return self.width or 100
end
function methods:GetHeight()
    if self.points and self.points.TOPLEFT and self.points.BOTTOMRIGHT then
        return self.parent:GetHeight() + self.points.TOPLEFT[5] - self.points.BOTTOMRIGHT[5]
    end
    return self.height or (self.kind == 'region' and 14 or 100)
end
function methods:GetTop() return 0 end
function methods:GetLeft() return 0 end
function methods:GetBottom()
    local point = self.points and self.points.TOPLEFT
    return (point and point[5] or 0) - self:GetHeight()
end
function methods:GetRight()
    local point = self.points and self.points.TOPLEFT
    return (point and point[4] or 0) + self:GetWidth()
end
function methods:GetParent() return self.parent end
function methods:SetParent(parent) self.parent = parent end
function methods:GetChildren()
    local result = {}
    for _, widget in ipairs(widgets) do
        if widget.parent == self and widget.kind ~= 'region' then result[#result + 1] = widget end
    end
    return unpack(result)
end
function methods:GetRegions()
    local result = {}
    for _, widget in ipairs(widgets) do
        if widget.parent == self and widget.kind == 'region' then result[#result + 1] = widget end
    end
    return unpack(result)
end
function methods:GetScale() return self.scale or 1 end
function methods:SetScale(scale) self.scale = scale end
function methods:SetMinMaxValues(minimum, maximum) self.minimum, self.maximum = minimum, maximum end
function methods:GetMinMaxValues() return self.minimum or 0, self.maximum or 0 end
function methods:SetValue(value) self.value = value; fire(self, 'OnValueChanged', value) end
function methods:SetScrollChild(child) self.scrollChild = child end
function methods:SetVerticalScroll(value) self.verticalScroll = value end
function methods:GetVerticalScroll() return self.verticalScroll or 0 end
function methods:SetHorizontalScroll(value) self.horizontalScroll = value end
function methods:GetHorizontalScroll() return self.horizontalScroll or 0 end
function methods:GetFrameLevel() return 1 end
function methods:IsShown() return self.shown == true and (not self.parent or self.parent:IsShown()) end
function methods:Hide() self.shown = false; fire(self, 'OnHide') end
function methods:Show() self.shown = true; fire(self, 'OnShow') end
function methods:SetShown(shown) self.shown = shown end
function CreateFrame(kind, _, parent, template)
    local widget = newWidget(parent, kind)
    if template == 'UIPanelScrollFrameTemplate' then widget.ScrollBar = newWidget(widget) end
    return widget
end
function hooksecurefunc(widget, method, callback)
    local original = widget[method]
    widget[method] = function(...)
        original(...)
        callback(...)
    end
end
function wipe(t) for key in pairs(t) do t[key] = nil end end

StaticPopupDialogs, SlashCmdList, UISpecialFrames = {}, {}, {}
UIParent = newWidget()
UIParent:SetSize(1920, 1080)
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
local ns = {
    InitSettings = function() return saved end,
    GetSetting = function(key) return saved[key] end,
    SetSetting = function(key, value) saved[key] = value return true end,
    ApplyTheme = function() end,
    ApplyBorder = function() end,
    EnableWindowFocus = function() end,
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

assert(ns.OpenSettingsPage('Quest Tracker', 'General'))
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

ArmoryPrototypeDB = {
    settings = saved,
    questTracker = {preferredEngine = 'armory', failedEngine = 'armory', retained = true},
    minimapModule = {shape = 'Square'},
    statBars = {health = {enabled = false}},
    priorityMode = 'custom',
    showTrueStats = true,
}
local modulesReset, profileReset, minimapReset, trackerReset
ns.ModuleManager = {ResetDefaults = function() modulesReset = true end}
ns.ProfileManager = {ApplyProfile = function(_, name) profileReset = name return true end}
ns.MinimapModule = {
    ResetPosition = function() minimapReset = true end,
    RefreshAppearance = function() end,
}
ns.QuestTrackerController = {Initialize = function() trackerReset = true end}
ns.ApplySettingsSnapshot = function(snapshot)
    for key, value in pairs(snapshot) do saved[key] = value end
end
StaticPopupDialogs.ARMORY_RESET_ALL_CONFIRM.OnAccept()
assert(modulesReset and profileReset == 'Default' and minimapReset and trackerReset)
assert(ArmoryPrototypeDB.questTracker.preferredEngine == 'blizzard')
assert(ArmoryPrototypeDB.questTracker.failedEngine == nil and ArmoryPrototypeDB.questTracker.retained)
assert(ArmoryPrototypeDB.minimapModule.shape == 'Circle')
assert(next(ArmoryPrototypeDB.statBars) == nil)
assert(ArmoryPrototypeDB.priorityMode == 'recommended' and not ArmoryPrototypeDB.showTrueStats)
assert(saved.factionEmblem and saved.showMinimap and saved.showGameMenu)

assert(loadfile('Modules/Bags/Triage/TriagePersistence.lua'))('ArmoryPrototype', ns)
assert(loadfile('Modules/Bags/Triage.lua'))('ArmoryPrototype', ns)
assert(loadfile('Modules/Bags/Triage/TriageExplanation.lua'))('ArmoryPrototype', ns)
ns.Triage.Evaluate = function()
    return {state = 'KEEP', reasons = {{code = 'keep', text = 'Keep this item'}}, vendorPrice = 100}
end
local tooltip = {lines = {}}
function tooltip:AddLine(text) self.lines[#self.lines + 1] = text end
local refreshCount = 0
ns.ItemTooltipPresenter = {RefreshActive = function()
    refreshCount = refreshCount + 1
    tooltip.lines = {}
    ns.TriageExplanation:Append(tooltip, {id = 500})
end}
assert(ns.OpenSettingsPage('Bags', 'Triage'))
local function buttonStartingWith(text)
    for _, widget in ipairs(widgets) do
        if widget:IsShown() and widget.label and widget.label.text:sub(1, #text) == text
            and widget.scripts.OnClick then
            return widget
        end
    end
end
local detail = assert(buttonStartingWith('Tooltip Detail: COMPACT'))
assert(window.width == 1040 and window.height == 760,
    'Settings must have a larger default window without shrinking controls')
local controls = {}
for _, widget in ipairs(widgets) do
    if widget.parent == window.contentCanvas and widget.kind == 'Button' and widget:IsShown() then
        controls[#controls + 1] = widget
        assert(widget.width == 330 and widget.height == 27)
    end
end
assert(#controls == 15)
for index, a in ipairs(controls) do
    local ap = assert(a.points.TOPLEFT)
    for other = index + 1, #controls do
        local b = controls[other]
        local bp = assert(b.points.TOPLEFT)
        assert(ap[4] + a.width <= bp[4] or bp[4] + b.width <= ap[4]
            or ap[5] - a.height >= bp[5] or bp[5] - b.height >= ap[5],
            'Triage settings controls must not overlap: ' .. a.label.text .. ' / ' .. b.label.text)
    end
end
ns.ItemTooltipPresenter:RefreshActive()
local compactTooltip = table.concat(tooltip.lines, '\n')
local beforeApply = refreshCount
detail.scripts.OnClick(detail)
assert(ns.Triage:GetPreferences().tooltipVerbosity == 'expanded')
assert(refreshCount == beforeApply + 1)
assert(table.concat(tooltip.lines, '\n') ~= compactTooltip,
    'Settings detail selection must change rendered content')
local expandedTooltip = table.concat(tooltip.lines, '\n')
local apply = assert(buttonStartingWith('Apply'))
apply.scripts.OnClick(apply)
assert(ns.Triage:GetPreferences().tooltipVerbosity == 'expanded'
    and table.concat(tooltip.lines, '\n') == expandedTooltip,
    'Apply must preserve the selected live tooltip detail and saved preference')
detail = assert(buttonStartingWith('Tooltip Detail: EXPANDED'))
detail.scripts.OnClick(detail)
apply.scripts.OnClick(apply)
assert(table.concat(tooltip.lines, '\n') == compactTooltip)

local positionX, positionY = saved.settingsX, saved.settingsY
UIParent:SetSize(800, 600)
window:SetScale(1.5)
assert(window.width * 1.5 < 800 and window.height * 1.5 < 600,
    'Settings bounds must account for smaller screens and selected UI scale')
assert(saved.settingsX == positionX and saved.settingsY == positionY,
    'screen fitting must not overwrite saved positioning')
assert(window.contentHorizontalScroll:IsShown(),
    'narrow viewports must scroll horizontally instead of shrinking buttons')
assert(window.contentScroll.scrollChild.height > window.contentScroll:GetHeight(),
    'short viewports must scroll vertically instead of clipping controls')
window.contentScroll.scripts.OnMouseWheel(window.contentScroll, -100)
local maxScroll = window.contentScroll.scrollChild.height - window.contentScroll:GetHeight()
assert(window.contentScroll:GetVerticalScroll() == maxScroll)
apply.scripts.OnClick(apply)
assert(window.contentScroll:GetVerticalScroll() == maxScroll,
    'Apply on the same page must preserve a valid scroll offset')
IsShiftKeyDown = function() return true end
window.contentScroll.scripts.OnMouseWheel(window.contentScroll, -100)
assert(window.contentScroll:GetHorizontalScroll() > 0)
IsShiftKeyDown = function() return false end
for _, name in ipairs({'Reset Page', 'Apply', 'Close', 'Reset to Defaults'}) do
    local button = assert(buttonStartingWith(name))
    assert(button.parent == window, 'footer controls must stay outside scrolling content')
    assert(button.height == 28)
end
local close = assert(buttonStartingWith('Close'))
assert(close.points.BOTTOMRIGHT[4] == -18 and close.points.BOTTOMRIGHT[5] == 13)
local resetPage = assert(buttonStartingWith('Reset Page'))
assert(resetPage.points.RIGHT[2] == apply and apply.points.RIGHT[2] == close)
assert(window.width - 18 - close.width - 8 - apply.width - 8 - resetPage.width >= 0,
    'all three lower footer buttons must fit inside a small window')
local resetDefaults = assert(buttonStartingWith('Reset to Defaults'))
assert(resetDefaults.points.BOTTOMLEFT[5] >= 13 + close.height,
    'Reset to Defaults must occupy a separate non-overlapping footer row')
UIParent:SetSize(1024, 720)
window.scripts.OnEvent(window, 'DISPLAY_SIZE_CHANGED')
assert(window.width * 1.5 < 1024 and window.height * 1.5 < 720,
    'display changes must re-fit Settings without changing the selected scale')
UIParent:SetSize(1920, 1080)
window:SetScale(1)
assert(ns.OpenSettingsPage('World Map', 'General'))
assert(window.contentScroll:GetVerticalScroll() == 0
    and window.contentScroll:GetHorizontalScroll() == 0,
    'changing categories must reset content scrolling')

ns.ModuleManager, ns.ProfileManager, ns.MinimapModule, ns.QuestTrackerController = nil, nil, nil, nil
GetSpecialization = function() return nil end
UnitClass = function() return 'Warrior', 'WARRIOR' end
ns.DefaultOrder = function() return {'Haste', 'Crit', 'Mastery', 'Versatility'} end
ns.CurrentOrder = ns.DefaultOrder
local settingsSource = assert(io.open('UI/SettingsPanel.lua', 'r'))
local navigation = settingsSource:read('*a'):match('local nav = (%b{})')
settingsSource:close()
local routes = assert(loadstring('return ' .. assert(navigation)))()
local routeCount = 0
for _, category in ipairs(routes) do
    for _, subpage in ipairs(category[2]) do
        assert(ns.OpenSettingsPage(category[1], subpage))
        assert(window.contentScroll.scrollChild.height >= window.contentScroll:GetHeight())
        assert(window.contentScroll.scrollChild.width >= window.contentScroll:GetWidth())
        assert(buttonStartingWith('Close').parent == window)
        routeCount = routeCount + 1
    end
end
print('Settings navigation routes checked: ' .. routeCount)
print('Settings theme tests passed.')
