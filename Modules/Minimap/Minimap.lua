-- Armory Prototype: Minimap foundation
-- Controls Blizzard's existing minimap without replacing its map functionality.
-- Stage 1: upper-right default, lock/unlock, drag handle, reset position.
-- Drawer settings are reserved; no third-party buttons are collected yet.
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

-- Preserve the initial Blizzard anchor so Reset Position can restore it.
local originalAnchor
local handle
local initialized = false
local deferred = false
local border
local CIRCLE_MASK = 'Interface\\Minimap\\UI-Minimap-Background'
-- ============================================================
-- MINIMAP SHAPE MASKS
--
-- Circle: Blizzard's original minimap mask.
-- Square: Solid white texture used as an opaque square mask.
-- Decorative city borders are handled separately.
-- ============================================================

local SQUARE_MASK = 'Interface\\Buttons\\WHITE8X8'
-- The Blizzard circular mask is restored by the default minimap texture.
-- Use a known stock minimap mask rather than the decorative frame image.
local BLIZZARD_CIRCLE_MASK = 'Textures\\MinimapMask'
local function ApplyAppearance()
    if not Minimap then return end
    if InCombat() then deferred = true return end
    local s = Settings()
    if type(Minimap.SetMaskTexture) == 'function' then
        Minimap:SetMaskTexture(s.shape == 'Square' and SQUARE_MASK or BLIZZARD_CIRCLE_MASK)
    end
    if border then
        local themeID = 'modernarmory'
        if s.followTheme ~= false and ns.ThemeManager then
            themeID = ns.ThemeManager:GetActiveThemeID()
        end
        local path = 'Interface\\AddOns\\ArmoryPrototype\\Textures\\Themes\\Minimap\\'
            .. s.shape .. '\\' .. themeID .. '.png'
        border:SetTexture(path)
        border:Show()
    end
    if ns.UpdateMinimapButtonPosition then ns.UpdateMinimapButtonPosition() end
end
function module:GetShape()
    return Settings().shape
end
function module:SetShape(shape)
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
    local s = Settings()
    s.x = Clamp((x - cx) / w, -0.5, 0.5)
    s.y = Clamp((y - cy) / h, -0.5, 0.5)
    s.customPosition = true
end

local function ApplyPosition()
    if not Minimap or not UIParent then return end
    if InCombat() then deferred = true return end
    local s = Settings()
    if s.customPosition and type(s.x) == 'number' and type(s.y) == 'number' then
        local w, h = UIParent:GetWidth(), UIParent:GetHeight()
        if w > 0 and h > 0 then
            Minimap:ClearAllPoints()
            Minimap:SetPoint('CENTER', UIParent, 'CENTER',
                Clamp(s.x, -0.5, 0.5) * w,
                Clamp(s.y, -0.5, 0.5) * h)
        end
    elseif originalAnchor then
        Minimap:ClearAllPoints()
        Minimap:SetPoint(unpack(originalAnchor))
    end
    if handle then handle:SetShown(not s.locked) end
    if ns.UpdateMinimapButtonPosition then ns.UpdateMinimapButtonPosition() end
end

function module:IsLocked()
    return Settings().locked
end

function module:SetLocked(locked)
    Settings().locked = locked == true
    if handle then handle:SetShown(not Settings().locked) end
    return true
end

function module:ResetPosition()
    local s = Settings()
    s.x, s.y, s.customPosition = nil, nil, false
    ApplyPosition()
end

function module:GetSettings()
    return Settings()
end

function module:SetDrawerEnabled(enabled)
    -- Preference only. ButtonDrawer.lua will implement collection later.
    Settings().drawerEnabled = enabled == true
end

function module:Initialize()
    if initialized or not Minimap or not UIParent then return false end
    initialized = true
    Settings()
    originalAnchor = {Minimap:GetPoint(1)}
    -- A small dedicated drag handle avoids replacing Blizzard minimap scripts.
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
    -- Reuse one decorative texture rather than recreating it on each theme change.
    border = Minimap:CreateTexture(nil, 'OVERLAY', nil, 7)
    border:SetPoint('CENTER', Minimap, 'CENTER', 0, 0)
    border:SetSize(Minimap:GetWidth() * 1.12, Minimap:GetHeight() * 1.12)
    ApplyPosition()
    ApplyAppearance()
    -- Scale only the minimap itself; do not scale Blizzard's entire UIParent.
    if ns.ScaleManager then ns.ScaleManager:RegisterFrame('Minimap', Minimap) end
    return true
end

-- Load after the standard minimap has been positioned by Blizzard.
local events = CreateFrame('Frame')
events:RegisterEvent('PLAYER_ENTERING_WORLD')
events:RegisterEvent('PLAYER_REGEN_ENABLED')
events:SetScript('OnEvent', function(_, event)
    if event == 'PLAYER_ENTERING_WORLD' then
        module:Initialize()
    elseif event == 'PLAYER_REGEN_ENABLED' and deferred then
        deferred = false
        ApplyPosition()
        ApplyAppearance()
    end
end)
