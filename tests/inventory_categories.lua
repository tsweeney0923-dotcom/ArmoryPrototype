local namespace={}
local itemData={
 [11]={class=7,subclass=9,name='Herb reagent'},
 [12]={class=7,subclass=5,name='Cloth reagent'},
 [13]={class=7,subclass=7,name='Ore reagent'},
 [14]={class=7,subclass=6,name='Leather reagent'},
 [15]={class=7,subclass=4,name='Jewel reagent'},
 [16]={class=7,subclass=12,name='Enchant reagent'},
 [17]={class=7,subclass=1,name='Engineering part'},
 [18]={class=7,subclass=16,name='Inscription reagent'},
 [19]={class=7,subclass=8,name='Cooking ingredient'},
 [20]={class=7,subclass=10,name='Elemental reagent'},
 [21]={class=7,subclass=99,name='Unmapped trade good'},
 [22]={class=7,name='Trade good without subtype'},
 [23]={class=9,subclass=6,name='Alchemy recipe'},
 [24]={class=9,subclass=0,name='Generic recipe book'},
 [25]={class=9,subclass=7,name='First aid recipe'},
 [26]={class=9,name='Recipe without subtype'},
 [27]={class=15,subclass=5,name='Mount item'},
 [28]={class=17,subclass=0,name='Battle pet'},
 [29]={class=4,subclass=1,name='Armor'},
 [30]={class=0,subclass=1,name='Consumable'},
 [31]={class=12,subclass=0,name='Quest item'},
 [32]={class=15,subclass=4,name='Misc item'},
 [33]={name='Legacy collection'},
 [34]={class=9,subclass=4,name='Blacksmithing recipe'},
 [35]={class=9,subclass=8,name='Enchanting recipe'},
 [36]={class=9,subclass=3,name='Engineering recipe'},
 [37]={class=9,subclass=11,name='Inscription recipe'},
 [38]={class=9,subclass=10,name='Jewelcrafting recipe'},
 [39]={class=9,subclass=1,name='Leatherworking recipe'},
 [40]={class=9,subclass=2,name='Tailoring recipe'},
 [41]={class=9,subclass=5,name='Cooking recipe'},
 [42]={class=5,subclass=0,name='Reagent item'},
 [43]={class=8,subclass=0,name='Enhancement item'},
 [44]={class=3,subclass=0,name='Gem item'},
 [45]={class=15,subclass=2,name='Companion pet item'},
 [46]={class=15,subclass=0,name='Miscellaneous item'},
 [47]={class=7,subclass=9,name='Unassigned herb'},
 [48]={name='Legacy collection'},
 [49]={class=2,subclass=7,name='Sword'},
 [50]={class=4,subclass=0,name='Ring',equip='INVTYPE_FINGER'},
 [51]={class=0,subclass=3,name='Flask'},
 [52]={class=0,subclass=5,name='Food'},
 [53]={class=1,subclass=0,name='Bag'},
 [54]={class=4,subclass=0,name='Tool',equip='INVTYPE_PROFESSION_TOOL'},
 [55]={class=4,subclass=0,name='Profession gear',equip='INVTYPE_PROFESSION_GEAR'},
 [56]={class=7,subclass=18,name='Optional reagent'},
 [57]={class=15,subclass=4,name='Toy'},
 [58]={class=15,subclass=6,name='Mount equipment'},
 [59]={class=9,subclass=9,name='Fishing recipe'},
 [60]={class=5,subclass=0,name='Crafting reagent',crafting=true},
 [61]={class=15,subclass=4,name='Thalassian Treatise on Blacksmithing'},
 [62]={class=15,subclass=0,name='Glittering Phoenix Ember',quality=3},
 [63]={class=15,subclass=0,name='A Rolled-Up Pillow',quality=1},
 [64]={class=15,subclass=0,name='Pending item',pending=true},
 [201712]={class=15,subclass=4,name='Notebook of Crafting Knowledge'},
 [202011]={class=15,subclass=4,name='Elementally Charged Stone'},
 [245763]={class=15,subclass=4,name='Thalassian Treatise on Blacksmithing'},
 [259190]={class=15,subclass=4,name='Thalassian Whetstone'},
 [274515]={class=15,subclass=4,name='Demystifyin Blacksmithing'}
}
for subclass=0,12 do
 itemData[100+subclass]={class=16,subclass=subclass,name='Profession item'}
end

