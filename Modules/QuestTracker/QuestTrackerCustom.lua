local _, ns = ...

local engine = {}
ns.QuestTrackerCustom = engine

local DEFAULT_ORDER = {'quests', 'world'}
local GROUP_NAMES = {
    quests = 'TRACKED QUESTS',
    world = 'WORLD QUEST WATCHES',
}
local TEXT_COLORS = {
    gold = {0.96, 0.80, 0.45},
    white = {0.92, 0.90, 0.84},
    blue = {0.45, 0.72, 1},
}
local PRESETS = {
    blizzard = true,
    obsidian = true,
    minimal = true,
    compact = true,
    custom = true,
}

local function number(value, default, min, max)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then
        if default == nil then return nil end
        value = default
    end
    return math.max(min, math.min(max, value))
end

local function public(value)
    return type(issecretvalue) ~= 'function' or not issecretvalue(value)
end

local function settings()
    ArmoryPrototypeDB = ArmoryPrototypeDB or {}
    local tracker = ArmoryPrototypeDB.questTracker
    if type(tracker) ~= 'table' then
        tracker = {}
        ArmoryPrototypeDB.questTracker = tracker
    end
    if type(tracker.custom) ~= 'table' then tracker.custom = {} end

    local config = tracker.custom
    if not PRESETS[config.appearancePreset] then config.appearancePreset = 'obsidian' end
    config.width = math.floor(number(config.width, 320, 220, 520) + 0.5)
    config.height = math.floor(number(config.height, 360, 180, 900) + 0.5)
    config.scale = number(config.scale, 1, 0.5, 1.5)
    config.headerFontSize = math.floor(number(config.headerFontSize, 12, 9, 20) + 0.5)
    config.questFontSize = math.floor(number(config.questFontSize, 13, 9, 22) + 0.5)
    config.objectiveFontSize = math.floor(number(config.objectiveFontSize, 11, 8, 20) + 0.5)
    config.categorySpacing = math.floor(number(config.categorySpacing, 8, 0, 24) + 0.5)
    config.lineSpacing = math.floor(number(config.lineSpacing, 3, 0, 16) + 0.5)
    config.backgroundAlpha = number(config.backgroundAlpha, 0.88, 0, 1)
    if not TEXT_COLORS[config.textColor] then config.textColor = 'white' end
    if type(config.categories) ~= 'table' then config.categories = {} end
    for _, key in ipairs(DEFAULT_ORDER) do
        if type(config.categories[key]) ~= 'table' then config.categories[key] = {} end
        local category = config.categories[key]
        if category.enabled == nil then category.enabled = true end
        if category.collapsed == nil then category.collapsed = false end
        category.enabled = category.enabled == true
        category.collapsed = category.collapsed == true
    end

    local order, seen = {}, {}
    if type(config.categoryOrder) == 'table' then
        for _, key in ipairs(config.categoryOrder) do
            if GROUP_NAMES[key] and not seen[key] then
                order[#order + 1] = key
                seen[key] = true
            end
        end
    end
    for _, key in ipairs(DEFAULT_ORDER) do
        if not seen[key] then order[#order + 1] = key end
    end
    config.categoryOrder = order
    return config
end

local function inCombat()
    return type(InCombatLockdown) == 'function' and InCombatLockdown()
end

local function call(api, name, ...)
    if type(api) ~= 'table' or type(api[name]) ~= 'function' then
        return nil, 'Retail quest API is unavailable: ' .. name
    end
    local ok, first, second, third = pcall(api[name], ...)
    if not ok then return nil, tostring(first) end
    if not public(first) then return nil end
    return first, second, third
end

local function validQuestID(id)
    return public(id) and type(id) == 'number' and id > 0
end

local function collectGroup(group, questIDs)
    local result = {}
    for _, questID in ipairs(questIDs) do
        local title = call(C_QuestLog, 'GetTitleForQuestID', questID)
        if type(title) == 'string' and title ~= '' then
            local quest = {title = title, objectives = {}}
            local logIndex = call(C_QuestLog, 'GetLogIndexForQuestID', questID)
            if public(logIndex) and type(logIndex) == 'number' and logIndex > 0
                and type(GetNumQuestLeaderBoards) == 'function'
                and type(GetQuestLogLeaderBoard) == 'function' then
                local count = GetNumQuestLeaderBoards(logIndex)
                if public(count) and type(count) == 'number' then
                    for index = 1, math.min(count, 40) do
                        local text, _, finished = GetQuestLogLeaderBoard(index, logIndex, true)
                        if public(text) and type(text) == 'string' and text ~= '' then
                            quest.objectives[#quest.objectives + 1] = {
                                text = text,
                                finished = public(finished) and finished == true,
                            }
                        end
                    end
                end
            end
            result[#result + 1] = quest
        end
    end
    return result
end

function engine:Collect()
    local count, err = call(C_QuestLog, 'GetNumQuestWatches')
    if not public(count) or type(count) ~= 'number' then
        return nil, err or 'Quest watch count is unavailable.'
    end

    local worldIDs, worldSet = {}, {}
    local worldCount, worldError = call(C_QuestLog, 'GetNumWorldQuestWatches')
    if not public(worldCount) or type(worldCount) ~= 'number' then
        return nil, worldError or 'World quest watch count is unavailable.'
    end
    for index = 1, math.min(worldCount, 100) do
        local id = call(C_QuestLog, 'GetQuestIDForWorldQuestWatchIndex', index)
        if validQuestID(id) and not worldSet[id] then
            worldIDs[#worldIDs + 1] = id
            worldSet[id] = true
        end
    end

    local questIDs = {}
    for index = 1, math.min(count, 100) do
        local id = call(C_QuestLog, 'GetQuestIDForQuestWatchIndex', index)
        if validQuestID(id) and not worldSet[id] then
            questIDs[#questIDs + 1] = id
        end
    end

    return {
        quests = collectGroup('quests', questIDs),
        world = collectGroup('world', worldIDs),
    }
end

function engine:Initialize()
    if self.frame then return true end
    if type(CreateFrame) ~= 'function' or type(STANDARD_TEXT_FONT) ~= 'string' then
        return false, 'Required UI frame or standard font API is unavailable.'
    end
    if type(C_QuestLog) ~= 'table'
        or type(C_QuestLog.GetNumQuestWatches) ~= 'function'
        or type(C_QuestLog.GetQuestIDForQuestWatchIndex) ~= 'function'
        or type(C_QuestLog.GetTitleForQuestID) ~= 'function'
        or type(C_QuestLog.GetLogIndexForQuestID) ~= 'function' then
        return false, 'Required Retail quest tracking APIs are unavailable.'
    end

    local frame = CreateFrame('Frame', 'ArmoryPrototypeCustomQuestTracker', UIParent)
    frame:SetSize(settings().width, settings().height)
    frame:SetPoint('TOPRIGHT', UIParent, 'TOPRIGHT', -55, -220)
    frame:SetClampedToScreen(true)
    frame:Hide()

    local background = frame:CreateTexture(nil, 'BACKGROUND')
    background:SetAllPoints(frame)
    self.background = background

    self.border = {}
    for index = 1, 4 do
        self.border[index] = frame:CreateTexture(nil, 'BORDER')
    end

    self.title = frame:CreateFontString(nil, 'OVERLAY')
    self.title:SetPoint('TOPLEFT', frame, 'TOPLEFT', 10, -9)

    local scroll = CreateFrame('ScrollFrame', nil, frame)
    scroll:SetPoint('TOPLEFT', frame, 'TOPLEFT', 8, -32)
    scroll:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', -8, 8)
    scroll:EnableMouseWheel(true)
    scroll:SetScript('OnMouseWheel', function(self, delta)
        local maximum = self:GetVerticalScrollRange()
        self:SetVerticalScroll(math.max(0, math.min(maximum, self:GetVerticalScroll() - delta * 36)))
    end)

    local content = CreateFrame('Frame', nil, scroll)
    content:SetSize(settings().width - 16, 1)
    scroll:SetScrollChild(content)

    self.frame = frame
    self.scroll = scroll
    self.content = content
    self.headers = {}
    self.lines = {}

    if ns.LayoutManager then
        ns.LayoutManager.displayNames.QuestTracker = 'Quest Tracker'
        ns.LayoutManager:Register('QuestTracker', frame)
    end
    if ns.ScaleManager then ns.ScaleManager:RegisterFrame('QuestTracker', frame) end
    self:ApplyAppearance()
    return true
end

local function styleFor(config)
    if config.appearancePreset == 'compact' then
        return {header = 10, quest = 11, objective = 10, categorySpacing = 3, lineSpacing = 1,
            bg = {0.055, 0.065, 0.08}, border = {0.50, 0.40, 0.24}}
    elseif config.appearancePreset == 'minimal' then
        return {header = config.headerFontSize, quest = config.questFontSize,
            objective = config.objectiveFontSize, categorySpacing = config.categorySpacing,
            lineSpacing = config.lineSpacing, bg = {0.02, 0.02, 0.02}, border = {0.50, 0.50, 0.50}}
    elseif config.appearancePreset == 'blizzard' then
        return {header = 12, quest = 13, objective = 12, categorySpacing = 7, lineSpacing = 2,
            bg = {0.03, 0.03, 0.03}, border = {0.35, 0.35, 0.35}}
    elseif config.appearancePreset == 'obsidian' then
        return {header = 13, quest = 13, objective = 11, categorySpacing = 8, lineSpacing = 3,
            bg = {0.055, 0.065, 0.08}, border = {0.72, 0.55, 0.26}}
    end
    return {header = config.headerFontSize, quest = config.questFontSize,
        objective = config.objectiveFontSize, categorySpacing = config.categorySpacing,
        lineSpacing = config.lineSpacing, bg = {0.055, 0.065, 0.08},
        border = {0.72, 0.55, 0.26}}
end

function engine:ApplyAppearance()
    if not self.frame or inCombat() then
        self.pendingRefresh = self.frame ~= nil
        return false
    end

    local config = settings()
    local style = styleFor(config)
    self.frame:SetSize(config.width, config.height)
    self.content:SetWidth(config.width - 16)
    self.background:SetColorTexture(style.bg[1], style.bg[2], style.bg[3], config.backgroundAlpha)

    local r, g, b = style.border[1], style.border[2], style.border[3]
    local top, bottom, left, right = self.border[1], self.border[2], self.border[3], self.border[4]
    top:ClearAllPoints(); top:SetPoint('TOPLEFT'); top:SetPoint('TOPRIGHT'); top:SetHeight(1)
    bottom:ClearAllPoints(); bottom:SetPoint('BOTTOMLEFT'); bottom:SetPoint('BOTTOMRIGHT'); bottom:SetHeight(1)
    left:ClearAllPoints(); left:SetPoint('TOPLEFT'); left:SetPoint('BOTTOMLEFT'); left:SetWidth(1)
    right:ClearAllPoints(); right:SetPoint('TOPRIGHT'); right:SetPoint('BOTTOMRIGHT'); right:SetWidth(1)
    for _, edge in ipairs(self.border) do edge:SetColorTexture(r, g, b, 0.9) end

    local titleColor = TEXT_COLORS[config.textColor]
    self.title:SetFont(STANDARD_TEXT_FONT, style.header, 'OUTLINE')
    self.title:SetTextColor(titleColor[1], titleColor[2], titleColor[3])
    self.title:SetText('TRACKED OBJECTIVES')
    return true
end

local function ensureHeader(self, index, group)
    local button = self.headers[index]
    if not button then
        button = CreateFrame('Button', nil, self.content)
        button.text = button:CreateFontString(nil, 'OVERLAY')
        button.text:SetPoint('LEFT', button, 'LEFT', 2, 0)
        self.headers[index] = button
    end
    button.group = group
    button:SetScript('OnClick', function(_, mouseButton)
        local config = settings()
        local category = config.categories[group]
        category.collapsed = not category.collapsed
        self:Refresh()
    end)
    button.text:SetText(GROUP_NAMES[group])
    button:Show()
    return button
end

local function ensureLine(self, index)
    local line = self.lines[index]
    if not line then
        line = self.content:CreateFontString(nil, 'OVERLAY')
        line:SetJustifyH('LEFT')
        line:SetWordWrap(true)
        self.lines[index] = line
    end
    line:Show()
    return line
end

function engine:Refresh()
    if not self.frame then
        local ok, err = self:Initialize()
        if not ok then return false, err end
    end
    if inCombat() then
        self.pendingRefresh = true
        return true
    end

    local data, err = self:Collect()
    if not data then return false, err end
    self:ApplyAppearance()

    for _, header in ipairs(self.headers) do header:Hide() end
    for _, line in ipairs(self.lines) do line:Hide() end

    local config = settings()
    local style = styleFor(config)
    local textColor = TEXT_COLORS[config.textColor]
    local y, lineIndex, headerIndex = 0, 0, 0
    local width = config.width - 32

    local function addLine(text, fontSize, indent, color)
        lineIndex = lineIndex + 1
        local line = ensureLine(self, lineIndex)
        line:ClearAllPoints()
        line:SetPoint('TOPLEFT', self.content, 'TOPLEFT', indent, -y)
        line:SetWidth(width - indent)
        line:SetFont(STANDARD_TEXT_FONT, fontSize, 'OUTLINE')
        line:SetTextColor(color[1], color[2], color[3])
        line:SetText(text)
        local lineHeight = math.max(fontSize + 4, line:GetStringHeight())
        line:SetHeight(lineHeight)
        y = y + lineHeight + style.lineSpacing
    end

    for _, group in ipairs(config.categoryOrder) do
        local category = config.categories[group]
        if category.enabled then
            headerIndex = headerIndex + 1
            local header = ensureHeader(self, headerIndex, group)
            header:SetSize(width, style.header + 8)
            header:ClearAllPoints()
            header:SetPoint('TOPLEFT', self.content, 'TOPLEFT', 0, -y)
            header.text:SetFont(STANDARD_TEXT_FONT, style.header, 'OUTLINE')
            header.text:SetTextColor(0.86, 0.67, 0.32)
            header.text:SetText((category.collapsed and '+ ' or '- ') .. GROUP_NAMES[group])
            y = y + style.header + style.categorySpacing + 5

            if not category.collapsed then
                local quests = data[group]
                if #quests == 0 then
                    addLine('No tracked objectives', style.objective, 8, textColor)
                else
                    for _, quest in ipairs(quests) do
                        addLine(quest.title, style.quest, 8, textColor)
                        for _, objective in ipairs(quest.objectives) do
                            local color = objective.finished and {0.48, 0.78, 0.50} or textColor
                            addLine('  ' .. objective.text, style.objective, 16, color)
                        end
                    end
                end
            end
            y = y + style.categorySpacing
        end
    end

    self.content:SetHeight(math.max(1, y + 4))
    self.pendingRefresh = false
    return true
end

function engine:Show()
    local ok, err = self:Initialize()
    if not ok then return false, err end
    local refreshed, refreshError = self:Refresh()
    if not refreshed then return false, refreshError end
    self.frame:Show()
    return true
end

function engine:Hide()
    if self.frame then self.frame:Hide() end
end

function engine:IsReady()
    return self.frame ~= nil and self.scroll ~= nil and self.content ~= nil
        and self.title ~= nil and self.background ~= nil
end

function engine:GetSettings()
    return settings()
end

function engine:SetOption(key, value)
    local config = settings()
    local numeric = {
        width = {220, 520}, height = {180, 900}, headerFontSize = {9, 20},
        questFontSize = {9, 22}, objectiveFontSize = {8, 20},
        categorySpacing = {0, 24}, lineSpacing = {0, 16},
        backgroundAlpha = {0, 1},
    }
    if key == 'appearancePreset' then
        if not PRESETS[value] then return false, 'Unknown appearance preset.' end
        config.appearancePreset = value
    elseif key == 'textColor' then
        if not TEXT_COLORS[value] then return false, 'Unknown text color.' end
        config.textColor = value
    elseif numeric[key] then
        local range = numeric[key]
        local checked = number(value, nil, range[1], range[2])
        if checked == nil then return false, 'Invalid numeric setting.' end
        config[key] = key == 'backgroundAlpha' and checked or math.floor(checked + 0.5)
    elseif key == 'scale' then
        if not ns.ScaleManager or not ns.ScaleManager.SetModuleScale then
            return false, 'Armory Scale Manager is unavailable.'
        end
        return ns.ScaleManager:SetModuleScale('QuestTracker', value)
    elseif key == 'categoryVisible' or key == 'categoryCollapsed' then
        if type(value) ~= 'table' or not config.categories[value.group]
            or type(value.enabled) ~= 'boolean' then
            return false, 'Invalid category setting.'
        end
        local field = key == 'categoryVisible' and 'enabled' or 'collapsed'
        config.categories[value.group][field] = value.enabled
    elseif key == 'moveCategory' then
        if value ~= 'quests' and value ~= 'world' then return false, 'Unknown category.' end
        local index = 1
        for i, group in ipairs(config.categoryOrder) do
            if group == value then index = i; break end
        end
        local other = index == 1 and 2 or 1
        config.categoryOrder[index], config.categoryOrder[other] =
            config.categoryOrder[other], config.categoryOrder[index]
    else
        return false, 'Unknown custom tracker setting.'
    end

    if self.frame then
        self:ApplyAppearance()
        self:Refresh()
    end
    return true
end

function engine:ToggleCategory(group, option)
    local config = settings()
    if not config.categories[group] then return false end
    if option == 'visible' then
        return self:SetOption('categoryVisible', {
            group = group,
            enabled = not config.categories[group].enabled,
        })
    end
    return self:SetOption('categoryCollapsed', {
        group = group,
        enabled = not config.categories[group].collapsed,
    })
end
