-- Armory Prototype: accent-colored drag overlays + floating Edit Mode bar.
local _,ns=...
ns.LayoutEditor=ns.LayoutEditor or {}
local E=ns.LayoutEditor
E.overlays=E.overlays or {}
E.gridLines=E.gridLines or {}

local function combat() return InCombatLockdown and InCombatLockdown() end

local function accent()
  if ns.GetAccentColor then return ns.GetAccentColor() end
  return .86,.67,.32
end

local function LocalOffsets(f)
  local cx,cy=f:GetCenter()
  local ux,uy=UIParent:GetCenter()
  if not cx or not ux then return nil end
  local s=(f:GetEffectiveScale() or 1)/(UIParent:GetEffectiveScale() or 1)
  if s<=0 then s=1 end
  return cx-(ux/s),cy-(uy/s)
end

local function DrawGrid(self)
  if not self.gridParent then
    self.gridParent=CreateFrame('Frame',nil,UIParent)
    self.gridParent:SetAllPoints(UIParent)
    self.gridParent:SetFrameStrata('HIGH')
    self.gridParent:SetFrameLevel(1)
    self.gridParent:EnableMouse(false)
  end
  local parent=self.gridParent
  local g=ns.LayoutManager:GetGridSettings()
  for _,line in ipairs(self.gridLines) do line:Hide() end
  if not g.show and not g.centerlines then parent:Hide();return end
  parent:Show()
  local w,h=UIParent:GetWidth(),UIParent:GetHeight()
  local r,gg,b=accent()
  local index=0
  local function line(vertical,offset,center)
    index=index+1
    local t=self.gridLines[index]
    if not t then t=parent:CreateTexture(nil,'ARTWORK');self.gridLines[index]=t end
    t:ClearAllPoints()
    if vertical then
      t:SetPoint('LEFT',parent,'LEFT',offset,0)
      t:SetSize(center and 2 or 1,h)
    else
      t:SetPoint('BOTTOM',parent,'BOTTOM',0,offset)
      t:SetSize(w,center and 2 or 1)
    end
    t:SetColorTexture(r,gg,b,center and math.min(1,g.opacity*2) or g.opacity)
    t:Show()
  end
  if g.show then
    for x=g.size,w-g.size,g.size do line(true,x,false) end
    for y=g.size,h-g.size,g.size do line(false,y,false) end
  end
  if g.centerlines then line(true,w/2,true);line(false,h/2,true) end
end

local function EnsureControlBar(self)
  if self.controlBar then return self.controlBar end

  local bar = CreateFrame('Frame', 'ArmoryPrototypeLayoutBar', UIParent)
  bar:SetSize(560, 74)
  bar:SetPoint('TOP', UIParent, 'TOP', 0, -48)
  bar:SetFrameStrata('FULLSCREEN_DIALOG')
  bar:SetFrameLevel(250)
  bar:SetClampedToScreen(true)
  bar:SetMovable(true)
  bar:EnableMouse(true)
  bar:RegisterForDrag('LeftButton')
  bar:SetScript('OnDragStart', bar.StartMoving)
  bar:SetScript('OnDragStop', bar.StopMovingOrSizing)

  local bg = bar:CreateTexture(nil, 'BACKGROUND')
  bg:SetAllPoints()
  bg:SetColorTexture(0.055, 0.062, 0.072, 0.97)
  bg._themeRole = 'background'
  ns.ThemeSurfaces[bg] = true
  ns.ThemeBorders[bar] = {role='windowBorder', alpha=.95}
  if ns.ApplyBorder then
    ns.ApplyBorder(bar, 0.86, 0.67, 0.32, 0.95)
  end

  local title = bar:CreateFontString(nil, 'OVERLAY', 'GameFontNormal')
  title:SetFont(STANDARD_TEXT_FONT, 13, 'OUTLINE')
  title:SetPoint('TOP', bar, 'TOP', 0, -10)
  title:SetTextColor(0.96, 0.80, 0.45)
  title:SetText('ARMORY LAYOUT EDIT MODE')

  local hint = bar:CreateFontString(nil, 'OVERLAY', 'GameFontNormalSmall')
  hint:SetFont(STANDARD_TEXT_FONT, 10, 'OUTLINE')
  hint:SetPoint('TOP', title, 'BOTTOM', 0, -3)
  hint:SetTextColor(0.82, 0.80, 0.75)
  hint:SetText('Drag highlighted frames (hold Shift to bypass grid snap)')

  local function MakeBarBtn(text, width, isPrimary, onClick)
    local b = ns.SettingsControls.CreateAction(bar, text, width, 24, isPrimary, onClick)
    b:SetFrameLevel(bar:GetFrameLevel() + 5)
    b:RegisterForClicks('LeftButtonUp')
    return b
  end
  local controls = ns.SettingsControls.CreateFactory(bar)

  local applyBtn = MakeBarBtn('Apply Moves', 120, true, function()
    E:Close(true)
  end)
  applyBtn:SetPoint('BOTTOMLEFT', bar, 'BOTTOMLEFT', 18, 10)

  local gridBtn = controls.CreateToggle('Grid', false, 0, 0, 120, function()
    if ns.LayoutManager then
      local g = ns.LayoutManager:GetGridSettings()
      ns.LayoutManager:SetGridOption('show', not g.show)
    end
  end)
  gridBtn:ClearAllPoints()
  gridBtn:SetPoint('LEFT', applyBtn, 'RIGHT', 10, 0)
  bar.gridBtn = gridBtn

  local snapBtn = controls.CreateToggle('Snap', false, 0, 0, 120, function()
    if ns.LayoutManager then
      local g = ns.LayoutManager:GetGridSettings()
      ns.LayoutManager:SetGridOption('snap', not g.snap)
    end
  end)
  snapBtn:ClearAllPoints()
  snapBtn:SetPoint('LEFT', gridBtn, 'RIGHT', 10, 0)
  bar.snapBtn = snapBtn

  local cancelBtn = MakeBarBtn('Cancel', 84, false, function()
    E:Close(false)
  end)
  cancelBtn:SetPoint('LEFT', snapBtn, 'RIGHT', 10, 0)

  function bar:LayoutControls()
    self:SetWidth(math.min(560, UIParent:GetWidth() - 16))
    title:SetWidth(self:GetWidth() - 36)
    hint:SetWidth(self:GetWidth() - 36)
    local compact = self:GetWidth() < 510
    self:SetHeight(compact and 108 + hint:GetStringHeight() or 74)
    gridBtn:ClearAllPoints()
    cancelBtn:ClearAllPoints()
    if compact then
      gridBtn:SetPoint('BOTTOMLEFT', self, 'BOTTOMLEFT', 18, 44)
      cancelBtn:SetPoint('BOTTOMRIGHT', self, 'BOTTOMRIGHT', -18, 10)
    else
      gridBtn:SetPoint('LEFT', applyBtn, 'RIGHT', 10, 0)
      cancelBtn:SetPoint('LEFT', snapBtn, 'RIGHT', 10, 0)
    end
  end

  bar:Hide()
  self.controlBar = bar
  return bar
