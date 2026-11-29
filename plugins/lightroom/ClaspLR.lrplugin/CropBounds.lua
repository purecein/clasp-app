local function isPositiveFinite(value)
    return type(value) == "number" and value > 0 and value < math.huge
end

-- Coordinates are fractions of the input image, measured from its top left.
return function(width, height)
    if not isPositiveFinite(width) or not isPositiveFinite(height) then
        return nil
    end

    local imageRatio = width / height
    local targetRatio = width > height and 5 / 4 or 4 / 5
    local cropWidth = math.min(1, targetRatio / imageRatio)
    local cropHeight = math.min(1, imageRatio / targetRatio)
    local left = (1 - cropWidth) / 2
    local top = (1 - cropHeight) / 2
    if left == 0.5 or top == 0.5 then
        return nil
    end

    return {
        left = left,
        top = top,
        right = 1 - left,
        bottom = 1 - top,
    }
end
