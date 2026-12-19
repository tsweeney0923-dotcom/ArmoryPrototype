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
function methods:StartSizing(corner) self.sizing = corner end
function methods:StopMovingOrSizing() self.sizing = nil end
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
UnitClass = function() return 'Warrior', 'WARRIOR' end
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
local activeProfile = 'Layout A'
local initialProfileManager = {
    GetActiveProfileName = function() return activeProfile end,
    ApplyProfile = function(_, name) activeProfile = name; return true end,
    IsSharedProfile = function() return false end,
    SaveCurrentToProfile = function() return true end,
}
ns.ProfileManager = initialProfileManager
assert(loadfile('Core/ThemeManager.lua'))('ArmoryPrototype', ns)
assert(loadfile('Core/UI/WindowResize.lua'))('ArmoryPrototype', ns)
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
    if widget.label and widget.label.text == 'Theme: Test Palette'
        and (widget.scripts.OnClick or widget.controlKind) then
        themeButton = widget
        break
    end
end
assert(themeButton, 'Settings theme selector was not rendered')
local menuChoices = {}
local menuCallbacks = {}
MenuUtil = {
    CreateContextMenu = function(_, callback)
        menuChoices, menuCallbacks = {}, {}
        callback(nil, {
            CreateTitle = function() end,
            CreateButton = function(_, label, handler)
                menuChoices[#menuChoices + 1] = label
                menuCallbacks[#menuChoices] = handler
            end,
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
    GetShape = function() return 'Circle' end,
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
            and (widget.scripts.OnClick or widget.controlKind) then
            return widget
        end
    end
end
local detail = assert(buttonStartingWith('Tooltip Detail'))
assert(detail.controlKind == 'segments' and detail.value == 'compact')
assert(detail.options[1]._selected and not detail.options[2]._selected)
assert(window.width == 1120 and window.height == 820,
    'Settings must have a larger default window without shrinking controls')
local controls = {}
for _, widget in ipairs(widgets) do
    if widget.parent == window.contentCanvas and widget.controlKind and widget:IsShown() then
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
detail.options[2].scripts.OnClick(detail.options[2])
assert(buttonStartingWith('Tooltip Detail') == detail,
    'segmented controls must be reused during preference refresh')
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
detail = assert(buttonStartingWith('Tooltip Detail'))
assert(detail.value == 'expanded' and detail.options[2]._selected)
detail.options[1].scripts.OnClick(detail.options[1])
apply.scripts.OnClick(apply)
assert(table.concat(tooltip.lines, '\n') == compactTooltip)

local notes = assert(buttonStartingWith('Personal Notes'))
assert(notes.controlKind == 'toggle' and notes.checked)
notes.scripts.OnClick(notes)
assert(not ns.Triage:GetPreferences().personalNotes)
assert(not buttonStartingWith('Personal Notes').checked,
    'toggle display must follow the stored value after rerendering')
assert(buttonStartingWith('Personal Notes') == notes,
    'toggle refresh must reuse its frame rather than accumulate controls')
local location = assert(buttonStartingWith('Tooltip Location'))
assert(location.controlKind == 'dropdown' and location.value == 'both')
location.scripts.OnClick(location)
assert(#menuChoices == 4 and menuChoices[2] == 'Blizzard')
menuCallbacks[2]()
assert(ns.Triage:GetPreferences().tooltipLocation == 'blizzard')
assert(buttonStartingWith('Tooltip Location').value == 'blizzard')
menuCallbacks[1]()
assert(ns.Triage:GetPreferences().tooltipLocation == 'blizzard',
    'stale dropdown callbacks must not overwrite newer rendered preferences')
local retained = ns.Triage:GetPreferences()
retained.legacyPreference = 'preserved'
ArmoryPrototypeDB.triage.notes['id:500'] = 'Preserve this note'
local reloadNamespace = {}
assert(loadfile('Modules/Bags/Triage/TriagePersistence.lua'))('ArmoryPrototype', reloadNamespace)
assert(loadfile('Modules/Bags/Triage.lua'))('ArmoryPrototype', reloadNamespace)
assert(reloadNamespace.Triage:GetPreferences() == retained)
assert(not reloadNamespace.Triage:GetPreferences().personalNotes
    and reloadNamespace.Triage:GetPreferences().tooltipLocation == 'blizzard')
local resetTriage = assert(buttonStartingWith('Reset Page'))
resetTriage.scripts.OnClick(resetTriage)
assert(retained.personalNotes and retained.tooltipLocation == 'both'
    and retained.tooltipVerbosity == 'compact' and retained.tooltipDetailedShift
    and retained.tooltipVendorValue)
assert(retained.legacyPreference == 'preserved'
    and ArmoryPrototypeDB.triage.notes['id:500'] == 'Preserve this note',
    'Reset Page must restore known defaults without deleting unrelated preferences or notes')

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
ns.ModuleManager = nil
window.resizeHandle.scripts.OnDragStart(window.resizeHandle)
assert(window.sizing == 'BOTTOMRIGHT')
window:SetSize(900, 700)
window.resizeHandle.scripts.OnDragStop(window.resizeHandle)
assert(not window.sizing)
InCombatLockdown = function() return true end
window.resizeHandle.scripts.OnDragStart(window.resizeHandle)
assert(not window.sizing, 'Settings resizing must not start in combat')
InCombatLockdown = function() return false end
window:Hide()
assert(ns.OpenSettingsPage('Bags', 'Triage'))
assert(window.width == 900 and window.height == 700,
    'manual Settings size must survive reopening without changing SavedVariables')

local bars = {
    ['Layout A'] = {enabled = true, buttons = 12, perRow = 12, spacing = 4, scale = 1},
    ['Layout B'] = {enabled = false, buttons = 12, perRow = 12, spacing = 4, scale = 1, retained = true},
}
ns.ProfileManager = initialProfileManager
ns.ActionBars = {
    GetBarConfig = function() return bars[activeProfile] end,
    GetRootConfig = function() return {hideBlizzardBars = false} end,
    SetOption = function(_, _, key, value) bars[activeProfile][key] = value; return true end,
}
assert(ns.OpenSettingsPage('Action Bars', 'Bar 1'))
assert(buttonStartingWith('Enabled').checked)
initialProfileManager:ApplyProfile('Layout B')
assert(not buttonStartingWith('Enabled').checked,
    'profile application must refresh the currently displayed controls')
local enabledBar = buttonStartingWith('Enabled')
enabledBar.scripts.OnClick(enabledBar)
assert(bars['Layout B'].enabled and bars['Layout A'].enabled and bars['Layout B'].retained)
local numeric = assert(buttonStartingWith('Buttons'))
assert(numeric.controlKind == 'number')
numeric.slider:SetValue(6)
assert(bars['Layout B'].buttons == 12, 'numeric dragging must not interrupt the active slider')
numeric.slider.scripts.OnMouseUp(numeric.slider)
assert(buttonStartingWith('Buttons') == numeric,
    'numeric controls must be reused after saving')
assert(bars['Layout B'].buttons == 6 and bars['Layout A'].buttons == 12,
    'numeric changes must save only to the current editable profile')
local staleNumeric = assert(buttonStartingWith('Buttons'))
staleNumeric.slider:SetValue(5)
local staleRelease = staleNumeric.slider.scripts.OnMouseUp
initialProfileManager:ApplyProfile('Layout A')
staleRelease(staleNumeric.slider)
assert(bars['Layout A'].buttons == 12 and bars['Layout B'].buttons == 6,
    'releasing a stale slider after profile switching must not overwrite either profile')
bars['Layout A'].buttons = 'invalid'
assert(ns.OpenSettingsPage('Action Bars', 'Bar 1'))
assert(buttonStartingWith('Buttons')._disabled and bars['Layout A'].buttons == 'invalid',
    'invalid numeric settings must be reported and retained, not silently coerced')
bars['Layout A'].buttons = 12
assert(ns.Triage:GetPreferences() == retained and retained.legacyPreference == 'preserved',
    'profile application must not replace account-wide Triage preferences')
ns.ActionBars = nil
local pendingModule, runtimeModule = false, false
local module = {name = 'Bags', description = 'Bags module', implemented = true}
ns.ModuleManager = {
    Initialize = function() end,
    GetModules = function() return {Bags = module} end,
    GetModule = function() return module end,
    IsEnabled = function() return runtimeModule end,
    GetPendingEnabled = function() return pendingModule end,
    SetPendingEnabled = function(_, _, value) pendingModule = value end,
    HasPendingChanges = function() return pendingModule ~= runtimeModule end,
    ApplyPending = function() runtimeModule = pendingModule; return true end,
    NeedsReload = function() return false end,
    GetSuppressReloadPrompt = function() return false end,
    ResetPendingDefaults = function() pendingModule = false end,
}
assert(ns.OpenSettingsPage('General', 'Modules'))
local moduleToggle = assert(buttonStartingWith('Preference'))
assert(moduleToggle.controlKind == 'toggle' and not moduleToggle.checked)
moduleToggle.scripts.OnClick(moduleToggle)
assert(pendingModule and not runtimeModule,
    'module toggle conversion must preserve staged changes until Apply')
apply.scripts.OnClick(apply)
assert(runtimeModule)
resetTriage.scripts.OnClick(resetTriage)
assert(not pendingModule and runtimeModule,
    'Reset Page must stage module defaults without bypassing Apply')
apply.scripts.OnClick(apply)
assert(not runtimeModule)
ns.ModuleManager = nil
assert(loadfile('UI/CategorySettings.lua'))('ArmoryPrototype', ns)
local categoryEditable = true
local categoryState = {priority = 0, sort = 'default', pinned = false,
    hidden = false, collapsed = false, view = 'flat', group = 'None'}
local pendingGroup
ns.ArmoryCategorySelected = 'Test Category'
ns.InventoryCategories = {
    CreateCategory = function() return false end,
    ActiveEditableProfile = function()
        if categoryEditable then return 'Layout A' end
        return nil, 'Shared profile requires confirmation.'
    end,
    NeedsSharedLayoutConfirmation = function() return not categoryEditable end,
    ConfirmSharedLayoutEditing = function() categoryEditable = true; return true end,
    CategoryExists = function() return true end,
    IsCustom = function() return true end,
    IsBuiltin = function() return false end,
    GetAllNames = function() return {'Test Category'} end,
    PreviewCategory = function() return 0, {} end,
    GetAssignments = function() return {101, 102} end,
    GetRule = function() return 'name:kept rule' end,
    SORT_MODES = {'default', 'name', 'quality', 'count', 'ilvl'},
    GetPriority = function() return categoryState.priority end,
    SetPriority = function(_, _, value) categoryState.priority = value; return true end,
    GetSortMode = function() return categoryState.sort end,
    SetSortMode = function(_, _, value) categoryState.sort = value; return true end,
    IsPinned = function() return categoryState.pinned end,
    SetPinned = function(_, _, value) categoryState.pinned = value; return true end,
    IsHidden = function() return categoryState.hidden end,
    SetHidden = function(_, _, value) categoryState.hidden = value; return true end,
    IsCollapsed = function() return categoryState.collapsed end,
    SetCollapsed = function(_, _, value) categoryState.collapsed = value; return true end,
    GetGroupBy = function() return pendingGroup or categoryState.group end,
    SetPreviewGroupBy = function(_, _, value) pendingGroup = value; return true end,
    ApplyPreview = function() categoryState.group = pendingGroup; pendingGroup = nil end,
    PreviewDescription = function() return 'Preview' end,
    GetLayoutSettings = function() return {categoryPresentation = categoryState.view} end,
    SetLayoutOption = function(_, key, value)
        assert(key == 'categoryPresentation'); categoryState.view = value; return true
    end,
}
assert(ns.OpenSettingsPage('Bags', 'Categories'))
local pinned = assert(buttonStartingWith('Pinned'))
assert(pinned.controlKind == 'toggle' and not pinned.checked)
pinned.scripts.OnClick(pinned)
local visible = assert(buttonStartingWith('Visible'))
visible.scripts.OnClick(visible)
local collapsed = assert(buttonStartingWith('Collapsed'))
collapsed.scripts.OnClick(collapsed)
assert(categoryState.pinned and categoryState.hidden and categoryState.collapsed)
local priority = assert(buttonStartingWith('Priority'))
assert(priority.controlKind == 'number')
assert(priority.points.TOPLEFT[5] - priority.height - pinned.points.TOPLEFT[5] >= 7,
    'the taller priority slider must retain a gap before category placement controls')
priority.slider:SetValue(10)
priority.slider.scripts.OnMouseUp(priority.slider)
assert(categoryState.priority == 10)
local sort = assert(buttonStartingWith('Sort'))
assert(sort.controlKind == 'dropdown')
sort.scripts.OnClick(sort)
menuCallbacks[3]()
assert(categoryState.sort == 'quality')
local group = assert(buttonStartingWith('Group By:'))
group.scripts.OnClick(group)
menuCallbacks[2]()
assert(pendingGroup == 'Expansion' and categoryState.group == 'None',
    'category dropdown conversion must preserve Group By preview semantics')
local applyGroup = assert(buttonStartingWith('Apply Group By'))
applyGroup.scripts.OnClick(applyGroup)
assert(categoryState.group == 'Expansion')
local view = assert(buttonStartingWith('View:'))
view.scripts.OnClick(view)
menuCallbacks[2]()
assert(categoryState.view == 'hierarchical')
resetTriage.scripts.OnClick(resetTriage)
assert(categoryState.priority == 0 and categoryState.sort == 'default'
    and not categoryState.pinned and not categoryState.hidden
    and not categoryState.collapsed and categoryState.view == 'flat')
assert(pendingGroup == 'None' and categoryState.group == 'Expansion')
assert(ns.InventoryCategories:GetRule() == 'name:kept rule'
    and #ns.InventoryCategories:GetAssignments() == 2,
    'Reset Page must not remove category rules or manual assignments')
applyGroup = assert(buttonStartingWith('Apply Group By'))
applyGroup.scripts.OnClick(applyGroup)
assert(categoryState.group == 'None')
categoryEditable = false
categoryState.pinned = true
assert(ns.OpenSettingsPage('Bags', 'Categories'))
assert(buttonStartingWith('Pinned')._disabled and buttonStartingWith('Visible')._disabled
    and buttonStartingWith('Priority')._disabled and buttonStartingWith('Sort')._disabled
    and buttonStartingWith('View:')._disabled,
    'converted category preferences must preserve shared/read-only safeguards')
assert(not buttonStartingWith('Collapsed')._disabled,
    'session-only category collapse must remain available')
resetTriage.scripts.OnClick(resetTriage)
assert(categoryState.pinned, 'Reset Page must not change read-only category preferences')
local confirmCategory = assert(buttonStartingWith('Confirm Shared Profile Editing'))
confirmCategory.scripts.OnClick(confirmCategory)
assert(not buttonStartingWith('Pinned')._disabled)
ns.InventoryCategories = nil
assert(ns.OpenSettingsPage('Appearance', 'Themes'))
local emblem = assert(buttonStartingWith('Faction Emblem'))
local storedEmblem = saved.factionEmblem
emblem.scripts.OnClick(emblem)
assert(saved.factionEmblem == storedEmblem
    and ns.ThemeManager:GetPending().factionEmblem ~= storedEmblem,
    'appearance toggles must remain preview-only until Apply')
apply.scripts.OnClick(apply)
assert(saved.factionEmblem ~= storedEmblem)
assert(ns.OpenSettingsPage('World Map', 'General'))
assert(window.contentScroll:GetVerticalScroll() == 0
    and window.contentScroll:GetHorizontalScroll() == 0,
    'changing categories must reset content scrolling')

ns.ModuleManager, ns.ProfileManager, ns.MinimapModule, ns.QuestTrackerController = nil, nil, nil, nil
GetSpecialization = function() return nil end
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
