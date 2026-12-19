local _, ns = ...
local S = ns.Shared4
local lifetimeCreations, created = 0, {}

local ok, err = S:RegisterService('SecureActions', 1, function(_, dependencies)
 local combat = dependencies.Combat
 local buttons, drivers = {}, {}
 local actionTemplate = 'SecureActionButtonTemplate'
 local driverTemplate = 'SecureActionButtonTemplate,SecureHandlerStateTemplate'
 local service = {}
 local function secret(value) return type(issecretvalue) == 'function' and issecretvalue(value) end
 local function canConfigure()
  local locked, reason = combat:IsLockedDown()
  if locked ~= false then return false, reason or 'combat lockdown' end
  return true
 end
 local function validDescriptor(descriptor)
  if secret(descriptor) or type(descriptor) ~= 'table' or secret(descriptor.actionType)
   or secret(descriptor.template) or secret(descriptor.operations) or type(descriptor.operations) ~= 'table'
   or secret(descriptor.operations.initialize) or secret(descriptor.operations.driver) then
   return nil, 'invalid secure button descriptor'
  end
  if (descriptor.actionType ~= 'action' and descriptor.actionType ~= 'spell')
   or (descriptor.template ~= actionTemplate and descriptor.template ~= driverTemplate)
   or descriptor.operations.initialize ~= true
   or (descriptor.operations.driver ~= nil and type(descriptor.operations.driver) ~= 'boolean')
   or (descriptor.operations.driver and descriptor.template ~= driverTemplate) then
   return nil, 'unsupported secure button capability'
  end
  return {actionType = descriptor.actionType, template = descriptor.template,
   driver = descriptor.operations.driver == true}
 end
 local function matches(a, b)
  return a.actionType == b.actionType and a.template == b.template and a.driver == b.driver
 end
 local function uncertainDriver(button)
  for _, driver in ipairs(drivers) do
   if driver.button == button and driver.uncertain then return true end
  end
  return false
 end
 local function eligible(owner, button, operation)
  if secret(owner) or secret(button) or owner == nil then return nil, 'invalid secure button owner' end
  local entry = buttons[button]
  if not entry or entry.owner ~= owner then return nil, 'secure button not registered for owner' end
  if operation == 'driver' and not entry.driver then return nil, 'state driver not permitted' end
  return entry
 end
 function service:CanConfigure() return canConfigure() end
 function service:GetCapabilities()
  return {buttons = type(CreateFrame) == 'function',
   stateDrivers = type(RegisterStateDriver) == 'function' and type(UnregisterStateDriver) == 'function'}
 end
 function service:CreateSecureButton(owner, parent, descriptor)
  local safe, reason = canConfigure()
  if not safe then return nil, reason end
  if secret(owner) or secret(parent) or owner == nil or owner ~= owner or not parent
   or type(CreateFrame) ~= 'function' then return nil, 'secure creation unavailable' end
  local spec, failure = validDescriptor(descriptor)
  if not spec then return nil, failure end
  if lifetimeCreations >= 128 then return nil, 'secure button creation limit reached' end
  local success, button = pcall(CreateFrame, 'Button', nil, parent, spec.template)
  if not success then S:ReportError('secure button creation', button); return nil, S:ErrorText(button) end
  if secret(button) then
   lifetimeCreations = lifetimeCreations + 1
   return nil, 'created button restricted'
  end
  if button == nil then return nil, 'created button unavailable' end
  if type(button) ~= 'table' and type(button) ~= 'userdata' then return nil, 'created button unavailable' end
  lifetimeCreations = lifetimeCreations + 1
  spec.owner = owner
  created[button] = spec
  local inspected, protected = pcall(function()
   if type(button.IsProtected) ~= 'function' or type(button.SetAttribute) ~= 'function' then return false end
   return button:IsProtected()
  end)
  if not inspected then
   S:ReportError('secure button inspection', protected)
   return nil, S:ErrorText(protected)
  end
  if secret(protected) then return nil, 'created button protection restricted' end
  if protected ~= true and protected ~= 1 then
   return nil, 'created button unavailable'
  end
  spec.validated = true
  return button
 end
 function service:RegisterSecureButton(owner, button, descriptor)
  local safe, reason = canConfigure()
  if not safe then return false, reason end
  if secret(owner) or secret(button) or owner == nil then return false, 'invalid secure button owner' end
  local original = created[button]
  if not original or original.owner ~= owner or not original.validated or original.retired then
   return false, 'controlled secure creation required'
  end
  if buttons[button] then return false, 'secure button already registered' end
  local spec, failure = validDescriptor(descriptor)
  if not spec then return false, failure end
  if not matches(original, spec) then return false, 'secure button descriptor mismatch' end
  spec.owner, spec.state = owner, 'REGISTERED'
  buttons[button] = spec
  return true
 end
 function service:GetSecureButtonStatus(button)
  if secret(button) then return nil, 'restricted secure button' end
  local entry = buttons[button]
  if not entry then return {registered = false} end
  local count, uncertain, driverError = 0, false, nil
  for _, driver in ipairs(drivers) do
   if driver.button == button then
    count = count + 1
    if driver.uncertain then uncertain, driverError = true, driver.error end
   end
  end
  local state = uncertain and 'FAILED' or entry.state
  return {registered = true, owner = entry.owner, actionType = entry.actionType,
   template = entry.template, driverAllowed = entry.driver, state = state,
   configured = state == 'READY', failed = state == 'FAILED',
   error = entry.error or driverError, restored = entry.restored, driverCount = count, driverUncertain = uncertain}
 end
 local function setAttribute(button, key, value)
  local safe, reason = canConfigure()
  if not safe then return false, reason end
  local success, failure = pcall(function() button:SetAttribute(key, value) end)
  if not success then
   S:ReportError('secure button attribute', failure)
   return false, S:ErrorText(failure)
  end
  return true
 end
 local function configure(button, entry, key, value, actionType)
  local previous = entry.known
  local success, failure = setAttribute(button, key, value)
  if success then success, failure = setAttribute(button, 'type', actionType) end
  if success then
   entry.known, entry.state, entry.error, entry.restored = value, 'READY', nil, nil
   return true
  end
  entry.state, entry.error, entry.restored, entry.known = 'FAILED', failure, false, nil
  if previous ~= nil then
   local cleared = setAttribute(button, 'type', nil)
   local restoredValue = cleared and setAttribute(button, key, previous)
   local restoredType = restoredValue and setAttribute(button, 'type', actionType)
   if restoredType then
    entry.known, entry.restored = previous, true
   end
  end
  return false, failure
 end
 function service:InitializeButton(owner, button, actionType, action)
  local safe, reason = canConfigure()
  if not safe then return false, reason end
  if secret(actionType) or secret(action) then return false, 'restricted action' end
  local entry, failure = eligible(owner, button, 'initialize')
  if not entry then return false, failure end
  if entry.actionType ~= 'action' or actionType ~= 'action' or type(action) ~= 'number'
   or action < 1 or action % 1 ~= 0 then return false, 'invalid secure action' end
  if uncertainDriver(button) then return false, 'state driver cleanup required' end
  return configure(button, entry, 'action', action, 'action')
 end
 function service:InitializeSpellButton(owner, button, spellID)
  local safe, reason = canConfigure()
  if not safe then return false, reason end
  if secret(spellID) then return false, 'restricted spell id' end
  local entry, failure = eligible(owner, button, 'initialize')
  if not entry then return false, failure end
  if entry.actionType ~= 'spell' or type(spellID) ~= 'number' or spellID < 1 or spellID % 1 ~= 0 then
   return false, 'invalid secure spell action'
  end
  if uncertainDriver(button) then return false, 'state driver cleanup required' end
  return configure(button, entry, 'spell', spellID, 'spell')
 end
 function service:RegisterDriver(owner, button, state, conditions)
  local safe, reason = canConfigure()
  if not safe then return false, reason end
  if secret(state) or secret(conditions) then return false, 'restricted state driver' end
  local entry, failure = eligible(owner, button, 'driver')
  if not entry then return false, failure end
  if type(state) ~= 'string' or state == '' or type(conditions) ~= 'string'
   or type(RegisterStateDriver) ~= 'function' or type(UnregisterStateDriver) ~= 'function' then
   return false, 'secure state driver unavailable or invalid'
  end
  for _, driver in ipairs(drivers) do
   if driver.button == button and driver.state == state then return false, 'secure state driver already registered' end
  end
  if #drivers >= 128 then return false, 'secure state driver limit reached' end
  local driver = {button = button, state = state, owner = owner, uncertain = true}
  drivers[#drivers + 1] = driver
  local success, errorMessage = pcall(RegisterStateDriver, button, state, conditions)
  if not success then
   driver.error = S:ErrorText(errorMessage)
   S:ReportError('secure state driver', errorMessage)
   return false, driver.error
  end
  driver.uncertain = false
  return true
 end
 function service:UnregisterDriver(owner, button, state)
  local safe, reason = canConfigure()
  if not safe then return false, reason end
  if secret(state) then return false, 'restricted state driver' end
  local entry, failure = eligible(owner, button, 'driver')
  if not entry then return false, failure end
  for i, driver in ipairs(drivers) do
   if driver.button == button and driver.state == state and driver.owner == owner then
    local success, errorMessage = pcall(UnregisterStateDriver, button, state)
    if not success then
     driver.uncertain, driver.error = true, S:ErrorText(errorMessage)
     S:ReportError('secure state driver cleanup', errorMessage)
     return false, driver.error
    end
    table.remove(drivers, i); return true
   end
  end
  return false, 'secure state driver not registered'
 end
 function service:ReleaseSecureButton(owner, button)
  local safe, reason = canConfigure()
  if not safe then return false, reason end
  local entry, failure = eligible(owner, button, 'initialize')
  if not entry then return false, failure end
  for i = #drivers, 1, -1 do
   local driver = drivers[i]
   if driver.button == button then
    local stopped, why = self:UnregisterDriver(owner, button, driver.state)
    if not stopped then return false, why end
   end
  end
  local cleared, errorMessage = setAttribute(button, 'type', nil)
  if cleared then cleared, errorMessage = setAttribute(button, entry.actionType == 'spell' and 'spell' or 'action', nil) end
  if not cleared then
   entry.state, entry.error, entry.restored, entry.known = 'FAILED', errorMessage, false, nil
   return false, errorMessage
  end
  buttons[button] = nil
  return true
 end
 function service:Stop()
  for button, entry in pairs(buttons) do
   local released, reason = self:ReleaseSecureButton(entry.owner, button)
   if not released then return false, reason end
  end
  for _, creation in pairs(created) do creation.retired = true end
  drivers = {}
  return true
 end
 return service
end, {'Combat'})
if not ok then error(err) end
