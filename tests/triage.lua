local savedDB = {}
ArmoryPrototypeDB = savedDB

issecretvalue = function(value) return value == 'secret' end

Enum = {
  ItemClass = {Armor = 4, Weapon = 2},
}

C_Item = {
  GetItemInfo = function(item)
    if type(item) == 'string' and item:find('501', 1, true) then
      return 'Bind on Equip', nil, 2, nil, nil, nil, 'Armor', nil, nil, nil, 100, nil, nil, 2
    end
    if type(item) == 'string' and item:find('502', 1, true) then
      return 'Soulbound', nil, 2, nil, nil, nil, 'Armor', nil, nil, nil, 100, nil, nil, 1
    end
    if type(item) == 'string' and item:find('503', 1, true) then
      return 'Account Bound', nil, 2, nil, nil, nil, 'Armor', nil, nil, nil, 100, nil, nil, 3
    end
    if item == 999 then
      return 'Quest Token', nil, 1, nil, nil, nil, 'Quest'
    end
    if item == 500 or type(item) == 'string' then
      return 'Loose Gear', nil, 2, nil, nil, nil, 'Armor', nil, nil, nil, 100, nil, nil, 0
    end
    return 'Grey Scrap', nil, 0, nil, nil, nil, 'Miscellaneous', nil, nil, nil, 10, nil, nil, 0
  end,
  GetItemInfoInstant = function(id)
    if id == 500 then return id, nil, nil, nil, nil, 4, nil end
    if id == 999 then return id, nil, nil, nil, nil, 12, nil end
    return id, nil, nil, nil, nil, 15, nil
  end,
  IsItemBindToAccountUntilEquip = function() return false end,
  RequestLoadItemDataByID = function() return true end,
}

C_EquipmentSet = {
  GetEquipmentSetIDs = function() return {} end,
  GetEquipmentSetInfo = function() return nil, nil, nil, false, 0, 0, 0, 0, 0 end,
  GetItemLocations = function() return {} end,
}
C_PetJournal = {
  GetPetInfoByItemID = function() return nil end,
  GetNumCollectedInfo = function() return nil end,
}
C_QuestLog = {
  GetAllQuestIDs = function() return {} end,
  GetTitleForQuestID = function(id) return 'Quest ' .. tostring(id) end,
  GetQuestObjectives = function() return {} end,
  IsQuestFlaggedCompleted = function(id) return id == 810 end,
  IsRepeatableQuest = function(id) return id == 811 end,
  IsOnQuest = function(id) return id == 812 end,
}

CreateFrame = function()
  local frame = {}
  function frame:RegisterEvent() end
  function frame:SetScript(name, callback) self[name] = callback end
  function frame:SetSize() end
  function frame:SetPoint() end
  function frame:SetFrameStrata() end
  function frame:SetBackdrop() end
  function frame:SetBackdropColor() end
  function frame:SetShown() end
  function frame:Hide() end
  function frame:CreateFontString()
    return {
      SetPoint = function() end,
      SetFont = function() end,
      SetTextColor = function() end,
      SetText = function() end,
    }
  end
  return frame
end
StaticPopupDialogs = {}
time = function() return 1234 end

ArmoryPrototypeDB = savedDB
local triageNS = {}
local classificationChunk = assert(loadfile('Core/Items/ItemClassification.lua'))
classificationChunk('ArmoryPrototype', triageNS)
local persistenceChunk = assert(loadfile('Modules/Bags/Triage/TriagePersistence.lua'))
persistenceChunk('ArmoryPrototype', triageNS)
local chunk = assert(loadfile('Modules/Bags/Triage.lua'))
chunk('ArmoryPrototype', triageNS)

local T = triageNS.Triage
assert(T and type(T.Evaluate) == 'function')
assert(T:IsQuestItem({id = 999}), 'shared facts must preserve quest-item identification')
assert(T:IsPossibleDisenchant({id = 500, quality = 2, enchanting = true}),
  'shared equipment facts must preserve possible-disenchant detection')
local explanationChunk = assert(loadfile('Modules/Bags/Triage/TriageExplanation.lua'))
explanationChunk('ArmoryPrototype', triageNS)
assert(triageNS.TriageExplanation and type(triageNS.TriageExplanation.Append) == 'function')

local originalGetItemInfo = C_Item.GetItemInfo
C_Item.GetItemInfo = function()
  return 'Junk', nil, 0, nil, nil, nil, nil, nil, nil, 987654, 250
