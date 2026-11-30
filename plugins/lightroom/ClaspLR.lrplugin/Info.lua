return {
    LrSdkVersion = 16.0,
    LrSdkMinimumVersion = 6.0,
    LrToolkitIdentifier = "net.ceinfactory.app.Clasp.lightroom",
    LrPluginName = "ClaspLR",

    VERSION = { major = 0, minor = 2, revision = 3 },

    LrExportMenuItems = {
        {
            title = "크롭 4:5",
            file = "CropFourByFiveApply.lua",
        },
        {
            title = "크롭 4:5 [A setValue]",
            file = "CropFourByFive.lua",
        },
        {
            title = "크롭 4:5 [B applyDevelopSettings]",
            file = "CropFourByFiveApply.lua",
        },
        {
            title = "크롭 4:5 [C 초기화 후 A]",
            file = "CropFourByFiveReset.lua",
        },
    },
}
