-- ============================================================================
-- ARMORY PROTOTYPE: WHISPER WINDOW (TABBED & SEPARATE POPUP MODES)
-- Renders incoming and outgoing whispers in Modern Armory style, supporting
-- both a unified tabbed window and individual per-contact pop-up windows.
-- ============================================================================
local addonName, ns = ...
ns.WhisperWindow = ns.WhisperWindow or {}
local ui = ns.WhisperWindow

local tabbedFrame = nil
local selectedKey = nil
local tabButtons = {}
local popupPool = {}
local activePopups = {}

local function GetClassColorHex(conv)
  if conv.isBNet then
    return '00ccff'
  end
  local c = conv.classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[conv.classFile]
  if c then
    return ('%02x%02x%02x'):format(math.floor(c.r * 255), math.floor(c.g * 255), math.floor(c.b * 255))
  end
  return 'ffd100'
end

local function FormatLine(conv, entry)
  local stamp = '|cff777777[' .. tostring(entry.time or '') .. ']|r '
  if entry.outgoing then
    return stamp .. '|cff99d6ffTo [' .. tostring(conv.name) .. ']:|r ' .. tostring(entry.text)
  end
  local hex = GetClassColorHex(conv)
  return stamp .. '|cff' .. hex .. '[' .. tostring(conv.name) .. ']:|r ' .. tostring(entry.text)
end

local function PopulateScrollBox(scrollMsg, conv)
  if not scrollMsg then return end
  scrollMsg:Clear()
  if not conv or not conv.messages then return end
  for _, entry in ipairs(conv.messages) do
    scrollMsg:AddMessage(FormatLine(conv, entry))
  end
end

local function CreateChatWidgetSet(parent, onSend, onInvite, onClear)
  local headerLine = parent:CreateTexture(nil, 'ARTWORK')
  headerLine:SetPoint('TOPLEFT', 8, -32)
  headerLine:SetPoint('TOPRIGHT', -8, -32)
  headerLine:SetHeight(1)
  headerLine:SetColorTexture(0.45, 0.36, 0.20, 0.85)

  local clearBtn = ns.Button(parent, 'Clear', 48, 20)
  clearBtn:SetPoint('TOPRIGHT', -34, -7)
  clearBtn:SetScript('OnClick', onClear)

  local invBtn = ns.Button(parent, 'Invite', 50, 20)
  invBtn:SetPoint('RIGHT', clearBtn, 'LEFT', -4, 0)
  invBtn:SetScript('OnClick', onInvite)

  local msgBox = CreateFrame('ScrollingMessageFrame', nil, parent)
  msgBox:SetFont(STANDARD_TEXT_FONT, 12, 'OUTLINE')
  msgBox:SetJustifyH('LEFT')
  msgBox:SetFading(false)
  msgBox:SetMaxLines(200)
  msgBox:EnableMouseWheel(true)
  msgBox:SetScript('OnMouseWheel', function(self, delta)
    if delta > 0 then self:ScrollUp() else self:ScrollDown() end
  end)

  local inputBg = parent:CreateTexture(nil, 'BACKGROUND')
  inputBg:SetColorTexture(0.03, 0.035, 0.045, 0.95)

  local editBox = CreateFrame('EditBox', nil, parent)
  editBox:SetFont(STANDARD_TEXT_FONT, 12, 'OUTLINE')
  editBox:SetAutoFocus(false)
  editBox:SetTextColor(0.95, 0.93, 0.88)
  editBox:SetTextInsets(6, 6, 0, 0)
  if ns.ApplyBorder then
    ns.ApplyBorder(editBox, 0.34, 0.30, 0.22, 0.85)
  end

  inputBg:SetAllPoints(editBox)

  editBox:SetScript('OnEscapePressed', function(self)
    self:ClearFocus()
  end)

  editBox:SetScript('OnEnterPressed', function(self)
    local text = self:GetText()
    if text and text ~= '' and onSend(text) then
      self:SetText('')
    end
    self:ClearFocus()
  end)

  return msgBox, editBox, invBtn, clearBtn