end

function E:Refresh()
  if not self.active then return end
  DrawGrid(self)

  local bar = EnsureControlBar(self)
  bar:LayoutControls()
  if ns.LayoutManager then
    local g = ns.LayoutManager:GetGridSettings()
    bar.gridBtn:SetSelected(g.show)
    bar.snapBtn:SetSelected(g.snap)
  end
  bar:Show()

  for id,frame in pairs(ns.LayoutManager.frames) do
    local o=self.overlays[id]
    if not o then
      o=CreateFrame('Button',nil,UIParent)
      o:SetFrameStrata('FULLSCREEN_DIALOG')
      o:SetMovable(true)
      o:SetClampedToScreen(true)
      o:EnableMouse(true)
      o:RegisterForDrag('LeftButton')
      local bg=o:CreateTexture(nil,'BACKGROUND');bg:SetAllPoints();bg:SetColorTexture(.04,.05,.07,.48)
      local border={}
      for i=1,4 do border[i]=o:CreateTexture(nil,'OVERLAY') end
      o.border=border
      local label=o:CreateFontString(nil,'OVERLAY','GameFontNormal')
      label:SetPoint('CENTER');label:SetText(id)
      o.label=label
      o:SetScript('OnDragStart',function(self)
        local target = self.targetFrame
        if combat() or not target then return end
        self.moving=true
        self:SetScale(target:GetScale() or 1)
        local ox,oy=LocalOffsets(target)
        if ox then
          self:ClearAllPoints()
          self:SetPoint('CENTER',UIParent,'CENTER',ox,oy)
        end
        self:StartMoving()
      end)
      o:SetScript('OnDragStop',function(self)
        local target = self.targetFrame
        if not self.moving or not target then return end
        self.moving=false
        self:StopMovingOrSizing()
        local ox,oy=LocalOffsets(self)
        if ox and not combat() then
          target:ClearAllPoints()
          target:SetPoint('CENTER',UIParent,'CENTER',ox,oy)
          if target.SetUserPlaced and target.IsMovable and target:IsMovable() then
            target:SetUserPlaced(false)
          end
        end
        ns.LayoutManager:SnapPosition(id,IsShiftKeyDown and IsShiftKeyDown())
        ns.LayoutManager:Preview(id)
        E:Refresh()
      end)
      self.overlays[id]=o
    end
    o.targetFrame = frame
    o.label:SetText(ns.LayoutManager.displayNames[id] or id)
    o:SetScale(frame:GetScale() or 1)
    o:SetSize(math.max(40,frame:GetWidth()),math.max(24,frame:GetHeight()))
    if not o.moving then
      local ox,oy=LocalOffsets(frame)
      o:ClearAllPoints()
      if ox then
        o:SetPoint('CENTER',UIParent,'CENTER',ox,oy)
      else
        o:SetPoint('CENTER',frame,'CENTER')
      end
    end
    local r,g,b=accent()
    for _,t in ipairs(o.border) do t:SetColorTexture(r,g,b,1) end
    local a,b,c,d=o.border[1],o.border[2],o.border[3],o.border[4]
    a:ClearAllPoints();a:SetPoint('TOPLEFT');a:SetPoint('TOPRIGHT');a:SetHeight(2)
    b:ClearAllPoints();b:SetPoint('BOTTOMLEFT');b:SetPoint('BOTTOMRIGHT');b:SetHeight(2)
    c:ClearAllPoints();c:SetPoint('TOPLEFT');c:SetPoint('BOTTOMLEFT');c:SetWidth(2)
    d:ClearAllPoints();d:SetPoint('TOPRIGHT');d:SetPoint('BOTTOMRIGHT');d:SetWidth(2)
    local showOverlay = frame:IsShown() or ns.LayoutManager.alwaysShow[id]
      or id == 'CharacterSheet' or id == 'Minimap' or id:match('^CastBar')
    o:SetShown(showOverlay)
  end
