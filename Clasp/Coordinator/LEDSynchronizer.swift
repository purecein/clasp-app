//
//  LEDSynchronizer.swift
//  Clasp
//

import ClaspDevice
import OSLog

/// P5 임시 LED 동기화(설계 6.4). P6 Coordinator로 대체한다(바인딩은 P6a에서 설정 파일, 일시 정지·미리보기 추가).
///
/// 겹침 처리: 동기화 요청은 곧바로 쓰지 않고 "대기 범위"(전체 또는 앱 집합)에 합쳐 둔다.
/// 쓰기 루프는 하나만 돈다. 루프는 한 차례(pass)마다 그 시점의 runningBundleIds로 목표를 계산하고
/// driver.ledState와 비교해 바뀐 키만 setLED(직렬 큐)로 쓴다. 쓰는 도중 들어온 요청은 대기 범위에 쌓였다가
/// 차례가 끝난 뒤 새로 계산한 다음 pass로 처리되므로, 오래된 목표가 나중 목표를 덮어쓰지 않는다.
/// 쓰기 결과는 setLED가 ledState에 반영한다(실패한 키는 값이 없어져 다음 동기화 때 다시 쓴다).
@MainActor
final class LEDSynchronizer {
    private let monitor: AppMonitor
    private let bindings: [LEDBinding]
    private let keyCount: Int
    private weak var driver: SayoDevice6x4F?

    private var pendingAll = false
    private var pendingApps: Set<String> = []
    private var loopTask: Task<Void, Never>?
    private var terminating = false

    /// 마지막 동기화 결과 한 줄(메뉴 진단용)
    private(set) var lastResult = "동기화 안 함"
    var onChange: (() -> Void)?

    init(monitor: AppMonitor, bindings: [LEDBinding], keyCount: Int = 24) {
        self.monitor = monitor
        self.bindings = bindings
        self.keyCount = keyCount
        monitor.onRunningChanged = { [weak self] changed in
            self?.request(reason: "앱 실행·종료", apps: changed)
        }
    }

    /// 대상 앱 실행 여부 진단 문자열
    var targetStatus: String {
        let ids = Set(bindings.map(\.bundleId)).sorted()
        return ids.map { "\($0.split(separator: ".").last ?? "") \(monitor.runningBundleIds.contains($0) ? "실행 중" : "없음")" }.joined(separator: ", ")
    }

    /// 준비된 드라이버를 연결하고 전체 동기화를 요청한다. 호출 전에 driver.connect()가 끝나 state == .ready여야 한다.
    func attach(_ driver: SayoDevice6x4F, reason: String) {
        self.driver = driver
        requestAll(reason: reason)
    }

    /// 장치 해제: 대기 중인 요청을 버린다(쓰지 않음). ledState 무효화는 드라이버의 disconnect가 한다.
    func detach() {
        driver = nil
        pendingAll = false
        pendingApps = []
    }

    func requestAll(reason: String) {
        pendingAll = true
        Logger.led.info("동기화 요청(전체): \(reason, privacy: .public)")
        startLoopIfNeeded()
    }

    private func request(reason: String, apps: Set<String>) {
        guard driver != nil, !terminating else { return }
        let touched = LEDPolicy.keys(boundTo: apps, bindings: bindings)
        guard !touched.isEmpty else { return }  // 바인딩 대상이 아닌 앱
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

    private var hasPending: Bool { pendingAll || !pendingApps.isEmpty }

    private func runLoop() async {
        while hasPending, !terminating, let driver {
            let all = pendingAll
            let apps = pendingApps
            pendingAll = false
            pendingApps = []

            let target = LEDPolicy.target(bindings: bindings, running: monitor.runningBundleIds, keyCount: keyCount)
            let among = all ? nil : LEDPolicy.keys(boundTo: apps, bindings: bindings)
            let changed = LEDPolicy.changedKeys(target: target, current: driver.ledState, among: among)
            let scope = all ? "전체" : "앱 \(apps.sorted().joined(separator: ","))"
            let detail = changed.map { "\($0)=\(target[$0]?.hex ?? "-")" }.joined(separator: " ")
            Logger.led.info("동기화 \(scope, privacy: .public): 바뀐 키 \(changed.count, privacy: .public)개 \(detail, privacy: .public)")

            var failed: [Int] = []
            for key in changed {
                guard !terminating, self.driver === driver, let color = target[key] else { break }
                do {
                    try await driver.setLED(keyID: key, color: color)
                } catch {
                    failed.append(key)
                    Logger.led.error("LED 쓰기 실패 keyID=\(key, privacy: .public) \(color.hex, privacy: .public): \(String(describing: error), privacy: .public)")
                }
            }
            lastResult = "\(scope) 바뀐 키 \(changed.count)개" + (failed.isEmpty ? " 성공" : " 실패 \(failed.count)개 \(failed)")
            Logger.led.info("동기화 결과: \(self.lastResult, privacy: .public)")
            onChange?()
        }
    }

    /// 종료 시 24키 끔(D6, Save 없음). 쓰기 루프를 멈추고 끝나길 기다린 뒤, 켜져 있는(또는 상태를 모르는) 키만 끈다.
    func turnOffForTermination() async {
        terminating = true
        await loopTask?.value
        guard let driver, driver.state == .ready else { return }
        let target = [Int: RGB](uniqueKeysWithValues: (0..<keyCount).map { ($0, RGB.off) })
        let keys = LEDPolicy.changedKeys(target: target, current: driver.ledState)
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
