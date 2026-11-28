//
//  KeypadDevice.swift
//  ClaspDevice
//

import Foundation

/// LED 색(8비트 RGB).
public struct RGB: Sendable, Equatable, Hashable {
    public var red: UInt8
    public var green: UInt8
    public var blue: UInt8

    public init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// "RRGGBB" 16진 문자열(설정 파일 ledColor 형식). 형식이 맞지 않으면 nil.
    public init?(hex: String) {
        guard hex.count == 6, let value = UInt32(hex, radix: 16) else { return nil }
        self.init(red: UInt8((value >> 16) & 0xff), green: UInt8((value >> 8) & 0xff), blue: UInt8(value & 0xff))
    }

    public var hex: String {
        String(format: "%02X%02X%02X", red, green, blue)
    }

    public static let off = RGB(red: 0, green: 0, blue: 0)
}

/// 장치 LED 효과 필드(설계 F17). 장치 프레임 필드 값 그대로.
///
/// - `lightMode`: [23] 하위 4비트 Light Mode, 0...15. [23] 상위 4비트(속도 2비트·Color Mode 등)는 패치 때 읽은 값 그대로 둔다(F6).
///   값표(F17): Static 0, Indicator 1, Breathing 2, Breathing Once 3, Wave 4, Switch 6, Switch Once 7, Blink 8, Blink Once 9, Fade out 14, Fade In 15.
///   실제 동작은 장치 확인(P7f) 전까지 [미확인]. 앱 쪽 `LEDEffect`(Clasp)와 이름이 다르다.
/// - `trigger`: [24] Trigger Event, 0...8. None 0, Press Light Up 1, Release Light Up 2, Press Fade In 3, Release Fade In 4,
///   Press Next Color 5, Release Next Color 6, Script Running 7, Script Stop 8.
/// - `onTime`/`offTime`: [25]·[26] 켜짐·꺼짐 시간, 8ms 단위 0...255. nil이면 장치에서 읽은 값 그대로 둔다(보존, F6).
public struct DeviceLEDEffect: Sendable, Equatable, Hashable {
    public var lightMode: UInt8
    public var trigger: UInt8
    public var onTime: UInt8?
    public var offTime: UInt8?

    public init(lightMode: UInt8, trigger: UInt8, onTime: UInt8? = nil, offTime: UInt8? = nil) {
        self.lightMode = lightMode
        self.trigger = trigger
        self.onTime = onTime
        self.offTime = offTime
    }

    /// steady(켜짐 유지): Light Mode Static(0), Trigger None(0). [23] 상위·[25][26]·Color Mode 등은 보존. 기본 효과.
    public static let steady = DeviceLEDEffect(lightMode: 0, trigger: 0)

    /// blink 기본 켜짐 시간 [25]. 8ms 단위. 실측 `0x64`(100→800ms, 사전 확인 3-1 Key ID 20 [24][25][26]=01 64 64) 근처로 정한 값.
    public static let blinkOnTime: UInt8 = 100
    /// blink 기본 꺼짐 시간 [26]. 8ms 단위. 위와 같은 이유.
    public static let blinkOffTime: UInt8 = 100
    /// blink(계속 깜박임): Light Mode Blink(8), Trigger None(0), 켜짐·꺼짐 시간 `blinkOnTime`·`blinkOffTime`. [23] 상위(속도)는 보존.
    public static let blink = DeviceLEDEffect(lightMode: 8, trigger: 0, onTime: blinkOnTime, offTime: blinkOffTime)
}

/// 장치에 마지막으로 쓴 LED 상태(설계 6.2·6.3). (색, 효과) 한 쌍. ledState 비교는 색과 효과를 함께 본다(P7f).
public struct LEDState: Sendable, Equatable, Hashable {
    public var color: RGB
    public var effect: DeviceLEDEffect

    public init(color: RGB, effect: DeviceLEDEffect = .steady) {
        self.color = color
        self.effect = effect
    }

    /// 끔 = steady + 000000(설계 D5, 6.3).
    public static let off = LEDState(color: .off, effect: .steady)
}

/// 장치 연결 상태(설계 7장).
public enum KeypadConnectionState: Sendable, Equatable {
    /// 선택 장치가 연결되지 않았거나 해제됨
    case disconnected
    /// 열기, 응답 확인, LED 읽기 중
    case connecting
    /// IOHIDDeviceOpen 실패. 0xe00002c5면 Karabiner Modify events 안내(설계 7장)
    case openFailed(code: Int32)
    /// 열었으나 제품명 요청에 응답이 없거나 다름(F11, D11 "응답 확인 실패")
    case noResponse
    /// 응답 확인됨, LED 프레임을 읽어 쓸 수 있음
    case ready

    public var isExclusiveAccessFailure: Bool {
        if case .openFailed(let code) = self { return code == exclusiveAccessReturn }
        return false
    }
}

public enum KeypadDeviceError: Error, Sendable, Equatable {
    case notReady
    case invalidKeyID(Int)
    /// 응답 프레임 검증 실패(원본 바이트는 device 로그에 남는다)
    case invalidResponse(FrameError)
    /// 에코가 없어 재시도까지 실패(설계 7장: 메뉴바 경고)
    case echoMissing
    case transport(HIDError)
}

/// 기기 중립 키패드 프로토콜(설계 5.1). 키 이벤트는 onKeyEvent 콜백으로 전달한다(P4).
@MainActor
public protocol KeypadDevice: AnyObject {
    /// 키 개수(6x4F는 24)
    var keyCount: Int { get }
    var state: KeypadConnectionState { get }
    /// 장치에 마지막으로 쓴 LED (색, 효과) `LEDState`(연결·해제 시 무효화, 6.2, 6.3). 비교는 색+효과(P7f).
    /// 연결 때 읽은 값은 넣지 않는다(읽은 프레임은 쓰기 바탕으로만 보관, 6.5).
    var ledState: [Int: LEDState] { get }
    /// 마지막 쓰기 실패 경고(성공하면 nil)
    var writeWarning: String? { get }
    /// 상태·경고가 바뀔 때
    var onChange: (() -> Void)? { get set }
    /// 키 누름 이벤트(D3: 누를 때). 해제·재연결 때 연속 입력 방어 상태는 초기화된다.
    var onKeyEvent: ((KeyEvent) -> Void)? { get set }

    /// 연결: 열기 → 응답 확인 → 24키 LED 프레임 읽기(6.5)
    func connect() async
    func disconnect()
    /// LED 한 키 쓰기: 보관 프레임 → 패치 → 쓰기 → 에코 확인(1회 재시도). Save는 보내지 않는다(D4).
    /// 효과를 지정하지 않으면 steady(켜짐 유지, `DeviceLEDEffect.steady`)로 쓴다(하위 호환, P7f).
    func setLED(keyID: Int, color: RGB) async throws
    /// LED 한 키 쓰기(색 + 효과, F17): 색과 효과 필드를 함께 패치해 같은 직렬 큐·에코·재시도 경로로 쓴다. Save 없음(D4). P7f.
    func setLED(keyID: Int, color: RGB, effect: DeviceLEDEffect) async throws
}
