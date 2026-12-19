local _, ns = ...
ns.SettingsControls = {}
local Controls = ns.SettingsControls

ns.ThemeStyledButtons = ns.ThemeStyledButtons or setmetatable({}, {__mode='k'})
ns.ThemeSurfaces = ns.ThemeSurfaces or setmetatable({}, {__mode='k'})
ns.ThemeBorders = ns.ThemeBorders or setmetatable({}, {__mode='k'})
ns.ThemeLabels = ns.ThemeLabels or setmetatable({}, {__mode='k'})

local function ThemeTokens()
  return ns.ThemeManager and ns.ThemeManager:GetThemeTokens()
    or {text={0.88,0.86,0.80},muted={0.78,0.77,0.73}}
end

local function SetColor(texture, color)
  if texture and color then texture:SetColorTexture(unpack(color)) end
end

local function Label(parent, text, size, r, g, b)
  local f = parent:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
  f:SetFont(STANDARD_TEXT_FONT, size or 12, 'OUTLINE')
  f:SetText(text or '')
  local tokens = ThemeTokens()
  local color = tokens.labelText or tokens.text
  f:SetTextColor(r or color[1], g or color[2], b or color[3])
  if r == nil and g == nil and b == nil then ns.ThemeLabels[f] = true end
  return f
end

local function StyledButton(parent, text, width, height, isPrimary, callback)
  local b = CreateFrame('Button', nil, parent)
  b.controlKind = 'action'
  b:SetSize(width or 120, height or 28)

  b.bg = b:CreateTexture(nil, 'BACKGROUND')
  b.bg:SetAllPoints()

  b.hl = b:CreateTexture(nil, 'HIGHLIGHT')
  b.hl:SetAllPoints()

  b.label = Label(b, text, 12)
  b.label:SetPoint('CENTER', 0, 0)

  function b:SetSelected(selected)
    self._selected = selected
    self:RefreshTheme()
  end

  function b:RefreshTheme()
    local tokens = ThemeTokens()
    SetColor(self.hl, tokens.hover)
    if self._disabled then
      SetColor(self.bg, tokens.disabled)
      self.label:SetTextColor(unpack(tokens.disabledText))
      ns.ApplyBorder(self, unpack(tokens.borderDisabled))
    elseif self._selected then
      SetColor(self.bg, tokens.selected)
      self.label:SetTextColor(unpack(tokens.accentText))
      ns.ApplyBorder(self, unpack(tokens.borderAccent))
    elseif self._isPrimary then
      SetColor(self.bg, tokens.primary)
      self.label:SetTextColor(unpack(tokens.accentText))
      ns.ApplyBorder(self, unpack(tokens.borderAccent))
    else
      SetColor(self.bg, tokens.button)
      self.label:SetTextColor(unpack(tokens.text))
      ns.ApplyBorder(self, unpack(tokens.border))
    end
  end

  function b:SetDisabledState(disabled)
    self._disabled = disabled == true
    if disabled then
      self:Disable()
    else
      self:Enable()
    end
    self:RefreshTheme()
  end

  b._isPrimary = isPrimary
  ns.ThemeStyledButtons[b] = true
  b:SetSelected(false)
  if callback then b:SetScript('OnClick', callback) end
  return b
end

Controls.ThemeTokens = ThemeTokens
Controls.SetColor = SetColor
Controls.Label = Label
Controls.CreateAction = StyledButton

function Controls.RefreshControl(control, value, disabled)
  if value ~= nil and control.controlKind == 'toggle' then control:SetSelected(value) end
  if disabled ~= nil then control:SetDisabledState(disabled) end
  if control.RefreshTheme then control:RefreshTheme() end
end

function Controls.RefreshTheme(tokens)
  tokens = tokens or ThemeTokens()
  for texture in pairs(ns.ThemeSurfaces) do
    local color = tokens[texture._themeRole]
    if texture._themeRole == 'card' and tokens.id == 'modernarmory' then
      color = texture._themeBaseColor
    end
    SetColor(texture, color or texture._themeBaseColor)
  end
  for frame, border in pairs(ns.ThemeBorders) do
    local color = tokens[border.role] or tokens.border
    if color then ns.ApplyBorder(frame, color[1], color[2], color[3], color[4] or border.alpha) end
  end
  for label in pairs(ns.ThemeLabels) do
    label:SetTextColor(unpack(tokens.labelText or tokens.text))
  end
  for control in pairs(ns.ThemeStyledButtons) do
    if control.RefreshTheme then control:RefreshTheme() end
  end
end

