-- Shared window focus and stacking facade.
local _, ns = ...

ns.WindowFocus = ns.WindowFocus or {}
local Focus = ns.WindowFocus

function Focus:BringToFront(frame)
    if ns.BringToFront then return ns.BringToFront(frame) end
    if frame and frame.SetFrameStrata then frame:SetFrameStrata('DIALOG') end
    if frame and frame.Raise then frame:Raise() end
end

function Focus:Enable(frame)
    if ns.EnableWindowFocus then
        ns.EnableWindowFocus(frame)
        return true
    end
    if frame and frame.EnableMouse then frame:EnableMouse(true) end
    if frame and frame.SetScript then
        frame:SetScript('OnMouseDown', function(self)
            if self.Raise then self:Raise() end
        end)
    end
    return true
end
