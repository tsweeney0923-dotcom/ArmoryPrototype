-- Armory Prototype: multi-bar secure action-bar prototype (Bars 1-8 + Stance Bar).
-- Bar 1 includes full Blizzard-compatible state paging for Druid forms, stealth,
-- stances, Skyriding, override bars, and vehicles. Displays real keybind text only.
local _, ns = ...
ns.ActionBars = ns.ActionBars or {}
local A = ns.ActionBars

A.BAR_COUNT = 8
A.MAX_STANCE_BUTTONS = 10
A.BAR_NAMES = {
  [1] = 'Bar 1 (Main)',
  [2] = 'Bar 2',
  [3] = 'Bar 3',
  [4] = 'Bar 4',
  [5] = 'Bar 5',
  [6] = 'Bar 6',
  [7] = 'Bar 7',
  [8] = 'Bar 8',
}
A.frames = A.frames or {}
A.stanceFrame = A.stanceFrame or nil

local BINDING_PREFIXES = {
  [1] = 'ACTIONBUTTON',
  [2] = 'MULTIACTIONBAR1BUTTON',
  [3] = 'MULTIACTIONBAR2BUTTON',
  [4] = 'MULTIACTIONBAR3BUTTON',
  [5] = 'MULTIACTIONBAR4BUTTON',
  [6] = 'MULTIACTIONBAR5BUTTON',
  [7] = 'MULTIACTIONBAR6BUTTON',
  [8] = 'MULTIACTIONBAR7BUTTON',
}

local BLIZZARD_BARS = {
  'MainActionBar',
  'MainMenuBar',
  'MultiBarBottomLeft',
  'MultiBarBottomRight',
  'MultiBarRight',
  'MultiBarLeft',
  'MultiBar5',
  'MultiBar6',
  'MultiBar7',
  'StanceBar',
}

local hiddenByUs = {}
local pendingBlizzUpdate = false

local function combat()
  return InCombatLockdown and InCombatLockdown()
end

local function moduleEnabled()
  return not ns.ModuleManager or ns.ModuleManager:IsEnabled('ActionBars')
end

local function DefaultBarConfig()
  return {
    enabled = false,
    buttons = 12,
    perRow = 12,
    spacing = 4,
    scale = 1,
  }
end

local function DefaultStanceConfig()
  return {
    enabled = false,
    perRow = 10,
    spacing = 4,
    scale = 1,
  }
end

function A:GetRootConfig()
  ArmoryPrototypeDB = ArmoryPrototypeDB or {}
  ArmoryPrototypeDB.actionBars = ArmoryPrototypeDB.actionBars or {}
  local root = ArmoryPrototypeDB.actionBars
  if root.hideBlizzardBars == nil then
    root.hideBlizzardBars = true
  end
  return root
end

function A:GetBarConfig(barIndex)
  barIndex = math.max(1, math.min(self.BAR_COUNT, tonumber(barIndex) or 1))
  local root = self:GetRootConfig()

  if type(root.bars) ~= 'table' then
    root.bars = {}
    if root.enabled ~= nil or root.buttons ~= nil or root.perRow ~= nil then
      root.bars[1] = {
        enabled = root.enabled == true,
        buttons = tonumber(root.buttons) or 12,
        perRow = tonumber(root.perRow) or 12,
        spacing = tonumber(root.spacing) or 4,
        scale = tonumber(root.scale) or 1,
      }
      root.enabled, root.buttons, root.perRow, root.spacing, root.scale = nil, nil, nil, nil, nil
    end
  end

  if type(root.bars[barIndex]) ~= 'table' then
    root.bars[barIndex] = DefaultBarConfig()
  end
  return root.bars[barIndex]
end

function A:GetStanceConfig()
  local root = self:GetRootConfig()
  if type(root.stanceBar) ~= 'table' then
    root.stanceBar = DefaultStanceConfig()
  end
  return root.stanceBar
end

