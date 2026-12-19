local _, ns = ...
local S = ns.Shared4

local ok, err = S:RegisterService('Combat', 1, function()
 local pending, count, sequence, frame = {}, 0, 0, nil
 local service = {}
 local function secret(value) return type(issecretvalue) == 'function' and issecretvalue(value) end
 function service:IsLockedDown()
  if type(InCombatLockdown) ~= 'function' then return nil, 'combat API unavailable' end
  local value = InCombatLockdown()
  if type(issecretvalue) == 'function' and issecretvalue(value) then return nil, 'combat state restricted' end
  return not not value
 end
 local function remove(owner, key)
  local entries = pending[owner]
  if not entries or not entries[key] then return false end
  entries[key] = nil; count = count - 1
  if not next(entries) then pending[owner] = nil end
  if count == 0 and frame then frame:UnregisterEvent('PLAYER_REGEN_ENABLED') end
  return true
 end
 local function flush()
  local list = {}
  for owner, entries in pairs(pending) do
   for key, entry in pairs(entries) do
    list[#list + 1] = {owner = owner, key = key, entry = entry}
   end
  end
  table.sort(list, function(a, b) return a.entry.sequence < b.entry.sequence end)
  for _, item in ipairs(list) do
   local locked = service:IsLockedDown()
   if locked ~= false then return end
   local current = pending[item.owner] and pending[item.owner][item.key]
   if current == item.entry then
    remove(item.owner, item.key)
    local success, failure = pcall(item.entry.callback)
    if not success then S:ReportError('combat deferred operation', failure) end
   end
  end
 end
 function service:RunWhenSafe(owner, key, callback)
  if secret(owner) or secret(key) or secret(callback) then return false, 'restricted protected operation' end
  if owner == nil or type(key) ~= 'string' or key == '' or type(callback) ~= 'function' then
   return false, 'invalid protected operation'
  end
  local locked, reason = self:IsLockedDown()
  if locked == nil then return false, reason end
  if not locked then
   remove(owner, key)
   local success, failure = pcall(callback)
   if not success then S:ReportError('combat operation', failure); return false, S:ErrorText(failure) end
   return true, 'executed'
  end
  if not frame then
   if type(CreateFrame) ~= 'function' then return false, 'event API unavailable' end
   frame = CreateFrame('Frame')
   frame:SetScript('OnEvent', flush)
  end
  local entries = pending[owner] or {}
  if not entries[key] and count >= 256 then return false, 'pending operation limit reached' end
  if not entries[key] then count = count + 1 end
  sequence = sequence + 1
  entries[key] = {callback = callback, sequence = sequence}
  pending[owner] = entries
  frame:RegisterEvent('PLAYER_REGEN_ENABLED')
  return true, 'deferred'
 end
 function service:CancelPending(owner, key)
  if secret(owner) or secret(key) then return false, 'restricted protected operation' end
  if not remove(owner, key) then return false, 'pending operation not found' end
  return true
 end
 function service:CancelOwner(owner)
  if secret(owner) then return false, 'restricted protected operation' end
  local entries = pending[owner]
  if entries then for key in pairs(entries) do remove(owner, key) end end
 end
 function service:GetPendingCount() return count end
 function service:Stop()
  if frame then frame:UnregisterEvent('PLAYER_REGEN_ENABLED'); frame:SetScript('OnEvent', nil); frame = nil end
  pending, count = {}, 0
 end
 return service
end, {})
if not ok then error(err) end