Enum={
 ItemClass={
  Consumable=0,Weapon=2,Gem=3,Armor=4,Reagent=5,Tradegoods=7,
  ItemEnhancement=8,Recipe=9,Questitem=12,Miscellaneous=15,Profession=16,Battlepet=17
 },
 ItemRecipeSubclass={
  Book=0,Leatherworking=1,Tailoring=2,Engineering=3,Blacksmithing=4,
  Cooking=5,Alchemy=6,FirstAid=7,Enchanting=8,Fishing=9,
  Jewelcrafting=10,Inscription=11
 },
 ItemMiscellaneousSubclass={Junk=0,Reagent=1,CompanionPet=2,Holiday=3,Other=4,Mount=5,MountEquipment=6}
}
C_Item={
 GetItemInfoInstant=function(id)
  local data=itemData[id]
  if not data then return nil end
  return id,'Item type','Item subtype',data.equip or '',1,data.class,data.subclass
 end,
 GetItemInfo=function(id)
  local data=itemData[id]
  if not data or data.pending then return nil end
  return data.name,'item:'..id,data.quality or 2,1,1,'Trade Goods','Other',20,'',1,0,
   data.class,data.subclass,nil,nil,nil,data.crafting
 end
}
C_ToyBox={GetToyInfo=function(id) if id==57 then return 57,'Toy' end end}
issecretvalue=function() return false end
CreateFrame=function()
 return setmetatable({},{
  __index=function() return function() end end
 })
end
ArmoryPrototypeDB={inventoryUI={
 profileCategories={Tester={
  custom={
   {name='Collections',rule='name:legacy collection',priority=1},
   {name='Manual',rule='name:herb',priority=99}
  },
  assignments={[11]='Manual',[31]='Quest'},
  order={'Collections','Hearthstones','Equipment','Quest','Other'},
  pinned={Quest=true,Collections=true},
  hidden={Quest=true,Collections=true},
  collapsed={Quest=true,Collections=true},
  sort={Quest='name',Collections='quality'}
 }},
 profileGroups={Tester={Quest='Quality',Collections='Type'}}
}}
namespace.ProfileManager={
 GetActiveProfileName=function() return 'Tester' end,
 IsSharedProfile=function() return true end
}

local function loadAddonFile(path)
 local chunk,err=loadfile(path)
 assert(chunk,err)
 chunk('ArmoryPrototype',namespace)
end
loadAddonFile('Core/Items/ItemClassification.lua')
loadAddonFile('Modules/Bags/InventoryCategories.lua')
loadAddonFile('Modules/Bags/CategoryEngine.lua')

local categories=namespace.InventoryCategories
assert(categories:SetLayoutOption('itemsPerRow', 8),
 'shared profile inventory layout should save without confirmation')
assert(categories:SetBankLayoutOption('Warband','itemsPerRow', 7),
 'shared profile bank layout should save without confirmation')
assert(categories:GetLayoutSettings().recentCategory == true)
assert(categories:GetLayoutSettings().recentDuration == 600)
assert(categories:SetLayoutOption('recentLabels', true))
assert(categories:SetLayoutOption('recentDuration', 1800))
assert(categories:SetLayoutOption('density', 'compact'))
assert(categories:SetLayoutOption('showCategoryCounts', false))
assert(categories:SetLayoutOption('showFreeSpace', false))
assert(categories:SetLayoutOption('windowWidth', 1800))
assert(categories:SetBankLayoutOption('Warband','windowHeight', 1100))
local layout = categories:GetLayoutSettings()
assert(layout.recentLabels and layout.recentDuration == 1800 and layout.density == 'compact')
assert(not layout.showCategoryCounts and not layout.showFreeSpace)
assert(layout.windowWidth==1800 and categories:GetBankLayoutSettings('Warband').windowHeight==1100)
assert(not categories:SetLayoutOption('density', 'invalid'))
assert(not categories:IsSubgroupCollapsed('Equipment','Dragonflight'))
assert(categories:SetSubgroupCollapsed('Equipment','Dragonflight',true))
assert(categories:IsSubgroupCollapsed('Equipment','Dragonflight'))
assert(not categories:IsSubgroupCollapsed('Equipment','Shadowlands'))
assert(categories:SetSubgroupCollapsed('Equipment','Dragonflight',false))
assert(categories:SetLayoutOption('layoutMode','compact'))
local placements,height=categories:PackCategoryBlocks({
 {width=100,height=300},{width=100,height=50},{width=100,height=50},
 {width=100,height=50}
},320,10,10)
assert(placements[1].x==0 and placements[2].x==110 and placements[3].x==220)
assert(placements[4].x==110 and placements[4].y==60 and height==300,
 'compact packing should fill space beneath a short category')
