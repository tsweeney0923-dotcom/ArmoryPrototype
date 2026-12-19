local _, ns = ...
local S = ns.Shared4
local ok, err = S:RegisterService('UI.Tabs', 1, function()
 return {
  CreateController = function(_, onChange)
   if type(onChange) ~= 'function' then return nil, 'tab callback required' end
   local ids, count, selected = {}, 0, nil
   return {
    Register = function(_, id)
     if type(id) ~= 'string' or id == '' or ids[id] then return false, 'invalid or duplicate tab' end
     if count >= 32 then return false, 'tab limit reached' end
     ids[id], count = true, count + 1; return true
    end,
    Select = function(_, id)
     if not ids[id] then return false, 'tab unavailable' end
     if selected == id then return true end
     local success, failure = pcall(onChange, id, selected)
     if not success then S:ReportError('tab selection', failure); return false, S:ErrorText(failure) end
     selected = id; return true
    end,
    GetSelected = function() return selected end,
   }
  end,
 }
end, {})
if not ok then error(err) end
