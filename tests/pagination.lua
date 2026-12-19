local ui = assert(loadfile('tests/helpers/ui_mock.lua'))()()
local ns = {}
assert(loadfile('Core/UI/Pagination.lua'))('ArmoryPrototype', ns)
local owner = CreateFrame('ScrollFrame', nil, UIParent)
local page, indicator, clock = 1, '1 / 3', 0
local pending = {value = true}
local selected = 'kept'
GetTime = function() return clock end
local focus = owner
GetMouseFoci = function() return {focus} end
local offset, maximum = 0, 0
owner:SetScript('OnMouseWheel', function(self, delta)
    offset = math.max(0, math.min(maximum, offset - delta * 40))
    self:SetVerticalScroll(offset)
end)
owner:SetVerticalScroll(0)
local originalHandler = owner:GetScript('OnMouseWheel')
local function attach()
    ns.Pagination.Attach(owner, {
        getPage = function() return page end,
        getCount = function() return 3 end,
        onChange = function(value) page = value; indicator = value .. ' / 3' end,
    })
end
attach()
local handler = owner:GetScript('OnMouseWheel')
attach()
assert(owner:GetScript('OnMouseWheel') == handler, 'rebind must not duplicate wheel handlers')
handler(owner, -3)
assert(page == 2 and indicator == '2 / 3', 'wheel down advances exactly one page')
handler(owner, -1)
assert(page == 2, 'rapid wheel events must not jump multiple pages')
clock = .2
handler(owner, -1)
assert(page == 3)
clock = .4
handler(owner, -1)
assert(page == 3, 'last page is a boundary')
handler(owner, 1)
assert(page == 2)
clock = .6
handler(owner, 1)
clock = .8
handler(owner, 1)
assert(page == 1 and pending.value and selected == 'kept')
maximum = 40
handler(owner, -1)
assert(page == 1 and offset == 40, 'ordinary scrolling must take priority')
clock = 1
handler(owner, -1)
assert(page == 2, 'page navigation may occur at the content boundary')
focus = CreateFrame('Slider', nil, owner)
clock = 1.2
handler(owner, -1)
assert(page == 2)
focus = CreateFrame('Frame', nil, owner)
focus.controlKind = 'dropdown'
handler(owner, -1)
assert(page == 2)
focus = CreateFrame('ScrollFrame', nil, owner)
handler(owner, -1)
assert(page == 2, 'nested scroll regions retain their wheel')
focus = owner
owner:Hide()
handler(owner, -1)
assert(page == 2)
owner:Show()
owner:Disable()
handler(owner, -1)
assert(page == 2)
owner:Enable()
IsShiftKeyDown = function() return true end
handler(owner, -1)
assert(page == 2)
IsShiftKeyDown = function() return false end
ns.Pagination.Detach(owner)
assert(owner:GetScript('OnMouseWheel') == originalHandler and not owner:IsMouseWheelEnabled(),
    'detach must restore both the original handler and wheel-enabled state')
ns.Pagination.Detach(owner)
handler(owner, -1)
assert(page == 2, 'non-paginated pages must not retain page callbacks')
owner:EnableMouseWheel(true)
attach()
assert(owner:GetScript('OnMouseWheel') == handler)
ns.Pagination.Detach(owner)
assert(owner:IsMouseWheelEnabled(), 'original enabled wheels must remain enabled')
attach()
local newerCalls = 0
local newerHandler = function() newerCalls = newerCalls + 1 end
owner:SetScript('OnMouseWheel', newerHandler)
owner:EnableMouseWheel(false)
ns.Pagination.Detach(owner)
assert(owner:GetScript('OnMouseWheel') == newerHandler and not owner:IsMouseWheelEnabled(),
    'detach must not overwrite newer legitimate wheel ownership')
attach()
maximum, offset = 0, 0
clock = 2
owner:SetVerticalScroll(0)
handler(owner, -1)
assert(newerCalls == 1 and page == 3, 'reattach must delegate to the newer handler')
ns.Pagination.Detach(owner)
assert(owner:GetScript('OnMouseWheel') == newerHandler and not owner:IsMouseWheelEnabled())
print('Shared pagination tests passed.')