for i,a in ipairs(placements) do
 for j,b in ipairs(placements) do
  if i~=j then
   assert(a.x+a.width<=b.x or b.x+b.width<=a.x
    or a.y+a.height<=b.y or b.y+b.height<=a.y, 'category blocks must not overlap')
  end
 end
end
namespace.ProfileManager.GetActiveProfileName=function() return 'Default' end
assert(not categories:SetLayoutOption('recentLabels', true), 'Default layout must remain protected')
assert(categories:GetLayoutSettings().recentLabels == false)
namespace.ProfileManager.GetActiveProfileName=function() return 'Tester' end
assert(categories:GetLayoutSettings().recentLabels, 'layout options must remain profile-specific')
local function expect(actual,wanted,label)
 assert(actual==wanted,('%s: expected %s, got %s'):format(label,tostring(wanted),tostring(actual)))
end
local function categoryFor(id,name,quality)
 return categories:Classify({id=id,name=name,quality=quality})
end
expect(categories:Classify({id=29,inEquipmentSet=true}),'Equipment Sets','equipment-set membership')
expect(categories:Classify({id=29,equipped=true,inEquipmentSet=true,canUpgrade=true}),
 'Equipped Gear','equipped items take precedence over set and upgrade flags')
expect(categories:Classify({id=11,equipped=true}),'Manual','explicit assignment takes priority')
expect(categories:Classify({id=29,inEquipmentSet=true,canUpgrade=true}),'Equipment Sets','set priority')
expect(categories:Classify({id=29,canUpgrade=true}),'Upgrade Candidates','verified upgrade eligibility')
expect(categories:Classify({id=29,questItem=true,inEquipmentSet=true}),'Quest Items','live quest status takes priority')
expect(categories:Classify({id=29,inEquipmentSet=false}),'Armor','non-set equipment')
expect(categories:Classify({id=999,inEquipmentSet=true}),'Equipment Sets','known set with pending metadata')
expect(categories:Classify({id=31,inEquipmentSet=true}),'Quest Items','explicit quest assignment takes priority')
for _,id in ipairs({201712,202011,245763,259190,274515}) do
 expect(categories:Classify({id=id}),'Profession Knowledge','verified knowledge item '..id)
end
expect(categories:Classify({id=61}),'Miscellaneous','item name alone must not imply knowledge')
expect(categories:Classify({id=999,name='Thalassian Treatise on Blacksmithing'}),
 'Unclassified','unknown knowledge-like item must remain visible')

local materialCategories={
 [11]='Crafting / Herbs',
 [12]='Crafting / Cloth',
 [13]='Crafting / Ore and Stone',
 [14]='Crafting / Leather and Scales',
 [15]='Crafting / Gems',
 [16]='Crafting / Enchanting Materials',
 [17]='Crafting / Engineering Materials',
 [18]='Crafting / Inscription Materials',
 [19]='Crafting / Cooking Ingredients',
 [20]='Crafting / Other Reagents',
 [21]='Crafting / Other Reagents',
 [22]='Crafting / Other Reagents',
 [42]='Crafting / Other Reagents',
 [43]='Enchantments',
 [44]='Gems',
 [47]='Manual'
}
for id,expected in pairs(materialCategories) do
 local actual=categories:Classify({id=id})
 if id==11 then expected='Manual' end
 expect(actual,expected,'material '..id)
end

expect(categoryFor(23),'Recipes / Alchemy','profession recipe')
expect(categoryFor(34),'Recipes / Blacksmithing','blacksmithing recipe')
expect(categoryFor(35),'Recipes / Enchanting','enchanting recipe')
expect(categoryFor(36),'Recipes / Engineering','engineering recipe')
expect(categoryFor(37),'Recipes / Inscription','inscription recipe')
expect(categoryFor(38),'Recipes / Jewelcrafting','jewelcrafting recipe')
expect(categoryFor(39),'Recipes / Leatherworking','leatherworking recipe')
expect(categoryFor(40),'Recipes / Tailoring','tailoring recipe')
expect(categoryFor(41),'Recipes / Cooking','cooking recipe')
expect(categoryFor(59),'Recipes / Fishing','fishing recipe')
expect(categoryFor(60),'Crafting Reagents','verified crafting reagent')
local professionNames={
 [0]='Blacksmithing','Leatherworking','Alchemy','Herbalism','Cooking','Mining','Tailoring',
 'Engineering','Enchanting','Fishing','Skinning','Jewelcrafting','Inscription'
}
for subclass=0,12 do
 expect(categoryFor(100+subclass),'Profession / '..professionNames[subclass],
  'profession subclass '..subclass)
