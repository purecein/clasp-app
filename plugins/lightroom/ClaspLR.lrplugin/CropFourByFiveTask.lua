local LrApplication = import "LrApplication"
local LrApplicationView = import "LrApplicationView"
local LrDevelopController = import "LrDevelopController"
local LrLogger = import "LrLogger"
local LrTasks = import "LrTasks"
local calculateBounds = require "CropBounds.lua"
local readbackDelay = 0.25
local pixelTolerance = 1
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

local function logSettings(trace, stage, settings)
    settings = settings or {}
    trace(string.format(
        "%s: left=%s top=%s right=%s bottom=%s angle=%s",
        stage, formatSetting(settings.CropLeft), formatSetting(settings.CropTop),
        formatSetting(settings.CropRight), formatSetting(settings.CropBottom), formatSetting(settings.CropAngle)
    ))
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

local function inferSwapFromCrop(trace, photo, width, height, reference)
    if not isFiniteNumber(reference.left) or not isFiniteNumber(reference.right)
        or not isFiniteNumber(reference.top) or not isFiniteNumber(reference.bottom) then
        return nil
    end
    local xSpan = reference.right - reference.left
    local ySpan = reference.bottom - reference.top
    -- Equal spans (including an uncropped image) predict identical display dimensions.
    if xSpan == ySpan then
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
        return swapped
    end
end

local function resolveCropAxes(trace, photo, width, height, reference, orientation)
    local rawOrientation = type(orientation) == "string" and string.format("%q", orientation)
        or tostring(orientation)
    local assumedSwap = orientationSwapsAxes[orientation]
    trace(string.format("orientation=%s; orientation axis mapping [미확인]=%s",
        rawOrientation, tostring(assumedSwap)))
    local measuredSwap = inferSwapFromCrop(trace, photo, width, height, reference)
    local swapAxes, source = measuredSwap, "croppedDimensions"
    if swapAxes == nil then
        swapAxes, source = assumedSwap, "orientation [미확인]"
    end
    if swapAxes == nil then
        swapAxes, source = false, "unchanged axes [미확인]"
    end
    trace(string.format("Crop axes: swap=%s source=%s", tostring(swapAxes), source))
    return swapAxes
end

local function verifyCropRatio(trace, photo, targetRatio)
    local width, height = readCroppedDimensions(trace, photo, "After delay")
    local expected = targetRatio > 1 and "5:4" or "4:5"
    if not width then
        trace("croppedDimensions=unavailable expected=" .. expected .. " 검증=미확인")
        return
    end
    -- Allow at most one pixel of rounding on each reported dimension.
    local matches = math.abs(width - targetRatio * height) <= pixelTolerance * (1 + targetRatio)
    trace(string.format("croppedDimensions=%gx%g expected=%s 검증=%s",
        width, height, expected, matches and "일치" or "불일치"))
end

local function writeBounds(trace, method, catalog, photo, photoId, bounds)
    if method ~= "B applyDevelopSettings" then
        if method == "C 초기화 후 A" then
            if not isActiveCrop(catalog, photoId) then
                return false
            end
            trace("Resetting crop angle and frame before writing bounds")
            LrDevelopController.resetCrop()
        end
        for _, edge in ipairs({ "Left", "Top", "Right", "Bottom" }) do
            if not isActiveCrop(catalog, photoId) then
                return false
            end
            -- L2-2 exception A: these four names are not documented setValue parameters.
            LrDevelopController.setValue("Crop" .. edge, bounds[edge:lower()])
        end
        return true
    end

    local wrote = false
    catalog:withWriteAccessDo("ClaspLR Crop 4:5 [B]", function()
        if not isActiveCrop(catalog, photoId) then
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
    return wrote
end

local function crop(trace, method)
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
    local angle = settings and settings.CropAngle
    if not isFiniteNumber(angle) then
        trace("Crop skipped: straighten angle unavailable")
        return
    end
    if angle ~= 0 then
        trace(string.format("Crop skipped: photo is straightened (angle=%g)", angle))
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
    if not before or before.CropAngle ~= 0 then
        trace("Crop skipped: straighten angle changed or became unavailable before writing")
        return
    end

    -- Use the pre-write snapshot for all methods, including before C resets the crop.
    local reference = {
        left = before.CropLeft,
        top = before.CropTop,
        right = before.CropRight,
        bottom = before.CropBottom,
    }
    local swapAxes = resolveCropAxes(trace, photo, width, height, reference, before.orientation)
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

    local ok, wrote = LrTasks.pcall(writeBounds, trace, method, catalog, photo, photoId, bounds)
    -- Read after the write gate has exited, including when a write raises an error.
    local readOk, after = readBack(trace, photo, "After write")
    LrTasks.sleep(readbackDelay)
    -- The active target can change during sleep. Read the original photo only.
    local delayedOk, delayed = readBack(trace, photo, string.format("After %g s delay", readbackDelay))
    if ok and wrote then
        verifyCropRatio(trace, photo, targetRatio)
    end
    if not ok then
        trace("Crop write raised an SDK error")
        error(wrote, 0)
    end
    if not readOk then
        error(after, 0)
    end
    if not delayedOk then
        error(delayed, 0)
    end
    if not wrote then
        trace("Crop write stopped: crop tool or target photo changed")
    end
end

return function(method)
    local logger = LrLogger("ClaspLR")
    logger:enable("logfile")
    local function trace(message)
        logger:trace("ClaspLR [" .. method .. "]: " .. message)
    end
    trace("Crop 4:5 menu invoked")
    LrTasks.startAsyncTask(function()
        crop(trace, method)
    end, "ClaspLR Crop 4:5")
end
