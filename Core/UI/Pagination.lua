local _, ns = ...
ns.Pagination = {}
local Pagination = ns.Pagination

local function blockedFocus(owner)
  for _, region in ipairs(GetMouseFoci()) do
    while region and region ~= owner do
      local kind = region:GetObjectType()
      if kind == 'Slider' or kind == 'ScrollFrame' or region.controlKind == 'dropdown' then
        return true
      end
      region = region:GetParent()
    end
  end
  return false
end

function Pagination.Attach(owner, options)
  assert(type(options.getPage) == 'function' and type(options.getCount) == 'function'
    and type(options.onChange) == 'function', 'Armory: pagination requires page callbacks.')
  local state = owner.armoryPagination
  if not state then
    state = {}
    owner.armoryPagination = state
    state.handler = function(self, delta)
      local current = state.options
      if not self:IsShown() or (self.IsEnabled and not self:IsEnabled())
        or (current and current.enabled and not current.enabled()) then return end
      if current and blockedFocus(self) then return end
      local vertical = self.GetVerticalScroll and self:GetVerticalScroll()
      local horizontal = self.GetHorizontalScroll and self:GetHorizontalScroll()
      if state.previous then state.previous(self, delta) end
      if not current or delta == 0 or (IsShiftKeyDown and IsShiftKeyDown()) then return end
      if (vertical and vertical ~= self:GetVerticalScroll())
        or (horizontal and horizontal ~= self:GetHorizontalScroll()) then return end
      local page, count = current.getPage(), current.getCount()
      if type(page) ~= 'number' or type(count) ~= 'number'
        or page < 1 or count < 1 or page > count or page ~= math.floor(page)
        or count ~= math.floor(count) then
        print('Armory: Invalid pagination state; page was not changed.')
        return
      end
      local target = math.max(1, math.min(count, page + (delta < 0 and 1 or -1)))
      if target == page then return end
      local now = GetTime()
      if state.lastTurn and now - state.lastTurn < .15 then return end
      state.lastTurn = now
      current.onChange(target)
    end
  end
  if owner:GetScript('OnMouseWheel') ~= state.handler then
    state.previous = owner:GetScript('OnMouseWheel')
    state.wheelEnabled = owner:IsMouseWheelEnabled()
    owner:EnableMouseWheel(true)
    owner:SetScript('OnMouseWheel', state.handler)
  end
  state.options = options
end

function Pagination.Detach(owner)
  local state = owner.armoryPagination
  if not state then return end
  state.options = nil
  if owner:GetScript('OnMouseWheel') == state.handler then
    owner:SetScript('OnMouseWheel', state.previous)
    owner:EnableMouseWheel(state.wheelEnabled)
  end
end
