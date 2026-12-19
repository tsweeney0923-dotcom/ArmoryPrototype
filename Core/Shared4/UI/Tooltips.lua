local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('UI.Tooltips', 1, function()
 return {
  ShowText = function(_, owner, text)
   if not GameTooltip or not owner or type(text) ~= 'string' then return false, 'tooltip unavailable or invalid' end
   GameTooltip:SetOwner(owner, 'ANCHOR_RIGHT'); GameTooltip:SetText(text); GameTooltip:Show()
   return true
  end,
  Hide = function(_, owner)
   if not GameTooltip then return false, 'tooltip unavailable' end
   if GameTooltip:GetOwner() == owner then GameTooltip:Hide() end
   return true
  end,
 }
end, {})
if not ok then error(err) end