function Controls.CreateFactory(parent, register)
  local content = parent
  local dynamicWidgets = {}
  local buttonPool = {}
  local buttonCount = 0
  local controlPools = {toggle = {}, segments = {}, number = {}}
  local controlCounts = {toggle = 0, segments = 0, number = 0}
  local function RegisterWidget(w)
    dynamicWidgets[#dynamicWidgets + 1] = w
    return register and register(w) or w
  end
  local function AcquireControl(kind, parent)
    controlCounts[kind] = controlCounts[kind] + 1
    local pool, index = controlPools[kind], controlCounts[kind]
    local control = pool[index]
    if not control then
      control = CreateFrame(kind == 'toggle' and 'Button' or 'Frame', nil, parent)
      control.controlKind = kind
      pool[index] = control
    end
    control:SetParent(parent)
    control.onCommit = nil
    control:ClearAllPoints()
    control:Show()
    return RegisterWidget(control)
  end

  local function ClearControls()
    for _, w in ipairs(dynamicWidgets) do
      w:Hide()
      w:SetParent(nil)
    end
    wipe(dynamicWidgets)
    for _, button in ipairs(buttonPool) do
      button:Hide()
      button:SetScript('OnClick', nil)
    end
    buttonCount = 0
    for kind in pairs(controlCounts) do controlCounts[kind] = 0 end
  end

  local function AddButton(text, x, y, width, callback, isPrimary)
    buttonCount = buttonCount + 1
    local b = buttonPool[buttonCount]
    if not b then
      b = StyledButton(content, text, width, 27, isPrimary, callback)
      buttonPool[buttonCount] = b
    end
    b._isPrimary = isPrimary == true
    b._selected = false
    b:SetSize(width or 120, 27)
    b:ClearAllPoints()
    b:SetPoint('TOPLEFT', x, y)
    b.label:SetText(text or '')
    b.label:ClearAllPoints()
    b.label:SetPoint('CENTER', 0, 0)
    b.label:SetJustifyH('CENTER')
    b.label:SetWidth((width or 120) - 16)
    if b.menuArrow then b.menuArrow:Hide() end
    b.controlKind, b.value, b.choices, b.onCommit = 'action', nil, nil, nil
    b:SetScript('OnClick', callback)
    b:SetSelected(false)
    b:SetDisabledState(false)
    b:Show()
    return b
  end

  local function AddToggle(text, value, x, y, width, callback, parent)
    parent = parent or content
    local control = AcquireControl('toggle', parent)
    control:SetSize(width, 27)
    control:SetPoint('TOPLEFT', x, y)
    if not control.label then
      control.label = Label(control, '', 12)
      control.label:SetPoint('LEFT', 0, 0)
      control.label:SetJustifyH('LEFT')
      local track = CreateFrame('Frame', nil, control)
      track:SetSize(44, 22)
      track:SetPoint('RIGHT', -2, 0)
      local surface = track:CreateTexture(nil, 'BACKGROUND')
      surface:SetAllPoints()
      local knob = track:CreateTexture(nil, 'ARTWORK')
      knob:SetSize(16, 16)
      function control:RefreshTheme()
        local tokens = ThemeTokens()
        SetColor(surface, self._disabled and tokens.disabled or tokens.button)
        SetColor(knob, self._disabled and tokens.disabledText
          or self.checked and tokens.accentText or tokens.muted)
        self.label:SetTextColor(unpack(self._disabled and tokens.disabledText or tokens.text))
        ns.ApplyBorder(track, unpack(tokens.border))
      end
      function control:SetSelected(checked)
        self.checked = checked == true
        knob:ClearAllPoints()
        knob:SetPoint('LEFT', track, 'LEFT', self.checked and 25 or 3, 0)
        self:RefreshTheme()
      end
      function control:SetDisabledState(disabled)
        self._disabled = disabled == true
        if self._disabled then self:Disable() else self:Enable() end
        self:RefreshTheme()
      end
      ns.ThemeStyledButtons[control] = true
    end
    control.label:SetText(text)
    control.label:SetWidth(width - 58)
    control:SetSelected(value)
    control:SetDisabledState(false)
    control:SetScript('OnClick', callback)
    return control
  end

  local function AddMenu(text, x, y, width, callback)
    local control = AddButton(text, x, y, width, callback)
    control.controlKind = 'dropdown'
    control.label:SetText(text:gsub('%s+v$', ''))
    control.label:ClearAllPoints()
    control.label:SetPoint('LEFT', 10, 0)
    control.label:SetWidth(width - 34)
    control.label:SetJustifyH('LEFT')
    local arrow = control.menuArrow
    if not arrow then
      arrow = Label(control, 'v', 12)
      control.menuArrow = arrow
    end
    arrow:SetPoint('RIGHT', -10, 0)
    arrow:Show()
    return control
  end

  local function AddChoice(text, value, choices, x, y, width, callback, segmented)
    if segmented == nil then segmented = #choices == 2 end
    local selected = tostring(value)
    for _, choice in ipairs(choices) do
      if choice[1] == value then selected = choice[2] end
    end
    local control
    if segmented then
      control = AcquireControl('segments', content)
      control:SetSize(width, 27)
      control:SetPoint('TOPLEFT', x, y)
      if not control.label then
        control.label = Label(control, '', 12)
        control.label:SetPoint('LEFT', 0, 0)
        control.label:SetWidth(100)
        control.label:SetJustifyH('LEFT')
        control.options = {}
      end
      control.label:SetText(text)
      for index, choice in ipairs(choices) do
        local option = control.options[index]
        if not option then
          option = StyledButton(control, '', (width - 108) / #choices, 24, false)
          control.options[index] = option
        end
        option:SetSize((width - 108) / #choices, 24)
        option.label:SetText(choice[2])
        option:SetScript('OnClick', function()
          if control:IsShown() and control.onCommit == callback then callback(choice[1]) end
        end)
        option:ClearAllPoints()
        option:SetPoint('LEFT', 108 + (index - 1) * (width - 108) / #choices, 0)
        option:SetSelected(choice[1] == value)
        option:SetDisabledState(false)
        option:Show()
      end
      for index = #choices + 1, #control.options do control.options[index]:Hide() end
      function control:SetDisabledState(disabled)
        self._disabled = disabled == true
        for _, option in ipairs(self.options) do option:SetDisabledState(disabled) end
      end
      control._disabled = false
    else
      control = AddMenu(text .. ': ' .. selected, x, y, width, function(owner)
        if not MenuUtil or not MenuUtil.CreateContextMenu then
          print('Armory: Retail dropdown menus are unavailable.')
          return
        end
        MenuUtil.CreateContextMenu(owner, function(_, menu)
          for _, choice in ipairs(choices) do
            menu:CreateButton((choice[1] == value and '* ' or '') .. choice[2], function()
              if control:IsShown() and control.onCommit == callback then callback(choice[1]) end
            end)
          end
        end)
      end)
    end
    control.value, control.choices = value, choices
    control.onCommit = callback
    return control
  end

  local function AddNumber(text, value, minimum, maximum, step, x, y, width, callback)
    local control = AcquireControl('number', content)
    control:SetSize(width, 40)
    control:SetPoint('TOPLEFT', x, y)
    if not control.label then
      control.label = Label(control, '', 12)
      control.label:SetPoint('TOPLEFT', 0, 0)
      control.label:SetJustifyH('LEFT')
      control.display = Label(control, '', 12)
      control.display:SetPoint('TOPRIGHT', 0, 0)
      control.slider = CreateFrame('Slider', nil, control, 'OptionsSliderTemplate')
      control.slider:SetPoint('BOTTOMLEFT', 8, 2)
    end
    control.label:SetText(text)
    control.label:SetWidth(width - 50)
    local display, slider = control.display, control.slider
    display:SetText(tostring(value))
    slider:SetScript('OnValueChanged', nil)
    slider:SetScript('OnMouseUp', nil)
    slider:SetSize(width - 16, 16)
    slider:SetMinMaxValues(minimum, maximum)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    local valid = type(value)=='number' and value==value and value>=minimum and value<=maximum
    function control:SetDisabledState(disabled)
      self._disabled = disabled == true or not valid
      if self._disabled then slider:Disable() else slider:Enable() end
      self:SetAlpha(self._disabled and .5 or 1)
    end
    control:SetDisabledState(false)
    if not valid then
      print('Armory: Invalid stored numeric preference for '..text..'; reset this setting before editing.')
      control:SetDisabledState(true)
      return control
    end
    slider:SetValue(value)
    local selected = value
    control.onCommit = callback
    slider:SetScript('OnValueChanged', function(_, current)
      selected = math.max(minimum, math.min(maximum, minimum + math.floor((current - minimum) / step + .5) * step))
      display:SetText(('%g'):format(selected))
    end)
    slider:SetScript('OnMouseUp', function()
      if control:IsShown() and control.onCommit==callback and selected~=value then callback(selected) end
    end)
    return control
  end

  return {
    Reset = ClearControls,
    CreateAction = AddButton,
    CreateToggle = AddToggle,
    CreateMenu = AddMenu,
    CreateChoice = AddChoice,
    CreateSlider = AddNumber,
    CreateDropdown = function(text, value, choices, x, y, width, callback)
      return AddChoice(text, value, choices, x, y, width, callback, false)
    end,
    CreateSegmentedControl = function(text, value, choices, x, y, width, callback)
      return AddChoice(text, value, choices, x, y, width, callback, true)
    end,
  }
end
