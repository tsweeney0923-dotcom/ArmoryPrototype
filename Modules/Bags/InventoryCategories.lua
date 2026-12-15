-- Armory categories: presentation-only grouping; never moves actual items.
local _,ns=...
ns.InventoryCategories=ns.InventoryCategories or {}
local C=ns.InventoryCategories
C.order={'Hearthstones','Consumables','Equipment','Crafting','Quest','Junk','Other'}
local function secret(v) return type(issecretvalue)=='function' and issecretvalue(v) end
function C:Classify(item)
 if not item then return 'Other' end
 local id=item.id
 if type(id)~='number' or secret(id) then return 'Other' end
 if id==6948 then return 'Hearthstones' end
 local info=(C_Item and C_Item.GetItemInfo) or GetItemInfo
 if type(info)~='function' then return 'Other' end
 local ok,_,_,quality,_,_,class=pcall(info,id)
 if not ok or secret(quality) or secret(class) then return 'Other' end
 if quality==0 then return 'Junk' end
 if class=='Armor' or class=='Weapon' then return 'Equipment' end
 if class=='Consumable' then return 'Consumables' end
 if class=='Trade Goods' then return 'Crafting' end
 if class=='Quest' then return 'Quest' end
 return 'Other'
end
function C:Group(items)
 local groups={}
 for _,name in ipairs(self.order) do groups[name]={} end
 for _,item in ipairs(items) do
  local cat=self:Classify(item)
  table.insert(groups[cat] or groups.Other,item)
 end
 return groups
end

-- Profile-owned presentation rules; staging is independent of account-wide item cache.
local OPTIONS={['None']=true,['Expansion']=true,['Type']=true,['Slot']=true,['Quality']=true,['Upgrade Track']=true}
local pending={}
local confirmedSharedLayouts={}
local LAYOUT_DEFAULTS={
 layoutMode='automatic',
 fixedCategoryColumns=2,
 itemsPerRow=4,
 preferredMaxCategoryRows=4,
 horizontalSpacing=8,
 verticalSpacing=8,
 itemSize=36,
 itemPadding=4,
 qualityBorders=true,
 windowWidth=500,
 windowHeight=565,
 snapToGrid=false,
}
local LAYOUT_RANGES={
 fixedCategoryColumns={1,6,1},
 itemsPerRow={1,12,1},
 preferredMaxCategoryRows={1,12,1},
 horizontalSpacing={0,32,1},
 verticalSpacing={0,32,1},
 itemSize={24,64,2},
 itemPadding={0,16,1},
 windowWidth={330,1200,1},
 windowHeight={300,900,1},
}
local function config()
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 ArmoryPrototypeDB.inventoryUI=ArmoryPrototypeDB.inventoryUI or {}
 local cfg=ArmoryPrototypeDB.inventoryUI
 cfg.profileGroups=cfg.profileGroups or {}
 local pm=ns.ProfileManager
 local name=pm and pm.GetActiveProfileName and pm:GetActiveProfileName() or 'Default'
 cfg.profileGroups[name]=cfg.profileGroups[name] or {}
 cfg.groupBy=cfg.profileGroups[name]
 return cfg
end
local function normalizeLayoutValue(key,value)
 if key=='layoutMode' then
  if value=='automatic' or value=='fixed' then return value end
  return nil
 end
 if key=='qualityBorders' or key=='snapToGrid' then
  if type(value)=='boolean' then return value end
  return nil
 end
 local range=LAYOUT_RANGES[key]
 if not range then return nil end
 local number=tonumber(value)
 if not number or number~=number or number==math.huge or number==-math.huge then return nil end
 local minimum,maximum,step=range[1],range[2],range[3]
 number=math.floor((number-minimum)/step+.5)*step+minimum
 return math.max(minimum,math.min(maximum,number))
end
local function activeEditableProfile()
 local pm=ns.ProfileManager
 if not pm or not pm.GetActiveProfileName then return nil,'Active profile is unavailable.' end
 local name=pm:GetActiveProfileName()
 if not name then return nil,'Active profile is unavailable.' end
 if name=='Default' then return nil,'Default profile is read-only.' end
 if pm.Initialize then
  local profile=pm:Initialize().profiles[name]
  if not profile then return nil,'Active profile was not found.' end
  if profile.protected then return nil,'Protected profiles are read-only.' end
 end
 if pm.IsSharedProfile and pm:IsSharedProfile(name) and not confirmedSharedLayouts[name] then
  return nil,'Shared profile layout edits require confirmation.'
 end
 return name
