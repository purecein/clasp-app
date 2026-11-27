//
//  ClaspApp.swift
//  Clasp
//

import AppKit
import SwiftUI

/// 종료 시 24키 LED를 끄기 위해(D6) 종료를 잠시 미룬다. willTerminate 뒤에는 비동기 쓰기가 끝나기 전에 프로세스가 끝난다.
@MainActor
final class ClaspAppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model = KeypadInputModel.current else { return .terminateNow }
        let wait = model.beginTermination { sender.reply(toApplicationShouldTerminate: true) }
        return wait ? .terminateLater : .terminateNow
    }
}

@main
struct ClaspApp: App {
    @NSApplicationDelegateAdaptor(ClaspAppDelegate.self) private var appDelegate
    @State private var accessibility = AccessibilityPermission()
    @State private var keypad = KeypadInputModel()
#if DEBUG
    @State private var dev = DevMenuModel()
#endif

    var body: some Scene {
        MenuBarExtra("Clasp", systemImage: keypad.coordinator.paused ? "pause.circle" : "keyboard") {
#if DEBUG
            MenuBarContent(accessibility: accessibility, keypad: keypad, coordinator: keypad.coordinator, dev: dev)
#else
            MenuBarContent(accessibility: accessibility, keypad: keypad, coordinator: keypad.coordinator)
#endif
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView(keypad: keypad, accessibility: accessibility)
        }
    }
}
