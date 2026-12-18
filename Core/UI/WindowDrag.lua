-- Shared combat-aware window drag lifecycle.
local _, ns = ...

ns.WindowDrag = ns.WindowDrag or {}
local Drag = ns.WindowDrag

local function combat()
    return type(InCombatLockdown) == 'function' and InCombatLockdown()
end

function Drag:Setup(frame, options)
    if not frame or type(frame.SetMovable) ~= 'function' then return false end
    options = type(options) == 'table' and options or {}
    frame:SetMovable(true)
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    if frame.RegisterForDrag then frame:RegisterForDrag('LeftButton') end
    frame:SetScript('OnDragStart', function(self)
        if combat() then
            if options.onCombat then options.onCombat() end
            return
        end
        if self.StartMoving then self:StartMoving() end
    end)
    frame:SetScript('OnDragStop', function(self)
        if self.StopMovingOrSizing then self:StopMovingOrSizing() end
        if ns.WindowBounds and ns.WindowBounds.Clamp then ns.WindowBounds:Clamp(self) end
        if options.onStop then options.onStop(self) end
    end)
    if ns.EnableWindowFocus then ns.EnableWindowFocus(frame) end
    return true
end
