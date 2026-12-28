local _, ns = ...
ns.Triage = ns.Triage or {}
local T = ns.Triage

local CATEGORIES = {'KEEP', 'AUCTION CANDIDATES', 'VENDOR CANDIDATES', 'POSSIBLE DISENCHANT', 'REVIEW'}
T.categories = CATEGORIES

local MAX_HISTORY = 100
local vendorInfoRequested = {}

local function secret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value)
end

local function db()
    if ns.TriagePersistence and ns.TriagePersistence.EnsureDB then
        return ns.TriagePersistence:EnsureDB()
    end
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    ArmoryPrototypeDB.triage = ArmoryPrototypeDB.triage or {}
    local cfg = ArmoryPrototypeDB.triage
    cfg.schema = cfg.schema or 2
    cfg.manual = cfg.manual or {}
    cfg.protected = cfg.protected or {}
    cfg.notes = cfg.notes or {}
    cfg.preferences = cfg.preferences or {}
    cfg.decisions = cfg.decisions or {}
    cfg.questCache = cfg.questCache or {schema = 1, associations = {}, verified = {}, zones = {}}
    cfg.questCache.associations = cfg.questCache.associations or {}
    cfg.questCache.verified = cfg.questCache.verified or {}
    cfg.questCache.zones = cfg.questCache.zones or {}
    cfg.professionCache = cfg.professionCache or {schema = 1, characters = {}}
    cfg.professionCache.characters = cfg.professionCache.characters or {}
    cfg.professionCache.itemIndex = cfg.professionCache.itemIndex or {}
    cfg.collectionCache = cfg.collectionCache or {schema = 1, items = {}}
    cfg.collectionCache.items = cfg.collectionCache.items or {}
    cfg.economyCache = cfg.economyCache or {schema = 1, estimates = {}}
    cfg.economyCache.estimates = cfg.economyCache.estimates or {}
    cfg.reservations = cfg.reservations or {}
    cfg.accountCountCache = cfg.accountCountCache or {signature = nil, items = {}}
    cfg.accountCountCache.items = cfg.accountCountCache.items or {}
    cfg.equipmentSetCache = cfg.equipmentSetCache or {signature = nil, setIDs = {}, complete = false}
    cfg.equipmentSetCache.setIDs = cfg.equipmentSetCache.setIDs or {}
    return cfg
end

local function itemKey(item)
    if ns.TriagePersistence and ns.TriagePersistence.GetItemKey then
        return ns.TriagePersistence:GetItemKey(item)
    end
    if not item then return nil end
    if type(item.identity) == 'string' and not secret(item.identity) then return item.identity end
    if type(item.guid) == 'string' and not secret(item.guid) then return 'guid:' .. item.guid end
    if type(item.link) == 'string' and not secret(item.link) then return 'link:' .. item.link end
    if type(item.id) == 'number' and not secret(item.id) then return 'id:' .. tostring(item.id) end
    return nil
end

local function isProtectedKey(key)
    local cfg = db()
    return key ~= nil and cfg.protected[key] == true
end

local function addReason(reasons, code, text, source, confidence)
    reasons[#reasons + 1] = {
        code = code,
        text = text,
        source = source,
        confidence = confidence or 'medium'
    }
end

local function isQuestItem(item)
    if item and item.questItem == true then return true end
    if not item or secret(item.id) or type(item.id) ~= 'number' then return false end
    local facts = ns.ItemClassification and ns.ItemClassification:GetItemFacts(item)
    if facts then
        local itemClass = Enum and Enum.ItemClass or {}
        local questClass = type(itemClass.Questitem) == 'number' and itemClass.Questitem or 12
        if facts.classID == questClass or facts.itemType == 'Quest' then return true end
    end
    local getItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    if type(getItemInfo) ~= 'function' then return false end
    local ok, _, _, _, _, _, className = pcall(getItemInfo, item.id)
    return ok and not secret(className) and className == 'Quest'
end

function T:IsQuestItem(item)
    return isQuestItem(item)
end

function T:IsProtected(item)
    return isProtectedKey(itemKey(item))
end

function T:SetProtected(item, protected)
    local key = itemKey(item)
    if not key then return false end
    local cfg = db()
    local before = cfg.protected[key] == true
    cfg.protected[key] = protected == true or nil
    if before ~= (protected == true) then
        self:RecordDecision(item, before and 'PROTECTED' or nil,
            protected and 'PROTECTED' or nil, 'manual protection')
    end
    return true
end

function T:GetManual(item)
    local key = itemKey(item)
    local value = key and db().manual[key]
    if value == 'KEEP' or value == 'AUCTION CANDIDATES'
        or value == 'VENDOR CANDIDATES' or value == 'POSSIBLE DISENCHANT'
        or value == 'REVIEW' then
        return value
    end
    return nil
end

function T:RecordDecision(item, before, after, trigger)
    if not item or type(trigger) ~= 'string' or before == after then return false end
    local cfg = db()
    cfg.decisions = cfg.decisions or {}
    cfg.decisions[#cfg.decisions + 1] = {
        itemID = type(item.id) == 'number' and item.id or nil,
        identity = itemKey(item),
        before = before,
        after = after,
        trigger = trigger,
        timestamp = type(time) == 'function' and time() or nil
    }
    while #cfg.decisions > MAX_HISTORY do
        table.remove(cfg.decisions, 1)
    end
    if ns.EnhancedQoL and ns.EnhancedQoL.Refresh then ns.EnhancedQoL:Refresh() end
    return true
end

