-- Standalone settings shell, intentionally independent of the character window.
local addonName, ns = ...
local nav = {
  {'General',{'Window Behavior','Navigation','Profiles'}},
  {'Appearance',{'Themes','Colors','Textures','Character Model'}},
  {'Character Sheet',{'Equipment','Statistics','Gear Audit'}},
  {'Stat Priority',{'Recommended','Custom Priority'}},
  {'Gear Evaluation',{'Weight Profiles','Pawn Import','Comparisons'}},
  {'Developer Tools',{'Performance','Module Profiler','Bug Catcher','Debug Log','Garbage Collection'}},
}
local function Label(parent,text,size)
  local f=parent:CreateFontString(nil,'OVERLAY','GameFontNormal')
  f:SetFont(STANDARD_TEXT_FONT,size or 12,'OUTLINE')
  f:SetText(text)
  f:SetTextColor(.92,.90,.84)
  return f
end
local function Action(parent,text,width,callback)
  local b=CreateFrame('Button',nil,parent,'UIPanelButtonTemplate')
  b:SetSize(width or 135,27);b:SetText(text);b:SetScript('OnClick',callback)
  return b
end
local function Block(parent,x,y,w,h,r,g,b)
  local t=parent:CreateTexture(nil,'BACKGROUND');t:SetPoint('TOPLEFT',x,y);t:SetSize(w,h)
  t:SetColorTexture(r or .11,g or .12,b or .14,.95);return t
end
local function Build()
  if ns.settingsWindow then return ns.settingsWindow end
  ns.InitSettings()
  local frame=CreateFrame('Frame','ArmoryPrototypeSettingsWindow',UIParent)
  ns.settingsWindow=frame
  frame:SetSize(950,650);frame:SetPoint('CENTER',UIParent,'CENTER',ns.GetSetting('settingsX'),ns.GetSetting('settingsY'))
  frame:SetFrameStrata('DIALOG');frame:SetMovable(true);frame:EnableMouse(true)
  frame:RegisterForDrag('LeftButton');frame:SetClampedToScreen(true)
  frame:SetScript('OnDragStart',frame.StartMoving)
  frame:SetScript('OnDragStop',function(self)
    self:StopMovingOrSizing()
    local x,y=self:GetCenter();local px,py=UIParent:GetCenter()
    if x and px then ns.SetSetting('settingsX',math.floor(x-px));ns.SetSetting('settingsY',math.floor(y-py)) end
  end)
  Block(frame,0,0,950,650,.055,.065,.075)
  Block(frame,10,-85,215,505,.09,.10,.115)
  Block(frame,235,-85,705,505,.075,.08,.095)
  frame.accentLine=Block(frame,10,-75,930,2,.86,.67,.32)
  frame.title=Label(frame,'ARMORY SETTINGS',22);frame.title:SetPoint('TOPLEFT',25,-22)
  local subtitle=Label(frame,'Armory Prototype  |  Modern Armory',11);subtitle:SetPoint('TOPLEFT',25,-51)
  frame.faction=Label(frame,'',12);frame.faction:SetPoint('TOPRIGHT',-65,-42)
  -- ============================================================
-- SETTINGS HEADER: FACTION ICON
-- Displays the logged-in character's faction.
-- ============================================================

frame.factionIcon = frame:CreateTexture(
    nil,
    'ARTWORK'
)

frame.factionIcon:SetSize(32, 32)

frame.factionIcon:SetPoint(
    'TOPRIGHT',
    frame,
    'TOPRIGHT',
    -65,
    -12
)

-- Select the appropriate Blizzard faction texture.
ns.UpdateFactionIcon(frame.factionIcon)

  local close=Action(frame,'X',32,function()frame:Hide()end);close:SetPoint('TOPRIGHT',-12,-12)
  local pageTitle=Label(frame,'Appearance',20);pageTitle:SetPoint('TOPLEFT',255,-107)
  local info=Label(frame,'',12);info:SetPoint('TOPLEFT',255,-150);info:SetWidth(650);info:SetJustifyH('LEFT')
  -- ============================================================
-- BUG CATCHER: SCROLLABLE ERROR DETAILS VIEWER
-- Created once and reused for every selected error.
-- Does not modify the main Settings layout.
-- ============================================================

