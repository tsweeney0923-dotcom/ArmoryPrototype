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
assert(window.contentScroll.scrollChild.height >= 1196
    and window.contentScroll.scrollChild.width >= 1594,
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
assert(window.contentScroll.scrollChild.height >= 1346
    and window.contentScroll.scrollChild.width >= 1694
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
resetPage.scripts.OnClick(resetPage)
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
resetPage.scripts.OnClick(resetPage)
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
print('Settings theme tests passed.')
