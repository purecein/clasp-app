local LrApplication = import "LrApplication"
local LrApplicationView = import "LrApplicationView"
local LrDevelopController = import "LrDevelopController"
local LrLogger = import "LrLogger"
local LrTasks = import "LrTasks"
local calculateBounds = require "CropBounds.lua"
local straightenedBounds = require "CropStraightenedBounds.lua"
local readbackDelay = 0.25
local pixelTolerance = 1
local boundsTolerance = 1e-6
-- [미확인] CropAngle is treated as signed degrees in the straighten slider range.
local maxStraightenAngle = 45
-- [미확인] The SDK lists orientation but does not define its string values.
local orientationSwapsAxes = {
    AB = false, BA = false, CD = false, DC = false,
    AD = true, BC = true, CB = true, DA = true,
}

local function isTargetPhoto(catalog, photoId)
    local target = catalog:getTargetPhoto()
    return target and target.localIdentifier == photoId
end

local function isActiveCrop(catalog, photoId)
    return LrApplicationView.getCurrentModuleName() == "develop"
        and isTargetPhoto(catalog, photoId)
        and LrDevelopController.getSelectedTool() == "crop"
end

local function isFiniteNumber(value)
    return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function formatSetting(value)
    return isFiniteNumber(value) and string.format("%.9g", value) or "unavailable"
end

local function cropBounds(settings)
    return { left = settings.CropLeft, top = settings.CropTop,
        right = settings.CropRight, bottom = settings.CropBottom }
end

local function logBounds(trace, stage, bounds, angle)
    trace(string.format(
        "%s: left=%s top=%s right=%s bottom=%s angle=%s",
        stage, formatSetting(bounds.left), formatSetting(bounds.top),
        formatSetting(bounds.right), formatSetting(bounds.bottom), formatSetting(angle)
    ))
end

local function logSettings(trace, stage, settings)
    settings = type(settings) == "table" and settings or {}
    logBounds(trace, stage, cropBounds(settings), settings.CropAngle)
end

local function readBack(trace, photo, stage)
    local ok, settings = LrTasks.pcall(function()
        return photo:getDevelopSettings()
    end)
    logSettings(trace, stage, ok and settings or nil)
    if not ok then
        trace(stage .. ": crop readback raised an SDK error")
    end
    return ok, settings
end

local function readCroppedDimensions(trace, photo, stage)
    local ok, dimensions = LrTasks.pcall(function()
        return photo:getRawMetadata("croppedDimensions")
    end)
    if not ok then
        trace(stage .. ": croppedDimensions read raised an SDK error")
        return nil
    end
    if type(dimensions) == "table" then
        local width, height = dimensions.width, dimensions.height
        if isFiniteNumber(width) and isFiniteNumber(height) and width > 0 and height > 0 then
            return width, height
        end
    end
    return nil
end

local function inferSwapFromCrop(trace, photo, width, height, reference, cos, sin)
    local directW, directH = straightenedBounds.measure(width, height, reference, cos, sin)
    if not directW then
        return nil
    end
    -- At 0°, equal spans (including an uncropped image) cannot distinguish the axes.
    if sin == 0 and reference.right - reference.left == reference.bottom - reference.top then
        return nil
    end
    local cropWidth, cropHeight = readCroppedDimensions(trace, photo, "Before write")
    if not cropWidth then
        return nil
    end
    local swappedW, swappedH = straightenedBounds.measure(height, width, reference, cos, sin)
    local direct = math.abs(cropWidth - math.abs(directW)) <= pixelTolerance
        and math.abs(cropHeight - math.abs(directH)) <= pixelTolerance
    local swapped = math.abs(cropWidth - math.abs(swappedH)) <= pixelTolerance
        and math.abs(cropHeight - math.abs(swappedW)) <= pixelTolerance
    trace(string.format("Crop geometry: croppedDimensions=%gx%g direct=%s swapped=%s",
        cropWidth, cropHeight, tostring(direct), tostring(swapped)))
    if direct ~= swapped then
        return swapped
    end
end