function A:ApplyBlizzardBarVisibility()
  if combat() then
    pendingBlizzUpdate = true
    return false
  end

  local shouldHide = moduleEnabled() and (self:GetRootConfig().hideBlizzardBars == true)
  for _, frameName in ipairs(BLIZZARD_BARS) do
    local blizzBar = _G[frameName]
    if blizzBar then
      if shouldHide then
        if blizzBar:IsShown() then
          hiddenByUs[frameName] = true
          blizzBar:Hide()
        end
        if not blizzBar._armoryHooked then
          blizzBar._armoryHooked = true
          hooksecurefunc(blizzBar, 'Show', function(selfFrame)
            if not combat() and moduleEnabled() and A:GetRootConfig().hideBlizzardBars == true then
              hiddenByUs[frameName] = true
              selfFrame:Hide()
            end
          end)
        end
      elseif hiddenByUs[frameName] then
        hiddenByUs[frameName] = nil
        blizzBar:Show()
      end
    end
  end
  return true
end

function A:SetHideBlizzardBars(hide)
  self:GetRootConfig().hideBlizzardBars = hide == true
  return self:ApplyBlizzardBarVisibility()
end

local function FormatHotkey(key)
  if type(key) ~= 'string' or key == '' then return '' end
  key = key:upper()
  key = key:gsub('SHIFT%-', 'S-')
  key = key:gsub('CTRL%-', 'C-')
  key = key:gsub('ALT%-', 'A-')
  key = key:gsub('MOUSEWHEELUP', 'MWU')
  key = key:gsub('MOUSEWHEELDOWN', 'MWD')
  key = key:gsub('BUTTON(%d+)', 'M%1')
  key = key:gsub('NUMPAD', 'N')
  key = key:gsub('PAGEUP', 'PU')
  key = key:gsub('PAGEDOWN', 'PD')
  key = key:gsub('SPACEBAR', 'Spc')
  key = key:gsub('BACKSPACE', 'BS')
  key = key:gsub('DELETE', 'Del')
  key = key:gsub('INSERT', 'Ins')
  key = key:gsub('HOME', 'Hm')
  key = key:gsub('END', 'End')
  return key
end

local function UpdateButtonHotkey(b)
  if not b or not b.hotkey then return end
  local cmd
  if b.isStance then
    cmd = 'SHAPESHIFTBUTTON' .. tostring(b.buttonIndex or 1)
  else
    local prefix = BINDING_PREFIXES[b.barIndex or 1]
    cmd = prefix and (prefix .. tostring(b.buttonIndex or 1)) or nil
  end
  local key = cmd and type(GetBindingKey) == 'function' and GetBindingKey(cmd) or nil
  b.hotkey:SetText(FormatHotkey(key))
end

local function GetActiveSlot(b)
  local attr = b and b.GetAttribute and b:GetAttribute('action')
  return tonumber(attr) or (b and b.slotID) or 1
end

local function UpdateButtonVisual(b)
  if not b then return end
  local slot = GetActiveSlot(b)
  UpdateButtonHotkey(b)

  local tex = type(GetActionTexture) == 'function' and GetActionTexture(slot) or nil
  if tex then
    b.icon:SetTexture(tex)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.icon:Show()
  else
    b.icon:SetTexture(nil)
    b.icon:Hide()
  end

  if type(GetActionCooldown) == 'function' and b.cooldown then
    local start, duration, enable = GetActionCooldown(slot)
    if start and duration and duration > 0 and enable == 1 then
      b.cooldown:SetCooldown(start, duration)
    else
      b.cooldown:Clear()
    end
  end

  if type(GetActionCount) == 'function' and b.count then
    local count = GetActionCount(slot)
    b.count:SetText((count and count > 1) and tostring(count) or '')
  end

  if type(IsUsableAction) == 'function' and b.icon:IsShown() then
    local usable, noMana = IsUsableAction(slot)
    if usable then
      b.icon:SetVertexColor(1, 1, 1)
    elseif noMana then
      b.icon:SetVertexColor(0.45, 0.55, 1.0)
    else
      b.icon:SetVertexColor(0.45, 0.45, 0.45)
    end
  end
end

function A:UpdateAllButtons()
  for barIndex = 1, self.BAR_COUNT do
    local f = self.frames[barIndex]
    if f and f:IsShown() and f.buttons then
      for _, b in ipairs(f.buttons) do
        if b:IsShown() then
          UpdateButtonVisual(b)
        end
      end
    end
  end
  self:UpdateStanceButtons()
end