end
-- Shared with CategoryEngine.lua so every profile-owned write uses one guard
-- (Default/protected profiles are read-only; shared profiles need confirmation).
C.ActiveEditableProfile=activeEditableProfile
C.ProfileConfig=config

-- Window positions are profile-owned (CENTER offsets from UIParent). The Default
-- profile never persists positions; it keeps them for the current session only.
local sessionPositions={}
local WINDOW_KEYS={inventory=true,characterBank=true,warbandBank=true}
local function currentProfileName()
 local pm=ns.ProfileManager
 return pm and pm.GetActiveProfileName and pm:GetActiveProfileName() or 'Default'
end
function C:GetWindowPosition(key)
 if not WINDOW_KEYS[key] then return nil end
 local name=currentProfileName()
 local cfg=ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
 local saved=name~='Default' and type(cfg)=='table' and type(cfg.profilePositions)=='table'
  and type(cfg.profilePositions[name])=='table' and cfg.profilePositions[name][key] or nil
 if type(saved)=='table' and type(saved.x)=='number' and type(saved.y)=='number'
  and saved.x==saved.x and saved.y==saved.y then
  return saved.x,saved.y
 end
 local session=sessionPositions[name] and sessionPositions[name][key]
 if session then return session.x,session.y end
 return nil
end
function C:SetWindowPosition(key,x,y)
 if not WINDOW_KEYS[key] or type(x)~='number' or type(y)~='number' or x~=x or y~=y then
  return false,'Invalid window position.'
 end
 x,y=math.floor(x+.5),math.floor(y+.5)
 local name=currentProfileName()
 sessionPositions[name]=sessionPositions[name] or {}
 sessionPositions[name][key]={x=x,y=y}
 local editable,message=activeEditableProfile()
 if not editable then return false,message end
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 local cfg=ArmoryPrototypeDB.inventoryUI
 if type(cfg)~='table' then cfg={};ArmoryPrototypeDB.inventoryUI=cfg end
 if type(cfg.profilePositions)~='table' then cfg.profilePositions={} end
 if type(cfg.profilePositions[editable])~='table' then cfg.profilePositions[editable]={} end
 cfg.profilePositions[editable][key]={x=x,y=y}
 sessionPositions[name][key]=nil
 return true
end
function C:ClearWindowPosition(key)
 local name=currentProfileName()
 if sessionPositions[name] then sessionPositions[name][key]=nil end
 local editable=activeEditableProfile()
 local cfg=ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
 if editable and type(cfg)=='table' and type(cfg.profilePositions)=='table'
  and type(cfg.profilePositions[editable])=='table' then
  cfg.profilePositions[editable][key]=nil
 end
end
-- Anchors a frame from the stored profile position; returns false if none is stored.
local clampTargets=setmetatable({},{__mode='k'})
local clampEvents=CreateFrame('Frame')
clampEvents:RegisterEvent('UI_SCALE_CHANGED')
clampEvents:RegisterEvent('DISPLAY_SIZE_CHANGED')
clampEvents:SetScript('OnEvent',function()
 for frame in pairs(clampTargets) do
  if frame:IsShown() then C:ClampToScreen(frame) end
 end
end)
function C:ApplyWindowPosition(key,frame)
 if not frame or (InCombatLockdown and InCombatLockdown()) then return false end
 local x,y=self:GetWindowPosition(key)
 if not x then return false end
 frame:ClearAllPoints()
 local scale=(frame:GetEffectiveScale() or 1)/(UIParent:GetEffectiveScale() or 1)
 if scale<=0 then scale=1 end
 frame:SetPoint('CENTER',UIParent,'CENTER',x/scale,y/scale)
 self:ClampToScreen(frame)
 return true
