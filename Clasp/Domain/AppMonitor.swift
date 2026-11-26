//
//  AppMonitor.swift
//  Clasp
//

import AppKit
import ClaspDevice
import OSLog

/// 실행 중인 앱의 bundleId 집합(runningBundleIds, 설계 6.2)을 유지한다(5.1 AppMonitor).
///
/// 스레드: NSWorkspace 알림은 NSWorkspace.shared.notificationCenter가 메인 스레드에서 보낸다.
/// `queue: .main`으로 관찰해 메인 큐에서 실행되고, 블록 안에서 MainActor.assumeIsolated로 메인 액터 상태를 만진다
/// (KeypadInputModel의 종료 알림과 같은 방식). 따라서 모든 접근이 메인 액터이고 락이 필요 없다.
///
/// 같은 bundleId의 인스턴스가 여럿일 수 있으므로 pid → bundleId 표로 추적한다.
/// 종료 알림은 그 pid만 지우므로, 다른 인스턴스가 남아 있으면 bundleId는 계속 실행 중이다.
@MainActor
final class AppMonitor {
    private(set) var runningBundleIds: Set<String> = []
    /// 최전면 앱 bundleId. 지금은 값만 보관하고 쓰지 않는다(LCD 확장 대비, 5.1).
    private(set) var frontmostBundleId: String?
    /// 실행 여부가 바뀐 bundleId 집합을 알린다(인스턴스 수만 바뀐 경우는 알리지 않는다).
    var onRunningChanged: ((Set<String>) -> Void)?

    private var bundleIdByPid: [pid_t: String] = [:]
    private var observers: [any NSObjectProtocol] = []

    init() {
        let workspace = NSWorkspace.shared
        for app in workspace.runningApplications {
            if let id = app.bundleIdentifier { bundleIdByPid[app.processIdentifier] = id }
        }
        runningBundleIds = Set(bundleIdByPid.values)
        frontmostBundleId = workspace.frontmostApplication?.bundleIdentifier

        let center = workspace.notificationCenter
        observers.append(center.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.launched(app) }
        })
        observers.append(center.addObserver(forName: NSWorkspace.didTerminateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.terminated(app) }
        })
        observers.append(center.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { self?.frontmostBundleId = app?.bundleIdentifier }
        })
        Logger.led.info("AppMonitor 시작: 실행 중 bundleId \(self.runningBundleIds.count, privacy: .public)개")
    }

    /// 관찰 해제. 종료 때 호출한다.
    func stop() {
        let center = NSWorkspace.shared.notificationCenter
        observers.forEach { center.removeObserver($0) }
        observers = []
        onRunningChanged = nil
    }

    isolated deinit {
        let center = NSWorkspace.shared.notificationCenter
        observers.forEach { center.removeObserver($0) }
    }

    private func launched(_ app: NSRunningApplication?) {
        guard let app, let id = app.bundleIdentifier else { return }
        bundleIdByPid[app.processIdentifier] = id
        update(changing: id)
    }

    private func terminated(_ app: NSRunningApplication?) {
        guard let app else { return }
        guard let id = bundleIdByPid.removeValue(forKey: app.processIdentifier) ?? app.bundleIdentifier else { return }
        update(changing: id)
    }

    private func update(changing id: String) {
        let now = bundleIdByPid.values.contains(id)
        let was = runningBundleIds.contains(id)
        guard now != was else { return }
        if now { runningBundleIds.insert(id) } else { runningBundleIds.remove(id) }
        Logger.led.info("앱 \(now ? "실행" : "종료", privacy: .public) \(id, privacy: .public)")
        onRunningChanged?([id])
    }
}
