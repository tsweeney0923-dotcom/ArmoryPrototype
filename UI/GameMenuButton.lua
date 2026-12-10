-- ============================================================================
-- ARMORY PROTOTYPE: GAME MENU ICON
-- Places your standalone 48x48 addon emblem at the bottom of Blizzard's
-- Escape/Game Menu without a button frame or layout taint.
-- ============================================================================

local addonName, ns = ...

local BUTTON_NAME = 'ArmoryPrototypeGameMenuButton'
local ICON_PATH = 'Interface\\AddOns\\ArmoryPrototype\\Icon'
local ICON_SIZE = 48
local BODY_OFFSET_Y = 26
local EXIT_OFFSET_Y = 26
local HEIGHT_PADDING = 14

local exitLabels = {}
local menuButton, hookedGameMenu, queuedGeneration
local positionGeneration = 0
local pendingGameMenu = nil
local menuLayout = {}
local buttonOffsets = setmetatable({}, { __mode = 'k' })

local function RefreshExitLabels()
  for _, text in ipairs({ LOGOUT, LOG_OUT, EXIT_GAME, RETURN_TO_GAME }) do
    if type(text) == 'string' and text ~= '' then
      exitLabels[text] = true
    end
  end
end

local function IsExitButtonText(text)
  RefreshExitLabels()
  return type(text) == 'string' and exitLabels[text] == true
end

local function IsEnabled()
  return not ns.GetSetting or ns.GetSetting('showGameMenu') ~= false
end

local function GetPointSnapshot(button)
  local point, relativeTo, relativePoint, offsetX, offsetY = button:GetPoint(1)
  if not point then return nil end
  return {
    point = point,
    relativeTo = relativeTo,
    relativePoint = relativePoint,
    offsetX = offsetX or 0,
    offsetY = offsetY or 0,
  }
end

local function IsSamePointWithOffset(current, original, offsetY)
  if not current or not original then return false end
  if current.point ~= original.point or current.relativeTo ~= original.relativeTo or current.relativePoint ~= original.relativePoint then
    return false
  end
  if math.abs((current.offsetX or 0) - (original.offsetX or 0)) > 0.01 then return false end
  return math.abs((current.offsetY or 0) - ((original.offsetY or 0) + offsetY)) <= 0.01
end

local function ApplyButtonOffset(button, offsetY)
  local current = GetPointSnapshot(button)
  if not current then return false end

  local state = buttonOffsets[button]
  local original = state and state.point
  local lastOffset = state and state.offsetY or 0
  if not IsSamePointWithOffset(current, original, lastOffset) then
    original = current
    state = { point = original }
    buttonOffsets[button] = state
  end

  state.offsetY = offsetY
  button:ClearAllPoints()
  button:SetPoint(original.point, original.relativeTo, original.relativePoint, original.offsetX, original.offsetY + offsetY)
  return true
end

local function RestoreButtonOffset(button)
  local state = button and buttonOffsets[button]
  local original = state and state.point
  if not original then return end

  local current = GetPointSnapshot(button)
  local lastOffset = state.offsetY or 0
  if current and IsSamePointWithOffset(current, original, lastOffset) then
    button:ClearAllPoints()
    button:SetPoint(original.point, original.relativeTo, original.relativePoint, original.offsetX, original.offsetY)
  end
  buttonOffsets[button] = nil
end

local function ForEachGameMenuButton(callback)
  local gameMenu = GameMenuFrame
  if not gameMenu then return end
  local pool = gameMenu.buttonPool
  if pool and type(pool.EnumerateActive) == 'function' then
    for button in pool:EnumerateActive() do
      if button and button ~= menuButton and type(button.GetText) == 'function' then
        callback(button)
      end
    end
  end
end

local function GetBaseGameMenuHeight(gameMenu)
  local height = gameMenu:GetHeight() or 0
  if menuLayout.adjustedHeight and math.abs(height - menuLayout.adjustedHeight) <= 0.01 then
    return height - (menuLayout.addedHeight or 0)
  end
  return height
end

