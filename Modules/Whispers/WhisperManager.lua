-- ============================================================================
-- ARMORY PROTOTYPE: WHISPER MANAGER (STAGE 1)
-- Captures character and Battle.net whispers, stores bounded per-contact
-- history, manages unread counts, and drives Tabbed or Separate pop-ups.
-- ============================================================================
local addonName, ns = ...
ns.WhisperManager = ns.WhisperManager or {}
local manager = ns.WhisperManager

local MAX_HISTORY_PER_CONTACT = 100
local conversations = {}
local activeOrder = {}
local filterRegistered = false

local function SafeText(v)
  if type(issecretvalue) == 'function' and issecretvalue(v) then return nil end
  if type(v) == 'string' then return v end
  return nil
end

local function SafeNumber(v)
  if type(issecretvalue) == 'function' and issecretvalue(v) then return nil end
  if type(v) == 'number' and v == v then return v end
  return nil
end

function manager:GetSettings()
  ArmoryPrototypeDB = ArmoryPrototypeDB or {}
  ArmoryPrototypeDB.whispers = ArmoryPrototypeDB.whispers or {}
  local s = ArmoryPrototypeDB.whispers
  if s.enabled == nil then s.enabled = true end
  if s.displayMode ~= 'separate' then s.displayMode = 'tabbed' end
  if s.playSound == nil then s.playSound = true end
  if s.hideFromChat == nil then s.hideFromChat = false end
  -- ============================================================
-- WHISPER AUTO-OPEN PREFERENCES
--
-- Incoming and outgoing whispers can be configured separately.
-- Preserve the old autoOpen preference when upgrading.
-- ============================================================

if s.autoOpenIncoming == nil then
    if s.autoOpen ~= nil then
        s.autoOpenIncoming = s.autoOpen
    else
        s.autoOpenIncoming = true
    end
end

if s.autoOpenOutgoing == nil then
    s.autoOpenOutgoing = true
end
  s.history = s.history or {}
  return s
end

