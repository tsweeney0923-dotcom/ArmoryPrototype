-- ============================================================================
-- ARMORY PROTOTYPE: BUG CATCHER
--
-- Captures errors from explicitly monitored addon operations.
-- Records stack traces and groups duplicate errors.
--
-- Does not replace Blizzard's global error handler.
-- Does not capture errors from other addons.
-- ============================================================================

local addonName, ns = ...

-- Module Manager lifecycle gate. Individual diagnostic preferences remain saved.
local function DeveloperToolsEnabled()
  return not ns.ModuleManager or ns.ModuleManager:IsEnabled('DeveloperTools')
end



ns.BugCatcher = {}

local catcher = ns.BugCatcher

-- ============================================================================
-- SESSION STORAGE
-- ============================================================================

catcher.errors = {}
catcher.maxErrors = 100

-- ============================================================================
-- CHECK ERROR CAPTURE STATE
-- ============================================================================

function catcher:IsEnabled()
    if not DeveloperToolsEnabled() then return false end

    local settings = ArmoryPrototypeDB
        and ArmoryPrototypeDB.settings

    return settings
        and settings.developerMode == true
        or false

end

-- ============================================================================
-- RECORD AN ERROR
-- ============================================================================

function catcher:Record(moduleName, errorMessage)

    if not self:IsEnabled() then
        return
    end

    moduleName = tostring(moduleName or 'Unknown')
    errorMessage = tostring(errorMessage or 'Unknown error')

    local key = moduleName .. ':' .. errorMessage
    local now = date('%H:%M:%S')

    -- Group repeated errors into one record.
    for _, entry in ipairs(self.errors) do

        if entry.key == key then

            entry.count = entry.count + 1
            entry.lastSeen = now

            -- Send repeated errors to Debug Log when enabled.
            if ns.DebugLog then

                ns.DebugLog:Error(
                    moduleName,
                    'Repeated error (' .. entry.count .. 'x): ' ..
                        errorMessage
                )

            end

            return

        end

    end

    -- Create a new error record.
    local entry = {
        key = key,
        module = moduleName,
        message = errorMessage,
        count = 1,
        firstSeen = now,
        lastSeen = now
    }

    table.insert(self.errors, entry)

    -- Send new errors to Debug Log when enabled.
    if ns.DebugLog then

        ns.DebugLog:Error(
            moduleName,
            errorMessage
        )

    end

    -- Prevent unlimited error-history growth.
    if #self.errors > self.maxErrors then
        table.remove(self.errors, 1)
    end

end

-- ============================================================================
-- RUN A MONITORED OPERATION
--
-- Returns:
--   true, callback results...  = Success
--   false, errorMessage       = Failure
--
-- Does not automatically rethrow errors.
-- ============================================================================

function catcher:Run(moduleName, callback, ...)

    if type(callback) ~= 'function' then
        return false, 'Invalid callback'
    end

    -- Avoid protected-call overhead when Developer Mode is OFF.
    if not self:IsEnabled() then
        return true, callback(...)
    end

    local arguments = { ... }
    local argumentCount = select('#', ...)

    local function Execute()

        return callback(
            unpack(arguments, 1, argumentCount)
        )

    end

    local function HandleError(err)

        -- Capture the error and stack trace.
        local trace = debugstack(2, 20, 20)

        self:Record(
            moduleName,
            tostring(err) .. '\n' .. trace
        )

        return err

    end

    return xpcall(Execute, HandleError)

end

-- ============================================================================
-- RUN AND RETHROW
--
-- Captures errors through the existing Run() function.
-- Rethrows failures so errors are not silently ignored.
--
-- Preserves multiple callback return values, including nil.
-- Executes the monitored callback exactly once.
--
-- Only use for addon-owned, non-protected operations.
-- ============================================================================

function catcher:RunAndRethrow(moduleName, callback, ...)

    -- Execute normally when Developer Mode is disabled.
    if not self:IsEnabled() then
        return callback(...)
    end

    -- Pack all return values, preserving nil positions.
    local function Pack(...)
        return {
            n = select('#', ...),
            ...
        }
    end

    -- Execute the monitored operation exactly once.
    local results = Pack(
        self:Run(moduleName, callback, ...)
    )

    -- The first result is the success flag.
    if not results[1] then

        -- Run() has already recorded the error.
        -- Rethrow it instead of silently suppressing it.
        error(results[2], 0)

    end

    -- Return the callback's original results.
    -- Skip the success flag at index 1.
    return unpack(results, 2, results.n)

end

-- ============================================================
-- BUG CATCHER: CONTROLLED EXCEPTION TEST
--
-- Tests actual Lua exception handling.
-- Runs only when explicitly requested.
-- Does not modify the character sheet or Blizzard UI.
-- ============================================================

function catcher:TestException()

    if not self:IsEnabled() then
        return false, 'Enable Developer Mode first.'
    end

    local executionCount = 0

    -- The outer pcall safely catches the rethrown error.
    local success, err = pcall(function()

        self:RunAndRethrow(
            'BugCatcher.ExceptionTest',
            function()

                executionCount = executionCount + 1

                -- Intentionally generate a test exception.
                error('TEST EXCEPTION: Controlled diagnostic test')

            end
        )

    end)

    -- Verify that the callback executed exactly once.
    local passed =
        not success
        and executionCount == 1
        and tostring(err):find(
            'TEST EXCEPTION: Controlled diagnostic test',
            1,
            true
        ) ~= nil

    if passed then

        if ns.DebugLog then
            ns.DebugLog:Info(
                'BugCatcher.Test',
                'Controlled exception test passed'
            )
        end

        return true, 'Exception captured and rethrown correctly.'

    end

    return false, 'Exception test failed.'

end

-- ============================================================================
-- GET CAPTURED ERRORS
-- ============================================================================

function catcher:GetErrors()
    return self.errors
end

-- ============================================================================
-- GET TOTAL ERROR OCCURRENCES
-- ============================================================================

function catcher:GetErrorCount()

    local total = 0

    for _, entry in ipairs(self.errors) do
        total = total + entry.count
    end

    return total

end

-- ============================================================================
-- CLEAR ERROR HISTORY
-- ============================================================================

function catcher:Clear()
    wipe(self.errors)
end
