local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('UI.Widgets', 1, function(_, dependencies)
 return {
  CreateFactory = function(_, parent, register)
   local locked, reason = dependencies.Combat:IsLockedDown()
   if locked ~= false then return nil, reason or 'combat lockdown' end
   if not ns.SettingsControls or type(ns.SettingsControls.CreateFactory) ~= 'function' then
    return nil, 'Armory settings controls unavailable'
   end
   if not parent then return nil, 'parent required' end
   local factory = ns.SettingsControls.CreateFactory(parent, register)
   local guarded = {}
   for name, operation in pairs(factory) do
    local invoke = operation
    guarded[name] = function(...)
     local blocked, why = dependencies.Combat:IsLockedDown()
     if blocked ~= false then return nil, why or 'combat lockdown' end
     return invoke(...)
    end
   end
   return guarded
  end,
  CreateLabel = function(_, parent, text, size)
   local locked, reason = dependencies.Combat:IsLockedDown()
   if locked ~= false then return nil, reason or 'combat lockdown' end
   if not ns.SettingsControls or type(ns.SettingsControls.Label) ~= 'function' then return nil, 'Armory label unavailable' end
   if not parent then return nil, 'parent required' end
   return ns.SettingsControls.Label(parent, text, size)
  end,
  CreateSearchField = function(_, parent, callback)
   local locked, reason = dependencies.Combat:IsLockedDown()
   if locked ~= false then return nil, reason or 'combat lockdown' end
   if not parent or type(CreateFrame) ~= 'function' or (callback ~= nil and type(callback) ~= 'function') then
    return nil, 'search field unavailable'
   end
   local field = CreateFrame('EditBox', nil, parent, 'InputBoxTemplate')
   field:SetAutoFocus(false)
   if callback then field:SetScript('OnTextChanged', callback) end
   return field
  end,
  CreateProgressBar = function(_, parent, texture)
   local locked, reason = dependencies.Combat:IsLockedDown()
   if locked ~= false then return nil, reason or 'combat lockdown' end
   if not parent or type(CreateFrame) ~= 'function' or type(texture) ~= 'string' or texture == '' then
    return nil, 'progress bar unavailable'
   end
   local bar = CreateFrame('StatusBar', nil, parent)
   bar:SetStatusBarTexture(texture)
   bar:SetMinMaxValues(0, 1)
   bar:SetValue(0)
   return bar
  end,
  CreateStatusIndicator = function(self, parent, text, size)
   return self:CreateLabel(parent, text, size)
  end,
 }
end, {'Combat'})
if not ok then error(err) end
