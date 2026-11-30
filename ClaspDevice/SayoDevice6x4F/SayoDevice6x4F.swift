//
//  SayoDevice6x4F.swift
//  ClaspDevice
//

import Foundation
import OSLog

/// 에코 실패는 해당 키의 후속 성공으로 해제한다. 여러 키가 실패하면 가장 낮은 Key ID를 표시한다.
struct LEDWriteWarnings {
    private var failedKeys: Set<Int> = []

    var message: String? {
        failedKeys.min().map { "LED 쓰기 응답 없음(Key ID \($0))" }
    }

    mutating func recordEchoFailure(keyID: Int) { failedKeys.insert(keyID) }
    mutating func recordSuccess(keyID: Int) { failedKeys.remove(keyID) }
}

/// SayoDevice 6x4F 드라이버(설계 5.1). DeviceCatalog가 고른 장치의 벤더 인터페이스(B)에 연결한다.
/// 모든 인덱스는 FrameCodec 기준(reportID 제외 63바이트의 [0]부터).
@MainActor
public final class SayoDevice6x4F: KeypadDevice {
    /// 설정 파일 devices[].driver 값
    public static let driverID = "sayodevice-6x4f"
    /// F11 응답 확인에 쓰는 제품명
    public static let expectedProductName = "SayoDevice 6x4F"
    /// 드라이버 자동 제안 조건(F1, D11)
    public static let vendorID = 0x8089
    public static let productID = 0x0008

    public let keyCount = 24
    public private(set) var state: KeypadConnectionState = .disconnected {
        didSet { if oldValue != state { onChange?() } }
    }
    /// 장치에 마지막으로 쓴 값(6.2, 6.3). (색, 효과) `LEDState`. 연결 때 읽은 값은 넣지 않는다(읽은 프레임은 ledFrames에 쓰기 바탕으로만 보관).
    public private(set) var ledState: [Int: LEDState] = [:]
    public var writeWarning: String? { writeWarnings.message }
    private var writeWarnings = LEDWriteWarnings() {
        didSet { if oldValue.message != writeWarning { onChange?() } }
    }
    /// 연결 때 LED 프레임 읽기에 실패한 키 수
    public private(set) var ledReadFailures = 0
    #if DEBUG
    /// F11 제품명 응답 원본 63바이트(연결 시 보관, 진단용)
    private var productNameResponse: [UInt8]?
    #endif
    public var onChange: (() -> Void)?
    public var onKeyEvent: ((KeyEvent) -> Void)?

    /// 이 드라이버가 연결한 인터페이스(벤더 인터페이스)의 handle
    public let interfaceHandle: UInt

    private let transport: HIDTransport
    private let interface: HIDInterface
    private var channel: HIDChannel?
    private var terminating = false
    private var inputParser = InputParser()
    /// 마지막으로 읽거나 쓴 LED 프레임(키별). LED 쓰기의 바탕(6.5).
    private var ledFrames: [Int: ConfigResponse] = [:]

    public init(transport: HIDTransport, interface: HIDInterface) {
        self.transport = transport
        self.interface = interface
        interfaceHandle = interface.info.handle
    }

    public var channelStats: String {
        guard let channel else { return "채널 없음" }
        let min = channel.minLatency.map { "\($0.milliseconds)ms" } ?? "-"
        let max = channel.maxLatency.map { "\($0.milliseconds)ms" } ?? "-"
        return "요청 \(channel.requestCount)건 시간초과 \(channel.timeoutCount)건 응답시간 최소 \(min) 최대 \(max)"
    }

    #if DEBUG
    /// true면 송수신 프레임 전체를 device 로그에 남긴다(개발용).
    public var traceFrames: Bool {
        get { channel?.traceFrames ?? false }
        set { channel?.traceFrames = newValue }
    }
    #endif

    // MARK: 연결