-- ============================================================================
-- STANCE / SHAPESHIFT BAR
-- ============================================================================
function A:UpdateStanceButtons()
  local f = self.stanceFrame
  if not f or not f.buttons then return end
  local numForms = (type(GetNumShapeshiftForms) == 'function' and GetNumShapeshiftForms()) or 0

  for i = 1, self.MAX_STANCE_BUTTONS do
    local b = f.buttons[i]
    if i <= numForms and type(GetShapeshiftFormInfo) == 'function' then
      local texture, isActive, isCastable, spellID = GetShapeshiftFormInfo(i)
      UpdateButtonHotkey(b)

      if texture then
        b.icon:SetTexture(texture)
        b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        b.icon:SetVertexColor(isCastable and 1 or 0.45, isCastable and 1 or 0.45, isCastable and 1 or 0.45)
        b.icon:Show()
      else
        b.icon:Hide()
      end

      if not combat() and spellID then
        local spellName = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID))
          or (type(GetSpellInfo) == 'function' and GetSpellInfo(spellID))
        if spellName then
          b:SetAttribute('type', 'spell')
          b:SetAttribute('spell', spellName)
        end
      end

      if type(GetShapeshiftFormCooldown) == 'function' and b.cooldown then
        local start, duration, enable = GetShapeshiftFormCooldown(i)
        if start and duration and duration > 0 and enable == 1 then
          b.cooldown:SetCooldown(start, duration)
        else
          b.cooldown:Clear()
        end
      end

      if ns.ApplyBorder then
        if isActive then
          ns.ApplyBorder(b, 0.96, 0.80, 0.35, 1.0)
        else
          ns.ApplyBorder(b, 0.45, 0.36, 0.20, 0.90)
        end
      end
    end
  end
end

function A:BuildStanceBar()
  local s = self:GetStanceConfig()
  if not moduleEnabled() or not s.enabled then return false end
  if self.stanceFrame then return true end
  if combat() then return false end

  local f = CreateFrame('Frame', 'ArmoryPrototypeStanceBar', UIParent)
  f:SetPoint('BOTTOM', UIParent, 'BOTTOM', 0, 192)
  f:SetFrameStrata('MEDIUM')
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f.buttons = {}

  for i = 1, self.MAX_STANCE_BUTTONS do
    local b = CreateFrame('CheckButton', 'ArmoryPrototypeStanceButton' .. i, f, 'SecureActionButtonTemplate')
    b.isStance = true
    b.buttonIndex = i
    b:SetAttribute('type', 'macro')
    b:SetAttribute('macrotext', '/click StanceButton' .. i)
    b:RegisterForClicks('AnyUp', 'AnyDown')
    b:SetSize(32, 32)

    local bg = b:CreateTexture(nil, 'BACKGROUND')
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.07, 0.09, 0.92)
    if ns.ApplyBorder then
      ns.ApplyBorder(b, 0.45, 0.36, 0.20, 0.90)
    end

    local icon = b:CreateTexture(nil, 'ARTWORK')
    icon:SetPoint('TOPLEFT', 2, -2)
    icon:SetPoint('BOTTOMRIGHT', -2, 2)
    b.icon = icon

    local cd = CreateFrame('Cooldown', nil, b, 'CooldownFrameTemplate')
    cd:SetAllPoints(icon)
    b.cooldown = cd

    local hotkey = b:CreateFontString(nil, 'OVERLAY', 'NumberFontNormalSmallGray')
    hotkey:SetPoint('TOPRIGHT', -2, -2)
    hotkey:SetJustifyH('RIGHT')
    hotkey:SetTextColor(0.92, 0.90, 0.84, 0.95)
    b.hotkey = hotkey

    local hl = b:CreateTexture(nil, 'HIGHLIGHT')
    hl:SetAllPoints(icon)
    hl:SetColorTexture(1, 0.85, 0.45, 0.20)

    b:SetScript('OnEnter', function(selfBtn)
      if GameTooltip and GameTooltip.SetShapeshift then
        GameTooltip:SetOwner(selfBtn, 'ANCHOR_RIGHT')
        GameTooltip:SetShapeshift(selfBtn.buttonIndex)
        GameTooltip:Show()
      end
    end)
    b:SetScript('OnLeave', function()
      if GameTooltip then GameTooltip:Hide() end
    end)

    f.buttons[i] = b
  end

  self.stanceFrame = f
  self:RefreshStanceBar()
  if ns.LayoutManager then
    ns.LayoutManager:Register('StanceBar', f)
  end
  return true
end

