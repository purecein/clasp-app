//
//  MenuPickerModel.swift
//  Clasp
//

import AppKit
import ClaspDevice
import Observation
import OSLog

/// 앱 메뉴에서 고르기(제안 ①)의 읽기 상태. 대상 앱을 앞으로 가져오지 않는다(D2: ①은 예외가 아니다).
/// 설정 창이 앞에 있어 대상 앱은 보통 뒤에 있다. 뒤에 있는 앱은 메뉴를 덜 채울 수 있어(P1b: Lightroom 파일 메뉴 4개)
/// "지금 읽기"와 "N초 뒤 읽기"(그 사이 사용자가 대상 앱을 앞에 둔다)를 둔다.
@MainActor
@Observable
final class MenuPickerModel {
    enum Phase: Equatable {
        case idle
        case countdown(Int)
        case reading
        case loaded
    }

    private(set) var phase: Phase = .idle
    private(set) var result = MenuTreeResult()
    /// 마지막으로 읽은 시점에 대상 앱이 최전면이었는가
    private(set) var targetWasFrontmost = false
    private(set) var problem: String?
    @ObservationIgnored private var task: Task<Void, Never>?

    var note: String? { phase == .loaded && result.error == nil ? MenuPickerPolicy.readNote(targetWasFrontmost: targetWasFrontmost) : nil }

    /// 지금 읽는다.
    func read(bundleId: String) {
        task?.cancel()
        task = Task { await readNow(bundleId: bundleId) }
    }

    /// 몇 초 기다렸다가 읽는다. 그 사이 사용자가 대상 앱을 앞에 두면 앞에 있을 때의 메뉴를 읽는다.
    func readAfterDelay(bundleId: String) {
        task?.cancel()
        task = Task {
            for left in stride(from: MenuPickerPolicy.delayedReadSeconds, to: 0, by: -1) {
                phase = .countdown(left)
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
            await readNow(bundleId: bundleId)
        }
    }

    /// 시트를 닫을 때. 진행 중 대기·읽기를 취소한다.
    func cancel() {
        task?.cancel()
        task = nil
        if phase != .loaded { phase = .idle }
    }

    private func readNow(bundleId: String) async {
        problem = nil
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).filter { !$0.isTerminated }
        guard let app = apps.first(where: \.isActive) ?? apps.first else {
            result = MenuTreeResult()
            problem = "대상 앱이 실행 중이 아닙니다"
            phase = .loaded
            return
        }
        targetWasFrontmost = NSWorkspace.shared.frontmostApplication?.processIdentifier == app.processIdentifier
        phase = .reading
        let pid = app.processIdentifier
        let tree = await MenuTreeReader.read(pid: pid)
        guard !Task.isCancelled else { return }
        result = tree
        phase = .loaded
        Logger.action.info("앱 메뉴 읽음 bundleId=\(bundleId, privacy: .public) 최상위 \(tree.roots.count, privacy: .public)개 고를 수 있는 항목 \(tree.selectableCount, privacy: .public)개 앞에 있었음=\(self.targetWasFrontmost, privacy: .public) 오류=\(tree.error ?? "-", privacy: .public)")
    }
}
