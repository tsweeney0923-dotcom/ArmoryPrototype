-- Enhanced QoL: presentation-only conveniences, not a separate ModuleManager module.
local _,ns=...
ns.EnhancedQoL=ns.EnhancedQoL or {}
local Q=ns.EnhancedQoL
local panel, label
local function safeNumber(v)
 if type(issecretvalue)=='function' and issecretvalue(v) then return nil end
 if type(v)=='number' and v==v and v~=math.huge and v~=-math.huge then return v end
 return nil
end
local function enabled(key)
 return ns.GetSetting and ns.GetSetting(key)==true
end
local function getDurability()
 if not enabled('qolDurabilityWarning') or type(GetInventoryItemDurability)~='function' then return nil end
 local lowest
 for slot=1,19 do
  local ok,cur,max=pcall(GetInventoryItemDurability,slot)
  cur,max=safeNumber(cur),safeNumber(max)
  if ok and cur and max and max>0 then
   local pct=100*cur/max
   if not lowest or pct<lowest then lowest=pct end
  end
 end
 local threshold=safeNumber(ns.GetSetting('qolWarningThreshold')) or 30
 if lowest and lowest<=threshold then return ('Durability: %d%%'):format(math.floor(lowest+.5)) end
 return nil
end
local function getCapacity()
 if not enabled('qolInventoryCapacity') or type(C_Container)~='table' then return nil end
 if type(C_Container.GetContainerNumSlots)~='function' or type(C_Container.GetContainerItemInfo)~='function' then return nil end
 local used,total=0,0
 for bag=0,5 do
  local ok,count=pcall(C_Container.GetContainerNumSlots,bag)
  count=ok and safeNumber(count) or nil
  if count and count>=0 and count<=100 then
   total=total+count
   for slot=1,count do
    local good,item=pcall(C_Container.GetContainerItemInfo,bag,slot)
    if good and not (type(issecretvalue)=='function' and issecretvalue(item)) then
     if item then used=used+1 end
    else return nil end
   end
  end
 end
 if total==0 then return nil end
 return ('Bags: %d/%d (%d free)'):format(used,total,total-used)
end
function Q:Refresh()
 if not panel then return end
 local parts={}
 local durability=getDurability()
 local capacity=getCapacity()
 if durability then parts[#parts+1]=durability end
 if capacity then parts[#parts+1]=capacity end
 label:SetText(table.concat(parts,'  |  '))
 panel:SetShown(#parts>0)
end
local function Build()
 if panel then return end
 panel=CreateFrame('Frame','ArmoryEnhancedQoLStatus',UIParent,'BackdropTemplate')
 panel:SetSize(370,26)
 panel:SetPoint('TOP',UIParent,'TOP',0,-100)
 panel:SetFrameStrata('LOW')
 panel:SetBackdrop({bgFile='Interface\\Buttons\\WHITE8X8',edgeFile='Interface\\Tooltips\\UI-Tooltip-Border',edgeSize=12})
 panel:SetBackdropColor(.045,.05,.07,.85)
 label=panel:CreateFontString(nil,'OVERLAY','GameFontNormal')
 label:SetPoint('CENTER',panel,'CENTER',0,0)
 label:SetFont(STANDARD_TEXT_FONT,11,'OUTLINE')
 label:SetTextColor(.94,.78,.47)
 panel:Hide()
 if ns.LayoutManager then ns.LayoutManager:Register('EnhancedQoLStatus',panel) end
end
local events=CreateFrame('Frame')
for _,e in ipairs({'PLAYER_LOGIN','PLAYER_ENTERING_WORLD','UPDATE_INVENTORY_DURABILITY','BAG_UPDATE_DELAYED','PLAYER_EQUIPMENT_CHANGED'}) do events:RegisterEvent(e) end
events:SetScript('OnEvent',function()
 if not panel then Build() end
 Q:Refresh()
end)