function A:RefreshStanceBar()
  local f = self.stanceFrame
  if not moduleEnabled() then
    if f and not combat() then f:Hide() end
    return false
  end
  if not f or combat() then return false end

  local s = self:GetStanceConfig()
  local numForms = (type(GetNumShapeshiftForms) == 'function' and GetNumShapeshiftForms()) or 0
  local count = math.max(1, numForms)
  local per = math.max(1, math.min(count, tonumber(s.perRow) or 10))
  local gap = math.max(0, math.min(20, tonumber(s.spacing) or 4))
  local rows = math.ceil(count / per)

  f:SetSize(per * (32 + gap) - gap, rows * (32 + gap) - gap)
  f:SetScale(math.max(0.5, math.min(1.5, tonumber(s.scale) or 1)))

  for i, b in ipairs(f.buttons) do
    b:ClearAllPoints()
    b:SetPoint('TOPLEFT', f, 'TOPLEFT', ((i - 1) % per) * (32 + gap), -math.floor((i - 1) / per) * (32 + gap))
    b:SetShown(i <= numForms)
  end

  self:UpdateStanceButtons()
  f:SetShown(s.enabled == true and numForms > 0)
  if ns.LayoutEditor and ns.LayoutEditor.active then
    ns.LayoutEditor:Refresh()
  end
  return true
end

function A:SetStanceOption(key, value)
  if not moduleEnabled() then
    return false, 'Enable Action Bars in Modules and reload first.'
  end
  if combat() then
    return false, 'Unavailable in combat.'
  end
  local s = self:GetStanceConfig()
  if key == 'enabled' then
    s.enabled = value == true
  elseif key == 'perRow' or key == 'spacing' or key == 'scale' then
    if type(value) ~= 'number' then return false end
    s[key] = value
  else
    return false
  end
  if s.enabled then
    self:BuildStanceBar()
  end
  self:RefreshStanceBar()
  return true
end

function A:ResetStanceBar()
  if combat() then return false end
  local s = self:GetStanceConfig()
  local def = DefaultStanceConfig()
  for k, v in pairs(def) do
    s[k] = v
  end
  self:RefreshStanceBar()
  return true
end

-- ============================================================================
-- ACTION BARS 1-8
-- ============================================================================
local function GetBar1PageConditions()
  local vehiclePage = (type(GetVehicleBarIndex) == 'function' and GetVehicleBarIndex()) or 12
  local overridePage = (type(GetOverrideBarIndex) == 'function' and GetOverrideBarIndex()) or 14
  local tempPage = (type(GetTempShapeshiftBarIndex) == 'function' and GetTempShapeshiftBarIndex()) or 13
  return ('[overridebar] %d; [shapeshift] %d; [vehicleui] %d; [possessbar] %d; [bonusbar:5] 11; [bonusbar:4] 10; [bonusbar:3] 9; [bonusbar:2] 8; [bonusbar:1] 7; [bar:2] 2; [bar:3] 3; [bar:4] 4; [bar:5] 5; [bar:6] 6; 1')
    :format(overridePage, tempPage, vehiclePage, vehiclePage)
end

