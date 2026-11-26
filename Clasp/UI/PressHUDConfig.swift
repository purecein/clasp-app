//
//  PressHUDConfig.swift
//  Clasp
//

import CoreGraphics
import Foundation

/// 키 누름 표시의 시간·크기 상수(설계 D13: "개발 중 정한다"). 한 곳에서만 바꾼다.
nonisolated enum PressHUDConfig {
    /// 표시 시간. 음량·밝기 HUD(약 1~2초)보다 약간 짧게: 키를 연타해도 거슬리지 않고 키 이름·결과를 읽을 만한 길이.
    static let displayDuration: Duration = .milliseconds(1200)
    /// 실행 실패는 이유 문구를 읽어야 하므로 더 오래.
    static let failureDisplayDuration: Duration = .milliseconds(2200)
    /// 사라지는 효과(알파 페이드) 길이. 눈에 띄되 다음 누름을 방해하지 않는 짧은 값.
    static let fadeDuration: TimeInterval = 0.25
    /// 화면 설계 7절: 360×150, 모서리 22
    static let size = CGSize(width: 360, height: 150)
    static let cornerRadius: CGFloat = 22

    static func duration(for outcome: PressOutcome) -> Duration {
        if case .failed = outcome { return failureDisplayDuration }
        return displayDuration
    }
}

/// 표시 여부 판단(한 곳, 순수). 설계 D13·Q3·Q7.
nonisolated enum PressHUDPolicy {
    static func shouldShow(pressHudEnabled: Bool, paused: Bool, settingsWindowOpen: Bool) -> Bool {
        pressHudEnabled && !paused && !settingsWindowOpen
    }
}
