-- Shared resize handle access and combat-safe sizing.
local _, ns = ...

ns.WindowResize = ns.WindowResize or {}
local Resize = ns.WindowResize

local function combat()
    return type(InCombatLockdown) == 'function' and InCombatLockdown()
end

function Resize:Setup(handle, frame, options)
    if not handle or not frame then return false end
    options = type(options) == 'table' and options or {}
    handle:RegisterForDrag('LeftButton')
    handle:SetScript('OnDragStart', function()
        if combat() then
            if options.onCombat then options.onCombat() end
            return
        end
        if frame.StartSizing then frame:StartSizing(options.corner or 'BOTTOMRIGHT') end
    end)
    handle:SetScript('OnDragStop', function()
        if frame.StopMovingOrSizing then frame:StopMovingOrSizing() end
        if ns.WindowBounds and ns.WindowBounds.Clamp then ns.WindowBounds:Clamp(frame) end
        if options.onStop then options.onStop(frame) end
    end)
    return true
end
