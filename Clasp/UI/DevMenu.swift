//
//  DevMenu.swift
//  Clasp
//

#if DEBUG
import AppKit
import ApplicationServices
import ClaspDevice
import Observation
import OSLog
import SwiftUI

/// 개발 빌드(DEBUG)에서만 보이는 "개발" 메뉴. P1b 시험 메뉴를 대체한다.
/// 메뉴 구조 덤프만 남겼다: config.json에 `menu` 동작을 적을 때 앱에 실제로 보이는(한국어 등) 메뉴 이름을 확인하는 데 쓴다.
/// 설정 창의 "앱 메뉴에서 고르기"(제안 ①, P7b)가 생기면 제거한다.
struct DevRunnableApp: Identifiable, Sendable {
    let pid: pid_t
    let bundleId: String
    let name: String
    var id: pid_t { pid }
}

@MainActor
@Observable
final class DevMenuModel {
    private(set) var apps: [DevRunnableApp] = []
    private(set) var lastResult = "아직 실행 안 함"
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

    isolated deinit { observation?.cancel() }

    func reload() {
        apps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && !$0.isTerminated }
            .map { DevRunnableApp(pid: $0.processIdentifier, bundleId: $0.bundleIdentifier ?? "-", name: $0.localizedName ?? "?") }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func dumpMenu(of app: DevRunnableApp) {
        lastResult = "\(app.name) 메뉴 덤프 중"
        Task {
            let n = await Self.dump(pid: app.pid, bundleId: app.bundleId)
            lastResult = "\(app.name) 메뉴 덤프: \(n)줄 (action 로그)"
        }
    }

    /// 실행 중인 일반 앱의 메뉴 구조를 action 로그에 남긴다. 앱을 활성화하지 않는다.
    @concurrent
    private static func dump(pid: pid_t, bundleId: String) async -> Int {
        guard AXIsProcessTrusted() else {
            Logger.action.error("메뉴 덤프 bundleId=\(bundleId, privacy: .public) pid=\(pid, privacy: .public) 실패 - 손쉬운 사용 권한 없음")
            return 0
        }
        let lines = MenuDumper.lines(of: AXMenuNavigator(pid: pid))
        Logger.action.info("메뉴 덤프 시작 bundleId=\(bundleId, privacy: .public) pid=\(pid, privacy: .public) 줄=\(lines.count, privacy: .public)")
        for line in lines { Logger.action.info("메뉴 \(line, privacy: .public)") }
        Logger.action.info("메뉴 덤프 끝 bundleId=\(bundleId, privacy: .public)")
        return lines.count
    }
}

struct DevMenu: View {
    let model: DevMenuModel
    let coordinator: Coordinator

    var body: some View {
        Menu("개발 (DEBUG)") {
            Text(model.lastResult)
            Menu("키 누름 표시 미리보기") {
                Button("실행됨") { coordinator.previewPressHud(.executed) }
                Button("앱 실행 안 됨") { coordinator.previewPressHud(.appNotRunning) }
                Button("앱이 앞에 없음") { coordinator.previewPressHud(.appNotFrontmost) }
                Button("바인딩 없음") { coordinator.previewPressHud(.noBinding) }
                Button("동작 미지정") { coordinator.previewPressHud(.actionUnspecified) }
                Button("실행 실패") { coordinator.previewPressHud(.failed(reason: "메뉴 항목을 찾지 못함")) }
                Divider()
                Button("실행됨 (최전면 앱 창 기준 화면)") {
                    coordinator.previewPressHud(.executed, bundleIdOverride: NSWorkspace.shared.frontmostApplication?.bundleIdentifier)
                }
            }
            Menu("메뉴 구조 덤프") {
                ForEach(model.apps) { app in
                    Button("\(app.name) (\(app.bundleId))") { model.dumpMenu(of: app) }
                }
            }
        }
    }
}
#endif
