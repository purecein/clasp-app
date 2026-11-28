//
//  TrialRun.swift
//  Clasp
//

import Foundation

/// 실행해 보기(제안 ②)의 순수 부분: 가능 여부, 대기 상수, 결과 문구, 최전면 대기.
nonisolated enum TrialRunPolicy {
    enum Availability: Sendable, Equatable {
        case ready
        case noApp
        case noAction
        case appNotRunning
        case noAccessibility

        var isReady: Bool { self == .ready }
        var message: String? {
            switch self {
            case .ready: nil
            case .noApp: "대상 앱을 먼저 고르세요"
            case .noAction: "완성된 동작이 있어야 실행해 볼 수 있습니다"
            case .appNotRunning: "대상 앱이 실행 중일 때만 쓸 수 있습니다"
            case .noAccessibility: "손쉬운 사용 권한이 필요합니다"
            }
        }
    }

    /// 편집본(저장 전)의 동작으로 판단한다. 일시 정지(Q3)는 보지 않는다: 키패드 입력이 아니라 설정 창의 버튼이다.
    static func availability(action: ActionSpec?, bundleId: String?, appRunning: Bool, accessibilityTrusted: Bool) -> Availability {
        guard bundleId != nil else { return .noApp }
        guard action != nil else { return .noAction }
        guard appRunning else { return .appNotRunning }
        guard accessibilityTrusted else { return .noAccessibility }
        return .ready
    }

    /// 활성화한 뒤 대상 앱이 최전면이 되길 기다리는 한도. 앱 전환은 보통 수십 ms이고 전체 화면·Space 이동이 있으면 더 걸린다.
    /// 측정값은 없다(개발 중 값, 실제 Lightroom·Logic에서 조정) [미확인].
    static let activationTimeout: Duration = .seconds(2)
    static let pollInterval: Duration = .milliseconds(50)
    /// 최전면이 된 직후 키 창이 정해질 때까지의 여유(개발 중 값) [미확인].
    static let settleDelay: Duration = .milliseconds(150)
}

nonisolated enum TrialOutcome: Sendable, Equatable {
    case executed
    case appNotRunning
    case activationTimeout
    /// 실행하려는 순간 대상 앱이 최전면이 아니었음(D2의 최종 확인)
    case leftForeground
    case failed(String)

    var isSuccess: Bool { self == .executed }

    var message: String {
        switch self {
        case .executed: "실행됨"
        case .appNotRunning: "실패: 대상 앱이 실행 중이 아님"
        case .activationTimeout: "실패: 대상 앱이 \(Int(TrialRunPolicy.activationTimeout.components.seconds))초 안에 앞으로 나오지 않음"
        case .leftForeground: "실패: 실행 직전에 대상 앱이 앞에서 벗어남"
        case .failed(let reason): "실패: \(reason)"
        }
    }

    static func from(_ result: ActionResult) -> TrialOutcome {
        switch result {
        case .success: .executed
        case .skippedNotFrontmost: .leftForeground
        case .failure(let f): .failed(f.summary)
        }
    }
}

nonisolated enum FrontmostWait {
    /// `check`가 true가 되길 `interval` 간격으로 기다린다. 한도 안에 true면 true. 취소되면 false.
    static func wait(timeout: Duration, interval: Duration, check: () async -> Bool) async -> Bool {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: timeout)
        while true {
            if await check() { return true }
            if clock.now >= deadline { return false }
            do { try await Task.sleep(for: interval) } catch { return false }
        }
    }
}
