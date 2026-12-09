-- Persistent settings foundation. Existing saved fields are never replaced.
local addonName, ns = ...
local defaults = {
  theme = 'Modern Armory', accentMode = 'class', customColor = {0.85, 0.67, 0.32},
  factionEmblem = true, showMinimap = true, showGameMenu = true,
  settingsPage = 'Appearance', settingsX = 0, settingsY = 0,
  developerMode = false, autoGCEnabled = false,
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
