-- Read-only presentation adapter for existing Obsidian Triage decisions.
local _, ns = ...

ns.TriageExplanation = ns.TriageExplanation or {}
local Explanation = ns.TriageExplanation

local function secret(value)
    return type(issecretvalue) == 'function' and issecretvalue(value) == true
end

local function shiftHeld()
    return type(IsShiftKeyDown) == 'function' and IsShiftKeyDown() == true
end

local function moneyText(value)
    if type(value) ~= 'number' or secret(value) or value < 0 then return nil end
    if type(GetMoneyString) == 'function' then return GetMoneyString(value) end
    return ('%dg %ds %dc'):format(
        math.floor(value / 10000),
        math.floor((value % 10000) / 100),
        value % 100)
end

local function recommendationText(state)
    if state == 'PROTECTED' then return 'Protected / Keep' end
    if state == 'KEEP' then return 'Keep' end
    if state == 'AUCTION' then return 'Auction candidate' end
    if state == 'VENDOR' then return 'Vendor candidate' end
    if state == 'REVIEW' or state == nil then return 'Unknown / Not evaluated' end
    return tostring(state)
end

local EXCLUDED_REASON_CODES = {
    ['vendor-value'] = true,
    ['auction-value'] = true,
    ['account-count'] = true,
    ['disabled'] = true,
}

function Explanation:GetPreferences()
    local triage = ns.Triage
    if triage and triage.GetPreferences then return triage:GetPreferences() end
    return {}
end

function Explanation:GetExplanation(item)
    local triage = ns.Triage
    if not item or not triage or not triage.Evaluate then
        return {
            recommendation = 'Unknown / Not evaluated',
            protected = false,
            manual = nil,
            reasons = {},
            vendorPrice = nil,
            auction = nil,
            expanded = shiftHeld(),
        }
    end
    local preferences = self:GetPreferences()
    if preferences.enabled == false then
        return {
            recommendation = 'Unknown / Not evaluated',
            protected = triage.IsProtected and triage:IsProtected(item) or false,
            manual = triage.GetManual and triage:GetManual(item) or nil,
            reasons = {{text = 'Obsidian Triage is disabled in Armory Settings'}},
            vendorPrice = nil,
            auction = nil,
            expanded = false,
            disabled = true,
        }
    end

    local evaluation = triage:Evaluate(item)
    local expanded = preferences.tooltipVerbosity == 'expanded'
        or (preferences.tooltipDetailedShift ~= false and shiftHeld())
    local reasons = {}
    for _, reason in ipairs(evaluation.reasons or {}) do
        local code = reason.code
        if not EXCLUDED_REASON_CODES[code]
            and code ~= 'personal-note'
            and type(reason.text) == 'string'
            and reason.text ~= '' then
            reasons[#reasons + 1] = reason.text
        end
    end
    if evaluation.note and type(evaluation.note) == 'string' then
        reasons[#reasons + 1] = 'Personal note: ' .. evaluation.note
    end
    if evaluation.reservation then
        reasons[#reasons + 1] = 'Crafting reservation: ' .. tostring(evaluation.reservation)
    end
    if evaluation.professionUses and #evaluation.professionUses > 0 then
        local use = evaluation.professionUses[1]
        reasons[#reasons + 1] = ('Profession use: %s%s'):format(
            use.profession or 'Known profession',
            use.recipeName and (' (' .. use.recipeName .. ')') or '')
    end
    if evaluation.collection and evaluation.collection.status ~= 'UNKNOWN' then
        reasons[#reasons + 1] = ('Collection: %s %s'):format(
            evaluation.collection.status,
            evaluation.collection.kind or '')
    end
    if evaluation.disenchant then
        reasons[#reasons + 1] = 'Possible disenchant: Verified by Retail item metadata'
    end
    if evaluation.auction and type(evaluation.auction.price) == 'number'
        and not secret(evaluation.auction.price) then
        reasons[#reasons + 1] = ('Known Auctionator estimate: %s'):format(
            moneyText(evaluation.auction.price) or 'available')
    end

    local vendorPrice
    if preferences.tooltipVendorValue ~= false then
        vendorPrice = evaluation.vendorPrice
        if vendorPrice == nil and triage.GetVendorPrice then
            vendorPrice = triage:GetVendorPrice(item)
        end
        if type(vendorPrice) ~= 'number' or secret(vendorPrice) or vendorPrice < 0 then
            vendorPrice = nil
        end
    end
    return {
        recommendation = recommendationText(evaluation.state),
        protected = evaluation.protected == true,
        manual = evaluation.manual,
        bindStatus = type(item.bindStatus) == 'string' and item.bindStatus or nil,
        counts = evaluation.counts,
        offline = item.offline == true,
        reasons = reasons,
        vendorPrice = vendorPrice,
        vendorRequested = preferences.tooltipVendorValue ~= false,
        auction = evaluation.auction,
        expanded = expanded,
        disabled = false,
    }
end

function Explanation:Append(tooltip, item)
    if not tooltip or not tooltip.AddLine then return false end
    local preferences = self:GetPreferences()
    if preferences.enabled == false then return false end
    local info = self:GetExplanation(item)
    tooltip:AddLine(' ')
    tooltip:AddLine('OBSIDIAN TRIAGE', 1, .67, .32)
    tooltip:AddLine('Recommendation: ' .. info.recommendation, .78, .77, .70)
    tooltip:AddLine('Protection: ' .. (info.protected and 'Protected' or 'Not protected'),
        .78, .77, .70)
    if info.expanded then
        tooltip:AddLine('Decision source: ' .. (info.manual and ('Manual - ' .. info.manual) or 'Automatic'),
            .78, .77, .70)
        if info.bindStatus then
            tooltip:AddLine('Binding: ' .. info.bindStatus, .78, .77, .70)
        end
        if info.counts and type(info.counts.total) == 'number' and info.counts.total > 0 then
            tooltip:AddLine(('Account copies: %d (%d live, %d cached)'):format(
                info.counts.total,
                info.counts.live or 0,
                info.counts.cached or 0), .78, .77, .70)
        end
    end
    if info.offline then
        tooltip:AddLine('Cached item - may be outdated', 1, .7, .3)
    end

    local limit = info.expanded and 8 or 3
    local shown = 0
    for _, reason in ipairs(info.reasons) do
        tooltip:AddLine(reason, .78, .77, .70)
        shown = shown + 1
        if shown >= limit then break end
    end

    if info.vendorRequested then
        if info.vendorPrice ~= nil then
            local count = type(item) == 'table' and item.count or 1
            if type(count) ~= 'number' or secret(count) or count < 1 then count = 1 end
            local text = moneyText(info.vendorPrice * count)
            tooltip:AddLine(text and ('Known vendor value: ' .. text .. ' (stack)')
                or 'Known vendor value: Unknown', .78, .77, .70)
        else
            tooltip:AddLine('Known vendor value: Unknown', .78, .77, .70)
        end
    end
    return true
end
