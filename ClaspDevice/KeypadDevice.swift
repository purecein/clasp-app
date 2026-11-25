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
    /// 장치에 마지막으로 쓰거나 읽은 LED 색(연결·해제 시 무효화, 6.2)
    var ledState: [Int: RGB] { get }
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
    func setLED(keyID: Int, color: RGB) async throws
}