local function resolveCropAxes(trace, photo, width, height, reference, orientation, cos, sin)
    local rawOrientation = type(orientation) == "string" and string.format("%q", orientation)
        or tostring(orientation)
    local assumedSwap = orientationSwapsAxes[orientation]
    trace(string.format("orientation=%s; orientation axis mapping [미확인]=%s",
        rawOrientation, tostring(assumedSwap)))
    local swapAxes = inferSwapFromCrop(trace, photo, width, height, reference, cos, sin)
    local source = "croppedDimensions"
    if swapAxes == nil then
        swapAxes, source = assumedSwap, "orientation [미확인]"
    end
    if swapAxes == nil then
        swapAxes, source = false, "unchanged axes [미확인]"
    end
    trace(string.format("Crop axes: swap=%s source=%s", tostring(swapAxes), source))
    return swapAxes
end

local function verifyCropRatio(trace, photo, targetRatio, attempt)
    local width, height = readCroppedDimensions(trace, photo, "After delay")
    local expected = targetRatio > 1 and "5:4" or "4:5"
    if not width then
        trace(attempt .. "croppedDimensions=unavailable expected=" .. expected .. " 검증=미확인")
        return
    end
    -- Allow at most one pixel of rounding on each reported dimension.
    local matches = math.abs(width - targetRatio * height) <= pixelTolerance * (1 + targetRatio)
    trace(string.format("%scroppedDimensions=%gx%g expected=%s 검증=%s",
        attempt, width, height, expected, matches and "일치" or "불일치"))
    return matches
end

local function sameBounds(actual, expected, tolerance)
    for key, value in pairs(expected) do
        if not isFiniteNumber(actual[key]) or math.abs(actual[key] - value) > tolerance then
            return false
        end
    end
    return true
end

local function sameCrop(settings, snapshot, bounds, tolerance)
    return type(settings) == "table" and settings.CropAngle == snapshot.CropAngle
        and settings.orientation == snapshot.orientation and sameBounds(cropBounds(settings), bounds, tolerance)
end

local function writeBounds(catalog, photo, photoId, bounds, snapshot)
    local wrote = false
    local stopReason = "crop tool or target photo changed"
    catalog:withWriteAccessDo("ClaspLR Crop 4:5 [B]", function()
        if not isActiveCrop(catalog, photoId) then
            return
        end
        if snapshot and not sameCrop(photo:getDevelopSettings(), snapshot, cropBounds(snapshot), 0) then
            stopReason = "angle, orientation or crop changed before writing"
            return
        end
        -- L2-2 exception B: the four crop fields are not documented as writable.
        photo:applyDevelopSettings({
            CropLeft = bounds.left,
            CropTop = bounds.top,
            CropRight = bounds.right,
            CropBottom = bounds.bottom,
        }, "ClaspLR Crop 4:5 [B]")
        wrote = true
    end)
    return wrote, stopReason
end

local function applyAndRead(trace, catalog, photo, photoId, bounds, targetRatio, attempt, snapshot)
    local ok, wrote, stopReason = LrTasks.pcall(writeBounds, catalog, photo, photoId, bounds, snapshot)
    -- Read after the write gate has exited, including when a write raises an error.
    local readOk, after = readBack(trace, photo, attempt .. "After write")
    LrTasks.sleep(readbackDelay)
    -- The active target can change during sleep. Read the original photo only.
    local delayedOk, delayed = readBack(trace, photo, attempt .. string.format("After %g s delay", readbackDelay))
    local matches
    if ok and wrote then
        matches = verifyCropRatio(trace, photo, targetRatio, attempt)
    end
    if not ok then
        trace(attempt .. "Crop write raised an SDK error")
        error(wrote, 0)
    end
    if not readOk then
        error(after, 0)
    end
    if not delayedOk then
        error(delayed, 0)
    end
    if not wrote then
        trace(attempt .. "Crop write stopped: " .. stopReason)
    end
    return wrote, delayed, matches
end

