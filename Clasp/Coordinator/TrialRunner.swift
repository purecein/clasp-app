//
//  TrialRunner.swift
//  Clasp
//

import AppKit
import ClaspDevice
import OSLog

/// 실행해 보기(제안 ②, 설계 D2 예외): 설정 창의 버튼을 누른 사용자 동작으로, 저장 전 편집본의 동작을 한 번 실행한다.
/// 설정 창이 앞에 있으므로 대상 앱을 앞으로 가져온 뒤 실행한다. **대상 앱을 활성화하는 코드는 앱 전체에서 여기 한 곳뿐이다.**
///
/// 순서: 실행 중 확인 → (이미 최전면이면 건너뛰고) 활성화 요청 → 최전면 확인(`activationTimeout`) → 짧은 여유 → ActionExecutor.
/// ActionExecutor에는 D2 그대로 "지금도 최전면인가" 확인 함수를 넘기므로, 실행 직전에 앞에서 벗어났으면 아무것도 보내지 않는다.
/// 일시 정지(Q3)와 설정 창 열림(Q5)은 보지 않는다: Coordinator의 키 처리 경로가 아니다.
/// 실행 뒤 설정 창으로 돌아오지 않는다(활성화 코드를 한 곳에 두고, 실행 결과를 대상 앱에서 볼 수 있게. 결과는 설정 창에 남는다).
@MainActor
final class TrialRunner {
    private let executor = ActionExecutor()

    func run(_ action: ActionSpec, bundleId: String) async -> TrialOutcome {
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).first(where: { !$0.isTerminated }) else {
            Logger.action.error("실행해 보기 실패 bundleId=\(bundleId, privacy: .public): 실행 중 아님")
            return .appNotRunning
        }
        if !Self.isFrontmost(bundleId) {
            Logger.action.info("실행해 보기: 대상 앱 활성화 요청 bundleId=\(bundleId, privacy: .public) pid=\(app.processIdentifier, privacy: .public)")
            // 협력적 활성화(macOS 14+): 현재 활성인 Clasp가 활성화 권한을 대상 앱에 넘긴다.
            NSApp.yieldActivation(to: app)
            app.activate()
        }
        let front = await FrontmostWait.wait(timeout: TrialRunPolicy.activationTimeout, interval: TrialRunPolicy.pollInterval) {
            Self.isFrontmost(bundleId)
        }
        guard front else {
            Logger.action.error("실행해 보기 실패 bundleId=\(bundleId, privacy: .public): 제한 시간 안에 최전면이 되지 않음")
            return .activationTimeout
        }
        try? await Task.sleep(for: TrialRunPolicy.settleDelay)
        // D2: 앞에 있는 인스턴스의 PID로 보낸다.
        guard let pid = NSWorkspace.shared.frontmostApplication.flatMap({ $0.bundleIdentifier == bundleId ? $0.processIdentifier : nil }) else {
            return .leftForeground
        }
        let result = await executor.execute(action, pid: pid, bundleId: bundleId) {
            await MainActor.run { NSWorkspace.shared.frontmostApplication?.processIdentifier == pid }
        }
        let outcome = TrialOutcome.from(result)
        Logger.action.info("실행해 보기 결과 bundleId=\(bundleId, privacy: .public): \(outcome.message, privacy: .public)")
        return outcome
    }

    private static func isFrontmost(_ bundleId: String) -> Bool {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier == bundleId
    }
}
