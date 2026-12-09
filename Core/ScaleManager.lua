-- ============================================================================
-- ARMORY PROTOTYPE: UNIVERSAL SCALE MANAGER
-- Stage 1: account-wide scale preferences and safe calculations.
-- No UI frames are resized in this stage; live integration comes after testing.
-- ============================================================================
local addonName, ns = ...
ns.ScaleManager = ns.ScaleManager or {}
local manager = ns.ScaleManager

manager.minScale = 0.50
manager.maxScale = 1.50
manager.defaultScale = 1.00

manager.moduleIDs = {
    'CharacterSheet', 'Settings', 'ActionBars', 'UnitFrames',
    'Bags', 'QuestTracker', 'WorldMap', 'Minimap',
    'Tooltips', 'DeveloperTools', 'GearEvaluation'
}

local function ClampScale(value)
    value = tonumber(value)
    if not value or value ~= value then return nil end
    if value < manager.minScale then return manager.minScale end
    if value > manager.maxScale then return manager.maxScale end
    return value
end

local function KnownModule(moduleID)
    for _, id in ipairs(manager.moduleIDs) do
        if id == moduleID then return true end
    end
    return false
end

function manager:Initialize()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    local db = ArmoryPrototypeDB
    db.scales = db.scales or {}
    local scales = db.scales
    -- Only add missing defaults. Never overwrite an explicit user preference.
    if scales.global == nil then scales.global = self.defaultScale end
    scales.modules = scales.modules or {}
    for _, moduleID in ipairs(self.moduleIDs) do
        if scales.modules[moduleID] == nil then
            scales.modules[moduleID] = self.defaultScale
        end
    end
    return scales
end

function manager:GetGlobalScale()
    return ClampScale(self:Initialize().global) or self.defaultScale
end

function manager:GetModuleScale(moduleID)
    if not KnownModule(moduleID) then return nil end
    return ClampScale(self:Initialize().modules[moduleID]) or self.defaultScale
end

function manager:GetEffectiveScale(moduleID)
    local moduleScale = self:GetModuleScale(moduleID)
    if not moduleScale then return nil end
    -- The effective result may be 0.25-2.25. Do not clamp the product.
    return self:GetGlobalScale() * moduleScale
end

function manager:SetGlobalScale(value)
    value = ClampScale(value)
    if not value then return false, 'Invalid scale.' end
    self:Initialize().global = value
    return true
end

function manager:SetModuleScale(moduleID, value)
    if not KnownModule(moduleID) then return false, 'Unknown module.' end
    value = ClampScale(value)
    if not value then return false, 'Invalid scale.' end
    self:Initialize().modules[moduleID] = value
    return true
end

function manager:ResetGlobalScale()
    return self:SetGlobalScale(self.defaultScale)
end

function manager:ResetModuleScale(moduleID)
    return self:SetModuleScale(moduleID, self.defaultScale)
end

function manager:GetModuleIDs()
    local result = {}
    for i, id in ipairs(self.moduleIDs) do result[i] = id end
    return result
end

-- Preview changes are kept in memory, not SavedVariables.
function manager:BeginPreview()
    local saved = self:Initialize()
    local pending = {global = self:GetGlobalScale(), modules = {}}
    for _, id in ipairs(self.moduleIDs) do
        pending.modules[id] = ClampScale(saved.modules[id]) or self.defaultScale
    end
    self.pending = pending
    return pending
end

function manager:GetPending()
    return self.pending or self:BeginPreview()
end

function manager:SetPreviewGlobal(value)
    value = ClampScale(value)
    if not value then return false end
    self:GetPending().global = value
    return true
end

function manager:SetPreviewModule(moduleID, value)
    if not KnownModule(moduleID) then return false end
    value = ClampScale(value)
    if not value then return false end
    self:GetPending().modules[moduleID] = value
    return true
end

function manager:GetPreviewEffectiveScale(moduleID)
    if not KnownModule(moduleID) then return nil end
    local p = self:GetPending()
    return p.global * p.modules[moduleID]
end

function manager:HasPendingChanges()
    if not self.pending then return false end
    if self.pending.global ~= self:GetGlobalScale() then return true end
    for _, id in ipairs(self.moduleIDs) do
        if self.pending.modules[id] ~= self:GetModuleScale(id) then
            return true
        end
    end
    return false
end

function manager:DiscardPreview()
    self.pending = nil
end

function manager:ResetPreview()
    return self:BeginPreview()
end

function manager:ApplyPending()
    if not self.pending then return false end
    local saved = self:Initialize()
    saved.global = self.pending.global
    for _, id in ipairs(self.moduleIDs) do
        saved.modules[id] = self.pending.modules[id]
    end
    self.pending = nil
    -- No live frame changes until Stage 2 registers safe frame callbacks.
    return true
end