local function crop(trace)
    local catalog = LrApplication.activeCatalog()
    local photo = catalog:getTargetPhoto()
    if not photo then
        trace("Crop skipped: no selected photo")
        return
    end
    local photoId = photo.localIdentifier
    if photo:getRawMetadata("isVideo") then
        trace("Crop skipped: target is a video")
        return
    end

    local settings = photo:getDevelopSettings()
    local angle = type(settings) == "table" and settings.CropAngle
    if not isFiniteNumber(angle) then
        trace("Crop skipped: straighten angle unavailable")
        return
    end
    if math.abs(angle) > maxStraightenAngle then
        trace(string.format("Crop skipped: straighten angle out of range (angle=%g)", angle))
        return
    end

    local dimensions = photo:getRawMetadata("dimensions") or {}
    local width, height = dimensions.width, dimensions.height
    if not isFiniteNumber(width) or not isFiniteNumber(height) or width <= 0 or height <= 0 then
        trace("Crop skipped: original dimensions unavailable or invalid")
        return
    end
    trace(string.format("Crop input: width=%g height=%g angle=%g", width, height, angle))

    if not isTargetPhoto(catalog, photoId) then
        trace("Crop skipped: target photo changed")
        return
    end
    local moduleName = LrApplicationView.getCurrentModuleName()
    if moduleName ~= "develop" then
        trace("Switching to Develop from " .. moduleName)
        LrApplicationView.switchToModule("develop")
        if LrApplicationView.getCurrentModuleName() ~= "develop" or not isTargetPhoto(catalog, photoId) then
            trace("Crop skipped: Develop or target photo unavailable after switching")
            return
        end
    end

    LrDevelopController.selectTool("crop")

    if not isActiveCrop(catalog, photoId) then
        trace("Crop skipped: crop tool or target photo unavailable after opening")
        return
    end
    local before = photo:getDevelopSettings()
    logSettings(trace, "Before write", before)
    if type(before) ~= "table" or before.CropAngle ~= angle then
        trace("Crop skipped: straighten angle changed or became unavailable before writing")
        return
    end

    -- Use the bounds read after opening the crop tool.
    local reference = cropBounds(before)
    local radians = math.rad(angle)
    local cos, sin = math.cos(radians), math.sin(radians)
    local swapAxes = resolveCropAxes(trace, photo, width, height, reference, before.orientation, cos, sin)
    if angle ~= 0 then
        if swapAxes then
            width, height = height, width
        end
        trace(string.format("Straighten model: opposite sensor vertices; angle=%g sensor=%gx%g",
            angle, width, height))
        local bounds, targetRatio = straightenedBounds.fit(width, height, reference, swapAxes, cos, sin)
        if not bounds then
            trace("Crop skipped: invalid reference geometry or fitted corners outside the sensor")
            return
        end
        logBounds(trace, "Straighten requested bounds", bounds, angle)
        local wrote, delayed, matches = applyAndRead(
            trace, catalog, photo, photoId, bounds, targetRatio, "Straighten: ", before)
        if wrote and not sameCrop(delayed, before, bounds, boundsTolerance) then
            trace("Straighten readback angle, orientation or bounds differ from the request")
            if matches then matches = nil end
        end
        local verdict = matches == nil and "미확인" or (matches and "일치" or "불일치")
        logSettings(trace, "Straighten final: 검증=" .. verdict, delayed)
        return
    end

    local bounds, targetRatio = calculateBounds(width, height, reference, swapAxes)
    if not bounds then
        trace("Crop skipped: reference bounds unavailable or invalid")
        return
    end
    if swapAxes then
        width, height = height, width
    end
    trace(string.format(
        "Reference normalized bounds: left=%.9f top=%.9f right=%.9f bottom=%.9f",
        reference.left, reference.top, reference.right, reference.bottom
    ))
    trace(string.format(
        "Reference pixel bounds: left=%.6f top=%.6f right=%.6f bottom=%.6f width=%.6f height=%.6f",
        reference.left * width, reference.top * height, reference.right * width, reference.bottom * height,
        (reference.right - reference.left) * width, (reference.bottom - reference.top) * height
    ))
    trace(string.format(
        "Calculated normalized bounds: left=%.9f top=%.9f right=%.9f bottom=%.9f",
        bounds.left, bounds.top, bounds.right, bounds.bottom
    ))

    applyAndRead(trace, catalog, photo, photoId, bounds, targetRatio, "")
end

return function()
    local logger = LrLogger("ClaspLR")
    logger:enable("logfile")
    local function trace(message)
        logger:trace("ClaspLR [B applyDevelopSettings]: " .. message)
    end
    trace("Crop 4:5 menu invoked")
    LrTasks.startAsyncTask(function()
        crop(trace)
    end, "ClaspLR Crop 4:5")
end
