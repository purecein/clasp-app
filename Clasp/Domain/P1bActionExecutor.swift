//
//  P1bActionExecutor.swift
//  Clasp
//

import AppKit
import ApplicationServices
import ClaspDevice
import CoreGraphics
import OSLog

/// 시험할 동작 1개.
nonisolated enum P1bAction: Sendable, Equatable {
    case keystroke(KeyCombo)
    case menu(path: [String])

    var label: String {
        switch self {
        case .keystroke(let c): "keystroke(\(c.modifiers.map(\.rawValue).joined(separator: "+"))+\(c.key))"
        case .menu(let p): "menu(\(p.joined(separator: " > ")))"
        }
    }
}

nonisolated struct ActionFailure: Error, Sendable, Equatable {
    enum Kind: String, Sendable {
        case accessibilityNotTrusted = "손쉬운 사용 권한 없음"
        case notRunning = "실행 중 아님"
        case invalidAction = "잘못된 동작 설정"
        case eventCreationFailed = "이벤트 생성 실패"
        case menuNotFound = "메뉴 항목 없음"
        case menuDisabled = "메뉴 항목 비활성"
        case accessError = "AX 오류"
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
    case failure(ActionFailure)

    var summary: String {
        switch self {
        case .success: "성공"
        case .failure(let f): "실패 - " + f.summary
        }
    }
}

/// P1b 시험용, P6에서 ActionExecutor로 발전.
/// 대상 앱 PID로만 보내고 대상 앱을 활성화하지 않는다(D2): activate, open, NSWorkspace 실행,
/// AXRaise, kAXFrontmost 설정 모두 쓰지 않는다.
/// 이벤트 소스는 .privateState: 실제 키보드(hidSystemState)의 수정키·버튼 상태와 섞이지 않고,
/// 우리가 보낸 이벤트가 시스템 전역 상태를 바꾸지 않는다. 플래그는 이벤트마다 명시한다.
/// 스레드: AX 호출은 응답 없는 앱에서 타임아웃만큼 막힐 수 있어 @concurrent로 메인 밖에서 실행하고,
/// AXUIElement는 그 함수 안에서만 쓴다(결과는 Sendable 값만 돌려줌).
nonisolated struct P1bActionExecutor: Sendable {
    static let axTimeoutSeconds: Float = 2.0

    @concurrent
    func execute(name: String, bundleId: String, action: P1bAction) async -> ActionResult {
        let (result, pid) = perform(bundleId: bundleId, action: action)
        let r = result.summary
        switch result {
        case .success:
            Logger.action.info("동작 이름=\(name, privacy: .public) 종류=\(action.label, privacy: .public) bundleId=\(bundleId, privacy: .public) pid=\(pid.map(String.init) ?? "-", privacy: .public) 결과=\(r, privacy: .public)")
        case .failure:
            Logger.action.error("동작 이름=\(name, privacy: .public) 종류=\(action.label, privacy: .public) bundleId=\(bundleId, privacy: .public) pid=\(pid.map(String.init) ?? "-", privacy: .public) 결과=\(r, privacy: .public)")
        }
        return result
    }

    /// 실행 중인 일반 앱의 메뉴 구조를 action 로그에 남긴다. 앱을 활성화하지 않는다.
    @concurrent
    func dumpMenu(pid: pid_t, bundleId: String) async -> Int {
        guard AXIsProcessTrusted() else {
            Logger.action.error("메뉴 덤프 bundleId=\(bundleId, privacy: .public) pid=\(pid, privacy: .public) 실패 - 손쉬운 사용 권한 없음")
            return 0
        }
        let nav = AXMenuNavigator(pid: pid)
        let lines = MenuDumper.lines(of: nav)
        Logger.action.info("메뉴 덤프 시작 bundleId=\(bundleId, privacy: .public) pid=\(pid, privacy: .public) 줄=\(lines.count, privacy: .public)")
        for line in lines {
            Logger.action.info("메뉴 \(line, privacy: .public)")
        }
        Logger.action.info("메뉴 덤프 끝 bundleId=\(bundleId, privacy: .public)")
        return lines.count
    }

    // MARK: - 동기 본체

    private func perform(bundleId: String, action: P1bAction) -> (ActionResult, pid_t?) {
        guard AXIsProcessTrusted() else {
            return (.failure(ActionFailure(kind: .accessibilityNotTrusted, message: "이벤트·AX를 보내지 않음", location: nil)), nil)
        }
        guard let app = Self.firstInstance(bundleId: bundleId) else {
            return (.failure(ActionFailure(kind: .notRunning, message: bundleId, location: nil)), nil)
        }
        let pid = app.processIdentifier
        switch action {
        case .keystroke(let combo):
            return (sendKeystroke(combo, to: pid), pid)
        case .menu(let path):
            return (pressMenu(path: path, pid: pid), pid)
        }
    }

    /// 같은 bundleId가 여러 개면 launchDate가 가장 이른 것(먼저 실행된 인스턴스),
    /// launchDate가 없거나 같으면 배열 순서가 앞인 것. 종료 중인 인스턴스는 제외.
    /// 근거: runningApplications(withBundleIdentifier:)의 배열 순서는 문서화되어 있지 않아 순서만 믿지 않는다.
    static func firstInstance(bundleId: String) -> NSRunningApplication? {
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleId)
            .filter { !$0.isTerminated }
        var best: NSRunningApplication?
        for app in apps {
            guard let current = best else { best = app; continue }
            switch (app.launchDate, current.launchDate) {
            case let (a?, c?) where a < c: best = app
            case (_?, nil): best = app
            default: break
            }
        }
        return best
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

    private func pressMenu(path: [String], pid: pid_t) -> ActionResult {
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
            let err = AXUIElementPerformAction(item, kAXPressAction as CFString)
            guard err == .success else {
                return .failure(ActionFailure(kind: .accessError, message: "AXPress AX 오류 \(err.rawValue)", location: "\(path.count)번째 단계"))
            }
            return .success
        }
    }
}

