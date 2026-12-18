local ns = {}
assert(loadfile('UI/PanelTemplate.lua'))('ArmoryPrototype', ns)

local bar = {shown = false}
function bar:SetShown(value) self.shown = value end
local scroll = {ScrollBar = bar, width = 400, height = 200, offset = 0}
function scroll:SetPoint(_, x)
 self.width = 417 + x
end
function scroll:GetWidth() return self.width end
function scroll:GetHeight() return self.height end
function scroll:GetVerticalScroll() return self.offset end
function scroll:SetVerticalScroll(value) self.offset = value end
function scroll:UpdateScrollChildRect() self.updated = true end
local content = {}
function content:SetHeight(value) self.height = value end

local calls = {}
local function render(width)
 calls[#calls + 1] = width
 return width >= 390 and 180 or 260
end
assert(not ns.PanelTemplate:LayoutScrollArea(scroll,content,37,17,34,render))
assert(#calls == 1 and calls[1] == 400 and not bar.shown)
assert(content.height == 180 and scroll.updated and scroll.offset == 0)

scroll.height = 150
calls = {}
assert(ns.PanelTemplate:LayoutScrollArea(scroll,content,37,17,34,render))
assert(#calls == 2 and calls[1] == 400 and calls[2] == 383)
assert(bar.shown and content.height == 260)
scroll.offset = 75
ns.PanelTemplate:LayoutScrollArea(scroll,content,37,17,34,render)
assert(scroll.offset == 75, 'valid scroll positions must be preserved')
scroll.offset = 500
ns.PanelTemplate:LayoutScrollArea(scroll,content,37,17,34,render)
assert(scroll.offset == 110, 'invalid scroll positions must be clamped')
scroll.height = 300
ns.PanelTemplate:LayoutScrollArea(scroll,content,37,17,34,render)
assert(not bar.shown and scroll.offset == 0 and scroll.width == 400)
print('Panel scroll layout tests passed.')
