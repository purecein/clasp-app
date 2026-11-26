//
//  Coordinator.swift
//  Clasp
//

import AppKit
import ClaspDevice
import Observation
import OSLog

/// 이벤트 연결(설계 5.1 Coordinator). P4 KeyEventSink와 P5 LEDSynchronizer 연결을 흡수한다.
///
/// 키 이벤트 처리 순서(D2, D13, Q3, Q5):
///  1. 일시 정지 중이면 무시(로그만, 결과를 내보내지 않음 = 키 누름 표시 없음)
///  2. 설정 창이 열려 있으면 키 찾기만(P7a가 연결. 지금은 settingsWindowOpen이 항상 false)
///  3. 키를 누른 시점의 최전면 앱(NSWorkspace.frontmostApplication)을 읽는다
///  4. PressDecision(순수): 바인딩 없음 → 동작 미지정 → 앱 실행 안 됨 → 앱이 앞에 없음 → 실행
///  5. 실행이면 앞에 있는 인스턴스의 PID로 ActionExecutor. 대상 앱을 앞으로 가져오지 않는다(D2).
///  6. 결과(KeyPressResult)를 onPressResult로 내보내고 action 로그에 남긴다. 실행 실패는 알림(FailureNotifier).
@MainActor
@Observable
final class Coordinator {
    /// 일시 정지(Q3). 메뉴·아이콘이 읽는다.
    private(set) var paused: Bool
    private(set) var config: ClaspConfig
    /// 설정 파일을 읽을 때 생긴 알림(손상 백업, 제외한 항목, 저장 실패 등). 메뉴에 보인다.
    private(set) var configIssues: [String]
    private(set) var lastPress: KeyPressResult?

    /// 키 누름 결과 수신(P6b 키 누름 표시가 연결). 일시 정지 중에는 호출하지 않는다.
    @ObservationIgnored var onPressResult: ((KeyPressResult) -> Void)?
    /// 설정 창 열림(Q5). P7a에서 연결한다.
    @ObservationIgnored var settingsWindowOpen = false
    /// LED 동기화 결과가 바뀔 때 UI 갱신용
    @ObservationIgnored var onChange: (() -> Void)?

    @ObservationIgnored let appMonitor: AppMonitor
    @ObservationIgnored private let ledSync: LEDSynchronizer
    @ObservationIgnored private let store: BindingStore
    @ObservationIgnored private let executor = ActionExecutor()
    @ObservationIgnored private let notifier = FailureNotifier()
    @ObservationIgnored private var canSave: Bool
    /// 동작 실행은 한 번에 하나씩, 누른 순서대로(keySequence 지연 중 다음 키가 와도 섞이지 않게).
    @ObservationIgnored private var actionTail: Task<Void, Never>?

    init(store: BindingStore = BindingStore()) {
        self.store = store
        let loaded = store.load()
        config = loaded.config
        configIssues = loaded.issues
        canSave = loaded.canSave
        // 6.1: keepOnRelaunch가 true일 때만 마지막 일시 정지 상태를 이어간다. false면 항상 동작 상태.
        let startPaused = loaded.config.pause.keepOnRelaunch && loaded.config.pause.paused
        paused = startPaused

        appMonitor = AppMonitor()
        ledSync = LEDSynchronizer(monitor: appMonitor,
                                  bindings: loaded.config.activeDevice?.bindings.map(\.ledBinding) ?? [],
                                  paused: startPaused)
        ledSync.onChange = { [weak self] in self?.onChange?() }
        for issue in loaded.issues { Logger.device.warning("설정 파일: \(issue, privacy: .public)") }
        Logger.device.info("설정 로드: 장치 \(self.config.devices.count, privacy: .public)개, 바인딩 \(self.config.activeDevice?.bindings.count ?? 0, privacy: .public)개, 일시 정지 \(self.paused ? "이어서 시작" : "아님", privacy: .public)")
    }

    // MARK: 설정 (장치 임시 선택, 일시 정지만 저장한다. Q4)

    var activeDevice: DeviceConfig? { config.activeDevice }
    var canSaveConfig: Bool { canSave }

    /// 임시 장치 선택을 저장한다(P7c 전). 저장하지 못하면 false.
    func selectDevice(id: String, driver: String, match: DeviceIdentity) -> Bool {
        var next = config
        next.setActive(id: id, driver: driver, match: match)
        guard persist(next) else { return false }
        ledSync.updateBindings(next.activeDevice?.bindings.map(\.ledBinding) ?? [])
        return true
    }

