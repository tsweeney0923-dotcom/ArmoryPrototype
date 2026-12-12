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
   local ok,_,_,_,_,_,_,_,_,_,_,_,_,_,expansion=pcall(C_Item.GetItemInfo,item.id)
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