end

-- ============================================================================
-- MODE 1: UNIFIED TABBED WHISPER WINDOW
-- ============================================================================
local function EnsureTabbedWindow()
  if tabbedFrame then return tabbedFrame end

  local f = CreateFrame('Frame', 'ArmoryPrototypeWhisperWindow', UIParent)
  table.insert(UISpecialFrames, 'ArmoryPrototypeWhisperWindow')
  f:SetSize(520, 320)
  f:SetPoint('CENTER', UIParent, 'CENTER', -180, -120)
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag('LeftButton')
  f:SetScript('OnDragStart', f.StartMoving)
  f:SetScript('OnDragStop', f.StopMovingOrSizing)

  ns.EnableWindowFocus(f)
  ns.Backdrop(f)
  if ns.ScaleManager then
    ns.ScaleManager:RegisterFrame('Whispers', f)
  end

  f.title = ns.Text(f, 14, {0.94, 0.78, 0.47})
  f.title:SetPoint('TOPLEFT', 12, -9)
  f.title:SetText('ARMORY WHISPERS')

  local closeBtn = ns.Button(f, 'X', 22, 20)
  closeBtn:SetPoint('TOPRIGHT', -8, -7)
  closeBtn:SetScript('OnClick', function() f:Hide() end)

  -- Left Sidebar for Contact Tabs
  local sidebarBg = f:CreateTexture(nil, 'BACKGROUND')
  sidebarBg:SetPoint('TOPLEFT', 8, -36)
  sidebarBg:SetPoint('BOTTOMLEFT', 8, 8)
  sidebarBg:SetWidth(138)
  sidebarBg:SetColorTexture(0.04, 0.045, 0.055, 0.90)

  local msgBox, editBox, invBtn, clearBtn = CreateChatWidgetSet(
    f,
    function(text)
      if not selectedKey then return false end
      return ns.WhisperManager:SendWhisper(selectedKey, text)
    end,
    function()
      local conv = ns.WhisperManager:GetConversation(selectedKey)
      if conv and not conv.isBNet and C_PartyInfo and C_PartyInfo.InviteUnit then
        C_PartyInfo.InviteUnit(conv.key)
      end
    end,
    function()
      if selectedKey then
        ns.WhisperManager:ClearHistory(selectedKey)
      end
    end
  )

  msgBox:SetPoint('TOPLEFT', 154, -40)
  msgBox:SetPoint('BOTTOMRIGHT', -12, 38)

  editBox:SetPoint('BOTTOMLEFT', 154, 10)
  editBox:SetPoint('BOTTOMRIGHT', -12, 10)
  editBox:SetHeight(24)

  f.msgBox = msgBox
  f.editBox = editBox
  f.invBtn = invBtn
  f.clearBtn = clearBtn

    if ns.LayoutManager then ns.LayoutManager:Register('WhispersTabbed',f) end
  f:Hide()
  tabbedFrame = f
  return f
end

