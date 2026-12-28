-- Armory Prototype: Minimap foundation
-- Controls Blizzard's existing minimap without replacing its map functionality.
local addonName, ns = ...
ns.MinimapModule = ns.MinimapModule or {}
local module = ns.MinimapModule

local function Settings()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    local db = ArmoryPrototypeDB
    db.minimapModule = db.minimapModule or {}
    local s = db.minimapModule
    if s.locked == nil then s.locked = true end
    if s.drawerEnabled == nil then s.drawerEnabled = true end
    if s.drawerAutoCollect == nil then s.drawerAutoCollect = true end
    if s.shape ~= 'Square' then s.shape = 'Circle' end
    return s
end

local function InCombat()
    return type(InCombatLockdown) == 'function' and InCombatLockdown()
end

local function Clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

-- Module OFF means Blizzard keeps ownership of the minimap.
local function ModuleEnabled()
    return not ns.ModuleManager or ns.ModuleManager:IsEnabled('Minimap')
end

local originalState
local function CaptureBlizzardState()
    if originalState or not Minimap then return end
    originalState = {scale=Minimap:GetScale(), points={}, regions={}}
    for i=1,Minimap:GetNumPoints() do
        originalState.points[i]={Minimap:GetPoint(i)}
    end
    if MinimapCompassTexture then
        originalState.compassShown=MinimapCompassTexture:IsShown()
    end
    if MinimapBackdrop then
        for _,region in ipairs({MinimapBackdrop:GetRegions()}) do
            if region and region.GetObjectType and region:GetObjectType()=='Texture' then
                originalState.regions[region]=region:IsShown()
            end
        end
    end
end

local originalAnchor
local originalLayoutPosition
local events
local handle
local initialized = false
local deferred = false
local layoutRegistered = false
local border

-- ============================================================
-- MINIMAP SHAPE MASKS
-- ============================================================
local SQUARE_MASK = 'Interface\\Buttons\\WHITE8X8'
local BLIZZARD_CIRCLE_MASK = 'Interface\\CharacterFrame\\TempPortraitAlphaMask'

local function HideBlizzardRings()
    if MinimapCompassTexture then
        MinimapCompassTexture:Hide()
    end
    if MinimapBackdrop then
        for _, region in ipairs({MinimapBackdrop:GetRegions()}) do
            if region and region.GetObjectType and region:GetObjectType() == 'Texture' then
                region:Hide()
            end
        end
    end
end

local function ApplyAppearance()
    if not ModuleEnabled() then return end
    if not Minimap then return end
    if InCombat() then deferred = true return end
    local s = Settings()
    HideBlizzardRings()

    if type(Minimap.SetMaskTexture) == 'function' then
        Minimap:SetMaskTexture(s.shape == 'Square' and SQUARE_MASK or BLIZZARD_CIRCLE_MASK)
    end
    if border then
        local themeID = 'modernarmory'
        if s.followTheme ~= false and ns.ThemeManager then
            themeID = ns.ThemeManager:GetActiveThemeID()
        end
        local path = ns.ThemeManager and ns.ThemeManager:GetTextureFor('Minimap', themeID)
        if path then
            border:SetTexture(path)
            border:Show()
        else
            border:Hide()
        end
    end
    if ns.UpdateMinimapButtonPosition then ns.UpdateMinimapButtonPosition() end
end

function module:GetShape()
    return Settings().shape
end

function module:SetShape(shape)
    if not ModuleEnabled() then return false end
    if shape ~= 'Circle' and shape ~= 'Square' then return false end
    Settings().shape = shape
    ApplyAppearance()
    return true
end

function module:RefreshAppearance()
    ApplyAppearance()
end

function module:SetFollowTheme(enabled)
    Settings().followTheme = enabled == true
    ApplyAppearance()
end

local function SavePosition()
    if not Minimap or not UIParent then return end
    local x, y = Minimap:GetCenter()
    local cx, cy = UIParent:GetCenter()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    if not x or not cx or not w or not h or w <= 0 or h <= 0 then return end
    local ratio = Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if ratio <= 0 then return end
    local s = Settings()
    s.x = Clamp((x * ratio - cx) / w, -0.5, 0.5)
    s.y = Clamp((y * ratio - cy) / h, -0.5, 0.5)
    s.customPosition = true
end

local function RegisterLayoutFrame()
    if layoutRegistered or not originalLayoutPosition or not ns.LayoutManager then return end
    layoutRegistered = ns.LayoutManager:Register('Minimap', Minimap, originalLayoutPosition) == true
end

