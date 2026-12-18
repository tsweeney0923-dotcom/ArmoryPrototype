-- Shared Blizzard/Armory item-tooltip presentation integration.
local _, ns = ...

ns.ItemTooltipPresenter = ns.ItemTooltipPresenter or {}
local Presenter = ns.ItemTooltipPresenter

Presenter.initialized = Presenter.initialized or false
Presenter.registeredFrames = Presenter.registeredFrames or setmetatable({}, {__mode = 'k'})
Presenter.activeTooltips = Presenter.activeTooltips or setmetatable({}, {__mode = 'k'})
Presenter.shiftRefreshPending = false

local function secret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value) == true
end

local function preferences()
    local triage = ns.Triage
    if triage and triage.GetPreferences then return triage:GetPreferences() end
    return {}
end

local function locationAllows(location, armory, blizzard)
    location = location or 'both'
    if location == 'off' then return false end
    if armory then return location == 'armory' or location == 'both' end
    if blizzard then return location == 'blizzard' or location == 'both' end
    return false
end

local function isComparisonTooltip(tooltip)
    if not tooltip or type(tooltip.GetName) ~= 'function' then return false end
    local ok, name = pcall(tooltip.GetName, tooltip)
    if not ok or type(name) ~= 'string' then return false end
    return name:find('ShoppingTooltip', 1, true) ~= nil
end

local function itemIDFromLink(link)
    if type(link) ~= 'string' or secret(link) then return nil end
    local id = link:match('^item:(%d+)') or link:match('|Hitem:(%d+)')
    if not id then return nil end
    id = tonumber(id)
    if type(id) ~= 'number' or secret(id) or id <= 0 or id % 1 ~= 0 then return nil end
    return id
end

local function itemFromTooltip(tooltip, tooltipData)
    if tooltipData and type(tooltipData.hyperlink) == 'string'
        and not secret(tooltipData.hyperlink) then
        local link = tooltipData.hyperlink
        return {id = itemIDFromLink(link), link = link}
    end
    if tooltipData and type(tooltipData.id) == 'number'
        and not secret(tooltipData.id) then
        return {id = tooltipData.id}
    end
    if tooltip and tooltip.GetItem then
        local ok, name, link = pcall(tooltip.GetItem, tooltip)
        if ok and type(link) == 'string' and not secret(link) then
            return {id = itemIDFromLink(link), link = link, name = name}
        end
    end
    return nil
end

local function sectionSignature(item)
    if not item then return nil end
    local link = type(item.link) == 'string' and item.link or ''
    local id = type(item.id) == 'number' and tostring(item.id) or ''
    local shift = (type(IsShiftKeyDown) == 'function' and IsShiftKeyDown()) and '1' or '0'
    local p = preferences()
    local enabled = p.enabled ~= false and '1' or '0'
    local location = type(p.tooltipLocation) == 'string' and p.tooltipLocation or 'both'
    local detail = p.tooltipDetailedShift ~= false and '1' or '0'
    local vendor = p.tooltipVendorValue ~= false and '1' or '0'
    local verbosity = type(p.tooltipVerbosity) == 'string' and p.tooltipVerbosity or 'compact'
    return table.concat({
        id, link, shift, enabled, location, detail, vendor, verbosity
    }, '\031')
end

local function resetTooltipState(tooltip)
    if not tooltip then return end
    tooltip._armoryTriageSignature = nil
    tooltip._armoryTriageArmorySignature = nil
    tooltip._armoryTriageItem = nil
    tooltip._armoryTriageRefreshCallback = nil
end

local function registerActiveTooltip(tooltip)
    if tooltip then Presenter.activeTooltips[tooltip] = true end
end

function Presenter:ResetTooltip(tooltip)
    resetTooltipState(tooltip)
end

function Presenter:AppendArmory(tooltip, item, refreshCallback)
    local p = preferences()
    if p.enabled == false or not locationAllows(p.tooltipLocation, true, false) then
        resetTooltipState(tooltip)
        return false
    end
    if not ns.TriageExplanation then return false end
    registerActiveTooltip(tooltip)
    if type(refreshCallback) == 'function' then
        tooltip._armoryTriageRefreshCallback = refreshCallback
    end
    local signature = sectionSignature(item)
    if signature and tooltip._armoryTriageArmorySignature == signature then return false end
    if signature and tooltip._armoryTriageSignature == signature then
        tooltip._armoryTriageArmorySignature = signature
        return false
    end
    local appended = ns.TriageExplanation:Append(tooltip, item)
    if appended and signature then
        tooltip._armoryTriageArmorySignature = signature
        tooltip._armoryTriageSignature = nil
    end
    return appended
