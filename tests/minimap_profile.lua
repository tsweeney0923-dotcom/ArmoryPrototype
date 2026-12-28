local ui=assert(loadfile('tests/helpers/ui_mock.lua'))()()
UIParent:SetSize(1200,800)
Minimap=ui.newWidget(UIParent,'Minimap')
Minimap:SetSize(200,200)
Minimap:SetScale(.8)
Minimap:SetPoint('CENTER',UIParent,'CENTER',0,0)
Minimap.GetCenter=function() return 800,550 end
Minimap.SetMaskTexture=function(self,mask) self.mask=mask end
Minimap.StartMoving=function() end
Minimap.StopMovingOrSizing=function() end
InCombatLockdown=function() return false end
ArmoryPrototypeDB={minimapModule={shape='Circle',locked=false}}
local ns={
 LayoutManager={Register=function() return true end},
 ThemeManager={
  GetActiveThemeID=function() return 'darkobsidian' end,
 },
}
ns.ThemeManager.GetTextureFor=function() return 'border:'..ns.MinimapModule:GetShape() end
assert(loadfile('Modules/Minimap/Minimap.lua'))('ArmoryPrototype',ns)
assert(ns.MinimapModule:Initialize())
local handle,border
for _,widget in ipairs(ui.widgets) do
 if widget.scripts.OnDragStop then handle=widget end
 if widget.texture=='border:Circle' then border=widget end
end
assert(handle and border)
handle.scripts.OnDragStop()
local cfg=ArmoryPrototypeDB.minimapModule
assert(math.abs(cfg.x-40/1200)<.00001 and math.abs(cfg.y-40/800)<.00001,
 'drag positions must be normalized in UIParent coordinates')
ns.MinimapModule:RefreshProfile()
local _,_,_,x,y=Minimap:GetPoint()
assert(math.abs(x-50)<.00001 and math.abs(y-50)<.00001,
 'profile position must restore using the minimap effective scale')
assert(ns.MinimapModule:SetShape('Square'))
assert(Minimap.mask=='Interface\\Buttons\\WHITE8X8' and border.texture=='border:Square')
ArmoryPrototypeDB.layouts={Minimap={'CENTER','UIParent','CENTER',11,12}}
Minimap:ClearAllPoints()
Minimap:SetPoint('CENTER',UIParent,'CENTER',11,12)
ns.MinimapModule:RefreshProfile()
_,_,_,x,y=Minimap:GetPoint()
assert(x==11 and y==12,'layout editor position must take precedence over legacy drag position')
print('Minimap profile, shape and scale tests passed.')
