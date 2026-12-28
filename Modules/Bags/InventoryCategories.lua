-- Armory categories: presentation-only grouping; never moves actual items.
local _,ns=...
ns.InventoryCategories=ns.InventoryCategories or {}
local C=ns.InventoryCategories
C.order={
 'Equipped Gear','Equipment','Equipment Sets','Upgrade Candidates','Bind on Equip','Soulbound','Warbound',
 'Weapons','Armor','Accessories','Profession Tools','Profession Equipment',
 'Consumables','Food and Drink','Potions','Flasks','Containers',
 'Crafting','Crafting Reagents','Profession Knowledge','Enchantments','Gems','Optional Reagents',
 'Crafting / Herbs','Crafting / Ore and Stone','Crafting / Cloth',
 'Crafting / Leather and Scales','Crafting / Gems',
 'Crafting / Enchanting Materials','Crafting / Engineering Materials',
 'Crafting / Inscription Materials','Crafting / Cooking Ingredients',
 'Crafting / Other Reagents',
 'Recipes','Recipes / Alchemy','Recipes / Blacksmithing',
 'Recipes / Enchanting','Recipes / Engineering','Recipes / Inscription',
 'Recipes / Jewelcrafting','Recipes / Leatherworking','Recipes / Tailoring',
 'Recipes / Cooking','Recipes / Fishing','Recipes / Other Professions',
 'Profession / Alchemy','Profession / Blacksmithing','Profession / Enchanting',
 'Profession / Engineering','Profession / Herbalism','Profession / Inscription',
 'Profession / Jewelcrafting','Profession / Leatherworking','Profession / Mining',
 'Profession / Skinning','Profession / Tailoring','Profession / Cooking',
 'Profession / Fishing','Profession / Other',
 'Quest Items','Toys','Mount-related Items','Collections','Junk','Miscellaneous','Unclassified'
}
C.legacyAliases={Hearthstones='Consumables',Quest='Quest Items',Other='Miscellaneous'}
local function secret(v) return type(issecretvalue)=='function' and issecretvalue(v) end
-- Individually verified knowledge-granting item IDs; unlisted items use normal classification.
local professionKnowledgeItems={
 [201712]=true, [202011]=true, [245763]=true, [259190]=true, [274515]=true,
}
local function enumValue(enumName,name,fallback)
 local values=Enum and Enum[enumName]
 local value=type(values)=='table' and values[name]
 if type(value)=='number' and not secret(value) then return value end
 return fallback
