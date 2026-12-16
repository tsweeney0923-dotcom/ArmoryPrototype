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
 [46]={class=15,subclass=0,name='Junk item'},
 [47]={class=7,subclass=9,name='Unassigned herb'},
 [48]={name='Legacy collection'}
}

Enum={
 ItemClass={
  Consumable=0,Weapon=2,Gem=3,Armor=4,Reagent=5,Tradegoods=7,
  ItemEnhancement=8,Recipe=9,Questitem=12,Miscellaneous=15,Battlepet=17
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
  return id,'Item type','Item subtype','',1,data.class,data.subclass
 end,
 GetItemInfo=function(id)
  local data=itemData[id]
  if not data then return nil end
  return data.name,'item:'..id,2,1,1,'Trade Goods','Other',20,'',1
 end
}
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
namespace.ProfileManager={GetActiveProfileName=function() return 'Tester' end}

local function loadAddonFile(path)
 local chunk,err=loadfile(path)
 assert(chunk,err)
 chunk('ArmoryPrototype',namespace)
end
loadAddonFile('Modules/Bags/InventoryCategories.lua')
loadAddonFile('Modules/Bags/CategoryEngine.lua')

local categories=namespace.InventoryCategories
local function expect(actual,wanted,label)
 assert(actual==wanted,('%s: expected %s, got %s'):format(label,tostring(wanted),tostring(actual)))
end
local function categoryFor(id,name,quality)
 return categories:Classify({id=id,name=name,quality=quality})
end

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
 [43]='Crafting / Other Reagents',
 [44]='Crafting / Gems',
 [47]='Crafting / Herbs'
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
expect(categoryFor(24),'Recipes / Other Professions','generic recipe')
expect(categoryFor(25),'Recipes / Other Professions','unrequested profession recipe')
expect(categoryFor(26),'Recipes / Other Professions','recipe missing subtype')
expect(categoryFor(27),'Collections','mount collection')
expect(categoryFor(45),'Collections','companion pet collection')
expect(categoryFor(28),'Collections','battle pet')
expect(categoryFor(46),'Junk','junk subclass')
expect(categoryFor(29),'Equipment','equipment class')
expect(categoryFor(30),'Consumables','consumable class')
expect(categoryFor(31),'Quest Items','legacy assignment')
expect(categoryFor(32),'Miscellaneous','miscellaneous class')
expect(categoryFor(33,nil,0),'Junk','cached poor quality')
expect(categoryFor(999),'Miscellaneous','missing metadata')
expect(categories:Classify({}),'Miscellaneous','missing item ID')
expect(categories:GetGroupBy('Quest Items'),'Quality','legacy group-by setting')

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
assert(categories:ImportConfig(exported),'round-trip config with built-in/custom name collision')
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

assert(categories:ImportConfig(exported),'restore collision config before delete test')
assert(categories:AssignItem(33,'Collections'))
assert(categories:DeleteCategory('Collections'))
assert(categories:IsBuiltin('Collections') and not categories:IsCustom('Collections'))
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.assignments[33]=='Collections')
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.pinned.Collections)
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.hidden.Collections)
assert(ArmoryPrototypeDB.inventoryUI.profileCategories.Tester.collapsed.Collections)
expect(categories:GetSortMode('Collections'),'quality','deleted collision keeps built-in sort setting')
expect(categories:GetGroupBy('Collections'),'Type','deleted collision keeps Group By setting')

print('Inventory category classification tests passed.')