local function EnsureConversation(key, displayName, isBNet, bnetAccountID, classFile)
  local s = manager:GetSettings()
  local conv = conversations[key]
  if not conv then
    s.history[key] = s.history[key] or {}
    conv = {
      key = key,
      name = displayName or key,
      isBNet = isBNet == true,
      bnetAccountID = bnetAccountID,
      classFile = classFile,
      unread = 0,
      messages = s.history[key],
    }
    conversations[key] = conv
  else
    if displayName and displayName ~= '' then conv.name = displayName end
    if bnetAccountID then conv.bnetAccountID = bnetAccountID end
    if classFile and classFile ~= '' then conv.classFile = classFile end
  end

  local found = false
  for _, existingKey in ipairs(activeOrder) do
    if existingKey == key then found = true break end
  end
  if not found then
    activeOrder[#activeOrder + 1] = key
  end
  return conv
end

function manager:GetConversations()
  local list = {}
  for _, key in ipairs(activeOrder) do
    if conversations[key] then
      list[#list + 1] = conversations[key]
    end
  end
  return list
end

function manager:GetConversation(key)
  return key and conversations[key] or nil
end

function manager:GetTotalUnread()
  local total = 0
  for _, conv in pairs(conversations) do
    total = total + (conv.unread or 0)
  end
  return total
end

function manager:MarkRead(key)
  local conv = conversations[key]
  if conv then
    conv.unread = 0
  end
end

function manager:CloseConversation(key)
  conversations[key] = nil
  for i = #activeOrder, 1, -1 do
    if activeOrder[i] == key then
      table.remove(activeOrder, i)
    end
  end
  -- Closing a conversation must not generate or reopen messages.
  if ns.WhisperWindow and ns.WhisperWindow.RefreshAll then
    ns.WhisperWindow:RefreshAll()
  end
end

function manager:ClearHistory(key)
  local s = self:GetSettings()
  if key then
    s.history[key] = {}
    if conversations[key] then
      conversations[key].messages = s.history[key]
      conversations[key].unread = 0
    end
  else
    wipe(s.history)
    for _, conv in pairs(conversations) do
      conv.messages = {}
      conv.unread = 0
    end
  end
  if ns.WhisperWindow then
    ns.WhisperWindow:RefreshAll()
  end
end

function manager:SendWhisper(key, text)
  local conv = conversations[key]
  if not conv or type(text) ~= 'string' or text:match('^%s*$') then return false end

  if conv.isBNet and conv.bnetAccountID then
    if type(BNSendWhisper) == 'function' then
      BNSendWhisper(conv.bnetAccountID, text)
      return true
    end
  elseif type(C_ChatInfo) == 'table' and type(C_ChatInfo.SendChatMessage) == 'function' then
    C_ChatInfo.SendChatMessage(text, 'WHISPER', nil, conv.key)
    return true
  end
  return false
end

function manager:RecordMessage(key, displayName, text, isOutgoing, isBNet, bnetAccountID, classFile)
  local s = self:GetSettings()
  if not s.enabled or (ns.ModuleManager and not ns.ModuleManager:IsEnabled('Whispers')) then return end
  local conv = EnsureConversation(key, displayName, isBNet, bnetAccountID, classFile)
  local entry = {
    time = date('%H:%M'),
    text = text,
    outgoing = isOutgoing == true,
  }
  conv.messages[#conv.messages + 1] = entry
  while #conv.messages > MAX_HISTORY_PER_CONTACT do
    table.remove(conv.messages, 1)
  end

  if not isOutgoing then
    conv.unread = (conv.unread or 0) + 1
    if s.playSound and type(PlaySound) == 'function' then
      pcall(PlaySound, 3081)
    end
  else
    conv.unread = 0
  end

  -- Incoming and outgoing auto-open are independent. Reuse existing window.
  if ns.WhisperWindow then
    local shouldOpen = isOutgoing and (s.autoOpenOutgoing ~= false)
      or (not isOutgoing and s.autoOpenIncoming ~= false)
    ns.WhisperWindow:OnMessage(conv, entry, shouldOpen)
  end
end

function manager:SimulateTestWhisper()
  local _, classFile = UnitClass('player')
  self:RecordMessage(
    'TestFriend-Armory',
    'TestFriend',
    'Hey! Testing the Modern Armory whisper window in ' .. (self:GetSettings().displayMode == 'separate' and 'Separate Popup' or 'Tabbed') .. ' mode.',
    false,
    false,
    nil,
    SafeText(classFile) or 'MAGE'
  )
end

local function ChatFilter()
  local s = manager:GetSettings()
  if not s.enabled or (ns.ModuleManager and not ns.ModuleManager:IsEnabled('Whispers')) or not s.hideFromChat then
    return false
  end
  return true
end

function manager:Initialize()
  self:GetSettings()
  -- Filters stay registered but become no-ops while the module is OFF.
  if filterRegistered then return end

   local chatUtil = _G['ChatFrameUtil']
  local addFilter = (type(chatUtil) == 'table' and chatUtil.AddMessageEventFilter)
    or _G['ChatFrame_AddMessageEventFilter']
  if type(addFilter) == 'function' then
    filterRegistered = true
    addFilter('CHAT_MSG_WHISPER', ChatFilter)
    addFilter('CHAT_MSG_WHISPER_INFORM', ChatFilter)
    addFilter('CHAT_MSG_BN_WHISPER', ChatFilter)
    addFilter('CHAT_MSG_BN_WHISPER_INFORM', ChatFilter)
  end
end

local events = CreateFrame('Frame')
events:RegisterEvent('PLAYER_ENTERING_WORLD')
events:RegisterEvent('CHAT_MSG_WHISPER')
events:RegisterEvent('CHAT_MSG_WHISPER_INFORM')
events:RegisterEvent('CHAT_MSG_BN_WHISPER')
events:RegisterEvent('CHAT_MSG_BN_WHISPER_INFORM')

events:SetScript('OnEvent', function(_, event, ...)
  if event == 'PLAYER_ENTERING_WORLD' then
    manager:Initialize()
    return
  end

  local s = manager:GetSettings()
  if not s.enabled or (ns.ModuleManager and not ns.ModuleManager:IsEnabled('Whispers')) then return end

  if event == 'CHAT_MSG_WHISPER' or event == 'CHAT_MSG_WHISPER_INFORM' then
    local msg, author, _, _, _, _, _, _, _, _, _, guid = ...
    local cleanMsg = SafeText(msg)
    local cleanAuthor = SafeText(author)
    if not cleanMsg or not cleanAuthor then return end

    local shortName = cleanAuthor:match('^([^%-]+)') or cleanAuthor
    local classFile = nil
    local cleanGuid = SafeText(guid)
    if cleanGuid and type(GetPlayerInfoByGUID) == 'function' then
      local _, engClass = GetPlayerInfoByGUID(cleanGuid)
      classFile = SafeText(engClass)
    end

    manager:RecordMessage(
      cleanAuthor,
      shortName,
      cleanMsg,
      event == 'CHAT_MSG_WHISPER_INFORM',
      false,
      nil,
      classFile
    )

  elseif event == 'CHAT_MSG_BN_WHISPER' or event == 'CHAT_MSG_BN_WHISPER_INFORM' then
    local msg, author, _, _, _, _, _, _, _, _, _, _, bnetIDAccount = ...
    local cleanMsg = SafeText(msg)
    local cleanAuthor = SafeText(author) or 'Battle.net Friend'
    local acctID = SafeNumber(bnetIDAccount)
    if not cleanMsg or not acctID then return end

    manager:RecordMessage(
      'BN_' .. tostring(acctID),
      cleanAuthor,
      cleanMsg,
      event == 'CHAT_MSG_BN_WHISPER_INFORM',
      true,
      acctID,
      nil
    )
  end
end)
