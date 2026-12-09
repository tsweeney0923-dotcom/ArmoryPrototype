-- ============================================================================
-- ARMORY PROTOTYPE: EQUIPMENT TOOLTIP SCANNERS
-- Enchantments, gems, sockets and upgrade tracks.
-- Preserves existing public functions and return values.
-- ============================================================================
local addonName, ns = ...

local function IsSecret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value)
end

local function SafeText(value)
    if IsSecret(value) or type(value) ~= 'string' then return nil end
    return value
end

local function GetTooltipLines(slot)
    if type(C_TooltipInfo) ~= 'table' or
       type(C_TooltipInfo.GetInventoryItem) ~= 'function' then
        return nil
    end
    if IsSecret(slot) then return nil end
    local data = C_TooltipInfo.GetInventoryItem('player', slot)
    if not data or IsSecret(data) then return nil end
    local lines = data.lines
    if IsSecret(lines) or type(lines) ~= 'table' then return nil end
    return lines
end

local function GetLineType(name)
    if type(Enum) ~= 'table' or
       type(Enum.TooltipDataLineType) ~= 'table' then
        return nil
    end
    local value = Enum.TooltipDataLineType[name]
    if IsSecret(value) or type(value) ~= 'number' then return nil end
    return value
end

function ns.GetSlotEnchant(slot)
    local enchantType = GetLineType('ItemEnchantmentPermanent')
    local lines = GetTooltipLines(slot)
    if not enchantType or not lines then return nil end
    for _, line in ipairs(lines) do
        if not IsSecret(line) and not IsSecret(line.type) and
           line.type == enchantType then
            local text = SafeText(line.leftText)
            if text then
                return (text:gsub('^Enchanted:%s*', ''))
            end
        end
    end
    return nil
end

function ns.CanSlotBeEnchanted(slot, link)
    if IsSecret(slot) or IsSecret(link) then return false end
    if not link or not ns.enchantableSlots or
       not ns.enchantableSlots[slot] then return false end
    if slot == 17 then
        if type(C_Item) ~= 'table' or
           type(C_Item.GetItemInfoInstant) ~= 'function' or
           type(Enum) ~= 'table' or type(Enum.ItemClass) ~= 'table' then
            return false
        end
        local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(link)
        if IsSecret(classID) then return false end
        return classID == Enum.ItemClass.Weapon
    end
    return true
end

-- When socket data cannot be confirmed, avoid reporting a false empty socket.
-- Returns formatted text (or nil) and the number of confirmed empty sockets.
function ns.GetSlotGems(slot, link)
    if not link or IsSecret(link) then return nil, 0 end
    local socketType = GetLineType('GemSocket')
    local lines = GetTooltipLines(slot)
    if not socketType or not lines then return nil, 0 end

    local parts, socketIndex, emptyCount = {}, 0, 0
    for _, line in ipairs(lines) do
        if not IsSecret(line) and not IsSecret(line.type) and
           line.type == socketType then
            socketIndex = socketIndex + 1
            local gemName, gemID, icon
            if type(C_Item) == 'table' then
                if type(C_Item.GetItemGem) == 'function' then
                    gemName = C_Item.GetItemGem(link, socketIndex)
                end
                if type(C_Item.GetItemGemID) == 'function' then
                    gemID = C_Item.GetItemGemID(link, socketIndex)
                end
                if not IsSecret(gemID) and type(gemID) == 'number' and
                   type(C_Item.GetItemIconByID) == 'function' then
                    icon = C_Item.GetItemIconByID(gemID)
                end
            end
            if IsSecret(gemName) then gemName = nil end
            if IsSecret(gemID) then gemID = nil end
            if IsSecret(icon) then icon = nil end

            if type(gemName) == 'string' or type(gemID) == 'number' then
                local iconTag = type(icon) == 'number' and
                    ('|T' .. icon .. ':12:12:0:0|t ') or ''
                parts[#parts + 1] = iconTag .. '|cff66ccff' ..
                    (type(gemName) == 'string' and gemName or 'Gemmed') .. '|r'
            elseif type(C_Item) == 'table' and
                   type(C_Item.GetItemGem) == 'function' and
                   type(C_Item.GetItemGemID) == 'function' then
                -- Count only when the tooltip explicitly labels an empty socket.
                -- Otherwise nil gem APIs may mean item data is unavailable.
                local text = SafeText(line.leftText)
                local explicitlyEmpty = false
                if text then
                    for _, label in pairs({
                        prismatic = _G.EMPTY_SOCKET_PRISMATIC, red = _G.EMPTY_SOCKET_RED,
                        blue = _G.EMPTY_SOCKET_BLUE, yellow = _G.EMPTY_SOCKET_YELLOW,
                        meta = _G.EMPTY_SOCKET_META, cogwheel = _G.EMPTY_SOCKET_COGWHEEL
                    }) do
                        if type(label) == 'string' and text:find(label, 1, true) then
                            explicitlyEmpty = true
                            break
                        end
                    end
                end
                if explicitlyEmpty then
                    emptyCount = emptyCount + 1
                    parts[#parts + 1] = '|cffff4040Empty Socket|r'
                else
                    parts[#parts + 1] = '|cffaaaaaaSocket (gem unconfirmed)|r'
                end
            else
                parts[#parts + 1] = '|cffaaaaaaSocket data unavailable|r'
            end
        end
    end
    return (#parts > 0 and table.concat(parts, '  ') or nil), emptyCount
end

function ns.GetSlotUpgradeTrack(slot)
    local upgradeType = GetLineType('ItemUpgradeLevel')
    local lines = GetTooltipLines(slot)
    if not upgradeType or not lines then return nil end
    for _, line in ipairs(lines) do
        if not IsSecret(line) and not IsSecret(line.type) and
           line.type == upgradeType then
            local text = SafeText(line.leftText)
            if text then
                local track = text:gsub('^.-:%s*', '')
                                  :gsub('%s*%d+/%d+$', '')
                if track ~= '' then return track end
            end
        end
    end
    return nil
end

-- Existing refresh performance counters.
ns.lastRefreshMs = ns.lastRefreshMs or 0
ns.maxRefreshMs = ns.maxRefreshMs or 0
ns.refreshCount = ns.refreshCount or 0
