local events
local combat=false
CreateFrame=function()
 events={scripts={}}
 function events:RegisterEvent() end
 function events:SetScript(name,callback) self.scripts[name]=callback end
 return events
end
InCombatLockdown=function() return combat end
UIParent={
 width=1600,height=1000,scale=.8,
 GetWidth=function(self) return self.width end,
 GetHeight=function(self) return self.height end,
 GetEffectiveScale=function(self) return self.scale end
}
local ns={}
assert(loadfile('Modules/Bags/InventoryCategories.lua'))('ArmoryPrototype',ns)
local frame={width=2000,height=1600,scale=.4,shown=true}
function frame:GetWidth() return self.width end
function frame:GetHeight() return self.height end
function frame:GetEffectiveScale() return self.scale end
function frame:SetSize(width,height) self.width,self.height=width,height end
function frame:SetResizeBounds(...) self.bounds={...} end
function frame:GetLeft() return nil end
function frame:GetRight() return nil end
function frame:GetTop() return nil end
function frame:GetBottom() return nil end
function frame:IsShown() return self.shown end
local changed=0
local C=ns.InventoryCategories
C:TrackWindowResizeBounds(frame,function() changed=changed+1 end)
assert(frame.bounds[3]==3160 and frame.bounds[4]==1960)
assert(frame.width==2000 and frame.height==1600 and changed==0)
UIParent.width,UIParent.height=900,700
events.scripts.OnEvent(events,'DISPLAY_SIZE_CHANGED')
assert(frame.bounds[3]==1760 and frame.bounds[4]==1360)
assert(frame.width==1760 and frame.height==1360 and changed==1)
combat=true
UIParent.scale=.4
events.scripts.OnEvent(events,'UI_SCALE_CHANGED')
assert(frame.width==1760 and frame.height==1360, 'combat must defer protected sizing')
combat=false
events.scripts.OnEvent(events,'PLAYER_REGEN_ENABLED')
assert(frame.bounds[3]==880 and frame.bounds[4]==680)
assert(frame.width==880 and frame.height==680 and changed==2)
print('Window bounds tests passed.')
