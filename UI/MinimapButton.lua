-- Extracted from original working source.
local addonName, ns = ...

-- ============================================================================
-- 7C. MINIMAP BUTTON & SLASH COMMAND SHORTCUT MENU
-- ============================================================================

ns.minimapBtn = nil
-- Positions the button along the circular border of the Minimap using a saved angle (in degrees)
function ns.UpdateMinimapButtonPosition()
  if not ns.minimapBtn or not Minimap then return end
  local angleDeg = (ArmoryPrototypeDB and ArmoryPrototypeDB.minimapAngle) or 220
  local rad = math.rad(angleDeg)
  local radius = (Minimap:GetWidth() / 2) + 8
  local x = math.cos(rad) * radius
  local y = math.sin(rad) * radius
  ns.minimapBtn:ClearAllPoints()
  ns.minimapBtn:SetPoint('CENTER', Minimap, 'CENTER', x, y)
end

-- Opens a clean Blizzard context menu with all slash-command actions
function ns.OpenCommandMenu(owner)
  if type(MenuUtil) == 'table' and type(MenuUtil.CreateContextMenu) == 'function' then
    MenuUtil.CreateContextMenu(owner, function(_, rootDescription)
      rootDescription:CreateTitle('Armory Prototype')

      rootDescription:CreateButton('Armory Settings', function()
        if ns.OpenSettings then ns.OpenSettings() end
      end)

      rootDescription:CreateButton('Layout Editor', function()
        if ns.LayoutEditor and ns.LayoutEditor.Open then ns.LayoutEditor:Open() end
      end)
      local whispers = rootDescription:CreateButton('Whispers', function()
        if ns.WhisperWindow and ns.WhisperWindow.Toggle then ns.WhisperWindow:Toggle() end
      end)
      if whispers and whispers.CreateButton and ns.WhisperManager then
        whispers:CreateButton('Combined Window', function()
          if ns.WhisperWindow and ns.WhisperWindow.OpenCombined then ns.WhisperWindow:OpenCombined() end
        end)
        for _, conv in ipairs(ns.WhisperManager:GetConversations() or {}) do
          local key, name = conv.key, conv.name
          if type(key) == 'string' then
            whispers:CreateButton(tostring(name or key), function()
              if ns.WhisperWindow and ns.WhisperWindow.OpenConversation then
                ns.WhisperWindow:OpenConversation(key)
              end
            end)
          end
        end
      end

    end)
else
    -- ========================================================
    -- MINIMAP MENU FALLBACK
    -- Open Settings if Blizzard's context menu API is unavailable.
    -- The character sheet remains hotkey-only.
    -- ========================================================

    if ns.OpenSettings then
        ns.OpenSettings()
    end
end
end

-- Respect the saved preference without hiding Blizzard's minimap.
-- This can also be called when a future Settings toggle changes.
function ns.UpdateMinimapButtonVisibility()
    if not ns.minimapBtn then return end
    local visible = true
    if ns.GetSetting then
        visible = ns.GetSetting('showMinimap') ~= false
    elseif ArmoryPrototypeDB and ArmoryPrototypeDB.settings then
        visible = ArmoryPrototypeDB.settings.showMinimap ~= false
    end
    ns.minimapBtn:SetShown(visible)
end

-- Builds the draggable circular Minimap button
function ns.BuildMinimapButton()
  if ns.minimapBtn or not Minimap then return end

  ns.minimapBtn = CreateFrame('Button', 'ArmoryPrototypeMinimapButton', Minimap)
  ns.minimapBtn:SetSize(31, 31)
  ns.minimapBtn:SetFrameStrata('MEDIUM')
  ns.minimapBtn:SetFrameLevel(8)
  ns.minimapBtn:RegisterForClicks('LeftButtonUp', 'RightButtonUp')
  ns.minimapBtn:RegisterForDrag('LeftButton')
  ns.minimapBtn:SetHighlightTexture('Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight')

  -- Standard circular minimap border ring
  local overlay = ns.minimapBtn:CreateTexture(nil, 'OVERLAY')
  overlay:SetSize(53, 53)
  overlay:SetTexture('Interface\\Minimap\\MiniMap-TrackingBorder')
  overlay:SetPoint('TOPLEFT')

  -- Circular icon art inside the ring
  local icon = ns.minimapBtn:CreateTexture(nil, 'BACKGROUND')
  icon:SetSize(20, 20)
  icon:SetTexture('Interface\\AddOns\\ArmoryPrototype\\Icon')
  icon:SetPoint('CENTER', 0, 1)
  if icon.AddMaskTexture then
    local mask = ns.minimapBtn:CreateMaskTexture()
    mask:SetTexture('Interface\\CharacterFrame\\TempPortraitAlphaMask', 'CLAMPTOBLACKADDITIVE', 'CLAMPTOBLACKADDITIVE')
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
  end

  -- Drag around the Minimap rim and save angle
  ns.minimapBtn:SetScript('OnDragStart', function(self)
    self:SetScript('OnUpdate', function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local scale = Minimap:GetEffectiveScale()
      cx, cy = cx / scale, cy / scale
      local angleDeg = math.deg(math.atan2(cy - my, cx - mx))
      ArmoryPrototypeDB = ArmoryPrototypeDB or {}
      ArmoryPrototypeDB.minimapAngle = angleDeg
      ns.UpdateMinimapButtonPosition()
    end)
  end)

  ns.minimapBtn:SetScript('OnDragStop', function(self)
    self:SetScript('OnUpdate', nil)
  end)

  -- Open the addon shortcut menu when the minimap icon is clicked.
  -- Character sheet access remains exclusive to Blizzard's assigned hotkey.
  ns.minimapBtn:SetScript('OnClick', function(self, button)
    ns.OpenCommandMenu(self)
  end)

  ns.minimapBtn:SetScript('OnEnter', function(self)
    GameTooltip:SetOwner(self, 'ANCHOR_LEFT')
    GameTooltip:AddLine('Armory Prototype', 0.94, 0.78, 0.47)
    GameTooltip:AddLine('Click: Open shortcut menu', 0.9, 0.9, 0.9)
    GameTooltip:AddLine('Drag: Move around minimap', 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)

  ns.minimapBtn:SetScript('OnLeave', function()
    GameTooltip:Hide()
  end)

  ns.UpdateMinimapButtonPosition()
  ns.UpdateMinimapButtonVisibility()
end
