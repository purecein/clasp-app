//
//  ActivationPolicyController.swift
//  Clasp
//

import AppKit
import ClaspDevice
import OSLog

/// 설정 창이 열려 있는 동안만 일반 앱(.regular)으로 바꿔 ⌘Tab·Dock에 나오게 한다(N1 예외, 사용자 결정).
/// 시작은 LSUIElement(메뉴바 앱). 활성화 정책을 바꾸는 코드는 이 한 곳뿐이다.
/// - 창이 보이게 됨(windowShown): .regular. 창을 앞으로 내는 기존 NSApp.activate 흐름은 호출하는 쪽이 한다.
/// - 최소화: .regular 유지(Dock에서 다시 열 수 있어야 한다).
/// - 창 닫힘: 다음 런루프에서 .accessory. 창이 닫힌 뒤라 다른 앱의 포커스를 빼앗지 않는다.
@MainActor
enum ActivationPolicyController {
    private static var generation = 0

    static func settingsWindowShown() {
        generation += 1
        set(.regular)
    }

    static func settingsWindowClosed() {
        generation += 1
        let mine = generation
        Task { @MainActor in
            guard mine == generation else { return }  // 그 사이 창이 다시 보였으면 유지
            set(.accessory)
        }
    }

    private static func set(_ policy: NSApplication.ActivationPolicy) {
        guard NSApp.activationPolicy() != policy else { return }
        let ok = NSApp.setActivationPolicy(policy)
        Logger.ui.info("활성화 정책 \(policy == .regular ? "regular" : "accessory", privacy: .public) 설정 \(ok ? "성공" : "실패", privacy: .public)")
    }
}
