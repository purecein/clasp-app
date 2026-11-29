//
//  TrialRunner.swift
//  Clasp
//

import AppKit
import ClaspDevice
import OSLog

/// 실행해 보기(②). 일반 동작은 AppActivator로 최전면을 확인한 뒤 D2 실행기로 보낸다.
@MainActor
final class TrialRunner {
    private let executor: ActionExecutor

    init(executor: ActionExecutor) { self.executor = executor }

    func run(_ action: ActionSpec, bundleId: String) async -> TrialOutcome {
        if action == .activateApp {
            return TrialOutcome.from(await executor.openApp(bundleId: bundleId))
        }

        let activation = await executor.activator.activateApp(bundleId: bundleId, launchIfNeeded: false)
        let pid: pid_t
        switch activation {
        case .success(let app):
            pid = app.pid
        case .failure(let failure):
            switch failure.kind {
            case .notRunning: return .appNotRunning
            case .activationTimeout, .appOpenFailed: return .activationTimeout
            default: return .failed(failure.summary)
            }
        }
        do { try await Task.sleep(for: TrialRunPolicy.settleDelay) } catch {
            return .failed(ActionFailure.Kind.cancelled.rawValue)
        }
        guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else { return .leftForeground }
        let result = await executor.execute(action, pid: pid, bundleId: bundleId) {
            await MainActor.run { NSWorkspace.shared.frontmostApplication?.processIdentifier == pid }
        }
        let outcome = TrialOutcome.from(result)
        Logger.action.info("실행해 보기 결과 bundleId=\(bundleId, privacy: .public): \(outcome.message, privacy: .public)")
        return outcome
    }
}
