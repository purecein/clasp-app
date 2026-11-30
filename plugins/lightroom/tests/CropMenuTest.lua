-- Run from the repository root with Lua 5.1 or LuaJIT.
local root = "plugins/lightroom/ClaspLR.lrplugin/"
local manifest = dofile(root .. "Info.lua")
assert(manifest.LrLibraryMenuItems == nil)
local menus = manifest.LrExportMenuItems
assert(#menus == 4)
assert(menus[1].title == "크롭 4:5")
assert(menus[2].title == "크롭 4:5 [A setValue]" and menus[2].file ~= menus[1].file)
assert(menus[3].title == "크롭 4:5 [B applyDevelopSettings]" and menus[3].file == menus[1].file)
assert(menus[4].title == "크롭 4:5 [C 초기화 후 A]" and menus[4].file ~= menus[1].file
    and menus[4].file ~= menus[2].file)
assert(manifest.LrSdkVersion == 16 and manifest.LrSdkMinimumVersion == 6)
assert(manifest.LrPluginName == "ClaspLR")
assert(manifest.LrToolkitIdentifier == "net.ceinfactory.app.Clasp.lightroom")
print("PASS: menu registration and default B dispatch")

local fields = { "CropLeft", "CropTop", "CropRight", "CropBottom" }
local methods = { "B applyDevelopSettings", "A setValue", "B applyDevelopSettings", "C 초기화 후 A" }
local writeCases = {
    { "default B from Library on cropped landscape", menu = 1, switches = 1, gate = 1, writes = 1 },
    { "explicit A already in Develop", menu = 2, module = "develop", writes = 4 },
    { "B from Library", menu = 3, switches = 1, gate = 1, writes = 1 },
    { "B already in Develop", menu = 3, module = "develop", gate = 1, writes = 1 },
    { "default B from Develop on uncropped landscape", module = "develop", uncropped = true, gate = 1, writes = 1 },
    { "default B from Develop on cropped portrait", module = "develop", portrait = true, gate = 1, writes = 1 },
    { "default B preserves fitted portrait edges", module = "develop", portrait = true, fitted = true, gate = 1, writes = 1 },
    { "B on uncropped portrait", menu = 3, module = "develop", portrait = true, uncropped = true, gate = 1, writes = 1 },
    { "C on uncropped portrait", menu = 4, module = "develop", portrait = true, uncropped = true, resets = 1, writes = 4 },
    { "A exposes deferred portrait bounds after sleep", menu = 2, module = "develop", portrait = true,
        writes = 4, deferred = true, changeOnSleep = true },
    { "B passes portrait bounds together", menu = 3, module = "develop", portrait = true, gate = 1, writes = 1 },
    { "C resets before writing portrait bounds", menu = 4, module = "develop", portrait = true, resets = 1, writes = 4 },
    { "C resets before writing landscape bounds", menu = 4, module = "develop", resets = 1, writes = 4 },
    { "A uses crop after opening tool", menu = 2, changedBounds = true, writes = 4 },
    { "default B uses crop after opening tool", changedBounds = true, gate = 1, writes = 1 },
    { "C uses crop after opening tool and before reset", menu = 4, changedBounds = true, resets = 1, writes = 4 },
    { "C stops if the tool closes after reset", menu = 4, module = "develop", resets = 1,
        closeAfterReset = true, log = "Crop write stopped" },
    { "C reads after reset error", menu = 4, module = "develop", resets = 1, failReset = true, error = "mock reset error" },
    { "A stops on SDK error and reads partial write", menu = 2, writes = 2, failA = true, error = "mock setValue error" },
    { "A stops on tool change and reads partial write", menu = 2, writes = 1, closeAfterEdge = true, log = "Crop write stopped" },
    { "B reads after rejected gate", menu = 3, gate = 1, writes = 1, rejectGate = true, error = "mock rejected gate" },
    { "B reads after busy gate", menu = 3, gate = 1, busyGate = true, error = "mock busy gate" },
    { "B skips if target changes in gate", menu = 3, gate = 1, changeInGate = true, log = "Crop write stopped" },
    { "A readback error remains visible", menu = 2, writes = 4, failRead = true, error = "mock readback error" },
    { "A delayed readback error remains visible", menu = 2, writes = 4, failDelayed = true, error = "mock delayed readback error" },
    { "A preserves write error across readback failures", menu = 2, writes = 2, failA = true, failRead = true,
        failDelayed = true, error = "mock setValue error" },
    { "default B applies assumed BC axes to full rotated portrait", uncropped = true, portrait = true,
        width = 6336, height = 9504, orientation = "BC", axes = "orientation [미확인]",
        rotated = true, verification = "croppedDimensions=6336x7920 expected=4:5 검증=일치", gate = 1, writes = 1 },
    { "C applies assumed DA axes to full rotated portrait", menu = 4, uncropped = true, portrait = true,
        width = 6336, height = 9504, orientation = "DA", axes = "orientation [미확인]",
        rotated = true, verification = "croppedDimensions=6336x7920 expected=4:5 검증=일치", resets = 1, writes = 4 },
    { "B recognizes swapped geometry with unknown orientation", portrait = true, orientation = "other",
        customReference = { 0.1, 0.25, 0.8, 0.75 }, reportedBefore = { width = 2000, height = 4200 },
        customExpected = { 29 / 120, 0.25, 79 / 120, 0.75 }, axes = "croppedDimensions", rotated = true,
        verification = "croppedDimensions=2000x2500 expected=4:5 검증=일치", gate = 1, writes = 1 },
    { "A uses direct geometry when it conflicts with orientation mapping", menu = 2, orientation = "BC",
        customReference = { 0.1, 0.25, 0.8, 0.75 }, reportedBefore = { width = 4200, height = 2000 },
        customExpected = { 29 / 120, 0.25, 79 / 120, 0.75 }, axes = "croppedDimensions",
        reportedAfter = { width = 2501, height = 2000 },
        verification = "croppedDimensions=2501x2000 expected=5:4 검증=일치", writes = 4 },
    { "B falls back to assumed axes when both geometric predictions fit", portrait = true, orientation = "AD",
        customReference = { 0, 0, 1, 0.9999 }, reportedBefore = { width = 4000, height = 6000 },
        customExpected = { 1 / 12 + 1 / 24000, 0, 11 / 12 - 1 / 24000, 0.9999 },
        axes = "orientation [미확인]", rotated = true, gate = 1, writes = 1 },
    { "B verifies display ratio even when edges were accepted", uncropped = true, portrait = true,
        orientation = "AB", axes = "orientation [미확인]", reportedAfter = { width = 5000, height = 4000 },
        verification = "croppedDimensions=5000x4000 expected=4:5 검증=불일치", gate = 1, writes = 1 },
    { "B reports unavailable verification when cropped dimensions raise", uncropped = true, orientation = "other",
        axes = "unchanged axes [미확인]", metadataError = true,
        verification = "croppedDimensions=unavailable expected=5:4 검증=미확인", gate = 1, writes = 1 },
}
local skipCases = {
    { "no selection", absent = true, log = "no selected photo" },
    { "video", video = true, log = "target is a video" },
    { "straightened", angle = -4.25, log = "photo is straightened (angle=-4.25)" },
    { "unknown angle", angle = false, log = "straighten angle unavailable" },
    { "bad dimensions", width = 0, log = "dimensions unavailable or invalid" },
    { "target changed before switching", targetChangesOn = 2, input = true, log = "target photo changed" },
    { "target changed after switching", targetChangesOn = 3, input = true, switches = 1, log = "target photo unavailable after switching" },
    { "Develop unavailable after switching", failedSwitch = true, input = true, switches = 1, log = "Develop or target photo unavailable after switching" },
    { "crop tool unavailable", failedTool = true, input = true, switches = 1, tool = 1, log = "crop tool or target photo unavailable" },
    { "angle changed before write", changedAngle = true, input = true, switches = 1, tool = 1, before = true, log = "straighten angle changed" },
    { "boundary unavailable before write", missingBoundary = true, input = true, switches = 1, tool = 1,
        before = true, log = "reference bounds unavailable or invalid" },
}

local function runCase(case, menuIndex, attemptsWrite)
    local method = methods[menuIndex]
    local module = case.module or "library"
    local tool = "loupe"
    local inTask, inGate, task, pending, immediate
    local sleeps, resets, metadataAfterReads = 0, 0, 0
    local switches, tools, targetReads, reads, writes, gates = 0, 0, 0, 0, 0, 0
    local width = case.width or (case.portrait and 4000 or 6000)
    local height = case.height or (case.portrait and 6000 or 4000)
    local reference = { 0.1, 0.2, 0.8, 0.9 }
    local expected = case.portrait and { 0.1, 31 / 120, 0.8, 101 / 120 } or { 19 / 120, 0.2, 89 / 120, 0.9 }
    if case.uncropped then
        reference = { 0, 0, 1, 1 }
        expected = case.portrait and { 0, 1 / 12, 1, 11 / 12 } or { 1 / 12, 0, 11 / 12, 1 }
    elseif case.fitted then
        reference = { 0.15, 0.25, 0.75, 0.75 }
        expected = reference
    end
    if case.rotated and case.uncropped then
        expected = { 1 / 12, 0, 11 / 12, 1 }
    end
    reference = case.customReference or reference
    expected = case.customExpected or expected
    local settings = { CropAngle = case.angle or 0, orientation = case.orientation }
    local expectedBounds = {}
    for index, key in ipairs(fields) do settings[key] = reference[index] end
    if case.changedBounds then
        reference = { 0.25, 0.125, 0.5, 0.875 }
        expected = { 0.25, 0.265625, 0.5, 0.734375 }
    end
    for index, key in ipairs(fields) do expectedBounds[key] = expected[index] end
    local deferred = {}
    if case.angle == false then settings.CropAngle = nil end
    local logs = {}

    local photo = {
        localIdentifier = 42,
        getRawMetadata = function(_, key)
            assert(inTask)
            if key == "isVideo" then return case.video == true end
            if key == "croppedDimensions" then
                assert(not inGate)
                if reads == 2 then return case.reportedBefore end
                assert(reads == 4 and sleeps == 1)
                metadataAfterReads = metadataAfterReads + 1
                if case.metadataError then error("mock metadata error", 0) end
                if case.reportedAfter then return case.reportedAfter end
                local xSpan = settings.CropRight - settings.CropLeft
                local ySpan = settings.CropBottom - settings.CropTop
                if case.rotated then xSpan, ySpan = ySpan, xSpan end
                return { width = math.floor(width * xSpan + 0.5), height = math.floor(height * ySpan + 0.5) }
            end
            assert(key == "dimensions")
            return { width = width, height = height }
        end,
        getDevelopSettings = function()
            assert(inTask and not inGate)
            reads = reads + 1
            if reads == 2 and case.changedAngle then settings.CropAngle = 2 end
            if reads == 2 and case.missingBoundary then settings.CropBottom = nil end
            if reads == 3 and case.failRead then error("mock readback error", 0) end
            if reads == 4 and case.failDelayed then error("mock delayed readback error", 0) end
            local copy = {}
            for key, value in pairs(settings) do copy[key] = value end
            return copy
        end,
        applyDevelopSettings = function(_, values, history)
            assert(inTask and inGate and module == "develop" and tool == "crop")
            assert(reads == 2 and writes == 0 and history == "ClaspLR Crop 4:5 [B]")
            writes = writes + 1
            local count = 0
            for key, value in pairs(values) do
                assert(expectedBounds[key] and math.abs(value - expectedBounds[key]) < 1e-9)
                if case.fitted then assert(value == expectedBounds[key]) end
                count = count + 1
            end
            assert(count == 4)
            pending = values
        end,
    }
    local catalog = {
        getTargetPhoto = function()
            assert(inTask)
            targetReads = targetReads + 1
            if case.absent then return nil end
            if targetReads == case.targetChangesOn or (inGate and case.changeInGate)
                or (sleeps > 0 and case.changeOnSleep) then
                return { localIdentifier = 43 }
            end
            return photo
        end,
        withWriteAccessDo = function(_, name, callback)
            assert(inTask and not inGate and reads == 2 and writes == 0)
            assert(name == "ClaspLR Crop 4:5 [B]")
            gates = gates + 1
            if case.busyGate then error("mock busy gate", 0) end
            inGate = true
            callback()
            inGate = false
            if case.rejectGate then error("mock rejected gate", 0) end
            for key, value in pairs(pending or {}) do settings[key] = value end
            return "executed"
        end,
    }
    local namespaces = {
        LrApplication = { activeCatalog = function()
            assert(inTask)
            return catalog
        end },
        LrApplicationView = {
            getCurrentModuleName = function()
                assert(inTask)
                return module
            end,
            switchToModule = function(name)
                assert(inTask and name == "develop")
                switches = switches + 1
                if not case.failedSwitch then module = name end
            end,
        },
        LrDevelopController = {
            selectTool = function(name)
                assert(inTask and module == "develop" and name == "crop")
                tools = tools + 1
                if not case.failedTool then tool = name end
                if case.changedBounds then
                    for index, key in ipairs(fields) do settings[key] = reference[index] end
                end
            end,
            getSelectedTool = function()
                assert(inTask and module == "develop")
                return tool
            end,
            resetCrop = function()
                assert(inTask and not inGate and module == "develop" and tool == "crop" and reads == 2)
                assert(menuIndex == 4 and writes == 0 and resets == 0)
                resets = resets + 1
                if case.failReset then error("mock reset error", 0) end
                settings.CropLeft, settings.CropTop, settings.CropRight, settings.CropBottom = 0, 0, 1, 1
                if case.closeAfterReset then tool = "loupe" end
            end,
            setValue = function(key, value)
                assert(inTask and not inGate and module == "develop" and tool == "crop" and reads == 2)
                assert(resets == (menuIndex == 4 and 1 or 0))
                writes = writes + 1
                assert(key == fields[writes] and math.abs(value - expectedBounds[key]) < 1e-9)
                if case.failA and writes == 2 then error("mock setValue error", 0) end
                local destination = case.deferred and deferred or settings
                destination[key] = value
                if case.closeAfterEdge then tool = "loupe" end
            end,
        },
        LrLogger = function(name)
            assert(name == "ClaspLR")
            return {
                enable = function(_, mode) assert(mode == "logfile") end,
                trace = function(_, message) logs[#logs + 1] = message end,
            }
        end,
        LrTasks = {
            sleep = function(seconds)
                assert(inTask and not inGate and reads == 3 and sleeps == 0 and seconds == 0.25)
                sleeps = sleeps + 1
                immediate = { settings.CropLeft, settings.CropTop, settings.CropRight, settings.CropBottom }
                for key, value in pairs(deferred) do settings[key] = value end
            end,
            pcall = function(callback, ...)
                assert(inTask)
                return pcall(callback, ...)
            end,
            startAsyncTask = function(callback, name)
                assert(not task and name == "ClaspLR Crop 4:5")
                task = callback
            end,
        },
    }

    local environment = setmetatable({
        import = function(namespace) return assert(namespaces[namespace]) end,
    }, { __index = _G, __newindex = function() error("unexpected global write") end })
    local function loadPluginFile(path)
        return setfenv(assert(loadfile(root .. path)), environment)()
    end
    rawset(environment, "require", function(path)
        assert(path == "CropBounds.lua" or path == "CropFourByFiveTask.lua")
        return loadPluginFile(path)
    end)
    loadPluginFile(menus[menuIndex].file)
    assert(task and #logs == 1 and targetReads == 0)
    inTask = true
    local ok, failure = pcall(task)
    inTask = false
    if case.error then
        assert(not ok and failure == case.error, tostring(failure))
    else
        assert(ok, tostring(failure))
    end

    local prefix = "ClaspLR [" .. method .. "]: "
    assert(logs[1] == prefix .. "Crop 4:5 menu invoked")
    for _, message in ipairs(logs) do assert(message:sub(1, #prefix) == prefix) end
    local expectedSwitches = attemptsWrite and case.module ~= "develop" and 1 or 0
    assert(switches == (case.switches or expectedSwitches))
    assert(tools == (attemptsWrite and 1 or case.tool or 0))
    assert(gates == (case.gate or 0) and writes == (case.writes or 0))
    assert(resets == (case.resets or 0))
    local completedWrite = menuIndex == 1 or menuIndex == 3
    completedWrite = completedWrite and writes == 1 and not case.rejectGate or writes == 4
    assert(metadataAfterReads == (completedWrite and 1 or 0))
    local log = table.concat(logs, "\n")
    if case.axes then
        assert(log:find("orientation=" .. string.format("%q", case.orientation), 1, true), log)
        assert(log:find("Crop axes: swap=" .. tostring(case.rotated == true) .. " source=" .. case.axes, 1, true), log)
    end
    if case.verification then
        assert(log:find(case.verification, 1, true), log)
    end
    if case.log then assert(logs[#logs]:find(case.log, 1, true), log) end
    if attemptsWrite or case.input then
        assert(log:find(string.format("Crop input: width=%g height=%g angle=0", width, height), 1, true), log)
    end
    if attemptsWrite then
        assert(reads == 4 and sleeps == 1)
        local function formatBounds(failed, left, top, right, bottom)
            if failed then return "left=unavailable top=unavailable right=unavailable bottom=unavailable angle=unavailable" end
            return string.format("left=%.9g top=%.9g right=%.9g bottom=%.9g angle=0", left, top, right, bottom)
        end
        local normalized = "left=%.9f top=%.9f right=%.9f bottom=%.9f"
        local left, top, right, bottom = unpack(reference)
        if case.rotated then
            width, height = height, width
        end
        local pixels = string.format(
            "left=%.6f top=%.6f right=%.6f bottom=%.6f width=%.6f height=%.6f",
            left * width, top * height, right * width, bottom * height, (right - left) * width, (bottom - top) * height
        )
        local before = assert(log:find("Before write: " .. formatBounds(false, unpack(reference)), 1, true), log)
        local ref = assert(log:find("Reference normalized bounds: " .. normalized:format(unpack(reference)), before + 1, true), log)
        local px = assert(log:find("Reference pixel bounds: " .. pixels, ref + 1, true), log)
        local calculated = assert(log:find("Calculated normalized bounds: " .. normalized:format(unpack(expected)), px + 1, true), log)
        local after = assert(log:find("After write: " .. formatBounds(case.failRead, unpack(immediate)), calculated + 1, true), log)
        local delayed = formatBounds(case.failDelayed, settings.CropLeft, settings.CropTop,
            settings.CropRight, settings.CropBottom)
        assert(log:find("After 0.25 s delay: " .. delayed, after + 1, true), log)
        if case.resets then
            assert(log:sub(calculated, after):find("Resetting crop angle and frame", 1, true), log)
        end
    else
        assert(sleeps == 0 and not log:find("After write", 1, true) and not log:find("After 0.25 s delay", 1, true), log)
        assert(not log:find("Calculated normalized bounds", 1, true), log)
        if case.before then assert(reads == 2 and log:find("Before write:", 1, true), log) end
    end
    print("PASS: " .. method .. " / " .. case[1])
end

for _, case in ipairs(writeCases) do
    runCase(case, case.menu or 1, true)
end
for _, menuIndex in ipairs({ 2, 3, 4 }) do
    for _, case in ipairs(skipCases) do
        runCase(case, menuIndex, false)
    end
end
