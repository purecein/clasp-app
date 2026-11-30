local function isPositiveFinite(value)
    return type(value) == "number" and value > 0 and value < math.huge
end

local function isNormalized(value)
    return type(value) == "number" and value >= 0 and value <= 1
end

local fullImage = { left = 0, top = 0, right = 1, bottom = 1 }
local ratioTolerance = 1e-12

-- All bounds are fractions of the original image. A nil reference means no crop.
return function(width, height, reference)
    if not isPositiveFinite(width) or not isPositiveFinite(height) then
        return nil
    end

    if reference == nil then
        reference = fullImage
    elseif type(reference) ~= "table" then
        return nil
    end
    local left, top, right, bottom = reference.left, reference.top, reference.right, reference.bottom
    if not isNormalized(left) or not isNormalized(top)
        or not isNormalized(right) or not isNormalized(bottom)
        or left >= right or top >= bottom then
        return nil
    end

    local referenceWidth, referenceHeight = right - left, bottom - top
    local ratio = (referenceWidth * width) / (referenceHeight * height)
    if not isPositiveFinite(ratio) then
        return nil
    end
    -- Allow for rounding in the normalized spans of square and already fitted crops.
    local targetRatio = ratio > 1 + ratioTolerance and 5 / 4 or 4 / 5
    if ratio > targetRatio + ratioTolerance then
        local inset = referenceWidth * (1 - targetRatio / ratio) / 2
        left, right = left + inset, right - inset
    elseif ratio < targetRatio - ratioTolerance then
        local inset = referenceHeight * (1 - ratio / targetRatio) / 2
        top, bottom = top + inset, bottom - inset
    end
    if left >= right or top >= bottom then
        return nil
    end

    return { left = left, top = top, right = right, bottom = bottom }
end
