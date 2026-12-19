-- ============================================================================
-- ARMORY PROTOTYPE
-- CORE EVENTS, CHARACTER HOTKEY, AND SLASH COMMANDS
--
-- Handles addon initialization, character sheet visibility,
-- game events, and developer activity logging.
-- ============================================================================

local addonName, ns = ...

-- ============================================================================
-- BLIZZARD CHARACTER HOTKEY INTEGRATION
--
-- Uses Blizzard's existing Character Panel binding.
-- Does not hardcode the C key.
-- ============================================================================

local characterHotkeyInstalled = false
function ns.InstallCharacterHotkeyHook()

    if characterHotkeyInstalled then return end
    if type(ToggleCharacter) ~= 'function' then

        print(
            '|cffffaa00Armory Prototype: ' ..
            'Character Panel integration unavailable.|r'
        )

        return
    end

    hooksecurefunc('ToggleCharacter', function(frameName)

        -- Only respond to Blizzard's character equipment panel.
        if frameName ~= 'PaperDollFrame' or not ns.panel then
            return
        end
        if ns.ModuleManager and not ns.ModuleManager:IsEnabled('CharacterSheet') then return end
        if type(InCombatLockdown) ~= 'function' or InCombatLockdown() then return end

        -- Hide Blizzard's character frame when safe.
        if CharacterFrame
            and CharacterFrame:IsShown()
            and not InCombatLockdown() then

            CharacterFrame:Hide()

        end

        -- ========================================================
        -- CHARACTER SHEET VISIBILITY
        -- ========================================================

        if ns.panel:IsShown() then

            ns.panel:Hide()

            -- Record character sheet closure.
            if ns.DebugLog then

                ns.DebugLog:Info(
                    'CharacterSheet',
                    'Character sheet closed'
                )

            end

        else

            ns.Refresh()
            ns.panel:Show()

            -- Record character sheet opening.
            if ns.DebugLog then

                ns.DebugLog:Info(
                    'CharacterSheet',
                    'Character sheet opened'
                )

            end

        end

    end)
    characterHotkeyInstalled = true

end

-- ============================================================================
-- GAME EVENT REGISTRATION
-- ============================================================================

ns.A:RegisterEvent('PLAYER_LOGIN')
ns.A:RegisterEvent('ADDON_LOADED')
ns.A:RegisterEvent('PLAYER_EQUIPMENT_CHANGED')
ns.A:RegisterEvent('PLAYER_SPECIALIZATION_CHANGED')
ns.A:RegisterEvent('COMBAT_RATING_UPDATE')
ns.A:RegisterEvent('UNIT_STATS')
ns.A:RegisterEvent('UNIT_MAXHEALTH')

-- ============================================================================
-- EVENT HANDLER
-- ============================================================================

local loggedIn = false
ns.A:SetScript('OnEvent', function(_, event, loadedAddon)

    if event == 'PLAYER_LOGIN' then
        loggedIn = true

        -- ========================================================
        -- ADDON INITIALIZATION
        -- ========================================================

        ArmoryPrototypeDB = ArmoryPrototypeDB or {}

        ns.InitSettings()

        -- Build the main character sheet.
        if not ns.ModuleManager or ns.ModuleManager:IsEnabled('CharacterSheet') then
            ns.Build()
        end

        -- Initialize minimap access.
        ns.BuildMinimapButton()

        -- Initialize Blizzard Escape-menu integration.
        ns.BuildGameMenuButton()

        -- Use the player's existing Character keybinding.
        ns.InstallCharacterHotkeyHook()

        -- ========================================================
        -- DEBUG LOG: ADDON INITIALIZATION
        -- ========================================================

        if ns.DebugLog then

            ns.DebugLog:Info(
                'Core',
                'Armory Prototype initialization completed'
            )

        end

        print(
            '|cffd6ae66Armory Prototype|r loaded. ' ..
            'Settings: /armorysettings'
        )

    elseif event == 'ADDON_LOADED' then
        if loggedIn and ns.ThemeManager then ns.ThemeManager:OnAddonLoaded(loadedAddon) end
    elseif (not ns.ModuleManager or ns.ModuleManager:IsEnabled('CharacterSheet'))
        and ns.panel and ns.panel:IsShown() then

        -- ========================================================
        -- CHARACTER SHEET REFRESH
        --
        -- Preserve the existing visibility guard.
        -- No refresh work occurs while the sheet is closed.
        -- ========================================================

        ns.Refresh()

        -- ========================================================
        -- DEBUG LOG: GAME EVENT REFRESH
        --
        -- Records the event responsible for refreshing the UI.
        -- Logging remains disabled unless explicitly enabled.
        -- ========================================================

        if ns.DebugLog then

            ns.DebugLog:Info(
                'Core.Events',
                'Character refreshed after event: ' ..
                    tostring(event)
            )

        end

    end

end)

-- ============================================================================
-- SLASH COMMAND: RESET CHARACTER SHEET POSITION
-- ============================================================================

SLASH_ARMORYRESETPOS1 = '/armoryresetpos'

SlashCmdList.ARMORYRESETPOS = function()

    if ArmoryPrototypeDB then
        ArmoryPrototypeDB.windowPos = nil
    end

    if ns.panel then

        ns.panel:ClearAllPoints()

        ns.panel:SetPoint(
            'TOPLEFT',
            UIParent,
            'TOPLEFT',
            20,
            -100
        )

    end

    print(
        '|cffd6ae66Armory Prototype|r ' ..
        'window position reset to default.'
    )

end

-- ============================================================================
-- SLASH COMMAND: RELOAD UI
-- ============================================================================

SLASH_ARMORYRELOAD1 = '/rl'

SlashCmdList.ARMORYRELOAD = function()

    ReloadUI()

end

-- ============================================================================
-- SLASH COMMAND: RESOURCE MONITOR
-- ============================================================================

SLASH_ARMORYPERF1 = '/armoryperf'

SlashCmdList.ARMORYPERF = function()

    -- Create the monitor only when first requested.
    if not ns.perfPanel then
        ns.BuildPerfMonitor()
    end

    if ns.perfPanel:IsShown() then

        ns.perfPanel:Hide()

    else

        ns.perfPanel:Show()

    end

end
