-- ============================================================================
-- ARMORY PROTOTYPE: OPTIONAL MINIMAP BUTTON DRAWER
-- Conservative button collection: only ordinary, unprotected minimap children.
-- Original parent, anchors and scale are restored when disabled.
-- Never changes click scripts, secure buttons, or Blizzard minimap controls.
-- ============================================================================
local addonName, ns = ...
ns.ButtonDrawer = ns.ButtonDrawer or {}
local drawer = ns.ButtonDrawer

local frame, toggle, buttons = nil, nil, {}
local originals = {}
local pending = false
local isOpen = false
local excluded = {
    ArmoryPrototypeMinimapButton = true,
    MiniMapTracking = true, MiniMapMailFrame = true,
    MiniMapBattlefieldFrame = true, GameTimeFrame = true,
    MinimapZoomIn = true, MinimapZoomOut = true,
    MiniMapWorldMapButton = true, MinimapBackdrop = true,
}

local function Preferences()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    ArmoryPrototypeDB.minimapModule = ArmoryPrototypeDB.minimapModule or {}
    local s = ArmoryPrototypeDB.minimapModule
    if s.drawerEnabled == nil then s.drawerEnabled = true end
    if s.drawerAutoCollect == nil then s.drawerAutoCollect = true end
    return s
end

local function InCombat()
    return type(InCombatLockdown) == 'function' and InCombatLockdown()
end

local function Eligible(button)
    if not button or button == toggle or button == frame then return false end
    if button == ns.minimapBtn then return false end
    if type(button.IsProtected) == 'function' and button:IsProtected() then return false end
    if type(button.GetObjectType) ~= 'function' or button:GetObjectType() ~= 'Button' then return false end
    local name = button:GetName()
    if not name or excluded[name] then return false end
    -- Conservative allowlist of conventional third-party minimap button names.
    -- Other addon buttons stay untouched until explicitly supported.
    if not (name:find('LibDBIcon', 1, true) or
            name:find('LibDataBroker', 1, true) or
            name:find('MinimapButton', 1, true)) then return false end
    if type(button.GetParent) ~= 'function' or button:GetParent() ~= Minimap then return false end
    if type(button.GetNumPoints) ~= 'function' or button:GetNumPoints() == 0 then return false end
    if type(button.IsForbidden) == 'function' and button:IsForbidden() then return false end
    return true
end

local function Remember(button)
    if originals[button] then return end
    local saved = {parent = button:GetParent(), scale = button:GetScale(),
        shown = button:IsShown(), points = {}}
    for i = 1, button:GetNumPoints() do
        saved.points[i] = {button:GetPoint(i)}
    end
    originals[button] = saved
end

local function Restore(button)
    local saved = originals[button]
    if not saved then return end
    button:SetParent(saved.parent)
    button:ClearAllPoints()
    for _, point in ipairs(saved.points) do button:SetPoint(unpack(point)) end
    button:SetScale(saved.scale)
    button:SetShown(saved.shown)
    originals[button] = nil
end

local function Layout()
    if not frame then return end
    local perRow, size, gap = 5, 32, 4
    local rows = math.max(1, math.ceil(#buttons / perRow))
    frame:SetSize(perRow * (size + gap) + 12, rows * (size + gap) + 12)
    for i, button in ipairs(buttons) do
        button:ClearAllPoints()
        button:SetPoint('TOPLEFT', frame, 'TOPLEFT',
            8 + ((i - 1) % perRow) * (size + gap),
            -8 - math.floor((i - 1) / perRow) * (size + gap))
        button:SetScale(1)
        button:Show()
    end
    frame:SetShown(isOpen and #buttons > 0)
    if toggle then toggle:SetText(isOpen and '-' or '+') end
end

function drawer:RestoreAll()
    if InCombat() then pending = true return false end
    for i = #buttons, 1, -1 do
        Restore(buttons[i])
        buttons[i] = nil
    end
    isOpen = false
    Layout()
    if toggle then toggle:Hide() end
    return true
end

function drawer:Collect()
    if not frame or not Minimap then return false end
    if InCombat() then pending = true return false end
    local s = Preferences()
    if not s.drawerEnabled or not s.drawerAutoCollect then
        return self:RestoreAll()
    end
    -- Collect only clearly identified third-party minimap buttons.
    -- A one-time scan is deliberate: no OnUpdate scanning or polling.
    local children = {Minimap:GetChildren()}
    for _, child in ipairs(children) do
        if Eligible(child) and not originals[child] then
            Remember(child)
            child:SetParent(frame)
            buttons[#buttons + 1] = child
        end
    end
    if toggle then toggle:SetShown(#buttons > 0) end
    Layout()
    return true
end

function drawer:Refresh()
    if Preferences().drawerEnabled then
        return self:Collect()
    end
    return self:RestoreAll()
end

function drawer:Initialize()
    if frame or not Minimap then return end
    frame = CreateFrame('Frame', 'ArmoryPrototypeButtonDrawer', UIParent)
    frame:SetFrameStrata('HIGH')
    frame:SetPoint('TOPRIGHT', Minimap, 'BOTTOMRIGHT', 0, -12)
    local bg = frame:CreateTexture(nil, 'BACKGROUND')
    bg:SetAllPoints()
    bg:SetColorTexture(.055, .065, .075, .95)
    toggle = CreateFrame('Button', 'ArmoryPrototypeDrawerToggle', Minimap, 'UIPanelButtonTemplate')
    toggle:SetSize(22, 22)
    toggle:SetPoint('BOTTOMRIGHT', Minimap, 'BOTTOMRIGHT', -4, 4)
    toggle:SetText('+')
    toggle:SetScript('OnClick', function()
        isOpen = not isOpen
        Layout()
    end)
    toggle:Hide()
    self:Refresh()
end

local events = CreateFrame('Frame')
events:RegisterEvent('PLAYER_ENTERING_WORLD')
events:RegisterEvent('PLAYER_REGEN_ENABLED')
events:SetScript('OnEvent', function(_, event)
    if event == 'PLAYER_ENTERING_WORLD' then
        drawer:Initialize()
    elseif event == 'PLAYER_REGEN_ENABLED' and pending then
        pending = false
        drawer:Refresh()
    end
end)
