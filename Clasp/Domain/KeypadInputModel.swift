//
//  KeypadInputModel.swift
//  Clasp
//

import AppKit
import ApplicationServices
import ClaspDevice
import Observation
import OSLog

#if DEBUG
/// LED 시험용 정해진 색 목록(메뉴에서 입력하기 어려워 고정 목록으로 한다).
struct LEDTestColor: Identifiable, Hashable {
    let name: String
    let color: RGB
    var id: String { color.hex }

    static let all: [LEDTestColor] = [
        LEDTestColor(name: "빨강 FF0000", color: RGB(red: 0xff, green: 0, blue: 0)),
        LEDTestColor(name: "초록 00FF00", color: RGB(red: 0, green: 0xff, blue: 0)),
        LEDTestColor(name: "파랑 0000FF", color: RGB(red: 0, green: 0, blue: 0xff)),
        LEDTestColor(name: "흰색 FFFFFF", color: RGB(red: 0xff, green: 0xff, blue: 0xff)),
        LEDTestColor(name: "끔 000000", color: .off),
    ]
}
#endif

/// 장치 모델: 장치 목록(DeviceCatalog)·선택 장치 연결(SayoDevice6x4F)·입력 차단 상태를 메뉴·설정 창에 노출한다. 장치 선택·전환은 KeypadInputModel+DeviceSelection.swift(P7c).
/// 메뉴가 열릴 때(NSMenu 추적 시작)와 장치 변화 때만 상태를 갱신한다. 폴링 없음(N2).
@MainActor
@Observable
final class KeypadInputModel {
    private(set) var ids = KeypadRegistryIDs()
    private(set) var status: EventSuppressor.Status = .off
    private(set) var isAccessibilityTrusted = AXIsProcessTrusted()
    private(set) var unknownSenderCount = 0

    /// 입력 차단 요청 상태. 기본 켬(D1-R1), 저장하지 않는다. Release에서는 바꿀 수 없어 항상 켬이다(끄는 토글은 DEBUG 개발 메뉴에만 있다).
    private(set) var blockingEnabled = true
    /// 진단 로그. 기본 끔, 저장하지 않는다(DEBUG 개발 메뉴에서만 켠다).
    private(set) var diagnosticsEnabled = false

    // 장치 상태(메뉴 표시용 스냅샷)
    private(set) var hasStoredSelection = false
    private(set) var selectedConnected = false
    private(set) var duplicateCount = 0
    private(set) var connectionState: KeypadConnectionState = .disconnected
    private(set) var writeWarning: String?
    #if DEBUG
    private(set) var deviceInfoLines: [String] = []
    private(set) var deviceSummary = "선택된 장치 없음"
    private(set) var ledSummary = ""
    #endif
    /// 인식된 모든 HID 장치 묶음(장치 선택 화면용, D11). 기본 필터는 화면이 DeviceListing으로 건다.
    private(set) var allDevices: [PhysicalDevice] = []
    /// 현재 선택 장치(연결돼 있을 때)의 묶음 기준
    private(set) var selectedDeviceKey: GroupKey?
    /// 장치 전환 중(이전 장치 끄기 → 새 장치 연결)
    var deviceSwitching = false

    #if DEBUG
    private(set) var ledTestResult = "아직 실행 안 함"
    /// LED 시험 입력(메뉴 Picker)
    var ledTestKeyID = 20
    var ledTestColor = LEDTestColor.all[0]

    // P7f LED 효과 시험 입력(개발 메뉴, #if DEBUG). 효과 값은 장치 프레임 값 그대로(F17).
    /// Light Mode [23] 하위 4비트, 0...15(F17 표 값). [23] 상위(속도)는 보존.
    var ledTestLightMode: UInt8 = 0
    /// Trigger Event [24], 0...8(F17 표 값).
    var ledTestTrigger: UInt8 = 0
    /// 켜짐 시간 [25], 8ms 단위 0...255.
    var ledTestOnTime: UInt8 = DeviceLEDEffect.blinkOnTime
    /// 꺼짐 시간 [26], 8ms 단위 0...255.
    var ledTestOffTime: UInt8 = DeviceLEDEffect.blinkOffTime
    /// 직접 입력 색 RRGGBB. 비어 있거나 형식이 맞지 않으면 선택 팔레트(`ledTestColor`) 색을 쓴다.
    var ledTestCustomHex = ""

