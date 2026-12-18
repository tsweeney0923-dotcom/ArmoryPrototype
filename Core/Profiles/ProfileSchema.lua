-- Pure profile schema and compatibility helpers.
local _, ns = ...

ns.ProfileSchema = ns.ProfileSchema or {}
local Schema = ns.ProfileSchema

local function deepCopy(value, seen)
    if type(value) ~= 'table' then return value end
    seen = seen or {}
    if seen[value] then return seen[value] end
    local copy = {}
    seen[value] = copy
    for key, item in pairs(value) do
        copy[deepCopy(key, seen)] = deepCopy(item, seen)
    end
    return copy
end

function Schema:DeepCopy(value)
    return deepCopy(value)
end

function Schema:ValidName(name)
    if type(name) ~= 'string' then return nil end
    name = name:match('^%s*(.-)%s*$')
    if name == '' or #name > 64 or name:find('[%c]') then return nil end
    return name
end

function Schema:Sanitize(configuration)
    local result = deepCopy(type(configuration) == 'table' and configuration or {})
    result.enhancedQoLPlus = nil
    result.inventoryCache = nil
    result.bankCache = nil
    if type(result.whispers) == 'table' then result.whispers.history = nil end
    if type(result.settings) == 'table' then
        for key in pairs(result.settings) do
            if key == 'settingsPage' or key == 'settingsX' or key == 'settingsY'
                or key == 'developerMode' or key == 'autoGCEnabled'
                or key:match('^qol') then
                result.settings[key] = nil
            end
        end
        result.settings.enhancedQoLPlus = nil
    end
    return result
end
