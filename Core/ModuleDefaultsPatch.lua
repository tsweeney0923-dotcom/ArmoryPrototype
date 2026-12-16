-- Armory Prototype: opt-in migration to default-on implemented modules.
-- Load after ModuleManager and before other modules initialize.
local _, ns = ...
local manager = ns.ModuleManager
if manager and manager.modules then
    for _, module in pairs(manager.modules) do
        module.defaultEnabled = module.implemented == true
    end
end
-- Existing saved module choices are deliberately respected.
-- A full addon settings reset will use the new defaults.
