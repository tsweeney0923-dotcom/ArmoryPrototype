local ui = assert(loadfile('tests/helpers/ui_mock.lua'))()()
local enabled, clock, collections, reloads = true, 10, 0, 0
local cpuEnabled = false
ArmoryPrototypeDB = {settings = {theme = 'modernarmory', autoGCEnabled = false, legacy = 'kept'}}
InCombatLockdown = function() return false end
GetTime = function() return clock end
date = function() return '12:00:00' end
GetCVarBool = function() return cpuEnabled end
SetCVar = function(name, value)
    assert(name == 'scriptProfile')
    cpuEnabled = value == '1'
end
ReloadUI = function() reloads = reloads + 1 end
UpdateAddOnMemoryUsage = function() end
GetAddOnMemoryUsage = function(name) assert(name == 'ArmoryPrototype'); return 2048 end
UpdateAddOnCPUUsage = function() end
GetAddOnCPUUsage = function() return 750 end
GetFramerate = function() return 60 end
local originalGC = collectgarbage
collectgarbage = function(kind) assert(kind == 'collect'); collections = collections + 1 end
local ns = {
    ModuleManager = {IsEnabled = function() return enabled end},
    GetSetting = function(key) return ArmoryPrototypeDB.settings[key] end,
    ApplyTheme = function() end, ApplyBorder = function() end, EnableWindowFocus = function() end,
    lastRefreshMs = 1.25, maxRefreshMs = 2, refreshCount = 12,
}
assert(loadfile('Core/ThemeManager.lua'))('ArmoryPrototype', ns)
assert(loadfile('Core/UI/SettingsControls.lua'))('ArmoryPrototype', ns)
assert(loadfile('UI/PanelTemplate.lua'))('ArmoryPrototype', ns)
assert(loadfile('UI/Performance.lua'))('ArmoryPrototype', ns)
ns.BuildPerfMonitor()
local panel = ns.perfPanel
panel:Show()
assert(panel.autoGCToggle.controlKind == 'toggle' and not panel.autoGCToggle.checked)
panel.autoGCToggle:Click()
assert(ArmoryPrototypeDB.settings.autoGCEnabled and panel.autoGCToggle.checked)
ui.fire(panel, 'OnUpdate', 1)
assert(collections == 1)
clock = 11
ui.fire(panel, 'OnUpdate', 1)
assert(collections == 1 and panel.resourceText.text:find('Cooldown', 1, true))
clock = 70
ui.fire(panel, 'OnUpdate', 1)
assert(collections == 2, 'the existing 60-second GC cooldown must remain unchanged')
assert(panel.cpuButton.controlKind == 'action' and panel.gcButton.controlKind == 'action')
panel.gcButton:Click()
assert(collections == 3, 'Run GC remains an action')
panel.cpuButton:Click()
assert(cpuEnabled and reloads == 1, 'CPU profiling remains an explicit reload action')
ui.fire(panel, 'OnUpdate', 1)
assert(panel.cpuButton.label.text == 'Disable CPU (Reload)')
assert(panel.resourceText.text:find('Cumulative CPU time', 1, true)
    and panel.resourceText.text:find('Refresh sampling count: 12', 1, true))
assert(panel.cpuButton:GetParent() == panel and panel.gcButton:GetParent() == panel)
local memoryAPI, cpuAPI = GetAddOnMemoryUsage, GetAddOnCPUUsage
local secretValue = {}
issecretvalue = function(value) return value == secretValue end
clock = 200
for _, case in ipairs({
    {name = 'zero', value = 0, text = '0.0 KB', cpu = '0.00 ms total'},
    {name = 'valid', value = 17, text = '17.0 KB', cpu = '17.00 ms total'},
    {name = 'nil'}, {name = 'string', value = 'bad'}, {name = 'table', value = {}},
    {name = 'secret', value = secretValue}, {name = 'NaN', value = 0 / 0},
    {name = 'infinite', value = math.huge}, {name = 'negative', value = -1},
}) do
    GetAddOnMemoryUsage = function() return case.value end
    GetAddOnCPUUsage = function() return case.value end
    ui.fire(panel, 'OnUpdate', 1)
    assert(panel.resourceText.text:find('Addon memory: |cff66ccff' .. (case.text or 'N/A'), 1, true),
        'memory must safely display ' .. case.name)
    assert(panel.resourceText.text:find(case.cpu or 'Cumulative CPU time: N/A', 1, true),
        'CPU must safely display ' .. case.name)
    assert(collections == 3, 'invalid/low measurements must not authorize GC')
end
GetAddOnMemoryUsage, GetAddOnCPUUsage = nil, nil
ns.lastRefreshMs, ns.maxRefreshMs, ns.refreshCount = nil, 'invalid', secretValue
GetFramerate = function() return secretValue end
ui.fire(panel, 'OnUpdate', 1)
assert(panel.resourceText.text:find('Refresh/update: N/A', 1, true)
    and panel.resourceText.text:find('Refresh sampling count: N/A', 1, true)
    and panel.resourceText.text:find('Client: N/A FPS', 1, true) and collections == 3)
GetAddOnMemoryUsage, GetAddOnCPUUsage = memoryAPI, cpuAPI
UIParent:SetSize(800, 600)
panel:SetScale(1.5)
assert(panel:GetWidth() * panel:GetScale() < UIParent:GetWidth()
    and panel:GetHeight() * panel:GetScale() < UIParent:GetHeight())
enabled = false
panel:Show()
assert(not panel:IsShown() and ArmoryPrototypeDB.settings.autoGCEnabled)
clock = 260
ui.fire(panel, 'OnUpdate', 1)
assert(collections == 3 and ArmoryPrototypeDB.settings.legacy == 'kept')
collectgarbage = originalGC
print('Resource Monitor tests passed.')
