-- Run from the repository root with Lua 5.1 or LuaJIT.
local root = "plugins/lightroom/ClaspLR.lrplugin/"
local manifest = dofile(root .. "Info.lua")
local menus = manifest.LrLibraryMenuItems
assert(#menus == 3)
assert(menus[1].title == "크롭 4:5")
assert(menus[2].title == "크롭 4:5 [A setValue]" and menus[2].file == menus[1].file)
assert(menus[3].title == "크롭 4:5 [B applyDevelopSettings]" and menus[3].file ~= menus[1].file)
assert(manifest.LrSdkVersion == 16 and manifest.LrSdkMinimumVersion == 6)
assert(manifest.LrPluginName == "ClaspLR")
assert(manifest.LrToolkitIdentifier == "net.ceinfactory.app.Clasp.lightroom")
print("PASS: menu registration and default A dispatch")

local fields = { "CropLeft", "CropTop", "CropRight", "CropBottom" }
local expectedBounds = {
    CropLeft = 1 / 12, CropTop = 0, CropRight = 11 / 12, CropBottom = 1,
}
local writeCases = {
    { "default A from Library", menu = 1, switches = 1, writes = 4 },
    { "explicit A already in Develop", menu = 2, module = "develop", writes = 4 },
    { "B from Library", menu = 3, switches = 1, gate = 1, writes = 1 },
    { "B already in Develop", menu = 3, module = "develop", gate = 1, writes = 1 },
    { "A stops on SDK error and reads partial write", writes = 2, failA = true, error = "mock setValue error" },
    { "A stops on tool change and reads partial write", writes = 1, closeAfterEdge = true, log = "Crop write stopped" },
    { "B reads after rejected gate", menu = 3, gate = 1, writes = 1, rejectGate = true, error = "mock rejected gate" },
    { "B reads after busy gate", menu = 3, gate = 1, busyGate = true, error = "mock busy gate" },
    { "B skips if target changes in gate", menu = 3, gate = 1, changeInGate = true, log = "Crop write stopped" },
    { "A readback error remains visible", writes = 4, failRead = true, error = "mock readback error" },
}
local skipCases = {
    { "no selection", absent = true, log = "no selected photo" },
    { "video", video = true, log = "target is a video" },
    { "straightened", angle = -4.25, log = "photo is straightened (angle=-4.25)" },
    { "unknown angle", angle = false, log = "straighten angle unavailable" },
    { "bad dimensions", width = 0, log = "dimensions unavailable or invalid" },
    { "target changed before switching", targetChangesOn = 2, calculated = true, log = "target photo changed" },
    { "target changed after switching", targetChangesOn = 3, calculated = true, switches = 1, log = "target photo unavailable after switching" },
    { "Develop unavailable after switching", failedSwitch = true, calculated = true, switches = 1, log = "Develop or target photo unavailable after switching" },
    { "crop tool unavailable", failedTool = true, calculated = true, switches = 1, tool = 1, log = "crop tool or target photo unavailable" },
    { "angle changed before write", changedAngle = true, calculated = true, switches = 1, tool = 1, before = true, log = "straighten angle changed" },
}

local function runCase(case, menuIndex, attemptsWrite)
    local method = menuIndex == 3 and "B applyDevelopSettings" or "A setValue"
    local module = case.module or "library"
    local tool = "loupe"
    local inTask, inGate, task, pending
    local switches, tools, targetReads, reads, writes, gates = 0, 0, 0, 0, 0, 0
    local settings = { CropAngle = case.angle or 0, CropLeft = 0.1, CropTop = 0.2, CropRight = 0.8, CropBottom = 0.9 }
    if case.angle == false then settings.CropAngle = nil end
    local logs = {}

    local photo = {
        localIdentifier = 42,
        getRawMetadata = function(_, key)
            assert(inTask)
            if key == "isVideo" then return case.video == true end
            assert(key == "dimensions")
            return { width = case.width or 6000, height = 4000 }
        end,
        getDevelopSettings = function()
            assert(inTask and not inGate)
            reads = reads + 1
            if reads == 2 and case.changedAngle then settings.CropAngle = 2 end
            if reads == 3 and case.failRead then error("mock readback error", 0) end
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
            if targetReads == case.targetChangesOn or (inGate and case.changeInGate) then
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
            end,
            getSelectedTool = function()
                assert(inTask and module == "develop")
                return tool
            end,
            setValue = function(key, value)
                assert(inTask and not inGate and module == "develop" and tool == "crop" and reads == 2)
                writes = writes + 1
                assert(key == fields[writes] and math.abs(value - expectedBounds[key]) < 1e-9)
                if case.failA and writes == 2 then error("mock setValue error", 0) end
                settings[key] = value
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
    local log = table.concat(logs, "\n")
    if case.log then assert(logs[#logs]:find(case.log, 1, true), log) end
    if attemptsWrite or case.calculated then
        assert(log:find("width=6000 height=4000 angle=0", 1, true), log)
        assert(log:find("left=0.083333333 top=0.000000000 right=0.916666667 bottom=1.000000000", 1, true), log)
    end
    if attemptsWrite then
        assert(reads == 3)
        assert(log:find("Before write: left=0.1 top=0.2 right=0.8 bottom=0.9 angle=0", 1, true), log)
        local after = case.failRead and "left=unavailable top=unavailable right=unavailable bottom=unavailable angle=unavailable"
            or string.format("left=%.9g top=%.9g right=%.9g bottom=%.9g angle=0",
                settings.CropLeft, settings.CropTop, settings.CropRight, settings.CropBottom)
        assert(log:find("After write: " .. after, 1, true), log)
    else
        assert(not log:find("After write", 1, true), log)
        if case.before then assert(reads == 2 and log:find("Before write:", 1, true), log) end
    end
    print("PASS: " .. method .. " / " .. case[1])
end

for _, case in ipairs(writeCases) do
    runCase(case, case.menu or 1, true)
end
for _, menuIndex in ipairs({ 2, 3 }) do
    for _, case in ipairs(skipCases) do
        runCase(case, menuIndex, false)
    end
end
