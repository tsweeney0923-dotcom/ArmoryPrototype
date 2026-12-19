-- Pure category block packing geometry.
local _, ns = ...

ns.CategoryPacking = ns.CategoryPacking or {}
local Packing = ns.CategoryPacking

function Packing:Pack(blocks, viewportWidth, horizontalSpacing, verticalSpacing)
    local placed, totalHeight = {}, 0
    horizontalSpacing = type(horizontalSpacing) == 'number' and horizontalSpacing or 0
    verticalSpacing = type(verticalSpacing) == 'number' and verticalSpacing or 0
    viewportWidth = type(viewportWidth) == 'number' and viewportWidth or 0
    for index, block in ipairs(blocks or {}) do
        local bestX, bestY = 0, math.huge
        local candidates = {0}
        for _, other in ipairs(placed) do
            candidates[#candidates + 1] = other.x + other.width + horizontalSpacing
        end
        for _, x in ipairs(candidates) do
            if (block.width <= viewportWidth and x <= viewportWidth)
                or x + block.width <= viewportWidth then
                local y = 0
                for _, other in ipairs(placed) do
                    if x < other.x + other.width + horizontalSpacing
                        and x + block.width + horizontalSpacing > other.x then
                        y = math.max(y, other.y + other.height + verticalSpacing)
                    end
                end
                if y < bestY or (y == bestY and x < bestX) then
                    bestX, bestY = x, y
                end
            end
        end
        if bestY == math.huge then
            if block.width > viewportWidth then
                bestX = 0
                bestY = 0
                for _, other in ipairs(placed) do
                    bestY = math.max(bestY, other.y + other.height + verticalSpacing)
                end
            else
                bestX, bestY = 0, math.huge
                for _, x in ipairs(candidates) do
                    local y = 0
                    for _, other in ipairs(placed) do
                        if x < other.x + other.width + horizontalSpacing
                            and x + block.width + horizontalSpacing > other.x then
                            y = math.max(y, other.y + other.height + verticalSpacing)
                        end
                    end
                    if y < bestY or (y == bestY and x < bestX) then
                        bestX, bestY = x, y
                    end
                end
            end
        end
        local position = {x = bestX, y = bestY, width = block.width, height = block.height}
        placed[index] = position
        totalHeight = math.max(totalHeight, bestY + block.height)
    end
    return placed, totalHeight
end