/// AX 기반 메뉴 탐색: 메뉴 막대 -> AXMenuBarItem -> AXMenu -> AXMenuItem -> (AXMenu -> ...).
nonisolated struct AXMenuNavigator: MenuNavigator {
    typealias Node = AXUIElement
    private let app: AXUIElement

    init(pid: pid_t) {
        app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, P1bActionExecutor.axTimeoutSeconds)
    }

    func rootItems() throws -> [AXUIElement] {
        guard let bar = try element(app, kAXMenuBarAttribute) else {
            throw MenuAccessError(code: AXError.noValue.rawValue, attribute: kAXMenuBarAttribute)
        }
        return try elements(bar, kAXChildrenAttribute)
    }

    func title(of node: AXUIElement) throws -> String {
        try string(node, kAXTitleAttribute) ?? ""
    }

    func isEnabled(_ node: AXUIElement) throws -> Bool {
        guard let v = try value(node, kAXEnabledAttribute) else { return true }
        return (v as? Bool) ?? true
    }

    func children(of node: AXUIElement) throws -> [AXUIElement] {
        for child in try elements(node, kAXChildrenAttribute) {
            if try string(child, kAXRoleAttribute) == kAXMenuRole {
                return try elements(child, kAXChildrenAttribute)
            }
        }
        return []
    }

    func shortcut(of node: AXUIElement) -> String? {
        guard let char = (try? string(node, kAXMenuItemCmdCharAttribute)) ?? nil, !char.isEmpty else { return nil }
        let mods = ((try? value(node, kAXMenuItemCmdModifiersAttribute)) ?? nil) as? Int ?? 0
        // 비트: 1 shift, 2 option, 4 control, 8 command 없음
        var s = ""
        if mods & 4 != 0 { s += "⌃" }
        if mods & 2 != 0 { s += "⌥" }
        if mods & 1 != 0 { s += "⇧" }
        if mods & 8 == 0 { s += "⌘" }
        return s + char
    }

    // MARK: AX 헬퍼

    private func value(_ el: AXUIElement, _ attribute: String) throws -> CFTypeRef? {
        var v: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(el, attribute as CFString, &v)
        switch err {
        case .success: return v
        case .noValue, .attributeUnsupported: return nil
        default: throw MenuAccessError(code: err.rawValue, attribute: attribute)
        }
    }

    private func string(_ el: AXUIElement, _ attribute: String) throws -> String? {
        try value(el, attribute) as? String
    }

    private func element(_ el: AXUIElement, _ attribute: String) throws -> AXUIElement? {
        guard let v = try value(el, attribute), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
        let child = unsafeDowncast(v, to: AXUIElement.self)
        AXUIElementSetMessagingTimeout(child, P1bActionExecutor.axTimeoutSeconds)
        return child
    }

    private func elements(_ el: AXUIElement, _ attribute: String) throws -> [AXUIElement] {
        guard let array = try value(el, attribute) as? [AXUIElement] else { return [] }
        for child in array { AXUIElementSetMessagingTimeout(child, P1bActionExecutor.axTimeoutSeconds) }
        return array
    }
}
