//
//  AppMonitor.swift
//  Clasp
//

import AppKit
import ClaspDevice
import CoreGraphics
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
    private var activationOrder: [pid_t: UInt64] = [:]
    private var activationCount: UInt64 = 0
    private var observers: [any NSObjectProtocol] = []

    init() {
        let workspace = NSWorkspace.shared
        for app in workspace.runningApplications {
            if let id = app.bundleIdentifier { bundleIdByPid[app.processIdentifier] = id }
        }
        runningBundleIds = Set(bundleIdByPid.values)
        activated(workspace.frontmostApplication)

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
            MainActor.assumeIsolated { self?.activated(app) }
        })
        Logger.led.info("AppMonitor 시작: 실행 중 bundleId \(self.runningBundleIds.count, privacy: .public)개")
    }

    private static let minimumSide: CGFloat = 64

    /// LaunchServices가 대상 앱을 찾을 수 있는지 조회한다(7장).
    static func isInstalled(bundleId: String) -> Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) != nil
    }

    /// 앞→뒤 순서의 목록에서 주어진 PID가 소유한 가장 앞의 일반 창을 고른다.
    /// 화면 기록 권한이 필요 없는 PID·크기·레이어·알파만 읽는다.
    static func frontWindowBounds(pids: Set<pid_t>) -> CGRect? {
        guard !pids.isEmpty,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        else { return nil }
        for w in list {
            guard let pid = (w[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value, pids.contains(pid),
                  (w[kCGWindowLayer as String] as? NSNumber)?.intValue == 0,
                  ((w[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1) > 0,
                  let dict = w[kCGWindowBounds as String] as? NSDictionary,
                  let cg = CGRect(dictionaryRepresentation: dict),
                  cg.width >= minimumSide, cg.height >= minimumSide
            else { continue }
            return cg
        }
        return nil
    }

    /// 관찰 해제. 종료 때 호출한다.
    func stop() {
        let center = NSWorkspace.shared.notificationCenter
        observers.forEach { center.removeObserver($0) }
        observers = []
        activationOrder.removeAll()
        onRunningChanged = nil
    }

    isolated deinit {
        let center = NSWorkspace.shared.notificationCenter
        observers.forEach { center.removeObserver($0) }
    }

    /// 시작 이후 앞으로 온 순서를 기록한다. 관찰 기록이 없으면 PID 순서를 사용한다.
    func preferredRunningApplication(bundleId: String) -> NSRunningApplication? {
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).filter { !$0.isTerminated }
        let pid = Self.preferredPID(candidates: apps.map(\.processIdentifier),
                                    frontmost: NSWorkspace.shared.frontmostApplication?.processIdentifier,
                                    activationOrder: activationOrder)
        return apps.first { $0.processIdentifier == pid }
    }

    nonisolated static func preferredPID(candidates: [pid_t], frontmost: pid_t?, activationOrder: [pid_t: UInt64]) -> pid_t? {
        if let frontmost, candidates.contains(frontmost) { return frontmost }
        return candidates.max { lhs, rhs in
            (activationOrder[lhs, default: 0], lhs) < (activationOrder[rhs, default: 0], rhs)
        }
    }

    private func activated(_ app: NSRunningApplication?) {
        frontmostBundleId = app?.bundleIdentifier
        if let app, app.bundleIdentifier != nil {
            activationCount += 1
            activationOrder[app.processIdentifier] = activationCount
        }
    }

    private func launched(_ app: NSRunningApplication?) {
        guard let app, let id = app.bundleIdentifier else { return }
        bundleIdByPid[app.processIdentifier] = id
        update(changing: id)
    }

    private func terminated(_ app: NSRunningApplication?) {
        guard let app else { return }
        activationOrder.removeValue(forKey: app.processIdentifier)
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
