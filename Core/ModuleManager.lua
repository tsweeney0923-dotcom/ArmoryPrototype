-- ============================================================================
-- ARMORY PROTOTYPE: MODULE MANAGER
--
-- Central registry for existing and future addon modules.
--
-- Stage 1:
--   Register available modules
--   Track enabled/disabled preferences
--   Preserve existing SavedVariables
--   Identify modules that are not yet implemented
--
-- IMPORTANT:
-- This foundation does not enable or disable live functionality yet.
-- Module lifecycle integration will be implemented separately.
-- ============================================================================

local addonName, ns = ...

ns.ModuleManager = {}

local manager = ns.ModuleManager

-- ============================================================================
-- MODULE REGISTRY
-- ============================================================================

manager.modules = {

    CharacterSheet = {
        name = 'Character Sheet',
        description = 'Custom character, equipment, and statistics interface.',
        implemented = true,
        defaultEnabled = true
    },

    DeveloperTools = {
        name = 'Developer Tools',
        description = 'Resource Monitor, Module Profiler, Bug Catcher, and Debug Log.',
        implemented = true,
        defaultEnabled = true
    },

    Minimap = {
        name = 'Minimap Enhancements',
        description = 'Custom minimap styling, shape masks, and button drawer.',
        implemented = true,
        defaultEnabled = true
    },

    Whispers = {
        name = 'Whisper Windows',
        description = 'Tabbed or separate Modern Armory instant-messenger whisper windows.',
        implemented = true,
        defaultEnabled = true
    },

    ActionBars = {
        name = 'Action Bars',
        description = 'Customizable action bars, keybindings, and cooldowns.',
        implemented = false,
        defaultEnabled = true
    },

    UnitFrames = {
        name = 'Unit Frames',
        description = 'Player, target, focus, party, and raid frames.',
        implemented = false,
        defaultEnabled = true
    },

    Bags = {
        name = 'Bags / Inventory',
        description = 'Unified inventory, categories, sorting, and search.',
        implemented = false,
        defaultEnabled = true
    },

    QuestTracker = {
        name = 'Quest Tracker',
        description = 'Custom quest objectives and progress tracking.',
        implemented = false,
        defaultEnabled = true
    },

    WorldMap = {
        name = 'World Map',
        description = 'Themed map interface and navigation enhancements.',
        implemented = false,
        defaultEnabled = true
    },

    Tooltips = {
        name = 'Tooltips',
        description = 'Enhanced item, spell, and player tooltips.',
        implemented = false,
        defaultEnabled = true
    },

    GearEvaluation = {
        name = 'Gear Evaluation',
        description = 'Pawn weight import, equipment scoring, and comparisons.',
        implemented = false,
        defaultEnabled = true
    }

}

-- ============================================================================
-- INITIALIZE SAVED MODULE PREFERENCES
--
-- Only populate missing values.
-- Never overwrite a player's existing true/false choices.
-- ============================================================================

function manager:Initialize()

    ArmoryPrototypeDB = ArmoryPrototypeDB or {}

    ArmoryPrototypeDB.modules =
        ArmoryPrototypeDB.modules or {}

    for moduleID, module in pairs(self.modules) do

        if ArmoryPrototypeDB.modules[moduleID] == nil then

            ArmoryPrototypeDB.modules[moduleID] =
                module.defaultEnabled

        end

    end

end

-- ============================================================================
-- CHECK WHETHER A MODULE IS ENABLED
-- ============================================================================

function manager:IsEnabled(moduleID)

    local module = self.modules[moduleID]

    if not module then
        return false
    end

    -- Future modules cannot run until implemented.
    if not module.implemented then
        return false
    end

    local saved = ArmoryPrototypeDB
        and ArmoryPrototypeDB.modules
        and ArmoryPrototypeDB.modules[moduleID]

    if saved == nil then
        return module.defaultEnabled
    end

    return saved == true

end

-- ============================================================================
-- ENABLE / DISABLE A MODULE
--
-- Stage 1 only saves the preference.
-- Does not yet start or stop module functionality.
-- ============================================================================

function manager:SetEnabled(moduleID, enabled)

    local module = self.modules[moduleID]

    if not module or not module.implemented then
        return false
    end

    self:Initialize()

    ArmoryPrototypeDB.modules[moduleID] =
        enabled == true

    return true

end

-- ============================================================================
-- GET MODULE INFORMATION
-- ============================================================================

function manager:GetModule(moduleID)

    return self.modules[moduleID]

end

-- ============================================================================
-- GET ALL REGISTERED MODULES
-- ============================================================================

function manager:GetModules()

    return self.modules

end

-- ============================================================================
-- RESET MODULE PREFERENCES TO DEFAULTS
--
-- Only resets module settings.
-- Does not affect themes, profiles, or Stat Priority.
-- ============================================================================

function manager:ResetDefaults()

    self:Initialize()

    for moduleID, module in pairs(self.modules) do

        ArmoryPrototypeDB.modules[moduleID] =
            module.defaultEnabled

    end

end
