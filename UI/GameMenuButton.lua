-- ============================================================================
-- ARMORY PROTOTYPE: GAME MENU BUTTON
-- Adds a settings icon to Blizzard's Escape menu.
--
-- Does not resize, replace, or reposition Blizzard's menu.
-- Uses the existing Armory Settings window.
-- ============================================================================

local addonName, ns = ...

function ns.BuildGameMenuButton()

    -- Prevent duplicate button creation.
    if ns.gameMenuButton then
        return
    end

    -- Blizzard's Game Menu must be available.
    if not GameMenuFrame then
        return
    end

    -- ============================================================
    -- CREATE BUTTON
    -- ============================================================

    local button = CreateFrame(
        'Button',
        'ArmoryPrototypeGameMenuButton',
        GameMenuFrame
    )

    button:SetSize(32, 32)

    -- Position alongside the upper-right portion of the menu.
    -- No changes to Blizzard's menu dimensions.
    button:SetPoint(
        'TOPLEFT',
        GameMenuFrame,
        'TOPRIGHT',
        8,
        -40
    )

    -- ============================================================
    -- BUTTON TEXTURE
    -- Uses the existing Icon.tga in the addon root.
    -- ============================================================

    local icon = button:CreateTexture(nil, 'ARTWORK')

    icon:SetAllPoints()

    icon:SetTexture(
        'Interface\\AddOns\\ArmoryPrototype\\Icon'
    )

    -- ============================================================
    -- HOVER EFFECT
    -- ============================================================

    local highlight = button:CreateTexture(nil, 'HIGHLIGHT')

    highlight:SetAllPoints()

    highlight:SetColorTexture(1, 0.82, 0.45, 0.20)

    -- ============================================================
    -- TOOLTIP
    -- ============================================================

    button:SetScript('OnEnter', function(self)

        GameTooltip:SetOwner(self, 'ANCHOR_RIGHT')

        GameTooltip:AddLine(
            'Armory Prototype',
            1, 0.82, 0.45
        )

        GameTooltip:AddLine(
            'Open Addon Settings',
            1, 1, 1
        )

        GameTooltip:Show()

    end)

    button:SetScript('OnLeave', function()
        GameTooltip:Hide()
    end)

    -- ============================================================
    -- OPEN SETTINGS
    -- ============================================================

    button:SetScript('OnClick', function()

        if ns.OpenSettings then
            ns.OpenSettings()
        end

    end)

    -- ============================================================
    -- RESPECT USER SETTINGS
    -- ============================================================

    local function UpdateVisibility()

        local enabled = ns.GetSetting
            and ns.GetSetting('showGameMenu')

        button:SetShown(enabled ~= false)

    end

    GameMenuFrame:HookScript(
        'OnShow',
        UpdateVisibility
    )

    UpdateVisibility()

    ns.gameMenuButton = button

end