function A:BuildBar(barIndex)
  barIndex = math.max(1, math.min(self.BAR_COUNT, tonumber(barIndex) or 1))
  local s = self:GetBarConfig(barIndex)
  if not moduleEnabled() or not s.enabled then return false end
  if self.frames[barIndex] then return true end
  if combat() then return false end

  local template = (barIndex == 1) and 'SecureHandlerStateTemplate' or nil
  local f = CreateFrame('Frame', 'ArmoryPrototypeActionBar' .. barIndex, UIParent, template)
  f:SetPoint('BOTTOM', UIParent, 'BOTTOM', 0, 140 + ((barIndex - 1) * 46))
  f:SetFrameStrata('MEDIUM')
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f.barIndex = barIndex
  f.buttons = {}

  local slotOffset = (barIndex - 1) * 12

  for i = 1, 12 do
    local slotID = slotOffset + i
    local b = CreateFrame('CheckButton', 'ArmoryPrototypeBar' .. barIndex .. 'Button' .. i, f, 'SecureActionButtonTemplate')
    b.barIndex = barIndex
    b.buttonIndex = i
    b.slotID = slotID
    b:SetAttribute('type', 'action')
    b:SetAttribute('action', slotID)
    b:RegisterForClicks('AnyUp', 'AnyDown')
    b:SetSize(36, 36)

    if barIndex == 1 then
      f:SetFrameRef('button' .. i, b)
    end

    local bg = b:CreateTexture(nil, 'BACKGROUND')
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.07, 0.09, 0.92)
    if ns.ApplyBorder then
      ns.ApplyBorder(b, 0.45, 0.36, 0.20, 0.90)
    end

    local icon = b:CreateTexture(nil, 'ARTWORK')
    icon:SetPoint('TOPLEFT', 2, -2)
    icon:SetPoint('BOTTOMRIGHT', -2, 2)
    b.icon = icon

    local cd = CreateFrame('Cooldown', nil, b, 'CooldownFrameTemplate')
    cd:SetAllPoints(icon)
    b.cooldown = cd

    local count = b:CreateFontString(nil, 'OVERLAY', 'NumberFontNormal')
    count:SetPoint('BOTTOMRIGHT', -2, 2)
    b.count = count

    local hotkey = b:CreateFontString(nil, 'OVERLAY', 'NumberFontNormalSmallGray')
    hotkey:SetPoint('TOPRIGHT', -2, -2)
    hotkey:SetJustifyH('RIGHT')
    hotkey:SetTextColor(0.92, 0.90, 0.84, 0.95)
    b.hotkey = hotkey

    local hl = b:CreateTexture(nil, 'HIGHLIGHT')
    hl:SetAllPoints(icon)
    hl:SetColorTexture(1, 0.85, 0.45, 0.20)

    -- Show visual feedback when the action button is pressed.
    local pushed = b:CreateTexture(nil, 'ARTWORK')
    pushed:SetAllPoints(icon)
    pushed:SetColorTexture(0.15, 0.15, 0.15, 0.45)

b:SetPushedTexture(pushed)
    
    b:SetScript('OnAttributeChanged', function(selfBtn, name)
      if name == 'action' then
        UpdateButtonVisual(selfBtn)
      end
    end)

    b:SetScript('OnEnter', function(selfBtn)
      if GameTooltip and GameTooltip.SetAction then
        GameTooltip:SetOwner(selfBtn, 'ANCHOR_RIGHT')
        GameTooltip:SetAction(GetActiveSlot(selfBtn))
        GameTooltip:Show()
      end
    end)
    b:SetScript('OnLeave', function()
      if GameTooltip then GameTooltip:Hide() end
    end)

    f.buttons[i] = b
  end

  if barIndex == 1 and type(RegisterStateDriver) == 'function' then
    f:SetAttribute('_onstate-page', [[
      local page = tonumber(newstate) or 1
      for i = 1, 12 do
        local btn = self:GetFrameRef('button' .. i)
        if btn then
          btn:SetAttribute('action', ((page - 1) * 12) + i)
        end
      end
    ]])
    RegisterStateDriver(f, 'page', GetBar1PageConditions())
  end

  self.frames[barIndex] = f
  if barIndex == 1 then
    self.frame = f
  end

  self:RefreshBar(barIndex)
  if ns.LayoutManager then
    ns.LayoutManager:Register('ActionBar' .. barIndex, f)
  end
  return true
end

function A:RefreshBar(barIndex)
  barIndex = math.max(1, math.min(self.BAR_COUNT, tonumber(barIndex) or 1))
  local f = self.frames[barIndex]
  if not moduleEnabled() then
    if f and not combat() then f:Hide() end
    return false
  end
  if not f or combat() then return false end

  local s = self:GetBarConfig(barIndex)
  local count = math.max(1, math.min(12, tonumber(s.buttons) or 12))
  local per = math.max(1, math.min(count, tonumber(s.perRow) or 12))
  local gap = math.max(0, math.min(20, tonumber(s.spacing) or 4))
  local rows = math.ceil(count / per)

  f:SetSize(per * (36 + gap) - gap, rows * (36 + gap) - gap)
  f:SetScale(math.max(0.5, math.min(1.5, tonumber(s.scale) or 1)))

  for i, b in ipairs(f.buttons) do
    b:ClearAllPoints()
    b:SetPoint('TOPLEFT', f, 'TOPLEFT', ((i - 1) % per) * (36 + gap), -math.floor((i - 1) / per) * (36 + gap))
    b:SetShown(i <= count)
    if i <= count then
      UpdateButtonVisual(b)
    end
  end

  f:SetShown(s.enabled == true)
  if ns.LayoutEditor and ns.LayoutEditor.active then
    ns.LayoutEditor:Refresh()
  end
  return true
