-- Armory Prototype: Midnight native action cooldown countdown adapter.
-- Add AFTER Modules/ActionBars/ActionBars.lua in ArmoryPrototype.toc.
-- Does not modify bindings, secure attributes, paging, or button click handlers.
local _, ns = ...
local A = ns.ActionBars
if not A then return end

local function UpdateButton(button)
    if not button or not button.cooldown then return end
    local cd = button.cooldown
    if cd.SetHideCountdownNumbers then
        cd:SetHideCountdownNumbers(false)
    end
    if not (C_ActionBar and C_ActionBar.GetActionCooldownDuration
        and cd.SetCooldownFromDurationObject) then return end

    local slot = button.GetAttribute and button:GetAttribute('action') or button.slotID
    if type(issecretvalue) == 'function' and issecretvalue(slot) then return end
    if type(slot) ~= 'number' then return end

    -- Include the GCD while retaining Blizzard duration-object handling.
    -- DurationObjects may carry restricted timing state; pass the object directly.
    local ok, duration = pcall(C_ActionBar.GetActionCooldownDuration, slot, false)
    if not ok or not duration then return end
    pcall(cd.SetCooldownFromDurationObject, cd, duration, true)
end

local function UpdateAll()
    if not A.frames then return end
    for _, frame in pairs(A.frames) do
        if frame and frame.buttons then
            for _, button in ipairs(frame.buttons) do
                UpdateButton(button)
            end
        end
    end
end

-- Run after Armory's normal refresh so the duration object is not overwritten.
if type(A.UpdateAllButtons) == 'function' then
    hooksecurefunc(A, 'UpdateAllButtons', UpdateAll)
end

local events = CreateFrame('Frame')
for _, event in ipairs({
    'PLAYER_ENTERING_WORLD',
    'ACTIONBAR_UPDATE_COOLDOWN',
    'ACTIONBAR_SLOT_CHANGED',
    'ACTIONBAR_PAGE_CHANGED',
    'SPELL_UPDATE_COOLDOWN',
}) do
    events:RegisterEvent(event)
end
events:SetScript('OnEvent', function()
    UpdateAll()
end)
