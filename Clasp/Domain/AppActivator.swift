//
//  AppActivator.swift
//  Clasp
//

import AppKit
import ClaspDevice
import OSLog

nonisolated enum AppActivationDisposition: Sendable, Equatable, CaseIterable {
    case launched
    case broughtForward
    case alreadyFrontmost

    var label: String {
        switch self {
        case .launched: "앱을 실행함"
        case .broughtForward: "앞으로 가져옴"
        case .alreadyFrontmost: "이미 앞에 있음"
        }
    }
}

nonisolated struct AppActivation: Sendable, Equatable {
    let pid: pid_t
    let disposition: AppActivationDisposition
}

/// D15와 실행해 보기(②)가 공유하는 대상 앱 실행·활성화 경로.
@MainActor
final class AppActivator {
    nonisolated static let activationTimeout: Duration = .seconds(2)
    private static let directTimeout: Duration = .seconds(1)
    private static let launchTimeout: Duration = .seconds(10)
    private static let pollInterval: Duration = .milliseconds(50)

    private let monitor: AppMonitor
    private let workspace = NSWorkspace.shared

    init(monitor: AppMonitor) { self.monitor = monitor }

    func activateApp(bundleId: String, launchIfNeeded: Bool,
                     mayRequestActivation: @MainActor () -> Bool = { true }) async -> Result<AppActivation, ActionFailure> {
        let result: Result<AppActivation, ActionFailure>
        if Task.isCancelled || !mayRequestActivation() {
            result = failure(.cancelled)
        } else if let app = monitor.preferredRunningApplication(bundleId: bundleId) {
            result = await bringForward(app, bundleId: bundleId, reopenWithoutWindow: launchIfNeeded,
                                        mayRequestActivation: mayRequestActivation)
        } else if !launchIfNeeded {
            result = failure(.notRunning)
        } else if let url = workspace.urlForApplication(withBundleIdentifier: bundleId) {
            result = await launch(url, bundleId: bundleId, mayRequestActivation: mayRequestActivation)
        } else {
            result = failure(.appNotInstalled)
        }
        switch result {
        case .success(let activation):
            Logger.action.info("앱 활성화 bundleId=\(bundleId, privacy: .public) pid=\(activation.pid, privacy: .public) 결과=\(activation.disposition.label, privacy: .public)")
        case .failure(let error):
            Logger.action.error("앱 활성화 실패 bundleId=\(bundleId, privacy: .public) 이유=\(error.summary, privacy: .public)")
        }
        return result
    }

    private func bringForward(_ app: NSRunningApplication, bundleId: String, reopenWithoutWindow: Bool,
                              mayRequestActivation: @MainActor () -> Bool) async -> Result<AppActivation, ActionFailure> {
        let pid = app.processIdentifier
        if isFrontmost(app) {
            return .success(AppActivation(pid: pid, disposition: .alreadyFrontmost))
        }
        let clock = ContinuousClock()
        let deadline = clock.now + Self.activationTimeout
        guard !Task.isCancelled, mayRequestActivation() else { return failure(.cancelled) }
        let directMethod = requestDirectActivation(app)
        let direct = await waitForFrontmost(app, timeout: Self.directTimeout)
        if direct {
            logFrontmost(app, method: directMethod)
            if !reopenWithoutWindow || AppMonitor.frontWindowBounds(pids: [pid]) != nil {
                return .success(AppActivation(pid: pid, disposition: .broughtForward))
            }
        }

        // 창이 모두 내려간 경우 Dock과 같은 앱 단위 열기 요청을 보낸다.
        guard !Task.isCancelled, mayRequestActivation() else { return failure(.cancelled) }
        // URL로 특정 PID를 고를 수 없는 경우 같은 위치의 다른 인스턴스를 열지 않는다.
        guard !app.isTerminated, let url = app.bundleURL,
              !NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).contains(where: {
                  !$0.isTerminated && $0.processIdentifier != pid &&
                  $0.bundleURL?.resolvingSymlinksInPath() == url.resolvingSymlinksInPath()
              })
        else { return direct ? .success(AppActivation(pid: pid, disposition: .broughtForward)) : failure(.activationTimeout) }

