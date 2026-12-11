-- ============================================================================
-- ARMORY PROTOTYPE: MODULE PROFILER
--
-- Tracks execution time for individual addon operations.
-- Disabled by default to minimize performance overhead.
--
-- Metrics:
--   Execution count
--   Total execution time
--   Average execution time
--   Maximum execution time
--
-- Does not modify Blizzard's CPU profiling settings.
-- ============================================================================

local addonName, ns = ...

-- Module Manager lifecycle gate. Individual diagnostic preferences remain saved.
local function DeveloperToolsEnabled()
  return not ns.ModuleManager or ns.ModuleManager:IsEnabled('DeveloperTools')
end



-- ============================================================
-- PROFILER STORAGE
-- Session-only data. Not stored in SavedVariables.
-- ============================================================

ns.ModuleProfiler = {}

local profiler = ns.ModuleProfiler

profiler.stats = {}

-- ============================================================
-- CHECK PROFILING STATE
-- ============================================================

function profiler:IsEnabled()
    if not DeveloperToolsEnabled() then return false end

    if not ArmoryPrototypeDB then
        return false
    end

    local settings = ArmoryPrototypeDB.settings

    return settings
        and settings.moduleProfilingEnabled == true
        or false

end

-- ============================================================
-- ENABLE / DISABLE PROFILING
-- ============================================================

function profiler:SetEnabled(enabled)

    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    ArmoryPrototypeDB.settings =
        ArmoryPrototypeDB.settings or {}

    ArmoryPrototypeDB.settings.moduleProfilingEnabled =
        enabled == true

end

-- ============================================================
-- START MEASUREMENT
--
-- Returns a start timestamp when profiling is enabled.
-- Returns nil when disabled.
-- ============================================================

function profiler:Start()

    if not self:IsEnabled() then
        return nil
    end

    return debugprofilestop()

end

-- ============================================================
-- STOP MEASUREMENT
--
-- Records execution statistics for the named operation.
-- ============================================================

function profiler:Stop(moduleName, startTime)
    if not DeveloperToolsEnabled() then return end

    if not startTime then
        return
    end

    if not moduleName then
        return
    end

    local elapsed = debugprofilestop() - startTime

    local data = self.stats[moduleName]

    if not data then

        data = {
            calls = 0,
            total = 0,
            maximum = 0
        }

        self.stats[moduleName] = data

    end

    data.calls = data.calls + 1
    data.total = data.total + elapsed

    if elapsed > data.maximum then
        data.maximum = elapsed
    end

end

-- ============================================================
-- GET MODULE STATISTICS
-- ============================================================

function profiler:GetStats(moduleName)

    local data = self.stats[moduleName]

    if not data then
        return nil
    end

    local average = 0

    if data.calls > 0 then
        average = data.total / data.calls
    end

    return {
        calls = data.calls,
        total = data.total,
        average = average,
        maximum = data.maximum
    }

end

-- ============================================================
-- GET ALL MODULE STATISTICS
-- ============================================================

function profiler:GetAllStats()

    local results = {}

    for moduleName in pairs(self.stats) do

        results[moduleName] =
            self:GetStats(moduleName)

    end

    return results

end

-- ============================================================
-- RESET PROFILING STATISTICS
-- ============================================================

function profiler:Reset()

    wipe(self.stats)

end