end
expect(categoryFor(24),'Recipes / Other Professions','generic recipe')
expect(categoryFor(25),'Recipes / Other Professions','unrequested profession recipe')
expect(categoryFor(26),'Recipes / Other Professions','recipe missing subtype')
expect(categoryFor(27),'Mount-related Items','mount item')
expect(categoryFor(58),'Mount-related Items','mount equipment')
expect(categoryFor(57),'Toys','verified toy')
expect(categoryFor(45),'Collections','companion pet collection')
expect(categoryFor(28),'Collections','battle pet')
expect(categoryFor(46),'Miscellaneous','non-grey junk subclass')
expect(categoryFor(62),'Miscellaneous','rare miscellaneous junk subtype')
expect(categoryFor(63),'Miscellaneous','common miscellaneous junk subtype')
expect(categoryFor(64),'Miscellaneous','miscellaneous with pending quality')
expect(categoryFor(62,nil,0),'Junk','grey quality takes precedence over subtype')
local junkSearch=categories:CompileSearch('junk')
local notJunkSearch=categories:CompileSearch('NOT junk')
assert(not junkSearch({id=62,name='Junk',quality=3}), 'name must not override junk quality')
assert(not junkSearch({id=63,quality=1}) and notJunkSearch({id=63,quality=1}))
assert(not junkSearch({id=64}) and not notJunkSearch({id=64}),
 'unknown quality must match neither junk nor NOT junk')
assert(junkSearch({id=62,link='item:62',quality=0}))
assert(not junkSearch({id=62,link='item:62',quality=3}),
 'junk search must use each item record rather than a cached slot quality')
assert(categories:AssignItem(62,'Junk') and categories:AssignItem(64,'Junk'))
expect(categoryFor(62),'Miscellaneous','non-grey manual junk assignment')
expect(categoryFor(64),'Miscellaneous','unknown-quality manual junk assignment')
assert(categories:GetCategoryConfig().assignments[62]=='Junk'
 and categories:GetCategoryConfig().assignments[64]=='Junk',
 'ineligible assignments must remain saved')
