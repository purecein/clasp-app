//
//  ClaspApp.swift
//  Clasp
//

import SwiftUI

@main
struct ClaspApp: App {
    @State private var accessibility = AccessibilityPermission()
    @State private var keypad = KeypadInputModel()

    var body: some Scene {
        MenuBarExtra("Clasp", systemImage: "keyboard") {
            MenuBarContent(accessibility: accessibility, keypad: keypad)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView()
        }
    }
}
