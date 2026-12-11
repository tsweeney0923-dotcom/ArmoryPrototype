-- ============================================================================
-- ARMORY PROTOTYPE: OPTIONAL MINIMAP BUTTON DRAWER
-- ============================================================================
local addonName, ns = ...
ns.ButtonDrawer = ns.ButtonDrawer or {}
local drawer = ns.ButtonDrawer

local frame, toggle, buttons = nil, nil, {}
local originals = {}
local hooked = {}
local pending = false
local isOpen = false

local excluded = {
    ArmoryPrototypeMinimapButton = true,
    ArmoryPrototypeDrawerToggle = true,
    AddonCompartmentFrame = true,
    MiniMapTracking = true,
    MiniMapTrackingButton = true,
    MiniMapMailFrame = true,
    MiniMapBattlefieldFrame = true,
    GameTimeFrame = true,
    TimeManagerClockButton = true,
    MinimapZoomIn = true,
    MinimapZoomOut = true,
    MiniMapWorldMapButton = true,
    MinimapZoneTextButton = true,
    MinimapBackdrop = true,
    QueueStatusButton = true,
    ExpansionLandingPageMinimapButton = true,
    GarrisonLandingPageMinimapButton = true,
    PlumberLandingPageMinimapButton = true,
    MiniMapInstanceDifficulty = true,
    GuildInstanceDifficulty = true,
    MiniMapChallengeMode = true,
}

local function ModuleEnabled()
    return not ns.ModuleManager or ns.ModuleManager:IsEnabled('Minimap')
end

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
    if not button or button == toggle or button == frame or button == ns.minimapBtn then return false end
    if button == ExpansionLandingPageMinimapButton or button == GarrisonLandingPageMinimapButton then return false end
    if InCombat() then return false end
    if type(button.IsForbidden) == 'function' and button:IsForbidden() then return false end
    if type(button.IsProtected) == 'function' and button:IsProtected() then return false end
    if type(button.GetObjectType) ~= 'function' or button:GetObjectType() ~= 'Button' then return false end
    local name = button:GetName()
    if type(name) ~= 'string' or name == '' or excluded[name] then return false end
    if name:find('^LibDBIcon10_') then return true end
    if name:match('^Blizzard') or name:match('^MiniMap') or name:match('^Minimap') then return false end
    if name:find('^HandyNotes') or name:find('^TomTom') or name:find('^HereBeDragons') or name:find('^Questie') or name:find('^GatherMate') then
        return false
    end
    local parent = button:GetParent()
    if (parent ~= Minimap and parent ~= MinimapBackdrop) or button:GetNumPoints() == 0 then return false end
    local w, h = button:GetWidth(), button:GetHeight()
    return w and h and w >= 20 and w <= 44 and h >= 20 and h <= 44 and math.abs(w - h) <= 4
end

local function Remember(button)
    local saved = {
        parent = button:GetParent(),
        strata = button:GetFrameStrata(),
        level  = button:GetFrameLevel(),
        scale  = button:GetScale(),
        points = {},
    }
    for i = 1, button:GetNumPoints() do
        saved.points[i] = {button:GetPoint(i)}
    end
    return saved
end

local function Restore(button)
    local saved = originals[button]
    if not saved then return true end
    if InCombat() or (button.IsProtected and button:IsProtected()) then
        pending = true
        return false
    end
    local ok = pcall(function()
        button:SetParent(saved.parent)
        button:ClearAllPoints()
        for _, point in ipairs(saved.points) do
            button:SetPoint(unpack(point))
        end
        button:SetScale(saved.scale)
        button:SetFrameStrata(saved.strata)
        button:SetFrameLevel(saved.level)
    end)
    if ok then originals[button] = nil else pending = true end
    return ok
end

