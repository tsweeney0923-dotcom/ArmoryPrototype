local frames={}
local function makeFrame(_,name,parent)
 local f={name=name,parent=parent,scripts={},enabled=true}
 function f:SetScript(name,callback) self.scripts[name]=callback end
 function f:SetText(text) self.text=text end
 function f:Disable() self.enabled=false end
 function f:Enable() self.enabled=true end
 function f:CreateFontString() return makeFrame() end
 setmetatable(f,{__index=function(_,key)
  if key=='button' or key=='format' or key=='text' then return nil end
  return function() end
 end})
 frames[#frames+1]=f
 return f
end
CreateFrame=makeFrame
UIParent={}
SlashCmdList={}
InCombatLockdown=function() return false end
local settings={enabled=true,width=240,height=22,scale=1,texture='smooth',colorMode='theme',shape='rectangle'}
local toggle
local ns={
 CastBars={
  GetSettings=function() return settings end,
  SetOption=function() error('disabled target/focus controls must not change settings') end,
 },
 SettingsControls={CreateFactory=function()
  return {CreateToggle=function()
   toggle=makeFrame()
   function toggle:SetSelected(value) self.selected=value end
   function toggle:SetDisabledState(value) self.enabled=not value end
   return toggle
  end}
 end},
}
loadfile('Modules/CastBars/CastBarOptions.lua')('ArmoryPrototype',ns)
ns.CastBars:OpenOptions()
local selector,preview,options
for _,f in ipairs(frames) do
 if f.text and f.text:find('Cast Bar: PLAYER',1,true) then selector=f end
 if f.text=='Preview unavailable' then preview=f end
 if f.text and f.text:find('Width:',1,true) then options=f end
end
assert(selector and preview and options and toggle.enabled and options.enabled and not preview.enabled,
 'an unavailable player preview must not appear usable')
ns.CastBars.TogglePreview=function() end
ns.CastBars:OpenOptions()
assert(preview.enabled and preview.text=='Test Cast')
selector.scripts.OnClick()
assert(selector.text:find('Blizzard native (appearance unavailable)',1,true))
assert(not toggle.enabled and not options.enabled and not preview.enabled)
selector.scripts.OnClick()
assert(selector.text:find('FOCUS',1,true))
assert(not toggle.enabled and not options.enabled and not preview.enabled)
selector.scripts.OnClick()
assert(selector.text:find('PLAYER',1,true))
assert(toggle.enabled and options.enabled and preview.enabled)
print('Native cast bar options tests passed.')