    private func persist(_ next: ClaspConfig) -> Bool {
        guard canSave else {
            Logger.device.error("설정 파일을 저장하지 않음(읽기·백업 실패로 원본 보호 중)")
            return false
        }
        do {
            try store.save(next)
            config = next
            Logger.device.info("설정 저장 \(self.store.fileURL.path, privacy: .public)")
            return true
        } catch {
            let message = "설정 파일 쓰기 실패: \(error.localizedDescription)"
            configIssues.append(message)
            Logger.device.error("\(message, privacy: .public)")
            return false
        }
    }

    // MARK: 일시 정지 (Q3, 6.4, 8.1)

    func setPaused(_ value: Bool) {
        guard paused != value else { return }
        paused = value
        Logger.ui.info("\(value ? "일시 정지" : "다시 시작", privacy: .public)")
        var next = config
        next.pause.paused = value
        _ = persist(next)  // 저장 실패해도 이번 실행의 상태는 바꾼다(실패는 configIssues·로그)
        ledSync.setPaused(value)
        // 입력 차단은 건드리지 않는다: EventSuppressor는 계속 동작한다.
    }

    // MARK: 장치·LED

    var ledSummary: String {
        (paused ? "일시 정지 중 / " : "") + ledSync.targetStatus + " / 마지막 동기화: " + ledSync.lastResult
    }

    func deviceReady(_ driver: SayoDevice6x4F, reason: String) { ledSync.attach(driver, reason: reason) }
    func deviceGone() { ledSync.detach() }
    func turnOffForTermination() async { await ledSync.turnOffForTermination() }
    func shutdown() {
        appMonitor.stop()
        ledSync.detach()
    }

    // MARK: 키 이벤트

    func handleKey(_ event: KeyEvent) {
        let keyID = event.keyID
        if let p = KeyLayout.position(ofKeyID: keyID) {
            Logger.input.info("키 누름 Key ID \(keyID, privacy: .public) (행 \(p.row, privacy: .public) 열 \(p.column, privacy: .public))")
        }
        guard !paused else {
            Logger.action.info("일시 정지 중: 키 \(keyID, privacy: .public) 무시")
            return
        }
        guard !settingsWindowOpen else {
            Logger.action.info("설정 창 열림: 키 \(keyID, privacy: .public)는 키 찾기만 (P7a 연결 자리)")
            return
        }
        let front = NSWorkspace.shared.frontmostApplication.flatMap { app in
            app.bundleIdentifier.map { FrontmostApp(bundleId: $0, pid: app.processIdentifier) }
        }
        let device = config.activeDevice
        let binding = device?.binding(forKeyID: keyID)
        let decision = PressDecision.decide(binding: binding, runningBundleIds: appMonitor.runningBundleIds, frontmost: front)

        guard case .execute(let pid) = decision, let binding, let action = binding.action else {
            if let outcome = decision.skippedOutcome {
                emit(PressDecision.result(keyID: keyID, device: device, binding: binding, outcome: outcome))
            }
            return
        }
        let previous = actionTail
        actionTail = Task { [weak self] in
            await previous?.value
            guard let self else { return }
            guard !self.paused else {
                Logger.action.info("일시 정지로 대기 중이던 키 \(keyID, privacy: .public) 동작을 보내지 않음")
                return
            }
            let result = await self.executor.execute(action, pid: pid, bundleId: binding.app.bundleId) {
                await MainActor.run { NSWorkspace.shared.frontmostApplication?.processIdentifier == pid }
            }
            let outcome: PressOutcome = switch result {
            case .success: .executed
            case .skippedNotFrontmost: .appNotFrontmost
            case .failure(let f): .failed(reason: f.summary)
            }
            self.emit(PressDecision.result(keyID: keyID, device: device, binding: binding, outcome: outcome))
        }
    }

    private func emit(_ result: KeyPressResult) {
        lastPress = result
        let name = result.keyName.map { " \($0)" } ?? ""
        Logger.action.info("키 \(result.keyID, privacy: .public)\(name, privacy: .public) 앱=\(result.appName ?? "-", privacy: .public) 동작=\(result.actionSummary ?? "-", privacy: .public) 결과=\(result.outcome.label, privacy: .public)")
        onPressResult?(result)
        // P6b 전에는 키 누름 표시가 없으므로 ui.pressHud 값과 관계없이 항상 알림 경로를 쓴다(설계 7장: 표시를 꺼 두었으면 알림 1회).
        // P6b에서 pressHud가 true면 표시가 대신하도록 이 조건을 `!config.ui.pressHud`로 바꾼다.
        if case .failed(let reason) = result.outcome {
            let label = result.keyName ?? "키 \(result.keyID)"
            notifier.notify(keyID: result.keyID, title: "Clasp: \(label) 동작 실패",
                            body: "\(result.appName ?? "") \(result.actionSummary ?? "") — \(reason)")
        }
    }
}
