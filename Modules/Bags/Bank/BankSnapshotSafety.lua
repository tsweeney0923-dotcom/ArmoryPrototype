-- Explicit live/cached bank transaction guard.
local _, ns = ...

ns.BankSnapshotSafety = ns.BankSnapshotSafety or {}
local Safety = ns.BankSnapshotSafety

local function secret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value) == true
end

local function combat()
    return type(InCombatLockdown) == 'function' and InCombatLockdown()
end

function Safety:ValidateLiveTransaction(state)
    state = type(state) == 'table' and state or {}
    if state.liveMode ~= true then return false, 'cached-view' end
    if combat() then return false, 'combat-lockdown' end
    if state.containerID == nil or secret(state.containerID)
        or state.liveTab == nil or secret(state.liveTab)
        or state.containerID ~= state.liveTab then
        return false, 'wrong-tab'
    end
    if state.bankFrame and state.bankFrame.IsShown
        and state.bankFrame:IsShown() ~= true then
        return false, 'bank-closed'
    end
    if type(state.verifyLiveBankState) == 'function'
        and state.verifyLiveBankState(state.bankType, state.liveTab) ~= true then
        return false, 'live-bank-state-mismatch'
    end
    return true
end

function Safety:IsCachedMode(liveMode)
    return liveMode ~= true
end
