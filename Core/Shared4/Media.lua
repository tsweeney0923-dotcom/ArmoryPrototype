local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('Media', 1, function()
 local items, count = {}, 0
 local kinds = {texture = true, font = true, border = true, sound = true, token = true}
 return {
  Register = function(_, kind, id, value)
   if not kinds[kind] or type(id) ~= 'string' or id == '' or type(value) ~= 'string' or value == '' then
    return false, 'invalid media registration'
   end
   local group = items[kind] or {}
   if group[id] then return false, 'duplicate media id' end
   if count >= 256 then return false, 'media limit reached' end
   group[id], items[kind], count = value, group, count + 1
   return true
  end,
  Get = function(_, kind, id)
   local value = items[kind] and items[kind][id]
   if not value then return nil, 'media unavailable' end
   return value
  end,
  Stop = function() items, count = {}, 0 end,
 }
end, {})
if not ok then error(err) end
