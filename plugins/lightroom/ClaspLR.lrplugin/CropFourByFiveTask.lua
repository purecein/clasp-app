local LrApplication = import "LrApplication"
local LrApplicationView = import "LrApplicationView"
local LrDevelopController = import "LrDevelopController"
local LrLogger = import "LrLogger"
local LrTasks = import "LrTasks"
local calculateBounds = require "CropBounds.lua"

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
        "%s write: left=%s top=%s right=%s bottom=%s angle=%s",
        stage, formatSetting(settings.CropLeft), formatSetting(settings.CropTop),
        formatSetting(settings.CropRight), formatSetting(settings.CropBottom), formatSetting(settings.CropAngle)
    ))
end

local function writeBounds(method, catalog, photo, photoId, bounds)
    if method == "A setValue" then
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
    local bounds = calculateBounds(dimensions.width, dimensions.height)
    if not bounds then
        trace("Crop skipped: original dimensions unavailable or invalid")
        return
    end
    trace(string.format(
        "Crop input: width=%g height=%g angle=%g",
        dimensions.width, dimensions.height, angle
    ))
    trace(string.format(
        "Calculated normalized bounds: left=%.9f top=%.9f right=%.9f bottom=%.9f",
        bounds.left, bounds.top, bounds.right, bounds.bottom
    ))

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
    logSettings(trace, "Before", before)
    if not before or before.CropAngle ~= 0 then
        trace("Crop skipped: straighten angle changed or became unavailable before writing")
        return
    end

    local ok, wrote = LrTasks.pcall(writeBounds, method, catalog, photo, photoId, bounds)
    -- Read after the write gate has exited, including when a write raises an error.
    local readOk, after = LrTasks.pcall(function()
        return photo:getDevelopSettings()
    end)
    logSettings(trace, "After", readOk and after or nil)
    if not ok then
        trace("Crop write raised an SDK error")
        error(wrote, 0)
    end
    if not readOk then
        trace("Crop readback raised an SDK error")
        error(after, 0)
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
