-- Run from the repository root: lua plugins/lightroom/tests/CropBoundsTest.lua
local calculateBounds = dofile("plugins/lightroom/ClaspLR.lrplugin/CropBounds.lua")
local tolerance = 1e-9

local function assertNear(actual, expected)
    assert(math.abs(actual - expected) <= tolerance, string.format("expected %g, got %g", expected, actual))
end

local function checkBounds(width, height, expectedRatio)
    local bounds = assert(calculateBounds(width, height))
    local cropWidth = bounds.right - bounds.left
    local cropHeight = bounds.bottom - bounds.top
    assert(0 <= bounds.left and bounds.left < bounds.right and bounds.right <= 1)
    assert(0 <= bounds.top and bounds.top < bounds.bottom and bounds.bottom <= 1)
    assertNear((bounds.left + bounds.right) / 2, 0.5)
    assertNear((bounds.top + bounds.bottom) / 2, 0.5)
    assertNear((width * cropWidth) / (height * cropHeight), expectedRatio)
    assertNear(math.max(cropWidth, cropHeight), 1)
end

local cases = {
    { "landscape trims width", 6000, 4000, 5 / 4 },
    { "portrait trims height", 4000, 6000, 4 / 5 },
    { "square uses portrait ratio", 4000, 4000, 4 / 5 },
    { "landscape trims height", 4400, 4000, 5 / 4 },
    { "portrait trims width", 4000, 4400, 4 / 5 },
    { "exact ratio uses full image", 5000, 4000, 5 / 4 },
}
for _, case in ipairs(cases) do
    checkBounds(case[2], case[3], case[4])
    print("PASS: " .. case[1])
end

assert(calculateBounds(nil, 4000) == nil)
assert(calculateBounds("4000", 4000) == nil)
assert(calculateBounds(4000, 0) == nil)
assert(calculateBounds(-1, 4000) == nil)
assert(calculateBounds(math.huge, 4000) == nil)
assert(calculateBounds(4000, 0 / 0) == nil)
assert(calculateBounds(1e100, 1) == nil)
print("PASS: invalid dimensions")
