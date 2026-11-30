//
//  LEDSynchronizer.swift
//  Clasp
//

import ClaspDevice
import OSLog

/// LED 동기화(설계 6.3·6.4). P5에서 만든 것을 Coordinator가 쓴다. 바인딩은 BindingStore(설정 파일)에서 온다.
/// 일시 정지(Q3): 목표를 24키 모두 끔으로 바꾼다(Save 없음). 해제하면 24키 전체를 강제로 다시 쓴다.
/// 미리보기(제안 ③, 6.2 ledPreview): 한 번에 한 키. 미리보기 중인 키는 목표 계산에서 미리보기 색이 우선(5.1)이라 앱 실행·종료 알림이
/// 와도 덮어쓰지 않는다. 끝나면(시간 만료, 새 미리보기가 다른 키, 취소) 그 키만 요청해 "그 시점의 목표"로 되돌린다.
/// 일시 정지·장치 해제·종료·설정 창 닫힘에서는 미리보기를 버린다(장치 해제·종료에서는 쓰지 않는다).
///
/// 겹침 처리: 동기화 요청은 곧바로 쓰지 않고 "대기 범위"(전체 또는 앱 집합)에 합쳐 둔다.
/// 쓰기 루프는 하나만 돈다. 루프는 한 차례(pass)마다 그 시점의 runningBundleIds로 목표를 계산하고
/// driver.ledState와 비교해 바뀐 키만 setLED(직렬 큐)로 쓴다. 쓰는 도중 들어온 요청은 대기 범위에 쌓였다가
/// 차례가 끝난 뒤 새로 계산한 다음 pass로 처리되므로, 오래된 목표가 나중 목표를 덮어쓰지 않는다.
/// 쓰기 결과는 setLED가 ledState에 반영한다(실패한 키는 값이 없어져 다음 동기화 때 다시 쓴다).
@MainActor
final class LEDSynchronizer {
    private let monitor: AppMonitor
    private(set) var bindings: [LEDBinding]
    private let keyCount: Int
    private weak var driver: SayoDevice6x4F?

    private var pendingAll = false
    /// ledState와 관계없이 24키를 모두 쓴다(일시 정지 해제).
    private var pendingForce = false
    private(set) var paused = false
    private var pendingApps: Set<String> = []
    /// 앱과 상관없이 다시 계산할 키(미리보기 시작·종료로 바뀐 키)
    private var pendingKeys: Set<Int> = []
    private(set) var previewState = LEDPreviewState()
    private var previewTimer: Task<Void, Never>?
    /// 미리보기 중인 키가 바뀔 때(시작·종료) 알림. UI의 버튼 상태용
    var onPreviewChange: ((Int?) -> Void)?
    private var loopTask: Task<Void, Never>?
    private var terminating = false

    /// 마지막 동기화 결과 한 줄(메뉴 진단용)
    private(set) var lastResult = "동기화 안 함"
    var onChange: (() -> Void)?

    init(monitor: AppMonitor, bindings: [LEDBinding], paused: Bool, keyCount: Int = 24) {
        self.monitor = monitor
        self.bindings = bindings
        self.paused = paused
        self.keyCount = keyCount
        monitor.onRunningChanged = { [weak self] changed in
            self?.request(reason: "앱 실행·종료", apps: changed)
        }
    }

    #if DEBUG
    /// 대상 앱 실행 여부 진단 문자열
    var targetStatus: String {
        let ids = Set(bindings.map(\.bundleId)).sorted()
        return ids.map { "\($0.split(separator: ".").last ?? "") \(monitor.runningBundleIds.contains($0) ? "실행 중" : "없음")" }.joined(separator: ", ")
    }
    #endif

    /// 준비된 드라이버를 연결하고 전체 동기화를 요청한다. 호출 전에 driver.connect()가 끝나 state == .ready여야 한다.
    func attach(_ driver: SayoDevice6x4F, reason: String) {
        self.driver = driver
        requestAll(reason: reason)
    }

    /// 장치 해제: 대기 중인 요청을 버린다(쓰지 않음). ledState 무효화는 드라이버의 disconnect가 한다.
    func detach() {
        driver = nil
        pendingAll = false
        pendingForce = false
        pendingApps = []
        pendingKeys = []
        dropPreview()  // 재연결 때 남지 않게. 해제된 장치에는 쓰지 않는다
    }

    /// 설정 파일의 바인딩이 바뀌었을 때(저장, 장치 전환). 장치가 있으면 전체 동기화.
    func updateBindings(_ bindings: [LEDBinding]) {
        self.bindings = bindings
        if driver != nil { requestAll(reason: "바인딩 변경") }
    }

