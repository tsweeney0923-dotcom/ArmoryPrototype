-- Armory Prototype: independent Cast Bar customization panel.
-- Preserves existing cast event and Blizzard ownership code.
local _,ns=...
local M=ns.CastBars
if not M then return end
local panel,controls
local units={'player','target','focus'}
local textures={'smooth','flat','gradient'}
local modes={'theme','class','custom'}
local shapes={'rectangle','rounded'}
local function nextValue(list,value)
 for i,v in ipairs(list) do if v==value then return list[i%#list+1] end end
 return list[1]
end
-- ============================================================
-- PROFILE EDIT PROTECTION
--
-- Default remains protected.
-- User-created and shared profiles are editable.
-- Shared profile changes save to all assigned characters.
-- ============================================================

local function editable()

    local p = ns.ProfileManager

    if not p then
        return true
    end

    local name = p:GetActiveProfileName()

    -- Default is our protected recovery profile.
    if name == 'Default' then

        if p.PromptProtectedDefault then
            p:PromptProtectedDefault()
        end

        return false
    end

    -- Shared profiles are editable.
    return true

end
local function save()
 local p=ns.ProfileManager
 if p then
  local name=p:GetActiveProfileName()
  if name and name~='Default' then p:SaveCurrentToProfile(name,true) end
 end
end
function M:OpenOptions()
 if InCombatLockdown and InCombatLockdown() then return end
 if not panel then
  panel=CreateFrame('Frame','ArmoryPrototypeCastBarOptions',UIParent,'BackdropTemplate')
  panel:SetSize(420,445);panel:SetPoint('CENTER');panel:SetFrameStrata('DIALOG')
  panel:SetMovable(true);panel:EnableMouse(true)
  -- ============================================================
-- CAST BAR OPTIONS: DRAGGABLE WINDOW
--
-- Drag with the left mouse button to reposition the panel.
-- Existing configuration buttons remain clickable.
-- ============================================================

panel:SetClampedToScreen(true)
panel:RegisterForDrag('LeftButton')

panel:SetScript('OnDragStart', function(self)
    if InCombatLockdown and InCombatLockdown() then return end
    self:StartMoving()
end)

panel:SetScript('OnDragStop', function(self)
    self:StopMovingOrSizing()
end)
  panel:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=14})
  panel:SetBackdropColor(.055,.065,.085,.97)
  local title=panel:CreateFontString(nil,'OVERLAY','GameFontNormalLarge')
  title:SetPoint('TOP',0,-18);title:SetText('Armory Cast Bars')
  controls={};local selected='player'
  local function button(y,width,label,callback)
   local b=CreateFrame('Button',nil,panel,'UIPanelButtonTemplate')
   b:SetSize(width,27);b:SetPoint('TOP',0,y);b:SetScript('OnClick',callback)
   b:SetText(label);return b
  end
  local refresh
  controls.unit=button(-52,340,'',function()
   selected=nextValue(units,selected);refresh()
  end)
  local function option(y,key,formatter,update)
   local b=button(y,340,'',function()
    if not editable() then return end
    local s=M:GetSettings(selected)
    local v=update(s[key])
    if M:SetOption(selected,key,v) then save();refresh() end
   end)
   controls[key]={button=b,format=formatter}
  end
  local widgets=ns.SettingsControls.CreateFactory(panel)
  local enabled=widgets.CreateToggle('Enabled',M:GetSettings(selected).enabled==true,40,-90,340,function()
   if not editable() then return end
   local value=not M:GetSettings(selected).enabled
   if M:SetOption(selected,'enabled',value) then save();refresh() end
  end)
  controls.enabled={button=enabled}
  option(-128,'width',function(v)return 'Width: '..math.floor(v) end,function(v)return v>=500 and 100 or v+20 end)
  option(-166,'height',function(v)return 'Height: '..math.floor(v) end,function(v)return v>=50 and 8 or v+2 end)
  option(-204,'scale',function(v)return ('Scale: %d%%'):format(math.floor(v*100+.5)) end,
   function(v)return v>=1.5 and .5 or math.min(1.5,v+.1) end)
  option(-242,'texture',function(v)return 'Texture: '..v end,function(v)return nextValue(textures,v) end)
  option(-280,'colorMode',function(v)return 'Color: '..v end,function(v)return nextValue(modes,v) end)
  option(-318,'shape',function(v)return 'Shape: '..v..' (rounded pending artwork)' end,
   function(v)return nextValue(shapes,v) end)
  controls.preview=button(-357,160,'Test Cast',function()
   if M.TogglePreview then M:TogglePreview(selected) end
  end)
  button(-397,160,'Close',function()panel:Hide()end)
  refresh=function()
   local s=M:GetSettings(selected)
   local native=selected~='player'
   controls.unit:SetText(native and
    (selected:upper()..': Blizzard native (appearance unavailable)')
    or 'Cast Bar: PLAYER (click to change)')
   -- Refresh configuration controls only.
-- The unit selector is a button, not a configuration entry.
for key, c in pairs(controls) do
    if key=='enabled' then
        c.button:SetSelected(s.enabled)
        c.button:SetDisabledState(native)
    elseif type(c) == 'table'
        and c.button
        and c.format then

        c.button:SetText(c.format(s[key]))
        if native then c.button:Disable() else c.button:Enable() end

    end

end
   local previewAvailable=not native and type(M.TogglePreview)=='function'
   controls.preview:SetText(previewAvailable and 'Test Cast' or 'Preview unavailable')
   if previewAvailable then controls.preview:Enable() else controls.preview:Disable() end
  end
  panel.refresh=refresh
 end
 panel.refresh();panel:Show()
end
SLASH_ARMORYCASTBARS1='/armorycastbars'
SlashCmdList.ARMORYCASTBARS=function()M:OpenOptions()end
