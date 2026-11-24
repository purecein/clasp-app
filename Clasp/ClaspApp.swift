//
//  ClaspApp.swift
//  Clasp
//

import SwiftUI

@main
struct ClaspApp: App {
    @State private var accessibility = AccessibilityPermission()

    var body: some Scene {
        MenuBarExtra("Clasp", systemImage: "keyboard") {
            MenuBarContent(accessibility: accessibility)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView()
        }
    }
}
