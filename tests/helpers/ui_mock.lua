return function()
local methods = {}
local widgets = {}
local function newWidget(parent, kind)
    local widget = setmetatable({scripts = {}, parent = parent, kind = kind, shown = true}, {
        __index = function(_, key)
            if methods[key] then return methods[key] end
            if key:match('^Set') or key:match('^Clear') or key:match('^Enable')
                or key:match('^Disable') or key:match('^Register') or key:match('^Update') then
                return function() end
            end
        end,
    })
    widgets[#widgets + 1] = widget
    return widget
end
function methods:CreateTexture() return newWidget(self, 'region') end
function methods:CreateFontString() return newWidget(self, 'region') end
function methods:SetColorTexture(...) self.color = {...} end
function methods:SetTextColor(...) self.textColor = {...} end
function methods:SetTexture(path) self.texture = path end
function methods:SetText(text) self.text = text end
function methods:SetScript(event, handler) self.scripts[event] = handler end
function methods:HookScript(event, callback)
    self.hooks = self.hooks or {}
    self.hooks[event] = self.hooks[event] or {}
    table.insert(self.hooks[event], callback)
end
local function fire(widget, event, ...)
    if widget.scripts[event] then widget.scripts[event](widget, ...) end
    for _, callback in ipairs(widget.hooks and widget.hooks[event] or {}) do
        callback(widget, ...)
    end
end
function methods:SetSize(width, height)
    self.width, self.height = width, height
    fire(self, 'OnSizeChanged', width, height)
end
function methods:SetWidth(width) self.width = width end
function methods:SetHeight(height) self.height = height end
function methods:SetPoint(point, relative, relativePoint, x, y)
    if type(relative) == 'number' then
        x, y, relative, relativePoint = relative, relativePoint, self.parent, point
    end
    self.points = self.points or {}
    self.points[point] = {point, relative or self.parent, relativePoint or point, x or 0, y or 0}
end
function methods:ClearAllPoints() self.points = {} end
function methods:GetNumPoints()
    local count = 0
    for _ in pairs(self.points or {}) do count = count + 1 end
    return count
end
function methods:GetPoint(index)
    local count = 0
    for _, point in pairs(self.points or {}) do
        count = count + 1
        if count == (index or 1) then return unpack(point) end
    end
end
function methods:GetWidth()
    if self.points and self.points.TOPLEFT and self.points.BOTTOMRIGHT then
        return self.parent:GetWidth() + self.points.BOTTOMRIGHT[4] - self.points.TOPLEFT[4]
    end
    return self.width or 100
end
function methods:GetHeight()
    if self.points and self.points.TOPLEFT and self.points.BOTTOMRIGHT then
        return self.parent:GetHeight() + self.points.TOPLEFT[5] - self.points.BOTTOMRIGHT[5]
    end
    if self.points and self.points.TOPLEFT and self.points.BOTTOMLEFT then
        return self.parent:GetHeight() + self.points.TOPLEFT[5] - self.points.BOTTOMLEFT[5]
    end
    return self.height or (self.kind == 'region' and 14 or 100)
end
function methods:GetTop() return 0 end
function methods:GetLeft() return 0 end
function methods:GetBottom()
    local point = self.points and self.points.TOPLEFT
    return (point and point[5] or 0) - self:GetHeight()
end
function methods:GetRight()
    local point = self.points and self.points.TOPLEFT
    return (point and point[4] or 0) + self:GetWidth()
end
function methods:GetParent() return self.parent end
function methods:SetParent(parent) self.parent = parent end
function methods:GetChildren()
    local result = {}
    for _, widget in ipairs(widgets) do
        if widget.parent == self and widget.kind ~= 'region' then result[#result + 1] = widget end
    end
    return unpack(result)
end
function methods:GetRegions()
    local result = {}
    for _, widget in ipairs(widgets) do
        if widget.parent == self and widget.kind == 'region' then result[#result + 1] = widget end
    end
    return unpack(result)
end
function methods:GetScale() return self.scale or 1 end
function methods:SetScale(scale) self.scale = scale end
function methods:StartSizing(corner) self.sizing = corner end
function methods:StopMovingOrSizing() self.sizing = nil end
function methods:SetMinMaxValues(minimum, maximum) self.minimum, self.maximum = minimum, maximum end
function methods:GetMinMaxValues() return self.minimum or 0, self.maximum or 0 end
function methods:SetValue(value) self.value = value; fire(self, 'OnValueChanged', value) end
function methods:SetScrollChild(child) self.scrollChild = child end
function methods:GetScrollChild() return self.scrollChild end
function methods:SetVerticalScroll(value) self.verticalScroll = value end
function methods:GetVerticalScroll() return self.verticalScroll or 0 end
function methods:SetHorizontalScroll(value) self.horizontalScroll = value end
function methods:GetHorizontalScroll() return self.horizontalScroll or 0 end
function methods:GetFrameLevel() return 1 end
function methods:IsShown() return self.shown == true and (not self.parent or self.parent:IsShown()) end
function methods:Hide() self.shown = false; fire(self, 'OnHide') end
function methods:Show() self.shown = true; fire(self, 'OnShow') end
function methods:SetShown(shown) self.shown = shown end
function CreateFrame(kind, _, parent, template)
    local widget = newWidget(parent, kind)
    if template == 'UIPanelScrollFrameTemplate' then widget.ScrollBar = newWidget(widget) end
    return widget
end
function hooksecurefunc(widget, method, callback)
    local original = widget[method]
    widget[method] = function(...)
        original(...)
        callback(...)
    end
end
function wipe(t) for key in pairs(t) do t[key] = nil end end

StaticPopupDialogs, SlashCmdList, UISpecialFrames = {}, {}, {}
UIParent = newWidget()
UIParent:SetSize(1920, 1080)
STANDARD_TEXT_FONT = 'font'
UnitFactionGroup = function() return 'Alliance' end
UnitRace = function() return 'Human', 'Human' end
UnitClass = function() return 'Warrior', 'WARRIOR' end
C_AddOns = {IsAddOnLoaded = function(name)
    return name == 'TestTheme' or name == 'TestThemeLate'
end}

function methods:GetScript(event) return self.scripts[event] end
function methods:EnableMouseWheel(enabled) self.mouseWheelEnabled = enabled == true end
function methods:IsMouseWheelEnabled() return self.mouseWheelEnabled == true end
function methods:GetObjectType() return self.kind or 'Frame' end
function methods:GetName() return self.name end
function methods:GetText() return self.text or '' end
function methods:GetStringHeight()
    return (1 + select(2, (self.text or ''):gsub('\n', '\n'))) * 14
end
function methods:Enable() self.enabled = true end
function methods:Disable() self.enabled = false end
function methods:IsEnabled() return self.enabled ~= false end
function methods:Click()
    if self:IsEnabled() and self:IsShown() then fire(self, 'OnClick') end
end
function methods:GetCenter() return self:GetWidth() / 2, self:GetHeight() / 2 end
function methods:GetSize() return self:GetWidth(), self:GetHeight() end
function methods:GetEffectiveScale()
    return self:GetScale() * (self.parent and self.parent:GetEffectiveScale() or 1)
end
GetTime = function() return 0 end
GetMouseFoci = function() return {} end
return {methods = methods, widgets = widgets, newWidget = newWidget, fire = fire}
end
