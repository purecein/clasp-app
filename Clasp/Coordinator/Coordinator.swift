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
///  2. 설정 창이 열려 있으면 키 찾기만
///  3. 키를 누른 시점의 최전면 앱(NSWorkspace.frontmostApplication)을 읽는다
///  4. PressDecision(순수): 바인딩 없음 → 동작 미지정 → 앱 실행 안 됨 → 앱이 앞에 없음 → 실행
///  5. D2 동작은 앞에 있는 인스턴스의 PID로 전송하고, 앱 열기(D15)는 ActionExecutor를 통해 AppActivator에 맡긴다.
///  6. 결과(KeyPressResult)를 action 로그에 남기고 키 누름 표시(PressHUD)로 보낸다. 표시를 끈 경우(ui.pressHud false)에만 실행 실패를 알림(FailureNotifier)으로 알린다.
@MainActor
@Observable
final class Coordinator {
    /// 일시 정지(Q3). 메뉴·아이콘이 읽는다.
    private(set) var paused: Bool
    private(set) var config: ClaspConfig
    /// 설정 파일을 읽을 때 생긴 알림(손상 백업, 제외한 항목, 저장 실패 등). 메뉴에 보인다.
    private(set) var configIssues: [String]
    private(set) var lastPress: KeyPressResult?
    /// LED를 쓸 수 있는 드라이버가 붙어 있는가(미리보기 버튼 상태용)
    private(set) var ledDeviceAttached = false
    /// 장치에서 미리보기 중인 키(제안 ③)
    private(set) var previewKeyId: Int?

    /// 키 누름 결과 수신(추가 관찰용. 키 누름 표시는 Coordinator가 직접 부른다). 일시 정지 중에는 호출하지 않는다.
    @ObservationIgnored var onPressResult: ((KeyPressResult) -> Void)?
    /// 설정 창 열림(Q5). 설정 창이 실제로 보이는 동안 true(SettingsWindowTracker가 정한다).
    @ObservationIgnored var settingsWindowOpen = false
    /// 키 찾기(Q5): 설정 창이 열려 있을 때 키패드 키를 누르면 Key ID를 설정 창에 알린다.
    @ObservationIgnored var onKeyFound: ((Int) -> Void)?
    /// LED 동기화 결과가 바뀔 때 UI 갱신용
    @ObservationIgnored var onChange: (() -> Void)?