local function Layout()
    if not frame then return end
    if InCombat() then pending = true return end

    local visible = {}
    for _, button in ipairs(buttons) do
        if button and button:IsShown() then
            visible[#visible + 1] = button
        end
    end

    local perRow, size, gap = 5, 32, 4
    local rows = math.max(1, math.ceil(#visible / perRow))
    frame:SetFrameStrata('MEDIUM')
    frame:SetFrameLevel(10)
    frame:SetSize(perRow * (size + gap) + 12, rows * (size + gap) + 12)

    local showDrawer = isOpen and #visible > 0
    frame:SetShown(showDrawer)

    for idx, button in ipairs(visible) do
        if not (button.IsProtected and button:IsProtected()) then
            pcall(function()
                button:SetParent(frame)
                button:SetFrameStrata('DIALOG')
                button:SetFrameLevel(50)
                button:SetAlpha(1)
                button:ClearAllPoints()
                local col = (idx - 1) % perRow
                local row = math.floor((idx - 1) / perRow)
                button:SetPoint('TOPLEFT', frame, 'TOPLEFT',
                    8 + col * (size + gap),
                    -8 - row * (size + gap))
            end)
        end
    end

    if toggle then
        toggle:SetShown(#visible > 0)
        toggle:SetText(isOpen and '-' or '+')
    end
end

function drawer:GetCollectedCount()
    return #buttons
end

function drawer:RestoreAll()
    if InCombat() then pending = true return false end
    local failed = false
    for i = #buttons, 1, -1 do
        local button = buttons[i]
        if Restore(button) then
            table.remove(buttons, i)
        else
            failed = true
        end
    end
    isOpen = false
    if frame then frame:Hide() end
    if toggle then toggle:Hide() end
    return not failed
end

function drawer:Collect()
    if not ModuleEnabled() then return self:RestoreAll() end
    if not frame or not Minimap then return false end
    if InCombat() then pending = true return false end
    local s = Preferences()
    if not s.drawerEnabled or not s.drawerAutoCollect then
        return self:RestoreAll()
    end

    local candidates = {Minimap:GetChildren()}
    if MinimapBackdrop then
        for _, child in ipairs({MinimapBackdrop:GetChildren()}) do
            candidates[#candidates + 1] = child
        end
    end

    for _, child in ipairs(candidates) do
        if Eligible(child) and not originals[child] then
            originals[child] = Remember(child)
            buttons[#buttons + 1] = child
            if not hooked[child] then
                hooked[child] = true
                hooksecurefunc(child, 'Show', function() if not InCombat() then Layout() end end)
                hooksecurefunc(child, 'Hide', function() if not InCombat() then Layout() end end)
            end
        end
    end

    Layout()
    return true
end

function drawer:Refresh()
    if not ModuleEnabled() then return self:RestoreAll() end
    local s = Preferences()
    if not s.drawerEnabled or not s.drawerAutoCollect then
        return self:RestoreAll()
    end
    return self:Collect()
end

function drawer:Initialize()
    if not ModuleEnabled() then return end
    if frame or not Minimap then return end
    frame = CreateFrame('Frame', 'ArmoryPrototypeButtonDrawer', UIParent)
    frame:SetFrameStrata('MEDIUM')
    frame:SetFrameLevel(10)
    frame:SetPoint('TOPRIGHT', Minimap, 'BOTTOMRIGHT', 0, -12)
    local bg = frame:CreateTexture(nil, 'BACKGROUND')
    bg:SetAllPoints()
    bg:SetColorTexture(.055, .065, .075, .95)
    if ns.ApplyBorder then
        ns.ApplyBorder(frame, 0.45, 0.36, 0.20, 0.90)
    end
    frame:Hide()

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
        if ModuleEnabled() then drawer:Initialize() end
        if C_Timer and C_Timer.After then
            C_Timer.After(1.5, function()
                if ModuleEnabled() and not InCombat() then
                    drawer:Refresh()
                end
            end)
        end
    elseif event == 'PLAYER_REGEN_ENABLED' and pending then
        pending = false
        drawer:Refresh()
    end
end)
-- ============================================================
-- BUTTON DRAWER: TEMPORARY ALPHA DIAGNOSTICS
--
-- Read-only inspection of collected addon buttons.
-- Does not change button appearance or positioning.
--
-- Command: /armorydrawerdebug
-- ============================================================

local function SafeAlpha(object, method)

    if not object or type(object[method]) ~= 'function' then
        return 'N/A'
    end

    local ok, value = pcall(object[method], object)

    if not ok then return 'Restricted' end

    if type(issecretvalue) == 'function'
        and issecretvalue(value) then
        return 'Secret'
    end

    if type(value) ~= 'number' then return 'N/A' end

    return ('%.2f'):format(value)

end

SLASH_ARMORYDRAWERDEBUG1 = '/armorydrawerdebug'

SlashCmdList.ARMORYDRAWERDEBUG = function()

    print('|cffffcc00Armory Button Drawer Diagnostics|r')

    if #buttons == 0 then
        print('No buttons currently collected.')
        return
    end

    for _, button in ipairs(buttons) do

        local name = button:GetName() or 'Unnamed'

        print('-----------------------------')
        print('Button: ' .. name)

        print('Button Alpha: ' ..
            SafeAlpha(button, 'GetAlpha'))

        print('Effective Alpha: ' ..
            SafeAlpha(button, 'GetEffectiveAlpha'))

        local parent = button:GetParent()

        if parent then

            print('Parent Alpha: ' ..
                SafeAlpha(parent, 'GetAlpha'))

            print('Parent Effective Alpha: ' ..
                SafeAlpha(parent, 'GetEffectiveAlpha'))

        end

        if button.GetRegions then

            for i, region in ipairs({button:GetRegions()}) do

                if region
                    and region.GetObjectType
                    and region:GetObjectType() == 'Texture' then

                    print(
                        'Texture ' .. i ..
                        ' Alpha: ' ..
                        SafeAlpha(region, 'GetAlpha')
                    )

                end

            end

        end

    end

    print('|cff00ff00Diagnostic complete.|r')

end