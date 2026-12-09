-- ============================================================================
-- ARMORY PROTOTYPE: GAME MENU BUTTON
-- Adds a settings icon to Blizzard's Escape menu.
--
-- Does not resize, replace, or reposition Blizzard's menu.
-- Uses the existing Armory Settings window.
-- ============================================================================

local addonName, ns = ...

function ns.BuildGameMenuButton()
  if ns.gameMenuButton or not GameMenuFrame then
    return
  end

  local button = CreateFrame(
    'Button',
    'ArmoryPrototypeGameMenuButton',
    GameMenuFrame
  )

  button:SetSize(44, 44)
  button:SetPoint('TOPLEFT', GameMenuFrame, 'TOPRIGHT', 6, -24)

  local icon = button:CreateTexture(nil, 'ARTWORK')
  icon:SetAllPoints()
  icon:SetTexture('Interface\\AddOns\\ArmoryPrototype\\Icon')

  local highlight = button:CreateTexture(nil, 'HIGHLIGHT')
  highlight:SetAllPoints()
  highlight:SetColorTexture(1, 0.82, 0.45, 0.20)

  button:SetScript('OnEnter', function(self)
    GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')
    GameTooltip:AddLine('Armory Prototype', 1, 0.82, 0.45)
    GameTooltip:AddLine('Open Addon Settings', 1, 1, 1)
    GameTooltip:Show()
  end)

  button:SetScript('OnLeave', function()
    GameTooltip:Hide()
  end)

  button:SetScript('OnClick', function()
    if GameMenuFrame and GameMenuFrame:IsShown() and not InCombatLockdown() then
      HideUIPanel(GameMenuFrame)
    end
    if ns.OpenSettings then
      ns.OpenSettings()
    end
  end)

  local function UpdateVisibility()
    local enabled = ns.GetSetting and ns.GetSetting('showGameMenu')
    button:SetShown(enabled ~= false)
  end

  GameMenuFrame:HookScript('OnShow', UpdateVisibility)
  UpdateVisibility()

  ns.gameMenuButton = button
end
