//
//  PressDecision.swift
//  Clasp
//

import ClaspDevice
import Foundation

/// 키를 누른 시점의 최전면 앱(D2).
nonisolated struct FrontmostApp: Sendable, Equatable {
    var bundleId: String
    var pid: pid_t
}

/// 키 누름의 결과(D13 결과 표시).
nonisolated enum PressOutcome: Sendable, Equatable {
    case executed
    case appActivated(AppActivation)
    case appNotRunning
    case appNotFrontmost
    case noBinding
    case actionUnspecified
    case failed(reason: String)

    var isExecuted: Bool {
        switch self {
        case .executed, .appActivated: true
        default: false
        }
    }

    var label: String {
        switch self {
        case .executed: "실행됨"
        case .appActivated(let activation): "실행됨 · " + activation.disposition.label
        case .appNotRunning: "앱 실행 안 됨"
        case .appNotFrontmost: "앱이 앞에 없음"
        case .noBinding: "바인딩 없음"
        case .actionUnspecified: "동작 미지정"
        case .failed(let r): "실행 실패 · \(r)"
        }
    }
}

/// 키 누름 처리 결과. P6b 키 누름 표시가 쓸 값(D13: 키 이름, 대상 앱, 동작 이름, 결과, 키 위치, LED 색).
nonisolated struct KeyPressResult: Sendable, Equatable {
    var keyID: Int
    /// keys(D9)의 이름. 없으면 nil("키 N"으로 표시하는 것은 표시 쪽)
    var keyName: String?
    var appName: String?
    /// 대상 앱의 Bundle ID. 키 누름 표시가 대상 앱의 가장 앞 창이 있는 화면을 찾는 데 쓴다(Q6).
    var appBundleId: String?
    var actionSummary: String?
    var ledColor: RGB?
    var outcome: PressOutcome
}

/// 실행 전 판정(순수). 판정 순서(설계 6.3·D2·D13):
/// 바인딩 없음 → 동작 미지정 → 앱 실행 안 됨 → 앱이 앞에 없음 → 실행.
/// 일시 정지와 설정 창 열림은 Coordinator가 이 판정 앞에서 거른다.
nonisolated enum PressDecision: Sendable, Equatable {
    case noBinding
    case actionUnspecified
    case appNotRunning
    case appNotFrontmost
    /// 앞에 있는 인스턴스의 PID로 보낸다(같은 bundleId가 여럿이어도 앞에 있는 것).
    case execute(pid: pid_t)
    case activateApp

    static func decide(binding: KeyBinding?, runningBundleIds: Set<String>, frontmost: FrontmostApp?) -> PressDecision {
        guard let binding else { return .noBinding }
        guard let action = binding.action else { return .actionUnspecified }
        if action == .activateApp { return .activateApp }
        let isFront = frontmost?.bundleId == binding.app.bundleId
        // AppMonitor 알림이 아직 안 왔어도 최전면 앱이 대상이면 실행 중이다.
        guard runningBundleIds.contains(binding.app.bundleId) || isFront else { return .appNotRunning }
        guard isFront, let frontmost else { return .appNotFrontmost }
        return .execute(pid: frontmost.pid)
    }

    /// 실행하지 않는 판정의 결과 종류. execute는 nil.
    var skippedOutcome: PressOutcome? {
        switch self {
        case .noBinding: .noBinding
        case .actionUnspecified: .actionUnspecified
        case .appNotRunning: .appNotRunning
        case .appNotFrontmost: .appNotFrontmost
        case .execute, .activateApp: nil
        }
    }

    /// ActionExecutor 결과 → 키 누름 결과 종류(순수).
    static func outcome(for result: ActionResult) -> PressOutcome {
        switch result {
        case .success: .executed
        case .appActivated(let activation): .appActivated(activation)
        case .skippedNotFrontmost: .appNotFrontmost
        case .failure(let f): .failed(reason: f.summary)
        }
    }

    /// 결과 값 조립(순수).
    static func result(keyID: Int, device: DeviceConfig?, binding: KeyBinding?, outcome: PressOutcome) -> KeyPressResult {
        KeyPressResult(
            keyID: keyID,
            keyName: device?.keyName(forKeyID: keyID),
            appName: binding?.app.name,
            appBundleId: binding?.app.bundleId,
            actionSummary: binding?.action?.summary,
            ledColor: binding?.ledColor,
            outcome: outcome)
    }
}
