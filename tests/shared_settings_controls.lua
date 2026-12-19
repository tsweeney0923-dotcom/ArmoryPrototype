local ui = assert(loadfile('tests/helpers/ui_mock.lua'))()()
local saved = {theme = 'modernarmory'}
local ns = {
    GetSetting = function(key) return saved[key] end,
    SetSetting = function(key, value) saved[key] = value; return true end,
    ApplyTheme = function() end,
    ApplyBorder = function() end,
}
assert(loadfile('Core/ThemeManager.lua'))('ArmoryPrototype', ns)
assert(loadfile('Core/UI/SettingsControls.lua'))('ArmoryPrototype', ns)
local factory = ns.SettingsControls.CreateFactory(UIParent)
local selected, calls = true, 0
local toggle
local function click()
    selected = not selected
    calls = calls + 1
    toggle:SetSelected(selected)
end
toggle = factory.CreateToggle('Preference', selected, 10, -10, 220, click)
assert(toggle.checked and toggle.controlKind == 'toggle')
toggle:Click()
assert(not selected and calls == 1 and not toggle.checked)
toggle:SetDisabledState(true)
toggle:Click()
assert(calls == 1 and toggle._disabled)
factory.Reset()
local reused = factory.CreateToggle('Preference', selected, 10, -10, 220, click)
assert(reused == toggle and not reused._disabled, 'refresh must reuse and unlock the control')
ns.SettingsControls.RefreshControl(toggle, true)
assert(toggle.checked and calls == 1, 'refresh must not write preferences')
local colors = toggle.label.textColor
assert(ArmoryThemeAPI:RegisterTheme('TestTheme', {
    apiVersion = 1, id = 'test.shared', name = 'Shared test',
    palette = {text = {.2, .4, .6}},
}))
assert(ns.ThemeManager:SetTheme('test.shared'))
ns.SettingsControls.RefreshTheme()
assert(toggle.label.textColor[1] ~= colors[1], 'shared controls must restyle after theme switching')
local action = factory.CreateAction('Apply', 10, -50, 100, function() calls = calls + 1 end)
assert(action.controlKind == 'action')
local menu = factory.CreateDropdown('Mode', 'one', {{'one', 'One'}, {'two', 'Two'}},
    10, -90, 260, function(value) selected = value end)
assert(menu.controlKind == 'dropdown' and menu.value == 'one')
local segments = factory.CreateSegmentedControl('Detail', 'compact',
    {{'compact', 'Compact'}, {'expanded', 'Expanded'}}, 10, -130, 330,
    function(value) selected = value end)
segments.options[2]:Click()
assert(selected == 'expanded' and segments.options[1]._selected)
local value = 4
local slider = factory.CreateSlider('Spacing', value, 0, 20, 1, 10, -170, 260,
    function(current) value = current end)
slider.slider:SetValue(7)
assert(value == 4)
slider.slider.scripts.OnMouseUp(slider.slider)
assert(value == 7, 'numeric preferences must commit only on release')
print('Shared Settings controls tests passed.')