end
local function classifyItem(item)
 if not secret(item.equipped) and item.equipped==true then return 'Equipped Gear' end
 local quality=item.quality
 local poor=type(quality)=='number' and not secret(quality) and quality==0
 local facts=ns.ItemClassification and ns.ItemClassification:GetItemFacts(item)
 local classID=facts and facts.classID
 local subclassID=facts and facts.subclassID
 local itemQuality=facts and facts.quality
 if type(quality)~='number' and type(itemQuality)=='number' and not secret(itemQuality) then
  poor=itemQuality==0
 end
 local quest=enumValue('ItemClass','Questitem',12)
 if classID==quest or (not secret(item.questItem) and item.questItem==true) then return 'Quest Items' end
 if not secret(item.id) and type(item.id)=='number' and professionKnowledgeItems[item.id] then
  return 'Profession Knowledge'
 end
 if not secret(item.inEquipmentSet) and item.inEquipmentSet==true then return 'Equipment Sets' end
 if not secret(item.canUpgrade) and item.canUpgrade==true then return 'Upgrade Candidates' end
 if facts and facts.isToy==true then return 'Toys' end
 if classID==nil then
  if poor then return 'Junk' end
  local className=facts and facts.itemType
  if className=='Armor' or className=='Weapon' then return 'Equipment' end
  if className=='Consumable' then return 'Consumables' end
  if className=='Trade Goods' then return 'Crafting / Other Reagents' end
  if className=='Quest' then return 'Quest Items' end
  if className=='Recipe' then return 'Recipes / Other Professions' end
  return 'Unclassified'
 end

 local consumable=enumValue('ItemClass','Consumable',0)
 local container=enumValue('ItemClass','Container',1)
 local weapon=enumValue('ItemClass','Weapon',2)
 local gem=enumValue('ItemClass','Gem',3)
 local armor=enumValue('ItemClass','Armor',4)
 local reagent=enumValue('ItemClass','Reagent',5)
 local tradeGoods=enumValue('ItemClass','Tradegoods',7)
 local enhancement=enumValue('ItemClass','ItemEnhancement',8)
 local recipe=enumValue('ItemClass','Recipe',9)
 local profession=enumValue('ItemClass','Profession',16)
 local miscellaneous=enumValue('ItemClass','Miscellaneous',15)
 local battlePet=enumValue('ItemClass','Battlepet',17)

 if poor then return 'Junk' end
 local equipSlot=facts and facts.equipSlot
 if equipSlot=='INVTYPE_PROFESSION_TOOL' then return 'Profession Tools' end
 if equipSlot=='INVTYPE_PROFESSION_GEAR' then return 'Profession Equipment' end
 if classID==weapon or classID==armor then
  local bound=not secret(item.isBound) and item.isBound
  local warbound=not secret(item.warbound) and item.warbound
  local bind=Enum and Enum.ItemBind
  local bindType=facts and facts.bindType
  if warbound==true then return 'Warbound' end
  if type(bind)=='table' and type(bindType)=='number' and not secret(bindType) then
   if bound==false and type(bind.OnEquip)=='number' and bindType==bind.OnEquip then
    return 'Bind on Equip'
   end
   if bound==true and (
    (type(bind.OnAcquire)=='number' and bindType==bind.OnAcquire)
    or (type(bind.OnEquip)=='number' and bindType==bind.OnEquip)
    or (type(bind.OnUse)=='number' and bindType==bind.OnUse)
    or (warbound==false and type(bind.ToBnetAccountUntilEquipped)=='number'
     and bindType==bind.ToBnetAccountUntilEquipped)) then
    return 'Soulbound'
   end
  end
 end
 if classID==weapon then return 'Weapons' end
 if classID==armor then
  if equipSlot=='INVTYPE_FINGER' or equipSlot=='INVTYPE_NECK' or equipSlot=='INVTYPE_TRINKET' then
   return 'Accessories'
  end
  return 'Armor'
 end
 if classID==container then return 'Containers' end
 if classID==consumable then
  if subclassID==enumValue('ItemConsumableSubclass','Potion',1) then return 'Potions' end
  if subclassID==enumValue('ItemConsumableSubclass','Flasksphials',3) then return 'Flasks' end
  if subclassID==enumValue('ItemConsumableSubclass','Fooddrink',5) then return 'Food and Drink' end
  return 'Consumables'
 end
 if classID==recipe then
  local recipeCategories={
   [enumValue('ItemRecipeSubclass','Alchemy',6)]='Recipes / Alchemy',
   [enumValue('ItemRecipeSubclass','Blacksmithing',4)]='Recipes / Blacksmithing',
   [enumValue('ItemRecipeSubclass','Enchanting',8)]='Recipes / Enchanting',
   [enumValue('ItemRecipeSubclass','Engineering',3)]='Recipes / Engineering',
   [enumValue('ItemRecipeSubclass','Inscription',11)]='Recipes / Inscription',
   [enumValue('ItemRecipeSubclass','Jewelcrafting',10)]='Recipes / Jewelcrafting',
   [enumValue('ItemRecipeSubclass','Leatherworking',1)]='Recipes / Leatherworking',
   [enumValue('ItemRecipeSubclass','Tailoring',2)]='Recipes / Tailoring',
   [enumValue('ItemRecipeSubclass','Cooking',5)]='Recipes / Cooking',
   [enumValue('ItemRecipeSubclass','Fishing',9)]='Recipes / Fishing'
  }
  return recipeCategories[subclassID] or 'Recipes / Other Professions'
 end
 if classID==profession then
  local professions={
   [enumValue('ItemProfessionSubclass','Alchemy',2)]='Profession / Alchemy',
   [enumValue('ItemProfessionSubclass','Blacksmithing',0)]='Profession / Blacksmithing',
   [enumValue('ItemProfessionSubclass','Enchanting',8)]='Profession / Enchanting',
   [enumValue('ItemProfessionSubclass','Engineering',7)]='Profession / Engineering',
   [enumValue('ItemProfessionSubclass','Herbalism',3)]='Profession / Herbalism',
   [enumValue('ItemProfessionSubclass','Inscription',12)]='Profession / Inscription',
   [enumValue('ItemProfessionSubclass','Jewelcrafting',11)]='Profession / Jewelcrafting',
   [enumValue('ItemProfessionSubclass','Leatherworking',1)]='Profession / Leatherworking',
   [enumValue('ItemProfessionSubclass','Mining',5)]='Profession / Mining',
   [enumValue('ItemProfessionSubclass','Skinning',10)]='Profession / Skinning',
   [enumValue('ItemProfessionSubclass','Tailoring',6)]='Profession / Tailoring',
   [enumValue('ItemProfessionSubclass','Cooking',4)]='Profession / Cooking',
   [enumValue('ItemProfessionSubclass','Fishing',9)]='Profession / Fishing'
  }
  return professions[subclassID] or 'Profession / Other'
 end
 if classID==battlePet then return 'Collections' end
 if classID==miscellaneous then
  local companion=enumValue('ItemMiscellaneousSubclass','CompanionPet',2)
  local mount=enumValue('ItemMiscellaneousSubclass','Mount',5)
  local mountEquipment=enumValue('ItemMiscellaneousSubclass','MountEquipment',6)
  if subclassID==mount or subclassID==mountEquipment then return 'Mount-related Items' end
  if subclassID==companion then return 'Collections' end
 end
 if classID==gem then return 'Gems' end
 if classID==enhancement then return 'Enchantments' end
 if classID==reagent then
  return facts and facts.isCraftingReagent==true and 'Crafting Reagents' or 'Crafting / Other Reagents'
 end
 if classID==tradeGoods then
  if subclassID==18 then return 'Optional Reagents' end
  -- Trade Goods subclass IDs are the classification returned by GetItemInfoInstant.
  local materialCategories={
   [1]='Crafting / Engineering Materials',
   [4]='Crafting / Gems',
   [5]='Crafting / Cloth',
   [6]='Crafting / Leather and Scales',
   [7]='Crafting / Ore and Stone',
   [8]='Crafting / Cooking Ingredients',
   [9]='Crafting / Herbs',
   [12]='Crafting / Enchanting Materials',
   [16]='Crafting / Inscription Materials'
  }
  return materialCategories[subclassID] or 'Crafting / Other Reagents'
 end
 if type(quality)=='number' and not secret(quality) and quality==0 then return 'Junk' end
 return 'Miscellaneous'