    public func connect() async {
        guard channel == nil else { return }
        state = .connecting
        ledState = [:]
        ledFrames = [:]
        ledReadFailures = 0
        #if DEBUG
        productNameResponse = nil
        #endif
        writeWarnings = LEDWriteWarnings()

        let opened: HIDChannel
        switch transport.openChannel(for: interface) {
        case .failure(.openFailed(let code)):
            state = .openFailed(code: code)
            return
        case .failure:
            state = .openFailed(code: -1)
            return
        case .success(let channel):
            opened = channel
        }
        channel = opened
        inputParser = InputParser(keyCount: keyCount)
        // 요청에 대응되지 않은 프레임만 온다(키 리포트, 주기 리포트). 응답 대기 중에 눌린 키도 여기로 온다.
        opened.onUnsolicited = { [weak self] frame in self?.handleUnsolicited(frame) }

        // 제품 확인과 초기 프레임 읽기를 한 직렬 블록에서 마친다. 종료 소등은 이 블록 뒤에 대기할 수 있다.
        let name = Self.expectedProductName
        do {
            try await opened.serial { io in
                let response = try await io.request(FrameCodec.productNameRequest, expecting: ResponseMatch.productName(name))
                guard channel === opened else { return }
                #if DEBUG
                productNameResponse = response
                #endif
                Logger.device.info("응답 확인됨(제품명 \(name, privacy: .public)) 응답 \(hexString(response), privacy: .public)")

                // 6.5: LED 쓰기 바탕을 읽어 둔다. 종료 중에는 소등에 필요한 키만 쓰기 직전에 읽는다.
                for key in 0..<keyCount {
                    guard !terminating else { break }
                    do {
                        let response = try await readLED(key, io)
                        guard channel === opened else { return }
                        ledFrames[key] = response
                    } catch HIDError.closed {
                        return
                    } catch {
                        ledReadFailures += 1
                        Logger.led.error("LED 프레임 읽기 실패 keyID=\(key, privacy: .public): \(String(describing: error), privacy: .public)")
                    }
                }
                guard channel === opened else { return }
                state = .ready
                Logger.device.info("연결 완료 LED 읽음 \(self.ledFrames.count, privacy: .public)/\(self.keyCount, privacy: .public) 실패 \(self.ledReadFailures, privacy: .public) \(self.channelStats, privacy: .public)")
            }
        } catch {
            guard channel === opened else { return }
            Logger.device.warning("응답 확인 실패(제품명 요청): \(String(describing: error), privacy: .public)")
            state = .noResponse
        }
    }

    /// 장치 선택 화면의 응답 확인(D11, F11) 결과.
    public enum ResponseCheck: Sendable, Equatable {
        /// 제품명 응답이 왔다
        case confirmed
        /// 열었으나 응답이 없거나 제품명이 다르다
        case noResponse
        /// 채널을 열지 못했다(0xe00002c5면 Karabiner 안내, 7장)
        case openFailed(code: Int32)
        /// 이 드라이버가 연결 중이라 지금은 확인할 수 없다
        case busy
    }

    /// 채널이 열려 있는가(연결 중·응답 없음·준비됨). 열려 있으면 `confirmResponse`, 아니면 `probeResponse`를 쓴다.
    public var hasOpenChannel: Bool { channel != nil }

    /// 이미 열린 이 드라이버의 채널로 제품명 요청을 다시 보낸다(같은 인터페이스를 두 번 열지 않는다).

    public func confirmResponse() async -> ResponseCheck {
        guard let channel else { return .noResponse }
        if state == .connecting { return .busy }
        return await Self.requestProductName(on: channel)
    }

    /// 아직 어떤 드라이버도 열지 않은 인터페이스에 제품명 요청을 한 번 보내고 채널을 닫는다(응답 확인 전용).
    /// 같은 인터페이스를 쓰는 드라이버가 이미 있으면 호출하지 않는다(IOHIDDevice 입력 콜백이 하나뿐이라 서로 덮어쓴다).
    public static func probeResponse(transport: HIDTransport, interface: HIDInterface) async -> ResponseCheck {
        switch transport.openChannel(for: interface) {
        case .failure(.openFailed(let code)): return .openFailed(code: code)
        case .failure: return .openFailed(code: -1)
        case .success(let channel):
            defer { channel.close() }
            return await requestProductName(on: channel)
        }
    }