end

function A:Initialize()
  self:ApplyBlizzardBarVisibility()
  if not moduleEnabled() then return false end
  for barIndex = 1, self.BAR_COUNT do
    if self:GetBarConfig(barIndex).enabled then
      self:BuildBar(barIndex)
    end
  end
  if self:GetStanceConfig().enabled then
    self:BuildStanceBar()
  end
  return true
end

function A:Refresh()
  self:ApplyBlizzardBarVisibility()
  for barIndex = 1, self.BAR_COUNT do
    if self:GetBarConfig(barIndex).enabled and not self.frames[barIndex] then
      self:BuildBar(barIndex)
    else
      self:RefreshBar(barIndex)
    end
  end
  if self:GetStanceConfig().enabled and not self.stanceFrame then
    self:BuildStanceBar()
  else
    self:RefreshStanceBar()
  end
  return true
end

function A:SetOption(barIndex, key, value)
  if not moduleEnabled() then
    return false, 'Enable Action Bars in Modules and reload first.'
  end
  if combat() then
    return false, 'Unavailable in combat.'
  end

  if type(barIndex) == 'string' then
    value = key
    key = barIndex
    barIndex = 1
  end

  barIndex = math.max(1, math.min(self.BAR_COUNT, tonumber(barIndex) or 1))
  local s = self:GetBarConfig(barIndex)

  if key == 'enabled' then
    s.enabled = value == true
  elseif key == 'buttons' or key == 'perRow' or key == 'spacing' or key == 'scale' then
    if type(value) ~= 'number' then return false end
    s[key] = value
  else
    return false
  end

  if s.enabled then
    self:BuildBar(barIndex)
  end
  self:RefreshBar(barIndex)
  return true
end

function A:ResetBar(barIndex)
  if combat() then return false end
  barIndex = math.max(1, math.min(self.BAR_COUNT, tonumber(barIndex) or 1))
  local s = self:GetBarConfig(barIndex)
  local def = DefaultBarConfig()
  for k, v in pairs(def) do
    s[k] = v
  end
  self:RefreshBar(barIndex)
  return true
end

local events = CreateFrame('Frame')
events:RegisterEvent('PLAYER_LOGIN')
events:RegisterEvent('PLAYER_ENTERING_WORLD')
events:RegisterEvent('PLAYER_REGEN_ENABLED')
events:RegisterEvent('UPDATE_BINDINGS')
events:RegisterEvent('ACTIONBAR_SLOT_CHANGED')
events:RegisterEvent('ACTIONBAR_UPDATE_STATE')
events:RegisterEvent('ACTIONBAR_UPDATE_COOLDOWN')
events:RegisterEvent('ACTIONBAR_UPDATE_USABLE')
events:RegisterEvent('ACTIONBAR_PAGE_CHANGED')
events:RegisterEvent('UPDATE_BONUS_ACTIONBAR')
events:RegisterEvent('UPDATE_SHAPESHIFT_FORM')
events:RegisterEvent('UPDATE_SHAPESHIFT_FORMS')
events:RegisterEvent('UPDATE_SHAPESHIFT_USABLE')
events:RegisterEvent('UPDATE_SHAPESHIFT_COOLDOWN')
events:RegisterEvent('UPDATE_OVERRIDE_ACTIONBAR')
events:RegisterEvent('UPDATE_VEHICLE_ACTIONBAR')
events:SetScript('OnEvent', function(_, event)
  if event == 'PLAYER_LOGIN' or event == 'PLAYER_ENTERING_WORLD' then
    A:Initialize()
    A:UpdateAllButtons()
  elseif event == 'PLAYER_REGEN_ENABLED' and pendingBlizzUpdate then
    pendingBlizzUpdate = false
    A:ApplyBlizzardBarVisibility()
  elseif event == 'UPDATE_SHAPESHIFT_FORMS' then
    A:RefreshStanceBar()
  elseif event == 'UPDATE_SHAPESHIFT_FORM' or event == 'UPDATE_SHAPESHIFT_USABLE' or event == 'UPDATE_SHAPESHIFT_COOLDOWN' then
    A:UpdateStanceButtons()
    A:UpdateAllButtons()
  else
    A:UpdateAllButtons()
  end
end)
