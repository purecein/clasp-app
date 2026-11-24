//
//  P1bTestModel.swift
//  Clasp
//

import AppKit
import ClaspDevice
import Observation
import OSLog

struct P1bRunnableApp: Identifiable, Sendable {
    let pid: pid_t
    let bundleId: String
    let name: String
    var id: pid_t { pid }
}

/// P1b 시험 메뉴의 상태. 메뉴가 열릴 때만 설정 파일과 실행 중 앱 목록을 다시 읽는다(폴링 없음).
@MainActor
@Observable
final class P1bTestModel {
    private(set) var items: [P1bTestItem] = []
    private(set) var apps: [P1bRunnableApp] = []
    private(set) var lastResult = "아직 실행 안 함"

    @ObservationIgnored private let executor = P1bActionExecutor()
    @ObservationIgnored private var observation: Task<Void, Never>?

    init() {
        reload()
        observation = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: NSMenu.didBeginTrackingNotification) {
                guard let self else { return }
                self.reload()
            }
        }
    }

    isolated deinit {
        observation?.cancel()
    }

    func reload() {
        switch P1bTestConfigStore.load() {
        case .success(let config):
            items = config.items
        case .failure(let e):
            items = []
            lastResult = "설정 오류: \(e.message)"
            Logger.action.error("\(e.message, privacy: .public)")
        }
        apps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && !$0.isTerminated }
            .map { P1bRunnableApp(pid: $0.processIdentifier, bundleId: $0.bundleIdentifier ?? "-", name: $0.localizedName ?? "?") }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func run(_ item: P1bTestItem, delaySeconds: Int) {
        let action: P1bAction
        do {
            action = try item.action()
        } catch {
            record("\(item.name): 실패 - \(error)")
            Logger.action.error("동작 이름=\(item.name, privacy: .public) 결과=실패 - \(String(describing: error), privacy: .public)")
            return
        }
        let name = item.name
        let bundleId = item.bundleId
        Task {
            if delaySeconds > 0 {
                record("\(name): \(delaySeconds)초 뒤 실행 대기")
                try? await Task.sleep(for: .seconds(delaySeconds))
            }
            let result = await executor.execute(name: name, bundleId: bundleId, action: action)
            record("\(name): \(result.summary)")
        }
    }

    func dumpMenu(of app: P1bRunnableApp) {
        record("\(app.name) 메뉴 덤프 중")
        Task {
            let n = await executor.dumpMenu(pid: app.pid, bundleId: app.bundleId)
            record("\(app.name) 메뉴 덤프: \(n)줄 (action 로그)")
        }
    }

    func revealConfig() {
        _ = P1bTestConfigStore.load()
        NSWorkspace.shared.activateFileViewerSelecting([P1bTestConfigStore.fileURL])
    }

    private func record(_ text: String) {
        let time = Date.now.formatted(date: .omitted, time: .standard)
        lastResult = "[\(time)] \(text)"
    }
}