end
function C:Classify(item)
 if not item then return 'Unclassified' end
 local id=item.id
 if type(id)=='number' and not secret(id) and id==6948 then return 'Consumables' end
 return classifyItem(item)
end
function C:Group(items)
 local groups={}
 for _,name in ipairs(self.order) do groups[name]={} end
 for _,item in ipairs(items) do
  local cat=self:Classify(item)
  table.insert(groups[cat] or groups.Unclassified,item)
 end
 return groups
end

-- Profile-owned presentation rules; staging is independent of account-wide item cache.
local OPTIONS={['None']=true,['Expansion']=true,['Type']=true,['Slot']=true,['Quality']=true,
 ['Equipment Set']=true,['Upgrade Track']=true}
local pending={}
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
 recentLabels=false,
 recentHighlight=false,
 recentCategory=true,
 recentDuration=600,
 density='normal',
 showCategoryCounts=true,
 showFreeSpace=true,
 indicatorItemLevel=false,
 indicatorBoe=false,
 indicatorBoa=false,
 indicatorWarbound=false,
 indicatorQuest=false,
 indicatorJunk=false,
 windowWidth=500,
 windowHeight=565,
 snapToGrid=false,
 categoryPresentation='flat',
 viewMode='legacy',
 allItemsGrouping='Expansion',
}
local LAYOUT_RANGES={
 fixedCategoryColumns={1,6,1},
 itemsPerRow={1,12,1},
 preferredMaxCategoryRows={1,12,1},
 horizontalSpacing={0,32,1},
 verticalSpacing={0,32,1},
 itemSize={24,64,2},
 itemPadding={0,16,1},
 recentDuration={60,86400,60},
 windowWidth={330,nil,1},
 windowHeight={300,nil,1},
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
 if key=='viewMode' then
  if value=='legacy' or value=='category' or value=='unified' then return value end
  return nil
 end
 if key=='allItemsGrouping' then
  if value=='None' or value=='Expansion' or value=='Quality'
   or value=='Type' or value=='Item Level' then return value end
  return nil
 end
 if key=='categoryPresentation' then
  if value=='flat' or value=='hierarchical' or value=='expansion' then return value end
  return nil
 end
 if key=='layoutMode' then
  if value=='automatic' or value=='fixed' or value=='compact' or value=='rows' then return value end
  return nil
 end
 if key=='density' then
  if value=='normal' or value=='compact' or value=='expanded' then return value end
  return nil
 end
 if key=='qualityBorders' or key=='snapToGrid' or key=='recentLabels'
  or key=='recentHighlight' or key=='recentCategory' or key=='showCategoryCounts'
  or key=='showFreeSpace' or key=='indicatorItemLevel' or key=='indicatorBoe'
  or key=='indicatorBoa' or key=='indicatorWarbound' or key=='indicatorQuest'
  or key=='indicatorJunk' then
  if type(value)=='boolean' then return value end
  return nil
 end
 local range=LAYOUT_RANGES[key]
 if not range then return nil end
 local number=tonumber(value)
 if not number or number~=number or number==math.huge or number==-math.huge then return nil end
 local minimum,maximum,step=range[1],range[2],range[3]
 number=math.floor((number-minimum)/step+.5)*step+minimum
 return math.max(minimum,maximum and math.min(maximum,number) or number)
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
 return name
end
-- Shared with CategoryEngine.lua so every profile-owned write uses one guard
-- (Default/protected profiles remain read-only).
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
local resizeTargets=setmetatable({},{__mode='k'})
local screenBoundsPending=false
local clampEvents=CreateFrame('Frame')
clampEvents:RegisterEvent('UI_SCALE_CHANGED')
clampEvents:RegisterEvent('DISPLAY_SIZE_CHANGED')
clampEvents:RegisterEvent('PLAYER_REGEN_ENABLED')
clampEvents:SetScript('OnEvent',function(_,event)
 if event=='PLAYER_REGEN_ENABLED' and not screenBoundsPending then return end
 if InCombatLockdown and InCombatLockdown() then
  screenBoundsPending=true
  return
 end
 screenBoundsPending=false
 for frame in pairs(resizeTargets) do
  C:RefreshWindowResizeBounds(frame)
 end
 for frame in pairs(clampTargets) do
  if frame:IsShown() then C:ClampToScreen(frame) end
 end
end)
function C:GetWindowResizeBounds(frame)
 local parentScale=UIParent:GetEffectiveScale()
 local frameScale=frame:GetEffectiveScale()
 local ratio=parentScale/frameScale
 local maxWidth=math.max(1,math.floor((UIParent:GetWidth()-20)*ratio))
 local maxHeight=math.max(1,math.floor((UIParent:GetHeight()-20)*ratio))
 return math.min(330,maxWidth),math.min(300,maxHeight),maxWidth,maxHeight
end
function C:RefreshWindowResizeBounds(frame)
 if InCombatLockdown and InCombatLockdown() then
  screenBoundsPending=true
  return
 end
 local minWidth,minHeight,maxWidth,maxHeight=self:GetWindowResizeBounds(frame)
 frame:SetResizeBounds(minWidth,minHeight,maxWidth,maxHeight)
 local width=math.max(minWidth,math.min(maxWidth,frame:GetWidth()))
 local height=math.max(minHeight,math.min(maxHeight,frame:GetHeight()))
 local changed=width~=frame:GetWidth() or height~=frame:GetHeight()
 if changed then frame:SetSize(width,height) end
 self:ClampToScreen(frame)
 local callback=resizeTargets[frame]
 if changed and type(callback)=='function' then callback() end
 return minWidth,minHeight,maxWidth,maxHeight
end
function C:TrackWindowResizeBounds(frame,callback)
 resizeTargets[frame]=callback or true
 return self:RefreshWindowResizeBounds(frame)
end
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
function C:RenameProfileLayout(oldName,newName)
 local store=ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
 if type(store)=='table' then
  for _,field in ipairs({
   'profilePositions','profileLayouts','profileCategories','profileGroups',
   'characterBankLayouts','warbandBankLayouts'
  }) do
   local map=store[field]
   if type(map)=='table' and type(map[oldName])=='table' and map[newName]==nil then
    map[newName]=map[oldName]
    map[oldName]=nil
   end
  end
 end
 local cfg=ArmoryPrototypeDB and ArmoryPrototypeDB.inventoryUI
 local layouts=type(cfg)=='table' and cfg.profileLayouts
 if type(layouts)~='table' or type(layouts[oldName])~='table' then return end
 local source=layouts[oldName]
 if type(layouts[newName])=='table' then
  for key,value in pairs(layouts[newName]) do
   if source[key]==nil then source[key]=value end
  end
 end
 layouts[newName]=source
 layouts[oldName]=nil
end
local function savedGroupBy(groups,category)
 local value=groups[category]
 if value~=nil then return value end
 for alias,target in pairs(C.legacyAliases or {}) do
  if target==category and groups[alias]~=nil then return groups[alias] end
 end
end
function C:GetGroupBy(category)
 local preview=pending[currentProfileName()]
 local choice=(preview and preview[category]) or savedGroupBy(config().groupBy,category)
 return choice or 'None',choice~=nil
end
function C:SetPreviewGroupBy(category,value)
 if not OPTIONS[value] then return false end
 local profile=currentProfileName()
 pending[profile]=pending[profile] or {}
 pending[profile][category]=value
 return true
end
function C:ApplyPreview()
 local profile,message=activeEditableProfile()
 if not profile then return false,message end
 local cfg=config()
 for category,value in pairs(pending[profile] or {}) do cfg.groupBy[category]=value end
 pending[profile]=nil
 return true
end
function C:DiscardPreview() pending[currentProfileName()]=nil end
function C:PreviewDescription(category)
 local option=self:GetGroupBy(category)
 local samples={['None']='All items',Expansion='Midnight / The War Within',Type='Armor / Weapons',
  Slot='Head / Chest / Legs',Quality='Epic / Rare / Uncommon',['Equipment Set']='Set names / Unknown',
  ['Upgrade Track']='Champion / Hero / Myth'}
 return samples[option] or 'All items'
end
function C:GroupKey(item,category,grouping)
 local choice=grouping or self:GetGroupBy(category)
 if choice=='None' then return nil end
 if choice=='Equipment Set' then
  local names=item.equipmentSetNames
  if not secret(item.inEquipmentSet) and item.inEquipmentSet==true
   and not secret(names) and type(names)=='string' and names~='' then return names end
  return 'Unknown'
 end
 if choice=='Quality' then
  local quality=item.quality
  if secret(quality) or type(quality)~='number' then return 'Unknown' end
  return ({[0]='Poor',[1]='Common',[2]='Uncommon',[3]='Rare',[4]='Epic',[5]='Legendary'})[quality] or 'Other'
 end
 if not item.id or secret(item.id) then return 'Unknown' end
 if choice=='Type' or choice=='Slot' then
  local facts=ns.ItemClassification and ns.ItemClassification:GetItemFacts(item)
  if not facts then return 'Unknown' end
  local value=choice=='Type' and (facts.itemSubType or facts.itemType) or facts.equipSlot
  return value and tostring(value) or 'Unknown'
 end
 if choice=='Expansion' then
  local facts=ns.ItemClassification and ns.ItemClassification:GetItemFacts(item)
  local expansion=facts and facts.expansionID
  if type(expansion)=='number' then
   local label=_G['EXPANSION_NAME'..tostring(expansion)]
   if type(label)=='string' and label~='' then return label end
   local fallback={[0]='Classic',[1]='The Burning Crusade',[2]='Wrath of the Lich King',[3]='Cataclysm',[4]='Mists of Pandaria',[5]='Warlords of Draenor',[6]='Legion',[7]='Battle for Azeroth',[8]='Shadowlands',[9]='Dragonflight',[10]='The War Within',[11]='Midnight'}
   return fallback[expansion] or ('Unknown expansion ('..expansion..')')
  end
 end
 -- Upgrade track requires a supported, verified upgrade API.
 return 'Unknown'
end
