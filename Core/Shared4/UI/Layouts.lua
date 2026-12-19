local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('UI.Layouts', 1, function()
 return {
  GridOffset = function(_, index, columns, width, height, spacing)
   if type(index) ~= 'number' or index < 1 or index % 1 ~= 0 or type(columns) ~= 'number'
    or columns < 1 or columns % 1 ~= 0 or type(width) ~= 'number' or type(height) ~= 'number'
    or type(spacing) ~= 'number' then return nil, 'invalid grid geometry' end
   return ((index - 1) % columns) * (width + spacing), -math.floor((index - 1) / columns) * (height + spacing)
  end,
 }
end, {})
if not ok then error(err) end
