local calculateBounds = require "CropBounds.lua"
local normalizedTolerance = 1e-12

local function isNormalized(value)
    return type(value) == "number" and value >= 0 and value <= 1
end

-- The saved points are opposite vertices in the unrotated sensor axes.
local function measure(width, height, bounds, cos, sin)
    if not isNormalized(bounds.left) or not isNormalized(bounds.top)
        or not isNormalized(bounds.right) or not isNormalized(bounds.bottom) then
        return nil
    end
    local dx = (bounds.right - bounds.left) * width
    local dy = (bounds.bottom - bounds.top) * height
    return dx * cos + dy * sin, -dx * sin + dy * cos
end

local function fit(width, height, reference, swapAxes, cos, sin)
    local w, h = measure(width, height, reference, cos, sin)
    if not w then
        return nil
    end

    -- Fit a unit rectangle measured in the crop's own pixel axes.
    local displayWidth, displayHeight = math.abs(w), math.abs(h)
    if swapAxes then
        displayWidth, displayHeight = displayHeight, displayWidth
    end
    local fitted, targetRatio = calculateBounds(displayWidth, displayHeight, nil, swapAxes)
    if not fitted then
        return nil
    end
    local newW = w * (fitted.right - fitted.left)
    local newH = h * (fitted.bottom - fitted.top)

    local midX = (reference.left + reference.right) / 2
    local midY = (reference.top + reference.bottom) / 2
    -- Check all four corners, including the two Lightroom does not store.
    local extentX = (math.abs(newW * cos) + math.abs(newH * sin)) / width / 2
    local extentY = (math.abs(newW * sin) + math.abs(newH * cos)) / height / 2
    if midX - extentX < -normalizedTolerance or midX + extentX > 1 + normalizedTolerance
        or midY - extentY < -normalizedTolerance or midY + extentY > 1 + normalizedTolerance then
        return nil
    end

    if newW == w and newH == h then
        return reference, targetRatio
    end
    local halfDX = (newW * cos - newH * sin) / width / 2
    local halfDY = (newW * sin + newH * cos) / height / 2
    return {
        left = math.max(0, math.min(1, midX - halfDX)),
        top = math.max(0, math.min(1, midY - halfDY)),
        right = math.max(0, math.min(1, midX + halfDX)),
        bottom = math.max(0, math.min(1, midY + halfDY)),
    }, targetRatio
end

return { measure = measure, fit = fit }
