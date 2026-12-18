local _, ns = ...

ns.PanelTemplate = ns.PanelTemplate or {}
local Panel = ns.PanelTemplate

function Panel:LayoutScrollArea(scroll, content, bottom, fullInset, scrollbarInset, render)
    local offset = scroll:GetVerticalScroll()
    scroll.scrollBarHideable = true
    scroll:SetPoint('BOTTOMRIGHT', -fullInset, bottom)
    local height = render(scroll:GetWidth())
    local overflow = height > scroll:GetHeight()
    if overflow then
        scroll:SetPoint('BOTTOMRIGHT', -scrollbarInset, bottom)
        height = render(scroll:GetWidth())
    end
    content:SetHeight(height)
    scroll:UpdateScrollChildRect()
    local maxOffset = math.max(0, height - scroll:GetHeight())
    scroll:SetVerticalScroll(math.min(math.max(0, offset), maxOffset))
    scroll.ScrollBar:SetShown(overflow)
    return overflow
end
