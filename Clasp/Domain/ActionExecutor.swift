//
//  ActionExecutor.swift
//  Clasp
//

import AppKit
import ApplicationServices
import ClaspDevice
import CoreGraphics
import OSLog

nonisolated struct ActionFailure: Error, Sendable, Equatable {
    enum Kind: String, Sendable {
        case accessibilityNotTrusted = "손쉬운 사용 권한 없음"
        case notRunning = "실행 중 아님"
        case appNotInstalled = "앱이 설치되어 있지 않음"
        case appOpenFailed = "앱 열기 오류"
        case activationTimeout = "시간 안에 대상 앱이 앞으로 나오지 않음"
        case invalidAction = "잘못된 동작 설정"
        case eventCreationFailed = "이벤트 생성 실패"
        case menuNotFound = "메뉴 항목 없음"
        case menuDisabled = "메뉴 항목 비활성"
        case accessError = "AX 오류"
        /// keySequence 도중 대상 앱이 최전면에서 벗어나 남은 단계를 보내지 않음
        case leftForeground = "대상 앱이 앞에서 벗어남"
        case cancelled = "취소됨"
    }

    var kind: Kind
    var message: String
    /// 실패 위치(메뉴 경로의 몇 번째 단계 등). 없으면 nil.
    var location: String?

    var summary: String {
        var s = kind.rawValue
        if let location { s += " (\(location))" }
        if !message.isEmpty { s += ": \(message)" }
        return s
    }
}

nonisolated enum ActionResult: Sendable, Equatable {
    case success
    case appActivated(AppActivation)
    /// 실행하려는 순간 대상 앱이 최전면이 아니어서 아무것도 보내지 않음(D2). 실패가 아니라 "앱이 앞에 없음".
    case skippedNotFrontmost
    case failure(ActionFailure)

    var summary: String {
        switch self {
        case .success: "성공"
        case .appActivated(let activation): activation.disposition.label
        case .skippedNotFrontmost: "건너뜀 - 대상 앱이 앞에 없음"
        case .failure(let f): "실패 - " + f.summary
        }
    }
}