local function RefreshTabbedWindow()
  local f = EnsureTabbedWindow()
  local convs = ns.WhisperManager:GetConversations()

  for _, btn in ipairs(tabButtons) do
    btn:Hide()
  end

  if #convs == 0 then
    selectedKey = nil
    f.title:SetText('ARMORY WHISPERS')
    f.msgBox:Clear()
    f.msgBox:AddMessage('|cff888888No active whispers. Incoming messages will appear here.|r')
    return
  end

  if not selectedKey or not ns.WhisperManager:GetConversation(selectedKey) then
    selectedKey = convs[1].key
  end

  for i, conv in ipairs(convs) do
    local btn = tabButtons[i]
    if not btn then
      btn = CreateFrame('Button', nil, f)
      btn:SetSize(130, 24)
      btn.bg = btn:CreateTexture(nil, 'BACKGROUND')
      btn.bg:SetAllPoints()
      btn.label = ns.Text(btn, 11)
      btn.label:SetPoint('LEFT', 6, 0)
      btn.label:SetWidth(102)
      btn.label:SetJustifyH('LEFT')

      btn.closeTab = CreateFrame('Button', nil, btn)
      btn.closeTab:SetSize(16, 16)
      btn.closeTab:SetPoint('RIGHT', -3, 0)
      btn.closeTab.txt = ns.Text(btn.closeTab, 10, {0.75, 0.75, 0.75})
      btn.closeTab.txt:SetPoint('CENTER', 0, 0)
      btn.closeTab.txt:SetText('x')

      tabButtons[i] = btn
    end

    btn:ClearAllPoints()
    btn:SetPoint('TOPLEFT', 12, -40 - ((i - 1) * 26))

    local isSel = (conv.key == selectedKey)
    if isSel then
      ns.WhisperManager:MarkRead(conv.key)
      btn.bg:SetColorTexture(0.24, 0.19, 0.10, 0.95)
    else
      btn.bg:SetColorTexture(0.09, 0.10, 0.12, 0.85)
    end

    local hex = GetClassColorHex(conv)
    local badge = (conv.unread and conv.unread > 0) and (' |cff1eff00(' .. conv.unread .. ')|r') or ''
    btn.label:SetText('|cff' .. hex .. conv.name .. '|r' .. badge)

    btn:SetScript('OnClick', function()
      selectedKey = conv.key
      ns.WhisperManager:MarkRead(conv.key)
      RefreshTabbedWindow()
    end)

    btn.closeTab:SetScript('OnClick', function()
      ns.WhisperManager:CloseConversation(conv.key)
    end)

    btn:Show()
  end

  local activeConv = ns.WhisperManager:GetConversation(selectedKey)
  if activeConv then
    f.title:SetText('WHISPER: ' .. tostring(activeConv.name))
    f.invBtn:SetShown(not activeConv.isBNet)
    PopulateScrollBox(f.msgBox, activeConv)
  end
end

