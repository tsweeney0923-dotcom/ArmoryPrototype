-- ============================================================================
-- ARMORY PROTOTYPE: DEBUG LOG
--
-- Records addon activity for troubleshooting and performance analysis.
-- Logging is disabled by default.
--
-- Supported levels:
-- INFO, WARNING, ERROR, PERFORMANCE
--
-- Session-only storage with a maximum of 200 entries.
-- Does not replace Blizzard's error handler.
-- ============================================================================

local addonName, ns = ...

-- Module Manager lifecycle gate. Individual diagnostic preferences remain saved.
local function DeveloperToolsEnabled()
  return not ns.ModuleManager or ns.ModuleManager:IsEnabled('DeveloperTools')
end



ns.DebugLog = {}

local log = ns.DebugLog

-- ============================================================
-- LOG STORAGE
-- ============================================================

log.entries = {}
log.maxEntries = 200

log.levels = {
    INFO = true,
    WARNING = true,
    ERROR = true,
    PERFORMANCE = true
}

-- ============================================================
-- CHECK LOGGING STATE
-- ============================================================

function log:IsEnabled()
    if not DeveloperToolsEnabled() then return false end

    local settings = ArmoryPrototypeDB
        and ArmoryPrototypeDB.settings

    return settings
        and settings.debugLoggingEnabled == true
        or false

end

-- ============================================================
-- ENABLE / DISABLE LOGGING
-- ============================================================

function log:SetEnabled(enabled)

    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    ArmoryPrototypeDB.settings =
        ArmoryPrototypeDB.settings or {}

    ArmoryPrototypeDB.settings.debugLoggingEnabled =
        enabled == true

end

-- ============================================================
-- RECORD A LOG ENTRY
-- ============================================================

function log:Write(level, moduleName, message)

    -- Skip logging when disabled.
    if not self:IsEnabled() then
        return
    end

    level = tostring(level or 'INFO'):upper()

    -- Reject unsupported log levels.
    if not self.levels[level] then
        level = 'INFO'
    end

    local entry = {
        timestamp = date('%H:%M:%S'),
        level = level,
        module = tostring(moduleName or 'Unknown'),
        message = tostring(message or '')
    }

    table.insert(self.entries, entry)

    -- Automatically discard the oldest entry when full.
    if #self.entries > self.maxEntries then
        table.remove(self.entries, 1)
    end

end

-- ============================================================
-- CONVENIENCE FUNCTIONS
-- ============================================================

function log:Info(moduleName, message)
    self:Write('INFO', moduleName, message)
end

function log:Warning(moduleName, message)
    self:Write('WARNING', moduleName, message)
end

function log:Error(moduleName, message)
    self:Write('ERROR', moduleName, message)
end

function log:Performance(moduleName, message)
    self:Write('PERFORMANCE', moduleName, message)
end

-- ============================================================
-- RETRIEVE LOG ENTRIES
--
-- Optional level filter:
-- nil = All entries
-- INFO, WARNING, ERROR, PERFORMANCE
-- ============================================================

function log:GetEntries(levelFilter)

    if not levelFilter or levelFilter == 'ALL' then
        return self.entries
    end

    local results = {}

    levelFilter = tostring(levelFilter):upper()

    for _, entry in ipairs(self.entries) do

        if entry.level == levelFilter then
            table.insert(results, entry)
        end

    end

    return results

end

-- ============================================================
-- GET LOG ENTRY COUNT
-- ============================================================

function log:GetCount()
    return #self.entries
end

-- ============================================================
-- CLEAR LOG HISTORY
-- ============================================================

function log:Clear()
    wipe(self.entries)
end
