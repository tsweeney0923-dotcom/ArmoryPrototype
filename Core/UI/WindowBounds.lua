-- Shared screen-aware window bounds and combat-safe clamping.
local _, ns = ...

ns.WindowBounds = ns.WindowBounds or {}
local Bounds = ns.WindowBounds

local function secret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value) == true
end

function Bounds:GetScreenSize()
    local width = type(GetScreenWidth) == 'function' and GetScreenWidth() or nil
    local height = type(GetScreenHeight) == 'function' and GetScreenHeight() or nil
    if secret(width) or secret(height) or type(width) ~= 'number' or type(height) ~= 'number' then
        return nil, nil
    end
    return width, height
end

function Bounds:Clamp(frame)
    if not frame or type(frame.GetWidth) ~= 'function' or type(frame.GetHeight) ~= 'function' then
        return false
    end
    local width, height = self:GetScreenSize()
    if not width or not height then return false end
    local left, top = frame:GetLeft(), frame:GetTop()
    if secret(left) or secret(top) or type(left) ~= 'number' or type(top) ~= 'number' then
        return false
    end
    local frameWidth, frameHeight = frame:GetWidth(), frame:GetHeight()
    if secret(frameWidth) or secret(frameHeight)
        or type(frameWidth) ~= 'number' or type(frameHeight) ~= 'number' then
        return false
    end
    local x = math.max(0, math.min(left, width - frameWidth))
    local y = math.max(0, math.min(top - frameHeight, height - frameHeight))
    if frame.ClearAllPoints and frame.SetPoint then
        frame:ClearAllPoints()
        frame:SetPoint('TOPLEFT', UIParent, 'TOPLEFT', x, -y)
        return true
    end
    return false
end