    private static func requestProductName(on channel: HIDChannel) async -> ResponseCheck {
        let name = expectedProductName
        do {
            let response = try await channel.serial { io in
                try await io.request(FrameCodec.productNameRequest, expecting: ResponseMatch.productName(name))
            }
            Logger.device.info("응답 확인됨(장치 선택, 제품명 \(name, privacy: .public)) 응답 \(hexString(response), privacy: .public)")
            return .confirmed
        } catch {
            Logger.device.warning("응답 확인 실패(장치 선택, 제품명 요청): \(String(describing: error), privacy: .public)")
            return .noResponse
        }
    }

    public func disconnect() {
        channel?.onUnsolicited = nil
        channel?.close()
        channel = nil
        inputParser.reset()
        ledFrames = [:]
        ledState = [:]  // 6.2: 재연결 시 무효화
        #if DEBUG
        productNameResponse = nil
        #endif
        state = .disconnected
        writeWarnings = LEDWriteWarnings()
    }

    // MARK: 키 입력

    private func handleUnsolicited(_ frame: [UInt8]) {
        switch inputParser.process(frame) {
        case .keyDown(let event):
            // 원본 63바이트를 남겨 실제 키 리포트를 기록으로 얻는다(사용자 확인용)
            Logger.input.info("키 리포트 10 keyID=\(event.keyID, privacy: .public) \(hexString(frame), privacy: .public)")
            onKeyEvent?(event)
        case .duplicatePress(let keyID):
            Logger.input.info("연속 10 무시 keyID=\(keyID, privacy: .public) (뗌 신호 11 없이 같은 키) \(hexString(frame), privacy: .public)")
        case .ignored(.invalidKeyID(let kind, let value)):
            Logger.input.warning("Key ID 범위 밖 무시 종류=0x\(String(kind, radix: 16), privacy: .public) [8]=\(value, privacy: .public)")
        case .ignored(.pressEnd(let keyID)):
            Logger.input.info("키 리포트 11 keyID=\(keyID, privacy: .public) \(hexString(frame), privacy: .public)")
        case .ignored(let report):
            // 주기 리포트(`00 28 01 06`, `00 07 NN 0b`, 의미 미확인), 11, 15, 13, 설정 응답 등
            Logger.input.debug("무시 \(String(describing: report), privacy: .public) \(hexString(frame), privacy: .public)")
        }
    }

    // MARK: LED

    #if DEBUG
    /// 연결 때 읽었거나 마지막으로 쓴 프레임의 색(진단·복원용). ledState와 달리 읽은 값도 포함한다.
    public func storedLEDColor(keyID: Int) -> RGB? {
        ledFrames[keyID].map(Self.color(of:))
    }
    #endif

    /// LED 한 키 쓰기(색만). 효과는 steady(켜짐 유지)로 쓴다(하위 호환, P7f). Save 없음(D4).
    public func setLED(keyID: Int, color: RGB) async throws {
        try await setLED(keyID: keyID, color: color, effect: .steady)
    }

    /// LED 한 키 쓰기(색 + 효과 F17, P7f). 보관 프레임(없으면 읽기) → RGB+효과 패치 → 체크섬 → 쓰기 → 에코 확인(1회 재시도, 6.6).
    /// 한 직렬 블록(직렬 큐 하나)에서 읽기-수정-쓰기 전체를 한다. Save 없음(D4). 대상 외 바이트·[23] 상위 등은 읽은 값 그대로(F6).
    public func setLED(keyID: Int, color: RGB, effect: DeviceLEDEffect) async throws {
        guard let channel, state == .ready, !terminating else { throw KeypadDeviceError.notReady }
        guard (0..<keyCount).contains(keyID) else { throw KeypadDeviceError.invalidKeyID(keyID) }
        try await channel.serial { io in
            guard !terminating else { throw KeypadDeviceError.notReady }
            try await writeLED(keyID, state: LEDState(color: color, effect: effect), on: channel, io)
        }
    }