end
-- Keeps a whole movable window inside UIParent. Offsets stay in the frame's own scale
-- units, so no extra UI-scale multiplication is applied. Returns true if it moved.
function C:ClampToScreen(frame,margin)
 if not frame then return false end
 clampTargets[frame]=true
 if InCombatLockdown and InCombatLockdown() then return false end
 local left,right,top,bottom=frame:GetLeft(),frame:GetRight(),frame:GetTop(),frame:GetBottom()
 if type(left)~='number' or type(right)~='number' or type(top)~='number' or type(bottom)~='number' then
  return false
 end
 local ratio=(frame:GetEffectiveScale() or 1)/(UIParent:GetEffectiveScale() or 1)
 if ratio<=0 then ratio=1 end
 margin=margin or 0
 local screenW,screenH=UIParent:GetWidth() or 0,UIParent:GetHeight() or 0
 left,right,top,bottom=left*ratio,right*ratio,top*ratio,bottom*ratio
 local dx,dy=0,0
 if right>screenW-margin then dx=screenW-margin-right end
 if left+dx<margin then dx=margin-left end
 if top>screenH-margin then dy=screenH-margin-top end
 if bottom+dy<margin then dy=margin-bottom end
 if dx==0 and dy==0 then return false end
 frame:ClearAllPoints()
 frame:SetPoint('TOPLEFT',UIParent,'BOTTOMLEFT',(left+dx)/ratio,(top+dy)/ratio)
 return true
end
-- Saves the frame's current position on drag release.
function C:CaptureWindowPosition(key,frame)
 local cx,cy=frame:GetCenter()
 local ux,uy=UIParent:GetCenter()
 if type(cx)~='number' or type(ux)~='number' then return false end
 local scale=(frame:GetEffectiveScale() or 1)/(UIParent:GetEffectiveScale() or 1)
 return self:SetWindowPosition(key,(cx*scale)-ux,(cy*scale)-uy)
end

function C:GetLayoutSettings()
 local cfg=ArmoryPrototypeDB and type(ArmoryPrototypeDB.inventoryUI)=='table'
  and ArmoryPrototypeDB.inventoryUI or {}
 local pm=ns.ProfileManager
 local name=pm and pm.GetActiveProfileName and pm:GetActiveProfileName() or 'Default'
 local saved=name~='Default' and type(cfg.profileLayouts)=='table' and cfg.profileLayouts[name] or nil
 local settings={}
 for key,default in pairs(LAYOUT_DEFAULTS) do
  local value
  if type(saved)=='table' then value=normalizeLayoutValue(key,saved[key]) end
  if value==nil then value=default end
  settings[key]=value
 end
 if type(saved)~='table' or normalizeLayoutValue('windowWidth',saved.windowWidth)==nil then
  settings.windowWidth=normalizeLayoutValue('windowWidth',cfg.width) or LAYOUT_DEFAULTS.windowWidth
 end
 if type(saved)~='table' or normalizeLayoutValue('windowHeight',saved.windowHeight)==nil then
  settings.windowHeight=normalizeLayoutValue('windowHeight',cfg.height) or LAYOUT_DEFAULTS.windowHeight
 end
 return settings
end
function C:ConfirmSharedLayoutEditing(name)
 local pm=ns.ProfileManager
 if not pm or not pm.GetActiveProfileName then return false,'Active profile is unavailable.' end
 if name~=pm:GetActiveProfileName() then return false,'Active profile changed.' end
 if name=='Default' then return false,'Default profile is read-only.' end
 if pm.Initialize then
  local profile=pm:Initialize().profiles[name]
  if not profile then return false,'Active profile was not found.' end
  if profile.protected then return false,'Protected profiles are read-only.' end
 end
 if pm.IsSharedProfile and pm:IsSharedProfile(name) then confirmedSharedLayouts[name]=true end
 return true
end
function C:NeedsSharedLayoutConfirmation(name)
 local pm=ns.ProfileManager
 return pm and pm.IsSharedProfile and pm:IsSharedProfile(name) and not confirmedSharedLayouts[name] or false
end
function C:SetLayoutOption(key,value)
 local normalized=normalizeLayoutValue(key,value)
 if normalized==nil then return false,'Invalid inventory layout setting.' end
 local name,message=activeEditableProfile()
 if not name then return false,message end
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 local cfg=ArmoryPrototypeDB.inventoryUI
 if type(cfg)~='table' then cfg={};ArmoryPrototypeDB.inventoryUI=cfg end
 if type(cfg.profileLayouts)~='table' then cfg.profileLayouts={} end
 if type(cfg.profileLayouts[name])~='table' then cfg.profileLayouts[name]={} end
 cfg.profileLayouts[name][key]=normalized
 return true