end

function E:Open()
  if combat() then print('Armory: Exit combat before editing layouts.');return end
  if self.active then return end
  local editMode=EditModeManagerFrame
  if editMode and editMode:IsShown() then
    print('Armory Layout: Close Blizzard Edit Mode before opening Armory Layout Mode.')
    return
  end
  local pm=ns.ProfileManager
  if pm and pm.GetActiveProfileName and pm:GetActiveProfileName()=='Default' then
    print('Armory Layout: Default is read-only. Duplicate it to customize positions.')
    return
  end
  if not ns.panel and type(ns.Build) == 'function' then
    ns.Build()
  end
  local ok=ns.LayoutManager:Begin();if not ok then return end
  self.active=true;self:Refresh()
  if not self.unavailableTargetsReported then
    for _,message in pairs(ns.LayoutManager.unavailableTargets or {}) do
      print(('Armory Layout: %s'):format(message))
    end
    self.unavailableTargetsReported=true
  end
end

function E:Close(save,confirmedShared)
  if not self.active or combat() then return end
  if save then
    local pm=ns.ProfileManager
    local activeName=pm and pm.GetActiveProfileName and pm:GetActiveProfileName()
    if activeName=='Default' then
      print('Armory Layout: Default is read-only. Duplicate it to customize positions.')
      return
    end
    if activeName and pm.IsSharedProfile and pm:IsSharedProfile(activeName) and not confirmedShared then
      if ns.OpenSettingsPage then ns.OpenSettingsPage('General','Profiles') end
      if ns.settingsWindow and ns.settingsWindow.ShowSharedProfilePrompt then
        ns.settingsWindow:ShowSharedProfilePrompt(activeName,function()
          if pm:GetActiveProfileName()==activeName then
            E:Close(true,true)
          else
            print('Armory Layout: Active profile changed; layout changes were not applied.')
          end
        end)
      else
        print('Armory Layout: Open Settings > Profiles to confirm shared-profile edits.')
      end
      return
    end
    local applied,message=ns.LayoutManager:Apply()
    if not applied then
      print(('Armory Layout: %s'):format(message or 'Unable to apply positions.'))
      return
    end
    if activeName and pm and pm.SaveCurrentToProfile then
      local saved,saveMessage=pm:SaveCurrentToProfile(activeName,confirmedShared==true)
      if not saved then
        print(('Armory Layout: %s'):format(saveMessage or 'Unable to save profile positions.'))
        return
      end
      print(('Armory Layout: Positions saved to profile "%s".'):format(activeName))
    else
      print('Armory Layout: Positions saved.')
    end
  else
    local canceled,message=ns.LayoutManager:Cancel()
    if canceled==false then
      print(('Armory Layout: %s'):format(message or 'Unable to cancel layout changes.'))
      return
    end
    print('Armory Layout: Changes canceled.')
  end
  self.active=false
  for _,o in pairs(self.overlays) do o:Hide() end
  local gp = self.gridParent
  if gp then gp:Hide() end
  local cb = self.controlBar
  if cb then cb:Hide() end
end

SLASH_ARMORYLAYOUT1='/armoryedit'
SlashCmdList.ARMORYLAYOUT=function(msg)
  msg=(msg or ''):lower():match('^%s*(.-)%s*$')
  if msg=='apply' then E:Close(true)
  elseif msg=='cancel' then E:Close(false)
  elseif E.active then E:Close(false)
  else E:Open() end
end
