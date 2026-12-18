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
    if state.liveTransactionsEnabled ~= true then return false, 'live-transactions-disabled' end
    if combat() then return false, 'combat-lockdown' end
    if state.slot == nil or secret(state.slot) then return false, 'missing-slot' end
    if state.containerID == nil or secret(state.containerID)
        or state.liveTab == nil or secret(state.liveTab)
        or state.containerID ~= state.liveTab then
        return false, 'wrong-tab'
    end
    if state.bankFrame and state.bankFrame.IsShown then
        local shown = state.bankFrame:IsShown()
        if secret(shown) or shown ~= true then
            return false, 'bank-closed'
        end
    end
    if type(state.verifyLiveBankState) == 'function' then
        local liveState = state.verifyLiveBankState(state.bankType, state.liveTab)
        if secret(liveState) or liveState ~= true then
            return false, 'live-bank-state-mismatch'
        end
    end
    return true
end

function Safety:IsCachedMode(liveMode)
    return liveMode ~= true
end