function T:SetManual(item, category)
    local key = itemKey(item)
    if not key then return false end
    if category == nil then
        local before = db().manual[key]
        db().manual[key] = nil
        self:RecordDecision(item, before, nil, 'manual classification cleared')
        return true
    end
    if category == 'AUCTION CANDIDATES' and not self:IsAuctionEligible(item) then
        db().manual[key] = 'REVIEW'
        self:RecordDecision(item, nil, 'REVIEW', 'uncertain auction eligibility')
        return false
    end
    for _, valid in ipairs(CATEGORIES) do
        if category == valid then
            local before = db().manual[key]
            db().manual[key] = category
            self:RecordDecision(item, before, category, 'manual classification')
            return true
        end
    end
    db().manual[key] = nil
    return true
end

function T:GetNote(item)
    local key = itemKey(item)
    local note = key and db().notes[key]
    return type(note) == 'string' and note or nil
end

function T:SetNote(item, note)
    local key = itemKey(item)
    if not key then return false end
    note = type(note) == 'string' and note:match('^%s*(.-)%s*$') or ''
    if note == '' then
        db().notes[key] = nil
        self:RecordDecision(item, 'NOTE', nil, 'personal note cleared')
    else
        db().notes[key] = string.sub(note, 1, 500)
        self:RecordDecision(item, nil, 'NOTE', 'personal note updated')
    end
    return true
end

if type(StaticPopupDialogs) == 'table' then
    StaticPopupDialogs['ARMORY_TRIAGE_ITEM_NOTE'] = {
        text = 'Personal item note:',
        button1 = 'Save',
        button2 = 'Cancel',
        hasEditBox = true,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        preferredIndex = 3,
        OnShow = function(self, data)
            if self.editBox then
                self.editBox:SetText(data and T:GetNote(data) or '')
                self.editBox:SetFocus()
            end
        end,
        OnAccept = function(self, data)
            if self.editBox then T:SetNote(data, self.editBox:GetText()) end
        end
    }
end

function T:EditNote(item)
    if type(StaticPopup_Show) == 'function' then
        StaticPopup_Show('ARMORY_TRIAGE_ITEM_NOTE', nil, nil, item)
        return true
    end
    return false
end

