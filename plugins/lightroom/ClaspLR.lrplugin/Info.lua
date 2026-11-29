return {
    LrSdkVersion = 16.0,
    LrSdkMinimumVersion = 6.0,
    LrToolkitIdentifier = "net.ceinfactory.app.Clasp.lightroom",
    LrPluginName = "ClaspLR",

    VERSION = { major = 0, minor = 2, revision = 1 },

    LrLibraryMenuItems = {
        {
            title = "크롭 4:5",
            file = "CropFourByFive.lua",
        },
        {
            title = "크롭 4:5 [A setValue]",
            file = "CropFourByFive.lua",
        },
        {
            title = "크롭 4:5 [B applyDevelopSettings]",
            file = "CropFourByFiveApply.lua",
        },
    },
}
