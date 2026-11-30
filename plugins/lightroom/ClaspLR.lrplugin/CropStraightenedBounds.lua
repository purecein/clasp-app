-- [미확인] The crop frame is in a canvas rotated around the image center.
-- Work in the stored axes. Undo the signed rotation to check the source footprint.
return function(bounds, width, height, swapAxes, angle)
    if swapAxes then
        width, height = height, width
    end
    local midX = bounds.left + (bounds.right - bounds.left) / 2
    local midY = bounds.top + (bounds.bottom - bounds.top) / 2
    local x, y = (midX - 0.5) * width, (midY - 0.5) * height
    local halfWidth = (bounds.right - bounds.left) * width / 2
    local halfHeight = (bounds.bottom - bounds.top) * height / 2
    local radians = math.rad(angle)
    local cos, sin = math.cos(radians), math.sin(radians)
    local roomX = width / 2 - math.abs(cos * x + sin * y)
    local roomY = height / 2 - math.abs(-sin * x + cos * y)
    if roomX <= 0 or roomY <= 0 then
        return nil
    end
    local extentX = math.abs(cos) * halfWidth + math.abs(sin) * halfHeight
    local extentY = math.abs(sin) * halfWidth + math.abs(cos) * halfHeight
    local scale = math.min(roomX / extentX, roomY / extentY)
    if scale >= 1 then
        return bounds
    end
    local insetX = (bounds.right - bounds.left) * (1 - scale) / 2
    local insetY = (bounds.bottom - bounds.top) * (1 - scale) / 2
    local left, right = bounds.left + insetX, bounds.right - insetX
    local top, bottom = bounds.top + insetY, bounds.bottom - insetY
    if left < right and top < bottom then
        return { left = left, top = top, right = right, bottom = bottom }
    end
end
