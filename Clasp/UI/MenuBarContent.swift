//
//  MenuBarContent.swift
//  Clasp
//

import AppKit
import ClaspDevice
import OSLog
import SwiftUI

/// 메뉴바 메뉴(설계 8.1, 화면 설계 1절): 장치 이름·연결 상태, 입력 차단 상태, (경고), 키 누름 표시, 일시 정지/다시 시작, 설정…, 종료.
/// 개발용 항목은 DEBUG 빌드의 "개발" 하위 메뉴에만 있다.
struct MenuBarContent: View {
    let accessibility: AccessibilityPermission
    let keypad: KeypadInputModel
    let coordinator: Coordinator
    let onQuit: () -> Void
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        let input = keypad.menuBarInput

        Text(MenuBarStatus.deviceLine(input))
        if let sub = MenuBarStatus.deviceSubline(input) {
            Text(sub)
        }
        if !input.accessibilityTrusted {
            // 화면 설계 1절 C: 권한 안내와 시스템 설정으로 가는 동선
            Text("손쉬운 사용 권한 필요")
            Text("앱 열기는 권한 없이 실행됩니다")
            Text("다른 동작과 원래 키 입력 차단에는 권한이 필요합니다")
            Button("시스템 설정 열기…") { AccessibilityPermission.openSystemSettings() }
        }
        Text(MenuBarStatus.blockingLine(input))
        if input.paused {
            Text("일시 정지됨 (입력 차단 유지, LED 꺼짐)")
        }
        if keypad.duplicateCount > 1 {
            Text("경고: 같은 식별 정보의 장치가 \(keypad.duplicateCount)대 연결됨(먼저 인식된 1대만 사용)")
        }
        if let warning = keypad.writeWarning {
            Text("경고: \(warning)")
        }
        ForEach(Array(coordinator.configIssues.enumerated()), id: \.offset) { _, issue in
            Text("경고: \(issue)")
        }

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

        Menu("개발") {
            Text(accessibility.isTrusted ? "손쉬운 사용: 허용됨" : "손쉬운 사용: 허용 안 됨")
            Button("손쉬운 사용 권한 요청") { accessibility.request() }
                .disabled(accessibility.isTrusted)

            Divider()

            DeviceDiagnosticsMenu(model: keypad)

            Divider()

            Text(keypadText)
            Text("A 장치 \(registryText(keypad.ids.a.device)) / 이벤트 \(listText(keypad.ids.a.eventServices))")
            Text("B 장치 \(registryText(keypad.ids.b.device)) / 이벤트 \(listText(keypad.ids.b.eventServices))")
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

            DevMenu(coordinator: coordinator)
        }
#endif

        Divider()

        Button("설정…") {
            Logger.ui.info("설정 창 열기")
            openSettings()
            NSApp.activate()
        }
        .keyboardShortcut(",")

        Divider()

        Button("Clasp 종료") {
            Logger.ui.info("종료")
            onQuit()
        }
        .keyboardShortcut("q")
    }

#if DEBUG
    private var keypadText: String {
        keypad.ids.isEmpty ? "선택 장치의 이벤트 서비스: 찾지 못함" : "선택 장치의 이벤트 서비스: 찾음"
    }

    private func registryText(_ id: UInt64?) -> String {
        id.map { "0x" + String($0, radix: 16) } ?? "-"
    }

    private func listText(_ ids: [UInt64]) -> String {
        ids.isEmpty ? "-" : ids.map { registryText($0) }.joined(separator: ",")
    }
#endif
}