end
assert(T:GetVendorPrice({id = 123}) == 250,
  'vendor price must use sellPrice rather than the texture ID')
C_Item.GetItemInfo = function() return 'Unknown', nil, 0 end
local loadRequests = 0
local originalRequestItemData = C_Item.RequestLoadItemDataByID
C_Item.RequestLoadItemDataByID = function() loadRequests = loadRequests + 1 end
assert(T:GetVendorPrice({id = 123}) == nil, 'uncached vendor price must remain unknown')
assert(T:GetVendorPrice({id = 123}) == nil and loadRequests == 1,
  'uncached vendor data must not trigger repeated load requests')
C_Item.GetItemInfo = function() return 'Junk', nil, 0, nil, nil, nil, nil, nil, nil, 987654, 0 end
assert(T:GetVendorPrice({id = 123}) == 0, 'a known zero price must not be treated as unknown')
C_Item.GetItemInfo = originalGetItemInfo
C_Item.RequestLoadItemDataByID = originalRequestItemData

local link = '|cff123456|Hitem:500::::::::::|h[Loose Gear]|h|r'
local auctionResult = T:IsAuctionEligible({id = 500, link = link, quality = 2})
assert(auctionResult
  == true, 'bind-none eligible item must be auction eligible')
assert(T:IsAuctionEligible({id = 500, bindStatus = 'BOUND', quality = 2}) == false,
  'bound item must not be auction eligible')
assert(T:IsAuctionEligible({id = 500, bindStatus = 'WARBOUND', warbound = true, quality = 2}) == false,
  'warbound item must not be auction eligible')
assert(T:IsAuctionEligible({id = 500, bindStatus = nil, quality = 2}) == false,
  'unknown binding must not establish auction eligibility')
assert(T:IsAuctionEligible({id = 501, link = '|Hitem:501::::::::::|h[BoE]|h', quality = 2}) == true,
  'Bind on Equip item must be eligible')
assert(T:IsAuctionEligible({id = 502, link = '|Hitem:502::::::::::|h[Soulbound]|h', quality = 2}) == false,
  'Soulbound item must not be eligible')
assert(T:IsAuctionEligible({id = 503, link = '|Hitem:503::::::::::|h[Account]|h', quality = 2}) == false,
  'Account-bound item must not be eligible')

C_EquipmentSet.GetEquipmentSetIDs = function() return {1, 2} end
C_EquipmentSet.GetItemLocations = function(setID)
  if setID == 1 then return {101} end
  if setID == 2 then return {} end
end
EquipmentManager_UnpackLocation = function(location)
  if location == 101 then return true, false, true, false, 7, 2 end
end
C_Container = C_Container or {}
C_Container.GetContainerItemID = function(bag, slot)
  if bag == 2 and slot == 7 then return 501 end
end
T:InvalidateEquipmentSetCache()
assert(T:IsEquipmentSetItem({id = 501}) == true,
  'item in a saved set location must be protected')
assert(T:IsEquipmentSetItem({id = 502}) == false,
  'unrelated equipped item must not be protected')

C_PetJournal.GetPetInfoByItemID = function(itemID)
  if itemID == 600 then
    return 'Owned Pet', 1, 1, 10, 'source', 'desc', false, true, true, true, true, 10, 600
  elseif itemID == 601 then
    return 'Unowned Pet', 1, 1, 11, 'source', 'desc', false, true, true, true, true, 11, 601
  end
  return nil
end
C_PetJournal.GetNumCollectedInfo = function(speciesID)
  if speciesID == 600 then return 1, 3 end
  if speciesID == 601 then return 0, 3 end
  return nil
end
assert(T:GetCollectionStatus({id = 600}).status == 'COLLECTED',
  'owned pet must be collected')
assert(T:GetCollectionStatus({id = 601}).status == 'UNCOLLECTED',
  'unowned pet must be uncollected')
assert(T:GetCollectionStatus({id = 602}).status == 'UNKNOWN',
  'missing pet association must remain unknown')

T:RegisterQuestAssociation(999, 812, 'objective', 'test-verified-mapping', 'high')
assert(T:GetQuestAssociations({id = 999})[1].questID == 812,
  'quest association mapping must resolve by item ID')
