//
//  ClaspApp.swift
//  Clasp
//

import SwiftUI

@main
struct ClaspApp: App {
    @State private var accessibility = AccessibilityPermission()
    @State private var keypad = KeypadInputModel()
    @State private var p1b = P1bTestModel()

    var body: some Scene {
        MenuBarExtra("Clasp", systemImage: "keyboard") {
            MenuBarContent(accessibility: accessibility, keypad: keypad, p1b: p1b)
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView()
        }
    }
}
