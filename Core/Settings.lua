-- Persistent settings foundation. Existing saved fields are never replaced.
local addonName, ns = ...
local defaults = {
  theme = 'Modern Armory', accentMode = 'class', customColor = {0.85, 0.67, 0.32},
  factionEmblem = true, showMinimap = true, showGameMenu = true,
  settingsPage = 'Appearance', settingsX = 0, settingsY = 0,
  developerMode = false, autoGCEnabled = false,
  qolDurabilityWarning = true, qolInventoryCapacity = true, qolWarningThreshold = 30,
}
function ns.InitSettings()
  ArmoryPrototypeDB = ArmoryPrototypeDB or {}
  ArmoryPrototypeDB.settings = ArmoryPrototypeDB.settings or {}
  local cfg = ArmoryPrototypeDB.settings
  for key, value in pairs(defaults) do
    if cfg[key] == nil then
      if type(value) == 'table' then
        cfg[key] = {unpack(value)}
      else
        cfg[key] = value
      end
    end
  end
  return cfg
end
function ns.GetSetting(key)
  return ns.InitSettings()[key]
end
function ns.SetSetting(key, value)
  local cfg = ns.InitSettings()
  if defaults[key] == nil then return false end
  cfg[key] = value
  if ns.ApplyTheme then ns.ApplyTheme() end
  return true
end

-- Theme selections are staged by ThemeManager; normal settings remain immediate.
-- ApplyPending writes the appearance preferences together and calls ApplyTheme once.

-- Profile integration: provide a copy of known settings without exposing
-- the live SavedVariables table to profile editors.
function ns.GetSettingsSnapshot()
  local src = ns.InitSettings()
  local result = {}
  for key in pairs(defaults) do
    local value = src[key]
    if type(value) == 'table' then
      result[key] = {unpack(value)}
    else
      result[key] = value
    end
  end
  return result
end

-- Apply known profile settings as one batch. Unknown or obsolete keys are
-- ignored; existing settings not supplied by a profile remain unchanged.
function ns.ApplySettingsSnapshot(snapshot)
  if type(snapshot) ~= 'table' then return false end
  local cfg = ns.InitSettings()
  for key, value in pairs(snapshot) do
    if defaults[key] ~= nil and type(value) == type(defaults[key]) then
      if type(value) == 'table' then
        cfg[key] = {unpack(value)}
      else
        cfg[key] = value
      end
    end
  end
  if ns.ApplyTheme then ns.ApplyTheme() end
  return true
end