end
function C:ResetLayout()
 local name,message=activeEditableProfile()
 if not name then return false,message end
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 local cfg=ArmoryPrototypeDB.inventoryUI
 if type(cfg)~='table' then cfg={};ArmoryPrototypeDB.inventoryUI=cfg end
 if type(cfg.profileLayouts)~='table' then cfg.profileLayouts={} end
 local defaults={}
 for key,value in pairs(LAYOUT_DEFAULTS) do defaults[key]=value end
 cfg.profileLayouts[name]=defaults
 return true
end
local BANK_LAYOUT_DEFAULTS={
 layoutMode='automatic',
 fixedCategoryColumns=2,
 itemsPerRow=10,
 preferredMaxCategoryRows=8,
 horizontalSpacing=4,
 verticalSpacing=8,
 itemSize=40,
 itemPadding=4,
 qualityBorders=true,
 windowWidth=520,
 windowHeight=540,
 snapToGrid=false,
 cacheView='cachedAndLive'
}
function C:GetBankLayoutSettings(bankType)
 local cfg=ArmoryPrototypeDB and type(ArmoryPrototypeDB.inventoryUI)=='table'
  and ArmoryPrototypeDB.inventoryUI or {}
 local pm=ns.ProfileManager
 local name=pm and pm.GetActiveProfileName and pm:GetActiveProfileName() or 'Default'
 local bankKey=bankType=='Warband' and 'warbandBankLayouts' or 'characterBankLayouts'
 local saved=name~='Default' and type(cfg[bankKey])=='table' and cfg[bankKey][name] or nil
 local settings={}
 for key,default in pairs(BANK_LAYOUT_DEFAULTS) do
  if type(saved)=='table' and saved[key]~=nil then
   if key=='layoutMode' then
    settings[key]=saved[key]=='fixed' and 'fixed' or 'automatic'
   elseif key=='qualityBorders' or key=='snapToGrid' then
    settings[key]=saved[key]==true
   elseif key=='cacheView' then
    settings[key]=saved[key]=='liveOnly' and 'liveOnly' or 'cachedAndLive'
   elseif LAYOUT_RANGES[key] then
    settings[key]=normalizeLayoutValue(key,saved[key]) or default
   else
    settings[key]=saved[key]
   end
  else
   settings[key]=default
  end
 end
 return settings
end
function C:SetBankLayoutOption(bankType,key,value)
 local name,message=activeEditableProfile()
 if not name then return false,message end
 if BANK_LAYOUT_DEFAULTS[key]==nil then return false,'Invalid bank layout setting.' end
 local normalized
 if key=='layoutMode' then
  normalized=(value=='automatic' or value=='fixed') and value or nil
 elseif key=='qualityBorders' or key=='snapToGrid' then
  normalized=type(value)=='boolean' and value or nil
 elseif key=='cacheView' then
  normalized=(value=='liveOnly' or value=='cachedAndLive') and value or nil
 elseif LAYOUT_RANGES[key] then
  normalized=normalizeLayoutValue(key,value)
 end
 if normalized==nil then return false,'Invalid bank layout setting.' end
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 local cfg=ArmoryPrototypeDB.inventoryUI
 if type(cfg)~='table' then cfg={};ArmoryPrototypeDB.inventoryUI=cfg end
 local bankKey=bankType=='Warband' and 'warbandBankLayouts' or 'characterBankLayouts'
 cfg[bankKey]=type(cfg[bankKey])=='table' and cfg[bankKey] or {}
 cfg[bankKey][name]=type(cfg[bankKey][name])=='table' and cfg[bankKey][name] or {}
 cfg[bankKey][name][key]=normalized
 return true
end
function C:ResetBankLayout(bankType)
 local name,message=activeEditableProfile()
 if not name then return false,message end
 ArmoryPrototypeDB=ArmoryPrototypeDB or {}
 local cfg=ArmoryPrototypeDB.inventoryUI
 if type(cfg)~='table' then cfg={};ArmoryPrototypeDB.inventoryUI=cfg end
 local bankKey=bankType=='Warband' and 'warbandBankLayouts' or 'characterBankLayouts'
 cfg[bankKey]=type(cfg[bankKey])=='table' and cfg[bankKey] or {}
 local defaults={}
 for key,value in pairs(BANK_LAYOUT_DEFAULTS) do defaults[key]=value end
 cfg[bankKey][name]=defaults
 return true