    /// 일시 정지·해제(Q3, 6.4). 정지: 24키 모두 끔(강제). 해제: 전체 동기화(24키 강제).
    func setPaused(_ value: Bool) {
        guard paused != value else { return }
        paused = value
        if value { dropPreview() }  // Q3: LED 전부 끔. 아래 강제 24키 끄기가 미리보기 색도 끈다
        requestAll(reason: value ? "일시 정지" : "일시 정지 해제", force: true)  // 6.4: 정지·해제 모두 ledState와 관계없이 24키
    }

    func requestAll(reason: String, force: Bool = false) {
        pendingAll = true
        if force { pendingForce = true }
        Logger.led.info("동기화 요청(전체): \(reason, privacy: .public)")
        startLoopIfNeeded()
    }

    private func request(reason: String, apps: Set<String>) {
        guard driver != nil, !terminating, !paused else { return }  // 일시 정지 중에는 LED를 켜지 않는다
        let touched = LEDPolicy.keysAffectedByRunningChange(apps, bindings: bindings)
        guard !touched.isEmpty else { return }
        pendingApps.formUnion(apps)
        Logger.led.info("동기화 요청(앱 \(apps.sorted().joined(separator: ","), privacy: .public)): \(reason, privacy: .public)")
        startLoopIfNeeded()
    }

    private func startLoopIfNeeded() {
        guard loopTask == nil, driver != nil, !terminating else { return }
        loopTask = Task { [weak self] in
            await self?.runLoop()
            self?.loopTask = nil
            // 루프 종료 직전에 들어온 요청이 남았으면 다시 시작한다.
            if let self, self.hasPending { self.startLoopIfNeeded() }
        }
    }

    private var hasPending: Bool { pendingAll || !pendingApps.isEmpty || !pendingKeys.isEmpty }

    // MARK: 미리보기 (제안 ③)

    /// 키 하나에 색을 켜고 `LEDPreviewState.duration` 뒤 목표 상태로 되돌린다. Save 없음(D4).
    /// 새 미리보기가 오면 앞의 것은 같은 쓰기 차례(pass)에서 목표로 되돌아가고 새 것이 켜진다. 장치가 없거나 일시 정지·종료 중이면 false.
    @discardableResult
    func startPreview(keyId: Int, color: RGB, effect: LEDEffect? = nil) -> Bool {
        guard let driver, driver.state == .ready, !paused, !terminating, (0..<keyCount).contains(keyId) else { return false }
        previewTimer?.cancel()
        let started = previewState.start(keyId: keyId, color: color, effect: effect, now: Date())
        pendingKeys.insert(keyId)
        if let old = started.replacedKey { pendingKeys.insert(old) }
        Logger.led.info("미리보기 시작 keyID=\(keyId, privacy: .public) \(color.hex, privacy: .public) 앞 미리보기 키=\(started.replacedKey.map(String.init) ?? "-", privacy: .public)")
        let serial = started.serial
        previewTimer = Task { [weak self] in
            try? await Task.sleep(for: LEDPreviewState.duration)
            guard !Task.isCancelled else { return }
            self?.expirePreview(serial: serial)
        }
        onPreviewChange?(keyId)
        startLoopIfNeeded()
        return true
    }

    private func expirePreview(serial: UInt64) {
        guard let key = previewState.expire(serial: serial) else { return }
        previewTimer = nil
        Logger.led.info("미리보기 끝(시간) keyID=\(key, privacy: .public): 목표로 되돌림")
        pendingKeys.insert(key)
        onPreviewChange?(nil)
        startLoopIfNeeded()
    }

    /// 설정 창 닫힘 등: 진행 중 미리보기를 바로 되돌린다(장치가 있고 일시 정지·종료 중이 아닐 때 그 키를 다시 계산해 쓴다).
    func cancelPreview(reason: String) {
        guard let key = dropPreview() else { return }
        Logger.led.info("미리보기 취소(\(reason, privacy: .public)) keyID=\(key, privacy: .public): 목표로 되돌림")
        guard driver != nil, !terminating, !paused else { return }
        pendingKeys.insert(key)
        startLoopIfNeeded()
    }

    /// 미리보기를 버리고(쓰기 없음) 그 키를 돌려준다.
    @discardableResult
    private func dropPreview() -> Int? {
        previewTimer?.cancel()
        previewTimer = nil
        let key = previewState.cancel()
        if key != nil { onPreviewChange?(nil) }
        return key
    }