    // P7f pressFlash 후보 시험 입력(개발 메뉴, #if DEBUG).
    /// 시험할 키(Key ID).
    var pressFlashKeyID = 20
    /// 현재 pressFlash 후보 인덱스(0부터, 순환). `PressFlashCandidate.all` 기준.
    private(set) var pressFlashIndex = 0
    /// pressFlash 시험 결과 한 줄(메뉴 표시).
    private(set) var pressFlashResult = "아직 쓰기 안 함"

    /// pressFlash 후보 8개(D14 P7f 순서, 순수). 메뉴 표시용.
    var pressFlashCandidates: [PressFlashCandidate] { PressFlashCandidate.all }
    /// 현재 pressFlash 후보(순환).
    var pressFlashCurrent: PressFlashCandidate? { PressFlashCandidate.current(at: pressFlashIndex) }

    #endif

    @ObservationIgnored let transport: HIDTransport
    @ObservationIgnored let catalog: DeviceCatalog
    @ObservationIgnored private let suppressor: EventSuppressor
    @ObservationIgnored var driver: SayoDevice6x4F?
    /// 키 이벤트 처리, LED 동기화, 설정 파일, 일시 정지(P6a)
    let coordinator = Coordinator()
    @ObservationIgnored private var connectCount = 0
    @ObservationIgnored private var isShutDown = false
    @ObservationIgnored private(set) var isTerminating = false
    @ObservationIgnored private var connectionTask: Task<Void, Never>?
    @ObservationIgnored private var observations: [Task<Void, Never>] = []
    @ObservationIgnored private var terminateObserver: (any NSObjectProtocol)?
    /// 마지막으로 이벤트 탭 생성을 시도했을 때의 권한 상태(TapRetryPolicy: 권한 상태가 달라졌을 때만 다시 시도한다)
    @ObservationIgnored private var lastTapAttempt: PermissionKey?
    @ObservationIgnored private var lastLoggedStatus: EventSuppressor.Status?

    /// applicationShouldTerminate에서 종료 처리를 걸기 위한 접근점(P6 Coordinator로 대체).
    static weak var current: KeypadInputModel?
    /// 키별 읽기 1회와 쓰기·에코 최대 2회(각 300ms × 24키 = 최대 21.6초)에 채널과 큐 대기 여유를 더한다.
    static let terminationLEDTimeout: Duration = .seconds(30)

