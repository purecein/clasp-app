local LrApplication = import "LrApplication"
local LrApplicationView = import "LrApplicationView"
local LrDevelopController = import "LrDevelopController"
local LrLogger = import "LrLogger"
local LrTasks = import "LrTasks"
local calculateBounds = require "CropBounds.lua"
local fitRotatedImage = require "CropStraightenedBounds.lua"
local readbackDelay = 0.25
local pixelTolerance = 1
local maxStraightenAttempts = 3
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

local function inferSwapFromCrop(trace, photo, width, height, reference, straightened)
    if not isFiniteNumber(reference.left) or not isFiniteNumber(reference.right)
        or not isFiniteNumber(reference.top) or not isFiniteNumber(reference.bottom) then
        return nil
    end
    local xSpan = reference.right - reference.left
    local ySpan = reference.bottom - reference.top
    -- Equal spans (including an uncropped image) predict identical display dimensions.
    if xSpan == ySpan and not straightened then
        return nil
    end
    local cropWidth, cropHeight = readCroppedDimensions(trace, photo, "Before write")
    if not cropWidth then
        return nil
    end
    local direct = math.abs(cropWidth - width * xSpan) <= pixelTolerance
        and math.abs(cropHeight - height * ySpan) <= pixelTolerance
    local swapped = math.abs(cropWidth - width * ySpan) <= pixelTolerance
        and math.abs(cropHeight - height * xSpan) <= pixelTolerance
    trace(string.format("Crop geometry: croppedDimensions=%gx%g direct=%s swapped=%s",
        cropWidth, cropHeight, tostring(direct), tostring(swapped)))
    if direct ~= swapped then
        return swapped, cropWidth, cropHeight
    end
    return nil, cropWidth, cropHeight
end

local function resolveCropAxes(trace, photo, width, height, reference, orientation, straightened)
    local rawOrientation = type(orientation) == "string" and string.format("%q", orientation)
        or tostring(orientation)
    local assumedSwap = orientationSwapsAxes[orientation]
    trace(string.format("orientation=%s; orientation axis mapping [미확인]=%s",
        rawOrientation, tostring(assumedSwap)))
    local measuredSwap, cropWidth, cropHeight = inferSwapFromCrop(trace, photo, width, height, reference, straightened)
    local swapAxes, source = measuredSwap, "croppedDimensions"
    if swapAxes == nil then
        swapAxes, source = assumedSwap, "orientation [미확인]"
    end
    if swapAxes == nil then
        swapAxes, source = false, "unchanged axes [미확인]"
    end
    trace(string.format("Crop axes: swap=%s source=%s", tostring(swapAxes), source))
    return swapAxes, cropWidth, cropHeight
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
    return matches, width, height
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
    local matches, width, height
    if ok and wrote then
        matches, width, height = verifyCropRatio(trace, photo, targetRatio, attempt)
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
    return wrote, delayed, matches, width, height
end

local function fitUsingMeasurement(reference, swapAxes, targetRatio, measured, cropWidth, cropHeight)
    local xSpan = measured.right - measured.left
    local ySpan = measured.bottom - measured.top
    if swapAxes then
        xSpan, ySpan = ySpan, xSpan
    end
    return calculateBounds(cropWidth / xSpan, cropHeight / ySpan, reference, swapAxes, targetRatio)
end

local function applyStraightened(trace, catalog, photo, before, dimensions, swapAxes, bounds, targetRatio)
    local photoId = photo.localIdentifier
    local reference = cropBounds(before)
    local angle = before.CropAngle
    local snapshot = before
    local finalSettings, finalMatch, previousBounds
    for iteration = 1, maxStraightenAttempts do
        local attempt = string.format("Straighten attempt %d/%d: ", iteration, maxStraightenAttempts)
        bounds = fitRotatedImage(bounds, dimensions.width, dimensions.height, swapAxes, angle)
        if not bounds then
            trace(attempt .. "Crop stopped: no centered bounds inside the rotated image model")
            break
        end
        if previousBounds and sameBounds(bounds, previousBounds, boundsTolerance) then
            trace(attempt .. "Crop correction stopped: modeled bounds are unchanged")
            break
        end
        logBounds(trace, attempt .. "Requested bounds", bounds, angle)
        local wrote, delayed, matches, cropWidth, cropHeight =
            applyAndRead(trace, catalog, photo, photoId, bounds, targetRatio, attempt, snapshot)
        finalSettings = delayed
        if not wrote then
            break
        end
        finalMatch = matches
        if not sameCrop(delayed, snapshot, bounds, boundsTolerance) then
            trace(attempt .. "Crop correction stopped: readback angle, orientation or bounds differ from the request")
            -- A ratio match on an altered frame cannot confirm the requested crop.
            if matches then finalMatch = nil end
            break
        end
        if matches ~= false or iteration == maxStraightenAttempts then
            break
        end
        if not isActiveCrop(catalog, photoId) then
            trace(attempt .. "Crop correction stopped: crop tool or target photo changed")
            break
        end
        local measured = cropBounds(delayed)
        snapshot, previousBounds = delayed, bounds
        bounds = fitUsingMeasurement(reference, swapAxes, targetRatio, measured, cropWidth, cropHeight)
        if not bounds then
            trace(attempt .. "Crop correction stopped: unusable measured geometry")
            break
        end
    end
    local verdict = finalMatch == nil and "미확인" or (finalMatch and "일치" or "불일치")
    logSettings(trace, "Straighten final: 검증=" .. verdict, finalSettings or before)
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
    local swapAxes, cropWidth, cropHeight = resolveCropAxes(
        trace, photo, width, height, reference, before.orientation, angle ~= 0)
    local bounds, targetRatio = calculateBounds(width, height, reference, swapAxes)
    if not bounds then
        trace("Crop skipped: reference bounds unavailable or invalid")
        return
    end
    if angle ~= 0 then
        trace(string.format("Straighten model [미확인]: angle=%g; inverse rotation and proportional crop spans; "
            .. "maxAttempts=%d pixelTolerance=%g boundsTolerance=%g",
            angle, maxStraightenAttempts, pixelTolerance, boundsTolerance))
        if cropWidth then
            local fitted, target = fitUsingMeasurement(reference, swapAxes, nil, reference, cropWidth, cropHeight)
            if fitted then
                bounds, targetRatio = fitted, target
            end
        else
            trace("Straighten model: before-write croppedDimensions unavailable; using original dimensions")
        end
        applyStraightened(trace, catalog, photo, before, dimensions, swapAxes, bounds, targetRatio)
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