/// 동작 실행기(설계 5.3, 5.1 ActionExecutor). P1b 시험 실행기를 정식으로 옮겼다.
///
/// D2 동작은 대상 앱 PID로만 보내며 전송 직전(키 순서는 단계마다) 최전면을 재확인한다.
/// 앱 열기(D15)는 AppActivator가 처리한다.
/// 이벤트 소스는 .privateState: 실제 키보드(hidSystemState)의 수정키·버튼 상태와 섞이지 않고,
/// 우리가 보낸 이벤트가 시스템 전역 상태를 바꾸지 않는다. 플래그는 이벤트마다 명시한다.
/// 스레드: AX 호출은 응답 없는 앱에서 타임아웃만큼 막힐 수 있어 @concurrent로 메인 밖에서 실행하고,
/// AXUIElement는 그 함수 안에서만 쓴다(결과는 Sendable 값만 돌려줌).
///
/// keySequence 중 대상 앱이 최전면에서 벗어나면: 그 단계부터 남은 단계를 보내지 않고 중단하고
/// `.leftForeground` 실패로 돌려준다(이미 보낸 단계는 되돌릴 수 없고, 다른 앱에 나머지 키를 보내는 것이 더 위험하다).
nonisolated struct ActionExecutor: Sendable {
    static let axTimeoutSeconds: Float = 2.0
    let activator: AppActivator

    @MainActor
    func openApp(bundleId: String, mayRequestActivation: @MainActor () -> Bool = { true }) async -> ActionResult {
        switch await activator.activateApp(bundleId: bundleId, launchIfNeeded: true, mayRequestActivation: mayRequestActivation) {
        case .success(let activation): .appActivated(activation)
        case .failure(let failure): .failure(failure)
        }
    }

    /// 대상 앱이 지금도 최전면인가. 메인 액터에서 NSWorkspace를 읽는다.
    typealias FrontmostCheck = @MainActor @Sendable () -> Bool

    @MainActor
    func execute(_ action: ActionSpec, pid: pid_t, bundleId: String, stillFrontmost: FrontmostCheck) async -> ActionResult {
        let result = await perform(action, pid: pid, stillFrontmost: stillFrontmost)
        let r = result.summary
        let summary = action.summary
        switch result {
        case .success, .appActivated, .skippedNotFrontmost:
            Logger.action.info("동작 \(summary, privacy: .public) bundleId=\(bundleId, privacy: .public) pid=\(pid, privacy: .public) 결과=\(r, privacy: .public)")
        case .failure:
            Logger.action.error("동작 \(summary, privacy: .public) bundleId=\(bundleId, privacy: .public) pid=\(pid, privacy: .public) 결과=\(r, privacy: .public)")
        }
        return result
    }

    // MARK: - 본체

    @MainActor
    private func perform(_ action: ActionSpec, pid: pid_t, stillFrontmost: FrontmostCheck) async -> ActionResult {
        guard !Task.isCancelled else { return Self.cancelled() }
        // 7장: 손쉬운 사용 권한이 없으면 보내지 않고 실패
        guard AXIsProcessTrusted() else {
            return .failure(ActionFailure(kind: .accessibilityNotTrusted, message: "이벤트·AX를 보내지 않음", location: nil))
        }
        switch action {
        case .activateApp:
            return .failure(ActionFailure(kind: .invalidAction, message: "앱 열기는 PID 전송 대상이 아님", location: nil))
        case .keystroke(let combo):
            guard stillFrontmost() else { return .skippedNotFrontmost }
            return sendKeystroke(combo, to: pid)
        case .menu(let path):
            guard stillFrontmost() else { return .skippedNotFrontmost }
            return await pressMenu(path: path, pid: pid, stillFrontmost: stillFrontmost)
        case .keySequence(let steps):
            return await Self.runKeySequence(steps, stillFrontmost: stillFrontmost) { combo in
                sendKeystroke(combo, to: pid)
            }
        }
    }

    @MainActor
    static func runKeySequence(_ steps: [KeyStep], stillFrontmost: FrontmostCheck,
                               send: (KeyCombo) -> ActionResult) async -> ActionResult {
        for (index, step) in steps.enumerated() {
            let location = "\(index + 1)/\(steps.count)번째 단계"
            let delay = ActionSpec.delayMs(for: step, at: index)
            if delay > 0 {
                do { try await Task.sleep(for: .milliseconds(delay)) }
                catch { return cancelled(at: location + " 앞") }
            } else if index > 0 {
                await Task.yield()
            }
            // Q3/Q5/D6과 D2를 같은 액터에서 확인하고 키 조합 전체를 보낸다.
            guard !Task.isCancelled else { return cancelled(at: location + " 앞") }
            guard stillFrontmost() else {
                if index == 0 { return .skippedNotFrontmost }
                return .failure(ActionFailure(kind: .leftForeground, message: "남은 단계를 보내지 않음",
                                              location: location + " 앞"))
            }
            if case .failure(var failure) = send(step.combo) {
                failure.location = [location, failure.location].compactMap { $0 }.joined(separator: " ")
                return .failure(failure)
            }
        }
        return .success
    }

    private static func cancelled(at location: String? = nil) -> ActionResult {
        .failure(ActionFailure(kind: .cancelled, message: "", location: location))
    }

    private func sendKeystroke(_ combo: KeyCombo, to pid: pid_t) -> ActionResult {
        let plan: [PlannedKeyEvent]
        do {
            plan = try KeystrokePlanner.plan(combo)
        } catch {
            return .failure(ActionFailure(kind: .invalidAction, message: "알 수 없는 키 \"\(combo.key)\"", location: nil))
        }
        guard let source = CGEventSource(stateID: .privateState) else {
            return .failure(ActionFailure(kind: .eventCreationFailed, message: "CGEventSource 생성 실패", location: nil))
        }
        for (index, p) in plan.enumerated() {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: p.keyCode, keyDown: p.keyDown) else {
                return .failure(ActionFailure(kind: .eventCreationFailed, message: "CGEvent 생성 실패", location: "이벤트 \(index + 1)/\(plan.count)"))
            }
            // 수정키 자체는 실제 하드웨어처럼 flagsChanged로 보낸다.
            if p.isModifierKey { event.type = .flagsChanged }
            event.flags = CGEventFlags(rawValue: p.flags)
            event.postToPid(pid)
        }
        return .success
    }

    @concurrent
    private func pressMenu(path: [String], pid: pid_t, stillFrontmost: FrontmostCheck) async -> ActionResult {
        guard !Task.isCancelled else { return Self.cancelled() }
        let nav = AXMenuNavigator(pid: pid)
        switch MenuPathResolver.resolve(path: path, in: nav) {
        case .failure(let e):
            let kind: ActionFailure.Kind = switch e {
            case .emptyPath: .invalidAction
            case .notFound: .menuNotFound
            case .disabled: .menuDisabled
            case .access: .accessError
            }
            return .failure(ActionFailure(kind: kind, message: e.message, location: e.step.map { "\($0)번째 단계" }))
        case .success(let item):
            guard await stillFrontmost() else { return .skippedNotFrontmost }
            guard !Task.isCancelled else { return Self.cancelled() }
            let err = AXUIElementPerformAction(item, kAXPressAction as CFString)
            guard err == .success else {
                return .failure(ActionFailure(kind: .accessError, message: "AXPress AX 오류 \(err.rawValue)", location: "\(path.count)번째 단계"))
            }
            return .success
        }
    }
}
