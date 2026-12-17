local addonName = ...
local api = _G.ArmoryThemeAPI

if type(api) ~= 'table' or api.API_VERSION ~= 1
    or type(api.RegisterTheme) ~= 'function' then
    print('Armory Theme Example: ArmoryThemeAPI v1 is unavailable.')
    return
end

local registered, result = api:RegisterTheme(addonName, {
    apiVersion = 1,
    id = 'example.armory-theme-example.slate',
    name = 'Example Slate',
    palette = {
        background = {0.035, 0.045, 0.060, 0.98},
        header = {0.055, 0.070, 0.090, 0.98},
        accent = {0.35, 0.68, 0.88},
        accentText = {0.82, 0.93, 1.00},
        text = {0.91, 0.93, 0.96},
        muted = {0.68, 0.73, 0.80},
    },
})

if not registered then
    print(('Armory Theme Example: registration failed: %s'):format(tostring(result)))
end
