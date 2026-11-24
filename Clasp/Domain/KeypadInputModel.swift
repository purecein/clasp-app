//
//  KeypadInputModel.swift
//  Clasp
//

import AppKit
import ApplicationServices
import ClaspDevice
import Observation
import OSLog

/// P1 임시 모델: 키패드 찾기 + 입력 차단 상태를 메뉴에 노출한다(P6의 Coordinator로 대체될 수 있음).
/// 메뉴가 열릴 때(NSMenu 추적 시작)만 상태를 다시 확인한다. 폴링 없음(N2).
@MainActor
@Observable
final class KeypadInputModel {
    private(set) var ids = KeypadRegistryIDs()
    private(set) var status: EventSuppressor.Status = .off
    private(set) var isAccessibilityTrusted = AXIsProcessTrusted()
    private(set) var unknownSenderCount = 0

    /// 입력 차단 요청 상태. 기본 켬(D1-R1), 저장하지 않는다.
    private(set) var blockingEnabled = true
    /// 진단 로그. 기본 끔, 저장하지 않는다.
    private(set) var diagnosticsEnabled = false

    @ObservationIgnored private let finder: KeypadFinder
    @ObservationIgnored private let suppressor: EventSuppressor
    @ObservationIgnored private var observations: [Task<Void, Never>] = []
    @ObservationIgnored private var terminateObserver: (any NSObjectProtocol)?

    init() {
        // P1: 열거·콜백에 IOHIDManagerOpen이 필요 없음을 확인했고 입력 리포트도 읽지 않으므로 열지 않는다(progress.md).
        finder = KeypadFinder(openManager: false)
        suppressor = EventSuppressor(store: finder.store)
        finder.start()
        logAccess(context: "시작")
        applyBlocking()
        refresh()

        observations.append(Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: NSMenu.didBeginTrackingNotification) {
                guard let self else { return }
                self.menuDidOpen()
            }
        })
        // 종료 알림은 동기로 받는다. async 시퀀스는 NSApp.terminate 직후 프로세스가 끝나 실행되지 않는다.
        // 메인 큐 블록은 알림을 보낸 메인 스레드에서 즉시 실행된다.
        terminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.shutdown() }
        }
    }

    isolated deinit {
        observations.forEach { $0.cancel() }
        if let terminateObserver { NotificationCenter.default.removeObserver(terminateObserver) }
    }

    func setBlocking(_ enabled: Bool) {
        blockingEnabled = enabled
        Logger.ui.info("입력 차단 \(enabled ? "켬" : "끔", privacy: .public)")
        applyBlocking()
        refresh()
    }

    func setDiagnostics(_ enabled: Bool) {
        diagnosticsEnabled = enabled
        suppressor.diagnosticsEnabled = enabled
        Logger.ui.info("진단 로그 \(enabled ? "켬" : "끔", privacy: .public) (입력 차단이 꺼져 있으면 탭이 없어 키 로그도 없음)")
    }

    /// 메뉴를 열 때: 권한·탭·장치 상태를 다시 확인한다. 권한이 나중에 허용됐다면 탭을 다시 만든다.
    private func menuDidOpen() {
        if blockingEnabled, suppressor.status != .active {
            applyBlocking()
        }
        refresh()
    }

    private func applyBlocking() {
        if blockingEnabled {
            suppressor.diagnosticsEnabled = diagnosticsEnabled
            suppressor.start()
        } else {
            suppressor.stop()
        }
    }

    private func refresh() {
        ids = finder.store.ids
        status = suppressor.status
        isAccessibilityTrusted = AXIsProcessTrusted()
        unknownSenderCount = suppressor.unknownSenderCount
    }

    private func shutdown() {
        suppressor.stop()
        finder.stop()
    }

    private func logAccess(context: String) {
        let access = InputAccess.snapshot()
        Logger.input.info("""
            권한 상태(\(context, privacy: .public)): AXIsProcessTrusted=\(AXIsProcessTrusted(), privacy: .public) \
            IOHIDCheckAccess(ListenEvent)=\(access.iohidListenEvent, privacy: .public) \
            CGPreflightListenEventAccess=\(access.cgPreflightListen, privacy: .public)
            """)
    }
}
