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
    if not button or button == toggle or button == frame or button == ns.minimapBtn then return false end
    if InCombat() then return false end
    if type(button.IsForbidden) == 'function' and button:IsForbidden() then return false end
    if type(button.IsProtected) == 'function' and button:IsProtected() then return false end
    if type(button.GetObjectType) ~= 'function' or button:GetObjectType() ~= 'Button' then return false end
    local name = button:GetName()
    if type(name) ~= 'string' or excluded[name] then return false end
    if not (name:find('LibDBIcon',1,true) or name:find('LibDataBroker',1,true)
        or name:find('MinimapButton',1,true)) then return false end
    if button:GetParent() ~= Minimap or button:GetNumPoints() == 0 then return false end
    return true
end

local function Remember(button)
    local saved = {parent=button:GetParent(), scale=button:GetScale(),
        shown=button:IsShown(), points={}}
    for i=1,button:GetNumPoints() do
        saved.points[i]={button:GetPoint(i)}
    end
    return saved
end

local function Restore(button)
    local saved=originals[button]
    if not saved then return true end
    if InCombat() or (button.IsProtected and button:IsProtected()) then
        pending=true
        return false
    end
    local ok=pcall(function()
        button:SetParent(saved.parent)
        button:ClearAllPoints()
        for _,point in ipairs(saved.points) do button:SetPoint(unpack(point)) end
        button:SetScale(saved.scale)
        button:SetShown(saved.shown)
    end)
    if ok then originals[button]=nil else pending=true end
    return ok
end

local function Layout()
    if not frame then return end
    local perRow, size, gap = 5, 32, 4
    local rows = math.max(1, math.ceil(#buttons / perRow))
    frame:SetSize(perRow * (size + gap) + 12, rows * (size + gap) + 12)
    for i, button in ipairs(buttons) do
        if not InCombat() and not (button.IsProtected and button:IsProtected()) then
            local ok=pcall(function()
                button:ClearAllPoints()
                button:SetPoint('TOPLEFT', frame, 'TOPLEFT',
                    8 + ((i - 1) % perRow) * (size + gap),
                    -8 - math.floor((i - 1) / perRow) * (size + gap))
                button:SetScale(1)
                button:SetShown(originals[button] and originals[button].shown or false)
            end)
            if not ok then pending=true end
        else pending=true end
    end
    frame:SetShown(isOpen and #buttons > 0)
    if toggle then toggle:SetText(isOpen and '-' or '+') end
end

function drawer:RestoreAll()
    if InCombat() then pending=true return false end
    local failed=false
    for i=#buttons,1,-1 do
        local button=buttons[i]
        if Restore(button) then table.remove(buttons,i)
        else failed=true end
    end
    isOpen=false
    Layout()
    if toggle then toggle:SetShown(#buttons>0) end
    return not failed
end

function drawer:Collect()
    if not frame or not Minimap then return false end
    if InCombat() then pending=true return false end
    local s=Preferences()
    if not s.drawerEnabled or not s.drawerAutoCollect then
        return self:RestoreAll()
    end
    local children={Minimap:GetChildren()}
    for _,child in ipairs(children) do
        if Eligible(child) and not originals[child] then
            local saved=Remember(child)
            -- Never alter another addon's click handlers. If reparenting fails,
            -- restore the original state and leave the button untouched.
            local ok=pcall(function() child:SetParent(frame) end)
            if ok then
                originals[child]=saved
                buttons[#buttons+1]=child
            else
                pcall(function()
                    child:SetParent(saved.parent)
                    child:ClearAllPoints()
                    for _,point in ipairs(saved.points) do child:SetPoint(unpack(point)) end
                    child:SetScale(saved.scale)
                    child:SetShown(saved.shown)
                end)
            end
        end
    end
    if toggle then toggle:SetShown(#buttons>0) end
    Layout()
    return true
end

function drawer:Refresh()
    local s=Preferences()
    if not s.drawerEnabled or not s.drawerAutoCollect then
        return self:RestoreAll()
    end
    return self:Collect()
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
