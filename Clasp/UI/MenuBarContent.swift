//
//  MenuBarContent.swift
//  Clasp
//

import AppKit
import ClaspDevice
import OSLog
import SwiftUI

struct MenuBarContent: View {
    let accessibility: AccessibilityPermission
    let keypad: KeypadInputModel
    let coordinator: Coordinator
#if DEBUG
    let dev: DevMenuModel
#endif
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Text(accessibility.isTrusted ? "손쉬운 사용: 허용됨" : "손쉬운 사용: 허용 안 됨")

        Button("손쉬운 사용 권한 요청") {
            accessibility.request()
        }
        .disabled(accessibility.isTrusted)

        Divider()

        DeviceDiagnosticsMenu(model: keypad)

        Divider()

        Text(keypadText)
        Text("A 장치 \(registryText(keypad.ids.a.device)) / 이벤트 \(listText(keypad.ids.a.eventServices))")
        Text("B 장치 \(registryText(keypad.ids.b.device)) / 이벤트 \(listText(keypad.ids.b.eventServices))")
        Text(blockingText)

        Toggle("입력 차단", isOn: Binding(
            get: { keypad.blockingEnabled },
            set: { keypad.setBlocking($0) }
        ))
        Toggle("진단 로그", isOn: Binding(
            get: { keypad.diagnosticsEnabled },
            set: { keypad.setDiagnostics($0) }
        ))
        .help("입력 차단이 켜져 있을 때만 키 이벤트 로그가 남습니다")

        Divider()

        Toggle("키 누름 표시", isOn: Binding(
            get: { coordinator.config.ui.pressHud },
            set: { coordinator.setPressHudEnabled($0) }
        ))
        .help("키를 누르면 화면 가운데에 누른 키와 결과를 잠깐 보여 줍니다")

        Button(coordinator.paused ? "다시 시작" : "일시 정지") {
            coordinator.setPaused(!coordinator.paused)
        }
        .help("일시 정지 중에는 키를 눌러도 동작하지 않고 LED가 꺼집니다(입력 차단은 유지)")

#if DEBUG
        Divider()

        DevMenu(model: dev, coordinator: coordinator)
#endif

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

    private var keypadText: String {
        keypad.ids.isEmpty ? "선택 장치의 이벤트 서비스: 찾지 못함" : "선택 장치의 이벤트 서비스: 찾음"
    }

    private func registryText(_ id: UInt64?) -> String {
        id.map { "0x" + String($0, radix: 16) } ?? "-"
    }

    private func listText(_ ids: [UInt64]) -> String {
        ids.isEmpty ? "-" : ids.map { registryText($0) }.joined(separator: ",")
    }

    private var blockingText: String {
        switch keypad.status {
        case .active: "입력 차단: 동작 중"
        case .off: "입력 차단: 꺼짐"
        case .tapCreationFailed:
            keypad.isAccessibilityTrusted
                ? "입력 차단: 이벤트 탭 생성 실패"
                : "입력 차단: 손쉬운 사용 권한 없음(탭 생성 실패)"
        case .symbolsMissing: "입력 차단: 비공개 심볼 없음(꺼짐)"
        }
    }
}
