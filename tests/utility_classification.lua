local ns={}
for _,path in ipairs({'Modules/UtilityBar/ClassificationData.lua','Modules/UtilityBar/Classification.lua'}) do
 assert(loadfile(path))('ArmoryPrototype',ns)
end
local classifier,data=ns.UtilityClassification,ns.UtilityClassificationData
local fixtures={
 {241304,'HEALTH_POT'},{241305,'HEALTH_POT'},{271883,'HEALTH_POT'},{271884,'HEALTH_POT'},
 {258138,'HEALTH_POT'},{211878,'HEALTH_POT'},{211879,'HEALTH_POT'},{211880,'HEALTH_POT'},
 {241300,'MANA_POT'},{241301,'MANA_POT'},{212239,'MANA_POT'},{212240,'MANA_POT'},
 {212241,'MANA_POT'},{242296,'FOOD'},{242297,'WATER'},
 {260261,'WATER'},{242303,'COMBO_FOOD'},{113509,'MAGE_FOOD'},{65499,'MAGE_FOOD'},
 {242273,'FEAST'},{242745,'FEAST'},{275266,'FEAST'},{6948,'HEARTHSTONE'},
 {110560,'HEARTHSTONE'},{140192,'HEARTHSTONE'},{64488,'HEARTHSTONE'},
 {228940,'HEARTHSTONE'},{263933,'HEARTHSTONE'},{281136,'HEARTHSTONE'},
}
for _,fixture in ipairs(fixtures) do
 local category,_,source=classifier:Classify(fixture[1],nil,0,1,true)
 assert(category==fixture[2] and source=='item','curated fixture '..fixture[1])
end
for index,fixture in ipairs({
 {1234768,'HEALTH_POT'},{1295247,'HEALTH_POT'},{1262857,'HEALTH_POT'},
 {1236648,'MANA_POT'},{167152,'MAGE_FOOD'},{1291791,'WATER'},
 {1259656,'FEAST'},{8690,'HEARTHSTONE'},
}) do
 local category,_,source=classifier:Classify(998000+index,fixture[1],0,1,true)
 assert(category==fixture[2] and source=='spell','on-use spell fixture '..fixture[1])
end
assert(classifier:Includes('COMBO_FOOD','food') and classifier:Includes('COMBO_FOOD','drinks'))
assert(classifier:Includes('MAGE_FOOD','food') and classifier:Includes('MAGE_FOOD','drinks'))
assert(classifier:Includes('FEAST','feasts') and not classifier:Includes('FEAST','food'))

Enum={ItemClass={Consumable=0,Questitem=12},
 ItemConsumableSubclass={Bandage=7,Elixir=2,Flasksphials=3},
 TooltipDataLineType={ItemSpellTriggerOnUse=44}}
local reads,tooltips=0,0
C_Item={GetItemInfoInstant=function(id)
 reads=reads+1
 return id,'Consumable','Potion','',0,0,1
end}
local currentID=999001
C_Container={GetContainerItemID=function() return currentID end}
local tooltipText='Usar: Restaura mana.'
C_TooltipInfo={GetBagItem=function()
 tooltips=tooltips+1
 return {lines={{type=44,leftText=tooltipText}}}
end}
ITEM_SPELL_TRIGGER_ONUSE='Usar:'
C_Spell={GetSpellDescription=function(id)
 if id==1236648 then return 'Restaura mana.' end
 if id==1234768 then return 'Restaura salud.' end
 return 'Otra descripcion '..id
end}
local category,_,source=classifier:Classify(currentID,1234768,0,1,true)
assert(category=='HEALTH_POT' and source=='spell' and reads==0 and tooltips==0,
 'verified on-use spell must precede metadata and tooltip')
classifier:Invalidate(currentID)
category,_,source=classifier:Classify(currentID,777,0,1,true)
assert(category=='MANA_POT' and source=='tooltip' and reads==1 and tooltips==1,
 'an exact localized on-use description should classify')
classifier:Classify(currentID,777,0,1,true)
assert(reads==1 and tooltips==1,'unchanged items must use the classification cache')
classifier:Invalidate(currentID)
tooltipText='Usar: Restaura mana adicional al causar dano.'
assert(classifier:Classify(currentID,777,0,1,true)=='UNKNOWN' and tooltips==2,
 'partial or ambiguous words must not classify')
classifier:Invalidate(currentID)
tooltipText='Usar: Restaura salud.'
category,_,source=classifier:Classify(currentID,777,0,1,false)
assert(category=='UNKNOWN' and source=='unknown' and tooltips==2 and classifier:HasDeferred(),
 'tooltip parsing must wait until combat ends')
category,_,source=classifier:Classify(currentID,777,0,1,true)
assert(category=='HEALTH_POT' and source=='tooltip' and tooltips==3 and not classifier:HasDeferred())
classifier:Invalidate(currentID)
currentID=999002
assert(classifier:Classify(999001,777,0,1,true)=='UNKNOWN' and tooltips==3,
 'a moved bag item must not use another item tooltip')
currentID=999001
classifier:Invalidate()
C_Spell.GetSpellDescription=function(id)
 if id==1234768 or id==1236648 then return 'Mismo efecto.' end
 return 'Otra descripcion '..id
end
tooltipText='Usar: Mismo efecto.'
assert(classifier:Classify(currentID,777,0,1,true)=='UNKNOWN',
 'identical descriptions for different categories must remain unclassified')
data.spells[777]='FOOD'
data.version=data.version+1
category,_,source=classifier:Classify(currentID,777,0,1,true)
assert(category=='FOOD' and source=='spell','data version changes must invalidate cached results')
data.spells[777]=nil
data.version=data.version+1
assert(classifier:Classify(currentID,777,0,1,true)=='UNKNOWN')
data.items[currentID]={category='FOOD'}
data.version=data.version+1
assert(classifier:Classify(currentID,1234768,0,1,true)=='FOOD',
 'curated item data must precede an on-use spell')
data.items[currentID]=nil;data.version=data.version+1
classifier:Invalidate()
C_Spell.GetSpellDescription=function(id) if id==1236648 then return 'Restaura mana.' end end
tooltipText='Usar: Restaura mana.'
assert(classifier:Classify(currentID,777,0,1,true)=='UNKNOWN',
 'incomplete localized spell data must not produce an unsafe tooltip classification')
classifier:Invalidate()
Enum.ItemConsumableSubclass=nil
C_Item.GetItemInfoInstant=function(id) return id,nil,nil,nil,nil,0,nil end
assert(classifier:Classify(currentID,777,0,1,true)=='UNKNOWN',
 'missing subclasses must not be interpreted as bandages')
print(('Utility classification fixtures PASS: %d curated cases, 8 on-use spells, localized tooltip, cache and combat'):format(#fixtures))
