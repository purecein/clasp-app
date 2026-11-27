//
//  AccessibilityPermission.swift
//  Clasp
//

import AppKit
import ApplicationServices
import ClaspDevice
import Observation
import OSLog

/// 손쉬운 사용 권한 상태. 폴링하지 않고, 메뉴가 열릴 때(NSMenu 추적 시작 알림)와
/// 권한 요청 직후에만 다시 확인한다(설계 N2).
@MainActor
@Observable
final class AccessibilityPermission {
    private(set) var isTrusted: Bool = AXIsProcessTrusted()

    @ObservationIgnored
    private var observation: Task<Void, Never>?

    init() {
        observation = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: NSMenu.didBeginTrackingNotification) {
                guard let self else { return }
                self.refresh()
            }
        }
    }

    isolated deinit {
        observation?.cancel()
    }

    func refresh() {
        let trusted = AXIsProcessTrusted()
        if trusted != isTrusted {
            Logger.ui.info("손쉬운 사용 권한 상태 변경: \(trusted, privacy: .public)")
        }
        isTrusted = trusted
    }

    /// 시스템 설정의 손쉬운 사용 화면을 연다(메뉴·설정 창 배너 공용).
    static func openSystemSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

#if DEBUG
    /// 시스템 권한 요청 프롬프트를 띄운다(개발 메뉴 전용).
    func request() {
        // kAXTrustedCheckOptionPrompt의 값. 전역 var라 Swift 6에서 직접 쓰지 않는다.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        let trusted = AXIsProcessTrustedWithOptions(options)
        Logger.ui.info("손쉬운 사용 권한 요청, 현재 허용 여부: \(trusted, privacy: .public)")
        isTrusted = trusted
    }
#endif
}