local errorViewer = CreateFrame(
    'Frame',
    'ArmoryPrototypeErrorViewer',
    UIParent
)

errorViewer:SetSize(650, 450)
errorViewer:SetPoint('CENTER')
errorViewer:SetFrameStrata('FULLSCREEN_DIALOG')
errorViewer:SetMovable(true)
errorViewer:EnableMouse(true)
errorViewer:RegisterForDrag('LeftButton')
errorViewer:SetClampedToScreen(true)

errorViewer:SetScript('OnDragStart', errorViewer.StartMoving)
errorViewer:SetScript('OnDragStop', errorViewer.StopMovingOrSizing)

-- Dark Modern Armory background.
local viewerBackground = errorViewer:CreateTexture(nil, 'BACKGROUND')
viewerBackground:SetAllPoints()
viewerBackground:SetColorTexture(0.055, 0.065, 0.075, 0.98)

local viewerTitle = Label(errorViewer, 'ERROR DETAILS', 18)
viewerTitle:SetPoint('TOPLEFT', 20, -20)

local viewerClose = Action(errorViewer, 'Close', 85, function()
    errorViewer:Hide()
end)

viewerClose:SetPoint('TOPRIGHT', -15, -15)

-- ============================================================
-- SCROLLABLE CONTENT AREA
-- ============================================================

local scrollFrame = CreateFrame(
    'ScrollFrame',
    nil,
    errorViewer,
    'UIPanelScrollFrameTemplate'
)

scrollFrame:SetPoint('TOPLEFT', 20, -65)
scrollFrame:SetPoint('BOTTOMRIGHT', -45, 55)

local errorText = CreateFrame('EditBox', nil, scrollFrame)

errorText:SetMultiLine(true)
errorText:SetAutoFocus(false)
errorText:SetFontObject(ChatFontNormal)
errorText:SetTextColor(0.95, 0.92, 0.85)
errorText:SetWidth(565)
errorText:SetHeight(330)
errorText:EnableMouse(true)

scrollFrame:SetScrollChild(errorText)

-- Resize the scrollable content when the text changes.
errorText:SetScript('OnTextChanged', function(self)
    self:SetHeight(math.max(
        330,
        self:GetStringHeight() + 30
    ))
end)

-- Allow Escape to close the details window.
errorText:SetScript('OnEscapePressed', function()
    errorViewer:Hide()
end)

-- Select all text for easy copying.
local selectAll = Action(errorViewer, 'Select All', 110, function()
    errorText:SetFocus()
    errorText:HighlightText()
end)

selectAll:SetPoint('BOTTOMLEFT', 20, 15)

local copyHint = Label(
    errorViewer,
    'Select All, then press Ctrl+C to copy.',
    11
)

copyHint:SetPoint('BOTTOMLEFT', 145, 22)

-- ============================================================
-- PUBLIC FUNCTION WITHIN SETTINGS
-- Opens the viewer with the selected error.
-- ============================================================

local function ShowErrorDetails(entry)

    if not entry then return end

    local details =
        'Module: ' .. tostring(entry.module) ..
        '\nOccurrences: ' .. tostring(entry.count) ..
        '\nFirst Seen: ' .. tostring(entry.firstSeen) ..
        '\nLast Seen: ' .. tostring(entry.lastSeen) ..
        '\n\nERROR MESSAGE / STACK TRACE:\n\n' ..
        tostring(entry.message)

    errorText:SetText(details)
    errorText:ClearFocus()
    errorText:SetCursorPosition(0)

    scrollFrame:SetVerticalScroll(0)

    errorViewer:Show()

end

errorViewer:Hide()
  -- ============================================================
-- ERROR VIEWER: PARENT WINDOW CLEANUP
-- Close error details when the Settings window closes.
-- ============================================================