    init() {
        transport = HIDTransport()
        catalog = DeviceCatalog(transport: transport)
        suppressor = EventSuppressor(store: catalog.idStore)

        Self.current = self
        coordinator.onChange = { [weak self] in self?.refresh() }
        applyStoredSelection()
        catalog.onChange = { [weak self] in self?.catalogDidChange() }
        transport.start()
        logAccess(context: "시작")
        applyBlocking()
        refresh()
        lastLoggedStatus = status
        Logger.input.info("이벤트 탭 시도 결과(시작): \(String(describing: self.status), privacy: .public)")

        observations.append(Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: NSMenu.didBeginTrackingNotification) {
                guard let self else { return }
                self.menuDidOpen()
            }
        })
        // 권한 변화 감지(N2: 폴링 없음). 시스템 설정에서 허용하고 Clasp로 돌아와 앱이 활성화될 때 다시 확인한다.
        observations.append(Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification) {
                guard let self else { return }
                self.recheckPermissions(trigger: "앱 활성화")
            }
        })
        // 잠자기에서 깨어난 뒤: 장치가 다시 매칭되면 콜백 경로로 갱신되고, 이 알림은 이벤트 서비스 ID를 한 번 더 확인하는 안전망이다.
        observations.append(Task { [weak self] in
            for await _ in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didWakeNotification) {
                guard let self else { return }
                Logger.device.info("잠자기에서 깨어남: 선택 장치 상태 확인")
                self.catalog.rescanSelected(reason: "깨어남")
                self.refresh()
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

#if DEBUG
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
#endif

#if DEBUG
    // MARK: 진단 메뉴 동작

    /// "장치 정보"를 device 로그에 남긴다(메뉴 표시와 같은 내용).
    func logDeviceInfo() {
        refresh()
        let lines = ([deviceSummary] + deviceInfoLines + [stateText(connectionState), driver?.channelStats ?? "-"]).joined(separator: "\n")
        Logger.device.info("장치 정보\n\(lines, privacy: .public)")
    }

    func runLEDTest() {
        let key = ledTestKeyID
        let color = ledTestColor
        guard let driver else {
            ledTestResult = "장치 준비 안 됨"
            return
        }
        Task {
            do {
                try await driver.setLED(keyID: key, color: color.color)
                ledTestResult = "Key ID \(key) = \(color.color.hex) 성공"
            } catch {
                ledTestResult = "Key ID \(key) 실패: \(error)"
            }
            Logger.led.info("LED 시험 \(self.ledTestResult, privacy: .public)")
            refresh()
        }
    }

    func turnAllLEDsOff() {
        guard let driver else {
            ledTestResult = "장치 준비 안 됨"
            return
        }
        Task {
            do {
                try await driver.setAllLEDsOff()
                ledTestResult = "24키 전부 끔 성공"
            } catch {
                ledTestResult = "전부 끄기 실패: \(error)"
            }
            Logger.led.info("LED 전부 끄기 \(self.ledTestResult, privacy: .public)")
            refresh()
        }
    }

    // MARK: P7f LED 효과 진단(개발용, #if DEBUG, 폴링 없음, Save 없음, 직렬 큐·에코 경로)

    /// "LED 프레임 읽기": 키 하나(Key ID) 또는 24키 전부의 LED 프레임을 읽기만 해서 **led** 로그에 남긴다(63바이트 + [23]~[29] 파싱).
    /// 읽기만 하며 장치 쓰기·Save는 없다. 같은 직렬 큐 경로를 쓴다. `allKeys`면 24키 전부.
    func readLEDFrames(allKeys: Bool) {
        guard let driver else {
            ledTestResult = "장치 준비 안 됨"
            return
        }
        let keys = allKeys ? Array(0..<driver.keyCount) : [ledTestKeyID]
        Task {
            var ok = 0
            for key in keys {
                do {
                    let response = try await driver.readLEDFrame(keyID: key)
                    ok += 1
                    let line = Self.ledFrameLogLine(keyID: key, response: response)
                    Logger.led.info("\(line, privacy: .public)")
                } catch {
                    Logger.led.error("LED 프레임 읽기 실패 keyID=\(key, privacy: .public): \(String(describing: error), privacy: .public)")
                }
            }
            ledTestResult = "LED 프레임 읽기 \(ok)/\(keys.count)개 (led 로그 확인)"
            Logger.led.info("LED 프레임 읽기 \(ok, privacy: .public)/\(keys.count, privacy: .public)개")
            refresh()
        }
    }

    /// "LED 효과 시험": Key ID, 색(RRGGBB 직접 입력 또는 기존 팔레트), Light Mode(F17 표 값), Trigger(0~8), 켜짐·꺼짐 시간(8ms 단위)을 입력해 그 키에 쓴다.
    /// Save 없음. 직렬 큐·에코·재시도 경로. 시험한 키는 ledState가 시험값이 되어 **다음 동기화(6.4) 때 목표 상태로 돌아간다**
    /// (ledState 비교에 효과 포함). 지금 되돌리려면 `requestLEDResync()`. 결과 한 줄.
    func runLEDEffectTest() {
        let key = ledTestKeyID
        let color = effectiveLEDTestColor
        let effect = DeviceLEDEffect(lightMode: ledTestLightMode, trigger: ledTestTrigger, onTime: ledTestOnTime, offTime: ledTestOffTime)
        guard let driver else {
            ledTestResult = "장치 준비 안 됨"
            return
        }
        Task {
            do {
                try await driver.setLED(keyID: key, color: color, effect: effect)
                ledTestResult = "Key ID \(key) 색=\(color.hex) LightMode=\(effect.lightMode) Trigger=\(effect.trigger) on=\(effect.onTime.map { String($0) } ?? "-") off=\(effect.offTime.map { String($0) } ?? "-") 성공(Save 없음, 다음 동기화 때 목표 복구)"
            } catch {
                ledTestResult = "Key ID \(key) 효과 시험 실패: \(error)"
            }
            Logger.led.info("LED 효과 시험 \(self.ledTestResult, privacy: .public)")
            refresh()
        }
    }

    /// 재동기화 요청(6.4): 시험으로 바꾼 키를 목표 상태로 되돌린다. Save 없음.
    func requestLEDResync() { coordinator.requestLEDResync() }

    /// 직접 입력 RRGGBB가 유효하면 그 색, 아니면 선택 팔레트 색.
    var effectiveLEDTestColor: RGB {
        let hex = ledTestCustomHex.trimmingCharacters(in: .whitespaces)
        if !hex.isEmpty, let color = RGB(hex: hex) { return color }
        return ledTestColor.color
    }

    /// "pressFlash 후보 순서대로 쓰기": 현재 pressFlash 후보를 고른 키에 쓴다(현재 켜짐 색 유지, 속도 비트 보존, on/off 현재값/기본 보존, Save 없음, 매 쓰기 에코 확인).
    /// 시험한 키는 다음 동기화(6.4) 때 목표 상태로 돌아간다. 결과 한 줄.
    func pressFlashWriteCurrent() { writePressFlashCandidate() }

    /// "다음 후보": 다음 pressFlash 후보로 순환하고 그 조합을 고른 키에 쓴다(순환, Save 없음).
    func pressFlashNext() {
        pressFlashIndex = PressFlashCandidate.advanced(pressFlashIndex, by: 1, count: PressFlashCandidate.all.count)
        writePressFlashCandidate()
    }

    private func writePressFlashCandidate() {
        let key = pressFlashKeyID
        guard let driver, let candidate = pressFlashCurrent else {
            pressFlashResult = "장치 준비 안 됨"
            return
        }
        let effect = candidate.effect
        Task {
            // 현재 켜짐 색 유지(000000으로 덮어쓰지 않음). setLED는 RGB를 항상 패치하므로 실제 켜진 색을 그대로 다시 쓴다.
            // 색 출처: 마지막 쓴 색(ledState) → 보관 프레임 색(storedLEDColor) → 장치에서 다시 읽은 색(readLEDFrame). 끝내 확인 불가면 쓰지 않는다.
            guard let color = await Self.currentOnColor(driver: driver, key: key) else {
                pressFlashResult = "\(candidate.number)/\(PressFlashCandidate.all.count) Key ID \(key) 현재 색을 확인할 수 없어 쓰지 않음(000000 덮어쓰기 방지, Save 없음)"
                Logger.led.info("pressFlash 후보 \(self.pressFlashResult, privacy: .public)")
                refresh()
                return
            }
            do {
                try await driver.setLED(keyID: key, color: color, effect: effect)
                pressFlashResult = "\(candidate.number)/\(PressFlashCandidate.all.count) Key ID \(key) \(candidate.lightModeName)(\(candidate.lightMode)) + \(candidate.triggerName)(\(candidate.trigger)) 쓰기 성공(색 \(color.hex) 유지, Save 없음)"
            } catch {
                pressFlashResult = "\(candidate.number)/\(PressFlashCandidate.all.count) Key ID \(key) 쓰기 실패: \(error)"
            }
            Logger.led.info("pressFlash 후보 \(self.pressFlashResult, privacy: .public)")
            refresh()
        }
    }

    /// pressFlash 현재 켜짐 색. ledState(마지막 쓴 색) → 보관 프레임 색 → 장치에서 다시 읽은 [27][28][29]. 확인 불가면 nil(쓰지 않음).
    @MainActor
    private static func currentOnColor(driver: SayoDevice6x4F, key: Int) async -> RGB? {
        if let known = driver.ledState[key]?.color ?? driver.storedLEDColor(keyID: key) { return known }
        guard let response = try? await driver.readLEDFrame(keyID: key) else { return nil }
        let b = response.bytes
        return RGB(red: b[FrameIndex.ledRed], green: b[FrameIndex.ledGreen], blue: b[FrameIndex.ledBlue])
    }

    /// LED 프레임 한 키 로그 줄(63바이트 전체 + [23]~[29] 파싱 + 체크섬).
    private static func ledFrameLogLine(keyID: Int, response: ConfigResponse) -> String {
        let b = response.bytes
        let hex = b.map { String(format: "%02x", $0) }.joined(separator: " ")
        let effect = try? FrameCodec.ledEffect(of: response)
        let effectText = effect.map { "LightMode=\($0.lightMode) Trigger=\($0.trigger) on=\($0.onTime.map { String($0) } ?? "-") off=\($0.offTime.map { String($0) } ?? "-")" } ?? "효과 파싱 실패"
        let rgb = "RGB=\(String(format: "%02X%02X%02X", b[FrameIndex.ledRed], b[FrameIndex.ledGreen], b[FrameIndex.ledBlue]))"
        let raw23_29 = (23...29).map { String(format: "[%d]=%02x", $0, b[$0]) }.joined(separator: " ")
        return "LED 프레임 읽기 keyID=\(keyID) 체크섬일치=\(FrameCodec.isChecksumValid(b)) \(raw23_29) \(effectText) \(rgb) 전체 \(hex)"
    }

    /// 응답 63바이트를 device 로그에 남기고(제품명·LED·키 매핑), 필요하면 LED 쓰기 1회와 복원을 시험한다.
    func captureResponses(withLEDWrite: Bool) {
        guard let driver else { return }
        Task { await captureSequence(driver, withLEDWrite: withLEDWrite) }
    }

    private func captureSequence(_ driver: SayoDevice6x4F, withLEDWrite: Bool) async {
        let key = 20
        Logger.device.info("응답 캡처 시작 keyID=\(key, privacy: .public)")
        driver.traceFrames = true
        await driver.dumpResponses(keyID: key)
        if withLEDWrite, let original = driver.storedLEDColor(keyID: key) {
            let test = LEDTestColor.all[0].color
            do {
                try await driver.setLED(keyID: key, color: test)
                try? await Task.sleep(for: .seconds(1.5))
                try await driver.setLED(keyID: key, color: original)
                Logger.device.info("캡처 LED 시험 완료: \(test.hex, privacy: .public) 쓰고 원래 색 \(original.hex, privacy: .public)로 복원(Save 없음)")
            } catch {
                Logger.device.error("캡처 LED 시험 실패: \(String(describing: error), privacy: .public)")
                // 실패해도 원래 색으로 되돌리기를 한 번 더 시도한다.
                try? await driver.setLED(keyID: key, color: original)
            }
        }
        driver.traceFrames = false
        Logger.device.info("응답 캡처 끝 \(driver.channelStats, privacy: .public)")
        refresh()
    }

#endif

    // MARK: 장치 변화

    private func applyStoredSelection() {
        if let device = coordinator.activeDevice, device.driver == SayoDevice6x4F.driverID {
            catalog.match = device.match
            Logger.device.info("저장된 선택 장치 id=\(device.id, privacy: .public) VID=0x\(String(device.match.vendorID, radix: 16), privacy: .public) PID=0x\(String(device.match.productID, radix: 16), privacy: .public) 시리얼=\(device.match.serial ?? "null", privacy: .public)")
        }
    }

    private func catalogDidChange() {
        recheckPermissions(trigger: "장치 목록 변화")
        reconcileDriver()
    }

    /// 선택 장치의 벤더 인터페이스가 바뀌면 드라이버를 다시 만든다. 해제되면 연결을 닫고 ledState를 무효화한다.
    func reconcileDriver() {
        let vendor = catalog.selected?.vendorInterface
        if let driver, driver.interfaceHandle != vendor?.handle {
            Logger.device.info("선택 장치 인터페이스가 바뀌거나 해제됨: 드라이버 연결 종료")
            coordinator.deviceGone()  // 장치 해제: 쓰지 않음. ledState 무효화는 disconnect가 한다(6.4)
            connectionTask?.cancel()
            connectionTask = nil
            driver.disconnect()
            self.driver = nil
        }
        guard driver == nil, !isTerminating,
              let vendor, let interface = catalog.interface(handle: vendor.handle),
              coordinator.activeDevice?.driver == SayoDevice6x4F.driverID
        else { return }
        let driver = SayoDevice6x4F(transport: transport, interface: interface)
        driver.onChange = { [weak self] in self?.refresh() }
        driver.onKeyEvent = { [weak self] event in self?.coordinator.handleKey(event) }
        self.driver = driver
        connectionTask = Task { [weak self] in
            guard !Task.isCancelled, self?.driver === driver else { return }
            await driver.connect()
            guard let self, self.driver === driver else { return }
            connectionTask = nil
            refresh()
            guard !isTerminating, driver.state == .ready else { return }
            // 연결(재연결 포함): ledState가 비어 있으므로 전체 동기화에서 24키를 모두 쓴다(6.4).
            connectCount += 1
            coordinator.deviceReady(driver, reason: connectCount == 1 ? "Clasp 시작 후 첫 연결" : "장치 연결(재연결)")
#if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-ClaspCaptureP3") {
                await captureSequence(driver, withLEDWrite: true)
            }
#endif
        }
    }

    /// 메뉴를 열 때: 권한·탭·장치 상태를 다시 확인한다. 권한이 나중에 허용됐다면 탭을 다시 만든다.
    private func menuDidOpen() { recheckPermissions(trigger: "메뉴 열림") }

    /// 권한 상태를 다시 읽고, 마지막 탭 생성 시도 때와 달라졌으면 이벤트 탭을 다시 만든다(설계 7장, 재실행 없이).
    /// 호출 시점은 모두 이벤트다: 메뉴 열림, 앱 활성화, 설정 창 표시, 장치 목록 변화. 폴링하지 않는다(N2).
    /// 권한이 없는 동안은 상태가 같으므로 탭 생성을 반복하지 않고 로그도 남지 않는다.
    func recheckPermissions(trigger: String) {
        guard lastTapAttempt != nil || !blockingEnabled else { refresh(); return }  // init의 첫 시도 전에는 하지 않는다
        let current = permissionKey()
        if TapRetryPolicy.shouldAttempt(blockingEnabled: blockingEnabled, status: suppressor.status,
                                        current: current, lastAttempt: lastTapAttempt) {
            logAccess(context: "다시 확인(\(trigger))")
            applyBlocking()
            Logger.input.info("이벤트 탭 시도 결과(\(trigger, privacy: .public)): \(String(describing: self.suppressor.status), privacy: .public)")
        }
        refresh()
    }

    private func permissionKey() -> PermissionKey {
        let access = InputAccess.snapshot()
        return PermissionKey(accessibility: AXIsProcessTrusted(), iohidListenEvent: access.iohidListenEvent, cgPreflightListen: access.cgPreflightListen)
    }

    private func applyBlocking() {
        if blockingEnabled {
            suppressor.diagnosticsEnabled = diagnosticsEnabled
            lastTapAttempt = permissionKey()
            suppressor.start()
        } else {
            suppressor.stop()
        }
    }

    func refresh() {
        ids = catalog.idStore.ids
        status = suppressor.status
        if status != lastLoggedStatus {
            if lastLoggedStatus != nil { Logger.input.info("입력 차단 상태 변경: \(String(describing: self.status), privacy: .public)") }
            lastLoggedStatus = status
        }
        isAccessibilityTrusted = AXIsProcessTrusted()
        unknownSenderCount = suppressor.unknownSenderCount

        hasStoredSelection = catalog.match != nil
        selectedConnected = catalog.selected != nil
        duplicateCount = catalog.resolution.matchCount
        if allDevices != catalog.devices { allDevices = catalog.devices }
        if selectedDeviceKey != catalog.selected?.key { selectedDeviceKey = catalog.selected?.key }
        connectionState = driver?.state ?? .disconnected
        writeWarning = driver?.writeWarning
        #if DEBUG
        ledSummary = coordinator.ledSummary

        if let selected = catalog.selected {
            deviceSummary = "선택 장치: " + (selected.identity.product ?? "(제품명 없음)")
        } else {
            deviceSummary = hasStoredSelection ? "선택한 장치 미연결" : "선택된 장치 없음"
        }
        var lines: [String] = []
        for device in catalog.candidates {
            let mark = device.key == catalog.selected?.key ? "[선택] " : "[후보] "
            let described = DeviceDescription.lines(for: device)
            lines.append(mark + described[0])
            lines.append(contentsOf: described.dropFirst())
        }
        deviceInfoLines = lines
        #endif
    }

    /// 메뉴·아이콘이 읽는 상태 스냅샷(MenuBarStatus의 입력)
    var menuBarInput: MenuBarInput {
        MenuBarInput(
            hasSelection: coordinator.activeDevice != nil,
            deviceName: coordinator.activeDevice?.match.product,
            deviceReady: connectionState == .ready,
            accessibilityTrusted: isAccessibilityTrusted,
            blocking: status,
            paused: coordinator.paused,
            writeWarning: writeWarning != nil,
            configIssues: !coordinator.configIssues.isEmpty,
            duplicateDevices: duplicateCount > 1)
    }

    func stateText(_ state: KeypadConnectionState) -> String {
        switch state {
        case .disconnected: "연결 안 됨"
        case .connecting: "연결 중(응답 확인·LED 읽기)"
        case .openFailed(let code):
            code == Int32(bitPattern: 0xe00002c5)
                ? "HID 열기 실패 0xe00002c5: Karabiner-Elements에서 이 키패드의 Modify events를 끄세요"
                : "HID 열기 실패 0x" + String(UInt32(bitPattern: code), radix: 16)
        case .noResponse: "응답 확인 실패(제품명 요청에 응답 없음)"
        case .ready: "응답 확인됨"
        }
    }

    /// 종료 확정 후 새 동작을 막고, 연결과 전체 소등 또는 제한 시간까지 AppKit 응답을 미룬다.
    func beginTermination(completion: @escaping @MainActor () -> Void) {
        guard !isTerminating else { return }
        isTerminating = true
        coordinator.beginTermination()
        let target = driver
        target?.prepareForTermination()
        let opening = target?.hasOpenChannel == false ? connectionTask : nil
        let deadline = ContinuousClock.now + Self.terminationLEDTimeout
        let keys = 0..<(target?.keyCount ?? 0)
        var remaining = Set(keys)
        var finished = false

        let finish: @MainActor (Bool) -> Void = { [weak self] timedOut in
            guard !finished else { return }
            finished = true
            let outcome = timedOut ? "제한 시간 초과" : (target == nil ? "대상 장치 없음" : "완료")
            Logger.led.notice("종료 소등(\(outcome, privacy: .public)): 성공 \(keys.count - remaining.count, privacy: .public)/\(keys.count, privacy: .public)개 실패 키 \(remaining.sorted(), privacy: .public)")
            self?.shutdown()
            completion()
        }

        let blackout = Task {
            // 아직 열기 작업이 시작하지 않았으면 기다린다. 열린 채널은 초기화 중에도 큐에 올릴 수 있다.
            await opening?.value
            guard !Task.isCancelled else { return }
            await target?.turnOffForTermination { key in _ = remaining.remove(key) }
        }
        let watchdog = Task {
            do { try await Task.sleep(until: deadline, clock: .continuous) } catch { return }
            blackout.cancel()
            finish(true)
        }
        Task {
            await blackout.value
            watchdog.cancel()
            finish(false)
        }
    }

    private func shutdown() {
        guard !isShutDown else { return }
        isShutDown = true
        isTerminating = true
        connectionTask?.cancel()
        connectionTask = nil
        observations.forEach { $0.cancel() }
        observations.removeAll()
        coordinator.shutdown()
        suppressor.stop()
        driver?.disconnect()
        driver = nil
        transport.stop()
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
