local ns = {}
ArmoryPrototypeDB = {}
issecretvalue = function(value) return value == 'secret' end
Enum = {ItemClass = {Questitem = 12}}
local item = {itemID=123, stackCount=3, quality=0, isLocked=false, hasNoValue=false}
local quest = {isQuestItem=false, isActive=false}
local inSet=false
local price, class, requests = 25, 15, 0
local link = 'item:123'
C_Container = {
 GetContainerItemInfo=function() return item end,
 GetContainerItemLink=function() return link end,
 GetContainerItemQuestInfo=function() return quest end,
 GetContainerItemEquipmentSetInfo=function() return inSet end,
}
C_Item = {
 GetItemInfo=function() return 'Item',link,0,1,1,'Misc','Junk',20,'',1,price,class end,
 RequestLoadItemDataByID=function() requests=requests+1 end,
}
assert(loadfile('Modules/Bags/JunkManager.lua'))('ArmoryPrototype',ns)
local manager = ns.JunkManager
local candidate = assert(manager:EvaluateSlot(5,1))
assert(candidate.id==123 and candidate.count==3 and candidate.price==25)
assert(manager:Revalidate(candidate))
inSet=true
assert(not manager:Revalidate(candidate),'equipment-set items must not be sold after a slot changes')
inSet=nil
assert(not manager:EvaluateSlot(0,1),'unavailable equipment-set membership must fail closed')
inSet=false
item.stackCount=2
assert(not manager:Revalidate(candidate),'changed stacks must not be sold')
item.stackCount=3
assert(not manager:EvaluateSlot(6,1),'bank bags must never be treated as player bags')
assert(manager:SetProtected(123,true))
assert(not manager:EvaluateSlot(0,1),'protected junk must be rejected')
assert(manager:SetProtected(123,false))
item.isLocked=true
assert(not manager:EvaluateSlot(0,1),'locked items must be rejected')
item.isLocked=false
item.hasNoValue=true
assert(not manager:EvaluateSlot(0,1),'valueless items must be rejected')
item.hasNoValue=false
quest.isQuestItem=true
assert(not manager:EvaluateSlot(0,1),'quest items must be rejected')
quest.isQuestItem=false
quest.isQuestItem=nil
assert(not manager:EvaluateSlot(0,1),'missing quest-item status must fail closed')
quest.isQuestItem=false
quest.isActive=nil
assert(not manager:EvaluateSlot(0,1),'missing quest activation status must fail closed')
quest.isActive=false
quest.questID=42
assert(not manager:EvaluateSlot(0,1),'quest-starting items must be rejected')
quest.questID=nil
class=12
assert(not manager:EvaluateSlot(0,1),'quest-class items must be rejected')
class=15
price=nil
assert(not manager:EvaluateSlot(0,1) and requests==1,'unknown prices require a data request')
price=25
assert(manager:EvaluateSlot(0,1),'loaded prices should be re-evaluated')
link='item:124'
assert(not manager:EvaluateSlot(0,1),'mismatched links must be rejected')
link='item:123'
item.quality=2
ns.InventoryCategories={Classify=function() return 'Junk' end}
assert(not manager:EvaluateSlot(0,1),'category classification alone must never authorize a sale')
assert(manager:SetManualJunk(123,true))
assert(not manager:EvaluateSlot(0,1),'manual non-grey selling defaults off')
assert(manager:SetAllowManual(true))
assert(manager:EvaluateSlot(0,1),'manual non-grey selling requires explicit opt-in')
item.quality='secret'
assert(not manager:EvaluateSlot(0,1),'restricted item metadata must fail closed')

ArmoryPrototypeDB = {triage={
 protected={['id:123']=true,['f:124\031item:124\0310:1']=true},
 manual={['link:item:125']='KEEP',['id:127']='VENDOR CANDIDATES'},
 reservations={['126']=1},
}}
local prefs=assert(manager:GetPreferences())
assert(prefs.protected[123] and prefs.protected[124] and prefs.protected[125] and prefs.protected[126])
assert(prefs.manual[127] and not prefs.allowManual,'historical manual junk requires explicit opt-in')
assert(ArmoryPrototypeDB.triage.protected['id:123'],'historical settings must remain unchanged')
ArmoryPrototypeDB = {triage={protected={['g:protected-guid']=true}}}
item.quality=0
assert(not manager:EvaluateSlot(0,1),'missing instance identity must disable selling')
ns.InventoryIdentity={GetGUID=function() return 'protected-guid' end}
assert(not manager:EvaluateSlot(0,1),'historically protected instance must remain protected')
assert(manager:SetProtected(123,false,'protected-guid'))
assert(manager:EvaluateSlot(0,1),'explicitly removing instance protection must permit verified junk')
ArmoryPrototypeDB = {triage={protected={['unknown-key']=true}}}
assert(not manager:EvaluateSlot(0,1),'unmappable historical protection must disable selling')
assert(manager:ResetPreferences())
assert(not manager:EvaluateSlot(0,1),'reset must not discard unresolved historical protection')
print('Independent junk eligibility tests passed.')