assert(T:IsQuestCompleted(810) == true)
assert(T:IsQuestCompleted(811) == false)
assert(T:IsRepeatableQuest(811) == true)
assert(T:IsQuestActive(812) == true)

local questItem = {id = 999, quality = 0, count = 1, questItem = true}
assert(T:GetManual(questItem) == nil)
T:SetProtected(questItem, true)
assert(T:IsProtected(questItem), 'manual protection must persist')
local protectedEval = T:Evaluate(questItem)
assert(protectedEval.state == 'PROTECTED')
assert(protectedEval.protected == true)

T:SetProtected(questItem, false)
T:SetCraftingReservation(questItem, 3)
assert(T:GetCraftingReservation(questItem) == 3)
assert(T:Evaluate(questItem).state == 'KEEP')
T:SetCraftingReservation(questItem, nil)
assert(T:GetCraftingReservation(questItem) == nil)

T:SetNote(questItem, 'Saving for another character')
assert(T:GetNote(questItem) == 'Saving for another character')
assert(T:GetDecisionHistory(10)[1].trigger ~= nil)
T:SetNote(questItem, nil)
assert(T:GetNote(questItem) == nil)

T:SetManual(questItem, 'KEEP')
assert(T:Classify(questItem) == 'KEEP')
T:SetManual(questItem, nil)

local grey = {id = 123, quality = 0, count = 1, isLocked = false, hasNoValue = false}
assert(T:CanAutoVendor(grey) == true, 'unprotected verified grey item should be vendor-safe')
T:SetProtected(grey, true)
assert(T:CanAutoVendor(grey) == false, 'protected grey item must never be vendor-safe')
T:SetProtected(grey, false)
T:SetCraftingReservation(grey, 1)
assert(T:CanAutoVendor(grey) == false, 'reserved grey item must never be vendor-safe')
T:SetCraftingReservation(grey, nil)
T:SetManual(grey, 'REVIEW')
assert(T:CanAutoVendor(grey) == false, 'review grey item must never be vendor-safe')
T:SetManual(grey, nil)

local liveJunk = {
  [1] = {itemID = 123, stackCount = 3, quality = 0, isLocked = false, hasNoValue = false},
  [2] = {itemID = 124, stackCount = 2, quality = 0, isLocked = false, hasNoValue = false},
  [3] = {itemID = 125, stackCount = 1, quality = 0, isLocked = false, hasNoValue = false},
}
C_Container.GetContainerItemInfo = function(_, slot) return liveJunk[slot] end
local junkItems = {
  {id = 123, quality = 0, count = 3, bag = 0, slot = 1},
  {id = 124, quality = 0, count = 2, bag = 0, slot = 2},
  {id = 125, quality = 0, count = 1, bag = 0, slot = 3},
}
T:SetProtected(junkItems[2], true)
local total, incomplete = T:GetSellableJunkValue(junkItems, function(item)
  if item.id == 123 then return 250 end
  return nil
end)
assert(total == 750 and incomplete, 'total must multiply stacks, exclude protected items, and report unknown prices')
liveJunk[3].isLocked = true
total, incomplete = T:GetSellableJunkValue(junkItems, function() return 250 end)
assert(total == 750 and not incomplete, 'locked items must be excluded from the sellable total')
liveJunk[1].stackCount = 4
total, incomplete = T:GetSellableJunkValue(junkItems, function() return 250 end)
assert(total == 0 and incomplete, 'stale live item quantities must not produce a misleading total')
liveJunk[1].stackCount = 3
liveJunk[1].hasNoValue = true
total, incomplete = T:GetSellableJunkValue(junkItems, function() return 250 end)
assert(total == 0 and not incomplete, 'items with no vendor value must be excluded')
liveJunk[1].hasNoValue = 'secret'
total, incomplete = T:GetSellableJunkValue(junkItems, function() return 250 end)
assert(total == 0 and incomplete, 'restricted live metadata must make the estimate incomplete')
T:SetProtected(junkItems[2], false)

local unknown = {id = 'secret', quality = nil}
local unknownEval = T:Evaluate(unknown)
assert(unknownEval.state == 'REVIEW')

