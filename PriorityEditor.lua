-- Extracted from original working source.
local addonName, ns = ...

-- ============================================================================
-- 7. FRAME CONSTRUCTION (STAT PRIORITY POPUP & MAIN CHARACTER SHEET)
-- ============================================================================
-- Builds the modal popup used to reorder per-spec stat priorities
function ns.BuildPriority()
ns.priorityPanel = CreateFrame('Frame', nil, UIParent)
ns.priorityPanel:SetSize(370, 320)
ns.priorityPanel:SetPoint('CENTER')
ns.priorityPanel:SetFrameStrata('DIALOG')
ns.Backdrop(ns.priorityPanel)
ns.priorityPanel:Hide()
local title = ns.Text(ns.priorityPanel, 18, {.91, .76, .46})
title:SetPoint('TOP', 0, -18)
title:SetText('STAT PRIORITY')
local info = ns.Text(ns.priorityPanel, 11)
info:SetPoint('TOP', 0, -47)
info:SetText('Move a stat up or down; saved per specialization.')
ns.priorityPanel.lines = {}
for i = 1, 4 do
local line = ns.Text(ns.priorityPanel, 13)
line:SetPoint('TOPLEFT', 36, -65 - (i * 42))
line:SetWidth(195)
line:SetJustifyH('LEFT')
local up = ns.Button(ns.priorityPanel, 'Up', 48, 25)
up:SetPoint('TOPRIGHT', -82, -60 - (i * 42))
local down = ns.Button(ns.priorityPanel, 'Down', 55, 25)
down:SetPoint('TOPRIGHT', -22, -60 - (i * 42))
up:SetScript('OnClick', function()
if i > 1 then
local order = ns.CurrentOrder()
order[i], order[i - 1] = order[i - 1], order[i]
ns.priorityPanel:Refresh()
ns.Refresh()
end
end)
down:SetScript('OnClick', function()
if i < 4 then
local order = ns.CurrentOrder()
order[i], order[i + 1] = order[i + 1], order[i]
ns.priorityPanel:Refresh()
ns.Refresh()
end
end)
ns.priorityPanel.lines[i] = line
end
function ns.priorityPanel:Refresh()
local order = ns.CurrentOrder()
for i, line in ipairs(self.lines) do
line:SetText(i .. '. ' .. (order[i] or '?'))
end
end
local reset = ns.Button(ns.priorityPanel, 'Reset', 90, 27)
reset:SetPoint('BOTTOMLEFT', 25, 18)
reset:SetScript('OnClick', function()
local specIndex = GetSpecialization()
local specID = (specIndex and GetSpecializationInfo(specIndex)) or 0
ArmoryPrototypeDB.orders[specID] = ns.DefaultOrder()
ns.priorityPanel:Refresh()
ns.Refresh()
end)
local close = ns.Button(ns.priorityPanel, 'Close', 90, 27)
close:SetPoint('BOTTOMRIGHT', -25, 18)
close:SetScript('OnClick', function() ns.priorityPanel:Hide() end)
end