-- ============================================================================
-- MODE 2: SEPARATE PER-CONTACT POP-UP WINDOWS
-- ============================================================================
local function GetOrCreatePopup(conv)
  if activePopups[conv.key] then
    return activePopups[conv.key]
  end

  local p = nil
  for _, candidate in ipairs(popupPool) do
    if not candidate._inUse then
      p = candidate
      break
    end
  end

  if not p then
    local idx = #popupPool + 1
    p = CreateFrame('Frame', 'ArmoryPrototypeWhisperPopup' .. idx, UIParent)
    table.insert(UISpecialFrames, 'ArmoryPrototypeWhisperPopup' .. idx)
    p:SetSize(360, 230)
    p:SetClampedToScreen(true)
    p:SetMovable(true)
    p:EnableMouse(true)
    p:RegisterForDrag('LeftButton')
    p:SetScript('OnDragStart', p.StartMoving)
    p:SetScript('OnDragStop', p.StopMovingOrSizing)

    ns.EnableWindowFocus(p)
    ns.Backdrop(p)
    if ns.ScaleManager then
      ns.ScaleManager:RegisterFrame('Whispers', p)
    end

    p.title = ns.Text(p, 13, {0.94, 0.78, 0.47})
    p.title:SetPoint('TOPLEFT', 10, -9)

    local closeBtn = ns.Button(p, 'X', 22, 20)
    closeBtn:SetPoint('TOPRIGHT', -8, -7)
    closeBtn:SetScript('OnClick', function()
      if p._convKey then
        ns.WhisperManager:CloseConversation(p._convKey)
      else
        p:Hide()
      end
    end)

    local msgBox, editBox, invBtn, clearBtn = CreateChatWidgetSet(
      p,
      function(text)
        return p._convKey and ns.WhisperManager:SendWhisper(p._convKey, text) or false
      end,
      function()
        local c = p._convKey and ns.WhisperManager:GetConversation(p._convKey)
        if c and not c.isBNet and C_PartyInfo and C_PartyInfo.InviteUnit then
          C_PartyInfo.InviteUnit(c.key)
        end
      end,
      function()
        if p._convKey then
          ns.WhisperManager:ClearHistory(p._convKey)
        end
      end
    )

    msgBox:SetPoint('TOPLEFT', 10, -38)
    msgBox:SetPoint('BOTTOMRIGHT', -10, 38)

    editBox:SetPoint('BOTTOMLEFT', 10, 10)
    editBox:SetPoint('BOTTOMRIGHT', -10, 10)
    editBox:SetHeight(24)

    p.msgBox = msgBox
    p.editBox = editBox
    p.invBtn = invBtn
    p.clearBtn = clearBtn

      if ns.LayoutManager then ns.LayoutManager:Register('WhisperPopup'..idx,p) end
    popupPool[idx] = p
  end

  local offset = (#popupPool - 1) * 24
  p:ClearAllPoints()
  p:SetPoint('CENTER', UIParent, 'CENTER', -220 + offset, -80 - offset)
  p._inUse = true
  p._convKey = conv.key
  activePopups[conv.key] = p
  return p
end

local function HideAllPopups()
  for key, p in pairs(activePopups) do
    p._inUse = false
    p._convKey = nil
    p:Hide()
    activePopups[key] = nil
  end
end

local function RefreshSinglePopup(conv)
  local p = GetOrCreatePopup(conv)
  local hex = GetClassColorHex(conv)
  p.title:SetText('|cff' .. hex .. tostring(conv.name) .. '|r')
  p.invBtn:SetShown(not conv.isBNet)
  ns.WhisperManager:MarkRead(conv.key)
  PopulateScrollBox(p.msgBox, conv)
  p:Show()
end

-- ============================================================================
-- PUBLIC WINDOW CONTROLLER
-- ============================================================================
function ui:OnMessage(conv, entry, shouldOpen)
  local mode = ns.WhisperManager:GetSettings().displayMode
  if mode == 'separate' then
    if tabbedFrame then tabbedFrame:Hide() end
    if shouldOpen or activePopups[conv.key] then
      RefreshSinglePopup(conv)
    end
  else
    HideAllPopups()
    local f = EnsureTabbedWindow()
    if shouldOpen then
      selectedKey = conv.key
      f:Show()
      ns.BringToFront(f)
    end
    if f:IsShown() then
      RefreshTabbedWindow()
    end
  end
end

function ui:OnConversationClosed(key)
  if activePopups[key] then
    local p = activePopups[key]
    p._inUse = false
    p._convKey = nil
    p:Hide()
    activePopups[key] = nil
  end
  if tabbedFrame and tabbedFrame:IsShown() then
    RefreshTabbedWindow()
  end
end

function ui:RefreshAll()
  local mode = ns.WhisperManager:GetSettings().displayMode
  if mode == 'separate' then
    if tabbedFrame then tabbedFrame:Hide() end
    HideAllPopups()
    for _, conv in ipairs(ns.WhisperManager:GetConversations()) do
      RefreshSinglePopup(conv)
    end
  else
    HideAllPopups()
    local f = EnsureTabbedWindow()
    f:Show()
    RefreshTabbedWindow()
  end
end

function ui:Toggle()
  local mode = ns.WhisperManager:GetSettings().displayMode
  if mode == 'separate' then
    local anyShown = false
    for _, p in pairs(activePopups) do
      if p:IsShown() then anyShown = true break end
    end
    if anyShown then
      HideAllPopups()
    else
      self:RefreshAll()
    end
  else
    local f = EnsureTabbedWindow()
    if f:IsShown() then
      f:Hide()
    else
      f:Show()
      RefreshTabbedWindow()
    end
  end
end

-- Public UI actions for the minimap conversation picker.
function ui:OpenCombined()
  HideAllPopups()
  local f = EnsureTabbedWindow()
  f:Show()
  RefreshTabbedWindow()
end
function ui:OpenConversation(key)
  if type(key) ~= 'string' or not ns.WhisperManager:GetConversation(key) then return end
  selectedKey = key
  ns.WhisperManager:MarkRead(key)
  self:OpenCombined()
end

SLASH_ARMORYWHISPERS1 = '/armorywhispers'
SlashCmdList.ARMORYWHISPERS = function()
  ui:Toggle()
end