local inventoryRevision = 1
triageNS.InventoryData = {
  GetRevision = function() return inventoryRevision end,
  GetKey = function() return 'Test-Realm' end,
  GetCharacters = function() return {['Test-Realm'] = true, ['Alt-Realm'] = true} end,
  GetItems = function(_, key)
    if key == 'Test-Realm' then return {{id = 700, count = 2}} end
    if key == 'Alt-Realm' then return {{id = 700, count = 3}} end
    return {}
  end,
}
local bankRevision = 1
triageNS.BankData = {
  GetRevision = function() return bankRevision end,
  SearchAll = function()
    return {
      {bankType = 'Character', character = 'Test-Realm', tabID = 1, slot = 1,
        item = {id = 700, count = 4}},
      {bankType = 'Account', character = 'Warband', tabID = 2, slot = 1,
        item = {id = 700, count = 5}},
    }
  end,
}
T:InvalidateAccountItemCache()
local countsA = T:GetAccountItemCounts({id = 700})
local countsB = T:GetAccountItemCounts({id = 700})
assert(countsA == countsB, 'repeated account count evaluation must reuse the cache')
assert(countsA.total == 14 and countsA.live == 2 and countsA.cached == 12,
  'live, character bank and Warband counts must be accurate')
inventoryRevision = 2
local countsC = T:GetAccountItemCounts({id = 700})
assert(countsC.total == 14, 'inventory revision invalidation must rebuild counts')

ArmoryPrototypeDB.triage.professionCache.characters = {
  ['Test-Realm'] = {
    updated = 1234,
    knownRecipes = {
      {recipeID = 900, name = 'Test Recipe', profession = 'Blacksmithing',
        reagents = {{itemID = 700, quantity = 2}}},
    },
  },
}
T:InvalidateProfessionCache()
local professionA = T:GetKnownProfessions({id = 700})
local professionB = T:GetKnownProfessions({id = 700})
assert(professionA == professionB and #professionA == 1,
  'repeated profession lookup must reuse an item index')

local inventorySourceFile = assert(io.open('Modules/Bags/InventoryWindow.lua', 'r'))
local inventorySource = inventorySourceFile:read('*a')
inventorySourceFile:close()
local hookCount = 0
local start = 1
while true do
  local found = inventorySource:find("HookScript('OnEnter'", start, true)
  if not found then break end
  hookCount = hookCount + 1
  start = found + 1
end
assert(hookCount == 1,
  'inventory refresh must not install repeated Triage tooltip callbacks')

triageNS.GetSetting = function(key)
  if key == 'qolDurabilityWarning' then return false end
  if key == 'qolInventoryCapacity' then return false end
  if key == 'qolWarningThreshold' then return 30 end
  return nil
end
triageNS.InventoryData = nil
triageNS.BankData = nil

InCombatLockdown = function() return false end
CanMerchantRepair = function() return false end
GetRepairAllCost = function() return nil, false end
GetMoney = function() return 0 end
UIParent = {}

local soldCalls = 0
C_Container = {
  GetContainerNumSlots = function() return 1 end,
  GetContainerItemInfo = function()
    return {
      itemID = 123,
      stackCount = 1,
      quality = 0,
      isLocked = false,
      hasNoValue = false,
    }
  end,
  GetContainerItemLink = function() return nil end,
  UseContainerItem = function()
    soldCalls = soldCalls + 1
  end,
}
C_Timer = {After = function(_, callback) callback() end}
MerchantFrame = {IsShown = function() return true end}

T:SetProtected(grey, true)
local enhancedFrames = {}
local enhancedOriginalCreateFrame = CreateFrame
CreateFrame = function()
  local frame = enhancedOriginalCreateFrame()
  frame.RegisterEvent = function() end
  enhancedFrames[#enhancedFrames + 1] = frame
  return frame
end
local enhancedChunk = assert(loadfile('Core/EnhancedQoL.lua'))
enhancedChunk('ArmoryPrototype', triageNS)
triageNS.EnhancedQoL:SetSellGrey(true)
enhancedFrames[1].OnEvent(enhancedFrames[1], 'MERCHANT_SHOW')
assert(soldCalls == 0, 'Enhanced QoL must not sell a Triage-protected grey item')

T:SetProtected(grey, false)
enhancedFrames[1].OnEvent(enhancedFrames[1], 'MERCHANT_CLOSED')
enhancedFrames[1].OnEvent(enhancedFrames[1], 'MERCHANT_SHOW')
assert(soldCalls == 6, 'unprotected verified grey item should remain eligible for optional selling (actual '..tostring(soldCalls)..')')

print('Obsidian Triage tests passed')
