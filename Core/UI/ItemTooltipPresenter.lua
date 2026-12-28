-- Shared Blizzard/Armory item-tooltip presentation integration.
local _, ns = ...

ns.ItemTooltipPresenter = ns.ItemTooltipPresenter or {}
local Presenter = ns.ItemTooltipPresenter

Presenter.initialized = Presenter.initialized or false
Presenter.registeredFrames = Presenter.registeredFrames or setmetatable({}, {__mode = 'k'})
Presenter.activeTooltips = Presenter.activeTooltips or setmetatable({}, {__mode = 'k'})
Presenter.blockedTooltips = Presenter.blockedTooltips or setmetatable({}, {__mode = 'k'})
Presenter.refreshingTooltips = Presenter.refreshingTooltips or setmetatable({}, {__mode = 'k'})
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
end

local function cleared(self)
    resetTooltipState(self)
    Presenter.blockedTooltips[self] = nil
    if not Presenter.refreshingTooltips[self] then
        Presenter.activeTooltips[self] = nil
    end
end

local function hookSupportedScript(tooltip, script, callback)
    if type(tooltip.HookScript) ~= 'function' or type(tooltip.HasScript) ~= 'function'
        or not tooltip:HasScript(script) then return false end
    tooltip:HookScript(script, callback)
    return true
end

local function registerCleanup(tooltip)
    local registered = Presenter.registeredFrames[tooltip]
    if not registered then
        registered = {}
        Presenter.registeredFrames[tooltip] = registered
    end
    if not registered.cleared then
        registered.cleared = hookSupportedScript(tooltip, 'OnTooltipCleared', cleared)
    end
    if not registered.hidden then
        registered.hidden = hookSupportedScript(tooltip, 'OnHide', cleared)
    end
end

local function registerActiveTooltip(tooltip)
    if not tooltip then return nil end
    registerCleanup(tooltip)
    local active = Presenter.activeTooltips[tooltip]
    if not active then
        active = {}
        Presenter.activeTooltips[tooltip] = active
    end
    return active
end

function Presenter:ResetTooltip(tooltip)
    resetTooltipState(tooltip)
    Presenter.blockedTooltips[tooltip] = nil
    Presenter.activeTooltips[tooltip] = nil
end

function Presenter:CanRefresh(tooltip)
    if not tooltip or type(tooltip.RefreshData) ~= 'function'
        or type(tooltip.GetPrimaryTooltipInfo) ~= 'function' then
        return false
    end
    local ok, info = pcall(tooltip.GetPrimaryTooltipInfo, tooltip)
    return ok and info ~= nil
end

function Presenter:AppendArmory(tooltip, item, refreshCallback)
    if not tooltip or Presenter.blockedTooltips[tooltip] then return false end
    local active = registerActiveTooltip(tooltip)
    active.armory = {item = item, refresh = refreshCallback}
    active.blizzard = nil
    local p = preferences()
    if p.enabled == false or not locationAllows(p.tooltipLocation, true, false) then
        resetTooltipState(tooltip)
        return false
    end
    if not ns.TriageExplanation then return false end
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
    if not tooltip or Presenter.blockedTooltips[tooltip] then return false end
    local active = registerActiveTooltip(tooltip)
    active.blizzard = {item = item, refresh = refreshCallback}
    local p = preferences()
    if p.enabled == false or not locationAllows(p.tooltipLocation, false, true) then
        resetTooltipState(tooltip)
        return false
    end
    if isComparisonTooltip(tooltip) then return false end
    if not ns.TriageExplanation then return false end
    local signature = sectionSignature(item)
    if signature and tooltip._armoryTriageArmorySignature == signature then return false end
    if signature and tooltip._armoryTriageSignature == signature then return false end
    local appended = ns.TriageExplanation:Append(tooltip, item)
    if appended and signature then tooltip._armoryTriageSignature = signature end
    return appended
end

local function postCall(tooltip, tooltipData)
    if isComparisonTooltip(tooltip) then return end
    local owner = tooltip and tooltip.GetOwner and tooltip:GetOwner()
    local active = Presenter.activeTooltips[tooltip]
    if owner and owner._armoryTriageTooltipOwner then
        if owner.item then
            Presenter:AppendArmory(tooltip, owner.item, active and active.armory and active.armory.refresh)
        end
        return
    end
    local item = itemFromTooltip(tooltip, tooltipData)
    if not item or (not item.id and not item.link) then return end
    if active and active.armory then
        Presenter:AppendArmory(tooltip, item, active.armory.refresh)
    else
        Presenter:AppendBlizzard(tooltip, item)
    end
end

local function fallbackHook(tooltip)
    registerCleanup(tooltip)
    local registered = Presenter.registeredFrames[tooltip]
    if not registered.item then
        registered.item = hookSupportedScript(tooltip, 'OnTooltipSetItem', function(self)
            if not Presenter.processorRegistered then postCall(self, nil) end
        end)
    end
end

function Presenter:RefreshActive()
    for tooltip in pairs(Presenter.activeTooltips) do
        if tooltip and not Presenter.blockedTooltips[tooltip]
            and not Presenter.refreshingTooltips[tooltip]
            and tooltip.IsShown and tooltip:IsShown()
            and Presenter.activeTooltips[tooltip] then
            local active = Presenter.activeTooltips[tooltip]
            local context = active and (active.armory or active.blizzard)
            local refresh = context and context.refresh
            if type(refresh) ~= 'function' then
                if self:CanRefresh(tooltip) then
                    refresh = function() return tooltip:RefreshData() end
                else
                    Presenter.blockedTooltips[tooltip] = true
                end
            end
            if type(refresh) == 'function' then
                Presenter.refreshingTooltips[tooltip] = true
                resetTooltipState(tooltip)
                local ok, result = pcall(refresh)
                Presenter.refreshingTooltips[tooltip] = nil
                if not ok or result == false then
                    Presenter.blockedTooltips[tooltip] = true
                elseif not tooltip._armoryTriageSignature
                    and not tooltip._armoryTriageArmorySignature then
                    local current = active and (active.armory or active.blizzard)
                    if current and current.item then
                        if active.armory then
                            self:AppendArmory(tooltip, current.item, current.refresh)
                        else
                            self:AppendBlizzard(tooltip, current.item, current.refresh)
                        end
                    end
                end
            end
        end
    end
end

function Presenter:Init()
    if not self.processorRegistered
        and TooltipDataProcessor and type(TooltipDataProcessor.AddTooltipPostCall) == 'function'
        and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, postCall)
        self.processorRegistered = true
    end

    if GameTooltip then
        if self.processorRegistered then registerCleanup(GameTooltip) else fallbackHook(GameTooltip) end
    end
    if ItemRefTooltip then
        if self.processorRegistered then registerCleanup(ItemRefTooltip) else fallbackHook(ItemRefTooltip) end
    end

    if not self.modifierFrame and type(CreateFrame) == 'function' then
        local modifierFrame = CreateFrame('Frame')
        self.modifierFrame = modifierFrame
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
    self.initialized = true
    return true
end

Presenter:Init()