    @ObservationIgnored let appMonitor: AppMonitor
    @ObservationIgnored private let ledSync: LEDSynchronizer
    @ObservationIgnored private let store: BindingStore
    @ObservationIgnored let executor: ActionExecutor
    @ObservationIgnored private let notifier = FailureNotifier()
    @ObservationIgnored private let hud = PressHUD()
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
        executor = ActionExecutor(activator: AppActivator(monitor: appMonitor))
        ledSync = LEDSynchronizer(monitor: appMonitor,
                                  bindings: loaded.config.activeDevice?.bindings.map(\.ledBinding) ?? [],
                                  paused: startPaused)
        ledSync.onChange = { [weak self] in self?.onChange?() }
        ledSync.onPreviewChange = { [weak self] key in self?.previewKeyId = key }
        for issue in loaded.issues { Logger.device.warning("설정 파일: \(issue, privacy: .public)") }
        Logger.device.info("설정 로드: 장치 \(self.config.devices.count, privacy: .public)개, 바인딩 \(self.config.activeDevice?.bindings.count ?? 0, privacy: .public)개, 일시 정지 \(self.paused ? "이어서 시작" : "아님", privacy: .public)")
    }

    // MARK: 설정 (장치 임시 선택, 일시 정지만 저장한다. Q4)

    var activeDevice: DeviceConfig? { config.activeDevice }
    var canSaveConfig: Bool { canSave }

    /// 장치 선택(D11)을 저장한다. Q4 예외: 장치 선택 화면의 버튼으로 바로 실행한다. 저장하지 못하면 false(config 그대로).
    /// LED 바인딩은 바꾸지 않는다: 이전 장치를 끈 뒤 `activateActiveDeviceBindings()`로 바꾼다.
    func saveDeviceSelection(_ next: ClaspConfig) -> Bool {
        guard persist(next) else { return false }
        Logger.device.info("장치 선택 저장 activeDeviceId=\(next.activeDeviceId ?? "-", privacy: .public) 장치 \(next.devices.count, privacy: .public)개")
        return true
    }

    /// 활성 장치의 바인딩을 LED 동기화에 반영한다(장치 전환 때). 연결된 드라이버가 없으면 바인딩만 바꾼다.
    func activateActiveDeviceBindings() {
        ledSync.updateBindings(config.activeDevice?.bindings.map(\.ledBinding) ?? [])
    }

    /// 장치 전환: 이전 장치(연결돼 있으면)의 24키를 000000으로 쓴 뒤(Save 없음) LED 동기화를 떼어 낸다. 사용자 결정(P7c).
    func turnOffAndDetachForSwitch() async {
        ledDeviceAttached = false
        await ledSync.turnOffAndDetach()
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

    /// 설정 창의 "저장"(Q4). 키 편집 범위(해당 장치의 keys/bindings)만 현재 config 위에 반영해 저장하고,
    /// 성공하면 config 교체 → LED 바인딩 갱신(전체 동기화)까지 한다. 저장하지 못하면 false(config·LED 그대로).
    func saveKeyEdits(_ draft: SettingsDraft) -> Bool {
        guard let next = draft.applied(to: config) else {
            let message = "설정 저장 실패: 장치 \(draft.deviceId)가 설정에 없음"
            configIssues.append(message)
            Logger.ui.error("\(message, privacy: .public)")
            return false
        }
        guard persist(next) else { return false }
        ledSync.updateBindings(next.activeDevice?.bindings.map(\.ledBinding) ?? [])
        Logger.ui.info("키 편집 저장: 바인딩 \(next.activeDevice?.bindings.count ?? 0, privacy: .public)개")
        return true
    }

    /// 키 누름 표시 켜기·끄기(D13, 8.1 바로가기·8.6). 일반 설정 항목이므로 바꾸는 즉시 config.json에 저장한다(8.6: Q4의 저장 버튼은 키 편집 화면에만 적용).
    func setPressHudEnabled(_ value: Bool) {
        guard config.ui.pressHud != value else { return }
        var next = config
        next.ui.pressHud = value
        guard persist(next) else { return }  // 저장 실패면 config가 그대로라 메뉴 토글도 되돌아간다(실패는 configIssues·로그)
        Logger.ui.info("키 누름 표시 \(value ? "켬" : "끔", privacy: .public)")
        if !value { hud.hideNow() }
    }

    /// 다시 실행할 때 일시 정지 상태 이어가기(6.1 pause.keepOnRelaunch, 8.6). 바꾸는 즉시 저장한다. 저장 실패면 값이 그대로라 화면 토글이 되돌아간다.
    func setKeepPauseOnRelaunch(_ value: Bool) {
        guard config.pause.keepOnRelaunch != value else { return }
        var next = config
        next.pause.keepOnRelaunch = value
        guard persist(next) else { return }
        Logger.ui.info("일시 정지 이어가기 \(value ? "켬" : "끔", privacy: .public)")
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
        if value { hud.hideNow() }
        // 입력 차단은 건드리지 않는다: EventSuppressor는 계속 동작한다.
    }

    // MARK: 장치·LED

    var ledSummary: String {
        (paused ? "일시 정지 중 / " : "") + ledSync.targetStatus + " / 마지막 동기화: " + ledSync.lastResult
    }

    func deviceReady(_ driver: SayoDevice6x4F, reason: String) {
        ledDeviceAttached = true
        ledSync.attach(driver, reason: reason)
    }
    func deviceGone() {
        ledDeviceAttached = false
        ledSync.detach()  // 진행 중 미리보기도 버린다
    }

    // MARK: 장치에서 미리보기 (제안 ③)

    var previewAvailability: LEDPreviewPolicy.Availability {
        LEDPreviewPolicy.availability(deviceAttached: ledDeviceAttached, paused: paused)
    }

    /// 키 하나에 색(+효과, D14)을 켠다(Save 없음, 정해진 시간 뒤 목표로 복귀). 쓸 수 없으면 false.
    @discardableResult
    func startLEDPreview(keyId: Int, color: RGB, effect: LEDEffect? = nil) -> Bool {
        guard previewAvailability.isReady else { return false }
        return ledSync.startPreview(keyId: keyId, color: color, effect: effect)
    }

    /// 진행 중 미리보기를 바로 되돌린다(설정 창 닫힘 등).
    func cancelLEDPreview(reason: String) { ledSync.cancelPreview(reason: reason) }

    #if DEBUG
    /// LED 재동기화 요청(6.4): 전체 목표를 다시 계산해 바뀐 키만 쓴다. Save 없음(D4).
    /// LED 효과 시험·pressFlash 시험(P7f) 등 진단 쓰기 뒤 목표 상태로 되돌릴 때 쓴다(시험한 키는 ledState가 시험값이라 복구 대상).
    func requestLEDResync() { ledSync.requestAll(reason: "재동기화 요청(LED 효과 시험 복구)") }
    #endif

    func turnOffForTermination() async { await ledSync.turnOffForTermination() }
    func shutdown() {
        appMonitor.stop()
        ledDeviceAttached = false
        ledSync.detach()
    }

    // MARK: 키 이벤트

    func handleKey(_ event: KeyEvent) {
        let keyID = event.keyID
        if let p = KeyLayout.position(ofKeyID: keyID) {
            Logger.input.info("키 누름 Key ID \(keyID, privacy: .public) (행 \(p.row, privacy: .public) 열 \(p.column, privacy: .public))")
        }
        // 키 찾기(Q5)는 설정 편집 기능이라 일시 정지와 관계없이 한다(사용자 결정). 동작 실행·키 누름 표시는 아래에서 막는다(Q3, Q7).
        guard !settingsWindowOpen else {
            Logger.action.info("설정 창 열림: 키 \(keyID, privacy: .public)는 키 찾기만\(self.paused ? "(일시 정지 중)" : "")")
            onKeyFound?(keyID)
            return
        }
        guard !paused else {
            Logger.action.info("일시 정지 중: 키 \(keyID, privacy: .public) 무시")
            return
        }
        let front = NSWorkspace.shared.frontmostApplication.flatMap { app in
            app.bundleIdentifier.map { FrontmostApp(bundleId: $0, pid: app.processIdentifier) }
        }
        let device = config.activeDevice
        let binding = device?.binding(forKeyID: keyID)
        let decision = PressDecision.decide(binding: binding, runningBundleIds: appMonitor.runningBundleIds, frontmost: front)

        if let outcome = decision.skippedOutcome {
            emit(PressDecision.result(keyID: keyID, device: device, binding: binding, outcome: outcome))
            return
        }
        guard let binding, let action = binding.action else { return }
        let previous = actionTail
        actionTail = Task { [weak self] in
            await previous?.value
            guard let self else { return }
            guard !self.paused else {
                Logger.action.info("일시 정지로 대기 중이던 키 \(keyID, privacy: .public) 동작을 보내지 않음")
                return
            }
            let result: ActionResult
            switch decision {
            case .activateApp:
                guard !self.settingsWindowOpen else { return }
                result = await self.executor.openApp(bundleId: binding.app.bundleId) {
                    !self.paused && !self.settingsWindowOpen
                }
                if case .failure(let failure) = result, failure.kind == .cancelled { return }
            case .execute(let pid):
                result = await self.executor.execute(action, pid: pid, bundleId: binding.app.bundleId) {
                    await MainActor.run { NSWorkspace.shared.frontmostApplication?.processIdentifier == pid }
                }
            default:
                return
            }
            let outcome = PressDecision.outcome(for: result)
            self.emit(PressDecision.result(keyID: keyID, device: device, binding: binding, outcome: outcome))
        }
    }

    private func emit(_ result: KeyPressResult) {
        lastPress = result
        let name = result.keyName.map { " \($0)" } ?? ""
        Logger.action.info("키 \(result.keyID, privacy: .public)\(name, privacy: .public) 앱=\(result.appName ?? "-", privacy: .public) 동작=\(result.actionSummary ?? "-", privacy: .public) 결과=\(result.outcome.label, privacy: .public)")
        onPressResult?(result)
        let hudShown = PressHUDPolicy.shouldShow(pressHudEnabled: config.ui.pressHud, paused: paused, settingsWindowOpen: settingsWindowOpen)
        if hudShown { hud.show(result) }
        // 실행 실패 알림은 키 누름 표시가 뜨지 않았을 때만(설계 D13·7장: 표시가 알림을 대신한다. 중복 없음).
        // 표시를 꺼 둔 경우 외에, 설정 창이 열려 있는 사이 끝난 실패(Q7로 표시가 안 뜸)도 알림으로 알린다(P6b 경미 사항). 일시 정지 중에는 보내지 않는다(Q3).
        if case .failed(let reason) = result.outcome, !hudShown, !paused {
            let label = result.keyName ?? "키 \(result.keyID)"
            notifier.notify(keyID: result.keyID, title: "Clasp: \(label) 동작 실패",
                            body: "\(result.appName ?? "") \(result.actionSummary ?? "") — \(reason)")
        }
    }

#if DEBUG
    /// 개발 메뉴의 키 누름 표시 미리보기. 키패드가 없어도 결과 6종 표시를 눈으로 확인하려고 둔다(DEBUG 한정).
    /// 활성 장치의 실제 바인딩(첫 항목)·키 이름을 쓰고, 바인딩이 없는 키는 바인딩에 없는 Key ID 중 가장 작은 것을 쓴다.
    /// ui.pressHud 설정과 관계없이 띄운다(표시 자체를 확인하는 용도). frontOverride가 있으면 그 앱 창 기준(화면 선택 확인용).
    func previewPressHud(_ outcome: PressOutcome, bundleIdOverride: String? = nil) {
        let device = config.activeDevice
        let bound = device?.bindings.first
        var result: KeyPressResult
        if case .noBinding = outcome {
            let free = (0..<(KeyLayout.rows * KeyLayout.columns)).first { device?.binding(forKeyID: $0) == nil } ?? 0
            result = PressDecision.result(keyID: free, device: device, binding: nil, outcome: outcome)
        } else {
            result = PressDecision.result(keyID: bound?.keyId ?? 0, device: device, binding: bound, outcome: outcome)
        }
        if let bundleIdOverride { result.appBundleId = bundleIdOverride }
        let before = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "-"
        hud.show(result)
        Logger.ui.info("키 누름 표시 미리보기 \(outcome.label, privacy: .public) 최전면 앱 표시 전=\(before, privacy: .public)")
        Task { [before] in
            for delay in [100, 500, 1500] {
                try? await Task.sleep(for: .milliseconds(delay))
                let now = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "-"
                Logger.ui.info("키 누름 표시 미리보기 +\(delay, privacy: .public)ms 최전면 앱=\(now, privacy: .public) \(now == before ? "변화 없음" : "변함", privacy: .public)")
            }
        }
    }
#endif
}