frame:HookScript('OnHide', function()
    errorViewer:Hide()
end)
  local previewTitle=Label(frame,'',13);previewTitle:SetPoint('TOPLEFT',255,-235)
  frame.accentPreview=Block(frame,255,-266,54,25,.86,.67,.32)
  local accentText=Label(frame,'Accent preview',12);accentText:SetPoint('LEFT',frame.accentPreview,'RIGHT',12,0)
  local controls={}
  local controlPool={}
  local controlIndex=0
  local function ClearControls()
    for _,widget in ipairs(controls) do widget:Hide() end
    wipe(controls)
    controlIndex=0
  end
  local function AddButton(text,x,y,width,callback)
    controlIndex=controlIndex+1
    local b=controlPool[controlIndex]
    if not b then b=Action(frame,text,width,callback);controlPool[controlIndex]=b end
    b:ClearAllPoints();b:SetPoint('TOPLEFT',x,y);b:SetSize(width,27)
    -- Reset button state when reusing controls between Settings pages.
    b:Enable()
    b:SetText(text)
    b:SetScript('OnClick',callback)
    b:Show()
    controls[#controls+1]=b;return b
  end
  local function Render(category,subpage)
    ns.SetSetting('settingsPage',category)
    ClearControls()
    pageTitle:SetText(category..(subpage and ('  /  '..subpage) or ''))
    info:SetText('Configuration for '..category..'.  Additional controls will be added as each module is implemented.')
    previewTitle:SetText('ACTIVE ACCENT')
    frame.accentPreview:Show();accentText:Show()
    if category=='Appearance' then
      info:SetText('Modern Armory base theme. Choose an accent color for this character.')
      for i,choice in ipairs({{'Classic Gold','gold'},{'Faction Color','faction'},{'Character Class Color','class'},{'Custom Color','custom'}}) do
        local b=AddButton(choice[1],260,-315-(i-1)*40,225,function()
          ns.SetSetting('accentMode',choice[2]);Render('Appearance','Themes')
        end)
        if ns.GetSetting('accentMode')==choice[2] then b:SetText('* '..choice[1]) end
      end
      AddButton('Faction emblem: '..(ns.GetSetting('factionEmblem') and 'On' or 'Off'),510,-315,225,function()
        ns.SetSetting('factionEmblem',not ns.GetSetting('factionEmblem'));Render('Appearance','Themes')
      end)
    elseif category=='Developer Tools' then
      -- ============================================================
      -- DEVELOPER TOOLS: SEPARATE SUBPAGES
      -- Only render controls for the selected page.
      -- Existing profiler, resource monitor, and bug catcher APIs are reused.
      -- ============================================================
      frame.accentPreview:Hide()
      accentText:Hide()
      previewTitle:SetText('')

      if subpage == 'Performance' then
        info:SetText('Resource monitoring and developer diagnostics.')
        AddButton('Open Resource Monitor', 260, -315, 220, function()
          if SlashCmdList and SlashCmdList.ARMORYPERF then
            SlashCmdList.ARMORYPERF()
          end
        end)
        AddButton('Developer Mode: ' ..
          (ns.GetSetting('developerMode') and 'On' or 'Off'),
          260, -355, 220, function()
            ns.SetSetting('developerMode', not ns.GetSetting('developerMode'))
            Render('Developer Tools', 'Performance')
          end)

      elseif subpage == 'Module Profiler' then
        -- Profiler controls are isolated from the other Developer pages.
        info:SetText('Measure execution times for instrumented addon functions.')
        local profiler = ns.ModuleProfiler
        if profiler then
          AddButton('Module Profiling: ' ..
            (profiler:IsEnabled() and 'ON' or 'OFF'),
            260, -315, 220, function()
              profiler:SetEnabled(not profiler:IsEnabled())
              Render('Developer Tools', 'Module Profiler')
            end)

          local stats = profiler:GetStats('Character.Refresh')
          if stats then
            AddButton('Refresh Calls: ' .. stats.calls, 260, -370, 220,
              function() end):Disable()
            AddButton(('Avg: %.3f ms | Max: %.3f ms'):format(
              stats.average, stats.maximum), 495, -370, 260,
              function() end):Disable()
          else
            AddButton('No profiling data recorded', 260, -370, 300,
              function() end):Disable()
          end

          AddButton('Reset Profiler Counters', 260, -425, 220, function()
            profiler:Reset()
            Render('Developer Tools', 'Module Profiler')
          end)
          AddButton('Refresh Results', 495, -425, 180, function()
            Render('Developer Tools', 'Module Profiler')
          end)
        else
          info:SetText('Module Profiler is not loaded. Check the TOC.')
        end

      elseif subpage == 'Bug Catcher' then
        -- Keep the error list separate from Performance and Module Profiler.
        local catcher = ns.BugCatcher
        if catcher then
          local errors = catcher:GetErrors()
          info:SetText('Bug Catcher | Recorded errors: ' .. catcher:GetErrorCount())
          AddButton(catcher:IsEnabled() and 'Error Capture: ON' or
            'Error Capture: OFF', 260, -270, 220, function() end):Disable()

          local first = math.max(1, #errors - 3)
          local row = 0
          for i = #errors, first, -1 do
            local entry = errors[i]
            row = row + 1
            local errorIndex = i
            AddButton(entry.module .. ' (' .. entry.count .. 'x)',
              260, -315 - ((row - 1) * 38), 280, function()
                -- ============================================================
-- OPEN SCROLLABLE ERROR DETAILS
-- Keeps long stack traces out of the Settings information area.
-- ============================================================

local selected = errors[errorIndex]

if selected then
    ShowErrorDetails(selected)
end
              end)
          end
          if #errors == 0 then
            AddButton('No errors recorded', 260, -315, 280,
              function() end):Disable()
          end
          AddButton('Clear Errors', 260, -500, 180, function()
            catcher:Clear()
            Render('Developer Tools', 'Bug Catcher')
          end)
          AddButton('Refresh Errors', 455, -500, 180, function()
            Render('Developer Tools', 'Bug Catcher')
          end)
          -- ============================================================
-- BUG CATCHER: CONTROLLED TEST
-- Generates a harmless sample error record.
-- Does not crash the addon or execute invalid Lua.
-- Available only when Developer Mode is enabled.
-- ============================================================

if catcher:IsEnabled() then

    AddButton(
        'Generate Test Error',
        260, -540, 220,
        function()

            -- Use a consistent message to test duplicate counting.
            catcher:Record(
                'BugCatcher.Test',
                'TEST ERROR: Diagnostic system verification'
            )

            -- Refresh the error list to show the new record.
            Render('Developer Tools', 'Bug Catcher')

        end
    )

-- ============================================================
-- BUG CATCHER: EXCEPTION HANDLING TEST
-- Tests actual exception capture and rethrowing.
-- Uses a controlled exception without affecting gameplay.
-- ============================================================

AddButton(
    'Test Exception Handling',
    495, -540, 220,
    function()

        -- Run the controlled exception test.
        local passed, message = catcher:TestException()

        -- Refresh the Bug Catcher error list.
        Render('Developer Tools', 'Bug Catcher')

        -- Display the test result.
        if passed then

            info:SetText(
                '|cff00ff00PASS|r: ' .. message
            )

        else

            info:SetText(
                '|cffff4444FAIL|r: ' .. message
            )

        end

    end
)
end -- Both diagnostic test buttons require Developer Mode
            
        else
          info:SetText('Bug Catcher is not loaded. Check the TOC.')
        end

elseif subpage == 'Debug Log' then

    -- ============================================================
    -- DEBUG LOG VIEWER
    -- Displays recent addon activity from Debug/DebugLog.lua.
    -- Logging is disabled by default.
    -- ============================================================

    local log = ns.DebugLog

    if log then

        -- Preserve the selected filter while Settings is open.
        frame.debugLogFilter = frame.debugLogFilter or 'ALL'

        local filter = frame.debugLogFilter
        local entries = log:GetEntries(filter)

        info:SetText(
            'Debug Log | ' .. log:GetCount() ..
            ' total entries | Filter: ' .. filter
        )

        -- Enable or disable logging.
        AddButton(
            'Debug Logging: ' ..
                (log:IsEnabled() and 'ON' or 'OFF'),
            260, -270, 220,
            function()

                log:SetEnabled(not log:IsEnabled())

                Render('Developer Tools', 'Debug Log')

            end
        )

        -- Cycle through available log levels.
        AddButton(
            'Filter: ' .. filter,
            495, -270, 180,
            function()

                local filters = {
                    'ALL',
                    'INFO',
                    'WARNING',
                    'ERROR',
                    'PERFORMANCE'
                }

                local nextIndex = 1

                for i, level in ipairs(filters) do
                    if level == frame.debugLogFilter then
                        nextIndex = (i % #filters) + 1
                        break
                    end
                end

                frame.debugLogFilter = filters[nextIndex]

                Render('Developer Tools', 'Debug Log')

            end
        )

        -- ========================================================
        -- RECENT LOG ENTRIES
        -- Display the four newest entries matching the filter.
        -- ========================================================

        local row = 0
        local first = math.max(1, #entries - 3)

        for i = #entries, first, -1 do

            local entry = entries[i]
            row = row + 1

            local selectedEntry = entry

            AddButton(
                entry.timestamp .. ' [' ..
                entry.level .. '] ' .. entry.module,
                260,
                -320 - ((row - 1) * 38),
                480,
                function()

                    -- Display the selected log message.
                    info:SetText(
                        '[' .. selectedEntry.level .. '] ' ..
                        selectedEntry.module ..
                        '\n' .. selectedEntry.message
                    )

                end
            )

        end

        if #entries == 0 then

            AddButton(
                'No log entries recorded',
                260, -320, 300,
                function() end
            ):Disable()

        end

        -- Clear the current log history.
        AddButton(
            'Clear Log',
            260, -500, 180,
            function()

                log:Clear()

                Render('Developer Tools', 'Debug Log')

            end
        )

        -- Refresh without clearing existing entries.
        AddButton(
            'Refresh Log',
            455, -500, 180,
            function()

                Render('Developer Tools', 'Debug Log')

            end
        )

    else

        info:SetText(
            'Debug Log module not loaded. Check ArmoryPrototype.toc.'
        )

    end

      elseif subpage == 'Garbage Collection' then
        info:SetText('Auto GC controls are currently in the Resource Monitor.')
        AddButton('Open Resource Monitor', 260, -315, 220, function()
          if SlashCmdList and SlashCmdList.ARMORYPERF then
            SlashCmdList.ARMORYPERF()
          end
        end)
      end

      -- ============================================================
      -- STAT PRIORITY SETTINGS
      -- Manual priority editing now happens inside Settings.
      -- Preserves existing per-specialization saved priorities.
      -- ============================================================
      elseif category=='Stat Priority' then

        local specIndex = GetSpecialization()
        local specName = specIndex
          and select(2, GetSpecializationInfo(specIndex))
          or 'No Specialization'

        info:SetText('Current Specialization: ' .. specName)

      -- ============================================================
-- STAT PRIORITY MODE SELECTOR
-- Controls the same mode used by the character sheet.
-- Switching modes does not overwrite custom priorities.
-- ============================================================

ArmoryPrototypeDB = ArmoryPrototypeDB or {}

local priorityMode = ArmoryPrototypeDB.priorityMode
    or 'recommended'

-- Recommended mode uses the specialization preset.
AddButton(
    priorityMode == 'recommended'
        and '* Recommended'
        or 'Recommended',
    260, -190, 190,
    function()

        ArmoryPrototypeDB.priorityMode = 'recommended'

        -- Update the character sheet if it is open.
        if ns.panel and ns.panel:IsShown() then
            ns.Refresh()
        end

        Render('Stat Priority', 'Recommended')

    end
)

-- Custom mode uses the saved specialization-specific order.
AddButton(
    priorityMode == 'custom'
        and '* Custom'
        or 'Custom',
    465, -190, 190,
    function()

        ArmoryPrototypeDB.priorityMode = 'custom'

        -- Preserve the existing custom priority values.
        ns.CurrentOrder()

        if ns.panel and ns.panel:IsShown() then
            ns.Refresh()
        end

        Render('Stat Priority', 'Custom Priority')

    end
)
        previewTitle:SetText('RECOMMENDED PRIORITY')
        frame.accentPreview:Hide()
        accentText:Hide()

        local recommended = ns.DefaultOrder()

        -- Show the specialization preset without modifying it.
        AddButton(
          table.concat(recommended, ' > '),
          260, -270, 480,
          function() end
        ):Disable()

        -- Display and edit the existing saved custom order.
        local order = ns.CurrentOrder()

        for i = 1, 4 do

          local index = i

          AddButton(
            index .. '. ' .. order[index],
            260, -320 - ((index - 1) * 45),
            240,
            function() end
          ):Disable()

          -- Move the selected stat up one position.
          local up = AddButton(
            'Up', 515, -320 - ((index - 1) * 45),
            65,
            function()

              if index > 1 then
                order[index], order[index - 1] =
                  order[index - 1], order[index]

                Render('Stat Priority', 'Custom Priority')

                if ns.panel and ns.panel:IsShown() then
                  ns.Refresh()
                end
              end

            end
          )

          -- Move the selected stat down one position.
          local down = AddButton(
            'Down', 590, -320 - ((index - 1) * 45),
            65,
            function()

              if index < 4 then
                order[index], order[index + 1] =
                  order[index + 1], order[index]

                Render('Stat Priority', 'Custom Priority')

                if ns.panel and ns.panel:IsShown() then
                  ns.Refresh()
                end
              end

            end
          )

-- Custom priority editing is available only in Custom mode.
-- Recommended mode remains read-only.
if priorityMode ~= 'custom' then
    up:Disable()
    down:Disable()
else
    if index == 1 then up:Disable() end
    if index == 4 then down:Disable() end
end


        end

        -- Restore the specialization's recommended ordering.
        -- This only resets the saved custom order.
        local resetButton = AddButton(
          'Reset Custom Priority',
          260, -520, 220,
          function()

            local specID = specIndex
              and GetSpecializationInfo(specIndex)
              or 0

            ArmoryPrototypeDB.orders[specID] = ns.DefaultOrder()

            Render('Stat Priority', 'Custom Priority')

            if ns.panel and ns.panel:IsShown() then
              ns.Refresh()
            end

          end
        )
      -- Prevent custom-priority resets while viewing Recommended mode.
if priorityMode ~= 'custom' then
    resetButton:Disable()
end
    end
        -- ============================================================
    -- APPLY THEME AND FACTION EMBLEM
    -- Updates the icon when Settings are changed.
    -- ============================================================

    ns.ApplyTheme()

    -- Show or hide the faction icon based on user preference.
    frame.factionIcon:SetShown(
        ns.GetSetting('factionEmblem') ~= false
    )

    -- Refresh Alliance/Horde artwork.
    ns.UpdateFactionIcon(frame.factionIcon)

end

local expanded={}
  local navButtons={}
  local navPool={}
  local navIndex=0
  local function NavButton(text,width,callback)
    navIndex=navIndex+1
    local b=navPool[navIndex]
    if not b then b=Action(frame,text,width,callback);navPool[navIndex]=b end
    b:SetText(text);b:SetSize(width,27);b:SetScript('OnClick',callback);b:Show()
    return b
  end
  local function RebuildNav()
    for _,button in ipairs(navButtons) do button:Hide() end
    wipe(navButtons)
    navIndex=0
    local y=-99
    for _,entry in ipairs(nav) do
      local category=entry[1]
      local b=NavButton((expanded[category] and 'v ' or '> ')..category,198,function()
        local wasOpen = expanded[category]
        wipe(expanded) -- keep one section expanded so the sidebar fits
        if not wasOpen then expanded[category]=true end
        RebuildNav();Render(category,entry[2][1])
      end)
      b:ClearAllPoints();b:SetPoint('TOPLEFT',18,y);navButtons[#navButtons+1]=b;y=y-32
      if expanded[category] then
        for _,sub in ipairs(entry[2]) do
          local child=NavButton(sub,176,function()Render(category,sub)end)
          child:ClearAllPoints();child:SetPoint('TOPLEFT',37,y);navButtons[#navButtons+1]=child;y=y-29
        end
      end
    end
  end
  expanded['Appearance']=true
  RebuildNav()
  local footer=Label(frame,'Armory Prototype  |  Settings foundation',11);footer:SetPoint('BOTTOMLEFT',25,23)
  local done=Action(frame,'Close',105,function()frame:Hide()end);done:SetPoint('BOTTOMRIGHT',-18,15)
  frame:SetScript('OnShow',function()Render(ns.GetSetting('settingsPage') or 'Appearance','Themes')end)
  frame:Hide()
  return frame
end
function ns.OpenSettings()
  local frame=Build()
  if frame:IsShown() then frame:Hide() else frame:Show() end
end
SLASH_ARMORYSETTINGS1='/armorysettings'
SlashCmdList.ARMORYSETTINGS=function()ns.OpenSettings()end