    /// 기존 요청이 끝난 뒤 초기 읽기와 일반 LED 쓰기의 후속 요청을 막는다.
    public func prepareForTermination() {
        terminating = true
    }

    /// 연결 확인 뒤 한 직렬 블록에서 모든 키를 끈다. 각 키의 에코 성공은 즉시 전달한다.
    public func turnOffForTermination(onConfirmed: (Int) -> Void) async {
        guard terminating, let channel else {
            Logger.led.warning("종료 소등: 열린 HID 채널 없음")
            return
        }
        // serial은 호출부가 던지지 않아도 throws 인터페이스를 사용한다.
        try? await channel.serial { io in
            guard self.channel === channel, state == .ready else {
                Logger.led.warning("종료 소등: 확인된 HID 채널 없음")
                return
            }
            await Self.writeTerminationLEDs(keyCount: keyCount, onConfirmed: onConfirmed) { key, state in
                try await writeLED(key, state: state, on: channel, io)
            }
        }
    }

    static func writeTerminationLEDs(
        keyCount: Int, onConfirmed: (Int) -> Void, write: (Int, LEDState) async throws -> Void
    ) async {
        for key in 0..<keyCount {
            guard !Task.isCancelled else { break }
            do {
                try await write(key, .off)
                onConfirmed(key)
            } catch {
                Logger.led.error("종료 끄기 실패 keyID=\(key, privacy: .public): \(String(describing: error), privacy: .public)")
            }
        }
    }

    /// serial 블록 안에서 한 키의 읽기, 패치, 쓰기, 에코 확인을 마친다.
    private func writeLED(_ keyID: Int, state: LEDState, on channel: HIDChannel, _ io: HIDChannel.Exchange) async throws {
        guard self.channel === channel else { throw KeypadDeviceError.notReady }
        do {
            let base: ConfigResponse
            if let stored = ledFrames[keyID] {
                base = stored
            } else {
                base = try await readLED(keyID, io)
            }
            let color = state.color
            let patched = try FrameCodec.patchLEDAndEffect(base, red: color.red, green: color.green, blue: color.blue, effect: state.effect)
            do {
                try await writeWithEcho(patched, io)
            } catch {
                guard self.channel === channel else { throw KeypadDeviceError.notReady }
                // 반영 여부가 불명확하므로 다음 쓰기 전에 다시 읽는다.
                ledFrames[keyID] = nil
                ledState[keyID] = nil
                throw error
            }
            guard self.channel === channel else { throw KeypadDeviceError.notReady }
            ledFrames[keyID] = try FrameCodec.parseConfigResponse(patched)
            ledState[keyID] = state
            writeWarnings.recordSuccess(keyID: keyID)
        } catch HIDError.timeout {
            guard self.channel === channel else { throw KeypadDeviceError.notReady }
            writeWarnings.recordEchoFailure(keyID: keyID)
            Logger.led.error("LED 쓰기 에코 없음(재시도 후) keyID=\(keyID, privacy: .public)")
            throw KeypadDeviceError.echoMissing
        } catch let error as FrameError {
            throw KeypadDeviceError.invalidResponse(error)
        } catch let error as HIDError {
            throw KeypadDeviceError.transport(error)
        }
    }

    #if DEBUG
    /// 24키 전부 끈다(steady + 000000). Save 없음.
    public func setAllLEDsOff() async throws {
        for key in 0..<keyCount {
            try await setLED(keyID: key, color: .off)
        }
    }

    /// LED 프레임 한 키 읽기(섹션 0x11, 읽기만. 쓰기·Save 없음, 6.6 직렬 큐). 진단용. 보관 프레임(ledFrames)은 바꾸지 않는다.
    public func readLEDFrame(keyID: Int) async throws -> ConfigResponse {
        guard let channel, state == .ready, !terminating else { throw KeypadDeviceError.notReady }
        guard (0..<keyCount).contains(keyID) else { throw KeypadDeviceError.invalidKeyID(keyID) }
        return try await channel.serial { io in
            guard !terminating else { throw KeypadDeviceError.notReady }
            return try await readLED(keyID, io)
        }
    }