        let request = await open(url, before: deadline, allowsSubstitution: false)
        switch request {
        case .failure(let error): return .failure(error)
        case .success(let opened):
            guard opened.processIdentifier == pid, await waitForFrontmost(app, timeout: clock.now.duration(to: deadline)) else {
                return failure(.activationTimeout)
            }
            if direct {
                Logger.action.info("앱 다시 열기 확인 방식=NSWorkspace.openApplication pid=\(pid, privacy: .public)")
            } else {
                logFrontmost(app, method: "NSWorkspace.openApplication")
            }
            return .success(AppActivation(pid: pid, disposition: .broughtForward))
        }
    }

    private func launch(_ url: URL, bundleId: String,
                        mayRequestActivation: @MainActor () -> Bool) async -> Result<AppActivation, ActionFailure> {
        let clock = ContinuousClock()
        let deadline = clock.now + Self.launchTimeout
        let request = await open(url, before: deadline - Self.directTimeout, allowsSubstitution: true)
        switch request {
        case .failure(let error): return .failure(error)
        case .success(let app):
            guard app.bundleIdentifier == bundleId else { return failure(.appOpenFailed) }
            let workspaceWait = min(Self.directTimeout, clock.now.duration(to: deadline - Self.directTimeout))
            if await waitForFrontmost(app, timeout: workspaceWait) {
                logFrontmost(app, method: "NSWorkspace.openApplication")
            } else {
                guard !Task.isCancelled, mayRequestActivation() else { return failure(.cancelled) }
                let directMethod = requestDirectActivation(app)
                guard await waitForFrontmost(app, timeout: clock.now.duration(to: deadline)) else {
                    return failure(.activationTimeout)
                }
                logFrontmost(app, method: directMethod)
            }
            return .success(AppActivation(pid: app.processIdentifier, disposition: .launched))
        }
    }

    private func requestDirectActivation(_ app: NSRunningApplication) -> String {
        let canYield = NSApp.isActive
        if app.isHidden { app.unhide() }
        if canYield { NSApp.yieldActivation(to: app) }
        app.activate()
        return canYield ? "yieldActivation + activate" : "activate"
    }

    private func isFrontmost(_ app: NSRunningApplication) -> Bool {
        !app.isTerminated && !app.isHidden && workspace.frontmostApplication?.processIdentifier == app.processIdentifier
    }

    private func waitForFrontmost(_ app: NSRunningApplication, timeout: Duration) async -> Bool {
        await FrontmostWait.wait(timeout: timeout, interval: Self.pollInterval) { self.isFrontmost(app) }
    }

    private func logFrontmost(_ app: NSRunningApplication, method: String) {
        Logger.action.info("최전면 확인 방식=\(method, privacy: .public) bundleId=\(app.bundleIdentifier ?? "-", privacy: .public) pid=\(app.processIdentifier, privacy: .public)")
    }

    /// Workspace 콜백을 메인 액터로 전달하고, 응답 대기도 같은 시간 한도에 넣는다.
    private func open(_ url: URL, before deadline: ContinuousClock.Instant,
                      allowsSubstitution: Bool) async -> Result<NSRunningApplication, ActionFailure> {
        guard !Task.isCancelled else { return failure(.cancelled) }
        let clock = ContinuousClock()
        guard clock.now < deadline else { return failure(.activationTimeout) }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        configuration.createsNewApplicationInstance = false
        configuration.allowsRunningApplicationSubstitution = allowsSubstitution
        configuration.promptsUserIfNeeded = false
        configuration.addsToRecentItems = false

        let reply = OpenReply()
        workspace.openApplication(at: url, configuration: configuration) { [weak reply] app, error in
            let message = (error as NSError?).map { "\($0.domain) \($0.code)" }
            Task { @MainActor in
                guard let reply else { return }
                if let app, message == nil {
                    reply.result = .success(app)
                } else {
                    reply.result = .failure(ActionFailure(kind: .appOpenFailed, message: message ?? "", location: nil))
                }
            }
        }
        let received = await FrontmostWait.wait(timeout: clock.now.duration(to: deadline), interval: Self.pollInterval) {
            reply.result != nil
        }
        if Task.isCancelled { return failure(.cancelled) }
        guard received, let result = reply.result else { return failure(.activationTimeout) }
        return result
    }

    private final class OpenReply {
        var result: Result<NSRunningApplication, ActionFailure>?
    }

    private func failure<T>(_ kind: ActionFailure.Kind) -> Result<T, ActionFailure> {
        .failure(ActionFailure(kind: kind, message: "", location: nil))
    }
}

nonisolated enum FrontmostWait {
    /// `check`가 true가 되길 `interval` 간격으로 기다린다. 한도 안에 true면 true. 취소되면 false.
    static func wait(timeout: Duration, interval: Duration, check: () async -> Bool) async -> Bool {
        guard timeout >= .zero, !Task.isCancelled else { return false }
        if timeout == .zero { return await check() }
        let clock = ContinuousClock()
        let deadline = clock.now + timeout
        while !Task.isCancelled, clock.now < deadline {
            if await check() { return !Task.isCancelled && clock.now <= deadline }
            let remaining = clock.now.duration(to: deadline)
            guard remaining > .zero else { return false }
            do { try await Task.sleep(for: min(interval, remaining)) } catch { return false }
        }
        return false
    }
}
