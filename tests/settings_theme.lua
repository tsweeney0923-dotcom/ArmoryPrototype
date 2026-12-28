local ui = assert(loadfile('tests/helpers/ui_mock.lua'))()()
local methods, widgets = ui.methods, ui.widgets
local function buttonStartingWith(prefix)
    for _, widget in ipairs(widgets) do
        if widget:IsShown() and widget.label and type(widget.label.text) == 'string'
            and widget.label.text:sub(1, #prefix) == prefix then return widget end
    end
end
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
assert(loadfile('Core/UI/SettingsControls.lua'))('ArmoryPrototype', ns)
assert(loadfile('Core/UI/Pagination.lua'))('ArmoryPrototype', ns)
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

assert(ns.OpenSettingsPage('Appearance', 'Themes'))
local apply = assert(buttonStartingWith('Apply'))
local resetPage = assert(buttonStartingWith('Reset Page'))

local function closeEnough(actual, expected)
    return math.abs(actual - expected) < 0.001
end
local backgroundPoints = window.themeBackground.points
assert(backgroundPoints.TOPLEFT[4] == -6 and backgroundPoints.TOPLEFT[5] == 6
    and backgroundPoints.BOTTOMRIGHT[4] == 6 and backgroundPoints.BOTTOMRIGHT[5] == -6,
    'Settings artwork must extend beyond each edge of the window')
local appearanceNav
for _, widget in ipairs(widgets) do
    if widget.navKind == 'category' and widget.caption:GetText() == 'Appearance' then
        appearanceNav = widget
        break
    end
end
assert(appearanceNav, 'Appearance navigation item was not rendered')
local navChild = appearanceNav:GetParent()
local navScroll = navChild:GetParent()
local footerText
for _, widget in ipairs(widgets) do
    if widget.parent == window and widget:GetText():find('^Addon Version:') then
        footerText = widget
        break
    end
end
assert(footerText, 'Settings footer text was not rendered')
local function assertChromeLayout(width, height)
    window:SetSize(width, height)
    local divider = (width + 12) * 371 / 1536 - 6
    local header = (height + 12) * 127 / 1024 - 6
    local footer = (height + 12) * 104 / 1024 - 6
    local viewport = window.contentScroll.points
    assert(closeEnough(viewport.TOPLEFT[4], divider + 16)
        and closeEnough(viewport.TOPLEFT[5], -header - 14)
        and closeEnough(viewport.BOTTOMRIGHT[5], footer + 20),
        'content must remain clear of the artwork dividers during resizing')
    assert(closeEnough(navScroll.points.TOPLEFT[5], -header - 12)
        and closeEnough(navScroll.points.BOTTOMLEFT[5], footer + 10)
        and navScroll.points.TOPLEFT[4] + navScroll:GetWidth() < divider,
        'navigation must remain between the artwork dividers')
    assert(appearanceNav:GetWidth() <= navChild:GetWidth()
        and appearanceNav.caption:GetWidth() < appearanceNav:GetWidth(),
        'navigation controls and labels must fit their resized sidebar')
    local reset = assert(buttonStartingWith('Reset to Defaults'))
    local closeButton = assert(buttonStartingWith('Close'))
    local resetRight = reset.points.BOTTOMLEFT[4] + reset:GetWidth()
    local actionsLeft = width + closeButton.points.BOTTOMRIGHT[4] - closeButton:GetWidth() - 8 - apply:GetWidth()
        - 8 - resetPage:GetWidth()
    assert(resetRight + 8 <= actionsLeft,
        'footer controls must not overlap as the window is resized')
    assert(closeButton.points.BOTTOMRIGHT[5] + closeButton:GetHeight() <= footer - 3,
        'footer controls must remain below the artwork divider')
    assert(navScroll:GetVerticalScroll() <= math.max(0, navChild:GetHeight() - navScroll:GetHeight()),
        'navigation scroll must be clamped after resizing')
end
window.resizeHandle.scripts.OnDragStart(window.resizeHandle)
assert(window.sizing == 'BOTTOMRIGHT')
assertChromeLayout(1120, 820)
assert(footerText:IsShown())
assertChromeLayout(700, 600)
navScroll:SetVerticalScroll(100000)
assertChromeLayout(522, 400)
assert(not footerText:IsShown(), 'footer text must yield space to actions in a narrow window')
assertChromeLayout(1120, 820)
assert(footerText:IsShown(), 'footer text must return when the window is widened')
window.resizeHandle.scripts.OnDragStop(window.resizeHandle)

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
assert(close.points.BOTTOMRIGHT[4] <= -18)
local resetPage = assert(buttonStartingWith('Reset Page'))
assert(resetPage.points.RIGHT[2] == apply and apply.points.RIGHT[2] == close)
assert(window.width + close.points.BOTTOMRIGHT[4] - close.width - 8 - apply.width - 8 - resetPage.width >= 0,
    'all three lower footer buttons must fit inside a small window')
local resetDefaults = assert(buttonStartingWith('Reset to Defaults'))
assert(resetDefaults.points.BOTTOMLEFT[5] == close.points.BOTTOMRIGHT[5],
    'footer actions must share the reserved footer row')
UIParent:SetSize(1024, 720)
window.scripts.OnEvent(window, 'DISPLAY_SIZE_CHANGED')
assert(window.width * 1.5 < 1024 and window.height * 1.5 < 720,
    'display changes must re-fit Settings without changing the selected scale')
UIParent:SetSize(1920, 1080)
window:SetScale(1)
local nestedParent = CreateFrame('Frame', nil, window.contentCanvas)
nestedParent:SetSize(80, 40)
nestedParent:SetPoint('TOPLEFT', 248, -180)
local nested = CreateFrame('Frame', nil, nestedParent)
nested.GetBottom = function() return -1100 end
nested.GetRight = function() return 1500 end
local nestedLabel = nested:CreateFontString()
nestedLabel.GetBottom = function() return -1250 end
nestedLabel.GetRight = function() return 1800 end
window:SetSize(900, 700)
assert(window.contentScroll.scrollChild.height >= 1178
    and window.contentScroll.scrollChild.width >= 1572,
    'content measurement must include visible nested controls and regions past parent bounds')
local nestedScroll = CreateFrame('ScrollFrame', nil, nestedParent)
nestedScroll:SetSize(80, 40)
local nestedScrollChild = CreateFrame('Frame', nil, nestedScroll)
nestedScrollChild.GetBottom = function() return -3000 end
nestedScrollChild.GetRight = function() return 3000 end
nestedScroll:SetScrollChild(nestedScrollChild)
local nestedChrome = CreateFrame('Frame', nil, nestedScroll)
nestedChrome.GetBottom = function() return -1400 end
nestedChrome.GetRight = function() return 1900 end
window:SetSize(900, 701)
assert(window.contentScroll.scrollChild.height >= 1328
    and window.contentScroll.scrollChild.width >= 1672
    and window.contentScroll.scrollChild.height < 2000
    and window.contentScroll.scrollChild.width < 2000,
    'nested scroll chrome must count without inflating bounds from its scrolling content')
nestedParent:Hide()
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
assert(ns.OpenSettingsPage('Appearance', 'Themes'))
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
ns.ActionBars = nil
local pendingModule, runtimeModule = false, false
local module = {name = 'Bags', description = 'Bags module', implemented = true}
local availableModules = {Bags = module}
for index = 2, 7 do
    availableModules['Module' .. index] = {name = 'Module ' .. index,
        description = 'Pagination fixture', implemented = true}
end
ns.ModuleManager = {
    Initialize = function() end,
    GetModules = function() return availableModules end,
    GetModule = function(_, id) return availableModules[id] end,
    IsEnabled = function(_, id) return id == 'Bags' and runtimeModule end,
    GetPendingEnabled = function(_, id) return id == 'Bags' and pendingModule end,
    SetPendingEnabled = function(_, id, value) assert(id == 'Bags'); pendingModule = value end,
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
local function hasVisibleText(text)
    for _, widget in ipairs(widgets) do
        if widget:IsShown() and widget.text == text then return true end
    end
end
local scroll = window.contentScroll
local wheelHandler = scroll.scripts.OnMouseWheel
local originalTime, now = GetTime, 1
GetTime = function() return now end
window:SetSize(900, 600)
scroll:SetVerticalScroll(0)
wheelHandler(scroll, -1)
assert(window.modulePage == 1 and scroll:GetVerticalScroll() > 0,
    'Settings must scroll overflowing content before changing pages')
scroll:SetVerticalScroll(scroll.scrollChild.height - scroll:GetHeight())
wheelHandler(scroll, -1)
assert(window.modulePage == 2 and hasVisibleText('Page 2 of 2')
    and buttonStartingWith('Next')._disabled and pendingModule and not runtimeModule,
    'wheel pagination must update the indicator and retain staged module preferences')
wheelHandler(scroll, -1)
assert(window.modulePage == 2, 'the last page must clamp wheel navigation')
buttonStartingWith('Previous').scripts.OnClick(buttonStartingWith('Previous'))
assert(window.modulePage == 1 and hasVisibleText('Page 1 of 2') and pendingModule)
buttonStartingWith('Next').scripts.OnClick(buttonStartingWith('Next'))
now = 1.2
scroll:SetVerticalScroll(0)
wheelHandler(scroll, 1)
assert(window.modulePage == 1 and pendingModule and scroll.scripts.OnMouseWheel == wheelHandler,
    'wheel up and button navigation must share page state without duplicate handlers')
wheelHandler(scroll, 1)
assert(window.modulePage == 1, 'the first page must clamp wheel navigation')
GetTime = originalTime
window:SetSize(900, 700)
apply.scripts.OnClick(apply)
assert(runtimeModule)
resetPage.scripts.OnClick(resetPage)
assert(not pendingModule and runtimeModule,
    'Reset Page must stage module defaults without bypassing Apply')
apply.scripts.OnClick(apply)
assert(not runtimeModule)
ns.ModuleManager = nil
assert(loadfile('UI/CategorySettings.lua'))('ArmoryPrototype', ns)
local categoryEditable = true
local categoryState = {priority = 0, sort = 'default', pinned = false,
    hidden = false, collapsed = false, view = 'flat', group = 'None', rule = 'name:kept rule'}
local pendingGroup
ns.ArmoryCategorySelected = 'Test Category'
ns.InventoryCategories = {
    CreateCategory = function() return false end,
    ActiveEditableProfile = function()
        if categoryEditable then return 'Layout A' end
        return nil, 'Protected profiles are read-only.'
    end,
    CategoryExists = function() return true end,
    IsCustom = function() return true end,
    IsBuiltin = function() return false end,
    GetAllNames = function() return {'Test Category'} end,
    PreviewCategory = function() return 0, {} end,
    GetAssignments = function() return {101, 102} end,
    GetRule = function() return categoryState.rule end,
    ValidateRule = function(_, rule)
        if rule == 'bad' then return false, 'Invalid rule.' end
        return true
    end,
    PreviewRule = function() return 2, {'First', 'Second'} end,
    SetRule = function(_, _, rule) categoryState.rule = rule; return true end,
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
    DiscardPreview = function() pendingGroup = nil end,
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
local oldInventoryWindow, oldBankWindow = ns.InventoryWindow, ns.BankWindow
local inventoryRefreshes, bankRefreshes = 0, 0
ns.InventoryWindow = {Refresh = function() inventoryRefreshes = inventoryRefreshes + 1 end}
ns.BankWindow = {Refresh = function() bankRefreshes = bankRefreshes + 1 end}
group.scripts.OnClick(group)
menuCallbacks[2]()
assert(pendingGroup == 'Expansion' and categoryState.group == 'None',
    'category dropdown conversion must preserve Group By preview semantics')
assert(inventoryRefreshes == 1 and bankRefreshes == 1,
    'changing Group By must refresh open inventory and bank views')
local cancelGroup = assert(buttonStartingWith('Cancel Group By Preview'))
cancelGroup.scripts.OnClick(cancelGroup)
assert(not pendingGroup and categoryState.group == 'None'
    and inventoryRefreshes == 2 and bankRefreshes == 2,
    'canceling Group By must refresh the saved grouping')
group = assert(buttonStartingWith('Group By:'))
group.scripts.OnClick(group)
menuCallbacks[2]()
local applyGroup = assert(buttonStartingWith('Apply Group By'))
applyGroup.scripts.OnClick(applyGroup)
assert(categoryState.group == 'Expansion')
local dialogs = {}
window.categoryDialog = {Open = function(_, options) dialogs[#dialogs+1] = options end}
buttonStartingWith('Edit Search Rule').scripts.OnClick(buttonStartingWith('Edit Search Rule'))
assert(dialogs[1].okLabel == 'Preview')
local ok, message = dialogs[1].onOK('bad')
assert(ok == false and message == 'Invalid rule.' and categoryState.rule == 'name:kept rule')
assert(dialogs[1].onOK('search: name:ore AND quality>=rare') == 'keep-open')
assert(dialogs[2].message:find('2 stack(s)', 1, true) and categoryState.rule == 'name:kept rule',
    'rule preview must not save before confirmation')
activeProfile = 'Layout B'
assert(dialogs[2].onOK() == false and categoryState.rule == 'name:kept rule',
    'a profile switch must prevent saving a stale preview')
activeProfile = 'Layout A'
dialogs[2].onOK()
assert(categoryState.rule == 'search: name:ore AND quality>=rare', 'confirmed rules must save')
categoryState.rule = 'name:kept rule'
window.categoryDialog = nil
local view = assert(buttonStartingWith('View:'))
view.scripts.OnClick(view)
menuCallbacks[2]()
assert(categoryState.view == 'hierarchical')
local refreshesBeforeReset = inventoryRefreshes
resetPage.scripts.OnClick(resetPage)
assert(categoryState.priority == 0 and categoryState.sort == 'default'
    and not categoryState.pinned and not categoryState.hidden
    and not categoryState.collapsed and categoryState.view == 'flat')
assert(pendingGroup == 'None' and categoryState.group == 'Expansion')
assert(inventoryRefreshes == refreshesBeforeReset + 1,
    'resetting category grouping must refresh the inventory preview')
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
    'converted category preferences must preserve read-only safeguards')
assert(not buttonStartingWith('Collapsed')._disabled,
    'session-only category collapse must remain available')
resetPage.scripts.OnClick(resetPage)
assert(categoryState.pinned, 'Reset Page must not change read-only category preferences')
categoryEditable = true
assert(ns.OpenSettingsPage('Bags', 'Categories'))
assert(not buttonStartingWith('Pinned')._disabled)
ns.InventoryWindow, ns.BankWindow = oldInventoryWindow, oldBankWindow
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

local historical = {protected = {['id:123'] = true}, reservations = {['123'] = 3}, retained = true}
ArmoryPrototypeDB.triage = historical
ArmoryPrototypeDB.enhancedQoL = {repairMode = 'off', retained = true}
assert(loadfile('Core/EnhancedQoL.lua'))('ArmoryPrototype', ns)
ns.ProfileManager = initialProfileManager
assert(ns.OpenSettingsPage('Enhanced QoL', 'Inventory'))
local sellJunk = assert(buttonStartingWith('Auto Sell Junk'))
assert(sellJunk.controlKind == 'toggle' and not sellJunk.checked
    and ArmoryPrototypeDB.enhancedQoL.sellGrey == false, 'missing selling preference must render OFF')
sellJunk.scripts.OnClick(sellJunk)
apply.scripts.OnClick(apply)
assert(ArmoryPrototypeDB.enhancedQoL.sellGrey == true and buttonStartingWith('Auto Sell Junk').checked,
    'the existing toggle and Apply must preserve the actual sellGrey preference')
initialProfileManager:ApplyProfile('Layout B')
assert(ArmoryPrototypeDB.enhancedQoL.sellGrey == true and buttonStartingWith('Auto Sell Junk').checked,
    'profile switching must retain account-wide selling ownership')
ns.EnhancedQoL:SetSellGrey(false)
initialProfileManager:ApplyProfile('Layout A')
assert(not buttonStartingWith('Auto Sell Junk').checked,
    'profile switching must refresh controls from the effective preference')
buttonStartingWith('Auto Sell Junk').scripts.OnClick(buttonStartingWith('Auto Sell Junk'))
assert(loadfile('Core/EnhancedQoL.lua'))('ArmoryPrototype', ns)
assert(ns.EnhancedQoL:GetMerchantPreferences().sellGrey == true,
    'module reload must retain the explicit saved choice')
assert(ArmoryPrototypeDB.triage == historical and historical.protected['id:123']
    and historical.reservations['123'] == 3 and ArmoryPrototypeDB.enhancedQoL.retained,
    'Settings integration must preserve historical and unknown fields')
sellJunk = assert(buttonStartingWith('Auto Sell Junk'))
local repairControl = assert(buttonStartingWith('Auto Repair'))
local capacityControl = assert(buttonStartingWith('Inventory Capacity'))
assert(repairControl.points.TOPLEFT[5] - repairControl.height - sellJunk.points.TOPLEFT[5] >= 7
    and sellJunk.points.TOPLEFT[4] - capacityControl.points.TOPLEFT[4] - capacityControl.width >= 16,
    'the restored toggle must have clear vertical and horizontal gaps from adjacent controls')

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

ns.CastBars = {GetSettings = function() error('secondary customization should not render') end}
for _, subpage in ipairs({'Target', 'Focus'}) do
    assert(ns.OpenSettingsPage('Cast Bars', subpage))
    local found = false
    for _, widget in ipairs(widgets) do
        if widget.text == 'Target and focus use Blizzard cast bars. Armory appearance customization is unavailable.'
            and widget:IsShown() then found = true end
    end
    assert(found, 'secondary native appearance limitation was not shown')
end
ns.CastBars=nil

local utilityProfile,utilityShared='Default',false
local utilityConfig={auto=true,items=true,mounts=true,toys=true,classificationOverrides={}}
local utilityEntry={kind='item',id=42,placement='auto',favorite=false,excluded=false}
local utilitySecond={kind='item',id=43,placement='auto',favorite=false,excluded=false}
local utilityCalls={}
local utilityCategory={id='healing',name='Healing',settings={assigned={},excluded={}}}
local mountCategory={id='mounts',name='Mounts',settings={assigned={},excluded={}}}
local customCategory={id='custom:1',name='Travel',settings={assigned={},excluded={}}}
local utilityCategories={utilityCategory,mountCategory,customCategory}
local mountEntry={kind='mount',id=301,available=true,usable=true}
ns.ProfileManager={
    GetActiveProfileName=function() return utilityProfile end,
    IsSharedProfile=function() return utilityShared end,
    GetProfileUsage=function() return {{},{}} end,
    Initialize=function() end,
    GetCharacterData=function() return {profile=utilityProfile,specProfiles={}} end,
    GetProfile=function() return {} end,
    GetProfiles=function() return {Default={},Editable={},Other={}} end,
}
ns.UtilityBar={
    GetConfig=function() return utilityConfig end,
    GetEntries=function()
        return utilitySecond.favorite and {utilitySecond,utilityEntry} or {utilityEntry,utilitySecond}
    end,
    SetOption=function(_,name,value) utilityConfig[name]=value;return true end,
    GetCategories=function() return utilityCategories end,
    GetCategoryEntries=function(_,id)
        if id=='mounts' then return {mountEntry} end
        if id=='healing' then return {{kind='item',id=42,available=true,usable=true},{kind='item',id=43,available=true,usable=true}} end
        return {}
    end,
    GetCategoryChoices=function(self,id,includeExcluded)
        local choices=self:GetCategoryEntries(id)
        local category=id=='healing' and utilityCategory or mountCategory
        local result={}
        for _,entry in ipairs(choices) do
            if includeExcluded or not category.settings.excluded[entry.kind..':'..entry.id] then result[#result+1]=entry end
        end
        return result
    end,
    GetCategoryState=function(self,id)
        local choices=self:GetCategoryChoices(id)
        local category=id=='healing' and utilityCategory or mountCategory
        local icon=choices[1]
        for _,entry in ipairs(choices) do
            if entry.kind..':'..entry.id==category.settings.preferredIcon then icon=entry end
        end
        return {entries=choices,icon=icon,discoveredCount=#choices,eligibleCount=#choices,usableCount=#choices}
    end,
    GetCategoryIcon=function() return 123 end,
    GetEntryName=function(_,entry) return entry.kind=='mount' and 'Localized Mount' or 'Localized Item '..entry.id end,
    SetCategoryOption=function(_,id,option,value)
        for _,category in ipairs(utilityCategories) do
            if category.id==id then category.settings[option]=value;return true end
        end
        return false
    end,
    SetClassificationOverride=function(_,id,kind,itemID)
        utilityConfig.classificationOverrides[kind..':'..itemID]=id or false
        utilityCalls.override=id or 'auto';return true
    end,
    SetCategoryExclusion=function(_,id,kind,itemID,value)
        local category=id=='healing' and utilityCategory or mountCategory
        category.settings.excluded[kind..':'..itemID]=value or nil;return true
    end,
    SetCategoryEntry=function() return true end,
    SetPlacement=function(_,kind,id,value)
        assert(kind=='item');utilityCalls.placement=value;utilityCalls.id=id;return true
    end,
    Favorite=function(_,kind,id,value)
        assert(kind=='item');local entry=id==42 and utilityEntry or utilitySecond
        entry.favorite=value;return true
    end,
}
local function chooseUtility(prefix, label)
    local control=assert(buttonStartingWith(prefix))
    assert(control.controlKind=='dropdown',prefix..' must use the shared dropdown')
    control.scripts.OnClick(control)
    for i,choice in ipairs(menuChoices) do
        if choice:gsub('^%* ',''):gsub('|T.-|t%s*','')==label then menuCallbacks[i]();return end
    end
    error('Missing dropdown option: '..label)
end
assert(ns.OpenSettingsPage('Utility Bar','General'))
buttonStartingWith('Automatic discovery').scripts.OnClick()
assert(utilityConfig.auto,'the Default profile must reject Utility Bar changes')
assert(ns.OpenSettingsPage('Utility Bar','Categories'))
buttonStartingWith('Use only in this category').scripts.OnClick()
assert(not utilityCalls.override,'the Default profile must reject classification changes')
utilityProfile='Editable'
assert(ns.OpenSettingsPage('Utility Bar','Entries'))
assert(buttonStartingWith('Assign to category'),'category assignment must be available without moving an entry')
assert(ns.OpenSettingsPage('Utility Bar','General'))
buttonStartingWith('Automatic discovery').scripts.OnClick()
assert(not utilityConfig.auto,'editable profile must accept Utility Bar changes')
assert(ns.OpenSettingsPage('Utility Bar','Categories'))
buttonStartingWith('Category enabled').scripts.OnClick()
assert(utilityCategory.settings.enabled==false,'category toggle must reach the Utility Bar')
chooseUtility('Preferred action','Localized Item 42')
assert(utilityCategory.settings.preferred=='item:42','preferred action control must reach the Utility Bar')
chooseUtility('Preferred icon','Localized Item 43')
assert(utilityCategory.settings.preferredIcon=='item:43' and utilityCategory.settings.preferred=='item:42',
    'icon and action preferences must be independent')
utilityCategory.settings.automatic=false
assert(ns.OpenSettingsPage('Utility Bar','Categories'))
chooseUtility('Preferred action','Automatic')
assert(utilityCategory.settings.preferred==nil and utilityCategory.settings.automatic==true,
    'Automatic action must restore automatic selection')
buttonStartingWith('Use only in this category').scripts.OnClick()
assert(utilityCalls.override=='healing','category override must reach the Utility Bar')
buttonStartingWith('Use only in this category').scripts.OnClick()
assert(utilityCalls.override=='auto','automatic membership must be restorable in Settings')
buttonStartingWith('Exclude entry').scripts.OnClick()
assert(utilityCategory.settings.excluded['item:42'])
buttonStartingWith('Exclude entry').scripts.OnClick()
assert(not utilityCategory.settings.excluded['item:42'],'category exclusion must be reversible')
assert(not buttonStartingWith('Quick Use'),'the obsolete reversed-click setting must not be shown')
buttonStartingWith('Strongest first').scripts.OnClick()
assert(utilityCategory.settings.strongestFirst==false)
chooseUtility('Category','Mounts')
buttonStartingWith('Keep last used mount').scripts.OnClick()
assert(mountCategory.settings.keepLastUsed==true,'last-used mount setting must reach the Utility Bar')
local mountChoices=assert(buttonStartingWith('Entry')).choices
assert(#mountChoices==1 and mountChoices[1][2]:find('Localized Mount',1,true),
    'category entries must not show unrelated items')
assert(ns.OpenSettingsPage('Utility Bar','Popups'))
assert(buttonStartingWith('Category').value=='mounts','category selection must persist across pages')
chooseUtility('Direction','Right')
assert(mountCategory.settings.direction=='RIGHT','popup direction control must reach the Utility Bar')
buttonStartingWith('Automatic priority').scripts.OnClick()
assert(mountCategory.settings.automatic==false,'manual priority must be selectable in Settings')
local layoutCategories={
 {id='healing',name='Healing',settings={}},
 {id='hidden',name='Hidden',settings={enabled=false}},
 {id='mana',name='Mana',settings={}},
 {id='food',name='Food',settings={}},
}
ns.UtilityBar.GetCategories=function() return layoutCategories end
ns.UtilityBar.MoveCategoryBefore=function(_,id,before)
 utilityCalls.move={id,before}
 return true
end
methods.StartMoving=function(self) self.moving=true end
GetCursorPosition=function() return 350,0 end
assert(ns.OpenSettingsPage('Utility Bar','Layout'))
local layoutCard
for _,widget in ipairs(widgets) do
 if widget.utilityCategoryID=='healing' and widget:IsShown() then layoutCard=widget end
 assert(not (widget.utilityCategoryID=='hidden' and widget:IsShown()),'disabled categories must not appear')
end
assert(layoutCard and layoutCard.scripts.OnDragStart and layoutCard.scripts.OnDragStop)
layoutCard.scripts.OnDragStart(layoutCard)
layoutCard.scripts.OnUpdate(layoutCard,0)
local insertion
for _,widget in ipairs(widgets) do
 if widget.color and widget.color[1]==1 and widget.color[2]==.8 and widget:IsShown() then insertion=widget end
end
assert(insertion,'dragging must display an insertion marker')
utilityShared=true
layoutCard.scripts.OnDragStop(layoutCard)
assert(utilityCalls.move[1]=='healing' and utilityCalls.move[2]==nil,
    'a shared-profile drop must persist without confirmation')
assert(not window.sharedProfileDialog and not buttonStartingWith('Assign to Character'))
for _,widget in ipairs(widgets) do
 if widget.utilityCategoryID=='healing' and widget:IsShown() then layoutCard=widget end
end
layoutCard.scripts.OnDragStart(layoutCard)
layoutCard.scripts.OnUpdate(layoutCard,0)
layoutCard.scripts.OnDragStop(layoutCard)
assert(ns.OpenSettingsPage('Utility Bar','General'))
assert(ns.OpenSettingsPage('General','Profiles'))
assert(buttonStartingWith('Assign to Character'))
assert(not layoutCard:IsShown(),'switching pages must hide the old layout preview')
assert(ns.OpenSettingsPage('Utility Bar','Layout'))
assert(not buttonStartingWith('Assign to Character'),'profile controls must not remain on the layout page')
for _,widget in ipairs(widgets) do
 if widget.utilityCategoryID=='healing' and widget:IsShown() then layoutCard=widget end
end
layoutCard.scripts.OnDragStart(layoutCard)
layoutCard.scripts.OnUpdate(layoutCard,0)
utilityProfile='Changed'
utilityCalls.move=nil
layoutCard.scripts.OnDragStop(layoutCard)
assert(not utilityCalls.move,'profile switches must cancel the drag')
utilityProfile='Editable'
utilityShared=false
assert(ns.OpenSettingsPage('Utility Bar','General'))
assert(not layoutCard:IsShown(),'navigation must hide the preview')
ns.OpenSettings();assert(not window:IsShown())
ns.OpenSettings();assert(window:IsShown())
assert(not layoutCard:IsShown(),'reopening must not restore stale preview controls')
for _=1,3 do
 assert(ns.OpenSettingsPage('General','Profiles'))
 assert(ns.OpenSettingsPage('Utility Bar','Layout'))
 assert(not buttonStartingWith('Assign to Character'),'repeated navigation leaked profile controls')
end
layoutCategories[#layoutCategories+1]={id='extra1',name='Extra One',settings={}}
layoutCategories[#layoutCategories+1]={id='extra2',name='Extra Two',settings={}}
layoutCategories[#layoutCategories+1]={id='extra3',name='Extra Three',settings={}}
assert(ns.OpenSettingsPage('Utility Bar','Layout'))
for _,widget in ipairs(widgets) do
 if widget.utilityCategoryID=='healing' and widget:IsShown() then layoutCard=widget end
end
local viewport=layoutCard.parent.parent
assert(viewport.width==490 and viewport.scrollChild.width>viewport.width and layoutCard.width<=viewport.width)
buttonStartingWith('Scroll right').scripts.OnClick()
assert(viewport:GetHorizontalScroll()>0,'layout preview must scroll horizontally')
buttonStartingWith('Scroll left').scripts.OnClick()
assert(viewport:GetHorizontalScroll()==0,'layout preview must scroll back')
ns.UtilityBar.GetCategories=function() return utilityCategories end
assert(ns.OpenSettingsPage('Utility Bar','Categories'))
chooseUtility('Category','Travel')
assert(buttonStartingWith('Category').value=='custom:1','custom categories must be selectable')
utilityProfile='Other'
utilityCategories={mountCategory}
assert(ns.OpenSettingsPage('Utility Bar','Categories'))
assert(buttonStartingWith('Category').value=='mounts','missing categories must not leak across profiles')
utilityProfile='Editable'
utilityCategories={utilityCategory,mountCategory,customCategory}
assert(ns.OpenSettingsPage('Utility Bar','Entries'))
chooseUtility('Entry','Localized Item 43')
buttonStartingWith('Favorite').scripts.OnClick()
assert(utilitySecond.favorite,'entry favorite control must reach the Utility Bar')
buttonStartingWith('Favorite').scripts.OnClick()
assert(not utilitySecond.favorite,'selection must follow the entry when favorites change its order')
print('Settings theme tests passed.')