local function EnsureButton()
  local gameMenu = GameMenuFrame
  if not gameMenu then return nil end
  if menuButton then return menuButton end

  -- Plain borderless button containing only your standalone 48x48 icon texture
  local btn = CreateFrame('Button', BUTTON_NAME, gameMenu)
  btn:SetSize(ICON_SIZE, ICON_SIZE)

  local icon = btn:CreateTexture(nil, 'ARTWORK')
  icon:SetAllPoints()
  icon:SetTexture(ICON_PATH)
  btn.icon = icon

  local hl = btn:CreateTexture(nil, 'HIGHLIGHT')
  hl:SetAllPoints()
  hl:SetTexture(ICON_PATH)
  hl:SetBlendMode('ADD')
  hl:SetAlpha(0.30)

  btn:SetScript('OnEnter', function(self)
    GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
    GameTooltip:AddLine('Armory Prototype', 1, 0.82, 0.45)
    GameTooltip:AddLine('Click to open Armory Settings', 1, 1, 1)
    GameTooltip:Show()
  end)

  btn:SetScript('OnLeave', function()
    GameTooltip:Hide()
  end)

  btn:SetScript('OnClick', function()
    if GameMenuFrame and GameMenuFrame:IsShown() and not InCombatLockdown() then
      if type(HideUIPanel) == 'function' then
        HideUIPanel(GameMenuFrame)
      else
        GameMenuFrame:Hide()
      end
    end
    if ns.OpenSettings then
      ns.OpenSettings()
    end
  end)

  btn:Hide()
  menuButton = btn
  ns.gameMenuButton = btn
  return btn
end

local function RestoreGameMenuLayout()
  local gameMenu = GameMenuFrame
  if not gameMenu or InCombatLockdown() then return end

  local baseHeight = GetBaseGameMenuHeight(gameMenu)
  ForEachGameMenuButton(RestoreButtonOffset)
  if menuButton then menuButton:Hide() end
  if menuLayout.adjustedHeight then
    gameMenu:SetHeight(baseHeight)
    menuLayout.adjustedHeight = nil
    menuLayout.addedHeight = nil
  end
end

local function PositionGameMenuButton()
  local gameMenu = GameMenuFrame
  if not gameMenu then return end
  if InCombatLockdown() then
    pendingGameMenu = gameMenu
    if menuButton and not menuButton:IsProtected() then menuButton:Hide() end
    return
  end

  if not IsEnabled() then
    RestoreGameMenuLayout()
    return
  end

  local button = EnsureButton()
  if not button then return end

  local baseHeight = GetBaseGameMenuHeight(gameMenu)
  local lowestButton = nil
  local lowestY = math.huge

  ForEachGameMenuButton(function(btn)
    local text = btn:GetText()
    if type(text) ~= 'string' or text == '' then return end
    if IsExitButtonText(text) then
      ApplyButtonOffset(btn, EXIT_OFFSET_Y)
    else
      ApplyButtonOffset(btn, BODY_OFFSET_Y)
    end

    local bottom = btn:GetBottom()
    if bottom and bottom < lowestY then
      lowestY = bottom
      lowestButton = btn
    end
  end)

  if not lowestButton then
    button:Hide()
    return
  end

  button:SetSize(ICON_SIZE, ICON_SIZE)
  button:ClearAllPoints()
  button:SetPoint('TOP', lowestButton, 'BOTTOM', 0, -6)
  button:Show()

  local addedHeight = ICON_SIZE + HEIGHT_PADDING
  local adjustedHeight = baseHeight + addedHeight
  menuLayout.addedHeight = addedHeight
  menuLayout.adjustedHeight = adjustedHeight
  gameMenu:SetHeight(adjustedHeight)
end

local function QueuePositionGameMenuButton()
  if queuedGeneration == positionGeneration then return end
  local generation = positionGeneration
  if C_Timer and type(C_Timer.After) == 'function' then
    queuedGeneration = generation
    C_Timer.After(0, function()
      if queuedGeneration == generation then queuedGeneration = nil end
      if generation == positionGeneration then PositionGameMenuButton() end
    end)
  else
    PositionGameMenuButton()
  end
end

function ns.BuildGameMenuButton()
  local gameMenu = GameMenuFrame
  if not gameMenu or hookedGameMenu == gameMenu then return end

  if not InCombatLockdown() then EnsureButton() end
  gameMenu:HookScript('OnShow', function()
    positionGeneration = positionGeneration + 1
    QueuePositionGameMenuButton()
  end)
  if gameMenu.Layout then
    hooksecurefunc(gameMenu, 'Layout', function()
      positionGeneration = positionGeneration + 1
      QueuePositionGameMenuButton()
    end)
  elseif gameMenu.InitButtons then
    hooksecurefunc(gameMenu, 'InitButtons', function()
      positionGeneration = positionGeneration + 1
      QueuePositionGameMenuButton()
    end)
  end
  hookedGameMenu = gameMenu
end

local combatFrame = CreateFrame('Frame')
combatFrame:RegisterEvent('PLAYER_REGEN_ENABLED')
combatFrame:SetScript('OnEvent', function()
  if pendingGameMenu then
    pendingGameMenu = nil
    positionGeneration = positionGeneration + 1
    if GameMenuFrame and GameMenuFrame:IsShown() then
      PositionGameMenuButton()
    end
  end
end)
