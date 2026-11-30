-- Run from the repository root: lua plugins/lightroom/tests/CropBoundsTest.lua
local calculateBounds = dofile("plugins/lightroom/ClaspLR.lrplugin/CropBounds.lua")
local tolerance = 1e-9

local function assertNear(actual, expected)
    assert(math.abs(actual - expected) <= tolerance, string.format("expected %g, got %g", expected, actual))
end

local fullImage = { left = 0, top = 0, right = 1, bottom = 1 }

local function checkBounds(width, height, expectedRatio, reference, swapAxes)
    local bounds, displayRatio = calculateBounds(width, height, reference, swapAxes)
    assert(bounds)
    assertNear(displayRatio, expectedRatio)
    if swapAxes then
        width, height, expectedRatio = height, width, 1 / expectedRatio
    end
    reference = reference or fullImage
    local cropWidth = bounds.right - bounds.left
    local cropHeight = bounds.bottom - bounds.top
    assert(reference.left <= bounds.left and bounds.left < bounds.right and bounds.right <= reference.right)
    assert(reference.top <= bounds.top and bounds.top < bounds.bottom and bounds.bottom <= reference.bottom)
    assertNear((bounds.left + bounds.right) / 2, (reference.left + reference.right) / 2)
    assertNear((bounds.top + bounds.bottom) / 2, (reference.top + reference.bottom) / 2)
    assertNear((width * cropWidth) / (height * cropHeight), expectedRatio)
    assertNear(math.max(cropWidth / (reference.right - reference.left),
        cropHeight / (reference.bottom - reference.top)), 1)
    return bounds
end

local cases = {
    { "landscape trims width", 6000, 4000, 5 / 4 },
    { "portrait trims height", 4000, 6000, 4 / 5 },
    { "square uses portrait ratio", 4000, 4000, 4 / 5 },
    { "landscape trims height", 4400, 4000, 5 / 4 },
    { "portrait trims width", 4000, 4400, 4 / 5 },
    { "exact ratio uses full image", 5000, 4000, 5 / 4 },
    { "explicit uncropped bounds", 6000, 4000, 5 / 4, fullImage },
    { "landscape crop in a landscape image", 6000, 4000, 5 / 4,
        { left = 0.125, top = 0.25, right = 0.875, bottom = 0.75 } },
    { "portrait crop in a portrait image", 4000, 6000, 4 / 5,
        { left = 0.125, top = 0.125, right = 0.75, bottom = 0.875 } },
    { "landscape crop touches image edges in a portrait image", 4000, 6000, 5 / 4,
        { left = 0, top = 0.75, right = 0.75, bottom = 1 } },
    { "portrait crop touches image edges in a landscape image", 6000, 4000, 4 / 5,
        { left = 0.75, top = 0, right = 1, bottom = 0.875 } },
    { "pixel-square crop in a landscape image uses portrait ratio", 6000, 4000, 4 / 5,
        { left = 0.25, top = 0.125, right = 0.75, bottom = 0.875 } },
}
for _, case in ipairs(cases) do
    local width, height, ratio, reference = case[2], case[3], case[4], case[5]
    local bounds = checkBounds(width, height, ratio, reference)
    local repeated = assert(calculateBounds(width, height, bounds))
    for edge, value in pairs(bounds) do assert(repeated[edge] == value) end
    print("PASS: " .. case[1])
end

local rotated = checkBounds(6336, 9504, 4 / 5, fullImage, true)
assertNear(rotated.left, 1 / 12)
assertNear(rotated.right, 11 / 12)
assert(rotated.top == 0 and rotated.bottom == 1)
print("PASS: rotated 6336x9504 portrait trims original left and right")

local rotatedCrops = {
    { "rotated portrait border crop", 4 / 5, { left = 0, top = 0.25, right = 0.75, bottom = 0.875 } },
    { "rotated landscape border crop", 5 / 4, { left = 0.75, top = 0, right = 1, bottom = 0.875 } },
    { "rotated square crop uses display portrait ratio", 4 / 5,
        { left = 0.25, top = 0.125, right = 0.75, bottom = 0.875 } },
}
for _, case in ipairs(rotatedCrops) do
    local bounds = checkBounds(6336, 9504, case[2], case[3], true)
    local repeated = assert(calculateBounds(6336, 9504, bounds, true))
    for edge, value in pairs(bounds) do assert(repeated[edge] == value) end
    print("PASS: " .. case[1])
end

local function checkExactRatio(width, height, ratio, reference)
    local bounds = checkBounds(width, height, ratio, reference)
    for edge, value in pairs(reference) do assert(bounds[edge] == value) end
end

checkExactRatio(4000, 6000, 4 / 5, { left = 0.15, top = 0.25, right = 0.75, bottom = 0.75 })
checkExactRatio(6000, 4000, 5 / 4, { left = 0.25, top = 0.15, right = 0.75, bottom = 0.75 })
print("PASS: existing exact 4:5 and 5:4 crops preserve every edge")

assert(calculateBounds(nil, 4000) == nil)
assert(calculateBounds("4000", 4000) == nil)
assert(calculateBounds(4000, 0) == nil)
assert(calculateBounds(-1, 4000) == nil)
assert(calculateBounds(math.huge, 4000) == nil)
assert(calculateBounds(4000, 0 / 0) == nil)
assert(calculateBounds(1e100, 1) == nil)
print("PASS: invalid dimensions")

for _, reference in ipairs({
    false,
    { left = 0, top = 0, right = 1 },
    { left = 0 / 0, top = 0, right = 1, bottom = 1 },
    { left = -0.1, top = 0, right = 1, bottom = 1 },
    { left = 0, top = 0, right = 1, bottom = 1.1 },
    { left = 0.5, top = 0, right = 0.5, bottom = 1 },
    { left = 0, top = 0.75, right = 1, bottom = 0.25 },
}) do
    assert(calculateBounds(6000, 4000, reference) == nil)
end
print("PASS: invalid reference bounds")