function T:GetDecisionHistory(limit)
    local cfg = db()
    limit = type(limit) == 'number' and math.max(1, math.min(MAX_HISTORY, math.floor(limit))) or 30
    local result = {}
    for index = #cfg.decisions, math.max(1, #cfg.decisions - limit + 1), -1 do
        result[#result + 1] = cfg.decisions[index]
    end
    return result
end

function T:GetPreferences()
    local cfg = db()
    local preferences = cfg.preferences
    preferences.enabled = preferences.enabled ~= false
    if preferences.tooltipVerbosity == nil then preferences.tooltipVerbosity = 'compact' end
    if preferences.tooltipLocation == nil then preferences.tooltipLocation = 'both' end
    if preferences.tooltipDetailedShift == nil then preferences.tooltipDetailedShift = true end
    if preferences.tooltipVendorValue == nil then preferences.tooltipVendorValue = true end
    preferences.quest = preferences.quest ~= false
    preferences.profession = preferences.profession ~= false
    preferences.collection = preferences.collection ~= false
    preferences.accountCounts = preferences.accountCounts ~= false
    preferences.auctionator = preferences.auctionator ~= false
    preferences.vendorCompare = preferences.vendorCompare ~= false
    preferences.cachedDataWarnings = preferences.cachedDataWarnings ~= false
    preferences.autoVendorSafeguards = preferences.autoVendorSafeguards ~= false
    preferences.decisionHistory = preferences.decisionHistory ~= false
    preferences.personalNotes = preferences.personalNotes ~= false
    return preferences
end

function T:SetPreference(key, value)
    local valid = {
        enabled = true,
        quest = true,
        profession = true,
        collection = true,
        accountCounts = true,
        auctionator = true,
        vendorCompare = true,
        cachedDataWarnings = true,
        autoVendorSafeguards = true,
        decisionHistory = true,
        personalNotes = true
    }
    if key == 'tooltipLocation' then
        if value ~= 'armory' and value ~= 'blizzard'
            and value ~= 'both' and value ~= 'off' then
            return false
        end
        db().preferences.tooltipLocation = value
        if ns.ItemTooltipPresenter and ns.ItemTooltipPresenter.RefreshActive then
            ns.ItemTooltipPresenter:RefreshActive()
        end
        return true
    end
    if key == 'tooltipDetailedShift' or key == 'tooltipVendorValue' then
        db().preferences[key] = value == true
        if ns.ItemTooltipPresenter and ns.ItemTooltipPresenter.RefreshActive then
            ns.ItemTooltipPresenter:RefreshActive()
        end
        return true
    end
    if key == 'tooltipVerbosity' then
        if value ~= 'compact' and value ~= 'expanded' then return false end
        db().preferences.tooltipVerbosity = value
        if ns.ItemTooltipPresenter and ns.ItemTooltipPresenter.RefreshActive then
            ns.ItemTooltipPresenter:RefreshActive()
        end
        return true
    end
    if not valid[key] then return false end
    db().preferences[key] = value == true
    if key == 'enabled' and ns.ItemTooltipPresenter and ns.ItemTooltipPresenter.RefreshActive then
        ns.ItemTooltipPresenter:RefreshActive()
    end
    return true
end

function T:GetEquipmentSetItemIDs()
    local cache = db().equipmentSetCache
    local now = type(time) == 'function' and time() or 0
    if cache.complete == true and cache.updated
        and type(cache.updated) == 'number' and now - cache.updated < 5 then
        return cache.setIDs
    end

    local setIDs = {}
    if not C_EquipmentSet or type(C_EquipmentSet.GetEquipmentSetIDs) ~= 'function'
        or type(C_EquipmentSet.GetItemLocations) ~= 'function' then
        cache.setIDs = setIDs
        cache.complete = false
        cache.updated = now
        return setIDs
    end

    local ok, ids = pcall(C_EquipmentSet.GetEquipmentSetIDs)
    if not ok or secret(ids) or type(ids) ~= 'table' then
        cache.setIDs = setIDs
        cache.complete = false
        cache.updated = now
        return setIDs
    end

    local complete = true
    for _, setID in ipairs(ids) do
        if not secret(setID) and type(setID) == 'number' then
            local locationOK, locations = pcall(C_EquipmentSet.GetItemLocations, setID)
            if not locationOK or secret(locations) or type(locations) ~= 'table' then
                complete = false
            else
                for _, location in ipairs(locations) do
                    if type(location) == 'table' and C_Item
                        and type(C_Item.GetItemID) == 'function' then
                        local itemOK, itemID = pcall(C_Item.GetItemID, location)
                        if itemOK and type(itemID) == 'number'
                            and not secret(itemID) and itemID > 0 then
                            setIDs[itemID] = true
                        end
                    elseif type(location) == 'number'
                        and location ~= -1 and location ~= 0 and location ~= 1
                        and type(EquipmentManager_UnpackLocation) == 'function' then
                        local unpackOK, player, bank, bags, voidStorage, slot, bag =
                            pcall(EquipmentManager_UnpackLocation, location)
                        if unpackOK and player == true and bank ~= true and voidStorage ~= true then
                            local itemID
                            if bags == true and type(bag) == 'number' and type(slot) == 'number'
                                and C_Container and type(C_Container.GetContainerItemID) == 'function' then
                                local itemOK, value = pcall(C_Container.GetContainerItemID, bag, slot)
                                if itemOK then itemID = value end
                            elseif bags ~= true and type(slot) == 'number'
                                and type(GetInventoryItemID) == 'function' then
                                local itemOK, value = pcall(GetInventoryItemID, 'player', slot)
                                if itemOK then itemID = value end
                            end
                            if type(itemID) == 'number' and not secret(itemID) and itemID > 0 then
                                setIDs[itemID] = true
                            end
                        end
                    end
                end
            end
        end
    end

    cache.setIDs = setIDs
    cache.complete = complete
    cache.updated = now
    return setIDs
end

function T:IsEquipmentSetItem(item)
    if not item or secret(item.id) or type(item.id) ~= 'number' then return false end
    return self:GetEquipmentSetItemIDs()[item.id] == true
end

function T:InvalidateEquipmentSetCache()
    local cache = db().equipmentSetCache
    cache.updated = nil
    cache.complete = false
    cache.setIDs = {}
end

if type(CreateFrame) == 'function' then
    local equipmentEvents = CreateFrame('Frame')
    if type(equipmentEvents.RegisterEvent) == 'function' then
        equipmentEvents:RegisterEvent('EQUIPMENT_SETS_CHANGED')
        equipmentEvents:RegisterEvent('PLAYER_EQUIPMENT_CHANGED')
        equipmentEvents:RegisterEvent('BAG_UPDATE_DELAYED')
        equipmentEvents:RegisterEvent('BANKFRAME_OPENED')
        equipmentEvents:RegisterEvent('BANKFRAME_CLOSED')
        equipmentEvents:RegisterEvent('PLAYER_ENTERING_WORLD')
    end
    if type(equipmentEvents.SetScript) == 'function' then
        equipmentEvents:SetScript('OnEvent', function()
            T:InvalidateEquipmentSetCache()
            T:InvalidateAccountItemCache()
        end)
    end
end

local function isEquipment(item)
    if not item or secret(item.id) or type(item.id) ~= 'number' then return false end
    local facts = ns.ItemClassification and ns.ItemClassification:GetItemFacts(item)
    if facts and type(facts.isEquipment) == 'boolean' then return facts.isEquipment end
    if C_Item and type(C_Item.GetItemInfoInstant) == 'function' then
        local ok, _, _, _, _, classID = pcall(C_Item.GetItemInfoInstant, item.id)
        if ok and type(classID) == 'number' and type(Enum) == 'table'
            and type(Enum.ItemClass) == 'table' then
            return classID == Enum.ItemClass.Armor or classID == Enum.ItemClass.Weapon
        end
    end
    local getItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    if type(getItemInfo) ~= 'function' then return false end
    local ok, _, _, _, _, _, className = pcall(getItemInfo, item.id)
    return ok and (className == 'Armor' or className == 'Weapon')
end

local function isPossibleDisenchant(item)
    if not item or item.enchanting ~= true then return false end
    if isQuestItem(item) or item.bindStatus == 'WARBOUND' or item.warbound == true then return false end
    if not isEquipment(item) then return false end
    local quality = type(item.quality) == 'number' and item.quality or nil
    return quality ~= nil and quality >= 2 and quality <= 4
end

function T:IsPossibleDisenchant(item)
    return isPossibleDisenchant(item)
end

function T:IsAuctionEligible(item)
    if not item or isQuestItem(item) then return false end
    if secret(item.bindStatus) or secret(item.warbound) or secret(item.link) then return false end
    if item.bindStatus == 'BOUND' or item.bindStatus == 'WARBOUND' or item.warbound == true then
        return false
    end
    if item.bindStatus ~= nil and item.bindStatus ~= '' then return false end

    if type(item.link) == 'string' then
        local getInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
        if type(getInfo) == 'function' then
            local ok, itemName, itemLink, itemQuality, itemLevel, itemMinLevel,
                itemType, itemSubType, itemStackCount, itemEquipLoc, itemTexture,
                sellPrice, classID, subclassID, bindType =
                pcall(getInfo, item.link)
            if ok and not secret(bindType) and type(bindType) == 'number' then
                local bindNone = Enum and Enum.ItemBind and Enum.ItemBind.None or 0
                local bindPickup = Enum and Enum.ItemBind
                    and (Enum.ItemBind.OnAcquire or Enum.ItemBind.OnPickup) or 1
                local bindEquip = Enum and Enum.ItemBind and Enum.ItemBind.OnEquip or 2
                local bindAccount = Enum and Enum.ItemBind
                    and (Enum.ItemBind.Account or Enum.ItemBind.BnetAccount) or 3
                local bindQuest = Enum and Enum.ItemBind and Enum.ItemBind.Quest or 4
                if bindType == bindNone then return true end
                if bindType == bindEquip then
                    if item.bindStatus == 'BOUND' or item.bindStatus == 'WARBOUND' then return false end
                    return true
                end
                if bindType == bindPickup or bindType == bindAccount or bindType == bindQuest then
                    return false
                end
                return false
            end
        end
        return false
    end
    return false
end

function T:RegisterQuestAssociation(itemID, questID, relationType, source, confidence)
    if type(itemID) ~= 'number' or itemID <= 0 then return false end
    if type(questID) ~= 'number' or questID <= 0 then return false end
    if relationType ~= 'starts' and relationType ~= 'objective' and relationType ~= 'reward'
        and relationType ~= 'turn-in' then
        return false
    end
    local cfg = db()
    local associations = cfg.questCache.associations
    local key = tostring(itemID)
    associations[key] = associations[key] or {}
    for _, association in ipairs(associations[key]) do
        if association.questID == questID and association.type == relationType then
            association.source = source or association.source
            association.confidence = confidence or association.confidence
            association.lastVerified = type(time) == 'function' and time() or nil
            return true
        end
    end
    associations[key][#associations[key] + 1] = {
        questID = questID,
        type = relationType,
        source = source or 'verified-mapping',
        confidence = confidence or 'high',
        lastVerified = type(time) == 'function' and time() or nil
    }
    return true
end

function T:GetQuestAssociations(item)
    if not item or type(item.id) ~= 'number' or secret(item.id) then return {} end
    if self:GetPreferences().quest == false then return {} end
    local associations = {}
    local cfg = db()
    local stored = cfg.questCache.associations[tostring(item.id)]
    if type(stored) == 'table' then
        for _, association in ipairs(stored) do
            associations[#associations + 1] = association
        end
    end

    if type(item.name) == 'string' and not secret(item.name)
        and C_QuestLog and type(C_QuestLog.GetAllQuestIDs) == 'function' then
        local ok, questIDs = pcall(C_QuestLog.GetAllQuestIDs)
        if ok and type(questIDs) == 'table' then
            local needle = item.name:lower()
            for _, questID in ipairs(questIDs) do
                if type(questID) == 'number' then
                    local title
                    if type(C_QuestLog.GetTitleForQuestID) == 'function' then
                        local titleOK, value = pcall(C_QuestLog.GetTitleForQuestID, questID)
                        if titleOK then title = value end
                    end
                    if C_QuestLog.GetQuestObjectives then
                        local objectiveOK, objectives = pcall(C_QuestLog.GetQuestObjectives, questID)
                        if objectiveOK and type(objectives) == 'table' then
                            for _, objective in ipairs(objectives) do
                                local text = type(objective.text) == 'string' and objective.text:lower() or nil
                                if text and text:find(needle, 1, true) then
                                    associations[#associations + 1] = {
                                        questID = questID,
                                        questTitle = title,
                                        type = 'objective',
                                        source = 'live-objective-text',
                                        confidence = 'low',
                                        active = true,
                                        objective = objective,
                                        repeatable = self:IsRepeatableQuest(questID),
                                        completed = self:IsQuestCompleted(questID)
                                    }
                                    break
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return associations
end

function T:IsQuestCompleted(questID)
    if C_QuestLog and type(C_QuestLog.IsQuestFlaggedCompleted) == 'function'
        and type(questID) == 'number' then
        local ok, completed = pcall(C_QuestLog.IsQuestFlaggedCompleted, questID)
        if ok and type(completed) == 'boolean' and not secret(completed) then
            return completed
        end
    end
    return nil
end

function T:IsRepeatableQuest(questID)
    if C_QuestLog and type(C_QuestLog.IsRepeatableQuest) == 'function'
        and type(questID) == 'number' then
        local ok, repeatable = pcall(C_QuestLog.IsRepeatableQuest, questID)
        if ok and type(repeatable) == 'boolean' and not secret(repeatable) then
            return repeatable
        end
    end
    return nil
end

function T:IsQuestActive(questID)
    if C_QuestLog and type(C_QuestLog.IsOnQuest) == 'function'
        and type(questID) == 'number' then
        local ok, active = pcall(C_QuestLog.IsOnQuest, questID)
        if ok and type(active) == 'boolean' and not secret(active) then
            return active
        end
    end
    return nil
end

function T:GetQuestDetails(association)
    if not association or type(association.questID) ~= 'number' then return association end
    local questID = association.questID
    if not association.questTitle and C_QuestLog and type(C_QuestLog.GetTitleForQuestID) == 'function' then
        local ok, title = pcall(C_QuestLog.GetTitleForQuestID, questID)
        if ok and type(title) == 'string' and not secret(title) then association.questTitle = title end
    end
    association.completed = self:IsQuestCompleted(questID)
    association.repeatable = self:IsRepeatableQuest(questID)
    association.active = self:IsQuestActive(questID)
    return association
end

function T:SetCraftingReservation(item, quantity)
    local id = item and item.id
    if type(id) ~= 'number' or secret(id) then return false end
    if quantity == nil then quantity = 0
    elseif type(quantity) ~= 'number' then return false
    else quantity = math.floor(quantity) end
    if quantity < 1 then
        db().reservations[tostring(id)] = nil
        self:RecordDecision(item, 'CRAFTING RESERVATION', nil, 'crafting reservation cleared')
    else
        db().reservations[tostring(id)] = math.min(quantity, 100000)
        self:RecordDecision(item, nil, 'CRAFTING RESERVATION', 'crafting reservation changed')
    end
    return true
end

function T:GetCraftingReservation(item)
    local id = item and item.id
    if type(id) ~= 'number' or secret(id) then return nil end
    local quantity = db().reservations[tostring(id)]
    return type(quantity) == 'number' and quantity or nil
end

function T:InvalidateProfessionCache()
    local cfg = db()
    cfg.professionCache = cfg.professionCache or {schema = 1, characters = {}, itemIndex = {}}
    cfg.professionCache.itemIndex = {}
end

function T:GetKnownProfessions(item)
    local result = {}
    if self:GetPreferences().profession == false then return result end
    local id = item and item.id
    if type(id) ~= 'number' or secret(id) then return result end
    local professionCache = db().professionCache
    professionCache.itemIndex = professionCache.itemIndex or {}
    local key = tostring(id)
    if type(professionCache.itemIndex[key]) == 'table' then
        return professionCache.itemIndex[key]
    end
    local cache = professionCache.characters
    for characterKey, character in pairs(cache) do
        if type(character) == 'table' then
            local recipes = character.knownRecipes
            if type(recipes) == 'table' then
                for _, recipe in pairs(recipes) do
                    if type(recipe) == 'table' and type(recipe.reagents) == 'table' then
                        for _, reagent in ipairs(recipe.reagents) do
                            if reagent.itemID == id then
                                result[#result + 1] = {
                                    character = characterKey,
                                    profession = recipe.profession,
                                    recipeID = recipe.recipeID,
                                    recipeName = recipe.name,
                                    quantity = reagent.quantity,
                                    updated = character.updated
                                }
                            end
                        end
                    end
                end
            end
        end
    end
    professionCache.itemIndex[key] = result
    local count = 0
    for indexKey in pairs(professionCache.itemIndex) do
        count = count + 1
        if count > 500 then
            professionCache.itemIndex[indexKey] = nil
            break
        end
    end
    return result
end

function T:GetCollectionStatus(item)
    if self:GetPreferences().collection == false then
        return {status = 'UNKNOWN', source = 'disabled', confidence = 'low'}
    end
    if not item or type(item.id) ~= 'number' or secret(item.id) then
        return {status = 'UNKNOWN', source = 'live', confidence = 'low'}
    end
    local itemID = item.id

    if C_ToyBox and type(C_ToyBox.PlayerHasToy) == 'function' then
        local ok, collected = pcall(C_ToyBox.PlayerHasToy, itemID)
        if ok and type(collected) == 'boolean' and not secret(collected) then
            return {status = collected and 'COLLECTED' or 'UNCOLLECTED', kind = 'toy',
                source = 'C_ToyBox.PlayerHasToy', confidence = 'high'}
        end
    end

    if C_TransmogCollection and type(C_TransmogCollection.PlayerHasTransmog) == 'function' then
        local ok, collected = pcall(C_TransmogCollection.PlayerHasTransmog, itemID)
        if ok and type(collected) == 'boolean' and not secret(collected) then
            return {status = collected and 'COLLECTED' or 'UNCOLLECTED', kind = 'transmog',
                source = 'C_TransmogCollection.PlayerHasTransmog', confidence = 'high'}
        end
    end

    if C_MountJournal and type(C_MountJournal.GetMountFromItem) == 'function' then
        local ok, mountID = pcall(C_MountJournal.GetMountFromItem, itemID)
        if ok and type(mountID) == 'number' and mountID > 0
            and type(C_MountJournal.GetMountInfoByID) == 'function' then
            local infoOK, _, _, _, _, _, _, _, _, _, collected = pcall(C_MountJournal.GetMountInfoByID, mountID)
            if infoOK and type(collected) == 'boolean' then
                return {status = collected and 'COLLECTED' or 'UNCOLLECTED', kind = 'mount',
                    source = 'C_MountJournal.GetMountInfoByID', confidence = 'high'}
            end
        end
    end

    if C_PetJournal and type(C_PetJournal.GetPetInfoByItemID) == 'function' then
        local infoPacked = {pcall(C_PetJournal.GetPetInfoByItemID, itemID)}
        local infoOK = infoPacked[1]
        local speciesID = infoPacked[14]
        if infoOK and type(speciesID) == 'number' and speciesID > 0
            and type(C_PetJournal.GetNumCollectedInfo) == 'function' then
            local countOK, numCollected, limit =
                pcall(C_PetJournal.GetNumCollectedInfo, speciesID)
            if countOK and type(numCollected) == 'number'
                and not secret(numCollected) then
                if numCollected > 0 then
                    return {status = 'COLLECTED', kind = 'pet',
                        source = 'C_PetJournal.GetNumCollectedInfo', confidence = 'high'}
                end
                if type(limit) == 'number' and not secret(limit) and limit > 0 then
                    return {status = 'UNCOLLECTED', kind = 'pet',
                        source = 'C_PetJournal.GetNumCollectedInfo', confidence = 'high'}
                end
            end
        end
    end

    local cached = db().collectionCache.items[tostring(itemID)]
    if type(cached) == 'table' then
        return {
            status = cached.status or 'UNKNOWN',
            kind = cached.kind,
            source = 'cached',
            confidence = 'low',
            updated = cached.updated
        }
    end
    return {status = 'UNKNOWN', source = 'live', confidence = 'low'}
end

function T:GetVendorPrice(item)
    if ns.TriageValuation and ns.TriageValuation.GetVendorPrice then
        local value = ns.TriageValuation:GetVendorPrice(item)
        if value ~= nil then return value end
    end
    if ns.ItemValue and ns.ItemValue.GetVendorPrice then
        local value = ns.ItemValue:GetVendorPrice(item)
        if value ~= nil then return value end
    end
    if not item then return nil end
    local itemInfo = item.link or item.id
    if itemInfo == nil or secret(itemInfo) then return nil end
    local getItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
    if type(getItemInfo) ~= 'function' then return nil end
    local ok, _, _, _, _, _, _, _, _, _, _, price = pcall(getItemInfo, itemInfo)
    if ok and type(price) == 'number' and not secret(price) and price >= 0 then
        if type(item.id) == 'number' and not secret(item.id) then vendorInfoRequested[item.id] = nil end
        return price
    end
    if type(item.id) == 'number' and not secret(item.id) and item.id > 0
        and not vendorInfoRequested[item.id]
        and C_Item and type(C_Item.RequestLoadItemDataByID) == 'function' then
        vendorInfoRequested[item.id] = true
        local requested, err = pcall(C_Item.RequestLoadItemDataByID, item.id)
        if not requested then
            print('Armory: Could not request vendor information for item ' .. item.id .. ': ' .. tostring(err))
        end
    end
    return nil
end

function T:GetAuctionEstimate(item)
    if not item or not self:IsAuctionEligible(item) then
        return nil
    end
    if self:GetPreferences().auctionator == false then return nil end
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if type(api) ~= 'table' then return nil end
    local getPrice = api.GetAuctionPriceByItemLink or api.GetAuctionPriceByItemID
    if type(getPrice) ~= 'function' then return nil end
    local ok, price
    if api.GetAuctionPriceByItemLink and type(item.link) == 'string' then
        ok, price = pcall(api.GetAuctionPriceByItemLink, 'ArmoryPrototype', item.link)
    elseif type(item.id) == 'number' then
        ok, price = pcall(api.GetAuctionPriceByItemID, 'ArmoryPrototype', item.id)
    end
    if not ok or type(price) ~= 'number' or secret(price) or price <= 0 then return nil end
    db().economyCache.estimates[tostring(item.id)] = {
        price = price,
        source = 'Auctionator',
        updated = type(time) == 'function' and time() or nil
    }
    return {price = price, source = 'Auctionator',
        updated = type(time) == 'function' and time() or nil}
end

function T:GetAccountItemCounts(item)
    if self:GetPreferences().accountCounts == false then
        return {live = 0, cached = 0, total = 0, partial = true, stale = true, disabled = true}
    end
    local id = item and item.id
    if type(id) ~= 'number' or secret(id) then
        return {live = 0, cached = 0, total = 0, partial = true, stale = true}
    end

    local inventory = ns.InventoryData
    local bank = ns.BankData
    local inventoryRevision = inventory and type(inventory.GetRevision) == 'function'
        and inventory:GetRevision() or 0
    local bankRevision = bank and type(bank.GetRevision) == 'function'
        and bank:GetRevision() or 0
    local characterKey = inventory and type(inventory.GetKey) == 'function'
        and inventory:GetKey() or ''
    local signature = tostring(inventoryRevision) .. ':' .. tostring(bankRevision)
        .. ':' .. tostring(characterKey)
    local cfg = db()
    cfg.accountCountCache = cfg.accountCountCache or {signature = nil, items = {}}
    cfg.accountCountCache.items = cfg.accountCountCache.items or {}
    if cfg.accountCountCache.signature ~= signature then
        cfg.accountCountCache.signature = signature
        cfg.accountCountCache.items = {}
    end
    local cachedCount = cfg.accountCountCache.items[tostring(id)]
    if type(cachedCount) == 'table' then
        return cachedCount
    end

    local live = 0
    local cached = 0
    local stale = false
    local seen = {}
    if inventory and type(inventory.GetCharacters) == 'function'
        and type(inventory.GetKey) == 'function' then
        local currentKey = inventory:GetKey()
        for characterKey in pairs(inventory:GetCharacters()) do
            local characterItems = inventory:GetItems(characterKey)
            for _, characterItem in ipairs(characterItems) do
                if characterItem.id == id then
                    local count = type(characterItem.count) == 'number' and characterItem.count or 1
                    if characterKey == currentKey then live = live + count
                    else cached = cached + count; stale = true end
                end
            end
        end
    end
    if bank and type(bank.SearchAll) == 'function' then
        local bankResults = bank:SearchAll('')
        for _, result in ipairs(bankResults) do
            local bankItem = result.item
            if bankItem and bankItem.id == id then
                local location = result.bankType .. ':' .. tostring(result.character)
                    .. ':' .. tostring(result.tabID) .. ':' .. tostring(result.slot)
                if not seen[location] then
                    seen[location] = true
                    cached = cached + (type(bankItem.count) == 'number' and bankItem.count or 1)
                    stale = true
                end
            end
        end
    end
    local result = {live = live, cached = cached, total = live + cached, partial = cached > 0,
        stale = stale}
    cfg.accountCountCache.items[tostring(id)] = result
    local count = 0
    for key in pairs(cfg.accountCountCache.items) do
        count = count + 1
        if count > 500 then
            cfg.accountCountCache.items[key] = nil
            break
        end
    end
    return result
end

function T:InvalidateAccountItemCache()
    local cfg = db()
    cfg.accountCountCache = {signature = nil, items = {}}
end

function T:Evaluate(item)
    local reasons = {}
    local confidence = 'high'
    local note = self:GetNote(item)
    if note then addReason(reasons, 'personal-note', note, 'personal', 'high') end

    local protected = self:IsProtected(item)
    local setItem = self:IsEquipmentSetItem(item)
    if protected then addReason(reasons, 'protected', 'Manually protected by the player', 'manual', 'high') end
    if setItem then addReason(reasons, 'equipment-set', 'Used by an equipped equipment set', 'C_EquipmentSet', 'high') end

    local questAssociations = self:GetQuestAssociations(item)
    local activeQuest = false
    local completedQuest = false
    local repeatableQuest = false
    for _, association in ipairs(questAssociations) do
        self:GetQuestDetails(association)
        if association.active == true then activeQuest = true end
        if association.completed == true then completedQuest = true end
        if association.repeatable == true then repeatableQuest = true end
        local questName = association.questTitle or ('Quest #' .. tostring(association.questID))
        local status = association.active and 'active'
            or association.completed and 'completed'
            or 'known'
        addReason(reasons, 'quest', questName .. ' (' .. status .. ')',
            association.source or 'quest-database', association.confidence or 'medium')
    end
    if isQuestItem(item) and #questAssociations == 0 then
        addReason(reasons, 'quest-item', 'Classified as a quest item; associations unavailable',
            'Retail item metadata', 'medium')
        confidence = 'medium'
    end

    local reservation = self:GetCraftingReservation(item)
    local professionUses = self:GetKnownProfessions(item)
    if reservation then
        addReason(reasons, 'crafting-reservation',
            ('Reserved quantity: %d'):format(reservation), 'personal reservation', 'high')
    end
    for _, professionUse in ipairs(professionUses) do
        addReason(reasons, 'profession',
            ('Used by %s for %s'):format(professionUse.profession or 'a profession',
                professionUse.recipeName or 'a known recipe'),
            'character profession cache', 'high')
    end

    local collection = self:GetCollectionStatus(item)
    if collection.status == 'UNCOLLECTED' then
        addReason(reasons, 'collection',
            'An uncollected ' .. (collection.kind or 'collection') .. ' appearance/item',
            collection.source, collection.confidence)
    elseif collection.status == 'COLLECTED' then
        addReason(reasons, 'collection',
            'Already collected ' .. (collection.kind or 'collection'), collection.source,
            collection.confidence)
    end

    local disenchant = isPossibleDisenchant(item)
    if disenchant then
        addReason(reasons, 'disenchant',
            'Possibly disenchantable equipment for the current character', 'Retail item metadata', 'medium')
    end

    local vendorPrice = self:GetVendorPrice(item)
    local auction = self:GetAuctionEstimate(item)
    if vendorPrice ~= nil then
        local count = type(item.count) == 'number' and item.count or 1
        addReason(reasons, 'vendor-value',
            ('Vendor value: %d copper per stack'):format(vendorPrice * count),
            'Retail item metadata', 'high')
    end
    if auction then
        addReason(reasons, 'auction-value',
            ('Auction estimate: %d copper'):format(auction.price),
            auction.source .. ' as of ' .. tostring(auction.updated),
            'medium')
    end

    local manual = self:GetManual(item)
    local auctionEligible = self:IsAuctionEligible(item)
    local state
    if protected then
        state = 'PROTECTED'
        confidence = 'high'
    elseif activeQuest or reservation or setItem or collection.status == 'UNCOLLECTED'
        or isQuestItem(item) then
        state = 'KEEP'
        confidence = activeQuest or reservation or setItem and 'high' or 'medium'
    elseif manual then
        if manual == 'AUCTION CANDIDATES' and not auctionEligible then
            state = 'REVIEW'
            addReason(reasons, 'auction-eligibility',
                'Auction eligibility is unknown or the item is restricted', 'Retail binding data', 'high')
        elseif manual == 'POSSIBLE DISENCHANT' and not disenchant then
            state = 'REVIEW'
            addReason(reasons, 'disenchant',
                'Possible disenchant eligibility could not be confirmed', 'Retail item metadata', 'high')
        elseif manual == 'KEEP' then
            state = 'KEEP'
            addReason(reasons, 'manual', 'Manually marked KEEP', 'manual', 'high')
        elseif manual == 'AUCTION CANDIDATES' then
            state = 'AUCTION'
            addReason(reasons, 'manual', 'Manually marked as an auction candidate', 'manual', 'medium')
        elseif manual == 'VENDOR CANDIDATES' then
            state = 'VENDOR'
            addReason(reasons, 'manual', 'Manually marked as a vendor candidate', 'manual', 'medium')
        elseif manual == 'REVIEW' then
            state = 'REVIEW'
            addReason(reasons, 'manual', 'Manually marked for review', 'manual', 'high')
        end
    elseif not item or secret(item.id) or type(item.id) ~= 'number' then
        state = 'REVIEW'
        confidence = 'low'
        addReason(reasons, 'item-data', 'Item identity or metadata is unavailable', 'Retail item data', 'low')
    else
        local quality = type(item.quality) == 'number' and item.quality or nil
        if quality == 0 then
            state = 'VENDOR'
            addReason(reasons, 'quality', 'Poor-quality item', 'Retail item metadata', 'high')
        elseif disenchant then
            state = 'KEEP'
            confidence = 'medium'
        elseif auctionEligible and auction and auction.price
            and (vendorPrice == nil or auction.price > vendorPrice) then
            state = 'AUCTION'
            confidence = 'medium'
        elseif quality and quality >= 1 then
            state = 'KEEP'
            confidence = 'medium'
        else
            state = 'REVIEW'
            confidence = 'low'
            addReason(reasons, 'item-data', 'Insufficient item intelligence', 'Retail item data', 'low')
        end
    end

    local counts = self:GetAccountItemCounts(item)
    if counts.total > 0 then
        addReason(reasons, 'account-count',
            ('Owned across account: %d live/cached (%d live, %d cached)'):format(
                counts.total, counts.live, counts.cached),
            counts.partial and 'Armory cached inventory - partial' or 'Armory inventory',
            counts.stale and 'medium' or 'high')
    end

    if self:GetPreferences().enabled == false then
        state = 'REVIEW'
        confidence = 'low'
        addReason(reasons, 'disabled', 'Obsidian Triage recommendations are disabled',
            'Armory Settings', 'high')
    end

    return {
        state = state,
        reasons = reasons,
        confidence = confidence,
        protected = protected,
        setItem = setItem,
        manual = manual,
        questAssociations = questAssociations,
        activeQuest = activeQuest,
        completedQuest = completedQuest,
        repeatableQuest = repeatableQuest,
        reservation = reservation,
        professionUses = professionUses,
        collection = collection,
        disenchant = disenchant,
        auctionEligible = auctionEligible,
        auction = auction,
        vendorPrice = vendorPrice,
        counts = counts,
        note = note,
        cached = item and item.offline == true or false
    }
end

function T:CanAutoVendor(item)
    if not item or secret(item.id) or type(item.id) ~= 'number' or item.id <= 0 then
        return false, 'item-identity-unavailable'
    end
    if secret(item.quality) or item.quality ~= 0 then return false, 'not-a-grey-item' end
    if secret(item.isLocked) or secret(item.hasNoValue) then return false, 'item-restricted'
    elseif item.isLocked ~= false or item.hasNoValue ~= false then return false, 'item-restricted' end
    if InCombatLockdown and InCombatLockdown() then return false, 'combat-lockdown' end
    local evaluation = self:Evaluate(item)
    if evaluation.protected or evaluation.activeQuest or evaluation.reservation
        or evaluation.setItem or evaluation.collection.status == 'UNCOLLECTED'
        or isQuestItem(item) or evaluation.manual == 'KEEP'
        or evaluation.manual == 'AUCTION CANDIDATES'
        or evaluation.manual == 'REVIEW' then
        return false, 'triage-protection'
    end
    if evaluation.state ~= 'VENDOR' then return false, 'triage-state-not-vendor' end
    return true, 'poor-quality-vendor-candidate'
end

function T:GetSellableJunkValue(items, getPrice)
    local total, incomplete = 0, false
    for _, item in ipairs(items or {}) do
        if secret(item.offline) or item.offline == true then
            incomplete = true
        elseif secret(item.quality) or type(item.quality) ~= 'number' then
            if getPrice then getPrice(item) end
            incomplete = true
        elseif item.quality == 0 then
            local ok, live = false, nil
            if C_Container and type(C_Container.GetContainerItemInfo) == 'function' then
                ok, live = pcall(C_Container.GetContainerItemInfo, item.bag, item.slot)
            end
            if not ok or secret(live) or type(live) ~= 'table'
                or secret(live.itemID) or secret(live.stackCount)
                or secret(live.isLocked) or secret(live.hasNoValue) or secret(live.quality)
                or type(live.isLocked) ~= 'boolean' or type(live.hasNoValue) ~= 'boolean'
                or secret(item.id) or secret(item.count)
                or type(item.count) ~= 'number' or item.count < 1
                or live.itemID ~= item.id or live.stackCount ~= item.count
                or live.quality ~= item.quality then
                incomplete = true
            else
                local candidate = {}
                for key, value in pairs(item) do candidate[key] = value end
                candidate.isLocked, candidate.hasNoValue = live.isLocked, live.hasNoValue
                local price
                if getPrice then price = getPrice(candidate)
                else price = self:GetVendorPrice(candidate) end
                if self:CanAutoVendor(candidate) then
                    if type(price) == 'number' and not secret(price) and price >= 0 then
                        total = total + price * item.count
                    else
                        incomplete = true
                    end
                end
            end
        end
    end
    return total, incomplete
end

function T:Classify(item)
    local evaluation = self:Evaluate(item)
    if evaluation.state == 'PROTECTED' then return 'KEEP' end
    if evaluation.state == 'AUCTION' then return 'AUCTION CANDIDATES' end
    if evaluation.state == 'VENDOR' then return 'VENDOR CANDIDATES' end
    if evaluation.state == 'KEEP' and evaluation.disenchant then return 'POSSIBLE DISENCHANT' end
    if evaluation.state == 'KEEP' then return 'KEEP' end
    return 'REVIEW'
end

function T:Group(items)
    local groups = {}
    for _, category in ipairs(CATEGORIES) do groups[category] = {} end
    for _, item in ipairs(items or {}) do
        local category = self:Classify(item)
        groups[category] = groups[category] or {}
        groups[category][#groups[category]+1] = item
    end
    return groups
end