end

function Presenter:AppendBlizzard(tooltip, item, refreshCallback)
    local p = preferences()
    if p.enabled == false or not locationAllows(p.tooltipLocation, false, true) then
        resetTooltipState(tooltip)
        return false
    end
    if isComparisonTooltip(tooltip) then return false end
    if not ns.TriageExplanation then return false end
    registerActiveTooltip(tooltip)
    if type(refreshCallback) == 'function' then
        tooltip._armoryTriageRefreshCallback = refreshCallback
    end
    local signature = sectionSignature(item)
    if signature and tooltip._armoryTriageArmorySignature == signature then return false end
    if signature and tooltip._armoryTriageSignature == signature then return false end
    tooltip._armoryTriageItem = item
    local appended = ns.TriageExplanation:Append(tooltip, item)
    if appended and signature then tooltip._armoryTriageSignature = signature end
    return appended
end

local function postCall(tooltip, tooltipData)
    if isComparisonTooltip(tooltip) then return end
    local item = itemFromTooltip(tooltip, tooltipData)
    if not item or (not item.id and not item.link) then return end
    Presenter:AppendBlizzard(tooltip, item)
end

local function fallbackHook(tooltip)
    if Presenter.registeredFrames[tooltip] then return end
    Presenter.registeredFrames[tooltip] = true
    local function cleared(self)
        resetTooltipState(self)
    end
    if tooltip.HookScript then
        tooltip:HookScript('OnTooltipCleared', cleared)
        tooltip:HookScript('OnHide', cleared)
    end
    if tooltip.HookScript then
        tooltip:HookScript('OnTooltipSetItem', function(self)
            postCall(self, nil)
        end)
    end
end

function Presenter:RefreshActive()
    local tooltips = {}
    if GameTooltip then tooltips[#tooltips + 1] = GameTooltip end
    for tooltip in pairs(Presenter.activeTooltips) do
        local found = false
        for _, existing in ipairs(tooltips) do
            if existing == tooltip then found = true; break end
        end
        if not found then tooltips[#tooltips + 1] = tooltip end
    end
    for _, tooltip in ipairs(tooltips) do
        if tooltip and tooltip.IsShown and tooltip:IsShown()
            and (tooltip._armoryTriageSignature or tooltip._armoryTriageArmorySignature) then
            tooltip._armoryTriageSignature = nil
            tooltip._armoryTriageArmorySignature = nil
            local callback = tooltip._armoryTriageRefreshCallback
            if type(callback) == 'function' then
                pcall(callback)
            elseif tooltip.RefreshData and type(tooltip.RefreshData) == 'function' then
                pcall(tooltip.RefreshData, tooltip)
            end
        end
    end
end

function Presenter:Init()
    if self.initialized then return true end
    self.initialized = true

    if TooltipDataProcessor and type(TooltipDataProcessor.AddTooltipPostCall) == 'function'
        and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, postCall)
    end

    if GameTooltip then fallbackHook(GameTooltip) end
    if ItemRefTooltip then fallbackHook(ItemRefTooltip) end

    if type(CreateFrame) == 'function' then
        local modifierFrame = CreateFrame('Frame')
        if modifierFrame.RegisterEvent then modifierFrame:RegisterEvent('MODIFIER_STATE_CHANGED') end
        if modifierFrame.SetScript then
            modifierFrame:SetScript('OnEvent', function(_, event)
                if event ~= 'MODIFIER_STATE_CHANGED' or Presenter.shiftRefreshPending then return end
                Presenter.shiftRefreshPending = true
                if C_Timer and type(C_Timer.After) == 'function' then
                    C_Timer.After(0.05, function()
                        Presenter.shiftRefreshPending = false
                        Presenter:RefreshActive()
                    end)
                else
                    Presenter.shiftRefreshPending = false
                    Presenter:RefreshActive()
                end
            end)
        end
    end
    return true
end

Presenter:Init()
