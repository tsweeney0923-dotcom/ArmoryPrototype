local _, ns = ...
local S = ns.Shared4
local pages = {nil, 6, 5, 3, 4, 13, 14, 15}
local ok, err = S:RegisterService('Gameplay.ActionMapping', 1, function()
 return {
  GetSlot = function(_, bar, index, mainPage)
   if type(issecretvalue) == 'function' and (issecretvalue(bar) or issecretvalue(index) or issecretvalue(mainPage)) then
    return nil, 'restricted bar or button'
   end
   if type(bar) ~= 'number' or bar < 1 or bar > 8 or bar % 1 ~= 0
    or type(index) ~= 'number' or index < 1 or index > 12 or index % 1 ~= 0 then return nil, 'invalid bar or button' end
   local page = bar == 1 and mainPage or pages[bar]
   if type(issecretvalue) == 'function' and issecretvalue(page) then return nil, 'restricted page' end
   if type(page) ~= 'number' or page < 1 or page % 1 ~= 0 then return nil, 'page unavailable' end
   return (page - 1) * 12 + index
  end,
  ValidateButton = function(_, button, expectedSlot)
   if not button or type(button.GetAttribute) ~= 'function' then return false, 'button unavailable' end
   local kind, slot = button:GetAttribute('type'), button:GetAttribute('action')
   if type(issecretvalue) == 'function' and (issecretvalue(kind) or issecretvalue(slot)
    or issecretvalue(expectedSlot)) then return false, 'restricted mapping' end
   if kind ~= 'action' or type(slot) ~= 'number' or slot ~= expectedSlot then return false, 'mapping mismatch' end
   return true
  end,
 }
end, {})
if not ok then error(err) end