local function CaptureOriginalAnchor()
    if originalAnchor or not Minimap then return originalAnchor ~= nil end
    local points = {}
    for i = 1, Minimap:GetNumPoints() do
        local point, relative, relativePoint, x, y = Minimap:GetPoint(i)
        if point then
            points[#points + 1] = {point, relative, relativePoint, x, y}
        end
    end
    if #points == 0 then return false end
    originalAnchor = points
    originalLayoutPosition = points
    return true
end

local function ApplyPosition()
    if not ModuleEnabled() then return end
    if not Minimap or not UIParent then return end
    if InCombat() then deferred = true return end
    if not CaptureOriginalAnchor() then
        deferred = true
        if events then
            events:SetScript('OnUpdate', function(self)
                if CaptureOriginalAnchor() then
                    self:SetScript('OnUpdate', nil)
                    if deferred and not InCombat() then
                        deferred = false
                        ApplyPosition()
                        if ModuleEnabled() then RegisterLayoutFrame() end
                    end
                end
            end)
        end
        return
    end
    local s = Settings()
    if s.customPosition and type(s.x) == 'number' and type(s.y) == 'number' then
        local w, h = UIParent:GetWidth(), UIParent:GetHeight()
        local ratio = Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
        if w > 0 and h > 0 and ratio > 0 then
            Minimap:ClearAllPoints()
            Minimap:SetPoint('CENTER', UIParent, 'CENTER',
                Clamp(s.x, -0.5, 0.5) * w / ratio,
                Clamp(s.y, -0.5, 0.5) * h / ratio)
        end
    else
        Minimap:ClearAllPoints()
        for _, point in ipairs(originalAnchor) do
            Minimap:SetPoint(point[1], point[2], point[3], point[4], point[5])
        end
    end
    if handle then handle:SetShown(not s.locked) end
    if ns.UpdateMinimapButtonPosition then ns.UpdateMinimapButtonPosition() end
end

function module:RefreshProfile()
    if not initialized then return end
    local layouts = ArmoryPrototypeDB and ArmoryPrototypeDB.layouts
    if type(layouts) ~= 'table' or layouts.Minimap == nil then ApplyPosition() end
    ApplyAppearance()
end

function module:IsLocked()
    return Settings().locked
end

function module:SetLocked(locked)
    if not ModuleEnabled() then return false end
    Settings().locked = locked == true
    if handle then handle:SetShown(not Settings().locked) end
    return true
end

function module:ResetPosition()
    if not ModuleEnabled() then return false end
    local s = Settings()
    s.x, s.y, s.customPosition = nil, nil, false
    ApplyPosition()
end

function module:GetSettings()
    return Settings()
end

function module:SetDrawerEnabled(enabled)
    Settings().drawerEnabled = enabled == true
end

function module:Initialize()
    if not ModuleEnabled() then return false end
    if initialized or not Minimap or not UIParent then return false end
    initialized = true
    Settings()
    CaptureBlizzardState()
    CaptureOriginalAnchor()

    handle = CreateFrame('Button', nil, Minimap)
    handle:SetSize(72, 20)
    handle:SetPoint('TOP', Minimap, 'TOP', 0, 5)
    handle:SetFrameLevel(Minimap:GetFrameLevel() + 20)
    local background = handle:CreateTexture(nil, 'BACKGROUND')
    background:SetAllPoints()
    background:SetColorTexture(0.08, 0.09, 0.11, 0.85)
    local label = handle:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
    label:SetPoint('CENTER')
    label:SetText('MOVE MAP')
    handle:RegisterForDrag('LeftButton')
    handle:SetScript('OnDragStart', function()
        if Settings().locked or InCombat() then return end
        Minimap:SetMovable(true)
        Minimap:StartMoving()
    end)
    handle:SetScript('OnDragStop', function()
        Minimap:StopMovingOrSizing()
        SavePosition()
        if ns.UpdateMinimapButtonPosition then ns.UpdateMinimapButtonPosition() end
    end)
    handle:SetShown(not Settings().locked)

    HideBlizzardRings()

    border = Minimap:CreateTexture(nil, 'OVERLAY', nil, 7)
    border:SetPoint('CENTER', Minimap, 'CENTER', 0, 0)
    border:SetSize(Minimap:GetWidth() * 1.12, Minimap:GetHeight() * 1.12)
      ApplyPosition()
      RegisterLayoutFrame()
      ApplyAppearance()

    if ns.ScaleManager then ns.ScaleManager:RegisterFrame('Minimap', Minimap) end
    return true
end

events = CreateFrame('Frame')
events:RegisterEvent('PLAYER_ENTERING_WORLD')
events:RegisterEvent('PLAYER_REGEN_ENABLED')
events:SetScript('OnEvent', function(_, event)
    if event == 'PLAYER_ENTERING_WORLD' then
        if ModuleEnabled() then module:Initialize() end
    elseif event == 'PLAYER_REGEN_ENABLED' and deferred and ModuleEnabled() then
        deferred = false
        ApplyPosition()
        RegisterLayoutFrame()
        ApplyAppearance()
    end
end)