    private func runLoop() async {
        while hasPending, !terminating, let driver {
            let all = pendingAll
            let force = pendingForce
            let apps = pendingApps
            let keys = pendingKeys
            pendingAll = false
            pendingForce = false
            pendingApps = []
            pendingKeys = []

            let pausedAtStart = paused
            let among = all ? nil : LEDPolicy.keysAffectedByRunningChange(apps, bindings: bindings).union(keys)
            let target = pausedAtStart
                ? Dictionary(uniqueKeysWithValues: (0..<keyCount).map { ($0, LEDState.off) })
                : activeTarget(among: among)
            let changed = force
                ? Array(0..<keyCount)
                : LEDPolicy.changedKeys(target: target, current: driver.ledState, among: among)
            let scope = (all ? "전체" : [apps.isEmpty ? nil : "앱 \(apps.sorted().joined(separator: ","))", keys.isEmpty ? nil : "키 \(keys.sorted().map(String.init).joined(separator: ","))"].compactMap { $0 }.joined(separator: " ")) + (pausedAtStart ? "(일시 정지: 끔)" : "") + (force ? "(강제 24키)" : "")
            // (색, 효과) 진단: LM=Light Mode([23] 하위), T=Trigger([24]). [25][26]은 쓰기 패치가 nil이면 보존(F6)
            let detail = changed.map { key -> String in
                guard let state = target[key] else { return "\(key)=-" }
                return "\(key)=\(state.color.hex)(LM\(state.effect.lightMode) T\(state.effect.trigger))"
            }.joined(separator: " ")
            Logger.led.info("동기화 \(scope, privacy: .public): 바뀐 키 \(changed.count, privacy: .public)개 \(detail, privacy: .public)")

            var failed: [Int] = []
            for key in changed {
                guard !terminating, self.paused == pausedAtStart, self.driver === driver, let state = target[key] else { break }  // 쓰는 도중 정지·해제되면 다음 pass가 처리
                do {
                    try await driver.setLED(keyID: key, color: state.color, effect: state.effect)
                } catch {
                    failed.append(key)
                    Logger.led.error("LED 쓰기 실패 keyID=\(key, privacy: .public) \(state.color.hex, privacy: .public) LM\(state.effect.lightMode): \(String(describing: error), privacy: .public)")
                }
            }
            lastResult = "\(scope) 바뀐 키 \(changed.count)개" + (failed.isEmpty ? " 성공" : " 실패 \(failed.count)개 \(failed)")
            Logger.led.info("동기화 결과: \(self.lastResult, privacy: .public)")
            onChange?()
        }
    }

    private func activeTarget(among: Set<Int>?) -> [Int: LEDState] {
        let running = monitor.runningBundleIds
        // 실행 중인 앱은 이미 확인됐다. 꺼져 있어도 켜야 할 앱 열기 키만 LaunchServices에 묻는다.
        let candidates = bindings.filter {
            (among?.contains($0.keyID) ?? true) && $0.opensApp && !running.contains($0.bundleId)
        }
        let uninstalled = Set(candidates.map(\.bundleId)).filter { !AppMonitor.isInstalled(bundleId: $0) }
        return LEDPolicy.target(bindings: bindings, running: running, keyCount: keyCount,
                                uninstalled: uninstalled, preview: previewState.current)
    }

    /// 장치 전환(P7c 사용자 결정): 이 드라이버에 더 쓰지 않도록 떼어 내고, 쓰기 루프가 끝나길 기다린 뒤 24키에 000000을 쓴다(D6과 같이 Save 없음).
    /// 장치가 응답하지 않으면 연속 3건 실패에서 멈춘다(전환이 오래 걸리지 않게). 이 뒤에 새 드라이버를 attach한다.
    func turnOffAndDetach() async {
        guard let driver else { return }
        detach()  // 미리보기도 버린다. 아래 24키 끄기가 미리보기 색도 끈다
        await loopTask?.value
        guard driver.state == .ready else { return }
        Logger.led.info("장치 전환: 이전 장치 24키 끔")
        var failedInRow = 0
        var failed = 0
        for key in 0..<keyCount {
            do {
                try await driver.setLED(keyID: key, color: .off)
                failedInRow = 0
            } catch {
                failed += 1
                failedInRow += 1
                Logger.led.error("전환 끄기 실패 keyID=\(key, privacy: .public): \(String(describing: error), privacy: .public)")
                if failedInRow >= 3 { break }
            }
        }
        Logger.led.info("장치 전환: 끄기 끝 실패 \(failed, privacy: .public)개")
    }

    /// 종료 시 24키 끔(D6, Save 없음). 쓰기 루프를 멈추고 끝나길 기다린 뒤, 24키 모두에 000000을 쓴다.
    func turnOffForTermination() async {
        terminating = true
        dropPreview()  // 24키 끄기가 미리보기 색도 끈다(겹쳐 쓰지 않음)
        await loopTask?.value
        guard let driver, driver.state == .ready else { return }
        let keys = Array(0..<keyCount)  // D6: ledState와 관계없이 24키 모두 쓴다
        Logger.led.info("종료: 24키 끔, 쓸 키 \(keys.count, privacy: .public)개")
        var failed = 0
        for key in keys {
            do { try await driver.setLED(keyID: key, color: .off) } catch {
                failed += 1
                Logger.led.error("종료 끄기 실패 keyID=\(key, privacy: .public): \(String(describing: error), privacy: .public)")
            }
        }
        Logger.led.info("종료: 끄기 끝 실패 \(failed, privacy: .public)개")
    }
}