local custom=categories:GetCategoryConfig().custom
custom[#custom+1]={name='Junk',rule='name:glittering phoenix',priority=100}
expect(categoryFor(62),'Miscellaneous','non-grey legacy custom junk rule')
expect(categoryFor(62,nil,0),'Junk','grey manual junk assignment')
assert(categories:UnassignItem(62))
expect(categoryFor(62,nil,0),'Junk','grey legacy custom junk rule')
custom[#custom]=nil
assert(categories:UnassignItem(64))
itemData[64].pending=false
itemData[64].quality=0
categories:InvalidateSearchMetadata(64)
expect(categoryFor(64),'Junk','resolved grey quality')
assert(categories:CompileSearch('junk')({id=64}), 'resolved grey quality must match junk search')
expect(categoryFor(29),'Armor','armor class')
expect(categoryFor(30),'Potions','potion subclass')
expect(categoryFor(49),'Weapons','weapon class')
expect(categoryFor(50),'Accessories','accessory equip slot')
expect(categoryFor(51),'Flasks','flask subclass')
expect(categoryFor(52),'Food and Drink','food subclass')
expect(categoryFor(53),'Containers','container class')
expect(categoryFor(54),'Profession Tools','profession tool slot')
expect(categoryFor(55),'Profession Equipment','profession equipment slot')
expect(categoryFor(56),'Optional Reagents','optional reagent subclass')
expect(categoryFor(31),'Quest Items','legacy assignment')
expect(categoryFor(32),'Miscellaneous','miscellaneous class')
expect(categoryFor(999,nil,0),'Junk','cached poor quality')
expect(categoryFor(999),'Unclassified','missing metadata')
expect(categories:Classify({}),'Unclassified','missing item ID')
local unresolved={id=999,name='Unresolved'}
expect(categories:Group({unresolved}).Unclassified[1],unresolved,'unresolved item stays visible')
assert(not categories:SetHidden('Unclassified',true),'unclassified items must remain visible')
expect(categories:GetGroupBy('Quest Items'),'Quality','legacy group-by setting')

do
 local rule='search: name:reagent AND quality>=rare AND NOT name:cloth'
 assert(categories:ValidateRule(rule))
 for _,invalid in ipairs({'search:', 'search: AND name:ore', 'search: name:ore OR',
  'search: name:ore AND NOT', 'search: quality>=unknown', 'search: unknown:value'}) do
  assert(not categories:ValidateRule(invalid), 'invalid rule must be rejected: '..invalid)
 end
 assert(categories:CreateCategory('Rare Reagents',rule))
 assert(categories:SetPriority('Rare Reagents',10))
 assert(categories:CreateCategory('Ore or Gems','search: name:ore OR name:jewel'))
 assert(categories:SetPriority('Ore or Gems',5))
 assert(categories:PreviewImport(categories:ExportConfig()),'compound rules should survive export validation')
 expect(categoryFor(13,'Ore reagent',3),'Rare Reagents','higher-priority compound rule')
 expect(categoryFor(13,'Ore reagent',2),'Ore or Gems','OR rule fallback')
 expect(categoryFor(12,'Cloth reagent',3),'Crafting / Cloth','NOT excludes matching item')
 expect(categoryFor(11,'Herb reagent',3),'Manual','manual assignment wins over compound rule')
 local count,samples=categories:PreviewRule(rule,{
  {id=13,name='Ore reagent',quality=3},
  {id=12,name='Cloth reagent',quality=3},
  {id=999,name='Unresolved reagent'}
 })
 assert(count==1 and samples[1]=='Ore reagent', 'preview must use the saved rule semantics')
 assert(categories:CreateCategory('Not Rare','search: NOT quality>=rare'))
 expect(categoryFor(999,'Unknown'),'Unclassified','unknown quality must not match NOT quality')
 assert(categories:DeleteCategory('Not Rare'))
 assert(categories:DeleteCategory('Ore or Gems'))
 assert(categories:DeleteCategory('Rare Reagents'))
end
expect(categories:GroupKey({inEquipmentSet=true,equipmentSetNames='Tank, Damage'},nil,'Equipment Set'),
 'Tank, Damage','equipment-set labels use Blizzard metadata')
expect(categories:GroupKey({inEquipmentSet=true},nil,'Equipment Set'),'Unknown',
 'missing equipment-set names remain visible')
expect(categories:GroupKey({inEquipmentSet=false,equipmentSetNames='Old Set'},nil,'Equipment Set'),
 'Unknown','unverified set names are not used')
expect(categories:GroupKey({},nil,'Quality'),'Unknown','missing quality must not be presented as common')
expect(categories:GroupKey({quality=1},nil,'Quality'),'Common','known common quality')

local originalProfileName=namespace.ProfileManager.GetActiveProfileName
local selectedProfile='Tester'
namespace.ProfileManager.GetActiveProfileName=function() return selectedProfile end
namespace.ProfileManager.Initialize=function()
 return {profiles={Tester={},Other={},Locked={protected=true},Default={}}}
end
assert(categories:SetPreviewGroupBy('Preview Test','Equipment Set'))
selectedProfile='Other'
expect(categories:GetGroupBy('Preview Test'),'None','group preview must not leak between profiles')
assert(categories:ApplyPreview())
assert(ArmoryPrototypeDB.inventoryUI.profileGroups.Other['Preview Test']==nil)
selectedProfile='Locked'
assert(categories:SetPreviewGroupBy('Preview Test','Quality'))
assert(not categories:ApplyPreview(),'protected profiles must reject group changes')
selectedProfile='Default'
assert(not categories:ApplyPreview(),'default profile must reject group changes')
selectedProfile='Tester'
expect(categories:GetGroupBy('Preview Test'),'Equipment Set','original profile retains its preview')
assert(categories:ApplyPreview())
expect(ArmoryPrototypeDB.inventoryUI.profileGroups.Tester['Preview Test'],'Equipment Set',
 'group preview saves to its own profile')
namespace.ProfileManager.GetActiveProfileName=originalProfileName
namespace.ProfileManager.Initialize=nil

local names=categories:GetAllNames()
local nameCounts={}
for _,name in ipairs(names) do nameCounts[name]=(nameCounts[name] or 0)+1 end
expect(nameCounts.Collections,1,'custom/built-in name collision')
assert(categories:IsBuiltin('Collections') and categories:IsCustom('Collections'))
assert(categories:IsPinned('Quest Items'))
assert(categories:IsHidden('Quest Items'))
assert(categories:IsCollapsed('Quest Items'))
expect(categories:GetSortMode('Quest Items'),'name','legacy sort setting')
assert(categories:IsPinned('Collections'))
assert(categories:IsHidden('Collections'))
assert(categories:IsCollapsed('Collections'))
expect(categories:GetSortMode('Collections'),'quality','colliding custom display setting')
expect(categories:GetGroupBy('Collections'),'Type','colliding custom Group By setting')

local live={id=13,name='Ore reagent'}
local cached={id=13,name='Ore reagent',offline=true}
expect(categories:Group({live})['Crafting / Ore and Stone'][1],live,'live classification')
expect(categories:Group({cached})['Crafting / Ore and Stone'][1],cached,'cached classification')
expect(categories:Group({{id=31}}).Miscellaneous[1].id,31,'hidden legacy category fallback')

do
 local oldInfo=C_Item.GetItemInfo
 local calls,loaded=0,false
 Enum.ItemBind={OnAcquire=1,OnEquip=2,OnUse=3,ToWoWAccount=7,ToBnetAccount=8,ToBnetAccountUntilEquipped=9}
 EXPANSION_NAME9='Dragonflight'
 C_Item.GetItemInfo=function(id)
  if id==9000 or id=='item:9000' then
   calls=calls+1
   return 'Dragon Armor','item:9000',4,180,1,'Armor','Plate',1,'INVTYPE_CHEST',1,0,4,4,2,9,nil,true
  end
  if id==9001 and loaded then
   return 'Delayed Potion','item:9001',2,1,1,'Consumable','Potion',1,'',1,0,0,1,0,9,nil,false
  end
  return oldInfo(id)
 end
 C_Item.GetDetailedItemLevelInfo=function(id) if id=='item:9000' then return 225 end end
 local armor={id=9000,link='item:9000',name='Dragon Armor',quality=4}
 local cached={id=9000,link='item:9000',name='Dragon Armor',quality=4,offline=true}
 expect(categories:Classify({id=9000,link='item:9000',isBound=false}),'Bind on Equip','unbound BoE')
 expect(categories:Classify({id=9000,link='item:9000',isBound=true}),'Soulbound','bound BoE')
 expect(categories:Classify({id=9000,link='item:9000',isBound=true,warbound=true}),'Warbound','warbound precedence')
 expect(categories:Classify(armor),'Armor','unknown binding remains ordinary armor')
 local indicators=categories:CompileIndicators({
  indicatorItemLevel=true,indicatorBoe=true,indicatorBoa=true,
  indicatorWarbound=true,indicatorQuest=true,indicatorJunk=true
 })
 local level,flags=indicators(armor)
 assert(level==225 and table.concat(flags)=='E', 'item level and binding must use item metadata')
 local _,otherFlags=indicators({id=9000,link='item:9000',quality=0,warbound=true,questItem=true})
 assert(table.concat(otherFlags)=='EWQJ', 'indicators must use per-item state despite shared metadata')
 local _,disabledFlags=categories:CompileIndicators({indicatorJunk=true})(armor)
 assert(#disabledFlags==0, 'disabled indicators must not be shown')
 local unknownLevel,unknownFlags=indicators({id=999,name='Unknown'})
 assert(not unknownLevel and #unknownFlags==0, 'missing metadata must not invent indicators')
 assert(categories:CompileSearch('armor AND boe')(armor))
 assert(categories:CompileSearch('type:armor AND binding:boe')(armor))
 assert(categories:CompileSearch('quality = epic AND itemlevel > 200')(armor))
 assert(categories:CompileSearch('expansion = dragonflight AND reagent')(cached))
 assert(categories:CompileSearch('id:9000')(cached))
 assert(categories:CompileSearch('NOT junk')(armor))
 assert(categories:CompileSearch('junk OR armor')(armor))
 assert(categories:CompileSearch('quest')({id=9000,link='item:9000',name='Quest armor',questItem=true}))
 assert(not categories:CompileSearch('NOT quest')(armor))
 assert(not categories:CompileSearch('junk')(armor))
 assert(not categories:CompileSearch('NOT junk')({id=999,name='Unknown'}))
 assert(not categories:CompileSearch('NOT type:armor')({id=999,name='Unknown'}))
 assert(not categories:CompileSearch('itemlevel > 200')({id=9000,name='Dragon Armor',quality=4}))
 local qualityMatch=categories:CompileSearch('quality = epic')
 assert(qualityMatch({id=9000,link='',name='Dragon Armor',quality=4}))
 assert(not qualityMatch({id=9000,link='',name='Dragon Armor',quality=2}))
 local pending={id=9001}
 assert(not categories:CompileSearch('potion')(pending))
 loaded=true
 assert(categories:CompileSearch('potion')(pending), 'loaded metadata must match on refresh')
 local match=categories:CompileSearch('type:armor')
 calls=0
 assert(match(armor) and match(cached) and calls==0, 'metadata should be reused across searches')
 categories:InvalidateSearchMetadata()
 match=categories:CompileSearch('type:armor')
 assert(match(armor) and match(cached) and calls==1, 'metadata invalidation must refresh cached values')
 UnitFullName=function() return 'Tester','Realm' end
 GetRealmName=function() return 'Realm' end
 SlashCmdList={}
 ArmoryPrototypeDB.inventoryCache={characters={
  ['Tester-Realm']={bags={[0]={slots={[1]={id=9000,name='Dragon Armor',count=1,quality=4}}}},
   bank={tabs={[1]={name='Tab',slots={[1]={id=9000,name='Dragon Armor',count=2,quality=4}}}}}},
  ['Other-Realm']={bags={[0]={slots={[1]={id=9000,name='Dragon Armor',count=3,quality=4}}}}}
 },warbandBank={tabs={[2]={name='Warband',slots={[1]={id=9000,name='Dragon Armor',count=4,quality=4}}}}}}
 loadAddonFile('Modules/Bags/InventoryData.lua')
 loadAddonFile('Modules/Bags/BankData.lua')
 loadAddonFile('Modules/Bags/CrossStorageSearch.lua')
 assert(#namespace.InventoryData:SearchAll('armor AND boe')==2)
 assert(#namespace.BankData:SearchAll('quality = epic')==2)
 local locations=namespace.CrossStorageSearch:Collect()
 assert(#locations==4)
 local editable,warband=0,0
 for _,location in ipairs(locations) do
  assert(location.cached, 'cross-storage results are snapshots')
  if location.editable then editable=editable+1 end
  if location.character=='Warband' then warband=warband+1 end
 end
 assert(editable==1 and warband==1)
 local tab=ArmoryPrototypeDB.inventoryCache.characters['Tester-Realm'].bank.tabs[1]
 for index=2,181 do
  tab.slots[index]={id=9000,name='Dragon Armor',count=1,quality=4}
 end
 local queued,completed={},{}
 local function schedule(callback) queued[#queued+1]=callback end
 namespace.CrossStorageSearch:RunIncremental('armor',function(results)
  completed[#completed+1]={'old',#results}
 end,schedule)
 assert(#queued>0 and #completed==0, 'large searches must yield')
 namespace.CrossStorageSearch:RunIncremental('not-present',function(results)
  completed[#completed+1]={'new',#results}
 end,schedule)
 while #queued>0 do table.remove(queued,1)() end
 assert(#completed==1 and completed[1][1]=='new' and completed[1][2]==0,
  'a newer query must cancel older results')
 queued,completed={},{}
 namespace.CrossStorageSearch:RunIncremental('armor',function(results)
  completed[#completed+1]=#results
 end,schedule)
 ArmoryPrototypeDB.inventoryCache.revision=ArmoryPrototypeDB.inventoryCache.revision+1
 tab.slots[182]={id=9000,name='Dragon Armor',count=1,quality=4}
 while #queued>0 do table.remove(queued,1)() end
 assert(#completed==1 and completed[1]==185, 'source changes must restart an in-progress search')
 C_Item.GetItemInfo=oldInfo
end

assert(categories:SetHidden('Quest Items',false))
assert(categories:SetPinned('Quest Items',false))
assert(categories:SetCollapsed('Quest Items',false))
assert(categories:SetSortMode('Quest Items','default'))
assert(not categories:IsHidden('Quest Items'))
assert(not categories:IsPinned('Quest Items'))
assert(not categories:IsCollapsed('Quest Items'))
expect(categories:GetSortMode('Quest Items'),'default','cleared legacy sort setting')
names=categories:GetAllNames()
expect(names[1],'Collections','preserved legacy category order')
expect(names[2],'Consumables','legacy Hearthstones ordering')
expect(names[3],'Equipment','preserved equipment ordering')
expect(names[4],'Quest Items','legacy Quest ordering')
expect(names[5],'Miscellaneous','legacy Other ordering')
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.hidden.Quest==nil)
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.pinned.Quest==nil)
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.collapsed.Quest==nil)
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.sort.Quest==nil)

local exported=categories:ExportConfig()
assert(categories:ImportConfig(exported,'replace'),'round-trip config with built-in/custom name collision')
expect(categories:Classify({id=33,name='Legacy collection'}),
 'Collections','preserved custom rule on built-in name collision')
assert(categories:AssignItem(33,'Collections'))
assert(categories:RenameCategory('Collections','Legacy Collections'))
assert(categories:IsBuiltin('Collections') and not categories:IsCustom('Collections'))
assert(categories:IsCustom('Legacy Collections'))
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.assignments[33]=='Collections')
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.pinned.Collections)
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.hidden.Collections)
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.collapsed.Collections)
expect(categories:GetSortMode('Collections'),'quality','renamed collision keeps built-in sort setting')
expect(categories:GetGroupBy('Collections'),'Type','renamed collision keeps Group By setting')
expect(categoryFor(48,'Legacy collection'),'Legacy Collections','renamed custom collision rule')
expect(categoryFor(33,'Legacy collection'),'Collections','manual built-in assignment after rename')

assert(categories:ImportConfig(exported,'replace'),'restore collision config before delete test')
assert(categories:AssignItem(33,'Collections'))
assert(categories:DeleteCategory('Collections'))
assert(categories:IsBuiltin('Collections') and not categories:IsCustom('Collections'))
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.assignments[33]=='Collections')
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.pinned.Collections)
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.hidden.Collections)
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.collapsed.Collections)
expect(categories:GetSortMode('Collections'),'quality','deleted collision keeps built-in sort setting')
expect(categories:GetGroupBy('Collections'),'Type','deleted collision keeps Group By setting')

local before=categories:ExportConfig()
local imported='ARMORYCATEGORIES1\nC\tImported Herbs\tname:herb\t1\nA\t11\tImported Herbs\nA\t47\tImported Herbs\nO\tImported Herbs\nZ\tImported Herbs'
local preview=assert(categories:PreviewImport(imported))
assert(preview.categories==1 and preview.assignments==2 and preview.assignmentConflicts==1 and #preview.collisions==0)
assert(categories:ExportConfig()==before, 'preview must not change the profile')
assert(categories:ImportConfig(imported))
assert(categories:IsCustom('Imported Herbs') and categories:IsCollapsed('Imported Herbs'))
assert(categories:GetCategoryConfig().assignments[11]=='Manual', 'existing assignments must be preserved')
assert(categories:GetCategoryConfig().assignments[47]=='Imported Herbs')
local merged=categories:ExportConfig()
preview=assert(categories:PreviewImport(imported))
assert(#preview.collisions==1 and preview.collisions[1]=='Imported Herbs')
assert(not categories:ImportConfig(imported), 'duplicate merge must fail')
assert(categories:ExportConfig()==merged, 'failed merge must not change the profile')
assert(not categories:ImportConfig('ARMORYCATEGORIES1\nC\tFoo\t\t0\nC\tfoo\t\t0','replace'))
assert(not categories:ImportConfig('ARMORYCATEGORIES1\nreturn os.execute()','replace'))
assert(not categories:ImportConfig('ARMORYCATEGORIES1\nC\tFoo\t\tnan','replace'))
assert(not categories:ImportConfig('ARMORYCATEGORIES1\nO\tMissing','replace'))
assert(not categories:ImportConfig('ARMORYCATEGORIES1\nH\tMiscellaneous','replace'))
assert(not categories:ImportConfig(string.rep('x',60001),'replace'))
assert(categories:ExportConfig()==merged, 'invalid imports must not change the profile')
assert(categories:ImportConfig(imported,'replace'))
assert(not categories:IsCustom('Manual') and categories:IsCustom('Imported Herbs'))
namespace.ProfileManager.GetActiveProfileName=function() return 'Default' end
assert(not categories:ImportConfig(imported,'replace'), 'Default must remain protected')
namespace.ProfileManager.GetActiveProfileName=function() return 'Tester' end

print('Inventory category classification tests passed.')
