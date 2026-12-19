-- ============================================================================
-- ARMORY PROTOTYPE: GAME MENU ICON
-- Places your standalone 48x48 addon emblem at the bottom of Blizzard's
-- Escape/Game Menu without a button frame or layout taint.
-- ============================================================================

local addonName, ns = ...

local BUTTON_NAME = 'ArmoryPrototypeGameMenuButton'
local ICON_PATH = 'Interface\\AddOns\\ArmoryPrototype\\Icon'
local ICON_SIZE = 48

local menuButton, hookedGameMenu, queuedGeneration
local positionGeneration = 0
local pendingGameMenu = nil

local function IsEnabled()
  return not ns.GetSetting or ns.GetSetting('showGameMenu') ~= false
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
  if menuButton then menuButton:Hide() end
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

  local lowestButton = nil
  local lowestY = math.huge

  ForEachGameMenuButton(function(btn)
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