end
-- Move all profile-owned inventory and bank settings when a profile is renamed.
-- Destination profiles are normally rejected by ProfileManager before this call.
local PROFILE_LAYOUT_FIELDS={'profilePositions','profileCategories','profileGroups',
 'profileLayouts','characterBankLayouts','warbandBankLayouts'}
function C:RenameProfileLayout(oldName,newName)
 if type(oldName)~='string' or type(newName)~='string' or oldName==newName
  or oldName=='Default' or newName=='Default' then return false end
 local cfg=ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
 if type(cfg)~='table' then return true end
 -- Preflight every collection so a collision cannot cause a partial migration.
 for _,field in ipairs(PROFILE_LAYOUT_FIELDS) do
  local map=cfg[field]
  if type(map)=='table' and map[oldName]~=nil and map[newName]~=nil then
   return false,'Destination inventory layout already exists.'
  end
 end
 for _,field in ipairs(PROFILE_LAYOUT_FIELDS) do
  local map=cfg[field]
  if type(map)=='table' and map[oldName]~=nil then
   map[newName]=map[oldName]
   map[oldName]=nil
  end
 end
 return true
end

-- Called only after ProfileManager has validated and confirmed profile deletion.
-- Never remove account-wide inventoryCache or the protected Default profile.
function C:DeleteProfileLayout(name)
 if type(name)~='string' or name=='Default' then return false end
 local cfg=ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
 if type(cfg)~='table' then return true end
 for _,field in ipairs(PROFILE_LAYOUT_FIELDS) do
  if type(cfg[field])=='table' then cfg[field][name]=nil end
 end
 return true
end
function C:GetGroupBy(category)
 return pending[category] or config().groupBy[category] or 'None'
end
function C:SetPreviewGroupBy(category,value)
 if not OPTIONS[value] then return false end
 pending[category]=value
 return true
end
function C:ApplyPreview()
 local cfg=config()
 for category,value in pairs(pending) do cfg.groupBy[category]=value end
 pending={}
end
function C:DiscardPreview() pending={} end
function C:PreviewDescription(category)
 local option=self:GetGroupBy(category)
 local samples={['None']='All items',Expansion='Midnight / The War Within',Type='Armor / Weapons',Slot='Head / Chest / Legs',Quality='Epic / Rare / Uncommon',['Upgrade Track']='Champion / Hero / Myth'}
 return samples[option] or 'All items'
end
function C:GroupKey(item,category)
 local choice=self:GetGroupBy(category)
 if choice=='None' then return nil end
 if choice=='Quality' then
  local quality=type(item.quality)=='number' and item.quality or 1
  return ({[0]='Poor',[1]='Common',[2]='Uncommon',[3]='Rare',[4]='Epic',[5]='Legendary'})[quality] or 'Other'
 end
 if not item.id or secret(item.id) then return 'Unknown' end
 if choice=='Type' or choice=='Slot' then
  local fn=(C_Item and C_Item.GetItemInfo) or GetItemInfo
  if type(fn)~='function' then return 'Unknown' end
  local ok,_,_,_,_,_,typeName,subtype,_,equipLoc=pcall(fn,item.id)
  if not ok then return 'Unknown' end
  local value=choice=='Type' and (subtype or typeName) or equipLoc
  return not secret(value) and value and value~='' and tostring(value) or 'Unknown'
 end
 if choice=='Expansion' then
  if C_Item and type(C_Item.GetItemInfo)=='function' then
   -- expansionID is the 15th GetItemInfo return.
   local ok,expansion=pcall(function() return select(15,C_Item.GetItemInfo(item.id)) end)
   if ok and type(expansion)=='number' and not secret(expansion) then
    local label=_G['EXPANSION_NAME'..tostring(expansion)]
    if type(label)=='string' and label~='' then return label end
    local fallback={[0]='Classic',[1]='The Burning Crusade',[2]='Wrath of the Lich King',[3]='Cataclysm',[4]='Mists of Pandaria',[5]='Warlords of Draenor',[6]='Legion',[7]='Battle for Azeroth',[8]='Shadowlands',[9]='Dragonflight',[10]='The War Within',[11]='Midnight'}
    return fallback[expansion] or ('Unknown expansion ('..expansion..')')
   end
  end
 end
 -- Upgrade track requires a supported, verified upgrade API.
 return 'Unknown'
end
