-- Core dark theme foundation; optional city artwork is supplied by the Art Pack.
local addonName, ns = ...
ns.Theme = { background={0.055,0.065,0.075,0.97}, text={0.93,0.91,0.85} }
local gold = {0.86,0.67,0.32}
local factionColors = { Alliance={0.24,0.49,0.90}, Horde={0.82,0.19,0.19} }

function ns.GetFaction()
  return UnitFactionGroup('player') or 'Neutral'
end

function ns.GetAccentColor()
  local mode = ns.GetSetting('accentMode')
  if mode == 'faction' then return unpack(factionColors[ns.GetFaction()] or gold) end
  if mode == 'custom' then return unpack(ns.GetSetting('customColor') or gold) end
  if mode == 'class' then
    local _, class = UnitClass('player')
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r,c.g,c.b end
  end
  return unpack(gold)
end

function ns.ApplyTheme()
  local r,g,b = ns.GetAccentColor()
  if ns.SettingsControls then ns.SettingsControls.RefreshTheme() end

    -- Update existing Settings artwork only when the applied theme changes.
    if ns.settingsWindow and ns.settingsWindow.themeBackground and ns.ThemeManager then
      local path = ns.ThemeManager:GetTexture('Settings')
      ns.settingsWindow.themeBackground:SetTexture(path)
    end
  -- Apply accent color to Settings Window
  if ns.settingsWindow then
    if ns.settingsWindow.accentLine then ns.settingsWindow.accentLine:SetColorTexture(r,g,b,1) end
    if ns.settingsWindow.title then ns.settingsWindow.title:SetTextColor(r,g,b) end
    if ns.settingsWindow.accentPreview then ns.settingsWindow.accentPreview:SetColorTexture(r,g,b,1) end
  end

  -- Apply accent color to Character Sheet
  if ns.panel then
    if ns.panel.accentBar then ns.panel.accentBar:SetColorTexture(r,g,b,0.85) end
    if ns.panel.title then ns.panel.title:SetTextColor(r,g,b) end
    if ns.panel.ilvl then ns.panel.ilvl:SetTextColor(r,g,b) end
    if ns.panel.factionIcon then
      ns.panel.factionIcon:SetShown(ns.GetSetting('factionEmblem') ~= false)
      ns.UpdateFactionIcon(ns.panel.factionIcon)
    end
  end
end

-- ============================================================
-- CUSTOM FACTION EMBLEMS
-- Automatically loads the correct faction artwork.
-- Uses our custom textures from Textures/Factions.
-- ============================================================

function ns.UpdateFactionIcon(texture)
  if not texture then return end
  local faction = UnitFactionGroup('player')
  local texturePath = 'Interface\\AddOns\\ArmoryPrototype\\Textures\\Factions\\'

  if faction == 'Alliance' then
    texture:SetTexture(texturePath .. 'Alliance.png')
  elseif faction == 'Horde' then
    texture:SetTexture(texturePath .. 'Horde.png')
  else
    texture:SetTexture(nil)
  end
end
