//
//  MenuBarContent.swift
//  Clasp
//

import AppKit
import OSLog
import SwiftUI

struct MenuBarContent: View {
    let accessibility: AccessibilityPermission
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Text(accessibility.isTrusted ? "손쉬운 사용: 허용됨" : "손쉬운 사용: 허용 안 됨")

        Button("손쉬운 사용 권한 요청") {
            accessibility.request()
        }
        .disabled(accessibility.isTrusted)

        Divider()

        Button("설정…") {
            Logger.ui.info("설정 창 열기")
            openSettings()
            NSApp.activate()
        }
        .keyboardShortcut(",")

        Divider()

        Button("종료") {
            Logger.ui.info("종료")
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