    // MARK: 진단(개발용)

    /// 응답 프레임 63바이트를 device 로그에 그대로 남긴다: 제품명 응답, Key ID `keyID`의 LED 응답(보관 프레임), 키 매핑 응답(읽기만).
    /// 체크섬이 규칙과 맞는지도 함께 남긴다.
    @discardableResult
    public func dumpResponses(keyID: Int) async -> [String] {
        guard let channel, state == .ready, (0..<keyCount).contains(keyID) else { return ["준비되지 않음"] }
        var lines: [String] = []
        func record(_ label: String, _ bytes: [UInt8]) {
            let line = "\(label) 체크섬규칙일치=\(FrameCodec.isChecksumValid(bytes)) \(hexString(bytes))"
            lines.append(line)
            Logger.device.info("캡처 \(line, privacy: .public)")
        }
        if let productNameResponse { record("제품명 응답", productNameResponse) }
        if let led = ledFrames[keyID] { record("LED 응답 섹션 0x11 KeyID \(keyID)", led.bytes) }
        do {
            let mapping = try await channel.serial { io -> ConfigResponse in
                try await self.readSection(.keyMapping, keyID, io)
            }
            record("키 매핑 응답 섹션 0x10 KeyID \(keyID)", mapping.bytes)
            let usage = try FrameCodec.keyUsage(of: mapping)
            lines.append("키 매핑 [28] usage = 0x" + String(usage, radix: 16))
            Logger.device.info("캡처 키 매핑 [28] usage=0x\(String(usage, radix: 16), privacy: .public)")
        } catch {
            lines.append("키 매핑 읽기 실패: \(error)")
            Logger.device.error("캡처 키 매핑 읽기 실패: \(String(describing: error), privacy: .public)")
        }
        return lines
    }

    private static func color(of response: ConfigResponse) -> RGB {
        RGB(red: response.bytes[FrameIndex.ledRed], green: response.bytes[FrameIndex.ledGreen], blue: response.bytes[FrameIndex.ledBlue])
    }
    #endif

    // MARK: 내부 (serial 블록 안에서만 호출)

    private func readLED(_ keyID: Int, _ io: HIDChannel.Exchange) async throws -> ConfigResponse {
        try await readSection(.led, keyID, io)
    }

    /// 읽기 요청 → 섹션·Key ID로 대응시킨 응답 → 검증. 검증 실패 시 원본 바이트를 로그에 남긴다.
    private func readSection(_ section: FrameSection, _ keyID: Int, _ io: HIDChannel.Exchange) async throws -> ConfigResponse {
        let id = UInt8(keyID)
        let raw = try await io.request(FrameCodec.readRequest(section: section, keyID: id), expecting: ResponseMatch.configResponse(section: section, keyID: id))
        do {
            return try FrameCodec.parseConfigResponse(raw)
        } catch {
            Logger.device.error("응답 검증 실패 섹션 0x\(String(section.rawValue, radix: 16), privacy: .public) keyID=\(keyID, privacy: .public): \(String(describing: error), privacy: .public) 원본 \(hexString(raw), privacy: .public)")
            throw KeypadDeviceError.invalidResponse(error)
        }
    }

    /// 쓰기 → 에코 확인. 에코가 없으면 1회 재시도(6.6), 그래도 없으면 timeout을 던진다.
    private func writeWithEcho(_ frame: [UInt8], _ io: HIDChannel.Exchange) async throws {
        for attempt in 1...2 {
            do {
                _ = try await io.request(frame, expecting: ResponseMatch.echo(of: frame))
                return
            } catch HIDError.timeout where attempt == 1 {
                Logger.led.warning("에코 없음, 1회 재시도")
            }
        }
        throw HIDError.timeout
    }
}
