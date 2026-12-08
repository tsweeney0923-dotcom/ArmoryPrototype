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

ns.BugCatcher = {}

local catcher = ns.BugCatcher

-- Session-only storage.
catcher.errors = {}
catcher.maxErrors = 100

-- ============================================================
-- CHECK ERROR CAPTURE STATE
-- ============================================================

function catcher:IsEnabled()

    local settings = ArmoryPrototypeDB
        and ArmoryPrototypeDB.settings

    return settings
        and settings.developerMode == true
        or false

end

-- ============================================================
-- RECORD AN ERROR
-- ============================================================

function catcher:Record(moduleName, errorMessage)

    if not self:IsEnabled() then
        return
    end

    moduleName = tostring(moduleName or 'Unknown')
    errorMessage = tostring(errorMessage or 'Unknown error')

    local key = moduleName .. ':' .. errorMessage
    local now = date('%H:%M:%S')

    -- Group repeated errors together.
    for _, entry in ipairs(self.errors) do

        if entry.key == key then

    entry.count = entry.count + 1
    entry.lastSeen = now

    -- ========================================================
    -- DEBUG LOG: REPEATED ERROR
    -- Record the occurrence without creating another
    -- Bug Catcher entry.
    -- ========================================================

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

    -- ============================================================
-- DEBUG LOG: NEW ERROR
-- Send the captured error to the Debug Log when enabled.
-- ============================================================

if ns.DebugLog then
    ns.DebugLog:Error(
        moduleName,
        errorMessage
    )
end

    -- Limit retained error history.
    if #self.errors > self.maxErrors then
        table.remove(self.errors, 1)
    end

end

-- ============================================================
-- RUN A MONITORED OPERATION
--
-- Only use this for addon-owned, non-protected operations.
-- Returns success followed by the function's results.
-- ============================================================

function catcher:Run(moduleName, callback, ...)

    if type(callback) ~= 'function' then
        return false, 'Invalid callback'
    end

    -- Do not add protected-call overhead when disabled.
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

        local trace = debugstack(2, 20, 20)

        self:Record(
            moduleName,
            tostring(err) .. '\n' .. trace
        )

        return err

    end

    return xpcall(Execute, HandleError)

end

-- ============================================================
-- GET CAPTURED ERRORS
-- ============================================================

function catcher:GetErrors()

    return self.errors

end

-- ============================================================
-- GET TOTAL ERROR OCCURRENCES
-- ============================================================

function catcher:GetErrorCount()

    local total = 0

    for _, entry in ipairs(self.errors) do
        total = total + entry.count
    end

    return total

end

-- ============================================================
-- CLEAR ERROR HISTORY
-- ============================================================

function catcher:Clear()

    wipe(self.errors)

end
